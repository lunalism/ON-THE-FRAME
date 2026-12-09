import AVFoundation
import CoreMedia
import CoreVideo
import E2Core
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

// Task 253 (owner approval 2026-12-09: export integration readiness). Engine-level verification, test-only:
// - E1 resolution probes: the product compositor at 1920×1080 (control), 1080×1920, 1280×720 and 3840×2160 through the DEBUG-only
//   `SourceColorNormalizer.testOutputSize` probe (Release and the app have no such path; the public gate is checked to stay closed).
// - E2 mixed-layer source fidelity: two and three video layers of the protected gen251 fixtures (tagged / untagged SD and HD, EBU,
//   SMPTE-C, full range) through reader, exact Preview tap, session Export and writer Export with a subtitle; planes are dumped for the
//   offline analyzer (analyze253.py), whose expectations come from reference251.json (written before task 251), not from the normalizer.
// - E3 A-010 / A14: repeated fresh-item frame-0 observations on the structural (built-in) and product compositions of the historical
//   A-010 timeline, and a full product-reader timing/identity sweep of that timeline.
// - E4 F1: request sequence at playback start (product compositor request admission, DEBUG test hook) and output delivery.
// Environment: `OTF_IND_FIXTURES` (SD601/SD709), `OTF_T253_COLOR` (T251-* fixtures). Nothing is deleted.
final class Task253Tests: XCTestCase {
    typealias V = Task252ValidationTests
    typealias X = Task252ExtensionTests
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var out: URL!
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t253") }
    static let env = ProcessInfo.processInfo.environment

    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        out = Self.evidence.appendingPathComponent("out-\(name.filter { $0.isLetter || $0.isNumber })-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: Self.evidence.appendingPathComponent("planes"), withIntermediateDirectories: true)
        ProductFrameCompositor.testHooks = .init()
        SourceColorNormalizer.testOutputSize = nil
    }
    override func tearDown() async throws { ProductFrameCompositor.testHooks = .init(); SourceColorNormalizer.testOutputSize = nil }

    static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T253 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T253 \(kind) \(String(data: d, encoding: .utf8)!.prefix(1500))")
    }
    func dump(_ f: X.Frame420, _ name: String) { try? f.raw.write(to: Self.evidence.appendingPathComponent("planes").appendingPathComponent(name)) }
    func colorAsset(_ n: String) async throws -> MediaAsset {
        let dir = n.hasPrefix("T251-") ? Self.env["OTF_T253_COLOR"] : Self.env["OTF_IND_FIXTURES"]
        let d = try XCTUnwrap(dir, "fixture folder for \(n)")
        return try await MediaProbe.inspect(URL(fileURLWithPath: d).appendingPathComponent(n))
    }
    static func colorSpaceName(_ pb: CVPixelBuffer) -> String {
        var mode = CVAttachmentMode.shouldPropagate
        guard let v = CVBufferCopyAttachment(pb, kCVImageBufferCGColorSpaceKey, &mode) else { return "absent" }
        let cs = unsafeBitCast(v, to: CGColorSpace.self)
        return (cs.name as String?) ?? "unnamed"
    }
    static func tags(_ pb: CVPixelBuffer) -> [String] {
        [kCVImageBufferColorPrimariesKey, kCVImageBufferTransferFunctionKey, kCVImageBufferYCbCrMatrixKey].map { k in
            var mode = CVAttachmentMode.shouldPropagate
            return (CVBufferCopyAttachment(pb, k, &mode) as? String) ?? "absent"
        }
    }

    /// All frames of the rendering composition through a 420v reader: count, presentation times, frame 15 buffer.
    static func readAll(_ plan: PlannedComposition, vc: AVVideoComposition, keep: Int) async throws -> (n: Int, ptsOK: Bool, kept: CVPixelBuffer?, wall: Double) {
        let r = try AVAssetReader(asset: plan.composition)
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video),
                                                    videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                                    AVVideoColorPropertiesKey: SubtitleExporter.color709])
        o.videoComposition = vc; o.alwaysCopiesSampleData = true
        r.add(o); guard r.startReading() else { throw r.error ?? NSError(domain: "T253", code: 1) }
        let t0 = DispatchTime.now().uptimeNanoseconds
        var n = 0, ok = true, kept: CVPixelBuffer?
        while let sb = o.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            let f = Int((CMSampleBufferGetPresentationTimeStamp(sb).seconds * 30).rounded())
            if f != n { ok = false }
            if n == keep { kept = pb }
            n += 1
        }
        let wall = Double(DispatchTime.now().uptimeNanoseconds &- t0) / 1e9
        if r.status == .failed { throw r.error ?? NSError(domain: "T253", code: 2) }
        return (n, ok, kept, wall)
    }
    final class Nanos: @unchecked Sendable {
        private let lock = NSLock(); private var v: [UInt64] = []
        func add(_ n: UInt64) { lock.lock(); v.append(n); lock.unlock() }
        func take() -> [Double] { lock.lock(); defer { v = []; lock.unlock() }; return v.map { Double($0) / 1e6 } }
    }

    // MARK: E1. Resolution probes (product compositor, test-only render sizes)

    func testT253E1_ResolutionProbes() async throws {
        let lower = try await colorAsset("SD601.mp4"), upper = try await colorAsset("T251-HD709.mp4")
        let up = UUID()
        let sizes: [(Int, Int)] = [(1920, 1080), (1080, 1920), (1280, 720), (3840, 2160)]
        let nanos = Nanos()
        ProductFrameCompositor.testHooks.renderNanos = { nanos.add($0) }
        for (w, h) in sizes {
            let settings = RenderSettings(width: w, height: h, fps: 30)
            let ox = Double(w) * 0.3125, oy = -Double(h) * 0.30   // upper layer centre moved right/up by these output pixels
            var t = try Timeline().registering(lower).registering(upper).inserting(media: lower.id)
            t = try t.addingLane(.video, name: "위", id: up, outward: true).placing(media: upper.id, at: 0, videoLane: up, audioLane: nil)
            for c in t.clips(inLane: up) { t = try t.settingTransform(clip: c.id, ClipTransform(scale: 0.35, x: ox, y: oy)) }
            let label = "\(w)x\(h)"
            // Gate: without the DEBUG probe a non-FHD plan keeps the built-in fallback (the public route is unchanged).
            let gated = try await CompositionPlanner.plan(t, media: [lower.id: lower, upper.id: upper], settings: settings)
            SourceColorNormalizer.testOutputSize = (w, h)
            defer { SourceColorNormalizer.testOutputSize = nil }
            let plan = try await CompositionPlanner.plan(t, media: [lower.id: lower, upper.id: upper], settings: settings)
            _ = nanos.take()
            let f0 = V.footprintMiB()
            let a = try await Self.readAll(plan, vc: plan.renderingVideoComposition, keep: 15)
            let f1 = V.footprintMiB()
            let ms = nanos.take()
            let b = try await Self.readAll(plan, vc: plan.renderingVideoComposition, keep: 15)   // warm repeat
            let msWarm = nanos.take()
            var rec: [String: Any] = ["size": label, "gatedRoute": gated.colorRoute, "probeRoute": plan.colorRoute,
                                      "frames": a.n, "ptsContiguous": a.ptsOK, "framesWarm": b.n, "coldWallSeconds": a.wall, "warmWallSeconds": b.wall,
                                      "renderMsCold": V.stats(ms), "renderMsWarm": V.stats(msWarm), "footprintMiB": [f0, f1, V.footprintMiB()],
                                      "upper": ["scale": 0.35, "x": ox, "y": oy], "lower": "SD601", "upperFixture": "T251-HD709"]
            if let pb = a.kept {
                rec["output"] = ["width": CVPixelBufferGetWidth(pb), "height": CVPixelBufferGetHeight(pb), "format": V.fourCC(CVPixelBufferGetPixelFormatType(pb)),
                                 "cgColorSpace": Self.colorSpaceName(pb), "tags": Self.tags(pb)] as [String: Any]
                dump(X.Frame420(pb), "E1-\(label)-S1.yuv")
            }
            // Preview input at the probe size (exact display-time tap on an AVPlayerItem with the same rendering composition).
            let tap = try await X.exactTap(plan, frame: 15)
            if let pb = tap.pb {
                rec["previewTap"] = ["shownFrame": tap.shownFrame, "width": CVPixelBufferGetWidth(pb), "height": CVPixelBufferGetHeight(pb),
                                     "cgColorSpace": Self.colorSpaceName(pb), "tags": Self.tags(pb)] as [String: Any]
                dump(X.Frame420(pb), "E1-\(label)-S2.yuv")
            } else { rec["previewTap"] = ["shownFrame": tap.shownFrame, "buffer": "none"] as [String: Any] }
            rec["compositor"] = ["rendered": ProductFrameCompositor.snapshot().rendered, "failed": ProductFrameCompositor.snapshot().failed,
                                 "firstFailure": ProductFrameCompositor.snapshot().firstFailure ?? "none"] as [String: Any]
            Self.record("E1.size", rec)
            XCTAssertEqual(plan.colorRoute, "productNormalizer", label)
            if (w, h) != (1920, 1080) { XCTAssertTrue(gated.colorRoute.hasPrefix("builtin709Fallback"), "\(label) gate \(gated.colorRoute)") }
            XCTAssertEqual(a.n, 30, label); XCTAssertTrue(a.ptsOK, label)
            XCTAssertEqual(a.kept.map { CVPixelBufferGetWidth($0) }, w); XCTAssertEqual(a.kept.map { CVPixelBufferGetHeight($0) }, h)
            XCTAssertTrue(a.kept.map { Self.colorSpaceName($0).contains("CoreMedia709") } ?? false, label)
            XCTAssertEqual(tap.shownFrame, 15, label)
        }
        XCTAssertEqual(ProductFrameCompositor.snapshot().failed, 0, ProductFrameCompositor.snapshot().firstFailure ?? "")
    }

    // MARK: E2. Mixed-layer source fidelity

    struct Layer { let fixture: String; let scale: Double; let x: Double; let y: Double }
    func mixedCase(_ name: String, _ layers: [Layer]) async throws {
        var assets: [MediaAsset] = []
        for l in layers { assets.append(try await colorAsset(l.fixture + ".mp4")) }
        var t = Timeline()
        var registered: Set<UUID> = []
        for a in assets where !registered.contains(a.id) { t = try t.registering(a); registered.insert(a.id) }
        t = try t.inserting(media: assets[0].id)
        var lanes: [UUID] = []
        for (i, l) in layers.enumerated() where i > 0 {
            let lane = UUID(); lanes.append(lane)
            t = try t.addingLane(.video, name: "L\(i)", id: lane, outward: true).placing(media: assets[i].id, at: 0, videoLane: lane, audioLane: nil)
            for c in t.clips(inLane: lane) { t = try t.settingTransform(clip: c.id, ClipTransform(scale: l.scale, x: l.x, y: l.y)) }
        }
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let plan = try await CompositionPlanner.plan(t, media: media)
        let sid = UUID()
        let tw = try t.addingLane(.subtitle, name: "자막", id: sid, outward: true).addingSubtitle(lane: sid, at: 5, length: 20, text: "T253 혼합 레이어 자막")
        let planW = try await CompositionPlanner.plan(tw, media: media)
        XCTAssertEqual(plan.colorRoute, "productNormalizer", name)
        let s1 = try await V.readerFrame(plan.composition, composition: plan.renderingVideoComposition, frame: 15, settings: plan.settings)
        let s1n = try await V.readerFrame(plan.composition, composition: plan.videoComposition, frame: 15, settings: plan.settings)
        let tap = try await X.exactTap(plan, frame: 15)
        let dS = out.appendingPathComponent("\(name)-session.mp4"), dW = out.appendingPathComponent("\(name)-writer.mp4")
        let r1 = await ExportService.export(plan, to: .fromSavePanel(dS), sources: assets) { _ in }
        let r2 = await ExportService.export(planW, to: .fromSavePanel(dW), sources: assets) { _ in }
        XCTAssertEqual(r1, .completed(dS)); XCTAssertEqual(r2, .completed(dW))
        if let pb = s1 { dump(X.Frame420(pb), "\(name)-S1.yuv") }
        if let pb = s1n { dump(X.Frame420(pb), "\(name)-S1n.yuv") }
        if let pb = tap.pb { dump(X.Frame420(pb), "\(name)-S2.yuv") }
        var exported: [String: Any] = [:]
        for (st, u) in [("S3", dS), ("S4", dW)] {
            let d = try await X.Decoder420(u)
            var k = 0
            while let fr = d.next() { if k == 15 { dump(fr.0, "\(name)-\(st).yuv") }; k += 1 }
            exported[st] = ["file": u.lastPathComponent, "sha256": X.sha256(u), "frames": k, "tags": d.colorTags, "durationSeconds": d.durationSeconds] as [String: Any]
        }
        Self.record("E2.case", ["case": name, "layers": layers.map { ["fixture": $0.fixture, "scale": $0.scale, "x": $0.x, "y": $0.y] as [String: Any] },
                                "route": plan.colorRoute, "nativeRoute": "builtin (structural videoComposition)",
                                "s1": s1.map { ["cgColorSpace": Self.colorSpaceName($0), "tags": Self.tags($0)] as [String: Any] } ?? [String: Any](),
                                "previewShownFrame": tap.shownFrame, "previewCGColorSpace": tap.pb.map { Self.colorSpaceName($0) } ?? "none",
                                "exports": exported, "subtitle": ["from": 5, "length": 20], "compositorFailures": ProductFrameCompositor.snapshot().failed])
        XCTAssertEqual(tap.shownFrame, 15, name)
    }

    func testT253E2_MixedLayerFidelity() async throws {
        // MX1: SMPTE-C 4:3 base with an untagged EBU 5:4 overlay (top right).
        try await mixedCase("MX1", [Layer(fixture: "SD601", scale: 1, x: 0, y: 0), Layer(fixture: "T251-USD576", scale: 0.35, x: 600, y: -327)])
        // MX2: untagged HD base, full-range Rec.709 SD overlay (top left), untagged SD overlay (bottom right).
        try await mixedCase("MX2", [Layer(fixture: "T251-UHD", scale: 1, x: 0, y: 0), Layer(fixture: "T251-SD709F", scale: 0.4, x: -560, y: -300),
                                    Layer(fixture: "T251-USD", scale: 0.3, x: 620, y: 340)])
        // MX3: tagged HD base, BT.601-matrix / BT.709-primaries SD overlay (centre right).
        try await mixedCase("MX3", [Layer(fixture: "T251-HD709", scale: 1, x: 0, y: 0), Layer(fixture: "T251-SD601m", scale: 0.4, x: 520, y: 0)])
        XCTAssertEqual(ProductFrameCompositor.snapshot().failed, 0, ProductFrameCompositor.snapshot().firstFailure ?? "")
    }

    // MARK: E3. A-010 frame 0 (structural vs product, fresh items) and A14-style product reader timing sweep

    func testT253E3_A010AndReaderTiming() async throws {
        func inspect(_ fx: TimedFixture) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(fx.file)) }
        let n = try await inspect(.ntsc), p = try await inspect(.pal), v = try await inspect(.vfr)
        let f = try await inspect(.film), h = try await inspect(.high)
        let names = [n.id: TimedFixture.ntsc.file, p.id: TimedFixture.pal.file, v.id: TimedFixture.vfr.file, f.id: TimedFixture.film.file, h.id: TimedFixture.high.file]
        // The historical A-010 timeline (InputCompatibilityTests.testNonThirtySourcesEditExportAndPreview), unchanged construction.
        var t = Timeline().registering(n).registering(p).registering(v).registering(f).registering(h)
        t = try t.inserting(media: p.id).inserting(media: n.id).inserting(media: v.id).inserting(media: f.id).inserting(media: h.id)
        t = try t.trimmingStart(clip: t.clips[0].id, by: 13)
        t = try t.trimmingEnd(clip: t.clips[0].id, by: -20)
        t = try t.splitting(clip: t.clips[1].id, atFrame: t.clips[1].start + 45)
        t = try t.trimmingStart(clip: t.clips[2].id, by: 7)
        t = try t.splitting(clip: t.clips[3].id, atFrame: t.clips[3].start + 66)
        t = try t.moving(clip: t.clips[4].id, toIndex: 1)
        t = try t.trimmingStart(clip: t.clips[6].id, by: 9)
        t = try t.lifting(clip: t.clips[6].id)
        t = Timeline(clips: t.clips, audioClips: t.audioClips, lanes: t.lanes, media: t.media, mediaFrames: t.mediaFrames, mediaHasAudio: t.mediaHasAudio, mediaHasVideo: t.mediaHasVideo, durationFrames: 87 + 54 + 45 + 68 + 66 + 60 + 51)
        let media = [n.id: n, p.id: p, v.id: v, f.id: f, h.id: h]
        let plan = try await CompositionPlanner.plan(t, media: media)
        let refs = t.clips.map { ExportJudge.ClipRef(file: names[$0.mediaID]!, start: $0.start, sourceIn: $0.sourceIn, length: $0.length) }
        let (expected, _) = try ExportJudge.expectations(refs, durationFrames: t.durationFrames)
        let want0: String = { if case .source(let id, let fr) = expected[0] { return String(format: "id%02X#%d", id, fr) } else { return "black" } }()
        // Repeated fresh items, first-buffer rule unchanged (PreviewProbe), on both compositions.
        var obs: [String: [String]] = [:], fails: [String: Int] = [:]
        for (label, pl) in [("structural", X.native(plan)), ("product", plan)] {
            for _ in 0..<8 {
                let seq = try await PreviewProbe.framesSequence(pl, at: [0])
                let r = seq.first??.record
                let l = r?.labelAtAcquire ?? "none"
                obs[label, default: []].append("\(l) polls=\(r?.polls ?? -1) shown=\(r?.displayTime ?? "-")")
                if l != want0 { fails[label, default: 0] += 1 }
            }
        }
        // Product reader sweep over the whole timeline (BGRA labels; every frame's presentation time and source identity).
        let r = try AVAssetReader(asset: plan.composition)
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video),
                                                    videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        o.videoComposition = plan.renderingVideoComposition
        r.add(o); XCTAssertTrue(r.startReading())
        // attempt 2 (task 253 E1 harness defect): the composition reader emits one sample per DISTINCT frame (a held source frame or the
        // black end gap is one sample with a longer duration), so samples are mapped by presentation time, not by index. Every timeline
        // frame must be covered by exactly one sample [pts, pts + duration), and each covered frame's expectation must match the sample.
        var k = 0, ptsBad: [Int] = [], idBad: [String] = [], covered = [Int](repeating: 0, count: expected.count), lastF = -1
        while let sb = o.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            let fr = Int((CMSampleBufferGetPresentationTimeStamp(sb).seconds * 30).rounded())
            let dur = CMSampleBufferGetDuration(sb)
            let n = dur.isNumeric ? max(1, Int((dur.seconds * 30).rounded())) : 1
            if fr <= lastF { ptsBad.append(fr) }
            lastF = fr
            let m = E2Metrics.measure(pb)
            for x in fr..<min(expected.count, fr + n) {
                covered[x] += 1
                if !ExportJudge.matches(m, expected[x]) { idBad.append("\(x)(sample \(fr)+\(n)): \(ExportJudge.label(m))") }
            }
            k += 1
        }
        let uncovered = covered.indices.filter { covered[$0] != 1 }
        Self.record("E3.A010", ["expectedFrame0": want0, "observations": obs, "mismatches": fails, "itemsPerPath": 8,
                                "rule": "PreviewProbe.framesSequence first buffer (historical acceptance rule, no display-time filter)"])
        Self.record("E3.readerSweep", ["samples": k, "expectedFrames": t.durationFrames, "nonIncreasingPTS": ptsBad.prefix(20).map { $0 }, "identityMismatch": Array(idBad.prefix(20)),
                                       "identityMismatchCount": idBad.count, "framesNotCoveredExactlyOnce": Array(uncovered.prefix(20)), "uncoveredCount": uncovered.count,
                                       "route": plan.colorRoute, "attempt": 2])
        XCTAssertTrue(uncovered.isEmpty, "\(uncovered.prefix(10))"); XCTAssertTrue(ptsBad.isEmpty); XCTAssertTrue(idBad.isEmpty, "\(idBad.prefix(5))")
        XCTAssertEqual(fails["product"] ?? 0, 0, "\(obs["product"] ?? [])")
    }

    // MARK: E4. F1 playback-start requests

    final class Requests: @unchecked Sendable {
        private let lock = NSLock(); private var v: [(Int, UInt64)] = []
        func add(_ f: Int) { lock.lock(); v.append((f, DispatchTime.now().uptimeNanoseconds)); lock.unlock() }
        func take() -> [(Int, UInt64)] { lock.lock(); defer { v = []; lock.unlock() }; return v }
    }
    func testT253E4_F1PlaybackStart() async throws {
        let a = try await MediaProbe.inspect(fixtures.appendingPathComponent("otf-A.mp4"))
        let plan = try await CompositionPlanner.plan(try Timeline().registering(a).inserting(media: a.id), media: [a.id: a])
        XCTAssertEqual(plan.colorRoute, "productNormalizer")
        let req = Requests()
        ProductFrameCompositor.testHooks.admitted = { r, _ in req.add(Int((r.compositionTime.seconds * 30).rounded())) }
        var trials: [[String: Any]] = [], missingRequest1 = 0, missingDelivered1 = 0
        for (label, pl) in [("product", plan), ("product", plan), ("product", plan), ("product", plan), ("product", plan), ("product", plan),
                            ("structural", X.native(plan)), ("structural", X.native(plan)), ("structural", X.native(plan))] {
            let item = AVPlayerItem(asset: pl.composition)
            item.videoComposition = pl.renderingVideoComposition
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            item.add(output)
            let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
            let deadline = Date().addingTimeInterval(10)
            while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
            _ = await player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
            var first = -1
            let wEnd = Date().addingTimeInterval(3)
            while Date() < wEnd {
                var shown = CMTime.invalid
                if output.hasNewPixelBuffer(forItemTime: .zero), output.copyPixelBuffer(forItemTime: .zero, itemTimeForDisplay: &shown) != nil { first = Int((shown.seconds * 30).rounded()); break }
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            let before = req.take().map(\.0)
            let t0 = DispatchTime.now().uptimeNanoseconds
            player.play()
            var delivered: [Int] = []
            let pEnd = Date().addingTimeInterval(1.0)
            while Date() < pEnd {
                let it = item.currentTime()
                var shown = CMTime.invalid
                if output.hasNewPixelBuffer(forItemTime: it), let pb = output.copyPixelBuffer(forItemTime: it, itemTimeForDisplay: &shown) {
                    let fr = Int((shown.seconds * 30).rounded())
                    let m = E2Metrics.measure(pb)
                    delivered.append(m?.sourceFrame == fr ? fr : -1000 - fr)
                }
                try await Task.sleep(nanoseconds: 2_000_000)
            }
            player.pause()
            let reqs = req.take()
            player.replaceCurrentItem(with: nil)
            let order = reqs.map(\.0)
            let firstMs = reqs.prefix(10).map { String(format: "%d@%.1f", $0.0, Double(Int64($0.1) - Int64(t0)) / 1e6) }
            if label == "product", !order.prefix(12).contains(1) { missingRequest1 += 1 }
            if !delivered.contains(1) { missingDelivered1 += 1 }
            trials.append(["path": label, "firstBufferAfterSeek": first, "requestsBeforePlay": before, "requestsAfterPlayFirst20": Array(order.prefix(20)),
                           "requestTimesMs": firstMs, "deliveredFirst20": Array(delivered.prefix(20)), "deliveredCount": delivered.count])
        }
        Self.record("E4.F1", ["trials": trials, "productTrialsWithoutFrame1Request": missingRequest1, "trialsWithoutFrame1Delivered": missingDelivered1,
                              "note": "requests observed at compositor admission (DEBUG hook); delivery = AVPlayerItemVideoOutput new buffers (not display scan-out)"])
    }
}
