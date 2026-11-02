local addonName, ns = ...

-- The Warrior: its kit and its three families' cards, on the shared
-- rules, roster, waves and neutral cards (Content/Shared.lua). Distances
-- are in arena units, times in ticks (20 per second), powers in basis
-- points of the class unit (72, one rank-1 Heroic Strike). Card ids are
-- spell ids and icons are file ids; card names and faces live in the
-- locale table under CARD_<id> and CARD_<id>_FACE, outside the hashed
-- content.
-- Ids come from block 1 (1001-1999, docs/classes.md): abilities
-- 1001-1399, statuses 1400-1449, buffs 1450-1499, counters 1500-1549,
-- wards 1600-1699, kinds 1800-1999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local MELEE, ULT, SWING, PLACE = D.TAG_MELEE, D.TAG_ULT, D.TAG_SWING, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: Intercept's cooldown, the
-- spinning attacks, Revenge's hits, Thunder Clap, Spearing Strike, and
-- one per ultimate's buff for the nodes that raise it.
local LEAP, SWEEP, REVENGE_T, CLAP = 4096, 8192, 16384, 32768
local SPEAR, BLADESTORM, RECKLESS, SHOUT = 65536, 131072, 262144, 524288
-- Class-local mark: Rended.
local MARK_REND = 1
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }
-- An enemy that stands at range and a stun would take on.
local RANGED_FREE = { filter = D.F_NOMARK, score = D.S_NEAREST, param = D.MARK_MELEE, hold = 1 }
-- Casters, and a caster mid-cast that a stun would stop.
local CASTERS = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTER }
local CASTING_FREE = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING, hold = 1 }

-- Abilities: the kit and the ultimates' parts.
local HEROIC, THROW, INTERCEPT, BANNER, BANNER_TAUNT = 1001, 1002, 1003, 1004, 1005
local ULT_BS, BS_PULSE, ULT_RECK, ULT_SHOUT, SHOUT_COUNTER = 1006, 1007, 1008, 1009, 1010
-- Arms.
local REND, MORTAL, OVERPOWER, EXECUTE, SPEARING, CHARGE = 1011, 1012, 1013, 1014, 1015, 1016
local SD_EXECUTE, VICTORY, BS_REND = 1017, 1018, 1019
-- Fury.
local WHIRLWIND, BLOODTHIRST, DEATH_WISH, HEROIC_THROW, OFFHAND, OFFHAND_WW = 1021, 1022, 1023, 1024, 1025, 1026
local LEAP_STRIKE, RAGING_BLOW, PIERCING_HOWL = 1027, 1028, 1029
-- Protection.
local REVENGE, SHIELD_SLAM, THUNDER_CLAP, CONCUSSION, SHIELD_BASH, CHARGE_V = 1031, 1032, 1033, 1034, 1035, 1036
-- Statuses, buffs, counters.
local REND_DOT = 1401
local BS_BUFF, RECK_BUFF, SHOUT_BUFF, ENRAGE_BUFF, FLURRY_BUFF, DW_BUFF = 1451, 1452, 1453, 1454, 1455, 1456
local RAGE = 1501
-- Wards: the banner, then the stance slot's wards.
local W_BANNER, W_BATTLE, W_BERSERKER = 1601, 1602, 1603
-- Content kinds: the shared tower's, then the banner and the stances.
local K_TOWER, K_BANNER, K_BATTLE, K_BERSERKER = 1, 1802, 1803, 1804

-- Cards, by spell id.
local C_OVERPOWER, C_EXECUTE, C_CHARGE, C_WM_AXE, C_WM_SWORD = 11585, 20662, 11578, 12700, 12281
local C_ENRAGE, C_REVENGE, C_THUNDER_CLAP = 12317, 6572, 11581

local S, T = D.CARD_SPELL, D.CARD_TALENT
local COMMON, UNCOMMON, RARE = 1, 2, 3
local ARMS, FURY, PROTECTION = 1, 2, 3

Content.warrior = {
  rules = Shared.rules,
  unit = 72,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    hp = 1000, armor = 40,
    -- The base attack first, with its Throw: no enemy may outrange them.
    -- The Bladestorm pulse and the Challenging Shout counter-strike wait
    -- for their ultimate's buff.
    abilities = { HEROIC, THROW, INTERCEPT, BS_PULSE, SHOUT_COUNTER },
    -- The placeable and the ultimates come from the tree.
    placeable = BANNER,
    spellSlots = 5,
    -- The stance slot starts in Battle Stance.
    totems = { W_BATTLE },
    triggers = {
      -- Rage: 4 per Heroic Strike, 2 per Throw, 1 per hit taken, 10 per
      -- Intercept.
      { on = D.ON_HIT, ability = HEROIC, effect = D.EFF_COUNTER, a = RAGE, b = 4 },
      { on = D.ON_HIT, ability = THROW, effect = D.EFF_COUNTER, a = RAGE, b = 2 },
      { on = D.ON_HIT_TAKEN, effect = D.EFF_COUNTER, a = RAGE, b = 1 },
      { on = D.ON_CAST, ability = INTERCEPT, effect = D.EFF_COUNTER, a = RAGE, b = 10 },
      -- During Challenging Shout every melee attacker takes a counter-strike.
      { on = D.ON_HIT_TAKEN, buff = SHOUT_BUFF, effect = D.EFF_EXTRA, a = SHOUT_COUNTER, b = 1, c = 10000 },
    },
  },
  abilities = {
    -- The kit: Heroic Strike and its Throw, Intercept, Mocking Banner and
    -- the parts of the ultimates.
    { id = HEROIC, act = D.ACT_STRIKE, cd = 24, range = 16, school = D.PHYSICAL, tags = MELEE + SWING,
      power = 10000, orElse = THROW, sel = { NEAREST } },
    { id = THROW, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, minRange = 16, school = D.PHYSICAL,
      tags = MELEE + SWING, power = 8000, sel = { CASTERS, NEAREST } },
    -- With Improved Intercept, a leap at a ranged enemy when nobody casts.
    { id = INTERCEPT, act = D.ACT_INTERRUPT, cd = 300, range = 60, school = D.PHYSICAL, tags = MELEE + LEAP,
      power = 5000, stunTicks = 60, orElse = LEAP_STRIKE },
    { id = BANNER, act = D.ACT_PLACE, cd = 1200, range = 80, school = D.PHYSICAL, tags = PLACE, ward = W_BANNER },
    { id = BANNER_TAUNT, act = D.ACT_AREA, cd = 40, radius = 30, school = D.PHYSICAL, tauntTicks = 200 },
    -- Bladestorm: a buff, and a pulse that fires every 20 ticks while it
    -- is up, six in all.
    { id = ULT_BS, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = BS_BUFF },
    { id = BS_PULSE, act = D.ACT_AREA, cd = 20, radius = 60, school = D.PHYSICAL, tags = MELEE + ULT,
      power = 10000, rankOf = HEROIC, needBuff = BS_BUFF },
    { id = ULT_RECK, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = RECK_BUFF },
    { id = ULT_SHOUT, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = SHOUT_BUFF },
    { id = SHOUT_COUNTER, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL,
      tags = MELEE + ULT + REVENGE_T, power = 18000, rankOf = REVENGE, sel = { NEAREST } },

    -- Arms. Rend's strike deals nothing: the bleed is the damage.
    { id = REND, act = D.ACT_STRIKE, cd = 20, range = 16, school = D.PHYSICAL, tags = MELEE, power = 0,
      status = REND_DOT, sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = REND_DOT } } },
    { id = MORTAL, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE, power = 35000,
      sel = { { filter = D.F_ANY, score = D.S_HPMAX } } },
    { id = OVERPOWER, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 20000, sel = { NEAREST } },
    { id = EXECUTE, act = D.ACT_STRIKE, cd = 20, range = 16, school = D.PHYSICAL, tags = MELEE, power = 35000,
      sel = { { filter = D.F_MARK, score = D.S_HPMIN, param = D.MARK_LOW } } },
    { id = SPEARING, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.PHYSICAL, tags = MELEE + SPEAR,
      power = 15000, sel = { ELITE_FIRST, CASTERS, NEAREST } },
    { id = CHARGE, act = D.ACT_STRIKE, cd = 200, range = 60, minRange = 20, school = D.PHYSICAL, tags = MELEE,
      power = 0, stunTicks = 20, sel = { CASTING_FREE, RANGED_FREE } },
    -- Sudden Death's own Execute, at Execute's rank: the node works
    -- without the card.
    { id = SD_EXECUTE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 35000, rankOf = EXECUTE, sel = { NEAREST } },
    { id = VICTORY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 20000, sel = { NEAREST } },
    -- Unending Storm: Rend on every enemy each Bladestorm pulse reaches.
    { id = BS_REND, act = D.ACT_AREA, cd = 20, radius = 60, school = D.PHYSICAL, tags = ULT, power = 0,
      status = REND_DOT, rankOf = REND, needBuff = BS_BUFF },

    -- Fury. Whirlwind needs two enemies in its circle.
    { id = WHIRLWIND, act = D.ACT_AREA, cd = 160, radius = 20, cap = 8, minTargets = 2, school = D.PHYSICAL,
      tags = MELEE + SWEEP, power = 15000 },
    { id = BLOODTHIRST, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 22500, sel = { NEAREST } },
    -- Once per wave: each wave start makes it ready.
    { id = DEATH_WISH, act = D.ACT_BUFF, cd = 100000, school = D.PHYSICAL, buff = DW_BUFF },
    { id = HEROIC_THROW, act = D.ACT_STRIKE, cd = 120, range = 60, minRange = 16, school = D.PHYSICAL,
      tags = MELEE, power = 22500, sel = { CASTERS, NEAREST } },
    -- Dual Wield: an off-hand swing timer of its own, and an off-hand hit
    -- on each enemy a Whirlwind hits.
    { id = OFFHAND, act = D.ACT_STRIKE, cd = 26, range = 16, school = D.PHYSICAL, tags = MELEE + SWING,
      power = 5000, rankOf = HEROIC, sel = { NEAREST } },
    { id = OFFHAND_WW, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL, tags = MELEE,
      power = 5000, rankOf = WHIRLWIND, sel = { NEAREST } },
    { id = LEAP_STRIKE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, minRange = 20, school = D.PHYSICAL,
      tags = MELEE, power = 5000, stunTicks = 60, sel = { RANGED_FREE } },
    { id = RAGING_BLOW, act = D.ACT_STRIKE, cd = 160, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 15000, needBuff = ENRAGE_BUFF, sel = { NEAREST } },
    { id = PIERCING_HOWL, act = D.ACT_AREA, cd = 400, radius = 30, school = D.PHYSICAL, power = 0,
      slowBp = 5000, slowTicks = 120 },

    -- Protection. Revenge hits the attacker and the two enemies nearest it.
    { id = REVENGE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL,
      tags = MELEE + REVENGE_T, power = 18000, splash = 16, splashBp = 10000, cap = 2, sel = { NEAREST } },
    -- 300% and half the base Armor (40 / 2 = 20, 28% of the unit) as one
    -- power, so the flat part ranks up with the rest.
    { id = SHIELD_SLAM, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 32778, sel = { { filter = D.F_ANY, score = D.S_HPMAX } } },
    { id = THUNDER_CLAP, act = D.ACT_AREA, cd = 120, radius = 20, school = D.PHYSICAL, tags = MELEE + CLAP,
      power = 9000 },
    { id = CONCUSSION, act = D.ACT_STRIKE, cd = 300, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 20000, stunTicks = 100, sel = { ELITE_FIRST, NEAREST } },
    { id = SHIELD_BASH, act = D.ACT_INTERRUPT, cd = 240, range = 16, lockTicks = 60, school = D.PHYSICAL,
      tags = MELEE, power = 5000 },
    { id = CHARGE_V, act = D.ACT_STRIKE, cd = 200, range = 60, minRange = 20, school = D.PHYSICAL, tags = MELEE,
      power = 0, stunTicks = 20, sel = { CASTING_FREE, RANGED_FREE } },
  },
  statuses = {
    -- 7 ticks of 20%, one every 3 s.
    { id = REND_DOT, period = 60, power = 2000, duration = 420, school = D.PHYSICAL, mark = MARK_REND },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    { id = BS_BUFF, duration = 120, ultimate = 1, tags = BLADESTORM },
    { id = RECK_BUFF, duration = 300, ultimate = 1, tags = RECKLESS, mods = { { stat = D.M_CRIT, value = 10000 } } },
    { id = SHOUT_BUFF, duration = 200, ultimate = 1, tags = SHOUT },
    { id = ENRAGE_BUFF, duration = 240, mods = { { stat = D.M_DAMAGE, value = 1500 } } },
    { id = FLURRY_BUFF, duration = 300, charges = 3, consumeTag = SWING,
      mods = { { stat = D.M_HASTE, tag = SWING, value = 3000 } } },
    { id = DW_BUFF, duration = 600, mods = { { stat = D.M_DAMAGE, value = 2000 } } },
  }, Shared.buffs),
  counters = {
    { id = RAGE, cap = 100 },
  },
  wards = {
    { id = W_BANNER, kind = K_BANNER, hpBp = 2000, life = 200, radius = 3, abilities = { BANNER_TAUNT } },
    -- The stance slot (Earth): one stance at a time, standing until a
    -- stance card replaces it.
    { id = W_BATTLE, kind = K_BATTLE, hpBp = 1000, elem = D.EARTH, mods = { { stat = D.M_CRIT, value = 500 } } },
    { id = W_BERSERKER, kind = K_BERSERKER, hpBp = 1000, elem = D.EARTH,
      mods = { { stat = D.M_CRIT, value = 500 } } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- The kit: Heroic Strike (with its Throw) and Battle Stance are owned
    -- from the start. Heroic Strike's Rank cards raise both swings.
    { id = 78, kind = S, kit = 1, family = ARMS, icon = 132282, abilities = { HEROIC, THROW } },
    { id = 2457, kind = S, kit = 1, family = ARMS, icon = 132349, ward = W_BATTLE, maxRank = 1 },

    -- Fury first: the starter draft offers Whirlwind, Rend, then Revenge.
    { id = 1680, kind = S, family = FURY, starter = 1, icon = 132369, abilities = { WHIRLWIND } },
    { id = 2458, kind = S, family = FURY, icon = 132275, ward = W_BERSERKER, maxRank = 1 },
    { id = 23894, kind = S, family = FURY, rarity = UNCOMMON, icon = 136012, abilities = { BLOODTHIRST } },
    { id = 12328, kind = S, family = FURY, rarity = UNCOMMON, icon = 136146, maxRank = 1, abilities = { DEATH_WISH },
      triggers = { { on = D.ON_WAVE, effect = D.EFF_RESET, a = DEATH_WISH } } },
    { id = 57755, kind = S, family = FURY, icon = 132453, abilities = { HEROIC_THROW } },
    { id = 12323, kind = S, family = FURY, icon = 136147, maxRank = 1, abilities = { PIERCING_HOWL } },
    { id = 23584, kind = T, family = FURY, rarity = UNCOMMON, icon = 132147, abilities = { OFFHAND, OFFHAND_WW },
      triggers = {
        { on = D.ON_HIT, ability = OFFHAND, effect = D.EFF_COUNTER, a = RAGE, b = 2 },
        { on = D.ON_HIT, ability = WHIRLWIND, effect = D.EFF_EXTRA, a = OFFHAND_WW, b = 1, c = 10000 },
      } },
    { id = C_ENRAGE, kind = T, family = FURY, icon = 136224,
      triggers = { { on = D.ON_HIT_TAKEN, chance = 3000, effect = D.EFF_BUFF, a = ENRAGE_BUFF } } },
    { id = 12319, kind = T, family = FURY, rarity = UNCOMMON, icon = 132152,
      triggers = { { on = D.ON_CRIT, tag = MELEE, effect = D.EFF_BUFF, a = FLURRY_BUFF } } },
    { id = 12320, kind = T, family = FURY, icon = 132292, maxPicks = 3, mods = { { stat = D.M_CRIT, value = 500 } } },
    { id = 20504, kind = T, family = FURY, rarity = UNCOMMON, icon = 132307, abilities = { LEAP_STRIKE },
      mods = { { stat = D.M_HASTE, tag = LEAP, value = 5000 } },
      triggers = { { on = D.ON_CAST, ability = LEAP_STRIKE, effect = D.EFF_COUNTER, a = RAGE, b = 10 } } },
    -- Tree-gated: Raging Blow.
    { id = 402911, kind = S, family = FURY, rarity = RARE, icon = 132215, needsCard = C_ENRAGE, node = 7,
      abilities = { RAGING_BLOW } },

    -- Arms.
    { id = 772, kind = S, family = ARMS, starter = 1, icon = 132155, abilities = { REND } },
    { id = 21553, kind = S, family = ARMS, rarity = UNCOMMON, icon = 132355, abilities = { MORTAL } },
    { id = C_OVERPOWER, kind = S, family = ARMS, icon = 132223, abilities = { OVERPOWER },
      triggers = { { on = D.ON_HIT, tag = MELEE, mark = MARK_REND, noEcho = 1, chance = 1500, effect = D.EFF_EXTRA,
        a = OVERPOWER, b = 1, c = 10000 } } },
    { id = C_EXECUTE, kind = S, family = ARMS, rarity = UNCOMMON, icon = 135358, abilities = { EXECUTE } },
    { id = 1310222, kind = S, family = ARMS, icon = 135124, abilities = { SPEARING },
      mods = { { stat = D.M_VS_ELITE, tag = SPEAR, value = 20000 } } },
    { id = C_CHARGE, kind = S, family = ARMS, icon = 132337, maxRank = 1, abilities = { CHARGE },
      triggers = { { on = D.ON_CAST, ability = CHARGE, effect = D.EFF_COUNTER, a = RAGE, b = 15 } } },
    { id = 1289682, kind = T, family = ARMS, rarity = UNCOMMON, icon = 135271, maxPicks = 3, needsCard = C_OVERPOWER,
      chanceOf = C_OVERPOWER, chanceBp = 1000 },
    { id = 16493, kind = T, family = ARMS, rarity = RARE, icon = 132312,
      mods = { { stat = D.M_CRIT_MULT, value = 2000 } } },
    -- Tree-gated: Weaponmaster (one weapon per run), Sudden Death, Victory
    -- Rush.
    { id = C_WM_AXE, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132397, maxPicks = 4, node = 2,
      excludes = { C_WM_SWORD }, mods = { { stat = D.M_CRIT, value = 500 } } },
    { id = C_WM_SWORD, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132397, maxPicks = 4, node = 2,
      triggers = { { on = D.ON_HIT, tag = MELEE, noEcho = 1, chance = 500, effect = D.EFF_EXTRA, a = HEROIC, b = 1,
        c = 10000 } } },
    { id = 29725, kind = T, family = ARMS, rarity = RARE, icon = 132346, node = 3, abilities = { SD_EXECUTE },
      triggers = { { on = D.ON_HIT, tag = MELEE, noEcho = 1, chance = 1000, effect = D.EFF_EXTRA, a = SD_EXECUTE,
        b = 1, c = 10000 } } },
    -- The killed enemy is gone, so the strike comes a tick later at the
    -- nearest one.
    { id = 402927, kind = T, family = ARMS, rarity = RARE, icon = 132342, node = 4, abilities = { VICTORY },
      triggers = { { on = D.ON_KILL, icd = 20, effect = D.EFF_LATER, a = VICTORY, b = 1, c = 10000 } } },

    -- Protection. Revenge answers 15% of the melee hits the tower takes.
    { id = C_REVENGE, kind = S, family = PROTECTION, starter = 1, icon = 132353, abilities = { REVENGE },
      triggers = { { on = D.ON_HIT_TAKEN, icd = 40, chance = 1500, effect = D.EFF_EXTRA, a = REVENGE, b = 1,
        c = 10000 } } },
    { id = 23925, kind = S, family = PROTECTION, rarity = UNCOMMON, icon = 134951, abilities = { SHIELD_SLAM } },
    { id = C_THUNDER_CLAP, kind = S, family = PROTECTION, icon = 136105, abilities = { THUNDER_CLAP } },
    { id = 12809, kind = S, family = PROTECTION, rarity = UNCOMMON, icon = 132325, abilities = { CONCUSSION } },
    { id = 12797, kind = T, family = PROTECTION, rarity = UNCOMMON, icon = 132353, maxPicks = 2,
      needsCard = C_REVENGE, mods = { { stat = D.M_DAMAGE, tag = REVENGE_T, value = 6000 } } },
    { id = 16538, kind = T, family = PROTECTION, icon = 134950, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, value = 1000 } } },
    { id = 12287, kind = T, family = PROTECTION, icon = 132326, needsCard = C_THUNDER_CLAP,
      mods = { { stat = D.M_HASTE, tag = CLAP, value = 5000 } } },
    -- Tree-gated: Shield Bash, and Vanguard's Charge for Protection builds
    -- (Charge's twin: the same icon, and each excludes the other).
    { id = 1672, kind = S, family = PROTECTION, rarity = RARE, icon = 132357, node = 12, abilities = { SHIELD_BASH } },
    { id = 1310317, kind = S, family = PROTECTION, rarity = RARE, icon = 132337, maxRank = 1, node = 13,
      excludes = { C_CHARGE }, abilities = { CHARGE_V },
      triggers = { { on = D.ON_CAST, ability = CHARGE_V, effect = D.EFF_COUNTER, a = RAGE, b = 15 } } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Mocking Banner after any
  -- ultimate. Nodes 2, 3, 4, 7, 8, 9, 12, 13 and 14 open cards for the
  -- draft.
  tree = {
    { id = 1, branch = ARMS, cost = 1, icon = 236303, ultimate = ULT_BS },
    { id = 2, branch = ARMS, cost = 2, icon = 132397, after = { 1 } },
    { id = 3, branch = ARMS, cost = 2, icon = 132346, after = { 2 } },
    { id = 4, branch = ARMS, cost = 3, icon = 132342, after = { 3 } },
    -- Unending Storm: Bladestorm lasts 8 s and Rends what it hits.
    { id = 5, branch = ARMS, cost = 3, icon = 236303, after = { 4 }, abilities = { BS_REND },
      mods = { { stat = D.M_BUFF_DURATION, tag = BLADESTORM, value = 3334 } } },
    { id = 6, branch = FURY, cost = 1, icon = 132109, ultimate = ULT_RECK },
    { id = 7, branch = FURY, cost = 2, icon = 132215, after = { 6 } },
    { id = 8, branch = FURY, cost = 2, icon = 135727, after = { 7 } },
    { id = 9, branch = FURY, cost = 3, icon = 136009, after = { 8 } },
    -- Unchained Fury: Recklessness lasts 20 s.
    { id = 10, branch = FURY, cost = 3, icon = 132109, after = { 9 },
      mods = { { stat = D.M_BUFF_DURATION, tag = RECKLESS, value = 3334 } } },
    { id = 11, branch = PROTECTION, cost = 1, icon = 132091, ultimate = ULT_SHOUT },
    { id = 12, branch = PROTECTION, cost = 2, icon = 132357, after = { 11 } },
    { id = 13, branch = PROTECTION, cost = 2, icon = 132337, after = { 12 } },
    { id = 14, branch = PROTECTION, cost = 3, icon = 135871, after = { 13 } },
    -- Rallying Shout: Challenging Shout lasts 15 s and its counter-strikes
    -- deal half again as much.
    { id = 15, branch = PROTECTION, cost = 3, icon = 132091, after = { 14 },
      mods = { { stat = D.M_BUFF_DURATION, tag = SHOUT, value = 5000 } },
      triggers = { { on = D.ON_HIT_TAKEN, buff = SHOUT_BUFF, effect = D.EFF_EXTRA, a = SHOUT_COUNTER, b = 1,
        c = 5000 } } },
    { id = 16, cost = 2, icon = 132483, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Shared.enemies,
  waves = Shared.waves,
}

Content.sets = Content.sets or {}
Content.sets.WARRIOR = Content.warrior

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. A stance is a state of the tower, not drawn. Area flashes are
-- keyed by ability id.
Content.addVisuals("WARRIOR", {
  [K_BANNER] = { r = 190, g = 40, b = 40, size = 3 },
  [K_BATTLE] = { r = 200, g = 60, b = 50, size = 2, hidden = true },
  [K_BERSERKER] = { r = 220, g = 120, b = 40, size = 2, hidden = true },
}, {
  [BANNER_TAUNT] = { r = 190, g = 40, b = 40 },
  [BS_PULSE] = { r = 200, g = 200, b = 210 },
  [BS_REND] = { r = 160, g = 30, b = 30 },
  [WHIRLWIND] = { r = 210, g = 190, b = 160 },
  [PIERCING_HOWL] = { r = 150, g = 150, b = 190 },
  [THUNDER_CLAP] = { r = 120, g = 160, b = 230 },
})
