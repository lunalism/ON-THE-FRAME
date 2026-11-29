#if DEBUG
import AppKit
import AVFoundation
import CoreVideo
import CryptoKit   // 136: SHA-256 of the pre-encoder ROI bytes
@testable import OnTheFrameEngine   // 129: reaches the DEBUG-internal ExportService.exportSourceNormalizedDebug (same as FullPreviewParitySelfTest)

/// SP-EXPORT-E4D-L1-COLOR-115B (DEBUG only, explicit argument `-OTFPreviewL1Patches` together with `-OTFPreviewL1 <M2|M3>`):
/// records the ACTUAL Preview item's 420v patch codes and every raw colour attachment per sampled frame. Same Preview item,
/// separate AVPlayerItemVideoOutput (itemCreatedHookForTest), same seek settlement and exact-time acquisition as the L1 prototype.
/// No Export, no screen capture, no RGB conversion before measuring, no colour reinterpretation, no verdict.
/// Patch layout: ParityFixtures.patchRect (generator) in the source's natural pixels, central 50 % interior, mapped with
/// CompositionPlanner.layerTransform of the placed clip, 2 output pixels further inside (identical to task 115A's export ROIs).
/// Writes only `<run folder>/l1-patches-result.json`.
extension PreviewOutputParityL1 {
    struct PatchStat: Codable { let n: Int; let mean: Double; let sd: Double; let min: Int; let max: Int }
    struct PatchRecord: Codable { let index: Int; let rgb: [Int]; let sourceRect: [Int]; let roi: [Int]; let y: PatchStat; let cb: PatchStat; let cr: PatchStat }
    struct AttachmentRecord: Codable { let key: String; let type: String; let value: String; let mode: String }
    struct PatchFrame: Codable {
        let frame: Int
        var requestedItemTime = ""
        var previewItemTime: String?
        var acquisition = ""
        var attempts = 0
        var otherItemTimesReturned: [String] = []
        var pixelFormat: String?
        var size: [Int]?
        var keyAttachments: [AttachmentRecord] = []
        var allAttachments: [AttachmentRecord] = []
        var identity = "NOT RUN"
        var identityDetail = ""
        var patches: [PatchRecord] = []
        var missing: [String] = []
        var settle: SeekSettlement?
    }
    struct PatchResult: Codable {
        let version: String
        let scenario: String
        var startedUTC = ""
        var finishedUTC = ""
        var appBinarySHA256 = ""
        var sourceSHA256: [String: String] = [:]
        var sourceSHA256After: [String: String] = [:]
        var sourceFormatDescription: [AttachmentRecord] = []
        var layerTransform = ""
        var naturalSize: [Double] = []
        var environmentRecordedNotRequired: [String: String] = [:]
        var setup: [String] = []
        var frames: [PatchFrame] = []
        var notes: [String] = []
        // SP-EXPORT-E4D-COLOR-PARITY-118A: subtitle-free Export of the same timeline (I601/I709 only)
        var exportOutcome: String?
        var exportFile: String?
        var exportSHA256: String?
        var exportBuiltinCompositor: Bool?
        // SP-EXPORT-E4D-COLOR-S2A-129 (-OTFS2AColor): Export through the DEBUG S1 source-normalizing route instead of the builtin compositor
        var exportRoute: String?
        var exportWallSeconds: Double?
        var s2aInstructions: [String] = []
        var s2aFrames: [String] = []
        var s2aRenderMs: [Double] = []
        var s2aErrors: [String] = []
        var s2aOutcomes: [String: Int] = [:]
        var s2aDiagnostics: [String: String] = [:]
        // SP-EXPORT-E4D-COLOR-S2B-130: the built mixed timeline (clip, lane, start, sourceIn, length, transform) and the DEBUG top-layer opacity
        var s2bTimeline: [String] = []
        var s2bTopLayerOpacity: Double?
        // SP-EXPORT-E4D-COLOR-S2B-136: pre-encoder output ROI (frames 19–29) and every request's arrival order, in completion order
        var s2bPreEncoderROI: [String] = []
        var s2aRequestOrder: [String] = []
    }

    static let patchIndices = [0, 5, 10, 11, 12, 13, 14, 15, 16]
    /// ParityFixtures.patchRGB entries for the indices above (app/Engine/Sources/OTFDevSupport/ParityFixtures.swift:42).
    static let patchRGB: [Int: [Int]] = [0: [0, 0, 0], 5: [127, 127, 127], 10: [255, 255, 255], 11: [191, 0, 0], 12: [0, 191, 0],
                                         13: [0, 0, 191], 14: [0, 191, 191], 15: [191, 0, 191], 16: [191, 191, 0]]
    /// ParityFixtures.patchRect, verbatim arithmetic.
    static func generatorPatchRect(_ i: Int, width w: Int, height h: Int) -> (x: Int, y: Int, w: Int, h: Int) {
        let c = i % 6, r = i / 6
        let x0 = Double(240 + 240 * c) / 1920, y0 = Double(320 + 180 * r) / 1080
        return (Int((x0 * Double(w)).rounded()), Int((y0 * Double(h)).rounded()), Int((160.0 / 1920 * Double(w)).rounded()), Int((140.0 / 1080 * Double(h)).rounded()))
    }

    static func attachmentRecord(_ key: String, _ v: AnyObject?, mode: String) -> AttachmentRecord {
        guard let v else { return AttachmentRecord(key: key, type: "absent", value: "", mode: mode) }
        return AttachmentRecord(key: key, type: CFCopyTypeIDDescription(CFGetTypeID(v)) as String, value: "\(v)", mode: mode)
    }

    static func patchStat(_ v: [Int]) -> PatchStat {
        guard !v.isEmpty else { return PatchStat(n: 0, mean: .nan, sd: .nan, min: -1, max: -1) }
        let m = Double(v.reduce(0, +)) / Double(v.count)
        let sd = (v.map { (Double($0) - m) * (Double($0) - m) }.reduce(0, +) / Double(v.count)).squareRoot()
        return PatchStat(n: v.count, mean: m, sd: sd, min: v.min() ?? -1, max: v.max() ?? -1)
    }

    /// SP-EXPORT-E4D-COLOR-PARITY-118A: task 117 independent fixtures (I_PCM, no AVAssetWriter). One clip at frame 0 on the base video lane,
    /// identity transform (fit 640x480 → 1440x1080 pillarbox, ×2.25 + 240, same layout as M2). Frame codes: source 0xE1 (601) / 0xE2 (709).
    static func independentScene(_ name: String, assets: [String: MediaAsset]) throws -> ParityScene {
        let file = name == "I601" ? "SD601.mp4" : "SD709.mp4", sid = name == "I601" ? 0xE1 : 0xE2
        guard let src = assets[file] else { throw L1Error.setup("missing source \(file)") }
        let t = try Timeline().registering(src).placing(media: src.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: FullPreviewParityScenes.id(1))
        let placed = FullPreviewParityScenes.pillar(sid)
        return ParityScene(name: name, timeline: t, reference: nil, frames: [0, 5, 15, 25], target: { _ in placed }, sourceFrame: { $0 },
                           sourceFile: { _ in file }, layout: { _ in [] }, colourTagged: true, roi: nil, upperLayer: nil, edgeFrames: [],
                           anchorFrame: nil, files: [file])
    }

    /// SP-EXPORT-E4D-COLOR-S2B-130 (DEBUG, Export only): predeclared 30-frame mixed timeline of the task 117 fixtures (DESIGN-predeclared.md).
    /// V1 (bottom): A = SD601 source 0–9 at 0–9, C = SD601 source 5–14 at 20–29. V2 (top, outward): B = SD709 source 15–24 at 10–19,
    /// D = SD709 source 0–9 at 20–29 shifted x −180 (one patch column). Built with the existing edits; any difference from the table stops.
    /// No Preview frames are measured in this mode (frames: []).
    static let s2bTopLayerOpacity = 0.5
    /// SP-EXPORT-E4D-COLOR-S2B-134: read-only reading of a task 117 source buffer (640x480 420v) at the compositor entry, before S1:
    /// frame code (generator code cells, luma, midpoint 125.5) and patch interior codes (central 50 %). No conversion, no attachment change.
    nonisolated static func inspectFixtureSource(_ track: CMPersistentTrackID, _ pb: CVPixelBuffer) -> String {
        guard CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, CVPixelBufferGetWidth(pb) == 640, CVPixelBufferGetHeight(pb) == 480 else {
            return "NOT READ: \(CVPixelBufferGetWidth(pb))x\(CVPixelBufferGetHeight(pb)) format \(CVPixelBufferGetPixelFormatType(pb))"
        }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let y = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self),
              let c = CVPixelBufferGetBaseAddressOfPlane(pb, 1)?.assumingMemoryBound(to: UInt8.self) else { return "NOT READ: planes" }
        let ypr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
        func mean(_ x: Int, _ yy: Int, _ w: Int, _ h: Int) -> Double {
            var s = 0, n = 0
            for j in (yy + h / 4)..<(yy + 3 * h / 4) { for i in (x + w / 4)..<(x + 3 * w / 4) { s += Int(y[j * ypr + i]); n += 1 } }
            return Double(s) / Double(n)
        }
        func bits(_ row: Double, _ count: Int) -> (Int, Double) {
            var v = 0, margin = Double.infinity
            for b in 0..<count {
                let m = mean(Int(((40.0 + Double(b) * 56) / 1920 * 640).rounded()), Int((row / 1080 * 480).rounded()), Int((48.0 / 1920 * 640).rounded()), Int((48.0 / 1080 * 480).rounded()))
                margin = min(margin, abs(m - 125.5)); v = (v << 1) | (m > 125.5 ? 1 : 0)
            }
            return (v, margin)
        }
        let (sid, m1) = bits(100, 8), (fr, m2) = bits(170, 16)
        var parts = [String(format: "code 0x%02X/%d margin %.1f", sid, fr, min(m1, m2))]
        for i in [0, 5, 10, 11, 12, 13, 14, 15, 16] {   // = patchIndices (local: this function is nonisolated)
            let col = i % 6, row = i / 6
            let x = Int((Double(240 + 240 * col) / 1920 * 640).rounded()), yy = Int((Double(320 + 180 * row) / 1080 * 480).rounded())
            let w = Int((160.0 / 1920 * 640).rounded()), h = Int((140.0 / 1080 * 480).rounded())
            let x0 = x + w / 4, x1 = x + 3 * w / 4, y0 = yy + h / 4, y1 = yy + 3 * h / 4
            var sy = 0, ny = 0, sb = 0, sr = 0, nc = 0, uniform = true, first: (Int, Int, Int)? = nil
            for j in y0..<y1 { for k in x0..<x1 { sy += Int(y[j * ypr + k]); ny += 1 } }
            for j in ((y0 + 1) / 2)..<(y1 / 2) { for k in ((x0 + 1) / 2)..<(x1 / 2) {
                let v = (Int(y[2 * j * ypr + 2 * k]), Int(c[j * cpr + 2 * k]), Int(c[j * cpr + 2 * k + 1]))
                if let f = first, f != v { uniform = false }; if first == nil { first = v }
                sb += v.1; sr += v.2; nc += 1 } }
            parts.append(String(format: "p%d %.2f/%.2f/%.2f%@", i, Double(sy) / Double(ny), Double(sb) / Double(nc), Double(sr) / Double(nc), uniform ? "" : " nonuniform"))
        }
        return parts.joined(separator: " ")
    }
    /// SP-EXPORT-E4D-COLOR-S2B-136: read-only copy of the composed 1920x1080 420v OUTPUT buffer, called by the S1 compositor after
    /// CIContext.render returned and before finish(withComposedVideoFrame:). Frames 19–29 only (composition time × 30, exact).
    /// ROI: luma columns 228–251 × rows 520–539; chroma samples 114–125 × 260–269 (4:2:0, interleaved CbCr). Values are hex bytes.
    /// No pixel, attachment or timestamp is written; the buffer is locked read-only (IOSurface CPU access) and unlocked before return.
    nonisolated static func capturePreEncoderROI(_ t: CMTime, _ seq: Int, _ pb: CVPixelBuffer) -> String? {
        guard t.timescale > 0, (t.value * 30) % Int64(t.timescale) == 0 else { return "NOT CAPTURED: non-frame composition time \(t.value)/\(t.timescale) seq \(seq)" }
        let k = Int(t.value * 30 / Int64(t.timescale))
        guard (19...29).contains(k) else { return nil }
        let fmt = CVPixelBufferGetPixelFormatType(pb)
        let w0 = CVPixelBufferGetWidthOfPlane(pb, 0), h0 = CVPixelBufferGetHeightOfPlane(pb, 0)
        let w1 = CVPixelBufferGetWidthOfPlane(pb, 1), h1 = CVPixelBufferGetHeightOfPlane(pb, 1)
        guard fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, CVPixelBufferGetPlaneCount(pb) == 2, w0 == 1920, h0 == 1080, w1 == 960, h1 == 540 else {
            return "NOT CAPTURED: frame \(k) seq \(seq) format \(fmt) planes \(CVPixelBufferGetPlaneCount(pb)) \(w0)x\(h0) \(w1)x\(h1)"
        }
        func tag(_ key: CFString) -> String { var mode = CVAttachmentMode.shouldPropagate; return (CVBufferCopyAttachment(pb, key, &mode) as? String) ?? "nil" }
        let att = "p=\(tag(kCVImageBufferColorPrimariesKey)) t=\(tag(kCVImageBufferTransferFunctionKey)) m=\(tag(kCVImageBufferYCbCrMatrixKey))"
        guard CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { return "NOT CAPTURED: frame \(k) seq \(seq) lock failed" }
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let y = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self),
              let c = CVPixelBufferGetBaseAddressOfPlane(pb, 1)?.assumingMemoryBound(to: UInt8.self) else { return "NOT CAPTURED: frame \(k) seq \(seq) planes" }
        let ypr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
        var luma: [UInt8] = [], chroma: [UInt8] = []
        luma.reserveCapacity(480); chroma.reserveCapacity(240)
        for row in 520..<540 { for col in 228..<252 { luma.append(y[row * ypr + col]) } }
        for row in 260..<270 { for col in 114..<126 { chroma.append(c[row * cpr + 2 * col]); chroma.append(c[row * cpr + 2 * col + 1]) } }
        let hex: ([UInt8]) -> String = { $0.map { String(format: "%02x", $0) }.joined() }
        let sha = SHA256.hash(data: Data(luma + chroma)).map { String(format: "%02x", $0) }.joined()
        return "stage=post-CIContext.render/pre-finish(withComposedVideoFrame:) frame=\(k) time=\(t.value)/\(t.timescale) seq=\(seq) fmt=420v "
            + "plane0=\(w0)x\(h0)/\(ypr) plane1=\(w1)x\(h1)/\(cpr) att=\(att.replacingOccurrences(of: " ", with: ",")) "
            + "roiY=228-251x520-539 roiC=114-125x260-269 sha256=\(sha) Y=\(hex(luma)) CbCr=\(hex(chroma))"
    }
    /// SP-EXPORT-E4D-GEOMETRY-EVIDENCE-139: read-only geometry-evidence copy of the composed 1920x1080 420v OUTPUT buffer at the task 136
    /// capture point (after CIContext.render returned, before finish(withComposedVideoFrame:)). All frames (exact composition time × 30).
    /// ROI tables are generated from the frozen Stage A plan (plan-frozen.json) and echoed in the record for verification.
    /// Windows: raw luma bytes (row-major) + interleaved CbCr of the covering chroma samples. ROIs: per-plane mean/min/max + SHA-256 of the
    /// raw ROI bytes (luma rows, then chroma rows (y0+1)/2..<y1/2, cols (x0+1)/2..<x1/2). Nothing is written to the buffer.
    nonisolated static func captureGeometryEvidence(_ t: CMTime, _ seq: Int, _ pb: CVPixelBuffer) -> String? {
        guard t.timescale > 0, (t.value * 30) % Int64(t.timescale) == 0 else { return "NOT CAPTURED: non-frame composition time \(t.value)/\(t.timescale) seq \(seq)" }
        let k = Int(t.value * 30 / Int64(t.timescale))
        let fmt = CVPixelBufferGetPixelFormatType(pb)
        let w0 = CVPixelBufferGetWidthOfPlane(pb, 0), h0 = CVPixelBufferGetHeightOfPlane(pb, 0)
        let w1 = CVPixelBufferGetWidthOfPlane(pb, 1), h1 = CVPixelBufferGetHeightOfPlane(pb, 1)
        guard fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, CVPixelBufferGetPlaneCount(pb) == 2, w0 == 1920, h0 == 1080, w1 == 960, h1 == 540 else {
            return "NOT CAPTURED: frame \(k) seq \(seq) format \(fmt) planes \(CVPixelBufferGetPlaneCount(pb)) \(w0)x\(h0) \(w1)x\(h1)"
        }
        func tag(_ key: CFString) -> String { var mode = CVAttachmentMode.shouldPropagate; return (CVBufferCopyAttachment(pb, key, &mode) as? String) ?? "nil" }
        let att = "p=\(tag(kCVImageBufferColorPrimariesKey)),t=\(tag(kCVImageBufferTransferFunctionKey)),m=\(tag(kCVImageBufferYCbCrMatrixKey))"
        let wins: [(String, Int, Int, Int, Int)] = [   // id, c0, c1, r0, r1 (half-open), from plan-frozen.json
            ("X60", 48, 72, 520, 540), ("X240", 228, 252, 520, 540), ("X1500", 1488, 1512, 520, 540), ("X1680", 1668, 1692, 520, 540), ("D10top", 1000, 1040, 488, 512), ("D10bottom", 1000, 1040, 627, 651), ("D10left", 948, 972, 540, 600), ("D10right", 1068, 1092, 540, 600), ("C5top", 1360, 1400, 308, 332), ("C5bottom", 1360, 1400, 447, 471)]
        let rois: [(String, Int, Int, Int, Int)] = [   // id, x0, y0, x1, y1 (half-open), from plan-frozen.json
            ("Cp0", 452, 357, 507, 422), ("Cp5", 1352, 357, 1407, 422), ("Cp10", 1172, 537, 1227, 602), ("Cp11", 1352, 537, 1407, 602), ("Cp12", 452, 717, 507, 782), ("Cp13", 632, 717, 687, 782),
            ("Cp14", 812, 717, 867, 782), ("Cp15", 992, 717, 1047, 782), ("Cp16", 1172, 717, 1227, 782), ("Dp0_region", 272, 357, 327, 422), ("Dp12_region", 272, 717, 327, 782), ("D_bg_over_black", 80, 500, 220, 560),
            ("D_bg_over_C_bg", 300, 500, 400, 560), ("C_bg_only", 1520, 500, 1660, 560), ("code_C_sid0", 279, 111, 296, 134), ("code_D_sid0", 99, 111, 116, 134), ("code_C_sid1", 321, 111, 339, 134), ("code_D_sid1", 141, 111, 159, 134),
            ("code_C_sid2", 364, 111, 381, 134), ("code_D_sid2", 184, 111, 201, 134), ("code_C_sid3", 405, 111, 422, 134), ("code_D_sid3", 225, 111, 242, 134), ("code_C_sid4", 447, 111, 465, 134), ("code_D_sid4", 267, 111, 285, 134),
            ("code_C_sid5", 490, 111, 507, 134), ("code_D_sid5", 310, 111, 327, 134), ("code_C_sid6", 531, 111, 548, 134), ("code_D_sid6", 351, 111, 368, 134), ("code_C_sid7", 573, 111, 591, 134), ("code_D_sid7", 393, 111, 411, 134),
            ("code_C_frame0", 279, 183, 296, 206), ("code_D_frame0", 99, 183, 116, 206), ("code_C_frame1", 321, 183, 339, 206), ("code_D_frame1", 141, 183, 159, 206), ("code_C_frame2", 364, 183, 381, 206), ("code_D_frame2", 184, 183, 201, 206),
            ("code_C_frame3", 405, 183, 422, 206), ("code_D_frame3", 225, 183, 242, 206), ("code_C_frame4", 447, 183, 465, 206), ("code_D_frame4", 267, 183, 285, 206), ("code_C_frame5", 490, 183, 507, 206), ("code_D_frame5", 310, 183, 327, 206),
            ("code_C_frame6", 531, 183, 548, 206), ("code_D_frame6", 351, 183, 368, 206), ("code_C_frame7", 573, 183, 591, 206), ("code_D_frame7", 393, 183, 411, 206), ("code_C_frame8", 616, 183, 633, 206), ("code_D_frame8", 436, 183, 453, 206),
            ("code_C_frame9", 657, 183, 674, 206), ("code_D_frame9", 477, 183, 494, 206), ("code_C_frame10", 699, 183, 717, 206), ("code_D_frame10", 519, 183, 537, 206), ("code_C_frame11", 742, 183, 759, 206), ("code_D_frame11", 562, 183, 579, 206),
            ("code_C_frame12", 783, 183, 800, 206), ("code_D_frame12", 603, 183, 620, 206), ("code_C_frame13", 825, 183, 843, 206), ("code_D_frame13", 645, 183, 663, 206), ("code_C_frame14", 868, 183, 885, 206), ("code_D_frame14", 688, 183, 705, 206),
            ("code_C_frame15", 909, 183, 926, 206), ("code_D_frame15", 729, 183, 746, 206)]
        guard CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { return "NOT CAPTURED: frame \(k) seq \(seq) lock failed" }
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let y = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self),
              let c = CVPixelBufferGetBaseAddressOfPlane(pb, 1)?.assumingMemoryBound(to: UInt8.self) else { return "NOT CAPTURED: frame \(k) seq \(seq) planes" }
        let ypr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
        let hex: ([UInt8]) -> String = { $0.map { String(format: "%02x", $0) }.joined() }
        var parts: [String] = ["stage=post-CIContext.render/pre-finish(withComposedVideoFrame:)", "format=geom139-v1", "frame=\(k)", "time=\(t.value)/\(t.timescale)",
                               "seq=\(seq)", "fmt=420v", "plane0=\(w0)x\(h0)/\(ypr)", "plane1=\(w1)x\(h1)/\(cpr)", "att=\(att)"]
        var all: [UInt8] = []
        for (id, c0, c1, r0, r1) in wins {
            var lb: [UInt8] = [], cb: [UInt8] = []
            for row in r0..<r1 { for col in c0..<c1 { lb.append(y[row * ypr + col]) } }
            for row in (r0 / 2)..<((r1 + 1) / 2) { for col in (c0 / 2)..<((c1 + 1) / 2) { cb.append(c[row * cpr + 2 * col]); cb.append(c[row * cpr + 2 * col + 1]) } }
            all += lb; all += cb
            parts.append("W:\(id):\(c0),\(c1),\(r0),\(r1):Y=\(hex(lb)):C=\(hex(cb))")
        }
        for (id, x0, y0, x1, y1) in rois {
            var ly: [UInt8] = [], lcb: [UInt8] = [], lcr: [UInt8] = []
            for row in y0..<y1 { for col in x0..<x1 { ly.append(y[row * ypr + col]) } }
            for row in ((y0 + 1) / 2)..<(y1 / 2) { for col in ((x0 + 1) / 2)..<(x1 / 2) { lcb.append(c[row * cpr + 2 * col]); lcr.append(c[row * cpr + 2 * col + 1]) } }
            func stat(_ v: [UInt8]) -> String {
                guard let mn = v.min(), let mx = v.max() else { return "empty" }
                let s = v.reduce(0) { $0 + Int($1) }
                return String(format: "%.4f/%d/%d/%d", Double(s) / Double(v.count), Int(mn), Int(mx), v.count)
            }
            let raw = ly + lcb + lcr; all += raw
            let sha = SHA256.hash(data: Data(raw)).map { String(format: "%02x", $0) }.joined()
            parts.append("R:\(id):\(x0),\(y0),\(x1),\(y1):Y=\(stat(ly)):Cb=\(stat(lcb)):Cr=\(stat(lcr)):sha=\(sha)")
        }
        parts.append("frameSHA256=" + SHA256.hash(data: Data(all)).map { String(format: "%02x", $0) }.joined())
        return parts.joined(separator: " ")
    }
    static func mixedScene(assets: [String: MediaAsset]) throws -> ParityScene {
        guard let a601 = assets["SD601.mp4"], let a709 = assets["SD709.mp4"] else { throw L1Error.setup("S2B needs SD601.mp4 and SD709.mp4") }
        let id = FullPreviewParityScenes.id, v2 = id(11)
        var t = try Timeline().registering(a601).registering(a709).addingLane(.video, name: "V2", id: v2, outward: true)
        t = try t.placing(media: a601.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: id(1)).trimming(clip: id(1), sourceIn: 0, length: 10)
        t = try t.placing(media: a709.id, at: 10, videoLane: v2, audioLane: nil, clipID: id(2)).trimming(clip: id(2), sourceIn: 15, length: 10)
        t = try t.placing(media: a601.id, at: 20, videoLane: Lane.videoID, audioLane: nil, clipID: id(3)).trimming(clip: id(3), sourceIn: 5, length: 10)
        t = try t.placing(media: a709.id, at: 20, videoLane: v2, audioLane: nil, clipID: id(4)).trimming(clip: id(4), sourceIn: 0, length: 10)
        t = try t.settingTransform(clip: id(4), ClipTransform(scale: 1, x: -180, y: 0))
        let want: [(UUID, UUID, UUID, Int, Int, ClipTransform?)] = [(id(1), a601.id, Lane.videoID, 0, 0, nil), (id(2), a709.id, v2, 10, 15, nil),
                                                                    (id(3), a601.id, Lane.videoID, 20, 5, nil), (id(4), a709.id, v2, 20, 0, ClipTransform(scale: 1, x: -180, y: 0))]
        let got = t.clips.sorted { ($0.start, $0.lane == v2 ? 1 : 0) < ($1.start, $1.lane == v2 ? 1 : 0) }
        guard t.durationFrames == 30, t.audioClips.isEmpty, t.subtitles.isEmpty, t.spectra.isEmpty, got.count == 4,
              zip(got, want).allSatisfy({ c, w in c.id == w.0 && c.mediaID == w.1 && c.lane == w.2 && c.start == w.3 && c.sourceIn == w.4 && c.length == 10 && (c.transform ?? .identity) == (w.5 ?? .identity) }),
              t.lanes(.video).first?.id == v2 else {
            throw L1Error.setup("S2B timeline differs from the predeclared table: duration \(t.durationFrames), clips \(t.clips.map { "\($0.start)/\($0.sourceIn)/\($0.length)" })")
        }
        return ParityScene(name: "S2B", timeline: t, reference: nil, frames: [], target: { _ in nil }, sourceFrame: { _ in nil },
                           sourceFile: { _ in nil }, layout: { _ in [] }, colourTagged: true, roi: nil, upperLayer: nil, edgeFrames: [],
                           anchorFrame: nil, files: ["SD601.mp4", "SD709.mp4"])
    }

    static func runPatches(folder: URL, args: [String]) async {
        let scenario = FullPreviewParitySelfTest.value(after: "-OTFPreviewL1", in: args) ?? "?"
        var r = PatchResult(version: "l1-patches-115b", scenario: scenario)
        let iso = ISO8601DateFormatter()
        r.startedUTC = iso.string(from: Date())
        do { try await executePatches(folder: folder, result: &r) }
        catch { r.setup.append("execution stopped: \(error)") }
        r.finishedUTC = iso.string(from: Date())
        FullPreviewParitySelfTest.write(r, folder.appendingPathComponent("l1-patches-result.json"))
        FullPreviewParitySelfTest.finish()
    }

    static func executePatches(folder: URL, result r: inout PatchResult) async throws {
        guard ["M2", "M3", "I601", "I709", "S2B"].contains(r.scenario) else { throw L1Error.setup("patch mode is defined for M2, M3, I601, I709 and S2B only (got \(r.scenario))") }
        if r.scenario == "S2B", !CommandLine.arguments.contains("-OTFS2AColor") { throw L1Error.setup("S2B runs only with -OTFS2AColor") }
        let s = ProjectStore.shared
        let box = Box()
        s.itemCreatedHookForTest = { item, g in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(o)
            box.outputs.append((item: item, output: o, generation: g))
        }
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let view = s.previewHost, let window = s.editorWindow else { throw L1Error.setup("editor window or preview view missing") }
        NSApp.activate(); window.makeKeyAndOrderFront(nil)
        r.environmentRecordedNotRequired = [
            "windowBackingScale": "\(window.backingScaleFactor)",
            "windowScreen": window.screen?.localizedName ?? "unknown",
            "windowScreenColorSpace": window.screen?.colorSpace?.localizedName ?? "unknown",
            "note": "recorded only; measurements come from the Preview item's video output, not from the display"]
        r.appBinarySHA256 = FullPreviewParitySelfTest.appBinaryHash()

        let src = folder.appendingPathComponent("sources")
        var assets: [String: MediaAsset] = [:]
        for n in (try? FileManager.default.contentsOfDirectory(atPath: src.path)) ?? [] where n.hasSuffix(".mp4") || n.hasSuffix(".mov") {
            let a = try await MediaProbe.inspect(src.appendingPathComponent(n)); s.assetCache[a.url.standardizedFileURL.path] = a; assets[n] = a
        }
        let scene = try (r.scenario == "S2B" ? mixedScene(assets: assets)   // 130
                         : r.scenario.hasPrefix("I") ? independentScene(r.scenario, assets: assets) : FullPreviewParityScenes.make(r.scenario, assets: assets))   // 118A
        if r.scenario == "S2B" {
            let names = [assets["SD601.mp4"]!.id: "SD601.mp4", assets["SD709.mp4"]!.id: "SD709.mp4"]
            r.s2bTimeline = ["durationFrames \(scene.timeline.durationFrames); video lanes top first: " + scene.timeline.lanes(.video).map(\.name).joined(separator: ", ")]
                + scene.timeline.clips.sorted { $0.start < $1.start }.map { c in
                    "clip \(c.id.uuidString.suffix(4)) lane \(scene.timeline.laneInfo(c.lane ?? Lane.videoID)?.name ?? "?") \(names[c.mediaID] ?? "?") start \(c.start) sourceIn \(c.sourceIn) length \(c.length) transform \(c.transform.map { "scale \($0.scale) x \($0.x) y \($0.y)" } ?? "identity")"
                }
        }
        for f in scene.files { r.sourceSHA256[f] = FullPreviewParityIO.sha256(src.appendingPathComponent(f)) }
        defer { for f in scene.files { r.sourceSHA256After[f] = FullPreviewParityIO.sha256(src.appendingPathComponent(f)) } }
        // Source format description (separate from buffer attachments and pixels).
        if let file = scene.files.first {
            let track = try await AVURLAsset(url: src.appendingPathComponent(file)).loadTracks(withMediaType: .video)[0]
            if let d = try await track.load(.formatDescriptions).first {
                let ext = CMFormatDescriptionGetExtensions(d) as? [String: Any] ?? [:]
                for k in [kCMFormatDescriptionExtension_ColorPrimaries, kCMFormatDescriptionExtension_TransferFunction,
                          kCMFormatDescriptionExtension_YCbCrMatrix, kCMFormatDescriptionExtension_FullRangeVideo] {
                    r.sourceFormatDescription.append(attachmentRecord(k as String, ext[k as String].map { $0 as AnyObject }, mode: "formatDescription"))
                }
            }
        }

        s.loadTimelineForTest(scene.timeline)
        let applied = await LaneSelfTest.waitUntil(15) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay }
        guard applied, s.timeline == scene.timeline else { throw L1Error.setup("timeline not applied") }
        guard let item = s.player.currentItem, let entry = box.outputs.last(where: { $0.item === item }) else {
            throw L1Error.setup("no L1 video output on the current Preview item (hook not applied)")
        }
        guard item.videoComposition?.customVideoCompositorClass == nil else { throw L1Error.setup("custom compositor on the Preview item (builtin only)") }
        r.setup.append("Preview item \(ObjectIdentifier(item)) generation \(entry.generation); item outputs \(item.outputs.count) (L1 output separate); no Export in this mode")
        s.selection = nil

        // Patch mapping: the placed clip's CompositionPlanner.layerTransform.
        let media = s.mediaByID, render = CGSize(width: 1920, height: 1080)
        guard let clip = try CompositionPlanner.layerStack(scene.timeline, from: 5, to: 6, media: media, render: render).first, let m = media[clip.mediaID] else {
            throw L1Error.setup("placed clip not found")
        }
        let map = CompositionPlanner.layerTransform(m, clip.effectiveTransform, render: render)
        r.layerTransform = "\(map)"; r.naturalSize = [Double(m.naturalSize.width), Double(m.naturalSize.height)]
        let nw = Int(m.naturalSize.width.rounded()), nh = Int(m.naturalSize.height.rounded())

        for k in scene.frames {
            var f = PatchFrame(frame: k)
            let want = CMTime(value: CMTimeValue(k), timescale: 30)
            f.requestedItemTime = "\(want.value)/\(want.timescale)"
            let (settled, d) = await FullPreviewParitySelfTest.settle(k, scene: scene, view: view)
            f.settle = d
            guard settled else { f.missing.append("preview not settled: \(d.outcome)"); r.frames.append(f); continue }
            guard s.player.currentItem === item else { f.missing.append("Preview item changed"); r.frames.append(f); continue }
            var buffer: CVPixelBuffer?
            let deadline = CACurrentMediaTime() + 5
            while CACurrentMediaTime() < deadline {
                f.attempts += 1
                let hasNew = entry.output.hasNewPixelBuffer(forItemTime: want)
                if hasNew || f.attempts % 10 == 1 {
                    var t = CMTime.invalid
                    if let b = entry.output.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &t) {
                        if t.isNumeric && t.value * 30 == CMTimeValue(k) * CMTimeValue(t.timescale) {
                            buffer = b; f.previewItemTime = "\(t.value)/\(t.timescale)"
                            f.acquisition = hasNew ? "hasNewPixelBuffer → copyPixelBuffer" : "copyPixelBuffer (no hasNew signal; paused item)"
                            break
                        }
                        if f.otherItemTimesReturned.count < 8 { f.otherItemTimesReturned.append(t.isNumeric ? "\(t.value)/\(t.timescale)" : "non-numeric") }
                    }
                }
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            guard let pb = buffer else { f.missing.append("no Preview buffer with item time exactly \(k)/30 within 5 s"); r.frames.append(f); continue }
            let fmt = CVPixelBufferGetPixelFormatType(pb)
            f.pixelFormat = fourCC(fmt)
            f.size = [CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb)]
            // Raw attachments: the colour keys with their attachment mode, then every attachment of both modes.
            for key in [kCVImageBufferColorPrimariesKey, kCVImageBufferTransferFunctionKey, kCVImageBufferYCbCrMatrixKey,
                        kCVImageBufferCGColorSpaceKey, kCVImageBufferICCProfileKey] {
                var mode = CVAttachmentMode.shouldPropagate
                let v = CVBufferCopyAttachment(pb, key, &mode)
                f.keyAttachments.append(attachmentRecord(key as String, v, mode: v == nil ? "n/a" : (mode == .shouldPropagate ? "shouldPropagate" : "shouldNotPropagate")))
            }
            for (modeName, mode) in [("shouldPropagate", CVAttachmentMode.shouldPropagate), ("shouldNotPropagate", CVAttachmentMode.shouldNotPropagate)] {
                if let all = CVBufferCopyAttachments(pb, mode) as? [String: Any] {
                    for (key, v) in all.sorted(by: { $0.key < $1.key }) { f.allAttachments.append(attachmentRecord(key, v as AnyObject, mode: modeName)) }
                }
            }
            guard fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else { f.missing.append("pixel format \(fourCC(fmt)) is not 420v"); r.frames.append(f); continue }
            // Frame identity (same reader as task 113).
            let native = FullPreviewParityIO.planes(pb, declaration: ColorDeclaration(primaries: nil, transfer: nil, matrix: nil, fullRange: false, origin: "Preview 420v (range from pixel format)"))
            if let placed = scene.target(k), let expect = scene.sourceFrame(k) {
                let rd = ParityCode.read(placed: placed, luma: ParityCode.nativeSampler(native))
                let ok = rd.map { $0.sourceID == placed.sourceID && $0.frame == expect && $0.margin >= ParityThresholdsV1.codeMarginMinimum }
                f.identity = ok == true ? "MATCH" : (ok == false ? "MISMATCH" : "INCONCLUSIVE")
                f.identityDetail = "expected id \(placed.sourceID) frame \(expect); read \(rd.map { "id \($0.sourceID) frame \($0.frame) margin \($0.margin)" } ?? "unreadable")"
            }
            // Patch codes straight from the planes.
            CVPixelBufferLockBaseAddress(pb, .readOnly)
            if let yb = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self),
               let cb = CVPixelBufferGetBaseAddressOfPlane(pb, 1)?.assumingMemoryBound(to: UInt8.self) {
                let ybpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cbpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
                let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb)
                for i in patchIndices {
                    let pr = generatorPatchRect(i, width: nw, height: nh)
                    let a = CGPoint(x: Double(pr.x) + Double(pr.w) / 4, y: Double(pr.y) + Double(pr.h) / 4).applying(map)
                    let b = CGPoint(x: Double(pr.x) + 3 * Double(pr.w) / 4, y: Double(pr.y) + 3 * Double(pr.h) / 4).applying(map)
                    let x0 = max(0, Int(ceil(a.x + 2))), x1 = min(w, Int(floor(b.x - 2))), y0 = max(0, Int(ceil(a.y + 2))), y1 = min(h, Int(floor(b.y - 2)))
                    var Y: [Int] = [], CB: [Int] = [], CR: [Int] = []
                    if x1 > x0 && y1 > y0 {
                        for y in y0..<y1 { for x in x0..<x1 { Y.append(Int(yb[y * ybpr + x])) } }
                        let cx0 = (x0 + 1) / 2, cx1 = x1 / 2, cy0 = (y0 + 1) / 2, cy1 = y1 / 2
                        if cx1 > cx0 && cy1 > cy0 {
                            for y in cy0..<cy1 { for x in cx0..<cx1 { CB.append(Int(cb[y * cbpr + 2 * x])); CR.append(Int(cb[y * cbpr + 2 * x + 1])) } }
                        }
                    }
                    f.patches.append(PatchRecord(index: i, rgb: patchRGB[i] ?? [], sourceRect: [pr.x, pr.y, pr.w, pr.h], roi: [x0, y0, x1 - x0, y1 - y0],
                                                 y: patchStat(Y), cb: patchStat(CB), cr: patchStat(CR)))
                }
            } else { f.missing.append("plane base addresses unavailable") }
            CVPixelBufferUnlockBaseAddress(pb, .readOnly)
            r.frames.append(f)
        }
        if r.scenario.hasPrefix("I") || r.scenario == "S2B" {   // 118A: one subtitle-free Export through the existing ExportService (builtin), decoded outside the app
            let out = folder.appendingPathComponent("out")
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            let dest = ExportDestination(url: out.appendingPathComponent("export.mp4"), confirmedReplace: false, identityAtConfirmation: nil)
            let outcome: ExportOutcome
            let t0 = Date()
            if CommandLine.arguments.contains("-OTFS2AColor") {   // 129: explicit DEBUG flag only
                r.exportRoute = "S2A ExportService.exportSourceNormalizedDebug (S1 SourceColorNormalizer, EXPERIMENTAL gamma~1.961, D2 open)"
                r.exportBuiltinCompositor = false
                let log = SourceNormalizationLog()
                if r.scenario == "S2B" { log.setSourceInspector { inspectFixtureSource($0, $1) } }   // 134: source pixels before S1 (read-only)
                if r.scenario == "S2B" { log.setOutputInspector { captureGeometryEvidence($0, $1, $2) } }   // 139 (supersedes the 136 ROI): output pixels before the encoder (read-only)
                let opacity: Double? = r.scenario == "S2B" ? s2bTopLayerOpacity : nil   // 130: DEBUG experimental overlap opacity (S2B only)
                r.s2bTopLayerOpacity = opacity
                outcome = await ExportService.exportSourceNormalizedDebug(scene.timeline, media: media, enabled: true, to: dest, diagnostics: log, debugTopLayerOpacity: opacity)
                let snap = log.snapshot
                func ts(_ t: CMTime) -> String { "\(t.value)/\(t.timescale)" }
                r.s2aInstructions = snap.instructions.map { i in "start \(ts(i.start)) dur \(ts(i.duration)) " + i.layers.map { "track \($0.trackID) \($0.sourceFile) source \(ts($0.sourceStart)) opacity \($0.opacity) p=\($0.declaration.primaries.rawValue) t=\($0.declaration.transfer.rawValue) m=\($0.declaration.matrix.rawValue)" }.joined(separator: "; ") }
                r.s2aFrames = snap.frames.map { f in "out \(ts(f.time)) " + f.sources.map { o in
                    "track \(o.trackID) qtMovieTime(compositionTime) \(o.qtMovieTimeCompositionTime.map(ts) ?? "nil") buffer p=\(o.bufferPrimaries ?? "nil") t=\(o.bufferTransfer ?? "nil") m=\(o.bufferMatrix ?? "nil") fmt=\(fourCC(o.pixelFormat)) | expected \(o.expected) | source \(o.inspection ?? "not inspected")"
                }.joined(separator: "; ") }
                r.s2aRenderMs = snap.frames.map(\.renderMilliseconds)
                r.s2bPreEncoderROI = snap.frames.compactMap(\.outputCapture)   // 136
                r.s2aRequestOrder = snap.frames.map { "out \(ts($0.time)) seq \($0.requestSequence)" }   // 136
                r.s2aErrors = snap.errors
                r.s2aOutcomes = ["finished": snap.finished, "cancelled": snap.cancelled, "failed": snap.failed]
                if let d = snap.diagnostics {
                    r.s2aDiagnostics = ["destinationColorSpace": d.destinationColorSpace, "workingColorSpace": d.workingColorSpace, "transferConvention": d.transferConvention,
                                        "sourceColorSpaces": d.sourceColorSpaces.joined(separator: " | "), "outputAttachments": d.outputAttachments.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")]
                }
            } else {
                r.exportRoute = "builtin ExportService.export (118A)"
                let plan = try await CompositionPlanner.plan(scene.timeline, media: media, settings: .m1)
                r.exportBuiltinCompositor = plan.videoComposition.customVideoCompositorClass == nil
                outcome = await ExportService.export(plan, to: dest, sources: Array(media.values), progress: { _ in })
            }
            r.exportWallSeconds = Date().timeIntervalSince(t0)
            r.exportOutcome = "\(outcome)"
            if case .completed(let u) = outcome { r.exportFile = u.path; r.exportSHA256 = FullPreviewParityIO.sha256(u) }
        }
        r.notes.append("Measurements only: no verdict, no tolerance, no colour conversion. Comparison with task 115A is done outside the app.")
    }
}
#endif
