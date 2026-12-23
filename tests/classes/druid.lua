-- The Druid's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/druid.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Abil, Buff, Mods = Sim.World, Sim.Abil, Sim.Buff, Sim.Mods
local eq, check, own = T.eq, T.check, T.own

local SUB, BP = World.SUB, D.BP

-- Ids the tests read, from Content/Druid.lua.
local WRATH, FERAL_CHARGE, GRASP, GRASP_PULSE = 9001, 9002, 9003, 9004
local HURR_PULSE, EYE_SLOW, BERSERK_BITE, TRANQ_PULSE, TRANQ_SPROUT, TRANQ_ROOT = 9010, 9011, 9012, 9013, 9014,
  9015
local GROVE_TAUNT = 9016
local STARFIRE, STARFIRE_ECL, MOONFIRE, INSECT_SWARM, ROOTS = 9021, 9022, 9023, 9024, 9025
local SF_STUN, SUNFIRE, STARFALL_START, STAR, TYPHOON = 9026, 9027, 9028, 9029, 9030
local CLAW, BITE, SWIPE, ENTER_BEAR, KEEP_BEAR, CAT_SHIFT = 9041, 9042, 9043, 9044, 9045, 9046
local RAKE, RIP, POUNCE, LACERATE_APPLY, MAUL, PRIMAL_BITE, FUROR_SWIPE = 9047, 9048, 9049, 9050, 9051, 9052, 9053
local SHRED, BASH, FORM_HOLD = 9054, 9055, 9056
local TREE_SUMMON, BLOOM, TREANT_BITE, FON, THORNS_HIT = 9061, 9062, 9063, 9064, 9065
local REJUV_SEED, REJUV_BLOOM, WILD_GROWTH, SWIFTMEND, NS_ROOT = 9066, 9067, 9068, 9069, 9070
local LB_TICK, LB_BLOOM, EFFLO_START, EFFLO_PULSE, TREANT_HOLD = 9071, 9072, 9073, 9074, 9075
local MOONFIRE_DOT, IS_DOT, ROOTS_DOT, SUNFIRE_DOT = 9401, 9402, 9403, 9404
local RAKE_BLEED, RIP_BLEED, POUNCE_BLEED, LACERATE = 9405, 9406, 9407, 9408
local NG_BUFF, LUNAR_BUFF, STARFALL_BUFF, BEAR_FORM, SHIFT_LOCK = 9451, 9452, 9453, 9454, 9455
local EFFLO_BUFF, LB_BUFF, HURRICANE_BUFF, BERSERK_BUFF, TRANQ_BUFF, FORM = 9456, 9457, 9458, 9459, 9460, 9461
local COMBO, ECLIPSE, SWINGS, LIFEBLOOM = 9501, 9502, 9503, 9504
local W_GRASP = 9601
local P_TREANT, P_TREANT_FON, P_TREANT_ULT = 9701, 9702, 9703
local K_GRASP, K_TREANT, K_TREANT_FON, K_TREANT_ULT = 9802, 9803, 9804, 9805
-- Cards.
local C_WRATH, C_MOONKIN, C_CAT, C_TREE = 5176, 24858, 768, 439745
local C_MOONFIRE, C_IS, C_ROOTS, C_ECLIPSE, C_NG, C_IMP_SF = 9835, 24977, 9853, 408248, 16880, 16850
local C_GENESIS, C_VENGEANCE, C_OVERGROWTH, C_SUNFIRE, C_STARFALL = 1223081, 16909, 17245, 414684, 439748
local C_RAKE, C_RIP, C_POUNCE, C_LACERATE, C_FRENZIED, C_PRIMAL = 9904, 1079, 9827, 1235827, 22842,
  1238073
local C_REND, C_BLOOD_FRENZY, C_FUROR, C_SHRED, C_BASH = 1223246, 16958, 17056, 9830, 8983
local C_FON, C_THORNS, C_REJUV, C_WILD_GROWTH, C_SWIFTMEND = 467079, 467, 25299, 1238215, 18562
local C_NATURALIST, C_GIFT, C_LIVING_SPIRIT, C_EARTHMOTHER, C_NS = 17069, 17104, 1309631, 414673, 17116
local C_LIFEBLOOM, C_EFFLO = 408124, 417148
-- Class-local tags: Wrath, Starfire, the treants.
local WRATH_T, STARFIRE_T, TREANT_T = 4096, 8192, 67108864
-- Roster enemies (Content/Roster.lua), by index: the forager, the
-- hunter (a spear from 58), the banshee (a bolt from 50), Rattlegore (an
-- elite with Armor 100, no cast) and Aku'mai (the boss, a bolt from 58).
local SWARMER, HUNTER, CASTER, ELITE, BOSS = 1, 3, 9, 13, 17
-- What a form shuts out: the other families' casting cards.
local CASTING_CARDS = { C_MOONKIN, C_TREE, C_MOONFIRE, C_IS, C_ROOTS, C_NG, C_VENGEANCE, C_SUNFIRE, C_STARFALL,
  C_FON, C_REJUV, C_WILD_GROWTH, C_SWIFTMEND, C_LIFEBLOOM, C_EFFLO }

-- The Druid on a tower that does not fall, with mods for the tower and
-- one swarmer due at tick at plus 90000 (no wave starts before at).
local function set(at, mods)
  local c = T.deepCopy(ns.Content.sets.DRUID)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.tower.hp = 2000000
  c.tower.mods = mods
  c.waves = { { at = at, groups = { { enemy = c.enemies[SWARMER].kind, count = 1, every = 1, delay = 90000 } } } }
  return c
end
local NO_CRIT = { stat = D.M_CRIT, value = -10000 }
-- No crit and no wave.
ns.Content.sets.DRUID_AIM = set(100000, { NO_CRIT })
-- Every hit a sure crit.
ns.Content.sets.DRUID_SURE = set(100000, { { stat = D.M_CRIT, value = 10000 } })
-- The rules' own crit chance.
ns.Content.sets.DRUID_PLAIN = set(100000, {})
-- No crit, and a wave that starts at tick 30.
ns.Content.sets.DRUID_WAVE = set(30, { NO_CRIT })

-- The Druid with a tougher Feral tower, for the Feral feel gate
-- (options.feelSets) and the Feral runs that call Berserk: the tower has
-- 1750 health and Feral's card +100% health, a Feral tower of 3500 where
-- the shipped one has 1592. On the shipped tower the Feral picker's runs
-- end near wave 12, before the crowded waves the melee limits describe
-- and before a boss stands for Berserk; on this one they go on to wave 19
-- on average.
local function feelSet()
  local c = T.deepCopy(ns.Content.sets.DRUID)
  c.tower.hp = 1750
  for _, card in ipairs(c.cards) do
    if card.id == C_CAT then
      for _, m in ipairs(card.mods) do
        if m.stat == D.M_MAX_HP then m.value = 10000 end
      end
    end
  end
  return c
end
ns.Content.sets.DRUID_FEEL = feelSet()

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids) do n = n + 2 ^ (id - 1) end
  return n
end

-- A run of set (DRUID_AIM by default) with cards owned in order; the first
-- is the starter (Tree of Life, which has no modifier, when none is given).
local function run(cards, class, nodes, ult)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class or "DRUID_AIM", nodes = bits(nodes or {}),
    ult = ult or 0 })
  cards = cards or {}
  if #cards == 0 or w.spec.cards[w.spec.cardIndex[cards[1]]].starter == 0 then own(w, C_TREE) end
  for _, id in ipairs(cards) do own(w, id) end
  return w
end

-- Parks a still enemy of roster enemy e at dist arena units from the
-- tower, at angle a (0 by default), with health hp (1000000 by default).
local function park(w, e, dist, a, hp)
  local s = World.spawnEnemy(w, e, a or 0, dist * SUB)
  local ent = w.ent
  ent.speed[s] = 0
  ent.hp[s], ent.maxHp[s] = hp or 1000000, hp or 1000000
  w.grid.stale = true
  return s
end

-- Whether row r stands: its owner lives.
local function stands(w, r)
  local o = w.abl.owner[r]
  return w.abl.state[r] ~= 0 and w.ent.alive[o] and w.ent.id[o] == w.abl.ownerId[r]
end

-- The standing row of ability id, or 0.
local function rowOf(w, id)
  local a = w.spec.abilityIndex[id]
  for r = 1, w.abl.n do
    if w.abl.spec[r] == a and stands(w, r) then return r end
  end
  return 0
end

-- How many standing rows ability id has.
local function rows(w, id)
  local a, n = w.spec.abilityIndex[id], 0
  for r = 1, w.abl.n do
    if w.abl.spec[r] == a and stands(w, r) then n = n + 1 end
  end
  return n
end
local function counter(w, id) return w.ctr.value[w.spec.counterIndex[id]] end
local function setCounter(w, id, v) w.ctr.value[w.spec.counterIndex[id]] = v end
local function up(w, id) return Buff.up(w, w.spec.buffIndex[id]) end
local function give(w, id) Buff.apply(w, w.spec.buffIndex[id]) end

local function valid(w, id)
  local n = w.draft.n
  if n == 0 then w.draft.n = 1 end
  local ok = Sim.Draft.valid(w, w.spec.cardIndex[id], 0)
  w.draft.n = n
  return ok
end

-- The stacks of status id on slot s (1 for a status that does not stack),
-- 0 when it lacks it; then the ticks it has left.
local function statusOf(w, s, id)
  local base = (s - 1) * World.STATUS_SLOTS
  for k = base + 1, base + World.STATUS_SLOTS do
    local p = w.st.spec[k]
    if p > 0 and w.spec.statuses[p].id == id then
      local n = w.spec.statuses[p].stackCap > 1 and w.st.stacks[k] or 1
      return n, w.st.endAt[k] - w.tick
    end
  end
  return 0, 0
end

-- The value a tick of status id deals on slot s (a stack's), or 0.
local function statusValue(w, s, id)
  local base = (s - 1) * World.STATUS_SLOTS
  for k = base + 1, base + World.STATUS_SLOTS do
    local p = w.st.spec[k]
    if p > 0 and w.spec.statuses[p].id == id then return w.st.value[k] end
  end
  return 0
end

-- Raises card id to rank IV through its Rank cards.
local function rankFour(w, id)
  for r = 2, 4 do own(w, id, r) end
end

-- Parks a still enemy of roster enemy e at x, y arena units from the
-- tower.
local function parkAt(w, e, x, y, hp)
  local s = park(w, e, 0, 0, hp)
  w.ent.x[s], w.ent.y[s] = x * SUB, y * SUB
  w.grid.stale = true
  return s
end

-- Fires the row of ability id by hand, at slot tgt (0: its selector).
-- Returns whether it fired, its first target, and the hits that followed
-- (its own and its triggers'): by enemy slot, their damage; then their
-- count, their total and how many were crits.
local function fire(w, id, tgt)
  Sim.drainEvents(w, function() end)
  local fired, first = Abil.fireAt(w, rowOf(w, id), tgt or 0, BP, 0, 0)
  local byId, n, dmg, crits = {}, 0, 0, 0
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" and b ~= tower then
      byId[b] = (byId[b] or 0) + math.floor(v / 2)
      n, dmg, crits = n + 1, dmg + math.floor(v / 2), crits + v % 2
    end
  end)
  local on = {}
  for s = 1, w.ent.count do
    if w.ent.team[s] == World.TEAM_ENEMY and byId[w.ent.id[s]] then on[s] = byId[w.ent.id[s]] end
  end
  return fired, first, on, n, dmg, crits
end

-- Steps w ticks times (each(w) before every step, when given) and counts
-- by ability id: firings (shots and areas), hits, damage, the hits by
-- enemy id (key "on") and the top hit ("top"); by buff id the buffs
-- started ("buffs"); by kind the spawns ("spawns"); the tower's heals
-- ("healed"); the hits on the tower's allies ("allyHits") and by kind
-- the wards and pets that expired ("expired"); by ability the taunts
-- ("taunts"). Hits before any firing in a step are status ticks, under
-- "tick".
local function watch(w, ticks, each)
  local n = { fired = {}, hits = {}, dmg = {}, on = {}, top = {}, buffs = {}, spawns = {}, expired = {}, healed = 0,
    allyHits = 0, taunts = {} }
  local tower = w.ent.id[w.towerSlot]
  local allies = {}
  for _ = 1, ticks do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    if each then each(w) end
    local hp = w.ent.hp[w.towerSlot]
    for s = 1, w.ent.count do
      if w.ent.alive[s] and w.ent.team[s] == World.TEAM_KEEP then allies[w.ent.id[s]] = true end
    end
    Sim.step(w)
    if w.ent.hp[w.towerSlot] > hp then n.healed = n.healed + w.ent.hp[w.towerSlot] - hp end
    local last = "tick"
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local id
      if kind == "shot" then id = v end
      if kind == "area" then id = b end
      if kind == "buff" and b == 1 then n.buffs[a] = (n.buffs[a] or 0) + 1 end
      if kind == "spawn" then n.spawns[b] = (n.spawns[b] or 0) + 1 end
      if kind == "expire" then n.expired[b] = (n.expired[b] or 0) + 1 end
      if id then
        last = id
        n.fired[id] = (n.fired[id] or 0) + 1
      elseif kind == "taunt" then
        n.taunts[last] = (n.taunts[last] or 0) + 1
      elseif kind == "hit" and b ~= tower and allies[b] then
        n.allyHits = n.allyHits + 1
      elseif kind == "hit" and b ~= tower then
        local d = math.floor(v / 2)
        n.hits[last] = (n.hits[last] or 0) + 1
        n.dmg[last] = (n.dmg[last] or 0) + d
        if d > (n.top[last] or 0) then n.top[last] = d end
        n.on[last] = n.on[last] or {}
        n.on[last][b] = (n.on[last][b] or 0) + 1
      end
    end)
  end
  return n
end

-- Live allies of pet kind k.
local function petsOf(w, k)
  local n, ent = 0, w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.team[s] == World.TEAM_KEEP and ent.kind[s] == k then n = n + 1 end
  end
  return n
end
local function firstPet(w, k)
  local ent = w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.team[s] == World.TEAM_KEEP and ent.kind[s] == k then return s end
  end
  return 0
end

local U = 60
-- The forms' damage modifiers: Cat Form's on melee strikes and bleeds,
-- Moonkin Form's on spells.
local CAT, MOONKIN = 3000, 2000
-- What a hit of power bp deals at rank 1 against no Armor, before any
-- modifier; then with damage modifiers dmg (bp).
local function hit(power, dmg)
  local v = math.floor(U * power / BP)
  if dmg then v = math.floor(v * (BP + dmg) / BP) end
  return v
end

-- The ids the face and page tests read, in one table.
local I = {
  C_TREE = C_TREE, KEEP_BEAR = KEEP_BEAR, SHIFT_LOCK = SHIFT_LOCK, TREANT_BITE = TREANT_BITE,
  BASH = BASH, BERSERK_BITE = BERSERK_BITE, BERSERK_BUFF = BERSERK_BUFF, BITE = BITE, BLOOM = BLOOM, CLAW = CLAW,
  C_BASH = C_BASH, C_BLOOD_FRENZY = C_BLOOD_FRENZY, C_CAT = C_CAT, C_EARTHMOTHER = C_EARTHMOTHER,
  C_ECLIPSE = C_ECLIPSE, C_FRENZIED = C_FRENZIED, C_LACERATE = C_LACERATE, C_FUROR = C_FUROR, C_GENESIS = C_GENESIS, C_GIFT = C_GIFT,
  C_IMP_SF = C_IMP_SF, C_LIVING_SPIRIT = C_LIVING_SPIRIT, C_MOONKIN = C_MOONKIN, C_NATURALIST = C_NATURALIST,
  C_NS = C_NS, C_OVERGROWTH = C_OVERGROWTH, C_REJUV = C_REJUV, C_REND = C_REND, C_VENGEANCE = C_VENGEANCE,
  COMBO = COMBO, ECLIPSE = ECLIPSE, EFFLO_BUFF = EFFLO_BUFF, EFFLO_PULSE = EFFLO_PULSE, EFFLO_START = EFFLO_START,
  ENTER_BEAR = ENTER_BEAR, BEAR_FORM = BEAR_FORM, SWIPE = SWIPE, CAT_SHIFT = CAT_SHIFT,
  EYE_SLOW = EYE_SLOW, FERAL_CHARGE = FERAL_CHARGE, FON = FON, FUROR_SWIPE = FUROR_SWIPE, GRASP = GRASP,
  GRASP_PULSE = GRASP_PULSE, GROVE_TAUNT = GROVE_TAUNT, HURRICANE_BUFF = HURRICANE_BUFF, HURR_PULSE = HURR_PULSE,
  INSECT_SWARM = INSECT_SWARM, IS_DOT = IS_DOT, LACERATE = LACERATE, LB_BLOOM = LB_BLOOM, LB_TICK = LB_TICK,
  LIFEBLOOM = LIFEBLOOM, LUNAR_BUFF = LUNAR_BUFF, MAUL = MAUL, MOONFIRE = MOONFIRE, MOONFIRE_DOT = MOONFIRE_DOT,
  NG_BUFF = NG_BUFF, NS_ROOT = NS_ROOT, POUNCE = POUNCE, POUNCE_BLEED = POUNCE_BLEED, PRIMAL_BITE = PRIMAL_BITE,
  P_TREANT = P_TREANT, RAKE = RAKE, RAKE_BLEED = RAKE_BLEED, REJUV_BLOOM = REJUV_BLOOM, REJUV_SEED = REJUV_SEED,
  RIP = RIP, RIP_BLEED = RIP_BLEED, ROOTS = ROOTS, ROOTS_DOT = ROOTS_DOT, SF_STUN = SF_STUN, SHRED = SHRED, STAR = STAR,
  STARFALL_BUFF = STARFALL_BUFF, STARFALL_START = STARFALL_START, STARFIRE = STARFIRE, STARFIRE_ECL = STARFIRE_ECL,
  SUNFIRE = SUNFIRE, SUNFIRE_DOT = SUNFIRE_DOT, SWIFTMEND = SWIFTMEND, SWINGS = SWINGS, THORNS_HIT = THORNS_HIT,
  TRANQ_BUFF = TRANQ_BUFF, TRANQ_PULSE = TRANQ_PULSE, TRANQ_ROOT = TRANQ_ROOT, TRANQ_SPROUT = TRANQ_SPROUT,
  TREANT_HOLD = TREANT_HOLD, TREE_SUMMON = TREE_SUMMON, TYPHOON = TYPHOON, WILD_GROWTH = WILD_GROWTH, WRATH = WRATH, W_GRASP = W_GRASP,
}

local function find(list, id)
  for _, e in ipairs(list) do
    if e.id == id then return e end
  end
  error("no entry " .. id)
end

return {
  options = {
    -- The tough runs own every card, Feral included, so its hold keeps
    -- Wrath back: for 3 s of every 15 s the hold waits and the form's buff
    -- ends, and Wrath, Eclipse and its Starfire fire.
    step = function(w)
      local phase = w.tick % 300
      if phase >= 200 and phase < 260 then
        local r = rowOf(w, FORM_HOLD)
        if r > 0 then w.abl.acc[r] = 10 * BP end
        local b = w.spec.buffIndex[FORM]
        for k = 1, World.BUF_MAX do
          if w.buf.state[k] ~= 0 and w.buf.spec[k] == b and w.buf.endAt[k] > w.tick then w.buf.endAt[k] = w.tick end
        end
      end
    end,
    -- Feral fights in contact. Its alive mean, a count, is held to 22
    -- rather than the melee role's 25: 4 or more under its 20-seed reading
    -- on the tougher tower below (26.8), and under 99 in 100 draws of 8 of
    -- the first 100 seeds (the lowest 1 in 100 read 23.05 or less), so
    -- that a reshuffle of the gate's seeds does not cross it.
    -- Balance kills from range with Wrath and Starfire but clears its ring
    -- with Typhoon, so most of its kills fall within 28: its far-death
    -- limit sits under its measured share. Restoration's treants fight at
    -- the ring and its blooms reach out from them, which neither role's
    -- limits describe: it has no gate.
    feel = { [1] = { role = "ranged", farDeaths = 3 }, [2] = { role = "melee", aliveMean = 22 } },
    -- Feral's gate plays the tougher Feral tower above, so that its runs
    -- reach the waves its limits are about.
    feelSets = { [2] = "DRUID_FEEL" },
    -- Lunar Eclipse is a tree node's alone.
    untouched = {
      ["buff:9452"] = "only the Lunar Eclipse node gives it, and the tough runs have no tree",
    },
    -- Thorns answers hits on the tower and its treants (retaliation);
    -- Frenzied Regeneration heals the tower (defence).
    support = { C_THORNS, C_FRENZIED },
    families = { "balance", "feral", "restoration" },
    -- The balance gate's cross-family part (G6) is gated on Moonkin
    -- Form's wins alone, and read on the other forms' wins: a form is a
    -- family by construction. Cat Form casts nothing, so its wins hold no
    -- card of another family, and Tree of Life's wins come from its heals
    -- and treants.
    gate = { crossOn = { 1 } },
  },
  tests = {
    { "the kit: a leather tower of 1225 health, Wrath and Feral Charge, one form to start, six spell slots", function()
      local w = Sim.newRun({ seed = 7, keystone = 1, class = "DRUID" })
      eq(w.ent.maxHp[w.towerSlot], 1225, "health")
      eq(w.ent.armor[w.towerSlot], 30, "leather Armor")
      eq(ns.Content.sets.DRUID.tower.spellSlots, 6, "six spell slots")
      check(ns.Content.sets.DRUID.enemies == ns.Content.roster.enemies, "the roster's enemies")
      check(ns.Content.sets.DRUID.waves == ns.Content.roster.waves, "the roster's waves")
      local kit = ns.Content.sets.DRUID.tower.abilities
      eq(table.concat(kit, ","), table.concat({ WRATH, FERAL_CHARGE, ENTER_BEAR, KEEP_BEAR }, ","), "the kit's rows")
      w = run({ C_CAT })
      for _, id in ipairs({ WRATH, FERAL_CHARGE, CLAW, BITE, SWIPE, ENTER_BEAR, KEEP_BEAR, FORM_HOLD }) do
        eq(rows(w, id), 1, "row " .. id)
      end
      for _, id in ipairs({ STARFIRE, TREE_SUMMON, GRASP, MOONFIRE, TYPHOON }) do eq(rows(w, id), 0, "no row " .. id) end
      check(not valid(w, C_MOONKIN), "Feral shuts out Moonkin Form")
      check(not valid(w, C_TREE), "Feral shuts out Tree of Life")
      check(valid(w, C_RAKE), "Rake stays open")
      check(not valid(w, C_ECLIPSE) and not valid(w, C_IMP_SF), "Eclipse and Improved Starfire need Moonkin Form")
      for _, id in ipairs(CASTING_CARDS) do check(not valid(w, id), id .. ": Feral casts nothing") end
      check(valid(w, C_GENESIS) and valid(w, C_THORNS), "the other families' cards that cast nothing stay open")
      w = run({ C_MOONKIN })
      check(valid(w, C_MOONFIRE) and valid(w, C_RAKE), "Moonkin Form keeps the other families' cards open")
      for _, case in ipairs({ { C_MOONKIN, C_CAT, C_TREE }, { C_TREE, C_MOONKIN, C_CAT } }) do
        w = run({ case[1] })
        check(not valid(w, case[2]) and not valid(w, case[3]), case[1] .. " shuts out the other forms")
      end
    end },

    { "a form casts nothing: no Wrath in Cat or Bear Form, from the first enemy on, nor from a Wrath Rank card", function()
      for _, case in ipairs({ { far = 40 }, { far = 12 } }) do
        local w = run({ C_CAT }, "DRUID_WAVE")
        rankFour(w, C_WRATH)
        local n = watch(w, 25)
        eq(n.fired[FORM_HOLD] or 0, 0, case.far .. ": no enemy, no hold")
        park(w, SWARMER, case.far)
        n = watch(w, 200)
        eq(n.fired[WRATH] or 0, 0, case.far .. ": no Wrath in Cat Form")
        check(up(w, FORM), case.far .. ": the form held")
        eq(n.fired[FORM_HOLD] or 0, 1, case.far .. ": one hold, a single tower shot")
        if case.far == 12 then check((n.fired[CLAW] or 0) >= 8, "Claw on the bar: " .. (n.fired[CLAW] or 0)) end
        if case.far == 40 then eq(n.fired[CLAW] or 0, 0, "nothing in reach: nothing fires") end
      end
      local w = run({ C_CAT }, "DRUID_WAVE")
      for i = 1, 5 do park(w, SWARMER, 12, i * 10) end
      local n = watch(w, 200)
      check(up(w, BEAR_FORM), "Bear Form")
      eq(n.fired[WRATH] or 0, 0, "no Wrath in Bear Form")
      check((n.fired[SWIPE] or 0) >= 5, "Swipe on the bar")
      w = run({ C_CAT })
      park(w, SWARMER, 30)
      give(w, FORM)
      check(not fire(w, WRATH), "the hold stops Wrath fired by hand")
      for _, starter in ipairs({ C_MOONKIN, C_TREE }) do
        w = run({ starter }, "DRUID_WAVE")
        park(w, SWARMER, 40)
        n = watch(w, 100)
        check((n.fired[WRATH] or 0) >= 2, starter .. ": Wrath at range, beside Starfire's casts")
        eq(n.fired[FORM_HOLD] or 0, 0, starter .. ": no hold")
      end
    end },

    { "a whole Feral run at keystone 1: one form hold, no Wrath and no spell but an ultimate, Claw and Swipe", function()
      local spec = ns.Content.sets.DRUID
      local pick = T.Balance.makePicker("family2", { "balance", "feral", "restoration" })
      for _, seed in ipairs({ 1000 + 7919, 1000 + 7919 * 2 }) do
        local w = Sim.newRun({ seed = seed, keystone = 1, class = "DRUID" })
        local state = { r = 1 + seed % 2147483646 }
        local tower = w.ent.id[w.towerSlot]
        local n, spells, catTicks, bearTicks = {}, {}, 0, 0
        while w.status == "running" and w.tick < T.Balance.LIMIT do
          if w.draft.open == 1 then Sim.queueInput(w, "pick", pick(w, state)) end
          Sim.step(w)
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            local id = (kind == "shot" and v) or (kind == "area" and b) or nil
            if id and id > 0 and a == tower then
              n[id] = (n[id] or 0) + 1
              local as = w.spec.abilities[w.spec.abilityIndex[id]]
              local spell = as.tags % (2 * D.TAG_SPELL) >= D.TAG_SPELL
              local ult = as.tags % (2 * D.TAG_ULT) >= D.TAG_ULT
              if spell and not ult then spells[#spells + 1] = id end
            end
          end)
          if up(w, BEAR_FORM) then bearTicks = bearTicks + 1 elseif up(w, FORM) then catTicks = catTicks + 1 end
        end
        check(w.card.picks[w.spec.cardIndex[C_CAT]] > 0, seed .. ": the family picker takes Feral")
        check(catTicks + bearTicks > 1000, seed .. ": a form for the run: " .. catTicks .. " Cat, " .. bearTicks .. " Bear")
        eq(n[FORM_HOLD] or 0, 1, seed .. ": the form's hold, once a run")
        eq(n[WRATH] or 0, 0, seed .. ": no Wrath")
        eq(#spells, 0, seed .. ": no spell but an ultimate: " .. table.concat(spells, ","))
        check((n[CLAW] or 0) >= 20, seed .. ": Claw " .. (n[CLAW] or 0))
        check((n[SWIPE] or 0) >= 20, seed .. ": Swipe " .. (n[SWIPE] or 0))
        check(catTicks > 0 and bearTicks > 0, seed .. ": both forms")
      end
      eq(find(spec.buffs, FORM).duration, 1000000, "the form's hold lasts the run")
    end },

    { "Bear Form's shift and hold: kit rows named Bear Form, the hold every 1.5 s as the form is due to end", function()
      local spec = ns.Content.sets.DRUID
      for _, id in ipairs({ ENTER_BEAR, KEEP_BEAR }) do
        eq(ns.Content.towerAbility.DRUID[id], 132276, id .. ": Bear Form's icon")
        eq(T.localeKeys()["ABILITY_DRUID_" .. id].text, "Bear Form", id .. ": named Bear Form")
      end
      local w = run({ C_MOONKIN }, "DRUID_WAVE")
      for i = 1, 6 do park(w, SWARMER, 12, i * 10) end
      local n = watch(w, 100)
      eq(n.fired[ENTER_BEAR] or 0, 0, "Moonkin Form never shifts")
      w = run({ C_CAT }, "DRUID_WAVE")
      for i = 1, 6 do park(w, SWARMER, 12, i * 10) end
      watch(w, 20)
      check(up(w, BEAR_FORM), "Bear Form")
      local tower = w.ent.id[w.towerSlot]
      local holds, castLook, swipes = 0, 0, 0
      local gap, last = {}, nil
      for t = 1, 300 do
        Sim.step(w)
        local lastId
        Sim.drainEvents(w, function(kind, a, b, x, y, v)
          local id = (kind == "shot" and v) or (kind == "area" and b) or nil
          if id and id > 0 and a == tower then lastId = id end
          if id == KEEP_BEAR and a == tower then
            holds = holds + 1
            if last then gap[#gap + 1] = t - last end
            last = t
          end
          if id == SWIPE then swipes = swipes + 1 end
        end)
        if lastId then
          local as = w.spec.abilities[w.spec.abilityIndex[lastId]]
          if as.tags % (2 * D.TAG_MELEE) < D.TAG_MELEE then castLook = castLook + 1 end
        end
        check(up(w, BEAR_FORM), "held at tick " .. t)
      end
      eq(holds, 10, "a hold every 1.5 s")
      for _, g in ipairs(gap) do eq(g, 30, "1.5 s apart") end
      check(swipes >= 9, "Swipes " .. swipes)
      -- The model plays a cast for a shot of no melee tag: the hold's own
      -- shot alone, once each 1.5 s.
      check(castLook <= holds, "a cast look at most once a hold: " .. castLook)
      local keep = find(spec.abilities, KEEP_BEAR)
      eq(keep.buffLeft, 10, "the hold waits until the form is 0.5 s from its end")
      eq(find(spec.buffs, BEAR_FORM).duration, 40, "Bear Form's 2 s")
      w = run({ C_CAT })
      local slots = {}
      for i = 1, 4 do slots[i] = park(w, SWARMER, 12, i * 10) end
      watch(w, 11)
      check(up(w, BEAR_FORM), "Bear Form for four within 16")
      w.ent.alive[slots[4]], w.ent.hp[slots[4]] = false, 0
      local spots = { { 15, 0 }, { 0, 15 }, { -15, 0 } }
      for i = 1, 3 do w.ent.x[slots[i]], w.ent.y[slots[i]] = spots[i][1] * SUB, spots[i][2] * SUB end
      w.grid.stale = true
      watch(w, 200)
      check(up(w, BEAR_FORM), "held for three at 15: the hold counts within 16")
    end },

    { "Feral is the family's card: its name, its Rank cards', its note's Bite, Swipe and Maul", function()
      local keys, L = T.localeKeys()
      local spec = Sim.compile(ns.Content.sets.DRUID)
      local cat = spec.cards[spec.cardIndex[C_CAT]]
      eq(L.CARD_768, "Feral", "the starter's name")
      eq(rawget(L, "CARD_768_TIP"), nil, "no tip: the name shortens nothing")
      eq(cat.starter, 1, "the Feral starter")
      eq(cat.icon, 132115, "Cat Form's icon")
      check(cat.maxRank > 1, "Rank cards")
      eq(L.RANK_FACE_FMT:format(L.CARD_768, "IV"), "+1 rank: Feral IV", "its Rank card names Feral")
      check(L.CARD_768_NOTE:find("^Bite ") and L.CARD_768_NOTE:find("; Bear: ", 1, true)
        and L.CARD_768_NOTE:find(", Maul$"), "Cat Form's Bite, Bear Form's Swipe and Maul")
      for key, v in pairs(keys) do
        if v.file == "Locales/enUS_Druid.lua" and key:match("^CARD_%d+$") then
          check(v.text ~= "Cat Form" and v.text ~= "Bear Form", key .. ": no card is named after a form Feral takes")
        end
      end
      -- The tower's badge and its model still show the form itself.
      local states = ns.Content.towerState.DRUID
      eq(states[1].buff, BEAR_FORM, "Bear Form's badge first")
      eq(states[1].icon, 132276, "Bear Form's icon")
      eq(states[2].card, C_CAT, "then the cat while Feral is owned")
      eq(states[2].icon, 132115, "Cat Form's icon")
    end },

    { "the ability rows: each Feral strike and the shift back read their own names, every other Feral spell its card's", function()
      local _, L = T.localeKeys()
      local c = T.client()
      local lns = { Sim = Sim, Content = ns.Content }
      c.load("UI/Labels.lua", lns)
      local spec = Sim.compile(ns.Content.sets.DRUID)
      local want = {
        [CLAW] = "Claw", [BITE] = "Ferocious Bite", [SWIPE] = "Swipe", [CAT_SHIFT] = "Cat Form",
        [FORM_HOLD] = "Cat Form", [ENTER_BEAR] = "Bear Form", [KEEP_BEAR] = "Bear Form",
        [FERAL_CHARGE] = "Feral Charge", [RAKE] = "Rake", [RIP] = "Rip", [POUNCE] = "Pounce",
        [LACERATE_APPLY] = "Lacerate", [MAUL] = "Maul", [PRIMAL_BITE] = "Primal Bite", [FUROR_SWIPE] = "Furor",
        [SHRED] = "Shred", [BASH] = "Bash", [BERSERK_BITE] = "Berserk",
      }
      local icon = {
        [CLAW] = 132140, [BITE] = 132127, [SWIPE] = 134296, [CAT_SHIFT] = 132115, [FORM_HOLD] = 132115,
        [ENTER_BEAR] = 132276, [KEEP_BEAR] = 132276, [FERAL_CHARGE] = 132183, [RAKE] = 132122, [RIP] = 132152,
        [POUNCE] = 132142, [LACERATE_APPLY] = 132131, [MAUL] = 132136, [PRIMAL_BITE] = 132278, [FUROR_SWIPE] = 135881,
        [SHRED] = 136231, [BASH] = 132114, [BERSERK_BITE] = 236149,
      }
      for id, name in pairs(want) do
        local key, file = lns.Labels.describe(spec, "DRUID", id)
        eq(key and rawget(L, key), name, id .. "'s row")
        eq(file, icon[id], id .. "'s icon")
      end
      -- Whole Feral runs with Berserk, called once a boss stands, seed
      -- after seed from i = 4 until three runs have called it, on the
      -- tougher Feral tower (DRUID_FEEL), whose runs reach the bosses:
      -- every row the tower shows reads as above, Berserk's bites read
      -- Berserk, and no row reads the starter's name, Feral.
      local ULT_BERSERK = 9006
      local pick = T.Balance.makePicker("family2", { "balance", "feral", "restoration" })
      local shown, byId = {}, {}
      local called, played = 0, {}
      for i = 4, 16 do
        if called == 3 then break end
        local seed = 1000 + 7919 * i
        local w = Sim.newRun({ seed = seed, keystone = 1, class = "DRUID_FEEL", nodes = bits({ 6 }), ult = 6 })
        local state = { r = 1 + seed % 2147483646 }
        local tower = w.ent.id[w.towerSlot]
        local ult = false
        while w.status == "running" and w.tick < T.Balance.LIMIT do
          if w.draft.open == 1 then
            Sim.queueInput(w, "pick", pick(w, state))
          elseif not ult and w.cache.bossN > 0 then
            ult = Sim.queueInput(w, "ult")
          end
          Sim.step(w)
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            local id = ((kind == "shot" or kind == "interrupt") and v) or (kind == "area" and b) or nil
            if id and id > 0 and a == tower then
              local key = lns.Labels.describe(w.spec, "DRUID", id)
              if key then
                shown[L[key]] = (shown[L[key]] or 0) + 1
                byId[id] = L[key]
              end
            end
          end)
        end
        if ult then called = called + 1 end
        played[#played + 1] = ("i %d %s on wave %d%s"):format(i, w.status, w.wave, ult and ", Berserk called" or "")
      end
      io.write("     " .. table.concat(played, "; ") .. "\n")
      eq(called, 3, "three runs call Berserk (" .. table.concat(played, "; ") .. ")")
      check((shown.Claw or 0) >= 150, "Claw: " .. tostring(shown.Claw))
      for _, name in ipairs({ "Ferocious Bite", "Swipe", "Cat Form", "Bear Form" }) do
        check((shown[name] or 0) > 0, name .. " shows")
      end
      eq(shown.Feral, nil, "no row reads Feral")
      want[ULT_BERSERK] = "Berserk"
      for id, name in pairs(byId) do eq(name, want[id], id .. "'s row in a run") end
      for _, id in ipairs({ CLAW, BITE, SWIPE, CAT_SHIFT, FORM_HOLD }) do check(byId[id], id .. " fires in a run") end
      eq(byId[BERSERK_BITE], "Berserk", "Berserk's bites in a run")
      eq(byId[ULT_BERSERK], "Berserk", "Berserk's call in a run")
    end },

    { "the ability rows: every Druid ability reads as pinned, its name and icon, the pets' and the thicket's none", function()
      local _, L = T.localeKeys()
      local c = T.client()
      local lns = { Sim = Sim, Content = ns.Content }
      c.load("UI/Labels.lua", lns)
      -- Every row a Druid ability can show: its name and icon. The
      -- starters' strikes and forms read their own; the rest the card,
      -- tree node or placeable that lists them. Wrath (the base attack),
      -- the thicket's pulse and the treants' swings make no row.
      local HURRICANE, ULT_BERSERK, TRANQUILITY = 9005, 9006, 9007
      local want = {
        [FERAL_CHARGE] = { "Feral Charge", 132183 }, [GRASP] = { "Nature's Grasp", 136063 },
        [HURRICANE] = { "Hurricane", 136018 }, [HURR_PULSE] = { "Hurricane", 136018 },
        [ULT_BERSERK] = { "Berserk", 236149 }, [BERSERK_BITE] = { "Berserk", 236149 },
        [TRANQUILITY] = { "Tranquility", 136107 }, [TRANQ_PULSE] = { "Tranquility", 136107 },
        [TRANQ_SPROUT] = { "Tranquility", 136107 }, [TRANQ_ROOT] = { "Improved Tranquility", 136107 },
        [EYE_SLOW] = { "Eye of the Storm", 136022 }, [GROVE_TAUNT] = { "Grove Guardians", 132129 },
        [STARFIRE] = { "Starfire", 135753 }, [STARFIRE_ECL] = { "Eclipse Starfire", 135753 },
        [MOONFIRE] = { "Moonfire", 136096 }, [INSECT_SWARM] = { "Insect Swarm", 136045 },
        [ROOTS] = { "Entangling Roots", 136100 }, [SF_STUN] = { "Improved Starfire", 135753 },
        [SUNFIRE] = { "Sunfire", 236216 }, [STARFALL_START] = { "Starfall", 236168 }, [STAR] = { "Starfall", 236168 },
        [TYPHOON] = { "Typhoon", 236170 },
        [CLAW] = { "Claw", 132140 }, [BITE] = { "Ferocious Bite", 132127 }, [SWIPE] = { "Swipe", 134296 },
        [ENTER_BEAR] = { "Bear Form", 132276 }, [KEEP_BEAR] = { "Bear Form", 132276 },
        [CAT_SHIFT] = { "Cat Form", 132115 }, [FORM_HOLD] = { "Cat Form", 132115 },
        [RAKE] = { "Rake", 132122 }, [RIP] = { "Rip", 132152 }, [POUNCE] = { "Pounce", 132142 },
        [LACERATE_APPLY] = { "Lacerate", 132131 }, [MAUL] = { "Maul", 132136 },
        [PRIMAL_BITE] = { "Primal Bite", 132278 }, [FUROR_SWIPE] = { "Furor", 135881 },
        [SHRED] = { "Shred", 136231 }, [BASH] = { "Bash", 132114 },
        [TREE_SUMMON] = { "Tree of Life", 132145 }, [BLOOM] = { "Tree of Life", 132145 },
        [FON] = { "Force of Nature", 132129 }, [THORNS_HIT] = { "Thorns", 136104 },
        [REJUV_SEED] = { "Rejuvenation", 136081 }, [REJUV_BLOOM] = { "Rejuvenation", 136081 },
        [WILD_GROWTH] = { "Wild Growth", 236153 }, [SWIFTMEND] = { "Swiftmend", 134914 },
        [NS_ROOT] = { "Nature's Swiftness", 136076 }, [LB_TICK] = { "Lifebloom", 134206 },
        [LB_BLOOM] = { "Lifebloom", 134206 }, [EFFLO_START] = { "Efflorescence", 134222 },
        [EFFLO_PULSE] = { "Efflorescence", 134222 },
      }
      local none = { [WRATH] = true, [GRASP_PULSE] = true, [TREANT_BITE] = true, [TREANT_HOLD] = true }
      local spec = Sim.compile(ns.Content.sets.DRUID)
      for a = 1, spec.abilityN do
        local id = spec.abilities[a].id
        local key, icon = lns.Labels.describe(spec, "DRUID", id)
        local v = want[id]
        check(v or none[id], id .. " is pinned")
        eq(key and rawget(L, key), v and v[1], id .. "'s row")
        eq(icon, v and v[2], id .. "'s icon")
      end
      eq(spec.abilityN, 55, "every Druid ability")
    end },

    { "the ability rows: Moonkin Form's spells read their own names, Tree of Life's summon and bloom its own", function()
      local _, L = T.localeKeys()
      local c = T.client()
      local lns = { Sim = Sim, Content = ns.Content }
      c.load("UI/Labels.lua", lns)
      local spec = Sim.compile(ns.Content.sets.DRUID)
      local want = {
        [STARFIRE] = { "Starfire", 135753 }, [STARFIRE_ECL] = { "Eclipse Starfire", 135753 },
        [TYPHOON] = { "Typhoon", 236170 }, [SF_STUN] = { "Improved Starfire", 135753 },
        [TREE_SUMMON] = { "Tree of Life", 132145 }, [BLOOM] = { "Tree of Life", 132145 },
      }
      for id, v in pairs(want) do
        local key, file = lns.Labels.describe(spec, "DRUID", id)
        eq(key and rawget(L, key), v[1], id .. "'s row")
        eq(file, v[2], id .. "'s icon")
      end
      -- A Moonkin Form run with Eclipse: the tower's rows read the three
      -- spells, and none the starter's name.
      local w = run({ C_MOONKIN, C_ECLIPSE })
      for k = 1, 6 do park(w, SWARMER, 14, k * 10) end
      park(w, ELITE, 40, 30)
      local tower, shown = w.ent.id[w.towerSlot], {}
      for _ = 1, 600 do
        Sim.step(w)
        Sim.drainEvents(w, function(kind, a, b, x, y, v)
          local id = ((kind == "shot" or kind == "interrupt") and v) or (kind == "area" and b) or nil
          if id and id > 0 and a == tower then
            local key = lns.Labels.describe(w.spec, "DRUID", id)
            if key then shown[L[key]] = true end
          end
        end)
      end
      for _, name in ipairs({ "Starfire", "Eclipse Starfire", "Typhoon" }) do check(shown[name], name .. " shows") end
      eq(shown["Moonkin Form"], nil, "no row reads Moonkin Form")
    end },

    { "the base attack per family: Wrath for Balance and Restoration, Claw for Feral, Swipe in Bear Form", function()
      local BASE = { [C_MOONKIN] = WRATH, [C_TREE] = WRATH, [C_CAT] = CLAW }
      for _, starter in ipairs({ C_MOONKIN, C_CAT, C_TREE }) do
        local w = run({ starter }, "DRUID_WAVE")
        local s = park(w, SWARMER, 15)
        local n = watch(w, 100)
        local base = BASE[starter]
        check((n.fired[base] or 0) >= 2, starter .. ": its base attack " .. base .. " fires: " .. (n.fired[base] or 0))
        for _, other in ipairs({ WRATH, CLAW }) do
          if other ~= base then eq(n.fired[other] or 0, 0, starter .. ": no " .. other) end
        end
        check((n.on[base] or {})[w.ent.id[s]], starter .. ": on the enemy in reach")
      end
      local spec = ns.Content.sets.DRUID
      local function row(id)
        for _, a in ipairs(spec.abilities) do if a.id == id then return a end end
      end
      eq(row(WRATH).range, 60, "Wrath reaches 60")
      check(row(WRATH).tags % (2 * D.TAG_SPELL) >= D.TAG_SPELL, "Wrath a spell")
      eq(row(CLAW).range, 20, "Claw reaches 20")
      check(row(CLAW).tags % (2 * D.TAG_MELEE) >= D.TAG_MELEE, "Claw MELEE")
      eq(row(CLAW).rankOf, WRATH, "Claw at Wrath's rank")
      eq(row(SWIPE).radius, 16, "Swipe within 16")
      check(row(SWIPE).tags % (2 * D.TAG_MELEE) >= D.TAG_MELEE, "Swipe MELEE")
      -- The Claw shot drives the model's strike: a "shot" event of the
      -- tower's with Claw's id.
      local w = run({ C_CAT }, "DRUID_WAVE")
      park(w, SWARMER, 12)
      local shots = 0
      for _ = 1, 40 do
        Sim.step(w)
        Sim.drainEvents(w, function(kind, a, b, x, y, v)
          if kind == "shot" and a == w.ent.id[w.towerSlot] and v == CLAW then shots = shots + 1 end
        end)
      end
      check(shots >= 1, "a Claw shot from the tower")
    end },

    { "every MELEE-tagged attack reaches 28 or less, Pounce's leap aside", function()
      local LEAPS = { [POUNCE] = true }
      local spec = ns.Content.sets.DRUID
      local melee = 0
      for _, a in ipairs(spec.abilities) do
        if (a.tags or 0) % (2 * D.TAG_MELEE) >= D.TAG_MELEE and (a.act == D.ACT_STRIKE or a.act == D.ACT_AREA) then
          melee = melee + 1
          local reach = a.act == D.ACT_STRIKE and a.range or a.radius
          if LEAPS[a.id] then
            check((a.minRange or 0) >= 25, a.id .. ": a leap, at 25 or more")
          else
            check(reach and reach <= 28, a.id .. ": MELEE reaches " .. tostring(reach))
          end
        end
      end
      check(melee >= 12, "the MELEE attacks: " .. melee)
    end },

    { "Wrath: 100% every second at the nearest within 60", function()
      local w = run()
      local near = park(w, SWARMER, 40)
      park(w, SWARMER, 55, 2, 2000000)
      local fired, first, on = fire(w, WRATH)
      check(fired and first == near, "the nearest, not the healthiest")
      eq(on[near], hit(10000), "100%")
      w = run()
      park(w, SWARMER, 62)
      local n = watch(w, 100)
      eq(n.fired[WRATH] or 0, 0, "nothing past 60")
      w = run()
      park(w, SWARMER, 40)
      n = watch(w, 100)
      check((n.fired[WRATH] or 0) >= 5 and (n.fired[WRATH] or 0) <= 6, "once a second: " .. (n.fired[WRATH] or 0))
    end },

    { "Feral Charge: the casting enemy within 60, its cast stopped, locked 3 s and rooted 4 s", function()
      local w = run()
      local s = park(w, CASTER, 58)
      check(not fire(w, FERAL_CHARGE), "no cast, no charge")
      w.ent.castEnd[s] = w.tick + 30
      local fired, first, on = fire(w, FERAL_CHARGE)
      check(fired and first == s, "at the caster")
      eq(on[s], hit(7500), "75%")
      eq(w.ent.castEnd[s], 0, "the cast stopped")
      local lock = w.ent.lockUntil[s] - w.tick
      check(lock >= 60 and lock <= 61, "locked " .. lock)
      local root = w.ent.rootUntil[s] - w.tick
      check(root >= 80 and root <= 81, "rooted " .. root)
      -- What holds the caster is its cast cooldown, started over, which
      -- outlasts the lockout on every roster caster.
      eq(w.ent.castCd[s], w.spec.enemies[w.ent.spec[s]].castEvery, "its cast cooldown started over")
      for _, e in ipairs(ns.Content.sets.DRUID.enemies) do
        if (e.castKind or 0) ~= 0 then check(e.castEvery > lock, "kind " .. e.kind .. ": its cast cooldown is longer") end
      end
    end },

    { "Moonkin Form: +30 Armor, +20% spells, +5% spell crit, and Starfire's 200% at the biggest enemy every 5 s", function()
      local w = run({ C_MOONKIN })
      Sim.step(w)
      eq(w.ent.armor[w.towerSlot], 60, "30 more Armor")
      eq(Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.ARCANE), 500 - 10000, "+5% spell crit")
      eq(Mods.sum(w, D.M_CRIT, D.TAG_MELEE, D.PHYSICAL), -10000, "no melee crit")
      local near = park(w, SWARMER, 20)
      local big = park(w, ELITE, 50, 2)
      w.ent.armor[big] = 0
      local fired, first, on = fire(w, STARFIRE)
      check(fired and first == big, "the elite first")
      eq(on[big], hit(20000, MOONKIN), "200%, +20%")
      fired, first, on = fire(w, WRATH)
      eq(on[near], hit(10000, MOONKIN), "Wrath +20%")
      eq(w.spec.abilities[w.spec.abilityIndex[STARFIRE]].cd, 100, "every 5 s")
      w = run({ C_MOONKIN })
      park(w, SWARMER, 40)
      local n = watch(w, 200)
      eq(n.fired[STARFIRE], 2, "twice in 10 s")
      eq(n.fired[STARFIRE_ECL] or 0, 0, "no Eclipse charge without Eclipse")
      -- Moonkin Form's own casts start low and climb steeply with their
      -- Rank cards: 75% a rank for Starfire, 65% for Typhoon.
      w = run({ C_MOONKIN, C_ECLIPSE })
      rankFour(w, C_MOONKIN)
      local s4 = park(w, SWARMER, 15)
      w.ent.armor[s4] = 0
      local function four(power, rankBp)
        return math.floor(math.floor(hit(power) * (BP + 3 * rankBp) / BP) * (BP + MOONKIN) / BP)
      end
      fired, first, on = fire(w, STARFIRE)
      eq(on[s4], four(20000, 7500), "Starfire IV: 650%")
      setCounter(w, ECLIPSE, 1)
      fired, first, on = fire(w, STARFIRE_ECL)
      eq(on[s4], four(24000, 7500), "Eclipse Starfire IV: 780%")
      fired, first, on = fire(w, TYPHOON)
      eq(on[s4], four(7000, 6500), "Typhoon IV: 206%")
    end },

    { "the cast bar: Starfire holds Wrath for 2 s, an Eclipse Starfire for 1.25 s", function()
      for _, case in ipairs({ { id = STARFIRE, busy = 40 }, { id = STARFIRE_ECL, busy = 25 } }) do
        local w = run({ C_MOONKIN, C_ECLIPSE })
        park(w, SWARMER, 40)
        if case.id == STARFIRE_ECL then
          setCounter(w, ECLIPSE, 1)
          w.abl.acc[rowOf(w, STARFIRE)] = 1000 * BP
        end
        local at
        for t = 1, 200 do
          local n = watch(w, 1)
          if (n.fired[case.id] or 0) > 0 and not at then at = t end
          if at and t > at and (n.fired[WRATH] or 0) > 0 then
            eq(t - at, case.busy, case.id .. ": Wrath waits")
            break
          end
        end
        check(at, case.id .. " fired")
      end
    end },

    { "Eclipse: each Wrath that lands stores a charge, 4 at most; a charge makes the next Starfire 240%", function()
      local w = run({ C_MOONKIN, C_ECLIPSE })
      local s = park(w, SWARMER, 30)
      for _ = 1, 6 do fire(w, WRATH) end
      eq(counter(w, ECLIPSE), 4, "4 at most")
      local fired, first, on = fire(w, STARFIRE_ECL)
      check(fired, "a charged Starfire")
      eq(on[s], hit(24000, MOONKIN), "240%")
      eq(counter(w, ECLIPSE), 3, "one charge spent")
      w.ent.alive[s], w.ent.hp[s] = false, 0
      w.grid.stale = true
      watch(w, 290)
      eq(counter(w, ECLIPSE), 3, "kept 14.5 s after the last Wrath")
      watch(w, 20)
      eq(counter(w, ECLIPSE), 0, "all lost after 15 s")
      w = run({ C_MOONKIN })
      park(w, SWARMER, 30)
      fire(w, WRATH)
      eq(counter(w, ECLIPSE), 0, "no charge without Eclipse")
    end },

    { "Moonfire and Insect Swarm: the hit and the burn on the biggest enemy and the 4 nearest it", function()
      local w = run({ C_MOONKIN, C_MOONFIRE, C_IS })
      local big = park(w, ELITE, 40)
      w.ent.armor[big] = 0
      local others = {}
      for i, d in ipairs({ 1, 3, 6, 11, 12 }) do others[i] = park(w, SWARMER, 40 + d, 0) end
      local fired, first, on, n = fire(w, MOONFIRE)
      check(fired and first == big, "the elite")
      eq(n, 5, "the elite and 4 more")
      eq(on[big], hit(10000, MOONKIN), "100%")
      eq(statusOf(w, big, MOONFIRE_DOT), 1, "burning")
      eq(statusOf(w, others[4], MOONFIRE_DOT), 1, "11 from it burning")
      eq(statusOf(w, others[5], MOONFIRE_DOT), 0, "the farthest spared")
      fired, first, on, n = fire(w, INSECT_SWARM)
      eq(n, 0, "Insect Swarm's hit is its swarm alone")
      eq(statusOf(w, others[1], IS_DOT), 1, "swarmed")
      eq(statusOf(w, others[4], IS_DOT), 1, "11 from it swarmed")
      eq(statusOf(w, others[5], IS_DOT), 0, "4 at most around it")
      local sp = w.spec.statuses[w.spec.statusIndex[IS_DOT]]
      eq(sp.weakenBp, 1000, "its carrier hits 10% softer")
      w = run({ C_MOONKIN, C_MOONFIRE })
      big = park(w, ELITE, 40)
      local inside, outside = park(w, SWARMER, 51.5), park(w, SWARMER, 53)
      fired, first, on, n = fire(w, MOONFIRE)
      eq(n, 2, "12 from the target, not 13")
      check(on[inside] and not on[outside], "the splash ends at 12")
      w = run({ C_MOONKIN, C_IS })
      big = park(w, ELITE, 40)
      inside, outside = park(w, SWARMER, 51.5), park(w, SWARMER, 53)
      fire(w, INSECT_SWARM)
      eq(statusOf(w, inside, IS_DOT), 1, "Insect Swarm 12 from the target")
      eq(statusOf(w, outside, IS_DOT), 0, "Insect Swarm's splash ends at 12")
    end },

    { "Entangling Roots: a 15 s root on the nearest enemy still walking in, 20 or more out", function()
      local w = run({ C_MOONKIN, C_ROOTS })
      local close = park(w, SWARMER, 15)
      w.ent.speed[close] = 160
      local far = park(w, SWARMER, 45, 2)
      w.ent.speed[far] = 160
      local fired, first = fire(w, ROOTS)
      check(fired and first == far, "the walker, not the one within 20")
      local _, left = statusOf(w, far, ROOTS_DOT)
      eq(left, 300, "15 s of damage")
      check(w.ent.rootUntil[far] - w.tick >= 300, "rooted 15 s")
      eq(w.ent.rootUntil[close], 0, "the one within 20 stays free")
      w = run({ C_MOONKIN, C_ROOTS })
      local boss = park(w, BOSS, 35)
      local held = park(w, SWARMER, 38, 2)
      local still = park(w, SWARMER, 40, 3)
      local free = park(w, HUNTER, 50, 4)
      for _, e in ipairs({ boss, held, free }) do w.ent.speed[e] = 160 end
      w.ent.rootUntil[held] = w.tick + 100
      fired, first = fire(w, ROOTS)
      eq(first, free, "a walker a root takes on: not the boss, not one already rooted, not one standing still")
      w = run({ C_MOONKIN, C_ROOTS })
      boss = park(w, BOSS, 30)
      w.ent.speed[boss] = 160
      park(w, SWARMER, 40, 2, 5000000)
      fired, first = fire(w, ROOTS)
      eq(first, boss, "no walker a root takes on: the nearest 20 or more out, not the healthiest, for its damage")
    end },

    { "Overgrowth: Roots three times as often, doubled; Genesis +25% periodic; Vengeance +50% crit damage", function()
      local w = run({ C_MOONKIN, C_ROOTS, C_OVERGROWTH })
      local r = rowOf(w, ROOTS)
      eq(Mods.sum(w, D.M_HASTE, w.spec.abilities[w.abl.spec[r]].tags, D.NATURE), 20000, "+200% speed")
      eq(Mods.sum(w, D.M_DAMAGE, w.spec.abilities[w.abl.spec[r]].tags, D.NATURE), 12000, "+100%, +20% from the form")
      for _, case in ipairs({ { cards = { C_ROOTS }, tick = hit(4500) }, { cards = { C_ROOTS, C_OVERGROWTH }, tick = 2 * hit(4500) } }) do
        w = run(case.cards)
        local s = park(w, SWARMER, 40)
        w.ent.speed[s] = 160
        fire(w, ROOTS)
        eq(statusValue(w, s, ROOTS_DOT), case.tick, #case.cards .. " cards: the root's tick")
      end
      w = run({ C_MOONKIN, C_GENESIS, C_VENGEANCE })
      eq(Mods.sum(w, D.M_DAMAGE, D.TAG_PERIODIC, D.ARCANE), 2500, "+25% periodic")
      eq(Mods.sum(w, D.M_CRIT_MULT, D.TAG_SPELL, D.ARCANE), 5000, "+50% spell crit damage")
    end },

    { "Nature's Grace: a spell crit makes the next 3 s of casts 20% faster; Improved Starfire stuns", function()
      local w = run({ C_MOONKIN, C_NG, C_IMP_SF }, "DRUID_SURE")
      local s = park(w, SWARMER, 30)
      w.abl.state[rowOf(w, WRATH)] = World.ABL_ACTIVE
      local ty = run({ C_MOONKIN, C_NG }, "DRUID_SURE")
      park(ty, SWARMER, 15)
      check(fire(ty, TYPHOON), "a Typhoon crit")
      check(not up(ty, NG_BUFF), "Typhoon is no cast")
      fire(w, WRATH)
      check(up(w, NG_BUFF), "a Wrath crit")
      local sp = w.spec.buffs[w.spec.buffIndex[NG_BUFF]]
      eq(sp.duration, 60, "3 s")
      local mf = run({ C_MOONKIN, C_NG, C_MOONFIRE }, "DRUID_SURE")
      park(mf, SWARMER, 30)
      fire(mf, MOONFIRE)
      check(up(mf, NG_BUFF), "a Moonfire crit")
      local spec = mf.spec.abilities[mf.spec.abilityIndex[MOONFIRE]]
      eq(Mods.sum(mf, D.M_HASTE, spec.tags, spec.school), 2000, "Moonfire cast 20% faster")
      for _, id in ipairs({ INSECT_SWARM, TYPHOON, ROOTS }) do
        spec = mf.spec.abilities[mf.spec.abilityIndex[id]]
        eq(Mods.sum(mf, D.M_HASTE, spec.tags, spec.school), 0, id .. ": no cast, no haste")
      end
      w = run({ C_MOONKIN, C_IMP_SF })
      s = park(w, SWARMER, 30)
      local stuns = 0
      for _ = 1, 100 do
        fire(w, STARFIRE)
        if w.ent.stunUntil[s] > w.tick then stuns = stuns + 1 end
        Sim.step(w)
        Sim.drainEvents(w, function() end)
        w.ent.stunUntil[s], w.ent.immuneUntil[s] = 0, 0
      end
      check(stuns >= 5 and stuns <= 30, "about 15% of Starfires stun: " .. stuns)
      stuns = 0
      for _ = 1, 60 do
        fire(w, WRATH)
        if w.ent.stunUntil[s] > w.tick then stuns = stuns + 1 end
        Sim.step(w)
        Sim.drainEvents(w, function() end)
      end
      eq(stuns, 0, "never from Wrath")
    end },

    { "Typhoon, Moonkin Form's: 70% within 20 every 7 s, thrown 25 back and slowed by half for 3 s", function()
      local w = run({ C_MOONKIN })
      eq(rows(w, TYPHOON), 1, "Moonkin Form brings Typhoon")
      local s = park(w, SWARMER, 15)
      park(w, SWARMER, 30, 2)
      local before = w.ent.x[s]
      local fired, _, on, n = fire(w, TYPHOON)
      check(fired, "fired")
      eq(n, 1, "only within 20")
      eq(on[s], hit(7000, MOONKIN), "70%")
      check(math.abs(w.ent.x[s] - before) > 0, "thrown back")
      eq(w.ent.slowBp[s], 5000, "slowed by half")
      eq(w.ent.slowUntil[s] - w.tick, 60, "for 3 s")
      eq(w.spec.abilities[w.spec.abilityIndex[TYPHOON]].cd, 140, "every 7 s")
      w = run({ C_MOONKIN })
      local ring = {}
      for i = 1, 3 do ring[i] = park(w, SWARMER, 12, i * 10) end
      local home = {}
      for i, e in ipairs(ring) do home[i] = { w.ent.x[e], w.ent.y[e] } end
      local n2 = watch(w, 290, function(wd)
        for i, e in ipairs(ring) do wd.ent.x[e], wd.ent.y[e] = home[i][1], home[i][2] end
        wd.grid.stale = true
      end)
      eq(n2.fired[TYPHOON], 3, "the ring cleared at 0, 7 and 14 s")
      for _, c in ipairs(ns.Content.sets.DRUID.cards) do check(c.id ~= 132469, "no Typhoon card") end
    end },

    -- Each family's ring clear kills the first wave's bodies in one rank-1
    -- hit, Armor included, so that one pass of it clears a wave-1 pack:
    -- Moonkin Form's Typhoon and Bear Form's Swipe, fired from the tower at
    -- a forager and a skeleton at wave 1's scale standing at 8, and Tree
    -- of Life's bloom, from a treant that wilts with the two beside it. The
    -- page states the hits.
    { "each ring clear kills a wave-1 forager and a wave-1 skeleton in one rank-1 hit", function()
      local R = ns.Content.roster
      local SKELETON = 6
      local enemies = ns.Content.sets.DRUID_AIM.enemies
      eq(enemies[SWARMER].kind .. " " .. enemies[SKELETON].kind, R.kinds.FORAGER .. " " .. R.kinds.SKELETON,
        "the forager's and the skeleton's indices")
      local said = {}
      for _, case in ipairs({ { C_MOONKIN, TYPHOON }, { C_CAT, SWIPE }, { C_TREE, BLOOM } }) do
        local w = run({ case[1] })
        -- Bloom's treant first: a far enemy brings the summon on.
        local t, x0, y0 = 0, 0, 0
        if case[2] == BLOOM then
          local far = park(w, SWARMER, 58)
          w.ent.atkSlowBp[far], w.ent.atkSlowUntil[far] = 10000, 100000
          watch(w, 4)
          t = firstPet(w, K_TREANT)
          check(t > 0, "a treant stands")
          x0, y0 = w.ent.x[t], w.ent.y[t]
        end
        local function body(e, dx, dy)
          local s = World.spawnEnemy(w, e, 0, 8 * SUB, R.waves[1].scale)
          w.ent.x[s], w.ent.y[s] = x0 + dx * SUB, y0 + dy * SUB
          w.ent.speed[s] = 0
          w.grid.stale = true
          return s
        end
        local f, k = body(SWARMER, 8, 0), body(SKELETON, 0, 8)
        local fid, kid = w.ent.id[f], w.ent.id[k]
        -- Swipe is Bear Form's: the form comes on in a crowd.
        if case[2] == SWIPE then give(w, BEAR_FORM) end
        eq(w.ent.maxHp[f] .. " " .. w.ent.maxHp[k] .. " " .. w.ent.armor[k], "32 38 25",
          case[2] .. ": the forager's and the skeleton's health and Armor")
        Sim.drainEvents(w, function() end)
        -- The hits on the two, each by the ability that fired last before
        -- it (a status tick or a treant's bite is not the ring clear's).
        local hits, dmg, last = {}, {}, nil
        local function drain()
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            if kind == "area" then last = b end
            if kind == "shot" then last = v end
            if kind == "hit" and last == case[2] and (b == fid or b == kid) then
              hits[b] = (hits[b] or 0) + 1
              dmg[b] = math.floor(v / 2)
              check(v % 2 == 0, case[2] .. ": a plain hit, no crit")
            end
          end)
        end
        local fired
        if case[2] == BLOOM then
          w.ent.lifeEnd[t] = w.tick + 1
          for _ = 1, 2 do
            Sim.step(w)
            drain()
          end
          fired = last ~= nil
        else
          last = case[2]
          fired = Abil.fireAt(w, rowOf(w, case[2]), 0, BP, 0, 0)
          drain()
        end
        check(fired, case[2] .. " fires")
        eq((hits[fid] or 0) .. " " .. (hits[kid] or 0), "1 1", case[2] .. ": one hit on each body")
        check(dmg[fid] >= 32, case[2] .. ": the forager falls to " .. tostring(dmg[fid]))
        check(dmg[kid] >= 38, case[2] .. ": the skeleton falls to " .. tostring(dmg[kid]))
        said[case[2]] = { dmg[fid], dmg[kid] }
      end
      -- The hits on the forager (no Armor) and through the skeleton's.
      local page = T.readFile(T.root .. "/docs/classes/druid.md"):gsub("%s+", " ")
      local phrase = ("Typhoon deals %d (%d through the skeleton's Armor), Swipe %d (%d), the bloom %d (%d)"):format(
        said[TYPHOON][1], said[TYPHOON][2], said[SWIPE][1], said[SWIPE][2], said[BLOOM][1], said[BLOOM][2])
      check(page:find(phrase, 1, true), "druid.md does not say: " .. phrase)
    end },

    { "Feral: +30% melee, +30% health; Claw 90% at Wrath's rank builds a point, Bite spends three or more at 150% each", function()
      local w = run({ C_CAT })
      eq(w.ent.maxHp[w.towerSlot], 2600000, "the tower's health 30% more")
      local s = park(w, SWARMER, 12)
      local fired, first, on = fire(w, CLAW)
      check(fired and first == s, "Claw")
      eq(on[s], hit(9000, CAT), "90%, +30%")
      eq(counter(w, COMBO), 1, "a point")
      local w4 = run({ C_CAT })
      rankFour(w4, C_WRATH)
      local s4 = park(w4, SWARMER, 12)
      local _, _, on4 = fire(w4, CLAW)
      eq(on4[s4], math.floor(hit(9000) * 20500 / BP * 13000 / BP), "Wrath's Rank cards raise Claw")
      -- Feral's Rank cards raise what its note names, Bite and Swipe;
      -- Claw keeps Wrath's rank, as Wrath's note says.
      local c4 = run({ C_CAT })
      rankFour(c4, C_CAT)
      local t4 = park(c4, SWARMER, 12)
      local _, _, onClaw = fire(c4, CLAW)
      eq(onClaw[t4], hit(9000, CAT), "Feral IV: Claw at Wrath's rank I")
      setCounter(c4, COMBO, 5)
      local _, _, onBite = fire(c4, BITE)
      eq(onBite[t4], math.floor(math.floor(hit(75000) * 20500 / BP) * 13000 / BP), "Feral IV: Bite at rank IV")
      give(c4, BEAR_FORM)
      local _, _, onSwipe = fire(c4, SWIPE)
      eq(onSwipe[t4], math.floor(math.floor(hit(7000) * 20500 / BP) * 13000 / BP), "Feral IV: Swipe at rank IV")
      setCounter(w, COMBO, 2)
      check(not fire(w, BITE), "no Bite under three points")
      for _, points in ipairs({ 3, 4, 5 }) do
        setCounter(w, COMBO, points)
        w.abl.acc[rowOf(w, BITE)] = 0
        fired, first, on = fire(w, BITE)
        check(fired, "Bite at " .. points)
        eq(on[s], hit(15000 * points, CAT), points .. " points: 150% each")
        eq(counter(w, COMBO), 0, "all " .. points .. " spent")
      end
      local far = run({ C_CAT })
      park(far, SWARMER, 22)
      check(not fire(far, CLAW), "Claw reaches 20")
      w = run({ C_CAT, C_RAKE })
      s = park(w, SWARMER, 12)
      fire(w, RAKE)
      eq(statusValue(w, s, RAKE_BLEED), hit(9000, CAT), "the bleeds +30%")
      w = run({ C_TREE, C_RAKE })
      s = park(w, SWARMER, 12)
      fire(w, RAKE)
      eq(statusValue(w, s, RAKE_BLEED), hit(9000), "no form, no bonus")
    end },

    { "Bear Form: once 4 enemies stand within 16, held while 3 do; Swipe hits 6 and holds the bar 1.5 s", function()
      local w = run({ C_CAT })
      local slots = {}
      for i = 1, 3 do slots[i] = park(w, SWARMER, 12, i * 10) end
      slots[4] = parkAt(w, SWARMER, 17, 0)
      slots[5] = parkAt(w, SWARMER, -17, 0)
      watch(w, 20)
      check(not up(w, BEAR_FORM), "not for three within 16")
      w.ent.x[slots[4]] = 15 * SUB
      w.grid.stale = true
      watch(w, 11)
      check(up(w, BEAR_FORM), "Bear Form for four")
      eq(Mods.sum(w, D.M_TAKEN, 0, 0), -2500, "25% less taken")
      w.ent.x[slots[5]] = -15 * SUB
      w.grid.stale = true
      watch(w, 10)
      local n = watch(w, 90)
      check((n.fired[SWIPE] or 0) >= 3, "Swipe")
      eq(n.fired[CLAW] or 0, 0, "no Claw in Bear Form")
      eq(n.fired[WRATH] or 0, 0, "no Wrath in Bear Form")
      eq(w.spec.abilities[w.spec.abilityIndex[SWIPE]].busy, 30, "Swipe holds the cast bar 1.5 s")
      eq(n.hits[SWIPE], 5 * n.fired[SWIPE], "all five a Swipe")
      for i = 4, 5 do w.ent.alive[slots[i]], w.ent.hp[slots[i]] = false, 0 end
      w.grid.stale = true
      watch(w, 60)
      check(up(w, BEAR_FORM), "held for three")
      w.ent.x[slots[3]], w.ent.y[slots[3]] = 18 * SUB, 0
      w.grid.stale = true
      n = watch(w, 60)
      check(not up(w, BEAR_FORM), "back to Cat Form for two within 16, the third at 18")
      check((n.buffs[SHIFT_LOCK] or 0) > 0, "the form holds 2 s")
      check((n.fired[CLAW] or 0) > 0, "Claw again")
      w = run({ C_CAT })
      for i = 1, 8 do park(w, SWARMER, 12, i * 10) end
      watch(w, 11)
      _, _, _, n = fire(w, SWIPE)
      eq(n, 6, "6 of eight")
      w = run({ C_CAT })
      for i = 1, 4 do slots[i] = park(w, SWARMER, 12, i * 10) end
      watch(w, 11)
      check(up(w, BEAR_FORM), "Bear Form")
      for i = 3, 4 do w.ent.alive[slots[i]], w.ent.hp[slots[i]] = false, 0 end
      w.grid.stale = true
      local at
      for t = 1, 80 do
        if (watch(w, 1).buffs[SHIFT_LOCK] or 0) > 0 then
          at = t
          break
        end
      end
      check(at, "back to Cat Form")
      for i = 3, 4 do slots[i] = park(w, SWARMER, 12, i * 10) end
      local again
      for t = 1, 60 do
        watch(w, 1)
        if up(w, BEAR_FORM) then
          again = t
          break
        end
      end
      check(again and again >= 40 and again <= 50, "Bear Form again after the 2 s lock: " .. tostring(again))
    end },

    { "Rip: three points or more into a bleed on the healthiest in reach without one, an elite first; Bite once all bleed", function()
      local w = run({ C_CAT, C_RIP })
      local s = park(w, SWARMER, 12)
      local e = park(w, ELITE, 14, 2)
      setCounter(w, COMBO, 2)
      check(not fire(w, RIP), "no Rip at two points")
      setCounter(w, COMBO, 3)
      local fired, first = fire(w, RIP)
      check(fired and first == e, "Rip on the elite first, the swarmer nearer")
      eq(counter(w, COMBO), 0, "three spent")
      local _, left = statusOf(w, e, RIP_BLEED)
      eq(left, 240, "12 s")
      eq(statusValue(w, e, RIP_BLEED), hit(18000, CAT), "three points: 180% every 2 s, 90% a second")
      local five = run({ C_CAT, C_RIP })
      local e5 = park(five, ELITE, 14, 2)
      setCounter(five, COMBO, 5)
      fire(five, RIP)
      eq(statusValue(five, e5, RIP_BLEED), hit(30000, CAT), "five points: 300% every 2 s, 150% a second")
      setCounter(w, COMBO, 5)
      fired, first = fire(w, RIP)
      check(fired and first == s, "then the swarmer: not twice on one")
      eq(statusOf(w, s, RIP_BLEED), 1, "the swarmer bleeds")
      setCounter(w, COMBO, 5)
      check(not fire(w, RIP), "no Rip once every enemy in reach bleeds from it")
      check(fire(w, BITE), "Ferocious Bite takes the points")
      -- With no elite, the healthiest in reach, not the nearest.
      local two = run({ C_CAT, C_RIP })
      local near, far = park(two, SWARMER, 10), park(two, SWARMER, 16, 3)
      two.ent.hp[near] = two.ent.hp[far] - 1
      setCounter(two, COMBO, 3)
      fired, first = fire(two, RIP)
      check(fired and first == far, "the healthiest in reach, the nearer one hurt")
      local out = run({ C_CAT, C_RIP })
      park(out, SWARMER, 24)
      setCounter(out, COMBO, 5)
      check(not fire(out, RIP), "Rip reaches 20")
      w = run({ C_CAT })
      park(w, SWARMER, 10, 0, 1000)
      local big = park(w, SWARMER, 18, 2, 5000)
      setCounter(w, COMBO, 5)
      local _, at = fire(w, BITE)
      eq(at, big, "Bite at the healthiest in reach, not the nearest")
    end },

    { "Rake and Pounce bleed, Pounce leaps 25 to 60 out and stuns 2 s; Rend and Tear +20% on bleeding", function()
      local w = run({ C_CAT, C_RAKE, C_POUNCE, C_REND })
      local s = park(w, SWARMER, 12)
      local far = park(w, SWARMER, 40, 2)
      local fired, first, on = fire(w, RAKE)
      check(fired and first == s, "Rake in reach")
      eq(on[s], hit(5000, CAT), "50%, +30%, before its bleed")
      eq(counter(w, COMBO), 1, "a point")
      _, first = fire(w, POUNCE)
      eq(first, far, "Pounce at 25 or more")
      check(w.ent.stunUntil[far] - w.tick >= 40, "stunned 2 s")
      eq(statusOf(w, far, POUNCE_BLEED), 1, "bleeding")
      eq(counter(w, COMBO), 2, "a point")
      fired, first, on = fire(w, CLAW)
      eq(on[s], math.floor(hit(9000, CAT) * 12000 / BP), "Claw +20% on a bleeding enemy")
      w = run({ C_CAT, C_LACERATE, C_REND })
      s = park(w, SWARMER, 12)
      fire(w, LACERATE_APPLY, s)
      eq(statusOf(w, s, LACERATE), 1, "lacerated")
      fired, first, on = fire(w, CLAW)
      eq(on[s], math.floor(hit(9000, CAT) * 12000 / BP), "Lacerate is a bleed")
      w = run({ C_CAT, C_POUNCE })
      park(w, SWARMER, 20)
      check(not fire(w, POUNCE), "nothing 25 or more out: no leap")
      park(w, SWARMER, 62, 2)
      check(not fire(w, POUNCE), "nothing within 60")
      w = run({ C_CAT, C_POUNCE })
      park(w, SWARMER, 30, 0, 5000)
      local big = park(w, SWARMER, 50, 2, 9000)
      park(w, SWARMER, 40, 4, 3000)
      _, first = fire(w, POUNCE)
      eq(first, big, "no caster: the healthiest")
      w = run({ C_CAT, C_POUNCE })
      park(w, SWARMER, 30, 0, 9000)
      local caster = park(w, CASTER, 50, 2, 1000)
      _, first = fire(w, POUNCE)
      eq(first, caster, "a caster before the healthiest")
      w = run({ C_CAT, C_POUNCE })
      park(w, CASTER, 35, 0)
      local casting = park(w, HUNTER, 55, 2, 1000)
      w.ent.castEnd[casting] = w.tick + 10
      _, first = fire(w, POUNCE)
      eq(first, casting, "a caster mid-cast first")
      eq(w.ent.castEnd[casting], 0, "its cast stopped")
      w = run({ C_CAT, C_POUNCE })
      local castingBoss = park(w, BOSS, 50)
      w.ent.castEnd[castingBoss] = w.tick + 30
      local walker = park(w, SWARMER, 40, 2)
      _, first = fire(w, POUNCE)
      eq(first, walker, "a boss mid-cast is no leap: a stun does not take it on")
      w = run({ C_CAT, C_POUNCE })
      park(w, BOSS, 58)
      local stunned = park(w, CASTER, 55, 2)
      w.ent.stunUntil[stunned] = w.tick + 100
      local free = park(w, SWARMER, 45, 4)
      _, first = fire(w, POUNCE)
      eq(first, free, "a stun takes it on: not the boss, not one already stunned")
      w = run({ C_CAT, C_RAKE })
      park(w, SWARMER, 10)
      give(w, BEAR_FORM)
      check(not fire(w, RAKE), "no Rake in Bear Form")
      w = run({ C_CAT, C_RAKE })
      local raked = park(w, SWARMER, 10)
      local fresh = park(w, SWARMER, 18, 2)
      fire(w, RAKE)
      eq(statusOf(w, raked, RAKE_BLEED), 1, "the nearest raked first")
      _, first = fire(w, RAKE)
      eq(first, fresh, "then the one without the bleed")
      _, first = fire(w, RAKE)
      eq(first, raked, "the nearest once both bleed")
    end },

    { "Lacerate and Maul are Bear Form's: a stack on each enemy Swipe hits, a Maul every third Swipe with Feral alone", function()
      eq(Sim.compile(ns.Content.sets.DRUID).cardIndex[9881], nil, "no Maul card: Feral brings Maul")
      local alone = run({ C_CAT })
      local target = park(alone, SWARMER, 12)
      give(alone, BEAR_FORM)
      for k = 1, 3 do
        local _, _, on = fire(alone, SWIPE)
        eq(on[target], hit(7000, CAT) + (k == 3 and hit(30000, CAT) or 0), "Feral alone, Swipe " .. k)
        eq(counter(alone, SWINGS), k % 3, "the Swipes toward Maul after Swipe " .. k)
      end
      local w = run({ C_CAT, C_LACERATE, C_FUROR })
      local slots = {}
      for i = 1, 4 do slots[i] = park(w, SWARMER, 12, i * 10) end
      setCounter(w, COMBO, 0)
      local n = watch(w, 120)
      check(up(w, BEAR_FORM), "Bear Form")
      eq(n.fired[FUROR_SWIPE], 1, "Furor's Swipe as Bear Form starts")
      local fw = run({ C_CAT, C_FUROR })
      local inF, outF = park(fw, SWARMER, 15), park(fw, SWARMER, 18, 2)
      local _, _, onF = fire(fw, FUROR_SWIPE)
      check(onF[inF] and not onF[outF], "Furor's Swipe within 16: 15 out, not 18")
      check((n.fired[SWIPE] or 0) >= 3, "Swipes")
      eq(n.fired[MAUL] or 0, math.floor(n.fired[SWIPE] / 3), ("%d Swipes, a Maul every third"):format(n.fired[SWIPE]))
      local stacks = statusOf(w, slots[1], LACERATE) + statusOf(w, slots[2], LACERATE)
        + statusOf(w, slots[3], LACERATE) + statusOf(w, slots[4], LACERATE)
      check(stacks >= 2, "Lacerate stacks: " .. stacks)
      setCounter(w, COMBO, 0)
      for i = 1, 4 do
        w.ent.alive[slots[i]] = false
        w.ent.hp[slots[i]] = 0
      end
      w.grid.stale = true
      watch(w, 60)
      eq(counter(w, COMBO), 2, "Furor: 2 points as Cat Form comes back")
      w = run({ C_CAT, C_LACERATE })
      local s = park(w, SWARMER, 12)
      for _ = 1, 4 do fire(w, CLAW) end
      eq(statusOf(w, s, LACERATE), 0, "Claw puts no stack")
      eq(counter(w, SWINGS), 0, "Claw counts no swing toward Maul")
      local other = park(w, SWARMER, 12, 3)
      give(w, BEAR_FORM)
      for k = 1, 3 do
        local _, _, on = fire(w, SWIPE)
        eq(statusOf(w, s, LACERATE) .. " " .. statusOf(w, other, LACERATE), k .. " " .. k, k .. " Swipes: a stack on each")
        if k < 3 then eq(on[s], hit(7000, CAT), k .. ": Swipe alone") end
        if k == 3 then eq(on[s] + (on[other] or 0), 2 * hit(7000, CAT) + hit(30000, CAT), "the third Swipe brings Maul") end
      end
      local _, left = statusOf(w, s, LACERATE)
      eq(left, 300, "15 s")
      eq(statusValue(w, s, LACERATE), hit(3000, CAT), "30% a stack every 3 s")
      w = run({ C_CAT, C_LACERATE })
      s = park(w, SWARMER, 12)
      give(w, BEAR_FORM)
      for _ = 1, 7 do fire(w, SWIPE) end
      eq(statusOf(w, s, LACERATE), 5, "5 stacks at most")
    end },

    { "a shift drops what the form built: the points as Bear Form starts, the Swipes toward Maul as Cat Form comes back", function()
      local w = run({ C_CAT, C_RAKE })
      local first = park(w, SWARMER, 12, 10)
      watch(w, 2)
      fire(w, RAKE, first)
      eq(statusOf(w, first, RAKE_BLEED), 1, "a bleed on the enemy")
      local slots = { first }
      for i = 2, 4 do slots[i] = park(w, SWARMER, 12, i * 10) end
      local held, shifted = 0, nil
      for t = 1, 20 do
        setCounter(w, COMBO, 2)
        held = counter(w, COMBO)
        watch(w, 1)
        if up(w, BEAR_FORM) then
          shifted = t
          break
        end
      end
      check(shifted, "Bear Form for four")
      check(held > 0, "points held as Cat Form ended: " .. held)
      eq(counter(w, COMBO), 0, "Bear Form starts with no point")
      eq(statusOf(w, first, RAKE_BLEED), 1, "the bleed stays through the shift")
      watch(w, 20)
      eq(counter(w, COMBO), 0, "none built in Bear Form")
      -- The Swipes toward Maul, then back to Cat Form with one enemy left.
      for i = 2, 4 do w.ent.alive[slots[i]], w.ent.hp[slots[i]] = false, 0 end
      w.grid.stale = true
      -- Cat Form comes back on the tick its shift fires (the 2 s lock).
      local swipes, back = 0, nil
      for t = 1, 80 do
        setCounter(w, SWINGS, 1)
        swipes = counter(w, SWINGS)
        if (watch(w, 1).buffs[SHIFT_LOCK] or 0) > 0 then
          back = t
          break
        end
      end
      check(back, "back to Cat Form")
      check(swipes > 0, "Swipes counted as Bear Form ended: " .. swipes)
      eq(counter(w, SWINGS), 0, "Cat Form comes back with no Swipe toward Maul")
      eq(statusOf(w, first, RAKE_BLEED), 1, "the bleed stays through the shift back")
    end },

    { "Bear Form keeps no points: Pounce, Primal Bite, Berserk's bites and Blood Frenzy give none while it is up", function()
      local w = run({ C_CAT, C_POUNCE, C_PRIMAL }, nil, { 6 }, 6)
      local near, far = park(w, SWARMER, 12), park(w, SWARMER, 40, 3)
      setCounter(w, COMBO, 0)
      check(fire(w, POUNCE, far), "Pounce in Cat Form")
      check(fire(w, PRIMAL_BITE, near), "Primal Bite in Cat Form")
      eq(counter(w, COMBO), 2, "a point each in Cat Form")
      give(w, BEAR_FORM)
      setCounter(w, COMBO, 0)
      check(fire(w, POUNCE, far), "Pounce in Bear Form")
      eq(counter(w, COMBO), 0, "Pounce gains none in Bear Form")
      check(fire(w, PRIMAL_BITE, near), "Primal Bite in Bear Form")
      eq(counter(w, COMBO), 0, "Primal Bite gains none in Bear Form")
      give(w, BERSERK_BUFF)
      check(fire(w, BERSERK_BITE), "Berserk's bite in Bear Form")
      eq(counter(w, COMBO), 0, "Berserk's bite gains none in Bear Form")
      -- Berserk's second point, which the node's own trigger gives after
      -- the card's spends, goes the same way.
      check(fire(w, POUNCE, far), "Pounce in Bear Form under Berserk")
      eq(counter(w, COMBO), 0, "Pounce gains none in Bear Form under Berserk")
      check(fire(w, PRIMAL_BITE, near), "Primal Bite in Bear Form under Berserk")
      eq(counter(w, COMBO), 0, "Primal Bite gains none in Bear Form under Berserk")
      -- Blood Frenzy's point on a builder crit goes the same way.
      local f = run({ C_CAT, C_PRIMAL, C_BLOOD_FRENZY }, "DRUID_SURE")
      local s = park(f, SWARMER, 12)
      give(f, BEAR_FORM)
      setCounter(f, COMBO, 0)
      local _, _, _, _, _, crits = fire(f, PRIMAL_BITE, s)
      eq(crits, 1, "a sure crit")
      eq(counter(f, COMBO), 0, "no Blood Frenzy point in Bear Form")
    end },

    { "Cat Form comes back with what it gains on Bear Form's last tick, plus Furor's 2", function()
      for _, case in ipairs({ { cards = { C_CAT, C_RAKE, C_FUROR }, furor = 2 }, { cards = { C_CAT, C_RAKE }, furor = 0 } }) do
        local what = #case.cards .. " cards: "
        local w = run(case.cards)
        local s = {}
        for i = 1, 4 do s[i] = park(w, SWARMER, 12, i * 10) end
        watch(w, 15)
        check(up(w, BEAR_FORM), what .. "Bear Form")
        for i = 2, 4 do w.ent.alive[s[i]], w.ent.hp[s[i]] = false, 0 end
        w.grid.stale = true
        -- Rake stays ready through Bear Form, so it fires on the tick the
        -- form ends, as Cat Form's first builder.
        local rake, back, built = rowOf(w, RAKE), nil, 0
        for _ = 1, 80 do
          w.abl.acc[rake] = 0
          check(counter(w, COMBO) == 0 or not up(w, BEAR_FORM), what .. "no point held in Bear Form")
          local n = watch(w, 1)
          if (n.buffs[SHIFT_LOCK] or 0) > 0 then
            back = true
            built = (n.fired[RAKE] or 0) + (n.fired[CLAW] or 0)
            break
          end
        end
        check(back, what .. "back to Cat Form")
        check(built >= 1, what .. "Rake fires on the tick Bear Form ends")
        eq(counter(w, COMBO), built + case.furor, what .. "its point stays, Furor's come on top")
      end
    end },

    { "the tick Bear Form ends is Cat Form's: Pounce and Primal Bite keep their points, after Rake's", function()
      for _, case in ipairs({ { cards = { C_CAT, C_RAKE, C_POUNCE, C_PRIMAL, C_FUROR }, furor = 2 },
        { cards = { C_CAT, C_RAKE, C_POUNCE, C_PRIMAL }, furor = 0 } }) do
        local what = #case.cards .. " cards: "
        local w = run(case.cards)
        local s = {}
        for i = 1, 4 do s[i] = park(w, SWARMER, 12, i * 10) end
        park(w, SWARMER, 40, 128)
        -- Rake's row fires first in a tick; Claw stays out, so the points
        -- are these three builders' alone.
        local rake, pounce, primal, claw = rowOf(w, RAKE), rowOf(w, POUNCE), rowOf(w, PRIMAL_BITE), rowOf(w, CLAW)
        check(rake < pounce and rake < primal, what .. "Rake's row comes first")
        local function hold(v)
          for _, r in ipairs({ rake, pounce, primal }) do w.abl.acc[r] = v end
          w.abl.acc[claw] = 10 ^ 9
        end
        watch(w, 15, function() hold(10 ^ 9) end)
        check(up(w, BEAR_FORM), what .. "Bear Form")
        for i = 2, 4 do w.ent.alive[s[i]], w.ent.hp[s[i]] = false, 0 end
        w.grid.stale = true
        local bear, last = w.spec.buffIndex[BEAR_FORM], nil
        for _ = 1, 80 do
          local ending = Buff.active(w, bear) and not Buff.up(w, bear)
          hold(ending and 0 or 10 ^ 9)
          local n = watch(w, 1)
          if ending then
            last = n
            break
          end
        end
        check(last, what .. "Bear Form's last tick")
        eq((last.fired[RAKE] or 0) .. " " .. (last.fired[POUNCE] or 0) .. " " .. (last.fired[PRIMAL_BITE] or 0), "1 1 1",
          what .. "Rake, Pounce and Primal Bite fire on it")
        eq(last.buffs[SHIFT_LOCK], 1, what .. "back to Cat Form on that tick")
        eq(counter(w, COMBO), 3 + case.furor, what .. "a point each, Furor's on top")
      end
    end },

    { "a wave that starts on Bear Form's last tick gives Furor's 2 points, and the shift back 2 more", function()
      -- The tick the wave starts on, from a run of its own.
      local probe = run({ C_CAT, C_FUROR }, "DRUID_WAVE")
      local at
      for _ = 1, 60 do
        local t = probe.tick
        watch(probe, 1)
        if probe.wave == 1 then
          at = t
          break
        end
      end
      check(at, "the wave starts")
      local w = run({ C_CAT, C_FUROR }, "DRUID_WAVE")
      watch(w, at - w.tick)
      setCounter(w, COMBO, 0)
      local bear = w.spec.buffIndex[BEAR_FORM]
      Buff.apply(w, bear)
      for r = 1, World.BUF_MAX do
        if w.buf.state[r] ~= 0 and w.buf.spec[r] == bear then w.buf.endAt[r] = w.tick end
      end
      check(Buff.active(w, bear) and not Buff.up(w, bear), "Bear Form's last tick")
      local n = watch(w, 1)
      eq(w.wave, 1, "the wave started on it")
      eq(n.fired[CAT_SHIFT], 1, "the shift back fires")
      eq(counter(w, COMBO), 4, "the wave's 2 points and the shift's 2")
    end },

    { "Bear Form ending on an empty field still shifts: the lock, the Swipes dropped, Furor's 2 points", function()
      for _, case in ipairs({ { cards = { C_CAT, C_FUROR }, points = 2 }, { cards = { C_CAT }, points = 0 } }) do
        local what = #case.cards .. " cards: "
        local w = run(case.cards)
        local s = {}
        for i = 1, 4 do s[i] = park(w, SWARMER, 12, i * 10) end
        watch(w, 15)
        check(up(w, BEAR_FORM), what .. "Bear Form")
        for i = 1, 4 do w.ent.alive[s[i]], w.ent.hp[s[i]] = false, 0 end
        w.enemyCount = 0
        w.grid.stale = true
        local back
        for _ = 1, 80 do
          setCounter(w, SWINGS, 2)
          local n = watch(w, 1)
          if not Buff.active(w, w.spec.buffIndex[BEAR_FORM]) then
            back = n
            break
          end
        end
        check(back, what .. "Bear Form ended")
        eq(w.enemyCount, 0, what .. "no enemy alive")
        eq(back.fired[CAT_SHIFT], 1, what .. "the shift back fires")
        check(up(w, SHIFT_LOCK), what .. "Cat Form's 2 s lock")
        eq(counter(w, SWINGS), 0, what .. "the Swipes toward Maul dropped")
        eq(counter(w, COMBO), case.points, what .. "the points Cat Form comes back with")
      end
    end },

    { "Furor: 2 points as each wave starts in Cat Form, none in Bear Form", function()
      for _, case in ipairs({ { cards = { C_CAT, C_FUROR }, points = 2 }, { cards = { C_CAT }, points = 0 },
        { cards = { C_CAT, C_FUROR }, bear = true, points = 0 } }) do
        local what = #case.cards .. " cards" .. (case.bear and ", Bear Form" or "") .. ": "
        local w = run(case.cards, "DRUID_WAVE")
        local n = watch(w, 25)
        if case.bear then give(w, BEAR_FORM) end
        local m = watch(w, 15)
        eq((n.fired[CLAW] or 0) + (m.fired[CLAW] or 0), 0, what .. "nothing to strike")
        eq(w.wave, 1, what .. "the wave started")
        eq(up(w, BEAR_FORM), case.bear == true, what .. "the form")
        eq(counter(w, COMBO), case.points, what .. "points")
      end
    end },

    { "Frenzied Regeneration: 3% health a finisher; Blood Frenzy: a point a builder crit", function()
      local w = run({ C_CAT, C_FRENZIED })
      park(w, SWARMER, 12)
      w.ent.hp[w.towerSlot] = 1000000
      setCounter(w, COMBO, 5)
      fire(w, CLAW)
      eq(w.ent.hp[w.towerSlot], 1000000, "Claw is no finisher")
      setCounter(w, COMBO, 5)
      fire(w, BITE)
      eq(w.ent.hp[w.towerSlot], 1000000 + 78000, "3% of 2600000, Feral's health")
      w = run({ C_CAT, C_BLOOD_FRENZY }, "DRUID_SURE")
      park(w, SWARMER, 12)
      local _, _, _, _, _, crits = fire(w, MAUL)
      eq(crits, 1, "a crit Maul")
      eq(counter(w, COMBO), 0, "Maul is no builder")
      Sim.step(w)
      setCounter(w, COMBO, 0)
      fire(w, CLAW)
      eq(counter(w, COMBO), 2, "a crit Claw: 2 points")
    end },

    { "Primal Bite 300%; Shred 135%, 225% on a held enemy; Bash stuns 5 s, Pounce 3 s, Charge 4 s sooner", function()
      local w = run({ C_CAT, C_PRIMAL })
      park(w, SWARMER, 10)
      local e = park(w, ELITE, 18, 2)
      local _, at = fire(w, PRIMAL_BITE)
      eq(at, e, "Primal Bite: an elite in reach first")
      local pb = run({ C_CAT, C_PRIMAL })
      park(pb, SWARMER, 22)
      check(not fire(pb, PRIMAL_BITE), "Primal Bite reaches 20")
      _, at = fire(w, MAUL)
      eq(at, e, "Maul: an elite in reach first")
      w = run({ C_CAT, C_PRIMAL, C_SHRED, C_BASH, C_POUNCE })
      local s = park(w, SWARMER, 12)
      local fired, first, on = fire(w, PRIMAL_BITE)
      eq(on[s], hit(30000, CAT), "300%")
      eq(counter(w, COMBO), 1, "Primal Bite gives a point")
      fired, first, on = fire(w, SHRED)
      eq(on[s], hit(13500, CAT), "135%")
      w.ent.rootUntil[s] = w.tick + 100
      fired, first, on = fire(w, SHRED)
      eq(on[s], math.floor(hit(13500, CAT) * 16667 / BP), "225% on a rooted one")
      w.ent.rootUntil[s] = 0
      local heldFar = park(w, SWARMER, 18, 5, 1000)
      w.ent.rootUntil[heldFar] = w.tick + 100
      w.abl.acc[rowOf(w, SHRED)] = 0
      fired, first = fire(w, SHRED)
      eq(first, heldFar, "Shred takes a held enemy first, the nearer free one after")
      w.ent.rootUntil[heldFar] = 0
      local c = park(w, CASTER, 14, 3)
      w.ent.hp[c], w.ent.maxHp[c] = 1000, 1000
      w.ent.castEnd[c] = w.tick + 30
      local _, at = fire(w, BASH)
      eq(at, c, "the caster mid-cast first")
      eq(w.ent.castEnd[c], 0, "its cast stopped")
      w.ent.stunUntil[c], w.ent.immuneUntil[c] = 0, 0
      w.abl.acc[rowOf(w, BASH)] = 0
      fire(w, BASH)
      check(w.ent.stunUntil[s] - w.tick >= 100, "a 5 s stun at the healthiest")
      local far = park(w, SWARMER, 40, 2)
      fire(w, POUNCE)
      check(w.ent.stunUntil[far] - w.tick >= 60, "a 3 s Pounce")
      local fc = w.spec.abilities[w.spec.abilityIndex[FERAL_CHARGE]]
      eq(Mods.sum(w, D.M_HASTE, fc.tags, fc.school), 5000, "Feral Charge 50% faster")
    end },

    { "Tree of Life: +105% health, a treant every 8 s, 2 at most; a treant that wilts blooms 150% within 12", function()
      local w = run({ C_TREE })
      eq(w.ent.maxHp[w.towerSlot], 4100000, "the tower's health 105% more")
      local far = park(w, SWARMER, 58)
      w.ent.atkSlowBp[far], w.ent.atkSlowUntil[far] = 10000, 100000
      local n = watch(w, 380)
      eq(petsOf(w, K_TREANT), 2, "two at most")
      eq(n.spawns[K_TREANT], 2, "one every 8 s, none past two")
      eq(w.spec.abilities[w.spec.abilityIndex[TREE_SUMMON]].cd, 160, "every 8 s")
      local t = firstPet(w, K_TREANT)
      w.ent.x[far], w.ent.y[far] = w.ent.x[t] - 30 * SUB, w.ent.y[t]
      local e = park(w, SWARMER, 0, 0)
      w.ent.x[e], w.ent.y[e] = w.ent.x[t] + 5 * SUB, w.ent.y[t]
      local f = park(w, SWARMER, 0, 0)
      w.ent.x[f], w.ent.y[f] = w.ent.x[t] + 20 * SUB, w.ent.y[t]
      local g = park(w, SWARMER, 0, 0)
      w.ent.x[g], w.ent.y[g] = w.ent.x[t], w.ent.y[t] + 11 * SUB
      local h = park(w, SWARMER, 0, 0)
      w.ent.x[h], w.ent.y[h] = w.ent.x[t], w.ent.y[t] - 13 * SUB
      w.grid.stale = true
      w.ent.lifeEnd[t] = w.tick + 1
      n = watch(w, 2)
      eq(n.fired[BLOOM], 1, "a bloom as it wilts")
      eq(n.top[BLOOM], hit(15000), "150%")
      eq(n.hits[BLOOM], 2, "within 12 only: not 13 out")
      check(not w.ent.alive[t], "the treant gone")
      eq(w.spec.pets[w.spec.petIndex[P_TREANT]].life, 400, "20 s of life")
      w = run({ C_TREE })
      park(w, SWARMER, 58)
      watch(w, 4)
      t = firstPet(w, K_TREANT)
      local x0, y0 = w.ent.x[t], w.ent.y[t]
      watch(w, 10)
      local moved = math.floor(math.sqrt((w.ent.x[t] - x0) ^ 2 + (w.ent.y[t] - y0) ^ 2) * 10 / SUB + 0.5)
      check(moved >= 90 and moved <= 94, "a treant walks 240 sub-units a tick: " .. moved .. " tenths of a unit in 10 ticks")
    end },

    { "a treant holds what it bites, never a boss; a held enemy's blows on it answer with Thorns", function()
      local w = run({ C_TREE, C_THORNS })
      local e = park(w, ELITE, 40)
      w.ent.hp[e], w.ent.maxHp[e] = 100000000, 100000000
      w.ent.armor[e] = 0
      local n = watch(w, 60)
      local t = firstPet(w, K_TREANT)
      check(t > 0, "a treant")
      eq(w.ent.tgtId[e], w.ent.id[t], "the elite held by the treant")
      check(w.ent.tgtEnd[e] - w.tick >= 300, "for as long as the treant stands")
      check((n.fired[TREANT_HOLD] or 0) >= 1, "the hold")
      eq(n.top[TREANT_BITE], hit(2500), "a 25% bite")
      n = watch(w, 400)
      check(n.allyHits >= 2, "the elite hits the treants")
      eq(n.fired[THORNS_HIT], n.allyHits, "Thorns answers each blow on a treant")
      eq(n.top[THORNS_HIT], hit(3000), "30% each")
      check((n.fired[BLOOM] or 0) >= 1, "the fallen treant blooms")
      w = run({ C_TREE })
      local b = park(w, BOSS, 40)
      n = watch(w, 200)
      check((n.hits[TREANT_BITE] or 0) >= 5, "the treants bite the boss")
      eq(n.fired[TREANT_HOLD] or 0, 0, "and never hold it")
      eq(w.ent.tgtId[b], 0, "the boss walks free")
      w = run({ C_TREE })
      local c = park(w, CASTER, 40)
      watch(w, 60)
      local t2 = firstPet(w, K_TREANT)
      eq(w.ent.tgtId[c], w.ent.id[t2], "a caster held too")
    end },

    { "Force of Nature: three treants every 30 s; Living Spirit lengthens them; Naturalist +15%", function()
      local w = run({ C_TREE, C_FON, C_LIVING_SPIRIT, C_NATURALIST })
      park(w, SWARMER, 58)
      local n = watch(w, 2)
      eq(n.spawns[K_TREANT_FON], 3, "three")
      local t = firstPet(w, K_TREANT_FON)
      eq(w.ent.maxHp[t], 56, "+40% of 40 health")
      local life = w.ent.lifeEnd[t] - w.tick
      check(life >= 497 and life <= 500, "+25% of 20 s of life: " .. life)
      local bite = w.spec.abilities[w.spec.abilityIndex[TREANT_BITE]]
      eq(Mods.sum(w, D.M_DAMAGE, bite.tags, bite.school), 1500, "+15%")
    end },

    { "Rejuvenation seeds the busiest ally, and 12 s on the busiest ally then blooms 150%", function()
      local w = run({ C_TREE, C_REJUV })
      park(w, SWARMER, 12)
      local fired = fire(w, REJUV_SEED)
      check(fired, "seeded")
      w.abl.acc[rowOf(w, REJUV_SEED)] = 1000 * BP
      local n = watch(w, 239)
      eq(n.fired[REJUV_BLOOM] or 0, 0, "not before 12 s")
      n = watch(w, 2)
      eq(n.fired[REJUV_BLOOM], 1, "the bloom")
      eq(n.top[REJUV_BLOOM], hit(15000), "150%")
    end },

    { "Wild Growth 100% at the 3 busiest allies, Swiftmend 200%, Gift of Nature +30% blooms", function()
      local w = run({ C_TREE, C_WILD_GROWTH, C_SWIFTMEND, C_GIFT })
      local s = park(w, SWARMER, 12)
      local fired, _, on = fire(w, WILD_GROWTH)
      check(fired, "Wild Growth")
      eq(on[s], hit(10000, 3000), "100%, +30%")
      fired, _, on = fire(w, SWIFTMEND)
      eq(on[s], hit(20000, 3000), "200%, +30%")
      eq(w.spec.abilities[w.spec.abilityIndex[WILD_GROWTH]].allies, 3, "three allies")
    end },

    { "Thorns answers each melee hit on the tower; Nature's Swiftness roots around a bloom", function()
      local w = run({ C_TREE, C_THORNS, C_GIFT })
      local s = park(w, SWARMER, 10)
      local n = watch(w, 340)
      check((n.fired[THORNS_HIT] or 0) >= 2, "Thorns per hit taken")
      eq(n.top[THORNS_HIT], hit(3000), "30%, no bloom for Gift of Nature")
      w = run({ C_TREE, C_SWIFTMEND, C_NS })
      s = park(w, SWARMER, 12)
      fire(w, SWIFTMEND)
      check(w.ent.rootUntil[s] - w.tick >= 60, "rooted 3 s")
      w.ent.rootUntil[s] = 0
      fire(w, SWIFTMEND)
      eq(w.ent.rootUntil[s], 0, "once every 20 s")
    end },

    { "Earthmother: heals over time 33% faster; Naturalist and Gift of Nature 3 picks, Living Spirit with treants", function()
      local w = run({ C_CAT })
      check(not valid(w, C_LIVING_SPIRIT) and not valid(w, C_NATURALIST), "no treants, no treant talents")
      w = run({ C_TREE, C_NATURALIST, C_NATURALIST, C_NATURALIST, C_GIFT, C_GIFT, C_GIFT })
      check(not valid(w, C_NATURALIST) and not valid(w, C_GIFT), "3 picks each")
      check(valid(w, C_LIVING_SPIRIT), "Living Spirit with treants")
      w = run({ C_TREE, C_REJUV, C_EARTHMOTHER })
      local seed = w.spec.abilities[w.spec.abilityIndex[REJUV_SEED]]
      eq(Mods.sum(w, D.M_HASTE, seed.tags, seed.school), 3334, "+33%")
    end },

    { "Lifebloom: a stack every 6 s, the third blooms 300% within 16 of the tower", function()
      local w = run({ C_TREE, C_LIFEBLOOM }, nil, { 11, 12 })
      park(w, SWARMER, 12)
      local n = watch(w, 400)
      eq(n.fired[LB_BLOOM], 1, "one bloom in 20 s: stacks at 0, 6 and 12 s")
      eq(n.top[LB_BLOOM], hit(30000), "300%")
    end },

    { "Efflorescence: 8 s of 30% a second under a treant, every 15 s", function()
      local w = run({ C_TREE, C_EFFLO }, nil, { 11, 12, 13, 14 })
      park(w, SWARMER, 58)
      local n = watch(w, 30)
      local t = firstPet(w, K_TREANT)
      check(t > 0, "a treant")
      local e = park(w, SWARMER, 0, 0)
      w.ent.x[e], w.ent.y[e] = w.ent.x[t] + 5 * SUB, w.ent.y[t]
      w.ent.lifeEnd[t] = 0
      w.grid.stale = true
      setCounter(w, LIFEBLOOM, 0)
      give(w, EFFLO_BUFF)
      n = watch(w, 160)
      check((n.fired[EFFLO_PULSE] or 0) >= 7, "a pulse a second: " .. (n.fired[EFFLO_PULSE] or 0))
      eq(n.top[EFFLO_PULSE], hit(3000), "30%")
      w = run({ C_TREE, C_EFFLO }, nil, { 11, 12, 13, 14 })
      park(w, SWARMER, 58, 0, 100)
      watch(w, 2)
      t = firstPet(w, K_TREANT)
      w.ent.x[t], w.ent.y[t], w.ent.speed[t] = 0, 30 * SUB, 0
      local inside, outside = parkAt(w, SWARMER, 13, 30), parkAt(w, SWARMER, -15, 30)
      give(w, EFFLO_BUFF)
      local _, _, on = fire(w, EFFLO_PULSE)
      check(on[inside] and not on[outside], "within 14 of the treant: 13 out, not 15")
      w = run({ C_MOONKIN, C_EFFLO }, nil, { 11, 12, 13, 14 })
      park(w, SWARMER, 12)
      give(w, EFFLO_BUFF)
      n = watch(w, 60)
      eq(n.fired[EFFLO_PULSE] or 0, 0, "never under the tower")
    end },

    { "Sunfire burns the densest pack; Starfall's stars fall twice a second for 10 s", function()
      local w = run({ C_MOONKIN, C_SUNFIRE, C_STARFALL }, nil, { 1, 2, 3 })
      local lone = park(w, SWARMER, 30)
      local pack = {}
      for i = 1, 3 do pack[i] = park(w, SWARMER, 50, 20 + i) end
      local fired, first, on, n = fire(w, SUNFIRE)
      check(fired and first ~= lone, "the pack")
      eq(n, 3, "the target and the pack")
      for i = 1, 3 do eq(on[pack[i]], hit(10000, MOONKIN), "100% on each") end
      eq(statusOf(w, pack[1], SUNFIRE_DOT), 1, "burning")
      w = run({ C_MOONKIN, C_STARFALL }, nil, { 1, 2, 3 })
      park(w, SWARMER, 55)
      give(w, STARFALL_BUFF)
      w.abl.acc[rowOf(w, STARFALL_START)] = 1000 * BP
      local c = watch(w, 200)
      check((c.fired[STAR] or 0) >= 19 and (c.fired[STAR] or 0) <= 21, "stars: " .. (c.fired[STAR] or 0))
      w = run({ C_STARFALL }, nil, { 1, 2, 3 })
      local tgt = park(w, SWARMER, 40)
      local inside, outside = park(w, SWARMER, 47.5), park(w, SWARMER, 49)
      give(w, STARFALL_BUFF)
      local _, _, hits = fire(w, STAR, tgt)
      eq(hits[tgt], hit(10000), "100% on the star's target")
      eq(hits[inside], hit(4000), "40% within 8")
      check(not hits[outside], "nothing 9 out")
    end },

    { "Hurricane: 10 s of 200% of Wrath on the whole field each second; Eye of the Storm 15 s and a slow", function()
      for _, case in ipairs({ { nodes = { 1 }, pulses = 10 }, { nodes = { 1, 2, 3, 4, 5 }, pulses = 15 } }) do
        local w = run({ C_MOONKIN }, nil, case.nodes, 1)
        park(w, SWARMER, 30)
        park(w, SWARMER, 90, 3)
        Sim.queueInput(w, "ult")
        local n = watch(w, 400)
        eq(n.fired[HURR_PULSE], case.pulses, #case.nodes .. " nodes: pulses")
        eq(n.top[HURR_PULSE], hit(20000, MOONKIN), "200% of Wrath, +20%")
        eq(n.hits[HURR_PULSE], 2 * case.pulses, "both enemies, the far one too")
        if case.pulses == 15 then check((n.fired[EYE_SLOW] or 0) == 15, "the slow each pulse") end
      end
      local w = run({ C_MOONKIN }, nil, { 1, 2, 3, 4, 5 }, 1)
      local s = park(w, SWARMER, 30)
      local b = park(w, BOSS, 50, 3)
      give(w, HURRICANE_BUFF)
      local _, _, on = fire(w, HURR_PULSE)
      eq(on[s], hit(20000, MOONKIN), "rank I")
      eq(w.ent.atkSlowBp[s], 2000, "attacks 20% slower")
      eq(w.ent.atkSlowUntil[s] - w.tick, 25, "for 25 ticks")
      eq(w.ent.atkSlowBp[b], 1000, "a boss 10%")
      fire(w, EYE_SLOW)
      eq(w.ent.slowBp[s], 3000, "Eye of the Storm: 30% slower")
      eq(w.ent.slowUntil[s] - w.tick, 25, "for 25 ticks")
      local w4 = run({ C_MOONKIN }, nil, { 1 }, 1)
      rankFour(w4, C_WRATH)
      s = park(w4, SWARMER, 30)
      give(w4, HURRICANE_BUFF)
      _, _, on = fire(w4, HURR_PULSE)
      eq(on[s], math.floor(hit(20000) * 20500 / BP * 12000 / BP), "200% of Wrath at its rank IV")
    end },

    { "Lunar Eclipse: each Starfire gives the next 2 Wraths +30% crit", function()
      local w = run({ C_MOONKIN }, nil, { 1, 2, 3, 4 })
      park(w, SWARMER, 30)
      fire(w, STARFIRE)
      check(up(w, LUNAR_BUFF), "after a Starfire")
      eq(Mods.sum(w, D.M_CRIT, WRATH_T + D.TAG_SPELL, D.NATURE), 3000 + 500 - 10000, "+30% on Wrath, +5% from the form")
      fire(w, WRATH)
      fire(w, WRATH)
      check(not up(w, LUNAR_BUFF), "two Wraths spend it")
      w = run({ C_MOONKIN }, nil, { 1, 2, 3, 4 })
      local s = park(w, SWARMER, 30)
      fire(w, STARFIRE)
      w.ent.alive[s], w.ent.hp[s] = false, 0
      w.grid.stale = true
      watch(w, 398)
      check(up(w, LUNAR_BUFF), "kept unspent for 20 s")
      watch(w, 3)
      check(not up(w, LUNAR_BUFF), "gone after 20 s")
    end },

    { "Berserk: 15 s of Primal Bite on the 3 nearest each second, builders crit and give 2 points", function()
      for _, case in ipairs({ { nodes = { 6 }, bites = 15, cap = 3 }, { nodes = { 6, 7, 8, 9, 10 }, bites = 20, cap = 5 } }) do
        local w = run({ C_CAT }, nil, case.nodes, 6)
        for i = 1, 6 do park(w, SWARMER, 12, i * 10) end
        Sim.queueInput(w, "ult")
        local n = watch(w, 500)
        eq(n.fired[BERSERK_BITE], case.bites, #case.nodes .. " nodes: bites")
        eq(n.hits[BERSERK_BITE], case.bites * case.cap, "each on " .. case.cap)
      end
      local w = run({ C_CAT }, nil, { 6 }, 6)
      park(w, SWARMER, 12)
      fire(w, CLAW)
      eq(counter(w, COMBO), 1, "1 point a Claw without Berserk")
      setCounter(w, COMBO, 0)
      give(w, BERSERK_BUFF)
      local _, _, _, _, _, crits = fire(w, CLAW)
      eq(counter(w, COMBO), 2, "2 points a Claw")
      w = run({ C_CAT }, "DRUID_PLAIN", { 6 }, 6)
      park(w, SWARMER, 12)
      give(w, BERSERK_BUFF)
      local claws, mauls = 0, 0
      for _ = 1, 20 do
        _, _, _, _, _, crits = fire(w, CLAW)
        claws = claws + crits
        _, _, _, _, _, crits = fire(w, MAUL)
        mauls = mauls + crits
      end
      eq(claws, 20, "every Claw a crit")
      check(mauls < 20, "Maul is no builder: " .. mauls .. " crits")
      for _, case in ipairs({ { rank = 1, cards = { C_CAT } }, { rank = 1, cards = { C_CAT, C_PRIMAL } },
        { rank = 4, cards = { C_CAT, C_PRIMAL } } }) do
        w = run(case.cards, nil, { 6 }, 6)
        if case.rank == 4 then rankFour(w, C_PRIMAL) end
        local s = park(w, SWARMER, 12)
        give(w, BERSERK_BUFF)
        local _, _, on = fire(w, BERSERK_BITE)
        local base = hit(30000)
        if case.rank == 4 then base = math.floor(base * 20500 / BP) end
        eq(on[s], math.floor(base * 13000 / BP), #case.cards .. " cards, rank " .. case.rank .. ": Primal Bite's rank")
      end
    end },

    { "Shifting Power: each change of form makes Primal Bite ready", function()
      local w = run({ C_CAT, C_PRIMAL }, nil, { 6, 7, 8, 9 })
      for i = 1, 4 do park(w, SWARMER, 12, i * 10) end
      local r = rowOf(w, PRIMAL_BITE)
      w.abl.acc[r] = 100 * BP
      local n = watch(w, 12)
      check(up(w, BEAR_FORM), "Bear Form")
      eq(n.fired[PRIMAL_BITE], 1, "Primal Bite ready at the shift")
      local slots = {}
      for s = 1, w.ent.count do
        if w.ent.alive[s] and w.ent.team[s] == World.TEAM_ENEMY then slots[#slots + 1] = s end
      end
      for i = 2, #slots do w.ent.alive[slots[i]], w.ent.hp[slots[i]] = false, 0 end
      w.grid.stale = true
      w.abl.acc[r] = 100 * BP
      local back
      for t = 1, 80 do
        n = watch(w, 1)
        if (n.buffs[SHIFT_LOCK] or 0) > 0 then back = t end
        if back then break end
      end
      check(back and not up(w, BEAR_FORM), "back to Cat Form")
      n = watch(w, 1)
      eq(n.fired[PRIMAL_BITE], 1, "Primal Bite ready at the shift back")
    end },

    { "Tranquility: 10 s of 150% of Wrath blooms every 2 s at the tower and the treants, and sprouts", function()
      for _, case in ipairs({ { nodes = { 11 }, pulses = 5 }, { nodes = { 11, 12, 13, 14, 15 }, pulses = 7 } }) do
        local w = run({ C_TREE }, nil, case.nodes, 11)
        park(w, SWARMER, 12)
        Sim.queueInput(w, "ult")
        local n = watch(w, 400)
        eq(n.buffs[TRANQ_BUFF] or 0, 1, "the buff")
        check((n.fired[TRANQ_PULSE] or 0) >= case.pulses, #case.nodes .. " nodes: pulses " .. (n.fired[TRANQ_PULSE] or 0))
        eq(n.top[TRANQ_PULSE], hit(15000), "150% of Wrath")
        check((n.spawns[K_TREANT_ULT] or 0) >= 1, "sprouts")
        check(petsOf(w, K_TREANT_ULT) <= 1, "1 at most")
        if case.pulses == 7 then check((n.fired[TRANQ_ROOT] or 0) >= 7, "a root each pulse") end
      end
      local w = run({ C_TREE, C_FON }, nil, { 11 }, 11)
      local tower = park(w, SWARMER, 12)
      watch(w, 2)
      eq(petsOf(w, K_TREANT_FON), 3, "three treants")
      local spots, near = { { 40, 0 }, { 0, 40 }, { -40, 0 } }, {}
      local k = 0
      for s = 1, w.ent.count do
        if w.ent.alive[s] and w.ent.kind[s] == K_TREANT_FON then
          k = k + 1
          w.ent.x[s], w.ent.y[s], w.ent.speed[s] = spots[k][1] * SUB, spots[k][2] * SUB, 0
          near[k] = parkAt(w, SWARMER, spots[k][1] + 5, spots[k][2])
        end
      end
      for s = 1, w.ent.count do
        if w.ent.alive[s] and w.ent.kind[s] == K_TREANT then w.ent.alive[s] = false end
      end
      w.grid.stale = true
      give(w, TRANQ_BUFF)
      local _, _, on, n = fire(w, TRANQ_PULSE)
      eq(n, 4, "the tower and all three treants bloom")
      for i = 1, 3 do check(on[near[i]], "beside treant " .. i) end
      check(on[tower], "beside the tower")
      eq(on[tower], hit(15000), "rank I")
      w = run({ C_TREE }, nil, { 11 }, 11)
      rankFour(w, C_WRATH)
      local s = park(w, SWARMER, 12)
      give(w, TRANQ_BUFF)
      _, _, on = fire(w, TRANQ_PULSE)
      eq(on[s], math.floor(hit(15000) * 20500 / BP), "150% of Wrath at its rank IV")
    end },

    { "Grove Guardians: a treant summoned after the node taunts the 3 nearest enemies within 16", function()
      local w = run({ C_TREE }, nil, { 11, 12, 13 })
      for _ = 1, 5 do park(w, SWARMER, 30) end
      local n = watch(w, 200)
      local fired = n.fired[GROVE_TAUNT] or 0
      check(fired >= 1, "the taunt")
      eq(n.taunts[GROVE_TAUNT], 3 * fired, "3 of the 5 enemies in reach a treant")
    end },

    { "Nature's Grasp: a thicket for 16 s, 50% Nature and a 1.5 s root within 16 every 2 s", function()
      local w = run(nil, nil, { 1, 16 })
      local s = park(w, SWARMER, 40)
      check(Abil.place(w, rowOf(w, GRASP), w.ent.x[s], w.ent.y[s]), "the thicket grows")
      local n = watch(w, 400)
      check(n.fired[GRASP_PULSE] >= 7 and n.fired[GRASP_PULSE] <= 9, "pulses in 16 s: " .. n.fired[GRASP_PULSE])
      eq(n.top[GRASP_PULSE], hit(5000), "50%")
      eq(w.spec.wards[w.spec.wardIndex[W_GRASP]].life, 320, "16 s")
      w = run({ C_TREE }, nil, { 1, 16 })
      s = park(w, SWARMER, 40)
      w.ent.atkSlowBp[s], w.ent.atkSlowUntil[s] = 10000, 100000
      Abil.place(w, rowOf(w, GRASP), w.ent.x[s], w.ent.y[s])
      n = watch(w, 340)
      eq(n.expired[K_GRASP], 1, "the thicket withers")
      eq(n.fired[BLOOM] or 0, 0, "and does not bloom: only treants do")
    end },

    { "the tree: a root and 5 nodes a branch, each after the one before, costs 1, 2, 2, 3, 3", function()
      local tree = ns.Content.sets.DRUID.tree
      eq(#tree, 16, "16 nodes")
      local costs = { 1, 2, 2, 3, 3 }
      for b = 1, 3 do
        for k = 1, 5 do
          local node = find(tree, 5 * (b - 1) + k)
          eq(node.branch, b, node.id .. ": its branch")
          eq(node.cost, costs[k], node.id .. ": its cost")
          if k == 1 then
            check(node.after == nil and node.ultimate, node.id .. ": an ultimate, open from the start")
          else
            eq(#node.after, 1, node.id .. ": one node before it")
            eq(node.after[1], node.id - 1, node.id .. ": after the one before")
          end
        end
      end
      local root = find(tree, 16)
      eq(root.cost, 2, "the root's cost")
      eq(root.placeable, 1, "the root opens Nature's Grasp")
      eq(table.concat(root.after, ","), "1,6,11", "after any ultimate")
      local w = Sim.newRun({ seed = 7, keystone = 1, class = "DRUID", nodes = bits({ 6, 16 }), ult = 6 })
      eq(rowOf(w, GRASP) > 0 and 1 or 0, 1, "Nature's Grasp after Berserk alone")
    end },

    { "every card and node face reads its numbers from the data", function()
      local c = ns.Content.sets.DRUID
      local function ab(id) return find(c.abilities, id) end
      local function st(id) return find(c.statuses, id) end
      local function bf(id) return find(c.buffs, id) end
      local function card(id) return find(c.cards, id) end
      local function node(id) return find(c.tree, id) end
      local function ward(id) return find(c.wards, id) end
      local function pet(id) return find(c.pets, id) end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      -- Seconds, with up to two decimals when the ticks are not whole
      -- seconds.
      local function sec(t)
        if t % 20 == 0 then return n(t / 20) end
        if t % 2 == 0 then return ("%.1f"):format(t / 20) end
        return ("%.2f"):format(t / 20)
      end
      local function mod(cardId, k) return card(cardId).mods[k or 1].value end
      local function trig(cardId, k) return card(cardId).triggers[k or 1] end
      -- Whether the Feral card spends every point a cast of ability id
      -- gains while Bear Form is up.
      local function catOnly(id)
        for _, t in ipairs(card(I.C_CAT).triggers) do
          if t.ability == id and t.buff == I.BEAR_FORM and t.effect == D.EFF_SPEND and t.a == I.COMBO and t.b == 0 then
            return true
          end
        end
        return false
      end
      -- A damage-over-time's power a second.
      local function perSec(s) return pct(s.power * 20 / s.period) end
      -- A modified length, as the engine makes it.
      local function longer(t, bp) return math.floor(t * (BP + bp) / BP) end
      local function faster(t, bp) return math.floor(t * BP / (BP + bp)) end
      local sf, ecl, mf, is, roots = ab(I.STARFIRE), ab(I.STARFIRE_ECL), ab(I.MOONFIRE), ab(I.INSECT_SWARM), ab(I.ROOTS)
      local claw, bite, fc, ty = ab(I.CLAW), ab(I.BITE), ab(I.FERAL_CHARGE), ab(I.TYPHOON)
      local mfDot, isDot, rootsDot, sunDot = st(I.MOONFIRE_DOT), st(I.IS_DOT), st(I.ROOTS_DOT), st(I.SUNFIRE_DOT)
      local rake, rip, pounce, lac = st(I.RAKE_BLEED), st(I.RIP_BLEED), st(I.POUNCE_BLEED), st(I.LACERATE)
      local hurricane, berserk, tranq = bf(I.HURRICANE_BUFF).duration, bf(I.BERSERK_BUFF).duration, bf(I.TRANQ_BUFF).duration
      local hurrLong = longer(hurricane, node(5).mods[1].value)
      local berserkLong = longer(berserk, node(10).mods[1].value)
      local tranqLong = longer(tranq, node(15).mods[1].value)
      local wrath = ab(I.WRATH).power
      -- Claw's power a rank, as the compiled set holds it.
      local cspec = Sim.compile(c)
      local clawRank = cspec.abilities[cspec.abilityIndex[I.CLAW]].rankBp
      local treant = pet(I.P_TREANT)
      local grasp = ab(I.GRASP_PULSE)
      local hold = ab(I.TREANT_HOLD).sel[1]
      -- The class-local tags of the builders and the finishers.
      local BUILDER, FINISHER = 65536, 131072
      local function hasTag(as, tag) return math.floor((as.tags or 0) / tag) % 2 == 1 end
      local bossUlt = pct(D.BOSS_ULT_SHARE)
      eq(trig(I.C_ECLIPSE).b, 1, "Eclipse: one charge a hit")
      eq(trig(I.C_CAT).b, 1, "Feral: one point a builder")
      eq(trig(I.C_BLOOD_FRENZY).b, 1, "Blood Frenzy: one point")
      eq(trig(I.C_FUROR, 3).b, trig(I.C_FUROR, 2).b, "Furor: as many points at a wave start")
      eq(card(I.C_CAT).mods[1].tag, D.TAG_MELEE, "Feral raises melee alone")
      eq(card(I.C_CAT).mods[2].stat, D.M_MAX_HP, "Feral's health")
      eq(trig(I.C_LACERATE).ability, I.SWIPE, "Lacerate on Swipe")
      local maulCount, maulDrop = trig(I.C_CAT, 6), trig(I.C_CAT, 7)
      eq(maulCount.ability, I.SWIPE, "Maul on Swipe")
      check(maulCount.effect == D.EFF_COUNTER and maulCount.a == I.SWINGS and maulCount.c == I.MAUL,
        "each Swipe counts toward Maul")
      check(maulDrop.ability == I.CAT_SHIFT and maulDrop.effect == D.EFF_SPEND and maulDrop.a == I.SWINGS
        and maulDrop.b == 0, "the Swipes count anew each Bear Form")
      eq(claw.rankOf, I.WRATH, "Claw at Wrath's rank")
      eq(bite.power, bite.cost * bite.perPoint, "Bite: its least points at the per-point power")
      eq(st(I.RIP_BLEED).power, ab(I.RIP).cost * ab(I.RIP).statusPerPoint, "Rip: its least points at the per-point bleed")
      eq(ab(I.FON).count, 3, "three treants")
      eq(ab(I.TREE_SUMMON).count, 1, "one treant")
      local faces = {
        CARD_5176 = pct(wrath) .. "% Nature within " .. n(ab(I.WRATH).range) .. " every " .. sec(ab(I.WRATH).cd) .. " s",
        CARD_24858 = "+" .. pct(mod(I.C_MOONKIN, 2)) .. "% spells, " .. pct(sf.power) .. "% Starfire every "
          .. sec(sf.cd) .. " s",
        CARD_24858_NOTE = "+" .. pct(mod(I.C_MOONKIN, 3)) .. "% crit, +" .. n(mod(I.C_MOONKIN)) .. " Armor; "
          .. pct(ty.power) .. "% Typhoon " .. sec(ty.cd) .. " s",
        CARD_9835 = pct(mf.power) .. "% +" .. perSec(mfDot) .. "%/s " .. sec(mfDot.duration) .. " s to "
          .. n(mf.cap + 1) .. ", every " .. sec(mf.cd) .. " s",
        CARD_24977 = perSec(isDot) .. "%/s " .. sec(isDot.duration) .. " s to " .. n(is.cap + 1) .. ", -"
          .. pct(isDot.weakenBp) .. "% damage dealt",
        CARD_24977_NOTE = "Every " .. sec(is.cd) .. " s",
        CARD_9853 = sec(roots.rootTicks) .. " s root, " .. perSec(rootsDot) .. "%/s " .. sec(rootsDot.duration)
          .. " s, every " .. sec(roots.cd) .. " s",
        CARD_408248 = "+" .. n(trig(I.C_ECLIPSE).b) .. " charge a Wrath hit, " .. n(find(c.counters, I.ECLIPSE).cap)
          .. " at most",
        CARD_408248_NOTE = "A charge: " .. pct(ecl.power) .. "% Starfire in " .. sec(ecl.busy) .. " s",
        CARD_16880 = "+" .. pct(bf(I.NG_BUFF).mods[1].value) .. "% cast speed " .. sec(bf(I.NG_BUFF).duration)
          .. " s on a spell crit",
        CARD_16850 = pct(trig(I.C_IMP_SF).chance) .. "% of Starfires: " .. sec(ab(I.SF_STUN).stunTicks) .. " s stun",
        CARD_1223081 = "+" .. pct(mod(I.C_GENESIS)) .. "% periodic damage",
        CARD_16909 = "+" .. pct(mod(I.C_VENGEANCE)) .. "% spell crit damage",
        CARD_17245 = n((BP + mod(I.C_OVERGROWTH)) / BP) .. "x as many Roots, +" .. pct(mod(I.C_OVERGROWTH, 2))
          .. "% Roots damage",
        CARD_414684 = pct(ab(I.SUNFIRE).power) .. "% +" .. perSec(sunDot) .. "%/s " .. sec(sunDot.duration)
          .. " s in " .. n(ab(I.SUNFIRE).splash) .. ", every " .. sec(ab(I.SUNFIRE).cd) .. " s",
        CARD_439748 = sec(bf(I.STARFALL_BUFF).duration) .. " s of " .. pct(ab(I.STAR).power) .. "% stars, "
          .. n(20 / ab(I.STAR).cd) .. "/s, every " .. sec(ab(I.STARFALL_START).cd) .. " s",
        CARD_439748_NOTE = "Each star: " .. pct(ab(I.STAR).splashBp) .. "% to foes within " .. n(ab(I.STAR).splash),
        CARD_768 = "+" .. pct(mod(I.C_CAT)) .. "% melee, +" .. pct(mod(I.C_CAT, 2)) .. "% health, no casts",
        CARD_768_NOTE = "Bite " .. pct(bite.perPoint) .. "%/pt; Bear: " .. pct(ab(I.SWIPE).power) .. "% Swipe"
          .. (maulCount.c == I.MAUL and ", Maul" or ""),
        CARD_9904 = pct(ab(I.RAKE).power) .. "%, " .. perSec(rake) .. "%/s bleed " .. sec(rake.duration)
          .. " s, +1 point, " .. sec(ab(I.RAKE).cd) .. " s",
        CARD_1079 = pct(ab(I.RIP).statusPerPoint * 20 / rip.period) .. "%/s bleed a point, " .. sec(rip.duration)
          .. " s, " .. (hasTag(ab(I.RIP), FINISHER) and "finisher" or ""),
        CARD_1079_NOTE = (ab(I.RIP).sel[2].score == D.S_HPMAX and "The toughest" or "") .. " in reach"
          .. (ab(I.RIP).sel[1].filter == D.F_ELITE and ", elites first" or ""),
        CARD_9827 = sec(ab(I.POUNCE).stunTicks) .. " s stun, " .. perSec(pounce) .. "%/s bleed " .. sec(pounce.duration)
          .. " s, " .. sec(ab(I.POUNCE).cd) .. " s",
        CARD_9827_NOTE = "Leaps " .. n(ab(I.POUNCE).minRange) .. " to " .. n(ab(I.POUNCE).range) .. " out"
          .. (hasTag(ab(I.POUNCE), BUILDER) and ", +" .. n(trig(I.C_CAT).b) .. " point" or "")
          .. (catOnly(I.POUNCE) and " in Cat" or ""),
        CARD_1235827 = "+" .. perSec(lac) .. "%/s bleed per Swipe hit, " .. sec(lac.duration) .. " s, x"
          .. n(lac.stackCap),
        -- The kit card's look in a Feral run: Claw, its base attack.
        LOOK_DRUID_5176 = pct(claw.power) .. "% within " .. n(claw.range) .. " every " .. sec(claw.cd) .. " s, +"
          .. n(trig(I.C_CAT).b) .. " point",
        LOOK_DRUID_5176_NOTE = "Each rank +" .. pct(clawRank) .. "% Claw, "
          .. pct(claw.power * (BP + 3 * clawRank) / BP) .. "% at IV",
        CARD_22842 = "+" .. pct(trig(I.C_FRENZIED).a) .. "% health healed per finisher",
        CARD_1238073 = pct(ab(I.PRIMAL_BITE).power) .. "% every " .. sec(ab(I.PRIMAL_BITE).cd) .. " s, +1 point"
          .. (catOnly(I.PRIMAL_BITE) and " in Cat Form" or ""),
        CARD_1223246 = "+" .. pct(mod(I.C_REND)) .. "% melee to bleeding enemies",
        CARD_16958 = "+" .. n(trig(I.C_BLOOD_FRENZY).b) .. " point on a builder crit",
        CARD_17056 = "+" .. n(trig(I.C_FUROR, 2).b) .. " points out of Bear, each "
          .. ((trig(I.C_FUROR, 4).buff == I.BEAR_FORM and trig(I.C_FUROR, 4).effect == D.EFF_SPEND) and "Cat " or "")
          .. "wave",
        CARD_17056_NOTE = pct(ab(I.FUROR_SWIPE).power) .. "% Swipe to " .. n(ab(I.FUROR_SWIPE).cap)
          .. " as Bear Form starts",
        CARD_9830 = pct(ab(I.SHRED).power) .. "% every " .. sec(ab(I.SHRED).cd) .. " s, "
          .. pct(ab(I.SHRED).power * (BP + ab(I.SHRED).vsBp) / BP) .. "% on held enemies",
        CARD_8983 = sec(longer(ab(I.BASH).stunTicks, mod(I.C_BASH))) .. " s stun every " .. sec(ab(I.BASH).cd)
          .. " s, " .. (ab(I.BASH).sel[1].param == D.MARK_CASTING and "stops a cast" or ""),
        -- The longer time is the stun's and the bleed's alike.
        CARD_8983_NOTE = "Pounce +" .. pct(mod(I.C_BASH, 2)) .. "% time, Charge " .. sec(fc.cd - faster(fc.cd, mod(I.C_BASH, 3))) .. " s sooner",
        CARD_439745_NOTE = "+" .. pct(mod(C_TREE)) .. "% health; "
          .. (ab(I.TREANT_HOLD).tauntTicks > 0 and "treants hold " or "")
          .. (hold.filter == D.F_NOMARK and hold.param == D.MARK_BOSS and "nonbosses" or ""),
        CARD_439745 = n(ab(I.TREE_SUMMON).count) .. " treant per " .. sec(ab(I.TREE_SUMMON).cd) .. " s, max "
          .. n(ab(I.TREE_SUMMON).petCap) .. "; " .. pct(ab(I.BLOOM).power) .. "% bloom",
        CARD_467079 = n(ab(I.FON).count) .. " treants every " .. sec(ab(I.FON).cd) .. " s",
        CARD_467 = pct(ab(I.THORNS_HIT).power) .. "% Nature to each melee attacker",
        CARD_25299 = pct(ab(I.REJUV_BLOOM).power) .. "% bloom " .. sec(trig(I.C_REJUV).b) .. " s later, every "
          .. sec(ab(I.REJUV_SEED).cd) .. " s",
        CARD_1238215 = pct(ab(I.WILD_GROWTH).power) .. "% within " .. n(ab(I.WILD_GROWTH).radius) .. " of "
          .. n(ab(I.WILD_GROWTH).allies) .. " allies, " .. sec(ab(I.WILD_GROWTH).cd) .. " s",
        CARD_18562 = pct(ab(I.SWIFTMEND).power) .. "% within " .. n(ab(I.SWIFTMEND).radius) .. " of an ally, every "
          .. sec(ab(I.SWIFTMEND).cd) .. " s",
        CARD_17069 = "+" .. pct(mod(I.C_NATURALIST)) .. "% treant damage",
        CARD_17104 = "+" .. pct(mod(I.C_GIFT)) .. "% bloom damage",
        CARD_1309631 = "+" .. pct(mod(I.C_LIVING_SPIRIT, 2)) .. "% treant life, +" .. pct(mod(I.C_LIVING_SPIRIT))
          .. "% treant health",
        CARD_414673 = "+" .. pct(mod(I.C_EARTHMOTHER)) .. "% heal-over-time speed",
        CARD_414673_NOTE = "Rejuv, Growth, Swiftmend, Lifebloom",
        CARD_17116 = sec(ab(I.NS_ROOT).rootTicks) .. " s root within " .. n(ab(I.NS_ROOT).radius) .. " of a bloom",
        CARD_17116_NOTE = "Once every " .. sec(trig(I.C_NS).icd) .. " s at most",
        CARD_408124 = pct(ab(I.LB_BLOOM).power) .. "% in " .. n(ab(I.LB_BLOOM).radius) .. " of the tower, every "
          .. sec(ab(I.LB_TICK).cd * find(c.counters, I.LIFEBLOOM).cap) .. " s",
        CARD_417148 = sec(bf(I.EFFLO_BUFF).duration) .. " s of " .. pct(ab(I.EFFLO_PULSE).power * 20 / ab(I.EFFLO_PULSE).cd)
          .. "%/s at a treant, every " .. sec(ab(I.EFFLO_START).cd) .. " s",
        NODE_DRUID_1_FACE = "Ultimate: for " .. sec(hurricane) .. " s, " .. pct(ab(I.HURR_PULSE).power)
          .. "% of Wrath on every enemy each second (bosses " .. bossUlt .. "%), and their attacks " .. pct(ab(I.HURR_PULSE).atkSlowBp)
          .. "% slower.",
        NODE_DRUID_3_FACE = "The draft can offer Starfall: " .. sec(bf(I.STARFALL_BUFF).duration)
          .. " s of falling stars, " .. n(20 / ab(I.STAR).cd) .. " a second.",
        NODE_DRUID_4_FACE = "Each Starfire gives the next " .. n(bf(I.LUNAR_BUFF).charges) .. " Wraths +"
          .. pct(bf(I.LUNAR_BUFF).mods[1].value) .. "% crit chance.",
        NODE_DRUID_5_FACE = "Hurricane lasts " .. sec(hurrLong) .. " s instead of " .. sec(hurricane)
          .. " s and slows what it hits by " .. pct(ab(I.EYE_SLOW).slowBp) .. "%.",
        NODE_DRUID_6_FACE = "Ultimate: for " .. sec(berserk) .. " s, a Primal Bite at the " .. n(ab(I.BERSERK_BITE).cap)
          .. " nearest within " .. n(ab(I.BERSERK_BITE).radius)
          .. " every second (bosses " .. bossUlt .. "%); builders crit (bosses: +"
          .. pct(bf(I.BERSERK_BUFF).mods[1].value * D.BOSS_ULT_SHARE / BP) .. "% crit chance) and give a second point.",
        NODE_DRUID_8_FACE = "The draft can offer Bash: a " .. sec(longer(ab(I.BASH).stunTicks, mod(I.C_BASH)))
          .. " s stun that stops a cast. It also lengthens Pounce and brings Feral Charge back sooner.",
        NODE_DRUID_10_FACE = "Berserk lasts " .. sec(berserkLong) .. " s instead of " .. sec(berserk)
          .. " s, and its bites take up to " .. n(ab(I.BERSERK_BITE).cap + node(10).mods[2].value) .. " enemies.",
        NODE_DRUID_11_FACE = "Ultimate: for " .. sec(tranq) .. " s, every " .. sec(ab(I.TRANQ_PULSE).cd)
          .. " s the tower and each treant with an enemy near bloom for " .. pct(ab(I.TRANQ_PULSE).power)
          .. "% of Wrath (bosses " .. bossUlt .. "%), and a treant sprouts (" .. n(ab(I.TRANQ_SPROUT).petCap) .. " at most).",
        NODE_DRUID_13_FACE = "Every treant summoned from now on taunts the " .. n(ab(I.GROVE_TAUNT).cap)
          .. " nearest enemies within " .. n(ab(I.GROVE_TAUNT).radius) .. " for " .. sec(ab(I.GROVE_TAUNT).tauntTicks) .. " s as it arrives.",
        NODE_DRUID_15_FACE = "Tranquility lasts " .. sec(tranqLong) .. " s: " .. n(tranqLong / ab(I.TRANQ_PULSE).cd)
          .. " pulses instead of " .. n(tranq / ab(I.TRANQ_PULSE).cd) .. ", each rooting for "
          .. sec(ab(I.TRANQ_ROOT).rootTicks) .. " s.",
        NODE_DRUID_16_FACE = "Click the board to grow a thicket: for " .. sec(ward(I.W_GRASP).life) .. " s, "
          .. pct(grasp.power) .. "% Nature and a " .. sec(grasp.rootTicks) .. " s root to enemies within "
          .. n(grasp.radius) .. " every " .. sec(grasp.cd) .. " s. Every " .. sec(ab(I.GRASP).cd) .. " s.",
      }
      eq(treant.life, 400, "treant life")
      local keys = T.localeKeys()
      local wrong = {}
      for _, k in ipairs(T.sortedKeysAny(faces)) do
        local key = ((k:match("^CARD_%d+$") or k:match("^LOOK_DRUID_%d+$")) and k .. "_FACE") or k
        if not keys[key] or keys[key].text ~= faces[k] then wrong[#wrong + 1] = key .. " = " .. ("%q"):format(faces[k]) end
      end
      check(#wrong == 0, "faces off the data:\n" .. table.concat(wrong, "\n"))
      -- Every face and note of a Druid card is built here.
      local missing = {}
      for key, v in pairs(keys) do
        local prefix, id, part = key:match("^(%u+_?%u*)_(%d+)_(%u+)$")
        if v.file == "Locales/enUS_Druid.lua" and (prefix == "CARD" or prefix == "LOOK_DRUID")
          and (part == "FACE" or part == "NOTE") then
          if not faces[part == "FACE" and prefix .. "_" .. id or key] then missing[#missing + 1] = key end
        end
      end
      table.sort(missing)
      check(#missing == 0, "card strings not built from the data: " .. table.concat(missing, ", "))
    end },

    -- The numbers the card strings leave out stand in the class's page,
    -- read from the data, so that a change of one shows on the page.
    { "docs/classes/druid.md states the numbers the card strings leave out as the data has them", function()
      local c = ns.Content.sets.DRUID
      local function ab(id) return find(c.abilities, id) end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      local function sec(t) return t % 20 == 0 and n(t / 20) or ("%.1f"):format(t / 20) end
      local WORD = { "one", "two", "three", "four", "five" }
      local NTH = { "", "second", "third", "fourth", "fifth" }
      local f = assert(io.open(T.root .. "/docs/classes/druid.md", "r"))
      local page = f:read("*a"):gsub("%s+", " ")
      f:close()
      local bite, swipe, ty = ab(BITE), ab(SWIPE), ab(TYPHOON)
      local enter, keep, bloom, seed = ab(ENTER_BEAR), ab(KEEP_BEAR), ab(REJUV_BLOOM), ab(REJUV_SEED)
      local phrases = {
        "**Ferocious Bite** (" .. pct(bite.perPoint) .. "% a point, from " .. WORD[bite.cost] .. " points, all spent",
        "**Rip**: every point from " .. WORD[ab(RIP).cost] .. " into a bleed",
        "**Maul** answers every " .. NTH[find(c.counters, SWINGS).cap] .. " Swipe of one Bear Form with "
          .. pct(ab(MAUL).power) .. "%",
        "**Swipe** (" .. pct(swipe.power) .. "% to the " .. n(swipe.cap) .. " nearest within " .. n(swipe.radius),
        "comes on once " .. n(enter.minTargets) .. " enemies stand within " .. n(enter.crowdRadius) .. ", holds while "
          .. n(keep.minTargets) .. " do",
        "Moonkin Form's Typhoon (" .. pct(ty.power) .. "% within " .. n(ty.radius) .. ", thrown " .. n(ty.knock)
          .. " back, every " .. sec(ty.cd) .. " s)",
        "**Typhoon**: every " .. sec(ty.cd) .. " s, " .. pct(ty.power) .. "% to every enemy within " .. n(ty.radius)
          .. ", thrown " .. n(ty.knock) .. " back",
        "with the most enemies within " .. n(seed.radius) .. " every " .. sec(seed.cd) .. " s",
        "blooms " .. pct(bloom.power) .. "% within " .. n(bloom.radius),
      }
      for _, p in ipairs(phrases) do check(page:find(p, 1, true), "druid.md says: " .. p) end
    end },

    -- The page restates the kit's, the cards' and the tree's numbers in
    -- prose; each phrase here is built from the data, so that a change of
    -- the data or of the page fails until both agree. Rank IV totals are
    -- rounded down, as the Rank notes round them.
    { "docs/classes/druid.md states every number of the kit, the cards and the tree as the data has them", function()
      local c = ns.Content.sets.DRUID
      local function ab(id) return find(c.abilities, id) end
      local function st(id) return find(c.statuses, id) end
      local function bf(id) return find(c.buffs, id) end
      local function card(id) return find(c.cards, id) end
      local function node(id) return find(c.tree, id) end
      local function ctr(id) return find(c.counters, id) end
      local function mod(cardId, k) return card(cardId).mods[k or 1].value end
      local function trig(cardId, k) return card(cardId).triggers[k or 1] end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      local function sec(t)
        if t % 20 == 0 then return n(t / 20) end
        if t % 2 == 0 then return ("%.1f"):format(t / 20) end
        return ("%.2f"):format(t / 20)
      end
      local WORD = { "one", "two", "three", "four", "five", "six" }
      local NTH = { "", "second", "third", "fourth", "fifth" }
      local function word(v) return WORD[v] or tostring(v) end
      -- A damage over time's power a second; a total at rank IV.
      local function perSec(s) return pct(s.power * 20 / s.period) end
      local function atIV(a) return pct(a.power * (BP + 3 * a.rankBp) / BP) end
      -- A modified length, as the engine makes it.
      local function longer(t, bp) return math.floor(t * (BP + bp) / BP) end
      local function faster(t, bp) return math.floor(t * BP / (BP + bp)) end
      local function everySecond(t) return t == 20 and "every second" or "every " .. sec(t) .. " s" end
      local f = assert(io.open(T.root .. "/docs/classes/druid.md", "r"))
      local page = f:read("*a"):gsub("%s+", " ")
      f:close()
      local tower, war = c.tower, ns.Content.sets.WARRIOR.tower
      -- The Feral feel gate's tougher tower (DRUID_FEEL).
      local tough, toughFeral = ns.Content.sets.DRUID_FEEL
      for _, k in ipairs(find(tough.cards, I.C_CAT).mods) do
        if k.stat == D.M_MAX_HP then toughFeral = k.value end
      end
      local wrath, fc, claw, swipe, bite = ab(I.WRATH), ab(I.FERAL_CHARGE), ab(I.CLAW), ab(I.SWIPE), ab(I.BITE)
      local grasp, pulse, thicket = ab(I.GRASP), ab(I.GRASP_PULSE), find(c.wards, I.W_GRASP)
      local sf, ecl, ty, mf, is, roots = ab(I.STARFIRE), ab(I.STARFIRE_ECL), ab(I.TYPHOON), ab(I.MOONFIRE), ab(I.INSECT_SWARM),
        ab(I.ROOTS)
      local mfDot, isDot, rootsDot, sunDot = st(I.MOONFIRE_DOT), st(I.IS_DOT), st(I.ROOTS_DOT), st(I.SUNFIRE_DOT)
      local sun, sfs, star, sfStun = ab(I.SUNFIRE), ab(I.STARFALL_START), ab(I.STAR), ab(I.SF_STUN)
      local rake, rip, pounce, pb, fs, shred, bash = ab(I.RAKE), ab(I.RIP), ab(I.POUNCE), ab(I.PRIMAL_BITE), ab(I.FUROR_SWIPE),
        ab(I.SHRED), ab(I.BASH)
      local rakeB, ripB, pounceB, lac = st(I.RAKE_BLEED), st(I.RIP_BLEED), st(I.POUNCE_BLEED), st(I.LACERATE)
      local enter, keep, bear, lock = ab(I.ENTER_BEAR), ab(I.KEEP_BEAR), bf(I.BEAR_FORM), bf(I.SHIFT_LOCK)
      local ts, tb, bloom, fon, thorns = ab(I.TREE_SUMMON), ab(I.TREANT_BITE), ab(I.BLOOM), ab(I.FON), ab(I.THORNS_HIT)
      local wg, sm, nsRoot = ab(I.WILD_GROWTH), ab(I.SWIFTMEND), ab(I.NS_ROOT)
      local lbt, lbb, es, ep = ab(I.LB_TICK), ab(I.LB_BLOOM), ab(I.EFFLO_START), ab(I.EFFLO_PULSE)
      local hp, eye, bb, tp, spr, troot, gt = ab(I.HURR_PULSE), ab(I.EYE_SLOW), ab(I.BERSERK_BITE), ab(I.TRANQ_PULSE),
        ab(I.TRANQ_SPROUT), ab(I.TRANQ_ROOT), ab(I.GROVE_TAUNT)
      local treant = find(c.pets, I.P_TREANT)
      local hurr, berserk, tranq = bf(I.HURRICANE_BUFF).duration, bf(I.BERSERK_BUFF).duration, bf(I.TRANQ_BUFF).duration
      local hurrLong = longer(hurr, node(5).mods[1].value)
      local berserkLong = longer(berserk, node(10).mods[1].value)
      local tranqLong = longer(tranq, node(15).mods[1].value)
      local combo, eclipse = ctr(I.COMBO), ctr(I.ECLIPSE)
      local furor = trig(I.C_FUROR, 2).b
      local ripSec = pct(rip.statusPerPoint * 20 / ripB.period)
      local brutal = card(I.C_BASH).mods
      local grove = ts.petCap + fon.petCap + spr.petCap
      local nsIcd = sec(trig(I.C_NS).icd)
      local costs = {}
      for id = 1, 5 do costs[id] = n(node(id).cost) end
      local keys = T.localeKeys()
      -- The forms on whose wins G6's cross part is gated (the class's gate
      -- option), by their starter cards' names.
      local crossForms = {}
      for k, f in ipairs(T.classFile("DRUID").options.gate.crossOn) do
        crossForms[k] = keys["CARD_" .. ({ I.C_MOONKIN, I.C_CAT, I.C_TREE })[f]].text
      end
      crossForms = table.concat(crossForms, " and ")
      -- What the page states once for two rows or two forms.
      eq(is.cap .. " " .. is.splash .. " " .. is.cd, mf.cap .. " " .. mf.splash .. " " .. mf.cd,
        "Insect Swarm takes Moonfire's targets and cooldown")
      eq(bear.duration, lock.duration, "each form holds as long at least")
      eq(card(I.C_CAT).starter, 1, "Feral's card is a starter")
      eq(pounceB.power * pounceB.duration / pounceB.period, 2 * rakeB.power * rakeB.duration / rakeB.period,
        "Pounce's bleed twice Rake's")
      for b = 2, 3 do
        for k = 1, 5 do eq(n(node((b - 1) * 5 + k).cost), costs[k], "branch " .. b .. " node " .. k .. "'s cost") end
      end
      local phrases = {
        -- Kit.
        "Unit " .. n(c.unit) .. " (one rank-1 Wrath). Tower " .. n(tower.hp) .. " health, Armor " .. n(tower.armor)
          .. " (leather), " .. word(tower.spellSlots) .. " spell slots",
        "**Wrath**, the kit card 5176: " .. pct(wrath.power) .. "% Nature at the nearest enemy within " .. n(wrath.range)
          .. (wrath.cd == 20 and " once a second" or " every " .. sec(wrath.cd) .. " s"),
        "**Claw** in Cat Form (" .. pct(claw.power) .. "% at the nearest within " .. n(claw.range) .. "), and **Swipe** in"
          .. " Bear Form (" .. pct(swipe.power) .. "% to the " .. n(swipe.cap) .. " nearest within " .. n(swipe.radius) .. ")",
        "with nothing within " .. n(claw.range) .. " a Feral tower waits",
        "comes on by itself once " .. n(enter.minTargets) .. " enemies stand within " .. n(enter.crowdRadius),
        "Wild Growth and Swiftmend are areas within " .. n(wg.radius) .. " of the tower",
        "with a " .. sec(tower.gcd) .. " s global cooldown (`gcd = " .. n(tower.gcd) .. "`)",
        "**Feral Charge** is the interrupt: every " .. sec(fc.cd) .. " s, the casting enemy within " .. n(fc.range)
          .. " takes " .. pct(fc.power) .. "%",
        "outlasts the row's " .. sec(fc.lockTicks) .. " s lockout), and it is rooted for " .. sec(fc.rootTicks) .. " s",
        "its " .. pct(fc.power) .. "% lands on the casters it stops alone",
        "The " .. sec(fc.cd) .. " s cooldown is what limits it",
        "a thicket for " .. sec(thicket.life) .. " s, every " .. sec(grasp.cd) .. " s, at a clicked point within "
          .. n(grasp.range) .. ". Every " .. sec(pulse.cd) .. " s it deals " .. pct(pulse.power)
          .. "% of the unit to every enemy within " .. n(pulse.radius) .. " and roots each one a root takes on for "
          .. sec(pulse.rootTicks) .. " s",
        "combo points (" .. combo.id .. ", 0 to " .. n(combo.cap) .. ",",
        "Eclipse charges (" .. eclipse.id .. ", 0 to " .. n(eclipse.cap) .. ", all lost " .. sec(eclipse.decay)
          .. " s after the last gain), Swipes toward Maul (" .. ctr(I.SWINGS).id .. ", dropped as Cat Form comes back)"
          .. " and Lifebloom's stacks (" .. ctr(I.LIFEBLOOM).id .. ")",
        -- Families.
        "Hurricane: " .. sec(hurr) .. " s of " .. pct(hp.power) .. "% of Wrath on every enemy each second, their attacks "
          .. pct(hp.atkSlowBp) .. "% slower (1)",
        "Berserk: " .. sec(berserk) .. " s of Primal Bite at the " .. n(bb.cap) .. " nearest within " .. n(bb.radius)
          .. " each second",
        "Tranquility: " .. sec(tranq) .. " s of blooms every " .. sec(tp.cd) .. " s at the tower",
        -- Balance.
        "**Moonkin Form**: +" .. n(mod(I.C_MOONKIN, 1)) .. " Armor, +" .. pct(mod(I.C_MOONKIN, 2)) .. "% spell damage and +"
          .. pct(mod(I.C_MOONKIN, 3)) .. "% spell crit",
        "**Starfire**: " .. pct(sf.power) .. "% Arcane at the biggest enemy within " .. n(sf.range),
        "the healthiest otherwise) every " .. sec(sf.cd) .. " s, holding the cast bar " .. sec(sf.busy) .. " s",
        "thrown " .. n(ty.knock) .. " back and slowed by " .. (ty.slowBp == 5000 and "half" or pct(ty.slowBp) .. "%")
          .. " for " .. sec(ty.slowTicks) .. " s",
        "Its Rank cards raise Starfire " .. pct(sf.rankBp) .. "% a rank (" .. atIV(sf) .. "% at IV) and Typhoon "
          .. pct(ty.rankBp) .. "% (" .. atIV(ty) .. "% at IV)",
        "**Moonfire** (" .. pct(mf.power) .. "% and " .. perSec(mfDot) .. "% a second for " .. sec(mfDot.duration)
          .. " s) and **Insect Swarm** (" .. perSec(isDot) .. "% a second for " .. sec(isDot.duration)
          .. " s, its carrier dealing " .. pct(isDot.weakenBp) .. "% less) each hit the biggest enemy and the "
          .. n(mf.cap) .. " enemies nearest it within " .. n(mf.splash) .. ", every " .. sec(mf.cd) .. " s",
        "**Entangling Roots**: every " .. sec(roots.cd) .. " s, a " .. sec(roots.rootTicks) .. " s root and "
          .. perSec(rootsDot) .. "% a second for " .. sec(rootsDot.duration)
          .. " s on the nearest enemy still walking toward the tower that a root takes on, " .. n(roots.minRange)
          .. " or more out; then the nearest enemy " .. n(roots.minRange) .. " or more out",
        "stores a charge, " .. n(eclipse.cap) .. " at most; a charge makes the next Starfire " .. pct(ecl.power) .. "% in "
          .. sec(ecl.busy) .. " s, ahead of every other cast, " .. pct(ecl.rankBp) .. "% more a rank of Moonkin Form",
        "**Nature's Grace** (a crit from a direct spell makes the next " .. sec(bf(I.NG_BUFF).duration) .. " s of casts "
          .. pct(bf(I.NG_BUFF).mods[1].value) .. "% faster)",
        "**Improved Starfire** (" .. pct(trig(I.C_IMP_SF).chance) .. "% of Starfire hits stun " .. sec(sfStun.stunTicks)
          .. " s)",
        "**Genesis** (+" .. pct(mod(I.C_GENESIS)) .. "% periodic damage)",
        "**Vengeance** (+" .. pct(mod(I.C_VENGEANCE)) .. "% spell crit damage)",
        "**Overgrowth** (Roots " .. word((BP + mod(I.C_OVERGROWTH, 1)) / BP) .. " times as often, so "
          .. word((BP + mod(I.C_OVERGROWTH, 1)) / BP) .. " enemies rooted at once, and its damage "
          .. (mod(I.C_OVERGROWTH, 2) == BP and "doubled" or "+" .. pct(mod(I.C_OVERGROWTH, 2)) .. "%") .. ")",
        "(node 2: every " .. sec(sun.cd) .. " s, " .. pct(sun.power) .. "% and " .. perSec(sunDot) .. "% a second for "
          .. sec(sunDot.duration) .. " s on the densest pack's target and every enemy within " .. n(sun.splash) .. " of it)",
        "(node 3: every " .. sec(sfs.cd) .. " s, " .. sec(bf(I.STARFALL_BUFF).duration) .. " s of stars, "
          .. word(20 / star.cd) .. " a second, each " .. pct(star.power) .. "% at a random enemy within " .. n(star.range)
          .. " and " .. pct(star.splashBp) .. "% within " .. n(star.splash) .. " of it)",
        -- Feral.
        "**Feral**, the starter (card " .. card(I.C_CAT).id .. ", Cat Form's icon)",
        "its note names them (\"" .. keys["CARD_" .. I.C_CAT .. "_NOTE"].text .. "\")",
        "+" .. pct(mod(I.C_CAT, 1)) .. "% melee damage (the strikes and the bleeds they put), +" .. pct(mod(I.C_CAT, 2))
          .. "% tower health, and three swings on the cast bar while an enemy stands within " .. n(claw.range),
        "**Claw** (" .. pct(claw.power) .. "% at Wrath's rank, a combo point)",
        "all spent, " .. pct(bite.perPoint * combo.cap) .. "% at " .. word(combo.cap) .. ", at the healthiest enemy in reach",
        "nearest within " .. n(swipe.radius) .. ", holding the cast bar " .. sec(swipe.busy) .. " s)",
        "and gives " .. pct(-bear.mods[1].value) .. "% less damage taken",
        "The hold is read as the form is " .. (keep.buffLeft == 10 and "half a second" or sec(keep.buffLeft) .. " s")
          .. " from its end, every " .. sec(bear.duration - keep.buffLeft) .. " s",
        "Each form holds at least " .. sec(lock.duration) .. " s",
        "every return drops the Swipes, starts the " .. sec(lock.duration) .. " s lock",
        "plus Furor's " .. n(furor) .. " points for the shift",
        "**Rake**: every " .. sec(rake.cd) .. " s, " .. pct(rake.power) .. "% and a bleed of " .. perSec(rakeB)
          .. "% a second for " .. sec(rakeB.duration) .. " s",
        "**Rip**: every point from " .. word(rip.cost) .. " into a bleed of " .. ripSec .. "% a second each for "
          .. sec(ripB.duration) .. " s (" .. n(ripSec * combo.cap) .. "% a second at " .. word(combo.cap) .. ")",
        "**Pounce**, a leap: every " .. sec(pounce.cd) .. " s, a " .. sec(pounce.stunTicks) .. " s stun and a bleed of "
          .. perSec(pounceB) .. "% a second for " .. sec(pounceB.duration) .. " s on an enemy on its way in, "
          .. n(pounce.minRange) .. " to " .. n(pounce.range) .. " out",
        "**Primal Bite**: " .. pct(pb.power) .. "% every " .. sec(pb.cd) .. " s",
        "a stacking bleed (" .. perSec(lac) .. "% a second a stack, " .. sec(lac.duration) .. " s, " .. n(lac.stackCap)
          .. " stacks)",
        "**Frenzied Regeneration** (each finisher heals the tower " .. pct(trig(I.C_FRENZIED).a) .. "% of its maximum health)",
        "**Rend and Tear** (+" .. pct(mod(I.C_REND)) .. "% melee damage to bleeding enemies)",
        "**Furor** (" .. n(furor) .. " points as Cat Form comes back and as each wave starts in Cat Form, and a "
          .. pct(fs.power) .. "% Swipe to the " .. n(fs.cap) .. " nearest within " .. n(fs.radius) .. " as Bear Form starts)",
        "(node 7: " .. pct(shred.power) .. "% every " .. sec(shred.cd) .. " s at the nearest in reach, "
          .. pct(shred.power * (BP + shred.vsBp) / BP) .. "% at a rooted or stunned one",
        "(node 8: every " .. sec(bash.cd) .. " s,",
        "Bash stuns " .. sec(longer(bash.stunTicks, brutal[1].value)) .. " s, Pounce "
          .. sec(longer(pounce.stunTicks, brutal[2].value) - pounce.stunTicks) .. " s longer and Feral Charge comes back "
          .. sec(fc.cd - faster(fc.cd, brutal[3].value)) .. " s sooner",
        -- Restoration.
        "**Tree of Life**: +" .. pct(mod(I.C_TREE)) .. "% tower health, and it summons a treant every " .. sec(ts.cd)
          .. " s while fewer than " .. n(ts.petCap) .. " stand (" .. n(treant.hp) .. " health, " .. sec(treant.life)
          .. " s of life, a " .. pct(tb.power) .. "% bite " .. everySecond(tb.cd) .. " at the nearest enemy)",
        "A treant that wilts or falls blooms: " .. pct(bloom.power) .. "% Nature to every enemy within " .. n(bloom.radius)
          .. " of it",
        "**Force of Nature**: " .. word(fon.count) .. " treants every " .. sec(fon.cd) .. " s",
        "**Thorns**: each melee hit on the tower or a treant answers with " .. pct(thorns.power) .. "% Nature",
        sec(trig(I.C_REJUV).b) .. " s later the ally with the most enemies around it then blooms",
        "**Wild Growth**: every " .. sec(wg.cd) .. " s, " .. pct(wg.power) .. "% within " .. n(wg.radius)
          .. " of each of the " .. n(wg.allies) .. " allies",
        "**Swiftmend**: every " .. sec(sm.cd) .. " s, " .. pct(sm.power) .. "% within " .. n(sm.radius) .. " of the best one",
        "**Naturalist** (+" .. pct(mod(I.C_NATURALIST)) .. "% pet damage, " .. n(card(I.C_NATURALIST).maxPicks) .. " picks)",
        "**Gift of Nature** (+" .. pct(mod(I.C_GIFT)) .. "% bloom damage, " .. n(card(I.C_GIFT).maxPicks) .. " picks)",
        "**Living Spirit** (treants +" .. pct(mod(I.C_LIVING_SPIRIT, 1)) .. "% health, +" .. pct(mod(I.C_LIVING_SPIRIT, 2))
          .. "% life)",
        "**Earthmother** (heals over time " .. pct(mod(I.C_EARTHMOTHER)) .. "% faster)",
        "**Nature's Swiftness** (a bloom's hit roots every enemy within " .. n(nsRoot.radius) .. " of its target for "
          .. sec(nsRoot.rootTicks) .. " s, every " .. nsIcd .. " s at most)",
        "(node 12: a stack every " .. sec(lbt.cd) .. " s; the " .. NTH[ctr(I.LIFEBLOOM).cap] .. " blooms " .. pct(lbb.power)
          .. "% within " .. n(lbb.radius) .. " of the tower)",
        "(node 14: every " .. sec(es.cd) .. " s, " .. sec(bf(I.EFFLO_BUFF).duration) .. " s of "
          .. pct(ep.power * 20 / ep.cd) .. "% a second within " .. n(ep.radius) .. " of the treant",
        -- Tree.
        "Root + 5 nodes per branch, costs " .. table.concat(costs, ", ") .. "; the placeable node 16 (cost "
          .. n(node(16).cost) .. ")",
        "a Field pulse " .. everySecond(hp.cd) .. " for " .. sec(hurr) .. " s, " .. pct(hp.power)
          .. "% of Wrath at its rank on every enemy, attacks " .. pct(hp.atkSlowBp) .. "% slower for "
          .. n(hp.atkSlowTicks) .. " ticks",
        "**Lunar Eclipse** (4): each Starfire gives the next " .. n(bf(I.LUNAR_BUFF).charges) .. " Wraths +"
          .. pct(bf(I.LUNAR_BUFF).mods[1].value) .. "% crit",
        "**Eye of the Storm** (5): Hurricane lasts " .. sec(hurrLong) .. " s and slows what it hits by "
          .. pct(eye.slowBp) .. "%",
        "**Berserk** (6): for " .. sec(berserk) .. " s, Primal Bite at its rank (rank 1 when not owned) at the "
          .. n(bb.cap) .. " nearest within " .. n(bb.radius) .. " " .. everySecond(bb.cd),
        "**Berserk Mastery** (10): Berserk lasts " .. sec(berserkLong) .. " s and its bites take up to "
          .. n(bb.cap + node(10).mods[2].value) .. " enemies",
        "**Tranquility** (11): for " .. sec(tranq) .. " s, every " .. sec(tp.cd) .. " s, " .. pct(tp.power)
          .. "% of Wrath at its rank within " .. n(tp.radius) .. " of the tower",
        "a treant sprouts every " .. sec(spr.cd) .. " s, " .. n(spr.petCap) .. " of its kind at most",
        "**Grove Guardians** (13): every treant summoned from then on taunts the " .. n(gt.cap)
          .. " nearest enemies within " .. n(gt.radius) .. " for " .. sec(gt.tauntTicks) .. " s as it arrives",
        "**Improved Tranquility** (15): Tranquility lasts " .. sec(tranqLong) .. " s, " .. n(tranqLong / tp.cd)
          .. " pulses, and each pulse also roots for " .. sec(troot.rootTicks) .. " s",
        "Nature's Swiftness hears them, once every " .. nsIcd .. " s at most",
        -- Card text: the kit card's look in a Feral run.
        "the face \"" .. keys.LOOK_DRUID_5176_FACE.text .. "\" and the note \"" .. keys.LOOK_DRUID_5176_NOTE.text .. "\"",
        -- Balance numbers.
        "A treant walks " .. n(treant.speed) .. " sub-units a tick",
        "Tree of Life refills its treants to " .. n(ts.petCap) .. " every " .. sec(ts.cd) .. " s; Force of Nature's "
          .. word(fon.count) .. " come every " .. sec(fon.cd) .. " s whatever stands; Tranquility's sprouts refill to "
          .. n(spr.petCap) .. " of their own kind, so the grove holds " .. n(grove) .. " treants at most ("
          .. n(ts.petCap) .. " + " .. n(fon.petCap) .. " + " .. n(spr.petCap) .. ")",
        "Nature's Swiftness fires at most once every " .. nsIcd .. " s",
        "with a far-death limit of " .. n(T.classFile("DRUID").options.feel[1].farDeaths) .. "%",
        "Feral's alive limit is " .. n(T.classFile("DRUID").options.feel[2].aliveMean) .. ", under the melee role's "
          .. n(T.Feel.GATES.melee.aliveMean),
        "Bear Form's " .. pct(-bear.mods[1].value) .. "% less taken",
        -- Departures.
        "(+" .. n(mod(I.C_MOONKIN, 1)) .. " Armor, on the card's note) and adds +" .. pct(mod(I.C_MOONKIN, 2))
          .. "% spell damage and +" .. pct(mod(I.C_MOONKIN, 3)) .. "% spell crit",
        "(Bite " .. pct(bite.perPoint) .. "% a point, Rip " .. ripSec .. "% a second a point)",
        "**Bear Form** gives " .. pct(-bear.mods[1].value) .. "% less damage taken rather than armour",
        "**Feral's +" .. pct(mod(I.C_CAT, 1)) .. "%** stands for Cat Form's attack power",
        "Its +" .. pct(mod(I.C_CAT, 2)) .. "% health stands for",
        "a Feral tower has " .. n(tower.hp * (BP + mod(I.C_CAT, 2)) / BP) .. " health at Armor " .. n(tower.armor)
          .. ", beside the plate Warrior's " .. n(war.hp) .. " at Armor " .. n(war.armor),
        "**Claw** deals " .. pct(claw.power) .. "%",
        "**Swipe** takes the " .. n(swipe.cap) .. " nearest, not 3",
        "**Furor** gives its " .. n(furor) .. " points",
        "**Pounce** comes every " .. sec(pounce.cd) .. " s, and its bleed is the heavy one, " .. perSec(pounceB)
          .. "% a second for " .. sec(pounceB.duration) .. " s, twice Rake's",
        "a leap at an enemy on its way in, " .. n(pounce.minRange) .. " to " .. n(pounce.range) .. " out",
        "into health, " .. pct(trig(I.C_FRENZIED).a) .. "% of the tower's maximum a finisher",
        "lengthens Pounce's bleed (" .. sec(pounceB.duration) .. " s to " .. sec(longer(pounceB.duration, brutal[2].value))
          .. " s)",
        "**Treants**: " .. n(treant.hp) .. " health and a " .. pct(tb.power) .. "% bite, " .. n(ts.petCap)
          .. " at most from Tree of Life",
        "**Tranquility** sprouts a treant each pulse up to " .. n(spr.petCap)
          .. " of its own, so that with Tree of Life's and Force of Nature's the grove stays at " .. n(grove),
        "**Wild Growth** takes " .. n(wg.allies) .. " allies, not 5, and **Swiftmend** deals " .. pct(sm.power) .. "%",
        "**Naturalist** is +" .. pct(mod(I.C_NATURALIST)) .. "% a pick, " .. n(card(I.C_NATURALIST).maxPicks) .. " picks",
        "**Moonfire and Insect Swarm** hit " .. n(mf.cap + 1) .. " enemies, and Moonfire comes back every "
          .. sec(mf.cd) .. " s",
        "**Typhoon** deals " .. pct(ty.power) .. "% every " .. sec(ty.cd) .. " s",
        "**Starfire** deals " .. pct(sf.power) .. "% at rank I, not 350%, and Moonkin Form's casts gain "
          .. pct(sf.rankBp) .. "% a rank (Typhoon " .. pct(ty.rankBp) .. "%), not 35%",
        "Eclipse's Starfire keeps its " .. pct((ecl.power - sf.power) * BP / sf.power) .. "% over Starfire ("
          .. pct(ecl.power) .. "%)",
        "**Tree of Life** gives the tower " .. pct(mod(I.C_TREE)) .. "% more health",
        "with a treant every " .. sec(ts.cd) .. " s, the value picker that opens Tree of Life",
        "the sturdiest form: " .. n(tower.hp * (BP + mod(I.C_TREE)) / BP) .. " health, against Feral's "
          .. n(tower.hp * (BP + mod(I.C_CAT, 2)) / BP) .. " and Moonkin Form's " .. n(tower.hp),
        "Moonkin Form " .. n(tower.hp) .. " health at Armor " .. n(tower.armor + mod(I.C_MOONKIN, 1)) .. ", Feral "
          .. n(tower.hp * (BP + mod(I.C_CAT, 2)) / BP) .. " at Armor " .. n(tower.armor) .. ", Tree of Life "
          .. n(tower.hp * (BP + mod(I.C_TREE)) / BP) .. " at Armor " .. n(tower.armor),
        "the class's set with the tower at " .. n(tough.tower.hp) .. " health and the Feral card's +"
          .. pct(toughFeral) .. "% health, a Feral tower of " .. n(tough.tower.hp * (BP + toughFeral) / BP),
        "at most " .. n(T.randomGate(T.classFile("DRUID").options)) .. " (`randomGate`)",
        "The part is held on " .. crossForms .. "'s wins alone, the class's `gate` test option (`crossOn = { "
          .. table.concat(T.classFile("DRUID").options.gate.crossOn, ", ") .. " }`)",
        "**Thorns** answers the attacker for " .. pct(thorns.power) .. "% Nature",
        "it deals a fixed " .. pct(pulse.power) .. "% of the unit",
      }
      local missing = {}
      for _, p in ipairs(phrases) do
        if not page:find(p, 1, true) then missing[#missing + 1] = p end
      end
      check(#missing == 0, "druid.md does not say:\n" .. table.concat(missing, "\n"))
      check(#phrases >= 90, "phrases: " .. #phrases)
      -- docs/classes.md names the Druid's gate rule as its option states it.
      local rule = "The Druid states " .. crossForms .. ":"
      check(T.readFile(T.root .. "/docs/classes.md"):gsub("%s+", " "):find(rule, 1, true), "docs/classes.md says: " .. rule)
    end },

    -- The feel gates fail only when a run misses a limit, so a loosened
    -- limit passes them: this test holds each family's limits as the
    -- option writes them and as the gates read them over the role's
    -- defaults.
    { "the feel option holds every family's role and limits: Balance ranged, far deaths 3%; Feral melee, alive mean 22, on a tougher Feral tower; Restoration none", function()
      local feel = T.classFile("DRUID").options.feel
      local function limits(t)
        local parts = {}
        for _, k in ipairs(T.sortedKeysAny(t)) do
          if k ~= "role" then parts[#parts + 1] = k .. "=" .. tostring(t[k]) end
        end
        return table.concat(parts, " ")
      end
      local written = {}
      for _, f in ipairs(T.sortedKeysAny(feel)) do
        local e = feel[f]
        written[#written + 1] = tostring(f) .. " "
          .. (type(e) == "table" and tostring(e.role) .. " " .. limits(e) or tostring(e))
      end
      eq(table.concat(written, "; "), "1 ranged farDeaths=3; 2 melee aliveMean=22", "the option as written")
      local read = {}
      for _, g in ipairs(T.Feel.gates({ feel = feel })) do
        read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
      end
      eq(table.concat(read, "; "), "1 ranged aliveMax=250 farDeaths=3; "
        .. "2 melee aliveMax=250 aliveMean=22 crowdTicks=40 nearDamage=60 nearDeaths=60", "the limits the gates read")
      -- Feral's gate alone plays the tougher Feral tower: the Druid's set
      -- with the tower's health and Feral's health bonus raised, nothing
      -- else changed.
      local sets = T.classFile("DRUID").options.feelSets
      eq(table.concat(T.sortedKeysAny(sets), " ") .. " " .. sets[2], "2 DRUID_FEEL", "the Feral gate's set")
      local tough, shipped = T.deepCopy(ns.Content.sets.DRUID_FEEL), ns.Content.sets.DRUID
      local function feralHp(c)
        for _, card in ipairs(c.cards) do
          if card.id == C_CAT then return card.mods[2] end
        end
      end
      eq(feralHp(tough).stat, D.M_MAX_HP, "Feral's second modifier is its health")
      eq(tough.tower.hp .. " " .. feralHp(tough).value, "1750 10000", "a 1750 tower, Feral +100% health")
      eq(math.floor(tough.tower.hp * (BP + feralHp(tough).value) / BP), 3500, "a Feral tower of 3500")
      check(tough.tower.hp > shipped.tower.hp and feralHp(tough).value > feralHp(shipped).value, "both tougher")
      tough.tower.hp, feralHp(tough).value = shipped.tower.hp, feralHp(shipped).value
      eq(Sim.contentHash(tough), Sim.contentHash(shipped), "and the Druid's content otherwise")
    end },

    -- A node's face is the tree tooltip's text, which wraps; every other
    -- string here shows on one line.
    { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
      local MAX = 36
      local keys, L = T.localeKeys()
      local spec = Sim.compile(ns.Content.sets.DRUID)
      local own, long, checked = {}, {}, 0
      local function fits(key, text)
        checked = checked + 1
        if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
      end
      for key, v in pairs(keys) do
        if v.file == "Locales/enUS_Druid.lua" then
          local id = tonumber(key:match("^CARD_(%d+)") or "")
          if id then own[id] = true end
          if id or key:match("^NODE_DRUID_%d+$") or key:match("^ABILITY_DRUID_") or key:match("^BRANCH_DRUID_")
            or key:match("^LOOK_DRUID_")
            or key == "PLACE_DRUID" or key == "CLASS_DRUID" then
            fits(key, v.text)
          end
        end
      end
      local ROMAN = { "I", "II", "III", "IV" }
      for c = 1, spec.cardN do
        local card = spec.cards[c]
        if own[card.id] and card.hidden == 0 and card.kind == D.CARD_SPELL and card.maxRank > 1 then
          local name = L["CARD_" .. card.id]
          fits("Rank " .. card.id, name .. " " .. ROMAN[card.maxRank])
          fits("Rank face " .. card.id, L.RANK_FACE_FMT:format(name, ROMAN[card.maxRank]))
        end
      end
      -- The kit card's Rank cards read its look's name in a Feral run.
      local look = L.LOOK_DRUID_5176
      fits("Rank look 5176", look .. " " .. ROMAN[spec.cards[spec.cardIndex[C_WRATH]].maxRank])
      fits("Rank look face 5176", L.RANK_FACE_FMT:format(look, ROMAN[spec.cards[spec.cardIndex[C_WRATH]].maxRank]))
      table.sort(long)
      check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
      for _, key in ipairs({ "CARD_768_NOTE", "CARD_24858_FACE", "CARD_439745_NOTE", "CARD_8983_NOTE",
        "LOOK_DRUID_5176_FACE", "LOOK_DRUID_5176_NOTE" }) do
        check(keys[key] and keys[key].file == "Locales/enUS_Druid.lua", key .. " is checked")
      end
      check(checked >= 120, "strings checked: " .. checked)
    end },
  },
}
