local addonName, ns = ...

-- The Hunter: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its rules and waves (Content/Roster.lua), every
-- enemy of which ends in contact with the tower. Distances are in arena
-- units, times in ticks (20 per second), powers in basis points of the
-- class unit (36, one rank-1 Auto Shot). Card ids are spell ids and icons
-- are file ids; card names and faces live in the locale table under
-- CARD_<id> and CARD_<id>_FACE, outside the hashed content. Ids come from
-- block 3 (3001-3999, docs/classes.md): abilities 3001-3399, statuses
-- 3400-3449, buffs 3450-3499, counters 3500-3549, wards 3600-3699, pets
-- 3700-3799, kinds 3800-3999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local MELEE, ULT, PET, PLACE = D.TAG_MELEE, D.TAG_ULT, D.TAG_PET, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: the tower's ranged attacks (Auto
-- Shot and the shots); the shots proper, which spend Rapid Killing and
-- Sniper Shot's charges; the traps; the fire traps and the frost traps
-- (Clever Traps); the hunting pet's own attacks (never a hawk's); the
-- abilities Barrage raises; the interrupt; the three ultimates' own, for
-- the nodes that raise them; Raptor Strike and Mongoose Bite, the strikes
-- Lacerating Strikes hears.
local RANGED, SHOT, TRAP, FIRETRAP = 4096, 8192, 16384, 32768
local FROSTTRAP, BEAST, BARR, SCATTER_T = 65536, 131072, 262144, 524288
local WRATH_T, RF_T, WILD_T, BITE_T = 1048576, 2097152, 4194304, 8388608
-- Class-local mark: Hunter's Mark.
local HUNT = 1
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local TOUGHEST = { filter = D.F_ANY, score = D.S_HPMAX }
local FARTHEST = { filter = D.F_ANY, score = D.S_FARTHEST }
local DENSEST = { filter = D.F_ANY, score = D.S_DENSE }
-- The marked enemy, for the shots that aim at it first.
local MARKED = { filter = D.F_MARK, score = D.S_HPMAX, param = HUNT }
-- An enemy that is not stunned: Auto Shot spares a Scatter Shot or a
-- Freezing Trap while another enemy is in reach.
local FREE = { filter = D.F_NOMARK, score = D.S_NEAREST, param = D.MARK_STUNNED }
-- The traps' targets: an enemy that stands (at the wall, mostly), the
-- trap under it; a walking enemy, the trap thrown ahead of it.
local STANDING = { filter = D.F_NOMARK, score = D.S_NEAREST, param = D.MARK_WALKING }
local WALKER = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_WALKING }
local TOUGH_WALKER = { filter = D.F_MARK, score = D.S_HPMAX, param = D.MARK_WALKING }
local CASTING = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING }
-- Where a pet goes. An enemy still walking in comes before one that already
-- stands at the tower, so a pet meets the wave out in the arena: the wolf
-- takes those, a drafted beast the casters first (the roster's spear
-- throwers, oracles, banshees and summoners), a hawk the marked enemy first.
local GUARDING = { WALKER, NEAREST }
local HUNTING = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTER }, WALKER, NEAREST }
-- The hawk's dive takes this order too, and reaches as far as an ability
-- may (99, one short of the spawn ring).
local HAWKING = { { filter = D.F_MARK, score = D.S_NEAREST, param = HUNT }, WALKER, NEAREST }

-- Abilities: the kit and the parts of the ultimates.
local AUTO_SHOT, SCATTER, FROST_TRAP, FROST_SLICK = 3001, 3002, 3003, 3004
local ULT_WRATH, ULT_RF, ULT_WILD, WRATH_HAWKS, WRATH_TALON = 3005, 3006, 3007, 3008, 3009
-- Abilities of tree nodes.
local FROST_ROOT = 3010
-- The pet slot's beasts: each one's refilling call, then its pet's attacks.
local CALL_WOLF, WOLF_BITE = 3020, 3021
local CALL_BOAR, BOAR_GORE, BOAR_CHARGE = 3022, 3023, 3024
local CALL_GORILLA, GORILLA_SMASH, GORILLA_STOMP = 3025, 3026, 3027
local CALL_SERPENT, SERPENT_BREATH = 3028, 3029
local CALL_HOUND, HOUND_BITE, LAVA_BREATH = 3030, 3031, 3032
-- The pet's training.
local PET_BITE, PET_CLAW, PET_GROWL = 3035, 3036, 3037
-- Beast Mastery.
local SUMMON_HAWK, HAWK_DIVE, HAWK_TALON, KILL_COMMAND, INTIMIDATION, INTIM_BITE = 3040, 3041, 3042, 3043, 3044, 3045
-- Marksmanship.
local AIMED, MULTI, ARCANE, HUNTERS_MARK, SNIPER, VOLLEY, VOLLEY_PULSE = 3050, 3051, 3052, 3053, 3054, 3055, 3056
local SERPENT_STING, CONCUSSIVE = 3057, 3058
-- Survival.
local EXPLOSIVE, EXPLO_BURST, IMMOLATION, IMMO_HIT, FREEZING, FREEZE = 3060, 3061, 3062, 3063, 3064, 3065
local RAPTOR, MONGOOSE, LACERATE, STRIDER, ENTRAP_ROOT = 3066, 3067, 3068, 3069, 3070
-- Statuses, buffs, counters.
local MARK, SERPENT_DOT, EXPLO_BURN, IMMO_DOT, LACERATE_DOT, LACERATING, LAVA_BURN = 3400, 3401, 3402, 3403, 3404,
  3405, 3406
local WILD_BURN = 3407
local WRATH_BUFF, RF_BUFF, TRUESHOT_BUFF, KC_BUFF, FRENZY_BUFF, SNIPER_BUFF, RK_BUFF = 3450, 3451, 3452, 3453, 3454,
  3455, 3456
local MONGOOSE_C = 3500
-- Wards: the pet slot's beasts and Lone Wolf, the Aspect slot's two
-- Aspects, the frost trap, the three thrown traps and Volley's rain.
local W_WOLF, W_BOAR, W_GORILLA, W_SERPENT, W_HOUND, W_LONE_WOLF = 3601, 3602, 3603, 3604, 3605, 3606
local W_HAWK, W_MONKEY = 3607, 3608
local W_FROST, W_EXPLOSIVE, W_IMMOLATION, W_FREEZING, W_VOLLEY = 3609, 3610, 3611, 3612, 3613
-- Pets: the five beasts, the hawks and Bestial Wrath's hawks.
local P_WOLF, P_BOAR, P_GORILLA, P_SERPENT, P_HOUND, P_HAWK, P_WRATH_HAWK = 3701, 3702, 3703, 3704, 3705, 3706,
  3707
-- Content kinds, one look each: the tower, the traps and the rain, the
-- slots' wards (hidden), the beasts and the hawks.
local K_TOWER, K_FROST, K_EXPLOSIVE, K_IMMOLATION, K_FREEZING, K_VOLLEY = 3801, 3802, 3803, 3804, 3805, 3806
local K_WOLF_SLOT, K_BOAR_SLOT, K_GORILLA_SLOT, K_SERPENT_SLOT, K_HOUND_SLOT = 3810, 3811, 3812, 3813, 3814
local K_LONE_WOLF, K_HAWK_ASPECT, K_MONKEY_ASPECT = 3815, 3816, 3817
local K_WOLF, K_BOAR, K_GORILLA, K_SERPENT, K_HOUND, K_HAWK, K_WRATH_HAWK = 3820, 3821, 3822, 3823, 3824, 3825, 3826
-- The pet slot and the Aspect slot.
local BEASTS, ASPECT = D.EARTH, D.AIR

-- Cards, by spell id.
local C_AIMED, C_MULTI, C_SERPENT_STING = 19434, 2643, 1978
local C_RAPTOR, C_MONGOOSE = 2973, 1495

local S, T, ST = D.CARD_SPELL, D.CARD_TALENT, D.CARD_STAT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local BEAST_MASTERY, MARKSMANSHIP, SURVIVAL = 1, 2, 3

-- A beast's slot ward: its pet comes back 10 s after it falls. A new
-- beast starts at rank 1 and gains a rank every 3 waves it holds the slot.
local function beastWard(id, kind, call)
  return { id = id, kind = kind, hpBp = 1000, elem = BEASTS, rankReset = 1, growWaves = 3, tags = BEAST + PET,
    abilities = { call } }
end
local function callBeast(id, pet)
  return { id = id, act = D.ACT_SUMMON, cd = 200, refill = 1, school = D.NATURE, pet = pet, count = 1, petCap = 1 }
end
-- Pets go out as far as the enemies appear, and stay on the one they took
-- until it dies.
local ARENA = 100
local function beast(id, kind, hp, speed, armorBp, abilities, sel)
  return { id = id, kind = kind, hp = hp, speed = speed, reach = 3, leash = ARENA, stay = 1, armorBp = armorBp,
    abilities = abilities, sel = sel }
end

Content.hunter = {
  rules = Content.roster.rules,
  unit = 36,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Mail Armor, and the health to stand the swarm that every roster
    -- enemy brings to the wall, where every body costs at least 1 health
    -- a hit and a Skip heals nothing. The health is set by the balance
    -- gate (docs/classes.md).
    hp = 2700, armor = 40,
    -- The base attack first; Multi-Shot clears the wall for every family.
    abilities = { AUTO_SHOT, SCATTER, MULTI },
    -- The placeable and the ultimates come from the tree.
    placeable = FROST_TRAP,
    spellSlots = 5,
    -- The pet slot starts with the wolf.
    totems = { W_WOLF },
  },
  abilities = {
    -- The kit: Auto Shot, Scatter Shot, Multi-Shot, Frost Trap and the
    -- ultimates. Auto Shot waits while Aimed Shot or Sniper Shot casts.
    { id = AUTO_SHOT, act = D.ACT_STRIKE, cd = 12, range = 70, school = D.PHYSICAL, tags = RANGED, power = 9500,
      lane = 1, busy = 1, sel = { FREE, NEAREST } },
    -- Scatter Shot: the casting enemy within 70, which covers every cast
    -- the roster starts on its way in. Its disorient breaks on any damage
    -- after the shot.
    { id = SCATTER, act = D.ACT_INTERRUPT, cd = 240, range = 70, school = D.PHYSICAL, tags = SCATTER_T,
      power = 5000, stunTicks = 80, breakable = 1 },
    { id = FROST_TRAP, act = D.ACT_PLACE, cd = 900, range = 90, school = D.FROST, tags = PLACE + TRAP,
      ward = W_FROST },
    -- The ice slick: an enemy inside is slowed, one that leaves recovers.
    { id = FROST_SLICK, act = D.ACT_AREA, cd = 5, radius = 16, school = D.FROST, tags = FROSTTRAP, slowBp = 6000,
      slowTicks = 5 },
    -- Entrapment Frost: the slick also roots, once per trap.
    { id = FROST_ROOT, act = D.ACT_AREA, cd = 10000, radius = 16, school = D.FROST, tags = FROSTTRAP,
      rootTicks = 60 },
    { id = ULT_WRATH, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = ULT + WRATH_T, buff = WRATH_BUFF },
    -- Bestial Wrath's two extra hawks, a pet of their own so that Summon
    -- Hawk's cap never sends them off.
    { id = WRATH_HAWKS, act = D.ACT_SUMMON, passive = 1, cd = 1, school = D.NATURE, tags = ULT + WRATH_T,
      pet = P_WRATH_HAWK, count = 2, petCap = 4 },
    { id = WRATH_TALON, act = D.ACT_STRIKE, cd = 15, range = 6, school = D.PHYSICAL, tags = PET + ULT + WRATH_T,
      power = 2500, rankOf = SUMMON_HAWK, sel = { NEAREST } },
    { id = ULT_RF, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT + RF_T, buff = RF_BUFF },
    -- Wildfire Bomb: a bomb under every enemy, at Explosive Trap's rank.
    { id = ULT_WILD, act = D.ACT_FIELD, cd = 1, school = D.FIRE, tags = ULT + WILD_T, power = 55000,
      rankOf = EXPLOSIVE, status = WILD_BURN },

    -- The pet slot. Each beast's attacks carry the beast tag, which Kill
    -- Command, Frenzy and the training read. The wolf, the boar, the
    -- gorilla and the hound hold what they hit on themselves.
    callBeast(CALL_WOLF, P_WOLF),
    { id = WOLF_BITE, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = PET + BEAST,
      power = 3300, tauntTicks = 40, sel = { NEAREST } },
    callBeast(CALL_BOAR, P_BOAR),
    { id = BOAR_GORE, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = PET + BEAST,
      power = 5800, tauntTicks = 40, sel = { NEAREST } },
    -- Charge: from 30 away, a 1 s stun that also stops a cast.
    { id = BOAR_CHARGE, act = D.ACT_STRIKE, cd = 100, range = 30, school = D.PHYSICAL, tags = PET + BEAST,
      power = 2800, stunTicks = 20, sel = { CASTING, NEAREST } },
    callBeast(CALL_GORILLA, P_GORILLA),
    { id = GORILLA_SMASH, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = PET + BEAST,
      power = 4100, tauntTicks = 40, sel = { NEAREST } },
    -- Thunderstomp: around the gorilla.
    { id = GORILLA_STOMP, act = D.ACT_AREA, cd = 100, radius = 10, school = D.NATURE, tags = PET + BEAST,
      power = 7400 },
    callBeast(CALL_SERPENT, P_SERPENT),
    -- Lightning Breath: no hold, so the serpent is rarely struck.
    { id = SERPENT_BREATH, act = D.ACT_STRIKE, cd = 30, range = 30, school = D.NATURE, tags = PET + BEAST,
      power = 8200, sel = { NEAREST } },
    callBeast(CALL_HOUND, P_HOUND),
    { id = HOUND_BITE, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = PET + BEAST,
      power = 4100, tauntTicks = 40, sel = { NEAREST } },
    -- Lava Breath: two enemies burned, their casts slowed.
    { id = LAVA_BREATH, act = D.ACT_CHAIN, cd = 60, range = 15, school = D.FIRE, tags = PET + BEAST, power = 2800,
      jumps = 2, jumpRange = 15, status = LAVA_BURN, sel = { NEAREST } },
    -- Training, on the beast that holds the slot.
    { id = PET_BITE, act = D.ACT_STRIKE, cd = 200, range = 4, school = D.PHYSICAL, tags = PET + BEAST,
      power = 11000, sel = { NEAREST } },
    { id = PET_CLAW, act = D.ACT_STRIKE, cd = 30, range = 4, school = D.PHYSICAL, tags = PET + BEAST,
      power = 2800, sel = { NEAREST } },
    { id = PET_GROWL, act = D.ACT_AREA, cd = 100, radius = 12, school = D.PHYSICAL, tauntTicks = 100 },

    -- Beast Mastery. A hawk's dive hits its enemy as the hawk is summoned,
    -- and the hawk flies there to fight it.
    { id = SUMMON_HAWK, act = D.ACT_SUMMON, cd = 120, school = D.NATURE, pet = P_HAWK, count = 1, petCap = 1 },
    { id = HAWK_DIVE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.PHYSICAL, tags = PET,
      power = 10400, rankOf = SUMMON_HAWK, sel = HAWKING, pet = P_HAWK },
    { id = HAWK_TALON, act = D.ACT_STRIKE, cd = 15, range = 6, school = D.PHYSICAL, tags = PET, power = 2700,
      rankOf = SUMMON_HAWK, sel = { NEAREST } },
    { id = KILL_COMMAND, act = D.ACT_BUFF, cd = 120, school = D.PHYSICAL, buff = KC_BUFF },
    -- Intimidation: the pet's sure crit that stuns a caster within 40 of
    -- it, else the enemy it fights.
    { id = INTIMIDATION, act = D.ACT_INTERRUPT, cd = 400, range = 40, school = D.PHYSICAL, tags = PET,
      power = 4400, critBp = 10000, stunTicks = 60, orElse = INTIM_BITE },
    { id = INTIM_BITE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 4, school = D.PHYSICAL, tags = PET,
      power = 4400, critBp = 10000, stunTicks = 60, sel = { NEAREST } },

    -- Multi-Shot, the kit's: the nearest enemies within 70, the ones at
    -- the wall first, so it clears the wall and shoots the approach.
    { id = MULTI, act = D.ACT_AREA, cd = 120, radius = 70, cap = 3, school = D.PHYSICAL,
      tags = RANGED + SHOT + BARR, power = 13500 },

    -- Marksmanship. Aimed Shot casts 1.5 s.
    { id = AIMED, act = D.ACT_STRIKE, cd = 120, range = 70, school = D.PHYSICAL, tags = RANGED + SHOT + BARR,
      power = 84000, lane = 1, busy = 30, prio = 6, sel = { MARKED, TOUGHEST } },
    { id = ARCANE, act = D.ACT_STRIKE, cd = 100, range = 70, school = D.ARCANE, tags = RANGED + SHOT,
      power = 18000, pierceBp = 10000, sel = { MARKED, NEAREST } },
    { id = HUNTERS_MARK, act = D.ACT_STRIKE, cd = 20, range = 70, school = D.ARCANE, status = MARK,
      sel = { TOUGHEST } },
    -- Sniper Shot casts 2 s, at the enemy farthest within 99.
    { id = SNIPER, act = D.ACT_STRIKE, cd = 300, range = 99, school = D.PHYSICAL, tags = RANGED + SHOT,
      power = 90000, lane = 1, busy = 40, prio = 7, sel = { FARTHEST } },
    { id = VOLLEY, act = D.ACT_DROP, cd = 300, range = 70, school = D.ARCANE, ward = W_VOLLEY, sel = { DENSEST } },
    { id = VOLLEY_PULSE, act = D.ACT_AREA, cd = 20, delay = 20, radius = 12, school = D.ARCANE, tags = BARR,
      power = 5500 },
    -- One sting per enemy: the toughest one without it.
    { id = SERPENT_STING, act = D.ACT_STRIKE, cd = 80, range = 70, school = D.NATURE, tags = RANGED,
      status = SERPENT_DOT, sel = { { filter = D.F_LACKS, score = D.S_HPMAX, param = SERPENT_DOT } } },
    -- A daze with no damage, on the toughest enemy still walking in.
    { id = CONCUSSIVE, act = D.ACT_STRIKE, cd = 240, range = 70, school = D.PHYSICAL, tags = RANGED, slowBp = 5000,
      slowTicks = 80, sel = { TOUGH_WALKER } },

    -- Survival. Explosive Trap is thrown under the nearest enemy that
    -- stands, at the wall once the swarm reaches it, else where the
    -- nearest walking enemy will be in 1 s; Immolation Trap at the
    -- toughest enemy, ahead of it while it walks. A trap waits 20 s for an
    -- enemy within 4.
    { id = EXPLOSIVE, act = D.ACT_DROP, cd = 160, range = 70, lead = 20, school = D.FIRE,
      tags = TRAP + FIRETRAP, ward = W_EXPLOSIVE, sel = { STANDING, WALKER } },
    { id = EXPLO_BURST, act = D.ACT_AREA, cd = 10000, radius = 12, school = D.FIRE, tags = TRAP + FIRETRAP,
      power = 15000, status = EXPLO_BURN },
    { id = IMMOLATION, act = D.ACT_DROP, cd = 300, range = 70, lead = 20, school = D.FIRE,
      tags = TRAP + FIRETRAP, ward = W_IMMOLATION, sel = { TOUGHEST } },
    -- The burn's first tick lands as a hit, which Entrapment hears, then
    -- lays the other 14.
    { id = IMMO_HIT, act = D.ACT_AREA, cd = 10000, radius = 4, cap = 1, school = D.FIRE, tags = TRAP + FIRETRAP,
      power = 6667, status = IMMO_DOT },
    -- Under a caster, which it stops, else ahead of the toughest walker,
    -- else under the toughest enemy.
    { id = FREEZING, act = D.ACT_DROP, cd = 300, range = 70, lead = 20, school = D.FROST,
      tags = TRAP + FROSTTRAP, ward = W_FREEZING, sel = { CASTING, TOUGH_WALKER, TOUGHEST } },
    { id = FREEZE, act = D.ACT_AREA, cd = 10000, radius = 4, cap = 1, school = D.FROST, tags = TRAP + FROSTTRAP,
      stunTicks = 200, breakable = 1, freeze = 1 },
    { id = RAPTOR, act = D.ACT_STRIKE, cd = 100, range = 20, school = D.PHYSICAL, tags = MELEE + BITE_T,
      power = 29000, sel = { NEAREST } },
    -- Mongoose Bite spends a charge a dodge gave.
    { id = MONGOOSE, act = D.ACT_STRIKE, cd = 20, range = 20, school = D.PHYSICAL, tags = MELEE + BITE_T,
      power = 40000, ctr = MONGOOSE_C, cost = 1, sel = { NEAREST } },
    { id = LACERATE, act = D.ACT_STRIKE, cd = 200, range = 20, school = D.PHYSICAL, tags = MELEE,
      status = LACERATE_DOT,
      sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = LACERATE_DOT }, NEAREST } },
    { id = STRIDER, act = D.ACT_STRIKE, cd = 200, range = 20, school = D.PHYSICAL, tags = MELEE, power = 22000,
      knock = 30, sel = { TOUGHEST } },
    { id = ENTRAP_ROOT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 99, school = D.FROST, rootTicks = 100,
      sel = { NEAREST } },
  },
  statuses = {
    -- Hunter's Mark: one enemy at a time, until it dies.
    { id = MARK, duration = 1000000, school = D.ARCANE, mark = HUNT, unique = 1, keep = 1, takenBp = 2000 },
    { id = SERPENT_DOT, period = 60, power = 5000, duration = 300, school = D.NATURE },
    { id = EXPLO_BURN, period = 20, power = 1350, duration = 200, school = D.FIRE },
    { id = IMMO_DOT, period = 20, power = 6667, duration = 280, school = D.FIRE },
    { id = LACERATE_DOT, period = 20, power = 3190, duration = 420, school = D.PHYSICAL },
    -- Lacerating Strikes: a share of each strike bleeds over 21 s.
    { id = LACERATING, period = 20, duration = 420, school = D.PHYSICAL, pool = 1 },
    { id = LAVA_BURN, period = 20, power = 560, duration = 100, school = D.FIRE, castSlowBp = 2500 },
    { id = WILD_BURN, period = 20, power = 4500, duration = 120, school = D.FIRE },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    -- Bestial Wrath: pets and hawks deal double and act 50% faster, and
    -- the beast cannot die.
    { id = WRATH_BUFF, duration = 400, ultimate = 1, tags = WRATH_T, undyingTag = BEAST,
      mods = { { stat = D.M_DAMAGE, tag = PET, value = 10000 }, { stat = D.M_HASTE, tag = PET, value = 5000 } } },
    { id = RF_BUFF, duration = 300, ultimate = 1, tags = RF_T, mods = { { stat = D.M_HASTE, tag = RANGED,
      value = 20000 } } },
    -- Trueshot Aura: the pet and the hawks keep the pace of Rapid Fire.
    { id = TRUESHOT_BUFF, duration = 300, ultimate = 1, tags = RF_T, mods = { { stat = D.M_HASTE, tag = PET,
      value = 20000 } } },
    { id = KC_BUFF, duration = 120, charges = 4, consumeTag = BEAST,
      mods = { { stat = D.M_DAMAGE, tag = BEAST, value = 15000 } } },
    { id = FRENZY_BUFF, duration = 160, mods = { { stat = D.M_HASTE, tag = BEAST, value = 3000 } } },
    { id = SNIPER_BUFF, duration = 200, charges = 3, consumeTag = SHOT,
      mods = { { stat = D.M_RANGE, tag = SHOT, value = 15 } } },
    { id = RK_BUFF, duration = 400, charges = 1, consumeTag = SHOT,
      mods = { { stat = D.M_DAMAGE, tag = SHOT, value = 2500 } } },
  }, Shared.buffs),
  counters = {
    -- Mongoose Bite's charges: one per dodge, kept 10 s.
    { id = MONGOOSE_C, cap = 3, decay = 200 },
  },
  wards = {
    beastWard(W_WOLF, K_WOLF_SLOT, CALL_WOLF),
    beastWard(W_BOAR, K_BOAR_SLOT, CALL_BOAR),
    beastWard(W_GORILLA, K_GORILLA_SLOT, CALL_GORILLA),
    beastWard(W_SERPENT, K_SERPENT_SLOT, CALL_SERPENT),
    beastWard(W_HOUND, K_HOUND_SLOT, CALL_HOUND),
    -- Lone Wolf holds the pet slot with no pet.
    { id = W_LONE_WOLF, kind = K_LONE_WOLF, hpBp = 1000, elem = BEASTS, rankReset = 1,
      mods = { { stat = D.M_DAMAGE, value = 2000 } } },
    { id = W_HAWK, kind = K_HAWK_ASPECT, hpBp = 1000, elem = ASPECT,
      mods = { { stat = D.M_DAMAGE, tag = RANGED, value = 1000 } } },
    { id = W_MONKEY, kind = K_MONKEY_ASPECT, hpBp = 1000, elem = ASPECT, mods = { { stat = D.M_DODGE, value = 800 } } },
    -- Frost Trap: it waits 60 s for an enemy within 6, then the slick
    -- lasts 15 s.
    { id = W_FROST, kind = K_FROST, hpBp = 1000, life = 1200, fixedLife = 1, trip = 6, tripLife = 300, radius = 16,
      abilities = { FROST_SLICK } },
    { id = W_EXPLOSIVE, kind = K_EXPLOSIVE, hpBp = 1000, life = 400, fixedLife = 1, trip = 4, tripLife = 2,
      radius = 3, abilities = { EXPLO_BURST } },
    { id = W_IMMOLATION, kind = K_IMMOLATION, hpBp = 1000, life = 400, fixedLife = 1, trip = 4, tripLife = 2,
      radius = 3, abilities = { IMMO_HIT } },
    { id = W_FREEZING, kind = K_FREEZING, hpBp = 1000, life = 400, fixedLife = 1, trip = 4, tripLife = 2,
      radius = 3, abilities = { FREEZE } },
    -- Six pulses, the first a second after the drop.
    { id = W_VOLLEY, kind = K_VOLLEY, hpBp = 1000, life = 121, radius = 12, abilities = { VOLLEY_PULSE } },
  },
  pets = {
    beast(P_WOLF, K_WOLF, 300, 384, 10000, { WOLF_BITE }, GUARDING),
    beast(P_BOAR, K_BOAR, 330, 448, 15000, { BOAR_GORE, BOAR_CHARGE }, HUNTING),
    beast(P_GORILLA, K_GORILLA, 400, 352, 12500, { GORILLA_SMASH, GORILLA_STOMP }, HUNTING),
    beast(P_SERPENT, K_SERPENT, 260, 384, 5000, { SERPENT_BREATH }, HUNTING),
    beast(P_HOUND, K_HOUND, 360, 384, 10000, { HOUND_BITE, LAVA_BREATH }, HUNTING),
    -- Hawks are never struck: they hold nobody.
    { id = P_HAWK, kind = K_HAWK, hp = 1, speed = 1800, reach = 4, leash = ARENA, stay = 1, life = 120,
      abilities = { HAWK_TALON }, sel = HAWKING },
    { id = P_WRATH_HAWK, kind = K_WRATH_HAWK, hp = 1, speed = 1800, reach = 4, leash = ARENA, stay = 1, life = 400,
      abilities = { WRATH_TALON }, sel = HAWKING },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- Auto Shot and Multi-Shot are the tower's own: the run owns their
    -- cards from the start, for their Rank cards. The wolf holds the pet
    -- slot from the start and grows to rank II; replaced, its card can be
    -- drafted back.
    { id = 75, kind = S, kit = 1, icon = 132369, abilities = { AUTO_SHOT } },
    { id = C_MULTI, kind = S, kit = 1, icon = 132330, abilities = { MULTI } },
    { id = 883, kind = S, kit = 1, family = BEAST_MASTERY, rarity = RARE, icon = 132161, ward = W_WOLF, maxRank = 2 },

    -- Beast Mastery.
    { id = 1293241, kind = S, family = BEAST_MASTERY, starter = 1, icon = 132158,
      abilities = { SUMMON_HAWK, HAWK_DIVE },
      triggers = { { on = D.ON_CAST, ability = SUMMON_HAWK, effect = D.EFF_EXTRA, a = HAWK_DIVE, b = 1,
        c = 10000 } } },
    { id = 409379, kind = S, family = BEAST_MASTERY, rarity = UNCOMMON, icon = 132176, maxRank = 1, needs = BEAST,
      abilities = { KILL_COMMAND } },
    { id = 19577, kind = T, family = BEAST_MASTERY, rarity = UNCOMMON, icon = 132111, needs = BEAST, onPets = BEAST,
      abilities = { INTIMIDATION, INTIM_BITE } },
    { id = 27685, kind = S, family = BEAST_MASTERY, rarity = RARE, icon = 132184, ward = W_BOAR },
    { id = 1264455, kind = S, family = BEAST_MASTERY, rarity = RARE, icon = 132189, ward = W_GORILLA },
    { id = 25012, kind = S, family = BEAST_MASTERY, rarity = RARE, icon = 136048, ward = W_SERPENT },
    { id = 19616, kind = T, family = BEAST_MASTERY, icon = 132091, maxPicks = 3, needs = PET,
      mods = { { stat = D.M_DAMAGE, tag = PET, value = 2000 } } },
    { id = 19598, kind = T, family = BEAST_MASTERY, icon = 134297, maxPicks = 2, needs = PET,
      mods = { { stat = D.M_CRIT, tag = PET, value = 1000 } } },
    { id = 1223755, kind = T, family = BEAST_MASTERY, rarity = UNCOMMON, icon = 135539, maxPicks = 2, needs = BEAST,
      mods = { { stat = D.M_DAMAGE, value = 800 } } },
    -- The pet's training, for the beast that holds the slot: a new beast
    -- starts untrained, and its training can be drafted again.
    { id = 4187, kind = ST, family = BEAST_MASTERY, icon = 136112, maxPicks = 3, bound = BEASTS, needs = BEAST,
      mods = { { stat = D.M_PET_HP, tag = BEAST, value = 2500 } } },
    { id = 24545, kind = ST, family = BEAST_MASTERY, icon = 136094, maxPicks = 3, bound = BEASTS, needs = BEAST,
      mods = { { stat = D.M_PET_ARMOR, tag = BEAST, value = 20 } } },
    { id = 2649, kind = T, family = BEAST_MASTERY, icon = 132270, bound = BEASTS, needs = BEAST, onPets = BEAST,
      abilities = { PET_GROWL } },
    { id = 17253, kind = T, family = BEAST_MASTERY, icon = 132278, bound = BEASTS, needs = BEAST, onPets = BEAST,
      abilities = { PET_BITE } },
    { id = 16827, kind = T, family = BEAST_MASTERY, icon = 132140, bound = BEASTS, needs = BEAST, onPets = BEAST,
      abilities = { PET_CLAW } },
    { id = 23099, kind = ST, family = BEAST_MASTERY, icon = 132120, bound = BEASTS, needs = BEAST,
      mods = { { stat = D.M_MOVE, tag = BEAST, value = 4000 } } },
    -- Tree-gated: Frenzy, Core Hound.
    { id = 19621, kind = T, family = BEAST_MASTERY, rarity = RARE, icon = 134296, needs = BEAST, node = 2,
      triggers = { { on = D.ON_CRIT, tag = BEAST, chance = 2000, effect = D.EFF_BUFF, a = FRENZY_BUFF } } },
    { id = 444681, kind = S, family = BEAST_MASTERY, rarity = EPIC, icon = 135831, ward = W_HOUND, node = 3 },

    -- Marksmanship.
    { id = C_AIMED, kind = S, family = MARKSMANSHIP, starter = 1, icon = 135130, abilities = { AIMED } },
    { id = 3044, kind = S, family = MARKSMANSHIP, icon = 132218, abilities = { ARCANE } },
    { id = C_SERPENT_STING, kind = S, family = MARKSMANSHIP, icon = 132204, abilities = { SERPENT_STING } },
    { id = 1130, kind = S, family = MARKSMANSHIP, rarity = UNCOMMON, icon = 132212, maxRank = 1,
      abilities = { HUNTERS_MARK } },
    { id = 1510, kind = S, family = MARKSMANSHIP, rarity = UNCOMMON, icon = 132222, abilities = { VOLLEY } },
    { id = 5116, kind = S, family = MARKSMANSHIP, icon = 135860, maxRank = 1, abilities = { CONCUSSIVE } },
    { id = 13165, kind = S, family = MARKSMANSHIP, icon = 136076, ward = W_HAWK, maxRank = 1 },
    { id = 19485, kind = T, family = MARKSMANSHIP, rarity = UNCOMMON, icon = 132271, needs = RANGED,
      mods = { { stat = D.M_CRIT_MULT, tag = RANGED, value = 3000 } } },
    -- A kill, or a death under Serpent Sting, readies a stronger shot.
    { id = 415405, kind = T, family = MARKSMANSHIP, rarity = UNCOMMON, icon = 132205, needs = SHOT,
      triggers = {
        { on = D.ON_KILL, effect = D.EFF_BUFF, a = RK_BUFF },
        { on = D.ON_DEATH, status = SERPENT_DOT, effect = D.EFF_BUFF, a = RK_BUFF },
      } },
    { id = 19461, kind = T, family = MARKSMANSHIP, rarity = UNCOMMON, icon = 132330, maxPicks = 2, needs = BARR,
      mods = { { stat = D.M_DAMAGE, tag = BARR, value = 1500 }, { stat = D.M_CAP, tag = BARR, value = 1 } } },
    -- Multi-Shot's reach is its radius: +8 of 70.
    { id = 19498, kind = T, family = MARKSMANSHIP, icon = 132327, maxPicks = 3,
      mods = { { stat = D.M_RANGE, tag = RANGED, value = 8 }, { stat = D.M_RADIUS, tag = RANGED, value = 1143 } } },
    -- Tree-gated: Lone Wolf, Sniper Shot.
    { id = 415370, kind = S, family = MARKSMANSHIP, rarity = RARE, icon = 132266, ward = W_LONE_WOLF, maxRank = 1,
      node = 7 },
    { id = 1310687, kind = S, family = MARKSMANSHIP, rarity = EPIC, icon = 135615, node = 8, abilities = { SNIPER },
      triggers = { { on = D.ON_CAST, ability = SNIPER, effect = D.EFF_BUFF, a = SNIPER_BUFF } } },

    -- Survival.
    { id = 13813, kind = S, family = SURVIVAL, starter = 1, icon = 135826, abilities = { EXPLOSIVE } },
    { id = 13795, kind = S, family = SURVIVAL, icon = 135813, abilities = { IMMOLATION } },
    { id = 1499, kind = S, family = SURVIVAL, rarity = UNCOMMON, icon = 135834, maxRank = 1,
      abilities = { FREEZING } },
    { id = C_RAPTOR, kind = S, family = SURVIVAL, icon = 132223, abilities = { RAPTOR } },
    { id = 24118, kind = S, family = SURVIVAL, icon = 132155, abilities = { LACERATE } },
    -- Retaliation: its bites answer dodged hits.
    { id = C_MONGOOSE, kind = S, family = SURVIVAL, rarity = UNCOMMON, icon = 132215, abilities = { MONGOOSE },
      mods = { { stat = D.M_DODGE, value = 1000 } },
      triggers = { { on = D.ON_DODGE, effect = D.EFF_COUNTER, a = MONGOOSE_C, b = 1 } } },
    -- Defence: dodge.
    { id = 13163, kind = S, family = SURVIVAL, icon = 132159, ward = W_MONKEY, maxRank = 1 },
    -- Entrapment hears the fire traps' hits: a Freezing Trap deals none.
    { id = 19184, kind = T, family = SURVIVAL, rarity = UNCOMMON, icon = 136100, needs = FIRETRAP,
      abilities = { ENTRAP_ROOT },
      triggers = { { on = D.ON_HIT, tag = TRAP, effect = D.EFF_EXTRA, a = ENTRAP_ROOT, b = 1, c = 10000 } } },
    { id = 19239, kind = T, family = SURVIVAL, icon = 136106, maxPicks = 2, needs = TRAP,
      mods = { { stat = D.M_DAMAGE, tag = FIRETRAP, value = 1500 },
        { stat = D.M_DURATION, tag = FROSTTRAP, value = 1500 } } },
    -- -40% cooldown: 66.67% more speed.
    { id = 1310496, kind = T, family = SURVIVAL, rarity = UNCOMMON, icon = 132178, needs = TRAP,
      mods = { { stat = D.M_HASTE, tag = TRAP, value = 6667 } } },
    -- Tree-gated: Strider Kick, Lacerating Strikes.
    { id = 1317257, kind = S, family = SURVIVAL, rarity = RARE, icon = 132198, node = 12, abilities = { STRIDER } },
    { id = 1310533, kind = T, family = SURVIVAL, rarity = RARE, icon = 132155, needs = BITE_T, node = 13,
      triggers = {
        { on = D.ON_HIT, ability = RAPTOR, effect = D.EFF_POOL, a = LACERATING, b = 4000, c = 1 },
        { on = D.ON_HIT, ability = MONGOOSE, effect = D.EFF_POOL, a = LACERATING, b = 4000, c = 1 },
      } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Frost Trap after any ultimate.
  -- Nodes 2, 3, 7, 8, 12 and 13 open their cards for the draft.
  tree = {
    -- Bestial Wrath: the two extra hawks belong to the node.
    { id = 1, branch = BEAST_MASTERY, cost = 1, icon = 132127, ultimate = ULT_WRATH, abilities = { WRATH_HAWKS },
      triggers = { { on = D.ON_CAST, ability = ULT_WRATH, effect = D.EFF_EXTRA, a = WRATH_HAWKS, b = 1,
        c = 10000 } } },
    { id = 2, branch = BEAST_MASTERY, cost = 2, icon = 134296, after = { 1 } },
    { id = 3, branch = BEAST_MASTERY, cost = 2, icon = 135831, after = { 2 } },
    -- Bestial Swiftness: the beast runs 50% faster and hits twice as hard.
    -- The damage holds up the keystone 5 line build, whose beast goes out
    -- among stronger enemies: without it that build wins far under its band.
    { id = 4, branch = BEAST_MASTERY, cost = 3, icon = 132242, after = { 3 },
      mods = { { stat = D.M_MOVE, tag = BEAST, value = 5000 }, { stat = D.M_DAMAGE, tag = BEAST, value = 10000 } } },
    -- Improved Wrath: 1.5 s longer, and two more hawks. At 5 s longer
    -- (2500) the keystone 5 line build won above its band.
    { id = 5, branch = BEAST_MASTERY, cost = 3, icon = 132127, after = { 4 },
      mods = { { stat = D.M_BUFF_DURATION, tag = WRATH_T, value = 750 },
        { stat = D.M_LIFE, tag = WRATH_T, value = 750 } },
      triggers = { { on = D.ON_CAST, ability = ULT_WRATH, effect = D.EFF_EXTRA, a = WRATH_HAWKS, b = 1,
        c = 10000 } } },
    { id = 6, branch = MARKSMANSHIP, cost = 1, icon = 132208, ultimate = ULT_RF },
    { id = 7, branch = MARKSMANSHIP, cost = 2, icon = 132266, after = { 6 } },
    { id = 8, branch = MARKSMANSHIP, cost = 2, icon = 135615, after = { 7 } },
    -- Improved Scatter Shot: every 9 s.
    { id = 9, branch = MARKSMANSHIP, cost = 3, icon = 132153, after = { 8 },
      mods = { { stat = D.M_HASTE, tag = SCATTER_T, value = 3334 } } },
    -- Trueshot Aura: Rapid Fire lasts 20 s, and the pet and the hawks keep
    -- its pace.
    { id = 10, branch = MARKSMANSHIP, cost = 3, icon = 132329, after = { 9 },
      mods = { { stat = D.M_BUFF_DURATION, tag = RF_T, value = 3334 } },
      triggers = { { on = D.ON_CAST, ability = ULT_RF, effect = D.EFF_BUFF, a = TRUESHOT_BUFF } } },
    -- Wildfire Bomb: every trap is ready at once, so each one owned is
    -- thrown again.
    { id = 11, branch = SURVIVAL, cost = 1, icon = 135808, ultimate = ULT_WILD,
      triggers = {
        { on = D.ON_CAST, ability = ULT_WILD, effect = D.EFF_RESET, a = EXPLOSIVE },
        { on = D.ON_CAST, ability = ULT_WILD, effect = D.EFF_RESET, a = IMMOLATION },
        { on = D.ON_CAST, ability = ULT_WILD, effect = D.EFF_RESET, a = FREEZING },
      } },
    { id = 12, branch = SURVIVAL, cost = 2, icon = 132198, after = { 11 } },
    { id = 13, branch = SURVIVAL, cost = 2, icon = 132155, after = { 12 } },
    { id = 14, branch = SURVIVAL, cost = 3, icon = 135840, after = { 13 }, onWard = W_FROST,
      abilities = { FROST_ROOT } },
    -- Improved Wildfire: the burn lasts 5 s longer.
    { id = 15, branch = SURVIVAL, cost = 3, icon = 135808, after = { 14 },
      mods = { { stat = D.M_DURATION, tag = WILD_T, value = 8334 } } },
    { id = 16, cost = 2, icon = 135840, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.HUNTER = Content.hunter

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. The slots' wards are states, not tokens on the board. Area
-- flashes are keyed by ability id.
local summon = Content.summonLook
Content.addVisuals("HUNTER", {
  [K_TOWER] = { r = 120, g = 170, b = 80, size = 8 },
  [K_FROST] = { r = 150, g = 210, b = 255, size = 3 },
  [K_EXPLOSIVE] = { r = 255, g = 120, b = 40, size = 2 },
  [K_IMMOLATION] = { r = 230, g = 80, b = 30, size = 2 },
  [K_FREEZING] = { r = 180, g = 230, b = 255, size = 2 },
  [K_VOLLEY] = { r = 190, g = 140, b = 255, size = 12, ground = true },
  [K_WOLF_SLOT] = { r = 150, g = 140, b = 130, size = 2, hidden = true },
  [K_BOAR_SLOT] = { r = 140, g = 100, b = 70, size = 2, hidden = true },
  [K_GORILLA_SLOT] = { r = 90, g = 80, b = 80, size = 2, hidden = true },
  [K_SERPENT_SLOT] = { r = 120, g = 200, b = 160, size = 2, hidden = true },
  [K_HOUND_SLOT] = { r = 230, g = 90, b = 40, size = 2, hidden = true },
  [K_LONE_WOLF] = { r = 170, g = 170, b = 170, size = 2, hidden = true },
  [K_HAWK_ASPECT] = { r = 220, g = 120, b = 60, size = 2, hidden = true },
  [K_MONKEY_ASPECT] = { r = 160, g = 120, b = 80, size = 2, hidden = true },
  [K_WOLF] = summon(2, 165, 20, true),
  [K_BOAR] = summon(3, 704, 20, true),
  [K_GORILLA] = summon(3, 838, 20, true),
  [K_SERPENT] = summon(2, 1336, 20, true),
  [K_HOUND] = summon(3, 12168, 20, true),
  [K_HAWK] = summon(1, 130234, 16),
  [K_WRATH_HAWK] = summon(1, 130234, 16),
}, {
  [FROST_SLICK] = { r = 150, g = 210, b = 255 },
  [FROST_ROOT] = { r = 120, g = 170, b = 230 },
  [GORILLA_STOMP] = { r = 160, g = 150, b = 120 },
  [PET_GROWL] = { r = 200, g = 70, b = 50 },
  [MULTI] = { r = 200, g = 190, b = 160 },
  [VOLLEY_PULSE] = { r = 190, g = 140, b = 255 },
  [EXPLO_BURST] = { r = 255, g = 120, b = 40 },
  [IMMO_HIT] = { r = 230, g = 80, b = 30 },
  [FREEZE] = { r = 180, g = 230, b = 255 },
  [ULT_WILD] = { r = 255, g = 110, b = 30 },
})
