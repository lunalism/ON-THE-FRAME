#if DEBUG
import AppKit
import AVFoundation
import CoreVideo
import CryptoKit
import Darwin
import IOSurface
@testable import OnTheFrameEngine   // DEBUG-internal SourceNormalizedComposition / SharedFrameCore

/// SP-EXPORT-E4D-SHARED-PLAYBACK-146 (DEBUG only, explicit argument `-OTFSharedPlaybackProof`): bounded headless playback, seeks and paused
/// frames through the task 145 shared frame core (S1 SourceNormalizingCompositor + FrameCore + immutable RenderSnapshot), both overlay modes.
/// Scenario: task 117 SD709.mp4 placed three times back to back (clips at 0, 30, 60; 90 frames, 1080p30) in an isolated in-memory Timeline,
/// planned read-only by CompositionPlanner. Expected identity: timeline frame k -> source frame k mod 30, source id 0xE2.
/// Playback: AVPlayer rate 1 from 0, AVPlayerItemVideoOutput polled every ~4 ms for <= 6 s wall clock (video-output observation only; this is not
/// physical display presentation). Seeks: 3, 15, 29, 31, 75 (paused, zero tolerance, returned time verified), Preview and Reader buffers dumped.
/// Writes <folder>/shared-playback-proof-result.json and <folder>/out/*.nv12. No verdict in the app. No window, no Core Animation overlay.
enum SharedPlaybackProofSelfTest {
    static let sidCells: [(Int, Int, Int, Int)] = [(279, 111, 296, 134), (321, 111, 339, 134), (364, 111, 381, 134), (405, 111, 422, 134), (447, 111, 465, 134), (490, 111, 507, 134), (531, 111, 548, 134), (573, 111, 591, 134)]
    static let frameCells: [(Int, Int, Int, Int)] = [(279, 183, 296, 206), (321, 183, 339, 206), (364, 183, 381, 206), (405, 183, 422, 206), (447, 183, 465, 206), (490, 183, 507, 206), (531, 183, 548, 206), (573, 183, 591, 206), (616, 183, 633, 206), (657, 183, 674, 206), (699, 183, 717, 206), (742, 183, 759, 206), (783, 183, 800, 206), (825, 183, 843, 206), (868, 183, 885, 206), (909, 183, 926, 206)]
    /// Same ROIs as task 145 (half-open, output px): P0_IN, BG_IN (overlay), P0_OUT, BG_OUT (no overlay).
    static let rois: [(String, Int, Int, Int, Int)] = [("P0_IN", 450, 350, 520, 430), ("BG_IN", 560, 350, 630, 430), ("P0_OUT", 450, 444, 520, 456), ("BG_OUT", 560, 444, 630, 456)]
    static let seekFrames = [3, 15, 29, 31, 75]

    struct ROI: Codable { var yMean = 0.0, yMin = 0, yMax = 0, cbMean = 0.0, cbMin = 0, cbMax = 0, crMean = 0.0, crMin = 0, crMax = 0 }
    struct FrameObs: Codable { var time = "", wall = 0.0, sid = -1, frameCode = -1, format = "", attachments = "", rois: [String: ROI] = [:] }
    struct Playback: Codable {
        var compositorClass = "", instructionSnapshotIDs: [String] = [], started = false, wallSeconds = 0.0
        var itemTimeSamples: [[Double]] = [], frames: [FrameObs] = [], duplicates: [String] = [], wakeIntervalsMs: [Double] = [], rssMiB: [[Double]] = []
        var endStatus = "", missing: [String] = []
    }
    struct SeekObs: Codable { var frame = 0, preview = SharedFrameProofSelfTest.Capture(), reader = SharedFrameProofSelfTest.Capture(), previewObs: FrameObs?, readerObs: FrameObs? }
    struct ModeResult: Codable {
        var mode = "", snapshotID = "", playback = Playback(), seeks: [SeekObs] = []
        var compositor: [String: [String: Int]] = [:], renderMs: [String: [Double]] = [:], renderedFrames: [String: [String]] = [:], errors: [String] = []
        var trace: Trace149.Dump? = nil   // 149: event provenance (nil in task 146 results)
    }
    struct Result: Codable { var version = "shared-playback-proof-149", startedUTC = "", finishedUTC = "", appBinarySHA256 = "", sourceSHA256 = "", sourceSHA256After = "", overlay = "", timeline = "", modes: [ModeResult] = [], setup: [String] = [], notes: [String] = [] }

    /// 152: the explicit DEBUG argument now runs the task 152 shared-playback-v3 scenario harness (`runV3`). The task 146/149 flow is kept
    /// unchanged below as `runLegacy149` for reference and is no longer dispatched.
    @MainActor static func run(folder: URL) async {
        await runV3(folder: folder)
    }

    @MainActor static func runLegacy149(folder: URL) async {
        var r = Result(); let iso = ISO8601DateFormatter(); r.startedUTC = iso.string(from: Date())
        r.overlay = "\(SharedFrameProofSelfTest.overlay)"; r.appBinarySHA256 = FullPreviewParitySelfTest.appBinaryHash()
        do { try await execute(folder: folder, result: &r) } catch { r.setup.append("execution stopped: \(error)") }
        r.finishedUTC = iso.string(from: Date())
        FullPreviewParitySelfTest.write(r, folder.appendingPathComponent("shared-playback-proof-result.json"))
        FullPreviewParitySelfTest.finish()
    }

    @MainActor static func execute(folder: URL, result r: inout Result) async throws {
        let src = folder.appendingPathComponent("sources/SD709.mp4"), out = folder.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        r.sourceSHA256 = FullPreviewParityIO.sha256(src)
        let a = try await MediaProbe.inspect(src), id = FullPreviewParityScenes.id
        var t = try Timeline().registering(a)
        for (n, start) in [0, 30, 60].enumerated() { t = try t.placing(media: a.id, at: start, videoLane: Lane.videoID, audioLane: nil, clipID: id(n + 1)) }
        guard t.durationFrames == 90, t.clips.count == 3, t.clips.allSatisfy({ $0.sourceIn == 0 && $0.length == 30 }), t.subtitles.isEmpty, t.spectra.isEmpty else {
            throw PreviewOutputParityL1.L1Error.setup("playback timeline differs: \(t.durationFrames) frames, clips \(t.clips.map { "\($0.start)/\($0.sourceIn)/\($0.length)" })")
        }
        r.timeline = "SD709 x3 at 0/30/60, sourceIn 0, length 30 each, 90 frames, identity transform"
        let plan = try await CompositionPlanner.plan(t, media: [a.id: a], settings: .m1)
        for mode in [FrameOverlayMode.linearLight, .encodedDomain] {
            var m = ModeResult(); m.mode = mode.rawValue
            let snap = try RenderSnapshot(id: "proof146-\(mode.rawValue)", mode: mode, overlay: SharedFrameProofSelfTest.overlay); m.snapshotID = snap.id
            let pLog = SourceNormalizationLog(), rLog = SourceNormalizationLog()
            for lg in [pLog, rLog] { lg.setSourceInspector { PreviewOutputParityL1.inspectFixtureSource($0, $1) } }
            // 149: existing read-only output hook (after render, before finish); returns nil so outputCapture stays unset.
            let trace = Trace149()
            pLog.setOutputInspector { t, seq, pb in trace.render(adapter: "preview", t, seq, pb); return nil }
            rLog.setOutputInspector { t, seq, pb in trace.render(adapter: "reader", t, seq, pb); return nil }
            let pp = try await plan.replacingVideoCompositionWithSourceNormalizer(diagnostics: pLog, snapshot: snap)
            let rp = try await plan.replacingVideoCompositionWithSourceNormalizer(diagnostics: rLog, snapshot: snap)
            let item = AVPlayerItem(asset: pp.composition); item.videoComposition = pp.videoComposition
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(output)
            let player = AVPlayer(playerItem: item); player.isMuted = true
            m.playback.instructionSnapshotIDs = (pp.videoComposition.instructions.compactMap { ($0 as? SourceNormalizedInstruction)?.snapshot?.id })
            m.playback = await playback(item: item, output: output, player: player, base: m.playback, trace: trace)
            for k in seekFrames {
                var s = SeekObs(); s.frame = k
                (s.preview, s.previewObs) = await previewSeek(k, item: item, output: output, player: player, mode: mode.rawValue, out: out, trace: trace)
                trace.event("readerFrameRequested", "\(k)/30", phase: "READER_\(k)")
                (s.reader, s.readerObs) = await readerFrame(k, rp, mode: mode.rawValue, out: out)
                trace.event("readerFrameReturned", s.readerObs == nil ? "none" : (s.reader.returnedTime ?? "?"))
                m.seeks.append(s)
            }
            trace.event("pauseRequested", "teardown", phase: "TEARDOWN")
            player.pause(); player.replaceCurrentItem(with: nil)
            m.trace = trace.dump
            for (name, lg) in [("preview", pLog), ("reader", rLog)] {
                let s = lg.snapshot
                m.compositor[name] = ["finished": s.finished, "cancelled": s.cancelled, "failed": s.failed, "renderedRecords": s.frames.count]
                m.renderMs[name] = s.frames.map(\.renderMilliseconds)
                m.renderedFrames[name] = s.frames.map { f in "\(f.time.value)/\(f.time.timescale) seq \(f.requestSequence) " + f.sources.map { "p=\($0.bufferPrimaries ?? "nil") t=\($0.bufferTransfer ?? "nil") m=\($0.bufferMatrix ?? "nil") | \($0.inspection.map { String($0.prefix(30)) } ?? "-")" }.joined(separator: "; ") }
                m.errors += s.errors.map { "\(name): \($0)" }
            }
            r.modes.append(m)
        }
        r.sourceSHA256After = FullPreviewParityIO.sha256(src)
        r.notes.append("Video-output observation only (AVPlayerItemVideoOutput); not physical display presentation. No window, no Core Animation overlay, no encode, no snapshot replacement.")
    }

    // MARK: playback (bounded 6 s wall clock)
    @MainActor static func playback(item: AVPlayerItem, output: AVPlayerItemVideoOutput, player: AVPlayer, base: Playback, trace: Trace149) async -> Playback {
        var p = base
        let readyBy = CACurrentMediaTime() + 10
        while item.status == .unknown && CACurrentMediaTime() < readyBy { try? await Task.sleep(nanoseconds: 20_000_000) }
        guard item.status == .readyToPlay else { p.missing.append("item not ready \(item.status.rawValue)"); return p }
        p.compositorClass = item.customVideoCompositor.map { String(describing: type(of: $0)) } ?? "nil (builtin)"
        trace.event("itemReady", "status \(item.status.rawValue)", phase: "SEEK0")
        guard await seek(player, .zero, trace: trace, label: "0/1") else { p.missing.append("seek to 0 did not complete"); return p }
        // 149: one non-acquiring query after the seek completion and before play (hasNewPixelBuffer only; no copy, nothing marked acquired).
        trace.event("probeHasNewAfterSeek0", "hasNew(0/1)=\(output.hasNewPixelBuffer(forItemTime: .zero)) itemTime \(tstr(item.currentTime()))")
        let t0 = CACurrentMediaTime(); var lastWake = t0, lastSample = t0 - 1, seen = Set<String>()
        trace.event("playCommandIssued", "rate = 1", phase: "PLAY")
        player.rate = 1; p.started = true
        var lastRate = "", progressing = false, firstAcq = false, exitReason = "6 s wall-clock bound"
        while CACurrentMediaTime() - t0 < 6 {
            let now = CACurrentMediaTime(); p.wakeIntervalsMs.append((now - lastWake) * 1000); lastWake = now
            let rs = "rate \(player.rate) timeControl \(player.timeControlStatus.rawValue)"
            if rs != lastRate { lastRate = rs; trace.event("observedPlayerRate", rs) }
            if !progressing && item.currentTime() > .zero { progressing = true; trace.event("playbackProgressing", "itemTime \(tstr(item.currentTime()))") }
            if now - lastSample >= 0.1 { lastSample = now; p.itemTimeSamples.append([now - t0, item.currentTime().seconds]); p.rssMiB.append([now - t0, residentMiB()]) }
            let it = output.itemTime(forHostTime: now)
            let hasNew = output.hasNewPixelBuffer(forItemTime: it)
            if !hasNew { trace.hasNewFalse(it, earlyWindow: now - t0 < 0.2) }
            if hasNew {
                var shown = CMTime.invalid
                if let pb = output.copyPixelBuffer(forItemTime: it, itemTimeForDisplay: &shown) {
                    let slot = trace.reserve()
                    var o = analyse(pb); o.time = shown.isNumeric ? "\(shown.value)/\(shown.timescale)" : "non-numeric"; o.wall = now - t0
                    trace.acquisition(slot, context: "playback", requested: it, hasNew: true, returned: shown, itemNow: item.currentTime(), obs: o, pb)
                    if !firstAcq { firstAcq = true; trace.event("firstFrameAcquired", o.time) }
                    if seen.contains(o.time) { p.duplicates.append(o.time) } else { seen.insert(o.time) }
                    p.frames.append(o)
                } else { trace.event("copyReturnedNil", "requested \(tstr(it)) after hasNew=true") }
            }
            if item.currentTime() >= CMTime(value: 89, timescale: 30) && player.rate == 0 { exitReason = "item time >= 89/30 and rate 0"; break }
            try? await Task.sleep(nanoseconds: 4_000_000)
        }
        p.wallSeconds = CACurrentMediaTime() - t0
        p.endStatus = "rate \(player.rate) timeControl \(player.timeControlStatus.rawValue) itemTime \(item.currentTime().value)/\(item.currentTime().timescale)"
        trace.event("playbackCompleted", "\(exitReason); \(p.endStatus)", phase: "PLAY_END")
        trace.event("pauseRequested", "after playback", phase: "PAUSED")
        player.pause()
        return p
    }
    @MainActor static func seek(_ player: AVPlayer, _ t: CMTime, trace: Trace149, label: String) async -> Bool {
        final class Flag: @unchecked Sendable { var done = false, ok = false }
        let f = Flag()
        trace.event("seekRequested", "\(label) zero tolerance")
        player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero) { ok in trace.event("seekCompletionCallback", "\(label) finished=\(ok) main=\(Thread.isMainThread)"); f.ok = ok; f.done = true }
        let by = CACurrentMediaTime() + 10
        while !f.done && CACurrentMediaTime() < by { try? await Task.sleep(nanoseconds: 20_000_000) }
        return f.done && f.ok
    }

    // MARK: paused seek (bounded: seek 10 s, acquisition 5 s)
    @MainActor static func previewSeek(_ k: Int, item: AVPlayerItem, output: AVPlayerItemVideoOutput, player: AVPlayer, mode: String, out: URL, trace: Trace149) async -> (SharedFrameProofSelfTest.Capture, FrameObs?) {
        var c = SharedFrameProofSelfTest.Capture(); c.adapter = "preview"; c.mode = mode; c.requestedTime = "\(k)/30"
        c.compositorClass = item.customVideoCompositor.map { String(describing: type(of: $0)) } ?? "nil (builtin)"
        trace.event("pauseRequested", "before seek \(k)/30", phase: "SEEK_\(k)")
        player.pause()
        let want = CMTime(value: CMTimeValue(k), timescale: 30)
        guard await seek(player, want, trace: trace, label: "\(k)/30") else { c.missing.append("seek did not complete"); return (c, nil) }
        trace.event("pausedAcquisitionStart", "\(k)/30 rate \(player.rate)", phase: "PAUSED_\(k)")
        let by = CACurrentMediaTime() + 5
        while CACurrentMediaTime() < by {
            c.attempts += 1
            var shown = CMTime.invalid
            let hasNew = output.hasNewPixelBuffer(forItemTime: want)
            if hasNew || c.attempts % 10 == 1, let pb = output.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &shown) {
                let slot = trace.reserve()
                trace.acquisition(slot, context: "pausedSeek \(k)/30 attempt \(c.attempts)", requested: want, hasNew: hasNew, returned: shown, itemNow: item.currentTime(), obs: analyse(pb), pb)
                c.returnedTime = shown.isNumeric ? "\(shown.value)/\(shown.timescale)" : "non-numeric"
                if shown.isNumeric && shown.value * 30 == CMTimeValue(k) * CMTimeValue(shown.timescale) {
                    c.acquisition = "paused zero-tolerance seek -> copyPixelBuffer(forItemTime: \(k)/30)"
                    SharedFrameProofSelfTest.record(pb, into: &c, file: out.appendingPathComponent("preview-\(mode)-f\(k).nv12"))
                    var o = analyse(pb); o.time = c.returnedTime ?? ""; return (c, o)
                }
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        c.missing.append("no buffer with item time exactly \(k)/30 within 5 s (last \(c.returnedTime ?? "none"))")
        return (c, nil)
    }
    static func readerFrame(_ k: Int, _ p: PlannedComposition, mode: String, out: URL) async -> (SharedFrameProofSelfTest.Capture, FrameObs?) {
        var c = SharedFrameProofSelfTest.Capture(); c.adapter = "reader"; c.mode = mode; c.requestedTime = "\(k)/30"; c.acquisition = "AVAssetReaderVideoCompositionOutput [\(k)/30, \(k + 1)/30)"
        do {
            let reader = try AVAssetReader(asset: p.composition)
            let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video),
                                                           videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            vOut.videoComposition = p.videoComposition; vOut.alwaysCopiesSampleData = true
            reader.timeRange = CMTimeRange(start: CMTime(value: CMTimeValue(k), timescale: 30), duration: CMTime(value: 1, timescale: 30))
            reader.add(vOut)
            guard reader.startReading() else { c.missing.append("startReading failed"); return (c, nil) }
            c.compositorClass = vOut.customVideoCompositor.map { String(describing: type(of: $0)) } ?? "nil (builtin)"
            while let sb = vOut.copyNextSampleBuffer() {
                c.attempts += 1
                let t = CMSampleBufferGetPresentationTimeStamp(sb); c.returnedTime = "\(t.value)/\(t.timescale)"
                if t.value * 30 == CMTimeValue(k) * CMTimeValue(t.timescale), let pb = CMSampleBufferGetImageBuffer(sb) {
                    SharedFrameProofSelfTest.record(pb, into: &c, file: out.appendingPathComponent("reader-\(mode)-f\(k).nv12"))
                    var o = analyse(pb); o.time = c.returnedTime ?? ""; reader.cancelReading(); return (c, o)
                }
            }
            reader.cancelReading(); c.missing.append("no reader sample at exactly \(k)/30 (last \(c.returnedTime ?? "none"))")
        } catch { c.missing.append("reader error: \(error)") }
        return (c, nil)
    }

    // MARK: SP-EXPORT-E4D-SHARED-PLAYBACK-149 event provenance (DEBUG, observation only)
    static func tstr(_ t: CMTime) -> String { t.isNumeric ? "\(t.value)/\(t.timescale)" : "non-numeric" }
    /// Lock-protected recorder. `seq` is one monotonic diagnostic sequence over harness events, acquisitions and compositor output-hook calls;
    /// `t` is CACurrentMediaTime() (monotonic host seconds). `phase` is the HARNESS's own state label when the record was made. It is not a claim
    /// about which framework operation initiated a compositor request (requests are asynchronous). Buffer address / IOSurface ID are diagnostic
    /// only and never proof of semantic frame identity. Bounded: at most `cap` records per list; full-frame hashes only for composition time 0
    /// and the first 5 records of each stream.
    final class Trace149: @unchecked Sendable {
        struct Event: Codable { var seq = 0, t = 0.0, phase = "", kind = "", detail = "" }
        struct Acq: Codable {
            var seq = 0, t = 0.0, phase = "", context = "", requestedItemTime = "", hasNew = false, returnedTime = "", itemCurrentTime = ""
            var sid = -1, frameCode = -1, format = "", width = 0, height = 0, attachments = "", roiHash = "", fullHash: String? = nil, hashMs = 0.0
            var bufferAddress = "", ioSurfaceID: UInt32? = nil, rois: [String: ROI] = [:]
        }
        struct Render: Codable { var seq = 0, t = 0.0, phaseAtHook = "", adapter = "", requestSequence = -1, compositionTime = "", roiHash = "", fullHash: String? = nil, hashMs = 0.0, bufferAddress = "", ioSurfaceID: UInt32? = nil }
        struct Dump: Codable {
            var clock = "CACurrentMediaTime (monotonic host seconds)", t0 = 0.0, events: [Event] = [], acquisitions: [Acq] = [], renders: [Render] = []
            var hasNewFalsePolls: [String: Int] = [:], hasNewFalseEarly: [Event] = [], dropped = 0
            var limits = "request arrival time and per-request cancellation are not exposed by the existing hook (aggregate counts only); no render-to-acquisition identifier exists"
        }
        static let cap = 2000
        private let lock = NSLock(); private var d = Dump(), next = 0, phase = "SETUP", nAcq = 0, nRender: [String: Int] = [:]
        init() { d.t0 = CACurrentMediaTime() }
        var dump: Dump { lock.lock(); defer { lock.unlock() }; return d }
        /// Reserves the next sequence number and timestamp at the moment of observation (before any hashing).
        func reserve() -> (seq: Int, t: Double, phase: String) { lock.lock(); defer { lock.unlock() }; let s = next; next += 1; return (s, CACurrentMediaTime(), phase) }
        func event(_ kind: String, _ detail: String = "", phase newPhase: String? = nil) {
            lock.lock(); defer { lock.unlock() }
            if let p = newPhase { phase = p }
            let s = next; next += 1
            if d.events.count < Self.cap { d.events.append(.init(seq: s, t: CACurrentMediaTime(), phase: phase, kind: kind, detail: detail)) } else { d.dropped += 1 }
        }
        func hasNewFalse(_ requested: CMTime, earlyWindow: Bool) {
            lock.lock(); defer { lock.unlock() }
            d.hasNewFalsePolls[phase, default: 0] += 1
            if earlyWindow && d.hasNewFalseEarly.count < 50 { let s = next; next += 1; d.hasNewFalseEarly.append(.init(seq: s, t: CACurrentMediaTime(), phase: phase, kind: "hasNewFalse", detail: "requested \(SharedPlaybackProofSelfTest.tstr(requested))")) }
        }
        func acquisition(_ slot: (seq: Int, t: Double, phase: String), context: String, requested: CMTime, hasNew: Bool, returned: CMTime, itemNow: CMTime, obs o: FrameObs, _ pb: CVPixelBuffer) {
            lock.lock(); let full = nAcq < 5 || (returned.isNumeric && returned.value == 0); nAcq += 1; lock.unlock()
            let h = SharedPlaybackProofSelfTest.hashes(pb, full: full)
            var a = Acq(seq: slot.seq, t: slot.t, phase: slot.phase, context: context, requestedItemTime: SharedPlaybackProofSelfTest.tstr(requested), hasNew: hasNew,
                        returnedTime: SharedPlaybackProofSelfTest.tstr(returned), itemCurrentTime: SharedPlaybackProofSelfTest.tstr(itemNow))
            a.sid = o.sid; a.frameCode = o.frameCode; a.format = o.format; a.width = CVPixelBufferGetWidth(pb); a.height = CVPixelBufferGetHeight(pb); a.attachments = o.attachments
            a.roiHash = h.roi; a.fullHash = h.full; a.hashMs = h.ms; a.rois = o.rois
            (a.bufferAddress, a.ioSurfaceID) = SharedPlaybackProofSelfTest.bufferIdentity(pb)
            lock.lock(); if d.acquisitions.count < Self.cap { d.acquisitions.append(a) } else { d.dropped += 1 }; lock.unlock()
        }
        /// Called from the compositor queue through the existing output hook (after the render returned, before finish).
        func render(adapter: String, _ time: CMTime, _ requestSequence: Int, _ pb: CVPixelBuffer) {
            let slot = reserve()
            lock.lock(); let full = nRender[adapter, default: 0] < 5 || time.value == 0; nRender[adapter, default: 0] += 1; lock.unlock()
            let h = SharedPlaybackProofSelfTest.hashes(pb, full: full)
            var r = Render(seq: slot.seq, t: slot.t, phaseAtHook: slot.phase, adapter: adapter, requestSequence: requestSequence, compositionTime: SharedPlaybackProofSelfTest.tstr(time),
                           roiHash: h.roi, fullHash: h.full, hashMs: h.ms)
            (r.bufferAddress, r.ioSurfaceID) = SharedPlaybackProofSelfTest.bufferIdentity(pb)
            lock.lock(); if d.renders.count < Self.cap { d.renders.append(r) } else { d.dropped += 1 }; lock.unlock()
        }
    }
    nonisolated static func bufferIdentity(_ pb: CVPixelBuffer) -> (String, UInt32?) {
        ("\(Unmanaged.passUnretained(pb).toOpaque())", CVPixelBufferGetIOSurface(pb).map { IOSurfaceGetID($0.takeUnretainedValue()) })
    }
    /// SHA-256 over the visible bytes (no row padding): ROI hash = Y then CbCr rows of P0_IN, BG_IN, P0_OUT, BG_OUT; full = whole Y plane then CbCr plane.
    nonisolated static func hashes(_ pb: CVPixelBuffer, full: Bool) -> (roi: String, full: String?, ms: Double) {
        let t = CACurrentMediaTime()
        guard CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, CVPixelBufferGetWidth(pb) == 1920, CVPixelBufferGetHeight(pb) == 1080,
              CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { return ("unavailable", nil, 0) }
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let y = CVPixelBufferGetBaseAddressOfPlane(pb, 0), let c = CVPixelBufferGetBaseAddressOfPlane(pb, 1) else { return ("unavailable", nil, 0) }
        let ypr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
        func hex(_ h: SHA256.Digest) -> String { h.map { String(format: "%02x", $0) }.joined() }
        var r = SHA256()
        for (_, x0, y0, x1, y1) in rois {
            for row in y0..<y1 { r.update(bufferPointer: UnsafeRawBufferPointer(start: y + row * ypr + x0, count: x1 - x0)) }
            for row in (y0 / 2)..<(y1 / 2) { r.update(bufferPointer: UnsafeRawBufferPointer(start: c + row * cpr + x0, count: x1 - x0)) }
        }
        var f: String? = nil
        if full {
            var h = SHA256()
            for row in 0..<1080 { h.update(bufferPointer: UnsafeRawBufferPointer(start: y + row * ypr, count: 1920)) }
            for row in 0..<540 { h.update(bufferPointer: UnsafeRawBufferPointer(start: c + row * cpr, count: 1920)) }
            f = hex(h.finalize())
        }
        return (hex(r.finalize()), f, (CACurrentMediaTime() - t) * 1000)
    }

    // MARK: SP-EXPORT-E4D-SHARED-PLAYBACK-V3-FINALIZATION-AND-RUNTIME-PREP-152 (DEBUG, observation only)
    // Runtime evidence in the frozen schema shared-playback-v3-evidence/1 (validator shared-playback-v3.1, contract §12.7 and §12.8).
    // Written without compilation or execution; it stays uncompiled and unexecuted until separately approved.
    // Scenario ids are labels only and never proof of state. Every lifecycle record is an observed harness command, framework callback or
    // state sample. The app computes no verdict and writes no expected outcome; ROI references are added later by validate_runtime.py from
    // the predeclared task 145 file. Each scenario has its own AVPlayerItem, AVPlayer, video output, compositor log and recorder (no reuse).
    enum V3 {
        static let version = "shared-playback-proof-152"
        static let parityPlan = [0, 15, 29, 30, 45, 59, 60, 89]
        static let scenarios = ["S01", "S02", "S03", "S04", "S05", "S06", "S07"]
        static let recordCap = 20_000                 // per list and scenario; overflow is counted in `dropped`, never silently lost
        static let timebase: (numer: UInt64, denom: UInt64) = {
            var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb); return (UInt64(tb.numer), UInt64(tb.denom))
        }()
        typealias Slot = (seq: Int, t: Double, ticks: UInt64, phase: String)

        /// Exact rational text of a numeric CMTime; nil when not numeric (never repaired or rounded).
        static func q(_ t: CMTime) -> String? { t.isNumeric && t.timescale > 0 ? "\(t.value)/\(t.timescale)" : nil }
        /// Timeline frame of an exactly-on-grid presentation time (30 fps), else nil. Harness triggers only; never a verdict input.
        static func frameIndex(_ t: CMTime) -> Int? {
            guard t.isNumeric, t.timescale > 0 else { return nil }
            let n = Int64(t.value) * 30, d = Int64(t.timescale)
            return n % d == 0 ? Int(n / d) : nil
        }
        /// Exact binary rational of a finite Double (multiplying by 2 is exact), e.g. 1.0 -> "1/1", 0.5 -> "1/2".
        static func rational(_ x: Double) -> String? {
            guard x.isFinite else { return nil }
            var n = x, d: Int64 = 1
            while n != n.rounded() && d < (Int64(1) << 40) { n *= 2; d *= 2 }
            return n == n.rounded() ? "\(Int64(n))/\(d)" : nil
        }

        struct Scope: Encodable {   // must equal adapters.FIXTURE_SCOPE (checked by validate_runtime.py)
            var frameRate = [30, 1], frameCount = 90, duration = "90/30", identity = ["sid": 226, "modulo": 30], format = "420v", width = 1920, height = 1080
            var attachments = "ITU_R_709_2/ITU_R_709_2/ITU_R_709_2", roiTolerance = 0.5, paritySamplePlan = V3.parityPlan
            var completionRequired = true, terminalAcquisitionLimit = 1, pausedSeekTargetRequired = true
        }
        /// Per-scenario requirements; must equal validate_runtime.SCENARIOS exactly (nil fields are omitted from JSON).
        struct Requirements: Encodable {
            var fullPlayback = false, completionRequired = false, paritySamplePlan: [Int] = [], pausedSeekTargetRequired = true
            var terminalAcquisitionLimit: Int? = nil, backwardSeekRequired: Bool? = nil, restartRequired: Bool? = nil
            var requiredPlayTransitions: [String]? = nil, supersessionRequired: Bool? = nil, seekParityTargets: [Int]? = nil
            var afterCloseRequired = true                    // task 154 (v3.2 plan): every scenario carries after-close observation metadata
            static func of(_ s: String) -> Requirements {
                var r = Requirements()
                switch s {
                case "S01":
                    r.fullPlayback = true; r.completionRequired = true; r.paritySamplePlan = V3.parityPlan; r.terminalAcquisitionLimit = 1
                    r.restartRequired = true; r.requiredPlayTransitions = ["afterPausedSeek", "afterPausedSeek"]
                case "S02": r.completionRequired = true; r.requiredPlayTransitions = ["afterPausedSeek", "resume"]
                case "S03": r.completionRequired = true; r.requiredPlayTransitions = ["afterPausedSeek"]
                case "S04": r.completionRequired = true; r.requiredPlayTransitions = ["afterPausedSeek", "afterPausedSeek", "resume"]
                case "S05": r.supersessionRequired = true
                case "S06": r.completionRequired = true; r.backwardSeekRequired = true; r.requiredPlayTransitions = ["afterPausedSeek", "seekWhilePlaying"]
                default: r.seekParityTargets = SharedPlaybackProofSelfTest.seekFrames          // S07
                }
                return r
            }
        }
        struct Event: Encodable {
            var seq = 0, t = 0.0, ticks: UInt64 = 0, kind = "", scenario = "", phase = ""
            var id: String? = nil, target: String? = nil, supersedes: String? = nil, finished: Bool? = nil
            var itemTime: String? = nil, itemTimeRaw: String? = nil, rate: String? = nil, timeControl: Int? = nil
            var note: String? = nil, mainThread = false, itemId = ""
        }
        struct Acq: Encodable {
            var seq = 0, t = 0.0, ticks: UInt64 = 0, scenario = "", renderContext = "", itemId = "", phase = "", context = ""
            var requested: String? = nil, returned: String? = nil, hasNew = false, itemCurrentTime: String? = nil
            var sid = -1, frameCode = -1, format = "", width = 0, height = 0, attachments = "", roiHash = "", fullHash: String? = nil, hashMs = 0.0
            var rois: [String: ROI] = [:], ioSurfaceID: UInt32? = nil, bufferAddress = ""
        }
        struct Poll: Encodable {
            var seq = 0, t = 0.0, ticks: UInt64 = 0, scenario = "", phase = "", requested: String? = nil, hasNew = false, outcome = "", itemCurrentTime: String? = nil
        }
        struct Render: Encodable {
            var seq = 0, t = 0.0, ticks: UInt64 = 0, scenario = "", renderContext = "", adapter = "preview", requestSequence = -1, compositionTime: String? = nil, ioSurfaceID: UInt32? = nil
        }
        struct Trace: Encodable {
            var complete = false, dropped = 0, truncated = false, capacityPerList = V3.recordCap, afterClose: AfterClose? = nil
            var maxPollGap: String? = nil, maxPollGapTicks: UInt64 = 0, timebase: [UInt64] = []
            var pollGapBasis = "largest interval between consecutive video-output poll attempts from a play command tick until the next pause command (paused-seek waits excluded); integer mach ticks, seconds = ticks * numer / (denom * 1e9)"
            var completeMeaning = "recorder integrity only (no dropped or truncated record); polling coverage is separate (maxPollGap)"
            var hostClock = "seq = recorder order under one lock; t = CACurrentMediaTime() seconds and ticks = mach_absolute_time(), both read inside that lock"
            var renderTraceComplete = false, pollCount = 0, acquisitionCount = 0, timeLimitsSeconds: [String: Double] = [:]
            var events: [Event] = [], acquisitions: [Acq] = [], polls: [Poll] = [], renders: [Render] = []
        }
        /// Task 154 after-close observation: recording closed -> observers/item torn down -> bounded window -> final snapshot.
        /// Records whose seq was reserved before closeSeq were observed while recording was active and are stored even if appended later;
        /// records reserved after closeSeq are late callbacks: counted by kind, never stored. Zero = none observed within the window only.
        struct AfterClose: Encodable {
            var windowSeconds = 0.0, closeSeq = 0, closeT = 0.0, closeTicks: UInt64 = 0
            var observersRemoved = false, observersRemovedSeq: Int? = nil, teardown = ""
            var finalSnapshotSeq = 0, finalSnapshotT = 0.0, finalSnapshotTicks: UInt64 = 0
            var lateCallbackCount = 0, lateByKind: [String: Int] = [:], finalized = false
            var meaning = "lateCallbackCount counts callbacks reserved after closeSeq and received before finalSnapshotSeq; zero means none was observed within this window, not that none can arrive later; callbacks after the final snapshot are not reported"
        }
        struct ParitySide: Encodable { var returned: String? = nil, sha256: String? = nil, file: String? = nil, obs: FrameObs? = nil }
        struct SeekParity: Encodable { var target = "", preview: ParitySide? = nil, reader: ParitySide? = nil }
        struct ReaderSample: Encodable { var frame = 0, sha256: String? = nil, returned: String? = nil, obs: FrameObs? = nil, hashMs = 0.0, missing: [String] = [] }
        struct Context: Encodable {
            var id = "", mode = "", scenario = "", renderContext = "", requirements = Requirements(), trace = Trace()
            var seekParity: [SeekParity] = [], readerSamples: [ReaderSample] = [], compositor: [String: [String: Int]] = [:], errors: [String] = []
            var status: [String] = [], wallSeconds = 0.0, hashMsMax = 0.0, hashMsMean = 0.0
        }
        struct RunInfo: Encodable {
            var version = V3.version, startedUTC = "", finishedUTC = "", appBinarySHA256 = "", sourceSHA256 = "", sourceSHA256After = ""
            var timeline = "", overlay = "", setup: [String] = [], notes: [String] = []
            var runId = "", checkpointsPersisted = 0, persistenceFailed = false, lastIndexSha256 = ""
        }
        struct Evidence: Encodable { var schema = "shared-playback-v3-evidence/1", scope = Scope(), contexts: [Context] = [], run = RunInfo() }

        // Task 154 persistence types and helpers (schemas checked by validate_runtime.py).
        static let afterCloseWindowSeconds = 0.5
        static let expectedIDs: [String] = ["linearLight", "encodedDomain"].flatMap { m in V3.scenarios.map { "\(m)/\($0)" } }
        struct Checkpoint: Encodable { var schema = "shared-playback-v3-checkpoint/1", runId = "", scope = Scope(), context = Context(), status = "" }
        struct IndexEntry: Encodable { var id = "", file = "", sha256 = "", status = "" }
        struct FailedEntry: Encodable { var id = "", error = "" }
        struct RunIndex: Encodable {
            var schema = "shared-playback-v3-run-index/1", runId = "", expected: [String] = [], persisted: [IndexEntry] = [], failed: [FailedEntry] = [], updatedUTC = ""
        }
        struct RunComplete: Encodable {
            var schema = "shared-playback-v3-run-complete/1", runId = "", indexSha256 = "", evidenceSha256 = "", contexts = 0, completedUTC = ""
        }
        enum PersistError: Error { case exists(String), create(String), link(String, Int32) }
        static func encode<E: Encodable>(_ v: E) throws -> Data {
            let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            enc.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
            return try enc.encode(v)
        }
        static func sha256Hex(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }
        /// New file only: write and fsync `<name>.tmp`, then hard-link it to the final name (fails if the name exists: never overwrites),
        /// then unlink the temporary. A crash leaves at most a `.tmp` file, which is never treated as a checkpoint. Directory entries are
        /// not fsynced, so survival of the last rename across power loss is not guaranteed.
        static func writeNew(_ data: Data, to url: URL) throws {
            let fm = FileManager.default, tmp = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".tmp")
            if fm.fileExists(atPath: url.path) || fm.fileExists(atPath: tmp.path) { throw PersistError.exists(url.lastPathComponent) }
            guard fm.createFile(atPath: tmp.path, contents: nil) else { throw PersistError.create(tmp.lastPathComponent) }
            let h = try FileHandle(forWritingTo: tmp)
            try h.write(contentsOf: data); try h.synchronize(); try h.close()
            guard link(tmp.path, url.path) == 0 else { throw PersistError.link(url.lastPathComponent, errno) }
            unlink(tmp.path)
        }
        /// The run index only: atomic replacement through a fsynced temporary file and rename(2).
        static func writeReplacing(_ data: Data, to url: URL) throws {
            let fm = FileManager.default, tmp = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".tmp")
            if fm.fileExists(atPath: tmp.path) { throw PersistError.exists(tmp.lastPathComponent) }
            guard fm.createFile(atPath: tmp.path, contents: nil) else { throw PersistError.create(tmp.lastPathComponent) }
            let h = try FileHandle(forWritingTo: tmp)
            try h.write(contentsOf: data); try h.synchronize(); try h.close()
            guard rename(tmp.path, url.path) == 0 else { throw PersistError.link(url.lastPathComponent, errno) }
        }
        /// "completed" only when the scenario steps ran without harness errors, timeouts or unmet triggers; otherwise "incomplete".
        static func scenarioStatus(_ c: Context) -> String {
            let flagged = c.status.contains { $0.contains("bound") || $0.contains("not reached") || $0.contains("timeout") || $0.contains("stopped") }
            return c.errors.isEmpty && !flagged ? "completed" : "incomplete"
        }

        /// Bounded, lock-protected recorder for ONE scenario. Records arriving after `close` (late callbacks) are counted, never stored.
        final class Rec: @unchecked Sendable {
            let scenario: String, renderContext: String, itemId: String
            private let lock = NSLock()
            private var tr = Trace(), next = 0, phase = "SETUP", closed = false, lastPollTicks: UInt64? = nil, maxGap: UInt64 = 0, endSeen = false
            private var ac = AfterClose(), finalTaken = false
            init(scenario: String, renderContext: String, itemId: String) {
                self.scenario = scenario; self.renderContext = renderContext; self.itemId = itemId
                tr.timebase = [V3.timebase.numer, V3.timebase.denom]
            }
            /// seq, host seconds and ticks are taken together inside the lock at the moment of observation (before any hashing).
            func reserve() -> Slot { lock.lock(); defer { lock.unlock() }; let s = next; next += 1; return (s, CACurrentMediaTime(), mach_absolute_time(), phase) }
            func setPhase(_ p: String) { lock.lock(); phase = p; lock.unlock() }
            func setLimit(_ name: String, _ seconds: Double) { lock.lock(); tr.timeLimitsSeconds[name] = seconds; lock.unlock() }
            func markEnd() { lock.lock(); endSeen = true; lock.unlock() }
            var endObserved: Bool { lock.lock(); defer { lock.unlock() }; return endSeen }
            func gapStart(_ ticks: UInt64) { lock.lock(); lastPollTicks = ticks; lock.unlock() }
            func gapStop() { lock.lock(); lastPollTicks = nil; lock.unlock() }
            func gapMark(_ ticks: UInt64) {
                lock.lock(); defer { lock.unlock() }
                if let l = lastPollTicks, ticks > l { maxGap = max(maxGap, ticks - l) }
                if lastPollTicks != nil { lastPollTicks = ticks }
            }
            /// Stores a record observed while recording was active (seq < closeSeq); counts a late callback (seq after closeSeq) by kind.
            private func append(_ seq: Int, _ kind: String, _ f: (inout Trace) -> Bool) {
                lock.lock(); defer { lock.unlock() }
                if finalTaken { return }                                   // after the final snapshot: outside the declared window, not reported
                if closed && seq > ac.closeSeq { ac.lateCallbackCount += 1; ac.lateByKind[kind, default: 0] += 1; return }
                if !f(&tr) { tr.dropped += 1; tr.truncated = true }
            }
            func event(_ kind: String, id: String? = nil, target: String? = nil, supersedes: String? = nil, finished: Bool? = nil, itemTime: CMTime? = nil,
                       rate: Float? = nil, timeControl: Int? = nil, note: String? = nil, slot: Slot? = nil) {
                let s = slot ?? reserve()
                var e = Event(seq: s.seq, t: s.t, ticks: s.ticks, kind: kind, scenario: scenario, phase: s.phase)
                e.id = id; e.target = target; e.supersedes = supersedes; e.finished = finished; e.timeControl = timeControl; e.note = note
                e.mainThread = Thread.isMainThread; e.itemId = itemId
                if let it = itemTime { if let v = V3.q(it) { e.itemTime = v } else { e.itemTimeRaw = "non-numeric flags \(it.flags.rawValue)" } }
                if let r = rate { e.rate = V3.rational(Double(r)) }
                append(s.seq, "event:\(kind)") { t in guard t.events.count < V3.recordCap else { return false }; t.events.append(e); return true }
            }
            /// One acquired buffer: identity, metadata, ROI and full-frame hash (canonical visible bytes, `hashes(full: true)`); the buffer is not retained.
            @discardableResult
            func acquisition(_ s: Slot, context: String, requested: CMTime, hasNew: Bool, returned: CMTime, itemNow: CMTime, _ pb: CVPixelBuffer) -> Double {
                let o = SharedPlaybackProofSelfTest.analyse(pb)
                let h = SharedPlaybackProofSelfTest.hashes(pb, full: true)
                var a = Acq(seq: s.seq, t: s.t, ticks: s.ticks, scenario: scenario, renderContext: renderContext, itemId: itemId, phase: s.phase, context: context)
                a.requested = V3.q(requested); a.returned = V3.q(returned); a.hasNew = hasNew; a.itemCurrentTime = V3.q(itemNow)
                a.sid = o.sid; a.frameCode = o.frameCode; a.format = o.format; a.width = CVPixelBufferGetWidth(pb); a.height = CVPixelBufferGetHeight(pb)
                a.attachments = o.attachments; a.roiHash = h.roi; a.fullHash = h.full; a.hashMs = h.ms; a.rois = o.rois
                (a.bufferAddress, a.ioSurfaceID) = SharedPlaybackProofSelfTest.bufferIdentity(pb)
                append(s.seq, "acquisition") { t in t.acquisitionCount += 1; guard t.acquisitions.count < V3.recordCap else { return false }; t.acquisitions.append(a); return true }
                return h.ms
            }
            func poll(_ s: Slot, requested: CMTime, hasNew: Bool, outcome: String, itemNow: CMTime) {
                var p = Poll(seq: s.seq, t: s.t, ticks: s.ticks, scenario: scenario, phase: s.phase)
                p.requested = V3.q(requested); p.hasNew = hasNew; p.outcome = outcome; p.itemCurrentTime = V3.q(itemNow)
                append(s.seq, "poll") { t in t.pollCount += 1; guard t.polls.count < V3.recordCap else { return false }; t.polls.append(p); return true }
            }
            /// Compositor output hook (compositor queue, after render, before finish). No hashing here, to keep the render path unperturbed.
            func render(_ time: CMTime, _ requestSequence: Int, _ pb: CVPixelBuffer) {
                let s = reserve()
                var r = Render(seq: s.seq, t: s.t, ticks: s.ticks, scenario: scenario, renderContext: renderContext)
                r.requestSequence = requestSequence; r.compositionTime = V3.q(time); r.ioSurfaceID = SharedPlaybackProofSelfTest.bufferIdentity(pb).1
                append(s.seq, "render") { t in guard t.renders.count < V3.recordCap else { return false }; t.renders.append(r); return true }
            }
            /// Phase 2: recording closed. Takes its own seq; records reserved later are late callbacks.
            func close() {
                lock.lock(); defer { lock.unlock() }
                guard !closed else { return }
                ac.closeSeq = next; next += 1; ac.closeT = CACurrentMediaTime(); ac.closeTicks = mach_absolute_time(); closed = true
            }
            /// Phase 3 completed: observers removed and the item detached from the player.
            func markObserversRemoved(_ teardown: String) {
                lock.lock(); defer { lock.unlock() }
                ac.observersRemoved = true; ac.observersRemovedSeq = next; next += 1; ac.teardown = teardown
            }
            /// Phase 5: final snapshot after the bounded window (phase 4). `previewFinished` is the compositor's finished count at this moment.
            func finalSnapshot(windowSeconds: Double, previewFinished: Int) -> Trace {
                lock.lock(); defer { lock.unlock() }
                if !closed { ac.closeSeq = next; next += 1; ac.closeT = CACurrentMediaTime(); ac.closeTicks = mach_absolute_time(); closed = true }
                ac.windowSeconds = windowSeconds
                ac.finalSnapshotSeq = next; next += 1; ac.finalSnapshotT = CACurrentMediaTime(); ac.finalSnapshotTicks = mach_absolute_time()
                ac.finalized = ac.observersRemoved
                finalTaken = true
                tr.maxPollGapTicks = maxGap
                if maxGap > 0 { tr.maxPollGap = "\(maxGap * V3.timebase.numer)/\(V3.timebase.denom * 1_000_000_000)" }
                tr.complete = tr.dropped == 0 && !tr.truncated
                // stored preview renders + renders that arrived late must account for every finished request
                tr.renderTraceComplete = tr.complete && tr.renders.filter { $0.adapter == "preview" }.count + ac.lateByKind["render", default: 0] == previewFinished
                tr.afterClose = ac
                return tr
            }
        }
        final class Flag: @unchecked Sendable {
            private let lock = NSLock(); private var d = false, o = false
            func set(_ ok: Bool) { lock.lock(); d = true; o = ok; lock.unlock() }
            var done: Bool { lock.lock(); defer { lock.unlock() }; return d }
            var ok: Bool { lock.lock(); defer { lock.unlock() }; return o }
        }
        /// Read-only references for the notification block (delivered on the main queue).
        final class Box: @unchecked Sendable {
            let item: AVPlayerItem, player: AVPlayer
            init(_ item: AVPlayerItem, _ player: AVPlayer) { self.item = item; self.player = player }
        }

        /// One scenario's player, item, output and recorder. Every command is recorded with the item time observed around it.
        @MainActor final class Session {
            let rec: Rec, item: AVPlayerItem, output: AVPlayerItemVideoOutput, player: AVPlayer, scenario: String
            var seekN = 0, lastState = "", forcedAfterEnd = false, rate0AfterEnd = false, errors: [String] = [], status: [String] = []
            var hashMs: [Double] = []
            private var tokens: [NSObjectProtocol] = []
            init(rec: Rec, item: AVPlayerItem, output: AVPlayerItemVideoOutput, player: AVPlayer, scenario: String) {
                self.rec = rec; self.item = item; self.output = output; self.player = player; self.scenario = scenario
            }
            /// Registers the authoritative end notification (and the failure notification) for THIS item only; removed in teardown.
            func observeEnd() {
                let r = rec, box = Box(item, player)
                tokens.append(NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { n in
                    let slot = r.reserve()                                   // notification delivery time (not the media completion instant)
                    let same = (n.object as AnyObject?) === box.item
                    MainActor.assumeIsolated {                               // queue: .main; AVPlayerItem/AVPlayer are main-actor types in this SDK
                        r.event("endOfItem", itemTime: box.item.currentTime(), rate: box.player.rate, timeControl: box.player.timeControlStatus.rawValue,
                                note: "AVPlayerItemDidPlayToEndTime delivered; object is the item under test: \(same); itemTime and rate read at delivery", slot: slot)
                    }
                    if same { r.markEnd() }
                })
                tokens.append(NotificationCenter.default.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { n in
                    r.event("info", note: "AVPlayerItemFailedToPlayToEndTime: \(n.userInfo.map { "\($0)" } ?? "no userInfo")")
                })
            }
            /// Observed state sample when rate/timeControl changed (or forced once after the end notification).
            func observeState(force: Bool = false) {
                let rate = player.rate, tc = player.timeControlStatus.rawValue, key = "\(rate) \(tc)"
                var f = force
                if rec.endObserved && !forcedAfterEnd { forcedAfterEnd = true; f = true }
                guard f || key != lastState else { return }
                lastState = key
                rec.event("observedState", itemTime: item.currentTime(), rate: rate, timeControl: tc)
                if rec.endObserved && rate == 0 { rate0AfterEnd = true }
            }
            var naturalCompletionObserved: Bool { rec.endObserved && rate0AfterEnd }
            func waitReady() async -> Bool {
                rec.setLimit("itemReady", 10)
                let by = CACurrentMediaTime() + 10
                while item.status == .unknown && CACurrentMediaTime() < by { try? await Task.sleep(nanoseconds: 20_000_000) }
                rec.event("info", note: "item status \(item.status.rawValue); actionAtItemEnd \(player.actionAtItemEnd.rawValue)")
                observeState(force: true)
                guard item.status == .readyToPlay else { errors.append("item not ready: status \(item.status.rawValue) \(item.error.map { "\($0)" } ?? "")"); return false }
                return true
            }
            func play(_ label: String) {
                rec.setPhase(label)
                let s = rec.reserve(), pos = item.currentTime()
                player.rate = 1
                rec.event("playCommand", itemTime: pos, rate: 1, note: "player.rate = 1; itemTime read immediately before the command", slot: s)
                rec.gapStart(s.ticks)
            }
            func pause(_ label: String) {
                rec.setPhase(label)
                let s = rec.reserve()
                player.pause()
                rec.event("pauseCommand", itemTime: item.currentTime(), note: "player.pause(); itemTime read immediately after the command", slot: s)
                rec.gapStop()
            }
            /// Zero-tolerance seek. The request (with the item time at request and any supersession intent) is recorded before the call.
            func requestSeek(_ k: Int, supersedes: String? = nil) -> (id: String, flag: Flag) {
                seekN += 1
                let id = "\(scenario)-seek\(seekN)", f = Flag(), r = rec
                rec.event("seekRequested", id: id, target: "\(k)/30", supersedes: supersedes, itemTime: item.currentTime(),
                          note: "zero tolerance; itemTime = item.currentTime() at request")
                player.seek(to: CMTime(value: CMTimeValue(k), timescale: 30), toleranceBefore: .zero, toleranceAfter: .zero) { ok in
                    r.event("seekCompleted", id: id, finished: ok); f.set(ok)
                }
                return (id, f)
            }
            func awaitSeek(_ f: Flag, bound: Double = 10) async -> Bool {
                rec.setLimit("seekCompletion", bound)
                let by = CACurrentMediaTime() + bound
                while !f.done && CACurrentMediaTime() < by { try? await Task.sleep(nanoseconds: 20_000_000) }
                if !f.done { rec.event("info", note: "seek completion not observed within \(bound) s"); status.append("seek completion timeout \(bound) s") }
                return f.done && f.ok
            }
            /// One video-output poll at the current host time. Returns whether a buffer was acquired and its on-grid frame (trigger use only).
            @discardableResult
            func pollOnce(context: String = "poll") -> (acquired: Bool, frame: Int?) {
                observeState()
                let s = rec.reserve(); rec.gapMark(s.ticks)
                let it = output.itemTime(forHostTime: s.t)
                let hasNew = output.hasNewPixelBuffer(forItemTime: it), now = item.currentTime()
                if hasNew {
                    var shown = CMTime.invalid
                    if let pb = output.copyPixelBuffer(forItemTime: it, itemTimeForDisplay: &shown) {
                        hashMs.append(rec.acquisition(s, context: context, requested: it, hasNew: true, returned: shown, itemNow: now, pb))
                        return (true, V3.frameIndex(shown))
                    }
                    rec.poll(s, requested: it, hasNew: true, outcome: "copyReturnedNil", itemNow: now); return (false, nil)
                }
                rec.poll(s, requested: it, hasNew: false, outcome: "noNewBuffer", itemNow: now); return (false, nil)
            }
            /// Polls about every 4 ms until `stop` is true or `bound` seconds pass. `planned` marks a fixed-duration observation (not a timeout).
            func loop(_ label: String, bound: Double, planned: Bool = false, stop: (Bool, Int?) -> Bool) async {
                rec.setLimit(label, bound)
                let t0 = CACurrentMediaTime()
                while CACurrentMediaTime() - t0 < bound {
                    let (acquired, k) = pollOnce(context: label)
                    if stop(acquired, k) { return }
                    try? await Task.sleep(nanoseconds: 4_000_000)
                }
                if !planned { rec.event("info", note: "\(label): bound \(bound) s reached"); status.append("\(label): bound \(bound) s reached") }
            }
            /// Paused-seek target acquisition (bounded). Pre-target buffers are recorded as acquisitions; the wait end is recorded either way.
            func pausedTarget(_ k: Int, bound: Double = 5) async -> (CVPixelBuffer, CMTime)? {
                rec.setPhase("PAUSED_TARGET_\(k)"); rec.setLimit("pausedTarget", bound)
                let want = CMTime(value: CMTimeValue(k), timescale: 30), by = CACurrentMediaTime() + bound
                var attempts = 0
                while CACurrentMediaTime() < by {
                    attempts += 1
                    observeState()
                    let s = rec.reserve()
                    let hasNew = output.hasNewPixelBuffer(forItemTime: want)
                    let now = item.currentTime()
                    let tried = hasNew || attempts % 10 == 1
                    var shown = CMTime.invalid
                    if tried, let pb = output.copyPixelBuffer(forItemTime: want, itemTimeForDisplay: &shown) {
                        hashMs.append(rec.acquisition(s, context: "pausedTarget \(k)/30 attempt \(attempts)", requested: want, hasNew: hasNew, returned: shown, itemNow: now, pb))
                        if V3.frameIndex(shown) == k {
                            rec.event("pausedTargetWaitEnd", target: "\(k)/30", note: "target acquired after \(attempts) attempts")
                            return (pb, shown)
                        }
                    } else {
                        rec.poll(s, requested: want, hasNew: hasNew, outcome: tried ? "copyReturnedNil" : "noNewBuffer", itemNow: now)
                    }
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                rec.event("pausedTargetWaitEnd", target: "\(k)/30", note: "bound \(bound) s reached without the target")
                status.append("paused target \(k): bound \(bound) s reached")
                return nil
            }
            /// Phase 1 end: a still-playing player is paused while recording is active (the command is recorded as observed).
            func stopIfPlaying() {
                if player.rate != 0 { pause("TEARDOWN") } else { rec.setPhase("TEARDOWN") }
            }
            /// Phase 3 (recording already closed): observers removed and the item detached. Callbacks caused by this teardown are late callbacks.
            func removeObserversAndItem() {
                for t in tokens { NotificationCenter.default.removeObserver(t) }
                let n = tokens.count
                tokens = []
                player.replaceCurrentItem(with: nil)
                rec.markObserversRemoved("\(n) notification observers removed; player.replaceCurrentItem(with: nil)")
            }
        }
    }

    @MainActor static func runV3(folder: URL) async {
        var ev = V3.Evidence(); let iso = ISO8601DateFormatter(); ev.run.startedUTC = iso.string(from: Date())
        ev.run.overlay = "\(SharedFrameProofSelfTest.overlay)"; ev.run.appBinarySHA256 = FullPreviewParitySelfTest.appBinaryHash()
        ev.run.runId = UUID().uuidString
        do { try await executeV3(folder: folder, evidence: &ev) } catch { ev.run.setup.append("execution stopped: \(error)") }
        ev.run.finishedUTC = iso.string(from: Date())
        // Aggregate (compatibility) and, only when every scenario checkpoint and the aggregate persisted, the finalization marker.
        let aggURL = folder.appendingPathComponent("shared-playback-v3-evidence.json")
        do {
            let agg = try V3.encode(ev)
            try V3.writeNew(agg, to: aggURL)
            if !ev.run.persistenceFailed && ev.run.checkpointsPersisted == V3.expectedIDs.count && ev.contexts.count == V3.expectedIDs.count {
                var mk = V3.RunComplete(); mk.runId = ev.run.runId; mk.indexSha256 = ev.run.lastIndexSha256; mk.evidenceSha256 = V3.sha256Hex(agg)
                mk.contexts = ev.contexts.count; mk.completedUTC = iso.string(from: Date())
                try V3.writeNew(V3.encode(mk), to: folder.appendingPathComponent("run-complete.json"))
            }
        } catch {
            FullPreviewParitySelfTest.write(["writeError": "\(error)", "runId": ev.run.runId], folder.appendingPathComponent("shared-playback-v3-evidence.error.json"))
        }
        FullPreviewParitySelfTest.finish()
    }

    @MainActor static func executeV3(folder: URL, evidence ev: inout V3.Evidence) async throws {
        let src = folder.appendingPathComponent("sources/SD709.mp4"), out = folder.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        ev.run.sourceSHA256 = FullPreviewParityIO.sha256(src)
        let a = try await MediaProbe.inspect(src), id = FullPreviewParityScenes.id
        var t = try Timeline().registering(a)
        for (n, start) in [0, 30, 60].enumerated() { t = try t.placing(media: a.id, at: start, videoLane: Lane.videoID, audioLane: nil, clipID: id(n + 1)) }
        guard t.durationFrames == 90, t.clips.count == 3, t.clips.allSatisfy({ $0.sourceIn == 0 && $0.length == 30 }), t.subtitles.isEmpty, t.spectra.isEmpty else {
            throw PreviewOutputParityL1.L1Error.setup("playback timeline differs: \(t.durationFrames) frames, clips \(t.clips.map { "\($0.start)/\($0.sourceIn)/\($0.length)" })")
        }
        ev.run.timeline = "SD709 x3 at 0/30/60, sourceIn 0, length 30 each, 90 frames, identity transform"
        let plan = try await CompositionPlanner.plan(t, media: [a.id: a], settings: .m1)
        // Task 154: per-scenario checkpoints, each persisted (temporary file + link, never overwritten) before the next scenario starts.
        let ckDir = folder.appendingPathComponent("checkpoints")
        try FileManager.default.createDirectory(at: ckDir, withIntermediateDirectories: false)
        var index = V3.RunIndex(); index.runId = ev.run.runId; index.expected = V3.expectedIDs
        let indexURL = folder.appendingPathComponent("run-index.json")
        func saveIndex() throws {
            index.updatedUTC = ISO8601DateFormatter().string(from: Date())
            let data = try V3.encode(index)
            try V3.writeReplacing(data, to: indexURL)
            ev.run.lastIndexSha256 = V3.sha256Hex(data)
        }
        try saveIndex()
        modes: for mode in [FrameOverlayMode.linearLight, .encodedDomain] {
            let snap = try RenderSnapshot(id: "proof152-\(mode.rawValue)", mode: mode, overlay: SharedFrameProofSelfTest.overlay)
            let rLog = SourceNormalizationLog()
            rLog.setSourceInspector { PreviewOutputParityL1.inspectFixtureSource($0, $1) }
            let rp = try await plan.replacingVideoCompositionWithSourceNormalizer(diagnostics: rLog, snapshot: snap)
            for scen in V3.scenarios {      // sequential; no concurrency, no retries
                let ctx = await runScenarioV3(scen, mode: mode, plan: plan, snap: snap, rp: rp, out: out)
                ev.contexts.append(ctx)
                let name = ctx.id.replacingOccurrences(of: "/", with: "-") + ".json"
                var ck = V3.Checkpoint(); ck.runId = ev.run.runId; ck.context = ctx; ck.status = V3.scenarioStatus(ctx)
                do {
                    let data = try V3.encode(ck)
                    try V3.writeNew(data, to: ckDir.appendingPathComponent(name))
                    var e = V3.IndexEntry(); e.id = ctx.id; e.file = name; e.sha256 = V3.sha256Hex(data); e.status = ck.status
                    index.persisted.append(e)
                    try saveIndex()
                    ev.run.checkpointsPersisted += 1
                } catch {
                    // keep the completed checkpoints; record the failure; stop instead of continuing with false completeness
                    var f = V3.FailedEntry(); f.id = ctx.id; f.error = "\(error)"; index.failed.append(f)
                    try? saveIndex()
                    ev.run.persistenceFailed = true
                    ev.run.setup.append("checkpoint persistence failed for \(ctx.id): \(error); run stopped before the next scenario")
                    break modes
                }
            }
            ev.run.notes.append("\(mode.rawValue) reader compositor: finished \(rLog.snapshot.finished) failed \(rLog.snapshot.failed) errors \(rLog.snapshot.errors.count)")
        }
        ev.run.sourceSHA256After = FullPreviewParityIO.sha256(src)
        ev.run.notes.append("Video-output observation only (AVPlayerItemVideoOutput); not physical display presentation. No window, no Core Animation overlay, no encode.")
        ev.run.notes.append("Reader samples and S07 Reader frames are produced after each scenario's timed playback, from the separate Reader composition; never from Preview output.")
    }

    @MainActor static func runScenarioV3(_ scen: String, mode: FrameOverlayMode, plan: PlannedComposition, snap: RenderSnapshot, rp: PlannedComposition, out: URL) async -> V3.Context {
        var c = V3.Context(); c.id = "\(mode.rawValue)/\(scen)"; c.mode = mode.rawValue; c.scenario = scen; c.renderContext = snap.id; c.requirements = .of(scen)
        let log = SourceNormalizationLog()
        log.setSourceInspector { PreviewOutputParityL1.inspectFixtureSource($0, $1) }
        let rec = V3.Rec(scenario: scen, renderContext: snap.id, itemId: "\(c.id)/item")
        log.setOutputInspector { t, seq, pb in rec.render(t, seq, pb); return nil }
        let t0 = CACurrentMediaTime()
        var hashMs: [Double] = []
        do {
            let pp = try await plan.replacingVideoCompositionWithSourceNormalizer(diagnostics: log, snapshot: snap)
            let item = AVPlayerItem(asset: pp.composition); item.videoComposition = pp.videoComposition
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(output)
            let player = AVPlayer(playerItem: item); player.isMuted = true; player.actionAtItemEnd = .pause
            let s = V3.Session(rec: rec, item: item, output: output, player: player, scenario: scen)
            s.observeEnd()
            if await s.waitReady() {
                c.seekParity = await scenarioStepsV3(scen, s, mode: mode.rawValue, out: out)
            }
            // after-close lifecycle (task 154): 1 active -> 2 close -> 3 observers/item torn down -> 4 bounded window -> 5 final snapshot
            s.stopIfPlaying()
            rec.close()
            s.removeObserversAndItem()
            c.errors += s.errors; c.status += s.status; hashMs = s.hashMs
        } catch { c.errors.append("scenario setup error: \(error)") }
        try? await Task.sleep(nanoseconds: UInt64(V3.afterCloseWindowSeconds * 1_000_000_000))   // phase 4: outside any acquisition loop
        let lg = log.snapshot
        c.compositor = ["preview": ["finished": lg.finished, "cancelled": lg.cancelled, "failed": lg.failed, "renderedRecords": lg.frames.count]]
        c.errors += lg.errors.map { "preview: \($0)" }
        c.trace = rec.finalSnapshot(windowSeconds: V3.afterCloseWindowSeconds, previewFinished: lg.finished)
        // Reader evidence, outside timed playback and from the separate Reader composition (never from the candidate Preview output).
        if scen == "S01" {
            for k in V3.parityPlan { let sample = await readerSampleV3(k, rp); c.readerSamples.append(sample) }
        }
        if scen == "S07" {
            for i in c.seekParity.indices {
                guard let k = SharedPlaybackProofSelfTest.seekFrames.first(where: { "\($0)/30" == c.seekParity[i].target }) else { continue }
                let (rc, ro) = await readerFrame(k, rp, mode: mode.rawValue, out: out)
                c.seekParity[i].reader = (ro == nil || rc.file == nil) ? nil : V3.ParitySide(returned: rc.returnedTime, sha256: rc.sha256, file: rc.file, obs: ro)
            }
        }
        c.wallSeconds = CACurrentMediaTime() - t0
        c.hashMsMax = hashMs.max() ?? 0; c.hashMsMean = hashMs.isEmpty ? 0 : hashMs.reduce(0, +) / Double(hashMs.count)
        c.status.insert(c.errors.isEmpty ? "scenario steps finished" : "scenario stopped with errors", at: 0)
        return c
    }

    /// Scenario steps (contract §12.8). Triggers use observed acquisitions; wall-clock bounds only stop waiting and never stand in for state.
    @MainActor static func scenarioStepsV3(_ scen: String, _ s: V3.Session, mode: String, out: URL) async -> [V3.SeekParity] {
        func seekAndWait(_ k: Int) async -> Bool {
            let ok = await s.awaitSeek(s.requestSeek(k).flag)
            if !ok { s.status.append("scenario steps stopped: seek to \(k)/30 not completed successfully") }
            return ok
        }
        switch scen {
        case "S01":   // full playback to natural completion, END_HOLD 0.5 s, restart after completion
            s.rec.setPhase("SEEK0"); guard await seekAndWait(0) else { return [] }
            s.play("PLAY")
            await s.loop("PLAY to natural completion", bound: 6) { _, _ in s.naturalCompletionObserved }
            s.rec.setPhase("END_HOLD")
            await s.loop("END_HOLD polling", bound: 0.5, planned: true) { _, _ in false }
            s.rec.setPhase("RESTART_SEEK0"); guard await seekAndWait(0) else { return [] }
            s.play("RESTART_PLAY")
            await s.loop("RESTART until frame >= 15", bound: 2) { _, k in (k ?? -1) >= 15 }
            s.pause("RESTART_PAUSED")
        case "S02":   // pause near frame 40 (actual position recorded), resume, natural completion
            s.rec.setPhase("SEEK0"); guard await seekAndWait(0) else { return [] }
            s.play("PLAY")
            await s.loop("PLAY until frame >= 40", bound: 4) { _, k in (k ?? -1) >= 40 }
            s.pause("PAUSED")
            await s.loop("PAUSED observation", bound: 0.3, planned: true) { _, _ in false }
            s.play("RESUME")
            await s.loop("RESUME to natural completion", bound: 6) { _, _ in s.naturalCompletionObserved }
        case "S03":   // paused seek to 10 with target acquisition, then play
            s.rec.setPhase("SEEK10"); guard await seekAndWait(10) else { return [] }
            _ = await s.pausedTarget(10)
            s.play("PLAY")
            await s.loop("PLAY to natural completion", bound: 6) { _, _ in s.naturalCompletionObserved }
        case "S04":   // rapid transitions: play, pause after two distinct frames, seek 5, play, pause, play
            s.rec.setPhase("SEEK0"); guard await seekAndWait(0) else { return [] }
            s.play("PLAY_1")
            var seen1 = Set<Int>()
            await s.loop("PLAY_1 two distinct frames", bound: 1) { _, k in if let k { seen1.insert(k) }; return seen1.count >= 2 }
            s.pause("PAUSED_1")
            s.rec.setPhase("SEEK5"); guard await seekAndWait(5) else { return [] }
            _ = await s.pausedTarget(5)
            s.play("PLAY_2")
            var seen2 = Set<Int>()
            await s.loop("PLAY_2 two distinct frames", bound: 1) { _, k in if let k { seen2.insert(k) }; return seen2.count >= 2 }
            s.pause("PAUSED_2")
            s.play("PLAY_3")
            await s.loop("PLAY_3 to natural completion", bound: 6) { _, _ in s.naturalCompletionObserved }
        case "S05":   // intentional supersession, declared before either outcome is observed; the actual outcome is recorded, not forced
            s.rec.setPhase("SUPERSESSION")
            s.rec.event("info", note: "supersession intent: seek \(scen)-seek1 (20/30) will be superseded by \(scen)-seek2 (40/30), issued immediately")
            let first = s.requestSeek(20)
            let second = s.requestSeek(40, supersedes: first.id)
            _ = await s.awaitSeek(first.flag); _ = await s.awaitSeek(second.flag)
            _ = await s.pausedTarget(40)
        case "S06":   // backward seek while playing, only after an acquisition beyond frame 30 was observed
            s.rec.setPhase("SEEK0"); guard await seekAndWait(0) else { return [] }
            s.play("PLAY")
            var reached = false
            await s.loop("PLAY until frame >= 30", bound: 4) { _, k in reached = (k ?? -1) >= 30; return reached }
            if reached {
                s.rec.setPhase("SEEK20_WHILE_PLAYING")
                _ = s.requestSeek(20)            // polling continues while the seek is pending; direction is judged offline from itemTime
                await s.loop("PLAY after backward seek to natural completion", bound: 6) { _, _ in s.naturalCompletionObserved }
            } else {
                s.rec.event("info", note: "backward seek not issued: no acquisition at or beyond frame 30 within the bound")
                s.status.append("backward seek precondition not reached")
            }
        default:      // S07: existing paused-seek comparisons with Preview dumps (Reader dumps are added after teardown)
            var parity: [V3.SeekParity] = []
            for k in SharedPlaybackProofSelfTest.seekFrames {
                var sp = V3.SeekParity(); sp.target = "\(k)/30"
                s.rec.setPhase("SEEK\(k)")
                if await seekAndWait(k), let hit = await s.pausedTarget(k) {
                    let (pb, shown) = hit
                    var cap = SharedFrameProofSelfTest.Capture(); cap.adapter = "preview"; cap.mode = mode; cap.requestedTime = "\(k)/30"
                    SharedFrameProofSelfTest.record(pb, into: &cap, file: out.appendingPathComponent("preview-\(mode)-S07-f\(k).nv12"))
                    var o = analyse(pb); o.time = V3.q(shown) ?? ""
                    sp.preview = cap.file == nil ? nil : V3.ParitySide(returned: V3.q(shown), sha256: cap.sha256, file: cap.file, obs: o)
                }
                parity.append(sp)
            }
            return parity
        }
        return []
    }

    /// Reader reference hash for one timeline frame (same canonical visible-byte definition as Preview `hashes(full: true)`); no dump file.
    static func readerSampleV3(_ k: Int, _ p: PlannedComposition) async -> V3.ReaderSample {
        var r = V3.ReaderSample(); r.frame = k
        do {
            let reader = try AVAssetReader(asset: p.composition)
            let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video),
                                                           videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            vOut.videoComposition = p.videoComposition; vOut.alwaysCopiesSampleData = true
            reader.timeRange = CMTimeRange(start: CMTime(value: CMTimeValue(k), timescale: 30), duration: CMTime(value: 1, timescale: 30))
            reader.add(vOut)
            guard reader.startReading() else { r.missing.append("startReading failed"); return r }
            while let sb = vOut.copyNextSampleBuffer() {
                let t = CMSampleBufferGetPresentationTimeStamp(sb); r.returned = V3.q(t)
                if V3.frameIndex(t) == k, let pb = CMSampleBufferGetImageBuffer(sb) {
                    let h = hashes(pb, full: true); r.sha256 = h.full; r.hashMs = h.ms
                    var o = analyse(pb); o.time = r.returned ?? ""; r.obs = o
                    reader.cancelReading(); return r
                }
            }
            reader.cancelReading(); r.missing.append("no reader sample at exactly \(k)/30 (last \(r.returned ?? "none"))")
        } catch { r.missing.append("reader error: \(error)") }
        if r.sha256 == nil { r.returned = nil }
        return r
    }

    // MARK: in-app frame analysis (read-only)
    nonisolated static func analyse(_ pb: CVPixelBuffer) -> FrameObs {
        var o = FrameObs()
        let fmt = CVPixelBufferGetPixelFormatType(pb)
        o.format = String(format: "%c%c%c%c", (fmt >> 24) & 0xff, (fmt >> 16) & 0xff, (fmt >> 8) & 0xff, fmt & 0xff)
        func tag(_ k: CFString) -> String { var m = CVAttachmentMode.shouldPropagate; return (CVBufferCopyAttachment(pb, k, &m) as? String) ?? "nil" }
        o.attachments = "\(tag(kCVImageBufferColorPrimariesKey))/\(tag(kCVImageBufferTransferFunctionKey))/\(tag(kCVImageBufferYCbCrMatrixKey))"
        guard fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, CVPixelBufferGetWidth(pb) == 1920, CVPixelBufferGetHeight(pb) == 1080,
              CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { return o }
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let y = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self),
              let c = CVPixelBufferGetBaseAddressOfPlane(pb, 1)?.assumingMemoryBound(to: UInt8.self) else { return o }
        let ypr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0), cpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
        func bit(_ r: (Int, Int, Int, Int)) -> Int {
            var s = 0, n = 0
            for row in r.1..<r.3 { for col in r.0..<r.2 { s += Int(y[row * ypr + col]); n += 1 } }
            return Double(s) / Double(n) > 125.5 ? 1 : 0
        }
        o.sid = sidCells.reduce(0) { ($0 << 1) | bit($1) }; o.frameCode = frameCells.reduce(0) { ($0 << 1) | bit($1) }
        for (name, x0, y0, x1, y1) in rois {
            var r = ROI(), ys: [Int] = [], cbs: [Int] = [], crs: [Int] = []
            for row in y0..<y1 { for col in x0..<x1 { ys.append(Int(y[row * ypr + col])) } }
            for row in (y0 / 2)..<(y1 / 2) { for col in (x0 / 2)..<(x1 / 2) { cbs.append(Int(c[row * cpr + 2 * col])); crs.append(Int(c[row * cpr + 2 * col + 1])) } }
            r.yMean = Double(ys.reduce(0, +)) / Double(ys.count); r.yMin = ys.min() ?? -1; r.yMax = ys.max() ?? -1
            r.cbMean = Double(cbs.reduce(0, +)) / Double(cbs.count); r.cbMin = cbs.min() ?? -1; r.cbMax = cbs.max() ?? -1
            r.crMean = Double(crs.reduce(0, +)) / Double(crs.count); r.crMin = crs.min() ?? -1; r.crMax = crs.max() ?? -1
            o.rois[name] = r
        }
        return o
    }
    nonisolated static func residentMiB() -> Double {
        var info = mach_task_basic_info(), count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count) } }
        return kr == KERN_SUCCESS ? Double(info.resident_size) / 1048576 : -1
    }
}
#endif
