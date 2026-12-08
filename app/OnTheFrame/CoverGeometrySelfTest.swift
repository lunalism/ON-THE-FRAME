#if DEBUG
import AppKit
import AVFoundation
import CoreVideo
import OnTheFrameEngine

/// Task 245 (DEBUG only, investigation): edit-cover versus player picture on real media, RECORD only (no thresholds, no product change).
/// Launch: `open -n -W -a OnTheFrame.app <run folder> --args -OTFLayoutSuite <suite> -OTFLayoutReset [-OTFProductionPreviewP1] -OTFCoverGeometryProbe`
/// Every `<run folder>/sources/*.mp4` is loaded alone as one clip on the current preview path (P1 with the flag where eligible, else legacy).
/// For paused and playing Splits (store call, key routing not measured) it records:
/// - screen space: the stage canvas frame, the cover clip layer frame and the playerLayer's videoRect (view coordinates), backing scale;
/// - render space (1920×1080): the content offset between the stage snapshot (cover) and the item video output just before the Split
///   (normalized cross-correlation over a 256×256 centre region sampled every 2 px, integer shifts ±6), centre mean RGB of each;
/// - frame identity: which source sample (AVAssetImageGenerator, zero tolerance, k-2…k+2 around the cover's request time) the cover and the
///   output match best;
/// - cover show→release time and reason (stage events), player rate and output display times around the Split.
/// Writes only `<run folder>/covergeometry-result.json`, then quits without saving.
@MainActor
enum CoverGeometrySelfTest {
    struct Rect4: Codable { var x = 0.0, y = 0.0, w = 0.0, h = 0.0
        init(_ r: CGRect) { x = Double(r.minX); y = Double(r.minY); w = Double(r.width); h = Double(r.height) } }
    struct Candidate: Codable { var k = 0; var sourceTime = 0.0; var nccCoverAt0 = 0.0; var nccOutputBest = 0.0; var outputShift: [Int] = [] }
    struct Case: Codable {
        var media = "", path = "", state = "", installedPath = ""
        var requestFrame = 0, playheadAtSplit = 0
        var sourceFPS = 0.0, coverRequestSourceTime = 0.0, coverRequestSampleIndex = 0
        var viewBounds: Rect4?, backingScale = 0.0
        var canvasFrame: Rect4?, clipLayerFrameInView: Rect4?, playerVideoRect: Rect4?
        var outputBeforeDisplayTime: Double?, outputBeforeFrameAt30: Int?
        var coverShown = false
        var coverVsOutputBest: [Double]?      // dx, dy (output pixel = cover pixel + (dx, dy), render px, y down), ncc
        var coverVsOutputNCCAt0: Double?
        var coverMeanRGB: [Double]?, outputMeanRGB: [Double]?
        var candidates: [Candidate] = []
        var coverBestK: Int?, outputBestK: Int?
        var showToReleaseMs: Double?, releaseReason: String?
        var rateBefore: Float = 0, rateAfterRelease: Float = 0
        var outputDisplayTimesAfterRelease: [Double] = []
        var notes: [String] = []
    }
    struct Report: Codable { var schema = "covergeometry-v1"; var arguments: [String] = []; var setup: [String] = []; var cases: [Case] = [] }
    final class OutputBox { var outputs: [ObjectIdentifier: AVPlayerItemVideoOutput] = [:] }
    static var report = Report()
    static let W = 1920, H = 1080

    static func run(folder: URL) async {
        report.arguments = Array(CommandLine.arguments.dropFirst())
        let s = ProjectStore.shared
        let box = OutputBox()
        s.itemCreatedHookForTest = { [box] item, _ in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            item.add(o); box.outputs[ObjectIdentifier(item)] = o
        }
        NSApp.activate()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let w = s.editorWindow, let host = s.previewHost else { report.setup.append("no editor window / preview host"); return finish(folder) }
        w.makeKeyAndOrderFront(nil)
        let src = folder.appendingPathComponent("sources")
        let files = ((try? FileManager.default.contentsOfDirectory(at: src, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension.lowercased() == "mp4" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        report.setup.append("P1 flag \(ProjectStore.productionPreviewP1Enabled); media \(files.map(\.lastPathComponent))")
        for u in files {
            guard let a = try? await MediaProbe.inspect(u) else { report.setup.append("\(u.lastPathComponent): probe failed"); continue }
            let fd = await sampleDuration(u)
            let last = max(0, a.frameCount - 90)
            for f in [450, 3000, 6000].map({ min($0, last) }) {
                report.cases.append(await paused(s, host, box, a, fd: fd, frame: f))
            }
            for f in [1500, 4500].map({ min($0, last) }) {
                report.cases.append(await playing(s, host, box, a, fd: fd, startFrame: f))
            }
        }
        finish(folder)
    }

    // MARK: cases
    static func load(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset) async -> Bool {
        if s.isPlaying { s.pause() }
        s.resetProject()
        s.assetCache[a.url.standardizedFileURL.path] = a
        // owner media carries sound: video + linked sound clip on the default lanes (as an import places it)
        guard let t = try? Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: a.hasAudio ? Lane.audioID : nil, clipID: UUID()) else { return false }
        s.loadTimelineForTest(t)
        return await LaneSelfTest.waitUntil(15) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay && host.playerLayer.isReadyForDisplay }
    }
    static func settled(_ s: ProjectStore, _ host: PlayerNSView) async {
        _ = await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && !host.isShowingStill && host.playerLayer.isReadyForDisplay }
        try? await Task.sleep(nanoseconds: 300_000_000)
    }
    static func output(_ s: ProjectStore, _ box: OutputBox) -> (CVPixelBuffer?, CMTime) {
        guard let item = s.player.currentItem, let o = box.outputs[ObjectIdentifier(item)] else { return (nil, .invalid) }
        var disp = CMTime.invalid
        let pb = o.copyPixelBuffer(forItemTime: s.player.currentTime(), itemTimeForDisplay: &disp)
        return (pb, disp)
    }
    static func base(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset, fd: CMTime, state: String) -> Case {
        var c = Case(); c.media = a.url.lastPathComponent; c.state = state
        c.path = ProjectStore.productionPreviewP1Enabled ? "P1-flag" : "legacy(no flag)"
        c.installedPath = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
        c.sourceFPS = fd.seconds > 0 ? 1 / fd.seconds : 0
        c.viewBounds = Rect4(host.bounds); c.backingScale = Double(host.window?.backingScaleFactor ?? 0)
        return c
    }
    /// Split now and capture the cover while it is up; then wait for its release.
    static func splitAndCapture(_ s: ProjectStore, _ host: PlayerNSView, _ c: inout Case) async -> CGImage? {
        let mark = host.stillEventsForTest.count
        if let id = s.timeline.clips.first?.id { s.select(id) }
        c.playheadAtSplit = s.playhead
        s.splitAtPlayhead()
        var snap: CGImage?
        let end = DispatchTime.now().uptimeNanoseconds + 500_000_000
        while DispatchTime.now().uptimeNanoseconds < end {
            if host.isShowingStill {
                snap = host.stageSnapshot()
                c.canvasFrame = Rect4(host.canvas.frame)
                if let l = host.canvas.sublayers?.first, let root = host.layer { c.clipLayerFrameInView = Rect4(root.convert(l.bounds, from: l)) }
                c.playerVideoRect = Rect4(host.playerLayer.videoRect)
                break
            }
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
        c.coverShown = snap != nil
        _ = await LaneSelfTest.waitUntil(3) { !host.isShowingStill }
        let ev = host.stillEventsForTest.dropFirst(mark)
        if let show = ev.first(where: { $0.kind == "show" }), let rel = ev.first(where: { $0.kind.hasPrefix("release:") && $0.t >= show.t }) {
            c.showToReleaseMs = Double(rel.t - show.t) / 1e6; c.releaseReason = String(rel.kind.dropFirst("release:".count))
        }
        c.playerVideoRect = c.playerVideoRect ?? Rect4(host.playerLayer.videoRect)
        return snap
    }
    static func paused(_ s: ProjectStore, _ host: PlayerNSView, _ box: OutputBox, _ a: MediaAsset, fd: CMTime, frame: Int) async -> Case {
        var c = base(s, host, a, fd: fd, state: "paused")
        c.requestFrame = frame
        guard await load(s, host, a) else { c.notes.append("load not ready"); return c }
        c.installedPath = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
        s.seek(to: frame); await settled(s, host)
        let (pb, disp) = output(s, box)
        c.outputBeforeDisplayTime = disp.isValid ? disp.seconds : nil
        c.outputBeforeFrameAt30 = disp.isValid ? Int((disp.seconds * 30).rounded(.down)) : nil
        c.rateBefore = s.player.rate
        let snap = await splitAndCapture(s, host, &c)
        await settled(s, host)
        c.rateAfterRelease = s.player.rate
        await analyse(&c, a, fd: fd, cover: snap, output: pb, frame: c.playheadAtSplit)
        return c
    }
    static func playing(_ s: ProjectStore, _ host: PlayerNSView, _ box: OutputBox, _ a: MediaAsset, fd: CMTime, startFrame: Int) async -> Case {
        var c = base(s, host, a, fd: fd, state: "playing")
        guard await load(s, host, a) else { c.notes.append("load not ready"); return c }
        c.installedPath = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
        s.seek(to: startFrame); await settled(s, host)
        s.play()
        _ = await LaneSelfTest.waitUntil(3) { s.isPlaying && s.player.timeControlStatus == .playing && s.player.rate > 0 }
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let (pb, disp) = output(s, box)
        c.outputBeforeDisplayTime = disp.isValid ? disp.seconds : nil
        c.outputBeforeFrameAt30 = disp.isValid ? Int((disp.seconds * 30).rounded(.down)) : nil
        c.rateBefore = s.player.rate
        let snap = await splitAndCapture(s, host, &c)
        c.requestFrame = c.playheadAtSplit
        for _ in 0..<10 {
            let (_, d) = output(s, box)
            if d.isValid { c.outputDisplayTimesAfterRelease.append(d.seconds) }
            try? await Task.sleep(nanoseconds: 33_000_000)
        }
        c.rateAfterRelease = s.player.rate
        if s.isPlaying { s.pause() }
        await analyse(&c, a, fd: fd, cover: snap, output: pb, frame: c.playheadAtSplit)
        return c
    }

    // MARK: analysis (after the timing-sensitive part)
    static func analyse(_ c: inout Case, _ a: MediaAsset, fd: CMTime, cover: CGImage?, output pb: CVPixelBuffer?, frame: Int) async {
        let coverL = cover.flatMap { luma($0) }, outL = pb.flatMap { luma($0) }
        if cover == nil { c.notes.append("cover not captured") }
        if pb == nil { c.notes.append("output frame before Split not available") }
        let centre = contentCentre(a)
        if let cl = coverL, let ol = outL {
            let b = bestShift(cl, ol, centre: centre)
            c.coverVsOutputBest = [Double(b.dx), Double(b.dy), b.ncc]; c.coverVsOutputNCCAt0 = b.ncc0
        }
        c.coverMeanRGB = cover.flatMap { meanRGB($0, centre) }
        c.outputMeanRGB = pb.flatMap { meanRGB($0, centre) }
        // frame identity: candidates around the cover's request time (source start + frame/30, as InteractivePreview.decode)
        guard fd.seconds > 0, let asset = Optional(AVURLAsset(url: a.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])),
              let track = try? await asset.loadTracks(withMediaType: .video).first, let vr = try? await track.load(.timeRange) else { return }
        let req = frame >= 0 ? Double(frame) / 30.0 : 0
        c.coverRequestSourceTime = vr.start.seconds + req
        let k0 = Int((req / fd.seconds).rounded(.down)); c.coverRequestSampleIndex = k0
        let g = AVAssetImageGenerator(asset: asset)
        g.appliesPreferredTrackTransform = false
        g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
        var bestC: (Int, Double)?, bestO: (Int, Double)?
        for k in (k0 - 2)...(k0 + 2) where k >= 0 {
            let t = vr.start + CMTimeMultiplyByFloat64(fd, multiplier: Double(k) + 0.5)
            guard let img = try? await g.image(at: t).image, let rendered = renderLikeStage(img, a), let rl = luma(rendered) else { continue }
            var cand = Candidate(); cand.k = k; cand.sourceTime = t.seconds
            if let cl = coverL { cand.nccCoverAt0 = ncc(cl, rl, centre: centre, dx: 0, dy: 0) }
            if let ol = outL { let b = bestShift(rl, ol, centre: centre); cand.nccOutputBest = b.ncc; cand.outputShift = [b.dx, b.dy] }
            c.candidates.append(cand)
            if coverL != nil, bestC == nil || cand.nccCoverAt0 > bestC!.1 { bestC = (k, cand.nccCoverAt0) }
            if outL != nil, bestO == nil || cand.nccOutputBest > bestO!.1 { bestO = (k, cand.nccOutputBest) }
        }
        c.coverBestK = bestC?.0; c.outputBestK = bestO?.0
    }
    static func sampleDuration(_ u: URL) async -> CMTime {
        let asset = AVURLAsset(url: u)
        guard let t = try? await asset.loadTracks(withMediaType: .video).first else { return .invalid }
        if let m = try? await t.load(.minFrameDuration), m.isValid, m.seconds > 0 { return m }
        if let r = try? await t.load(.nominalFrameRate), r > 0 { return CMTime(seconds: 1 / Double(r), preferredTimescale: 600_000) }
        return .invalid
    }
    /// Source image drawn into the 1920×1080 render space with the same transform as PlayerNSView.showStage (y up, flipIn·layerTransform·flipOut).
    static func renderLikeStage(_ img: CGImage, _ a: MediaAsset) -> CGImage? {
        guard let ctx = context() else { return nil }
        ctx.setFillColor(CGColor(gray: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let size = a.naturalSize
        let flipIn = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: size.height)
        let flipOut = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: CGFloat(H))
        ctx.concatenate(flipIn.concatenating(CompositionPlanner.layerTransform(a, .identity, render: CGSize(width: W, height: H))).concatenating(flipOut))
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(origin: .zero, size: size))
        return ctx.makeImage()
    }
    static func context() -> CGContext? {
        CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }
    /// Luma (Rec.709 weights on the stored 8-bit values; for correlation only) of a 1920×1080 image or BGRA buffer, row 0 = top.
    static func luma(_ img: CGImage) -> [Float]? {
        guard img.width == W, img.height == H, let ctx = context() else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        guard let d = ctx.data else { return nil }
        return lumaBGRA(d.assumingMemoryBound(to: UInt8.self), bytesPerRow: W * 4)
    }
    static func luma(_ pb: CVPixelBuffer) -> [Float]? {
        guard CVPixelBufferGetWidth(pb) == W, CVPixelBufferGetHeight(pb) == H, CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_32BGRA else { return nil }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        return lumaBGRA(base.assumingMemoryBound(to: UInt8.self), bytesPerRow: CVPixelBufferGetBytesPerRow(pb))
    }
    static func lumaBGRA(_ p: UnsafePointer<UInt8>, bytesPerRow: Int) -> [Float] {
        var out = [Float](repeating: 0, count: W * H)
        out.withUnsafeMutableBufferPointer { o in
            for y in 0..<H { let row = p + y * bytesPerRow
                for x in 0..<W { let q = row + x * 4; o[y * W + x] = 0.0722 * Float(q[0]) + 0.7152 * Float(q[1]) + 0.2126 * Float(q[2]) } }
        }
        return out
    }
    static func meanRGB(_ img: CGImage, _ c: (x: Int, y: Int)) -> [Double]? {
        guard img.width == W, img.height == H, let ctx = context() else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        guard let d = ctx.data else { return nil }
        return mean(d.assumingMemoryBound(to: UInt8.self), bytesPerRow: W * 4, c)
    }
    static func meanRGB(_ pb: CVPixelBuffer, _ c: (x: Int, y: Int)) -> [Double]? {
        guard CVPixelBufferGetWidth(pb) == W, CVPixelBufferGetHeight(pb) == H, CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_32BGRA else { return nil }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        return mean(base.assumingMemoryBound(to: UInt8.self), bytesPerRow: CVPixelBufferGetBytesPerRow(pb), c)
    }
    static func mean(_ p: UnsafePointer<UInt8>, bytesPerRow: Int, _ c: (x: Int, y: Int)) -> [Double] {
        var s = [0.0, 0.0, 0.0]; var n = 0.0
        for y in (c.y - 100)..<(c.y + 100) { for x in (c.x - 100)..<(c.x + 100) { let q = p + y * bytesPerRow + x * 4
            s[0] += Double(q[2]); s[1] += Double(q[1]); s[2] += Double(q[0]); n += 1 } }
        return s.map { ($0 / n * 100).rounded() / 100 }
    }
    /// Centre of the clip's picture in render space (row 0 = top), for the measurement region.
    static func contentCentre(_ a: MediaAsset) -> (x: Int, y: Int) {
        let r = CompositionPlanner.displayRect(a, .identity, render: CGSize(width: W, height: H))
        return (x: min(max(Int(r.midX), 140), W - 140), y: min(max(Int(r.midY), 140), H - 140))
    }
    static let half = 128, step = 2, maxShift = 6
    /// Normalized cross-correlation of a (region around centre) with b shifted by (dx, dy): b(x + dx, y + dy) against a(x, y).
    static func ncc(_ a: [Float], _ b: [Float], centre c: (x: Int, y: Int), dx: Int, dy: Int) -> Double {
        a.withUnsafeBufferPointer { pa in b.withUnsafeBufferPointer { pb in
            var sa = 0.0, sb = 0.0, saa = 0.0, sbb = 0.0, sab = 0.0, n = 0.0
            var y = c.y - half
            while y < c.y + half { var x = c.x - half
                while x < c.x + half { let va = Double(pa[y * W + x]), vb = Double(pb[(y + dy) * W + (x + dx)])
                    sa += va; sb += vb; saa += va * va; sbb += vb * vb; sab += va * vb; n += 1; x += step }
                y += step }
            let cov = sab - sa * sb / n, va = saa - sa * sa / n, vb = sbb - sb * sb / n
            return va > 0 && vb > 0 ? cov / (va * vb).squareRoot() : 0
        } }
    }
    static func bestShift(_ a: [Float], _ b: [Float], centre: (x: Int, y: Int)) -> (dx: Int, dy: Int, ncc: Double, ncc0: Double) {
        var best = (0, 0, -2.0); var at0 = 0.0
        for dy in -maxShift...maxShift { for dx in -maxShift...maxShift {
            let v = ncc(a, b, centre: centre, dx: dx, dy: dy)
            if dx == 0 && dy == 0 { at0 = v }
            if v > best.2 { best = (dx, dy, v) } } }
        return (best.0, best.1, (best.2 * 1e5).rounded() / 1e5, (at0 * 1e5).rounded() / 1e5)
    }
    static func finish(_ folder: URL) {
        ProjectStore.shared.itemCreatedHookForTest = nil
        if ProjectStore.shared.isPlaying { ProjectStore.shared.pause() }
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(report) { try? d.write(to: folder.appendingPathComponent("covergeometry-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}
#endif
