-- Talents that add to a ward picked while that ward stands: a slot ward
-- that holds its slot until replaced takes the talent's rows at once; a
-- ward that drops again takes them at its next drop. Built on small
-- content of its own, registered at load as Content.sets.WARDTAL_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Ally = Sim.World, Sim.Ally
local test, eq, check, own = T.test, T.eq, T.check, T.own

local SUB = World.SUB
local BP = D.BP
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }

-- Card ids: the starting seal (a kit card) and its talent, a second seal
-- and its talent, two beasts and the first one's talent, and the talents
-- of a starting totem and of a starting slot mine.
local KIT, SEAL_R, SEAL_C = 1001, 1101, 1102
local IMPROVED, IMPROVED_C = 1111, 1112
local BEAST_A, BEAST_B, HAWKS = 1201, 1202, 1203
local TOTEM_T, MINE_T = 1301, 1302
-- Ward and pet ids, and the kinds the tests count.
local W_SEAL_R, W_SEAL_C, W_BEAST_A, W_BEAST_B, W_TOTEM, W_MINE = 601, 602, 611, 612, 621, 631
local P_A, P_B, P_HAWK = 701, 702, 703
local K_A, K_B, K_HAWK = 821, 822, 823
-- Ability ids: the seals' own and their talents', the beasts' summons, the
-- totem's, the mine's and their talents'.
local A_SEAL_R, A_SEAL_C, A_IMPROVED, A_IMPROVED_C = 11, 12, 51, 52
local A_HAWKS = 23
local A_TOTEM, A_TOTEM_T, A_MINE, A_MINE_T = 61, 62, 71, 72

local function strike(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.HOLY, power = 0, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local function summon(id, pet, count)
  return { id = id, act = D.ACT_SUMMON, cd = 200, school = D.NATURE, pet = pet, count = count, petCap = count }
end

-- A tower that never falls, an enemy that deals no damage and a single
-- wave far away: tests park the enemy the rows need. The seal's talent
-- has no start delay, the second seal's has one of 30 ticks.
local function base()
  return {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 }, spellSlots = 2,
      totems = { W_SEAL_R, W_TOTEM, W_MINE } },
    abilities = {
      strike(1, { power = 100 }),
      strike(A_SEAL_R), strike(A_SEAL_C),
      summon(21, P_A, 1), summon(22, P_B, 1), summon(A_HAWKS, P_HAWK, 1),
      strike(A_IMPROVED), strike(A_IMPROVED_C, { delay = 30 }),
      strike(A_TOTEM), strike(A_TOTEM_T),
      { id = A_MINE, act = D.ACT_AREA, cd = 20, radius = 10, school = D.FIRE, power = 0 },
      { id = A_MINE_T, act = D.ACT_AREA, cd = 20, radius = 10, school = D.FIRE, power = 0 },
    },
    wards = {
      { id = W_SEAL_R, kind = 801, hpBp = 1000, elem = D.EARTH, abilities = { A_SEAL_R } },
      { id = W_SEAL_C, kind = 802, hpBp = 1000, elem = D.EARTH, abilities = { A_SEAL_C } },
      { id = W_BEAST_A, kind = 811, hpBp = 1000, elem = D.FIRE_ELEM, abilities = { 21 } },
      { id = W_BEAST_B, kind = 812, hpBp = 1000, elem = D.FIRE_ELEM, abilities = { 22 } },
      { id = W_TOTEM, kind = 813, hpBp = 1000, elem = D.WATER, life = 100, redrop = 20, abilities = { A_TOTEM } },
      { id = W_MINE, kind = 814, hpBp = 1000, elem = D.AIR, trip = 10, tripLife = 20, redrop = 20,
        abilities = { A_MINE } },
    },
    pets = {
      { id = P_A, kind = K_A, hp = 100, speed = 100, reach = 5 },
      { id = P_B, kind = K_B, hp = 100, speed = 100, reach = 5 },
      { id = P_HAWK, kind = K_HAWK, hp = 100, speed = 100, reach = 5 },
    },
    cards = {
      { id = KIT, kind = D.CARD_SPELL, kit = 1, family = 1, icon = 1, abilities = { 1 } },
      { id = SEAL_R, kind = D.CARD_SPELL, kit = 1, family = 1, icon = 2, ward = W_SEAL_R },
      { id = SEAL_C, kind = D.CARD_SPELL, family = 2, icon = 3, ward = W_SEAL_C },
      { id = IMPROVED, kind = D.CARD_TALENT, icon = 4, onWard = W_SEAL_R, abilities = { A_IMPROVED } },
      { id = IMPROVED_C, kind = D.CARD_TALENT, icon = 5, onWard = W_SEAL_C, abilities = { A_IMPROVED_C } },
      { id = BEAST_A, kind = D.CARD_SPELL, family = 1, icon = 6, ward = W_BEAST_A },
      { id = BEAST_B, kind = D.CARD_SPELL, family = 1, icon = 7, ward = W_BEAST_B },
      { id = HAWKS, kind = D.CARD_TALENT, icon = 8, onWard = W_BEAST_A, abilities = { A_HAWKS } },
      { id = TOTEM_T, kind = D.CARD_TALENT, icon = 9, onWard = W_TOTEM, abilities = { A_TOTEM_T } },
      { id = MINE_T, kind = D.CARD_TALENT, icon = 10, onWard = W_MINE, abilities = { A_MINE_T } },
    },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
    },
    waves = {
      { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } },
      { at = 200000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } },
    },
  }
end

ns.Content.sets.WARDTAL_BASE = base()
-- The starting seal's talent picked up to twice.
local twice = base()
for _, card in ipairs(twice.cards) do
  if card.id == IMPROVED then card.maxPicks = 2 end
end
ns.Content.sets.WARDTAL_TWICE = twice

local function run(seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = "WARDTAL_BASE" })
end

local function idx(w, id) return w.spec.cardIndex[id] end

-- Parks a still enemy at (x, y) arena units.
local function park(w, x, y)
  local s = World.spawnEnemy(w, 1, 0)
  w.ent.x[s], w.ent.y[s] = x * SUB, y * SUB
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

-- Restores w and steps both copies ticks times, hashes equal each tick.
local function continues(w, ticks, what)
  local s = Sim.snapshot(w)
  local back, err = Sim.restore(s)
  check(back, what .. ": restores (" .. tostring(err) .. ")")
  eq(Sim.snapshot(back), s, what .. ": re-snapshot")
  for _ = 1, ticks do
    Sim.step(w)
    Sim.step(back)
    eq(Sim.hash(back), Sim.hash(w), what .. ": tick " .. w.tick)
  end
end

-- The rows of ability id that slot s holds.
local function rowsOn(w, id, s)
  local a, n = w.spec.abilityIndex[id], 0
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 and w.abl.spec[r] == a and w.abl.owner[r] == s then n = n + 1 end
  end
  return n
end

-- Live pets of pet kind k.
local function pets(w, k)
  local n, ent = 0, w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.role[s] == D.ROLE_PET and ent.kind[s] == k then n = n + 1 end
  end
  return n
end

-- Steps once; whether ability id fired (its shot event).
local function fired(w, id)
  for _, e in ipairs(T.stepFor(w, "shot")) do
    if e.v == id then return true end
  end
  return false
end

-- Opens a draft offering only card id, as the pick of a step.
local function offer(w, id)
  local d = w.draft
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, idx(w, id), 0
  check(Sim.queueInput(w, "pick", 1), "pick queued")
end

---------------------------------------------------------------------------
-- A slot ward that stands until replaced

test("ward talents: a talent picked while its slot ward stands adds its rows at once, at the slot's rank", function()
  local w = run()
  park(w, 30, 0)
  own(w, SEAL_R, 2)
  own(w, SEAL_R, 3)
  for _ = 1, 10 do Sim.step(w) end
  local seal = Ally.liveTotem(w, D.EARTH)
  eq(rowsOn(w, A_IMPROVED, seal), 0, "no row before the pick")
  own(w, IMPROVED)
  eq(rowsOn(w, A_IMPROVED, seal), 1, "its row joins the standing seal")
  local r = T.ownedRow(w, A_IMPROVED, seal)
  eq(w.abl.rank[r], 3, "at the slot's rank")
  eq(w.abl.ownerId[r], w.ent.id[seal], "owned by the seal")
  eq(w.abl.acc[r], 0, "with its start delay (none)")
  check(fired(w, A_IMPROVED), "and fires on the next tick that runs")
  eq(rowsOn(w, A_IMPROVED, w.towerSlot), 0, "never on the tower")
  own(w, SEAL_R, 4)
  eq(w.abl.rank[r], 4, "a Rank card of the slot raises it too")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the seal's talent")
end)

test("ward talents: a pick in a step joins in step 1, and the row runs that same tick after its start delay", function()
  local w = run()
  park(w, 30, 0)
  Sim.step(w)
  offer(w, IMPROVED)
  local t0 = w.tick
  check(fired(w, A_IMPROVED), "no start delay: it fires on the tick that applies the pick")
  eq(w.tick, t0 + 1, "a tick that runs")
  own(w, SEAL_C)
  Sim.step(w)
  local seal = Ally.liveTotem(w, D.EARTH)
  offer(w, IMPROVED_C)
  t0 = w.tick
  local first = 0
  for _ = 1, 40 do
    local t = w.tick
    if fired(w, A_IMPROVED_C) and first == 0 then first = t end
    if t == t0 then eq(w.abl.acc[T.ownedRow(w, A_IMPROVED_C, seal)], 29 * BP, "its delay counts from the pick's tick") end
  end
  eq(first - t0, 29, "a 30-tick delay: it fires on the 30th tick, the pick's own counted")
end)

test("ward talents: the rows match those a fresh drop of the slot ward would carry", function()
  -- The same two picks in either order, between the same two ticks: the
  -- talent before its seal joins the seal's drop, the talent after joins
  -- the standing seal. Both runs then stay identical.
  local function picked(talentFirst)
    local w = run(5)
    park(w, 30, 0)
    for _ = 1, 7 do Sim.step(w) end
    if talentFirst then
      own(w, IMPROVED_C)
      own(w, SEAL_C)
    else
      own(w, SEAL_C)
      own(w, IMPROVED_C)
    end
    return w
  end
  local a, b = picked(true), picked(false)
  eq(Sim.hash(b), Sim.hash(a), "the same state after the picks")
  for _ = 1, 80 do
    Sim.step(a)
    Sim.step(b)
    eq(Sim.hash(b), Sim.hash(a), "tick " .. a.tick)
  end
  eq(rowsOn(b, A_IMPROVED_C, Ally.liveTotem(b, D.EARTH)), 1, "one row on the seal")
end)

test("ward talents: a beast's talent picked after the beast stands adds its summon, then its pets", function()
  local w = run()
  park(w, 30, 0)
  own(w, BEAST_A)
  for _ = 1, 5 do Sim.step(w) end
  local beast = Ally.liveTotem(w, D.FIRE_ELEM)
  eq(T.rowCount(w, A_HAWKS), 0, "no hawk row before the talent")
  eq(pets(w, K_A), 1, "the beast's own pet")
  own(w, HAWKS)
  eq(rowsOn(w, A_HAWKS, beast), 1, "the talent's summon joins the beast")
  for _ = 1, 500 do Sim.step(w) end
  eq(T.rowCount(w, A_HAWKS), 1, "and stays, once")
  eq(pets(w, K_HAWK), 1, "its pet came")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the beast's talent")
end)

test("ward talents: a replaced slot ward takes the talent's rows, which join only a ward the talent names", function()
  local w = run()
  park(w, 30, 0)
  Sim.step(w)
  own(w, IMPROVED)
  local old = Ally.liveTotem(w, D.EARTH)
  eq(rowsOn(w, A_IMPROVED, old), 1, "on the starting seal")
  own(w, SEAL_C)
  Sim.step(w)
  eq(T.rowCount(w, A_IMPROVED), 0, "gone with the seal")
  eq(w.card.picks[idx(w, IMPROVED)], 1, "the talent stays owned")
  local new = Ally.liveTotem(w, D.EARTH)
  eq(rowsOn(w, A_SEAL_C, new), 1, "the new seal holds its own row")
  for _ = 1, 40 do check(not fired(w, A_IMPROVED), "the old seal's talent never fires") end
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 20, "the replaced seal")
  -- A beast: its talent's summon and pets leave with it, and come back
  -- with its next drop.
  own(w, BEAST_A)
  Sim.step(w)
  own(w, HAWKS)
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_HAWK), 1, "the hawk came")
  own(w, BEAST_B)
  Sim.step(w)
  eq(T.rowCount(w, A_HAWKS), 0, "the summon left with the beast")
  eq(pets(w, K_HAWK), 0, "and so did the hawk")
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_B), 1, "the new beast's pet")
  eq(T.rowCount(w, A_HAWKS) + pets(w, K_HAWK), 0, "and no hawk")
  continues(w, 20, "the second beast")
  own(w, BEAST_A)
  eq(rowsOn(w, A_HAWKS, Ally.liveTotem(w, D.FIRE_ELEM)), 1, "the first beast's drop carries its talent")
end)

test("ward talents: a talent picked twice while its slot ward stands adds its rows once", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "WARDTAL_TWICE" })
  park(w, 30, 0)
  Sim.step(w)
  local seal = Ally.liveTotem(w, D.EARTH)
  own(w, IMPROVED)
  own(w, IMPROVED)
  eq(w.card.picks[idx(w, IMPROVED)], 2, "picked twice")
  eq(rowsOn(w, A_IMPROVED, seal), 1, "one row on the seal")
  eq(T.rowCount(w, A_IMPROVED), 1, "and none elsewhere")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 30, "the talent picked twice")
  -- Replaced and drafted back: the drop carries it once too.
  own(w, SEAL_C)
  Sim.step(w)
  own(w, SEAL_R)
  Sim.step(w)
  eq(rowsOn(w, A_IMPROVED, Ally.liveTotem(w, D.EARTH)), 1, "one row on the seal drafted back")
  check(reason(w) == nil, "a sound snapshot after the round trip")
end)

---------------------------------------------------------------------------
-- Wards that drop again

test("ward talents: a totem with a life, or a slot mine, takes the talent at its next drop", function()
  local w = run()
  local e = park(w, 30, 0)
  Sim.step(w)
  local totem = Ally.liveTotem(w, D.WATER)
  local totemId = w.ent.id[totem]
  own(w, TOTEM_T)
  eq(T.rowCount(w, A_TOTEM_T), 0, "a standing totem takes no row")
  own(w, MINE_T)
  eq(T.rowCount(w, A_MINE_T), 0, "nor a waiting slot mine")
  for _ = 1, 99 do Sim.step(w) end
  check(w.ent.alive[totem], "the totem still stands")
  eq(T.rowCount(w, A_TOTEM_T), 0, "with no talent row")
  for _ = 1, 25 do Sim.step(w) end
  local again = Ally.liveTotem(w, D.WATER)
  check(again > 0 and w.ent.id[again] ~= totemId, "dropped again")
  eq(rowsOn(w, A_TOTEM_T, again), 1, "its next drop carries the talent")
  -- The enemy trips the mine; it leaves, then drops again with the talent.
  w.ent.x[e] = 0
  w.grid.stale = true
  for _ = 1, 50 do Sim.step(w) end
  local mine = Ally.liveTotem(w, D.AIR)
  check(mine > 0, "the mine dropped again")
  eq(rowsOn(w, A_MINE_T, mine), 1, "with the talent")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 20, "the redropped wards")
end)

---------------------------------------------------------------------------
-- Restore and allocation

test("ward talents: restore continues at every tick around a pick, and refuses rows no drop gives", function()
  -- Around a pick in an open draft: with the pick queued, just applied, and
  -- after.
  for _, after in ipairs({ 0, 1, 2, 3, 5, 31 }) do
    local w = run(9)
    park(w, 30, 0)
    own(w, SEAL_C)
    own(w, BEAST_A)
    for _ = 1, 4 do Sim.step(w) end
    offer(w, IMPROVED_C)
    check(reason(w) == nil, "a pick waiting")
    for _ = 1, after do Sim.step(w) end
    continues(w, 30, after .. " steps after the queued pick")
    offer(w, HAWKS)
    for _ = 1, after do Sim.step(w) end
    continues(w, 30, after .. " steps after the beast's talent")
  end
  -- What restore refuses: a ward row no drop gives.
  local w = run()
  park(w, 30, 0)
  Sim.step(w)
  local seal = Ally.liveTotem(w, D.EARTH)
  local abl = w.abl
  local talent = w.spec.abilityIndex[A_IMPROVED]
  own(w, IMPROVED)
  local r = T.ownedRow(w, A_IMPROVED, seal)
  Sim.step(w)
  check(reason(w) == nil, "sound")
  w.card.picks[idx(w, IMPROVED)] = 0
  eq(reason(w), "snapshot ward abilities out of range", "a talent row with the talent not owned")
  w.card.picks[idx(w, IMPROVED)] = 1
  check(reason(w) == nil, "sound again")
  local extra = Sim.Abil.add(w, talent, seal, 1)
  check(extra > 0, "a second row added")
  eq(reason(w), "snapshot ward abilities out of range", "a talent's row twice")
  abl.spec[extra] = w.spec.abilityIndex[A_SEAL_C]
  eq(reason(w), "snapshot ward abilities out of range", "another ward's ability")
  abl.spec[extra] = w.spec.abilityIndex[A_SEAL_R]
  eq(reason(w), "snapshot ward abilities out of range", "its own ability twice")
  abl.spec[extra] = talent
  abl.ownerId[extra] = w.ent.id[seal] + 1000
  check(reason(w) == nil, "a row whose owner is gone counts for no ward")
  abl.state[extra] = 0
  abl.spec[r] = w.spec.abilityIndex[A_SEAL_R]
  eq(reason(w), "snapshot ward abilities out of range", "the talent's row turned into the seal's own twice")
  abl.spec[r] = talent
  check(reason(w) == nil, "sound again")
  -- Each ward's rows are checked against its own drops alone: a totem
  -- whose owned talent is not on it yet leaves that talent unused, and a
  -- ward after it in ally order may not take the talent's row.
  local totem, mine = Ally.liveTotem(w, D.WATER), Ally.liveTotem(w, D.AIR)
  local function at(s)
    for i = 1, w.ent.orderN do
      if w.ent.order[i] == s then return i end
    end
  end
  check(at(seal) < at(totem) and at(totem) < at(mine), "the seal, then the totem, then the mine in ally order")
  own(w, TOTEM_T)
  eq(rowsOn(w, A_TOTEM_T, totem), 0, "the standing totem takes no row")
  check(reason(w) == nil, "sound with the totem's talent owned")
  for _, s in ipairs({ seal, mine }) do
    local stray = Sim.Abil.add(w, w.spec.abilityIndex[A_TOTEM_T], s, 1)
    check(stray > 0, "a row added")
    eq(reason(w), "snapshot ward abilities out of range", "the totem's talent on another ward")
    abl.state[stray] = 0
    check(reason(w) == nil, "sound again")
  end
end)

test("ward talents: restore refuses a live ward of an element its slot does not hold", function()
  local w = run()
  park(w, 30, 0)
  Sim.step(w)
  check(reason(w) == nil, "sound")
  -- A second live seal, of the other card (not owned) or of the slot's
  -- own ward, beside the one the slot holds.
  for _, id in ipairs({ W_SEAL_C, W_SEAL_R }) do
    local t = w.towerSlot
    local s = World.spawnAlly(w, D.ROLE_WARD, 802, w.ent.x[t], w.ent.y[t], 2 * SUB, 100)
    w.ent.spec[s] = w.spec.wardIndex[id]
    w.ent.elem[s] = D.EARTH
    Sim.step(w)
    eq(reason(w), "snapshot totem out of range", "a stray seal " .. id)
    w.ent.alive[s] = false
    Sim.step(w)
    check(reason(w) == nil, "sound again")
  end
  -- The slot pointing at another live ward than its own.
  local elem, seal = w.elem, Ally.liveTotem(w, D.EARTH)
  local totem = Ally.liveTotem(w, D.WATER)
  elem.slot[D.EARTH], elem.id[D.EARTH] = totem, w.ent.id[totem]
  check(reason(w) ~= nil, "a slot holding another element's totem")
  elem.slot[D.EARTH], elem.id[D.EARTH] = seal, w.ent.id[seal]
  check(reason(w) == nil, "sound again")
end)

test("ward talents: the pick that adds a talent's rows to a standing ward, in a step, allocates nothing", function()
  local w = run()
  park(w, 30, 0)
  own(w, BEAST_A)
  for _ = 1, 5 do Sim.step(w) end
  offer(w, HAWKS)
  local kb = T.allocatedKB(function() Sim.step(w) end)
  eq(T.rowCount(w, A_HAWKS), 1, "the pick in a step added the row")
  check(kb == 0, ("the step allocated %.3f KB"):format(kb))
end)
