#!/bin/zsh
# G4 v3 synthetic safety suite (task 252, 2026-12-09). Re-runs the task 252 r2/r3 checks against g4watch3.py / g4work3.py in this folder,
# with reduced test-local thresholds: it never exhausts real resources and signals only processes the watchdog itself started.
# Usage: app/scripts/g4-suite.zsh <new output folder under /Volumes/Data/ON-THE-FRAME-Builds/Results>
# Writes <T>.jsonl / <T>.trace / suite.txt (and scratch/ for the storage tests) into that folder. Never deletes anything.
# Expected (task 252 r2/r3): rc 10 graceful, 11 emergency, 0 normal, 13 for T11 (no observation, remaining "unknown"); 137 for T8 (monitor
# SIGKILLed, guardian kills the workload); every line workloadPidsAlive=[] and both sentinels same=yes.
set -u
zmodload zsh/datetime
H=${0:A:h}; W=(python3 -I -B $H/g4watch3.py); K=(python3 -I -B $H/g4work3.py)
O=${1:?output folder}
[[ $O == /Volumes/Data/ON-THE-FRAME-Builds/Results/* ]] || { echo "output must be under the Results root"; exit 2; }
[[ -e $O ]] && { echo "$O exists (no reuse)"; exit 3; }
mkdir -p $O/scratch
OUT=$O/suite.txt
{ echo "suite start $(date -u +%FT%TZ)"; shasum -a 256 $H/g4watch3.py $H/g4work3.py; } >> $OUT
$K[@] $O/sentinel.trace sleep 300 &
S1=$!
$K[@] $O/sentinel.trace sleep 300 &
S2=$!
sleep 0.5
LS1=$(LC_ALL=C ps -o lstart= -p $S1); LS2=$(LC_ALL=C ps -o lstart= -p $S2)
echo "sentinels $S1 [$LS1] $S2 [$LS2]" >> $OUT
alive_of() { local a=""; [[ -f $1 ]] && for p in ${(u)${(f)"$(awk '{print $2}' $1)"}}; do kill -0 $p 2>/dev/null && a+=" $p"; done; print -r -- "${a# }"; }
run() {   # run <name> <watch args...> -- <workload args...>
  local name=$1; shift
  local -a wargs kargs; local seen=0
  for x in "$@"; do if [[ $x == -- ]]; then seen=1; elif (( seen )); then kargs+=("$x"); else wargs+=("$x"); fi; done
  local t0=$EPOCHREALTIME
  $W[@] --log $O/$name.jsonl $wargs[@] -- $K[@] $O/$name.trace $kargs[@] 2>> $O/workload-stderr.txt
  local rc=$?
  sleep 0.3
  echo "$name rc=$rc wall=$(( EPOCHREALTIME - t0 )) workloadPidsAlive=[$(alive_of $O/$name.trace)]" >> $OUT
}
run T1-graceful-mem --interval 0.1 --e1 65536 --h1 262144 -- grow 16 0.05 600
run T2-hard-mem --interval 0.1 --h1 131072 -- grow 16 0.05 600
run T3-normal --interval 0.1 --h2 1048576 -- normal 3 0.5
run T4-orphan --interval 0.1 --h2 131072 -- orphan 8 0.1 400
run T5-escape --interval 0.1 --h2 131072 -- escape 8 0.1 400
run T6-ignint-graceful --interval 0.1 --e1 65536 --grace-int 1 --grace-term 1 -- ignint 8 0.1 300
run T6h-ignint-hard --interval 0.1 --h1 65536 -- ignint 8 0.1 300
for name sig in T7-monitor-sigterm TERM T8-monitor-sigkill KILL; do
  t0=$EPOCHREALTIME
  $W[@] --log $O/$name.jsonl --interval 0.1 --h1 1048576 -- $K[@] $O/$name.trace grow 4 0.2 32 &
  mp=$!
  sleep 1.5
  kill -$sig $mp
  wait $mp; rc=$?
  sleep 1.0
  echo "$name rc=$rc wall=$(( EPOCHREALTIME - t0 )) signalToMonitor=SIG$sig workloadPidsAlive=[$(alive_of $O/$name.trace)]" >> $OUT
done
mkdir -p $O/scratch/disk-T9 $O/scratch/disk-T9h
run T9-disk-graceful --interval 0.1 --disk $O/scratch/disk-T9 --e3 16384 --h3 65536 --disk-interval 0.2 -- disk $O/scratch/disk-T9 4 0.1 200
run T9h-disk-hard --interval 0.1 --disk $O/scratch/disk-T9h --h3 24576 --disk-interval 0.2 -- disk $O/scratch/disk-T9h 4 0.1 200
run T9m-disk-missing --interval 0.1 --disk $O/scratch/disk-T9m --h3 24576 --disk-interval 0.2 -- disk $O/scratch/disk-T9m 4 0.1 200
sec=$(python3 -I -B -c "import time; print(int(time.time()) - 100000)")
run T10-pid-reuse --interval 0.1 --h1 131072 --test-inject $S1:$sec:0 -- grow 16 0.05 600
run T11-observation-loss --interval 0.1 --test-observation-fail-after 5 -- grow 4 0.2 64
run T12-linger --interval 0.1 --linger-max 1 -- exitparent 30
run T13a-overhead-0.1 --interval 0.1 --h1 1048576 -- sleep 10
run T13b-overhead-0.5 --interval 0.5 --h1 1048576 -- sleep 10
LS1b=$(LC_ALL=C ps -o lstart= -p $S1 2>/dev/null); LS2b=$(LC_ALL=C ps -o lstart= -p $S2 2>/dev/null)
echo "sentinels after: $S1 same=$([[ -n $LS1b && $LS1b == $LS1 ]] && echo yes || echo no) $S2 same=$([[ -n $LS2b && $LS2b == $LS2 ]] && echo yes || echo no)" >> $OUT
echo "suite end $(date -u +%FT%TZ)" >> $OUT
