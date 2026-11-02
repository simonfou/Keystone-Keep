-- Cards and slots: a starting slot card owned from the start and drafted
-- back once replaced, pets that leave with their slot ward, capacity
-- groups, second families and family gates. Built on small content of its
-- own, registered at load as Content.sets.SLOT_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Draft, Ally = Sim.World, Sim.Draft, Sim.Ally
local test, eq, check, own = T.test, T.eq, T.check, T.own

local SUB = World.SUB
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }

-- Card ids. The seal slot (Earth) starts with the kit card's ward; the
-- beast slot (Fire) starts empty.
local KIT, SEAL_R, SEAL_C, SEAL_L = 1001, 1101, 1102, 1103
local BEAST_A, BEAST_B, HAWKS, HOUND = 1201, 1202, 1203, 1204
local AURA_1, AURA_2, AURA_3 = 1301, 1302, 1303
local SPELL_1, SPELL_2, SPELL_3 = 1401, 1402, 1403
local DUAL, BOOST, BOOST_2 = 1501, 1502, 1503
-- Ward and pet ids, and the pet kinds.
local W_SEAL_R, W_SEAL_C, W_SEAL_L, W_BEAST_A, W_BEAST_B = 601, 602, 603, 611, 612
local P_A, P_B, P_HAWK, P_HOUND = 701, 702, 703, 704
local K_A, K_B, K_HAWK, K_HOUND, K_BEAST_A = 821, 822, 823, 824, 811

local function strike(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.HOLY, power = 0, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local function summon(id, pet, count, cd, cap)
  return { id = id, act = D.ACT_SUMMON, cd = cd or 200, school = D.NATURE, pet = pet, count = count,
    petCap = cap or count }
end

-- A tower that never falls, two spell slots, a group of two places, an
-- enemy that deals no damage and a single wave far away: tests park the
-- enemy the summons need. An expiry adds 1 to counter 1.
local function base()
  return {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 }, spellSlots = 2,
      totems = { W_SEAL_R }, groups = { 2 },
      triggers = { { on = D.ON_EXPIRE, effect = D.EFF_COUNTER, a = 1, b = 1 } } },
    abilities = {
      strike(1, { power = 100 }),
      strike(11), strike(12), strike(13),
      summon(21, P_A, 1), summon(22, P_B, 2), summon(23, P_HAWK, 1), summon(24, P_HOUND, 1, 30, 2),
      strike(31), strike(41), strike(42), strike(43),
    },
    counters = { { id = 1, cap = 1000 } },
    wards = {
      { id = W_SEAL_R, kind = 801, hpBp = 1000, elem = D.EARTH, abilities = { 11 } },
      { id = W_SEAL_C, kind = 802, hpBp = 1000, elem = D.EARTH, abilities = { 12 } },
      { id = W_SEAL_L, kind = 803, hpBp = 1000, elem = D.EARTH, abilities = { 13 } },
      { id = W_BEAST_A, kind = K_BEAST_A, hpBp = 1000, elem = D.FIRE_ELEM, abilities = { 21 } },
      { id = W_BEAST_B, kind = 812, hpBp = 1000, elem = D.FIRE_ELEM, abilities = { 22 } },
    },
    pets = {
      { id = P_A, kind = K_A, hp = 100, speed = 100, reach = 5 },
      { id = P_B, kind = K_B, hp = 100, speed = 100, reach = 5 },
      { id = P_HAWK, kind = K_HAWK, hp = 100, speed = 100, reach = 5 },
      { id = P_HOUND, kind = K_HOUND, hp = 100, speed = 100, reach = 5, life = 45 },
    },
    cards = {
      { id = KIT, kind = D.CARD_SPELL, kit = 1, family = 1, icon = 1, abilities = { 1 } },
      { id = SEAL_R, kind = D.CARD_SPELL, kit = 1, family = 3, icon = 2, ward = W_SEAL_R },
      { id = SEAL_C, kind = D.CARD_SPELL, family = 2, icon = 3, ward = W_SEAL_C },
      { id = SEAL_L, kind = D.CARD_SPELL, family = 3, icon = 4, ward = W_SEAL_L, maxRank = 2 },
      { id = BEAST_A, kind = D.CARD_SPELL, family = 1, icon = 5, ward = W_BEAST_A },
      { id = BEAST_B, kind = D.CARD_SPELL, family = 1, icon = 6, ward = W_BEAST_B },
      { id = HAWKS, kind = D.CARD_TALENT, icon = 7, onWard = W_BEAST_A, abilities = { 23 } },
      { id = HOUND, kind = D.CARD_TALENT, icon = 8, abilities = { 24 } },
      { id = AURA_1, kind = D.CARD_SPELL, family = 2, icon = 9, group = 1, abilities = { 31 } },
      { id = AURA_2, kind = D.CARD_TALENT, family = 1, icon = 10, group = 1,
        mods = { { stat = D.M_HASTE, value = 100 } } },
      { id = AURA_3, kind = D.CARD_TALENT, family = 3, icon = 11, group = 1,
        mods = { { stat = D.M_HASTE, value = 100 } } },
      { id = SPELL_1, kind = D.CARD_SPELL, family = 1, icon = 12, abilities = { 41 } },
      { id = SPELL_2, kind = D.CARD_SPELL, family = 2, icon = 13, abilities = { 42 } },
      { id = SPELL_3, kind = D.CARD_SPELL, family = 3, icon = 14, abilities = { 43 } },
      { id = DUAL, kind = D.CARD_TALENT, family = 1, family2 = 2, icon = 15, maxPicks = 3,
        mods = { { stat = D.M_CRIT, value = 100 } } },
      { id = BOOST, kind = D.CARD_TALENT, needsFamily = 3, icon = 16, mods = { { stat = D.M_CRIT, value = 100 } } },
      { id = BOOST_2, kind = D.CARD_TALENT, needsFamily = 2, icon = 17, mods = { { stat = D.M_CRIT, value = 100 } } },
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

local function cardOf(c, id)
  for _, x in ipairs(c.cards) do
    if x.id == id then return x end
  end
end

local sets = ns.Content.sets
sets.SLOT_BASE = base()
sets.SLOT_KIT2 = base()
cardOf(sets.SLOT_KIT2, KIT).family2 = 2

local function run(seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = "SLOT_BASE" })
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

-- The draft's eligible candidates now, as { ["id:rank"] = weight }, read
-- without drawing an offer; the draft is left as it was.
local function cands(w)
  local d, spec = w.draft, w.spec
  local k, offers = d.n, spec.offers
  spec.offers = 0
  Draft.open(w, 1)
  spec.offers = offers
  d.open, d.n, d.offerN = 0, k, 0
  Sim.drainEvents(w, function() end)
  local out, got = {}, w.cache.cand
  for i = 1, got.n do out[spec.cards[got.card[i]].id .. ":" .. got.rank[i]] = got.weight[i] end
  return out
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

-- Live pets of pet kind k.
local function pets(w, k)
  local n, ent = 0, w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.role[s] == D.ROLE_PET and ent.kind[s] == k then n = n + 1 end
  end
  return n
end

local function slotRank(w, s)
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 and w.abl.owner[r] == s then return w.abl.rank[r] end
  end
  return 0
end

---------------------------------------------------------------------------
-- Slot cards

test("slots: a starting slot card is owned from the start and has Rank cards", function()
  local w = run()
  local seal = idx(w, SEAL_R)
  eq(w.card.picks[seal], 1, "owned from the start")
  eq(w.elem.spec[D.EARTH], w.spec.wardIndex[W_SEAL_R], "its ward holds the slot")
  local s = Ally.liveTotem(w, D.EARTH)
  check(s > 0, "and stands")
  eq(w.ent.x[s] * 1000 + w.ent.y[s], w.ent.x[w.towerSlot] * 1000 + w.ent.y[w.towerSlot], "at the tower")
  eq(w.ent.lifeEnd[s], 0, "until replaced")
  eq(Draft.rank(w, seal), 1, "at rank 1")
  local c = cands(w)
  eq(c[SEAL_R .. ":2"], 60, "its Rank card, a Common: the kit card does not own its family")
  check(not c[SEAL_R .. ":0"], "never the card itself")
  check(not c[BOOST .. ":0"], "nor does it open its family's gate")
  own(w, SEAL_R, 2)
  own(w, SEAL_R, 3)
  eq(w.elem.rank[D.EARTH], 3, "Rank cards raise the slot")
  eq(slotRank(w, s), 3, "and its ward's rows")
  check(cands(w)[SEAL_R .. ":4"], "up to its top rank")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the starting seal")
end)

test("slots: a new slot card replaces the starting one, which can be drafted back", function()
  local w = run()
  local seal, light, crus = idx(w, SEAL_R), idx(w, SEAL_L), idx(w, SEAL_C)
  own(w, SEAL_R, 2)
  own(w, SEAL_R, 3)
  local old = Ally.liveTotem(w, D.EARTH)
  own(w, SEAL_L)
  eq(w.elem.spec[D.EARTH], w.spec.wardIndex[W_SEAL_L], "the new seal holds the slot")
  check(not w.ent.alive[old], "the old ward left")
  eq(w.elem.rank[D.EARTH], 2, "the rank kept, up to the new card's top")
  eq(w.card.picks[seal], 0, "the starting card is no longer owned")
  eq(Draft.rank(w, seal), 0, "and has no rank")
  local c = cands(w)
  eq(c[SEAL_R .. ":0"], 60 * 3, "it is offered as a Common of its family, owned through the new seal")
  check(not c[SEAL_R .. ":3"] and not c[SEAL_R .. ":4"], "but not its Rank card")
  check(not c[SEAL_L .. ":3"], "the new seal at its top rank")
  check(c[SEAL_C .. ":0"], "another seal replaces it")
  check(c[BOOST .. ":0"], "a non-kit card of its family opens the gate")
  -- A step clears the replaced ward out of the entity order.
  Sim.step(w)
  check(reason(w) == nil, "a starting slot card out of its slot restores")
  continues(w, 40, "the replaced starting seal")
  own(w, SEAL_C)
  eq(w.elem.rank[D.EARTH], 2, "the third seal keeps rank 2")
  eq(w.card.picks[light], 0, "the replaced card is no longer owned")
  c = cands(w)
  check(c[SEAL_L .. ":0"] and c[SEAL_R .. ":0"], "both replaced cards can come back")
  eq(c[SEAL_R .. ":0"], 60, "no card of its family owned now")
  check(c[SEAL_C .. ":3"], "the new seal ranks up past 2")
  check(not c[BOOST .. ":0"], "the gate shuts with the family's last card")
  own(w, SEAL_C, 3)
  eq(slotRank(w, Ally.liveTotem(w, D.EARTH)), 3, "the slot ranks with its card")
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the third seal")
  -- The starting seal drafted back: its ward drops fresh at the slot's
  -- rank, the card it replaces leaves, and its Rank cards come back.
  -- An open draft offering it restores, and its pick applies in a step.
  local before = Ally.liveTotem(w, D.EARTH)
  local d = w.draft
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, seal, 0
  check(Draft.valid(w, seal, 0), "a valid offer")
  check(reason(w) == nil, "an open draft offering the starting seal")
  continues(w, 3, "the draft open")
  check(Sim.queueInput(w, "pick", 1), "pick queued")
  check(reason(w) == nil, "its pick queued")
  Sim.step(w)
  eq(d.open, 0, "the draft closed")
  local back = Ally.liveTotem(w, D.EARTH)
  eq(w.elem.spec[D.EARTH], w.spec.wardIndex[W_SEAL_R], "the starting seal holds the slot again")
  check(back > 0 and not w.ent.alive[before], "its ward dropped fresh")
  eq(w.card.picks[seal], 1, "owned again")
  eq(w.card.picks[crus], 0, "the seal it replaced is not")
  eq(Draft.rank(w, seal), 3, "at the slot's rank")
  eq(slotRank(w, back), 3, "and so are its ward's rows")
  c = cands(w)
  check(not c[SEAL_R .. ":0"], "no longer offered itself")
  check(c[SEAL_R .. ":4"], "its Rank card is offered again")
  check(not c[SEAL_C .. ":4"], "the replaced seal's is not")
  check(c[SEAL_C .. ":0"] and c[SEAL_L .. ":0"], "the other seals can replace it")
  own(w, SEAL_R, 4)
  eq(slotRank(w, back), 4, "and raises the slot")
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the starting seal back")
  -- What restore refuses.
  w.card.picks[seal] = 0
  eq(reason(w), "snapshot totem slot out of range", "a starting ward holding its slot with its card not owned")
  w.card.picks[seal] = 1
  w.card.picks[crus] = 1
  eq(reason(w), "snapshot card out of range", "two owned cards of one slot")
  w.card.picks[crus] = 0
  w.card.picks[light] = 1
  eq(reason(w), "snapshot card out of range", "a slot card whose ward is out")
  w.card.picks[light] = 0
  w.card.picks[seal] = 2
  eq(reason(w), "snapshot card out of range", "a starting slot card picked twice")
  w.card.picks[seal] = 1
  local s = Ally.liveTotem(w, D.EARTH)
  w.ent.lifeEnd[s] = w.tick + 5
  eq(reason(w), "snapshot life out of range", "a slot ward that would expire")
  w.ent.lifeEnd[s] = 0
  check(reason(w) == nil, "sound again")
  -- Out of its slot, the starting card owned while another ward holds it.
  own(w, SEAL_C)
  Sim.step(w)
  check(reason(w) == nil, "sound with the third seal back")
  w.card.picks[seal] = 1
  eq(reason(w), "snapshot card out of range", "a starting slot card owned while another ward holds the slot")
  w.card.picks[seal] = 0
  w.card.picks[crus] = 0
  eq(reason(w), "snapshot totem slot out of range", "a slot whose ward no owned card names")
  w.card.picks[crus] = 1
  check(reason(w) == nil, "sound again")
  -- A tower kit card stays owned.
  w.card.picks[idx(w, KIT)] = 0
  eq(reason(w), "snapshot card out of range", "a kit card of the tower's abilities not owned")
  w.card.picks[idx(w, KIT)] = 1
  check(reason(w) == nil, "sound again")
end)

test("slots: a starting slot card drafted back keeps the slot's rank up to its own top", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITRANK" })
  local seal = idx(w, SEAL_R)
  own(w, SEAL_R, 2)
  check(not cands(w)[SEAL_R .. ":3"], "rank 2 is its top")
  own(w, SEAL_C)
  own(w, SEAL_C, 3)
  own(w, SEAL_C, 4)
  eq(w.elem.rank[D.EARTH], 4, "the second seal ranked to 4")
  own(w, SEAL_R)
  eq(w.elem.rank[D.EARTH], 2, "back at its own top")
  eq(Draft.rank(w, seal), 2, "its rank")
  eq(slotRank(w, Ally.liveTotem(w, D.EARTH)), 2, "its rows")
  check(not cands(w)[SEAL_R .. ":3"], "with no Rank card past it")
  Sim.step(w)
  continues(w, 20, "the capped starting seal")
end)

test("slots: a replaced pet slot takes its pets, and the new beast summons its own", function()
  local w = run()
  park(w, 90, 0)
  own(w, HAWKS)
  own(w, HOUND)
  own(w, BEAST_A)
  for _ = 1, 50 do Sim.step(w) end
  eq(pets(w, K_A), 1, "the beast's own pet")
  eq(pets(w, K_HAWK), 1, "and its talent's")
  eq(pets(w, K_HOUND), 1, "a tower talent's, its first gone")
  local expired = w.ctr.value[1]
  check(expired > 0, "an expiry runs the expiry trigger")
  continues(w, 20, "the first beast")
  local hound
  for s = 1, w.ent.count do
    if w.ent.alive[s] and w.ent.kind[s] == K_HOUND then hound = s end
  end
  local order = {}
  for i = 1, w.cache.allyN do
    local s = w.cache.ally[i]
    local k = w.ent.kind[s]
    if w.ent.alive[s] and (k == K_A or k == K_HAWK) then order[#order + 1] = w.ent.id[s] end
  end
  Sim.drainEvents(w, function() end)
  own(w, BEAST_B)
  local gone = {}
  Sim.drainEvents(w, function(kind, a, b)
    if kind == "expire" then gone[#gone + 1] = { id = a, kind = b } end
  end)
  eq(#gone, 3, "two pets and the ward leave")
  eq(gone[1].id, order[1], "the pets in ally order")
  eq(gone[2].id, order[2], "the pets in ally order")
  eq(gone[3].kind, K_BEAST_A, "then the old ward")
  eq(pets(w, K_A) + pets(w, K_HAWK), 0, "the old beast's pets are gone")
  check(w.ent.alive[hound], "a pet the ward did not summon stays")
  eq(w.ctr.value[1], expired, "with no expiry trigger")
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_B), 2, "the new beast summons its own")
  eq(pets(w, K_A) + pets(w, K_HAWK), 0, "and the old ones stay gone")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the second beast")
  -- The pick that replaces a beast, taken in a step, allocates nothing.
  own(w, BEAST_A)
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_A), 1, "the first beast back")
  local d = w.draft
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, idx(w, BEAST_B), 0
  check(Sim.queueInput(w, "pick", 1), "pick queued")
  local kb = T.allocatedKB(function() Sim.step(w) end)
  eq(pets(w, K_A), 0, "the pick in a step dismissed the pet")
  check(kb == 0, ("the step allocated %.3f KB"):format(kb))
end)

-- A starting seal whose card carries a modifier.
sets.SLOT_KITMOD = base()
cardOf(sets.SLOT_KITMOD, SEAL_R).mods = { { stat = D.M_CRIT, value = 700 } }

test("slots: a starting slot card's modifiers count while its ward holds the slot", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITMOD" })
  local crit = function() return Sim.Mods.sum(w, D.M_CRIT, 0, 0) end
  eq(crit(), 700, "from the start")
  own(w, SEAL_C)
  eq(crit(), 0, "gone with its ward")
  own(w, SEAL_R)
  eq(crit(), 700, "back with it")
  Sim.step(w)
  continues(w, 20, "the starting seal's modifier")
end)

-- A pet slot that starts with the first beast, a kit card.
local function kitBeast()
  local c = base()
  c.tower.totems = { W_SEAL_R, W_BEAST_A }
  cardOf(c, BEAST_A).kit = 1
  return c
end
sets.SLOT_KITBEAST = kitBeast()

test("slots: a starting beast replaced takes its pets, and drafted back brings them again", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITBEAST" })
  local a, b = idx(w, BEAST_A), idx(w, BEAST_B)
  park(w, 90, 0)
  eq(w.card.picks[a], 1, "the starting beast is owned")
  own(w, BEAST_A, 2)
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_A), 1, "its pet")
  own(w, HAWKS)
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_HAWK), 1, "and its talent's, picked while it stands")
  continues(w, 20, "the starting beast")
  own(w, BEAST_B)
  eq(pets(w, K_A) + pets(w, K_HAWK), 0, "its pets left with it")
  eq(w.card.picks[a], 0, "the starting beast is no longer owned")
  eq(w.elem.rank[D.FIRE_ELEM], 2, "the rank kept")
  check(cands(w)[BEAST_A .. ":0"], "it can be drafted back")
  check(not cands(w)[HAWKS .. ":0"], "its talent stays owned")
  for _ = 1, 30 do Sim.step(w) end
  eq(T.rowCount(w, 21) + T.rowCount(w, 23), 0, "its rows left with it")
  eq(pets(w, K_B), 2, "the new beast's pets")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 20, "the second beast")
  own(w, BEAST_A)
  eq(pets(w, K_B), 0, "the second beast's pets left")
  eq(w.card.picks[a] * 10 + w.card.picks[b], 10, "the starting beast owned, the second not")
  local beast = Ally.liveTotem(w, D.FIRE_ELEM)
  check(T.ownedRow(w, 21, beast) > 0 and T.ownedRow(w, 23, beast) > 0, "its drop carries its summon and its talent's")
  eq(slotRank(w, beast), 2, "at the slot's rank")
  for _ = 1, 30 do Sim.step(w) end
  eq(pets(w, K_A), 1, "its pet is back")
  eq(pets(w, K_HAWK), 1, "and its talent's")
  check(cands(w)[BEAST_A .. ":3"], "its Rank card is offered again")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 40, "the starting beast back")
end)

-- Cards of the starting seal: a talent that adds to its ward, two tag
-- gates (the ward's own tag and its ability's), a card it excludes, and a
-- talent of the second seal.
local IMPROVED, TAGGED, ABTAG, EXCL, IMPROVED_C = 1601, 1602, 1603, 1604, 1605
local SEAL_TAG, SEAL_ABTAG = D.TAG_LOCAL, D.TAG_LOCAL * 2

local function kitNeeds()
  local c = base()
  c.abilities[#c.abilities + 1] = strike(51)
  c.abilities[#c.abilities + 1] = strike(52)
  c.abilities[2].tags = SEAL_ABTAG
  c.wards[1].tags = SEAL_TAG
  local crit = { { stat = D.M_CRIT, value = 100 } }
  local cards = c.cards
  cards[#cards + 1] = { id = IMPROVED, kind = D.CARD_TALENT, icon = 61, needsCard = SEAL_R, onWard = W_SEAL_R,
    abilities = { 51 } }
  cards[#cards + 1] = { id = TAGGED, kind = D.CARD_TALENT, icon = 62, needs = SEAL_TAG, mods = crit }
  cards[#cards + 1] = { id = ABTAG, kind = D.CARD_TALENT, icon = 63, needs = SEAL_ABTAG, mods = crit }
  cards[#cards + 1] = { id = EXCL, kind = D.CARD_TALENT, icon = 64, excludes = { SEAL_R }, mods = crit }
  cards[#cards + 1] = { id = IMPROVED_C, kind = D.CARD_TALENT, icon = 65, needsCard = SEAL_C, onWard = W_SEAL_C,
    abilities = { 52 } }
  return c
end
sets.SLOT_KITNEEDS = kitNeeds()
sets.SLOT_KITRANK = base()
cardOf(sets.SLOT_KITRANK, SEAL_R).maxRank = 2

test("slots: a starting slot card counts for needs and exclusions only while its ward holds the slot", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITNEEDS" })
  check(not Sim.Int.hasBit(w.spec.tower.tags, SEAL_ABTAG), "the kit seal's tags are its card's, not the tower's")
  local c = cands(w)
  check(c[IMPROVED .. ":0"], "a talent of the starting seal")
  check(c[TAGGED .. ":0"] and c[ABTAG .. ":0"], "its ward's tags meet needs")
  check(not c[EXCL .. ":0"], "a card it excludes waits")
  check(not c[IMPROVED_C .. ":0"], "another seal's talent waits for its card")
  own(w, SEAL_C)
  c = cands(w)
  check(not c[IMPROVED .. ":0"], "its talent is no longer offered once its ward is out")
  check(not c[TAGGED .. ":0"] and not c[ABTAG .. ":0"], "nor its tags' talents")
  check(c[EXCL .. ":0"], "and the card it excluded opens")
  check(c[IMPROVED_C .. ":0"], "the new seal's talent opens")
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  local d = w.draft
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, idx(w, IMPROVED), 0
  eq(reason(w), "snapshot offer out of range", "an offer of the replaced seal's talent")
  d.card[1] = idx(w, IMPROVED_C)
  check(reason(w) == nil, "an offer of the new seal's talent")
  d.open, d.n, d.offerN, d.card[1] = 0, 0, 0, 0
  own(w, IMPROVED_C)
  own(w, SEAL_L)
  c = cands(w)
  check(not c[IMPROVED .. ":0"] and not c[TAGGED .. ":0"] and c[EXCL .. ":0"],
    "a third seal changes nothing for the kit seal's cards")
  check(c[SEAL_C .. ":0"], "the replaced second seal can come back")
  check(c[SEAL_R .. ":0"], "and so can the starting seal")
  -- Drafted back, the starting seal's cards come back with it.
  own(w, SEAL_R)
  c = cands(w)
  check(c[IMPROVED .. ":0"], "its talent is offered again")
  check(c[TAGGED .. ":0"] and c[ABTAG .. ":0"], "and its tags' talents")
  check(not c[EXCL .. ":0"], "the card it excludes waits again")
  check(not c[IMPROVED_C .. ":0"], "the replaced seal's talent leaves the draft")
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  local d2 = w.draft
  d2.open, d2.n, d2.offerN, d2.card[1], d2.rank[1] = 1, 1, 1, idx(w, IMPROVED), 0
  check(reason(w) == nil, "an offer of its talent again")
  d2.card[1] = idx(w, EXCL)
  eq(reason(w), "snapshot offer out of range", "an offer of the card it excludes")
  d2.open, d2.n, d2.offerN, d2.card[1] = 0, 0, 0, 0
  -- A card the starting seal excludes, owned while the seal is out, keeps
  -- it from coming back: exclusions go both ways.
  w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITNEEDS" })
  own(w, SEAL_C)
  check(cands(w)[SEAL_R .. ":0"], "the starting seal can come back")
  own(w, EXCL)
  check(not cands(w)[SEAL_R .. ":0"], "until a card it excludes is owned")
  -- Owned before the swap, the talent stays owned, with no row once its
  -- ward is out, and comes back with its ward's next drop.
  w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITNEEDS" })
  own(w, IMPROVED)
  eq(T.rowCount(w, 51), 1, "its row joins the standing seal")
  own(w, SEAL_C)
  Sim.step(w)
  eq(T.rowCount(w, 51), 0, "gone with the ward")
  eq(w.card.picks[idx(w, IMPROVED)], 1, "the talent stays owned")
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 20, "the replaced seal's talent")
  own(w, SEAL_R)
  local seal = Ally.liveTotem(w, D.EARTH)
  eq(T.rowCount(w, 51), 1, "back with the starting seal's drop")
  check(T.ownedRow(w, 51, seal) > 0, "on its ward")
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 20, "the starting seal and its talent back")
end)

test("slots: restore checks what holds each slot and its rank", function()
  local w = run(3)
  for _ = 1, 3 do Sim.step(w) end
  check(reason(w) == nil, "a sound snapshot")
  local elem, earth, fire = w.elem, D.EARTH, D.FIRE_ELEM
  local sp, slot, id, rank = elem.spec[earth], elem.slot[earth], elem.id[earth], elem.rank[earth]
  elem.spec[earth], elem.slot[earth], elem.id[earth], elem.rank[earth] = 0, 0, 0, 0
  eq(reason(w), "snapshot totem slot out of range", "a slot that starts filled left empty")
  elem.spec[earth], elem.slot[earth], elem.id[earth], elem.rank[earth] = w.spec.wardIndex[W_SEAL_C], 0, 0, 1
  eq(reason(w), "snapshot totem slot out of range", "a seal no owned card names")
  elem.spec[earth], elem.slot[earth], elem.id[earth], elem.rank[earth] = sp, slot, id, rank
  check(reason(w) == nil, "sound again")
  elem.spec[fire], elem.rank[fire] = w.spec.wardIndex[W_BEAST_A], 1
  eq(reason(w), "snapshot totem slot out of range", "an empty slot given a beast no owned card names")
  elem.spec[fire], elem.rank[fire] = 0, 0
  check(reason(w) == nil, "sound again")
  -- A starting slot card ranks no higher than its maxRank.
  w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KITRANK" })
  elem = w.elem
  elem.rank[earth] = 2
  check(reason(w) == nil, "a starting slot card at its top rank")
  elem.rank[earth] = 3
  eq(reason(w), "snapshot card out of range", "a starting slot card ranked past its top")
end)

-- A placed mine that has no life of its own: it waits until tripped, and
-- a trip gives it one.
local function mines()
  local c = base()
  c.abilities[#c.abilities + 1] = { id = 71, act = D.ACT_AREA, cd = 20, radius = 10, school = D.FIRE, power = 50 }
  c.abilities[#c.abilities + 1] = { id = 72, act = D.ACT_PLACE, ward = 650, range = 60, cd = 100, school = D.FIRE }
  c.wards[#c.wards + 1] = { id = 650, kind = 850, hpBp = 1000, trip = 10, tripLife = 40, abilities = { 71 } }
  c.tower.placeable = 72
  return c
end
sets.SLOT_MINE = mines()

test("slots: a placed mine with no life restores at every tick, before and after its trip", function()
  local w = Sim.newRun({ seed = 4, keystone = 1, class = "SLOT_MINE" })
  local e = park(w, 50, 0)
  Sim.step(w)
  check(Sim.queueInput(w, "place", 30 * SUB, 0), "placed")
  local mine = w.spec.wardIndex[650]
  local waiting, tripped = 0, 0
  for i = 1, 80 do
    -- The enemy walks onto the mine.
    if i == 30 then
      w.ent.x[e] = 30 * SUB
      w.grid.stale = true
    end
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    for s = 1, w.ent.count do
      if w.ent.alive[s] and w.ent.role[s] == D.ROLE_WARD and w.ent.spec[s] == mine then
        if w.ent.lifeEnd[s] > 0 then tripped = tripped + 1 else waiting = waiting + 1 end
      end
    end
    eq(reason(w), nil, "restores at tick " .. w.tick)
  end
  check(waiting > 0, "the mine waited")
  check(tripped > 0, "and tripped, with an end of life")
end)

test("slots: restore refuses a placed ward holding a row its drop does not give", function()
  local w = Sim.newRun({ seed = 4, keystone = 1, class = "SLOT_MINE" })
  park(w, 50, 0)
  Sim.step(w)
  check(Sim.queueInput(w, "place", 30 * SUB, 0), "placed")
  Sim.step(w)
  local placed = 0
  for s = 1, w.ent.count do
    if w.ent.alive[s] and w.ent.role[s] == D.ROLE_WARD and w.ent.spec[s] == w.spec.wardIndex[650] then placed = s end
  end
  check(placed > 0 and w.ent.elem[placed] == 0, "a placed ward, with no element")
  check(reason(w) == nil, "sound")
  local r = Sim.Abil.add(w, w.spec.abilityIndex[11], placed, 1)
  check(r > 0, "the seal's ability added to it")
  eq(reason(w), "snapshot ward abilities out of range", "a row of another ward on the placed one")
  w.abl.spec[r] = w.spec.abilityIndex[71]
  eq(reason(w), "snapshot ward abilities out of range", "its own ability twice")
  w.abl.state[r] = 0
  check(reason(w) == nil, "sound again")
end)

---------------------------------------------------------------------------
-- Card groups

test("groups: a group holds its places without a spell slot, and a full group offers no more", function()
  local w = run()
  local c = cands(w)
  for _, id in ipairs({ AURA_1, AURA_2, AURA_3 }) do check(c[id .. ":0"], id .. " offered") end
  own(w, AURA_1)
  check(cands(w)[AURA_3 .. ":0"], "a place left")
  own(w, AURA_2)
  c = cands(w)
  check(not c[AURA_3 .. ":0"], "a third aura is never offered")
  check(not Draft.valid(w, idx(w, AURA_3), 0), "nor valid")
  check(c[AURA_1 .. ":2"], "a grouped spell still ranks up")
  check(c[SPELL_1 .. ":0"] and c[SPELL_2 .. ":0"], "the spell slots are free")
  own(w, SPELL_1)
  check(cands(w)[SPELL_2 .. ":0"], "a grouped spell takes no slot: one spell leaves one free")
  own(w, SPELL_2)
  c = cands(w)
  check(not c[SPELL_3 .. ":0"], "two spells fill the slots")
  check(not c[AURA_3 .. ":0"], "and the group stays full")
  check(reason(w) == nil, "a sound snapshot")
  continues(w, 20, "a full group")
  w.card.picks[idx(w, AURA_3)] = 1
  eq(reason(w), "snapshot card group out of range", "a group over its places")
  w.card.picks[idx(w, AURA_3)] = 0
  local d = w.draft
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, idx(w, AURA_3), 0
  eq(reason(w), "snapshot offer out of range", "an offer of a third aura")
  d.card[1] = idx(w, AURA_1)
  d.rank[1] = 2
  check(reason(w) == nil, "an open draft offering a grouped spell's Rank card")
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 0, 0, 0, 0, 0
  check(reason(w) == nil, "sound again")
end)

-- The class tests' tough-run driver on a run with a starter: each variant
-- fills the group from its own offset, so the variants own every aura.
local _, driver = assert(loadfile(T.root .. "/tests/generic.lua"))(T)
local function driven(places)
  local c = base()
  cardOf(c, SPELL_1).starter = 1
  c.tower.groups = { places }
  return c
end
sets.SLOT_DRIVE2, sets.SLOT_DRIVE1 = driven(2), driven(1)

test("groups: the tough runs' variants take turns at a group's places", function()
  local function auras(set, variant)
    local w = Sim.newRun({ seed = 7, keystone = 1, class = set })
    local drive = driver(w.spec, {}, variant)
    drive(w)
    local out = {}
    for _, id in ipairs({ AURA_1, AURA_2, AURA_3 }) do
      if w.card.picks[idx(w, id)] > 0 then out[#out + 1] = id end
    end
    eq(w.card.picks[idx(w, SPELL_1)], 1, set .. ": the starter")
    eq(w.card.picks[idx(w, DUAL)], 3, set .. ": an ungrouped card to its pick limit")
    return table.concat(out, " ")
  end
  eq(auras("SLOT_DRIVE2", 1), AURA_1 .. " " .. AURA_2, "two places, the first variant")
  eq(auras("SLOT_DRIVE2", 2), AURA_1 .. " " .. AURA_3, "the second wraps around")
  eq(auras("SLOT_DRIVE2", nil), AURA_1 .. " " .. AURA_2, "the first by default")
  eq(auras("SLOT_DRIVE1", 1), tostring(AURA_1), "one place, the first variant")
  eq(auras("SLOT_DRIVE1", 2), tostring(AURA_2), "the second")
  eq(auras("SLOT_DRIVE1", 3), tostring(AURA_3), "the third")
  eq(auras("SLOT_DRIVE1", 4), tostring(AURA_1), "the fourth wraps around")
end)

---------------------------------------------------------------------------
-- Second families and family gates

test("families: a second family weighs and counts for both; a family gate waits for a non-kit card", function()
  local w = run()
  local c = cands(w)
  eq(c[DUAL .. ":0"], 60, "no family owned")
  check(not c[BOOST .. ":0"] and not c[BOOST_2 .. ":0"], "both gates shut")
  eq(c[KIT .. ":2"], 60, "the kit's Rank card, no family owned")
  own(w, SPELL_2)
  c = cands(w)
  eq(c[DUAL .. ":0"], 180, "its second family owned")
  eq(c[SPELL_1 .. ":0"], 60, "family 1 still not owned")
  check(c[BOOST_2 .. ":0"], "family 2's gate opens")
  check(not c[BOOST .. ":0"], "family 3's stays shut")
  w = run()
  own(w, SPELL_1)
  eq(cands(w)[DUAL .. ":0"], 180, "its first family owned")
  w = run()
  own(w, DUAL)
  c = cands(w)
  eq(c[SPELL_1 .. ":0"], 180, "it owns its first family")
  eq(c[SPELL_2 .. ":0"], 180, "and its second")
  eq(c[SPELL_3 .. ":0"], 60, "not a third")
  eq(c[KIT .. ":2"], 180, "a Rank card weighs by its spell's family")
  eq(c[DUAL .. ":1"], nil, "a talent has no Rank card")
  eq(c[DUAL .. ":0"], 180, "and weighs once, not per family")
  check(c[BOOST_2 .. ":0"], "a second family opens its gate")
  check(not c[BOOST .. ":0"], "only its own")
  own(w, SPELL_3)
  check(cands(w)[BOOST .. ":0"], "a card of family 3 opens the gate")
  check(reason(w) == nil, "a sound snapshot")
  -- A kit card's Rank card weighs by its second family too.
  w = Sim.newRun({ seed = 7, keystone = 1, class = "SLOT_KIT2" })
  eq(cands(w)[KIT .. ":2"], 60, "a two-family kit, no family owned")
  own(w, SPELL_2)
  eq(cands(w)[KIT .. ":2"], 180, "its second family owned")
end)

---------------------------------------------------------------------------
-- Compile checks

local function rejects(edit, msg)
  local c = base()
  edit(c)
  local ok, err = pcall(Sim.compile, c)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

test("cards and slots: compile checks", function()
  check(pcall(Sim.compile, base()), "the base compiles")
  local spec = Sim.compile(base())
  local wa = spec.wards[spec.wardIndex[W_BEAST_A]]
  eq(wa.petN, 2, "the first beast names its pet and its talent's")
  eq(wa.pets[1] * 10 + wa.pets[2], spec.petIndex[P_A] * 10 + spec.petIndex[P_HAWK], "in spec order")
  eq(spec.wards[spec.wardIndex[W_SEAL_R]].petN, 0, "a seal names none")
  rejects(function(c) cardOf(c, SEAL_C).kit = 1 end, "a kit card's totem is a starting totem")
  rejects(function(c) cardOf(c, SEAL_R).kit = nil end, "two owners for one totem")
  rejects(function(c)
    c.cards[#c.cards + 1] = { id = 9999, kind = D.CARD_SPELL, kit = 1, icon = 99, ward = W_SEAL_R }
  end, "two owners for one totem")
  rejects(function(c) c.abilities[2].tauntTicks = 10 end, "a slot ward never taunts")
  check(pcall(Sim.compile, (function()
    local c = base()
    c.abilities[2].tauntTicks = 10
    c.wards[1].life = 100
    return c
  end)()), "a slot ward with a life may taunt")
  local function taunting(c)
    c.abilities[#c.abilities + 1] = strike(61, { tauntTicks = 40 })
  end
  rejects(function(c)
    taunting(c)
    c.cards[#c.cards + 1] = { id = 1701, kind = D.CARD_TALENT, icon = 71, onWard = W_SEAL_C, abilities = { 61 } }
  end, "a slot ward never taunts")
  rejects(function(c)
    taunting(c)
    c.tree = { { id = 1, cost = 1, icon = 72, onWard = W_SEAL_C, abilities = { 61 } } }
  end, "a slot ward never taunts")
  rejects(function(c) cardOf(c, AURA_1).group = 2 end, "a card names an unknown group")
  rejects(function(c) cardOf(c, AURA_1).group = D.GROUP_MAX + 1 end, "content field group out of range")
  rejects(function(c) cardOf(c, AURA_2).maxPicks = 2 end, "a grouped card is a spell or a talent picked once")
  rejects(function(c) cardOf(c, AURA_2).kind = D.CARD_STAT end, "a grouped card is a spell or a talent picked once")
  rejects(function(c) cardOf(c, KIT).group = 1 end, "a grouped card is no kit, starter or slot card")
  rejects(function(c) cardOf(c, SEAL_C).group = 1 end, "a grouped card is no kit, starter or slot card")
  rejects(function(c) cardOf(c, SPELL_1).starter, cardOf(c, SPELL_1).group = 1, 1 end,
    "a grouped card is no kit, starter or slot card")
  rejects(function(c) c.tower.groups = { 0 } end, "content field 1 out of range")
  rejects(function(c) c.tower.groups = { D.GROUP_MAX + 1 } end, "content field 1 out of range")
  rejects(function(c) c.tower.groups = { 1, 1, 1, 1, 1, 1, 1, 1, 1 } end, "too many card groups")
  rejects(function(c) cardOf(c, BOOST).family2 = 1 end, "a second family needs a first one and differs from it")
  rejects(function(c) cardOf(c, DUAL).family2 = 1 end, "a second family needs a first one and differs from it")
  rejects(function(c) cardOf(c, DUAL).family2 = D.FAMILIES + 1 end, "content field family2 out of range")
  rejects(function(c) cardOf(c, BOOST).needsFamily = D.FAMILIES + 1 end, "content field needsFamily out of range")
  rejects(function(c) cardOf(c, KIT).needsFamily = 2 end, "a starter or kit card is never gated")
  rejects(function(c) cardOf(c, SPELL_1).starter, cardOf(c, SPELL_1).needsFamily = 1, 2 end,
    "a starter or kit card is never gated")
end)
