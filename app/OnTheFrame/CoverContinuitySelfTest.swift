#if DEBUG
import AppKit
import AVFoundation
import CoreVideo
import CryptoKit
import OnTheFrameEngine

/// Task 225 G4 (DEBUG only): edit still-cover continuity verification for Split / Undo / Redo (Option A).
/// `open -n -W -a OnTheFrame.app <folder> --args -OTFCoverContinuityTest -OTFProductionPreviewP1`
/// - Reads `<folder>/sources/`: `br-SD709.mp4` (P1) and `br-SD601.mp4` (legacy) — the task 223 pair — and, when present, the numbered-frame
///   fixtures `fr-SD709.mp4` / `fr-SD601.mp4` (decoded frame identity) and `fr-tone.wav` (audio-only and Spectrum scenarios). Missing optional
///   fixtures make the dependent checks NOT_RUN or NOT_ESTABLISHED; nothing is generated here. Writes `<folder>/covercontinuity-result.json`, then quits.
/// - Evidence levels are kept apart: player item time (AVPlayer currentTime), decoded output frame (AVPlayerItemVideoOutput attached through the
///   existing `itemCreatedHookForTest`, an observer that adds decode work), and the physical screen, which this test never observes.
/// - The blank-sample definition is the unchanged EditFix/BlankRepro one. Measured-only values are RECORD (no new tolerances).
/// - The original BlankReproSelfTest (40-operation contract) is untouched and is run separately for G1.
/// - Task 229: schema `covercontinuity-v2`. Real key events only, after the shared keyboard-readiness gate (`KeyboardReadiness`, 10 s, V probe);
///   every key needs a KeyRouting acknowledgement. There is no direct-store-action fallback: a failed gate or any input failure / focus loss marks
///   the remaining scenarios NOT_RUN and turns later PASS/FAIL into INCOMPLETE. Per-operation `EditTrace` events back the added checks:
///   S2/S8 (H-2: superseded reconstruction, latest-generation cover ownership, no stale install/release, no timeout), S2b (H-2 overlap in the
///   cover decode window), S3b (H-1: seek in the cover decode window), S6b (H-3: previous deadline firing while a newer cover is up).
///   A race window that was not reached is NOT_EXERCISED, never PASS.
/// - Task 237: schema `covercontinuity-v3`, 18 scenarios (S1 S2 S2b S2c S3 S3b S3c S4 S5a S5b S6 S6b S7 S8 S9 S10 S11 S12) plus the H3 summary.
///   Cover ownership evidence comes from `cover.activate` / `cover.reject` / `cover.regenerate` / `cover.fallback` (ProjectStore, task 237).
///   S2b: Split→Delete (approved; Delete is a direct rebuild) and Undo→Undo (second cover request); S2c: the T235 Undo variant (timeline
///   revalidation at an unchanged frame); S3c: the regeneration limit.
///   S2b/S2c/S3b/S3c hold one or two cover decode publications with the DEBUG-only `InteractivePreview.decodeHoldForTest` (≤ 400 ms each,
///   event-driven release); those operations are marked `deliberateDelay` and excluded from timing comparisons. The historical T235 "S5" FAIL is
///   not re-judged: S5a (video media registered, no video clip: ready + intended black) and S5b (genuine sound-only item: audioOnly) replace it.
///   S9 covers P1 and legacy; S9/S10 add timestamped observation intervals; S11 adds an independent background reference (RECORD).
/// - Task 240: schema `covercontinuity-v4`, 19 scenarios (S3d added). Product: same-turn seek coalescing and immediate timeline revalidation
///   (ProjectStore `cover.retargetScheduled` / `cover.coalesce` / `cover.retargetApply` / `cover.retargetDiscard` / `cover.revalidate`).
///   S3c now verifies same-turn coalescing (80→210→260 in one main-actor turn: one regeneration to 260, latest cover, blank 0); S3d keeps the
///   different-turn path (one regeneration, then the recorded fallback; exposure RECORD). S2b/S2c verify the immediate timeline revalidation.
///   S2b undoUndo reads its final frame at 100 (outside the fixture's intentional black band 120–149) with item, applied-generation and display-time
///   ownership. S5b's load precondition follows the source routing (P1 flag on, plan.hasVideo false → `legacyFlagDisabled`, no video track).
///   S11 records output-buffer colour attachments and the cover image's properties and raw values; S9/S10 record sampled layer-state transitions
///   (model layer state bounded by the sampling interval, not physical visibility).
/// - Task 244: schema `covercontinuity-v5`, still 19 scenarios. Product: a seek while an activated edit cover waits for release regenerates it
///   for the latest target (`cover.retargetScheduled phase=releasePending`), and the regeneration budget is 2 per original edit request.
///   S2b splitDelete anchors on the Delete key's `key.route result=begin` record, attributed to the posted event (code 51, same `ts` bits, same
///   layer and modifiers as its `consumed` record, one each). S3 verifies the release-pending regeneration (latest cover, ready release, blank 0,
///   deadline not re-armed); S3d verifies two different-turn regenerations within the budget (blank 0), and its separately keyed `exhaustion`
///   subcase (third seek) verifies the limit of 2, the recorded fallback and the latest frame, with blank samples RECORD (negative evidence).
@MainActor
enum CoverContinuitySelfTest {
    enum Verdict: String, Codable { case PASS, FAIL, INCOMPLETE, NOT_RUN, RECORD, NOT_ESTABLISHED, NOT_EXERCISED }
    struct Check: Codable { let scenario: String; let name: String; let verdict: Verdict; let detail: String }
    struct OpRecord: Codable {
        var scenario = "", path = "", state = "", operation = "", inputMode = ""
        var tPreStartNs: UInt64 = 0, tCommandNs: UInt64 = 0, tCompleteNs: UInt64?, tEndNs: UInt64 = 0, completed = false
        var generationBefore = 0, generationAfter = 0, staleDroppedDelta = 0, itemReplacementsDelta = 0, timeoutsDelta = 0, clipsBefore = 0, clipsAfter = 0
        var playingAtCommand = false
        /// host still events after the command: kind@µs-from-command (show, install, readyOwned, release:<reason>)
        var stillEvents: [String] = []
        var tCoverShowNs: UInt64?, tInstallNs: UInt64?, tReadyOwnedNs: UInt64?, tReleaseNs: UInt64?, releaseReason: String?
        var firstReadyNewAppliedNs: UInt64?, overstayNs: Int64?
        var samples = 0, blankAfterCommand = 0, intervalMaxNs: UInt64 = 0, intervalMedianNs: UInt64 = 0, truncated = 0
        var coverLayerCounts: [Int] = [], subtitleUnboundSamples = 0, spectrumUnconfirmedSamples = 0
        var itemTimeAfter = "", expectedTime = "", outputDisplayTime = "", outputFrame = false, decodedIndex: Int?, expectedSourceFrame: Int?
        /// raw: [µs from pre-start, flags(1 still, 2 ready, 4 subtitle bound, 8 blank, 16 spectrum confirmed at playhead), item tag(0 nil, 1 before, 2 final, 3 other), gen, applied, cover layers]
        var raw: [[Int]] = []
        /// task 229: keys sent in this operation (code:consumed@layer / passed / notRouted), input outcome, EditTrace events of this operation
        var inputs: [String] = [], inputOutcome = "", traceDroppedDelta = 0
        var trace: [EditTrace.Event] = []
        /// task 237: artificial DEBUG decode holds of this operation (ns each), deliberately delayed operation (decode hold or DEBUG rebuild delay;
        /// excluded from timing comparisons), cover ownership counter deltas, observation intervals (see `intervals`)
        var artificialHoldNs: [UInt64] = [], deliberateDelay = false
        var regenerationsDelta = 0, rejectionsDelta = 0, fallbacksDelta = 0
        var subtitleUnboundIntervalsMs: [[Double]] = [], spectrumUnconfirmedIntervalsMs: [[Double]] = []
        /// task 240: output-frame ownership at the frame read (current item's output, applied == generation, display time == playhead time)
        var outputAppliedGeneration = 0, outputGeneration = 0, outputDisplayMatchesPlayhead: Bool?
        /// task 240 (S5b/S9/S10 only): sampled layer-state transitions "field from→to @[previous sample µs, this sample µs] from the command"
        var layerTransitions: [String] = []
    }
    struct Report: Codable {
        var schema = "covercontinuity-v5", p1FlagEnabled = false, diagnosticsEnabled = false, coverLimitMs = 0
        /// task 237: scenario inventory, regeneration limit, decode hold cap
        var scenarioInventory: [String] = [], coverRegenerationLimit = 0, decodeHoldCapMs = 0
        var fixtures: [String: String] = [:], setup: [String] = [], checks: [Check] = [], ops: [OpRecord] = []
        var readiness: KeyboardReadiness.Gate?
        /// first input failure (ACTIVATION_FAILED / FOCUS_LOST / KEY_NOT_ROUTED); later PASS/FAIL become INCOMPLETE, remaining scenarios NOT_RUN
        var inputDegraded: String?
        var focusEvents: [String] = [], traceCap = 0, traceEventsTotal = 0, traceDropped = 0
        /// every cover-deadline firing in the run (H-3 evidence, including firings between operations)
        var deadlineFires: [EditTrace.Event] = []
    }

    struct Sample { let t: UInt64; let still: Bool; let ready: Bool; let item: ObjectIdentifier?; let gen: Int; let applied: Int; let layers: Int; let subBound: Bool; let spectrumOK: Bool
        /// task 240 model layer state (DEBUG observation; not physical visibility): subtitle bits 1 sync layer attached, 2 host hidden, 4 host opacity 0,
        /// subtitle layers with contents; Spectrum bits 1 canvas hidden, 2 canvas opacity 0, Spectrum layers with contents that are not hidden/transparent
        let subState: Int; let subLayers: Int; let spState: Int; let spLayers: Int }
    @MainActor final class Sampler {
        private(set) var xs: [Sample] = []
        private(set) var truncated = 0
        private var timer: Timer?
        func start(_ host: PlayerNSView, _ s: ProjectStore) {
            xs = []; truncated = 0; xs.reserveCapacity(512)
            let t = Timer(timeInterval: 0.004, repeats: true) { [weak self, weak host, weak s] _ in
                MainActor.assumeIsolated {
                    guard let self, let host, let s else { return }
                    let cur = s.player.currentItem
                    let x = Sample(t: DispatchTime.now().uptimeNanoseconds, still: host.isShowingStill, ready: host.playerLayer.isReadyForDisplay,
                                   item: cur.map { ObjectIdentifier($0) }, gen: s.generation, applied: s.appliedGeneration,
                                   layers: host.isShowingStill ? (host.canvas.sublayers?.count ?? 0) : -1,
                                   subBound: cur != nil && host.subtitleSync?.playerItem === cur, spectrumOK: host.spectrumOverlay.confirmedFrame == s.playhead,
                                   subState: (host.subtitleSync?.superlayer != nil ? 1 : 0) | (host.subtitleHost.isHidden ? 2 : 0) | (host.subtitleHost.opacity == 0 ? 4 : 0),
                                   subLayers: host.subtitleCanvas.sublayers?.filter { $0.contents != nil }.count ?? 0,
                                   spState: (host.spectrumCanvas.isHidden ? 1 : 0) | (host.spectrumCanvas.opacity == 0 ? 2 : 0),
                                   spLayers: host.spectrumCanvas.sublayers?.filter { $0.contents != nil && !$0.isHidden && $0.opacity > 0 }.count ?? 0)
                    if self.xs.count < 3000 { self.xs.append(x) } else { self.truncated += 1 }
                }
            }
            RunLoop.main.add(t, forMode: .common); timer = t
        }
        func stop() { timer?.invalidate(); timer = nil }
        static func isBlank(_ x: Sample) -> Bool { !x.still && !(x.ready && x.item != nil) }
    }
    final class OutputBox { var outputs: [ObjectIdentifier: AVPlayerItemVideoOutput] = [:] }

    static var report = Report()
    /// task 240: intentional black frames of the numbered fixture (fr-expected.json `blackFrames`), nil when absent
    static var blackFrames: ClosedRange<Int>?
    static func check(_ scenario: String, _ name: String, _ v: Verdict, _ d: String) {
        if let why = report.inputDegraded, v == .PASS || v == .FAIL {   // task 229: no verdict from a degraded input session
            report.checks.append(Check(scenario: scenario, name: name, verdict: .INCOMPLETE, detail: "input degraded (\(why)); would be \(v.rawValue): \(d)")); return
        }
        report.checks.append(Check(scenario: scenario, name: name, verdict: v, detail: d))
    }
    static var focusMonitor: KeyboardReadiness.FocusMonitor?
    static let scenarioOrder = ["S1", "S2", "S2b", "S2c", "S3", "S3b", "S3c", "S3d", "S4", "S5a/S5b/S10", "S6-S8,S12", "S6b", "S9", "S11"]
    /// task 237: the 18 scenarios of covercontinuity-v3; task 240: 19 of covercontinuity-v4 (S3d added); task 244: the same 19 in v5 (the S3d
    /// exhaustion subcase is keyed `<path>.exhaustion.*` inside S3d, not a scenario). H3 is a run summary, not a scenario.
    static let scenarioInventory = ["S1", "S2", "S2b", "S2c", "S3", "S3b", "S3c", "S3d", "S4", "S5a", "S5b", "S6", "S6b", "S7", "S8", "S9", "S10", "S11", "S12"]
    /// task 229: after an input failure the remaining scenarios are NOT_RUN (partial evidence is kept).
    static func halted(before next: String) -> Bool {
        guard let why = report.inputDegraded, let i = scenarioOrder.firstIndex(of: next) else { return false }
        for sc in scenarioOrder[i...] { report.checks.append(Check(scenario: sc, name: "notRun", verdict: .NOT_RUN, detail: "input: \(why); remaining scenarios not run")) }
        return true
    }

    // MARK: Run
    static func run(folder: URL) async {
        // task 246 (R-52): this suite's historical contract measures the Split/Undo/Redo still-cover path; keep it on that path (the
        // render-equivalent item-keeping path is measured by SeamlessSplitSelfTest). DEBUG switch only; product behaviour unchanged by it.
        ProjectStore.shared.forceHistoricalEditPathForTest = true
        let s = ProjectStore.shared
        report = Report()
        report.p1FlagEnabled = ProjectStore.productionPreviewP1Enabled
        report.diagnosticsEnabled = SharedFramePreviewDiagnostics.isEnabled
        report.coverLimitMs = Int(ProjectStore.coverRetentionLimitNs / 1_000_000)
        report.scenarioInventory = scenarioInventory
        report.coverRegenerationLimit = ProjectStore.coverRegenerationLimit
        report.decodeHoldCapMs = Int(decodeHoldCapNs / 1_000_000)
        let src = folder.appendingPathComponent("sources")
        let names = ["br-SD709.mp4", "br-SD601.mp4", "fr-SD709.mp4", "fr-SD601.mp4", "fr-tone.wav"]
        var assets: [String: MediaAsset] = [:]
        for n in names {
            let u = src.appendingPathComponent(n)
            guard FileManager.default.fileExists(atPath: u.path) else { report.fixtures[n] = "absent"; continue }
            report.fixtures[n] = BlankReproSelfTest.sha256(u) ?? "unreadable"
            if let a = try? await MediaProbe.inspect(u) { assets[n] = a } else { report.setup.append("\(n): probe failed") }
        }
        let box = OutputBox()
        s.itemCreatedHookForTest = { [box] item, _ in
            let o = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            item.add(o); box.outputs[ObjectIdentifier(item)] = o
        }
        NSApp.activate()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil && s.previewHost?.window != nil }
        guard let w = s.editorWindow, let host = s.previewHost else { report.setup.append("no editor window / preview host"); return finish(folder) }
        w.makeKeyAndOrderFront(nil)
        EditTrace.start()
        let gate = await KeyboardReadiness.establish(s, w)   // task 229: shared readiness gate; no direct-store-action fallback
        report.readiness = gate
        guard gate.ok else {
            report.inputDegraded = "ACTIVATION_FAILED: \(gate.outcome) \(gate.detail)"
            report.setup.append("readiness gate failed: \(gate.outcome) \(gate.detail)")
            _ = halted(before: "S1")
            return finish(folder)
        }
        focusMonitor = KeyboardReadiness.FocusMonitor(window: w)
        report.setup.append("mode.events: real key events after the readiness gate (READY, activation requests \(gate.activationRequests)); no direct fallback")
        let numbered = assets["fr-SD709.mp4"] != nil && assets["fr-SD601.mp4"] != nil
        report.setup.append(numbered ? "identity fixtures: fr- (numbered frames)" : "identity fixtures: br- (static frames; decoded identity NOT_ESTABLISHED)")
        // task 237: the fixture's declared background luma (S11 reference input), read from the verified fixture description
        let backgroundY = (try? JSONSerialization.jsonObject(with: Data(contentsOf: src.appendingPathComponent("fr-expected.json")))).flatMap { $0 as? [String: Any] }
            .flatMap { $0["geometry"] as? [String: Any] }.flatMap { $0["background"] as? Int }
        report.setup.append("fr-expected.json background \(backgroundY.map(String.init) ?? "absent")")
        // task 240: the fixture's intentional black frames (no numbered pattern), from the same verified description
        let black = (try? JSONSerialization.jsonObject(with: Data(contentsOf: src.appendingPathComponent("fr-expected.json")))).flatMap { $0 as? [String: Any] }
            .flatMap { $0["blackFrames"] as? [Int] }
        blackFrames = black.flatMap { $0.count == 2 && $0[0] <= $0[1] ? $0[0]...$0[1] : nil }
        report.setup.append("fr-expected.json blackFrames \(blackFrames.map { "\($0.lowerBound)–\($0.upperBound)" } ?? "absent")")
        let pairs: [(path: String, file: String)] = numbered ? [("P1", "fr-SD709.mp4"), ("legacy", "fr-SD601.mp4")] : [("P1", "br-SD709.mp4"), ("legacy", "br-SD601.mp4")]
        let ctx = Ctx(s: s, host: host, w: w, box: box, assets: assets)
        ctx.focus = focusMonitor

        // S1 ordering, release, retention and identity — per path × state × Split/Undo/Redo
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S1", "\(p.path).setup", .NOT_RUN, "fixture or path unavailable"); continue }
            for st in ["paused", "playing"] {
                for op in ["split", "undo", "redo"] {
                    if st == "paused" { s.seek(to: 150); await ctx.settled() } else { s.seek(to: 60); await ctx.settled(); await ctx.startPlayback() }
                    if op == "split", let c = s.timeline.clips.first?.id { s.select(c) }
                    let r = await ctx.measure("S1", p.path, st, op) { await ctx.send(op) }
                    judgeOrdering("S1", r, numbered: numbered)
                }
                if s.isPlaying { await ctx.key(49, " ", []) }
                await ctx.send("undo"); await ctx.settled()   // back to one clip
            }
        }
        if halted(before: "S2") { return finish(folder) }
        // S2 rapid Split/Undo/Redo/Undo (each key ~50 ms apart through the event queue)
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S2", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            for st in ["paused", "playing"] {
                s.seek(to: 150); await ctx.settled()
                if st == "playing" { await ctx.startPlayback() }
                if let c = s.timeline.clips.first?.id { s.select(c) }
                let r = await ctx.measure("S2", p.path, st, "split,undo,redo,undo", requireNewItem: false) {
                    for op in ["split", "undo", "redo", "undo"] { await ctx.send(op) }
                }
                let ok = r.completed && r.clipsAfter == 1 && !host.isShowingStill && !s.stillReleasePendingForTest && s.appliedGeneration == s.generation
                check("S2", "\(p.path).\(st).finalState", r.completed ? (ok ? .PASS : .FAIL) : .INCOMPLETE,
                      "clips \(r.clipsAfter), still \(host.isShowingStill), pending \(s.stillReleasePendingForTest), applied==gen \(s.appliedGeneration == s.generation)")
                check("S2", "\(p.path).\(st).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand), events \(r.stillEvents)")
                check("S2", "\(p.path).\(st).timeouts", .RECORD, "cover timeouts \(r.timeoutsDelta), stale dropped \(r.staleDroppedDelta)")
                supersessionChecks("S2", "\(p.path).\(st)", r, requireDiscard: false)   // task 229 (H-2)
                if s.isPlaying { await ctx.key(49, " ", []) }
            }
        }
        if halted(before: "S2b") { return finish(folder) }
        await s2bOverlap(ctx, pairs)
        if halted(before: "S2c") { return finish(folder) }
        await s2cTimelineRevalidation(ctx, pairs)
        if halted(before: "S3") { return finish(folder) }
        // S3 (task 244): seek to another frame while the activated edit cover waits for release (rebuild delayed so the cover is still up)
        await s3SeekWhileReleasePending(ctx, pairs, numbered: numbered)
        if halted(before: "S3b") { return finish(folder) }
        await s3bSeekInDecodeWindow(ctx, pairs, numbered: numbered)
        if halted(before: "S3c") { return finish(folder) }
        await s3cCoalescedSeeks(ctx, pairs, numbered: numbered)
        if halted(before: "S3d") { return finish(folder) }
        await s3dDifferentTurnSeeks(ctx, pairs, numbered: numbered)
        if halted(before: "S4") { return finish(folder) }
        // S4 timeline gap: Undo/Redo of a lift with the playhead in the gap (cover must be black: no layers)
        if let a = assets[pairs[0].file], report.p1FlagEnabled {
            let A = UUID(), Bc = UUID()
            let t = try? Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: A)
                .placing(media: a.id, at: 480, videoLane: Lane.videoID, audioLane: nil, clipID: Bc)
            if let t, await ctx.load("P1", t) {
                s.seek(to: 420); await ctx.settled()
                s.select(A); s.deleteSelection(); await ctx.settled()
                for op in ["undo", "redo"] {
                    let r = await ctx.measure("S4", "P1", "paused", op) { await ctx.send(op) }
                    let layers = Set(r.coverLayerCounts)
                    check("S4", "gap.\(op).coverBlack", r.tCoverShowNs == nil ? .FAIL : (layers == [0] ? .PASS : .FAIL), "cover layer counts \(layers.sorted()), show \(r.tCoverShowNs != nil)")
                    check("S4", "gap.\(op).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand)")
                    check("S4", "gap.\(op).release", r.releaseReason == "ready" ? .PASS : .FAIL, "reason \(r.releaseReason ?? "none")")
                }
            } else { check("S4", "setup", .NOT_RUN, "gap timeline unavailable") }
            if numbered {   // intentional black frames inside the numbered fixture (frames 120–149)
                if await ctx.load("P1", single(pairs[0].file, ctx)) {
                    s.seek(to: 135); await ctx.settled()
                    if let c = s.timeline.clips.first?.id { s.select(c) }
                    let r = await ctx.measure("S4", "P1", "paused", "split@black") { await ctx.send("split") }
                    check("S4", "blackFrame.split", .RECORD, "cover layers \(Set(r.coverLayerCounts).sorted()), decoded \(String(describing: r.decodedIndex)) (expected none: black frame), release \(r.releaseReason ?? "none")")
                }
            } else { check("S4", "blackFrame", .NOT_RUN, "numbered fixture absent") }
        } else { check("S4", "setup", .NOT_RUN, "P1 fixture or flag unavailable") }
        if halted(before: "S5a/S5b/S10") { return finish(folder) }
        // S5a / S5b (task 237) and S10 Spectrum continuity (need fr-tone.wav)
        if let v = assets[pairs[0].file], let tone = assets["fr-tone.wav"], report.p1FlagEnabled {
            let V = UUID(), T = UUID(), AL = UUID()
            if let t = try? Timeline().registering(v).registering(tone).addingLane(.audio, name: "Tone", id: AL)
                .placing(media: v.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: V)
                .placing(media: tone.id, at: 0, videoLane: nil, audioLane: AL, clipID: T), await ctx.load("P1", t) {
                s.seek(to: 100); await ctx.settled()
                // S5a (task 237): the video media stays registered and no video clip remains after the Redo. The planner fills the duration from
                // the registered video under a layerless black instruction (plan.hasVideo = true): ready release and intended black output.
                s.select(V); s.deleteSelection(); await ctx.settled()
                _ = await ctx.measure("S5a", "P1", "paused", "undo") { await ctx.send("undo") }
                let r = await ctx.measure("S5a", "P1", "paused", "redo→no video clip", requireNewItem: false) { await ctx.send("redo") }
                let hv = r.trace.last { $0.kind == "apply.releaseCheck" }.flatMap { tf($0, "hasVideo") }
                check("S5a", "planHasVideo", hv == nil ? .INCOMPLETE : (hv == "true" ? .PASS : .FAIL), "apply.releaseCheck hasVideo=\(hv ?? "none"), video clips \(r.clipsAfter)")
                let item = s.player.currentItem
                let vt = item?.tracks.contains { $0.assetTrack?.mediaType == .video } ?? false
                check("S5a", "itemVideoOutput", item == nil ? .INCOMPLETE : (vt && item?.videoComposition != nil ? .PASS : .FAIL), "video track \(vt), videoComposition \(item?.videoComposition != nil)")
                check("S5a", "release", r.releaseReason == "ready" ? .PASS : (r.tCoverShowNs == nil ? .INCOMPLETE : .FAIL), "reason \(r.releaseReason ?? "none"), still now \(host.isShowingStill), events \(r.stillEvents)")
                let layers = Set(r.coverLayerCounts)
                check("S5a", "coverBlack", r.tCoverShowNs == nil ? .FAIL : (layers == [0] ? .PASS : .FAIL), "cover layer counts \(layers.sorted())")
                check("S5a", "blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand)")
                check("S5a", "noSourceContent", !r.outputFrame ? .INCOMPLETE : (r.decodedIndex == nil && r.expectedSourceFrame == nil ? .PASS : .FAIL),
                      "output frame \(r.outputFrame), decoded pattern \(String(describing: r.decodedIndex)) (expected none)")
                check("S5a", "blackOutputValue", .RECORD, "output mean RGB centre \(fmt(ctx.outputMean())), background region \(fmt(ctx.outputMean(region: backgroundRegion))) (no tolerance)")
            } else { check("S5a", "setup", .NOT_RUN, "timeline unavailable") }
            if let t0 = try? Timeline().registering(v).registering(tone).addingLane(.audio, name: "Tone", id: AL)
                .placing(media: v.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: V)
                .placing(media: tone.id, at: 0, videoLane: nil, audioLane: AL, clipID: T),
               let t = try? t0.addingSpectrum(fromAudioClip: T, newLaneName: "SP"), await ctx.load("P1", t) {
                s.seek(to: 100); await ctx.settled()
                let ready = await LaneSelfTest.waitUntil(20) { host.spectrumOverlay.confirmedFrame == s.playhead }
                if ready {
                    s.select(V)
                    let r = await ctx.measure("S10", "P1", "paused", "split") { await ctx.send("split") }
                    let back = await LaneSelfTest.waitUntil(3) { host.spectrumOverlay.confirmedFrame == s.playhead }
                    check("S10", "spectrum.restored", back ? .PASS : .FAIL, "confirmed frame \(String(describing: host.spectrumOverlay.confirmedFrame)) playhead \(s.playhead)")
                    check("S10", "spectrum.gap", .RECORD, "samples without a confirmed Spectrum frame at the playhead: \(r.spectrumUnconfirmedSamples) of \(r.samples)")
                    check("S10", "spectrum.layerTransitions", r.layerTransitions.isEmpty ? .INCOMPLETE : .RECORD, "sampled model layer state (bounded by samples; not physical visibility): \(r.layerTransitions)")
                    check("S10", "spectrum.unconfirmedIntervals", .RECORD, "observation intervals ms [first→last affected sample, previous→next unaffected sample (-1 open), start from command]: \(r.spectrumUnconfirmedIntervalsMs); sampling median \(r.intervalMedianNs / 1000) µs, max \(r.intervalMaxNs / 1000) µs; overlay state, not physical visibility")
                } else { check("S10", "spectrum.setup", .INCOMPLETE, "no confirmed Spectrum frame before the edit") }
            } else { check("S10", "setup", .NOT_RUN, "Spectrum timeline unavailable") }
            await s5bAudioOnly(ctx, tone)
        } else { check("S5a", "setup", .NOT_RUN, "fr-tone.wav absent"); check("S5b", "setup", .NOT_RUN, "fr-tone.wav absent"); check("S10", "spectrum", .NOT_RUN, "fr-tone.wav absent") }
        if halted(before: "S6-S8,S12") { return finish(folder) }
        // S6 timeout, S7 failure, S8 stale supersession, S12 transform path (P1)
        if report.p1FlagEnabled, await ctx.load("P1", single(pairs[0].file, ctx)) {
            s.seek(to: 150); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            var g0 = s.generation
            s.testRebuildDelay[g0 + 1] = 1_600_000_000; s.testRebuildDelay[g0 + 2] = 1_600_000_000
            let r6 = await ctx.measure("S6", "P1", "paused", "split(delayed)", timeout: 4) { await ctx.send("split") }
            s.testRebuildDelay[g0 + 1] = nil; s.testRebuildDelay[g0 + 2] = nil
            let held = r6.tCoverShowNs.flatMap { show in r6.tReleaseNs.map { Int64($0) - Int64(show) } }
            check("S6", "timeout.release", r6.releaseReason == "timeout" && (held ?? 0) >= Int64(ProjectStore.coverRetentionLimitNs) ? .PASS : .FAIL,
                  "reason \(r6.releaseReason ?? "none"), held \(held.map { "\($0 / 1000) µs" } ?? "n/a"), timeouts \(r6.timeoutsDelta)")
            check("S6", "timeout.recovered", r6.completed && !host.isShowingStill ? .PASS : .FAIL, "completed \(r6.completed), still \(host.isShowingStill)")
            check("S6", "timeout.exposure", .RECORD, "blank samples after the timeout release \(r6.blankAfterCommand)")
            await ctx.send("undo"); await ctx.settled()
            g0 = s.generation
            s.testRebuildFailure = [g0 + 1, g0 + 2]
            if let c = s.timeline.clips.first?.id { s.select(c) }
            let r7 = await ctx.measure("S7", "P1", "paused", "split(fail)", requireNewItem: false, timeout: 2) { await ctx.send("split") }
            s.testRebuildFailure = []
            check("S7", "failure.release", r7.releaseReason == "failure" ? .PASS : .FAIL, "reason \(r7.releaseReason ?? "none"), status \(s.statusMessage ?? "nil"), still \(host.isShowingStill)")
            let r7b = await ctx.measure("S7", "P1", "paused", "undo(recover)") { await ctx.send("undo") }
            check("S7", "failure.recovered", r7b.completed && !host.isShowingStill && s.appliedGeneration == s.generation ? .PASS : .FAIL, "completed \(r7b.completed)")
            g0 = s.generation
            s.testRebuildDelay[g0 + 2] = 300_000_000
            if let c = s.timeline.clips.first?.id { s.select(c) }
            let r8 = await ctx.measure("S8", "P1", "paused", "split→undo(superseded)", requireNewItem: false) { await ctx.send("split"); await ctx.send("undo") }
            s.testRebuildDelay[g0 + 2] = nil
            check("S8", "stale.dropped", r8.staleDroppedDelta >= 1 ? .PASS : .FAIL, "stale dropped \(r8.staleDroppedDelta)")
            check("S8", "stale.release", r8.releaseReason == "ready" && r8.timeoutsDelta == 0 ? .PASS : .FAIL, "reason \(r8.releaseReason ?? "none"), timeouts \(r8.timeoutsDelta), events \(r8.stillEvents)")
            check("S8", "stale.final", r8.completed && r8.clipsAfter == 1 && !host.isShowingStill ? .PASS : .FAIL, "clips \(r8.clipsAfter)")
            check("S8", "stale.blank", windowValid(r8) ? (r8.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r8.blankAfterCommand)")
            supersessionChecks("S8", "stale", r8, requireDiscard: true)   // task 229 (H-2)
            if let c = s.timeline.clips.first?.id {
                let r12 = await ctx.measure("S12", "P1", "paused", "setTransform") { s.setTransform(c, ClipTransform(scaleMicro: 500_000, offsetXMilli: 0, offsetYMilli: 0)) }
                check("S12", "transform.release", r12.releaseReason == "ready" ? .PASS : .FAIL, "reason \(r12.releaseReason ?? "none"), events \(r12.stillEvents)")
                check("S12", "transform.blank", windowValid(r12) ? (r12.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r12.blankAfterCommand)")
                _ = await ctx.measure("S12", "P1", "paused", "setTransform(reset)") { s.setTransform(c, nil) }
            }
        } else { check("S6-S8,S12", "setup", .NOT_RUN, "P1 flag or fixture unavailable") }
        if halted(before: "S6b") { return finish(folder) }
        await s6bStaleDeadline(ctx, pairs)
        if halted(before: "S9") { return finish(folder) }
        // S9 subtitle continuity (a clip with a subtitle over the playhead): P1 and, task 237, legacy; timestamped unbound observation intervals
        for p in pairs {
            guard let a = assets[p.file], p.path != "P1" || report.p1FlagEnabled else { check("S9", "\(p.path).setup", .NOT_RUN, "fixture or flag unavailable"); continue }
            let V = UUID(), SL = UUID()
            if let t = try? Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: V)
                .addingLane(.subtitle, name: "S", id: SL, outward: true).addingSubtitle(lane: SL, at: 0, length: 360, text: "COVER 225", style: .default, id: UUID()),
               await ctx.load(p.path, t) {
                s.seek(to: 150); await ctx.settled()
                let bound = await LaneSelfTest.waitUntil(5) { host.subtitleSync?.playerItem === s.player.currentItem }
                s.select(V)
                let r = await ctx.measure("S9", p.path, "paused", "split") { await ctx.send("split") }
                let after = await LaneSelfTest.waitUntil(3) { host.subtitleSync?.playerItem === s.player.currentItem }
                check("S9", "\(p.path).subtitle.reboundAfterRelease", bound ? (after ? .PASS : .FAIL) : .INCOMPLETE, "bound before \(bound), after \(after)")
                check("S9", "\(p.path).subtitle.unbound", .RECORD, "samples with the subtitle layer not bound to the current item: \(r.subtitleUnboundSamples) of \(r.samples)")
                check("S9", "\(p.path).subtitle.layerTransitions", r.layerTransitions.isEmpty ? .INCOMPLETE : .RECORD, "sampled model layer state (bounded by samples; not physical visibility; subtitle visibility is an item-time opacity animation, not observed): \(r.layerTransitions)")
                check("S9", "\(p.path).subtitle.unboundIntervals", .RECORD, "observation intervals ms [first→last affected sample, previous→next unaffected sample (-1 open), start from command]: \(r.subtitleUnboundIntervalsMs); sampling median \(r.intervalMedianNs / 1000) µs, max \(r.intervalMaxNs / 1000) µs; binding state, not physical visibility")
            } else { check("S9", "\(p.path).setup", .NOT_RUN, "subtitle timeline unavailable") }
        }
        if halted(before: "S11") { return finish(folder) }
        // S11 cover vs output colour (RECORD only)
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S11", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            s.seek(to: 150); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            let g0 = s.generation
            s.testRebuildDelay[g0 + 1] = 200_000_000; s.testRebuildDelay[g0 + 2] = 200_000_000
            var stageMean: [Double]?, stageBackground: [Double]?, coverInfo: String?
            let r = await ctx.measure("S11", p.path, "paused", "split(colour)") {
                await ctx.send("split")
                if await ctx.poll(0.3, { host.isShowingStill }), let img = host.stageSnapshot() {
                    stageMean = meanRGB(img); stageBackground = meanRGB(img, region: backgroundRegion)
                    coverInfo = coverImageInfo(host)   // task 240: the cover layer's own image, read while the cover is up
                }
            }
            s.testRebuildDelay[g0 + 1] = nil; s.testRebuildDelay[g0 + 2] = nil
            let outMean = ctx.outputMean(), outBackground = ctx.outputMean(region: backgroundRegion)
            // task 240 (RECORD; absent metadata stays "absent", no default is assumed; no tolerance, no reference selection, no colour correction)
            let pbNow = ctx.outputFrame().0
            check("S11", "\(p.path).outputColorAttachments", pbNow == nil ? .INCOMPLETE : .RECORD,
                  outputColorInfo(pbNow) + "; measurement: BGRA 8-bit bytes read directly from the item video output (conversion from the item's YCbCr/composition to RGB happens inside AVFoundation; its parameters are only what the attachments state)")
            check("S11", "\(p.path).coverImageProperties", coverInfo == nil ? .INCOMPLETE : .RECORD,
                  (coverInfo ?? "cover image not read") + "; boundaries: source YCbCr → RGB inside AVAssetImageGenerator (cover image); cover image → Core Animation → sRGB 8-bit context (stage snapshot values above); the screen is not observed")
            check("S11", "\(p.path).coverVsOutput", stageMean != nil && outMean != nil ? .RECORD : .INCOMPLETE,
                  "cover mean RGB \(fmt(stageMean)), output mean RGB \(fmt(outMean)) (centre 200×200; different colour pipelines: cover = AVAssetImageGenerator + Core Animation, output = item video output); release \(r.releaseReason ?? "none")")
            // task 237: independent reference (fixture definition, not the preview) for the uniform background; RECORD only, no tolerance
            if numbered, let y = backgroundY {
                let ref = backgroundReference(y).map { "\($0.0) \(String(format: "%.2f", $0.1))" }.joined(separator: ", ")
                check("S11", "\(p.path).backgroundReference", stageBackground != nil && outBackground != nil ? .RECORD : .INCOMPLETE,
                      "fixture background Y′ \(y), Cb=Cr=128, 8-bit video range, declared \(p.path == "P1" ? "BT.709 (1/1/1)" : "SMPTE-C/601 (6/1/6)"); reference R′=G′=B′: \(ref); cover \(fmt(stageBackground)) (sRGB 8-bit context), output \(fmt(outBackground)) (BGRA video output); region output x1400–1599 y880–1039")
            } else { check("S11", "\(p.path).backgroundReference", .NOT_ESTABLISHED, "numbered fixture or fr-expected.json background value absent") }
        }
        finish(folder)
    }

    // MARK: task 229 trace-based checks (H-1, H-2, H-3)
    static func tf(_ e: EditTrace.Event, _ k: String) -> String? { KeyboardReadiness.field(e, k) }
    static func traceValid(_ r: OpRecord) -> Bool { r.traceDroppedDelta == 0 && !r.trace.isEmpty }

    /// H-2: superseded reconstructions are rejected, only the current generation replaces/installs, a `ready` release happens only with the
    /// latest generation applied, and no ordinary-edit timeout. Overlapping commands: no isolated +2 rule (transitions are RECORD).
    static func supersessionChecks(_ sc: String, _ k: String, _ r: OpRecord, requireDiscard: Bool, requireReadyRelease: Bool = true) {
        guard traceValid(r) else { check(sc, k + ".trace", .INCOMPLETE, "trace missing or truncated (dropped \(r.traceDroppedDelta))"); return }
        let w = r.trace.filter { $0.t >= r.tCommandNs }
        let starts = w.filter { $0.kind == "rebuild.start" }.compactMap(\.g)
        let installs = w.filter { $0.kind == "rebuild.install" || $0.kind == "rebuild.replaceCall" }
        let installed = Set(w.filter { $0.kind == "rebuild.install" }.compactMap(\.g))
        let discards = w.filter { $0.kind == "rebuild.discard" }.compactMap(\.g)
        let failures = w.filter { $0.kind == "rebuild.failure" }.compactMap(\.g)
        let staleInstall = installs.filter { $0.g != $0.gen }
        check(sc, k + ".noStaleInstall", staleInstall.isEmpty ? .PASS : .FAIL, "replace/install events \(installs.map { "\($0.kind) g\($0.g ?? -1)@gen\($0.gen)" })")
        let unresolved = starts.filter { !installed.contains($0) && !discards.contains($0) && !failures.contains($0) }
        let rejectV: Verdict = !r.completed ? .INCOMPLETE : (unresolved.isEmpty && (!requireDiscard || !discards.isEmpty) ? .PASS : .FAIL)
        check(sc, k + ".supersededRejected", rejectV, "starts \(starts), installed \(installed.sorted()), discarded \(discards), failed \(failures), unresolved \(unresolved), discard required \(requireDiscard)")
        let releases = w.filter { $0.kind == "cover.release" }
        let readyRel = releases.filter { tf($0, "reason") == "ready" }
        let notLatest = readyRel.filter { $0.gen != $0.applied }
        if requireReadyRelease || !readyRel.isEmpty {
            check(sc, k + ".latestCoverOwnership", readyRel.isEmpty ? (r.completed ? .FAIL : .INCOMPLETE) : (notLatest.isEmpty ? .PASS : .FAIL),
                  "ready releases \(readyRel.map { "gen\($0.gen)/applied\($0.applied)" }), all releases \(releases.compactMap { tf($0, "reason") })")
        } else { check(sc, k + ".latestCoverOwnership", .RECORD, "no ready release (cover withdrawn by the fallback); releases \(releases.compactMap { tf($0, "reason") })") }
        let timeouts = releases.filter { tf($0, "reason") == "timeout" }.count + w.filter { $0.kind == "deadline.timeoutDrop" }.count
        check(sc, k + ".noTimeoutRelease", timeouts == 0 ? .PASS : .FAIL, "timeout release/drop events \(timeouts) (an ordinary-edit timeout is a correction failure)")
        check(sc, k + ".generationTransitions", .RECORD, w.filter { $0.kind == "gen" }.map(\.detail).joined(separator: " | "))
    }

    // MARK: task 237 DEBUG decode hold (owner-approved maximum 400 ms)
    static let decodeHoldCapNs: UInt64 = 400_000_000
    /// Holds at most `count` cover decode publications through `InteractivePreview.decodeHoldForTest` (DEBUG only, nil by default).
    /// Hold i ends as soon as `release(i)` is true (checked every 1 ms by suspension; the main actor is never blocked) or at the cap.
    @MainActor final class DecodeHold {
        var remaining: Int, index = 0
        let release: (Int) -> Bool
        init(count: Int, release: @escaping (Int) -> Bool) { remaining = count; self.release = release }
    }
    /// Installs the hold for `body` only and removes it afterwards (finish() removes it as well).
    static func withDecodeHold<T>(_ s: ProjectStore, _ h: DecodeHold, _ body: () async -> T) async -> T {
        s.interactive.decodeHoldForTest = { [h] tok in
            guard h.remaining > 0 else { return }
            h.remaining -= 1
            let i = h.index; h.index += 1
            let t0 = DispatchTime.now().uptimeNanoseconds, end = t0 &+ decodeHoldCapNs
            EditTrace.record("test.holdBegin", detail: "token=\(tok) index=\(i)")
            var why = "cap"
            while DispatchTime.now().uptimeNanoseconds < end {
                if h.release(i) { why = "event"; break }
                try? await Task.sleep(nanoseconds: 1_000_000)
            }
            EditTrace.record("test.holdEnd", detail: "token=\(tok) index=\(i) heldNs=\(DispatchTime.now().uptimeNanoseconds - t0) released=\(why)")
        }
        let r = await body()
        s.interactive.decodeHoldForTest = nil
        return r
    }
    static func holdText(_ r: OpRecord) -> String {
        "artificial DEBUG decode hold ns \(r.artificialHoldNs) (cap \(decodeHoldCapNs / 1_000_000) ms; deliberately delayed operation, excluded from timing comparisons): \(r.trace.filter { $0.kind.hasPrefix("test.hold") }.map(\.detail))"
    }
    static func events(_ w: [EditTrace.Event], _ kind: String) -> [EditTrace.Event] { w.filter { $0.kind == kind } }
    static func countSince(_ mark: Int, _ kind: String) -> Int { EditTrace.since(mark).filter { $0.kind == kind }.count }

    /// S2b (H-2, task 237): a second real-key edit while the first edit's cover is still unpublished (first decode publication held, DEBUG, ≤ 400 ms).
    /// Variant `splitDelete` (owner-approved method): Split, then Delete of the right part. Static review (task 237) found that Delete is
    /// `deleteSelection` → `commit` → `timelineChanged()` (direct rebuild, no cover request), so this variant exercises timeline revalidation of the
    /// first cover, not a second cover request. Variant `undoUndo` (added for the request-supersession evidence, reported for owner acceptance): two
    /// prior Splits, then Undo, Undo; both Undos change the video inputs of the installed item and take the cover path, so the second creates a second
    /// cover request while the first is held. A variant whose window was not reached is NOT_EXERCISED (never PASS).
    static func s2bOverlap(_ ctx: Ctx, _ pairs: [(path: String, file: String)]) async {
        let s = ctx.s
        for p in pairs {
            // splitDelete
            splitDelete: if await ctx.load(p.path, single(p.file, ctx)) {
                s.seek(to: 170); await ctx.settled()
                if let c = s.timeline.clips.first?.id { s.select(c) }
                let k = "\(p.path).splitDelete"
                var queued = false
                var delNs: Int64?   // task 244: the posted Delete's timestamp as KeyMatch integer nanoseconds (attribution of its key.route records)
                let mark0 = EditTrace.count
                let hold = DecodeHold(count: 1) { _ in EditTrace.since(mark0).contains { $0.kind == "key.route" && tf($0, "code") == "51" && tf($0, "result") == "consumed" } }
                let r = await withDecodeHold(s, hold) {
                    await ctx.measure("S2b", p.path, "paused", "split→delete(in held cover decode)", requireNewItem: false) {
                        let mark = EditTrace.count
                        guard let k1 = ctx.post(40, "k", [.command]) else { return }
                        _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                        let ev = EditTrace.since(mark)
                        var k2: (ts: TimeInterval, mark: Int, mods: NSEvent.ModifierFlags, op: Int)?
                        if ev.contains(where: { $0.kind == "cover.decodeBegin" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) {
                            k2 = ctx.post(51, "\u{7F}", []); queued = k2 != nil; delNs = k2.flatMap { KeyMatch.nanoseconds($0.ts) }
                        }
                        await LaneSelfTest.settle()
                        ctx.verify(40, k1)
                        if let k2 { ctx.verify(51, k2) }
                    }
                }
                let w = r.trace.filter { $0.t >= r.tCommandNs }
                let reqs = events(w, "cover.request").compactMap(\.request)
                let req1 = reqs.first
                let begin1 = events(w, "cover.decodeBegin").first
                // task 244: timing reference = the Delete's routing begin (its consumed record is written when the handler returns, after the
                // synchronous revalidation). Both records must belong to the one posted event: code 51, its timestamp under the KeyMatch contract
                // (posted = truncated integer ns, record = exactly that integer ns; G4 cycle 1 showed the record's bits differ from the posted
                // Double's bits on P1), one begin and one consumed with the same ts bits, same layer and modifiers (none), same operation, begin first.
                let delRoutes = w.filter { $0.kind == "key.route" && tf($0, "code") == "51" && delNs != nil && KeyMatch.parse($0)?.ns == delNs }
                let delBegins = delRoutes.filter { tf($0, "result") == "begin" }, delDone = delRoutes.filter { tf($0, "result") == "consumed" }
                let delAttributed = delBegins.count == 1 && delDone.count == 1 && tf(delBegins[0], "ts") == tf(delDone[0], "ts")
                    && tf(delBegins[0], "layer") != nil && tf(delBegins[0], "layer") == tf(delDone[0], "layer")
                    && tf(delBegins[0], "mods") == "0" && tf(delDone[0], "mods") == "0" && delBegins[0].op == delDone[0].op
                    && delBegins[0].seq < delDone[0].seq && delBegins[0].t <= delDone[0].t
                let del = delAttributed ? delBegins.first : nil
                let acts = events(w, "cover.activate")
                let act1 = acts.first { $0.request == req1 }, rej1 = events(w, "cover.reject").first { $0.request == req1 }
                check("S2b", "\(k).decodeHold", .RECORD, holdText(r))
                check("S2b", "\(k).deleteAnchor", !queued ? .NOT_EXERCISED : (delAttributed ? .PASS : .FAIL),
                      "posted ns \(delNs.map(String.init) ?? "none"); begin records \(delBegins.map { "seq\($0.seq) \($0.detail)" }), consumed records \(delDone.map { "seq\($0.seq) \($0.detail)" })"
                      + (delAttributed ? ", begin→consumed \((Int64(delDone[0].t) - Int64(delBegins[0].t)) / 1000) µs" : ""))
                s2bCommon(k, r, ctx, clipsExpected: 1)
                guard queued, let req1, let begin1, let del, begin1.t < del.t, act1.map({ $0.t > del.t }) ?? true else {
                    let why = "Delete not routed inside the first cover's unpublished window (queued \(queued), requests \(reqs), attributed Delete begin \(del != nil), first activation \(act1 != nil))"
                    for n in ["overlapExercised", "secondEditPath", "firstRequestSuperseded", "timelineRevalidatedImmediately", "noUncoveredRebuildBeforeCover",
                              "noObsoleteActivation", "staleCallbackHarmless", "latestFrame",
                              "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] { check("S2b", "\(k).\(n)", .NOT_EXERCISED, why) }
                    break splitDelete
                }
                check("S2b", "\(k).overlapExercised", .RECORD, "Delete routing began \((Int64(del.t) - Int64(begin1.t)) / 1000) µs after request \(req1)'s decode began; first activation \(act1.map { "\($0.t)" } ?? "none")")
                check("S2b", "\(k).secondEditPath", .RECORD, "direct rebuild events \(events(w, "edit.directRebuild").count), cover requests \(reqs) (Delete = commit → timelineChanged: no second cover request by design)")
                // task 240: the Delete's timeline change revalidates the unpublished first cover at once (not at its decode completion)
                let reval1 = events(w, "cover.revalidate").first { $0.request == req1 && $0.t >= del.t }
                let regenT = events(w, "cover.regenerate").first { tf($0, "replaced") == "\(req1)" && tf($0, "reason") == "timeline" }
                check("S2b", "\(k).firstRequestSuperseded", act1 != nil ? .FAIL : (rej1 != nil || reval1 != nil ? .PASS : .INCOMPLETE),
                      "request \(req1): immediate revalidation \(reval1?.detail ?? "none"), completion rejection \(rej1?.detail ?? "none"), activations \(acts.map { "r\($0.request ?? -1) \($0.detail)" })")
                let revalOrdered = reval1.flatMap { a in regenT.map { $0.t >= a.t } } ?? false
                check("S2b", "\(k).timelineRevalidatedImmediately", revalOrdered && rej1 == nil ? .PASS : .FAIL,
                      "revalidate \(reval1?.detail ?? "none"), regeneration \(regenT?.detail ?? "none"), completion rejection of request \(req1) \(rej1?.detail ?? "none") (expected none)")
                let firstAct = acts.first { $0.t > del.t }
                let earlyStarts = events(w, "rebuild.start").filter { e in e.t > del.t && (firstAct.map { e.t < $0.t } ?? true) }
                check("S2b", "\(k).noUncoveredRebuildBeforeCover", !r.completed ? .INCOMPLETE : (firstAct != nil && earlyStarts.isEmpty ? .PASS : .FAIL),
                      "rebuild starts after the Delete and before the first activation \(earlyStarts.compactMap(\.g)), first activation after the Delete \(firstAct?.detail ?? "none")")
                check("S2b", "\(k).noObsoleteActivation", acts.allSatisfy { $0.request != req1 } ? .PASS : .FAIL,
                      "activations \(acts.map(\.detail)), regenerations \(events(w, "cover.regenerate").map(\.detail)), fallbacks \(events(w, "cover.fallback").map(\.detail))")
                let fromReq1 = events(w, "cover.releaseTarget").filter { $0.request == req1 }
                check("S2b", "\(k).staleCallbackHarmless", fromReq1.isEmpty ? .PASS : .FAIL, "release targets set by request \(req1): \(fromReq1.count); callbacks \(events(w, "cover.callback").map { "r\($0.request ?? -1) \($0.detail)" })")
                s2bFrame(k, r)
                supersessionChecks("S2b", k, r, requireDiscard: false)
            } else { check("S2b", "\(p.path).splitDelete.setup", .NOT_RUN, "unavailable") }
            // undoUndo
            if await ctx.load(p.path, single(p.file, ctx)) {
                s.seek(to: 100); await ctx.settled()
                if let c = s.timeline.clips.first?.id { s.select(c) }
                await ctx.send("split"); await ctx.settled()
                s.seek(to: 200); await ctx.settled()
                await ctx.send("split"); await ctx.settled()
                s.seek(to: 100); await ctx.settled()   // task 240: final frame 100, outside the fixture's intentional black band (T238 read 130 = black)
                let k = "\(p.path).undoUndo"
                guard s.timeline.clips.count == 3 else { check("S2b", "\(k).setup", .NOT_RUN, "two setup Splits did not give three clips (\(s.timeline.clips.count))"); continue }
                var queued = false
                let mark0 = EditTrace.count
                let hold = DecodeHold(count: 1) { _ in countSince(mark0, "cover.request") >= 2 }
                let r = await withDecodeHold(s, hold) {
                    await ctx.measure("S2b", p.path, "paused", "undo→undo(in held cover decode)", requireNewItem: false) {
                        let mark = EditTrace.count
                        guard let k1 = ctx.post(6, "z", [.command]) else { return }
                        _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                        let ev = EditTrace.since(mark)
                        var k2: (ts: TimeInterval, mark: Int, mods: NSEvent.ModifierFlags, op: Int)?
                        if ev.contains(where: { $0.kind == "cover.decodeBegin" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) {
                            k2 = ctx.post(6, "z", [.command]); queued = k2 != nil
                        }
                        await LaneSelfTest.settle()
                        ctx.verify(6, k1)
                        if let k2 { ctx.verify(6, k2) }
                    }
                }
                let w = r.trace.filter { $0.t >= r.tCommandNs }
                let reqs = events(w, "cover.request").compactMap(\.request)
                let req1 = reqs.first, req2 = reqs.dropFirst().first
                let begin1 = events(w, "cover.decodeBegin").first
                let req2Event = events(w, "cover.request").first { $0.request == req2 && req2 != nil }
                let acts = events(w, "cover.activate")
                let act1 = acts.first { $0.request == req1 }
                let cb1 = events(w, "cover.callback").first { $0.request == req1 && req1 != nil }
                check("S2b", "\(k).decodeHold", .RECORD, holdText(r))
                s2bCommon(k, r, ctx, clipsExpected: 1)
                guard queued, let req1, let req2Event, let begin1, begin1.t < req2Event.t, act1.map({ $0.t > req2Event.t }) ?? true else {
                    let why = "second Undo's cover request not recorded inside the first cover's unpublished window (queued \(queued), requests \(reqs), first activation \(act1 != nil))"
                    for n in ["overlapExercised", "firstRequestSuperseded", "noObsoleteActivation", "staleCallbackIgnored", "latestFrame",
                              "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] { check("S2b", "\(k).\(n)", .NOT_EXERCISED, why) }
                    continue
                }
                check("S2b", "\(k).overlapExercised", .RECORD, "request \(req2Event.request ?? -1) recorded \((Int64(req2Event.t) - Int64(begin1.t)) / 1000) µs after request \(req1)'s decode began; first activation \(act1.map { "\($0.t)" } ?? "none")")
                check("S2b", "\(k).firstRequestSuperseded", act1 == nil ? .PASS : .FAIL, "activations \(acts.map { "r\($0.request ?? -1) \($0.detail)" })")
                let latest = acts.last?.request
                check("S2b", "\(k).noObsoleteActivation", acts.isEmpty ? (r.completed ? .FAIL : .INCOMPLETE) : (acts.allSatisfy { $0.request == latest && $0.request != req1 } ? .PASS : .FAIL),
                      "activations by request \(acts.compactMap(\.request)), rejections \(events(w, "cover.reject").map(\.detail))")
                let fromReq1 = events(w, "cover.releaseTarget").filter { $0.request == req1 }
                check("S2b", "\(k).staleCallbackIgnored", (cb1 == nil || tf(cb1!, "current") != "\(req1)") && fromReq1.isEmpty ? .PASS : .FAIL,
                      "request \(req1) callback \(cb1?.detail ?? "none"); release targets set by it \(fromReq1.count)")
                s2bFrame(k, r)
                supersessionChecks("S2b", k, r, requireDiscard: false)
            } else { check("S2b", "\(p.path).undoUndo.setup", .NOT_RUN, "unavailable") }
        }
    }
    static func s2bCommon(_ k: String, _ r: OpRecord, _ ctx: Ctx, clipsExpected: Int) {
        let s = ctx.s
        let finalOK = r.completed && r.clipsAfter == clipsExpected && !ctx.host.isShowingStill && !s.stillReleasePendingForTest && s.appliedGeneration == s.generation
        check("S2b", "\(k).finalState", r.completed ? (finalOK ? .PASS : .FAIL) : .INCOMPLETE,
              "clips \(r.clipsAfter) (expected \(clipsExpected)), still \(ctx.host.isShowingStill), pending \(s.stillReleasePendingForTest), applied==gen \(s.appliedGeneration == s.generation)")
        check("S2b", "\(k).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand), events \(r.stillEvents)")
    }
    /// task 240: decoded output evidence only from the current item's output with applied == generation and display time == playhead time. A frame in
    /// the fixture's intentional black band carries no pattern: NOT_ESTABLISHED (absence of a pattern is never numbered-frame evidence). No clip at
    /// the playhead (splitDelete): no source pattern expected.
    static func s2bFrame(_ k: String, _ r: OpRecord) {
        let d = "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame)) (nil = no clip at the playhead), item \(r.itemTimeAfter) expected \(r.expectedTime), output display \(r.outputDisplayTime) matches playhead \(String(describing: r.outputDisplayMatchesPlayhead)), applied/gen at read \(r.outputAppliedGeneration)/\(r.outputGeneration), current-item output \(r.outputFrame)"
        let owned = r.outputFrame && r.outputAppliedGeneration == r.outputGeneration && r.outputDisplayMatchesPlayhead == true
        let v: Verdict
        if !r.completed { v = .INCOMPLETE }
        else if let e = r.expectedSourceFrame, let b = blackFrames, b.contains(e) { v = .NOT_ESTABLISHED }
        else if !owned { v = .INCOMPLETE }
        else if r.expectedSourceFrame == nil { v = r.decodedIndex == nil ? .PASS : .FAIL }
        else { v = r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL) }
        check("S2b", "\(k).latestFrame", v, d + (v == .NOT_ESTABLISHED ? " — expected frame inside the intentional black band: no numbered evidence" : ""))
    }

    /// S2c (task 237, timeline revalidation with an unchanged frame): Undo while the Split cover is held unpublished (DEBUG, ≤ 400 ms, released
    /// when the Undo's direct rebuild is recorded). Undo returns to the installed video inputs and takes the direct rebuild path (T235 S2b), so the
    /// held Split cover now belongs to an obsolete timeline at the same frame. Expected: rejection (reason timeline), one regeneration for the current
    /// timeline, activation of that regenerated cover, no ordinary-edit timeout.
    static func s2cTimelineRevalidation(_ ctx: Ctx, _ pairs: [(path: String, file: String)]) async {
        let s = ctx.s
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S2c", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            s.seek(to: 160); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            var queued = false
            let mark0 = EditTrace.count
            let hold = DecodeHold(count: 1) { _ in countSince(mark0, "edit.directRebuild") >= 1 || countSince(mark0, "cover.request") >= 2 }
            let r = await withDecodeHold(s, hold) {
                await ctx.measure("S2c", p.path, "paused", "split→undo(held cover, same frame)", requireNewItem: false) {
                    let mark = EditTrace.count
                    guard let k1 = ctx.post(40, "k", [.command]) else { return }
                    _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                    let ev = EditTrace.since(mark)
                    var k2: (ts: TimeInterval, mark: Int, mods: NSEvent.ModifierFlags, op: Int)?
                    if ev.contains(where: { $0.kind == "cover.decodeBegin" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) {
                        k2 = ctx.post(6, "z", [.command]); queued = k2 != nil
                    }
                    await LaneSelfTest.settle()
                    ctx.verify(40, k1)
                    if let k2 { ctx.verify(6, k2) }
                }
            }
            let w = r.trace.filter { $0.t >= r.tCommandNs }
            let req1 = events(w, "cover.request").first?.request
            let undo = events(w, "edit.undo").first, direct = events(w, "edit.directRebuild").first
            let acts = events(w, "cover.activate")
            let act1 = acts.first { $0.request == req1 }
            let rej1 = events(w, "cover.reject").first { $0.request == req1 }
            let regen = events(w, "cover.regenerate"), fallbacks = events(w, "cover.fallback")
            check("S2c", "\(p.path).decodeHold", .RECORD, holdText(r))
            let finalOK = r.completed && r.clipsAfter == 1 && !ctx.host.isShowingStill && !s.stillReleasePendingForTest && s.appliedGeneration == s.generation
            check("S2c", "\(p.path).finalState", r.completed ? (finalOK ? .PASS : .FAIL) : .INCOMPLETE,
                  "clips \(r.clipsAfter), still \(ctx.host.isShowingStill), pending \(s.stillReleasePendingForTest), applied==gen \(s.appliedGeneration == s.generation)")
            check("S2c", "\(p.path).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand), events \(r.stillEvents)")
            guard queued, let req1, let undo, direct != nil, act1.map({ $0.t > undo.t }) ?? true else {
                let why = "Undo not recorded on the direct path before the first activation (queued \(queued), undo \(undo != nil), direct \(direct != nil), first activation \(act1 != nil))"
                for n in ["timelineRevalidated", "regenerationBounded", "coverContinuity", "latestFrame", "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] {
                    check("S2c", "\(p.path).\(n)", .NOT_EXERCISED, why)
                }
                continue
            }
            // task 240: the Undo's timeline change (same playhead frame) revalidates the unpublished Split cover at once, before its decode completes
            let reval1 = events(w, "cover.revalidate").first { $0.request == req1 && $0.t >= undo.t }
            let regenT = regen.first { tf($0, "replaced") == "\(req1)" && tf($0, "reason") == "timeline" }
            check("S2c", "\(p.path).timelineRevalidated", act1 != nil ? .FAIL : (reval1 != nil && regenT != nil && rej1 == nil ? .PASS : .FAIL),
                  "request \(req1): immediate revalidation \(reval1?.detail ?? "none"), regeneration \(regenT?.detail ?? "none"), completion rejection \(rej1?.detail ?? "none") (expected none), activation \(act1?.detail ?? "none")")
            check("S2c", "\(p.path).regenerationBounded", regen.count <= ProjectStore.coverRegenerationLimit ? .PASS : .FAIL, "regenerations \(regen.map(\.detail))")
            let good = acts.filter { $0.request != req1 && tf($0, "frame") == "160" }
            check("S2c", "\(p.path).coverContinuity", !r.completed ? .INCOMPLETE : (!good.isEmpty && fallbacks.isEmpty ? .PASS : .FAIL),
                  "regenerated activations \(good.map(\.detail)), fallbacks \(fallbacks.map(\.detail))")
            check("S2c", "\(p.path).latestFrame", !r.completed ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL),
                  "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame)), item \(r.itemTimeAfter) expected \(r.expectedTime)")
            supersessionChecks("S2c", p.path, r, requireDiscard: false)
        }
    }

    /// S3b (H-1, task 237): a different-frame seek right after the edit entered cover decoding (`cover.decodeBegin`), before any activation.
    /// The decode publication is held (DEBUG, ≤ 400 ms) until the seek is recorded, so the seek cannot lose the race to publication.
    /// Evidence is the activation record (`cover.activate frame=`), written immediately before the stage is shown. Expected: no activation for any
    /// frame but 200, at most one regeneration, a cover at 200 (continuity), no fallback, no stale install, no timeout, blank 0, decoded 200.
    /// Cover pixels and the physical screen are not observed.
    static func s3bSeekInDecodeWindow(_ ctx: Ctx, _ pairs: [(path: String, file: String)], numbered: Bool) async {
        let s = ctx.s
        let target = 200
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S3b", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            s.seek(to: 90); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            var seekSent = false
            let mark0 = EditTrace.count
            let hold = DecodeHold(count: 1) { _ in EditTrace.since(mark0).contains { $0.kind == "seek.request" && tf($0, "to") == "\(target)" } }
            let r = await withDecodeHold(s, hold) {
                await ctx.measure("S3b", p.path, "paused", "split+seek(in cover decode window)") {
                    let mark = EditTrace.count
                    guard let k = ctx.post(40, "k", [.command]) else { return }
                    _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                    let ev = EditTrace.since(mark)
                    if ev.contains(where: { $0.kind == "cover.decodeBegin" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) { s.seek(to: target); seekSent = true }
                    await LaneSelfTest.settle()
                    ctx.verify(40, k)
                }
            }
            let w = r.trace.filter { $0.t >= r.tCommandNs }
            let begin = events(w, "cover.decodeBegin").first
            let seekReq = w.first { $0.kind == "seek.request" && tf($0, "to") == "\(target)" }
            check("S3b", "\(p.path).release", .RECORD, "reason \(r.releaseReason ?? "none"), events \(r.stillEvents), blank samples \(r.blankAfterCommand)")
            check("S3b", "\(p.path).decodeHold", .RECORD, holdText(r))
            guard seekSent, let begin, let seekReq, begin.t < seekReq.t,
                  !w.contains(where: { ($0.kind == "cover.show" || $0.kind == "cover.activate") && $0.t < seekReq.t }) else {
                let why = "seek did not land in the decode window (sent \(seekSent), decodeBegin \(begin != nil), seek \(seekReq != nil))"
                for n in ["obsoleteCoverNotShown", "regenerationBounded", "coverContinuity", "blank", "finalFrameLatestSeek", "decodedIdentity",
                          "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] { check("S3b", "\(p.path).\(n)", .NOT_EXERCISED, why) }
                continue
            }
            let after = w.filter { $0.t > seekReq.t }
            let acts = events(after, "cover.activate"), shows = events(after, "cover.show")
            let wrong = acts.filter { tf($0, "frame") != "\(target)" }
            check("S3b", "\(p.path).obsoleteCoverNotShown", wrong.isEmpty && shows.count <= acts.count ? .PASS : .FAIL,
                  "seek \((Int64(seekReq.t) - Int64(begin.t)) / 1000) µs after decode begin (frame \(tf(begin, "frame") ?? "?")); activations after the seek \(acts.map { tf($0, "frame") ?? "?" }), stage shows after the seek \(shows.count), rejections \(events(w, "cover.reject").map { tf($0, "reason") ?? "?" })")
            let regen = events(w, "cover.regenerate"), fallbacks = events(w, "cover.fallback")
            check("S3b", "\(p.path).regenerationBounded", regen.count <= ProjectStore.coverRegenerationLimit ? .PASS : .FAIL, "regenerations \(regen.map(\.detail))")
            check("S3b", "\(p.path).coverContinuity", !r.completed ? .INCOMPLETE : (acts.contains { tf($0, "frame") == "\(target)" } && fallbacks.isEmpty ? .PASS : .FAIL),
                  "activation at \(target): \(acts.contains { tf($0, "frame") == "\(target)" }), fallbacks \(fallbacks.map(\.detail))")
            check("S3b", "\(p.path).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand), max interval \(r.intervalMaxNs / 1000) µs")
            check("S3b", "\(p.path).finalFrameLatestSeek", r.completed ? (r.itemTimeAfter == r.expectedTime && s.playhead == target ? .PASS : .FAIL) : .INCOMPLETE,
                  "item \(r.itemTimeAfter) expected \(r.expectedTime) playhead \(s.playhead)")
            if numbered {
                check("S3b", "\(p.path).decodedIdentity", r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL),
                      "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame))")
            } else { check("S3b", "\(p.path).decodedIdentity", .NOT_ESTABLISHED, "static fixture: every frame identical") }
            supersessionChecks("S3b", p.path, r, requireDiscard: false)
        }
    }

    /// S3c (task 240, same-turn coalescing; T238 S3c observed the task 237 fallback, blank 7/2): seek 80→210 then 210→260 as two consecutive
    /// synchronous calls (no suspension between them: one main-actor turn) while the edit cover's first decode is held unpublished (DEBUG, ≤ 400 ms,
    /// released by the recorded second seek). Turn evidence: the retarget is scheduled at the first seek, the second seek is recorded as coalesced into
    /// the same retarget, and no retarget application or regeneration lies between the two seeks. Expected: exactly one regeneration and it targets
    /// 260 (no decode or activation for 210), only a 260 cover activates, ready release, no fallback, no stale install, no ordinary timeout, blank 0,
    /// final item and decoded output 260.
    static func s3cCoalescedSeeks(_ ctx: Ctx, _ pairs: [(path: String, file: String)], numbered: Bool) async {
        let s = ctx.s
        let first = 210, second = 260
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S3c", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            s.seek(to: 80); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            var sameTurn = false
            let mark0 = EditTrace.count
            let hold = DecodeHold(count: 1) { _ in EditTrace.since(mark0).contains { $0.kind == "seek.request" && tf($0, "to") == "\(second)" } }
            let r = await withDecodeHold(s, hold) {
                await ctx.measure("S3c", p.path, "paused", "split+seek+seek(same turn, coalesced)") {
                    let mark = EditTrace.count
                    guard let k = ctx.post(40, "k", [.command]) else { return }
                    _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                    let ev = EditTrace.since(mark)
                    if ev.contains(where: { $0.kind == "cover.decodeBegin" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) {
                        s.seek(to: first); s.seek(to: second); sameTurn = true   // no await between the two calls
                    }
                    await LaneSelfTest.settle()
                    ctx.verify(40, k)
                }
            }
            let w = r.trace.filter { $0.t >= r.tCommandNs }
            let seek1 = w.first { $0.kind == "seek.request" && tf($0, "to") == "\(first)" }, seek2 = w.first { $0.kind == "seek.request" && tf($0, "to") == "\(second)" }
            let sched = events(w, "cover.retargetScheduled"), coal = events(w, "cover.coalesce"), applied = events(w, "cover.retargetApply"), discarded = events(w, "cover.retargetDiscard")
            let regen = events(w, "cover.regenerate"), fb = events(w, "cover.fallback")
            check("S3c", "\(p.path).decodeHold", .RECORD, holdText(r))
            check("S3c", "\(p.path).coalescingTrace", .RECORD, "scheduled \(sched.map(\.detail)), coalesced \(coal.map(\.detail)), applied \(applied.map(\.detail)), discarded \(discarded.map(\.detail)), regenerations \(regen.map(\.detail)), fallbacks \(fb.map(\.detail))")
            guard sameTurn, let seek1, let seek2, seek1.t <= seek2.t, let sc = sched.first, sc.t >= seek1.t, sc.t <= seek2.t,
                  !w.contains(where: { ($0.kind == "cover.show" || $0.kind == "cover.activate") && $0.t < seek2.t }),
                  !w.contains(where: { ($0.kind == "cover.retargetApply" || $0.kind == "cover.regenerate") && $0.t > seek1.t && $0.t < seek2.t }) else {
                let why = "the two seeks did not land in one turn inside the unpublished decode window (same-turn calls \(sameTurn), seeks \(seek1 != nil)/\(seek2 != nil), scheduled \(sched.count))"
                for n in ["coalesced", "intermediateTargetSkipped", "regenerationToLatest", "latestCoverActivated", "noFallback", "noObsoleteActivation", "release", "blank",
                          "finalFrameLatestSeek", "decodedIdentity", "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] {
                    check("S3c", "\(p.path).\(n)", .NOT_EXERCISED, why)
                }
                continue
            }
            let tok = tf(sc, "retarget")
            let coalescedSecond = coal.contains { $0.request == sc.request && tf($0, "retarget") == tok && tf($0, "toPlayhead") == "\(second)" && $0.t >= seek2.t }
            check("S3c", "\(p.path).coalesced", sched.count == 1 && coalescedSecond ? .PASS : .FAIL,
                  "one retarget scheduled at the first seek (\(sched.count)), second seek coalesced into retarget \(tok ?? "?"): \(coalescedSecond)")
            let mid = w.filter { ($0.kind == "cover.decodeBegin" || $0.kind == "cover.activate") && tf($0, "frame") == "\(first)" } + regen.filter { tf($0, "toPlayhead") == "\(first)" }
            check("S3c", "\(p.path).intermediateTargetSkipped", mid.isEmpty ? .PASS : .FAIL, "decodes/activations/regenerations for \(first): \(mid.map { "\($0.kind) \($0.detail)" })")
            check("S3c", "\(p.path).regenerationToLatest", regen.count == 1 && tf(regen[0], "toPlayhead") == "\(second)" && tf(regen[0], "count") == "1" && tf(regen[0], "reason") == "seek" ? .PASS : .FAIL,
                  "regenerations \(regen.map(\.detail)) (limit \(ProjectStore.coverRegenerationLimit))")
            let acts = events(w, "cover.activate").filter { $0.t > seek2.t }, shows = events(w, "cover.show").filter { $0.t > seek2.t }
            let latestReq = regen.last?.request
            check("S3c", "\(p.path).latestCoverActivated", !r.completed ? .INCOMPLETE : (acts.contains { tf($0, "frame") == "\(second)" && $0.request == latestReq && latestReq != nil } ? .PASS : .FAIL),
                  "activations after the second seek \(acts.map { "r\($0.request ?? -1) \($0.detail)" }), regenerated request \(latestReq.map(String.init) ?? "none")")
            check("S3c", "\(p.path).noFallback", fb.isEmpty ? .PASS : .FAIL, "fallbacks \(fb.map(\.detail)), drops \(events(w, "cover.drop").map(\.detail))")
            check("S3c", "\(p.path).noObsoleteActivation", acts.allSatisfy { tf($0, "frame") == "\(second)" } && shows.count <= acts.count ? .PASS : .FAIL,
                  "activations after the second seek \(acts.map(\.detail)), stage shows \(shows.count)")
            check("S3c", "\(p.path).release", r.releaseReason == "ready" ? .PASS : (r.completed ? .FAIL : .INCOMPLETE), "reason \(r.releaseReason ?? "none"), events \(r.stillEvents)")
            check("S3c", "\(p.path).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE,
                  "blank-proxy samples \(r.blankAfterCommand) of \(r.samples), max interval \(r.intervalMaxNs / 1000) µs (T238 S3c under the task 237 fallback: 7/2)")
            check("S3c", "\(p.path).finalFrameLatestSeek", r.completed ? (r.itemTimeAfter == r.expectedTime && s.playhead == second ? .PASS : .FAIL) : .INCOMPLETE,
                  "item \(r.itemTimeAfter) expected \(r.expectedTime) playhead \(s.playhead)")
            if numbered {
                check("S3c", "\(p.path).decodedIdentity", r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL),
                      "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame))")
            } else { check("S3c", "\(p.path).decodedIdentity", .NOT_ESTABLISHED, "static fixture: every frame identical") }
            supersessionChecks("S3c", p.path, r, requireDiscard: false)
        }
    }

    /// S3 (task 244; T238/T243: the cover was dropped, blank 10/4): Split, then — once its cover is activated and waits for release (the
    /// replacement rebuild is delayed 400 ms, DEBUG) — a seek 90→200. Race evidence: the Split cover's activation precedes the seek, and the seek
    /// record shows the stage up and a release pending. Expected: one deferred retarget (`phase=releasePending`), exactly one regeneration to 200
    /// (count 1, reason seek), only a 200 cover activates afterwards, no fallback or drop, the delayed rebuild of the obsolete generation is
    /// discarded (not installed), ready release with the latest generation, no deadline re-armed after the seek (1000 ms contract not extended),
    /// no ordinary timeout, blank 0, final item and decoded output 200. The test waits (≤ 0.6 s) inside the window until every rebuild started
    /// since the Split has resolved, so the discard is observed.
    static func s3SeekWhileReleasePending(_ ctx: Ctx, _ pairs: [(path: String, file: String)], numbered: Bool) async {
        let s = ctx.s, host = ctx.host
        let start = 90, target = 200
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S3", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            s.seek(to: start); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            let g0 = s.generation
            s.testRebuildDelay[g0 + 1] = 400_000_000; s.testRebuildDelay[g0 + 2] = 400_000_000
            var sent = false
            let r = await ctx.measure("S3", p.path, "paused", "split+seek(cover waiting for release)") {
                let mark = EditTrace.count
                await ctx.send("split")
                _ = await ctx.poll(0.3) { host.isShowingStill && s.stillReleasePendingForTest }
                if host.isShowingStill && s.stillReleasePendingForTest { s.seek(to: target); sent = true }
                _ = await ctx.poll(0.6) {
                    let ev = EditTrace.since(mark)
                    let started = Set(ev.filter { $0.kind == "rebuild.start" }.compactMap(\.g))
                    let resolved = Set(ev.filter { $0.kind == "rebuild.install" || $0.kind == "rebuild.discard" || $0.kind == "rebuild.failure" }.compactMap(\.g))
                    return started.isSubset(of: resolved)
                }
            }
            s.testRebuildDelay[g0 + 1] = nil; s.testRebuildDelay[g0 + 2] = nil
            let w = r.trace.filter { $0.t >= r.tCommandNs }
            let seekReq = w.first { $0.kind == "seek.request" && tf($0, "to") == "\(target)" }
            let act0 = events(w, "cover.activate").first
            check("S3", "\(p.path).release", r.releaseReason == "ready" ? .PASS : (r.completed ? .FAIL : .INCOMPLETE), "reason \(r.releaseReason ?? "none"), events \(r.stillEvents)")
            guard sent, let seekReq, let act0, act0.t < seekReq.t, tf(act0, "frame") == "\(start)",
                  tf(seekReq, "pendingRelease") == "true", tf(seekReq, "showing") == "true" else {
                let why = "the seek did not land while the activated Split cover waited for release (sent \(sent), seek \(seekReq?.detail ?? "none"), first activation \(act0?.detail ?? "none"))"
                for n in ["raceExercised", "retargetScheduled", "regenerationToLatest", "latestCoverActivated", "noObsoleteActivation", "noFallback", "blank",
                          "deadlineNotExtended", "finalFrameLatestSeek", "decodedIdentity", "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] {
                    check("S3", "\(p.path).\(n)", .NOT_EXERCISED, why)
                }
                continue
            }
            let after = w.filter { $0.t > seekReq.t }
            check("S3", "\(p.path).raceExercised", .RECORD, "seek \(start)→\(target) \((Int64(seekReq.t) - Int64(act0.t)) / 1000) µs after the Split cover's activation (\(act0.detail)); seek record \(seekReq.detail)")
            let sched = events(after, "cover.retargetScheduled").filter { tf($0, "phase") == "releasePending" }
            check("S3", "\(p.path).retargetScheduled", sched.count == 1 && tf(sched[0], "toPlayhead") == "\(target)" ? .PASS : .FAIL,
                  "release-pending retargets \(sched.map(\.detail)), applied \(events(after, "cover.retargetApply").map(\.detail)), discarded \(events(after, "cover.retargetDiscard").map(\.detail))")
            let regen = events(w, "cover.regenerate")
            check("S3", "\(p.path).regenerationToLatest", regen.count == 1 && regen[0].t > seekReq.t && tf(regen[0], "toPlayhead") == "\(target)" && tf(regen[0], "count") == "1" && tf(regen[0], "reason") == "seek" ? .PASS : .FAIL,
                  "regenerations \(regen.map(\.detail)) (limit \(ProjectStore.coverRegenerationLimit))")
            let acts = events(after, "cover.activate"), shows = events(after, "cover.show")
            let latestReq = regen.last?.request
            check("S3", "\(p.path).latestCoverActivated", !r.completed ? .INCOMPLETE : (acts.contains { tf($0, "frame") == "\(target)" && $0.request == latestReq && latestReq != nil } ? .PASS : .FAIL),
                  "activations after the seek \(acts.map { "r\($0.request ?? -1) \($0.detail)" }), regenerated request \(latestReq.map(String.init) ?? "none")")
            check("S3", "\(p.path).noObsoleteActivation", acts.allSatisfy { tf($0, "frame") == "\(target)" } && shows.count <= acts.count ? .PASS : .FAIL,
                  "activations after the seek \(acts.map(\.detail)), stage shows after the seek \(shows.map(\.detail))")
            let fb = events(w, "cover.fallback"), drops = events(after, "cover.drop")
            check("S3", "\(p.path).noFallback", fb.isEmpty && drops.isEmpty ? .PASS : .FAIL, "fallbacks \(fb.map(\.detail)), drops after the seek \(drops.map(\.detail))")
            check("S3", "\(p.path).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE,
                  "blank-proxy samples \(r.blankAfterCommand) of \(r.samples), max interval \(r.intervalMaxNs / 1000) µs (T243 S3 with the cover dropped: 10/4)")
            let armsAfter = events(after, "deadline.arm"), armsBefore = events(w, "deadline.arm").filter { $0.t <= seekReq.t }
            check("S3", "\(p.path).deadlineNotExtended", armsAfter.isEmpty ? .PASS : .FAIL,
                  "deadline arms before the seek \(armsBefore.map(\.detail)), after the seek \(armsAfter.map(\.detail)), same-epoch skips after the seek \(events(after, "deadline.armSkipSameEpoch").count), fires \(events(w, "deadline.fire").map(\.detail))")
            check("S3", "\(p.path).finalFrameLatestSeek", r.completed ? (r.itemTimeAfter == r.expectedTime && s.playhead == target ? .PASS : .FAIL) : .INCOMPLETE,
                  "item \(r.itemTimeAfter) expected \(r.expectedTime) playhead \(s.playhead)")
            if numbered {
                check("S3", "\(p.path).decodedIdentity", r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL),
                      "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame))")
            } else { check("S3", "\(p.path).decodedIdentity", .NOT_ESTABLISHED, "static fixture: every frame identical") }
            supersessionChecks("S3", p.path, r, requireDiscard: true)
        }
    }

    /// S3d (task 240 different turns; task 244 budget 2): seek 80→210 while the first decode is held; the test suspends until the scheduled retarget
    /// has run (`cover.regenerate` recorded: a later main-queue turn) while the regenerated decode (210) is held unpublished, then seeks 210→260.
    /// Turn evidence: the first regeneration lies between the two seeks and the second seek is not coalesced. Expected within the budget: two
    /// regenerations (210 count 1, then 260 count 2, the second after the second seek), only a 260 cover activates, no fallback, ready release,
    /// no ordinary timeout, blank 0, final item and decoded output 260. Then the separately keyed exhaustion subcase (`s3dExhaustion`).
    static func s3dDifferentTurnSeeks(_ ctx: Ctx, _ pairs: [(path: String, file: String)], numbered: Bool) async {
        let s = ctx.s
        let start = 80, first = 210, second = 260
        for p in pairs {
            guard await ctx.load(p.path, single(p.file, ctx)) else { check("S3d", "\(p.path).setup", .NOT_RUN, "unavailable"); continue }
            s.seek(to: start); await ctx.settled()
            if let c = s.timeline.clips.first?.id { s.select(c) }
            var sent = 0
            let mark0 = EditTrace.count
            let hold = DecodeHold(count: 2) { i in EditTrace.since(mark0).contains { $0.kind == "seek.request" && tf($0, "to") == "\(i == 0 ? first : second)" } }
            let r = await withDecodeHold(s, hold) {
                await ctx.measure("S3d", p.path, "paused", "split+seek, later turn seek(within the regeneration budget)") {
                    let mark = EditTrace.count
                    guard let k = ctx.post(40, "k", [.command]) else { return }
                    _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                    var ev = EditTrace.since(mark)
                    if ev.contains(where: { $0.kind == "cover.decodeBegin" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) {
                        s.seek(to: first); sent = 1
                        _ = await ctx.poll(0.2) { EditTrace.since(mark).contains { $0.kind == "cover.regenerate" } }   // suspension: the retarget runs in a later turn
                        ev = EditTrace.since(mark)
                        if ev.contains(where: { $0.kind == "cover.regenerate" }), !ev.contains(where: { $0.kind == "cover.activate" || $0.kind == "cover.show" }) { s.seek(to: second); sent = 2 }
                    }
                    await LaneSelfTest.settle()
                    ctx.verify(40, k)
                }
            }
            let w = r.trace.filter { $0.t >= r.tCommandNs }
            let seek1 = w.first { $0.kind == "seek.request" && tf($0, "to") == "\(first)" }, seek2 = w.first { $0.kind == "seek.request" && tf($0, "to") == "\(second)" }
            let regen = events(w, "cover.regenerate"), coal = events(w, "cover.coalesce")
            check("S3d", "\(p.path).decodeHold", .RECORD, holdText(r))
            guard sent == 2, let seek1, let seek2, regen.count >= 1, regen[0].t > seek1.t, regen[0].t < seek2.t,
                  !w.contains(where: { ($0.kind == "cover.show" || $0.kind == "cover.activate") && $0.t < seek2.t }) else {
                let why = "the second seek did not land in a later turn while the regenerated cover was unpublished (seeks sent \(sent), regenerations \(regen.count))"
                for n in ["distinctTurns", "notCoalesced", "regenerationsWithinBudget", "latestCoverActivated", "noFallback", "noObsoleteActivation", "release", "blank",
                          "finalFrameLatestSeek", "decodedIdentity", "noStaleInstall", "supersededRejected", "latestCoverOwnership", "noTimeoutRelease"] {
                    check("S3d", "\(p.path).\(n)", .NOT_EXERCISED, why)
                }
                await s3dExhaustion(ctx, p, numbered: numbered)
                continue
            }
            check("S3d", "\(p.path).distinctTurns", .RECORD, "seek \(first) → retarget application/regeneration \((Int64(regen[0].t) - Int64(seek1.t)) / 1000) µs later → (test suspended) → seek \(second) \((Int64(seek2.t) - Int64(regen[0].t)) / 1000) µs after the regeneration; applications \(events(w, "cover.retargetApply").map(\.detail))")
            check("S3d", "\(p.path).notCoalesced", coal.isEmpty ? .PASS : .FAIL, "coalesce events \(coal.map(\.detail)) (a seek after the retarget ran is not coalesced)")
            let fb = events(w, "cover.fallback")
            let within = regen.count == 2 && tf(regen[0], "toPlayhead") == "\(first)" && tf(regen[0], "count") == "1"
                && regen[1].t > seek2.t && tf(regen[1], "toPlayhead") == "\(second)" && tf(regen[1], "count") == "2" && ProjectStore.coverRegenerationLimit == 2
            check("S3d", "\(p.path).regenerationsWithinBudget", within ? .PASS : .FAIL, "regenerations \(regen.map(\.detail)) (limit \(ProjectStore.coverRegenerationLimit))")
            let acts = events(w, "cover.activate"), shows = events(w, "cover.show").filter { $0.t > seek1.t }
            let latestReq = regen.last?.request
            check("S3d", "\(p.path).latestCoverActivated", !r.completed ? .INCOMPLETE : (acts.contains { tf($0, "frame") == "\(second)" && $0.request == latestReq && latestReq != nil } ? .PASS : .FAIL),
                  "activations \(acts.map { "r\($0.request ?? -1) \($0.detail)" }), latest regenerated request \(latestReq.map(String.init) ?? "none")")
            check("S3d", "\(p.path).noFallback", fb.isEmpty ? .PASS : .FAIL, "fallbacks \(fb.map(\.detail)), drops \(events(w, "cover.drop").map(\.detail))")
            check("S3d", "\(p.path).noObsoleteActivation", acts.allSatisfy { tf($0, "frame") == "\(second)" } && shows.count <= acts.count ? .PASS : .FAIL,
                  "activations \(acts.map(\.detail)) (none for \(start) or \(first)), stage shows after the first seek \(shows.count)")
            check("S3d", "\(p.path).release", r.releaseReason == "ready" ? .PASS : (r.completed ? .FAIL : .INCOMPLETE), "reason \(r.releaseReason ?? "none"), events \(r.stillEvents)")
            check("S3d", "\(p.path).blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE,
                  "blank-proxy samples \(r.blankAfterCommand) of \(r.samples), max interval \(r.intervalMaxNs / 1000) µs (T243 S3d under the limit of 1: 7/2)")
            check("S3d", "\(p.path).finalFrameLatestSeek", r.completed ? (r.itemTimeAfter == r.expectedTime && s.playhead == second ? .PASS : .FAIL) : .INCOMPLETE,
                  "item \(r.itemTimeAfter) expected \(r.expectedTime) playhead \(s.playhead)")
            if numbered {
                check("S3d", "\(p.path).decodedIdentity", r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL),
                      "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame))")
            } else { check("S3d", "\(p.path).decodedIdentity", .NOT_ESTABLISHED, "static fixture: every frame identical") }
            supersessionChecks("S3d", p.path, r, requireDiscard: false)
            await s3dExhaustion(ctx, p, numbered: numbered)
        }
    }

    /// S3d exhaustion subcase (task 244; keys `<path>.exhaustion.*`, part of S3d, not a scenario): seeks 80→210→260→300 in three different turns,
    /// each while the current cover decode is held unpublished (DEBUG, ≤ 400 ms each, released by the next recorded seek). Expected: exactly two
    /// regenerations (210 count 1, 260 count 2), then at the third seek the recorded fallback (`reason=seek exhausted=true`), no third regeneration,
    /// no activation for 80/210/260, final item and decoded output 300 (latest frame), no stale install, no ordinary timeout. Fallback correctness is
    /// judged; continuity is not: blank samples are RECORD (negative evidence when non-zero).
    static func s3dExhaustion(_ ctx: Ctx, _ p: (path: String, file: String), numbered: Bool) async {
        let s = ctx.s
        let start = 80, targets = [210, 260, 300]
        let k = "\(p.path).exhaustion"
        guard await ctx.load(p.path, single(p.file, ctx)) else { check("S3d", "\(k).setup", .NOT_RUN, "unavailable"); return }
        s.seek(to: start); await ctx.settled()
        if let c = s.timeline.clips.first?.id { s.select(c) }
        var sent = 0
        let mark0 = EditTrace.count
        let hold = DecodeHold(count: 3) { i in EditTrace.since(mark0).contains { $0.kind == "seek.request" && tf($0, "to") == "\(targets[min(i, 2)])" } }
        let r = await withDecodeHold(s, hold) {
            await ctx.measure("S3d", p.path, "paused", "split+seek×3 in different turns(regeneration budget exhausted)") {
                let mark = EditTrace.count
                guard let kk = ctx.post(40, "k", [.command]) else { return }
                _ = await ctx.poll(0.5) { EditTrace.since(mark).contains { $0.kind == "cover.decodeBegin" || $0.kind == "cover.activate" } }
                @MainActor func unpublished() -> Bool { !EditTrace.since(mark).contains { $0.kind == "cover.activate" || $0.kind == "cover.show" } }
                if EditTrace.since(mark).contains(where: { $0.kind == "cover.decodeBegin" }), unpublished() {
                    s.seek(to: targets[0]); sent = 1
                    _ = await ctx.poll(0.2) { countSince(mark, "cover.regenerate") >= 1 }
                    if countSince(mark, "cover.regenerate") >= 1, unpublished() {
                        s.seek(to: targets[1]); sent = 2
                        _ = await ctx.poll(0.2) { countSince(mark, "cover.regenerate") >= 2 }
                        if countSince(mark, "cover.regenerate") >= 2, unpublished() { s.seek(to: targets[2]); sent = 3 }
                    }
                }
                await LaneSelfTest.settle()
                ctx.verify(40, kk)
            }
        }
        let w = r.trace.filter { $0.t >= r.tCommandNs }
        let seeks = targets.map { t in w.first { $0.kind == "seek.request" && tf($0, "to") == "\(t)" } }
        let regen = events(w, "cover.regenerate")
        check("S3d", "\(k).decodeHold", .RECORD, holdText(r))
        guard sent == 3, let s1 = seeks[0], let s2 = seeks[1], let s3 = seeks[2], regen.count >= 2, regen[0].t > s1.t, regen[0].t < s2.t, regen[1].t > s2.t, regen[1].t < s3.t,
              !w.contains(where: { ($0.kind == "cover.show" || $0.kind == "cover.activate") && $0.t < s3.t }) else {
            let why = "the third seek did not land in a later turn while the second regenerated cover was unpublished (seeks sent \(sent), regenerations \(regen.count))"
            for n in ["distinctTurns", "regenerationLimit", "fallbackRecorded", "noObsoleteActivation", "exposure", "finalFrameLatestSeek", "decodedIdentity",
                      "noStaleInstall", "supersededRejected", "noTimeoutRelease"] {
                check("S3d", "\(k).\(n)", .NOT_EXERCISED, why)
            }
            return
        }
        check("S3d", "\(k).distinctTurns", .RECORD, "seek \(targets[0]) → regeneration \((Int64(regen[0].t) - Int64(s1.t)) / 1000) µs → seek \(targets[1]) → regeneration \((Int64(regen[1].t) - Int64(s2.t)) / 1000) µs → seek \(targets[2]) \((Int64(s3.t) - Int64(regen[1].t)) / 1000) µs later; coalesce events \(events(w, "cover.coalesce").map(\.detail))")
        let fb = events(w, "cover.fallback").filter { $0.t >= s3.t }
        let limitOK = ProjectStore.coverRegenerationLimit == 2 && regen.count == 2 && tf(regen[0], "toPlayhead") == "\(targets[0])" && tf(regen[0], "count") == "1"
            && tf(regen[1], "toPlayhead") == "\(targets[1])" && tf(regen[1], "count") == "2" && !regen.contains { $0.t > s3.t } && !fb.isEmpty
        check("S3d", "\(k).regenerationLimit", limitOK ? .PASS : .FAIL,
              "limit \(ProjectStore.coverRegenerationLimit), regenerations \(regen.map(\.detail)), fallbacks after the third seek \(fb.map(\.detail))")
        check("S3d", "\(k).fallbackRecorded", fb.contains { tf($0, "reason") == "seek" && tf($0, "exhausted") == "true" && tf($0, "regenerations") == "2" } ? .PASS : .FAIL,
              "fallbacks \(fb.map(\.detail)), drops \(events(w, "cover.drop").map(\.detail))")
        let acts = events(w, "cover.activate"), shows = events(w, "cover.show").filter { $0.t > s1.t }
        check("S3d", "\(k).noObsoleteActivation", acts.allSatisfy { tf($0, "frame") == "\(targets[2])" } && shows.count <= acts.count ? .PASS : .FAIL,
              "activations \(acts.map(\.detail)) (none for \(start), \(targets[0]) or \(targets[1])), stage shows after the first seek \(shows.count)")
        check("S3d", "\(k).exposure", .RECORD, "fallback after budget exhaustion, not continuity evidence (negative when non-zero): blank-proxy samples \(r.blankAfterCommand) of \(r.samples), max interval \(r.intervalMaxNs / 1000) µs, release \(r.releaseReason ?? "none"), events \(r.stillEvents)")
        check("S3d", "\(k).finalFrameLatestSeek", r.completed ? (r.itemTimeAfter == r.expectedTime && s.playhead == targets[2] ? .PASS : .FAIL) : .INCOMPLETE,
              "item \(r.itemTimeAfter) expected \(r.expectedTime) playhead \(s.playhead)")
        if numbered {
            check("S3d", "\(k).decodedIdentity", r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL),
                  "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame))")
        } else { check("S3d", "\(k).decodedIdentity", .NOT_ESTABLISHED, "static fixture: every frame identical") }
        supersessionChecks("S3d", k, r, requireDiscard: false, requireReadyRelease: false)
    }

    /// S5b (task 237; task 240 precondition per the source routing, see `Ctx.load`): a genuine sound-only item (plan.hasVideo == false: no registered
    /// media has video), reached through product edits only:
    /// a key Split of the audio clip (direct rebuild, no cover), then a key Undo whose input change takes the cover path. Expected: 0-layer cover
    /// for the current frame, release `audioOnly`, no video track and no video composition, an audio track. The planner is unchanged; if the
    /// cover path is not taken the checks are NOT_EXERCISED. The blank proxy needs display readiness and does not apply (RECORD).
    static func s5bAudioOnly(_ ctx: Ctx, _ tone: MediaAsset) async {
        let s = ctx.s, host = ctx.host
        let T = UUID(), AL = UUID()
        guard let t0 = try? Timeline().registering(tone).addingLane(.audio, name: "Tone", id: AL)
            .placing(media: tone.id, at: 0, videoLane: nil, audioLane: AL, clipID: T) else { check("S5b", "setup", .NOT_RUN, "sound-only timeline unavailable"); return }
        let t = (try? t0.addingSpectrum(fromAudioClip: T, newLaneName: "SP")) ?? t0
        guard await ctx.load("soundOnly", t, soundOnly: true) else { check("S5b", "setup", .NOT_RUN, "sound-only load not ready or precondition unmet (P1 flag on, plan.hasVideo false, path legacyFlagDisabled, no video track; see setup)"); return }
        s.seek(to: 100); await ctx.settled(soundOnly: true)
        let spectrumBefore = await LaneSelfTest.waitUntil(5) { host.spectrumOverlay.confirmedFrame == s.playhead }
        s.select(T)
        let rs = await ctx.measure("S5b", "soundOnly", "paused", "split(audio clip)", soundOnly: true) { await ctx.send("split") }
        guard rs.completed, s.timeline.audioClips.count == 2 else { check("S5b", "setup", .NOT_RUN, "audio split did not complete (audio clips \(s.timeline.audioClips.count))"); return }
        let r = await ctx.measure("S5b", "soundOnly", "paused", "undo→sound-only(cover path)", soundOnly: true) { await ctx.send("undo") }
        let w = r.trace.filter { $0.t >= r.tCommandNs }
        let acts = events(w, "cover.activate")
        guard w.contains(where: { $0.kind == "cover.begin" }), !acts.isEmpty else {
            let why = "cover path not taken (cover.begin \(w.contains { $0.kind == "cover.begin" }), activations \(acts.count), directRebuild \(w.contains { $0.kind == "edit.directRebuild" }))"
            for n in ["planNoVideo", "itemNoVideo", "release", "noObsoleteCover", "audioTrack", "spectrum"] { check("S5b", n, .NOT_EXERCISED, why) }
            return
        }
        let hv = w.last { $0.kind == "apply.releaseCheck" }.flatMap { tf($0, "hasVideo") }
        check("S5b", "planNoVideo", hv == nil ? .INCOMPLETE : (hv == "false" ? .PASS : .FAIL), "apply.releaseCheck hasVideo=\(hv ?? "none")")
        let item = s.player.currentItem
        let vt = item?.tracks.contains { $0.assetTrack?.mediaType == .video } ?? false, at = item?.tracks.contains { $0.assetTrack?.mediaType == .audio } ?? false
        check("S5b", "itemNoVideo", item == nil ? .INCOMPLETE : (!vt && item?.videoComposition == nil ? .PASS : .FAIL), "video track \(vt), videoComposition \(item?.videoComposition != nil)")
        check("S5b", "release", r.releaseReason == "audioOnly" ? .PASS : .FAIL, "reason \(r.releaseReason ?? "none"), still now \(host.isShowingStill), events \(r.stillEvents)")
        let bad = acts.filter { tf($0, "layers") != "0" || tf($0, "frame") != tf($0, "playhead") }
        check("S5b", "noObsoleteCover", bad.isEmpty ? .PASS : .FAIL, "activations \(acts.map(\.detail)), rejections \(events(w, "cover.reject").map(\.detail))")
        check("S5b", "audioTrack", item == nil ? .INCOMPLETE : (at ? .PASS : .FAIL), "audio track \(at), audioMix \(item?.audioMix != nil) (audibility not observed)")
        let back = await LaneSelfTest.waitUntil(3) { host.spectrumOverlay.confirmedFrame == s.playhead }
        check("S5b", "spectrum", spectrumBefore ? (back ? .PASS : .FAIL) : .NOT_ESTABLISHED,
              "confirmed before \(spectrumBefore), after \(back) (frame \(String(describing: host.spectrumOverlay.confirmedFrame)), playhead \(s.playhead))")
        check("S5b", "layerTransitions", .RECORD, "sampled model layer state (not physical visibility): \(r.layerTransitions)")
        check("S5b", "blankProxy", .RECORD, "blank-proxy samples \(r.blankAfterCommand) of \(r.samples) (no video track: display readiness never arrives, the proxy does not apply)")
    }

    /// Observation intervals of consecutive affected samples after `t0`: [first→last affected sample ms, previous→next unaffected sample ms
    /// (-1 when the run touches either end of sampling), start ms from the command]. Sampling bounds only, not physical visibility durations.
    static func intervals(_ xs: [Sample], from t0: UInt64, affected: (Sample) -> Bool) -> [[Double]] {
        func ms(_ a: UInt64, _ b: UInt64) -> Double { (Double(Int64(b) - Int64(a)) / 1e4).rounded() / 100 }
        var out: [[Double]] = []
        var i = 0
        while i < xs.count {
            guard xs[i].t >= t0, affected(xs[i]) else { i += 1; continue }
            var j = i
            while j + 1 < xs.count, affected(xs[j + 1]) { j += 1 }
            out.append([ms(xs[i].t, xs[j].t), i > 0 && j + 1 < xs.count ? ms(xs[i - 1].t, xs[j + 1].t) : -1, ms(t0, xs[i].t)])
            i = j + 1
        }
        return out
    }

    /// task 240: sampled model-layer-state transitions after `t0` (subtitle binding/sync/host/layers, Spectrum confirmed/canvas/layers). Each entry is
    /// bounded by the previous and the current sample (µs from `t0`): the change happened inside that window. Not event times, not physical visibility.
    static func transitions(_ xs: [Sample], from t0: UInt64) -> [String] {
        func us(_ t: UInt64) -> Int { Int((Int64(t) - Int64(t0)) / 1000) }
        let fields: [(String, (Sample) -> Int)] = [("subBound", { $0.subBound ? 1 : 0 }), ("subState", { $0.subState }), ("subLayers", { $0.subLayers }),
                                                   ("spectrumConfirmed", { $0.spectrumOK ? 1 : 0 }), ("spState", { $0.spState }), ("spLayers", { $0.spLayers })]
        var out: [String] = []
        for (a, b) in zip(xs, xs.dropFirst()) where b.t >= t0 {
            for (name, f) in fields where f(a) != f(b) { out.append("\(name) \(f(a))→\(f(b)) @[\(us(a.t)), \(us(b.t))]") }
        }
        if let x = xs.last(where: { $0.t < t0 }) ?? xs.first {
            out.insert("initial subBound \(x.subBound ? 1 : 0) subState \(x.subState) subLayers \(x.subLayers) spectrumConfirmed \(x.spectrumOK ? 1 : 0) spState \(x.spState) spLayers \(x.spLayers)", at: 0)
        }
        return out
    }

    /// S11 (task 237): independent reference for the numbered fixture's uniform background (Y′ from fr-expected.json, Cb = Cr = 128, 8-bit video
    /// range, every frame outside 120–149). With neutral chroma R′ = G′ = B′ = E′Y = (Y′ − 16) / 219 for both the BT.601 and the BT.709 matrix.
    /// Three comparison domains, none derived from the preview: signal (full-range 8-bit R′G′B′ code, transfer unchanged), BT.709 inverse OETF then
    /// sRGB OETF, BT.1886 (γ 2.4) then sRGB OETF. Values are RECORD only: no tolerance, no correctness claim.
    static func backgroundReference(_ y: Int) -> [(String, Double)] {
        let e = (Double(y) - 16) / 219
        let bt709Linear = e < 0.081 ? e / 4.5 : pow((e + 0.099) / 1.099, 1 / 0.45)
        func srgb(_ l: Double) -> Double { l <= 0.0031308 ? 12.92 * l : 1.055 * pow(l, 1 / 2.4) - 0.055 }
        return [("signal", 255 * e), ("bt709InverseOETF+sRGB", 255 * srgb(bt709Linear)), ("bt1886Gamma2.4+sRGB", 255 * srgb(pow(e, 2.4)))]
    }
    /// task 240: colour attachments of an output pixel buffer, read as stored (missing keys are reported as absent, never filled with defaults)
    static func outputColorInfo(_ pb: CVPixelBuffer?) -> String {
        guard let pb else { return "no output pixel buffer" }
        let f = CVPixelBufferGetPixelFormatType(pb)
        let fourCC = String(bytes: [24, 16, 8, 0].map { UInt8((f >> $0) & 0xFF) }, encoding: .macOSRoman) ?? "\(f)"
        let att = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
        func v(_ k: CFString) -> String { att[k as String].map { String(describing: $0) } ?? "absent" }
        return "pixel format \(fourCC) \(CVPixelBufferGetWidth(pb))×\(CVPixelBufferGetHeight(pb)) (8-bit RGB with alpha: no YCbCr range applies to this buffer's values); attachments: primaries \(v(kCVImageBufferColorPrimariesKey)), transfer \(v(kCVImageBufferTransferFunctionKey)), matrix \(v(kCVImageBufferYCbCrMatrixKey)), colour space \(v(kCVImageBufferCGColorSpaceKey)), ICC profile \(att[kCVImageBufferICCProfileKey as String] == nil ? "absent" : "present"); keys \(att.keys.sorted())"
    }
    /// task 240: the cover layer's image (the AVAssetImageGenerator CGImage shown on the stage) — properties and raw byte means of the source-space
    /// background region x 520–599, y 395–454 (inside the fixture background ≈ x 516–604, y 391–462), read from the image's own data without conversion.
    static func coverImageInfo(_ host: PlayerNSView) -> String? {
        guard let c = host.canvas.sublayers?.first?.contents else { return nil }
        let obj = c as AnyObject
        guard CFGetTypeID(obj) == CGImage.typeID else { return "cover layer contents are not a CGImage" }
        let img = unsafeBitCast(obj, to: CGImage.self)
        let cs = img.colorSpace.map { space in "\(space.name.map { name in name as String } ?? "unnamed") model \(space.model.rawValue)" } ?? "none"
        var d = "cover image \(img.width)×\(img.height), bitsPerComponent \(img.bitsPerComponent), bitsPerPixel \(img.bitsPerPixel), bytesPerRow \(img.bytesPerRow), alphaInfo \(img.alphaInfo.rawValue), bitmapInfo 0x\(String(img.bitmapInfo.rawValue, radix: 16)), colour space \(cs)"
        guard img.bitsPerComponent == 8, img.bitsPerPixel == 32, img.width >= 600, img.height >= 455, let data = img.dataProvider?.data, CFDataGetLength(data) >= 454 * img.bytesPerRow + 600 * 4, let p = CFDataGetBytePtr(data) else {
            return d + "; raw values not read (layout other than 8-bit 32 bpp or image smaller than the region)"
        }
        var sum = [0.0, 0.0, 0.0, 0.0]
        for y in 395..<455 { for x in 520..<600 { let i = y * img.bytesPerRow + x * 4; for k in 0..<4 { sum[k] += Double(p[i + k]) } } }
        d += "; raw byte means (memory order byte0…byte3, interpret with bitmapInfo/alphaInfo) \(fmt(sum.map { $0 / Double(80 * 60) }))"
        return d
    }

    /// Output region of the uniform fixture background: x 1400–1599, y 880–1039 (default fit of 640×480 → source ≈ x 516–604, y 391–462,
    /// clear of the band rows 0–31 and of both digit rows)
    static let backgroundRegion = (x: 1400, y: 880, w: 200, h: 160)

    /// S6b (H-3): the previous edit's (A) cover deadline fires while a newer cover (B) is up. B is held across that instant with the existing
    /// DEBUG rebuild delay (600 ms, below the 1000 ms bound, as S3/S6/S11 do); the start of B follows the observed `deadline.arm` due time of A.
    /// Exercised only when A's firing is observed with B's cover showing. Product timing and the 1000 ms bound are unchanged.
    static func s6bStaleDeadline(_ ctx: Ctx, _ pairs: [(path: String, file: String)]) async {
        let s = ctx.s
        guard report.p1FlagEnabled, await ctx.load("P1", single(pairs[0].file, ctx)) else { check("S6b", "setup", .NOT_RUN, "P1 flag or fixture unavailable"); return }
        s.seek(to: 150); await ctx.settled()
        if let c = s.timeline.clips.first?.id { s.select(c) }
        let rA = await ctx.measure("S6b", "P1", "paused", "split(A)") { await ctx.send("split") }
        guard let armA = rA.trace.first(where: { $0.kind == "deadline.arm" && $0.t >= rA.tCommandNs }), let tokenA = tf(armA, "token"),
              let dueA = tf(armA, "due").flatMap({ UInt64($0) }), let epochA = tf(armA, "epoch") else {
            check("S6b", "staleDeadlineIgnored", .INCOMPLETE, "edit A armed no deadline (release \(rA.releaseReason ?? "none"))"); return
        }
        let lead: UInt64 = 300_000_000
        guard DispatchTime.now().uptimeNanoseconds &+ lead < dueA else {
            for n in ["staleDeadlineIgnored", "newerCoverRelease"] { check("S6b", n, .NOT_EXERCISED, "A's deadline was already within \(lead / 1_000_000) ms when A completed") }
            return
        }
        while DispatchTime.now().uptimeNanoseconds &+ lead < dueA { try? await Task.sleep(nanoseconds: 2_000_000) }
        let gB = s.generation
        s.testRebuildDelay[gB + 1] = 600_000_000; s.testRebuildDelay[gB + 2] = 600_000_000
        let rB = await ctx.measure("S6b", "P1", "paused", "undo(B, cover held across A's deadline)", timeout: 4) { await ctx.send("undo") }
        s.testRebuildDelay[gB + 1] = nil; s.testRebuildDelay[gB + 2] = nil
        guard let fire = EditTrace.events.first(where: { $0.kind == "deadline.fire" && tf($0, "token") == tokenA }) else {
            for n in ["staleDeadlineIgnored", "newerCoverRelease"] { check("S6b", n, .NOT_EXERCISED, "A's deadline firing (token \(tokenA)) not observed") }
            return
        }
        check("S6b", "staleDeadline.observed", .RECORD, "A token \(tokenA) epoch \(epochA): \(fire.detail); B show \(rB.tCoverShowNs.map { "\($0)" } ?? "none") release \(rB.tReleaseNs.map { "\($0)" } ?? "none") fire \(fire.t)")
        guard tf(fire, "showing") == "true", tf(fire, "stageEpoch") != epochA, let showB = rB.tCoverShowNs, fire.t > showB, rB.tReleaseNs.map({ fire.t < $0 }) ?? true else {
            for n in ["staleDeadlineIgnored", "newerCoverRelease"] { check("S6b", n, .NOT_EXERCISED, "A's deadline did not fire while B's cover was up") }
            return
        }
        let outcome = tf(fire, "outcome") ?? "?"
        let releasesB = rB.trace.filter { $0.kind == "cover.release" }.compactMap { tf($0, "reason") }
        check("S6b", "staleDeadlineIgnored", (outcome == "staleToken" || outcome == "noop") && !releasesB.contains("timeout") ? .PASS : .FAIL,
              "A firing outcome \(outcome), B releases \(releasesB)")
        check("S6b", "newerCoverRelease", rB.releaseReason == "ready" && rB.timeoutsDelta == 0 ? .PASS : .FAIL, "B release \(rB.releaseReason ?? "none"), timeouts \(rB.timeoutsDelta)")
    }

    /// H-3 over the whole run: every deadline firing and its outcome. A firing with no cover up that changed nothing is reported as observed
    /// (RECORD); no such firing is NOT_EXERCISED. A timeout drop must follow a firing of the same token whose outcome was "timeout".
    static func h3Summary() {
        let fires = EditTrace.events.filter { $0.kind == "deadline.fire" }
        let drops = EditTrace.events.filter { $0.kind == "deadline.timeoutDrop" }
        var byOutcome: [String: Int] = [:]
        for e in fires { byOutcome[tf(e, "outcome") ?? "?", default: 0] += 1 }
        let harmless = fires.filter { tf($0, "outcome") != "timeout" && tf($0, "showing") == "false" }
        check("H3", "postReleaseFirings", harmless.isEmpty ? .NOT_EXERCISED : .RECORD, "firings \(fires.count) by outcome \(byOutcome.sorted { $0.key < $1.key }); with no cover up: \(harmless.count)")
        let unmatched = drops.filter { d in !fires.contains { tf($0, "token") == tf(d, "token") && tf($0, "outcome") == "timeout" && $0.t <= d.t } }
        check("H3", "timeoutDropsMatchOwnDeadline", drops.isEmpty ? .NOT_EXERCISED : (unmatched.isEmpty ? .PASS : .FAIL), "timeout drops \(drops.count), unmatched \(unmatched.count)")
        if EditTrace.dropped > 0 { check("H3", "trace", .INCOMPLETE, "trace loss \(EditTrace.dropped) events") }
    }

    // MARK: Judgement
    static func windowValid(_ r: OpRecord) -> Bool { r.completed && r.intervalMaxNs <= 50_000_000 && r.truncated == 0 }
    static func judgeOrdering(_ sc: String, _ r: OpRecord, numbered: Bool) {
        let k = "\(r.path).\(r.state).\(r.operation)"
        if let show = r.tCoverShowNs, let inst = r.tInstallNs { check(sc, k + ".coverBeforeInstall", show < inst ? .PASS : .FAIL, "show \(show) install \(inst)") }
        else { check(sc, k + ".coverBeforeInstall", r.completed ? .FAIL : .INCOMPLETE, "show \(r.tCoverShowNs != nil) install \(r.tInstallNs != nil) (no cover = fallback path)") }
        check(sc, k + ".blank", windowValid(r) ? (r.blankAfterCommand == 0 ? .PASS : .FAIL) : .INCOMPLETE, "blank \(r.blankAfterCommand), max interval \(r.intervalMaxNs / 1000) µs")
        check(sc, k + ".releaseReady", r.releaseReason == "ready" ? .PASS : .FAIL, "reason \(r.releaseReason ?? "none")")
        if let rel = r.tReleaseNs, let own = r.tReadyOwnedNs { check(sc, k + ".noEarlyRelease", rel >= own ? .PASS : .FAIL, "readyOwned \(own) release \(rel)") }
        else { check(sc, k + ".noEarlyRelease", .INCOMPLETE, "readyOwned \(r.tReadyOwnedNs != nil) release \(r.tReleaseNs != nil)") }
        check(sc, k + ".retention", .RECORD, "first ready∧final item∧applied → release: \(r.overstayNs.map { "\($0 / 1000) µs" } ?? "n/a")")
        check(sc, k + ".itemTime", r.completed ? (r.itemTimeAfter == r.expectedTime ? .PASS : .FAIL) : .INCOMPLETE, "item \(r.itemTimeAfter) expected \(r.expectedTime)")
        if numbered {
            let v: Verdict = r.decodedIndex == nil ? .INCOMPLETE : (r.decodedIndex == r.expectedSourceFrame ? .PASS : .FAIL)
            check(sc, k + ".decodedIdentity", v, "decoded \(String(describing: r.decodedIndex)) expected \(String(describing: r.expectedSourceFrame)) output display time \(r.outputDisplayTime)")
        } else { check(sc, k + ".decodedIdentity", .NOT_ESTABLISHED, "static fixture: every frame identical; output frame present \(r.outputFrame)") }
    }

    // MARK: Context
    @MainActor final class Ctx {
        let s: ProjectStore, host: PlayerNSView, w: NSWindow, box: OutputBox, assets: [String: MediaAsset]
        init(s: ProjectStore, host: PlayerNSView, w: NSWindow, box: OutputBox, assets: [String: MediaAsset]) { self.s = s; self.host = host; self.w = w; self.box = box; self.assets = assets }

        /// Fresh project (empty history), the given timeline, then the actual installed render path must match.
        /// `soundOnly` (S5b): a sound-only item never becomes ready for display; readiness = item ready to play. Task 240 (source routing, T239): the P1
        /// selection runs only when the P1 flag is on AND plan.hasVideo, so a sound-only plan keeps the initial `legacyFlagDisabled` record even with
        /// the flag on (`legacyIneligible(noVideo)` cannot occur in the product). Precondition: P1 flag on, installed plan.hasVideo == false (the
        /// `rebuild.install` record of this load), installed path `legacyFlagDisabled`, and no video track in the current item. Routing is unchanged.
        func load(_ path: String, _ t: Timeline?, soundOnly: Bool = false) async -> Bool {
            guard let t, path != "P1" || ProjectStore.productionPreviewP1Enabled else { return false }
            if s.isPlaying { s.pause() }
            s.resetProject()
            for a in assets.values { s.assetCache[a.url.standardizedFileURL.path] = a }
            let loadMark = EditTrace.count
            s.loadTimelineForTest(t)
            let ok = await LaneSelfTest.waitUntil(15) { self.s.appliedGeneration == self.s.generation && self.s.player.currentItem?.status == .readyToPlay && (soundOnly || self.host.playerLayer.isReadyForDisplay) }
            let actual = BlankReproSelfTest.describe(s.installedPreviewRenderPath?.path)
            var match = BlankReproSelfTest.matches(s.installedPreviewRenderPath?.path, path)
            if soundOnly {
                let hv = EditTrace.since(loadMark).last { $0.kind == "rebuild.install" }.flatMap { CoverContinuitySelfTest.tf($0, "hasVideo") }
                var flagDisabledPath = false
                if case .legacyFlagDisabled? = s.installedPreviewRenderPath?.path { flagDisabledPath = true }
                let videoTrack = s.player.currentItem?.tracks.contains { $0.assetTrack?.mediaType == .video } ?? true
                match = ProjectStore.productionPreviewP1Enabled && hv == "false" && flagDisabledPath && !videoTrack
                CoverContinuitySelfTest.report.setup.append("load \(path) precondition: p1Flag \(ProjectStore.productionPreviewP1Enabled), plan.hasVideo \(hv ?? "unrecorded"), path legacyFlagDisabled \(flagDisabledPath), item video track \(videoTrack) → \(match)")
            }
            CoverContinuitySelfTest.report.setup.append("load \(path): ready \(ok), path \(actual), clips \(s.timeline.clips.count)")
            await LaneSelfTest.settle()   // task 229: readiness is checked before each key (no activation retry, no fallback)
            return ok && match
        }
        func settled(soundOnly: Bool = false) async {
            _ = await LaneSelfTest.waitUntil(5) { self.s.appliedGeneration == self.s.generation && !self.host.isShowingStill && (soundOnly || self.host.playerLayer.isReadyForDisplay) }
            await LaneSelfTest.settle()
        }
        func send(_ op: String) async {
            switch op {
            case "split": await key(40, "k", [.command])
            case "undo": await key(6, "z", [.command])
            default: await key(6, "z", [.command, .shift])
            }
        }
        // MARK: task 229 input: real key events, readiness checked before each key, KeyRouting acknowledgement required, no fallback
        var focus: KeyboardReadiness.FocusMonitor?
        var opInputs: [String] = [], opInputFailure: String?, opCounter = 0
        func degrade(_ why: String) {
            if CoverContinuitySelfTest.report.inputDegraded == nil { CoverContinuitySelfTest.report.inputDegraded = why }
            if opInputFailure == nil { opInputFailure = why }
        }
        /// Queues a key after the readiness check (no wait). nil = not sent (input degraded or readiness lost).
        func post(_ code: UInt16, _ chars: String, _ mods: NSEvent.ModifierFlags) -> (ts: TimeInterval, mark: Int, mods: NSEvent.ModifierFlags, op: Int)? {
            if let why = CoverContinuitySelfTest.report.inputDegraded { if opInputFailure == nil { opInputFailure = "not sent: \(why)" }; return nil }
            let x = KeyboardReadiness.snapshot(s, w)
            guard x.ready, !(focus?.lost ?? false) else { degrade("FOCUS_LOST before key \(code): \(x.failing.joined(separator: ",")) \(focus?.events.joined(separator: ",") ?? "")"); return nil }
            let mark = EditTrace.count, op = EditTrace.operation
            return (KeyboardReadiness.post(code, chars, mods, w), mark, mods, op)   // task 232: modifiers and operation id for KeyMatch attribution
        }
        /// KeyRouting acknowledgement of a queued key (call after the event queue drained).
        @discardableResult func verify(_ code: UInt16, _ p: (ts: TimeInterval, mark: Int, mods: NSEvent.ModifierFlags, op: Int)) -> Bool {
            let r = KeyboardReadiness.routeResult(code: code, mods: p.mods, op: p.op, timestamp: p.ts, since: p.mark)
            let ok = r.seen && r.consumed
            opInputs.append("\(code):" + (ok ? "consumed@\(r.layer)" : (r.seen ? "passed@\(r.layer)" : "notRouted")))
            if !ok { degrade("KEY_NOT_ROUTED: key \(code) \(r.seen ? "passed" : "no KeyRouting acknowledgement (\(r.verdict))")") }
            if focus?.lost ?? false { degrade("FOCUS_LOST during operation: \(focus?.events.joined(separator: ",") ?? "")") }
            return ok
        }
        @discardableResult func key(_ code: UInt16, _ chars: String, _ mods: NSEvent.ModifierFlags) async -> Bool {
            guard let p = post(code, chars, mods) else { return false }
            await LaneSelfTest.settle()
            return verify(code, p)
        }
        /// Space (real key), then wait until playback actually runs for the BlankRepro warm-up (same as BlankReproSelfTest.startPlayback).
        func startPlayback() async {
            if !s.isPlaying { guard await key(49, " ", []) else { return } }
            _ = await LaneSelfTest.waitUntil(3) { self.s.isPlaying && self.s.player.timeControlStatus == .playing && self.s.player.rate > 0 }
            try? await Task.sleep(nanoseconds: BlankReproSelfTest.playWarmupNs)
        }
        /// 1 ms polling for short windows (LaneSelfTest.waitUntil polls every 20 ms)
        func poll(_ seconds: Double, _ cond: () -> Bool) async -> Bool {
            let end = DispatchTime.now().uptimeNanoseconds + UInt64(seconds * 1e9)
            while DispatchTime.now().uptimeNanoseconds < end { if cond() { return true }; try? await Task.sleep(nanoseconds: 1_000_000) }
            return cond()
        }
        func outputFrame() -> (CVPixelBuffer?, CMTime) {
            guard let item = s.player.currentItem, let o = box.outputs[ObjectIdentifier(item)] else { return (nil, .invalid) }
            var disp = CMTime.invalid
            let pb = o.copyPixelBuffer(forItemTime: s.player.currentTime(), itemTimeForDisplay: &disp)
            return (pb, disp)
        }
        func outputMean(region: (x: Int, y: Int, w: Int, h: Int) = CoverContinuitySelfTest.region) -> [Double]? { outputFrame().0.flatMap { CoverContinuitySelfTest.meanRGB($0, region: region) } }

        func measure(_ scenario: String, _ path: String, _ state: String, _ op: String, requireNewItem: Bool = true, timeout: Double = 5, soundOnly: Bool = false,
                     _ command: () async -> Void) async -> OpRecord {
            var o = OpRecord(); o.scenario = scenario; o.path = path; o.state = state; o.operation = op
            o.inputMode = "key-event(readiness-gated)"
            opInputs = []; opInputFailure = nil; opCounter += 1
            let opID = opCounter
            EditTrace.operation = opID
            let traceMark = EditTrace.count, drop0 = EditTrace.dropped
            let preItem = s.player.currentItem.map { ObjectIdentifier($0) }
            o.generationBefore = s.generation; o.clipsBefore = s.timeline.clips.count
            let stale0 = s.staleRebuildsDropped, rep0 = s.itemReplacements, to0 = s.coverTimeoutsForTest, ev0 = host.stillEventsForTest.count
            let rg0 = s.coverRegenerationsForTest, rj0 = s.coverRejectionsForTest, fb0 = s.coverFallbacksForTest
            o.deliberateDelay = !s.testRebuildDelay.isEmpty || s.interactive.decodeHoldForTest != nil   // task 237
            let sampler = Sampler()
            o.tPreStartNs = DispatchTime.now().uptimeNanoseconds
            sampler.start(host, s)
            try? await Task.sleep(nanoseconds: 100_000_000)
            o.playingAtCommand = s.isPlaying
            let g0 = o.generationBefore
            o.tCommandNs = DispatchTime.now().uptimeNanoseconds
            await command()
            if opInputFailure == nil { o.completed = await LaneSelfTest.waitUntil(timeout) {   // task 229: no wait when the key was not sent / not routed
                self.s.generation > g0 && self.s.appliedGeneration == self.s.generation && !self.host.isShowingStill && (soundOnly || self.host.playerLayer.isReadyForDisplay)
                    && self.s.player.currentItem != nil && (!requireNewItem || self.s.player.currentItem.map({ ObjectIdentifier($0) }) != preItem)
            } }
            if o.completed { o.tCompleteNs = DispatchTime.now().uptimeNanoseconds }
            try? await Task.sleep(nanoseconds: 300_000_000)
            sampler.stop()
            o.tEndNs = DispatchTime.now().uptimeNanoseconds
            o.generationAfter = s.generation; o.clipsAfter = s.timeline.clips.count
            o.staleDroppedDelta = s.staleRebuildsDropped - stale0; o.itemReplacementsDelta = s.itemReplacements - rep0; o.timeoutsDelta = s.coverTimeoutsForTest - to0
            o.regenerationsDelta = s.coverRegenerationsForTest - rg0; o.rejectionsDelta = s.coverRejectionsForTest - rj0; o.fallbacksDelta = s.coverFallbacksForTest - fb0
            if focus?.lost ?? false { degrade("FOCUS_LOST during operation: \(focus?.events.joined(separator: ",") ?? "")") }
            o.inputs = opInputs
            o.inputOutcome = opInputFailure ?? (opInputs.isEmpty ? "NO_KEY (store call by scenario design)" : "KEY_EVENT_VERIFIED")
            o.trace = EditTrace.since(traceMark).filter { $0.op == opID }
            o.traceDroppedDelta = EditTrace.dropped - drop0
            o.artificialHoldNs = o.trace.filter { $0.kind == "test.holdEnd" }.compactMap { CoverContinuitySelfTest.tf($0, "heldNs").flatMap { UInt64($0) } }
            if !o.artificialHoldNs.isEmpty { o.deliberateDelay = true }
            EditTrace.operation = 0
            // host still events after the command (show / install / readyOwned / release:<reason>)
            let evs = host.stillEventsForTest.dropFirst(ev0).filter { $0.t >= o.tCommandNs }
            o.stillEvents = evs.map { "\($0.kind)@\((Int64($0.t) - Int64(o.tCommandNs)) / 1000)us" }
            o.tCoverShowNs = evs.first { $0.kind == "show" }?.t
            o.tInstallNs = evs.last { $0.kind == "install" }?.t
            o.tReadyOwnedNs = evs.last { $0.kind == "readyOwned" }?.t
            if let rel = evs.last(where: { $0.kind.hasPrefix("release:") }) { o.tReleaseNs = rel.t; o.releaseReason = String(rel.kind.dropFirst("release:".count)) }
            if host.stillEventsDroppedForTest > 0 { CoverContinuitySelfTest.report.setup.append("still event log full (\(host.stillEventsDroppedForTest) dropped)") }
            // samples
            let finalItem = s.player.currentItem.map { ObjectIdentifier($0) }
            let xs = sampler.xs
            o.samples = xs.count; o.truncated = sampler.truncated
            let after = xs.filter { $0.t >= o.tCommandNs }
            o.blankAfterCommand = after.filter(Sampler.isBlank).count
            o.coverLayerCounts = after.filter(\.still).map(\.layers)
            o.subtitleUnboundSamples = after.filter { !$0.subBound }.count
            o.spectrumUnconfirmedSamples = after.filter { !$0.spectrumOK }.count
            o.subtitleUnboundIntervalsMs = CoverContinuitySelfTest.intervals(xs, from: o.tCommandNs) { !$0.subBound }
            o.spectrumUnconfirmedIntervalsMs = CoverContinuitySelfTest.intervals(xs, from: o.tCommandNs) { !$0.spectrumOK }
            let gaps = zip(xs.dropFirst(), xs).map { $0.t - $1.t }.sorted()
            if !gaps.isEmpty { o.intervalMaxNs = gaps[gaps.count - 1]; o.intervalMedianNs = gaps[gaps.count / 2] }
            o.firstReadyNewAppliedNs = after.first { $0.ready && $0.item == finalItem && $0.item != preItem && $0.applied == $0.gen && $0.gen > g0 }?.t
            if let a = o.firstReadyNewAppliedNs, let rel = o.tReleaseNs { o.overstayNs = Int64(rel) - Int64(a) }
            o.raw = xs.map { x in
                let f = (x.still ? 1 : 0) | (x.ready ? 2 : 0) | (x.subBound ? 4 : 0) | (Sampler.isBlank(x) ? 8 : 0) | (x.spectrumOK ? 16 : 0)
                let tag = x.item == nil ? 0 : (x.item == preItem ? 1 : (x.item == finalItem ? 2 : 3))
                return [Int((Int64(x.t) - Int64(o.tPreStartNs)) / 1000), f, tag, x.gen, x.applied, x.layers]
            }
            // identity: player item time vs playhead time; decoded output frame (numbered fixture)
            o.itemTimeAfter = Self.timeText(s.player.currentTime()); o.expectedTime = Self.timeText(s.settings.time(s.playhead))
            let (pb, disp) = outputFrame()
            o.outputFrame = pb != nil; o.outputDisplayTime = Self.timeText(disp)
            o.outputAppliedGeneration = s.appliedGeneration; o.outputGeneration = s.generation   // task 240: ownership at the frame read
            o.outputDisplayMatchesPlayhead = disp.isValid ? CMTimeCompare(disp, s.settings.time(s.playhead)) == 0 : nil
            if ["S5b", "S9", "S10"].contains(scenario) { o.layerTransitions = CoverContinuitySelfTest.transitions(xs, from: o.tCommandNs) }
            let ph = min(s.playhead, max(0, s.timeline.durationFrames - 1))
            if let c = s.timeline.clips.first(where: { $0.start <= ph && ph < $0.end }) { o.expectedSourceFrame = c.sourceIn + ph - c.start }
            if let pb, let c = s.timeline.clips.first(where: { $0.start <= ph && ph < $0.end }), let m = s.mediaByID[c.mediaID] {
                o.decodedIndex = FramePattern.decode(pb, sourceSize: m.naturalSize)
            }
            CoverContinuitySelfTest.report.ops.append(o)
            return o
        }
        static func timeText(_ t: CMTime) -> String { t.isValid ? "\(t.value)/\(t.timescale)" : "invalid" }
    }

    static func single(_ file: String, _ ctx: Ctx) -> Timeline? {
        guard let a = ctx.assets[file] else { return nil }
        return try? Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: UUID())
    }

    // MARK: Colour means (RECORD only): centre 200×200 of the 1920×1080 output
    static let region = (x: 860, y: 440, w: 200, h: 200)
    static func meanRGB(_ img: CGImage, region r: (x: Int, y: Int, w: Int, h: Int) = region) -> [Double]? {
        let w = img.width, h = img.height
        guard w == 1920, h == 1080, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                         bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let d = ctx.data else { return nil }
        return mean(d.assumingMemoryBound(to: UInt8.self), bytesPerRow: w * 4, region: r)
    }
    static func meanRGB(_ pb: CVPixelBuffer, region r: (x: Int, y: Int, w: Int, h: Int) = region) -> [Double]? {
        guard CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_32BGRA, CVPixelBufferGetWidth(pb) == 1920, CVPixelBufferGetHeight(pb) == 1080 else { return nil }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        return mean(base.assumingMemoryBound(to: UInt8.self), bytesPerRow: CVPixelBufferGetBytesPerRow(pb), region: r)
    }
    /// BGRA bytes → mean [R, G, B] over a region (default: the symmetric centre region, orientation-independent; task 237 adds the background region)
    static func mean(_ p: UnsafeMutablePointer<UInt8>, bytesPerRow: Int, region: (x: Int, y: Int, w: Int, h: Int)) -> [Double] {
        var r = 0.0, g = 0.0, b = 0.0
        for y in region.y..<(region.y + region.h) { for x in region.x..<(region.x + region.w) {
            let i = y * bytesPerRow + x * 4; b += Double(p[i]); g += Double(p[i + 1]); r += Double(p[i + 2])
        } }
        let n = Double(region.w * region.h)
        return [r / n, g / n, b / n]
    }
    static func fmt(_ v: [Double]?) -> String { v.map { $0.map { String(format: "%.2f", $0) }.joined(separator: ",") } ?? "n/a" }

    static func finish(_ folder: URL) {
        h3Summary()
        report.focusEvents = focusMonitor?.events ?? []
        focusMonitor?.stop(); focusMonitor = nil
        report.traceCap = EditTrace.cap; report.traceEventsTotal = EditTrace.count; report.traceDropped = EditTrace.dropped
        report.deadlineFires = EditTrace.events.filter { $0.kind == "deadline.fire" }
        EditTrace.stop()
        ProjectStore.shared.itemCreatedHookForTest = nil
        ProjectStore.shared.testRebuildDelay = [:]; ProjectStore.shared.testRebuildFailure = []
        ProjectStore.shared.interactive.decodeHoldForTest = nil   // task 237
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(report) { try? d.write(to: folder.appendingPathComponent("covercontinuity-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}

/// Numbered-frame fixture pattern (task 225 design, docs/PREVIEW-INTEGRATION-DESIGN.md §0.53 F). Source frame: top band rows 0–31 of 20 cells × 32 px:
/// cell 0 white, 1 black (sync); 2–13 frame index bits 11…0 (white = 1); 14–17 bitwise NOT of index bits 3…0; 18 black, 19 white (sync).
/// Read from the composited 1920×1080 BGRA output after the default fit (no clip transform). A cell is white when its 5×5 mean lies above the
/// midpoint of the two measured sync cells (relative decision, not a pixel tolerance). Returns nil when the sync or check bits disagree
/// (for example an intentionally black frame, which carries no pattern).
enum FramePattern {
    static func decode(_ pb: CVPixelBuffer, sourceSize: CGSize) -> Int? {
        guard CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_32BGRA, sourceSize.width > 0, sourceSize.height > 0 else { return nil }
        let W = CVPixelBufferGetWidth(pb), H = CVPixelBufferGetHeight(pb)
        let k = min(Double(W) / Double(sourceSize.width), Double(H) / Double(sourceSize.height))
        let x0 = (Double(W) - Double(sourceSize.width) * k) / 2, y0 = (Double(H) - Double(sourceSize.height) * k) / 2
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb)?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let bpr = CVPixelBufferGetBytesPerRow(pb)
        func cell(_ c: Int) -> Double {
            let cx = Int(x0 + k * Double(32 * c + 16)), cy = Int(y0 + k * 16)
            var sum = 0.0
            for y in (cy - 2)...(cy + 2) { for x in (cx - 2)...(cx + 2) {
                guard x >= 0, x < W, y >= 0, y < H else { continue }
                let i = y * bpr + x * 4; sum += (Double(base[i]) + Double(base[i + 1]) + Double(base[i + 2])) / 3
            } }
            return sum / 25
        }
        let white = cell(0), black = cell(1)
        guard white > black else { return nil }
        let mid = (white + black) / 2
        guard cell(19) > mid, cell(18) < mid else { return nil }
        var index = 0
        for c in 2...13 { index = index << 1 | (cell(c) > mid ? 1 : 0) }
        var check = 0
        for c in 14...17 { check = check << 1 | (cell(c) > mid ? 1 : 0) }
        return check == (~index & 0xF) ? index : nil
    }
}
#endif
