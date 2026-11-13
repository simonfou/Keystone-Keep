local addonName, ns = ...

-- Triggers and delayed actions.
--
-- A combat event never runs a trigger inline: each matching trigger is
-- queued, and the queue is drained first in, first out after the action
-- that caused it. A trigger with a buff listens only while that keep buff
-- is active (with buffUp, only while it is up, the window an ability gate
-- reads: not on its end tick), one with a mark only to events aimed at an
-- enemy carrying it, one with a school only to that school's events. Chance rolls draw on the PROC stream at drain time, in
-- queue order, only when the chance is uncertain. Actions a trigger causes
-- carry its depth; triggers stop at Defs.TRIGGER_DEPTH, except that a
-- death there still queues the death triggers that fire nothing (a
-- counter gain, a heal, a spread): each enemy dies once, so they cannot
-- run away. A trigger marked
-- noEcho ignores echoes and extra attacks, so a Windfury swing cannot
-- Windfury and an overload never overloads; one marked onlyEcho listens to
-- them alone (a Windfury proc, not every swing).
--
-- A delayed action (an echo) waits in world.delay until its tick, then
-- fires its ability at its target if that target is still the same live
-- entity. Target 0 means the ability picks its own target when it fires.
--
-- Each queue entry carries its event's amount: a hit's damage before
-- Armor for a hit, crit or kill, an enemy's damage for a hit taken, 0
-- otherwise. A death is aimed at the enemy that died: the effects that
-- work from where it fell (a spread, an area centred on it, a cleave)
-- read it while its slot still holds it, until the end of the tick.
-- A hit taken from range (an arrow, a bolt) reaches only the hit-taken
-- triggers marked ranged. An expiry's tags are the ally's own. A break trigger with a buff listens only to
-- that shield's break; a hit-taken or block trigger's buff also matches a
-- shield the same hit broke.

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
local bp = Int.bp
local ON_DEATH = Defs.ON_DEATH
local ON_BREAK = Defs.ON_BREAK
local ON_HIT_TAKEN = Defs.ON_HIT_TAKEN
local ON_BLOCK = Defs.ON_BLOCK

-- A card's trigger rolls once, at its chance times the card's picks, plus
-- what cards that boost it add.
local function addTriggers(cache, specs, list, n, picks, extra)
  local trig, chance, base = cache.trig, cache.chance, cache.chanceBase
  for i = 1, n do
    local g = list[i]
    local t = specs[g]
    local p = t.chance * picks + extra
    base[g] = p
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
    trig.buffUp[k] = t.buffUp
    trig.mark[k] = t.mark
    trig.school[k] = t.school
    trig.chanceTag[k] = t.chanceTag
    trig.quiet[k] = t.quiet
    trig.ranged[k] = t.ranged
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
    trig.buffUp[i] = 0
  end
  if spec.anyChance == 1 then Trigger.rechance(world) end
end

-- Adds the chance modifiers to each active trigger's chance: those whose
-- tag is the trigger's chance tag (its tag filter unless it names one),
-- clamped to 0 .. 10000. Runs after a rebuild of the trigger table and of
-- the modifier list.
function Trigger.rechance(world)
  local cache = world.cache
  local trig, chance, base = cache.trig, cache.chance, cache.chanceBase
  local Mods = Sim.Mods
  for i = 1, trig.n do
    local g = trig.g[i]
    local p = base[g]
    local tag = trig.chanceTag[i]
    if tag > 0 then p = p + Mods.sum(world, Defs.M_CHANCE, tag, 0) end
    chance[g] = Int.clamp(p, 0, BP)
  end
end

local function idOf(world, s)
  if s > 0 then return world.ent.id[s] end
  return 0
end

-- Queues every trigger listening to event on. row is the ability row that
-- caused it (0 for a status tick, a hit taken, a wave start, an expiry or
-- a death); p is the status spec for a damage-over-time tick; tgt is the
-- entity the effect aims at (0: none): for an expiry, the ally whose life
-- ran out, for a death the enemy that died; amount is the event's amount.
-- A trigger's tag and school are the causing row's, or the ticking
-- status's (its tags with the periodic tag); its mark needs an enemy
-- target that carries it; its status, on a death, a dead enemy that
-- carried it. A full queue drops the entry and counts it.
-- At the depth limit only a death queues, and only its quiet triggers.
function Trigger.emit(world, on, row, p, tgt, amount)
  local cache = world.cache
  local trig = cache.trig
  if trig.n == 0 then return end
  local depth = cache.depth
  local deep = depth >= Defs.TRIGGER_DEPTH
  if deep and on ~= ON_DEATH then return end
  local echo = cache.echo
  local tags, a, school = 0, 0, 0
  if row > 0 then
    a = world.abl.spec[row]
    local as = world.spec.abilities[a]
    tags, school = as.tags, as.school
  elseif p > 0 then
    -- A tick carries the periodic tag and its status's tags.
    local sp = world.spec.statuses[p]
    tags, school = sp.tickTags, sp.school
  elseif on == Defs.ON_EXPIRE and tgt > 0 then
    tags = Sim.Ally.tagsOf(world, tgt)
  end
  local q = cache.trq
  local elem = 0
  if tgt > 0 then elem = world.ent.elem[tgt] end
  local ranged = cache.rangedHit == 1
  local brk = 0
  if on == ON_BREAK then brk = cache.breaking end
  -- The hit that a hit-taken or block event follows may have broken a
  -- shield its triggers listen to.
  local broke = (on == ON_HIT_TAKEN or on == ON_BLOCK) and cache.brokeN > 0
  for i = 1, trig.n do
    if trig.on[i] == on
      and (not ranged or trig.ranged[i] == 1)
      and (not deep or trig.quiet[i] == 1)
      and (trig.tag[i] == 0 or hasBit(tags, trig.tag[i]))
      and (trig.ability[i] == 0 or trig.ability[i] == a)
      and (trig.status[i] == 0 or trig.status[i] == p
        or (on == ON_DEATH and Target.hasStatus(world, tgt, trig.status[i])))
      and (trig.noEcho[i] == 0 or echo == 0)
      and (trig.onlyEcho[i] == 0 or echo ~= 0)
      and (trig.elem[i] == 0 or trig.elem[i] == elem)
      and (trig.school[i] == 0 or trig.school[i] == school)
      and (trig.buff[i] == 0 or (brk > 0 and trig.buff[i] == brk)
        or (brk == 0 and trig.buffUp[i] == 0
          and (Buff.active(world, trig.buff[i]) or (broke and Buff.brokeBy(world, trig.buff[i]))))
        or (trig.buffUp[i] == 1 and Buff.up(world, trig.buff[i])))
      and (trig.mark[i] == 0 or (tgt > 0 and world.ent.team[tgt] == World.TEAM_ENEMY
        and Target.hasMark(world, tgt, trig.mark[i]))) then
      if q.n < World.TRQ_MAX then
        local k = q.head + q.n
        if k > World.TRQ_MAX then k = k - World.TRQ_MAX end
        q.n = q.n + 1
        q.trig[k] = trig.g[i]
        q.row[k] = row
        q.tgt[k] = tgt
        q.tgtId[k] = idOf(world, tgt)
        q.depth[k] = depth + 1
        q.amount[k] = amount
      else
        q.dropped = q.dropped + 1
      end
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

-- Queues a delayed firing of row r at tgt. Dropped when the list is
-- full, and counted (cache.delayDropped).
function Trigger.delay(world, at, r, tgt, power, depth)
  local d = world.delay
  if d.n >= World.DELAY_MAX then
    world.cache.delayDropped = world.cache.delayDropped + 1
    return
  end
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

-- Slot s still holds the entity with this id, alive or dead (a death's
-- target until the end of its tick).
local function same(world, s, id)
  return s > 0 and world.ent.id[s] == id
end

-- Whether row r can have its cooldown moved by a trigger: an active,
-- timed, non-manual row whose owner stands and is no waiting mine.
local function timed(world, r)
  local abl, ent = world.abl, world.ent
  if abl.state[r] ~= World.ABL_ACTIVE then return false end
  local as = world.spec.abilities[abl.spec[r]]
  local o = abl.owner[r]
  return as.passive == 0 and as.manual == 0 and ent.alive[o] and ent.id[o] == abl.ownerId[r] and ent.wait[o] == 0
end

-- Takes cut bp-ticks off the cooldown of every timed row whose tags
-- include tag (0: every timed row); a ready row is untouched.
local function cutTagged(world, tag, cut)
  local abl = world.abl
  local acc, specs = abl.acc, world.spec.abilities
  for r = 1, abl.n do
    if acc[r] > 0 and (tag == 0 or hasBit(specs[abl.spec[r]].tags, tag)) and timed(world, r) then
      local v = acc[r] - cut
      if v < 0 then v = 0 end
      acc[r] = v
    end
  end
end

-- Among the timed rows of the tower and of its element wards (totems and
-- slot wards, which stand at the tower) whose tags include tag (0: all of
-- them) that are still cooling, the one with the most cooldown left
-- (mode 1: its accumulator) or the longest base cooldown (mode 2); ties
-- to the lower row. 0 when none cools.
local function coolingRow(world, mode, tag)
  local abl = world.abl
  local acc, specs, owner = abl.acc, world.spec.abilities, abl.owner
  local t, elem = world.towerSlot, world.ent.elem
  local best, bestV = 0, 0
  for r = 1, abl.n do
    if acc[r] > 0 and (owner[r] == t or elem[owner[r]] > 0) then
      local as = specs[abl.spec[r]]
      if (tag == 0 or hasBit(as.tags, tag)) and timed(world, r) then
        local v = acc[r]
        if mode == 2 then v = as.cd end
        if best == 0 or v > bestV then best, bestV = r, v end
      end
    end
  end
  return best
end

-- The tower heals pct bp of its maximum health, never past it.
local function heal(world, pct)
  Sim.Effect.healTower(world, bp(world.ent.maxHp[world.towerSlot], pct))
end

-- Copies the entry of status p on the dead enemy s (its value, its stacks
-- and its time left, 1 tick at least) to the n nearest live enemies within
-- radius of where it fell that lack the status, bosses aside: a copy
-- would skip the boss scale.
local function spread(world, s, p, n, radius)
  local st = world.st
  local SLOTS = World.STATUS_SLOTS
  local base = (s - 1) * SLOTS
  local k = 0
  for i = base + 1, base + SLOTS do
    if st.spec[i] == p then k = i end
  end
  if k == 0 then return end
  local left = st.endAt[k] - world.tick
  if left < 1 then left = 1 end
  local value, stacks = st.value[k], st.stacks[k]
  local ent = world.ent
  local x, y = ent.x[s], ent.y[s]
  local skip = world.cache.skip
  for _ = 1, n do
    local to = Target.nearest(world, x, y, 0, radius, Defs.F_LACKS, p, Defs.MARK_BOSS, 0, skip, 0)
    if to == 0 then return end
    Sim.Effect.applyStatus(world, to, p, value, left, stacks)
  end
end

local function runEffect(world, t, row, tgt, tgtId, depth, amount)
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
    -- A death's Extra fires an area centred on the enemy that died.
    local dead = t.on == ON_DEATH
    for _ = 1, b do
      if firable(world, r) and (aimable(world, tgt, tgtId) or (dead and same(world, tgt, tgtId))) then
        Abil.fireAt(world, r, tgt, c, 1, depth)
      end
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
    local r = 0
    if a > 0 then
      r = Trigger.rowOf(world, a)
    elseif b == 0 then
      if row > 0 and timed(world, row) then r = row end
    else
      r = coolingRow(world, b, c)
    end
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
  elseif e == Defs.EFF_CUT then
    if a == 0 then
      cutTagged(world, c, b * BP)
    else
      local r = Trigger.rowOf(world, a)
      local acc = world.abl.acc
      -- With a counter, a cut counts in it and stops at its cap.
      if r > 0 and acc[r] > 0 and (c == 0 or world.ctr.value[c] < world.spec.counters[c].cap) then
        local v = acc[r] - b * BP
        if v < 0 then v = 0 end
        acc[r] = v
        if c > 0 then Buff.gain(world, c, 1) end
      end
    end
  elseif e == Defs.EFF_HEAL then
    heal(world, a)
  elseif e == Defs.EFF_CLEAVE then
    local r = row
    if a > 0 then r = Trigger.rowOf(world, a) end
    if firable(world, r) and same(world, tgt, tgtId) then
      local ent, skip = world.ent, world.cache.skip
      skip[1] = tgt
      local to = Target.nearest(world, ent.x[tgt], ent.y[tgt], 0, b, Defs.F_ANY, 0, 0, 0, skip, 1)
      skip[1] = 0
      -- The same swing on a second target: no cost, no buff charge.
      if to > 0 then Abil.fireAt(world, r, to, c, 1, depth, 1) end
    end
  elseif e == Defs.EFF_STATUS then
    -- With b, ability b's row gives the rank and tags; none owned, none.
    local r = row
    if b > 0 then r = Trigger.rowOf(world, b) end
    if (b == 0 or r > 0) and live(world, tgt, tgtId) and world.ent.team[tgt] == World.TEAM_ENEMY then
      Sim.Effect.statusFrom(world, r, tgt, a)
    end
  elseif e == Defs.EFF_SPREAD then
    if same(world, tgt, tgtId) then spread(world, tgt, a, b, c) end
  elseif e == Defs.EFF_LATER_AT then
    local r = Trigger.rowOf(world, a)
    if r > 0 and live(world, tgt, tgtId) then Trigger.delay(world, world.tick + b, r, tgt, c, depth) end
  elseif e == Defs.EFF_POOL then
    -- b bp of the hit's damage before Armor, into pool status a.
    if amount > 0 and live(world, tgt, tgtId) and world.ent.team[tgt] == World.TEAM_ENEMY then
      local v = Sim.Effect.capped(bp(amount, b))
      if v > 0 then Sim.Effect.fillPool(world, tgt, a, v, c) end
    end
  elseif e == Defs.EFF_SHIELD then
    Buff.fill(world, a, Sim.Effect.capped(bp(world.spec.unit, b)))
  elseif e == Defs.EFF_REFLECT then
    if amount > 0 and live(world, tgt, tgtId) and world.ent.team[tgt] == World.TEAM_ENEMY then
      local v = Sim.Effect.capped(bp(amount, b))
      if v > 0 then
        -- A death it causes queues its triggers at this trigger's depth.
        local cache = world.cache
        local held = cache.depth
        cache.depth = depth
        Sim.Effect.damage(world, world.towerSlot, tgt, v, 0)
        cache.depth = held
      end
    end
  end
end

-- Breakable stuns landed since the last drain may break again
-- (cache.fresh).
local function settle(cache)
  local fresh, list = cache.fresh, cache.freshList
  for i = 1, cache.freshN do
    fresh[list[i]] = 0
    list[i] = 0
  end
  cache.freshN = 0
end

-- Runs queued triggers until the queue is empty. Re-entrant calls return at
-- once: the outer loop picks up what they queued. Then the firing that
-- called it is over, with every trigger it caused: the breakable stuns it
-- landed may break from now on.
function Trigger.drain(world)
  local cache = world.cache
  if cache.draining then return end
  local q = cache.trq
  if q.n == 0 then
    if cache.freshN > 0 then settle(cache) end
    return
  end
  cache.draining = true
  local specs = world.spec.triggers
  local ready = world.trigReady
  local tick = world.tick
  while q.n > 0 do
    local k = q.head
    local g, row, tgt, tgtId, depth, amount = q.trig[k], q.row[k], q.tgt[k], q.tgtId[k], q.depth[k], q.amount[k]
    q.trig[k], q.row[k], q.tgt[k], q.tgtId[k], q.depth[k], q.amount[k] = 0, 0, 0, 0, 0, 0
    q.head = k + 1
    if q.head > World.TRQ_MAX then q.head = 1 end
    q.n = q.n - 1
    local t = specs[g]
    if ready[g] <= tick and Rng.roll(world, cache.hProc, cache.chance[g]) then
      if t.icd > 0 then ready[g] = tick + t.icd end
      runEffect(world, t, row, tgt, tgtId, depth, amount)
    end
  end
  q.head = 1
  cache.draining = false
  if cache.freshN > 0 then settle(cache) end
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
