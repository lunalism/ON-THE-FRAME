"""Explicit read-only adapters: historical task 146 / task 149 result JSON -> shared-playback-v3 evidence.

Rules: raw values are copied unchanged; every field mapping, every unavailable field and every derivation is recorded in
`adapter`; no missing mandatory evidence is synthesized; no lifecycle event is invented. Original files are only read.
"""
import re
from fractions import Fraction

FIXTURE_SCOPE = {
    # task 117 SD709 x3 scene (tasks 146/149). Fixture-specific; NOT a general product requirement.
    "frameRate": [30, 1], "frameCount": 90, "duration": "90/30",
    "identity": {"sid": 226, "modulo": 30},
    "format": "420v", "width": 1920, "height": 1080, "attachments": "ITU_R_709_2/ITU_R_709_2/ITU_R_709_2",
    "roiTolerance": 0.5,
    # Playback Preview/Reader parity sample plan, declared before any new runtime evidence (task 151):
    # startup 0, interior 15 and 45, source-repeat boundaries 29/30 and 59/60, final 89.
    "paritySamplePlan": [0, 15, 29, 30, 45, 59, 60, 89],
    "completionRequired": True, "terminalAcquisitionLimit": 1, "pausedSeekTargetRequired": True,
}

def _refs(refs, mode):
    return refs["A_linearLight" if mode == "linearLight" else "B_encodedDomain"]

def _gap_seconds(wake_ms):
    """Largest recorded poll-wake interval (float milliseconds in the source) as an exact decimal rational of seconds.
    Float-derived; used only for the coverage-adequacy question, never for frame-interval membership."""
    if not wake_ms:
        return None
    f = Fraction(repr(max(wake_ms))) / 1000
    return f"{f.numerator}/{f.denominator}"

def _seek_parity(m):
    out = []
    for s in m.get("seeks", []):
        e = {"target": f"{s['frame']}/30"}
        for ad in ("preview", "reader"):
            c, o = s.get(ad) or {}, s.get(f"{ad}Obs")
            if o is None or c.get("file") is None:
                e[ad] = None; continue
            e[ad] = {"returned": c.get("returnedTime"), "sha256": c.get("sha256"), "file": c.get("file"),
                     "obs": {"sid": o.get("sid"), "frameCode": o.get("frameCode"), "format": o.get("format"), "attachments": o.get("attachments"), "rois": o.get("rois")}}
        out.append(e)
    return out

def _decimal(s):
    f = Fraction(s)
    return f"{f.numerator}/{f.denominator}"

def adapt_task149(res, refs):
    contexts, notes = [], []
    for m in res["modes"]:
        tr = m["trace"]; mode = m["mode"]
        events, pending, n = [], {}, 0
        for e in tr["events"]:
            k, d = e["kind"], e["detail"]
            base = {"seq": e["seq"], "t": e["t"], "rawKind": k, "rawDetail": d, "rawPhase": e["phase"]}
            if k == "seekRequested":
                label = d.split(" ")[0]; n += 1; sid = f"seek{n}"; pending.setdefault(label, []).append(sid)
                events.append({**base, "kind": "seekRequested", "id": sid, "target": label})
            elif k == "seekCompletionCallback":
                label = d.split(" ")[0]; mt = re.search(r"finished=(true|false)", d)
                sid = pending.get(label, [None]).pop(0) if pending.get(label) else None
                if sid is None or mt is None:
                    events.append({**base, "kind": "info", "note": "unpaired seek callback"}); continue
                events.append({**base, "kind": "seekCompleted", "id": sid, "finished": mt.group(1) == "true"})
            elif k == "playCommandIssued":
                events.append({**base, "kind": "playCommand"})
            elif k == "pauseRequested":
                events.append({**base, "kind": "pauseCommand"})          # item time at pause NOT recorded in task 149
            elif k == "observedPlayerRate":
                mt = re.match(r"rate (\S+) timeControl (\S+)", d)
                events.append({**base, "kind": "observedState", "rate": _decimal(mt.group(1)), "timeControl": mt.group(2)})
            else:
                # includes playbackCompleted: the harness loop exit (item time >= 89/30 and rate 0) is NOT an authoritative
                # end-of-item notification and is therefore not mapped to endOfItem.
                events.append({**base, "kind": "info"})
        acqs = []
        for a in tr["acquisitions"]:
            acqs.append({"seq": a["seq"], "t": a["t"], "requested": a["requestedItemTime"], "returned": a["returnedTime"], "hasNew": a["hasNew"],
                         "sid": a["sid"], "frameCode": a["frameCode"], "format": a["format"], "width": a["width"], "height": a["height"],
                         "attachments": a["attachments"], "roiHash": a["roiHash"], "fullHash": a.get("fullHash"), "rois": a["rois"],
                         "ioSurfaceID": a.get("ioSurfaceID"), "bufferAddress": a.get("bufferAddress"), "itemCurrentTime": a.get("itemCurrentTime"),
                         "rawContext": a["context"], "rawPhase": a["phase"]})
        polls = [{"seq": p["seq"], "t": p["t"], "requested": p["detail"].split(" ")[-1], "hasNew": False} for p in tr.get("hasNewFalseEarly", [])]
        renders = [{"seq": r["seq"], "t": r["t"], "adapter": r["adapter"], "requestSequence": r["requestSequence"], "compositionTime": r["compositionTime"],
                    "roiHash": r["roiHash"], "fullHash": r.get("fullHash"), "ioSurfaceID": r.get("ioSurfaceID")} for r in tr["renders"]]
        comp = m.get("compositor", {})
        preview_renders = sum(1 for r in renders if r["adapter"] == "preview")
        contexts.append({
            "id": mode, "mode": mode, "roiReferences": _refs(refs, mode),
            "trace": {"complete": tr.get("dropped", 0) == 0, "dropped": tr.get("dropped", 0), "events": events, "acquisitions": acqs, "polls": polls,
                      "renders": renders, "maxPollGap": _gap_seconds(m["playback"].get("wakeIntervalsMs")),
                      "renderTraceComplete": preview_renders == comp.get("preview", {}).get("finished")},
            "seekParity": _seek_parity(m), "readerSamples": [],
            "compositor": comp, "errors": m.get("errors", []),
        })
    notes += [
        "events: seekRequested/seekCompletionCallback -> seekRequested/seekCompleted; ids seekN assigned in request order and paired with callbacks by identical time label (derived from raw detail strings)",
        "playCommandIssued -> playCommand; pauseRequested -> pauseCommand (pause item time unavailable); observedPlayerRate -> observedState (rate parsed exactly from decimal text)",
        "playbackCompleted (harness loop exit) -> info, NOT endOfItem: no AVPlayerItemDidPlayToEndTime evidence was recorded",
        "acquisitions: requestedItemTime->requested, returnedTime->returned, other fields copied; rawContext/rawPhase kept",
        "polls: only the first 50 early hasNew=false polls were recorded (hasNewFalseEarly); per-phase totals exist only as counts",
        "trace.complete := (dropped == 0) as recorded by the harness recorder; renderTraceComplete := preview hook records == compositor finished count",
        "maxPollGap := max(playback.wakeIntervalsMs) converted from float text (coverage adequacy only)",
        "readerSamples: UNAVAILABLE (task 149 recorded Reader buffers only for paused seeks 3/15/29/31/75)",
    ]
    unavailable = ["authoritative end-of-item notification", "item time at pause", "playback Reader samples", "full-frame hash beyond the first 5 acquisitions and time-0 acquisitions", "complete poll list"]
    return {"schema": "shared-playback-v3-evidence/1", "scope": FIXTURE_SCOPE, "contexts": contexts,
            "adapter": {"name": "task149", "mappings": notes, "unavailable": unavailable}}

def adapt_task146(res, refs):
    contexts = []
    for m in res["modes"]:
        mode = m["mode"]; pb = m["playback"]
        acqs = []
        for i, f in enumerate(pb["frames"]):
            acqs.append({"seq": i, "t": f["wall"], "returned": f["time"], "sid": f["sid"], "frameCode": f["frameCode"], "format": f["format"],
                         "attachments": f["attachments"], "rois": f["rois"], "container": "playback.frames"})
        renders = []
        for line in m.get("renderedFrames", {}).get("preview", []):
            mt = re.match(r"(\d+)/(\d+) seq (\d+)", line)
            if mt:
                renders.append({"seq": 100000 + int(mt.group(3)), "adapter": "preview", "requestSequence": int(mt.group(3)), "compositionTime": f"{mt.group(1)}/{mt.group(2)}"})
        comp = m.get("compositor", {})
        contexts.append({
            "id": mode, "mode": mode, "roiReferences": _refs(refs, mode),
            "trace": {"complete": None, "events": [], "acquisitions": acqs, "renders": renders, "maxPollGap": _gap_seconds(pb.get("wakeIntervalsMs")),
                      "renderTraceComplete": len(renders) == comp.get("preview", {}).get("finished")},
            "seekParity": _seek_parity(m), "readerSamples": [], "compositor": comp, "errors": m.get("errors", []),
        })
    notes = [
        "acquisitions: playback.frames in recorded list order; seq := list index (raw order), t := wall (seconds since play command, float); returned := time",
        "renders: renderedFrames.preview text parsed for composition time and request sequence; seq offset 100000 keeps them out of the acquisition order (renders carry no host time in task 146)",
        "no lifecycle events exist in task 146 and none are invented; acquisitions stay UNSEGMENTED (container playback.frames)",
        "trace.complete := not asserted (task 146 recorded no completeness marker)",
        "maxPollGap := max(playback.wakeIntervalsMs) converted from float text (coverage adequacy only)",
    ]
    unavailable = ["requested item time", "hasNew per acquisition", "width/height per playback acquisition", "ROI hash", "full-frame hash", "lifecycle events",
                   "end-of-item notification", "playback Reader samples", "render host times and hashes"]
    return {"schema": "shared-playback-v3-evidence/1", "scope": FIXTURE_SCOPE, "contexts": contexts,
            "adapter": {"name": "task146", "mappings": notes, "unavailable": unavailable}}
