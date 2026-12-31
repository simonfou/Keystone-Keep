-- The Paladin's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/paladin.md.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local check, eq, own = T.check, T.eq, T.own
local World, Abil, Buff = Sim.World, Sim.Abil, Sim.Buff
local BP = D.BP

-- Ids the tests read, from Content/Paladin.lua.
local JUDGEMENT, HOLY_STRIKE, HOJ, HAMMER_PULSE = 2001, 2002, 2003, 2005
local ULT_WRATH, ULT_BULWARK, BULWARK_BURST, ULT_AW, TWIN_VIGIL, HALLOWED_PULSE = 2006, 2007, 2008, 2009, 2010, 2012
local JUDGE_RIGHT, RIGHT_HIT, JUDGE_FURY, FURY_HIT, JUDGE_COMMAND = 2020, 2021, 2022, 2023, 2024
local COMMAND_HIT, JUDGE_CRUSADER, JUDGE_JUSTICE, JUSTICE_STUN, JUDGE_WISDOM = 2025, 2026, 2027, 2028, 2029
local HOLY_SHOCK, LIGHTS_VIGIL, EXORCISM, FAVOR, GLIMMER_BURST = 2040, 2041, 2042, 2043, 2044
local CONSECRATION, CONSEC_FIRST, HS_CAST, HS_HIT, RET_AURA_HIT = 2060, 2061, 2062, 2063, 2064
local RIGHTEOUS_HAMMER, AVENGERS_SHIELD, FURY_NOVA, RF_MARK, RF_TARGET = 2065, 2066, 2067, 2068, 2069
local HAMMER_OF_WRATH, DIVINE_STORM = 2080, 2081
local VIGIL_MARK, VIGIL2, GLIMMER, JUDGED, CRUSADER_AMP, HALLOWED_AMP = 2400, 2401, 2403, 2404, 2405, 2406
local FURY_SHIELD, FAVOR_BUFF, HS_BUFF, BULWARK_SHIELD, AW_BUFF = 2450, 2451, 2452, 2453, 2454
local ART_BUFF, VENGEANCE_BUFF, TWIST_BUFF = 2455, 2456, 2457
local SWIFT, RECKONING, BULWARK_STORE = 2500, 2501, 2502
local W_HAMMER, W_RIGHT, W_FURY, W_COMMAND, W_CRUSADER, W_JUSTICE, W_WISDOM = 2600, 2601, 2602, 2603, 2604, 2605, 2606
local C_STRIKE, C_RIGHT, C_SHOCK, C_VIGIL, C_EXORCISM, C_WISDOM = 679, 21084, 1311606, 1310911, 879, 20166
local C_HOLY_POWER, C_ILLUMINATION, C_FAVOR, C_INFUSION, C_PURIFYING, C_PRECISION, C_GLIMMER =
  5923, 20210, 20216, 426065, 429144, 1310904, 287268
local C_FURY, C_CONSEC, C_HSHIELD, C_RET_AURA, C_HOTR, C_FURY_BURST, C_RF = 1311649, 26573, 20925, 7294, 407632,
  1314103, 20468
local C_RECKONING, C_SACRED_DUTY, C_AVENGERS = 20177, 1224697, 31935
local C_COMMAND, C_CRUSADER, C_JUSTICE, C_HOW, C_STORM, C_IMP_JUDGE = 20375, 21082, 20164, 24275, 407778, 25956
local C_SWIFT, C_ARBITER, C_VENGEANCE, C_CONVICTION, C_TWIST = 1310994, 1311087, 20049, 20117, 1310735

-- The same ids, for the faces test.
local I = {
  JUDGEMENT = JUDGEMENT,
  HOLY_STRIKE = HOLY_STRIKE,
  HOJ = HOJ,
  HAMMER_PULSE = HAMMER_PULSE,
  ULT_WRATH = ULT_WRATH,
  BULWARK_BURST = BULWARK_BURST,
  JUDGE_RIGHT = JUDGE_RIGHT,
  RIGHT_HIT = RIGHT_HIT,
  JUDGE_FURY = JUDGE_FURY,
  FURY_HIT = FURY_HIT,
  JUDGE_COMMAND = JUDGE_COMMAND,
  COMMAND_HIT = COMMAND_HIT,
  JUDGE_CRUSADER = JUDGE_CRUSADER,
  JUDGE_JUSTICE = JUDGE_JUSTICE,
  JUSTICE_STUN = JUSTICE_STUN,
  JUDGE_WISDOM = JUDGE_WISDOM,
  HOLY_SHOCK = HOLY_SHOCK,
  LIGHTS_VIGIL = LIGHTS_VIGIL,
  EXORCISM = EXORCISM,
  FAVOR = FAVOR,
  GLIMMER_BURST = GLIMMER_BURST,
  CONSECRATION = CONSECRATION,
  CONSEC_FIRST = CONSEC_FIRST,
  HS_HIT = HS_HIT,
  RET_AURA_HIT = RET_AURA_HIT,
  RIGHTEOUS_HAMMER = RIGHTEOUS_HAMMER,
  AVENGERS_SHIELD = AVENGERS_SHIELD,
  FURY_NOVA = FURY_NOVA,
  RF_MARK = RF_MARK,
  HAMMER_OF_WRATH = HAMMER_OF_WRATH,
  DIVINE_STORM = DIVINE_STORM,
  JUDGED = JUDGED,
  CRUSADER_AMP = CRUSADER_AMP,
  HALLOWED_AMP = HALLOWED_AMP,
  FURY_SHIELD = FURY_SHIELD,
  FAVOR_BUFF = FAVOR_BUFF,
  HS_BUFF = HS_BUFF,
  BULWARK_SHIELD = BULWARK_SHIELD,
  AW_BUFF = AW_BUFF,
  ART_BUFF = ART_BUFF,
  VENGEANCE_BUFF = VENGEANCE_BUFF,
  SWIFT = SWIFT,
  RECKONING = RECKONING,
  W_HAMMER = W_HAMMER,
  W_FURY = W_FURY,
  W_COMMAND = W_COMMAND,
  W_CRUSADER = W_CRUSADER,
  W_JUSTICE = W_JUSTICE,
  W_WISDOM = W_WISDOM,
  C_HOLY_POWER = C_HOLY_POWER,
  C_ILLUMINATION = C_ILLUMINATION,
  C_INFUSION = C_INFUSION,
  C_PURIFYING = C_PURIFYING,
  C_PRECISION = C_PRECISION,
  C_RECKONING = C_RECKONING,
  C_SACRED_DUTY = C_SACRED_DUTY,
  C_IMP_JUDGE = C_IMP_JUDGE,
  C_ARBITER = C_ARBITER,
  C_CONVICTION = C_CONVICTION,
  HS_CAST = HS_CAST,
  RF_TARGET = RF_TARGET,
  TWIN_VIGIL = TWIN_VIGIL,
  VIGIL_MARK = VIGIL_MARK,
  GLIMMER = GLIMMER,
  BULWARK_STORE = BULWARK_STORE,
  TWIST_BUFF = TWIST_BUFF,
  C_STRIKE = C_STRIKE,
  C_CONSEC = C_CONSEC,
  C_RIGHT = C_RIGHT,
  C_GLIMMER = C_GLIMMER,
  C_AVENGERS = C_AVENGERS,
  C_TWIST = C_TWIST,
}

-- The six Seals: card, ward and judgement.
local SEALS = {
  { card = C_RIGHT, ward = W_RIGHT, judge = JUDGE_RIGHT },
  { card = C_FURY, ward = W_FURY, judge = JUDGE_FURY },
  { card = C_COMMAND, ward = W_COMMAND, judge = JUDGE_COMMAND },
  { card = C_CRUSADER, ward = W_CRUSADER, judge = JUDGE_CRUSADER },
  { card = C_JUSTICE, ward = W_JUSTICE, judge = JUDGE_JUSTICE },
  { card = C_WISDOM, ward = W_WISDOM, judge = JUDGE_WISDOM },
}

-- The Paladin on a tower that does not fall, with the given waves (the
-- tough waves by default) on the legacy roster, and every enemy's health
-- times hpX. The legacy archers and casters attack from within Holy
-- Strike's reach, so that the base attack reaches each of them: they
-- still attack from range, and the casters cast.
local function content(waves, hpX)
  local c = T.deepCopy(ns.Content.sets.PALADIN)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  T.withToughWaves(c, waves)
  local reach
  for _, a in ipairs(c.abilities) do
    if a.id == c.tower.abilities[1] then reach = a.range end
  end
  for _, e in ipairs(c.enemies) do
    e.hp = e.hp * (hpX or 1)
    if (e.range or 0) > reach then e.range = reach end
  end
  return c
end

local K = ns.Content.legacyKinds
-- A steady pack of hardy swarmers and two casters, then the boss's wave.
local PACK = {
  { at = 0, groups = {
    { enemy = K.SWARMER, count = 12, every = 10, delay = 0 },
    { enemy = K.CASTER, count = 2, every = 40, delay = 20 },
  } },
  { at = 1500, groups = { { enemy = K.BOSS, count = 1, every = 1, delay = 0 } } },
}
ns.Content.sets.PALADIN_CASE = content(PACK, 1000)

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids) do n = n + 2 ^ (id - 1) end
  return n
end

local function newRun(nodes, ult)
  return Sim.newRun({ seed = 11, keystone = 1, class = "PALADIN_CASE", nodes = bits(nodes or {}), ult = ult or 0 })
end

-- Steps w until tick limit, skipping every draft and calling each(w)
-- before every step; on(kind, a, b, x, y, v, tick) hears every event.
local function run(w, limit, on, each)
  while w.status == "running" and w.tick < limit do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    if each then each(w) end
    local tick = w.tick
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if on then on(kind, a, b, x, y, v, tick) end
    end)
  end
end

-- The ticks at which ability id fired (shot and area events), in order.
local function firings(w, limit, id, each)
  local out = {}
  run(w, limit, function(kind, a, b, x, y, v, tick)
    if (kind == "shot" and v == id) or (kind == "area" and b == id) then
      if out[#out] ~= tick then out[#out + 1] = tick end
    end
  end, each)
  return out
end

-- The Paladin on a tower that does not fall, never dodges and has no
-- crit chance, with no wave before tick 100000: the tests park the enemies they
-- need and fire rows by hand.
local AIM = content({ { at = 100000, groups = { { enemy = K.SWARMER, count = 1, every = 1, delay = 0 } } } }, 1000)
AIM.tower.mods = { { stat = D.M_CRIT, value = -D.BASE_CRIT } }
ns.Content.sets.PALADIN_AIM = AIM
-- The same with every hit a crit, and on the plate tower's health.
local SURE = T.deepCopy(AIM)
SURE.tower.mods = { { stat = D.M_CRIT, value = 9500 } }
ns.Content.sets.PALADIN_SURE = SURE
local PLATE = T.deepCopy(AIM)
PLATE.tower.hp = ns.Content.sets.PALADIN.tower.hp
ns.Content.sets.PALADIN_PLATE = PLATE

local function aimRun(nodes, ult, class)
  return Sim.newRun({ seed = 11, keystone = 1, class = class or "PALADIN_AIM", nodes = bits(nodes or {}), ult = ult or 0 })
end

-- Spawns an enemy of content kind standing still at (x, y) arena units.
local function park(w, kind, x, y)
  local e = 0
  for i = 1, w.spec.enemyN do
    if w.spec.enemies[i].kind == kind then e = i end
  end
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * World.SUB, y * World.SUB
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- The same, walking in on its ray at its own speed.
local function walker(w, kind, x, y)
  local s = park(w, kind, x, y)
  w.ent.speed[s] = w.spec.enemies[w.ent.spec[s]].speed
  w.ent.dist[s] = math.floor(math.sqrt(x * x + y * y) * World.SUB)
  return s
end

-- The live row of ability id, whoever owns it (the tower or the Seal).
local function rowOf(w, id)
  return Sim.Trigger.rowOf(w, w.spec.abilityIndex[id])
end

-- Fires the live row of ability id by hand. Returns whether it fired,
-- its first target, by enemy slot the hits it dealt, their damage and
-- their crits, and by ability id the shots and areas it and its triggers
-- fired.
local function fire(w, id)
  Sim.drainEvents(w, function() end)
  local fired, first = Abil.fire(w, rowOf(w, id))
  local byId, n, dmg, crit, shots = {}, {}, {}, {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then
      local h = byId[b] or { 0, 0, 0 }
      h[1], h[2], h[3] = h[1] + 1, h[2] + math.floor(v / 2), h[3] + v % 2
      byId[b] = h
    elseif kind == "shot" then
      shots[v] = (shots[v] or 0) + 1
    elseif kind == "area" then
      shots[b] = (shots[b] or 0) + 1
    end
  end)
  for s = 1, w.ent.count do
    local h = byId[w.ent.id[s]]
    if w.ent.team[s] == World.TEAM_ENEMY and h then n[s], dmg[s], crit[s] = h[1], h[2], h[3] end
  end
  return fired, first, n, dmg, crit, shots
end

-- Puts the row of ability id on a long cooldown.
local function hold(w, id)
  local r = rowOf(w, id)
  if r > 0 then w.abl.acc[r] = 1000 * BP end
end

local function cooldown(w, id) return w.abl.acc[rowOf(w, id)] end

local function valid(w, id, rank)
  local n = w.draft.n
  if n == 0 then w.draft.n = 1 end
  local ok = Sim.Draft.valid(w, w.spec.cardIndex[id], rank or 0)
  w.draft.n = n
  return ok
end

-- The row of buff id, or 0 when it is not up.
local function bufRow(w, id)
  local b = w.spec.buffIndex[id]
  for r = 1, World.BUF_MAX do
    if w.buf.state[r] ~= 0 and w.buf.spec[r] == b then return r end
  end
  return 0
end

-- The stacks of status id on slot s (1 for a status that does not stack),
-- 0 when it lacks it; and the tick it ends.
local function statusOf(w, s, id)
  local base = (s - 1) * World.STATUS_SLOTS
  for k = base + 1, base + World.STATUS_SLOTS do
    local p = w.st.spec[k]
    if p > 0 and w.spec.statuses[p].id == id then
      if w.spec.statuses[p].stackCap > 1 then return w.st.stacks[k], w.st.endAt[k] end
      return 1, w.st.endAt[k]
    end
  end
  return 0, 0
end

-- The id of the ward that holds the Seal slot, 0 when it is empty.
local function sealOf(w)
  local p = w.elem.spec[D.EARTH]
  if p == 0 then return 0 end
  return w.spec.wards[p].id
end

local function counter(w, id) return w.ctr.value[w.spec.counterIndex[id]] end

local ALL = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }

return {
  options = {
    -- Every 15 s the enemies on the board are made to live through the
    -- rest of the run, so that it stands to its end with every card:
    -- Consecration clears the ring from the start.
    step = function(w)
      if w.tick > 0 and w.tick % 300 == 0 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == T.Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- Node-owned: the tough runs own only their ultimate's node. The
    -- class tests cover them.
    untouched = {
      ["status:2401"] = "Twin Vigil's mark (node 3)",
      ["status:2406"] = "Hallowed Hammer's mark (node 5)",
      ["buff:2455"] = "the Art of War (node 13)",
    },
    -- Holy Shield, Retribution Aura, Reckoning, Fury Burst and Sacred
    -- Duty answer hits on the tower (retaliation) or keep it standing
    -- (defence).
    support = { C_HSHIELD, C_RET_AURA, C_RECKONING, C_FURY_BURST, C_SACRED_DUTY },
    families = { "holy", "protection", "retribution" },
    -- All three families fight at the ring, Holy too: Holy Strike is its
    -- base attack and 98% of its ordinary kills fall within 28, where the
    -- ranged role asks for 60% beyond. Consecration pulses within 28 every
    -- second from the start, so the ring rarely holds a crowd: the board
    -- holds 19 to 22 enemies on average, under the melee role's mean of
    -- 25. On the tool's 20 seeds the crowd share clears its limit by
    -- 21.2, 22.6 and 24.0 points (Holy, Protection, Retribution) and the
    -- alive mean by 3.6, 3.6 and 2.7 enemies (3.7, 3.4 and 3.5 on 40
    -- seeds): the family scripts' runs end on wave 13.8 to 15.4 on
    -- average, before the waves that hold the most enemies. What shows the
    -- fight is at the ring is where the enemies die and where the damage
    -- lands: 98% to 99% of the ordinary deaths and 94% to 97% of the
    -- damage fall within 28.
    feel = {
      [1] = { role = "melee", aliveMean = 18, crowdTicks = 30 },
      [2] = { role = "melee", aliveMean = 16, crowdTicks = 22 },
      [3] = { role = "melee", aliveMean = 18, crowdTicks = 26 },
    },
  },
  tests = {
    { "the plate tower: 1700 health, Armor 60, 5% dodge; Seal of Righteousness holds the Seal slot", function()
      local c = ns.Content.sets.PALADIN
      eq(c.tower.hp, 1700, "health")
      eq(c.tower.armor, 60, "Armor")
      eq(#c.tower.mods, 1, "one tower modifier")
      eq(c.tower.mods[1].stat, D.M_DODGE, "dodge")
      eq(c.tower.mods[1].value, 500, "5%")
      local w = newRun()
      eq(sealOf(w), W_RIGHT, "the starting Seal")
      check(T.ownedRow(w, JUDGEMENT, w.towerSlot) > 0 and T.ownedRow(w, HOLY_STRIKE, w.towerSlot) > 0
        and T.ownedRow(w, HOJ, w.towerSlot) > 0, "the kit")
    end },

    { "the six Seals share the Seal slot and rank 4; a new Seal keeps the rank", function()
      local c = ns.Content.sets.PALADIN
      for _, seal in ipairs(SEALS) do
        local card
        for _, e in ipairs(c.cards) do
          if e.id == seal.card then card = e end
        end
        eq(card.ward, seal.ward, "the ward of " .. seal.card)
        eq(card.maxRank, 4, "the rank cap of " .. seal.card)
        eq(card.family == nil and card.starter == nil, seal.card ~= C_FURY and seal.card ~= C_COMMAND,
          "a baseline Seal has no family: " .. seal.card)
        for _, wd in ipairs(c.wards) do
          if wd.id == seal.ward then eq(wd.elem, D.EARTH, "the Seal slot of " .. seal.card) end
        end
      end
      local w = newRun()
      own(w, C_RIGHT, 2)
      own(w, C_RIGHT, 3)
      own(w, C_FURY)
      eq(sealOf(w), W_FURY, "Seal of Fury took the slot")
      eq(w.elem.rank[D.EARTH], 3, "at rank 3")
      own(w, C_CRUSADER)
      eq(sealOf(w), W_CRUSADER, "then the Crusader")
      eq(w.elem.rank[D.EARTH], 3, "still rank 3")
      check(valid(w, C_RIGHT), "Righteousness can come back")
    end },

    { "each Seal answers Judgement with its own judgement, at Judgement's target", function()
      for _, seal in ipairs(SEALS) do
        local w = aimRun()
        if seal.card ~= C_RIGHT then own(w, seal.card) end
        local near, far = park(w, K.SWARMER, 10, 0), park(w, K.CASTER, 50, 0)
        w.ent.castEnd[far] = w.tick + 20
        local fired, first, n, _, _, shots = fire(w, JUDGEMENT)
        check(fired, "Judgement fires under " .. seal.card)
        eq(first, far, "the caster mid-cast")
        for _, other in ipairs(SEALS) do
          eq(shots[other.judge], other == seal and 1 or nil, "judgement " .. other.judge .. " under " .. seal.card)
        end
        eq(n[far], 1, "the judgement lands on Judgement's target")
        eq(n[near], nil, "and nowhere else")
      end
    end },

    { "Judgement takes a casting enemy first, else an elite or a boss, else the strongest enemy within 60, else waits",
      function()
      local w = aimRun()
      walker(w, K.SWARMER, 70, 0)
      check(not fire(w, JUDGEMENT), "a walker beyond 60 alone: it waits")
      park(w, K.SWARMER, 0, -10)
      walker(w, K.SWARMER, 0, 22)
      local bruiser = walker(w, K.BRUISER, 50, 0)
      walker(w, K.BRUISER, 0, 65)
      local _, first = fire(w, JUDGEMENT)
      eq(first, bruiser, "the strongest enemy within 60, walking in, before the swarmers at the ring and nearer")
      w.ent.hp[bruiser] = 1
      local hurt = bruiser
      bruiser = walker(w, K.BRUISER, -55, 0)
      _, first = fire(w, JUDGEMENT)
      eq(first, bruiser, "the one with the most health left, not the one hurt")
      check(first ~= hurt, "the hurt one is passed over")
      -- The most health, not the farthest: a swarmer walks in behind.
      walker(w, K.SWARMER, 0, 58)
      _, first = fire(w, JUDGEMENT)
      eq(first, bruiser, "the strongest before a weaker enemy farther out")
      -- A stun's hold does not hide an enemy from it.
      local held = walker(w, K.BRUISER, 0, -45)
      w.ent.hp[bruiser] = 1
      w.ent.stunUntil[held] = w.tick + 40
      _, first = fire(w, JUDGEMENT)
      eq(first, held, "the strongest, held by a stun or not")
      local elite = walker(w, K.ELITE, 50, 0)
      w.ent.hp[elite] = 2
      _, first = fire(w, JUDGEMENT)
      eq(first, elite, "an elite before the strongest, whatever its health")
      local caster = walker(w, K.CASTER, 0, 55)
      w.ent.castEnd[caster] = w.tick + 20
      _, first = fire(w, JUDGEMENT)
      eq(first, caster, "a casting enemy before an elite")
    end },

    { "Judgement every 8 s, 6.4 s with Improved Judgement, at most every 3rd swing with Swift Judgement", function()
      for _, case in ipairs({ { cards = {}, gap = 160 }, { cards = { C_IMP_JUDGE }, gap = 128 } }) do
        local w = newRun()
        own(w, C_STORM)
        for _, id in ipairs(case.cards) do own(w, id) end
        local t = firings(w, 900, JUDGEMENT)
        check(#t >= 5, "Judgements: " .. #t)
        for k = 2, #t do eq(t[k] - t[k - 1], case.gap, "gap " .. k) end
      end
      local w = aimRun()
      own(w, C_SWIFT)
      park(w, K.SWARMER, 10, 0)
      for k = 1, 6 do
        hold(w, JUDGEMENT)
        fire(w, HOLY_STRIKE)
        eq(cooldown(w, JUDGEMENT) == 0, k % 3 == 0, "Judgement ready after swing " .. k)
      end
    end },

    { "Holy Strike: 100% at the nearest within 24; Righteousness adds 25% to every hit", function()
      local w = aimRun()
      own(w, C_STORM)
      local out = park(w, K.SWARMER, 30, 0)
      check(not fire(w, HOLY_STRIKE), "nothing within 24")
      local s = park(w, K.SWARMER, 15, 0)
      local fired, first, n, dmg, _, shots = fire(w, HOLY_STRIKE)
      check(fired and first == s, "the enemy within reach")
      eq(shots[RIGHT_HIT], 1, "a Righteousness strike")
      eq(n[s], 2, "two hits")
      eq(dmg[s], 40 + 10, "100% and 25% of U")
      eq(n[out], nil, "the far one untouched")
      local t = firings(w, w.tick + 200, HOLY_STRIKE)
      for k = 2, #t do eq(t[k] - t[k - 1], 16, "a swing every 16 ticks") end
    end },

    { "Seal of Command: a 70% strike on about 35% of hits; its judgement deals 450%, double on a stunned enemy", function()
      local w = newRun()
      own(w, C_COMMAND)
      local swings, procs = 0, 0
      run(w, 1500, function(kind, a, b, x, y, v)
        if kind == "shot" and v == HOLY_STRIKE then swings = swings + 1 end
        if kind == "shot" and v == COMMAND_HIT then procs = procs + 1 end
      end)
      check(swings >= 60, "swings: " .. swings)
      check(procs * 100 >= swings * 25 and procs * 100 <= swings * 45, ("%.0f procs in %.0f swings"):format(procs, swings))
      local a = aimRun()
      own(a, C_COMMAND)
      local s = park(a, K.SWARMER, 15, 0)
      local _, _, _, dmg = fire(a, JUDGE_COMMAND)
      eq(dmg[s], 180, "450% of U")
      a.ent.stunUntil[s] = a.tick + 40
      _, _, _, dmg = fire(a, JUDGE_COMMAND)
      eq(dmg[s], 360, "double on a stunned enemy")
      _, _, _, dmg = fire(a, COMMAND_HIT)
      eq(dmg[s], 28, "the strike: 70% of U")
    end },

    { "Seal of Fury: 20% a hit, 7.5% of hits add 1 to a shield of 10% of health; Sacred Duty: 20% more a pick", function()
      local wards = ns.Content.sets.PALADIN.wards
      for _, wd in ipairs(wards) do
        if wd.id == W_FURY then
          eq(wd.triggers[4].chance .. " " .. wd.triggers[5].chance, "750 750", "7.5% of hits, echoes included")
        end
      end
      local w = aimRun(nil, nil, "PALADIN_PLATE")
      own(w, C_FURY)
      local s = park(w, K.SWARMER, 15, 0)
      local _, _, _, dmg, _, shots = fire(w, HOLY_STRIKE)
      eq(shots[FURY_HIT], 1, "a Fury strike")
      eq(dmg[s], 40 + 8, "100% and 20% of U")
      -- Gains within about three standard deviations of the chance: 30 in
      -- 400 hits at 7.5%, then 27.5 and 47.5 in 100 hits with one and two
      -- Sacred Duty.
      local gains, last = 0, 0
      for _ = 1, 400 do
        fire(w, HOLY_STRIKE)
        local r = bufRow(w, FURY_SHIELD)
        local now = r > 0 and w.buf.absorb[r] or 0
        check(now - last == 0 or now - last == 1, "1 at a time: " .. (now - last))
        gains, last = gains + now - last, now
      end
      check(gains >= 14 and gains <= 46, gains .. " gains in 400 hits, about 30")
      local r = bufRow(w, FURY_SHIELD)
      local cap = Sim.Effect.shieldCap(w, 0, w.spec.buffIndex[FURY_SHIELD])
      eq(cap, 170, "10% of 1700")
      w.buf.absorb[r] = cap
      for _ = 1, 10 do fire(w, HOLY_STRIKE) end
      eq(w.buf.absorb[r], cap, "held at its cap")
      -- Sacred Duty: 20% more of the hits a pick, 27.5% and 47.5% in all.
      for picks, range in ipairs({ { 14, 41 }, { 33, 62 } }) do
        own(w, C_SACRED_DUTY)
        w.buf.absorb[r] = 0
        gains, last = 0, 0
        for _ = 1, 100 do
          fire(w, HOLY_STRIKE)
          local now = w.buf.absorb[r]
          check(now - last == 0 or now - last == 1, "1 at a time: " .. (now - last))
          gains, last = gains + now - last, now
        end
        check(gains >= range[1] and gains <= range[2],
          ("Sacred Duty x%d: %d gains in 100 hits, %d to %d"):format(picks, gains, range[1], range[2]))
      end
      eq(Sim.Effect.shieldCap(w, 0, w.spec.buffIndex[FURY_SHIELD]), cap, "the cap holds")
    end },

    { "Judgement of Fury slows 50% and judges 8 s, 16 s with Sacred Arbiter", function()
      for _, case in ipairs({ { cards = {}, span = 160 }, { cards = { C_ARBITER }, span = 320 } }) do
        local w = aimRun()
        own(w, C_FURY)
        for _, id in ipairs(case.cards) do own(w, id) end
        local s = park(w, K.SWARMER, 40, 0)
        fire(w, JUDGEMENT)
        local on, ends = statusOf(w, s, JUDGED)
        eq(on, 1, "judged")
        eq(ends - w.tick, case.span, "for " .. case.span .. " ticks")
        check(w.ent.slowUntil[s] - w.tick >= case.span - 1, "slowed as long")
        eq(w.ent.slowBp[s], 5000, "by 50%")
      end
    end },

    { "Righteous Fury judges Judgement's target and the 2 nearest unjudged within 20, under any Seal", function()
      for _, seal in ipairs({ C_FURY, C_RIGHT }) do
        local w = aimRun()
        own(w, C_FURY)
        own(w, C_RF)
        if seal ~= C_FURY then own(w, seal) end
        local target = park(w, K.CASTER, 55, 0)
        w.ent.castEnd[target] = w.tick + 100
        local a, b, c = park(w, K.SWARMER, 50, 0), park(w, K.SWARMER, 52, 6), park(w, K.SWARMER, 45, 0)
        local _, first, _, _, _, shots = fire(w, JUDGEMENT)
        eq(first, target, "Judgement on the caster")
        eq(shots[RF_MARK], 1, "Righteous Fury once")
        eq(statusOf(w, target, JUDGED), 1, "the target")
        eq(statusOf(w, a, JUDGED), 1, "the nearest")
        eq(statusOf(w, b, JUDGED), 1, "the second nearest")
        eq(statusOf(w, c, JUDGED), 0, "not a third")
        eq(w.ent.slowBp[a], 5000, "slowed 50%")
        local _, ends = statusOf(w, a, JUDGED)
        eq(ends - w.tick, 160, "for 8 s")
      end
      -- An enemy judged already is passed over for the next one.
      local p = aimRun()
      own(p, C_FURY)
      own(p, C_RF)
      local t2 = park(p, K.CASTER, 55, 0)
      p.ent.castEnd[t2] = p.tick + 100
      local a2, b2, c2 = park(p, K.SWARMER, 50, 0), park(p, K.SWARMER, 52, 6), park(p, K.SWARMER, 45, 0)
      fire(p, JUDGEMENT)
      eq(statusOf(p, c2, JUDGED), 0, "not yet")
      fire(p, JUDGEMENT)
      eq(statusOf(p, c2, JUDGED), 1, "the third nearest, as the first two are judged")
      -- A target judged already still takes only 2 more.
      local q = aimRun()
      own(q, C_FURY)
      own(q, C_RF)
      own(q, C_COMMAND)
      local t3 = park(q, K.CASTER, 55, 0)
      q.ent.castEnd[t3] = q.tick + 100
      fire(q, JUDGEMENT)
      eq(statusOf(q, t3, JUDGED), 1, "the lone target")
      local near3 = { park(q, K.SWARMER, 50, 0), park(q, K.SWARMER, 52, 6), park(q, K.SWARMER, 45, 0) }
      local _, again = fire(q, JUDGEMENT)
      eq(again, t3, "Judgement on it again")
      eq(statusOf(q, near3[1], JUDGED) + statusOf(q, near3[2], JUDGED), 2, "the 2 nearest")
      eq(statusOf(q, near3[3], JUDGED), 0, "not a third")
      local _, ends3 = statusOf(q, t3, JUDGED)
      eq(ends3 - q.tick, 160, "the target's mark renewed")
      -- A target the judgement kills still had its neighbours judged.
      local w = aimRun()
      own(w, C_FURY)
      own(w, C_RF)
      local target = park(w, K.CASTER, 55, 0)
      w.ent.castEnd[target] = w.tick + 100
      w.ent.hp[target] = 1
      local a = park(w, K.SWARMER, 50, 0)
      fire(w, JUDGEMENT)
      check(not w.ent.alive[target], "the judgement killed its target")
      eq(statusOf(w, a, JUDGED), 1, "its neighbour judged")
    end },

    { "Fury Burst: the Fury shield's break deals 400% within 28", function()
      local w = aimRun()
      own(w, C_FURY)
      own(w, C_FURY_BURST)
      local near = park(w, K.SWARMER, 12, 0)
      local mid = park(w, K.SWARMER, 0, 26)
      local far = park(w, K.SWARMER, 0, -32)
      -- Swings until one raises the shield (7.5% of hits).
      local r = 0
      for _ = 1, 200 do
        fire(w, HOLY_STRIKE)
        r = bufRow(w, FURY_SHIELD)
        if r > 0 then break end
      end
      check(r > 0, "a swing raised the Fury shield")
      w.buf.absorb[r] = 1
      local bursts, hit = 0, {}
      run(w, w.tick + 100, function(kind, a, b, x, y, v)
        if kind == "area" and b == FURY_NOVA then bursts = bursts + 1 end
        if kind == "hit" and bursts > 0 and v >= 2 * 160 then hit[b] = true end
      end, function(x)
        hold(x, HOLY_STRIKE)
        hold(x, JUDGEMENT)
      end)
      eq(bursts, 1, "one burst")
      check(hit[w.ent.id[near]] and hit[w.ent.id[mid]], "both enemies within 28")
      eq(hit[w.ent.id[far]], nil, "none beyond")
    end },

    { "Seal of the Crusader: swings 40% faster for 20% less; its judgement adds 20% Holy taken for 40 s", function()
      local w = newRun()
      own(w, C_CRUSADER)
      local t = firings(w, 900, HOLY_STRIKE)
      check(#t >= 30, "swings: " .. #t)
      local span = t[#t] - t[1]
      check(span * 10 >= (#t - 1) * 114 and span * 10 <= (#t - 1) * 115, ("%.0f swings over %.0f ticks"):format(#t, span))
      local a = aimRun()
      own(a, C_CRUSADER)
      local s = park(a, K.SWARMER, 15, 0)
      local _, _, n, dmg = fire(a, HOLY_STRIKE)
      eq(n[s], 1, "no strike of its own")
      eq(dmg[s], 32, "80% of U")
      fire(a, JUDGEMENT)
      local on, ends = statusOf(a, s, CRUSADER_AMP)
      eq(on, 1, "the target takes more Holy")
      eq(ends - a.tick, 800, "for 40 s")
      _, _, _, dmg = fire(a, HOLY_STRIKE)
      eq(dmg[s], 38, "20% more")
    end },

    { "Seal of Justice: about 10% of hits stun 2 s; its judgement stuns 2 s", function()
      local w = newRun()
      own(w, C_JUSTICE)
      local swings, procs = 0, 0
      run(w, 1500, function(kind, a, b, x, y, v)
        if kind == "shot" and v == HOLY_STRIKE then swings = swings + 1 end
        if kind == "shot" and v == JUSTICE_STUN then procs = procs + 1 end
      end)
      check(procs * 100 >= swings * 4 and procs * 100 <= swings * 18, ("%.0f procs in %.0f swings"):format(procs, swings))
      local a = aimRun()
      own(a, C_JUSTICE)
      local s = park(a, K.CASTER, 30, 0)
      a.ent.castEnd[s] = a.tick + 20
      fire(a, JUDGEMENT)
      eq(a.ent.stunUntil[s] - a.tick, 40, "stunned 2 s")
      eq(a.ent.castEnd[s], 0, "its cast stopped")
      local b = park(a, K.SWARMER, 15, 0)
      fire(a, JUSTICE_STUN)
      eq(a.ent.stunUntil[b] - a.tick, 40, "the swing's stun: 2 s")
    end },

    { "Seal of Wisdom: a proc takes 1 s off Holy Shock and Exorcism", function()
      local c = T.deepCopy(AIM)
      for _, wd in ipairs(c.wards) do
        if wd.id == W_WISDOM then
          for _, t in ipairs(wd.triggers) do t.chance = nil end
        end
      end
      ns.Content.sets.PALADIN_WISDOM = c
      local w = aimRun(nil, nil, "PALADIN_WISDOM")
      own(w, C_SHOCK)
      own(w, C_EXORCISM)
      own(w, C_WISDOM)
      park(w, K.SWARMER, 15, 0)
      for _, id in ipairs({ HOLY_SHOCK, EXORCISM }) do w.abl.acc[rowOf(w, id)] = 100 * BP end
      fire(w, HOLY_STRIKE)
      eq(cooldown(w, HOLY_SHOCK), 80 * BP, "Holy Shock")
      eq(cooldown(w, EXORCISM), 80 * BP, "Exorcism")
      ns.Content.sets.PALADIN_WISDOM = nil
      local chance
      for _, wd in ipairs(ns.Content.sets.PALADIN.wards) do
        if wd.id == W_WISDOM then chance = wd.triggers[2].chance end
      end
      eq(chance, 2000, "on 20% of hits")
    end },

    { "Twist of Light: the swing after a Judgement applies the Seal's strike twice", function()
      local w = aimRun({ 11, 12 }, 11)
      check(valid(w, C_TWIST), "node 12 opens it")
      own(w, C_TWIST)
      local s = park(w, K.SWARMER, 15, 0)
      local _, _, _, _, _, shots = fire(w, HOLY_STRIKE)
      eq(shots[RIGHT_HIT], 1, "one strike before a Judgement")
      fire(w, JUDGEMENT)
      check(bufRow(w, TWIST_BUFF) > 0, "Judgement twists")
      local _, _, n
      _, _, n, _, _, shots = fire(w, HOLY_STRIKE)
      eq(shots[RIGHT_HIT], 2, "two strikes on the next swing")
      eq(n[s], 3, "three hits")
      eq(bufRow(w, TWIST_BUFF), 0, "spent")
      _, _, _, _, _, shots = fire(w, HOLY_STRIKE)
      eq(shots[RIGHT_HIT], 1, "one again after")
      local a = aimRun({ 11 }, 11)
      check(not valid(a, C_TWIST), "closed without node 12")
    end },

    { "Reckoning: 10% of hits taken store a swing, 4 at most, released by the next Holy Strike hits", function()
      local w = aimRun()
      own(w, C_RECKONING)
      park(w, K.SWARMER, 10, 0)
      local most = 0
      run(w, 1200, nil, function(x)
        hold(x, HOLY_STRIKE)
        hold(x, JUDGEMENT)
        if counter(x, RECKONING) > most then most = counter(x, RECKONING) end
      end)
      eq(most, 4, "it fills to 4")
      -- Each stored swing's hit releases the next, down to the trigger
      -- depth: 3 per swing.
      local _, _, _, _, _, shots = fire(w, HOLY_STRIKE)
      eq(shots[HOLY_STRIKE], 1 + 3, "the swing and 3 stored")
      eq(counter(w, RECKONING), 1, "one left")
      _, _, _, _, _, shots = fire(w, HOLY_STRIKE)
      eq(shots[HOLY_STRIKE], 2, "the next swing and the last")
      eq(counter(w, RECKONING), 0, "all spent")
      local chance
      for _, c in ipairs(ns.Content.sets.PALADIN.cards) do
        if c.id == C_RECKONING then chance = c.triggers[1].chance end
      end
      eq(chance, 1000, "10% of hits taken")
    end },

    { "Holy Shield: raised with an enemy at the ring, 4 blocks for 10 s, each striking for 150%", function()
      local w = aimRun()
      own(w, C_HSHIELD)
      local s = park(w, K.SWARMER, 30, 0)
      check(not fire(w, HS_CAST), "no enemy at the ring")
      w.ent.x[s] = 10 * World.SUB
      w.grid.stale = true
      check(fire(w, HS_CAST), "raised")
      local r = bufRow(w, HS_BUFF)
      eq(w.buf.charges[r], 4, "4 blocks")
      eq(w.buf.endAt[r] - w.tick, 200, "for 10 s")
      local blocks, strikes = 0, 0
      run(w, w.tick + 199, function(kind, a, b, x, y, v)
        if kind == "avoid" and b == 1 then blocks = blocks + 1 end
        if kind == "shot" and v == HS_HIT then strikes = strikes + 1 end
      end, function(x)
        hold(x, HOLY_STRIKE)
        hold(x, JUDGEMENT)
        hold(x, HS_CAST)
      end)
      check(strikes >= 1 and strikes <= 4, "strikes: " .. strikes)
      eq(strikes, math.min(blocks, 4), "one per block while it holds")
      for _, case in ipairs({ { nodes = {}, dmg = 60 }, { nodes = { 6, 7, 8, 9, 10 }, dmg = 90 } }) do
        local a = aimRun(case.nodes, #case.nodes > 0 and 6 or 0)
        own(a, C_HSHIELD)
        local t = park(a, K.SWARMER, 10, 0)
        local _, _, _, dmg = fire(a, HS_HIT)
        eq(dmg[t], case.dmg, "Holy Bastion: " .. #case.nodes)
      end
    end },

    { "Retribution Aura answers each melee hit, and no bolt", function()
      local w = aimRun()
      own(w, C_RET_AURA)
      local mel, arc = park(w, K.SWARMER, 10, 0), park(w, K.ARCHER, 0, 20)
      local cas = park(w, K.CASTER, 0, -20)
      local melId, arcId, casId, tower = w.ent.id[mel], w.ent.id[arc], w.ent.id[cas], w.ent.id[w.towerSlot]
      local taken, aura = { [melId] = 0, [arcId] = 0, [casId] = 0 }, { [melId] = 0, [arcId] = 0, [casId] = 0 }
      local auraNext = false
      run(w, 300, function(kind, a, b, x, y, v)
        if kind == "hit" and b == tower and taken[a] then taken[a] = taken[a] + 1 end
        if kind == "shot" and v == RET_AURA_HIT then auraNext = true end
        if kind == "hit" and a == tower and auraNext then
          aura[b] = aura[b] + 1
          auraNext = false
        end
      end, function(x)
        hold(x, HOLY_STRIKE)
        hold(x, JUDGEMENT)
        hold(x, HOJ)
        hold(x, CONSECRATION)
        hold(x, CONSEC_FIRST)
      end)
      check(taken[melId] > 0 and taken[arcId] > 0 and taken[casId] > 0, "all three attack")
      eq(aura[melId], taken[melId], "Retribution Aura per melee hit")
      eq(aura[arcId], 0, "none at the archer")
      eq(aura[casId], 0, "none at the caster's bolts")
    end },

    { "Light's Vigil marks the strongest; Holy Shock seeks it for 150% more and is ready again", function()
      local w = aimRun()
      own(w, C_SHOCK)
      own(w, C_VIGIL)
      local far = park(w, K.SWARMER, 45, 0)
      local strong = park(w, K.SWARMER, 20, 0)
      park(w, K.SWARMER, 0, 70)
      w.ent.maxHp[strong], w.ent.hp[strong] = 2 * w.ent.maxHp[far], 2 * w.ent.maxHp[far]
      local _, first, _, dmg = fire(w, HOLY_SHOCK)
      eq(first, far, "unmarked: the farthest within 60")
      eq(dmg[far], 180, "450% of U")
      w.abl.acc[rowOf(w, HOLY_SHOCK)] = 100 * BP
      fire(w, HOLY_SHOCK)
      eq(cooldown(w, HOLY_SHOCK), 100 * BP, "an unmarked hit leaves the cooldown")
      _, first = fire(w, LIGHTS_VIGIL)
      eq(first, strong, "the mark on the strongest")
      eq(statusOf(w, strong, VIGIL_MARK), 1, "marked")
      _, first, _, dmg = fire(w, HOLY_SHOCK)
      eq(first, strong, "Holy Shock seeks the mark")
      eq(dmg[strong], 450, "150% more")
      eq(statusOf(w, strong, VIGIL_MARK), 0, "the mark spent")
      eq(cooldown(w, HOLY_SHOCK), 0, "ready again")
      local archer = park(w, K.ARCHER, 0, 55)
      _, first = fire(w, HOLY_SHOCK)
      eq(first, archer, "unmarked: the farthest again")
    end },

    { "beyond 28 Holy Shock, Light's Vigil and Exorcism take a caster mid-cast, an elite or a boss, else the ring", function()
      local w = aimRun()
      own(w, C_SHOCK)
      own(w, C_VIGIL)
      own(w, C_EXORCISM)
      local HOLY = { HOLY_SHOCK, EXORCISM, LIGHTS_VIGIL }
      walker(w, K.SWARMER, 45, 0)
      walker(w, K.SWARMER, 0, 50)
      for _, id in ipairs(HOLY) do check(not fire(w, id), "walkers alone: " .. id .. " waits") end
      local held = park(w, K.SWARMER, -35, 0)
      w.ent.stunUntil[held] = w.tick + 40
      for _, id in ipairs(HOLY) do check(not fire(w, id), "nor one held by a stun: " .. id) end
      local ring = park(w, K.SWARMER, 0, -10)
      for _, id in ipairs({ HOLY_SHOCK, EXORCISM }) do
        local _, first = fire(w, id)
        eq(first, ring, "the ring: " .. id)
      end
      local caster = walker(w, K.CASTER, 0, 55)
      w.ent.castEnd[caster] = w.tick + 20
      w.ent.maxHp[caster], w.ent.hp[caster] = 100000, 100000
      for _, id in ipairs({ HOLY_SHOCK, EXORCISM }) do
        local _, first = fire(w, id)
        eq(first, caster, "the caster mid-cast before the ring: " .. id)
      end
      local near = walker(w, K.CASTER, -40, 0)
      w.ent.castEnd[near] = w.tick + 20
      local _, first = fire(w, HOLY_SHOCK)
      eq(first, near, "Holy Shock: the nearest caster mid-cast")
      w.ent.castEnd[near] = w.tick
      _, first = fire(w, LIGHTS_VIGIL)
      eq(first, ring, "Light's Vigil passes a caster mid-cast over")
      _, first = fire(w, HOLY_SHOCK)
      eq(first, ring, "Holy Shock seeks the mark first")
      local elite = walker(w, K.ELITE, 50, 0)
      _, first = fire(w, HOLY_SHOCK)
      eq(first, caster, "Holy Shock leaves an unmarked elite walking in")
      _, first = fire(w, EXORCISM)
      eq(first, caster, "Exorcism: a caster mid-cast before an elite")
      w.ent.castEnd[caster] = w.tick
      _, first = fire(w, EXORCISM)
      eq(first, elite, "Exorcism: the elite once the cast is over")
      _, first = fire(w, LIGHTS_VIGIL)
      eq(first, elite, "Light's Vigil: the elite first")
      _, first = fire(w, HOLY_SHOCK)
      eq(first, elite, "Holy Shock seeks the marked elite")
    end },

    { "Twin Vigil marks the next strongest within 28 a tick after Light's Vigil", function()
      for _, case in ipairs({ { nodes = { 1, 2 }, second = 0 }, { nodes = { 1, 2, 3 }, second = 1 } }) do
        local w = aimRun(case.nodes, 1)
        own(w, C_SHOCK)
        own(w, C_VIGIL)
        local ss = {}
        for i = 1, 3 do
          ss[i] = park(w, K.SWARMER, 10 + 5 * i, 0)
          w.ent.maxHp[ss[i]], w.ent.hp[ss[i]] = 1000 * i, 1000 * i
        end
        -- Between the strongest and the next, beyond 28: out of Twin
        -- Vigil's reach.
        local far = park(w, K.SWARMER, 0, 40)
        w.ent.maxHp[far], w.ent.hp[far] = 2500, 2500
        fire(w, LIGHTS_VIGIL)
        run(w, w.tick + 3, nil, function(x)
          hold(x, HOLY_SHOCK)
          hold(x, LIGHTS_VIGIL)
        end)
        eq(statusOf(w, ss[3], VIGIL_MARK), 1, "the strongest, nodes " .. #case.nodes)
        eq(statusOf(w, ss[2], VIGIL2), case.second, "the next strongest, nodes " .. #case.nodes)
        eq(statusOf(w, ss[1], VIGIL2) + statusOf(w, ss[1], VIGIL_MARK), 0, "never a third")
        eq(statusOf(w, far, VIGIL2) + statusOf(w, far, VIGIL_MARK), 0, "none beyond 28")
      end
    end },

    { "Glimmer of Light: each Shock leaves a Glimmer and bursts 125% on the 3 nearest Glimmered within 28", function()
      local w = aimRun({ 1, 2 }, 1)
      check(valid(w, C_GLIMMER) == false, "Holy Shock first")
      own(w, C_SHOCK)
      check(valid(w, C_GLIMMER), "node 2 opens it")
      own(w, C_GLIMMER)
      local ss = {}
      -- Each Shock takes the farthest left in reach.
      for i = 1, 4 do ss[i] = park(w, K.SWARMER, 20 - i, 0) end
      for i = 1, 4 do
        local _, first, n, dmg, _, shots = fire(w, HOLY_SHOCK)
        eq(first, ss[i], "Shock " .. i)
        eq(statusOf(w, ss[i], GLIMMER), 1, "Glimmered " .. i)
        eq(shots[GLIMMER_BURST], 1, "a burst with Shock " .. i)
        local hits = 0
        for j = 1, i do
          if n[ss[j]] then hits = hits + 1 end
        end
        eq(hits, math.min(i, 3), "the target and the nearest Glimmered, Shock " .. i)
        if i == 1 then eq(dmg[ss[1]], 180 + 50, "450% and 125% of U") end
        -- Held by a stun, which Holy Shock passes over, and moved out
        -- past the others, inside the burst's 28.
        w.ent.stunUntil[ss[i]] = w.tick + 1000
        w.ent.x[ss[i]] = (22 + i) * World.SUB
        w.grid.stale = true
        if i == 4 then eq(n[ss[3]], nil, "Shock 4: the farthest Glimmered left out") end
      end
      -- A Glimmered enemy beyond 28 takes no burst, even with room
      -- under the cap.
      w.ent.x[ss[1]] = 30 * World.SUB
      w.ent.x[ss[3]], w.ent.x[ss[4]] = 40 * World.SUB, 45 * World.SUB
      local s = park(w, K.SWARMER, 10, 0)
      w.grid.stale = true
      local _, first, n = fire(w, HOLY_SHOCK)
      eq(first, s, "the one at the ring")
      eq(n[ss[1]], nil, "the Glimmered at 30 left out")
      eq(n[ss[2]], 1, "the nearest Glimmered hit")
    end },

    { "Exorcism: 600% at the strongest, a sure crit on Undead and Demons", function()
      local w = aimRun()
      own(w, C_EXORCISM)
      local beast = park(w, K.SWARMER, 20, 0)
      local _, first, _, dmg, crit = fire(w, EXORCISM)
      eq(first, beast, "the only enemy")
      eq(dmg[beast], 240, "600% of U")
      eq(crit[beast], 0, "no crit on a Beast")
      local undead = park(w, K.ARCHER, 40, 0)
      _, first, _, _, crit = fire(w, EXORCISM)
      eq(first, undead, "the strongest")
      eq(crit[undead], 1, "a sure crit on Undead")
    end },

    { "Divine Favor: one sure Holy Shock crit; Illumination and Infusion of Light cut on crits", function()
      local w = aimRun()
      own(w, C_SHOCK)
      own(w, C_FAVOR)
      local s = park(w, K.SWARMER, 20, 0)
      fire(w, FAVOR)
      check(bufRow(w, FAVOR_BUFF) > 0, "up")
      local _, _, _, _, crit = fire(w, HOLY_SHOCK)
      eq(crit[s], 1, "a sure crit")
      eq(bufRow(w, FAVOR_BUFF), 0, "spent")
      _, _, _, _, crit = fire(w, HOLY_SHOCK)
      eq(crit[s], 0, "then none")
      local a = aimRun(nil, nil, "PALADIN_SURE")
      own(a, C_SHOCK)
      own(a, C_EXORCISM)
      own(a, C_ILLUMINATION)
      own(a, C_INFUSION)
      park(a, K.SWARMER, 20, 0)
      a.abl.acc[rowOf(a, HOLY_SHOCK)] = 100 * BP
      fire(a, EXORCISM)
      eq(cooldown(a, HOLY_SHOCK), 80 * BP, "Illumination: an Exorcism crit takes 1 s off Holy Shock")
      a.abl.acc[rowOf(a, EXORCISM)] = 100 * BP
      fire(a, HOLY_SHOCK)
      eq(cooldown(a, EXORCISM), 40 * BP, "Infusion of Light: a Shock crit takes 3 s off Exorcism")
    end },

    { "Holy Wrath hits every enemy for 600%, double on Undead and Demons, stunning all but a boss", function()
      local w = aimRun({ 1 }, 1)
      local beast, undead, boss = park(w, K.SWARMER, 30, 0), park(w, K.ARCHER, 0, 50), park(w, K.BOSS, -40, 0)
      local _, _, n, dmg = fire(w, ULT_WRATH)
      eq(n[beast], 1, "the Beast")
      eq(dmg[beast], 240, "600% of U")
      eq(dmg[undead], 480, "double on Undead")
      check(n[boss] == 1, "the boss too")
      eq(w.ent.stunUntil[beast] - w.tick, 40, "the Beast stunned 2 s")
      eq(w.ent.stunUntil[undead] - w.tick, 40, "the Undead stunned 2 s")
      check(w.ent.stunUntil[boss] <= w.tick, "the boss never")
      local a = aimRun({ 1, 2, 3, 4 }, 1)
      own(a, C_SHOCK)
      local s = park(a, K.SWARMER, 30, 0)
      a.abl.acc[rowOf(a, HOLY_SHOCK)] = 100 * BP
      local _, _, _, more = fire(a, ULT_WRATH)
      eq(more[s], 360, "Wrath of the Light: 50% more")
      eq(cooldown(a, HOLY_SHOCK), 0, "and Holy Shock ready")
      local t = a.towerSlot
      local hurt = a.ent.maxHp[t] / 2
      a.ent.hp[t] = hurt
      local s2 = park(a, K.SWARMER, 30, 0)
      local _, _, hits = fire(a, HOLY_SHOCK)
      eq(hits[s2], 1, "Holy Shock hits")
      eq(a.ent.hp[t], hurt + math.floor(a.ent.maxHp[t] * 30 / BP), "and heals the tower 0.3% of its health")
      local b = aimRun({ 1 }, 1)
      own(b, C_SHOCK)
      park(b, K.SWARMER, 30, 0)
      b.ent.hp[b.towerSlot] = hurt
      fire(b, HOLY_SHOCK)
      eq(b.ent.hp[b.towerSlot], hurt, "no heal without the node")
    end },

    { "Templar's Bulwark: a shield of the base health, bursting 300% of Holy Strike plus all it absorbed", function()
      for _, case in ipairs({ { nodes = { 6 }, shield = 1700, burst = 120 }, { nodes = { 6, 7, 8 }, shield = 2550, burst = 180 } }) do
        local w = aimRun(case.nodes, 6, "PALADIN_PLATE")
        own(w, C_STORM)
        local far = park(w, K.SWARMER, 50, 0)
        local pack = {}
        for i = 1, 6 do pack[i] = park(w, K.BRUISER, 10 * math.cos(i), 10 * math.sin(i)) end
        check(Abil.ultimate(w, T.ownedRow(w, ULT_BULWARK, w.towerSlot)), "the ultimate fires")
        local r = bufRow(w, BULWARK_SHIELD)
        eq(w.buf.absorb[r], case.shield, "the shield, nodes " .. #case.nodes)
        local left, burst, dmg = 0, 0, 0
        run(w, w.tick + 200, function(kind, a, b, x, y, v)
          if kind == "area" and b == BULWARK_BURST then burst = burst + 1 end
          if kind == "hit" and b == w.ent.id[far] and burst > 0 then dmg = dmg + math.floor(v / 2) end
        end, function(x)
          hold(x, HOLY_STRIKE)
          hold(x, JUDGEMENT)
          hold(x, DIVINE_STORM)
          local br = bufRow(x, BULWARK_SHIELD)
          if br > 0 then
            -- Every enemy stunned before the end, so nothing hits the
            -- shield in its last ticks.
            if x.tick == x.buf.endAt[br] - 5 then
              for i = 1, 6 do x.ent.stunUntil[pack[i]] = x.tick + 100 end
              x.ent.stunUntil[far] = x.tick + 100
            end
            left = x.buf.absorb[br]
            if x.tick == x.buf.endAt[br] - 1 then eq(counter(x, BULWARK_STORE), case.shield - left, "the store") end
          end
        end)
        eq(burst, 1, "one burst")
        check(left < case.shield, "the shield took hits")
        eq(dmg, case.burst + case.shield - left, "the burst on an enemy far away, nodes " .. #case.nodes)
      end
    end },

    { "Avenging Wrath: Judgement every second and Hammer of Wrath on any enemy for 13 s, 20 s with Crusade", function()
      for _, case in ipairs({ { nodes = { 11 }, span = 260 }, { nodes = { 11, 12, 13, 14, 15 }, span = 400 } }) do
        local w = aimRun(case.nodes, 11)
        own(w, C_HOW)
        local s = park(w, K.SWARMER, 40, 0)
        check(not fire(w, HAMMER_OF_WRATH), "a healthy enemy: no Hammer of Wrath")
        check(Abil.ultimate(w, T.ownedRow(w, ULT_AW, w.towerSlot)), "the ultimate fires")
        local r = bufRow(w, AW_BUFF)
        eq(w.buf.endAt[r] - w.tick, case.span, "lasts, nodes " .. #case.nodes)
        local t = firings(w, w.tick + 100, JUDGEMENT)
        check(#t >= 4, "Judgements: " .. #t)
        for k = 2, #t do eq(t[k] - t[k - 1], 20, "a second apart") end
        -- Hurt more, but walking in beyond 28 with no cast under way.
        local wk = walker(w, K.SWARMER, 0, 50)
        w.ent.hp[wk] = math.floor(w.ent.maxHp[wk] / 2)
        local fired, first = fire(w, HAMMER_OF_WRATH)
        check(fired and first == s, "Hammer of Wrath on a healthy enemy that stands, not one walking in")
      end
    end },

    { "Hammer of Wrath: 300% at an enemy under 20%; the Art of War frees one on a Holy Strike crit", function()
      local w = aimRun()
      own(w, C_HOW)
      local s = park(w, K.SWARMER, 30, 0)
      check(not fire(w, HAMMER_OF_WRATH), "a healthy enemy")
      w.ent.hp[s] = math.floor(w.ent.maxHp[s] * 19 / 100)
      local fired, first, _, dmg = fire(w, HAMMER_OF_WRATH)
      check(fired and first == s, "an enemy under 20%")
      eq(dmg[s], 120, "300% of U")
      local a = aimRun({ 11, 12, 13 }, 11, "PALADIN_SURE")
      own(a, C_HOW)
      local t = park(a, K.SWARMER, 15, 0)
      check(not fire(a, HAMMER_OF_WRATH), "a healthy enemy")
      fire(a, HOLY_STRIKE)
      check(bufRow(a, ART_BUFF) > 0, "a crit grants the Art of War")
      local wk = walker(a, K.SWARMER, 0, 50)
      a.ent.hp[wk] = math.floor(a.ent.maxHp[wk] / 2)
      fired, first = fire(a, HAMMER_OF_WRATH)
      check(fired and first == t, "Hammer of Wrath on a healthy enemy that stands, not one walking in")
      eq(bufRow(a, ART_BUFF), 0, "spent")
      a.abl.acc[rowOf(a, HAMMER_OF_WRATH)] = 0
      check(not fire(a, HAMMER_OF_WRATH), "only once")
    end },

    { "Hammer of Justice interrupts a cast and stuns 2 s, every 15 s, 10 s with node 7", function()
      local w = aimRun()
      local s = park(w, K.CASTER, 40, 0)
      check(not fire(w, HOJ), "no cast")
      w.ent.castEnd[s] = w.tick + 20
      local fired, first = fire(w, HOJ)
      check(fired and first == s, "the caster")
      eq(w.ent.castEnd[s], 0, "the cast stopped")
      eq(w.ent.stunUntil[s] - w.tick, 40, "stunned 2 s")
      for _, case in ipairs({ { nodes = {}, cd = 300 }, { nodes = { 6, 7 }, cd = 200 } }) do
        local a = aimRun(case.nodes, #case.nodes > 0 and 6 or 0)
        own(a, C_STORM)
        local c = park(a, K.CASTER, 40, 0)
        local t = firings(a, 1000, HOJ, function(x)
          if x.ent.castEnd[c] == 0 then x.ent.castEnd[c] = x.tick + 30 end
        end)
        check(#t >= 3, "interrupts: " .. #t)
        for k = 2, #t do eq(t[k] - t[k - 1], case.cd, "gap, nodes " .. #case.nodes) end
      end
    end },

    { "Light's Hammer pulses 30% and a 50% slow within 20 every 2 s for 14 s; Hallowed Hammer: 18 s, 20% Holy taken", function()
      for _, case in ipairs({ { nodes = { 1, 16 }, pulses = 8, amp = 0 }, { nodes = { 1, 2, 3, 4, 5, 16 }, pulses = 10, amp = 1 } }) do
        local w = aimRun(case.nodes, 1)
        own(w, C_STORM)
        local inside, outside = park(w, K.SWARMER, 40, 0), park(w, K.SWARMER, 40, 22)
        check(Sim.queueInput(w, "place", 40 * World.SUB, 0), "placed")
        local pulses, ins, outs, slowed, amp, ampOut = 0, 0, 0, false, 0, false
        run(w, 500, function(kind, a, b, x, y, v)
          if kind == "area" and b == HAMMER_PULSE then pulses = pulses + 1 end
          if kind == "hit" and b == w.ent.id[inside] then
            ins = ins + 1
            if ins == 1 then eq(math.floor(v / 2), 12, "30% of U") end
          end
          if kind == "hit" and b == w.ent.id[outside] then outs = outs + 1 end
        end, function(x)
          hold(x, JUDGEMENT)
          if x.ent.slowBp[inside] == 5000 and x.ent.slowUntil[inside] > x.tick then slowed = true end
          if statusOf(x, inside, HALLOWED_AMP) > 0 then amp = 1 end
          if statusOf(x, outside, HALLOWED_AMP) > 0 then ampOut = true end
        end)
        eq(pulses, case.pulses, "pulses, nodes " .. #case.nodes)
        eq(ins, case.pulses, "each hits within 20")
        eq(outs, 0, "none beyond")
        check(slowed, "and slows 50%")
        eq(amp, case.amp, "Holy taken, nodes " .. #case.nodes)
        eq(ampOut, false, "never beyond")
      end
    end },

    { "Consecration: 25% within 28 every second, and every 8 s on the 4 nearest; 34 with Blessed Ground", function()
      for _, case in ipairs({ { nodes = {}, hit = 2 }, { nodes = { 6, 7, 8, 9 }, hit = 3 } }) do
        local w = aimRun(case.nodes, #case.nodes > 0 and 6 or 0)
        -- Owned from the start: a pick only closes the starter draft.
        own(w, C_STORM)
        local ss = { park(w, K.SWARMER, 12, 0), park(w, K.SWARMER, 0, 27), park(w, K.SWARMER, -33, 0),
          park(w, K.SWARMER, 0, -40) }
        local _, _, n, dmg = fire(w, CONSECRATION)
        local hit = 0
        for _, s in ipairs(ss) do
          if n[s] then hit = hit + 1 end
        end
        eq(hit, case.hit, "enemies within reach, nodes " .. #case.nodes)
        eq(dmg[ss[1]], 10, "25% of U")
        local t = firings(w, w.tick + 200, CONSECRATION)
        for k = 2, #t do eq(t[k] - t[k - 1], 20, "every second") end
      end
      local w = aimRun()
      local ss = {}
      for i = 1, 6 do ss[i] = park(w, K.SWARMER, 9 + 3 * i, 0) end
      local _, _, n = fire(w, CONSEC_FIRST)
      local hit = 0
      for i = 1, 6 do
        if n[ss[i]] then hit = hit + 1 end
      end
      eq(hit, 4, "the second pulse: 4 enemies")
      check(n[ss[1]] and n[ss[4]] and not n[ss[5]], "the nearest")
    end },

    { "Hammer of the Righteous: 150% within 16 to a Judged enemy first and 3 within 12 of it, +30% on Judged ones", function()
      local w = aimRun()
      own(w, C_FURY)
      own(w, C_HOTR)
      local near = park(w, K.SWARMER, 9, 0)
      local judged = park(w, K.SWARMER, 0, 15)
      local around = { park(w, K.SWARMER, 0, 22), park(w, K.SWARMER, 5, 20), park(w, K.SWARMER, -8, 17) }
      local fourth = park(w, K.SWARMER, -10, 22)
      local out = park(w, K.SWARMER, 0, -18)
      w.ent.castEnd[judged] = w.tick + 20
      fire(w, JUDGEMENT)
      w.ent.castEnd[judged] = 0
      eq(statusOf(w, judged, JUDGED), 1, "judged")
      local _, first, n, dmg = fire(w, RIGHTEOUS_HAMMER)
      eq(first, judged, "the Judged enemy before a nearer one")
      eq(dmg[judged], 78, "150% of U and 30%")
      local hit = 0
      for _, s in ipairs(around) do
        if n[s] then
          hit = hit + 1
          eq(dmg[s], 60, "150% on an unjudged neighbour")
        end
      end
      eq(hit, 3, "3 around it")
      eq(n[fourth], nil, "the nearest 3 only")
      eq(n[near], nil, "not the nearer one, outside the splash")
      eq(n[out], nil, "nor one beyond 16")
      local a = aimRun()
      own(a, C_HOTR)
      park(a, K.SWARMER, 0, 17)
      check(not fire(a, RIGHTEOUS_HAMMER), "nothing within 16: it waits")
    end },

    { "Avenger's Shield: 200% on a caster first, else the ring, 3 enemies in all within 14 of each, each silenced 3 s", function()
      local w = aimRun({ 6, 7 }, 6)
      check(valid(w, C_AVENGERS), "node 7 opens it")
      own(w, C_AVENGERS)
      local near = park(w, K.SWARMER, 15, 0)
      local caster = park(w, K.CASTER, 0, 45)
      w.ent.castEnd[caster] = w.tick + 20
      local chain = { park(w, K.SWARMER, 0, 33), park(w, K.SWARMER, 0, 21), park(w, K.SWARMER, 0, 9) }
      local fired, first, n, dmg = fire(w, AVENGERS_SHIELD)
      check(fired and first == caster, "the caster")
      eq(dmg[caster], 80, "200% of U")
      eq(w.ent.lockUntil[caster] - w.tick, 60, "silenced 3 s")
      local hit = 0
      for _, s in ipairs(chain) do
        if n[s] then hit = hit + 1 end
      end
      eq(hit, 2, "then 2 bounces within 14")
      check(n[chain[1]] and n[chain[2]], "to the nearest unhit")
      eq(n[near], nil, "3 enemies in all")
      local a = aimRun({ 6 }, 6)
      check(not valid(a, C_AVENGERS), "closed without node 7")
      -- With no cast and no elite, the nearest enemy at the ring; none
      -- walking in.
      local b = aimRun({ 6, 7 }, 6)
      own(b, C_AVENGERS)
      walker(b, K.SWARMER, 40, 0)
      check(not fire(b, AVENGERS_SHIELD), "a walker alone: it waits")
      local ring = park(b, K.SWARMER, 0, -11)
      fired, first = fire(b, AVENGERS_SHIELD)
      check(fired and first == ring, "the enemy at the ring")
    end },

    { "Divine Storm: 120% within 24 every 10 s", function()
      local w = aimRun()
      own(w, C_STORM)
      local s, out = park(w, K.SWARMER, 20, 0), park(w, K.SWARMER, 0, 30)
      local _, _, n, dmg = fire(w, DIVINE_STORM)
      eq(dmg[s], 48, "120% of U")
      eq(n[out], nil, "none beyond 24")
      local t = firings(w, w.tick + 700, DIVINE_STORM)
      for k = 2, #t do eq(t[k] - t[k - 1], 200, "every 10 s") end
    end },

    { "Vengeance: +5% damage per crit for 30 s, 3 stacks", function()
      local w = aimRun(nil, nil, "PALADIN_SURE")
      -- The Crusader adds no strike: one crit per swing.
      own(w, C_CRUSADER)
      own(w, C_VENGEANCE)
      park(w, K.SWARMER, 15, 0)
      for k = 1, 4 do
        fire(w, HOLY_STRIKE)
        local r = bufRow(w, VENGEANCE_BUFF)
        eq(w.buf.stacks[r], math.min(k, 3), "stacks after crit " .. k)
        eq(w.buf.endAt[r] - w.tick, 600, "30 s")
      end
    end },

    { "every card's kind, family, rarity, gate and icon, and every node's place in the tree", function()
      local c = ns.Content.sets.PALADIN
      local S, Tl = D.CARD_SPELL, D.CARD_TALENT
      -- id, kind, family, rarity, starter, needsCard, node, maxPicks, maxRank, icon.
      local CARDS = {
        { C_STRIKE, S, 0, 1, 0, 0, 0, 1, 0, 626003 },
        { C_RIGHT, S, 0, 1, 0, 0, 0, 1, 4, 132325 },
        { C_SHOCK, S, 1, 1, 1, 0, 0, 1, 0, 135972 },
        { C_VIGIL, S, 1, 2, 0, C_SHOCK, 0, 1, 1, 236256 },
        { C_EXORCISM, S, 1, 1, 0, 0, 0, 1, 0, 135903 },
        { C_WISDOM, S, 0, 1, 0, 0, 0, 1, 4, 135960 },
        { C_HOLY_POWER, Tl, 1, 1, 0, 0, 0, 2, 0, 135938 },
        { C_ILLUMINATION, Tl, 1, 2, 0, C_SHOCK, 0, 1, 0, 135913 },
        { C_FAVOR, Tl, 1, 3, 0, C_SHOCK, 0, 1, 0, 135915 },
        { C_INFUSION, Tl, 1, 2, 0, C_EXORCISM, 0, 1, 0, 236254 },
        { C_PURIFYING, Tl, 1, 2, 0, C_EXORCISM, 0, 1, 0, 135950 },
        { C_PRECISION, Tl, 1, 1, 0, 0, 0, 1, 0, 135918 },
        { C_GLIMMER, Tl, 1, 3, 0, C_SHOCK, 2, 1, 0, 1360764 },
        { C_FURY, S, 2, 1, 1, 0, 0, 1, 4, 135957 },
        { C_CONSEC, S, 0, 1, 0, 0, 0, 1, 0, 135926 },
        { C_HSHIELD, S, 2, 2, 0, 0, 0, 1, 0, 135880 },
        { C_RET_AURA, S, 2, 1, 0, 0, 0, 1, 0, 135873 },
        { C_HOTR, S, 2, 2, 0, 0, 0, 1, 0, 236253 },
        { C_FURY_BURST, Tl, 2, 2, 0, C_FURY, 0, 1, 0, 135960 },
        { C_RF, Tl, 2, 1, 0, C_FURY, 0, 1, 0, 135962 },
        { C_RECKONING, Tl, 2, 2, 0, 0, 0, 1, 0, 135882 },
        { C_SACRED_DUTY, Tl, 2, 1, 0, C_FURY, 0, 2, 0, 135896 },
        { C_AVENGERS, S, 2, 3, 0, 0, 7, 1, 0, 135874 },
        { C_COMMAND, S, 3, 1, 1, 0, 0, 1, 4, 132347 },
        { C_CRUSADER, S, 0, 1, 0, 0, 0, 1, 4, 135924 },
        { C_JUSTICE, S, 0, 1, 0, 0, 0, 1, 4, 135971 },
        { C_HOW, S, 3, 2, 0, 0, 0, 1, 0, 132326 },
        { C_STORM, S, 3, 2, 0, 0, 0, 1, 0, 236250 },
        { C_IMP_JUDGE, Tl, 3, 1, 0, 0, 0, 2, 0, 135959 },
        { C_SWIFT, Tl, 3, 1, 0, 0, 0, 1, 0, 236258 },
        { C_ARBITER, Tl, 3, 1, 0, 0, 0, 1, 0, 135278 },
        { C_VENGEANCE, Tl, 3, 2, 0, 0, 0, 1, 0, 132275 },
        { C_CONVICTION, Tl, 3, 1, 0, 0, 0, 3, 0, 135957 },
        { C_TWIST, Tl, 3, 3, 0, 0, 12, 1, 0, 135878 },
      }
      eq(#c.cards - #ns.Content.shared.cards, #CARDS, "every Paladin card is in the table")
      for _, row in ipairs(CARDS) do
        local e
        for _, x in ipairs(c.cards) do
          if x.id == row[1] then e = x end
        end
        local got = { e.id, e.kind, e.family or 0, e.rarity or 1, e.starter or 0, e.needsCard or 0, e.node or 0,
          e.maxPicks or 1, e.maxRank or 0, e.icon }
        for k = 2, #row do eq(got[k], row[k], "card " .. row[1] .. " field " .. k) end
      end
      -- id, branch, cost, after, icon; the ultimates and the placeable.
      local TREE = {
        { 1, 1, 1, {}, 135902 }, { 2, 1, 2, { 1 }, 1360764 }, { 3, 1, 2, { 2 }, 236256 },
        { 4, 1, 3, { 3 }, 135902 }, { 5, 1, 3, { 4 }, 135127 },
        { 6, 2, 1, {}, 236264 }, { 7, 2, 2, { 6 }, 135874 }, { 8, 2, 2, { 7 }, 236264 },
        { 9, 2, 3, { 8 }, 135926 }, { 10, 2, 3, { 9 }, 135880 },
        { 11, 3, 1, {}, 135875 }, { 12, 3, 2, { 11 }, 135878 }, { 13, 3, 2, { 12 }, 236246 },
        { 14, 3, 3, { 13 }, 135959 }, { 15, 3, 3, { 14 }, 135875 },
        { 16, 0, 2, { 1, 6, 11 }, 135127 },
      }
      eq(#c.tree, #TREE, "16 nodes")
      for i, row in ipairs(TREE) do
        local nd = c.tree[i]
        eq(nd.id, row[1], "node order")
        eq(nd.branch or 0, row[2], "node " .. row[1] .. " branch")
        eq(nd.cost, row[3], "node " .. row[1] .. " cost")
        eq(#(nd.after or {}), #row[4], "node " .. row[1] .. " parents")
        for k, a in ipairs(row[4]) do eq(nd.after[k], a, "node " .. row[1] .. " after") end
        eq(nd.icon, row[5], "node " .. row[1] .. " icon")
      end
      eq(c.tree[1].ultimate, ULT_WRATH, "Holy Wrath")
      eq(c.tree[6].ultimate, ULT_BULWARK, "Templar's Bulwark")
      eq(c.tree[11].ultimate, ULT_AW, "Avenging Wrath")
      eq(c.tree[16].placeable, 1, "Light's Hammer")
    end },

    { "the numbers and rules no face shows", function()
      local c = ns.Content.sets.PALADIN
      local function find(list, id)
        for _, e in ipairs(list) do
          if e.id == id then return e end
        end
        error("no entry " .. id)
      end
      local function ab(id) return find(c.abilities, id) end
      local function st(id) return find(c.statuses, id) end
      local function bf(id) return find(c.buffs, id) end
      local function card(id) return find(c.cards, id) end
      local function has(tags, bit) return math.floor((tags or 0) / bit) % 2 == 1 end
      eq(c.tower.spellSlots, 5, "five spell slots")
      eq(ab(2004).range, 80, "Light's Hammer drops within 80")
      eq(find(c.wards, W_HAMMER).hpBp, 1000, "the hammer has 10% of the tower's health")
      eq(ab(HOJ).range, ab(JUDGEMENT).range, "Hammer of Justice reaches as far as Judgement")
      eq(find(c.counters, BULWARK_STORE).cap, c.tower.hp, "the Bulwark stores the base health at most")
      eq(st(VIGIL_MARK).duration, 600, "Light's Vigil lasts 30 s")
      eq(st(VIGIL2).duration, st(VIGIL_MARK).duration, "Twin Vigil's mark as long")
      eq(st(GLIMMER).duration, 300, "a Glimmer lasts 15 s")
      eq(st(HALLOWED_AMP).duration, ab(HAMMER_PULSE).cd + 1, "Hallowed Hammer's mark lasts to the next pulse")
      eq(ab(HAMMER_PULSE).slowTicks, ab(HAMMER_PULSE).cd, "Light's Hammer slows until its next pulse")
      eq(ab(HAMMER_PULSE).slowTicks, 40, "for 2 s")
      eq(ab(HALLOWED_PULSE).cd, ab(HAMMER_PULSE).cd, "Hallowed Hammer pulses with the hammer")
      eq(ab(HALLOWED_PULSE).radius, ab(HAMMER_PULSE).radius, "over the same ground")
      eq(ab(HALLOWED_PULSE).tags, ab(HAMMER_PULSE).tags, "which Blessed Ground widens alike")
      eq(st(HALLOWED_AMP).takenSchool, D.HOLY, "Hallowed Hammer: Holy damage taken")
      eq(st(CRUSADER_AMP).takenSchool, D.HOLY, "the Crusader's judgement: Holy damage taken")
      for _, id in ipairs({ LIGHTS_VIGIL, HOLY_SHOCK, EXORCISM, AVENGERS_SHIELD, HAMMER_OF_WRATH, RF_TARGET }) do
        eq(ab(id).range, 60, "a reach of 60: " .. id)
      end
      eq(ab(TWIN_VIGIL).range, 28, "Twin Vigil marks within 28")
      eq(ab(GLIMMER_BURST).radius, 28, "Glimmer of Light bursts within 28")
      eq(ab(RIGHTEOUS_HAMMER).range + ab(RIGHTEOUS_HAMMER).splash, 28, "Hammer of the Righteous: within 16, its splash 12")
      eq(ab(RF_MARK).radius, 20, "Righteous Fury judges within 20 of the target")
      eq(ab(RF_MARK).sel[1].filter, D.F_LACKS, "the unjudged only")
      eq(ab(RF_MARK).sel[1].param, JUDGED, "lacking the Judged mark")
      for _, id in ipairs({ RF_TARGET, RF_MARK }) do
        local r, j = ab(id), ab(JUDGE_FURY)
        eq(r.status, JUDGED, "Righteous Fury judges: " .. id)
        eq(r.slowBp, j.slowBp, "and slows as Seal of Fury's judgement does: " .. id)
        eq(r.slowTicks, j.slowTicks, "as long: " .. id)
        eq(r.tags, ab(JUDGEMENT).tags, "a judgement's reach and duration: " .. id)
      end
      eq(ab(RIGHTEOUS_HAMMER).splash, 12, "Hammer of the Righteous splashes 12")
      local asSel = ab(AVENGERS_SHIELD).sel
      eq(asSel[1].param, D.MARK_CASTING, "Avenger's Shield: a casting enemy first")
      eq(asSel[2].filter, D.F_ELITE, "then an elite or a boss")
      eq(asSel[3].param, D.MARK_WALKING, "then one that stands")
      eq(ab(HS_CAST).crowdRadius, 20, "Holy Shield waits for an enemy within 20")
      eq(ab(HAMMER_OF_WRATH).sel[1].score, D.S_HPLOW, "Hammer of Wrath: the lowest share of health")
      eq(ab(HAMMER_OF_WRATH).sel[1].param, D.MARK_LOW, "under 20%")
      eq(st(VIGIL_MARK).unique, 1, "one Light's Vigil at a time")
      eq(st(VIGIL2).unique, 1, "and one Twin Vigil mark")
      eq(bf(FAVOR_BUFF).consumeTag, bf(FAVOR_BUFF).mods[1].tag, "Divine Favor spent by the Shock it makes crit")
      eq(bf(TWIST_BUFF).consumeTag, D.TAG_SWING, "Twist of Light spent by the swing")
      local rf = card(C_RF).triggers
      eq(rf[1].a, RF_TARGET, "the target first")
      eq(rf[2].a, RF_MARK, "then the 2 around it")
      eq(ab(HS_CAST).cd, bf(HS_BUFF).duration, "Holy Shield is raised again as it ends")
      eq(bf(HS_BUFF).spendOn, D.ON_BLOCK, "a block spends a Holy Shield charge")
      eq(bf(FAVOR_BUFF).duration, ab(FAVOR).cd, "Divine Favor waits until the next")
      eq(bf(ART_BUFF).duration, 400, "the Art of War waits 20 s")
      eq(bf(TWIST_BUFF).duration, 160, "Twist of Light waits 8 s")
      eq(bf(FURY_SHIELD).duration, 600, "the Fury shield lasts 30 s from its last gain")
      eq(bf(BULWARK_SHIELD).ultimate, 1, "the Bulwark is an ultimate")
      eq(bf(AW_BUFF).ultimate, 1, "Avenging Wrath is an ultimate")
      local as = ab(AVENGERS_SHIELD)
      eq(as.jumpRange, 14, "Avenger's Shield jumps 14")
      eq(as.vsMark, ab(RIGHTEOUS_HAMMER).vsMark, "both hammers favour the Judged")
      eq(as.vsBp, ab(RIGHTEOUS_HAMMER).vsBp, "by as much")
      eq(ab(ULT_WRATH).rankOf, HOLY_SHOCK, "Holy Wrath at Holy Shock's rank")
      eq(ab(GLIMMER_BURST).rankOf, HOLY_SHOCK, "Glimmer at Holy Shock's rank")
      eq(ab(BULWARK_BURST).rankOf, HOLY_STRIKE, "the Bulwark's burst at Holy Strike's rank")
      eq(ab(EXORCISM).critMark, D.MARK_UNHOLY, "Exorcism: Undead and Demons")
      eq(ab(DIVINE_STORM).tags, D.TAG_MELEE, "Divine Storm is a weapon blow")
      local prec = card(C_PRECISION).mods[1]
      eq(prec.tag, D.TAG_SPELL, "Divine Precision: spells only")
      eq(prec.school, D.HOLY, "Holy ones")
      local crus = find(c.wards, W_CRUSADER).mods
      eq(crus[1].tag, D.TAG_SWING, "the Crusader hastes the swing")
      eq(crus[2].tag, D.TAG_SWING, "and weakens the swing")
      -- Each trigger hears what it names and nothing more.
      local function heard(t)
        return (t.ability or 0) .. "/" .. (t.tag or 0) .. "/" .. (t.school or 0) .. "/" .. (t.mark or 0)
      end
      local veng = card(C_VENGEANCE).triggers[1]
      eq(veng.on, D.ON_CRIT, "Vengeance on a crit")
      eq(heard(veng), "0/0/0/0", "of anything")
      local glim = card(C_GLIMMER).triggers
      eq(glim[1].on, D.ON_HIT, "a Glimmer on a hit")
      eq(heard(glim[1]), HOLY_SHOCK .. "/0/0/0", "of Holy Shock only")
      eq(heard(glim[2]), HOLY_SHOCK .. "/0/0/0", "the Glimmer burst at each Holy Shock only")
      local reck = card(C_RECKONING).triggers
      eq(heard(reck[1]), "0/0/0/0", "Reckoning stores on any hit taken")
      eq(reck[1].ranged or 0, 0, "a melee hit")
      eq(reck[2].on, D.ON_HIT, "a stored swing goes on a hit")
      eq(heard(reck[2]), HOLY_STRIKE .. "/0/0/0", "of Holy Strike only")
      eq(heard(card(C_RET_AURA).triggers[1]), "0/0/0/0", "Retribution Aura on every melee hit")
      eq(heard(c.tree[13].triggers[1]), HOLY_STRIKE .. "/0/0/0", "the Art of War on a Holy Strike crit")
      eq(aimRun({ 11, 12, 13 }, 11).cache.towerMit, 800, "and 8% of each hit on the tower removed")
      eq(aimRun({ 11, 12 }, 11).cache.towerMit, 0, "none without it")
      eq(heard(card(C_SWIFT).triggers[1]), HOLY_STRIKE .. "/0/0/0", "Swift Judgement counts Holy Strike casts")
      eq(heard(card(C_TWIST).triggers[1]), JUDGEMENT .. "/0/0/0", "Twist of Light on Judgement")
      eq(heard(card(C_HSHIELD).triggers[1]), "0/0/0/0", "Holy Shield on every block")
      eq(card(C_HSHIELD).triggers[1].buff, HS_BUFF, "while it is up")
      eq(heard(card(C_FURY_BURST).triggers[1]), "0/0/0/0", "Fury Burst on the break")
      local inf = card(C_INFUSION).triggers[1]
      eq(inf.on, D.ON_CRIT, "Infusion of Light on a crit")
      eq(inf.ability, HOLY_SHOCK, "of Holy Shock")
      eq(inf.tag or 0, 0, "only")
      eq(card(C_FURY_BURST).triggers[1].buff, FURY_SHIELD, "Fury Burst: the Fury shield's break only")
      eq(c.tree[14].mods[1].tag, ab(JUDGEMENT).tags, "Long Arm of the Law: Judgement's reach")
      eq(c.tree[15].mods[1].tag, bf(AW_BUFF).tags, "Crusade: Avenging Wrath's duration")
      -- The light tag that Illumination hears and Seal of Wisdom cuts is on
      -- Holy Shock and Exorcism alone.
      local light = card(C_ILLUMINATION).triggers[1].tag
      local wisdom = find(c.wards, W_WISDOM).triggers
      eq(wisdom[2].c, light, "Seal of Wisdom cuts the light tag")
      for _, a in ipairs(c.abilities) do
        eq(has(a.tags, light), a.id == HOLY_SHOCK or a.id == EXORCISM, "the light tag on " .. a.id)
      end
      -- Under Twist of Light each Seal's strike repeats as it is.
      for _, seal in ipairs(SEALS) do
        local base, twin = {}, {}
        for _, t in ipairs(find(c.wards, seal.ward).triggers) do
          if t.ability == HOLY_STRIKE then
            if (t.buff or 0) == TWIST_BUFF then twin[#twin + 1] = t else base[#base + 1] = t end
          end
        end
        eq(#twin, #base, "a twin per strike of " .. seal.card)
        for k, t in ipairs(base) do
          local u = twin[k]
          check(u.effect == t.effect and u.a == t.a and u.b == t.b and u.c == t.c and u.chance == t.chance,
            "the twin repeats strike " .. k .. " of " .. seal.card)
        end
      end
    end },

    { "every card and node face reads its numbers from the data", function()
      local c = ns.Content.sets.PALADIN
      local function find(list, id)
        for _, e in ipairs(list) do
          if e.id == id then return e end
        end
        error("no entry " .. id)
      end
      local function ab(id) return find(c.abilities, id) end
      local function st(id) return find(c.statuses, id) end
      local function bf(id) return find(c.buffs, id) end
      local function card(id) return find(c.cards, id) end
      local function node(id) return find(c.tree, id) end
      local function ctr(id) return find(c.counters, id) end
      local function ward(id) return find(c.wards, id) end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      local function sec(t) return n(t / 20) end
      local function sec1(t) return ("%.1f"):format(t / 20) end
      local function trig(cardId, k) return card(cardId).triggers[k or 1] end
      local function mod(cardId, k) return card(cardId).mods[k or 1].value end
      local function wtrig(id, k) return ward(id).triggers[k] end
      -- A haste's cooldown cut, in percent of the cooldown.
      local function cut(bp) return n((BP - BP * BP / (BP + bp)) / 100 + 0.5) end
      local judge, strike = ab(I.JUDGEMENT), ab(I.HOLY_STRIKE)
      local fury = card(I.C_HOLY_POWER).mods
      eq(fury[2].value, fury[1].value, "Holy Power: Shock and Strike alike")
      for _, seal in ipairs(SEALS) do
        if seal.judge ~= I.JUDGE_COMMAND and seal.judge ~= I.JUDGE_FURY then
          eq(ab(seal.judge).power, 30000, "the base judgement of " .. seal.card)
        end
      end
      eq(ab(I.JUDGE_FURY).power, 15000, "Seal of Fury's judgement: 150%")
      eq(ab(I.ULT_WRATH).vsBp, BP, "Holy Wrath: double on Undead and Demons")
      eq(ab(I.JUDGE_COMMAND).vsMark, D.MARK_STUNNED, "Judgement of Command: on a stunned enemy")
      local hsDur = bf(I.HS_BUFF).duration
      local lifeBp = node(5).mods[1].value
      local life = ward(I.W_HAMMER).life
      local radius = node(9).mods[1].value
      -- Holy Shock's first two stages, in their order: the Vigil mark,
      -- a caster mid-cast.
      local shockSel, vigilBit = ab(I.HOLY_SHOCK).sel, st(I.VIGIL_MARK).mark
      local function shockStage(k)
        local s = shockSel[k]
        if s.filter ~= D.F_MARK then return "?" end
        if s.param == vigilBit then return "marked" end
        if s.param == D.MARK_CASTING then return "casters" end
        return "?"
      end
      -- Twin Vigil's reach, and an elite or boss as its first stage.
      local twin = ab(I.TWIN_VIGIL)
      local twinFirst = (twin.sel[1].filter == D.F_ELITE and twin.sel[2].filter == D.F_NOMARK) and ", an elite or boss first"
        or ""
      local faces = {
        CARD_679 = pct(strike.power) .. "% Holy swing, " .. sec1(strike.cd) .. " s, reach " .. n(strike.range),
        CARD_21084 = "+" .. pct(ab(I.RIGHT_HIT).power) .. "% Holy per swing",
        CARD_1311606 = pct(ab(I.HOLY_SHOCK).power) .. "% Holy every " .. sec(ab(I.HOLY_SHOCK).cd) .. " s",
        CARD_1310911 = "+" .. pct(ab(I.HOLY_SHOCK).vsBp) .. "% Holy Shock on a marked enemy",
        CARD_879 = pct(ab(I.EXORCISM).power) .. "% Holy every " .. sec(ab(I.EXORCISM).cd) .. " s",
        CARD_879_NOTE = ab(I.EXORCISM).critMark == D.MARK_UNHOLY and "Always crits Undead and Demons" or "?",
        CARD_1311606_NOTE = "A " .. shockStage(1) .. " enemy first, then a " .. (shockStage(2) == "casters" and "caster" or "?"),
        CARD_1310911_NOTE = "1 mark per " .. sec(ab(I.LIGHTS_VIGIL).cd) .. " s; the Shock resets",
        CARD_26573_NOTE = "Every " .. sec(ab(I.CONSEC_FIRST).cd) .. " s, the " .. n(ab(I.CONSEC_FIRST).cap)
          .. " nearest take double",
        CARD_20177_NOTE = "When the tower is hit",
        CARD_20166 = pct(wtrig(I.W_WISDOM, 2).chance) .. "% of swings: -" .. sec(wtrig(I.W_WISDOM, 2).b)
          .. " s Shock, Exorcism",
        CARD_5923 = "+" .. pct(fury[1].value) .. "% Holy Shock and Strike crit",
        CARD_20210 = "-" .. sec(trig(I.C_ILLUMINATION).b) .. " s Holy Shock per Holy crit",
        CARD_20216 = n(bf(I.FAVOR_BUFF).charges) .. " sure Holy Shock crit every " .. sec(ab(I.FAVOR).cd) .. " s",
        CARD_426065 = "-" .. sec(trig(I.C_INFUSION).b) .. " s Exorcism per Shock crit",
        CARD_429144 = "-" .. cut(mod(I.C_PURIFYING)) .. "% Exorcism cooldown",
        CARD_1310904 = pct(mod(I.C_PRECISION)) .. "% of Armor ignored by Holy spells",
        CARD_287268 = pct(ab(I.GLIMMER_BURST).power) .. "% to " .. n(ab(I.GLIMMER_BURST).cap)
          .. " Glimmered foes per Shock",
        CARD_1311649 = "+" .. pct(ab(I.FURY_HIT).power) .. "% Holy; " .. ("%g"):format(wtrig(I.W_FURY, 4).chance / 100)
          .. "% of swings +" .. n(c.unit * wtrig(I.W_FURY, 4).b / BP) .. " shield",
        CARD_26573 = pct(ab(I.CONSECRATION).power) .. "% Holy within " .. n(ab(I.CONSECRATION).radius) .. " every "
          .. sec(ab(I.CONSECRATION).cd) .. " s",
        CARD_20925 = "+" .. pct(bf(I.HS_BUFF).mods[1].value) .. "% block, " .. pct(ab(I.HS_HIT).power) .. "% on "
          .. n(bf(I.HS_BUFF).charges) .. " blocks, " .. sec(hsDur) .. " s",
        CARD_7294 = pct(ab(I.RET_AURA_HIT).power) .. "% Holy back at each melee attacker",
        CARD_407632 = pct(ab(I.RIGHTEOUS_HAMMER).power) .. "% to " .. n(ab(I.RIGHTEOUS_HAMMER).cap + 1) .. " foes, +"
          .. pct(ab(I.RIGHTEOUS_HAMMER).vsBp) .. "% vs judged, " .. sec(ab(I.RIGHTEOUS_HAMMER).cd) .. " s",
        CARD_1314103 = pct(ab(I.FURY_NOVA).power) .. "% within " .. n(ab(I.FURY_NOVA).radius)
          .. " as Fury shield breaks",
        CARD_20468 = "+" .. n(ab(I.RF_MARK).cap) .. " foes judged near the target",
        CARD_20177 = pct(trig(I.C_RECKONING).chance) .. "% chance to store a swing, up to " .. n(ctr(I.RECKONING).cap),
        CARD_1224697 = "+" .. ("%g"):format(mod(I.C_SACRED_DUTY) / 100) .. "% of swings add "
          .. n(c.unit * wtrig(I.W_FURY, 4).b / BP) .. " Fury shield",
        CARD_31935 = pct(ab(I.AVENGERS_SHIELD).power) .. "% to " .. n(ab(I.AVENGERS_SHIELD).jumps) .. " foes, "
          .. sec(ab(I.AVENGERS_SHIELD).lockTicks) .. " s silence, " .. sec(ab(I.AVENGERS_SHIELD).cd) .. " s",
        CARD_20375 = pct(wtrig(I.W_COMMAND, 2).chance) .. "% of swings add " .. pct(ab(I.COMMAND_HIT).power) .. "% Holy",
        CARD_21082 = "+" .. pct(ward(I.W_CRUSADER).mods[1].value) .. "% swing speed, " .. pct(ward(I.W_CRUSADER).mods[2].value)
          .. "% swing damage",
        CARD_20164 = pct(wtrig(I.W_JUSTICE, 2).chance) .. "% of swings stun " .. sec(ab(I.JUSTICE_STUN).stunTicks) .. " s",
        CARD_24275 = pct(ab(I.HAMMER_OF_WRATH).power) .. "% Holy to a foe under " .. pct(c.rules.lowHpBp) .. "%, "
          .. sec(ab(I.HAMMER_OF_WRATH).cd) .. " s",
        CARD_407778 = pct(ab(I.DIVINE_STORM).power) .. "% Holy within " .. n(ab(I.DIVINE_STORM).radius) .. ", every "
          .. sec(ab(I.DIVINE_STORM).cd) .. " s",
        CARD_25956 = "+" .. pct(mod(I.C_IMP_JUDGE)) .. "% Judgement speed",
        CARD_1310994 = n(ctr(I.SWIFT).cap) .. "rd swing readies Judgement",
        CARD_1311087 = "+" .. pct(mod(I.C_ARBITER)) .. "% swings, judged debuffs last "
          .. n((BP + mod(I.C_ARBITER, 2)) / BP) .. "x",
        CARD_20049 = "+" .. pct(bf(I.VENGEANCE_BUFF).mods[1].value) .. "% damage " .. sec(bf(I.VENGEANCE_BUFF).duration)
          .. " s per crit, " .. n(bf(I.VENGEANCE_BUFF).stackCap) .. " stacks",
        CARD_20117 = "+" .. pct(mod(I.C_CONVICTION)) .. "% Holy Strike crit chance",
        CARD_1310735 = "2x Seal on the swing after Judgement",
        CARD_20210_NOTE = "Holy Shock and Exorcism crits only",
        CARD_20468_NOTE = "Judged: " .. pct(ab(I.RF_MARK).slowBp) .. "% slow for " .. sec(ab(I.RF_MARK).slowTicks) .. " s",
        CARD_21084_NOTE = "Judgement: " .. pct(ab(I.JUDGE_RIGHT).power) .. "% Holy",
        CARD_20166_NOTE = "Judgement: " .. pct(ab(I.JUDGE_WISDOM).power) .. "% Holy",
        CARD_1311649_NOTE = "Judgement: " .. pct(ab(I.JUDGE_FURY).power) .. "%, " .. pct(ab(I.JUDGE_FURY).slowBp)
          .. "% slow, mark " .. sec(st(I.JUDGED).duration) .. " s",
        CARD_20375_NOTE = "Judgement: " .. pct(ab(I.JUDGE_COMMAND).power) .. "%, x" .. n((BP + ab(I.JUDGE_COMMAND).vsBp) / BP)
          .. " on a stunned foe",
        CARD_21082_NOTE = "Judgement " .. pct(ab(I.JUDGE_CRUSADER).power) .. "%, +" .. pct(st(I.CRUSADER_AMP).takenBp)
          .. "% Holy taken " .. sec(st(I.CRUSADER_AMP).duration) .. " s",
        CARD_20164_NOTE = "Judgement: " .. pct(ab(I.JUDGE_JUSTICE).power) .. "% and a " .. sec(ab(I.JUDGE_JUSTICE).stunTicks)
          .. " s stun",
        NODE_PALADIN_1_FACE = "Ultimate: " .. pct(ab(I.ULT_WRATH).power) .. "% Holy to every enemy, "
          .. "double on Undead and Demons, and a "
          .. sec(ab(I.ULT_WRATH).stunTicks) .. " s stun (bosses: 25%, no stun).",
        NODE_PALADIN_2_FACE = "The draft can offer Glimmer of Light: each Holy Shock also hits up to "
          .. n(ab(I.GLIMMER_BURST).cap) .. " Glimmered enemies.",
        NODE_PALADIN_3_FACE = "Light's Vigil marks a second enemy within " .. n(twin.range) .. twinFirst
          .. ", so 2 marks can stand.",
        NODE_PALADIN_4_FACE = "Holy Wrath deals " .. pct(node(4).mods[1].value) .. "% more and readies Holy Shock. Each Holy Shock hit "
          .. "heals the tower " .. node(4).triggers[2].a / 100 .. "%.",
        NODE_PALADIN_5_FACE = "Light's Hammer lasts " .. sec(life * lifeBp / BP) .. " s longer, and enemies under it take "
          .. pct(st(I.HALLOWED_AMP).takenBp) .. "% more Holy damage.",
        NODE_PALADIN_6_FACE = "Ultimate: for " .. sec(bf(I.BULWARK_SHIELD).duration) .. " s a shield of "
          .. pct(bf(I.BULWARK_SHIELD).shieldBp) .. "% of base health; broken or run out, it hits every enemy for "
          .. pct(ab(I.BULWARK_BURST).power) .. "% of Holy Strike plus all it absorbed (bosses 25% of the "
          .. pct(ab(I.BULWARK_BURST).power) .. "%).",
        NODE_PALADIN_7_FACE = "The draft can offer Avenger's Shield; Hammer of Justice every "
          .. sec(ab(I.HOJ).cd * BP / (BP + node(7).mods[1].value)) .. " s instead of " .. sec(ab(I.HOJ).cd) .. ".",
        NODE_PALADIN_8_FACE = "Templar's Bulwark's shield is " .. pct(node(8).mods[1].value)
          .. "% bigger, and its burst deals " .. pct(node(8).mods[2].value) .. "% more.",
        NODE_PALADIN_9_FACE = "Consecration reaches " .. n(ab(I.CONSECRATION).radius * (BP + radius) / BP)
          .. " instead of " .. n(ab(I.CONSECRATION).radius) .. ", and Light's Hammer " .. pct(node(9).mods[2].value)
          .. "% farther.",
        NODE_PALADIN_10_FACE = "Holy Shield deals " .. pct(node(10).mods[1].value) .. "% more damage.",
        NODE_PALADIN_11_FACE = "Ultimate: for " .. sec(bf(I.AW_BUFF).duration) .. " s, +" .. pct(bf(I.AW_BUFF).mods[1].value)
          .. "% damage, Judgement every " .. sec(bf(I.AW_BUFF).cdTo) .. " s and Hammer of Wrath on any enemy "
          .. "that stands (bosses: +" .. ("%.1f"):format(bf(I.AW_BUFF).mods[1].value / 400) .. "%, Judgement every "
          .. sec(judge.cd) .. " s).",
        NODE_PALADIN_13_FACE = "A Holy Strike crit lets the next Hammer of Wrath within " .. sec(bf(I.ART_BUFF).duration)
          .. " s hit any enemy that stands, whatever its health. The tower takes " .. pct(node(13).mods[1].value)
          .. "% less damage.",
        NODE_PALADIN_14_FACE = "Judgement reaches " .. n(judge.range + node(14).mods[1].value) .. " instead of "
          .. n(judge.range) .. ".",
        NODE_PALADIN_15_FACE = "Avenging Wrath lasts " .. sec(math.floor(bf(I.AW_BUFF).duration * (BP + node(15).mods[1].value) / BP) - bf(I.AW_BUFF).duration)
          .. " s longer.",
        NODE_PALADIN_16_FACE = "Click the board to drop a hammer for " .. sec(life) .. " s: enemies within "
          .. n(ab(I.HAMMER_PULSE).radius) .. " are slowed " .. pct(ab(I.HAMMER_PULSE).slowBp) .. "% and take "
          .. pct(ab(I.HAMMER_PULSE).power) .. "% Holy every " .. sec(ab(I.HAMMER_PULSE).cd) .. " s. Every "
          .. sec(find(c.abilities, 2004).cd) .. " s.",
      }
      local keys = T.localeKeys()
      for _, k in ipairs(T.sortedKeysAny(faces)) do
        local key = (k:match("^CARD_%d+$") and k .. "_FACE") or k
        eq(keys[key] and keys[key].text, faces[k], key)
      end
    end },

    { "every MELEE attack reaches 28 or less, its splash included", function()
      local c = ns.Content.sets.PALADIN
      local n = 0
      for _, a in ipairs(c.abilities) do
        if (a.tags or 0) % (2 * D.TAG_MELEE) >= D.TAG_MELEE then
          n = n + 1
          local reach = math.max(a.range or 0, a.radius or 0) + (a.splash or 0)
          check(reach <= 28, a.id .. " reaches " .. reach .. ", over 28")
        end
      end
      eq(n, 3, "Holy Strike, Hammer of the Righteous and Divine Storm")
    end },

    { "the base attack of every family is Holy Strike, a melee swing with no fallback", function()
      local c = ns.Content.sets.PALADIN
      eq(c.tower.abilities[1], HOLY_STRIKE, "the base attack first")
      local strike
      for _, a in ipairs(c.abilities) do
        if a.id == HOLY_STRIKE then strike = a end
        eq(a.orElse, nil, a.id .. ": nothing fires in its place")
      end
      eq(strike.tags, D.TAG_MELEE + D.TAG_SWING, "a melee swing")
      eq(strike.range, 24, "at reach 24")
      for _, starter in ipairs({ C_SHOCK, C_FURY, C_COMMAND }) do
        local w = aimRun()
        own(w, starter)
        park(w, K.SWARMER, 12, 0)
        eq(T.ownedRow(w, HOLY_STRIKE, w.towerSlot) > 0, true, starter .. ": Holy Strike stays")
        local t = firings(w, 240, HOLY_STRIKE)
        check(#t >= 14, starter .. ": a swing every 0.8 s at the ring (" .. #t .. ")")
      end
    end },

    { "with nothing in reach the Paladin waits: no swing, no hammer at enemies walking in; Judgement alone takes one",
      function()
      local w = aimRun()
      own(w, C_FURY)
      own(w, C_HOTR)
      own(w, C_HOW)
      for k = 1, 6 do walker(w, K.SWARMER, 30 + 5 * k, 0) end
      local low = walker(w, K.SWARMER, 0, 40)
      w.ent.hp[low] = 1
      for _, id in ipairs({ HOLY_STRIKE, RIGHTEOUS_HAMMER, HAMMER_OF_WRATH, CONSECRATION, DIVINE_STORM }) do
        if rowOf(w, id) > 0 then check(not fire(w, id), id .. " waits") end
      end
      check(fire(w, JUDGEMENT), "Judgement fires at an enemy walking in within 60")
    end },

    { "Consecration comes with the kit: each family's run clears the ring in wave 1, before any pick past the starter", function()
      local w0 = newRun()
      eq(T.ownedRow(w0, CONSECRATION, w0.towerSlot) > 0, true, "owned from the start")
      for _, starter in ipairs({ C_SHOCK, C_FURY, C_COMMAND }) do
        local w = Sim.newRun({ seed = 1000 + 7919, keystone = 1, class = "PALADIN" })
        eq(w.draft.open, 1, starter .. ": the starter draft")
        local pick
        for i = 1, w.draft.offerN do
          if w.spec.cards[w.draft.card[i]].id == starter then pick = i end
        end
        Sim.queueInput(w, "pick", pick)
        Sim.step(w)
        eq(w.draft.open, 0, starter .. ": picked")
        local fired, kills = {}, 0
        while w.draft.open == 0 and w.status == "running" and w.wave <= 1 do
          Sim.step(w)
          Sim.drainEvents(w, function(kind, a, b)
            if kind == "area" and b == CONSECRATION then fired[#fired + 1] = w.tick end
          end)
        end
        eq(w.wave, 1, starter .. ": wave 1, before its draft")
        check(#fired >= 10, starter .. ": Consecration pulses at the ring in wave 1 (" .. #fired .. ")")
      end
    end },

    { "a card that needs another is offered only with it", function()
      local c = ns.Content.sets.PALADIN
      local n = 0
      for _, card in ipairs(c.cards) do
        if card.needsCard then
          n = n + 1
          local nodes, ult = {}, 0
          if card.node then
            for _, nd in ipairs(c.tree) do
              if nd.ultimate and nd.branch == card.family then ult = nd.id end
            end
            for _, nd in ipairs(c.tree) do
              if nd.branch == card.family and nd.id <= card.node then nodes[#nodes + 1] = nd.id end
            end
          end
          local w = aimRun(nodes, ult)
          check(not valid(w, card.id), card.id .. ": not offered without " .. card.needsCard)
          own(w, card.needsCard)
          check(valid(w, card.id), card.id .. ": offered with " .. card.needsCard)
        end
      end
      eq(n, 9, "the cards that need another")
    end },

    -- Every tower strike beyond 28, power 0 included, in real runs of each
    -- family, of Protection and Retribution with the Holy cards drafted,
    -- and of a tree loadout per branch (Glimmer of Light and Twin Vigil;
    -- Avenger's Shield; Avenging Wrath, kept up a third of the time, and
    -- the Art of War). Judgement is the one ability that takes a plain
    -- enemy out there; a Protection or Retribution run with no Holy card
    -- and no tree still lands under 12% of its attacks beyond 28, and
    -- under 5% without Judgement's own and its answers'.
    { "beyond 28 every family acts only on casters mid-cast, elites and bosses, Judgement and its answers apart",
      function()
      local Target, Effect = Sim.Target, Sim.Effect
      local push, strike, SUB = World.pushEvent, Effect.strike, World.SUB
      -- A cast bar, an elite's or a boss's frame, or a stun's tint (a
      -- caster Hammer of Justice stopped).
      local function reason(w, s)
        local fl = w.ent.flags[s]
        return fl % 4 >= 2 or fl % 2 == 1 or Target.hasMark(w, s, D.MARK_CASTING) or Target.hasMark(w, s, D.MARK_HELD)
      end
      -- What may still act on a plain enemy beyond 28: Hammer of Justice,
      -- which stops the cast before its stun lands, and the two ultimates
      -- that hit every enemy on the board at once.
      local EXEMPT = { [HOJ] = true, [ULT_WRATH] = true, [BULWARK_BURST] = true }
      -- Judgement reaches the strongest enemy within 60, and what answers
      -- it lands on that same target: each Seal's judgement and Righteous
      -- Fury's mark on the target. Righteous Fury's marks around the
      -- target stay under the rule.
      local JUDGES = { [JUDGEMENT] = true, [RF_TARGET] = true }
      for _, seal in ipairs(SEALS) do JUDGES[seal.judge] = true end
      local SONGFLOWER = 15366
      local function slotOf(w, id)
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.id[s] == id then return s end
        end
      end
      local HOLY_CARDS = { C_SHOCK, C_VIGIL, C_EXORCISM }
      local cases = {
        { f = 1 }, { f = 2 }, { f = 3 },
        { f = 2, own = HOLY_CARDS }, { f = 3, own = HOLY_CARDS },
        { f = 1, nodes = { 1, 2, 3 }, ult = 1, keystone = 2, own = { C_VIGIL, C_GLIMMER } },
        { f = 2, nodes = { 6, 7 }, ult = 6, own = { C_AVENGERS } },
        { f = 3, nodes = { 11, 12, 13 }, ult = 11, keystone = 2, own = { C_HOW }, wrath = true },
      }
      local fired = {}
      for _, case in ipairs(cases) do
        local attacks, far, farJudged, exempt, thrown, judged = 0, 0, 0, 0, 0, 0
        local plain = {}
        local shieldTick = -1
        World.pushEvent = function(w, kind, a, b, x, y, v)
          local ent, t = w.ent, w.towerSlot
          if a == ent.id[t] and b ~= a and (kind == "shot" or kind == "area") then
            attacks = attacks + 1
            local s = kind == "shot" and b ~= 0 and slotOf(w, b)
            if s then
              local dx, dy = (ent.x[s] - ent.x[t]) / SUB, (ent.y[s] - ent.y[t]) / SUB
              if dx * dx + dy * dy > 28 * 28 then
                far = far + 1
                if kind == "shot" and JUDGES[v] then farJudged = farJudged + 1 end
              end
            end
          end
          return push(w, kind, a, b, x, y, v)
        end
        Effect.strike = function(w, ctx, tgt)
          local ent, t = w.ent, w.towerSlot
          if ent.alive[tgt] and ent.team[ctx.src] ~= World.TEAM_ENEMY then
            local id = w.spec.abilities[w.abl.spec[ctx.row]].id
            fired[id] = true
            -- Songflower moves every reach and radius out by 10% a pick.
            local bound = 28 * (10 + w.card.picks[w.spec.cardIndex[SONGFLOWER]]) / 10
            local dx, dy = (ent.x[tgt] - ent.x[t]) / SUB, (ent.y[tgt] - ent.y[t]) / SUB
            -- Avenger's Shield's bounces after its first target are a
            -- thrown shield's arc, which the board draws.
            local bounce = false
            if id == AVENGERS_SHIELD then
              bounce = shieldTick == w.tick
              shieldTick = w.tick
            end
            if dx * dx + dy * dy > bound * bound and not reason(w, tgt) then
              if EXEMPT[id] then exempt = exempt + 1
              elseif JUDGES[id] then judged = judged + 1
              elseif bounce then thrown = thrown + 1
              else plain[id] = (plain[id] or 0) + 1 end
            end
          end
          return strike(w, ctx, tgt)
        end
        local where = ("family %d%s%s"):format(case.f, case.own and " owning " .. table.concat(case.own, ",") or "",
          case.nodes and " on nodes " .. table.concat(case.nodes, ",") or "")
        local ok, err = pcall(function()
          for _, i in ipairs({ 201, 202, 203 }) do
            local given = false
            local loadout = case.nodes and { nodes = bits(case.nodes), ult = case.ult, keep = {} }
            T.Balance.play(Sim, "PALADIN", "family" .. case.f, case.keystone or 1, 1000 + 7919 * i, loadout, {
              after = function(w)
                if not given and case.own and w.draft.open == 0 and w.wave >= 2 then
                  given = true
                  for _, id in ipairs(case.own) do
                    if w.card.picks[w.spec.cardIndex[id]] == 0 then own(w, id) end
                  end
                end
                if case.wrath and w.tick % 780 == 0 then Buff.apply(w, w.spec.buffIndex[AW_BUFF]) end
              end,
            })
          end
        end)
        World.pushEvent, Effect.strike = push, strike
        if not ok then error(err, 0) end
        io.write(("     %s: %d of %d attacks beyond 28 (%.1f%%), %d of them Judgement's, %d exempt, %d judged, %d bounces\n")
          :format(where, far, attacks, 100 * far / attacks, farJudged, exempt, judged, thrown))
        check(judged > 0, where .. ": Judgement reaches a plain enemy beyond 28")
        check(far > 0, where .. ": the tower reaches the casters")
        local wrong = {}
        for _, id in ipairs(T.sortedKeysAny(plain)) do wrong[#wrong + 1] = id .. " x" .. plain[id] end
        eq(table.concat(wrong, ", "), "", where .. ": beyond 28 on an enemy with no cast bar or elite frame")
        if case.f > 1 and not case.own then
          check(far * 100 < attacks * 12, ("%s: %.1f%% of attacks beyond 28, over 12%%"):format(where, 100 * far / attacks))
          check((far - farJudged) * 100 < attacks * 5, ("%s: %.1f%% of attacks beyond 28 are not Judgement's, over 5%%")
            :format(where, 100 * (far - farJudged) / attacks))
        end
      end
      -- The runs fire what they are there to watch.
      for _, id in ipairs({ HOLY_SHOCK, LIGHTS_VIGIL, EXORCISM, GLIMMER_BURST, TWIN_VIGIL, AVENGERS_SHIELD,
        HAMMER_OF_WRATH, JUDGEMENT }) do
        check(fired[id], "ability " .. id .. " struck in the runs")
      end
    end, 10 },

    -- The numbers the class page states, read from the data, so that a
    -- change of one shows on the page. Every number in its kit, family,
    -- tree and implementation sections stands inside one of these phrases,
    -- or in the few that name a rule rather than the data.
    { "docs/classes/paladin.md states the kit's numbers as the data has them", function()
      local c = ns.Content.sets.PALADIN
      local spec = Sim.compile(c)
      local function find(list, id)
        for _, e in ipairs(list) do
          if e.id == id then return e end
        end
        error("no entry " .. id)
      end
      local function ab(id) return find(c.abilities, id) end
      local function card(id) return find(c.cards, id) end
      local function bf(id) return find(c.buffs, id) end
      local function st(id) return find(c.statuses, id) end
      local function ctr(id) return find(c.counters, id) end
      local function ward(id) return find(c.wards, id) end
      local function node(id) return find(c.tree, id) end
      local function mod(id, k) return card(id).mods[k or 1].value end
      local function wtrig(id, k) return ward(id).triggers[k] end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return ("%g"):format(bp / 100) end
      local function sec(t) return t % 20 == 0 and n(t / 20) or ("%.1f"):format(t / 20) end
      local WORD = { "one", "two", "three", "four", "five", "six" }
      local f = assert(io.open(T.root .. "/docs/classes/paladin.md", "r"))
      local page = f:read("*a"):gsub("%s+", " ")
      f:close()
      local hp, unit = c.tower.hp, c.unit
      local strike, consec, first = ab(I.HOLY_STRIKE), ab(I.CONSECRATION), ab(I.CONSEC_FIRST)
      local judge, shock, hotr, as = ab(I.JUDGEMENT), ab(I.HOLY_SHOCK), ab(I.RIGHTEOUS_HAMMER), ab(I.AVENGERS_SHIELD)
      local hoj, lh, pulse, vigil, exo = ab(I.HOJ), ab(2004), ab(I.HAMMER_PULSE), ab(I.LIGHTS_VIGIL), ab(I.EXORCISM)
      local glim, ds, how, hs, hsb = ab(I.GLIMMER_BURST), ab(I.DIVINE_STORM), ab(I.HAMMER_OF_WRATH), ab(I.HS_CAST), bf(I.HS_BUFF)
      local wrath, burst, aw, bul = ab(I.ULT_WRATH), ab(I.BULWARK_BURST), bf(I.AW_BUFF), bf(I.BULWARK_SHIELD)
      local fury, shieldBp = wtrig(I.W_FURY, 4), bf(I.FURY_SHIELD).shieldBp
      local sd, rfm, nova = mod(I.C_SACRED_DUTY), ab(I.RF_MARK), ab(I.FURY_NOVA)
      local root
      for _, nd in ipairs(c.tree) do
        if nd.placeable == 1 then root = nd.id end
      end
      local song = card(15366)
      local function row(id, name)
        local nd = node(id)
        local branch = ({ "Holy", "Protection", "Retribution" })[nd.branch or 0] or "root"
        return "| " .. id .. " | " .. branch .. " | " .. n(nd.cost) .. " | " .. name .. " | "
      end
      local phrases = {
        -- Kit.
        "Unit " .. n(unit) .. ": one rank-1 Holy Strike. Tower " .. n(hp) .. " health, Armor " .. n(c.tower.armor) .. ", "
          .. pct(c.tower.mods[1].value) .. "% dodge, " .. WORD[c.tower.spellSlots] .. " spell slots. Ids from block 2.",
        "**Holy Strike**, the base attack of all three families, is the kit card " .. I.C_STRIKE .. ": " .. pct(strike.power)
          .. "% Holy every " .. sec(strike.cd) .. " s at the nearest enemy within " .. n(strike.range),
        "**Consecration**, the kit card " .. I.C_CONSEC .. ", owned from the start: " .. pct(consec.power)
          .. "% Holy to every enemy within " .. n(consec.radius) .. " every " .. sec(consec.cd) .. " s, and every "
          .. sec(first.cd) .. " s a second pulse of " .. pct(first.power) .. "% on the " .. n(first.cap) .. " nearest within "
          .. n(first.radius),
        "**Judgement**: every " .. sec(judge.cd) .. " s within " .. n(judge.range),
        "With none within " .. n(judge.range) .. ", it waits",
        "the most health within " .. n(judge.range),
        "Seal of Righteousness, the kit card " .. I.C_RIGHT,
        "The " .. WORD[#SEALS] .. " Seals share `maxRank` " .. n(card(I.C_RIGHT).maxRank),
        "every " .. sec(hoj.cd) .. " s, a casting enemy within " .. n(hoj.range) .. " loses its cast and is stunned for "
          .. sec(hoj.stunTicks) .. " s",
        "opened by the root node " .. root .. ": a ward of " .. n(hp * ward(I.W_HAMMER).hpBp / BP) .. " health ("
          .. pct(ward(I.W_HAMMER).hpBp) .. "% of the tower's) dropped within " .. n(lh.range) .. " for "
          .. sec(ward(I.W_HAMMER).life) .. " s, every " .. sec(lh.cd) .. " s. Every " .. sec(pulse.cd) .. " s it deals "
          .. pct(pulse.power) .. "% Holy and a " .. pct(pulse.slowBp) .. "% slow for " .. sec(pulse.slowTicks)
          .. " s to every enemy within " .. n(pulse.radius),
        "Swift Judgement (" .. n(ctr(I.SWIFT).cap) .. " swings), Reckoning's stored swings (" .. n(ctr(I.RECKONING).cap)
          .. ") and Templar's Bulwark's store (what the shield absorbed, " .. n(ctr(I.BULWARK_STORE).cap) .. " at most)",
        "Every MELEE row reaches 28 or less with its splash: Holy Strike (" .. n(strike.range)
          .. "), Hammer of the Righteous (" .. n(hotr.range) .. ", its splash " .. n(hotr.splash) .. ") and Divine Storm ("
          .. n(ds.radius) .. ")",
        "Songflower, the neutral card of +" .. pct(song.mods[1].value) .. "% range and area radius a pick",
        "Holy Shock, Light's Vigil and Exorcism reach " .. n(shock.range),
        -- Families and ultimates.
        "Holy Wrath: " .. pct(wrath.power) .. "% Holy to every enemy, double on Undead and Demons, and a "
          .. sec(wrath.stunTicks) .. " s stun (1) |",
        "Templar's Bulwark: a shield of the tower's base health for " .. sec(bul.duration) .. " s; broken or run out, "
          .. pct(burst.power) .. "% of Holy Strike plus all it absorbed on every enemy (6) |",
        "Avenging Wrath: for " .. sec(aw.duration) .. " s, +" .. pct(aw.mods[1].value) .. "% damage, Judgement every "
          .. (aw.cdTo == 20 and "second" or sec(aw.cdTo) .. " s") .. " and Hammer of Wrath on any enemy that stands (11) |",
        "An ultimate's hits deal " .. pct(D.BOSS_ULT_SHARE) .. "% to a boss",
        "the default rank step: +" .. pct(spec.abilities[spec.abilityIndex[I.HOLY_STRIKE]].rankBp) .. "% of its rank-1 power",
        -- Holy.
        "**Holy Shock** (starter): " .. pct(shock.power) .. "% Holy every " .. sec(shock.cd) .. " s within " .. n(shock.range)
          .. ", at the nearest enemy carrying Light's Vigil, else the nearest caster mid-cast, else the farthest enemy at"
          .. " the ring",
        "every " .. sec(vigil.cd) .. " s, a mark on the elite or boss with the most health within " .. n(vigil.range),
        "at a time, for " .. sec(st(I.VIGIL_MARK).duration) .. " s. Holy Shock spends it for +" .. pct(shock.vsBp) .. "%",
        "**Exorcism**: " .. pct(exo.power) .. "% Holy every " .. sec(exo.cd) .. " s within " .. n(exo.range),
        "each Holy Strike hit has " .. pct(wtrig(I.W_WISDOM, 2).chance) .. "% to take " .. sec(wtrig(I.W_WISDOM, 2).b)
          .. " s off Holy Shock and Exorcism. Judgement: " .. pct(ab(I.JUDGE_WISDOM).power) .. "%.",
        "**Holy Power**: +" .. pct(mod(I.C_HOLY_POWER)) .. "% crit chance to Holy Shock and Holy Strike per pick, "
          .. WORD[card(I.C_HOLY_POWER).maxPicks] .. " picks",
        "a crit of Holy Shock or Exorcism takes " .. sec(card(I.C_ILLUMINATION).triggers[1].b) .. " s off Holy Shock",
        "every " .. sec(ab(I.FAVOR).cd) .. " s, the next Holy Shock within " .. sec(bf(I.FAVOR_BUFF).duration)
          .. " s is a sure crit",
        "a Holy Shock crit takes " .. sec(card(I.C_INFUSION).triggers[1].b) .. " s off Exorcism",
        "**Divine Precision**: Holy spells ignore " .. pct(mod(I.C_PRECISION)) .. "% of Armor",
        "(Rare, node " .. card(I.C_GLIMMER).node .. ", needs Holy Shock), each Holy Shock hit leaves a Glimmer for "
          .. sec(st(I.GLIMMER).duration) .. " s, and each Holy Shock deals " .. pct(glim.power) .. "% at its rank to the "
          .. n(glim.cap) .. " nearest Glimmered enemies within " .. n(glim.radius),
        -- Protection.
        "each Holy Strike hit adds " .. pct(ab(I.FURY_HIT).power) .. "% Holy, and " .. pct(fury.chance) .. "% of the hits add "
          .. n(unit * fury.b / BP) .. " (" .. pct(fury.b) .. "% of U) to a shield of at most " .. pct(shieldBp)
          .. "% of the tower's health (" .. n(hp * shieldBp / BP) .. "), up for " .. sec(bf(I.FURY_SHIELD).duration)
          .. " s from its last gain. Judgement: " .. pct(ab(I.JUDGE_FURY).power) .. "%, a " .. pct(ab(I.JUDGE_FURY).slowBp)
          .. "% slow and the Judged mark for " .. sec(st(I.JUDGED).duration) .. " s",
        "(within " .. n(hs.crowdRadius) .. "), every " .. sec(hs.cd) .. " s: +" .. pct(hsb.mods[1].value) .. "% block for "
          .. sec(hsb.duration) .. " s or " .. n(hsb.charges) .. " blocks, and each block strikes the attacker for "
          .. pct(ab(I.HS_HIT).power) .. "%",
        "**Retribution Aura**: " .. pct(ab(I.RET_AURA_HIT).power) .. "% Holy back at each melee attacker",
        "**Hammer of the Righteous** (Uncommon): " .. pct(hotr.power) .. "% Holy every " .. sec(hotr.cd)
          .. " s at a Judged enemy within " .. n(hotr.range) .. ", else the nearest, and the " .. n(hotr.cap)
          .. " nearest within " .. n(hotr.splash) .. " of it; +" .. pct(hotr.vsBp) .. "% on Judged enemies",
        "breaks, " .. pct(nova.power) .. "% Holy to every enemy within " .. n(nova.radius),
        "its target takes the Judged mark and a " .. pct(ab(I.RF_TARGET).slowBp) .. "% slow for "
          .. sec(ab(I.RF_TARGET).slowTicks) .. " s (renewed when it carries them already), then so do the " .. n(rfm.cap)
          .. " nearest unjudged enemies within " .. n(rfm.radius) .. " of it that stand",
        "each hit taken has " .. pct(card(I.C_RECKONING).triggers[1].chance) .. "% to store a swing, "
          .. n(ctr(I.RECKONING).cap) .. " at most",
        "down to the trigger depth: " .. n(D.TRIGGER_DEPTH) .. " per swing",
        "**Sacred Duty** (needs Seal of Fury): " .. pct(sd) .. "% more of the Holy Strike hits add "
          .. n(unit * fury.b / BP) .. " to the Fury shield per pick, " .. WORD[card(I.C_SACRED_DUTY).maxPicks] .. " picks: "
          .. pct(fury.chance + sd) .. "% with one, " .. pct(fury.chance + 2 * sd) .. "% with both",
        "(Rare, node " .. card(I.C_AVENGERS).node .. "), " .. pct(as.power) .. "% Holy every " .. sec(as.cd) .. " s within "
          .. n(as.range),
        "bouncing to " .. n(as.jumps - 1) .. " more within " .. n(as.jumpRange) .. " of each; +" .. pct(as.vsBp)
          .. "% on Judged enemies, and every enemy hit is silenced for " .. sec(as.lockTicks) .. " s",
        -- Retribution.
        "each Holy Strike hit has " .. pct(wtrig(I.W_COMMAND, 2).chance) .. "% to add " .. pct(ab(I.COMMAND_HIT).power)
          .. "% Holy. Judgement: " .. pct(ab(I.JUDGE_COMMAND).power) .. "%, double on a stunned enemy",
        "Holy Strike " .. pct(ward(I.W_CRUSADER).mods[1].value) .. "% faster and " .. pct(-ward(I.W_CRUSADER).mods[2].value)
          .. "% weaker. Judgement: " .. pct(ab(I.JUDGE_CRUSADER).power) .. "% and " .. pct(st(I.CRUSADER_AMP).takenBp)
          .. "% more Holy damage taken for " .. sec(st(I.CRUSADER_AMP).duration) .. " s",
        "each Holy Strike hit has " .. pct(wtrig(I.W_JUSTICE, 2).chance) .. "% to stun for "
          .. sec(ab(I.JUSTICE_STUN).stunTicks) .. " s. Judgement: " .. pct(ab(I.JUDGE_JUSTICE).power) .. "% and a "
          .. sec(ab(I.JUDGE_JUSTICE).stunTicks) .. " s stun",
        "**Hammer of Wrath** (Uncommon): " .. pct(how.power) .. "% Holy every " .. sec(how.cd) .. " s within " .. n(how.range)
          .. " at the enemy with the lowest share of health among those at or under " .. pct(c.rules.lowHpBp) .. "%",
        "**Divine Storm** (Uncommon): " .. pct(ds.power) .. "% Holy to every enemy within " .. n(ds.radius) .. ", every "
          .. sec(ds.cd) .. " s",
        "**Improved Judgement**: Judgement " .. pct(mod(I.C_IMP_JUDGE)) .. "% faster per pick, "
          .. WORD[card(I.C_IMP_JUDGE).maxPicks] .. " picks",
        "**Sacred Arbiter**: +" .. pct(mod(I.C_ARBITER)) .. "% Holy Strike damage",
        "each crit gives +" .. pct(bf(I.VENGEANCE_BUFF).mods[1].value) .. "% damage for " .. sec(bf(I.VENGEANCE_BUFF).duration)
          .. " s, " .. n(bf(I.VENGEANCE_BUFF).stackCap) .. " stacks",
        "**Conviction**: +" .. pct(mod(I.C_CONVICTION)) .. "% Holy Strike crit chance per pick, "
          .. WORD[card(I.C_CONVICTION).maxPicks] .. " picks",
        "(Rare, node " .. card(I.C_TWIST).node .. "), each Judgement makes the next Holy Strike within "
          .. sec(bf(I.TWIST_BUFF).duration) .. " s apply the Seal's strike twice",
        -- Tree.
        "The root and " .. n((#c.tree - 1) / 3) .. " nodes per branch.",
        row(1, "Holy Wrath"), row(2, "Glimmer of Light"),
        row(3, "Twin Vigil") .. "a tick after each Light's Vigil, a second mark within " .. n(ab(I.TWIN_VIGIL).range),
        row(4, "Wrath of the Light") .. "+" .. pct(node(4).mods[1].value) .. "% Holy Wrath, which makes Holy Shock ready; each Holy Shock hit "
          .. "heals the tower " .. node(4).triggers[2].a / 100 .. "% of its health",
        row(5, "Hallowed Hammer") .. "Light's Hammer lasts " .. sec(math.floor(ward(I.W_HAMMER).life * node(5).mods[1].value / BP))
          .. " s longer, and each pulse leaves +" .. pct(st(I.HALLOWED_AMP).takenBp) .. "% Holy damage taken",
        row(6, "Templar's Bulwark"),
        row(7, "Avenger's Shield") .. "opens the card; Hammer of Justice every "
          .. sec(hoj.cd * BP / (BP + node(7).mods[1].value)) .. " s",
        row(8, "Templar's Oath") .. "+" .. pct(node(8).mods[1].value) .. "% to the Bulwark's shield and to its "
          .. pct(burst.power) .. "%",
        row(9, "Blessed Ground") .. "Consecration within " .. n(consec.radius * (BP + node(9).mods[1].value) / BP)
          .. ", Light's Hammer's radius +" .. pct(node(9).mods[2].value) .. "%",
        row(10, "Holy Bastion") .. "+" .. pct(node(10).mods[1].value) .. "% Holy Shield damage",
        row(11, "Avenging Wrath"), row(12, "Twist of Light"),
        row(13, "Art of War") .. "a Holy Strike crit lets the next Hammer of Wrath within " .. sec(bf(I.ART_BUFF).duration)
          .. " s hit any enemy that stands; the tower takes " .. pct(node(13).mods[1].value) .. "% less from each hit",
        row(14, "Long Arm of the Law") .. "Judgement reaches " .. n(judge.range + node(14).mods[1].value),
        row(15, "Crusade") .. "Avenging Wrath lasts " .. sec(math.floor(aw.duration * (BP + node(15).mods[1].value) / BP) - aw.duration) .. " s longer",
        row(16, "Light's Hammer"),
        "comes with node 7, so the Protection branch keeps " .. WORD[5] .. " nodes",
        -- Balance: the suite's gate.
        "at most " .. n(T.randomGate(T.classFile("PALADIN").options)) .. " (`randomGate`)",
        -- The departures' numbers as built.
        "**Tower health** 1300, here " .. n(hp),
        "**Holy Shock** 250%, here " .. pct(shock.power) .. "%, and **Exorcism** 400%, here " .. pct(exo.power)
          .. "% (every " .. sec(exo.cd) .. " s)",
        "here " .. pct(ab(I.FURY_HIT).power) .. "% and " .. n(unit * fury.b / BP) .. " (" .. pct(fury.b) .. "% of U) on "
          .. pct(fury.chance) .. "% of the hits, and " .. pct(ab(I.JUDGE_FURY).power) .. "%",
        "the chance of a gain by " .. pct(sd) .. "% of the hits a pick",
        "here " .. pct(wtrig(I.W_COMMAND, 2).chance) .. "% and " .. pct(ab(I.JUDGE_COMMAND).power) .. "%",
        "-30% swing damage, here " .. pct(ward(I.W_CRUSADER).mods[2].value) .. "%",
        "here +" .. pct(mod(I.C_IMP_JUDGE)) .. "% speed per pick (" .. sec(judge.cd * BP / (BP + mod(I.C_IMP_JUDGE)))
          .. " s and " .. sec(judge.cd * BP / (BP + 2 * mod(I.C_IMP_JUDGE))) .. " s)",
        "**Vengeance** lasts " .. sec(bf(I.VENGEANCE_BUFF).duration) .. " s",
        -- Implementation defaults.
        "Exorcism every " .. sec(exo.cd) .. " s; Hammer of the Righteous every " .. sec(hotr.cd) .. " s, its splash "
          .. n(hotr.splash) .. "; Avenger's Shield every " .. sec(as.cd) .. " s, " .. n(as.jumps) .. " targets; Divine Storm"
          .. " every " .. sec(ds.cd) .. " s within " .. n(ds.radius) .. "; Holy Shield every " .. sec(hs.cd)
          .. " s once an enemy stands within " .. n(hs.crowdRadius) .. "; Divine Favor every " .. sec(ab(I.FAVOR).cd)
          .. " s; Light's Hammer within " .. n(lh.range) .. "; the Wisdom, Crusader and Justice judgements "
          .. pct(ab(I.JUDGE_WISDOM).power) .. "%",
        -- Simplifications.
        "**Hammer of Justice** stuns any casting enemy, an elite too, for " .. sec(hoj.stunTicks) .. " s",
        "**Holy Wrath** hits and stuns every enemy for " .. sec(wrath.stunTicks) .. " s",
        "damage cards and Templar's Oath scale the " .. pct(burst.power) .. "% of Holy Strike",
        "**Holy Bastion**: +" .. pct(node(10).mods[1].value) .. "% Holy Shield damage",
        "**Blessed Ground**: Consecration within " .. n(consec.radius * (BP + node(9).mods[1].value) / BP)
          .. " and Light's Hammer " .. pct(node(9).mods[2].value) .. "% wider",
        "**Reckoning** releases " .. n(D.TRIGGER_DEPTH) .. " stored swings per Holy Strike hit (the trigger depth)",
        "a second pulse on the " .. n(first.cap) .. " nearest every " .. sec(first.cd) .. " s",
        "**Righteous Fury** takes the " .. n(rfm.cap) .. " unjudged enemies nearest the judged one",
        "is the burst's cap of the " .. n(glim.cap) .. " nearest Glimmered ones; Glimmers last "
          .. sec(st(I.GLIMMER).duration) .. " s",
        "on a boss: the " .. pct(burst.power) .. "% of Holy Strike deals " .. pct(D.BOSS_ULT_SHARE)
          .. "%, as every ultimate's hit",
        -- Departures, the numbers as built.
        "**Holy Shock** every " .. sec(shock.cd) .. " s, the design's number",
        "The shield's cap (" .. pct(shieldBp) .. "% of the tower's health) holds",
        "**Swift Judgement** every fifth swing, here every " .. ({ "swing", "second", "third", "fourth" })[ctr(I.SWIFT).cap],
        "Blessed Ground (node 9) stays the " .. ({ "Holy", "Protection", "Retribution" })[node(9).branch] .. " branch's",
        "**Hammer of the Righteous** within " .. n(hotr.range) .. ", its splash " .. n(hotr.splash),
        "**Avenger's Shield** bounces within " .. n(as.jumpRange),
        "**Holy Shield** is the 1.x spell: +" .. pct(hsb.mods[1].value) .. "% block chance for " .. sec(hsb.duration)
          .. " s or " .. n(hsb.charges) .. " blocks, each block striking the attacker for " .. pct(ab(I.HS_HIT).power) .. "%",
        "Its spells reach " .. n(shock.range) .. ", but beyond 28",
        "**Twin Vigil** marks within " .. n(ab(I.TWIN_VIGIL).range) .. " and **Glimmer of Light** bursts within "
          .. n(glim.radius),
      }
      -- Statuses on one enemy: the Paladin's statuses, those that share
      -- the Vigil mark counted once, against the status entries an enemy
      -- holds.
      local kinds, kindN = {}, 0
      for _, s in ipairs(c.statuses) do
        local key = (s.mark and s.mark > 0) and ("mark " .. s.mark) or ("id " .. s.id)
        if not kinds[key] then kinds[key], kindN = true, kindN + 1 end
      end
      eq(st(I.VIGIL_MARK).mark, find(c.statuses, 2401).mark, "Twin Vigil's mark is Light's Vigil's")
      phrases[#phrases + 1] = WORD[kindN] .. " of the " .. WORD[World.STATUS_SLOTS] .. " status entries an enemy holds"
      eq(ab(I.JUDGE_CRUSADER).power, ab(I.JUDGE_WISDOM).power, "the Crusader's judgement as the Wisdom one")
      eq(ab(I.JUDGE_JUSTICE).power, ab(I.JUDGE_WISDOM).power, "and Justice's")
      eq(node(8).mods[2].value, node(8).mods[1].value, "Templar's Oath: shield and burst alike")
      eq(card(I.C_PURIFYING).mods[1].value, BP, "Purifying Power: twice as fast")
      eq(card(I.C_ARBITER).mods[2].value, BP, "Sacred Arbiter: twice as long")
      eq(ab(I.JUDGE_COMMAND).vsBp, BP, "Judgement of Command: double on a stunned enemy")
      -- What names a rule of the class's tests or of the roster, not a
      -- number of the class's data.
      local RULES = { "1.x", "the mail towers (40 to 50)", "at least 1 health a hit", "beyond 28", "Beyond 28",
        "28 or less", "under 12% of all", "under 5% of all", "power 0", "three runs", "a third of the time",
        "it is a weapon strike, so its hits land within 28", "so a throw at the ring stays within 28" }
      -- The design's own numbers, which the page quotes where the data
      -- departs from them or simplifies them.
      local DESIGN = { "Light's Vigil on the 3 strongest survivors", "not 6 charges", "\"first 4 enemies take double\"",
        "\"3 Glimmered enemies\"", "Reflected Light, 15% of each hit taken", "**Tower health** 1300",
        "**Holy Shock** 250%", "**Exorcism** 400%",
        "**Seal of Fury** adds 30% Holy and 15% of U to its shield on every hit, with a 300% judgement",
        "raises the Fury shield's size by 50% a pick", "**Seal of Command** on 25% of hits with a 400% judgement",
        "**Seal of the Crusader** -30% swing damage", "**Improved Judgement** -1 s per pick",
        "The design deals the 150% to the next 4 melee attackers" }
      -- The measures a departure quotes for its choice, outside Balance.
      local MEASURED = {
        "on i = 20001-20120, every run under the murlocs and the Scourge, with a value table learned under that pair",
        "(`tools/gate.lua log paladin 21001 1920 <dir> pair=1`, then `tools/gate.lua learn <table> 21001 22920"
          .. " <dir>/runs/PALADIN-random-*.log`; played with `tools/gate.lua play paladin valueS<k> 20001 120 <outdir>"
          .. " table=<table> pair=1`, read with `tools/gate.lua summary`)",
        "As built it reads 42.5% with Holy Shock, 20.0% with Seal of Fury and 39.2% with Seal of Command",
        "At 1300 the three starters win 2.5%, 2.5% and 5.8%",
        "At 8 s Holy Shock's runs win 31.7%, against 42.5% at 5 s",
        "With 250% and 400% every 15 s Holy Shock's runs win 12.5%; with Holy Shock 450% alone 26.7%; with both 42.5%",
        "at the design's numbers Seal of Fury's runs win 75.8%, against 20.0% as built",
        "Seal of Command's runs win 10.8%, and the Retribution build's boss-alone margins read 3.62 and 3.43 (4.70 and"
          .. " 4.53 as built)" }
      local covered = {}
      local function cover(p)
        local at = 1
        while true do
          local i, j = page:find(p, at, true)
          if not i then return i ~= nil end
          for k = i, j do covered[k] = true end
          at = j + 1
        end
      end
      for _, p in ipairs(phrases) do
        check(page:find(p, 1, true), "paladin.md says: " .. p)
        cover(p)
      end
      for _, p in ipairs(RULES) do cover(p) end
      for _, list in ipairs({ DESIGN, MEASURED }) do
        for _, p in ipairs(list) do
          check(page:find(p, 1, true), "paladin.md quotes: " .. p)
          cover(p)
        end
      end
      -- Every number of the page stands in a phrase above, but for the
      -- measured rates of the Balance section.
      local balance = assert(page:find("## Balance", 1, true), "## Balance")
      -- The next level-2 heading: its subsections (### ) stay inside.
      local after = assert(page:find(" ## ", balance + 1, true), "the section after Balance")
      local sections = { { 1, balance }, { after, #page } }
      local loose = {}
      for _, sct in ipairs(sections) do
        local at = sct[1]
        while true do
          local i, j = page:find("%d+", at)
          if not i or i > sct[2] then break end
          local _, k = page:find("^%.%d+", j + 1)
          j = k or j
          local ok = true
          for k = i, j do
            if not covered[k] then ok = false end
          end
          if not ok then loose[#loose + 1] = page:sub(math.max(1, i - 30), j + 10) end
          at = j + 1
        end
      end
      check(#loose == 0, "numbers no test reads from the data:\n" .. table.concat(loose, "\n"))
      local classes = assert(io.open(T.root .. "/docs/classes.md", "r"))
      local overview = classes:read("*a")
      classes:close()
      check(overview:find("| Paladin | plate | " .. n(hp) .. " / " .. n(c.tower.armor) .. " |", 1, true),
        "docs/classes.md: the Paladin's health and Armor")
    end },

    -- A node's face is the tree tooltip's text, which wraps; every other
    -- string here shows on one line.
    { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
      local MAX = 36
      local keys, L = T.localeKeys()
      local spec = Sim.compile(ns.Content.sets.PALADIN)
      local own, long, checked = {}, {}, 0
      local function fits(key, text)
        checked = checked + 1
        if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
      end
      for key, v in pairs(keys) do
        if v.file == "Locales/enUS_Paladin.lua" then
          local id = tonumber(key:match("^CARD_(%d+)") or "")
          if id then own[id] = true end
          if id or key:match("^NODE_PALADIN_%d+$") or key:match("^ABILITY_PALADIN_") or key:match("^BRANCH_PALADIN_")
            or key == "PLACE_PALADIN" or key == "CLASS_PALADIN" then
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
        end
      end
      table.sort(long)
      check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
      for _, key in ipairs({ "CARD_26573_FACE", "CARD_1311649_NOTE", "CARD_21082_NOTE", "ABILITY_PALADIN_2001" }) do
        check(keys[key] and keys[key].file == "Locales/enUS_Paladin.lua", key .. " is checked")
      end
      check(checked >= 90, "strings checked: " .. checked)
    end },

    { "each family's feel gate: the melee role, its crowd limits set under its measure", function()
      local gates = T.Feel.gates(T.classOptions.PALADIN)
      eq(#gates, 3, "a gate per family")
      local want = { { 18, 30 }, { 16, 22 }, { 18, 26 } }
      for _, g in ipairs(gates) do
        eq(g.role, "melee", "family " .. g.family .. ": melee")
        eq(g.limits.aliveMean, want[g.family][1], "family " .. g.family .. ": the alive mean")
        eq(g.limits.crowdTicks, want[g.family][2], "family " .. g.family .. ": the crowd ticks")
        eq(g.limits.nearDamage, T.Feel.GATES.melee.nearDamage, "family " .. g.family .. ": the role's near damage")
        eq(g.limits.nearDeaths, T.Feel.GATES.melee.nearDeaths, "family " .. g.family .. ": the role's near deaths")
        eq(g.limits.aliveMax, T.Feel.GATES.melee.aliveMax, "family " .. g.family .. ": the role's alive max")
        eq(g.limits.farDeaths, nil, "family " .. g.family .. ": no far-death limit")
      end
    end },

    { "the slow class tests state their cost to the shards", function()
      local found = 0
      for _, t in ipairs(T.tests) do
        if t.class == "PALADIN" and (t.name:find("always-Skip run loses on waves 8-14 and a random one", 1, true)
          or t.name:find("beyond 28 every family acts only", 1, true)) then
          found = found + 1
          check((t.cost or T.DEFAULT_COST) >= 3, t.name .. " states a cost of " .. tostring(t.cost))
        end
      end
      eq(found, 2, "both found")
    end },
  },
}
