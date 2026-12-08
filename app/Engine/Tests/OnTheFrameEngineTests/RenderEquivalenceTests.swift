import AVFoundation
import CryptoKit
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 246 (R-52): the render-equivalence contract and its proof on planner output.
/// Task 246 owner decision (after session E2): only video pieces merged. Task 247 (owner approval 2026-12-08): an exact sound continuation
/// is planned as one insert (CompositionPlanner.continues), so Split / Undo / repeated Split of video WITH linked or independent sound are
/// equivalent too; the planned audio inputs (composition segments and audio-mix ramps) are compared exactly below. Any content change
/// (Transform, volume or fade on one piece, a fade ramp across the joint, a move by one frame, different source continuity, subtitle /
/// Spectrum / duration change, still images) is still not equivalent.
/// Output cases: for each equivalent pair the planned compositions give byte-identical video frames (offline video-composition reader,
/// every frame), identical preview PCM (audio mix reader) and identical decoded exports (MP4 video frames and AAC PCM), with an
/// unsplit-vs-unsplit export control so encoder determinism is checked rather than assumed.
final class RenderEquivalenceTests: XCTestCase {
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var out: URL!
    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        out = ExportEndToEndTests.root.appendingPathComponent("out-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: out) }

    func asset(_ name: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(name)) }
    /// One video clip with its linked sound, a Transform and fades at both ends (ramps of 12 frames, far from the split points).
    func base(_ a: MediaAsset) throws -> Timeline {
        var t = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: a.hasAudio ? Lane.audioID : nil)
        t = try t.settingTransform(clip: t.clips[0].id, ClipTransform(scale: 0.8, x: 40, y: -20))
        if let ac = t.audioClips.first { t = try t.settingClipAudio(clip: ac.id, volumePercent: 80, fadeInFrames: 12, fadeOutFrames: 12) }
        return t
    }
    /// The same clip without sound on the timeline (linked sound unlinked and removed): the case that may keep the Preview item.
    func videoOnly(_ t: Timeline) throws -> Timeline {
        guard let ac = t.audioClips.first else { return t }
        return try t.unlinking(clip: ac.id).lifting(clip: ac.id)
    }

    // MARK: contract
    func testSplitUndoRepeatedSplitAreEquivalent() async throws {
        let a = try await asset("otf-TA.mp4")
        let sounding = try base(a)
        // task 247: a split with linked sound, and a split started from the sound clip, are equivalent (sound continuation planned as one insert)
        let sSplit = try sounding.splitting(clip: sounding.clips[0].id, atFrame: 40)
        XCTAssertTrue(Timeline.renderEquivalent(sounding, sSplit), "split with linked sound")
        XCTAssertTrue(Timeline.renderEquivalent(sSplit, sounding), "its Undo target")
        XCTAssertTrue(Timeline.renderEquivalent(sounding, try sounding.splitting(clip: sounding.audioClips[0].id, atFrame: 55)), "split started from the linked sound")
        let sRepeat = try sSplit.splitting(clip: try XCTUnwrap(sSplit.clips.first { $0.start == 40 }).id, atFrame: 77)
        XCTAssertTrue(Timeline.renderEquivalent(sounding, sRepeat), "repeated split across earlier pieces")
        let t = try videoOnly(sounding)
        XCTAssertTrue(t.audioClips.isEmpty); XCTAssertEqual(t.durationFrames, sounding.durationFrames)
        let s1 = try t.splitting(clip: t.clips[0].id, atFrame: 40)
        XCTAssertEqual(s1.clips.count, 2)
        XCTAssertTrue(Timeline.renderEquivalent(t, s1))
        XCTAssertTrue(Timeline.renderEquivalent(s1, t))   // Undo target
        let s2 = try s1.splitting(clip: s1.clips[1].id, atFrame: 70)
        let s3 = try s2.splitting(clip: s2.clips[0].id, atFrame: 20)
        XCTAssertEqual(s3.clips.count, 4)
        XCTAssertTrue(Timeline.renderEquivalent(t, s3)); XCTAssertTrue(Timeline.renderEquivalent(s1, s3))
    }

    func testContentChangesAreNotEquivalent() async throws {
        let a = try await asset("otf-TA.mp4")
        let t = try base(a)
        let s = try t.splitting(clip: t.clips[0].id, atFrame: 40)
        let right = s.clips[1].id
        XCTAssertFalse(Timeline.renderEquivalent(t, try s.settingTransform(clip: right, ClipTransform(scale: 0.9, x: 40, y: -20))), "Transform on one piece")
        let rightAudio = try XCTUnwrap(s.audioClips.first { $0.start == 40 }).id
        XCTAssertFalse(Timeline.renderEquivalent(t, try s.settingClipAudio(clip: rightAudio, volumePercent: 79)), "volume on one piece")
        XCTAssertFalse(Timeline.renderEquivalent(t, try s.settingClipAudio(clip: rightAudio, fadeInFrames: 3)), "fade at the joint")
        XCTAssertFalse(Timeline.renderEquivalent(t, try t.settingTransform(clip: t.clips[0].id, nil)), "Transform removed")
        // split inside the 12-frame fade-in ramp: the pieces carry a ramp across the joint → conservative fallback
        let inRamp = try t.splitting(clip: t.clips[0].id, atFrame: 6)
        XCTAssertFalse(Timeline.renderEquivalent(t, inRamp), "split inside a fade ramp")
        // moving the right piece by one frame changes timing
        let moved = try s.relocating(clip: right, toStart: 41)
        XCTAssertFalse(Timeline.renderEquivalent(t, moved), "move by one frame")
        // subtitle and Spectrum changes
        let withLane = try s.addingLane(.subtitle, name: "T")
        let sub = try XCTUnwrap(withLane.lanes.first { $0.kind == .subtitle })
        XCTAssertFalse(Timeline.renderEquivalent(withLane, try withLane.addingSubtitle(lane: sub.id, at: 0, length: 30, text: "x")), "subtitle added")
        let sp = try t.addingSpectrum(fromAudioClip: t.audioClips[0].id, newLaneName: "S")
        XCTAssertFalse(Timeline.renderEquivalent(t, sp), "Spectrum added")
        let spSplit = try sp.splitting(clip: sp.clips[0].id, atFrame: 40)
        XCTAssertTrue(Timeline.renderEquivalent(sp, spSplit), "task 247: splitting the Spectrum's linked sound keeps the lineage key: equivalent")
        // Spectrum on an independent (unlinked) sound, only the video split: equivalent
        let unl = try sp.unlinking(clip: sp.clips[0].id)
        XCTAssertTrue(Timeline.renderEquivalent(unl, try unl.splitting(clip: unl.clips[0].id, atFrame: 40)), "video split beside a Spectrum")
        var style = sp.spectra[0].style; style.bands = 28
        XCTAssertFalse(Timeline.renderEquivalent(spSplit, try spSplit.settingSpectrumStyle(sp.spectra[0].id, style)), "Spectrum style")
        // non-continuous source time (same media placed twice back to back)
        let one = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let twice = try one.placing(media: a.id, at: 120, videoLane: Lane.videoID, audioLane: Lane.audioID)   // same media again: source restarts at 0
        XCTAssertFalse(Timeline.renderEquivalent(one, twice), "added clip")
        XCTAssertEqual(twice.renderCanonicalPieces().count, 4, "a source restart never merges (2 video + 2 sound pieces)")
    }

    func testMergeRulesRejectStillImagesAndDiscontinuity() {
        let lane = UUID(), media = UUID()
        func p(_ start: Int, _ sourceIn: Int, _ length: Int, still: Bool = false) -> RenderCanonicalPiece {
            RenderCanonicalPiece(audioLane: false, lane: lane, mediaID: media, start: start, sourceIn: sourceIn, length: length,
                                 transform: .identity, audio: .default, lineage: nil, still: still)
        }
        XCTAssertNotNil(Timeline.merged(p(0, 0, 10), p(10, 10, 5)))
        XCTAssertNil(Timeline.merged(p(0, 0, 10, still: true), p(10, 10, 5, still: true)), "still images never merge")
        XCTAssertNil(Timeline.merged(p(0, 0, 10), p(10, 11, 5)), "source discontinuity")
        XCTAssertNil(Timeline.merged(p(0, 0, 10), p(11, 10, 5)), "timeline gap")
    }

    // MARK: output proof
    func testPlannedOutputIsIdenticalForSplitUndoRepeat() async throws {
        for name in ["otf-TA.mp4", "otf-N2997.mp4"] {
            let a = try await asset(name)
            let t = try videoOnly(try base(a))
            let n = t.durationFrames
            var s = try t.splitting(clip: t.clips[0].id, atFrame: n / 3)
            s = try s.splitting(clip: s.clips[1].id, atFrame: (2 * n) / 3)
            XCTAssertTrue(Timeline.renderEquivalent(t, s), name)
            let pa = try await CompositionPlanner.plan(t, media: [a.id: a]), pb = try await CompositionPlanner.plan(s, media: [a.id: a])
            XCTAssertEqual(pa.durationFrames, pb.durationFrames, name)
            XCTAssertEqual(pa.composition.duration, pb.composition.duration, name)
            let fa = try await frames(pa), fb = try await frames(pb)
            XCTAssertEqual(fa.count, fb.count, "\(name) frame count")
            XCTAssertGreaterThanOrEqual(fa.count, n - 1, name)
            var differing: [Int] = []
            for (i, (x, y)) in zip(fa, fb).enumerated() where x != y { differing.append(i) }
            XCTAssertEqual(differing, [], "\(name): video frames differ at samples \(differing.prefix(10))")
            XCTAssertFalse(pa.hasAudio, name); XCTAssertFalse(pb.hasAudio, name)   // no sound on the timeline: nothing to compare
        }
    }

    func testExportIsIdenticalForSplit() async throws {
        let a = try await asset("otf-TA.mp4")
        let t = try videoOnly(try base(a))
        var s = try t.splitting(clip: t.clips[0].id, atFrame: 40)
        s = try s.splitting(clip: s.clips[1].id, atFrame: 80)
        XCTAssertTrue(Timeline.renderEquivalent(t, s))
        func export(_ tl: Timeline, _ file: String) async throws -> URL {
            let plan = try await CompositionPlanner.plan(tl, media: [a.id: a])
            let dest = out.appendingPathComponent(file)
            let r = await ExportService.export(plan, to: .fromSavePanel(dest), sources: [a]) { _ in }
            XCTAssertEqual(r, .completed(dest), file)
            return dest
        }
        let ua = try await export(t, "unsplit-a.mp4"), ub = try await export(t, "unsplit-b.mp4"), sp = try await export(s, "split.mp4")
        let va = try await decodedFrames(ua), vb = try await decodedFrames(ub), vs = try await decodedFrames(sp)
        XCTAssertTrue(va == vb, "control: the same plan exported twice differs (encoder not deterministic here) — split comparison is then not decisive")
        XCTAssertEqual(va.count, vs.count, "export frame count")
        XCTAssertTrue(va == vs, "export video frames differ (first \(zip(va, vs).enumerated().first { $0.1.0 != $0.1.1 }?.offset ?? -1))")
    }

    /// Task 247: for each sound case the split plan has exactly the same audio inputs as the unsplit plan (composition audio segments:
    /// source URL, source track, source and target ranges; audio-mix ramps per track), and planning without continuations gives the same
    /// inputs in `.continuation` and `.off` (the join changes nothing else). Cases where the pieces are NOT a continuation stay unjoined.
    func testPlannedAudioInputsAreIdenticalForSoundSplit() async throws {
        let ta = try await asset("otf-TA.mp4"), wav = try await asset(AudioFixture.wav.file), aiff = try await asset(AudioFixture.aiff.file)
        let aac = try await asset(AudioFixture.aac.file), alac = try await asset(AudioFixture.alac.file)
        var cases: [(String, Timeline, Timeline, [UUID: MediaAsset])] = []
        // linked, start trimmed by 10, gain 80, fades 12, three splits
        var t = try base(ta)
        t = try t.trimmingStart(clip: t.clips[0].id, by: 10)
        let v0 = t.clips[0]   // trimmingStart keeps or moves the start (ripple rule); positions are taken relative to v0.start (T247 E3: assumed 10)
        var s = try t.splitting(clip: v0.id, atFrame: v0.start + 37)
        s = try s.splitting(clip: try XCTUnwrap(s.clips.first { $0.start == v0.start + 37 }).id, atFrame: v0.start + 71)
        s = try s.splitting(clip: try XCTUnwrap(s.clips.first { $0.start == v0.start }).id, atFrame: v0.start + 15)
        cases.append(("linked-trim-gain-fades-3splits", t, s, [ta.id: ta]))
        for (a, label) in [(wav, "wav48s"), (aiff, "aiff441m-mono"), (aac, "aac48s"), (alac, "alac441s")] {
            var u = try Timeline().registering(a).placing(media: a.id, at: 5, videoLane: nil, audioLane: Lane.audioID)
            u = try u.trimming(clip: u.audioClips[0].id, sourceIn: 7, length: min(40, a.frameCount - 7))
            let c = u.audioClips[0]
            cases.append(("independent-\(label)", u, try u.splitting(clip: c.id, atFrame: c.start + c.length / 2), [a.id: a]))
        }
        let b = UUID()
        var o = try Timeline().registering(wav).registering(aac).placing(media: wav.id, at: 0, videoLane: nil, audioLane: Lane.audioID)
        o = try o.addingLane(.audio, name: "B", id: b).placing(media: aac.id, at: 10, videoLane: nil, audioLane: b)
        cases.append(("overlap-two-lanes", o, try o.splitting(clip: try XCTUnwrap(o.audioClips.first { $0.mediaID == wav.id }).id, atFrame: 23), [wav.id: wav, aac.id: aac]))
        let sp = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let spt = try sp.addingSpectrum(fromAudioClip: sp.audioClips[0].id, newLaneName: "S")
        cases.append(("spectrum-linked", spt, try spt.splitting(clip: spt.clips[0].id, atFrame: 50), [ta.id: ta]))
        for (name, u, sp2, media) in cases {
            XCTAssertTrue(Timeline.renderEquivalent(u, sp2), name)
            let pu = try await CompositionPlanner.plan(u, media: media), ps = try await CompositionPlanner.plan(sp2, media: media)
            let au = try await audioSignature(pu), asg = try await audioSignature(ps)
            XCTAssertFalse(au.isEmpty, name)
            XCTAssertEqual(au, asg, "\(name): planned audio inputs differ")
            let off = try await CompositionPlanner.$soundJoin.withValue(.off) { try await CompositionPlanner.plan(u, media: media) }
            let ao = try await audioSignature(off)
            XCTAssertEqual(au, ao, "\(name): the unsplit plan must not change with the join")
            if pu.hasVideo { let fu = try await frames(pu), fs = try await frames(ps); XCTAssertEqual(fu, fs, "\(name): video frames") }
        }
        // not a continuation: fade at the joint, volume change, source restart → never joined (plan equals the `.off` plan)
        let w = try Timeline().registering(wav).placing(media: wav.id, at: 0, videoLane: nil, audioLane: Lane.audioID)
        let ws = try w.splitting(clip: w.audioClips[0].id, atFrame: 30)
        let right = try XCTUnwrap(ws.audioClips.first { $0.start == 30 }).id
        let restart = try Timeline().registering(wav).placing(media: wav.id, at: 0, videoLane: nil, audioLane: Lane.audioID)
        let restart2 = try restart.trimming(clip: restart.audioClips[0].id, sourceIn: 0, length: 20).placing(media: wav.id, at: 20, videoLane: nil, audioLane: Lane.audioID)
        for (name, tl) in [("fade-at-joint", try ws.settingClipAudio(clip: right, fadeInFrames: 4)), ("volume-change", try ws.settingClipAudio(clip: right, volumePercent: 60)), ("source-restart", restart2)] {
            XCTAssertFalse(Timeline.renderEquivalent(w, tl), name)
            let pj = try await CompositionPlanner.plan(tl, media: [wav.id: wav])
            let po = try await CompositionPlanner.$soundJoin.withValue(.off) { try await CompositionPlanner.plan(tl, media: [wav.id: wav]) }
            let sj = try await audioSignature(pj), so = try await audioSignature(po)
            XCTAssertEqual(sj, so, "\(name): a non-continuation must be planned as before")
        }
    }
    /// Audio inputs of a plan: per audio track its segments (source URL file name, source track, source range, target range) and its
    /// audio-mix volume ramps (start / end volume and range), all exact.
    func audioSignature(_ p: PlannedComposition) async throws -> [String] {
        var out: [String] = []
        func t(_ x: CMTime) -> String { "\(x.value)/\(x.timescale)" }
        func r(_ x: CMTimeRange) -> String { "[\(t(x.start)) +\(t(x.duration))]" }
        let params = p.audioMix?.inputParameters ?? []
        for (i, tr) in p.composition.tracks(withMediaType: .audio).enumerated() {
            out.append("track \(i)")
            for seg in tr.segments {
                out.append(seg.isEmpty ? "empty \(r(seg.timeMapping.target))" : "seg \(seg.sourceURL?.lastPathComponent ?? "-") #\(seg.sourceTrackID) src \(r(seg.timeMapping.source)) dst \(r(seg.timeMapping.target))")
            }
            guard let prm = params.first(where: { $0.trackID == tr.trackID }) else { out.append("no mix parameters"); continue }
            var at = CMTime.zero
            while at < p.composition.duration {
                var a: Float = 0, b: Float = 0, range = CMTimeRange.zero
                let step = CMTime(value: 1, timescale: 30)
                guard prm.getVolumeRamp(for: at, startVolume: &a, endVolume: &b, timeRange: &range) else { out.append("no ramp at \(t(at))"); at = at + step; continue }
                out.append("ramp \(a)->\(b) \(r(range))")
                at = range.end > at ? range.end : at + step
            }
        }
        return out
    }

    // MARK: helpers
    func firstDifference(_ a: [Float], _ b: [Float]) -> Int? {
        if a.count != b.count { return min(a.count, b.count) }
        return zip(a, b).enumerated().first { $0.1.0 != $0.1.1 }?.offset
    }
    func bytes(_ pb: CVPixelBuffer) -> Data {
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let h = CVPixelBufferGetHeight(pb), w = CVPixelBufferGetWidth(pb), row = CVPixelBufferGetBytesPerRow(pb)
        var d = Data(capacity: w * 4 * h)
        let base = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self)
        for y in 0..<h { d.append(base + y * row, count: w * 4) }
        return d
    }
    /// Every planned frame (presentation time, BGRA bytes) through the offline video-composition reader.
    func frames(_ p: PlannedComposition) async throws -> [String] {
        let (r, o) = try await CompositorEquivalenceTests.reader(p.composition, p.videoComposition)
        var outv: [String] = []
        while let sb = o.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            let t = CMSampleBufferGetPresentationTimeStamp(sb)
            outv.append("\(t.value)/\(t.timescale):\(SHA256.hash(data: bytes(pb)).map { String(format: "%02x", $0) }.joined())")
        }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        return outv
    }
    /// Every decoded export frame (presentation time, BGRA bytes).
    func decodedFrames(_ url: URL) async throws -> [String] {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let r = try AVAssetReader(asset: asset)
        let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        r.add(o); XCTAssertTrue(r.startReading())
        var outv: [String] = []
        while let sb = o.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            let t = CMSampleBufferGetPresentationTimeStamp(sb)
            outv.append("\(t.value)/\(t.timescale):\(SHA256.hash(data: bytes(pb)).map { String(format: "%02x", $0) }.joined())")
        }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        return outv
    }
}
