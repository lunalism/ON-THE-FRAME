import AVFoundation
import CoreImage
import CryptoKit
import Darwin
import Foundation
import os
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 252 (owner approval 2026-12-09): validation of the committed task-251 product compositor and Export integration (C3 source).
/// Test instrumentation only: no production source is changed. Safety facts are asserted (cancellation/failure outcomes, no destination,
/// temporary folder removed, no outstanding compositor request, completed export after repeated cancellation); every measurement without
/// an approved threshold (timings, memory, colour values, attachment identities, repeated-run agreement) is written as RECORD to
/// `$OTF_ENGINE_TEST_ROOT/t252/` (JSONL + raw 4:2:0 planes) for offline analysis against the independent gen251 references.
/// Colour fixtures: `OTF_IND_FIXTURES` (SD601.mp4, SD709.mp4) and `OTF_T252_COLOR` (T251-*.mp4, reference251.json).
final class Task252ValidationTests: XCTestCase {
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var out: URL!
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t252") }

    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        out = Self.evidence.appendingPathComponent("out-\(name.filter { $0.isLetter || $0.isNumber })-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    }
    // Outputs are kept (task-local evidence folder); nothing is deleted.

    // MARK: recording helpers

    static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        try? FileManager.default.createDirectory(at: evidence, withIntermediateDirectories: true)
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T252 \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T252 \(kind) \(String(data: d, encoding: .utf8)!.prefix(1200))")
    }

    static func footprintMiB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return kr == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
    }
    static func cpuSeconds() -> Double {
        var u = rusage(); getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec) + Double(u.ru_utime.tv_usec) / 1e6 + Double(u.ru_stime.tv_sec) + Double(u.ru_stime.tv_usec) / 1e6
    }
    /// Peak physical footprint sampled every 20 ms while running.
    final class PeakSampler: @unchecked Sendable {
        private let lock = NSLock(); private var peak = 0.0; private var timer: DispatchSourceTimer?
        func start() {
            peak = Task252ValidationTests.footprintMiB()
            let t = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
            t.schedule(deadline: .now(), repeating: .milliseconds(20))
            t.setEventHandler { [weak self] in guard let self else { return }; let v = Task252ValidationTests.footprintMiB(); self.lock.lock(); self.peak = max(self.peak, v); self.lock.unlock() }
            t.resume(); timer = t
        }
        func stop() -> Double { timer?.cancel(); timer = nil; lock.lock(); defer { lock.unlock() }; return peak }
    }
    final class TaskHolder: @unchecked Sendable {
        private let lock = NSLock(); private var task: Task<ExportOutcome, Never>?; private var fired = false
        func set(_ t: Task<ExportOutcome, Never>) { lock.lock(); task = t; let f = fired; lock.unlock(); if f { t.cancel() } }
        func cancel() { lock.lock(); fired = true; let t = task; lock.unlock(); t?.cancel() }
    }
    final class URLBox: @unchecked Sendable { private let lock = NSLock(); private var v: URL?
        func set(_ u: URL) { lock.lock(); v = u; lock.unlock() }; var value: URL? { lock.lock(); defer { lock.unlock() }; return v } }

    static func stats(_ xs: [Double]) -> [String: Double] {
        guard !xs.isEmpty else { return [:] }
        let s = xs.sorted(); func q(_ p: Double) -> Double { s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))] }
        return ["n": Double(s.count), "median": q(0.5), "p95": q(0.95), "max": s.last!, "mean": s.reduce(0, +) / Double(s.count)]
    }

    func asset(_ name: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(name)) }
    func colorAsset(_ file: String) async throws -> MediaAsset? {
        let env = ProcessInfo.processInfo.environment
        for dir in [env["OTF_IND_FIXTURES"], env["OTF_T252_COLOR"]].compactMap({ $0 }) {
            let u = URL(fileURLWithPath: dir).appendingPathComponent(file)
            if FileManager.default.fileExists(atPath: u.path) { return try await MediaProbe.inspect(u) }
        }
        return nil
    }
    func single(_ a: MediaAsset) throws -> Timeline { try Timeline().registering(a).inserting(media: a.id) }
    func withSubtitle(_ t: Timeline, at: Int = 5, length: Int = 20, text: String = "T252 자막") throws -> Timeline {
        let s1 = UUID()
        return try t.addingLane(.subtitle, name: "자막", id: s1, outward: true).addingSubtitle(lane: s1, at: at, length: length, text: text)
    }
    /// Same plan without the product rendering composition: the pre-task-251 structural built-in route (native baseline).
    func native(_ p: PlannedComposition) -> PlannedComposition { var q = p; q.renderingComposition = nil; return q }

    // MARK: A. Export cancellation, failure, repeat, temporary output and destination (both Export paths)

    struct Attempt { var outcome: ExportOutcome; var temp: URL?; var seconds: Double; var maxProgress: Double }
    func runExport(_ plan: PlannedComposition, _ dest: URL, sources: [MediaAsset], cancelAt: Double? = nil, cancelImmediately: Bool = false,
                   failAfter: Double? = nil) async -> Attempt {
        let holder = TaskHolder(), temp = URLBox()
        let maxP = OSAllocatedUnfairLock(initialState: 0.0)
        let opts = ExportService.Options(failAfterFraction: failAfter, onTempDirectory: { temp.set($0) })
        let start = Date()
        let task = Task { () -> ExportOutcome in
            await ExportService.export(plan, to: .fromSavePanel(dest), sources: sources, options: opts) { v in
                maxP.withLock { $0 = max($0, v) }
                if let c = cancelAt, v >= c { holder.cancel() }
            }
        }
        holder.set(task)
        if cancelImmediately { task.cancel() }
        let r = await task.value
        return Attempt(outcome: r, temp: temp.value, seconds: Date().timeIntervalSince(start), maxProgress: maxP.withLock { $0 })
    }
    func describe(_ o: ExportOutcome) -> String { switch o { case .completed: return "completed"; case .cancelled: return "cancelled"; case .failed(let f): return "failed(\(f))" } }

    func testT252A_ExportCancellationFailureRepeatAndCleanup() async throws {
        let a = try await asset("otf-TA.mp4")
        let session = try await CompositionPlanner.plan(try single(a), media: [a.id: a])
        let writer = try await CompositionPlanner.plan(try withSubtitle(try single(a)), media: [a.id: a])
        XCTAssertEqual(session.colorRoute, "productNormalizer"); XCTAssertEqual(writer.colorRoute, "productNormalizer")
        XCTAssertTrue(session.subtitles.isEmpty); XCTAssertFalse(writer.subtitles.isEmpty)
        let srcHash = SHA256.hash(data: try Data(contentsOf: a.url)).map { String(format: "%02x", $0) }.joined()
        let fm = FileManager.default
        var baseline: [String: [String]] = [:]
        for (path, plan) in [("session", session), ("writer", writer)] {
            let dest = out.appendingPathComponent("\(path)-baseline.mp4")
            let r = await runExport(plan, dest, sources: [a])
            XCTAssertEqual(r.outcome, .completed(dest), path)
            baseline[path] = try await Self.decodedHashes(dest)
            Self.record("A.baseline", ["path": path, "outcome": describe(r.outcome), "seconds": r.seconds, "frames": baseline[path]!.count,
                                       "tempRemoved": r.temp.map { !fm.fileExists(atPath: $0.path) } ?? false])
        }
        let counters0 = ProductFrameCompositor.snapshot()
        var footprints: [Double] = [Self.footprintMiB()]
        for round in 0..<3 {
            for (path, plan) in [("session", session), ("writer", writer)] {
                let scenarios: [(String, Double?, Bool, Double?)] = [("cancelBeforeStart", nil, true, nil), ("cancelDuringEncode", 0.3, false, nil), ("injectedFailure", nil, false, 0.5)]
                for (scenario, cancelAt, immediate, fail) in scenarios {
                    let dest = out.appendingPathComponent("\(path)-\(scenario)-\(round).mp4")
                    let r = await runExport(plan, dest, sources: [a], cancelAt: cancelAt, cancelImmediately: immediate, failAfter: fail)
                    let expected: ExportOutcome = fail != nil ? .failed(.injected) : .cancelled
                    XCTAssertEqual(r.outcome, expected, "\(path) \(scenario) round \(round)")
                    XCTAssertFalse(fm.fileExists(atPath: dest.path), "\(path) \(scenario): destination must not exist")
                    let tempGone = r.temp.map { !fm.fileExists(atPath: $0.path) }
                    if let t = tempGone { XCTAssertTrue(t, "\(path) \(scenario): temporary folder left behind") }
                    Self.record("A.interrupt", ["path": path, "scenario": scenario, "round": round, "outcome": describe(r.outcome),
                                                "expected": describe(expected), "seconds": r.seconds, "maxProgress": r.maxProgress,
                                                "tempCreated": r.temp != nil, "tempRemoved": tempGone.map { $0 as Any } ?? NSNull(), "destinationExists": fm.fileExists(atPath: dest.path)])
                }
            }
            footprints.append(Self.footprintMiB())
        }
        // After repeated interruption: a normal export of each path completes and decodes to the baseline frames.
        for (path, plan) in [("session", session), ("writer", writer)] {
            let dest = out.appendingPathComponent("\(path)-after.mp4")
            let r = await runExport(plan, dest, sources: [a])
            XCTAssertEqual(r.outcome, .completed(dest), "\(path) export after repeated interruption")
            let h = try await Self.decodedHashes(dest)
            XCTAssertEqual(h.count, baseline[path]!.count)
            Self.record("A.after", ["path": path, "outcome": describe(r.outcome), "framesEqualBaseline": h == baseline[path]!,
                                    "differingFrames": zip(h, baseline[path]!).filter { $0 != $1 }.count, "seconds": r.seconds])
        }
        // Existing-destination protection with a synthetic task-local file (never a user file).
        let existing = out.appendingPathComponent("existing.mp4")
        let marker = Data("T252 existing destination marker".utf8)
        XCTAssertTrue(fm.createFile(atPath: existing.path, contents: marker))
        let unconfirmed = ExportDestination(url: existing, confirmedReplace: false, identityAtConfirmation: nil)
        let u = await ExportService.export(session, to: unconfirmed, sources: [a]) { _ in }
        XCTAssertEqual(u, .failed(.destinationExistsUnconfirmed))
        XCTAssertEqual(try Data(contentsOf: existing), marker, "unconfirmed existing destination must be untouched")
        let asSource = await ExportService.export(session, to: .fromSavePanel(a.url), sources: [a]) { _ in }
        XCTAssertEqual(asSource, .failed(.destinationIsSource))
        let srcHashAfter = SHA256.hash(data: try Data(contentsOf: a.url)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(srcHash, srcHashAfter, "source media must be unchanged")
        let counters1 = ProductFrameCompositor.snapshot()
        footprints.append(Self.footprintMiB())
        Self.record("A.summary", ["unconfirmed": describe(u), "destinationIsSource": describe(asSource), "sourceUnchanged": srcHash == srcHashAfter,
                                  "compositorRenderedDelta": counters1.rendered - counters0.rendered, "compositorFailedDelta": counters1.failed - counters0.failed,
                                  "compositorFirstFailure": counters1.firstFailure.map { $0 as Any } ?? NSNull(), "footprintMiB": footprints])
    }

    static func decodedHashes(_ url: URL) async throws -> [String] {
        let asset = AVURLAsset(url: url)
        let vtracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(vtracks.first)
        let r = try AVAssetReader(asset: asset)
        // E3 defect: outputSettings nil returned compressed samples (no image buffer), so every comparison was over 0 frames.
        let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        r.add(o); XCTAssertTrue(r.startReading())
        var outv: [String] = []
        while let sb = o.copyNextSampleBuffer() { if let pb = CMSampleBufferGetImageBuffer(sb) { outv.append(planeHash(pb)) } }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        XCTAssertGreaterThan(outv.count, 0, "decoded no frames from \(url.lastPathComponent)")
        return outv
    }
    static func planeHash(_ pb: CVPixelBuffer) -> String {
        var h = SHA256()
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        for p in 0..<max(1, CVPixelBufferGetPlaneCount(pb)) {
            let planar = CVPixelBufferIsPlanar(pb)
            let base = planar ? CVPixelBufferGetBaseAddressOfPlane(pb, p) : CVPixelBufferGetBaseAddress(pb)
            let rows = planar ? CVPixelBufferGetHeightOfPlane(pb, p) : CVPixelBufferGetHeight(pb)
            let bpr = planar ? CVPixelBufferGetBytesPerRowOfPlane(pb, p) : CVPixelBufferGetBytesPerRow(pb)
            let width = planar ? CVPixelBufferGetWidthOfPlane(pb, p) * (p == 0 ? 1 : 2) : CVPixelBufferGetWidth(pb) * 4
            guard let b = base?.assumingMemoryBound(to: UInt8.self) else { continue }
            for y in 0..<rows { h.update(bufferPointer: UnsafeRawBufferPointer(start: b + y * bpr, count: width)) }
        }
        return h.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: B. Compositor request ledger, teardown and release (reader and player routes, forced seek cancellation)

    static func child(_ o: Any, _ label: String) -> Any? { Mirror(reflecting: o).children.first { $0.label == label }?.value }
    static func ledgerOutstanding(_ c: ProductFrameCompositor) -> Int? {
        (child(c, "ledger") as? SharedFrameRequestLedger<AVAsynchronousVideoCompositionRequest>)?.outstandingCount
    }
    static func waitOutstandingZero(_ c: ProductFrameCompositor, seconds: Double = 3) async -> Int? {
        let end = Date().addingTimeInterval(seconds)
        var n = ledgerOutstanding(c)
        while let k = n, k > 0, Date() < end { try? await Task.sleep(nanoseconds: 20_000_000); n = ledgerOutstanding(c) }
        return n
    }
    static func waitNil(_ probe: @escaping () -> AnyObject?, seconds: Double = 3) async -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while probe() != nil, Date() < end { try? await Task.sleep(nanoseconds: 50_000_000) }
        return probe() == nil
    }

    func testT252B_CompositorLedgerTeardownAndRelease() async throws {
        let a = try await asset("otf-TA.mp4")
        let plan = try await CompositionPlanner.plan(try single(a), media: [a.id: a])
        XCTAssertEqual(plan.colorRoute, "productNormalizer")
        var footprints: [Double] = [Self.footprintMiB()]
        // Reader route: read some frames, cancel reading mid-stream, then release.
        for cycle in 0..<3 {
            weak var wc: ProductFrameCompositor?
            weak var wn: AnyObject?
            weak var wx: CIContext?
            var outstanding: Int?
            var read = 0
            do {
                let r = try AVAssetReader(asset: plan.composition)
                let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video),
                                                            videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                                            AVVideoColorPropertiesKey: SubtitleExporter.color709])
                o.videoComposition = plan.renderingVideoComposition; o.alwaysCopiesSampleData = false
                r.add(o); XCTAssertTrue(r.startReading())
                while read < 10 + cycle * 20, o.copyNextSampleBuffer() != nil { read += 1 }
                let c = try XCTUnwrap(o.customVideoCompositor as? ProductFrameCompositor, "reader custom compositor")
                wc = c
                if let norm = Self.child(c, "normalizer") as? SourceColorNormalizer {
                    wn = norm; if let ctx = Self.child(norm, "context") as? CIContext { wx = ctx }
                }
                r.cancelReading()
                outstanding = await Self.waitOutstandingZero(c)
            }
            let compositorReleased = await Self.waitNil { wc }
            let normalizerReleased = await Self.waitNil { wn }
            let contextReleased = await Self.waitNil { wx }
            XCTAssertEqual(outstanding, 0, "reader cycle \(cycle): outstanding compositor requests after cancelReading")
            footprints.append(Self.footprintMiB())
            Self.record("B.reader", ["cycle": cycle, "framesRead": read, "outstandingAfterCancel": outstanding ?? -1,
                                     "compositorReleased": compositorReleased, "normalizerReleased": normalizerReleased, "ciContextReleased": contextReleased,
                                     "footprintMiB": footprints.last!])
        }
        // Player route: bursts of overlapping seeks (each new seek cancels pending requests: AVFoundation calls cancelAll while renders
        // are in flight — the forced form of the rare-cancellation obligation A7), then item detach and release.
        for cycle in 0..<3 {
            weak var wc: ProductFrameCompositor?
            weak var wi: AVPlayerItem?
            var outstandingAfterBurst: Int?, outstandingAfterDetach: Int?
            let r0 = ProductFrameCompositor.snapshot()
            var completedSeeks = 0, interruptedSeeks = 0
            do {
                let item = AVPlayerItem(asset: plan.composition)
                item.videoComposition = plan.renderingVideoComposition
                let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
                item.add(output)
                let player = AVPlayer(playerItem: item)
                player.automaticallyWaitsToMinimizeStalling = false
                wi = item
                let deadline = Date().addingTimeInterval(10)
                while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
                XCTAssertEqual(item.status, .readyToPlay)
                let results = OSAllocatedUnfairLock(initialState: (0, 0))
                for k in 0..<40 {
                    player.seek(to: plan.settings.time((k * 37 + cycle * 11) % plan.durationFrames), toleranceBefore: .zero, toleranceAfter: .zero) { fin in
                        results.withLock { if fin { $0.0 += 1 } else { $0.1 += 1 } }
                    }
                    if k % 8 == 7 { try await Task.sleep(nanoseconds: 15_000_000) }
                }
                player.rate = 1; try await Task.sleep(nanoseconds: 300_000_000); player.rate = 0
                _ = await player.seek(to: plan.settings.time(15), toleranceBefore: .zero, toleranceAfter: .zero)
                try await Task.sleep(nanoseconds: 200_000_000)
                (completedSeeks, interruptedSeeks) = results.withLock { $0 }
                let c = try XCTUnwrap(item.customVideoCompositor as? ProductFrameCompositor, "player item custom compositor")
                wc = c
                outstandingAfterBurst = await Self.waitOutstandingZero(c)
                player.replaceCurrentItem(with: nil)
                outstandingAfterDetach = await Self.waitOutstandingZero(c)
            }
            let compositorReleased = await Self.waitNil { wc }
            let itemReleased = await Self.waitNil { wi }
            let r1 = ProductFrameCompositor.snapshot()
            XCTAssertEqual(outstandingAfterBurst, 0, "player cycle \(cycle): outstanding requests after seek burst")
            XCTAssertEqual(outstandingAfterDetach, 0, "player cycle \(cycle): outstanding requests after detach")
            XCTAssertEqual(r1.failed - r0.failed, 0, "player cycle \(cycle): compositor failures \(r1.firstFailure ?? "-")")
            footprints.append(Self.footprintMiB())
            Self.record("B.player", ["cycle": cycle, "seeksFinished": completedSeeks, "seeksInterrupted": interruptedSeeks,
                                     "rendered": r1.rendered - r0.rendered, "failed": r1.failed - r0.failed,
                                     "outstandingAfterBurst": outstandingAfterBurst ?? -1, "outstandingAfterDetach": outstandingAfterDetach ?? -1,
                                     "compositorReleased": compositorReleased, "itemReleased": itemReleased, "footprintMiB": footprints.last!])
        }
        Self.record("B.summary", ["footprintMiB": footprints])
    }

    // MARK: C. E2 intermittent failures: bounded repeats of the two historical cases

    func testT252C_E2BoundedRepeats() async throws {
        // C1 — split control (RenderEquivalenceTests.testExportIsIdenticalForSplit): the same unsplit plan exported 6 times + split twice.
        let ta = try await asset("otf-TA.mp4")
        var t = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: ta.hasAudio ? Lane.audioID : nil)
        t = try t.settingTransform(clip: t.clips[0].id, ClipTransform(scale: 0.8, x: 40, y: -20))
        if let ac = t.audioClips.first { t = try t.unlinking(clip: ac.id).lifting(clip: ac.id) }
        var s = try t.splitting(clip: t.clips[0].id, atFrame: 40)
        s = try s.splitting(clip: s.clips[1].id, atFrame: 80)
        let pu = try await CompositionPlanner.plan(t, media: [ta.id: ta]), ps = try await CompositionPlanner.plan(s, media: [ta.id: ta])
        var runs: [(String, [String])] = []
        for k in 0..<6 {
            let d = out.appendingPathComponent("split-unsplit-\(k).mp4")
            let r = await ExportService.export(pu, to: .fromSavePanel(d), sources: [ta]) { _ in }
            XCTAssertEqual(r, .completed(d)); runs.append(("unsplit-\(k)", try await Self.decodedHashes(d)))
        }
        for k in 0..<2 {
            let d = out.appendingPathComponent("split-split-\(k).mp4")
            let r = await ExportService.export(ps, to: .fromSavePanel(d), sources: [ta]) { _ in }
            XCTAssertEqual(r, .completed(d)); runs.append(("split-\(k)", try await Self.decodedHashes(d)))
        }
        let ref = runs[0].1
        var rows: [[String: Any]] = []
        for (n, h) in runs { let diff = zip(h, ref).enumerated().filter { $0.1.0 != $0.1.1 }.map(\.offset)
            rows.append(["run": n, "frames": h.count, "differingFromUnsplit0": diff.count, "first": Array(diff.prefix(8))]) }
        Self.record("C.split", ["route": pu.colorRoute, "runs": rows])
        // C2 — structural composition frame 0 (ExportEndToEndTests.testEditedExportMatchesTimelineAtCuts, A-010): one export, five Preview probes.
        let a = try await asset("otf-A.mp4"), b = try await asset("otf-B.mp4")
        var c = Timeline().registering(a).registering(b)
        c = try c.inserting(media: a.id).inserting(media: b.id)
        c = try c.splitting(clip: c.clips[0].id, atFrame: 50)
        c = try c.trimmingEnd(clip: c.clips[0].id, by: -12)
        c = try c.trimmingStart(clip: c.clips[2].id, by: 15)
        c = try c.moving(clip: c.clips[2].id, toIndex: 0)
        c = try c.trimmingEnd(clip: c.clips[2].id, by: -21)
        let plan = try await CompositionPlanner.plan(c, media: [a.id: a, b.id: b])
        let dest = out.appendingPathComponent("cuts.mp4")
        let outcome = await ExportService.export(plan, to: .fromSavePanel(dest), sources: [a, b]) { _ in }
        XCTAssertEqual(outcome, .completed(dest))
        let names = [a.id: "otf-A.mp4", b.id: "otf-B.mp4"]
        let refs = c.clips.map { ExportJudge.ClipRef(file: names[$0.mediaID]!, start: $0.start, sourceIn: $0.sourceIn, length: $0.length) }
        let (expected, _) = try ExportJudge.expectations(refs, durationFrames: c.durationFrames)
        let probe = [0, 40, 74, 75, 76, 112, 113, 140, 161]
        let exportPixels = try await FrameCompare.decode(dest, frames: Set(probe))
        var probes: [[String: Any]] = []
        for k in 0..<5 {
            let preview = try await PreviewProbe.frames(plan, at: probe)
            let cmp = PreviewExportCompare.check(preview: preview, export: exportPixels, expected: expected, probes: probe)
            let f0 = preview[0]?.record
            probes.append(["repeat": k, "failures": cmp.failures, "summary": cmp.summary, "frame0Label": f0?.labelAtAcquire ?? "-",
                           "frame0Display": f0?.displayTime ?? "-", "frame0Polls": f0?.polls ?? -1, "frame0NewBufferBeforeSeek": f0?.newBufferBeforeSeek.map { $0 as Any } ?? NSNull()])
        }
        Self.record("C.cuts", ["route": plan.colorRoute, "probes": probes])
    }

    // MARK: D/F. ColorPrimaries#2 tap investigation and stage dumps for the independent colour analysis

    static func attachmentRecord(_ pb: CVPixelBuffer) -> [String: Any] {
        var outv: [String: Any] = ["format": fourCC(CVPixelBufferGetPixelFormatType(pb)), "width": CVPixelBufferGetWidth(pb), "height": CVPixelBufferGetHeight(pb)]
        if let s = CVPixelBufferGetIOSurface(pb)?.takeUnretainedValue() { outv["ioSurfaceID"] = IOSurfaceGetID(s) }
        for (modeName, mode) in [("propagate", CVAttachmentMode.shouldPropagate), ("notPropagate", CVAttachmentMode.shouldNotPropagate)] {
            var m: [String: Any] = [:]
            for (k, v) in (CVBufferCopyAttachments(pb, mode) as? [String: Any]) ?? [:] {
                let cf = v as AnyObject
                var e: [String: Any] = ["cfType": CFCopyTypeIDDescription(CFGetTypeID(cf)) as String, "description": "\(v)".prefix(300).description]
                if CFGetTypeID(cf) == CFStringGetTypeID(), let str = v as? String {
                    e["string"] = str
                    e["isPrimariesConstant"] = [kCVImageBufferColorPrimaries_ITU_R_709_2, kCVImageBufferColorPrimaries_SMPTE_C, kCVImageBufferColorPrimaries_EBU_3213,
                                                kCVImageBufferColorPrimaries_P3_D65, kCVImageBufferColorPrimaries_ITU_R_2020].contains { ($0 as String) == str }
                    e["primariesCodePoint"] = Int(CVColorPrimariesGetIntegerCodePointForString(str as CFString))
                    e["transferCodePoint"] = Int(CVTransferFunctionGetIntegerCodePointForString(str as CFString))
                    e["matrixCodePoint"] = Int(CVYCbCrMatrixGetIntegerCodePointForString(str as CFString))
                    e["utf8Bytes"] = Array(str.utf8).map { Int($0) }
                }
                if CFGetTypeID(cf) == CGColorSpace.typeID {
                    let cs = v as! CGColorSpace
                    e["colorSpaceName"] = (cs.name as String?).map { $0 as Any } ?? NSNull()
                    if let icc = cs.copyICCData() as Data? { e["iccBytes"] = icc.count; e["iccSHA256"] = SHA256.hash(data: icc).map { String(format: "%02x", $0) }.joined() }
                }
                m[k] = e
            }
            outv[modeName] = m
        }
        return outv
    }
    static func fourCC(_ v: OSType) -> String { String((0..<4).map { Character(UnicodeScalar(UInt8((v >> (24 - $0 * 8)) & 0xff))) }) }

    /// Writes the Y plane then the interleaved CbCr plane (4:2:0 bi-planar) without row padding.
    static func dumpPlanes(_ pb: CVPixelBuffer, to url: URL) -> [String: Any] {
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard CVPixelBufferIsPlanar(pb), CVPixelBufferGetPlaneCount(pb) == 2 else { return ["dumped": false, "reason": "not bi-planar \(fourCC(CVPixelBufferGetPixelFormatType(pb)))"] }
        var d = Data()
        for p in 0..<2 {
            let base = CVPixelBufferGetBaseAddressOfPlane(pb, p)!.assumingMemoryBound(to: UInt8.self)
            let rows = CVPixelBufferGetHeightOfPlane(pb, p), bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, p)
            let width = CVPixelBufferGetWidthOfPlane(pb, p) * (p == 0 ? 1 : 2)
            for y in 0..<rows { d.append(base + y * bpr, count: width) }
        }
        do { try d.write(to: url) } catch { return ["dumped": false, "reason": "\(error)"] }
        return ["dumped": true, "file": url.lastPathComponent, "bytes": d.count, "sha256": SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()]
    }

    static func readerFrame(_ asset: AVAsset, composition vc: AVVideoComposition?, track: AVAssetTrack? = nil, frame: Int, settings: RenderSettings,
                            decodeFormat: OSType = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) async throws -> CVPixelBuffer? {
        let r = try AVAssetReader(asset: asset)
        let t = settings.time(frame)
        r.timeRange = CMTimeRange(start: t, duration: settings.time(1))
        let output: AVAssetReaderOutput
        if let vc {
            let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await asset.loadTracks(withMediaType: .video),
                                                        videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                                        AVVideoColorPropertiesKey: SubtitleExporter.color709])
            o.videoComposition = vc; output = o
        } else {
            let tr: AVAssetTrack
            if let track { tr = track } else { let vt = try await asset.loadTracks(withMediaType: .video); tr = try XCTUnwrap(vt.first) }
            output = AVAssetReaderTrackOutput(track: tr, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: decodeFormat])   // E3: nil gave compressed samples
        }
        output.alwaysCopiesSampleData = true
        r.add(output); guard r.startReading() else { throw r.error ?? NSError(domain: "T252", code: 1) }
        var last: CVPixelBuffer?
        while let sb = output.copyNextSampleBuffer() { if let pb = CMSampleBufferGetImageBuffer(sb) { last = pb; break } }
        r.cancelReading()
        return last
    }

    static func tapFrame(_ plan: PlannedComposition, frame: Int, attributes: [String: Any]?) async throws -> CVPixelBuffer? {
        let item = AVPlayerItem(asset: plan.composition)
        item.videoComposition = plan.renderingVideoComposition
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: attributes)
        item.add(output)
        let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
        defer { player.replaceCurrentItem(with: nil) }
        let deadline = Date().addingTimeInterval(10)
        while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
        guard item.status == .readyToPlay else { return nil }
        let t = plan.settings.time(frame)
        _ = await player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
        let end = Date().addingTimeInterval(3)
        while Date() < end {
            if output.hasNewPixelBuffer(forItemTime: t) {
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &shown) { return pb }
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        return nil
    }

    func testT252D_ColorPrimariesTapAndStageDumps() async throws {
        let files = ["SD601.mp4", "SD709.mp4", "T251-HD709.mp4", "T251-SD601m.mp4", "T251-SD709F.mp4", "T251-UHD.mp4", "T251-USD.mp4", "T251-USD576.mp4"]
        let dumps = Self.evidence.appendingPathComponent("planes")
        try FileManager.default.createDirectory(at: dumps, withIntermediateDirectories: true)
        let frame = 15
        var loaded: [String: MediaAsset] = [:]
        for f in files {
            guard let a = try await colorAsset(f) else { Self.record("D.missing", ["file": f]); continue }
            loaded[f] = a
            let name = (f as NSString).deletingPathExtension
            let srcHash = SHA256.hash(data: try Data(contentsOf: a.url)).map { String(format: "%02x", $0) }.joined()
            let plan = try await CompositionPlanner.plan(try single(a), media: [a.id: a])
            let wplan = try await CompositionPlanner.plan(try withSubtitle(try single(a), at: 0, length: 30, text: "T252 자막 영역"), media: [a.id: a])
            let fmt = try await AVURLAsset(url: a.url).loadTracks(withMediaType: .video).first?.load(.formatDescriptions).first
            let ext = fmt.flatMap { CMFormatDescriptionGetExtensions($0) as? [String: Any] } ?? [:]
            var row: [String: Any] = ["fixture": name, "sourceSHA256": srcHash, "route": plan.colorRoute, "writerRoute": wplan.colorRoute,
                                      "sourceExtensions": ext.filter { $0.key.contains("Color") || $0.key.contains("YCbCr") || $0.key.contains("FullRange") || $0.key.contains("Transfer") }.mapValues { "\($0)" },
                                      "compositionColor": ["primaries": plan.renderingVideoComposition.colorPrimaries ?? "-", "transfer": plan.renderingVideoComposition.colorTransferFunction ?? "-",
                                                           "matrix": plan.renderingVideoComposition.colorYCbCrMatrix ?? "-"],
                                      "customCompositor": plan.renderingVideoComposition.customVideoCompositorClass.map { "\($0)" } ?? "-"]
            // S0 source decode, S1 product compositor (pre-encode reader), S1n native built-in, S2 Preview taps
            let srcAsset = AVURLAsset(url: a.url)
            let srcFull = (ext[kCMFormatDescriptionExtension_FullRangeVideo as String] as? Bool) ?? false
            row["S0decodeFormat"] = srcFull ? "420f" : "420v"
            if let pb = try await Self.readerFrame(srcAsset, composition: nil, frame: frame, settings: plan.settings,
                                                   decodeFormat: srcFull ? kCVPixelFormatType_420YpCbCr8BiPlanarFullRange : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) {
                row["S0"] = ["att": Self.attachmentRecord(pb), "dump": Self.dumpPlanes(pb, to: dumps.appendingPathComponent("\(name)-S0.yuv"))] as [String: Any] }
            if let pb = try await Self.readerFrame(plan.composition, composition: plan.renderingVideoComposition, frame: frame, settings: plan.settings) {
                row["S1"] = ["att": Self.attachmentRecord(pb), "dump": Self.dumpPlanes(pb, to: dumps.appendingPathComponent("\(name)-S1.yuv"))] as [String: Any] }
            if let pb = try await Self.readerFrame(plan.composition, composition: plan.videoComposition, frame: frame, settings: plan.settings) {
                row["S1n"] = ["att": Self.attachmentRecord(pb), "dump": Self.dumpPlanes(pb, to: dumps.appendingPathComponent("\(name)-S1n.yuv"))] as [String: Any] }
            var taps: [[String: Any]] = []
            for k in 0..<3 {
                if let pb = try await Self.tapFrame(plan, frame: frame, attributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]) {
                    var e: [String: Any] = ["variant": "420v", "repeat": k, "att": Self.attachmentRecord(pb)]
                    if k == 0 { e["dump"] = Self.dumpPlanes(pb, to: dumps.appendingPathComponent("\(name)-S2.yuv")) } else { e["planeHash"] = Self.planeHash(pb) }
                    taps.append(e)
                } else { taps.append(["variant": "420v", "repeat": k, "missing": true]) }
            }
            if let pb = try await Self.tapFrame(plan, frame: frame, attributes: nil) { taps.append(["variant": "nil-attributes", "att": Self.attachmentRecord(pb), "planeHash": Self.planeHash(pb)]) }
            if let pb = try await Self.tapFrame(plan, frame: frame, attributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]) {
                taps.append(["variant": "BGRA", "att": Self.attachmentRecord(pb)]) }
            row["S2taps"] = taps
            // S3 session export and S4 writer export (subtitle over the top band) decoded
            for (stage, p) in [("S3", plan), ("S4", wplan)] {
                let d = out.appendingPathComponent("\(name)-\(stage).mp4")
                let r = await ExportService.export(p, to: .fromSavePanel(d), sources: [a]) { _ in }
                XCTAssertEqual(r, .completed(d), "\(name) \(stage)")
                let ea = AVURLAsset(url: d)
                let efmt = try await ea.loadTracks(withMediaType: .video).first?.load(.formatDescriptions).first
                let eext = efmt.flatMap { CMFormatDescriptionGetExtensions($0) as? [String: Any] } ?? [:]
                var e: [String: Any] = ["file": d.lastPathComponent, "extensions": eext.filter { $0.key.contains("Color") || $0.key.contains("YCbCr") || $0.key.contains("FullRange") || $0.key.contains("Transfer") }.mapValues { "\($0)" }]
                if let pb = try await Self.readerFrame(ea, composition: nil, frame: frame, settings: p.settings) {
                    e["att"] = Self.attachmentRecord(pb); e["dump"] = Self.dumpPlanes(pb, to: dumps.appendingPathComponent("\(name)-\(stage).yuv")) }
                if stage == "S4", let sub = p.subtitles.first { e["subtitle"] = ["start": sub.start, "length": sub.length, "text": sub.text] as [String: Any] }
                row[stage] = e
            }
            Self.record("D.fixture", row)
        }
        // Tap order dependence: the same fixtures in the reverse order, 420v tap attachments only.
        var reverse: [[String: Any]] = []
        for f in files.reversed() {
            guard let a = loaded[f] else { continue }
            let plan = try await CompositionPlanner.plan(try single(a), media: [a.id: a])
            if let pb = try await Self.tapFrame(plan, frame: frame, attributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]) {
                let att = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
                reverse.append(["fixture": f, "primaries": att[kCVImageBufferColorPrimariesKey as String].map { "\($0)" } ?? "-",
                                "transfer": att[kCVImageBufferTransferFunctionKey as String].map { "\($0)" } ?? "-",
                                "matrix": att[kCVImageBufferYCbCrMatrixKey as String].map { "\($0)" } ?? "-", "planeHash": Self.planeHash(pb)])
            }
        }
        Self.record("D.reverseOrderTaps", ["taps": reverse])
        // Mixed-source composition: SD601 full frame below, HD709 at 40% above (both export paths), frame 15.
        if let sd = loaded["SD601.mp4"], let hd = loaded["T251-HD709.mp4"] {
            let top = UUID()
            var mt = try Timeline().registering(sd).registering(hd).inserting(media: sd.id).addingLane(.video, name: "위", id: top, outward: true)
            mt = try mt.placing(media: hd.id, at: 0, videoLane: top, audioLane: nil)
            mt = try mt.settingTransform(clip: mt.clips(inLane: top)[0].id, ClipTransform(scale: 0.4, x: 480, y: -200))
            let mplan = try await CompositionPlanner.plan(mt, media: [sd.id: sd, hd.id: hd])
            let mw = try await CompositionPlanner.plan(try withSubtitle(mt, at: 0, length: 30, text: "T252 혼합"), media: [sd.id: sd, hd.id: hd])
            var row: [String: Any] = ["route": mplan.colorRoute, "topTransform": "scale 0.4 x 480 y -200"]
            if let pb = try await Self.readerFrame(mplan.composition, composition: mplan.renderingVideoComposition, frame: frame, settings: mplan.settings) {
                row["S1"] = Self.dumpPlanes(pb, to: dumps.appendingPathComponent("MIX-S1.yuv")) }
            if let pb = try await Self.tapFrame(mplan, frame: frame, attributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]) {
                row["S2"] = ["att": Self.attachmentRecord(pb), "dump": Self.dumpPlanes(pb, to: dumps.appendingPathComponent("MIX-S2.yuv"))] as [String: Any] }
            for (stage, p) in [("S3", mplan), ("S4", mw)] {
                let d = out.appendingPathComponent("MIX-\(stage).mp4")
                let r = await ExportService.export(p, to: .fromSavePanel(d), sources: [sd, hd]) { _ in }
                XCTAssertEqual(r, .completed(d), "mixed \(stage)")
                if let pb = try await Self.readerFrame(AVURLAsset(url: d), composition: nil, frame: frame, settings: p.settings) {
                    row[stage] = Self.dumpPlanes(pb, to: dumps.appendingPathComponent("MIX-\(stage).yuv")) }
            }
            Self.record("D.mixed", row)
        }
    }

    // MARK: G. Product compositor vs native built-in: timing, memory, seek (identical harness, only the rendering composition differs)

    func readTiming(_ p: PlannedComposition) async throws -> (wall: Double, perFrameMs: [Double], frames: Int) {
        let r = try AVAssetReader(asset: p.composition)
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video),
                                                    videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                                    AVVideoColorPropertiesKey: SubtitleExporter.color709])
        o.videoComposition = p.renderingVideoComposition; o.alwaysCopiesSampleData = false
        r.add(o); XCTAssertTrue(r.startReading())
        var per: [Double] = [], last = DispatchTime.now().uptimeNanoseconds, n = 0
        let start = last
        while o.copyNextSampleBuffer() != nil { let now = DispatchTime.now().uptimeNanoseconds; per.append(Double(now - last) / 1e6); last = now; n += 1 }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        return (Double(last - start) / 1e9, per, n)
    }
    func seekLatencies(_ p: PlannedComposition, frames: [Int]) async throws -> [Double] {
        let item = AVPlayerItem(asset: p.composition)
        item.videoComposition = p.renderingVideoComposition
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        item.add(output)
        let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
        defer { player.replaceCurrentItem(with: nil) }
        let deadline = Date().addingTimeInterval(10)
        while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
        var lat: [Double] = []
        for n in frames {
            let t = p.settings.time(n), start = DispatchTime.now().uptimeNanoseconds
            _ = await player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
            let end = Date().addingTimeInterval(3)
            var got = false
            while Date() < end { if output.hasNewPixelBuffer(forItemTime: t), output.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: nil) != nil { got = true; break }
                try await Task.sleep(nanoseconds: 2_000_000) }
            lat.append(got ? Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6 : -1)
        }
        return lat
    }

    func testT252G_PerformanceProductVersusNative() async throws {
        let a = try await asset("otf-A.mp4"), b = try await asset("otf-B.mp4"), tb = try await asset("otf-TB.mp4"), ta = try await asset("otf-TA.mp4")
        var cases: [(String, Timeline, [MediaAsset])] = []
        cases.append(("single", try single(ta), [ta]))
        if let sd = try await colorAsset("SD601.mp4"), let hd = try await colorAsset("T251-HD709.mp4") {
            let top = UUID()
            var m = try Timeline().registering(sd).registering(hd).inserting(media: sd.id).addingLane(.video, name: "위", id: top, outward: true)
            m = try m.placing(media: hd.id, at: 0, videoLane: top, audioLane: nil)
            m = try m.settingTransform(clip: m.clips(inLane: top)[0].id, ClipTransform(scale: 0.4, x: 480, y: -200))
            cases.append(("mixedSource", m, [sd, hd]))
        }
        let l2 = UUID(), l3 = UUID(), a2 = UUID(), a3 = UUID()   // E3 defect: sources with sound need an audio lane when placed
        var ml = try Timeline().registering(a).registering(b).registering(tb).inserting(media: a.id)
        ml = try ml.addingLane(.video, name: "2", id: l2, outward: true).addingLane(.video, name: "3", id: l3, outward: true)
        ml = try ml.addingLane(.audio, name: "A2", id: a2).addingLane(.audio, name: "A3", id: a3)
        ml = try ml.placing(media: b.id, at: 0, videoLane: l2, audioLane: b.hasAudio ? a2 : nil).placing(media: tb.id, at: 0, videoLane: l3, audioLane: tb.hasAudio ? a3 : nil)
        ml = try ml.settingTransform(clip: ml.clips(inLane: l2)[0].id, ClipTransform(scale: 0.5, x: -400, y: 200))
        ml = try ml.settingTransform(clip: ml.clips(inLane: l3)[0].id, ClipTransform(scale: 0.3, x: 600, y: -300))
        cases.append(("multiLayer3", ml, [a, b, tb]))
        cases.append(("multiLayer3Subtitles", try withSubtitle(ml, at: 10, length: 60, text: "T252 성능 자막"), [a, b, tb]))
        let l4 = UUID(), a4 = UUID()
        var en = try Timeline().registering(a).registering(b).inserting(media: a.id).addingLane(.video, name: "작게", id: l4, outward: true)
        en = try en.addingLane(.audio, name: "A4", id: a4)
        en = try en.settingTransform(clip: en.clips[0].id, ClipTransform(scale: 3.0, x: 120, y: -80))
        en = try en.placing(media: b.id, at: 0, videoLane: l4, audioLane: b.hasAudio ? a4 : nil)
        en = try en.settingTransform(clip: en.clips(inLane: l4)[0].id, ClipTransform(scale: 0.3, x: 650, y: 350))
        cases.append(("enlargeAndOverlay", en, [a, b]))
        let order = [("product", false), ("native", true), ("native", true), ("product", false)]   // cold order alternates per case
        for (ci, (name, tl, srcs)) in cases.enumerated() {
            let plan = try await CompositionPlanner.plan(tl, media: Dictionary(uniqueKeysWithValues: srcs.map { ($0.id, $0) }))
            var row: [String: Any] = ["case": name, "frames": plan.durationFrames, "route": plan.colorRoute, "subtitles": plan.subtitles.count,
                                      "exportPath": plan.subtitles.isEmpty ? "session" : "writer"]
            let seq = ci % 2 == 0 ? order : Array(order.reversed())
            var seen: Set<String> = []
            for (label, useNative) in seq {
                let p = useNative ? native(plan) : plan
                let phase = seen.contains(label) ? "warm" : "cold"; seen.insert(label)
                let c0 = ProductFrameCompositor.snapshot()
                let sampler = PeakSampler(); sampler.start()
                let fp0 = Self.footprintMiB(), cpu0 = Self.cpuSeconds()
                let rt = try await readTiming(p)
                let cpuRead = Self.cpuSeconds() - cpu0
                let d = out.appendingPathComponent("perf-\(name)-\(label)-\(phase).mp4")
                let e0 = Date(), cpu1 = Self.cpuSeconds()
                let r = await ExportService.export(p, to: .fromSavePanel(d), sources: srcs) { _ in }
                let exportWall = Date().timeIntervalSince(e0), cpuExport = Self.cpuSeconds() - cpu1
                XCTAssertEqual(r, .completed(d), "\(name) \(label) \(phase)")
                let seek = try await seekLatencies(p, frames: [5, 90, 30, 110, 60, 15, 100, 45])
                let peak = sampler.stop(), fp1 = Self.footprintMiB()
                let c1 = ProductFrameCompositor.snapshot()
                let rendered = c1.rendered - c0.rendered
                row["\(label)-\(phase)"] = ["readWall": rt.wall, "readFrames": rt.frames, "readPerFrameMs": Self.stats(rt.perFrameMs),
                                            "readCPUSeconds": cpuRead, "exportWall": exportWall, "exportCPUSeconds": cpuExport,
                                            "seekMs": Self.stats(seek.filter { $0 >= 0 }), "seekMissing": seek.filter { $0 < 0 }.count,
                                            "footprintStartMiB": fp0, "footprintEndMiB": fp1, "peakFootprintMiB": peak,
                                            "compositorRendered": rendered, "compositorRenderMsMean": rendered > 0 ? Double(c1.renderNanos - c0.renderNanos) / 1e6 / Double(rendered) as Any : NSNull() as Any] as [String: Any]
            }
            Self.record("G.case", row)
        }
        // Repeated export + cancellation: memory recovery (product route, session path).
        let plan = try await CompositionPlanner.plan(try single(ta), media: [ta.id: ta])
        var fps: [Double] = [Self.footprintMiB()]
        for k in 0..<6 {
            let d = out.appendingPathComponent("repeat-\(k).mp4")
            let r = await runExport(plan, d, sources: [ta], cancelAt: k % 2 == 0 ? 0.4 : nil)
            let want: ExportOutcome = k % 2 == 0 ? .cancelled : .completed(d)
            XCTAssertEqual(r.outcome, want)
            fps.append(Self.footprintMiB())
        }
        Self.record("G.repeat", ["footprintMiB": fps, "gpu": "not measured (no public per-process GPU counter used)"])
    }

    // MARK: H. Resolution coverage audit probes (no product change, no gate change)

    func testT252H_ResolutionGateAndBounded4KProbe() async throws {
        let ta = try await asset("otf-TA.mp4")
        let t = try single(ta)
        let fhd = try await CompositionPlanner.plan(t, media: [ta.id: ta])
        Self.record("H.gate", ["defaultRenderSize": "\(Int(fhd.renderingVideoComposition.renderSize.width))x\(Int(fhd.renderingVideoComposition.renderSize.height))",
                               "route": fhd.colorRoute, "normalizerOutput": "\(SourceColorNormalizer.outputWidth)x\(SourceColorNormalizer.outputHeight)"])
        // Standalone Core Image probe with the normalizer's own options and spaces at three canvases (not the product normalizer, which is fixed
        // at 1920×1080): time per render and footprint growth. Sizes: FHD landscape, FHD portrait, UHD 4K. Source: decoded otf-TA frame.
        guard let src = try await Self.readerFrame(AVURLAsset(url: ta.url), composition: nil, frame: 10, settings: fhd.settings) else { return XCTFail("source frame") }
        let w = try XCTUnwrap(CGColorSpace(name: CGColorSpace.extendedLinearSRGB))
        let dst = try XCTUnwrap(CVImageBufferCreateColorSpaceFromAttachments(SourceColorDeclaration.bt709.attachments as CFDictionary)?.takeRetainedValue())
        var mode = CVAttachmentMode.shouldPropagate
        let srcSpace = CVBufferCopyAttachment(src, kCVImageBufferCGColorSpaceKey, &mode).map { $0 as! CGColorSpace } ?? dst
        for (label, cw, ch) in [("1920x1080", 1920, 1080), ("1080x1920", 1080, 1920), ("3840x2160", 3840, 2160)] {
            let fp0 = Self.footprintMiB()
            let ctx = CIContext(options: [.workingColorSpace: w, .cacheIntermediates: false])
            var pb: CVPixelBuffer?
            let attrs: [String: Any] = [kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()]
            let created = CVPixelBufferCreate(nil, cw, ch, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, attrs as CFDictionary, &pb)
            XCTAssertEqual(created, kCVReturnSuccess)
            guard let outPB = pb else { continue }
            let sw = CGFloat(CVPixelBufferGetWidth(src)), sh = CGFloat(CVPixelBufferGetHeight(src))
            let s = min(CGFloat(cw) / sw, CGFloat(ch) / sh)
            let img = CIImage(cvPixelBuffer: src, options: [.colorSpace: srcSpace]).transformed(by: CGAffineTransform(scaleX: s, y: s))
                .transformed(by: CGAffineTransform(translationX: (CGFloat(cw) - sw * s) / 2, y: (CGFloat(ch) - sh * s) / 2))
            let canvas = img.composited(over: CIImage(color: CIColor(red: 0, green: 0, blue: 0)).cropped(to: CGRect(x: 0, y: 0, width: cw, height: ch)))
            var times: [Double] = []
            let sampler = PeakSampler(); sampler.start()
            for _ in 0..<12 {
                let st = DispatchTime.now().uptimeNanoseconds
                ctx.render(canvas, to: outPB, bounds: CGRect(x: 0, y: 0, width: cw, height: ch), colorSpace: dst)
                times.append(Double(DispatchTime.now().uptimeNanoseconds - st) / 1e6)
            }
            let peak = sampler.stop()
            Self.record("H.probe", ["canvas": label, "renderMs": Self.stats(Array(times.dropFirst())), "firstRenderMs": times.first ?? -1,
                                    "bufferBytes": CVPixelBufferGetDataSize(outPB), "footprintBeforeMiB": fp0, "peakFootprintMiB": peak,
                                    "footprintAfterMiB": Self.footprintMiB(), "note": "standalone Core Image probe; product normalizer fixed at 1920x1080"])
        }
    }
}
