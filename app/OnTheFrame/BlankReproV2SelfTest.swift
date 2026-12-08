#if DEBUG
import AppKit
import AVFoundation
import OnTheFrameEngine

/// Task 229 (DEBUG only): BlankRepro v2 — correction-specific verification of the task 225 edit still cover.
/// `open -n -W -a OnTheFrame.app <folder> --args -OTFBlankReproV2Test -OTFProductionPreviewP1`
/// - BlankRepro v1 (`BlankReproSelfTest`, `-OTFBlankReproTest`, `blankrepro-result.json`, schema `blankrepro-v1`) is unchanged and is not called.
///   v2 reuses only its fixed constants, sampler, KVO recorder, `analyse` and `classify` (v1 classification is recorded per operation as `v1RuleOutcome`).
/// - Same 40-operation matrix, T223 fixtures (`<folder>/sources/br-SD709.mp4`, `br-SD601.mp4`), 4 ms sampling, blank-proxy definition,
///   observation windows and editing-effect checks as v1. Writes `<folder>/blankrepro-v2-result.json`, then quits.
/// - Input: real key events only, after the keyboard-readiness gate (`KeyboardReadiness`, 10 s). No direct-store-action fallback exists here.
/// - Path contract (cover path, isolated operation): exactly g0→g0+1 (`stillRebuild.invalidate`, no reconstruction) and g0+1→g0+2
///   (`timelineChanged`, the one reconstruction); exactly one start / replacement / installation / application at g0+2; zero discarded,
///   duplicate or failed reconstructions; cover show < replacement call ≤ replacement KVO; exactly one `release:ready`; zero timeout releases;
///   one deadline arm. There is no generic "+1 or +2" allowance. Evidence: `EditTrace` events recorded at the actual transition sites.
@MainActor
enum BlankReproV2SelfTest {
    typealias V1 = BlankReproSelfTest
    typealias Outcome = BlankReproSelfTest.Outcome
    enum InputOutcome: String, Codable { case KEY_EVENT_VERIFIED, ACTIVATION_FAILED, FOCUS_LOST, KEY_NOT_ROUTED, NOT_ATTEMPTED }
    enum PathKind: String, Codable { case cover, stillNotShown, directRebuild, unknown }

    struct PathContract: Codable {
        var path = PathKind.unknown
        var generationTransitions: [String] = []
        var rebuildStarts: [Int] = [], replaceCalls: [Int] = [], rebuildInstalls: [Int] = [], rebuildApplied: [Int] = []
        var rebuildDiscards: [Int] = [], rebuildFailures: [Int] = []
        var coverRequests = 0, coverCallbacks: [String] = [], coverShows = 0
        var tCoverShowNs: UInt64?, tReplaceCallNs: UInt64?, tReplacementKVONs: UInt64?, tReadyOwnedNs: UInt64?, tReleaseNs: UInt64?
        var releases: [String] = [], deadlineArms = 0, deadlineFires: [String] = [], timeoutDrops = 0
        var violations: [String] = []
    }
    struct OpResult: Codable {
        var id = 0
        var outcome = Outcome.NOT_RUN
        var reasons: [String] = []
        /// contract violations reported next to a REPRODUCED outcome (a valid blank is never hidden)
        var flags: [String] = []
        var inputOutcome = InputOutcome.NOT_ATTEMPTED
        var inputDetail = ""
        var keyTimestampBits: UInt64 = 0, keyRouteLayer = "", tKeyRouteNs: UInt64?
        var readinessBefore: KeyboardReadiness.Snapshot?, readinessAfter: KeyboardReadiness.Snapshot?
        var focusEvents: [String] = []
        var contract = PathContract()
        /// v1 rules applied to the same measurement (historical v1 verdicts are not touched)
        var v1RuleOutcome = Outcome.NOT_RUN
        var v1RuleReasons: [String] = []
        /// v1 measurement record (same fields, raw samples and analysis as blankrepro-v1)
        var v1 = BlankReproSelfTest.OpResult()
        var traceDroppedDelta = 0
        var trace: [EditTrace.Event] = []
    }
    struct Report: Codable {
        var schema = "blankrepro-v2"
        var v1Reference = "blankrepro-v1 (BlankReproSelfTest, -OTFBlankReproTest) unchanged; not executed by this run"
        var p1FlagEnabled = false, diagnosticsEnabled = false, repetitions = 0
        var contract: [String: String] = [:], fixtures: [String: String] = [:], setup: [String] = []
        var readiness = KeyboardReadiness.Gate()
        var sessionFailures: [String] = []
        var operations: [OpResult] = []
        var combinations: [BlankReproSelfTest.Combination] = []
        var v1RuleCombinations: [BlankReproSelfTest.Combination] = []
        var counts: [String: Int] = [:]
        var traceCap = 0, traceEventsTotal = 0, traceDropped = 0
        /// trace events outside measured operations (readiness, setup) — bounded by the same cap
        var sessionTrace: [EditTrace.Event] = []
        var g1v2 = "NOT_EVALUATED"
        var g1v2Reasons: [String] = []
    }

    static let expectedOperations = BlankReproSelfTest.fixtures.count * 2 * 2 * BlankReproSelfTest.repetitions   // 40

    // MARK: Run
    static func run(folder: URL) async {
        // task 246 (R-52): this suite's historical contract measures the Split/Undo/Redo still-cover path; keep it on that path (the
        // render-equivalent item-keeping path is measured by SeamlessSplitSelfTest). DEBUG switch only; product behaviour unchanged by it.
        ProjectStore.shared.forceHistoricalEditPathForTest = true
        let s = ProjectStore.shared
        var report = Report()
        report.repetitions = V1.repetitions
        report.p1FlagEnabled = ProjectStore.productionPreviewP1Enabled
        report.diagnosticsEnabled = SharedFramePreviewDiagnostics.isEnabled
        report.contract = ["preWindowMs": "200", "postWindowMs": "300", "timeoutS": "5", "maxGapMs": "50", "samplerMs": "4",
                           "minPlaybackAdvanceS": "0.1", "playWarmupMs": "300", "pausedFrames": V1.pausedFrames.map(String.init).joined(separator: ","),
                           "playingStartFrame": "\(V1.playingStartFrame)",
                           "blank": "!isShowingStill && !(isReadyForDisplay && currentItem != nil)",
                           "generation.cover": "g0→g0+1 reason=stillRebuild.invalidate (no reconstruction); g0+1→g0+2 reason=timelineChanged (one reconstruction)",
                           "rebuild.cover": "start=[g0+2] replaceCall=[g0+2] install=[g0+2] applied=[g0+2] discard=[] failure=[]",
                           "order": "cover.show(wasHidden) < rebuild.replaceCall ≤ currentItem KVO",
                           "release": "exactly [ready]; timeout releases 0; deadline arms 1",
                           "input": "key events only; readiness gate ≤ \(Int(KeyboardReadiness.maxPreparationSeconds)) s; V probe; no direct-store-action fallback",
                           "g1v2Pass": "\(expectedOperations)/\(expectedOperations) NOT_REPRODUCED, all KEY_EVENT_VERIFIED, 0 session failures, 0 trace loss"]
        let src = folder.appendingPathComponent("sources")
        for f in V1.fixtures { report.fixtures[f.file] = V1.sha256(src.appendingPathComponent(f.file)) ?? "unreadable" }
        var ops: [OpResult] = []
        func notRun(_ path: String, _ reason: String, _ input: InputOutcome = .NOT_ATTEMPTED) {
            for st in ["paused", "playing"] { for r in 0..<V1.repetitions { for op in ["split", "undo"] { ops.append(notRunOp(path, st, op, r, reason, input)) } } }
        }
        EditTrace.start()
        NSApp.activate()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil }
        guard let w = s.editorWindow else {
            report.setup.append("no editor window"); report.sessionFailures.append("setup: no editor window")
            for f in V1.fixtures { notRun(f.path, "setup: no editor window") }
            return finish(folder, report, ops)
        }
        w.makeKeyAndOrderFront(nil)
        guard report.p1FlagEnabled else {
            report.setup.append("-OTFProductionPreviewP1 not active: actual P1 path cannot be exercised"); report.sessionFailures.append("setup: P1 flag off")
            for f in V1.fixtures { notRun(f.path, "setup: P1 flag off") }
            return finish(folder, report, ops)
        }
        // Keyboard-readiness gate (once, before any measured key operation). Failure: every operation NOT_RUN, no fallback.
        report.readiness = await KeyboardReadiness.establish(s, w)
        guard report.readiness.ok else {
            let why = "\(report.readiness.outcome): \(report.readiness.detail)"
            report.setup.append("readiness gate failed: \(why)"); report.sessionFailures.append("ACTIVATION_FAILED: \(why)")
            for f in V1.fixtures { notRun(f.path, "readiness: \(why)", .ACTIVATION_FAILED) }
            return finish(folder, report, ops)
        }
        report.setup.append("readiness gate READY after \(Double(report.readiness.endNs - report.readiness.startNs) / 1e6) ms, activation requests \(report.readiness.activationRequests)")
        let focus = KeyboardReadiness.FocusMonitor(window: w)
        defer { focus.stop() }
        var stopped: String?
        var opID = 0
        let recorder = V1.EventRecorder()
        for f in V1.fixtures {
            if let stopped { notRun(f.path, "not run: \(stopped)", .FOCUS_LOST); continue }
            s.resetProject()
            s.importFiles([src.appendingPathComponent(f.file)])
            _ = await LaneSelfTest.waitUntil(30) { s.importing == 0 && s.assets.count == 1 }
            guard let asset = s.assets.first(where: { $0.name == f.file }), let host = s.previewHost else {
                report.setup.append("\(f.path): import or preview host missing"); report.sessionFailures.append("setup: \(f.path) import failed")
                notRun(f.path, "setup: import failed"); continue
            }
            s.addToTimeline(asset.id)
            let ready = await LaneSelfTest.waitUntil(10) { s.appliedGeneration == s.generation && host.playerLayer.isReadyForDisplay && s.player.currentItem != nil }
            let path = V1.describe(s.installedPreviewRenderPath?.path)
            report.setup.append("\(f.path): imported \(f.file), ready \(ready), installed path \(path), clips \(s.timeline.clips.count)")
            guard ready, V1.matches(s.installedPreviewRenderPath?.path, f.path) else {
                report.sessionFailures.append("setup: \(f.path) path \(path) / ready \(ready)"); notRun(f.path, "setup: path \(path) / ready \(ready)"); continue
            }
            let readyObs = host.playerLayer.observe(\.isReadyForDisplay, options: [.new]) { [recorder] _, ch in recorder.add(.ready(ch.newValue ?? false)) }
            let itemObs = s.player.observe(\.currentItem, options: [.new]) { [recorder] _, ch in recorder.add(.item((ch.newValue ?? nil).map { ObjectIdentifier($0) })) }
            for st in ["paused", "playing"] {
                for r in 0..<V1.repetitions {
                    if let stopped { for op in ["split", "undo"] { ops.append(notRunOp(f.path, st, op, r, "not run: \(stopped)", .FOCUS_LOST)) }; continue }
                    guard let clip = s.timeline.clips.first?.id, s.timeline.clips.count == 1 else {
                        ops.append(notRunOp(f.path, st, "split", r, "precondition: timeline is not one clip (\(s.timeline.clips.count))", .NOT_ATTEMPTED)); continue
                    }
                    s.select(clip)
                    s.seek(to: st == "paused" ? V1.pausedFrames[r % V1.pausedFrames.count] : V1.playingStartFrame)
                    _ = await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && host.playerLayer.isReadyForDisplay }
                    if st == "playing" {
                        let p = await startPlayback(s, w)
                        if p.0 == .FOCUS_LOST { stopped = "focus lost before playback start (\(p.1))"; report.sessionFailures.append("FOCUS_LOST: \(p.1)")
                            for op in ["split", "undo"] { ops.append(notRunOp(f.path, st, op, r, "not run: \(stopped!)", .FOCUS_LOST)) }; continue }
                        if p.0 != .KEY_EVENT_VERIFIED { report.sessionFailures.append("playback start key: \(p.0.rawValue) \(p.1)") }
                    }
                    opID += 1
                    let split = await measure(s, host, w, recorder, focus, path: f.path, state: st, op: "split", rep: r, id: opID)
                    ops.append(split)
                    if let why = stopReason(split) { stopped = why; report.sessionFailures.append(why); ops.append(notRunOp(f.path, st, "undo", r, "not run: \(why)", .FOCUS_LOST)); continue }
                    // Undo is measured only after a split that took effect (otherwise it would undo an earlier step) — as v1.
                    guard split.v1.effectApplied else {
                        ops.append(notRunOp(f.path, st, "undo", r, "precondition: preceding split did not take effect", .NOT_ATTEMPTED)); continue
                    }
                    _ = await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && host.playerLayer.isReadyForDisplay }
                    if st == "playing" {
                        let p = await startPlayback(s, w)
                        if p.0 == .FOCUS_LOST { stopped = "focus lost before playback start (\(p.1))"; report.sessionFailures.append("FOCUS_LOST: \(p.1)")
                            ops.append(notRunOp(f.path, st, "undo", r, "not run: \(stopped!)", .FOCUS_LOST)); continue }
                        if p.0 != .KEY_EVENT_VERIFIED { report.sessionFailures.append("playback start key: \(p.0.rawValue) \(p.1)") }
                    } else { await LaneSelfTest.settle() }
                    opID += 1
                    let undo = await measure(s, host, w, recorder, focus, path: f.path, state: st, op: "undo", rep: r, id: opID)
                    ops.append(undo)
                    if let why = stopReason(undo) { stopped = why; report.sessionFailures.append(why); continue }
                    if s.isPlaying {   // leave the next repetition paused (real Space key)
                        let k = await sendKey(49, " ", [], s, w)
                        if k.outcome == .FOCUS_LOST { stopped = "focus lost at pause (\(k.detail))"; report.sessionFailures.append("FOCUS_LOST: \(k.detail)") }
                        else if k.outcome != .KEY_EVENT_VERIFIED { report.sessionFailures.append("pause key: \(k.outcome.rawValue) \(k.detail)") }
                    }
                }
            }
            readyObs.invalidate(); itemObs.invalidate()
        }
        if focus.lost, stopped == nil { report.sessionFailures.append("FOCUS_LOST observed: \(focus.events.joined(separator: ","))") }
        finish(folder, report, ops)
    }

    static func notRunOp(_ path: String, _ state: String, _ op: String, _ rep: Int, _ reason: String, _ input: InputOutcome) -> OpResult {
        var x = OpResult()
        x.v1.path = path; x.v1.state = state; x.v1.operation = op; x.v1.repetition = rep; x.v1.outcome = .NOT_RUN; x.v1.reasons = [reason]
        x.outcome = .NOT_RUN; x.reasons = [reason]; x.inputOutcome = input; x.v1RuleOutcome = .NOT_RUN
        return x
    }
    /// A measured operation that lost focus (or never got a verified key because readiness was gone) stops the session.
    static func stopReason(_ x: OpResult) -> String? {
        x.inputOutcome == .FOCUS_LOST ? "FOCUS_LOST at operation \(x.id) (\(x.v1.path) \(x.v1.state) \(x.v1.operation) #\(x.v1.repetition)): \(x.inputDetail)" : nil
    }

    // MARK: Input (real key events; readiness checked before each key)
    struct KeyResult { var outcome: InputOutcome; var detail: String; var before: KeyboardReadiness.Snapshot; var ts: TimeInterval; var layer: String; var routeNs: UInt64? }
    static func sendKey(_ code: UInt16, _ chars: String, _ mods: NSEvent.ModifierFlags, _ s: ProjectStore, _ w: NSWindow) async -> KeyResult {
        let before = KeyboardReadiness.snapshot(s, w)
        guard before.ready else { return KeyResult(outcome: .FOCUS_LOST, detail: "not ready before key \(code): \(before.failing.joined(separator: ","))", before: before, ts: 0, layer: "", routeNs: nil) }
        let mark = EditTrace.count, op = EditTrace.operation
        let ts = await KeyboardReadiness.postKey(code, chars, mods, w)
        let r = KeyboardReadiness.routeResult(code: code, mods: mods, op: op, timestamp: ts, since: mark)   // task 232: KeyMatch attribution
        let outcome: InputOutcome = r.seen && r.consumed ? .KEY_EVENT_VERIFIED : .KEY_NOT_ROUTED
        let detail = r.seen ? (r.consumed ? "consumed@\(r.layer)" : "passed@\(r.layer) (KeyRouting did not handle the key)") : "no KeyRouting acknowledgement for key \(code) (\(r.verdict))"
        return KeyResult(outcome: outcome, detail: detail, before: before, ts: ts, layer: r.layer, routeNs: r.t)
    }
    static func startPlayback(_ s: ProjectStore, _ w: NSWindow) async -> (InputOutcome, String) {
        var result: (InputOutcome, String) = (.KEY_EVENT_VERIFIED, "already playing")
        if !s.isPlaying { let k = await sendKey(49, " ", [], s, w); result = (k.outcome, "space: \(k.detail)") }
        guard result.0 == .KEY_EVENT_VERIFIED else { return result }
        _ = await LaneSelfTest.waitUntil(3) { s.isPlaying && s.player.timeControlStatus == .playing && s.player.rate > 0 }
        try? await Task.sleep(nanoseconds: V1.playWarmupNs)
        return result
    }

    // MARK: Measurement (v1 windows and fields; key events only)
    static func measure(_ s: ProjectStore, _ host: PlayerNSView, _ w: NSWindow, _ recorder: V1.EventRecorder, _ focus: KeyboardReadiness.FocusMonitor,
                        path: String, state: String, op: String, rep: Int, id: Int) async -> OpResult {
        var x = OpResult(); x.id = id
        var o = V1.OpResult(); o.path = path; o.state = state; o.operation = op; o.repetition = rep
        o.inputMode = "key-event"
        o.expectedRenderPath = path == "P1" ? "sharedFrameP1" : "legacyIneligible(unsupportedPrimaries)"
        o.renderPathBefore = V1.describe(s.installedPreviewRenderPath?.path)
        let pathOKBefore = V1.matches(s.installedPreviewRenderPath?.path, path)
        let preItem = s.player.currentItem.map { ObjectIdentifier($0) }
        o.generationBefore = s.generation; o.clipCountBefore = s.timeline.clips.count
        let rep0 = s.itemReplacements, stale0 = s.staleRebuildsDropped
        EditTrace.operation = id
        let traceMark = EditTrace.count, drop0 = EditTrace.dropped, focus0 = focus.events.count
        let sampler = V1.Sampler()
        _ = recorder.drain()
        let mediaT0 = s.player.currentTime().seconds
        o.tPreStartNs = DispatchTime.now().uptimeNanoseconds
        sampler.start(host, s)
        try? await Task.sleep(nanoseconds: V1.preWindowNs)
        o.mediaAdvanceInPreWindowSec = s.player.currentTime().seconds - mediaT0
        o.playingAtCommand = s.isPlaying && s.player.timeControlStatus == .playing && s.player.rate > 0
        o.timeControlStatusAtCommand = ["paused", "waiting", "playing"][min(2, max(0, s.player.timeControlStatus.rawValue))]
        o.rateAtCommand = Double(s.player.rate)
        o.settledBeforeCommand = s.appliedGeneration == s.generation && s.generation == o.generationBefore && !host.isShowingStill
            && host.playerLayer.isReadyForDisplay && s.player.currentItem != nil
        let g0 = o.generationBefore
        o.tCommandNs = DispatchTime.now().uptimeNanoseconds
        let k = await sendKey(op == "split" ? 40 : 6, op == "split" ? "k" : "z", [.command], s, w)
        x.inputOutcome = k.outcome; x.inputDetail = k.detail; x.readinessBefore = k.before
        x.keyTimestampBits = k.ts.bitPattern; x.keyRouteLayer = k.layer; x.tKeyRouteNs = k.routeNs
        if k.outcome == .KEY_EVENT_VERIFIED {
            o.completed = await LaneSelfTest.waitUntil(V1.timeoutSeconds) {
                s.generation > g0 && s.appliedGeneration == s.generation && !host.isShowingStill
                    && host.playerLayer.isReadyForDisplay && s.player.currentItem.map({ ObjectIdentifier($0) }) != preItem && s.player.currentItem != nil
            }
            o.timedOut = !o.completed
        }
        if o.completed { o.tCompleteNs = DispatchTime.now().uptimeNanoseconds }
        try? await Task.sleep(nanoseconds: V1.postWindowNs)
        sampler.stop()
        o.tEndNs = DispatchTime.now().uptimeNanoseconds
        let (events, dropped) = recorder.drain()
        o.eventsDropped = dropped
        o.generationAfter = s.generation; o.appliedGenerationAfter = s.appliedGeneration
        o.itemReplacementsDelta = s.itemReplacements - rep0; o.staleRebuildsDroppedDelta = s.staleRebuildsDropped - stale0
        o.clipCountAfter = s.timeline.clips.count
        o.effectApplied = op == "split" ? o.clipCountAfter == o.clipCountBefore + 1 : o.clipCountAfter == o.clipCountBefore - 1
        o.renderPathAfter = V1.describe(s.installedPreviewRenderPath?.path)
        o.playingAfter = s.isPlaying
        let newItem = s.player.currentItem.map { ObjectIdentifier($0) }.flatMap { $0 == preItem ? nil : $0 }
        let pathOK = pathOKBefore && V1.matches(s.installedPreviewRenderPath?.path, path)
        V1.analyse(&o, sampler: sampler, events: events, preItem: preItem, newItem: newItem)
        V1.classify(&o, pathOK: pathOK)   // v1 rules on the same measurement (recorded, never the v2 verdict)
        x.v1RuleOutcome = o.outcome; x.v1RuleReasons = o.reasons
        x.readinessAfter = KeyboardReadiness.snapshot(s, w)
        x.focusEvents = Array(focus.events.dropFirst(focus0))
        x.trace = EditTrace.since(traceMark).filter { $0.op == id }
        x.traceDroppedDelta = EditTrace.dropped - drop0
        EditTrace.operation = 0
        if x.inputOutcome == .KEY_EVENT_VERIFIED, !x.focusEvents.isEmpty || !(x.readinessAfter?.ready ?? false) {
            x.inputOutcome = .FOCUS_LOST
            x.inputDetail += "; focus lost during the operation: \(x.focusEvents.joined(separator: ",")) \(x.readinessAfter?.failing.joined(separator: ",") ?? "")"
        }
        x.contract = contract(x.trace, g0: g0, tCommand: o.tCommandNs, replacementKVO: o.tReplacementNs)
        x.v1 = o
        classify(&x, pathOK: pathOK)
        return x
    }

    // MARK: Path contract (from EditTrace events of this operation after the command)
    static func contract(_ trace: [EditTrace.Event], g0: Int, tCommand: UInt64, replacementKVO: UInt64?) -> PathContract {
        var c = PathContract()
        let w = trace.filter { $0.t >= tCommand }
        func kind(_ k: String) -> [EditTrace.Event] { w.filter { $0.kind == k } }
        func f(_ e: EditTrace.Event, _ key: String) -> String? { KeyboardReadiness.field(e, key) }
        let gens = kind("gen")
        c.generationTransitions = gens.map(\.detail)
        c.rebuildStarts = kind("rebuild.start").compactMap(\.g)
        c.replaceCalls = kind("rebuild.replaceCall").compactMap(\.g)
        c.rebuildInstalls = kind("rebuild.install").compactMap(\.g)
        c.rebuildApplied = kind("rebuild.applied").compactMap(\.g)
        c.rebuildDiscards = kind("rebuild.discard").compactMap(\.g)
        c.rebuildFailures = kind("rebuild.failure").compactMap(\.g)
        c.coverRequests = kind("cover.request").count
        c.coverCallbacks = kind("cover.callback").map(\.detail)
        let shows = kind("cover.show").filter { f($0, "wasHidden") == "true" }
        c.coverShows = shows.count
        c.tCoverShowNs = shows.first?.t
        c.tReplaceCallNs = kind("rebuild.replaceCall").first?.t
        c.tReplacementKVONs = replacementKVO
        let rel = kind("cover.release")
        c.releases = rel.compactMap { f($0, "reason") }
        c.tReleaseNs = rel.first?.t
        c.tReadyOwnedNs = kind("host.ready").first { f($0, "result") == "owned" }?.t
        c.deadlineArms = kind("deadline.arm").count
        c.deadlineFires = kind("deadline.fire").map(\.detail)
        c.timeoutDrops = kind("deadline.timeoutDrop").count
        let coverBegin = !kind("cover.begin").isEmpty, direct = !kind("edit.directRebuild").isEmpty
        c.path = coverBegin && direct ? .unknown : (coverBegin ? (shows.isEmpty ? .stillNotShown : .cover) : (direct ? .directRebuild : .unknown))
        var v: [String] = []
        guard c.path == .cover else {
            v.append("correction path not exercised: path=\(c.path.rawValue) (transitions \(c.generationTransitions))")
            c.violations = v
            return c
        }
        let expected = [(g0, g0 + 1, "stillRebuild.invalidate"), (g0 + 1, g0 + 2, "timelineChanged")]
        let observed = gens.map { (Int(f($0, "from") ?? "") ?? -1, Int(f($0, "to") ?? "") ?? -1, f($0, "reason") ?? "") }
        if observed.count != 2 || zip(observed, expected).contains(where: { $0.0 != $1.0 || $0.1 != $1.1 || $0.2 != $1.2 }) {
            v.append("generation transitions \(observed.map { "\($0.0)→\($0.1) \($0.2)" }) ≠ [\(g0)→\(g0 + 1) stillRebuild.invalidate, \(g0 + 1)→\(g0 + 2) timelineChanged]")
        }
        if c.rebuildStarts.contains(g0 + 1) { v.append("duplicateRebuild: reconstruction started at g0+1 (\(g0 + 1))") }
        if c.rebuildStarts != [g0 + 2] { v.append("reconstruction starts \(c.rebuildStarts) ≠ [\(g0 + 2)]") }
        if c.replaceCalls.contains(g0 + 1) || c.rebuildInstalls.contains(g0 + 1) { v.append("installation at g0+1") }
        if c.replaceCalls != [g0 + 2] { v.append("replacement calls \(c.replaceCalls) ≠ [\(g0 + 2)]") }
        if c.rebuildInstalls != [g0 + 2] { v.append("installations \(c.rebuildInstalls) ≠ [\(g0 + 2)]") }
        if c.rebuildApplied != [g0 + 2] { v.append("applied \(c.rebuildApplied) ≠ [\(g0 + 2)]") }
        if !c.rebuildDiscards.isEmpty { v.append("discarded reconstructions \(c.rebuildDiscards)") }
        if !c.rebuildFailures.isEmpty { v.append("failed reconstructions \(c.rebuildFailures)") }
        if c.coverRequests != 1 { v.append("cover requests \(c.coverRequests) ≠ 1") }
        if c.coverShows != 1 { v.append("cover activations \(c.coverShows) ≠ 1") }
        if let show = c.tCoverShowNs, let call = c.tReplaceCallNs, let kvo = replacementKVO {
            if !(show < call) { v.append("cover activation \(show) not before the replacement call \(call)") }
            if !(call <= kvo) { v.append("replacement call \(call) after the replacement KVO \(kvo)") }
        } else { v.append("ordering not established (show \(c.tCoverShowNs != nil), replacement call \(c.tReplaceCallNs != nil), KVO \(replacementKVO != nil))") }
        if c.releases != ["ready"] { v.append("releases \(c.releases) ≠ [ready]") }
        if c.timeoutDrops != 0 || c.releases.contains("timeout") { v.append("ordinary-edit timeout release") }
        if c.deadlineArms != 1 { v.append("deadline arms \(c.deadlineArms) ≠ 1") }
        if let own = c.tReadyOwnedNs, let call = c.tReplaceCallNs, let release = c.tReleaseNs {
            if !(call <= own && own <= release) { v.append("release not after owned readiness of the installed item (call \(call), owned \(own), release \(release))") }
        } else { v.append("owned readiness / release not established") }
        c.violations = v
        return c
    }

    /// REPRODUCED: valid preconditions (including a verified key) and ≥ 1 blank sample after the command; all other violations stay as flags.
    /// NOT_REPRODUCED: every mandatory condition. Everything else: INCOMPLETE with reasons.
    static func classify(_ x: inout OpResult, pathOK: Bool) {
        let o = x.v1
        var pre: [String] = []
        if !pathOK { pre.append("render path before/after \(o.renderPathBefore) / \(o.renderPathAfter), expected \(o.expectedRenderPath)") }
        if o.state == "playing" {
            if !o.playingAtCommand { pre.append("not playing at command (status \(o.timeControlStatusAtCommand), rate \(o.rateAtCommand))") }
            if o.mediaAdvanceInPreWindowSec < V1.minPlaybackAdvance { pre.append("media time advanced \(o.mediaAdvanceInPreWindowSec) s in pre-window") }
        } else if o.playingAtCommand || o.rateAtCommand != 0 { pre.append("not paused at command") }
        if o.blankSamplesPreWindow > 0 { pre.append("blank samples before the command: \(o.blankSamplesPreWindow)") }
        if !o.settledBeforeCommand { pre.append("preview not settled before the command (applied generation, readiness, item or stage)") }
        if !(x.readinessBefore?.ready ?? false) { pre.append("keyboard readiness not established before the command") }
        if x.inputOutcome == .KEY_NOT_ROUTED || (x.inputOutcome == .FOCUS_LOST && x.tKeyRouteNs == nil) {
            pre.append("input \(x.inputOutcome.rawValue): \(x.inputDetail)")
        }
        var window: [String] = []
        if x.inputOutcome == .FOCUS_LOST && x.tKeyRouteNs != nil { window.append("FOCUS_LOST during the operation: \(x.inputDetail)") }
        if o.timedOut { window.append("timeout \(V1.timeoutSeconds) s") }
        if o.intervalMaxNs > V1.maxGapNs { window.append("sample gap \(o.intervalMaxNs / 1_000_000) ms > \(V1.maxGapNs / 1_000_000) ms") }
        if o.samplesTruncated > 0 { window.append("samples truncated \(o.samplesTruncated)") }
        if o.eventsDropped > 0 { window.append("KVO events dropped \(o.eventsDropped)") }
        if !o.effectApplied { window.append("operation effect not observed (clips \(o.clipCountBefore) → \(o.clipCountAfter))") }
        if o.itemReplacementsDelta != 1 { window.append("item replacements \(o.itemReplacementsDelta)") }
        if o.staleRebuildsDroppedDelta != 0 { window.append("stale rebuilds dropped \(o.staleRebuildsDroppedDelta)") }
        if o.tReplacementNs == nil { window.append("no item-replacement KVO event") }
        if !o.newItemReadyConfirmed { window.append("readiness not attributable to the new item") }
        if x.traceDroppedDelta > 0 { window.append("trace loss \(x.traceDroppedDelta) events (incomplete evidence)") }
        if !EditTrace.enabled { window.append("trace disabled") }
        let contract = x.contract.violations.map { "contract: \($0)" }
        if pre.isEmpty && o.blankSamplesAfterCommand > 0 { x.outcome = .REPRODUCED; x.reasons = []; x.flags = window + contract }
        else if pre.isEmpty && window.isEmpty && contract.isEmpty { x.outcome = .NOT_REPRODUCED; x.reasons = []; x.flags = [] }
        else { x.outcome = .INCOMPLETE; x.reasons = pre.map { "precondition: \($0)" } + window + contract }
    }

    // MARK: Finish
    static func finish(_ folder: URL, _ report: Report, _ ops: [OpResult]) {
        var r = report
        r.operations = ops
        func asV1(_ x: OpResult, _ outcome: Outcome) -> V1.OpResult { var o = x.v1; o.outcome = outcome; return o }
        r.combinations = V1.combine(ops.map { asV1($0, $0.outcome) })
        r.v1RuleCombinations = V1.combine(ops.map { asV1($0, $0.v1RuleOutcome) })
        for x in ops {
            r.counts["outcome.\(x.outcome.rawValue)", default: 0] += 1
            r.counts["input.\(x.inputOutcome.rawValue)", default: 0] += 1
            r.counts["v1Rule.\(x.v1RuleOutcome.rawValue)", default: 0] += 1
            r.counts["path.\(x.contract.path.rawValue)", default: 0] += 1
        }
        r.traceCap = EditTrace.cap
        r.traceEventsTotal = EditTrace.count
        r.traceDropped = EditTrace.dropped
        r.sessionTrace = EditTrace.events.filter { $0.op == 0 }
        if r.traceDropped > 0 { r.sessionFailures.append("trace loss: \(r.traceDropped) events not stored (cap \(EditTrace.cap))") }
        var why: [String] = []
        if ops.count != expectedOperations { why.append("operations \(ops.count) ≠ \(expectedOperations)") }
        let notRep = ops.filter { $0.outcome == .NOT_REPRODUCED }.count
        if notRep != expectedOperations { why.append("NOT_REPRODUCED \(notRep)/\(expectedOperations) (REPRODUCED \(r.counts["outcome.REPRODUCED"] ?? 0), INCOMPLETE \(r.counts["outcome.INCOMPLETE"] ?? 0), NOT_RUN \(r.counts["outcome.NOT_RUN"] ?? 0))") }
        let keyed = ops.filter { $0.inputOutcome == .KEY_EVENT_VERIFIED }.count
        if keyed != expectedOperations { why.append("KEY_EVENT_VERIFIED \(keyed)/\(expectedOperations)") }
        if !r.sessionFailures.isEmpty { why.append("session failures \(r.sessionFailures.count)") }
        r.g1v2 = why.isEmpty ? "PASS" : "FAIL"
        r.g1v2Reasons = why
        r.setup.append("mode.events: real key events after the readiness gate (no direct-store-action fallback)")
        EditTrace.stop()
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(r) { try? d.write(to: folder.appendingPathComponent("blankrepro-v2-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}
#endif
