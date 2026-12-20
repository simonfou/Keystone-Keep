local addonName, ns = ...

-- The Warlock: its kit and its three families' cards, on the neutral cards
-- (Content/Shared.lua) and the roster of the murlocs, the Scourge, the
-- Defias, the gnolls and kobolds, the ogres and the demons, two families a
-- run, with its rules and waves (Content/Roster.lua), every enemy of which
-- ends in contact with the tower. Distances are in arena units, times in
-- ticks (20 per second), powers in basis points of the class unit (90, one
-- rank-1 Shadow Bolt). Card ids are spell ids and icons are file ids; card
-- names and faces live in the locale table under CARD_<id> and
-- CARD_<id>_FACE, outside the hashed content. Ids come from block 8
-- (8001-8999, docs/classes.md): abilities 8001-8399, statuses 8400-8449,
-- buffs 8450-8499, counters 8500-8549, wards 8600-8699, pets 8700-8799,
-- kinds 8800-8999. docs/classes/warlock.md lists where the content
-- approximates the design.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, ULT, PET, PLACE = D.TAG_SPELL, D.TAG_ULT, D.TAG_PET, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: Shadow Bolt and Drain Soul
-- (Pandemic); Corruption; Drain Soul; every demon summon (the demon
-- cards' needs); the Demon slot's own calls (Fel Domination); the Imp's
-- Firebolt; Immolate; Conflagrate; the Destruction spells (Ruin); Soul
-- Fire; the three ultimates' own, for the nodes that raise them;
-- Shadowburn (Shadow and Flame).
local FOCUS, CORR_T, DRAIN_T, DEMON_T = 4096, 8192, 16384, 32768
local CALL_T, FIREBOLT_T, IMMO_T, CONFLAG_T = 65536, 131072, 262144, 524288
local DESTRO, DOOM_T, INF_T, HF_T = 1048576, 4194304, 8388608, 16777216
local SB_T = 33554432
-- Class-local marks: every damage-over-time of the tower (Wrack and Soul
-- Siphon count them); Immolate (Conflagrate, Incinerate); Demonic Brand;
-- Bane of Havoc.
local DOT, IMMO, BRAND_M, HAVOC_M = 1, 2, 4, 8
local LOW = D.MARK_LOW
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local TOUGHEST = { filter = D.F_ANY, score = D.S_HPMAX }
local ELITE_TOUGHEST = { filter = D.F_ELITE, score = D.S_HPMAX }
local BRANDED = { filter = D.F_MARK, score = D.S_NEAREST, param = BRAND_M }
-- A demon hunts a branded enemy first, then the nearest; the Succubus
-- and the Felhunter seek their quarry before either.
local DEMON_SEL = { BRANDED, NEAREST }

-- Abilities: the kit and the parts of the ultimates.
local SHADOW_BOLT, DEATH_COIL, EXHAUSTION, EXH_PULSE = 8001, 8002, 8003, 8004
local ULT_DOOM, ULT_INFERNO, ULT_HELLFIRE = 8005, 8006, 8007
-- Abilities of tree nodes.
local SUMMON_DG, DG_BOLT, INF_METEOR, INF_IMMOLATION, INF_SLAM = 8010, 8011, 8012, 8013, 8014
local HF_PULSE, HF_IMMO = 8015, 8016
-- Affliction.
local CORRUPTION, AGONY, SIPHON, DRAIN, WRACK, SEED, SEED_BURST, ELEM_CURSE = 8020, 8021, 8022, 8023, 8024,
  8025, 8026, 8027
-- Demonology: each demon's call, then its attacks.
local CALL_IMP, IMP_FIREBOLT, CALL_VOID, VW_TORMENT, VW_HIT = 8040, 8041, 8042, 8043, 8044
local CALL_SUCC, SU_LASH, CALL_FELH, FH_LOCK, FH_BITE = 8045, 8046, 8047, 8048, 8049
local CALL_FELGUARD, FG_CLEAVE, FG_INTERCEPT = 8050, 8051, 8052
local SEARING, WILD_IMPS, HAND_BURST, WILD_FIREBOLT, IMP_THORNS = 8053, 8054, 8055, 8056, 8057
-- Destruction.
local IMMOLATE, CONFLAG, SHADOWBURN, SOUL_FIRE, RAIN_PULSE = 8070, 8071, 8072, 8073, 8075
local HAVOC, RECKLESS, DAZE, PYRO_STUN, INCINERATE = 8076, 8077, 8078, 8079, 8080
-- Statuses, buffs, counters.
local CORRUPTION_DOT, AGONY_DOT, SIPHON_DOT, WRACK_DOT, SEED_ST = 8401, 8402, 8403, 8404, 8405
local ELEM_ST, DOOM_ST, EXH_MARK, BRAND, IMMOLATE_DOT = 8406, 8407, 8408, 8409, 8410
local SB_MARK, HAVOC_ST, RECKLESS_ST, VULN = 8411, 8412, 8413, 8414
local HF_BUFF, SF_SHADOW, SF_FIRE = 8451, 8452, 8453
local SHARDS = 8501
-- Wards: the cursed ground, the rain around the tower, the Demon slot's
-- demons and Sacrifice, the Curse slot's two curses and the Bane slot's
-- two banes.
local W_EXHAUST, W_RAIN = 8601, 8602
local W_IMP, W_VOID, W_SUCC, W_FELH, W_FELGUARD, W_SACRIFICE = 8603, 8604, 8605, 8606, 8607, 8608
local W_ELEMENTS, W_RECKLESS, W_AGONY, W_HAVOC = 8609, 8610, 8611, 8612
-- Pets: the five demons, the Wild Imps, the Infernal and the Doomguard.
local P_IMP, P_VOID, P_SUCC, P_FELH, P_FELGUARD = 8701, 8702, 8703, 8704, 8705
local P_WILD, P_INFERNAL, P_DOOMGUARD = 8706, 8707, 8708
-- Content kinds, one look each: the tower, the ground and the rain, the
-- slots' wards (hidden), then the pets.
local K_TOWER, K_EXHAUST, K_RAIN = 8801, 8802, 8803
local K_IMP_SLOT, K_VOID_SLOT, K_SUCC_SLOT, K_FELH_SLOT, K_FELGUARD_SLOT = 8810, 8811, 8812, 8813, 8814
local K_SACRIFICE, K_ELEMENTS, K_RECKLESS, K_AGONY, K_HAVOC = 8815, 8816, 8817, 8818, 8819
local K_IMP, K_VOID, K_SUCC, K_FELH, K_FELGUARD = 8820, 8821, 8822, 8823, 8824
local K_WILD, K_INFERNAL, K_DOOMGUARD = 8825, 8826, 8827
-- The Demon slot, the Curse slot, the Bane slot and the rain's slot.
local DEMON, CURSE, BANE, RAIN_SLOT = D.EARTH, D.FIRE_ELEM, D.WATER, D.AIR

-- Cards, by spell id.
local C_CORRUPTION, C_DRAIN, C_IMP, C_SEARING, C_IMMOLATE = 172, 1120, 688, 5676, 348
local C_CONFLAG, C_SACRIFICE = 1293817, 18788

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE = 2, 3
local AFFLICTION, DEMONOLOGY, DESTRUCTION = 1, 2, 3

-- A demon's slot ward: its call brings the demon back 10 s after it
-- falls.
local function demonWard(id, kind, call)
  return { id = id, kind = kind, hpBp = 1000, elem = DEMON, abilities = { call } }
end
local function callDemon(id, pet)
  return { id = id, act = D.ACT_SUMMON, cd = 200, refill = 1, school = D.SHADOW, tags = DEMON_T + CALL_T, pet = pet,
    count = 1, petCap = 1 }
end

Content.warlock = {
  rules = Content.roster.rules,
  unit = 90,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Cloth Armor; the health that places the class on the roster.
    hp = 1680, armor = 20,
    -- Shadow Bolt, the base attack, reaches 60: it kills on the approach.
    abilities = { SHADOW_BOLT, DEATH_COIL },
    -- Rain of Fire falls around the tower from the start, every family's
    -- ring clear.
    totems = { W_RAIN },
    -- The placeable and the ultimates come from the tree.
    placeable = EXHAUSTION,
    spellSlots = 3,
    -- A tenth of a soul shard on every death.
    triggers = { { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = SHARDS, b = 1 } },
  },
  abilities = {
    -- The kit: Shadow Bolt, Death Coil, Exhaustion and the ultimates.
    { id = SHADOW_BOLT, act = D.ACT_STRIKE, cd = 30, range = 60, school = D.SHADOW, tags = SPELL + FOCUS + DESTRO,
      power = 10000, sel = { NEAREST } },
    -- The horror breaks the cast; the tower drinks what it deals.
    { id = DEATH_COIL, act = D.ACT_INTERRUPT, cd = 400, range = 60, school = D.SHADOW, tags = SPELL, power = 9000,
      stunTicks = 60, leechBp = 10000 },
    { id = EXHAUSTION, act = D.ACT_PLACE, cd = 1200, range = 80, school = D.SHADOW, tags = PLACE, ward = W_EXHAUST },
    -- The cursed ground slows every enemy inside and marks it, so that a
    -- death inside gives a shard.
    { id = EXH_PULSE, act = D.ACT_AREA, cd = 10, radius = 20, school = D.SHADOW, tags = PLACE, slowBp = 5000,
      slowTicks = 12, status = EXH_MARK },
    -- Bane of Doom: every enemy is Doomed, at Corruption's rank.
    { id = ULT_DOOM, act = D.ACT_FIELD, cd = 1, school = D.SHADOW, tags = SPELL + ULT + DOOM_T, status = DOOM_ST,
      rankOf = CORRUPTION },
    -- Inferno: the Infernal rises while the field still holds enemies,
    -- then its meteor strikes, at Shadow Bolt's rank.
    { id = ULT_INFERNO, act = D.ACT_SUMMON, cd = 1, school = D.FIRE, tags = SPELL + ULT + INF_T, pet = P_INFERNAL,
      count = 1, petCap = 1 },
    -- Hellfire: 10 s of burning, for a tenth of the tower's health.
    { id = ULT_HELLFIRE, act = D.ACT_BUFF, cd = 1, school = D.FIRE, tags = SPELL + ULT + HF_T, buff = HF_BUFF,
      hpCostBp = 1000, hpCostOf = 1 },
    -- The Doomguard and the Infernal: never struck, and struck while
    -- they slam, respectively.
    { id = SUMMON_DG, act = D.ACT_SUMMON, passive = 1, cd = 1, school = D.SHADOW, tags = ULT + DOOM_T,
      pet = P_DOOMGUARD, count = 1, petCap = 1 },
    { id = DG_BOLT, act = D.ACT_STRIKE, cd = 30, range = 50, school = D.SHADOW, tags = PET + ULT + DOOM_T,
      power = 8000, rankOf = CORRUPTION, sel = { NEAREST } },
    { id = INF_METEOR, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.FIRE, tags = SPELL + ULT + INF_T,
      power = 20000, stunTicks = 40, rankOf = SHADOW_BOLT },
    { id = INF_IMMOLATION, act = D.ACT_AREA, cd = 20, radius = 15, school = D.FIRE, tags = PET + ULT + INF_T,
      power = 4000, rankOf = SHADOW_BOLT },
    { id = INF_SLAM, act = D.ACT_STRIKE, cd = 30, range = 6, school = D.FIRE, tags = PET + ULT + INF_T,
      power = 12000, tauntTicks = 60, rankOf = SHADOW_BOLT, sel = { NEAREST } },
    -- Hellfire's burn every second while its buff is up, at 300% of
    -- Immolate's tick and its rank; Burning Hellfire's Immolate with it.
    { id = HF_PULSE, act = D.ACT_FIELD, cd = 20, school = D.FIRE, tags = SPELL + ULT + HF_T, power = 6000,
      rankOf = IMMOLATE, needBuff = HF_BUFF },
    { id = HF_IMMO, act = D.ACT_FIELD, cd = 20, school = D.FIRE, tags = ULT + HF_T, status = IMMOLATE_DOT,
      rankOf = IMMOLATE, needBuff = HF_BUFF },

    -- Affliction. The damage-over-time spells seek an enemy that does not
    -- have theirs yet, and wait while every enemy in range has it.
    -- Corruption takes the farthest, so that it kills on the approach.
    { id = CORRUPTION, act = D.ACT_STRIKE, cd = 30, range = 60, school = D.SHADOW, tags = SPELL + CORR_T,
      status = CORRUPTION_DOT, sel = { { filter = D.F_LACKS, score = D.S_FARTHEST, param = CORRUPTION_DOT } } },
    -- The healthiest enemy that lacks it, so elites first.
    { id = AGONY, act = D.ACT_STRIKE, cd = 60, range = 60, school = D.SHADOW, tags = SPELL, status = AGONY_DOT,
      sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = AGONY_DOT } } },
    { id = SIPHON, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.SHADOW, tags = SPELL, status = SIPHON_DOT,
      sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = SIPHON_DOT } } },
    -- The weakest enemy within 50; three times as hard under 20% health.
    { id = DRAIN, act = D.ACT_STRIKE, cd = 20, range = 50, school = D.SHADOW, tags = SPELL + FOCUS + DRAIN_T,
      power = 3000, vsMark = LOW, vsBp = 20000, sel = { { filter = D.F_ANY, score = D.S_HPMIN } } },
    -- The enemy with the most of the tower's damage-over-time effects.
    { id = WRACK, act = D.ACT_STRIKE, cd = 240, range = 60, school = D.SHADOW, tags = SPELL, status = WRACK_DOT,
      sel = { { filter = D.F_MARK, score = D.S_MARKS, param = DOT }, NEAREST } },
    -- The seed bursts when its fuse runs out or its host dies.
    { id = SEED, act = D.ACT_STRIKE, cd = 200, range = 60, school = D.SHADOW, tags = SPELL, status = SEED_ST,
      ctr = SHARDS, cost = 10, sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = SEED_ST } } },
    { id = SEED_BURST, act = D.ACT_AREA, passive = 1, cd = 1, radius = 15, origin = D.ORIGIN_TARGET,
      school = D.SHADOW, tags = SPELL, power = 12000, status = CORRUPTION_DOT },
    { id = ELEM_CURSE, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.SHADOW, status = ELEM_ST,
      sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = ELEM_ST } } },

    -- Demonology. Each demon prefers a branded enemy; its hits on one
    -- spend a charge of the brand for 60% more of the class unit.
    callDemon(CALL_IMP, P_IMP),
    { id = IMP_FIREBOLT, act = D.ACT_STRIKE, cd = 20, range = 30, school = D.FIRE, tags = PET + FIREBOLT_T,
      power = 4000, vsMark = BRAND_M, vsBp = 15000, sel = { BRANDED, NEAREST } },
    callDemon(CALL_VOID, P_VOID),
    -- Torment: up to 12 enemies within 20 of the Voidwalker turn on it.
    { id = VW_TORMENT, act = D.ACT_AREA, cd = 300, radius = 20, cap = 12, school = D.SHADOW, tags = PET,
      tauntTicks = 100 },
    { id = VW_HIT, act = D.ACT_STRIKE, cd = 30, range = 6, school = D.SHADOW, tags = PET, power = 3000,
      vsMark = BRAND_M, vsBp = 20000, sel = { BRANDED, NEAREST } },
    callDemon(CALL_SUCC, P_SUCC),
    { id = SU_LASH, act = D.ACT_STRIKE, cd = 30, range = 8, school = D.SHADOW, tags = PET, power = 7000,
      tauntTicks = 60, vsMark = BRAND_M, vsBp = 8600, sel = { BRANDED, NEAREST } },
    callDemon(CALL_FELH, P_FELH),
    -- Spell Lock reaches the casters from where the Felhunter hunts them.
    { id = FH_LOCK, act = D.ACT_INTERRUPT, cd = 240, range = 40, lockTicks = 60, school = D.SHADOW, tags = PET },
    { id = FH_BITE, act = D.ACT_STRIKE, cd = 30, range = 6, school = D.SHADOW, tags = PET, power = 4000,
      tauntTicks = 60, vsMark = BRAND_M, vsBp = 15000, sel = { BRANDED, NEAREST } },
    callDemon(CALL_FELGUARD, P_FELGUARD),
    -- Cleave: its target and the nearest other enemy within 8.
    { id = FG_CLEAVE, act = D.ACT_STRIKE, cd = 30, range = 6, school = D.PHYSICAL, tags = PET, power = 6000,
      splash = 8, splashBp = 10000, cap = 1, tauntTicks = 60, vsMark = BRAND_M, vsBp = 10000,
      sel = { BRANDED, NEAREST } },
    { id = FG_INTERCEPT, act = D.ACT_STRIKE, cd = 200, range = 50, school = D.PHYSICAL, tags = PET, power = 3000,
      stunTicks = 60, sel = { NEAREST } },
    { id = SEARING, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.FIRE, tags = SPELL + DESTRO, power = 4000,
      sel = { NEAREST } },
    -- Hand of Gul'dan: up to 3 shards, a Wild Imp each, and a burst at the
    -- nearest enemy.
    { id = WILD_IMPS, act = D.ACT_SUMMON, cd = 200, school = D.SHADOW, tags = SPELL + DEMON_T, pet = P_WILD, count = 1,
      petCap = 9, ctr = SHARDS, cost = 10, costMax = 30, costStep = 10, perUnit = 1 },
    { id = HAND_BURST, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.SHADOW, tags = SPELL,
      power = 8000, splash = 12, splashBp = 10000, sel = { NEAREST } },
    { id = WILD_FIREBOLT, act = D.ACT_STRIKE, cd = 20, range = 40, school = D.FIRE, tags = PET, power = 1500,
      vsMark = BRAND_M, vsBp = 40000, sel = { BRANDED, NEAREST } },
    -- Improved Imp's Fire Shield: on the Imp's ward, so it burns back only
    -- while the Imp holds the slot.
    { id = IMP_THORNS, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, power = 1600,
      sel = { NEAREST } },

    -- Destruction. Immolate takes the farthest enemy not yet burning, so
    -- that it lands on the approach, else the nearest.
    { id = IMMOLATE, act = D.ACT_STRIKE, cd = 50, range = 60, school = D.FIRE, tags = SPELL + IMMO_T + DESTRO,
      power = 6000, status = IMMOLATE_DOT,
      sel = { { filter = D.F_LACKS, score = D.S_FARTHEST, param = IMMOLATE_DOT }, NEAREST } },
    -- The burning enemy with the most health; the hit eats its Immolate.
    { id = CONFLAG, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.FIRE, tags = SPELL + CONFLAG_T + DESTRO,
      power = 24000, consume = IMMOLATE_DOT, sel = { { filter = D.F_MARK, score = D.S_HPMAX, param = IMMO } } },
    -- The healthiest enemy under 20% health; a kill, or a death within
    -- 8 s, gives the shard back.
    { id = SHADOWBURN, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.SHADOW, tags = SPELL + DESTRO + SB_T,
      power = 30000, ctr = SHARDS, cost = 10, status = SB_MARK, sel = { { filter = D.F_MARK, score = D.S_HPMAX,
      param = LOW } } },
    { id = SOUL_FIRE, act = D.ACT_STRIKE, cd = 300, range = 60, school = D.FIRE, tags = SPELL + DESTRO,
      power = 80000, ctr = SHARDS, cost = 10, sel = { ELITE_TOUGHEST, TOUGHEST } },
    -- Rain of Fire, the ring clear: each wave burns every enemy within 20
    -- of the tower, where the roster's bodies end.
    { id = RAIN_PULSE, act = D.ACT_AREA, cd = 20, radius = 20, school = D.FIRE, tags = SPELL + DESTRO, power = 5500 },
    -- The toughest enemy, elites first, until it dies; one at a time.
    { id = HAVOC, act = D.ACT_STRIKE, cd = 100, range = 60, school = D.SHADOW, status = HAVOC_ST,
      sel = { ELITE_TOUGHEST, TOUGHEST } },
    { id = RECKLESS, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.SHADOW, status = RECKLESS_ST,
      sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = RECKLESS_ST } } },
    { id = DAZE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, slowBp = 5000,
      slowTicks = 100, sel = { NEAREST } },
    { id = PYRO_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, stunTicks = 60,
      sel = { NEAREST } },
    { id = INCINERATE, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.FIRE, tags = SPELL + DESTRO,
      power = 8000, vsMark = IMMO, vsBp = 2500, sel = { NEAREST } },
  },
  statuses = {
    -- 4 ticks of 40% over 12 s.
    { id = CORRUPTION_DOT, period = 60, power = 4000, duration = 240, school = D.SHADOW, mark = DOT },
    -- Six ticks over 24 s that build up: one stack, then two, then three.
    { id = AGONY_DOT, period = 80, power = 1934, duration = 480, school = D.SHADOW, mark = DOT, stackCap = 3,
      growStacks = 1 },
    -- 10 ticks of 24% over 30 s; each heals the tower by three quarters of
    -- its damage.
    { id = SIPHON_DOT, period = 60, power = 2400, duration = 600, school = D.SHADOW, mark = DOT, leechBp = 7500 },
    -- The tower's damage-over-time effects deal 20% more to its carrier.
    { id = WRACK_DOT, period = 20, power = 5000, duration = 120, school = D.SHADOW, mark = DOT, takenBp = 2000,
      takenDot = D.TAKEN_TICKS },
    -- No damage: one tick at its end, the burst.
    { id = SEED_ST, period = 120, duration = 120, school = D.SHADOW },
    { id = ELEM_ST, duration = 600, school = D.SHADOW, takenBp = 1500 },
    -- Doom: one tick of 30 Corruption ticks, 5 s after the cast; never
    -- evicted.
    { id = DOOM_ST, period = 100, power = 120000, duration = 100, school = D.SHADOW, keep = 1 },
    -- Stood in the cursed ground within the last 12 ticks.
    { id = EXH_MARK, duration = 12, school = D.SHADOW },
    -- Demonic Brand: 3 demon hits for 10 s.
    { id = BRAND, duration = 200, school = D.FIRE, mark = BRAND_M, charges = 3 },
    -- 5 ticks of 20% over 15 s.
    { id = IMMOLATE_DOT, period = 60, power = 2000, duration = 300, school = D.FIRE, mark = DOT + IMMO },
    -- Hit by Shadowburn within the last 8 s.
    { id = SB_MARK, duration = 160, school = D.SHADOW },
    { id = HAVOC_ST, duration = 1000000, school = D.SHADOW, mark = HAVOC_M, unique = 1, keep = 1, takenBp = 2000 },
    { id = RECKLESS_ST, duration = 600, school = D.SHADOW, armorDown = 6700 },
    -- After a Shadow Bolt crit: +20% Shadow damage from hits for 12 s.
    { id = VULN, duration = 240, school = D.SHADOW, takenBp = 2000, takenSchool = D.SHADOW,
      takenDot = D.TAKEN_HITS },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    { id = HF_BUFF, duration = 200, ultimate = 1, tags = HF_T },
    { id = SF_SHADOW, duration = 400, mods = { { stat = D.M_DAMAGE, school = D.SHADOW, value = 1000 } } },
    { id = SF_FIRE, duration = 400, mods = { { stat = D.M_DAMAGE, school = D.FIRE, value = 1000 } } },
  }, Shared.buffs),
  counters = {
    -- Soul shards in tenths: 0 to 5 shards, kept for the whole run.
    { id = SHARDS, cap = 50 },
  },
  wards = {
    { id = W_EXHAUST, kind = K_EXHAUST, hpBp = 1000, life = 240, radius = 20, abilities = { EXH_PULSE } },
    -- Two waves a second apart, then the sky clears for 6 s: a rain every
    -- 7 s.
    { id = W_RAIN, kind = K_RAIN, hpBp = 1000, elem = RAIN_SLOT, life = 21, redrop = 119, radius = 20,
      abilities = { RAIN_PULSE } },
    demonWard(W_IMP, K_IMP_SLOT, CALL_IMP),
    demonWard(W_VOID, K_VOID_SLOT, CALL_VOID),
    demonWard(W_SUCC, K_SUCC_SLOT, CALL_SUCC),
    demonWard(W_FELH, K_FELH_SLOT, CALL_FELH),
    demonWard(W_FELGUARD, K_FELGUARD_SLOT, CALL_FELGUARD),
    -- Demonic Sacrifice holds the Demon slot with no demon.
    { id = W_SACRIFICE, kind = K_SACRIFICE, hpBp = 1000, elem = DEMON, mods = { { stat = D.M_DAMAGE, value = 1500 } } },
    { id = W_ELEMENTS, kind = K_ELEMENTS, hpBp = 1000, elem = CURSE, abilities = { ELEM_CURSE } },
    { id = W_RECKLESS, kind = K_RECKLESS, hpBp = 1000, elem = CURSE, abilities = { RECKLESS } },
    { id = W_AGONY, kind = K_AGONY, hpBp = 1000, elem = BANE, abilities = { AGONY } },
    { id = W_HAVOC, kind = K_HAVOC, hpBp = 1000, elem = BANE, abilities = { HAVOC } },
  },
  pets = {
    -- The Imp and the Wild Imps never taunt, so no enemy strikes them.
    { id = P_IMP, kind = K_IMP, hp = 200, speed = 150, reach = 25, leash = 40, abilities = { IMP_FIREBOLT },
      sel = DEMON_SEL },
    { id = P_VOID, kind = K_VOID, hp = 800, speed = 120, reach = 4, leash = 40, armorBp = 20000,
      abilities = { VW_TORMENT, VW_HIT }, sel = DEMON_SEL },
    -- The Succubus meets the enemies still walking in, and her lash turns
    -- them on her; the Felhunter hunts the casters.
    { id = P_SUCC, kind = K_SUCC, hp = 400, speed = 180, reach = 6, leash = 50, armorBp = 10000,
      abilities = { SU_LASH }, sel = { { filter = D.F_MARK, param = D.MARK_WALKING }, BRANDED, NEAREST } },
    { id = P_FELH, kind = K_FELH, hp = 500, speed = 180, reach = 4, leash = 50, armorBp = 10000,
      abilities = { FH_LOCK, FH_BITE }, sel = { { filter = D.F_MARK, param = D.MARK_CASTER }, BRANDED, NEAREST } },
    { id = P_FELGUARD, kind = K_FELGUARD, hp = 700, speed = 180, reach = 4, leash = 50, armorBp = 15000,
      abilities = { FG_CLEAVE, FG_INTERCEPT }, sel = DEMON_SEL },
    { id = P_WILD, kind = K_WILD, hp = 50, speed = 200, reach = 35, leash = 50, life = 120,
      abilities = { WILD_FIREBOLT }, sel = DEMON_SEL },
    { id = P_INFERNAL, kind = K_INFERNAL, hp = 1500, speed = 120, reach = 4, leash = 50, life = 600,
      armorBp = 20000, abilities = { INF_IMMOLATION, INF_SLAM } },
    { id = P_DOOMGUARD, kind = K_DOOMGUARD, hp = 1, speed = 150, reach = 40, leash = 50, life = 400,
      abilities = { DG_BOLT } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- Shadow Bolt is the tower's own attack and Rain of Fire its ring
    -- clear: the run owns their cards from the start, for their Rank cards.
    { id = 686, kind = S, kit = 1, icon = 136197, abilities = { SHADOW_BOLT } },
    { id = 5740, kind = S, kit = 1, icon = 136186, ward = W_RAIN },

    -- Affliction.
    { id = C_CORRUPTION, kind = S, family = AFFLICTION, starter = 1, icon = 136118, abilities = { CORRUPTION } },
    { id = 980, kind = S, family = AFFLICTION, icon = 136139, ward = W_AGONY },
    { id = 18265, kind = S, family = AFFLICTION, icon = 136188, abilities = { SIPHON } },
    { id = C_DRAIN, kind = S, family = AFFLICTION, rarity = UNCOMMON, icon = 136163, abilities = { DRAIN },
      triggers = { { on = D.ON_KILL, ability = DRAIN, effect = D.EFF_COUNTER, a = SHARDS, b = 10 } } },
    { id = 1316697, kind = S, family = AFFLICTION, rarity = RARE, icon = 136208, abilities = { WRACK } },
    { id = 27243, kind = S, family = AFFLICTION, rarity = UNCOMMON, icon = 136193, abilities = { SEED, SEED_BURST },
      triggers = {
        { on = D.ON_DOT, status = SEED_ST, effect = D.EFF_EXTRA, a = SEED_BURST, b = 1, c = 10000 },
        { on = D.ON_DEATH, status = SEED_ST, effect = D.EFF_EXTRA, a = SEED_BURST, b = 1, c = 10000 },
      } },
    -- Nothing in the Curse slot scales with rank.
    { id = 440892, kind = S, family = AFFLICTION, icon = 136130, ward = W_ELEMENTS, maxRank = 1 },
    { id = 427712, kind = T, family = AFFLICTION, rarity = RARE, icon = 136227,
      mods = { { stat = D.M_CRIT_MULT, tag = FOCUS, value = 5000 } } },
    -- A Corruption tick may loose a free Shadow Bolt at its carrier.
    { id = 18094, kind = T, family = AFFLICTION, rarity = UNCOMMON, icon = 136223, needsCard = C_CORRUPTION,
      triggers = { { on = D.ON_DOT, status = CORRUPTION_DOT, chance = 400, effect = D.EFF_EXTRA, a = SHADOW_BOLT,
        b = 1, c = 10000 } } },
    -- +12% Drain Soul per damage-over-time effect on its target, up to 5.
    { id = 17804, kind = T, family = AFFLICTION, icon = 136169, needsCard = C_DRAIN,
      mods = { { stat = D.M_DAMAGE, tag = DRAIN_T, mark = DOT, each = 5, value = 1200 } } },
    -- A Corrupted enemy's death passes its Corruption, time left kept, to
    -- the nearest enemy within 25 without one.
    { id = 18218, kind = T, family = AFFLICTION, rarity = UNCOMMON, icon = 136127, needsCard = C_CORRUPTION,
      triggers = { { on = D.ON_DEATH, status = CORRUPTION_DOT, effect = D.EFF_SPREAD, a = CORRUPTION_DOT, b = 1,
        c = 25 } } },
    -- Tree-gated: Swift Corruption, Soul Harvest.
    { id = 17810, kind = T, family = AFFLICTION, rarity = RARE, icon = 136118, node = 2, needsCard = C_CORRUPTION,
      mods = { { stat = D.M_HASTE, tag = CORR_T, value = 5000 }, { stat = D.M_DAMAGE, tag = CORR_T, value = 1000 } } },
    { id = 437032, kind = T, family = AFFLICTION, rarity = RARE, icon = 132851, node = 3, needsCard = C_DRAIN,
      triggers = { { on = D.ON_KILL, ability = DRAIN, effect = D.EFF_COUNTER, a = SHARDS, b = 10 } } },

    -- Demonology. The Demon slot's cards share one top rank; Sacrifice,
    -- which nothing ranks, takes the demon's place.
    { id = C_IMP, kind = S, family = DEMONOLOGY, starter = 1, icon = 136218, ward = W_IMP },
    { id = 697, kind = S, family = DEMONOLOGY, icon = 136221, ward = W_VOID },
    { id = 712, kind = S, family = DEMONOLOGY, rarity = UNCOMMON, icon = 136220, ward = W_SUCC },
    { id = 691, kind = S, family = DEMONOLOGY, rarity = UNCOMMON, icon = 136217, ward = W_FELH },
    { id = C_SACRIFICE, kind = S, family = DEMONOLOGY, rarity = RARE, icon = 136184, ward = W_SACRIFICE, maxRank = 1,
      needs = CALL_T },
    { id = C_SEARING, kind = S, family = DEMONOLOGY, icon = 135827, abilities = { SEARING } },
    { id = 105174, kind = S, family = DEMONOLOGY, rarity = RARE, icon = 135826, abilities = { WILD_IMPS, HAND_BURST },
      triggers = { { on = D.ON_CAST, ability = WILD_IMPS, effect = D.EFF_EXTRA, a = HAND_BURST, b = 1, c = 10000 } } },
    -- Searing Pain brands what it hits.
    { id = 1293695, kind = T, family = DEMONOLOGY, rarity = UNCOMMON, icon = 135827, needsCard = C_SEARING,
      triggers = { { on = D.ON_HIT, ability = SEARING, effect = D.EFF_STATUS, a = BRAND } } },
    { id = 18769, kind = T, family = DEMONOLOGY, icon = 136206, needs = DEMON_T,
      mods = { { stat = D.M_DAMAGE, tag = PET, value = 2000 } } },
    { id = 23785, kind = T, family = DEMONOLOGY, icon = 136203, needs = DEMON_T,
      mods = { { stat = D.M_DAMAGE, value = 1000 } } },
    -- Retaliation: Fire Shield burns melee attackers while the Imp holds
    -- the slot.
    { id = 18694, kind = T, family = DEMONOLOGY, icon = 136218, needsCard = C_IMP, onWard = W_IMP,
      abilities = { IMP_THORNS },
      mods = { { stat = D.M_DAMAGE, tag = FIREBOLT_T, value = 3000 } },
      triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_EXTRA, a = IMP_THORNS, b = 1, c = 10000 } } },
    -- Tree-gated: Summon Felguard, Demonic Knowledge.
    { id = 427733, kind = S, family = DEMONOLOGY, rarity = RARE, icon = 136216, node = 7, ward = W_FELGUARD },
    { id = 412732, kind = T, family = DEMONOLOGY, rarity = UNCOMMON, icon = 136165, node = 9,
      excludes = { C_SACRIFICE }, mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 1500 } } },

    -- Destruction.
    { id = C_IMMOLATE, kind = S, family = DESTRUCTION, starter = 1, icon = 135817, abilities = { IMMOLATE } },
    { id = C_CONFLAG, kind = S, family = DESTRUCTION, rarity = UNCOMMON, icon = 135807, needsCard = C_IMMOLATE,
      abilities = { CONFLAG } },
    { id = 17877, kind = S, family = DESTRUCTION, rarity = UNCOMMON, icon = 136191, abilities = { SHADOWBURN },
      triggers = {
        { on = D.ON_KILL, ability = SHADOWBURN, effect = D.EFF_COUNTER, a = SHARDS, b = 10 },
        { on = D.ON_DEATH, status = SB_MARK, effect = D.EFF_COUNTER, a = SHARDS, b = 10 },
      } },
    { id = 6353, kind = S, family = DESTRUCTION, rarity = RARE, icon = 135808, abilities = { SOUL_FIRE } },
    -- Nothing in Bane of Havoc scales with rank.
    { id = 1225228, kind = S, family = DESTRUCTION, rarity = RARE, icon = 136137, ward = W_HAVOC, maxRank = 1 },
    { id = 704, kind = S, family = DESTRUCTION, icon = 136225, ward = W_RECKLESS, maxRank = 1 },
    { id = 17959, kind = T, family = DESTRUCTION, rarity = RARE, icon = 136207,
      mods = { { stat = D.M_CRIT_MULT, tag = DESTRO, value = 5000 } } },
    -- +20% Immolate, hit and burn; each Immolate hit slows its target.
    { id = 18119, kind = T, family = DESTRUCTION, icon = 135805, needsCard = C_IMMOLATE, abilities = { DAZE },
      mods = { { stat = D.M_DAMAGE, tag = IMMO_T, value = 2000 } },
      triggers = { { on = D.ON_HIT, ability = IMMOLATE, effect = D.EFF_EXTRA, a = DAZE, b = 1, c = 10000 } } },
    { id = 17793, kind = T, family = DESTRUCTION, rarity = UNCOMMON, icon = 136197,
      triggers = { { on = D.ON_CRIT, ability = SHADOW_BOLT, effect = D.EFF_STATUS, a = VULN } } },
    -- Every Soul Fire hit and a quarter of Rain of Fire's stun for 3 s.
    { id = 18073, kind = T, family = DESTRUCTION, rarity = UNCOMMON, icon = 135830, abilities = { PYRO_STUN },
      triggers = {
        { on = D.ON_HIT, ability = SOUL_FIRE, effect = D.EFF_EXTRA, a = PYRO_STUN, b = 1, c = 10000 },
        { on = D.ON_HIT, ability = RAIN_PULSE, chance = 2500, effect = D.EFF_EXTRA, a = PYRO_STUN, b = 1, c = 10000 },
      } },
    -- Tree-gated: Incinerate, Shadow and Flame (Conflagrate puts a fresh
    -- Immolate back; Shadowburn's mark lasts ten times as long, so its
    -- shard comes back whenever its target dies).
    { id = 412758, kind = S, family = DESTRUCTION, rarity = RARE, icon = 135789, node = 12, abilities = { INCINERATE } },
    { id = 426316, kind = T, family = DESTRUCTION, rarity = RARE, icon = 135823, node = 13, needsCard = C_CONFLAG,
      mods = { { stat = D.M_DURATION, tag = SB_T, value = 90000 } },
      triggers = {
        { on = D.ON_HIT, ability = CONFLAG, effect = D.EFF_STATUS, a = IMMOLATE_DOT, b = IMMOLATE },
        { on = D.ON_CAST, ability = CONFLAG, effect = D.EFF_BUFF, a = SF_SHADOW },
        { on = D.ON_CAST, ability = SHADOWBURN, effect = D.EFF_BUFF, a = SF_FIRE },
      } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Exhaustion after any ultimate.
  -- Nodes 2, 3, 7, 9, 12 and 13 open their cards for the draft.
  tree = {
    { id = 1, branch = AFFLICTION, cost = 1, icon = 136122, ultimate = ULT_DOOM },
    { id = 2, branch = AFFLICTION, cost = 2, icon = 136118, after = { 1 } },
    { id = 3, branch = AFFLICTION, cost = 2, icon = 132851, after = { 2 } },
    -- Malevolence: +5% crit chance for Shadow spells and +40% tower health.
    -- The health keeps the tower standing at +7, where Mortal Wound cuts the
    -- leech it lives on: the main build first buys this node there, and the
    -- crit alone left it near 0.
    { id = 4, branch = AFFLICTION, cost = 3, icon = 136158, after = { 3 },
      mods = { { stat = D.M_CRIT, tag = SPELL, school = D.SHADOW, value = 500 }, { stat = D.M_MAX_HP, value = 4000 } } },
    -- Doomguard: the first enemy to die while Doomed calls it.
    { id = 5, branch = AFFLICTION, cost = 3, icon = 136122, after = { 4 }, abilities = { SUMMON_DG },
      triggers = { { on = D.ON_DEATH, status = DOOM_ST, icd = 200, effect = D.EFF_EXTRA, a = SUMMON_DG, b = 1,
        c = 10000 } } },
    -- Inferno: the meteor falls as the Infernal rises.
    { id = 6, branch = DEMONOLOGY, cost = 1, icon = 136219, ultimate = ULT_INFERNO, abilities = { INF_METEOR },
      triggers = { { on = D.ON_CAST, ability = ULT_INFERNO, effect = D.EFF_EXTRA, a = INF_METEOR, b = 1,
        c = 10000 } } },
    { id = 7, branch = DEMONOLOGY, cost = 2, icon = 136216, after = { 6 } },
    -- Fel Domination: a fallen demon returns after 3 s instead of 10 s.
    { id = 8, branch = DEMONOLOGY, cost = 2, icon = 136082, after = { 7 },
      mods = { { stat = D.M_HASTE, tag = CALL_T, value = 23334 } } },
    { id = 9, branch = DEMONOLOGY, cost = 3, icon = 136165, after = { 8 } },
    -- Greater Infernal: 45 s instead of 30 s, Immolation within 20.
    { id = 10, branch = DEMONOLOGY, cost = 3, icon = 136219, after = { 9 },
      mods = { { stat = D.M_LIFE, tag = INF_T, value = 5000 }, { stat = D.M_RADIUS, tag = INF_T, value = 3334 } } },
    -- Hellfire: the burn belongs to the node.
    { id = 11, branch = DESTRUCTION, cost = 1, icon = 135818, ultimate = ULT_HELLFIRE, abilities = { HF_PULSE } },
    { id = 12, branch = DESTRUCTION, cost = 2, icon = 135789, after = { 11 } },
    { id = 13, branch = DESTRUCTION, cost = 2, icon = 135823, after = { 12 } },
    -- Fire and Brimstone: +25% Conflagrate crit chance.
    { id = 14, branch = DESTRUCTION, cost = 3, icon = 135821, after = { 13 },
      mods = { { stat = D.M_CRIT, tag = CONFLAG_T, value = 2500 } } },
    -- Burning Hellfire: Hellfire also Immolates every enemy it burns.
    { id = 15, branch = DESTRUCTION, cost = 3, icon = 135818, after = { 14 }, abilities = { HF_IMMO } },
    -- Exhaustion: a death in the cursed ground gives a shard.
    { id = 16, cost = 2, icon = 136162, placeable = 1, after = { 1, 6, 11 },
      triggers = { { on = D.ON_DEATH, status = EXH_MARK, effect = D.EFF_COUNTER, a = SHARDS, b = 10 } } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.WARLOCK = Content.warlock

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. The slots' wards are states, not tokens on the board. Area
-- flashes are keyed by ability id.
Content.addVisuals("WARLOCK", {
  [K_TOWER] = { r = 140, g = 70, b = 200, size = 8 },
  [K_EXHAUST] = { r = 110, g = 60, b = 140, size = 20, ground = true },
  [K_RAIN] = { r = 255, g = 110, b = 30, size = 20, ground = true },
  [K_IMP_SLOT] = { r = 255, g = 120, b = 40, size = 2, hidden = true },
  [K_VOID_SLOT] = { r = 120, g = 90, b = 220, size = 2, hidden = true },
  [K_SUCC_SLOT] = { r = 220, g = 80, b = 160, size = 2, hidden = true },
  [K_FELH_SLOT] = { r = 120, g = 170, b = 90, size = 2, hidden = true },
  [K_FELGUARD_SLOT] = { r = 90, g = 200, b = 60, size = 2, hidden = true },
  [K_SACRIFICE] = { r = 160, g = 40, b = 60, size = 2, hidden = true },
  [K_ELEMENTS] = { r = 150, g = 120, b = 220, size = 2, hidden = true },
  [K_RECKLESS] = { r = 200, g = 60, b = 60, size = 2, hidden = true },
  [K_AGONY] = { r = 130, g = 40, b = 150, size = 2, hidden = true },
  [K_HAVOC] = { r = 180, g = 50, b = 110, size = 2, hidden = true },
  [K_IMP] = { r = 255, g = 140, b = 50, size = 2 },
  [K_VOID] = { r = 110, g = 80, b = 210, size = 4 },
  [K_SUCC] = { r = 220, g = 90, b = 170, size = 3 },
  [K_FELH] = { r = 130, g = 170, b = 100, size = 3 },
  [K_FELGUARD] = { r = 90, g = 190, b = 70, size = 4 },
  [K_WILD] = { r = 255, g = 170, b = 60, size = 2 },
  [K_INFERNAL] = { r = 120, g = 220, b = 60, size = 5 },
  [K_DOOMGUARD] = { r = 200, g = 40, b = 40, size = 4 },
}, {
  [EXH_PULSE] = { r = 120, g = 70, b = 150 },
  [ULT_DOOM] = { r = 120, g = 30, b = 140 },
  [INF_METEOR] = { r = 140, g = 230, b = 60 },
  [INF_IMMOLATION] = { r = 150, g = 220, b = 70 },
  [HF_PULSE] = { r = 255, g = 120, b = 30 },
  [HF_IMMO] = { r = 255, g = 150, b = 50 },
  [SEED_BURST] = { r = 150, g = 60, b = 170 },
  [VW_TORMENT] = { r = 110, g = 80, b = 210 },
  [RAIN_PULSE] = { r = 255, g = 110, b = 30 },
  [FG_CLEAVE] = { r = 110, g = 200, b = 70 },
  [HAND_BURST] = { r = 160, g = 90, b = 200 },
})
