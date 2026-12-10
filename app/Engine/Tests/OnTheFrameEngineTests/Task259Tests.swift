import AVFoundation
import CryptoKit
import CoreVideo
import Foundation
@testable import OnTheFrameEngine
import XCTest

/// Task 259 (owner approval 2026-12-10): verification of the r3 Export stall mitigation (`ProductFrameCompositor.abortOutstandingRequests`
/// driven by `SubtitleExporter.Pump.abortCompositor`; no concurrent AVAssetReader call). Deterministic fault injection through the DEBUG
/// `ProductFrameCompositor.testHooks` (withhold = an admitted request that is never answered; injectFailure; beforeRender delay/gate).
/// Synthetic: it does not establish the cause of the historical Task 257 H8 stall (INCONCLUSIVE). Withdrawn r1/r2 results are NOT counted here.
/// Every export is awaited with an upper bound so a regression shows as a recorded HUNG failure instead of a stuck process.
/// Evidence: `$OTF_ENGINE_TEST_ROOT/t259/results.jsonl` (via `OTF_SPECTRUM_MP4_DIR`).
final class Task259Tests: SpectrumMP4TestCase {
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t259") }
    override var dir: URL { Self.evidence }
    static let hangBound: Double = 45

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: Self.evidence.appendingPathComponent("r"), withIntermediateDirectories: true)
        ProductFrameCompositor.testHooks = .init()
    }
    override func tearDown() async throws { ProductFrameCompositor.testHooks = .init() }

    nonisolated static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T259 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T259 \(kind) \(String(data: d, encoding: .utf8)!.prefix(2000))")
    }
    static func frameIndex(_ r: AVAsynchronousVideoCompositionRequest) -> Int { Int((r.compositionTime.seconds * 30).rounded()) }
    static func sha(_ url: URL) -> String {
        guard let d = try? Data(contentsOf: url) else { return "missing" }
        return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    /// Request accounting by request identity: admitted (ledger id), terminal kinds, terminals for a request that was not outstanding
    /// (duplicate or unknown), refusals after abort (never admitted), and weak references to every compositor instance seen.
    final class Ledger: @unchecked Sendable {
        let l = NSLock()
        var admitted = 0, duplicates = 0, refused = 0
        var terminals: [String: Int] = [:]
        var outstanding: [ObjectIdentifier: UInt64] = [:]
        var firstTerminalAt: [String: Date] = [:]
        final class Weak { weak var c: ProductFrameCompositor?; init(_ c: ProductFrameCompositor) { self.c = c } }
        var compositors: [Weak] = []
        func admit(_ r: AVAsynchronousVideoCompositionRequest, _ id: UInt64) { l.lock(); admitted += 1; outstanding[ObjectIdentifier(r)] = id; l.unlock() }
        func term(_ r: AVAsynchronousVideoCompositionRequest, _ kind: String) {
            l.lock(); defer { l.unlock() }
            terminals[kind, default: 0] += 1
            if firstTerminalAt[kind] == nil { firstTerminalAt[kind] = Date() }
            if kind == "refusedAfterAbort" { refused += 1; return }
            if outstanding.removeValue(forKey: ObjectIdentifier(r)) == nil { duplicates += 1 }
        }
        func saw(_ c: ProductFrameCompositor) {
            l.lock(); defer { l.unlock() }
            if !compositors.contains(where: { $0.c === c }) { compositors.append(Weak(c)) }
        }
        var liveCompositors: Int { l.lock(); defer { l.unlock() }; return compositors.filter { $0.c != nil }.count }
        func reset() { l.lock(); admitted = 0; duplicates = 0; refused = 0; terminals = [:]; outstanding = [:]; firstTerminalAt = [:]; compositors = []; l.unlock() }
        var summary: [String: Any] {
            l.lock(); defer { l.unlock() }
            return ["admitted": admitted, "terminals": terminals, "duplicates": duplicates, "outstanding": outstanding.count, "refusedAfterAbort": refused,
                    "compositorsSeen": compositors.count]
        }
        var counts: (admitted: Int, admittedTerminals: Int, duplicates: Int, outstanding: Int) {
            l.lock(); defer { l.unlock() }
            return (admitted, terminals.filter { $0.key != "refusedAfterAbort" }.values.reduce(0, +), duplicates, outstanding.count)
        }
    }
    final class Gate: @unchecked Sendable {
        let s = DispatchSemaphore(value: 0); let l = NSLock(); var opened = false; var entered = false; var openedAt: Date?
        func enter() { l.lock(); entered = true; l.unlock() }
        func wait() { enter(); s.wait() }
        func open() { l.lock(); defer { l.unlock() }; if !opened { opened = true; openedAt = Date(); s.signal() } }
        var wasEntered: Bool { l.lock(); defer { l.unlock() }; return entered }
    }
    /// Withholds the first request for one frame only (later requests for that frame, e.g. of another export, are served).
    final class OneShot: @unchecked Sendable {
        let l = NSLock(); var used = false; let frame: Int
        init(_ frame: Int) { self.frame = frame }
        func take(_ k: Int) -> Bool { l.lock(); defer { l.unlock() }; if k == frame && !used { used = true; return true }; return false }
    }
    func hooks(_ ledger: Ledger, withhold: ((Int) -> Bool)? = nil, fail: Set<Int> = [], delay: [Int: Double] = [:], gate: (Int, Gate)? = nil,
               admittedGate: (Int, Gate)? = nil, deliverDelay: Double = 0) {
        var h = ProductFrameCompositor.TestHooks()
        h.admitted = { r, id in ledger.admit(r, id); if let admittedGate, Self.frameIndex(r) == admittedGate.0 { admittedGate.1.enter() } }
        h.terminal = { r, kind in ledger.term(r, kind) }
        if let withhold { h.withhold = { withhold(Self.frameIndex($0)) } }
        if !fail.isEmpty { h.injectFailure = { fail.contains(Self.frameIndex($0)) } }
        h.beforeRender = { c, r in
            ledger.saw(c)
            let k = Self.frameIndex(r)
            if let d = delay[k] { Thread.sleep(forTimeInterval: d) }
            if let gate, gate.0 == k { gate.1.wait() }
        }
        if deliverDelay > 0 { h.beforeDeliver = { _, _ in Thread.sleep(forTimeInterval: deliverDelay) } }
        ProductFrameCompositor.testHooks = h
    }

    // MARK: fixtures and bounded export

    func spectrumTimeline() async throws -> (Timeline, [MediaAsset], Fx.Media) {
        let m = try await media()
        let base = try Fx.base(m, source: m.tone)
        let t = try base.timeline.addingSpectrum(lane: base.low, at: 0, length: 10, sourceKey: base.key, style: Fx.style(.digital))
        return (t, [m.video, m.tone], m)
    }
    func subtitlePlan() async throws -> (PlannedComposition, Fx.Media) {
        let m = try await media()
        let sub = UUID()
        let ts = try Timeline().registering(m.video).inserting(media: m.video.id).addingLane(.subtitle, name: "S", id: sub)
            .addingSubtitle(lane: sub, at: 5, length: 20, text: "T259", style: Fx.subtitleStyle)
        return (try await CompositionPlanner.plan(ts, media: [m.video.id: m.video], settings: .m1), m)
    }
    func limits(step: Double, job: Double) -> SpectrumTimelineExportLimits {
        SpectrumTimelineExportLimits(stepTimeout: step, jobTimeout: job, frameMemoryBudgetBytes: 128 << 20)
    }
    struct Outcome { let outcome: ExportOutcome?; let seconds: Double; let temp: URL?; let output: URL; let cancelledAt: Date?; let endedAt: Date
        var hung: Bool { outcome == nil }
    }
    final class Box<T>: @unchecked Sendable { let l = NSLock(); var v: T?; func set(_ x: T) { l.lock(); if v == nil { v = x }; l.unlock() }
        var value: T? { l.lock(); defer { l.unlock() }; return v } }

    /// Runs `op` as a task; cancels it after `cancelAfter` s or 300 ms after `cancelWhen` was entered; waits at most `hangBound` s.
    func run(name: String, cancelAfter: Double? = nil, cancelWhen: Gate? = nil,
             _ op: @escaping @Sendable (_ options: ExportService.Options) async -> ExportOutcome, output: URL) async throws -> Outcome {
        let temp = SubtitlePumpFixture.TempBox()
        let options = ExportService.Options(onTempDirectory: { temp.set($0) })
        let t0 = Date()
        let result = Box<ExportOutcome>()
        let task = Task { let o = await op(options); result.set(o); return o }
        var cancelledAt: Date?
        if let cancelWhen {
            while !cancelWhen.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
            try await Task.sleep(nanoseconds: 300_000_000)
            cancelledAt = Date(); task.cancel()
        } else if let cancelAfter {
            if cancelAfter > 0 { try await Task.sleep(nanoseconds: UInt64(cancelAfter * 1e9)) }
            cancelledAt = Date(); task.cancel()
        }
        while result.value == nil && Date().timeIntervalSince(t0) < Self.hangBound { try await Task.sleep(nanoseconds: 20_000_000) }
        return Outcome(outcome: result.value, seconds: Date().timeIntervalSince(t0), temp: temp.url, output: output, cancelledAt: cancelledAt, endedAt: Date())
    }
    func spectrum(_ t: Timeline, _ assets: [MediaAsset], name: String, limits l: SpectrumTimelineExportLimits, cancelAfter: Double? = nil,
                  cancelWhen: Gate? = nil, destination: URL? = nil) async throws -> Outcome {
        let out = destination ?? Self.evidence.appendingPathComponent("r/\(name).mp4")
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return try await run(name: name, cancelAfter: cancelAfter, cancelWhen: cancelWhen, { options in
            await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(out), limits: l, options: options)
        }, output: out)
    }
    func ordinary(_ plan: PlannedComposition, _ m: Fx.Media, name: String, cancelAfter: Double? = nil, cancelWhen: Gate? = nil,
                  destination: URL? = nil) async throws -> Outcome {
        let out = destination ?? Self.evidence.appendingPathComponent("r/\(name).mp4")
        return try await run(name: name, cancelAfter: cancelAfter, cancelWhen: cancelWhen, { options in
            await ExportService.export(plan, to: .fromSavePanel(out), sources: [m.video], options: options, progress: { _ in })
        }, output: out)
    }
    func tempGone(_ o: Outcome) -> Bool { o.temp.map { !FileManager.default.fileExists(atPath: $0.path) } ?? true }
    func text(_ o: Outcome) -> String {
        guard let x = o.outcome else { return "HUNG" }
        if case .failed(let f) = x { return "\(f)" }; return "\(x)"
    }
    /// Settles, then checks exactly-once accounting and compositor release for one export.
    func settleAndCheck(_ ledger: Ledger, _ label: String, expectCompositorRelease: Bool = true) async throws -> [String: Any] {
        try await Task.sleep(nanoseconds: 500_000_000)
        let c = ledger.counts
        XCTAssertEqual(c.duplicates, 0, "\(label): no duplicate or unknown terminal")
        XCTAssertEqual(c.outstanding, 0, "\(label): no abandoned request")
        XCTAssertEqual(c.admittedTerminals, c.admitted, "\(label): every admitted request reached exactly one terminal")
        var s = ledger.summary
        if expectCompositorRelease {
            var live = ledger.liveCompositors
            let t0 = Date()
            while live > 0 && Date().timeIntervalSince(t0) < 5 { try await Task.sleep(nanoseconds: 100_000_000); live = ledger.liveCompositors }
            XCTAssertEqual(live, 0, "\(label): compositor (and its normalizer / CIContext) released")
            s["liveCompositorsAfterSettle"] = live
        }
        return s
    }
    func row(_ name: String, _ o: Outcome, _ extra: [String: Any] = [:]) -> [String: Any] {
        var r: [String: Any] = ["case": name, "outcome": text(o), "seconds": o.seconds, "tempRemoved": tempGone(o),
                                "outputExists": FileManager.default.fileExists(atPath: o.output.path)]
        if let c = o.cancelledAt { r["terminalAfterCancelSeconds"] = o.endedAt.timeIntervalSince(c) }
        for (k, v) in extra { r[k] = v }
        return r
    }

    // MARK: R0. The reader output owns one ProductFrameCompositor instance per reader (abort is per export)

    func testT259R0_ReaderOutputOwnsDistinctProductCompositor() async throws {
        let (t, assets, _) = try await spectrumTimeline()
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let plan = try await CompositionPlanner.plan(t, media: media, settings: .m1)
        func open() async throws -> (AVAssetReader, AVAssetReaderVideoCompositionOutput) {
            let r = try AVAssetReader(asset: plan.composition)
            let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video),
                                                        videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: SubtitleExporter.pixelFormat])
            o.videoComposition = plan.renderingVideoComposition; r.add(o); XCTAssertTrue(r.startReading()); return (r, o)
        }
        let (r1, o1) = try await open(), (r2, o2) = try await open()
        let c1 = o1.customVideoCompositor as? ProductFrameCompositor, c2 = o2.customVideoCompositor as? ProductFrameCompositor
        XCTAssertNotNil(c1, "the rendering composition's compositor is reachable after startReading")
        XCTAssertNotNil(c2)
        XCTAssertFalse(c1 === c2, "two readers (two exports) have distinct compositor instances")
        Self.record("R0.ownership", ["c1": c1 != nil, "c2": c2 != nil, "distinct": c1 !== c2])
        r1.cancelReading(); r2.cancelReading()
    }

    // MARK: R1. Spectrum fault matrix: cases 1, 2, 3+12, 4, 6, 11

    func testT259R1_SpectrumFaultMatrix() async throws {
        let (t, assets, m) = try await spectrumTimeline()
        let srcBefore = [m.video.url, m.tone.url].map(Self.sha)
        var rows: [[String: Any]] = []
        let ledger = Ledger()
        // 1 normal
        hooks(ledger)
        let normal = try await spectrum(t, assets, name: "r1-normal", limits: limits(step: 30, job: 300))
        XCTAssertEqual(normal.outcome, .completed(normal.output))
        let nd = try await Fx.decode(normal.output)
        XCTAssertEqual(nd.stats.count, 60)
        rows.append(row("1.normal", normal, ["frames": nd.stats.count, "audioOnsets": Array(nd.audioOnsets.prefix(3)), "acct": try await settleAndCheck(ledger, "normal")]))
        // 2 delayed but valid (1.5 s < 5 s frame deadline): not rejected
        ledger.reset(); hooks(ledger, delay: [20: 1.5])
        let delayed = try await spectrum(t, assets, name: "r1-delayed", limits: limits(step: 5, job: 300))
        XCTAssertEqual(delayed.outcome, .completed(delayed.output), "a slow but progressing reader is not rejected")
        let dd = try await Fx.decode(delayed.output)
        XCTAssertEqual(dd.stats.count, 60); XCTAssertEqual(dd.audioOnsets.prefix(3), nd.audioOnsets.prefix(3))
        rows.append(row("2.delayed1.5s", delayed, ["frames": dd.stats.count, "acct": try await settleAndCheck(ledger, "delayed")]))
        // 3 + 12 missing response: frame deadline (2 s) while reading; existing destination protected
        ledger.reset(); hooks(ledger, withhold: { $0 == 20 })
        let protectedURL = Self.evidence.appendingPathComponent("r/r1-existing-destination.mp4")
        if !FileManager.default.fileExists(atPath: protectedURL.path) { try Data("T259 existing destination".utf8).write(to: protectedURL) }
        let protBefore = Self.sha(protectedURL)
        let missing = try await spectrum(t, assets, name: "r1-missing", limits: limits(step: 2, job: 300), destination: protectedURL)
        XCTAssertFalse(missing.hung, "missing response: not hung")
        XCTAssertTrue(text(missing).contains("deadline exceeded while reading"), "missing response ends at the frame deadline: \(text(missing))")
        XCTAssertLessThan(missing.seconds, 20)
        XCTAssertEqual(Self.sha(protectedURL), protBefore, "existing destination unchanged")
        XCTAssertTrue(tempGone(missing))
        let ma = try await settleAndCheck(ledger, "missing")
        XCTAssertGreaterThanOrEqual(ledger.terminals["abortedByExport", default: 0], 1, "the withheld request was finished by the r3 abort")
        rows.append(row("3.missingResponse+12.destination", missing, ["destinationUnchanged": Self.sha(protectedURL) == protBefore, "acct": ma]))
        // 4 reader failure (render error for frame 20)
        ledger.reset(); hooks(ledger, fail: [20])
        let failed = try await spectrum(t, assets, name: "r1-readerfail", limits: limits(step: 30, job: 300))
        if case .failed = failed.outcome {} else { XCTFail("reader failure must fail the export: \(text(failed))") }
        XCTAssertFalse(FileManager.default.fileExists(atPath: failed.output.path)); XCTAssertTrue(tempGone(failed))
        rows.append(row("4.readerFailure", failed, ["acct": try await settleAndCheck(ledger, "readerFailure")]))
        // 6 job deadline (3 s) during a blocked read (limits contract: job >= step)
        ledger.reset(); hooks(ledger, withhold: { $0 == 20 })
        let job = try await spectrum(t, assets, name: "r1-jobdeadline", limits: limits(step: 3, job: 3))
        XCTAssertTrue(text(job).contains("job deadline exceeded"), "job deadline observed while blocked: \(text(job))")
        XCTAssertLessThan(job.seconds, 20); XCTAssertTrue(tempGone(job)); XCTAssertFalse(FileManager.default.fileExists(atPath: job.output.path))
        rows.append(row("6.jobDeadlineWhileBlocked", job, ["acct": try await settleAndCheck(ledger, "jobDeadline")]))
        // 11 immediate successful export after recovery
        ledger.reset(); hooks(ledger)
        let after = try await spectrum(t, assets, name: "r1-after", limits: limits(step: 30, job: 300))
        XCTAssertEqual(after.outcome, .completed(after.output))
        let ad = try await Fx.decode(after.output)
        XCTAssertEqual(ad.stats.count, 60); XCTAssertEqual(ad.audioOnsets.prefix(3), nd.audioOnsets.prefix(3), "A/V timing after recovery equals the normal run")
        rows.append(row("11.afterRecovery", after, ["frames": ad.stats.count, "audioOnsets": Array(ad.audioOnsets.prefix(3)), "acct": try await settleAndCheck(ledger, "after")]))
        XCTAssertEqual([m.video.url, m.tone.url].map(Self.sha), srcBefore, "source media unchanged")
        Self.record("R1.spectrumFaultMatrix", ["rows": rows, "sourcesUnchanged": [m.video.url, m.tone.url].map(Self.sha) == srcBefore])
    }

    // MARK: R2. Case 5: user cancellation during a blocked read (Spectrum; the 30 s frame deadline would not fire)

    func testT259R2_SpectrumCancellationDuringBlockedRead() async throws {
        let (t, assets, _) = try await spectrumTimeline()
        let ledger = Ledger(), g = Gate()
        hooks(ledger, withhold: { $0 == 20 }, admittedGate: (20, g))
        let o = try await spectrum(t, assets, name: "r2-cancel-blocked", limits: limits(step: 30, job: 300), cancelWhen: g)
        XCTAssertEqual(o.outcome, .cancelled, "cancellation ends an export blocked in a read: \(text(o))")
        XCTAssertLessThan(o.seconds, 25)
        XCTAssertTrue(tempGone(o)); XCTAssertFalse(FileManager.default.fileExists(atPath: o.output.path))
        let a = try await settleAndCheck(ledger, "cancelBlocked")
        XCTAssertGreaterThanOrEqual(ledger.terminals["abortedByExport", default: 0], 1)
        Self.record("R2.spectrumCancelBlocked", row("5.cancelDuringBlockedRead", o, ["acct": a]))
    }

    // MARK: R3. Cases 7 and 8: an executing render during a deadline or a cancellation is awaited, then the export ends; no revival

    func testT259R3_ActiveRenderDuringDeadlineAndCancellation() async throws {
        let (t, assets, _) = try await spectrumTimeline()
        var rows: [[String: Any]] = []
        // 7 deadline (2 s) while frame 20's render executes for 6 s: terminal failure after the render returns, never revived
        let ledger = Ledger(), gate = Gate()
        hooks(ledger, gate: (20, gate))
        Task.detached { while !gate.wasEntered { try? await Task.sleep(nanoseconds: 10_000_000) }; try? await Task.sleep(nanoseconds: 6_000_000_000); gate.open() }
        let o = try await spectrum(t, assets, name: "r3-deadline-active", limits: limits(step: 2, job: 300))
        XCTAssertTrue(text(o).contains("deadline exceeded"), "terminal failure: \(text(o))")
        XCTAssertFalse(FileManager.default.fileExists(atPath: o.output.path)); XCTAssertTrue(tempGone(o))
        let endAfterRelease = gate.openedAt.map { o.endedAt.timeIntervalSince($0) } ?? -1
        XCTAssertGreaterThanOrEqual(endAfterRelease, -0.1, "the executing render is awaited (ended after its release)")
        rows.append(row("7.lateCompletionAfterDeadline", o, ["endAfterRenderRelease": endAfterRelease, "acct": try await settleAndCheck(ledger, "deadlineActive")]))
        // 8 cancellation while frame 20's render executes (released 2 s after the cancellation)
        ledger.reset(); let g2 = Gate()
        hooks(ledger, gate: (20, g2))
        Task.detached { while !g2.wasEntered { try? await Task.sleep(nanoseconds: 10_000_000) }; try? await Task.sleep(nanoseconds: 2_300_000_000); g2.open() }
        let c = try await spectrum(t, assets, name: "r3-cancel-active", limits: limits(step: 30, job: 300), cancelWhen: g2)
        XCTAssertEqual(c.outcome, .cancelled, "cancellation during an executing render: \(text(c))")
        XCTAssertFalse(FileManager.default.fileExists(atPath: c.output.path)); XCTAssertTrue(tempGone(c))
        let cr = g2.openedAt.map { c.endedAt.timeIntervalSince($0) } ?? -1
        rows.append(row("8.cancelDuringActiveRender", c, ["endAfterRenderRelease": cr, "acct": try await settleAndCheck(ledger, "cancelActive")]))
        Self.record("R3.activeRender", ["rows": rows])
    }

    // MARK: R4. Ordinary subtitle export (same SubtitleExporter pump; no deadline exists on this path)

    func testT259R4_OrdinarySubtitleExport() async throws {
        let (plan, m) = try await subtitlePlan()
        let srcBefore = Self.sha(m.video.url)
        var rows: [[String: Any]] = []
        let ledger = Ledger()
        hooks(ledger)
        let normal = try await ordinary(plan, m, name: "r4-normal")
        XCTAssertEqual(normal.outcome, .completed(normal.output))
        let nd = try await Fx.decode(normal.output)
        rows.append(row("1.normal", normal, ["frames": nd.stats.count, "acct": try await settleAndCheck(ledger, "ord.normal")]))
        // missing response, no cancellation: no deadline on this path; still blocked after 5 s (limitation recorded, not changed), then cancel ends it
        ledger.reset(); let g = Gate()
        hooks(ledger, withhold: { $0 == 20 }, admittedGate: (20, g))
        let blocked = try await run(name: "r4-blocked-then-cancel", { options in
            let out = Self.evidence.appendingPathComponent("r/r4-blocked-then-cancel.mp4")
            return await ExportService.export(plan, to: .fromSavePanel(out), sources: [m.video], options: options, progress: { _ in })
        }, output: Self.evidence.appendingPathComponent("r/r4-blocked-then-cancel.mp4"), cancelAfterProbe: (g, 5))
        XCTAssertEqual(blocked.outcome, .cancelled, "ordinary: cancellation ends a blocked read: \(text(blocked))")
        XCTAssertTrue(tempGone(blocked))
        rows.append(row("3+5.missingResponseNoDeadlineThenCancel", blocked, ["stillRunningAfter5s": probeStillRunning, "acct": try await settleAndCheck(ledger, "ord.blocked")]))
        // reader failure
        ledger.reset(); hooks(ledger, fail: [20])
        let failed = try await ordinary(plan, m, name: "r4-readerfail")
        if case .failed = failed.outcome {} else { XCTFail("ordinary reader failure must fail: \(text(failed))") }
        XCTAssertTrue(tempGone(failed)); XCTAssertFalse(FileManager.default.fileExists(atPath: failed.output.path))
        rows.append(row("4.readerFailure", failed, ["acct": try await settleAndCheck(ledger, "ord.fail")]))
        // cancellation during an executing render
        ledger.reset(); let g2 = Gate()
        hooks(ledger, gate: (20, g2))
        Task.detached { while !g2.wasEntered { try? await Task.sleep(nanoseconds: 10_000_000) }; try? await Task.sleep(nanoseconds: 2_000_000_000); g2.open() }
        let ca = try await ordinary(plan, m, name: "r4-cancel-active", cancelWhen: g2)
        XCTAssertEqual(ca.outcome, .cancelled, "ordinary cancel during active render: \(text(ca))")
        XCTAssertTrue(tempGone(ca))
        rows.append(row("8.cancelDuringActiveRender", ca, ["acct": try await settleAndCheck(ledger, "ord.cancelActive")]))
        // 12 existing destination + 11 recovery: subtitle frames and timing equal the normal run
        ledger.reset(); hooks(ledger)
        let protectedURL = Self.evidence.appendingPathComponent("r/r4-existing-destination.mp4")
        if !FileManager.default.fileExists(atPath: protectedURL.path) { try Data("T259 existing destination".utf8).write(to: protectedURL) }
        let protBefore = Self.sha(protectedURL)
        let g3 = Gate()
        hooks(ledger, withhold: { $0 == 20 }, admittedGate: (20, g3))
        let prot = try await ordinary(plan, m, name: "r4-protect", cancelWhen: g3, destination: protectedURL)
        XCTAssertEqual(prot.outcome, .cancelled); XCTAssertEqual(Self.sha(protectedURL), protBefore, "existing destination unchanged")
        _ = try await settleAndCheck(ledger, "ord.protect")
        ledger.reset(); hooks(ledger)
        let after = try await ordinary(plan, m, name: "r4-after")
        XCTAssertEqual(after.outcome, .completed(after.output))
        let ad = try await Fx.decode(after.output)
        XCTAssertEqual(ad.stats.count, nd.stats.count)
        XCTAssertEqual(ad.brights, nd.brights, "subtitle pixels per frame equal the normal run")
        XCTAssertEqual(ad.audioOnsets.prefix(3), nd.audioOnsets.prefix(3))
        rows.append(row("11.afterRecovery+12.destination", after, ["frames": ad.stats.count, "destinationUnchanged": Self.sha(protectedURL) == protBefore,
                                                                   "acct": try await settleAndCheck(ledger, "ord.after")]))
        XCTAssertEqual(Self.sha(m.video.url), srcBefore, "source media unchanged")
        Self.record("R4.ordinarySubtitle", ["rows": rows, "sourceUnchanged": Self.sha(m.video.url) == srcBefore])
    }
    var probeStillRunning = false
    /// Variant of `run`: waits until `probe.0` was entered, checks after `probe.1` s that the export is still running, then cancels.
    func run(name: String, _ op: @escaping @Sendable (_ options: ExportService.Options) async -> ExportOutcome, output: URL,
             cancelAfterProbe probe: (Gate, Double)) async throws -> Outcome {
        let temp = SubtitlePumpFixture.TempBox()
        let options = ExportService.Options(onTempDirectory: { temp.set($0) })
        let t0 = Date(), result = Box<ExportOutcome>()
        let task = Task { let o = await op(options); result.set(o); return o }
        while !probe.0.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
        try await Task.sleep(nanoseconds: UInt64(probe.1 * 1e9))
        probeStillRunning = result.value == nil
        let cancelledAt = Date(); task.cancel()
        while result.value == nil && Date().timeIntervalSince(t0) < Self.hangBound + probe.1 { try await Task.sleep(nanoseconds: 20_000_000) }
        return Outcome(outcome: result.value, seconds: Date().timeIntervalSince(t0), temp: temp.url, output: output, cancelledAt: cancelledAt, endedAt: Date())
    }

    // MARK: R5. Case 9: concurrent independent exports; aborting one does not affect the other

    func testT259R5_ConcurrentExportIsolation() async throws {
        let (t, assets, _) = try await spectrumTimeline()
        let (plan, m) = try await subtitlePlan()
        let ledger = Ledger(), g = Gate(), once = OneShot(20)
        hooks(ledger, withhold: { once.take($0) }, admittedGate: (20, g))
        // A: Spectrum, its first frame-20 request is withheld (blocked)
        let aOut = Self.evidence.appendingPathComponent("r/r5-A.mp4")
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let aResult = Box<ExportOutcome>()
        let aTask = Task { let o = await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(aOut),
                                                                               limits: self.limits(step: 30, job: 300)); aResult.set(o); return o }
        let t0 = Date()
        while !g.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
        // B: ordinary subtitle export started while A is blocked; A is cancelled while B runs
        let b = Task { try await self.ordinary(plan, m, name: "r5-B") }
        try await Task.sleep(nanoseconds: 400_000_000)
        let cancelAt = Date(); aTask.cancel()
        while aResult.value == nil && Date().timeIntervalSince(t0) < Self.hangBound { try await Task.sleep(nanoseconds: 20_000_000) }
        let bo = try await b.value
        XCTAssertEqual(aResult.value, .cancelled, "A cancelled")
        XCTAssertEqual(bo.outcome, .completed(bo.output), "B unaffected: \(text(bo))")
        let bd = try await Fx.decode(bo.output)
        let ref = try await ordinary(plan, m, name: "r5-B-ref")
        let rd = try await Fx.decode(ref.output)
        XCTAssertEqual(bd.stats.count, rd.stats.count); XCTAssertEqual(bd.brights, rd.brights, "B content equals an isolated run")
        XCTAssertFalse(FileManager.default.fileExists(atPath: aOut.path))
        let a = try await settleAndCheck(ledger, "concurrent")
        Self.record("R5.concurrent", ["A": "\(aResult.value.map { "\($0)" } ?? "HUNG")", "AterminalAfterCancel": Date().timeIntervalSince(cancelAt),
                                      "B": text(bo), "Bframes": bd.stats.count, "BequalsIsolated": bd.brights == rd.brights, "acct": a])
    }

    // MARK: R6. Case 10 and timing races: repeated cancellation/failure across both paths, then success

    func testT259R6_RepeatedRacesThenSuccess() async throws {
        let (t, assets, _) = try await spectrumTimeline()
        let (plan, m) = try await subtitlePlan()
        let ledger = Ledger()
        var rows: [String] = [], admittedTotal = 0, terminalTotal = 0, dupTotal = 0, aborted = 0
        let cancelDelays: [Double] = [0, 0.02, 0.05, 0.1, 0.2, 0.35, 0.5, 0.8, 1.2]
        for i in 0..<24 {
            ledger.reset()
            let spectrumPath = i % 2 == 0
            let o: Outcome
            switch i % 6 {
            case 0, 1:   // cancellation at a spread of times; a short delivery delay widens the "during completion" window
                hooks(ledger, deliverDelay: 0.004)
                let d = cancelDelays[(i / 2) % cancelDelays.count]
                o = spectrumPath ? try await spectrum(t, assets, name: "r6-\(i)-cancel", limits: limits(step: 30, job: 300), cancelAfter: d)
                                 : try await ordinary(plan, m, name: "r6-\(i)-cancel", cancelAfter: d)
            case 2, 3:   // render failure at a varying frame
                hooks(ledger, fail: [8 + i])
                o = spectrumPath ? try await spectrum(t, assets, name: "r6-\(i)-fail", limits: limits(step: 30, job: 300))
                                 : try await ordinary(plan, m, name: "r6-\(i)-fail")
            default:     // withheld request, then cancellation (both paths) or deadline (Spectrum)
                let g = Gate(); hooks(ledger, withhold: { $0 == 10 + i }, admittedGate: (10 + i, g))
                o = spectrumPath ? try await spectrum(t, assets, name: "r6-\(i)-withhold-deadline", limits: limits(step: 2, job: 300))
                                 : try await ordinary(plan, m, name: "r6-\(i)-withhold-cancel", cancelWhen: g)
            }
            XCTAssertFalse(o.hung, "iteration \(i) not hung")
            XCTAssertLessThan(o.seconds, 25, "iteration \(i) bounded")
            XCTAssertTrue(tempGone(o), "iteration \(i) temp removed")
            if case .completed = o.outcome { XCTAssertLessThan(i % 6, 2, "only a cancellation may lose the race to completion") }
            else { XCTAssertFalse(FileManager.default.fileExists(atPath: o.output.path), "iteration \(i): no output promoted") }
            let acct = try await settleAndCheck(ledger, "iteration \(i)")
            let c = ledger.counts
            admittedTotal += c.admitted; terminalTotal += c.admittedTerminals; dupTotal += c.duplicates
            aborted += ledger.terminals["abortedByExport", default: 0]
            rows.append("\(i):\(spectrumPath ? "S" : "O"):\(text(o).prefix(50)):\(String(format: "%.2f", o.seconds)):\(acct["terminals"] ?? "")")
        }
        ledger.reset(); hooks(ledger)
        let ok = try await spectrum(t, assets, name: "r6-final", limits: limits(step: 30, job: 300))
        XCTAssertEqual(ok.outcome, .completed(ok.output))
        let d = try await Fx.decode(ok.output)
        XCTAssertEqual(d.stats.count, 60)
        let okO = try await ordinary(plan, m, name: "r6-final-ordinary")
        XCTAssertEqual(okO.outcome, .completed(okO.output))
        Self.record("R6.races", ["iterations": rows, "admittedTotal": admittedTotal, "terminalTotal": terminalTotal, "duplicates": dupTotal,
                                 "abortedByExport": aborted, "final": text(ok), "finalFrames": d.stats.count, "finalOrdinary": text(okO)])
    }
}

extension SpectrumMP4Fixture.Decoded {
    /// Per-frame (yellow, white, hotOutside) counts in frame order (white = subtitle text pixels).
    var brights: [String] { stats.keys.sorted().map { let s = stats[$0]!; return "\(s.yellow)/\(s.white)/\(s.hotOutside)" } }
}
