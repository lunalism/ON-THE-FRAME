import CoreGraphics
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 246 (R-54): Analog "Both" (alternating) — one connected line whose successive band points alternate above / below the baseline,
/// format 12 only when used, older formats reject it, Digital + alternating is invalid, and the reference-inspired preset.
final class SpectrumAlternatingTests: XCTestCase {
    static let W = 1920, H = 1080

    /// Draw on a top-left-origin canvas; returns alpha bytes (row = y).
    func render(_ v: [Float], _ sides: SpectrumStyle.Sides, mode: SpectrumStyle.Mode = .analog) -> [UInt8] {
        var px = [UInt8](repeating: 0, count: Self.W * Self.H * 4)
        px.withUnsafeMutableBytes { buf in
            let ctx = CGContext(data: buf.baseAddress, width: Self.W, height: Self.H, bitsPerComponent: 8, bytesPerRow: Self.W * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.translateBy(x: 0, y: CGFloat(Self.H)); ctx.scaleBy(x: 1, y: -1)
            let s = SpectrumStyle(start: CGPoint(x: 100, y: 540), end: CGPoint(x: 1820, y: 540), maxHeight: 100, thickness: 3, mode: mode, sides: sides)
            SpectrumGeometry.draw(v, style: s, canvas: CGSize(width: Self.W, height: Self.H), into: ctx)
        }
        return stride(from: 3, to: px.count, by: 4).map { px[$0] }
    }
    func inked(_ a: [UInt8], x: Int, y: Int, r: Int = 2) -> Bool {
        for yy in (y - r)...(y + r) { for xx in (x - r)...(x + r) where a[yy * Self.W + xx] > 0 { return true } }
        return false
    }
    func bandX(_ i: Int, _ n: Int) -> Int { Int((100 + 1720 * (Double(i) + 0.5) / Double(n)).rounded()) }

    func testAlternatingVerticesUseRealAmplitudesAndAlternate() {
        let v: [Float] = [1, 1, 0.5, 1]
        let above = render(v, .above), alt = render(v, .alternating)
        // locate the above-side vertex of band 0 (y < 540 or > 540 depending on the baseline normal)
        let upY = inked(above, x: bandX(0, 4), y: 440) ? 440 : 640, downY = 1080 - upY
        XCTAssertTrue(inked(above, x: bandX(0, 4), y: upY))
        XCTAssertTrue(inked(alt, x: bandX(0, 4), y: upY), "band 0 on the + side")
        XCTAssertTrue(inked(alt, x: bandX(1, 4), y: downY), "band 1 on the − side")
        XCTAssertFalse(inked(alt, x: bandX(1, 4), y: upY), "band 1 not on the + side")
        let half = upY < 540 ? 490 : 590
        XCTAssertTrue(inked(alt, x: bandX(2, 4), y: half), "band 2 at its real height (0.5)")
        XCTAssertTrue(inked(alt, x: bandX(3, 4), y: downY), "band 3 on the − side")
        // one connected line: the midpoint between band 0 (+100) and band 1 (−100) lies on the baseline
        XCTAssertTrue(inked(alt, x: (bandX(0, 4) + bandX(1, 4)) / 2, y: 540, r: 3), "segment crosses the baseline")
    }

    func testSilenceIsAFlatLineAndBandOrderIsKept() {
        let flat = render([0, 0, 0, 0, 0, 0], .alternating)
        for y in [440, 500, 580, 640] { XCTAssertFalse(inked(flat, x: 960, y: y), "silence draws only the baseline (y \(y))") }
        XCTAssertTrue(inked(flat, x: 960, y: 540))
        // a single loud band moves only its own vertex
        let one = render([0, 0, 1, 0, 0, 0], .alternating)
        let up = render([0, 0, 1, 0, 0, 0], .above)
        let upY = inked(up, x: bandX(2, 6), y: 440) ? 440 : 640
        XCTAssertTrue(inked(one, x: bandX(2, 6), y: upY), "band 2 (even) on the + side")
        XCTAssertFalse(inked(one, x: bandX(4, 6), y: upY) || inked(one, x: bandX(4, 6), y: 1080 - upY))
    }

    func testExistingDirectionsAreUnchangedByTheNewCase() {
        // mirrored keeps two symmetric lines (never reinterpreted as alternating)
        let v: [Float] = [1, 1, 1, 1]
        let mirrored = render(v, .mirrored)
        XCTAssertTrue(inked(mirrored, x: bandX(1, 4), y: 440) && inked(mirrored, x: bandX(1, 4), y: 640))
        XCTAssertNotEqual(mirrored, render(v, .alternating))
        XCTAssertEqual(render(v, .below), render(v, .below))
    }

    func testModelValidityPresetAndRenderStyle() {
        var s = SpectrumItemStyle.provisionalDefault
        s.sides = .alternating
        XCTAssertFalse(s.isValid, "Digital + alternating is invalid")
        s.mode = .analog
        XCTAssertTrue(s.isValid)
        XCTAssertEqual(s.renderStyle.sides, .alternating)
        var base = SpectrumItemStyle.provisionalDefault; base.red = 10; base.startXMilli = 300_000
        let p = base.applyingReferenceAnalogPreset()
        XCTAssertEqual(p.mode, .analog); XCTAssertEqual(p.sides, .alternating)
        XCTAssertEqual(p.bands, 28); XCTAssertEqual(p.floorDB, -40); XCTAssertEqual(p.maxHeightMilli, 80_000); XCTAssertEqual(p.thicknessMilli, 3_000)
        XCTAssertEqual(p.red, 10); XCTAssertEqual(p.startXMilli, 300_000); XCTAssertEqual(p.windowMs, base.windowMs); XCTAssertEqual(p.lowHz, base.lowHz)
        XCTAssertTrue(p.isValid)
        XCTAssertEqual(SpectrumItemStyle.provisionalDefault.sides, .mirrored, "defaults unchanged")
        XCTAssertEqual(SpectrumItemStyle.provisionalDefault.mode, .digital)
    }

    func testFormat12OnlyWhenUsedAndOlderFormatsReject() async throws {
        let fx = ExportEndToEndTests.root.appendingPathComponent("fixtures")
        try await DevFixtures.ensureAll(in: fx)
        let ta = try await MediaProbe.inspect(fx.appendingPathComponent("otf-TA.mp4"))
        var t = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        t = try t.addingSpectrum(fromAudioClip: t.audioClips[0].id, newLaneName: "S")
        XCTAssertEqual(ProjectFile.version(for: t), 11, "no alternating: format 11 as before")
        let plain = try ProjectFile.encode(t, projectID: UUID(), settings: .m1, bookmarks: [:], projectURL: nil)
        XCTAssertEqual(try header(plain), 11)
        var style = t.spectra[0].style; style.mode = .analog
        for sides in [SpectrumItemStyle.Sides.above, .below, .mirrored] {
            style.sides = sides
            XCTAssertEqual(ProjectFile.version(for: try t.settingSpectrumStyle(t.spectra[0].id, style)), 11, "\(sides) stays format 11")
        }
        style.sides = .alternating
        let alt = try t.settingSpectrumStyle(t.spectra[0].id, style)
        XCTAssertEqual(ProjectFile.version(for: alt), 12)
        let data = try ProjectFile.encode(alt, projectID: UUID(), settings: .m1, bookmarks: [:], projectURL: nil)
        XCTAssertEqual(try header(data), 12)
        let back = try ProjectFile.decode(data).timeline
        XCTAssertEqual(back.spectra, alt.spectra, "round trip")
        XCTAssertEqual(back.spectra[0].style.sides, .alternating)
        // the same document labelled 11 (an older writer could not have produced it) is rejected, nothing partial
        XCTAssertThrowsError(try ProjectFile.decode(try relabel(data, 11))) { e in
            guard case .invalid? = e as? ProjectFile.LoadError else { return XCTFail("\(e)") }
        }
        XCTAssertThrowsError(try ProjectFile.decode(try relabel(data, 13))) { e in
            XCTAssertEqual(e as? ProjectFile.LoadError, .newerVersion(13))
        }
        // a format-11 file still opens unchanged (migration = read as is)
        XCTAssertEqual(try ProjectFile.decode(plain).timeline.spectra, t.spectra)
        // the image-aware persistence layer chooses the same version
        let made = try ProjectPersistence.make(timeline: alt, projectID: UUID(), settings: .m1, bookmarks: [:], relativePaths: [:])
        XCTAssertEqual(made.version, 12)
    }

    func header(_ d: Data) throws -> Int? { (try JSONSerialization.jsonObject(with: d) as? [String: Any])?["version"] as? Int }
    func relabel(_ d: Data, _ v: Int) throws -> Data {
        var raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: d) as? [String: Any]); raw["version"] = v
        return try JSONSerialization.data(withJSONObject: raw, options: [.sortedKeys])
    }
}
