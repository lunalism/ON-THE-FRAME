import AVFoundation
import CoreGraphics
import CoreVideo
import Darwin
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 256 (owner approval 2026-12-09, D-077): DEBUG Spectrum Export candidate verification on the existing path
/// (`ExportService.exportSpectrumTimeline` → `CompositionPlanner.plan` → `exportPrepared` → `SubtitleExporter.encode` with the
/// plan's `renderingVideoComposition` = ProductFrameCompositor, and `SpectrumTimelineFrames` as the writer overlay). Public Export stays blocked.
/// Independent facts asserted: selected compositor route and that it actually rendered, Rec.709 container tags, frame count/duration,
/// audio-source lineage by tone frequency (440 Hz vs 3000 Hz sources), onset timing from plain edit arithmetic, split equivalence,
/// provider-raster geometry with the existing E4a oracle (±8 px), subtitle-over-spectrum, cancellation then successful Export.
/// Timings, memory, attachments and base-region differences are RECORD in `$OTF_ENGINE_TEST_ROOT/t256/results.jsonl`.
final class Task256Tests: SpectrumMP4TestCase {
    typealias X = Task252ExtensionTests
    typealias V = Task252ValidationTests
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t256") }
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    override var dir: URL { Self.evidence }

    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        try FileManager.default.createDirectory(at: Self.evidence, withIntermediateDirectories: true)
        ProductFrameCompositor.testHooks = .init()
    }
    override func tearDown() async throws { ProductFrameCompositor.testHooks = .init() }

    static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T256 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T256 \(kind) \(String(data: d, encoding: .utf8)!.prefix(1500))")
    }
    func asset(_ n: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(n)) }
    /// 48 kHz stereo WAV: silence before `onset` seconds, then a sine of `hz` (amplitude 0.5)
    func wav(_ name: String, seconds: Int, hz: Double, onset: Double = 0) async throws -> MediaAsset {
        let dir = Self.evidence.appendingPathComponent("sources"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: u.path) {
            let start = Int(onset * 48_000), tone = SpectrumTimelineFixture.tone(hz)
            try SpectrumTimelineFixture.writeWAV(u, seconds: seconds, channels: 2) { i, c in i < start ? 0 : tone(i, c) }
        }
        return try await MediaProbe.inspect(u)
    }
    final class Box: @unchecked Sendable { let l = NSLock(); var ns: [UInt64] = []
        func add(_ v: UInt64) { l.lock(); ns.append(v); l.unlock() }
        func take() -> [Double] { l.lock(); defer { ns = []; l.unlock() }; return ns.map { Double($0) / 1e6 } } }

    /// Decoded per-column count of spectrum-yellow pixels (Y > 150, Cb < 100) inside the E4a zone rows, for the given frames
    static func columns(_ url: URL, frames: Set<Int>) async throws -> [Int: [Int]] {
        let d = try await X.Decoder420(url)
        var out: [Int: [Int]] = [:], k = 0
        while let fr = d.next() {
            let f = fr.0
            if frames.contains(k) {
                var col = [Int](repeating: 0, count: f.w)
                for r in Fx.zoneY where r < f.h { for x in Fx.zoneX where x < f.w {
                    if f.y[r * f.w + x] > 150 && f.uv[(r / 2) * f.w + 2 * (x / 2)] < 100 { col[x] += 1 } } }
                out[k] = col
            }
            k += 1
        }
        return out
    }
    /// Decoded spectrum-yellow pixel count inside rect (output coordinates) for the given frames
    static func yellowIn(_ url: URL, frames: Set<Int>, rect: CGRect) async throws -> [Int: Int] {
        let d = try await X.Decoder420(url)
        var out: [Int: Int] = [:], k = 0
        while let fr = d.next() {
            let f = fr.0
            if frames.contains(k) {
                var n = 0
                for row in max(0, Int(rect.minY))..<min(f.h, Int(rect.maxY)) { for x in max(0, Int(rect.minX))..<min(f.w, Int(rect.maxX)) {
                    if f.y[row * f.w + x] > 150 && f.uv[(row / 2) * f.w + 2 * (x / 2)] < 100 { n += 1 } } }
                out[k] = n
            }
            k += 1
        }
        return out
    }
    static func argmaxCount(_ a: [Int]) -> Int { a.indices.max { a[$0] < a[$1] } ?? -1 }
    static func argmaxBand(_ a: [Float]) -> Int { a.indices.max { a[$0] < a[$1] } ?? -1 }
    /// Expected tallest-bar column from the provider raster (alpha > 200), output coordinates
    static func expectedColumn(_ t: Timeline, _ assets: [MediaAsset], frame k: Int) async throws -> Int {
        let maps = try await Fx.alphaMaps(t, assets, frame: k)
        guard let m = maps.first else { return -1 }
        var col = [Int](repeating: 0, count: 1920)
        for y in Fx.zoneY { for x in Fx.zoneX where m.alpha[y * 1920 + x] > 200 { col[x] += 1 } }
        return argmaxCount(col)
    }
    static func bands(_ t: Timeline, _ assets: [MediaAsset], frames: [Int]) async throws -> [Int: [[Float]]] {
        let p = try SpectrumTimelineFrames(timeline: t, assets: assets, limits: Fx.limits)
        var out: [Int: [[Float]]] = [:]
        do { for k in frames.sorted() { out[k] = try await p.layers(k).map(\.bands) } } catch { await p.close(); throw error }
        await p.close()
        return out
    }
    /// Spectrum Export without decoding (timing runs): outcome, output, ExportService wall seconds, stage profile
    static func spectrumExport(_ t: Timeline, _ assets: [MediaAsset], _ output: URL) async throws -> (ExportOutcome, URL, Double, [String]) {
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let box = ProfileBox(), e0 = DispatchTime.now().uptimeNanoseconds
        let o = await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(output), limits: Fx.limits, profile: { box.set($0) })
        return (o, output, Double(DispatchTime.now().uptimeNanoseconds - e0) / 1e9, box.get()?.lines() ?? [])
    }
    final class ProfileBox: @unchecked Sendable { let l = NSLock(); var p: SpectrumExportProfile?
        func set(_ v: SpectrumExportProfile) { l.lock(); p = v; l.unlock() }
        func get() -> SpectrumExportProfile? { l.lock(); defer { l.unlock() }; return p } }
    /// Decoded video sample count (no pixel work)
    static func frameCount(_ url: URL) async throws -> Int {
        let a = AVURLAsset(url: url)
        guard let tr = try await a.loadTracks(withMediaType: .video).first else { return 0 }
        let r = try AVAssetReader(asset: a), o = AVAssetReaderTrackOutput(track: tr, outputSettings: nil); r.add(o)
        guard r.startReading() else { return 0 }
        var n = 0
        while let sb = o.copyNextSampleBuffer() { if CMSampleBufferGetNumSamples(sb) > 0 { n += CMSampleBufferGetNumSamples(sb) } }
        return n
    }
    func tags(_ url: URL) async throws -> [String: String] { try await X.Decoder420(url).colorTags }
    static let rec709 = ["primaries": "ITU_R_709_2", "transfer": "ITU_R_709_2", "matrix": "ITU_R_709_2"]

    // MARK: S1. Selected path: product compositor route, it renders every frame, writer with and without subtitles, Rec.709 tags

    func testT256S1_SpectrumExportPathAndColorContract() async throws {
        let ta = try await asset("otf-TA.mp4"), tone = try await wav("t256-tone440-4s.wav", seconds: 4, hz: 440)
        let a2 = UUID(), clip = UUID(), sp = UUID(), sub = UUID()
        var t = try Timeline().registering(ta).registering(tone).inserting(media: ta.id).addingLane(.audio, name: "A2", id: a2)
        t = try t.placing(media: tone.id, at: 0, videoLane: nil, audioLane: a2, clipID: clip).addingLane(.spectrum, name: "SP1", id: sp)
        let key = try XCTUnwrap(t.clip(clip)?.lineageKey)
        t = try t.addingSpectrum(lane: sp, at: 10, length: 90, sourceKey: key, style: Fx.style(.digital))
        let ts = try t.addingLane(.subtitle, name: "S1", id: sub).addingSubtitle(lane: sub, at: 40, length: 30, text: "T256 SPECTRUM", style: Fx.subtitleStyle)
        let assets = [ta, tone]
        let plan = try await CompositionPlanner.plan(t, media: [ta.id: ta, tone.id: tone], settings: .m1)
        XCTAssertEqual(plan.colorRoute, "productNormalizer"); XCTAssertNotNil(plan.renderingComposition, "product compositor installed on the plan")
        // Attachments of compositor output read through the same rendering composition (RECORD: an AVAssetReader output may re-wrap buffers)
        var att: [[String: String]] = []
        do {
            let vt = try await plan.composition.loadTracks(withMediaType: .video)
            let r = try AVAssetReader(asset: plan.composition)
            let o = AVAssetReaderVideoCompositionOutput(videoTracks: vt, videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            o.videoComposition = plan.renderingVideoComposition; r.add(o)
            if r.startReading() { for _ in 0..<3 { guard let sb = o.copyNextSampleBuffer(), let pb = CMSampleBufferGetImageBuffer(sb) else { break }
                let a = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
                var row: [String: String] = [:]
                for (k, v) in a { row[k] = CFGetTypeID(v as CFTypeRef) == CGColorSpace.typeID ? "CGColorSpace(\((v as! CGColorSpace).name.map { $0 as String } ?? "unnamed"))" : "\(v)" }
                att.append(row) } }
            r.cancelReading()
        }
        let box = Box(); var h = ProductFrameCompositor.TestHooks(); h.renderNanos = { box.add($0) }; ProductFrameCompositor.testHooks = h
        var rows: [[String: Any]] = [], outsideZone: [String: [Int]] = [:]
        for (name, tl) in [("no-subtitle", t), ("subtitle", ts)] {
            _ = box.take()
            let r = try await Fx.export(tl, assets, to: Self.evidence.appendingPathComponent("s1-\(name)/out.mp4"))
            let renders = box.take()
            XCTAssertEqual(r.outcome, .completed(r.output), name)
            XCTAssertEqual(r.decoded.stats.count, tl.durationFrames, "\(name): every timeline frame decoded")
            XCTAssertEqual(r.decoded.stats.keys.max(), tl.durationFrames - 1, "\(name): final frame present")
            XCTAssertGreaterThanOrEqual(renders.count, tl.durationFrames, "\(name): product compositor rendered every frame (\(renders.count))")
            let tg = try await tags(r.output)
            XCTAssertEqual(tg.filter { $0.key != "fullRange" }, Self.rec709, "\(name): Rec.709 1/1/1")
            XCTAssertNotEqual(tg["fullRange"], "true", "\(name): video range")
            // Outside the interval no spectrum is drawn where the provider draws it (bounds of frame 20 ± 8 px, the E4a geometry tolerance).
            // Whole-zone yellow counts are RECORD: the otf-TA base picture can contain yellow-classified pixels of its own (C1 attempt 1).
            let shapes20 = try await Fx.shapes(tl, assets, frame: 20)
            let shape20 = try XCTUnwrap(shapes20.first).bounds.insetBy(dx: -8, dy: -8)
            let cols = try await Self.yellowIn(r.output, frames: [0, 9, 100, 119], rect: shape20)
            for k in [0, 9, 100, 119] { XCTAssertEqual(cols[k] ?? -1, 0, "\(name) frame \(k): no spectrum pixels in the spectrum area outside the interval") }
            outsideZone[name] = [0, 9, 100, 119].map { r.decoded.stats[$0]?.yellow ?? -1 }
            for k in [20, 60, 95] { XCTAssertGreaterThan(r.decoded.stats[k]?.yellow ?? 0, 1_000, "\(name) frame \(k): spectrum encoded") }
            let dur = try await AVURLAsset(url: r.output).load(.duration).seconds
            rows.append(["case": name, "renders": renders.count, "renderMs": V.stats(renders), "durationSeconds": dur, "exportSeconds": r.exportSeconds,
                         "profile": r.profile?.lines() ?? [], "tags": tg])
        }
        Self.record("S1.path", ["route": plan.colorRoute, "wholeZoneYellowOutsideInterval[0,9,100,119](RECORD)": outsideZone, "compositorOutputAttachments(reader)": att, "exports": rows])
    }

    // MARK: S2. Audio lineage: two sources with distinguishable tones; the spectrum follows the clip it names

    func testT256S2_AudioLineageTwoSources() async throws {
        let m = try await media()
        let a = try await wav("t256-a440.wav", seconds: 2, hz: 440), b = try await wav("t256-b1500.wav", seconds: 2, hz: 1_500)
        let base = try Fx.base(m, source: a)
        let a3 = UUID(), clipB = UUID()
        var t = try base.timeline.registering(b).addingLane(.audio, name: "A3", id: a3)
        t = try t.placing(media: b.id, at: 0, videoLane: nil, audioLane: a3, clipID: clipB)
        let keyB = try XCTUnwrap(t.clip(clipB)?.lineageKey)
        let assets = [m.video, a, b]
        let tA = try t.addingSpectrum(lane: base.low, at: 0, length: 60, sourceKey: base.key, style: Fx.style(.digital))
        let tB = try t.addingSpectrum(lane: base.low, at: 0, length: 60, sourceKey: keyB, style: Fx.style(.digital))
        let frames = [20, 30, 40]
        let bandsA = try await Self.bands(tA, assets, frames: frames), bandsB = try await Self.bands(tB, assets, frames: frames)
        var row: [String: Any] = [:]
        for k in frames {
            let ba = try XCTUnwrap(bandsA[k]?.first), bb = try XCTUnwrap(bandsB[k]?.first)
            let refA = try await SpectrumTimelineFixture.reference(tA, tA.spectra[0], frame: k, asset: a).bands
            let refB = try await SpectrumTimelineFixture.reference(tB, tB.spectra[0], frame: k, asset: b).bands
            XCTAssertEqual(ba, refA, "frame \(k): spectrum A = direct analysis of source A at the mapped time")
            XCTAssertEqual(bb, refB, "frame \(k): spectrum B = direct analysis of source B at the mapped time")
            XCTAssertLessThan(Self.argmaxBand(ba), Self.argmaxBand(bb), "frame \(k): 440 Hz peaks in a lower band than 1500 Hz (analysis range 20-2000 Hz)")
            row["bandArgmax\(k)"] = [Self.argmaxBand(ba), Self.argmaxBand(bb)]
        }
        let rA = try await Fx.export(tA, assets, to: Self.evidence.appendingPathComponent("s2-a/out.mp4"))
        let rB = try await Fx.export(tB, assets, to: Self.evidence.appendingPathComponent("s2-b/out.mp4"))
        try assertCompleted(rA); try assertCompleted(rB)
        let cA = try await Self.columns(rA.output, frames: Set(frames)), cB = try await Self.columns(rB.output, frames: Set(frames))
        for k in frames {
            let ea = try await Self.expectedColumn(tA, assets, frame: k), eb = try await Self.expectedColumn(tB, assets, frame: k)
            let da = Self.argmaxCount(try XCTUnwrap(cA[k])), db = Self.argmaxCount(try XCTUnwrap(cB[k]))
            XCTAssertEqual(Double(da), Double(ea), accuracy: 8, "frame \(k): decoded tallest column (A) = provider raster")
            XCTAssertEqual(Double(db), Double(eb), accuracy: 8, "frame \(k): decoded tallest column (B) = provider raster")
            XCTAssertNotEqual(ea, eb, "frame \(k): the two sources put the tallest bar in different columns")
            row["column\(k)"] = ["expectedA": ea, "decodedA": da, "expectedB": eb, "decodedB": db]
        }
        Self.record("S2.lineage", row)
    }

    // MARK: S3. Trim with source offset, split equivalence, move: onset frames from edit arithmetic

    func testT256S3_TrimSplitMoveTiming() async throws {
        let m = try await media()
        let onset = try await wav("t256-onset1s.wav", seconds: 2, hz: 440, onset: 1.0)   // source tone starts at source frame 30
        let b0 = try Fx.base(m, source: onset, at: 0)
        let assets = [m.video, onset]
        // trim with source offset (no ripple): split at 15, lift the left piece → piece [15, 60) source 15; move it to start 5 → [5, 50) plays
        // source [15, 60); the tone (source frame 30) is heard from timeline 5 + (30 − 15) = 20 to 50
        let left = UUID(), right = UUID()
        let trimmed0 = try b0.timeline.splitting(clip: b0.clip, atFrame: 15, newIDs: (left, right))
        let piece = try XCTUnwrap(trimmed0.audioClips.first { $0.mediaID == onset.id && $0.start == 15 })
        let lifted = try trimmed0.lifting(clip: try XCTUnwrap(trimmed0.audioClips.first { $0.mediaID == onset.id && $0.start == 0 }).id)
        let trimmed = try lifted.movingFree(clip: piece.id, toStart: 5)
        XCTAssertEqual(trimmed.audioClips.filter { $0.mediaID == onset.id }.map { [$0.start, $0.sourceIn, $0.length] }, [[5, 15, 45]])
        let tT = try trimmed.addingSpectrum(lane: b0.low, at: 0, length: 60, sourceKey: b0.key, style: Fx.style(.digital))
        // split at 30: same heard audio, so identical bands for every frame
        let split = try trimmed.splitting(clip: piece.id, atFrame: 30)
        let tS = try split.addingSpectrum(lane: b0.low, at: 0, length: 60, sourceKey: b0.key, style: Fx.style(.digital))
        // move the trimmed piece to start 12: tone heard from 27 to 57
        let moved = try lifted.movingFree(clip: piece.id, toStart: 12)
        let tM = try moved.addingSpectrum(lane: b0.low, at: 0, length: 60, sourceKey: b0.key, style: Fx.style(.digital))
        XCTAssertEqual(tT.durationFrames, 60); XCTAssertEqual(tS.durationFrames, 60); XCTAssertEqual(tM.durationFrames, 60)
        let all = Array(0..<60)
        let bt = try await Self.bands(tT, assets, frames: all), bs = try await Self.bands(tS, assets, frames: all), bm = try await Self.bands(tM, assets, frames: all)
        var nonzeroT: [Int] = [], nonzeroM: [Int] = []
        for k in all {
            let pt = bt[k]?.first?.max() ?? 0, pm = bm[k]?.first?.max() ?? 0
            XCTAssertEqual(bs[k], bt[k], "frame \(k): split keeps identical bands")
            if pt > 0 { nonzeroT.append(k) }; if pm > 0 { nonzeroM.append(k) }
            // analysis window margin of 3 frames as the existing E4a moved-source oracle (90 ms window)
            if k <= 17 || k >= 53 { XCTAssertEqual(pt, 0, "trimmed frame \(k): silent") }
            if (23...47).contains(k) { XCTAssertGreaterThan(pt, 0, "trimmed frame \(k): tone") }
            if k <= 24 { XCTAssertEqual(pm, 0, "moved frame \(k): silent") }
            if (30...54).contains(k) { XCTAssertGreaterThan(pm, 0, "moved frame \(k): tone") }
        }
        let rT = try await Fx.export(tT, assets, to: Self.evidence.appendingPathComponent("s3-trim/out.mp4"))
        let rS = try await Fx.export(tS, assets, to: Self.evidence.appendingPathComponent("s3-split/out.mp4"))
        let rM = try await Fx.export(tM, assets, to: Self.evidence.appendingPathComponent("s3-moved/out.mp4"))
        for (name, r, t) in [("trim", rT, tT), ("split", rS, tS), ("moved", rM, tM)] {
            try assertCompleted(r)
            let expected = try await Fx.shapes(t, assets, frames: all)
            for k in all {
                let shape = try XCTUnwrap(expected[k]?.first, "\(name) frame \(k)"), s = try XCTUnwrap(r.decoded.stats[k], "\(name) frame \(k)")
                assertShape(s, count: s.yellow, shape, "\(name) frame \(k)")
            }
        }
        Self.record("S3.timing", ["trimmedNonzero": [nonzeroT.first ?? -1, nonzeroT.last ?? -1, nonzeroT.count], "movedNonzero": [nonzeroM.first ?? -1, nonzeroM.last ?? -1, nonzeroM.count],
                                  "expectedHeard": ["trim": [20, 50], "moved": [27, 57]], "splitIdenticalBands": true])
    }

    // MARK: S4. Digital/Analog with Mirror and Both (alternating)

    func testT256S4_ModesMirrorAndBoth() async throws {
        let m = try await media()
        let b = try Fx.base(m, source: m.tone), assets = [m.video, m.tone]
        var rows: [[String: Any]] = []
        // Digital + alternating is invalid by contract (task 246: alternating is Analog-only) and is checked as rejected, not exported.
        var dAlt = Fx.style(.digital); dAlt.sides = .alternating
        XCTAssertFalse(dAlt.isValid, "Digital + Both (alternating) is rejected")
        XCTAssertThrowsError(try b.timeline.addingSpectrum(lane: b.low, at: 0, length: 60, sourceKey: b.key, style: dAlt))
        let combos: [(SpectrumItemStyle.Mode, SpectrumItemStyle.Sides)] = [(.digital, .mirrored), (.analog, .mirrored), (.analog, .alternating)]
        for (mode, sides) in combos {
            var st = Fx.style(mode); st.sides = sides
            let t = try b.timeline.addingSpectrum(lane: b.low, at: 0, length: 60, sourceKey: b.key, style: st)
            XCTAssertTrue(t.isValid && t.spectra[0].style.isValid)
            let name = "s4-\(mode.rawValue)-\(sides.rawValue)"
            let r = try await Fx.export(t, assets, to: Self.evidence.appendingPathComponent("\(name)/out.mp4"))
            try assertCompleted(r)
            for k in [10, 30, 50] {
                let shapes = try await Fx.shapes(t, assets, frame: k)
                let shape = try XCTUnwrap(shapes.first), s = try XCTUnwrap(r.decoded.stats[k])
                assertShape(s, count: s.yellow, shape, "\(name) frame \(k)")
            }
            rows.append(["case": name, "yellow30": r.decoded.stats[30]?.yellow ?? -1])
        }
        Self.record("S4.modes", ["cases": rows])
    }

    // MARK: S5. Multiple video layers + Spectrum + subtitle; base video outside the spectrum zone against the same timeline without Spectrum

    func testT256S5_MultiLayerSpectrumSubtitle() async throws {
        let a = try await asset("otf-A.mp4"), b = try await asset("otf-B.mp4"), tone = try await wav("t256-tone440-4s.wav", seconds: 4, hz: 440)
        let l2 = UUID(), a2 = UUID(), a3 = UUID(), clip = UUID(), sp = UUID(), s1 = UUID()
        var t = try Timeline().registering(a).registering(b).registering(tone).inserting(media: a.id)
        t = try t.addingLane(.video, name: "2", id: l2, outward: true).addingLane(.audio, name: "A2", id: a2).addingLane(.audio, name: "A3", id: a3)
        t = try t.placing(media: b.id, at: 0, videoLane: l2, audioLane: b.hasAudio ? a2 : nil)
        t = try t.settingTransform(clip: t.clips(inLane: l2)[0].id, ClipTransform(scale: 0.35, x: 600, y: -330))
        t = try t.placing(media: tone.id, at: 0, videoLane: nil, audioLane: a3, clipID: clip)
        t = try t.addingLane(.subtitle, name: "S1", id: s1, outward: true).addingSubtitle(lane: s1, at: 30, length: 30, text: "T256 자막", style: Fx.subtitleStyle)
        let key = try XCTUnwrap(t.clip(clip)?.lineageKey)
        let withSpectrum = try t.addingLane(.spectrum, name: "SP1", id: sp).addingSpectrum(lane: sp, at: 0, length: t.durationFrames, sourceKey: key, style: Fx.style(.digital))
        let assets = [a, b, tone]
        let sub = try XCTUnwrap(withSpectrum.subtitles.first), mask = try Fx.glyphMask(sub)
        let r = try await Fx.export(withSpectrum, assets, to: Self.evidence.appendingPathComponent("s5-spectrum/out.mp4"), probes: [mask])
        XCTAssertEqual(r.outcome, .completed(r.output))
        XCTAssertEqual(r.decoded.stats.count, withSpectrum.durationFrames)
        let tg = try await tags(r.output)
        XCTAssertEqual(tg.filter { $0.key != "fullRange" }, Self.rec709)
        for k in [10, 45, 80] { XCTAssertGreaterThan(r.decoded.stats[k]?.yellow ?? 0, 1_000, "frame \(k): spectrum over the video layers") }
        XCTAssertGreaterThanOrEqual(Double(r.decoded.stats[45]?.whiteAtMask ?? 0) / Double(max(1, mask.count)), 0.5, "frame 45: subtitle above spectrum")
        XCTAssertLessThanOrEqual(Double(r.decoded.stats[10]?.whiteAtMask ?? 0) / Double(max(1, mask.count)), 0.15, "frame 10: no subtitle")
        // Same timeline without Spectrum through the ordinary writer path (subtitle present) — base-region comparison RECORD
        let plain = Self.evidence.appendingPathComponent("s5-plain/out.mp4")
        try FileManager.default.createDirectory(at: plain.deletingLastPathComponent(), withIntermediateDirectories: true)
        let plan = try await CompositionPlanner.plan(t, media: [a.id: a, b.id: b, tone.id: tone], settings: .m1)
        let pr = await ExportService.export(plan, to: .fromSavePanel(plain), sources: assets) { _ in }
        XCTAssertEqual(pr, .completed(plain))
        let d1 = try await X.Decoder420(r.output), d2 = try await X.Decoder420(plain)
        var diffs: [Double] = [], overlay: [[Double]] = [], k = 0
        while let p1 = d1.next(), let p2 = d2.next() {
            let f1 = p1.0, f2 = p2.0
            if k % 10 == 5 {   // rows outside the spectrum zone, full width
                var s = 0, n = 0
                for row in Swift.stride(from: 0, to: f1.h, by: 2) where !Fx.zoneY.contains(row) { for x in Swift.stride(from: 0, to: f1.w, by: 2) { s += abs(Int(f1.y[row * f1.w + x]) - Int(f2.y[row * f2.w + x])); n += 1 } }
                diffs.append(Double(s) / Double(max(1, n)))
                overlay.append([f1.meanY(1530, 70, 1710, 170), f2.meanY(1530, 70, 1710, 170), f1.meanY(100, 100, 280, 200)])
            }
            k += 1
        }
        Self.record("S5.multilayer", ["frames": k, "outsideZoneMeanAbsY(spectrum vs plain)": diffs, "overlayCornerY[spectrum, plain, baseRegion]": overlay,
                                      "subtitleWhiteAtMask45": r.decoded.stats[45]?.whiteAtMask ?? -1, "maskPixels": mask.count, "profile": r.profile?.lines() ?? []])
    }

    // MARK: S6. Cancellation then recovery, D-067 measurements under Spectrum workloads

    func testT256S6_CancellationRecoveryAndD067() async throws {
        let a = try await asset("otf-A.mp4"), b = try await asset("otf-B.mp4"), tb = try await asset("otf-TB.mp4"), ta = try await asset("otf-TA.mp4")
        let tone = try await wav("t256-tone440-4s.wav", seconds: 4, hz: 440)
        func spectrumOn(_ t0: Timeline) throws -> Timeline {
            let a9 = UUID(), clip = UUID(), sp = UUID()
            var t = try t0.registering(tone).addingLane(.audio, name: "AS", id: a9).placing(media: tone.id, at: 0, videoLane: nil, audioLane: a9, clipID: clip)
            let key = try XCTUnwrap(t.clip(clip)?.lineageKey)
            t = try t.addingLane(.spectrum, name: "SP", id: sp).addingSpectrum(lane: sp, at: 0, length: t.durationFrames, sourceKey: key, style: Fx.style(.digital))
            return t
        }
        let l2 = UUID(), l3 = UUID(), a2 = UUID(), a3 = UUID(), s1 = UUID()
        var ml = try Timeline().registering(a).registering(b).registering(tb).inserting(media: a.id)
        ml = try ml.addingLane(.video, name: "2", id: l2, outward: true).addingLane(.video, name: "3", id: l3, outward: true)
        ml = try ml.addingLane(.audio, name: "A2", id: a2).addingLane(.audio, name: "A3", id: a3)
        ml = try ml.placing(media: b.id, at: 0, videoLane: l2, audioLane: b.hasAudio ? a2 : nil).placing(media: tb.id, at: 0, videoLane: l3, audioLane: tb.hasAudio ? a3 : nil)
        ml = try ml.settingTransform(clip: ml.clips(inLane: l2)[0].id, ClipTransform(scale: 0.5, x: -400, y: 200))
        ml = try ml.settingTransform(clip: ml.clips(inLane: l3)[0].id, ClipTransform(scale: 0.3, x: 600, y: -300))
        let mls = try ml.addingLane(.subtitle, name: "자막", id: s1, outward: true).addingSubtitle(lane: s1, at: 10, length: 60, text: "T256 성능 자막")
        let cases: [(String, Timeline, [MediaAsset])] = [("video1Spectrum", try Timeline().registering(ta).inserting(media: ta.id), [ta]),
                                                          ("layers3Spectrum", ml, [a, b, tb]), ("layers3SpectrumSubtitle", mls, [a, b, tb])]
        let box = Box(); var h = ProductFrameCompositor.TestHooks(); h.renderNanos = { box.add($0) }; ProductFrameCompositor.testHooks = h
        for (name, base, srcs0) in cases {
            let t = try spectrumOn(base), srcs = srcs0 + [tone]
            let media = Dictionary(uniqueKeysWithValues: srcs.map { ($0.id, $0) })
            var renderCold: [Double] = [], renderWarm: [Double] = [], wallSpectrum: [Double] = [], wallPlain: [Double] = [], profiles: [[String]] = []
            for run in 0..<3 {
                _ = box.take()
                let (outcome, url, secs, prof) = try await Self.spectrumExport(t, srcs, Self.evidence.appendingPathComponent("s6-\(name)-\(run)/out.mp4"))
                XCTAssertEqual(outcome, .completed(url), "\(name) run \(run)")
                let frames = try await Self.frameCount(url)
                XCTAssertEqual(frames, t.durationFrames, "\(name) run \(run): frame count")
                let ms = box.take(); if run == 0 { renderCold += ms } else { renderWarm += ms }
                wallSpectrum.append(secs); profiles.append(prof)
                // Same timeline without the Spectrum item, ordinary writer path forced by an equivalent subtitle-free plan is not available
                // for subtitle-free cases (session path); record the plain Export of the base timeline as the non-Spectrum reference (RECORD).
                let plan = try await CompositionPlanner.plan(base, media: media, settings: .m1)
                let d = Self.evidence.appendingPathComponent("s6-\(name)-plain-\(run).mp4")
                let e0 = DispatchTime.now().uptimeNanoseconds
                let pr = await ExportService.export(plan, to: .fromSavePanel(d), sources: srcs0) { _ in }
                wallPlain.append(Double(DispatchTime.now().uptimeNanoseconds - e0) / 1e9)
                XCTAssertEqual(pr, .completed(d)); _ = box.take()
            }
            let plan = try await CompositionPlanner.plan(t, media: media, settings: .m1)
            let targets = (0..<24).map { ($0 * 47 + 7) % plan.durationFrames }
            let seek = try await X.seekLatencies(plan, frames: targets)
            // Paused Spectrum overlay preparation per target frame (provider, a fresh provider per seek like a paused redraw)
            var overlay: [Double] = []
            for k in targets {
                let p = try SpectrumTimelineFrames(timeline: t, assets: srcs, limits: Fx.limits)
                let s0 = DispatchTime.now().uptimeNanoseconds
                _ = try await p.layers(k)
                overlay.append(Double(DispatchTime.now().uptimeNanoseconds - s0) / 1e6); await p.close()
            }
            let all = renderCold + renderWarm, st = V.stats(all), sk = V.stats(seek.filter { $0 >= 0 })
            func med(_ x: [Double]) -> Double { V.stats(x)["median"] ?? -1 }
            Self.record("S6.case", ["case": name, "frames": t.durationFrames,
                                    "renderMs(product compositor, during Spectrum Export)": ["cold": V.stats(renderCold), "warm": V.stats(renderWarm), "all": st],
                                    "exportWallSeconds": ["spectrum(writer)": wallSpectrum, "plainSameBase": wallPlain, "ratioSpectrumOverPlain(RECORD)": med(wallSpectrum) / med(wallPlain)] as [String: Any],
                                    "nativeSpectrumBaseline": "NOT_VERIFIED: no native-compositor Spectrum Export entry exists (exportSpectrumTimeline always uses the plan's product rendering composition)",
                                    "seekMs(base video)": sk, "seekMissing": seek.filter { $0 < 0 }.count,
                                    "pausedOverlayPrepareMs": V.stats(overlay), "profiles": profiles,
                                    "criteria": ["renderMean<=4": (st["mean"] ?? 99) <= 4, "renderP95<=8": (st["p95"] ?? 99) <= 8,
                                                 "seekP95<=50(base video only)": (sk["p95"] ?? 999) <= 50, "exportRatio<=1.10": "NOT_VERIFIED"] as [String: Any]])
        }
        ProductFrameCompositor.testHooks = .init()
        // Six cycles: one cancelled + one completed Spectrum Export each (single 1080p video + Spectrum); retained footprint and recovery
        let t = try spectrumOn(try Timeline().registering(ta).inserting(media: ta.id)), srcs = [ta, tone]
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let before = V.footprintMiB()
        var perCycle: [Double] = [], cancelled = 0, outcomes: [String] = []
        for k in 0..<6 {
            let dc = Self.evidence.appendingPathComponent("s6-mem-cancel-\(k)/out.mp4")
            try FileManager.default.createDirectory(at: dc.deletingLastPathComponent(), withIntermediateDirectories: true)
            let media = Dictionary(uniqueKeysWithValues: srcs.map { ($0.id, $0) })
            let task = Task { await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(dc), limits: Fx.limits) }
            try await Task.sleep(nanoseconds: 150_000_000); task.cancel()
            let rc = await task.value
            outcomes.append("\(rc)")
            if rc == .cancelled { cancelled += 1; XCTAssertFalse(FileManager.default.fileExists(atPath: dc.path), "cycle \(k): cancelled Export left no output") }
            else { XCTAssertEqual(rc, .completed(dc), "cycle \(k): cancel outcome") }
            let (outcome, url, _, _) = try await Self.spectrumExport(t, srcs, Self.evidence.appendingPathComponent("s6-mem-done-\(k)/out.mp4"))
            XCTAssertEqual(outcome, .completed(url), "cycle \(k): subsequent Spectrum Export succeeds")
            let frames = try await Self.frameCount(url)
            XCTAssertEqual(frames, t.durationFrames, "cycle \(k): frame count")
            perCycle.append(V.footprintMiB())
        }
        XCTAssertGreaterThan(cancelled, 0, "at least one cycle reached cancellation")
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let after = V.footprintMiB()
        Self.record("S6.memory", ["footprintBeforeMiB": before, "perCycleMiB": perCycle, "footprintAfterSettleMiB": after, "retainedGrowthMiB": after - before,
                                  "criterion<=50MiB": after - before <= 50, "cancelled": cancelled, "outcomes": outcomes])
    }
}
