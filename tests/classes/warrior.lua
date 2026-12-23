-- The Warrior's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Draft, Ally, Buff, Mods, Effect = Sim.World, Sim.Draft, Sim.Ally, Sim.Buff, Sim.Mods, Sim.Effect
local eq, check, own = T.eq, T.check, T.own

local SUB = World.SUB

-- Ability, status, buff, counter, ward and kind ids from
-- Content/Warrior.lua.
local HEROIC, INTERCEPT, BS_PULSE = 1001, 1003, 1007
local SHOUT_COUNTER, SHOUT_SILENCE = 1010, 1043
local OVERPOWER, EXECUTE, CHARGE, SD_EXECUTE, BS_REND, SWEEPING, SWEEP_AREA = 1013, 1014, 1016, 1017, 1019, 1020, 1045
local WHIRLWIND, LEAP_STRIKE, RAGING_BLOW, CLEAVE_HIT = 1021, 1027, 1028, 1041
local REVENGE, THUNDER_CLAP, TAUNT, SHIELD_BLOCK, SHIELD_BASH, LAST_STAND = 1031, 1033, 1035, 1037, 1038, 1039
local REND, MORTAL, SPEARING, BLOODTHIRST, HEROIC_THROW, OFFHAND = 1011, 1012, 1015, 1022, 1024, 1025
local PIERCING_HOWL, SHIELD_SLAM, CHARGE_V, BASH_HIT, BANNER, BANNER_TAUNT = 1029, 1032, 1036, 1044, 1004, 1005
local SUNDER = 1404
local BS_BUFF, RECK_BUFF, SHOUT_BUFF, ENRAGE_BUFF, FLURRY_BUFF, DW_BUFF = 1451, 1452, 1453, 1454, 1455, 1456
local SWEEP_BUFF, BLOCK_BUFF, UNCHAINED_BUFF = 1457, 1460, 1461
local RAGE, W_BANNER = 1501, 1601
-- The starters, each with its stance: Rend (Battle), Whirlwind
-- (Berserker), Revenge (Defensive).
local C_REND, C_WHIRLWIND, C_REVENGE = 772, 1680, 6572
local STARTERS = { C_REND, C_WHIRLWIND, C_REVENGE }
local K_BANNER = 1802
-- Class-local tags: the spinning attacks, Thunder Clap, the stances'
-- favours, the ultimates' and Battle Stance's cheaper strikes.
local SWEEP, CLAP = 8192, 32768
local BATTLE_T, BERSERK_T, DEFENSE_T = 65536, 131072, 262144
local BLADESTORM, RECKLESS, SHOUT, BATTLE_COST, SWEEPING_T = 524288, 1048576, 2097152, 4194304, 8388608
-- Tree nodes as header bits.
local function nodes(...)
  local n = 0
  for _, id in ipairs({ ... }) do n = n + 2 ^ (id - 1) end
  return n
end
-- Roster enemies, by index: a forager (melee, a hit every 8 s), a healer
-- that casts only on someone hurt (from 58), a banshee (a bolt from 50),
-- a spear-throwing hunter (a bolt from 58), Rattlegore, an elite with no
-- cast that hits every 2 s, and Aku'mai, an end boss.
local SWARMER, HEALER, CASTER, HUNTER, ELITE, BOSS = 1, 4, 9, 3, 13, 17
-- The class's leaps: MELEE strikes that take the warrior to a target
-- out of reach.
local LEAPS = { [INTERCEPT] = true, [CHARGE] = true, [CHARGE_V] = true, [LEAP_STRIKE] = true }

-- The Warrior on a single wave far away: tests park the enemies they
-- need.
local function set()
  local c = T.deepCopy(ns.Content.sets.WARRIOR)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = { { at = 100000, groups = { { enemy = c.enemies[SWARMER].kind, count = 1, every = 1, delay = 0 } } } }
  return c
end
ns.Content.sets.WARRIOR_TEST = set()
-- The Warrior with a tower of twice the health, so that whole runs of a
-- family picker reach the end boss and call the ultimate.
do
  local c = T.deepCopy(ns.Content.sets.WARRIOR)
  c.tower.hp = 2 * c.tower.hp
  ns.Content.sets.WARRIOR_TOUGH = c
end
-- Three short waves of two swarmers.
do
  local c = set()
  local g = { { enemy = c.enemies[SWARMER].kind, count = 2, every = 1, delay = 0 } }
  c.waves = { { at = 200, groups = g }, { at = 1400, groups = g }, { at = 2600, groups = g } }
  ns.Content.sets.WARRIOR_WAVES = c
end

-- A run with the given starter owned, so no draft is open.
local function run(starter, header)
  local h = header or {}
  h.seed, h.keystone, h.class = 7, 1, "WARRIOR_TEST"
  local w = Sim.newRun(h)
  own(w, starter or 1680)
  return w
end

-- Parks a still enemy of shared enemy e at dist arena units from the
-- tower (at angle a, 0 by default), with health enough to outlast the
-- test.
local function park(w, e, dist, a)
  local s = World.spawnEnemy(w, e, a or 0, dist * SUB)
  local ent = w.ent
  ent.speed[s] = 0
  ent.hp[s], ent.maxHp[s] = 1000000, 1000000
  w.grid.stale = true
  return s
end

local function rage(w) return w.ctr.value[w.spec.counterIndex[RAGE]] end
local function setRage(w, v) w.ctr.value[w.spec.counterIndex[RAGE]] = v end

-- A step hook for watch that keeps the given parked enemies mid-cast
-- (while alive and not stunned or locked out), with Intercept held on
-- its cooldown so that it stops none of the casts.
local function casting(...)
  local slots = { ... }
  return function(w)
    local ent = w.ent
    for _, s in ipairs(slots) do
      if ent.alive[s] and ent.stunUntil[s] <= w.tick and ent.lockUntil[s] <= w.tick then
        ent.castEnd[s] = w.tick + 1000
      end
    end
    local ir = Sim.Trigger.rowOf(w, w.spec.abilityIndex[INTERCEPT])
    if ir > 0 then w.abl.acc[ir] = 100000000 end
  end
end

-- Steps w ticks times and counts what fired, by ability id (shots and
-- areas; an interrupt shows as a shot), the hits the tower took (key
-- "taken"), the casts interrupts stopped ("stopped"), blocks and dodges,
-- heals (and "healed", their sum), buff starts ("buff" .. id) and
-- the shots of ability id at each target id (key "at", when given).
-- hold, when given, is the Rage set before every step; each, when given,
-- is called with w before every step.
local function watch(w, ticks, at, hold, each)
  local n, tower = { on = {}, healed = 0 }, w.ent.id[w.towerSlot]
  for _ = 1, ticks do
    if hold then setRage(w, hold) end
    if each then each(w) end
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local k
      if kind == "shot" then k = v end
      if kind == "shot" and v == at then n.on[b] = (n.on[b] or 0) + 1 end
      if kind == "area" then k = b end
      if kind == "hit" and b == tower and a ~= tower then k = "taken" end
      if kind == "interrupt" then k = "stopped" end
      if kind == "avoid" then k = b == 1 and "block" or "dodge" end
      if kind == "heal" and b == tower then
        k = "heal"
        n.healed = n.healed + v
      end
      if kind == "buff" and b > 0 then k = "buff" .. a end
      if k then n[k] = (n[k] or 0) + 1 end
    end)
  end
  return n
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

-- Any candidate of card id, at any rank.
local function offered(c, id)
  for k in pairs(c) do
    if k:match("^" .. id .. ":") then return true end
  end
  return false
end

-- The content row of id in list (abilities, statuses, buffs, cards).
local function row(list, id)
  for _, x in ipairs(ns.Content.sets.WARRIOR[list]) do
    if x.id == id then return x end
  end
  error("no " .. list .. " row " .. id)
end

local tests = {
  { "the faces' numbers are the data's", function()
    local U = 10000
    local function ab(id) return row("abilities", id) end
    local tower = ns.Content.sets.WARRIOR.tower
    eq(tower.hp, 1955, "tower health")
    eq(tower.armor, 70, "tower Armor")
    eq(tower.gcd, 20, "one lane ability a second")
    eq(#tower.mods, 1, "one tower modifier")
    eq(tower.mods[1].stat, D.M_DODGE, "the tower dodges")
    eq(tower.mods[1].value, 500, "5% of melee hits")
    -- Heroic Strike 78: 100% every 1.2 s at reach 20, at the strongest
    -- enemy still walking in, else the nearest.
    eq(ab(HEROIC).power, U, "Heroic Strike 100%")
    eq(ab(HEROIC).cd, 24, "every 1.2 s")
    eq(ab(HEROIC).range, 20, "at reach 20")
    eq(#ab(HEROIC).sel, 2, "two stages")
    eq(ab(HEROIC).sel[1].filter .. " " .. ab(HEROIC).sel[1].param .. " " .. ab(HEROIC).sel[1].score,
      D.F_MARK .. " " .. D.MARK_WALKING .. " " .. D.S_HPMAX, "the strongest enemy walking in first")
    eq(ab(HEROIC).sel[2].score, D.S_NEAREST, "else the nearest")
    -- The stances on the starters. Battle (Rend 772): +5% crit, -5 Rage
    -- for Overpower and Execute. Berserker (Whirlwind 1680): +5% crit,
    -- +10% damage taken. Defensive (Revenge 6572): -5% damage taken, beside
    -- Revenge's own +15% block. Each: +20% damage and speed for its own
    -- abilities.
    local function mods(id, stat, tag)
      local v, k = 0, 0
      for _, m in ipairs(row("cards", id).mods or {}) do
        if m.stat == stat and (m.tag or 0) == tag then v, k = v + m.value, k + 1 end
      end
      return k > 0 and v or nil
    end
    eq(mods(C_REND, D.M_CRIT, 0), 500, "Battle +5% crit")
    eq(mods(C_REND, D.M_COST, BATTLE_COST), -5, "Battle -5 Rage")
    eq(mods(C_REND, D.M_TAKEN, 0), nil, "Battle: no damage taken change")
    eq(mods(C_WHIRLWIND, D.M_CRIT, 0), 500, "Berserker +5% crit")
    eq(mods(C_WHIRLWIND, D.M_TAKEN, 0), 1000, "Berserker +10% taken")
    eq(mods(C_REVENGE, D.M_BLOCK, 0), 1500, "Revenge +15% block, none from Defensive")
    eq(mods(C_REVENGE, D.M_TAKEN, 0), -500, "Defensive -5% taken")
    eq(mods(C_REVENGE, D.M_CRIT, 0), nil, "Defensive: no crit")
    for _, sw in ipairs({ { C_REND, BATTLE_T }, { C_WHIRLWIND, BERSERK_T }, { C_REVENGE, DEFENSE_T } }) do
      eq(mods(sw[1], D.M_DAMAGE, sw[2]), 2000, sw[1] .. ": +20% damage for the stance's own")
      eq(mods(sw[1], D.M_HASTE, sw[2]), 2000, sw[1] .. ": 20% faster for the stance's own")
      eq(#row("cards", sw[1]).mods, 4, sw[1] .. ": the stance's modifiers and no other")
    end
    -- Intercept: 50%, a 3 s stun, every 15 s; Improved Intercept -5 s and
    -- a leap of its own (50%, 3 s stun, every 10 s).
    eq(ab(INTERCEPT).power, 5000, "Intercept 50%")
    eq(ab(INTERCEPT).stunTicks, 60, "a 3 s stun")
    eq(ab(INTERCEPT).cd, 300, "every 15 s")
    eq(ab(INTERCEPT).range, 60, "at a cast within 60")
    eq(math.floor(300 * 10000 / (10000 + row("cards", 20504).mods[1].value)), 200, "Improved Intercept -5 s")
    eq(ab(LEAP_STRIKE).power, 5000, "the leap 50%")
    eq(ab(LEAP_STRIKE).stunTicks, 60, "a 3 s stun")
    eq(ab(LEAP_STRIKE).cd, 200, "every 10 s")
    eq(ab(LEAP_STRIKE).range, 60, "the leap within 60")
    eq(ab(LEAP_STRIKE).minRange, 20, "at a caster 20 or more out")
    -- Mocking Banner: 20% of the tower's health, all its Armor, taunts
    -- within 30 for 10 s, stands 10 s, every 100 s.
    local banner = row("wards", W_BANNER)
    eq(banner.hpBp, 2000, "the banner's 20% health")
    eq(banner.armorBp, 10000, "and all the Armor")
    eq(banner.life, 200, "stands 10 s")
    eq(ab(BANNER).cd, 2000, "every 100 s")
    eq(ab(BANNER_TAUNT).radius, 30, "taunts within 30")
    eq(ab(BANNER_TAUNT).tauntTicks, 200, "for 10 s")
    -- Rend 772: 105% over 21 s, 10 Rage.
    local rend = row("statuses", 1401)
    eq(rend.power * rend.duration / rend.period, 10500, "Rend 105%")
    eq(rend.duration, 420, "over 21 s")
    eq(ab(1011).cost, 10, "Rend 10 Rage")
    -- Mortal Strike 21553: 500%, bleeds +30% for 10 s.
    eq(ab(1012).power, 50000, "Mortal Strike 500%")
    eq(row("statuses", 1402).takenBp, 3000, "bleeds +30%")
    eq(row("statuses", 1402).duration, 200, "for 10 s")
    -- Overpower 11585: 350%, +25% crit, 15% on Rended; Bloodthrill +5%.
    eq(ab(OVERPOWER).power, 35000, "Overpower 350%")
    eq(ab(OVERPOWER).critBp, 2500, "+25% crit")
    eq(row("cards", 11585).triggers[1].chance, 1500, "15% on a Rended enemy")
    eq(row("cards", 1289682).chanceBp, 500, "Bloodthrill +5%")
    -- Execute 20662: 250%, +3% a Rage point above 15.
    eq(ab(EXECUTE).power, 25000, "Execute 250%")
    eq(ab(EXECUTE).perPoint, 300, "+3% a point")
    eq(ab(EXECUTE).cost, 15, "above 15")
    -- Spearing Strike 1310222: 100% within 60 at a caster mid-cast or an
    -- elite, x3 on elites.
    eq(ab(SPEARING).power, 10000, "Spearing Strike 100%")
    eq(ab(SPEARING).range, 60, "within 60")
    eq(ab(SPEARING).eliteBp, 20000, "x3 on elites")
    eq(#ab(SPEARING).sel, 2, "two stages")
    eq(ab(SPEARING).sel[1].param, D.MARK_CASTING, "a caster mid-cast first")
    eq(ab(SPEARING).sel[1].hold, nil, "stunned or not")
    eq(ab(SPEARING).sel[2].filter, D.F_ELITE, "then an elite or a boss")
    eq(ab(SPEARING).sel[2].hold, nil, "stunned or not")
    -- Charge 11578: +15 Rage, 1 s stun, under 20 Rage.
    eq(ab(CHARGE).stunTicks, 20, "a 1 s stun")
    eq(ab(CHARGE).below, 20, "under 20 Rage")
    eq(row("cards", 11578).triggers[1].b, 15, "+15 Rage")
    -- Impale 16493 +20% crit damage. Anger Management 12296 +1 Rage a 3 s.
    eq(row("cards", 16493).mods[1].value, 2000, "Impale +20%")
    eq(ab(1040).cd, 60, "Anger Management every 3 s")
    eq(row("cards", 12296).triggers[1].b, 1, "+1 Rage")
    -- Weaponmaster: axe +5% crit, mace 15% Armor ignored, sword 5% swings.
    eq(row("cards", 12700).mods[1].value, 500, "axe +5% crit")
    eq(row("cards", 12284).mods[1].value, 1500, "mace 15% Armor ignored")
    eq(row("cards", 12281).triggers[1].chance, 500, "sword 5%")
    eq(row("cards", 29725).triggers[1].chance, 1000, "Sudden Death 10%")
    -- Deep Wounds 12834: 60% of a crit over 12 s.
    eq(row("cards", 12834).triggers[1].b, 6000, "Deep Wounds 60%")
    eq(row("statuses", 1403).duration, 240, "over 12 s")
    -- Victory Rush 402927: 150% and a 2% heal.
    eq(ab(1018).power, 15000, "Victory Rush 150%")
    eq(row("cards", 402927).triggers[2].a, 200, "a 2% heal")
    -- Whirlwind 1680: 140% to 24 within 20, every 3 s, 25 Rage.
    eq(ab(WHIRLWIND).power, 14000, "Whirlwind 140%")
    eq(ab(WHIRLWIND).cap, 24, "24 foes")
    eq(ab(WHIRLWIND).radius, 20, "within 20")
    eq(ab(WHIRLWIND).cd, 60, "every 3 s")
    eq(ab(WHIRLWIND).cost, 25, "25 Rage")
    -- Bloodthirst 23894: 150% every 6 s, 20 Rage.
    eq(ab(1022).power, 15000, "Bloodthirst 150%")
    eq(ab(1022).cd, 120, "every 6 s")
    eq(ab(1022).cost, 20, "20 Rage")
    -- Death Wish 12328: +20% for 30 s.
    eq(row("buffs", DW_BUFF).duration, 600, "Death Wish 30 s")
    eq(row("buffs", DW_BUFF).mods[1].value, 2000, "+20%")
    -- Heroic Throw 57755: 150% every 6 s at a caster mid-cast out of reach.
    eq(ab(HEROIC_THROW).power, 15000, "Heroic Throw 150%")
    eq(ab(HEROIC_THROW).cd, 120, "every 6 s")
    eq(ab(HEROIC_THROW).sel[1].filter, D.F_MARK, "a mark")
    eq(ab(HEROIC_THROW).sel[1].param, D.MARK_CASTING, "a caster mid-cast")
    eq(#ab(HEROIC_THROW).sel, 1, "and no other enemy")
    eq(ab(HEROIC_THROW).range, 60, "within 60")
    eq(ab(HEROIC_THROW).minRange, 16, "out of reach")
    -- Cleave 20569: 100% to a second enemy on each swing.
    eq(ab(CLEAVE_HIT).power, U, "Cleave 100%")
    eq(row("cards", 20569).triggers[1].effect, D.EFF_CLEAVE, "the swing's cleave")
    eq(row("cards", 20569).triggers[1].b, 8, "within 8 of its target")
    -- Piercing Howl 12323: 50% slow within 30 for 6 s, every 20 s.
    eq(ab(PIERCING_HOWL).slowBp, 5000, "Piercing Howl 50%")
    eq(ab(PIERCING_HOWL).radius, 30, "within 30")
    eq(ab(PIERCING_HOWL).slowTicks, 120, "for 6 s")
    eq(ab(PIERCING_HOWL).cd, 400, "every 20 s")
    -- Dual Wield 23584: a 50% off-hand swing every 1.3 s.
    eq(ab(OFFHAND).power, 5000, "off hand 50%")
    eq(ab(OFFHAND).cd, 26, "every 1.3 s")
    -- Enrage 12317: 30% of hits taken, +15% for 12 s. Flurry 12319: 30%
    -- faster for 3 swings. Cruelty +5% crit. Raging Blows -5 Rage for
    -- Whirlwind.
    eq(row("cards", 12317).triggers[1].chance, 3000, "Enrage 30%")
    eq(row("buffs", ENRAGE_BUFF).mods[1].value, 1500, "+15% damage")
    eq(row("buffs", ENRAGE_BUFF).duration, 240, "for 12 s")
    eq(row("buffs", FLURRY_BUFF).mods[1].value, 3000, "Flurry 30% faster")
    eq(row("buffs", FLURRY_BUFF).charges, 3, "for 3 swings")
    eq(row("cards", 12320).mods[1].value, 500, "Cruelty +5%")
    eq(row("cards", 1310315).mods[1].value, -5, "Raging Blows -5 Rage")
    eq(row("cards", 1310315).mods[1].tag, SWEEP, "on Whirlwind")
    -- Raging Blow 402911: 115%, each cast cuts 1 s.
    eq(ab(RAGING_BLOW).power, 11500, "Raging Blow 115%")
    eq(row("cards", 402911).triggers[1].b, 20, "1 s cut")
    -- Gore Drinker 1323967: +10%, a 0.4% heal, 3 hits.
    eq(row("buffs", 1458).mods[1].value, 1000, "Gore Drinker +10%")
    eq(row("buffs", 1458).charges, 3, "3 hits")
    eq(row("cards", 1323967).triggers[3].a, 40, "a 0.4% heal")
    -- Revenge 6572: +15% block, 192% to 3, and Thunder Clap.
    eq(#row("cards", 6572).mods, 4, "Revenge's block and Defensive Stance's three")
    eq(ab(REVENGE).power, 19200, "Revenge 192%")
    eq(ab(REVENGE).cap, 2, "the attacker and 2 more")
    eq(ab(REVENGE).splash, 14, "within 14 of the attacker")
    eq(ab(REVENGE).splashBp, U, "at full power")
    eq(ab(REVENGE).range, 20, "at an attacker within 20")
    eq(row("cards", 6572).abilities[2], THUNDER_CLAP, "Thunder Clap with the starter")
    eq(row("cards", 6572).mods[1].stat, D.M_BLOCK, "Revenge's block")
    eq(row("cards", 6572).mods[1].value, 1500, "+15% block")
    -- Shield Slam 23925: 200% plus half the base Armor, 20 Rage.
    eq(ab(1032).power, 20000 + math.floor(30 * U / 72 + 0.5), "Shield Slam 200% + 30")
    eq(ab(1032).cost, 20, "20 Rage")
    -- Thunder Clap 11581: 80% within 20, attacks 20% slower 10 s.
    eq(ab(THUNDER_CLAP).power, 8000, "Thunder Clap 80%")
    eq(ab(THUNDER_CLAP).radius, 20, "within 20")
    eq(ab(THUNDER_CLAP).atkSlowBp, 2000, "20% slower")
    eq(ab(THUNDER_CLAP).atkSlowTicks, 200, "10 s")
    eq(ab(THUNDER_CLAP).cd, 120, "every 6 s")
    eq(ab(THUNDER_CLAP).cost, 15, "15 Rage")
    -- Its talent 11581: +30% Thunder Clap damage per pick, two picks.
    eq(row("cards", 11581).kind, D.CARD_TALENT, "Thunder Clap's talent")
    eq(row("cards", 11581).mods[1].stat, D.M_DAMAGE, "damage")
    eq(row("cards", 11581).mods[1].tag, CLAP, "Thunder Clap's")
    eq(row("cards", 11581).mods[1].value, 3000, "+30%")
    eq(row("cards", 11581).maxPicks, 2, "two picks")
    -- Concussion Blow 12809: 150% and a 5 s stun.
    eq(ab(1034).power, 15000, "Concussion Blow 150%")
    eq(ab(1034).stunTicks, 100, "5 s stun")
    -- Shield Block 2565: 1 sure block every 5 s, 10 Rage.
    eq(row("buffs", BLOCK_BUFF).charges, 1, "1 sure block")
    eq(ab(SHIELD_BLOCK).cd, 100, "every 5 s")
    eq(ab(SHIELD_BLOCK).cost, 10, "10 Rage")
    eq(ab(SHIELD_BLOCK).crowdRadius, 20, "once an enemy is within 20")
    -- Taunt 355: a caster locked out for 3 s, every 8 s. Shield Bash
    -- 1672: a 50% bash, 3 s lockout, 12 s.
    eq(ab(TAUNT).cd, 160, "Taunt every 8 s")
    eq(ab(TAUNT).lockTicks, 60, "a 3 s lockout")
    eq(ab(TAUNT).sel[1].param, D.MARK_CASTING, "a caster mid-cast")
    eq(#ab(TAUNT).sel, 1, "and no other enemy")
    eq(ab(TAUNT).range, 60, "within 60")
    eq(ab(TAUNT).power, 0, "no damage")
    eq(ab(SHIELD_BASH).lockTicks, 60, "Shield Bash 3 s lockout")
    eq(ab(SHIELD_BASH).cd, 240, "every 12 s")
    eq(ab(SHIELD_BASH).orElse, BASH_HIT, "else a bash")
    eq(ab(SHIELD_BASH).range, 20, "Shield Bash at a cast within 20, the ring")
    eq(ab(BASH_HIT).power, 5000, "a 50% bash")
    -- Improved Revenge +60%, Shield Spec +5% and 5 Rage, Bastion +10%,
    -- Improved Clap -2 s, Sunder -10% a stack, five.
    eq(row("cards", 12797).mods[1].value, 6000, "Improved Revenge +60%")
    eq(row("cards", 12298).mods[1].value, 500, "Shield Spec +5% block")
    eq(row("cards", 12298).triggers[1].b, 5, "+5 Rage a block")
    eq(row("cards", 16538).mods[1].value, 1000, "Bastion +10%")
    eq(math.floor(120 * 10000 / (10000 + row("cards", 12287).mods[1].value)), 80, "Improved Clap -2 s")
    eq(row("cards", 12287).mods[1].tag, CLAP, "on Thunder Clap")
    eq(row("statuses", SUNDER).armorDown, 1000, "Sunder -10% Armor")
    eq(row("statuses", SUNDER).stackCap, 5, "5 stacks")
    eq(row("statuses", SUNDER).duration, 600, "for 30 s")
    -- Last Stand 12975: an 8% heal under 25%, once a run: no wave-start
    -- reset, and a cooldown no run reaches.
    eq(ab(LAST_STAND).hpBelow, 2500, "under 25%")
    eq(row("cards", 12975).triggers[1].a, 800, "an 8% heal")
    eq(#row("cards", 12975).triggers, 1, "no wave-start reset")
    eq(ab(LAST_STAND).cd, 100000, "a cooldown no run reaches")
    -- Its Thunder Clap is Thunder Clap: the same power, radius and slow.
    for _, k in ipairs({ "power", "radius", "atkSlowBp", "atkSlowTicks" }) do
      eq(ab(LAST_STAND)[k], ab(THUNDER_CLAP)[k], "Last Stand's clap: " .. k)
    end
    -- Unbridled Wrath 12322: +3 Rage on 20% of hits.
    eq(row("cards", 12322).triggers[1].chance, 2000, "Unbridled Wrath 20%")
    eq(row("cards", 12322).triggers[1].b, 3, "+3 Rage")
    -- Berserker Rage 18499: 2x Rage from hits for 10 s, at 3 foes.
    eq(ab(1042).minTargets, 3, "Berserker Rage at 3 foes")
    eq(row("buffs", 1459).duration, 200, "for 10 s")
    -- The ultimates and the nodes that raise them.
    local function node(id)
      for _, x in ipairs(ns.Content.sets.WARRIOR.tree) do
        if x.id == id then return x end
      end
    end
    eq(row("buffs", BS_BUFF).duration, 120, "Bladestorm 6 s")
    eq(ab(BS_PULSE).cd, 20, "a pulse each second")
    eq(ab(BS_PULSE).radius, 60, "within 60")
    eq(ab(BS_PULSE).power, U, "100% of Heroic Strike")
    eq(math.floor(120 * (10000 + node(5).mods[1].value) / 10000), 160, "Unending Storm 8 s")
    eq(node(5).mods[1].tag, BLADESTORM, "on Bladestorm")
    eq(row("buffs", RECK_BUFF).duration, 300, "Recklessness 15 s")
    eq(row("buffs", RECK_BUFF).mods[1].value, 10000, "every hit a crit")
    eq(row("buffs", RECK_BUFF).mods[2].value, 2000, "20% more damage taken")
    eq(row("buffs", 1463).duration, row("buffs", RECK_BUFF).duration, "its leech as long")
    eq(row("buffs", 1463).mods[1].stat .. " " .. row("buffs", 1463).mods[1].value, D.M_LEECH .. " 2500", "25% of the damage dealt heals the tower")
    eq(row("buffs", 1463).tags or 0, 0, "which Unchained Fury does not lengthen")
    eq(node(6).triggers[1].a, 1463, "cast with Recklessness")
    eq(math.floor(300 * (10000 + node(10).mods[1].value) / 10000), 400, "Unchained Fury 20 s")
    eq(node(10).mods[1].tag, RECKLESS, "on Recklessness")
    eq(row("buffs", UNCHAINED_BUFF).mods[1].value, -2000, "no more damage taken")
    eq(row("buffs", SHOUT_BUFF).duration, 200, "Challenging Shout 10 s")
    eq(ab(SHOUT_SILENCE).lockTicks, 200, "silenced 10 s")
    eq(ab(SHOUT_SILENCE).act, D.ACT_FIELD, "the whole field")
    eq(ab(SHOUT_SILENCE).needBuff, SHOUT_BUFF, "as Challenging Shout starts")
    eq(ab(SHOUT_SILENCE).tags, D.TAG_ULT, "an ultimate's, so the bosses are spared")
    eq(ab(SHOUT_COUNTER).power, ab(REVENGE).power, "100% of Revenge")
    eq(ab(SHOUT_COUNTER).range, 20, "at an attacker within 20, as Revenge")
    eq(math.floor(200 * (10000 + node(15).mods[1].value) / 10000), 300, "Rallying Shout 15 s")
    eq(node(15).mods[1].tag, SHOUT, "on Challenging Shout")
    eq(node(15).mods[2].stat .. " " .. node(15).mods[2].tag, D.M_LIFE .. " " .. D.TAG_PLACE, "and the banner")
    eq(math.floor(row("wards", W_BANNER).life * (10000 + node(15).mods[2].value) / 10000), 350, "stands 17.5 s")
    eq(node(11).triggers[1].c + node(15).triggers[1].c, 15000, "counter-strikes at 150%")
  end },

  { "the reaches, the leaps' bounds and Sweeping Strikes are the data's", function()
    local U = 10000
    local function ab(id) return row("abilities", id) end
    -- The design's reach of 16 for the single-target melee strikes; the
    -- swing reaches 20, the radius of the ring clears.
    eq(ab(HEROIC).range, 20, "the swing at reach 20")
    for _, id in ipairs({ REND, MORTAL, OVERPOWER, EXECUTE, SD_EXECUTE, 1018, BLOODTHIRST, OFFHAND,
      RAGING_BLOW, SHIELD_SLAM, 1034, BASH_HIT }) do
      eq(ab(id).range, 16, id .. " at reach 16")
    end
    -- Cleave strikes within 8 of the swing's target, so within 28 of the
    -- tower; its row holds the same 8.
    local cleave = row("cards", 20569).triggers[1]
    eq(cleave.ability, HEROIC, "Cleave answers Heroic Strike")
    check(cleave.b + ab(HEROIC).range <= 28, "a cleave lands within 28")
    eq(ab(CLEAVE_HIT).range, cleave.b, "the row holds the cleave's reach")
    for _, id in ipairs({ CHARGE, CHARGE_V }) do
      eq(ab(id).range, 60, id .. " within 60")
      eq(ab(id).minRange, 20, id .. " at an enemy 20 or more out")
    end
    -- The stunning leaps: a caster mid-cast that a stun would hold (no
    -- boss, none already stunned), else an elite or a boss.
    for _, id in ipairs({ CHARGE, CHARGE_V, LEAP_STRIKE }) do
      local sel = ab(id).sel
      eq(#sel, 2, id .. ": two stages")
      eq(sel[1].param, D.MARK_CASTING, id .. ": a caster mid-cast first")
      eq(sel[1].hold, 1, id .. ": one a stun holds")
      eq(sel[2].filter, D.F_ELITE, id .. ": then an elite or a boss")
    end
    -- Sweeping Strikes, with Rend 772: 10 hits, every 10 s once two
    -- enemies are within 20; each sweeps 100% to up to 7 within 20 of the
    -- tower, when another enemy stands within 16 of the hit's target.
    -- Its talent 12292: one more enemy swept per pick, two picks.
    eq(row("buffs", SWEEP_BUFF).charges, 9, "Sweeping 9 hits")
    eq(row("buffs", SWEEP_BUFF).duration, 200, "for 10 s")
    eq(row("buffs", SWEEP_BUFF).consumeTag, D.TAG_MELEE, "melee hits spend them")
    eq(ab(SWEEPING).cd, 200, "every 10 s")
    eq(ab(SWEEPING).crowdRadius, 20, "once enemies are within 20")
    eq(ab(SWEEPING).minTargets, 2, "two of them")
    eq(ab(SWEEPING).cost, 10, "10 Rage")
    eq(ab(SWEEP_AREA).power, U, "a sweep 100%")
    eq(ab(SWEEP_AREA).cap, 7, "to 7 foes")
    eq(ab(SWEEP_AREA).radius, 20, "within 20 of the tower")
    eq(ab(SWEEP_AREA).rankOf, REND, "at Rend's rank, the card that carries it")
    eq(ab(SWEEP_AREA).tags, D.TAG_MELEE + SWEEPING_T, "a melee attack, and the talent's own tag")
    eq(ab(SWEEP_AREA).school, D.PHYSICAL, "physical")
    eq(ab(SWEEP_AREA).act, D.ACT_AREA, "an area around the tower")
    local sweep = row("cards", 772).triggers[1]
    eq(sweep.effect, D.EFF_CLEAVE, "a cleave of the hit: no charge, no Rage")
    eq(sweep.a, SWEEP_AREA, "that sweeps")
    eq(sweep.b, 16, "with another enemy within 16 of the target")
    eq(sweep.buff, SWEEP_BUFF, "while Sweeping Strikes holds")
    eq(sweep.tag, D.TAG_MELEE, "on melee hits")
    eq(sweep.icd, 1, "once a tick")
    eq(sweep.c, 10000, "at the sweep's full power")
    eq(sweep.noEcho, 1, "never off an extra attack or a later strike")
    eq(row("cards", 12292).kind, D.CARD_TALENT, "Sweeping Strikes' talent")
    eq(row("cards", 12292).mods[1].stat, D.M_CAP, "+1 foe swept")
    eq(row("cards", 12292).mods[1].value, 1, "+1")
    eq(row("cards", 12292).mods[1].tag, SWEEPING_T, "on the sweep alone")
    eq(row("cards", 12292).maxPicks, 2, "two picks")
  end },

  { "each stance's favour reaches exactly its own abilities", function()
    local function has(tags, tag) return math.floor((tags or 0) / tag) % 2 == 1 end
    local function carriers(tag)
      local out = {}
      for _, x in ipairs(ns.Content.sets.WARRIOR.abilities) do
        if has(x.tags, tag) then out[#out + 1] = x.id end
      end
      table.sort(out)
      return table.concat(out, " ")
    end
    eq(carriers(BATTLE_T), table.concat({ REND, OVERPOWER, CHARGE, CHARGE_V }, " "),
      "Battle: Rend, Overpower, Charge (and Vanguard Charge)")
    eq(carriers(BERSERK_T), table.concat({ INTERCEPT, WHIRLWIND, BLOODTHIRST }, " "),
      "Berserker: Whirlwind, Bloodthirst, Intercept")
    eq(carriers(DEFENSE_T), table.concat({ REVENGE, SHIELD_SLAM, SHIELD_BASH, BASH_HIT }, " "),
      "Defensive: Revenge, Shield Slam, Shield Bash")
    eq(carriers(BATTLE_COST), table.concat({ OVERPOWER, EXECUTE, SD_EXECUTE }, " "),
      "Battle's cheaper strikes: Overpower and Execute")
    eq(row("statuses", 1401).tags, BATTLE_T, "Rend's bleed is Battle's too")
    for _, x in ipairs(ns.Content.sets.WARRIOR.statuses) do
      if x.id ~= 1401 then check(not has(x.tags, BATTLE_T), "no other status is Battle's") end
    end
  end },

  { "the stance comes with the starter: no stance card, no stance slot, one starter a run", function()
    local c = ns.Content.sets.WARRIOR
    eq(c.tower.totems, nil, "no slot starts filled")
    for _, x in ipairs(c.wards) do eq(x.elem, nil, x.id .. ": no slot ward") end
    for _, card in ipairs(c.cards) do
      eq(card.ward, nil, card.id .. ": no card takes a slot")
      check(card.id ~= 2457 and card.id ~= 2458 and card.id ~= 71, card.id .. ": no stance card")
    end
    -- Each starter excludes the other two and nothing else.
    for _, s in ipairs(STARTERS) do
      local ex, want = {}, {}
      for _, x in ipairs(row("cards", s).excludes) do ex[#ex + 1] = x end
      for _, x in ipairs(STARTERS) do if x ~= s then want[#want + 1] = x end end
      table.sort(ex)
      table.sort(want)
      eq(table.concat(ex, " "), table.concat(want, " "), s .. " excludes the other starters")
    end
    -- Before any pick: no stance (no crit, damage taken or block from
    -- one), the three starters on offer.
    local w = Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR_TEST" })
    eq(Mods.sum(w, D.M_CRIT, D.TAG_MELEE, D.PHYSICAL), 0, "no stance crit before the starter")
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), 0, "no stance damage taken before the starter")
    eq(Mods.sum(w, D.M_BLOCK, 0, 0), 0, "no stance block before the starter")
    local open = cands(w)
    for _, s in ipairs(STARTERS) do check(offered(open, s), s .. " on offer before any pick") end
    for _, s in ipairs(STARTERS) do
      w = run(s)
      local cand = cands(w)
      for _, other in ipairs(STARTERS) do
        if other ~= s then check(not offered(cand, other), s .. " leaves " .. other .. " out of the draft") end
      end
      check(offered(cand, s), s .. "'s Rank cards on offer")
      Sim.step(w)
      local _, err = Sim.restore(Sim.snapshot(w))
      check(err == nil, s .. ": a sound snapshot (" .. tostring(err) .. ")")
    end
  end },

  { "no doc gives a stance as an example of a slot, a slot ward or a slot card", function()
    -- The examples the slot rules give are slots the content has: Seals,
    -- Aspects, pets, an Opener, a Mage's armor; the Warrior has none.
    local stale = { "%f[%a]a stance%f[%A]", "%f[%a]stances%f[%A]", "stance's", "Seal or stance", "Battle Stance%)" }
    for _, path in ipairs({ "docs/classes.md", "docs/effects.md" }) do
      local page = T.readFile(T.root .. "/" .. path)
      check(#page > 10000, path .. " is read")
      for _, s in ipairs(stale) do check(not page:find(s), path .. " says " .. s) end
    end
    local spec = Sim.compile(ns.Content.sets.WARRIOR)
    for i = 1, spec.wardN do eq(spec.wards[i].elem, 0, spec.wards[i].id .. ": no slot ward") end
  end },

  { "docs/effects.md's action lane holds for every class: a lane for each tower with a member, a gcd or not", function()
    local page = T.readFile(T.root .. "/docs/effects.md")
    local section = page:match("\n### The action lane\n(.-)\n### ")
    check(section and #section > 1000, "the section is read")
    section = section:gsub("%s+", " ")
    -- The towers with a lane member, those among them without a gcd and
    -- those with a slot ward (a ward with an element), from the content.
    local lane, noGcd, slotted = 0, 0, 0
    for _, class in ipairs(ns.Content.classes) do
      local spec = Sim.compile(ns.Content.sets[class])
      if spec.anyLane == 1 then
        lane = lane + 1
        if spec.tower.gcd == 0 then noGcd = noGcd + 1 end
        local slot = false
        for i = 1, spec.wardN do slot = slot or spec.wards[i].elem > 0 end
        if slot then slotted = slotted + 1 end
      end
    end
    eq(lane, 4, "the towers with a lane: the Warrior's, the Hunter's, the Priest's and the Druid's")
    check(noGcd > 0 and slotted > 0, "a tower with a lane and no gcd, and one with a lane and slots")
    check(section:find("^ ?A tower with a lane member has one action lane"), "a lane comes with a member")
    if noGcd > 0 then check(not section:find("A tower with a global cooldown"), "the lane needs no gcd") end
    local NUMBER = { one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9 }
    for word in section:gmatch("the (%a+) towers with a lane") do
      eq(NUMBER[word], lane, "the section counts " .. word .. " towers with a lane")
    end
    if slotted > 0 then check(not section:find("with a lane[^.;]*have no slot"), "no lane tower has a slot") end
  end },

  { "each starter's stance favours its own abilities: +20% damage, 20% faster", function()
    local M, P = D.TAG_MELEE, D.PHYSICAL
    local function favour(w, tag)
      return Mods.sum(w, D.M_DAMAGE, M + tag, P) - Mods.sum(w, D.M_DAMAGE, M, P),
        Mods.sum(w, D.M_HASTE, M + tag, P) - Mods.sum(w, D.M_HASTE, M, P)
    end
    local w = run(C_REND)
    local dmg, haste = favour(w, BATTLE_T)
    eq(dmg, 2000, "Battle: +20% damage")
    eq(haste, 2000, "Battle: 20% faster")
    eq(favour(w, BERSERK_T), 0, "nothing for Berserker abilities")
    eq(favour(w, DEFENSE_T), 0, "nothing for Defensive abilities")
    eq(Mods.sum(w, D.M_COST, BATTLE_COST, P), -5, "Battle: 5 Rage off Overpower and Execute")
    eq(Mods.sum(w, D.M_COST, BATTLE_T, P), 0, "none off Rend")
    eq(Mods.sum(w, D.M_CRIT, M, P), 500, "Battle: +5% crit")
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), 0, "Battle: no damage taken change")
    eq(Mods.sum(w, D.M_BLOCK, 0, 0), 0, "Battle: no block")
    w = run(C_WHIRLWIND)
    eq(favour(w, BERSERK_T), 2000, "Berserker: +20% damage")
    local _, h = favour(w, BERSERK_T)
    eq(h, 2000, "Berserker: 20% faster")
    eq(favour(w, BATTLE_T), 0, "no Battle favour")
    eq(Mods.sum(w, D.M_COST, BATTLE_COST, P), 0, "no Rage off Overpower and Execute")
    eq(Mods.sum(w, D.M_CRIT, M, P), 500, "Berserker: +5% crit")
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), 1000, "Berserker: 10% more damage taken")
    w = run(C_REVENGE)
    eq(favour(w, DEFENSE_T), 2000, "Defensive: +20% damage")
    _, h = favour(w, DEFENSE_T)
    eq(h, 2000, "Defensive: 20% faster")
    eq(favour(w, BERSERK_T), 0, "no Berserker favour")
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), -500, "Defensive: 5% less damage taken")
    eq(Mods.sum(w, D.M_BLOCK, 0, 0), 1500, "Revenge's +15% block, none from the stance")
    eq(Mods.sum(w, D.M_CRIT, M, P), 0, "no crit")
  end },

  { "Rage: 4 per Heroic Strike, capped at 100", function()
    local w = run()
    park(w, SWARMER, 14)
    local n = watch(w, 200)
    check((n[HEROIC] or 0) >= 8, "Heroic Strike swings at an enemy in reach")
    eq(n.taken, nil, "an enemy short of the ring deals nothing")
    eq(rage(w), 4 * n[HEROIC], "4 Rage a swing")
    watch(w, 600)
    eq(rage(w), 100, "capped")
  end },

  { "Rage: 1 per melee hit taken, 10 per Intercept, none from ranged hits", function()
    local w = run()
    park(w, ELITE, 13)
    local n = watch(w, 240)
    check((n.taken or 0) >= 5, "an enemy at the ring hits the tower")
    eq(rage(w), 4 * n[HEROIC] + n.taken, "1 Rage a hit")
    w = run()
    park(w, CASTER, 40)
    n = watch(w, 800)
    check((n[INTERCEPT] or 0) >= 1, "Intercept stops the banshee")
    check((n.taken or 0) >= 1, "whose bolts reach the tower")
    eq(rage(w), 10 * n[INTERCEPT], "10 Rage an Intercept, none from its bolts")
  end },

  { "Rage halves at each wave start", function()
    local w = Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR_WAVES" })
    own(w, 1680)
    local wave = w.wave
    while w.wave == wave and w.tick < 1000 do
      setRage(w, 80)
      Sim.step(w)
    end
    check(w.wave ~= wave, "a wave starts")
    eq(rage(w), 40, "80 Rage becomes 40")
  end },

  { "with nothing in reach the Warrior waits: no swing and no ranged filler at enemies walking in", function()
    -- Every card that acts out of reach, with the Rage to pay for each.
    local function armed(starter)
      local w = run(starter, { nodes = nodes(11, 12, 13) })
      for _, id in ipairs({ 57755, 1310222, 20504, 355, starter == C_REVENGE and 1310317 or 11578 }) do own(w, id) end
      return w
    end
    for _, s in ipairs(STARTERS) do
      local w = armed(s)
      for k = 0, 3 do
        local e = park(w, SWARMER, 26 + 8 * k, k * 64)
        w.ent.speed[e] = 1
      end
      park(w, SWARMER, 45, 32)
      -- A healer walking in with no cast under way: no reason either.
      local healer = park(w, HEALER, 40, 160)
      w.ent.speed[healer] = 1
      -- Rage 10 lets Charge leap and pays every spender.
      local n = watch(w, 600, nil, 10)
      for id, k in pairs(n) do
        if type(id) == "number" then check(false, s .. ": " .. id .. " fired " .. k .. " times with no enemy in reach") end
      end
      -- A swarmer steps into reach: the swing, and nothing else at the
      -- ones still out.
      park(w, SWARMER, 14, 96)
      n = watch(w, 240, nil, 10)
      check((n[HEROIC] or 0) >= 9, s .. ": Heroic Strike once an enemy stands in reach (" .. tostring(n[HEROIC]) .. ")")
      for _, id in ipairs({ HEROIC_THROW, SPEARING, CHARGE, CHARGE_V, LEAP_STRIKE, TAUNT }) do
        eq(n[id], nil, s .. ": no " .. id .. " at a plain enemy")
      end
    end
  end },

  { "Heroic Throw takes a caster mid-cast out of reach, and nothing else", function()
    local w = run(C_WHIRLWIND)
    own(w, 57755)
    park(w, SWARMER, 30)
    local elite = park(w, ELITE, 40, 32)
    w.ent.speed[elite] = 1
    local n = watch(w, 400, HEROIC_THROW)
    eq(n[HEROIC_THROW], nil, "no Heroic Throw at a forager or an elite")
    -- A healer casts only on a hurt enemy: a caster with no cast under
    -- way, passed over until it casts.
    local hs = park(w, HEALER, 35, 64)
    local healer = w.ent.id[hs]
    n = watch(w, 130, HEROIC_THROW)
    eq(n[HEROIC_THROW], nil, "no Heroic Throw at a caster that is not casting")
    n = watch(w, 130, HEROIC_THROW, nil, casting(hs))
    check((n[HEROIC_THROW] or 0) >= 1, "Heroic Throw fires at the caster once it casts")
    eq(n.on[healer], n[HEROIC_THROW], "at the healer each time")
    -- Healed whole and its cast stopped, the healer casts nothing more.
    w.ent.castEnd[hs], w.ent.hp[hs] = 0, w.ent.maxHp[hs]
    -- A banshee farther out: once it casts, the Throw takes it. Intercept
    -- is held so that the cast goes on.
    local s = park(w, CASTER, 50, 128)
    local banshee = w.ent.id[s]
    local r = Sim.Trigger.rowOf(w, w.spec.abilityIndex[HEROIC_THROW])
    local ir = Sim.Trigger.rowOf(w, w.spec.abilityIndex[INTERCEPT])
    while w.ent.castEnd[s] <= w.tick + 1 and w.tick < 4000 do
      w.abl.acc[r], w.abl.acc[ir] = 100000000, 100000000
      Sim.step(w)
      Sim.drainEvents(w, function() end)
    end
    check(w.ent.castEnd[s] > w.tick + 1, "the banshee casts")
    w.abl.acc[r] = 0
    local first
    for _ = 1, 20 do
      w.abl.acc[ir] = 100000000
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "shot" and v == HEROIC_THROW and not first then first = b end
      end)
      if first then break end
    end
    eq(first, banshee, "at the caster mid-cast, past the nearer healer")
  end },

  { "Mortal Strike and Shield Slam take an elite in reach before a nearer enemy", function()
    for _, c in ipairs({ { 772, 21553, MORTAL }, { 6572, 23925, SHIELD_SLAM } }) do
      local w = run(c[1])
      own(w, c[2])
      park(w, SWARMER, 10)
      local elite = w.ent.id[park(w, ELITE, 15, 64)]
      local n = watch(w, 300, c[3], 50)
      check((n[c[3]] or 0) >= 2, c[3] .. " strikes")
      eq(n.on[elite], n[c[3]], c[3] .. " at the elite each time")
    end
  end },

  { "a spender waits for its Rage and spends it: Mortal Strike 20", function()
    local w = run(772)
    own(w, 21553)
    park(w, SWARMER, 14)
    -- 15 Rage and a swing's 4 stay under the cost.
    local n = watch(w, 200, nil, 15)
    eq(n[1012], nil, "no Mortal Strike under 20 Rage")
    setRage(w, 20)
    for _ = 1, 40 do
      Sim.step(w)
      local fired = false
      Sim.drainEvents(w, function(kind, a, b, x, y, v) if kind == "shot" and v == 1012 then fired = true end end)
      if fired then break end
    end
    check(rage(w) < 20 - 20 + 8, "20 Rage spent (" .. rage(w) .. " left)")
  end },

  { "Execute waits for an enemy at 20% health or less and spends all Rage", function()
    local w = run(772)
    own(w, 20662)
    local s = park(w, SWARMER, 14)
    local n = watch(w, 200)
    eq(n[EXECUTE], nil, "not on a healthy enemy")
    w.ent.hp[s] = 150000
    setRage(w, 60)
    local before
    for _ = 1, 20 do
      before = w.ent.hp[s]
      Sim.step(w)
      local fired = false
      Sim.drainEvents(w, function(kind, a, b, x, y, v) if kind == "shot" and v == EXECUTE then fired = true end end)
      if fired then break end
    end
    check(rage(w) <= 4, "all Rage spent (" .. rage(w) .. " left)")
    check(before - w.ent.hp[s] > 0, "the Execute lands")
    -- Battle Stance, Rend's, takes 5 Rage off: 12 Rage is enough there,
    -- not in Berserker Stance, Whirlwind's.
    n = watch(w, 40, nil, 12)
    check((n[EXECUTE] or 0) >= 1, "an Execute at 12 Rage in Battle Stance")
    w = run(C_WHIRLWIND)
    own(w, 20662)
    s = park(w, SWARMER, 14)
    w.ent.hp[s] = 150000
    n = watch(w, 100, nil, 12)
    eq(n[EXECUTE], nil, "none at 12 in Berserker Stance")
    n = watch(w, 40, nil, 15)
    check((n[EXECUTE] or 0) >= 1, "one at 15 there")
  end },

  { "Charge fires only under 20 Rage, and gives 15", function()
    local w = run(772)
    own(w, 11578)
    park(w, ELITE, 40)
    local n = watch(w, 300, nil, 50)
    eq(n[CHARGE], nil, "no Charge at 50 Rage")
    setRage(w, 0)
    n = watch(w, 40)
    eq(n[CHARGE], 1, "a Charge at 0")
    eq(rage(w), 15, "15 Rage from it")
  end },

  { "Charge and Vanguard Charge take a caster mid-cast first, else an elite or a boss, never a plain enemy", function()
    for _, c in ipairs({ { C_REND, 11578, nil, CHARGE }, { C_REVENGE, 1310317, { nodes = nodes(11, 12, 13) }, CHARGE_V } }) do
      local id = c[4]
      local function charger()
        local w = run(c[1], c[3])
        own(w, c[2])
        return w
      end
      local w = charger()
      park(w, SWARMER, 10)
      local elite = park(w, ELITE, 40, 192)
      w.ent.speed[elite] = 1
      local cs = park(w, HEALER, 55, 64)
      local caster = w.ent.id[cs]
      local n = watch(w, 60, id, 0, casting(cs))
      eq(n[id], 1, id .. ": one leap")
      eq(n.on[caster], 1, id .. ": at the healer mid-cast, farther than the elite")
      w = charger()
      local at = w.ent.id[park(w, SWARMER, 10)]
      local walker = park(w, SWARMER, 45, 128)
      w.ent.speed[walker] = 1
      local idle = w.ent.id[park(w, HEALER, 40, 64)]
      elite = park(w, ELITE, 50, 192)
      w.ent.speed[elite] = 1
      n = watch(w, 60, id, 0)
      eq(n.on[w.ent.id[elite]], 1, id .. ": with no caster mid-cast, at the elite")
      eq(n.on[idle], nil, id .. ": not at the nearer caster that is not casting")
      eq(n.on[w.ent.id[walker]], nil, id .. ": not at the nearer forager walking in")
      eq(n.on[at], nil, id .. ": not at the enemy at the ring")
      w = charger()
      park(w, SWARMER, 10)
      walker = park(w, SWARMER, 45, 128)
      w.ent.speed[walker] = 1
      park(w, SWARMER, 30, 64)
      n = watch(w, 400, id, 0)
      eq(n[id], nil, id .. ": no leap at a plain enemy, walking or standing")
      local boss = park(w, BOSS, 50, 192)
      n = watch(w, 60, id, 0)
      eq(n.on[w.ent.id[boss]], 1, id .. ": at a boss")
    end
  end },

  { "Whirlwind waits for a second enemy in its circle", function()
    local w = run(1680)
    park(w, SWARMER, 14)
    local n = watch(w, 300, nil, 50)
    eq(n[WHIRLWIND], nil, "one enemy: no Whirlwind")
    park(w, SWARMER, 18)
    n = watch(w, 200, nil, 50)
    check((n[WHIRLWIND] or 0) >= 1, "two: it spins")
  end },

  { "Cleave hits the nearest other enemy within 8 of the swing's target, for no Rage", function()
    local w = run(1680)
    own(w, 20569)
    park(w, SWARMER, 14)
    -- 9 apart: too far for the cleave.
    park(w, SWARMER, 23)
    local n = watch(w, 100)
    check((n[HEROIC] or 0) >= 4, "swings")
    eq(n[CLEAVE_HIT], nil, "no Cleave with no enemy within 8")
    w = run(1680)
    own(w, 20569)
    park(w, SWARMER, 14)
    local near = w.ent.id[park(w, SWARMER, 21)]
    n = watch(w, 100, CLEAVE_HIT)
    check((n[CLEAVE_HIT] or 0) >= 4, "a Cleave on each swing with an enemy 7 from its target")
    eq(n[CLEAVE_HIT], n[HEROIC], "one a swing")
    eq(n.on[near], n[CLEAVE_HIT], "at that enemy")
    eq(rage(w), 4 * n[HEROIC], "and no Rage spent")
    -- A swing that kills its target still cleaves.
    w = run(1680)
    own(w, 20569)
    local s = park(w, SWARMER, 14)
    w.ent.hp[s] = 1
    park(w, SWARMER, 21)
    n = watch(w, 20)
    eq(n[HEROIC], 1, "the killing swing")
    eq(n[CLEAVE_HIT], 1, "and its cleave")
  end },

  { "Heroic Strike takes the strongest enemy still walking in within its reach, else the nearest", function()
    local w = run(1680)
    -- The enemy in contact has the most health of all: it is not walking.
    local c = park(w, SWARMER, 12)
    w.ent.hp[c], w.ent.maxHp[c] = 4000000, 4000000
    local near = w.ent.id[c]
    -- Two slow walkers 18 out, the second with more health.
    local a, b = park(w, SWARMER, 18, 64), park(w, SWARMER, 18, 128)
    w.ent.speed[a], w.ent.speed[b] = 1, 1
    w.ent.hp[b], w.ent.maxHp[b] = 2000000, 2000000
    local strong = w.ent.id[b]
    local n = watch(w, 100, HEROIC)
    check((n[HEROIC] or 0) >= 4, "swings")
    eq(n.on[strong], n[HEROIC], "each at the strongest enemy walking in")
    -- A walker held in place is not walking in: the nearest enemy takes
    -- the swings.
    w = run(1680)
    near = w.ent.id[park(w, SWARMER, 12)]
    local h = park(w, SWARMER, 18, 64)
    w.ent.speed[h] = 1
    w.ent.hp[h], w.ent.maxHp[h] = 2000000, 2000000
    w.ent.stunUntil[h] = 100000000
    n = watch(w, 100, HEROIC)
    check((n[HEROIC] or 0) >= 4, "swings")
    eq(n.on[near], n[HEROIC], "each at the nearest while the walker is stunned")
    -- A walker beyond 20 is out of reach: the nearest enemy takes the swings.
    w = run(1680)
    near = w.ent.id[park(w, SWARMER, 12)]
    w.ent.speed[park(w, SWARMER, 26, 64)] = 1
    n = watch(w, 100, HEROIC)
    check((n[HEROIC] or 0) >= 4, "swings")
    eq(n.on[near], n[HEROIC], "each at the nearest with no walker in reach")
  end },

  { "Raging Blow strikes only while Enraged", function()
    local w = run()
    own(w, 12317)
    own(w, 402911)
    park(w, SWARMER, 14)
    local n = watch(w, 300)
    eq(n[RAGING_BLOW], nil, "not without Enrage")
    Buff.apply(w, w.spec.buffIndex[ENRAGE_BUFF])
    n = watch(w, 20)
    eq(n[RAGING_BLOW], 1, "at once with it")
  end },

  { "Overpower opens on Rended enemies and on the tower's dodges", function()
    local w = run(1680)
    check(cands(w)["11585:0"], "Overpower on offer without Rend")
    own(w, 11585)
    eq(w.spec.abilities[w.spec.abilityIndex[OVERPOWER]].critBp, 2500, "+25% crit chance on Overpower")
    -- Out of the enemy's reach and with no Rend: no Overpower.
    park(w, SWARMER, 14)
    local n = watch(w, 2000, nil, 50)
    check((n[HEROIC] or 0) >= 80, "Heroic Strike swings")
    eq(n[OVERPOWER], nil, "no Overpower on an enemy without Rend")
    -- At the ring, the tower's dodges open it.
    w = run(1680)
    own(w, 11585)
    park(w, ELITE, 13)
    n = watch(w, 4000, nil, 50)
    check((n.dodge or 0) >= 1, "the tower dodges")
    eq(n[OVERPOWER], n.dodge, "an Overpower a dodge")
    -- With Rend, it opens on the Rended enemy.
    w = run(772)
    own(w, 11585)
    park(w, SWARMER, 14)
    n = watch(w, 1200, nil, 50)
    check((n[OVERPOWER] or 0) >= 3, "Overpower opens on the Rended enemy")
  end },

  { "Weaponmaster is one weapon per run", function()
    local w = run(772, { nodes = nodes(1, 2) })
    local c = cands(w)
    check(c["12700:0"] and c["12284:0"] and c["12281:0"], "the three on offer with the node")
    own(w, 12700)
    c = cands(w)
    check(c["12700:0"], "the axe again, up to its picks")
    check(not offered(c, 12281) and not offered(c, 12284), "no other weapon with the axe")
    w = run(772, { nodes = nodes(1, 2) })
    own(w, 12284)
    c = cands(w)
    check(not offered(c, 12281) and not offered(c, 12700), "no other weapon with the mace")
    eq(Mods.sum(w, D.M_ARMOR_PEN, D.TAG_MELEE, D.PHYSICAL), 1500, "the mace: 15% of Armor ignored")
    w = run(772, { nodes = nodes(1, 2) })
    own(w, 12281)
    c = cands(w)
    check(not offered(c, 12700) and not offered(c, 12284), "no other weapon with the sword")
    check(not offered(cands(run(772)), 12700), "none without the node")
  end },

  { "Death Wish is ready again at each wave start", function()
    local w = Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR_WAVES" })
    own(w, 1680)
    own(w, 12328)
    local starts, wishes, wave = {}, {}, w.wave
    while w.status == "running" and w.tick < 4000 do
      if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
      setRage(w, 30)
      Sim.step(w)
      if w.wave ~= wave then starts[#starts + 1], wave = w.tick, w.wave end
      Sim.drainEvents(w, function(kind, a, b)
        if kind == "buff" and a == DW_BUFF and b == 1 then wishes[#wishes + 1] = w.tick end
      end)
    end
    eq(w.status, "won", "the three waves cleared")
    eq(#starts, 3, "three wave starts")
    eq(#wishes, 3, "one Death Wish a wave")
    for i = 1, 3 do
      check(wishes[i] >= starts[i] and (i == 3 or wishes[i] < starts[i + 1]), "Death Wish in wave " .. i)
    end
  end },

  { "Bloodthirst heals the tower 0.2% of its health each time it strikes", function()
    local w = run(1680)
    own(w, 23894)
    local t = w.towerSlot
    w.ent.hp[t] = 500
    park(w, SWARMER, 14)
    local n = watch(w, 300, nil, 50)
    check((n[1022] or 0) >= 2, "Bloodthirst strikes")
    eq(n.heal, n[1022], "one heal a strike")
    eq(n.healed, n.heal * math.floor(w.ent.maxHp[t] * 20 / 10000), "0.2% each")
  end },

  { "Gore Drinker: Bloodthirst's next 3 hits heal 0.4% each", function()
    local w = run(1680, { nodes = nodes(6, 7, 8) })
    own(w, 23894)
    own(w, 1323967)
    local t = w.towerSlot
    w.ent.hp[t] = 500
    park(w, SWARMER, 14)
    local n = watch(w, 300, nil, 50)
    check((n[1022] or 0) >= 2, "Bloodthirst strikes")
    -- Bloodthirst's own heal, one a strike, aside; the last Bloodthirst's
    -- hits may still be to come.
    local gore = n.heal - n[1022]
    check(gore > 3 * (n[1022] - 1) and gore <= 3 * n[1022], "three heals a Bloodthirst")
    eq(n.healed, gore * math.floor(w.ent.maxHp[t] * 40 / 10000) + n[1022] * math.floor(w.ent.maxHp[t] * 20 / 10000),
      "0.4% each, beside Bloodthirst's 0.2%")
  end },

  { "Improved Intercept leaps at a caster mid-cast on a timer of its own; Intercept keeps its cooldown for casts", function()
    local function go(improved)
      local w = run()
      if improved then own(w, 20504) end
      -- The healer, the nearest caster, casts nothing (no enemy near it
      -- is hurt), and a forager nearer still has no cast: the leap passes
      -- both by.
      local healer = w.ent.id[park(w, HEALER, 40)]
      local banshee = w.ent.id[park(w, CASTER, 44, 128)]
      park(w, SWARMER, 30, 64)
      return watch(w, 1200, LEAP_STRIKE), healer, banshee
    end
    local plain = go(false)
    local imp, healer, banshee = go(true)
    check((plain.stopped or 0) >= 2, "Intercept stops casts")
    eq(plain[LEAP_STRIKE], nil, "no leap without the card")
    eq(imp.on[banshee], imp[LEAP_STRIKE], "any leap at the banshee mid-cast")
    eq(imp.on[healer], nil, "never at the nearer healer, which does not cast")
    check((imp.stopped or 0) >= plain.stopped, "as many casts stopped with the card")
    -- On a timer of its own: a caster kept mid-cast, Intercept held, takes
    -- a leap every 10 s.
    local w = run()
    own(w, 20504)
    local s = park(w, CASTER, 44, 128)
    local n = watch(w, 1200, LEAP_STRIKE, nil, casting(s))
    check((n[LEAP_STRIKE] or 0) >= 5, "the leap, every 10 s (" .. tostring(n[LEAP_STRIKE]) .. ")")
    eq(n.on[w.ent.id[s]], n[LEAP_STRIKE], "at the banshee each time")
  end },

  { "Revenge answers blocks; Shield Block makes the next hit a block", function()
    local w = run(6572)
    own(w, 2565)
    park(w, ELITE, 13)
    local n = watch(w, 1000, nil, 50)
    check((n["buff" .. BLOCK_BUFF] or 0) >= 5, "Shield Block every 5 s")
    check((n.block or 0) >= n["buff" .. BLOCK_BUFF], "a block for each")
    check((n[REVENGE] or 0) >= 5, "Revenge answers them")
    check(n[REVENGE] <= n.block + (n.dodge or 0), "and only them")
    -- Shield Block's one charge goes on the first hit.
    w = run(6572)
    park(w, ELITE, 13)
    local b = w.spec.buffIndex[BLOCK_BUFF]
    Buff.apply(w, b)
    local blocked, still = 0, true
    for _ = 1, 60 do
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, bb)
        if kind == "avoid" and bb == 1 then blocked = blocked + 1 end
        if kind == "buff" and a == BLOCK_BUFF and bb == 0 then still = false end
      end)
      if not still then break end
    end
    eq(blocked, 1, "one block")
    check(not still, "spends the buff")
  end },

  { "a dodge opens Revenge", function()
    local w = run(6572)
    park(w, ELITE, 13)
    local dodges, answered = 0, 0
    for _ = 1, 4000 do
      setRage(w, 50)
      Sim.step(w)
      local dodged, blocked, revenge = false, false, false
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "avoid" then
          if b == 1 then blocked = true else dodged = true end
        end
        if kind == "shot" and v == REVENGE then revenge = true end
      end)
      if dodged and not blocked then
        dodges = dodges + 1
        if revenge then answered = answered + 1 end
      end
    end
    check(dodges >= 3, "the tower dodges (" .. dodges .. ")")
    check(answered >= dodges - 1, "a Revenge on each dodge, at most one a 2 s (" .. answered .. " of " .. dodges .. ")")
  end },

  { "Spearing Strike and Heroic Throw are ranged attacks: no melee card hears them", function()
    local w = run(772, { nodes = nodes(1, 2, 3) })
    own(w, 1310222)
    own(w, 29725)
    for _ = 1, 4 do own(w, 12281) end
    own(w, 7386)
    -- Two elites with no cast, so that Intercept leaves them be.
    local s = park(w, ELITE, 45)
    park(w, ELITE, 45, 128)
    local n = watch(w, 600, nil, 50)
    check((n[SPEARING] or 0) >= 3, "Spearing Strike strikes the elites (" .. tostring(n[SPEARING]) .. ")")
    eq(n[HEROIC], nil, "no Weaponmaster swing from it")
    eq(n[SD_EXECUTE], nil, "no Sudden Death from it")
    eq(Effect.armorDown(w, s), 0, "no Sunder from it")
    w = run(1680)
    own(w, 57755)
    own(w, 12322)
    own(w, 7386)
    -- A banshee kept mid-cast with Intercept held: no melee hit at all.
    s = park(w, CASTER, 45)
    n = watch(w, 600, nil, nil, casting(s))
    check((n[HEROIC_THROW] or 0) >= 4, "Heroic Throw strikes the banshee (" .. tostring(n[HEROIC_THROW]) .. ")")
    eq(n[INTERCEPT], nil, "nothing to intercept")
    eq(Effect.armorDown(w, s), 0, "no Sunder from it")
    eq(rage(w), 0, "no Unbridled Wrath from it")
  end },

  { "Shield Bash bashes the nearest enemy in reach when no cast is there to stop", function()
    local w = run(6572, { nodes = nodes(11, 12) })
    own(w, 1672)
    park(w, SWARMER, 14)
    local n = watch(w, 600, nil, 50)
    eq(n.stopped, nil, "nothing to stop")
    check((n[BASH_HIT] or 0) >= 2 and n[BASH_HIT] <= 3, "a bash every 12 s (" .. tostring(n[BASH_HIT]) .. ")")
  end },

  { "Sunder Armor stacks five times, 10% of the Armor each", function()
    local w = run(6572)
    own(w, 7386)
    local s = park(w, SWARMER, 14)
    watch(w, 60)
    local d = Effect.armorDown(w, s)
    check(d >= 1000 and d < 5000, "stacks build (" .. d .. ")")
    watch(w, 300)
    eq(Effect.armorDown(w, s), 5000, "five at most")
  end },

  { "Mortal Strike's wound makes bleeds deal 30% more, not hits", function()
    local w = run(772)
    own(w, 21553)
    local s = park(w, SWARMER, 14)
    local n = watch(w, 300, nil, 50)
    check((n[1012] or 0) >= 1, "Mortal Strike strikes")
    eq(Effect.taken(w, s, D.PHYSICAL, 0, D.TAKEN_HITS), 3000, "bleed ticks +30%")
    eq(Effect.taken(w, s, D.PHYSICAL, 0, D.TAKEN_TICKS), 0, "hits as they were")
  end },

  { "Thunder Clap slows attacks by 20% for 10 s", function()
    local w = run(6572)
    own(w, 11581)
    local s = park(w, SWARMER, 14)
    local n = watch(w, 20, nil, 50)
    eq(n[THUNDER_CLAP], 1, "a clap")
    eq(w.ent.atkSlowBp[s], 2000, "20% slower")
    check(w.ent.atkSlowUntil[s] >= w.tick + 180, "for 10 s")
  end },

  { "Taunt locks the nearest caster mid-cast out for 3 s, a nearer enemy aside, and stops its cast", function()
    local w = run(6572)
    own(w, 355)
    park(w, SWARMER, 12)
    local s = park(w, HEALER, 40, 128)
    local n = watch(w, 330, TAUNT)
    eq(n[TAUNT], nil, "no Taunt at a caster that is not casting")
    n = watch(w, 330, TAUNT, nil, casting(s))
    eq(n[TAUNT], 3, "a Taunt every 8 s")
    eq(n.on[w.ent.id[s]], 3, "each at the healer, not the nearer forager")
    check(w.ent.lockUntil[s] >= w.tick + 1, "locked out")
    -- A banshee casting at 50, where its bolt starts on the approach.
    w = run(6572)
    own(w, 355)
    s = park(w, CASTER, 50)
    local id = w.ent.id[s]
    local tr = Sim.Trigger.rowOf(w, w.spec.abilityIndex[TAUNT])
    local ir = Sim.Trigger.rowOf(w, w.spec.abilityIndex[INTERCEPT])
    -- Taunt and Intercept held until the banshee casts.
    while w.ent.castEnd[s] <= w.tick + 1 and w.tick < 400 do
      w.abl.acc[tr], w.abl.acc[ir] = 100000000, 100000000
      Sim.step(w)
      Sim.drainEvents(w, function() end)
    end
    check(w.ent.castEnd[s] > w.tick + 1, "the banshee casts at 50")
    local hp = w.ent.hp[s]
    w.abl.acc[tr] = 0
    local stopped, at = false, w.tick
    for _ = 1, 3 do
      w.abl.acc[ir] = 100000000
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "castStop" and a == id and v >= at + 59 then stopped = true end
      end)
    end
    check(stopped, "the Taunt stops the cast and locks it out for 3 s")
    eq(w.ent.hp[s], hp, "and deals no damage")
  end },

  { "A cast Taunt or Shield Bash stops comes back after the caster's whole cast cooldown, past its 3 s lockout", function()
    -- Each roster caster's cast cooldown outlasts both lockouts.
    local c = ns.Content.sets.WARRIOR
    local lock = 0
    for _, a in ipairs(c.abilities) do
      if a.id == TAUNT or a.id == SHIELD_BASH then lock = math.max(lock, a.lockTicks) end
    end
    eq(lock, 60, "the lockouts")
    for _, e in ipairs(c.enemies) do
      if (e.castKind or 0) ~= 0 then check(e.castEvery > lock, "kind " .. e.kind .. ": its cast cooldown is longer") end
    end
    -- A banshee casting at 50 has its cast stopped by Taunt; Taunt and
    -- Intercept are then held, and its next cast is timed.
    local w = run(6572)
    own(w, 355)
    local s = park(w, CASTER, 50)
    local id = w.ent.id[s]
    local tr = Sim.Trigger.rowOf(w, w.spec.abilityIndex[TAUNT])
    local ir = Sim.Trigger.rowOf(w, w.spec.abilityIndex[INTERCEPT])
    local stopAt, startAt
    for _ = 1, 800 do
      w.abl.acc[ir] = 100000000
      if stopAt or w.ent.castEnd[s] <= w.tick + 1 then w.abl.acc[tr] = 100000000 else w.abl.acc[tr] = 0 end
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a)
        if kind == "castStop" and a == id and not stopAt then stopAt = w.tick end
        if kind == "castStart" and a == id and stopAt then startAt = startAt or w.tick end
      end)
      if startAt then break end
    end
    check(stopAt and startAt, "a cast stopped, and the next one started")
    local every = c.enemies[CASTER].castEvery
    check(startAt - stopAt >= every, ("the next cast %d ticks later, its cooldown %d"):format(startAt - stopAt, every))
    check(startAt - stopAt > lock, "past the lockout")
  end },

  { "Shield Bash stops a cast at the ring and locks out that cast", function()
    local w = run(6572, { nodes = nodes(11, 12) })
    own(w, 1672)
    local s = park(w, CASTER, 12)
    local id, stopped, locked = w.ent.id[s], 0, 0
    -- Its bash spends the cooldown between casts, so it is made ready
    -- while one is under way.
    local r = Sim.Trigger.rowOf(w, w.spec.abilityIndex[SHIELD_BASH])
    for _ = 1, 600 do
      setRage(w, 50)
      if w.ent.castEnd[s] > w.tick + 1 then w.abl.acc[r] = 0 end
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "interrupt" and v == SHIELD_BASH then stopped = stopped + 1 end
        if kind == "castStop" and a == id and v >= w.tick + 59 then locked = locked + 1 end
      end)
    end
    check(stopped >= 1, "Shield Bash stops a cast")
    check(locked >= 1, "with a 3 s lockout")
  end },

  { "Last Stand: under 25% health, an 8% heal and a Thunder Clap, once a run", function()
    local w = run(6572, { nodes = nodes(11, 12, 13, 14) })
    own(w, 12975)
    local t = w.towerSlot
    park(w, SWARMER, 14)
    local n = watch(w, 40)
    eq(n[LAST_STAND], nil, "not at full health")
    local max = w.ent.maxHp[t]
    w.ent.hp[t] = math.floor(max / 5)
    n = watch(w, 20)
    eq(n[LAST_STAND], 1, "under 25%: it fires")
    eq(n.healed, math.floor(max * 800 / 10000), "an 8% heal")
    w.ent.hp[t] = math.floor(max / 5)
    n = watch(w, 400)
    eq(n[LAST_STAND], nil, "not again in the wave")
    -- Three short waves with the tower held under 25%: one Last Stand in
    -- the whole run, none at the later wave starts.
    w = Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR_WAVES", nodes = nodes(11, 12, 13, 14) })
    own(w, 6572)
    own(w, 12975)
    t = w.towerSlot
    local starts, stands, wave = 0, 0, w.wave
    while w.status == "running" and w.tick < 4000 do
      if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
      local low = math.floor(w.ent.maxHp[t] / 5)
      if w.ent.hp[t] > low then w.ent.hp[t] = low end
      Sim.step(w)
      if w.wave ~= wave then starts, wave = starts + 1, w.wave end
      Sim.drainEvents(w, function(kind, a, b)
        if kind == "area" and b == LAST_STAND then stands = stands + 1 end
      end)
    end
    eq(w.status, "won", "the three waves cleared")
    eq(starts, 3, "three wave starts")
    eq(stands, 1, "one Last Stand in the run")
  end },

  { "Challenging Shout silences every enemy but the bosses for 10 s, only once cast, and answers melee hits", function()
    local w = run(6572, { nodes = nodes(11), ult = 11 })
    local a = park(w, HUNTER, 90)
    local c = park(w, CASTER, 44, 64)
    local m = park(w, ELITE, 13, 128)
    local boss = park(w, BOSS, 50, 192)
    -- Enemies on the field before the shout: nothing is silenced.
    local n = watch(w, 60)
    eq(n[SHOUT_SILENCE], nil, "no shout before the ultimate")
    for _, s in ipairs({ a, c, m }) do check(w.ent.lockUntil[s] <= w.tick + 1, "not silenced yet") end
    Sim.queueInput(w, "ult")
    n = watch(w, 100)
    eq(n[SHOUT_SILENCE], 1, "one shout")
    for _, s in ipairs({ a, c, m }) do check(w.ent.lockUntil[s] > w.tick + 50, "silenced for 10 s, far or near") end
    check(w.ent.lockUntil[boss] <= w.tick, "the boss spared")
    check((n[SHOUT_COUNTER] or 0) >= 1, "a counter-strike on a melee hit")
  end },

  { "Recklessness: every hit a crit, 20% more damage taken; Unchained Fury undoes the second", function()
    local w = run(1680, { nodes = nodes(6), ult = 6 })
    park(w, SWARMER, 30)
    Sim.queueInput(w, "ult")
    watch(w, 2)
    check(Mods.sum(w, D.M_CRIT, D.TAG_MELEE, D.PHYSICAL) >= 10000, "every hit a crit")
    -- Whirlwind's Berserker Stance takes 10% more throughout.
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), 3000, "20% more damage taken, on Berserker Stance's 10%")
    eq(Mods.sum(w, D.M_LEECH, 0, 0), 2500, "25% of the damage dealt heals the tower")
    watch(w, 302)
    eq(Mods.sum(w, D.M_LEECH, 0, 0), 0, "for the ultimate's 15 s")
    w = run(1680, { nodes = nodes(6, 7, 8, 9, 10), ult = 6 })
    park(w, SWARMER, 30)
    Sim.queueInput(w, "ult")
    local n = watch(w, 2)
    eq(n["buff" .. UNCHAINED_BUFF], 1, "Unchained Fury's buff")
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), 1000, "no more damage taken than the stance's")
    watch(w, 302)
    eq(Mods.sum(w, D.M_LEECH, 0, 0), 0, "Unchained Fury leaves the leech at 15 s")
    watch(w, 330)
    eq(Mods.sum(w, D.M_TAKEN, 0, 0), 1000, "nor once both end")
  end },

  { "Mocking Banner has the tower's Armor", function()
    local w = run(1680, { nodes = nodes(1, 16), ult = 1 })
    park(w, SWARMER, 40)
    Sim.queueInput(w, "place", 20 * SUB, 30 * SUB)
    watch(w, 5)
    local found
    for i = 1, w.ent.orderN do
      local s = w.ent.order[i]
      if w.ent.alive[s] and w.ent.kind[s] == K_BANNER then found = s end
    end
    check(found, "a banner stands")
    eq(w.ent.armor[found], 70, "Armor 70")
  end },

  { "Sudden Death answers melee hits, never a Bladestorm pulse", function()
    local w = run(772, { nodes = nodes(1, 2, 3), ult = 1 })
    own(w, 29725)
    -- One enemy in reach takes the swings; the others stand out of reach,
    -- where only the pulses hit them.
    local near = w.ent.id[park(w, SWARMER, 14)]
    for k = 0, 7 do park(w, SWARMER, 50, k * 32) end
    Sim.queueInput(w, "ult")
    local n = watch(w, 2000, SD_EXECUTE, 50)
    check((n[BS_PULSE] or 0) == 6, "six pulses over the far enemies")
    local far = 0
    for id, k in pairs(n.on) do if id ~= near then far = far + k end end
    check((n.on[near] or 0) >= 3, "Sudden Death Executes the enemy in reach")
    eq(far, 0, "and never one only a pulse hit")
  end },

  { "Bladestorm pulses six times, eight and Rending with Unending Storm", function()
    local w = run(1680, { nodes = nodes(1), ult = 1 })
    park(w, SWARMER, 30)
    park(w, SWARMER, 50)
    Sim.queueInput(w, "ult")
    local n = watch(w, 300)
    eq(n[BS_PULSE], 6, "six pulses")
    eq(n[BS_REND], nil, "no Rend without the node")
    w = run(1680, { nodes = nodes(1, 2, 3, 4, 5), ult = 1 })
    park(w, SWARMER, 30)
    Sim.queueInput(w, "ult")
    n = watch(w, 300)
    eq(n[BS_PULSE], 8, "eight with Unending Storm")
    eq(n[BS_REND], 8, "each one Rending")
  end },

  { "every MELEE attack reaches 28 or less, the leaps aside", function()
    local c = ns.Content.sets.WARRIOR
    local n = 0
    -- The farthest an enemy in contact stands from the tower's centre.
    local contact = 0
    for _, e in ipairs(c.enemies) do contact = math.max(contact, c.tower.radius + e.radius) end
    eq(contact, 14, "a body in contact within 14")
    for _, a in ipairs(c.abilities) do
      if (a.tags or 0) % (2 * D.TAG_MELEE) >= D.TAG_MELEE then
        n = n + 1
        local reach = math.max(a.range or 0, a.radius or 0)
        if LEAPS[a.id] then
          check(a.act == D.ACT_STRIKE or a.act == D.ACT_INTERRUPT, a.id .. ": a leap strikes one target")
        else
          check(reach <= 28, a.id .. " reaches " .. reach .. ", over 28")
        end
        -- A splash lands within its radius of a target in contact.
        check(contact + (a.splash or 0) <= 28, a.id .. "'s splash lands past 28")
      end
    end
    check(n >= 20, "the MELEE attacks counted")
    for _, card in ipairs(c.cards) do
      for _, t in ipairs(card.triggers or {}) do
        if t.effect == D.EFF_CLEAVE then check(t.b <= 28, card.id .. "'s cleave reaches " .. t.b .. ", over 28") end
      end
    end
  end },

  { "the base attack of every family is Heroic Strike, a melee swing with no fallback", function()
    local c = ns.Content.sets.WARRIOR
    eq(table.concat(c.tower.abilities, " "), HEROIC .. " " .. INTERCEPT, "the swing and the interrupt")
    local heroic = row("abilities", HEROIC)
    eq(heroic.tags, D.TAG_MELEE + D.TAG_SWING, "a melee swing")
    check(heroic.range <= 28, "in reach of the ring")
    eq(heroic.orElse, nil, "nothing fires in its place")
    for _, a in ipairs(c.abilities) do eq(a.orElse == nil or a.id == SHIELD_BASH, true, a.id .. ": no fallback") end
    local kit = row("cards", 78)
    eq(kit.kit, 1, "Heroic Strike is the kit card")
    eq(table.concat(kit.abilities, " "), tostring(HEROIC), "and holds the swing alone")
    for _, starter in ipairs(STARTERS) do
      local w = run(starter)
      park(w, ELITE, 13)
      local n = watch(w, 240)
      check((n[HEROIC] or 0) >= 9, starter .. ": a swing every 1.2 s at the ring")
    end
  end },

  { "an Arms run sweeps the ring and a Protection run claps it before any pick past the starter", function()
    -- A run on the roster: the starter draft, then wave 1 up to the draft
    -- that ends it.
    for _, c in ipairs({ { 772, SWEEP_AREA }, { 6572, THUNDER_CLAP } }) do
      local w = Sim.newRun({ seed = 1000 + 7919, keystone = 1, class = "WARRIOR" })
      eq(w.draft.open, 1, c[1] .. ": the starter draft")
      local pick
      for i = 1, w.draft.offerN do
        if w.spec.cards[w.draft.card[i]].id == c[1] then pick = i end
      end
      Sim.queueInput(w, "pick", pick)
      Sim.step(w)
      eq(w.draft.open, 0, c[1] .. ": picked")
      local fired = 0
      while w.draft.open == 0 and w.status == "running" and w.wave <= 1 do
        Sim.step(w)
        Sim.drainEvents(w, function(kind, a, b) if kind == "area" and b == c[2] then fired = fired + 1 end end)
      end
      eq(w.wave, 1, c[1] .. ": wave 1, before its draft")
      check(fired >= 2, c[1] .. ": " .. c[2] .. " clears the ring in wave 1 (" .. fired .. ")")
    end
  end },

  { "Sweeping Strikes: a melee hit with another enemy beside its target sweeps 7 at the ring, for no charge", function()
    local function ring(w, n)
      local out = {}
      for k = 1, n do out[k] = park(w, SWARMER, 10 + k % 3, k * 20) end
      return out
    end
    -- One enemy alone: the buff never starts (two within 20), nothing
    -- sweeps.
    local w = run(772)
    park(w, SWARMER, 12)
    local n = watch(w, 400, nil, 50)
    eq(n["buff" .. SWEEP_BUFF], nil, "no Sweeping Strikes with one enemy")
    eq(n[SWEEP_AREA], nil, "no sweep")
    -- Twelve at the ring: each sweep hits 7 of them, beside the hit's own
    -- target.
    w = run(772)
    local foes = ring(w, 12)
    local swept, sweeps = {}, 0
    for _ = 1, 200 do
      setRage(w, 50)
      local before = {}
      for k, s in ipairs(foes) do before[k] = w.ent.hp[s] end
      Sim.step(w)
      local sweep = false
      Sim.drainEvents(w, function(kind, a, b) if kind == "area" and b == SWEEP_AREA then sweep = true end end)
      if sweep then
        sweeps = sweeps + 1
        local hurt = 0
        for k, s in ipairs(foes) do if w.ent.hp[s] < before[k] then hurt = hurt + 1 end end
        swept[#swept + 1] = hurt
      end
    end
    check(sweeps >= 6, "sweeps on the hits (" .. sweeps .. ")")
    for _, h in ipairs(swept) do check(h >= 7 and h <= 8, "7 swept, beside the hit's target (" .. h .. ")") end
    -- Nine charges, which the sweeps do not spend: twelve swings, one a
    -- tick, sweep nine times (no Rage, so Rend stays out).
    w = run(772)
    ring(w, 12)
    Buff.apply(w, w.spec.buffIndex[SWEEP_BUFF])
    local r = Sim.Trigger.rowOf(w, w.spec.abilityIndex[SWEEPING])
    local hr = Sim.Trigger.rowOf(w, w.spec.abilityIndex[HEROIC])
    local k = 0
    for _ = 1, 12 do
      w.abl.acc[r], w.abl.acc[hr] = 100000000, 100000000
      setRage(w, 0)
      check(Sim.Abil.fire(w, hr), "a swing")
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b) if kind == "area" and b == SWEEP_AREA then k = k + 1 end end)
    end
    eq(k, 9, "nine sweeps a buff")
    -- Its talent: one more swept per pick, on the sweep alone.
    w = run(772)
    check(offered(cands(w), 12292), "the talent on offer with Sweeping Strikes")
    own(w, 12292)
    eq(Mods.sum(w, D.M_CAP, D.TAG_MELEE + SWEEPING_T, D.PHYSICAL), 1, "+1 to the sweep's cap")
    eq(Mods.sum(w, D.M_CAP, D.TAG_MELEE + SWEEP, D.PHYSICAL), 0, "none to Whirlwind's")
    check(not offered(cands(run(1680)), 12292), "the talent only with Sweeping Strikes")
  end },

  -- The ring clear that comes with each starter kills the first wave's
  -- bodies in one rank-1 hit, Armor included, so that one pass of it
  -- clears a wave-1 pack. Two bodies at wave 1's scale stand at 18,
  -- inside every clear's radius of 20 and out of the swing's reach of 16;
  -- the sweep's swing takes a sturdy enemy parked at 14 beside them. The
  -- page states the hits.
  { "each ring clear kills a wave-1 forager and a wave-1 skeleton in one rank-1 hit", function()
    local R = ns.Content.roster
    local SKELETON = 6
    local enemies = ns.Content.sets.WARRIOR_TEST.enemies
    eq(enemies[SWARMER].kind .. " " .. enemies[SKELETON].kind, R.kinds.FORAGER .. " " .. R.kinds.SKELETON,
      "the forager's and the skeleton's indices")
    local said = {}
    for _, case in ipairs({ { C_REND, SWEEP_AREA }, { C_WHIRLWIND, WHIRLWIND }, { C_REVENGE, THUNDER_CLAP } }) do
      local w = run(case[1])
      park(w, SWARMER, 14)
      local function body(e, ray)
        local s = World.spawnEnemy(w, e, ray, 18 * SUB, R.waves[1].scale)
        w.ent.speed[s] = 0
        w.grid.stale = true
        return s
      end
      local f, k = body(SWARMER, 3), body(SKELETON, 6)
      local fid, kid = w.ent.id[f], w.ent.id[k]
      eq(w.ent.maxHp[f] .. " " .. w.ent.maxHp[k] .. " " .. w.ent.armor[k], "32 38 25",
        case[1] .. ": the forager's and the skeleton's health and Armor")
      local fired, hit = 0, {}
      for _ = 1, 400 do
        setRage(w, 50)
        Sim.step(w)
        Sim.drainEvents(w, function(kind, a, b, x, y, v)
          if kind == "area" and b == case[2] then fired = fired + 1 end
          if kind == "hit" and (b == fid or b == kid) then hit[b] = (hit[b] or 0) + 1 end
          if kind == "hit" and b == kid and not said[case[2]] then said[case[2]] = math.floor(v / 2) end
          if kind == "hit" and (b == fid or b == kid) then check(v % 2 == 0, case[1] .. ": a plain hit, no crit") end
        end)
        if fired > 0 then break end
      end
      eq(fired, 1, case[1] .. ": its ring clear fires")
      eq((hit[fid] or 0) .. " " .. (hit[kid] or 0), "1 1", case[1] .. ": one hit on each body")
      check(not w.ent.alive[f] or w.ent.id[f] ~= fid, case[1] .. ": the forager falls")
      check(not w.ent.alive[k] or w.ent.id[k] ~= kid, case[1] .. ": the skeleton falls")
    end
    -- The hit before Armor, from the skeleton's: what the page states.
    local c = ns.Content.sets.WARRIOR
    local function plain(id)
      for _, a in ipairs(c.abilities) do if a.id == id then return a.power end end
    end
    local page = T.readFile(T.root .. "/docs/classes/warrior.md"):gsub("%s+", " ")
    local stance = 10000 + row("cards", C_WHIRLWIND).mods[3].value
    local function full(id, bp) return math.floor(c.unit * plain(id) / 10000 * (bp or 10000) / 10000) end
    local phrase = ("the sweep deals %d (%d through the skeleton's Armor), Whirlwind %d with Berserker Stance (%d), "
      .. "Thunder Clap %d (%d)"):format(full(SWEEP_AREA), said[SWEEP_AREA], full(WHIRLWIND, stance), said[WHIRLWIND],
      full(THUNDER_CLAP), said[THUNDER_CLAP])
    check(page:find(phrase, 1, true), "warrior.md does not say: " .. phrase)
  end },

  { "Thunder Clap comes with Revenge; its talent raises its damage and needs it", function()
    local w = run(6572)
    check(T.ownedRow(w, THUNDER_CLAP, w.towerSlot) > 0, "Thunder Clap from the starter")
    park(w, SWARMER, 14)
    park(w, SWARMER, 18, 128)
    local n = watch(w, 260, nil, 50)
    check((n[THUNDER_CLAP] or 0) >= 2, "it claps every 6 s (" .. tostring(n[THUNDER_CLAP]) .. ")")
    check(offered(cands(w), 11581), "its talent on offer")
    check(offered(cands(w), 12287), "Improved Thunder Clap on offer with Revenge alone")
    own(w, 11581)
    eq(Mods.sum(w, D.M_DAMAGE, D.TAG_MELEE + CLAP, D.PHYSICAL) - Mods.sum(w, D.M_DAMAGE, D.TAG_MELEE, D.PHYSICAL), 3000,
      "+30% Thunder Clap damage")
    check(not offered(cands(run(772)), 11581), "the talent only with Thunder Clap")
    check(not offered(cands(run(772)), 12287), "nor Improved Thunder Clap")
  end },

  { "Intercept stops a cast started on the approach, out to 58", function()
    local w = run()
    local s = park(w, HUNTER, 58)
    local id = w.ent.id[s]
    local ir = Sim.Trigger.rowOf(w, w.spec.abilityIndex[INTERCEPT])
    while w.ent.castEnd[s] <= w.tick + 1 and w.tick < 400 do
      w.abl.acc[ir] = 100000000
      Sim.step(w)
      Sim.drainEvents(w, function() end)
    end
    check(w.ent.castEnd[s] > w.tick + 1, "the hunter casts at 58")
    w.abl.acc[ir] = 0
    local stopped = false
    for _ = 1, 3 do
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "interrupt" and b == id and v == INTERCEPT then stopped = true end
      end)
    end
    check(stopped, "Intercept stops it")
  end },

  { "the leaps and Heroic Throw pass over a caster at the ring and a stunned one", function()
    local function go(starter, card, header, id, stun)
      local w = run(starter, header)
      own(w, card)
      local ns = park(w, HEALER, 12)
      local held = park(w, CASTER, 45, 64)
      if stun then w.ent.stunUntil[held] = 100000 end
      local fs = park(w, CASTER, 55, 128)
      -- Every one of them mid-cast, the stunned one included.
      local keep = casting(ns, held, fs)
      local function each(w2)
        keep(w2)
        w2.ent.castEnd[held] = w2.tick + 1000
      end
      return watch(w, 60, id, 0, each), w.ent.id[ns], w.ent.id[held], w.ent.id[fs]
    end
    for _, c in ipairs({ { 772, 11578, nil, CHARGE }, { 6572, 1310317, { nodes = nodes(11, 12, 13) }, CHARGE_V },
      { 1680, 20504, nil, LEAP_STRIKE } }) do
      local n, near, held, far = go(c[1], c[2], c[3], c[4], true)
      check((n[c[4]] or 0) >= 1, c[4] .. " fires")
      eq(n.on[near], nil, c[4] .. ": not at the caster at the ring")
      eq(n.on[held], nil, c[4] .. ": not at a stunned caster")
      eq(n.on[far], n[c[4]], c[4] .. ": at the caster mid-cast walking in")
    end
    local n, near, held = go(1680, 57755, nil, HEROIC_THROW, false)
    check((n[HEROIC_THROW] or 0) >= 1, "Heroic Throw fires")
    eq(n.on[near], nil, "Heroic Throw: not at the caster in reach")
    eq(n.on[held], n[HEROIC_THROW], "Heroic Throw: at the nearest caster out of reach")
    -- Out to 60: a caster at 58 behind a forager at 30.
    local w = run(1680)
    own(w, 57755)
    park(w, SWARMER, 30)
    local hunter = park(w, HUNTER, 58, 64)
    local far = w.ent.id[hunter]
    n = watch(w, 60, HEROIC_THROW, nil, casting(hunter))
    check((n[HEROIC_THROW] or 0) >= 1 and n.on[far] == n[HEROIC_THROW], "Heroic Throw at the caster at 58")
  end },

  { "Spearing Strike takes a caster mid-cast, else an elite or a boss, stunned or not, never a plain enemy", function()
    local w = run(772)
    own(w, 1310222)
    park(w, SWARMER, 30)
    local walker = park(w, SWARMER, 50, 128)
    w.ent.speed[walker] = 1
    local idle = park(w, HEALER, 40, 160)
    local n = watch(w, 400, SPEARING, 50)
    eq(n[SPEARING], nil, "no Spearing Strike at foragers, walking or standing, or at a caster not casting")
    local es = park(w, ELITE, 55, 64)
    local elite = w.ent.id[es]
    n = watch(w, 200, SPEARING, 50)
    check((n[SPEARING] or 0) >= 1, "Spearing Strike fires at the elite")
    eq(n.on[elite], n[SPEARING], "at the elite each time, past the nearer caster not casting")
    -- Rattlegore casts nothing: stunned, it is still an elite to strike.
    w.ent.stunUntil[es] = 100000000
    n = watch(w, 200, SPEARING, 50)
    check((n[SPEARING] or 0) >= 1 and n.on[elite] == n[SPEARING], "Spearing Strike at the stunned elite")
    local hs = park(w, HEALER, 58, 192)
    local healer = w.ent.id[hs]
    n = watch(w, 200, SPEARING, 50, casting(hs))
    check((n[SPEARING] or 0) >= 1, "Spearing Strike fires at the healer")
    eq(n.on[healer], n[SPEARING], "a caster mid-cast before the nearer elite")
    eq(n.on[w.ent.id[idle]], nil, "never the caster that is not casting")
    w = run(772)
    own(w, 1310222)
    local boss = w.ent.id[park(w, BOSS, 50)]
    n = watch(w, 200, SPEARING, 50)
    check((n[SPEARING] or 0) >= 1 and n.on[boss] == n[SPEARING], "Spearing Strike at a boss")
  end },

  { "every Warrior card has its rarity", function()
    local want = {
      [78] = 1, [772] = 1, [21553] = 2, [11585] = 1, [20662] = 2, [1310222] = 1, [11578] = 1,
      [12292] = 2, [1289682] = 2, [12834] = 2, [16493] = 3, [12296] = 2, [12700] = 2, [12284] = 2, [12281] = 2,
      [29725] = 3, [402927] = 3, [1680] = 1, [23894] = 2, [12328] = 2, [57755] = 1, [20569] = 1,
      [12323] = 1, [23584] = 2, [12317] = 1, [12319] = 2, [12320] = 1, [12322] = 1, [1310315] = 2, [20504] = 2,
      [402911] = 3, [1323967] = 4, [18499] = 3, [6572] = 1, [23925] = 2, [11581] = 1, [12809] = 2,
      [2565] = 1, [355] = 1, [12797] = 2, [12298] = 1, [16538] = 1, [12287] = 1, [7386] = 2, [1672] = 3,
      [1310317] = 3, [12975] = 3,
    }
    local shared, n = {}, 0
    for _, c in ipairs(ns.Content.shared.cards) do shared[c.id] = true end
    for _, c in ipairs(ns.Content.sets.WARRIOR.cards) do
      if not shared[c.id] then
        n = n + 1
        eq(c.rarity or 1, want[c.id], c.id .. "'s rarity")
      end
    end
    eq(n, 47, "the class's 47 cards")
  end },

  { "an extra attack never sweeps, and spends a Sweeping Strikes charge", function()
    -- Overpower on the tower's dodges, alone in its tick: the swing is
    -- held, and at 0 Rage Rend waits. In Battle Stance Overpower is free.
    local w = run(772)
    own(w, 11585)
    park(w, ELITE, 13)
    park(w, SWARMER, 17)
    park(w, SWARMER, 16, 8)
    local hr = Sim.Trigger.rowOf(w, w.spec.abilityIndex[HEROIC])
    local r = Sim.Trigger.rowOf(w, w.spec.abilityIndex[SWEEPING])
    local b = w.spec.buffIndex[SWEEP_BUFF]
    local op, sweeps, spent = 0, 0, 0
    for _ = 1, 4000 do
      w.abl.acc[hr], w.abl.acc[r] = 100000000, 100000000
      setRage(w, 0)
      local br = Buff.apply(w, b)
      local before = w.buf.charges[br]
      Sim.step(w)
      local fired = false
      Sim.drainEvents(w, function(kind, a, bb, x, y, v)
        if kind == "shot" and v == OVERPOWER then fired = true end
        if kind == "area" and bb == SWEEP_AREA then sweeps = sweeps + 1 end
      end)
      if fired then
        op = op + 1
        if w.buf.charges[br] < before then spent = spent + 1 end
      end
    end
    check(op >= 2, "Overpower answers the dodges (" .. op .. ")")
    eq(sweeps, 0, "and never sweeps")
    eq(spent, op, "each one spends a charge")
  end },

  { "a starter's Rank cards raise its ring clear: Rend the sweep, Revenge Thunder Clap", function()
    -- The rank a row acts at, its rankOf read.
    local function rank(w, id)
      local r = T.ownedRow(w, id, w.towerSlot)
      return r > 0 and Effect.rankAt(w, r, w.spec.abilities[w.spec.abilityIndex[id]]) or 0
    end
    local w = run(772)
    eq(rank(w, SWEEP_AREA), 1, "the sweep at rank 1")
    own(w, 772, 2)
    eq(rank(w, REND), 2, "Rend Rank II")
    eq(rank(w, SWEEP_AREA), 2, "raises the sweep")
    own(w, 78, 2)
    eq(rank(w, HEROIC), 2, "Heroic Strike Rank II")
    eq(rank(w, SWEEP_AREA), 2, "leaves the sweep at Rend's rank")
    w = run(6572)
    own(w, 6572, 2)
    eq(rank(w, REVENGE), 2, "Revenge Rank II")
    eq(rank(w, THUNDER_CLAP), 2, "raises Thunder Clap")
  end },

  { "beyond 28 the Warrior strikes only casters mid-cast, elites and bosses, a few percent of its attacks", function()
    local World, Target = Sim.World, Sim.Target
    local push, strike, SUB = World.pushEvent, Effect.strike, World.SUB
    -- An enemy a far attack may take, each with its frame on the board: a
    -- boss, an elite, a caster mid-cast.
    local function reason(w, s)
      local fl = w.ent.flags[s]
      return fl % 4 >= 2 or fl % 2 == 1 or Target.hasMark(w, s, D.MARK_CASTING)
    end
    -- What may still act on another enemy beyond 28: Intercept, which
    -- stops the cast before it strikes, and Piercing Howl's slow, an area
    -- of 30 around the tower. These runs own no tree node, so no ultimate
    -- and no banner.
    local EXEMPT = { [INTERCEPT] = true, [PIERCING_HOWL] = true }
    local function slotOf(w, id)
      local ent = w.ent
      for i = 1, ent.orderN do
        local s = ent.order[i]
        if ent.id[s] == id then return s end
      end
    end
    for f = 1, 3 do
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
      -- Every application of a tower-side ability to an enemy, power 0
      -- (slows, stuns, lockouts) included.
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
        for _, i in ipairs({ 201, 202 }) do T.Balance.play(Sim, "WARRIOR", "family" .. f, 1, 1000 + 7919 * i) end
      end)
      World.pushEvent, Effect.strike = push, strike
      if not ok then error(err, 0) end
      io.write(("     family %d: %d of %d attacks beyond 28 (%.1f%%), %d Intercepts and slows on others\n"):format(f,
        far, attacks, 100 * far / attacks, exempt))
      check(far > 0, "family " .. f .. ": Intercept and the casters' answers reach out")
      local wrong = {}
      for _, id in ipairs(T.sortedKeysAny(plain)) do wrong[#wrong + 1] = id .. " x" .. plain[id] end
      eq(table.concat(wrong, ", "), "", "family " .. f .. ": beyond 28 on an enemy with no cast bar or elite frame")
      check(far * 100 < attacks * 8, ("family %d: %.1f%% of attacks beyond 28, over 8%%"):format(f, 100 * far / attacks))
    end
  end, 3 },

  { "with every tree node, beyond 28 the Warrior strikes casters mid-cast, elites, bosses, its tree's areas and a leap's target", function()
    local World, Target, Abil = Sim.World, Sim.Target, Sim.Abil
    local strike, fireAt, SUB = Effect.strike, Abil.fireAt, World.SUB
    local function reason(w, s)
      local fl = w.ent.flags[s]
      return fl % 4 >= 2 or fl % 2 == 1 or Target.hasMark(w, s, D.MARK_CASTING)
    end
    -- Beyond 28 on any enemy: Intercept, Piercing Howl's slow, and the
    -- tree's areas: Bladestorm's pulse, Unending Storm's Rend and the
    -- banner's taunt.
    local EXEMPT = { [INTERCEPT] = true, [PIERCING_HOWL] = true, [BS_PULSE] = true, [BS_REND] = true,
      [BANNER_TAUNT] = true }
    -- The firings under way, by ability id: a strike fired by a leap's hit
    -- (an extra or a cleave off it) lands on or beside the leap's target.
    local stack, leaps = {}, 0
    for f = 1, 3 do
      local plain, offLeap, farthest = {}, 0, 0
      Abil.fireAt = function(w, r, ...)
        local id = w.spec.abilities[w.abl.spec[r]].id
        stack[#stack + 1] = id
        if LEAPS[id] then leaps = leaps + 1 end
        local out = { pcall(fireAt, w, r, ...) }
        if LEAPS[id] then leaps = leaps - 1 end
        stack[#stack] = nil
        if not out[1] then error(out[2], 0) end
        return unpack(out, 2)
      end
      Effect.strike = function(w, ctx, tgt)
        local ent, t = w.ent, w.towerSlot
        if ent.alive[tgt] and ent.team[ctx.src] ~= World.TEAM_ENEMY then
          local dx, dy = (ent.x[tgt] - ent.x[t]) / SUB, (ent.y[tgt] - ent.y[t]) / SUB
          local d2 = dx * dx + dy * dy
          if d2 > 28 * 28 and not reason(w, tgt) then
            local id = w.spec.abilities[w.abl.spec[ctx.row]].id
            if EXEMPT[id] or LEAPS[id] then
              -- The tree's areas and the leaps themselves.
            elseif leaps > 0 then
              offLeap = offLeap + 1
              if d2 > farthest then farthest = d2 end
            else
              plain[id] = (plain[id] or 0) + 1
            end
          end
        end
        return strike(w, ctx, tgt)
      end
      -- Keystone 9, whose cap holds the whole tree.
      local at = T.Balance.loadoutAt(Sim, "WARRIOR", { nodes = 2 ^ 16 - 1, ult = 5 * (f - 1) + 1 }, 9)
      local ok, err = pcall(function()
        for _, i in ipairs({ 201, 202 }) do T.Balance.play(Sim, "WARRIOR", "family" .. f, 9, 1000 + 7919 * i, at) end
      end)
      Abil.fireAt, Effect.strike = fireAt, strike
      if not ok then error(err, 0) end
      io.write(("     family %d: %d strikes off a leap beyond 28 on an enemy showing nothing, the farthest at %.1f\n")
        :format(f, offLeap, math.sqrt(farthest)))
      local wrong = {}
      for _, id in ipairs(T.sortedKeysAny(plain)) do wrong[#wrong + 1] = id .. " x" .. plain[id] end
      eq(table.concat(wrong, ", "), "", "family " .. f .. ": beyond 28 on an enemy with no cast bar or elite frame")
      check(farthest <= 60 * 60, ("family %d: a strike off a leap at %.1f, beyond 60"):format(f, math.sqrt(farthest)))
    end
  end, 3 },

  { "the ability rows: the starters' Sweeping Strikes and Thunder Clap read their own names, in whole runs", function()
    local _, L = T.localeKeys()
    local c = T.client()
    local lns = { Sim = Sim, Content = ns.Content }
    c.load("UI/Labels.lua", lns)
    local Labels = lns.Labels
    -- Every row a tower ability can show, by ability: its name and icon.
    -- The starters' second spells read their own; every other ability
    -- reads the card or node that lists it.
    local want = {
      [INTERCEPT] = { "Intercept", 132307 }, [BANNER] = { "Banner", 132483 },
      [1006] = { "Bladestorm", 236303 }, [BS_PULSE] = { "Bladestorm", 236303 }, [1008] = { "Recklessness", 132109 },
      [1009] = { "Challenging Shout", 132091 }, [SHOUT_COUNTER] = { "Challenging Shout", 132091 },
      [SHOUT_SILENCE] = { "Challenging Shout", 132091 }, [BS_REND] = { "Unending Storm", 236303 },
      [REND] = { "Rend", 132155 }, [SWEEPING] = { "Sweeping Strikes", 132306 },
      [SWEEP_AREA] = { "Sweeping Strikes", 132306 }, [MORTAL] = { "Mortal Strike", 132355 },
      [OVERPOWER] = { "Overpower", 132223 }, [EXECUTE] = { "Execute", 135358 },
      [SPEARING] = { "Spearing Strike", 135124 }, [CHARGE] = { "Charge", 132337 },
      [SD_EXECUTE] = { "Sudden Death", 132346 }, [1018] = { "Victory Rush", 132342 },
      [1040] = { "Anger Management", 135881 },
      [WHIRLWIND] = { "Whirlwind", 132369 }, [BLOODTHIRST] = { "Bloodthirst", 136012 },
      [1023] = { "Death Wish", 136146 }, [HEROIC_THROW] = { "Heroic Throw", 132453 },
      [OFFHAND] = { "Dual Wield", 132147 }, [1026] = { "Dual Wield", 132147 },
      [LEAP_STRIKE] = { "Improved Intercept", 132307 }, [RAGING_BLOW] = { "Raging Blow", 132215 },
      [PIERCING_HOWL] = { "Piercing Howl", 136147 }, [CLEAVE_HIT] = { "Cleave", 132338 },
      [1042] = { "Berserker Rage", 136009 },
      [REVENGE] = { "Revenge", 132353 }, [THUNDER_CLAP] = { "Thunder Clap", 136105 },
      [SHIELD_SLAM] = { "Shield Slam", 134951 }, [1034] = { "Concussion Blow", 132325 },
      [TAUNT] = { "Taunt", 136080 }, [CHARGE_V] = { "Vanguard Charge", 132337 },
      [SHIELD_BLOCK] = { "Shield Block", 132110 }, [SHIELD_BASH] = { "Shield Bash", 132357 },
      [BASH_HIT] = { "Shield Bash", 132357 }, [LAST_STAND] = { "Last Stand", 135871 },
    }
    local spec = Sim.compile(ns.Content.sets.WARRIOR)
    for a = 1, spec.abilityN do
      local id = spec.abilities[a].id
      local key, icon = Labels.describe(spec, "WARRIOR", id)
      local v = want[id]
      eq(key and rawget(L, key), v and v[1], id .. "'s row")
      eq(icon, v and v[2], id .. "'s icon")
    end
    eq(Labels.describe(spec, "WARRIOR", HEROIC), nil, "Heroic Strike, the base attack, makes no row")
    -- Whole runs of each family (from seed i = 3; from i = 21 for
    -- Protection, whose runs on i = 4-20 fall before a boss stands), its
    -- ultimate's node owned and called once a boss stands, seed after seed
    -- until a run calls it, at most 20 seeds: every row the tower shows in
    -- those runs reads as above, and the starter's second spell shows
    -- under its own name. Arms and Fury play the tower of twice the
    -- health (WARRIOR_TOUGH): under the run threats their runs on the
    -- Warrior's own tower end before the end boss on every one of these
    -- seeds, so their ultimate is never called.
    local names = { { "Rend", "Sweeping Strikes" }, { "Whirlwind" }, { "Revenge", "Thunder Clap" } }
    for f = 1, 3 do
      local pick = T.Balance.makePicker("family" .. f, { "arms", "fury", "protection" })
      local first = 5 * (f - 1) + 1
      local ult, shown, wrong, rowsN = false, {}, {}, 0
      local ends = {}
      local from = f == 3 and 21 or 3
      for i = from, from + 19 do
        local seed = 1000 + 7919 * i
        local w = Sim.newRun({ seed = seed, keystone = 1, class = f <= 2 and "WARRIOR_TOUGH" or "WARRIOR",
          nodes = nodes(first), ult = first })
        local state = { r = 1 + seed % 2147483646 }
        local tower = w.ent.id[w.towerSlot]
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
              local key, icon = Labels.describe(w.spec, "WARRIOR", id)
              if key then
                local name = rawget(L, key)
                shown[name] = (shown[name] or 0) + 1
                rowsN = rowsN + 1
                if not (want[id] and want[id][1] == name and want[id][2] == icon) then wrong[id] = name end
              end
            end
          end)
        end
        ends[#ends + 1] = ("i %d %s on wave %d"):format(i, w.status, w.wave)
        if ult then break end
      end
      check(ult, ("family %d: the ultimate is called (the runs: %s)"):format(f, table.concat(ends, ", ")))
      local list = {}
      for _, id in ipairs(T.sortedKeysAny(wrong)) do list[#list + 1] = id .. " " .. tostring(wrong[id]) end
      eq(table.concat(list, ", "), "", "family " .. f .. ": rows that read another name")
      for _, name in ipairs(names[f]) do check((shown[name] or 0) > 0, "family " .. f .. ": " .. name .. " shows") end
      io.write(("     family %d (%s): %d rows, Rend %d, Sweeping Strikes %d, Revenge %d, Thunder Clap %d\n"):format(f,
        table.concat(ends, ", "), rowsN, shown.Rend or 0, shown["Sweeping Strikes"] or 0, shown.Revenge or 0,
        shown["Thunder Clap"] or 0))
    end
  end, 6 },

  { "Raging Blows, which lowers Whirlwind's cost alone, is offered only to a Whirlwind run", function()
    eq(row("cards", 1310315).needsCard, C_WHIRLWIND, "it needs Whirlwind")
    for _, s in ipairs(STARTERS) do
      local cand = cands(run(s))
      eq(offered(cand, 1310315), s == C_WHIRLWIND, s .. ": Raging Blows on offer")
    end
  end },

  { "Gore Drinker, which answers only Bloodthirst and Death Wish, is offered only to a run that owns Bloodthirst", function()
    eq(row("cards", 1323967).needsCard, 23894, "it needs Bloodthirst")
    -- Its triggers fire on casting nothing else.
    for i, t in ipairs(row("cards", 1323967).triggers) do
      if t.on == D.ON_CAST then check(t.ability == BLOODTHIRST or t.ability == 1023, "trigger " .. i) end
    end
    for _, s in ipairs(STARTERS) do
      local w = run(s, { nodes = nodes(6, 7, 8) })
      eq(offered(cands(w), 1323967), false, s .. ": no Gore Drinker without Bloodthirst")
      own(w, 12328)
      eq(offered(cands(w), 1323967), false, s .. ": nor with Death Wish alone")
      own(w, 23894)
      eq(offered(cands(w), 1323967), true, s .. ": on offer with Bloodthirst")
    end
  end },

  { "every face and note of a Warrior card or node reads its numbers from the data", function()
    local c = ns.Content.sets.WARRIOR
    local BP = 10000
    local function ab(id) return row("abilities", id) end
    local function st(id) return row("statuses", id) end
    local function bf(id) return row("buffs", id) end
    local function card(id) return row("cards", id) end
    local function node(id)
      for _, x in ipairs(c.tree) do
        if x.id == id then return x end
      end
    end
    local function n(v) return ("%.0f"):format(math.floor(v)) end
    local function pct(bp) return n(bp / 100) end
    local function sec(t)
      if t % 20 == 0 then return n(t / 20) end
      return ("%.1f"):format(t / 20)
    end
    local function mod(id, k) return card(id).mods[k or 1].value end
    local function trig(id, k) return card(id).triggers[k or 1] end
    local function longer(t, bp) return math.floor(t * (BP + bp) / BP) end
    local function faster(t, bp) return math.floor(t * BP / (BP + bp)) end
    -- A starter's untagged modifier of stat: its stance's (or Revenge's
    -- block).
    local function stance(id, stat)
      for _, m in ipairs(card(id).mods) do
        if m.stat == stat and (m.tag or 0) == 0 then return m.value end
      end
    end
    -- The targets a selector list names: "casting" for a caster mid-cast
    -- (with "!" when a stun must hold it), "elite" for an elite or a boss.
    local function sel(list)
      local out = {}
      for _, s in ipairs(list) do
        local k = (s.filter == D.F_MARK and s.param == D.MARK_CASTING and "casting")
          or (s.filter == D.F_ELITE and "elite") or "other"
        out[#out + 1] = k .. (s.hold == 1 and "!" or "")
      end
      return table.concat(out, " ")
    end
    local function phrase(cond, text) return cond and text or "(the data no longer reads " .. text .. ")" end
    local H, rend, ms, op, ex = ab(HEROIC), st(1401), ab(MORTAL), ab(OVERPOWER), ab(EXECUTE)
    local sp, ch, cv, ww, bt = ab(SPEARING), ab(CHARGE), ab(CHARGE_V), ab(WHIRLWIND), ab(BLOODTHIRST)
    local ht, ph, rv, tc, ss = ab(HEROIC_THROW), ab(PIERCING_HOWL), ab(REVENGE), ab(THUNDER_CLAP), ab(SHIELD_SLAM)
    local cb, sb, tt, bash, ls = ab(1034), ab(SHIELD_BLOCK), ab(TAUNT), ab(SHIELD_BASH), ab(LAST_STAND)
    local reck, shout, gore, enr, fl = bf(RECK_BUFF), bf(SHOUT_BUFF), bf(1458), bf(ENRAGE_BUFF), bf(FLURRY_BUFF)
    -- A stopped cast's caster waits its cast cooldown, started over; the
    -- shortest on the roster outlasts the lockouts, which the faces leave
    -- out.
    local minCastEvery = math.huge
    for _, e in ipairs(c.enemies) do
      if (e.castKind or 0) ~= 0 and e.castEvery < minCastEvery then minCastEvery = e.castEvery end
    end
    local flat = math.floor((ss.power - 20000) * c.unit / BP + 0.5)
    eq(20000 + math.floor(flat * BP / c.unit + 0.5), ss.power, "Shield Slam: 200% and a whole flat part")
    local bossUlt, leech, banner = pct(D.BOSS_ULT_SHARE), bf(1463), row("wards", W_BANNER)
    eq(ab(BS_PULSE).cd, 20, "a Bladestorm pulse a second")
    eq(ab(SHOUT_SILENCE).lockTicks, shout.duration, "the silence lasts the shout")
    local wm = 0
    for _, x in ipairs(c.cards) do
      if x.node == 2 then wm = wm + 1 end
    end
    eq(wm, 3, "node 2 opens the three weapons")
    local function charge(a, cardId)
      return "+" .. n(trig(cardId).b) .. " Rage, " .. sec(a.stunTicks) .. " s stun: "
        .. phrase(sel(a.sel) == "casting! elite", "casting or elite")
    end
    local faces = {
      NODE_WARRIOR_1_FACE = "Ultimate: for " .. sec(bf(BS_BUFF).duration) .. " s, " .. pct(ab(BS_PULSE).power * BP / H.power)
        .. "% of Heroic Strike each second to every enemy within " .. n(ab(BS_PULSE).radius) .. " (bosses " .. bossUlt
        .. "%).",
      NODE_WARRIOR_2_FACE = "Opens Weaponmaster: axe, mace, sword",
      NODE_WARRIOR_3_FACE = "Opens Sudden Death: hits can Execute",
      NODE_WARRIOR_4_FACE = "Opens Victory Rush: strike on a kill",
      NODE_WARRIOR_5_FACE = "Bladestorm: " .. sec(longer(bf(BS_BUFF).duration, node(5).mods[1].value))
        .. " s, Rends all it hits",
      NODE_WARRIOR_6_FACE = "Ultimate: for " .. sec(reck.duration) .. " s, every hit crits (bosses: +"
        .. pct(reck.mods[1].value * D.BOSS_ULT_SHARE / BP) .. "% crit chance) and heals the tower for "
        .. pct(leech.mods[1].value) .. "% of its damage, but the tower takes " .. pct(reck.mods[2].value)
        .. "% more damage.",
      NODE_WARRIOR_7_FACE = "Opens Raging Blow, while Enraged",
      NODE_WARRIOR_8_FACE = "Opens Gore Drinker: hits that heal",
      NODE_WARRIOR_9_FACE = "Opens Berserker Rage: double Rage",
      NODE_WARRIOR_10_FACE = "Recklessness lasts " .. sec(longer(reck.duration, node(10).mods[1].value))
        .. " s without its " .. pct(-bf(UNCHAINED_BUFF).mods[1].value)
        .. "% more damage taken; its healing still ends after " .. sec(leech.duration) .. " s.",
      NODE_WARRIOR_11_FACE = "Ultimate: every enemy but a boss casts nothing for " .. sec(shout.duration)
        .. " s, and each melee hit on the tower meanwhile is answered with a " .. pct(ab(SHOUT_COUNTER).power)
        .. "% strike at Revenge's rank (bosses " .. bossUlt .. "%).",
      NODE_WARRIOR_12_FACE = "Opens Shield Bash: a ring interrupt",
      NODE_WARRIOR_13_FACE = "Opens Vanguard Charge",
      NODE_WARRIOR_14_FACE = "Opens Last Stand: once a run, under " .. pct(ls.hpBelow) .. "% health, an "
        .. pct(trig(12975).a) .. "% heal and an " .. pct(ls.power) .. "% Thunder Clap.",
      NODE_WARRIOR_15_FACE = "Challenging Shout lasts " .. sec(longer(shout.duration, node(15).mods[1].value))
        .. " s instead of " .. sec(shout.duration) .. " s and its strikes deal "
        .. pct(node(15).triggers[1].c * BP / node(11).triggers[1].c) .. "% more. Mocking Banner stands "
        .. sec(longer(banner.life, node(15).mods[2].value)) .. " s instead of " .. sec(banner.life) .. " s.",
      NODE_WARRIOR_16_FACE = "Click the board to plant a banner that taunts the enemies within " .. n(ab(BANNER_TAUNT).radius)
        .. " for " .. sec(ab(BANNER_TAUNT).tauntTicks) .. " s. Every " .. sec(ab(BANNER).cd) .. " s.",
      CARD_78 = pct(H.power) .. "% swing every " .. sec(H.cd) .. " s at reach " .. n(H.range),
      CARD_772 = pct(rend.power * rend.duration / rend.period) .. "% bleed over " .. sec(rend.duration) .. " s, "
        .. n(ab(REND).cost) .. " Rage",
      CARD_772_NOTE = "Battle Stance; sweeps " .. n(ab(SWEEP_AREA).cap) .. " at the ring",
      CARD_21553 = pct(ms.power) .. "% hit, its bleeds +" .. pct(st(1402).takenBp) .. "% for "
        .. sec(st(1402).duration) .. " s",
      CARD_21553_NOTE = "Every " .. sec(ms.cd) .. " s, " .. n(ms.cost) .. " Rage"
        .. phrase(ms.sel[1].filter == D.F_ELITE, ", elites first"),
      CARD_11585 = pct(op.power) .. "%, +" .. pct(op.critBp) .. "% crit; " .. pct(trig(11585).chance)
        .. "% on Rend, dodge",
      CARD_20662 = pct(ex.power) .. "% on foes at " .. pct(c.rules.lowHpBp) .. "%; "
        .. phrase(ex.spendAll == 1, "spends all Rage"),
      CARD_20662_NOTE = n(ex.cost) .. " Rage; each one above adds " .. pct(ex.perPoint) .. "%",
      CARD_1310222 = pct(sp.power) .. "% at a " .. phrase(sel(sp.sel) == "casting elite", "casting foe or elite")
        .. " (x" .. n((BP + sp.eliteBp) / BP) .. ")",
      CARD_1310222_NOTE = "Every " .. sec(sp.cd) .. " s within " .. n(sp.range) .. ", " .. n(sp.cost) .. " Rage",
      CARD_11578 = charge(ch, 11578),
      CARD_11578_NOTE = "Only while under " .. n(ch.below) .. " Rage",
      CARD_12292 = "+" .. n(mod(12292)) .. " foe hit by each sweep",
      CARD_1289682 = "+" .. pct(card(1289682).chanceBp) .. "% chance to open Overpower",
      CARD_12834 = pct(trig(12834).b) .. "% of each crit bleeds over " .. sec(st(1403).duration) .. " s",
      CARD_16493 = "+" .. pct(mod(16493)) .. "% critical strike damage",
      CARD_12296 = "+" .. n(trig(12296).b) .. " Rage every " .. sec(ab(1040).cd) .. " s",
      CARD_12700 = "+" .. pct(mod(12700)) .. "% critical strike chance",
      CARD_12284 = pct(mod(12284)) .. "% of enemy Armor ignored",
      CARD_12281 = pct(trig(12281).chance) .. "% of melee hits add a swing",
      CARD_29725 = pct(trig(29725).chance) .. "% of melee hits add a " .. pct(ab(SD_EXECUTE).power) .. "% Execute",
      CARD_402927 = pct(ab(1018).power) .. "% strike and " .. pct(trig(402927, 2).a) .. "% heal after a kill",
      CARD_1680 = pct(ww.power) .. "% to " .. n(ww.cap) .. " at the ring, " .. sec(ww.cd) .. " s, " .. n(ww.cost)
        .. " Rage",
      CARD_1680_NOTE = "Berserker Stance: +" .. pct(stance(C_WHIRLWIND, D.M_TAKEN)) .. "% damage taken",
      CARD_23894 = pct(bt.power) .. "% hit every " .. sec(bt.cd) .. " s, " .. n(bt.cost) .. " Rage",
      CARD_23894_NOTE = "Each strike heals the tower " .. ("%.1f"):format(trig(23894, 1).a / 100) .. "%",
      CARD_12328 = "+" .. pct(bf(DW_BUFF).mods[1].value) .. "% damage for " .. sec(bf(DW_BUFF).duration)
        .. " s, once per wave",
      CARD_57755 = pct(ht.power) .. "% at a " .. phrase(sel(ht.sel) == "casting", "caster mid-cast") .. ", "
        .. sec(ht.cd) .. " s",
      CARD_20569 = pct(ab(CLEAVE_HIT).power) .. "% to a 2nd foe on each swing",
      CARD_12323 = pct(ph.slowBp) .. "% slow within " .. n(ph.radius) .. ", " .. sec(ph.slowTicks) .. " s, every "
        .. sec(ph.cd) .. " s",
      CARD_23584 = pct(ab(OFFHAND).power) .. "% off-hand swing every " .. sec(ab(OFFHAND).cd) .. " s",
      CARD_12317 = pct(trig(12317).chance) .. "% when hit: +" .. pct(enr.mods[1].value) .. "% damage for "
        .. sec(enr.duration) .. " s",
      CARD_12319 = pct(fl.mods[1].value) .. "% faster swings for " .. n(fl.charges) .. " after a crit",
      CARD_12320 = "+" .. pct(mod(12320)) .. "% critical strike chance",
      CARD_12322 = "+" .. n(trig(12322).b) .. " Rage on " .. pct(trig(12322).chance) .. "% of melee hits",
      CARD_1310315 = n(mod(1310315)) .. " Rage cost for Whirlwind",
      CARD_20504 = "-" .. sec(ab(INTERCEPT).cd - faster(ab(INTERCEPT).cd, mod(20504))) .. " s Intercept; "
        .. sec(ab(LEAP_STRIKE).cd) .. " s leap at " .. phrase(sel(ab(LEAP_STRIKE).sel) == "casting! elite", "casts"),
      CARD_20504_NOTE = phrase(sel(ab(LEAP_STRIKE).sel) == "casting! elite", "Its leap takes elites and bosses too"),
      CARD_402911 = pct(ab(RAGING_BLOW).power) .. "% while Enraged; casts cut " .. sec(trig(402911).b) .. " s",
      CARD_402911_NOTE = "Every " .. sec(ab(RAGING_BLOW).cd) .. " s",
      CARD_1323967 = n(gore.charges) .. " hits +" .. pct(gore.mods[1].value) .. "% and "
        .. ("%.1f"):format(trig(1323967, 3).a / 100) .. "% heal each",
      CARD_1323967_NOTE = "After Bloodthirst or Death Wish",
      CARD_18499 = "2x Rage from hits for " .. sec(bf(1459).duration) .. " s at " .. n(ab(1042).minTargets) .. " foes",
      CARD_18499_NOTE = "Every " .. sec(ab(1042).cd) .. " s",
      CARD_6572 = "+" .. pct(stance(C_REVENGE, D.M_BLOCK)) .. "% block; " .. pct(rv.power) .. "% to " .. n(rv.cap + 1)
        .. " on block/dodge",
      CARD_6572_NOTE = "Defensive Stance; Thunder Clap " .. pct(tc.power) .. "%",
      CARD_23925 = "200% plus " .. n(flat) .. " damage, " .. n(ss.cost) .. " Rage",
      CARD_23925_NOTE = "Every " .. sec(ss.cd) .. " s" .. phrase(ss.sel[1].filter == D.F_ELITE, ", elites first"),
      CARD_11581 = "+" .. pct(mod(11581)) .. "% Thunder Clap damage",
      CARD_12809 = pct(cb.power) .. "% hit and " .. sec(cb.stunTicks) .. " s stun, elites first",
      CARD_12809_NOTE = "Every " .. sec(cb.cd) .. " s, " .. n(cb.cost) .. " Rage",
      CARD_2565 = n(bf(BLOCK_BUFF).charges) .. " sure block every " .. sec(sb.cd) .. " s, " .. n(sb.cost) .. " Rage",
      CARD_355 = "1 " .. phrase(sel(tt.sel) == "casting", "cast") .. " stopped within " .. n(tt.range)
        .. ", every " .. sec(tt.cd) .. " s",
      CARD_355_NOTE = phrase(tt.lockTicks < minCastEvery, "The caster's cooldown starts over"),
      CARD_12797 = "+" .. pct(mod(12797)) .. "% Revenge damage",
      CARD_12298 = "+" .. pct(mod(12298)) .. "% block, +" .. n(trig(12298).b) .. " Rage per block",
      CARD_16538 = "+" .. pct(mod(16538)) .. "% damage dealt",
      CARD_12287 = "-" .. sec(tc.cd - faster(tc.cd, mod(12287))) .. " s Thunder Clap cooldown",
      CARD_7386 = "-" .. pct(st(SUNDER).armorDown) .. "% Armor per strike, " .. n(st(SUNDER).stackCap) .. " stacks",
      CARD_7386_NOTE = "Melee hits; it lasts " .. sec(st(SUNDER).duration) .. " s",
      CARD_1672 = pct(ab(BASH_HIT).power) .. "% bash or a " .. phrase(bash.act == D.ACT_INTERRUPT, "cast stopped")
        .. "; " .. sec(bash.cd) .. " s",
      CARD_1672_NOTE = phrase(bash.lockTicks < minCastEvery, "The caster's cooldown starts over"),
      CARD_1310317 = charge(cv, 1310317),
      CARD_1310317_NOTE = "Only while under " .. n(cv.below) .. " Rage",
      CARD_12975 = pct(trig(12975).a) .. "% heal, " .. pct(ls.power) .. "% Clap under " .. pct(ls.hpBelow) .. "% health",
      CARD_12975_NOTE = "Once a run",
    }
    local keys = T.localeKeys()
    local wrong, covered = {}, {}
    for _, k in ipairs(T.sortedKeysAny(faces)) do
      local key = (k:match("^CARD_%d+$") and k .. "_FACE") or k
      covered[key] = true
      if not keys[key] or keys[key].text ~= faces[k] then wrong[#wrong + 1] = key .. " = " .. ("%q"):format(faces[k]) end
    end
    check(#wrong == 0, "faces off the data:\n" .. table.concat(wrong, "\n"))
    -- Every face and note of the class's cards and nodes is built here.
    local shared, missing = {}, {}
    for _, x in ipairs(ns.Content.shared.cards) do shared[x.id] = true end
    local function need(key) if keys[key] and not covered[key] then missing[#missing + 1] = key end end
    for _, x in ipairs(c.cards) do
      if not shared[x.id] and x.kit ~= 1 then
        need("CARD_" .. x.id .. "_FACE")
        need("CARD_" .. x.id .. "_NOTE")
      end
    end
    need("CARD_78_FACE")
    for _, x in ipairs(c.tree) do need("NODE_WARRIOR_" .. x.id .. "_FACE") end
    eq(table.concat(missing, ", "), "", "faces not built from the data")
  end },

  -- A node's face is the tree tooltip's text, which wraps, so its length is
  -- free: the draft never shows one.
  { "every face and note of a Warrior card fits one draft line of 36", function()
    local keys, L = T.localeKeys()
    local shared, n = {}, 0
    for _, c in ipairs(ns.Content.shared.cards) do shared[c.id] = true end
    local function fits(key)
      local s = keys[key]
      if not s then return end
      n = n + 1
      check(#s.text <= 36, ("%s %q is %d characters, over 36"):format(key, s.text, #s.text))
    end
    for _, c in ipairs(ns.Content.sets.WARRIOR.cards) do
      if not shared[c.id] then
        check(keys["CARD_" .. c.id .. "_FACE"], c.id .. " has a face")
        fits("CARD_" .. c.id .. "_FACE")
        fits("CARD_" .. c.id .. "_NOTE")
        local face = L.RANK_FACE_FMT:format(L["CARD_" .. c.id], "IV")
        check(#face <= 36, ("%d's Rank face %q is over 36"):format(c.id, face))
      end
    end
    for _, node in ipairs(ns.Content.sets.WARRIOR.tree) do
      check(keys["NODE_WARRIOR_" .. node.id .. "_FACE"], node.id .. " has a face")
    end
    check(n >= 47, "every face counted (" .. n .. ")")
  end },

  { "the slow class tests state their cost to the shards", function()
    local found = 0
    for _, t in ipairs(T.tests) do
      if t.class == "WARRIOR" and (t.name:find("always-Skip run loses on waves 8-14 and a random one", 1, true)
        or t.name:find("beyond 28 the Warrior strikes only", 1, true)) then
        found = found + 1
        check((t.cost or T.DEFAULT_COST) >= 3, t.name .. " states a cost of " .. tostring(t.cost))
      end
    end
    eq(found, 2, "both found")
  end },

  -- The class's page restates the kit's, the cards' and the tree's numbers
  -- in prose; each phrase here is built from the data, so that a change of
  -- the data or of the page fails until both agree. Rows are read by id
  -- (Content/Warrior.lua).
  { "docs/classes/warrior.md states every number of the kit, the cards and the tree as the data has them", function()
    local c = ns.Content.sets.WARRIOR
    local BP = 10000
    local function ab(id) return row("abilities", id) end
    local function st(id) return row("statuses", id) end
    local function bf(id) return row("buffs", id) end
    local function card(id) return row("cards", id) end
    local function node(id) return row("tree", id) end
    local function mod(id, k) return card(id).mods[k or 1].value end
    local function trig(id, k) return card(id).triggers[k or 1] end
    local function n(v) return ("%.0f"):format(math.floor(v)) end
    local function pct(bp) return n(bp / 100) end
    local function tenth(bp) return ("%.1f"):format(bp / 100) end
    local function sec(t)
      if t % 20 == 0 then return n(t / 20) end
      return ("%.1f"):format(t / 20)
    end
    local WORD = { "one", "two", "three", "four", "five", "six" }
    local function word(v) return WORD[v] or tostring(v) end
    local function longer(t, bp) return math.floor(t * (BP + bp) / BP) end
    local function faster(t, bp) return math.floor(t * BP / (BP + bp)) end
    -- "once a wave" for an ability whose cooldown outlasts a wave and that
    -- the card's wave-start trigger makes ready again; "once a run" for
    -- one whose cooldown outlasts the balance driver's longest run with no
    -- such trigger; else its cooldown.
    local waves = ns.Content.roster.waves
    local waveTicks = waves[2].at - waves[1].at
    local function perWave(a, cardId)
      for _, t in ipairs(card(cardId).triggers or {}) do
        if t.on == D.ON_WAVE and t.effect == D.EFF_RESET and t.a == a.id and a.cd > waveTicks then
          return "once a wave"
        end
      end
      if a.cd >= T.Balance.LIMIT then return "once a run" end
      return "every " .. sec(a.cd) .. " s"
    end
    local f = assert(io.open(T.root .. "/docs/classes/warrior.md", "r"))
    local page = f:read("*a"):gsub("%s+", " ")
    f:close()
    local spec = Sim.compile(c)
    local tower = c.tower
    -- Abilities.
    local hs, ic, banner, bt = ab(1001), ab(1003), ab(1004), ab(1005)
    local bs, counter, silence = ab(1007), ab(1010), ab(1043)
    local rend, ms, op, ex, sp, ch = ab(1011), ab(1012), ab(1013), ab(1014), ab(1015), ab(1016)
    local sd, vr, sweeping, anger, sweep = ab(1017), ab(1018), ab(1020), ab(1040), ab(1045)
    local ww, blood, wish, ht, oh = ab(1021), ab(1022), ab(1023), ab(1024), ab(1025)
    local leap, rb, ph, cleave, br = ab(1027), ab(1028), ab(1029), ab(1041), ab(1042)
    local rv, ss, tc, cb, taunt = ab(1031), ab(1032), ab(1033), ab(1034), ab(1035)
    local sb, bash, ls, bashHit = ab(1037), ab(1038), ab(1039), ab(1044)
    -- Statuses, buffs, the ward, Rage.
    local rendDot, wound, deep, sunder = st(1401), st(1402), st(1403), st(1404)
    local bsBuff, reck, shout, enrage, wishBuff = bf(1451), bf(1452), bf(1453), bf(1454), bf(1456)
    local sweepBuff, gore, berserk, block = bf(1457), bf(1458), bf(1459), bf(1460)
    local ward = row("wards", 1601)
    local rage = row("counters", 1501)
    -- Cards: the starters, then the others the page names.
    local C_REND, C_WW, C_REV = 772, 1680, 6572
    local revRank = spec.abilities[spec.abilityIndex[1031]].rankBp
    local flat = math.floor((ss.power - 20000) * c.unit / BP + 0.5)
    -- What the page states once for several rows.
    eq(bashHit.cost .. " " .. bashHit.power, bash.cost .. " " .. bash.power, "Shield Bash's bash: its cost and power")
    eq(ward.armorBp, BP, "the banner has all of the tower's Armor")
    eq(reck.mods[1].value, BP, "Recklessness: every hit a crit")
    eq(cleave.ctr, nil, "Cleave costs no Rage")
    eq(trig(18499).b, tower.triggers[2].b, "Berserker Rage doubles the Rage from hits taken")
    eq(block.charges, 1, "Shield Block: the next hit")
    eq(trig(C_REV, 1).on .. " " .. trig(C_REV, 2).on, D.ON_BLOCK .. " " .. D.ON_DODGE, "Revenge: a trigger for blocks, one for dodges")
    eq(trig(C_REV, 2).icd, trig(C_REV).icd, "Revenge: one limit for both")
    eq(20000 + math.floor(flat * BP / c.unit + 0.5), ss.power, "Shield Slam: 200% and a whole flat part")
    for b = 2, 3 do
      for k = 1, 5 do eq(node((b - 1) * 5 + k).cost, node(k).cost, "branch " .. b .. " node " .. k .. "'s cost") end
    end
    local costs = {}
    for k = 1, 5 do costs[k] = n(node(k).cost) end
    local feel = T.classFile("WARRIOR").options.feel[1]
    local phrases = {
      -- Kit.
      "Unit " .. n(c.unit) .. ": one rank-1 Heroic Strike. Tower " .. n(tower.hp) .. " health, Armor "
        .. n(tower.armor) .. ", " .. pct(tower.mods[1].value) .. "% dodge, " .. word(tower.spellSlots) .. " spell slots",
      "the kit card 78: a " .. pct(hs.power) .. "% melee swing every " .. sec(hs.cd) .. " s at reach " .. n(hs.range)
        .. ", at the strongest enemy still walking in within that reach, else the nearest",
      "Cleave hits an enemy within " .. n(trig(20569).b) .. " of a target in reach",
      "Revenge's splash, within " .. n(rv.splash) .. " of an attacker in contact",
      "Piercing Howl's slow (" .. n(ph.radius) .. " around the tower)",
      "Bladestorm's pulse (" .. n(bs.radius) .. ", with Unending Storm's Rend) and Mocking Banner's taunt ("
        .. n(bt.radius) .. " around the banner)",
      "(tower gcd " .. n(tower.gcd) .. ")",
      "Intercept is the interrupt: a " .. pct(ic.power) .. "% leap at a caster within " .. n(ic.range) .. ", "
        .. sec(ic.stunTicks) .. " s stun, every " .. sec(ic.cd) .. " s, +" .. n(tower.triggers[3].b) .. " Rage",
      "Improved Intercept brings it to " .. sec(faster(ic.cd, mod(20504))) .. " s",
      "(" .. pct(leap.power) .. "%, " .. sec(leap.stunTicks) .. " s stun, every " .. sec(leap.cd) .. " s, +"
        .. n(trig(20504).b) .. " Rage)",
      "a banner with " .. pct(ward.hpBp) .. "% of the tower's health and all of its Armor that taunts the enemies within "
        .. n(bt.radius) .. " for " .. sec(bt.tauntTicks) .. " s. It stands " .. sec(ward.life) .. " s, every "
        .. sec(banner.cd) .. " s",
      "Rage is the class counter, 0 to " .. n(rage.cap) .. ", " .. (rage.waveBp == 5000 and "halved" or "cut")
        .. " at each wave start",
      "Gains: " .. n(tower.triggers[1].b) .. " per Heroic Strike hit, " .. n(trig(23584).b) .. " per off-hand hit, "
        .. n(tower.triggers[2].b) .. " per melee hit taken (casts give none), " .. n(tower.triggers[3].b)
        .. " per Intercept or Improved Intercept leap, " .. n(trig(11578).b) .. " per Charge, " .. n(trig(12298).b)
        .. " per block with Shield Specialization, " .. n(trig(12322).b) .. " on " .. pct(trig(12322).chance)
        .. "% of melee hits per Unbridled Wrath, " .. n(trig(12296).b) .. " every " .. sec(anger.cd)
        .. " s with Anger Management",
      "Costs: Rend " .. n(rend.cost) .. ", Mortal Strike " .. n(ms.cost) .. ", Overpower " .. n(op.cost) .. ", Execute "
        .. n(ex.cost) .. " and then all the rest (+" .. pct(ex.perPoint) .. "% per point above " .. n(ex.cost)
        .. "), Spearing Strike " .. n(sp.cost) .. ", Sweeping Strikes " .. n(sweeping.cost) .. ", Whirlwind "
        .. n(ww.cost) .. ", Bloodthirst " .. n(blood.cost) .. ", Death Wish " .. n(wish.cost) .. ", Piercing Howl "
        .. n(ph.cost) .. ", Revenge " .. n(rv.cost) .. ", Shield Slam " .. n(ss.cost) .. ", Thunder Clap " .. n(tc.cost)
        .. ", Concussion Blow " .. n(cb.cost) .. ", Shield Block " .. n(sb.cost) .. ", Shield Bash " .. n(bash.cost)
        .. " (its bash too). Charge needs Rage under " .. n(ch.below),
      "each stance gives its three abilities +" .. pct(card(C_REND).mods[3].value) .. "% damage and a "
        .. pct(card(C_REND).mods[4].value) .. "% faster cooldown",
      "| +" .. pct(card(C_REND).mods[1].value) .. "% crit, " .. n(-card(C_REND).mods[2].value)
        .. " Rage off Overpower and Execute |",
      "| +" .. pct(card(C_WW).mods[1].value) .. "% crit, " .. pct(card(C_WW).mods[2].value) .. "% more damage taken |",
      "| " .. pct(-card(C_REV).mods[2].value) .. "% less damage taken |",
      -- Families.
      "Bladestorm, " .. pct(bs.power) .. "% of Heroic Strike to every enemy within " .. n(bs.radius)
        .. " each second for " .. sec(bsBuff.duration) .. " s (1)",
      "Recklessness, every hit a critical strike and " .. pct(reck.mods[2].value) .. "% more damage taken for "
        .. sec(reck.duration) .. " s (6); for those " .. sec(bf(1463).duration) .. " s, " .. pct(bf(1463).mods[1].value)
        .. "% of the damage the tower deals heals it",
      "a Revenge counter-strike on every melee hit, for " .. sec(shout.duration) .. " s (11)",
      "Every " .. sec(sweeping.cd) .. " s, once " .. word(sweeping.minTargets) .. " enemies stand within "
        .. n(sweeping.crowdRadius) .. ", it spends " .. n(sweeping.cost) .. " Rage on a " .. sec(sweepBuff.duration)
        .. " s buff of " .. n(sweepBuff.charges) .. " charges",
      "with another enemy within " .. n(trig(C_REND).b) .. " of its target, sweeps the ring: " .. pct(sweep.power)
        .. "% to up to " .. n(sweep.cap) .. " enemies within " .. n(sweep.radius) .. " of the tower",
      "Fury: Whirlwind, its starter: " .. pct(ww.power) .. "% to up to " .. n(ww.cap) .. " enemies within "
        .. n(ww.radius) .. ", needs " .. word(ww.minTargets) .. ", every " .. sec(ww.cd) .. " s, " .. n(ww.cost)
        .. " Rage",
      "Protection: Thunder Clap, on the Revenge card: " .. pct(tc.power) .. "% within " .. n(tc.radius) .. ", attacks "
        .. pct(tc.atkSlowBp) .. "% slower for " .. sec(tc.atkSlowTicks) .. " s, every " .. sec(tc.cd) .. " s, "
        .. n(tc.cost) .. " Rage",
      "raise Thunder Clap with Revenge (+" .. pct(revRank) .. "% each)",
      -- Arms.
      "Arms: Rend (" .. pct(rendDot.power * rendDot.duration / rendDot.period) .. "% over " .. sec(rendDot.duration)
        .. " s on the nearest enemy in reach without it)",
      "Mortal Strike (" .. pct(ms.power) .. "% on an elite or boss in reach first; bleeds on its target deal "
        .. pct(wound.takenBp) .. "% more for " .. sec(wound.duration) .. " s)",
      "Overpower (" .. pct(op.power) .. "%, +" .. pct(op.critBp) .. "% crit chance; opened by "
        .. pct(trig(11585).chance) .. "% of melee hits on a Rended enemy",
      "Execute (" .. pct(ex.power) .. "% on an enemy at 20% health or less)",
      "Spearing Strike (" .. pct(sp.power) .. "% at range " .. n(sp.range)
        .. " at a caster mid-cast, else an elite or a boss; x" .. n((BP + sp.eliteBp) / BP) .. " on elites)",
      "Charge (+" .. n(trig(11578).b) .. " Rage and a " .. sec(ch.stunTicks) .. " s stun, " .. n(ch.minRange)
        .. " or more out, only under " .. n(ch.below) .. " Rage",
      "talents Sweeping Strikes (" .. word(mod(12292)) .. " more enemy per sweep, " .. word(card(12292).maxPicks)
        .. " picks), Bloodthrill (+" .. pct(card(1289682).chanceBp) .. "% chance to open Overpower, "
        .. word(card(1289682).maxPicks) .. " picks), Deep Wounds (" .. pct(trig(12834).b) .. "% of each crit bleeds over "
        .. sec(deep.duration) .. " s), Impale (+" .. pct(mod(16493)) .. "% crit damage)",
      -- Fury.
      "Bloodthirst (" .. pct(blood.power) .. "%; each strike heals the tower " .. tenth(trig(23894).a) .. "% of its health)",
      "Death Wish (+" .. pct(wishBuff.mods[1].value) .. "% damage for " .. sec(wishBuff.duration) .. " s, "
        .. perWave(wish, 12328) .. "),",
      "Heroic Throw (" .. pct(ht.power) .. "% at range " .. n(ht.minRange) .. " to " .. n(ht.range) .. ", every "
        .. sec(ht.cd) .. " s,",
      "Cleave (each swing also strikes the nearest other enemy within " .. n(trig(20569).b) .. " of its target for "
        .. pct(cleave.power) .. "%)",
      "Piercing Howl (" .. pct(ph.slowBp) .. "% slow within " .. n(ph.radius) .. " for " .. sec(ph.slowTicks) .. " s)",
      "Dual Wield (a " .. pct(oh.power) .. "% off-hand swing",
      "Enrage (" .. pct(trig(12317).chance) .. "% of hits taken: +" .. pct(enrage.mods[1].value) .. "% damage for "
        .. sec(enrage.duration) .. " s)",
      "Raging Blows (" .. n(-mod(1310315)) .. " Rage off Whirlwind",
      -- Protection.
      "Revenge (+" .. pct(card(C_REV).mods[1].value) .. "% block; " .. pct(rv.power) .. "% to the attacker and the "
        .. word(rv.cap) .. " enemies nearest it within " .. n(rv.splash) .. ", on each block and dodge, at most once per "
        .. sec(trig(C_REV).icd) .. " s each)",
      "Shield Slam (200% plus a flat " .. n(flat) .. ", an elite or boss in reach first)",
      "Concussion Blow (" .. pct(cb.power) .. "% and a " .. sec(cb.stunTicks) .. " s stun, elites first)",
      "Shield Block (the next hit a sure block, every " .. sec(sb.cd) .. " s, once an enemy is within "
        .. n(sb.crowdRadius) .. ")",
      "Taunt (every " .. sec(taunt.cd) .. " s, the nearest caster mid-cast within " .. n(taunt.range),
      "Thunder Clap (+" .. pct(mod(11581)) .. "% Thunder Clap damage, " .. word(card(11581).maxPicks)
        .. " picks), Improved Thunder Clap (" .. sec(tc.cd - faster(tc.cd, mod(12287))) .. " s off its cooldown)",
      "Sunder Armor (each melee hit: " .. pct(sunder.armorDown) .. "% of the target's Armor ignored, "
        .. word(sunder.stackCap) .. " stacks, " .. sec(sunder.duration) .. " s)",
      -- Tree.
      "Costs " .. table.concat(costs, ", ") .. " down each branch.",
      "Bladestorm " .. sec(longer(bsBuff.duration, node(5).mods[1].value)) .. " s and Rending every enemy it hits; "
        .. "Recklessness " .. sec(longer(reck.duration, node(10).mods[1].value)) .. " s with no extra damage taken; "
        .. "Challenging Shout " .. sec(longer(shout.duration, node(15).mods[1].value)) .. " s with counter-strikes at "
        .. pct(node(11).triggers[1].c + node(15).triggers[1].c) .. "%, and the banner stands "
        .. sec(longer(ward.life, node(15).mods[2].value)) .. " s",
      "the axe (+" .. pct(mod(12700)) .. "% crit), the mace (" .. pct(mod(12284)) .. "% of Armor ignored), the sword ("
        .. pct(trig(12281).chance) .. "% of melee hits add a swing)",
      "Sudden Death: " .. pct(trig(29725).chance) .. "% of melee hits add a " .. pct(sd.power) .. "% Execute",
      "Victory Rush: after a kill, a " .. pct(vr.power) .. "% strike at the nearest enemy a tick later (at most once per "
        .. (trig(402927).icd == 20 and "second" or sec(trig(402927).icd) .. " s") .. ") and a "
        .. pct(trig(402927, 2).a) .. "% heal",
      "Raging Blow: " .. pct(rb.power) .. "%, only while Enraged; each cast while Enraged cuts "
        .. sec(trig(402911).b) .. " s off its cooldown",
      "Gore Drinker: Bloodthirst and Death Wish make the next " .. n(gore.charges) .. " melee hits deal +"
        .. pct(gore.mods[1].value) .. "% and heal " .. tenth(trig(1323967, 3).a) .. "% each",
      "Berserker Rage: double Rage from hits taken for " .. sec(berserk.duration) .. " s, on its own once "
        .. word(br.minTargets) .. " enemies are at the ring, every " .. sec(br.cd) .. " s",
      "Shield Bash: every " .. sec(bash.cd) .. " s, an interrupt at the ring (range " .. n(bash.range) .. ")",
      "a " .. pct(bashHit.power) .. "% bash at the nearest enemy in reach instead",
      "Last Stand: " .. perWave(ls, 12975) .. ", under " .. pct(ls.hpBelow) .. "% health, a heal of "
        .. pct(trig(12975).a) .. "% and a Thunder Clap",
      "Its Thunder Clap needs an enemy within " .. n(ls.radius) .. ", so it waits for one",
      "a run that falls under " .. pct(ls.hpBelow) .. "% gets it once",
      -- Simplifications.
      "Bloodthirst heals the tower " .. tenth(trig(23894).a) .. "% of its health each time it strikes",
      "Last Stand heals " .. pct(trig(12975).a) .. "% with a Thunder Clap, " .. perWave(ls, 12975),
      "Revenge's " .. sec(trig(C_REV).icd) .. " s limit",
      "a block and a dodge in the same " .. sec(trig(C_REV).icd) .. " s both answer",
      "on its own " .. sec(leap.cd) .. " s timer",
      "Rend goes on the nearest enemy in reach without it, on a " .. sec(rend.cd) .. " s lane cooldown",
      "Shield Slam's Armor part is a flat " .. n(flat) .. " (" .. ("%.0f"):format(flat * 100 / c.unit) .. "% of the unit)",
      "Cleave reaches the nearest other enemy within " .. n(trig(20569).b) .. " of the one hit",
      "Taunt's and Shield Bash's " .. sec(taunt.lockTicks) .. " s lockouts",
      "locks them out for " .. sec(silence.lockTicks) .. " s",
      -- Departures.
      "here " .. pct(ms.power) .. "% and " .. pct(op.power) .. "%",
      "here the Arms starter carries it, " .. n(sweepBuff.charges) .. " hits each sweep up to " .. n(sweep.cap)
        .. " enemies at the ring, every " .. sec(sweeping.cd) .. " s",
      "here the Revenge starter carries it at " .. pct(tc.power) .. "%",
      "here up to " .. n(ww.cap) .. " every " .. sec(ww.cd) .. " s for " .. pct(ww.power) .. "%",
      "The " .. pct(ww.power) .. "% raises the Fury starter toward the others",
      "Revenge 120%, here " .. pct(rv.power) .. "%. With Thunder Clap's " .. pct(tc.power) .. "%, it brings the",
      "with up to " .. n(ww.cap) .. " every " .. sec(ww.cd) .. " s at 100%, Fury wins",
      "A faster sweep (every 8 s, not " .. sec(sweeping.cd) .. " s)",
      "read with `tools/gate.lua summary`) and the tower's " .. n(tower.hp) .. " health",
      "here " .. pct(-card(C_REV).mods[2].value) .. "% less damage taken alone (Revenge keeps its own +"
        .. pct(card(C_REV).mods[1].value) .. "% block)",
      "Bloodthrill +10% per pick, here +" .. pct(card(1289682).chanceBp) .. "%",
      "Shield Block 2 sure blocks, here " .. n(block.charges),
      "Gore Drinker heals 1% per hit, here " .. tenth(trig(1323967, 3).a) .. "%",
      "Last Stand once a wave for 30%; here " .. perWave(ls, 12975) .. " for " .. pct(trig(12975).a) .. "%",
      "Berserker Rage at five enemies at the ring, here " .. word(br.minTargets),
      "Shield Bash's bash deals " .. pct(bashHit.power) .. "%",
      "The plate tower has " .. n(tower.hp) .. " health and Armor " .. n(tower.armor),
      "with " .. tenth(trig(23894).a) .. "% a strike",
      -- Balance: the feel limits and the suite's gate.
      "with an alive mean limit of " .. n(feel.aliveMean) .. ", not 25, and a limit of " .. n(feel.crowdTicks) .. "%",
      "at most " .. n(T.randomGate(T.classFile("WARRIOR").options)) .. " (`randomGate`)",
    }
    local missing = {}
    for _, p in ipairs(phrases) do
      if not page:find(p, 1, true) then missing[#missing + 1] = p end
    end
    check(#missing == 0, "warrior.md does not say:\n" .. table.concat(missing, "\n"))
    check(#phrases >= 80, "phrases: " .. #phrases)
  end },

  -- The feel gates fail only when a run misses a limit, so a loosened
  -- limit passes them: this test holds each family's limits as the option
  -- writes them and as the gates read them over the role's defaults.
  { "the feel option holds every family's role and limits: melee, alive mean 18, crowd 35%", function()
    local feel = T.classFile("WARRIOR").options.feel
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
      written[#written + 1] = tostring(f) .. " " .. (type(e) == "table" and tostring(e.role) .. " " .. limits(e) or tostring(e))
    end
    eq(table.concat(written, "; "), "1 melee aliveMean=18 crowdTicks=35; 2 melee aliveMean=18 crowdTicks=35; "
      .. "3 melee aliveMean=18 crowdTicks=35", "the option as written")
    local read = {}
    for _, g in ipairs(T.Feel.gates({ feel = feel })) do
      read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
    end
    local melee = "melee aliveMax=250 aliveMean=18 crowdTicks=35 nearDamage=60 nearDeaths=60"
    eq(table.concat(read, "; "), "1 " .. melee .. "; 2 " .. melee .. "; 3 " .. melee, "the limits the gates read")
  end },
}

return {
  options = {
    -- The enemies standing when the ultimate is cast stay standing, so
    -- the ring stays full for Challenging Shout's counter-strikes and the
    -- runs last their length; at 2000 the tower drops to 20% health, for
    -- Last Stand. Shield Bash spends its cooldown on its bash whenever no
    -- cast is under way at the ring, so while one is, it is made ready:
    -- its interrupt then shows in every run.
    step = function(w)
      local ent = w.ent
      if w.tick == 400 then
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == T.Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
      if w.tick == 2000 then ent.hp[w.towerSlot] = math.floor(ent.maxHp[w.towerSlot] / 5) end
      local r = Sim.Trigger.rowOf(w, w.spec.abilityIndex[SHIELD_BASH])
      if r > 0 and w.abl.acc[r] > 0 then
        for i = 1, ent.orderN do
          local s = ent.order[i]
          local x, y = ent.x[s] / SUB, ent.y[s] / SUB
          if ent.alive[s] and ent.castEnd[s] > w.tick + 1 and x * x + y * y <= 20 * 20 then w.abl.acc[r] = 0 end
        end
      end
    end,
    untouched = {
      ["buff:" .. UNCHAINED_BUFF] = "Unchained Fury's buff comes from node 10, which no tough run owns",
      ["buff:1463"] = "Recklessness's leech is cast by node 6's trigger, which no tough run owns",
    },
    -- Improved Revenge raises the counter-strikes on hits taken:
    -- retaliation. Revenge itself stays in the build: its starter card
    -- carries Thunder Clap.
    support = { 12797 },
    families = { "arms", "fury", "protection" },
    -- All three families fight at the ring. Each clears it every 3 to 10 s
    -- (Sweeping Strikes, Whirlwind, Thunder Clap), so the board holds
    -- fewer enemies than the melee role's mean of 25 and a crowd of 3 or
    -- more within 28 on a share of the ticks close to the melee role's
    -- 40%: the limits sit at 18 and 35. What shows the fight is at the
    -- ring is where the enemies die: nearly every ordinary death falls
    -- within 28.
    feel = {
      [1] = { role = "melee", aliveMean = 18, crowdTicks = 35 },
      [2] = { role = "melee", aliveMean = 18, crowdTicks = 35 },
      [3] = { role = "melee", aliveMean = 18, crowdTicks = 35 },
    },
  },
  tests = tests,
}
