import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 247 (R-55): Timeline.splitTarget — selected clip, same-lane clip at the playhead, chosen lane, the single unambiguous target, and
/// no split at boundaries, in gaps, on other lanes or when ambiguous. Linked partners split together (Timeline.splitting).
final class SplitTargetTests: XCTestCase {
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var ta: MediaAsset!, tb: MediaAsset!
    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        ta = try await MediaProbe.inspect(fixtures.appendingPathComponent("otf-TA.mp4"))   // 120 frames, sound
        tb = try await MediaProbe.inspect(fixtures.appendingPathComponent("otf-TB.mp4"))   // 90 frames, sound
    }
    let v2 = UUID(), a2 = UUID()
    /// V1/A1: TA [0,120) + TB [120,210) linked pairs; V2/A2 (above): TB [30,120) linked pair.
    func layout() throws -> Timeline {
        var t = try Timeline().registering(ta).registering(tb).inserting(media: ta.id).inserting(media: tb.id)
        t = try t.addingLane(.video, name: "V2", id: v2).addingLane(.audio, name: "A2", id: a2)
        return try t.placing(media: tb.id, at: 30, videoLane: v2, audioLane: a2)
    }
    func v1(_ t: Timeline, at start: Int) throws -> Clip { try XCTUnwrap(t.clips.first { $0.lane != v2 && $0.start == start }) }

    func testSelectedClipAndSameLaneTarget() throws {
        let t = try layout()
        let a = try v1(t, at: 0), b = try v1(t, at: 120), top = try XCTUnwrap(t.clips(inLane: v2).first)
        XCTAssertEqual(t.splitTarget(selection: a.id, selectedLane: nil, at: 50), .clip(a.id), "1: selected clip contains the playhead")
        XCTAssertEqual(t.splitTarget(selection: b.id, selectedLane: nil, at: 50), .clip(a.id), "2: same-lane clip at the playhead")
        XCTAssertEqual(t.splitTarget(selection: top.id, selectedLane: nil, at: 150), .none(reason: Timeline.splitNoClipOnLane), "2: never another lane's clip")
        XCTAssertEqual(t.splitTarget(selection: b.id, selectedLane: v2, at: 50), .clip(a.id), "a selected clip wins over a chosen lane")
        // selected linked sound outside the playhead → the A1 sound at the playhead; the split takes its linked video too
        let bSound = try XCTUnwrap(t.partner(of: b.id)), aSound = try XCTUnwrap(t.partner(of: a.id))
        XCTAssertEqual(t.splitTarget(selection: bSound.id, selectedLane: nil, at: 60), .clip(aSound.id))
        let s = try t.splitting(clip: aSound.id, atFrame: 60)
        XCTAssertEqual(s.clips.filter { $0.lane != v2 }.count, 3, "linked video split together")
        XCTAssertEqual(s.audioClips.filter { $0.lane != a2 }.count, 3)
        XCTAssertEqual(s.clips(inLane: v2).count, 1, "the overlapping lane is untouched")
    }

    func testRepeatedCutAcrossEarlierPieces() throws {
        var t = try layout()
        let t0 = t
        var h = EditHistory(t)
        let a = try v1(t, at: 0)
        guard case .clip(let id) = t.splitTarget(selection: a.id, selectedLane: nil, at: 50) else { return XCTFail("first cut") }
        h.apply(try t.splitting(clip: id, atFrame: 50), focus: nil); t = h.timeline
        let left = try v1(t, at: 0), right = try v1(t, at: 50)
        XCTAssertEqual(t.splitTarget(selection: left.id, selectedLane: nil, at: 80), .clip(right.id), "selected left piece, playhead in the right piece")
        h.apply(try t.splitting(clip: right.id, atFrame: 80), focus: nil); t = h.timeline
        XCTAssertEqual(t.clips.filter { $0.lane != v2 }.map(\.start).sorted(), [0, 50, 80, 120])
        XCTAssertEqual(t.splitTarget(selection: left.id, selectedLane: nil, at: 50), .none(reason: Timeline.splitNoClipOnLane), "existing boundary: no split")
        h.undo(); XCTAssertEqual(h.timeline.clips.filter { $0.lane != v2 }.count, 3)
        h.undo(); XCTAssertEqual(h.timeline, t0, "undo restores the original timeline exactly")
        h.redo(); h.redo(); XCTAssertEqual(h.timeline, t, "redo restores both cuts")
    }

    func testBoundariesGapsLanesAndAmbiguity() throws {
        let t = try layout()
        let a = try v1(t, at: 0), b = try v1(t, at: 120), top = try XCTUnwrap(t.clips(inLane: v2).first)
        for f in [0, 120, 210] { XCTAssertEqual(t.splitTarget(selection: a.id, selectedLane: nil, at: f), .none(reason: Timeline.splitNoClipOnLane), "boundary \(f)") }
        // chosen lane without a selected clip
        XCTAssertEqual(t.splitTarget(selection: nil, selectedLane: v2, at: 50), .clip(top.id))
        XCTAssertEqual(t.splitTarget(selection: nil, selectedLane: v2, at: 150), .none(reason: Timeline.splitNoClipOnLane), "chosen lane only")
        let sub = try t.addingLane(.subtitle, name: "T")
        let subLane = try XCTUnwrap(sub.lanes.first { $0.kind == .subtitle }).id
        XCTAssertEqual(sub.splitTarget(selection: nil, selectedLane: subLane, at: 50), .none(reason: Timeline.splitNoClipOnLane), "a subtitle lane has no clip target")
        // neither: one linked pair at the playhead → its video clip; two lanes → ambiguous, nothing chosen
        XCTAssertEqual(t.splitTarget(selection: nil, selectedLane: nil, at: 150), .clip(b.id))
        XCTAssertEqual(t.splitTarget(selection: nil, selectedLane: nil, at: 50), .none(reason: Timeline.splitAmbiguous))
        XCTAssertEqual(t.splitTarget(selection: UUID(), selectedLane: nil, at: 150), .clip(b.id), "a stale selection counts as none")
        // gap: lift TB on V1 → nothing at 150 on V1
        let gap = try t.lifting(clip: b.id)
        XCTAssertEqual(gap.splitTarget(selection: a.id, selectedLane: nil, at: 150), .none(reason: Timeline.splitNoClipOnLane), "gap")
        XCTAssertEqual(Timeline().splitTarget(selection: nil, selectedLane: nil, at: 0), .none(reason: Timeline.splitNoClip))
        // unlinked sound selected: only that sound lane is used
        let unl = try t.unlinking(clip: a.id)
        let aSound = try XCTUnwrap(unl.audioClips.first { $0.lane != a2 && $0.start == 0 })
        XCTAssertEqual(unl.splitTarget(selection: aSound.id, selectedLane: nil, at: 40), .clip(aSound.id))
        let s = try unl.splitting(clip: aSound.id, atFrame: 40)
        XCTAssertEqual(s.clips.filter { $0.lane != v2 }.count, 2, "unlinked: the video is not split")
    }

    /// Owner refinement 2026-12-08 (rule 5): a selected Spectrum is never split; its bound sound at the playhead is the target (linked video
    /// split with it), else rules 3 / 4 as if nothing were selected (a Spectrum lane is not a clip lane); ambiguous → nothing.
    func testSelectedSpectrumResolvesClipTarget() throws {
        var t = try layout()
        let a = try v1(t, at: 0), b = try v1(t, at: 120), top = try XCTUnwrap(t.clips(inLane: v2).first)
        let aSound = try XCTUnwrap(t.partner(of: a.id))
        t = try t.addingSpectrum(fromAudioClip: aSound.id, newLaneName: "S")
        let item = try XCTUnwrap(t.spectra.first)
        XCTAssertEqual(t.splitTarget(selection: item.id, selectedLane: nil, at: 50), .clip(aSound.id), "bound sound at the playhead (V2 also has a clip there)")
        XCTAssertEqual(t.splitTarget(selection: item.id, selectedLane: item.lane, at: 50), .clip(aSound.id))
        let s = try t.splitting(clip: aSound.id, atFrame: 50)
        XCTAssertEqual(s.spectra, t.spectra, "the Spectrum item itself is not split, moved or retimed")
        XCTAssertEqual(s.clips.filter { $0.lane != v2 }.count, 3, "linked video split with its sound")
        XCTAssertEqual(s.clips(inLane: v2), t.clips(inLane: v2), "the overlapping lane is untouched")
        XCTAssertEqual(s.clips(inLane: a2), t.clips(inLane: a2))
        // repeated cut: the piece of the bound sound that contains the playhead (pieces keep the lineage key)
        let right = try XCTUnwrap(s.audioClips.first { $0.lane != a2 && $0.start == 50 })
        XCTAssertEqual(s.splitTarget(selection: item.id, selectedLane: nil, at: 80), .clip(right.id))
        // boundaries: nothing at 0 / 50 / 120
        for f in [0, 120] { XCTAssertEqual(t.splitTarget(selection: item.id, selectedLane: nil, at: f), .none(reason: Timeline.splitNoClip), "boundary \(f)") }
        // piece boundary of the bound sound: rule 4 as if nothing were selected — V2's clip is the only clip strictly at 50, so it is the target
        XCTAssertEqual(s.splitTarget(selection: item.id, selectedLane: nil, at: 50), .clip(top.id), "piece boundary → single unambiguous target")
        XCTAssertEqual(s.splitTarget(selection: item.id, selectedLane: nil, at: 120), .none(reason: Timeline.splitNoClip), "boundary of every clip")
        // bound sound not at the playhead → rules 3 / 4
        XCTAssertEqual(t.splitTarget(selection: item.id, selectedLane: nil, at: 150), .clip(b.id), "single unambiguous target")
        XCTAssertEqual(t.splitTarget(selection: item.id, selectedLane: v2, at: 150), .none(reason: Timeline.splitNoClipOnLane), "chosen clip lane only")
        // unbound Spectrum (no source key) at an overlap → ambiguous; with a chosen clip lane → that lane
        let u = try t.addingSpectrum(lane: item.lane, at: 200, length: 5, sourceKey: nil)
        let free = try XCTUnwrap(u.spectra.first { $0.sourceKey == nil })
        XCTAssertEqual(u.splitTarget(selection: free.id, selectedLane: nil, at: 50), .none(reason: Timeline.splitAmbiguous))
        XCTAssertEqual(u.splitTarget(selection: free.id, selectedLane: v2, at: 50), .clip(top.id))
    }
}
