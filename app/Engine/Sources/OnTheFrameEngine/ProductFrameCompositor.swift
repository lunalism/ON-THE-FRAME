import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import os

// Task 251 (owner approval 2026-12-09: connect the existing custom compositor; full primaries conversion) — product frame compositor.
//
// Release code. `CompositionPlanner.plan` builds, next to its built-in-compositor video composition (kept unchanged as the structural
// description that DEBUG tools and the P1 adapter read), a rendering video composition that uses this compositor. Preview items and both
// Export paths (AVAssetExportSession, SubtitleExporter reader) use `PlannedComposition.renderingVideoComposition`.
// - Rendering: the existing `SourceColorNormalizer.render(layers:into:)` (no overlay): every layer is decoded with its own declared or
//   policy-inferred colour (`SourceColorPolicy`), converted to BT.709 (primaries, transfer convention, matrix) and composited bottom-first
//   over black. Layer edges use the full transformed rectangle (`NormalizerLayer.fullRectangleEdges`, the task 251 edge correction).
// - Request lifecycle: the existing `SharedFrameRequestLedger` / `SharedFrameRequestLifecycle` (task 158–167, unchanged). One normalizer
//   (one CIContext, NON_SHARED) per compositor instance, created on first render.
// - Instructions: `SharedFramePreviewInstruction` (immutable per-instruction layers: track, static transform, declaration), built by the planner.
// - Source frames: requested as video-range 4:2:0 (AVFoundation converts full-range frames). The plan-time declaration is authoritative;
//   when a decoded frame carries different colour attachments (e.g. a decoder default on an untagged source), a new pixel buffer that shares
//   the same IOSurface is tagged with the declaration (the source buffer and its pixels are never modified) and the event is counted.

/// Counters for diagnostics and self-tests (process-wide, all compositor instances).
public struct ProductFrameCompositorCounters: Sendable, Equatable {
    public var rendered = 0
    public var retagged = 0
    public var failed = 0
    public var renderNanos: UInt64 = 0
    public var firstRetag: String?
    public var firstFailure: String?
}

final class ProductFrameCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    static let counters = OSAllocatedUnfairLock(initialState: ProductFrameCompositorCounters())
    /// Snapshot of the process-wide counters.
    static func snapshot() -> ProductFrameCompositorCounters { counters.withLock { $0 } }

    var canConformColorOfSourceFrames: Bool { true }   // per-source colour attachments reach the compositor (as P1 / S1, task 134)
    let sourcePixelBufferAttributes: [String: any Sendable]? = [
        kCVPixelBufferPixelFormatTypeKey as String: [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange],
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int](),
    ]
    let requiredPixelBufferAttributesForRenderContext: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int](),
    ]
    private let queue = DispatchQueue(label: "dev.ontheframe.product-frame-compositor")
    private let lock = NSLock()
    private var renderContext: AVVideoCompositionRenderContext?   // guarded by `lock`
    #if DEBUG
    /// Task 252 A7 (owner approval 2026-12-09): DEBUG/test-only instrumentation. Set only by Engine tests before an item or reader is
    /// created; the app never sets it and Release has none. `ledgerDiagnostics` enables the request ledger's existing diagnostics for new
    /// compositor instances; the closures observe request identities and transitions and let a test interleave cancellation at the two
    /// rare points (inside rendering, inside the terminal call) deterministically. Pixels and delivery logic are unchanged.
    struct TestHooks {
        var ledgerDiagnostics = false
        var admitted: ((AVAsynchronousVideoCompositionRequest, UInt64) -> Void)?
        var beforeRender: ((ProductFrameCompositor, AVAsynchronousVideoCompositionRequest) -> Void)?
        var beforeDeliver: ((ProductFrameCompositor, AVAsynchronousVideoCompositionRequest) -> Void)?
        var terminal: ((AVAsynchronousVideoCompositionRequest, String) -> Void)?
        var renderNanos: ((UInt64) -> Void)?
        /// Task 258 fault injection (DEBUG/test only): `withhold` true = the request is admitted to the ledger but never rendered or
        /// delivered (a missing compositor response; only cancellation can retire it). `injectFailure` true = render returns a failure.
        var withhold: ((AVAsynchronousVideoCompositionRequest) -> Bool)?
        var injectFailure: ((AVAsynchronousVideoCompositionRequest) -> Bool)?
        var isActive: Bool { admitted != nil || beforeRender != nil || beforeDeliver != nil || terminal != nil || withhold != nil || injectFailure != nil }
    }
    nonisolated(unsafe) static var testHooks = TestHooks()
    private let ledger = SharedFrameRequestLedger<AVAsynchronousVideoCompositionRequest>(
        diagnosticsEnabled: ProductFrameCompositor.testHooks.ledgerDiagnostics || SharedFramePreviewDiagnostics.isEnabled)
    func ledgerDiagnosticsSnapshot() -> (diag: SharedFrameLedgerDiagnostics, outstanding: Int) { ledger.diagnosticsSnapshot() }
    #else
    private let ledger = SharedFrameRequestLedger<AVAsynchronousVideoCompositionRequest>()
    #endif
    private var normalizer: SourceColorNormalizer?                 // used only on `queue`

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { lock.lock(); renderContext = newRenderContext; lock.unlock() }

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        #if DEBUG
        if Self.testHooks.isActive { startRequestInstrumented(request); return }
        #endif
        guard let admitted = ledger.admitIfOpen(request) else { refuse(request); return }
        queue.async { [self] in
            ledger.process(admitted.id, captured: admitted.generation, render: { self.compose($0) },
                           deliver: { SharedFrameRequestLifecycle.deliver($0, to: $1) })
        }
    }

    func cancelAllPendingVideoCompositionRequests() {
        #if DEBUG
        if let t = Self.testHooks.terminal { ledger.cancelAll { t($0, "cancelledByCancelAll"); $0.finishCancelledRequest() }; return }
        #endif
        ledger.cancelAll { $0.finishCancelledRequest() }
    }

    /// Task 259 r3 (owner approval 2026-12-10): the Export that owns this compositor instance (one per reader output) reached a terminal
    /// error (cancellation, deadline or failure). Closes admission, then finishes every admitted request that is not being rendered with a
    /// render error through the existing ledger (`cancelAll`: generation bump, each request finished exactly once, late renders discarded by
    /// the generation check). A request that is being rendered is NOT finished here: `cancelAll` waits until its render returns and the
    /// rendering path delivers it. Requests that arrive after the close are refused with the same error. A reader whose video
    /// composition request fails stops producing samples, so a `copyNextSampleBuffer` blocked on an unanswered request returns nil.
    /// No AVAssetReader call is made here (the withdrawn Task 258 r1/r2 called `cancelReading` concurrently and crashed once).
    /// Blocks the calling thread while a render is executing: call it on a dedicated queue owned by the Export, never on the pump queues.
    /// Idempotent. Limits: a render that never returns keeps this call waiting; a stall below the compositor (decoder) is not affected.
    func abortOutstandingRequests(reason: String) {
        ledger.close()
        let error = SharedFramePreviewError.render("export aborted: \(reason)")
        #if DEBUG
        if let t = Self.testHooks.terminal { ledger.cancelAll { t($0, "abortedByExport"); $0.finish(with: error) }; return }
        #endif
        ledger.cancelAll { $0.finish(with: error) }
    }
    /// Task 259 r3: a request that arrived after `abortOutstandingRequests` (never admitted) is finished with an error, once, on `queue`.
    private func refuse(_ request: AVAsynchronousVideoCompositionRequest) {
        queue.async {
            #if DEBUG
            Self.testHooks.terminal?(request, "refusedAfterAbort")
            #endif
            request.finish(with: SharedFramePreviewError.render("export aborted: request after abort"))
        }
    }
    var isAborted: Bool { ledger.isClosed }

    #if DEBUG
    /// Task 252 A7: the same admission / render / delivery path with observation points (test hooks only).
    private func startRequestInstrumented(_ request: AVAsynchronousVideoCompositionRequest) {
        guard let admitted = ledger.admitIfOpen(request) else { refuse(request); return }
        Self.testHooks.admitted?(request, admitted.id)
        if Self.testHooks.withhold?(request) == true { return }
        queue.async { [self] in
            ledger.process(admitted.id, captured: admitted.generation, render: { r in
                Self.testHooks.beforeRender?(self, r)
                if Self.testHooks.injectFailure?(r) == true { return self.fail("test-injected render failure") }
                return self.compose(r)
            }, deliver: { o, r in
                Self.testHooks.beforeDeliver?(self, r)
                if let t = Self.testHooks.terminal {
                    switch o { case .composed: t(r, "composed"); case .cancelled: t(r, "cancelled"); case .failed: t(r, "failed") }
                }
                SharedFrameRequestLifecycle.deliver(o, to: r)
            })
        }
    }
    #endif
    private func fail(_ detail: String) -> Result<CVPixelBuffer, SharedFramePreviewError> {
        Self.counters.withLock { $0.failed += 1; if $0.firstFailure == nil { $0.firstFailure = detail } }
        return .failure(.render(detail))
    }

    /// A buffer whose colour attachments state `d`: `src` itself when they already do, otherwise a new buffer on the same IOSurface.
    static func declared(_ src: CVPixelBuffer, _ d: SourceColorDeclaration) -> Result<CVPixelBuffer, SourceColorPolicy.Outside> {
        func tag(_ k: CFString) -> String? { var mode = CVAttachmentMode.shouldPropagate; return CVBufferCopyAttachment(src, k, &mode) as? String }
        let have = (tag(kCVImageBufferColorPrimariesKey), tag(kCVImageBufferTransferFunctionKey), tag(kCVImageBufferYCbCrMatrixKey))
        if have.0 == d.primaries.rawValue, have.1 == d.transfer.rawValue, have.2 == d.matrix.rawValue { return .success(src) }
        guard let surface = CVPixelBufferGetIOSurface(src)?.takeUnretainedValue() else { return .failure(.init("source frame without IOSurface")) }
        var made: Unmanaged<CVPixelBuffer>?
        guard CVPixelBufferCreateWithIOSurface(nil, surface, nil, &made) == kCVReturnSuccess, let copy = made?.takeRetainedValue() else {
            return .failure(.init("IOSurface pixel buffer"))
        }
        CVBufferPropagateAttachments(src, copy)
        for (k, v) in d.attachments { CVBufferSetAttachment(copy, k as CFString, v as CFString, .shouldPropagate) }
        let detail = "buffer \(have.0 ?? "-")/\(have.1 ?? "-")/\(have.2 ?? "-") declared \(d.primaries.rawValue)/\(d.transfer.rawValue)/\(d.matrix.rawValue)"
        counters.withLock { $0.retagged += 1; if $0.firstRetag == nil { $0.firstRetag = detail } }
        return .success(copy)
    }

    /// Renders one request on `queue` into a render-context buffer.
    private func compose(_ r: AVAsynchronousVideoCompositionRequest) -> Result<CVPixelBuffer, SharedFramePreviewError> {
        guard let ins = r.videoCompositionInstruction as? SharedFramePreviewInstruction else { return fail("unexpected instruction") }
        lock.lock(); let ctx = renderContext; lock.unlock()
        guard let ctx, let out = ctx.newPixelBuffer() else { return fail("no output buffer") }
        var layers: [NormalizerLayer] = []
        for l in ins.layers.reversed() {   // bottom layer first
            guard let src = r.sourceFrame(byTrackID: l.trackID) else { return fail("source frame nil, track \(l.trackID) at \(r.compositionTime.seconds)") }
            guard CVPixelBufferGetPixelFormatType(src) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else {
                return fail("source pixel format \(CVPixelBufferGetPixelFormatType(src)), track \(l.trackID)")
            }
            switch Self.declared(src, l.declaration) {
            case .success(let pb):
                layers.append(NormalizerLayer(pixelBuffer: pb, declaration: l.declaration, transform: l.transform, opacity: 1, fullRectangleEdges: true))
            case .failure(let why):
                return fail("\(why), track \(l.trackID)")
            }
        }
        do {
            if normalizer == nil { normalizer = try SourceColorNormalizer() }
            guard let normalizer else { return fail("normalizer unavailable") }
            let start = DispatchTime.now().uptimeNanoseconds
            _ = try normalizer.render(layers: layers, into: out)
            // Task 251 S2 (owner approval 2026-12-09, S1/D1 evidence): describe the colour space the pixels were actually rendered into.
            // Decoder and built-in-compositor buffers carry kCVImageBufferCGColorSpaceKey; without it AVPlayerLayer presented these
            // buffers with a ~2.4 curve instead of the HDTV (gamma 1.961) interpretation (D1 variant C′ restored it). Pixels, format and the
            // BT.709 string tags are unchanged; set on every frame so a reused pool buffer always carries the current value.
            CVBufferSetAttachment(out, kCVImageBufferCGColorSpaceKey, normalizer.destinationSpace, .shouldPropagate)
            let nanos = DispatchTime.now().uptimeNanoseconds &- start
            Self.counters.withLock { $0.rendered += 1; $0.renderNanos &+= nanos }
            #if DEBUG
            Self.testHooks.renderNanos?(nanos)
            #endif
            return .success(out)
        } catch {
            return fail("\(error)")
        }
    }
}
