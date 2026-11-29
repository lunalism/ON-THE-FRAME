"""Read-only offline replay of preserved task 146 / task 149 evidence under shared-playback-v3.

Usage:
  python3 -I -B replay.py --task146 <task146 results dir> --task149 <task149 results dir> --refs <task145 predeclared-references.json> --out <new dir>

The output directory must not exist or must be empty, and must lie outside every input evidence directory. Inputs are
opened read-only; dump files are compared byte-for-byte in place. Writes adapted evidence, a JSON report and a Markdown
report per replay, plus run-info.json (validator source hashes, input hashes, command). Replay results are new offline
reinterpretations (TASK146_V3_OFFLINE_REPLAY / TASK149_V3_OFFLINE_REPLAY) and never replace historical verdicts.
"""
import argparse, hashlib, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import shared_playback_v3 as v3          # noqa: E402
import adapters                          # noqa: E402

def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()

def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--task146", required=True); ap.add_argument("--task149", required=True)
    ap.add_argument("--refs", required=True); ap.add_argument("--out", required=True)
    a = ap.parse_args(argv)
    out = os.path.abspath(a.out)
    for src in (a.task146, a.task149, os.path.dirname(a.refs)):
        s = os.path.abspath(src)
        if out == s or out.startswith(s + os.sep):
            sys.exit(f"refusing to write inside evidence directory {s}")
    if os.path.exists(out) and os.listdir(out):
        sys.exit(f"output directory {out} is not empty")
    os.makedirs(out, exist_ok=True)
    refs = json.load(open(a.refs))
    info = {"validator": v3.VERSION, "command": " ".join(["python3", "-I", "-B", os.path.basename(__file__)] + argv),
            "sources": {f: sha(os.path.join(HERE, f)) for f in ("shared_playback_v3.py", "adapters.py", "replay.py")},
            "inputs": {"refs": {"path": a.refs, "sha256": sha(a.refs)}}, "results": {}}
    for name, d, fn in (("TASK146_V3_OFFLINE_REPLAY", a.task146, adapters.adapt_task146), ("TASK149_V3_OFFLINE_REPLAY", a.task149, adapters.adapt_task149)):
        run = os.path.join(d, "runtime", "proof"); rp = os.path.join(run, "shared-playback-proof-result.json")
        info["inputs"][name] = {"path": rp, "sha256": sha(rp)}
        ev = fn(json.load(open(rp)), refs)
        rep = v3.validate(ev, base_dirs={c["id"]: os.path.join(run, "out") for c in ev["contexts"]})
        rep["replay"] = name; rep["adapter"] = ev["adapter"]
        rep["historicalVerdictUnchanged"] = {"TASK146_V3_OFFLINE_REPLAY": "task 146 PLAYBACK_TIMING_OR_PIXEL_FAIL", "TASK149_V3_OFFLINE_REPLAY": "task 149 DIAG149_NO_FAULT_OBSERVED_REPEAT_RECORDED"}[name]
        json.dump(ev, open(os.path.join(out, f"{name}.evidence.json"), "w"), indent=1, sort_keys=True)
        json.dump(rep, open(os.path.join(out, f"{name}.json"), "w"), indent=1, sort_keys=True, default=str)
        open(os.path.join(out, f"{name}.md"), "w").write(v3.to_markdown(rep, name))
        info["results"][name] = {"verdict": rep["verdict"], **{cid: {"verdict": c["verdict"], "domains": c["domains"]} for cid, c in rep["contexts"].items()}}
        print(name, rep["verdict"], {cid: (c["verdict"], c["domains"]) for cid, c in rep["contexts"].items()})
    json.dump(info, open(os.path.join(out, "run-info.json"), "w"), indent=1, sort_keys=True)

if __name__ == "__main__":
    main(sys.argv[1:])
