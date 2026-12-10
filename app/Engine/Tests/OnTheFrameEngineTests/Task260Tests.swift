import AVFoundation
import Foundation
@testable import OnTheFrameEngine
import XCTest

/// Task 260 (owner policy approvals D-086, D-087, 2026-12-10): ordinary subtitle Export stage deadline and the Export-scoped
/// `ProcessInfo` activity. Fault injection reuses the Task 259 DEBUG `ProductFrameCompositor.testHooks` and the Task 259 accounting types.
/// Most deadline cases use `SubtitleExporter.testOrdinaryStageDeadline` (2–5 s); D1 runs once with the product value (30 s).
/// The controlled-clock case C0 checks the deadline logic only; it is not a three-hour media export.
/// Evidence: `$OTF_ENGINE_TEST_ROOT/t260/results.jsonl` (via `OTF_SPECTRUM_MP4_DIR`).
final class Task260Tests: SpectrumMP4TestCase {
    typealias Ledger = Task259Tests.Ledger
    typealias Gate = Task259Tests.Gate
    typealias Box = Task259Tests.Box
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t260") }
    override var dir: URL { Self.evidence }

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: Self.evidence.appendingPathComponent("r"), withIntermediateDirectories: true)
        ProductFrameCompositor.testHooks = .init(); SubtitleExporter.testOrdinaryStageDeadline = nil; ExportActivity.debugDisabled = false
    }
    override func tearDown() async throws { ProductFrameCompositor.testHooks = .init(); SubtitleExporter.testOrdinaryStageDeadline = nil }

    nonisolated static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T260 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T260 \(kind) \(String(data: d, encoding: .utf8)!.prefix(2000))")
    }
    static func frameIndex(_ r: AVAsynchronousVideoCompositionRequest) -> Int { Int((r.compositionTime.seconds * 30).rounded()) }

    func hooks(_ ledger: Ledger, withhold: ((Int) -> Bool)? = nil, fail: Set<Int> = [], delay: [Int: Double] = [:], admittedGate: (Int, Gate)? = nil) {
        var h = ProductFrameCompositor.TestHooks()
        h.admitted = { r, id in ledger.admit(r, id); if let admittedGate, Self.frameIndex(r) == admittedGate.0 { admittedGate.1.enter() } }
        h.terminal = { r, kind in ledger.term(r, kind) }
        if let withhold { h.withhold = { withhold(Self.frameIndex($0)) } }
        if !fail.isEmpty { h.injectFailure = { fail.contains(Self.frameIndex($0)) } }
        h.beforeRender = { c, r in ledger.saw(c); if let d = delay[Self.frameIndex(r)] { Thread.sleep(forTimeInterval: d) } }
        ProductFrameCompositor.testHooks = h
    }
    func subtitlePlan() async throws -> (PlannedComposition, Fx.Media) {
        let m = try await media()
        let sub = UUID()
        let ts = try Timeline().registering(m.video).inserting(media: m.video.id).addingLane(.subtitle, name: "S", id: sub)
            .addingSubtitle(lane: sub, at: 5, length: 20, text: "T260", style: Fx.subtitleStyle)
        return (try await CompositionPlanner.plan(ts, media: [m.video.id: m.video], settings: .m1), m)
    }
    func plainPlan() async throws -> (PlannedComposition, Fx.Media) {   // no subtitles: the AVAssetExportSession path
        let m = try await media()
        let t = try Timeline().registering(m.video).inserting(media: m.video.id)
        return (try await CompositionPlanner.plan(t, media: [m.video.id: m.video], settings: .m1), m)
    }

    struct Outcome { let outcome: ExportOutcome?; let seconds: Double; let temp: URL?; let output: URL; let cancelledAt: Date?; let endedAt: Date
        var hung: Bool { outcome == nil } }
    /// Runs one export; cancels `cancelAfterEntered` s after `gate` was entered (if given); waits at most `bound` s.
    /// `whileRunning` is evaluated after the gate was entered (activity checks during a blocked export).
    func export(_ plan: PlannedComposition, _ m: Fx.Media, name: String, destination: URL? = nil, gate: Gate? = nil, cancelAfterEntered: Double? = nil,
                bound: Double = 45, whileRunning: (() -> Void)? = nil) async throws -> Outcome {
        let out = destination ?? Self.evidence.appendingPathComponent("r/\(name).mp4")
        let temp = SubtitlePumpFixture.TempBox()
        let options = ExportService.Options(onTempDirectory: { temp.set($0) })
        let t0 = Date(), result = Box<ExportOutcome>()
        let task = Task { let o = await ExportService.export(plan, to: .fromSavePanel(out), sources: [m.video], options: options, progress: { _ in }); result.set(o); return o }
        var cancelledAt: Date?
        if let gate {
            while !gate.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
            try await Task.sleep(nanoseconds: 300_000_000)
            whileRunning?()
            if let c = cancelAfterEntered {
                if c > 0.3 { try await Task.sleep(nanoseconds: UInt64((c - 0.3) * 1e9)) }
                cancelledAt = Date(); task.cancel()
            }
        }
        while result.value == nil && Date().timeIntervalSince(t0) < bound { try await Task.sleep(nanoseconds: 20_000_000) }
        return Outcome(outcome: result.value, seconds: Date().timeIntervalSince(t0), temp: temp.url, output: out, cancelledAt: cancelledAt, endedAt: Date())
    }
    func tempGone(_ o: Outcome) -> Bool { o.temp.map { !FileManager.default.fileExists(atPath: $0.path) } ?? true }
    func text(_ o: Outcome) -> String { guard let x = o.outcome else { return "HUNG" }; if case .failed(let f) = x { return "\(f)" }; return "\(x)" }
    func settle(_ ledger: Ledger, _ label: String) async throws -> [String: Any] {
        try await Task.sleep(nanoseconds: 500_000_000)
        let c = ledger.counts
        XCTAssertEqual(c.duplicates, 0, "\(label): no duplicate or unknown terminal")
        XCTAssertEqual(c.outstanding, 0, "\(label): no unfinished request")
        XCTAssertEqual(c.admittedTerminals, c.admitted, "\(label): every admitted request reached exactly one terminal")
        var live = ledger.liveCompositors; let t0 = Date()
        while live > 0 && Date().timeIntervalSince(t0) < 5 { try await Task.sleep(nanoseconds: 100_000_000); live = ledger.liveCompositors }
        XCTAssertEqual(live, 0, "\(label): compositor released")
        var s = ledger.summary; s["liveCompositorsAfterSettle"] = live
        return s
    }
    func row(_ name: String, _ o: Outcome, _ extra: [String: Any] = [:]) -> [String: Any] {
        var r: [String: Any] = ["case": name, "outcome": text(o), "seconds": o.seconds, "tempRemoved": tempGone(o),
                                "outputExists": FileManager.default.fileExists(atPath: o.output.path)]
        if let c = o.cancelledAt { r["terminalAfterCancelSeconds"] = o.endedAt.timeIntervalSince(c) }
        for (k, v) in extra { r[k] = v }
        return r
    }
    func activityDelta(_ before: ExportActivity.Registry) -> (began: Int, ended: Int, live: Int, duplicateEnds: Int) {
        let a = ExportActivity.snapshot
        return (a.began - before.began, a.ended - before.ended, a.live.count, a.duplicateEnds - before.duplicateEnds)
    }

    // MARK: C0. Controlled clock: the stage deadline is per read and never compares total elapsed time (logic only, not a media export)

    func testT260C0_ControlledClockStageDeadline() throws {
        final class Clock: @unchecked Sendable { let l = NSLock(); var t = 1000.0
            func now() -> Double { l.lock(); defer { l.unlock() }; return t }
            func advance(_ d: Double) { l.lock(); t += d; l.unlock() } }
        let clock = Clock()
        let limit = SubtitleExporter.ordinaryStageDeadline
        XCTAssertEqual(limit, 30, "D-086 reuses the existing Spectrum stage value (30 s)")
        let frames = 3 * 3600 * 30 + 1   // a progressing three-hour timeline at 30 fps
        let pump = SubtitleExporter.Pump(n: frames, clock: { clock.now() })
        let start = clock.now()
        for k in 0..<frames {
            pump.beginRead(); clock.advance(0.03); pump.checkFrameDeadline(limit, spectrum: false); pump.endRead()
            clock.advance(0.005)   // writer / composite time between reads (not timed)
            if k % 9000 == 0 { pump.checkFrameDeadline(limit, spectrum: false) }
        }
        clock.advance(120); pump.checkFrameDeadline(limit, spectrum: false)   // 2 min with no read outstanding (e.g. writer back-pressure): not timed
        let elapsed = clock.now() - start
        XCTAssertGreaterThan(elapsed, 3 * 3600, "controlled elapsed time exceeds three hours")
        XCTAssertNil(pump.error, "a progressing export is never rejected because of its total elapsed time")
        XCTAssertEqual(pump.completedReads, frames)
        // one read outstanding exactly at the limit: not expired (strictly greater is required); just beyond: expired, ordinary message
        pump.beginRead(); clock.advance(limit); pump.checkFrameDeadline(limit, spectrum: false)
        XCTAssertNil(pump.error, "a read outstanding for exactly the limit has not expired")
        clock.advance(0.05); pump.checkFrameDeadline(limit, spectrum: false)
        let message = pump.error.map { "\($0)" } ?? "nil"
        XCTAssertTrue(message.contains("Export stage deadline exceeded while reading a source frame"), message)
        // the Spectrum wording is unchanged
        let sp = SubtitleExporter.Pump(n: 10, clock: { clock.now() })
        sp.beginRead(); clock.advance(31); sp.checkFrameDeadline(30, spectrum: true)
        XCTAssertTrue(sp.error.map { "\($0)" }?.contains("Internal spectrum frame deadline exceeded while reading a source frame") == true)
        Self.record("C0.controlledClock", ["frames": frames, "controlledElapsedSeconds": elapsed, "errorAfterProgressingRun": "nil",
                                           "limit": limit, "expiredMessage": message, "note": "deadline logic only; not a three-hour media export"])
    }

    // MARK: D1. Product value: a pre-render pending request (never answered) fails automatically at the 30 s stage deadline

    func testT260D1_ProductStageDeadlineOnPendingRequest() async throws {
        let (plan, m) = try await subtitlePlan()
        let srcBefore = Task259Tests.sha(m.video.url)
        let ledger = Ledger(); let g = Gate()
        hooks(ledger, withhold: { $0 == 20 }, admittedGate: (20, g))
        let before = ExportActivity.snapshot
        let o = try await export(plan, m, name: "d1-product-deadline", gate: g, bound: 75)
        XCTAssertFalse(o.hung, "not hung")
        XCTAssertTrue(text(o).contains("Export stage deadline exceeded while reading a source frame"), text(o))
        XCTAssertGreaterThanOrEqual(o.seconds, 30, "not before the 30 s stage deadline")
        XCTAssertLessThan(o.seconds, 45)
        XCTAssertTrue(tempGone(o)); XCTAssertFalse(FileManager.default.fileExists(atPath: o.output.path))
        let a = try await settle(ledger, "d1")
        XCTAssertGreaterThanOrEqual(ledger.terminals["abortedByExport", default: 0], 1, "the pending request was finished by the r3 abort")
        let d = activityDelta(before)
        XCTAssertEqual(d.began, 1); XCTAssertEqual(d.ended, 1); XCTAssertEqual(d.live, 0)
        XCTAssertEqual(Task259Tests.sha(m.video.url), srcBefore, "source media unchanged")
        Self.record("D1.productDeadline", row("pendingRequest.productDeadline30s", o, ["acct": a, "activity": ["began": d.began, "ended": d.ended, "live": d.live]]))
    }

    // MARK: D2. Ordinary path matrix (test deadline override): deadline + destination, delay, progressing work, failure, cancellation, retry

    func testT260D2_OrdinaryDeadlineMatrix() async throws {
        let (plan, m) = try await subtitlePlan()
        let srcBefore = Task259Tests.sha(m.video.url)
        var rows: [[String: Any]] = []
        let ledger = Ledger()
        // normal reference
        hooks(ledger)
        let normal = try await export(plan, m, name: "d2-normal")
        XCTAssertEqual(normal.outcome, .completed(normal.output))
        let nd = try await Fx.decode(normal.output)
        rows.append(row("normal", normal, ["frames": nd.stats.count, "acct": try await settle(ledger, "normal")]))
        // pending request, 2 s deadline, existing destination protected
        SubtitleExporter.testOrdinaryStageDeadline = 2
        ledger.reset(); hooks(ledger, withhold: { $0 == 20 })
        let protectedURL = Self.evidence.appendingPathComponent("r/d2-existing-destination.mp4")
        if !FileManager.default.fileExists(atPath: protectedURL.path) { try Data("T260 existing destination".utf8).write(to: protectedURL) }
        let protBefore = Task259Tests.sha(protectedURL)
        let dl = try await export(plan, m, name: "d2-deadline", destination: protectedURL)
        XCTAssertTrue(text(dl).contains("Export stage deadline exceeded while reading a source frame"), text(dl))
        XCTAssertLessThan(dl.seconds, 20)
        XCTAssertEqual(Task259Tests.sha(protectedURL), protBefore, "existing destination unchanged")
        XCTAssertTrue(tempGone(dl))
        let dla = try await settle(ledger, "deadline")
        XCTAssertGreaterThanOrEqual(ledger.terminals["abortedByExport", default: 0], 1)
        rows.append(row("pendingRequest.deadline2s+destination", dl, ["destinationUnchanged": Task259Tests.sha(protectedURL) == protBefore, "acct": dla]))
        // ordinary delay: one 1.5 s render under a 5 s deadline completes
        SubtitleExporter.testOrdinaryStageDeadline = 5
        ledger.reset(); hooks(ledger, delay: [20: 1.5])
        let delayed = try await export(plan, m, name: "d2-delayed")
        XCTAssertEqual(delayed.outcome, .completed(delayed.output), "an ordinary delay below the deadline is not rejected: \(text(delayed))")
        let dd = try await Fx.decode(delayed.output)
        XCTAssertEqual(dd.brights, nd.brights)
        rows.append(row("delay1.5s.deadline5s", delayed, ["frames": dd.stats.count, "acct": try await settle(ledger, "delayed")]))
        // progressing work: five 1.2 s renders under a 2 s deadline; total time exceeds the deadline several times, the export completes
        SubtitleExporter.testOrdinaryStageDeadline = 2
        ledger.reset(); hooks(ledger, delay: [10: 1.2, 20: 1.2, 30: 1.2, 40: 1.2, 50: 1.2])
        let prog = try await export(plan, m, name: "d2-progressing")
        XCTAssertEqual(prog.outcome, .completed(prog.output), "progressing work is not rejected by total elapsed time: \(text(prog))")
        XCTAssertGreaterThan(prog.seconds, 2 * 2, "total elapsed time exceeded the stage deadline")
        let pd = try await Fx.decode(prog.output)
        XCTAssertEqual(pd.brights, nd.brights)
        rows.append(row("progressing.5x1.2s.deadline2s", prog, ["frames": pd.stats.count, "acct": try await settle(ledger, "progressing")]))
        // failure (render error at frame 20)
        ledger.reset(); hooks(ledger, fail: [20])
        let failed = try await export(plan, m, name: "d2-fail")
        if case .failed = failed.outcome {} else { XCTFail("render failure must fail the export: \(text(failed))") }
        XCTAssertTrue(tempGone(failed)); XCTAssertFalse(FileManager.default.fileExists(atPath: failed.output.path))
        rows.append(row("failure", failed, ["acct": try await settle(ledger, "failure")]))
        // user cancellation during a blocked read, product deadline (30 s) in place: cancellation wins, quickly
        SubtitleExporter.testOrdinaryStageDeadline = nil
        ledger.reset(); let g = Gate()
        hooks(ledger, withhold: { $0 == 20 }, admittedGate: (20, g))
        let cancelled = try await export(plan, m, name: "d2-cancel", destination: protectedURL, gate: g, cancelAfterEntered: 1)
        XCTAssertEqual(cancelled.outcome, .cancelled, text(cancelled))
        XCTAssertLessThan(cancelled.seconds, 20)
        XCTAssertEqual(Task259Tests.sha(protectedURL), protBefore)
        XCTAssertTrue(tempGone(cancelled))
        rows.append(row("cancelDuringBlockedRead", cancelled, ["acct": try await settle(ledger, "cancel")]))
        // retry: identical to the normal run
        ledger.reset(); hooks(ledger)
        let retry = try await export(plan, m, name: "d2-retry")
        XCTAssertEqual(retry.outcome, .completed(retry.output))
        let rd = try await Fx.decode(retry.output)
        XCTAssertEqual(rd.stats.count, nd.stats.count); XCTAssertEqual(rd.brights, nd.brights, "retry equals the normal run")
        XCTAssertEqual(rd.audioOnsets.prefix(3), nd.audioOnsets.prefix(3))
        rows.append(row("retry", retry, ["frames": rd.stats.count, "acct": try await settle(ledger, "retry")]))
        XCTAssertEqual(Task259Tests.sha(m.video.url), srcBefore, "source media unchanged")
        Self.record("D2.ordinaryMatrix", ["rows": rows, "sourceUnchanged": Task259Tests.sha(m.video.url) == srcBefore])
    }

    // MARK: A1. Export activity: success (both writer paths), failure, cancellation, pre-flight refusal, duplicate end

    func testT260A1_ActivityLifetime() async throws {
        let (plan, m) = try await subtitlePlan()
        let (plain, _) = try await plainPlan()
        var rows: [[String: Any]] = []
        let ledger = Ledger()
        func check(_ label: String, _ before: ExportActivity.Registry, began: Int) -> [String: Any] {
            let d = activityDelta(before)
            XCTAssertEqual(d.began, began, "\(label): began"); XCTAssertEqual(d.ended, began, "\(label): ended exactly as often as begun")
            XCTAssertEqual(d.live, 0, "\(label): no activity retained after the export"); XCTAssertEqual(d.duplicateEnds, 0, "\(label): no duplicate end")
            return ["case": label, "began": d.began, "ended": d.ended, "live": d.live, "duplicateEnds": d.duplicateEnds]
        }
        // success, subtitle writer path; activity held during the export (frame 20 renders 1.5 s so the export is still running when sampled)
        var b = ExportActivity.snapshot
        let g0 = Gate()
        hooks(ledger, delay: [20: 1.5], admittedGate: (20, g0))
        let liveDuringBox = Box<Int>()
        let ok = try await export(plan, m, name: "a1-success", gate: g0, whileRunning: { liveDuringBox.set(ExportActivity.snapshot.live.count) })
        let liveDuring = liveDuringBox.value ?? -1
        XCTAssertEqual(liveDuring, 1, "the activity is held during the export")
        XCTAssertEqual(ok.outcome, .completed(ok.output))
        rows.append(check("success.subtitleWriter", b, began: 1).merging(["liveDuringExport": liveDuring]) { a, _ in a })
        // success, subtitle-free AVAssetExportSession path
        b = ExportActivity.snapshot
        let plainOut = try await export(plain, m, name: "a1-success-session")
        XCTAssertEqual(plainOut.outcome, .completed(plainOut.output))
        rows.append(check("success.exportSession", b, began: 1))
        // failure
        b = ExportActivity.snapshot; ledger.reset(); hooks(ledger, fail: [20])
        let failed = try await export(plan, m, name: "a1-fail")
        if case .failed = failed.outcome {} else { XCTFail(text(failed)) }
        rows.append(check("failure", b, began: 1))
        // cancellation (blocked read)
        b = ExportActivity.snapshot; ledger.reset(); let g = Gate()
        hooks(ledger, withhold: { $0 == 20 }, admittedGate: (20, g))
        let liveBlockedBox = Box<Int>()
        let c = try await export(plan, m, name: "a1-cancel", gate: g, cancelAfterEntered: 0.5, whileRunning: { liveBlockedBox.set(ExportActivity.snapshot.live.count) })
        let liveBlocked = liveBlockedBox.value ?? -1
        XCTAssertEqual(c.outcome, .cancelled)
        XCTAssertEqual(liveBlocked, 1, "the activity is held while the export is blocked")
        rows.append(check("cancellation", b, began: 1).merging(["liveWhileBlocked": liveBlocked]) { a, _ in a })
        // pre-flight refusal (destination is the source): the export never executes, no activity
        b = ExportActivity.snapshot; ledger.reset(); hooks(ledger)
        let refused = await ExportService.export(plan, to: .fromSavePanel(m.video.url), sources: [m.video], progress: { _ in })
        XCTAssertEqual(refused, .failed(.destinationIsSource))
        rows.append(check("preflightRefusal", b, began: 0))
        // duplicate terminal: end() twice ends once
        b = ExportActivity.snapshot
        let act = ExportActivity.begin(reason: "T260 duplicate end check")
        act.end(); act.end()
        let d = activityDelta(b)
        XCTAssertEqual(d.began, 1); XCTAssertEqual(d.ended, 1); XCTAssertEqual(d.duplicateEnds, 1); XCTAssertEqual(d.live, 0)
        rows.append(["case": "duplicateEnd", "began": d.began, "ended": d.ended, "duplicateEnds": d.duplicateEnds, "live": d.live])
        XCTAssertEqual(ExportActivity.options, .userInitiatedAllowingIdleSystemSleep)
        XCTAssertFalse(ExportActivity.options.contains(.idleSystemSleepDisabled), "idle system sleep is not prevented")
        XCTAssertFalse(ExportActivity.options.contains(.idleDisplaySleepDisabled), "display sleep is not prevented")
        _ = try await settle(ledger, "a1")
        Self.record("A1.activityLifetime", ["rows": rows, "optionsRaw": ExportActivity.options.rawValue, "registry": ExportActivity.snapshot.summary])
    }

    // MARK: A2. Overlapping exports: ending one export does not end the other's activity

    func testT260A2_OverlappingActivities() async throws {
        let (plan, m) = try await subtitlePlan()
        let ledger = Ledger(), g = Gate(), once = Task259Tests.OneShot(20)
        hooks(ledger, withhold: { once.take($0) }, admittedGate: (20, g))
        let before = ExportActivity.snapshot
        let aOut = Self.evidence.appendingPathComponent("r/a2-A.mp4")
        let aResult = Box<ExportOutcome>()
        let aTask = Task { let o = await ExportService.export(plan, to: .fromSavePanel(aOut), sources: [m.video], progress: { _ in }); aResult.set(o); return o }
        let t0 = Date()
        while !g.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
        try await Task.sleep(nanoseconds: 300_000_000)
        let liveA = ExportActivity.snapshot.live.count
        // B runs to completion while A is blocked; the live count is sampled while B runs
        let bTask = Task { try await self.export(plan, m, name: "a2-B") }
        let sampling = Box<Bool>()
        let sampler = Task.detached { var mx = 0; while sampling.value == nil { mx = max(mx, ExportActivity.snapshot.live.count); try? await Task.sleep(nanoseconds: 5_000_000) }; return mx }
        let bo = try await bTask.value
        sampling.set(true); let maxLive = await sampler.value
        XCTAssertEqual(bo.outcome, .completed(bo.output), text(bo))
        let liveAfterB = ExportActivity.snapshot.live.count
        XCTAssertEqual(liveA, 1, "A holds one activity")
        XCTAssertEqual(liveAfterB, 1, "B's end did not end A's activity")
        XCTAssertNil(aResult.value, "A still running")
        aTask.cancel()
        while aResult.value == nil && Date().timeIntervalSince(t0) < 45 { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertEqual(aResult.value, .cancelled)
        let d = activityDelta(before)
        XCTAssertEqual(d.began, 2); XCTAssertEqual(d.ended, 2); XCTAssertEqual(d.live, 0); XCTAssertEqual(d.duplicateEnds, 0)
        XCTAssertGreaterThanOrEqual(maxLive, 2, "both activities were held at the same time")
        let a = try await settle(ledger, "a2")
        Self.record("A2.overlap", ["liveWhileAblocked": liveA, "maxLive": maxLive, "liveAfterBcompleted": liveAfterB, "A": "\(aResult.value.map { "\($0)" } ?? "HUNG")",
                                   "B": text(bo), "began": d.began, "ended": d.ended, "live": d.live, "acct": a])
    }
}
