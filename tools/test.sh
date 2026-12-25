#!/bin/sh
# Runs tests/run.lua in parallel shards (KK_SHARD=i/n), each under a 2 GB
# memory limit, prints every shard's output in order, then runs the
# gamebridge tests (tests/gamebridge_test.py), and exits non-zero if any
# shard or those failed. The other KK_* filters pass through to every shard.
# Usage: tools/test.sh [shards]   (default: the CPU count, at most 8)
root=$(cd "$(dirname "$0")/.." && pwd) || exit 1
n=${1:-$(nproc 2>/dev/null || echo 4)}
if [ "$n" -gt 8 ] && [ -z "$1" ]; then n=8; fi
if [ "$n" -lt 1 ]; then n=1; fi
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT INT TERM
i=1
pids=""
while [ "$i" -le "$n" ]; do
  (
    ulimit -v 2097152
    KK_SHARD="$i/$n" exec lua-5.1 "$root/tests/run.lua"
  ) > "$tmp/$i" 2>&1 &
  pids="$pids $!"
  i=$((i + 1))
done
status=0
i=1
for pid in $pids; do
  wait "$pid" || { status=1; echo "$i" >> "$tmp/failed"; }
  i=$((i + 1))
done
i=1
while [ "$i" -le "$n" ]; do
  echo "== shard $i/$n"
  cat "$tmp/$i"
  i=$((i + 1))
done
awk '/^[0-9]+ passed, [0-9]+ failed, [0-9]+ total/ { p += $1; f += $3; t += $5 }
  END { printf "all shards: %d passed, %d failed, %d total\n", p, f, t }' "$tmp"/[0-9]*
echo "== tools/gamebridge.py"
if ! python3 -m unittest discover -s "$root/tests" -p 'gamebridge_test.py' 2>&1; then
  status=1
  echo "the gamebridge tests failed" >&2
fi
if [ "$status" -ne 0 ] && [ -s "$tmp/failed" ]; then
  echo "failed shards: $(tr '\n' ' ' < "$tmp/failed")" >&2
fi
exit "$status"
