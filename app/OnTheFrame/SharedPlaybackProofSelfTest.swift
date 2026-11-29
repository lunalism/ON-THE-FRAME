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

    @MainActor static func run(folder: URL) async {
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
