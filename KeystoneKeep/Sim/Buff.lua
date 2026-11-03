local addonName, ns = ...

-- Keep buffs and counters.
--
-- A keep buff is a row with an end tick and optional charges; while it is
-- active its modifiers, its rank boost and its cooldown override count
-- (Mods.rebuild). A buff marked ultimate gives a boss only a share of its
-- boost (Effect.prepare). Applying a buff that is already active refreshes
-- it. Its duration takes the buff duration modifiers that match its tags.
-- A buff with a consumeTag spends a charge each time an ability with that
-- tag fires, and one with spendOn each time the tower blocks or dodges
-- (its event); either ends with its last charge. Until then its marks
-- count, for the hits of the abilities with that tag, as carried by their
-- targets. When a buff runs out of
-- time, or a shield breaks, its end ability fires. A buff with a cooldown
-- override makes the abilities it covers ready when it starts. A stacking
-- buff applied again gains a stack, up to its stackCap, and its modifiers
-- count once per stack.
--
-- A shield buff holds an absorb. Applied, it holds at least its fill share
-- of the cap the firing gives it (Effect.shieldCap). Hits on the tower
-- after Armor drain the active shields in buff-row order; what they absorb
-- goes to the buff's store counter. A shield a hit empties breaks: its
-- break triggers are queued, aimed at the attacker, while it still stands,
-- then it ends and its end ability fires. Until the next hit on the
-- tower it counts as broken by that hit, so the hit's own hit-taken and
-- block triggers still hear it (Buff.brokeBy).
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
  buf.absorb[r] = 0
  buf.stacks[r] = 0
end

-- Applies buff spec b; returns its row, or 0 when every row is taken. A
-- shield holds at least absorb afterwards (by default its fill share of
-- its own cap, as a trigger applies it).
function Buff.apply(world, b, absorb)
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
  local grew = false
  if fresh then
    buf.stacks[r] = 1
  elseif buf.stacks[r] < spec.stackCap then
    buf.stacks[r] = buf.stacks[r] + 1
    grew = true
  end
  if spec.shield == 1 then
    if absorb == nil then absorb = Int.bp(Sim.Effect.shieldCap(world, 0, b), spec.shieldFill) end
    if absorb > buf.absorb[r] then buf.absorb[r] = absorb end
  end
  World.pushEvent(world, "buff", spec.id, buf.stacks[r], 0, 0, buf.endAt[r])
  if grew then Mods.rebuild(world) end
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

-- Ends buff row r, then fires its end ability, if it has one.
local function finish(world, r)
  local after = world.spec.buffs[world.buf.spec[r]].endAbility
  expire(world, r)
  Mods.rebuild(world)
  if after > 0 then
    local row = Sim.Trigger.rowOf(world, after)
    if row > 0 then Sim.Abil.fireAt(world, row, 0, Defs.BP, 0, 0) end
  end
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

-- The marks the active buffs grant an ability with these tags: those of
-- every buff whose consumeTag it carries.
function Buff.marksFor(world, tags)
  local buf = world.buf
  local buffs = world.spec.buffs
  local marks = 0
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 then
      local bs = buffs[buf.spec[r]]
      if bs.marks > 0 and Int.hasBit(tags, bs.consumeTag) then marks = Int.bitOr(marks, bs.marks) end
    end
  end
  return marks
end

-- The tower blocked or dodged (event on): buffs that spend on it spend a
-- charge.
function Buff.spendOn(world, on)
  local buf = world.buf
  local buffs = world.spec.buffs
  local changed = false
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buffs[buf.spec[r]].spendOn == on then
      local c = buf.charges[r] - 1
      buf.charges[r] = c
      if c <= 0 then
        expire(world, r)
        changed = true
      end
    end
  end
  if changed then Mods.rebuild(world) end
end

-- The tower's active shields absorb what they can of a hit of amount from
-- slot src, in buff-row order, each with an absorb event; what they take
-- goes to their store. Returns what is left of the hit. A shield it
-- empties is marked broken for Buff.breaks.
function Buff.absorb(world, src, amount)
  local buf, cache = world.buf, world.cache
  local buffs = world.spec.buffs
  local broken = cache.broken
  local ent, t = world.ent, world.towerSlot
  for r = 1, World.BUF_MAX do
    if amount > 0 and buf.state[r] ~= 0 then
      local spec = buffs[buf.spec[r]]
      local a = buf.absorb[r]
      if spec.shield == 1 and a > 0 then
        local take = amount
        if take > a then take = a end
        a = a - take
        amount = amount - take
        buf.absorb[r] = a
        if spec.store > 0 then Buff.gain(world, spec.store, take) end
        World.pushEvent(world, "absorb", ent.id[src], spec.id, ent.x[t], ent.y[t], take)
        if a == 0 then broken[r] = 1 end
      end
    end
  end
  return amount
end

-- The shields the last hit from slot src emptied break, in buff-row
-- order: each queues its break triggers aimed at src (with the hit's
-- amount, as it reached the shields) while it still stands, then ends
-- and fires its end ability. A hit that killed the tower (died) breaks
-- none: the run is over. Each is listed as broken by this hit.
function Buff.breaks(world, src, amount, died)
  local cache = world.cache
  local broken, brokeSpec = cache.broken, cache.brokeSpec
  for r = 1, World.BUF_MAX do
    if broken[r] == 1 then
      broken[r] = 0
      if not died and world.buf.state[r] ~= 0 then
        local b = world.buf.spec[r]
        cache.brokeN = cache.brokeN + 1
        brokeSpec[cache.brokeN] = b
        cache.breaking = b
        Sim.Trigger.emit(world, Defs.ON_BREAK, 0, 0, src, amount)
        cache.breaking = 0
        finish(world, r)
      end
    end
  end
end

-- True when the last hit on the tower broke shield spec b.
function Buff.brokeBy(world, b)
  local cache = world.cache
  local brokeSpec = cache.brokeSpec
  for i = 1, cache.brokeN do
    if brokeSpec[i] == b then return true end
  end
  return false
end

-- Shield buff b gains amount, up to its own cap; one that holds more
-- already keeps it, and its end stays. A shield that is not up is applied
-- holding that much.
function Buff.fill(world, b, amount)
  local cap = Sim.Effect.shieldCap(world, 0, b)
  if amount > cap then amount = cap end
  local buf = world.buf
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buf.spec[r] == b then
      local v = buf.absorb[r] + amount
      if v > cap then v = cap end
      if v > buf.absorb[r] then buf.absorb[r] = v end
      return
    end
  end
  Buff.apply(world, b, amount)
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
    if buf.state[r] ~= 0 and buf.endAt[r] <= tick then finish(world, r) end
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
