-- The Rogue's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/rogue.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Abil, Buff, Effect = Sim.World, Sim.Abil, Sim.Buff, Sim.Effect
local eq, check, own = T.eq, T.check, T.own

local SUB, BP = World.SUB, D.BP

-- Ids the tests read, from Content/Rogue.lua.
local SINISTER, EVISCERATE, KICK, DISTRACT, DISTRACT_PULSE = 4001, 4003, 4004, 4005, 4006
local ULT_VENOM, ULT_SPREE, ULT_DANCE, VENOM_FIELD, SPREE_HIT, DANCE_HIT = 4008, 4009, 4010, 4011, 4012, 4013
local DEADLY_APPLY, INSTANT_HIT, CRIPPLE_APPLY, NUMB_APPLY, OCCULT_APPLY = 4020, 4021, 4022, 4023, 4024
local MUTILATE, FAN, ENVENOM, GARROTE, COLD_BLOOD_CAST, KIDNEY = 4025, 4026, 4027, 4028, 4029, 4030
local BLADE_FLURRY, SND, RIPOSTE_HIT, BTE, EXPOSE, CHEAP_SHOT = 4040, 4041, 4042, 4043, 4044, 4045
local KICK_LOCK, ADRENALINE, GOUGE = 4046, 4047, 4048
local AMBUSH, BACKSTAB, HEMO, SHURIKEN, VANISH, RUPTURE, SAP = 4060, 4061, 4062, 4063, 4064, 4065, 4066
local DEADLY, OCCULT, CRIPPLED, NUMBED, GARROTE_DOT, RUPTURE_DOT = 4401, 4402, 4403, 4404, 4405, 4406
local HEMO_ST, EXPOSE_ST, DISTRACTED, SPREE_MARK, SAPPED = 4407, 4408, 4409, 4410, 4411
local STEALTH, COLD_BLOOD, ENVENOM_BUFF, VENOM_BUFF, SND_BUFF = 4451, 4452, 4453, 4454, 4455
local BF_BUFF, WE_BUFF, AR_BUFF, SPREE_BUFF, DANCE_BUFF = 4456, 4457, 4458, 4459, 4460
local COMBO = 4501
local W_DECOY, W_ENVENOM, W_DEADLY, W_INSTANT, W_CRIPPLING, W_NUMBING, W_OCCULT = 4601, 4604, 4610, 4611, 4612,
  4613, 4614
local W_SND, W_GARROTE, W_CHEAP, W_AMBUSH = 4602, 4620, 4621, 4622
-- Class-local tags: the poisons.
local POISON = 16384
-- Cards.
local C_DEADLY, C_INSTANT, C_CRIPPLING, C_NUMBING, C_OCCULT = 2835, 8681, 3420, 5763, 458822
local C_MUTILATE, C_FAN, C_ENVENOM, C_GARROTE, C_COLD_BLOOD, C_SEAL_FATE = 1310707, 409240, 32645, 703, 14177, 14186
local C_FLURRY, C_SND, C_RIPOSTE, C_BTE, C_EXPOSE, C_CHEAP, C_GOUGE = 13877, 5171, 14251, 400009, 8647, 1833, 1776
local C_IMP_KICK, C_PRECISION, C_FLAWLESS, C_RELENTLESS, C_ADRENALINE = 13754, 13705, 1310711, 14179, 13750
local C_AMBUSH, C_BACKSTAB, C_HEMO, C_SHURIKEN, C_VANISH, C_RUPTURE, C_SAP = 8676, 53, 16511, 399986, 1856, 1943, 6770
local C_PREMEDITATION, C_CUTTHROAT, C_PREPARATION, C_THOUSAND_CUTS = 14183, 462708, 14185, 1310721
local C_INITIATIVE, C_RUTHLESSNESS, C_KIDNEY = 13976, 14156, 408
-- Roster enemies, by index: a forager (melee, a hit every 8 s), a
-- spear-throwing hunter, a healer that casts only on someone hurt, a
-- zombie (a hit every 1 s), a banshee (a bolt from 50), Rattlegore (an
-- elite, Armor 100) and Aku'mai (an end boss).
local SWARMER, HUNTER, HEALER, ZOMBIE, CASTER, ELITE, BOSS = 1, 3, 4, 7, 9, 13, 17

-- The Rogue on a tower that does not fall, with mods for the tower and
-- one swarmer due at tick at plus 90000 (no wave starts before at).
local function set(at, mods)
  local c = T.deepCopy(ns.Content.sets.ROGUE)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.tower.hp = 2000000
  c.tower.mods = mods
  c.waves = { { at = at, groups = { { enemy = c.enemies[SWARMER].kind, count = 1, every = 1, delay = 90000 } } } }
  return c
end
local NO_CRIT = { stat = D.M_CRIT, value = -10000 }
-- No crit and no wave: no Stealth unless a test gives it.
ns.Content.sets.ROGUE_AIM = set(100000, { NO_CRIT })
-- Wave 1 at once, so Stealth at once, and the base crit chance.
ns.Content.sets.ROGUE_WAVE = set(0, nil)
-- Every weapon hit procs its poisons.
ns.Content.sets.ROGUE_POISON = set(100000, { NO_CRIT, { stat = D.M_CHANCE, tag = POISON, value = 10000 } })
-- Every melee hit on the tower is dodged.
ns.Content.sets.ROGUE_DODGE = set(100000, { NO_CRIT, { stat = D.M_DODGE, value = 10000 } })
-- Every hit a sure crit.
ns.Content.sets.ROGUE_SURE = set(100000, { { stat = D.M_CRIT, value = 10000 } })
-- The base crit chance and no wave.
ns.Content.sets.ROGUE_BASE = set(100000, nil)
-- The Rogue as it plays, with the most range and radius a run can own
-- from the start: the shared card 15366's modifiers at its most picks,
-- on the tower, and the card out of the draft, so that no pick adds range
-- on top.
do
  local c = T.deepCopy(ns.Content.sets.ROGUE)
  local cards = {}
  for _, card in ipairs(c.cards) do
    if card.id == 15366 then
      for _, m in ipairs(card.mods) do
        c.tower.mods[#c.tower.mods + 1] = { stat = m.stat, value = m.value * card.maxPicks }
      end
    else
      cards[#cards + 1] = card
    end
  end
  assert(#cards == #c.cards - 1, "ROGUE_REACH: card 15366 in the Rogue's set")
  c.cards = cards
  ns.Content.sets.ROGUE_REACH = c
end

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids) do n = n + 2 ^ (id - 1) end
  return n
end

-- A run of set (ROGUE_AIM by default) with cards owned in order; the first
-- is the starter (Ambush when none is given).
local function run(cards, class, nodes, ult)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class or "ROGUE_AIM", nodes = bits(nodes or {}),
    ult = ult or 0 })
  cards = cards or {}
  if #cards == 0 or w.spec.cards[w.spec.cardIndex[cards[1]]].starter == 0 then own(w, C_AMBUSH) end
  for _, id in ipairs(cards) do own(w, id) end
  -- Fan of Knives waits unless a test fires it by hand or frees it: the
  -- tests count the strikes they stage.
  local fan = w.spec.abilityIndex[FAN]
  for r = 1, w.abl.n do
    if w.abl.spec[r] == fan then w.abl.acc[r] = 100000000 end
  end
  return w
end

-- Parks a still enemy of shared enemy e at dist arena units from the
-- tower, at angle a (0 by default), with health hp (1000000 by default).
local function park(w, e, dist, a, hp)
  local s = World.spawnEnemy(w, e, a or 0, dist * SUB)
  local ent = w.ent
  ent.speed[s] = 0
  ent.hp[s], ent.maxHp[s] = hp or 1000000, hp or 1000000
  w.grid.stale = true
  return s
end

-- Whether row r stands: its owner (the tower, a slot's ward) lives. A
-- replaced ward's rows leave at the next step.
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
local function combo(w) return w.ctr.value[w.spec.counterIndex[COMBO]] end
local function setCombo(w, v) w.ctr.value[w.spec.counterIndex[COMBO]] = v end
local function up(w, id) return Buff.up(w, w.spec.buffIndex[id]) end
local function left(w, id) return Buff.left(w, w.spec.buffIndex[id]) end
local function give(w, id) Buff.apply(w, w.spec.buffIndex[id]) end
-- Sets buff id, which is up, to end t ticks from now.
local function setLeft(w, id, t)
  local buf = w.buf
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 and buf.spec[r] == w.spec.buffIndex[id] then buf.endAt[r] = w.tick + t end
  end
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

local function putStatus(w, s, id, ticks)
  Effect.applyStatus(w, s, w.spec.statusIndex[id], 0, ticks or 200)
end

-- Fires the row of ability id by hand, at slot tgt (0: its selector).
-- Returns whether it fired, its first target, and the hits that followed
-- (its own and its triggers'): by enemy slot, their damage; then their
-- count, their total and the crits.
local function fire(w, id, tgt)
  Sim.drainEvents(w, function() end)
  local fired, first = Abil.fireAt(w, rowOf(w, id), tgt or 0, BP, 0, 0)
  local byId, n, dmg, crit = {}, 0, 0, 0
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" and b ~= tower then
      byId[b] = (byId[b] or 0) + math.floor(v / 2)
      n, dmg, crit = n + 1, dmg + math.floor(v / 2), crit + v % 2
    end
  end)
  local on = {}
  for s = 1, w.ent.count do
    if w.ent.team[s] == World.TEAM_ENEMY and byId[w.ent.id[s]] then on[s] = byId[w.ent.id[s]] end
  end
  return fired, first, on, n, dmg, crit
end

-- Steps w ticks times (each(w) before every step, when given) and counts
-- by ability id: firings (shots and areas), hits, damage and crits, the
-- hits by enemy id (key "on"), the first hit's crit ("firstCrit"), the
-- top hit ("top"), and by buff id the buffs started ("buffs").
-- Hits before any firing in a step are status ticks, under "tick".
local function watch(w, ticks, each)
  local n = { fired = {}, hits = {}, dmg = {}, crit = {}, on = {}, top = {}, firstCrit = {}, buffs = {} }
  local tower = w.ent.id[w.towerSlot]
  for _ = 1, ticks do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    if each then each(w) end
    Sim.step(w)
    local last = "tick"
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local id
      if kind == "shot" then id = v end
      if kind == "area" then id = b end
      if kind == "buff" and b == 1 then n.buffs[a] = (n.buffs[a] or 0) + 1 end
      if id then
        last = id
        n.fired[id] = (n.fired[id] or 0) + 1
      elseif kind == "hit" and b ~= tower then
        local d = math.floor(v / 2)
        n.hits[last] = (n.hits[last] or 0) + 1
        n.dmg[last] = (n.dmg[last] or 0) + d
        n.crit[last] = (n.crit[last] or 0) + v % 2
        if n.firstCrit[last] == nil then n.firstCrit[last] = v % 2 end
        if d > (n.top[last] or 0) then n.top[last] = d end
        n.on[last] = n.on[last] or {}
        n.on[last][b] = (n.on[last][b] or 0) + 1
      end
    end)
  end
  return n
end

-- Steps w one tick at a time until ability id has fired, at most limit
-- ticks; returns the counts of that last step, and the ticks taken.
local function stepUntil(w, id, limit)
  for t = 1, limit or 400 do
    local n = watch(w, 1)
    if (n.fired[id] or 0) > 0 then return n, t end
  end
  return nil, limit or 400
end

-- The ids the face test reads, in one table.
local I = {
  ADRENALINE = ADRENALINE, AMBUSH = AMBUSH, AR_BUFF = AR_BUFF, BACKSTAB = BACKSTAB, BF_BUFF = BF_BUFF, BTE = BTE,
  BLADE_FLURRY = BLADE_FLURRY,
  CHEAP_SHOT = CHEAP_SHOT, COLD_BLOOD_CAST = COLD_BLOOD_CAST, CRIPPLED = CRIPPLED, CRIPPLE_APPLY = CRIPPLE_APPLY,
  C_CUTTHROAT = C_CUTTHROAT, C_ENVENOM = C_ENVENOM, C_FAN = C_FAN, C_FLAWLESS = C_FLAWLESS, C_GOUGE = C_GOUGE,
  C_IMP_KICK = C_IMP_KICK, C_INITIATIVE = C_INITIATIVE, C_MUTILATE = C_MUTILATE, C_PRECISION = C_PRECISION,
  C_PREMEDITATION = C_PREMEDITATION, C_RELENTLESS = C_RELENTLESS, C_RIPOSTE = C_RIPOSTE,
  C_RUTHLESSNESS = C_RUTHLESSNESS, C_SEAL_FATE = C_SEAL_FATE, C_SHURIKEN = C_SHURIKEN,
  C_THOUSAND_CUTS = C_THOUSAND_CUTS, DANCE_BUFF = DANCE_BUFF, DANCE_HIT = DANCE_HIT, DEADLY = DEADLY,
  DISTRACT = DISTRACT, DISTRACT_PULSE = DISTRACT_PULSE, ENVENOM = ENVENOM, ENVENOM_BUFF = ENVENOM_BUFF,
  EXPOSE_ST = EXPOSE_ST, FAN = FAN, GARROTE = GARROTE, GARROTE_DOT = GARROTE_DOT, GOUGE = GOUGE, HEMO = HEMO,
  HEMO_ST = HEMO_ST, INSTANT_HIT = INSTANT_HIT, KICK = KICK, KICK_LOCK = KICK_LOCK, KIDNEY = KIDNEY,
  MUTILATE = MUTILATE, NUMBED = NUMBED, OCCULT = OCCULT, RIPOSTE_HIT = RIPOSTE_HIT, RUPTURE_DOT = RUPTURE_DOT,
  SAP = SAP, SHURIKEN = SHURIKEN, SINISTER = SINISTER, SND_BUFF = SND_BUFF, SPREE_BUFF = SPREE_BUFF,
  SPREE_HIT = SPREE_HIT, VANISH = VANISH, VENOM_BUFF = VENOM_BUFF, VENOM_FIELD = VENOM_FIELD,
  WE_BUFF = WE_BUFF, W_CHEAP = W_CHEAP, W_CRIPPLING = W_CRIPPLING, W_DEADLY = W_DEADLY, W_DECOY = W_DECOY,
  W_GARROTE = W_GARROTE, W_INSTANT = W_INSTANT, W_NUMBING = W_NUMBING, W_OCCULT = W_OCCULT, W_AMBUSH = W_AMBUSH,
  C_PREPARATION = C_PREPARATION, RUPTURE = RUPTURE,
  COLD_BLOOD = COLD_BLOOD, COMBO = COMBO, C_BACKSTAB = C_BACKSTAB, C_HEMO = C_HEMO, DISTRACTED = DISTRACTED,
  EVISCERATE = EVISCERATE, SND = SND, STEALTH = STEALTH,
}

local U = 40
-- What a hit of power bp deals at rank 1 against no Armor, before any
-- modifier.
local function hit(power) return math.floor(U * power / BP) end

local function find(list, id)
  for _, e in ipairs(list) do
    if e.id == id then return e end
  end
  error("no entry " .. id)
end

return {
  options = {
    -- The boss arrives at 2100: from then on the enemies on the board live
    -- through the rest of the run.
    step = function(w)
      if w.tick == 2101 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- The Finisher slot's six cards in turn every 450 ticks.
    rotate = 450,
    ticks = 3000,
    -- Riposte answers hits on the tower (retaliation); Deflection keeps it
    -- standing (defence).
    support = { C_RIPOSTE, 13713 },
    families = { "assassination", "combat", "subtlety" },
    -- All three families fight at the ring: Fan of Knives clears it every
    -- 2 s from the kit, so the board holds fewer enemies than the melee
    -- role's mean of 25: the alive mean limit sits at 18. 3 or more stand
    -- within 28 on more than half the ticks, so the crowd share keeps the
    -- role's limit of 40%. What shows the fight is at the ring is where
    -- the enemies die: nearly every ordinary death falls within 28.
    feel = {
      [1] = { role = "melee", aliveMean = 18 },
      [2] = { role = "melee", aliveMean = 18 },
      [3] = { role = "melee", aliveMean = 18 },
    },
    untouched = {
      ["status:4410"] = "only Killing Spree's strikes put it, and the tough runs have no tree",
    },
  },
  tests = {
    { "the kit, and a slot per kind of card: a finisher, a poison per hand, an opener", function()
      local w = Sim.newRun({ seed = 7, keystone = 1, class = "ROGUE" })
      eq(w.ent.maxHp[w.towerSlot], 2444, "leather health")
      eq(w.ent.armor[w.towerSlot], 30, "leather Armor")
      Sim.step(w)
      eq(w.cache.towerDodge, 500, "a rogue's 5% dodge")
      w = run({ C_DEADLY })
      for _, id in ipairs({ SINISTER, EVISCERATE, KICK, FAN }) do eq(rows(w, id), 1, "kit row " .. id) end
      for _, id in ipairs({ ENVENOM, GARROTE, CRIPPLE_APPLY, DISTRACT }) do eq(rows(w, id), 0, "no row " .. id) end
      eq(rows(w, DEADLY_APPLY), 1, "Deadly Poison in the main hand")
      own(w, C_INSTANT)
      eq(rows(w, INSTANT_HIT) + rows(w, DEADLY_APPLY), 2, "Instant Poison in the off hand, beside it")
      own(w, C_CRIPPLING)
      eq(rows(w, CRIPPLE_APPLY) + rows(w, DEADLY_APPLY), 2, "Crippling Poison and Deadly Poison")
      eq(rows(w, INSTANT_HIT), 0, "Crippling Poison takes the off hand")
      own(w, C_NUMBING)
      eq(rows(w, NUMB_APPLY) + rows(w, DEADLY_APPLY), 2, "Mind-numbing Poison and Deadly Poison")
      eq(rows(w, CRIPPLE_APPLY), 0, "Mind-numbing Poison takes the off hand")
      own(w, C_OCCULT)
      eq(rows(w, OCCULT_APPLY) + rows(w, NUMB_APPLY), 2, "Occult Poison and Mind-numbing Poison")
      eq(rows(w, DEADLY_APPLY), 0, "Occult Poison takes the main hand")
      own(w, C_ENVENOM)
      own(w, C_BTE)
      eq(rows(w, BTE) + rows(w, EVISCERATE), 2, "Between the Eyes beside Eviscerate")
      eq(rows(w, ENVENOM), 0, "Between the Eyes takes the Finisher slot")
      eq(rows(w, AMBUSH), 0, "the Opener slot starts empty")
      own(w, C_AMBUSH)
      eq(rows(w, AMBUSH), 1, "Ambush in the Opener slot")
      own(w, C_GARROTE)
      eq(rows(w, GARROTE) + rows(w, AMBUSH), 1, "Garrote takes the Opener slot")
    end },

    { "a wave starts in Stealth; the first melee strike from it crits, gives its point and ends it", function()
      local w = run({ C_FLURRY }, "ROGUE_WAVE")
      watch(w, 1)
      check(up(w, STEALTH), "Stealth at the wave's start")
      park(w, SWARMER, 40)
      local n = watch(w, 40)
      eq(next(n.fired), nil, "nothing at an enemy out of reach")
      check(up(w, STEALTH), "Stealth kept")
      eq(combo(w), 0, "no point")
      park(w, SWARMER, 10)
      n = stepUntil(w, SINISTER, 40)
      check(n ~= nil, "Sinister Strike fires")
      eq(n.firstCrit[SINISTER], 1, "the strike from Stealth crits")
      check(not up(w, STEALTH), "it ends Stealth")
      eq(combo(w), 1, "its point")
    end },

    { "Sinister Strike gives a point a hit; at five, Eviscerate spends them on the healthiest in reach", function()
      local w = run()
      local a = park(w, SWARMER, 10, 0, 100000)
      local b = park(w, SWARMER, 16, 8, 200000)
      local strikes, at = 0, 0
      for _ = 1, 200 do
        local n = watch(w, 1)
        strikes = strikes + (n.fired[SINISTER] or 0)
        if n.fired[SINISTER] then
          eq(n.top[SINISTER], hit(10000), "a strike's damage")
          check(n.on[SINISTER][w.ent.id[a]], "the strike takes the nearest")
        end
        if n.fired[EVISCERATE] then
          at = strikes
          eq(n.dmg[EVISCERATE], hit(60000), "Eviscerate at five points")
          eq(n.on[EVISCERATE][w.ent.id[b]], 1, "at the healthiest")
          break
        end
      end
      eq(at, 5, "Eviscerate on the fifth strike")
      eq(combo(w), 0, "every point spent")
    end },

    { "Flawless Execution: finishers fire at four points with five points' power, and more above", function()
      local w = run({ C_FLAWLESS })
      park(w, SWARMER, 10)
      setCombo(w, 3)
      check(not fire(w, EVISCERATE), "not at three points")
      setCombo(w, 4)
      local fired, _, _, _, dmg = fire(w, EVISCERATE)
      check(fired, "at four points")
      eq(dmg, hit(60000), "five points' power")
      setCombo(w, 5)
      fired, _, _, _, dmg = fire(w, EVISCERATE)
      eq(dmg, hit(70000), "one point above the cost")
      eq(combo(w), 0, "every point spent")
      -- The per-point parts of the others: Rupture 2 s, Between the Eyes'
      -- stun 1 s a point above the cost.
      own(w, C_RUPTURE)
      local elite = park(w, ELITE, 12, 8)
      setCombo(w, 5)
      check(fire(w, RUPTURE, elite), "Rupture")
      local _, bleed = statusOf(w, elite, RUPTURE_DOT)
      eq(bleed, 360, "18 s at five points")
      own(w, C_BTE)
      setCombo(w, 5)
      fire(w, BTE, elite)
      local stun = w.ent.stunUntil[elite] - w.tick
      check(stun >= 120 and stun <= 121, "a 6 s stun at five points: " .. stun)
    end },

    { "with nothing in reach the Rogue waits: no strike, no throw and no finisher at enemies walking in", function()
      -- Each starter with every card that acts at range or on its own: the
      -- thrown finisher, Shuriken Toss, the strikes, and Sap in the Opener
      -- slot (Ambush for Subtlety, its starter).
      local function armed(starter)
        local cards = { starter, C_BTE, C_SHURIKEN, C_GOUGE, C_MUTILATE, C_BACKSTAB, C_HEMO, C_VANISH }
        if starter ~= C_AMBUSH then cards[#cards + 1] = C_SAP end
        local w = run(cards)
        w.abl.acc[rowOf(w, FAN)] = 0
        return w
      end
      for _, s in ipairs({ C_DEADLY, C_FLURRY, C_AMBUSH }) do
        local w = armed(s)
        local far = {}
        for k = 0, 3 do
          local e = park(w, SWARMER, 30 + 6 * k, k * 64)
          w.ent.speed[e] = 1
          far[#far + 1] = w.ent.id[e]
        end
        far[#far + 1] = w.ent.id[park(w, SWARMER, 45, 32)]
        -- A healer walking in with no cast under way: no reason either.
        local healer = park(w, HEALER, 40, 160)
        w.ent.speed[healer] = 1
        far[#far + 1] = w.ent.id[healer]
        give(w, STEALTH)
        -- Five points before every step: a finisher could fire.
        local n = watch(w, 400, function(x) setCombo(x, 5) end)
        for _, id in ipairs(T.sortedKeysAny(n.fired)) do
          check(false, s .. ": " .. id .. " fired " .. n.fired[id] .. " times with no enemy in reach")
        end
        check(up(w, STEALTH), s .. ": Stealth kept")
        -- A swarmer steps into reach: the strike, and nothing at the ones
        -- still out.
        park(w, SWARMER, 14, 96)
        n = watch(w, 240)
        check((n.fired[SINISTER] or 0) >= 14, s .. ": Sinister Strike once an enemy stands in reach ("
          .. tostring(n.fired[SINISTER]) .. ")")
        for id, on in pairs(n.on) do
          for _, e in ipairs(far) do eq(on[e], nil, s .. ": " .. tostring(id) .. " hit an enemy out of reach") end
        end
      end
    end },

    { "Deadly Poison doses up to five, each 40% Nature a second, and Envenom cashes them in", function()
      local w = run({ C_DEADLY }, "ROGUE_POISON")
      local s = park(w, SWARMER, 10)
      local n = watch(w, 120)
      eq(statusOf(w, s, DEADLY), 5, "five doses at most")
      eq(n.top.tick, 5 * hit(4000), "a tick at five doses")
      w = run({ C_DEADLY, C_ENVENOM })
      local a, b = park(w, SWARMER, 12), park(w, SWARMER, 16, 8)
      for _ = 1, 2 do fire(w, DEADLY_APPLY, a) end
      for _ = 1, 4 do fire(w, DEADLY_APPLY, b) end
      setCombo(w, 5)
      local fired, first, on = fire(w, ENVENOM)
      check(fired, "Envenom fires")
      eq(first, b, "at the most-dosed")
      eq(on[b], math.floor(hit(60000) * (BP + 4 * 2500) / BP), "600% and 25% more per dose")
      eq(statusOf(w, b, DEADLY), 0, "its doses spent")
      eq(statusOf(w, a, DEADLY), 2, "the other keeps its own")
      eq(left(w, ENVENOM_BUFF), 120, "poisons proc more for 6 s")
      eq(combo(w), 0, "every point spent")
    end },

    { "Envenom needs a dosed enemy; Eviscerate takes the points otherwise", function()
      local w = run({ C_DEADLY, C_ENVENOM })
      park(w, SWARMER, 10)
      setCombo(w, 5)
      check(not fire(w, ENVENOM), "no dose, no Envenom")
      check(fire(w, EVISCERATE), "Eviscerate instead")
    end },

    { "the poisons' effects: Instant, Crippling, Mind-numbing and Occult", function()
      local w = run({ C_DEADLY, C_INSTANT }, "ROGUE_POISON")
      local s = park(w, SWARMER, 10)
      local n = stepUntil(w, SINISTER, 40)
      eq(n.fired[INSTANT_HIT], 1, "Instant Poison on the strike")
      eq(n.fired[DEADLY_APPLY], 1, "Deadly Poison beside it")
      eq(n.top[INSTANT_HIT], hit(15000), "150% Nature")
      own(w, C_CRIPPLING)
      n = stepUntil(w, SINISTER, 40)
      eq(n.fired[CRIPPLE_APPLY], 1, "Crippling Poison on the strike")
      eq(n.fired[INSTANT_HIT], nil, "in Instant Poison's place")
      local _, ticks = statusOf(w, s, CRIPPLED)
      check(ticks > 200, "Crippled")
      eq(w.ent.slowBp[s], 5000, "slowed by half")
      n = stepUntil(w, SINISTER, 40)
      eq(n.top[SINISTER], math.floor(hit(10000) * 11000 / BP), "10% more damage taken")
      w = run({ C_OCCULT, C_NUMBING }, "ROGUE_POISON")
      s = park(w, CASTER, 10)
      stepUntil(w, SINISTER, 40)
      local doses, occultLeft = statusOf(w, s, OCCULT)
      eq(doses, 1, "a dose of Occult Poison")
      check(occultLeft > 230 and occultLeft <= 240, "Occult Poison for 12 s: " .. occultLeft)
      local numbed, numbLeft = statusOf(w, s, NUMBED)
      eq(numbed, 1, "Mind-numbing")
      check(numbLeft > 230 and numbLeft <= 240, "Mind-numbed for 12 s: " .. numbLeft)
    end },

    { "Kick: the casting enemy within 60, its cast stopped and none for 5 s; Improved Kick for 7 s", function()
      for _, case in ipairs({ { cards = {}, lock = 100 }, { cards = { C_IMP_KICK }, lock = 140 } }) do
        local w = run(case.cards)
        local s = park(w, CASTER, 50)
        check(not fire(w, KICK), "no cast, no Kick")
        w.ent.castEnd[s] = w.tick + 30
        local fired, first, on = fire(w, KICK)
        check(fired and first == s, "Kick at the caster")
        eq(on[s], hit(2500), "25%")
        eq(w.ent.castEnd[s], 0, "the cast stopped")
        local lock = w.ent.lockUntil[s] - w.tick
        check(lock >= case.lock and lock <= case.lock + 1, ("locked %d ticks, %d expected"):format(lock, case.lock))
      end
    end },

    { "Riposte: a dodged melee hit answers with 200% and a disarm, every 2 s at most", function()
      local w = run({ C_RIPOSTE }, "ROGUE_DODGE")
      for i = 1, 6 do w.ent.armor[park(w, ELITE, 12, i * 6, 1000000)] = 0 end
      local n = watch(w, 120)
      local ripostes = n.fired[RIPOSTE_HIT] or 0
      check(ripostes >= 2 and ripostes <= 3, "six attackers, Ripostes in 6 s: " .. ripostes)
      eq(n.top[RIPOSTE_HIT], hit(20000), "200%")
      eq(rows(w, RIPOSTE_HIT), 1, "its row")
    end },

    { "Blade Flurry: once two enemies stand within 20, 15 s of faster swings that hit one more", function()
      local w = run({ C_FLURRY })
      park(w, SWARMER, 10)
      watch(w, 40)
      check(not up(w, BF_BUFF), "not for one enemy")
      park(w, SWARMER, 12, 2)
      local n = stepUntil(w, BLADE_FLURRY, 40)
      check(n ~= nil, "it casts")
      eq(left(w, BF_BUFF) + 1, find(ns.Content.sets.ROGUE.buffs, BF_BUFF).duration, "15 s, from the step before")
      n = stepUntil(w, SINISTER, 40)
      eq(n.hits[SINISTER], 2, "a strike hits two")
    end },

    { "finishers of the slot: Slice and Dice, Between the Eyes, Expose Armor, Rupture", function()
      local w = run({ C_SND })
      park(w, SWARMER, 10)
      setCombo(w, 5)
      check(fire(w, SND), "Slice and Dice while down")
      eq(left(w, SND_BUFF), find(ns.Content.sets.ROGUE.buffs, SND_BUFF).duration, "21 s")
      setCombo(w, 5)
      check(not fire(w, SND), "not while it holds")
      setLeft(w, SND_BUFF, 61)
      check(not fire(w, SND), "not with more than 3 s left")
      setLeft(w, SND_BUFF, 60)
      check(fire(w, SND), "again in its last 3 s")
      w = run({ C_BTE })
      park(w, SWARMER, 10)
      park(w, SWARMER, 50, 8)
      setCombo(w, 5)
      check(not fire(w, BTE), "no caster mid-cast and no elite: no Between the Eyes")
      check(fire(w, EVISCERATE), "Eviscerate takes the points")
      local far = park(w, ELITE, 50, 16)
      w.ent.armor[far] = 0
      setCombo(w, 5)
      local fired, first, on = fire(w, BTE)
      check(fired and first == far, "Between the Eyes at the elite out of reach")
      eq(on[far], hit(100000), "1000%")
      local stun = w.ent.stunUntil[far] - w.tick
      check(stun >= 100 and stun <= 101, "a 5 s stun: " .. stun)
      local caster = park(w, CASTER, 58, 24)
      w.ent.castEnd[caster] = w.tick + 30
      setCombo(w, 5)
      _, first = fire(w, BTE)
      eq(first, caster, "a caster mid-cast first")
      w = run({ C_BTE })
      park(w, ELITE, 64)
      setCombo(w, 5)
      check(not fire(w, BTE), "no elite within 60, no Between the Eyes")
      w = run({ C_EXPOSE })
      park(w, SWARMER, 10)
      local elite = park(w, ELITE, 14, 8)
      setCombo(w, 5)
      _, first = fire(w, EXPOSE)
      eq(first, elite, "Expose Armor at the elite")
      local _, ticks = statusOf(w, elite, EXPOSE_ST)
      eq(ticks, 600, "for 30 s")
      setCombo(w, 5)
      check(not fire(w, EXPOSE), "never twice")
      w = run({ C_RUPTURE })
      park(w, SWARMER, 10, 0, 9000000)
      setCombo(w, 5)
      check(not fire(w, RUPTURE), "never a lesser enemy")
      local small, big = park(w, ELITE, 12, 4, 100000), park(w, ELITE, 14, 8, 200000)
      w.ent.armor[big] = 0
      _, first = fire(w, RUPTURE)
      eq(first, big, "Rupture at the healthiest elite")
      local _, rt = statusOf(w, big, RUPTURE_DOT)
      eq(rt, 320, "for 16 s")
      local n = watch(w, 21)
      eq(n.top.tick, hit(4000), "40% a second")
      setCombo(w, 5)
      _, first = fire(w, RUPTURE)
      eq(first, small, "then the one without it")
      setCombo(w, 5)
      check(not fire(w, RUPTURE), "none left without it")
    end },

    { "openers need Stealth: Garrote, Cheap Shot, Ambush, Sap", function()
      local w = run({ C_GARROTE })
      park(w, SWARMER, 10)
      local caster = park(w, CASTER, 16, 8)
      check(not fire(w, GARROTE), "no Stealth, no opener")
      give(w, STEALTH)
      w.ent.castEnd[caster] = w.tick + 30
      local fired, first = fire(w, GARROTE)
      check(fired and first == caster, "Garrote at the caster mid-cast")
      local lock = w.ent.lockUntil[caster] - w.tick
      check(lock >= 60 and lock <= 61, "a 3 s silence: " .. lock)
      local _, bleed = statusOf(w, caster, GARROTE_DOT)
      eq(bleed, 360, "bleeding 18 s")
      eq(combo(w), 1, "a point")
      check(not up(w, STEALTH), "Stealth spent")

      w = run({ C_CHEAP })
      local s = park(w, SWARMER, 10)
      give(w, STEALTH)
      fire(w, CHEAP_SHOT)
      local stun = w.ent.stunUntil[s] - w.tick
      check(stun >= 80 and stun <= 81, "a 4 s stun: " .. stun)
      eq(combo(w), 2, "two points")

      w = run({ C_AMBUSH })
      park(w, SWARMER, 10, 0, 100000)
      park(w, SWARMER, 40, 16, 400000)
      local big = park(w, SWARMER, 18, 8, 200000)
      give(w, STEALTH)
      local _, at, on = fire(w, AMBUSH)
      eq(at, big, "Ambush at the healthiest in reach")
      eq(on[big], hit(50000), "500%")
      eq(combo(w), 1, "a point")

      w = run({ C_SAP })
      park(w, SWARMER, 10, 0, 300000)
      give(w, STEALTH)
      check(not fire(w, SAP), "no Sap at a plain enemy")
      local a = park(w, ELITE, 40, 16, 100000)
      local b = park(w, ELITE, 30, 8, 200000)
      putStatus(w, b, CRIPPLED)
      _, at = fire(w, SAP)
      eq(at, a, "Sap at an elite without poison")
      local sap = w.ent.stunUntil[a] - w.tick
      check(sap >= 500 and sap <= 501, "a 25 s stun: " .. sap)
      check(up(w, STEALTH), "Sap keeps Stealth")
      park(w, ELITE, 50, 20, 150000)
      check(not fire(w, SAP), "one Sap at a time, another elite free")
      fire(w, SINISTER, a)
      eq(w.ent.stunUntil[a] <= w.tick + 1, true, "a hit frees it")
    end },

    { "Subtlety's strikes: Backstab, Hemorrhage, Shuriken Toss, Vanish", function()
      local w = run({ C_BACKSTAB })
      local a = park(w, SWARMER, 10)
      local held = park(w, SWARMER, 16, 8)
      eq(select(4, fire(w, BACKSTAB)) > 0, true, "Backstab hits")
      w.ent.stunUntil[held] = w.tick + 100
      local _, first, on = fire(w, BACKSTAB)
      eq(first, held, "a held enemy first")
      eq(on[held], hit(45000), "x2 on a held enemy")
      putStatus(w, a, DISTRACTED)
      w.ent.stunUntil[held] = 0
      _, first, on = fire(w, BACKSTAB)
      eq(first, a, "then a distracted one")
      eq(on[a], hit(45000), "x2 behind")
      eq(combo(w), 3, "a point each")

      w = run({ C_HEMO })
      local s = park(w, SWARMER, 10, 0, 100000)
      local big = park(w, SWARMER, 16, 8, 200000)
      _, first = fire(w, HEMO)
      eq(first, big, "Hemorrhage at the healthiest in reach")
      _, first, on = fire(w, HEMO)
      eq(first, s, "then at one without it")
      eq(on[s], hit(14000), "140%")
      _, _, on = fire(w, SINISTER)
      eq(on[s], math.floor(hit(10000) * 11500 / BP), "15% more from melee hits")

      w = run({ C_SHURIKEN })
      for i = 1, 4 do park(w, SWARMER, 8 + 3 * i, i * 4) end
      park(w, SWARMER, 22, 40)
      local _, _, _, n, dmg = fire(w, SHURIKEN)
      eq(n, 4, "the enemies within 21")
      eq(dmg, 4 * hit(15000), "150% each")
      eq(combo(w), 4, "a point per enemy")
      for i = 1, 6 do park(w, SWARMER, 10 + 2 * i, 60 + i * 6) end
      setCombo(w, 0)
      _, _, _, n = fire(w, SHURIKEN)
      eq(n, 5, "five at most")

      w = run({ C_VANISH })
      park(w, SWARMER, 10)
      give(w, STEALTH)
      check(not fire(w, VANISH), "no Vanish in Stealth")
      fire(w, SINISTER)
      local seen = stepUntil(w, VANISH, 40)
      check(seen ~= nil, "Vanish while out of Stealth")
      check(up(w, STEALTH) or combo(w) > 0, "Stealth back")
    end },

    { "Mutilate, and the kit's Fan of Knives", function()
      local w = run({ C_MUTILATE })
      local s = park(w, SWARMER, 10)
      local _, _, on, n = fire(w, MUTILATE)
      eq(n, 2, "two hits")
      eq(on[s], 2 * hit(12500), "125% each")
      eq(combo(w), 2, "two points")
      putStatus(w, s, CRIPPLED)
      _, _, on = fire(w, MUTILATE)
      eq(on[s], 2 * math.floor(hit(12500) * (BP + 2000 + 1000) / BP), "20% more on a poisoned enemy (and Crippled)")

      w = run()
      eq(w.spec.cards[w.spec.cardIndex[C_FAN]].kit, 1, "a kit card, owned from the start")
      for i = 1, 3 do park(w, SWARMER, 8 * i, i * 4) end
      local _, _, _, hits, dmg = fire(w, FAN)
      eq(hits, 2, "the enemies within 20")
      eq(dmg, 2 * hit(4500), "45% each")
      eq(combo(w), 1, "one point in all")
    end },

    { "talents: Seal Fate, Cold Blood, Relentless Strikes, Premeditation, Initiative, Ruthlessness", function()
      local w = run({ C_SEAL_FATE }, "ROGUE_SURE")
      park(w, SWARMER, 10)
      fire(w, SINISTER)
      eq(combo(w), 2, "a crit's extra point")
      setCombo(w, 5)
      fire(w, SINISTER)
      eq(combo(w), 5, "five points at most")
      w = run({ C_COLD_BLOOD }, "ROGUE_BASE")
      park(w, SWARMER, 10)
      fire(w, COLD_BLOOD_CAST)
      check(up(w, COLD_BLOOD), "Cold Blood up")
      fire(w, SINISTER)
      check(up(w, COLD_BLOOD), "kept for a finisher")
      local crit
      setCombo(w, 5)
      _, _, _, _, _, crit = fire(w, EVISCERATE)
      eq(crit, 1, "the finisher crits")
      check(not up(w, COLD_BLOOD), "spent")
      w = run({ C_RELENTLESS })
      park(w, SWARMER, 10)
      local r = rowOf(w, SINISTER)
      w.abl.acc[r] = 16 * BP
      setCombo(w, 5)
      fire(w, EVISCERATE)
      eq(w.abl.acc[r], (16 - 20) * BP < 0 and 0 or (16 - 20) * BP, "1 s off the builders")
      w = run({ C_GARROTE, C_PREMEDITATION, C_INITIATIVE })
      park(w, SWARMER, 10)
      give(w, STEALTH)
      fire(w, GARROTE)
      eq(combo(w), 4, "Garrote's point, two from Premeditation, one from Initiative")
      w = run({ C_RUTHLESSNESS })
      park(w, SWARMER, 10)
      local kept = 0
      for _ = 1, 400 do
        setCombo(w, 5)
        fire(w, EVISCERATE)
        kept = kept + combo(w)
      end
      check(kept >= 200 and kept <= 280, "a point kept 60% of the time: " .. kept .. " in 400")
    end },

    { "the ultimates: Venom, Killing Spree, Shadow Dance", function()
      local w = run({ C_DEADLY }, nil, { 1 }, 1)
      local a, b = park(w, SWARMER, 10), park(w, SWARMER, 50, 8)
      check(Abil.ultimate(w, rowOf(w, ULT_VENOM)), "Venom")
      eq(statusOf(w, a, DEADLY) + statusOf(w, b, DEADLY), 10, "five doses on every enemy")
      eq(left(w, VENOM_BUFF), 400, "20 s")
      own(w, C_INSTANT)
      local procs = 0
      for _ = 1, 40 do procs = procs + (select(4, fire(w, SINISTER, a)) - 1) end
      eq(procs, 40, "every melee hit poisons: Instant Poison on each strike")

      for _, case in ipairs({ { nodes = { 6 }, n = 25 }, { nodes = { 6, 7, 8, 9, 10 }, n = 35 } }) do
        w = run(nil, nil, case.nodes, 6)
        for i = 1, 3 do park(w, SWARMER, 6 * i, i * 4) end
        check(Abil.ultimate(w, rowOf(w, ULT_SPREE)), "Killing Spree")
        local n = watch(w, 200)
        eq(n.fired[SPREE_HIT], case.n, "strikes")
        eq(n.top[SPREE_HIT], math.floor(hit(10000) * 15000 / BP), "150% of Sinister Strike")
      end

      -- Stealth as the dance starts, and with Endless Dance as it ends.
      for _, case in ipairs({ { nodes = { 11 }, t = 300, stealth = 1 },
        { nodes = { 11, 12, 13, 14, 15 }, t = 400, stealth = 2 } }) do
        w = run(nil, nil, case.nodes, 11)
        park(w, SWARMER, 10)
        check(Abil.ultimate(w, rowOf(w, ULT_DANCE)), "Shadow Dance")
        eq(left(w, DANCE_BUFF), case.t, "its length")
        local n = watch(w, case.t + 2)
        check(math.abs(n.fired[DANCE_HIT] - n.fired[SINISTER]) <= 1, "an Ambush beside each strike")
        eq(n.top[DANCE_HIT], hit(50000 - 10000), "Ambush's part above a strike")
        eq(n.buffs[STEALTH], case.stealth, "Stealth as it starts, and as it ends")
      end
    end },

    { "Shadow Dance's strikes are no openers: Premeditation and Initiative answer Ambush alone", function()
      local w = run({ C_PREMEDITATION, C_INITIATIVE }, "ROGUE_SURE", { 11 }, 11)
      park(w, SWARMER, 10)
      give(w, DANCE_BUFF)
      local fired, _, _, _, _, crit = fire(w, DANCE_HIT)
      check(fired and crit == 1, "the dance's strike crits")
      eq(combo(w), 0, "no point from it")
      give(w, STEALTH)
      fire(w, AMBUSH)
      eq(combo(w), 5, "Ambush: its point, two, one, and one for its crit")
    end },

    { "Combat's other cards: Gouge, Adrenaline Rush, Precision (melee hits), Weapon Expertise", function()
      local w = run({ C_GOUGE })
      local a = park(w, SWARMER, 10, 0, 100000)
      local caster = park(w, CASTER, 16, 8)
      w.ent.castEnd[caster] = w.tick + 30
      local fired, first, on = fire(w, GOUGE)
      check(fired and first == caster, "Gouge at a caster mid-cast in reach")
      eq(on[caster], hit(2500), "25%")
      local stun = w.ent.stunUntil[caster] - w.tick
      check(stun >= 80 and stun <= 81, "a 4 s stun: " .. stun)
      eq(combo(w), 1, "a point")
      fire(w, SINISTER, caster)
      check(w.ent.stunUntil[caster] <= w.tick + 1, "a hit frees it")
      _, first = fire(w, GOUGE)
      eq(first, a, "else the healthiest in reach that a stun would take on")
      local _ = a

      w = run({ C_ADRENALINE })
      park(w, SWARMER, 10)
      park(w, SWARMER, 14, 8)
      local n = watch(w, 40)
      eq(n.fired[ADRENALINE], nil, "not for two swarmers")
      park(w, SWARMER, 18, 16)
      check(stepUntil(w, ADRENALINE, 40) ~= nil, "for three")
      eq(left(w, AR_BUFF) + 1, 300, "15 s, from the step before")
      w = run({ C_ADRENALINE })
      park(w, SWARMER, 10)
      n = watch(w, 40)
      eq(n.fired[ADRENALINE], nil, "not for one swarmer")
      park(w, ELITE, 12, 8)
      check(stepUntil(w, ADRENALINE, 40) ~= nil, "for an elite, two enemies in all")

      w = run({ C_PRECISION })
      local s = park(w, SWARMER, 10)
      _, _, on = fire(w, SINISTER)
      eq(on[s], math.floor(hit(10000) * (BP + 500) / BP), "5% more from a melee hit")
      local poisoned = run({ C_PRECISION, C_INSTANT }, "ROGUE_POISON")
      s = park(poisoned, SWARMER, 10)
      _, _, on = fire(poisoned, INSTANT_HIT, s)
      eq(on[s], hit(15000), "a poison is no melee hit")

      w = run({ C_FLURRY, 30919 })
      for i = 1, 3 do park(w, SWARMER, 10 + i, i * 2) end
      fire(w, BLADE_FLURRY)
      eq(left(w, WE_BUFF), left(w, BF_BUFF), "as long as Blade Flurry")
      local _, _, _, hits = fire(w, SINISTER)
      eq(hits, 3, "two more enemies a strike")
    end },

    { "Subtlety's talents: Preparation, Thousand Cuts, Quietus, Serrated Blades, Cutthroat", function()
      -- A full reset: every builder ready, Gouge's 10 s cooldown included.
      local w = run({ C_VANISH, C_PREPARATION, C_BACKSTAB, C_HEMO, C_GOUGE })
      park(w, SWARMER, 10)
      local builders = { SINISTER, BACKSTAB, HEMO, GOUGE }
      for _, id in ipairs(builders) do
        local r = rowOf(w, id)
        w.abl.acc[r] = find(ns.Content.sets.ROGUE.abilities, id).cd * BP
      end
      eq(find(ns.Content.sets.ROGUE.abilities, GOUGE).cd, 200, "the longest builder cooldown")
      fire(w, VANISH)
      for _, id in ipairs(builders) do eq(w.abl.acc[rowOf(w, id)], 0, id .. ": ready") end

      w = run({ C_RUPTURE, C_BACKSTAB, C_THOUSAND_CUTS })
      local s = park(w, SWARMER, 10)
      setCombo(w, 5)
      fire(w, RUPTURE, s)
      local b = rowOf(w, BACKSTAB)
      w.abl.acc[b] = 200 * BP
      watch(w, 45)
      eq(w.abl.acc[b], (200 - 45 - 2 * 2) * BP, "2 ticks off per bleed tick")

      w = run({ 1310728 })
      s = park(w, SWARMER, 10)
      w.ent.hp[s] = math.floor(w.ent.maxHp[s] / 10)
      local _, _, on = fire(w, SINISTER)
      eq(on[s], math.floor(hit(10000) * (BP + 1500) / BP), "15% more below 20%")

      local plain = run({ C_RUPTURE })
      local serrated = run({ C_RUPTURE, 14171 })
      local dealt = {}
      for i, x in ipairs({ plain, serrated }) do
        local e = park(x, ELITE, 10)
        _, _, on = fire(x, SINISTER, e)
        dealt[i] = on[e]
        setCombo(x, 5)
        fire(x, RUPTURE, e)
        local n = watch(x, 25)
        dealt[i + 2] = n.top.tick
      end
      check(dealt[2] > dealt[1], "Armor ignored")
      check(dealt[4] > dealt[3], "Rupture deals more")

      w = run({ C_BACKSTAB, C_CUTTHROAT })
      park(w, SWARMER, 10)
      local procs = 0
      for _ = 1, 400 do
        fire(w, BACKSTAB)
        if up(w, STEALTH) then procs = procs + 1 end
      end
      check(procs >= 35 and procs <= 90, "Stealth after 15% of Backstabs: " .. procs .. " in 400")
    end },

    { "Assassination's other cards: Vile Poisons, Improved Poisons, Lethality, Kidney Shot, Occult Poison", function()
      local w = run({ C_INSTANT, 16513 })
      local s = park(w, SWARMER, 10)
      local _, _, on = fire(w, INSTANT_HIT, s)
      eq(on[s], math.floor(hit(15000) * (BP + 4000) / BP), "40% more poison damage")
      local procs = { 0, 0 }
      for i, cards in ipairs({ { C_INSTANT }, { C_INSTANT, 14113 } }) do
        w = run(cards)
        park(w, SWARMER, 10)
        for _ = 1, 400 do
          local _, _, _, n = fire(w, SINISTER)
          procs[i] = procs[i] + n - 1
        end
      end
      check(procs[1] >= 170 and procs[1] <= 230, "50% of strikes: " .. procs[1])
      check(procs[2] >= 250 and procs[2] <= 310, "70% with Improved Poisons: " .. procs[2])

      w = run({ 14128 }, "ROGUE_SURE")
      s = park(w, SWARMER, 10)
      _, _, on = fire(w, SINISTER)
      eq(on[s], math.floor(hit(10000) * (D.BASE_CRIT_MULT + 3000) / BP), "30% more on a builder crit")

      w = run({ C_KIDNEY, 14174 })
      local boss = park(w, BOSS, 10)
      setCombo(w, 5)
      check(not fire(w, KIDNEY), "never a boss")
      park(w, ELITE, 12, 20, 2000000)
      local caster = park(w, CASTER, 16, 8)
      w.ent.castEnd[caster] = w.tick + 30
      local fired, first = fire(w, KIDNEY)
      check(fired and first == caster, "Kidney Shot at a caster mid-cast before a healthier elite")
      local stun = w.ent.stunUntil[caster] - w.tick
      check(stun >= 120 and stun <= 121, "a 6 s stun: " .. stun)
      _, _, on = fire(w, SINISTER, caster)
      eq(on[caster], math.floor(hit(10000) * (BP + 1000) / BP), "Improved Kidney Shot: 10% more on the stunned")
      local _ = boss

      w = run({ C_OCCULT })
      s = park(w, SWARMER, 10)
      for _ = 1, 6 do fire(w, OCCULT_APPLY, s) end
      eq(statusOf(w, s, OCCULT), 5, "five doses at most")
      local n = watch(w, 25)
      eq(n.top.tick, math.floor(5 * hit(1000) * (BP + 5 * 400) / BP), "4% more Nature taken per dose")
    end },

    { "Lingering Venom and Improved Distract", function()
      for _, case in ipairs({ { nodes = { 1 }, n = 1 }, { nodes = { 1, 2, 3, 4, 5 }, n = 2 } }) do
        local w = run({ C_DEADLY }, nil, case.nodes, 1)
        park(w, SWARMER, 10)
        Abil.ultimate(w, rowOf(w, ULT_VENOM))
        local n = watch(w, 220)
        eq(n.fired[VENOM_FIELD], case.n, "the field's doses")
      end
      for _, case in ipairs({ { nodes = { 11, 16 }, held = false }, { nodes = { 11, 12, 16 }, held = true } }) do
        local w = run(nil, nil, case.nodes, 11)
        local s = park(w, SWARMER, 24)
        -- The decoy 31 beyond the enemy, on the same line from the tower.
        Abil.place(w, rowOf(w, DISTRACT), math.floor(w.ent.x[s] * 55 / 24), math.floor(w.ent.y[s] * 55 / 24))
        watch(w, 2)
        eq(w.ent.slowBp[s] == 10000, case.held, "held 31 from the decoy")
      end
    end },

    { "Stealth lasts 30 s; every melee strike leaves it but an ultimate's, Riposte and Sap", function()
      local w = run()
      give(w, STEALTH)
      eq(left(w, STEALTH), 600, "30 s")
      -- Each card's strike, with the combo points and the enemy it needs.
      local cases = {
        { cards = {}, id = SINISTER }, { cards = {}, id = EVISCERATE, combo = 5 },
        { cards = { C_MUTILATE }, id = MUTILATE }, { cards = { C_FAN }, id = FAN },
        { cards = { C_GOUGE }, id = GOUGE }, { cards = { C_BACKSTAB }, id = BACKSTAB },
        { cards = { C_HEMO }, id = HEMO }, { cards = { C_KIDNEY }, id = KIDNEY, combo = 5 },
        { cards = { C_EXPOSE }, id = EXPOSE, combo = 5 }, { cards = { C_RUPTURE }, id = RUPTURE, combo = 5 },
        { cards = { C_GARROTE }, id = GARROTE }, { cards = { C_CHEAP }, id = CHEAP_SHOT },
        { cards = { C_AMBUSH }, id = AMBUSH },
      }
      for _, case in ipairs(cases) do
        w = run(case.cards)
        park(w, ELITE, 10)
        give(w, STEALTH)
        setCombo(w, case.combo or 0)
        check(fire(w, case.id), "fires: " .. case.id)
        check(not up(w, STEALTH), "it leaves Stealth: " .. case.id)
      end
      w = run({ C_RIPOSTE, C_SAP }, nil, { 6, 11 }, 6)
      local s = park(w, SWARMER, 10)
      give(w, STEALTH)
      give(w, SPREE_BUFF)
      give(w, DANCE_BUFF)
      for _, id in ipairs({ SPREE_HIT, DANCE_HIT, RIPOSTE_HIT }) do
        check(fire(w, id, s), "fires: " .. id)
        check(up(w, STEALTH), "Stealth kept: " .. id)
      end
      check(fire(w, SAP, s), "Sap")
      check(up(w, STEALTH), "Sap keeps Stealth")
    end },

    { "Fan of Knives is a builder: a sure crit from Stealth, and Seal Fate hears it", function()
      local w = run({ C_SEAL_FATE }, "ROGUE_BASE")
      for i = 1, 3 do park(w, SWARMER, 6 + 4 * i, i * 6) end
      give(w, STEALTH)
      local _, _, _, hits, _, crit = fire(w, FAN)
      eq(hits, 3, "three enemies")
      eq(crit, 3, "each a crit from Stealth")
      eq(combo(w), 2, "its point and one from Seal Fate, once a cast")
    end },

    { "Seal Fate gives one point a strike, though Blade Flurry crits twice", function()
      local w = run({ C_FLURRY, C_SEAL_FATE }, "ROGUE_SURE")
      park(w, SWARMER, 10)
      park(w, SWARMER, 12, 2)
      fire(w, BLADE_FLURRY)
      local _, _, _, hits, _, crit = fire(w, SINISTER)
      eq(hits, 2, "a strike hits two")
      eq(crit, 2, "both crit")
      eq(combo(w), 2, "its point and one from Seal Fate")
    end },

    { "Blade Flurry and Weapon Expertise add no Fan of Knives target", function()
      local w = run({ C_FLURRY, 30919 })
      for i = 1, 18 do park(w, SWARMER, 10 + 2 * (i % 5), i * 7) end
      -- Three bodies pressed together, nearest the tower: the strike's
      -- target and the two its extra hits take.
      for a = 1, 5, 2 do park(w, SWARMER, 9, a) end
      fire(w, BLADE_FLURRY)
      check(up(w, WE_BUFF), "Weapon Expertise")
      local _, _, _, hits = fire(w, FAN)
      eq(hits, 16, "16 enemies at most")
      local _, _, _, strike = fire(w, SINISTER)
      eq(strike, 3, "a strike hits two more")
    end },

    { "Shadow Dance: Stealth as it starts brings the slotted opener; its strikes keep Stealth", function()
      local w = run({ C_AMBUSH }, nil, { 11 }, 11)
      park(w, SWARMER, 10)
      check(Abil.ultimate(w, rowOf(w, ULT_DANCE)), "Shadow Dance")
      local n = stepUntil(w, AMBUSH, 2)
      check(n ~= nil, "Ambush as the dance starts")
      check(not up(w, STEALTH), "Ambush spends it")
      -- The dance's strike: Ambush's 30% crit chance.
      w = run(nil, "ROGUE_BASE", { 11 }, 11)
      park(w, SWARMER, 10)
      give(w, DANCE_BUFF)
      local crits = { 0, 0 }
      for _ = 1, 400 do
        crits[1] = crits[1] + select(6, fire(w, DANCE_HIT))
        crits[2] = crits[2] + select(6, fire(w, SINISTER))
      end
      local more = crits[1] - crits[2]
      check(more >= 80 and more <= 160, "30% more crits than a strike: " .. more .. " in 400")
    end },

    { "Cold Blood: the next finisher that hits crits; Slice and Dice and Kidney Shot leave it", function()
      local w = run({ C_COLD_BLOOD, C_SND }, "ROGUE_BASE")
      park(w, ELITE, 10)
      fire(w, COLD_BLOOD_CAST)
      eq(left(w, COLD_BLOOD), 300, "for 15 s")
      setCombo(w, 5)
      check(fire(w, SND), "Slice and Dice")
      check(up(w, COLD_BLOOD), "kept through Slice and Dice")
      own(w, C_KIDNEY)
      setCombo(w, 5)
      check(fire(w, KIDNEY), "Kidney Shot")
      check(up(w, COLD_BLOOD), "kept through Kidney Shot")
      own(w, C_BTE)
      setCombo(w, 5)
      local fired, _, _, _, _, crit = fire(w, BTE)
      check(fired and crit == 1, "Between the Eyes crits")
      check(not up(w, COLD_BLOOD), "spent")
      w = run({ C_COLD_BLOOD, C_DEADLY, C_ENVENOM }, "ROGUE_BASE")
      local s = park(w, SWARMER, 10)
      fire(w, DEADLY_APPLY, s)
      fire(w, COLD_BLOOD_CAST)
      setCombo(w, 5)
      fired, _, _, _, _, crit = fire(w, ENVENOM)
      check(fired and crit == 1, "Envenom crits")
      check(not up(w, COLD_BLOOD), "spent on Envenom")
    end },

    { "Sap is no opener: no point, nothing from Premeditation or Initiative", function()
      local w = run({ C_SAP, C_PREMEDITATION, C_INITIATIVE })
      park(w, ELITE, 10)
      give(w, STEALTH)
      check(fire(w, SAP), "Sap")
      eq(combo(w), 0, "no point")
      local spec = w.spec.cards[w.spec.cardIndex[C_PREMEDITATION]]
      local sap = find(ns.Content.sets.ROGUE.abilities, SAP)
      eq(math.floor((sap.tags or 0) / spec.needs) % 2, 0, "Sap does not open Premeditation for the draft")
    end },

    { "the order in a tick: an opener before the strike, the slot's finisher before Eviscerate", function()
      local w = run({ C_AMBUSH })
      park(w, SWARMER, 10)
      give(w, STEALTH)
      local n = watch(w, 1)
      eq(n.fired[AMBUSH], 1, "Ambush takes the Stealth")
      eq(n.fired[SINISTER], 1, "the strike in the same tick")
      w = run({ C_DEADLY, C_ENVENOM })
      local s = park(w, SWARMER, 10)
      fire(w, DEADLY_APPLY, s)
      setCombo(w, 5)
      n = watch(w, 1)
      eq(n.fired[ENVENOM], 1, "Envenom first")
      eq(n.fired[EVISCERATE], nil, "Eviscerate finds no point")
    end },

    { "Killing Spree strikes an enemy in reach the last four did not, and poisons it", function()
      local w = run(nil, nil, { 6 }, 6)
      local ids = {}
      for i = 1, 5 do ids[i] = w.ent.id[park(w, SWARMER, 8 + 2 * i, i * 6)] end
      check(Abil.ultimate(w, rowOf(w, ULT_SPREE)), "Killing Spree")
      local n = watch(w, 110)
      for i = 1, 4 do
        local k = n.on[SPREE_HIT][ids[i]] or 0
        check(k >= 6 and k <= 7, "the four nearest in turn: " .. k)
      end
      eq(n.on[SPREE_HIT][ids[5]], nil, "the fifth never needed")
      w = run({ C_DEADLY }, "ROGUE_POISON", { 6 }, 6)
      park(w, SWARMER, 40)
      give(w, SPREE_BUFF)
      check(not fire(w, SPREE_HIT), "no strike out of reach")
      local near = park(w, SWARMER, 16, 8)
      check(fire(w, SPREE_HIT), "a strike in reach")
      eq(statusOf(w, near, DEADLY), 1, "poisoned")
    end },

    { "Thousand Cuts: Rupture ticks within 4 ticks of one another cut the cooldowns once", function()
      local w = run({ C_RUPTURE, C_BACKSTAB, C_THOUSAND_CUTS })
      local a, b = park(w, ELITE, 10), park(w, ELITE, 12, 8)
      setCombo(w, 5)
      fire(w, RUPTURE, a)
      watch(w, 2)
      setCombo(w, 5)
      fire(w, RUPTURE, b)
      local r = rowOf(w, BACKSTAB)
      w.abl.acc[r] = 200 * BP
      watch(w, 21)
      eq(w.abl.acc[r], (200 - 21 - 2) * BP, "2 ticks off for two bleed ticks 2 ticks apart")
    end },

    { "every card and node face reads its numbers from the data", function()
      local c = ns.Content.sets.ROGUE
      local function ab(id) return find(c.abilities, id) end
      local function st(id) return find(c.statuses, id) end
      local function bf(id) return find(c.buffs, id) end
      local function card(id) return find(c.cards, id) end
      local function node(id) return find(c.tree, id) end
      local function ward(id) return find(c.wards, id) end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      -- Seconds, with a tenth when the ticks are not whole seconds.
      local function sec(t)
        if t % 20 == 0 then return n(t / 20) end
        return ("%.1f"):format(t / 20)
      end
      local function mod(cardId, k) return card(cardId).mods[k or 1].value end
      local function trig(cardId, k) return card(cardId).triggers[k or 1] end
      -- A poison's proc chance, from its slot ward.
      local function chance(w) return pct(ward(w).triggers[1].chance) end
      -- A damage-over-time's power a second.
      local function perSec(s) return pct(s.power * 20 / s.period) end
      -- A modified length, as Buff.apply makes it.
      local function longer(t, bp) return math.floor(t * (BP + bp) / BP) end
      -- Combo points a card's trigger gives.
      local function pts(cardId, k) return n(trig(cardId, k).b) end
      local deadly, occult, garrote, rupture = st(I.DEADLY), st(I.OCCULT), st(I.GARROTE_DOT), st(I.RUPTURE_DOT)
      local kickHasted = math.floor(ab(I.KICK).cd * BP / (BP + mod(I.C_IMP_KICK)))
      local spree, dance = bf(I.SPREE_BUFF).duration, bf(I.DANCE_BUFF).duration
      local spreeLong, danceLong = longer(spree, node(10).mods[1].value), longer(dance, node(15).mods[1].value)
      local radius = ab(I.DISTRACT_PULSE).radius
      local fanPoint
      for _, t in ipairs(c.tower.triggers) do
        if t.on == D.ON_CAST and t.ability == I.FAN then fanPoint = t.b end
      end
      eq(fanPoint, 1, "Fan of Knives: one point a cast")
      eq(ab(I.DANCE_HIT).power, ab(I.AMBUSH).power - ab(I.SINISTER).power, "the dance's strike: Ambush's part above")
      -- Rupture's one selector: an elite or a boss (F_ELITE takes both).
      local rsel = ab(I.RUPTURE).sel
      local ruptureSel = (#rsel == 1 and rsel[1].filter == D.F_ELITE) and "On an elite or a boss in reach" or "?"
      -- Preparation cuts every builder's cooldown by its b ticks: a full
      -- reset when b covers the longest one.
      local BUILDER_T, SUBTLE_T = 4096, 524288
      local longest = 0
      for _, a in ipairs(c.abilities) do
        if (a.tags or 0) % (2 * BUILDER_T) >= BUILDER_T then longest = math.max(longest, a.cd) end
      end
      local prep = trig(I.C_PREPARATION)
      eq(prep.effect, D.EFF_CUT, "Preparation cuts cooldowns")
      eq(prep.c, BUILDER_T, "the builders' cooldowns")
      local prepFull = prep.b >= longest and "100%" or ("-" .. sec(prep.b) .. " s")
      -- Thousand Cuts cuts every row its tag marks: Hemorrhage's too.
      local cutsHemo = ab(I.HEMO).tags % (2 * SUBTLE_T) >= SUBTLE_T and trig(I.C_THOUSAND_CUTS).c == SUBTLE_T
      local faces = {
        CARD_1752 = pct(ab(I.SINISTER).power) .. "% every " .. sec(ab(I.SINISTER).cd) .. " s, +1 point",
        CARD_1752_NOTE = "Waits while no enemy is within " .. n(ab(I.SINISTER).range),
        CARD_2835 = chance(I.W_DEADLY) .. "% per hit: " .. perSec(deadly) .. "% Nature/s a dose",
        CARD_2835_NOTE = "Up to " .. n(deadly.stackCap) .. " doses",
        CARD_8681 = chance(I.W_INSTANT) .. "% per hit: " .. pct(ab(I.INSTANT_HIT).power) .. "% Nature damage",
        CARD_3420 = chance(I.W_CRIPPLING) .. "% per hit: " .. pct(ab(I.CRIPPLE_APPLY).slowBp) .. "% slow",
        CARD_3420_NOTE = "+" .. pct(st(I.CRIPPLED).takenBp) .. "% damage taken while slowed",
        CARD_5763 = chance(I.W_NUMBING) .. "% per hit: casts take " .. pct(st(I.NUMBED).castSlowBp) .. "% longer",
        CARD_1310707 = "2x " .. pct(ab(I.MUTILATE).power) .. "%, +" .. pts(I.C_MUTILATE, 2) .. " points, every "
          .. sec(ab(I.MUTILATE).cd) .. " s",
        CARD_1310707_NOTE = "+" .. pct(ab(I.MUTILATE).vsBp) .. "% on a poisoned enemy",
        CARD_409240 = pct(ab(I.FAN).power) .. "% to " .. n(ab(I.FAN).cap) .. " within " .. n(ab(I.FAN).radius)
          .. " every " .. sec(ab(I.FAN).cd) .. " s",
        CARD_409240_NOTE = "+" .. n(fanPoint) .. " point a cast",
        CARD_32645 = pct(ab(I.ENVENOM).power) .. "% +" .. pct(mod(I.C_ENVENOM)) .. "% per dose, finisher",
        CARD_32645_NOTE = "Eats doses; +" .. ("%.1f"):format(bf(I.ENVENOM_BUFF).mods[1].value / 100) .. "% poison chance "
          .. sec(bf(I.ENVENOM_BUFF).duration) .. " s",
        CARD_703 = sec(ab(I.GARROTE).lockTicks) .. " s silence, " .. perSec(garrote) .. "%/s bleed for "
          .. sec(garrote.duration) .. " s",
        CARD_703_NOTE = "From Stealth, +" .. n(ward(I.W_GARROTE).triggers[1].b) .. " point",
        CARD_16513 = "+" .. pct(mod(16513)) .. "% poison damage",
        CARD_14113 = "+" .. pct(mod(14113)) .. "% poison chance",
        CARD_14186 = "+" .. pts(I.C_SEAL_FATE) .. " point on a builder crit",
        CARD_14177 = "1 sure finisher crit every " .. sec(ab(I.COLD_BLOOD_CAST).cd) .. " s",
        CARD_458822 = chance(I.W_OCCULT) .. "% per hit: " .. perSec(occult) .. "%/s a dose, x" .. n(occult.stackCap),
        CARD_458822_NOTE = "+" .. pct(occult.takenBp) .. "% Nature taken per dose",
        CARD_408 = sec(ab(I.KIDNEY).stunTicks) .. " s stun finisher, every " .. sec(ab(I.KIDNEY).cd) .. " s",
        CARD_14174 = "+" .. pct(mod(14174)) .. "% damage to stunned enemies",
        CARD_14156 = pct(trig(I.C_RUTHLESSNESS).chance) .. "% of finishers leave " .. pts(I.C_RUTHLESSNESS) .. " point",
        CARD_14128 = "+" .. pct(mod(14128)) .. "% builder crit damage",
        CARD_13877 = "+" .. n(bf(I.BF_BUFF).mods[2].value) .. " target, +" .. pct(bf(I.BF_BUFF).mods[1].value)
          .. "% speed for " .. sec(bf(I.BF_BUFF).duration) .. " s",
        CARD_13877_NOTE = "Every " .. sec(ab(I.BLADE_FLURRY).cd) .. " s",
        CARD_5171 = "+" .. pct(bf(I.SND_BUFF).mods[1].value) .. "% swing speed for " .. sec(bf(I.SND_BUFF).duration)
          .. " s, finisher",
        CARD_14251 = "+" .. pct(mod(I.C_RIPOSTE)) .. "% dodge; a dodge: " .. pct(ab(I.RIPOSTE_HIT).power) .. "%, "
          .. sec(ab(I.RIPOSTE_HIT).atkSlowTicks) .. " s disarm",
        CARD_14251_NOTE = "Once every " .. sec(trig(I.C_RIPOSTE).icd) .. " s at most",
        CARD_400009 = pct(ab(I.BTE).power) .. "%, " .. sec(ab(I.BTE).stunTicks) .. " s stun, finisher",
        CARD_400009_NOTE = "A caster mid-cast or an elite, to " .. n(ab(I.BTE).range),
        CARD_8647 = pct(st(I.EXPOSE_ST).armorDown) .. "% of elite Armor ignored, " .. sec(st(I.EXPOSE_ST).duration)
          .. " s",
        CARD_8647_NOTE = "A finisher, on an elite or a boss",
        CARD_1833 = sec(ab(I.CHEAP_SHOT).stunTicks) .. " s stun from Stealth, +" .. n(ward(I.W_CHEAP).triggers[1].b)
          .. " points",
        CARD_1776 = pct(ab(I.GOUGE).power) .. "%, " .. sec(ab(I.GOUGE).stunTicks) .. " s stun until hit, +"
          .. pts(I.C_GOUGE) .. " point",
        CARD_1776_NOTE = "Every " .. sec(ab(I.GOUGE).cd) .. " s",
        CARD_18427 = "+" .. pct(mod(18427)) .. "% Sinister Strike and Eviscerate",
        CARD_13960 = pct(trig(13960).chance) .. "% of Sinister Strikes strike twice",
        CARD_13713 = "+" .. pct(mod(13713)) .. "% dodge",
        CARD_30919 = "+" .. n(bf(I.WE_BUFF).mods[1].value) .. " Blade Flurry target",
        CARD_13754 = "-" .. sec(ab(I.KICK).cd - kickHasted) .. " s Kick cooldown, " .. sec(ab(I.KICK_LOCK).lockTicks)
          .. " s lockout",
        CARD_13705 = "+" .. pct(mod(I.C_PRECISION)) .. "% melee damage",
        CARD_13750 = "+" .. pct(bf(I.AR_BUFF).mods[1].value) .. "% swing speed " .. sec(bf(I.AR_BUFF).duration)
          .. " s, every " .. sec(ab(I.ADRENALINE).cd) .. " s",
        CARD_13750_NOTE = "Once " .. n(ab(I.ADRENALINE).minTargets) .. " foes or an elite are near",
        CARD_1310711 = n(5 + mod(I.C_FLAWLESS)) .. "-point finishers with 5-point power",
        CARD_14179 = "-" .. sec(trig(I.C_RELENTLESS).b) .. " s builder cooldowns per finisher",
        CARD_8676 = pct(ab(I.AMBUSH).power) .. "% from Stealth, +" .. pct(ab(I.AMBUSH).critBp) .. "% crit",
        CARD_8676_NOTE = "+" .. n(ward(I.W_AMBUSH).triggers[1].b) .. " point",
        CARD_53 = pct(ab(I.BACKSTAB).power) .. "% every " .. sec(ab(I.BACKSTAB).cd) .. " s",
        CARD_53_NOTE = "x" .. n((BP + ab(I.BACKSTAB).vsBp) / BP) .. " on a held or distracted enemy",
        CARD_16511 = pct(ab(I.HEMO).power) .. "% every " .. sec(ab(I.HEMO).cd) .. " s",
        CARD_16511_NOTE = "+" .. pct(st(I.HEMO_ST).takenBp) .. "% melee taken for " .. sec(st(I.HEMO_ST).duration)
          .. " s",
        CARD_399986 = pct(ab(I.SHURIKEN).power) .. "% to " .. n(ab(I.SHURIKEN).cap) .. " within "
          .. n(ab(I.SHURIKEN).radius) .. " every " .. sec(ab(I.SHURIKEN).cd) .. " s",
        CARD_399986_NOTE = "+" .. pts(I.C_SHURIKEN) .. " point per enemy hit",
        CARD_1856 = "1 new Stealth opener every " .. sec(ab(I.VANISH).cd) .. " s",
        CARD_1943 = perSec(rupture) .. "%/s bleed for " .. sec(rupture.duration) .. " s, finisher",
        CARD_1943_NOTE = ruptureSel,
        CARD_14185 = prepFull .. " builder cooldowns reset",
        CARD_14185_NOTE = "On " .. (trig(I.C_PREPARATION).ability == I.VANISH and "Vanish" or "?"),
        CARD_1310721_NOTE = cutsHemo and "Hemorrhage's cooldown too" or "?",
        CARD_6770 = sec(ab(I.SAP).stunTicks) .. " s stun from Stealth until hit",
        CARD_6770_NOTE = "Casting or elite, unpoisoned, to " .. n(ab(I.SAP).range),
        CARD_14183 = "+" .. pts(I.C_PREMEDITATION) .. " points per opener",
        CARD_14079 = "+" .. pct(mod(14079)) .. "% Ambush crit chance",
        CARD_462708 = pct(trig(I.C_CUTTHROAT).chance) .. "% of Backstabs: Stealth again",
        CARD_1310728 = "+" .. pct(mod(1310728)) .. "% melee damage below " .. pct(c.rules.lowHpBp) .. "% health",
        CARD_14171 = pct(mod(14171)) .. "% Armor ignored by melee hits",
        CARD_14171_NOTE = "+" .. pct(mod(14171, 2)) .. "% Rupture damage",
        CARD_1310721 = "-" .. sec(trig(I.C_THOUSAND_CUTS).b) .. " s off Backstab per bleed tick",
        CARD_13976 = "+" .. pts(I.C_INITIATIVE) .. " point per opener",
        CARD_13976_NOTE = "+" .. pts(I.C_INITIATIVE, 2) .. " per Ambush crit",
        NODE_ROGUE_1_FACE = "Ultimate: every enemy takes " .. n(ab(I.VENOM_FIELD).stacks) .. " doses of Deadly Poison"
          .. " (a boss a quarter of their damage), then for " .. sec(bf(I.VENOM_BUFF).duration) .. " s poisons deal "
          .. pct(bf(I.VENOM_BUFF).mods[1].value) .. "% more and every melee hit poisons.",
        NODE_ROGUE_5_FACE = "Venom doses the whole field again " .. sec(node(5).triggers[1].b)
          .. " s after it starts, newcomers included.",
        NODE_ROGUE_6_FACE = "Ultimate: " .. n(spree / ab(I.SPREE_HIT).cd) .. " strikes over " .. sec(spree) .. " s, each "
          .. n(ab(I.SPREE_HIT).power * 100 / ab(I.SINISTER).power) .. "% of Sinister Strike at a new enemy in reach"
          .. " (bosses 25%).",
        NODE_ROGUE_7_FACE = "The draft can offer Adrenaline Rush: twice the swing speed for "
          .. sec(bf(I.AR_BUFF).duration) .. " s, once a crowd or an elite reaches the wall.",
        NODE_ROGUE_8_FACE = "The draft can offer Flawless Execution: finishers fire at " .. n(5 + mod(I.C_FLAWLESS))
          .. " combo points with 5-point power.",
        NODE_ROGUE_9_FACE = "The draft can offer Relentless Strikes: each finisher brings the builders back "
          .. sec(trig(I.C_RELENTLESS).b) .. " s sooner.",
        NODE_ROGUE_10_FACE = "Killing Spree lasts " .. sec(spreeLong) .. " s: " .. n(spreeLong / ab(I.SPREE_HIT).cd)
          .. " strikes instead of " .. n(spree / ab(I.SPREE_HIT).cd) .. ".",
        NODE_ROGUE_11_FACE = "Ultimate: Stealth at once, then for " .. sec(dance) .. " s a " .. pct(ab(I.DANCE_HIT).power)
          .. "% strike at Ambush's rank, +" .. pct(ab(I.DANCE_HIT).critBp) .. "% crit, hits the healthiest enemy within "
          .. n(ab(I.DANCE_HIT).range) .. " every " .. sec(ab(I.DANCE_HIT).cd) .. " s (bosses " .. pct(D.BOSS_ULT_SHARE) .. "%).",
        NODE_ROGUE_12_FACE = "Distract reaches " .. n(radius * (BP + node(12).mods[1].value) / BP) .. " instead of "
          .. n(radius) .. ", and distracted enemies take " .. pct(node(12).mods[2].value)
          .. "% more from the tower's hits.",
        NODE_ROGUE_15_FACE = "Shadow Dance lasts " .. sec(danceLong) .. " s instead of " .. sec(dance)
          .. " s, and ends with a free Vanish.",
        NODE_ROGUE_16_FACE = "Click the board to throw a decoy: for " .. sec(ward(I.W_DECOY).life)
          .. " s, enemies within " .. n(radius) .. " stand still and hold their attacks (a boss is slowed by half)."
          .. " Every " .. sec(ab(I.DISTRACT).cd) .. " s.",
      }
      local keys = T.localeKeys()
      for _, k in ipairs(T.sortedKeysAny(faces)) do
        local key = k:match("^CARD_%d+$") and k .. "_FACE" or k
        eq(keys[key] and keys[key].text, faces[k], key)
      end
    end },

    { "Distract: the decoy holds and disarms every enemy within 24 for 6 s, a boss half", function()
      local w = run(nil, nil, { 1, 16 }, 1)
      local s = park(w, SWARMER, 50)
      local boss = park(w, BOSS, 50, 2)
      check(Abil.place(w, rowOf(w, DISTRACT), w.ent.x[s], w.ent.y[s]), "the decoy drops")
      watch(w, 2)
      eq(w.ent.slowBp[s], 10000, "held in place")
      eq(w.ent.atkSlowBp[s], 10000, "disarmed")
      local behind, t = statusOf(w, s, DISTRACTED)
      eq(behind, 1, "behind")
      check(t >= 9 and t <= 11, "behind 11 ticks, past the next pulse: " .. t)
      eq(w.ent.slowBp[boss], 5000, "a boss slowed by half")
      eq(w.ent.atkSlowBp[boss], 5000, "a boss half disarmed")
      eq(statusOf(w, boss, DISTRACTED), 0, "a boss never behind")
      watch(w, 140)
      eq(rows(w, find(ns.Content.sets.ROGUE.wards, W_DECOY).abilities[1]), 0, "gone after 6 s")
    end },

    { "the base attack of every family is Sinister Strike, a melee strike with no fallback", function()
      local c = ns.Content.sets.ROGUE
      eq(table.concat(c.tower.abilities, " "), table.concat({ SINISTER, EVISCERATE, KICK, FAN }, " "),
        "the strike, its finisher, the interrupt and the ring clear")
      local sinister = find(c.abilities, SINISTER)
      eq(sinister.tags % (2 * D.TAG_SWING) >= D.TAG_SWING, true, "a swing")
      eq(sinister.tags % (2 * D.TAG_MELEE) >= D.TAG_MELEE, true, "a melee strike")
      eq(sinister.range, 18, "in reach of the ring, its Blade Flurry hit within 28 at +30% range and radius")
      for _, a in ipairs(c.abilities) do eq(a.orElse, nil, a.id .. ": nothing fires in its place") end
      eq(table.concat(find(c.cards, 1752).abilities, " "), SINISTER .. " " .. EVISCERATE, "the strike's kit card")
      eq(table.concat(find(c.cards, C_FAN).abilities, " "), tostring(FAN), "Fan of Knives' kit card")
      for _, id in ipairs({ 1752, C_FAN }) do eq(find(c.cards, id).kit, 1, id .. ": a kit card") end
      for _, starter in ipairs({ C_DEADLY, C_FLURRY, C_AMBUSH }) do
        local w = run({ starter })
        park(w, ELITE, 13)
        local n = watch(w, 240)
        check((n.fired[SINISTER] or 0) >= 14, starter .. ": a strike every 0.8 s at the ring ("
          .. tostring(n.fired[SINISTER]) .. ")")
      end
    end },

    { "every attack that can take a plain walker lands within 28, at the most range and radius a run can own", function()
      local c = ns.Content.sets.ROGUE
      local contact = 0
      for _, e in ipairs(c.enemies) do contact = math.max(contact, c.tower.radius + e.radius) end
      eq(contact, 14, "a body in contact within 14")
      local function has(tags, t) return t == 0 or (tags or 0) % (2 * t) >= t end
      -- The most of a stat a run can stack on ability a: every card's
      -- matching modifier at its picks, every node's and buff's once.
      local function most(stat, a)
        local total = 0
        local function add(mods, times)
          for _, m in ipairs(mods or {}) do
            if m.stat == stat and has(a.tags, m.tag or 0) and ((m.school or 0) == 0 or m.school == a.school) then
              total = total + m.value * times
            end
          end
        end
        add(c.tower.mods, 1)
        for _, card in ipairs(c.cards) do add(card.mods, card.maxPicks or 1) end
        for _, nd in ipairs(c.tree) do add(nd.mods, 1) end
        for _, b in ipairs(c.buffs) do add(b.mods, 1) end
        return total
      end
      -- The untagged bonus: the shared card 15366, three picks of +10%.
      eq(most(D.M_RANGE_BP, find(c.abilities, SINISTER)) .. " " .. most(D.M_RADIUS, find(c.abilities, FAN)),
        "3000 3000", "+30% range and +30% radius at most")
      eq(most(D.M_RANGE, find(c.abilities, SINISTER)), 0, "no range in arena units")
      local n, beyond = 0, {}
      for _, a in ipairs(c.abilities) do
        local range = (a.range or 0) * (BP + most(D.M_RANGE_BP, a)) / BP
        local radius = (BP + most(D.M_RADIUS, a)) / BP
        -- A splash lands within its radius of a target in reach; a field
        -- takes every enemy on the board.
        local reach = math.max(range + (a.splash or 0) * radius, (a.radius or 0) * radius)
        if a.act == D.ACT_FIELD then reach = math.huge end
        if has(a.tags, D.TAG_MELEE) then n = n + 1 end
        if reach > 28 then beyond[#beyond + 1] = a.id end
      end
      check(n >= 15, "the MELEE attacks counted (" .. n .. ")")
      table.sort(beyond)
      -- Kick and Improved Kick's lockout at a caster mid-cast; Distract
      -- and its decoy's pulses, placed by hand; the poisons' procs,
      -- passive, at the enemy a melee hit landed on; Between the Eyes and
      -- Sap, at a caster mid-cast or an elite; Venom's field, the
      -- ultimate cast by hand, on every enemy. No MELEE attack and no area
      -- of the kit or the cards is among them.
      eq(table.concat(beyond, " "), table.concat({ KICK, DISTRACT, DISTRACT_PULSE, 4007, VENOM_FIELD, DEADLY_APPLY,
        INSTANT_HIT, CRIPPLE_APPLY, NUMB_APPLY, OCCULT_APPLY, BTE, KICK_LOCK, SAP }, " "),
        "the abilities that reach past 28")
      local venomField = find(c.abilities, VENOM_FIELD)
      eq(venomField.act, D.ACT_FIELD, "Venom's field: every enemy")
      check(has(venomField.tags, D.TAG_ULT), "Venom's field: an ultimate's")
      for _, id in ipairs({ DEADLY_APPLY, INSTANT_HIT, CRIPPLE_APPLY, NUMB_APPLY, OCCULT_APPLY, KICK_LOCK }) do
        eq(find(c.abilities, id).passive, 1, id .. ": passive")
      end
      for _, id in ipairs({ DISTRACT, DISTRACT_PULSE, 4007 }) do
        eq(find(c.abilities, id).tags, D.TAG_PLACE, id .. ": the placeable's")
      end
      for _, id in ipairs({ BTE, SAP }) do
        for k, sel in ipairs(find(c.abilities, id).sel) do
          check(sel.filter == D.F_ELITE or (sel.filter == D.F_MARK and sel.param == D.MARK_CASTING),
            id .. ": selector " .. k .. " takes a caster mid-cast or an elite")
        end
      end
      eq(find(c.abilities, KICK).act, D.ACT_INTERRUPT, "Kick stops a cast")
      eq(find(c.abilities, KICK).range, 60, "Kick reaches 60")
    end },

    { "beyond 28 the Rogue strikes only casters mid-cast, elites and bosses, with the most range a run can own", function()
      local Target = Sim.Target
      local push, strike = World.pushEvent, Effect.strike
      local function reason(w, s)
        local fl = w.ent.flags[s]
        return fl % 4 >= 2 or fl % 2 == 1 or Target.hasMark(w, s, D.MARK_CASTING)
      end
      -- Kick and Improved Kick's lockout stop the cast before they strike.
      local EXEMPT = { [KICK] = true, [KICK_LOCK] = true }
      local function slotOf(w, id)
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.id[s] == id then return s end
        end
      end
      -- ROGUE_REACH: every run owns from the start the most range and
      -- radius the cards can give, and no card of its draft adds more.
      local reachSet, sum = ns.Content.sets.ROGUE_REACH, {}
      for _, m in ipairs(reachSet.tower.mods) do sum[m.stat] = (sum[m.stat] or 0) + m.value end
      eq((sum[D.M_RANGE_BP] or 0) .. " " .. (sum[D.M_RADIUS] or 0), "3000 3000", "ROGUE_REACH: +30% range and radius")
      for _, card in ipairs(reachSet.cards) do
        for _, m in ipairs(card.mods or {}) do
          check(m.stat ~= D.M_RANGE_BP and m.stat ~= D.M_RADIUS and m.stat ~= D.M_RANGE,
            card.id .. ": no range or radius in ROGUE_REACH's draft")
        end
      end
      for _, f in ipairs({ "family1", "family2", "family3", "greedy", "random" }) do
        local attacks, far, exempt = 0, 0, 0
        local plain = {}
        World.pushEvent = function(w, kind, a, b, x, y, v)
          local ent, t = w.ent, w.towerSlot
          if a == ent.id[t] and b ~= a and (kind == "shot" or kind == "area") then
            attacks = attacks + 1
            local s = kind == "shot" and b ~= 0 and slotOf(w, b)
            if s then
              local dx, dy = (ent.x[s] - ent.x[t]) / SUB, (ent.y[s] - ent.y[t]) / SUB
              if dx * dx + dy * dy > 28 * 28 then far = far + 1 end
            end
          end
          return push(w, kind, a, b, x, y, v)
        end
        Effect.strike = function(w, ctx, tgt)
          local ent, t = w.ent, w.towerSlot
          if ent.alive[tgt] and ent.team[ctx.src] ~= World.TEAM_ENEMY then
            local dx, dy = (ent.x[tgt] - ent.x[t]) / SUB, (ent.y[tgt] - ent.y[t]) / SUB
            if dx * dx + dy * dy > 28 * 28 and not reason(w, tgt) then
              local id = w.spec.abilities[w.abl.spec[ctx.row]].id
              if EXEMPT[id] then exempt = exempt + 1 else plain[id] = (plain[id] or 0) + 1 end
            end
          end
          return strike(w, ctx, tgt)
        end
        local ok, err = pcall(function()
          for _, i in ipairs({ 201, 202 }) do T.Balance.play(Sim, "ROGUE_REACH", f, 1, 1000 + 7919 * i) end
        end)
        World.pushEvent, Effect.strike = push, strike
        if not ok then error(err, 0) end
        io.write(("     %s: %d of %d attacks beyond 28 (%.1f%%), %d Kicks on others\n"):format(f, far, attacks,
          100 * far / attacks, exempt))
        check(far > 0, f .. ": Kick and the casters' answers reach out")
        local wrong = {}
        for _, id in ipairs(T.sortedKeysAny(plain)) do wrong[#wrong + 1] = id .. " x" .. plain[id] end
        eq(table.concat(wrong, ", "), "", f .. ": beyond 28 on an enemy with no cast bar or elite frame")
        check(far * 100 < attacks * 8, ("%s: %.1f%% of attacks beyond 28, over 8%%"):format(f, 100 * far / attacks))
      end
    end, 5 },

    { "Fan of Knives clears the ring for every family from wave 1, before any pick past the starter", function()
      local fan = find(ns.Content.sets.ROGUE.abilities, FAN)
      -- A light clear every 2 s: the ring fills again between two casts.
      eq(fan.cd, 40, "a ring clear every 2 s")
      check(fan.radius <= 28, "at the ring")
      for _, starter in ipairs({ C_DEADLY, C_FLURRY, C_AMBUSH }) do
        local w = Sim.newRun({ seed = 1000 + 7919, keystone = 1, class = "ROGUE" })
        eq(w.draft.open, 1, starter .. ": the starter draft")
        local pick
        for i = 1, w.draft.offerN do
          if w.spec.cards[w.draft.card[i]].id == starter then pick = i end
        end
        Sim.queueInput(w, "pick", pick)
        Sim.step(w)
        eq(w.draft.open, 0, starter .. ": picked")
        local fired, ticks = 0, 0
        while w.draft.open == 0 and w.status == "running" and w.wave <= 1 do
          Sim.step(w)
          ticks = ticks + 1
          Sim.drainEvents(w, function(kind, a, b) if kind == "area" and b == FAN then fired = fired + 1 end end)
        end
        eq(w.wave, 1, starter .. ": wave 1, before its draft")
        io.write(("     %d: %d Fans of Knives in %d ticks\n"):format(starter, fired, ticks))
        check(fired >= 5, starter .. ": Fan of Knives clears the ring in wave 1 (" .. fired .. ")")
      end
    end },

    { "the rank-1 hits on a wave-1 forager and skeleton: Fan of Knives in casts, Shuriken Toss in one, Sinister Strike", function()
      local R = ns.Content.roster
      local SKELETON = 6
      local c = ns.Content.sets.ROGUE
      eq(c.enemies[SWARMER].kind .. " " .. c.enemies[SKELETON].kind, R.kinds.FORAGER .. " " .. R.kinds.SKELETON,
        "the forager's and the skeleton's indices")
      local w = run()
      local function body(e, ray)
        local s = World.spawnEnemy(w, e, ray, 18 * SUB, R.waves[1].scale)
        return w.ent.maxHp[s], w.ent.armor[s]
      end
      local fHp, fArmor = body(SWARMER, 3)
      local kHp, kArmor = body(SKELETON, 6)
      eq(fHp .. " " .. fArmor .. " " .. kHp .. " " .. kArmor, "28 0 34 25", "the forager's and the skeleton's health and Armor")
      local function hit(id)
        for _, a in ipairs(c.abilities) do
          if a.id == id then return math.floor(c.unit * a.power / BP) end
        end
      end
      local function taken(h, armor) return Effect.reduce(h, armor, w.spec.armorK) end
      local function casts(h, hp, armor) return math.ceil(hp / taken(h, armor)) end
      local fan, shu, sin = hit(FAN), hit(SHURIKEN), hit(SINISTER)
      -- A light clear: every 2 s, each cast short of a whole body.
      eq(casts(fan, fHp, fArmor) .. " " .. casts(fan, kHp, kArmor), "2 3", "Fan of Knives: casts to a forager, a skeleton")
      eq(casts(shu, fHp, fArmor) .. " " .. casts(shu, kHp, kArmor), "1 1", "Shuriken Toss: one hit each")
      eq(casts(sin, fHp, fArmor) .. " " .. casts(sin, kHp, kArmor), "1 2", "Sinister Strike: hits to a forager, a skeleton")
      local page = T.readFile(T.root .. "/docs/classes/rogue.md"):gsub("%s+", " ")
      local words = { "one", "two", "three", "four" }
      local phrase = ("At rank 1 Fan of Knives deals %d, %d through a skeleton's Armor %d: %s casts kill a wave-1 "
        .. "forager (%d health at +1), %s a skeleton (%d). Shuriken Toss deals %d (%d) and kills either in one hit. "
        .. "Sinister Strike's %d kills a forager in %s hit, a skeleton in %s (%d through its Armor).")
        :format(fan, taken(fan, kArmor), kArmor, words[casts(fan, fHp, fArmor)], fHp, words[casts(fan, kHp, kArmor)],
          kHp, shu, taken(shu, kArmor), sin, words[casts(sin, fHp, fArmor)], words[casts(sin, kHp, kArmor)],
          taken(sin, kArmor))
      check(page:find(phrase, 1, true), "rogue.md does not say: " .. phrase)
    end },

    { "the cards that answer one card are offered only to a run that owns it", function()
      local Draft = Sim.Draft
      local function offered(w, id)
        local d, spec = w.draft, w.spec
        local k, offers = d.n, spec.offers
        spec.offers = 0
        Draft.open(w, 1)
        spec.offers = offers
        d.open, d.n, d.offerN = 0, k, 0
        Sim.drainEvents(w, function() end)
        local got = w.cache.cand
        for i = 1, got.n do
          if spec.cards[got.card[i]].id == id then return true end
        end
        return false
      end
      local c = ns.Content.sets.ROGUE
      local cases = {
        { 14174, C_KIDNEY, { 1, 2, 3 } }, { 30919, C_FLURRY }, { 14079, C_AMBUSH }, { 462708, C_BACKSTAB },
        { 14185, C_VANISH }, { 1310721, C_RUPTURE, { 11, 12, 13 } },
      }
      local n = 0
      for _, card in ipairs(c.cards) do
        if card.needsCard then n = n + 1 end
      end
      eq(n, #cases, "every card with a needed card")
      for _, case in ipairs(cases) do
        local id, needed = case[1], case[2]
        eq(find(c.cards, id).needsCard, needed, id .. " needs " .. needed)
        local w = run({ needed == C_AMBUSH and C_DEADLY or C_AMBUSH }, nil, case[3])
        eq(offered(w, id), false, id .. ": not without " .. needed)
        own(w, needed)
        eq(offered(w, id), true, id .. ": on offer with " .. needed)
      end
    end },

    { "the Rank cards: Fan of Knives and Deadly Poison gain 70% a rank, Sinister Strike 35%", function()
      local w = run()
      local s = park(w, SWARMER, 10)
      own(w, C_FAN, 2)
      local _, _, on = fire(w, FAN)
      eq(on[s], math.floor(hit(4500) * (BP + 7000) / BP), "Fan of Knives II: 45% and 70% more")
      own(w, 1752, 2)
      _, _, on = fire(w, SINISTER)
      eq(on[s], math.floor(hit(10000) * (BP + 3500) / BP), "Sinister Strike II: 35% more")
      w = run({ C_DEADLY })
      w.abl.acc[rowOf(w, SINISTER)] = 100000000
      s = park(w, SWARMER, 10)
      own(w, C_DEADLY, 2)
      fire(w, DEADLY_APPLY, s)
      local n = watch(w, 21)
      eq(n.top.tick, math.floor(hit(4000) * (BP + 7000) / BP), "a dose of Deadly Poison II: 40% a second and 70% more")
    end },

    { "docs/classes/rogue.md states every number of the kit, the cards and the tree as the data has them", function()
      local c = ns.Content.sets.ROGUE
      local spec = Sim.compile(c)
      local function ab(id) return find(c.abilities, id) end
      local function st(id) return find(c.statuses, id) end
      local function bf(id) return find(c.buffs, id) end
      local function card(id) return find(c.cards, id) end
      local function node(id) return find(c.tree, id) end
      local function ward(id) return find(c.wards, id) end
      local function mod(id, k) return card(id).mods[k or 1].value end
      local function trig(id, k) return card(id).triggers[k or 1] end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      local function tenth(bp) return ("%.1f"):format(bp / 100) end
      local function sec(t) return t % 20 == 0 and n(t / 20) or ("%.1f"):format(t / 20) end
      -- A length in arena units, with a tenth when it is not whole.
      local function units(v)
        local r = math.floor(v * 10 + 0.5) / 10
        return r == math.floor(r) and n(r) or ("%.1f"):format(r)
      end
      local WORD = { "one", "two", "three", "four", "five", "six" }
      local function word(v) return WORD[v] or tostring(v) end
      local function chance(w) return pct(ward(w).triggers[1].chance) end
      local function perSec(s) return pct(s.power * 20 / s.period) end
      local function pts(id, k) return n(trig(id, k).b) end
      local function longer(t, bp) return math.floor(t * (BP + bp) / BP) end
      local function faster(t, bp) return math.floor(t * BP / (BP + bp)) end
      local page = T.readFile(T.root .. "/docs/classes/rogue.md"):gsub("%s+", " ")
      local tower = c.tower
      local sin, evi, kick, fan, distract, pulse = ab(I.SINISTER), ab(I.EVISCERATE), ab(I.KICK), ab(I.FAN), ab(I.DISTRACT),
        ab(I.DISTRACT_PULSE)
      local mut, env, garrote, cbCast, kidney = ab(I.MUTILATE), ab(I.ENVENOM), ab(I.GARROTE), ab(I.COLD_BLOOD_CAST), ab(I.KIDNEY)
      local flurry, snd, riposte, bte, cheap, gouge = ab(I.BLADE_FLURRY), ab(I.SND), ab(I.RIPOSTE_HIT), ab(I.BTE),
        ab(I.CHEAP_SHOT), ab(I.GOUGE)
      local kickLock, adr = ab(I.KICK_LOCK), ab(I.ADRENALINE)
      local ambush, bs, hemo, shu, vanish, sap = ab(I.AMBUSH), ab(I.BACKSTAB), ab(I.HEMO), ab(I.SHURIKEN), ab(I.VANISH), ab(I.SAP)
      local field, spreeHit, dance, instant, cripple = ab(I.VENOM_FIELD), ab(I.SPREE_HIT), ab(I.DANCE_HIT), ab(I.INSTANT_HIT),
        ab(I.CRIPPLE_APPLY)
      local deadly, occult, crippled, numbed = st(I.DEADLY), st(I.OCCULT), st(I.CRIPPLED), st(I.NUMBED)
      local garroteDot, rupture, hemoSt, exposeSt, distracted = st(I.GARROTE_DOT), st(I.RUPTURE_DOT), st(I.HEMO_ST),
        st(I.EXPOSE_ST), st(I.DISTRACTED)
      local stealth, coldBlood, envBuff, venomBuff, sndBuff = bf(I.STEALTH), bf(I.COLD_BLOOD), bf(I.ENVENOM_BUFF),
        bf(I.VENOM_BUFF), bf(I.SND_BUFF)
      local bfBuff, weBuff, arBuff = bf(I.BF_BUFF), bf(I.WE_BUFF), bf(I.AR_BUFF)
      local spree, danceLen = bf(I.SPREE_BUFF).duration, bf(I.DANCE_BUFF).duration
      local decoy, combo = ward(I.W_DECOY), find(c.counters, I.COMBO)
      local rankDefault = spec.abilities[spec.abilityIndex[I.SINISTER]].rankBp
      local kickHasted = faster(kick.cd, mod(I.C_IMP_KICK))
      local flawless = evi.cost + mod(I.C_FLAWLESS)
      local root = c.tree[#c.tree]
      local fanPoint, sinPoint
      for _, t in ipairs(tower.triggers) do
        if t.on == D.ON_CAST and t.ability == I.FAN then fanPoint = t.b end
        if t.on == D.ON_CAST and t.ability == I.SINISTER then sinPoint = t.b end
      end
      -- The one-card slots: the elements the wards fill.
      local elems, slots = {}, 0
      for _, w in ipairs(c.wards) do
        if w.elem and not elems[w.elem] then elems[w.elem], slots = true, slots + 1 end
      end
      -- The most range and radius a run can own: the shared card 15366.
      local song = card(15366)
      eq(song.mods[1].stat .. " " .. song.mods[2].stat, D.M_RANGE_BP .. " " .. D.M_RADIUS, "15366: range and radius")
      eq(song.mods[1].value, song.mods[2].value, "15366: as much of each")
      local most = song.mods[1].value * song.maxPicks
      local f = (BP + most) / BP
      -- The strikes Blade Flurry carries share one reach and one splash;
      -- every other melee strike but Shadow Dance's reaches as Ambush does.
      local CLEAVE_T = 134217728
      local function has(tags, t) return (tags or 0) % (2 * t) >= t end
      for _, a in ipairs(c.abilities) do
        if has(a.tags, CLEAVE_T) then
          eq(a.range .. " " .. a.splash, sin.range .. " " .. sin.splash, a.id .. ": a strike Blade Flurry carries")
        elseif has(a.tags, D.TAG_MELEE) and a.act == D.ACT_STRIKE then
          eq(a.range, ambush.range, a.id .. ": a melee strike's reach")
        end
      end
      eq(kickLock.range, kick.range, "the lockout at Kick's reach")
      eq(sap.range, bte.range, "Sap and Between the Eyes at one reach")
      eq(bs.vsBp, BP, "Backstab doubled")
      eq(arBuff.mods[1].value, BP, "Adrenaline Rush: twice the speed")
      eq(exposeSt.armorDown, BP, "Expose Armor: all of the Armor")
      eq(fan.rankBp, deadly.rankBp, "Fan of Knives and Deadly Poison rank alike")
      eq(fan.rankBp, 2 * rankDefault, "twice the default")
      eq(trig(I.C_MUTILATE).effect .. " " .. trig(I.C_MUTILATE).b, D.EFF_EXTRA .. " 1", "Mutilate: a second hit")
      eq(mod(I.C_ENVENOM) * 4, BP, "Envenom: a quarter more per dose")
      eq(root.placeable, 1, "the root node opens Distract")
      -- Where the roster's casters start their casts.
      local fromLo, fromHi = 1000, 0
      for _, e in ipairs(c.enemies) do
        if e.castFrom and e.castKind ~= D.CAST_SUMMON then
          fromLo, fromHi = math.min(fromLo, e.castFrom), math.max(fromHi, e.castFrom)
        end
      end
      local costs = {}
      for k = 1, 5 do
        costs[k] = n(node(k).cost)
        for b = 2, 3 do eq(node((b - 1) * 5 + k).cost, node(k).cost, "branch " .. b .. " node " .. k .. "'s cost") end
      end
      local spreeLong, danceLong = longer(spree, node(10).mods[1].value), longer(danceLen, node(15).mods[1].value)
      local feel = T.classFile("ROGUE").options.feel[1]
      local phrases = {
        -- Kit.
        "Unit " .. n(c.unit) .. ". Tower " .. n(tower.hp) .. " health, Armor " .. n(tower.armor) .. ", "
          .. pct(tower.mods[1].value) .. "% dodge (a rogue's Agility), " .. word(tower.spellSlots) .. " spell slots and "
          .. word(slots) .. " one-card slots",
        "are the kit card 1752: a " .. pct(sin.power) .. "% melee strike every " .. sec(sin.cd)
          .. " s at the nearest enemy within " .. n(sin.range) .. ", +" .. n(sinPoint) .. " combo point. With no enemy within "
          .. n(sin.range) .. " the tower waits",
        "raise the strike and Eviscerate " .. pct(rankDefault) .. "% a rank",
        "the second kit card, 409240: " .. pct(fan.power) .. "% to the " .. n(fan.cap) .. " nearest enemies within "
          .. n(fan.radius) .. " every " .. sec(fan.cd) .. " s, once one stands there, +" .. n(fanPoint)
          .. " point a cast. Its Rank cards raise it " .. pct(fan.rankBp) .. "% a rank",
        "the counter " .. n(I.COMBO) .. ", 0 to " .. n(combo.cap),
        "Finishers spend every point (`spendAll`) at " .. n(evi.cost) .. ". The slot's finisher comes first in a tick "
          .. "(priority " .. n(env.prio) .. "); Eviscerate is the free fallback (priority " .. n(evi.prio) .. "): "
          .. pct(evi.power) .. "% at " .. n(evi.cost) .. " points at the healthiest enemy within " .. n(evi.range)
          .. ", and " .. pct(evi.perPoint) .. "% more per point above the cost",
        "every wave start (" .. word(stealth.charges) .. " charge, " .. sec(stealth.duration) .. " s)",
        "openers come first in a tick, priority " .. n(ambush.prio),
        "**Kick** is the interrupt: every " .. sec(kick.cd) .. " s, the casting enemy within " .. n(kick.range)
          .. " whose cast ends soonest takes " .. pct(kick.power) .. "%, its cast is stopped, and it cannot start another for "
          .. sec(kick.lockTicks) .. " s",
        "opened by the root node " .. n(root.id) .. ": a decoy for " .. sec(decoy.life) .. " s, every "
          .. sec(distract.cd) .. " s, at a clicked point within " .. n(distract.range) .. ". Every " .. n(pulse.cd)
          .. " ticks it holds every enemy within " .. n(pulse.radius)
          .. " in place and disarms it (a slow and an attack slow of " .. pct(pulse.slowBp) .. "%",
        "boss as behind for " .. n(distracted.duration) .. " ticks",
        -- Reach.
        "Killing Spree's) reach " .. n(sin.range) .. ", and its extra hit lands within " .. n(sin.splash)
          .. " of the target. The other melee strikes reach " .. n(ambush.range) .. ", Fan of Knives " .. n(fan.radius)
          .. " and Shuriken Toss " .. n(shu.radius),
        "The cards raise range and radius by " .. pct(most) .. "% at most: the shared card 15366 gives +"
          .. pct(song.mods[1].value) .. "% of each, up to " .. word(song.maxPicks) .. " picks",
        "(" .. n(sin.range) .. " + " .. n(sin.splash) .. ") x " .. units(f) .. " = " .. units((sin.range + sin.splash) * f)
          .. ", " .. n(shu.radius) .. " x " .. units(f) .. " = " .. units(shu.radius * f) .. ", " .. n(fan.radius) .. " x "
          .. units(f) .. " = " .. units(fan.radius * f),
        "Kick and Improved Kick's lockout reach a caster mid-cast within " .. n(kick.range),
        "**Between the Eyes**, a thrown finisher, takes a caster mid-cast within " .. n(bte.range),
        "**Sap** takes a caster mid-cast within " .. n(sap.range),
        "every attack but Venom's field that can take an enemy with no cast tint",
        "**Venom**, Assassination's ultimate, is cast by hand once a run and puts " .. n(field.stacks)
          .. " doses of Deadly Poison on every enemy on the field",
        "each owning +" .. pct(most) .. "% range and radius from the start",
        -- Families.
        "Venom: " .. n(field.stacks) .. " doses of Deadly Poison on every enemy, then " .. sec(venomBuff.duration)
          .. " s of +" .. pct(venomBuff.mods[1].value) .. "% poison damage",
        "Killing Spree: " .. n(spree / spreeHit.cd) .. " strikes over " .. sec(spree) .. " s, each "
          .. n(spreeHit.power * 100 / sin.power) .. "% of Sinister Strike",
        "Shadow Dance: Stealth at once, then for " .. sec(danceLen) .. " s",
        "Deadly Poison (" .. chance(I.W_DEADLY) .. "% per hit, one dose of " .. perSec(deadly) .. "% Nature a second, up to "
          .. n(deadly.stackCap) .. ", " .. sec(deadly.duration) .. " s, each dose refreshing it; " .. pct(deadly.rankBp)
          .. "% more a rank)",
        "Instant Poison (" .. chance(I.W_INSTANT) .. "% per hit, " .. pct(instant.power) .. "% Nature)",
        "Crippling Poison (" .. chance(I.W_CRIPPLING) .. "% per hit, a " .. pct(cripple.slowBp) .. "% slow for "
          .. sec(cripple.slowTicks) .. " s and " .. pct(crippled.takenBp) .. "% more damage taken)",
        "Mind-numbing Poison (" .. chance(I.W_NUMBING) .. "% per hit, casts " .. pct(numbed.castSlowBp) .. "% slower for "
          .. sec(numbed.duration) .. " s)",
        "Mutilate (two " .. pct(mut.power) .. "% hits, +" .. pct(mut.vsBp) .. "% on a poisoned enemy, +"
          .. pts(I.C_MUTILATE, 2) .. " points, every " .. sec(mut.cd) .. " s)",
        "Envenom (finisher: " .. pct(env.power) .. "% Nature at the most-dosed enemy within " .. n(env.range) .. ", "
          .. pct(mod(I.C_ENVENOM)) .. "% more per dose, the doses spent; then poisons proc " .. tenth(envBuff.mods[1].value)
          .. "% more for " .. sec(envBuff.duration) .. " s)",
        "Garrote (opener: a caster mid-cast within " .. n(garrote.range) .. " first, else the healthiest within "
          .. n(garrote.range) .. "; a " .. sec(garrote.lockTicks) .. " s silence, a bleed of " .. perSec(garroteDot)
          .. "% a second for " .. sec(garroteDot.duration) .. " s, +" .. n(ward(I.W_GARROTE).triggers[1].b) .. " point)",
        "Vile Poisons (+" .. pct(mod(16513)) .. "% poison damage), Improved Poisons (+" .. pct(mod(14113))
          .. "% poison chance), Seal Fate (+" .. pts(I.C_SEAL_FATE) .. " point when a builder's firing crits",
        "a sure crit, every " .. sec(cbCast.cd) .. " s; the buff waits " .. sec(coldBlood.duration) .. " s)",
        "Blade Flurry (on its own once " .. word(flurry.minTargets) .. " enemies stand within " .. n(flurry.crowdRadius)
          .. ": " .. sec(bfBuff.duration) .. " s of " .. pct(bfBuff.mods[1].value) .. "% faster strikes, every "
          .. sec(flurry.cd) .. " s;",
        "strikes each hit " .. word(bfBuff.mods[2].value) .. " more enemy within " .. n(sin.splash) .. " of the target)",
        "Slice and Dice (finisher while its buff is down or ends within " .. sec(snd.buffLeft) .. " s: "
          .. pct(sndBuff.mods[1].value) .. "% faster strikes for " .. sec(sndBuff.duration) .. " s)",
        "Riposte (+" .. pct(mod(I.C_RIPOSTE)) .. "% dodge; a dodged melee hit within " .. n(riposte.range)
          .. " answers with " .. pct(riposte.power) .. "% and a " .. sec(riposte.atkSlowTicks)
          .. " s disarm, at most every " .. sec(trig(I.C_RIPOSTE).icd) .. " s)",
        "Between the Eyes (finisher: " .. pct(bte.power) .. "% and a " .. sec(bte.stunTicks)
          .. " s stun, at a caster mid-cast within " .. n(bte.range) .. ", else an elite or a boss)",
        "exposed yet ignores all of its Armor for " .. sec(exposeSt.duration) .. " s)",
        "Cheap Shot (opener: a " .. sec(cheap.stunTicks) .. " s stun on a caster mid-cast within " .. n(cheap.range)
          .. " or the healthiest enemy there a stun would hold, +" .. n(ward(I.W_CHEAP).triggers[1].b) .. " points)",
        "Gouge (" .. pct(gouge.power) .. "% and a " .. sec(gouge.stunTicks) .. " s stun that any hit breaks, a caster "
          .. "mid-cast in reach first, +" .. pts(I.C_GOUGE) .. " point, every " .. sec(gouge.cd) .. " s)",
        "Aggression (+" .. pct(mod(18427)) .. "% Sinister Strike and Eviscerate), Hack and Slash ("
          .. pct(trig(13960).chance) .. "% of Sinister Strikes strike twice), Deflection (+" .. pct(mod(13713))
          .. "% dodge), Weapon Expertise (+" .. n(weBuff.mods[1].value) .. " Blade Flurry target), Improved Kick (Kick every "
          .. sec(kickHasted) .. " s, a " .. sec(kickLock.lockTicks) .. " s lockout), Precision (+"
          .. pct(mod(I.C_PRECISION)) .. "% melee damage)",
        "Ambush (opener: " .. pct(ambush.power) .. "% with +" .. pct(ambush.critBp)
          .. "% crit chance at the healthiest enemy within " .. n(ambush.range) .. ", +" .. n(ward(I.W_AMBUSH).triggers[1].b)
          .. " point)",
        "Backstab (" .. pct(bs.power) .. "%, doubled on a held or distracted enemy, which it takes first, +"
          .. pts(I.C_BACKSTAB) .. " point, every " .. sec(bs.cd) .. " s)",
        "Hemorrhage (" .. pct(hemo.power) .. "%; its target takes " .. pct(hemoSt.takenBp) .. "% more from melee hits for "
          .. sec(hemoSt.duration) .. " s, the healthiest in reach without it first, +" .. pts(I.C_HEMO) .. " point, every "
          .. sec(hemo.cd) .. " s)",
        "Shuriken Toss (" .. pct(shu.power) .. "% to the " .. n(shu.cap) .. " nearest within " .. n(shu.radius) .. " every "
          .. sec(shu.cd) .. " s, once one stands there, +" .. pts(I.C_SHURIKEN) .. " point per enemy hit)",
        "Vanish (Stealth again while it is down, every " .. sec(vanish.cd) .. " s)",
        "Rupture (finisher: a bleed of " .. perSec(rupture) .. "% a second for " .. sec(rupture.duration)
          .. " s on the healthiest elite or boss",
        "Sap (from Stealth: a " .. sec(sap.stunTicks) .. " s stun that any hit breaks, one enemy at a time, a caster "
          .. "mid-cast within " .. n(sap.range) .. " first",
        "Premeditation (+" .. pts(I.C_PREMEDITATION) .. " points per opener), Improved Ambush (+" .. pct(mod(14079))
          .. "% Ambush crit chance), Cutthroat (" .. pct(trig(I.C_CUTTHROAT).chance) .. "% of Backstabs give Stealth), "
          .. "Quietus (+" .. pct(mod(1310728)) .. "% melee damage on enemies at " .. pct(c.rules.lowHpBp)
          .. "% health or less, " .. word(card(1310728).maxPicks) .. " picks), Serrated Blades (" .. pct(mod(14171))
          .. "% of Armor ignored by melee hits, +" .. pct(mod(14171, 2)) .. "% Rupture damage)",
        -- Tree.
        "Costs " .. table.concat(costs, ", ") .. " down each branch, " .. n(root.cost) .. " for the root.",
        "Lingering Venom (the field takes its " .. n(field.stacks) .. " doses again " .. sec(node(5).triggers[1].b)
          .. " s after Venom starts",
        "Spree Mastery (Killing Spree lasts " .. sec(spreeLong) .. " s: " .. n(spreeLong / spreeHit.cd)
          .. " strikes), Endless Dance (Shadow Dance lasts " .. sec(danceLong) .. " s",
        "widens the decoy to " .. n(pulse.radius * (BP + node(12).mods[1].value) / BP)
          .. " and makes distracted enemies take " .. pct(node(12).mods[2].value) .. "% more",
        "Occult Poison (main hand): " .. chance(I.W_OCCULT) .. "% per hit, a dose of " .. perSec(occult)
          .. "% Nature a second, up to " .. n(occult.stackCap) .. ", " .. sec(occult.duration) .. " s, each dose +"
          .. pct(occult.takenBp) .. "% Nature damage taken.",
        "Kidney Shot (finisher): a " .. sec(kidney.stunTicks) .. " s stun on a caster mid-cast in reach, else the "
          .. "healthiest enemy in reach a stun would hold, every " .. sec(kidney.cd) .. " s; Improved Kidney Shot: +"
          .. pct(mod(14174)) .. "% damage to stunned enemies.",
        "Ruthlessness: " .. pct(trig(I.C_RUTHLESSNESS).chance) .. "% of finishers leave " .. pts(I.C_RUTHLESSNESS)
          .. " point. Lethality: +" .. pct(mod(14128)) .. "% builder crit damage.",
        "Adrenaline Rush (Epic): twice the strike speed for " .. sec(arBuff.duration) .. " s, every " .. sec(adr.cd)
          .. " s, once " .. word(adr.minTargets) .. " enemies stand within " .. n(adr.crowdRadius),
        "Flawless Execution: finishers fire at " .. n(flawless) .. " points with " .. n(evi.cost) .. " points' power.",
        "Relentless Strikes: each finisher takes " .. sec(trig(I.C_RELENTLESS).b) .. " s off every builder's cooldown.",
        "Thousand Cuts (Epic): each Rupture tick takes " .. sec(trig(I.C_THOUSAND_CUTS).b)
          .. " s off Backstab and Hemorrhage, at most once per " .. n(trig(I.C_THOUSAND_CUTS).icd) .. " ticks",
        "Initiative: +" .. pts(I.C_INITIATIVE) .. " point per opener, +" .. pts(I.C_INITIATIVE, 2) .. " per Ambush crit.",
        -- Balance: the suite's random gate and the feel limits.
        "at most " .. n(T.randomGate(T.classFile("ROGUE").options)) .. " (`randomGate`)",
        "an alive mean limit of " .. n(feel.aliveMean) .. ", not " .. n(T.Feel.GATES.melee.aliveMean) .. ": Fan of Knives",
        "The ticks with three or more within 28 keep the role's limit of "
          .. n(T.Feel.gates({ feel = { [1] = feel } })[1].limits.crowdTicks) .. "%",
        -- Departures.
        "It is a light, fast clear: " .. pct(fan.power) .. "% every " .. sec(fan.cd) .. " s",
        "The same damage every " .. sec(fan.cd * 3 / 2) .. " s (" .. tenth(fan.power * 3 / 2) .. "%)",
        "**The tower** has " .. n(tower.hp) .. " health with leather's Armor " .. n(tower.armor) .. " and "
          .. pct(tower.mods[1].value) .. "% dodge",
        "the strikes Blade Flurry carries reach " .. n(sin.range) .. ", not a melee strike's " .. n(ambush.range)
          .. ", and its extra hit lands within " .. n(sin.splash) .. " of the target",
        "at a melee strike's " .. n(ambush.range) .. " the extra hit would have to land within "
          .. units(28 / f - ambush.range) .. " of its target",
        "raise Fan of Knives and Deadly Poison's doses " .. pct(fan.rankBp) .. "% a rank, twice the default "
          .. pct(rankDefault) .. "%: at " .. pct(rankDefault) .. "%",
        "Instant Poison procs on " .. chance(I.W_INSTANT) .. "% of hits for " .. pct(instant.power) .. "%, Vile Poisons gives "
          .. pct(mod(16513)) .. "% and Improved Poisons " .. pct(mod(14113)) .. "%.",
        "**Kick** reaches " .. n(kick.range) .. ", not melee range: most roster casts start on the approach, at "
          .. n(fromLo) .. " to " .. n(fromHi),
        "With Kick and Improved Kick's lockout at " .. n(ambush.range) .. ", the value picker wins",
        "Kick comes back every " .. sec(kick.cd) .. " s with a " .. sec(kick.lockTicks) .. " s lockout",
        "Improved Kick takes " .. sec(kick.cd - kickHasted) .. " s off it and adds a " .. sec(kickLock.lockTicks)
          .. " s lockout",
        "**Between the Eyes and Sap** reach " .. n(bte.range),
        "The other openers and Envenom take enemies within " .. n(garrote.range) .. ", Killing Spree's strikes within "
          .. n(spreeHit.range) .. " and Shadow Dance's within " .. n(dance.range) .. ".",
        "**Precision** gives " .. pct(mod(I.C_PRECISION)) .. "% more melee damage",
        "Subtlety's second ring clear: " .. pct(shu.power) .. "% to the " .. n(shu.cap) .. " nearest within "
          .. n(shu.radius) .. " every " .. sec(shu.cd) .. " s, a point per enemy hit",
        "(" .. n(shu.radius) .. " x " .. units(f) .. " = " .. units(shu.radius * f) .. " at the most radius).",
        "A toss that hits several enemies can give more points",
        "than the cap of " .. n(combo.cap) .. " holds",
        "**Blade Flurry** carries each melee strike to " .. word(bfBuff.mods[2].value) .. " more enemy within "
          .. n(sin.splash) .. " of its target. Fan of Knives, an area already, keeps its " .. n(fan.cap) .. " targets.",
        "**Riposte** gives " .. pct(mod(I.C_RIPOSTE)) .. "% dodge, Deflection " .. pct(mod(13713))
          .. "%: a Combat build dodges " .. pct(tower.mods[1].value + mod(I.C_RIPOSTE) + mod(13713)) .. "%.",
        "**Strikes:** Mutilate " .. pct(mut.power) .. "% a hit, Backstab " .. pct(bs.power) .. "% every " .. sec(bs.cd)
          .. " s, Hemorrhage " .. pct(hemo.power) .. "%, Ambush " .. pct(ambush.power) .. "%, Between the Eyes "
          .. pct(bte.power) .. "%, Envenom " .. pct(env.power) .. "%, Riposte " .. pct(riposte.power) .. "% and Rupture "
          .. perSec(rupture) .. "% a second.",
        "**Vanish** comes back every " .. sec(vanish.cd) .. " s",
        "**Aggression** is +" .. pct(mod(18427)) .. "%",
        "**Finishers** fire at " .. n(evi.cost) .. " points with the " .. n(evi.cost) .. "-point values",
        "whose " .. n(flawless) .. "-point finishers keep " .. n(evi.cost) .. "-point power",
        "**Envenom** deals " .. pct(env.power) .. "% and a quarter more per dose on its target",
        "spends the doses: " .. pct(env.power * (BP + deadly.stackCap * mod(I.C_ENVENOM)) / BP) .. "% at "
          .. n(deadly.stackCap) .. " doses",
        "Its poison bonus is a flat +" .. tenth(envBuff.mods[1].value) .. "% chance for " .. sec(envBuff.duration) .. " s.",
        "**Expose Armor** ignores all of an enemy's Armor for " .. sec(exposeSt.duration) .. " s",
        "dealing Ambush's part above the strike (" .. pct(dance.power) .. "%)",
        "**Lingering Venom** re-doses the field " .. sec(node(5).triggers[1].b) .. " s after Venom starts.",
        "**Quietus** reads the shared low-health mark (" .. pct(c.rules.lowHpBp) .. "%)",
      }
      local missing = {}
      for _, p in ipairs(phrases) do
        if not page:find(p, 1, true) then missing[#missing + 1] = p end
      end
      check(#missing == 0, "rogue.md does not say:\n" .. table.concat(missing, "\n"))
      check(#phrases >= 80, "phrases: " .. #phrases)
      local overview = T.readFile(T.root .. "/docs/classes.md")
      check(overview:find("| Rogue | leather | " .. n(tower.hp) .. " / " .. n(tower.armor) .. " |", 1, true),
        "docs/classes.md: the Rogue's health and Armor")
    end },

    { "every Rogue card's name, face and note fits one draft line of 36", function()
      local keys, L = T.localeKeys()
      local shared, n = {}, 0
      for _, c in ipairs(ns.Content.shared.cards) do shared[c.id] = true end
      local function fits(key, text)
        n = n + 1
        check(#text <= 36, ("%s %q is %d characters, over 36"):format(key, text, #text))
      end
      for _, c in ipairs(ns.Content.sets.ROGUE.cards) do
        if not shared[c.id] then
          check(keys["CARD_" .. c.id .. "_FACE"], c.id .. " has a face")
          for _, k in ipairs({ "", "_FACE", "_NOTE" }) do
            local s = keys["CARD_" .. c.id .. k]
            if s then fits("CARD_" .. c.id .. k, s.text) end
          end
          fits("Rank face " .. c.id, L.RANK_FACE_FMT:format(L["CARD_" .. c.id], "IV"))
        end
      end
      for key, v in pairs(keys) do
        if key:match("^ABILITY_ROGUE_") or key:match("^BRANCH_ROGUE_") then fits(key, v.text) end
      end
      check(n >= 3 * 47, "every string counted (" .. n .. ")")
    end },

    -- The feel gates fail only when a run misses a limit, so a loosened
    -- limit passes them: this test holds each family's limits as the option
    -- writes them and as the gates read them over the role's defaults.
    { "the feel option holds every family's role and limits: melee, alive mean 18, the role's crowd 40%", function()
      local feel = T.classFile("ROGUE").options.feel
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
        written[#written + 1] = tostring(f) .. " " .. (type(e) == "table" and tostring(e.role) .. " " .. limits(e)
          or tostring(e))
      end
      eq(table.concat(written, "; "), "1 melee aliveMean=18; 2 melee aliveMean=18; 3 melee aliveMean=18",
        "the option as written")
      local read = {}
      for _, g in ipairs(T.Feel.gates({ feel = feel })) do
        read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
      end
      local melee = "melee aliveMax=250 aliveMean=18 crowdTicks=40 nearDamage=60 nearDeaths=60"
      eq(table.concat(read, "; "), "1 " .. melee .. "; 2 " .. melee .. "; 3 " .. melee, "the limits the gates read")
    end },

    { "the slow Rogue tests state their cost to the shards", function()
      local found = 0
      for _, t in ipairs(T.tests) do
        if t.class == "ROGUE" and (t.name:find("always-Skip run loses on waves 8-14 and a random one", 1, true)
          or t.name:find("beyond 28 the Rogue strikes only", 1, true)) then
          found = found + 1
          check((t.cost or T.DEFAULT_COST) >= 3, t.name .. " states a cost of " .. tostring(t.cost))
        end
      end
      eq(found, 2, "both found")
    end },
  },
}
