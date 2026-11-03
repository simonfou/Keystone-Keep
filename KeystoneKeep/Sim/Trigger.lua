local addonName, ns = ...

-- Triggers and delayed actions.
--
-- A combat event never runs a trigger inline: each matching trigger is
-- queued, and the queue is drained first in, first out after the action
-- that caused it. A trigger with a buff listens only while that keep buff
-- is active, one with a mark only to events aimed at an enemy carrying
-- it, one with a school only to that school's events. Chance rolls draw on the PROC stream at drain time, in
-- queue order, only when the chance is uncertain. Actions a trigger causes
-- carry its depth; triggers stop at Defs.TRIGGER_DEPTH. A trigger marked
-- noEcho ignores echoes and extra attacks, so a Windfury swing cannot
-- Windfury and an overload never overloads; one marked onlyEcho listens to
-- them alone (a Windfury proc, not every swing).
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
local Target = Sim.Target
local hasBit = Int.hasBit

local Trigger = {}
Sim.Trigger = Trigger

local BP = Defs.BP

-- A card's trigger rolls once, at its chance times the card's picks, plus
-- what cards that boost it add.
local function addTriggers(cache, specs, list, n, picks, extra)
  local trig, chance = cache.trig, cache.chance
  for i = 1, n do
    local g = list[i]
    local t = specs[g]
    local p = t.chance * picks + extra
    if p > BP then p = BP end
    chance[g] = p
    local k = trig.n + 1
    trig.n = k
    trig.g[k] = g
    trig.on[k] = t.on
    trig.tag[k] = t.tag
    trig.ability[k] = t.ability
    trig.status[k] = t.status
    trig.noEcho[k] = t.noEcho
    trig.onlyEcho[k] = t.onlyEcho
    trig.elem[k] = t.elem
    trig.buff[k] = t.buff
    trig.mark[k] = t.mark
    trig.school[k] = t.school
  end
end

-- Rebuilds cache.trig from the active sources: the tower's triggers, its
-- cards' in card order, then each live totem's, by element. Trigger
-- cooldowns (world.trigReady) are kept by trigger spec, so a rebuild never
-- moves them.
function Trigger.rebuild(world)
  local cache = world.cache
  local trig = cache.trig
  local spec = world.spec
  local old = trig.n
  trig.n = 0
  addTriggers(cache, spec.triggers, spec.tower.triggers, spec.tower.triggerN, 1, 0)
  local picks = world.card.picks
  for c = 1, spec.cardN do
    if picks[c] > 0 then
      local card = spec.cards[c]
      local extra = 0
      for i = 1, card.boostN do
        local k = card.boosts[i]
        extra = extra + spec.cards[k].chanceBp * picks[k]
      end
      addTriggers(cache, spec.triggers, card.triggers, card.triggerN, picks[c], extra)
    end
  end
  local elem, ent = world.elem, world.ent
  for e = 1, Defs.ELEMENTS do
    local s = elem.slot[e]
    if s > 0 and ent.alive[s] and ent.id[s] == elem.id[e] then
      local w = spec.wards[elem.spec[e]]
      addTriggers(cache, spec.triggers, w.triggers, w.triggerN, 1, 0)
    end
  end
  for i = trig.n + 1, old do
    trig.g[i] = 0
    trig.on[i] = 0
    trig.buff[i] = 0
  end
end

local function idOf(world, s)
  if s > 0 then return world.ent.id[s] end
  return 0
end

-- Queues every trigger listening to event on. row is the ability row that
-- caused it (0 for a status tick, a hit taken, a wave start or an expiry);
-- p is the status spec for a damage-over-time tick; tgt is the entity the
-- effect aims at (0: none): for an expiry, the ally whose life ran out. A
-- trigger's school is the causing row's, or the ticking status's; its mark
-- needs an enemy target that carries it.
function Trigger.emit(world, on, row, p, tgt)
  local cache = world.cache
  local trig = cache.trig
  if trig.n == 0 then return end
  local depth = cache.depth
  if depth >= Defs.TRIGGER_DEPTH then return end
  local echo = cache.echo
  local tags, a, school = 0, 0, 0
  if row > 0 then
    a = world.abl.spec[row]
    local as = world.spec.abilities[a]
    tags, school = as.tags, as.school
  elseif p > 0 then
    school = world.spec.statuses[p].school
  end
  local q = cache.trq
  local elem = 0
  if tgt > 0 then elem = world.ent.elem[tgt] end
  for i = 1, trig.n do
    if trig.on[i] == on
      and (trig.tag[i] == 0 or hasBit(tags, trig.tag[i]))
      and (trig.ability[i] == 0 or trig.ability[i] == a)
      and (trig.status[i] == 0 or trig.status[i] == p)
      and (trig.noEcho[i] == 0 or echo == 0)
      and (trig.onlyEcho[i] == 0 or echo ~= 0)
      and (trig.elem[i] == 0 or trig.elem[i] == elem)
      and (trig.school[i] == 0 or trig.school[i] == school)
      and (trig.buff[i] == 0 or Buff.active(world, trig.buff[i]))
      and (trig.mark[i] == 0 or (tgt > 0 and world.ent.team[tgt] == World.TEAM_ENEMY
        and Target.hasMark(world, tgt, trig.mark[i])))
      and q.n < World.TRQ_MAX then
      local k = q.head + q.n
      if k > World.TRQ_MAX then k = k - World.TRQ_MAX end
      q.n = q.n + 1
      q.trig[k] = trig.g[i]
      q.row[k] = row
      q.tgt[k] = tgt
      q.tgtId[k] = idOf(world, tgt)
      q.depth[k] = depth + 1
    end
  end
end

-- The first row for ability spec a whose owner is alive and is no waiting
-- mine, or 0: the tower's, a totem's or a pet's.
function Trigger.rowOf(world, a)
  local abl, ent = world.abl, world.ent
  local state, spec, owner, ownerId = abl.state, abl.spec, abl.owner, abl.ownerId
  local alive, id, wait = ent.alive, ent.id, ent.wait
  for r = 1, abl.n do
    local o = owner[r]
    if state[r] ~= 0 and spec[r] == a and alive[o] and id[o] == ownerId[r] and wait[o] == 0 then return r end
  end
  return 0
end

-- Whether a trigger may fire row r, the row that cast or a queued one: never
-- a manual ability (the player's input alone fires it, the ultimate once
-- per run), never a waiting mine. The compile keeps manual abilities out
-- of the triggers that name one, and rowOf skips waiting mines.
local function firable(world, r)
  local abl = world.abl
  return r > 0 and world.spec.abilities[abl.spec[r]].manual == 0 and world.ent.wait[abl.owner[r]] == 0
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

local function runEffect(world, t, row, tgt, tgtId, depth)
  local Abil = Sim.Abil
  local e = t.effect
  local a, b, c = t.a, t.b, t.c
  if e == Defs.EFF_ECHO then
    if firable(world, row) and aimable(world, tgt, tgtId) then
      Trigger.delay(world, world.tick + a, row, tgt, b, depth)
    end
  elseif e == Defs.EFF_EXTRA then
    local r = row
    if a > 0 then r = Trigger.rowOf(world, a) end
    for _ = 1, b do
      if firable(world, r) and aimable(world, tgt, tgtId) then Abil.fireAt(world, r, tgt, c, 1, depth) end
    end
  elseif e == Defs.EFF_COUNTER then
    if Buff.gain(world, a, b) and c > 0 then
      local r = Trigger.rowOf(world, c)
      if r > 0 then
        -- Emptied first so gains from the firing count; kept full when
        -- the ability finds no target.
        local held = world.ctr.value[a]
        world.ctr.value[a] = 0
        if not Abil.fireAt(world, r, 0, BP, 0, depth) then world.ctr.value[a] = held end
      end
    end
  elseif e == Defs.EFF_RESET then
    local r = Trigger.rowOf(world, a)
    if r > 0 and world.abl.acc[r] > 0 then world.abl.acc[r] = 0 end
  elseif e == Defs.EFF_BUFF then
    Buff.apply(world, a)
  elseif e == Defs.EFF_ZAP then
    local r = Trigger.rowOf(world, b)
    local ctr = world.ctr
    if r > 0 and ctr.value[a] > 0 and live(world, tgt, tgtId) then
      -- Spent first so a release the firing chains reads the counter
      -- after it; given back when the ability does not fire.
      local held, last = ctr.value[a], ctr.last[a]
      Buff.spend(world, a, 1)
      if not Abil.fireAt(world, r, tgt, BP, 0, depth) then ctr.value[a], ctr.last[a] = held, last end
    end
  elseif e == Defs.EFF_LATER then
    local r = Trigger.rowOf(world, a)
    if r > 0 then Trigger.delay(world, world.tick + b, r, 0, c, depth) end
  elseif e == Defs.EFF_SPEND then
    local n = b
    if n == 0 then n = world.ctr.value[a] end
    if n > 0 then Buff.spend(world, a, n) end
  elseif e == Defs.EFF_READY then
    if Buff.gain(world, a, b) then
      local r = Trigger.rowOf(world, c)
      -- Kept full while the ability is not owned or already ready, so the
      -- next gain readies it.
      if r > 0 and world.abl.acc[r] > 0 then
        world.abl.acc[r] = 0
        world.ctr.value[a] = 0
        world.ctr.last[a] = world.tick
      end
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
  local specs = world.spec.triggers
  local ready = world.trigReady
  local tick = world.tick
  while q.n > 0 do
    local k = q.head
    local g, row, tgt, tgtId, depth = q.trig[k], q.row[k], q.tgt[k], q.tgtId[k], q.depth[k]
    q.trig[k], q.row[k], q.tgt[k], q.tgtId[k], q.depth[k] = 0, 0, 0, 0, 0
    q.head = k + 1
    if q.head > World.TRQ_MAX then q.head = 1 end
    q.n = q.n - 1
    local t = specs[g]
    if ready[g] <= tick and Rng.roll(world, cache.hProc, cache.chance[g]) then
      if t.icd > 0 then ready[g] = tick + t.icd end
      runEffect(world, t, row, tgt, tgtId, depth)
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
      if world.abl.state[r] ~= 0 and firable(world, r) and aimable(world, tgt, tgtId) and world.status == "running" then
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
