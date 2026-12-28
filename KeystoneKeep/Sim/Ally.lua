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
-- runs none unless it bursts, and one replaced runs none. A slot ward a
-- card replaces takes its pets with it. A ward's Armor is its share of the
-- tower's base Armor.
-- The placeable drops its ward at a point within its range, replacing the
-- live one of the same spec. A drop puts its ward at an enemy, or ahead of
-- it on its ray, keeping at most wardCap live wards of that spec.
--
-- A slot whose ward grows takes rank 1 when that ward takes it, then one
-- rank more every growWaves waves the ward holds it, up to its card's top
-- rank; the ward's rows and its live pets' rows follow, as they follow
-- the slot's Rank cards.
--
-- A mine ward (`trip` > 0) waits: its ability rows hold, and its life runs.
-- At the end of a tick on which an enemy stands within its trip radius it
-- trips: its rows start, and it leaves `tripLife` ticks later, whatever
-- was left of its life.
--
-- A pet walks straight at its target and stops at its reach, centre to
-- centre; it picks the enemy nearest to it at most every RETARGET_TICKS,
-- and at once when its target is gone: the nearest that passes the first
-- of its selector stages any enemy passes. A pet with `stay` keeps a live
-- target instead of picking again. A leashed pet takes only
-- enemies within its leash of the tower, drops a target that leaves it,
-- and with none walks back to the tower. Its speed, max health and Armor
-- follow the move, pet health and pet Armor modifiers on its tags; its
-- Armor starts from its share of the tower's base Armor.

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
local hasBit = Int.hasBit
local BP = Defs.BP
local SUB = World.SUB
local ROLE_PET = Defs.ROLE_PET
-- A pet's speed after its modifiers, at most what content may give it.
local PET_SPEED_MAX = 25600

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

-- The tags of ally s: its ward spec's or its pet spec's.
function Ally.tagsOf(world, s)
  local ent, spec = world.ent, world.spec
  if ent.role[s] == ROLE_PET then return spec.pets[ent.spec[s]].tags end
  return spec.wards[ent.spec[s]].tags
end

-- The live pets of pet spec p.
function Ally.petCount(world, p)
  local ent = world.ent
  local ally, alive, role, spec = world.cache.ally, ent.alive, ent.role, ent.spec
  local n = 0
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == ROLE_PET and spec[s] == p then n = n + 1 end
  end
  return n
end

-- Pet spec ps's speed and max health with the modifiers on its tags.
local function petSpeed(world, ps)
  local add = Mods.sum(world, Defs.M_MOVE, ps.tags, 0)
  if add == 0 then return ps.speed end
  return Int.clamp(bp(ps.speed, BP + add), 1, PET_SPEED_MAX)
end

local function petHp(world, ps)
  local add = Mods.sum(world, Defs.M_PET_HP, ps.tags, 0)
  if add == 0 then return ps.hp end
  return Int.clamp(bp(ps.hp, BP + add), 1, Defs.MAX_HP)
end
-- Pet spec ps's Armor: its share of the tower's base Armor plus the pet
-- Armor modifiers on its tags, from 0 to 100000.
local function petArmor(world, ps)
  local armor = bp(world.spec.tower.armor, ps.armorBp) + Mods.sum(world, Defs.M_PET_ARMOR, ps.tags, 0)
  return Int.clamp(armor, 0, 100000)
end
Ally.petSpeed, Ally.petHp, Ally.petArmor = petSpeed, petHp, petArmor

-- After a modifier source changed: every live pet takes its speed, max
-- health and Armor from the modifiers, its health moving by as much as
-- its maximum did, between 1 and the maximum.
function Ally.petStats(world)
  local ent, pets = world.ent, world.spec.pets
  local ally, alive, role = world.cache.ally, ent.alive, ent.role
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == ROLE_PET then
      local ps = pets[ent.spec[s]]
      ent.speed[s] = petSpeed(world, ps)
      ent.armor[s] = petArmor(world, ps)
      local max = petHp(world, ps)
      local hp = ent.hp[s] + max - ent.maxHp[s]
      if hp < 1 then hp = 1 end
      if hp > max then hp = max end
      ent.maxHp[s] = max
      ent.hp[s] = hp
    end
  end
end

-- The rank of pet s's rows (1 for a pet without one).
local function petRank(world, s)
  local abl, id = world.abl, world.ent.id[s]
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == s and abl.ownerId[r] == id then return abl.rank[r] end
  end
  return 1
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
  if ws.armorBp > 0 then ent.armor[s] = bp(spec.tower.armor, ws.armorBp) end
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

-- Slot e's rank reaches the rows of its live ward and those of the live
-- pets of that ward's pet specs, the rows their talents added included:
-- a pet that stands (one a refill keeps) takes a Rank card or a growth
-- at once.
function Ally.rankTotem(world, e)
  local ent, abl = world.ent, world.abl
  local rank = world.elem.rank[e]
  local s = liveTotem(world, e)
  if s > 0 then
    for r = 1, abl.n do
      if abl.state[r] ~= 0 and abl.owner[r] == s and abl.ownerId[r] == ent.id[s] then abl.rank[r] = rank end
    end
  end
  local ws = world.spec.wards[world.elem.spec[e]]
  if ws.petN == 0 then return end
  for r = 1, abl.n do
    local o = abl.owner[r]
    if abl.state[r] ~= 0 and ent.alive[o] and ent.role[o] == ROLE_PET and abl.ownerId[r] == ent.id[o] then
      for k = 1, ws.petN do
        if ent.spec[o] == ws.pets[k] then abl.rank[r] = rank end
      end
    end
  end
end

-- The rank slot e's ward has grown to: 1, plus 1 for every growWaves
-- waves it has held the slot to their end, up to its card's top rank.
function Ally.grownRank(world, e)
  local spec, elem = world.spec, world.elem
  local w = elem.spec[e]
  local held = world.wave - 1 - elem.since[e]
  local rank = 1
  if held > 0 then rank = 1 + floorDiv(held, spec.wards[w].growWaves) end
  local top = Defs.MAX_RANK
  local c = spec.wardCard[w]
  if c > 0 then top = spec.cards[c].maxRank end
  if rank > top then rank = top end
  return rank
end

-- At a wave start: each slot whose ward grows takes its grown rank, with
-- its live ward's rows and the rows of the live pets of that ward's pet
-- specs.
function Ally.grow(world)
  local spec, elem = world.spec, world.elem
  for e = 1, Defs.ELEMENTS do
    local w = elem.spec[e]
    if w > 0 and spec.wards[w].growWaves > 0 then
      local rank = Ally.grownRank(world, e)
      if rank ~= elem.rank[e] then
        elem.rank[e] = rank
        Ally.rankTotem(world, e)
      end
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

-- Talent card with a pet tag picked for the first time: its abilities
-- join every live pet without a life whose tags carry the tag, in ally
-- order and the talent's order, at the pet's rank, as a summon would add
-- them; a pet with a life takes them only when it is summoned.
function Ally.joinPets(world, card)
  local ent, pets = world.ent, world.spec.pets
  local ally, alive, role = world.cache.ally, ent.alive, ent.role
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == ROLE_PET then
      local ps = pets[ent.spec[s]]
      if ps.life == 0 and hasBit(ps.tags, card.onPets) then
        addRows(world, s, card.abilities, card.abilityN, petRank(world, s))
      end
    end
  end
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

-- Live pets of spec p that have no target yet take enemy t, if it lives.
function Ally.send(world, p, t)
  local ent = world.ent
  if not ent.alive[t] then return end
  local ally, alive, role, spec = world.cache.ally, ent.alive, ent.role, ent.spec
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_PET and spec[s] == p and ent.tgtSlot[s] == 0 then
      ent.tgtSlot[s] = t
      ent.tgtId[s] = ent.id[t]
    end
  end
end

-- Drop row r of spec as drops its ward at enemy t, at the row's rank. An
-- enemy that walks its ray with a lead set gets it ahead on that ray, as
-- far from the tower as the most of its stop distance, where lead ticks
-- of its walk at its current speed take it, and the drop's minRange.
-- Past wardCap live wards of the spec, the oldest leave first, with no
-- expiry triggers.
function Ally.drop(world, r, as, t)
  local ent = world.ent
  local x, y = ent.x[t], ent.y[t]
  if as.lead > 0 and ent.seek[t] == 0 and Target.hasMark(world, t, Defs.MARK_WALKING) then
    local sp = ent.speed[t]
    if ent.slowUntil[t] > world.tick then sp = bp(sp, BP - ent.slowBp[t]) end
    local d = ent.dist[t] - sp * as.lead
    if d < ent.stop[t] then d = ent.stop[t] end
    if d < as.minRange then d = as.minRange end
    local tw, k = world.towerSlot, ent.dir[t] + 1
    x = ent.x[tw] + floorDiv(Int.UX[k] * d, Int.UNIT)
    y = ent.y[tw] + floorDiv(Int.UY[k] * d, Int.UNIT)
  end
  local ally, alive, role, spec = world.cache.ally, ent.alive, ent.role, ent.spec
  local live = 0
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_WARD and spec[s] == as.ward then live = live + 1 end
  end
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if live >= as.wardCap and alive[s] and role[s] == Defs.ROLE_WARD and spec[s] == as.ward then
      remove(world, s)
      live = live - 1
    end
  end
  spawnWard(world, as.ward, world.abl.rank[r], x, y)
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
  local picks, cards = world.card.picks, world.spec.cards
  for _ = 1, count do
    local s = World.spawnAlly(world, Defs.ROLE_PET, ps.kind, ox, oy, ps.radius, petHp(world, ps))
    if s == 0 then return end
    ent.spec[s] = as.pet
    ent.speed[s] = petSpeed(world, ps)
    ent.armor[s] = petArmor(world, ps)
    ent.stop[s] = ps.reach
    if ps.life > 0 then ent.lifeEnd[s] = world.tick + lifeOf(world, ps.life, ps.tags) end
    addRows(world, s, ps.abilities, ps.abilityN, rank)
    for i = 1, ps.cardN do
      local c = ps.cards[i]
      if picks[c] > 0 then addRows(world, s, cards[c].abilities, cards[c].abilityN, rank) end
    end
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

-- Pet spec ps's leash with the leash modifiers on its tags, 0 to the
-- arena's reach.
local function leashOf(world, ps)
  local add = Mods.sum(world, Defs.M_LEASH, ps.tags, 0)
  if add == 0 then return ps.leash end
  return Int.clamp(ps.leash + add * SUB, 0, World.REACH)
end

-- Whether slot t stands within d of (x, y).
local function near(ent, t, x, y, d)
  local dx, dy = ent.x[t] - x, ent.y[t] - y
  return dx * dx + dy * dy <= d * d
end

-- The enemy pet s of spec ps takes: the nearest to it that passes the
-- first of its stages any enemy passes; with a leash (0 or more), only
-- among the enemies within it of the tower, ties by lower id. 0 for none.
local function petTarget(world, s, ps, leash)
  local ent = world.ent
  local x, y = ent.x[s], ent.y[s]
  local filter, param, nomark, hold = ps.selFilter, ps.selParam, ps.selNomark, ps.selHold
  if leash < 0 then
    for k = 1, ps.selN do
      local t = Target.nearest(world, x, y, 0, World.REACH, filter[k], param[k], nomark[k], hold[k], nil, 0)
      if t > 0 then return t end
    end
    return 0
  end
  local tw, out = world.towerSlot, world.cache.sel
  local ex, ey, id = ent.x, ent.y, ent.id
  for k = 1, ps.selN do
    local n = Target.within(world, ex[tw], ey[tw], leash, World.MAX_ENT, filter[k], param[k], nomark[k], hold[k], out)
    local best, bestD = 0, 0
    for i = 1, n do
      local t = out[i]
      local dx, dy = ex[t] - x, ey[t] - y
      local d = dx * dx + dy * dy
      if best == 0 or d < bestD or (d == bestD and id[t] < id[best]) then best, bestD = t, d end
    end
    if best > 0 then return best end
  end
  return 0
end

-- Pets: pick a target when due, then walk to it; a leashed pet with none
-- walks back, stopping at its reach plus the tower's radius.
function Ally.act(world)
  local ent = world.ent
  local ally, alive, role = world.cache.ally, ent.alive, ent.role
  local tgtSlot, tgtId, tgtEnd = ent.tgtSlot, ent.tgtId, ent.tgtEnd
  local pets = world.spec.pets
  local tick = world.tick
  local tw = world.towerSlot
  for i = 1, world.cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == ROLE_PET then
      local ps = pets[ent.spec[s]]
      local leash = -1
      if ps.leash > 0 then leash = leashOf(world, ps) end
      local t = tgtSlot[s]
      local valid = t > 0 and alive[t] and ent.id[t] == tgtId[s]
      if valid and leash >= 0 and not near(ent, t, ent.x[tw], ent.y[tw], leash) then valid = false end
      if not valid or (ps.stay == 0 and tgtEnd[s] <= tick) then
        t = petTarget(world, s, ps, leash)
        tgtSlot[s] = t
        tgtId[s] = 0
        if t > 0 then tgtId[s] = ent.id[t] end
        tgtEnd[s] = tick + Defs.RETARGET_TICKS
      end
      if t > 0 then
        World.seek(ent, s, ent.x[t], ent.y[t], ent.stop[s], ent.speed[s])
      elseif leash >= 0 then
        World.seek(ent, s, ent.x[tw], ent.y[tw], ent.stop[s] + ent.radius[tw], ent.speed[s])
      end
    end
  end
end

-- Whether ally s keeps 1 health: a keep buff that is up spares the
-- allies whose tags carry its undying tag.
function Ally.undying(world, s)
  local tags = Ally.tagsOf(world, s)
  local buf, buffs, tick = world.buf, world.spec.buffs, world.tick
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buf.endAt[r] > tick then
      local u = buffs[buf.spec[r]].undyingTag
      if u > 0 and hasBit(tags, u) then return true end
    end
  end
  return false
end

-- Damage is killing ally s: one that bursts runs its expiry triggers now,
-- aimed at it while it still stands, and they drain before it falls.
function Ally.burst(world, s)
  local ent, spec = world.ent, world.spec
  local b
  if ent.role[s] == ROLE_PET then b = spec.pets[ent.spec[s]].burst else b = spec.wards[ent.spec[s]].burst end
  if b == 0 then return end
  Trigger.emit(world, Defs.ON_EXPIRE, 0, 0, s, 0)
  Trigger.drain(world)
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
