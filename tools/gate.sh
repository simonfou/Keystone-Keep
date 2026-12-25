#!/bin/sh
# Runs a class's whole balance gate (tools/gate.lua): the runs step in 4
# processes, the learn step, the values step in 4 processes, then the
# report, which it prints and writes to the outdir. Every process runs
# under nice -n 19 and a 2 GB memory limit. A cut gate resumes: run the
# same command again, and the jobs already complete are not played again.
# Ctrl-C stops every process.
# The outdir keeps every run and table, so a gate on the same content with
# other windows reuses the runs it shares.
# Usage: tools/gate.sh <class> <outdir> [report=<i>] [learn=<i>] [runs=<n>] [spread=<i>|none] [n=<count>] [tables=<outdir>] [keystone=k] [nodes=<ids>] [ult=<id>] [keep=<ranks>] [top=<level>] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none] [rules=<file>|none]
#   the options as tools/gate.lua's gate step and report read them
#   (defaults: report=23001 learn=21001 runs=1920 spread=30001 n=240
#   keystone=1, nothing bought, draft uses unspent, every family pair as
#   its seed draws it, the class's own gate rules).
#   KK_GATE_JOBS: the process count (default 4).
#   KK_GATE_LUA: the Lua 5.1 interpreter of the gate's processes (default
#   KK_LUA, or lua-5.1). The simulation uses integers only and no table
#   order, so a faster interpreter of the same language (luajit) plays the
#   same runs: the .runs and .log files of a job are the same bytes under
#   both.
# Each step's output goes to <outdir>/<step>-<CLASS>-<shard>.out, so that
# gates of several classes can share one outdir; the elapsed seconds of
# each step are printed.
root=$(cd "$(dirname "$0")/.." && pwd) || exit 1
if [ $# -lt 2 ]; then
  echo "usage: tools/gate.sh <class> <outdir> [report=<i>] [learn=<i>] [runs=<n>] [spread=<i>|none] [n=<count>] [tables=<outdir>] [keystone=k] [nodes=<ids>] [ult=<id>] [keep=<ranks>] [top=<level>] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none] [rules=<file>|none]" >&2
  exit 2
fi
class=$1
CLASS=$(printf '%s' "$class" | tr '[:lower:]' '[:upper:]')
out=$2
shift 2
jobs=${KK_GATE_JOBS:-4}
lua=${KK_GATE_LUA:-${KK_LUA:-lua-5.1}}
command -v "$lua" >/dev/null 2>&1 || {
  echo "gate: no interpreter $lua" >&2
  exit 1
}
mkdir -p "$out" || exit 1
. "$root/tools/jobs.sh"

# Replaces the shell it runs in: call it in a subshell or in the background,
# where $! is then the interpreter's own process, the one to stop.
gate() {
  ulimit -v 2097152
  exec nice -n 19 "$lua" "$root/tools/gate.lua" "$@"
}

step() {
  name=$1
  shift
  start=$(date +%s)
  if [ "$name" = learn ]; then
    gate gate "$class" "$out" learn "$@" > "$out/learn-$CLASS-1.out" 2>&1 &
    pids=$!
    wait "$pids" || {
      cat "$out/learn-$CLASS-1.out" >&2
      exit 1
    }
  else
    pids=""
    i=1
    while [ "$i" -le "$jobs" ]; do
      gate gate "$class" "$out" "$name" "$@" "shard=$i/$jobs" > "$out/$name-$CLASS-$i.out" 2>&1 &
      pids="$pids $!"
      i=$((i + 1))
    done
    status=0
    for pid in $pids; do wait "$pid" || status=1; done
    if [ "$status" -ne 0 ]; then
      echo "gate: the $name step failed; see $out/$name-$CLASS-*.out" >&2
      exit 1
    fi
  fi
  echo "step $name: $(($(date +%s) - start)) s"
}

step runs "$@"
step learn "$@"
step values "$@"
(gate report "$class" "$out" "$@")
