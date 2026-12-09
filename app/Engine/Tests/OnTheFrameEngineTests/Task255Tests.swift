import AVFoundation
import CoreMedia
import CoreVideo
import CryptoKit
import E2Core
import Foundation
import ImageIO
@testable import OnTheFrameEngine
import OTFDevSupport
import UniformTypeIdentifiers
import XCTest

// Task 255 (owner approval 2026-12-09). Engine-level evidence, test-only. Nothing is deleted; outputs stay under
// `<OTF_ENGINE_TEST_ROOT>/t255` for the offline analyzers (analyze255q7.py, analyze255a14.py).
// - A14 companion: the exact timeline of `SubtitleExportTests.testMixedFpsGapsAndEndThroughR` (that test runs unchanged in the same
//   session and owns the assertions). This companion keeps both decoded outputs and records the writer output frame grid, the reader
//   sample count of the same plan (expected to differ: repeated frames are coalesced), the frame judge, subtitle boundary ink and audio.
// - Q7 still images: deterministic generated fixtures (sRGB / Display P3 JPEG and PNG, straight-alpha PNG, landscape, portrait and a user
//   transform) through the existing gated image path. Stages dumped per measured frame: independent ImageIO decode without colour
//   conversion (patch means), the product sRGB working image, the Preview input (player-item video output on the cached plan, as the app
//   uses it), the pre-encode composition (reader on the export plan) and the decoded Export. Expectations are computed offline from the
//   stored fixture values and ICC definitions, never from the product path.
final class Task255Tests: XCTestCase {
    typealias V = Task252ValidationTests
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t255") }

    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        try FileManager.default.createDirectory(at: Self.evidence, withIntermediateDirectories: true)
    }

    static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T255 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T255 \(kind) \(String(data: d, encoding: .utf8)!.prefix(1500))")
    }
    static func sha(_ u: URL) -> String {
        guard let d = try? Data(contentsOf: u) else { return "missing" }
        return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - A14 writer companion

    func testT255A14_WriterGridCompanion() async throws {
        let dir = Self.evidence.appendingPathComponent("a14"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func asset(_ f: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(f)) }
        // Construction copied verbatim from SubtitleExportTests.testMixedFpsGapsAndEndThroughR.
        let files = ["otf-F23976.mp4", "otf-N2997.mp4", "otf-A.mp4"]
        var ms: [MediaAsset] = []; for f in files { ms.append(try await asset(f)) }
        let wav = try await asset(AudioFixture.wav.file)
        var t = Timeline()
        for m in ms + [wav] { t = t.registering(m) }
        t = try t.placing(media: ms[0].id, at: 10, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let e0 = t.occupiedEnd(lane: Lane.videoID)
        t = try t.placing(media: ms[1].id, at: e0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let e1 = t.occupiedEnd(lane: Lane.videoID)
        t = try t.placing(media: ms[2].id, at: e1 + 15, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let e2 = t.occupiedEnd(lane: Lane.videoID)
        let a2 = UUID(), s1 = UUID()
        t = try t.addingLane(.audio, name: "W", id: a2).placing(media: wav.id, at: e2 - 20, videoLane: nil, audioLane: a2)
        t = try t.addingLane(.subtitle, name: "자막", id: s1, outward: true)
        let n0 = t.durationFrames
        t = try t.addingSubtitle(lane: s1, at: 5, length: 10, text: "앞 빈틈에서 시작")
        t = try t.addingSubtitle(lane: s1, at: 51, length: 30, text: "반복 프레임 경계 23.976")
        t = try t.addingSubtitle(lane: s1, at: e1 + 3, length: 9, text: "가운데 빈틈 안")
        var st = SubtitleStyle.default; st.red = 255; st.green = 230; st.blue = 30; st.yMilli = 300_000
        t = try t.addingSubtitle(lane: s1, at: n0 - 20, length: 50, text: "영상 끝을 넘음", style: st)
        let media = Dictionary(uniqueKeysWithValues: (ms + [wav]).map { ($0.id, $0) })
        let p = try await CompositionPlanner.plan(t, media: media)
        var plainPlan = p; plainPlan.subtitles = []
        let plain = dir.appendingPathComponent("a14-plain-session.mp4"), subs = dir.appendingPathComponent("a14-subs-writer.mp4")
        let po = await ExportService.export(plainPlan, to: .fromSavePanel(plain), sources: ms + [wav]) { _ in }
        let so = await ExportService.export(p, to: .fromSavePanel(subs), sources: ms + [wav]) { _ in }
        XCTAssertEqual(po, .completed(plain)); XCTAssertEqual(so, .completed(subs))
        let refs = t.clips(inLane: Lane.videoID).map { c in ExportJudge.ClipRef(file: files[ms.firstIndex { $0.id == c.mediaID }!], start: c.start, sourceIn: c.sourceIn, length: c.length) }
        let (expected, _) = try ExportJudge.expectations(refs, durationFrames: p.durationFrames)
        var repeats: [Int] = []
        for k in 1..<expected.count { if case .source(let a, let fa) = expected[k], case .source(let b, let fb) = expected[k - 1], a == b, fa == fb { repeats.append(k) } }
        var outputs: [String: Any] = [:]
        for (label, u) in [("session-plain", plain), ("writer-subs", subs)] {
            let v = try await ExportJudge.judge(u, clips: refs, durationFrames: p.durationFrames, checkAudio: false)
            let vj: Any = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(v))) ?? ([:] as [String: Any])
            // Output frame grid: every compressed sample's PTS and duration.
            let a = AVURLAsset(url: u); let vt = try await a.loadTracks(withMediaType: .video).first!
            let r = try AVAssetReader(asset: a); let o = AVAssetReaderTrackOutput(track: vt, outputSettings: nil); r.add(o); r.startReading()
            var pts: [Int] = [], badDur: [Int] = [], nonGrid: [Int] = []
            while let sb = o.copyNextSampleBuffer() {
                guard CMSampleBufferGetNumSamples(sb) > 0 else { continue }
                let tp = CMSampleBufferGetPresentationTimeStamp(sb), k = Int((tp.seconds * 30).rounded())
                if CMTimeCompare(tp, CMTime(value: CMTimeValue(k), timescale: 30)) != 0 { nonGrid.append(k) }
                if CMTimeCompare(CMSampleBufferGetDuration(sb), CMTime(value: 1, timescale: 30)) != 0 { badDur.append(k) }
                pts.append(k)
            }
            let sorted = pts.sorted()
            let vRange = try await vt.load(.timeRange)
            let at = try await a.loadTracks(withMediaType: .audio)
            let aRange = try await at.first?.load(.timeRange)
            let dec = try await AudioMixExportTests.decodeMP4(u)
            let entry: [String: Any] = ["file": u.lastPathComponent, "sha256": Self.sha(u), "judge": vj, "samples": pts.count, "expectedFrames": p.durationFrames,
                              "ptsSortedIsGrid0toN": sorted == Array(0..<p.durationFrames), "nonGridPTS": nonGrid, "nonOneFrameDurations": badDur,
                              "videoDurationSeconds": vRange.duration.seconds, "videoStartSeconds": vRange.start.seconds,
                              "audioDurationSeconds": aRange?.duration.seconds ?? -1, "audioStartSeconds": aRange?.start.seconds ?? -1,
                              "audioTracks": dec.audioTracks, "audioChannels": dec.channels, "audioSamplesPerChannel": dec.pcm.l.count,
                              "audioOnsetsL": E2Decoder.onsets(dec.pcm.l)]
            outputs[label] = entry
        }
        // Reader samples of the same plan (rendering composition): repeated frames are coalesced, so this count is NOT the frame count.
        let rr = try AVAssetReader(asset: p.composition)
        let ro = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video),
                                                     videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        ro.videoComposition = p.renderingVideoComposition; rr.add(ro); rr.startReading()
        var readerPTS: [Int] = []
        while let sb = ro.copyNextSampleBuffer() { readerPTS.append(Int((CMSampleBufferGetPresentationTimeStamp(sb).seconds * 30).rounded())) }
        let missing = Set(0..<p.durationFrames).subtracting(readerPTS).sorted()
        // Missing reader frames must be frames whose expectation equals the previous frame (repeat or continuing gap).
        let missingNotRepeat = missing.filter { k in k == 0 || expected[k] != expected[k - 1] }
        // Subtitle boundary ink (the existing test's definition, recorded instead of asserted here).
        let frames = Set(p.subtitles.flatMap { [$0.start - 1, $0.start, $0.end - 1, $0.end] }.filter { $0 >= 0 && $0 < p.durationFrames })
        let pa = try await SubtitleExportTests.planes(subs, frames), pb = try await SubtitleExportTests.planes(plain, frames)
        var boundary: [[String: Any]] = []
        for s in p.subtitles {
            let ras = SubtitleRenderer.shared.raster(s), img = ras.image, bpr = img.bytesPerRow, data = img.dataProvider!.data! as Data
            for k in [s.start - 1, s.start, s.end - 1, s.end] where k >= 0 && k < p.durationFrames {
                var need = 0, ink = 0
                data.withUnsafeBytes { (q: UnsafeRawBufferPointer) in
                    for y in 0..<img.height { for x in 0..<img.width where q[y * bpr + x * 4 + 3] >= 128 {
                        let fx = Int(ras.drawRect.minX) + x, fy = Int(ras.drawRect.minY) + y
                        guard fx >= 0, fx < 1920, fy >= 0, fy < 1080 else { continue }
                        need += 1; if abs(Int(pa[k]!.y[fy * 1920 + fx]) - Int(pb[k]!.y[fy * 1920 + fx])) > 40 { ink += 1 }
                    } }
                }
                let want = s.visible(atFrame: k), pass = want ? Double(ink) >= 0.25 * Double(need) : ink == 0
                boundary.append(["text": s.text, "frame": k, "ink": ink, "need": need, "expectedVisible": want, "pass": pass])
            }
        }
        Self.record("a14-writer-grid", ["outputs": outputs, "durationFrames": p.durationFrames, "repeatedFrameCount": repeats.count, "repeatedFrames": repeats,
                                         "expectedLabels": expected.map(\.label), "readerSamples": readerPTS.count, "readerMissingFrames": missing,
                                         "readerMissingNotRepeat": missingNotRepeat, "subtitleBoundaries": boundary,
                                         "fixtures": Dictionary(uniqueKeysWithValues: (files + [AudioFixture.wav.file]).map { ($0, Self.sha(fixtures.appendingPathComponent($0))) })])
        XCTAssertTrue(missingNotRepeat.isEmpty, "reader skipped a non-repeated frame: \(missingNotRepeat.prefix(8))")
        XCTAssertTrue(boundary.allSatisfy { $0["pass"] as? Bool == true })
    }

    // MARK: - Q7 still images

    struct Patch { let name: String; let rgba: [UInt8] }
    static let colorPatches: [Patch] = {
        var p: [Patch] = []
        for v in [0, 16, 32, 64, 96, 128, 160, 192, 224, 255] { p.append(Patch(name: "n\(v)", rgba: [UInt8(v), UInt8(v), UInt8(v), 255])) }
        for (n, c) in [("c1", [200, 40, 40]), ("c2", [40, 180, 60]), ("c3", [50, 70, 200]), ("c4", [220, 200, 40]), ("c5", [40, 190, 200]), ("c6", [190, 50, 180]),
                       ("c7", [180, 120, 90]), ("c8", [90, 140, 170]), ("pR", [255, 0, 0]), ("pG", [0, 255, 0]), ("pB", [0, 0, 255]), ("pY", [255, 255, 0]),
                       ("pC", [0, 255, 255]), ("pM", [255, 0, 255])] {
            p.append(Patch(name: n, rgba: c.map { UInt8($0) } + [255]))
        }
        return p
    }()
    static let alphaPatches: [Patch] = {
        var p: [Patch] = []
        for a in [255, 192, 128, 64, 32, 0] { p.append(Patch(name: "red\(a)", rgba: [255, 0, 0, UInt8(a)])) }
        for (n, c) in [("blue128", [0, 0, 255, 128]), ("white128", [255, 255, 255, 128]), ("black128", [0, 0, 0, 128]), ("green128", [0, 255, 0, 128]),
                       ("gray128", [128, 128, 128, 128]), ("orange200", [255, 128, 0, 200]), ("cyan64", [0, 255, 255, 64]), ("mid96", [180, 60, 120, 96])] {
            p.append(Patch(name: n, rgba: c.map { UInt8($0) }))
        }
        return p
    }()
    /// 6 columns × 4 rows; patch k at (60 + c·310, 60 + r·250), 260 × 200 (image pixels of a 1920×1080 image).
    static func patchRect(_ k: Int) -> (x: Int, y: Int, w: Int, h: Int) { (60 + (k % 6) * 310, 60 + (k / 6) * 250, 260, 200) }

    final class Canvas {
        let w: Int, h: Int; var px: [UInt8]
        init(_ w: Int, _ h: Int, fill: [UInt8]) { self.w = w; self.h = h; px = [UInt8](repeating: 0, count: w * h * 4); rect(0, 0, w, h, fill) }
        func rect(_ x0: Int, _ y0: Int, _ rw: Int, _ rh: Int, _ c: [UInt8]) {
            px.withUnsafeMutableBufferPointer { p in
                for y in max(0, y0)..<min(h, y0 + rh) { var i = (y * w + max(0, x0)) * 4; for _ in max(0, x0)..<min(w, x0 + rw) { p[i] = c[0]; p[i + 1] = c[1]; p[i + 2] = c[2]; p[i + 3] = c[3]; i += 4 } }
            }
        }
        func set(_ x: Int, _ y: Int, _ c: [UInt8]) { let i = (y * w + x) * 4; px[i] = c[0]; px[i + 1] = c[1]; px[i + 2] = c[2]; px[i + 3] = c[3] }
        func image(space: CGColorSpace, alpha: Bool) -> CGImage? {
            let info = CGBitmapInfo(rawValue: (alpha ? CGImageAlphaInfo.last : CGImageAlphaInfo.noneSkipLast).rawValue)
            guard let provider = CGDataProvider(data: Data(px) as CFData) else { return nil }
            return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: info,
                           provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }
    }
    static func write(_ img: CGImage, _ url: URL, jpeg: Bool) throws {
        let type = (jpeg ? UTType.jpeg : UTType.png).identifier as CFString
        guard let d = CGImageDestinationCreateWithURL(url as CFURL, type, 1, nil) else { throw NSError(domain: "T255", code: 1) }
        CGImageDestinationAddImage(d, img, (jpeg ? [kCGImageDestinationLossyCompressionQuality: 1.0] : [:]) as CFDictionary)
        guard CGImageDestinationFinalize(d) else { throw NSError(domain: "T255", code: 2) }
    }
    /// ImageIO decode only (no colour conversion): raw component bytes of the decoded image in its own space, as RGBA.
    static func rawDecode(_ url: URL) -> (w: Int, h: Int, rgba: [UInt8], layout: String)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let im = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCache: false] as CFDictionary),
              let data = im.dataProvider?.data as Data?, im.bitsPerComponent == 8 else { return nil }
        let ai = im.alphaInfo, order = im.bitmapInfo.intersection(.byteOrderMask), bpp = im.bitsPerPixel / 8, bpr = im.bytesPerRow
        let layout = "bpp\(bpp) alpha\(ai.rawValue) order\(order.rawValue) space \(im.colorSpace?.name as String? ?? "unnamed")"
        guard bpp == 4 || bpp == 3 else { return nil }
        let alphaFirst = ai == .first || ai == .premultipliedFirst || ai == .noneSkipFirst
        let little = order == .byteOrder32Little
        var out = [UInt8](repeating: 0, count: im.width * im.height * 4)
        data.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            for y in 0..<im.height { for x in 0..<im.width {
                let i = y * bpr + x * bpp; var c = [UInt8](repeating: 255, count: 4)
                if bpp == 3 { c[0] = b[i]; c[1] = b[i + 1]; c[2] = b[i + 2] }
                else {
                    var q = [b[i], b[i + 1], b[i + 2], b[i + 3]]; if little { q.reverse() }
                    if alphaFirst { c = [q[1], q[2], q[3], q[0]] } else { c = q }
                    if ai == .noneSkipLast || ai == .noneSkipFirst || ai == CGImageAlphaInfo.none { c[3] = 255 }
                }
                let o = (y * im.width + x) * 4; out[o] = c[0]; out[o + 1] = c[1]; out[o + 2] = c[2]; out[o + 3] = c[3]
            } }
        }
        return (im.width, im.height, out, layout)
    }
    static func interiorMeans(_ rgba: [UInt8], w: Int, rects: [(x: Int, y: Int, w: Int, h: Int)]) -> [[Double]] {
        rects.map { r in
            var s = [0.0, 0.0, 0.0, 0.0], n = 0.0
            for y in (r.y + r.h / 4)..<(r.y + 3 * r.h / 4) { for x in (r.x + r.w / 4)..<(r.x + 3 * r.w / 4) { let i = (y * w + x) * 4; for c in 0..<4 { s[c] += Double(rgba[i + c]) }; n += 1 } }
            return s.map { ($0 / n * 1000).rounded() / 1000 }
        }
    }

    func testT255Q7_StillImageStages() async throws {
        let dir = Self.evidence.appendingPathComponent("q7"), fx = dir.appendingPathComponent("fixtures"), planes = dir.appendingPathComponent("planes")
        for d in [fx, planes] { try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true) }
        let srgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)), p3 = try XCTUnwrap(CGColorSpace(name: CGColorSpace.displayP3))
        // Colour charts (1920×1080, opaque, background code 64).
        let chart = Canvas(1920, 1080, fill: [64, 64, 64, 255])
        for (k, p) in Self.colorPatches.enumerated() { let r = Self.patchRect(k); chart.rect(r.x, r.y, r.w, r.h, p.rgba) }
        // Straight-alpha chart: transparent background, alpha patches, a 300×300 opaque white square with a 1 px alpha-128 border and
        // a 512 px red alpha ramp (alpha = x/2 over 512 px, 64 px high).
        let alpha = Canvas(1920, 1080, fill: [0, 0, 0, 0])
        for (k, p) in Self.alphaPatches.enumerated() { let r = Self.patchRect(k); alpha.rect(r.x, r.y, r.w, r.h, p.rgba) }
        alpha.rect(1200, 560, 300, 300, [255, 255, 255, 255])
        for i in 0..<302 { for (x, y) in [(1199 + i, 559), (1199 + i, 860), (1199, 559 + i), (1500, 559 + i)] { alpha.set(x, y, [255, 255, 255, 128]) } }
        for x in 0..<512 { alpha.rect(60 + x, 900, 1, 64, [255, 0, 0, UInt8(x / 2)]) }
        let base = Canvas(1920, 1080, fill: [100, 150, 200, 255])
        // Geometry: background 200, 100×100 corner markers (TL red, TR green, BL blue, BR yellow), 2 px black frame.
        func geo(_ w: Int, _ h: Int) -> Canvas {
            let c = Canvas(w, h, fill: [200, 200, 200, 255])
            c.rect(0, 0, 100, 100, [255, 0, 0, 255]); c.rect(w - 100, 0, 100, 100, [0, 255, 0, 255])
            c.rect(0, h - 100, 100, 100, [0, 0, 255, 255]); c.rect(w - 100, h - 100, 100, 100, [255, 255, 0, 255])
            c.rect(w / 2 - 50, h / 2 - 50, 100, 100, [0, 0, 0, 255])
            return c
        }
        var files: [String: URL] = [:]
        func put(_ name: String, _ c: Canvas, _ space: CGColorSpace, alpha a: Bool, jpeg: Bool) throws {
            let u = fx.appendingPathComponent(name); try Self.write(try XCTUnwrap(c.image(space: space, alpha: a)), u, jpeg: jpeg); files[name] = u
        }
        try put("q7-srgb.jpg", chart, srgb, alpha: false, jpeg: true)
        try put("q7-srgb.png", chart, srgb, alpha: false, jpeg: false)
        try put("q7-p3.jpg", chart, p3, alpha: false, jpeg: true)
        try put("q7-p3.png", chart, p3, alpha: false, jpeg: false)
        try put("q7-alpha.png", alpha, srgb, alpha: true, jpeg: false)
        try put("q7-base.png", base, srgb, alpha: false, jpeg: false)
        try put("q7-land.png", geo(1600, 1000), srgb, alpha: false, jpeg: false)
        try put("q7-port.png", geo(900, 1600), srgb, alpha: false, jpeg: false)
        // Stage 1: independent ImageIO decode without colour conversion; stage 2: the product sRGB working image (decodedImage + the
        // planner's sRGB premultiplied draw, InternalImagePreview.swift).
        var decode: [String: Any] = [:]
        let chartRects = (0..<Self.colorPatches.count).map(Self.patchRect), alphaRects = (0..<Self.alphaPatches.count).map(Self.patchRect)
        var validated: [String: StillImageProjectModel.ValidatedImage] = [:]
        for (name, u) in files.sorted(by: { $0.key < $1.key }) {
            let v = try await StillImageProjectModel.ValidatedImage.inspect(u); validated[name] = v
            let rects = name.hasPrefix("q7-alpha") ? alphaRects : chartRects
            var e: [String: Any] = ["sha256": Self.sha(u), "bytes": (try? FileManager.default.attributesOfItem(atPath: u.path)[.size] as? Int) ?? -1,
                                    "profileDisposition": v.descriptor.profileDisposition, "profileName": v.descriptor.profileName.map { $0 as Any } ?? NSNull(),
                                    "width": v.descriptor.width, "height": v.descriptor.height, "alpha": v.descriptor.alphaCapability]
            if let r = Self.rawDecode(u) { e["rawLayout"] = r.layout; if r.w == 1920 && r.h == 1080 { e["rawPatchMeans"] = Self.interiorMeans(r.rgba, w: r.w, rects: rects) } }
            let im = try InternalImagePreview.decodedImage(at: u, descriptor: v.descriptor)
            if let c = CGContext(data: nil, width: im.width, height: im.height, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: srgb,
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let bytes = c.data {
                c.interpolationQuality = .none; c.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: im.height))
                let arr = Array(UnsafeBufferPointer(start: bytes.assumingMemoryBound(to: UInt8.self), count: im.width * im.height * 4))
                if im.width == 1920 && im.height == 1080 {
                    e["workingPatchMeans"] = Self.interiorMeans(arr, w: 1920, rects: rects)
                    if name == "q7-alpha.png" {
                        e["workingRampRow932"] = (0..<512).map { x in Array(arr[(932 * 1920 + 60 + x) * 4..<(932 * 1920 + 60 + x) * 4 + 4]).map(Int.init) }
                        e["workingBorderPixel"] = Array(arr[(700 * 1920 + 1199) * 4..<(700 * 1920 + 1199) * 4 + 4]).map(Int.init)
                    }
                }
            }
            decode[name] = e
        }
        // Timeline: 10-frame segments, measured frame = start + 5.
        var t = Timeline(), ids: [String: UUID] = [:]
        for name in files.keys.sorted() { let id = UUID(); ids[name] = id; t = try t.registeringImage(validated[name]!, id: id) }
        let upper = UUID(); t = try t.addingLane(.video, name: "alpha", id: upper, outward: true)
        let segs: [(String, String?, String?)] = [("srgbJPEG", "q7-srgb.jpg", nil), ("srgbPNG", "q7-srgb.png", nil), ("p3JPEG", "q7-p3.jpg", nil), ("p3PNG", "q7-p3.png", nil),
                                                  ("alphaOverBlack", nil, "q7-alpha.png"), ("alphaOverBase", "q7-base.png", "q7-alpha.png"),
                                                  ("landscape", "q7-land.png", nil), ("portrait", "q7-port.png", nil), ("landscapeTransform", "q7-land.png", nil)]
        for (k, s) in segs.enumerated() {
            if let b = s.1 { t = try t.placingImage(media: ids[b]!, at: k * 10, lane: Lane.videoID, length: 10) }
            if let a = s.2 { t = try t.placingImage(media: ids[a]!, at: k * 10, lane: upper, length: 10) }
        }
        let tclip = try XCTUnwrap(t.clips.first { $0.start == 80 && $0.lane == Lane.videoID })
        t = t.rebuilt(video: t.clips.map { $0.id == tclip.id ? $0.with(transform: .some(ClipTransform(scale: 0.5, x: 300, y: -100))) : $0 })
        XCTAssertTrue(t.isValid); XCTAssertEqual(t.durationFrames, 90)
        var urls: [UUID: URL] = [:]; for (n, id) in ids { urls[id] = files[n] }
        let previewPlan = try await InternalImagePreview.plan(t, media: [:], enabled: true, resolvedImages: urls, cache: InternalImagePreview.Cache())
        let exportPlan = try await InternalImagePreview.plan(t, media: [:], enabled: true, resolvedImages: urls)
        let out = dir.appendingPathComponent("q7-export.mp4")
        let eo = await ExportService.exportImages(t, media: [:], enabled: true, resolvedImages: urls, to: .fromSavePanel(out)) { _ in }
        XCTAssertEqual(eo, .completed(out))
        var stages: [[String: Any]] = []
        let attrs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]
        for (k, s) in segs.enumerated() {
            let f = k * 10 + 5
            var e: [String: Any] = ["segment": s.0, "frame": f]
            if let pb = try await V.tapFrame(previewPlan, frame: f, attributes: attrs) {
                e["preview"] = V.dumpPlanes(pb, to: planes.appendingPathComponent("\(s.0)-preview.yuv")); e["previewAttachments"] = V.attachmentRecord(pb)
            } else { e["preview"] = ["dumped": false, "reason": "no tap buffer"] as [String: Any] }
            if let pb = try await V.readerFrame(exportPlan.composition, composition: exportPlan.renderingVideoComposition, frame: f, settings: exportPlan.settings) {
                e["preEncode"] = V.dumpPlanes(pb, to: planes.appendingPathComponent("\(s.0)-preencode.yuv")); e["preEncodeAttachments"] = V.attachmentRecord(pb)
            } else { e["preEncode"] = ["dumped": false] as [String: Any] }
            if let pb = try await V.readerFrame(AVURLAsset(url: out), composition: nil, frame: f, settings: exportPlan.settings) {
                e["decoded"] = V.dumpPlanes(pb, to: planes.appendingPathComponent("\(s.0)-decoded.yuv"))
            } else { e["decoded"] = ["dumped": false] as [String: Any] }
            stages.append(e)
        }
        let a = AVURLAsset(url: out), vt = try await a.loadTracks(withMediaType: .video).first!
        let dur = try await vt.load(.timeRange).duration.seconds, fps = try await vt.load(.nominalFrameRate)
        let exportInfo: [String: Any] = ["file": out.lastPathComponent, "sha256": Self.sha(out), "durationSeconds": dur, "nominalFPS": fps]
        let cp: [[String: Any]] = Self.colorPatches.map { ["name": $0.name, "rgba": $0.rgba.map(Int.init)] as [String: Any] }
        let ap: [[String: Any]] = Self.alphaPatches.map { ["name": $0.name, "rgba": $0.rgba.map(Int.init)] as [String: Any] }
        Self.record("q7-stages", ["fixtures": decode, "segments": stages, "export": exportInfo,
                    "colorPatches": cp, "alphaPatches": ap,
                    "patchRects": chartRects.map { [$0.x, $0.y, $0.w, $0.h] }])
        XCTAssertTrue(stages.allSatisfy { ($0["preview"] as? [String: Any])?["dumped"] as? Bool == true && ($0["preEncode"] as? [String: Any])?["dumped"] as? Bool == true
                                           && ($0["decoded"] as? [String: Any])?["dumped"] as? Bool == true })
    }
}
