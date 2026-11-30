"""Frozen runtime driver for shared-playback-v3 DEBUG evidence (task 152; v3.2 task 154: after-close requirement, scenario checkpoints,
partial-run recovery).

Usage (PROPOSED for a separately approved runtime task):
  python3 -I -B validate_runtime.py --run-dir <runtime proof dir> --refs <task 145 predeclared-references.json> --out <new dir>
  python3 -I -B validate_runtime.py --evidence <shared-playback-v3-evidence.json> --refs <refs> --dumps <out dir> --out <new dir>

Run directory layout written by the app (contract §13.4):
  checkpoints/<mode>-<Sxx>.json   one finalized checkpoint per scenario (schema shared-playback-v3-checkpoint/1), written to a
                                  temporary name and renamed; never overwritten
  run-index.json                  expected ids, persisted checkpoints with SHA-256 and status, failures (schema .../run-index/1)
  shared-playback-v3-evidence.json  aggregate evidence (compatibility)
  run-complete.json               finalization marker written by the app only after every checkpoint and the aggregate persisted
  run-outcome.json                optional wrapper record (timeout / guard stop / exit); never a finalization marker
  out/*.nv12                      S07 dumps

This driver:
  * refuses to write inside an input directory and refuses a non-empty output directory;
  * checks the app-declared scope, requirements, mode/scenario/render context against the frozen plan (RUNTIME_PLAN_MISMATCH ->
    V3_INPUT_INVALID), and requires roiReferences to come from the predeclared task 145 file;
  * uses the aggregate only when the finalization marker authenticates it; otherwise recovers the finalized, index-authenticated
    checkpoints and reports the run as PARTIAL. A partial run never yields V3_NO_FAULT_OBSERVED or V3_REVIEW_REQUIRED for the run;
    faults proven in recovered scenarios are kept. Integrity failures of indexed evidence are input errors, not playback findings.
It never edits the evidence.
"""
import argparse, copy, hashlib, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import shared_playback_v3 as v3          # noqa: E402
import adapters                          # noqa: E402

MODES = ("linearLight", "encodedDomain")
FULL = [0, 15, 29, 30, 45, 59, 60, 89]
CHECKPOINT_SCHEMA = "shared-playback-v3-checkpoint/1"
INDEX_SCHEMA = "shared-playback-v3-run-index/1"
MARKER_SCHEMA = "shared-playback-v3-run-complete/1"
RENDER_CONTEXT = {m: f"proof152-{m}" for m in MODES}      # RenderSnapshot ids used by the DEBUG harness
# Frozen per-scenario requirements (contract §12.8, v3.2 §13). Declared before any runtime evidence exists.
_AC = {"afterCloseRequired": True}
SCENARIOS = {
    "S01": {"fullPlayback": True, "completionRequired": True, "paritySamplePlan": FULL, "terminalAcquisitionLimit": 1, "pausedSeekTargetRequired": True,
            "restartRequired": True, "requiredPlayTransitions": ["afterPausedSeek", "afterPausedSeek"], **_AC},
    "S02": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "requiredPlayTransitions": ["afterPausedSeek", "resume"], **_AC},
    "S03": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "requiredPlayTransitions": ["afterPausedSeek"], **_AC},
    "S04": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "requiredPlayTransitions": ["afterPausedSeek", "afterPausedSeek", "resume"], **_AC},
    "S05": {"fullPlayback": False, "completionRequired": False, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "supersessionRequired": True, **_AC},
    "S06": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "backwardSeekRequired": True, "requiredPlayTransitions": ["afterPausedSeek", "seekWhilePlaying"], **_AC},
    "S07": {"fullPlayback": False, "completionRequired": False, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "seekParityTargets": [3, 15, 29, 31, 75], **_AC},
}
EXPECTED = [f"{m}/{s}" for m in MODES for s in sorted(SCENARIOS)]
REF_KEY = {"linearLight": "A_linearLight", "encodedDomain": "B_encodedDomain"}

def sha(p):
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()

def checkpoint_name(cid):
    return cid.replace("/", "-") + ".json"

def check_context(c):
    bad = []
    cid = c.get("id") if isinstance(c, dict) else None
    if cid not in EXPECTED:
        return [f"unexpected context id {cid!r}"]
    mode, scen = cid.split("/")
    if c.get("mode") != mode or c.get("scenario") != scen:
        bad.append(f"{cid}: mode/scenario fields {c.get('mode')!r}/{c.get('scenario')!r} do not match the id")
    if c.get("renderContext") != RENDER_CONTEXT[mode]:
        bad.append(f"{cid}: renderContext {c.get('renderContext')!r} differs from {RENDER_CONTEXT[mode]!r}")
    if c.get("requirements") != SCENARIOS[scen]:
        bad.append(f"{cid}: requirements differ from the frozen scenario plan")
    if c.get("roiReferences") is not None:
        bad.append(f"{cid}: roiReferences must come from the predeclared reference file, not from the app")
    return bad

def check_plan(evidence):
    """Returns a list of plan mismatches (empty when the evidence matches the frozen scope and scenario plan)."""
    if not isinstance(evidence, dict):
        return ["evidence is not an object"]
    bad = []
    if evidence.get("scope") != adapters.FIXTURE_SCOPE:
        bad.append("scope differs from the frozen fixture scope")
    ctxs = evidence.get("contexts", []) if isinstance(evidence.get("contexts"), list) else []
    ids = [c.get("id") if isinstance(c, dict) else None for c in ctxs]
    if len(ids) != len(set(map(str, ids))):
        bad.append("duplicate context ids")
    for c in ctxs:
        bad += check_context(c)
    return bad

def _invalid(msg, extra=None):
    rep = {"validator": v3.VERSION, "schema": v3.SCHEMA, "verdict": "V3_INPUT_INVALID", "inputError": msg, "contexts": {}}
    rep.update(extra or {})
    return rep

def run(evidence, refs, dumps_dir, partial=None):
    """Pure core. Returns (report, injected evidence). `partial` lists reasons the run is not a finalized complete run."""
    bad = check_plan(evidence)
    if bad:
        return _invalid("RUNTIME_PLAN_MISMATCH: " + "; ".join(bad), {"partialRun": partial} if partial else None), evidence
    ev = copy.deepcopy(evidence)
    for c in ev["contexts"]:
        c["roiReferences"] = refs[REF_KEY[c["mode"]]]
    rep = v3.validate(ev, base_dirs={c["id"]: dumps_dir for c in ev["contexts"]} if dumps_dir else None)
    missing = [cid for cid in EXPECTED if cid not in rep.get("contexts", {})]
    reasons = list(partial or []) + ([f"SCENARIO_MISSING: {missing}"] if missing else [])
    rep["runtimePlan"] = {"expectedContexts": EXPECTED, "missingContexts": missing, "scenarios": SCENARIOS,
                          "roiReferences": "inserted per mode from the predeclared task 145 reference file"}
    if missing:
        rep["scenarioMissing"] = missing
    if reasons:
        rep["partialRun"] = reasons
        if rep["verdict"] in ("V3_REVIEW_REQUIRED", "V3_NO_FAULT_OBSERVED"):
            rep["verdict"] = "V3_INCONCLUSIVE"          # never complete 14-scenario acceptance from partial evidence
    return rep, ev

def _load_json(path):
    with open(path, "rb") as f:
        return json.loads(f.read().decode("utf-8"))

def load_run_dir(d):
    """Returns (evidence or None, partial reasons, input errors, provenance). Reads only; never repairs."""
    errs, partial, prov = [], [], {"mode": None}
    ip = os.path.join(d, "run-index.json")
    try:
        idx = _load_json(ip)
    except (OSError, ValueError) as e:
        return None, partial, [f"run-index.json unreadable: {e}"], prov
    if not isinstance(idx, dict) or idx.get("schema") != INDEX_SCHEMA or not isinstance(idx.get("runId"), str) or idx.get("expected") != EXPECTED \
            or not isinstance(idx.get("persisted"), list) or not isinstance(idx.get("failed", []), list):
        return None, partial, ["run-index.json schema, runId or expected scenario list invalid"], prov
    run_id = idx["runId"]; prov.update({"runId": run_id, "indexSha256": sha(ip)})
    agg_p, mk_p = os.path.join(d, "shared-playback-v3-evidence.json"), os.path.join(d, "run-complete.json")
    oc_p = os.path.join(d, "run-outcome.json")
    if os.path.exists(oc_p):
        try:
            prov["wrapperOutcome"] = _load_json(oc_p)
        except (OSError, ValueError) as e:
            errs.append(f"run-outcome.json unreadable: {e}")
    # finalized complete run: marker authenticates index and aggregate
    if os.path.exists(mk_p):
        try:
            mk = _load_json(mk_p)
            agg = _load_json(agg_p)
        except (OSError, ValueError) as e:
            return None, partial, [f"finalization marker or aggregate unreadable: {e}"], prov
        ok = isinstance(mk, dict) and mk.get("schema") == MARKER_SCHEMA and mk.get("runId") == run_id and mk.get("indexSha256") == prov["indexSha256"] \
            and mk.get("evidenceSha256") == sha(agg_p) and isinstance(agg, dict) and isinstance(agg.get("run"), dict) and agg["run"].get("runId") == run_id
        if not ok:
            return None, partial, ["run-complete.json does not authenticate run-index.json and the aggregate evidence for this runId"], prov
        st = [p.get("status") for p in idx["persisted"] if isinstance(p, dict)]
        if sorted(p.get("id") for p in idx["persisted"] if isinstance(p, dict)) != sorted(EXPECTED) or any(x != "completed" for x in st) or idx.get("failed"):
            partial.append("finalization marker present but the index does not list 14 completed checkpoints")
        prov["mode"] = "finalized-aggregate"
        return agg, partial, errs, prov
    # recovery from finalized checkpoints only
    prov["mode"] = "checkpoint-recovery"
    partial.append("RUN_NOT_FINALIZED: no run-complete.json written by the app")
    ctxs, scope, seen = [], None, set()
    for p in idx["persisted"]:
        if not isinstance(p, dict) or not isinstance(p.get("id"), str) or not isinstance(p.get("file"), str) or not isinstance(p.get("sha256"), str):
            errs.append(f"run-index persisted entry malformed: {p!r}"); continue
        if p["id"] in seen:
            errs.append(f"duplicate scenario {p['id']} in run-index"); continue
        seen.add(p["id"])
        if p["id"] not in EXPECTED or p["file"] != checkpoint_name(p["id"]):
            errs.append(f"invalid scenario identifier or checkpoint name {p['id']!r}/{p['file']!r}"); continue
        cp = os.path.join(d, "checkpoints", p["file"])
        try:
            if sha(cp) != p["sha256"]:
                errs.append(f"checkpoint {p['file']} does not match its indexed SHA-256 (truncated or modified)"); continue
            ck = _load_json(cp)
        except (OSError, ValueError) as e:
            errs.append(f"checkpoint {p['file']} unreadable: {e}"); continue
        if not isinstance(ck, dict) or ck.get("schema") != CHECKPOINT_SCHEMA or ck.get("runId") != run_id or not isinstance(ck.get("context"), dict) \
                or ck["context"].get("id") != p["id"] or ck.get("status") not in ("completed", "incomplete") or ck.get("status") != p.get("status"):
            errs.append(f"checkpoint {p['file']} schema, runId, id or status mismatch"); continue
        if scope is None:
            scope = ck.get("scope")
        elif ck.get("scope") != scope:
            errs.append(f"checkpoint {p['file']} scope differs from other checkpoints"); continue
        if ck["status"] != "completed":
            partial.append(f"SCENARIO_INCOMPLETE: {p['id']}")
        ctxs.append(ck["context"])
    for f in idx.get("failed", []):
        partial.append(f"CHECKPOINT_FAILED: {f!r}")
    got = {c["id"] for c in ctxs}
    for name in sorted(os.listdir(os.path.join(d, "checkpoints"))) if os.path.isdir(os.path.join(d, "checkpoints")) else []:
        if name.endswith(".tmp"):
            partial.append(f"TEMPORARY_FILE_IGNORED: {name}")
        elif name not in {checkpoint_name(c) for c in got}:
            partial.append(f"UNINDEXED_FILE_IGNORED: {name}")
    if errs:
        return None, partial, errs, prov
    if not ctxs:
        return None, partial, ["no finalized checkpoint could be recovered"], prov
    return {"schema": v3.SCHEMA, "scope": scope, "contexts": ctxs, "run": {"runId": run_id, "recoveredFromCheckpoints": True}}, partial, errs, prov

def run_dir(d, refs, dumps_dir=None):
    ev, partial, errs, prov = load_run_dir(d)
    if errs or ev is None:
        rep = _invalid("RUN_EVIDENCE_INTEGRITY: " + "; ".join(errs or ["no evidence"]), {"runEvidence": prov, "partialRun": partial})
        return rep
    rep, _ = run(ev, refs, dumps_dir if dumps_dir is not None else os.path.join(d, "out"), partial)
    rep["runEvidence"] = prov
    return rep

def main(argv):
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--evidence"); g.add_argument("--run-dir")
    ap.add_argument("--refs", required=True); ap.add_argument("--dumps"); ap.add_argument("--out", required=True)
    a = ap.parse_args(argv)
    out = os.path.abspath(a.out)
    srcs = [os.path.dirname(os.path.abspath(a.refs))] + ([os.path.abspath(a.run_dir)] if a.run_dir else [os.path.dirname(os.path.abspath(a.evidence))]) \
        + ([os.path.abspath(a.dumps)] if a.dumps else [])
    for src in srcs:
        if out == src or out.startswith(src + os.sep):
            sys.exit(f"refusing to write inside input directory {src}")
    if os.path.exists(out) and os.listdir(out):
        sys.exit(f"output directory {out} is not empty")
    if a.evidence and not a.dumps:
        sys.exit("--dumps is required with --evidence")
    os.makedirs(out, exist_ok=True)
    refs = _load_json(a.refs)
    if a.run_dir:
        rep = run_dir(a.run_dir, refs, a.dumps)
        inputs = {"runDir": a.run_dir, **({"index": sha(os.path.join(a.run_dir, "run-index.json"))} if os.path.exists(os.path.join(a.run_dir, "run-index.json")) else {})}
    else:
        rep, _ = run(_load_json(a.evidence), refs, a.dumps)
        inputs = {"evidence": {"path": a.evidence, "sha256": sha(a.evidence)}}
    with open(os.path.join(out, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, sort_keys=True, default=str)
    with open(os.path.join(out, "report.md"), "w") as f:
        f.write(v3.to_markdown(rep, "TASK155_RUNTIME_V32 (frozen driver)"))
    info = {"validator": v3.VERSION, "command": " ".join(["python3", "-I", "-B", os.path.basename(__file__)] + argv),
            "sources": {n: sha(os.path.join(HERE, n)) for n in ("shared_playback_v3.py", "adapters.py", "validate_runtime.py")},
            "inputs": inputs, "refs": {"path": a.refs, "sha256": sha(a.refs)}, "verdict": rep["verdict"], "partialRun": rep.get("partialRun")}
    with open(os.path.join(out, "run-info.json"), "w") as f:
        json.dump(info, f, indent=1, sort_keys=True)
    print(rep["verdict"], {cid: c["verdict"] for cid, c in rep.get("contexts", {}).items()}, "partial" if rep.get("partialRun") else "")

if __name__ == "__main__":
    main(sys.argv[1:])
