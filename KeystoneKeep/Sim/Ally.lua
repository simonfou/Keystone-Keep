local addonName, ns = ...

-- Allies: wards (totems and the placeable) and pets. Both are keep-side
-- entities with their own ability rows, freed with them. Enemies never
-- target an ally unless it taunted them.
--
-- A totem stands at the tower. Each element slot holds one ward spec and a
-- rank; its totem lives `life` ticks (plus the life modifiers that match
-- its tags, unless its life is fixed), and `redrop` ticks after it expired
-- or died the slot drops it again. A live totem's modifiers and triggers
-- count. Each drop of a ward also carries the abilities of the owned
-- talents that add to it; a slot ward with no life and no trip drops only
-- when a card puts it in its slot, so a talent picked while it stands adds
-- its abilities to it at once. When a ward's or pet's life runs out, the
-- expiry triggers run while it still stands, then it leaves; one that dies
-- or is replaced runs none. A slot ward a card replaces takes its pets with it.
-- The placeable drops its ward at a point within its range, replacing the
-- live one of the same spec.
--
-- A mine ward (`trip` > 0) waits: its ability rows hold, and its life runs.
-- At the end of a tick on which an enemy stands within its trip radius it
-- trips: its rows start, and it leaves `tripLife` ticks later, whatever
-- was left of its life.
--
-- A pet walks straight at its target and stops at its reach, centre to
-- centre; it picks the enemy nearest to it at most every RETARGET_TICKS,
-- and at once when its target is gone.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Mods = Sim.Mods
local Target = Sim.Target
local Effect = Sim.Effect
local Trigger = Sim.Trigger
local floorDiv = Int.floorDiv
local bp = Int.bp

local Ally = {}
Sim.Ally = Ally


-- Totem modifiers and triggers changed.
local function sourcesChanged(world)
  Mods.rebuild(world)
  Trigger.rebuild(world)
end

-- Removes slot s at once (expiry or replacement).
local function remove(world, s)
  local ent = world.ent
  ent.alive[s] = false
  World.pushEvent(world, "expire", ent.id[s], ent.kind[s], ent.x[s], ent.y[s])
end

local function addRows(world, s, list, n, rank)
  local Abil = Sim.Abil
  for i = 1, n do Abil.add(world, list[i], s, rank) end
end

-- A life of ticks with the life modifiers for an ally with these tags,
-- from 1 to Defs.MAX_TICKS.
local function lifeOf(world, life, tags)
  local add = Mods.sum(world, Defs.M_LIFE, tags, 0)
  if add == 0 then return life end
  return Int.clamp(bp(life, Defs.BP + add), 1, Defs.MAX_TICKS)
end

-- Spawns ward spec w at (x, y) with its ability rows at rank, and those of
-- the owned talents that add to it. Returns the slot, or 0 when the world
-- is full.
local function spawnWard(world, w, rank, x, y)
  local spec = world.spec
  local ws = spec.wards[w]
  local hp = bp(spec.tower.hp, ws.hpBp)
  if hp < 1 then hp = 1 end
  local s = World.spawnAlly(world, Defs.ROLE_WARD, ws.kind, x, y, ws.radius, hp)
  if s == 0 then return 0 end
  local ent = world.ent
  ent.spec[s] = w
  ent.elem[s] = ws.elem
  if ws.life > 0 then
    local life = ws.life
    if ws.fixedLife == 0 then life = lifeOf(world, life, ws.tags) end
    ent.lifeEnd[s] = world.tick + life
  end
  if ws.trip > 0 then ent.wait[s] = 1 end
  addRows(world, s, ws.abilities, ws.abilityN, rank)
  local picks = world.card.picks
  for i = 1, ws.cardN do
    local c = ws.cards[i]
    if picks[c] > 0 then
      local card = spec.cards[c]
      addRows(world, s, card.abilities, card.abilityN, rank)
    end
  end
  return s
end

local function liveTotem(world, e)
  local elem, ent = world.elem, world.ent
  local s = elem.slot[e]
  if s > 0 and ent.alive[s] and ent.id[s] == elem.id[e] then return s end
  return 0
end
Ally.liveTotem = liveTotem

-- Drops the totem of element e fresh, replacing a live one.
local function dropTotem(world, e)
  local elem = world.elem
  local old = liveTotem(world, e)
  if old > 0 then remove(world, old) end
  local t = world.towerSlot
  local s = spawnWard(world, elem.spec[e], elem.rank[e], world.ent.x[t], world.ent.y[t])
  elem.slot[e] = s
  elem.id[e] = 0
  if s > 0 then elem.id[e] = world.ent.id[s] end
  elem.nextAt[e] = 0
end

-- Drops the totem of element e fresh, for a new totem card.
function Ally.dropOne(world, e)
  dropTotem(world, e)
  sourcesChanged(world)
end

-- The live totem of element e takes the slot's rank.
function Ally.rankTotem(world, e)
  local s = liveTotem(world, e)
  if s == 0 then return end
  local abl = world.abl
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == s and abl.ownerId[r] == world.ent.id[s] then
      abl.rank[r] = world.elem.rank[e]
    end
  end
end

-- Talent card picked for the first time: when the ward it adds to holds
-- its slot until replaced (an element, no life and no trip) and stands,
-- the talent's abilities join that ward now, in the talent's order, at
-- the slot's rank and with their start delay, as a drop would add them;
-- they take the first free rows, as any row added during a run. A ward
-- that drops again, or one out of its slot, takes them at its next drop.
function Ally.joinTalent(world, card)
  local w = card.onWard
  local ws = world.spec.wards[w]
  if ws.elem == 0 or ws.life > 0 or ws.trip > 0 or world.elem.spec[ws.elem] ~= w then return end
  local s = liveTotem(world, ws.elem)
  if s == 0 then return end
  addRows(world, s, card.abilities, card.abilityN, world.elem.rank[ws.elem])
end

-- A card replaces slot ward spec w: the live pets of every pet spec its
-- Summon abilities name (its own and its talents') leave at once, in ally
-- order, with no expiry triggers.
function Ally.dismiss(world, w)
  local ws = world.spec.wards[w]
  if ws.petN == 0 then return end
  local ent = world.ent
  local ally, alive, role, spec = world.cache.ally, ent.alive, ent.role, ent.spec
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_PET then
      for k = 1, ws.petN do
        if spec[s] == ws.pets[k] then
          remove(world, s)
          break
        end
      end
    end
  end
end

-- Drops every totem the tower owns fresh.
function Ally.dropAll(world)
  local elem = world.elem
  for e = 1, Defs.ELEMENTS do
    if elem.spec[e] > 0 then dropTotem(world, e) end
  end
  sourcesChanged(world)
end

-- Ward or pet s died or was removed: an element slot drops it again later.
local function lost(world, s)
  local ent, elem = world.ent, world.elem
  local e = ent.elem[s]
  if e > 0 and elem.slot[e] == s and elem.id[e] == ent.id[s] then
    elem.slot[e] = 0
    elem.id[e] = 0
    elem.nextAt[e] = world.tick + world.spec.wards[ent.spec[s]].redrop
    return true
  end
  return false
end

-- Called when damage kills an ally.
function Ally.died(world, s)
  if lost(world, s) then sourcesChanged(world) end
end

-- The placeable row r drops its ward at (x, y), clamped to range from
-- the owner.
function Ally.place(world, r, x, y, range)
  local abl, ent = world.abl, world.ent
  local as = world.spec.abilities[abl.spec[r]]
  local o = abl.owner[r]
  local ox, oy = ent.x[o], ent.y[o]
  local reach = World.REACH
  local dx, dy = Int.clamp(x, -reach, reach) - ox, Int.clamp(y, -reach, reach) - oy
  local d = Int.isqrt(dx * dx + dy * dy)
  x, y = ox + dx, oy + dy
  if d > range then
    x = ox + floorDiv(dx * range, d)
    y = oy + floorDiv(dy * range, d)
  end
  local ally, alive, role, spec = world.cache.ally, ent.alive, ent.role, ent.spec
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_WARD and spec[s] == as.ward then remove(world, s) end
  end
  World.pushEvent(world, "shot", ent.id[o], 0, ox, oy, as.id)
  spawnWard(world, as.ward, abl.rank[r], x, y)
end

-- Summons count pets of row r at (ox, oy); past the cap, the oldest of
-- that spec leave first.
function Ally.summon(world, r, as, ox, oy, count)
  local ent = world.ent
  local ps = world.spec.pets[as.pet]
  local ally, alive, role, spec = world.cache.ally, ent.alive, ent.role, ent.spec
  local live = 0
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_PET and spec[s] == as.pet then live = live + 1 end
  end
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if live + count > as.petCap and alive[s] and role[s] == Defs.ROLE_PET and spec[s] == as.pet then
      remove(world, s)
      live = live - 1
    end
  end
  local rank = world.abl.rank[r]
  for _ = 1, count do
    local s = World.spawnAlly(world, Defs.ROLE_PET, ps.kind, ox, oy, ps.radius, ps.hp)
    if s == 0 then return end
    ent.spec[s] = as.pet
    ent.speed[s] = ps.speed
    ent.stop[s] = ps.reach
    if ps.life > 0 then ent.lifeEnd[s] = world.tick + lifeOf(world, ps.life, ps.tags) end
    addRows(world, s, ps.abilities, ps.abilityN, rank)
  end
end

-- Row r bursts at power (bp of its own) within radius of every live totem
-- (when it has power; past its cap, the nearest), then drops every totem
-- fresh.
function Ally.totems(world, r, as, power, radius)
  local ent = world.ent
  if as.power > 0 then
    local out = world.cache.sel
    local ctx = Effect.prepare(world, r, power)
    for e = 1, Defs.ELEMENTS do
      local s = liveTotem(world, e)
      if s > 0 then
        local x, y = ent.x[s], ent.y[s]
        local n = Target.within(world, x, y, radius, World.MAX_ENT, Defs.F_ANY, 0, 0, 0, out)
        if n > as.cap then n = Target.keepNearest(world, out, n, x, y, as.cap) end
        World.pushEvent(world, "area", ent.id[s], as.id, x, y, radius)
        for i = 1, n do Effect.strike(world, ctx, out[i]) end
      end
    end
  end
  Ally.dropAll(world)
end

-- Pets: pick a target when due, then walk to it.
function Ally.act(world)
  local ent = world.ent
  local ally, alive, role = world.cache.ally, ent.alive, ent.role
  local tgtSlot, tgtId, tgtEnd = ent.tgtSlot, ent.tgtId, ent.tgtEnd
  local tick = world.tick
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_PET then
      local t = tgtSlot[s]
      local valid = t > 0 and alive[t] and ent.id[t] == tgtId[s]
      if not valid or tgtEnd[s] <= tick then
        t = Target.nearest(world, ent.x[s], ent.y[s], 0, World.REACH, Defs.F_ANY, 0, 0, 0, nil, 0)
        tgtSlot[s] = t
        tgtId[s] = 0
        if t > 0 then tgtId[s] = ent.id[t] end
        tgtEnd[s] = tick + Defs.RETARGET_TICKS
      end
      if t > 0 then World.seek(ent, s, ent.x[t], ent.y[t], ent.stop[s], ent.speed[s]) end
    end
  end
end

-- Whether an enemy that passes the filter of mine s's abilities stands
-- within its trip radius.
local function tripped(world, s)
  local ent = world.ent
  local w = world.spec.wards[ent.spec[s]]
  return Target.within(world, ent.x[s], ent.y[s], w.trip, 1, w.tripFilter, w.tripParam, w.tripNomark, w.tripHold,
    world.cache.sel) > 0
end

-- End of tick: wards and pets whose life is over run their expiry
-- triggers, then leave; mines trip; empty element slots drop their totem
-- again when due. Allies those triggers add wait for the next tick.
function Ally.run(world)
  local ent = world.ent
  local ally, alive, lifeEnd, wait = world.cache.ally, ent.alive, ent.lifeEnd, ent.wait
  local tick = world.tick
  local changed = false
  for i = 1, world.cache.allyN do
    local s = ally[i]
    local e = lifeEnd[s]
    if e > 0 and e <= tick and alive[s] then
      Trigger.emit(world, Defs.ON_EXPIRE, 0, 0, s, 0)
      Trigger.drain(world)
      -- Rebuilt at once, so the next expiry in this pass no longer counts
      -- this totem.
      if alive[s] then
        remove(world, s)
        if lost(world, s) then sourcesChanged(world) end
      end
    elseif wait[s] == 1 and alive[s] and tripped(world, s) then
      wait[s] = 0
      lifeEnd[s] = tick + world.spec.wards[ent.spec[s]].tripLife
    end
  end
  local elem = world.elem
  for e = 1, Defs.ELEMENTS do
    if elem.spec[e] > 0 and elem.slot[e] == 0 and elem.nextAt[e] <= tick then
      dropTotem(world, e)
      changed = true
    end
  end
  if changed then sourcesChanged(world) end
end
