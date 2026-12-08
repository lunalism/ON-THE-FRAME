import AVFoundation
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 246 (R-53, revised D-020): an edit never leaves unused trailing duration. Effective content end = video / image clips, linked and
/// independent sound, subtitles and Spectrum items (registered but unused media do not count). Internal gaps, positions and ripple
/// behaviour are unchanged; a tail that already existed (a project saved under the earlier rule) is left alone, also on open.
final class TimelineEndTests: XCTestCase {
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    var ta: MediaAsset!, tb: MediaAsset!
    override func setUp() async throws {
        try await DevFixtures.ensureAll(in: fixtures)
        ta = try await MediaProbe.inspect(fixtures.appendingPathComponent("otf-TA.mp4"))   // 120 frames, sound
        tb = try await MediaProbe.inspect(fixtures.appendingPathComponent("otf-TB.mp4"))   // 90 frames, sound
    }
    func fresh() -> Timeline { Timeline().registering(ta).registering(tb) }

    func testLongRemovedThenShortImportedEndsAtShort() async throws {
        var t = try fresh().placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        XCTAssertEqual(t.durationFrames, 120)
        t = try t.lifting(clip: t.clips[0].id)
        XCTAssertEqual(t.durationFrames, 0); XCTAssertTrue(t.clips.isEmpty && t.audioClips.isEmpty); XCTAssertTrue(t.isValid)
        XCTAssertEqual(t.media.count, 2, "registered media stay registered and do not count")
        t = try t.placing(media: tb.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        XCTAssertEqual(t.durationFrames, 90)
        let plan = try await CompositionPlanner.plan(t, media: [ta.id: ta, tb.id: tb])
        XCTAssertEqual(plan.durationFrames, 90, "playback and export use the same end")
        XCTAssertEqual(plan.settings.nearestFrame(plan.composition.duration), 90)
    }

    func testLastClipDeleteAndShortenFollowContent() throws {
        var t = try fresh().inserting(media: ta.id).inserting(media: tb.id)   // TA [0,120) TB [120,210)
        XCTAssertEqual(t.durationFrames, 210)
        t = try t.lifting(clip: t.clips[1].id)
        XCTAssertEqual(t.durationFrames, 120)
        t = try t.trimmingEnd(clip: t.clips[0].id, by: -30)
        XCTAssertEqual(t.durationFrames, 90); XCTAssertEqual(t.gaps, [])
    }

    func testMiddleDeleteKeepsGapPositionsAndEnd() throws {
        var t = try fresh().inserting(media: ta.id).inserting(media: tb.id).inserting(media: ta.id)   // [0,120) [120,210) [210,330)
        let last = t.clips[2]
        t = try t.lifting(clip: t.clips[1].id)
        XCTAssertEqual(t.durationFrames, 330); XCTAssertEqual(t.gaps, [120..<210])
        XCTAssertEqual(t.clip(last.id)?.start, 210, "relative positions unchanged")
        XCTAssertEqual(t.audioClips.count, 2, "linked sound removed with its video, others unchanged")
    }

    func testRemainingSoundSubtitleAndSpectrumKeepTheEnd() throws {
        var t = try fresh().placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        t = try t.placing(media: tb.id, at: 150, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let tbVideo = try XCTUnwrap(t.clips.first { $0.start == 150 }).id
        t = try t.unlinking(clip: tbVideo)
        t = try t.lifting(clip: tbVideo)   // independent sound [150,240) remains
        XCTAssertEqual(t.durationFrames, 240); XCTAssertEqual(t.audioClips.count, 2)
        let video = t.clips[0].id
        t = try t.lifting(clip: video)
        XCTAssertEqual(t.durationFrames, 240, "longer independent sound is not truncated")
        XCTAssertEqual(t.audioClips.map(\.end), [240])
        t = try t.addingLane(.subtitle, name: "T")
        let sl = try XCTUnwrap(t.lanes.first { $0.kind == .subtitle })
        t = try t.addingSubtitle(lane: sl.id, at: 200, length: 200, text: "end")   // [200,400)
        t = try t.addingLane(.spectrum, name: "S")
        let pl = try XCTUnwrap(t.lanes.first { $0.kind == .spectrum })
        t = try t.addingSpectrum(lane: pl.id, at: 100, length: 260, sourceKey: t.audioClips[0].lineageKey)   // [100,360)
        XCTAssertEqual(t.durationFrames, 400)
        t = try t.lifting(clip: t.audioClips[0].id)
        XCTAssertEqual(t.durationFrames, 400, "subtitle still ends at 400")
        t = try t.liftingSubtitle(t.subtitles[0].id)
        XCTAssertEqual(t.durationFrames, 360, "Spectrum ends at 360")
        t = try t.liftingSpectrum(t.spectra[0].id)
        XCTAssertEqual(t.durationFrames, 0); XCTAssertTrue(t.isValid)
    }

    func testLegacyTailIsPreservedOnEditAndOpen() throws {
        let one = try fresh().placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
        let legacy = Timeline(clips: one.clips, audioClips: one.audioClips, lanes: one.lanes, media: one.media, mediaFrames: one.mediaFrames,
                              mediaHasAudio: one.mediaHasAudio, mediaHasVideo: one.mediaHasVideo, durationFrames: 500)
        XCTAssertEqual(legacy.durationFrames, 500); XCTAssertEqual(legacy.contentEnd, 120)
        let data = try ProjectFile.encode(legacy, projectID: UUID(), settings: .m1, bookmarks: [:], projectURL: nil)
        let reopened = try ProjectFile.decode(data).timeline
        XCTAssertEqual(reopened.durationFrames, 500, "no silent rewrite on open")
        let edited = try reopened.lifting(clip: reopened.clips[0].id)
        XCTAssertEqual(edited.durationFrames, 500, "an existing tail stays under the earlier rule")
        let shortened = try reopened.trimmingEnd(clip: reopened.clips[0].id, by: -20)
        XCTAssertEqual(shortened.durationFrames, 480, "ripple semantics unchanged")
    }

    func testUndoRedoAndSaveReopen() throws {
        let t0 = try fresh().inserting(media: ta.id).inserting(media: tb.id)
        var h = EditHistory(t0)
        h.apply(try t0.lifting(clip: t0.clips[1].id), focus: nil)
        XCTAssertEqual(h.timeline.durationFrames, 120)
        h.undo(); XCTAssertEqual(h.timeline.durationFrames, 210); XCTAssertEqual(h.timeline, t0)
        h.redo(); XCTAssertEqual(h.timeline.durationFrames, 120)
        let data = try ProjectFile.encode(h.timeline, projectID: UUID(), settings: .m1, bookmarks: [:], projectURL: nil)
        let back = try ProjectFile.decode(data).timeline
        XCTAssertEqual(back.durationFrames, 120); XCTAssertEqual(back.clips, h.timeline.clips)
    }

    func testEmptyAndExactFrameArithmetic() throws {
        var t = try fresh().inserting(media: ta.id)
        t = try t.splitting(clip: t.clips[0].id, atFrame: 47)
        XCTAssertEqual(t.durationFrames, 120)
        t = try t.lifting(clip: t.clips[1].id)
        XCTAssertEqual(t.durationFrames, 47, "exact frame end")
        t = try t.lifting(clip: t.clips[0].id)
        XCTAssertEqual(t.durationFrames, 0); XCTAssertEqual(t.contentEnd, 0); XCTAssertTrue(t.isValid)
    }
}
