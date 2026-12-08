import AVFoundation
import CryptoKit
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 246 (timeline end policy, owner approval 2026-12-08): the planned composition maps the exact timeline end D into the source sample of
/// the last timeline frame (never a source frame outside the timeline), while every frame 0…D−1, the composition duration and the export
/// frame count stay as before. Black ends (stored end gap, audio-only end) are untouched. The P1 adapter stays eligible.
final class EndFrameTests: XCTestCase {
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var out: URL!
    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        out = ExportEndToEndTests.root.appendingPathComponent("out-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: out) }
    func asset(_ name: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(name)) }

    /// For every video track used by the instruction at the end that has a segment ending at D: the segment spans exactly the last frame and
    /// its source end lies in the same source sample as its source start (track time converted to media time through the source's own
    /// edit segment). Returns the number of such segments. Tracks only covered by a layerless black instruction are not counted.
    func assertEndMapsIntoLastFrame(_ p: PlannedComposition, _ label: String) async throws -> Int {
        let D = p.settings.time(p.durationFrames), one = p.settings.time(1)
        XCTAssertEqual(p.composition.duration, D, label)
        let lastIns = p.videoComposition.instructions.last as? AVVideoCompositionInstruction
        let used = Set((lastIns?.layerInstructions ?? []).map(\.trackID))
        var n = 0
        for tr in p.composition.tracks(withMediaType: .video) {
            XCTAssertLessThanOrEqual(tr.timeRange.end, D, "\(label): track longer than the timeline")
            guard used.contains(tr.trackID), let seg = tr.segments.last, !seg.isEmpty, seg.timeMapping.target.end == D, let url = seg.sourceURL else { continue }
            n += 1
            XCTAssertEqual(seg.timeMapping.target.duration, one, "\(label): the end segment is exactly the last frame")
            let loaded = try await AVURLAsset(url: url).loadTrack(withTrackID: seg.sourceTrackID)
            let src = try XCTUnwrap(loaded)
            let edits = try await src.load(.segments)
            let e = try XCTUnwrap(edits.first { !$0.isEmpty && $0.timeMapping.target.containsTime(seg.timeMapping.source.start) }, label)
            func media(_ t: CMTime) -> CMTime { e.timeMapping.source.start + (t - e.timeMapping.target.start) }
            let c = try XCTUnwrap(src.makeSampleCursor(presentationTimeStamp: media(seg.timeMapping.source.start)))
            XCTAssertLessThanOrEqual(c.presentationTimeStamp, media(seg.timeMapping.source.start), label)
            XCTAssertLessThan(media(seg.timeMapping.source.end), c.presentationTimeStamp + c.currentSampleDuration, "\(label): time D maps inside the last frame's source sample")
            XCTAssertLessThan(seg.timeMapping.source.duration, one, "\(label): the end frame is the stretched span (not the plain one-frame insert)")
        }
        // instructions cover [0, D) contiguously
        var at = CMTime.zero
        for case let ins as AVVideoCompositionInstruction in p.videoComposition.instructions {
            XCTAssertEqual(ins.timeRange.start, at, "\(label): instruction gap/overlap"); at = ins.timeRange.end
        }
        XCTAssertEqual(at, D, label)
        return n
    }

    func frameHashes(_ p: PlannedComposition) async throws -> [String] {
        let (r, o) = try await CompositorEquivalenceTests.reader(p.composition, p.videoComposition)
        var v: [String] = []
        while let sb = o.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
            CVPixelBufferLockBaseAddress(pb, .readOnly)
            let h = CVPixelBufferGetHeight(pb), w = CVPixelBufferGetWidth(pb), row = CVPixelBufferGetBytesPerRow(pb)
            var d = Data(capacity: w * 4 * h); let base = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self)
            for y in 0..<h { d.append(base + y * row, count: w * 4) }
            CVPixelBufferUnlockBaseAddress(pb, .readOnly)
            let t = CMSampleBufferGetPresentationTimeStamp(sb)
            v.append("\(t.value)/\(t.timescale):\(SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined())")
        }
        XCTAssertNotEqual(r.status, .failed, String(describing: r.error))
        return v
    }

    func testCutLastClipEndMapsIntoLastFrameAndFramesAreUnchanged() async throws {
        for name in ["otf-TA.mp4", "otf-N2997.mp4", "otf-P25.mp4"] {
            let a = try await asset(name)
            let full = try Timeline().registering(a).placing(media: a.id, at: 0, videoLane: Lane.videoID, audioLane: a.hasAudio ? Lane.audioID : nil)
            let right = UUID()
            let cut = try full.splitting(clip: full.clips[0].id, atFrame: 70, newIDs: (UUID(), right)).lifting(clip: right)
            XCTAssertEqual(cut.durationFrames, 70, name)
            let pc = try await CompositionPlanner.plan(cut, media: [a.id: a]), pf = try await CompositionPlanner.plan(full, media: [a.id: a])
            let n = try await assertEndMapsIntoLastFrame(pc, name)
            XCTAssertEqual(n, 1, "\(name): one end segment")
            _ = try await assertEndMapsIntoLastFrame(pf, name + " full")
            // every output sample of the cut plan (presentation time < 70/30) is byte-identical to the uncut plan's sample at the same time
            // (the reader follows the source cadence for 25 / 29.97 fps sources, so samples are matched by time, not by count)
            let hc = try await frameHashes(pc), hf = try await frameHashes(pf)
            let limit = CMTime(value: 70, timescale: 30)
            func before(_ v: [String]) -> [String] { v.filter { e in let p = e.split(separator: ":")[0].split(separator: "/"); return CMTime(value: Int64(p[0])!, timescale: Int32(p[1])!) < limit } }
            XCTAssertFalse(hc.isEmpty, name)
            XCTAssertEqual(before(hc), hc, "\(name): no cut-plan sample at or after the end")
            XCTAssertEqual(before(hf), hc, "\(name): rendered samples before the end unchanged")
        }
    }

    func testOneFrameFinalSegmentLayersAndExportFrameCount() async throws {
        let ta = try await asset("otf-TA.mp4"), tb = try await asset("otf-TB.mp4")
        var t = try Timeline().registering(ta).registering(tb).inserting(media: ta.id).inserting(media: tb.id)   // TA [0,120) TB [120,210)
        t = try t.trimmingEnd(clip: t.clips[1].id, by: 1 - tb.frameCount)                                      // TB one frame: end 121
        XCTAssertEqual(t.durationFrames, 121)
        let p = try await CompositionPlanner.plan(t, media: [ta.id: ta, tb.id: tb])
        let n = try await assertEndMapsIntoLastFrame(p, "one-frame end")
        XCTAssertEqual(n, 1)
        // a second, transformed lane above that ends at the same frame: both layers map into their last frames
        let top = UUID(), aTop = UUID()
        var l = try Timeline().registering(ta).registering(tb).inserting(media: ta.id)
        l = try l.addingLane(.video, name: "위", id: top).movingLane(top, by: -1).addingLane(.audio, name: "B", id: aTop)
        l = try l.placing(media: tb.id, at: 30, videoLane: top, audioLane: aTop)
        let topClip = try XCTUnwrap(l.clips(inLane: top).first)
        l = try l.settingTransform(clip: topClip.id, ClipTransform(scale: 0.5, x: 100, y: 50))
        XCTAssertEqual(topClip.end, 120, "top lane ends with the base")
        XCTAssertEqual(l.durationFrames, 120)
        let pl = try await CompositionPlanner.plan(l, media: [ta.id: ta, tb.id: tb])
        let nl = try await assertEndMapsIntoLastFrame(pl, "two layers")
        XCTAssertEqual(nl, 2, "both layers end at D")
        // export: duration and frame count follow the timeline exactly
        let dest = out.appendingPathComponent("end.mp4")
        let r = await ExportService.export(p, to: .fromSavePanel(dest), sources: [ta, tb]) { _ in }
        XCTAssertEqual(r, .completed(dest))
        let exported = AVURLAsset(url: dest)
        let vts = try await exported.loadTracks(withMediaType: .video)
        let vt = try XCTUnwrap(vts.first)
        let reader = try AVAssetReader(asset: exported); let o = AVAssetReaderTrackOutput(track: vt, outputSettings: nil)
        reader.add(o); XCTAssertTrue(reader.startReading())
        var frames = 0; while let sb = o.copyNextSampleBuffer() { if CMSampleBufferGetNumSamples(sb) > 0 { frames += 1 } }
        XCTAssertEqual(frames, 121, "export frame count unchanged")
    }

    func testBlackEndsAndP1EligibilityAreKept() async throws {
        let ta = try await asset("otf-TA.mp4"), tone = try await asset("aud-wav48s.wav")
        // stored end gap (earlier rule): the end is the black instruction, the clip segment does not end at D
        let one = try Timeline().registering(ta).inserting(media: ta.id)
        let cut = try one.trimmingEnd(clip: one.clips[0].id, by: -50)   // [0,70)
        let legacy = Timeline(clips: cut.clips, audioClips: cut.audioClips, lanes: cut.lanes, media: cut.media, mediaFrames: cut.mediaFrames,
                              mediaHasAudio: cut.mediaHasAudio, mediaHasVideo: cut.mediaHasVideo, durationFrames: 100)
        let pl = try await CompositionPlanner.plan(legacy, media: [ta.id: ta])
        let nGap = try await assertEndMapsIntoLastFrame(pl, "stored gap")
        XCTAssertEqual(nGap, 0, "a black end is not changed")
        let lastIns = try XCTUnwrap(pl.videoComposition.instructions.last as? AVVideoCompositionInstruction)
        XCTAssertTrue(lastIns.layerInstructions.isEmpty, "the end gap stays a layerless black instruction")
        // audio-only end: independent sound after the video
        var a = try Timeline().registering(ta).registering(tone).inserting(media: ta.id)
        a = try a.trimmingEnd(clip: a.clips[0].id, by: -50)
        a = try a.placing(media: tone.id, at: 70, videoLane: nil, audioLane: Lane.audioID)   // after the linked sound [0,70)
        if a.durationFrames > 70 {
            let pa = try await CompositionPlanner.plan(a, media: [ta.id: ta, tone.id: tone])
            let nAudio = try await assertEndMapsIntoLastFrame(pa, "audio-only end")
            XCTAssertEqual(nAudio, 0)
        }
        // P1 adapter stays eligible for a cut end (each instruction inside one track segment)
        let right = UUID()
        let c2 = try one.splitting(clip: one.clips[0].id, atFrame: 70, newIDs: (UUID(), right)).lifting(clip: right)
        let p2 = try await CompositionPlanner.plan(c2, media: [ta.id: ta])
        let adaptation = await SharedFramePreview.adapt(p2)
        if case .ineligible(let r) = adaptation { XCTFail("P1 adapter rejected the end construction: \(r)") }
    }
}
