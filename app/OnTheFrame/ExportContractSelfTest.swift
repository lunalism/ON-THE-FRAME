#if DEBUG
import AppKit
import AVFoundation
@testable import OnTheFrameEngine

/// Task 250 (Export integration foundation, DEBUG only). Two parts, one launch: `-OTFExportContractTest` with a folder argument.
///
/// A. Shared composition contract (PASS/FAIL). Preview and Export each build their own `PlannedComposition` with
///    `CompositionPlanner.plan` (Preview: `timelineChanged`, or the kept item after a render-equivalent edit; Export: `beginExport`
///    re-plans). This checks that, for the same edited project, what the INSTALLED preview item represents (its asset, video
///    composition and audio mix) resolves to the same thing as the plan Export would build now, frame by frame:
///    for each probe frame k the visible layer stack (top first) as (source file, source time, transform, opacity), whether the
///    frame is a gap, every audible audio segment as (source file, source time, volume), plus duration, render size, frame
///    duration and the subtitle list. Track IDs are not compared (each plan numbers its own tracks). This is a semantic contract
///    on the plan; it is not pixel evidence and does not cover display color management or subtitle blending (those differ by design).
///
/// B. Source-fidelity stage probe (RECORD; no tolerance is approved for R-51/D-052, so no PASS verdict is given for color).
///    Independent reference: the task 117 I_PCM fixtures SD709.mp4 / SD601.mp4 (640×480, 30 frames, every macroblock I_PCM;
///    reference codes from the generator table, the same RGB colors encoded with each matrix). Stages compared to that table:
///    decoded source → Preview item video output (built-in compositor, before display) → pre-encode export frame (the subtitle
///    export path's reader configuration: 420v + 709 tag) → decoded exported file for BOTH production encoders (export session
///    without subtitles; AVAssetWriter path with one subtitle). Each stage records per-patch interior means and the difference
///    to (a) the source's own codes (pass-through) and (b) the intended color expressed in BT.709 codes (the SD709 table).
///    Frame timing is checked (PASS/FAIL): the fixture's luma bit cells carry source ID and source frame number.
/// <folder>/sources: otf-TA.mp4, otf-TB.mp4, plate-red-640x480.mp4, SD709.mp4, SD601.mp4 (clones; read only).
/// Output: <folder>/export-contract-result.json (checks), <folder>/export-contract-evidence.json (records), <folder>/out/*.mp4.
@MainActor
enum ExportContractSelfTest {
    typealias Check = LaneSelfTest.Check
    typealias Planes = CompositorPilotSelfTest.Planes

    @MainActor final class Report {
        let folder: URL
        var checks: [Check] = [], evidence: [String: String] = [:]
        init(folder: URL) { self.folder = folder }
        func check(_ name: String, _ pass: Bool, _ detail: String = "") { checks.append(Check(name: name, pass: pass, detail: detail)) }
        func note(_ key: String, _ value: String) { evidence[key] = value }
        func finish() {
            let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let d = try? enc.encode(checks) { try? d.write(to: folder.appendingPathComponent("export-contract-result.json")) }
            if let d = try? enc.encode(evidence) { try? d.write(to: folder.appendingPathComponent("export-contract-evidence.json")) }
            ProjectStore.shared.itemCreatedHookForTest = nil
            ProjectStore.shared.discardConfirmedForTest()
            NSApp.terminate(nil)
        }
    }
    @MainActor final class Box { var output: AVPlayerItemVideoOutput? }

    static func run(folder: URL) async {
        let s = ProjectStore.shared, report = Report(folder: folder), box = Box()
        s.itemCreatedHookForTest = { item, _ in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(o); box.output = o
        }
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let window = s.editorWindow else { report.check("setup.window", false); report.finish(); return }
        NSApp.activate(); window.makeKeyAndOrderFront(nil)
        report.check("setup.p1Off", !ProjectStore.productionPreviewP1Enabled, "production preview path (P1 flag off)")
        let names = ["otf-TA.mp4", "otf-TB.mp4", "plate-red-640x480.mp4", "SD709.mp4", "SD601.mp4"]
        let src = folder.appendingPathComponent("sources")
        s.importFiles(names.map { src.appendingPathComponent($0) })
        let imported = await LaneSelfTest.waitUntil(90) { s.importing == 0 && s.assets.count == names.count }
        func asset(_ n: String) -> MediaAsset? { s.assets.first { $0.url.lastPathComponent == n } }
        report.check("setup.import", imported && names.allSatisfy { asset($0) != nil },
                     s.assets.map { "\($0.name) \(Int($0.naturalSize.width))x\(Int($0.naturalSize.height)) frames \($0.frameCount) audio \($0.hasAudio)" }.joined(separator: "; "))
        guard let ta = asset("otf-TA.mp4"), let tb = asset("otf-TB.mp4"), let red = asset("plate-red-640x480.mp4") else { report.finish(); return }
        // Captured now: loading a scenario timeline replaces the store's asset list with that timeline's media (T250 contract-a1:
        // looking the fidelity sources up after the contract scenarios found nothing).
        let fidelitySources = [("SD709.mp4", 226), ("SD601.mp4", 225)].map { (name: $0.0, id: $0.1, asset: asset($0.0)) }
        do { try await contractScenarios(report, s: s, box: box, ta: ta, tb: tb, red: red) }
        catch { report.check("contract.execution", false, "\(error)") }
        for (name, id, captured) in fidelitySources {
            guard let a = captured else { report.check("fidelity.\(name).import", false, "not imported"); continue }
            do { try await fidelity(report, s: s, box: box, asset: a, sourceID: id) }
            catch { report.check("fidelity.\(name).execution", false, "\(error)") }
        }
        report.finish()
    }

    // MARK: A. Shared composition contract

    struct Layer: Equatable, CustomStringConvertible {
        let source: String, sourceTime: String, transform: String, opacity: String
        var description: String { "\(source)@\(sourceTime) T[\(transform)] o\(opacity)" }
    }
    struct Resolution: Equatable, CustomStringConvertible {
        var instruction = true, layers: [Layer] = [], audio: [String] = []
        var description: String { (instruction ? "" : "NO-INSTRUCTION ") + "V[\(layers.map(\.description).joined(separator: " | "))] A[\(audio.joined(separator: " | "))]" }
    }
    static func fmt(_ x: Double) -> String { String(format: "%.6f", x) }
    static func sourceTime(_ seg: AVCompositionTrackSegment, _ t: CMTime) -> Double {
        let m = seg.timeMapping, rate = m.target.duration.seconds > 0 ? m.source.duration.seconds / m.target.duration.seconds : 1
        return m.source.start.seconds + (t - m.target.start).seconds * rate
    }
    /// What composition + video composition + audio mix show and play at timeline frame k.
    static func resolve(composition: AVComposition, video: AVVideoComposition?, mix: AVAudioMix?, frame k: Int) -> Resolution {
        let t = CMTime(value: CMTimeValue(k), timescale: 30)
        var r = Resolution()
        if let video {
            let inst = video.instructions.first { CMTimeRangeContainsTime($0.timeRange, time: t) } as? AVVideoCompositionInstruction
            if let inst {
                for li in inst.layerInstructions {
                    guard let track = composition.tracks.first(where: { $0.trackID == li.trackID }), let seg = track.segment(forTrackTime: t), !seg.isEmpty else {
                        r.layers.append(Layer(source: "empty", sourceTime: "-", transform: "-", opacity: "-")); continue
                    }
                    var a = CGAffineTransform.identity, b = CGAffineTransform.identity, tr = CMTimeRange.zero
                    _ = li.getTransformRamp(for: t, start: &a, end: &b, timeRange: &tr)
                    var o0: Float = 1, o1: Float = 1, otr = CMTimeRange.zero
                    _ = li.getOpacityRamp(for: t, startOpacity: &o0, endOpacity: &o1, timeRange: &otr)
                    let ts = [a.a, a.b, a.c, a.d, a.tx, a.ty].map { String(format: "%.4f", $0) }.joined(separator: ",")
                    r.layers.append(Layer(source: seg.sourceURL?.lastPathComponent ?? "?", sourceTime: fmt(sourceTime(seg, t)), transform: ts, opacity: String(format: "%.4f", o0)))
                }
            } else { r.instruction = false }
        }
        for track in composition.tracks where track.mediaType == .audio {
            guard let seg = track.segment(forTrackTime: t), !seg.isEmpty else { continue }
            var v0: Float = 1, v1: Float = 1, vr = CMTimeRange.zero
            var vol = 1.0
            if let p = mix?.inputParameters.first(where: { $0.trackID == track.trackID }), p.getVolumeRamp(for: t, startVolume: &v0, endVolume: &v1, timeRange: &vr) {
                let f = vr.duration.seconds > 0 ? (t - vr.start).seconds / vr.duration.seconds : 0
                vol = Double(v0) + (Double(v1) - Double(v0)) * f
            }
            r.audio.append("\(seg.sourceURL?.lastPathComponent ?? "?")@\(fmt(sourceTime(seg, t))) v\(String(format: "%.4f", vol))")
        }
        r.audio.sort()
        return r
    }

    static func waitPreview(_ s: ProjectStore, _ box: Box) async -> Bool {
        await LaneSelfTest.waitUntil(20) { s.appliedGeneration == s.generation && s.currentPlan != nil && s.player.currentItem?.status == .readyToPlay && box.output != nil }
    }

    /// Compares the installed preview item with the plan Export would build now (same call as `beginExport`).
    static func compare(_ name: String, _ report: Report, s: ProjectStore, frames: [Int]) async throws {
        guard let item = s.player.currentItem, let comp = item.asset as? AVComposition, let installed = s.currentPlan else {
            report.check("\(name).installed", false, "no installed preview item/plan"); return
        }
        report.check("\(name).installedIsCurrentPlan", comp === installed.composition, "item asset is the installed plan's composition")
        let export = try await CompositionPlanner.plan(s.timeline, media: s.mediaByID, settings: s.settings)
        // task 251: the item renders with the installed plan's rendering composition (ProductFrameCompositor); frames are resolved on the
        // plans' structural built-in descriptions, which the rendering instructions mirror one for one.
        let ivc = item.videoComposition, evc = export.renderingVideoComposition
        func cls(_ v: AVVideoComposition?) -> String { v.map { $0.customVideoCompositorClass.map { String(reflecting: $0) } ?? "builtin" } ?? "none" }
        let renderingOK = cls(ivc) == cls(installed.renderingVideoComposition) && cls(ivc) == cls(evc) && installed.colorRoute == export.colorRoute
            && ivc?.instructions.count == installed.renderingVideoComposition.instructions.count
            && installed.renderingVideoComposition.instructions.count == installed.videoComposition.instructions.count
        report.check("\(name).renderingComposition", renderingOK,
                     "item \(cls(ivc)) installed \(cls(installed.renderingVideoComposition)) export \(cls(evc)) route \(installed.colorRoute)/\(export.colorRoute) instructions \(ivc?.instructions.count ?? -1)/\(installed.renderingVideoComposition.instructions.count)/\(installed.videoComposition.instructions.count)")
        let geometryOK = ivc.map { $0.renderSize == evc.renderSize && $0.frameDuration == evc.frameDuration } ?? false
        report.check("\(name).durationAndGeometry", installed.durationFrames == export.durationFrames && geometryOK
                     && CMTimeCompare(comp.duration, export.composition.duration) == 0 && installed.hasVideo == export.hasVideo && installed.hasAudio == export.hasAudio,
                     "frames \(installed.durationFrames)/\(export.durationFrames) render \(String(describing: ivc?.renderSize))/\(evc.renderSize) fd \(String(describing: ivc?.frameDuration.seconds))/\(evc.frameDuration.seconds) dur \(comp.duration.seconds)/\(export.composition.duration.seconds)")
        report.check("\(name).subtitles", installed.subtitles == export.subtitles,
                     "installed \(installed.subtitles.count) export \(export.subtitles.count)")
        var bad: [String] = [], table: [String] = []
        for k in frames {
            let p = resolve(composition: comp, video: installed.videoComposition, mix: item.audioMix, frame: k)
            let e = resolve(composition: export.composition, video: export.videoComposition, mix: export.audioMix, frame: k)
            table.append("f\(k): \(e)")
            if p != e { bad.append("f\(k) preview \(p) ≠ export \(e)") }
        }
        report.check("\(name).framesResolveIdentically", bad.isEmpty, bad.isEmpty ? "\(frames.count) frames" : bad.joined(separator: " ;; "))
        report.note("\(name).resolution", table.joined(separator: "\n"))
    }

    static func contractScenarios(_ report: Report, s: ProjectStore, box: Box, ta: MediaAsset, tb: MediaAsset, red: MediaAsset) async throws {
        // C1 gaps and timeline end: TA [0, n), gap, TB later.
        let taV = UUID(), taA = UUID(), tbV = UUID()
        let gapStart = ta.frameCount, tbStart = ta.frameCount + 60
        var t = try Timeline().registering(ta).registering(tb)
            .placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: ta.hasAudio ? Lane.audioID : nil, clipID: taV, audioClipID: taA)
        t = try t.placing(media: tb.id, at: tbStart, videoLane: Lane.videoID, audioLane: tb.hasAudio ? Lane.audioID : nil, clipID: tbV)
        s.loadTimelineForTest(t)
        report.check("C1.previewReady", await waitPreview(s, box))
        let end = s.timeline.durationFrames
        let c1Frames = [0, 1, 59, gapStart - 1, gapStart, gapStart + 30, tbStart - 1, tbStart, tbStart + 1, end - 1]
        try await compare("C1-gaps-end", report, s: s, frames: c1Frames)

        // C2 render-equivalent Split keeps the preview item (R-52): the kept plan must still resolve like a fresh export plan.
        let keptBefore = s.renderEquivalentEditsForTest
        let gBefore = s.generation
        _ = s.commit({ try $0.splitting(clip: taV, atFrame: 60) }, focus: nil)
        try await Task.sleep(nanoseconds: 800_000_000)
        report.check("C2.splitKeptItem", s.generation == gBefore && s.renderEquivalentEditsForTest == keptBefore + 1,
                     "generation \(gBefore)->\(s.generation) kept edits \(keptBefore)->\(s.renderEquivalentEditsForTest)")
        try await compare("C2-split-kept", report, s: s, frames: [58, 59, 60, 61, gapStart - 1, end - 1])
        s.undo(); try await Task.sleep(nanoseconds: 800_000_000); _ = await waitPreview(s, box)
        try await compare("C2-split-undo", report, s: s, frames: [59, 60, 61])
        s.redo(); try await Task.sleep(nanoseconds: 800_000_000); _ = await waitPreview(s, box)
        try await compare("C2-split-redo", report, s: s, frames: [59, 60, 61])

        // C3 layering + Transform: red plate on a new top video lane over TA, scaled and moved.
        let v2 = UUID(), redID = UUID()
        var t3 = try Timeline().registering(ta).registering(red).addingLane(.video, name: "V2", id: v2, outward: true)
        t3 = try t3.placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: ta.hasAudio ? Lane.audioID : nil)
        var redAudioLane: UUID? = nil
        if red.hasAudio { let a2 = UUID(); t3 = try t3.addingLane(.audio, name: "A2", id: a2); redAudioLane = a2 }
        t3 = try t3.placing(media: red.id, at: 20, videoLane: v2, audioLane: redAudioLane, clipID: redID)
        t3 = try t3.settingTransform(clip: redID, ClipTransform(scale: 0.5, x: 300, y: -120))
        s.loadTimelineForTest(t3)
        report.check("C3.previewReady", await waitPreview(s, box))
        let redEnd = 20 + red.frameCount
        try await compare("C3-layers-transform", report, s: s, frames: [0, 19, 20, 21, redEnd - 1, redEnd, s.timeline.durationFrames - 1])

        // C4 audio volume and fade on the linked sound of TA.
        if ta.hasAudio {
            let base4 = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID, clipID: taV, audioClipID: taA)
            let t4 = (try? base4.settingClipAudio(clip: taA, volumePercent: 50, fadeInFrames: 15, fadeOutFrames: 10))
                ?? (try? base4.settingClipAudio(clip: taV, volumePercent: 50, fadeInFrames: 15, fadeOutFrames: 10))
            report.check("C4.volumeEditApplied", t4 != nil, "settingClipAudio on the linked sound")
            s.loadTimelineForTest(t4 ?? base4)
            report.check("C4.previewReady", await waitPreview(s, box))
            let e4 = s.timeline.durationFrames
            try await compare("C4-volume-fade", report, s: s, frames: [0, 7, 14, 15, 30, e4 - 10, e4 - 5, e4 - 1])
        } else { report.note("C4", "NOT_APPLICABLE: otf-TA has no audio") }

        // C5 subtitles: the plan carries the same subtitle list (drawing differs by design: CALayer vs 4:2:0 blend).
        let sub = UUID()
        var t5 = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: ta.hasAudio ? Lane.audioID : nil)
        t5 = try t5.addingLane(.subtitle, name: "S", id: sub, outward: true).addingSubtitle(lane: sub, at: 30, length: 15, text: "ON THE FRAME", id: UUID())
        s.loadTimelineForTest(t5)
        report.check("C5.previewReady", await waitPreview(s, box))
        try await compare("C5-subtitles", report, s: s, frames: [29, 30, 44, 45])
    }

    // MARK: B. Source-fidelity stage probe (RECORD)

    /// task 116B reference table (gen_ipcm.py, reference.json): same RGB colors, 8-bit video-range codes per matrix.
    static let codes601: [Int: (Int, Int, Int)] = [0: (16, 128, 128), 5: (125, 128, 128), 10: (235, 128, 128), 11: (65, 100, 212), 12: (112, 72, 58),
                                                   13: (35, 212, 114), 14: (131, 156, 44), 15: (84, 184, 198), 16: (161, 44, 142)]
    static let codes709: [Int: (Int, Int, Int)] = [0: (16, 128, 128), 5: (125, 128, 128), 10: (235, 128, 128), 11: (51, 109, 212), 12: (133, 63, 52),
                                                   13: (28, 212, 120), 14: (145, 147, 44), 15: (63, 193, 204), 16: (168, 44, 136)]
    /// patch rectangle in the 640×480 source (ParityFixtures.patchRect geometry, as in the generator)
    static func patchRect(_ i: Int) -> CGRect {
        let c = i % 6, r = i / 6
        return CGRect(x: ((240.0 + 240 * Double(c)) / 1920 * 640).rounded(), y: ((320.0 + 180 * Double(r)) / 1080 * 480).rounded(),
                      width: (160.0 / 1920 * 640).rounded(), height: (140.0 / 1080 * 480).rounded())
    }
    /// bit cell centres (source coordinates): 8 source-ID bits on row 100, 16 frame bits on row 170 (1080-scale rows)
    static func cellCentre(bit b: Int, row: Double) -> CGPoint {
        CGPoint(x: ((40.0 + Double(b) * 56) / 1920 * 640).rounded() + (48.0 / 1920 * 640).rounded() / 2,
                y: (row / 1080 * 480).rounded() + (48.0 / 1080 * 480).rounded() / 2)
    }
    struct Mapping { let scale: Double, ox: Double, oy: Double
        func point(_ p: CGPoint) -> (Int, Int) { (Int((ox + p.x * scale).rounded(.down)), Int((oy + p.y * scale).rounded(.down))) }
        func rect(_ r: CGRect) -> CGRect { CGRect(x: ox + r.minX * scale, y: oy + r.minY * scale, width: r.width * scale, height: r.height * scale) } }
    static let native = Mapping(scale: 1, ox: 0, oy: 0)
    /// aspect fit of 640×480 into 1920×1080: ×2.25, pillar-box 240 pt on each side
    static let fitted = Mapping(scale: 2.25, ox: 240, oy: 0)

    static func patchMean(_ p: Planes, _ r: CGRect) -> (Double, Double, Double) {
        var sy = 0.0, scb = 0.0, scr = 0.0, n = 0.0
        let x0 = Int(r.minX + r.width * 0.3), x1 = Int(r.maxX - r.width * 0.3), y0 = Int(r.minY + r.height * 0.3), y1 = Int(r.maxY - r.height * 0.3)
        for y in stride(from: y0, to: y1, by: 2) { for x in stride(from: x0, to: x1, by: 2) where x < p.w && y < p.h {
            sy += Double(p.luma(x, y)); let c = p.chroma(x, y); scb += Double(c.cb); scr += Double(c.cr); n += 1 } }
        return n == 0 ? (-1, -1, -1) : (sy / n, scb / n, scr / n)
    }
    static func readBits(_ p: Planes, _ m: Mapping) -> (id: Int, frame: Int) {
        func bit(_ b: Int, _ row: Double) -> Int { let (x, y) = m.point(cellCentre(bit: b, row: row)); return x < p.w && y < p.h && p.luma(x, y) > 125 ? 1 : 0 }
        var id = 0, f = 0
        for b in 0..<8 { id = id << 1 | bit(b, 100) }
        for b in 0..<16 { f = f << 1 | bit(b, 170) }
        return (id, f)
    }

    /// One stage: per-patch means vs the source's own codes and vs the intended color in BT.709 codes; bit cells for timing.
    static func record(_ report: Report, _ tag: String, _ frames: [Int: Planes], _ m: Mapping, own: [Int: (Int, Int, Int)], sourceID: Int, expected: [Int]) {
        var lines: [String] = [], maxOwn = 0.0, max709 = 0.0, timingBad: [String] = []
        for k in expected {
            guard let p = frames[k] else { timingBad.append("f\(k) missing"); continue }
            let bits = readBits(p, m)
            if bits.id != sourceID || bits.frame != k { timingBad.append("f\(k) read id \(bits.id) frame \(bits.frame)") }
            for i in own.keys.sorted() {
                let (y, cb, cr) = patchMean(p, m.rect(patchRect(i)))
                let o = own[i]!, i7 = codes709[i]!
                let dOwn = max(abs(y - Double(o.0)), abs(cb - Double(o.1)), abs(cr - Double(o.2)))
                let d709 = max(abs(y - Double(i7.0)), abs(cb - Double(i7.1)), abs(cr - Double(i7.2)))
                maxOwn = max(maxOwn, dOwn); max709 = max(max709, d709)
                lines.append(String(format: "f%d p%d Y %.2f Cb %.2f Cr %.2f | own (%d,%d,%d) d %.2f | 709 (%d,%d,%d) d %.2f", k, i, y, cb, cr, o.0, o.1, o.2, dOwn, i7.0, i7.1, i7.2, d709))
            }
            if m.scale > 1 {   // pillar-box bar and the background next to it (intended black bars vs source background)
                let bar = patchMean(p, CGRect(x: 40, y: 500, width: 120, height: 80)), bg = patchMean(p, m.rect(CGRect(x: 20, y: 400, width: 40, height: 40)))
                lines.append(String(format: "f%d bar Y %.2f Cb %.2f Cr %.2f | background Y %.2f Cb %.2f Cr %.2f (source 68,128,128)", k, bar.0, bar.1, bar.2, bg.0, bg.1, bg.2))
            }
        }
        report.check("\(tag).captured", frames.count >= expected.count, "frames \(frames.keys.sorted())")
        report.check("\(tag).timing", timingBad.isEmpty, timingBad.isEmpty ? "id \(sourceID), frames \(expected) read back exactly" : timingBad.joined(separator: "; "))
        report.note("\(tag).patches", lines.joined(separator: "\n"))
        report.note("\(tag).summary", String(format: "RECORD max |d| vs own codes %.2f, vs intended BT.709 codes %.2f (no approved tolerance; not a verdict)", maxOwn, max709))
    }

    static func fidelity(_ report: Report, s: ProjectStore, box: Box, asset a: MediaAsset, sourceID: Int) async throws {
        let name = a.url.deletingPathExtension().lastPathComponent, own = name == "SD601" ? codes601 : codes709
        let frames = [0, 15, 29]
        // 1. Decoded source (decode/interpretation stage) at native size.
        var srcFrames: [Int: Planes] = [:]
        for k in frames { srcFrames[k] = try await CompositorPilotSelfTest.sourceFrame(a, timelineFrame: k) }
        record(report, "fidelity.\(name).1-source", srcFrames, native, own: own, sourceID: sourceID, expected: frames)
        // 2. Preview: the installed item's video output (built-in compositor) at paused seeks. Not display evidence.
        let t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil)
        s.loadTimelineForTest(t)
        let ready = await waitPreview(s, box)
        report.check("fidelity.\(name).previewReady", ready, "duration \(s.timeline.durationFrames)")
        var preview: [Int: Planes] = [:]
        if ready, let output = box.output {
            for k in frames {
                s.seek(to: k)
                let want = CMTime(value: CMTimeValue(k), timescale: 30)
                _ = await LaneSelfTest.waitUntil(5) { s.player.currentTime() == want && !s.isPlaying }
                let deadline = Date().addingTimeInterval(3)
                while preview[k] == nil && Date() < deadline {
                    var shown = CMTime.invalid
                    if let pb = output.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &shown), shown.isNumeric, Int((shown.seconds * 30).rounded()) == k {
                        preview[k] = CompositorPilotSelfTest.planes(pb)
                    } else { try await Task.sleep(nanoseconds: 30_000_000) }
                }
            }
        }
        record(report, "fidelity.\(name).2-preview", preview, fitted, own: own, sourceID: sourceID, expected: frames)
        // 3. Pre-encode export frame: the subtitle export path's reader configuration (SubtitleExporter.pixelFormat + color709).
        let plan = try await CompositionPlanner.plan(s.timeline, media: s.mediaByID, settings: s.settings)
        var pre: [Int: Planes] = [:]
        do {
            let reader = try AVAssetReader(asset: plan.composition)
            var vs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: SubtitleExporter.pixelFormat]
            vs[AVVideoColorPropertiesKey] = SubtitleExporter.color709
            let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video), videoSettings: vs)
            vOut.videoComposition = plan.renderingVideoComposition; vOut.alwaysCopiesSampleData = false   // task 251: same as SubtitleExporter
            reader.add(vOut)
            if reader.startReading() {
                while let sample = vOut.copyNextSampleBuffer() {
                    let k = Int((CMSampleBufferGetPresentationTimeStamp(sample).seconds * 30).rounded())
                    if frames.contains(k), pre[k] == nil, let pb = CMSampleBufferGetImageBuffer(sample) { pre[k] = CompositorPilotSelfTest.planes(pb) }
                    if pre.count == frames.count { break }
                }
                reader.cancelReading()
            }
        }
        record(report, "fidelity.\(name).3-preEncode", pre, fitted, own: own, sourceID: sourceID, expected: frames)
        // 4. Decoded exported files: production export session (no subtitles) and the AVAssetWriter path (one subtitle, bottom).
        let out = report.folder.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let sessionFile = out.appendingPathComponent("\(name)-session.mp4")
        let o1 = await ExportService.export(plan, to: ExportDestination(url: sessionFile, confirmedReplace: false, identityAtConfirmation: nil), sources: s.assets, progress: { _ in })
        report.check("fidelity.\(name).4a-sessionExport", o1 == .completed(sessionFile), "\(o1)")
        if o1 == .completed(sessionFile) {
            record(report, "fidelity.\(name).4a-sessionDecoded", try await CompositorPilotSelfTest.decode(sessionFile, frames: Set(frames)), fitted, own: own, sourceID: sourceID, expected: frames)
        }
        let sub = UUID()
        let ts = try s.timeline.addingLane(.subtitle, name: "S", id: sub, outward: true).addingSubtitle(lane: sub, at: 0, length: 30, text: "T250", id: UUID())
        let subPlan = try await CompositionPlanner.plan(ts, media: s.mediaByID, settings: s.settings)
        let writerFile = out.appendingPathComponent("\(name)-writer.mp4")
        let o2 = await ExportService.export(subPlan, to: ExportDestination(url: writerFile, confirmedReplace: false, identityAtConfirmation: nil), sources: s.assets, progress: { _ in })
        report.check("fidelity.\(name).4b-writerExport", o2 == .completed(writerFile), "\(o2)")
        if o2 == .completed(writerFile) {
            record(report, "fidelity.\(name).4b-writerDecoded", try await CompositorPilotSelfTest.decode(writerFile, frames: Set(frames)), fitted, own: own, sourceID: sourceID, expected: frames)
        }
        // Parity (separate from fidelity): Preview output vs pre-encode frame, same mapping, full frame.
        for k in frames { if let p = preview[k], let q = pre[k] {
            let d = CompositorPilotSelfTest.compare(p, q, x0: 0, y0: 0, x1: p.w, y1: p.h)
            report.note("fidelity.\(name).parity.preview-vs-preEncode.f\(k)", "RECORD \(d.text)")
        } }
    }
}
#endif
