"""Frozen runtime driver for shared-playback-v3 DEBUG evidence (SP-EXPORT-E4D-SHARED-PLAYBACK-V3-FINALIZATION-AND-RUNTIME-PREP-152).

Usage (PROPOSED for a separately approved runtime task):
  python3 -I -B validate_runtime.py --evidence <shared-playback-v3-evidence.json> --refs <task 145 predeclared-references.json> \
      --dumps <runtime out dir with *.nv12> --out <new dir>

The app emits evidence in schema shared-playback-v3-evidence/1. This driver:
  * refuses to write inside the evidence, dump or reference directories, and refuses a non-empty output directory;
  * checks that the app-declared scope equals the frozen fixture scope (adapters.FIXTURE_SCOPE) and that every context's
    `requirements` equals the frozen scenario plan below, so the app can never weaken a requirement;
  * inserts the predeclared ROI references (task 145, independent of the candidate output) per colour mode, and records it;
  * validates with the frozen validator, then marks any expected context that is absent as SCENARIO_MISSING (INCONCLUSIVE);
  * writes report.json, report.md and run-info.json (validator source hashes, input hashes, command).
It never edits the evidence. A plan mismatch is reported as RUNTIME_PLAN_MISMATCH and the verdict is V3_INPUT_INVALID.
"""
import argparse, copy, hashlib, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import shared_playback_v3 as v3          # noqa: E402
import adapters                          # noqa: E402

MODES = ("linearLight", "encodedDomain")
FULL = [0, 15, 29, 30, 45, 59, 60, 89]
# Frozen per-scenario requirements (contract §12.8). Declared before any task 152 runtime evidence exists.
SCENARIOS = {
    "S01": {"fullPlayback": True, "completionRequired": True, "paritySamplePlan": FULL, "terminalAcquisitionLimit": 1, "pausedSeekTargetRequired": True,
            "restartRequired": True, "requiredPlayTransitions": ["afterPausedSeek", "afterPausedSeek"]},
    "S02": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "requiredPlayTransitions": ["afterPausedSeek", "resume"]},
    "S03": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "requiredPlayTransitions": ["afterPausedSeek"]},
    "S04": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "requiredPlayTransitions": ["afterPausedSeek", "afterPausedSeek", "resume"]},
    "S05": {"fullPlayback": False, "completionRequired": False, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "supersessionRequired": True},
    "S06": {"fullPlayback": False, "completionRequired": True, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "backwardSeekRequired": True, "requiredPlayTransitions": ["afterPausedSeek", "seekWhilePlaying"]},
    "S07": {"fullPlayback": False, "completionRequired": False, "paritySamplePlan": [], "pausedSeekTargetRequired": True,
            "seekParityTargets": [3, 15, 29, 31, 75]},
}
EXPECTED = [f"{m}/{s}" for m in MODES for s in sorted(SCENARIOS)]
REF_KEY = {"linearLight": "A_linearLight", "encodedDomain": "B_encodedDomain"}

def sha(p):
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()

def check_plan(evidence):
    """Returns a list of plan mismatches (empty when the evidence matches the frozen scope and scenario plan)."""
    bad = []
    if not isinstance(evidence, dict):
        return ["evidence is not an object"]
    if evidence.get("scope") != adapters.FIXTURE_SCOPE:
        bad.append("scope differs from the frozen fixture scope")
    for c in evidence.get("contexts", []) if isinstance(evidence.get("contexts"), list) else []:
        cid = c.get("id") if isinstance(c, dict) else None
        if cid not in EXPECTED:
            bad.append(f"unexpected context id {cid!r}"); continue
        mode, scen = cid.split("/")
        if c.get("mode") != mode or c.get("scenario") != scen:
            bad.append(f"{cid}: mode/scenario fields {c.get('mode')!r}/{c.get('scenario')!r} do not match the id")
        if c.get("requirements") != SCENARIOS[scen]:
            bad.append(f"{cid}: requirements differ from the frozen scenario plan")
        if c.get("roiReferences") is not None:
            bad.append(f"{cid}: roiReferences must come from the predeclared reference file, not from the app")
    return bad

def run(evidence, refs, dumps_dir):
    """Pure core used by main() and the tests. Returns (report, injected evidence)."""
    bad = check_plan(evidence)
    if bad:
        return {"validator": v3.VERSION, "schema": v3.SCHEMA, "verdict": "V3_INPUT_INVALID", "inputError": "RUNTIME_PLAN_MISMATCH: " + "; ".join(bad), "contexts": {}}, evidence
    ev = copy.deepcopy(evidence)
    for c in ev["contexts"]:
        c["roiReferences"] = refs[REF_KEY[c["mode"]]]
    rep = v3.validate(ev, base_dirs={c["id"]: dumps_dir for c in ev["contexts"]} if dumps_dir else None)
    missing = [cid for cid in EXPECTED if cid not in rep.get("contexts", {})]
    rep["runtimePlan"] = {"expectedContexts": EXPECTED, "missingContexts": missing, "scenarios": SCENARIOS,
                          "roiReferences": "inserted per mode from the predeclared task 145 reference file"}
    if missing and rep["verdict"] in ("V3_REVIEW_REQUIRED", "V3_NO_FAULT_OBSERVED"):
        rep["verdict"] = "V3_INCONCLUSIVE"
    if missing:
        rep["scenarioMissing"] = missing
    return rep, ev

def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--evidence", required=True); ap.add_argument("--refs", required=True)
    ap.add_argument("--dumps", required=True); ap.add_argument("--out", required=True)
    a = ap.parse_args(argv)
    out = os.path.abspath(a.out)
    for src in (os.path.dirname(os.path.abspath(a.evidence)), os.path.abspath(a.dumps), os.path.dirname(os.path.abspath(a.refs))):
        if out == src or out.startswith(src + os.sep):
            sys.exit(f"refusing to write inside input directory {src}")
    if os.path.exists(out) and os.listdir(out):
        sys.exit(f"output directory {out} is not empty")
    os.makedirs(out, exist_ok=True)
    with open(a.evidence) as f:
        evidence = json.load(f)
    with open(a.refs) as f:
        refs = json.load(f)
    rep, ev = run(evidence, refs, a.dumps)
    with open(os.path.join(out, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, sort_keys=True, default=str)
    with open(os.path.join(out, "report.md"), "w") as f:
        f.write(v3.to_markdown(rep, "TASK152_RUNTIME_V3 (frozen driver)"))
    info = {"validator": v3.VERSION, "command": " ".join(["python3", "-I", "-B", os.path.basename(__file__)] + argv),
            "sources": {f: sha(os.path.join(HERE, f)) for f in ("shared_playback_v3.py", "adapters.py", "validate_runtime.py")},
            "inputs": {"evidence": {"path": a.evidence, "sha256": sha(a.evidence)}, "refs": {"path": a.refs, "sha256": sha(a.refs)}},
            "verdict": rep["verdict"]}
    with open(os.path.join(out, "run-info.json"), "w") as f:
        json.dump(info, f, indent=1, sort_keys=True)
    print(rep["verdict"], {cid: c["verdict"] for cid, c in rep.get("contexts", {}).items()})

if __name__ == "__main__":
    main(sys.argv[1:])
