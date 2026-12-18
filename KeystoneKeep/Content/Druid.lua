local addonName, ns = ...

-- The Druid: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its rules and waves (Content/Roster.lua), every
-- enemy of which ends in contact with the tower. Distances are in arena
-- units, times in ticks (20 per second), powers in basis points of the
-- class unit (60, one rank-1 Wrath). Card ids are spell ids and icons are
-- file ids; card names and faces live in the locale table under CARD_<id>
-- and CARD_<id>_FACE, outside the hashed content. Ids come from block 9
-- (9001-9999, docs/classes.md): abilities 9001-9399, statuses 9400-9449,
-- buffs 9450-9499, counters 9500-9549, wards 9600-9699, pets 9700-9799,
-- kinds 9800-9999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, MELEE, ULT, PET, PLACE = D.TAG_SPELL, D.TAG_MELEE, D.TAG_ULT, D.TAG_PET, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: Wrath; Starfire; the direct
-- spell casts (Nature's Grace hears and hastens them alone); Entangling
-- Roots; the combo-point builders; the finishers; the blooms; the heals
-- over time (Earthmother); Feral Charge; Bash; Pounce; one per ultimate
-- for the nodes that raise it; the treants.
local WRATH_T, STARFIRE_T, CAST_T, ROOTS_T = 4096, 8192, 16384, 32768
local BUILDER, FINISHER, BLOOM_T, HOT_T = 65536, 131072, 262144, 524288
local CHARGE_T, BASH_T, POUNCE_T = 1048576, 2097152, 4194304
local HURRICANE_T, BERSERK_T, TRANQ_T, TREANT_T = 8388608, 16777216, 33554432, 67108864
-- Class-local marks: bleeding (Rake, Rip, Pounce, Lacerate), ripped.
local BLEED, RIPPED = 1, 2
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }
local TOUGHEST = { filter = D.F_ANY, score = D.S_HPMAX }
-- The biggest enemy: an elite or a boss first, the healthiest otherwise.
local BIGGEST = { filter = D.F_ELITE, score = D.S_HPMAX }
-- A caster mid-cast, a boss included: a stun stops its cast.
local CASTING = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING }

-- Abilities: the kit and the ultimates' buffs.
local WRATH, FERAL_CHARGE, GRASP, GRASP_PULSE = 9001, 9002, 9003, 9004
local ULT_HURRICANE, ULT_BERSERK, ULT_TRANQ = 9005, 9006, 9007
-- Abilities of tree nodes.
local HURR_PULSE, EYE_SLOW, BERSERK_BITE, TRANQ_PULSE, TRANQ_SPROUT, TRANQ_ROOT = 9010, 9011, 9012, 9013, 9014,
  9015
local GROVE_TAUNT = 9016
-- Balance.
local STARFIRE, STARFIRE_ECL, MOONFIRE, INSECT_SWARM, ROOTS = 9021, 9022, 9023, 9024, 9025
local SF_STUN, SUNFIRE, STARFALL_START, STAR, TYPHOON = 9026, 9027, 9028, 9029, 9030
-- Feral.
local CLAW, BITE, SWIPE, ENTER_BEAR, KEEP_BEAR, CAT_SHIFT = 9041, 9042, 9043, 9044, 9045, 9046
local RAKE, RIP, POUNCE, LACERATE_APPLY, MAUL, PRIMAL_BITE, FUROR_SWIPE = 9047, 9048, 9049, 9050, 9051, 9052, 9053
local SHRED, BASH, FORM_HOLD = 9054, 9055, 9056
-- Restoration.
local TREE_SUMMON, BLOOM, TREANT_BITE, FON, THORNS_HIT = 9061, 9062, 9063, 9064, 9065
local REJUV_SEED, REJUV_BLOOM, WILD_GROWTH, SWIFTMEND, NS_ROOT = 9066, 9067, 9068, 9069, 9070
local LB_TICK, LB_BLOOM, EFFLO_START, EFFLO_PULSE, TREANT_HOLD = 9071, 9072, 9073, 9074, 9075
-- Statuses, buffs, counters.
local MOONFIRE_DOT, IS_DOT, ROOTS_DOT, SUNFIRE_DOT = 9401, 9402, 9403, 9404
local RAKE_BLEED, RIP_BLEED, POUNCE_BLEED, LACERATE = 9405, 9406, 9407, 9408
local NG_BUFF, LUNAR_BUFF, STARFALL_BUFF, BEAR_FORM, SHIFT_LOCK = 9451, 9452, 9453, 9454, 9455
local EFFLO_BUFF, LB_BUFF, HURRICANE_BUFF, BERSERK_BUFF, TRANQ_BUFF, FORM = 9456, 9457, 9458, 9459, 9460, 9461
local COMBO, ECLIPSE, SWINGS, LIFEBLOOM = 9501, 9502, 9503, 9504
-- Wards and pets: the thicket; the treants of Tree of Life, Force of
-- Nature and Tranquility, each with a cap of its own.
local W_GRASP = 9601
local P_TREANT, P_TREANT_FON, P_TREANT_ULT = 9701, 9702, 9703
-- Content kinds, one look each.
local K_TOWER, K_GRASP, K_TREANT, K_TREANT_FON, K_TREANT_ULT = 9801, 9802, 9803, 9804, 9805

-- Cards, by spell id.
local C_MOONKIN, C_ROOTS, C_CAT, C_TREE = 24858, 9853, 768, 439745
-- What Feral shuts out: the other forms, and the other families'
-- cards that cast or raise casts alone, since a form casts nothing.
-- Balance: Moonfire, Insect Swarm, Entangling Roots, Nature's Grace,
-- Vengeance, Sunfire, Starfall; Restoration: Force of Nature,
-- Rejuvenation, Wild Growth, Swiftmend, Lifebloom, Efflorescence.
local CAT_EXCLUDES = { C_MOONKIN, C_TREE, 9835, 24977, C_ROOTS, 16880, 16909, 414684, 439748, 467079, 25299,
  1238215, 18562, 408124, 417148 }

-- Bear Form keeps no points: a builder that fires while it is up
-- (Pounce, Primal Bite, Berserk's bites) has its point spent at once.
-- These spends end each list of triggers that gives such a point, so they
-- come after its gains. They read Bear Form as the ability gates do
-- (buffUp): its end tick is Cat Form's, and its builders keep their points.
local function bearSpend(id)
  return { on = D.ON_CAST, ability = id, buff = BEAR_FORM, buffUp = 1, effect = D.EFF_SPEND, a = COMBO, b = 0 }
end

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE = 2, 3
local BALANCE, FERAL, RESTORATION = 1, 2, 3

-- The form's hold first, so that Wrath sees it on the tick an enemy
-- comes. The cast bar's order: Starfire with an Eclipse charge, then
-- Starfire, then Rip and Ferocious Bite, then the form's swing, Wrath
-- last.
local FORM_PRIO = 1
local SF_ECL_PRIO, SF_PRIO, RIP_PRIO, BITE_PRIO, SWING_PRIO, WRATH_PRIO = 1, 2, 3, 4, 5, 12

-- A treant: 40 health, 20 s of life, and a bloom when it wilts or falls;
-- it holds the enemies it bites, a boss excepted.
local function treant(id, kind)
  return { id = id, kind = kind, hp = 40, speed = 240, reach = 3, life = 400, burst = 1, tags = TREANT_T,
    abilities = { TREANT_BITE, TREANT_HOLD } }
end

Content.druid = {
  rules = Content.roster.rules,
  unit = 60,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Every roster enemy ends in contact, so the tower is built to take
    -- the swarm's chip damage: leather Armor, more health.
    hp = 1225, armor = 30,
    -- Wrath first, the base attack of Balance and Restoration; the Feral
    -- card brings Feral's. The shift into Bear Form and its hold wait on Cat
    -- Form's hold, so only Cat Form shifts.
    abilities = { WRATH, FERAL_CHARGE, ENTER_BEAR, KEEP_BEAR },
    -- The placeable and the ultimates come from the tree.
    placeable = GRASP,
    -- Six spell slots, the form's starter among them.
    spellSlots = 6,
    -- The cast bar: one cast or swing a second, longer for Starfire and
    -- Swipe; instant spells fire beside it.
    gcd = 20,
  },
  abilities = {
    -- The kit: Wrath, on the cast bar after everything else and never in
    -- a form; Feral Charge; the shift into Bear Form and its hold (below,
    -- with Feral); Nature's Grasp; the ultimates' buffs.
    { id = WRATH, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.NATURE, tags = SPELL + WRATH_T + CAST_T,
      power = 10000, lane = 1, prio = WRATH_PRIO, noBuff = FORM, sel = { NEAREST } },
    -- Feral Charge: the casting enemy within 60, which covers every cast
    -- the roster starts on its way in, its cast stopped, rooted.
    { id = FERAL_CHARGE, act = D.ACT_INTERRUPT, cd = 240, range = 60, lockTicks = 60, school = D.PHYSICAL,
      tags = CHARGE_T, power = 7500, rootTicks = 80 },
    { id = GRASP, act = D.ACT_PLACE, cd = 1200, range = 80, school = D.NATURE, tags = PLACE, ward = W_GRASP },
    { id = GRASP_PULSE, act = D.ACT_AREA, cd = 40, radius = 16, school = D.NATURE, tags = PLACE, power = 5000,
      rootTicks = 30 },
    { id = ULT_HURRICANE, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = SPELL + ULT, buff = HURRICANE_BUFF },
    { id = ULT_BERSERK, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = BERSERK_BUFF },
    { id = ULT_TRANQ, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = SPELL + ULT, buff = TRANQ_BUFF },
    -- Hurricane: a storm over the field every second while its buff is up,
    -- 200% of Wrath and 20% slower attacks.
    { id = HURR_PULSE, act = D.ACT_FIELD, cd = 20, school = D.NATURE, tags = SPELL + ULT + HURRICANE_T,
      power = 20000, rankOf = WRATH, atkSlowBp = 2000, atkSlowTicks = 25, needBuff = HURRICANE_BUFF },
    -- Eye of the Storm: the storm also slows what it hits.
    { id = EYE_SLOW, act = D.ACT_FIELD, cd = 20, school = D.NATURE, tags = ULT + HURRICANE_T, power = 0,
      slowBp = 3000, slowTicks = 25, needBuff = HURRICANE_BUFF },
    -- Berserk: Primal Bite on the 3 nearest in reach every second, at its
    -- rank (rank 1 when it is not owned).
    { id = BERSERK_BITE, act = D.ACT_AREA, cd = 20, radius = 16, cap = 3, school = D.PHYSICAL,
      tags = MELEE + BUILDER + ULT + BERSERK_T, power = 30000, rankOf = PRIMAL_BITE,
      needBuff = BERSERK_BUFF },
    -- Tranquility: every 2 s the tower and every treant with an enemy
    -- near bloom for 150% of Wrath, and a treant sprouts, 1 at most: with
    -- Tree of Life's 2 and Force of Nature's 3, the grove holds 6.
    { id = TRANQ_PULSE, act = D.ACT_AREA, cd = 40, radius = 16, origin = D.ORIGIN_ALLY, allies = 16, withTower = 1,
      school = D.NATURE, tags = SPELL + ULT + BLOOM_T + TRANQ_T, power = 15000, rankOf = WRATH,
      needBuff = TRANQ_BUFF },
    { id = TRANQ_SPROUT, act = D.ACT_SUMMON, cd = 40, school = D.NATURE, tags = ULT + TRANQ_T, pet = P_TREANT_ULT,
      count = 1, petCap = 1, refill = 1, needBuff = TRANQ_BUFF },
    -- Improved Tranquility: each pulse also roots what it reaches.
    { id = TRANQ_ROOT, act = D.ACT_AREA, cd = 40, radius = 16, origin = D.ORIGIN_ALLY, allies = 16, withTower = 1,
      school = D.NATURE, tags = ULT + TRANQ_T, power = 0, rootTicks = 20, needBuff = TRANQ_BUFF },
    -- Grove Guardians: a new treant taunts the 3 nearest enemies within
    -- 16 once.
    { id = GROVE_TAUNT, act = D.ACT_AREA, cd = 10000, radius = 16, cap = 3, school = D.PHYSICAL, tags = PET, power = 0,
      tauntTicks = 400 },

    -- Balance.
    -- Starfire takes the biggest enemy within 60: a 2 s cast, every 5 s;
    -- with an Eclipse charge, 20% more in 1.25 s, ahead of everything.
    { id = STARFIRE_ECL, act = D.ACT_STRIKE, cd = 1, range = 60, school = D.ARCANE,
      tags = SPELL + STARFIRE_T + CAST_T, power = 24000, rankBp = 7500, ctr = ECLIPSE, cost = 1, lane = 1, busy = 25,
      prio = SF_ECL_PRIO, sel = { BIGGEST, TOUGHEST } },
    { id = STARFIRE, act = D.ACT_STRIKE, cd = 100, range = 60, school = D.ARCANE, tags = SPELL + STARFIRE_T + CAST_T,
      power = 20000, rankBp = 7500, lane = 1, busy = 40, prio = SF_PRIO, sel = { BIGGEST, TOUGHEST } },
    -- Moonfire and Insect Swarm: the biggest enemy and the 4 nearest it.
    { id = MOONFIRE, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.ARCANE, tags = SPELL + CAST_T,
      power = 10000, status = MOONFIRE_DOT, splash = 12, splashBp = 10000, cap = 4, sel = { BIGGEST, TOUGHEST } },
    { id = INSECT_SWARM, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.NATURE, tags = SPELL, power = 0,
      status = IS_DOT, splash = 12, splashBp = 10000, cap = 4, sel = { BIGGEST, TOUGHEST } },
    -- Entangling Roots: the nearest enemy still walking in, 20 or more
    -- out, then the nearest enemy that far for its damage.
    { id = ROOTS, act = D.ACT_STRIKE, cd = 300, range = 60, minRange = 20, school = D.NATURE,
      tags = SPELL + ROOTS_T, power = 0, rootTicks = 300, status = ROOTS_DOT,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_WALKING, hold = 1 }, NEAREST } },
    -- Improved Starfire's stun, at the enemy Starfire hit.
    { id = SF_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.ARCANE, tags = SPELL, power = 0,
      stunTicks = 60, sel = { NEAREST } },
    -- Sunfire: the densest pack, the hit and its burn on every enemy within
    -- 10 of the target.
    { id = SUNFIRE, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.NATURE, tags = SPELL + CAST_T,
      power = 10000, status = SUNFIRE_DOT, splash = 10, splashBp = 10000,
      sel = { { filter = D.F_ANY, score = D.S_DENSE } } },
    -- Starfall: 10 s of stars, one every half second on a random enemy
    -- within 60, each also 40% within 8 of it.
    { id = STARFALL_START, act = D.ACT_BUFF, cd = 600, school = D.ARCANE, tags = SPELL, buff = STARFALL_BUFF },
    { id = STAR, act = D.ACT_STRIKE, cd = 10, range = 60, school = D.ARCANE, tags = SPELL, power = 10000,
      splash = 8, splashBp = 4000, needBuff = STARFALL_BUFF, sel = { { filter = D.F_ANY, score = D.S_RANDOM } } },
    -- Typhoon, Moonkin Form's ring clear: everything within 20 thrown 25
    -- back and slowed, every 7 s.
    { id = TYPHOON, act = D.ACT_AREA, cd = 140, radius = 20, school = D.NATURE, tags = SPELL, power = 7000, rankBp = 6500,
      knock = 25, slowBp = 5000, slowTicks = 60 },

    -- Feral. Cat Form takes the form's hold (no Wrath) as the first enemy
    -- comes, and keeps it for the run: one tower shot, a buff, which the
    -- model does not animate. It swings Claw on the cast bar while an
    -- enemy is in reach, at Wrath's rank: the kit's Rank cards raise the
    -- base attack, Wrath or Claw. Bear Form swipes instead: the 6 nearest
    -- within 16, the form's ring clear.
    { id = FORM_HOLD, act = D.ACT_BUFF, cd = 20, school = D.PHYSICAL, buff = FORM, noBuff = FORM, prio = FORM_PRIO },
    { id = CLAW, act = D.ACT_STRIKE, cd = 20, range = 20, school = D.PHYSICAL, tags = MELEE + BUILDER,
      power = 9000, rankOf = WRATH, noBuff = BEAR_FORM, lane = 1, prio = SWING_PRIO, sel = { NEAREST } },
    -- Ferocious Bite: every point from three at the healthiest in reach,
    -- 150% each (750% at five). A shift drops the points, so a Cat Form
    -- stretch spends what it builds.
    { id = BITE, act = D.ACT_STRIKE, cd = 20, range = 20, school = D.PHYSICAL, tags = MELEE + FINISHER,
      power = 45000, perPoint = 15000, ctr = COMBO, cost = 3, spendAll = 1, noBuff = BEAR_FORM, lane = 1,
      prio = BITE_PRIO, sel = { TOUGHEST } },
    { id = SWIPE, act = D.ACT_AREA, cd = 30, radius = 16, cap = 6, school = D.PHYSICAL, tags = MELEE, power = 7000,
      needBuff = BEAR_FORM, lane = 1, busy = 30, prio = SWING_PRIO },
    -- The auto-shift, in Cat Form: Bear Form once 4 enemies stand within
    -- 16, held while 3 do, each hold as the form is due to end (every
    -- 1.5 s); each form holds at least 2 s. Both fire ahead of the swing,
    -- so that on a tick they share, the model plays the swing.
    { id = ENTER_BEAR, act = D.ACT_BUFF, cd = 10, school = D.PHYSICAL, buff = BEAR_FORM, needBuff = FORM,
      noBuff = SHIFT_LOCK, noBuff2 = BEAR_FORM, crowdRadius = 16, minTargets = 4, prio = FORM_PRIO },
    { id = KEEP_BEAR, act = D.ACT_BUFF, cd = 10, school = D.PHYSICAL, buff = BEAR_FORM, needBuff = BEAR_FORM,
      noBuff = BEAR_FORM, buffLeft = 10, crowdRadius = 16, minTargets = 3, prio = FORM_PRIO },
    -- Back to Cat Form as Bear Form ends, an empty field included (idle),
    -- so that its cast triggers run on every return.
    { id = CAT_SHIFT, act = D.ACT_BUFF, passive = 1, idle = 1, cd = 1, school = D.PHYSICAL, buff = SHIFT_LOCK },
    -- Rake: an enemy in reach without its bleed first.
    { id = RAKE, act = D.ACT_STRIKE, cd = 120, range = 20, school = D.PHYSICAL, tags = MELEE + BUILDER, power = 5000,
      status = RAKE_BLEED, noBuff = BEAR_FORM,
      sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = RAKE_BLEED }, NEAREST } },
    -- Rip: every point from three into a bleed, 30% a second each, on the
    -- healthiest enemy in reach without one, an elite or a boss first;
    -- Ferocious Bite takes the points once every enemy in reach bleeds
    -- from it.
    { id = RIP, act = D.ACT_STRIKE, cd = 1, range = 20, school = D.PHYSICAL, tags = MELEE + FINISHER, power = 0,
      status = RIP_BLEED, statusPerPoint = 6000, ctr = COMBO, cost = 3, spendAll = 1, noBuff = BEAR_FORM, lane = 1,
      prio = RIP_PRIO,
      sel = { { filter = D.F_ELITE, score = D.S_HPMAX, nomark = RIPPED },
        { filter = D.F_ANY, score = D.S_HPMAX, nomark = RIPPED } } },
    -- Pounce, a leap at an enemy on its way in, 25 to 60 out, that a stun
    -- takes on: a caster mid-cast first (the stun stops its cast), then
    -- a caster, then the healthiest.
    { id = POUNCE, act = D.ACT_STRIKE, cd = 120, range = 60, minRange = 25, school = D.PHYSICAL,
      tags = MELEE + BUILDER + POUNCE_T, power = 0, stunTicks = 40, status = POUNCE_BLEED,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING, hold = 1 },
        { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTER, hold = 1 },
        { filter = D.F_ANY, score = D.S_HPMAX, hold = 1 } } },
    { id = LACERATE_APPLY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL, tags = MELEE,
      power = 0, status = LACERATE, sel = { NEAREST } },
    { id = MAUL, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL, tags = MELEE,
      power = 30000, sel = { ELITE_FIRST, NEAREST } },
    { id = PRIMAL_BITE, act = D.ACT_STRIKE, cd = 120, range = 20, school = D.PHYSICAL, tags = MELEE + BUILDER,
      power = 30000, sel = { ELITE_FIRST, NEAREST } },
    -- Furor's Swipe as Bear Form starts: the 6 nearest within 16, as
    -- Swipe.
    { id = FUROR_SWIPE, act = D.ACT_AREA, passive = 1, cd = 1, radius = 16, cap = 6, school = D.PHYSICAL,
      tags = MELEE, power = 7000 },
    -- Shred: 135% at the nearest in reach, 225% at a held one, which it
    -- takes first.
    { id = SHRED, act = D.ACT_STRIKE, cd = 100, range = 20, school = D.PHYSICAL, tags = MELEE + BUILDER,
      power = 13500, vsMark = D.MARK_HELD, vsBp = 6667, noBuff = BEAR_FORM,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_HELD }, NEAREST } },
    -- Bash: a caster mid-cast in reach first (a boss's cast is only
    -- stopped), else the healthiest in reach a stun takes on.
    { id = BASH, act = D.ACT_STRIKE, cd = 600, range = 20, school = D.PHYSICAL, tags = MELEE + BASH_T, power = 0,
      stunTicks = 80, sel = { CASTING, { filter = D.F_ANY, score = D.S_HPMAX, hold = 1 } } },

    -- Restoration.
    { id = TREE_SUMMON, act = D.ACT_SUMMON, cd = 160, school = D.NATURE, tags = SPELL + PET, pet = P_TREANT,
      count = 1, petCap = 2, refill = 1 },
    -- A bloom: 150% within 12 of the treant that wilts or falls.
    { id = BLOOM, act = D.ACT_AREA, passive = 1, cd = 1, radius = 12, origin = D.ORIGIN_TARGET, school = D.NATURE,
      tags = SPELL + BLOOM_T, power = 15000 },
    -- A treant's bite: 25% every second.
    { id = TREANT_BITE, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = MELEE + PET,
      power = 2500, sel = { NEAREST } },
    -- The hold: the nearest enemy in reach but a boss fights the treant
    -- while it stands.
    { id = TREANT_HOLD, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = PET, power = 0,
      tauntTicks = 400, sel = { { filter = D.F_NOMARK, score = D.S_NEAREST, param = D.MARK_BOSS } } },
    { id = FON, act = D.ACT_SUMMON, cd = 600, school = D.NATURE, tags = SPELL + PET, pet = P_TREANT_FON, count = 3,
      petCap = 3 },
    { id = THORNS_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.NATURE, tags = SPELL,
      power = 3000, sel = { NEAREST } },
    -- Rejuvenation seeds the ally with the most enemies within 16; 12 s
    -- later the ally with the most enemies then blooms.
    { id = REJUV_SEED, act = D.ACT_AREA, cd = 80, radius = 16, origin = D.ORIGIN_ALLY, withTower = 1,
      school = D.NATURE, tags = SPELL + HOT_T, power = 0 },
    { id = REJUV_BLOOM, act = D.ACT_AREA, passive = 1, cd = 1, radius = 16, origin = D.ORIGIN_ALLY, withTower = 1,
      school = D.NATURE, tags = SPELL + BLOOM_T, power = 15000 },
    -- Wild Growth: 100% within 16 of each of the 3 allies with the most
    -- enemies around them. Swiftmend: 200% around the best one.
    { id = WILD_GROWTH, act = D.ACT_AREA, cd = 200, radius = 16, origin = D.ORIGIN_ALLY, allies = 3, withTower = 1,
      school = D.NATURE, tags = SPELL + HOT_T + BLOOM_T, power = 10000 },
    { id = SWIFTMEND, act = D.ACT_AREA, cd = 160, radius = 16, origin = D.ORIGIN_ALLY, withTower = 1,
      school = D.NATURE, tags = SPELL + HOT_T + BLOOM_T, power = 20000 },
    -- Nature's Swiftness: a 3 s root within 12 of the enemy a bloom hit.
    { id = NS_ROOT, act = D.ACT_AREA, passive = 1, cd = 1, radius = 12, origin = D.ORIGIN_TARGET, school = D.NATURE,
      tags = SPELL, power = 0, rootTicks = 60 },
    -- Lifebloom: a stack every 6 s; the third blooms at the tower.
    { id = LB_TICK, act = D.ACT_BUFF, cd = 120, school = D.NATURE, tags = SPELL + HOT_T, buff = LB_BUFF },
    { id = LB_BLOOM, act = D.ACT_AREA, passive = 1, cd = 1, radius = 16, school = D.NATURE, tags = SPELL + BLOOM_T,
      power = 30000 },
    -- Efflorescence: 8 s of a ring under the treant with the most enemies
    -- around it, every 15 s.
    { id = EFFLO_START, act = D.ACT_BUFF, cd = 300, school = D.NATURE, tags = SPELL, buff = EFFLO_BUFF },
    { id = EFFLO_PULSE, act = D.ACT_AREA, cd = 20, radius = 14, origin = D.ORIGIN_ALLY, school = D.NATURE,
      tags = SPELL, power = 3000, needBuff = EFFLO_BUFF },
  },
  statuses = {
    -- 90% every 3 s for 12 s.
    { id = MOONFIRE_DOT, period = 60, power = 9000, duration = 240, school = D.ARCANE },
    -- 50% every 2 s for 12 s; its carrier hits 10% softer.
    { id = IS_DOT, period = 40, power = 5000, duration = 240, school = D.NATURE, weakenBp = 1000 },
    -- 45% every 3 s for 15 s.
    { id = ROOTS_DOT, period = 60, power = 4500, duration = 300, school = D.NATURE },
    -- 20% every 2 s for 12 s.
    { id = SUNFIRE_DOT, period = 40, power = 2000, duration = 240, school = D.NATURE },
    -- The bleeds: Rake 90% every 3 s for 9 s; Rip 180% every 2 s for 12 s
    -- at three points, 60% more a point above;
    -- Pounce 90% every 3 s for 18 s; Lacerate 30% a stack every 3 s for
    -- 15 s, up to 5 stacks.
    { id = RAKE_BLEED, period = 60, power = 9000, duration = 180, school = D.PHYSICAL, mark = BLEED },
    { id = RIP_BLEED, period = 40, power = 18000, duration = 240, school = D.PHYSICAL, mark = BLEED + RIPPED },
    { id = POUNCE_BLEED, period = 60, power = 9000, duration = 360, school = D.PHYSICAL, mark = BLEED },
    { id = LACERATE, period = 60, power = 3000, duration = 300, school = D.PHYSICAL, mark = BLEED, stackCap = 5 },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    -- Nature's Grace: a crit from a direct spell makes the next 3 s of
    -- casts 20% faster.
    { id = NG_BUFF, duration = 60, mods = { { stat = D.M_HASTE, tag = CAST_T, value = 2000 } } },
    -- Lunar Eclipse: the next 2 Wraths after a Starfire, +30% crit.
    { id = LUNAR_BUFF, duration = 400, charges = 2, consumeTag = WRATH_T,
      mods = { { stat = D.M_CRIT, tag = WRATH_T, value = 3000 } } },
    { id = STARFALL_BUFF, duration = 200 },
    -- Bear Form: 25% less damage taken while it holds.
    { id = BEAR_FORM, duration = 40, endAbility = CAT_SHIFT, mods = { { stat = D.M_TAKEN, value = -2500 } } },
    -- In Cat or Bear Form: Wrath waits, for the whole run.
    { id = FORM, duration = 1000000 },
    { id = SHIFT_LOCK, duration = 40 },
    { id = EFFLO_BUFF, duration = 160 },
    { id = LB_BUFF, duration = 120 },
    { id = HURRICANE_BUFF, duration = 200, ultimate = 1, tags = HURRICANE_T },
    -- Berserk: every builder a sure crit.
    { id = BERSERK_BUFF, duration = 300, ultimate = 1, tags = BERSERK_T,
      mods = { { stat = D.M_CRIT, tag = BUILDER, value = 10000 } } },
    { id = TRANQ_BUFF, duration = 200, ultimate = 1, tags = TRANQ_T },
  }, Shared.buffs),
  counters = {
    -- Combo points: Cat Form's, kept through kills and waves; the shift
    -- into Bear Form drops them.
    { id = COMBO, cap = 5 },
    -- Eclipse charges: all lost 15 s after the last one gained.
    { id = ECLIPSE, cap = 4, decay = 300 },
    -- Swipes toward the next Maul; Lifebloom's stacks.
    { id = SWINGS, cap = 3 },
    { id = LIFEBLOOM, cap = 3 },
  },
  wards = {
    { id = W_GRASP, kind = K_GRASP, hpBp = 1000, life = 320, radius = 3, abilities = { GRASP_PULSE } },
  },
  pets = {
    treant(P_TREANT, K_TREANT),
    treant(P_TREANT_FON, K_TREANT_FON),
    treant(P_TREANT_ULT, K_TREANT_ULT),
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- The kit: Wrath is owned from the start, for its Rank cards.
    { id = 5176, kind = S, kit = 1, icon = 136006, abilities = { WRATH } },

    -- Balance. The three forms exclude one another; Moonkin Form casts
    -- Starfire and Typhoon.
    { id = C_MOONKIN, kind = S, family = BALANCE, starter = 1, icon = 136036, excludes = { C_CAT, C_TREE },
      abilities = { STARFIRE, STARFIRE_ECL, TYPHOON },
      mods = { { stat = D.M_ARMOR, value = 30 }, { stat = D.M_DAMAGE, tag = SPELL, value = 2000 },
        { stat = D.M_CRIT, tag = SPELL, value = 500 } } },
    { id = 9835, kind = S, family = BALANCE, icon = 136096, abilities = { MOONFIRE } },
    { id = 24977, kind = S, family = BALANCE, icon = 136045, abilities = { INSECT_SWARM } },
    { id = C_ROOTS, kind = S, family = BALANCE, icon = 136100, abilities = { ROOTS } },
    -- Eclipse: each Wrath that lands stores a charge for Starfire.
    { id = 408248, kind = T, family = BALANCE, rarity = UNCOMMON, icon = 236151, needsCard = C_MOONKIN,
      triggers = { { on = D.ON_HIT, tag = WRATH_T, effect = D.EFF_COUNTER, a = ECLIPSE, b = 1 } } },
    { id = 16880, kind = T, family = BALANCE, rarity = UNCOMMON, icon = 136062,
      triggers = { { on = D.ON_CRIT, tag = CAST_T, effect = D.EFF_BUFF, a = NG_BUFF } } },
    { id = 16850, kind = T, family = BALANCE, rarity = UNCOMMON, icon = 135753, needsCard = C_MOONKIN,
      abilities = { SF_STUN },
      triggers = { { on = D.ON_HIT, tag = STARFIRE_T, chance = 1500, effect = D.EFF_EXTRA, a = SF_STUN, b = 1,
        c = 10000 } } },
    { id = 1223081, kind = T, family = BALANCE, icon = 135730,
      mods = { { stat = D.M_DAMAGE, tag = D.TAG_PERIODIC, value = 2500 } } },
    { id = 16909, kind = T, family = BALANCE, rarity = RARE, icon = 136075,
      mods = { { stat = D.M_CRIT_MULT, tag = SPELL, value = 5000 } } },
    -- Overgrowth: Roots three times as often, and its damage doubled.
    { id = 17245, kind = T, family = BALANCE, rarity = UNCOMMON, icon = 134196, needsCard = C_ROOTS,
      mods = { { stat = D.M_HASTE, tag = ROOTS_T, value = 20000 }, { stat = D.M_DAMAGE, tag = ROOTS_T, value = 10000 } } },
    -- Tree-gated: Sunfire, Starfall.
    { id = 414684, kind = S, family = BALANCE, rarity = RARE, icon = 236216, node = 2, abilities = { SUNFIRE } },
    { id = 439748, kind = S, family = BALANCE, rarity = RARE, icon = 236168, node = 3,
      abilities = { STARFALL_START, STAR } },

    -- Feral. Its starter, the Feral card, takes Cat Form alone and Bear
    -- Form in a crowd, with Cat Form's icon; the ability rows read each
    -- strike it lists by its own name. Every builder that fires in Cat
    -- Form gives a point; the form raises the melee strikes and the bleeds
    -- they put, raises the tower's health for the swarm it meets in
    -- contact, and casts nothing. Maul is Bear Form's, on its swing: one
    -- every third Swipe of one Bear Form (the count drops as Cat Form
    -- comes back).
    { id = C_CAT, kind = S, family = FERAL, starter = 1, icon = 132115, excludes = CAT_EXCLUDES,
      abilities = { CLAW, BITE, SWIPE, CAT_SHIFT, FORM_HOLD, MAUL },
      mods = { { stat = D.M_DAMAGE, tag = MELEE, value = 3000 }, { stat = D.M_MAX_HP, value = 3000 } },
      -- The points are Cat Form's: the shift into Bear Form drops them, and
      -- Bear Form builds none (bearSpend), so Cat Form comes back with what
      -- its builders gain on Bear Form's end tick (Furor's gain comes on its
      -- own card).
      triggers = { { on = D.ON_CAST, tag = BUILDER, noEcho = 1, effect = D.EFF_COUNTER, a = COMBO, b = 1 },
        { on = D.ON_CAST, ability = ENTER_BEAR, effect = D.EFF_SPEND, a = COMBO, b = 0 },
        bearSpend(POUNCE), bearSpend(PRIMAL_BITE), bearSpend(BERSERK_BITE),
        { on = D.ON_CAST, ability = SWIPE, effect = D.EFF_COUNTER, a = SWINGS, b = 1, c = MAUL },
        { on = D.ON_CAST, ability = CAT_SHIFT, effect = D.EFF_SPEND, a = SWINGS, b = 0 } } },
    { id = 9904, kind = S, family = FERAL, icon = 132122, abilities = { RAKE } },
    { id = 1079, kind = S, family = FERAL, rarity = UNCOMMON, icon = 132152, needsCard = C_CAT, abilities = { RIP } },
    { id = 9827, kind = S, family = FERAL, icon = 132142, abilities = { POUNCE } },
    -- Lacerate is Bear Form's, on its swing: a stack on every enemy Swipe
    -- hits.
    { id = 1235827, kind = S, family = FERAL, icon = 132131, needsCard = C_CAT, abilities = { LACERATE_APPLY },
      triggers = { { on = D.ON_HIT, ability = SWIPE, effect = D.EFF_EXTRA, a = LACERATE_APPLY, b = 1, c = 10000 } } },
    -- Frenzied Regeneration: each finisher heals the tower.
    { id = 22842, kind = T, family = FERAL, icon = 132091, needsCard = C_CAT,
      triggers = { { on = D.ON_CAST, tag = FINISHER, effect = D.EFF_HEAL, a = 300 } } },
    { id = 1238073, kind = S, family = FERAL, rarity = UNCOMMON, icon = 132278, abilities = { PRIMAL_BITE } },
    { id = 1223246, kind = T, family = FERAL, icon = 236164, needsCard = C_CAT,
      mods = { { stat = D.M_DAMAGE, tag = MELEE, mark = BLEED, value = 2000 } } },
    { id = 16958, kind = T, family = FERAL, rarity = UNCOMMON, icon = 132152, needsCard = C_CAT,
      triggers = { { on = D.ON_CRIT, tag = BUILDER, icd = 1, effect = D.EFF_COUNTER, a = COMBO, b = 1 } } },
    -- Furor: a Swipe as Bear Form starts, 2 points as Cat Form comes back
    -- and as each wave starts in Cat Form (Bear Form keeps none).
    { id = 17056, kind = T, family = FERAL, rarity = UNCOMMON, icon = 135881, needsCard = C_CAT,
      abilities = { FUROR_SWIPE },
      triggers = {
        { on = D.ON_CAST, ability = ENTER_BEAR, effect = D.EFF_EXTRA, a = FUROR_SWIPE, b = 1, c = 10000 },
        { on = D.ON_CAST, ability = CAT_SHIFT, effect = D.EFF_COUNTER, a = COMBO, b = 2 },
        { on = D.ON_WAVE, effect = D.EFF_COUNTER, a = COMBO, b = 2 },
        { on = D.ON_WAVE, buff = BEAR_FORM, buffUp = 1, effect = D.EFF_SPEND, a = COMBO, b = 0 },
      } },
    -- Tree-gated: Shred; Bash, with Brutal Impact (Bash and Pounce stun
    -- 1 s longer, Feral Charge back 4 s sooner).
    { id = 9830, kind = S, family = FERAL, rarity = RARE, icon = 136231, needsCard = C_CAT, node = 7,
      abilities = { SHRED } },
    { id = 8983, kind = S, family = FERAL, rarity = RARE, icon = 132114, maxRank = 1, node = 8, abilities = { BASH },
      mods = { { stat = D.M_DURATION, tag = BASH_T, value = 2500 }, { stat = D.M_DURATION, tag = POUNCE_T, value = 5000 },
        { stat = D.M_HASTE, tag = CHARGE_T, value = 5000 } } },

    -- Restoration. A treant that wilts or falls blooms. The form's added
    -- maximum health, the largest of the three forms, is the family's
    -- answer to the bodies that reach the tower: its damage comes late,
    -- through the treants.
    { id = C_TREE, kind = S, family = RESTORATION, starter = 1, icon = 132145, excludes = { C_MOONKIN, C_CAT },
      abilities = { TREE_SUMMON, BLOOM }, mods = { { stat = D.M_MAX_HP, value = 10500 } },
      triggers = { { on = D.ON_EXPIRE, tag = TREANT_T, effect = D.EFF_EXTRA, a = BLOOM, b = 1, c = 10000 } } },
    { id = 467079, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 132129, abilities = { FON } },
    -- Thorns: each melee hit on the tower or an ally answers the attacker.
    { id = 467, kind = S, family = RESTORATION, icon = 136104, abilities = { THORNS_HIT },
      triggers = {
        { on = D.ON_HIT_TAKEN, effect = D.EFF_EXTRA, a = THORNS_HIT, b = 1, c = 10000 },
        { on = D.ON_ALLY_HIT, effect = D.EFF_EXTRA, a = THORNS_HIT, b = 1, c = 10000 },
      } },
    { id = 25299, kind = S, family = RESTORATION, icon = 136081, abilities = { REJUV_SEED, REJUV_BLOOM },
      triggers = { { on = D.ON_CAST, ability = REJUV_SEED, effect = D.EFF_LATER, a = REJUV_BLOOM, b = 240,
        c = 10000 } } },
    { id = 1238215, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 236153, abilities = { WILD_GROWTH } },
    { id = 18562, kind = S, family = RESTORATION, icon = 134914, abilities = { SWIFTMEND } },
    { id = 17069, kind = T, family = RESTORATION, icon = 136041, maxPicks = 3, needs = PET,
      mods = { { stat = D.M_DAMAGE, tag = PET, value = 1500 } } },
    { id = 17104, kind = T, family = RESTORATION, icon = 136074, maxPicks = 3, needs = BLOOM_T,
      mods = { { stat = D.M_DAMAGE, tag = BLOOM_T, value = 3000 } } },
    { id = 1309631, kind = T, family = RESTORATION, rarity = UNCOMMON, icon = 136037, needs = PET,
      mods = { { stat = D.M_PET_HP, tag = TREANT_T, value = 4000 }, { stat = D.M_LIFE, tag = TREANT_T, value = 2500 } } },
    { id = 414673, kind = T, family = RESTORATION, rarity = UNCOMMON, icon = 136094, needs = HOT_T,
      mods = { { stat = D.M_HASTE, tag = HOT_T, value = 3334 } } },
    { id = 17116, kind = T, family = RESTORATION, rarity = RARE, icon = 136076, needs = BLOOM_T,
      abilities = { NS_ROOT },
      triggers = { { on = D.ON_HIT, tag = BLOOM_T, icd = 400, effect = D.EFF_EXTRA, a = NS_ROOT, b = 1, c = 10000 } } },
    -- Tree-gated: Lifebloom, Efflorescence.
    { id = 408124, kind = S, family = RESTORATION, rarity = RARE, icon = 134206, node = 12,
      abilities = { LB_TICK, LB_BLOOM },
      triggers = { { on = D.ON_CAST, ability = LB_TICK, effect = D.EFF_COUNTER, a = LIFEBLOOM, b = 1, c = LB_BLOOM } } },
    { id = 417148, kind = S, family = RESTORATION, rarity = RARE, icon = 134222, node = 14,
      abilities = { EFFLO_START, EFFLO_PULSE } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Nature's Grasp after any
  -- ultimate. Nodes 2, 3, 7, 8, 12 and 14 open their cards for the draft.
  tree = {
    -- Hurricane: the node owns its storm.
    { id = 1, branch = BALANCE, cost = 1, icon = 136018, ultimate = ULT_HURRICANE, abilities = { HURR_PULSE } },
    { id = 2, branch = BALANCE, cost = 2, icon = 236216, after = { 1 } },
    { id = 3, branch = BALANCE, cost = 2, icon = 236168, after = { 2 } },
    -- Lunar Eclipse: each Starfire gives the next 2 Wraths +30% crit.
    { id = 4, branch = BALANCE, cost = 3, icon = 236150, after = { 3 },
      triggers = { { on = D.ON_CAST, tag = STARFIRE_T, effect = D.EFF_BUFF, a = LUNAR_BUFF } } },
    -- Eye of the Storm: Hurricane lasts 15 s and slows what it hits.
    { id = 5, branch = BALANCE, cost = 3, icon = 136022, after = { 4 }, abilities = { EYE_SLOW },
      mods = { { stat = D.M_BUFF_DURATION, tag = HURRICANE_T, value = 5000 } } },
    -- Berserk: the node owns its bites, and builders give a second point
    -- (none in Bear Form).
    { id = 6, branch = FERAL, cost = 1, icon = 236149, ultimate = ULT_BERSERK, abilities = { BERSERK_BITE },
      triggers = { { on = D.ON_CAST, tag = BUILDER, buff = BERSERK_BUFF, noEcho = 1, effect = D.EFF_COUNTER, a = COMBO,
        b = 1 }, bearSpend(POUNCE), bearSpend(PRIMAL_BITE), bearSpend(BERSERK_BITE) } },
    { id = 7, branch = FERAL, cost = 2, icon = 136231, after = { 6 } },
    { id = 8, branch = FERAL, cost = 2, icon = 132114, after = { 7 } },
    -- Shifting Power: each shift makes Primal Bite ready.
    { id = 9, branch = FERAL, cost = 3, icon = 236172, after = { 8 },
      triggers = {
        { on = D.ON_CAST, ability = ENTER_BEAR, effect = D.EFF_RESET, a = PRIMAL_BITE },
        { on = D.ON_CAST, ability = CAT_SHIFT, effect = D.EFF_RESET, a = PRIMAL_BITE },
      } },
    -- Berserk Mastery: 20 s, and its bites take up to 5.
    { id = 10, branch = FERAL, cost = 3, icon = 236149, after = { 9 },
      mods = { { stat = D.M_BUFF_DURATION, tag = BERSERK_T, value = 3334 }, { stat = D.M_CAP, tag = BERSERK_T, value = 2 } } },
    -- Tranquility: the node owns its pulse and its sprouts.
    { id = 11, branch = RESTORATION, cost = 1, icon = 136107, ultimate = ULT_TRANQ,
      abilities = { TRANQ_PULSE, TRANQ_SPROUT } },
    { id = 12, branch = RESTORATION, cost = 2, icon = 134206, after = { 11 } },
    -- Grove Guardians: every treant summoned from then on taunts.
    { id = 13, branch = RESTORATION, cost = 2, icon = 132129, after = { 12 }, onPets = TREANT_T,
      abilities = { GROVE_TAUNT } },
    { id = 14, branch = RESTORATION, cost = 3, icon = 134222, after = { 13 } },
    -- Improved Tranquility: 14 s, 7 pulses, each with a root.
    { id = 15, branch = RESTORATION, cost = 3, icon = 136107, after = { 14 }, abilities = { TRANQ_ROOT },
      mods = { { stat = D.M_BUFF_DURATION, tag = TRANQ_T, value = 4000 } } },
    { id = 16, cost = 2, icon = 136063, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.DRUID = Content.druid

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. Area flashes are keyed by ability id.
Content.addVisuals("DRUID", {
  [K_TOWER] = { r = 255, g = 125, b = 10, size = 8 },
  [K_GRASP] = { r = 90, g = 140, b = 50, size = 3 },
  [K_TREANT] = { r = 120, g = 90, b = 50, size = 2 },
  [K_TREANT_FON] = { r = 140, g = 110, b = 60, size = 2 },
  [K_TREANT_ULT] = { r = 110, g = 170, b = 80, size = 2 },
}, {
  [GRASP_PULSE] = { r = 90, g = 140, b = 50 },
  [HURR_PULSE] = { r = 170, g = 200, b = 230 },
  [EYE_SLOW] = { r = 150, g = 180, b = 220 },
  [BERSERK_BITE] = { r = 220, g = 90, b = 40 },
  [TRANQ_PULSE] = { r = 120, g = 230, b = 140 },
  [TRANQ_ROOT] = { r = 90, g = 160, b = 70 },
  [GROVE_TAUNT] = { r = 140, g = 110, b = 60 },
  [MOONFIRE] = { r = 170, g = 150, b = 255 },
  [INSECT_SWARM] = { r = 140, g = 170, b = 60 },
  [SUNFIRE] = { r = 255, g = 200, b = 90 },
  [STAR] = { r = 190, g = 170, b = 255 },
  [TYPHOON] = { r = 120, g = 160, b = 230 },
  [SWIPE] = { r = 200, g = 150, b = 100 },
  [FUROR_SWIPE] = { r = 210, g = 140, b = 80 },
  [BLOOM] = { r = 110, g = 220, b = 110 },
  [REJUV_SEED] = { r = 150, g = 230, b = 150 },
  [REJUV_BLOOM] = { r = 110, g = 220, b = 110 },
  [WILD_GROWTH] = { r = 130, g = 230, b = 120 },
  [SWIFTMEND] = { r = 90, g = 230, b = 130 },
  [NS_ROOT] = { r = 90, g = 160, b = 70 },
  [LB_BLOOM] = { r = 120, g = 240, b = 120 },
  [EFFLO_PULSE] = { r = 200, g = 240, b = 140 },
})
