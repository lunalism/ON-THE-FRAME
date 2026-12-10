import AVFoundation
import Darwin
import Foundation
import os

/// 내보내기 대상 요청. confirmedReplace는 사용자가 저장 패널에서 기존 파일 대치를 확인했다는 뜻이고,
/// identityAtConfirmation은 그때의 파일 식별이다. 확인 뒤 대상이 바뀌면(다른 파일·크기·시각) 대치하지 않는다.
public struct ExportDestination: Sendable {
    public let url: URL
    public let confirmedReplace: Bool
    public let identityAtConfirmation: FileIdentity?
    public init(url: URL, confirmedReplace: Bool, identityAtConfirmation: FileIdentity?) {
        self.url = url; self.confirmedReplace = confirmedReplace; self.identityAtConfirmation = identityAtConfirmation
    }
    /// 저장 패널이 돌려준 URL에서 만든다(그 시점에 파일이 있으면 패널이 대치를 확인한 것으로 본다).
    public static func fromSavePanel(_ url: URL) -> ExportDestination {
        let id = FileIdentity.of(url)
        return ExportDestination(url: url, confirmedReplace: id != nil, identityAtConfirmation: id)
    }
}

public enum ExportFailure: Error, Equatable, CustomStringConvertible {
    case destinationIsSource
    case destinationExistsUnconfirmed
    case destinationChangedAfterConfirmation
    case destinationAppeared
    case tempUnavailable(String)
    case export(String)
    case verification(String)
    case promotion(String)
    case injected
    public var description: String {
        switch self {
        case .destinationIsSource: return "가져온 원본 파일에는 내보낼 수 없습니다. 다른 이름을 고르세요."
        case .destinationExistsUnconfirmed: return "같은 이름의 파일이 있습니다. 대치를 확인하지 않아 내보내지 않았습니다."
        case .destinationChangedAfterConfirmation: return "대치를 확인한 뒤 대상 파일이 바뀌었습니다. 기존 파일을 그대로 두고 내보내기를 멈췄습니다."
        case .destinationAppeared: return "내보내는 동안 같은 이름의 파일이 생겼습니다. 그 파일을 덮어쓰지 않았습니다."
        case .tempUnavailable(let s): return "임시 위치를 만들 수 없습니다(\(s))."
        case .export(let s): return "내보내기 실패: \(s)"
        case .verification(let s): return "내보낸 파일 확인 실패: \(s)"
        case .promotion(let s): return "결과 파일을 옮기지 못했습니다(\(s))."
        case .injected: return "내보내기 실패(시험용 실패 주입)."
        }
    }
}

public enum ExportOutcome: Sendable, Equatable {
    case completed(URL)
    case cancelled
    case failed(ExportFailure)
}

/// 내보내기(M1): 타임라인 스냅샷의 composition → H.264/AAC MP4(1920×1080, 30 fps).
/// 출력 보호(샌드박스 호환):
/// 1. 대상이 가져온 원본이면 대치 확인이 있어도 거부한다(경로·장치/inode 비교).
/// 2. 기존 파일은 대치를 확인한 경우에만, 그리고 확인 뒤 바뀌지 않았을 때만 바꾼다.
/// 3. 결과는 대상과 같은 볼륨의 대치용 임시 디렉터리(`FileManager.url(for: .itemReplacementDirectory, …, appropriateFor:)`)에 쓰고
///    검증한 뒤 옮긴다: 새 대상은 배타적 이름 바꾸기(RENAME_EXCL), 대치는 `FileManager.replaceItemAt`.
///    대상 옆에 임의 형제 파일을 만들지 않는다(샌드박스는 저장 패널이 고른 파일만 허용).
/// 4. 취소·실패 시 이 내보내기가 만든 임시 디렉터리만 지운다. 기존 대상은 그대로 남는다.
public enum ExportService {
    static let log = Logger(subsystem: "dev.ontheframe.app", category: "export")

    public struct Options: Sendable {
        /// 시험용: 진행률이 이 값을 넘으면 실패를 주입한다.
        public var failAfterFraction: Double?
        /// 시험용: 승격 직전에 호출(대상 변경 시나리오 재현)
        public var beforePromotion: (@Sendable () -> Void)?
        /// 시험용: 이 내보내기가 만든 임시 디렉터리 위치(정리 확인용)
        public var onTempDirectory: (@Sendable (URL) -> Void)?
        public init(failAfterFraction: Double? = nil, beforePromotion: (@Sendable () -> Void)? = nil, onTempDirectory: (@Sendable (URL) -> Void)? = nil) {
            self.failAfterFraction = failAfterFraction; self.beforePromotion = beforePromotion; self.onTempDirectory = onTempDirectory
        }
    }

    public static func validate(_ d: ExportDestination, sources: [MediaAsset]) -> ExportFailure? {
        let dest = d.url.standardizedFileURL.resolvingSymlinksInPath()
        let destID = FileIdentity.of(dest)
        for s in sources {
            if s.url.standardizedFileURL.resolvingSymlinksInPath().path == dest.path { return .destinationIsSource }
            if let did = destID, did.sameFile(as: s.identity) { return .destinationIsSource }
        }
        if let did = destID {
            guard d.confirmedReplace, let c = d.identityAtConfirmation else { return .destinationExistsUnconfirmed }
            if did != c { return .destinationChangedAfterConfirmation }
        }
        return nil
    }

    /// 인코딩 중 보고하는 진행률 상한. 1.0은 출력 검증과 승격(대상 위치로 옮김)이 성공한 뒤에만 보고한다.
    public static let encodingProgressCap = 0.99

    /// progress: 한 내보내기 안에서 순서대로(await) 불린다. 값은 유한하고 [0, 1] 안이며 줄어들지 않는다.
    /// 인코딩 중에는 [0, 0.99], 1.0은 검증·승격 성공 뒤 한 번. 취소·실패에서는 1.0을 보고하지 않는다.
    /// 작업(Task) 취소 = 내보내기 취소.
    /// stage: 인코딩 시작(.encoding)과 인코딩이 끝나 검증·승격에 들어감(.finalizing)을 순서대로 알린다(표시용, 진행률은 바꾸지 않음).
    /// 그리지 못하는 자막(첫 번째). 앱은 내보내기 전에 같은 판정으로 막고 알린다.
    public static func unrenderableSubtitle(_ p: PlannedComposition) -> SubtitleItem? {
        p.subtitles.first { SubtitleRenderer.shared.renderFailed($0) }   // 결과만 기억하는 판정(그림 캐시보다 큰 묶음에서 다시 그리지 않음, §49)
    }
    public static func export(_ p: PlannedComposition, to d: ExportDestination, sources: [MediaAsset],
                              options: Options = Options(), stage: @escaping @Sendable (ExportStage) async -> Void = { _ in },
                              progress: @escaping @Sendable (Double) async -> Void) async -> ExportOutcome {
        await exportPrepared(p, to:d, sources:sources, options:options, stage:stage, progress:progress)
    }

    /// Explicit internal capability. The app supplies its compile + runtime gate;
    /// ordinary plans and direct preview-plan exports retain their original fence.
    public static func exportImages(_ timeline: Timeline, media: [UUID:MediaAsset], enabled: Bool,
                                    resolvedImages: [UUID:URL] = [:], to destination: ExportDestination,
                                    settings: RenderSettings = .m1, options: Options = Options(),
                                    stage: @escaping @Sendable (ExportStage) async -> Void = { _ in },
                                    progress: @escaping @Sendable (Double) async -> Void) async -> ExportOutcome {
        guard enabled else { return .failed(.export("내부 이미지 내보내기가 꺼져 있습니다.")) }
        guard timeline.isValid, InternalImagePreview.containsImages(timeline), timeline.durationFrames > 0 else {
            return .failed(.export("이미지 타임라인이 필요합니다."))
        }
        guard timeline.spectra.isEmpty else { return .failed(.export("스펙트럼 내보내기는 아직 지원하지 않습니다.")) }
        var scopes = [URL](), identities = [URL:FileIdentity]()
        defer { for url in scopes { url.stopAccessingSecurityScopedResource() } }
        do {
            for entry in timeline.mediaCatalog {
                guard let image = entry.still else { continue }
                guard let url = resolvedImages[entry.id] ?? image.validated?.url, url.isFileURL else {
                    throw InternalImagePreview.error("이미지 원본 접근·검증이 필요합니다.")
                }
                if url.startAccessingSecurityScopedResource() { scopes.append(url) }
                guard let identity = FileIdentity.of(url) else { throw StillImageProbeError.changed }
                identities[url] = identity
            }
            let plan = try await InternalImagePreview.plan(timeline,media:media,enabled:true,settings:settings,resolvedImages:resolvedImages)
            return await exportPrepared(plan,to:destination,sources:Array(media.values),options:options,
                                        stage:stage,progress:progress,imageIdentities:identities)
        } catch { return Task.isCancelled ? .cancelled : .failed(.export(String(describing:error))) }
    }

    #if DEBUG
    /// Explicit test-only capability. Normal export continues to reject every spectrum plan.
    static func exportSpectrumSlice(_ timeline: Timeline, media: [UUID: MediaAsset], enabled: Bool,
                                    to destination: ExportDestination, controls: SpectrumExportControls,
                                    options: Options = Options(), progress: @escaping @Sendable (Double) async -> Void = { _ in }) async -> ExportOutcome {
        guard enabled else { return .failed(.export("Internal spectrum export is disabled.")) }
        do {
            let frames = try SpectrumExportFrames(timeline: timeline, assets: Array(media.values), controls: controls)
            let plan = try await CompositionPlanner.plan(timeline, media: media, settings: .m1)
            try Task.checkCancellation()
            return await exportPrepared(plan, to: destination, sources: Array(media.values), options: options,
                                        stage: { _ in }, progress: progress, spectrum: frames)
        } catch { return Task.isCancelled || error is CancellationError ? .cancelled : .failed(.export(String(describing: error))) }
    }
    /// Explicit test-only capability (SP-EXPORT-E4a, 2026-11-23): exports an ordinary timeline that contains Spectrum items through the
    /// production path (CompositionPlanner.plan → exportPrepared → SubtitleExporter.encode → Pump.videoStep), supplying the general
    /// timeline frame provider. Internal and compiled only in DEBUG: the app and the public `export` entry cannot reach it, and
    /// normal export continues to reject every plan that contains Spectrum items. The caller must supply finite limits
    /// (frame memory budget, per-frame and whole-job timeouts); there are no product defaults.
    static func exportSpectrumTimeline(_ timeline: Timeline, media: [UUID: MediaAsset], enabled: Bool, to destination: ExportDestination,
                                       limits: SpectrumTimelineExportLimits, options: Options = Options(),
                                       stage: @escaping @Sendable (ExportStage) async -> Void = { _ in },
                                       progress: @escaping @Sendable (Double) async -> Void = { _ in },
                                       profile: (@Sendable (SpectrumExportProfile) -> Void)? = nil,
                                       experimentalCompositor: ExperimentalCompositorOptions? = nil) async -> ExportOutcome {
        guard enabled else { return .failed(.export("Internal spectrum timeline export is disabled.")) }
        guard !InternalImagePreview.containsImages(timeline) else { return .failed(.export("스펙트럼 내보내기는 이미지 프로젝트를 아직 지원하지 않습니다.")) }
        let frames: SpectrumTimelineFrames
        do { frames = try SpectrumTimelineFrames(timeline: timeline, assets: Array(media.values), limits: limits) }
        catch { return .failed(.export(spectrumFailureText(error, timeline: timeline))) }
        // 단계 시간 집계(E4b): 끝난 뒤(성공·실패·취소 모두) 한 번 넘긴다. 결과에는 영향을 주지 않는다.
        let wallStart = SpectrumExportProfiler.now(), cpuStart = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        func report() {
            guard let profile, var p = frames.profiler?.snapshot else { return }
            p.exportWallNanos = SpectrumExportProfiler.now() - wallStart
            p.processCPUNanos = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - cpuStart
            profile(p)
        }
        let outcome: ExportOutcome
        do {
            var plan = try await CompositionPlanner.plan(timeline, media: media, settings: .m1)
            // SP-EXPORT-E4D-INTEGRATION-PILOT-45(DEBUG 시범): 시험이 명시적으로 고를 때만 같은 계획의 영상 합성을 실험 합성기로 바꾼다. 기본값 nil은 지금과 같다.
            if let experimentalCompositor { plan = try plan.replacingVideoComposition(withExperimental: experimentalCompositor) }
            try Task.checkCancellation()
            outcome = await exportPrepared(plan, to: destination, sources: Array(media.values), options: options, stage: stage, progress: progress, spectrum: frames)
        } catch {
            await frames.close()
            report()
            return Task.isCancelled || error is CancellationError ? .cancelled : .failed(.export(String(describing: error)))
        }
        await frames.close()   // 원본과 디코딩한 소리를 놓는다(성공·실패·취소 모두)
        report()
        // 쓰는 도중 공급기가 낸 오류는 펌프를 거치며 일반 실패 글이 된다 — 분류한 이유의 글로 바꾼다
        if case .failed(.export) = outcome, let cause = frames.lastError { return .failed(.export(spectrumFailureText(cause, timeline: timeline))) }
        return outcome
    }
    static func spectrumFailureText(_ error: Error, timeline: Timeline) -> String {
        let issues = SpectrumExportIssue.issues(for: error, timeline: timeline)
        return issues.isEmpty ? String(describing: error) : issues.map(\.message).joined(separator: " ")
    }
    /// SP-EXPORT-E4D-COLOR-S2A-129 (DEBUG only, EXPERIMENTAL): the ordinary plan with its video composition replaced by the S1
    /// source-normalizing compositor (SourceNormalizedComposition.swift), then the unchanged exportPrepared (subtitle-free session writer,
    /// verification, promotion). Internal; the public `export` entry and normal dispatch never reach it. Not an output colour policy (D2 open).
    static func exportSourceNormalizedDebug(_ timeline: Timeline, media: [UUID: MediaAsset], enabled: Bool, to destination: ExportDestination,
                                            diagnostics: SourceNormalizationLog? = nil, debugTopLayerOpacity: Double? = nil, options: Options = Options(),
                                            progress: @escaping @Sendable (Double) async -> Void = { _ in }) async -> ExportOutcome {
        guard enabled else { return .failed(.export("Internal source-normalized export is disabled.")) }
        do {
            let plan = try await CompositionPlanner.plan(timeline, media: media, settings: .m1)
            let normalized = try await plan.replacingVideoCompositionWithSourceNormalizer(diagnostics: diagnostics, debugTopLayerOpacity: debugTopLayerOpacity)
            try Task.checkCancellation()
            return await exportPrepared(normalized, to: destination, sources: Array(media.values), options: options, stage: { _ in }, progress: progress)
        } catch { return Task.isCancelled || error is CancellationError ? .cancelled : .failed(.export(String(describing: error))) }
    }
    #endif

    private static func exportPrepared(_ p: PlannedComposition, to d: ExportDestination, sources: [MediaAsset],
                                       options: Options, stage: @escaping @Sendable (ExportStage) async -> Void,
                                       progress: @escaping @Sendable (Double) async -> Void,
                                       imageIdentities: [URL:FileIdentity] = [:], spectrum: (any ExportFrameOverlay)? = nil) async -> ExportOutcome {
        let imageExport = !imageIdentities.isEmpty
        if p.imagePreviewOnly && !imageExport { return .failed(.export("내부 이미지 프리뷰 구성은 내보낼 수 없습니다.")) }
        func imageSafety() -> ExportFailure? {
            let dest = d.url.standardizedFileURL.resolvingSymlinksInPath(), destID = FileIdentity.of(dest)
            for (url, identity) in imageIdentities {
                if url.standardizedFileURL.resolvingSymlinksInPath() == dest || destID?.sameFile(as:identity) == true { return .destinationIsSource }
                if FileIdentity.of(url) != identity { return .export("내보내는 동안 이미지 원본이 바뀌었습니다.") }
            }
            return nil
        }
        if Task.isCancelled { return .cancelled }
        if let f = imageSafety() { return .failed(f) }
        if let f = validate(d, sources: sources) { return .failed(f) }
        // 스펙트럼(2026-10-25, SP-1A 1단계): 내보내기 그리기가 아직 없다 — 스펙트럼을 조용히 빼고 내보내지 않도록 대상 파일·임시 폴더 전에 거부한다.
        if !p.spectra.isEmpty && spectrum == nil {
            return .failed(.export("이 빌드는 스펙트럼을 아직 내보내지 못합니다(스펙트럼 \(p.spectra.count)개). 스펙트럼 없이 내보내려면 스펙트럼을 지우세요."))
        }
        // A-014: 영상 원본이 하나도 없으면(소리 파일만) 영상 트랙을 만들 수 없다 — 내보내지 않는다(앱은 미리 막는다)
        guard p.hasVideo else { return .failed(.export("영상이 있는 원본이 없습니다. 영상 파일을 하나 이상 가져오세요.")) }
        // 그려야 할 자막을 그리지 못하면(2026-10-23) 임시 파일·대상 파일을 건드리기 전에 거부한다. 빈 자막은 plan.subtitles에 없다.
        if let bad = Self.unrenderableSubtitle(p) {
            return .failed(.export("자막을 그릴 수 없어 내보내지 않았습니다(\(bad.start)프레임에서 시작하는 자막). 글을 줄이거나 글자 크기를 줄인 뒤 다시 내보내세요."))
        }
        // D-087 (task 260): the export executes from here on; one activity for this export, ended exactly once on every return path below
        // (declared before the temporary directory's defer, so it also covers the temporary-file cleanup).
        let activity = ExportActivity.begin()
        defer { activity.end() }
        let tempDir: URL
        do {
            tempDir = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: d.url, create: true)
        } catch { return .failed(.tempUnavailable(error.localizedDescription)) }
        log.info("export temp dir created")
        options.onTempDirectory?(tempDir)
        defer { try? FileManager.default.removeItem(at: tempDir) }   // 이 내보내기가 만든 임시 디렉터리만
        let tempFile = tempDir.appendingPathComponent("output.mp4")

        await stage(.encoding)
        let result: Result<Void, Error>
        if p.subtitles.isEmpty && !imageExport && spectrum == nil {
            // 자막이 없는 프로젝트: 지금까지의 내보내기 세션 경로 그대로
            let (r, injected) = await encodeWithSession(p, to: tempFile, options: options, progress: progress)
            if injected { return .failed(.injected) }
            result = r
        } else {
            // 자막이 있는 프로젝트: 구조 R(기본 합성기 리더 → 4:2:0 자막 → 쓰기, SubtitleExporter)
            do { try await SubtitleExporter.encode(p, to: tempFile, failAfterFraction: options.failAfterFraction, progress: progress, strictFrameGrid:imageExport, spectrum:spectrum); result = .success(()) }
            catch is SubtitleExporter.Injected { return .failed(.injected) }
            catch let e as ExportFailure { return .failed(e) }
            catch { result = .failure(error) }
        }
        switch result {
        case .failure(let e):
            if e is CancellationError || Task.isCancelled { return .cancelled }
            return .failed(.export(e.localizedDescription))
        case .success:
            break
        }
        if Task.isCancelled { return .cancelled }
        await stage(.finalizing)
        // 승격 전 검증
        do {
            let a = AVURLAsset(url: tempFile)
            let v = try await a.loadTracks(withMediaType: .video)
            guard v.count == 1 else { return .failed(.verification("video tracks \(v.count)")) }
            let r = try await v[0].load(.timeRange)
            let frames = p.settings.nearestFrame(r.duration)
            guard frames == p.durationFrames else { return .failed(.verification("frames \(frames) != \(p.durationFrames)")) }
            // 소리는 섞인 트랙 하나(여러 레인을 따로 쓴 파일은 첫 트랙만 들리므로 승격하지 않는다)
            let au = try await a.loadTracks(withMediaType: .audio)
            guard au.count == (p.hasAudio ? 1 : 0) else { return .failed(.verification("audio tracks \(au.count)")) }
        } catch { return .failed(.verification(error.localizedDescription)) }
        #if DEBUG
        await spectrum?.checkpoint(.promotionPreparation)
        #endif
        options.beforePromotion?()
        // 마무리(검증) 중 취소(CP-13): 승격 직전에 다시 본다. 취소했으면 결과를 옮기지 않고 임시 파일만 지운다.
        if Task.isCancelled { return .cancelled }
        if let f = imageSafety() { return .failed(f) }
        do { try spectrum?.validateSources() } catch { return .failed(.export(String(describing: error))) }
        let outcome = promote(tempFile, to: d, sources: sources)
        #if DEBUG
        if case .completed = outcome { await spectrum?.checkpoint(.promoted) }
        #endif
        if case .completed = outcome { await progress(1) }   // 검증·승격 성공 뒤에만 1.0
        return outcome
    }

    /// 자막 없는 프로젝트의 인코딩(내보내기 세션, AVAssetExportPreset1920x1080). 결과와 실패 주입 여부.
    static func encodeWithSession(_ p: PlannedComposition, to tempFile: URL, options: Options, progress: @escaping @Sendable (Double) async -> Void) async -> (Result<Void, Error>, Bool) {
        guard let session = AVAssetExportSession(asset: p.composition, presetName: AVAssetExportPreset1920x1080) else {
            return (.failure(ExportFailure.export("export session")), false)
        }
        session.videoComposition = p.renderingVideoComposition   // task 251: ProductFrameCompositor (BT.709 conversion, full edges)
        session.audioMix = p.audioMix   // 오디오 레인 음량(A-014)
        session.shouldOptimizeForNetworkUse = false
        let injected = OSAllocatedUnfairLock(initialState: false)
        let box = SessionBox(session: session)
        let exportTask = Task { try await box.session.export(to: tempFile, as: .mp4) }
        let watcher = Task {
            var last = 0.0
            for await st in box.session.states(updateInterval: 0.1) {
                if case .exporting(let pr) = st {
                    let f = pr.fractionCompleted
                    // 유한값만, [0, 0.99]로 제한, 줄어들지 않게(세션이 되돌린 값은 보고하지 않음)
                    if f.isFinite {
                        let v = min(max(f, 0), 1) * encodingProgressCap
                        if v >= last { last = v; await progress(v) }
                    }
                    if let ff = options.failAfterFraction, f >= ff {
                        injected.withLock { $0 = true }; exportTask.cancel(); break
                    }
                }
            }
        }
        let result: Result<Void, Error> = await withTaskCancellationHandler {
            do { try await exportTask.value; return .success(()) } catch { return .failure(error) }
        } onCancel: { exportTask.cancel() }
        watcher.cancel()
        _ = await watcher.value   // 진행률 보고가 끝난 뒤에 결과를 정한다(늦은 진행률이 결과 뒤에 오지 않게)
        return (result, injected.withLock { $0 })
    }

    static func promote(_ temp: URL, to d: ExportDestination, sources: [MediaAsset]) -> ExportOutcome {
        // 승격 직전에 다시 확인(원본 보호, 확인 뒤 변경)
        if let f = validate(d, sources: sources) {
            if f == .destinationExistsUnconfirmed { return .failed(.destinationAppeared) }
            return .failed(f)
        }
        if FileIdentity.of(d.url) == nil {
            // 새 대상: 배타적 이름 바꾸기. 그 사이 대상이 생겼으면 덮어쓰지 않는다.
            if renamex_np(temp.path, d.url.path, UInt32(RENAME_EXCL)) == 0 { return .completed(d.url) }
            let e = errno
            if e == EEXIST { return .failed(.destinationAppeared) }
            if e == EXDEV {
                do { try FileManager.default.moveItem(at: temp, to: d.url); return .completed(d.url) }
                catch { return .failed(.promotion(error.localizedDescription)) }
            }
            return .failed(.promotion("rename errno \(e)"))
        }
        do {
            _ = try FileManager.default.replaceItemAt(d.url, withItemAt: temp, backupItemName: nil, options: [])
            return .completed(d.url)
        } catch { return .failed(.promotion(error.localizedDescription)) }
    }
}

/// 안전성(@unchecked Sendable): 내보내기 세션은 설정을 끝낸 뒤에만 넘기고, 이후에는 export·states(문서상 스레드 안전한 진입점)만 부른다.
struct SessionBox: @unchecked Sendable { let session: AVAssetExportSession }
