local addonName, ns = ...

-- The Shaman: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its rules and waves (Content/Roster.lua), every
-- enemy of which ends in contact with the tower. Distances are in arena
-- units, times in ticks (20 per second), powers in basis points of the
-- class unit (90, one rank-1 Lightning Bolt). Card ids are spell ids and
-- icons are file ids; card names and faces live in the locale table under
-- CARD_<id> and CARD_<id>_FACE, outside the hashed content.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, MELEE, LIGHTNING, SHOCK = D.TAG_SPELL, D.TAG_MELEE, D.TAG_LIGHTNING, D.TAG_SHOCK
local TOTEM, ULT, FIELD, SWING, PET, CHAIN = D.TAG_TOTEM, D.TAG_ULT, D.TAG_FIELD, D.TAG_SWING, D.TAG_PET, D.TAG_CHAIN
local PLACE = D.TAG_PLACE
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }
-- A caster mid-cast, its cast bar on the board.
local CASTING = { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_CASTING }

-- Abilities.
local LIGHTNING_BOLT, EARTH_SHOCK, COTE_DROP, COTE_BURST, IMBUE_HOLD = 1, 2, 3, 4, 9
local STONECLAW, ULT_CHAIN, ULT_FARSEER, ULT_COTE = 5, 6, 7, 8
local CHAIN_LIGHTNING, FLAME_SHOCK, LAVA_BURST, FROST_SHOCK, MASTERY = 10, 11, 12, 13, 14
local WEAPON_SWING, STORMSTRIKE, LAVA_LASH, SHIELD_ZAP, MAELSTROM_BOLT = 20, 21, 22, 23, 24
local FERAL_SPIRIT, WOLF_BITE, FLAMETONGUE = 25, 26, 27
local SEARING, MAGMA, FIRE_NOVA, EARTHBIND, CAPACITOR = 30, 31, 32, 33, 34
local RECALL_NOVA, EARTHBOUND_ROOT, MANA_TIDE, STONECLAW_TAUNT = 35, 36, 37, 38
-- Abilities of tree nodes.
local OVERCHARGE, EYE_BOLT, RAGE_BOLT, GRASP_SLOW = 15, 16, 17, 39
-- Statuses, buffs, counters.
local FLAME_DOT, FROST_MARK, STORM_MARK = 1, 2, 3
local FARSEER_BUFF, COTE_BUFF, FLURRY_BUFF, MASTERY_BUFF, TIDE_BUFF = 1, 2, 3, 4, 5
-- Buff 6 is the shared one (Content/Shared.lua).
local IMBUE = 7
local MAELSTROM, ORBS = 1, 2
-- Wards and pets.
local W_SEARING, W_MAGMA, W_FLAMETONGUE, W_EARTHBIND, W_STRENGTH = 101, 102, 103, 104, 105
local W_SPRING, W_TIDE, W_CAPACITOR, W_STONECLAW = 106, 107, 108, 109
local P_WOLF = 201
-- Content kinds, one look each: the shared tower's, then the Shaman's
-- totems (20-28) and wolf (30).
local K_TOWER = 1

-- Cards, by spell id.
local C_CHAIN, C_FLAME, C_WINDFURY, C_STORMSTRIKE, C_EARTHBIND = 421, 8050, 8232, 17364, 2484
local C_LAVA_BURST, C_FROST, C_ALACRITY, C_SEARING, C_CAPACITOR = 408490, 8056, 16578, 3599, 192058
local C_TOTEMIC_MASTERY = 16189
-- What the imbued weapon shuts out: the other starters, and the other
-- families' cards that strike past the swing's reach at whatever comes
-- (Chain Lightning, Flame Shock, Lava Burst, Frost Shock, Searing
-- Totem, Capacitor Totem), widen the totems' areas past it (Totemic
-- Mastery) or raise only casts the imbue holds back (Elemental
-- Alacrity, on Lightning casts).
local WINDFURY_EXCLUDES = { C_CHAIN, C_FLAME, C_LAVA_BURST, C_FROST, C_ALACRITY, C_SEARING, C_CAPACITOR,
  C_TOTEMIC_MASTERY }

local S, T = D.CARD_SPELL, D.CARD_TALENT
local COMMON, UNCOMMON, RARE, EPIC = 1, 2, 3, 4
local ELEMENTAL, ENHANCEMENT, RESTORATION = 1, 2, 3

Content.shaman = {
  rules = Content.roster.rules,
  unit = 90,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Mail, between the Druid's leather and the Warrior's plate, sized to
    -- stand in the swarm that every roster enemy brings to the ring, where
    -- each hit costs at least 1 health and a Skip heals nothing.
    hp = 1556, armor = 50,
    -- Lightning Bolt first, the base attack of Elemental and Restoration;
    -- the Windfury Weapon card brings Enhancement's. Fire Nova is every
    -- family's ring clear.
    abilities = { LIGHTNING_BOLT, EARTH_SHOCK, FIRE_NOVA, COTE_DROP, COTE_BURST },
    -- The placeable and the ultimates come from the tree.
    placeable = STONECLAW,
    spellSlots = 3,
    -- Call of the Elements drops every totem fresh when it is cast.
    triggers = {
      { on = D.ON_CAST, ability = ULT_COTE, effect = D.EFF_EXTRA, a = COTE_DROP, b = 1, c = 10000 },
    },
  },
  abilities = {
    -- The kit: Lightning Bolt, never with a weapon imbued; Earth Shock;
    -- Fire Nova; Stoneclaw Totem and the parts of the ultimates.
    { id = LIGHTNING_BOLT, act = D.ACT_STRIKE, cd = 30, range = 60, school = D.NATURE, tags = SPELL + LIGHTNING,
      power = 9000, vsMark = D.MARK_STORM, vsBp = 2000, noBuff = IMBUE, sel = { NEAREST } },
    -- Earth Shock: the casting enemy within 60. The bolts and heals the
    -- roster starts on its way in (from 50 to 58) are in reach; a
    -- summoner casts where it stands, and its summons started beyond 60
    -- are not, with Elemental Reach or without it, since on the roster
    -- they start beyond 70.
    { id = EARTH_SHOCK, act = D.ACT_INTERRUPT, cd = 240, range = 60, lockTicks = 40, school = D.NATURE,
      tags = SPELL + SHOCK, power = 10800, vsMark = D.MARK_STORM, vsBp = 2000 },
    -- Fire Nova, the ring clear: 72% within 20 of the tower, where the
    -- totems stand, every 9 s.
    { id = FIRE_NOVA, act = D.ACT_AREA, cd = 180, radius = 20, school = D.FIRE, tags = SPELL, power = 7200 },
    -- Untagged: the kit alone meets no card's need for a totem.
    { id = COTE_DROP, act = D.ACT_TOTEMS, passive = 1, cd = 1, school = D.NATURE },
    { id = COTE_BURST, act = D.ACT_TOTEMS, passive = 1, cd = 1, school = D.FIRE, tags = SPELL + ULT,
      power = 13500, radius = 25, fixedRank = 4 },
    { id = STONECLAW, act = D.ACT_PLACE, cd = 2400, range = 80, school = D.NATURE, tags = PLACE, ward = W_STONECLAW },
    { id = STONECLAW_TAUNT, act = D.ACT_AREA, cd = 40, radius = 30, school = D.NATURE, tags = TOTEM,
      tauntTicks = 300 },
    -- Earth's Grasp: the Stoneclaw also slows what it taunts.
    { id = GRASP_SLOW, act = D.ACT_AREA, cd = 40, radius = 30, school = D.NATURE, tags = TOTEM,
      slowBp = 3000, slowTicks = 40 },
    { id = ULT_CHAIN, act = D.ACT_FIELD, cd = 1, school = D.NATURE, tags = SPELL + ULT + FIELD,
      power = 60000, rankOf = CHAIN_LIGHTNING },
    { id = ULT_FARSEER, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = SPELL + ULT, buff = FARSEER_BUFF },
    { id = ULT_COTE, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = SPELL + ULT, buff = COTE_BUFF },

    -- Elemental.
    -- Chain Lightning, the family's swarm damage: 135% at the nearest
    -- within 60 every 5 s, then 15 jumps through the ring, each to the
    -- nearest enemy within 20 not hit yet and 7% weaker than the one
    -- before.
    { id = CHAIN_LIGHTNING, act = D.ACT_CHAIN, cd = 100, range = 60, school = D.NATURE,
      tags = SPELL + LIGHTNING + CHAIN, power = 13500, jumps = 16, jumpRange = 20, falloff = 700,
      vsMark = D.MARK_STORM, vsBp = 2000, sel = { NEAREST } },
    { id = FLAME_SHOCK, act = D.ACT_STRIKE, cd = 120, range = 60, school = D.FIRE, tags = SPELL + SHOCK,
      power = 5000, status = FLAME_DOT,
      sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = FLAME_DOT }, NEAREST } },
    { id = LAVA_BURST, act = D.ACT_STRIKE, cd = 200, range = 60, school = D.FIRE, tags = SPELL,
      power = 30000, vsMark = D.MARK_FLAME, vsBp = 2000,
      sel = { ELITE_FIRST, { filter = D.F_MARK, score = D.S_HPMAX, param = D.MARK_FLAME }, NEAREST } },
    { id = FROST_SHOCK, act = D.ACT_STRIKE, cd = 80, range = 60, school = D.FROST, tags = SPELL + SHOCK,
      power = 10000, status = FROST_MARK, slowBp = 5000, slowTicks = 160, sel = { NEAREST } },
    { id = MASTERY, act = D.ACT_BUFF, cd = 900, school = D.NATURE, buff = MASTERY_BUFF },
    -- Tree upgrades of the Chain Lightning ultimate: a Flame Shock on each
    -- enemy it hits, and a half-strength second bolt on some.
    { id = OVERCHARGE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, tags = SPELL,
      power = 5000, status = FLAME_DOT, rankOf = FLAME_SHOCK, sel = { NEAREST } },
    { id = EYE_BOLT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.NATURE,
      tags = SPELL + LIGHTNING + ULT, power = 30000, rankOf = CHAIN_LIGHTNING, sel = { NEAREST } },

    -- Enhancement.
    -- The weapon swing, Enhancement's base attack while the weapon is
    -- imbued: 144% at the nearest within 20 every 2.5 s, and half of it on
    -- the 5 enemies nearest its target within 12, at Lightning Bolt's
    -- rank, so the kit's Rank cards raise the base attack. With nothing in
    -- reach the tower waits.
    { id = WEAPON_SWING, act = D.ACT_STRIKE, cd = 50, range = 20, school = D.PHYSICAL, tags = MELEE + SWING,
      power = 14400, splash = 12, splashBp = 5000, cap = 5, rankOf = LIGHTNING_BOLT, sel = { NEAREST } },
    -- The imbue's hold: as the first enemy comes, the weapon stays imbued
    -- for the run, and Lightning Bolt waits. It fires in the early pass,
    -- ahead of Lightning Bolt.
    { id = IMBUE_HOLD, act = D.ACT_BUFF, cd = 20, school = D.NATURE, buff = IMBUE, noBuff = IMBUE, prio = 1 },
    { id = STORMSTRIKE, act = D.ACT_STRIKE, cd = 160, range = 20, school = D.PHYSICAL, tags = MELEE,
      power = 20000, status = STORM_MARK, sel = { ELITE_FIRST, NEAREST } },
    { id = LAVA_LASH, act = D.ACT_STRIKE, cd = 120, range = 20, school = D.FIRE, tags = MELEE,
      power = 25000, splash = 12, splashBp = 5000, sel = { NEAREST } },
    { id = SHIELD_ZAP, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.NATURE, tags = SPELL,
      power = 8000, vsMark = D.MARK_STORM, vsBp = 2000, sel = { NEAREST } },
    -- The Maelstrom bolt, on the melee hit that fills the counter: a
    -- caster mid-cast within 60 first, else an elite or a boss, each a
    -- reason on the board to reach past the swing. With neither the
    -- counter stays full, and the bolt goes on a later melee hit that
    -- adds to it, once a caster casts or an elite or a boss is in reach.
    { id = MAELSTROM_BOLT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60,
      school = D.NATURE, tags = SPELL + LIGHTNING, power = 20000, rankOf = LIGHTNING_BOLT,
      vsMark = D.MARK_STORM, vsBp = 2000, sel = { CASTING, ELITE_FIRST } },
    -- Maelstrom Rage's own bolt, the same as Maelstrom Weapon's: the node
    -- works without the card.
    { id = RAGE_BOLT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60,
      school = D.NATURE, tags = SPELL + LIGHTNING, power = 20000, rankOf = LIGHTNING_BOLT,
      vsMark = D.MARK_STORM, vsBp = 2000, sel = { CASTING, ELITE_FIRST } },
    { id = FERAL_SPIRIT, act = D.ACT_SUMMON, cd = 2700, school = D.NATURE, tags = SPELL, pet = P_WOLF,
      count = 2, petCap = 2 },
    { id = WOLF_BITE, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = MELEE + PET,
      power = 6000, tauntTicks = 60, sel = { NEAREST } },
    { id = FLAMETONGUE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, tags = TOTEM,
      power = 2500, sel = { NEAREST } },

    -- Restoration.
    { id = SEARING, act = D.ACT_STRIKE, cd = 30, range = 50, school = D.FIRE, tags = SPELL + TOTEM,
      power = 13720, sel = { NEAREST } },
    { id = MAGMA, act = D.ACT_AREA, cd = 40, radius = 24, school = D.FIRE, tags = TOTEM, power = 4000 },
    { id = EARTHBIND, act = D.ACT_AREA, cd = 40, radius = 25, school = D.NATURE, tags = TOTEM,
      slowBp = 5000, slowTicks = 40 },
    { id = CAPACITOR, act = D.ACT_AREA, cd = 1000, delay = 40, radius = 40, school = D.NATURE, tags = TOTEM,
      power = 5000, stunTicks = 60 },
    { id = RECALL_NOVA, act = D.ACT_AREA, passive = 1, cd = 1, radius = 25, origin = D.ORIGIN_TARGET,
      school = D.FIRE, tags = SPELL, power = 7500, rankOf = FIRE_NOVA },
    -- Once per drop: the cooldown outlasts the totem.
    { id = EARTHBOUND_ROOT, act = D.ACT_AREA, cd = 10000, radius = 25, school = D.NATURE, tags = TOTEM,
      rootTicks = 100 },
    -- Its own burst runs this cooldown at double speed too: 240 ticks
    -- count 480, so 1140 brings it back every 900 ticks.
    { id = MANA_TIDE, act = D.ACT_BUFF, cd = 1140, school = D.NATURE, tags = TOTEM, buff = TIDE_BUFF },
  },
  statuses = {
    { id = FLAME_DOT, period = 20, power = 1500, duration = 240, school = D.FIRE, mark = D.MARK_FLAME },
    { id = FROST_MARK, duration = 160, school = D.FROST, mark = D.MARK_FLAME },
    { id = STORM_MARK, duration = 240, school = D.NATURE, mark = D.MARK_STORM, charges = 2 },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    { id = FARSEER_BUFF, duration = 400, ultimate = 1, mods = { { stat = D.M_HASTE, value = 5000 } } },
    { id = COTE_BUFF, duration = 400, ultimate = 1, rankTo = 4, rankTag = TOTEM, endAbility = COTE_BURST },
    { id = FLURRY_BUFF, duration = 300, charges = 3, consumeTag = SWING,
      mods = { { stat = D.M_HASTE, tag = SWING, value = 3000 } } },
    { id = MASTERY_BUFF, duration = 200, cdTag = CHAIN, cdTo = 30 },
    { id = TIDE_BUFF, duration = 240, mods = { { stat = D.M_HASTE, value = 10000 } } },
    -- The weapon imbue: Lightning Bolt waits, for the whole run.
    { id = IMBUE, duration = 1000000 },
  }, Shared.buffs),
  counters = {
    { id = MAELSTROM, cap = 3, decay = 600 },
    { id = ORBS, cap = 3, start = 3, refill = 100 },
  },
  wards = {
    { id = W_SEARING, kind = 20, hpBp = 1000, life = 600, elem = D.FIRE_ELEM, abilities = { SEARING } },
    { id = W_MAGMA, kind = 21, hpBp = 1000, life = 400, elem = D.FIRE_ELEM, abilities = { MAGMA } },
    -- Flametongue follows the tower's own melee hits, each on its target
    -- within the swing's reach; a wolf's bite does not set it off.
    { id = W_FLAMETONGUE, kind = 22, hpBp = 1000, life = 600, elem = D.FIRE_ELEM, abilities = { FLAMETONGUE },
      triggers = {
        { on = D.ON_HIT, ability = WEAPON_SWING, effect = D.EFF_EXTRA, a = FLAMETONGUE, b = 1, c = 10000 },
        { on = D.ON_HIT, ability = STORMSTRIKE, effect = D.EFF_EXTRA, a = FLAMETONGUE, b = 1, c = 10000 },
        { on = D.ON_HIT, ability = LAVA_LASH, effect = D.EFF_EXTRA, a = FLAMETONGUE, b = 1, c = 10000 },
      } },
    { id = W_EARTHBIND, kind = 23, hpBp = 1000, life = 300, elem = D.EARTH, abilities = { EARTHBIND } },
    { id = W_STRENGTH, kind = 24, hpBp = 1000, life = 600, elem = D.EARTH,
      mods = { { stat = D.M_DAMAGE, tag = MELEE, value = 1500 } } },
    { id = W_SPRING, kind = 25, hpBp = 1000, life = 600, elem = D.WATER,
      mods = { { stat = D.M_HASTE, value = 1500 } } },
    -- One +100% burst every 900 ticks, twice per drop.
    { id = W_TIDE, kind = 26, hpBp = 1000, life = 1780, elem = D.WATER, abilities = { MANA_TIDE } },
    -- A mine: it waits up to 600 ticks for an enemy within 40, then a
    -- 40-tick fuse and one pulse; back 400 ticks after it tripped, whatever
    -- the totem life modifiers.
    { id = W_CAPACITOR, kind = 27, hpBp = 1000, life = 600, fixedLife = 1, trip = 40, tripLife = 41, redrop = 359,
      elem = D.AIR, abilities = { CAPACITOR } },
    { id = W_STONECLAW, kind = 28, hpBp = 2500, life = 300, radius = 3, tags = TOTEM, abilities = { STONECLAW_TAUNT } },
  },
  pets = {
    { id = P_WOLF, kind = 30, hp = 300, speed = 200, reach = 3, life = 300, abilities = { WOLF_BITE } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- Elemental. Lightning Bolt is the tower's own attack: the run owns its
    -- card from the start, for its Rank cards.
    { id = 403, kind = S, kit = 1, family = ELEMENTAL, icon = 136048, abilities = { LIGHTNING_BOLT } },
    -- Fire Nova, the kit's ring clear: owned from the start, for its Rank
    -- cards.
    { id = 408341, kind = S, kit = 1, family = RESTORATION, icon = 135824, abilities = { FIRE_NOVA } },
    { id = C_CHAIN, kind = S, family = ELEMENTAL, starter = 1, icon = 136015, abilities = { CHAIN_LIGHTNING } },
    { id = C_FLAME, kind = S, family = ELEMENTAL, icon = 135813, abilities = { FLAME_SHOCK } },
    { id = C_LAVA_BURST, kind = S, family = ELEMENTAL, rarity = UNCOMMON, icon = 237582, abilities = { LAVA_BURST } },
    { id = C_FROST, kind = S, family = ELEMENTAL, icon = 135849, abilities = { FROST_SHOCK } },
    { id = 408438, kind = T, family = ELEMENTAL, rarity = UNCOMMON, icon = 136050, maxPicks = 3,
      triggers = { { on = D.ON_CAST, tag = LIGHTNING, noEcho = 1, chance = 1000, effect = D.EFF_ECHO,
        a = 4, b = 5000 } } },
    { id = C_ALACRITY, kind = T, family = ELEMENTAL, icon = 135990, maxPicks = 3,
      mods = { { stat = D.M_HASTE, tag = LIGHTNING, value = 1000 } } },
    { id = 16038, kind = T, family = ELEMENTAL, icon = 135817, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, school = D.FIRE, value = 1500 },
        { stat = D.M_DURATION, tag = SHOCK, school = D.FIRE, value = 2500 } } },
    { id = 16089, kind = T, family = ELEMENTAL, rarity = RARE, icon = 135830,
      mods = { { stat = D.M_CRIT_MULT, value = 5000 } } },
    -- Tree-gated: Elemental Mastery, Lava Surge.
    { id = 16166, kind = T, family = ELEMENTAL, rarity = EPIC, icon = 136115, needsCard = C_CHAIN, node = 3,
      abilities = { MASTERY } },
    { id = 77756, kind = T, family = ELEMENTAL, rarity = RARE, icon = 237582, needsCard = C_FLAME, node = 2,
      triggers = { { on = D.ON_DOT, status = FLAME_DOT, chance = 800, effect = D.EFF_RESET, a = LAVA_BURST } } },

    -- Enhancement.
    -- The starter imbues the weapon: the swing becomes the base attack,
    -- and the tower, which fights inside the swarm, takes 35% more health.
    -- Windfury rolls once a swing, not once per enemy its splash hits. The
    -- swing takes Lightning Bolt's rank, so the card has no Rank cards.
    { id = C_WINDFURY, kind = S, family = ENHANCEMENT, starter = 1, icon = 136018, maxRank = 1,
      excludes = WINDFURY_EXCLUDES, abilities = { WEAPON_SWING, IMBUE_HOLD }, mods = { { stat = D.M_MAX_HP, value = 3500 } },
      triggers = { { on = D.ON_HIT, ability = WEAPON_SWING, noEcho = 1, icd = 1, chance = 2000, effect = D.EFF_EXTRA,
        b = 2, c = 12000 } } },
    { id = C_STORMSTRIKE, kind = S, family = ENHANCEMENT, icon = 132314, abilities = { STORMSTRIKE } },
    { id = 60103, kind = S, family = ENHANCEMENT, rarity = UNCOMMON, icon = 236289, abilities = { LAVA_LASH } },
    { id = 324, kind = S, family = ENHANCEMENT, icon = 136051, abilities = { SHIELD_ZAP },
      triggers = { { on = D.ON_HIT_TAKEN, icd = 40, effect = D.EFF_ZAP, a = ORBS, b = SHIELD_ZAP } } },
    -- Maelstrom builds at most one stack a tick, so a swing's splash rolls
    -- once.
    { id = 408498, kind = T, family = ENHANCEMENT, rarity = UNCOMMON, icon = 237584, maxPicks = 5, needs = MELEE,
      abilities = { MAELSTROM_BOLT },
      triggers = { { on = D.ON_HIT, tag = MELEE, icd = 1, chance = 2000, effect = D.EFF_COUNTER, a = MAELSTROM, b = 1,
        c = MAELSTROM_BOLT } } },
    { id = 16256, kind = T, family = ENHANCEMENT, rarity = UNCOMMON, icon = 132152, needs = MELEE,
      triggers = { { on = D.ON_CRIT, tag = MELEE, effect = D.EFF_BUFF, a = FLURRY_BUFF } } },
    { id = 16266, kind = T, family = ENHANCEMENT, icon = 135814, maxPicks = 3, needsCard = C_WINDFURY,
      chanceOf = C_WINDFURY, chanceBp = 500 },
    { id = 16255, kind = T, family = ENHANCEMENT, icon = 132325, maxPicks = 3,
      mods = { { stat = D.M_CRIT, value = 200 } } },
    -- Both totems act on melee hits alone.
    { id = 8075, kind = S, family = ENHANCEMENT, icon = 136023, ward = W_STRENGTH, maxRank = 1, needs = MELEE },
    { id = 8227, kind = S, family = ENHANCEMENT, rarity = UNCOMMON, icon = 136040, ward = W_FLAMETONGUE, needs = MELEE },
    -- Tree-gated: Feral Spirit, Stormstrike Reset. Each of the two extra
    -- swings of a Windfury proc rolls, about 20% per proc. The card
    -- needs the swing, which Windfury Weapon alone brings, and
    -- Stormstrike: a run on another starter is never offered it.
    { id = 51533, kind = S, family = ENHANCEMENT, rarity = RARE, icon = 237577, node = 9,
      abilities = { FERAL_SPIRIT } },
    { id = 1223031, kind = T, family = ENHANCEMENT, rarity = RARE, icon = 237581, needs = SWING,
      needsCard = C_STORMSTRIKE, node = 10,
      triggers = { { on = D.ON_CAST, ability = WEAPON_SWING, onlyEcho = 1, chance = 1000, effect = D.EFF_RESET,
        a = STORMSTRIKE } } },

    -- Restoration.
    { id = C_SEARING, kind = S, family = RESTORATION, starter = 1, icon = 135825, ward = W_SEARING },
    { id = 8190, kind = S, family = RESTORATION, icon = 135826, ward = W_MAGMA },
    { id = C_EARTHBIND, kind = S, family = RESTORATION, icon = 136102, ward = W_EARTHBIND, maxRank = 1 },
    { id = C_CAPACITOR, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 136013, ward = W_CAPACITOR },
    { id = 5675, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 136053, ward = W_SPRING, maxRank = 1 },
    { id = 16173, kind = T, family = RESTORATION, icon = 136057, maxPicks = 2, needs = TOTEM,
      mods = { { stat = D.M_LIFE, tag = TOTEM, value = 2500 } } },
    { id = C_TOTEMIC_MASTERY, kind = T, family = RESTORATION, icon = 136069, maxPicks = 2, needs = TOTEM,
      mods = { { stat = D.M_RADIUS, tag = TOTEM, value = 2500 } } },
    { id = 36936, kind = T, family = RESTORATION, rarity = RARE, icon = 310733, needs = TOTEM,
      abilities = { RECALL_NOVA },
      triggers = { { on = D.ON_EXPIRE, elem = D.FIRE_ELEM, effect = D.EFF_EXTRA, a = RECALL_NOVA, b = 1,
        c = 10000 } } },
    { id = 1222988, kind = T, family = RESTORATION, rarity = UNCOMMON, icon = 136100, needsCard = C_EARTHBIND,
      onWard = W_EARTHBIND, abilities = { EARTHBOUND_ROOT } },
    -- Tree-gated: Mana Tide Totem.
    { id = 16190, kind = S, family = RESTORATION, rarity = EPIC, icon = 135861, ward = W_TIDE, maxRank = 1,
      node = 13 },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; the Stoneclaw after any ultimate.
  -- Nodes 2, 3, 9, 10 and 13 open their cards for the draft.
  tree = {
    { id = 1, branch = ELEMENTAL, cost = 1, icon = 136015, ultimate = ULT_CHAIN },
    { id = 2, branch = ELEMENTAL, cost = 2, icon = 237582, after = { 1 } },
    { id = 3, branch = ELEMENTAL, cost = 2, icon = 136115, after = { 2 } },
    -- Elemental Reach: +10 spell range, the placeable 40 s sooner.
    { id = 4, branch = ELEMENTAL, cost = 3, icon = 136099, after = { 3 },
      mods = { { stat = D.M_RANGE, tag = SPELL, value = 10 }, { stat = D.M_HASTE, tag = PLACE, value = 5000 } } },
    { id = 5, branch = ELEMENTAL, cost = 3, icon = 135813, after = { 4 }, abilities = { OVERCHARGE },
      triggers = { { on = D.ON_HIT, ability = ULT_CHAIN, noEcho = 1, effect = D.EFF_EXTRA, a = OVERCHARGE, b = 1,
        c = 10000 } } },
    { id = 6, branch = ELEMENTAL, cost = 3, icon = 136032, after = { 5 }, abilities = { EYE_BOLT },
      triggers = { { on = D.ON_HIT, ability = ULT_CHAIN, noEcho = 1, chance = 3000, effect = D.EFF_EXTRA,
        a = EYE_BOLT, b = 1, c = 10000 } } },
    { id = 7, branch = ENHANCEMENT, cost = 1, icon = 136012, ultimate = ULT_FARSEER },
    { id = 8, branch = ENHANCEMENT, cost = 2, icon = 136097, after = { 7 }, onWard = W_STONECLAW,
      abilities = { GRASP_SLOW } },
    { id = 9, branch = ENHANCEMENT, cost = 2, icon = 237577, after = { 8 } },
    { id = 10, branch = ENHANCEMENT, cost = 3, icon = 132314, after = { 9 } },
    -- Maelstrom Rage: during Rage of the Farseer every melee hit stacks,
    -- one stack a tick.
    { id = 11, branch = ENHANCEMENT, cost = 3, icon = 237584, after = { 10 }, abilities = { RAGE_BOLT },
      triggers = { { on = D.ON_HIT, tag = MELEE, buff = FARSEER_BUFF, icd = 1, effect = D.EFF_COUNTER, a = MAELSTROM,
        b = 1, c = RAGE_BOLT } } },
    { id = 12, branch = RESTORATION, cost = 1, icon = 310730, ultimate = ULT_COTE },
    { id = 13, branch = RESTORATION, cost = 2, icon = 135861, after = { 12 } },
    -- Nature's Swiftness: each wave starts with fresh totems and Fire Nova.
    { id = 14, branch = RESTORATION, cost = 3, icon = 136076, after = { 13 },
      triggers = {
        { on = D.ON_WAVE, effect = D.EFF_EXTRA, a = COTE_DROP, b = 1, c = 10000 },
        { on = D.ON_WAVE, effect = D.EFF_RESET, a = FIRE_NOVA },
      } },
    -- Call of the Spirits: the totems also burst halfway through the ultimate.
    { id = 15, branch = RESTORATION, cost = 3, icon = 310732, after = { 14 },
      triggers = { { on = D.ON_CAST, ability = ULT_COTE, effect = D.EFF_LATER, a = COTE_BURST, b = 200,
        c = 10000 } } },
    { id = 16, cost = 2, icon = 136097, placeable = 1, after = { 1, 7, 12 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.SHAMAN = Content.shaman

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. The element totems stand on the tower; fanX and fanY place each
-- element at one corner of its base. Area flashes are keyed by ability id.
local summon = Content.summonLook
Content.addVisuals("SHAMAN", {
  [20] = { r = 255, g = 120, b = 40, size = 2, fanX = 10, fanY = -10 },
  [21] = { r = 220, g = 60, b = 20, size = 2, fanX = 10, fanY = -10 },
  [22] = { r = 255, g = 170, b = 70, size = 2, fanX = 10, fanY = -10 },
  [23] = { r = 150, g = 110, b = 60, size = 2, fanX = -10, fanY = -10 },
  [24] = { r = 190, g = 150, b = 80, size = 2, fanX = -10, fanY = -10 },
  [25] = { r = 80, g = 160, b = 255, size = 2, fanX = -10, fanY = 10 },
  [26] = { r = 40, g = 110, b = 230, size = 2, fanX = -10, fanY = 10 },
  [27] = { r = 240, g = 240, b = 130, size = 2, fanX = 10, fanY = 10 },
  [28] = { r = 165, g = 150, b = 125, size = 3 },
  [30] = summon(2, 1236, 16),
}, {
  [COTE_BURST] = { r = 255, g = 120, b = 30 },
  [STONECLAW_TAUNT] = { r = 170, g = 160, b = 130 },
  [GRASP_SLOW] = { r = 120, g = 170, b = 70 },
  [ULT_CHAIN] = { r = 140, g = 190, b = 255 },
  [MAGMA] = { r = 230, g = 70, b = 20 },
  [FIRE_NOVA] = { r = 255, g = 130, b = 30 },
  [EARTHBIND] = { r = 150, g = 110, b = 60 },
  [CAPACITOR] = { r = 240, g = 240, b = 130 },
  [RECALL_NOVA] = { r = 255, g = 130, b = 30 },
  [EARTHBOUND_ROOT] = { r = 120, g = 90, b = 50 },
  [LAVA_LASH] = { r = 255, g = 100, b = 40 },
  [WEAPON_SWING] = { r = 200, g = 205, b = 215 },
})
