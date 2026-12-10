#if DEBUG
import AppKit
import AVFoundation
import Darwin
@testable import OnTheFrameEngine

/// Task 258 (owner approval 2026-12-10, G/E/F): application-level DEBUG measurements and the owner verification project.
/// Launch: `open -n -a OnTheFrame.app <folder> --args -OTFT258 [-OTFProductionPreviewP1] -OTFLayoutSuite <suite>` (DEBUG only, explicit argument).
/// The job is `<folder>/job-t258.json`: {"mode": "perf"|"memory"|"seek"|"owner"|"r3" (Task 259), "label": …, "durations": [10, 60], "runs": 3, "workloads": ["w1","w2","w3"]}.
/// Sources (read only, copies): `<folder>/sources/v<s>.mp4`, `a<s>.wav` (Task 257 generated fixtures). Exports use the existing DEBUG-only
/// internal entry `ExportService.exportSpectrumTimeline` (product compositor + writer overlay); public Spectrum Export stays blocked.
/// Results: `<folder>/results-t258.jsonl`, outputs under `<folder>/out/<label>/` (never overwritten). The app quits when done, except "owner".
@MainActor
enum T258SelfTest {
    static let limits = SpectrumTimelineExportLimits(stepTimeout: 30, jobTimeout: 3600, frameMemoryBudgetBytes: 128 << 20)   // = Task 257 harness
    static var folder = URL(fileURLWithPath: "/")
    nonisolated static let recordLock = NSLock()
    nonisolated static func record(_ folder: URL, _ kind: String, _ fields: [String: Any]) {
        var f = fields; f["kind"] = kind; f["optimized(!debugAssertConfiguration)"] = !_isDebugAssertConfiguration()
        recordLock.lock(); defer { recordLock.unlock() }
        let url = folder.appendingPathComponent("results-t258.jsonl")
        guard let d = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) else { return }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); h.write(Data([10])); try? h.close() }
    }
    static func run(folder: URL) async {
        Self.folder = folder
        let job = (try? JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("job-t258.json")))) as? [String: Any] ?? [:]
        let mode = job["mode"] as? String ?? "", label = job["label"] as? String ?? "t258"
        // Task 260 (D-087 evaluation): the product export activity is on unless the DEBUG-only control argument is given.
        ExportActivity.debugDisabled = ProcessInfo.processInfo.arguments.contains("-OTFDisableExportActivity")
        record(folder, "start", ["mode": mode, "label": label, "pid": Int(getpid()), "footprintMiB": footprintMiB(),
                                 "args": ProcessInfo.processInfo.arguments.dropFirst().joined(separator: " "),
                                 "exportActivity": ExportActivity.debugDisabled ? "disabled(-OTFDisableExportActivity)" : "product(userInitiatedAllowingIdleSystemSleep)",
                                 "exportActivityOptionsRaw": ExportActivity.options.rawValue, "appActiveAtStart": NSApp.isActive, "appHiddenAtStart": NSApp.isHidden])
        do {
            switch mode {
            case "perf":
                try await perf(label: label, durations: job["durations"] as? [Int] ?? [10], runs: job["runs"] as? Int ?? 3, names: job["workloads"] as? [String] ?? ["w1", "w2", "w3"])
            case "memory": try await memory(label: label)
            case "seek": try await seek(label: label)
            case "owner": try await owner(label: label); return
            case "r3": try await r3(label: label)
            default: record(folder, "error", ["reason": "unknown mode \(mode)"])
            }
        } catch { record(folder, "error", ["error": "\(error)"]) }
        record(folder, "done", ["mode": mode, "label": label, "footprintMiB": footprintMiB(), "exportActivity": ExportActivity.snapshot.summary,
                                "appActiveAtEnd": NSApp.isActive, "appHiddenAtEnd": NSApp.isHidden])
        NSApp.terminate(nil)
    }

    // MARK: measurement helpers (same definitions as the Task 257 harness)

    nonisolated static func footprintMiB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return kr == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
    }
    final class PeakSampler: @unchecked Sendable {
        private let lock = NSLock(); private var peak = 0.0; private var timer: DispatchSourceTimer?
        func start() {
            lock.lock(); peak = T258SelfTest.footprintMiB(); lock.unlock()
            let t = DispatchSource.makeTimerSource(queue: .global()); t.schedule(deadline: .now(), repeating: .milliseconds(100))
            t.setEventHandler { [weak self] in guard let self else { return }; let v = T258SelfTest.footprintMiB(); self.lock.lock(); if v > self.peak { self.peak = v }; self.lock.unlock() }
            timer = t; t.resume()
        }
        func stop() -> Double { timer?.cancel(); timer = nil; lock.lock(); defer { lock.unlock() }; return max(peak, T258SelfTest.footprintMiB()) }
    }
    final class Box: @unchecked Sendable { let l = NSLock(); var ns: [UInt64] = []
        func add(_ v: UInt64) { l.lock(); ns.append(v); l.unlock() }
        func take() -> [Double] { l.lock(); defer { ns = []; l.unlock() }; return ns.map { Double($0) / 1e6 } } }
    final class ProfileBox: @unchecked Sendable { let l = NSLock(); var p: SpectrumExportProfile?
        func set(_ v: SpectrumExportProfile) { l.lock(); p = v; l.unlock() }
        func get() -> SpectrumExportProfile? { l.lock(); defer { l.unlock() }; return p } }
    nonisolated static func stats(_ xs: [Double]) -> [String: Double] {
        guard !xs.isEmpty else { return [:] }
        let s = xs.sorted(); func q(_ p: Double) -> Double { s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))] }
        return ["n": Double(s.count), "median": q(0.5), "p95": q(0.95), "max": s.last!, "min": s.first!, "mean": s.reduce(0, +) / Double(s.count)]
    }
    static func fresh(_ rel: String) throws -> URL {
        let u = folder.appendingPathComponent("out").appendingPathComponent(rel)
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: u.path) { throw NSError(domain: "t258", code: 1, userInfo: [NSLocalizedDescriptionKey: "exists: \(rel)"]) }
        return u
    }
    nonisolated static func frameCount(_ url: URL) async throws -> (Int, Double) {
        let a = AVURLAsset(url: url)
        guard let tr = try await a.loadTracks(withMediaType: .video).first else { return (0, 0) }
        let r = try AVAssetReader(asset: a), o = AVAssetReaderTrackOutput(track: tr, outputSettings: nil); r.add(o)
        guard r.startReading() else { return (0, 0) }
        var n = 0
        while let sb = o.copyNextSampleBuffer() { if CMSampleBufferGetNumSamples(sb) > 0 { n += CMSampleBufferGetNumSamples(sb) } }
        return (n, try await a.load(.duration).seconds)
    }

    // MARK: workloads (identical to the Task 257 harness)

    static func style() -> SpectrumItemStyle {
        var s = SpectrumItemStyle.provisionalDefault
        s.mode = .digital; s.maxHeightMilli = 200_000; s.thicknessMilli = 16_000; s.red = 255; s.green = 255; s.blue = 0
        return s
    }
    static func spectrumOn(_ t0: Timeline, _ tone: MediaAsset, at: Int = 0) throws -> Timeline {
        let a9 = UUID(), clip = UUID(), sp = UUID()
        var t = try t0.registering(tone).addingLane(.audio, name: "AS", id: a9).placing(media: tone.id, at: at, videoLane: nil, audioLane: a9, clipID: clip)
        guard let key = t.clip(clip)?.lineageKey else { throw NSError(domain: "t258", code: 7) }
        t = try t.addingLane(.spectrum, name: "SP", id: sp, outward: true).addingSpectrum(lane: sp, at: 0, length: t.durationFrames, sourceKey: key, style: style())
        return t
    }
    static func layers3(_ v: MediaAsset) throws -> Timeline {
        let l2 = UUID(), l3 = UUID()
        var ml = try Timeline().registering(v).inserting(media: v.id)
        ml = try ml.addingLane(.video, name: "2", id: l2, outward: true).addingLane(.video, name: "3", id: l3, outward: true)
        ml = try ml.placing(media: v.id, at: 0, videoLane: l2, audioLane: nil).placing(media: v.id, at: 0, videoLane: l3, audioLane: nil)
        ml = try ml.settingTransform(clip: ml.clips(inLane: l2)[0].id, ClipTransform(scale: 0.5, x: -400, y: 200))
        ml = try ml.settingTransform(clip: ml.clips(inLane: l3)[0].id, ClipTransform(scale: 0.3, x: 600, y: -300))
        return ml
    }
    static func withSubtitles(_ t: Timeline, every: Int, length: Int) throws -> Timeline {
        let s1 = UUID(); var r = try t.addingLane(.subtitle, name: "자막", id: s1, outward: true)
        var k = 10, i = 0
        while k + length <= t.durationFrames { r = try r.addingSubtitle(lane: s1, at: k, length: length, text: "T258 성능 자막 \(i)"); k += every; i += 1 }
        return r
    }
    static func sources(_ s: Int) async throws -> (MediaAsset, MediaAsset) {
        let d = folder.appendingPathComponent("sources")
        return (try await MediaProbe.inspect(d.appendingPathComponent("v\(s).mp4")), try await MediaProbe.inspect(d.appendingPathComponent("a\(s).wav")))
    }
    static func workload(_ n: String, _ v: MediaAsset, _ tone: MediaAsset) throws -> (String, Timeline) {
        switch n {
        case "w1": return ("w1-video1Spectrum", try spectrumOn(try Timeline().registering(v).inserting(media: v.id), tone))
        case "w2": return ("w2-layers3Spectrum", try spectrumOn(try layers3(v), tone))
        default: return ("w3-layers3SpectrumSubtitle", try spectrumOn(try withSubtitles(try layers3(v), every: 120, length: 60), tone))
        }
    }
    static func export(_ t: Timeline, _ assets: [MediaAsset], _ out: URL, renderBox: Box?) async -> (ExportOutcome, Double, [String], Double) {
        let media = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let box = ProfileBox(), sampler = PeakSampler()
        if let renderBox { var hk = ProductFrameCompositor.TestHooks(); hk.renderNanos = { renderBox.add($0) }; ProductFrameCompositor.testHooks = hk }
        else { ProductFrameCompositor.testHooks = .init() }
        sampler.start()
        let e0 = DispatchTime.now().uptimeNanoseconds
        let o = await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(out), limits: limits, profile: { box.set($0) })
        let secs = Double(DispatchTime.now().uptimeNanoseconds - e0) / 1e9
        let peak = sampler.stop()
        ProductFrameCompositor.testHooks = .init()
        return (o, secs, box.get()?.lines() ?? [], peak)
    }

    // MARK: perf (D-078 throughput, D-067 render)

    static func perf(label: String, durations: [Int], runs: Int, names: [String]) async throws {
        for s in durations {
            let (v, tone) = try await sources(s)
            for n in names {
                let (name, t) = try workload(n, v, tone)
                let box = Box()
                var walls: [Double] = [], frames: [Int] = [], outcomes: [String] = [], peaks: [Double] = [], profiles: [[String]] = [], render: [[String: Double]] = []
                for run in 0..<runs {
                    let out = try fresh("\(label)/\(name)-\(s)s-run\(run).mp4")
                    let (o, secs, prof, peak) = await export(t, [v, tone], out, renderBox: box)
                    let (fc, _) = (try? await frameCount(out)) ?? (-1, -1)
                    walls.append(secs); frames.append(fc); outcomes.append("\(o)"); peaks.append(peak); profiles.append(prof); render.append(stats(box.take()))
                }
                let seconds = Double(t.durationFrames) / 30
                record(folder, "perf.case", ["label": label, "case": name, "seconds": seconds, "expectedFrames": t.durationFrames, "wallSeconds": walls,
                                             "throughputX": walls.map { seconds / $0 }, "decodedFrames": frames, "outcomes": outcomes, "peakFootprintMiB": peaks,
                                             "renderMs": render, "profiles": profiles, "exportActivityAfterCase": ExportActivity.snapshot.summary,
                                             "appActive": NSApp.isActive, "appHidden": NSApp.isHidden, "occlusionVisible": NSApp.occlusionState.contains(.visible)])
            }
        }
    }

    // MARK: memory (D-080 procedure, defined before measurement)

    static func quiescentFootprint() async -> (Double, [Double]) {
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        var xs: [Double] = []
        for _ in 0..<5 { xs.append(footprintMiB()); try? await Task.sleep(nanoseconds: 200_000_000) }
        return (xs.sorted()[2], xs)
    }
    static func memory(label: String) async throws {
        let cold = footprintMiB()
        let (v, tone) = try await sources(10)
        let (_, t) = try workload("w1", v, tone)
        let media = Dictionary([v, tone].map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func cancelled(_ rel: String) async throws -> (ExportOutcome, Bool, Double) {
            let out = try fresh(rel), sampler = PeakSampler(); sampler.start()
            let task = Task { await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(out), limits: limits) }
            try await Task.sleep(nanoseconds: 300_000_000); task.cancel()
            let o = await task.value
            return (o, FileManager.default.fileExists(atPath: out.path), sampler.stop())
        }
        // warm-up (fixed): complete, cancelled, complete — not counted as a cycle
        var warm: [String] = []
        let (w0, _, _, _) = await export(t, [v, tone], try fresh("\(label)/warmup-0.mp4"), renderBox: nil); warm.append("\(w0)")
        let (w1, w1out, _) = try await cancelled("\(label)/warmup-1-cancel.mp4"); warm.append("\(w1) outputPresent=\(w1out)")
        let (w2, _, _, _) = await export(t, [v, tone], try fresh("\(label)/warmup-2.mp4"), renderBox: nil); warm.append("\(w2)")
        let (baseline, baseSamples) = await quiescentFootprint()
        var cycles: [[String: Any]] = []
        for k in 0..<6 {
            let (co, present, cpeak) = try await cancelled("\(label)/cycle\(k)-cancel.mp4")
            let out = try fresh("\(label)/cycle\(k)-done.mp4")
            let (o, secs, _, peak) = await export(t, [v, tone], out, renderBox: nil)
            let (fc, _) = (try? await frameCount(out)) ?? (-1, -1)
            let (retained, samples) = await quiescentFootprint()
            cycles.append(["cycle": k, "cancelOutcome": "\(co)", "cancelledOutputPresent": present, "cancelPeakMiB": cpeak, "outcome": "\(o)", "seconds": secs,
                           "frames": fc, "expectedFrames": t.durationFrames, "peakMiB": peak, "retainedMiB": retained, "retainedSamples": samples])
        }
        let final = (cycles.last?["retainedMiB"] as? Double) ?? -1
        record(folder, "memory.d080", ["label": label, "procedure": "cold at start; warm-up = complete + cancelled(300 ms) + complete (w1 10 s); baseline = median of 5 samples after 2 s quiescence; 6 cycles of cancelled(300 ms) + complete, retained by the same method; same process",
                                       "coldMiB": cold, "warmup": warm, "baselineMiB": baseline, "baselineSamples": baseSamples, "initializationCostMiB": baseline - cold,
                                       "cycles": cycles, "finalRetainedMiB": final, "retainedGrowthMiB": final - baseline, "criterion<=50MiB": final - baseline <= 50])
    }

    // MARK: seek (D-067 paused seek to a new valid buffer)

    static func seek(label: String) async throws {
        let (v, tone) = try await sources(10)
        let frames = [0, 37, 150, 299, 75, 212, 5, 260, 120, 30, 180, 90, 240, 15, 270, 60, 199, 111, 288, 45]
        for n in ["w1", "w2", "w3"] {
            let (name, t) = try workload(n, v, tone)
            let p = try await CompositionPlanner.plan(t, media: [v.id: v, tone.id: tone], settings: .m1)
            let item = AVPlayerItem(asset: p.composition)
            item.videoComposition = p.renderingVideoComposition
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            item.add(output)
            let player = AVPlayer(playerItem: item); player.automaticallyWaitsToMinimizeStalling = false
            let deadline = Date().addingTimeInterval(10)
            while item.status != .readyToPlay, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
            var lat: [Double] = []
            for k in frames {
                let tm = p.settings.time(k), start = DispatchTime.now().uptimeNanoseconds
                _ = await player.seek(to: tm, toleranceBefore: .zero, toleranceAfter: .zero)
                let end = Date().addingTimeInterval(3)
                var got = false
                while Date() < end {
                    if output.hasNewPixelBuffer(forItemTime: tm) { var shown = CMTime.invalid
                        if output.copyPixelBuffer(forItemTime: tm, itemTimeForDisplay: &shown) != nil, Int((shown.seconds * 30).rounded()) == k { got = true; break } }
                    try await Task.sleep(nanoseconds: 1_000_000)
                }
                lat.append(got ? Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6 : -1)
            }
            player.replaceCurrentItem(with: nil)
            let ok = lat.filter { $0 >= 0 }
            record(folder, "seek.case", ["label": label, "case": name, "latencyMs": lat, "missing": lat.count - ok.count, "stats": stats(ok), "criterion p95<=50ms": (stats(ok)["p95"] ?? 999) <= 50])
        }
    }

    // MARK: owner verification project (opened in the editor; exported once through the same DEBUG Spectrum path)

    /// 12 s: V1 = v10 [0, 300) full frame; V2 = v10 scaled 0.45 at (−480, −220) [0, 300) (transformed-layer edges); audio a10 at frame 60
    /// (silence before 2.0 s; the file's own silence 9.5–10.0 s falls at 11.5–12.0 s); Spectrum over the whole timeline from that audio;
    /// subtitle "T258 자막" frames 120..<180 (4.0–6.0 s).
    // MARK: r3 (Task 259, owner approval 2026-12-10): the r3 stall mitigation in the actual optimized app (DEBUG fault hooks)

    /// Spectrum (w1, 10 s) and ordinary subtitle exports: a withheld compositor request (never answered) followed by cancellation, a Spectrum
    /// frame deadline during the blocked read (2 s), and a normal export after each; request accounting through the hooks. Bounded waits.
    static func r3(label: String) async throws {
        let (v, tone) = try await sources(10)
        let (_, t) = try workload("w1", v, tone)
        let media = Dictionary([v, tone].map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let sub = UUID()
        let ts = try Timeline().registering(v).inserting(media: v.id).addingLane(.subtitle, name: "자막", id: sub, outward: true)
            .addingSubtitle(lane: sub, at: 30, length: 60, text: "T259 r3 자막")
        let plan = try await CompositionPlanner.plan(ts, media: [v.id: v])
        final class Acct: @unchecked Sendable {
            let l = NSLock(); var admitted = 0; var terms: [String: Int] = [:]; var outstanding = Set<ObjectIdentifier>(); var dup = 0; var blockedSeen = false
            func reset() { l.lock(); admitted = 0; terms = [:]; outstanding = []; dup = 0; blockedSeen = false; l.unlock() }
            var snap: [String: Any] { l.lock(); defer { l.unlock() }; return ["admitted": admitted, "terminals": terms, "outstanding": outstanding.count, "duplicates": dup] }
            var blocked: Bool { l.lock(); defer { l.unlock() }; return blockedSeen }
        }
        let acct = Acct()
        func hooks(withhold: Int?) {
            var h = ProductFrameCompositor.TestHooks()
            h.admitted = { r, _ in acct.l.lock(); acct.admitted += 1; acct.outstanding.insert(ObjectIdentifier(r))
                if let w = withhold, Int((r.compositionTime.seconds * 30).rounded()) == w { acct.blockedSeen = true }; acct.l.unlock() }
            h.terminal = { r, k in acct.l.lock(); acct.terms[k, default: 0] += 1
                if k != "refusedAfterAbort", acct.outstanding.remove(ObjectIdentifier(r)) == nil { acct.dup += 1 }; acct.l.unlock() }
            if let w = withhold { h.withhold = { Int(($0.compositionTime.seconds * 30).rounded()) == w } }
            ProductFrameCompositor.testHooks = h
        }
        /// Runs `op`; when `cancelOnBlock`, cancels 300 ms after the withheld request was admitted. Waits at most 60 s.
        func bounded(_ name: String, cancelOnBlock: Bool, _ op: @escaping @Sendable () async -> ExportOutcome) async -> [String: Any] {
            final class R: @unchecked Sendable { let l = NSLock(); var o: ExportOutcome? }
            let r = R(), t0 = Date()
            let task = Task { let o = await op(); r.l.withLock { r.o = o } }
            var cancelAt: Date?
            if cancelOnBlock {
                while !acct.blocked && Date().timeIntervalSince(t0) < 30 { try? await Task.sleep(nanoseconds: 10_000_000) }
                try? await Task.sleep(nanoseconds: 300_000_000); cancelAt = Date(); task.cancel()
            }
            func done() -> ExportOutcome? { r.l.lock(); defer { r.l.unlock() }; return r.o }
            while done() == nil && Date().timeIntervalSince(t0) < 60 { try? await Task.sleep(nanoseconds: 20_000_000) }
            try? await Task.sleep(nanoseconds: 500_000_000)   // settle: late terminals still counted
            var row: [String: Any] = ["case": name, "outcome": done().map { "\($0)" } ?? "HUNG", "seconds": Date().timeIntervalSince(t0), "acct": acct.snap]
            if let c = cancelAt { row["terminalAfterCancelSeconds"] = Date().timeIntervalSince(c) - 0.5 }
            return row
        }
        var rows: [[String: Any]] = []
        let deadline = SpectrumTimelineExportLimits(stepTimeout: 2, jobTimeout: 300, frameMemoryBudgetBytes: 128 << 20)
        for (name, withhold, cancel, lim) in [("spectrum-normal", nil, false, limits), ("spectrum-withhold-cancel", 40, true, limits),
                                              ("spectrum-withhold-deadline", 40, false, deadline), ("spectrum-after", nil, false, limits)] as [(String, Int?, Bool, SpectrumTimelineExportLimits)] {
            acct.reset(); hooks(withhold: withhold)
            let out = try fresh("\(label)/\(name).mp4")
            var row = await bounded(name, cancelOnBlock: cancel) {
                await ExportService.exportSpectrumTimeline(t, media: media, enabled: true, to: .fromSavePanel(out), limits: lim)
            }
            row["frames"] = ((try? await frameCount(out)) ?? (-1, -1)).0
            row["outputPresent"] = FileManager.default.fileExists(atPath: out.path)
            rows.append(row)
        }
        for (name, withhold, cancel) in [("ordinary-normal", nil, false), ("ordinary-withhold-cancel", 40, true), ("ordinary-after", nil, false)] as [(String, Int?, Bool)] {
            acct.reset(); hooks(withhold: withhold)
            let out = try fresh("\(label)/\(name).mp4")
            var row = await bounded(name, cancelOnBlock: cancel) {
                await ExportService.export(plan, to: .fromSavePanel(out), sources: [v], progress: { _ in })
            }
            row["frames"] = ((try? await frameCount(out)) ?? (-1, -1)).0
            row["outputPresent"] = FileManager.default.fileExists(atPath: out.path)
            rows.append(row)
        }
        ProductFrameCompositor.testHooks = .init()
        record(folder, "r3.app", ["label": label, "rows": rows, "expectedFrames": t.durationFrames])
    }

    static func owner(label: String) async throws {
        let s = ProjectStore.shared
        let (v, tone) = try await sources(10)
        let l2 = UUID(), sub = UUID()
        var t = try Timeline().registering(v).inserting(media: v.id).addingLane(.video, name: "V2", id: l2, outward: true)
        t = try t.placing(media: v.id, at: 0, videoLane: l2, audioLane: nil)
        t = try t.settingTransform(clip: t.clips(inLane: l2)[0].id, ClipTransform(scale: 0.45, x: -480, y: -220))
        t = try spectrumOn(t, tone, at: 60)
        t = try t.addingLane(.subtitle, name: "자막", id: sub, outward: true).addingSubtitle(lane: sub, at: 120, length: 60, text: "T258 자막")
        s.assetCache[v.url.standardizedFileURL.path] = v
        s.assetCache[tone.url.standardizedFileURL.path] = tone
        let out = try fresh("\(label)/T258-owner-export.mp4")
        let (o, secs, _, _) = await export(t, [v, tone], out, renderBox: nil)
        let (fc, dur) = (try? await frameCount(out)) ?? (-1, -1)
        s.loadTimelineForTest(t)
        record(folder, "owner.project", ["label": label, "durationFrames": t.durationFrames, "export": "\(o)", "exportSeconds": secs, "exportFrames": fc, "exportDuration": dur,
                                         "output": out.path, "p1Argument": ProcessInfo.processInfo.arguments.contains("-OTFProductionPreviewP1")])
        s.statusMessage = "T258 소유자 확인 프로젝트를 열었습니다. 내보낸 파일: out/\(label)/T258-owner-export.mp4"
    }
}
#endif
