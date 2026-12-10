import AVFoundation
import CoreVideo
import Foundation
import os

/// 자막이 있는 내보내기(2026-10-22, 구조 R, docs/SUBTITLE-DESIGN.md §41–§43). 자막이 없는 프로젝트는 지금까지의 내보내기 세션 경로를 그대로 쓴다.
/// 경로: 계획의 renderingVideoComposition(task 251: ProductFrameCompositor) 리더 → 타임라인 30 fps 격자의 모든 프레임으로 펼치기 → 자막 발자국 안만 4:2:0으로 합성 → AVAssetWriter.
/// - 리더 출력: 420v, 색 공간 709 선언(AVVideoColorPropertiesKey). task 251(소유자 승인 SDR 색 정책): 합성기가 원본마다 선언(없으면 정책 추정)된
///   원색·전달 함수·행렬로 해석해 BT.709로 실제 변환한 값을 내고 709로 태그한다(SourceColorPolicy, 내보내기 세션 경로와 같은 합성기).
///   그 전에는 기본 합성기가 601 코드값을 그대로 넘겨 709로만 태그됐다(§42의 알려진 제품 문제, task 250에서 수치화, task 251에서 재현).
/// - 펼치기: 프레임 k에는 PTS ≤ k/30(유리수 비교)인 마지막 리더 표본을 쓴다. 리더는 바뀌지 않은 프레임(원본 반복·빈틈 검정 이어짐)을
///   다시 내지 않고 표본 길이도 비어 있다(§40). 빈틈 시작에는 검정 표본이 오므로 앞 그림을 빈틈 위로 늘리지 않는다.
/// - 자막이 없는 프레임은 리더 버퍼를 그대로 다시 넣는다(같은 객체, 바꾸지 않음). 자막이 있는 프레임은 쓰기 풀의 새 버퍼에 복사한 뒤 그린다.
/// - 쓰기 설정(제품 출력 정책: 1920×1080, 30 fps, SDR, H.264/AAC MP4): H.264 High(레벨 자동), 평균 10 Mb/s, 키 프레임 최대 간격 30프레임(1초),
///   709 태그. AAC 48 kHz 스테레오 192 kb/s. 지금 내보내기 세션의 프리셋은 비트율을 문서로 밝히지 않아 같게 맞출 수 없다(의도한 차이, 보고함).
enum SubtitleExporter {
    static let log = Logger(subsystem: "dev.ontheframe.app", category: "subtitle-export")
    static let pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    nonisolated(unsafe) static let color709: [String: Any] = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                          AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]
    nonisolated(unsafe) static let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 1920, AVVideoHeightKey: 1080,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 10_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                                          AVVideoMaxKeyFrameIntervalKey: 30, AVVideoExpectedSourceFrameRateKey: 30, AVVideoAllowFrameReorderingKey: true],
        AVVideoColorPropertiesKey: color709]
    nonisolated(unsafe) static let audioSettings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000]
    nonisolated(unsafe) static let pcmSettings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2,
                                             AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false]

    struct Injected: Error {}

    /// D-086 (owner policy approval 2026-12-10, implemented in Task 260): the stage deadline of ordinary subtitle Export, in seconds.
    /// It is the existing Spectrum Export stage (per-frame step) deadline value: every existing Spectrum Export caller passes
    /// `stepTimeout: 30` (Task 257/258 harness `T258SelfTest.limits`, `SpectrumParitySelfTest`, `FullPreviewParitySelfTest`), which is also
    /// the upper bound `SpectrumExportControls` accepts (0.1...30). No new duration is introduced. Spectrum Export keeps the value its
    /// caller supplies (`ExportFrameOverlay.stepTimeout`).
    /// Meaning (same as the Spectrum stage deadline): progress = a source-frame read (`copyNextSampleBuffer` on the video queue) returning.
    /// The deadline is measured from the start of each read and cleared when that read returns, so it resets at every frame; the total
    /// elapsed time of the export is never compared with anything (ordinary Export has no whole-job deadline, unlike the caller-supplied
    /// Spectrum `jobTimeout`). Expiry sets the pump's terminal error and goes through the existing r3 path (`abortCompositor`, D-084).
    /// Not covered: a render that is executing (r3 waits for it), writer back-pressure, audio reads, writer finalization, decoder or
    /// framework-level stalls, and the subtitle-free `AVAssetExportSession` path.
    static let ordinaryStageDeadline: Double = 30
    #if DEBUG
    /// Engine-test override of `ordinaryStageDeadline` (so most deadline cases do not wait 30 s). nil = the product value.
    nonisolated(unsafe) static var testOrdinaryStageDeadline: Double?
    #endif
    static var effectiveOrdinaryStageDeadline: Double {
        #if DEBUG
        return testOrdinaryStageDeadline ?? ordinaryStageDeadline
        #else
        return ordinaryStageDeadline
        #endif
    }

    /// 쓰기. 취소는 작업(Task) 취소, 결과는 성공 또는 오류(CancellationError·Injected·그 밖)다. tempFile만 만든다.
    static func encode(_ p: PlannedComposition, to tempFile: URL, failAfterFraction: Double?, progress: @escaping @Sendable (Double) async -> Void, strictFrameGrid: Bool = false, spectrum: (any ExportFrameOverlay)? = nil) async throws {
        let n = p.durationFrames
        // 발자국은 자막 구간에 들어설 때 만들고 끝나면 버린다(2026-10-23 측정: 효과 자막 200개를 미리 만들면 내보내기 내내 약 118 MB를 붙잡았다)
        let footprints = FootprintWindow(p.subtitles)
        let reader = try AVAssetReader(asset: p.composition)
        var vs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: pixelFormat]
        vs[AVVideoColorPropertiesKey] = color709
        let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video), videoSettings: vs)
        vOut.videoComposition = p.renderingVideoComposition; vOut.alwaysCopiesSampleData = false
        reader.add(vOut)
        var aOut: AVAssetReaderAudioMixOutput?
        let aTracks = try await p.composition.loadTracks(withMediaType: .audio)
        if p.hasAudio, !aTracks.isEmpty {
            let o = AVAssetReaderAudioMixOutput(audioTracks: aTracks, audioSettings: pcmSettings)
            o.audioMix = p.audioMix; o.alwaysCopiesSampleData = false
            reader.add(o); aOut = o
        }
        let writer = try AVAssetWriter(outputURL: tempFile, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = false
        let vIn = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings); vIn.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: vIn, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: pixelFormat, kCVPixelBufferWidthKey as String: 1920, kCVPixelBufferHeightKey as String: 1080,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int]()])
        writer.add(vIn)
        let aIn = aOut.map { _ in AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings) }
        if let aIn { aIn.expectsMediaDataInRealTime = false; writer.add(aIn) }
        guard reader.startReading() else { throw reader.error ?? NSError(domain: "SubtitleExporter", code: 1) }
        guard writer.startWriting() else { reader.cancelReading(); throw writer.error ?? NSError(domain: "SubtitleExporter", code: 2) }
        writer.startSession(atSourceTime: .zero)

        let pump = Pump(n: n, strictFrameGrid:strictFrameGrid)
        let videoQueue = DispatchQueue(label: "dev.ontheframe.subtitle-export.video")
        let audioQueue = DispatchQueue(label: "dev.ontheframe.subtitle-export.audio")
        let started = ProcessInfo.processInfo.systemUptime
        let stageDeadline = spectrum?.stepTimeout ?? effectiveOrdinaryStageDeadline   // D-086: ordinary Export uses the existing Spectrum stage value
        // Task 259 r3: this reader output's own compositor instance, read once here (no concurrent AVFoundation access later).
        let compositor = vOut.customVideoCompositor as? ProductFrameCompositor
        if compositor == nil { log.error("subtitle export: rendering composition has no ProductFrameCompositor; terminal abort unavailable") }
        let io = IO(reader: reader, vOut: vOut, vIn: vIn, adaptor: adaptor, aOut: aOut, aIn: aIn, compositor: compositor)
        let watcher = Task {   // 진행률: 쓴 프레임 수 / 전체 × 0.99(줄어들지 않게)
            var last = -1
            while !Task.isCancelled {
                let k = pump.written
                if k != last { last = k; await progress(Double(k) / Double(max(1, n)) * ExportService.encodingProgressCap) }
                if let f = failAfterFraction, Double(k) / Double(max(1, n)) >= f { pump.fail(Injected()) }
                if let spectrum, ProcessInfo.processInfo.systemUptime - started > spectrum.jobTimeout {   // caller-supplied Spectrum job deadline only
                    pump.fail(ExportFailure.export("Internal spectrum job deadline exceeded."))
                }
                pump.checkFrameDeadline(stageDeadline, spectrum: spectrum != nil)   // D-086: both paths (stage deadline, never total elapsed time)
                if pump.error != nil { pump.wakeAfterFailure() }
                // Task 259 r3: any terminal error (cancellation, deadline, injected or pump failure) aborts this export's compositor requests once.
                if pump.error != nil { pump.abortCompositor(io) }
                if pump.finished { break }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                let group = DispatchGroup()
                group.enter()
                pump.videoWake = { videoQueue.async { pump.videoStep(io, footprints, spectrum, videoQueue) { group.leave() } } }
                io.vIn.requestMediaDataWhenReady(on: videoQueue) {
                    pump.videoStep(io, footprints, spectrum, videoQueue) { group.leave() }
                }
                if io.aIn != nil {
                    group.enter()
                    pump.audioWake = { audioQueue.async { pump.audioStep(io) { group.leave() } } }
                    io.aIn!.requestMediaDataWhenReady(on: audioQueue) {
                        pump.audioStep(io) { group.leave() }
                    }
                }
                group.notify(queue: DispatchQueue(label: "dev.ontheframe.subtitle-export.done")) { cont.resume() }
            }
        } onCancel: { pump.cancel(); pump.abortCompositor(io); if spectrum != nil { pump.wakeAfterFailure() } }
        pump.markFinished()
        pump.videoWake = nil; pump.audioWake = nil
        watcher.cancel(); _ = await watcher.value
        if let e = pump.error {
            writer.cancelWriting(); reader.cancelReading()
            throw e
        }
        if reader.status == .failed { writer.cancelWriting(); throw reader.error ?? NSError(domain: "SubtitleExporter", code: 3) }
        #if DEBUG
        await spectrum?.checkpoint(.beforeFinalization)
        #endif
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(n), timescale: 30))
        if let spectrum {
            let box = WriterFinalization(writer: writer)
            let remaining = max(0, spectrum.jobTimeout - (ProcessInfo.processInfo.systemUptime - started))
            let finalizer = Task {
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
                if !Task.isCancelled { box.cancel(deadline: true) }
            }
            await withTaskCancellationHandler(operation: {
                #if DEBUG
                await spectrum.checkpoint(.finalizationPending)
                #endif
                await box.finish()
            }, onCancel: { box.cancel() })
            finalizer.cancel(); _ = await finalizer.value
            try Task.checkCancellation()
            if box.deadlineExceeded { throw ExportFailure.export("Internal spectrum finalization deadline exceeded.") }
        } else {
            await writer.finishWriting()
        }
        guard writer.status == .completed else { throw writer.error ?? NSError(domain: "SubtitleExporter", code: 4) }
        #if DEBUG
        await spectrum?.checkpoint(.afterFinalization)
        #endif
        log.info("subtitle export wrote \(n) frames, reader samples \(pump.readerSamples)")
    }

    /// 안전성(@unchecked Sendable): 각 입력은 자기 직렬 큐에서만 쓴다. 설정은 시작 전에 끝난다.
    /// Serializes finish initiation against cancellation. AVAssetWriter throws an Objective-C
    /// exception if finishWriting is invoked after cancelWriting; Task checks alone race.
    final class WriterFinalization: @unchecked Sendable {
        private let writer: AVAssetWriter
        private let lock = NSLock()
        private var timedOut = false, finishStarted = false
        init(writer: AVAssetWriter) { self.writer = writer }
        var deadlineExceeded: Bool { lock.withLock { timedOut } }
        func cancel(deadline: Bool = false) {
            lock.withLock {
                if deadline { timedOut = true }
                // Cancelling a native finish already in flight can leave the writer in
                // .writing without invoking its completion (reproduced by SP-4A-04).
                // Drain that finish; the caller still rejects cancellation/timeout before promotion.
                if !finishStarted && writer.status == .writing { writer.cancelWriting() }
            }
        }
        func finish() async {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                lock.withLock {
                    guard writer.status == .writing else { continuation.resume(); return }
                    finishStarted = true
                    writer.finishWriting { continuation.resume() }
                }
            }
        }
    }
    struct IO: @unchecked Sendable {
        let reader: AVAssetReader, vOut: AVAssetReaderVideoCompositionOutput, vIn: AVAssetWriterInput, adaptor: AVAssetWriterInputPixelBufferAdaptor
        let aOut: AVAssetReaderAudioMixOutput?, aIn: AVAssetWriterInput?
        var compositor: ProductFrameCompositor? = nil   // Task 259 r3: owned by vOut; nil = no abort (other compositors, test pumps)
    }

    /// 쓰기 상태(잠금으로 보호). 영상 단계는 영상 큐에서만, 소리 단계는 소리 큐에서만 부른다.
    final class Pump: @unchecked Sendable {
        let n: Int
        let strictFrameGrid: Bool
        private let lock = NSLock()
        private var _error: Error?, _written = 0, _finished = false
        var readerSamples = 0
        private var k = 0, current: CVPixelBuffer?, currentTime = CMTime.invalid, next: (CMTime, CVPixelBuffer)?, primed = false, videoDone = false, audioDone = false
        /// Monotonic seconds for the stage deadline (systemUptime; a controlled clock in tests).
        let clock: @Sendable () -> Double
        init(n: Int, strictFrameGrid: Bool = false, clock: @escaping @Sendable () -> Double = { ProcessInfo.processInfo.systemUptime }) {
            self.n = n; self.strictFrameGrid = strictFrameGrid; self.clock = clock
        }
        var error: Error? { lock.lock(); defer { lock.unlock() }; return _error }
        var written: Int { lock.lock(); defer { lock.unlock() }; return _written }
        var finished: Bool { lock.lock(); defer { lock.unlock() }; return _finished }
        func markFinished() { lock.lock(); _finished = true; lock.unlock() }
        func fail(_ e: Error) { lock.lock(); if _error == nil { _error = e }; lock.unlock() }
        func cancel() { fail(CancellationError()) }

        private func nextSample(_ io: IO) -> (CMTime, CVPixelBuffer)? {
            // Task 259 r3: a read is part of the frame step; the Spectrum frame deadline (existing stepTimeout) also covers it (checkFrameDeadline).
            beginRead()
            defer { endRead() }
            while let sb = io.vOut.copyNextSampleBuffer() {
                guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
                readerSamples += 1
                return (CMSampleBufferGetPresentationTimeStamp(sb), pb)
            }
            return nil
        }
        // Wake closures are installed before callbacks; access is lock-protected for cancellation.
        private var _videoWake: (() -> Void)?, _audioWake: (() -> Void)?
        var videoWake: (() -> Void)? { get { lock.withLock { _videoWake } } set { lock.withLock { _videoWake = newValue } } }
        var audioWake: (() -> Void)? { get { lock.withLock { _audioWake } } set { lock.withLock { _audioWake = newValue } } }
        private var waitingSince: Double?
        private var readingSince: Double?     // Task 259 r3: set while the video queue is inside copyNextSampleBuffer
        private var abortRequested = false
        private let abortQueue = DispatchQueue(label: "dev.ontheframe.subtitle-export.abort")   // one per export (one Pump per encode)
        private var preparing = false, prepared = false
        private var spectrumFootprints: [SubtitleFootprint] = []   // 아래에서 위 차례(자막보다 아래)
        private var prepareTask: Task<Void, Never>?
        #if DEBUG
        private var writerNotReadySince: UInt64?   // 단계 시간 집계용(영상 큐에서만 쓴다)
        #endif
        /// A source-frame read starts / returned (D-086 progress points; the stage deadline is measured per read).
        func beginRead() { lock.withLock { readingSince = clock() } }
        func endRead() { lock.withLock { readingSince = nil; _completedReads += 1 } }
        private var _completedReads = 0
        var completedReads: Int { lock.withLock { _completedReads } }
        /// Stage deadline check (watcher, every 50 ms). Only an outstanding Spectrum preparation or an outstanding source read is timed;
        /// a read that returned clears its timer. Spectrum messages are unchanged; ordinary Export (D-086) reports its own message.
        func checkFrameDeadline(_ seconds: Double, spectrum: Bool = true) {
            lock.withLock {
                let now = clock()
                if let start = waitingSince, now - start > seconds, _error == nil {
                    _error = ExportFailure.export("Internal spectrum frame deadline exceeded.")
                }
                if let start = readingSince, now - start > seconds, _error == nil {
                    _error = ExportFailure.export(spectrum ? "Internal spectrum frame deadline exceeded while reading a source frame."
                                                           : "Export stage deadline exceeded while reading a source frame.")
                }
            }
        }
        func wakeAfterFailure() { videoWake?(); audioWake?() }
        /// Task 259 r3 (owner approval 2026-12-10): after a terminal error exists, finish this export's outstanding compositor requests once,
        /// on this export's own serial queue (never on the cancelling thread or the pump queues: `abortOutstandingRequests` waits for a render
        /// that is executing). A video step blocked in copyNextSampleBuffer on an unanswered request then returns, observes the error and
        /// finishes; reader/writer teardown stays where it was (after the pump ended, on the encode task). No-op without an error.
        func abortCompositor(_ io: IO) {
            let reason: String? = lock.withLock {
                guard let e = _error, !abortRequested else { return nil }
                abortRequested = true; return "\(e)"
            }
            guard let reason, let c = io.compositor else { return }
            abortQueue.async { c.abortOutstandingRequests(reason: reason) }
        }
        var compositorAbortRequested: Bool { lock.withLock { abortRequested } }
        func videoStep(_ io: IO, _ footprints: FootprintWindow, _ spectrum: (any ExportFrameOverlay)?, _ queue: DispatchQueue, done: @escaping @Sendable () -> Void) {
            func finish() { if !videoDone { videoDone = true; io.vIn.markAsFinished(); done() } }
            #if DEBUG
            let profiler = spectrum?.profiler
            if let since = writerNotReadySince { writerNotReadySince = nil; profiler?.record(.writerWait, since: since) }
            #endif
            if error != nil { prepareTask?.cancel(); spectrumFootprints = []; finish(); return }
            if videoDone || preparing { return }
            #if DEBUG
            if spectrum?.pausesWriter(at: k) == true { return }
            #endif
            if !primed { primed = true; next = nextSample(io) }
            while io.vIn.isReadyForMoreMediaData && !videoDone {
                if error != nil { finish(); return }
                if k >= n { finish(); return }
                if let spectrum, !prepared {
                    preparing = true
                    lock.withLock { waitingSince = clock() }
                    let frame = k
                    #if DEBUG
                    let asked = SpectrumExportProfiler.now()
                    #endif
                    prepareTask = Task.detached {
                        let result: Result<[SubtitleFootprint], Error>
                        do { result = .success(try await spectrum.prepareFootprints(frame)) } catch { result = .failure(error) }
                        queue.async {
                            #if DEBUG
                            profiler?.record(.prepareWait, since: asked)
                            #endif
                            self.preparing = false; self.prepareTask = nil
                            self.lock.withLock { self.waitingSince = nil }
                            guard !self.videoDone else { return }
                            switch result {
                            case .success(let layers): self.spectrumFootprints = layers; self.prepared = true
                            case .failure(let error): self.fail(error)
                            }
                            self.videoStep(io, footprints, spectrum, queue, done: done)
                        }
                    }
                    return
                }
                let t = CMTime(value: CMTimeValue(k), timescale: 30)
                #if DEBUG
                let sourceStart = SpectrumExportProfiler.now()
                #endif
                while let s = next, CMTimeCompare(s.0, t) <= 0 { current = s.1; currentTime = s.0; next = nextSample(io) }
                #if DEBUG
                profiler?.record(.sourceFrame, since: sourceStart)
                #endif
                // Task 259 r3: a read that returned because the export was aborted (terminal error) must not write another frame.
                if error != nil { finish(); return }
                if strictFrameGrid && CMTimeCompare(currentTime,t) != 0 {
                    fail(ExportFailure.export("이미지 합성 프레임 PTS가 다릅니다(\(k)).")); finish(); return
                }
                guard let src = current else { fail(ExportFailure.export("영상 프레임 \(k)을 만들지 못했습니다(합성 출력 없음).")); finish(); return }
                guard CVPixelBufferGetPixelFormatType(src) == SubtitleExporter.pixelFormat, CVPixelBufferGetWidth(src) == 1920, CVPixelBufferGetHeight(src) == 1080 else {
                    fail(ExportFailure.export("합성 출력 형식이 예상과 다릅니다(프레임 \(k)).")); finish(); return
                }
                var out = src
                let vis = footprints.visible(at: k)
                if !vis.isEmpty || !spectrumFootprints.isEmpty {
                    #if DEBUG
                    let copyStart = SpectrumExportProfiler.now()
                    #endif
                    var o: CVPixelBuffer?
                    guard let pool = io.adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &o) == kCVReturnSuccess, let ob = o,
                          CVPixelBufferGetPixelFormatType(ob) == SubtitleExporter.pixelFormat else { fail(ExportFailure.export("자막 프레임 버퍼를 만들지 못했습니다.")); finish(); return }
                    SubtitleFootprint.copyPlanes(src, ob)
                    #if DEBUG
                    profiler?.record(.frameCopy, since: copyStart)
                    let compositeStart = SpectrumExportProfiler.now()
                    #endif
                    CVPixelBufferLockBaseAddress(ob, [])
                    for f in spectrumFootprints { f.composite(ob) }
                    for f in vis { f.composite(ob) }
                    CVPixelBufferUnlockBaseAddress(ob, [])
                    #if DEBUG
                    profiler?.record(.composite, since: compositeStart)
                    #endif
                    CVBufferPropagateAttachments(src, ob)
                    out = ob
                }
                spectrum?.composed(k, source: src, output: out)
                // 출력 태그는 709(쓰기 설정)다. 버퍼 첨부도 709로 맞춰 쓰기 쪽이 다른 행렬로 바꾸지 않게 한다(값은 그대로, §42).
                CVBufferSetAttachment(out, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
                CVBufferSetAttachment(out, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
                CVBufferSetAttachment(out, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2, .shouldPropagate)
                #if DEBUG
                let appendStart = SpectrumExportProfiler.now()
                #endif
                let appended = io.adaptor.append(out, withPresentationTime: t)
                #if DEBUG
                profiler?.record(.append, since: appendStart)
                #endif
                if !appended { fail(ExportFailure.export("프레임 \(k)을 쓰지 못했습니다.")); finish(); return }
                spectrumFootprints = []; prepared = false
                k += 1
                lock.lock(); _written = k; lock.unlock()
            }
            #if DEBUG
            if !videoDone && !io.vIn.isReadyForMoreMediaData { writerNotReadySince = SpectrumExportProfiler.now() }
            #endif
        }
        func audioStep(_ io: IO, done: () -> Void) {
            func finish() { if !audioDone { audioDone = true; io.aIn!.markAsFinished(); done() } }
            if error != nil { finish(); return }
            while io.aIn!.isReadyForMoreMediaData && !audioDone {
                if error != nil { finish(); return }
                guard let sb = io.aOut!.copyNextSampleBuffer() else { finish(); return }
                if !io.aIn!.append(sb) { fail(ExportFailure.export("소리를 쓰지 못했습니다.")); finish(); return }
            }
        }
    }
}

/// 보이는 자막의 발자국만 들고 있는 창(2026-10-23). 프레임은 0부터 차례로 온다(영상 큐에서만 씀).
/// 자막 구간 [start, end)에 들어서면 발자국을 만들고 끝나면 버린다. 합성 순서는 그리기 순서(입력 차례) 그대로다.
final class FootprintWindow: @unchecked Sendable {
    private let items: [(order: Int, item: SubtitleItem)]
    private var nextIndex = 0
    private var active: [(order: Int, footprint: SubtitleFootprint)] = []
    /// 한꺼번에 들고 있던 발자국 수의 최대(시험·기록용)
    private(set) var peak = 0
    init(_ subtitles: [SubtitleItem]) {
        items = subtitles.enumerated().map { ($0.offset, $0.element) }.sorted { ($0.item.start, $0.order) < ($1.item.start, $1.order) }
    }
    func visible(at k: Int) -> [SubtitleFootprint] {
        active.removeAll { $0.footprint.end <= k }
        var added = false
        while nextIndex < items.count, items[nextIndex].item.start <= k {
            let (order, item) = items[nextIndex]; nextIndex += 1
            if item.end > k { active.append((order, SubtitleFootprint(item, SubtitleRenderer.shared.raster(item)))); added = true }
        }
        if added { active.sort { $0.order < $1.order } }
        peak = max(peak, active.count)
        return active.map(\.footprint)
    }
}

/// 자막 한 항목의 4:2:0 합성 발자국(709 계수, 비디오 범위, 색차 위치 Left). 영상 표본은 RGB로 바꾸지 않는다(§36·§37).
/// 미리 곱한 래스터 값에서 바로: a·Y_sub = 16a + 219·Y′(R_p, G_p, B_p), a·C_sub = 128a + 224·(B_p − Y′_p)/1.8556 등(알파 한 번, §37.4).
/// Y_out = Y·(1 − a) + a·Y_sub. 색차는 열 2k−1, 2k, 2k+1(1/4, 1/2, 1/4) × 행 2j, 2j+1(1/2씩)의 알파 가중으로 섞는다.
/// 발자국 밖(밝기: a > 0이 아닌 화소, 색차: 6위치 모두 a = 0)은 쓰지 않는다. 화면 밖 부분은 버린다.
struct SubtitleFootprint: Sendable {
    let start: Int, end: Int
    let yIdx: [Int32], ya: [Float], yaSub: [Float]
    let cIdx: [Int32], cWA: [Float], cWACb: [Float], cWACr: [Float]
    static let w = 1920, h = 1080, cw = 960, ch = 540, kr = 0.2126, kb = 0.0722

    init(_ item: SubtitleItem, _ r: SubtitleRaster) {
        start = item.start; end = item.end
        let img = r.image, iw = img.width, ih = img.height, bpr = img.bytesPerRow
        let x0 = Int(r.drawRect.minX), y0 = Int(r.drawRect.minY)   // 그림은 칠한 부분만 잘라 낸 것(drawRect, 2026-10-23)
        let data = img.dataProvider!.data! as Data
        // 사각형 안 지역 배열(화면 밖은 0)
        var A = [Double](repeating: 0, count: iw * ih), AY = A, ACb = A, ACr = A
        var yIdx: [Int32] = [], ya: [Float] = [], yaSub: [Float] = []
        data.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            for y in 0..<ih { for x in 0..<iw {
                let fx = x0 + x, fy = y0 + y
                guard fx >= 0, fx < Self.w, fy >= 0, fy < Self.h else { continue }
                let o = y * bpr + x * 4
                guard p[o + 3] > 0 else { continue }
                let a = Double(p[o + 3]) / 255, rp = Double(p[o + 2]) / 255, gp = Double(p[o + 1]) / 255, bp = Double(p[o]) / 255
                let yp = Self.kr * rp + (1 - Self.kr - Self.kb) * gp + Self.kb * bp
                let i = y * iw + x
                A[i] = a; AY[i] = 16 * a + 219 * yp
                ACb[i] = 128 * a + 224 * (bp - yp) / (2 * (1 - Self.kb)); ACr[i] = 128 * a + 224 * (rp - yp) / (2 * (1 - Self.kr))
                yIdx.append(Int32(fy * Self.w + fx)); ya.append(Float(a)); yaSub.append(Float(AY[i]))
            } }
        }
        var cIdx: [Int32] = [], cWA: [Float] = [], cWACb: [Float] = [], cWACr: [Float] = []
        let k0 = max(0, (x0 - 1) / 2 - 1), k1 = min(Self.cw - 1, (x0 + iw + 1) / 2 + 1), j0 = max(0, y0 / 2 - 1), j1 = min(Self.ch - 1, (y0 + ih) / 2 + 1)
        if k0 <= k1 && j0 <= j1 {
            for j in j0...j1 { for k in k0...k1 {
                var swa = 0.0, scb = 0.0, scr = 0.0, any = false
                for (dx, wx) in [(-1, 0.25), (0, 0.5), (1, 0.25)] { for dy in 0...1 {
                    let x = 2 * k + dx - x0, y = 2 * j + dy - y0
                    guard x >= 0, x < iw, y >= 0, y < ih, 2 * k + dx >= 0, 2 * k + dx < Self.w else { continue }
                    let i = y * iw + x; guard A[i] > 0 else { continue }
                    any = true; swa += wx * 0.5 * A[i]; scb += wx * 0.5 * ACb[i]; scr += wx * 0.5 * ACr[i]
                } }
                if any { cIdx.append(Int32(j * Self.cw + k)); cWA.append(Float(swa)); cWACb.append(Float(scb)); cWACr.append(Float(scr)) }
            } }
        }
        self.yIdx = yIdx; self.ya = ya; self.yaSub = yaSub; self.cIdx = cIdx; self.cWA = cWA; self.cWACb = cWACb; self.cWACr = cWACr
    }
    func visible(_ k: Int) -> Bool { k >= start && k < end }
    /// 잠근 420v 버퍼에 쓴다
    func composite(_ out: CVPixelBuffer) {
        let y = CVPixelBufferGetBaseAddressOfPlane(out, 0)!.assumingMemoryBound(to: UInt8.self), ybpr = CVPixelBufferGetBytesPerRowOfPlane(out, 0)
        let c = CVPixelBufferGetBaseAddressOfPlane(out, 1)!.assumingMemoryBound(to: UInt8.self), cbpr = CVPixelBufferGetBytesPerRowOfPlane(out, 1)
        @inline(__always) func clamp(_ v: Float) -> UInt8 { UInt8(max(0, min(255, v.rounded()))) }
        for t in 0..<yIdx.count {
            let i = Int(yIdx[t]), q = y + (i / Self.w) * ybpr + i % Self.w
            q.pointee = clamp(Float(q.pointee) * (1 - ya[t]) + yaSub[t])
        }
        for t in 0..<cIdx.count {
            let i = Int(cIdx[t]), q = c + (i / Self.cw) * cbpr + 2 * (i % Self.cw)
            q[0] = clamp(Float(q[0]) * (1 - cWA[t]) + cWACb[t]); q[1] = clamp(Float(q[1]) * (1 - cWA[t]) + cWACr[t])
        }
    }
    /// 420v 활성 바이트 복사(행 끝 채움 제외)
    static func copyPlanes(_ src: CVPixelBuffer, _ dst: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(src, .readOnly); CVPixelBufferLockBaseAddress(dst, [])
        for plane in 0..<2 {
            let sb = CVPixelBufferGetBaseAddressOfPlane(src, plane)!, db = CVPixelBufferGetBaseAddressOfPlane(dst, plane)!
            let sbpr = CVPixelBufferGetBytesPerRowOfPlane(src, plane), dbpr = CVPixelBufferGetBytesPerRowOfPlane(dst, plane)
            let bytes = CVPixelBufferGetWidthOfPlane(src, plane) * (plane == 0 ? 1 : 2)
            for r in 0..<CVPixelBufferGetHeightOfPlane(src, plane) { memcpy(db + r * dbpr, sb + r * sbpr, bytes) }
        }
        CVPixelBufferUnlockBaseAddress(dst, []); CVPixelBufferUnlockBaseAddress(src, .readOnly)
    }
}
