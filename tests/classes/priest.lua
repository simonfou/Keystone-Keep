-- The Priest's tests: options for the generic class tests, and its own
-- tests: its kit on the roster, cards, tree, locale strings and page. See
-- docs/classes.md and docs/classes/priest.md.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local check, eq, own = T.check, T.eq, T.own

-- Ids the tests read, from Content/Priest.lua.
local SMITE, SILENCE, SHIELD_CAST, PENANCE_BOLT, PENITENCE_VOLLEY, SEAR_PULSE = 5001, 5002, 5011, 5020, 5006, 5010
local ULT_HALO, HALO_RETURN = 5007, 5008
local PAIN, HOLY_NOVA, HOLY_FIRE, CHASTISE, TENDRIL_GRIP, DOMINATE = 5021, 5040, 5041, 5042, 5004, 5064
local FOCUS_BUFF, PENITENCE_BUFF = 5450, 5452
local C_PENANCE, C_PAIN, C_STARSHARDS, C_NOVA, C_CHASTISE, C_MIND_BLAST = 402174, 589, 10797, 15237, 1277331, 8092
local C_SHADOWGUARD, C_FEEDBACK, C_MENDING, C_SHADOWFORM, C_INNER_FOCUS = 18137, 13896, 401859, 15473, 14751
local C_HOLY_FIRE, C_SEARING, C_REACH, C_MIND_CONTROL, C_FLASH = 14914, 14909, 27789, 605, 1277455
local C_AEGIS, C_MARTYRDOM, C_WARDING, C_EMBRACE = 431622, 14531, 402000, 15286
local C_POWER_IN_LIGHT, C_WEAVING, C_PLAGUE, C_CONTAGION, C_SW_DEATH = 1309969, 15257, 2944, 1309950, 1309595
local C_MIND_FLAY, C_IMP_FLAY, C_SMITE, C_SHADOW_REACH, C_FURY = 15407, 1225139, 585, 17322, 18530
local ULT_SEAR, STARSHARDS = 5009, 5022
-- Roster enemies (Content/Roster.lua), by index: the forager, the hunter
-- (a spear bolt from 58), the skeleton (Armor 25) and the banshee (a bolt
-- from 50).
local R_FORAGER, R_HUNTER, R_SKELETON, R_BANSHEE = 1, 3, 6, 9
local FLASH, MIND_FLAY, MIND_BLAST, SW_DEATH, PLAGUE = 5045, 5060, 5062, 5066, 5061
local ULT_PENITENCE, REFLECTION, AEGIS_BURST, SHADOWGUARD_ZAP, MENDING_BOLT = 5005, 5012, 5027, 5024, 5044
local ST_FIRE, ST_PLAGUE, ST_WEAVE = 5401, 5402, 5405
local SHIELD, WEAKENED_SOUL, SEAR_BUFF, AEGIS = 5454, 5455, 5453, 5502
local BLACKOUT_STUN, SCREAM, FEEDBACK, POWER_INFUSION, INFUSION_BUFF = 5063, 5065, 5025, 5026, 5451
local C_BLACKOUT, C_EARLY_DEMISE, C_SCREAM = 15326, 1310076, 8122
local ST_PAIN, ST_STAR, ST_FLASH = 5400, 5403, 5404
local INNER_FOCUS, SHADOWGUARD = 5500, 5501
local World, Abil, Buff = Sim.World, Sim.Abil, Sim.Buff
local BP, SUB = D.BP, World.SUB
local function n0(v) return ("%.0f"):format(math.floor(v)) end
local function pct(bp) return n0(bp / 100) end
local function sec(t) return t % 20 == 0 and n0(t / 20) or ("%.1f"):format(t / 20) end

local function find(list, id)
  for _, e in ipairs(list) do
    if e.id == id then return e end
  end
  error("no entry " .. id)
end

-- The power of the Priest's ability id, in bp of U.
local function powerOf(id)
  for _, a in ipairs(ns.Content.sets.PRIEST.abilities) do
    if a.id == id then return a.power end
  end
end

-- What a rank-1 hit of ability id deals, before any modifier.
local function hitOf(id) return math.floor(60 * powerOf(id) / BP) end

-- The Priest on a tower that does not fall, with the given waves (the
-- tough waves by default) and every enemy's health times hpX.
local function content(waves, hpX)
  local c = T.deepCopy(ns.Content.sets.PRIEST)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  T.withToughWaves(c, waves)
  for _, e in ipairs(c.enemies) do e.hp = e.hp * (hpX or 1) end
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
ns.Content.sets.PRIEST_CASE = content(PACK, 1000)

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids) do n = n + 2 ^ (id - 1) end
  return n
end

local function newRun(nodes, ult)
  return Sim.newRun({ seed = 11, keystone = 1, class = "PRIEST_CASE", nodes = bits(nodes or {}), ult = ult or 0 })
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

-- The Priest on a tower that does not fall and never crits, with no wave
-- before tick 100000: the tests park the enemies they need and fire rows
-- by hand.
local AIM = content({ { at = 100000, groups = { { enemy = K.SWARMER, count = 1, every = 1, delay = 0 } } } }, 1000)
AIM.tower.mods = { { stat = D.M_CRIT, value = -10000 } }
ns.Content.sets.PRIEST_AIM = AIM

local function aimRun(nodes, ult, class)
  return Sim.newRun({ seed = 11, keystone = 1, class = class or "PRIEST_AIM", nodes = bits(nodes or {}), ult = ult or 0 })
end

-- The same with the base crit chance (PRIEST_CRIT), and with every hit a
-- crit (PRIEST_SURE).
local CRIT = T.deepCopy(AIM)
CRIT.tower.mods = nil
ns.Content.sets.PRIEST_CRIT = CRIT
local SURE = T.deepCopy(AIM)
SURE.tower.mods = { { stat = D.M_CRIT, value = 9500 } }
ns.Content.sets.PRIEST_SURE = SURE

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

-- Fires the tower's row of ability id by hand. Returns whether it fired,
-- its first target, by enemy slot the hits it dealt, their damage and
-- their crits, and by ability id the shots its triggers fired.
local function fire(w, id)
  Sim.drainEvents(w, function() end)
  local fired, first = Abil.fire(w, T.ownedRow(w, id, w.towerSlot))
  local byId, n, dmg, crit, shots = {}, {}, {}, {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then
      local h = byId[b] or { 0, 0, 0 }
      h[1], h[2], h[3] = h[1] + 1, h[2] + math.floor(v / 2), h[3] + v % 2
      byId[b] = h
    elseif kind == "shot" then
      shots[v] = (shots[v] or 0) + 1
    end
  end)
  for s = 1, w.ent.count do
    local h = byId[w.ent.id[s]]
    if w.ent.team[s] == World.TEAM_ENEMY and h then n[s], dmg[s], crit[s] = h[1], h[2], h[3] end
  end
  return fired, first, n, dmg, crit, shots
end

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
-- 0 when it lacks it.
local function statusOf(w, s, id)
  local base = (s - 1) * World.STATUS_SLOTS
  for k = base + 1, base + World.STATUS_SLOTS do
    local p = w.st.spec[k]
    if p > 0 and w.spec.statuses[p].id == id then
      if w.spec.statuses[p].stackCap > 1 then return w.st.stacks[k] end
      return 1
    end
  end
  return 0
end

local function setHp(w, bp)
  local t = w.towerSlot
  w.ent.hp[t] = math.floor(w.ent.maxHp[t] * bp / BP)
end

local ALL = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }

-- The Priest on the roster, on a tower that does not fall and never
-- crits, with no wave before tick 100000: the roster tests park the
-- roster's enemies and step or fire rows by hand.
local function rosterSet()
  local c = T.deepCopy(ns.Content.sets.PRIEST)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.tower.hp = 2000000
  c.tower.mods = { { stat = D.M_CRIT, value = -10000 } }
  c.waves = { { at = 100000, groups = { { enemy = c.enemies[R_FORAGER].kind, count = 1, every = 1, delay = 90000 } } } }
  return c
end
ns.Content.sets.PRIEST_ROSTER = rosterSet()

-- A run of PRIEST_ROSTER with cards owned in order (a starter first).
local function rosterRun(cards, nodes, ult)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "PRIEST_ROSTER", nodes = bits(nodes or {}), ult = ult or 0 })
  for _, id in ipairs(cards or {}) do own(w, id) end
  return w
end

-- Parks a still enemy of roster enemy e at dist arena units from the
-- tower on ray a (0 by default), with health hp (1000000 by default) or
-- at a wave's scale (waveBp).
local function rpark(w, e, dist, a, hp, waveBp)
  local s = World.spawnEnemy(w, e, a or 0, dist * SUB, waveBp)
  local ent = w.ent
  ent.speed[s] = 0
  if not waveBp then ent.hp[s], ent.maxHp[s] = hp or 1000000, hp or 1000000 end
  w.grid.stale = true
  return s
end

-- Steps w ticks times and counts the firings (shots and areas) by ability
-- id, and by ability id the enemy ids its hits landed on.
local function watch(w, ticks)
  local fired, on = {}, {}
  local tower = w.ent.id[w.towerSlot]
  for _ = 1, ticks do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    local last
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local id
      if kind == "shot" then id = v end
      if kind == "area" then id = b end
      if id then
        last = id
        fired[id] = (fired[id] or 0) + 1
      elseif kind == "hit" and b ~= tower and last then
        on[last] = on[last] or {}
        on[last][b] = true
      end
    end)
  end
  return fired, on
end

local STARTERS = { C_PENANCE, C_HOLY_FIRE, C_MIND_FLAY }
local SHADOW_HIT, MARKS = 2097152, 4194304
local FAMILY = { "Discipline", "Holy", "Shadow" }

-- The page's word for a selector stage's score, and its words for an
-- ability whose first stage keeps elites.
local SCORE = { [D.S_NEAREST] = "nearest", [D.S_FARTHEST] = "farthest", [D.S_HPMAX] = "healthiest" }
local function scoreOf(stage)
  return SCORE[stage.score] or error("no page word for score " .. tostring(stage.score))
end
local function eliteFirst(a)
  return a.sel[1].filter == D.F_ELITE and ", an elite or boss first" or ""
end

-- The ids the page phrases read, in one table.
local ID = {
  AEGIS_BURST = AEGIS_BURST,
  BLACKOUT_STUN = BLACKOUT_STUN,
  CHASTISE = CHASTISE,
  C_BLACKOUT = C_BLACKOUT,
  C_CHASTISE = C_CHASTISE,
  C_CONTAGION = C_CONTAGION,
  C_EARLY_DEMISE = C_EARLY_DEMISE,
  C_EMBRACE = C_EMBRACE,
  C_FURY = C_FURY,
  C_IMP_FLAY = C_IMP_FLAY,
  C_MENDING = C_MENDING,
  C_MIND_FLAY = C_MIND_FLAY,
  C_PENANCE = C_PENANCE,
  C_POWER_IN_LIGHT = C_POWER_IN_LIGHT,
  C_REACH = C_REACH,
  C_SEARING = C_SEARING,
  C_SHADOWFORM = C_SHADOWFORM,
  C_SHADOWGUARD = C_SHADOWGUARD,
  C_SHADOW_REACH = C_SHADOW_REACH,
  C_WARDING = C_WARDING,
  DOMINATE = DOMINATE,
  FEEDBACK = FEEDBACK,
  FLASH = FLASH,
  FOCUS_BUFF = FOCUS_BUFF,
  INFUSION_BUFF = INFUSION_BUFF,
  INNER_FOCUS = INNER_FOCUS,
  MENDING_BOLT = MENDING_BOLT,
  MIND_BLAST = MIND_BLAST,
  MIND_FLAY = MIND_FLAY,
  PAIN = PAIN,
  PENITENCE_BUFF = PENITENCE_BUFF,
  PENITENCE_VOLLEY = PENITENCE_VOLLEY,
  PLAGUE = PLAGUE,
  POWER_INFUSION = POWER_INFUSION,
  SCREAM = SCREAM,
  SEAR_BUFF = SEAR_BUFF,
  SEAR_PULSE = SEAR_PULSE,
  SHADOWGUARD = SHADOWGUARD,
  SHADOWGUARD_ZAP = SHADOWGUARD_ZAP,
  SHIELD = SHIELD,
  STARSHARDS = STARSHARDS,
  ST_FIRE = ST_FIRE,
  ST_FLASH = ST_FLASH,
  ST_PAIN = ST_PAIN,
  ST_PLAGUE = ST_PLAGUE,
  ST_STAR = ST_STAR,
  ST_WEAVE = ST_WEAVE,
  SW_DEATH = SW_DEATH,
  TENDRIL_GRIP = TENDRIL_GRIP,
  WEAKENED_SOUL = WEAKENED_SOUL,
}

-- The page's phrases on the family cards, the shield, the ward and the
-- ultimates, each read from set c.
local function familyPhrases(c, pen, smite, nova, si, fireA, tower)
  local function ab(id) return find(c.abilities, id) end
  local function stat(id) return find(c.statuses, id) end
  local function buff(id) return find(c.buffs, id) end
  local function card(id) return find(c.cards, id) end
  local function trig(id, k) return card(id).triggers[k or 1] end
  local function mod(id, k) return card(id).mods[k or 1] end
  local WORD = { "One", "Two", "Three" }
  local pain, sPain, sFire = ab(ID.PAIN), stat(ID.ST_PAIN), stat(ID.ST_FIRE)
  local sPlague, sStar = stat(ID.ST_PLAGUE), stat(ID.ST_STAR)
  local shield, soul = buff(ID.SHIELD), buff(ID.WEAKENED_SOUL)
  local guard, feed, pi = ab(ID.SHADOWGUARD_ZAP), ab(ID.FEEDBACK), ab(ID.POWER_INFUSION)
  local chas, flash, mend = ab(ID.CHASTISE), ab(ID.FLASH), ab(ID.MENDING_BOLT)
  local flay, blast, death = ab(ID.MIND_FLAY), ab(ID.MIND_BLAST), ab(ID.SW_DEATH)
  local dom, scream = ab(ID.DOMINATE), ab(ID.SCREAM)
  local ward = c.wards[1]
  local grip = ab(ID.TENDRIL_GRIP)
  local reach = mod(ID.C_REACH).value
  local shadowReach = mod(ID.C_SHADOW_REACH).value
  local function widen(v, bp, k) return n0(v * (BP + k * bp) / BP) end
  eq(find(c.counters, ID.INNER_FOCUS).cap .. " " .. buff(ID.FOCUS_BUFF).charges, "3 3", "every third cast, three crits")
  eq(ab(ID.PENITENCE_VOLLEY).power, pen.power, "a volley is one Penance bolt")
  eq(ab(ID.PENITENCE_VOLLEY).cd .. " " .. ab(ID.SEAR_PULSE).cd, "20 20", "the ultimates fire each second")
  return {
    "3 Holy bolts of " .. pct(pen.power) .. "% every " .. pen.cd .. " ticks, at 0, " .. trig(ID.C_PENANCE, 1).b
      .. " and " .. trig(ID.C_PENANCE, 2).b .. " ticks",
    "a " .. FAMILY[card(589).family] .. " and " .. FAMILY[card(589).family2] .. " card. " .. pct(sPain.power)
      .. "% Shadow every " .. sPain.period .. " ticks for " .. sPain.duration .. ", cooldown " .. pain.cd .. ", on the "
      .. scoreOf(pain.sel[1]) .. " enemy within " .. n0(pain.range) .. " without it",
    "+" .. pct(mod(ID.C_POWER_IN_LIGHT).value) .. "% per pick to Smite, Penance and Ultimate Penitence's volleys on a "
      .. "target of the pain mark. " .. WORD[card(ID.C_POWER_IN_LIGHT).maxPicks] .. " picks at most.",
    "+" .. pct(mod(1225132).value) .. "% spell damage per pick",
    n0(sStar.duration / sStar.period * sStar.power / 100) .. "% Arcane over " .. sStar.duration .. " ticks ("
      .. n0(sStar.duration / sStar.period) .. " ticks of " .. ("%.2f"):format(sStar.power / 100) .. "%)",
    scoreOf(ab(ID.STARSHARDS).sel[1]) .. " enemy within " .. n0(ab(ID.STARSHARDS).range) .. ", every "
      .. ab(ID.STARSHARDS).cd .. " ticks",
    "all it absorbed (" .. n0(shield.shieldPower * c.unit / BP) .. " at most) bursts on every enemy within "
      .. n0(ab(ID.AEGIS_BURST).radius) .. " of the tower",
    "Weakened Soul lasts " .. n0(soul.duration * (BP + mod(ID.C_WARDING).value) / BP) .. " ticks instead of "
      .. soul.duration,
    "It absorbs " .. n0(shield.shieldPower * c.unit / BP) .. " (" .. pct(shield.shieldPower) .. "% of U) for up to "
      .. shield.duration .. " ticks",
    "Weakened Soul, a " .. soul.duration .. "-tick lockout",
    pct(guard.power) .. "% Shadow at an attacker, a melee hit or a bolt, "
      .. find(c.counters, ID.SHADOWGUARD).cap .. " charges, at most once per " .. trig(ID.C_SHADOWGUARD).icd .. " ticks",
    "refilled " .. find(c.counters, ID.SHADOWGUARD).refill .. " ticks after the last is spent",
    pct(feed.power) .. "% Shadow at a casting enemy within " .. n0(feed.range) .. ", every " .. feed.cd
      .. " ticks at most",
    "+" .. pct(buff(ID.INFUSION_BUFF).mods[1].value) .. "% spell damage for " .. buff(ID.INFUSION_BUFF).duration
      .. " ticks, every " .. pi.cd,
    "dropped within " .. n0(ab(5003).range) .. " for " .. ward.life .. " ticks, every " .. ab(5003).cd,
    "Every " .. grip.cd .. " ticks it roots (" .. grip.rootTicks .. " ticks) and taunts (" .. grip.tauntTicks
      .. ") the enemies within " .. n0(grip.radius),
    ("%.1f"):format(ward.hpBp / 100) .. "% of the tower's health (" .. n0(tower.hp * ward.hpBp / BP) .. ")",
    pct(fireA.power) .. "% Holy and a burn of " .. n0(sFire.duration / sFire.period) .. " ticks of "
      .. pct(sFire.power) .. "%, every " .. fireA.cd .. " ticks, within " .. n0(fireA.range) .. eliteFirst(fireA)
      .. ", else the " .. scoreOf(fireA.sel[2]) .. " enemy without the burn.",
    "Halo's burn puts it on too, for " .. sFire.duration .. " ticks after the run's Halo",
    pct(trig(ID.C_SEARING).chance) .. "% per pick to cast a free Holy Nova",
    pct(chas.power) .. "% Holy and a " .. chas.stunTicks .. "-tick stun at the enemy with the most health within "
      .. n0(chas.range) .. ", every " .. chas.cd .. " ticks",
    "each Smite takes " .. trig(ID.C_CHASTISE, 1).b .. " ticks off its cooldown, each Holy Nova "
      .. trig(ID.C_CHASTISE, 2).b,
    "every " .. flash.cd .. " ticks, the " .. flash.cap .. " nearest enemies within " .. n0(flash.radius),
    "stunned for " .. flash.stunTicks .. " ticks and take " .. pct(stat(ID.ST_FLASH).takenBp)
      .. "% more Holy damage for " .. stat(ID.ST_FLASH).duration,
    "+" .. pct(reach) .. "% range for Smite and Holy Fire and +" .. pct(mod(ID.C_REACH, 2).value)
      .. "% radius for Holy Nova per pick, two picks: " .. n0(smite.range) .. " to " .. widen(smite.range, reach, 1)
      .. " and " .. widen(smite.range, reach, 2) .. ", " .. n0(nova.radius) .. " to "
      .. widen(nova.radius, reach, 1) .. " and " .. widen(nova.radius, reach, 2),
    "+" .. pct(mod(14889).value) .. "% Holy crit chance per pick",
    "Smite and Holy Fire cooldowns " .. ("%.0f"):format(100 - 100 * BP / (BP + mod(ID.C_FURY).value)) .. "% shorter",
    "a Holy bolt of " .. pct(mend.power) .. "% at the attacker that bounces to " .. (mend.jumps - 1)
      .. " more within " .. n0(mend.jumpRange) .. ", at most once per " .. trig(ID.C_MENDING).icd .. " ticks",
    "a Holy crit makes Smite ready at once, at most once per " .. trig(431664).icd .. " ticks",
    "3 ticks of " .. pct(flay.power) .. "% Shadow every " .. flay.cd .. " ticks, at 0, " .. trig(ID.C_MIND_FLAY, 1).b
      .. " and " .. trig(ID.C_MIND_FLAY, 2).b .. ", each at the nearest enemy within " .. n0(flay.range)
      .. " with a " .. pct(flay.slowBp) .. "% slow for " .. flay.slowTicks .. " ticks",
    "+" .. pct(mod(ID.C_IMP_FLAY).value) .. "% Mind Flay damage per pick",
    n0(sPlague.duration / sPlague.period) .. " ticks of " .. ("%.1f"):format(sPlague.power / 100)
      .. "% Shadow over " .. sPlague.duration .. " ticks, every " .. ab(ID.PLAGUE).cd .. ", on the "
      .. scoreOf(ab(ID.PLAGUE).sel[1]) .. " enemy within " .. n0(ab(ID.PLAGUE).range) .. " without it.",
    "to the " .. trig(ID.C_CONTAGION).b .. " nearest enemies within " .. trig(ID.C_CONTAGION).c .. " that lack it",
    "a stack of +" .. pct(stat(ID.ST_WEAVE).takenBp) .. "% Shadow damage taken for " .. stat(ID.ST_WEAVE).duration
      .. " ticks, " .. stat(ID.ST_WEAVE).stackCap .. " stacks at most",
    pct(blast.power) .. "% Shadow every " .. blast.cd .. " ticks" .. eliteFirst(blast) .. ".",
    pct(death.power) .. "% Shadow every " .. death.cd .. " ticks at the enemy with the least health among those at or "
      .. "under " .. pct(c.rules.lowHpBp) .. "%. A target that lives costs the tower " .. pct(death.hpCostBp)
      .. "% of its health; the cast waits while paying would leave the tower under " .. pct(death.hpFloorBp) .. "%.",
    "+" .. pct(mod(ID.C_EARLY_DEMISE).value) .. "% crit chance for Shadow Word: Death",
    "+" .. pct(shadowReach) .. "% range for Shadow spells (Mind Flay " .. widen(flay.range, shadowReach, 1)
      .. ", Silence " .. widen(si.range, shadowReach, 1) .. ")",
    pct(trig(ID.C_BLACKOUT).chance) .. "% per pick to stun its target for " .. ab(ID.BLACKOUT_STUN).stunTicks
      .. " ticks. It is offered once the run owns " .. (card(ID.C_BLACKOUT).needsCard == ID.C_MIND_FLAY
      and "Mind Flay" or "?") .. ",",
    pct(mod(ID.C_EMBRACE).value) .. "% of the Shadow damage dealt heals the tower",
    "+" .. pct(mod(ID.C_SHADOWFORM).value) .. "% Shadow damage and Shadow crits at x"
      .. n0((15000 + mod(ID.C_SHADOWFORM, 2).value) / BP),
    "within " .. n0(dom.range) .. " that a stun would take on (never a boss) is stunned for " .. dom.stunTicks
      .. " ticks, every " .. dom.cd,
    "up to " .. scream.cap .. " enemies within " .. n0(scream.radius) .. " are stunned for " .. scream.stunTicks
      .. " ticks, every " .. scream.cd,
    "a Penance bolt at every enemy each second for " .. sec(buff(ID.PENITENCE_BUFF).duration) .. " s",
    "each second for " .. sec(buff(ID.SEAR_BUFF).duration) .. " s, " .. pct(ab(ID.SEAR_PULSE).slowBp) .. "% slow",
  }
end

return {
  options = {
    -- Shadowguard, Prayer of Mending, Divine Aegis and Martyrdom answer
    -- hits on the tower (retaliation); Soul Warding and Vampiric Embrace
    -- keep it standing (defence).
    support = { C_SHADOWGUARD, C_MENDING, C_AEGIS, C_MARTYRDOM, C_WARDING, C_EMBRACE },
    families = { "discipline", "holy", "shadow" },
    -- Every family casts from range, but Holy Nova, the kit's ring clear,
    -- kills most bodies at the ring: each family's far-death limit sits
    -- under its measured share (about 10%), the default 60% being out of
    -- reach on a roster that ends in contact.
    feel = {
      [1] = { role = "ranged", farDeaths = 3 },
      [2] = { role = "ranged", farDeaths = 3 },
      [3] = { role = "ranged", farDeaths = 3 },
    },
  },
  tests = {
    { "two Aura places stand beside the four spell slots", function()
      local w = newRun(ALL, 1)
      own(w, C_PENANCE)
      for _, id in ipairs({ C_PAIN, C_STARSHARDS, C_HOLY_FIRE }) do own(w, id) end
      check(not valid(w, C_MIND_BLAST), "four spells fill the spell slots")
      check(valid(w, C_SHADOWGUARD) and valid(w, C_SHADOWFORM), "an Aura still fits")
      own(w, C_SHADOWGUARD)
      own(w, C_SHADOWFORM)
      check(not valid(w, C_FEEDBACK) and not valid(w, C_MENDING), "two Auras fill the group")
      check(valid(w, C_SHADOWGUARD, 2), "an Aura spell still ranks up")
    end },

    { "Penance fires its three bolts 20 ticks apart, every 12 s", function()
      local w = newRun()
      own(w, C_PENANCE)
      local t = firings(w, 640, PENANCE_BOLT)
      check(#t >= 9, "bolts: " .. #t)
      for k = 0, 2 do
        local c = t[1 + 3 * k]
        eq(t[2 + 3 * k], c + 20, "cast " .. k .. ": second bolt")
        eq(t[3 + 3 * k], c + 40, "cast " .. k .. ": third bolt")
        if k > 0 then eq(c, t[1 + 3 * (k - 1)] + 240, "cast " .. k .. " twelve seconds after the one before") end
      end
    end },

    { "Inner Focus arms three sure crits on every third Penance cast", function()
      local w = newRun()
      own(w, C_PENANCE)
      own(w, C_INNER_FOCUS)
      local casts, arms, ends = {}, {}, {}
      local last = -100
      run(w, 1300, function(kind, a, b, x, y, v, tick)
        if kind == "shot" and v == PENANCE_BOLT and tick > last + 100 then
          casts[#casts + 1] = tick
          last = tick
        elseif kind == "buff" and a == FOCUS_BUFF then
          if b == 1 then arms[#arms + 1] = tick else ends[#ends + 1] = tick end
        end
      end)
      check(#casts >= 6, "casts: " .. #casts)
      eq(arms[1], casts[3], "the third cast arms it")
      eq(arms[2], casts[6], "the sixth cast arms it")
      -- Its charges go to the cast's two later bolts and the next cast's
      -- first.
      eq(ends[1], casts[4], "the third charge goes to the next cast")
    end },

    { "Ultimate Penitence volleys 5 times, 9 with Lasting Penitence", function()
      for _, case in ipairs({ { nodes = { 1 }, volleys = 5 }, { nodes = { 1, 2, 3, 4, 5 }, volleys = 9 } }) do
        local w = newRun(case.nodes, 1)
        own(w, C_PENANCE)
        local t = firings(w, 400, PENITENCE_VOLLEY, function(x)
          if x.tick == 100 then Sim.queueInput(x, "ult") end
        end)
        eq(#t, case.volleys, "volleys with nodes " .. table.concat(case.nodes, ","))
        eq(t[#t] - t[1], 20 * (case.volleys - 1), "one volley a second")
      end
    end },

    { "Mind Sear pulses 6 times, 8 with Dark Inspiration", function()
      for _, case in ipairs({ { nodes = { 11 }, pulses = 6 }, { nodes = { 11, 12, 13, 14, 15 }, pulses = 8 } }) do
        local w = newRun(case.nodes, 11)
        own(w, 15407)
        local t = firings(w, 400, SEAR_PULSE, function(x)
          if x.tick == 100 then Sim.queueInput(x, "ult") end
        end)
        eq(#t, case.pulses, "pulses with nodes " .. table.concat(case.nodes, ","))
      end
    end },

    { "Void Tendrils roots and taunts the pack but never the boss", function()
      local w = newRun({ 1, 16 }, 1)
      own(w, C_HOLY_FIRE)
      local ent, boss = w.ent, 0
      local rooted, taunted, placed = 0, 0, false
      run(w, 2600, function(kind, a, b)
        if kind == "control" and b == 2 then rooted = rooted + 1 end
        if kind == "taunt" then taunted = taunted + 1 end
      end, function(x)
        if boss == 0 and x.cache.bossN > 0 then
          for s = 1, ent.count do
            if ent.alive[s] and ent.team[s] == Sim.World.TEAM_ENEMY
              and Sim.Int.hasBit(x.spec.enemies[ent.spec[s]].flags, D.FLAG_BOSS) then boss = s end
          end
        end
        if boss > 0 and ent.alive[boss] then
          check(ent.rootUntil[boss] <= x.tick + 1, "the boss is never rooted")
          check(ent.tgtSlot[boss] == 0 or ent.tgtSlot[boss] == x.towerSlot, "the boss is never taunted")
          -- At the tower once the boss is near: the pack stands there too.
          local dx, dy = ent.x[boss] - ent.x[x.towerSlot], ent.y[boss] - ent.y[x.towerSlot]
          if not placed and dx * dx + dy * dy < (30 * 256) ^ 2 then
            placed = Sim.queueInput(x, "place", ent.x[x.towerSlot], ent.y[x.towerSlot])
          end
        end
      end)
      check(placed, "the tendrils dropped beside the boss")
      check(rooted > 0 and taunted > 0, ("the pack is held: %d roots, %d taunts"):format(rooted, taunted))
    end },

    { "Divine Hymn readies Holy Nova and Chastise as each wave starts", function()
      local waves = {
        { at = 0, groups = { { enemy = K.SWARMER, count = 6, every = 10, delay = 0 } } },
        { at = 700, groups = { { enemy = K.SWARMER, count = 6, every = 10, delay = 0 } } },
      }
      ns.Content.sets.PRIEST_HYMN = content(waves, 1000)
      for _, case in ipairs({ { nodes = { 6, 7, 8 }, ready = false }, { nodes = { 6, 7, 8, 9 }, ready = true } }) do
        local w = Sim.newRun({ seed = 11, keystone = 1, class = "PRIEST_HYMN", nodes = bits(case.nodes), ult = 6 })
        own(w, C_HOLY_FIRE)
        own(w, C_CHASTISE)
        local fired = {}
        run(w, 702, function(kind, a, b, x, y, v, tick)
          if tick == 700 and ((kind == "shot" and v == CHASTISE) or (kind == "area" and b == HOLY_NOVA)) then
            fired[kind == "shot" and CHASTISE or HOLY_NOVA] = true
          end
        end, function(x)
          -- Both on cooldown as the wave starts.
          if x.tick == 700 then
            for _, id in ipairs({ CHASTISE, HOLY_NOVA }) do x.abl.acc[T.ownedRow(x, id, x.towerSlot)] = 300 * 10000 end
          end
        end)
        eq(fired[CHASTISE] == true, case.ready, "Chastise at the wave's start, nodes " .. table.concat(case.nodes, ","))
        eq(fired[HOLY_NOVA] == true, case.ready, "Holy Nova at the wave's start, nodes " .. table.concat(case.nodes, ","))
      end
      ns.Content.sets.PRIEST_HYMN = nil
    end },

    { "Penance seeks the pain mark over a nearer unmarked enemy", function()
      local w = aimRun()
      own(w, C_PENANCE)
      own(w, C_PAIN)
      local far = park(w, K.SWARMER, 50, 0)
      local _, first = fire(w, PAIN)
      eq(first, far, "Shadow Word: Pain on the only enemy")
      local near = park(w, K.SWARMER, 20, 0)
      _, first = fire(w, PENANCE_BOLT)
      eq(first, far, "the marked enemy, not the nearer one")
      w.ent.x[far] = 80 * World.SUB
      w.grid.stale = true
      _, first = fire(w, PENANCE_BOLT)
      eq(first, near, "the marked one out of range: the nearest")
    end },

    { "Ultimate Penitence's volley deals one Penance bolt", function()
      local w = aimRun({ 1 }, 1)
      own(w, C_PENANCE)
      local s = park(w, K.SWARMER, 30, 0)
      local _, _, _, bolt = fire(w, PENANCE_BOLT)
      Buff.apply(w, w.spec.buffIndex[PENITENCE_BUFF])
      local fired, _, n, volley = fire(w, PENITENCE_VOLLEY)
      check(fired and n[s] == 1, "one volley hit")
      check(bolt[s] > 0 and math.abs(volley[s] - bolt[s]) <= 1,
        ("a volley of %.0f against a bolt of %.0f"):format(volley[s] or 0, bolt[s] or 0))
    end },

    { "Holy Reach: +10% a pick to Smite's and Holy Fire's range and Holy Nova's radius, two picks", function()
      -- Whether Smite and Holy Fire reach an enemy at d, and Holy Nova one
      -- at r, after picks of Holy Reach.
      local function reaches(picks, d, r)
        local w = aimRun()
        own(w, C_HOLY_FIRE)
        for _ = 1, picks do own(w, C_REACH) end
        local far = park(w, K.SWARMER, d, 0)
        local _, smite = fire(w, SMITE)
        local _, holyFire = fire(w, HOLY_FIRE)
        w.ent.alive[far] = false
        w.grid.stale = true
        local near = park(w, K.SWARMER, 0, r)
        local _, _, n = fire(w, HOLY_NOVA)
        return (smite == far and "smite" or "-") .. " " .. (holyFire == far and "fire" or "-") .. " "
          .. (n[near] and "nova" or "-")
      end
      eq(reaches(0, 60, 20), "smite fire nova", "60 and 20 without it")
      eq(reaches(0, 63, 21), "- - -", "not at 63 and 21")
      eq(reaches(1, 66, 22), "smite fire nova", "one pick: 66 and 22")
      eq(reaches(1, 69, 23), "- - -", "not at 69 and 23")
      eq(reaches(2, 72, 24), "smite fire nova", "two picks: 72 and 24")
      local w = aimRun()
      own(w, C_REACH)
      own(w, C_REACH)
      check(not valid(w, C_REACH), "two picks at most")
      local card = find(ns.Content.sets.PRIEST.cards, C_REACH)
      eq(card.abilities, nil, "it adds no ability")
      eq(card.triggers, nil, "and no trigger")
    end },

    { "Searing Light casts at most one free nova per tick", function()
      local w = aimRun({ 6 }, 6)
      own(w, C_HOLY_FIRE)
      for _ = 1, 3 do own(w, C_SEARING) end
      for i = 1, 24 do park(w, K.SWARMER, 6 + i % 12, i - 12) end
      check(Abil.ultimate(w, T.ownedRow(w, ULT_HALO, w.towerSlot)), "Halo burns every enemy at once")
      local nova = T.ownedRow(w, HOLY_NOVA, w.towerSlot)
      local perTick, total, most = {}, 0, 0
      run(w, w.tick + 400, function(kind, a, b, x, y, v, tick)
        if kind == "area" and b == HOLY_NOVA then
          perTick[tick] = (perTick[tick] or 0) + 1
          total = total + 1
          if perTick[tick] > most then most = perTick[tick] end
        end
      end, function(x)
        -- Holy Nova's own casts kept out: every nova counted is free.
        x.abl.acc[nova] = 300 * 10000
      end)
      check(total > 0, "the burn casts free novas")
      eq(most, 1, "free novas in one tick at most")
    end },

    { "Confounding Flash stuns the 8 nearest within 30 that a stun takes", function()
      local w = aimRun()
      own(w, C_FLASH)
      local boss = park(w, K.BOSS, 5, 0)
      local pack = {}
      for i = 1, 10 do pack[i] = park(w, K.SWARMER, 0, 8 + 2 * i) end
      local out = park(w, K.SWARMER, -32, 0)
      check(fire(w, FLASH), "fires")
      local held = 0
      for i = 1, 10 do
        if w.ent.stunUntil[pack[i]] >= w.tick + 60 then held = held + 1 end
      end
      eq(held, 8, "swarmers stunned")
      check(w.ent.stunUntil[pack[9]] <= w.tick and w.ent.stunUntil[pack[10]] <= w.tick, "the nearest 8")
      check(w.ent.stunUntil[boss] <= w.tick, "the boss is skipped")
      check(w.ent.stunUntil[out] <= w.tick, "beyond 30: untouched")
    end },

    { "Mind Control holds the healthiest enemy but never a boss", function()
      local w = aimRun({ 11, 12, 13 }, 11)
      own(w, C_MIND_CONTROL)
      local boss = park(w, K.BOSS, 20, 0)
      local fired, first = fire(w, DOMINATE)
      check(not fired and first == 0, "a boss alone: it waits")
      local g = park(w, K.SWARMER, 30, 0)
      check(w.ent.hp[boss] > w.ent.hp[g], "the boss has the most health")
      fired, first = fire(w, DOMINATE)
      check(fired and first == g, "the swarmer, not the boss")
      check(w.ent.stunUntil[g] >= w.tick + 200, "held 10 s")
    end },

    { "Returning Light hits every enemy again 20 ticks after Halo", function()
      local w = newRun({ 6, 7, 8, 9, 10 }, 6)
      own(w, C_HOLY_FIRE)
      local halo, back = {}, {}
      run(w, 400, function(kind, a, b, x, y, v, tick)
        if kind == "area" and b == ULT_HALO then halo[#halo + 1] = tick end
        if kind == "area" and b == HALO_RETURN then back[#back + 1] = tick end
      end, function(x)
        if x.tick == 100 then Sim.queueInput(x, "ult") end
      end)
      eq(#halo, 1, "Halo once")
      eq(#back, 1, "and back once")
      eq(back[1], halo[1] + 20, "20 ticks later")
    end },

    { "every spell takes the default rank step", function()
      for _, a in ipairs(ns.Content.sets.PRIEST.abilities) do
        eq(a.rankBp, nil, "rank step of " .. a.id)
      end
    end },

    { "Power Word: Shield holds 150; Weakened Soul locks it out 300 ticks, 220 with Soul Warding", function()
      for _, case in ipairs({ { warding = false, lock = 300 }, { warding = true, lock = 220 } }) do
        local w = aimRun()
        own(w, C_PENANCE)
        if case.warding then own(w, C_WARDING) end
        park(w, K.SWARMER, 50, 0)
        run(w, 2)
        local r, ws = bufRow(w, SHIELD), bufRow(w, WEAKENED_SOUL)
        check(r > 0 and ws > 0, "the shield and its lockout")
        eq(w.buf.absorb[r], 150, "absorb")
        local at = w.buf.endAt[r] - 600
        eq(w.buf.endAt[ws] - at, case.lock, "lockout")
        -- The shield runs out; the next comes as the lockout ends.
        w.buf.endAt[r] = w.tick + 1
        local lockEnd = w.buf.endAt[ws]
        run(w, lockEnd + 5)
        r = bufRow(w, SHIELD)
        check(r > 0, "recast")
        eq(w.buf.endAt[r] - 600, lockEnd, "on the tick the lockout ends")
      end
    end },

    { "Divine Aegis bursts what the shield absorbed; Martyrdom frees a Penance on the break", function()
      local w = aimRun()
      own(w, C_PENANCE)
      own(w, C_AEGIS)
      own(w, C_MARTYRDOM)
      local ring = { { 10, 0 }, { -10, 0 }, { 0, 10 }, { 0, -10 }, { 7, 7 }, { -7, 7 }, { 7, -7 }, { -7, -7 } }
      for _, p in ipairs(ring) do
        park(w, K.SWARMER, p[1], p[2])
      end
      local near, far = park(w, K.SWARMER, 0, 22), park(w, K.SWARMER, 0, -27)
      local pen = T.ownedRow(w, PENANCE_BOLT, w.towerSlot)
      local broke, burst, nearDmg, farDmg, bolt = false, 0, 0, 0, false
      Sim.drainEvents(w, function() end)
      while not broke and w.tick < 600 do
        -- Penance cooling until the break.
        if bufRow(w, SHIELD) > 0 then w.abl.acc[pen] = 100 * BP end
        Sim.step(w)
        local evs = {}
        Sim.drainEvents(w, function(kind, a, b, x, y, v)
          evs[#evs + 1] = { kind, a, b, v }
          if kind == "area" and b == AEGIS_BURST then broke = true end
        end)
        if broke then
          for _, e in ipairs(evs) do
            local kind, b, v = e[1], e[3], e[4]
            if kind == "area" and b == AEGIS_BURST then burst = burst + 1 end
            if kind == "shot" and v == PENANCE_BOLT then bolt = true end
            if kind == "hit" and b == w.ent.id[near] then nearDmg = nearDmg + math.floor(v / 2) end
            if kind == "hit" and b == w.ent.id[far] then farDmg = farDmg + math.floor(v / 2) end
          end
        end
      end
      check(broke, "the shield broke")
      eq(bufRow(w, SHIELD), 0, "and is gone")
      eq(burst, 1, "one burst")
      eq(nearDmg, 150, "all it absorbed, to an enemy within 24")
      eq(farDmg, 0, "nothing beyond 24")
      check(bolt, "a free Penance in the break's tick")
    end },

    { "Ultimate Penitence puts up a full shield through Weakened Soul", function()
      local w = aimRun({ 1 }, 1)
      own(w, C_PENANCE)
      park(w, K.SWARMER, 30, 0)
      run(w, 2)
      local r = bufRow(w, SHIELD)
      w.buf.absorb[r] = 10
      check(bufRow(w, WEAKENED_SOUL) > 0, "the lockout holds")
      check(Abil.ultimate(w, T.ownedRow(w, ULT_PENITENCE, w.towerSlot)), "the ultimate fires")
      eq(w.buf.absorb[bufRow(w, SHIELD)], 150, "the shield full again")
    end },

    { "Crystalline Reflection answers melee hits only while the shield holds", function()
      local w = aimRun({ 1, 2, 3 }, 1)
      own(w, C_PENANCE)
      park(w, K.SWARMER, 10, 0)
      local shielded, bare = 0, 0
      run(w, 280, function(kind, a, b, x, y, v, tick)
        if kind == "shot" and v == REFLECTION then
          if tick > 200 then bare = bare + 1 elseif tick < 200 then shielded = shielded + 1 end
        end
      end, function(x)
        -- The shield runs out on tick 200.
        if x.tick == 199 then x.buf.endAt[bufRow(x, SHIELD)] = 200 end
      end)
      check(shielded >= 5, "reflections under the shield: " .. shielded)
      eq(bare, 0, "none without it, under Weakened Soul")
      local w2 = aimRun({ 1, 2, 3 }, 1)
      own(w2, C_PENANCE)
      local s = park(w2, K.SWARMER, 10, 0)
      run(w2, 2)
      local _, _, _, dmg = fire(w2, REFLECTION)
      eq(dmg[s], 12, "20% of U")
    end },

    { "every Holy Nova heals the tower 0.5% of its health", function()
      local w = aimRun()
      own(w, C_HOLY_FIRE)
      park(w, K.SWARMER, 10, 0)
      setHp(w, 5000)
      local before = w.ent.hp[w.towerSlot]
      check(fire(w, HOLY_NOVA), "fires")
      eq(w.ent.hp[w.towerSlot] - before, w.ent.maxHp[w.towerSlot] * 50 / BP, "healed")
    end },

    { "Chastise is in no family: a run that owns a Holy card is offered it at its rarity's weight", function()
      local w = Sim.newRun({ seed = 11, keystone = 1, class = "PRIEST", nodes = 0, ult = 0 })
      local spec = w.spec
      local function cardOf(id) return spec.cards[spec.cardIndex[id]] end
      -- The weights of the draft's candidates, by card id and rank.
      local function weights()
        local d, offers = w.draft, spec.offers
        local k = d.n
        spec.offers = 0
        Sim.Draft.open(w, 1)
        spec.offers = offers
        d.open, d.n, d.offerN = 0, k, 0
        Sim.drainEvents(w, function() end)
        local out, got = {}, w.cache.cand
        for i = 1, got.n do out[spec.cards[got.card[i]].id .. ":" .. got.rank[i]] = got.weight[i] end
        return out
      end
      local chas, searing = cardOf(C_CHASTISE), cardOf(C_SEARING)
      eq(chas.family .. " " .. chas.family2, "0 0", "no family")
      eq(searing.family, cardOf(C_HOLY_FIRE).family, "Searing Light is a Holy card")
      own(w, C_HOLY_FIRE)
      local got = weights()
      eq(got[C_SEARING .. ":0"], spec.rarityWeight[searing.rarity] * spec.familyWeight,
        "a Holy card weighs more beside Holy Fire")
      eq(got[C_CHASTISE .. ":0"], spec.rarityWeight[chas.rarity], "Chastise does not")
      own(w, C_CHASTISE)
      got = weights()
      eq(got[C_CHASTISE .. ":2"], spec.rarityWeight[1], "nor does its Rank card")
    end },

    { "Holy Words: each Smite takes 2 s off Chastise, each Holy Nova 1 s", function()
      local w = aimRun()
      own(w, C_HOLY_FIRE)
      own(w, C_CHASTISE)
      park(w, K.SWARMER, 10, 0)
      local row = T.ownedRow(w, CHASTISE, w.towerSlot)
      w.abl.acc[row] = 500 * BP
      fire(w, SMITE)
      eq(w.abl.acc[row], 460 * BP, "after a Smite")
      fire(w, HOLY_NOVA)
      eq(w.abl.acc[row], 440 * BP, "after a Holy Nova")
    end },

    { "Power in Light: +15% per pick to Smite and Penance on a target of the pain mark", function()
      local w = aimRun()
      own(w, C_PENANCE)
      own(w, C_PAIN)
      own(w, C_POWER_IN_LIGHT)
      local s = park(w, K.SWARMER, 30, 0)
      local _, _, _, a = fire(w, SMITE)
      eq(a[s], 69, "unmarked")
      fire(w, PAIN)
      local _, _, _, b = fire(w, SMITE)
      eq(b[s], 79, "marked")
      own(w, C_POWER_IN_LIGHT)
      own(w, C_POWER_IN_LIGHT)
      local _, _, _, c = fire(w, PENANCE_BOLT)
      eq(c[s], math.floor(hitOf(PENANCE_BOLT) * 145 / 100), "Penance, three picks")
    end },

    { "Shadow Weaving: each Shadow hit adds a stack of +3% Shadow taken, 5 at most", function()
      local w = aimRun()
      own(w, C_MIND_BLAST)
      own(w, C_WEAVING)
      local s = park(w, K.SWARMER, 30, 0)
      local dmg = {}
      for i = 1, 7 do
        local _, _, _, d = fire(w, MIND_BLAST)
        dmg[i] = d[s]
      end
      local blast = hitOf(MIND_BLAST)
      eq(dmg[1], blast, "no stack")
      eq(dmg[2], math.floor(blast * 103 / 100), "one stack")
      eq(dmg[6], math.floor(blast * 115 / 100), "five stacks")
      eq(dmg[7], dmg[6], "still five")
      eq(statusOf(w, s, ST_WEAVE), 5, "stacks")
    end },

    { "Contagion: a dying Plague host passes it to the 2 nearest within 20", function()
      local w = aimRun()
      own(w, C_PLAGUE)
      own(w, C_CONTAGION)
      local host = park(w, K.SWARMER, 10, 0)
      local a, b = park(w, K.SWARMER, 20, 0), park(w, K.SWARMER, 10, 12)
      local c, far = park(w, K.SWARMER, 10, -15), park(w, K.SWARMER, 60, 0)
      local _, first = fire(w, PLAGUE)
      eq(first, host, "the Plague on the host: equal health, the lowest id")
      w.ent.hp[host] = 1
      fire(w, SMITE)
      check(not w.ent.alive[host], "the host died")
      eq(statusOf(w, a, ST_PLAGUE) + statusOf(w, b, ST_PLAGUE), 2, "the two nearest carry it")
      eq(statusOf(w, c, ST_PLAGUE) + statusOf(w, far, ST_PLAGUE), 0, "no one else")
    end },

    -- The ring's bodies die before a dot's first tick: the dots go on the
    -- healthiest enemy in reach, an elite or a boss when one is there.
    { "Shadow Word: Pain and Devouring Plague go on the healthiest enemy in reach without them", function()
      local R = ns.Content.roster
      local enemies = ns.Content.sets.PRIEST.enemies
      local elite
      for i, e in ipairs(enemies) do
        if e.kind == R.kinds.MURKDEEP then elite = i end
      end
      local scale = R.waves[1].scale
      local w = rosterRun({ C_PENANCE, C_PAIN, C_PLAGUE })
      local forager = rpark(w, R_FORAGER, 15, 0, nil, scale)
      local hunter = rpark(w, R_HUNTER, 30, 40, nil, scale)
      local skeleton = rpark(w, R_SKELETON, 50, 80, nil, scale)
      check(w.ent.hp[hunter] > w.ent.hp[skeleton] and w.ent.hp[skeleton] > w.ent.hp[forager], "the bodies' health")
      local _, first = fire(w, PAIN)
      eq(first, hunter, "Pain on the healthiest, neither the nearest nor the farthest")
      _, first = fire(w, PAIN)
      eq(first, skeleton, "the next Pain on the healthiest without it")
      _, first = fire(w, PLAGUE)
      eq(first, hunter, "the Plague on the healthiest")
      local boss = rpark(w, elite, 10, 120, nil, scale)
      _, first = fire(w, PAIN)
      eq(first, boss, "an elite in reach takes it")
      rpark(w, elite, 65, 160, nil, scale)
      _, first = fire(w, PLAGUE)
      eq(first, boss, "never one out of reach")
    end },

    -- Ticks per cast in real runs on the roster: a dot on a ring body dies
    -- with it before its first tick, so the healthiest enemy in reach
    -- takes more of them.
    { "on the roster a Shadow Word: Pain cast lands 0.7 ticks or more in real runs", function()
      local casts, ticks = 0, 0
      local emit, push = Sim.Trigger.emit, World.pushEvent
      local tracked
      Sim.Trigger.emit = function(world, on, row, p, tgt, amount)
        if world == tracked and on == D.ON_DOT and p > 0 and world.spec.statuses[p].id == ST_PAIN then
          ticks = ticks + 1
        end
        return emit(world, on, row, p, tgt, amount)
      end
      World.pushEvent = function(world, kind, a, b, x, y, v)
        if world == tracked and kind == "shot" and v == PAIN and a == world.ent.id[world.towerSlot] then
          casts = casts + 1
        end
        return push(world, kind, a, b, x, y, v)
      end
      local ok, err = pcall(function()
        for i = 201, 208 do
          T.Balance.play(Sim, "PRIEST", "family1", 1, 1000 + 7919 * i, nil, {
            start = function(w) tracked = w end,
            after = function(w)
              if w.draft.open == 0 and w.wave >= 2 and w.card.picks[w.spec.cardIndex[C_PAIN]] == 0 then own(w, C_PAIN) end
            end,
          })
        end
      end)
      Sim.Trigger.emit, World.pushEvent = emit, push
      if not ok then error(err, 0) end
      io.write(("     %d Pain casts, %d ticks: %.2f a cast\n"):format(casts, ticks, ticks / math.max(1, casts)))
      check(casts >= 200, "casts: " .. casts)
      check(ticks * 10 >= casts * 7, ("%d ticks over %d casts, under 0.7 a cast"):format(ticks, casts))
    end },

    { "Shadow Word: Death: a foe under 20% only; a survivor costs 5% of the tower's health, never under 10%", function()
      local w = aimRun()
      own(w, C_SW_DEATH)
      local s = park(w, K.SWARMER, 30, 0)
      local max = w.ent.maxHp[w.towerSlot]
      check(not fire(w, SW_DEATH), "no foe low enough: it waits")
      w.ent.hp[s] = math.floor(w.ent.maxHp[s] * 15 / 100)
      local hp = w.ent.hp[w.towerSlot]
      local fired, first, _, dmg = fire(w, SW_DEATH)
      check(fired and first == s, "the low foe")
      eq(dmg[s], hitOf(SW_DEATH), "a rank-1 hit")
      eq(hp - w.ent.hp[w.towerSlot], max * 500 / BP, "it lived: 5%")
      w.ent.hp[s] = 100
      hp = w.ent.hp[w.towerSlot]
      fire(w, SW_DEATH)
      check(not w.ent.alive[s], "killed")
      eq(w.ent.hp[w.towerSlot], hp, "a kill costs nothing")
      local s2 = park(w, K.SWARMER, 30, 0)
      w.ent.hp[s2] = math.floor(w.ent.maxHp[s2] * 15 / 100)
      setHp(w, 1400)
      check(not fire(w, SW_DEATH), "held while paying would leave the tower under 10%")
      eq(w.ent.hp[w.towerSlot], max * 1400 / BP, "nothing paid")
      setHp(w, 1500)
      check(fire(w, SW_DEATH), "fires at 15%")
      eq(w.ent.hp[w.towerSlot], max * 1000 / BP, "down to exactly 10%")
    end },

    { "Vampiric Embrace heals the tower 10% of Shadow damage", function()
      local w = aimRun()
      own(w, C_MIND_BLAST)
      own(w, C_EMBRACE)
      park(w, K.SWARMER, 30, 0)
      setHp(w, 5000)
      local before = w.ent.hp[w.towerSlot]
      fire(w, MIND_BLAST)
      eq(w.ent.hp[w.towerSlot] - before, math.floor(hitOf(MIND_BLAST) / 10), "a tenth of the hit")
      before = w.ent.hp[w.towerSlot]
      fire(w, SMITE)
      eq(w.ent.hp[w.towerSlot], before, "Holy damage heals nothing")
    end },

    { "Confounding Flash leaves its targets taking 25% more Holy damage", function()
      local w = aimRun()
      own(w, C_FLASH)
      local s = park(w, K.SWARMER, 10, 0)
      local _, _, _, a = fire(w, SMITE)
      fire(w, FLASH)
      local _, _, _, b = fire(w, SMITE)
      eq(a[s], 69, "before")
      eq(b[s], 86, "after")
    end },

    { "Penance holds the action lane ahead of Mind Flay", function()
      local w = newRun()
      own(w, C_PENANCE)
      own(w, C_MIND_FLAY)
      local casts, flays = {}, {}
      local last = -1000
      run(w, 1500, function(kind, a, b, x, y, v, tick)
        if kind == "shot" and v == PENANCE_BOLT and tick > last + 100 then
          casts[#casts + 1] = tick
          last = tick
        elseif kind == "shot" and v == MIND_FLAY then
          flays[#flays + 1] = tick
        end
      end)
      check(#casts >= 5 and #flays > 20, ("both fire: %d casts, %d flays"):format(#casts, #flays))
      for _, c in ipairs(casts) do
        for _, f in ipairs(flays) do
          check(f < c or f >= c + 60, ("a Mind Flay at %d inside Penance's %d"):format(f, c))
        end
      end
    end },

    { "Halo burns every enemy with Holy Fire but a boss", function()
      local w = aimRun({ 6 }, 6)
      own(w, C_HOLY_FIRE)
      local boss, g = park(w, K.BOSS, 30, 0), park(w, K.SWARMER, 20, 0)
      check(Abil.ultimate(w, T.ownedRow(w, ULT_HALO, w.towerSlot)), "Halo")
      eq(statusOf(w, g, ST_FIRE), 1, "the swarmer burns")
      eq(statusOf(w, boss, ST_FIRE), 0, "the boss does not")
    end },

    { "Shadowguard and Prayer of Mending answer ranged hits too", function()
      for _, case in ipairs({ { card = C_SHADOWGUARD, id = SHADOWGUARD_ZAP, nodes = {} },
        { card = C_MENDING, id = MENDING_BOLT, nodes = { 6, 7 } } }) do
        local w = aimRun(case.nodes, #case.nodes > 0 and 6 or 0)
        own(w, case.card)
        park(w, K.ARCHER, 40, 0)
        local t = firings(w, 300, case.id)
        check(#t > 0, "an archer's shot answered: " .. case.id)
      end
    end },

    { "Divine Aegis drafted with a shield up bursts only that shield's absorb", function()
      local w = aimRun()
      own(w, C_PENANCE)
      for _, p in ipairs({ { 10, 0 }, { -10, 0 }, { 0, 10 }, { 0, -10 } }) do park(w, K.SWARMER, p[1], p[2]) end
      local ci = w.spec.counterIndex[AEGIS]
      local most, shields, drafted, burst = 0, 0, false, 0
      -- Shields absorb, break and run out without the card; the card comes
      -- while the fourth holds.
      run(w, 4000, function(kind, a, b, x, y, v)
        if kind == "buff" and a == SHIELD and b == 1 then shields = shields + 1 end
        if kind == "area" and b == AEGIS_BURST then burst = burst + 1 end
      end, function(x)
        if x.ctr.value[ci] > most then most = x.ctr.value[ci] end
        if shields == 4 and not drafted and bufRow(x, SHIELD) > 0 then
          drafted = true
          own(x, C_AEGIS)
        end
        if burst > 0 then x.status = "done" end
      end)
      check(drafted, "four shields: " .. shields)
      check(most <= 150, ("the store never holds more than one shield: %.0f"):format(most))
      eq(burst, 1, "the card's first break bursts")
    end },

    { "Ultimate Penitence's shield starts Divine Aegis's store empty", function()
      local w = aimRun({ 1 }, 1)
      own(w, C_PENANCE)
      own(w, C_AEGIS)
      park(w, K.SWARMER, 30, 0)
      run(w, 2)
      local ci = w.spec.counterIndex[AEGIS]
      w.buf.absorb[bufRow(w, SHIELD)] = 10
      w.ctr.value[ci] = 140
      check(Abil.ultimate(w, T.ownedRow(w, ULT_PENITENCE, w.towerSlot)), "the ultimate fires")
      eq(w.ctr.value[ci], 0, "the store")
      eq(w.buf.absorb[bufRow(w, SHIELD)], 150, "the shield")
    end },

    { "Inner Focus makes the Penance bolts it arms sure crits", function()
      local w = aimRun(nil, nil, "PRIEST_CRIT")
      own(w, C_PENANCE)
      local s = park(w, K.SWARMER, 30, 0)
      local bolt = hitOf(PENANCE_BOLT)
      local crits, plain = 0, 0
      for _ = 1, 40 do
        local _, _, _, _, crit = fire(w, PENANCE_BOLT)
        plain = plain + crit[s]
      end
      check(plain < 10, "without the card, bolts crit at the base chance: " .. plain)
      own(w, C_INNER_FOCUS)
      for _ = 1, 12 do
        Buff.apply(w, w.spec.buffIndex[FOCUS_BUFF])
        local _, _, _, dmg, crit = fire(w, PENANCE_BOLT)
        crits = crits + crit[s]
        eq(dmg[s], math.floor(bolt * 3 / 2), "a crit: 150% of a bolt")
      end
      eq(crits, 12, "every armed bolt crits")
    end },

    { "Shadowform: +15% Shadow and Smite damage, Shadow crits at x2", function()
      local blast = hitOf(MIND_BLAST)
      local formed = math.floor(blast * 115 / 100)
      for _, case in ipairs({ { form = false, blast = math.floor(blast * 3 / 2), smite = 103 },
        { form = true, blast = formed * 2, smite = 118 } }) do
        local w = aimRun({ 11, 12 }, 11, "PRIEST_SURE")
        own(w, C_MIND_BLAST)
        if case.form then own(w, C_SHADOWFORM) end
        local s = park(w, K.SWARMER, 30, 0)
        local _, _, _, a, ca = fire(w, MIND_BLAST)
        local _, _, _, b, cb = fire(w, SMITE)
        check(ca[s] == 1 and cb[s] == 1, "both crit")
        eq(a[s], case.blast, "Mind Blast crit, Shadowform " .. tostring(case.form))
        eq(b[s], case.smite, "Smite crit, Shadowform " .. tostring(case.form))
      end
    end },

    { "Blackout stuns on 4% of Shadow hits per pick", function()
      local w = aimRun()
      own(w, C_MIND_BLAST)
      own(w, C_BLACKOUT)
      local s = park(w, K.SWARMER, 30, 0)
      local function stuns(n)
        local out = 0
        for _ = 1, n do
          w.ent.hp[s] = w.ent.maxHp[s]
          local _, _, _, _, _, shots = fire(w, MIND_BLAST)
          out = out + (shots[BLACKOUT_STUN] or 0)
        end
        return out
      end
      local one = stuns(1000)
      check(one >= 25 and one <= 55, "one pick, about 40 in 1000: " .. one)
      own(w, C_BLACKOUT)
      own(w, C_BLACKOUT)
      local three = stuns(1000)
      check(three >= 95 and three <= 145, "three picks, about 120 in 1000: " .. three)
      local _, _, _, _, _, shots = fire(w, SMITE)
      eq(shots[BLACKOUT_STUN] or 0, 0, "a Holy hit never stuns")
    end },

    { "Psychic Scream stuns at most 5 enemies within 20 for 4 s", function()
      local w = aimRun({ 11, 12, 13, 14 }, 11)
      own(w, C_SCREAM)
      local pack = {}
      for i = 1, 8 do pack[i] = park(w, K.SWARMER, 6 + i, 0) end
      local out = park(w, K.SWARMER, -25, 0)
      check(fire(w, SCREAM), "fires")
      local held = 0
      for i = 1, 8 do
        if w.ent.stunUntil[pack[i]] >= w.tick + 80 then held = held + 1 end
      end
      eq(held, 5, "stunned")
      check(w.ent.stunUntil[pack[1]] >= w.tick + 80 and w.ent.stunUntil[pack[8]] <= w.tick, "the nearest 5")
      check(w.ent.stunUntil[out] <= w.tick, "beyond 20: untouched")
    end },

    { "Prayer of Mending's bolt hits 5 enemies for 115% each", function()
      local w = aimRun({ 6, 7 }, 6)
      own(w, C_MENDING)
      local line = {}
      for i = 1, 7 do line[i] = park(w, K.SWARMER, 15 * i, 0) end
      local _, _, n, dmg = fire(w, MENDING_BOLT)
      local hit = 0
      for i = 1, 7 do
        if n[line[i]] then
          hit = hit + 1
          eq(dmg[line[i]], 69, "115% of U")
        end
      end
      eq(hit, 5, "enemies hit")
    end },

    { "Mind Sear's pulse slows by 50%, a boss by 25%", function()
      local w = aimRun({ 11 }, 11)
      own(w, C_MIND_FLAY)
      local s, boss = park(w, K.SWARMER, 30, 0), park(w, K.BOSS, -30, 0)
      Buff.apply(w, w.spec.buffIndex[SEAR_BUFF])
      check(fire(w, SEAR_PULSE), "pulses")
      eq(w.ent.slowBp[s], 5000, "the swarmer")
      eq(w.ent.slowBp[boss], 2500, "the boss")
      check(w.ent.slowUntil[s] >= w.tick + 25, "for 25 ticks")
    end },

    { "Power in Light raises Ultimate Penitence's volley on a marked target", function()
      local w = aimRun({ 1 }, 1)
      own(w, C_PENANCE)
      own(w, C_PAIN)
      own(w, C_POWER_IN_LIGHT)
      local s = park(w, K.SWARMER, 30, 0)
      local volley = hitOf(PENITENCE_VOLLEY)
      Buff.apply(w, w.spec.buffIndex[PENITENCE_BUFF])
      local _, _, _, a = fire(w, PENITENCE_VOLLEY)
      fire(w, PAIN)
      local _, _, _, b = fire(w, PENITENCE_VOLLEY)
      eq(a[s], volley, "unmarked")
      eq(b[s], math.floor(volley * 115 / 100), "marked: +15%")
    end },

    { "Early Demise gives Shadow Word: Death +30% crit chance", function()
      for _, case in ipairs({ { demise = false, lo = 2, hi = 40 }, { demise = true, lo = 115, hi = 165 } }) do
        local w = aimRun(nil, nil, "PRIEST_CRIT")
        own(w, C_SW_DEATH)
        if case.demise then own(w, C_EARLY_DEMISE) end
        local s = park(w, K.SWARMER, 30, 0)
        local crits = 0
        for _ = 1, 400 do
          w.ent.hp[s] = math.floor(w.ent.maxHp[s] * 15 / 100)
          setHp(w, BP)
          local _, _, _, _, crit = fire(w, SW_DEATH)
          crits = crits + crit[s]
        end
        check(crits >= case.lo and crits <= case.hi,
          ("crits in 400, Early Demise %s: %.0f"):format(tostring(case.demise), crits))
      end
    end },

    { "every card and node face reads its numbers from the data", function()
      local c = ns.Content.sets.PRIEST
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
      -- The name of the card whose spell is ability id.
      local function cardName(id)
        for _, cd in ipairs(c.cards) do
          if cd.abilities and cd.abilities[1] == id then return T.localeKeys()["CARD_" .. cd.id].text end
        end
        error("no card casts " .. id)
      end
      local function n(v) return ("%.0f"):format(math.floor(v)) end
      local function pct(bp) return n(bp / 100) end
      local function sec(t) return n(t / 20) end
      -- A status's damage over its whole duration.
      local function total(s) return pct(s.power * s.duration / s.period) end
      local function trig(cardId, k) return card(cardId).triggers[k or 1] end
      local function mod(cardId, k) return card(cardId).mods[k or 1].value end
      local pain, burn, plague, star = st(ST_PAIN), st(ST_FIRE), st(ST_PLAGUE), st(ST_STAR)
      local flash, weave = st(ST_FLASH), st(ST_WEAVE)
      local soul = bf(WEAKENED_SOUL).duration
      local soulCut = soul - math.floor(soul * (BP + mod(C_WARDING)) / BP)
      local fury = BP - math.floor(BP * BP / (BP + mod(18530)) + 0.5)
      local reach, pil, form = card(C_REACH).mods, card(C_POWER_IN_LIGHT).mods, card(C_SHADOWFORM).mods
      for k = 2, 3 do eq(pil[k].value, pil[1].value, "Power in Light, row " .. k) end
      eq(reach[2].value, reach[1].value, "Holy Reach's range and radius")
      eq(form[3].value, form[1].value, "Shadowform's Smite and Shadow")
      eq(15000 + form[2].value, 2 * BP, "Shadowform: Shadow crits deal double")
      local bolts, flays = #card(C_PENANCE).triggers + 1, #card(C_MIND_FLAY).triggers + 1
      eq(bf(FOCUS_BUFF).charges, bolts, "Inner Focus: a charge per bolt of a cast")
      eq(ab(PENITENCE_VOLLEY).power, ab(PENANCE_BOLT).power, "a volley is one of a cast's bolts")
      eq(ab(SEAR_PULSE).power, ab(MIND_FLAY).power, "a pulse is a Mind Flay tick")
      local ult, sear = bf(PENITENCE_BUFF).duration, bf(SEAR_BUFF).duration
      local longer, longerSear = ult * node(5).mods[1].value / BP, sear * node(15).mods[1].value / BP
      local faces = {
        CARD_585 = pct(ab(SMITE).power) .. "% Holy bolt every " .. sec(ab(SMITE).cd) .. " s",
        CARD_402174 = n(bolts) .. " bolts of " .. pct(ab(PENANCE_BOLT).power) .. "% Holy, every "
          .. sec(ab(PENANCE_BOLT).cd) .. " s",
        CARD_589 = pct(pain.power) .. "% Shadow every " .. sec(pain.period) .. " s for " .. sec(pain.duration) .. " s",
        CARD_1309969 = "+" .. pct(pil[1].value) .. "% Smite, Penance on marked foes",
        CARD_1225132 = "+" .. pct(mod(1225132)) .. "% spell damage",
        CARD_10797 = total(star) .. "% Arcane over " .. sec(star.duration) .. " s, " .. scoreOf(ab(STARSHARDS).sel[1])
          .. " foe",
        CARD_14751 = n(bf(FOCUS_BUFF).charges) .. " sure Penance crits per " .. n(ctr(INNER_FOCUS).cap) .. " casts",
        CARD_431622 = "100% of absorb bursts within " .. n(ab(AEGIS_BURST).radius),
        CARD_402000 = "-" .. sec(soulCut) .. " s Weakened Soul lockout",
        CARD_14531 = "1 free Penance when shield breaks",
        CARD_18137 = pct(ab(SHADOWGUARD_ZAP).power) .. "% Shadow at attackers, " .. n(ctr(SHADOWGUARD).cap)
          .. " charges",
        CARD_13896 = pct(ab(FEEDBACK).power) .. "% Shadow to a caster, every " .. sec(ab(FEEDBACK).cd) .. " s",
        CARD_10060 = "+" .. pct(bf(INFUSION_BUFF).mods[1].value) .. "% spell damage " .. sec(bf(INFUSION_BUFF).duration)
          .. " s, every " .. sec(ab(POWER_INFUSION).cd) .. " s",
        CARD_15237 = pct(ab(HOLY_NOVA).power) .. "% Holy within " .. n(ab(HOLY_NOVA).radius) .. ", every "
          .. sec(ab(HOLY_NOVA).cd) .. " s",
        CARD_14914 = pct(ab(HOLY_FIRE).power) .. "% Holy plus " .. total(burn) .. "% burn, every "
          .. sec(ab(HOLY_FIRE).cd) .. " s",
        CARD_14909 = pct(trig(C_SEARING).chance) .. "% of Fire ticks cast a free Nova",
        CARD_1277331 = pct(ab(CHASTISE).power) .. "% Holy, " .. ("%.1f"):format(ab(CHASTISE).stunTicks / 20) .. " s stun, every "
          .. sec(ab(CHASTISE).cd) .. " s",
        CARD_1277455 = sec(ab(FLASH).stunTicks) .. " s stun, " .. sec(flash.duration) .. " s +" .. pct(flash.takenBp)
          .. "% Holy taken, on " .. n(ab(FLASH).cap),
        CARD_27789 = "+" .. pct(reach[1].value) .. "% range and Holy Nova radius",
        CARD_14889 = "+" .. pct(mod(14889)) .. "% Holy crit chance",
        CARD_18530 = "-" .. pct(fury) .. "% Smite and Holy Fire cooldown",
        CARD_401859 = pct(ab(MENDING_BOLT).power) .. "% Holy, " .. n(ab(MENDING_BOLT).jumps) .. " targets, when hit, "
          .. sec(trig(C_MENDING).icd) .. " s",
        CARD_431664 = "1 Smite reset per Holy crit, " .. n(20 / trig(431664).icd) .. "/s max",
        CARD_15407 = n(flays) .. " ticks of " .. pct(ab(MIND_FLAY).power) .. "% Shadow, " .. pct(ab(MIND_FLAY).slowBp)
          .. "% slow",
        CARD_1225139 = "+" .. pct(mod(1225139)) .. "% Mind Flay damage",
        CARD_2944 = total(plague) .. "% Shadow over " .. sec(plague.duration) .. " s, every " .. sec(ab(PLAGUE).cd)
          .. " s",
        CARD_1309950 = n(trig(C_CONTAGION).b) .. " jumps of the Plague on death",
        CARD_15257 = "+" .. pct(weave.takenBp) .. "% Shadow taken per stack, max " .. n(weave.stackCap),
        CARD_8092 = pct(ab(MIND_BLAST).power) .. "% Shadow, every " .. sec(ab(MIND_BLAST).cd) .. " s",
        CARD_1309595 = pct(ab(SW_DEATH).power) .. "% Shadow to a foe under " .. pct(c.rules.lowHpBp) .. "%",
        CARD_1310076 = "+" .. pct(mod(C_EARLY_DEMISE)) .. "% Shadow Word: Death crit chance",
        CARD_17322 = "+" .. pct(mod(17322)) .. "% Shadow spell range",
        CARD_15326 = pct(trig(C_BLACKOUT).chance) .. "% of Shadow hits stun " .. sec(ab(BLACKOUT_STUN).stunTicks) .. " s",
        CARD_15286 = pct(mod(C_EMBRACE)) .. "% of Shadow damage heals the tower",
        CARD_15473 = "+" .. pct(form[1].value) .. "% Shadow, Smite; " .. n((15000 + form[2].value) / BP)
          .. "x Shadow crits",
        CARD_605 = sec(ab(DOMINATE).stunTicks) .. " s stun, healthiest non-boss",
        CARD_8122 = sec(ab(SCREAM).stunTicks) .. " s stun on " .. n(ab(SCREAM).cap) .. " foes within "
          .. n(ab(SCREAM).radius),
        NODE_PRIEST_1_FACE = "Ultimate: a full Power Word: Shield, then for " .. sec(ult) .. " s a Penance bolt hits every enemy each second (bosses 25%).",
        NODE_PRIEST_3_FACE = "While Power Word: Shield holds, each melee hit on the tower answers with "
          .. pct(ab(REFLECTION).power) .. "% Holy at the attacker.",
        NODE_PRIEST_4_FACE = "The draft can offer Power Infusion: +" .. pct(bf(INFUSION_BUFF).mods[1].value)
          .. "% spell damage for " .. sec(bf(INFUSION_BUFF).duration) .. " s, every " .. sec(ab(POWER_INFUSION).cd)
          .. " s.",
        NODE_PRIEST_5_FACE = "Ultimate Penitence lasts " .. sec(longer) .. " s longer: " .. sec(longer)
          .. " more volleys.",
        NODE_PRIEST_6_FACE = "Ultimate: one hit on every enemy for " .. n(ab(ULT_HALO).power / ab(HOLY_NOVA).power)
          .. " Holy Novas (bosses 25%), and Holy Fire's burn on all but a boss.",
        NODE_PRIEST_11_FACE = "Ultimate: for " .. sec(sear) .. " s, every enemy takes a Mind Flay tick each second"
          .. " and is slowed " .. pct(ab(SEAR_PULSE).slowBp) .. "% (bosses 25%).",
        NODE_PRIEST_13_FACE = "The draft can offer Mind Control: the strongest enemy but a boss is held "
          .. sec(ab(DOMINATE).stunTicks) .. " s.",
        NODE_PRIEST_14_FACE = "The draft can offer Psychic Scream: up to " .. n(ab(SCREAM).cap)
          .. " enemies near the tower are stunned " .. sec(ab(SCREAM).stunTicks) .. " s.",
        NODE_PRIEST_15_FACE = "Mind Sear lasts " .. sec(longerSear) .. " s longer: " .. sec(longerSear)
          .. " more pulses.",
        NODE_PRIEST_9_FACE = "Each wave starts with " .. cardName(node(9).triggers[1].a) .. " and "
          .. cardName(node(9).triggers[2].a) .. " ready.",
        NODE_PRIEST_10_FACE = "Halo sweeps back " .. sec(node(10).triggers[1].b) .. " s later and hits every enemy a "
          .. "second time.",
        NODE_PRIEST_12_FACE = "The draft can offer Shadowform: an Aura of +" .. pct(form[1].value)
          .. "% Shadow and Smite damage and double Shadow crits.",
        NODE_PRIEST_16_FACE = "Click the board to drop tendrils that root and hold the enemies within "
          .. n(ab(TENDRIL_GRIP).radius) .. " for " .. sec(find(c.wards, ab(5003).ward).life) .. " s, bosses aside. Every "
          .. sec(ab(5003).cd) .. " s.",
      }
      -- The tower's own trigger: each Holy Nova heals it.
      local heal
      for _, t in ipairs(c.tower.triggers) do
        if t.ability == HOLY_NOVA then heal = t end
      end
      eq(heal.effect, D.EFF_HEAL, "Holy Nova's heal")
      local notes = {
        CARD_15237_NOTE = "Each nova heals the tower " .. ("%.1f"):format(heal.a / 100) .. "%",
        CARD_1309595_NOTE = "Every " .. sec(ab(SW_DEATH).cd) .. " s; costs " .. pct(ab(SW_DEATH).hpCostBp)
          .. "% if it survives",
        CARD_605_NOTE = "Every " .. sec(ab(DOMINATE).cd) .. " s, within " .. n(ab(DOMINATE).range),
        CARD_8122_NOTE = "Every " .. sec(ab(SCREAM).cd) .. " s; the stun stops casts",
        CARD_27789_NOTE = "Range of Smite and Holy Fire",
        CARD_1309969_NOTE = "Marked: Shadow Word: Pain, Holy Fire",
        CARD_1277331_NOTE = "Smite -" .. sec(trig(C_CHASTISE).b) .. " s, Nova -" .. sec(trig(C_CHASTISE, 2).b)
          .. " s; Dwarf racial",
        CARD_589_NOTE = "Every " .. sec(ab(PAIN).cd) .. " s, on a foe without it",
        CARD_10797_NOTE = "Every " .. sec(ab(STARSHARDS).cd) .. " s; Night Elf racial spell",
        CARD_431622_NOTE = "When Power Word: Shield breaks",
        CARD_1277455_NOTE = "Every " .. sec(ab(FLASH).cd) .. " s; Gnome racial spell",
        CARD_15407_NOTE = "Every " .. sec(ab(MIND_FLAY).cd) .. " s, the nearest within " .. n(ab(MIND_FLAY).range),
        PIP_PRIEST_5501_TIP = "A charge hits an attacker with Shadow; one returns every " .. sec(ctr(SHADOWGUARD).refill) .. " s.",
      }
      eq(trig(C_CHASTISE, 2).a .. " " .. trig(C_CHASTISE, 2).ability, CHASTISE .. " " .. HOLY_NOVA,
        "Holy Nova cuts Chastise")
      local keys = T.localeKeys()
      for _, k in ipairs(T.sortedKeysAny(faces)) do
        local key = k:match("^CARD_") and k .. "_FACE" or k
        eq(keys[key] and keys[key].text, faces[k], key)
      end
      for _, k in ipairs(T.sortedKeysAny(notes)) do eq(keys[k] and keys[k].text, notes[k], k) end
      -- The marked foes are those of the two cards that put the mark on.
      eq(st(ST_PAIN).mark .. " " .. burn.mark, "1 1", "Pain and Holy Fire put the one mark on")
      eq(pil[1].mark, st(ST_PAIN).mark, "the mark Power in Light reads")
    end },

    { "the kit: a cloth tower of 990 health and Armor 20 on the roster; Smite, Silence, Power Word: Shield, Holy Nova", function()
      local c = ns.Content.sets.PRIEST
      local R = ns.Content.roster
      eq(c.tower.hp, 990, "health")
      eq(c.tower.armor, 20, "cloth Armor")
      eq(c.tower.spellSlots, 4, "four spell slots")
      check(c.enemies == R.enemies and c.waves == R.waves, "the roster's enemies and waves")
      check(c.rules == R.rules, "the roster's rules")
      eq(table.concat(c.tower.abilities, " "), table.concat({ SMITE, SILENCE, SHIELD_CAST, HOLY_NOVA }, " "),
        "Smite first, then Silence, Power Word: Shield and Holy Nova")
      local nova = find(c.abilities, HOLY_NOVA)
      eq(nova.radius, 20, "Holy Nova within 20, the contact ring")
      check(nova.cd >= 60 and nova.cd <= 180, "Holy Nova every 3 to 9 s: " .. nova.cd)
      eq(find(c.cards, C_NOVA).kit, 1, "Holy Nova's card is a kit card")
      eq(find(c.cards, C_SMITE).kit, 1, "so is Smite's")
      local starters = {}
      for _, card in ipairs(c.cards) do
        if card.starter == 1 then starters[#starters + 1] = card.id .. ":" .. card.family end
      end
      eq(table.concat(starters, " "), C_PENANCE .. ":1 " .. C_HOLY_FIRE .. ":2 " .. C_MIND_FLAY .. ":3",
        "Penance, Holy Fire and Mind Flay start the three families")
      local w = rosterRun({ C_MIND_FLAY })
      for _, id in ipairs({ SMITE, SILENCE, SHIELD_CAST, HOLY_NOVA }) do
        check(T.ownedRow(w, id, w.towerSlot) > 0, "a row of " .. id .. " from the start")
      end
    end },

    { "the base attack per family: Smite at the nearest within 60; past every reach the tower strikes nothing", function()
      for _, starter in ipairs(STARTERS) do
        local w = rosterRun({ starter })
        local near = rpark(w, R_FORAGER, 50)
        rpark(w, R_FORAGER, 55, 40)
        local fired, on = watch(w, 100)
        check((fired[SMITE] or 0) >= 4, starter .. ": Smite fires: " .. (fired[SMITE] or 0))
        check((on[SMITE] or {})[w.ent.id[near]], starter .. ": at the nearest")
        -- Beyond 72, Penance's reach, nothing strikes; Power Word: Shield
        -- is cast on the tower itself.
        w = rosterRun({ starter })
        rpark(w, R_FORAGER, 75)
        fired = watch(w, 300)
        local any = {}
        for id, k in pairs(fired) do
          if id ~= SHIELD_CAST then any[#any + 1] = id .. "x" .. k end
        end
        eq(table.concat(any, " "), "", starter .. ": nothing fires at an enemy at 75")
        check((fired[SHIELD_CAST] or 0) >= 1, starter .. ": the shield goes up")
      end
      eq(find(ns.Content.sets.PRIEST.abilities, SMITE).range, 60, "Smite reaches 60")
      eq(find(ns.Content.sets.PRIEST.abilities, PENANCE_BOLT).range, 72, "Penance 72")
    end },

    { "every family is ranged: no ability carries the MELEE tag", function()
      local n = 0
      for _, a in ipairs(ns.Content.sets.PRIEST.abilities) do
        n = n + 1
        check((a.tags or 0) % (2 * D.TAG_MELEE) < D.TAG_MELEE, a.id .. " carries no MELEE tag")
      end
      check(n >= 30, "abilities read: " .. n)
    end },

    { "Holy Nova: 50% within 20 every 4 s, every family's ring clear from the first wave", function()
      local w = rosterRun({ C_PENANCE })
      local near, far = rpark(w, R_FORAGER, 15), rpark(w, R_FORAGER, 25, 30)
      local ok, _, n, dmg = fire(w, HOLY_NOVA)
      check(ok, "it fires")
      eq(n[near], 1, "within 20")
      eq(dmg[near], hitOf(HOLY_NOVA), "a rank-1 nova")
      eq(n[far], nil, "nothing at 25")
      for _, starter in ipairs(STARTERS) do
        w = rosterRun({ starter })
        rpark(w, R_FORAGER, 12)
        local fired = watch(w, 400)
        check((fired[HOLY_NOVA] or 0) >= 4, starter .. ": Holy Nova " .. (fired[HOLY_NOVA] or 0))
      end
    end },

    -- The ring clear's rank-1 nova on the first wave's bodies, Armor
    -- included: a forager keeps a sliver that a Smite takes, a skeleton
    -- needs two novas; a rank-II nova kills a forager. The page states the
    -- hits.
    { "Holy Nova's rank-1 hit on a wave-1 forager and a wave-1 skeleton", function()
      local R = ns.Content.roster
      local enemies = ns.Content.sets.PRIEST.enemies
      eq(enemies[R_FORAGER].kind .. " " .. enemies[R_SKELETON].kind, R.kinds.FORAGER .. " " .. R.kinds.SKELETON,
        "the forager's and the skeleton's indices")
      local said = {}
      for _, e in ipairs({ R_FORAGER, R_SKELETON }) do
        local w = rosterRun({ C_PENANCE })
        local s = rpark(w, e, 15, 0, nil, R.waves[1].scale)
        eq(w.ent.maxHp[s] .. " " .. w.ent.armor[s], e == R_FORAGER and "32 0" or "38 25", e .. ": health and Armor")
        local _, _, _, dmg, crit = fire(w, HOLY_NOVA)
        eq(crit[s], 0, "a plain hit")
        said[e] = dmg[s]
        check(w.ent.alive[s], e .. ": it stands")
        if e == R_FORAGER then
          fire(w, SMITE)
          check(not w.ent.alive[s], "a Smite finishes the forager")
        end
      end
      eq(said[R_FORAGER], hitOf(HOLY_NOVA), "the forager takes the whole hit")
      local w = rosterRun({ C_PENANCE })
      own(w, C_NOVA, 2)
      local s = rpark(w, R_FORAGER, 15, 0, nil, R.waves[1].scale)
      local _, _, _, dmg = fire(w, HOLY_NOVA)
      check(not w.ent.alive[s], "a rank-II nova kills a wave-1 forager")
      local page = T.readFile(T.root .. "/docs/classes/priest.md"):gsub("%s+", " ")
      local phrase = ("Holy Nova's rank-1 hit deals %d to a wave-1 forager (32 health) and %d through a wave-1 "
        .. "skeleton's Armor (38 health, Armor 25); a rank-II nova deals %d. The rank-1 ring clear leaves a forager "
        .. "on %d health"):format(said[R_FORAGER], said[R_SKELETON], dmg[s], w.ent.maxHp[s] - said[R_FORAGER])
      check(page:find(phrase, 1, true), "priest.md does not say: " .. phrase)
    end },

    { "Silence: the casting enemy within 60, which covers every cast the roster starts on its way in", function()
      local c = ns.Content.sets.PRIEST
      local si = find(c.abilities, SILENCE)
      eq(si.range, 60, "within 60")
      for _, e in ipairs(c.enemies) do
        if (e.castKind or 0) == D.CAST_BOLT or (e.castKind or 0) == D.CAST_HEAL then
          check((e.castFrom or 0) <= si.range, "kind " .. e.kind .. " casts from " .. tostring(e.castFrom))
        end
      end
      for _, case in ipairs({ { R_HUNTER, 58 }, { R_BANSHEE, 50 } }) do
        local w = rosterRun({ C_PENANCE })
        local s = rpark(w, case[1], case[2])
        check(not fire(w, SILENCE), case[2] .. ": no cast, no Silence")
        w.ent.castEnd[s] = w.tick + 30
        local ok, first = fire(w, SILENCE)
        check(ok and first == s, "at the caster at " .. case[2])
        eq(w.ent.castEnd[s], 0, "its cast stopped")
        eq(w.ent.lockUntil[s], w.tick + si.lockTicks, "and the caster locked out")
      end
      eq(si.lockTicks, 100, "for 5 s")
      eq(si.cd, 400, "every 20 s")
    end },

    { "on the roster Shadowguard and Prayer of Mending answer a melee hit and a bolt", function()
      for _, case in ipairs({ { card = C_SHADOWGUARD, id = SHADOWGUARD_ZAP, nodes = {}, ult = 0 },
        { card = C_MENDING, id = MENDING_BOLT, nodes = { 6, 7 }, ult = 6 } }) do
        -- A forager in contact: its swings.
        local w = rosterRun({ C_PENANCE }, case.nodes, case.ult)
        own(w, case.card)
        local s = rpark(w, R_FORAGER, 10)
        local fired, on = watch(w, 400)
        check((fired[case.id] or 0) >= 1, case.card .. ": a melee hit answered")
        check((on[case.id] or {})[w.ent.id[s]], case.card .. ": at the forager")
        -- A hunter at 50 casts its spear bolt and never reaches the tower.
        w = rosterRun({ C_PENANCE }, case.nodes, case.ult)
        own(w, case.card)
        s = rpark(w, R_HUNTER, 50)
        local bolts = 0
        local tower = w.ent.id[w.towerSlot]
        local answered = false
        for _ = 1, 300 do
          Sim.step(w)
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            if kind == "cast" and a == w.ent.id[s] then bolts = bolts + 1 end
            if (kind == "shot" and v == case.id) then answered = true end
          end)
        end
        check(bolts >= 1, case.card .. ": the hunter's bolts: " .. bolts)
        check(answered, case.card .. ": a bolt answered")
        check(tower == w.ent.id[w.towerSlot], "the tower stands")
      end
    end },

    -- A card that acts on what another brings is offered only once a run
    -- owns it, so that no drafted card does nothing.
    { "a card that needs another's effect is offered only with it", function()
      local function offered(cards, id)
        local w = rosterRun(cards)
        return valid(w, id)
      end
      for _, case in ipairs({
        { C_INNER_FOCUS, C_PENANCE }, { C_MARTYRDOM, C_PENANCE }, { C_SEARING, C_HOLY_FIRE },
        { C_IMP_FLAY, C_MIND_FLAY }, { C_CONTAGION, C_PLAGUE }, { C_EARLY_DEMISE, C_SW_DEATH },
        { C_BLACKOUT, C_MIND_FLAY },
      }) do
        local id, need = case[1], case[2]
        eq(find(ns.Content.sets.PRIEST.cards, id).needsCard, need, id .. " needs " .. need)
        -- A run on a starter that is not the needed card.
        local other = need == C_HOLY_FIRE and C_MIND_FLAY or C_HOLY_FIRE
        check(not offered({ other }, id), id .. ": not without " .. need)
        check(offered({ other, need }, id) or need == C_PENANCE and offered({ C_PENANCE }, id), id .. ": with " .. need)
      end
      check(offered({ C_PENANCE }, C_INNER_FOCUS), "Inner Focus in a Penance run")
      -- Power in Light: Shadow Word: Pain or Holy Fire puts the mark on.
      check(not offered({ C_MIND_FLAY }, C_POWER_IN_LIGHT), "Power in Light: not without a mark")
      check(not offered({ C_PENANCE }, C_POWER_IN_LIGHT), "nor with Penance alone")
      check(offered({ C_MIND_FLAY, C_PAIN }, C_POWER_IN_LIGHT), "with Shadow Word: Pain")
      check(offered({ C_HOLY_FIRE }, C_POWER_IN_LIGHT), "with Holy Fire")
      -- Blackout's stun needs a Shadow hit on a target that lives: the
      -- dots only tick, and Shadow Word: Death's hits kill.
      for _, with in ipairs({ { C_PAIN }, { C_PLAGUE }, { C_PAIN, C_PLAGUE, C_SW_DEATH }, { C_MIND_BLAST } }) do
        local cards = { C_HOLY_FIRE }
        for _, id in ipairs(with) do cards[#cards + 1] = id end
        check(not offered(cards, C_BLACKOUT), "Blackout: not with " .. table.concat(with, " and "))
      end
      check(offered({ C_HOLY_FIRE, C_MIND_FLAY }, C_BLACKOUT), "Blackout: with Mind Flay drafted")
      -- Shadow Weaving, Vampiric Embrace: Shadow damage.
      for _, id in ipairs({ C_WEAVING, C_EMBRACE }) do
        check(not offered({ C_HOLY_FIRE }, id), id .. ": not without Shadow damage")
        check(not offered({ C_PENANCE, C_STARSHARDS }, id), id .. ": nor with Penance and Starshards")
        for _, with in ipairs({ C_PAIN, C_SHADOWGUARD, C_PLAGUE, C_MIND_BLAST, C_SW_DEATH }) do
          check(offered({ C_HOLY_FIRE, with }, id), id .. ": with " .. with)
        end
        check(offered({ C_MIND_FLAY }, id), id .. ": in a Mind Flay run")
      end
      -- The tags follow the data: Shadow damage, and the pain mark.
      local c = ns.Content.sets.PRIEST
      local statusOfId = {}
      for _, st in ipairs(c.statuses) do statusOfId[st.id] = st end
      local hit, marks = {}, {}
      for _, a in ipairs(c.abilities) do
        local st = a.status and statusOfId[a.status]
        local deals = (a.power or 0) > 0 or (st and (st.power or 0) > 0)
        local tags = a.tags or 0
        if Sim.Int.hasBit(tags, SHADOW_HIT) then hit[#hit + 1] = a.id end
        if Sim.Int.hasBit(tags, MARKS) then marks[#marks + 1] = a.id end
        -- The Sear's pulse is the ultimate's: the ultimate carries the tag,
        -- and a rule reads the ultimate's tags. Halo's burn, an ultimate's
        -- passive, puts the mark on in every run that has Halo, but only
        -- for the burn's duration after the run's Halo: too seldom for Power in
        -- Light, which the cards that put the mark on open.
        if a.school == D.SHADOW and deals and a.passive ~= 1 and a.id ~= SEAR_PULSE or a.id == SHADOWGUARD_ZAP then
          check(Sim.Int.hasBit(tags, SHADOW_HIT), a.id .. ": Shadow damage carries the tag")
        end
        if Sim.Int.hasBit(tags, SHADOW_HIT) and a.id ~= ULT_SEAR then
          check(a.school == D.SHADOW and deals, a.id .. ": the tag on Shadow damage only")
        end
        check(Sim.Int.hasBit(tags, MARKS) == (st ~= nil and (st.mark or 0) > 0 and a.passive ~= 1),
          a.id .. ": the mark tag on what puts the mark on")
      end
      eq(table.concat(hit, " "), "5009 5021 5024 5025 5060 5061 5062 5066", "the Shadow damage")
      eq(table.concat(marks, " "), "5021 5041", "Shadow Word: Pain and Holy Fire")
      for _, id in ipairs({ C_WEAVING, C_EMBRACE }) do eq(find(c.cards, id).needs, SHADOW_HIT, id) end
      eq(find(c.cards, C_BLACKOUT).needs, nil, "Blackout needs a card, not a tag")
      eq(find(c.cards, C_POWER_IN_LIGHT).needs, MARKS, "Power in Light")
    end },

    -- The feel gates fail only when a run misses a limit, so a loosened
    -- limit passes them: this test holds each family's limits as the
    -- option writes them and as the gates read them over the role's
    -- defaults.
    { "the feel option holds every family to the ranged role with a far-death limit of 3%", function()
      local feel = T.classFile("PRIEST").options.feel
      local function limits(t)
        local parts = {}
        for _, k in ipairs(T.sortedKeysAny(t)) do
          if k ~= "role" then parts[#parts + 1] = k .. "=" .. tostring(t[k]) end
        end
        return table.concat(parts, " ")
      end
      local written = {}
      for _, f in ipairs(T.sortedKeysAny(feel)) do
        written[#written + 1] = tostring(f) .. " " .. tostring(feel[f].role) .. " " .. limits(feel[f])
      end
      eq(table.concat(written, "; "), "1 ranged farDeaths=3; 2 ranged farDeaths=3; 3 ranged farDeaths=3",
        "the option as written")
      local read = {}
      for _, g in ipairs(T.Feel.gates({ feel = feel })) do
        read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
      end
      eq(table.concat(read, "; "), "1 ranged aliveMax=250 farDeaths=3; 2 ranged aliveMax=250 farDeaths=3; "
        .. "3 ranged aliveMax=250 farDeaths=3", "the limits the gates read")
      eq(T.classFile("PRIEST").options.feelSets, nil, "every gate plays the Priest's own set")
    end },

    -- The page's numbers, each read from the data, so that a change to the
    -- data shows on the page.
    { "priest.md states the kit, the cards, the ward, the ultimates and the feel limits as the data holds them", function()
      local c = ns.Content.sets.PRIEST
      local function ab(id) return find(c.abilities, id) end
      local tower = c.tower
      local nova, smite, si, pen, fireA = ab(HOLY_NOVA), ab(SMITE), ab(SILENCE), ab(PENANCE_BOLT), ab(HOLY_FIRE)
      local heal
      for _, t in ipairs(tower.triggers) do
        if t.ability == HOLY_NOVA then heal = t end
      end
      local feel = T.classFile("PRIEST").options.feel
      local page = T.readFile(T.root .. "/docs/classes/priest.md"):gsub("%s+", " ")
      local phrases = {
        "**Tower**: " .. n0(tower.hp) .. " health, Armor " .. n0(tower.armor) .. ".",
        "**Smite**, the base attack of every family: " .. pct(smite.power) .. "% Holy every " .. smite.cd
          .. " ticks at the nearest enemy within " .. n0(smite.range) .. ".",
        "No Priest spell aimed at an enemy reaches past " .. n0(pen.range) .. " (Penance)",
        "**Holy Nova**, the ring clear of every family: " .. pct(nova.power) .. "% Holy to every enemy within "
          .. n0(nova.radius) .. " of the tower, every " .. nova.cd .. " ticks, from the first wave.",
        "heals the tower " .. ("%.1f"):format(heal.a / 100) .. "% of its health",
        "every " .. si.cd .. " ticks, the casting enemy within " .. n0(si.range) .. " whose cast ends first loses its cast and cannot cast for "
          .. si.lockTicks .. " ticks",
        "**Penance** (starter): 3 Holy bolts of " .. pct(pen.power) .. "% every " .. pen.cd .. " ticks",
        "within " .. n0(pen.range) .. ", each at the nearest enemy that carries the pain mark",
        "**Holy Fire** (starter): " .. pct(fireA.power) .. "% Holy",
        "**Penance**'s bolts deal " .. pct(pen.power) .. "%",
        "a far-death limit of " .. feel[1].farDeaths .. "%",
        "kit card " .. C_NOVA .. " of the Holy family",
        "kit card " .. C_SMITE .. " of the Holy family",
      }
      for _, p in ipairs(familyPhrases(c, pen, smite, nova, si, fireA, tower)) do phrases[#phrases + 1] = p end
      -- The shield's absorb, the rank step, the roster's cast distances.
      local shield = find(c.buffs, SHIELD)
      local absorb = n0(shield.shieldPower * c.unit / BP)
      phrases[#phrases + 1] = "no Rank cards: the absorb stays " .. absorb .. " for the whole run"
      local steps = {}
      for _, a in ipairs(Sim.compile(c).abilities) do steps[a.rankBp] = true end
      local step = next(steps)
      eq(next(steps, step), nil, "one rank step for every Priest spell")
      phrases[#phrases + 1] = "Every Priest spell takes the default rank step: +" .. pct(step)
        .. "% of its rank-1 power per rank."
      local from = {}
      for _, e in ipairs(c.enemies) do
        if (e.castKind or 0) == D.CAST_BOLT or (e.castKind or 0) == D.CAST_HEAL then from[e.castFrom] = true end
      end
      local near, far = math.huge, 0
      for d in pairs(from) do near, far = math.min(near, d), math.max(far, d) end
      phrases[#phrases + 1] = "(from " .. near .. " and " .. far .. " out)"
      phrases[#phrases + 1] = "**Silence** reaches " .. n0(si.range) .. ": the roster casts from " .. near .. " and "
        .. far .. " on its way in."
      -- The tree table, row by row: branch and cost from the data, and the
      -- numbers of nodes 3, 5, 10 and 15.
      local node = {}
      for _, nd in ipairs(c.tree) do node[nd.id] = nd end
      local ult, sear = find(c.buffs, PENITENCE_BUFF).duration, find(c.buffs, SEAR_BUFF).duration
      local function longer(d, id) return math.floor(d * (BP + node[id].mods[1].value) / BP) end
      local effects = {
        [1] = "Ultimate Penitence | the ultimate; its cast puts up a full Power Word: Shield, Weakened Soul or not",
        [2] = "Feedback | opens the card",
        [3] = "Crystalline Reflection | while the shield holds, each melee hit on the tower answers with "
          .. pct(find(c.abilities, REFLECTION).power) .. "% Holy at the attacker",
        [4] = "Power Infusion | opens the card",
        [5] = "Lasting Penitence | " .. n0((longer(ult, 5) - ult) / 20) .. " more volleys (+"
          .. pct(node[5].mods[1].value) .. "% to the ultimate's window)",
        [6] = "Halo | the ultimate, with Holy Fire's burn on all but a boss",
        [7] = "Prayer of Mending | opens the card",
        [8] = "Surge of Light | opens the card",
        [9] = "Divine Hymn | Holy Nova and Chastise ready as each wave starts",
        [10] = "Returning Light | Halo hits every enemy again " .. node[10].triggers[1].b .. " ticks later",
        [11] = "Mind Sear | the ultimate",
        [12] = "Shadowform | opens the card",
        [13] = "Mind Control | opens the card",
        [14] = "Psychic Scream | opens the card",
        [15] = "Dark Inspiration | " .. n0((longer(sear, 15) - sear) / 20) .. " more pulses (window " .. sear .. " to "
          .. longer(sear, 15) .. " ticks)",
        [16] = "Void Tendrils | the placeable, after any ultimate",
      }
      eq(#c.tree, 16, "sixteen nodes")
      for id = 1, 16 do
        phrases[#phrases + 1] = "| " .. id .. " | " .. (node[id].branch and FAMILY[node[id].branch] or "root") .. " | "
          .. node[id].cost .. " | " .. effects[id] .. " |"
      end
      -- The departures' numbers.
      local feed, star, scream, flash = find(c.abilities, FEEDBACK), find(c.abilities, STARSHARDS),
        find(c.abilities, SCREAM), find(c.abilities, FLASH)
      local dom, grip = find(c.abilities, DOMINATE), find(c.abilities, TENDRIL_GRIP)
      local flayCard = find(c.cards, C_MIND_FLAY)
      for _, p in ipairs({
        "**Feedback** is a strike on a casting enemy with a " .. feed.cd .. "-tick cooldown",
        "cooldowns (" .. star.cd .. ", " .. feed.cd .. ", " .. scream.cd .. " and " .. flash.cd .. " ticks), **Mind "
          .. "Control**'s range (" .. n0(dom.range) .. ") and Confounding Flash's radius (" .. n0(flash.radius) .. ")",
        "Mind Flay's ticks land at 0, " .. flayCard.triggers[1].b .. " and " .. flayCard.triggers[2].b .. " of each cycle",
        "**Holy Nova**'s heal is " .. ("%.1f"):format(heal.a / 100) .. "% of the tower's health per nova",
        "**Crystalline Reflection** strikes back for " .. pct(find(c.abilities, REFLECTION).power) .. "% of U",
        "**Shadowguard** answers one attack per " .. find(c.cards, C_SHADOWGUARD).triggers[1].icd .. " ticks",
        "**Psychic Scream** stuns up to " .. scream.cap .. " for " .. scream.stunTicks .. " ticks",
        "a root already taken can last up to " .. grip.rootTicks .. " ticks after the ward is gone",
      }) do
        phrases[#phrases + 1] = p
      end
      local missing = {}
      for _, p in ipairs(phrases) do
        if not page:find(p, 1, true) then missing[#missing + 1] = p end
      end
      check(#missing == 0, "priest.md does not say:\n" .. table.concat(missing, "\n"))
      eq(feel[1].farDeaths .. " " .. feel[2].farDeaths, feel[3].farDeaths .. " " .. feel[3].farDeaths,
        "one far-death limit for the three families")
      local overview = T.readFile(T.root .. "/docs/classes.md")
      check(overview:find("| Priest | cloth | " .. n0(tower.hp) .. " / " .. n0(tower.armor) .. " |", 1, true),
        "docs/classes.md: the Priest's health and Armor")
    end },

    -- A node's face is the tree tooltip's text, which wraps; every other
    -- string here shows on one line.
    { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
      local MAX = 36
      local keys, L = T.localeKeys()
      local spec = Sim.compile(ns.Content.sets.PRIEST)
      local mine, long, checked = {}, {}, 0
      local function fits(key, text)
        checked = checked + 1
        if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
      end
      for key, v in pairs(keys) do
        if v.file == "Locales/enUS_Priest.lua" then
          local id = tonumber(key:match("^CARD_(%d+)") or "")
          if id then mine[id] = true end
          if id or key:match("^NODE_PRIEST_%d+$") or key:match("^ABILITY_PRIEST_") or key:match("^BRANCH_PRIEST_")
            or key == "PLACE_PRIEST" or key == "CLASS_PRIEST" then
            fits(key, v.text)
          end
        end
      end
      local ROMAN = { "I", "II", "III", "IV" }
      for c = 1, spec.cardN do
        local card = spec.cards[c]
        if mine[card.id] and card.hidden == 0 and card.kind == D.CARD_SPELL and card.maxRank > 1 then
          local name = L["CARD_" .. card.id]
          fits("Rank " .. card.id, name .. " " .. ROMAN[card.maxRank])
          fits("Rank face " .. card.id, L.RANK_FACE_FMT:format(name, ROMAN[card.maxRank]))
        end
      end
      table.sort(long)
      check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
      for _, key in ipairs({ "CARD_431622_FACE", "CARD_15237_NOTE", "CARD_1309969_NOTE", "ABILITY_PRIEST_5011" }) do
        check(keys[key] and keys[key].file == "Locales/enUS_Priest.lua", key .. " is checked")
      end
      check(checked >= 80, "strings checked: " .. checked)
    end },

  },
}
