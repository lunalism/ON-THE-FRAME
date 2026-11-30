"""shared-playback-v3 offline validator (SP-EXPORT-E4D-SHARED-PLAYBACK-V3-OFFLINE-VALIDATOR-151; v3.1 owner-approved
clarifications SP-EXPORT-E4D-SHARED-PLAYBACK-V3-FINALIZATION-AND-RUNTIME-PREP-152: start-frame carry-forward conditions,
END_BOUNDARY_UNRESOLVED, host-clock regression as evidence integrity; v3.2 pre-runtime corrections
SP-EXPORT-E4D-V3-STORAGE-RECOVERY-AND-RUNTIME-HARDENING-154: S05 sequential-supersession consistency, required supersession
must be exercised, after-close observation evidence).

Classifies RECORDED playback acquisition evidence under the owner-approved shared-playback-v3 contract
(docs/diagnostics/SHARED-PLAYBACK-V3.md). Python standard library only. Deterministic. Independent of AVFoundation,
the macOS app, Swift sources, Xcode products and live polling.

It validates acquired video-output evidence under controlled conditions. It does NOT prove physical screen presentation,
production playback correctness, cross-display colour correctness, export acceptance, performance or release readiness.

Structure: (1) input validation  (2) exact rational time  (3) lifecycle segmentation  (4) A-E domain evaluation
           (5) aggregate verdict  (6) reporting.  Adapters for historical traces live in adapters.py.
"""
import json, math
from fractions import Fraction

VERSION = "shared-playback-v3.2"
SCHEMA = "shared-playback-v3-evidence/1"

# ---------------------------------------------------------------------------------------------------------------- (1) input
class InputError(Exception):
    """Malformed or unsupported evidence. Fails closed (V3_INPUT_INVALID); never a playback finding."""

INT64_MAX = 2 ** 63 - 1
INT32_MAX = 2 ** 31 - 1
EVENT_KINDS = {"seekRequested", "seekCompleted", "playCommand", "pauseCommand", "endOfItem", "observedState", "info", "pausedTargetWaitEnd",
               "contextInvalidated"}                                   # v3.1: item replacement / media change / edit / render-config change
INVALIDATION_REASONS = {"itemReplaced", "mediaChanged", "edit", "renderConfigChanged", "other"}
# v3.1 per-context requirement overrides (declared in the evidence before evaluation; see contract §12.7)
REQUIREMENT_KEYS = {"fullPlayback", "completionRequired", "paritySamplePlan", "terminalAcquisitionLimit", "pausedSeekTargetRequired", "backwardSeekRequired",
                    "restartRequired", "requiredPlayTransitions", "supersessionRequired", "seekParityTargets",
                    "afterCloseRequired"}                              # v3.2
PLAY_TRANSITIONS = {"afterPausedSeek", "resume", "seekWhilePlaying"}
ACQ_MANDATORY = ["requested", "returned", "hasNew", "sid", "frameCode", "format", "width", "height", "attachments", "roiHash", "rois"]

def _is_int(x):
    return isinstance(x, int) and not isinstance(x, bool)

def _need(d, key, what):
    if not isinstance(d, dict) or key not in d:
        raise InputError(f"{what}: missing '{key}'")
    return d[key]

# ---------------------------------------------------------------------------------------------------------------- (2) time
def parse_time(x, what, cmtime=True):
    """Exact rational time. Accepts "n/d", {"value": n, "timescale": d} or [n, d] with integers only (CMTime ranges:
    |n| <= int64, 0 < d <= int32). Floats, booleans, zero/negative timescales and out-of-range integers are rejected
    (never repaired). Python integers are arbitrary precision, so the arithmetic cannot silently overflow.
    cmtime=False is used only for host-clock durations (e.g. maxPollGap), which are not CMTime values."""
    if isinstance(x, str):
        parts = x.split("/")
        if len(parts) != 2:
            raise InputError(f"{what}: time '{x}' is not n/d")
        try:
            n, d = int(parts[0]), int(parts[1])
        except ValueError:
            raise InputError(f"{what}: time '{x}' is not integer n/d")
        if parts[0].strip() != parts[0] or parts[1].strip() != parts[1] or "+" in x or parts[1].startswith("-"):
            raise InputError(f"{what}: time '{x}' has an unsupported representation")
    elif isinstance(x, dict) and set(x) >= {"value", "timescale"}:
        n, d = x["value"], x["timescale"]
    elif isinstance(x, (list, tuple)) and len(x) == 2:
        n, d = x
    else:
        raise InputError(f"{what}: unsupported time representation {x!r}")
    if not (_is_int(n) and _is_int(d)):
        raise InputError(f"{what}: time components must be integers, got {x!r}")
    if d <= 0:
        raise InputError(f"{what}: timescale must be positive, got {d}")
    if cmtime and (abs(n) > INT64_MAX or d > INT32_MAX):
        raise InputError(f"{what}: time {n}/{d} outside the supported CMTime range")
    return Fraction(n, d)

def fmt(t):
    return f"{t.numerator}/{t.denominator}" if isinstance(t, Fraction) else str(t)

class Grid:
    """Constant frame rate p/q frames per second; frame k covers the half-open interval [k*q/p, (k+1)*q/p)."""
    def __init__(self, rate, count):
        if not (isinstance(rate, (list, tuple)) and len(rate) == 2 and all(_is_int(v) and v > 0 for v in rate)):
            raise InputError(f"scope.frameRate must be [p, q] positive integers, got {rate!r}")
        if not (_is_int(count) and count > 0):
            raise InputError(f"scope.frameCount must be a positive integer, got {count!r}")
        self.p, self.q, self.count = rate[0], rate[1], count
        self.duration = Fraction(count * self.q, self.p)
    def start(self, k): return Fraction(k * self.q, self.p)
    def end(self, k): return Fraction((k + 1) * self.q, self.p)
    def index(self, t):
        """Frame whose interval contains t (floor). Exact."""
        return math.floor(t * self.p / self.q)
    def aligned(self, t):
        return (t * self.p / self.q).denominator == 1
    def frame_of_pts(self, t):
        """Returned presentation time -> frame index, or None when not on the frame grid."""
        return int(t * self.p / self.q) if self.aligned(t) else None

# ---------------------------------------------------------------------------------------------------------------- findings
ORDER = ["FAULT", "INCOMPLETE", "REVIEW", "OK"]
def worst(states):
    return min(states, key=ORDER.index) if states else "OK"

class Findings:
    def __init__(self):
        self.items = []
    def add(self, domain, status, code, detail, seqs=None, span=None):
        f = {"domain": domain, "status": status, "code": code, "detail": detail, "seqs": list(seqs or [])}
        if span is not None:
            f["span"] = list(span)                     # seq range a segment-level conclusion depends on
        self.items.append(f)
    def status(self, domain):
        return worst([f["status"] for f in self.items if f["domain"] == domain])
    def codes(self, domain=None):
        return sorted({f["code"] for f in self.items if domain is None or f["domain"] == domain})

# ---------------------------------------------------------------------------------------------------------------- scope
class Scope:
    def __init__(self, s):
        if not isinstance(s, dict):
            raise InputError("scope must be an object")
        self.grid = Grid(_need(s, "frameRate", "scope"), _need(s, "frameCount", "scope"))
        if "duration" in s and parse_time(s["duration"], "scope.duration") != self.grid.duration:
            raise InputError(f"scope.duration {s['duration']} != frameCount * frame duration {fmt(self.grid.duration)}")
        self.identity = s.get("identity")            # {"sid": int, "modulo": int} fixture-specific; None = not checked
        if self.identity is not None and not (_is_int(self.identity.get("sid")) and _is_int(self.identity.get("modulo")) and self.identity["modulo"] > 0):
            raise InputError("scope.identity must be {sid:int, modulo:int>0}")
        self.format, self.width, self.height, self.attachments = s.get("format"), s.get("width"), s.get("height"), s.get("attachments")
        self.roi_tolerance = float(s.get("roiTolerance", 0.5))
        self.parity_plan = s.get("paritySamplePlan", [])
        if not all(_is_int(k) and 0 <= k < self.grid.count for k in self.parity_plan):
            raise InputError("scope.paritySamplePlan must list frame indices inside the item")
        self.completion_required = bool(s.get("completionRequired", False))
        self.terminal_limit = s.get("terminalAcquisitionLimit", 1)
        if not (_is_int(self.terminal_limit) and self.terminal_limit >= 0):
            raise InputError("scope.terminalAcquisitionLimit must be a non-negative integer")
        self.paused_target_required = bool(s.get("pausedSeekTargetRequired", True))
        self.mandatory_parity = list(self.parity_plan)   # full-playback mandatory set (scope level)
        self.full_playback = True
        self.backward_seek_required = False
        self.restart_required = self.supersession_required = self.after_close_required = False
        self.required_transitions, self.seek_parity_targets = [], []
    def for_context(self, req):
        """Effective scope for one context. Requirement overrides are predeclared evidence fields; a fullPlayback context
        can never drop a mandatory parity frame or the completion requirement (no weakening)."""
        import copy as _copy
        if req is None:
            return self
        if not isinstance(req, dict) or not set(req) <= REQUIREMENT_KEYS:
            raise InputError(f"context.requirements has unsupported keys {sorted(set(req) - REQUIREMENT_KEYS) if isinstance(req, dict) else req!r}")
        e = _copy.copy(self)
        e.full_playback = req.get("fullPlayback", True)
        if not isinstance(e.full_playback, bool):
            raise InputError("requirements.fullPlayback must be boolean")
        if "paritySamplePlan" in req:
            e.parity_plan = req["paritySamplePlan"]
            if not isinstance(e.parity_plan, list) or not all(_is_int(k) and 0 <= k < self.grid.count for k in e.parity_plan):
                raise InputError("requirements.paritySamplePlan must list frame indices inside the item")
        for key, attr in (("completionRequired", "completion_required"), ("pausedSeekTargetRequired", "paused_target_required"), ("backwardSeekRequired", "backward_seek_required"),
                          ("restartRequired", "restart_required"), ("supersessionRequired", "supersession_required"),
                          ("afterCloseRequired", "after_close_required")):
            if key in req:
                if not isinstance(req[key], bool):
                    raise InputError(f"requirements.{key} must be boolean")
                setattr(e, attr, req[key])
        if "terminalAcquisitionLimit" in req:
            if not (_is_int(req["terminalAcquisitionLimit"]) and req["terminalAcquisitionLimit"] >= 0):
                raise InputError("requirements.terminalAcquisitionLimit must be a non-negative integer")
            e.terminal_limit = req["terminalAcquisitionLimit"]
        if "requiredPlayTransitions" in req:
            e.required_transitions = req["requiredPlayTransitions"]
            if not isinstance(e.required_transitions, list) or not all(x in PLAY_TRANSITIONS for x in e.required_transitions):
                raise InputError(f"requirements.requiredPlayTransitions must list values from {sorted(PLAY_TRANSITIONS)}")
        if "seekParityTargets" in req:
            e.seek_parity_targets = req["seekParityTargets"]
            if not isinstance(e.seek_parity_targets, list) or not all(_is_int(k) and 0 <= k < self.grid.count for k in e.seek_parity_targets):
                raise InputError("requirements.seekParityTargets must list frame indices inside the item")
        if e.full_playback and (not set(self.mandatory_parity) <= set(e.parity_plan) or not e.completion_required):
            raise InputError("a fullPlayback context must keep the mandatory parity sample set and completionRequired")
        return e

# ---------------------------------------------------------------------------------------------------------------- (3) lifecycle
class Segment:
    def __init__(self, kind, start=None, transition=None, target=None, opened_seq=None):
        self.kind, self.start, self.transition, self.target, self.opened_seq = kind, start, transition, target, opened_seq
        self.acqs, self.polls, self.close_reason, self.wait_end = [], 0, None, False
        self.start_pos, self.records, self.category = None, [], None           # exact start position (seek target / pause item time); seq-ordered records
    def summary(self):
        return {"kind": self.kind, "start": self.start, "transition": self.transition, "target": fmt(self.target) if self.target is not None else None,
                "openedSeq": self.opened_seq, "closeReason": self.close_reason, "acquisitions": len(self.acqs), "polls": self.polls,
                "startPosition": fmt(self.start_pos) if self.start_pos is not None else None, "category": self.category}

def segment(records, scope, F):
    """Walks records in seq order through the lifecycle model; returns segments and completion facts.
    Harness commands (seekRequested, playCommand, pauseCommand), framework callbacks (seekCompleted, endOfItem) and
    observed state (observedState) are distinct kinds. Lifecycle state is never invented: without events, acquisitions
    are grouped into UNSEGMENTED containers."""
    g = scope.grid
    events = [r for r in records if r["_type"] == "event"]
    segs = []
    facts = {"endOfItem": None, "endOfItemCount": 0, "terminalRate0": False, "seekDirections": [], "supersessions": []}
    if not events:
        groups = {}
        for r in records:
            if r["_type"] == "acq":
                groups.setdefault(r.get("container", "unspecified"), []).append(r)
        for name, acqs in groups.items():
            s = Segment("UNSEGMENTED", transition=f"container:{name}"); s.acqs = acqs; s.records = list(acqs); segs.append(s)
        F.add("C", "INCOMPLETE", "NO_LIFECYCLE_EVIDENCE", "trace contains no lifecycle events; segments, transitions and completion cannot be determined")
        return segs, facts
    cur = Segment("IDLE", opened_seq=None); segs.append(cur)
    playing = ended = False
    pending, superseded, superseding, completed_ok, targets = {}, {}, {}, {}, {}
    seek_item, last_completed = {}, None          # v3.2: item of each seek; seek completed with no lifecycle event since
    pause_pos, end_info, terminal_rate0 = None, None, False
    def open_seg(kind, **kw):
        nonlocal cur
        cur = Segment(kind, **kw); segs.append(cur); return cur
    def close(reason):
        if cur.close_reason is None: cur.close_reason = reason
    for r in records:
        t = r["_type"]
        cur.records.append(r)
        if t == "acq":
            cur.acqs.append(r); continue
        if t == "poll":
            cur.polls += 1; continue
        if t != "event":
            continue
        k, seq = r["kind"], r["seq"]
        if k == "seekRequested":
            tgt = r["_target"]
            if not (0 <= tgt < g.duration) or not g.aligned(tgt):
                F.add("C", "FAULT", "SEEK_TARGET_INVALID", f"seek target {fmt(tgt)} not an in-range grid frame", [seq])
            # v3.1: direction only from the recorded item time at the request, never from the target label
            pos = r.get("_itemTime")
            direction = "UNKNOWN" if pos is None else ("BACKWARD" if tgt < pos else ("FORWARD" if tgt > pos else "SAME_POSITION"))
            facts["seekDirections"].append({"id": r["id"], "seq": seq, "target": fmt(tgt), "itemTimeAtRequest": fmt(pos) if pos is not None else None,
                                            "direction": direction, "whilePlaying": playing})
            sid_ = r.get("supersedes")
            if sid_ is not None:
                # v3.2 (task 154, pre-runtime correction): the replacement relationship is classified from the recorded order only.
                if sid_ == r["id"]:
                    F.add("C", "FAULT", "INVALID_SUPERSESSION_REFERENCE", f"seek {r['id']} declares itself as superseded", [seq])
                elif sid_ in targets and seek_item.get(sid_) != r.get("itemId"):
                    F.add("C", "FAULT", "INVALID_SUPERSESSION_REFERENCE", f"seek {r['id']} supersedes {sid_} of another item ({seek_item.get(sid_)!r} vs {r.get('itemId')!r})", [seq])
                elif sid_ in pending:                                       # overlapping requests (cases A and B)
                    superseded[sid_] = r["id"]; superseding[r["id"]] = sid_
                elif completed_ok.get(sid_) is True and last_completed == sid_:
                    # case C: the referenced seek already finished successfully, immediately before this request (no other
                    # lifecycle event in between). Valid sequential completion; cancellation was not exercised.
                    F.add("C", "OK", "SUPERSESSION_NOT_EXERCISED", f"seek {r['id']} declared as replacement for {sid_}, which had already completed "
                          f"successfully before this request (sequential completion; cancellation not observed)", [seq])
                    facts["supersessions"].append({"superseded": sid_, "by": r["id"], "cancellationObserved": False, "sequential": True})
                elif completed_ok.get(sid_) is True:
                    F.add("C", "FAULT", "INVALID_SUPERSESSION_REFERENCE", f"seek {r['id']} claims to supersede {sid_}, completed before other lifecycle events (retrospective claim)", [seq])
                elif completed_ok.get(sid_) is False:
                    F.add("C", "FAULT", "INVALID_SUPERSESSION_REFERENCE", f"seek {r['id']} supersedes {sid_}, which had already failed (finished=false)", [seq])
                else:
                    F.add("C", "FAULT", "UNEXPECTED_LIFECYCLE_EVENT", f"seek {r['id']} supersedes unknown seek {sid_}", [seq])
            if r["id"] in pending or r["id"] in completed_ok:
                raise InputError(f"seek id {r['id']} reused")
            seek_item[r["id"]] = r.get("itemId"); last_completed = None
            pending[r["id"]] = tgt; targets[r["id"]] = tgt
            close("seek"); ended = False
            open_seg("TRANSIENT", transition="seekRequested", target=tgt, opened_seq=seq)
        elif k == "seekCompleted":
            sid_ = r["id"]
            if sid_ not in pending:
                F.add("C", "FAULT", "UNEXPECTED_LIFECYCLE_EVENT", f"seek completion for {sid_} without a pending request", [seq]); continue
            tgt = pending.pop(sid_); fin = r["finished"]
            completed_ok[sid_] = fin
            last_completed = sid_ if fin else None
            if not fin:
                if sid_ in superseded:
                    F.add("C", "OK", "SEEK_SUPERSEDED_AS_INTENDED", f"seek {sid_} finished=false, superseded by {superseded[sid_]} (declared intent)", [seq])
                    facts["supersessions"].append({"superseded": sid_, "by": superseded[sid_], "cancellationObserved": True})
                else:
                    F.add("C", "FAULT", "UNEXPECTED_UNFINISHED_SEEK", f"seek {sid_} to {fmt(tgt)} finished=false without declared supersession", [seq])
            elif sid_ in superseded:
                # v3.1: a declared-superseded seek may still finish before the replacement takes effect; recorded, not a fault,
                # and never reported as exercised cancellation
                F.add("C", "OK", "SUPERSESSION_NOT_EXERCISED", f"seek {sid_} finished=true although superseded by {superseded[sid_]}; cancellation not observed", [seq])
                facts["supersessions"].append({"superseded": sid_, "by": superseded[sid_], "cancellationObserved": False})
            if fin and not pending:
                eff = sid_
                while eff in superseded:                   # the replacement seek governs the resulting position
                    eff = superseded[eff]
                if completed_ok.get(eff) is not True:
                    continue
                tgt, sid_ = targets[eff], eff
                close("seekCompleted")
                if playing:
                    sg = open_seg("PLAY", start=g.frame_of_pts(tgt), transition=f"seekCompleted({sid_}) while playing", target=tgt, opened_seq=seq)
                    sg.category = "seekWhilePlaying"
                else:
                    sg = open_seg("PAUSED_SEEK", transition=f"seekCompleted({sid_})", target=tgt, opened_seq=seq)
                sg.start_pos = tgt
        elif k == "playCommand":
            last_completed = None
            if playing:
                F.add("C", "FAULT", "UNEXPECTED_LIFECYCLE_EVENT", "play command while already playing", [seq]); continue
            if ended:
                F.add("C", "FAULT", "UNEXPECTED_LIFECYCLE_EVENT", "play command after end of item without a seek (restart requires a seek)", [seq]); continue
            playing = True
            if pending:
                continue                                   # PLAY opens at seek completion
            if cur.kind == "PAUSED_SEEK":
                start, pos, why = g.frame_of_pts(cur.target), cur.target, "play after paused seek"
            elif cur.kind == "PAUSED" and pause_pos is not None:
                start, pos, why = g.index(pause_pos), pause_pos, "resume after pause"
            else:
                start, pos, why = None, None, f"play from {cur.kind} with unknown position"
            close("play"); sg = open_seg("PLAY", start=start, transition=why, opened_seq=seq)
            sg.start_pos = pos; sg.category = {"play after paused seek": "afterPausedSeek", "resume after pause": "resume"}.get(why)
        elif k == "pauseCommand":
            last_completed = None
            if playing:
                playing = False; close("pause")
                pause_pos = r.get("_itemTime")
                open_seg("PAUSED", transition="pause", opened_seq=seq).start_pos = pause_pos
        elif k == "endOfItem":
            last_completed = None
            if not playing or pending:
                F.add("C", "FAULT", "UNEXPECTED_LIFECYCLE_EVENT", "end-of-item notification while not playing", [seq]); continue
            end_info = {"seq": seq, "itemTime": r.get("_itemTime")}
            facts["endOfItemCount"] += 1
            playing = False; ended = True; close("endOfItem")
            open_seg("ENDED", transition="endOfItem", opened_seq=seq)
        elif k == "observedState":
            if ended and r.get("_rate") == 0:
                terminal_rate0 = True
        elif k == "pausedTargetWaitEnd":
            cur.wait_end = True
        elif k == "contextInvalidated":
            last_completed = None
            # v3.1: item replacement / media change / edit / render-configuration change. Ends the current segment; the position
            # after it is unknown until a seek, and no frame acquired before it can be carried forward.
            playing = False; ended = False; close("contextInvalidated")
            open_seg("IDLE", transition=f"contextInvalidated({r['reason']})", opened_seq=seq)
    for sid_, tgt in pending.items():
        F.add("C", "INCOMPLETE", "SEEK_COMPLETION_MISSING", f"seek {sid_} to {fmt(tgt)} has no completion callback")
    for old, new in superseded.items():
        if completed_ok.get(new) is not True:
            F.add("C", "FAULT" if completed_ok.get(new) is False and new not in superseded else "INCOMPLETE", "SUPERSEDING_SEEK_UNRESOLVED",
                  f"seek {new} (superseding {old}) did not complete successfully")
    facts.update({"endOfItem": end_info, "terminalRate0": terminal_rate0})
    return segs, facts

# ---------------------------------------------------------------------------------------------------------------- (4) domains
def _roi_bad(rois, ref, tol):
    bad = []
    for name, (y, cb, cr) in ref.items():
        r = rois.get(name) if isinstance(rois, dict) else None
        if r is None:
            bad.append(f"{name} missing"); continue
        for pl, v in (("y", y), ("cb", cb), ("cr", cr)):
            try:
                mn, mx, mean = r[f"{pl}Min"], r[f"{pl}Max"], float(r[f"{pl}Mean"])
            except (KeyError, TypeError, ValueError):
                bad.append(f"{name}.{pl} malformed"); continue
            if mn != mx or abs(mean - v) > tol + 1e-9:
                bad.append(f"{name}.{pl} {mean:.3f}[{mn},{mx}] vs {v:.3f}")
    return bad

def _content_key(a):
    return (a.get("sid"), a.get("frameCode"), a.get("format"), a.get("width"), a.get("height"), a.get("attachments"), a.get("roiHash"))

def _obs_problems(o, k, scope, ref):
    """Identity / metadata / ROI problems of one observation for timeline frame k: list of (status, code, text). Pure."""
    out = []
    if scope.identity is not None and (o.get("sid"), o.get("frameCode")) != (scope.identity["sid"], k % scope.identity["modulo"]):
        out.append(("FAULT", "IDENTITY_MISMATCH", f"identity {o.get('sid')}/{o.get('frameCode')} expected {scope.identity['sid']}/{k % scope.identity['modulo']}"))
    for f, want in (("format", scope.format), ("width", scope.width), ("height", scope.height), ("attachments", scope.attachments)):
        if want is not None and o.get(f) is not None and o.get(f) != want:
            out.append(("FAULT", "METADATA_MISMATCH", f"{f} {o.get(f)!r} expected {want!r}"))
    if ref is not None:
        if o.get("rois") is None:
            out.append(("INCOMPLETE", "ROI_EVIDENCE_MISSING", "no ROI evidence"))
        else:
            bad = _roi_bad(o["rois"], ref, scope.roi_tolerance)
            if bad:
                out.append(("FAULT", "ROI_MISMATCH", f"{bad[:2]}"))
    return out

# v3.1 (5C): host-clock regression is an evidence-integrity issue. seq is the recorder's order; a window is the seq range in
# which the host clock disagrees with seq order. Findings whose conclusion depends on record order inside such a window are
# reported INCOMPLETE (never silently re-ordered or repaired); record-local and content findings keep their status.
ACQ_ORDER_CODES = {"REQUEST_REGRESSION", "TIMESTAMP_REGRESSION"}
SEGMENT_ORDER_CODES = {"STALE", "AHEAD", "BEFORE_SEGMENT_START", "TARGET_NOT_STABLE", "INCORRECT_RESOLVED_TARGET", "UNEXPECTED_LIFECYCLE_EVENT",
                       "INVALID_TERMINAL_FRAME", "CONTROLLED_COVERAGE_FAULT", "PROVEN_MISSING_FRAME", "UNEXPECTED_UNFINISHED_SEEK"}

def _clock_windows(records):
    timed = [r for r in records if r.get("t") is not None]
    wins, hi = [], None
    for i, r in enumerate(timed):
        if hi is not None and r["t"] < hi:
            first = next(x for x in timed[:i] if x["t"] > r["t"])
            wins.append([first["seq"], r["seq"]])
        hi = r["t"] if hi is None else max(hi, r["t"])
    merged = []
    for w in sorted(wins):
        if merged and w[0] <= merged[-1][1]:
            merged[-1][1] = max(merged[-1][1], w[1])
        else:
            merged.append(list(w))
    events = [r["seq"] for r in records if r["_type"] == "event"]
    return [{"seqRange": w, "containsLifecycleEvent": any(w[0] <= e <= w[1] for e in events),
             "raw": [{"seq": r["seq"], "t": r["t"]} for r in timed if w[0] <= r["seq"] <= w[1]]} for w in merged]

def _in_windows(seqs, span, wins, need_event):
    pts = list(seqs or [])
    for w in wins:
        lo, hi = w["seqRange"]
        if need_event and not w["containsLifecycleEvent"]:
            continue
        if any(lo <= q <= hi for q in pts) or (span and not (span[1] < lo or span[0] > hi)):
            return True
    return False

def evaluate_context(ctx, scope, base_dir=None):
    F = Findings(); scope = scope.for_context(ctx.get("requirements")); g = scope.grid
    trace = _need(ctx, "trace", f"context {ctx.get('id')}")
    scen, rctx = ctx.get("scenario"), ctx.get("renderContext")
    records, foreign = [], []
    for key, typ in (("events", "event"), ("acquisitions", "acq"), ("polls", "poll"), ("renders", "render")):
        lst = trace.get(key, [])
        if not isinstance(lst, list):
            raise InputError(f"trace.{key} must be a list")
        for r in lst:
            if not isinstance(r, dict):
                raise InputError(f"trace.{key} entries must be objects")
            r = dict(r); r["_type"] = typ
            if not _is_int(r.get("seq")):
                raise InputError(f"trace.{key}: seq must be an integer ({r.get('seq')!r})")
            tv = r.get("t")
            if tv is not None and (isinstance(tv, bool) or not isinstance(tv, (int, float)) or not math.isfinite(tv)):
                raise InputError(f"trace.{key} seq {r['seq']}: host time must be a finite number")
            if typ == "event":
                if r.get("kind") not in EVENT_KINDS:
                    raise InputError(f"event seq {r['seq']}: unknown kind {r.get('kind')!r}")
                if r["kind"] in ("seekRequested", "seekCompleted") and not isinstance(r.get("id"), str):
                    raise InputError(f"event seq {r['seq']}: seek events need a string id")
                if r["kind"] == "seekRequested":
                    r["_target"] = parse_time(_need(r, "target", f"event seq {r['seq']}"), f"event seq {r['seq']} target")
                if r["kind"] == "seekCompleted" and not isinstance(r.get("finished"), bool):
                    raise InputError(f"event seq {r['seq']}: seekCompleted.finished must be boolean")
                if r["kind"] == "contextInvalidated" and r.get("reason") not in INVALIDATION_REASONS:
                    raise InputError(f"event seq {r['seq']}: contextInvalidated.reason must be one of {sorted(INVALIDATION_REASONS)}")
                if r.get("itemTime") is not None:
                    r["_itemTime"] = parse_time(r["itemTime"], f"event seq {r['seq']} itemTime")
                if r["kind"] == "observedState" and r.get("rate") is not None:
                    r["_rate"] = parse_time(r["rate"], f"event seq {r['seq']} rate") if not _is_int(r["rate"]) else Fraction(r["rate"])
            if typ in ("acq", "poll"):
                for f in ("requested", "returned"):
                    if r.get(f) is not None:
                        r["_" + f] = parse_time(r[f], f"{typ} seq {r['seq']} {f}")
                if typ == "acq" and r.get("itemCurrentTime") is not None:
                    r["_itemNow"] = parse_time(r["itemCurrentTime"], f"acq seq {r['seq']} itemCurrentTime")
            if typ == "render" and r.get("compositionTime") is not None:
                r["_ct"] = parse_time(r["compositionTime"], f"render seq {r['seq']} compositionTime")
            # v3.1 scenario / render-context isolation: a record tagged for another scenario or render context never counts here
            if (scen is not None and r.get("scenario") not in (None, scen)) or (rctx is not None and r.get("renderContext") not in (None, rctx)):
                foreign.append(r); continue
            records.append(r)
    seqs = [r["seq"] for r in records + foreign]
    if len(seqs) != len(set(seqs)):
        raise InputError("duplicate seq values in trace")
    if foreign:
        F.add("C", "INCOMPLETE", "SCENARIO_ISOLATION", f"{len(foreign)} record(s) tagged for another scenario/render context excluded", sorted(r["seq"] for r in foreign))
    records.sort(key=lambda r: r["seq"])
    acqs = [r for r in records if r["_type"] == "acq"]
    raw_counts = {"events": sum(r["_type"] == "event" for r in records), "acquisitions": len(acqs), "polls": sum(r["_type"] == "poll" for r in records),
                  "renders": sum(r["_type"] == "render" for r in records)}

    # ---- trace completeness / integrity (B)
    if trace.get("complete") is not True:
        F.add("B", "INCOMPLETE", "TRACE_COMPLETENESS_NOT_ASSERTED" if trace.get("complete") is None else "TRACE_TRUNCATED", f"trace.complete = {trace.get('complete')!r}")
    if trace.get("dropped", 0):
        F.add("B", "INCOMPLETE", "TRACE_TRUNCATED", f"{trace['dropped']} records dropped")
    windows = _clock_windows(records)
    for w in windows:
        F.add("B", "INCOMPLETE", "TRACE_INTEGRITY", f"host clock not monotonic in seq order over seq {w['seqRange'][0]}..{w['seqRange'][1]} "
              "(evidence-integrity issue; not proof of a playback timestamp regression)", span=w["seqRange"])
    _evaluate_after_close(trace, records, scope, F)
    timed = [r for r in records if r.get("t") is not None]
    if len(timed) != len(records):
        F.add("B", "INCOMPLETE", "INSUFFICIENT_EVIDENCE", f"{len(records) - len(timed)} records without host time")
    for a in acqs:
        miss = [f for f in ACQ_MANDATORY if a.get(f) in (None, "")]
        if miss:
            F.add("B", "INCOMPLETE", "INSUFFICIENT_EVIDENCE", f"acquisition seq {a['seq']} missing {miss}", [a["seq"]])

    segs, completion = segment(records, scope, F)
    for sg in segs:
        for a in sg.acqs:
            a["_seg_kind"] = sg.kind

    # ---- per-acquisition timeline facts (A/D shared)
    for a in acqs:
        rt = a.get("_returned")
        a["_k"] = None
        if rt is None:
            continue
        k = g.frame_of_pts(rt)
        if k is None:
            F.add("A", "FAULT", "NON_GRID_RETURNED_TIME", f"seq {a['seq']} returned {fmt(rt)} is not on the frame grid", [a["seq"]]); continue
        if not (0 <= k < g.count):
            F.add("A", "FAULT", "OUT_OF_RANGE_RETURNED_TIME", f"seq {a['seq']} returned {fmt(rt)} outside [0, {fmt(g.duration)})", [a["seq"]]); continue
        a["_k"] = k

    byk = {}
    for a in acqs:
        if a["_k"] is not None:
            byk.setdefault(a["_k"], []).append(a)
    ref = ctx.get("roiReferences")

    repeats, coverage, carry = [], {}, []
    cov = trace.get("maxPollGap")
    max_gap = parse_time(cov, "trace.maxPollGap", cmtime=False) if cov is not None else None
    adequate = max_gap is not None and max_gap < g.end(0) - g.start(0)
    render_complete = trace.get("renderTraceComplete") is True
    rendered = {r["_ct"] for r in records if r["_type"] == "render" and r.get("adapter", "preview") == "preview" and r.get("_ct") is not None}
    play_segs = [s for s in segs if s.kind in ("PLAY", "UNSEGMENTED")]
    last_play = play_segs[-1] if play_segs else None
    for si, s in enumerate(segs):
        if s.kind in ("PLAY", "UNSEGMENTED"):
            carried = None
            if s.kind == "PLAY":
                carried, rec = _carry_forward(si, s, segs, records, scope, ref, byk, windows)
                if rec is not None:
                    carry.append(rec)
            _evaluate_play_segment(si, s, s is last_play, scope, F, repeats, coverage, adequate, render_complete, rendered, trace, carried,
                                   completion["endOfItemCount"] > 0, byk, ref)
        elif s.kind == "ENDED":
            n = 0
            for a in s.acqs:
                if a["_k"] is None:
                    continue
                n += 1
                if a["_k"] != g.count - 1:
                    F.add("B", "FAULT", "INVALID_TERMINAL_FRAME", f"seq {a['seq']} returned frame {a['_k']} in END_HOLD (expected {g.count - 1})", [a["seq"]])
            if n > scope.terminal_limit:
                F.add("B", "REVIEW", "EXCESS_TERMINAL_ACQUISITION", f"{n} terminal acquisitions > declared limit {scope.terminal_limit}", [a["seq"] for a in s.acqs])
            elif n:
                F.add("B", "OK", "END_HOLD_RECORDED", f"{n} terminal acquisition(s) of the final frame; {s.polls} terminal polls without acquisition")
        elif s.kind == "PAUSED_SEEK" and scope.paused_target_required:
            tk = g.frame_of_pts(s.target) if s.target is not None else None
            hits = [a for a in s.acqs if a["_k"] == tk]
            pre = [a for a in s.acqs if a["_k"] != tk]
            if pre:
                F.add("C", "OK", "PRE_TARGET_RECORDED", f"seek {fmt(s.target)}: {len(pre)} pre-target acquisition(s) recorded, not counted as target", [a["seq"] for a in pre])
            if not s.acqs and s.close_reason == "play":
                F.add("C", "OK", "TARGET_VIA_PLAY_SEGMENT", f"seek {fmt(s.target)} followed directly by play: target resolution is validated by the PLAY segment start frame {tk}")
            elif hits:
                if s.acqs[-1]["_k"] != tk:
                    F.add("C", "FAULT", "TARGET_NOT_STABLE", f"seek {fmt(s.target)}: a non-target frame followed the target acquisition", [s.acqs[-1]["seq"]])
            elif s.acqs and s.wait_end:
                F.add("C", "FAULT", "INCORRECT_RESOLVED_TARGET", f"seek {fmt(s.target)}: bounded wait ended with frame {s.acqs[-1]['_k']}", [a["seq"] for a in s.acqs])
            else:
                F.add("C", "INCOMPLETE", "TARGET_NOT_OBSERVED", f"seek {fmt(s.target)}: no target acquisition observed" + ("" if s.wait_end else " (no completed bounded-wait evidence)"))

    # ---- content consistency per timeline frame (B: CONFLICTING_REPEAT); distinct timeline frames never compared
    for k, lst in byk.items():
        base = lst[0]
        for a in lst[1:]:
            if _content_key(a) != _content_key(base) or (a.get("fullHash") and base.get("fullHash") and a["fullHash"] != base["fullHash"]):
                F.add("B", "FAULT", "CONFLICTING_REPEAT", f"frame {k}: seq {base['seq']} and {a['seq']} differ in identity/metadata/ROI/full content", [base["seq"], a["seq"]])

    # ---- completion (C)
    if scope.completion_required:
        e = completion["endOfItem"]
        if e is None:
            F.add("C", "INCOMPLETE", "NATURAL_COMPLETION_NOT_EVIDENCED", "no authoritative end-of-item event (reaching the final frame start with rate 0 is insufficient)")
        else:
            if e["itemTime"] is None:
                F.add("C", "INCOMPLETE", "TERMINAL_POSITION_MISSING", "end-of-item event without item time", [e["seq"]])
            elif e["itemTime"] != g.duration:
                F.add("C", "FAULT", "TERMINAL_POSITION_INCONSISTENT", f"end-of-item at {fmt(e['itemTime'])}, item duration {fmt(g.duration)}", [e["seq"]])
            if not completion["terminalRate0"]:
                F.add("C", "INCOMPLETE", "TERMINAL_STATE_MISSING", "no observed rate 0 after end of item", [e["seq"]])
            if e["itemTime"] == g.duration and completion["terminalRate0"]:
                F.add("C", "OK", "NATURAL_COMPLETION", "end-of-item at item duration with terminal rate 0", [e["seq"]])
    if scope.backward_seek_required and not any(d["direction"] == "BACKWARD" and d["whilePlaying"] for d in completion["seekDirections"]):
        F.add("C", "INCOMPLETE", "SCENARIO_PRECONDITION_NOT_MET", "no seek recorded as BACKWARD (target < recorded item time at request) while playing")

    # ---- v3.1 predeclared scenario requirements (C/D INCOMPLETE when the scenario did not exercise what it declares)
    if scope.restart_required:
        ok = any(sg.kind == "PLAY" and any(x.kind == "ENDED" for x in segs[:i]) and any(a["_k"] is not None for a in sg.acqs) for i, sg in enumerate(segs))
        if not ok:
            F.add("C", "INCOMPLETE", "SCENARIO_PRECONDITION_NOT_MET", "restart required: no PLAY segment with an actual acquisition after end of item")
    if scope.required_transitions:
        have = [sg.category for sg in segs if sg.kind == "PLAY"]
        for cat in set(scope.required_transitions):
            if have.count(cat) < scope.required_transitions.count(cat):
                F.add("C", "INCOMPLETE", "SCENARIO_PRECONDITION_NOT_MET", f"required PLAY transition '{cat}' x{scope.required_transitions.count(cat)}, observed x{have.count(cat)}")
    if scope.supersession_required and not any(x["cancellationObserved"] for x in completion["supersessions"]):
        # v3.2: cases B and C (cancellation not observed) never satisfy a required supersession scenario
        F.add("C", "INCOMPLETE", "SCENARIO_PRECONDITION_NOT_MET", "required seek supersession not exercised: no declared superseded seek finished=false"
              + (f" ({len(completion['supersessions'])} declared replacement(s) without observed cancellation)" if completion["supersessions"] else ""))
    if scope.seek_parity_targets:
        got = set()
        for sp in ctx.get("seekParity", []):
            k = g.frame_of_pts(parse_time(_need(sp, "target", "seekParity"), "seekParity.target"))
            got.add(k)
        for k in scope.seek_parity_targets:
            if k not in got:
                F.add("D", "INCOMPLETE", "SEEK_PARITY_TARGET_MISSING", f"declared paused-seek comparison target {k} has no seekParity entry")

    _evaluate_d(ctx, scope, acqs, F, base_dir)

    # ---- v3.1 (5C): ordering-dependent conclusions inside host-clock windows are not proven
    untrusted = []
    for f in F.items:
        if f["status"] != "FAULT":
            continue
        if (f["code"] in ACQ_ORDER_CODES and _in_windows(f["seqs"], f.get("span"), windows, False)) or \
           (f["code"] in SEGMENT_ORDER_CODES and _in_windows(f["seqs"], f.get("span"), windows, True)):
            f["status"] = "INCOMPLETE"; f["orderingUntrusted"] = True; untrusted.append(f["code"])
    if untrusted:
        F.add("B", "INCOMPLETE", "ORDERING_UNTRUSTED", f"ordering-dependent finding(s) {sorted(set(untrusted))} inside host-clock windows are not proven")

    e_report = _evaluate_e(records, repeats)
    play_acqs = [a for a in acqs if a.get("_seg_kind") == "PLAY" and a["_k"] is not None]
    return F, {"segments": [s.summary() for s in segs], "repeats": repeats, "coverage": coverage, "rawCounts": raw_counts,
               "uniqueFrames": len(byk), "provenance": e_report, "completion": {"required": scope.completion_required,
               "endOfItem": completion["endOfItem"] and {"seq": completion["endOfItem"]["seq"], "itemTime": fmt(completion["endOfItem"]["itemTime"]) if completion["endOfItem"]["itemTime"] is not None else None},
               "terminalRate0": completion["terminalRate0"]},
               "scenario": scen, "renderContext": rctx,
               "counts": {"actualPlayAcquisitions": len(play_acqs), "actualPlayUniqueFrames": len({a["_k"] for a in play_acqs}),
                          "carriedInitialFrames": sum(1 for c in carry if c["granted"]),
                          "effectiveCoveredFrames": sum(v["effectiveCovered"] for v in coverage.values())},
               "carryForward": carry, "hostClock": {"monotonic": not windows, "windows": windows},
               "seekDirections": completion["seekDirections"], "supersessions": completion["supersessions"]}

def _evaluate_after_close(trace, records, scope, F):
    """v3.2 after-close observation (recorder closed -> observers/output torn down -> bounded window -> final snapshot).
    lateCallbackCount counts callbacks that reached the closed recorder inside the declared window; they are not stored.
    Zero means none was OBSERVED within the window, never that none could arrive later. A count alone is not a playback fault."""
    ac = trace.get("afterClose")
    if ac is None:
        if scope.after_close_required:
            F.add("B", "INCOMPLETE", "AFTER_CLOSE_OBSERVATION_MISSING", "no after-close observation metadata")
        return
    need = {"windowSeconds": (int, float), "closeSeq": int, "closeT": (int, float), "observersRemoved": bool, "finalSnapshotSeq": int,
            "finalSnapshotT": (int, float), "lateCallbackCount": int, "lateByKind": dict, "finalized": bool}
    if not isinstance(ac, dict):
        raise InputError("trace.afterClose must be an object")
    for k, ty in need.items():
        v = ac.get(k)
        if v is None or isinstance(v, bool) != (ty is bool) or not isinstance(v, ty):
            raise InputError(f"trace.afterClose.{k} missing or of the wrong type")
    if not all(math.isfinite(ac[k]) for k in ("windowSeconds", "closeT", "finalSnapshotT")) or ac["windowSeconds"] <= 0 or ac["lateCallbackCount"] < 0:
        raise InputError("trace.afterClose numeric fields out of range")
    if not all(isinstance(k, str) and _is_int(v) and v >= 0 for k, v in ac["lateByKind"].items()) or sum(ac["lateByKind"].values()) != ac["lateCallbackCount"]:
        raise InputError("trace.afterClose.lateByKind must be counts summing to lateCallbackCount")
    late_stored = [r["seq"] for r in records if r["seq"] >= ac["closeSeq"]]
    if ac["finalSnapshotSeq"] < ac["closeSeq"] or ac["finalSnapshotT"] < ac["closeT"] or late_stored:
        F.add("B", "INCOMPLETE", "AFTER_CLOSE_INCONSISTENT", f"after-close metadata inconsistent with the stored records (stored at/after closeSeq: {late_stored[:5]})", late_stored[:20])
    elif not ac["finalized"] or not ac["observersRemoved"]:
        F.add("B", "INCOMPLETE", "AFTER_CLOSE_OBSERVATION_INCOMPLETE", f"after-close observation not finalized (finalized={ac['finalized']}, observersRemoved={ac['observersRemoved']})")
    elif ac["lateCallbackCount"] > 0:
        F.add("B", "REVIEW", "LATE_CALLBACKS_OBSERVED", f"{ac['lateCallbackCount']} callback(s) reached the closed recorder within the {ac['windowSeconds']} s window: {ac['lateByKind']} (not stored)")
    else:
        F.add("B", "OK", "NO_LATE_CALLBACK_OBSERVED_WITHIN_WINDOW", f"no callback observed within the declared {ac['windowSeconds']} s after-close window; later callbacks are not excluded")

def _carry_forward(si, s, segs, records, scope, ref, byk, windows):
    """v3.1 (5A) start-frame carry-forward. Returns (carried acquisition or None, explicit decision record or None).
    Eligibility (all required): (1) the candidate is the most recent acquisition before the PLAY segment, correctly acquired
    (mandatory fields, full hash) and validated; (2) its returned PTS is the segment's expected start frame; (3) the segment
    start position and the candidate's requested time lie in that frame's half-open interval; (4) same render context;
    (5) no seek or contextInvalidated after the candidate (a seek that PRODUCED it is allowed); (6) the PLAY segment's start
    is supported by explicit lifecycle evidence (paused-seek completion or recorded pause item time); (7) identity, ROI and
    metadata valid and content consistent with every other acquisition of that frame; (8) the decision is recorded."""
    g = scope.grid
    if s.start is None or s.transition not in ("play after paused seek", "resume after pause"):
        return None, None
    cand, cand_seg = None, None
    for prev in reversed(segs[:si]):
        if prev.kind == "TRANSIENT":
            break
        ok = [a for a in prev.acqs if a["_k"] is not None]
        if ok:
            cand, cand_seg = ok[-1], prev; break
        if prev.kind in ("IDLE", "ENDED"):
            break
    rec = {"destinationSegment": si, "destinationStart": s.start, "destinationTransition": s.transition, "openedSeq": s.opened_seq,
           "sourceSeq": cand["seq"] if cand else None, "sourceSegment": segs.index(cand_seg) if cand_seg else None,
           "sourceSegmentKind": cand_seg.kind if cand_seg else None, "reasons": [], "granted": False}
    if cand is None:
        rec["reasons"].append("no prior acquisition in an uninterrupted pause chain")
        return None, rec
    k = s.start
    if cand["_k"] != k:
        rec["reasons"].append(f"returned frame {cand['_k']} != expected start frame {k}")
    if s.start_pos is None or not (g.start(k) <= s.start_pos < g.end(k)):
        rec["reasons"].append("segment start position not inside the start frame interval")
    if cand.get("_requested") is None or not (g.start(k) <= cand["_requested"] < g.end(k)):
        rec["reasons"].append("candidate requested time missing or outside the start frame interval")
    miss = [f for f in ACQ_MANDATORY + ["fullHash"] if cand.get(f) in (None, "")]
    if miss:
        rec["reasons"].append(f"candidate missing mandatory evidence {miss}")
    if _obs_problems(cand, cand["_k"], scope, ref):
        rec["reasons"].append("candidate identity/metadata/ROI invalid")
    if any(_content_key(x) != _content_key(cand) or (x.get("fullHash") and cand.get("fullHash") and x["fullHash"] != cand["fullHash"]) for x in byk.get(cand["_k"], [])):
        rec["reasons"].append("candidate content conflicts with another acquisition of the same frame")
    later = [x for x in s.acqs if x["_k"] is not None and x.get("renderContext") is not None]
    if cand.get("renderContext") is not None and later and later[0]["renderContext"] != cand["renderContext"]:
        rec["reasons"].append("render context differs from the PLAY segment")
    between = [r for r in records if cand["seq"] < r["seq"] < s.opened_seq and r["_type"] == "event" and r["kind"] in ("seekRequested", "contextInvalidated")]
    if between:
        rec["reasons"].append(f"invalidating event(s) after the candidate: seq {[r['seq'] for r in between]}")
    if _in_windows([], [cand["seq"], s.opened_seq], windows, False):
        rec["reasons"].append("host-clock ordering untrusted between candidate and segment start")
    if rec["reasons"]:
        return None, rec
    rec["granted"] = True
    return cand, rec

def _evaluate_play_segment(si, s, is_last, scope, F, repeats, coverage, adequate, render_complete, rendered, trace, carried=None,
                           end_observed=False, byk=None, ref=None):
    g = scope.grid
    timed = s.kind == "PLAY"
    acqs = [a for a in s.acqs if a["_k"] is not None]
    span = [s.opened_seq if s.opened_seq is not None else (s.records[0]["seq"] if s.records else 0), s.records[-1]["seq"] if s.records else 0]
    final = g.count - 1
    # B: timing of each acquisition (STALE / AHEAD / END_BOUNDARY_UNRESOLVED), request regression, protocol
    prev_req, prev_seq = None, None
    for a in s.acqs:
        if not timed:
            continue
        if a.get("hasNew") is False:
            F.add("B", "INCOMPLETE", "ACQUISITION_PROTOCOL", f"seq {a['seq']}: PLAY acquisition with hasNew=false", [a["seq"]])
        rq = a.get("_requested")
        if rq is None or a["_k"] is None:
            continue
        regressed = prev_req is not None and rq < prev_req
        if regressed:
            F.add("B", "FAULT", "REQUEST_REGRESSION", f"seq {a['seq']}: requested {fmt(rq)} < previous {fmt(prev_req)} (seq {prev_seq}) in one segment", [prev_seq, a["seq"]])
        prev_req, prev_seq = rq, a["seq"]
        k = a["_k"]
        if rq >= g.end(k):
            why = _terminal_unresolved(a, s, scope, ref, byk, regressed)
            if why is None:
                F.add("B", "FAULT", "STALE", f"seq {a['seq']}: frame {k} returned for request {fmt(rq)} >= frameEnd {fmt(g.end(k))}", [a["seq"]])
            else:
                a["_end_unresolved"] = True
                F.add("B", "INCOMPLETE", "END_BOUNDARY_UNRESOLVED", f"seq {a['seq']}: final frame {k} for request {fmt(rq)} >= item duration {fmt(g.duration)} "
                      f"before any end-of-item notification. Supporting: {why['supporting']}. Missing: {why['missing']}", [a["seq"]])
        elif rq < g.start(k):
            F.add("B", "FAULT", "AHEAD", f"seq {a['seq']}: frame {k} returned for request {fmt(rq)} < frameStart {fmt(g.start(k))}", [a["seq"]])
    # A: regression, start, coverage
    ks = [a["_k"] for a in acqs]
    runmax = None
    for a in acqs:
        k = a["_k"]
        if runmax is not None and k < runmax:
            if timed:
                F.add("A", "FAULT", "TIMESTAMP_REGRESSION", f"seq {a['seq']}: frame {k} after frame {runmax} in one segment", [a["seq"]])
            else:
                F.add("A", "INCOMPLETE", "REGRESSION_UNSEGMENTED", f"seq {a['seq']}: frame {k} after {runmax}; segment boundaries unknown", [a["seq"]])
        runmax = k if runmax is None else max(runmax, k)
    if not timed:
        F.add("A", "INCOMPLETE", "SEGMENTATION_UNAVAILABLE", f"segment {si} ({s.transition}): coverage reported from observations only; segment boundaries unknown")
    if timed and s.start is None:
        F.add("A", "INCOMPLETE", "SEGMENT_START_UNKNOWN", f"segment {si} ({s.transition}): start frame not established")
    start = s.start if timed else (min(ks) if ks else None)
    if timed and s.start is not None and any(k < s.start for k in ks):
        F.add("A", "FAULT", "BEFORE_SEGMENT_START", f"segment {si}: frame(s) before start {s.start}", span=span)
    # v3.1: the completion requirement applies to the segment closed by end of item; a later segment (restart) is held to
    # contiguous coverage of what it visited, unless no end of item was observed at all in this context
    must_complete = s.close_reason == "endOfItem" or (scope.completion_required and is_last and not end_observed)
    eff_cov = 0
    if start is not None and (ks or must_complete):
        end = g.count - 1 if must_complete else max(ks)
        missing = sorted(set(range(start, end + 1)) - set(ks))
        carried_k = None
        if timed and start in missing and carried is not None and carried["_k"] == start:
            missing.remove(start); carried_k = start
            F.add("A", "OK", "START_FRAME_CARRIED_OVER", f"segment {si}: start frame {start} carried forward from seq {carried['seq']} (not an actual PLAY acquisition; "
                  f"never a PLAY parity sample)", [carried["seq"]])
        eff_cov = len(set(ks)) + (1 if carried_k is not None else 0)
        coverage[si] = {"start": start, "end": end, "observedDistinct": len(set(ks)), "actualPlayAcquisitions": len(acqs) if timed else 0,
                        "carriedInitialFrame": carried_k, "effectiveCovered": eff_cov, "missing": missing[:40]}
        for k in missing:
            if render_complete and g.start(k) not in rendered:
                F.add("A", "FAULT", "PROVEN_MISSING_FRAME", f"frame {k}: no compositor render in a complete render trace", span=span)
            elif trace.get("complete") is True and not trace.get("dropped") and adequate and timed:
                F.add("A", "FAULT", "CONTROLLED_COVERAGE_FAULT", f"frame {k}: not acquired although the trace is complete and polling gaps < one frame (validation-contract fault, not a proven rendering defect)", span=span)
            else:
                F.add("A", "INCOMPLETE", "POLLING_COVERAGE_GAP", f"frame {k}: not observed; acquisition coverage not established")
    # B: repeat classification (consecutive runs inside the segment)
    i = 0
    while i < len(s.acqs):
        j = i
        while j + 1 < len(s.acqs) and s.acqs[j + 1]["_k"] is not None and s.acqs[j + 1]["_k"] == s.acqs[i]["_k"]:
            j += 1
        run = s.acqs[i:j + 1]
        if len(run) > 1 and run[0]["_k"] is not None:
            k = run[0]["_k"]; seqs = [a["seq"] for a in run]
            rec = {"segment": si, "frame": k, "seqs": seqs, "count": len(run)}
            if not timed or any(a.get("_requested") is None for a in run):
                rec["class"] = "INSUFFICIENT_EVIDENCE"
                F.add("B", "INCOMPLETE", "INSUFFICIENT_EVIDENCE", f"repeat of frame {k}: requested time unavailable or segment unknown", seqs)
            elif any(not a.get("fullHash") for a in run):
                rec["class"] = "INSUFFICIENT_EVIDENCE"
                F.add("B", "INCOMPLETE", "MISSING_REPEAT_HASH", f"repeat of frame {k}: full-frame hash missing", seqs)
            elif any(a.get("_end_unresolved") for a in run):
                rec["class"] = "END_BOUNDARY_UNRESOLVED"          # reported per acquisition above
            elif any(not (g.start(k) <= a["_requested"] < g.end(k)) for a in run):
                rec["class"] = "TIMING_INCOMPATIBLE"           # STALE/AHEAD already reported
            elif len({(_content_key(a), a["fullHash"]) for a in run}) > 1:
                rec["class"] = "CONFLICTING_REPEAT"            # reported by the content check
            else:
                at_transition = i == 0 and s.start is not None and k == s.start
                if at_transition and len(run) == 2:
                    rec["class"] = "TRANSITION_REPEAT_COMPATIBLE"
                    F.add("B", "OK", "TRANSITION_REPEAT_COMPATIBLE", f"frame {k}: one additional acquisition at transition '{s.transition}'", seqs)
                elif at_transition:
                    rec["class"] = "EXCESS_TRANSITION_REPEAT_COMPATIBLE"
                    F.add("B", "REVIEW", "EXCESS_TRANSITION_REPEAT_COMPATIBLE", f"frame {k}: {len(run) - 1} additional acquisitions at transition", seqs)
                else:
                    rec["class"] = "MIDSTREAM_REPEAT_COMPATIBLE"
                    F.add("B", "REVIEW", "MIDSTREAM_REPEAT_COMPATIBLE", f"frame {k}: compatible repeat during playback", seqs)
            repeats.append(rec)
        i = j + 1

def _terminal_unresolved(a, s, scope, ref, byk, regressed):
    """v3.1 (5B) END_BOUNDARY_UNRESOLVED eligibility for a PLAY acquisition whose request is >= frameEnd(k). Returns None when the
    ordinary STALE rule applies, else {supporting, missing}. Narrow: requested >= item duration; returned frame is the final
    valid frame with a valid on-grid PTS; mandatory, identity, ROI, metadata and content evidence compatible (consistent
    with every other acquisition of the final frame); hasNew true and no request regression; the record does not establish
    ordinary active PLAY (a recorded item current time before the final frame start establishes it); and the acquisition is
    in a PLAY segment where no end-of-item has been observed yet (terminal-state ordering ambiguity). Never resolved
    automatically by a later end-of-item notification."""
    g = scope.grid; final = g.count - 1; k = a["_k"]
    rq = a["_requested"]
    if rq < g.duration:
        return None                                               # stale inside the normal item interval -> STALE
    if k != final:
        return None                                               # non-final buffer at the terminal boundary -> STALE
    if a.get("hasNew") is not True or regressed:
        return None
    if [f for f in ACQ_MANDATORY + ["fullHash"] if a.get(f) in (None, "")]:
        return None
    if _obs_problems(a, k, scope, ref):
        return None
    if any(_content_key(x) != _content_key(a) or (x.get("fullHash") and x["fullHash"] != a["fullHash"]) for x in (byk or {}).get(k, [])):
        return None
    now = a.get("_itemNow")
    if now is not None and now < g.start(final):
        return None                                               # ordinary active PLAY established -> STALE
    sup = [f"requested {fmt(rq)} >= duration {fmt(g.duration)}", f"returned {fmt(a['_returned'])} = final frame {final}", "content consistent",
           f"item current time {fmt(now)}" if now is not None else "item current time not recorded"]
    nxt = "end-of-item closes this segment later" if s.close_reason == "endOfItem" else f"segment closed by {s.close_reason}"
    sup.append(nxt)
    return {"supporting": "; ".join(sup), "missing": "authoritative ordering between terminal state and this acquisition"}

def _compare_pair(label, p, r, F, base_dir):
    """Preview/Reader comparison. Direct byte comparison when both dump files are readable; otherwise recorded hashes."""
    if not p or not r or not p.get("sha256") or not r.get("sha256"):
        F.add("D", "INCOMPLETE", "PARITY_EVIDENCE_MISSING", f"{label}: Preview or Reader evidence missing"); return "MISSING"
    if base_dir and p.get("file") and r.get("file"):
        import hashlib, os
        try:
            with open(os.path.join(base_dir, p["file"]), "rb") as fp, open(os.path.join(base_dir, r["file"]), "rb") as fr:
                pb, rb = fp.read(), fr.read()
        except OSError:
            pb = rb = None
        if pb is not None:
            if hashlib.sha256(pb).hexdigest() != p["sha256"] or hashlib.sha256(rb).hexdigest() != r["sha256"]:
                F.add("D", "INCOMPLETE", "DUMP_INTEGRITY", f"{label}: dump file does not match its recorded hash"); return "MISSING"
            if pb != rb:
                F.add("D", "FAULT", "PREVIEW_READER_MISMATCH", f"{label}: Preview bytes != Reader bytes (direct comparison)"); return "BYTES_DIFFER"
            return "BYTES_EQUAL_DIRECT"
    if p["sha256"] != r["sha256"]:
        F.add("D", "FAULT", "PREVIEW_READER_MISMATCH", f"{label}: recorded SHA-256 differ"); return "HASH_DIFFER"
    return "RECORDED_SHA256_EQUAL"

def _evaluate_d(ctx, scope, acqs, F, base_dir):
    g = scope.grid
    ref = ctx.get("roiReferences")
    def check_obs(label, o, k, seqs):
        for st, code, text in _obs_problems(o, k, scope, ref):
            F.add("D", st, code, f"{label}: {text}", seqs)
    if ref is None:
        F.add("D", "INCOMPLETE", "ROI_REFERENCES_MISSING", "context has no ROI references")
    for a in acqs:
        if a["_k"] is not None:
            check_obs(f"acquisition seq {a['seq']} frame {a['_k']}", a, a["_k"], [a["seq"]])
    # paused-seek Preview/Reader parity
    for s in ctx.get("seekParity", []):
        tgt = parse_time(_need(s, "target", "seekParity"), "seekParity.target"); k = g.frame_of_pts(tgt)
        if k is None:
            raise InputError(f"seekParity target {fmt(tgt)} not on grid")
        for ad in ("preview", "reader"):
            c = s.get(ad)
            if not c or c.get("returned") is None:
                F.add("D", "INCOMPLETE", "SEEK_BUFFER_MISSING", f"seek {fmt(tgt)} {ad}: no buffer"); continue
            if parse_time(c["returned"], f"seek {ad} returned") != tgt:
                F.add("D", "FAULT", "SEEK_RETURNED_WRONG_TIME", f"seek {fmt(tgt)} {ad}: returned {c['returned']}")
            if c.get("obs"):
                check_obs(f"seek {fmt(tgt)} {ad}", c["obs"], k, [])
        s["_comparison"] = _compare_pair(f"seek {fmt(tgt)}", s.get("preview"), s.get("reader"), F, base_dir)
    # playback Preview/Reader parity samples (plan declared in scope before evaluation)
    readers = {}
    for rs in ctx.get("readerSamples", []):
        readers[_need(rs, "frame", "readerSamples")] = rs
    preview = {}
    for a in acqs:
        if a["_k"] is not None and a.get("fullHash") and a.get("_seg_kind") == "PLAY":
            preview.setdefault(a["_k"], a)
    ctx["_paritySamples"] = {}
    for k in scope.parity_plan:
        p = preview.get(k); r = readers.get(k)
        if p is None or r is None:
            F.add("D", "INCOMPLETE", "PLAYBACK_PARITY_SAMPLE_MISSING", f"frame {k}: " + ("Preview playback hash missing" if p is None else "") + (" Reader sample missing" if r is None else ""))
            ctx["_paritySamples"][k] = "MISSING"; continue
        ctx["_paritySamples"][k] = _compare_pair(f"playback frame {k}", {"sha256": p["fullHash"]}, r, F, None)
    comp = ctx.get("compositor", {})
    for name, c in comp.items():
        if isinstance(c, dict) and c.get("failed"):
            F.add("D", "FAULT", "COMPOSITOR_FAILURE", f"{name}: {c['failed']} failed requests")
    if ctx.get("errors"):
        F.add("D", "FAULT", "HARNESS_ERRORS", f"{ctx['errors'][:3]}")

def _evaluate_e(records, repeats):
    """Provenance only. Never an input to A-D."""
    renders = [r for r in records if r["_type"] == "render"]
    acqmap = {r["seq"]: r for r in records if r["_type"] == "acq"}
    out = {"OBSERVED": [], "INFERRED": [], "NOT_OBSERVABLE": [
        "which compositor request produced which acquired buffer",
        "whether a render request was initiated by a seek or by play start (requests are asynchronous)",
        "physical display presentation"]}
    for rep in repeats:
        acq = [acqmap[s] for s in rep["seqs"]]
        rs = [r for r in renders if r.get("_ct") is not None and acq[0].get("_returned") is not None and r["_ct"] == acq[0]["_returned"] and r.get("adapter", "preview") == "preview"]
        out["OBSERVED"].append({"frame": rep["frame"], "acquisitionSeqs": rep["seqs"], "rendersAtFrameTime": [r["seq"] for r in rs],
                                "ioSurfaceIDs_DIAGNOSTIC_ONLY": {"acquisitions": [a.get("ioSurfaceID") for a in acq], "renders": [r.get("ioSurfaceID") for r in rs]}})
        hs = [a.get("fullHash") for a in acq] + [r.get("fullHash") for r in rs]
        if all(hs) and rs:
            out["INFERRED"].append({"frame": rep["frame"], "content": "CONSISTENT" if len(set(hs)) == 1 else "INCONSISTENT",
                                    "note": "hash equality is consistent with, but never proof of, a render-to-acquisition correspondence"})
    return out

# ---------------------------------------------------------------------------------------------------------------- (5) aggregate
AGG_ORDER = ["V3_INPUT_INVALID", "V3_FAULT", "V3_INCONCLUSIVE", "V3_REVIEW_REQUIRED", "V3_NO_FAULT_OBSERVED"]
def aggregate(F):
    st = [F.status(d) for d in "ABCD"]
    if "FAULT" in st: return "V3_FAULT"
    if "INCOMPLETE" in st: return "V3_INCONCLUSIVE"
    if "REVIEW" in st: return "V3_REVIEW_REQUIRED"
    return "V3_NO_FAULT_OBSERVED"

def validate(evidence, base_dirs=None):
    """Returns a deterministic report dict. Malformed or unsupported evidence -> V3_INPUT_INVALID (fail closed)."""
    rep = {"validator": VERSION, "schema": SCHEMA, "contexts": {}, "limits": [
        "Acquired video-output evidence under controlled conditions only.",
        "Not proof of physical screen presentation, production playback correctness, cross-display colour correctness, export acceptance, performance or release readiness."]}
    try:
        if not isinstance(evidence, dict) or evidence.get("schema") != SCHEMA:
            raise InputError(f"unsupported evidence schema {evidence.get('schema') if isinstance(evidence, dict) else type(evidence).__name__!r}")
        scope = Scope(_need(evidence, "scope", "evidence"))
        ctxs = _need(evidence, "contexts", "evidence")
        if not isinstance(ctxs, list) or not ctxs:
            raise InputError("evidence.contexts must be a non-empty list")
        ids = [c.get("id") for c in ctxs]
        if len(set(ids)) != len(ids) or not all(isinstance(i, str) for i in ids):
            raise InputError("context ids must be unique strings")
        verdicts = []
        import copy as _copy
        for c in ctxs:
            c = _copy.deepcopy(c)                      # v3.1: the caller's evidence is never modified (raw preservation)
            F, info = evaluate_context(c, scope, (base_dirs or {}).get(c["id"]))
            v = aggregate(F); verdicts.append(v)
            rep["contexts"][c["id"]] = {"mode": c.get("mode"), "verdict": v, "domains": {d: F.status(d) for d in "ABCD"},
                                        "E": "REPORTED_SEPARATELY (never a verdict input)", "findings": F.items, **info,
                                        "seekComparisons": {str(scope.grid.frame_of_pts(parse_time(s["target"], "t"))): s.get("_comparison") for s in c.get("seekParity", [])},
                                        "playbackParitySamples": c.get("_paritySamples", {})}
        rep["verdict"] = min(verdicts, key=AGG_ORDER.index)
    except InputError as e:
        rep["verdict"] = "V3_INPUT_INVALID"; rep["inputError"] = str(e); rep["contexts"] = {}
    return rep

# ---------------------------------------------------------------------------------------------------------------- (6) reporting
def to_markdown(rep, title):
    lines = [f"# {title}", "", f"Validator `{rep['validator']}`, schema `{rep['schema']}`. **Verdict: {rep['verdict']}**", ""]
    if rep.get("inputError"):
        lines += [f"Input error: {rep['inputError']}", ""]
    for cid, c in rep["contexts"].items():
        lines += [f"## {cid} — {c['verdict']}", "", "| Domain | Status |", "| --- | --- |"] + [f"| {d} | {s} |" for d, s in c["domains"].items()] + ["| E | reported separately |", ""]
        lines += [f"Raw counts {c['rawCounts']}; unique frames {c['uniqueFrames']}; completion {c['completion']}", ""]
        for f in c["findings"]:
            if f["status"] != "OK" or f["code"] in ("TRANSITION_REPEAT_COMPATIBLE", "NATURAL_COMPLETION", "END_HOLD_RECORDED"):
                lines.append(f"- {f['domain']} {f['status']} `{f['code']}` {f['detail']}")
        lines += ["", f"Repeats: {json.dumps(c['repeats'])}", f"Seek comparisons: {json.dumps(c['seekComparisons'])}",
                  f"Playback parity samples: {json.dumps(c['playbackParitySamples'])}", ""]
    lines += ["Limits: " + " ".join(rep["limits"]), ""]
    return "\n".join(lines)
