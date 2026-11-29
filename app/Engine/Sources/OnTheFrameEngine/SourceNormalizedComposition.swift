#if DEBUG
import AVFoundation
import CoreImage
import CoreMedia
import Foundation
import QuartzCore

/// SP-EXPORT-E4D-COLOR-S2A-129 — DEBUG ONLY, EXPERIMENTAL. Connects the verified S1 `SourceColorNormalizer` to the real Export pipeline for
/// diagnostics. Ordinary Preview and Export never call this; the only entry is `ExportService.exportSourceNormalizedDebug` (internal, DEBUG).
///
/// The plan comes from `CompositionPlanner.plan` unchanged (no timeline arithmetic is duplicated). Only its video composition is replaced:
/// each planner instruction (one per layered segment) is copied with the same time range, layer tracks and transforms, and every layer gets
/// the colour declaration of the source track that the composition track segment at that instruction maps to (`segment(forTrackTime:)` →
/// source URL + source track ID → that track's format-description extensions). Declarations never come from a composited buffer, a monitor
/// profile or a guess: missing, ambiguous, full-range or unsupported declarations reject the whole plan (S1 rules; D6 open).
/// Each output frame = S1 render of the source 420v frames (bottom layer first) over black into a BT.709-tagged 420v buffer.
/// Transfer convention: EXPERIMENTAL Apple γ≈1.961 (D2 open). Not an output colour policy.
/// S2B-130: several tagged sources per plan (each layer keeps its own source-track declaration) and an optional DEBUG experimental top-layer
/// opacity for overlap diagnostics (the product timeline has no opacity; D3 open).
/// S2B-134: the compositor declares `canConformColorOfSourceFrames` (tasks 131–133: without it, source buffers after a source transition kept
/// the first source's colour attachments while the pixels were the new source's). Every source buffer is checked against the expected
/// provenance (the segment-mapped source track declaration) before S1: primaries, transfer, matrix and 420v video range must all match,
/// otherwise the request is rejected with both values recorded (nothing is overwritten). The video composition colour properties stay nil.
/// Scope: one video lane of explicitly tagged clips; subtitles, Spectrum, still images, transform ramps and render sizes other than
/// 1920×1080 are rejected. Layer edges use plain Core Image placement (no S1b edge snapping); exact for integer-aligned placements only.
final class SourceNormalizedInstruction: NSObject, AVVideoCompositionInstructionProtocol, @unchecked Sendable {
    struct Layer: Sendable {
        let trackID: CMPersistentTrackID
        let transform: CGAffineTransform
        let declaration: SourceColorDeclaration
        let sourceFile: String
        /// 1 except for the S2B DEBUG experimental top-layer opacity (the product model has no opacity).
        let opacity: Double
        /// Source time of the segment at the instruction start (segment mapping; provenance record).
        let sourceStart: CMTime
    }
    let timeRange: CMTimeRange
    let enablePostProcessing = false
    let containsTweening = false
    let requiredSourceTrackIDs: [NSValue]?
    let passthroughTrackID = kCMPersistentTrackID_Invalid
    /// Top layer first (planner / AVFoundation order).
    let layers: [Layer]
    let log: SourceNormalizationLog?
    /// SP-EXPORT-E4D-SHARED-CORE-145 (DEBUG proof): immutable render snapshot carried with the instruction; nil = previous S1/S2B behaviour.
    let snapshot: RenderSnapshot?
    init(timeRange: CMTimeRange, layers: [Layer], log: SourceNormalizationLog?, snapshot: RenderSnapshot? = nil) {
        self.timeRange = timeRange; self.layers = layers; self.log = log; self.snapshot = snapshot
        requiredSourceTrackIDs = layers.isEmpty ? nil : layers.map { NSNumber(value: $0.trackID) }
    }
}

enum SourceNormalizedCompositionError: Error, CustomStringConvertible {
    case unsupported(String), declaration(String), render(String)
    var description: String {
        switch self {
        case .unsupported(let s): return "source-normalized composition: unsupported \(s)"
        case .declaration(let s): return "source-normalized composition: declaration \(s)"
        case .render(let s): return "source-normalized composition: \(s)"
        }
    }
}

/// Diagnostics (lock-protected). One entry per rendered frame; instruction declarations are recorded when the composition is built.
final class SourceNormalizationLog: @unchecked Sendable {
    /// One source buffer as received at the compositor entry, before S1. `qtMovieTimeCompositionTime` is the buffer's kCVBufferMovieTimeKey,
    /// which tasks 131–133 showed to be the composition time (not an observed source PTS).
    struct SourceObservation: Sendable {
        let trackID: CMPersistentTrackID
        let qtMovieTimeCompositionTime: CMTime?
        let bufferPrimaries: String?, bufferTransfer: String?, bufferMatrix: String?, pixelFormat: OSType
        let expected: String          // provenance: source file, source start of the segment, declaration
        let inspection: String?       // DEBUG hook output (harness-specific reading of the source pixels), nil without a hook
    }
    struct Frame: Sendable {
        let time: CMTime
        let sources: [SourceObservation]
        let renderMilliseconds: Double
        /// S2B-136: order in which AVFoundation handed this request to startRequest (0-based; diagnostic only).
        var requestSequence: Int = -1
        /// S2B-136: output inspector result for this request's output buffer (nil without a hook or when the hook skips the frame).
        var outputCapture: String? = nil
    }
    struct InstructionRecord: Sendable { let start: CMTime; let duration: CMTime; let layers: [(trackID: CMPersistentTrackID, sourceFile: String, declaration: SourceColorDeclaration, sourceStart: CMTime, opacity: Double)] }
    private let lock = NSLock()
    private var frames: [Frame] = [], instructions: [InstructionRecord] = [], errors: [String] = []
    private var finished = 0, cancelled = 0, failed = 0
    private var diagnostics: NormalizationDiagnostics?
    private var inspector: (@Sendable (CMPersistentTrackID, CVPixelBuffer) -> String)?
    init() {}
    /// DEBUG diagnostic hook: reads a source buffer before normalization (read-only; must not modify the buffer or its attachments).
    func setSourceInspector(_ f: @escaping @Sendable (CMPersistentTrackID, CVPixelBuffer) -> String) { lock.lock(); inspector = f; lock.unlock() }
    func inspect(_ id: CMPersistentTrackID, _ pb: CVPixelBuffer) -> String? { lock.lock(); let f = inspector; lock.unlock(); return f?(id, pb) }
    /// S2B-136 DEBUG diagnostic hook: reads the composed output buffer after the S1 render returned and before the request is finished
    /// (read-only; must not modify the buffer, its attachments or the request). Arguments: composition time, request sequence, output buffer.
    private var outputInspector: (@Sendable (CMTime, Int, CVPixelBuffer) -> String?)?
    func setOutputInspector(_ f: @escaping @Sendable (CMTime, Int, CVPixelBuffer) -> String?) { lock.lock(); outputInspector = f; lock.unlock() }
    func inspectOutput(_ t: CMTime, _ seq: Int, _ pb: CVPixelBuffer) -> String? { lock.lock(); let f = outputInspector; lock.unlock(); return f?(t, seq, pb) }
    func addInstruction(_ r: InstructionRecord) { lock.lock(); instructions.append(r); lock.unlock() }
    func add(_ f: Frame, _ d: NormalizationDiagnostics) { lock.lock(); frames.append(f); if diagnostics == nil { diagnostics = d }; lock.unlock() }
    func error(_ s: String) { lock.lock(); errors.append(s); lock.unlock() }
    func end(_ o: String) { lock.lock(); if o == "finished" { finished += 1 } else if o == "cancelled" { cancelled += 1 } else { failed += 1 }; lock.unlock() }
    var snapshot: (frames: [Frame], instructions: [InstructionRecord], errors: [String], finished: Int, cancelled: Int, failed: Int, diagnostics: NormalizationDiagnostics?) {
        lock.lock(); defer { lock.unlock() }; return (frames, instructions, errors, finished, cancelled, failed, diagnostics)
    }
}

final class SourceNormalizingCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    /// S2B-134: the composition engine does not convert source buffers that meet this compositor's requirements (420v, SDR); see file header.
    var canConformColorOfSourceFrames: Bool { true }
    let sourcePixelBufferAttributes: [String: any Sendable]? = [kCVPixelBufferPixelFormatTypeKey as String: [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]]
    let requiredPixelBufferAttributesForRenderContext: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int](),
    ]
    private let queue = DispatchQueue(label: "dev.ontheframe.source-normalizing-compositor")
    private let lock = NSLock()
    private var renderContext: AVVideoCompositionRenderContext?
    private var generation = 0
    /// S2B-136: arrival order of requests (diagnostic only; guarded by `lock`).
    private var requestCount = 0
    /// Used only on `queue` (S1 normalizer is not thread-safe).
    private var normalizer: SourceColorNormalizer?

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { lock.lock(); renderContext = newRenderContext; lock.unlock() }
    private func current(_ gen: Int) -> Bool { lock.lock(); defer { lock.unlock() }; return generation == gen }

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        lock.lock(); let gen = generation; let seq = requestCount; requestCount += 1; lock.unlock()
        let box = SourceNormalizedRequestBox(request: request)
        queue.async { [self] in process(box.request, generation: gen, sequence: seq) }
    }

    private func process(_ r: AVAsynchronousVideoCompositionRequest, generation gen: Int, sequence seq: Int) {
        guard let ins = r.videoCompositionInstruction as? SourceNormalizedInstruction else {
            r.finish(with: SourceNormalizedCompositionError.render("unexpected instruction")); return
        }
        let log = ins.log
        if !current(gen) { log?.end("cancelled"); r.finishCancelledRequest(); return }
        lock.lock(); let ctx = renderContext; lock.unlock()
        guard let ctx, let out = ctx.newPixelBuffer() else {
            log?.error("no output buffer at \(r.compositionTime.seconds)"); log?.end("failed")
            r.finish(with: SourceNormalizedCompositionError.render("no output buffer")); return
        }
        let t0 = CACurrentMediaTime()
        var layers: [NormalizerLayer] = [], sources: [SourceNormalizationLog.SourceObservation] = []
        for l in ins.layers.reversed() {   // bottom layer first
            guard let src = r.sourceFrame(byTrackID: l.trackID) else {
                log?.error("source frame nil, track \(l.trackID) at \(r.compositionTime.seconds)"); log?.end("failed")
                r.finish(with: SourceNormalizedCompositionError.render("source frame missing (track \(l.trackID))")); return
            }
            func tag(_ k: CFString) -> String? { var mode = CVAttachmentMode.shouldPropagate; return CVBufferCopyAttachment(src, k, &mode) as? String }
            let d = l.declaration, fmt = CVPixelBufferGetPixelFormatType(src)
            let obs = SourceNormalizationLog.SourceObservation(trackID: l.trackID, qtMovieTimeCompositionTime: ExperimentalCompositor.movieTime(src),
                                        bufferPrimaries: tag(kCVImageBufferColorPrimariesKey), bufferTransfer: tag(kCVImageBufferTransferFunctionKey),
                                        bufferMatrix: tag(kCVImageBufferYCbCrMatrixKey), pixelFormat: fmt,
                                        expected: "\(l.sourceFile) source time \(CMTimeConvertScale(l.sourceStart + (r.compositionTime - ins.timeRange.start), timescale: 600, method: .roundHalfAwayFromZero).value)/600 (from segment mapping) p=\(d.primaries.rawValue) t=\(d.transfer.rawValue) m=\(d.matrix.rawValue) 420v",
                                        inspection: log?.inspect(l.trackID, src))
            sources.append(obs)
            // Provenance gate (S2B-134): every applicable declaration must match; a mismatch is a substantive failure (never overwritten).
            guard obs.bufferPrimaries == d.primaries.rawValue, obs.bufferTransfer == d.transfer.rawValue, obs.bufferMatrix == d.matrix.rawValue,
                  fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else {
                log?.error("provenance mismatch at \(r.compositionTime.value)/\(r.compositionTime.timescale) track \(l.trackID): actual p=\(obs.bufferPrimaries ?? "nil") t=\(obs.bufferTransfer ?? "nil") m=\(obs.bufferMatrix ?? "nil") fmt=\(fmt); expected \(obs.expected)")
                log?.end("failed")
                r.finish(with: SourceNormalizedCompositionError.declaration("source buffer does not match its track declaration (track \(l.trackID))")); return
            }
            layers.append(NormalizerLayer(pixelBuffer: src, declaration: l.declaration, transform: l.transform, opacity: l.opacity))
        }
        do {
            if normalizer == nil { normalizer = try SourceColorNormalizer() }
            let diag = try FrameCore.render(normalizer!, layers: layers, snapshot: ins.snapshot, into: out)   // 145: nil snapshot = previous render(layers:into:)
            let ms = (CACurrentMediaTime() - t0) * 1000
            // S2B-136: the S1 render (CIContext.render into `out`) has returned; read-only capture before the frame is handed back.
            let capture = log?.inspectOutput(r.compositionTime, seq, out)
            log?.add(.init(time: r.compositionTime, sources: sources.reversed(), renderMilliseconds: ms, requestSequence: seq, outputCapture: capture), diag)
        } catch {
            log?.error("normalizer at \(r.compositionTime.seconds): \(error)"); log?.end("failed"); r.finish(with: error); return
        }
        if !current(gen) { log?.end("cancelled"); r.finishCancelledRequest(); return }
        log?.end("finished")
        r.finish(withComposedVideoFrame: out)
    }

    func cancelAllPendingVideoCompositionRequests() {
        lock.lock(); generation += 1; lock.unlock()
        queue.sync {}
    }
}

private struct SourceNormalizedRequestBox: @unchecked Sendable { let request: AVAsynchronousVideoCompositionRequest }

extension PlannedComposition {
    /// Copy of this plan with only the video composition replaced by the S1 source-normalizing compositor (see file header).
    /// `debugTopLayerOpacity` (SP-EXPORT-E4D-COLOR-S2B-130, DEBUG experiment only): when set, the top layer of every instruction with two or more
    /// layers is mixed at this opacity in the S1 linear working space (S1 `NormalizerLayer.opacity`); nil keeps every layer opaque (S2A behaviour).
    func replacingVideoCompositionWithSourceNormalizer(diagnostics: SourceNormalizationLog? = nil, debugTopLayerOpacity: Double? = nil, snapshot: RenderSnapshot? = nil) async throws -> PlannedComposition {
        if let a = debugTopLayerOpacity, !(a >= 0 && a <= 1) { throw SourceNormalizedCompositionError.unsupported("debug top-layer opacity \(a)") }
        guard !imagePreviewOnly else { throw SourceNormalizedCompositionError.unsupported("image preview plan") }
        guard hasVideo else { throw SourceNormalizedCompositionError.unsupported("plan without video") }
        guard subtitles.isEmpty else { throw SourceNormalizedCompositionError.unsupported("subtitles (\(subtitles.count))") }
        guard spectra.isEmpty else { throw SourceNormalizedCompositionError.unsupported("Spectrum (\(spectra.count))") }
        let base = videoComposition
        guard base.customVideoCompositorClass == nil else { throw SourceNormalizedCompositionError.unsupported("plan already uses a custom compositor") }
        guard base.renderSize == CGSize(width: SourceColorNormalizer.outputWidth, height: SourceColorNormalizer.outputHeight) else {
            throw SourceNormalizedCompositionError.unsupported("render size \(base.renderSize)")
        }
        var declarations: [String: SourceColorDeclaration] = [:]   // per "url#trackID"
        func declaration(url: URL, trackID: CMPersistentTrackID) async throws -> SourceColorDeclaration {
            let key = "\(url.standardizedFileURL.path)#\(trackID)"
            if let d = declarations[key] { return d }
            let asset = assets.first { $0.url.standardizedFileURL == url.standardizedFileURL } ?? AVURLAsset(url: url)
            guard let track = try await asset.loadTrack(withTrackID: trackID) else { throw SourceNormalizedCompositionError.declaration("source track \(trackID) missing in \(url.lastPathComponent)") }
            let descs = try await track.load(.formatDescriptions)
            guard let first = descs.first else { throw SourceNormalizedCompositionError.declaration("no format description in \(url.lastPathComponent)") }
            func ext(_ f: CMFormatDescription, _ k: CFString) -> AnyObject? { CMFormatDescriptionGetExtension(f, extensionKey: k) as AnyObject? }
            func decl(_ f: CMFormatDescription) throws -> SourceColorDeclaration {
                try SourceColorDeclaration.fromTrack(primaries: ext(f, kCMFormatDescriptionExtension_ColorPrimaries) as? String,
                                                     transfer: ext(f, kCMFormatDescriptionExtension_TransferFunction) as? String,
                                                     matrix: ext(f, kCMFormatDescriptionExtension_YCbCrMatrix) as? String,
                                                     fullRange: (ext(f, kCMFormatDescriptionExtension_FullRangeVideo) as? NSNumber)?.boolValue)
            }
            let d = try decl(first)
            for f in descs.dropFirst() {   // differing declarations inside one track are ambiguous
                if try decl(f) != d { throw SourceColorNormalizerError.unsupportedDeclaration("format descriptions disagree in \(url.lastPathComponent)") }
            }
            declarations[key] = d
            return d
        }
        var out: [SourceNormalizedInstruction] = []
        for case let ins as AVVideoCompositionInstruction in base.instructions {
            var layers: [SourceNormalizedInstruction.Layer] = []
            var sourceStarts: [CMTime] = []
            for (depth, li) in ins.layerInstructions.enumerated() {
                var start = CGAffineTransform.identity, end = CGAffineTransform.identity, range = CMTimeRange.invalid
                let ramp = li.getTransformRamp(for: ins.timeRange.start, start: &start, end: &end, timeRange: &range)
                if ramp, range.isValid, start != end { throw SourceNormalizedCompositionError.unsupported("transform ramp at \(ins.timeRange.start.seconds)") }
                var o0: Float = 1, o1: Float = 1, orange = CMTimeRange.invalid
                if li.getOpacityRamp(for: ins.timeRange.start, startOpacity: &o0, endOpacity: &o1, timeRange: &orange), o0 != 1 || o1 != 1 {
                    throw SourceNormalizedCompositionError.unsupported("opacity ramp at \(ins.timeRange.start.seconds)")
                }
                guard let ct = composition.tracks.first(where: { $0.trackID == li.trackID }),
                      let seg = ct.segment(forTrackTime: ins.timeRange.start), !seg.isEmpty, let url = seg.sourceURL else {
                    throw SourceNormalizedCompositionError.declaration("no source segment for track \(li.trackID) at \(ins.timeRange.start.seconds)")
                }
                // The planner inserts one source range per layer per instruction: the segment must cover the whole instruction.
                guard seg.timeMapping.target.containsTimeRange(ins.timeRange) else {
                    throw SourceNormalizedCompositionError.unsupported("instruction at \(ins.timeRange.start.seconds) spans several source segments")
                }
                let d = try await declaration(url: url, trackID: seg.sourceTrackID)
                let opacity = depth == 0 && ins.layerInstructions.count > 1 ? (debugTopLayerOpacity ?? 1) : 1
                let sourceStart = seg.timeMapping.source.start + (ins.timeRange.start - seg.timeMapping.target.start)
                layers.append(.init(trackID: li.trackID, transform: start, declaration: d, sourceFile: url.lastPathComponent, opacity: opacity, sourceStart: sourceStart))
                sourceStarts.append(sourceStart)
            }
            diagnostics?.addInstruction(.init(start: ins.timeRange.start, duration: ins.timeRange.duration,
                                              layers: zip(layers, sourceStarts).map { (trackID: $0.trackID, sourceFile: $0.sourceFile, declaration: $0.declaration, sourceStart: $1, opacity: $0.opacity) }))
            out.append(SourceNormalizedInstruction(timeRange: ins.timeRange, layers: layers, log: diagnostics, snapshot: snapshot))
        }
        let vc = AVMutableVideoComposition()
        vc.customVideoCompositorClass = SourceNormalizingCompositor.self
        vc.renderSize = base.renderSize
        vc.frameDuration = base.frameDuration
        vc.instructions = out
        return PlannedComposition(composition: composition, videoComposition: vc.copy() as! AVVideoComposition, durationFrames: durationFrames,
                                  settings: settings, hasAudio: hasAudio, audioMix: audioMix, hasVideo: hasVideo, assets: assets,
                                  subtitles: subtitles, spectra: spectra)
    }
}
#endif
