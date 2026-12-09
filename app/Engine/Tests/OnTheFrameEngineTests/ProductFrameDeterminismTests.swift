import AVFoundation
import CryptoKit
import Foundation
@testable import OnTheFrameEngine
import XCTest

/// Task 251 diagnostic (E2: `testExportIsIdenticalForSplit` control failed — the same plan exported twice differed once Export used
/// `ProductFrameCompositor`). Separates the stages: the compositor output read twice through the export reader configuration, the
/// built-in structural composition read twice (control), and two exports of the same plan (frames that differ, largest byte difference).
/// Only the compositor-output determinism is asserted; the rest is printed as RECORD.
extension RenderEquivalenceTests {
    func readerHashes(_ plan: PlannedComposition, _ vc: AVVideoComposition) async throws -> [String] {
        let r = try AVAssetReader(asset: plan.composition)
        var vs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        vs[AVVideoColorPropertiesKey] = SubtitleExporter.color709
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video), videoSettings: vs)
        o.videoComposition = vc; o.alwaysCopiesSampleData = false
        r.add(o); XCTAssertTrue(r.startReading())
        var out: [String] = []
        while let sb = o.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            let t = CMSampleBufferGetPresentationTimeStamp(sb)
            out.append("\(t.value)/\(t.timescale):\(SHA256.hash(data: bytes(pb)).map { String(format: "%02x", $0) }.joined())")
        }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        return out
    }

    func decodedBytes(_ url: URL) async throws -> [Data] {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let r = try AVAssetReader(asset: asset)
        let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        r.add(o); XCTAssertTrue(r.startReading())
        var out: [Data] = []
        while let sb = o.copyNextSampleBuffer() { if let pb = CMSampleBufferGetImageBuffer(sb) { out.append(bytes(pb)) } }
        return out
    }

    func testTask251ProductCompositorDeterminism() async throws {
        let a = try await asset("otf-TA.mp4")
        let t = try videoOnly(try base(a))
        let plan = try await CompositionPlanner.plan(t, media: [a.id: a])
        print("T251-DET route \(plan.colorRoute)")
        let p1 = try await readerHashes(plan, plan.renderingVideoComposition), p2 = try await readerHashes(plan, plan.renderingVideoComposition)
        let b1 = try await readerHashes(plan, plan.videoComposition), b2 = try await readerHashes(plan, plan.videoComposition)
        let pd = zip(p1, p2).filter { $0 != $1 }.count, bd = zip(b1, b2).filter { $0 != $1 }.count
        print("T251-DET reader product frames \(p1.count)/\(p2.count) differing \(pd) | builtin frames \(b1.count)/\(b2.count) differing \(bd)")
        XCTAssertEqual(p1, p2, "product compositor output differs between two reads of the same plan")
        var files: [URL] = []
        for k in 0..<2 {
            let dest = out.appendingPathComponent("det-\(k).mp4")
            let r = await ExportService.export(plan, to: .fromSavePanel(dest), sources: [a]) { _ in }
            XCTAssertEqual(r, .completed(dest)); files.append(dest)
        }
        let e1 = try await decodedBytes(files[0]), e2 = try await decodedBytes(files[1])
        var differing: [Int] = [], worst = 0
        for (i, (x, y)) in zip(e1, e2).enumerated() where x != y {
            differing.append(i)
            if differing.count <= 3 { worst = max(worst, zip(x, y).map { abs(Int($0) - Int($1)) }.max() ?? 0) }
        }
        print("T251-DET export frames \(e1.count)/\(e2.count) differing \(differing.count) first \(differing.prefix(10)) max|d| (first 3 differing) \(worst)")
    }
}
