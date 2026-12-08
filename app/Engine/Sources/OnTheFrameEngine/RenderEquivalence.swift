import Foundation

// task 246 (R-52, owner approval 2026-12-08): conservative render-equivalence contract for the Preview fast path.
//
// Two timelines are render-equivalent here only when, by construction of the planner inputs, they describe the same rendered output:
// - every non-clip input is identical: lanes (order, kind, mute, volume), media registration and catalog, frame counts, track flags,
//   duration, subtitles and Spectrum items (ids, ranges, source keys, styles);
// - the clips, after removing identity-only fields (clip id, link id) and merging adjacent pieces that are an exact continuation of each
//   other, are identical. Two pieces x, y on the same lane are merged only when ALL hold:
//     same media, not a still image, y.start == x.end, y.sourceIn == x.sourceIn + x.length (continuous source time),
//     same Transform, same volume and mute, no fade ramp at the joint (x has no fade-out, y has no fade-in), the merged audio value
//     splits back exactly into (x.audio, y.audio) by ClipAudio.split, and — on audio lanes — the same lineage key (Spectrum binding).
// Task 246 (owner decision 2026-12-08 after Engine session E2): sound pieces did not merge, so any split that touched a sound clip fell
// back. Task 247 (owner approval 2026-12-08, R-52): the E2 PCM difference was not decisive (the same plan read twice also differs for a
// video file's sound, T247 session E2 control). The planner now plans an exact sound continuation (CompositionPlanner.continues: same
// media, contiguous, same volume and mute, no fade at the joint) as ONE insert with one joined ramp, so a split sound clip plans the same
// audio inputs as the unsplit clip; sound pieces therefore merge here under the same conditions (plus the same lineage key).
// Anything else (still images, a fade across the joint, transforms that differ, unknown fields) is NOT equivalent, so the caller keeps
// the existing reconstruction / still-cover path. The contract is about planner inputs; frame / PCM / export equality of the planner's
// output for these cases is verified separately (RenderEquivalenceTests), not assumed.
public extension Timeline {
    static func renderEquivalent(_ a: Timeline, _ b: Timeline) -> Bool {
        guard a.lanes == b.lanes, a.media == b.media, a.mediaCatalog == b.mediaCatalog, a.mediaFrames == b.mediaFrames,
              a.mediaHasAudio == b.mediaHasAudio, a.mediaHasVideo == b.mediaHasVideo, a.durationFrames == b.durationFrames,
              a.subtitles == b.subtitles, a.spectra == b.spectra else { return false }
        return a.renderCanonicalPieces() == b.renderCanonicalPieces()
    }
}

/// One maximal continuous piece of rendered source (identity-only fields removed).
struct RenderCanonicalPiece: Equatable {
    let audioLane: Bool
    let lane: UUID
    let mediaID: UUID
    let start: Int
    let sourceIn: Int
    let length: Int
    let transform: ClipTransform
    let audio: ClipAudio
    let lineage: UUID?
    let still: Bool
}

extension Timeline {
    /// Canonical pieces, lane by lane in lane order, by start within a lane.
    func renderCanonicalPieces() -> [RenderCanonicalPiece] {
        let firstVideo = lanes.first { $0.kind == .video }?.id, firstAudio = lanes.first { $0.kind == .audio }?.id
        func piece(_ c: Clip, audioLane: Bool) -> RenderCanonicalPiece {
            RenderCanonicalPiece(audioLane: audioLane, lane: c.lane ?? (audioLane ? firstAudio : firstVideo) ?? UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
                                 mediaID: c.mediaID, start: c.start, sourceIn: c.sourceIn, length: c.length, transform: c.effectiveTransform,
                                 audio: c.effectiveAudio, lineage: audioLane ? c.lineageKey : nil, still: isStillImage(c.mediaID))
        }
        let all = clips.map { piece($0, audioLane: false) } + audioClips.map { piece($0, audioLane: true) }
        let order = Dictionary(uniqueKeysWithValues: lanes.enumerated().map { ($1.id, $0) })
        let sorted = all.sorted { (order[$0.lane] ?? Int.max, $0.start) < (order[$1.lane] ?? Int.max, $1.start) }
        var out: [RenderCanonicalPiece] = []
        for p in sorted {
            if let x = out.last, let m = Self.merged(x, p) { out[out.count - 1] = m } else { out.append(p) }
        }
        return out
    }

    static func merged(_ x: RenderCanonicalPiece, _ y: RenderCanonicalPiece) -> RenderCanonicalPiece? {
        guard x.audioLane == y.audioLane, x.lane == y.lane, x.mediaID == y.mediaID, !x.still, !y.still,
              y.start == x.end, y.sourceIn == x.sourceIn + x.length, x.transform == y.transform, x.lineage == y.lineage,
              x.audio.volumePercent == y.audio.volumePercent, x.audio.muted == y.audio.muted,
              x.audio.fadeOut.isNone, y.audio.fadeIn.isNone else { return nil }
        let total = x.length + y.length
        let m = ClipAudio(volumePercent: x.audio.volumePercent, muted: x.audio.muted, fadeIn: x.audio.fadeIn, fadeOut: y.audio.fadeOut)
        guard m.isValid(length: total) else { return nil }
        let parts = m.split(at: x.length, length: total)
        guard parts.left == x.audio, parts.right == y.audio else { return nil }
        return RenderCanonicalPiece(audioLane: x.audioLane, lane: x.lane, mediaID: x.mediaID, start: x.start, sourceIn: x.sourceIn, length: total,
                                    transform: x.transform, audio: m, lineage: x.lineage, still: false)
    }
}

private extension RenderCanonicalPiece { var end: Int { start + length } }
