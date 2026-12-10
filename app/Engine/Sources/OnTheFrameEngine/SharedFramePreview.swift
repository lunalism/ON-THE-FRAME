import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
#if DEBUG
import os
#endif

// SP-EXPORT-E4D-P1-PRODUCTION-PREVIEW-MINIMAL-INTEGRATION-158 (D-051) — P1 base-video Preview path, boundary B2.
//
// Release-capable Engine code. The application activates it only through a DEBUG launch argument (ProjectStore); Release application behaviour
// stays on the existing built-in-compositor Preview. Nothing in Export, SubtitleExporter or CompositionPlanner calls this file.
//
// - CompositionPlanner stays authoritative: `SharedFramePreview.adapt` only READS an existing `PlannedComposition` and builds a separate
//   AVVideoComposition for the Preview AVPlayerItem. The plan, its composition, audio mix and native video composition are never mutated,
//   and the adapted composition is never wrapped in a PlannedComposition (so it cannot be handed to ExportService).
// - Rendering mathematics: the only colour/geometry implementation is the existing `SourceColorNormalizer.render(layers:into:)` (no overlay),
//   i.e. the same call that the DEBUG `FrameCore.render` makes without a snapshot. No colour formula is duplicated here.
// - Duplicated orchestration (bounded, documented in docs/PREVIEW-INTEGRATION-DESIGN.md §0): plan-instruction copying, source-segment
//   declaration lookup, the per-buffer provenance gate and the request/cancellation shell mirror the DEBUG `SourceNormalizingCompositor`
//   (`SourceNormalizedComposition.swift`, unchanged, still the task 155 baseline) without its diagnostics (no log, no inspector hooks).
// - P1 envelope (conservative, task 155 fixture evidence; D6 stays OPEN): H.264 only; explicit BT.709 primaries/transfer/matrix and an explicit
//   video-range flag on every source track; at most one video layer per instruction; static, axis-aligned, positive-scale transforms with
//   integral translation; 1920×1080 at 1/30; no ramps, crops, animation tool or colour properties. Everything else stays on the existing path.
// - Overlays (subtitles, Spectrum) are not rendered here; Preview keeps drawing them as CALayers (O-2, O-5 deferred).

/// Why a plan stays on the existing Preview path. One reason per plan (the first failing check, in a fixed order).
public enum SharedFramePreviewIneligibility: String, Sendable, Equatable, CaseIterable {
    case imagePreviewPlan
    case noVideo
    case customCompositor
    case renderConfiguration
    case unsupportedInstruction
    case multipleLayers
    case transformRamp
    case opacityRamp
    case cropRamp
    case unsupportedGeometry
    case missingSourceSegment
    case segmentSpansInstruction
    case unsupportedCodec
    case unsupportedBitDepth
    case missingColorDeclaration
    case unsupportedRange
    case unsupportedPrimaries
    case unsupportedTransfer
    case unsupportedMatrix
    case ambiguousDeclaration
}

/// An ineligibility with a human-readable detail (also usable as the failure of a `Result`).
public struct SharedFramePreviewRejection: Error, Sendable, Equatable {
    public let reason: SharedFramePreviewIneligibility
    public let detail: String
}

public struct SharedFramePreviewSummary: Sendable, Equatable {
    public let instructionCount: Int
    public let layerCount: Int
    public let declaration: String
}

/// Result of adapting one plan. `failed` is an actual adaptation failure (I/O or an unexpected state), never ordinary ineligibility.
public enum SharedFramePreviewAdaptation: @unchecked Sendable {
    case adapted(videoComposition: AVVideoComposition, summary: SharedFramePreviewSummary)
    case ineligible(SharedFramePreviewRejection)
    case failed(detail: String)
}

/// The rendering path of one installed Preview item.
public enum PreviewRenderPath: Sendable, Equatable {
    case legacyFlagDisabled
    case legacyIneligible(SharedFramePreviewRejection)
    case legacyAdaptationFailed(detail: String)
    case sharedFrameP1(SharedFramePreviewSummary)

    public var isSharedFrame: Bool { if case .sharedFrameP1 = self { return true }; return false }
}

/// Path chosen for one plan, with the video composition to install on that plan's (single) AVPlayerItem.
public struct PreviewRenderSelection: @unchecked Sendable {
    public let path: PreviewRenderPath
    public let videoComposition: AVVideoComposition
}

/// What was actually installed: the application generation that produced the plan (informational) and the identity of the installed item.
/// A record describes `player.currentItem` only when the item identity matches. Item identity, not generation, is the key: an overlay-only
/// update advances the generation but keeps the same item and the same path. Stale planning results never write a record (the caller checks
/// its generation before installing).
public struct PreviewRenderPathRecord: Sendable, Equatable {
    public let generation: Int
    public let itemID: ObjectIdentifier
    public let path: PreviewRenderPath
    public init(generation: Int, itemID: ObjectIdentifier, path: PreviewRenderPath) {
        self.generation = generation; self.itemID = itemID; self.path = path
    }
    public func describes(itemID current: ObjectIdentifier?) -> Bool { current == itemID }
}

public enum SharedFramePreview {
    static let renderSize = CGSize(width: SourceColorNormalizer.outputWidth, height: SourceColorNormalizer.outputHeight)
    static let frameDuration = CMTime(value: 1, timescale: 30)

    /// Planning-time selection. Disabled: returns the plan's own video composition without any adaptation work.
    /// Enabled: adapts the complete plan; any ineligibility or failure keeps the plan's own video composition (never a partial plan).
    public static func select(plan: PlannedComposition, enabled: Bool,
                              adapt: (PlannedComposition) async -> SharedFramePreviewAdaptation = { await SharedFramePreview.adapt($0) }) async -> PreviewRenderSelection {
        guard enabled else { return PreviewRenderSelection(path: .legacyFlagDisabled, videoComposition: plan.videoComposition) }
        switch await adapt(plan) {
        case .adapted(let vc, let summary): return PreviewRenderSelection(path: .sharedFrameP1(summary), videoComposition: vc)
        case .ineligible(let r): return PreviewRenderSelection(path: .legacyIneligible(r), videoComposition: plan.videoComposition)
        case .failed(let d): return PreviewRenderSelection(path: .legacyAdaptationFailed(detail: d), videoComposition: plan.videoComposition)
        }
    }

    /// Builds the P1 video composition for the complete plan, or explains why not. Reads the plan only.
    public static func adapt(_ plan: PlannedComposition) async -> SharedFramePreviewAdaptation {
        if let r = structuralRejection(plan) { return .ineligible(r) }
        let base = plan.videoComposition
        var cache: [String: SourceColorDeclaration] = [:]
        var out: [SharedFramePreviewInstruction] = []
        var layerCount = 0
        for case let ins as AVVideoCompositionInstruction in base.instructions {
            var layers: [SharedFramePreviewInstruction.Layer] = []
            for li in ins.layerInstructions {
                guard let ct = plan.composition.tracks.first(where: { $0.trackID == li.trackID }),
                      let seg = ct.segment(forTrackTime: ins.timeRange.start), !seg.isEmpty, let url = seg.sourceURL else {
                    return .ineligible(.init(reason: .missingSourceSegment, detail: "track \(li.trackID) at \(ins.timeRange.start.seconds)"))
                }
                guard seg.timeMapping.target.containsTimeRange(ins.timeRange) else {
                    return .ineligible(.init(reason: .segmentSpansInstruction, detail: "instruction at \(ins.timeRange.start.seconds)"))
                }
                let key = "\(url.standardizedFileURL.path)#\(seg.sourceTrackID)"
                let declaration: SourceColorDeclaration
                if let d = cache[key] { declaration = d } else {
                    let descs: [CMFormatDescription]
                    do {
                        let asset = plan.assets.first { $0.url.standardizedFileURL == url.standardizedFileURL } ?? AVURLAsset(url: url)
                        guard let track = try await asset.loadTrack(withTrackID: seg.sourceTrackID) else {
                            return .failed(detail: "source track \(seg.sourceTrackID) missing in \(url.lastPathComponent)")
                        }
                        descs = try await track.load(.formatDescriptions)
                    } catch {
                        return .failed(detail: "loading \(url.lastPathComponent): \(error)")
                    }
                    switch trackDeclaration(descs) {
                    case .success(let d): declaration = d; cache[key] = d
                    case .failure(let r): return .ineligible(r)
                    }
                }
                guard case .success(let transform) = staticTransform(li, over: ins.timeRange) else {   // already proven by structuralRejection
                    return .ineligible(.init(reason: .transformRamp, detail: "instruction at \(ins.timeRange.start.seconds)"))
                }
                layers.append(.init(trackID: li.trackID, transform: transform, declaration: declaration))
            }
            layerCount += layers.count
            out.append(SharedFramePreviewInstruction(timeRange: ins.timeRange, layers: layers))
        }
        let vc = AVMutableVideoComposition()
        vc.customVideoCompositorClass = SharedFramePreviewCompositor.self
        vc.renderSize = base.renderSize
        vc.frameDuration = base.frameDuration
        vc.instructions = out
        guard let copy = vc.copy() as? AVVideoComposition else { return .failed(detail: "video composition copy") }
        return .adapted(videoComposition: copy, summary: .init(instructionCount: out.count, layerCount: layerCount, declaration: "BT.709/BT.709/BT.709 video range"))
    }

    /// Checks that need no source I/O, in a fixed order. nil = structurally inside the P1 envelope.
    static func structuralRejection(_ plan: PlannedComposition) -> SharedFramePreviewRejection? {
        if plan.imagePreviewOnly { return .init(reason: .imagePreviewPlan, detail: "image preview plan") }
        guard plan.hasVideo else { return .init(reason: .noVideo, detail: "plan without video") }
        let base = plan.videoComposition
        guard base.customVideoCompositorClass == nil else { return .init(reason: .customCompositor, detail: "plan already uses a custom compositor") }
        guard base.renderSize == renderSize, base.frameDuration == frameDuration, plan.settings.renderSize == renderSize,
              plan.settings.frameDuration == frameDuration else {
            return .init(reason: .renderConfiguration, detail: "render size \(base.renderSize), frame duration \(base.frameDuration.value)/\(base.frameDuration.timescale)")
        }
        guard base.colorPrimaries == nil, base.colorTransferFunction == nil, base.colorYCbCrMatrix == nil, base.animationTool == nil else {
            return .init(reason: .renderConfiguration, detail: "colour properties or animation tool on the video composition")
        }
        for item in base.instructions {
            guard let ins = item as? AVVideoCompositionInstruction, ins.timeRange.isValid, ins.timeRange.start.isNumeric,
                  ins.timeRange.duration.isNumeric, ins.timeRange.duration > .zero else {
                return .init(reason: .unsupportedInstruction, detail: "instruction \(type(of: item)) (non-numeric or empty time range)")
            }
            if let bg = ins.backgroundColor {
                let c = bg.components ?? []
                guard bg.alpha == 1, c.dropLast().allSatisfy({ $0 == 0 }) else {
                    return .init(reason: .unsupportedInstruction, detail: "non-black background at \(ins.timeRange.start.seconds)")
                }
            }
            guard ins.layerInstructions.count <= 1 else {
                return .init(reason: .multipleLayers, detail: "\(ins.layerInstructions.count) layers at \(ins.timeRange.start.seconds)")
            }
            for li in ins.layerInstructions {
                if let r = layerRejection(li, over: ins.timeRange) { return r }
            }
        }
        return nil
    }

    // Task 160 (owner approval B/C): eligibility over the COMPLETE instruction interval, not at sample times.
    // SDK contract (AVVideoComposition.h, macOS 26.5): get…Ramp(for: t) supplies the ramp whose timeRange contains t, otherwise the first ramp
    // that starts after t, and returns NO when t is beyond the last ramp. set…(at:) is a flat ramp "until the next time at which a value is
    // set"; before the first value the transform is identity, the opacity 1.0 and the crop CGRectInfinite; after the last ramp the last value
    // is held. Explicit transform and crop ramps cannot overlap (the setter throws); opacity-ramp overlap is not documented either way.
    // - Opacity and crop: the P1 base-video path implements neither, so ANY opacity or crop value on the layer (even full opacity / a crop
    //   outside the instruction) is a rejection. Proof: querying at `rampSearchOrigin` returns YES for every ramp starting after it.
    // - Transform: `staticTransform(_:over:)` walks the ramps in time order from `rampSearchOrigin` and requires one exact constant value
    //   on every part of the instruction interval (gaps hold the previous value, ramps overlapping the interval must be flat).
    // Residual (documented, not guessed away): ramps that end before `rampSearchOrigin` (about 34 800 years before time zero) are invisible.

    /// Query origin earlier than any composition time the planner produces. Finite on purpose (no reliance on infinite-time query behaviour).
    static let rampSearchOrigin = CMTime(value: -(Int64(1) << 40), timescale: 1)
    /// Bound on the transform-ramp walk. The planner sets exactly one transform per layer instruction.
    static let maxTransformRamps = 64

    /// One layer of one instruction against the static P1 shape. nil = inside the envelope.
    static func layerRejection(_ li: AVVideoCompositionLayerInstruction, over range: CMTimeRange) -> SharedFramePreviewRejection? {
        var o0: Float = 1, o1: Float = 1, orange = CMTimeRange.invalid
        if li.getOpacityRamp(for: rampSearchOrigin, startOpacity: &o0, endOpacity: &o1, timeRange: &orange) {
            return .init(reason: .opacityRamp, detail: "opacity \(o0)…\(o1) set on the layer (instruction at \(range.start.seconds))")
        }
        var c0 = CGRect.zero, c1 = CGRect.zero, crange = CMTimeRange.invalid
        if li.getCropRectangleRamp(for: rampSearchOrigin, startCropRectangle: &c0, endCropRectangle: &c1, timeRange: &crange) {
            return .init(reason: .cropRamp, detail: "crop rectangle set on the layer (instruction at \(range.start.seconds))")
        }
        switch staticTransform(li, over: range) {
        case .failure(let r): return r
        case .success(let t): return geometryRejection(t, at: range.start)
        }
    }

    /// Supported static geometry: finite components, axis-aligned, positive scale, integral translation. Never clamps or substitutes.
    static func geometryRejection(_ a: CGAffineTransform, at t: CMTime) -> SharedFramePreviewRejection? {
        guard [a.a, a.b, a.c, a.d, a.tx, a.ty].allSatisfy({ $0.isFinite }) else {
            return .init(reason: .unsupportedGeometry, detail: "non-finite transform \(a) at \(t.seconds)")
        }
        guard a.b == 0, a.c == 0, a.a > 0, a.d > 0, a.tx == a.tx.rounded(), a.ty == a.ty.rounded() else {
            return .init(reason: .unsupportedGeometry, detail: "transform \(a) at \(t.seconds)")
        }
        return nil
    }

    /// The single transform in effect on the whole of `range`, or a rejection. Walks the ramps in start order from `rampSearchOrigin`;
    /// every segment overlapping `range` (held gap or ramp) must carry the same exact value, and every overlapping ramp must be flat.
    /// Fails closed on a malformed, overlapping, non-progressing, indefinite or too-long ramp sequence.
    static func staticTransform(_ li: AVVideoCompositionLayerInstruction, over range: CMTimeRange) -> Result<CGAffineTransform, SharedFramePreviewRejection> {
        let lower = range.start, upper = range.end
        func reject(_ why: String) -> Result<CGAffineTransform, SharedFramePreviewRejection> {
            .failure(.init(reason: .transformRamp, detail: "\(why) (instruction at \(lower.seconds))"))
        }
        /// half-open overlap of [s, e) with [lower, upper); e == nil = unbounded
        func overlaps(_ s: CMTime, _ e: CMTime?) -> Bool { s < upper && (e.map { $0 > lower } ?? true) }
        var value: CGAffineTransform?
        func record(_ v: CGAffineTransform) -> Bool { if let value { return value == v }; value = v; return true }
        var t = rampSearchOrigin
        var held = CGAffineTransform.identity   // documented value before the first ramp
        for _ in 0..<maxTransformRamps {
            var s = CGAffineTransform.identity, e = CGAffineTransform.identity, r = CMTimeRange.invalid
            guard li.getTransformRamp(for: t, start: &s, end: &e, timeRange: &r) else {
                // No ramp contains t and none starts after it: `held` applies from t on.
                if overlaps(t, nil), !record(held) { return reject("transform changes inside the instruction") }
                guard let value else { return reject("no transform established for the instruction") }
                return .success(value)
            }
            guard r.isValid, r.start.isNumeric, r.start >= t, r.duration >= .zero else { return reject("ambiguous transform ramp \(r)") }
            if r.start > t, overlaps(t, r.start), !record(held) { return reject("transform changes inside the instruction") }
            let end: CMTime?
            if r.duration.isNumeric { end = r.end } else if r.duration == .positiveInfinity { end = nil } else {
                return reject("transform ramp with indefinite duration")
            }
            if overlaps(r.start, end) {
                guard s == e else { return reject("transform ramp") }
                guard record(s) else { return reject("transform changes inside the instruction") }
            }
            guard let end else {
                // Unbounded ramp: a later ramp would overlap it (transform ramps cannot overlap; a later set… would bound it).
                guard let value else { return reject("no transform established for the instruction") }
                return .success(value)
            }
            guard end > t else { return reject("non-progressing transform ramp \(r)") }
            held = e
            t = end
            if t >= upper {
                guard let value else { return reject("no transform established for the instruction") }
                return .success(value)
            }
        }
        return reject("more than \(maxTransformRamps) transform ramps")
    }

    /// Declaration of one source track: every format description must classify to the same P1 declaration.
    static func trackDeclaration(_ descs: [CMFormatDescription]) -> Result<SourceColorDeclaration, SharedFramePreviewRejection> {
        guard let first = descs.first else { return .failure(.init(reason: .missingColorDeclaration, detail: "no format description")) }
        let d: SourceColorDeclaration
        switch classify(first) {
        case .success(let v): d = v
        case .failure(let r): return .failure(r)
        }
        for f in descs.dropFirst() {
            switch classify(f) {
            case .success(let v) where v == d: continue
            case .success: return .failure(.init(reason: .ambiguousDeclaration, detail: "format descriptions disagree"))
            case .failure(let r): return .failure(r)
            }
        }
        return .success(d)
    }

    /// One format description against the P1 envelope. Never guesses: a missing tag (including the range flag) is a rejection.
    /// The declaration itself is built by the existing `SourceColorDeclaration.fromTrack` (S1 rules); P1 then narrows it to BT.709.
    static func classify(_ f: CMFormatDescription) -> Result<SourceColorDeclaration, SharedFramePreviewRejection> {
        let codec = CMFormatDescriptionGetMediaSubType(f)
        guard CMFormatDescriptionGetMediaType(f) == kCMMediaType_Video, codec == kCMVideoCodecType_H264 else {
            return .failure(.init(reason: .unsupportedCodec, detail: "codec \(fourCC(codec))"))
        }
        func ext(_ k: CFString) -> AnyObject? { CMFormatDescriptionGetExtension(f, extensionKey: k) as AnyObject? }
        if let bits = ext(kCMFormatDescriptionExtension_BitsPerComponent) as? NSNumber, bits.intValue != 8 {
            return .failure(.init(reason: .unsupportedBitDepth, detail: "\(bits.intValue) bits per component"))
        }
        let p = ext(kCMFormatDescriptionExtension_ColorPrimaries) as? String
        let t = ext(kCMFormatDescriptionExtension_TransferFunction) as? String
        let m = ext(kCMFormatDescriptionExtension_YCbCrMatrix) as? String
        let fr = (ext(kCMFormatDescriptionExtension_FullRangeVideo) as? NSNumber)?.boolValue
        guard let p, let t, let m, let fr else {
            let missing = [p == nil ? "primaries" : nil, t == nil ? "transfer" : nil, m == nil ? "matrix" : nil, fr == nil ? "range" : nil].compactMap { $0 }
            return .failure(.init(reason: .missingColorDeclaration, detail: "missing \(missing.joined(separator: ", "))"))
        }
        if fr { return .failure(.init(reason: .unsupportedRange, detail: "full range")) }
        let bt709 = SourceColorDeclaration.bt709
        guard p == bt709.primaries.rawValue else { return .failure(.init(reason: .unsupportedPrimaries, detail: "primaries \(p)")) }
        guard t == bt709.transfer.rawValue else { return .failure(.init(reason: .unsupportedTransfer, detail: "transfer \(t)")) }
        guard m == bt709.matrix.rawValue else { return .failure(.init(reason: .unsupportedMatrix, detail: "matrix \(m)")) }
        do {
            let d = try SourceColorDeclaration.fromTrack(primaries: p, transfer: t, matrix: m, fullRange: fr)
            return d == bt709 ? .success(d) : .failure(.init(reason: .ambiguousDeclaration, detail: "declaration \(d)"))
        } catch {
            return .failure(.init(reason: .ambiguousDeclaration, detail: "\(error)"))
        }
    }

    static func fourCC(_ c: FourCharCode) -> String {
        let bytes = [24, 16, 8, 0].map { UInt8((c >> $0) & 0xFF) }
        return bytes.allSatisfy({ $0 >= 32 && $0 < 127 }) ? String(decoding: bytes, as: UTF8.self) : "\(c)"
    }
}

/// Immutable per-instruction render input (top layer first, planner/AVFoundation order). Carries no application state.
final class SharedFramePreviewInstruction: NSObject, AVVideoCompositionInstructionProtocol, @unchecked Sendable {
    struct Layer: Sendable, Equatable {
        let trackID: CMPersistentTrackID
        let transform: CGAffineTransform
        let declaration: SourceColorDeclaration
    }
    let timeRange: CMTimeRange
    let enablePostProcessing = false
    let containsTweening = false
    let requiredSourceTrackIDs: [NSValue]?
    let passthroughTrackID = kCMPersistentTrackID_Invalid
    let layers: [Layer]
    init(timeRange: CMTimeRange, layers: [Layer]) {
        self.timeRange = timeRange; self.layers = layers
        requiredSourceTrackIDs = layers.isEmpty ? nil : layers.map { NSNumber(value: $0.trackID) }
    }
}

enum SharedFramePreviewError: Error, CustomStringConvertible, Equatable {
    case render(String)
    var description: String { switch self { case .render(let s): return "shared-frame preview: \(s)" } }
}

/// Compositor cancellation generation (lock-protected). Distinct from the application plan generation and from AVPlayerItem identity.
final class SharedFrameCompositorGeneration: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func capture() -> Int { lock.lock(); defer { lock.unlock() }; return value }
    @discardableResult func invalidate() -> Int { lock.lock(); defer { lock.unlock() }; value &+= 1; return value }
}

/// Request lifecycle shared by the compositor and its tests. Exactly one terminal outcome per accepted request.
enum SharedFrameRequestLifecycle {
    enum Outcome<Frame> {
        case composed(Frame)
        case cancelled
        case failed(String)
    }
    /// Validity is checked before the expensive render and again before delivery. A stale request is cancelled (even if rendering failed:
    /// the request is no longer wanted). `render` runs at most once and never for a request that was already stale.
    static func resolve<Frame>(captured: Int, generation: () -> Int, render: () -> Result<Frame, SharedFramePreviewError>) -> Outcome<Frame> {
        guard generation() == captured else { return .cancelled }
        let r = render()
        guard generation() == captured else { return .cancelled }
        switch r {
        case .success(let f): return .composed(f)
        case .failure(let e): return .failed(e.description)
        }
    }
    /// The single place that completes a request.
    static func deliver(_ o: Outcome<CVPixelBuffer>, to c: any SharedFrameCompletion) {
        switch o {
        case .composed(let f): c.finish(withComposedVideoFrame: f)
        case .cancelled: c.finishCancelledRequest()
        case .failed(let d): c.finish(with: SharedFramePreviewError.render(d))
        }
    }
}

/// Task 164 (owner approval A/B): request-admission ledger. One lock (an NSCondition) owns the cancellation generation and every admitted
/// request that has not yet RETURNED from its terminal call, so admission, ownership transfer and cancellation are coherent.
///
/// States: `pending` (admitted, unowned) → `rendering(thread)` (the queue claimed it) → `finishing(thread)` (terminal call made on that thread);
/// or `pending` → `cancelQueued` (a cancellation owns it, its finishCancelledRequest not yet entered) → `finishing(thread)`.
/// A request leaves the ledger only after its terminal call returns (`endTerminal`). Every transition into `finishing` happens under the lock
/// from exactly one state, so each request gets exactly one terminal call.
///
/// Cancellation linearization point: the lock acquisition in `cancelAll` that advances the generation. That call is responsible for every
/// request in the ledger at that point (admitted earlier, terminal call not yet returned). It returns only when each of them has either
/// returned from its terminal call or is PROVABLY inside it — its finishing thread has since entered `cancelAll`, which can only happen from
/// inside that terminal call. Requests admitted after the point belong to the new generation and are not its responsibility.
/// - Not-yet-entered cancellations (`cancelQueued`) are finished by whichever cancellation reaches them first (outer, nested or concurrent),
///   never waited for, so no cancellation waits on a call that is further down its own stack.
/// - A cancellation re-entered on the same thread while that thread is rendering a request (framework call during rendering) takes that
///   request over and cancels it; the rendering path then finds it no longer owned and does not deliver (render result discarded).
/// - No lock is held while rendering, while calling a terminal callback, or while waiting (NSCondition.wait releases it). No timeouts.
final class SharedFrameRequestLedger<Request: AnyObject>: @unchecked Sendable {
    typealias ID = UInt64
    enum State {
        case pending
        case rendering(pthread_t)
        case cancelQueued
        case finishing(pthread_t)
    }
    private struct Entry {
        let request: Request
        var state: State
    }
    private let condition = NSCondition()
    private var generationValue = 0
    private var nextID: ID = 0
    private var entries: [ID: Entry] = [:]
    private var provablyEntered: Set<ID> = []
    #if DEBUG
    private var diag = SharedFrameLedgerDiagnostics()   // task 167: mutated only while `condition` is already held
    private let diagOn: Bool
    /// Task 169: DEBUG-only, instance-local diagnostics switch. The default is the app's `-OTFPreviewDiagnostics` constant (the compositor
    /// uses the default); tests pass an explicit value. Same instrumentation code either way; Release has no parameter and no diagnostics.
    init(diagnosticsEnabled: Bool = SharedFramePreviewDiagnostics.isEnabled) { diagOn = diagnosticsEnabled }
    #endif

    var generation: Int { condition.lock(); defer { condition.unlock() }; return generationValue }
    /// Admitted requests whose terminal call has not returned (0 = clean).
    var outstandingCount: Int { condition.lock(); defer { condition.unlock() }; return entries.count }

    /// Admission: registration and generation capture are one atomic step relative to `cancelAll`.
    func admit(_ request: Request) -> (id: ID, generation: Int) {
        condition.lock(); defer { condition.unlock() }
        return admitLocked(request)
    }

    /// Task 259 r3 (owner approval 2026-12-10): once `close()` has run, admission is refused (nil) atomically with respect to `close()`
    /// and `cancelAll`, so a request either is in the ledger before the closing `cancelAll` takes its snapshot, or is never admitted.
    /// Used only by `ProductFrameCompositor` (Export abort); `admit` and the P1 Preview compositor are unchanged.
    func admitIfOpen(_ request: Request) -> (id: ID, generation: Int)? {
        condition.lock(); defer { condition.unlock() }
        return closed ? nil : admitLocked(request)
    }
    /// Task 259 r3: no further admission. Idempotent. Does not finish anything by itself (the caller runs `cancelAll` afterwards).
    func close() { condition.lock(); closed = true; condition.unlock() }
    var isClosed: Bool { condition.lock(); defer { condition.unlock() }; return closed }
    private var closed = false

    private func admitLocked(_ request: Request) -> (id: ID, generation: Int) {
        nextID &+= 1
        entries[nextID] = Entry(request: request, state: .pending)
        #if DEBUG
        if diagOn {
            diag.admitted += 1
            if diag.cancelsInProgress > 0 { diag.admittedDuringCancellation += 1; diag.event("admit id=\(nextID) gen=\(generationValue) duringCancellation t=\(SharedFramePreviewDiagnostics.now())") }
            if diag.detachedAt != nil { diag.admittedAfterDetach += 1 }
        }
        #endif
        return (nextID, generationValue)
    }

    /// Rendering path takes ownership (pending → rendering). nil = already owned by a cancellation (or unknown).
    func claimForRendering(_ id: ID) -> Request? {
        condition.lock(); defer { condition.unlock() }
        guard let e = entries[id], case .pending = e.state else {
            #if DEBUG
            if diagOn { diag.claimRefused += 1 }
            #endif
            return nil
        }
        entries[id]?.state = .rendering(pthread_self())
        #if DEBUG
        if diagOn { diag.claimed += 1 }
        #endif
        return e.request
    }

    /// Rendering path is about to make the terminal call (rendering(me) → finishing(me)). false = a re-entered cancellation took it over.
    func beginTerminal(_ id: ID, outcomeKind: Int = -1) -> Bool {
        let me = pthread_self()
        condition.lock(); defer { condition.unlock() }
        guard let e = entries[id], case .rendering(let owner) = e.state, pthread_equal(owner, me) != 0 else { return false }
        entries[id]?.state = .finishing(me)
        #if DEBUG
        if diagOn { diag.terminalEnteredByRender += 1; if (0...2).contains(outcomeKind) { diag.renderOutcomes[outcomeKind] += 1 } }
        #endif
        return true
    }

    /// The terminal call returned.
    func endTerminal(_ id: ID) {
        condition.lock()
        #if DEBUG
        var unknown = false
        if diagOn {
            if entries[id] == nil { diag.unknownTerminalReturns += 1; unknown = true } else { diag.terminalReturned += 1 }
            if diag.detachedAt != nil { diag.terminalReturnedAfterDetach += 1 }
        }
        #endif
        entries[id] = nil
        provablyEntered.remove(id)
        condition.broadcast()
        condition.unlock()
        #if DEBUG
        if unknown { SharedFramePreviewDiagnostics.log.error("ANOMALY terminal return for request \(id, privacy: .public) not in the ledger (duplicate or unknown)") }
        #endif
    }

    /// One queued request: claim, generation-checked render (`SharedFrameRequestLifecycle.resolve`), single terminal call.
    /// `renderAccessorUptimes` (task 167, DEBUG diagnostics only): start times of the request-accessor calls the render made; read only
    /// when a re-entered cancellation took the request over, to count accessor calls made after its terminal completion.
    func process<Frame>(_ id: ID, captured: Int, render: @escaping (Request) -> Result<Frame, SharedFramePreviewError>,
                        renderAccessorUptimes: (() -> [UInt64])? = nil,
                        deliver: (SharedFrameRequestLifecycle.Outcome<Frame>, Request) -> Void) {
        guard let request = claimForRendering(id) else { return }
        let outcome = SharedFrameRequestLifecycle.resolve(captured: captured, generation: { self.generation }) { render(request) }
        var kind = -1
        #if DEBUG
        switch outcome { case .composed: kind = 0; case .cancelled: kind = 1; case .failed: kind = 2 }
        #endif
        guard beginTerminal(id, outcomeKind: kind) else {
            #if DEBUG
            if diagOn { recordDiscardedRender(id, accessorUptimes: renderAccessorUptimes?() ?? []) }
            #endif
            return
        }
        deliver(outcome, request)
        endTerminal(id)
    }

    /// AVVideoCompositing cancellation: see the type comment for the linearization point and the return condition.
    func cancelAll(finishCancelled: (Request) -> Void) {
        let me = pthread_self()
        #if DEBUG
        let diagStart = diagOn ? SharedFramePreviewDiagnostics.now() : 0
        let onMain = pthread_main_np() != 0
        var diagCancelledHere = 0
        var diagUnresolved = 0
        #endif
        condition.lock()
        generationValue &+= 1
        let responsible = Set(entries.keys)
        #if DEBUG
        if diagOn {
            diag.cancelCalls += 1; if onMain { diag.cancelsOnMainThread += 1 }
            diag.cancelsInProgress += 1; diag.maxConcurrentCancels = max(diag.maxConcurrentCancels, diag.cancelsInProgress)
        }
        #endif
        for (id, e) in entries {
            switch e.state {
            case .pending:
                entries[id]?.state = .cancelQueued
            case .rendering(let owner) where pthread_equal(owner, me) != 0:
                entries[id]?.state = .cancelQueued          // re-entered from inside our own rendering: take it over
                #if DEBUG
                if diagOn {
                    diag.reentrantInsideRender += 1; diag.stolenFromOwnRender += 1; diag.stolenAt[id] = SharedFramePreviewDiagnostics.now()
                    diag.event("steal id=\(id) gen=\(generationValue) reentrantInsideRender main=\(onMain) t=\(diag.stolenAt[id] ?? 0)")
                }
                #endif
            case .finishing(let owner) where pthread_equal(owner, me) != 0:
                provablyEntered.insert(id)                  // we are inside its terminal call
                #if DEBUG
                if diagOn {
                    diag.reentrantInsideTerminal += 1; diag.provablyEnteredMarks += 1
                    diag.event("provablyEntered id=\(id) gen=\(generationValue) reason=cancelAll-entered-on-the-thread-finishing-it main=\(onMain) t=\(SharedFramePreviewDiagnostics.now())")
                }
                #endif
            default:
                break
            }
        }
        condition.broadcast()
        while true {
            if let id = nextCancelQueued(), let request = entries[id]?.request {
                entries[id]?.state = .finishing(me)
                #if DEBUG
                if diagOn { diag.terminalEnteredByCancellation += 1; diagCancelledHere += 1 }
                #endif
                condition.unlock()
                finishCancelled(request)
                endTerminal(id)
                condition.lock()
                continue
            }
            if responsible.allSatisfy({ entries[$0] == nil || provablyEntered.contains($0) }) { break }
            #if DEBUG
            if diagOn { diag.waits += 1 }
            #endif
            condition.wait()
        }
        #if DEBUG
        if diagOn {
            // Task 169: classify every target at the actual return boundary. "Provably entered" means the terminal call is still running
            // (its thread re-entered cancelAll from inside it); it is NOT counted as returned. Unresolved targets would be an anomaly.
            var returnedTargets = 0, sameThread = 0, otherThread = 0
            for id in responsible {
                guard let e = entries[id] else { returnedTargets += 1; continue }
                if provablyEntered.contains(id) {
                    if case .finishing(let owner) = e.state, pthread_equal(owner, me) != 0 { sameThread += 1 } else { otherThread += 1 }
                } else {
                    diagUnresolved += 1
                }
            }
            diag.cancelTargets += responsible.count
            diag.targetsReturnedAtCancelReturn += returnedTargets
            diag.targetsStillInsideTerminalAtCancelReturn += sameThread + otherThread
            diag.unexpectedUnresolvedAtCancelReturn += diagUnresolved
            diag.returnsRelyingOnSameThreadProvable += sameThread > 0 ? 1 : 0
            diag.returnsRelyingOnOtherThreadProvable += otherThread > 0 ? 1 : 0
            let ns = SharedFramePreviewDiagnostics.now() &- diagStart
            diag.cancelTotalNanos &+= ns; diag.cancelMaxNanos = max(diag.cancelMaxNanos, ns)
            if onMain { diag.cancelMainMaxNanos = max(diag.cancelMainMaxNanos, ns) }
            diag.cancelsInProgress -= 1
            diag.event("cancel gen=\(generationValue) main=\(onMain) targets=\(responsible.count) returned=\(returnedTargets) stillInsideTerminalSame=\(sameThread) stillInsideTerminalOther=\(otherThread) unresolved=\(diagUnresolved) cancelledHere=\(diagCancelledHere) ns=\(ns) concurrent=\(diag.cancelsInProgress)")
        }
        #endif
        condition.unlock()
        #if DEBUG
        if diagUnresolved > 0 { SharedFramePreviewDiagnostics.log.error("ANOMALY cancellation returned with \(diagUnresolved, privacy: .public) unresolved target(s)") }
        #endif
    }

    #if DEBUG
    /// Task 167: a re-entered cancellation finished this request while its render was running; count accessor calls started afterwards.
    private func recordDiscardedRender(_ id: ID, accessorUptimes: [UInt64]) {
        condition.lock()
        diag.discardedRenders += 1
        let stolen = diag.stolenAt.removeValue(forKey: id)
        let after = stolen.map { s in accessorUptimes.filter { $0 > s }.count } ?? -1
        if after > 0 { diag.accessorCallsAfterTerminal += after }
        diag.event("discardedRender id=\(id) accessorCallsAfterTerminal=\(after) t=\(SharedFramePreviewDiagnostics.now())")
        condition.unlock()
        SharedFramePreviewDiagnostics.log.error("ANOMALY render of request \(id, privacy: .public) discarded: a re-entered cancellation completed it; accessor calls after completion: \(after, privacy: .public)")
    }

    /// Task 167: the item that owns this ledger's compositor stopped being the player's current item.
    func markDetached() { guard diagOn else { return }; condition.lock(); diag.detachedAt = diag.detachedAt ?? SharedFramePreviewDiagnostics.now(); condition.unlock() }

    /// Task 169: structured, consistent snapshot (diagnostics and live outstanding count read under one lock acquisition).
    func diagnosticsSnapshot() -> (diag: SharedFrameLedgerDiagnostics, outstanding: Int) {
        condition.lock(); defer { condition.unlock() }
        return (diag, entries.count)
    }

    /// Task 167: one summary line plus the bounded event records (never truncated silently: `eventsDropped` is reported).
    func diagnosticsReport() -> (summary: String, events: [String]) {
        condition.lock(); defer { condition.unlock() }
        let d = diag
        var parts: [String] = []
        parts.append("admitted=\(d.admitted) admittedDuringCancellation=\(d.admittedDuringCancellation) admittedAfterDetach=\(d.admittedAfterDetach)")
        parts.append("claimed=\(d.claimed) claimRefused=\(d.claimRefused) enteredByRender=\(d.terminalEnteredByRender) enteredByCancellation=\(d.terminalEnteredByCancellation)")
        parts.append("returned=\(d.terminalReturned) returnedAfterDetach=\(d.terminalReturnedAfterDetach) outstanding=\(entries.count)")
        parts.append("renderOutcomes[composed,cancelled,failed]=\(d.renderOutcomes) unknownTerminalReturns=\(d.unknownTerminalReturns)")
        parts.append("stolenFromOwnRender=\(d.stolenFromOwnRender) discardedRenders=\(d.discardedRenders) accessorCallsAfterTerminal=\(d.accessorCallsAfterTerminal)")
        parts.append("cancelCalls=\(d.cancelCalls) onMain=\(d.cancelsOnMainThread) maxConcurrentCancels=\(d.maxConcurrentCancels) waits=\(d.waits)")
        parts.append("reentrantInsideTerminal=\(d.reentrantInsideTerminal) reentrantInsideRender=\(d.reentrantInsideRender) provablyEnteredMarks=\(d.provablyEnteredMarks)")
        parts.append("returnsRelyingOnProvable[same,other]=[\(d.returnsRelyingOnSameThreadProvable),\(d.returnsRelyingOnOtherThreadProvable)]")
        parts.append("cancelTargets=\(d.cancelTargets) targetsReturnedAtCancelReturn=\(d.targetsReturnedAtCancelReturn) targetsStillInsideTerminalAtCancelReturn=\(d.targetsStillInsideTerminalAtCancelReturn) unexpectedUnresolvedAtCancelReturn=\(d.unexpectedUnresolvedAtCancelReturn)")
        parts.append("cancelNs[max,mainMax,total]=[\(d.cancelMaxNanos),\(d.cancelMainMaxNanos),\(d.cancelTotalNanos)] events=\(d.events.count) eventsDropped=\(d.eventsDropped)")
        return (parts.joined(separator: " "), d.events)
    }
    #endif

    /// Lowest-ID request owned by a cancellation whose terminal call has not been entered. Caller holds the lock.
    private func nextCancelQueued() -> ID? {
        var best: ID?
        for (id, e) in entries {
            if case .cancelQueued = e.state, best.map({ id < $0 }) ?? true { best = id }
        }
        return best
    }
}

#if DEBUG
/// Task 167: DEBUG-only P2 lifecycle diagnostics. Inactive (no recording, no logging) unless the app is launched with
/// `-OTFPreviewDiagnostics`. Logger subsystem `dev.ontheframe.app`, category `p1`. Times are `DispatchTime` uptime nanoseconds (monotonic).
public enum SharedFramePreviewDiagnostics {
    public static let isEnabled: Bool = ProcessInfo.processInfo.arguments.contains("-OTFPreviewDiagnostics")
    public static let log = Logger(subsystem: "dev.ontheframe.app", category: "p1")
    public static func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
    /// The app calls this right before `item` stops being the player's current item (replacement, nil, termination).
    /// Task 169: when there is no P1 compositor summary to give, an explicit record says why (never silently omitted).
    public static func noteItemDetached(_ compositor: (any AVVideoCompositing)?, reason: String, item: String = "?") {
        guard isEnabled else { return }
        guard let compositor else {
            log.info("detach compositor=none item=\(item, privacy: .public) reason=\(reason, privacy: .public): customVideoCompositor is nil (built-in compositor / legacy path, or not instantiated); no compositor summary")
            return
        }
        guard let c = compositor as? SharedFramePreviewCompositor else {
            log.info("detach compositor=\(String(describing: type(of: compositor)), privacy: .public) item=\(item, privacy: .public) reason=\(reason, privacy: .public): not the P1 compositor; no compositor summary")
            return
        }
        c.diagnosticsDetached(reason: "\(reason) item=\(item)")
    }

    /// Task 216 (L-4): process-unique compositor sequence number, 1-based, assigned only while diagnostics are enabled. The address-derived
    /// `id` can repeat within one process (task 171 B: 6 repeated ids); `seq` never does. Object identity itself is not changed.
    private static let compositorSequence = OSAllocatedUnfairLock(initialState: UInt64(0))
    static func nextCompositorSequence() -> UInt64 { compositorSequence.withLock { $0 &+= 1; return $0 } }

    /// Task 216 (L-4 D5): process physical footprint (`task_info` `TASK_VM_INFO`, field `phys_footprint`), in bytes. Process-wide: it
    /// cannot be attributed to one compositor, CIContext or GPU allocation, and GPU/IOSurface memory may be only partly represented.
    public enum Footprint: Sendable, Equatable, CustomStringConvertible {
        case bytes(UInt64)
        case unavailable(String)
        public var description: String {
            switch self {
            case .bytes(let b): return "\(b)"
            case .unavailable(let why): return "unavailable(\(why))"
            }
        }
    }

    /// One `task_info` call; never throws or traps. A failed call or a reply too short to contain `phys_footprint` is `.unavailable`.
    public static func physicalFootprint() -> Footprint {
        var info = task_vm_info_data_t()
        let capacity = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(capacity)
        let kr = withUnsafeMutablePointer(to: &info) { p in
            p.withMemoryRebound(to: integer_t.self, capacity: capacity) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        guard kr == KERN_SUCCESS else { return .unavailable("kr=\(kr)") }
        guard let offset = MemoryLayout<task_vm_info_data_t>.offset(of: \.phys_footprint),
              Int(count) * MemoryLayout<integer_t>.size >= offset + MemoryLayout<UInt64>.size else {
            return .unavailable("count=\(count)")
        }
        return .bytes(info.phys_footprint)
    }
}

/// Task 216 (L-4): bounded cost record of one P1 compositor. Fixed-size scalars only (no per-frame storage). Times are monotonic uptime
/// nanoseconds (`SharedFramePreviewDiagnostics.now()`); footprints are bytes. Mutated only under the compositor's existing `lock`.
/// - D1 `normalizerInitNanos`: the complete `SourceColorNormalizer()` call (CIContext initializer + colour-space creation) of the attempt
///   that succeeded. D3 `contextInitNanos`: the `CIContext(options:)` initializer call alone, inside D1.
/// - D2: the `normalizer.render(layers:into:)` call; first and second calls separately, later calls as count/min/max/total.
///   Failed calls are timed and counted too (`renderFailures`).
struct SharedFramePreviewCostDiagnostics: Equatable {
    /// Normalizer-creation attempts logged one by one; later attempts (only possible after failures) are counted, not logged.
    static let loggedNormalizerAttempts = 4
    var normalizerInitAttempts = 0, normalizerInitFailures = 0
    var normalizerInitNanos: UInt64?, contextInitNanos: UInt64?
    var renderCalls = 0, renderFailures = 0
    var firstRenderNanos: UInt64?, secondRenderNanos: UInt64?
    var laterRenderCount = 0, laterRenderTotalNanos: UInt64 = 0, laterRenderMinNanos: UInt64?, laterRenderMaxNanos: UInt64 = 0
    var footprintAtCreation: SharedFramePreviewDiagnostics.Footprint?
    var footprintAfterNormalizerInit: SharedFramePreviewDiagnostics.Footprint?
    var footprintAfterFirstRender: SharedFramePreviewDiagnostics.Footprint?

    /// Returns the 1-based attempt number.
    mutating func recordNormalizerInit(nanos: UInt64, contextNanos: UInt64?, created: Bool, footprint: SharedFramePreviewDiagnostics.Footprint?) -> Int {
        normalizerInitAttempts += 1
        if created {
            normalizerInitNanos = nanos; contextInitNanos = contextNanos; footprintAfterNormalizerInit = footprint
        } else {
            normalizerInitFailures += 1
        }
        return normalizerInitAttempts
    }

    /// Returns the 1-based render-call index.
    mutating func recordRender(nanos: UInt64, ok: Bool) -> Int {
        renderCalls += 1
        if !ok { renderFailures += 1 }
        switch renderCalls {
        case 1: firstRenderNanos = nanos
        case 2: secondRenderNanos = nanos
        default:
            laterRenderCount += 1
            laterRenderTotalNanos &+= nanos
            laterRenderMinNanos = min(laterRenderMinNanos ?? nanos, nanos)
            laterRenderMaxNanos = max(laterRenderMaxNanos, nanos)
        }
        return renderCalls
    }

    func summary(footprintNow: SharedFramePreviewDiagnostics.Footprint) -> String {
        func v(_ x: UInt64?) -> String { x.map { "\($0)" } ?? "none" }
        func f(_ x: SharedFramePreviewDiagnostics.Footprint?) -> String { x.map { "\($0)" } ?? "none" }
        var parts: [String] = []
        parts.append("normalizerInitNs=\(v(normalizerInitNanos)) ciContextInitNs=\(v(contextInitNanos)) normalizerInitAttempts=\(normalizerInitAttempts) normalizerInitFailures=\(normalizerInitFailures)")
        parts.append("renderCalls=\(renderCalls) renderFailures=\(renderFailures) firstRenderNs=\(v(firstRenderNanos)) secondRenderNs=\(v(secondRenderNanos))")
        parts.append("laterRenders[count,minNs,maxNs,totalNs]=[\(laterRenderCount),\(v(laterRenderMinNanos)),\(laterRenderCount > 0 ? "\(laterRenderMaxNanos)" : "none"),\(laterRenderTotalNanos)]")
        parts.append("footprintBytes[created,afterNormalizerInit,afterFirstRender,now]=[\(f(footprintAtCreation)),\(f(footprintAfterNormalizerInit)),\(f(footprintAfterFirstRender)),\(footprintNow)]")
        return parts.joined(separator: " ")
    }
}

/// Task 167: counters and bounded event records of one ledger (see `SharedFrameRequestLedger.diagnosticsReport`).
struct SharedFrameLedgerDiagnostics: Equatable {
    static let eventLimit = 256
    var admitted = 0, admittedDuringCancellation = 0, admittedAfterDetach = 0, claimed = 0, claimRefused = 0
    var terminalEnteredByRender = 0, terminalEnteredByCancellation = 0, terminalReturned = 0, terminalReturnedAfterDetach = 0
    var renderOutcomes = [0, 0, 0]
    var unknownTerminalReturns = 0, stolenFromOwnRender = 0, discardedRenders = 0, accessorCallsAfterTerminal = 0
    var cancelCalls = 0, cancelsOnMainThread = 0, cancelsInProgress = 0, maxConcurrentCancels = 0, waits = 0
    var reentrantInsideTerminal = 0, reentrantInsideRender = 0, provablyEnteredMarks = 0
    var returnsRelyingOnSameThreadProvable = 0, returnsRelyingOnOtherThreadProvable = 0
    var cancelTargets = 0, targetsReturnedAtCancelReturn = 0, targetsStillInsideTerminalAtCancelReturn = 0, unexpectedUnresolvedAtCancelReturn = 0
    var cancelMaxNanos: UInt64 = 0, cancelMainMaxNanos: UInt64 = 0, cancelTotalNanos: UInt64 = 0
    var detachedAt: UInt64?
    var stolenAt: [UInt64: UInt64] = [:]
    var events: [String] = [], eventsDropped = 0
    mutating func event(_ e: String) { if events.count < Self.eventLimit { events.append(e) } else { eventsDropped += 1 } }
}
#endif

/// The three AVFoundation completion calls (abstracted so the single-completion rule can be tested without the framework).
protocol SharedFrameCompletion: AnyObject {
    func finish(withComposedVideoFrame composedVideoFrame: CVPixelBuffer)
    func finish(with error: any Error)
    func finishCancelledRequest()
}
extension AVAsynchronousVideoCompositionRequest: SharedFrameCompletion {}

/// P1 compositor. One instance per AVPlayerItem video composition (created by AVFoundation); no application, project or UI references.
/// - Queue: one serial queue; the normalizer (and its CIContext) is created lazily on it at the first request and released with the instance.
/// - Admission and cancellation (task 164): `SharedFrameRequestLedger`. `cancelAllPendingVideoCompositionRequests` blocks (framework
///   contract, AVVideoCompositing.h) until every request admitted before it has returned from its terminal call or is provably inside it;
///   pending requests are finished as cancelled on the cancelling thread. No queue.sync, no same-queue early return, no timeout.
/// - No lock is held while rendering, calling `finish…` or waiting.
final class SharedFramePreviewCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    var canConformColorOfSourceFrames: Bool { true }   // same reason as the DEBUG S1 compositor (task 134): per-source colour attachments
    let sourcePixelBufferAttributes: [String: any Sendable]? = [kCVPixelBufferPixelFormatTypeKey as String: [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]]
    let requiredPixelBufferAttributesForRenderContext: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int](),
    ]
    private let queue = DispatchQueue(label: "dev.ontheframe.shared-frame-preview-compositor")
    private let lock = NSLock()
    private var renderContext: AVVideoCompositionRenderContext?   // guarded by `lock`
    private let ledger = SharedFrameRequestLedger<AVAsynchronousVideoCompositionRequest>()
    private var normalizer: SourceColorNormalizer?                 // used only on `queue`
    #if DEBUG
    private let diagCreatedAt = SharedFramePreviewDiagnostics.now()
    private var diagAccessorUptimes: [UInt64] = []                 // used only on `queue` (task 167)
    private var diagNormalizerCreatedAt: UInt64?                    // guarded by `lock` (task 167; written once on `queue`)
    private var diagID: String { String(UInt(bitPattern: ObjectIdentifier(self).hashValue), radix: 16) }
    /// Task 216 (L-4): process-unique sequence (0 when diagnostics are off); pairs with `id` + `createdAt` of the task 167 lines.
    private let diagSeq: UInt64 = SharedFramePreviewDiagnostics.isEnabled ? SharedFramePreviewDiagnostics.nextCompositorSequence() : 0
    private var diagCost = SharedFramePreviewCostDiagnostics()       // guarded by `lock` (task 216; written on `queue`, read at detach/release)

    override init() {
        super.init()
        if SharedFramePreviewDiagnostics.isEnabled {
            SharedFramePreviewDiagnostics.log.info("compositor created id=\(self.diagID, privacy: .public) t=\(self.diagCreatedAt, privacy: .public)")
            let footprint = SharedFramePreviewDiagnostics.physicalFootprint()
            lock.lock(); diagCost.footprintAtCreation = footprint; lock.unlock()
            SharedFramePreviewDiagnostics.log.info("l4 compositor created seq=\(self.diagSeq, privacy: .public) id=\(self.diagID, privacy: .public) createdAt=\(self.diagCreatedAt, privacy: .public) footprintBytes=\(footprint.description, privacy: .public)")
        }
    }

    deinit {
        if SharedFramePreviewDiagnostics.isEnabled { diagnosticsLog(stage: "released") }
    }

    func diagnosticsDetached(reason: String) {
        ledger.markDetached()
        diagnosticsLog(stage: "detached(\(reason))")
    }

    private func diagnosticsLog(stage: String) {
        let r = ledger.diagnosticsReport()
        lock.lock(); let normalizerCreatedAt = diagNormalizerCreatedAt; let cost = diagCost; lock.unlock()
        let normalizer = normalizerCreatedAt.map { "created t=\($0)" } ?? "never created"
        SharedFramePreviewDiagnostics.log.info("compositor \(stage, privacy: .public) id=\(self.diagID, privacy: .public) createdAt=\(self.diagCreatedAt, privacy: .public) t=\(SharedFramePreviewDiagnostics.now(), privacy: .public) normalizer/CIContext=\(normalizer, privacy: .public) \(r.summary, privacy: .public)")
        for (i, e) in r.events.enumerated() {
            SharedFramePreviewDiagnostics.log.info("compositor \(stage, privacy: .public) id=\(self.diagID, privacy: .public) event[\(i, privacy: .public)] \(e, privacy: .public)")
        }
        // Task 216 (L-4): one bounded cost summary per stage, after the task 167 lines (which are unchanged).
        let footprintNow = SharedFramePreviewDiagnostics.physicalFootprint()
        SharedFramePreviewDiagnostics.log.info("l4 compositor summary stage=\(stage, privacy: .public) seq=\(self.diagSeq, privacy: .public) id=\(self.diagID, privacy: .public) createdAt=\(self.diagCreatedAt, privacy: .public) t=\(SharedFramePreviewDiagnostics.now(), privacy: .public) \(cost.summary(footprintNow: footprintNow), privacy: .public)")
    }

    /// Task 216 (L-4 D1/D3/D5). On `queue`, after the timed interval has ended (its own work is outside D1).
    private func diagnosticsNormalizerInit(start: UInt64, end: UInt64, created: SourceColorNormalizer?) {
        let nanos = end &- start
        let contextNanos = created?.diagContextInitNanos
        let footprint = created != nil ? SharedFramePreviewDiagnostics.physicalFootprint() : nil
        lock.lock()
        let attempt = diagCost.recordNormalizerInit(nanos: nanos, contextNanos: contextNanos, created: created != nil, footprint: footprint)
        lock.unlock()
        guard attempt <= SharedFramePreviewCostDiagnostics.loggedNormalizerAttempts else { return }
        let ok = created != nil
        let contextText = contextNanos.map { "\($0)" } ?? "none"
        let footprintText = footprint?.description ?? "none"
        SharedFramePreviewDiagnostics.log.info("l4 normalizer seq=\(self.diagSeq, privacy: .public) id=\(self.diagID, privacy: .public) attempt=\(attempt, privacy: .public) ok=\(ok, privacy: .public) startT=\(start, privacy: .public) endT=\(end, privacy: .public) normalizerInitNs=\(nanos, privacy: .public) ciContextInitNs=\(contextText, privacy: .public) footprintBytes=\(footprintText, privacy: .public)")
    }

    /// Task 216 (L-4 D2/D5). On `queue`, after the timed render call has returned or thrown. Logs only the first two render calls.
    private func diagnosticsRender(start: UInt64, end: UInt64, ok: Bool) {
        let nanos = end &- start
        lock.lock(); let index = diagCost.recordRender(nanos: nanos, ok: ok); lock.unlock()
        guard index <= 2 else { return }
        let footprint: String
        if index == 1 {
            let f = SharedFramePreviewDiagnostics.physicalFootprint()
            lock.lock(); diagCost.footprintAfterFirstRender = f; lock.unlock()
            footprint = f.description
        } else {
            footprint = "none"
        }
        SharedFramePreviewDiagnostics.log.info("l4 render seq=\(self.diagSeq, privacy: .public) id=\(self.diagID, privacy: .public) index=\(index, privacy: .public) ok=\(ok, privacy: .public) startT=\(start, privacy: .public) endT=\(end, privacy: .public) renderNs=\(nanos, privacy: .public) footprintBytes=\(footprint, privacy: .public)")
    }
    #endif

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { lock.lock(); renderContext = newRenderContext; lock.unlock() }

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        let admitted = ledger.admit(request)
        queue.async { [self] in
            var accessorUptimes: (() -> [UInt64])? = nil
            #if DEBUG
            accessorUptimes = { self.diagAccessorUptimes }
            #endif
            ledger.process(admitted.id, captured: admitted.generation, render: { self.compose($0) }, renderAccessorUptimes: accessorUptimes,
                           deliver: { SharedFrameRequestLifecycle.deliver($0, to: $1) })
        }
    }

    func cancelAllPendingVideoCompositionRequests() {
        ledger.cancelAll { $0.finishCancelledRequest() }
    }

    /// Renders one request on `queue`: provenance gate, then the canonical S1 render (no overlay) into a render-context buffer.
    private func compose(_ r: AVAsynchronousVideoCompositionRequest) -> Result<CVPixelBuffer, SharedFramePreviewError> {
        #if DEBUG
        if SharedFramePreviewDiagnostics.isEnabled { diagAccessorUptimes.removeAll(keepingCapacity: true); diagAccessorUptimes.append(SharedFramePreviewDiagnostics.now()) }
        #endif
        guard let ins = r.videoCompositionInstruction as? SharedFramePreviewInstruction else { return .failure(.render("unexpected instruction")) }
        lock.lock(); let ctx = renderContext; lock.unlock()
        guard let ctx, let out = ctx.newPixelBuffer() else { return .failure(.render("no output buffer")) }
        var layers: [NormalizerLayer] = []
        for l in ins.layers.reversed() {   // bottom layer first
            #if DEBUG
            if SharedFramePreviewDiagnostics.isEnabled { diagAccessorUptimes.append(SharedFramePreviewDiagnostics.now()) }
            #endif
            guard let src = r.sourceFrame(byTrackID: l.trackID) else { return .failure(.render("source frame nil, track \(l.trackID)")) }
            func tag(_ k: CFString) -> String? { var mode = CVAttachmentMode.shouldPropagate; return CVBufferCopyAttachment(src, k, &mode) as? String }
            guard tag(kCVImageBufferColorPrimariesKey) == l.declaration.primaries.rawValue,
                  tag(kCVImageBufferTransferFunctionKey) == l.declaration.transfer.rawValue,
                  tag(kCVImageBufferYCbCrMatrixKey) == l.declaration.matrix.rawValue,
                  CVPixelBufferGetPixelFormatType(src) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else {
                return .failure(.render("source buffer does not match its track declaration (track \(l.trackID))"))
            }
            // Task 258 (owner approval 2026-12-10, E): the product edge rule (task 251 `fullRectangleEdges`, D-064) so P1 Preview frames
            // equal the Export compositor's frames at transformed-layer boundaries; P1 eligibility and everything else are unchanged.
            layers.append(NormalizerLayer(pixelBuffer: src, declaration: l.declaration, transform: l.transform, opacity: 1, fullRectangleEdges: true))
        }
        do {
            if normalizer == nil {
                #if DEBUG
                // Task 216 (L-4 D1): the complete normalizer-creation call. The end time is taken right after it returns (or, if it throws,
                // when the defer runs); recording and logging happen in the defer, outside the interval. Same value as `diagNormalizerCreatedAt`.
                let diagStart = SharedFramePreviewDiagnostics.isEnabled ? SharedFramePreviewDiagnostics.now() : 0
                var diagEnd: UInt64?
                defer {
                    if SharedFramePreviewDiagnostics.isEnabled {
                        diagnosticsNormalizerInit(start: diagStart, end: diagEnd ?? SharedFramePreviewDiagnostics.now(), created: normalizer)
                    }
                }
                #endif
                normalizer = try SourceColorNormalizer()
                #if DEBUG
                if SharedFramePreviewDiagnostics.isEnabled {
                    let end = SharedFramePreviewDiagnostics.now()
                    diagEnd = end
                    lock.lock(); diagNormalizerCreatedAt = end; lock.unlock()
                }
                #endif
            }
            guard let normalizer else { return .failure(.render("normalizer unavailable")) }
            #if DEBUG
            // Task 216 (L-4 D2): the render call only (not the provenance gate, buffer allocation or delivery). Recorded in the defer.
            let diagRenderStart = SharedFramePreviewDiagnostics.isEnabled ? SharedFramePreviewDiagnostics.now() : 0
            var diagRenderEnd: UInt64?
            defer {
                if SharedFramePreviewDiagnostics.isEnabled {
                    diagnosticsRender(start: diagRenderStart, end: diagRenderEnd ?? SharedFramePreviewDiagnostics.now(), ok: diagRenderEnd != nil)
                }
            }
            #endif
            _ = try normalizer.render(layers: layers, into: out)
            #if DEBUG
            if SharedFramePreviewDiagnostics.isEnabled { diagRenderEnd = SharedFramePreviewDiagnostics.now() }
            #endif
            return .success(out)
        } catch {
            return .failure(.render("\(error)"))
        }
    }
}
