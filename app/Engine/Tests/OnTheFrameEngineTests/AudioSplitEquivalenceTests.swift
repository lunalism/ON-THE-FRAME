import AVFoundation
import Foundation
@testable import OnTheFrameEngine
import OTFDevSupport
import XCTest

/// Task 247 (R-52): decoded PCM of audio-inclusive Split, with a reproducibility control.
/// The structural proof (identical planned audio inputs) is RenderEquivalenceTests.testPlannedAudioInputsAreIdenticalForSoundSplit.
/// Here the preview PCM (audio-mix reader = the AVPlayerItem input, 48 kHz stereo float) is decoded: the unsplit plan twice (control)
/// and the split plan once, in the planner default (`.continuation`) and, for the record, with the pre-task-247 planning (`.off`).
/// T247 session E2 showed the same plan read twice is NOT always identical (a video file's AAC sound; one 44.1 kHz run differed in
/// length), so an exact comparison is decisive only when the control reproduces. Rule (exact, no tolerance):
///   control reproduces → split PCM must equal the unsplit PCM exactly (count, channels, every sample);
///   control does not reproduce → recorded as NOT DECISIVE (`AUDIOPCM|…|control-not-reproducible`), never counted as a pass.
/// Each case's result line: `AUDIOPCM|case|mode|control …|split …`.
final class AudioSplitEquivalenceTests: XCTestCase {
    var fixtures: URL { ExportEndToEndTests.root.appendingPathComponent("fixtures") }
    func asset(_ name: String) async throws -> MediaAsset { try await MediaProbe.inspect(fixtures.appendingPathComponent(name)) }
    override func setUp() async throws { try await DevFixtures.ensureAll(in: fixtures) }

    struct Case { let name: String; let unsplit: Timeline; let split: Timeline; let media: [UUID: MediaAsset] }

    func cases() async throws -> [Case] {
        var out: [Case] = []
        let ta = try await asset("otf-TA.mp4"), wav = try await asset(AudioFixture.wav.file), aiff = try await asset(AudioFixture.aiff.file)
        let aac = try await asset(AudioFixture.aac.file), alac = try await asset(AudioFixture.alac.file)
        do {   // linked video + sound, start trimmed by 10, gain 80, fades 12, three splits
            var t = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
            t = try t.trimmingStart(clip: t.clips[0].id, by: 10)
            t = try t.settingClipAudio(clip: try XCTUnwrap(t.audioClips.first).id, volumePercent: 80, fadeInFrames: 12, fadeOutFrames: 12)
            let v = t.clips[0]
            var s = try t.splitting(clip: v.id, atFrame: v.start + 37)
            s = try s.splitting(clip: try XCTUnwrap(s.clips.first { $0.start == v.start + 37 }).id, atFrame: v.start + 71)
            s = try s.splitting(clip: try XCTUnwrap(s.clips.first { $0.start == v.start }).id, atFrame: v.start + 15)
            out.append(Case(name: "linked-TA-trim10-gain80-fades-3splits", unsplit: t, split: s, media: [ta.id: ta]))
        }
        for (a, label) in [(wav, "wav48s"), (aiff, "aiff441m-mono"), (aac, "aac48s"), (alac, "alac441s")] {
            var t = try Timeline().registering(a).placing(media: a.id, at: 5, videoLane: nil, audioLane: Lane.audioID)
            t = try t.trimming(clip: try XCTUnwrap(t.audioClips.first).id, sourceIn: 7, length: min(40, a.frameCount - 7))
            let c = try XCTUnwrap(t.audioClips.first)
            var s = try t.splitting(clip: c.id, atFrame: c.start + c.length / 2)
            s = try s.splitting(clip: try XCTUnwrap(s.audioClips.first { $0.start == c.start }).id, atFrame: c.start + c.length / 4)
            out.append(Case(name: "independent-\(label)-offset7-2splits", unsplit: t, split: s, media: [a.id: a]))
        }
        do {   // overlapping sound on two lanes; only the first is split
            let b = UUID()
            var t = try Timeline().registering(wav).registering(aac).placing(media: wav.id, at: 0, videoLane: nil, audioLane: Lane.audioID)
            t = try t.addingLane(.audio, name: "B", id: b).placing(media: aac.id, at: 10, videoLane: nil, audioLane: b)
            let s = try t.splitting(clip: try XCTUnwrap(t.audioClips.first { $0.mediaID == wav.id }).id, atFrame: 23)
            out.append(Case(name: "overlap-two-lanes-wav-split", unsplit: t, split: s, media: [wav.id: wav, aac.id: aac]))
        }
        do {   // Spectrum bound to the linked sound
            var t = try Timeline().registering(ta).placing(media: ta.id, at: 0, videoLane: Lane.videoID, audioLane: Lane.audioID)
            t = try t.addingSpectrum(fromAudioClip: t.audioClips[0].id, newLaneName: "S")
            let s = try t.splitting(clip: t.clips[0].id, atFrame: 50)
            XCTAssertEqual(s.spectra, t.spectra, "split keeps the Spectrum item")
            out.append(Case(name: "spectrum-linked-TA", unsplit: t, split: s, media: [ta.id: ta]))
        }
        return out
    }

    func pcm(_ t: Timeline, _ media: [UUID: MediaAsset], _ mode: CompositionPlanner.SoundJoin) async throws -> AudioMixExportTests.Stereo {
        try await CompositionPlanner.$soundJoin.withValue(mode) {
            try await AudioMixExportTests.decodePreview(try await CompositionPlanner.plan(t, media: media))
        }
    }
    func diff(_ a: AudioMixExportTests.Stereo, _ b: AudioMixExportTests.Stereo) -> String {
        guard a.l.count == b.l.count, a.r.count == b.r.count else { return "count \(a.l.count)/\(b.l.count)" }
        var n = 0, f: Int?, m: Float = 0
        for (x, y) in [(a.l, b.l), (a.r, b.r)] { for i in 0..<x.count where x[i] != y[i] { n += 1; if f == nil { f = i }; m = max(m, abs(x[i] - y[i])) } }
        return n == 0 ? "identical (\(a.l.count) samples x2)" : "differs \(n) first \(f!) max \(m)"
    }
    func same(_ a: AudioMixExportTests.Stereo, _ b: AudioMixExportTests.Stereo) -> Bool { a.l == b.l && a.r == b.r }

    func testSplitPCMWithReproducibilityControl() async throws {
        var decisive = 0, notDecisive: [String] = []
        for c in try await cases() {
            XCTAssertNotEqual(c.unsplit, c.split, c.name)
            XCTAssertTrue(Timeline.renderEquivalent(c.unsplit, c.split), c.name)
            for mode in [CompositionPlanner.SoundJoin.continuation, .off] {
                let u0 = try await pcm(c.unsplit, c.media, mode), u1 = try await pcm(c.unsplit, c.media, mode), s = try await pcm(c.split, c.media, mode)
                let control = same(u0, u1)
                print("AUDIOPCM|\(c.name)|\(mode)|control \(diff(u0, u1))|split \(diff(u0, s))\(control ? "" : "|control-not-reproducible")")
                guard mode == .continuation else { continue }   // `.off` is recorded only
                XCTAssertGreaterThan(u0.l.count, 0, c.name)
                if control {
                    decisive += 1
                    XCTAssertTrue(same(u0, s), "\(c.name): split PCM \(diff(u0, s))")
                } else { notDecisive.append(c.name) }
            }
        }
        print("AUDIOPCM|summary|decisive \(decisive)|not decisive \(notDecisive.count) \(notDecisive)")
        XCTAssertGreaterThan(decisive, 0, "no case had a reproducible control: the PCM comparison decided nothing")
    }
}
