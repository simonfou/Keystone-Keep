local addonName, ns = ...

-- The Paladin: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its waves and rules (Content/Roster.lua). Distances
-- are in arena units, times in ticks (20 per second), powers in basis
-- points of the class unit (40, one rank-1 Holy Strike). Card ids are spell
-- ids and icons are file ids; card names and faces live in the locale table
-- under CARD_<id> and CARD_<id>_FACE, outside the hashed content.
-- docs/classes/paladin.md lists where the content approximates the design.
-- Ids come from block 2 (2001-2999, docs/classes.md): abilities 2001-2399,
-- statuses 2400-2449, buffs 2450-2499, counters 2500-2549, wards 2600-2699,
-- kinds 2800-2999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, MELEE, ULT, SWING, PLACE = D.TAG_SPELL, D.TAG_MELEE, D.TAG_ULT, D.TAG_SWING, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL. JUDGE: Judgement and every Seal's
-- judgement, for the cards that speed or stretch them. LIGHT: Holy Shock
-- and Exorcism, the cooldowns Seal of Wisdom and Illumination shorten.
-- WRATH, BULWARK and AVENGING tag one ultimate each, for the nodes that
-- raise it. FURY_T: the Seal of Fury shield and the chance of its gains;
-- HSHIELD: Holy Shield's hits.
local JUDGE, SHOCK_T, EXO, CONSEC = 4096, 8192, 16384, 32768
local HOJ_T, HOW, WRATH, BULWARK = 65536, 131072, 262144, 524288
local AVENGING, FURY_T, HSHIELD, LIGHT = 1048576, 2097152, 4194304, 8388608
-- Class-local marks: Light's Vigil, Glimmer of Light, and Judged (Seal of
-- Fury's judgement and Righteous Fury).
local MARK_VIGIL, MARK_GLIMMER, MARK_JUDGED = 1, 2, 4
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local STRONGEST = { filter = D.F_ANY, score = D.S_HPMAX }
local FARTHEST = { filter = D.F_ANY, score = D.S_FARTHEST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }
-- The nearest enemy that stands: at the ring, where every enemy of the
-- roster ends, or stopped to cast; never one walking in, nor one held
-- by a stun. What the Paladin acts on beyond its reach has its frame on
-- the board: a caster mid-cast (its cast bar), an elite or a boss.
-- Judgement alone goes further (see the kit).
local STANDING = { filter = D.F_NOMARK, score = D.S_NEAREST, param = D.MARK_WALKING, nomark = D.MARK_HELD }
local FARTHEST_STANDING = { filter = D.F_NOMARK, score = D.S_FARTHEST, param = D.MARK_WALKING, nomark = D.MARK_HELD }
local STRONGEST_STANDING = { filter = D.F_NOMARK, score = D.S_HPMAX, param = D.MARK_WALKING, nomark = D.MARK_HELD }
local STRONGEST_ELITE = { filter = D.F_ELITE, score = D.S_HPMAX }
local STRONGEST_CASTING = { filter = D.F_MARK, score = D.S_HPMAX, param = D.MARK_CASTING }
local JUDGED_FIRST = { filter = D.F_MARK, score = D.S_NEAREST, param = MARK_JUDGED }
local CASTING_FIRST = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING }

-- Abilities: the kit and the ultimates' parts.
local JUDGEMENT, HOLY_STRIKE, HOJ, LIGHTS_HAMMER, HAMMER_PULSE = 2001, 2002, 2003, 2004, 2005
local ULT_WRATH, ULT_BULWARK, BULWARK_BURST, ULT_AW = 2006, 2007, 2008, 2009
local TWIN_VIGIL, HALLOWED_PULSE = 2010, 2012
-- The Seals' judgements and strikes.
local JUDGE_RIGHT, RIGHT_HIT, JUDGE_FURY, FURY_HIT, JUDGE_COMMAND = 2020, 2021, 2022, 2023, 2024
local COMMAND_HIT, JUDGE_CRUSADER, JUDGE_JUSTICE, JUSTICE_STUN, JUDGE_WISDOM = 2025, 2026, 2027, 2028, 2029
-- Holy.
local HOLY_SHOCK, LIGHTS_VIGIL, EXORCISM, FAVOR, GLIMMER_BURST = 2040, 2041, 2042, 2043, 2044
-- Protection.
local CONSECRATION, CONSEC_FIRST, HS_CAST, HS_HIT, RET_AURA_HIT = 2060, 2061, 2062, 2063, 2064
local RIGHTEOUS_HAMMER, AVENGERS_SHIELD, FURY_NOVA, RF_MARK, RF_TARGET = 2065, 2066, 2067, 2068, 2069
-- Retribution.
local HAMMER_OF_WRATH, DIVINE_STORM = 2080, 2081
-- Statuses, buffs, counters.
local VIGIL_MARK, VIGIL2, GLIMMER, JUDGED = 2400, 2401, 2403, 2404
local CRUSADER_AMP, HALLOWED_AMP = 2405, 2406
local FURY_SHIELD, FAVOR_BUFF, HS_BUFF, BULWARK_SHIELD, AW_BUFF = 2450, 2451, 2452, 2453, 2454
local ART_BUFF, VENGEANCE_BUFF, TWIST_BUFF = 2455, 2456, 2457
local SWIFT, RECKONING, BULWARK_STORE = 2500, 2501, 2502
-- Wards: Light's Hammer, then the Seal slot's six Seals.
local W_HAMMER, W_RIGHT, W_FURY, W_COMMAND, W_CRUSADER, W_JUSTICE, W_WISDOM = 2600, 2601, 2602, 2603, 2604, 2605, 2606
-- Content kinds: the tower's, Light's Hammer's and the Seals'.
local K_TOWER, K_HAMMER, K_RIGHT, K_FURY, K_COMMAND = 2800, 2801, 2802, 2803, 2804
local K_CRUSADER, K_JUSTICE, K_WISDOM = 2805, 2806, 2807

-- Cards, by spell id.
local C_HOLY_SHOCK, C_EXORCISM, C_FURY, C_COMMAND = 1311606, 879, 1311649, 20375

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE = 2, 3
local HOLY, PROTECTION, RETRIBUTION = 1, 2, 3

-- A Seal's effect on each Holy Strike hit; with twist 1, its copy for
-- the swing after a Judgement under Twist of Light. chanceTag: the tag
-- whose chance modifiers raise its chance.
local function onSwing(effect, a, b, c, chance, twist, chanceTag)
  local buff = 0
  if twist == 1 then buff = TWIST_BUFF end
  return { on = D.ON_HIT, ability = HOLY_STRIKE, chance = chance, buff = buff, effect = effect, a = a, b = b, c = c,
    chanceTag = chanceTag }
end
-- A Seal's judgement, fired at Judgement's target.
local function judges(id)
  return { on = D.ON_CAST, ability = JUDGEMENT, effect = D.EFF_EXTRA, a = id, b = 1, c = 10000 }
end

Content.paladin = {
  rules = Content.roster.rules,
  unit = 40,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Plate: more Armor than the mail towers (40 to 50), and health
    -- sized to stand in the swarm at the ring, where every body that
    -- reaches the tower costs at least 1 health a hit and a Skip heals
    -- nothing; 5% dodge, as every character has.
    hp = 1700, armor = 60,
    mods = { { stat = D.M_DODGE, value = 500 } },
    -- The base attack first. With no enemy in its reach the swing waits:
    -- nothing fills it. Consecration, a spell every Paladin learns, is
    -- the kit's ring clear.
    abilities = { HOLY_STRIKE, JUDGEMENT, HOJ, CONSECRATION, CONSEC_FIRST },
    -- The placeable and the ultimates come from the tree.
    placeable = LIGHTS_HAMMER,
    spellSlots = 5,
    -- The Seal slot starts with Seal of Righteousness.
    totems = { W_RIGHT },
  },
  abilities = {
    -- The kit: Holy Strike, Judgement, Hammer of Justice, Consecration,
    -- Light's Hammer and the ultimates' parts. Holy Strike is the base
    -- attack. Judgement deals nothing itself: each Seal answers its cast
    -- with a judgement of its own. A casting enemy first, else an elite
    -- or a boss, else the enemy with the most health within 60, walking
    -- in or not: the tower's one answer at range to a tough enemy that
    -- shows no cast bar or frame. With none, it waits.
    { id = HOLY_STRIKE, act = D.ACT_STRIKE, cd = 16, range = 24, school = D.HOLY, tags = MELEE + SWING,
      power = 10000, sel = { NEAREST } },
    { id = JUDGEMENT, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.HOLY, tags = JUDGE, power = 0,
      sel = { CASTING_FIRST, ELITE_FIRST, STRONGEST } },
    { id = HOJ, act = D.ACT_INTERRUPT, cd = 300, range = 60, school = D.HOLY, tags = HOJ_T, stunTicks = 40 },
    { id = LIGHTS_HAMMER, act = D.ACT_PLACE, cd = 1200, range = 80, school = D.HOLY, tags = PLACE, ward = W_HAMMER },
    { id = HAMMER_PULSE, act = D.ACT_AREA, cd = 40, radius = 20, school = D.HOLY, tags = PLACE, power = 3000,
      slowBp = 5000, slowTicks = 40 },
    -- Holy Wrath: every enemy at once, stunned, double on Undead and
    -- Demons.
    { id = ULT_WRATH, act = D.ACT_FIELD, cd = 1, school = D.HOLY, tags = SPELL + ULT + WRATH, power = 60000,
      rankOf = HOLY_SHOCK, vsMark = D.MARK_UNHOLY, vsBp = 10000, stunTicks = 40 },
    -- Templar's Bulwark: a shield of the tower's base health; broken or
    -- run out, it bursts on every enemy for 300% of Holy Strike plus all
    -- it absorbed.
    { id = ULT_BULWARK, act = D.ACT_BUFF, cd = 1, school = D.HOLY, tags = ULT, buff = BULWARK_SHIELD },
    { id = BULWARK_BURST, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.HOLY, tags = ULT + BULWARK,
      power = 30000, rankOf = HOLY_STRIKE, addCounter = BULWARK_STORE },
    { id = ULT_AW, act = D.ACT_BUFF, cd = 1, school = D.HOLY, tags = ULT, buff = AW_BUFF },
    -- Twin Vigil's second mark, a tick after Light's Vigil, within 28:
    -- on the strongest elite or boss without one, else on the strongest
    -- enemy without one that no stun holds.
    { id = TWIN_VIGIL, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 28, school = D.HOLY, power = 0,
      status = VIGIL2, sel = { { filter = D.F_ELITE, score = D.S_HPMAX, nomark = MARK_VIGIL },
        { filter = D.F_NOMARK, score = D.S_HPMAX, param = MARK_VIGIL, hold = 1 } } },
    -- Hallowed Hammer: every enemy under the hammer takes more Holy damage
    -- until its next pulse.
    { id = HALLOWED_PULSE, act = D.ACT_AREA, cd = 40, radius = 20, school = D.HOLY, tags = PLACE, power = 0,
      status = HALLOWED_AMP },

    -- The Seals: each one's judgement, and its strike on Holy Strike hits.
    { id = JUDGE_RIGHT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, tags = SPELL + JUDGE,
      power = 30000, sel = { NEAREST } },
    { id = RIGHT_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, power = 2500,
      sel = { NEAREST } },
    { id = JUDGE_FURY, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, tags = SPELL + JUDGE,
      power = 15000, status = JUDGED, slowBp = 5000, slowTicks = 160, sel = { NEAREST } },
    { id = FURY_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, power = 2000,
      sel = { NEAREST } },
    { id = JUDGE_COMMAND, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY,
      tags = SPELL + JUDGE, power = 45000, vsMark = D.MARK_STUNNED, vsBp = 10000, sel = { NEAREST } },
    { id = COMMAND_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, power = 7000,
      sel = { NEAREST } },
    { id = JUDGE_CRUSADER, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY,
      tags = SPELL + JUDGE, power = 30000, status = CRUSADER_AMP, sel = { NEAREST } },
    -- Judgement of Justice stuns as a strike, so it also stops a cast.
    { id = JUDGE_JUSTICE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY,
      tags = SPELL + JUDGE, power = 30000, stunTicks = 40, sel = { NEAREST } },
    { id = JUSTICE_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, power = 0,
      stunTicks = 40, sel = { NEAREST } },
    { id = JUDGE_WISDOM, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY,
      tags = SPELL + JUDGE, power = 30000, sel = { NEAREST } },

    -- Holy. Its spells reach 60 and act there only on what shows why on
    -- the board: a caster mid-cast (its cast bar), an elite or a boss
    -- (its frame); with none, an enemy that stands at
    -- the ring, else they wait. Holy Shock takes a Vigil-marked enemy
    -- first (the mark goes only on an elite, a boss or an enemy at the
    -- ring), else the nearest caster mid-cast, else the farthest enemy
    -- at the ring; an elite walking in is its target once marked.
    { id = HOLY_SHOCK, act = D.ACT_STRIKE, cd = 100, range = 60, school = D.HOLY, tags = SPELL + LIGHT + SHOCK_T,
      power = 45000, vsMark = MARK_VIGIL, vsBp = 15000,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = MARK_VIGIL }, CASTING_FIRST, FARTHEST_STANDING } },
    -- One mark at a time, on the strongest elite or boss, else on the
    -- strongest enemy at the ring that no stun holds. A caster's cast bar
    -- ends before the mark does, so a caster mid-cast never draws it.
    { id = LIGHTS_VIGIL, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.HOLY, power = 0, status = VIGIL_MARK,
      sel = { STRONGEST_ELITE,
        { filter = D.F_NOMARK, score = D.S_HPMAX, param = D.MARK_WALKING, nomark = D.MARK_CASTING, hold = 1 } } },
    -- The strongest caster mid-cast, else the strongest elite or boss,
    -- else the strongest enemy at the ring; a sure crit on Undead and
    -- Demons.
    { id = EXORCISM, act = D.ACT_STRIKE, cd = 200, range = 60, school = D.HOLY, tags = SPELL + LIGHT + EXO,
      power = 60000, critMark = D.MARK_UNHOLY, sel = { STRONGEST_CASTING, STRONGEST_ELITE, STRONGEST_STANDING } },
    { id = FAVOR, act = D.ACT_BUFF, cd = 400, school = D.HOLY, buff = FAVOR_BUFF },
    -- Glimmer of Light: the 3 nearest Glimmered enemies within 28, at
    -- each Shock.
    { id = GLIMMER_BURST, act = D.ACT_AREA, passive = 1, cd = 1, radius = 28, cap = 3, school = D.HOLY,
      tags = SPELL, power = 12500, rankOf = HOLY_SHOCK, sel = { { filter = D.F_MARK, param = MARK_GLIMMER } } },

    -- Consecration: a pulse every second around the tower, and every 8 s
    -- a second one on the 4 nearest.
    { id = CONSECRATION, act = D.ACT_AREA, cd = 20, radius = 28, school = D.HOLY, tags = SPELL + CONSEC,
      power = 2500 },
    { id = CONSEC_FIRST, act = D.ACT_AREA, cd = 160, radius = 28, cap = 4, school = D.HOLY, tags = SPELL + CONSEC,
      power = 2500 },

    -- Protection. Holy Shield: raised once an enemy stands at the ring.
    { id = HS_CAST, act = D.ACT_BUFF, cd = 200, school = D.HOLY, buff = HS_BUFF, crowdRadius = 20, minTargets = 1 },
    { id = HS_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, tags = SPELL + HSHIELD,
      power = 15000, sel = { NEAREST } },
    { id = RET_AURA_HIT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, power = 4000,
      sel = { NEAREST } },
    -- Hammer of the Righteous: a weapon strike within 16 and its splash
    -- of 12, so every hit lands within 28.
    { id = RIGHTEOUS_HAMMER, act = D.ACT_STRIKE, cd = 120, range = 16, school = D.HOLY, tags = MELEE, power = 15000,
      splash = 12, splashBp = 10000, cap = 3, vsMark = MARK_JUDGED, vsBp = 3000, sel = { JUDGED_FIRST, NEAREST } },
    -- Avenger's Shield: a casting enemy first, else an elite or a boss,
    -- else the nearest at the ring; each target is silenced. A throw at
    -- the ring bounces within 14, so it stays within 28.
    { id = AVENGERS_SHIELD, act = D.ACT_CHAIN, cd = 300, range = 60, school = D.HOLY, tags = SPELL, power = 20000,
      jumps = 3, jumpRange = 14, vsMark = MARK_JUDGED, vsBp = 3000, lockTicks = 60,
      sel = { CASTING_FIRST, ELITE_FIRST, STANDING } },
    { id = FURY_NOVA, act = D.ACT_AREA, passive = 1, cd = 1, radius = 28, school = D.HOLY, tags = SPELL,
      power = 40000 },
    -- Righteous Fury: Judgement's target, then the 2 nearest unjudged
    -- enemies around it that stand (at the ring or mid-cast, never one
    -- walking in), before the Seal's judgement lands. The target is
    -- judged first, so the area never counts it.
    { id = RF_TARGET, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.HOLY, tags = JUDGE, power = 0,
      status = JUDGED, slowBp = 5000, slowTicks = 160, sel = { NEAREST } },
    { id = RF_MARK, act = D.ACT_AREA, passive = 1, cd = 1, radius = 20, cap = 2, origin = D.ORIGIN_TARGET,
      school = D.HOLY, tags = JUDGE, power = 0, status = JUDGED, slowBp = 5000, slowTicks = 160,
      sel = { { filter = D.F_LACKS, param = JUDGED, nomark = D.MARK_WALKING } } },

    -- Retribution. Hammer of Wrath: among the enemies under 20% that do
    -- not walk in (at the ring, mid-cast or held by a stun), the one
    -- lowest in health share; while Avenging Wrath or the Art of War is
    -- up, any enemy that stands and no stun holds.
    { id = HAMMER_OF_WRATH, act = D.ACT_STRIKE, cd = 120, range = 60, school = D.HOLY, tags = SPELL + HOW,
      power = 30000, sel = { { filter = D.F_MARK, score = D.S_HPLOW, param = D.MARK_LOW, nomark = D.MARK_WALKING },
        { filter = D.F_NOMARK, score = D.S_HPLOW, param = D.MARK_WALKING, nomark = D.MARK_HELD, buff = AW_BUFF },
        { filter = D.F_NOMARK, score = D.S_HPLOW, param = D.MARK_WALKING, nomark = D.MARK_HELD, buff = ART_BUFF } } },
    { id = DIVINE_STORM, act = D.ACT_AREA, cd = 200, radius = 24, school = D.HOLY, tags = MELEE, power = 12000 },
  },
  statuses = {
    -- Light's Vigil: a mark the next Holy Shock spends.
    { id = VIGIL_MARK, duration = 600, school = D.HOLY, mark = MARK_VIGIL, charges = 1, unique = 1 },
    { id = VIGIL2, duration = 600, school = D.HOLY, mark = MARK_VIGIL, charges = 1, unique = 1 },
    { id = GLIMMER, duration = 300, school = D.HOLY, mark = MARK_GLIMMER },
    { id = JUDGED, duration = 160, school = D.HOLY, mark = MARK_JUDGED },
    -- Judgement of the Crusader: +20% Holy damage taken.
    { id = CRUSADER_AMP, duration = 800, school = D.HOLY, takenBp = 2000, takenSchool = D.HOLY },
    -- Hallowed Hammer: +20% Holy damage taken, until the next pulse.
    { id = HALLOWED_AMP, duration = 41, school = D.HOLY, takenBp = 2000, takenSchool = D.HOLY },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    -- Seal of Fury's shield, 10% of the tower's health at most.
    { id = FURY_SHIELD, duration = 600, shield = 1, shieldBp = 1000, tags = FURY_T },
    { id = FAVOR_BUFF, duration = 400, charges = 1, consumeTag = SHOCK_T,
      mods = { { stat = D.M_CRIT, tag = SHOCK_T, value = 10000 } } },
    { id = HS_BUFF, duration = 200, charges = 4, spendOn = D.ON_BLOCK, mods = { { stat = D.M_BLOCK, value = 3000 } } },
    { id = BULWARK_SHIELD, duration = 160, ultimate = 1, tags = BULWARK, shield = 1, shieldBp = 10000,
      store = BULWARK_STORE, endAbility = BULWARK_BURST },
    -- Avenging Wrath: +30% damage, Judgement every second.
    { id = AW_BUFF, duration = 260, ultimate = 1, tags = AVENGING, cdTo = 20, cdTag = JUDGE,
      mods = { { stat = D.M_DAMAGE, value = 3000 } } },
    { id = ART_BUFF, duration = 400, charges = 1, consumeTag = HOW },
    { id = VENGEANCE_BUFF, duration = 600, stackCap = 3, mods = { { stat = D.M_DAMAGE, value = 500 } } },
    { id = TWIST_BUFF, duration = 160, charges = 1, consumeTag = SWING },
  }, Shared.buffs),
  counters = {
    { id = SWIFT, cap = 3 },
    { id = RECKONING, cap = 4 },
    -- What Templar's Bulwark absorbed, the tower's base health at most.
    { id = BULWARK_STORE, cap = 1700, store = 1 },
  },
  wards = {
    { id = W_HAMMER, kind = K_HAMMER, hpBp = 1000, life = 280, radius = 3, abilities = { HAMMER_PULSE } },
    -- The Seal slot (Earth): one Seal at a time. Each answers Judgement
    -- with its own judgement and adds its strike to Holy Strike's hits.
    { id = W_RIGHT, kind = K_RIGHT, hpBp = 1000, elem = D.EARTH, abilities = { JUDGE_RIGHT, RIGHT_HIT },
      triggers = { judges(JUDGE_RIGHT), onSwing(D.EFF_EXTRA, RIGHT_HIT, 1, 10000),
        onSwing(D.EFF_EXTRA, RIGHT_HIT, 1, 10000, nil, 1) } },
    -- 7.5% of swings also add 1 to the Fury shield: every body at the
    -- ring costs at least 1 health a hit, so each point of shield is a
    -- hit the tower does not take. Sacred Duty raises that chance.
    { id = W_FURY, kind = K_FURY, hpBp = 1000, elem = D.EARTH, abilities = { JUDGE_FURY, FURY_HIT },
      triggers = { judges(JUDGE_FURY), onSwing(D.EFF_EXTRA, FURY_HIT, 1, 10000),
        onSwing(D.EFF_EXTRA, FURY_HIT, 1, 10000, nil, 1), onSwing(D.EFF_SHIELD, FURY_SHIELD, 250, nil, 750, 0, FURY_T),
        onSwing(D.EFF_SHIELD, FURY_SHIELD, 250, nil, 750, 1, FURY_T) } },
    { id = W_COMMAND, kind = K_COMMAND, hpBp = 1000, elem = D.EARTH, abilities = { JUDGE_COMMAND, COMMAND_HIT },
      triggers = { judges(JUDGE_COMMAND), onSwing(D.EFF_EXTRA, COMMAND_HIT, 1, 10000, 3500),
        onSwing(D.EFF_EXTRA, COMMAND_HIT, 1, 10000, 3500, 1) } },
    -- Faster, weaker swings.
    { id = W_CRUSADER, kind = K_CRUSADER, hpBp = 1000, elem = D.EARTH, abilities = { JUDGE_CRUSADER },
      mods = { { stat = D.M_HASTE, tag = SWING, value = 4000 }, { stat = D.M_DAMAGE, tag = SWING, value = -2000 } },
      triggers = { judges(JUDGE_CRUSADER) } },
    { id = W_JUSTICE, kind = K_JUSTICE, hpBp = 1000, elem = D.EARTH, abilities = { JUDGE_JUSTICE, JUSTICE_STUN },
      triggers = { judges(JUDGE_JUSTICE), onSwing(D.EFF_EXTRA, JUSTICE_STUN, 1, 10000, 1000),
        onSwing(D.EFF_EXTRA, JUSTICE_STUN, 1, 10000, 1000, 1) } },
    -- Each proc takes 1 s off Holy Shock and Exorcism.
    { id = W_WISDOM, kind = K_WISDOM, hpBp = 1000, elem = D.EARTH, abilities = { JUDGE_WISDOM },
      triggers = { judges(JUDGE_WISDOM), onSwing(D.EFF_CUT, 0, 20, LIGHT, 2000),
        onSwing(D.EFF_CUT, 0, 20, LIGHT, 2000, 1) } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- The kit: Holy Strike, Consecration and Seal of Righteousness are
    -- owned from the start, for their Rank cards. The six Seals share one
    -- rank, so a change of Seal costs none.
    { id = 679, kind = S, kit = 1, icon = 626003, abilities = { HOLY_STRIKE } },
    { id = 26573, kind = S, kit = 1, icon = 135926, abilities = { CONSECRATION, CONSEC_FIRST } },
    { id = 21084, kind = S, kit = 1, icon = 132325, ward = W_RIGHT, maxRank = 4 },

    -- Holy.
    { id = C_HOLY_SHOCK, kind = S, family = HOLY, starter = 1, icon = 135972, abilities = { HOLY_SHOCK } },
    -- A Shock on a marked enemy is ready again at once.
    { id = 1310911, kind = S, family = HOLY, rarity = UNCOMMON, icon = 236256, needsCard = C_HOLY_SHOCK,
      maxRank = 1, abilities = { LIGHTS_VIGIL },
      triggers = { { on = D.ON_HIT, ability = HOLY_SHOCK, mark = MARK_VIGIL, effect = D.EFF_RESET, a = HOLY_SHOCK } } },
    { id = C_EXORCISM, kind = S, family = HOLY, icon = 135903, abilities = { EXORCISM } },
    { id = 20166, kind = S, icon = 135960, ward = W_WISDOM, maxRank = 4 },
    { id = 5923, kind = T, family = HOLY, icon = 135938, maxPicks = 2,
      mods = { { stat = D.M_CRIT, tag = SHOCK_T, value = 1000 }, { stat = D.M_CRIT, tag = SWING, value = 1000 } } },
    { id = 20210, kind = T, family = HOLY, rarity = UNCOMMON, icon = 135913, needsCard = C_HOLY_SHOCK,
      triggers = { { on = D.ON_CRIT, tag = LIGHT, effect = D.EFF_CUT, a = HOLY_SHOCK, b = 20 } } },
    { id = 20216, kind = T, family = HOLY, rarity = RARE, icon = 135915, needsCard = C_HOLY_SHOCK,
      abilities = { FAVOR } },
    { id = 426065, kind = T, family = HOLY, rarity = UNCOMMON, icon = 236254, needsCard = C_EXORCISM,
      triggers = { { on = D.ON_CRIT, ability = HOLY_SHOCK, effect = D.EFF_CUT, a = EXORCISM, b = 60 } } },
    { id = 429144, kind = T, family = HOLY, rarity = UNCOMMON, icon = 135950, needsCard = C_EXORCISM,
      mods = { { stat = D.M_HASTE, tag = EXO, value = 10000 } } },
    { id = 1310904, kind = T, family = HOLY, icon = 135918,
      mods = { { stat = D.M_ARMOR_PEN, tag = SPELL, school = D.HOLY, value = 3000 } } },
    -- Tree-gated: Glimmer of Light. Each Shock hit leaves a Glimmer, and
    -- each Shock bursts on the Glimmered.
    { id = 287268, kind = T, family = HOLY, rarity = RARE, icon = 1360764, node = 2, needsCard = C_HOLY_SHOCK,
      abilities = { GLIMMER_BURST },
      triggers = {
        { on = D.ON_HIT, ability = HOLY_SHOCK, effect = D.EFF_STATUS, a = GLIMMER },
        { on = D.ON_CAST, ability = HOLY_SHOCK, effect = D.EFF_EXTRA, a = GLIMMER_BURST, b = 1, c = 10000 },
      } },

    -- Protection.
    { id = C_FURY, kind = S, family = PROTECTION, starter = 1, icon = 135957, ward = W_FURY, maxRank = 4 },
    -- Each block while it is up strikes the attacker.
    { id = 20925, kind = S, family = PROTECTION, rarity = UNCOMMON, icon = 135880, abilities = { HS_CAST, HS_HIT },
      triggers = { { on = D.ON_BLOCK, buff = HS_BUFF, effect = D.EFF_EXTRA, a = HS_HIT, b = 1, c = 10000 } } },
    { id = 7294, kind = S, family = PROTECTION, icon = 135873, abilities = { RET_AURA_HIT },
      triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_EXTRA, a = RET_AURA_HIT, b = 1, c = 10000 } } },
    { id = 407632, kind = S, family = PROTECTION, rarity = UNCOMMON, icon = 236253, abilities = { RIGHTEOUS_HAMMER } },
    { id = 1314103, kind = T, family = PROTECTION, rarity = UNCOMMON, icon = 135960, needsCard = C_FURY,
      abilities = { FURY_NOVA },
      triggers = { { on = D.ON_BREAK, buff = FURY_SHIELD, effect = D.EFF_EXTRA, a = FURY_NOVA, b = 1, c = 10000 } } },
    { id = 20468, kind = T, family = PROTECTION, icon = 135962, needsCard = C_FURY, abilities = { RF_TARGET, RF_MARK },
      triggers = {
        { on = D.ON_CAST, ability = JUDGEMENT, effect = D.EFF_EXTRA, a = RF_TARGET, b = 1, c = 10000 },
        { on = D.ON_CAST, ability = JUDGEMENT, effect = D.EFF_EXTRA, a = RF_MARK, b = 1, c = 10000 },
      } },
    -- Up to 4 stored swings. A Holy Strike hit releases one, whose hit
    -- releases the next, down to the trigger depth: 3 per swing.
    { id = 20177, kind = T, family = PROTECTION, rarity = UNCOMMON, icon = 135882,
      triggers = {
        { on = D.ON_HIT_TAKEN, chance = 1000, effect = D.EFF_COUNTER, a = RECKONING, b = 1 },
        { on = D.ON_HIT, ability = HOLY_STRIKE, effect = D.EFF_ZAP, a = RECKONING, b = HOLY_STRIKE },
      } },
    -- Sacred Duty: 2 more swings in 10 add to the Fury shield, a pick.
    { id = 1224697, kind = T, family = PROTECTION, icon = 135896, maxPicks = 2, needsCard = C_FURY,
      mods = { { stat = D.M_CHANCE, tag = FURY_T, value = 2000 } } },
    -- Tree-gated: Avenger's Shield.
    { id = 31935, kind = S, family = PROTECTION, rarity = RARE, icon = 135874, node = 7,
      abilities = { AVENGERS_SHIELD } },

    -- Retribution.
    { id = C_COMMAND, kind = S, family = RETRIBUTION, starter = 1, icon = 132347, ward = W_COMMAND, maxRank = 4 },
    { id = 21082, kind = S, icon = 135924, ward = W_CRUSADER, maxRank = 4 },
    { id = 20164, kind = S, icon = 135971, ward = W_JUSTICE, maxRank = 4 },
    { id = 24275, kind = S, family = RETRIBUTION, rarity = UNCOMMON, icon = 132326, abilities = { HAMMER_OF_WRATH } },
    { id = 407778, kind = S, family = RETRIBUTION, rarity = UNCOMMON, icon = 236250, abilities = { DIVINE_STORM } },
    { id = 25956, kind = T, family = RETRIBUTION, icon = 135959, maxPicks = 2,
      mods = { { stat = D.M_HASTE, tag = JUDGE, value = 2500 } } },
    { id = 1310994, kind = T, family = RETRIBUTION, icon = 236258,
      triggers = { { on = D.ON_CAST, ability = HOLY_STRIKE, effect = D.EFF_READY, a = SWIFT, b = 1, c = JUDGEMENT } } },
    { id = 1311087, kind = T, family = RETRIBUTION, icon = 135278,
      mods = { { stat = D.M_DAMAGE, tag = SWING, value = 2000 }, { stat = D.M_DURATION, tag = JUDGE, value = 10000 } } },
    { id = 20049, kind = T, family = RETRIBUTION, rarity = UNCOMMON, icon = 132275,
      triggers = { { on = D.ON_CRIT, effect = D.EFF_BUFF, a = VENGEANCE_BUFF } } },
    { id = 20117, kind = T, family = RETRIBUTION, icon = 135957, maxPicks = 3,
      mods = { { stat = D.M_CRIT, tag = SWING, value = 500 } } },
    -- Tree-gated: Twist of Light.
    { id = 1310735, kind = T, family = RETRIBUTION, rarity = RARE, icon = 135878, node = 12,
      triggers = { { on = D.ON_CAST, ability = JUDGEMENT, effect = D.EFF_BUFF, a = TWIST_BUFF } } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Light's Hammer after any
  -- ultimate. Nodes 2, 7 and 12 open cards for the draft. An ultimate's
  -- node owns its parts: the Bulwark's burst.
  tree = {
    { id = 1, branch = HOLY, cost = 1, icon = 135902, ultimate = ULT_WRATH },
    { id = 2, branch = HOLY, cost = 2, icon = 1360764, after = { 1 } },
    -- Twin Vigil: a second mark, a tick after each Light's Vigil.
    { id = 3, branch = HOLY, cost = 2, icon = 236256, after = { 2 }, abilities = { TWIN_VIGIL },
      triggers = { { on = D.ON_CAST, ability = LIGHTS_VIGIL, effect = D.EFF_LATER, a = TWIN_VIGIL, b = 1,
        c = 10000 } } },
    -- Wrath of the Light: +50% Holy Wrath, which readies Holy Shock; each
    -- Holy Shock hit heals the tower 0.3% of its health.
    { id = 4, branch = HOLY, cost = 3, icon = 135902, after = { 3 },
      mods = { { stat = D.M_DAMAGE, tag = WRATH, value = 5000 } },
      triggers = { { on = D.ON_CAST, ability = ULT_WRATH, effect = D.EFF_RESET, a = HOLY_SHOCK },
        { on = D.ON_HIT, ability = HOLY_SHOCK, effect = D.EFF_HEAL, a = 30 } } },
    -- Hallowed Hammer: Light's Hammer lasts 4 s longer, and Holy damage
    -- taken under it rises.
    { id = 5, branch = HOLY, cost = 3, icon = 135127, after = { 4 }, onWard = W_HAMMER, abilities = { HALLOWED_PULSE },
      mods = { { stat = D.M_LIFE, tag = PLACE, value = 2858 } } },
    { id = 6, branch = PROTECTION, cost = 1, icon = 236264, ultimate = ULT_BULWARK, abilities = { BULWARK_BURST } },
    -- Improved Hammer of Justice: every 10 s instead of 15.
    { id = 7, branch = PROTECTION, cost = 2, icon = 135874, after = { 6 },
      mods = { { stat = D.M_HASTE, tag = HOJ_T, value = 5000 } } },
    -- Templar's Oath: a 50% bigger shield, a 50% stronger burst.
    { id = 8, branch = PROTECTION, cost = 2, icon = 236264, after = { 7 },
      mods = { { stat = D.M_SHIELD, tag = BULWARK, value = 5000 }, { stat = D.M_DAMAGE, tag = BULWARK, value = 5000 } } },
    -- Blessed Ground: Consecration within 34, Light's Hammer 20% wider.
    { id = 9, branch = PROTECTION, cost = 3, icon = 135926, after = { 8 },
      mods = { { stat = D.M_RADIUS, tag = CONSEC, value = 2143 }, { stat = D.M_RADIUS, tag = PLACE, value = 2000 } } },
    -- Holy Bastion: +50% Holy Shield damage.
    { id = 10, branch = PROTECTION, cost = 3, icon = 135880, after = { 9 },
      mods = { { stat = D.M_DAMAGE, tag = HSHIELD, value = 5000 } } },
    { id = 11, branch = RETRIBUTION, cost = 1, icon = 135875, ultimate = ULT_AW },
    { id = 12, branch = RETRIBUTION, cost = 2, icon = 135878, after = { 11 } },
    -- Art of War: a Holy Strike crit lets the next Hammer of Wrath, within
    -- 20 s, hit any enemy that stands; the tower takes 8% less from each hit.
    { id = 13, branch = RETRIBUTION, cost = 2, icon = 236246, after = { 12 },
      triggers = { { on = D.ON_CRIT, ability = HOLY_STRIKE, effect = D.EFF_BUFF, a = ART_BUFF } },
      mods = { { stat = D.M_MITIGATION, value = 800 } } },
    -- Long Arm of the Law: Judgement reaches 80.
    { id = 14, branch = RETRIBUTION, cost = 3, icon = 135959, after = { 13 },
      mods = { { stat = D.M_RANGE, tag = JUDGE, value = 20 } } },
    -- Crusade: Avenging Wrath lasts 7 s longer, 20 s in all.
    { id = 15, branch = RETRIBUTION, cost = 3, icon = 135875, after = { 14 },
      mods = { { stat = D.M_BUFF_DURATION, tag = AVENGING, value = 5385 } } },
    { id = 16, cost = 2, icon = 135127, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.PALADIN = Content.paladin

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. A Seal is a state of the tower, not drawn. Area flashes are keyed
-- by ability id.
Content.addVisuals("PALADIN", {
  [K_TOWER] = { r = 240, g = 210, b = 120, size = 8 },
  [K_HAMMER] = { r = 255, g = 230, b = 140, size = 3 },
  [K_RIGHT] = { r = 240, g = 220, b = 150, size = 2, hidden = true },
  [K_FURY] = { r = 240, g = 140, b = 60, size = 2, hidden = true },
  [K_COMMAND] = { r = 220, g = 200, b = 90, size = 2, hidden = true },
  [K_CRUSADER] = { r = 250, g = 240, b = 200, size = 2, hidden = true },
  [K_JUSTICE] = { r = 200, g = 200, b = 230, size = 2, hidden = true },
  [K_WISDOM] = { r = 150, g = 200, b = 250, size = 2, hidden = true },
}, {
  [HAMMER_PULSE] = { r = 255, g = 230, b = 140 },
  [HALLOWED_PULSE] = { r = 255, g = 245, b = 190 },
  [ULT_WRATH] = { r = 255, g = 240, b = 170 },
  [BULWARK_BURST] = { r = 255, g = 220, b = 120 },
  [GLIMMER_BURST] = { r = 255, g = 235, b = 150 },
  [CONSECRATION] = { r = 250, g = 210, b = 110 },
  [CONSEC_FIRST] = { r = 250, g = 210, b = 110 },
  [FURY_NOVA] = { r = 255, g = 160, b = 70 },
  [RF_MARK] = { r = 240, g = 140, b = 60 },
  [DIVINE_STORM] = { r = 255, g = 225, b = 160 },
  [RIGHTEOUS_HAMMER] = { r = 255, g = 225, b = 130 },
})
