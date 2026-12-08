#if DEBUG
import AppKit
import AVFoundation
import OnTheFrameEngine

/// Task 246 (timeline end policy, owner approval 2026-12-08, DEBUG only): at the exact timeline end the Preview shows the last valid rendered
/// timeline frame; the logical playhead and the player item stay at the end time; no source frame outside the timeline is shown.
/// Launch: `open -n -W -a OnTheFrame.app <run folder> --args -OTFLayoutSuite <suite> -OTFLayoutReset [-OTFProductionPreviewP1] -OTFEndFrameTest`
/// Fixtures: `<run folder>/sources/fr-SD709.mp4` (numbered frames, 360 frames at 30 fps, intentional black band 120–149, no sound) and
/// `fr-tone.wav`. The decoded frame number comes from the current item's video output at the item time (FramePattern, as in G4), read only
/// when the output's display time equals the item time and applied == generation.
/// Cases (each: end position paused; expectations are exact):
///   splitDeleteEnd  Split at 100, Delete the right piece (R-53 end 100) → decoded 99, playhead 100, item 100/30
///   naturalEnd      play from 80 to the natural end → decoded 99, playhead 100, not playing
///   undo / redo     Undo (full clip, end 360) → decoded 359; Redo → decoded 99
///   trimEnd         ripple trim of the last clip end by −10 (end 90) → decoded 89
///   blackTail       a project with a stored end gap (earlier rule, end 130, video ends 100) → no numbered frame, dark output
///   audioOnlyEnd    video [0,100) + independent sound to 150 → end 150 shows no numbered frame (black), playhead 150
/// Writes only `<run folder>/endframe-result.json`, then quits without saving.
@MainActor
enum EndFrameSelfTest {
    struct Case: Codable {
        var name = "", path = "", verdict = "NOT_RUN", reasons: [String] = []
        var duration = 0, playhead = 0, itemTime = "", displayTime = "", decoded: Int? = nil, expected: Int? = nil, mean: [Double]? = nil
    }
    struct Report: Codable { var schema = "endframe-v1"; var arguments: [String] = []; var setup: [String] = []; var cases: [Case] = []
        var pass = 0, fail = 0, notRun = 0 }
    static var report = Report()
    final class OutputBox { var outputs: [ObjectIdentifier: AVPlayerItemVideoOutput] = [:] }

    static func run(folder: URL) async {
        report.arguments = Array(CommandLine.arguments.dropFirst())
        let s = ProjectStore.shared
        s.forceHistoricalEditPathForTest = false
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
        guard let fr = try? await MediaProbe.inspect(src.appendingPathComponent("fr-SD709.mp4")),
              let tone = try? await MediaProbe.inspect(src.appendingPathComponent("fr-tone.wav")) else {
            report.setup.append("fixtures missing or unreadable"); return finish(folder)
        }
        report.setup.append("P1 flag \(ProjectStore.productionPreviewP1Enabled); fr \(fr.frameCount) frames, hasAudio \(fr.hasAudio); tone \(tone.frameCount)")

        func settle() async -> Bool {
            await LaneSelfTest.waitUntil(15) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay && host.playerLayer.isReadyForDisplay && !host.isShowingStill }
        }
        func load(_ t: Timeline) async -> Bool {
            if s.isPlaying { s.pause() }
            s.resetProject()
            s.assetCache[fr.url.standardizedFileURL.path] = fr; s.assetCache[tone.url.standardizedFileURL.path] = tone
            s.loadTimelineForTest(t)
            return await settle()
        }
        func seekEnd() async -> Bool {
            s.seek(to: s.timeline.durationFrames)
            let target = s.settings.time(s.timeline.durationFrames)
            return await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && !host.isShowingStill && s.player.currentTime() == target }
        }
        /// Reads the current item's output at the item time (retries until the display time equals the item time).
        func observe(_ name: String, expected: Int?, expectDark: Bool = false, expectPlaying: Bool = false) async {
            var c = Case(); c.name = name; c.expected = expected
            c.path = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
            var pb: CVPixelBuffer?, disp = CMTime.invalid
            let deadline = DispatchTime.now().uptimeNanoseconds + 2_000_000_000
            while DispatchTime.now().uptimeNanoseconds < deadline {
                if let item = s.player.currentItem, let o = box.outputs[ObjectIdentifier(item)] {
                    var d = CMTime.invalid
                    if let b = o.copyPixelBuffer(forItemTime: s.player.currentTime(), itemTimeForDisplay: &d), d == s.player.currentTime() { pb = b; disp = d; break }
                }
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            c.duration = s.timeline.durationFrames; c.playhead = s.playhead
            c.itemTime = "\(s.player.currentTime().value)/\(s.player.currentTime().timescale)"; c.displayTime = disp.isValid ? "\(disp.value)/\(disp.timescale)" : "invalid"
            var why: [String] = []
            if let pb {
                c.decoded = FramePattern.decode(pb, sourceSize: fr.naturalSize)
                c.mean = CoverContinuitySelfTest.meanRGB(pb)
            } else { why.append("no output frame at the item time") }
            if s.playhead != s.timeline.durationFrames { why.append("playhead \(s.playhead) is not the end \(s.timeline.durationFrames)") }
            if s.player.currentTime() != s.settings.time(s.timeline.durationFrames) { why.append("item time is not the end time") }
            if s.appliedGeneration != s.generation { why.append("applied != generation") }
            if s.isPlaying != expectPlaying { why.append("playing \(s.isPlaying)") }
            if pb != nil {
                if c.decoded != expected { why.append("decoded \(String(describing: c.decoded)) expected \(String(describing: expected))") }
                if expectDark, let m = c.mean, m.contains(where: { $0 > 20 }) { why.append("not dark: mean \(m)") }
            }
            c.reasons = why; c.verdict = why.isEmpty ? "PASS" : "FAIL"
            report.cases.append(c)
        }
        func notRun(_ name: String, _ why: String) { var c = Case(); c.name = name; c.reasons = [why]; report.cases.append(c) }

        // splitDeleteEnd → naturalEnd → undo → redo → trimEnd on one project
        if let base = try? Timeline().registering(fr).registering(tone).placing(media: fr.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: UUID()),
           await load(base) {
            s.seek(to: 100); _ = await settle()
            if let c = s.timeline.clips.first { s.select(c.id) }
            s.splitAtPlayhead(); _ = await settle()
            if let right = s.timeline.clips.first(where: { $0.start == 100 }) { s.select(right.id); s.deleteSelection() }
            _ = await settle()
            if await seekEnd() { await observe("splitDeleteEnd", expected: 99) } else { notRun("splitDeleteEnd", "end seek not settled (duration \(s.timeline.durationFrames))") }
            // naturalEnd: the output hands out no new frame for the end time once playback has stopped (T246 V v4 a1: "no output frame at the
            // item time"), so the frames presented while playing to the end are recorded: the last presented frame must be 99 and no frame
            // after the timeline (≥ 100) may be presented; then the end state (playhead, item time, not playing) is checked.
            s.seek(to: 80); _ = await settle()
            var presented: [Int?] = []
            s.play()
            let stopBy = DispatchTime.now().uptimeNanoseconds + 5_000_000_000
            while DispatchTime.now().uptimeNanoseconds < stopBy {
                if let item = s.player.currentItem, let o = box.outputs[ObjectIdentifier(item)] {
                    let t = item.currentTime()
                    if o.hasNewPixelBuffer(forItemTime: t), let b = o.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: nil) { presented.append(FramePattern.decode(b, sourceSize: fr.naturalSize)) }
                }
                if !s.isPlaying { break }
                try? await Task.sleep(nanoseconds: 4_000_000)
            }
            _ = await LaneSelfTest.waitUntil(2) { s.appliedGeneration == s.generation && !host.isShowingStill }
            var c = Case(); c.name = "naturalEnd"; c.expected = 99; c.path = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
            c.duration = s.timeline.durationFrames; c.playhead = s.playhead
            c.itemTime = "\(s.player.currentTime().value)/\(s.player.currentTime().timescale)"; c.displayTime = "presented \(presented.count)"
            c.decoded = presented.last ?? nil
            var why: [String] = []
            if presented.isEmpty { why.append("no frame presented during playback") }
            if c.decoded != 99 { why.append("last presented \(String(describing: c.decoded)) expected 99") }
            let beyond = presented.compactMap { $0 }.filter { $0 >= 100 }
            if !beyond.isEmpty { why.append("frames outside the timeline presented: \(beyond)") }
            if s.isPlaying { why.append("still playing") }
            if s.playhead != s.timeline.durationFrames { why.append("playhead \(s.playhead) is not the end") }
            if s.player.currentTime() != s.settings.time(s.timeline.durationFrames) { why.append("item time is not the end time") }
            c.reasons = why; c.verdict = why.isEmpty ? "PASS" : "FAIL"
            report.cases.append(c)
            s.undo(); _ = await settle()
            if await seekEnd() { await observe("undo", expected: 359) } else { notRun("undo", "end seek not settled (duration \(s.timeline.durationFrames))") }
            s.redo(); _ = await settle()
            if await seekEnd() { await observe("redo", expected: 99) } else { notRun("redo", "end seek not settled") }
            if let c = s.timeline.clips.last {
                s.beginGesture(select: c.id); s.updateTrim(c.id, edge: .end, delta: -10); s.commitGesture()
                _ = await settle()
                if await seekEnd() { await observe("trimEnd", expected: 89) } else { notRun("trimEnd", "end seek not settled (duration \(s.timeline.durationFrames))") }
            } else { notRun("trimEnd", "no clip") }
        } else {
            for n in ["splitDeleteEnd", "naturalEnd", "undo", "redo", "trimEnd"] { notRun(n, "load not ready") }
        }
        // blackTail: an earlier-rule project with a stored end gap keeps its black end (no source frame)
        if let one = try? Timeline().registering(fr).registering(tone).placing(media: fr.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: UUID()),
           let cut = try? one.trimmingEnd(clip: one.clips[0].id, by: 100 - fr.frameCount) {
            let legacy = Timeline(clips: cut.clips, audioClips: cut.audioClips, lanes: cut.lanes, media: cut.media, mediaFrames: cut.mediaFrames,
                                  mediaHasAudio: cut.mediaHasAudio, mediaHasVideo: cut.mediaHasVideo, durationFrames: 130)
            if await load(legacy), await seekEnd() { await observe("blackTail", expected: nil, expectDark: true) } else { notRun("blackTail", "load or end seek not settled") }
        } else { notRun("blackTail", "timeline construction failed") }
        // audioOnlyEnd: independent sound continues after the video; the end shows black (no numbered frame)
        if let one = try? Timeline().registering(fr).registering(tone).placing(media: fr.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: UUID()),
           let cut = try? one.trimmingEnd(clip: one.clips[0].id, by: 100 - fr.frameCount),
           let withSound = try? cut.placing(media: tone.id, at: 0, videoLane: nil, audioLane: Lane.audioID, clipID: UUID()),
           let snd = withSound.audioClips.first, let sized = try? withSound.trimming(clip: snd.id, sourceIn: 0, length: min(150, tone.frameCount)) {
            if sized.durationFrames > 100, await load(sized), await seekEnd() { await observe("audioOnlyEnd", expected: nil, expectDark: true) }
            else { notRun("audioOnlyEnd", "load or end seek not settled (duration \(sized.durationFrames))") }
        } else { notRun("audioOnlyEnd", "timeline construction failed") }
        for c in report.cases { if c.verdict == "PASS" { report.pass += 1 } else if c.verdict == "FAIL" { report.fail += 1 } else { report.notRun += 1 } }
        finish(folder)
    }

    static func finish(_ folder: URL) {
        if ProjectStore.shared.isPlaying { ProjectStore.shared.pause() }
        ProjectStore.shared.itemCreatedHookForTest = nil
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(report) { try? d.write(to: folder.appendingPathComponent("endframe-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}
#endif
