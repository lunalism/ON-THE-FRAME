import AppKit
import AVFoundation
import CoreImage
import CryptoKit
import Darwin
import E2Core
import Foundation
import os
import QuartzCore
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 252 extension (owner approval 2026-12-09): A7 internal ledger harness (DEBUG-only `ProductFrameCompositor.testHooks`), approved P1
/// performance criteria measurements, and automated Engine-level M1 / M2 / M3 (same planner, compositor and ExportService the app uses; the
/// app's own import UI and timeline UI are not exercised). Safety facts and composition facts with an independent reference are asserted;
/// timings, memory, colour values and presentation metadata are RECORD in `$OTF_ENGINE_TEST_ROOT/t252x/results.jsonl` (+ raw 4:2:0 planes).
/// Environment: `OTF_T252_MSRC` (isolated SD601/SD709/T251-USD clones), `OTF_T252_MOUT` (fresh manual-output folder),
/// `OTF_T252_LONG` (an existing 1080p Export used read-only for real-time playback timing). Nothing is deleted.
final class Task252ExtensionTests: XCTestCase {
    typealias V = Task252ValidationTests
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var out: URL!
    static var evidence: URL { ExportEndToEndTests.root.appendingPathComponent("t252x") }
    static let env = ProcessInfo.processInfo.environment

    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        out = Self.evidence.appendingPathComponent("out-\(name.filter { $0.isLetter || $0.isNumber })-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: Self.evidence.appendingPathComponent("planes"), withIntermediateDirectories: true)
        ProductFrameCompositor.testHooks = .init()
    }
    override func tearDown() async throws { ProductFrameCompositor.testHooks = .init() }

    static let recordLock = NSLock()
    static func record(_ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind
        recordLock.lock(); defer { recordLock.unlock() }
        let url = evidence.appendingPathComponent("results.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { print("T252X \(kind) <unserialisable>"); return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
        print("T252X \(kind) \(String(data: d, encoding: .utf8)!.prefix(1500))")
    }
    func asset(_ n: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(n)) }
    static func envDir(_ k: String) -> URL? { env[k].map { URL(fileURLWithPath: $0) } }
    static func sha256(_ u: URL) -> String {
        guard let d = try? Data(contentsOf: u, options: .alwaysMapped) else { return "unreadable" }
        return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: raw 4:2:0 frame access

    struct Frame420 {
        let w: Int, h: Int
        var y: [UInt8], uv: [UInt8]
        init(_ pb: CVPixelBuffer) {
            CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
            w = CVPixelBufferGetWidth(pb); h = CVPixelBufferGetHeight(pb)
            var yy = [UInt8](repeating: 0, count: w * h), cc = [UInt8](repeating: 0, count: w * h / 2)
            let yb = CVPixelBufferGetBaseAddressOfPlane(pb, 0)!, yr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
            let cb = CVPixelBufferGetBaseAddressOfPlane(pb, 1)!, cr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
            let (ww, hh) = (w, h)
            yy.withUnsafeMutableBytes { d in for r in 0..<hh { memcpy(d.baseAddress! + r * ww, yb + r * yr, ww) } }
            cc.withUnsafeMutableBytes { d in for r in 0..<(hh / 2) { memcpy(d.baseAddress! + r * ww, cb + r * cr, ww) } }
            y = yy; uv = cc
        }
        func meanY(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> Double {
            var s = 0, n = 0
            for r in max(0, y0)..<min(h, y1) { for c in max(0, x0)..<min(w, x1) { s += Int(y[r * w + c]); n += 1 } }
            return n > 0 ? Double(s) / Double(n) : -1
        }
        func meanYCC(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> [Double] {
            var cbs = 0, crs = 0, m = 0
            for r in (y0 / 2)..<((y1 + 1) / 2) { for c in (x0 / 2)..<((x1 + 1) / 2) { cbs += Int(uv[r * w + 2 * c]); crs += Int(uv[r * w + 2 * c + 1]); m += 1 } }
            return [meanY(x0, y0, x1, y1), Double(cbs) / Double(max(1, m)), Double(crs) / Double(max(1, m))]
        }
        var raw: Data { Data(y) + Data(uv) }
    }
    final class Decoder420 {
        let reader: AVAssetReader, output: AVAssetReaderTrackOutput
        let formatExtensions: [String: Any], durationSeconds: Double, nominalFPS: Float
        init(_ url: URL, format: OSType = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) async throws {
            let a = AVURLAsset(url: url)
            let tOpt = try await a.loadTracks(withMediaType: .video).first
            let t = try XCTUnwrap(tOpt)
            let fds = try await t.load(.formatDescriptions)
            formatExtensions = (fds.first.flatMap { CMFormatDescriptionGetExtensions($0) as? [String: Any] }) ?? [:]
            durationSeconds = try await a.load(.duration).seconds
            nominalFPS = try await t.load(.nominalFrameRate)
            reader = try AVAssetReader(asset: a)
            output = AVAssetReaderTrackOutput(track: t, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: format])
            output.alwaysCopiesSampleData = false
            reader.add(output)
            guard reader.startReading() else { throw reader.error ?? NSError(domain: "T252X", code: 1) }
        }
        func next() -> (Frame420, Double)? {
            while let sb = output.copyNextSampleBuffer() {
                if let pb = CMSampleBufferGetImageBuffer(sb) { return (Frame420(pb), CMSampleBufferGetPresentationTimeStamp(sb).seconds) }
            }
            return nil
        }
        var colorTags: [String: String] {
            func s(_ k: CFString) -> String { (formatExtensions[k as String] as? String) ?? "absent" }
            return ["primaries": s(kCMFormatDescriptionExtension_ColorPrimaries), "transfer": s(kCMFormatDescriptionExtension_TransferFunction),
                    "matrix": s(kCMFormatDescriptionExtension_YCbCrMatrix),
                    "fullRange": (formatExtensions[kCMFormatDescriptionExtension_FullRangeVideo as String] as? Bool).map { "\($0)" } ?? "absent"]
        }
    }
    func dump(_ f: Frame420, _ name: String) { try? f.raw.write(to: Self.evidence.appendingPathComponent("planes").appendingPathComponent(name)) }

    /// Preview tap with an exact display-time check (task 252 E4 harness limitation: the earlier tap accepted any new buffer).
    static func exactTap(_ plan: PlannedComposition, frame: Int) async throws -> (pb: CVPixelBuffer?, shownFrame: Int) {
        let item = AVPlayerItem(asset: plan.composition)
        item.videoComposition = plan.renderingVideoComposition
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        item.add(output)
        let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
        defer { player.replaceCurrentItem(with: nil) }
        let deadline = Date().addingTimeInterval(10)
        while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
        guard item.status == .readyToPlay else { return (nil, -1) }
        let t = plan.settings.time(frame)
        _ = await player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
        let end = Date().addingTimeInterval(3)
        var last: (CVPixelBuffer?, Int) = (nil, -1)
        while Date() < end {
            if output.hasNewPixelBuffer(forItemTime: t) {
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &shown) {
                    let f = Int((shown.seconds * 30).rounded())
                    last = (pb, f)
                    if f == frame { return (pb, f) }
                }
            }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        return last
    }

    static func native(_ p: PlannedComposition) -> PlannedComposition { var q = p; q.renderingComposition = nil; return q }
    static func seekLatencies(_ p: PlannedComposition, frames: [Int]) async throws -> [Double] {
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
            while Date() < end {
                if output.hasNewPixelBuffer(forItemTime: t) { var shown = CMTime.invalid
                    if output.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &shown) != nil, Int((shown.seconds * 30).rounded()) == n { got = true; break } }
                try await Task.sleep(nanoseconds: 1_000_000)
            }
            lat.append(got ? Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6 : -1)
        }
        return lat
    }

    // MARK: X1. A7 internal ledger harness (deterministic forcing of the rare branches)

    final class LedgerTrace: @unchecked Sendable {
        let lock = NSLock()
        var live: [ObjectIdentifier: UInt64] = [:]
        var admittedIDs: [UInt64] = []
        var terminals: [UInt64: [String]] = [:]
        var unknownTerminals = 0
        var events: [String] = []
        var renders = 0, postRenders = 0, delivers = 0, cancelFinishes = 0
        var current: UInt64 = 0
        var fired: [String: UInt64] = [:]
        var widening = false, admittedWhileWidened = 0
        var compositor: ProductFrameCompositor?          // strong until the route is finished, then dropped for the release check
        let t0 = DispatchTime.now().uptimeNanoseconds
        func ev(_ s: String) { if events.count < 4000 { events.append(String(format: "%.3f ", Double(DispatchTime.now().uptimeNanoseconds &- t0) / 1e6) + s) } }
        var exactlyOnce: (admitted: Int, terminated: Int, multiple: Int, missing: Int) {
            lock.lock(); defer { lock.unlock() }
            let multiple = terminals.values.filter { $0.count > 1 }.count
            let missing = admittedIDs.filter { terminals[$0] == nil }.count
            return (admittedIDs.count, terminals.count, multiple, missing)
        }
    }
    static func ledger(_ c: ProductFrameCompositor) -> SharedFrameRequestLedger<AVAsynchronousVideoCompositionRequest>? {
        V.child(c, "ledger") as? SharedFrameRequestLedger<AVAsynchronousVideoCompositionRequest>
    }
    /// lateAt: cross-thread cancellation lands while request N is rendering (late completion must not be delivered as composed);
    /// stealAt: cancellation re-entered on the render thread inside rendering (takeover, render result discarded);
    /// enteredAt: cancellation re-entered inside the terminal call (provablyEntered). Counts are 1-based per compositor process.
    static func install(_ tr: LedgerTrace, lateAt: Int, stealAt: Int, enteredAt: Int) {
        var h = ProductFrameCompositor.TestHooks()
        h.ledgerDiagnostics = true
        h.admitted = { r, id in
            tr.lock.lock(); tr.live[ObjectIdentifier(r)] = id; tr.admittedIDs.append(id); if tr.widening { tr.admittedWhileWidened += 1 }; tr.ev("admit \(id)"); tr.lock.unlock()
        }
        h.beforeRender = { c, r in
            tr.lock.lock(); if tr.compositor == nil { tr.compositor = c }
            tr.renders += 1; let n = tr.renders; let id = tr.live[ObjectIdentifier(r)] ?? 0; tr.current = id; tr.ev("render#\(n) id=\(id)")
            let late = n == lateAt; if late { tr.fired["lateCompletion"] = id }; tr.lock.unlock()
            guard late, let L = ledger(c) else { return }
            let g0 = L.generation
            DispatchQueue.global(qos: .userInitiated).async { c.cancelAllPendingVideoCompositionRequests() }
            let end = Date().addingTimeInterval(2)
            while L.generation == g0, Date() < end { usleep(500) }
            let g1 = L.generation
            tr.lock.lock(); tr.ev("late: generation \(g0)->\(g1) while id=\(id) rendering"); tr.lock.unlock()
        }
        h.renderNanos = { _ in
            tr.lock.lock(); tr.postRenders += 1; let n = tr.postRenders; let c = tr.compositor; let id = tr.current
            let steal = n == stealAt; if steal { tr.fired["stealInsideRender"] = id; tr.widening = true }; tr.lock.unlock()
            guard steal, let c else { return }
            c.cancelAllPendingVideoCompositionRequests()
            tr.lock.lock(); tr.widening = false; tr.ev("steal: cancel returned inside render of id=\(id)"); tr.lock.unlock()
        }
        h.beforeDeliver = { c, r in
            tr.lock.lock(); tr.delivers += 1; let n = tr.delivers; let id = tr.live[ObjectIdentifier(r)] ?? 0
            let ent = n == enteredAt; if ent { tr.fired["cancelInsideTerminal"] = id }; tr.lock.unlock()
            guard ent else { return }
            c.cancelAllPendingVideoCompositionRequests()
            tr.lock.lock(); tr.ev("entered: cancel returned inside terminal of id=\(id)"); tr.lock.unlock()
        }
        h.terminal = { r, kind in
            tr.lock.lock()
            if let id = tr.live.removeValue(forKey: ObjectIdentifier(r)) { tr.terminals[id, default: []].append(kind); tr.ev("terminal id=\(id) \(kind)") }
            else { tr.unknownTerminals += 1; tr.ev("terminal UNKNOWN \(kind)") }
            var widen = false
            if kind == "cancelledByCancelAll" { tr.cancelFinishes += 1; widen = tr.widening && tr.cancelFinishes == 1 }
            tr.lock.unlock()
            if widen { usleep(60_000) }   // widen the cancellation window so concurrent admission can be observed (not asserted)
        }
        ProductFrameCompositor.testHooks = h
    }
    static func diagDict(_ d: SharedFrameLedgerDiagnostics, outstanding: Int) -> [String: Any] {
        ["admitted": d.admitted, "admittedDuringCancellation": d.admittedDuringCancellation, "claimed": d.claimed, "claimRefused": d.claimRefused,
         "terminalEnteredByRender": d.terminalEnteredByRender, "terminalEnteredByCancellation": d.terminalEnteredByCancellation,
         "terminalReturned": d.terminalReturned, "renderOutcomes[composed,cancelled,failed]": d.renderOutcomes,
         "unknownTerminalReturns": d.unknownTerminalReturns, "stolenFromOwnRender": d.stolenFromOwnRender, "discardedRenders": d.discardedRenders,
         "accessorCallsAfterTerminal(-1=not instrumented)": d.accessorCallsAfterTerminal, "cancelCalls": d.cancelCalls, "waits": d.waits,
         "reentrantInsideTerminal": d.reentrantInsideTerminal, "reentrantInsideRender": d.reentrantInsideRender, "provablyEnteredMarks": d.provablyEnteredMarks,
         "unexpectedUnresolvedAtCancelReturn": d.unexpectedUnresolvedAtCancelReturn, "maxConcurrentCancels": d.maxConcurrentCancels,
         "cancelMaxMs": Double(d.cancelMaxNanos) / 1e6, "outstanding": outstanding]
    }

    func testT252X1_A7InternalLedgerBranches() async throws {
        let a = try await asset("otf-TA.mp4")
        let plan = try await CompositionPlanner.plan(try Timeline().registering(a).inserting(media: a.id), media: [a.id: a])
        XCTAssertEqual(plan.colorRoute, "productNormalizer")
        // Baselines without hooks: Preview frame 15 and a session Export.
        let base = try await Self.exactTap(plan, frame: 15)
        let baseTap = try XCTUnwrap(base.pb, "baseline tap")
        XCTAssertEqual(base.shownFrame, 15)
        let baseHash = V.planeHash(baseTap)
        let baseExport = out.appendingPathComponent("a7-baseline.mp4")
        let xr1 = await ExportService.export(plan, to: .fromSavePanel(baseExport), sources: [a]) { _ in }; XCTAssertEqual(xr1, .completed(baseExport))
        let baseHashes = try await V.decodedHashes(baseExport)

        // Player route with the three forced branches.
        let tr = LedgerTrace()
        Self.install(tr, lateAt: 6, stealAt: 14, enteredAt: 22)
        var outstandingAfterDetach: Int?
        var recovery: (hash: String, shown: Int)?
        weak var wc: ProductFrameCompositor?, wi: AVPlayerItem?
        weak var wn: AnyObject?, wx: CIContext?
        var diag: [String: Any] = [:]
        var diagRaw: SharedFrameLedgerDiagnostics?
        do {
            let item = AVPlayerItem(asset: plan.composition)
            item.videoComposition = plan.renderingVideoComposition
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(output)
            let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
            wi = item
            let deadline = Date().addingTimeInterval(10)
            while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
            XCTAssertEqual(item.status, .readyToPlay)
            player.rate = 1
            let playEnd = Date().addingTimeInterval(2.5)
            while Date() < playEnd { try await Task.sleep(nanoseconds: 50_000_000); if tr.exactlyOnce.admitted > 40 && tr.fired.count == 3 { break } }
            player.rate = 0
            // Recovery inside the same item: exact frame 15 after the forced branches.
            let t = plan.settings.time(15)
            _ = await player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
            let end = Date().addingTimeInterval(3)
            while Date() < end {
                if output.hasNewPixelBuffer(forItemTime: t) {
                    var shown = CMTime.invalid
                    if let pb = output.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &shown) { recovery = (V.planeHash(pb), Int((shown.seconds * 30).rounded())); break }
                }
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            let c = try XCTUnwrap(item.customVideoCompositor as? ProductFrameCompositor)
            wc = c
            if let norm = V.child(c, "normalizer") as? SourceColorNormalizer { wn = norm; if let ctx = V.child(norm, "context") as? CIContext { wx = ctx } }
            player.replaceCurrentItem(with: nil)
            outstandingAfterDetach = await V.waitOutstandingZero(c)
            let snap = c.ledgerDiagnosticsSnapshot()
            diagRaw = snap.diag; diag = Self.diagDict(snap.diag, outstanding: snap.outstanding)
        }
        ProductFrameCompositor.testHooks = .init()
        tr.lock.lock(); tr.compositor = nil; tr.lock.unlock()
        let released = (await V.waitNil { wc }, await V.waitNil { wn }, await V.waitNil { wx }, await V.waitNil { wi })
        let once = tr.exactlyOnce
        tr.lock.lock(); let fired = tr.fired; let events = tr.events; let unknown = tr.unknownTerminals; let widened = tr.admittedWhileWidened
        let terminalKinds = tr.terminals.values.flatMap { $0 }.reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        let firedKinds = Dictionary(uniqueKeysWithValues: fired.map { ($0.key, tr.terminals[$0.value] ?? []) }); tr.lock.unlock()
        try? events.joined(separator: "\n").write(to: Self.evidence.appendingPathComponent("a7-player-events.txt"), atomically: false, encoding: .utf8)
        Self.record("X1.player", ["fired": fired.mapValues { Int($0) }, "firedTerminalKinds": firedKinds, "terminalKinds": terminalKinds,
                                  "admitted": once.admitted, "terminated": once.terminated, "multipleTerminal": once.multiple, "missingTerminal": once.missing,
                                  "unknownTerminals": unknown, "admittedWhileCancellationWidened": widened, "ledgerDiagnostics": diag,
                                  "outstandingAfterDetach": outstandingAfterDetach ?? -1, "recoveryShownFrame": recovery?.shown ?? -1,
                                  "recoveryEqualsBaseline": recovery?.hash == baseHash,
                                  "released[compositor,normalizer,ciContext,item]": [released.0, released.1, released.2, released.3]])
        // Safety facts.
        XCTAssertEqual(fired.count, 3, "all three forced branches must be reached: \(fired)")
        XCTAssertEqual(unknown, 0, "terminal for an unknown (already completed) request = double completion")
        XCTAssertEqual(once.multiple, 0); XCTAssertEqual(once.missing, 0); XCTAssertEqual(once.admitted, once.terminated)
        XCTAssertEqual(outstandingAfterDetach, 0)
        if let d = diagRaw {
            XCTAssertGreaterThanOrEqual(d.stolenFromOwnRender, 1, "takeover inside rendering not observed")
            XCTAssertGreaterThanOrEqual(d.discardedRenders, 1, "discarded render not observed")
            XCTAssertGreaterThanOrEqual(d.provablyEnteredMarks, 1, "provablyEntered not observed")
            XCTAssertGreaterThanOrEqual(d.renderOutcomes[1], 1, "late completion resolved as cancelled not observed")
            XCTAssertGreaterThanOrEqual(d.waits, 1, "cross-thread cancellation waiting for the render-owned request not observed")
            XCTAssertEqual(d.unknownTerminalReturns, 0); XCTAssertEqual(d.unexpectedUnresolvedAtCancelReturn, 0)
        } else { XCTFail("ledger diagnostics unavailable") }
        if let id = fired["stealInsideRender"] { XCTAssertEqual(firedKinds["stealInsideRender"], ["cancelledByCancelAll"], "stolen request \(id)") }
        if fired["lateCompletion"] != nil { XCTAssertEqual(firedKinds["lateCompletion"], ["cancelled"], "late completion must not be delivered as composed") }
        if fired["cancelInsideTerminal"] != nil { XCTAssertEqual(firedKinds["cancelInsideTerminal"], ["composed"]) }
        XCTAssertEqual(recovery?.shown, 15); XCTAssertEqual(recovery?.hash, baseHash, "recovery frame after forced branches")
        XCTAssertTrue(released.0 && released.1 && released.2 && released.3, "release \(released)")

        // Reader route with the same forced branches (AVAssetReader's reaction to cancelled frames is recorded, not asserted).
        let tr2 = LedgerTrace()
        Self.install(tr2, lateAt: 6, stealAt: 14, enteredAt: 22)
        var readerStatus = "", readerError = "", read = 0
        weak var wc2: ProductFrameCompositor?
        var out2: Int?
        do {
            let r = try AVAssetReader(asset: plan.composition)
            let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await plan.composition.loadTracks(withMediaType: .video),
                                                        videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                                        AVVideoColorPropertiesKey: SubtitleExporter.color709])
            o.videoComposition = plan.renderingVideoComposition; o.alwaysCopiesSampleData = false
            r.add(o); XCTAssertTrue(r.startReading())
            while o.copyNextSampleBuffer() != nil { read += 1 }
            readerStatus = "\(r.status.rawValue)"; readerError = r.error.map { "\($0)" } ?? "-"
            if let c = o.customVideoCompositor as? ProductFrameCompositor { wc2 = c; out2 = await V.waitOutstandingZero(c) }
            r.cancelReading()
        }
        ProductFrameCompositor.testHooks = .init()
        tr2.lock.lock(); tr2.compositor = nil; tr2.lock.unlock()
        let released2 = await V.waitNil { wc2 }
        let once2 = tr2.exactlyOnce
        tr2.lock.lock(); let fired2 = tr2.fired.mapValues { Int($0) }; let unknown2 = tr2.unknownTerminals; let ev2 = tr2.events; tr2.lock.unlock()
        try? ev2.joined(separator: "\n").write(to: Self.evidence.appendingPathComponent("a7-reader-events.txt"), atomically: false, encoding: .utf8)
        Self.record("X1.reader", ["fired": fired2, "framesRead": read, "readerStatus(0unk,1reading,2completed,3failed,4cancelled)": readerStatus, "readerError": readerError,
                                  "admitted": once2.admitted, "terminated": once2.terminated, "multipleTerminal": once2.multiple, "missingTerminal": once2.missing,
                                  "unknownTerminals": unknown2, "outstanding": out2 ?? -1, "compositorReleased": released2])
        XCTAssertEqual(unknown2, 0); XCTAssertEqual(once2.multiple, 0); XCTAssertEqual(once2.missing, 0)
        XCTAssertTrue(released2)

        // Recovery through a subsequent successful Export (hooks cleared, new compositor instance).
        let after = out.appendingPathComponent("a7-after.mp4")
        let xr2 = await ExportService.export(plan, to: .fromSavePanel(after), sources: [a]) { _ in }; XCTAssertEqual(xr2, .completed(after))
        let afterHashes = try await V.decodedHashes(after)
        Self.record("X1.recoveryExport", ["frames": afterHashes.count, "identicalToBaseline": afterHashes == baseHashes])
        XCTAssertEqual(afterHashes, baseHashes)
    }

    // MARK: X2. Approved P1 criteria (measurement only; acceptance stays PENDING)

    final class NanosBox: @unchecked Sendable { let lock = NSLock(); var v: [UInt64] = []
        func add(_ n: UInt64) { lock.lock(); v.append(n); lock.unlock() }
        func take() -> [Double] { lock.lock(); defer { v = []; lock.unlock() }; return v.map { Double($0) / 1e6 } } }

    func readFrames(_ p: PlannedComposition) async throws -> (wall: Double, frames: Int) {
        let r = try AVAssetReader(asset: p.composition)
        let o = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video),
                                                    videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                                                                    AVVideoColorPropertiesKey: SubtitleExporter.color709])
        o.videoComposition = p.renderingVideoComposition; o.alwaysCopiesSampleData = false
        r.add(o); XCTAssertTrue(r.startReading())
        let s = DispatchTime.now().uptimeNanoseconds; var n = 0
        while o.copyNextSampleBuffer() != nil { n += 1 }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        return (Double(DispatchTime.now().uptimeNanoseconds - s) / 1e9, n)
    }

    func playback(_ p: PlannedComposition, startSeconds: Double, seconds: Double) async throws -> [String: Any] {
        let item = AVPlayerItem(asset: p.composition)
        item.videoComposition = p.renderingVideoComposition
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        item.add(output)
        let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
        defer { player.replaceCurrentItem(with: nil) }
        let deadline = Date().addingTimeInterval(10)
        while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
        guard item.status == .readyToPlay else { return ["error": "not ready"] }
        _ = await player.seek(to: CMTime(seconds: startSeconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        let c0 = ProductFrameCompositor.snapshot(), cpu0 = V.cpuSeconds(), fp0 = V.footprintMiB()
        player.rate = 1
        let hostStart = CACurrentMediaTime()
        var lastFrame = -1, firstFrame = -1, got = 0, skipped = 0, repeats = 0, gapEvents = 0
        var lateMs: [Double] = [], pollGapMs: [Double] = []
        var lastPoll = hostStart, peak = fp0
        while CACurrentMediaTime() - hostStart < seconds {
            let host = CACurrentMediaTime()
            pollGapMs.append((host - lastPoll) * 1000); lastPoll = host
            let it = output.itemTime(forHostTime: host)
            if output.hasNewPixelBuffer(forItemTime: it) {
                var shown = CMTime.invalid
                if output.copyPixelBuffer(forItemTime: it, itemTimeForDisplay: &shown) != nil, shown.isValid {
                    let f = Int((shown.seconds * 30).rounded())
                    if firstFrame < 0 { firstFrame = f }
                    if lastFrame >= 0 { if f > lastFrame + 1 { skipped += f - lastFrame - 1; gapEvents += 1 } else if f <= lastFrame { repeats += 1 } }
                    lastFrame = f; got += 1
                    lateMs.append((it.seconds - shown.seconds) * 1000)
                }
            }
            if got % 30 == 0 { peak = max(peak, V.footprintMiB()) }
            try await Task.sleep(nanoseconds: 4_000_000)
        }
        player.rate = 0
        let wall = CACurrentMediaTime() - hostStart
        let c1 = ProductFrameCompositor.snapshot()
        let log = item.accessLog()?.events.last
        let span = lastFrame >= firstFrame && firstFrame >= 0 ? lastFrame - firstFrame + 1 : 0
        return ["wallSeconds": wall, "framesSpanned": span, "buffersObtained": got, "framesNeverDeliveredToOutput": skipped, "gapEvents": gapEvents,
                "repeats": repeats, "lateMsVsItemClock": V.stats(lateMs), "pollGapMs": V.stats(pollGapMs),
                "compositorRendered": c1.rendered - c0.rendered, "compositorRenderMsMean": c1.rendered > c0.rendered ? Double(c1.renderNanos - c0.renderNanos) / 1e6 / Double(c1.rendered - c0.rendered) : -1,
                "cpuSeconds": V.cpuSeconds() - cpu0, "footprintStartMiB": fp0, "peakFootprintMiB": peak,
                "accessLogDroppedVideoFrames": log.map { $0.numberOfDroppedVideoFrames } ?? -999,
                "note": "output delivery to AVPlayerItemVideoOutput polled every ~4 ms; display presentation (AVPlayerLayer, vsync) not observed"]
    }

    func testT252X2_ApprovedPerformanceCriteria() async throws {
        let a = try await asset("otf-A.mp4"), b = try await asset("otf-B.mp4"), tb = try await asset("otf-TB.mp4"), ta = try await asset("otf-TA.mp4")
        let l2 = UUID(), l3 = UUID(), a2 = UUID(), a3 = UUID()
        var ml = try Timeline().registering(a).registering(b).registering(tb).inserting(media: a.id)
        ml = try ml.addingLane(.video, name: "2", id: l2, outward: true).addingLane(.video, name: "3", id: l3, outward: true)
        ml = try ml.addingLane(.audio, name: "A2", id: a2).addingLane(.audio, name: "A3", id: a3)
        ml = try ml.placing(media: b.id, at: 0, videoLane: l2, audioLane: b.hasAudio ? a2 : nil).placing(media: tb.id, at: 0, videoLane: l3, audioLane: tb.hasAudio ? a3 : nil)
        ml = try ml.settingTransform(clip: ml.clips(inLane: l2)[0].id, ClipTransform(scale: 0.5, x: -400, y: 200))
        ml = try ml.settingTransform(clip: ml.clips(inLane: l3)[0].id, ClipTransform(scale: 0.3, x: 600, y: -300))
        let s1 = UUID()
        let mls = try ml.addingLane(.subtitle, name: "자막", id: s1, outward: true).addingSubtitle(lane: s1, at: 10, length: 60, text: "T252 성능 자막")
        let cases: [(String, Timeline, [MediaAsset])] = [("single1", try Timeline().registering(ta).inserting(media: ta.id), [ta]),
                                                          ("layers3", ml, [a, b, tb]), ("layers3Subtitle", mls, [a, b, tb])]
        let box = NanosBox()
        var h = ProductFrameCompositor.TestHooks(); h.renderNanos = { box.add($0) }
        ProductFrameCompositor.testHooks = h
        for (name, tl, srcs) in cases {
            let plan = try await CompositionPlanner.plan(tl, media: Dictionary(uniqueKeysWithValues: srcs.map { ($0.id, $0) }))
            XCTAssertEqual(plan.colorRoute, "productNormalizer")
            var row: [String: Any] = ["case": name, "frames": plan.durationFrames, "videoLayersMax": name == "single1" ? 1 : 3,
                                      "exportPath": plan.subtitles.isEmpty ? "session" : "writer"]
            var renderCold: [Double] = [], renderWarm: [Double] = [], readP: [Double] = [], readN: [Double] = [], expP: [Double] = [], expN: [Double] = []
            for run in 0..<3 {
                let order = run % 2 == 0 ? [false, true] : [true, false]
                for useNative in order {
                    let p = useNative ? Self.native(plan) : plan
                    _ = box.take()
                    let rt = try await readFrames(p)
                    XCTAssertEqual(rt.frames, plan.durationFrames)
                    let ms = box.take()
                    if useNative { readN.append(rt.wall); XCTAssertTrue(ms.isEmpty) } else { readP.append(rt.wall); if run == 0 { renderCold += ms } else { renderWarm += ms } }
                    let d = out.appendingPathComponent("p1-\(name)-\(useNative ? "native" : "product")-\(run).mp4")
                    let e0 = DispatchTime.now().uptimeNanoseconds
                    let r = await ExportService.export(p, to: .fromSavePanel(d), sources: srcs) { _ in }
                    let w = Double(DispatchTime.now().uptimeNanoseconds - e0) / 1e9
                    XCTAssertEqual(r, .completed(d))
                    if useNative { expN.append(w) } else { expP.append(w) }
                    _ = box.take()
                }
            }
            let targets = (0..<24).map { ($0 * 47 + 7) % plan.durationFrames }
            let seekP = try await Self.seekLatencies(plan, frames: targets), seekN = try await Self.seekLatencies(Self.native(plan), frames: targets)
            func med(_ x: [Double]) -> Double { V.stats(x)["median"] ?? -1 }
            let all = renderCold + renderWarm
            row["renderMs(compositor normalizer render, product)"] = ["cold": V.stats(renderCold), "warm": V.stats(renderWarm), "all": V.stats(all)]
            row["readWallSeconds"] = ["product": readP, "native": readN]
            row["exportWallSeconds"] = ["product": expP, "native": expN, "ratioOfMedians": med(expP) / med(expN),
                                        "ratiosPerRun": zip(expP, expN).map { $0 / $1 }]
            row["seekMs"] = ["product": V.stats(seekP.filter { $0 >= 0 }), "native": V.stats(seekN.filter { $0 >= 0 }),
                             "productMissing": seekP.filter { $0 < 0 }.count, "nativeMissing": seekN.filter { $0 < 0 }.count, "targets": targets.count]
            let st = V.stats(all)
            row["criteria"] = ["renderMean<=4": (st["mean"] ?? 99) <= 4, "renderP95<=8": (st["p95"] ?? 99) <= 8,
                               "exportRatio<=1.10": med(expP) / med(expN) <= 1.10, "seekP95<=50": (V.stats(seekP.filter { $0 >= 0 })["p95"] ?? 999) <= 50]
            Self.record("X2.case", row)
        }
        // Six Export/cancellation cycles (one cancelled + one completed Export each), retained footprint.
        let plan = try await CompositionPlanner.plan(try Timeline().registering(ta).inserting(media: ta.id), media: [ta.id: ta])
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let before = V.footprintMiB()
        var perCycle: [Double] = []
        for k in 0..<6 {
            let dc = out.appendingPathComponent("mem-cancel-\(k).mp4"), dd = out.appendingPathComponent("mem-done-\(k).mp4")
            let task = Task { await ExportService.export(plan, to: .fromSavePanel(dc), sources: [ta]) { _ in } }
            try await Task.sleep(nanoseconds: 60_000_000); task.cancel()
            let rc = await task.value
            XCTAssertTrue(rc == .cancelled || rc == .completed(dc), "cycle \(k) cancel outcome \(rc)")
            let xr3 = await ExportService.export(plan, to: .fromSavePanel(dd), sources: [ta]) { _ in }; XCTAssertEqual(xr3, .completed(dd))
            perCycle.append(V.footprintMiB())
        }
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let after = V.footprintMiB()
        Self.record("X2.memory", ["footprintBeforeMiB": before, "perCycleMiB": perCycle, "footprintAfterSettleMiB": after,
                                  "retainedGrowthMiB": after - before, "criterion<=50MiB": after - before <= 50,
                                  "growthAfterFirstCycleMiB": after - (perCycle.first ?? after)])
        ProductFrameCompositor.testHooks = .init()
        // Real-time playback of representative longer media (existing 1080p Export, read-only).
        if let long = Self.env["OTF_T252_LONG"].map({ URL(fileURLWithPath: $0) }), FileManager.default.fileExists(atPath: long.path) {
            let la = try await MediaProbe.inspect(long)
            let lp = try await CompositionPlanner.plan(try Timeline().registering(la).inserting(media: la.id), media: [la.id: la])
            var row: [String: Any] = ["file": long.lastPathComponent, "route": lp.colorRoute, "frames": lp.durationFrames]
            row["product"] = try await playback(lp, startSeconds: 40, seconds: 30)
            row["native"] = try await playback(Self.native(lp), startSeconds: 40, seconds: 30)
            Self.record("X2.playback", row)
        } else {
            Self.record("X2.playback", ["status": "NOT_RUN", "reason": "OTF_T252_LONG missing"])
        }
    }

    // MARK: X3. Automated M1 (untagged SD, isolated clone): policy, Preview input, session and writer Export, decoded checks

    func testT252X3_AutomatedM1UntaggedSD() async throws {
        let msrc = try XCTUnwrap(Self.envDir("OTF_T252_MSRC")), mout = try XCTUnwrap(Self.envDir("OTF_T252_MOUT"))
        let src = msrc.appendingPathComponent("T251-USD.mp4")
        let srcHash0 = Self.sha256(src)
        let a = try await MediaProbe.inspect(src)
        let vtOpt = try await AVURLAsset(url: src).loadTracks(withMediaType: .video).first
        let vt = try XCTUnwrap(vtOpt)
        let fdOpt = try await vt.load(.formatDescriptions).first
        let fd = try XCTUnwrap(fdOpt)
        let interp = SourceColorPolicy.interpret(fd)
        XCTAssertEqual(interp.sizeClass, .sd)
        XCTAssertEqual([interp.primaries.origin, interp.transfer.origin, interp.matrix.origin], [.inferred, .inferred, .inferred])
        let plan = try await CompositionPlanner.plan(try Timeline().registering(a).inserting(media: a.id), media: [a.id: a])
        XCTAssertEqual(plan.colorRoute, "productNormalizer")
        // Stage frames 15: S0 source decode, S1 product pre-encode reader, S2 exact Preview tap.
        let s0Opt = try await V.readerFrame(AVURLAsset(url: src), composition: nil, frame: 15, settings: plan.settings)
        let s0 = try XCTUnwrap(s0Opt)
        dump(Frame420(s0), "T251-USD-S0.yuv")
        let s1Opt = try await V.readerFrame(plan.composition, composition: plan.renderingVideoComposition, frame: 15, settings: plan.settings)
        let s1 = try XCTUnwrap(s1Opt)
        dump(Frame420(s1), "T251-USD-S1.yuv")
        let tap = try await Self.exactTap(plan, frame: 15)
        let s2 = try XCTUnwrap(tap.pb)
        XCTAssertEqual(tap.shownFrame, 15)
        dump(Frame420(s2), "T251-USD-S2.yuv")
        let previewAttachments = V.attachmentRecord(s2)
        // Session Export (no subtitles) and writer Export (one timed subtitle), fresh owner-folder destinations.
        let dS = mout.appendingPathComponent("T252-M1-USD-session.mp4"), dW = mout.appendingPathComponent("T252-M1-USD-writer.mp4")
        let xr4 = await ExportService.export(plan, to: .fromSavePanel(dS), sources: [a]) { _ in }; XCTAssertEqual(xr4, .completed(dS))
        let sid = UUID()
        let tw = try Timeline().registering(a).inserting(media: a.id).addingLane(.subtitle, name: "자막", id: sid, outward: true)
            .addingSubtitle(lane: sid, at: 5, length: 20, text: "T252 M1 자동 자막")
        let planW = try await CompositionPlanner.plan(tw, media: [a.id: a])
        XCTAssertEqual(planW.subtitles.count, 1)
        let xr5 = await ExportService.export(planW, to: .fromSavePanel(dW), sources: [a]) { _ in }; XCTAssertEqual(xr5, .completed(dW))
        // Decode both in lock step: frame IDs (gen251 code cells mapped through the fit), subtitle band, outside-band difference.
        let ds = try await Decoder420(dS), dw = try await Decoder420(dW)
        let (W, H) = (640.0, 480.0), s = min(1920 / W, 1080 / H), ox = (1920 - W * s) / 2, oy = (1080 - H * s) / 2
        func cellCenter(_ bit: Int, _ row: Double) -> (Int, Int) {
            let x = ((40 + Double(bit) * 56) / 1920 * W).rounded(), y = (row / 1080 * H).rounded()
            let cw = (48.0 / 1920 * W).rounded(), ch = (48.0 / 1080 * H).rounded()
            return (Int(ox + (x + cw / 2) * s), Int(oy + (y + ch / 2) * s))
        }
        func ids(_ f: Frame420) -> (Int, Int) {
            func bit(_ b: Int, _ row: Double) -> Int { let (cx, cy) = cellCenter(b, row); return f.meanY(cx - 6, cy - 6, cx + 6, cy + 6) > 150 ? 1 : 0 }
            return ((0..<8).reduce(0) { ($0 << 1) | bit($1, 100) }, (0..<16).reduce(0) { ($0 << 1) | bit($1, 170) })
        }
        var n = 0, idMismatch: [String] = [], subFrames: [Int] = [], outsideMax = 0, bandCounts: [Int] = []
        while let xs = ds.next(), let xw = dw.next() {
            let fs = xs.0, fw = xw.0
            let (i1, f1) = ids(fs), (i2, f2) = ids(fw)
            if i1 != 228 || f1 != n || i2 != 228 || f2 != n { idMismatch.append("\(n): session \(i1)#\(f1) writer \(i2)#\(f2)") }
            var band = 0
            for yy in stride(from: 860, to: 1080, by: 2) { for xx in stride(from: 0, to: 1920, by: 2) where abs(Int(fs.y[yy * 1920 + xx]) - Int(fw.y[yy * 1920 + xx])) > 40 { band += 1 } }
            bandCounts.append(band)
            if band > 40 { subFrames.append(n) }
            for yy in stride(from: 0, to: 860, by: 3) { for xx in stride(from: 0, to: 1920, by: 3) { outsideMax = max(outsideMax, abs(Int(fs.y[yy * 1920 + xx]) - Int(fw.y[yy * 1920 + xx]))) } }
            if n == 15 { dump(fs, "T251-USD-S3.yuv"); dump(fw, "T251-USD-S4.yuv") }
            n += 1
        }
        let contiguous = subFrames.isEmpty ? false : subFrames == Array(subFrames.first!...subFrames.last!)
        let srcHash1 = Self.sha256(src)
        Self.record("D.fixture", ["fixture": "T251-USD", "note": "X3 automated M1 stage dumps (analyzer-compatible)"])
        Self.record("X3.M1", ["source": src.lastPathComponent, "sourceSHA256": srcHash0, "sourceUnchanged": srcHash0 == srcHash1,
                              "interpretation": interp.description, "colorRoute": plan.colorRoute, "previewShownFrame": tap.shownFrame,
                              "previewAttachments": previewAttachments,
                              "session": ["file": dS.lastPathComponent, "sha256": Self.sha256(dS), "tags": ds.colorTags, "durationSeconds": ds.durationSeconds, "fps": ds.nominalFPS],
                              "writer": ["file": dW.lastPathComponent, "sha256": Self.sha256(dW), "tags": dw.colorTags, "durationSeconds": dw.durationSeconds, "fps": dw.nominalFPS],
                              "decodedFrames": n, "idMismatches": idMismatch, "subtitleFrames": subFrames.isEmpty ? [] : [subFrames.first!, subFrames.last!],
                              "subtitleContiguous": contiguous, "subtitleBandCounts": bandCounts, "maxAbsYOutsideBand(sampled)": outsideMax])
        XCTAssertEqual(srcHash0, srcHash1)
        XCTAssertEqual(n, 30); XCTAssertTrue(idMismatch.isEmpty, "\(idMismatch.prefix(5))")
        XCTAssertEqual(subFrames.first, 5); XCTAssertEqual(subFrames.last, 24); XCTAssertTrue(contiguous)
        for t in [ds.colorTags, dw.colorTags] {
            XCTAssertEqual(t["primaries"], kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String)
            XCTAssertEqual(t["transfer"], kCMFormatDescriptionTransferFunction_ITU_R_709_2 as String)
            XCTAssertEqual(t["matrix"], kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2 as String)
        }
    }

    // MARK: X4. Automated M2: app-owned diagnostic window moved G52A -> XDR -> G52A (no capture, no permissions)

    @MainActor
    func testT252X4_AutomatedM2DisplayRoundTrip() async throws {
        let msrc = try XCTUnwrap(Self.envDir("OTF_T252_MSRC"))
        func screenInfo(_ s: NSScreen) -> [String: Any] {
            let icc = s.colorSpace?.iccProfileData.map { SHA256.hash(data: $0).map { String(format: "%02x", $0) }.joined().prefix(16) } ?? "none"
            return ["name": s.localizedName, "displayID": (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.intValue ?? -1,
                    "frame": NSStringFromRect(s.frame), "backingScale": s.backingScaleFactor, "colorSpace": s.colorSpace?.localizedName ?? "none",
                    "iccSHA256-16": String(icc), "edrPotential": s.maximumPotentialExtendedDynamicRangeColorComponentValue,
                    "edrCurrent": s.maximumExtendedDynamicRangeColorComponentValue]
        }
        let screens = NSScreen.screens
        Self.record("X4.screens", ["screens": screens.map(screenInfo)])
        // X1 harness defect: the built-in display's localized name is Korean ("내장 Retina 디스플레이"), so name matching failed (BLOCKED).
        // Identify the built-in display by CoreGraphics instead; the external one by its name and not built-in.
        func did(_ s: NSScreen) -> CGDirectDisplayID { CGDirectDisplayID((s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0) }
        let ext = screens.first { CGDisplayIsBuiltin(did($0)) == 0 && ($0.localizedName.localizedCaseInsensitiveContains("G52") || $0.localizedName.localizedCaseInsensitiveContains("Odyssey")) }
        let int = screens.first { CGDisplayIsBuiltin(did($0)) != 0 }
        guard let ext, let int, ext != int else {
            Self.record("X4.M2", ["status": "BLOCKED", "reason": "external G52A and internal display not both present", "screens": screens.map(\.localizedName)])
            return
        }
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        for file in ["SD601.mp4", "SD709.mp4"] {
            let a = try await MediaProbe.inspect(msrc.appendingPathComponent(file))
            let plan = try await CompositionPlanner.plan(try Timeline().registering(a).inserting(media: a.id), media: [a.id: a])
            let item = AVPlayerItem(asset: plan.composition)
            item.videoComposition = plan.renderingVideoComposition
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(output)
            let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
            let layer = AVPlayerLayer(player: player); layer.videoGravity = .resizeAspect
            let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 360), styleMask: [.titled], backing: .buffered, defer: false)
            win.isReleasedWhenClosed = false
            win.title = "T252 M2 자동 진단 (\(file)) — 앱 소유 창"
            let view = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 360)); view.wantsLayer = true
            win.contentView = view
            layer.frame = view.bounds; view.layer?.addSublayer(layer)
            let deadline = Date().addingTimeInterval(10)
            while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
            XCTAssertEqual(item.status, .readyToPlay)
            var steps: [[String: Any]] = []
            for (label, scr) in [("G52A", ext), ("XDR", int), ("G52A", ext)] {
                let vf = scr.visibleFrame
                win.setFrameOrigin(NSPoint(x: vf.midX - 320, y: vf.midY - 180))
                win.orderFrontRegardless()
                try await Task.sleep(nanoseconds: 700_000_000)
                let t = plan.settings.time(15)
                _ = await player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
                var hash = "none", shown = -1, att: [String: Any] = [:]
                let end = Date().addingTimeInterval(3)
                while Date() < end {
                    if output.hasNewPixelBuffer(forItemTime: t) {
                        var disp = CMTime.invalid
                        if let pb = output.copyPixelBuffer(forItemTime: t, itemTimeForDisplay: &disp) { hash = V.planeHash(pb); shown = Int((disp.seconds * 30).rounded()); att = V.attachmentRecord(pb); break }
                    }
                    try await Task.sleep(nanoseconds: 5_000_000)
                }
                try await Task.sleep(nanoseconds: 300_000_000)
                steps.append(["target": label, "windowScreen": win.screen.map(screenInfo) ?? [:], "windowBackingScale": win.backingScaleFactor,
                              "windowColorSpace": win.colorSpace?.localizedName ?? "none", "layerReadyForDisplay": layer.isReadyForDisplay,
                              "layerContentsScale": layer.contentsScale, "tapShownFrame": shown, "tapPlaneHash": hash, "tapAttachments": att])
            }
            win.orderOut(nil); player.replaceCurrentItem(with: nil); layer.removeFromSuperlayer(); win.close()
            let ids = steps.map { (($0["windowScreen"] as? [String: Any])?["displayID"] as? Int) ?? -1 }
            let hashes = steps.map { $0["tapPlaneHash"] as? String ?? "" }
            let extID = (screenInfo(ext)["displayID"] as? Int) ?? -2, intID = (screenInfo(int)["displayID"] as? Int) ?? -3
            Self.record("X4.M2", ["file": file, "steps": steps, "screenIDs": ids, "expectedIDs": [extID, intID, extID],
                                  "sameFrameAndPixelsAcrossMoves": Set(hashes).count == 1 && !hashes.contains("none"),
                                  "limitation": "AVPlayerLayer output after colour matching is not observable without screen capture; tap = AVPlayerItemVideoOutput buffer of the same item"])
            XCTAssertEqual(ids, [extID, intID, extID], "\(file) window placement transitions")
            XCTAssertEqual(Set(hashes).count, 1, "\(file) tap pixels changed across moves"); XCTAssertFalse(hashes.contains("none"))
            XCTAssertEqual(steps.map { $0["tapShownFrame"] as? Int ?? -1 }, [15, 15, 15])
        }
    }

    // MARK: X5. Automated M3: two distinct sources, 35 % overlay in a corner, timed subtitle, writer Export to T252-M3.mp4

    func testT252X5_AutomatedM3MultiVideoSubtitle() async throws {
        let mout = try XCTUnwrap(Self.envDir("OTF_T252_MOUT"))
        let a = try await asset("otf-A.mp4"), b = try await asset("otf-B.mp4")
        let up = UUID(), au = UUID(), sl = UUID()
        var t = try Timeline().registering(a).registering(b)
        t = try t.inserting(media: a.id).inserting(media: b.id).inserting(media: a.id).inserting(media: b.id)   // lower: A0-119 B120-209 A210-329 B330-419
        t = try t.addingLane(.video, name: "위", id: up, outward: true).addingLane(.audio, name: "위 소리", id: au)
        let upper: [(MediaAsset, Int)] = [(b, 30), (a, 150), (b, 300)]
        for (m, st) in upper { t = try t.placing(media: m.id, at: st, videoLane: up, audioLane: m.hasAudio ? au : nil) }
        let overlay = ClipTransform(scale: 0.35, x: 600, y: -327)   // 672x378 at x 1224-1895, y 24-401 (top-right corner)
        for c in t.clips(inLane: up) { t = try t.settingTransform(clip: c.id, overlay) }
        let noSub = t
        t = try t.addingLane(.subtitle, name: "자막", id: sl, outward: true).addingSubtitle(lane: sl, at: 90, length: 120, text: "T252 M3 자동 자막")
        let media = [a.id: a, b.id: b]
        let plan = try await CompositionPlanner.plan(t, media: media), planN = try await CompositionPlanner.plan(noSub, media: media)
        XCTAssertEqual(plan.durationFrames, 420); XCTAssertEqual(plan.subtitles.count, 1); XCTAssertEqual(plan.colorRoute, "productNormalizer")
        let dest = mout.appendingPathComponent("T252-M3.mp4"), ref = out.appendingPathComponent("M3-nosub-session-reference.mp4")
        let xr6 = await ExportService.export(plan, to: .fromSavePanel(dest), sources: [a, b]) { _ in }; XCTAssertEqual(xr6, .completed(dest))
        let xr7 = await ExportService.export(planN, to: .fromSavePanel(ref), sources: [a, b]) { _ in }; XCTAssertEqual(xr7, .completed(ref))
        // Independent expectation table (from the timeline parameters above, not from the planner).
        func lower(_ f: Int) -> (Int, Int) { f < 120 ? (0x2D, f) : f < 210 ? (0x5A, f - 120) : f < 330 ? (0x2D, f - 210) : (0x5A, f - 330) }
        func upperAt(_ f: Int) -> (Int, Int)? { (30..<120).contains(f) ? (0x5A, f - 30) : (150..<270).contains(f) ? (0x2D, f - 150) : (300..<390).contains(f) ? (0x5A, f - 300) : nil }
        func codes(_ fr: Frame420, scale: Double, ox: Double, oy: Double, k: Int) -> (Int, Int) {
            func bit(_ b: Int, _ row: Int) -> Int {
                let cx = ox + Double(40 + b * 56 + 24) * scale, cy = oy + Double(row + 24) * scale
                return fr.meanY(Int(cx) - k, Int(cy) - k, Int(cx) + k + 1, Int(cy) + k + 1) > 128 ? 1 : 0
            }
            return ((0..<8).reduce(0) { ($0 << 1) | bit($1, 100) }, (0..<16).reduce(0) { ($0 << 1) | bit($1, 170) })
        }
        let dm = try await Decoder420(dest), dr = try await Decoder420(ref)
        var n = 0, lowerBad: [String] = [], upperBad: [String] = [], subFrames: [Int] = [], outsideMax = 0, finalMeanY = -1.0, finalLower = (0, 0)
        var edges: [String: Double] = [:], layerColor: [String: Any] = [:], firstID = (0, 0)
        var keep: [Int: Frame420] = [:]
        let keepFrames: Set<Int> = [0, 45, 60, 160, 419]
        while let xm = dm.next(), let xr = dr.next() {
            let fm = xm.0, fr = xr.0
            let lo = codes(fm, scale: 1, ox: 0, oy: 0, k: 6)
            if lo != lower(n) { lowerBad.append("\(n): got \(String(format: "%02X", lo.0))#\(lo.1) want \(String(format: "%02X", lower(n).0))#\(lower(n).1)") }
            let upc = codes(fm, scale: 0.35, ox: 1224, oy: 24, k: 1)
            if let want = upperAt(n) { if upc != want { upperBad.append("\(n): got \(String(format: "%02X", upc.0))#\(upc.1) want \(String(format: "%02X", want.0))#\(want.1)") } }
            else if upc.0 != 0 { upperBad.append("\(n): overlay code \(upc.0) where no upper clip") }
            if n == 0 { firstID = lo }
            var band = 0
            for yy in stride(from: 800, to: 1080, by: 2) { for xx in stride(from: 0, to: 1920, by: 2) where abs(Int(fm.y[yy * 1920 + xx]) - Int(fr.y[yy * 1920 + xx])) > 40 { band += 1 } }
            if band > 40 { subFrames.append(n) }
            for yy in stride(from: 0, to: 800, by: 3) { for xx in stride(from: 0, to: 1920, by: 3) { outsideMax = max(outsideMax, abs(Int(fm.y[yy * 1920 + xx]) - Int(fr.y[yy * 1920 + xx]))) } }
            if keepFrames.contains(n) { keep[n] = fm }
            if n == 419 { finalMeanY = fm.meanY(0, 0, 1920, 1080); finalLower = lo }
            n += 1
        }
        // Overlay edge coverage (frame 60, upper B present): outermost vs adjacent rows/columns, and the lower picture just outside.
        if let f = keep[60] {
            edges = ["left1224": f.meanY(1224, 40, 1225, 390), "left1225": f.meanY(1225, 40, 1226, 390), "outside1223": f.meanY(1223, 40, 1224, 390),
                     "right1895": f.meanY(1895, 40, 1896, 390), "right1894": f.meanY(1894, 40, 1895, 390), "outside1896": f.meanY(1896, 40, 1897, 390),
                     "top24": f.meanY(1240, 24, 1880, 25), "top25": f.meanY(1240, 25, 1880, 26), "outside23": f.meanY(1240, 23, 1880, 24),
                     "bottom401": f.meanY(1240, 401, 1880, 402), "bottom400": f.meanY(1240, 400, 1880, 401), "outside402": f.meanY(1240, 402, 1880, 403)]
        }
        // Per-layer colour: background patches vs the decoded sources (same source frames).
        let srcAOpt = try await V.readerFrame(AVURLAsset(url: a.url), composition: nil, frame: 60, settings: plan.settings)
        let srcA = try XCTUnwrap(srcAOpt)
        let srcBOpt = try await V.readerFrame(AVURLAsset(url: b.url), composition: nil, frame: 30, settings: plan.settings)
        let srcB = try XCTUnwrap(srcBOpt)
        if let f = keep[60] {
            let fa = Frame420(srcA), fb = Frame420(srcB)
            layerColor = ["lowerA60_out": f.meanYCC(94, 744, 106, 756), "lowerA60_src": fa.meanYCC(94, 744, 106, 756),
                          "upperB30_out": f.meanYCC(1257, 285, 1261, 289), "upperB30_srcScaledPatch": fb.meanYCC(94, 744, 106, 756)]
        }
        // Preview input (exact tap) vs pre-encode reader vs decoded Export at selected frames.
        var stages: [[String: Any]] = []
        for fno in [45, 160, 419] {
            let tap = try await Self.exactTap(plan, frame: fno)
            let pre = try await V.readerFrame(plan.composition, composition: plan.renderingVideoComposition, frame: fno, settings: plan.settings)
            var row: [String: Any] = ["frame": fno, "tapShownFrame": tap.shownFrame]
            if let tp = tap.pb, let pr = pre { row["tapEqualsPreEncode"] = V.planeHash(tp) == V.planeHash(pr)
                if let dec = keep[fno] { let p = Frame420(pr); var s = 0, m = 0, c = 0
                    for yy in stride(from: 0, to: 800, by: 2) { for xx in stride(from: 0, to: 1920, by: 2) { let d = abs(Int(p.y[yy * 1920 + xx]) - Int(dec.y[yy * 1920 + xx])); s += d; m = max(m, d); c += 1 } }
                    row["decodedVsPreEncode(meanAbsY,maxAbsY,rows<800)"] = [Double(s) / Double(c), Double(m)]; dump(p, "M3-f\(fno)-S1.yuv"); dump(dec, "M3-f\(fno)-S4.yuv") } }
            stages.append(row)
        }
        // Audio: duration and click onsets vs the independent expectation.
        let am = AVURLAsset(url: dest)
        let atrOpt = try await am.loadTracks(withMediaType: .audio).first
        let atr = try XCTUnwrap(atrOpt)
        let mono = try E2Decoder.decodeMono(asset: am, track: atr)
        let found = E2Decoder.onsets(mono)
        let clicks: [String: [Int]] = ["A": DevFixtures.clickFrames["A"]!, "B": DevFixtures.clickFrames["B"]!]
        let placed: [(String, Int, Int)] = [("A", 0, 120), ("B", 120, 90), ("A", 210, 120), ("B", 330, 90), ("B", 30, 90), ("A", 150, 120), ("B", 300, 90)]
        let expected = Array(Set(placed.flatMap { k, st, len in clicks[k]!.filter { $0 < len }.map { (st + $0) * 1600 } })).sorted()
        var offsets: [Int] = [], missing: [Int] = []
        for e in expected { if let best = found.min(by: { abs($0 - e) < abs($1 - e) }), abs(best - e) <= 1600 { offsets.append(best - e) } else { missing.append(e) } }
        let extra = found.filter { f in !expected.contains { abs($0 - f) <= 1600 } }
        let contiguous = subFrames.isEmpty ? false : subFrames == Array(subFrames.first!...subFrames.last!)
        Self.record("X5.M3", ["file": dest.lastPathComponent, "sha256": Self.sha256(dest), "tags": dm.colorTags, "videoDurationSeconds": dm.durationSeconds,
                              "audioDurationSeconds": Double(mono.count) / 48_000, "decodedFrames": n,
                              "sources": ["otf-A.mp4": Self.sha256(a.url), "otf-B.mp4": Self.sha256(b.url)],
                              "parameters": ["lower": "A 0-119, B 120-209, A 210-329, B 330-419", "upper": "B 30-119, A 150-269, B 300-389 at scale 0.35 offset (600,-327) = x1224-1895 y24-401",
                                             "subtitle": "frames 90-209 (at 90, length 120)", "audio": "lower and upper clip audio, unity"],
                              "firstFrameLower": [firstID.0, firstID.1], "finalFrameLower": [finalLower.0, finalLower.1], "finalMeanY": finalMeanY,
                              "lowerMismatches": lowerBad.count, "lowerMismatchSample": Array(lowerBad.prefix(8)),
                              "upperMismatches": upperBad.count, "upperMismatchSample": Array(upperBad.prefix(8)),
                              "subtitleFrames": subFrames.isEmpty ? [] : [subFrames.first!, subFrames.last!], "subtitleContiguous": contiguous,
                              "maxAbsYOutsideSubtitleBand(writer vs session reference)": outsideMax, "overlayEdges": edges, "layerColor": layerColor,
                              "stages": stages, "audioOnsets": ["expected": expected.count, "matched": offsets.count, "missing": missing, "extra": extra,
                                                                 "offsetSamples": V.stats(offsets.map { Double($0) })]])
        XCTAssertEqual(n, 420)
        XCTAssertTrue(lowerBad.isEmpty, "lower layer \(lowerBad.prefix(5))"); XCTAssertTrue(upperBad.isEmpty, "upper layer \(upperBad.prefix(5))")
        XCTAssertEqual(subFrames.first, 90); XCTAssertEqual(subFrames.last, 209); XCTAssertTrue(contiguous)
        XCTAssertEqual(finalLower.0, 0x5A); XCTAssertEqual(finalLower.1, 89); XCTAssertGreaterThan(finalMeanY, 20)
        XCTAssertTrue(missing.isEmpty, "audio onsets missing \(missing)")
        XCTAssertEqual(dm.colorTags["primaries"], kCMFormatDescriptionColorPrimaries_ITU_R_709_2 as String)
    }
}
