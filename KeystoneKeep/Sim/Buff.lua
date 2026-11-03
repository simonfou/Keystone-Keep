local addonName, ns = ...

-- Keep buffs and counters.
--
-- A keep buff is a row with an end tick and optional charges; while it is
-- active its modifiers, its rank boost and its cooldown override count
-- (Mods.rebuild). A buff marked ultimate gives a boss only a share of its
-- boost (Effect.prepare). Applying a buff that is already active refreshes
-- it. Its duration takes the buff duration modifiers that match its tags.
-- A buff with a consumeTag spends a charge each time an ability with that
-- tag fires, and ends with its last charge. When a buff runs out of time,
-- its end ability fires. A buff with a cooldown override makes the
-- abilities it covers ready when it starts.
--
-- A counter is an integer from 0 to its cap. It empties decay ticks after
-- its last gain (with fade, after the gain that lifted it from 0), and
-- refills to its cap refill ticks after it reached 0. While its hold buff
-- is up it does not decay, its decay counting from the hold's last tick,
-- and spends leave it as it is. At each wave start it keeps waveBp of
-- what it holds.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Mods = Sim.Mods

local Buff = {}
Sim.Buff = Buff

local function clearRow(buf, r)
  buf.state[r] = 0
  buf.spec[r] = 0
  buf.endAt[r] = 0
  buf.charges[r] = 0
end

-- Applies buff spec b; returns its row, or 0 when every row is taken.
function Buff.apply(world, b)
  local buf = world.buf
  local spec = world.spec.buffs[b]
  local r = 0
  for i = World.BUF_MAX, 1, -1 do
    if buf.state[i] ~= 0 and buf.spec[i] == b then r = i end
  end
  local fresh = r == 0
  if fresh then
    for i = World.BUF_MAX, 1, -1 do
      if buf.state[i] == 0 then r = i end
    end
    if r == 0 then return 0 end
  end
  local duration = spec.duration
  local add = Mods.sum(world, Defs.M_BUFF_DURATION, spec.tags, 0)
  if add ~= 0 then duration = Int.clamp(Int.bp(duration, Defs.BP + add), 1, Defs.MAX_TICKS) end
  buf.state[r] = 1
  buf.spec[r] = b
  buf.endAt[r] = world.tick + duration
  buf.charges[r] = spec.charges
  World.pushEvent(world, "buff", spec.id, 1, 0, 0, buf.endAt[r])
  if fresh then
    Mods.rebuild(world)
    if spec.cdTo > 0 then
      local abl, specs = world.abl, world.spec.abilities
      for i = 1, abl.n do
        if abl.state[i] ~= 0 and abl.acc[i] > 0 and Int.hasBit(specs[abl.spec[i]].tags, spec.cdTag)
          and world.ent.wait[abl.owner[i]] == 0 then
          abl.acc[i] = 0
        end
      end
    end
  end
  return r
end

local function expire(world, r)
  local buf = world.buf
  World.pushEvent(world, "buff", world.spec.buffs[buf.spec[r]].id, 0, 0, 0, world.tick)
  clearRow(buf, r)
end

-- True while buff spec b is active.
function Buff.active(world, b)
  local buf = world.buf
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buf.spec[r] == b then return true end
  end
  return false
end

-- Ticks left before buff spec b ends, 0 when it is not up. A buff is up
-- from its start until the tick before its end tick: Buff.active still
-- holds through step 8 of the end tick, but an ability gate stops there, so
-- a buff of d ticks opens exactly d ticks of a gate.
function Buff.left(world, b)
  local buf = world.buf
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buf.spec[r] == b then
      local d = buf.endAt[r] - world.tick
      if d > 0 then return d end
      return 0
    end
  end
  return 0
end

-- True while buff spec b is up (see Buff.left).
function Buff.up(world, b)
  return Buff.left(world, b) > 0
end

-- An ability with these tags fired: buffs that consume on one of them spend
-- a charge.
function Buff.consume(world, tags)
  local buf = world.buf
  local buffs = world.spec.buffs
  local changed = false
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 then
      local t = buffs[buf.spec[r]].consumeTag
      if t > 0 and Int.hasBit(tags, t) then
        local c = buf.charges[r] - 1
        buf.charges[r] = c
        if c <= 0 then
          expire(world, r)
          changed = true
        end
      end
    end
  end
  if changed then Mods.rebuild(world) end
end

-- Counter c gains n, up to its cap. Returns true when it reached the cap.
function Buff.gain(world, c, n)
  local ctr = world.ctr
  local spec = world.spec.counters[c]
  local cap = spec.cap
  local old = ctr.value[c]
  local v = old + n
  if v > cap then v = cap end
  ctr.value[c] = v
  if spec.fade == 0 or old == 0 then ctr.last[c] = world.tick end
  return v >= cap
end

-- Counter c drops by n, never below 0; not at all while its hold is up.
function Buff.spend(world, c, n)
  local ctr = world.ctr
  local hold = world.spec.counters[c].hold
  if hold > 0 and Buff.up(world, hold) then return end
  local v = ctr.value[c] - n
  if v < 0 then v = 0 end
  if v == 0 and ctr.value[c] > 0 then ctr.last[c] = world.tick end
  ctr.value[c] = v
end

-- Once per tick: buffs that ended, counters that decay or refill.
function Buff.run(world)
  local buf, tick = world.buf, world.tick
  local buffs = world.spec.buffs
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buf.endAt[r] <= tick then
      local after = buffs[buf.spec[r]].endAbility
      expire(world, r)
      Mods.rebuild(world)
      if after > 0 then
        local row = Sim.Trigger.rowOf(world, after)
        if row > 0 then Sim.Abil.fireAt(world, row, 0, Defs.BP, 0, 0) end
      end
    end
  end
  local ctr = world.ctr
  local counters = world.spec.counters
  for c = 1, world.spec.counterN do
    local spec = counters[c]
    local v = ctr.value[c]
    if v > 0 and spec.decay > 0 and spec.hold > 0 and Buff.up(world, spec.hold) then
      ctr.last[c] = tick
    elseif v > 0 and spec.decay > 0 and tick - ctr.last[c] >= spec.decay then
      ctr.value[c] = 0
      ctr.last[c] = tick
    elseif v == 0 and spec.refill > 0 and tick - ctr.last[c] >= spec.refill then
      ctr.value[c] = spec.cap
      ctr.last[c] = tick
    end
  end
end

-- A wave starts: each counter with a waveBp keeps that share of what it
-- holds, rounded down; one it empties counts as reaching 0 for its refill.
function Buff.waveStart(world)
  local ctr = world.ctr
  local counters = world.spec.counters
  for c = 1, world.spec.counterN do
    local keep = counters[c].waveBp
    local v = ctr.value[c]
    if keep < Defs.BP and v > 0 then
      local left = Int.floorDiv(v * keep, Defs.BP)
      ctr.value[c] = left
      if left == 0 then ctr.last[c] = world.tick end
    end
  end
end
