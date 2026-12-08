#if DEBUG
import AppKit
import AVFoundation
import CryptoKit
import OnTheFrameEngine

/// Task 221 (DEBUG only): reproduction self-test for transient Preview blanking during Split and Undo.
/// `open -n -W -a OnTheFrame.app <folder> --args -OTFBlankReproTest -OTFProductionPreviewP1`
/// - Reads `<folder>/sources/br-SD709.mp4` (P1-eligible BT.709 fixture) and `<folder>/sources/br-SD601.mp4` (legacy fixture, SMPTE-C primaries).
///   Writes `<folder>/blankrepro-result.json`, then quits. Generates no media and changes no product behaviour.
/// - Matrix: path {P1, legacy} × state {paused, playing} × operation {split, undo}; `repetitions` operations per combination.
/// - Commands go through the real paths: Cmd-K / Cmd-Z / Space as key events (or, if the app cannot be activated, the same store actions as
///   LaneSelfTest.directKey; the mode is recorded per operation). The product pause-for-edit policy is untouched.
/// - Blank sample (unchanged EditFixSelfTest.Sampler definition): no still stage AND NOT (isReadyForDisplay AND currentItem != nil).
///   This is a readiness proxy, not the physical display; sample counts are not a blackout duration.
@MainActor
enum BlankReproSelfTest {
    // MARK: Fixed contract (decided before execution)
    static let repetitions = 5                    // operations per combination (8 combinations → 40 sampled operations)
    static let preWindowNs: UInt64 = 200_000_000  // sampling before the command
    static let postWindowNs: UInt64 = 300_000_000 // sampling after completion
    static let timeoutSeconds = 5.0               // command → completion
    static let maxGapNs: UInt64 = 50_000_000      // a larger gap between samples makes the window incomplete
    static let minPlaybackAdvance = 0.1           // seconds of media time over the pre-window for a playing-state operation
    static let playWarmupNs: UInt64 = 300_000_000 // playback runs at least this long before a playing-state command
    static let sampleCap = 3_000                  // raw samples kept per operation (about 12 s at 4 ms)
    static let pausedFrames = [60, 105, 150, 195, 240]
    static let playingStartFrame = 30
    static let fixtures: [(path: String, file: String)] = [("P1", "br-SD709.mp4"), ("legacy", "br-SD601.mp4")]

    enum Outcome: String, Codable { case REPRODUCED, NOT_REPRODUCED, INCOMPLETE, NOT_RUN }

    /// Readiness and item-change events from KVO (any thread), monotonic time. Bounded.
    final class EventRecorder: @unchecked Sendable {
        enum Kind: Sendable { case ready(Bool), item(ObjectIdentifier?) }
        struct Event: Sendable { let t: UInt64; let kind: Kind }
        private let lock = NSLock()
        private var events: [Event] = []
        private var dropped = 0
        static let cap = 256
        func add(_ k: Kind) {
            let t = DispatchTime.now().uptimeNanoseconds
            lock.lock(); if events.count < Self.cap { events.append(Event(t: t, kind: k)) } else { dropped += 1 }; lock.unlock()
        }
        func drain() -> ([Event], Int) {
            lock.lock(); let r = (events, dropped); events = []; dropped = 0; lock.unlock(); return r
        }
    }

    struct Sample { let t: UInt64; let still: Bool; let ready: Bool; let item: ObjectIdentifier?; let gen: Int; let applied: Int; let playing: Bool }

    /// 4 ms main-run-loop sampler (same timer and blank definition as EditFixSelfTest.Sampler), keeping raw samples.
    @MainActor final class Sampler {
        private(set) var samples: [Sample] = []
        private(set) var truncated = 0
        private var timer: Timer?
        func start(_ host: PlayerNSView, _ s: ProjectStore) {
            samples = []; truncated = 0; samples.reserveCapacity(512)
            let t = Timer(timeInterval: 0.004, repeats: true) { [weak self, weak host, weak s] _ in
                MainActor.assumeIsolated {
                    guard let self, let host, let s else { return }
                    let x = Sample(t: DispatchTime.now().uptimeNanoseconds, still: host.isShowingStill, ready: host.playerLayer.isReadyForDisplay,
                                   item: host.playerLayer.player?.currentItem.map { ObjectIdentifier($0) }, gen: s.generation, applied: s.appliedGeneration,
                                   playing: s.isPlaying)
                    if self.samples.count < BlankReproSelfTest.sampleCap { self.samples.append(x) } else { self.truncated += 1 }
                }
            }
            RunLoop.main.add(t, forMode: .common); timer = t
        }
        func stop() { timer?.invalidate(); timer = nil }
        static func isBlank(_ x: Sample) -> Bool { !x.still && !(x.ready && x.item != nil) }
    }

    // MARK: Result schema (blankrepro-result.json)
    struct OpResult: Codable {
        var path = "", state = "", operation = "", repetition = 0, outcome = Outcome.NOT_RUN, reasons: [String] = [], inputMode = ""
        var expectedRenderPath = "", renderPathBefore = "", renderPathAfter = ""
        var settledBeforeCommand = false, playingAtCommand = false, timeControlStatusAtCommand = "", rateAtCommand = 0.0, mediaAdvanceInPreWindowSec = 0.0, playingAfter = false
        var generationBefore = 0, generationAfter = 0, appliedGenerationAfter = 0, itemReplacementsDelta = 0, staleRebuildsDroppedDelta = 0
        var clipCountBefore = 0, clipCountAfter = 0, effectApplied = false
        var tPreStartNs: UInt64 = 0, tCommandNs: UInt64 = 0, tReplacementNs: UInt64?, tAppliedNs: UInt64?, tCompleteNs: UInt64?, tEndNs: UInt64 = 0
        var completed = false, timedOut = false
        var samplesTotal = 0, samplesAfterCommand = 0, blankSamplesPreWindow = 0, blankSamplesAfterCommand = 0, longestBlankRun = 0
        var longestBlankRunSpanNs: UInt64 = 0, firstBlankNs: UInt64?, lastBlankNs: UInt64?
        var intervalMinNs: UInt64 = 0, intervalMedianNs: UInt64 = 0, intervalMaxNs: UInt64 = 0, samplesTruncated = 0
        var stageSamples = 0, itemKVOChanges = 0, readyKVOEvents: [String] = [], eventsDropped = 0
        var readyFalseObservedAfterReplacement = false, newItemReadyConfirmed = false
        var replacementToReadyKVONs: UInt64?, replacementToReadySampleNs: UInt64?
        /// raw samples: [t - tPreStart (µs), flags (1 still, 2 ready, 4 playing, 8 blank), item tag (0 nil, 1 before, 2 new, 3 other), generation, applied]
        var raw: [[Int]] = []
    }
    struct Combination: Codable { let path: String; let state: String; let operation: String; let outcome: Outcome; let counts: [String: Int] }
    struct Report: Codable {
        var schema = "blankrepro-v1", p1FlagEnabled = false, diagnosticsEnabled = false, repetitions = 0
        var contract: [String: String] = [:], fixtures: [String: String] = [:], setup: [String] = [], operations: [OpResult] = [], combinations: [Combination] = []
    }

    // MARK: Run
    static func run(folder: URL) async {
        // task 246 (R-52): this suite's historical contract measures the Split/Undo/Redo still-cover path; keep it on that path (the
        // render-equivalent item-keeping path is measured by SeamlessSplitSelfTest). DEBUG switch only; product behaviour unchanged by it.
        ProjectStore.shared.forceHistoricalEditPathForTest = true
        let s = ProjectStore.shared
        var report = Report()
        report.repetitions = repetitions
        report.p1FlagEnabled = ProjectStore.productionPreviewP1Enabled
        report.diagnosticsEnabled = SharedFramePreviewDiagnostics.isEnabled
        report.contract = ["preWindowMs": "200", "postWindowMs": "300", "timeoutS": "5", "maxGapMs": "50", "samplerMs": "4",
                           "minPlaybackAdvanceS": "0.1", "playWarmupMs": "300", "pausedFrames": pausedFrames.map(String.init).joined(separator: ","),
                           "playingStartFrame": "\(playingStartFrame)",
                           "blank": "!isShowingStill && !(isReadyForDisplay && currentItem != nil)"]
        let src = folder.appendingPathComponent("sources")
        for f in fixtures { report.fixtures[f.file] = sha256(src.appendingPathComponent(f.file)) ?? "unreadable" }
        var ops: [OpResult] = []
        func notRun(_ path: String, _ reason: String) {
            for st in ["paused", "playing"] { for op in ["split", "undo"] { for r in 0..<repetitions {
                var o = OpResult(); o.path = path; o.state = st; o.operation = op; o.repetition = r; o.outcome = .NOT_RUN; o.reasons = [reason]; ops.append(o)
            } } }
        }
        NSApp.activate()
        _ = await LaneSelfTest.waitUntil(5) { s.editorWindow != nil }
        guard let w = s.editorWindow else {
            report.setup.append("no editor window")
            for f in fixtures { notRun(f.path, "setup: no editor window") }
            return finish(folder, report, ops)
        }
        w.makeKeyAndOrderFront(nil)
        if !(await LaneSelfTest.regainFocus(w)) { LaneSelfTest.direct = true }
        guard report.p1FlagEnabled else {
            report.setup.append("-OTFProductionPreviewP1 not active: actual P1 path cannot be exercised")
            for f in fixtures { notRun(f.path, "setup: P1 flag off") }
            return finish(folder, report, ops)
        }
        let recorder = EventRecorder()
        for f in fixtures {
            s.resetProject()
            s.importFiles([src.appendingPathComponent(f.file)])
            _ = await LaneSelfTest.waitUntil(30) { s.importing == 0 && s.assets.count == 1 }
            guard let asset = s.assets.first(where: { $0.name == f.file }), let host = s.previewHost else {
                report.setup.append("\(f.path): import or preview host missing"); notRun(f.path, "setup: import failed"); continue
            }
            s.addToTimeline(asset.id)
            let ready = await LaneSelfTest.waitUntil(10) { s.appliedGeneration == s.generation && host.playerLayer.isReadyForDisplay && s.player.currentItem != nil }
            let path = describe(s.installedPreviewRenderPath?.path)
            report.setup.append("\(f.path): imported \(f.file), ready \(ready), installed path \(path), clips \(s.timeline.clips.count)")
            guard ready, matches(s.installedPreviewRenderPath?.path, f.path) else { notRun(f.path, "setup: path \(path) / ready \(ready)"); continue }
            let readyObs = host.playerLayer.observe(\.isReadyForDisplay, options: [.new]) { [recorder] _, ch in recorder.add(.ready(ch.newValue ?? false)) }
            let itemObs = s.player.observe(\.currentItem, options: [.new]) { [recorder] _, ch in recorder.add(.item((ch.newValue ?? nil).map { ObjectIdentifier($0) })) }
            for st in ["paused", "playing"] {
                for r in 0..<repetitions {
                    guard await LaneSelfTest.regainFocus(w) else { break }
                    guard let clip = s.timeline.clips.first?.id, s.timeline.clips.count == 1 else {
                        var o = OpResult(); o.path = f.path; o.state = st; o.operation = "split"; o.repetition = r; o.outcome = .NOT_RUN
                        o.reasons = ["precondition: timeline is not one clip (\(s.timeline.clips.count))"]; ops.append(o); continue
                    }
                    s.select(clip)
                    s.seek(to: st == "paused" ? pausedFrames[r % pausedFrames.count] : playingStartFrame)
                    _ = await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && host.playerLayer.isReadyForDisplay }
                    if st == "playing" { await startPlayback(s, w) }
                    let split = await measure(s, host, w, recorder, path: f.path, state: st, op: "split", rep: r)
                    ops.append(split)
                    // Undo is measured only after a split that took effect (otherwise it would undo an earlier step).
                    guard split.effectApplied else {
                        var o = OpResult(); o.path = f.path; o.state = st; o.operation = "undo"; o.repetition = r; o.outcome = .NOT_RUN
                        o.reasons = ["precondition: preceding split did not take effect"]; ops.append(o); continue
                    }
                    _ = await LaneSelfTest.waitUntil(5) { s.appliedGeneration == s.generation && host.playerLayer.isReadyForDisplay }
                    if st == "playing" { await startPlayback(s, w) } else { await LaneSelfTest.settle() }
                    ops.append(await measure(s, host, w, recorder, path: f.path, state: st, op: "undo", rep: r))
                    if s.isPlaying { await LaneSelfTest.key(49, " ", [], w) }   // leave the next repetition paused
                }
            }
            readyObs.invalidate(); itemObs.invalidate()
        }
        finish(folder, report, ops)
    }

    /// Space, then wait until playback is actually running for `playWarmupNs`.
    static func startPlayback(_ s: ProjectStore, _ w: NSWindow) async {
        if !s.isPlaying { await LaneSelfTest.key(49, " ", [], w) }
        _ = await LaneSelfTest.waitUntil(3) { s.isPlaying && s.player.timeControlStatus == .playing && s.player.rate > 0 }
        try? await Task.sleep(nanoseconds: playWarmupNs)
    }

    /// One sampled operation: pre-window → command → completion (or timeout) → post-window.
    static func measure(_ s: ProjectStore, _ host: PlayerNSView, _ w: NSWindow, _ recorder: EventRecorder,
                        path: String, state: String, op: String, rep: Int) async -> OpResult {
        var o = OpResult(); o.path = path; o.state = state; o.operation = op; o.repetition = rep
        o.inputMode = LaneSelfTest.direct ? "direct-store-action" : "key-event"
        o.expectedRenderPath = path == "P1" ? "sharedFrameP1" : "legacyIneligible(unsupportedPrimaries)"
        o.renderPathBefore = describe(s.installedPreviewRenderPath?.path)
        let pathOKBefore = matches(s.installedPreviewRenderPath?.path, path)
        let preItem = s.player.currentItem.map { ObjectIdentifier($0) }
        o.generationBefore = s.generation; o.clipCountBefore = s.timeline.clips.count
        let rep0 = s.itemReplacements, stale0 = s.staleRebuildsDropped
        let sampler = Sampler()
        _ = recorder.drain()
        let mediaT0 = s.player.currentTime().seconds
        o.tPreStartNs = DispatchTime.now().uptimeNanoseconds
        sampler.start(host, s)
        try? await Task.sleep(nanoseconds: preWindowNs)
        o.mediaAdvanceInPreWindowSec = s.player.currentTime().seconds - mediaT0
        o.playingAtCommand = s.isPlaying && s.player.timeControlStatus == .playing && s.player.rate > 0
        o.timeControlStatusAtCommand = ["paused", "waiting", "playing"][min(2, max(0, s.player.timeControlStatus.rawValue))]
        o.rateAtCommand = Double(s.player.rate)
        o.settledBeforeCommand = s.appliedGeneration == s.generation && s.generation == o.generationBefore && !host.isShowingStill
            && host.playerLayer.isReadyForDisplay && s.player.currentItem != nil
        let g0 = o.generationBefore
        o.tCommandNs = DispatchTime.now().uptimeNanoseconds
        switch op {
        case "split": await LaneSelfTest.key(40, "k", [.command], w)
        default: await LaneSelfTest.key(6, "z", [.command], w)
        }
        o.completed = await LaneSelfTest.waitUntil(timeoutSeconds) {
            s.generation > g0 && s.appliedGeneration == s.generation && !host.isShowingStill
                && host.playerLayer.isReadyForDisplay && s.player.currentItem.map({ ObjectIdentifier($0) }) != preItem && s.player.currentItem != nil
        }
        o.timedOut = !o.completed
        if o.completed { o.tCompleteNs = DispatchTime.now().uptimeNanoseconds }
        try? await Task.sleep(nanoseconds: postWindowNs)
        sampler.stop()
        o.tEndNs = DispatchTime.now().uptimeNanoseconds
        let (events, dropped) = recorder.drain()
        o.eventsDropped = dropped
        o.generationAfter = s.generation; o.appliedGenerationAfter = s.appliedGeneration
        o.itemReplacementsDelta = s.itemReplacements - rep0; o.staleRebuildsDroppedDelta = s.staleRebuildsDropped - stale0
        o.clipCountAfter = s.timeline.clips.count
        o.effectApplied = op == "split" ? o.clipCountAfter == o.clipCountBefore + 1 : o.clipCountAfter == o.clipCountBefore - 1
        o.renderPathAfter = describe(s.installedPreviewRenderPath?.path)
        o.playingAfter = s.isPlaying
        let newItem = s.player.currentItem.map { ObjectIdentifier($0) }.flatMap { $0 == preItem ? nil : $0 }
        analyse(&o, sampler: sampler, events: events, preItem: preItem, newItem: newItem)
        classify(&o, pathOK: pathOKBefore && matches(s.installedPreviewRenderPath?.path, path))
        return o
    }

    static func analyse(_ o: inout OpResult, sampler: Sampler, events: [EventRecorder.Event], preItem: ObjectIdentifier?, newItem: ObjectIdentifier?) {
        let xs = sampler.samples
        o.samplesTotal = xs.count; o.samplesTruncated = sampler.truncated
        let after = xs.filter { $0.t >= o.tCommandNs }
        o.samplesAfterCommand = after.count
        o.blankSamplesPreWindow = xs.filter { $0.t < o.tCommandNs && Sampler.isBlank($0) }.count
        o.blankSamplesAfterCommand = after.filter(Sampler.isBlank).count
        o.stageSamples = xs.filter(\.still).count
        var run = 0, best = 0, runStart: UInt64 = 0, bestSpan: UInt64 = 0
        for x in after {
            if Sampler.isBlank(x) {
                if run == 0 { runStart = x.t }
                run += 1
                if o.firstBlankNs == nil { o.firstBlankNs = x.t }
                o.lastBlankNs = x.t
                if run > best { best = run; bestSpan = x.t - runStart }
            } else { run = 0 }
        }
        o.longestBlankRun = best; o.longestBlankRunSpanNs = bestSpan
        let gaps = zip(xs.dropFirst(), xs).map { $0.t - $1.t }.sorted()
        if !gaps.isEmpty { o.intervalMinNs = gaps[0]; o.intervalMedianNs = gaps[gaps.count / 2]; o.intervalMaxNs = gaps[gaps.count - 1] }
        o.tAppliedNs = after.first(where: { $0.applied == $0.gen && $0.gen > o.generationBefore })?.t
        // Replacement time: first KVO item change after the command to a non-nil item other than the one before the command.
        var replacement: UInt64?
        for e in events where e.t >= o.tCommandNs {
            switch e.kind {
            case .item(let id):
                o.itemKVOChanges += 1
                if replacement == nil, let id, id != preItem { replacement = e.t }
            case .ready(let r):
                o.readyKVOEvents.append("\(r ? "T" : "F")@\(Int((Int64(e.t) - Int64(o.tCommandNs)) / 1000))us")
            }
        }
        o.tReplacementNs = replacement
        o.raw = xs.map { x in
            let flags = (x.still ? 1 : 0) | (x.ready ? 2 : 0) | (x.playing ? 4 : 0) | (Sampler.isBlank(x) ? 8 : 0)
            let tag = x.item == nil ? 0 : (x.item == preItem ? 1 : (newItem != nil && x.item == newItem ? 2 : 3))
            return [Int((Int64(x.t) - Int64(o.tPreStartNs)) / 1000), flags, tag, x.gen, x.applied]
        }
        guard let rt = replacement, let newItem else { return }
        let readyFalseKVO = events.contains { if case .ready(false) = $0.kind { return $0.t >= rt }; return false }
        let readyFalseSample = xs.contains { $0.t >= rt && !$0.ready }
        o.readyFalseObservedAfterReplacement = readyFalseKVO || readyFalseSample
        // Readiness is attributed to the new item only after it was observed false following the replacement (otherwise the layer may still
        // describe the previous item's frame) and then true while the new item is current.
        if let t = events.first(where: { if case .ready(true) = $0.kind { return $0.t > rt }; return false })?.t, o.readyFalseObservedAfterReplacement {
            o.replacementToReadyKVONs = t - rt
        }
        let firstFalse = xs.first(where: { $0.t >= rt && !$0.ready })?.t ?? rt
        if o.readyFalseObservedAfterReplacement, let t = xs.first(where: { $0.t >= firstFalse && $0.ready && $0.item == newItem })?.t {
            o.replacementToReadySampleNs = t - rt
        }
        o.newItemReadyConfirmed = o.readyFalseObservedAfterReplacement && (o.replacementToReadyKVONs != nil || o.replacementToReadySampleNs != nil)
    }

    /// REPRODUCED: valid preconditions and ≥ 1 blank sample after the command. NOT_REPRODUCED: valid preconditions, complete window, 0 blank samples.
    /// Everything else is INCOMPLETE (with reasons). Secondary flags never hide an observed blank.
    static func classify(_ o: inout OpResult, pathOK: Bool) {
        var pre: [String] = []
        if !pathOK { pre.append("render path before/after \(o.renderPathBefore) / \(o.renderPathAfter), expected \(o.expectedRenderPath)") }
        if o.state == "playing" {
            if !o.playingAtCommand { pre.append("not playing at command (status \(o.timeControlStatusAtCommand), rate \(o.rateAtCommand))") }
            if o.mediaAdvanceInPreWindowSec < minPlaybackAdvance { pre.append("media time advanced \(o.mediaAdvanceInPreWindowSec) s in pre-window") }
        } else if o.playingAtCommand || o.rateAtCommand != 0 { pre.append("not paused at command") }
        if o.blankSamplesPreWindow > 0 { pre.append("blank samples before the command: \(o.blankSamplesPreWindow)") }
        if !o.settledBeforeCommand { pre.append("preview not settled before the command (applied generation, readiness, item or stage)") }
        var window: [String] = []
        if o.timedOut { window.append("timeout \(timeoutSeconds) s") }
        if o.intervalMaxNs > maxGapNs { window.append("sample gap \(o.intervalMaxNs / 1_000_000) ms > \(maxGapNs / 1_000_000) ms") }
        if o.samplesTruncated > 0 { window.append("samples truncated \(o.samplesTruncated)") }
        if o.eventsDropped > 0 { window.append("KVO events dropped \(o.eventsDropped)") }
        if !o.effectApplied { window.append("operation effect not observed (clips \(o.clipCountBefore) → \(o.clipCountAfter))") }
        if o.itemReplacementsDelta != 1 { window.append("item replacements \(o.itemReplacementsDelta)") }
        if o.generationAfter - o.generationBefore != 1 { window.append("generation delta \(o.generationAfter - o.generationBefore)") }
        if o.staleRebuildsDroppedDelta != 0 { window.append("stale rebuilds dropped \(o.staleRebuildsDroppedDelta)") }
        if o.tReplacementNs == nil { window.append("no item-replacement KVO event") }
        if !o.newItemReadyConfirmed { window.append("readiness not attributable to the new item") }
        if pre.isEmpty && o.blankSamplesAfterCommand > 0 { o.outcome = .REPRODUCED; o.reasons = window.map { "flag: \($0)" } }
        else if pre.isEmpty && window.isEmpty { o.outcome = .NOT_REPRODUCED; o.reasons = [] }
        else { o.outcome = .INCOMPLETE; o.reasons = pre.map { "precondition: \($0)" } + window }
    }

    static func combine(_ ops: [OpResult]) -> [Combination] {
        var out: [Combination] = []
        for f in fixtures { for st in ["paused", "playing"] { for op in ["split", "undo"] {
            let xs = ops.filter { $0.path == f.path && $0.state == st && $0.operation == op }
            var counts: [String: Int] = [:]
            for x in xs { counts[x.outcome.rawValue, default: 0] += 1 }
            let outcome: Outcome
            if xs.contains(where: { $0.outcome == .REPRODUCED }) { outcome = .REPRODUCED }
            else if xs.count == repetitions && xs.allSatisfy({ $0.outcome == .NOT_REPRODUCED }) { outcome = .NOT_REPRODUCED }
            else if xs.isEmpty || xs.allSatisfy({ $0.outcome == .NOT_RUN }) { outcome = .NOT_RUN }
            else { outcome = .INCOMPLETE }
            out.append(Combination(path: f.path, state: st, operation: op, outcome: outcome, counts: counts))
        } } }
        return out
    }

    static func matches(_ p: PreviewRenderPath?, _ path: String) -> Bool {
        switch (p, path) {
        case (.sharedFrameP1?, "P1"): return true
        case (.legacyIneligible(let r)?, "legacy"): return r.reason == .unsupportedPrimaries
        default: return false
        }
    }
    static func describe(_ p: PreviewRenderPath?) -> String {
        switch p {
        case .sharedFrameP1?: return "sharedFrameP1"
        case .legacyIneligible(let r)?: return "legacyIneligible(\(r.reason.rawValue))"
        case .legacyFlagDisabled?: return "legacyFlagDisabled"
        case .legacyAdaptationFailed?: return "legacyAdaptationFailed"
        case nil: return "none"
        }
    }
    static func sha256(_ url: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        var d = SHA256()
        while let chunk = try? h.read(upToCount: 1 << 20), !chunk.isEmpty { d.update(data: chunk) }
        return d.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func finish(_ folder: URL, _ report: Report, _ ops: [OpResult]) {
        var r = report
        r.operations = ops
        r.combinations = combine(ops)
        r.setup.append(LaneSelfTest.direct ? "mode.direct: store actions (KeyRouting not exercised)" : "mode.events: key events through the app event queue")
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(r) { try? d.write(to: folder.appendingPathComponent("blankrepro-result.json")) }
        ProjectStore.shared.discardConfirmedForTest()
        NSApp.terminate(nil)
    }
}
#endif
