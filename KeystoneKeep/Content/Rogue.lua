local addonName, ns = ...

-- The Rogue: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its rules and waves (Content/Roster.lua). Distances
-- are in arena units, times in ticks (20 per second), powers in basis
-- points of the class unit (40). Card ids are spell ids and icons are file
-- ids; card names and faces live in the locale table under CARD_<id> and
-- CARD_<id>_FACE, outside the hashed content. Ids come from block 4
-- (4001-4999, docs/classes.md): abilities 4001-4399, statuses 4400-4449,
-- buffs 4450-4499, counters 4500-4549, wards 4600-4699, kinds 4800-4999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local MELEE, ULT, SWING, PLACE = D.TAG_MELEE, D.TAG_ULT, D.TAG_SWING, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: the builders (melee strikes that
-- give combo points: Stealth's crit, Seal Fate, Lethality, the cooldowns
-- Relentless Strikes cuts); the finishers; the poisons (their hits, doses
-- and proc chances); the openers Premeditation and Initiative answer;
-- Kick; Ambush and Shadow Dance's strikes; Backstab and
-- Hemorrhage (Thousand Cuts); Backstab alone; Envenom; Rupture's bleed;
-- one per ultimate buff for the nodes that lengthen it; the strikes that
-- leave Stealth; the finishers that deal a hit (Cold Blood); the strikes
-- Blade Flurry carries to one more enemy.
local BUILDER, FINISHER, POISON, OPENER = 4096, 8192, 16384, 32768
local KICK_T, AMBUSH_T, SUBTLE_T = 131072, 262144, 524288
local BACKSTAB_T, ENVENOM_T, RUPTURE_T = 1048576, 2097152, 4194304
local SPREE_T, DANCE_T = 8388608, 16777216
local UNSTEALTH, CB_T, CLEAVE_T = 33554432, 67108864, 134217728
-- Class-local marks: poisoned (any poison), Deadly Poison's doses,
-- distracted (behind, for Backstab), exposed, ruptured.
local POISONED, DOSE, BEHIND, EXPOSED, RUPTURED = 1, 2, 4, 8, 16
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local TOUGHEST = { filter = D.F_ANY, score = D.S_HPMAX }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }
-- A caster mid-cast: a stun or a silence stops it.
local CASTING = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING }
-- A caster mid-cast that a stun would take on.
local CASTING_FREE = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING, hold = 1 }
-- The healthiest enemy a stun would take on.
local TOUGHEST_FREE = { filter = D.F_ANY, score = D.S_HPMAX, hold = 1 }

-- Abilities: the kit and the parts of the ultimates.
local SINISTER, EVISCERATE, KICK, DISTRACT, DISTRACT_PULSE, DISTRACT_MARK = 4001, 4003, 4004, 4005, 4006, 4007
local ULT_VENOM, ULT_SPREE, ULT_DANCE = 4008, 4009, 4010
-- Abilities of tree nodes.
local VENOM_FIELD, SPREE_HIT, DANCE_HIT, DANCE_VANISH = 4011, 4012, 4013, 4014
-- Assassination.
local DEADLY_APPLY, INSTANT_HIT, CRIPPLE_APPLY, NUMB_APPLY, OCCULT_APPLY = 4020, 4021, 4022, 4023, 4024
local MUTILATE, FAN, ENVENOM, GARROTE, COLD_BLOOD_CAST, KIDNEY = 4025, 4026, 4027, 4028, 4029, 4030
-- Combat.
local BLADE_FLURRY, SND, RIPOSTE_HIT, BTE, EXPOSE, CHEAP_SHOT = 4040, 4041, 4042, 4043, 4044, 4045
local KICK_LOCK, ADRENALINE, GOUGE = 4046, 4047, 4048
-- Subtlety.
local AMBUSH, BACKSTAB, HEMO, SHURIKEN, VANISH, RUPTURE, SAP = 4060, 4061, 4062, 4063, 4064, 4065, 4066
-- Statuses, buffs, counters.
local DEADLY, OCCULT, CRIPPLED, NUMBED, GARROTE_DOT, RUPTURE_DOT = 4401, 4402, 4403, 4404, 4405, 4406
local HEMO_ST, EXPOSE_ST, DISTRACTED, SPREE_MARK, SAPPED = 4407, 4408, 4409, 4410, 4411
local STEALTH, COLD_BLOOD, ENVENOM_BUFF, VENOM_BUFF, SND_BUFF = 4451, 4452, 4453, 4454, 4455
local BF_BUFF, WE_BUFF, AR_BUFF, SPREE_BUFF, DANCE_BUFF = 4456, 4457, 4458, 4459, 4460
local COMBO = 4501
-- Wards: the decoy; the Finisher slot's six; the two Poison slots' five
-- (two in the main hand, three in the off hand); the Opener slot's four.
local W_DECOY = 4601
local W_SND, W_RUPTURE, W_ENVENOM, W_BTE, W_EXPOSE, W_KIDNEY = 4602, 4603, 4604, 4605, 4606, 4607
local W_DEADLY, W_INSTANT, W_CRIPPLING, W_NUMBING, W_OCCULT = 4610, 4611, 4612, 4613, 4614
local W_GARROTE, W_CHEAP, W_AMBUSH, W_SAP = 4620, 4621, 4622, 4623
-- Content kinds, one look each: the tower, the decoy, the slots' wards
-- (hidden).
local K_TOWER, K_DECOY = 4801, 4802
local K_SND, K_RUPTURE, K_ENVENOM, K_BTE, K_EXPOSE, K_KIDNEY = 4803, 4804, 4805, 4806, 4807, 4808
local K_DEADLY, K_INSTANT, K_CRIPPLING, K_NUMBING, K_OCCULT = 4809, 4810, 4811, 4812, 4813
local K_GARROTE, K_CHEAP, K_AMBUSH, K_SAP = 4814, 4815, 4816, 4817
-- The Finisher slot, the two Poison slots (the main hand's stacking
-- poisons, the off hand's others) and the Opener slot.
local FINISH_SLOT, POISON_SLOT, OPENER_SLOT, OFFHAND_SLOT = D.EARTH, D.FIRE_ELEM, D.WATER, D.AIR

-- Cards, by spell id.
local C_BLADE_FLURRY, C_BACKSTAB, C_RUPTURE, C_VANISH = 13877, 53, 1943, 1856
local C_KIDNEY, C_AMBUSH = 408, 8676

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local ASSASSINATION, COMBAT, SUBTLETY = 1, 2, 3

-- What every finisher shares: it spends all the combo points, at 5 or
-- more, after the builders of its tick and before Eviscerate.
local FIN_PRIO, EVISC_PRIO = 9, 12
-- Openers come first in a tick, while the tower is in Stealth.
local OPEN_PRIO = 2
-- The melee strikes that Blade Flurry carries to one more enemy beside
-- their target: the nearest within 3 of it. They reach 18, so with the
-- most range and radius the cards give (+30% each) the extra hit still
-- lands within 28: (18 + 3) x 1.3 = 27.3.
local CLEAVE_RANGE, FLURRY_RADIUS = 18, 3

-- A weapon poison: on a melee hit, chance bp to fire its ability at the
-- hit enemy. Its chance reads the poison tag (Improved Poisons, Envenom,
-- Venom).
local function poison(ability, chance)
  return { { on = D.ON_HIT, tag = MELEE, chanceTag = POISON, chance = chance, effect = D.EFF_EXTRA, a = ability,
    b = 1, c = 10000 } }
end

-- Combo points gained when ability a fires (an extra attack gives none).
local function points(a, n)
  return { on = D.ON_CAST, ability = a, noEcho = 1, effect = D.EFF_COUNTER, a = COMBO, b = n }
end

Content.rogue = {
  rules = Content.roster.rules,
  unit = 40,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Leather: Armor 30, a rogue's Agility 5% dodge, and the health to
    -- stand in the swarm at the ring, where every body that reaches the
    -- tower costs at least 1 health a hit and a Skip heals nothing. The
    -- health is set by the balance gate (docs/classes.md): a run drafted
    -- by card value wins within the placed band of 35-45% at keystone 1,
    -- a random draft 10% or less.
    hp = 2444, armor = 30,
    mods = { { stat = D.M_DODGE, value = 500 } },
    -- The base attack first. With no enemy in its reach the tower waits:
    -- nothing fills the strike. Fan of Knives clears the ring for every
    -- family.
    abilities = { SINISTER, EVISCERATE, KICK, FAN },
    -- The placeable and the ultimates come from the tree.
    placeable = DISTRACT,
    spellSlots = 3,
    triggers = {
      -- Every wave starts in Stealth.
      { on = D.ON_WAVE, effect = D.EFF_BUFF, a = STEALTH },
      points(SINISTER, 1),
      points(FAN, 1),
    },
  },
  abilities = {
    -- The kit: Sinister Strike, Eviscerate, Kick, Fan of Knives, Distract
    -- and the parts of the ultimates.
    { id = SINISTER, act = D.ACT_STRIKE, cd = 16, range = CLEAVE_RANGE, school = D.PHYSICAL,
      tags = MELEE + SWING + BUILDER + UNSTEALTH + CLEAVE_T, power = 10000, splash = FLURRY_RADIUS, splashBp = 10000,
      cap = 0, sel = { NEAREST } },
    -- The fallback finisher: 600% at 5 points and 100% per point above
    -- the cost, after the slot's, at the healthiest enemy in reach.
    { id = EVISCERATE, act = D.ACT_STRIKE, cd = 1, range = CLEAVE_RANGE, school = D.PHYSICAL,
      tags = MELEE + SWING + FINISHER + UNSTEALTH + CB_T + CLEAVE_T, power = 60000, perPoint = 10000, ctr = COMBO,
      cost = 5, spendAll = 1, prio = EVISC_PRIO, splash = FLURRY_RADIUS, splashBp = 10000, cap = 0,
      sel = { TOUGHEST } },
    { id = KICK, act = D.ACT_INTERRUPT, cd = 200, range = 60, lockTicks = 100, school = D.PHYSICAL, tags = KICK_T,
      power = 2500 },
    { id = DISTRACT, act = D.ACT_PLACE, cd = 800, range = 60, school = D.PHYSICAL, tags = PLACE, ward = W_DECOY },
    -- The decoy holds every enemy within 24 in place and disarms it (a
    -- boss: half of each); the others, not a boss, count as behind.
    { id = DISTRACT_PULSE, act = D.ACT_AREA, cd = 10, radius = 24, school = D.PHYSICAL, tags = PLACE,
      slowBp = 10000, slowTicks = 11, atkSlowBp = 10000, atkSlowTicks = 11 },
    { id = DISTRACT_MARK, act = D.ACT_AREA, cd = 10, radius = 24, school = D.PHYSICAL, tags = PLACE,
      status = DISTRACTED, sel = { { filter = D.F_NOMARK, param = D.MARK_BOSS } } },
    { id = ULT_VENOM, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = ULT, buff = VENOM_BUFF },
    { id = ULT_SPREE, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = SPREE_BUFF },
    { id = ULT_DANCE, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = DANCE_BUFF },
    -- Venom: 5 doses of Deadly Poison on every enemy, at its rank.
    { id = VENOM_FIELD, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.NATURE, tags = ULT + POISON,
      status = DEADLY, stacks = 5, rankOf = DEADLY_APPLY },
    -- Killing Spree: a strike every 4 ticks while it lasts, in reach, each
    -- at an enemy the last four did not strike: 150% of Sinister Strike's
    -- power.
    { id = SPREE_HIT, act = D.ACT_STRIKE, cd = 4, range = CLEAVE_RANGE, school = D.PHYSICAL, tags = MELEE + ULT + CLEAVE_T,
      power = 15000, rankOf = SINISTER, needBuff = SPREE_BUFF, status = SPREE_MARK, splash = FLURRY_RADIUS,
      splashBp = 10000, cap = 0,
      sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = SPREE_MARK }, NEAREST } },
    -- Shadow Dance: an Ambush strike beside each Sinister Strike, at
    -- Ambush's rank: the opener's part above a strike. It is no opener,
    -- so the cards that answer an opener do not hear it, and it does not
    -- break Stealth.
    { id = DANCE_HIT, act = D.ACT_STRIKE, cd = 16, range = 20, school = D.PHYSICAL,
      tags = MELEE + AMBUSH_T + ULT, power = 40000, critBp = 3000, rankOf = AMBUSH, needBuff = DANCE_BUFF,
      sel = { TOUGHEST } },
    -- Endless Dance's Vanish, as the dance ends.
    { id = DANCE_VANISH, act = D.ACT_BUFF, passive = 1, cd = 1, school = D.PHYSICAL, buff = STEALTH },

    -- Assassination: the poisons' procs, each at the enemy a melee hit
    -- landed on.
    { id = DEADLY_APPLY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.NATURE, tags = POISON,
      status = DEADLY, sel = { NEAREST } },
    { id = INSTANT_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.NATURE, tags = POISON,
      power = 15000, sel = { NEAREST } },
    { id = CRIPPLE_APPLY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.NATURE, tags = POISON,
      slowBp = 5000, slowTicks = 240, status = CRIPPLED, sel = { NEAREST } },
    { id = NUMB_APPLY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.NATURE, tags = POISON,
      status = NUMBED, sel = { NEAREST } },
    { id = OCCULT_APPLY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.NATURE, tags = POISON,
      status = OCCULT, sel = { NEAREST } },
    -- Mutilate: the main hand, then the off hand at the same enemy.
    { id = MUTILATE, act = D.ACT_STRIKE, cd = 120, range = CLEAVE_RANGE, school = D.PHYSICAL,
      tags = MELEE + BUILDER + UNSTEALTH + CLEAVE_T, power = 12500, vsMark = POISONED, vsBp = 2000,
      splash = FLURRY_RADIUS, splashBp = 10000, cap = 0, sel = { NEAREST } },
    -- Fan of Knives, the ring clear: the 16 nearest within 20, once one
    -- stands there.
    { id = FAN, act = D.ACT_AREA, cd = 40, radius = 20, cap = 16, school = D.PHYSICAL,
      tags = MELEE + BUILDER + UNSTEALTH, power = 4500, rankBp = 7000 },
    -- Envenom: the most-dosed enemy in reach; each dose on it adds a
    -- quarter of the base (a mark modifier), then the doses are gone.
    { id = ENVENOM, act = D.ACT_STRIKE, cd = 1, range = 20, school = D.NATURE,
      tags = FINISHER + POISON + ENVENOM_T + CB_T, power = 60000, consume = DEADLY, ctr = COMBO, cost = 5,
      spendAll = 1, prio = FIN_PRIO,
      sel = { { filter = D.F_MARK, score = D.S_MARKS, param = DOSE } } },
    -- Garrote: a caster mid-cast in reach first, else the healthiest in
    -- reach.
    { id = GARROTE, act = D.ACT_STRIKE, cd = 16, range = 20, school = D.PHYSICAL, tags = MELEE + OPENER + UNSTEALTH,
      lockTicks = 60, status = GARROTE_DOT, needBuff = STEALTH, prio = OPEN_PRIO, sel = { CASTING, TOUGHEST } },
    { id = COLD_BLOOD_CAST, act = D.ACT_BUFF, cd = 300, school = D.PHYSICAL, buff = COLD_BLOOD },
    -- Kidney Shot: 1 s and 1 s per point; never a boss, which no stun
    -- holds, so the points go to Eviscerate.
    { id = KIDNEY, act = D.ACT_STRIKE, cd = 400, range = 20, school = D.PHYSICAL,
      tags = MELEE + FINISHER + UNSTEALTH, stunTicks = 120, controlPerPoint = 20, ctr = COMBO, cost = 5,
      spendAll = 1, prio = FIN_PRIO, sel = { CASTING_FREE, TOUGHEST_FREE } },

    -- Combat. Blade Flurry casts itself once two enemies stand within 20.
    { id = BLADE_FLURRY, act = D.ACT_BUFF, cd = 600, school = D.PHYSICAL, buff = BF_BUFF, crowdRadius = 20,
      minTargets = 2 },
    -- Slice and Dice: while its buff is down or ends within 3 s.
    { id = SND, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = FINISHER, buff = SND_BUFF, noBuff = SND_BUFF,
      buffLeft = 60, ctr = COMBO, cost = 5, spendAll = 1, prio = FIN_PRIO },
    -- Riposte answers a dodged melee hit: no melee tag, so it rolls no
    -- poison, and it spends no Stealth.
    { id = RIPOSTE_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL, power = 20000,
      atkSlowBp = 10000, atkSlowTicks = 80, sel = { NEAREST } },
    -- Between the Eyes, a thrown finisher: a caster mid-cast within 60
    -- first (its cast bar shows), else an elite or a boss (its frame
    -- shows); with neither, the points go to Eviscerate.
    { id = BTE, act = D.ACT_STRIKE, cd = 1, range = 60, school = D.PHYSICAL, tags = FINISHER + CB_T, power = 100000,
      perPoint = 17000, stunTicks = 100, controlPerPoint = 20, ctr = COMBO, cost = 5, spendAll = 1,
      prio = FIN_PRIO, sel = { CASTING, ELITE_FIRST } },
    -- Expose Armor: an elite or a boss in reach not exposed yet.
    { id = EXPOSE, act = D.ACT_STRIKE, cd = 1, range = 20, school = D.PHYSICAL, tags = MELEE + FINISHER + UNSTEALTH,
      status = EXPOSE_ST, ctr = COMBO, cost = 5, spendAll = 1, prio = FIN_PRIO,
      sel = { { filter = D.F_ELITE, score = D.S_HPMAX, nomark = EXPOSED } } },
    { id = CHEAP_SHOT, act = D.ACT_STRIKE, cd = 16, range = 20, school = D.PHYSICAL,
      tags = MELEE + OPENER + UNSTEALTH, stunTicks = 80, needBuff = STEALTH, prio = OPEN_PRIO,
      sel = { CASTING_FREE, TOUGHEST_FREE } },
    -- Improved Kick's silence on the caster Kick stopped.
    { id = KICK_LOCK, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.PHYSICAL, lockTicks = 140,
      sel = { NEAREST } },
    -- Adrenaline Rush: three enemies within 20, or an elite or a boss.
    { id = ADRENALINE, act = D.ACT_BUFF, cd = 1200, school = D.PHYSICAL, buff = AR_BUFF, crowdRadius = 20,
      minTargets = 3, crowdElite = 1 },
    -- Gouge: a caster mid-cast in reach first, else the healthiest in
    -- reach; any later damage frees it.
    { id = GOUGE, act = D.ACT_STRIKE, cd = 200, range = 20, school = D.PHYSICAL,
      tags = MELEE + BUILDER + UNSTEALTH, power = 2500, stunTicks = 80, breakable = 1,
      sel = { CASTING_FREE, TOUGHEST_FREE } },

    -- Subtlety. Ambush takes the healthiest enemy in reach.
    { id = AMBUSH, act = D.ACT_STRIKE, cd = 16, range = 20, school = D.PHYSICAL,
      tags = MELEE + OPENER + AMBUSH_T + UNSTEALTH, power = 50000, critBp = 3000, needBuff = STEALTH, prio = OPEN_PRIO,
      sel = { TOUGHEST } },
    -- Backstab: an enemy held or distracted first; x2 against it.
    { id = BACKSTAB, act = D.ACT_STRIKE, cd = 80, range = CLEAVE_RANGE, school = D.PHYSICAL,
      tags = MELEE + BUILDER + SUBTLE_T + BACKSTAB_T + UNSTEALTH + CLEAVE_T, power = 22500, vsMark = BEHIND,
      vsBp = 10000, splash = FLURRY_RADIUS, splashBp = 10000, cap = 0,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_HELD },
        { filter = D.F_MARK, score = D.S_NEAREST, param = BEHIND }, NEAREST } },
    { id = HEMO, act = D.ACT_STRIKE, cd = 120, range = CLEAVE_RANGE, school = D.PHYSICAL,
      tags = MELEE + BUILDER + SUBTLE_T + UNSTEALTH + CLEAVE_T,
      power = 14000, status = HEMO_ST, splash = FLURRY_RADIUS, splashBp = 10000, cap = 0,
      sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = HEMO_ST }, NEAREST } },
    -- Shuriken Toss: thrown at the 5 nearest within 21, once one stands
    -- there: Subtlety's second ring clear, inside 28 at +30% radius.
    { id = SHURIKEN, act = D.ACT_AREA, cd = 30, radius = 21, cap = 5, school = D.PHYSICAL, power = 15000 },
    { id = VANISH, act = D.ACT_BUFF, cd = 300, school = D.PHYSICAL, buff = STEALTH, noBuff = STEALTH },
    -- Rupture: 6 s and 2 s per point, on the healthiest elite or boss in
    -- reach without it; a lesser enemy is left to Eviscerate.
    { id = RUPTURE, act = D.ACT_STRIKE, cd = 1, range = 20, school = D.PHYSICAL,
      tags = MELEE + FINISHER + UNSTEALTH, status = RUPTURE_DOT, durationPerPoint = 40, ctr = COMBO, cost = 5,
      spendAll = 1, prio = FIN_PRIO,
      sel = { { filter = D.F_ELITE, score = D.S_HPMAX, nomark = RUPTURED } } },
    -- Sap does not break Stealth and gives no point: one enemy at a time,
    -- within 60, that carries no poison and that a stun would take on: a
    -- caster mid-cast first (its cast bar shows), else an elite (its
    -- frame shows). It holds it on its way in until a hit lands.
    { id = SAP, act = D.ACT_STRIKE, cd = 16, range = 60, school = D.PHYSICAL, stunTicks = 500,
      breakable = 1, status = SAPPED, needBuff = STEALTH, prio = OPEN_PRIO,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING, nomark = POISONED, hold = 1 },
        { filter = D.F_ELITE, score = D.S_HPMAX, nomark = POISONED, hold = 1 } } },
  },
  statuses = {
    -- Deadly Poison: 40% a second per dose, up to five, each dose
    -- refreshing it.
    { id = DEADLY, period = 20, power = 4000, rankBp = 7000, duration = 240, school = D.NATURE, stackCap = 5,
      mark = POISONED + DOSE, tags = POISON },
    -- Occult Poison: 10% a second per dose, and 4% more Nature damage
    -- taken per dose.
    { id = OCCULT, period = 20, power = 1000, duration = 240, school = D.NATURE, stackCap = 5, mark = POISONED,
      tags = POISON, takenBp = 400, takenSchool = D.NATURE },
    { id = CRIPPLED, duration = 240, school = D.NATURE, mark = POISONED, takenBp = 1000 },
    { id = NUMBED, duration = 240, school = D.NATURE, mark = POISONED, castSlowBp = 4000 },
    { id = GARROTE_DOT, period = 20, power = 4000, duration = 360, school = D.PHYSICAL },
    { id = RUPTURE_DOT, period = 20, power = 4000, duration = 320, school = D.PHYSICAL, tags = RUPTURE_T,
      mark = RUPTURED },
    -- Hemorrhage: melee hits deal 15% more to its carrier.
    { id = HEMO_ST, duration = 300, school = D.PHYSICAL, takenBp = 1500, takenTag = MELEE,
      takenDot = D.TAKEN_HITS },
    -- Expose Armor: hits and ticks ignore all of its carrier's Armor.
    { id = EXPOSE_ST, duration = 600, school = D.PHYSICAL, armorDown = 10000, mark = EXPOSED },
    { id = DISTRACTED, duration = 11, school = D.PHYSICAL, mark = BEHIND },
    { id = SPREE_MARK, duration = 16, school = D.PHYSICAL },
    { id = SAPPED, duration = 500, school = D.PHYSICAL, unique = 1 },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    -- Stealth: the next melee strike leaves it (not an ultimate's, not
    -- Riposte, not Sap); a builder that does is a sure crit.
    { id = STEALTH, duration = 600, charges = 1, consumeTag = UNSTEALTH,
      mods = { { stat = D.M_CRIT, tag = BUILDER, value = 10000 } } },
    -- Cold Blood: the next finisher that hits is a sure crit.
    { id = COLD_BLOOD, duration = 300, charges = 1, consumeTag = CB_T,
      mods = { { stat = D.M_CRIT, tag = CB_T, value = 10000 } } },
    -- Envenom: poisons proc 22.5% more often for 6 s (Deadly Poison's 40%
    -- becomes 62.5%).
    { id = ENVENOM_BUFF, duration = 120, mods = { { stat = D.M_CHANCE, tag = POISON, value = 2250 } } },
    -- Venom: +50% poison damage, and every melee hit procs the poison.
    { id = VENOM_BUFF, duration = 400, ultimate = 1,
      mods = { { stat = D.M_DAMAGE, tag = POISON, value = 5000 }, { stat = D.M_CHANCE, tag = POISON, value = 10000 } } },
    { id = SND_BUFF, duration = 420, mods = { { stat = D.M_HASTE, tag = SWING, value = 3000 } } },
    { id = BF_BUFF, duration = 300,
      mods = { { stat = D.M_HASTE, tag = SWING, value = 2000 }, { stat = D.M_CAP, tag = CLEAVE_T, value = 1 } } },
    { id = WE_BUFF, duration = 300, mods = { { stat = D.M_CAP, tag = CLEAVE_T, value = 1 } } },
    { id = AR_BUFF, duration = 300, mods = { { stat = D.M_HASTE, tag = SWING, value = 10000 } } },
    -- 25 strikes, one every 4 ticks.
    { id = SPREE_BUFF, duration = 100, ultimate = 1, tags = SPREE_T },
    { id = DANCE_BUFF, duration = 300, ultimate = 1, tags = DANCE_T, endAbility = DANCE_VANISH },
  }, Shared.buffs),
  counters = {
    -- Combo points: kept through kills and waves.
    { id = COMBO, cap = 5 },
  },
  wards = {
    { id = W_DECOY, kind = K_DECOY, hpBp = 1000, life = 120, radius = 2, abilities = { DISTRACT_PULSE, DISTRACT_MARK } },
    -- The Finisher slot (Earth).
    { id = W_SND, kind = K_SND, hpBp = 1000, elem = FINISH_SLOT, abilities = { SND } },
    { id = W_RUPTURE, kind = K_RUPTURE, hpBp = 1000, elem = FINISH_SLOT, abilities = { RUPTURE } },
    { id = W_ENVENOM, kind = K_ENVENOM, hpBp = 1000, elem = FINISH_SLOT, abilities = { ENVENOM },
      triggers = { { on = D.ON_CAST, ability = ENVENOM, effect = D.EFF_BUFF, a = ENVENOM_BUFF } } },
    { id = W_BTE, kind = K_BTE, hpBp = 1000, elem = FINISH_SLOT, abilities = { BTE } },
    { id = W_EXPOSE, kind = K_EXPOSE, hpBp = 1000, elem = FINISH_SLOT, abilities = { EXPOSE } },
    { id = W_KIDNEY, kind = K_KIDNEY, hpBp = 1000, elem = FINISH_SLOT, abilities = { KIDNEY } },
    -- The main hand's Poison slot (Fire).
    { id = W_DEADLY, kind = K_DEADLY, hpBp = 1000, elem = POISON_SLOT, abilities = { DEADLY_APPLY },
      triggers = poison(DEADLY_APPLY, 4000) },
    { id = W_OCCULT, kind = K_OCCULT, hpBp = 1000, elem = POISON_SLOT, abilities = { OCCULT_APPLY },
      triggers = poison(OCCULT_APPLY, 3000) },
    -- The off hand's Poison slot (Air).
    { id = W_INSTANT, kind = K_INSTANT, hpBp = 1000, elem = OFFHAND_SLOT, abilities = { INSTANT_HIT },
      triggers = poison(INSTANT_HIT, 5000) },
    { id = W_CRIPPLING, kind = K_CRIPPLING, hpBp = 1000, elem = OFFHAND_SLOT, abilities = { CRIPPLE_APPLY },
      triggers = poison(CRIPPLE_APPLY, 3000) },
    { id = W_NUMBING, kind = K_NUMBING, hpBp = 1000, elem = OFFHAND_SLOT, abilities = { NUMB_APPLY },
      triggers = poison(NUMB_APPLY, 2000) },
    -- The Opener slot (Water).
    { id = W_GARROTE, kind = K_GARROTE, hpBp = 1000, elem = OPENER_SLOT, abilities = { GARROTE },
      triggers = { points(GARROTE, 1) } },
    { id = W_CHEAP, kind = K_CHEAP, hpBp = 1000, elem = OPENER_SLOT, abilities = { CHEAP_SHOT },
      triggers = { points(CHEAP_SHOT, 2) } },
    { id = W_AMBUSH, kind = K_AMBUSH, hpBp = 1000, elem = OPENER_SLOT, abilities = { AMBUSH },
      triggers = { points(AMBUSH, 1) } },
    { id = W_SAP, kind = K_SAP, hpBp = 1000, elem = OPENER_SLOT, abilities = { SAP } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- The kit: Sinister Strike (with Eviscerate) and Fan of Knives are
    -- owned from the start, for their Rank cards.
    { id = 1752, kind = S, kit = 1, icon = 136189, abilities = { SINISTER, EVISCERATE } },
    { id = 409240, kind = S, kit = 1, icon = 236273, abilities = { FAN } },

    -- Assassination. Every family may draft the poisons; only an
    -- Assassination build gets the cards that raise them.
    { id = 2835, kind = S, family = ASSASSINATION, starter = 1, icon = 132290, ward = W_DEADLY },
    { id = 8681, kind = S, family = ASSASSINATION, icon = 132273, ward = W_INSTANT },
    { id = 3420, kind = S, family = ASSASSINATION, icon = 132274, ward = W_CRIPPLING, maxRank = 1 },
    { id = 5763, kind = S, family = ASSASSINATION, icon = 136066, ward = W_NUMBING, maxRank = 1 },
    { id = 1310707, kind = S, family = ASSASSINATION, rarity = UNCOMMON, icon = 236270, abilities = { MUTILATE },
      triggers = {
        { on = D.ON_CAST, ability = MUTILATE, noEcho = 1, effect = D.EFF_EXTRA, a = MUTILATE, b = 1, c = 10000 },
        points(MUTILATE, 2),
      } },
    { id = 32645, kind = S, family = ASSASSINATION, rarity = UNCOMMON, icon = 132287, ward = W_ENVENOM,
      mods = { { stat = D.M_DAMAGE, tag = ENVENOM_T, mark = DOSE, each = 5, perStack = 1, value = 2500 } } },
    { id = 703, kind = S, family = ASSASSINATION, icon = 132297, ward = W_GARROTE },
    { id = 16513, kind = T, family = ASSASSINATION, icon = 132293, needs = POISON, needsFamily = ASSASSINATION,
      mods = { { stat = D.M_DAMAGE, tag = POISON, value = 4000 } } },
    { id = 14113, kind = T, family = ASSASSINATION, icon = 132273, needs = POISON, needsFamily = ASSASSINATION,
      mods = { { stat = D.M_CHANCE, tag = POISON, value = 2000 } } },
    { id = 14186, kind = T, family = ASSASSINATION, rarity = UNCOMMON, icon = 136130,
      triggers = { { on = D.ON_CRIT, tag = BUILDER, icd = 1, effect = D.EFF_COUNTER, a = COMBO, b = 1 } } },
    { id = 14177, kind = T, family = ASSASSINATION, rarity = RARE, icon = 135988, abilities = { COLD_BLOOD_CAST } },
    -- Tree-gated: Occult Poison, Kidney Shot and its talent, Ruthlessness
    -- and Lethality.
    { id = 458822, kind = S, family = ASSASSINATION, rarity = RARE, icon = 135935, node = 2, ward = W_OCCULT },
    { id = C_KIDNEY, kind = S, family = ASSASSINATION, rarity = RARE, icon = 132298, node = 3, ward = W_KIDNEY,
      maxRank = 1 },
    { id = 14174, kind = T, family = ASSASSINATION, rarity = UNCOMMON, icon = 132298, node = 3, needsCard = C_KIDNEY,
      mods = { { stat = D.M_DAMAGE, mark = D.MARK_STUNNED, value = 1000 } } },
    { id = 14156, kind = T, family = ASSASSINATION, rarity = RARE, icon = 132122, node = 4,
      triggers = { { on = D.ON_CAST, tag = FINISHER, chance = 6000, effect = D.EFF_COUNTER, a = COMBO, b = 1 } } },
    { id = 14128, kind = T, family = ASSASSINATION, rarity = UNCOMMON, icon = 132109, node = 4,
      mods = { { stat = D.M_CRIT_MULT, tag = BUILDER, value = 3000 } } },

    -- Combat.
    { id = C_BLADE_FLURRY, kind = S, family = COMBAT, starter = 1, icon = 132350, maxRank = 1,
      abilities = { BLADE_FLURRY } },
    { id = 5171, kind = S, family = COMBAT, icon = 132306, ward = W_SND, maxRank = 1 },
    -- Defence and retaliation: the dodge, and the counter-strike.
    { id = 14251, kind = S, family = COMBAT, icon = 132336, abilities = { RIPOSTE_HIT },
      mods = { { stat = D.M_DODGE, value = 500 } },
      triggers = { { on = D.ON_DODGE, icd = 40, effect = D.EFF_EXTRA, a = RIPOSTE_HIT, b = 1, c = 10000 } } },
    { id = 400009, kind = S, family = COMBAT, rarity = UNCOMMON, icon = 135610, ward = W_BTE },
    { id = 8647, kind = S, family = COMBAT, rarity = UNCOMMON, icon = 132354, ward = W_EXPOSE, maxRank = 1 },
    { id = 1833, kind = S, family = COMBAT, icon = 132092, ward = W_CHEAP, maxRank = 1 },
    { id = 1776, kind = S, family = COMBAT, icon = 132155, abilities = { GOUGE }, triggers = { points(GOUGE, 1) } },
    { id = 18427, kind = T, family = COMBAT, icon = 132275, mods = { { stat = D.M_DAMAGE, tag = SWING, value = 600 } } },
    { id = 13960, kind = T, family = COMBAT, rarity = UNCOMMON, icon = 135328,
      triggers = { { on = D.ON_CAST, ability = SINISTER, noEcho = 1, chance = 500, effect = D.EFF_EXTRA, b = 1,
        c = 10000 } } },
    { id = 13713, kind = T, family = COMBAT, icon = 132269, mods = { { stat = D.M_DODGE, value = 500 } } },
    { id = 30919, kind = T, family = COMBAT, rarity = UNCOMMON, icon = 135882, needsCard = C_BLADE_FLURRY,
      triggers = { { on = D.ON_CAST, ability = BLADE_FLURRY, effect = D.EFF_BUFF, a = WE_BUFF } } },
    { id = 13754, kind = T, family = COMBAT, icon = 132219, abilities = { KICK_LOCK },
      mods = { { stat = D.M_HASTE, tag = KICK_T, value = 2500 } },
      triggers = { { on = D.ON_CAST, ability = KICK, effect = D.EFF_EXTRA, a = KICK_LOCK, b = 1, c = 10000 } } },
    -- Precision: the 1.x talent's 5% more melee hits, as damage.
    { id = 13705, kind = T, family = COMBAT, icon = 132222, mods = { { stat = D.M_DAMAGE, tag = MELEE, value = 500 } } },
    -- Tree-gated: Adrenaline Rush, Flawless Execution, Relentless Strikes.
    { id = 13750, kind = S, family = COMBAT, rarity = EPIC, icon = 136206, maxRank = 1, node = 7,
      abilities = { ADRENALINE } },
    { id = 1310711, kind = T, family = COMBAT, rarity = RARE, icon = 135345, node = 8,
      mods = { { stat = D.M_COST, tag = FINISHER, value = -1 } } },
    { id = 14179, kind = T, family = COMBAT, rarity = RARE, icon = 132340, node = 9,
      triggers = { { on = D.ON_CAST, tag = FINISHER, effect = D.EFF_CUT, b = 20, c = BUILDER } } },

    -- Subtlety.
    { id = C_AMBUSH, kind = S, family = SUBTLETY, starter = 1, icon = 132282, ward = W_AMBUSH },
    { id = C_BACKSTAB, kind = S, family = SUBTLETY, icon = 132090, abilities = { BACKSTAB },
      mods = { { stat = D.M_DAMAGE, tag = BACKSTAB_T, mark = D.MARK_HELD, value = 10000 } },
      triggers = { points(BACKSTAB, 1) } },
    { id = 16511, kind = S, family = SUBTLETY, rarity = UNCOMMON, icon = 136168, abilities = { HEMO },
      triggers = { points(HEMO, 1) } },
    -- A point for each enemy it hits.
    { id = 399986, kind = S, family = SUBTLETY, rarity = UNCOMMON, icon = 135431, abilities = { SHURIKEN },
      triggers = { { on = D.ON_HIT, ability = SHURIKEN, noEcho = 1, effect = D.EFF_COUNTER, a = COMBO, b = 1 } } },
    { id = C_VANISH, kind = S, family = SUBTLETY, rarity = UNCOMMON, icon = 132331, maxRank = 1, abilities = { VANISH } },
    { id = C_RUPTURE, kind = S, family = SUBTLETY, icon = 132302, ward = W_RUPTURE },
    { id = 6770, kind = S, family = SUBTLETY, icon = 132310, ward = W_SAP, maxRank = 1 },
    { id = 14183, kind = T, family = SUBTLETY, icon = 136183, needs = OPENER,
      triggers = { { on = D.ON_CAST, tag = OPENER, effect = D.EFF_COUNTER, a = COMBO, b = 2 } } },
    { id = 14079, kind = T, family = SUBTLETY, icon = 132282, needsCard = C_AMBUSH,
      mods = { { stat = D.M_CRIT, tag = AMBUSH_T, value = 1500 } } },
    { id = 462708, kind = T, family = SUBTLETY, rarity = RARE, icon = 626005, needsCard = C_BACKSTAB,
      triggers = { { on = D.ON_CAST, ability = BACKSTAB, noEcho = 1, chance = 1500, effect = D.EFF_BUFF, a = STEALTH } } },
    { id = 1310728, kind = T, family = SUBTLETY, icon = 132297, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, tag = MELEE, mark = D.MARK_LOW, value = 1500 } } },
    { id = 14171, kind = T, family = SUBTLETY, rarity = UNCOMMON, icon = 135315,
      mods = { { stat = D.M_ARMOR_PEN, tag = MELEE, value = 3000 }, { stat = D.M_DAMAGE, tag = RUPTURE_T, value = 3000 } } },
    { id = 14185, kind = T, family = SUBTLETY, rarity = RARE, icon = 136121, needsCard = C_VANISH,
      triggers = { { on = D.ON_CAST, ability = VANISH, effect = D.EFF_CUT, b = 100000, c = BUILDER } } },
    -- Tree-gated: Thousand Cuts, Initiative.
    { id = 1310721, kind = T, family = SUBTLETY, rarity = EPIC, icon = 132302, node = 13, needsCard = C_RUPTURE,
      triggers = { { on = D.ON_DOT, status = RUPTURE_DOT, icd = 4, effect = D.EFF_CUT, b = 2, c = SUBTLE_T } } },
    { id = 13976, kind = T, family = SUBTLETY, rarity = RARE, icon = 136159, node = 14, needs = OPENER,
      triggers = {
        { on = D.ON_CAST, tag = OPENER, effect = D.EFF_COUNTER, a = COMBO, b = 1 },
        { on = D.ON_CRIT, ability = AMBUSH, effect = D.EFF_COUNTER, a = COMBO, b = 1 },
      } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Distract after any ultimate.
  -- Nodes 2, 3, 4, 7, 8, 9, 13 and 14 open their cards for the draft.
  tree = {
    -- Venom: the doses land as its buff starts.
    { id = 1, branch = ASSASSINATION, cost = 1, icon = 135341, ultimate = ULT_VENOM, abilities = { VENOM_FIELD },
      triggers = { { on = D.ON_CAST, ability = ULT_VENOM, effect = D.EFF_EXTRA, a = VENOM_FIELD, b = 1, c = 10000 } } },
    { id = 2, branch = ASSASSINATION, cost = 2, icon = 135935, after = { 1 } },
    { id = 3, branch = ASSASSINATION, cost = 2, icon = 132298, after = { 2 } },
    { id = 4, branch = ASSASSINATION, cost = 3, icon = 132122, after = { 3 } },
    -- Lingering Venom: the field takes the 5 doses again 10 s later.
    { id = 5, branch = ASSASSINATION, cost = 3, icon = 135341, after = { 4 },
      triggers = { { on = D.ON_CAST, ability = ULT_VENOM, effect = D.EFF_LATER, a = VENOM_FIELD, b = 200,
        c = 10000 } } },
    -- Killing Spree: the node owns its strikes.
    { id = 6, branch = COMBAT, cost = 1, icon = 236277, ultimate = ULT_SPREE, abilities = { SPREE_HIT } },
    { id = 7, branch = COMBAT, cost = 2, icon = 136206, after = { 6 } },
    { id = 8, branch = COMBAT, cost = 2, icon = 135345, after = { 7 } },
    { id = 9, branch = COMBAT, cost = 3, icon = 132340, after = { 8 } },
    -- Spree Mastery: 7 s, 35 strikes.
    { id = 10, branch = COMBAT, cost = 3, icon = 236277, after = { 9 },
      mods = { { stat = D.M_BUFF_DURATION, tag = SPREE_T, value = 4000 } } },
    -- Shadow Dance: Stealth as it starts, for the slotted opener; the node
    -- owns its strikes.
    { id = 11, branch = SUBTLETY, cost = 1, icon = 236279, ultimate = ULT_DANCE, abilities = { DANCE_HIT },
      triggers = { { on = D.ON_CAST, ability = ULT_DANCE, effect = D.EFF_BUFF, a = STEALTH } } },
    -- Improved Distract: radius 32, and distracted enemies take 10% more
    -- from the tower's hits.
    { id = 12, branch = SUBTLETY, cost = 2, icon = 132289, after = { 11 },
      mods = { { stat = D.M_RADIUS, tag = PLACE, value = 3334 }, { stat = D.M_DAMAGE, mark = BEHIND, value = 1000 } } },
    { id = 13, branch = SUBTLETY, cost = 2, icon = 132302, after = { 12 } },
    { id = 14, branch = SUBTLETY, cost = 3, icon = 136159, after = { 13 } },
    -- Endless Dance: 20 s, then a free Vanish.
    { id = 15, branch = SUBTLETY, cost = 3, icon = 236279, after = { 14 }, abilities = { DANCE_VANISH },
      mods = { { stat = D.M_BUFF_DURATION, tag = DANCE_T, value = 3334 } } },
    { id = 16, cost = 2, icon = 132289, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.ROGUE = Content.rogue

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. The slots' wards are states, not tokens on the board. Area
-- flashes are keyed by ability id.
Content.addVisuals("ROGUE", {
  [K_TOWER] = { r = 230, g = 210, b = 90, size = 8 },
  [K_DECOY] = { r = 200, g = 190, b = 150, size = 2 },
  [K_SND] = { r = 220, g = 200, b = 80, size = 2, hidden = true },
  [K_RUPTURE] = { r = 170, g = 30, b = 30, size = 2, hidden = true },
  [K_ENVENOM] = { r = 90, g = 200, b = 60, size = 2, hidden = true },
  [K_BTE] = { r = 200, g = 160, b = 110, size = 2, hidden = true },
  [K_EXPOSE] = { r = 160, g = 140, b = 120, size = 2, hidden = true },
  [K_KIDNEY] = { r = 190, g = 120, b = 90, size = 2, hidden = true },
  [K_DEADLY] = { r = 60, g = 170, b = 50, size = 2, hidden = true },
  [K_INSTANT] = { r = 120, g = 220, b = 90, size = 2, hidden = true },
  [K_CRIPPLING] = { r = 110, g = 150, b = 80, size = 2, hidden = true },
  [K_NUMBING] = { r = 140, g = 110, b = 190, size = 2, hidden = true },
  [K_OCCULT] = { r = 120, g = 60, b = 160, size = 2, hidden = true },
  [K_GARROTE] = { r = 150, g = 40, b = 40, size = 2, hidden = true },
  [K_CHEAP] = { r = 200, g = 170, b = 60, size = 2, hidden = true },
  [K_AMBUSH] = { r = 110, g = 90, b = 140, size = 2, hidden = true },
  [K_SAP] = { r = 130, g = 130, b = 150, size = 2, hidden = true },
}, {
  [DISTRACT_PULSE] = { r = 200, g = 190, b = 150 },
  [DISTRACT_MARK] = { r = 200, g = 190, b = 150 },
  [VENOM_FIELD] = { r = 80, g = 200, b = 60 },
  [FAN] = { r = 200, g = 210, b = 220 },
  [SHURIKEN] = { r = 180, g = 190, b = 210 },
  -- The strikes Blade Flurry carries share one look; Killing Spree has its own.
  [SINISTER] = { r = 230, g = 215, b = 140 },
  [EVISCERATE] = { r = 230, g = 215, b = 140 },
  [MUTILATE] = { r = 230, g = 215, b = 140 },
  [BACKSTAB] = { r = 230, g = 215, b = 140 },
  [HEMO] = { r = 230, g = 215, b = 140 },
  [SPREE_HIT] = { r = 170, g = 180, b = 230 },
})
