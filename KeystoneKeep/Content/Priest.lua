local addonName, ns = ...

-- The Priest: its kit and its three families' cards, on the neutral cards
-- (Content/Shared.lua) and the roster of the murlocs, the Scourge, the
-- Defias, the gnolls and kobolds, the ogres and the demons, two families a
-- run, with its rules and waves (Content/Roster.lua), every enemy of which
-- ends in contact with the tower. Distances are in arena units, times in
-- ticks (20 per second), powers in basis points of the class unit (60, one
-- rank-1 Smite). Ids come from block 5 (docs/classes.md); card ids are
-- spell ids and icons are file ids. Card names and faces live in the locale
-- table under CARD_<id> and CARD_<id>_FACE, outside the hashed content.
-- docs/classes/priest.md lists where the content approximates the design.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, ULT, PLACE = D.TAG_SPELL, D.TAG_ULT, D.TAG_PLACE
-- Class-local tags. LIGHT: Smite and Holy Fire. PENITENCE and SEAR tag
-- one ultimate each, for the nodes that raise it. SOUL: Weakened Soul.
-- EXECUTE: Shadow Word: Death. SHADOW_HIT: what deals Shadow damage, for
-- the talents that act on it. MARKS: what puts the pain mark on.
local LIGHT, PENANCE, NOVA, FLAY = 4096, 8192, 16384, 32768
local SMITE_TAG, PENITENCE, SEAR, SOUL, EXECUTE = 65536, 131072, 262144, 524288, 1048576
local SHADOW_HIT, MARKS = 2097152, 4194304
-- Class-local mark: PAIN on a target of Shadow Word: Pain or Holy Fire,
-- the one Penance seeks and Power in Light punishes.
local MARK_PAIN = 1
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }

-- Abilities: the kit and the ultimates' parts.
local SMITE, SILENCE, TENDRILS, TENDRIL_GRIP = 5001, 5002, 5003, 5004
local ULT_PENITENCE, PENITENCE_VOLLEY, ULT_HALO, HALO_RETURN = 5005, 5006, 5007, 5008
local ULT_SEAR, SEAR_PULSE, SHIELD_CAST, REFLECTION, HALO_BURN = 5009, 5010, 5011, 5012, 5013
-- Discipline.
local PENANCE_BOLT, PAIN, STARSHARDS, FOCUS, SHADOWGUARD_ZAP = 5020, 5021, 5022, 5023, 5024
local FEEDBACK, POWER_INFUSION, AEGIS_BURST = 5025, 5026, 5027
-- Holy.
local HOLY_NOVA, HOLY_FIRE, CHASTISE, MENDING_BOLT, FLASH = 5040, 5041, 5042, 5044, 5045
-- Shadow.
local MIND_FLAY, PLAGUE, MIND_BLAST, BLACKOUT_STUN, DOMINATE, SCREAM = 5060, 5061, 5062, 5063, 5064, 5065
local SW_DEATH = 5066
-- Statuses, buffs, counters.
local ST_PAIN, ST_FIRE, ST_PLAGUE, ST_STAR, ST_FLASH, ST_WEAVE = 5400, 5401, 5402, 5403, 5404, 5405
local FOCUS_BUFF, INFUSION_BUFF, PENITENCE_BUFF, SEAR_BUFF = 5450, 5451, 5452, 5453
local SHIELD, WEAKENED_SOUL = 5454, 5455
local INNER_FOCUS, SHADOWGUARD, AEGIS = 5500, 5501, 5502
-- The placeable's ward, and the content kinds: the tower's, then the
-- ward's.
local W_TENDRILS = 5600
local K_TOWER, K_TENDRILS = 5800, 5801

-- Cards, by spell id.
local C_PENANCE, C_HOLY_FIRE, C_MIND_FLAY, C_PLAGUE, C_SW_DEATH = 402174, 14914, 15407, 2944, 1309595

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local DISCIPLINE, HOLY, SHADOW = 1, 2, 3
-- The Aura places: card group 1.
local AURA = 1

Content.priest = {
  rules = Content.roster.rules,
  unit = 60,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Cloth, under its kit shield: less health and Armor than the mail
    -- tower.
    hp = 990, armor = 20,
    -- The base attack first. Holy Nova is every family's ring clear.
    abilities = { SMITE, SILENCE, SHIELD_CAST, HOLY_NOVA },
    -- The placeable and the ultimates come from the tree.
    placeable = TENDRILS,
    spellSlots = 4,
    -- Two Aura places, apart from the spell slots.
    groups = { 2 },
    -- Each Power Word: Shield leaves Weakened Soul and starts Divine
    -- Aegis's store empty. Each Holy Nova, a free one included, also heals
    -- the tower a little.
    triggers = {
      { on = D.ON_CAST, ability = SHIELD_CAST, effect = D.EFF_BUFF, a = WEAKENED_SOUL },
      { on = D.ON_CAST, ability = SHIELD_CAST, effect = D.EFF_SPEND, a = AEGIS, b = 0 },
      { on = D.ON_CAST, ability = HOLY_NOVA, effect = D.EFF_HEAL, a = 50 },
    },
  },
  abilities = {
    -- The kit: Smite, Silence, Power Word: Shield, Holy Nova, Void
    -- Tendrils and the ultimates' parts.
    { id = SMITE, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.HOLY, tags = SPELL + LIGHT + SMITE_TAG,
      power = 10000, sel = { NEAREST } },
    { id = SILENCE, act = D.ACT_INTERRUPT, cd = 400, range = 60, lockTicks = 100, school = D.SHADOW, tags = SPELL },
    -- Cast whenever the tower has neither the shield nor Weakened Soul;
    -- the shield's own power sets its absorb.
    { id = SHIELD_CAST, act = D.ACT_BUFF, cd = 20, school = D.HOLY, tags = SPELL, buff = SHIELD,
      noBuff = SHIELD, noBuff2 = WEAKENED_SOUL },
    { id = TENDRILS, act = D.ACT_PLACE, cd = 1200, range = 90, school = D.SHADOW, tags = PLACE, ward = W_TENDRILS },
    -- Roots and taunts what stands near the ward, every 10 ticks; a boss
    -- passes untouched.
    { id = TENDRIL_GRIP, act = D.ACT_AREA, cd = 10, radius = 20, school = D.SHADOW, rootTicks = 40, tauntTicks = 20,
      sel = { { filter = D.F_NOMARK, param = D.MARK_BOSS } } },
    -- Ultimate Penitence: a volley at every enemy each second while the
    -- tower ascends; each volley is one Penance bolt.
    { id = ULT_PENITENCE, act = D.ACT_BUFF, cd = 1, school = D.HOLY, tags = SPELL + ULT, buff = PENITENCE_BUFF },
    { id = PENITENCE_VOLLEY, act = D.ACT_FIELD, cd = 20, school = D.HOLY, tags = SPELL + ULT + PENITENCE,
      power = 7500, rankOf = PENANCE_BOLT, needBuff = PENITENCE_BUFF },
    -- Crystalline Reflection: a strike back at a melee attacker while
    -- the shield holds.
    { id = REFLECTION, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, tags = SPELL,
      power = 2000, sel = { NEAREST } },
    -- Halo: ten Holy Novas on every enemy at once, then Holy Fire's burn
    -- on every enemy but a boss, at Holy Fire's rank.
    { id = ULT_HALO, act = D.ACT_FIELD, cd = 1, school = D.HOLY, tags = SPELL + ULT, power = 50000,
      rankOf = HOLY_NOVA },
    { id = HALO_BURN, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.HOLY, tags = SPELL + ULT, status = ST_FIRE,
      rankOf = HOLY_FIRE, sel = { { filter = D.F_NOMARK, param = D.MARK_BOSS } } },
    { id = HALO_RETURN, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.HOLY, tags = SPELL + ULT, power = 50000,
      rankOf = HOLY_NOVA },
    -- Mind Sear: a Mind Flay tick on every enemy each second while it
    -- lasts.
    { id = ULT_SEAR, act = D.ACT_BUFF, cd = 1, school = D.SHADOW, tags = SPELL + ULT + SHADOW_HIT, buff = SEAR_BUFF },
    { id = SEAR_PULSE, act = D.ACT_FIELD, cd = 20, school = D.SHADOW, tags = SPELL + ULT + SEAR, power = 4000,
      rankOf = MIND_FLAY, slowBp = 5000, slowTicks = 25, needBuff = SEAR_BUFF },

    -- Discipline. Penance's three bolts: the cast, then two later
    -- firings, each at the nearest enemy that carries the pain mark. The
    -- channel holds the action lane, ahead of Mind Flay.
    { id = PENANCE_BOLT, act = D.ACT_STRIKE, cd = 240, range = 72, school = D.HOLY, tags = SPELL + PENANCE,
      power = 7500, lane = 1, busy = 60, channel = 1, prio = 6,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = MARK_PAIN }, NEAREST } },
    -- One new target per cast: the healthiest enemy in reach without it,
    -- an elite or a boss when one is in reach, whose life outlasts the
    -- ticks; the ring's bodies die before the first.
    { id = PAIN, act = D.ACT_STRIKE, cd = 120, range = 60, school = D.SHADOW, tags = SPELL + SHADOW_HIT + MARKS,
      status = ST_PAIN,
      sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = ST_PAIN } } },
    { id = STARSHARDS, act = D.ACT_STRIKE, cd = 300, range = 60, school = D.ARCANE, tags = SPELL, status = ST_STAR,
      sel = { { filter = D.F_ANY, score = D.S_FARTHEST } } },
    { id = FOCUS, act = D.ACT_BUFF, passive = 1, cd = 1, school = D.HOLY, buff = FOCUS_BUFF },
    { id = SHADOWGUARD_ZAP, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.SHADOW,
      tags = SPELL + SHADOW_HIT,
      power = 5500, sel = { NEAREST } },
    -- A ready Feedback waits for a cast to start.
    { id = FEEDBACK, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.SHADOW, tags = SPELL + SHADOW_HIT,
      power = 8500,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING } } },
    { id = POWER_INFUSION, act = D.ACT_BUFF, cd = 900, school = D.HOLY, buff = INFUSION_BUFF },
    -- Divine Aegis: what the broken shield absorbed, to every enemy near
    -- the tower.
    { id = AEGIS_BURST, act = D.ACT_AREA, passive = 1, cd = 1, radius = 24, school = D.HOLY, tags = SPELL,
      addCounter = AEGIS },

    -- Holy Nova, the ring clear: every enemy within 20 of the tower, where
    -- the roster's enemies stand in contact.
    { id = HOLY_NOVA, act = D.ACT_AREA, cd = 80, radius = 20, school = D.HOLY, tags = SPELL + NOVA, power = 5000 },

    -- Holy.
    { id = HOLY_FIRE, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.HOLY, tags = SPELL + LIGHT + MARKS,
      power = 14000,
      status = ST_FIRE, sel = { ELITE_FIRST, { filter = D.F_LACKS, score = D.S_NEAREST, param = ST_FIRE }, NEAREST } },
    { id = CHASTISE, act = D.ACT_STRIKE, cd = 600, range = 60, school = D.HOLY, tags = SPELL, power = 29000,
      stunTicks = 40, sel = { { filter = D.F_ANY, score = D.S_HPMAX } } },
    -- Confounding Flash stuns the 8 nearest within 30 that a stun would
    -- take on, and leaves them taking more Holy damage.
    { id = FLASH, act = D.ACT_AREA, cd = 400, radius = 30, cap = 8, school = D.HOLY, tags = SPELL,
      stunTicks = 60, status = ST_FLASH, sel = { { filter = D.F_ANY, hold = 1 } } },
    { id = MENDING_BOLT, act = D.ACT_CHAIN, passive = 1, cd = 1, range = 60, school = D.HOLY, tags = SPELL,
      power = 11500, jumps = 5, jumpRange = 30, sel = { NEAREST } },

    -- Shadow. Mind Flay's three ticks: the cast, then two later firings,
    -- each at the nearest enemy. The channel holds the action lane.
    { id = MIND_FLAY, act = D.ACT_STRIKE, cd = 60, range = 40, school = D.SHADOW, tags = SPELL + FLAY + SHADOW_HIT,
      power = 4000,
      slowBp = 5000, slowTicks = 25, lane = 1, busy = 60, channel = 1, sel = { NEAREST } },
    { id = PLAGUE, act = D.ACT_STRIKE, cd = 480, range = 60, school = D.SHADOW, tags = SPELL + SHADOW_HIT,
      status = ST_PLAGUE,
      sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = ST_PLAGUE } } },
    { id = MIND_BLAST, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.SHADOW, tags = SPELL + SHADOW_HIT,
      power = 21000,
      sel = { ELITE_FIRST, NEAREST } },
    -- Shadow Word: Death aims only at an enemy at or under 20% health,
    -- the one with the least first. A target that lives costs the tower
    -- 5% of its health, never taking it under 10%.
    { id = SW_DEATH, act = D.ACT_STRIKE, cd = 360, range = 60, school = D.SHADOW, tags = SPELL + EXECUTE + SHADOW_HIT,
      power = 37000, hpCostBp = 500, hpCostKill = 1, hpFloorBp = 1000,
      sel = { { filter = D.F_MARK, score = D.S_HPMIN, param = D.MARK_LOW } } },
    { id = BLACKOUT_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.SHADOW, tags = SPELL,
      stunTicks = 60, sel = { NEAREST } },
    -- Mind Control holds the enemy with the most health that a stun would
    -- take on, never a boss.
    { id = DOMINATE, act = D.ACT_STRIKE, cd = 900, range = 40, school = D.SHADOW, tags = SPELL, stunTicks = 200,
      sel = { { filter = D.F_ANY, score = D.S_HPMAX, hold = 1 } } },
    { id = SCREAM, act = D.ACT_AREA, cd = 600, radius = 20, cap = 5, school = D.SHADOW, tags = SPELL,
      stunTicks = 80, sel = { { filter = D.F_ANY, hold = 1 } } },
  },
  statuses = {
    { id = ST_PAIN, period = 60, power = 3000, duration = 360, school = D.SHADOW, mark = MARK_PAIN },
    { id = ST_FIRE, period = 40, power = 2100, duration = 200, school = D.HOLY, mark = MARK_PAIN },
    { id = ST_PLAGUE, period = 60, power = 4250, duration = 480, school = D.SHADOW },
    { id = ST_STAR, period = 40, power = 14334, duration = 120, school = D.ARCANE },
    { id = ST_FLASH, duration = 120, school = D.HOLY, takenBp = 2500, takenSchool = D.HOLY },
    -- +3% Shadow damage taken per stack, 5 at most.
    { id = ST_WEAVE, duration = 300, school = D.SHADOW, stackCap = 5, takenBp = 300, takenSchool = D.SHADOW },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    -- Power Word: Shield: 250% of U, for 30 s at most.
    { id = SHIELD, duration = 600, shield = 1, shieldPower = 25000, shieldRank = SHIELD_CAST, store = AEGIS },
    { id = WEAKENED_SOUL, duration = 300, tags = SOUL },
    -- Three sure crits for the Penance bolts that follow.
    { id = FOCUS_BUFF, duration = 300, charges = 3, consumeTag = PENANCE,
      mods = { { stat = D.M_CRIT, tag = PENANCE, value = 9500 } } },
    { id = INFUSION_BUFF, duration = 300, mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 2500 } } },
    -- The ultimates' windows: 5 volleys, 6 pulses.
    { id = PENITENCE_BUFF, duration = 100, ultimate = 1, tags = PENITENCE },
    { id = SEAR_BUFF, duration = 120, ultimate = 1, tags = SEAR },
  }, Shared.buffs),
  counters = {
    { id = INNER_FOCUS, cap = 3 },
    { id = SHADOWGUARD, cap = 3, start = 3, refill = 200 },
    -- What the shield absorbed, for Divine Aegis.
    { id = AEGIS, cap = 1000000, store = 1 },
  },
  wards = {
    -- 37.5% of the tower's health, with the tower's Armor.
    { id = W_TENDRILS, kind = K_TENDRILS, hpBp = 3750, armorBp = 10000, life = 300, radius = 3,
      abilities = { TENDRIL_GRIP } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- Smite and Holy Nova are the tower's own: the run owns their Holy
    -- cards from the start, for their Rank cards.
    { id = 585, kind = S, kit = 1, family = HOLY, icon = 135924, abilities = { SMITE } },
    { id = 15237, kind = S, kit = 1, family = HOLY, icon = 135922, abilities = { HOLY_NOVA } },

    -- Discipline.
    { id = C_PENANCE, kind = S, family = DISCIPLINE, starter = 1, icon = 237545, abilities = { PENANCE_BOLT },
      triggers = {
        { on = D.ON_CAST, ability = PENANCE_BOLT, noEcho = 1, effect = D.EFF_LATER, a = PENANCE_BOLT, b = 20,
          c = 10000 },
        { on = D.ON_CAST, ability = PENANCE_BOLT, noEcho = 1, effect = D.EFF_LATER, a = PENANCE_BOLT, b = 40,
          c = 10000 },
      } },
    { id = 589, kind = S, family = DISCIPLINE, family2 = SHADOW, icon = 136207, abilities = { PAIN } },
    -- Power in Light acts on the pain mark: it needs a card that puts it on.
    { id = 1309969, kind = T, family = DISCIPLINE, rarity = UNCOMMON, icon = 135972, maxPicks = 3, needs = MARKS,
      mods = {
        { stat = D.M_DAMAGE, tag = SMITE_TAG, mark = MARK_PAIN, value = 1500 },
        { stat = D.M_DAMAGE, tag = PENANCE, mark = MARK_PAIN, value = 1500 },
        { stat = D.M_DAMAGE, tag = PENITENCE, mark = MARK_PAIN, value = 1500 },
      } },
    { id = 1225132, kind = T, family = DISCIPLINE, icon = 135969, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 500 } } },
    { id = 10797, kind = S, family = DISCIPLINE, rarity = UNCOMMON, icon = 135753, abilities = { STARSHARDS } },
    -- Every third Penance cast arms three sure crits.
    { id = 14751, kind = T, family = DISCIPLINE, rarity = UNCOMMON, icon = 135863, needsCard = C_PENANCE,
      abilities = { FOCUS },
      triggers = { { on = D.ON_CAST, ability = PENANCE_BOLT, noEcho = 1, effect = D.EFF_COUNTER, a = INNER_FOCUS,
        b = 1, c = FOCUS } } },
    -- The shield's upgrades: a burst of all it absorbed when it breaks, a
    -- shorter Weakened Soul, a free Penance when it breaks.
    { id = 431622, kind = T, family = DISCIPLINE, rarity = RARE, icon = 237539, abilities = { AEGIS_BURST },
      triggers = { { on = D.ON_BREAK, buff = SHIELD, effect = D.EFF_EXTRA, a = AEGIS_BURST, b = 1, c = 10000 } } },
    -- 300 ticks to 220.
    { id = 402000, kind = T, family = DISCIPLINE, rarity = UNCOMMON, icon = 135948,
      mods = { { stat = D.M_BUFF_DURATION, tag = SOUL, value = -2666 } } },
    { id = 14531, kind = T, family = DISCIPLINE, rarity = RARE, icon = 136107, needsCard = C_PENANCE,
      triggers = { { on = D.ON_BREAK, buff = SHIELD, effect = D.EFF_RESET, a = PENANCE_BOLT } } },
    { id = 18137, kind = S, family = DISCIPLINE, rarity = UNCOMMON, group = AURA, icon = 136051,
      abilities = { SHADOWGUARD_ZAP },
      triggers = { { on = D.ON_HIT_TAKEN, ranged = 1, icd = 20, effect = D.EFF_ZAP, a = SHADOWGUARD,
        b = SHADOWGUARD_ZAP } } },
    -- Tree-gated: Feedback, Power Infusion.
    { id = 13896, kind = S, family = DISCIPLINE, rarity = RARE, group = AURA, icon = 136189, node = 2,
      abilities = { FEEDBACK } },
    { id = 10060, kind = S, family = DISCIPLINE, rarity = EPIC, icon = 135939, maxRank = 1, node = 4,
      abilities = { POWER_INFUSION } },

    -- Holy.
    { id = C_HOLY_FIRE, kind = S, family = HOLY, starter = 1, icon = 135972, abilities = { HOLY_FIRE } },
    -- At most one free nova per tick.
    { id = 14909, kind = T, family = HOLY, rarity = UNCOMMON, icon = 135973, maxPicks = 3, needs = NOVA,
      needsCard = C_HOLY_FIRE,
      triggers = { { on = D.ON_DOT, status = ST_FIRE, chance = 1000, icd = 1, effect = D.EFF_EXTRA, a = HOLY_NOVA,
        b = 1, c = 10000 } } },
    -- Holy Words: each Smite and each Holy Nova bring Chastise back
    -- sooner. A racial spell, in no family: owning a Holy card does not
    -- raise its offer weight.
    { id = 1277331, kind = S, family = 0, rarity = UNCOMMON, icon = 135886, abilities = { CHASTISE },
      triggers = {
        { on = D.ON_CAST, ability = SMITE, effect = D.EFF_CUT, a = CHASTISE, b = 40 },
        { on = D.ON_CAST, ability = HOLY_NOVA, effect = D.EFF_CUT, a = CHASTISE, b = 20 },
      } },
    { id = 1277455, kind = S, family = HOLY, rarity = UNCOMMON, icon = 135907, maxRank = 1, abilities = { FLASH } },
    -- Holy Reach: Smite's and Holy Fire's range and Holy Nova's radius,
    -- two picks.
    { id = 27789, kind = T, family = HOLY, rarity = UNCOMMON, icon = 135949, maxPicks = 2,
      mods = { { stat = D.M_RANGE_BP, tag = LIGHT, value = 1000 }, { stat = D.M_RADIUS, tag = NOVA, value = 1000 } } },
    { id = 14889, kind = T, family = HOLY, icon = 135967, maxPicks = 3,
      mods = { { stat = D.M_CRIT, school = D.HOLY, value = 200 } } },
    -- 10% off the cooldown: 1 / 0.9 = +11.11% speed.
    { id = 18530, kind = T, family = HOLY, rarity = UNCOMMON, icon = 135971,
      mods = { { stat = D.M_HASTE, tag = LIGHT, value = 1111 } } },
    -- Tree-gated: Prayer of Mending, Surge of Light.
    { id = 401859, kind = S, family = HOLY, rarity = EPIC, group = AURA, icon = 135944, node = 7,
      abilities = { MENDING_BOLT },
      triggers = { { on = D.ON_HIT_TAKEN, ranged = 1, icd = 200, effect = D.EFF_EXTRA, a = MENDING_BOLT, b = 1,
        c = 10000 } } },
    { id = 431664, kind = T, family = HOLY, rarity = RARE, icon = 135981, node = 8,
      triggers = { { on = D.ON_CRIT, school = D.HOLY, icd = 20, effect = D.EFF_RESET, a = SMITE } } },

    -- Shadow.
    { id = C_MIND_FLAY, kind = S, family = SHADOW, starter = 1, icon = 136208, abilities = { MIND_FLAY },
      triggers = {
        { on = D.ON_CAST, ability = MIND_FLAY, noEcho = 1, effect = D.EFF_LATER, a = MIND_FLAY, b = 20, c = 10000 },
        { on = D.ON_CAST, ability = MIND_FLAY, noEcho = 1, effect = D.EFF_LATER, a = MIND_FLAY, b = 40, c = 10000 },
      } },
    { id = 1225139, kind = T, family = SHADOW, rarity = UNCOMMON, icon = 136213, maxPicks = 3, needsCard = C_MIND_FLAY,
      mods = { { stat = D.M_DAMAGE, tag = FLAY, value = 2000 } } },
    { id = C_PLAGUE, kind = S, family = SHADOW, rarity = UNCOMMON, icon = 252997, abilities = { PLAGUE } },
    -- The Plague's host, dying, passes it on with the time it had left.
    { id = 1309950, kind = T, family = SHADOW, rarity = RARE, icon = 252996, needsCard = C_PLAGUE,
      triggers = { { on = D.ON_DEATH, status = ST_PLAGUE, effect = D.EFF_SPREAD, a = ST_PLAGUE, b = 2, c = 20 } } },
    -- Shadow Weaving and Vampiric Embrace act on Shadow damage: each needs
    -- a card that deals it. Blackout's stun rides a Shadow hit on a target
    -- that lives through it, which Mind Flay's ticks give; the dots only
    -- tick, and the other Shadow hits come too seldom or kill.
    { id = 15257, kind = T, family = SHADOW, rarity = RARE, icon = 136123, needs = SHADOW_HIT,
      triggers = {
        { on = D.ON_HIT, school = D.SHADOW, effect = D.EFF_STATUS, a = ST_WEAVE },
        { on = D.ON_DOT, school = D.SHADOW, effect = D.EFF_STATUS, a = ST_WEAVE },
      } },
    { id = 8092, kind = S, family = SHADOW, icon = 136224, abilities = { MIND_BLAST } },
    { id = C_SW_DEATH, kind = S, family = SHADOW, rarity = UNCOMMON, icon = 136149, abilities = { SW_DEATH } },
    { id = 1310076, kind = T, family = SHADOW, rarity = UNCOMMON, icon = 136149, needsCard = C_SW_DEATH,
      mods = { { stat = D.M_CRIT, tag = EXECUTE, value = 3000 } } },
    { id = 17322, kind = T, family = SHADOW, icon = 136130,
      mods = { { stat = D.M_RANGE_BP, tag = SPELL, school = D.SHADOW, value = 2000 } } },
    { id = 15326, kind = T, family = SHADOW, rarity = UNCOMMON, icon = 136160, maxPicks = 3, needsCard = C_MIND_FLAY,
      abilities = { BLACKOUT_STUN },
      triggers = { { on = D.ON_HIT, school = D.SHADOW, chance = 400, effect = D.EFF_EXTRA, a = BLACKOUT_STUN, b = 1,
        c = 10000 } } },
    { id = 15286, kind = T, family = SHADOW, rarity = RARE, icon = 136230, needs = SHADOW_HIT,
      mods = { { stat = D.M_LEECH, school = D.SHADOW, value = 1000 } } },
    -- Tree-gated: Shadowform, Mind Control, Psychic Scream.
    { id = 15473, kind = T, family = SHADOW, rarity = EPIC, group = AURA, icon = 136200, node = 12,
      mods = { { stat = D.M_DAMAGE, school = D.SHADOW, value = 1500 },
        { stat = D.M_CRIT_MULT, school = D.SHADOW, value = 5000 },
        { stat = D.M_DAMAGE, tag = SMITE_TAG, value = 1500 } } },
    { id = 605, kind = S, family = SHADOW, rarity = EPIC, icon = 136206, maxRank = 1, node = 13,
      abilities = { DOMINATE } },
    { id = 8122, kind = S, family = SHADOW, rarity = RARE, icon = 136184, maxRank = 1, node = 14,
      abilities = { SCREAM } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Void Tendrils after any ultimate.
  -- Nodes 2, 4, 7, 8, 12, 13 and 14 open their cards for the draft.
  tree = {
    -- Ultimate Penitence's cast also puts up a full Power Word: Shield,
    -- Weakened Soul or not, its store started empty.
    { id = 1, branch = DISCIPLINE, cost = 1, icon = 237545, ultimate = ULT_PENITENCE, abilities = { PENITENCE_VOLLEY },
      triggers = {
        { on = D.ON_CAST, ability = ULT_PENITENCE, effect = D.EFF_SPEND, a = AEGIS, b = 0 },
        { on = D.ON_CAST, ability = ULT_PENITENCE, effect = D.EFF_BUFF, a = SHIELD },
      } },
    { id = 2, branch = DISCIPLINE, cost = 2, icon = 136189, after = { 1 } },
    -- Crystalline Reflection: the shield strikes back at melee attackers.
    { id = 3, branch = DISCIPLINE, cost = 2, icon = 135940, after = { 2 }, abilities = { REFLECTION },
      triggers = { { on = D.ON_HIT_TAKEN, buff = SHIELD, effect = D.EFF_EXTRA, a = REFLECTION, b = 1,
        c = 10000 } } },
    { id = 4, branch = DISCIPLINE, cost = 3, icon = 135939, after = { 3 } },
    -- Lasting Penitence: 2 more volleys.
    { id = 5, branch = DISCIPLINE, cost = 3, icon = 237545, after = { 4 },
      mods = { { stat = D.M_BUFF_DURATION, tag = PENITENCE, value = 4000 } } },
    { id = 6, branch = HOLY, cost = 1, icon = 135925, ultimate = ULT_HALO, abilities = { HALO_BURN },
      triggers = { { on = D.ON_CAST, ability = ULT_HALO, effect = D.EFF_EXTRA, a = HALO_BURN, b = 1,
        c = 10000 } } },
    { id = 7, branch = HOLY, cost = 2, icon = 135944, after = { 6 } },
    { id = 8, branch = HOLY, cost = 2, icon = 135981, after = { 7 } },
    -- Divine Hymn: each wave starts with Holy Nova and Chastise ready.
    { id = 9, branch = HOLY, cost = 3, icon = 237540, after = { 8 },
      triggers = {
        { on = D.ON_WAVE, effect = D.EFF_RESET, a = HOLY_NOVA },
        { on = D.ON_WAVE, effect = D.EFF_RESET, a = CHASTISE },
      } },
    -- Returning Light: Halo hits every enemy again 1 s later.
    { id = 10, branch = HOLY, cost = 3, icon = 135925, after = { 9 }, abilities = { HALO_RETURN },
      triggers = { { on = D.ON_CAST, ability = ULT_HALO, effect = D.EFF_LATER, a = HALO_RETURN, b = 20,
        c = 10000 } } },
    { id = 11, branch = SHADOW, cost = 1, icon = 237565, ultimate = ULT_SEAR, abilities = { SEAR_PULSE } },
    { id = 12, branch = SHADOW, cost = 2, icon = 136200, after = { 11 } },
    { id = 13, branch = SHADOW, cost = 2, icon = 136206, after = { 12 } },
    { id = 14, branch = SHADOW, cost = 3, icon = 136184, after = { 13 } },
    -- Dark Inspiration: 2 more pulses (120 ticks to 160).
    { id = 15, branch = SHADOW, cost = 3, icon = 237565, after = { 14 },
      mods = { { stat = D.M_BUFF_DURATION, tag = SEAR, value = 3334 } } },
    { id = 16, cost = 2, icon = 136243, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.PRIEST = Content.priest

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. Area flashes are keyed by ability id.
Content.addVisuals("PRIEST", {
  [K_TOWER] = { r = 230, g = 220, b = 255, size = 8 },
  [K_TENDRILS] = { r = 90, g = 40, b = 140, size = 3 },
}, {
  [TENDRIL_GRIP] = { r = 110, g = 50, b = 170 },
  [PENITENCE_VOLLEY] = { r = 255, g = 230, b = 150 },
  [ULT_HALO] = { r = 255, g = 240, b = 180 },
  [HALO_BURN] = { r = 255, g = 180, b = 90 },
  [HALO_RETURN] = { r = 255, g = 240, b = 180 },
  [SEAR_PULSE] = { r = 150, g = 70, b = 200 },
  [AEGIS_BURST] = { r = 255, g = 250, b = 200 },
  [HOLY_NOVA] = { r = 255, g = 235, b = 160 },
  [FLASH] = { r = 255, g = 250, b = 220 },
  [SCREAM] = { r = 120, g = 60, b = 160 },
})
