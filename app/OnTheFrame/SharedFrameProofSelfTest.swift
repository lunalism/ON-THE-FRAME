#if DEBUG
import AppKit
import AVFoundation
import CoreVideo
import CryptoKit
@testable import OnTheFrameEngine   // DEBUG-internal SourceNormalizedComposition / SharedFrameCore

/// SP-EXPORT-E4D-SHARED-CORE-145 (DEBUG only, explicit argument `-OTFSharedFrameProof`): one composited frame (10/30) of the task 117 SD709 fixture
/// with one deterministic premultiplied sRGB overlay, produced by the SAME compositor implementation (S1 SourceNormalizingCompositor + FrameCore,
/// immutable RenderSnapshot in each instruction) through two AVFoundation adapters:
///   Preview adapter: AVPlayer + AVPlayerItem.videoComposition + AVPlayerItemVideoOutput (no window, no AVPlayerLayer, no Core Animation overlay)
///   Reader adapter : AVAssetReaderVideoCompositionOutput with the same snapshot (pre-encoding; no H.264 export)
/// Both overlay modes (linearLight, encodedDomain) are run. Frame 10/30 buffers are written tightly packed (Y then CbCr) for offline analysis:
/// <folder>/out/{preview,reader}-<mode>.nv12 and compositor-stage copies <folder>/out/compositor-<mode>-<adapter>-<seq>.nv12.
/// Writes <folder>/shared-frame-proof-result.json. No verdict is computed in the app.
enum SharedFrameProofSelfTest {
    static let overlay = FrameOverlaySpec(x: 440, y: 340, width: 200, height: 100, red: 128, green: 128, blue: 128, alpha: 128)
    static let frame = CMTime(value: 10, timescale: 30)

    struct Capture: Codable {
        var adapter = "", mode = "", requestedTime = "", returnedTime: String?, acquisition = "", attempts = 0
        var compositorClass: String?, pixelFormat: String?, dims: [Int]?, bytesPerRow: [Int]?, attachments: [String: String] = [:]
        var file: String?, sha256: String?, missing: [String] = []
    }
    struct ModeResult: Codable {
        var mode = "", snapshotID = ""
        var encodedOverlayCodes: [Double] = []
        var preview = Capture(), reader = Capture()
        var compositorFrames: [String] = [], compositorCaptures: [String] = [], outcomes: [String: [String: Int]] = [:], errors: [String] = [], renderMs: [String: [Double]] = [:]
    }
    struct Result: Codable {
        var version = "shared-frame-proof-145", startedUTC = "", finishedUTC = "", appBinarySHA256 = "", sourceSHA256 = "", sourceSHA256After = ""
        var overlay = "", frame = "10/30", modes: [ModeResult] = [], setup: [String] = [], notes: [String] = []
    }
    final class Counter: @unchecked Sendable { private let l = NSLock(); private var n = 0; func next() -> Int { l.lock(); defer { l.unlock() }; n += 1; return n } }

    @MainActor static func run(folder: URL) async {
        var r = Result(); let iso = ISO8601DateFormatter(); r.startedUTC = iso.string(from: Date())
        r.overlay = "\(overlay)"; r.appBinarySHA256 = FullPreviewParitySelfTest.appBinaryHash()
        do { try await execute(folder: folder, result: &r) } catch { r.setup.append("execution stopped: \(error)") }
        r.finishedUTC = iso.string(from: Date())
        FullPreviewParitySelfTest.write(r, folder.appendingPathComponent("shared-frame-proof-result.json"))
        FullPreviewParitySelfTest.finish()
    }

    @MainActor static func execute(folder: URL, result r: inout Result) async throws {
        let src = folder.appendingPathComponent("sources/SD709.mp4"), out = folder.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        r.sourceSHA256 = FullPreviewParityIO.sha256(src)
        let asset = try await MediaProbe.inspect(src)
        let t = try Timeline().registering(asset).placing(media: asset.id, at: 0, videoLane: Lane.videoID, audioLane: nil, clipID: FullPreviewParityScenes.id(1))
        guard t.durationFrames == 30, t.clips.count == 1, t.subtitles.isEmpty, t.spectra.isEmpty else { throw PreviewOutputParityL1.L1Error.setup("proof timeline differs: \(t.durationFrames) frames, \(t.clips.count) clips") }
        let plan = try await CompositionPlanner.plan(t, media: [asset.id: asset], settings: .m1)
        r.setup.append("timeline: SD709 at 0, 30 frames, identity transform; planner output used read-only")
        for mode in [FrameOverlayMode.linearLight, .encodedDomain] {
            var m = ModeResult(); m.mode = mode.rawValue
            let snap = try RenderSnapshot(id: "proof145-\(mode.rawValue)", mode: mode, overlay: overlay); m.snapshotID = snap.id
            let c = FrameCore.encodedOverlayCodes(overlay); m.encodedOverlayCodes = [c.y, c.cb, c.cr, c.alpha]
            for adapter in ["preview", "reader"] {
                let log = SourceNormalizationLog(), counter = Counter(), outDir = out, tag = "\(mode.rawValue)-\(adapter)"
                log.setSourceInspector { PreviewOutputParityL1.inspectFixtureSource($0, $1) }
                log.setOutputInspector { time, seq, pb in
                    guard time.value * 30 == 10 * CMTimeValue(time.timescale) else { return nil }
                    let n = counter.next(); guard n <= 4 else { return "compositor frame 10 seq \(seq): not written (limit 4)" }
                    let name = "compositor-\(tag)-\(seq).nv12"
                    let sha = dumpPlanes(pb, to: outDir.appendingPathComponent(name))
                    return "compositor frame 10 seq \(seq) stage post-render/pre-finish file \(name) sha256 \(sha ?? "write failed") \(describe(pb))"
                }
                let p = try await plan.replacingVideoCompositionWithSourceNormalizer(diagnostics: log, snapshot: snap)
                if adapter == "preview" { m.preview = await previewCapture(p, mode: mode.rawValue, out: out) }
                else { m.reader = await readerCapture(p, mode: mode.rawValue, out: out) }
                let s = log.snapshot
                m.compositorFrames += s.frames.filter { $0.time.value * 30 == 10 * CMTimeValue($0.time.timescale) }.map { f in
                    "\(adapter) out \(f.time.value)/\(f.time.timescale) seq \(f.requestSequence) " + f.sources.map { "track \($0.trackID) buffer p=\($0.bufferPrimaries ?? "nil") t=\($0.bufferTransfer ?? "nil") m=\($0.bufferMatrix ?? "nil") | expected \($0.expected) | source \($0.inspection ?? "-")" }.joined(separator: "; ")
                }
                m.compositorCaptures += s.frames.compactMap(\.outputCapture).map { "\(adapter) \($0)" }
                m.outcomes[adapter] = ["finished": s.finished, "failed": s.failed, "cancelled": s.cancelled]
                m.errors += s.errors.map { "\(adapter): \($0)" }
                m.renderMs[adapter] = s.frames.map(\.renderMilliseconds)
            }
            r.modes.append(m)
        }
        r.sourceSHA256After = FullPreviewParityIO.sha256(src)
        r.notes.append("Offscreen buffers only; no window capture, no display colour; no Core Animation overlay; no encode. Verdict computed outside the app.")
    }

    // MARK: Preview adapter (bounded: ready 10 s, seek 10 s, acquisition 5 s; fallback once: play from 9/30, acquire 10/30 within 5 s)
    @MainActor static func previewCapture(_ p: PlannedComposition, mode: String, out: URL) async -> Capture {
        var c = Capture(); c.adapter = "preview"; c.mode = mode; c.requestedTime = "10/30"
        let item = AVPlayerItem(asset: p.composition); item.videoComposition = p.videoComposition
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        item.add(output)
        let player = AVPlayer(playerItem: item); player.isMuted = true
        defer { player.pause(); player.replaceCurrentItem(with: nil) }
        let readyBy = CACurrentMediaTime() + 10
        while item.status == .unknown && CACurrentMediaTime() < readyBy { try? await Task.sleep(nanoseconds: 20_000_000) }
        guard item.status == .readyToPlay else { c.missing.append("item not ready: status \(item.status.rawValue) \(item.error.map { "\($0)" } ?? "")"); return c }
        c.compositorClass = item.customVideoCompositor.map { String(describing: type(of: $0)) } ?? "nil (builtin)"
        func seek(_ t: CMTime) async -> Bool {
            final class Flag: @unchecked Sendable { var done = false, ok = false }
            let f = Flag()
            player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero) { ok in f.ok = ok; f.done = true }
            let by = CACurrentMediaTime() + 10
            while !f.done && CACurrentMediaTime() < by { try? await Task.sleep(nanoseconds: 20_000_000) }
            return f.done && f.ok
        }
        func acquire(_ label: String) async -> CVPixelBuffer? {
            let by = CACurrentMediaTime() + 5
            while CACurrentMediaTime() < by {
                c.attempts += 1
                var shown = CMTime.invalid
                if output.hasNewPixelBuffer(forItemTime: frame) || c.attempts % 10 == 1, let b = output.copyPixelBuffer(forItemTime: frame, itemTimeForDisplay: &shown) {
                    c.returnedTime = shown.isNumeric ? "\(shown.value)/\(shown.timescale)" : "non-numeric"
                    if shown.isNumeric && shown.value * 30 == 10 * CMTimeValue(shown.timescale) { c.acquisition = label; return b }
                }
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            return nil
        }
        guard await seek(frame) else { c.missing.append("seek to 10/30 did not complete"); return c }
        var pb = await acquire("paused zero-tolerance seek → copyPixelBuffer(forItemTime: 10/30)")
        if pb == nil {
            c.missing.append("step 1: no buffer with item time exactly 10/30 within 5 s (last returned \(c.returnedTime ?? "none"))")
            if await seek(CMTime(value: 9, timescale: 30)) {
                player.rate = 1
                pb = await acquire("fallback: play from 9/30 → copyPixelBuffer(forItemTime: 10/30)")
                player.pause()
            }
            if pb == nil { c.missing.append("step 2 (fallback): no buffer with item time exactly 10/30 within 5 s"); return c }
            c.missing.removeAll()
        }
        record(pb!, into: &c, file: out.appendingPathComponent("preview-\(mode).nv12"))
        return c
    }

    // MARK: Reader adapter (pre-encoding)
    static func readerCapture(_ p: PlannedComposition, mode: String, out: URL) async -> Capture {
        var c = Capture(); c.adapter = "reader"; c.mode = mode; c.requestedTime = "10/30"; c.acquisition = "AVAssetReaderVideoCompositionOutput, timeRange [10/30, 11/30)"
        do {
            let reader = try AVAssetReader(asset: p.composition)
            let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: try await p.composition.loadTracks(withMediaType: .video),
                                                           videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            vOut.videoComposition = p.videoComposition; vOut.alwaysCopiesSampleData = true
            reader.timeRange = CMTimeRange(start: frame, duration: CMTime(value: 1, timescale: 30))
            reader.add(vOut)
            guard reader.startReading() else { c.missing.append("startReading failed: \(reader.error.map { "\($0)" } ?? "")"); return c }
            c.compositorClass = vOut.customVideoCompositor.map { String(describing: type(of: $0)) } ?? "nil (builtin)"
            var found: CVPixelBuffer?
            while let sb = vOut.copyNextSampleBuffer() {
                c.attempts += 1
                let t = CMSampleBufferGetPresentationTimeStamp(sb)
                c.returnedTime = "\(t.value)/\(t.timescale)"
                if t.value * 30 == 10 * CMTimeValue(t.timescale), let b = CMSampleBufferGetImageBuffer(sb) { found = b; break }
            }
            reader.cancelReading()
            guard let pb = found else { c.missing.append("no reader sample at exactly 10/30 (last \(c.returnedTime ?? "none"), status \(reader.status.rawValue))"); return c }
            record(pb, into: &c, file: out.appendingPathComponent("reader-\(mode).nv12"))
        } catch { c.missing.append("reader error: \(error)") }
        return c
    }

    // MARK: helpers
    nonisolated static func record(_ pb: CVPixelBuffer, into c: inout Capture, file: URL) {
        let fmt = CVPixelBufferGetPixelFormatType(pb)
        c.pixelFormat = String(format: "%c%c%c%c", (fmt >> 24) & 0xff, (fmt >> 16) & 0xff, (fmt >> 8) & 0xff, fmt & 0xff)
        c.dims = [CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb)]
        c.bytesPerRow = (0..<CVPixelBufferGetPlaneCount(pb)).map { CVPixelBufferGetBytesPerRowOfPlane(pb, $0) }
        for k in [kCVImageBufferColorPrimariesKey, kCVImageBufferTransferFunctionKey, kCVImageBufferYCbCrMatrixKey, kCVImageBufferChromaLocationTopFieldKey] {
            var mode = CVAttachmentMode.shouldPropagate
            c.attachments[k as String] = (CVBufferCopyAttachment(pb, k, &mode)).map { "\($0)" } ?? "absent"
        }
        if fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, c.dims == [1920, 1080] {
            c.sha256 = dumpPlanes(pb, to: file); c.file = file.lastPathComponent
        } else { c.missing.append("not dumped: format \(c.pixelFormat ?? "?") dims \(c.dims ?? [])") }
    }
    /// Tightly packed 420v (Y 1920x1080, then interleaved CbCr 1920x540); read-only lock. Returns SHA-256 of the written bytes.
    nonisolated static func dumpPlanes(_ pb: CVPixelBuffer, to url: URL) -> String? {
        guard CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, CVPixelBufferGetWidth(pb) == 1920, CVPixelBufferGetHeight(pb) == 1080,
              CVPixelBufferLockBaseAddress(pb, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        var data = Data(capacity: 1920 * 1080 * 3 / 2)
        for plane in 0..<2 {
            guard let base = CVPixelBufferGetBaseAddressOfPlane(pb, plane)?.assumingMemoryBound(to: UInt8.self) else { return nil }
            let rows = CVPixelBufferGetHeightOfPlane(pb, plane), bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, plane)
            for y in 0..<rows { data.append(base + y * bpr, count: 1920) }
        }
        guard (try? data.write(to: url)) != nil else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    nonisolated static func describe(_ pb: CVPixelBuffer) -> String {
        func tag(_ k: CFString) -> String { var m = CVAttachmentMode.shouldPropagate; return (CVBufferCopyAttachment(pb, k, &m) as? String) ?? "nil" }
        return "fmt=\(CVPixelBufferGetPixelFormatType(pb)) dims=\(CVPixelBufferGetWidth(pb))x\(CVPixelBufferGetHeight(pb)) bpr=\(CVPixelBufferGetBytesPerRowOfPlane(pb, 0))/\(CVPixelBufferGetBytesPerRowOfPlane(pb, 1)) p=\(tag(kCVImageBufferColorPrimariesKey)) t=\(tag(kCVImageBufferTransferFunctionKey)) m=\(tag(kCVImageBufferYCbCrMatrixKey))"
    }
}
#endif
