#if DEBUG
import AppKit
import AVFoundation
import CoreImage
import CryptoKit
@testable import OnTheFrameEngine

// Task 251 S1 (owner approval 2026-12-09: one guarded DEBUG diagnostic build, no production correction) — Preview presentation diagnostic.
//
// `-OTFPresentationDiagnosticT251` with a folder argument containing sources/SD601.mp4 and sources/SD709.mp4 (protected task 117 fixtures).
// For each fixture, frame 15, on the same plan (CompositionPlanner.plan, same settings):
//   N0  the source file itself, no composition (decoder output; QuickTime-like reference)
//   A   plan.videoComposition (built-in compositor, structural composition)
//   B   plan.renderingVideoComposition (ProductFrameCompositor, the current product Preview route)
//   B'  diagnostic replica of B (same instructions, same SourceColorNormalizer render, same attachments) — control for C, C', D
//   C   B' + the colour attachments that A's output buffers carry and B's do not (copied only when verified equivalent; see below)
//   C'  B' + kCVImageBufferCGColorSpaceKey = the normalizer's destination space (the space the pixels were actually rendered into)
//   D   B' rendered, then converted to 32BGRA in the same destination space (render-context pixel format is the only change)
// Each variant: (1) a measurement player (AVPlayerItemVideoOutput with NO pixel-buffer attributes, no layer): pixel format, complete
// attachment dictionaries per propagation mode, CGColorSpace / ICC information, the colour space CoreVideo derives from the attachments,
// patch means; (2) for B', C, C', D the buffer the diagnostic compositor actually returned (recorded inside the compositor);
// (3) a display player in a plain layer-backed AVPlayerLayer view (resizeAspect, black, no video output attached) in one window per
// fixture, labelled, equal cell geometry, paused at frame 15, for owner-made screenshots. No screen capture is made here.
// Limits: the buffers AVPlayerLayer itself receives are not observable through public API; the video-output tap is a separate consumer.
// Nothing here changes production code, Export, or any product path.

/// Thread-safe store shared by the diagnostic compositors (compositor queues) and the harness (main actor).
final class T251DiagStore: @unchecked Sendable {
    static let shared = T251DiagStore()
    private let lock = NSLock()
    private var internalRecords: [String: [String: Any]] = [:]
    private var extras: [String: [(key: String, value: AnyObject, propagate: Bool)]] = [:]
    private var failures: [String] = []
    func setExtras(_ e: [(key: String, value: AnyObject, propagate: Bool)], for decl: String) { lock.lock(); extras[decl] = e; lock.unlock() }
    func extrasFor(_ decl: String) -> [(key: String, value: AnyObject, propagate: Bool)] { lock.lock(); defer { lock.unlock() }; return extras[decl] ?? [] }
    func recordInternal(_ key: String, _ d: [String: Any]) { lock.lock(); if internalRecords[key] == nil { internalRecords[key] = d }; lock.unlock() }
    func internalSnapshot() -> [String: [String: Any]] { lock.lock(); defer { lock.unlock() }; return internalRecords }
    func fail(_ s: String) { lock.lock(); if failures.count < 50 { failures.append(s) }; lock.unlock() }
    func failureSnapshot() -> [String] { lock.lock(); defer { lock.unlock() }; return failures }
}

/// Buffer description helpers (no actor isolation: used on compositor queues and on the main actor).
enum T251Attach {
    static func fourCC(_ v: OSType) -> String {
        let b = [24, 16, 8, 0].map { UInt8((v >> $0) & 0xFF) }
        return b.allSatisfy({ $0 >= 32 && $0 < 127 }) ? String(decoding: b, as: UTF8.self) : "\(v)"
    }
    static func sha(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }
    static func describeSpace(_ cs: CGColorSpace, iccFile: URL?) -> [String: Any] {
        var d: [String: Any] = ["name": cs.name.map { $0 as String } ?? "unnamed", "model": "\(cs.model.rawValue)", "description": "\(cs)"]
        if let cf = cs.copyICCData() {
            let icc = cf as Data
            d["iccBytes"] = icc.count; d["iccSHA256"] = sha(icc)
            if let f = iccFile { try? icc.write(to: f); d["iccFile"] = f.lastPathComponent }
        } else { d["iccBytes"] = 0 }
        return d
    }
    static func describeValue(_ v: Any, iccFile: URL?) -> Any {
        let o = v as AnyObject
        if CFGetTypeID(o) == CGColorSpace.typeID { return ["CGColorSpace": describeSpace(unsafeBitCast(o, to: CGColorSpace.self), iccFile: iccFile)] }
        if CFGetTypeID(o) == CFDataGetTypeID() { let data = unsafeBitCast(o, to: CFData.self) as Data; let info: [String: Any] = ["bytes": data.count, "sha256": sha(data)]; return ["CFData": info] }
        return "\(v)"
    }
    /// Complete attachment dictionaries (both propagation modes), pixel format, size, and the colour space CoreVideo derives.
    static func describe(_ pb: CVPixelBuffer, iccDir: URL?, tag: String) -> [String: Any] {
        var d: [String: Any] = ["pixelFormat": fourCC(CVPixelBufferGetPixelFormatType(pb)),
                                "width": CVPixelBufferGetWidth(pb), "height": CVPixelBufferGetHeight(pb),
                                "ioSurface": CVPixelBufferGetIOSurface(pb) != nil]
        for (label, mode) in [("shouldPropagate", CVAttachmentMode.shouldPropagate), ("shouldNotPropagate", CVAttachmentMode.shouldNotPropagate)] {
            let a = (CVBufferCopyAttachments(pb, mode) as? [String: Any]) ?? [:]
            var out: [String: Any] = [:]
            for k in a.keys.sorted() {
                let f = iccDir.map { $0.appendingPathComponent("\(tag)-\(label)-\(k).icc") }
                out[k] = describeValue(a[k]!, iccFile: f)
            }
            d[label] = out
        }
        let prop = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
        if let cs = CVImageBufferCreateColorSpaceFromAttachments(prop as CFDictionary)?.takeRetainedValue() {
            d["derivedColorSpace"] = describeSpace(cs, iccFile: iccDir.map { $0.appendingPathComponent("\(tag)-derived.icc") })
        } else { d["derivedColorSpace"] = "none" }
        return d
    }
    /// Patch means at the fixture geometry (640×480 source mapped aspect-fit into the buffer). 420v/420f: Y, Cb, Cr; 32BGRA: R, G, B.
    static func patches(_ pb: CVPixelBuffer) -> [String: Any] {
        let rects: [(String, CGRect)] = [("p0", CGRect(x: 80, y: 142, width: 53, height: 62)), ("p5", CGRect(x: 480, y: 142, width: 53, height: 62)),
                                         ("p10", CGRect(x: 400, y: 222, width: 53, height: 62)), ("bg", CGRect(x: 560, y: 400, width: 60, height: 60))]
        let fmt = CVPixelBufferGetPixelFormatType(pb), w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb)
        let s = min(Double(w) / 640, Double(h) / 480), ox = (Double(w) - 640 * s) / 2, oy = (Double(h) - 480 * s) / 2
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        var out: [String: Any] = [:]
        for (name, r0) in rects {
            let x0 = Int(ox + (r0.minX + r0.width * 0.25) * s), x1 = Int(ox + (r0.maxX - r0.width * 0.25) * s)
            let y0 = Int(oy + (r0.minY + r0.height * 0.25) * s), y1 = Int(oy + (r0.maxY - r0.height * 0.25) * s)
            guard x1 > x0, y1 > y0, x1 <= w, y1 <= h else { out[name] = "outside"; continue }
            if fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange || fmt == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange {
                guard let yb = CVPixelBufferGetBaseAddressOfPlane(pb, 0), let cb = CVPixelBufferGetBaseAddressOfPlane(pb, 1) else { out[name] = "no planes"; continue }
                let ybpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cbpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
                let yp = yb.assumingMemoryBound(to: UInt8.self), cp = cb.assumingMemoryBound(to: UInt8.self)
                var sy = 0.0, n = 0.0, scb = 0.0, scr = 0.0, nc = 0.0
                for yy in y0..<y1 { for xx in x0..<x1 { sy += Double(yp[yy * ybpr + xx]); n += 1 } }
                let cy0 = y0 / 2 + 1, cy1 = max(cy0, y1 / 2 - 1), cx0 = x0 / 2 + 1, cx1 = max(cx0, x1 / 2 - 1)
                for yy in cy0..<cy1 { for xx in cx0..<cx1 {
                    scb += Double(cp[yy * cbpr + 2 * xx]); scr += Double(cp[yy * cbpr + 2 * xx + 1]); nc += 1 } }
                out[name] = ["Y": (sy / max(n, 1) * 100).rounded() / 100, "Cb": (scb / max(nc, 1) * 100).rounded() / 100, "Cr": (scr / max(nc, 1) * 100).rounded() / 100]
            } else if fmt == kCVPixelFormatType_32BGRA {
                guard let base = CVPixelBufferGetBaseAddress(pb) else { out[name] = "no base"; continue }
                let bpr = CVPixelBufferGetBytesPerRow(pb), p = base.assumingMemoryBound(to: UInt8.self)
                var sb = 0.0, sg = 0.0, sr = 0.0, n = 0.0
                for yy in y0..<y1 { for xx in x0..<x1 { let i = yy * bpr + xx * 4; sb += Double(p[i]); sg += Double(p[i + 1]); sr += Double(p[i + 2]); n += 1 } }
                out[name] = ["R": (sr / max(n, 1) * 100).rounded() / 100, "G": (sg / max(n, 1) * 100).rounded() / 100, "B": (sb / max(n, 1) * 100).rounded() / 100]
            } else { out[name] = "format \(fourCC(fmt)) not measured" }
        }
        return out
    }
}

/// Shared rendering core of the diagnostic compositors. Same steps as ProductFrameCompositor.compose (declared → NormalizerLayer
/// fullRectangleEdges → SourceColorNormalizer.render) without the request ledger; one variable changes per mode.
final class T251CompCore: @unchecked Sendable {
    enum Mode: String { case replica = "Bp", nativeExtra = "C", destSpace = "Cp", bgra = "D" }
    let mode: Mode
    private let queue: DispatchQueue
    private let lock = NSLock()
    private var renderContext: AVVideoCompositionRenderContext?
    private var normalizer: SourceColorNormalizer?
    private var ciContext: CIContext?
    init(_ mode: Mode) { self.mode = mode; queue = DispatchQueue(label: "dev.ontheframe.t251.diag.\(mode.rawValue)") }

    var sourceAttributes: [String: any Sendable] {
        [kCVPixelBufferPixelFormatTypeKey as String: [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange], kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int]()]
    }
    var renderAttributes: [String: any Sendable] {
        [kCVPixelBufferPixelFormatTypeKey as String: mode == .bgra ? kCVPixelFormatType_32BGRA : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
         kCVPixelBufferIOSurfacePropertiesKey as String: [String: Int]()]
    }
    func contextChanged(_ c: AVVideoCompositionRenderContext) { lock.lock(); renderContext = c; lock.unlock() }

    final class RequestBox: @unchecked Sendable { let r: AVAsynchronousVideoCompositionRequest; init(_ r: AVAsynchronousVideoCompositionRequest) { self.r = r } }

    func start(_ request: AVAsynchronousVideoCompositionRequest) {
        let box = RequestBox(request)
        queue.async { [self] in
            let r = box.r
            switch compose(r) {
            case .success(let pb): r.finish(withComposedVideoFrame: pb)
            case .failure(let why):
                T251DiagStore.shared.fail("\(mode.rawValue): \(why.localizedDescription)")
                r.finish(with: why)
            }
        }
    }

    private func err(_ s: String) -> NSError { NSError(domain: "T251Diag", code: 1, userInfo: [NSLocalizedDescriptionKey: s]) }

    private func compose(_ r: AVAsynchronousVideoCompositionRequest) -> Result<CVPixelBuffer, NSError> {
        guard let ins = r.videoCompositionInstruction as? SharedFramePreviewInstruction else { return .failure(err("unexpected instruction")) }
        lock.lock(); let ctx = renderContext; lock.unlock()
        guard let ctx, let out = ctx.newPixelBuffer() else { return .failure(err("no output buffer")) }
        var layers: [NormalizerLayer] = []
        var declKey = "none"
        for l in ins.layers.reversed() {
            guard let src = r.sourceFrame(byTrackID: l.trackID) else { return .failure(err("source frame nil")) }
            guard CVPixelBufferGetPixelFormatType(src) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else { return .failure(err("source format")) }
            switch ProductFrameCompositor.declared(src, l.declaration) {
            case .success(let pb): layers.append(NormalizerLayer(pixelBuffer: pb, declaration: l.declaration, transform: l.transform, opacity: 1, fullRectangleEdges: true))
            case .failure(let why): return .failure(err("\(why)"))
            }
            declKey = l.declaration.primaries.rawValue
        }
        do {
            if normalizer == nil { normalizer = try SourceColorNormalizer() }
            guard let n = normalizer else { return .failure(err("normalizer")) }
            switch mode {
            case .replica:
                _ = try n.render(layers: layers, into: out)
            case .destSpace:
                _ = try n.render(layers: layers, into: out)
                CVBufferSetAttachment(out, kCVImageBufferCGColorSpaceKey, n.destinationSpace, .shouldPropagate)
            case .nativeExtra:
                _ = try n.render(layers: layers, into: out)
                for e in T251DiagStore.shared.extrasFor(declKey) {
                    CVBufferSetAttachment(out, e.key as CFString, e.value, e.propagate ? .shouldPropagate : .shouldNotPropagate)
                }
            case .bgra:
                let (yuv, _) = try n.render(layers: layers)   // new 420v IOSurface buffer, BT.709 attachments, destination space
                if ciContext == nil, let w = CGColorSpace(name: CGColorSpace.extendedLinearSRGB) {
                    ciContext = CIContext(options: [.workingColorSpace: w, .cacheIntermediates: false])
                }
                guard let c = ciContext else { return .failure(err("CIContext")) }
                for (k, v) in SourceColorDeclaration.bt709.attachments { CVBufferSetAttachment(out, k as CFString, v as CFString, .shouldPropagate) }
                let img = CIImage(cvPixelBuffer: yuv, options: [.colorSpace: n.destinationSpace])
                c.render(img, to: out, bounds: CGRect(x: 0, y: 0, width: SourceColorNormalizer.outputWidth, height: SourceColorNormalizer.outputHeight),
                         colorSpace: n.destinationSpace)
            }
            if Int((r.compositionTime.seconds * 30).rounded()) == 15 {
                var d = T251Attach.describe(out, iccDir: nil, tag: "")
                d["patches"] = T251Attach.patches(out)
                d["destinationSpace"] = T251Attach.describeSpace(n.destinationSpace, iccFile: nil)
                T251DiagStore.shared.recordInternal("\(mode.rawValue)-\(declKey)", d)
            }
            return .success(out)
        } catch {
            return .failure(err("\(error)"))
        }
    }
}

final class T251CompReplica: NSObject, AVVideoCompositing, @unchecked Sendable {
    private let core = T251CompCore(.replica)
    var canConformColorOfSourceFrames: Bool { true }
    var sourcePixelBufferAttributes: [String: any Sendable]? { core.sourceAttributes }
    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] { core.renderAttributes }
    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { core.contextChanged(newRenderContext) }
    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) { core.start(request) }
}
final class T251CompNativeExtra: NSObject, AVVideoCompositing, @unchecked Sendable {
    private let core = T251CompCore(.nativeExtra)
    var canConformColorOfSourceFrames: Bool { true }
    var sourcePixelBufferAttributes: [String: any Sendable]? { core.sourceAttributes }
    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] { core.renderAttributes }
    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { core.contextChanged(newRenderContext) }
    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) { core.start(request) }
}
final class T251CompDestSpace: NSObject, AVVideoCompositing, @unchecked Sendable {
    private let core = T251CompCore(.destSpace)
    var canConformColorOfSourceFrames: Bool { true }
    var sourcePixelBufferAttributes: [String: any Sendable]? { core.sourceAttributes }
    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] { core.renderAttributes }
    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { core.contextChanged(newRenderContext) }
    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) { core.start(request) }
}
final class T251CompBGRA: NSObject, AVVideoCompositing, @unchecked Sendable {
    private let core = T251CompCore(.bgra)
    var canConformColorOfSourceFrames: Bool { true }
    var sourcePixelBufferAttributes: [String: any Sendable]? { core.sourceAttributes }
    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] { core.renderAttributes }
    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) { core.contextChanged(newRenderContext) }
    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) { core.start(request) }
}

/// Plain layer-backed AVPlayerLayer view with the product Preview's layer settings (PlayerNSView: black, resizeAspect, frame = bounds).
final class T251VideoView: NSView {
    let playerLayer = AVPlayerLayer()
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        playerLayer.videoGravity = .resizeAspect
        layer?.addSublayer(playerLayer)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true); playerLayer.frame = bounds; CATransaction.commit()
    }
}

@MainActor
enum PresentationDiagnosticT251 {
    static var windows: [NSWindow] = []
    static var players: [AVPlayer] = []
    static let frame15 = CMTime(value: 15, timescale: 30)
    static let order = ["N0", "A", "B", "Bp", "C", "Cp", "D"]
    static let labels: [String: String] = [
        "N0": "N0 원본 직접(합성 없음)", "A": "A 기본 합성기", "B": "B 제품 합성기(현재 Preview)", "Bp": "B′ 진단 복제(B와 같아야 함)",
        "C": "C B′ + 기본 합성기의 추가 색 첨부", "Cp": "C′ B′ + 렌더 색 공간(CGColorSpace) 첨부", "D": "D B′ 결과를 BGRA 형식으로(같은 색 의미)"]

    static func wait(_ seconds: Double, _ cond: () -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { if cond() { return true }; try? await Task.sleep(nanoseconds: 50_000_000) }
        return cond()
    }

    static func compProps(_ vc: AVVideoComposition?) -> [String: Any] {
        guard let vc else { return ["videoComposition": "none"] }
        return ["customVideoCompositorClass": vc.customVideoCompositorClass.map { "\($0)" } ?? "built-in",
                "colorPrimaries": vc.colorPrimaries ?? "-", "colorTransferFunction": vc.colorTransferFunction ?? "-", "colorYCbCrMatrix": vc.colorYCbCrMatrix ?? "-",
                "renderSize": "\(vc.renderSize)", "frameDuration": "\(vc.frameDuration.value)/\(vc.frameDuration.timescale)",
                "instructions": vc.instructions.map { "\(type(of: $0))" }]
    }

    static func variantComposition(_ plan: PlannedComposition, _ v: String) -> AVVideoComposition? {
        switch v {
        case "N0": return nil
        case "A": return plan.videoComposition
        case "B": return plan.renderingVideoComposition
        default:
            guard let m = plan.renderingVideoComposition.mutableCopy() as? AVMutableVideoComposition else { return nil }
            switch v {
            case "Bp": m.customVideoCompositorClass = T251CompReplica.self
            case "C": m.customVideoCompositorClass = T251CompNativeExtra.self
            case "Cp": m.customVideoCompositorClass = T251CompDestSpace.self
            default: m.customVideoCompositorClass = T251CompBGRA.self
            }
            return m.copy() as? AVVideoComposition
        }
    }

    static func makeItem(_ plan: PlannedComposition, _ url: URL, _ v: String) -> AVPlayerItem {
        if v == "N0" { return AVPlayerItem(url: url) }
        let item = AVPlayerItem(asset: plan.composition)
        item.videoComposition = variantComposition(plan, v)
        return item
    }

    /// Measurement: separate player, video output without pixel-buffer attributes, no layer.
    static func measure(_ plan: PlannedComposition, _ url: URL, _ v: String, iccDir: URL, tag: String) async -> [String: Any] {
        let item = makeItem(plan, url, v)
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
        item.add(output)
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        players.append(player)
        var r: [String: Any] = ["composition": compProps(item.videoComposition)]
        let ready = await wait(15) { item.status != .unknown }
        r["itemStatus"] = item.status == .readyToPlay ? "readyToPlay" : "status \(item.status.rawValue) \(item.error.map { "\($0)" } ?? "")"
        guard item.status == .readyToPlay, ready else { return r }
        _ = await player.seek(to: frame15, toleranceBefore: .zero, toleranceAfter: .zero)
        var got: CVPixelBuffer?, shownTime = CMTime.invalid, path = "paused seek"
        for attempt in 0..<2 {
            if attempt == 1 { path = "brief play from seek (fallback)"; _ = await player.seek(to: CMTime(value: 14, timescale: 30), toleranceBefore: .zero, toleranceAfter: .zero); player.rate = 1 }
            let end = Date().addingTimeInterval(5)
            while got == nil && Date() < end {
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: frame15, itemTimeForDisplay: &shown) { got = pb; shownTime = shown }
                else { try? await Task.sleep(nanoseconds: 30_000_000) }
            }
            player.rate = 0
            if got != nil { break }
        }
        r["capturePath"] = path
        guard let pb = got else { r["tap"] = "no buffer"; return r }
        r["shownFrame"] = shownTime.isNumeric ? Int((shownTime.seconds * 30).rounded()) : -1
        var d = T251Attach.describe(pb, iccDir: iccDir, tag: tag)
        d["patches"] = T251Attach.patches(pb)
        r["tap"] = d
        r["tapBuffer"] = pb   // kept in memory only for the extras comparison; removed before JSON
        return r
    }

    static func tapBuffer(_ v: [String: Any]?) -> CVPixelBuffer? {
        guard let o = v?["tapBuffer"] else { return nil }
        let a = o as AnyObject
        return CFGetTypeID(a) == CVPixelBufferGetTypeID() ? unsafeBitCast(a, to: CVPixelBuffer.self) : nil
    }

    static let colourWords = ["Color", "Gamma", "ICC", "Transfer", "Matrix", "Primaries", "Chroma", "ContentLight", "Mastering", "AmbientViewing"]

    /// Extras for C: colour attachments on A's tap buffer that B's tap buffer lacks. A colour space is copied only when its ICC data equals
    /// the normalizer destination space (the space B's pixels are rendered into); anything else is recorded as skipped.
    static func extras(_ a: CVPixelBuffer?, _ b: CVPixelBuffer?, destination: CGColorSpace?) -> ([(key: String, value: AnyObject, propagate: Bool)], [String]) {
        guard let a else { return ([], ["A buffer missing"]) }
        var out: [(key: String, value: AnyObject, propagate: Bool)] = [], notes: [String] = []
        for (prop, mode) in [(true, CVAttachmentMode.shouldPropagate), (false, CVAttachmentMode.shouldNotPropagate)] {
            let aa = (CVBufferCopyAttachments(a, mode) as? [String: Any]) ?? [:]
            let bb = b.flatMap { (CVBufferCopyAttachments($0, mode) as? [String: Any]) } ?? [:]
            for k in aa.keys.sorted() where bb[k] == nil {
                guard colourWords.contains(where: { k.contains($0) }) else { notes.append("not colour, not copied: \(k)"); continue }
                let o = aa[k]! as AnyObject
                if CFGetTypeID(o) == CGColorSpace.typeID {
                    let cs = unsafeBitCast(o, to: CGColorSpace.self)
                    let mine = cs.copyICCData().map { $0 as Data }, dest = destination?.copyICCData().map { $0 as Data }
                    let same = mine != nil && mine == dest
                    if same { out.append((k, o, prop)); notes.append("copied (ICC equals destination space): \(k)") }
                    else { notes.append("skipped (colour space differs from the rendered destination space): \(k) \(cs.name.map { $0 as String } ?? "unnamed")") }
                } else { out.append((k, o, prop)); notes.append("copied: \(k) = \(aa[k]!)") }
            }
        }
        if out.isEmpty { notes.append("no extra colour attachments: C equals B′") }
        return (out, notes)
    }

    static func cell(_ v: String, frame: NSRect, player: AVPlayer, in content: NSView) -> T251VideoView {
        let label = NSTextField(labelWithString: labels[v] ?? v)
        label.textColor = NSColor(white: 0.85, alpha: 1); label.font = .systemFont(ofSize: 12)
        label.frame = NSRect(x: frame.minX, y: frame.maxY + 2, width: frame.width, height: 16)
        content.addSubview(label)
        let view = T251VideoView(frame: frame)
        view.playerLayer.player = player
        content.addSubview(view)
        return view
    }

    static func run(folder: URL) async {
        let s = ProjectStore.shared
        var result: [String: Any] = ["harness": "T251-S1 presentation diagnostic", "start": ISO8601DateFormatter().string(from: Date())]
        _ = await wait(10) { s.editorWindow != nil }
        let iccDir = folder.appendingPathComponent("icc", isDirectory: true)
        try? FileManager.default.createDirectory(at: iccDir, withIntermediateDirectories: true)
        let src = folder.appendingPathComponent("sources")
        let files = ["SD601": src.appendingPathComponent("SD601.mp4"), "SD709": src.appendingPathComponent("SD709.mp4")]
        s.importFiles([files["SD601"]!, files["SD709"]!])
        let imported = await wait(120) { s.importing == 0 && s.assets.count >= 2 }
        result["import"] = imported ? "ok" : "timeout (\(s.assets.count))"
        if let n = try? SourceColorNormalizer() { result["normalizerDestinationSpace"] = T251Attach.describeSpace(n.destinationSpace, iccFile: iccDir.appendingPathComponent("normalizer-destination.icc")) }
        let destination = (try? SourceColorNormalizer())?.destinationSpace
        var fixtures: [String: Any] = [:]
        var displayPlans: [(String, PlannedComposition, URL)] = []
        for name in ["SD601", "SD709"] {
            var fx: [String: Any] = ["file": files[name]!.lastPathComponent]
            guard let a = s.assets.first(where: { $0.url.lastPathComponent == files[name]!.lastPathComponent }) else { fx["error"] = "not imported"; fixtures[name] = fx; continue }
            do {
                let t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
                let plan = try await CompositionPlanner.plan(t, media: s.mediaByID, settings: s.settings)
                fx["colorRoute"] = plan.colorRoute
                var variants: [String: [String: Any]] = [:]
                for v in ["N0", "A", "B", "Bp", "Cp", "D"] { variants[v] = await measure(plan, files[name]!, v, iccDir: iccDir, tag: "\(name)-\(v)") }
                let declKey = name == "SD601" ? SourceColorDeclaration.Primaries.smpteC.rawValue : SourceColorDeclaration.Primaries.bt709.rawValue
                let (ex, notes) = extras(tapBuffer(variants["A"]), tapBuffer(variants["B"]), destination: destination)
                T251DiagStore.shared.setExtras(ex, for: declKey)
                fx["extrasForC"] = notes
                fx["extrasDeclarationKey"] = declKey
                variants["C"] = await measure(plan, files[name]!, "C", iccDir: iccDir, tag: "\(name)-C")
                for k in variants.keys { variants[k]?["tapBuffer"] = nil }
                fx["variants"] = variants
                displayPlans.append((name, plan, files[name]!))
            } catch { fx["error"] = "\(error)" }
            fixtures[name] = fx
        }
        // display windows: one per fixture, 4 × 2 equal cells, paused at frame 15, no video output attached
        let cw: CGFloat = 336, ch: CGFloat = 189, gap: CGFloat = 8, lab: CGFloat = 18
        let W = 4 * cw + 5 * gap, H = 2 * (ch + lab) + 3 * gap
        var display: [String: Any] = [:]
        var views: [(String, String, T251VideoView, AVPlayerItem)] = []
        for (i, (name, plan, url)) in displayPlans.enumerated() {
            let win = NSWindow(contentRect: NSRect(x: 80, y: 560 - CGFloat(i) * (H + 60), width: W, height: H), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            win.isReleasedWhenClosed = false
            win.title = "T251 S1 진단 — \(name).mp4 (\(name == "SD601" ? "6/1/6" : "1/1/1")) · 프레임 15 · 일시정지"
            let content = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
            content.wantsLayer = true; content.layer?.backgroundColor = NSColor.black.cgColor
            win.contentView = content
            for (k, v) in order.enumerated() {
                let col = k % 4, row = k / 4
                let frame = NSRect(x: gap + CGFloat(col) * (cw + gap), y: H - CGFloat(row + 1) * (ch + lab + gap), width: cw, height: ch)
                let item = makeItem(plan, url, v)
                let player = AVPlayer(playerItem: item); player.isMuted = true; players.append(player)
                let view = cell(v, frame: frame, player: player, in: content)
                views.append((name, v, view, item))
            }
            let info = NSTextField(wrappingLabelWithString: "\(name).mp4 · 프레임 15 · 일시정지\n같은 창·같은 칸 크기에서 비교\n진단 빌드(T251-D1), 제품 경로 변경 없음\n화면 캡처는 소유자가 직접")
            info.textColor = NSColor(white: 0.85, alpha: 1); info.font = .systemFont(ofSize: 12)
            info.frame = NSRect(x: gap + 3 * (cw + gap), y: gap, width: cw, height: ch)
            content.addSubview(info)
            win.makeKeyAndOrderFront(nil)
            windows.append(win)
        }
        for (_, _, view, item) in views {
            _ = await wait(15) { item.status != .unknown }
            if let p = view.playerLayer.player { _ = await p.seek(to: frame15, toleranceBefore: .zero, toleranceAfter: .zero) }
        }
        for (name, v, view, item) in views {
            let ok = await wait(15) { view.playerLayer.isReadyForDisplay }
            let secs = item.currentTime().seconds
            let entry: [String: Any] = ["itemStatus": item.status.rawValue, "readyForDisplay": ok, "time": secs.isFinite ? secs : -1.0,
                                       "layerFrame": "\(view.playerLayer.frame)", "videoRect": "\(view.playerLayer.videoRect)",
                                       "windowBackingScale": Double(view.window?.backingScaleFactor ?? 0), "screen": view.window?.screen?.localizedName ?? "-",
                                       "windowColorSpace": view.window?.colorSpace?.localizedName ?? "nil (display)"]
            display["\(name)-\(v)"] = entry
        }
        result["fixtures"] = fixtures
        result["display"] = display
        result["compositorInternal"] = T251DiagStore.shared.internalSnapshot()
        result["compositorFailures"] = T251DiagStore.shared.failureSnapshot()
        result["end"] = ISO8601DateFormatter().string(from: Date())
        if JSONSerialization.isValidJSONObject(result), let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: folder.appendingPathComponent("presentation-diagnostic.json"))
        } else {
            try? "JSON serialization failed; description follows\n\(result)".write(to: folder.appendingPathComponent("presentation-diagnostic.json"), atomically: true, encoding: .utf8)
        }
        try? "done \(ISO8601DateFormatter().string(from: Date()))\n".write(to: folder.appendingPathComponent("presentation-diagnostic-done.txt"), atomically: true, encoding: .utf8)
    }
}
#endif
