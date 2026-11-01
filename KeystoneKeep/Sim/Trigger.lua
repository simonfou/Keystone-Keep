local addonName, ns = ...

-- Triggers and delayed actions.
--
-- A combat event never runs a trigger inline: each matching trigger is
-- queued, and the queue is drained first in, first out after the action
-- that caused it. Chance rolls draw on the PROC stream at drain time, in
-- queue order, only when the chance is uncertain. Actions a trigger causes
-- carry its depth; triggers stop at Defs.TRIGGER_DEPTH. A trigger marked
-- noEcho ignores echoes and extra attacks, so a Windfury swing cannot
-- Windfury and an overload never overloads.
--
-- A delayed action (an echo) waits in world.delay until its tick, then
-- fires its ability at its target if that target is still the same live
-- entity. Target 0 means the ability picks its own target when it fires.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Defs = Sim.Defs
local Buff = Sim.Buff
local hasBit = Int.hasBit

local Trigger = {}
Sim.Trigger = Trigger

local BP = Defs.BP

-- Rebuilds cache.trig from the tower's triggers.
function Trigger.rebuild(world)
  local trig = world.cache.trig
  local list = world.spec.tower.triggers
  local n = world.spec.tower.triggerN
  for i = 1, n do
    local g = list[i]
    trig.on[i] = g.on
    trig.tag[i] = g.tag
    trig.ability[i] = g.ability
    trig.status[i] = g.status
    trig.chance[i] = g.chance
    trig.icd[i] = g.icd
    trig.noEcho[i] = g.noEcho
    trig.effect[i] = g.effect
    trig.a[i] = g.a
    trig.b[i] = g.b
    trig.c[i] = g.c
  end
  for i = n + 1, trig.n do
    trig.on[i] = 0
    trig.effect[i] = 0
  end
  trig.n = n
end

local function idOf(world, s)
  if s > 0 then return world.ent.id[s] end
  return 0
end

-- Queues every trigger listening to event on. row is the ability row that
-- caused it (0 for a status tick or a hit taken); p is the status spec for
-- a damage-over-time tick; tgt is the entity the effect aims at (0: none).
function Trigger.emit(world, on, row, p, tgt)
  local cache = world.cache
  local trig = cache.trig
  if trig.n == 0 then return end
  local depth = cache.depth
  if depth >= Defs.TRIGGER_DEPTH then return end
  local echo = cache.echo
  local tags, a = 0, 0
  if row > 0 then
    a = world.abl.spec[row]
    tags = world.spec.abilities[a].tags
  end
  local q = cache.trq
  for i = 1, trig.n do
    if trig.on[i] == on
      and (trig.tag[i] == 0 or hasBit(tags, trig.tag[i]))
      and (trig.ability[i] == 0 or trig.ability[i] == a)
      and (trig.status[i] == 0 or trig.status[i] == p)
      and (trig.noEcho[i] == 0 or echo == 0)
      and q.n < World.TRQ_MAX then
      local k = q.head + q.n
      if k > World.TRQ_MAX then k = k - World.TRQ_MAX end
      q.n = q.n + 1
      q.trig[k] = i
      q.row[k] = row
      q.tgt[k] = tgt
      q.tgtId[k] = idOf(world, tgt)
      q.depth[k] = depth + 1
    end
  end
end

-- The tower's row for ability spec a, or 0.
function Trigger.rowOf(world, a)
  local abl = world.abl
  local tower = world.towerSlot
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.spec[r] == a and abl.owner[r] == tower then return r end
  end
  return 0
end

-- Queues a delayed firing of row r at tgt. Dropped when the list is full.
function Trigger.delay(world, at, r, tgt, power, depth)
  local d = world.delay
  if d.n >= World.DELAY_MAX then return end
  local n = d.n + 1
  d.n = n
  d.at[n] = at
  d.row[n] = r
  d.tgt[n] = tgt
  d.tgtId[n] = idOf(world, tgt)
  d.power[n] = power
  d.depth[n] = depth
end

local function live(world, s, id)
  return s > 0 and world.ent.alive[s] and world.ent.id[s] == id
end

-- Target 0 lets the ability choose; any other target must still be there.
local function aimable(world, s, id)
  return s == 0 or live(world, s, id)
end

local function runEffect(world, i, row, tgt, tgtId, depth)
  local trig = world.cache.trig
  local Abil = Sim.Abil
  local e = trig.effect[i]
  local a, b, c = trig.a[i], trig.b[i], trig.c[i]
  if e == Defs.EFF_ECHO then
    if row > 0 and aimable(world, tgt, tgtId) then
      Trigger.delay(world, world.tick + a, row, tgt, b, depth)
    end
  elseif e == Defs.EFF_EXTRA then
    local r = row
    if a > 0 then r = Trigger.rowOf(world, a) end
    for _ = 1, b do
      if r > 0 and aimable(world, tgt, tgtId) then Abil.fireAt(world, r, tgt, c, 1, depth) end
    end
  elseif e == Defs.EFF_COUNTER then
    if Buff.gain(world, a, b) and c > 0 then
      local r = Trigger.rowOf(world, c)
      if r > 0 then
        world.ctr.value[a] = 0
        Abil.fireAt(world, r, 0, BP, 0, depth)
      end
    end
  elseif e == Defs.EFF_RESET then
    local r = Trigger.rowOf(world, a)
    if r > 0 and world.abl.acc[r] > 0 then world.abl.acc[r] = 0 end
  elseif e == Defs.EFF_BUFF then
    Buff.apply(world, a)
  elseif e == Defs.EFF_ZAP then
    local r = Trigger.rowOf(world, b)
    if r > 0 and world.ctr.value[a] > 0 and live(world, tgt, tgtId) then
      Buff.spend(world, a, 1)
      Abil.fireAt(world, r, tgt, BP, 0, depth)
    end
  end
end

-- Runs queued triggers until the queue is empty. Re-entrant calls return at
-- once: the outer loop picks up what they queued.
function Trigger.drain(world)
  local cache = world.cache
  if cache.draining then return end
  local q = cache.trq
  if q.n == 0 then return end
  cache.draining = true
  local trig = cache.trig
  local ready = world.trigReady
  local tick = world.tick
  while q.n > 0 do
    local k = q.head
    local i, row, tgt, tgtId, depth = q.trig[k], q.row[k], q.tgt[k], q.tgtId[k], q.depth[k]
    q.trig[k], q.row[k], q.tgt[k], q.tgtId[k], q.depth[k] = 0, 0, 0, 0, 0
    q.head = k + 1
    if q.head > World.TRQ_MAX then q.head = 1 end
    q.n = q.n - 1
    if ready[i] <= tick and Rng.roll(world, cache.hProc, trig.chance[i]) then
      if trig.icd[i] > 0 then ready[i] = tick + trig.icd[i] end
      runEffect(world, i, row, tgt, tgtId, depth)
    end
  end
  q.head = 1
  cache.draining = false
end

local function moveDelay(d, fields, from, to)
  if from == to then return end
  for f = 1, World.DELAY_FIELD_COUNT do
    local arr = d[fields[f]]
    arr[to] = arr[from]
  end
end

-- Fires the delayed actions that are due, oldest first, then keeps the rest
-- in order, followed by any that those firings queued.
function Trigger.runDelays(world)
  local d = world.delay
  if d.n == 0 then return end
  local tick = world.tick
  local Abil = Sim.Abil
  local fields = World.DELAY_FIELDS
  local n, kept = d.n, 0
  for i = 1, n do
    if d.at[i] <= tick then
      local r, tgt, tgtId = d.row[i], d.tgt[i], d.tgtId[i]
      d.at[i] = 0
      if world.abl.state[r] ~= 0 and aimable(world, tgt, tgtId) and world.status == "running" then
        Abil.fireAt(world, r, tgt, d.power[i], 1, d.depth[i])
      end
    else
      kept = kept + 1
      moveDelay(d, fields, i, kept)
    end
  end
  local total = d.n
  for j = n + 1, total do
    kept = kept + 1
    moveDelay(d, fields, j, kept)
  end
  for i = kept + 1, total do
    for f = 1, World.DELAY_FIELD_COUNT do d[fields[f]][i] = 0 end
  end
  d.n = kept
end
