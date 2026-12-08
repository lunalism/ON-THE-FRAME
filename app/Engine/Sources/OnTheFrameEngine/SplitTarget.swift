import Foundation

// Task 247 (R-55, owner approval 2026-12-08): deterministic target of Split at the playhead (Cmd+K) for video / sound clips.
// A clip "contains" frame f only strictly inside it (start < f < end): at a clip boundary or in a gap nothing is split.
//   1. The selected clip contains the playhead → that clip.
//   2. The selected clip does not contain it → the clip on the SAME lane that contains it (if any); never a clip on another lane.
//   3. No selected clip but an explicitly chosen lane (lane header) → the clip on that lane that contains it (if any).
//   4. Neither → only when exactly one target exists at the playhead (a linked video/sound pair counts as one target, split together)
//      is it used; otherwise (no clip, or clips on several lanes) nothing is split — no arbitrary clip is chosen.
//   5. (owner refinement 2026-12-08) A selected Spectrum item is never split itself: the target is the clip of its bound sound (same
//      lineage key as the item's source key) that contains the playhead, if exactly one; otherwise rules 3 / 4 as if nothing were selected
//      (a chosen Spectrum / subtitle lane is not a clip lane and is ignored for rule 3). Ambiguous → nothing is split.
// Linked partners keep the existing semantics: Timeline.splitting splits the partner with the target. Subtitles keep their own path
// (the caller handles a selected subtitle before asking for a clip target).
public enum SplitTarget: Equatable, Sendable {
    case clip(UUID)
    /// Nothing to split; `reason` is the owner-facing (Korean) status text.
    case none(reason: String)
}

public extension Timeline {
    static let splitNoClipOnLane = "재생 헤드 위치의 같은 레인에 나눌 클립이 없습니다(클립 경계나 빈 곳에서는 나누지 않습니다)."
    static let splitAmbiguous = "재생 헤드 위치에 여러 레인의 클립이 있습니다. 나눌 클립이나 레인을 먼저 고르세요."
    static let splitNoClip = "나눌 클립이 없습니다."

    func splitTarget(selection: UUID?, selectedLane: UUID?, at f: Int) -> SplitTarget {
        func inside(_ c: Clip) -> Bool { c.start < f && f < c.end }
        func onLane(_ lane: UUID) -> [Clip] { clips(inLane: lane).filter(inside) }
        if let id = selection, let item = spectrum(id) {
            if let key = item.sourceKey {
                let bound = audioClips.filter { $0.lineageKey == key && inside($0) }
                if bound.count == 1 { return .clip(bound[0].id) }
            }
            let clipLane = selectedLane.flatMap { laneInfo($0) }.map { $0.kind == .video || $0.kind == .audio } ?? false
            return splitTarget(selection: nil, selectedLane: clipLane ? selectedLane : nil, at: f)
        }
        if let id = selection, let sel = clip(id) {
            if inside(sel) { return .clip(sel.id) }
            guard let lane = sel.lane else { return .none(reason: Self.splitNoClipOnLane) }
            let c = onLane(lane)
            return c.count == 1 ? .clip(c[0].id) : .none(reason: Self.splitNoClipOnLane)
        }
        if let lane = selectedLane, let info = laneInfo(lane) {
            guard info.kind == .video || info.kind == .audio else { return .none(reason: Self.splitNoClipOnLane) }
            let c = onLane(lane)
            return c.count == 1 ? .clip(c[0].id) : .none(reason: Self.splitNoClipOnLane)
        }
        let candidates = (clips + audioClips).filter(inside)
        guard !candidates.isEmpty else { return .none(reason: Self.splitNoClip) }
        // one target = one clip, or one linked pair (the video clip of the pair is the target; the partner is split with it)
        var groups: [Set<UUID>] = []
        for c in candidates {
            let key: Set<UUID> = Set([c.id] + (partner(of: c.id).map { [$0.id] } ?? []))
            if !groups.contains(where: { !$0.isDisjoint(with: key) }) { groups.append(key) }
        }
        guard groups.count == 1 else { return .none(reason: Self.splitAmbiguous) }
        let pick = candidates.first { lane(of: $0.id) == .video } ?? candidates[0]
        return .clip(pick.id)
    }
}
