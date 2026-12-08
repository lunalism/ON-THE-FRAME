#if DEBUG
import AppKit
import AVFoundation
import OnTheFrameEngine

/// Task 246 (R-52, DEBUG only): render-equivalent Split / Undo / Redo keep the installed Preview item.
/// Task 247 (schema seamlesssplit-v2, owner approval 2026-12-08): splits WITH linked sound are render-equivalent too (the planner plans an
/// exact sound continuation as one insert), so the linked-sound sequences (paused / playing: split, undo, redo, repeated split) must KEEP the
/// item; a later volume change on ONE piece must rebuild with the new value in the installed plan; R-55 targeting (selected clip outside
/// the playhead → the same-lane clip at the playhead; a boundary → nothing, no pause, no history change). Every KEPT op additionally
/// requires 0 seek requests (EditTrace) and the same audio-mix object on the item. The task 246 video-only sequences are unchanged.
/// Launch: `open -n -W -a OnTheFrame.app <run folder> --args -OTFLayoutSuite <suite> -OTFLayoutReset [-OTFProductionPreviewP1] -OTFSeamlessSplitTest`
/// Every `<run folder>/sources/*.mp4` is loaded as one video clip on the current preview path (P1 with the flag where eligible, else legacy).
/// (Task 246 text, kept as history) Owner decision 2026-12-08 (after Engine session E2: a split of sound changed the PCM): only video pieces may keep the item, so the
/// KEPT sequences use the clip without sound on the timeline (its linked sound unlinked and removed), the overlay sequence keeps the sound
/// as an independent, unsplit clip beside the split video, and a split of a clip with linked sound must FALL BACK. Operations are store calls (the same entry points the key commands
/// use); key routing is covered by the G4 / KeyMatch suites and is not re-measured here.
/// Contract (each op, judged from observations, no tolerance beyond the stated windows):
/// - KEPT ops (Split, Undo, Redo, repeated Split of video; also beside a subtitle and a Spectrum bound to the unsplit independent sound):
///   same AVPlayerItem, 0 item replacements, no still cover shown (polled every 4 ms for 600 ms, plus stage show events), the
///   render-equivalent counter +1, and the playback state unchanged: playing → rate stays 1 at every sample, item time never moves back and
///   never steps more than 0.1 s between samples, and advances ≥ 0.3 s over the window; paused → rate 0 and item time unchanged.
/// - FALLBACK ops (Transform on one piece after a Split, a content change; Split of a clip with linked sound): the counter does not move
///   and the existing path runs (the edit pauses playback; the item is rebuilt).
/// Writes only `<run folder>/seamlesssplit-result.json`, then quits without saving.
@MainActor
enum SeamlessSplitSelfTest {
    struct Op: Codable {
        var media = "", path = "", state = "", op = "", expectation = ""
        var verdict = "NOT_RUN", reasons: [String] = []
        var clipsBefore = 0, clipsAfter = 0
        var itemSame = false, replacements = 0, coverSeen = false, showEvents = 0, keptDelta = 0
        var rateMin: Float = 0, rateMax: Float = 0, rateAfter: Float = 0
        var timeStart = 0.0, timeEnd = 0.0, maxStep = 0.0, backwards = 0, samples = 0
        var seekRequests = 0, audioMixSame = false, note = ""
    }
    struct Report: Codable { var schema = "seamlesssplit-v2"; var arguments: [String] = []; var setup: [String] = []; var ops: [Op] = []
        var pass = 0, fail = 0, notRun = 0 }
    static var report = Report()

    static func run(folder: URL) async {
        report.arguments = Array(CommandLine.arguments.dropFirst())
        let s = ProjectStore.shared
        s.forceHistoricalEditPathForTest = false
        EditTrace.enabled = true   // seek-request counting for KEPT ops (task 247)
        NSApp.activate()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let w = s.editorWindow, let host = s.previewHost else { report.setup.append("no editor window / preview host"); return finish(folder) }
        w.makeKeyAndOrderFront(nil)
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder.appendingPathComponent("sources"), includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension.lowercased() == "mp4" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        report.setup.append("P1 flag \(ProjectStore.productionPreviewP1Enabled); media \(files.map(\.lastPathComponent))")
        for u in files {
            guard let a = try? await MediaProbe.inspect(u) else { report.setup.append("\(u.lastPathComponent): probe failed"); continue }
            for playing in [false, true] {
                await sequence(s, host, a, playing: playing, overlays: false)
            }
            await sequence(s, host, a, playing: true, overlays: true)
            if a.hasAudio {
                for playing in [false, true] { await soundSequence(s, host, a, playing: playing) }
                await targeting(s, host, a)
                await spectrumTargeting(s, host, a)
            }
        }
        for o in report.ops { if o.verdict == "PASS" { report.pass += 1 } else if o.verdict == "FAIL" { report.fail += 1 } else { report.notRun += 1 } }
        finish(folder)
    }

    static func load(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset, overlays: Bool, keepLinkedSound: Bool = false, linkedSpectrum: Bool = false) async -> Bool {
        if s.isPlaying { s.pause() }
        s.resetProject()
        s.assetCache[a.url.standardizedFileURL.path] = a
        let n = min(a.frameCount, 240)
        guard var t = try? Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: a.hasAudio ? Lane.audioID : nil, clipID: UUID()) else { return false }
        if n < a.frameCount, let c = t.clips.first, let r = try? t.trimmingEnd(clip: c.id, by: n - a.frameCount) { t = r }
        if overlays {
            guard a.hasAudio, let ac = t.audioClips.first,
                  let withSpectrum = try? t.addingSpectrum(fromAudioClip: ac.id, newLaneName: "S1"),
                  let lane = try? withSpectrum.addingLane(.subtitle, name: "T1"),
                  let sub = lane.lanes.first(where: { $0.kind == .subtitle }),
                  let withSub = try? lane.addingSubtitle(lane: sub.id, at: 0, length: n, text: "R-52"),
                  let unlinked = try? withSub.unlinking(clip: ac.id) else { return false }
            t = unlinked                                         // sound stays as an independent clip; only the video is split
        } else if keepLinkedSound, linkedSpectrum, let ac = t.audioClips.first {
            guard let v = try? t.addingSpectrum(fromAudioClip: ac.id, newLaneName: "S1") else { return false }
            t = v                                                // linked video + sound, Spectrum bound to the sound (task 247 R-55 refinement)
        } else if !keepLinkedSound, let ac = t.audioClips.first {
            guard let v = try? t.unlinking(clip: ac.id).lifting(clip: ac.id) else { return false }
            t = v                                                // video without sound on the timeline
        }
        s.loadTimelineForTest(t)
        return await LaneSelfTest.waitUntil(15) { s.appliedGeneration == s.generation && s.player.currentItem?.status == .readyToPlay && host.playerLayer.isReadyForDisplay }
    }

    static func sequence(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset, playing: Bool, overlays: Bool) async {
        let label = (playing ? "playing" : "paused") + (overlays ? "+subtitle+spectrum" : "")
        guard await load(s, host, a, overlays: overlays) else {
            var o = Op(); o.media = a.url.lastPathComponent; o.state = label; o.op = "setup"; o.reasons = ["load not ready or overlays unavailable"]
            report.ops.append(o); return
        }
        s.seek(to: 30)   // wait until the seek has landed (player time 1.0 s); T246 V seamless-p1-a2 sampled 0.0 before it landed
        guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && !host.isShowingStill && abs(s.player.currentTime().seconds - 1.0) < 1e-6 }) else {
            var o = Op(); o.media = a.url.lastPathComponent; o.state = label; o.op = "setup"; o.reasons = ["seek to 1.0 s not settled: start time not recorded"]
            report.ops.append(o); return
        }
        if playing { s.play(); _ = await LaneSelfTest.waitUntil(3) { s.player.rate == 1 }; try? await Task.sleep(nanoseconds: 300_000_000) }
        func splitFirstUnder() { if let c = s.timeline.clips.first(where: { $0.start <= s.playhead && s.playhead < $0.end }) { s.select(c.id) }; s.splitAtPlayhead() }
        await measure(s, host, a, label, "split", kept: true, playing: playing, delta: 1) { splitFirstUnder() }
        await measure(s, host, a, label, "undo", kept: true, playing: playing, delta: -1) { s.undo() }
        await measure(s, host, a, label, "redo", kept: true, playing: playing, delta: 1) { s.redo() }
        // the seek must have landed (player time 2.0 s) before the paused measurement samples its start time (T246 V a1: sampled 1.0 → 2.0)
        if !playing {
            s.seek(to: 60)
            guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && abs(s.player.currentTime().seconds - 2.0) < 1e-6 }) else {
                var o = Op(); o.media = a.url.lastPathComponent; o.state = label; o.op = "split.repeat"; o.reasons = ["seek to 2.0 s not settled: start time not recorded"]
                report.ops.append(o); return
            }
        }
        await measure(s, host, a, label, "split.repeat", kept: true, playing: playing, delta: 1) { splitFirstUnder() }
        guard !overlays else { if s.isPlaying { s.pause() }; return }
        // one-sided content change on the last piece: must leave the item-keeping path (historical pause + rebuild)
        await measure(s, host, a, label, "transform.onePiece", kept: false, playing: playing, delta: 0) {
            if let c = s.timeline.clips.last { s.setTransform(c.id, ClipTransform(scale: 1.1, x: 0, y: 0)) }
        }
        if s.isPlaying { s.pause() }
    }

    /// Task 247: linked video + sound. Split / Undo / Redo / repeated Split keep the item (paused stays paused, playing keeps playing).
    /// Then a volume change on ONE sound piece is a content change: the existing path rebuilds and the installed plan carries the new value.
    static func soundSequence(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset, playing: Bool) async {
        let label = (playing ? "playing" : "paused") + "+linkedSound"
        guard await settle(s, host, a, label, keepLinkedSound: true, at: 30, seconds: 1.0) else { return }
        if playing { s.play(); _ = await LaneSelfTest.waitUntil(3) { s.player.rate == 1 }; try? await Task.sleep(nanoseconds: 300_000_000) }
        func splitFirstUnder() { if let c = s.timeline.clips.first(where: { $0.start <= s.playhead && s.playhead < $0.end }) { s.select(c.id) }; s.splitAtPlayhead() }
        await measure(s, host, a, label, "split", kept: true, playing: playing, delta: 1) { splitFirstUnder() }
        await measure(s, host, a, label, "undo", kept: true, playing: playing, delta: -1) { s.undo() }
        await measure(s, host, a, label, "redo", kept: true, playing: playing, delta: 1) { s.redo() }
        if !playing {
            s.seek(to: 60)
            guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && abs(s.player.currentTime().seconds - 2.0) < 1e-6 }) else {
                return notRun(a, label, "split.repeat", "seek to 2.0 s not settled: start time not recorded")
            }
        }
        await measure(s, host, a, label, "split.repeat", kept: true, playing: playing, delta: 1) { splitFirstUnder() }
        // one piece only: volume 60 % on the last sound piece → existing path; the installed plan must carry 0.6 on that piece
        guard let last = s.timeline.audioClips.max(by: { $0.start < $1.start }) else { return notRun(a, label, "volume.onePiece", "no sound piece") }
        await measure(s, host, a, label, "volume.onePiece", kept: false, playing: playing, delta: 0) { s.setClipAudio(last.id, volumePercent: 60) }
        if var o = report.ops.popLast() {
            let ramps = rampsAt(s.currentPlan, frame: last.start + 1)
            o.note = "installed plan volume at the piece: \(ramps)"
            if !ramps.contains(where: { abs($0 - 0.6) < 1e-6 }) { o.reasons.append("installed plan does not carry the new volume (\(ramps))"); o.verdict = "FAIL" }
            if s.timeline.audioClips.first(where: { $0.id == last.id })?.effectiveAudio.volumePercent != 60 { o.reasons.append("model volume not 60"); o.verdict = "FAIL" }
            report.ops.append(o)
        }
        if s.isPlaying { s.pause() }
    }

    /// Task 247 (R-55): with two pieces on the lane, the selected LEFT piece and the playhead inside the RIGHT piece → the right piece is
    /// split (render-equivalent: item kept). At an existing boundary nothing happens: timeline, history and playback unchanged.
    static func targeting(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset) async {
        let label = "playing+linkedSound+target"
        guard await settle(s, host, a, label, keepLinkedSound: true, at: 30, seconds: 1.0) else { return }
        if let c = s.timeline.clips.first { s.select(c.id) }
        s.splitAtPlayhead()   // pieces [0,30) [30,n)
        guard s.timeline.clips.count == 2, let left = s.timeline.clips.first(where: { $0.start == 0 }) else { return notRun(a, label, "target.sameLane", "setup split failed") }
        s.seek(to: 45)
        guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && abs(s.player.currentTime().seconds - 1.5) < 1e-6 }) else {
            return notRun(a, label, "target.sameLane", "seek to 1.5 s not settled")
        }
        s.play(); _ = await LaneSelfTest.waitUntil(3) { s.player.rate == 1 }; try? await Task.sleep(nanoseconds: 300_000_000)
        s.select(left.id)
        await measure(s, host, a, label, "target.sameLane", kept: true, playing: true, delta: 1) { s.splitAtPlayhead() }
        if var o = report.ops.popLast() {
            let ph = s.timeline.clips.filter { $0.start < 45 + 30 }.map(\.start).sorted()
            o.note = "video piece starts \(s.timeline.clips.map(\.start).sorted()), selection \(s.selection.flatMap { s.timeline.clip($0)?.start }.map(String.init) ?? "nil")"
            if s.timeline.clip(left.id)?.length != 30 { o.reasons.append("selected left piece was cut"); o.verdict = "FAIL" }
            if !s.timeline.clips.contains(where: { $0.start == 30 }) || ph.isEmpty { o.reasons.append("right piece not cut at the playhead"); o.verdict = "FAIL" }
            report.ops.append(o)
        }
        // boundary: pause, seek exactly to 30 (existing boundary), select the left piece, Cmd+K → nothing
        s.pause()
        s.seek(to: 30)
        guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && abs(s.player.currentTime().seconds - 1.0) < 1e-6 }) else {
            return notRun(a, label, "target.boundary", "seek to 1.0 s not settled")
        }
        s.select(left.id)
        let before = s.timeline, canUndo = s.history.canUndo, undoTarget = s.history.undoTarget
        var o = Op(); o.media = a.url.lastPathComponent; o.state = "paused+boundary"; o.op = "target.boundary"; o.expectation = "no-op"
        o.path = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
        let item = s.player.currentItem.map(ObjectIdentifier.init), rep0 = s.itemReplacements
        s.statusMessage = nil
        s.splitAtPlayhead()
        try? await Task.sleep(nanoseconds: 300_000_000)
        var why: [String] = []
        if s.timeline != before { why.append("timeline changed") }
        if s.history.canUndo != canUndo || s.history.undoTarget != undoTarget { why.append("history changed") }
        if s.player.currentItem.map(ObjectIdentifier.init) != item || s.itemReplacements != rep0 { why.append("item changed") }
        if s.statusMessage == nil { why.append("no status message") }
        o.note = "status: \(s.statusMessage ?? "nil")"
        o.reasons = why; o.verdict = why.isEmpty ? "PASS" : "FAIL"
        report.ops.append(o)
    }

    /// Task 247 R-55 refinement (owner approval 2026-12-08): with the Spectrum selected, Cmd+K (splitAtPlayhead) splits the bound sound and its
    /// linked video at the playhead — never the Spectrum — and keeps playing (render-equivalent); Undo restores; at a boundary nothing happens.
    static func spectrumTargeting(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset) async {
        let label = "playing+linkedSound+spectrumSelected"
        guard await load(s, host, a, overlays: false, keepLinkedSound: true, linkedSpectrum: true), let item = s.timeline.spectra.first else {
            return notRun(a, label, "target.spectrumSelected", "load with a bound Spectrum not ready")
        }
        s.seek(to: 45)
        guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && !host.isShowingStill && abs(s.player.currentTime().seconds - 1.5) < 1e-6 }) else {
            return notRun(a, label, "target.spectrumSelected", "seek to 1.5 s not settled")
        }
        s.play(); _ = await LaneSelfTest.waitUntil(3) { s.player.rate == 1 }; try? await Task.sleep(nanoseconds: 300_000_000)
        s.select(item.id)
        let spectra0 = s.timeline.spectra, before = s.timeline, at = s.playhead
        await measure(s, host, a, label, "target.spectrumSelected", kept: true, playing: true, delta: 1) { s.splitAtPlayhead() }
        if var o = report.ops.popLast() {
            o.note = "playhead \(at); video starts \(s.timeline.clips.map(\.start).sorted()); sound starts \(s.timeline.audioClips.map(\.start).sorted()); selection is Spectrum \(s.selection == item.id)"
            if s.timeline.spectra != spectra0 { o.reasons.append("Spectrum changed"); o.verdict = "FAIL" }
            if s.selection != item.id { o.reasons.append("Spectrum no longer selected"); o.verdict = "FAIL" }
            if s.timeline.audioClips.count != before.audioClips.count + 1 || !s.timeline.audioClips.contains(where: { $0.start == at }) {
                o.reasons.append("bound sound not split at the playhead"); o.verdict = "FAIL"
            }
            report.ops.append(o)
        }
        await measure(s, host, a, label, "target.spectrumSelected.undo", kept: true, playing: true, delta: -1) { s.undo() }
        if var o = report.ops.popLast() {
            if s.timeline != before { o.reasons.append("undo did not restore the timeline"); o.verdict = "FAIL" }
            report.ops.append(o)
        }
        // boundary with the Spectrum selected: paused at frame 0 (start of every clip) → nothing, status only
        s.pause(); s.seek(to: 0)
        guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && abs(s.player.currentTime().seconds) < 1e-6 }) else {
            return notRun(a, "paused+spectrumSelected+boundary", "target.spectrumSelected.boundary", "seek to 0 not settled")
        }
        s.select(item.id)
        let t0 = s.timeline, canUndo = s.history.canUndo, undoTarget = s.history.undoTarget
        var o = Op(); o.media = a.url.lastPathComponent; o.state = "paused+spectrumSelected+boundary"; o.op = "target.spectrumSelected.boundary"; o.expectation = "no-op"
        o.path = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
        let itemID = s.player.currentItem.map(ObjectIdentifier.init), rep0 = s.itemReplacements
        s.statusMessage = nil
        s.splitAtPlayhead()
        try? await Task.sleep(nanoseconds: 300_000_000)
        var why: [String] = []
        if s.timeline != t0 { why.append("timeline changed") }
        if s.history.canUndo != canUndo || s.history.undoTarget != undoTarget { why.append("history changed") }
        if s.player.currentItem.map(ObjectIdentifier.init) != itemID || s.itemReplacements != rep0 { why.append("item changed") }
        if s.statusMessage == nil || s.statusMessage == ProjectStore.spectrumEditUnsupported { why.append("status \(s.statusMessage ?? "nil")") }
        if s.selection != item.id { why.append("Spectrum no longer selected") }
        o.note = "status: \(s.statusMessage ?? "nil")"
        o.reasons = why; o.verdict = why.isEmpty ? "PASS" : "FAIL"
        report.ops.append(o)
    }

    static func settle(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset, _ label: String, keepLinkedSound: Bool, at frame: Int, seconds: Double) async -> Bool {
        guard await load(s, host, a, overlays: false, keepLinkedSound: keepLinkedSound) else { notRun(a, label, "setup", "load not ready"); return false }
        s.seek(to: frame)
        guard await LaneSelfTest.waitUntil(3, { s.appliedGeneration == s.generation && !host.isShowingStill && abs(s.player.currentTime().seconds - seconds) < 1e-6 }) else {
            notRun(a, label, "setup", "seek to \(seconds) s not settled: start time not recorded"); return false
        }
        return true
    }
    static func notRun(_ a: MediaAsset, _ state: String, _ op: String, _ why: String) {
        var o = Op(); o.media = a.url.lastPathComponent; o.state = state; o.op = op; o.reasons = [why]; report.ops.append(o)
    }
    /// Start volumes of the installed plan's audio-mix ramps at a timeline frame (all tracks).
    static func rampsAt(_ p: PlannedComposition?, frame: Int) -> [Float] {
        guard let p, let mix = p.audioMix else { return [] }
        let t = p.settings.time(frame)
        return mix.inputParameters.compactMap { prm in
            var a: Float = 0, b: Float = 0, r = CMTimeRange.invalid
            return prm.getVolumeRamp(for: t, startVolume: &a, endVolume: &b, timeRange: &r) && r.containsTime(t) ? a : nil
        }
    }

    static func measure(_ s: ProjectStore, _ host: PlayerNSView, _ a: MediaAsset, _ state: String, _ name: String, kept: Bool, playing: Bool, delta: Int,
                        _ op: () -> Void) async {
        var o = Op(); o.media = a.url.lastPathComponent; o.state = state; o.op = name
        o.path = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
        o.expectation = kept ? "kept" : "fallback"
        o.clipsBefore = s.timeline.clips.count
        let item = s.player.currentItem.map(ObjectIdentifier.init), rep0 = s.itemReplacements, ev0 = host.stillEventsForTest.count
        let k0 = s.renderEquivalentEditsForTest
        let seeks0 = EditTrace.events.filter { $0.kind == "seek.request" }.count + EditTrace.dropped
        let mix0 = s.player.currentItem?.audioMix.map(ObjectIdentifier.init)
        o.timeStart = s.player.currentTime().seconds
        var last = o.timeStart, rmin: Float = s.player.rate, rmax: Float = s.player.rate
        op()
        let end = DispatchTime.now().uptimeNanoseconds + 600_000_000
        while DispatchTime.now().uptimeNanoseconds < end {
            if host.isShowingStill { o.coverSeen = true }
            let r = s.player.rate, t = s.player.currentTime().seconds
            rmin = min(rmin, r); rmax = max(rmax, r)
            if t < last - 1e-6 { o.backwards += 1 }
            o.maxStep = max(o.maxStep, t - last); last = t; o.samples += 1
            try? await Task.sleep(nanoseconds: 4_000_000)
        }
        if !kept { _ = await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && !host.isShowingStill } }
        o.timeEnd = s.player.currentTime().seconds
        o.rateMin = rmin; o.rateMax = rmax; o.rateAfter = s.player.rate
        o.itemSame = s.player.currentItem.map(ObjectIdentifier.init) == item
        o.replacements = s.itemReplacements - rep0
        o.showEvents = host.stillEventsForTest.dropFirst(ev0).filter { $0.kind == "show" }.count
        o.keptDelta = s.renderEquivalentEditsForTest - k0
        o.clipsAfter = s.timeline.clips.count
        o.seekRequests = EditTrace.events.filter { $0.kind == "seek.request" }.count + EditTrace.dropped - seeks0
        o.audioMixSame = s.player.currentItem?.audioMix.map(ObjectIdentifier.init) == mix0
        var why: [String] = []
        if o.clipsAfter - o.clipsBefore != delta { why.append("clip count \(o.clipsBefore)->\(o.clipsAfter), expected \(delta >= 0 ? "+" : "")\(delta)") }
        if kept {
            if !o.itemSame { why.append("item changed") }
            if o.replacements != 0 { why.append("replacements \(o.replacements)") }
            if o.coverSeen || o.showEvents != 0 { why.append("cover shown") }
            if o.keptDelta != 1 { why.append("render-equivalent counter +\(o.keptDelta)") }
            if o.seekRequests != 0 { why.append("seek requests \(o.seekRequests)") }
            if !o.audioMixSame { why.append("audio mix replaced") }
            if playing {
                if rmin != 1 || rmax != 1 || o.rateAfter != 1 { why.append("rate \(rmin)…\(rmax) after \(o.rateAfter)") }
                if o.backwards != 0 { why.append("time moved back \(o.backwards)×") }
                if o.maxStep > 0.1 { why.append("time step \(o.maxStep)") }
                if o.timeEnd - o.timeStart < 0.3 { why.append("advanced \(o.timeEnd - o.timeStart) s") }
            } else {
                if rmax != 0 || o.rateAfter != 0 { why.append("paused state changed (rate \(rmax))") }
                if abs(o.timeEnd - o.timeStart) > 1e-6 { why.append("paused time moved \(o.timeStart)->\(o.timeEnd)") }
            }
        } else {
            if o.keptDelta != 0 { why.append("render-equivalent path used for a content change") }
            if o.itemSame && o.replacements == 0 { why.append("item not rebuilt") }
            if o.rateAfter != 0 { why.append("historical edit pause not applied (rate \(o.rateAfter))") }
        }
        o.reasons = why; o.verdict = why.isEmpty ? "PASS" : "FAIL"
        report.ops.append(o)
    }

    static func finish(_ folder: URL) {
        if ProjectStore.shared.isPlaying { ProjectStore.shared.pause() }
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(report) { try? d.write(to: folder.appendingPathComponent("seamlesssplit-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}
#endif
