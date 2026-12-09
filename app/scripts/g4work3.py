# -*- coding: utf-8 -*-
"""Task 252 final G4 v3 workloads: copy of g4/g4work.py (unchanged modes) plus normal / escape / sleep / exitparent. Original doc: Task 252 extension G4 synthetic workloads (bounded; reduced test-local thresholds). Each step appends its allocated total to --trace.
modes: grow STEP_MIB DT_S MAX_MIB | tree N STEP_MIB DT_S MAX_MIB | orphan STEP_MIB DT_S MAX_MIB | spike MIB HOLD_S | ignint STEP DT MAX
       disk DIR CHUNK_MIB DT_S MAX_MIB | rlimit LIMIT_MIB ALLOC_MIB"""
import os, sys, time, signal, resource
trace = sys.argv[1]; mode = sys.argv[2]; args = sys.argv[3:]
def note(s):
    with open(trace, "a") as f: f.write(f"{time.time():.4f} {os.getpid()} {s}\n")
def grow(step, dt, mx):
    blocks = []; tot = 0
    while tot < mx:
        b = bytearray(step << 20)
        for i in range(0, len(b), 4096): b[i] = 1
        blocks.append(b); tot += step; note(f"alloc {tot}")
        time.sleep(dt)
    note("reached max"); time.sleep(30)
if mode == "grow": grow(int(args[0]), float(args[1]), int(args[2]))
elif mode == "ignint":
    signal.signal(signal.SIGINT, signal.SIG_IGN); signal.signal(signal.SIGTERM, signal.SIG_IGN); note("ignoring INT/TERM")
    grow(int(args[0]), float(args[1]), int(args[2]))
elif mode == "tree":
    n = int(args[0]); kids = []
    for k in range(n):
        p = os.fork()
        if p == 0: grow(int(args[1]), float(args[2]), int(args[3])); os._exit(0)
        kids.append(p)
    note(f"children {kids}"); time.sleep(60)
elif mode == "orphan":
    p = os.fork()
    if p == 0:
        q = os.fork()
        if q == 0: note(f"grandchild ppid {os.getppid()}"); time.sleep(0.3); note(f"grandchild reparented ppid {os.getppid()} pgid {os.getpgrp()}"); grow(int(args[0]), float(args[1]), int(args[2])); os._exit(0)
        os._exit(0)
    os.waitpid(p, 0); note("intermediate exited"); time.sleep(60)
elif mode == "spike":
    b = bytearray(int(args[0]) << 20)
    for i in range(0, len(b), 4096): b[i] = 1
    note(f"alloc {args[0]}"); time.sleep(float(args[1]))
elif mode == "disk":
    d, chunk, dt, mx = args[0], int(args[1]), float(args[2]), int(args[3]); tot = 0; k = 0
    os.makedirs(d, exist_ok=True)
    while tot < mx:
        with open(os.path.join(d, f"chunk-{os.getpid()}-{k:04d}.bin"), "wb") as f: f.write(os.urandom(chunk << 20))
        tot += chunk; k += 1; note(f"wrote {tot}"); time.sleep(dt)
    note("reached max"); time.sleep(30)
elif mode == "rlimit":
    lim, alloc = int(args[0]) << 20, int(args[1])
    out = {}
    for name in ("RLIMIT_AS", "RLIMIT_DATA", "RLIMIT_RSS"):
        r = getattr(resource, name)
        try: resource.setrlimit(r, (lim, resource.getrlimit(r)[1])); out[name] = "set"
        except Exception as e: out[name] = f"setrlimit failed: {e}"
    note(f"rlimits {out} soft={[resource.getrlimit(getattr(resource, n))[0] for n in ('RLIMIT_AS','RLIMIT_DATA','RLIMIT_RSS')]}")
    try:
        b = bytearray(alloc << 20)
        for i in range(0, len(b), 4096): b[i] = 1
        note(f"ALLOCATED {alloc} MiB despite limit {args[0]} MiB (not enforced)")
    except MemoryError: note(f"MemoryError at {alloc} MiB (enforced)")
elif mode == "normal":
    kids = []
    for k in range(int(args[0])):
        p = os.fork()
        if p == 0: b = bytearray(8 << 20); time.sleep(float(args[1])); note("child done"); os._exit(0)
        kids.append(p)
    for p in kids: os.waitpid(p, 0)
    note("all children reaped, exiting 0")
elif mode == "escape":
    p = os.fork()
    if p == 0:
        q = os.fork()
        if q == 0:
            time.sleep(0.4); os.setsid(); note(f"grandchild left group: pgid {os.getpgrp()}"); time.sleep(0.2)
            note(f"grandchild ppid {os.getppid()}"); grow(int(args[0]), float(args[1]), int(args[2])); os._exit(0)
        time.sleep(0.5); os._exit(0)
    os.waitpid(p, 0); note("intermediate exited"); time.sleep(60)
elif mode == "sleep":
    note("sentinel sleeping"); time.sleep(float(args[0])); note("sentinel exits")
elif mode == "exitparent":
    p = os.fork()
    if p == 0: note("lingering child"); time.sleep(float(args[0])); os._exit(0)
    note("parent exits now")
