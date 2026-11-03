-- Pet slots whose rank resets with each new occupant and grows with the
-- waves it holds the slot, and training cards bound to the slot: owned
-- for its occupant only, offered again for the next one. Built on small
-- content of its own, registered at load as Content.sets.PETSLOT_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Draft, Ally = Sim.World, Sim.Draft, Sim.Ally
local test, eq, check, own = T.test, T.eq, T.check, T.own

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local BEAST = D.FIRE_ELEM
local PETTAG = D.TAG_LOCAL

-- Card ids: the kit spell, two beasts, two training cards bound to the
-- beast slot and a card gated on one of them.
local KIT, BEAST_A, BEAST_B, STAMINA, BITE, CLAW = 1001, 1201, 1202, 1301, 1302, 1303
local W_A, W_B, P_A, P_B, K_A, K_B = 611, 612, 701, 702, 821, 822

local function base(starting)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 }, spellSlots = 2,
      totems = starting and { W_A } or nil },
    abilities = {
      { id = 1, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.PHYSICAL, power = 0, sel = NEAR },
      { id = 21, act = D.ACT_SUMMON, cd = 50, school = D.NATURE, pet = P_A, count = 1, petCap = 1, refill = 1 },
      { id = 22, act = D.ACT_SUMMON, cd = 50, school = D.NATURE, pet = P_B, count = 1, petCap = 1, refill = 1 },
      { id = 51, act = D.ACT_STRIKE, cd = 20, range = 5, school = D.PHYSICAL, power = 0, sel = NEAR },
      { id = 52, act = D.ACT_STRIKE, cd = 30, range = 5, school = D.PHYSICAL, power = 0, sel = NEAR },
    },
    wards = {
      { id = W_A, kind = 811, hpBp = 1000, elem = BEAST, rankReset = 1, growWaves = 3, abilities = { 21 } },
      { id = W_B, kind = 812, hpBp = 1000, elem = BEAST, rankReset = 1, growWaves = 3, abilities = { 22 } },
    },
    pets = {
      { id = P_A, kind = K_A, hp = 1000, speed = 100, reach = 3, tags = PETTAG, abilities = { 51 } },
      { id = P_B, kind = K_B, hp = 1000, speed = 100, reach = 3, tags = PETTAG, abilities = { 51 } },
    },
    cards = {
      { id = KIT, kind = D.CARD_SPELL, kit = 1, family = 1, icon = 1, abilities = { 1 } },
      { id = BEAST_A, kind = D.CARD_SPELL, kit = starting and 1 or nil, family = 2, icon = 2, ward = W_A, maxRank = 3 },
      { id = BEAST_B, kind = D.CARD_SPELL, family = 2, icon = 3, ward = W_B, maxRank = 4 },
      { id = STAMINA, kind = D.CARD_STAT, icon = 4, bound = BEAST, maxPicks = 2,
        mods = { { stat = D.M_PET_HP, tag = PETTAG, value = 1000 } } },
      { id = BITE, kind = D.CARD_TALENT, icon = 5, bound = BEAST, onPets = PETTAG, abilities = { 52 } },
      { id = CLAW, kind = D.CARD_TALENT, icon = 6, bound = BEAST, needsCard = BITE,
        mods = { { stat = D.M_CRIT, value = 100 } } },
    },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
    },
    waves = {},
  }
  for k = 1, 12 do c.waves[k] = { at = k * 100, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } } end
  return c
end

-- A pet of the tower's own, beside the slot's: it shares the slot pets'
-- ability but not their tag.
local P_C, K_C = 703, 823
local function towerPet(c)
  c.abilities[#c.abilities + 1] = { id = 23, act = D.ACT_SUMMON, cd = 50, school = D.NATURE, pet = P_C, count = 1,
    petCap = 1, refill = 1 }
  c.tower.abilities = { 1, 23 }
  c.pets[#c.pets + 1] = { id = P_C, kind = K_C, hp = 1000, speed = 100, reach = 3, abilities = { 51 } }
  return c
end

-- A demon slot: no rank reset nor growth, so its cards offer Rank cards.
local function demon()
  local c = towerPet(base(true))
  for _, ws in ipairs(c.wards) do ws.rankReset, ws.growWaves = nil, nil end
  return c
end

local sets = ns.Content.sets
sets.PETSLOT = base(true)
sets.PETSLOT_EMPTY = base(false)
sets.PETSLOT_MIXED = towerPet(base(true))
sets.PETSLOT_DEMON = demon()

local function run(class)
  return Sim.newRun({ seed = 7, keystone = 1, class = class or "PETSLOT" })
end

local function idx(w, id) return w.spec.cardIndex[id] end

-- Steps until wave k ends and its draft opens, skipping the drafts on the
-- way.
local function draftAfter(w, k)
  while not (w.draft.open == 1 and w.wave == k) do
    if w.draft.open == 1 then check(Draft.pick(w, 0), "skipped") end
    Sim.step(w)
    check(w.status == "running", "the run goes on")
  end
end

-- Steps until wave k has started.
local function toWave(w, k)
  while w.wave < k do
    if w.draft.open == 1 then check(Draft.pick(w, 0), "skipped") end
    Sim.step(w)
  end
end

-- The draft's eligible candidates now, as a set of "id:rank", read without
-- drawing an offer; the draft is left as it was.
local function cands(w)
  local d, spec = w.draft, w.spec
  local open, k, offerN, offers = d.open, d.n, d.offerN, spec.offers
  spec.offers = 0
  Draft.open(w, 1)
  spec.offers = offers
  d.open, d.n, d.offerN = open, k, offerN
  Sim.drainEvents(w, function() end)
  local out, got = {}, w.cache.cand
  for i = 1, got.n do out[spec.cards[got.card[i]].id .. ":" .. got.rank[i]] = true end
  return out
end

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

-- Restores w and steps both copies ticks times, hashes equal each tick,
-- picking Skip in both whenever a draft opens.
local function continues(w, ticks, what)
  local s = Sim.snapshot(w)
  local back, err = Sim.restore(s)
  check(back, what .. ": restores (" .. tostring(err) .. ")")
  eq(Sim.snapshot(back), s, what .. ": re-snapshot")
  for _ = 1, ticks do
    if w.draft.open == 1 then
      check(Draft.pick(w, 0) and Draft.pick(back, 0), what .. ": skipped")
    end
    Sim.step(w)
    Sim.step(back)
    eq(Sim.hash(back), Sim.hash(w), what .. ": tick " .. w.tick)
  end
end

-- The live pet of kind k, or 0.
local function pet(w, k)
  local ent = w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.role[s] == D.ROLE_PET and ent.kind[s] == k then return s end
  end
  return 0
end

local function rowRank(w, id, s)
  local r = T.ownedRow(w, id, s)
  return r > 0 and w.abl.rank[r] or 0
end

---------------------------------------------------------------------------

test("pet slot: the rank grows after waves 3 and 6, up to its card's top, with no Rank cards", function()
  local w = run()
  local beast = idx(w, BEAST_A)
  eq(w.card.picks[beast], 1, "the starting beast is owned")
  eq(w.elem.since[BEAST], 0, "held from the start")
  check(not cands(w)[BEAST_A .. ":2"], "no Rank card")
  local seen = {}
  local snapped = false
  while w.wave < 11 do
    if w.draft.open == 1 then
      check(not cands(w)[BEAST_A .. ":" .. (w.elem.rank[BEAST] + 1)], "no Rank card at wave " .. w.wave)
      check(Draft.pick(w, 0), "skipped")
    end
    Sim.step(w)
    seen[w.wave] = w.elem.rank[BEAST]
    -- Saved in the last draft before a growth, restored across it.
    if w.wave == 3 and w.draft.open == 1 and not snapped then
      snapped = true
      continues(assert(Sim.restore(Sim.snapshot(w))), 150, "across the growth at wave 4")
    end
  end
  check(snapped, "restored mid-growth")
  eq(table.concat(seen, ",", 1, 11), "1,1,1,2,2,2,3,3,3,3,3", "rank by wave")
  eq(Draft.rank(w, beast), 3, "the card's rank follows")
  local p = pet(w, K_A)
  check(p > 0, "its pet stands")
  eq(rowRank(w, 51, p), 3, "and its rows have the rank")
  eq(rowRank(w, 21, Ally.liveTotem(w, BEAST)), 3, "so do the slot ward's")
  eq(reason(w), nil, "a sound snapshot")
end)

test("pet slot: a new beast resets the rank to 1 and takes the training away, offered again", function()
  local w = run()
  local stam, bite, claw = idx(w, STAMINA), idx(w, BITE), idx(w, CLAW)
  local c = cands(w)
  check(c[STAMINA .. ":0"] and c[BITE .. ":0"], "training offered for the starting beast")
  check(not c[CLAW .. ":0"], "a card gated on training is not, yet")
  draftAfter(w, 4)
  eq(w.elem.rank[BEAST], 2, "rank 2 at wave 4")
  own(w, STAMINA)
  own(w, STAMINA)
  own(w, BITE)
  local old = pet(w, K_A)
  eq(w.ent.maxHp[old], 1200, "two Stamina: +20% health")
  eq(rowRank(w, 52, old), 2, "Bite joined the pet at its grown rank")
  c = cands(w)
  check(not c[STAMINA .. ":0"] and not c[BITE .. ":0"], "both at their pick limit")
  check(c[CLAW .. ":0"], "the gated card opens")
  own(w, CLAW)
  continues(w, 30, "trained")
  draftAfter(w, 5)
  own(w, BEAST_B)
  eq(w.elem.rank[BEAST], 1, "a new beast starts at rank 1")
  eq(w.elem.since[BEAST], 5, "from the wave it was drafted after")
  eq(w.card.picks[idx(w, BEAST_A)], 0, "the replaced beast is not owned")
  eq(w.card.picks[stam] .. " " .. w.card.picks[bite] .. " " .. w.card.picks[claw], "0 0 0",
    "nor is its training, the card gated on it included")
  check(not w.ent.alive[old], "the old pet left")
  c = cands(w)
  check(c[STAMINA .. ":0"] and c[BITE .. ":0"], "the training is offered again")
  check(not c[CLAW .. ":0"], "the gate shuts")
  check(c[BEAST_A .. ":0"], "the old beast can come back")
  check(not c[BEAST_B .. ":2"], "the new beast has no Rank card")
  -- A step clears the replaced ward out of the entity order.
  Sim.step(w)
  eq(reason(w), nil, "a sound snapshot after the swap")
  continues(w, 150, "after the swap")
  toWave(w, 6)
  local p = pet(w, K_B)
  check(p > 0, "the new pet")
  eq(w.ent.maxHp[p], 1000, "without Stamina")
  eq(T.ownedRow(w, 52, p), 0, "without Bite")
  eq(rowRank(w, 51, p), 1, "at rank 1")
  draftAfter(w, 8)
  eq(w.elem.rank[BEAST], 1, "still 1 after waves 6 to 8")
  own(w, BITE)
  check(T.ownedRow(w, 52, p) > 0, "Bite trained again joins the new pet")
  toWave(w, 9)
  eq(w.elem.rank[BEAST], 2, "rank 2 three waves after its pick")
  eq(rowRank(w, 51, p) .. " " .. rowRank(w, 52, p), "2 2", "its rows follow")
  -- The starting beast drafted back resets the rank too.
  draftAfter(w, 9)
  own(w, BEAST_A)
  eq(w.elem.rank[BEAST], 1, "the starting beast back at rank 1")
  eq(w.card.picks[bite], 0, "Bite left with the pet it trained")
  Sim.step(w)
  eq(reason(w), nil, "a sound snapshot")
  continues(w, 150, "the starting beast drafted back")
end)

test("pet slot: a beast drafted into an empty slot grows from its pick; training waits for it", function()
  local w = run("PETSLOT_EMPTY")
  local c = cands(w)
  check(not c[STAMINA .. ":0"] and not c[BITE .. ":0"], "no training without a beast")
  check(c[BEAST_A .. ":0"], "a beast is offered")
  draftAfter(w, 2)
  own(w, BEAST_A)
  eq(w.elem.since[BEAST] .. " " .. w.elem.rank[BEAST], "2 1", "held from wave 2, at rank 1")
  check(cands(w)[STAMINA .. ":0"], "training offered now")
  local seen = {}
  while w.wave < 9 do
    if w.draft.open == 1 then check(Draft.pick(w, 0), "skipped") end
    Sim.step(w)
    seen[w.wave] = w.elem.rank[BEAST]
  end
  eq(table.concat(seen, ",", 3, 9), "1,1,1,2,2,2,3", "rank 2 at wave 6, 3 at wave 9")
  continues(w, 40, "grown")
end)

test("pet slot: a growth re-ranks the slot's pets alone", function()
  local w = run("PETSLOT_MIXED")
  toWave(w, 1)
  Sim.step(w)
  local p, c = pet(w, K_A), pet(w, K_C)
  check(p > 0 and c > 0, "both pets stand")
  toWave(w, 4)
  eq(w.elem.rank[BEAST], 2, "rank 2 at wave 4")
  eq(pet(w, K_A) .. " " .. pet(w, K_C), p .. " " .. c, "the same pets")
  eq(rowRank(w, 51, p), 2, "the slot's pet grew")
  eq(rowRank(w, 51, c), 1, "the tower's own pet did not")
end)

test("pet slot: a Rank card reaches the pet the slot keeps standing at once, not another pet", function()
  local w = run("PETSLOT_DEMON")
  draftAfter(w, 1)
  local p, c = pet(w, K_A), pet(w, K_C)
  check(p > 0 and c > 0, "both pets stand")
  own(w, BITE)
  eq(rowRank(w, 51, p) .. " " .. rowRank(w, 52, p) .. " " .. rowRank(w, 51, c), "1 1 1", "all at rank 1")
  check(cands(w)[BEAST_A .. ":2"], "the slot's card offers its Rank card")
  own(w, BEAST_A, 2)
  eq(w.elem.rank[BEAST], 2, "the slot at rank 2")
  eq(rowRank(w, 51, p) .. " " .. rowRank(w, 52, p), "2 2", "the standing pet's rows, its training's too")
  eq(rowRank(w, 21, Ally.liveTotem(w, BEAST)), 2, "the slot ward's")
  eq(rowRank(w, 51, c), 1, "the tower's own pet keeps its rank")
  continues(w, 150, "after the Rank card")
  eq(pet(w, K_A), p, "the same pet stands")
  eq(rowRank(w, 51, p), 2, "still at rank 2")
end)

test("pet slot: crafted saves are refused", function()
  local w = run()
  draftAfter(w, 4)
  own(w, STAMINA)
  eq(reason(w), nil, "a sound snapshot")
  w.elem.since[BEAST] = 5
  eq(reason(w), "snapshot totem wave out of range", "held from a wave to come")
  w.elem.since[BEAST] = -1
  eq(reason(w), "snapshot totem wave out of range", "held from before the run")
  w.elem.since[BEAST] = 1
  eq(reason(w), "snapshot totem rank out of range", "a start its rank does not match")
  w.elem.since[BEAST] = 0
  w.elem.rank[BEAST] = 3
  eq(reason(w), "snapshot totem rank out of range", "a rank its waves do not give")
  w.elem.rank[BEAST] = 2
  eq(reason(w), nil, "sound again")
  -- The start wave counts in the hash.
  local h = Sim.hash(w)
  w.elem.since[BEAST] = 1
  check(Sim.hash(w) ~= h, "hashed")
  w.elem.since[BEAST] = 0
  -- Training owned with no beast in the slot.
  local e = run("PETSLOT_EMPTY")
  draftAfter(e, 1)
  e.card.picks[idx(e, STAMINA)] = 1
  eq(reason(e), "snapshot card out of range", "a bound card without its slot's ward")
end)

test("pet slot: content without growth saves and hashes no start wave", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_BASE" })
  for _ = 1, 20 do Sim.step(w) end
  local s, h = Sim.snapshot(w), Sim.hash(w)
  w.elem.since[D.EARTH] = 1
  eq(Sim.snapshot(w), s, "not saved")
  eq(Sim.hash(w), h, "not hashed")
end)

test("pet slot: compile checks", function()
  local function rejects(edit, msg)
    local c = base(true)
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, msg .. ": accepted")
    eq(err, msg, "the rule that fires")
  end
  local ok, err = pcall(Sim.compile, base(true))
  check(ok, tostring(err))
  rejects(function(c) c.cards[4].bound = D.ELEMENTS + 1 end, "content field bound out of range")
  rejects(function(c) c.cards[4].bound = D.EARTH end, "a bound card's slot has no ward")
  rejects(function(c) c.cards[2].bound = BEAST end, "a bound card is a talent or a stat card of the draft")
  rejects(function(c) c.cards[5].onPets = nil end, "a bound card's abilities join its slot's ward or pets")
  rejects(function(c) c.cards[6].bound = nil end, "a card gated on a bound card is bound to its slot")
  rejects(function(c)
    c.pets[3] = { id = 703, kind = 823, hp = 10, speed = 10, reach = 3, tags = PETTAG }
    c.abilities[6] = { id = 23, act = D.ACT_SUMMON, cd = 50, school = D.NATURE, pet = 703 }
    c.tower.abilities = { 1, 23 }
  end, "a bound card's pets are its slot's")
end)
