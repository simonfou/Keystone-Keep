# Sourced by tools/test.sh and tools/gate.sh: their background processes
# stop with them, on Ctrl-C, on a TERM and on a closed terminal.
# The signal does not stop those by itself: lua turns Ctrl-C into an error,
# which the test it lands in catches and counts as its own failure, and a
# TERM reaches the script alone.
# The script keeps in pids the processes it waits for, and in tmp the
# directory to remove, if it has one.
pids=""
tmp=""

stop() {
  trap '' INT TERM HUP
  # $! too: a signal can land between a start and its entry in pids.
  kill $pids $! 2>/dev/null
  wait
  if [ -n "$tmp" ]; then rm -rf "$tmp"; fi
  # Ends by the signal itself, so that a loop or a hook running the script
  # stops as well.
  trap - EXIT "$1"
  kill -s "$1" $$
}
trap 'stop INT' INT
trap 'stop TERM' TERM
trap 'stop HUP' HUP
