-- tools/test.sh and tools/gate.sh on an interrupt. The intent, from the
-- project's full review: Ctrl-C stops every process they started.

local T = ...
local test, eq = T.test, T.eq

-- Runs command, which starts two interpreters, interrupts it once both
-- run, and returns how it ended. The interrupt goes to the script alone:
-- on a terminal the interpreters get it too, and end by it or not with the
-- code it lands in. KK_LUA names a wrapper that notes its process, then
-- becomes the real interpreter. A script still there after 10 seconds is
-- killed, and so is an interpreter that outlives it.
local function interrupt(command)
  local p = io.popen(([[
cd '%s' || exit 1
dir=$(mktemp -d) || exit 1
export dir
: > "$dir/pids"
cat > "$dir/lua" <<'WRAPPER'
#!/bin/sh
echo $$ >> "$dir/pids"
exec %s "$@"
WRAPPER
chmod +x "$dir/lua"
export KK_LUA="$dir/lua" KK_GATE_LUA=
(
  until [ -s "$dir/script" ]; do sleep 0.1; done
  script=$(cat "$dir/script")
  while kill -0 "$script" && [ "$(grep -c '' "$dir/pids")" -lt 2 ]; do sleep 0.1; done
  kill -INT "$script"
  n=0
  while kill -0 "$script" && [ "$n" -lt 100 ]; do sleep 0.1; n=$((n + 1)); done
  kill -9 "$script"
) 2>/dev/null &
sh -c 'echo $$ > "$dir/script"; exec "$@"' sh %s > "$dir/out" 2>&1
status=$?
wait
left=0
while read -r pid; do
  if kill -9 "$pid" 2>/dev/null; then left=$((left + 1)); fi
done < "$dir/pids"
echo "$(grep -c '' "$dir/pids") started, $left left, status $status"
rm -rf "$dir"
]]):format(T.root:gsub("'", "'\\''"), T.LUA, command))
  local out = p:read("*l")
  p:close()
  return out
end

-- 130: ended by the interrupt.
test("scripts: an interrupt stops every shard of tools/test.sh", function()
  eq(interrupt("env KK_CORE=0 KK_CLASS= KK_ONLY=always-Skip tools/test.sh 2"),
    "2 started, 0 left, status 130", "tools/test.sh")
end)

test("scripts: an interrupt stops every process of tools/gate.sh", function()
  eq(interrupt("env KK_GATE_JOBS=2 tools/gate.sh warrior \"$dir/gate\""),
    "2 started, 0 left, status 130", "tools/gate.sh")
end)
