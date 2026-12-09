# -*- coding: utf-8 -*-
"""Task 252 final G4 v3 (r3; r1/r2 kept as g4watch3-r1.py / g4watch3-r2.py): strengthened resource-guard watchdog (owner approval 2026-12-09, conditional operational integration).
New file; g4watch.py (v1, zombie-loop defect) and g4watch2.py (v2) are kept unchanged as history.

Design (each point is exercised by the synthetic suite run-g4v3.zsh):
- Runs ONE command in a NEW session and process group (start_new_session). The group leader is never reaped until the stop and
  cleanup are complete, so its pid -- and therefore the group id -- cannot be reused while group signals are sent.
- Process table from libproc (proc_listallpids / proc_pidinfo, about 1 ms per snapshot) instead of ps (about 20 ms): pid, ppid, pgid,
  status, start time (seconds + microseconds) and resident size of same-user processes.
- Ownership: members of the owned group, plus descendants by ppid of any owned process, plus any process seen owned before whose
  identity (pid + start time) is unchanged (covers re-parenting to launchd and descendants that left the group with setsid after they
  were observed). A process that leaves the group AND re-parents before the first sample that sees it cannot be attributed (limitation).
- Signals: per-pid signals only after re-reading the pid's start time (identity mismatch -> skipped and logged; never signalled);
  group signals only while the unreaped leader pins the group id. No name-based kill anywhere.
- Early limits (E1 per-process / E2 owned aggregate / E3 storage) -> GRACEFUL: SIGINT to the interrupt targets (owned processes whose
  command matches --interrupt-regex, else the group), SIGTERM to every owned process after --grace-int, SIGKILL after --grace-term.
- Hard ceilings (H1/H2/H3) -> EMERGENCY: SIGKILL to every owned process at once.
- Monitor SIGINT/SIGTERM/SIGHUP -> GRACEFUL stop (reason "monitor interrupted"). Observation failure (libproc or du) -> FAIL-CLOSED
  emergency stop. A guardian process (own session) holds the read end of a pipe whose write end only this monitor holds and receives
  every change of the owned identity set; if the pipe closes without the "done" line (monitor killed, even by SIGKILL) it SIGKILLs the
  owned identities it can still verify.
- Termination is confirmed (no live non-zombie owned process) and every exited child of the monitor is reaped.
- Every sample and event goes to a JSONL log (appended, never truncated). Nothing is deleted.
This is detect-and-terminate after sampling: NOT a strict hard ceiling. Overshoot = growth within one sample interval + time to kill.
Memory rlimits are not enforced by macOS; RLIMIT_FSIZE (per file, kernel) can be applied with --fsize.

Usage: python3 -I -B g4watch3.py --log L [--interval 0.1] [--e1 KiB --h1 KiB --per-process-regex RE] [--e2 KiB --h2 KiB]
         [--disk DIR ... --disk-base KiB --e3 KiB --h3 KiB --disk-interval S] [--grace-int S] [--grace-term S]
         [--interrupt-regex RE] [--fsize KiB] [--linger-max S] [--test-inject PID:SEC:USEC] [--test-observation-fail-after N] -- cmd...
Exit: child's exit status when no stop; 10 graceful stop; 11 emergency stop; 12 fail-closed; 13 owned process remained.
"""
import argparse, ctypes, json, os, re, resource, select, signal, subprocess, sys, time

ap = argparse.ArgumentParser()
ap.add_argument("--log", required=True); ap.add_argument("--interval", type=float, default=0.1)
for k in ("e1", "h1", "e2", "h2", "e3", "h3", "disk-base"): ap.add_argument("--" + k, type=int, default=0)
ap.add_argument("--per-process-regex", default=""); ap.add_argument("--interrupt-regex", default="")
ap.add_argument("--disk", action="append", default=[]); ap.add_argument("--disk-interval", type=float, default=1.0)
ap.add_argument("--grace-int", type=float, default=1.0); ap.add_argument("--grace-term", type=float, default=1.0)
ap.add_argument("--fsize", type=int, default=0); ap.add_argument("--linger-max", type=float, default=10.0)
ap.add_argument("--test-inject", action="append", default=[]); ap.add_argument("--test-observation-fail-after", type=int, default=0)
ap.add_argument("cmd", nargs=argparse.REMAINDER)
a = ap.parse_args()
cmd = a.cmd[1:] if a.cmd and a.cmd[0] == "--" else a.cmd
if not cmd: sys.exit("no command")
log = open(a.log, "a", buffering=1)
t0 = time.monotonic()
def L(kind, **f):
    f.update(kind=kind, t=round(time.monotonic() - t0, 4)); log.write(json.dumps(f, sort_keys=True) + "\n")

# ---- libproc ----
lp = ctypes.CDLL("/usr/lib/libproc.dylib", use_errno=True)
class BSD(ctypes.Structure):
    _fields_ = [("flags", ctypes.c_uint32), ("status", ctypes.c_uint32), ("xstatus", ctypes.c_uint32), ("pid", ctypes.c_uint32),
                ("ppid", ctypes.c_uint32), ("uid", ctypes.c_uint32), ("gid", ctypes.c_uint32), ("ruid", ctypes.c_uint32),
                ("rgid", ctypes.c_uint32), ("svuid", ctypes.c_uint32), ("svgid", ctypes.c_uint32), ("rfu", ctypes.c_uint32),
                ("comm", ctypes.c_char * 16), ("name", ctypes.c_char * 32), ("nfiles", ctypes.c_uint32), ("pgid", ctypes.c_uint32),
                ("pjobc", ctypes.c_uint32), ("tdev", ctypes.c_uint32), ("tpgid", ctypes.c_uint32), ("nice", ctypes.c_int32),
                ("start_sec", ctypes.c_uint64), ("start_usec", ctypes.c_uint64)]
class TASK(ctypes.Structure):
    _fields_ = [("vsize", ctypes.c_uint64), ("rss", ctypes.c_uint64), ("tu", ctypes.c_uint64), ("ts", ctypes.c_uint64),
                ("thu", ctypes.c_uint64), ("ths", ctypes.c_uint64)] + [(n, ctypes.c_int32) for n in
                "policy faults pageins cow msgs msgr smach sunix csw threadnum numrunning priority".split()]
assert ctypes.sizeof(BSD) == 136 and ctypes.sizeof(TASK) == 96
SZOMB = 5
UID = os.getuid()
pidbuf = (ctypes.c_int * 16384)()
samples_taken = 0
def snapshot():
    """{pid: (ppid, pgid, rssKiB or -1, status, (sec, usec), comm)} or None when the observation failed."""
    global samples_taken
    samples_taken += 1
    if a.test_observation_fail_after and samples_taken > a.test_observation_fail_after: return None
    n = lp.proc_listallpids(pidbuf, ctypes.sizeof(pidbuf))
    if n <= 0: return None
    out = {}; b = BSD(); t = TASK()
    for i in range(n):
        p = pidbuf[i]
        if p <= 0: continue
        if lp.proc_pidinfo(p, 3, 0, ctypes.byref(b), ctypes.sizeof(b)) != ctypes.sizeof(b): continue
        rss = -1
        if b.uid == UID and b.status != SZOMB and lp.proc_pidinfo(p, 4, 0, ctypes.byref(t), ctypes.sizeof(t)) == ctypes.sizeof(t):
            rss = t.rss // 1024
        out[p] = (b.ppid, b.pgid, rss, b.status, (b.start_sec, b.start_usec), b.comm.decode(errors="replace"))
    return out
def identity_of(p):
    b = BSD()
    if lp.proc_pidinfo(p, 3, 0, ctypes.byref(b), ctypes.sizeof(b)) != ctypes.sizeof(b): return None, None
    return (b.start_sec, b.start_usec), b.status

# ---- child (new session) and guardian ----
def pre():
    if a.fsize: resource.setrlimit(resource.RLIMIT_FSIZE, (a.fsize * 1024, a.fsize * 1024))
child = subprocess.Popen(cmd, start_new_session=True, preexec_fn=pre if a.fsize else None)
pg = child.pid
lead_id, _ = identity_of(pg)
owned = {pg: lead_id} if lead_id else {}
for spec in a.test_inject:   # test only: a pretend owned record whose identity does not match the real process -> must never be signalled
    p, sec, usec = (int(x) for x in spec.split(":")); owned[p] = (sec, usec)
r_fd, w_fd = os.pipe()
gpid = os.fork()
if gpid == 0:   # guardian
    try:
        os.close(w_fd); os.setsid()
        known = {}; buf = b""; done = False
        while True:
            chunk = os.read(r_fd, 65536)
            if not chunk: break
            buf += chunk
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                if line == b"done": done = True
                else: known = {int(k): tuple(v) for k, v in json.loads(line).items()}
        if not done:
            killed, skipped = [], []
            for p, ident in known.items():
                cur, st = identity_of(p)
                if cur == ident and st != SZOMB:
                    try: os.kill(p, signal.SIGKILL); killed.append(p)
                    except ProcessLookupError: pass
                else: skipped.append(p)
            L("guardian", reason="monitor pipe closed without done", killed=killed, skippedIdentityMismatchOrGone=skipped)
    finally:
        os._exit(0)
os.close(r_fd)
gpipe = os.fdopen(w_fd, "w", buffering=1)
last_sent = None
def publish():
    global last_sent
    cur = {str(p): list(i) for p, i in owned.items()}
    if cur != last_sent:
        try: gpipe.write(json.dumps(cur) + "\n")
        except BrokenPipeError: L("guardian-lost")
        last_sent = cur
publish()
L("start", pid=pg, guardian=gpid, leaderIdentity=lead_id, cmd=cmd, limits=dict(e1=a.e1, h1=a.h1, e2=a.e2, h2=a.h2, e3=a.e3, h3=a.h3,
  diskBase=a.disk_base, fsize=a.fsize, interval=a.interval, perProcessRegex=a.per_process_regex, interruptRegex=a.interrupt_regex,
  graceInt=a.grace_int, graceTerm=a.grace_term), injected=a.test_inject)

interrupted = []
def on_sig(signum, frame): interrupted.append(signum)
for s_ in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP): signal.signal(s_, on_sig)

def refresh(rows):
    """Update the owned identity table from one snapshot; returns live (non-zombie) owned pids."""
    # group members: the leader is never reaped before the end, so its pid -- and the group id -- stays allocated (even as a zombie,
    # which libproc may not list) and cannot be reused. r1 also required a readable live leader and so missed a child that the
    # leader left behind before the first sample (suite r1 T12-linger: the child escaped). r2 removes that requirement.
    for p, r in rows.items():
        if r[1] == pg and p not in owned: owned[p] = r[4]
    changed = True
    while changed:              # descendants of owned processes
        changed = False
        for p, r in rows.items():
            if p not in owned and r[0] in owned and rows.get(r[0], (0, 0, 0, 0, None))[4] == owned[r[0]]:
                owned[p] = r[4]; changed = True
    live = []
    for p, ident in list(owned.items()):
        r = rows.get(p)
        if r is None or r[4] != ident: continue          # gone, or the pid now belongs to another process (never signalled)
        if r[3] != SZOMB: live.append(p)
    publish()
    return live

def send(pids, sig):
    sent, skipped = [], []
    for p in pids:
        cur, st = identity_of(p)
        if cur is None or cur != owned.get(p) or st == SZOMB: skipped.append(p); continue
        try: os.kill(p, sig); sent.append(p)
        except ProcessLookupError: skipped.append(p)
    return sent, skipped

def live_owned():
    rows = snapshot()
    return None if rows is None else refresh(rows)

def wait_gone(seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        lv = live_owned()
        if lv is not None and not lv: return []
        time.sleep(0.02)
    lv = live_owned()
    return lv if lv is not None else ["unknown"]

def stop(reason, mode):
    ts = time.monotonic(); L("stop", reason=reason, mode=mode)
    lv = live_owned() or []
    if mode == "graceful":
        rows = snapshot() or {}
        rx = re.compile(a.interrupt_regex) if a.interrupt_regex else None
        targets = [p for p in lv if rx and p in rows and rx.search(rows[p][5])] if rx else []
        if targets:
            sent, skipped = send(targets, signal.SIGINT); L("signal", sig="SIGINT", scope="interrupt targets", sent=sent, skipped=skipped)
        else:
            try: os.killpg(pg, signal.SIGINT); L("signal", sig="SIGINT", scope="group (leader unreaped)")
            except ProcessLookupError: pass
        lv = wait_gone(a.grace_int)
        if lv:
            sent, skipped = send([p for p in lv if p != "unknown"], signal.SIGTERM); L("signal", sig="SIGTERM", scope="owned", sent=sent, skipped=skipped)
            lv = wait_gone(a.grace_term)
    if lv or mode != "graceful":
        lv2 = live_owned()
        targets = lv2 if lv2 is not None else []
        if lv2 is None:   # fail-closed without an observation: group signal is identity-safe while the leader is unreaped
            try: os.killpg(pg, signal.SIGKILL); L("signal", sig="SIGKILL", scope="group (no observation, leader unreaped)")
            except ProcessLookupError: pass
        sent, skipped = send(targets, signal.SIGKILL); L("signal", sig="SIGKILL", scope="owned", sent=sent, skipped=skipped)
        lv = wait_gone(3.0)
    L("terminated", seconds=round(time.monotonic() - ts, 4), remaining=lv)
    return lv

def disk():
    tot = a.disk_base
    for d in a.disk:
        if not os.path.lexists(d): continue   # r3: a watched folder that does not exist yet (DerivedData before the build creates it) counts 0
        r = subprocess.run(["du", "-sk", d], capture_output=True, text=True)
        if r.returncode != 0 or not r.stdout.split(): return None
        tot += int(r.stdout.split()[0])
    return tot

stopped, mode, used = None, None, None
if a.disk:
    used = disk()
    if used is None: stopped, mode = "observation lost (du)", "fail-closed"
lastdisk = time.monotonic(); peak1 = peak2 = 0; nsamp = 0; ivals = []; lastsample = None; leader_exit_at = None
pp_rx = re.compile(a.per_process_regex) if a.per_process_regex else None
while stopped is None:
    if interrupted: stopped, mode = f"monitor interrupted (signal {interrupted[0]})", "graceful"; break
    rows = snapshot()
    if rows is None: stopped, mode = "observation lost (libproc)", "fail-closed"; break
    now = time.monotonic()
    if lastsample is not None: ivals.append(now - lastsample)
    lastsample = now
    live = refresh(rows)
    if not live: break                                          # everything owned has exited normally
    lead = rows.get(pg)
    if lead is None or lead[3] == SZOMB:                        # the command itself ended; owned descendants may not outlive it unbounded
        if leader_exit_at is None: leader_exit_at = now; L("leader-exited", liveOwned=live)
        elif now - leader_exit_at > a.linger_max: stopped, mode = f"owned processes outlived the command by more than {a.linger_max} s", "graceful"; break
    rss = {p: rows[p][2] for p in live if rows[p][2] >= 0}
    perproc = [v for p, v in rss.items() if not pp_rx or pp_rx.search(rows[p][5])]
    m1 = max(perproc) if perproc else 0; agg = sum(rss.values()); nsamp += 1
    peak1, peak2 = max(peak1, m1), max(peak2, agg)
    if a.disk and now - lastdisk >= a.disk_interval:
        used = disk(); lastdisk = now
        if used is None: stopped, mode = "observation lost (du)", "fail-closed"; break
    L("sample", maxProcKiB=m1, aggKiB=agg, live=len(live), owned=len(owned), outsideGroup=sum(1 for p in live if rows[p][1] != pg), diskKiB=used)
    if a.h1 and m1 >= a.h1: stopped, mode = f"HARD per-process {m1} >= {a.h1}", "emergency"; break
    if a.h2 and agg >= a.h2: stopped, mode = f"HARD aggregate {agg} >= {a.h2}", "emergency"; break
    if a.h3 and used is not None and used >= a.h3: stopped, mode = f"HARD storage {used} >= {a.h3}", "emergency"; break
    if a.e1 and m1 >= a.e1: stopped, mode = f"early per-process {m1} >= {a.e1}", "graceful"; break
    if a.e2 and agg >= a.e2: stopped, mode = f"early aggregate {agg} >= {a.e2}", "graceful"; break
    if a.e3 and used is not None and used >= a.e3: stopped, mode = f"early storage {used} >= {a.e3}", "graceful"; break
    time.sleep(a.interval)
left = stop(stopped, "emergency" if mode == "fail-closed" else mode) if stopped else []
# reap: the leader (and any other exited child of this monitor) only now
try: rc = child.wait(timeout=5)
except subprocess.TimeoutExpired: rc = None; left = left or [pg]
while True:
    try:
        p, _ = os.waitpid(-1, os.WNOHANG)
        if p == 0: break
    except ChildProcessError: break
gpipe.write("done\n"); gpipe.close()
try: os.waitpid(gpid, 0)
except ChildProcessError: pass
ru, rc_ = resource.getrusage(resource.RUSAGE_SELF), resource.getrusage(resource.RUSAGE_CHILDREN)
wall = time.monotonic() - t0
ivals.sort()
L("end", stopped=stopped, mode=mode, peakProcKiB=peak1, peakAggKiB=peak2, diskKiB=used, remaining=left, exit=rc, samples=nsamp,
  intervalMedian=round(ivals[len(ivals) // 2], 4) if ivals else None, intervalMax=round(ivals[-1], 4) if ivals else None,
  monitorCpuSeconds=round(ru.ru_utime + ru.ru_stime, 3), wallSeconds=round(wall, 3),
  monitorCpuFraction=round((ru.ru_utime + ru.ru_stime) / wall, 4) if wall > 0 else None,
  note="children CPU (workload + du) not included in monitorCpuSeconds")
if left: sys.exit(13)
if stopped: sys.exit({"graceful": 10, "emergency": 11, "fail-closed": 12}[mode])
sys.exit(rc if isinstance(rc, int) and rc >= 0 else 1)
