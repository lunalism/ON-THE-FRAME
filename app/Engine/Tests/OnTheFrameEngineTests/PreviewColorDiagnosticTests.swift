import AVFoundation
import CoreGraphics
import Foundation
@testable import OnTheFrameEngine
import XCTest

/// Task 251 diagnostic after owner M1 (SD601 Preview looked darker than QuickTime source playback when paused / after seeking; exports looked
/// closer). RECORD only, no thresholds. Uses the task-117 independent fixtures (`OTF_IND_FIXTURES`: SD601.mp4, SD709.mp4).
/// Renders frame 15 through four routes into ONE common 8-bit RGB context (sRGB, 1920×1080, source fitted like the planner) and compares
/// 16×16 block means on uniform blocks (patch interiors; blocks whose own range exceeds 4 codes are skipped):
///   S  — the system's own interpretation of the raw source (AVAssetImageGenerator, no composition; the Preview still-stage route)
///   E  — the system's interpretation of the session export of the same plan (how a player shows the exported file)
///   C  — the plan's rendering composition (ProductFrameCompositor) through AVAssetImageGenerator
///   B  — the structural built-in composition (pre-task-251 rendering) through AVAssetImageGenerator
/// and records the CGImage colour spaces. It does not measure the display (AVPlayerLayer vs QuickTime presentation).
final class PreviewColorDiagnosticTests: XCTestCase {
    struct RGB { var w: Int, h: Int, px: [UInt8] }

    static func common(_ img: CGImage, fit: CGRect) -> RGB {
        let w = 1920, h = 1080
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.interpolationQuality = .none
        ctx.draw(img, in: CGRect(x: fit.minX, y: CGFloat(h) - fit.maxY, width: fit.width, height: fit.height))
        let p = ctx.data!.assumingMemoryBound(to: UInt8.self)
        return RGB(w: w, h: h, px: Array(UnsafeBufferPointer(start: p, count: w * h * 4)))   // row 0 = top
    }

    static func image(_ asset: AVAsset, _ vc: AVVideoComposition?, at t: CMTime) async throws -> CGImage {
        let g = AVAssetImageGenerator(asset: asset)
        g.appliesPreferredTrackTransform = false
        g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
        g.videoComposition = vc
        return try await g.image(at: t).image
    }

    /// Uniform 16×16 blocks of `a` (range ≤ 4 per channel) inside the fitted rectangle → (blocks, mean signed d per channel, max |d|, mean |d|)
    static func compare(_ a: RGB, _ b: RGB, inside r: CGRect) -> String {
        var n = 0, sum = [0.0, 0.0, 0.0], mx = 0.0, absSum = 0.0
        var y = Int(r.minY) + 8
        while y + 16 <= Int(r.maxY) - 8 {
            var x = Int(r.minX) + 8
            while x + 16 <= Int(r.maxX) - 8 {
                var ma = [0.0, 0.0, 0.0], mb = [0.0, 0.0, 0.0], lo = [255, 255, 255], hi = [0, 0, 0]
                for yy in y..<(y + 16) { for xx in x..<(x + 16) { let i = (yy * a.w + xx) * 4
                    for c in 0..<3 { let v = Int(a.px[i + c]); ma[c] += Double(v); mb[c] += Double(b.px[i + c]); lo[c] = min(lo[c], v); hi[c] = max(hi[c], v) } } }
                if (0..<3).allSatisfy({ hi[$0] - lo[$0] <= 4 }) {
                    n += 1
                    for c in 0..<3 { let d = (mb[c] - ma[c]) / 256; sum[c] += d; mx = max(mx, abs(d)); absSum += abs(d) / 3 }
                }
                x += 16
            }
            y += 16
        }
        guard n > 0 else { return "no uniform blocks" }
        return String(format: "blocks %d mean d (%.2f, %.2f, %.2f) mean|d| %.2f max|d| %.2f", n, sum[0] / Double(n), sum[1] / Double(n), sum[2] / Double(n), absSum / Double(n), mx)
    }

    func testTask251PreviewRoutesInOneColourSpace() async throws {
        guard let dir = ProcessInfo.processInfo.environment["OTF_IND_FIXTURES"] else { throw XCTSkip("OTF_IND_FIXTURES not set") }
        let root = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OTF_ENGINE_TEST_ROOT"] ?? NSTemporaryDirectory()).appendingPathComponent("t251-preview-colour-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for name in ["SD601.mp4", "SD709.mp4"] {
            let a = try await MediaProbe.inspect(URL(fileURLWithPath: dir).appendingPathComponent(name))
            let t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
            let plan = try await CompositionPlanner.plan(t, media: [a.id: a])
            let dest = root.appendingPathComponent("\(name)-session.mp4")
            let r = await ExportService.export(plan, to: .fromSavePanel(dest), sources: [a]) { _ in }
            XCTAssertEqual(r, .completed(dest))
            let fit = CGRect(origin: .zero, size: a.naturalSize).applying(CompositionPlanner.layerTransform(a, .identity, render: CGSize(width: 1920, height: 1080)))
            let full = CGRect(x: 0, y: 0, width: 1920, height: 1080)
            let frame = CMTime(value: 15, timescale: 30)
            let srcAsset = AVURLAsset(url: a.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            let srcStart = try await srcAsset.loadTracks(withMediaType: .video).first!.load(.timeRange).start
            let sImg = try await Self.image(srcAsset, nil, at: srcStart + frame)
            let eImg = try await Self.image(AVURLAsset(url: dest), nil, at: frame)
            let cImg = try await Self.image(plan.composition, plan.renderingVideoComposition, at: frame)
            let bImg = try await Self.image(plan.composition, plan.videoComposition, at: frame)
            print("T251-PCOL \(name) route \(plan.colorRoute) spaces S \(sImg.colorSpace.map { "\($0)" } ?? "nil") | E \(eImg.colorSpace.map { "\($0)" } ?? "nil") | C \(cImg.colorSpace.map { "\($0)" } ?? "nil") | B \(bImg.colorSpace.map { "\($0)" } ?? "nil")")
            let S = Self.common(sImg, fit: fit), E = Self.common(eImg, fit: full), C = Self.common(cImg, fit: full), B = Self.common(bImg, fit: full)
            print("T251-PCOL \(name) E-S (export vs system source) \(Self.compare(S, E, inside: fit))")
            print("T251-PCOL \(name) C-S (product composition vs system source) \(Self.compare(S, C, inside: fit))")
            print("T251-PCOL \(name) B-S (built-in composition vs system source) \(Self.compare(S, B, inside: fit))")
            print("T251-PCOL \(name) C-E (product composition vs export) \(Self.compare(E, C, inside: fit))")
        }
    }
}
