import AVFoundation
import CryptoKit
import CoreGraphics
import CoreVideo
import Foundation
@testable import OnTheFrameEngine
import XCTest

/// Task 258 (owner approval 2026-12-10): Export reliability (reader stall) and P1/Export edge parity.
/// R: deterministic reader fault injection through the DEBUG `ProductFrameCompositor.testHooks` (withhold = a compositor request that is
///    never answered, the Task 257 H8 signature of a reader blocked with no render thread; injectFailure; beforeRender delay/block).
///    Synthetic: it does not prove that the historical H8 stall had the same cause (H8 stays INCONCLUSIVE).
/// P: full-frame spatial analysis of SharedFramePreviewCompositor (P1) versus ProductFrameCompositor (Export) and the edge mechanism.
/// Evidence: `$OTF_ENGINE_TEST_ROOT/t258/results.jsonl`.
final class Task258Tests: SpectrumMP4TestCase {
    struct Failure: Error, CustomStringConvertible { let description: String; init(_ s: String) { description = s } }
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t258") }
    override var dir: URL { Self.evidence }

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: Self.evidence, withIntermediateDirectories: true)
        ProductFrameCompositor.testHooks = .init()
    }
    override func tearDown() async throws { ProductFrameCompositor.testHooks = .init() }
    /// The R tests exercised the Task 258 stall correction r1/r2 (concurrent AVAssetReader.cancelReading). It was WITHDRAWN after it crashed the
    /// test process once (R2C, PRODUCT_FAILURE); SubtitleExport.swift is the HEAD version again, where a missing compositor response blocks
    /// without a deadline (these tests would hang). Results of R1B/R2C are kept as evidence. Re-enable only with an approved replacement (r3 proposal).
    func skipWithdrawnStallCorrection() throws {
        throw XCTSkip("Task 258 stall correction r1/r2 withdrawn (R2C crash); see Reliability-T258-ER/PROPOSAL-T258-stall-r3.txt")
    }

    static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T258 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T258 \(kind) \(String(data: d, encoding: .utf8)!.prefix(2000))")
    }
    static func frameIndex(_ r: AVAsynchronousVideoCompositionRequest) -> Int { Int((r.compositionTime.seconds * 30).rounded()) }

    /// Request accounting through the hooks: admitted count and terminal kinds (each AVFoundation request may finish only once).
    final class Ledger: @unchecked Sendable {
        let l = NSLock(); var admitted = 0; var terminals: [String: Int] = [:]; var admittedFrames: [Int] = []
        func admit(_ k: Int) { l.lock(); admitted += 1; admittedFrames.append(k); l.unlock() }
        func term(_ kind: String) { l.lock(); terminals[kind, default: 0] += 1; l.unlock() }
        var snapshot: (Int, [String: Int]) { l.lock(); defer { l.unlock() }; return (admitted, terminals) }
        func reset() { l.lock(); admitted = 0; terminals = [:]; admittedFrames = []; l.unlock() }
    }
    final class Gate: @unchecked Sendable {
        let s = DispatchSemaphore(value: 0); let l = NSLock(); var opened = false; var entered = false
        func wait() { l.lock(); entered = true; l.unlock(); s.wait() }
        func open() { l.lock(); defer { l.unlock() }; if !opened { opened = true; s.signal() } }
        var wasEntered: Bool { l.lock(); defer { l.unlock() }; return entered }
    }
    func hooks(_ ledger: Ledger, withhold: Set<Int> = [], fail: Set<Int> = [], delay: [Int: Double] = [:], gate: (Int, Gate)? = nil) {
        var h = ProductFrameCompositor.TestHooks()
        h.admitted = { r, _ in ledger.admit(Self.frameIndex(r)) }
        h.terminal = { _, kind in ledger.term(kind) }
        if !withhold.isEmpty { h.withhold = { withhold.contains(Self.frameIndex($0)) } }
        if !fail.isEmpty { h.injectFailure = { fail.contains(Self.frameIndex($0)) } }
        if !delay.isEmpty || gate != nil {
            h.beforeRender = { _, r in
                let k = Self.frameIndex(r)
                if let d = delay[k] { Thread.sleep(forTimeInterval: d) }
                if let gate, gate.0 == k { gate.1.wait() }
            }
        }
        ProductFrameCompositor.testHooks = h
    }

    static func sha(_ url: URL) -> String {
        guard let d = try? Data(contentsOf: url) else { return "missing" }
        return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: fixtures

    /// Spectrum timeline on the existing 2 s fixture (60 frames). The Spectrum item is short (frames 0..<10) so DEBUG -Onone runs stay
    /// fast; the writer overlay (and therefore the Spectrum frame/job deadlines) is active for the whole export.
    func spectrumTimeline() async throws -> (Timeline, [MediaAsset], Fx.Media) {
        let m = try await media()
        let base = try Fx.base(m, source: m.tone)
        let t = try base.timeline.addingSpectrum(lane: base.low, at: 0, length: 10, sourceKey: base.key, style: Fx.style(.digital))
        return (t, [m.video, m.tone], m)
    }
    func limits(step: Double, job: Double) -> SpectrumTimelineExportLimits {
        SpectrumTimelineExportLimits(stepTimeout: step, jobTimeout: job, frameMemoryBudgetBytes: 128 << 20)
    }
    struct Outcome { let outcome: ExportOutcome; let seconds: Double; let temp: URL?; let output: URL }
    /// One Spectrum export with an optional cancellation; returns outcome, wall seconds and the export's temp directory.
    func export(_ t: Timeline, _ assets: [MediaAsset], name: String, limits: SpectrumTimelineExportLimits, cancelAfter: Double? = nil,
                cancelWhen: Gate? = nil, destination: ExportDestination? = nil) async throws -> Outcome {
        let out = Self.evidence.appendingPathComponent("r/\(name).mp4")
        try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
        let temp = SubtitlePumpFixture.TempBox()
        let options = ExportService.Options(onTempDirectory: { temp.set($0) })
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let d = destination ?? .fromSavePanel(out)
        let t0 = Date()
        let task = Task { await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: d, limits: limits, options: options) }
        if let cancelWhen {
            while !cancelWhen.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
            try await Task.sleep(nanoseconds: 300_000_000)
            task.cancel()
        } else if let cancelAfter {
            try await Task.sleep(nanoseconds: UInt64(cancelAfter * 1e9)); task.cancel()
        }
        let o = await task.value
        return Outcome(outcome: o, seconds: Date().timeIntervalSince(t0), temp: temp.url, output: d.url)
    }
    func tempGone(_ o: Outcome) -> Bool { o.temp.map { !FileManager.default.fileExists(atPath: $0.path) } ?? true }
    func failureText(_ o: ExportOutcome) -> String { if case .failed(let f) = o { return "\(f)" }; return "\(o)" }

    // MARK: R0. Mechanism: a reader whose compositor request is never answered blocks copyNextSampleBuffer; cancelReading releases it

    func testT258R0_BlockedReadMechanismAndCancelReading() async throws {
        try skipWithdrawnStallCorrection()
        let (t, assets, _) = try await spectrumTimeline()
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let plan = try await CompositionPlanner.plan(t, media: media, settings: .m1)
        let ledger = Ledger(); hooks(ledger, withhold: [20])
        let reader = try AVAssetReader(asset: plan.composition)
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video),
                                                    videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: SubtitleExporter.pixelFormat])
        o.videoComposition = plan.renderingVideoComposition; o.alwaysCopiesSampleData = false
        reader.add(o); XCTAssertTrue(reader.startReading())
        final class State: @unchecked Sendable { let l = NSLock(); var read = 0; var returnedNil = false; var returnedAt: Date? }
        let st = State(), done = DispatchSemaphore(value: 0)
        DispatchQueue(label: "t258.reader").async {
            while let sb = o.copyNextSampleBuffer() { _ = sb; st.l.lock(); st.read += 1; st.l.unlock() }
            st.l.lock(); st.returnedNil = true; st.returnedAt = Date(); st.l.unlock(); done.signal()
        }
        let blockedWait = done.wait(timeout: .now() + 4)
        st.l.lock(); let readBefore = st.read; st.l.unlock()
        let renderedBefore = ProductFrameCompositor.snapshot().rendered
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let renderedAfter = ProductFrameCompositor.snapshot().rendered
        XCTAssertEqual(blockedWait, .timedOut, "copyNextSampleBuffer stays blocked while frame 20's request is unanswered")
        XCTAssertEqual(readBefore, 20, "frames 0..19 were delivered before the block")
        let cancelAt = Date()
        reader.cancelReading()   // from another thread, as the Task 258 abortReading does
        let released = done.wait(timeout: .now() + 10)
        st.l.lock(); let at = st.returnedAt; st.l.unlock()
        XCTAssertEqual(released, .success, "cancelReading releases the blocked read")
        let (adm, term) = ledger.snapshot
        Self.record("R0.mechanism", ["readBeforeBlock": readBefore, "blockedFor4s": blockedWait == .timedOut,
                                     "renderedDuring1sOfBlock": renderedAfter - renderedBefore, "releaseSeconds": at.map { $0.timeIntervalSince(cancelAt) } ?? -1,
                                     "readerStatus": reader.status.rawValue, "admitted": adm, "terminals": term])
        XCTAssertGreaterThanOrEqual(term["cancelledByCancelAll", default: 0], 1, "the withheld request is retired by cancellation")
    }

    // MARK: R1–R4, R6. Normal, delayed, missing response (frame deadline), reader failure, job deadline

    func testT258R1_FaultMatrix() async throws {
        try skipWithdrawnStallCorrection()
        let (t, assets, m) = try await spectrumTimeline()
        let srcBefore = [m.video.url, m.tone.url].map(Self.sha)
        var rows: [[String: Any]] = []
        let ledger = Ledger()
        // 1 normal
        hooks(ledger)
        let normal = try await export(t, assets, name: "r1-normal", limits: limits(step: 30, job: 300))
        XCTAssertEqual(normal.outcome, .completed(normal.output))
        let nd = try await Fx.decode(normal.output)
        XCTAssertEqual(nd.stats.count, 60, "normal: 60 frames")
        rows.append(["case": "normal", "outcome": "\(normal.outcome)", "seconds": normal.seconds, "frames": nd.stats.count, "audioOnsets": Array(nd.audioOnsets.prefix(3)), "terminals": ledger.snapshot.1])
        // 2 delayed but valid (1.5 s < 5 s step deadline)
        ledger.reset(); hooks(ledger, delay: [20: 1.5])
        let delayed = try await export(t, assets, name: "r1-delayed", limits: limits(step: 5, job: 300))
        XCTAssertEqual(delayed.outcome, .completed(delayed.output), "a slow but progressing reader is not rejected")
        let dd = try await Fx.decode(delayed.output)
        XCTAssertEqual(dd.stats.count, 60); XCTAssertEqual(dd.audioOnsets.prefix(3), nd.audioOnsets.prefix(3), "audio onsets equal the normal run")
        XCTAssertGreaterThanOrEqual(delayed.seconds, 1.5)
        rows.append(["case": "delayed1.5s", "outcome": "\(delayed.outcome)", "seconds": delayed.seconds, "frames": dd.stats.count, "terminals": ledger.snapshot.1])
        // 3 missing response: frame deadline (2 s) while reading; existing destination file is protected
        ledger.reset(); hooks(ledger, withhold: [20])
        let protectedURL = Self.evidence.appendingPathComponent("r/r1-existing-destination.mp4")
        if !FileManager.default.fileExists(atPath: protectedURL.path) { try Data("T258 existing destination".utf8).write(to: protectedURL) }
        let protBefore = Self.sha(protectedURL)
        let missing = try await export(t, assets, name: "r1-missing", limits: limits(step: 2, job: 300), destination: .fromSavePanel(protectedURL))
        XCTAssertTrue(failureText(missing.outcome).contains("deadline exceeded while reading"), "missing response ends at the frame deadline: \(missing.outcome)")
        XCTAssertLessThan(missing.seconds, 20, "bounded terminal response")
        XCTAssertEqual(Self.sha(protectedURL), protBefore, "existing destination unchanged")
        XCTAssertTrue(tempGone(missing), "task-owned temp directory removed")
        rows.append(["case": "missingResponse", "outcome": failureText(missing.outcome), "seconds": missing.seconds, "tempRemoved": tempGone(missing),
                     "destinationUnchanged": Self.sha(protectedURL) == protBefore, "terminals": ledger.snapshot.1])
        // 4 reader failure (render returns an error for frame 20)
        ledger.reset(); hooks(ledger, fail: [20])
        let failed = try await export(t, assets, name: "r1-readerfail", limits: limits(step: 30, job: 300))
        if case .failed = failed.outcome {} else { XCTFail("reader failure must fail the export: \(failed.outcome)") }
        XCTAssertFalse(FileManager.default.fileExists(atPath: failed.output.path), "no output promoted")
        XCTAssertTrue(tempGone(failed)); XCTAssertLessThan(failed.seconds, 30)
        rows.append(["case": "readerFailure", "outcome": failureText(failed.outcome), "seconds": failed.seconds, "tempRemoved": tempGone(failed), "terminals": ledger.snapshot.1])
        // 6b job deadline (3 s) during a blocked read. The limits contract requires job >= step (attempt 1 used step 30 / job 3, rejected
        // before export: HARNESS_FAILURE). With step = job = 3 s the job clock starts at export start, the frame clock only at frame 20's
        // read, so the job deadline is the one that fires.
        ledger.reset(); hooks(ledger, withhold: [20])
        let job = try await export(t, assets, name: "r1-jobdeadline", limits: limits(step: 3, job: 3))
        XCTAssertTrue(failureText(job.outcome).contains("job deadline exceeded"), "job deadline observed while blocked: \(job.outcome)")
        XCTAssertLessThan(job.seconds, 20); XCTAssertTrue(tempGone(job))
        XCTAssertFalse(FileManager.default.fileExists(atPath: job.output.path))
        rows.append(["case": "jobDeadlineWhileBlocked", "outcome": failureText(job.outcome), "seconds": job.seconds, "tempRemoved": tempGone(job), "terminals": ledger.snapshot.1])
        // 9 successful export immediately after recovery
        ledger.reset(); hooks(ledger)
        let after = try await export(t, assets, name: "r1-after", limits: limits(step: 30, job: 300))
        XCTAssertEqual(after.outcome, .completed(after.output))
        let ad = try await Fx.decode(after.output)
        XCTAssertEqual(ad.stats.count, 60); XCTAssertEqual(ad.audioOnsets.prefix(3), nd.audioOnsets.prefix(3), "A/V timing after recovery equals the normal run")
        rows.append(["case": "afterRecovery", "outcome": "\(after.outcome)", "seconds": after.seconds, "frames": ad.stats.count, "audioOnsets": Array(ad.audioOnsets.prefix(3))])
        XCTAssertEqual([m.video.url, m.tone.url].map(Self.sha), srcBefore, "source media unchanged")
        Self.record("R1.faultMatrix", ["rows": rows, "sourcesUnchanged": [m.video.url, m.tone.url].map(Self.sha) == srcBefore])
    }

    // MARK: R5. Cancellation during a blocked read (no deadline would fire: step 30 s)

    func testT258R5_CancellationDuringBlockedRead() async throws {
        try skipWithdrawnStallCorrection()
        let (t, assets, _) = try await spectrumTimeline()
        let ledger = Ledger()
        final class Admit: @unchecked Sendable { let g = Gate() }
        let a = Admit()
        var h = ProductFrameCompositor.TestHooks()
        h.admitted = { r, _ in ledger.admit(Self.frameIndex(r)); if Self.frameIndex(r) == 20 { a.g.l.lock(); a.g.entered = true; a.g.l.unlock() } }
        h.terminal = { _, kind in ledger.term(kind) }
        h.withhold = { Self.frameIndex($0) == 20 }
        ProductFrameCompositor.testHooks = h
        let o = try await export(t, assets, name: "r5-cancel-blocked", limits: limits(step: 30, job: 300), cancelWhen: a.g)
        XCTAssertEqual(o.outcome, .cancelled, "cancellation ends an export blocked in a read")
        XCTAssertLessThan(o.seconds, 25, "bounded (30 s step deadline not needed)")
        XCTAssertTrue(tempGone(o)); XCTAssertFalse(FileManager.default.fileExists(atPath: o.output.path))
        Self.record("R5.cancelBlocked", ["outcome": "\(o.outcome)", "seconds": o.seconds, "tempRemoved": tempGone(o), "terminals": ledger.snapshot.1, "admitted": ledger.snapshot.0])
        // ordinary (non-Spectrum) writer path with subtitles shares SubtitleExporter.encode: cancellation during a blocked read
        let m = try await media()
        let sub = UUID()
        let ts = try Timeline().registering(m.video).inserting(media: m.video.id).addingLane(.subtitle, name: "S", id: sub)
            .addingSubtitle(lane: sub, at: 5, length: 20, text: "T258", style: Fx.subtitleStyle)
        let plan = try await CompositionPlanner.plan(ts, media: [m.video.id: m.video], settings: .m1)
        ledger.reset(); let b = Admit()
        var h2 = ProductFrameCompositor.TestHooks()
        h2.admitted = { r, _ in ledger.admit(Self.frameIndex(r)); if Self.frameIndex(r) == 20 { b.g.l.lock(); b.g.entered = true; b.g.l.unlock() } }
        h2.terminal = { _, kind in ledger.term(kind) }
        h2.withhold = { Self.frameIndex($0) == 20 }
        ProductFrameCompositor.testHooks = h2
        let out = Self.evidence.appendingPathComponent("r/r5-ordinary-subtitle.mp4")
        let temp = SubtitlePumpFixture.TempBox()
        let t0 = Date()
        let task = Task { await ExportService.export(plan, to: .fromSavePanel(out), sources: [m.video], options: .init(onTempDirectory: { temp.set($0) }), progress: { _ in }) }
        while !b.g.wasEntered && Date().timeIntervalSince(t0) < 30 { try await Task.sleep(nanoseconds: 10_000_000) }
        try await Task.sleep(nanoseconds: 300_000_000); task.cancel()
        let oo = await task.value, secs = Date().timeIntervalSince(t0)
        XCTAssertEqual(oo, .cancelled, "ordinary subtitle export: cancellation ends a blocked read")
        XCTAssertLessThan(secs, 25)
        let gone = temp.url.map { !FileManager.default.fileExists(atPath: $0.path) } ?? true
        XCTAssertTrue(gone)
        // and the ordinary path then completes
        ledger.reset(); hooks(ledger)
        let out2 = Self.evidence.appendingPathComponent("r/r5-ordinary-subtitle-after.mp4")
        let oo2 = await ExportService.export(plan, to: .fromSavePanel(out2), sources: [m.video], progress: { _ in })
        XCTAssertEqual(oo2, .completed(out2))
        Self.record("R5.ordinarySubtitle", ["cancelOutcome": "\(oo)", "cancelSeconds": secs, "tempRemoved": gone, "afterOutcome": "\(oo2)"])
    }

    // MARK: R7. Late completion after a terminal failure: a render that is still executing is awaited (framework/ledger limit)

    func testT258R7_LateCompletionAfterTerminalFailure() async throws {
        try skipWithdrawnStallCorrection()
        let (t, assets, _) = try await spectrumTimeline()
        let ledger = Ledger(), gate = Gate()
        hooks(ledger, gate: (20, gate))
        // release the blocked render 6 s after it entered: the 2 s frame deadline has already fired by then
        Task.detached { while !gate.wasEntered { try? await Task.sleep(nanoseconds: 10_000_000) }; try? await Task.sleep(nanoseconds: 6_000_000_000); gate.open() }
        let o = try await export(t, assets, name: "r7-late", limits: limits(step: 2, job: 300))
        XCTAssertTrue(failureText(o.outcome).contains("deadline exceeded"), "terminal failure, not revived by the late render: \(o.outcome)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: o.output.path), "no output promoted")
        XCTAssertTrue(tempGone(o))
        Self.record("R7.lateCompletion", ["outcome": failureText(o.outcome), "seconds": o.seconds, "note": "terminal time >= render release (executing render awaited)",
                                          "terminals": ledger.snapshot.1, "admitted": ledger.snapshot.0])
    }

    // MARK: R8. Repeated cancellation and failure, then success; request accounting

    func testT258R8_RepeatedFaultsThenSuccess() async throws {
        try skipWithdrawnStallCorrection()
        let (t, assets, _) = try await spectrumTimeline()
        let ledger = Ledger()
        var rows: [String] = [], admittedTotal = 0, terminalTotal = 0
        for i in 0..<8 {
            ledger.reset()
            let o: Outcome
            switch i % 4 {
            case 0: hooks(ledger, withhold: [15 + i]); o = try await export(t, assets, name: "r8-\(i)-withhold-deadline", limits: limits(step: 2, job: 300))
            case 1: hooks(ledger, fail: [12 + i]); o = try await export(t, assets, name: "r8-\(i)-fail", limits: limits(step: 30, job: 300))
            case 2: hooks(ledger); o = try await export(t, assets, name: "r8-\(i)-cancel", limits: limits(step: 30, job: 300), cancelAfter: 0.3 * Double(i))
            default:
                let g = Gate(); var h = ProductFrameCompositor.TestHooks()
                h.admitted = { r, _ in ledger.admit(Self.frameIndex(r)); if Self.frameIndex(r) == 25 { g.l.lock(); g.entered = true; g.l.unlock() } }
                h.terminal = { _, kind in ledger.term(kind) }; h.withhold = { Self.frameIndex($0) == 25 }
                ProductFrameCompositor.testHooks = h
                o = try await export(t, assets, name: "r8-\(i)-withhold-cancel", limits: limits(step: 30, job: 300), cancelWhen: g)
            }
            try await Task.sleep(nanoseconds: 300_000_000)   // settle: retirements after the outcome are still counted
            let (adm, term) = ledger.snapshot
            admittedTotal += adm; terminalTotal += term.values.reduce(0, +)
            if case .completed = o.outcome { XCTAssertEqual(i % 4, 2, "only a plain cancellation may finish before it lands") }
            XCTAssertLessThan(o.seconds, 25, "iteration \(i) bounded")
            XCTAssertTrue(tempGone(o), "iteration \(i) temp removed")
            XCTAssertEqual(term.values.reduce(0, +), adm, "iteration \(i): every admitted request reached exactly one terminal (\(term))")
            rows.append("\(i):\(failureText(o.outcome).prefix(60)):\(String(format: "%.2f", o.seconds)):adm\(adm):\(term)")
        }
        ledger.reset(); hooks(ledger)
        let ok = try await export(t, assets, name: "r8-final", limits: limits(step: 30, job: 300))
        XCTAssertEqual(ok.outcome, .completed(ok.output))
        let d = try await Fx.decode(ok.output)
        XCTAssertEqual(d.stats.count, 60)
        Self.record("R8.repeated", ["iterations": rows, "admittedTotal": admittedTotal, "terminalTotal": terminalTotal, "final": "\(ok.outcome)", "finalFrames": d.stats.count])
    }

    // MARK: P. P1 versus Export compositor: full-frame spatial analysis and the edge mechanism

    static let color709Settings: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                  AVVideoColorPropertiesKey: SubtitleExporter.color709]
    /// Visible planes (Y w×h, CbCr interleaved w×h/2) of the requested frames through `vc`
    static func planes(_ comp: AVComposition, _ vc: AVVideoComposition, frames: Set<Int>) async throws -> [Int: [[UInt8]]] {
        let reader = try AVAssetReader(asset: comp)
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await comp.loadTracks(withMediaType: .video), videoSettings: color709Settings)
        o.videoComposition = vc; o.alwaysCopiesSampleData = true; reader.add(o)
        guard reader.startReading() else { throw reader.error ?? Failure("reader") }
        var got: [Int: [[UInt8]]] = [:]
        while let sb = o.copyNextSampleBuffer() {
            let k = Int((CMSampleBufferGetPresentationTimeStamp(sb).seconds * 30).rounded())
            if frames.contains(k), let pb = CMSampleBufferGetImageBuffer(sb) { got[k] = T161Diag.planeBytes(pb) }
        }
        XCTAssertEqual(reader.status, .completed, "\(String(describing: reader.error))")
        return got
    }
    /// Full-frame difference of two 1920×1080 420v plane sets, Y and CbCr separately, against the transformed layer rectangles.
    static func spatial(_ a: [[UInt8]], _ b: [[UInt8]], rects: [CGRect], band: Int = 2) -> [String: Any] {
        func region(_ x: Int, _ y: Int) -> String {
            for r in rects {
                let x0 = Int(r.minX.rounded()), x1 = Int(r.maxX.rounded()), y0 = Int(r.minY.rounded()), y1 = Int(r.maxY.rounded())
                let nearL = abs(x - x0) <= band, nearR = abs(x - (x1 - 1)) <= band, nearT = abs(y - y0) <= band, nearB = abs(y - (y1 - 1)) <= band
                let inX = x >= x0 - band && x <= x1 - 1 + band, inY = y >= y0 - band && y <= y1 - 1 + band
                if inY && nearL { return "left" }; if inY && nearR { return "right" }
                if inX && nearT { return "top" }; if inX && nearB { return "bottom" }
            }
            for r in rects where r.contains(CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5)) { return "interior" }
            return "outside"
        }
        func plane(_ p: [UInt8], _ q: [UInt8], w: Int, h: Int, scale: Int, step: Int) -> [String: Any] {
            guard p.count == q.count, p.count == w * h else { return ["error": "size \(p.count) \(q.count)"] }
            var n = 0, mx = 0, sum = 0, diffs: [Int] = [], regions: [String: Int] = [:]
            var bx0 = Int.max, by0 = Int.max, bx1 = -1, by1 = -1
            for y in 0..<h { for x in 0..<w {
                let i = y * w + x, d = abs(Int(p[i]) - Int(q[i]))
                guard d > 0 else { continue }
                n += 1; sum += d; mx = max(mx, d); diffs.append(d)
                let lx = (x / step) * scale, ly = y * scale
                regions[region(lx, ly), default: 0] += 1
                bx0 = min(bx0, lx); by0 = min(by0, ly); bx1 = max(bx1, lx); by1 = max(by1, ly)
            } }
            diffs.sort()
            func pct(_ f: Double) -> Int { diffs.isEmpty ? 0 : diffs[min(diffs.count - 1, Int(Double(diffs.count) * f))] }
            return ["bytesDiffering": n, "maxAbs": mx, "meanAbsAllBytes": Double(sum) / Double(max(1, p.count)), "meanAbsDiffering": n == 0 ? 0 : Double(sum) / Double(n),
                    "p50": pct(0.5), "p95": pct(0.95), "p99": pct(0.99), "regions": regions,
                    "boundingBoxLumaCoords": n == 0 ? "none" : "x\(bx0)-\(bx1) y\(by0)-\(by1)"]
        }
        return ["Y": plane(a[0], b[0], w: 1920, h: 1080, scale: 1, step: 1), "CbCr": plane(a[1], b[1], w: 1920, h: 540, scale: 2, step: 1)]
    }
    static func counts(_ s: [String: Any]) -> (total: Int, interior: Int, outside: Int) {
        var t = 0, i = 0, o = 0
        for k in ["Y", "CbCr"] { if let p = s[k] as? [String: Any] { t += p["bytesDiffering"] as? Int ?? 0
            let r = p["regions"] as? [String: Int] ?? [:]; i += r["interior", default: 0]; o += r["outside", default: 0] } }
        return (t, i, o)
    }
    func rects(_ plan: PlannedComposition, _ vc: AVVideoComposition, media: [UUID: MediaAsset]) -> [CGRect] {
        guard let ins = vc.instructions.first as? SharedFramePreviewInstruction else { return [] }
        var out: [CGRect] = []
        for l in ins.layers {
            guard let track = plan.composition.track(withTrackID: l.trackID) else { continue }
            out.append(CGRect(origin: .zero, size: track.naturalSize).applying(l.transform))
        }
        return out
    }

    /// Tagged BT.709 H.264 source (w×h, `seconds`), horizontal + vertical gradient so every transformed edge carries detail.
    static func tagged(_ w: Int, _ h: Int, seconds: Int = 1) async throws -> MediaAsset {
        let dir = evidence.appendingPathComponent("sources"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("t258-\(w)x\(h)-\(seconds)s.mp4")
        if !FileManager.default.fileExists(atPath: url.path) {
            let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
                AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]])
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
            writer.add(input)
            guard writer.startWriting() else { throw writer.error ?? Failure("writer") }
            writer.startSession(atSourceTime: .zero)
            var row = [UInt32](repeating: 0, count: 2 * w)
            for x in 0..<(2 * w) { let v = UInt32(40 + (x * 7) % 170); row[x] = v | (UInt32(min(255, v + 25)) << 8) | (UInt32(255 - v) << 16) | 0xFF00_0000 }
            for k in 0..<(seconds * 30) {
                while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
                var made: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) == kCVReturnSuccess, let pb = made else { throw Failure("pb") }
                CVPixelBufferLockBaseAddress(pb, [])
                let base = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self), bpr = CVPixelBufferGetBytesPerRow(pb)
                row.withUnsafeBytes { r in for y in 0..<h { memcpy(base + y * bpr, r.baseAddress! + ((y * 3 + k * 5) % w) * 4, w * 4) } }
                CVPixelBufferUnlockBaseAddress(pb, [])
                guard adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(k), timescale: 30)) else { throw writer.error ?? Failure("append") }
            }
            input.markAsFinished(); await writer.finishWriting()
            guard writer.status == .completed else { throw writer.error ?? Failure("finish") }
        }
        return try await MediaProbe.inspect(url)
    }

    func testT258P1_SD709FullFrameAndEdgeMechanism() async throws {
        guard let p = ProcessInfo.processInfo.environment["OTF_IND_FIXTURES"] else { throw XCTSkip("OTF_IND_FIXTURES not set") }
        let url = URL(fileURLWithPath: p, isDirectory: true).appendingPathComponent("SD709.mp4")
        let a = try await MediaProbe.inspect(url)
        let t = try Timeline().registering(a).inserting(media: a.id)
        let media = [a.id: a]
        let plan = try await CompositionPlanner.plan(t, media: media, settings: .m1)
        guard case .adapted(let p1vc, let summary) = await SharedFramePreview.adapt(plan) else { return XCTFail("SD709 must be P1 eligible") }
        let ks: Set<Int> = [0, 5, 15, 22, 29]
        let prod = try await Self.planes(plan.composition, plan.renderingVideoComposition, frames: ks)
        let p1 = try await Self.planes(plan.composition, p1vc, frames: ks)
        let rs = rects(plan, plan.renderingVideoComposition, media: media)
        XCTAssertEqual(rs.count, 1)
        // mechanism: the same decoded source frames through the normalizer with the default edge (the pre-Task-258 P1) and the product edge rule
        let n = try SourceColorNormalizer()
        let ins = try XCTUnwrap(plan.renderingVideoComposition.instructions.first as? SharedFramePreviewInstruction)
        let layer = try XCTUnwrap(ins.layers.first)
        let srcAsset = AVURLAsset(url: url)
        let srcTracks = try await srcAsset.loadTracks(withMediaType: .video)
        let reader = try AVAssetReader(asset: srcAsset)
        let src = AVAssetReaderTrackOutput(track: try XCTUnwrap(srcTracks.first),
                                           outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        src.alwaysCopiesSampleData = false
        reader.add(src); XCTAssertTrue(reader.startReading())
        var oldEdge: [Int: [[UInt8]]] = [:], newEdge: [Int: [[UInt8]]] = [:]
        while let sb = src.copyNextSampleBuffer() {
            let k = Int((CMSampleBufferGetPresentationTimeStamp(sb).seconds * 30).rounded())
            guard ks.contains(k), let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            oldEdge[k] = T161Diag.planeBytes(try n.render(layers: [NormalizerLayer(pixelBuffer: pb, declaration: layer.declaration, transform: layer.transform, opacity: 1)]).0)
            newEdge[k] = T161Diag.planeBytes(try n.render(layers: [NormalizerLayer(pixelBuffer: pb, declaration: layer.declaration, transform: layer.transform, opacity: 1, fullRectangleEdges: true)]).0)
        }
        var rows: [String: Any] = [:]
        for k in ks.sorted() {
            let pr = try XCTUnwrap(prod[k]), pp = try XCTUnwrap(p1[k]), o = try XCTUnwrap(oldEdge[k]), ne = try XCTUnwrap(newEdge[k])
            let after = Self.spatial(pp, pr, rects: rs), before = Self.spatial(o, pr, rects: rs), control = Self.spatial(ne, pr, rects: rs)
            XCTAssertTrue(pp == pr, "frame \(k): P1 equals the Export compositor byte for byte after the correction")
            XCTAssertTrue(ne == pr, "frame \(k): product-edge direct render equals the Export compositor (control)")
            let c = Self.counts(before)
            XCTAssertGreaterThan(c.total, 0, "frame \(k): the default edge differs (the Task 257 discrepancy is reproduced)")
            XCTAssertEqual(c.interior, 0, "frame \(k): no interior difference (mechanism = edge rule only)")
            XCTAssertEqual(c.outside, 0, "frame \(k): no difference away from the transformed rectangle")
            rows["frame\(k)"] = ["before_defaultEdge_vs_export": before, "after_P1_vs_export": after, "control_productEdgeDirect_vs_export": control]
        }
        Self.record("P1.sd709", ["fixture": url.path, "sha256": Self.sha(url), "summary": "\(summary)", "rect": rs.map { "\($0)" },
                                 "transform": "\(layer.transform)", "historicalT257": "7196 bytes, max 25 per frame (frames 0/15/29)", "frames": rows])
    }

    func testT258P2_EdgeCasesP1VersusExport() async throws {
        let landscape = try await Self.tagged(1920, 1080), sd = try await Self.tagged(640, 480), portrait = try await Self.tagged(1080, 1920)
        struct Case { let name: String; let timeline: Timeline; let media: [UUID: MediaAsset] }
        func single(_ a: MediaAsset, _ x: ClipTransform?) throws -> Timeline {
            let clip = UUID(); var t = try Timeline().registering(a).inserting(media: a.id, clipID: clip)
            if let x { t = try t.settingTransform(clip: clip, x) }
            return t
        }
        func layers3(_ v: MediaAsset) throws -> Timeline {
            let l2 = UUID(), l3 = UUID()
            var t = try Timeline().registering(v).inserting(media: v.id)
            t = try t.addingLane(.video, name: "2", id: l2, outward: true).addingLane(.video, name: "3", id: l3, outward: true)
            t = try t.placing(media: v.id, at: 0, videoLane: l2, audioLane: nil).placing(media: v.id, at: 0, videoLane: l3, audioLane: nil)
            t = try t.settingTransform(clip: t.clips(inLane: l2)[0].id, ClipTransform(scale: 0.5, x: -400, y: 200))
            t = try t.settingTransform(clip: t.clips(inLane: l3)[0].id, ClipTransform(scale: 0.3, x: 600, y: -300))
            return t
        }
        let cases: [Case] = [
            Case(name: "sd640x480-fit", timeline: try single(sd, nil), media: [sd.id: sd]),
            Case(name: "portrait-100", timeline: try single(portrait, nil), media: [portrait.id: portrait]),
            Case(name: "portrait-225", timeline: try single(portrait, ClipTransform(scale: 2.25, x: 0, y: 0)), media: [portrait.id: portrait]),
            Case(name: "portrait-300", timeline: try single(portrait, ClipTransform(scale: 3.0, x: 0, y: 0)), media: [portrait.id: portrait]),
            Case(name: "portrait-600", timeline: try single(portrait, ClipTransform(scale: 6.0, x: 0, y: 0)), media: [portrait.id: portrait]),
            Case(name: "landscape-unscaled", timeline: try single(landscape, nil), media: [landscape.id: landscape]),
            Case(name: "landscape-downscaled-0.5", timeline: try single(landscape, ClipTransform(scale: 0.5, x: 100, y: 50)), media: [landscape.id: landscape]),
            Case(name: "landscape-layers3", timeline: try layers3(landscape), media: [landscape.id: landscape]),
        ]
        var rows: [String: Any] = [:]
        for c in cases {
            let plan = try await CompositionPlanner.plan(c.timeline, media: c.media, settings: .m1)
            guard case .adapted(let p1vc, _) = await SharedFramePreview.adapt(plan) else {
                rows[c.name] = "P1 ineligible (current eligibility rules; not a P1 comparison)"; continue
            }
            let ks: Set<Int> = [0, 15, 29]
            let prod = try await Self.planes(plan.composition, plan.renderingVideoComposition, frames: ks)
            let p1 = try await Self.planes(plan.composition, p1vc, frames: ks)
            let rs = rects(plan, plan.renderingVideoComposition, media: c.media)
            var fr: [String: Any] = [:]
            for k in ks.sorted() {
                guard let a = p1[k], let b = prod[k] else { XCTFail("\(c.name) frame \(k) missing"); continue }
                XCTAssertTrue(a == b, "\(c.name) frame \(k): P1 equals the Export compositor")
                fr["f\(k)"] = Self.spatial(a, b, rects: rs)
            }
            rows[c.name] = ["rects": rs.map { "\($0)" }, "frames": fr]
        }
        Self.record("P2.edgeCases", ["sources": [landscape, sd, portrait].map { "\($0.url.lastPathComponent) \(Self.sha($0.url))" }, "cases": rows])
    }
}

