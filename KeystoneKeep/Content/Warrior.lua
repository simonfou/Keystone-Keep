local addonName, ns = ...

-- The Warrior: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its rules and waves (Content/Roster.lua). Distances
-- are in arena units, times in ticks (20 per second), powers in basis
-- points of the class unit (72, one rank-1 Heroic Strike). Card ids are
-- spell ids and icons are file ids; card names and faces live in the locale
-- table under CARD_<id> and CARD_<id>_FACE, outside the hashed content. Ids
-- come from block 1 (1001-1999, docs/classes.md): abilities 1001-1399,
-- statuses 1400-1449, buffs 1450-1499, counters 1500-1549, wards 1600-1699,
-- kinds 1800-1999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local MELEE, ULT, SWING, PLACE = D.TAG_MELEE, D.TAG_ULT, D.TAG_SWING, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: Intercept's cooldown, the
-- spinning attacks, Revenge's hits, Thunder Clap, one per stance for the
-- abilities it favours, one per ultimate for the nodes that raise it (on
-- its buff, and on the Bladestorm pulse), Battle Stance's cheaper
-- strikes (Overpower and Execute) and Sweeping Strikes' sweep.
local LEAP, SWEEP, REVENGE_T, CLAP = 4096, 8192, 16384, 32768
local BATTLE_T, BERSERK_T, DEFENSE_T = 65536, 131072, 262144
local BLADESTORM, RECKLESS, SHOUT = 524288, 1048576, 2097152
local BATTLE_COST, SWEEPING_T = 4194304, 8388608
-- Class-local mark: Rended.
local MARK_REND = 1
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }
-- A caster mid-cast, and one that a stun would stop.
local CASTING = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING }
local CASTING_FREE = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING, hold = 1 }
-- What the Warrior acts on beyond its reach, each with its frame on the
-- board: a caster mid-cast (its cast bar), else an elite or a boss;
-- never an enemy walking in without a cast under way. The leaps take
-- only a caster that a stun holds.
local FAR = { CASTING, ELITE_FIRST }
local FAR_LEAP = { CASTING_FREE, ELITE_FIRST }

-- Abilities: the kit and the ultimates' parts.
local HEROIC, INTERCEPT, BANNER, BANNER_TAUNT = 1001, 1003, 1004, 1005
local ULT_BS, BS_PULSE, ULT_RECK, ULT_SHOUT, SHOUT_COUNTER, SHOUT_SILENCE = 1006, 1007, 1008, 1009, 1010, 1043
-- Arms.
local REND, MORTAL, OVERPOWER, EXECUTE, SPEARING, CHARGE = 1011, 1012, 1013, 1014, 1015, 1016
local SD_EXECUTE, VICTORY, BS_REND, SWEEPING, ANGER, SWEEP_AREA = 1017, 1018, 1019, 1020, 1040, 1045
-- Fury.
local WHIRLWIND, BLOODTHIRST, DEATH_WISH, HEROIC_THROW, OFFHAND, OFFHAND_WW = 1021, 1022, 1023, 1024, 1025, 1026
local LEAP_STRIKE, RAGING_BLOW, PIERCING_HOWL, CLEAVE_HIT, BERSERKER_RAGE = 1027, 1028, 1029, 1041, 1042
-- Protection.
local REVENGE, SHIELD_SLAM, THUNDER_CLAP, CONCUSSION, TAUNT, CHARGE_V = 1031, 1032, 1033, 1034, 1035, 1036
local SHIELD_BLOCK, SHIELD_BASH, LAST_STAND, BASH_HIT = 1037, 1038, 1039, 1044
-- Statuses, buffs, counters.
local REND_DOT, MS_WOUND, DEEP_WOUND, SUNDER = 1401, 1402, 1403, 1404
local BS_BUFF, RECK_BUFF, SHOUT_BUFF, ENRAGE_BUFF, FLURRY_BUFF, DW_BUFF = 1451, 1452, 1453, 1454, 1455, 1456
local SWEEP_BUFF, GORE_BUFF, BERSERK_BUFF, BLOCK_BUFF, UNCHAINED_BUFF, ANGER_TICK = 1457, 1458, 1459, 1460, 1461, 1462
local RECK_LEECH = 1463
local RAGE = 1501
-- Wards: the banner.
local W_BANNER = 1601
-- Content kinds: the shared tower's, then the banner.
local K_TOWER, K_BANNER = 1, 1802

-- Cards, by spell id.
local C_REND, C_WHIRLWIND, C_OVERPOWER, C_EXECUTE, C_CHARGE = 772, 1680, 11585, 20662, 11578
local C_WM_AXE, C_WM_MACE, C_WM_SWORD = 12700, 12284, 12281
local C_ENRAGE, C_REVENGE, C_THUNDER_CLAP = 12317, 6572, 11581

local S, T = D.CARD_SPELL, D.CARD_TALENT
local COMMON, UNCOMMON, RARE, EPIC = 1, 2, 3, 4
local ARMS, FURY, PROTECTION = 1, 2, 3

-- What each stance gives the abilities it favours (by its tag): +20%
-- damage and a 20% faster cooldown.
local function favours(tag)
  return { stat = D.M_DAMAGE, tag = tag, value = 2000 }, { stat = D.M_HASTE, tag = tag, value = 2000 }
end
local battleDamage, battleHaste = favours(BATTLE_T)
local berserkDamage, berserkHaste = favours(BERSERK_T)
local defenseDamage, defenseHaste = favours(DEFENSE_T)
-- The stances, each on its family's starter.
local BATTLE = { { stat = D.M_CRIT, value = 500 }, { stat = D.M_COST, tag = BATTLE_COST, value = -5 }, battleDamage,
  battleHaste }
local BERSERKER = { { stat = D.M_CRIT, value = 500 }, { stat = D.M_TAKEN, value = 1000 }, berserkDamage, berserkHaste }
-- Revenge's own +15% block first, then Defensive Stance.
local DEFENSIVE = { { stat = D.M_BLOCK, value = 1500 }, { stat = D.M_TAKEN, value = -500 }, defenseDamage,
  defenseHaste }

Content.warrior = {
  rules = Content.roster.rules,
  unit = 72,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Plate: more Armor than the mail towers (40 to 50), and health
    -- sized to stand in the swarm at the ring, where every body that
    -- reaches the tower costs at least 1 health a hit and a Skip heals
    -- nothing; 5% dodge, as every character has. The health is set by
    -- the balance gate (docs/classes.md): a run drafted by card value
    -- wins within the placed band of 35-45% at keystone 1, a random
    -- draft 10% or less.
    hp = 1955, armor = 70,
    mods = { { stat = D.M_DODGE, value = 500 } },
    -- The base attack first. With no enemy in its reach the tower waits:
    -- nothing fills the swing.
    abilities = { HEROIC, INTERCEPT },
    -- The placeable and the ultimates come from the tree.
    placeable = BANNER,
    spellSlots = 5,
    -- One ability of the lane per second: the swings, the interrupts,
    -- Charge, Taunt and the off-lane cooldowns fire beside it.
    gcd = 20,
    triggers = {
      -- Rage: 4 per Heroic Strike, 1 per melee hit taken, 10 per
      -- Intercept.
      { on = D.ON_HIT, ability = HEROIC, effect = D.EFF_COUNTER, a = RAGE, b = 4 },
      { on = D.ON_HIT_TAKEN, effect = D.EFF_COUNTER, a = RAGE, b = 1 },
      { on = D.ON_CAST, ability = INTERCEPT, effect = D.EFF_COUNTER, a = RAGE, b = 10 },
    },
  },
  abilities = {
    -- The kit: Heroic Strike, Intercept, Mocking Banner and the parts of
    -- the ultimates. The swing reaches 20, the radius of the ring clears,
    -- and takes the strongest enemy still walking in before the nearest:
    -- it meets an enemy that bursts on contact before it arrives.
    { id = HEROIC, act = D.ACT_STRIKE, cd = 24, range = 20, school = D.PHYSICAL, tags = MELEE + SWING,
      power = 10000, sel = { { filter = D.F_MARK, score = D.S_HPMAX, param = D.MARK_WALKING }, NEAREST } },
    { id = INTERCEPT, act = D.ACT_INTERRUPT, cd = 300, range = 60, school = D.PHYSICAL,
      tags = MELEE + LEAP + BERSERK_T, power = 5000, stunTicks = 60 },
    { id = BANNER, act = D.ACT_PLACE, cd = 2000, range = 80, school = D.PHYSICAL, tags = PLACE, ward = W_BANNER },
    { id = BANNER_TAUNT, act = D.ACT_AREA, cd = 40, radius = 30, school = D.PHYSICAL, tauntTicks = 200 },
    -- Bladestorm: a buff, and a pulse that fires every 20 ticks while it
    -- is up, six in all. The pulse is not a melee hit, so the cards that
    -- answer melee hits do not hear it.
    { id = ULT_BS, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = BS_BUFF },
    { id = BS_PULSE, act = D.ACT_AREA, cd = 20, radius = 60, school = D.PHYSICAL, tags = ULT + BLADESTORM,
      power = 10000, rankOf = HEROIC, needBuff = BS_BUFF },
    { id = ULT_RECK, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = RECK_BUFF },
    { id = ULT_SHOUT, act = D.ACT_BUFF, cd = 1, school = D.PHYSICAL, tags = ULT, buff = SHOUT_BUFF },
    -- Challenging Shout's shout, once as its buff starts: every enemy on
    -- the field but the bosses has its cast stopped and casts nothing for
    -- 10 s (the ultimate's boss rule spares them).
    { id = SHOUT_SILENCE, act = D.ACT_FIELD, cd = 100000, school = D.PHYSICAL, tags = ULT, power = 0,
      lockTicks = 200, needBuff = SHOUT_BUFF },
    -- Its counter-strike is a Revenge: Revenge's power, ranked with it.
    { id = SHOUT_COUNTER, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL,
      tags = MELEE + ULT + REVENGE_T, power = 19200, rankOf = REVENGE, sel = { NEAREST } },

    -- Arms. Rend's strike deals nothing: the bleed is the damage. It goes
    -- on the nearest enemy in reach that has none.
    { id = REND, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE + BATTLE_T,
      power = 0, status = REND_DOT, lane = 1, ctr = RAGE, cost = 10,
      sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = REND_DOT } } },
    -- Mortal Strike takes an elite or a boss in reach first. It and
    -- Overpower are the drafted Arms damage: the starter's sweep is shared
    -- with a run that never drafts, so the family's lead over such a run
    -- rests on these two.
    { id = MORTAL, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE, power = 50000,
      status = MS_WOUND, lane = 1, ctr = RAGE, cost = 20, sel = { ELITE_FIRST, NEAREST } },
    { id = OVERPOWER, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL,
      tags = MELEE + BATTLE_T + BATTLE_COST, power = 35000, critBp = 2500, ctr = RAGE, cost = 5, sel = { NEAREST } },
    -- 250% and 3% more per Rage point above 15; it spends all Rage. First
    -- in the lane.
    { id = EXECUTE, act = D.ACT_STRIKE, cd = 20, range = 16, school = D.PHYSICAL, tags = MELEE + BATTLE_COST,
      power = 25000, lane = 1, prio = 4, ctr = RAGE, cost = 15, spendAll = 1, perPoint = 300,
      sel = { { filter = D.F_MARK, score = D.S_HPMIN, param = D.MARK_LOW } } },
    -- Spearing Strike, as Heroic Throw, hits at range: not a melee hit.
    -- A caster mid-cast, else an elite or a boss.
    { id = SPEARING, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.PHYSICAL, tags = 0, power = 10000,
      eliteBp = 20000, lane = 1, ctr = RAGE, cost = 10, sel = FAR },
    -- Charge only while Rage is under 20: a leap at a caster mid-cast
    -- that a stun holds, else at an elite or a boss.
    { id = CHARGE, act = D.ACT_STRIKE, cd = 200, range = 60, minRange = 20, school = D.PHYSICAL,
      tags = MELEE + BATTLE_T, power = 0, stunTicks = 20, ctr = RAGE, below = 20, sel = FAR_LEAP },
    -- Sweeping Strikes: off the lane, every 10 s once two enemies stand
    -- within 20. While its buff holds charges, each melee hit with
    -- another enemy within 16 of its target sweeps the ring: 100% to up
    -- to 7 enemies within 20 of the tower. Both rank with Rend, the card
    -- that carries them.
    { id = SWEEPING, act = D.ACT_BUFF, cd = 200, school = D.PHYSICAL, buff = SWEEP_BUFF, ctr = RAGE, cost = 10,
      crowdRadius = 20, minTargets = 2 },
    { id = SWEEP_AREA, act = D.ACT_AREA, passive = 1, cd = 1, radius = 20, cap = 7, school = D.PHYSICAL,
      tags = MELEE + SWEEPING_T, power = 10000, rankOf = REND },
    -- Sudden Death's own Execute, at Execute's rank: the node works
    -- without the card.
    { id = SD_EXECUTE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL,
      tags = MELEE + BATTLE_COST, power = 25000, rankOf = EXECUTE, ctr = RAGE, cost = 15, spendAll = 1, perPoint = 300,
      sel = { NEAREST } },
    { id = VICTORY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 15000, sel = { NEAREST } },
    -- Unending Storm: Rend on every enemy each Bladestorm pulse reaches.
    { id = BS_REND, act = D.ACT_AREA, cd = 20, radius = 60, school = D.PHYSICAL, tags = ULT, power = 0,
      status = REND_DOT, rankOf = REND, needBuff = BS_BUFF },
    -- Anger Management: a beat every 3 s while enemies stand, 1 Rage each.
    { id = ANGER, act = D.ACT_BUFF, cd = 60, school = D.PHYSICAL, buff = ANGER_TICK },

    -- Fury. Whirlwind needs two enemies in its circle; it strikes up to 24
    -- of the ring, a whole pack, every 3 s. 140%, so that a Fury run
    -- wins within reach of the other two starters' runs.
    { id = WHIRLWIND, act = D.ACT_AREA, cd = 60, radius = 20, cap = 24, minTargets = 2, school = D.PHYSICAL,
      tags = MELEE + SWEEP + BERSERK_T, power = 14000, lane = 1, ctr = RAGE, cost = 25 },
    { id = BLOODTHIRST, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE + BERSERK_T,
      power = 15000, lane = 1, ctr = RAGE, cost = 20, sel = { NEAREST } },
    -- Once per wave: each wave start makes it ready.
    { id = DEATH_WISH, act = D.ACT_BUFF, cd = 100000, school = D.PHYSICAL, buff = DW_BUFF, lane = 1, ctr = RAGE,
      cost = 10 },
    -- Heroic Throw: a caster mid-cast at 16 to 60, and nothing else.
    -- Off the lane, as the other answers to casters.
    { id = HEROIC_THROW, act = D.ACT_STRIKE, cd = 120, range = 60, minRange = 16, school = D.PHYSICAL,
      tags = 0, power = 15000, sel = { CASTING } },
    -- Dual Wield: an off-hand swing timer of its own, and an off-hand hit
    -- on each enemy a Whirlwind hits.
    { id = OFFHAND, act = D.ACT_STRIKE, cd = 26, range = 16, school = D.PHYSICAL, tags = MELEE + SWING,
      power = 5000, rankOf = HEROIC, sel = { NEAREST } },
    { id = OFFHAND_WW, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL, tags = MELEE,
      power = 5000, rankOf = WHIRLWIND, sel = { NEAREST } },
    -- Improved Intercept's leap: a row of its own, so Intercept keeps its
    -- cooldown for casts. It takes a caster mid-cast that a stun holds,
    -- else an elite or a boss.
    { id = LEAP_STRIKE, act = D.ACT_STRIKE, cd = 200, range = 60, minRange = 20, school = D.PHYSICAL,
      tags = MELEE, power = 5000, stunTicks = 60, sel = FAR_LEAP },
    { id = RAGING_BLOW, act = D.ACT_STRIKE, cd = 160, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 11500, needBuff = ENRAGE_BUFF, lane = 1, sel = { NEAREST } },
    { id = PIERCING_HOWL, act = D.ACT_AREA, cd = 400, radius = 30, school = D.PHYSICAL, power = 0,
      slowBp = 5000, slowTicks = 120, lane = 1, prio = 12, ctr = RAGE, cost = 10 },
    -- Cleave: the same swing on a second target, the nearest other enemy
    -- within 8 of the one it hit (a cleave of the swing, so no Rage):
    -- with the swing's reach of 20, every cleave lands within 28 of the
    -- tower. The card's trigger sets that 8; a strike row needs a range,
    -- which a cleave never reads, so the row holds the same 8.
    { id = CLEAVE_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 8, school = D.PHYSICAL, tags = MELEE + SWEEP,
      power = 10000, sel = { NEAREST } },
    -- Off the lane: it fires on its own once three enemies press the ring.
    { id = BERSERKER_RAGE, act = D.ACT_BUFF, cd = 600, school = D.PHYSICAL, buff = BERSERK_BUFF,
      crowdRadius = 20, minTargets = 3 },

    -- Protection. Revenge hits the attacker and the two enemies nearest it
    -- within 14: an attacker stands in contact, within 14 of the tower
    -- (its radius 8 and a roster body's 6 at most), so the splash lands
    -- within 28. Revenge at 192% and Thunder Clap at 80%, so that a
    -- Protection run wins within reach of the other two starters' runs.
    { id = REVENGE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 20, school = D.PHYSICAL,
      tags = MELEE + REVENGE_T + DEFENSE_T, power = 19200, splash = 14, splashBp = 10000, cap = 2, ctr = RAGE,
      cost = 5, sel = { NEAREST } },
    -- 200% and a flat 30 (42% of the unit) as one power, so the flat part
    -- ranks up with the rest. An elite or a boss
    -- in reach first; early in the lane, so the area spenders never
    -- starve it.
    { id = SHIELD_SLAM, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.PHYSICAL, tags = MELEE + DEFENSE_T,
      power = 24167, lane = 1, prio = 6, ctr = RAGE, cost = 20, sel = { ELITE_FIRST, NEAREST } },
    { id = THUNDER_CLAP, act = D.ACT_AREA, cd = 120, radius = 20, school = D.PHYSICAL, tags = MELEE + CLAP,
      power = 8000, atkSlowBp = 2000, atkSlowTicks = 200, lane = 1, ctr = RAGE, cost = 15 },
    -- Concussion Blow's stun comes early in the lane.
    { id = CONCUSSION, act = D.ACT_STRIKE, cd = 300, range = 16, school = D.PHYSICAL, tags = MELEE,
      power = 15000, stunTicks = 100, lane = 1, prio = 6, ctr = RAGE, cost = 15, sel = { ELITE_FIRST, NEAREST } },
    -- Taunt: the nearest caster mid-cast within 60 has its cast stopped,
    -- which starts its cast cooldown over (on every roster caster longer
    -- than the 3 s lockout); it deals no damage.
    { id = TAUNT, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.PHYSICAL, power = 0, lockTicks = 60,
      sel = { CASTING } },
    { id = CHARGE_V, act = D.ACT_STRIKE, cd = 200, range = 60, minRange = 20, school = D.PHYSICAL,
      tags = MELEE + BATTLE_T, power = 0, stunTicks = 20, ctr = RAGE, below = 20, sel = FAR_LEAP },
    -- Shield Block waits for an enemy within 20.
    { id = SHIELD_BLOCK, act = D.ACT_BUFF, cd = 100, school = D.PHYSICAL, buff = BLOCK_BUFF, lane = 1, prio = 6,
      ctr = RAGE, cost = 10, crowdRadius = 20, minTargets = 1 },
    -- Shield Bash: the ring's interrupt, off the lane; it locks out only
    -- the cast it stops. With no cast to stop at the ring, it bashes the
    -- nearest enemy in reach.
    { id = SHIELD_BASH, act = D.ACT_INTERRUPT, cd = 240, range = 20, school = D.PHYSICAL,
      tags = MELEE + DEFENSE_T, power = 5000, lockTicks = 60, ctr = RAGE, cost = 10, orElse = BASH_HIT },
    { id = BASH_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 16, school = D.PHYSICAL,
      tags = MELEE + DEFENSE_T, power = 5000, rankOf = SHIELD_BASH, ctr = RAGE, cost = 10, sel = { NEAREST } },
    -- Last Stand: once a run (its cooldown outlasts any run), under 25%
    -- health, a heal and its own Thunder Clap, at Thunder Clap's power.
    { id = LAST_STAND, act = D.ACT_AREA, cd = 100000, radius = 20, school = D.PHYSICAL, tags = MELEE + CLAP,
      power = 8000, rankOf = THUNDER_CLAP, atkSlowBp = 2000, atkSlowTicks = 200, hpBelow = 2500 },
  },
  statuses = {
    -- 7 ticks of 15%, one every 3 s.
    { id = REND_DOT, period = 60, power = 1500, duration = 420, school = D.PHYSICAL, mark = MARK_REND,
      tags = BATTLE_T },
    -- Mortal Strike's wound: bleeds on its carrier deal 30% more.
    { id = MS_WOUND, duration = 200, school = D.PHYSICAL, takenBp = 3000, takenDot = D.TAKEN_TICKS,
      takenSchool = D.PHYSICAL },
    -- Deep Wounds: a crit's share, spread over 4 ticks; a larger one
    -- replaces a smaller one.
    { id = DEEP_WOUND, period = 60, duration = 240, school = D.PHYSICAL, pool = 1 },
    -- Sunder Armor: 10% of the carrier's Armor ignored per stack, five at
    -- most.
    { id = SUNDER, duration = 600, school = D.PHYSICAL, stackCap = 5, armorDown = 1000 },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    { id = BS_BUFF, duration = 120, ultimate = 1, tags = BLADESTORM },
    { id = RECK_BUFF, duration = 300, ultimate = 1, tags = RECKLESS,
      mods = { { stat = D.M_CRIT, value = 10000 }, { stat = D.M_TAKEN, value = 2000 } } },
    { id = SHOUT_BUFF, duration = 200, ultimate = 1, tags = SHOUT },
    { id = ENRAGE_BUFF, duration = 240, mods = { { stat = D.M_DAMAGE, value = 1500 } } },
    { id = FLURRY_BUFF, duration = 300, charges = 3, consumeTag = SWING,
      mods = { { stat = D.M_HASTE, tag = SWING, value = 3000 } } },
    { id = DW_BUFF, duration = 600, mods = { { stat = D.M_DAMAGE, value = 2000 } } },
    { id = SWEEP_BUFF, duration = 200, charges = 9, consumeTag = MELEE },
    { id = GORE_BUFF, duration = 200, charges = 3, consumeTag = MELEE,
      mods = { { stat = D.M_DAMAGE, value = 1000 } } },
    { id = BERSERK_BUFF, duration = 200 },
    { id = BLOCK_BUFF, duration = 100, charges = 1, spendOn = D.ON_BLOCK,
      mods = { { stat = D.M_BLOCK, value = 10000 } } },
    -- Unchained Fury: Recklessness's damage taken undone, as long as it.
    { id = UNCHAINED_BUFF, duration = 300, ultimate = 1, tags = RECKLESS,
      mods = { { stat = D.M_TAKEN, value = -2000 } } },
    { id = ANGER_TICK, duration = 1 },
    -- Recklessness's bloodlust: 25% of the health its hits remove heals
    -- the tower, for the ultimate's 15 s alone (no Recklessness tag, so
    -- Unchained Fury does not lengthen it).
    { id = RECK_LEECH, duration = 300, ultimate = 1, mods = { { stat = D.M_LEECH, value = 2500 } } },
  }, Shared.buffs),
  counters = {
    -- Rage halves at each wave start.
    { id = RAGE, cap = 100, waveBp = 5000 },
  },
  wards = {
    { id = W_BANNER, kind = K_BANNER, tags = PLACE, hpBp = 2000, armorBp = 10000, life = 200, radius = 3,
      abilities = { BANNER_TAUNT } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- The kit: Heroic Strike is owned from the start, for its Rank cards.
    -- Each family's starter brings its stance, and the three starters
    -- exclude one another: one stance a run, none drafted.
    { id = 78, kind = S, kit = 1, family = ARMS, icon = 132282, abilities = { HEROIC } },

    -- Arms.
    -- The starter brings Battle Stance and Sweeping Strikes: each melee
    -- hit while its buff holds a charge sweeps the ring (once a tick), as
    -- a cleave of that hit, so the sweep spends no charge and no Rage.
    -- Extra attacks and later strikes do not sweep (noEcho). Rend's Rank
    -- cards raise the sweep.
    { id = C_REND, kind = S, family = ARMS, starter = 1, icon = 132155, excludes = { C_WHIRLWIND, C_REVENGE },
      abilities = { REND, SWEEPING, SWEEP_AREA }, mods = BATTLE,
      triggers = { { on = D.ON_HIT, tag = MELEE, buff = SWEEP_BUFF, noEcho = 1, icd = 1, effect = D.EFF_CLEAVE,
        a = SWEEP_AREA, b = 16, c = 10000 } } },
    { id = 21553, kind = S, family = ARMS, rarity = UNCOMMON, icon = 132355, abilities = { MORTAL } },
    -- Overpower answers hits on Rended enemies and the tower's dodges.
    { id = C_OVERPOWER, kind = S, family = ARMS, icon = 132223, abilities = { OVERPOWER },
      triggers = {
        { on = D.ON_HIT, tag = MELEE, mark = MARK_REND, noEcho = 1, chance = 1500, effect = D.EFF_EXTRA,
          a = OVERPOWER, b = 1, c = 10000 },
        { on = D.ON_DODGE, effect = D.EFF_EXTRA, a = OVERPOWER, b = 1, c = 10000 },
      } },
    { id = C_EXECUTE, kind = S, family = ARMS, rarity = UNCOMMON, icon = 135358, abilities = { EXECUTE } },
    { id = 1310222, kind = S, family = ARMS, icon = 135124, abilities = { SPEARING } },
    { id = C_CHARGE, kind = S, family = ARMS, icon = 132337, maxRank = 1, abilities = { CHARGE },
      triggers = { { on = D.ON_CAST, ability = CHARGE, effect = D.EFF_COUNTER, a = RAGE, b = 15 } } },
    -- Sweeping Strikes' talent: one more enemy swept per pick.
    { id = 12292, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132306, maxPicks = 2, needsCard = C_REND,
      mods = { { stat = D.M_CAP, tag = SWEEPING_T, value = 1 } } },
    { id = 1289682, kind = T, family = ARMS, rarity = UNCOMMON, icon = 135271, maxPicks = 3, needsCard = C_OVERPOWER,
      chanceOf = C_OVERPOWER, chanceBp = 500 },
    { id = 12834, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132090,
      triggers = { { on = D.ON_CRIT, effect = D.EFF_POOL, a = DEEP_WOUND, b = 6000 } } },
    { id = 16493, kind = T, family = ARMS, rarity = RARE, icon = 132312,
      mods = { { stat = D.M_CRIT_MULT, value = 2000 } } },
    { id = 12296, kind = T, family = ARMS, rarity = UNCOMMON, icon = 135881, abilities = { ANGER },
      triggers = { { on = D.ON_CAST, ability = ANGER, effect = D.EFF_COUNTER, a = RAGE, b = 1 } } },
    -- Tree-gated: Weaponmaster (one weapon per run), Sudden Death, Victory
    -- Rush.
    { id = C_WM_AXE, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132397, maxPicks = 4, node = 2,
      excludes = { C_WM_MACE, C_WM_SWORD }, mods = { { stat = D.M_CRIT, value = 500 } } },
    { id = C_WM_MACE, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132397, maxPicks = 4, node = 2,
      excludes = { C_WM_SWORD }, mods = { { stat = D.M_ARMOR_PEN, value = 1500 } } },
    { id = C_WM_SWORD, kind = T, family = ARMS, rarity = UNCOMMON, icon = 132397, maxPicks = 4, node = 2,
      triggers = { { on = D.ON_HIT, tag = MELEE, noEcho = 1, chance = 500, effect = D.EFF_EXTRA, a = HEROIC, b = 1,
        c = 10000 } } },
    { id = 29725, kind = T, family = ARMS, rarity = RARE, icon = 132346, node = 3, abilities = { SD_EXECUTE },
      triggers = { { on = D.ON_HIT, tag = MELEE, noEcho = 1, chance = 1000, effect = D.EFF_EXTRA, a = SD_EXECUTE,
        b = 1, c = 10000 } } },
    -- The killed enemy is gone, so the strike comes a tick later at the
    -- nearest one.
    { id = 402927, kind = T, family = ARMS, rarity = RARE, icon = 132342, node = 4, abilities = { VICTORY },
      triggers = {
        { on = D.ON_KILL, icd = 20, effect = D.EFF_LATER, a = VICTORY, b = 1, c = 10000 },
        { on = D.ON_CAST, ability = VICTORY, effect = D.EFF_HEAL, a = 200 },
      } },

    -- Fury.
    -- The starter brings Berserker Stance.
    { id = C_WHIRLWIND, kind = S, family = FURY, starter = 1, icon = 132369, excludes = { C_REND, C_REVENGE },
      abilities = { WHIRLWIND }, mods = BERSERKER },
    -- Bloodthirst heals the tower 0.2% of its health as it strikes.
    { id = 23894, kind = S, family = FURY, rarity = UNCOMMON, icon = 136012, abilities = { BLOODTHIRST },
      triggers = { { on = D.ON_CAST, ability = BLOODTHIRST, effect = D.EFF_HEAL, a = 20 } } },
    { id = 12328, kind = S, family = FURY, rarity = UNCOMMON, icon = 136146, maxRank = 1, abilities = { DEATH_WISH },
      triggers = { { on = D.ON_WAVE, effect = D.EFF_RESET, a = DEATH_WISH } } },
    { id = 57755, kind = S, family = FURY, icon = 132453, abilities = { HEROIC_THROW } },
    { id = 20569, kind = S, family = FURY, icon = 132338, abilities = { CLEAVE_HIT },
      triggers = { { on = D.ON_HIT, ability = HEROIC, noEcho = 1, effect = D.EFF_CLEAVE, a = CLEAVE_HIT, b = 8,
        c = 10000 } } },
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
    { id = 12322, kind = T, family = FURY, icon = 136097, maxPicks = 3,
      triggers = { { on = D.ON_HIT, tag = MELEE, noEcho = 1, chance = 2000, effect = D.EFF_COUNTER, a = RAGE,
        b = 3 } } },
    -- Raging Blows lowers Whirlwind's cost alone, so it needs Whirlwind.
    { id = 1310315, kind = T, family = FURY, rarity = UNCOMMON, icon = 132369, needsCard = C_WHIRLWIND,
      mods = { { stat = D.M_COST, tag = SWEEP, value = -5 } } },
    { id = 20504, kind = T, family = FURY, rarity = UNCOMMON, icon = 132307, abilities = { LEAP_STRIKE },
      mods = { { stat = D.M_HASTE, tag = LEAP, value = 5000 } },
      triggers = { { on = D.ON_CAST, ability = LEAP_STRIKE, effect = D.EFF_COUNTER, a = RAGE, b = 10 } } },
    -- Tree-gated: Raging Blow, Gore Drinker, Berserker Rage. Gore Drinker
    -- answers Bloodthirst and Death Wish alone, so it needs Bloodthirst.
    { id = 402911, kind = S, family = FURY, rarity = RARE, icon = 132215, needsCard = C_ENRAGE, node = 7,
      abilities = { RAGING_BLOW },
      triggers = { { on = D.ON_CAST, buff = ENRAGE_BUFF, effect = D.EFF_CUT, a = RAGING_BLOW, b = 20 } } },
    { id = 1323967, kind = T, family = FURY, rarity = EPIC, icon = 135727, node = 8, needsCard = 23894,
      triggers = {
        { on = D.ON_CAST, ability = BLOODTHIRST, effect = D.EFF_BUFF, a = GORE_BUFF },
        { on = D.ON_CAST, ability = DEATH_WISH, effect = D.EFF_BUFF, a = GORE_BUFF },
        { on = D.ON_HIT, tag = MELEE, buff = GORE_BUFF, noEcho = 1, effect = D.EFF_HEAL, a = 40 },
      } },
    { id = 18499, kind = S, family = FURY, rarity = RARE, icon = 136009, maxRank = 1, node = 9,
      abilities = { BERSERKER_RAGE },
      triggers = { { on = D.ON_HIT_TAKEN, buff = BERSERK_BUFF, effect = D.EFF_COUNTER, a = RAGE, b = 1 } } },

    -- Protection. Revenge answers the tower's blocks and dodges, at most
    -- once per 2 s each.
    -- The starter brings Defensive Stance and Thunder Clap, the family's
    -- ring clear; Revenge's Rank cards raise both.
    { id = C_REVENGE, kind = S, family = PROTECTION, starter = 1, icon = 132353, excludes = { C_REND, C_WHIRLWIND },
      abilities = { REVENGE, THUNDER_CLAP }, mods = DEFENSIVE,
      triggers = {
        { on = D.ON_BLOCK, icd = 40, effect = D.EFF_EXTRA, a = REVENGE, b = 1, c = 10000 },
        { on = D.ON_DODGE, icd = 40, effect = D.EFF_EXTRA, a = REVENGE, b = 1, c = 10000 },
      } },
    { id = 23925, kind = S, family = PROTECTION, rarity = UNCOMMON, icon = 134951, abilities = { SHIELD_SLAM } },
    -- Thunder Clap's talent: +30% Thunder Clap damage per pick.
    { id = C_THUNDER_CLAP, kind = T, family = PROTECTION, icon = 136105, maxPicks = 2, needsCard = C_REVENGE,
      mods = { { stat = D.M_DAMAGE, tag = CLAP, value = 3000 } } },
    { id = 12809, kind = S, family = PROTECTION, rarity = UNCOMMON, icon = 132325, abilities = { CONCUSSION } },
    { id = 2565, kind = S, family = PROTECTION, icon = 132110, maxRank = 1, abilities = { SHIELD_BLOCK } },
    { id = 355, kind = S, family = PROTECTION, icon = 136080, maxRank = 1, abilities = { TAUNT } },
    { id = 12797, kind = T, family = PROTECTION, rarity = UNCOMMON, icon = 132353, maxPicks = 2,
      needsCard = C_REVENGE, mods = { { stat = D.M_DAMAGE, tag = REVENGE_T, value = 6000 } } },
    { id = 12298, kind = T, family = PROTECTION, icon = 134952,
      mods = { { stat = D.M_BLOCK, value = 500 } },
      triggers = { { on = D.ON_BLOCK, effect = D.EFF_COUNTER, a = RAGE, b = 5 } } },
    { id = 16538, kind = T, family = PROTECTION, icon = 134950, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, value = 1000 } } },
    { id = 12287, kind = T, family = PROTECTION, icon = 132326, needsCard = C_REVENGE,
      mods = { { stat = D.M_HASTE, tag = CLAP, value = 5000 } } },
    { id = 7386, kind = T, family = PROTECTION, rarity = UNCOMMON, icon = 132363,
      triggers = { { on = D.ON_HIT, tag = MELEE, noEcho = 1, effect = D.EFF_STATUS, a = SUNDER } } },
    -- Tree-gated: Shield Bash, Vanguard's Charge for Protection builds
    -- (Charge's twin: the same icon, and each excludes the other), Last
    -- Stand.
    { id = 1672, kind = S, family = PROTECTION, rarity = RARE, icon = 132357, node = 12,
      abilities = { SHIELD_BASH, BASH_HIT } },
    { id = 1310317, kind = S, family = PROTECTION, rarity = RARE, icon = 132337, maxRank = 1, node = 13,
      excludes = { C_CHARGE }, abilities = { CHARGE_V },
      triggers = { { on = D.ON_CAST, ability = CHARGE_V, effect = D.EFF_COUNTER, a = RAGE, b = 15 } } },
    { id = 12975, kind = S, family = PROTECTION, rarity = RARE, icon = 135871, maxRank = 1, node = 14,
      abilities = { LAST_STAND },
      triggers = {
        { on = D.ON_CAST, ability = LAST_STAND, effect = D.EFF_HEAL, a = 800 },
      } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Mocking Banner after any
  -- ultimate. Nodes 2, 3, 4, 7, 8, 9, 12, 13 and 14 open cards for the
  -- draft. An ultimate's node owns its parts: the Bladestorm pulse, the
  -- Challenging Shout silence and counter-strike.
  tree = {
    { id = 1, branch = ARMS, cost = 1, icon = 236303, ultimate = ULT_BS, abilities = { BS_PULSE } },
    { id = 2, branch = ARMS, cost = 2, icon = 132397, after = { 1 } },
    { id = 3, branch = ARMS, cost = 2, icon = 132346, after = { 2 } },
    { id = 4, branch = ARMS, cost = 3, icon = 132342, after = { 3 } },
    -- Unending Storm: Bladestorm lasts 8 s and Rends what it hits.
    { id = 5, branch = ARMS, cost = 3, icon = 236303, after = { 4 }, abilities = { BS_REND },
      mods = { { stat = D.M_BUFF_DURATION, tag = BLADESTORM, value = 3334 } } },
    { id = 6, branch = FURY, cost = 1, icon = 132109, ultimate = ULT_RECK,
      triggers = { { on = D.ON_CAST, ability = ULT_RECK, effect = D.EFF_BUFF, a = RECK_LEECH } } },
    { id = 7, branch = FURY, cost = 2, icon = 132215, after = { 6 } },
    { id = 8, branch = FURY, cost = 2, icon = 135727, after = { 7 } },
    { id = 9, branch = FURY, cost = 3, icon = 136009, after = { 8 } },
    -- Unchained Fury: Recklessness lasts 20 s and no longer raises the
    -- damage the tower takes.
    { id = 10, branch = FURY, cost = 3, icon = 132109, after = { 9 },
      mods = { { stat = D.M_BUFF_DURATION, tag = RECKLESS, value = 3334 } },
      triggers = { { on = D.ON_CAST, ability = ULT_RECK, effect = D.EFF_BUFF, a = UNCHAINED_BUFF } } },
    -- During Challenging Shout every melee attacker takes a counter-strike.
    { id = 11, branch = PROTECTION, cost = 1, icon = 132091, ultimate = ULT_SHOUT,
      abilities = { SHOUT_SILENCE, SHOUT_COUNTER },
      triggers = { { on = D.ON_HIT_TAKEN, buff = SHOUT_BUFF, effect = D.EFF_EXTRA, a = SHOUT_COUNTER, b = 1,
        c = 10000 } } },
    { id = 12, branch = PROTECTION, cost = 2, icon = 132357, after = { 11 } },
    { id = 13, branch = PROTECTION, cost = 2, icon = 132337, after = { 12 } },
    { id = 14, branch = PROTECTION, cost = 3, icon = 135871, after = { 13 } },
    -- Rallying Shout: Challenging Shout lasts 15 s, its counter-strikes
    -- deal half again as much, and the banner stands 17.5 s. With a 20 s
    -- banner the Protection build won a third of its runs at keystone 5,
    -- over that level's band (docs/classes/warrior.md, Tree).
    { id = 15, branch = PROTECTION, cost = 3, icon = 132091, after = { 14 },
      mods = { { stat = D.M_BUFF_DURATION, tag = SHOUT, value = 5000 }, { stat = D.M_LIFE, tag = PLACE, value = 7500 } },
      triggers = { { on = D.ON_HIT_TAKEN, buff = SHOUT_BUFF, effect = D.EFF_EXTRA, a = SHOUT_COUNTER, b = 1,
        c = 5000 } } },
    { id = 16, cost = 2, icon = 132483, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.WARRIOR = Content.warrior

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. A stance is a state of the tower, shown on its badge. Area
-- flashes are keyed by ability id.
Content.addVisuals("WARRIOR", {
  [K_BANNER] = { r = 190, g = 40, b = 40, size = 3 },
}, {
  [BANNER_TAUNT] = { r = 190, g = 40, b = 40 },
  [BS_PULSE] = { r = 200, g = 200, b = 210 },
  [BS_REND] = { r = 160, g = 30, b = 30 },
  [WHIRLWIND] = { r = 210, g = 190, b = 160 },
  [SWEEP_AREA] = { r = 190, g = 170, b = 150 },
  [PIERCING_HOWL] = { r = 150, g = 150, b = 190 },
  [THUNDER_CLAP] = { r = 120, g = 160, b = 230 },
  [LAST_STAND] = { r = 230, g = 200, b = 120 },
  [SHOUT_SILENCE] = { r = 220, g = 60, b = 40 },
  [REVENGE] = { r = 210, g = 150, b = 90 },
})
