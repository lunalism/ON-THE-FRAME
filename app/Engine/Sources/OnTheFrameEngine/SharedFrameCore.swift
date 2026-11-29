#if DEBUG
import CoreVideo
import Foundation

/// SP-EXPORT-E4D-SHARED-CORE-145 — DEBUG ONLY proof. One frame-composition implementation used by every AVFoundation adapter (Preview item
/// video composition and AVAssetReaderVideoCompositionOutput) through the existing S1 source-normalizing compositor.
/// The immutable `RenderSnapshot` travels inside each `SourceNormalizedInstruction` (no global or shared mutable renderer state).
/// Video layers are rendered by the unchanged `SourceColorNormalizer` (its colour mathematics are not modified). The overlay is a deterministic
/// premultiplied sRGB rectangle (not SubtitleRenderer/SpectrumRenderer). Two EXPERIMENTAL overlay semantics are selectable (D2 and D3 stay OPEN):
///   linearLight   — the existing S1 overlay path: the sRGB raster is colour-matched by Core Image (sRGB profile) into the extended-linear sRGB
///                   working space and composited source-over there, then rendered into the BT.709-tagged destination (S1 destination profile).
///   encodedDomain — explicit, CPU: the overlay colour is un-premultiplied, decoded with the sRGB EOTF (IEC 61966-2-1), re-encoded with the
///                   destination curve gamma 1.9609375 (the HDTV ICC curv used by S1, task 140; THIS STEP DEPENDS ON D2), converted with the
///                   BT.709 matrix to video-range codes, and mixed with the rendered output codes: out = (1 - a) * code + a * overlayCode.
///                   sRGB values are never used as BT.709 R'G'B' without this conversion.
enum FrameOverlayMode: String, Sendable { case linearLight, encodedDomain }

struct FrameOverlaySpec: Sendable, Equatable {
    /// Output pixels, top-left origin. x, y, width and height must be even (4:2:0 chroma alignment).
    let x: Int, y: Int, width: Int, height: Int
    /// Premultiplied sRGB 8-bit values.
    let red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8
}

struct RenderSnapshot: Sendable {
    let id: String
    let mode: FrameOverlayMode
    let overlay: FrameOverlaySpec
    /// Full-frame premultiplied sRGB raster of the overlay (row 0 = top), built once when the snapshot is made.
    let raster: PremultipliedSRGBOverlay

    init(id: String, mode: FrameOverlayMode, overlay o: FrameOverlaySpec) throws {
        let w = SourceColorNormalizer.outputWidth, h = SourceColorNormalizer.outputHeight
        guard o.x >= 0, o.y >= 0, o.width > 0, o.height > 0, o.x + o.width <= w, o.y + o.height <= h,
              o.x % 2 == 0, o.y % 2 == 0, o.width % 2 == 0, o.height % 2 == 0,
              o.red <= o.alpha, o.green <= o.alpha, o.blue <= o.alpha else {
            throw SourceColorNormalizerError.invalidLayer("overlay spec \(o)")
        }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for row in o.y..<(o.y + o.height) {
            for col in o.x..<(o.x + o.width) {
                let i = (row * w + col) * 4
                bytes[i] = o.red; bytes[i + 1] = o.green; bytes[i + 2] = o.blue; bytes[i + 3] = o.alpha
            }
        }
        self.id = id; self.mode = mode; self.overlay = o
        raster = PremultipliedSRGBOverlay(data: Data(bytes), width: w, height: h, bytesPerRow: w * 4)
    }
}

enum FrameCore {
    /// Renders bottom-first video layers into `out` and then applies the snapshot's overlay with the snapshot's mode.
    /// Without a snapshot this is exactly the previous S1 call (`render(layers:into:)`).
    static func render(_ normalizer: SourceColorNormalizer, layers: [NormalizerLayer], snapshot: RenderSnapshot?, into out: CVPixelBuffer) throws -> NormalizationDiagnostics {
        guard let s = snapshot else { return try normalizer.render(layers: layers, into: out).1 }
        switch s.mode {
        case .linearLight:
            return try normalizer.render(layers: layers, overlay: s.raster, into: out).1
        case .encodedDomain:
            let d = try normalizer.render(layers: layers, into: out).1
            try applyEncoded(s.overlay, to: out)
            return d
        }
    }

    static func srgbEOTF(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    /// Overlay colour as BT.709 video-range codes in the destination encoding (D2-dependent gamma 1.9609375) and its alpha.
    static func encodedOverlayCodes(_ o: FrameOverlaySpec) -> (y: Double, cb: Double, cr: Double, alpha: Double) {
        let a = Double(o.alpha) / 255
        guard a > 0 else { return (16, 128, 128, 0) }
        let rgb = [o.red, o.green, o.blue].map { min(1, Double($0) / 255 / a) }          // un-premultiply (sRGB-encoded)
        let e = rgb.map { pow(srgbEOTF($0), 1 / 1.9609375) }                              // sRGB -> linear -> destination encoding
        let kr = 0.2126, kb = 0.0722, yy = kr * e[0] + (1 - kr - kb) * e[1] + kb * e[2]
        return (16 + 219 * yy, 128 + 224 * (e[2] - yy) / (2 * (1 - kb)), 128 + 224 * (e[0] - yy) / (2 * (1 - kr)), a)
    }
    static func applyEncoded(_ o: FrameOverlaySpec, to pb: CVPixelBuffer) throws {
        guard CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else {
            throw SourceColorNormalizerError.unsupportedPixelFormat(CVPixelBufferGetPixelFormatType(pb))
        }
        let c = encodedOverlayCodes(o)
        guard CVPixelBufferLockBaseAddress(pb, []) == kCVReturnSuccess,
              let yb = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self),
              let cbase = CVPixelBufferGetBaseAddressOfPlane(pb, 1)?.assumingMemoryBound(to: UInt8.self) else {
            throw SourceColorNormalizerError.bufferAllocationFailed
        }
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        let ypr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
        func mix(_ v: UInt8, _ target: Double) -> UInt8 { UInt8(max(0, min(255, ((1 - c.alpha) * Double(v) + c.alpha * target).rounded()))) }
        for row in o.y..<(o.y + o.height) { for col in o.x..<(o.x + o.width) { yb[row * ypr + col] = mix(yb[row * ypr + col], c.y) } }
        for row in (o.y / 2)..<((o.y + o.height) / 2) {
            for col in (o.x / 2)..<((o.x + o.width) / 2) {
                cbase[row * cpr + 2 * col] = mix(cbase[row * cpr + 2 * col], c.cb); cbase[row * cpr + 2 * col + 1] = mix(cbase[row * cpr + 2 * col + 1], c.cr)
            }
        }
    }
}
#endif
