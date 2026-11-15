local addonName, ns = ...

-- The legacy set: a class set on the legacy roster, held fixed for the
-- tests of the engine, the UI, the tools and the test library, so that
-- none of them follows a class file. It is the Shaman's kit, cards and
-- tree with its own copy of everything a class set shares: the rules,
-- the legacy roster and its 20 waves, the neutral cards, the buff one of
-- them names and the Keep nodes. It reads no class file and no shared
-- content table, so its content hash stays as pinned whatever the live
-- content does. Not shipped: tests/lib.lua loads it after the addon's
-- content, under the same sandbox, as Content.legacy (also
-- Content.sets.LEGACY); Content.legacyKinds names the roster's kinds.
--
-- Its ids and kinds are the Shaman's. Card strings are keyed by card id,
-- so they resolve through the live locale files while those hold them,
-- and read as their keys once the live locale drops them: no test may
-- assert a legacy card's text, only compare what is shown with what the
-- locale gives. Nothing keyed by its set key (CLASS_LEGACY,
-- NODE_LEGACY_<n>, BRANCH_LEGACY_<n>) exists; a screen that shows the set
-- shows those keys, and no test reads their text. Its looks are the live ones of the same
-- kinds and ability ids; it adds a look only where none is set, so that
-- it keeps one when live content drops a kind.

local Content = ns.Content
local D = ns.Sim.Defs
local Int = ns.Sim.Int
local floorDiv = Int.floorDiv

-- The legacy roster: kinds 40-49; kind 1 is the shared tower.
local K_SWARMER, K_BRUISER, K_ARCHER, K_CASTER, K_HEALER, K_ELITE, K_BOSS = 40, 41, 42, 43, 44, 45, 46
local K_RUNNER, K_ELITE_CASTER, K_MINIBOSS = 47, 48, 49
-- The buff the Sayge card grants.
local SAYGE_BUFF = 6

local ST, TT = D.CARD_STAT, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local BEAST, DEMON, UNDEAD, HUMANOID = D.CREATURE_BEAST, D.CREATURE_DEMON, D.CREATURE_UNDEAD, D.CREATURE_HUMANOID

Content.legacyKinds = {
  SWARMER = K_SWARMER, BRUISER = K_BRUISER, ARCHER = K_ARCHER, CASTER = K_CASTER, HEALER = K_HEALER,
  ELITE = K_ELITE, BOSS = K_BOSS, RUNNER = K_RUNNER, ELITE_CASTER = K_ELITE_CASTER, MINIBOSS = K_MINIBOSS,
}

local rules = {
  spawnRadius = 100,
  armorK = 100,
  -- The draft after the mini-boss wave opens on a Rare or better card.
  rareDraft = 10,
  -- A milestone pays one point, four per keystone level. The Keep and its
  -- cap read it from whichever class runs, so every class shares it.
  pointsPerLevel = 4,
  -- An enemy at or below this share of its health (bp) carries the low
  -- mark, for every class's executes; a blocked hit is to deal this share
  -- of its damage (bp), which nothing reads yet. Compile checks both.
  lowHpBp = 2000,
  blockBp = 5000,
}

local enemies = {
  -- Packs for chains and novas; runners reach the ring first; bruisers
  -- carry Armor; archers and casters stop at 45, outside melee reach.
  -- Creature types: Undead and Demons hold about half the scheduled
  -- health but under a fifth of the spawns, since the swarmers that make
  -- up most spawns are Beasts.
  { kind = K_SWARMER, hp = 40, armor = 0, radius = 2, speed = 160, damage = 3, cooldown = 20, range = 0,
    creature = BEAST },
  { kind = K_RUNNER, hp = 45, armor = 0, radius = 2, speed = 320, damage = 3, cooldown = 20, range = 0,
    creature = BEAST },
  { kind = K_BRUISER, hp = 240, armor = 60, radius = 4, speed = 80, damage = 10, cooldown = 30, range = 0,
    creature = HUMANOID },
  { kind = K_ARCHER, hp = 60, armor = 0, radius = 3, speed = 120, damage = 2, cooldown = 30, range = 45,
    creature = UNDEAD },
  { kind = K_CASTER, hp = 100, armor = 0, radius = 3, speed = 100, damage = 3, cooldown = 30, range = 45,
    creature = DEMON, castKind = D.CAST_BOLT, castTicks = 30, castEvery = 180, castPower = 12 },
  { kind = K_HEALER, hp = 100, armor = 0, radius = 3, speed = 100, damage = 3, cooldown = 30, range = 40,
    creature = HUMANOID, castKind = D.CAST_HEAL, castTicks = 30, castEvery = 100, castPower = 60, castRange = 30 },
  { kind = K_ELITE, hp = 400, armor = 60, radius = 4, speed = 90, damage = 14, cooldown = 30, range = 0,
    creature = DEMON, flags = D.FLAG_ELITE },
  -- Its bolt costs the tower about 6% of its health when it lands.
  { kind = K_ELITE_CASTER, hp = 350, armor = 30, radius = 3, speed = 100, damage = 4, cooldown = 30, range = 45,
    creature = HUMANOID, flags = D.FLAG_ELITE, castKind = D.CAST_BOLT, castTicks = 40, castEvery = 200,
    castPower = 80 },
  { kind = K_MINIBOSS, hp = 1200, armor = 60, radius = 6, speed = 70, damage = 24, cooldown = 40, range = 0,
    creature = UNDEAD, flags = D.FLAG_ELITE, castKind = D.CAST_SUMMON, castTicks = 40, castEvery = 240,
    castEnemy = K_SWARMER, castCount = 4 },
  { kind = K_BOSS, hp = 5000, armor = 60, radius = 6, speed = 60, damage = 12, cooldown = 40, range = 0,
    creature = DEMON, flags = D.FLAG_BOSS, castKind = D.CAST_SUMMON, castTicks = 40, castEvery = 300,
    castEnemy = K_RUNNER, castCount = 4 },
}

-- The neutral cards, after the set's own.
local neutral = {
  { id = 22817, kind = ST, icon = 136109, maxPicks = 5, mods = { { stat = D.M_DAMAGE, value = 600 } } },
  { id = 16322, kind = ST, icon = 134319, maxPicks = 5, mods = { { stat = D.M_HASTE, value = 600 } } },
  { id = 22820, kind = ST, icon = 132177, maxPicks = 5, mods = { { stat = D.M_CRIT, value = 300 } } },
  { id = 22818, kind = ST, icon = 136054, maxPicks = 5, mods = { { stat = D.M_MAX_HP, value = 1000 } } },
  { id = 22888, kind = ST, rarity = UNCOMMON, icon = 134153, maxPicks = 3,
    mods = { { stat = D.M_CRIT_MULT, value = 2500 } } },
  { id = 16323, kind = ST, rarity = UNCOMMON, icon = 134313, maxPicks = 3,
    mods = { { stat = D.M_VS_ELITE, value = 1500 } } },
  { id = 15366, kind = ST, rarity = UNCOMMON, icon = 135934, maxPicks = 3,
    mods = { { stat = D.M_RANGE_BP, value = 1000 }, { stat = D.M_RADIUS, value = 1000 } } },
  { id = 17538, kind = ST, rarity = UNCOMMON, icon = 134812, maxPicks = 3,
    mods = { { stat = D.M_CRIT, value = 200 }, { stat = D.M_HASTE, value = 300 } } },
  { id = 23768, kind = TT, rarity = RARE, icon = 134334,
    triggers = { { on = D.ON_WAVE, effect = D.EFF_BUFF, a = SAYGE_BUFF } } },
  { id = 24425, kind = TT, rarity = EPIC, icon = 132107, needs = D.TAG_ULT,
    mods = { { stat = D.M_DAMAGE, tag = D.TAG_ULT, value = 3000 },
      { stat = D.M_BUFF_DURATION, tag = D.TAG_ULT, value = 3000 } } },
}

-- The shared buff, after the set's own.
local sharedBuffs = {
  { id = SAYGE_BUFF, duration = 200, mods = { { stat = D.M_DAMAGE, value = 2000 } } },
}

-- A new list: a's entries, then b's.
local function join(a, b)
  local out, n = {}, 0
  while a[n + 1] ~= nil do
    n = n + 1
    out[n] = a[n]
  end
  local i = 1
  while b[i] ~= nil do
    out[n + i] = b[i]
    i = i + 1
  end
  return out
end

-- 19 waves of 30 s, then the boss's: a row is the wave's enemy health
-- and damage scale (bp), then its groups { kind, count }, each group's
-- spawns spread over the first 20 s of the wave, a second apart.
local waves = {}
local WAVE_TICKS, SPREAD = 600, 400
local WAVES = {
  { 10000, { K_SWARMER, 16 }, { K_RUNNER, 3 }, { K_ARCHER, 2 } },
  { 10300, { K_SWARMER, 10 }, { K_ARCHER, 5 }, { K_CASTER, 2 } },
  { 10600, { K_SWARMER, 16 }, { K_RUNNER, 3 }, { K_ARCHER, 2 } },
  { 10900, { K_SWARMER, 10 }, { K_RUNNER, 4 }, { K_BRUISER, 1 } },
  { 11200, { K_ELITE, 1 }, { K_SWARMER, 7 }, { K_HEALER, 1 } },
  { 11500, { K_SWARMER, 10 }, { K_CASTER, 3 }, { K_HEALER, 1 }, { K_ARCHER, 2 } },
  { 11800, { K_SWARMER, 18 }, { K_RUNNER, 3 }, { K_ARCHER, 3 } },
  { 12100, { K_SWARMER, 10 }, { K_RUNNER, 5 }, { K_BRUISER, 1 } },
  { 12400, { K_SWARMER, 12 }, { K_ARCHER, 5 }, { K_CASTER, 3 } },
  { 12700, { K_MINIBOSS, 1 }, { K_SWARMER, 4 }, { K_ELITE_CASTER, 1 } },
  { 13000, { K_SWARMER, 11 }, { K_CASTER, 3 }, { K_HEALER, 2 }, { K_ARCHER, 3 } },
  { 13300, { K_SWARMER, 20 }, { K_RUNNER, 4 }, { K_ARCHER, 3 } },
  { 13600, { K_SWARMER, 12 }, { K_RUNNER, 5 }, { K_BRUISER, 1 } },
  { 13900, { K_SWARMER, 14 }, { K_ARCHER, 6 }, { K_CASTER, 3 } },
  { 14200, { K_ELITE, 1 }, { K_ELITE_CASTER, 1 }, { K_SWARMER, 8 }, { K_HEALER, 1 } },
  { 14500, { K_SWARMER, 13 }, { K_RUNNER, 6 }, { K_BRUISER, 1 } },
  { 14800, { K_SWARMER, 13 }, { K_CASTER, 4 }, { K_HEALER, 2 }, { K_ARCHER, 3 } },
  { 15100, { K_SWARMER, 24 }, { K_RUNNER, 5 }, { K_ARCHER, 3 } },
  { 15400, { K_ELITE, 1 }, { K_SWARMER, 11 }, { K_HEALER, 1 } },
  { 15700, { K_BOSS, 1 }, { K_SWARMER, 16 }, { K_ARCHER, 4 }, { K_CASTER, 2 } },
}
local w = 1
while WAVES[w] do
  local row = WAVES[w]
  local groups, g = {}, 2
  while row[g] do
    local kind, count = row[g][1], row[g][2]
    groups[g - 1] = { enemy = kind, count = count, every = floorDiv(SPREAD, count), delay = 20 * (g - 2) }
    g = g + 1
  end
  waves[w] = { at = (w - 1) * WAVE_TICKS, scale = row[1], groups = groups }
  w = w + 1
end

-- The Keep: the account tree.
local keep = {
  { id = 1, ranks = 5, cost = 1, icon = 135987, mods = { { stat = D.M_MAX_HP, value = 400 } } },
  { id = 2, ranks = 5, cost = 1, icon = 135893, mods = { { stat = D.M_ARMOR, value = 3 } } },
  { id = 3, ranks = 3, cost = 1, icon = 134493, refresh = 1 },
  { id = 4, ranks = 3, cost = 1, icon = 136135, banish = 1 },
}

local SPELL, MELEE, LIGHTNING, SHOCK = D.TAG_SPELL, D.TAG_MELEE, D.TAG_LIGHTNING, D.TAG_SHOCK
local TOTEM, ULT, FIELD, SWING, PET, CHAIN = D.TAG_TOTEM, D.TAG_ULT, D.TAG_FIELD, D.TAG_SWING, D.TAG_PET, D.TAG_CHAIN
local PLACE = D.TAG_PLACE
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local ELITE_FIRST = { filter = D.F_ELITE, score = D.S_NEAREST }

-- Abilities.
local LIGHTNING_BOLT, EARTH_SHOCK, COTE_DROP, COTE_BURST = 1, 2, 3, 4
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

local S, T = D.CARD_SPELL, D.CARD_TALENT
local COMMON, UNCOMMON, RARE, EPIC = 1, 2, 3, 4
local ELEMENTAL, ENHANCEMENT, RESTORATION = 1, 2, 3

local legacy = {
  rules = rules,
  unit = 90,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    hp = 1000, armor = 40,
    -- The base attack first: no enemy may outrange it.
    abilities = { LIGHTNING_BOLT, EARTH_SHOCK, COTE_DROP, COTE_BURST },
    -- The placeable and the ultimates come from the tree.
    placeable = STONECLAW,
    spellSlots = 3,
    -- Call of the Elements drops every totem fresh when it is cast.
    triggers = {
      { on = D.ON_CAST, ability = ULT_COTE, effect = D.EFF_EXTRA, a = COTE_DROP, b = 1, c = 10000 },
    },
  },
  abilities = {
    -- The kit: Lightning Bolt, Earth Shock, Stoneclaw Totem and the parts
    -- of the ultimates.
    { id = LIGHTNING_BOLT, act = D.ACT_STRIKE, cd = 30, range = 60, school = D.NATURE, tags = SPELL + LIGHTNING,
      power = 10000, vsMark = D.MARK_STORM, vsBp = 2000, sel = { NEAREST } },
    { id = EARTH_SHOCK, act = D.ACT_INTERRUPT, cd = 240, range = 50, lockTicks = 40, school = D.NATURE,
      tags = SPELL + SHOCK, power = 12000, vsMark = D.MARK_STORM, vsBp = 2000 },
    -- Untagged: the kit alone meets no card's need for a totem.
    { id = COTE_DROP, act = D.ACT_TOTEMS, passive = 1, cd = 1, school = D.NATURE },
    { id = COTE_BURST, act = D.ACT_TOTEMS, passive = 1, cd = 1, school = D.FIRE, tags = SPELL + ULT,
      power = 15000, radius = 25, fixedRank = 4 },
    { id = STONECLAW, act = D.ACT_PLACE, cd = 600, range = 80, school = D.NATURE, tags = PLACE, ward = W_STONECLAW },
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
    { id = CHAIN_LIGHTNING, act = D.ACT_CHAIN, cd = 120, range = 60, school = D.NATURE,
      tags = SPELL + LIGHTNING + CHAIN, power = 10000, jumps = 3, jumpRange = 20, falloff = 3000,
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
    { id = WEAPON_SWING, act = D.ACT_STRIKE, cd = 40, range = 20, school = D.PHYSICAL, tags = MELEE + SWING,
      power = 14000, sel = { NEAREST } },
    { id = STORMSTRIKE, act = D.ACT_STRIKE, cd = 160, range = 20, school = D.PHYSICAL, tags = MELEE,
      power = 20000, status = STORM_MARK, sel = { ELITE_FIRST, NEAREST } },
    { id = LAVA_LASH, act = D.ACT_STRIKE, cd = 120, range = 20, school = D.FIRE, tags = MELEE,
      power = 25000, splash = 12, splashBp = 5000, sel = { NEAREST } },
    { id = SHIELD_ZAP, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.NATURE, tags = SPELL,
      power = 8000, vsMark = D.MARK_STORM, vsBp = 2000, sel = { NEAREST } },
    { id = MAELSTROM_BOLT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, minRange = 20,
      school = D.NATURE, tags = SPELL + LIGHTNING, power = 20000, rankOf = LIGHTNING_BOLT,
      vsMark = D.MARK_STORM, vsBp = 2000, sel = { NEAREST } },
    -- Maelstrom Rage's own bolt, the same as Maelstrom Weapon's: the node
    -- works without the card.
    { id = RAGE_BOLT, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, minRange = 20,
      school = D.NATURE, tags = SPELL + LIGHTNING, power = 20000, rankOf = LIGHTNING_BOLT,
      vsMark = D.MARK_STORM, vsBp = 2000, sel = { NEAREST } },
    { id = FERAL_SPIRIT, act = D.ACT_SUMMON, cd = 900, school = D.NATURE, tags = SPELL, pet = P_WOLF,
      count = 2, petCap = 2 },
    { id = WOLF_BITE, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = MELEE + PET,
      power = 6000, tauntTicks = 60, sel = { NEAREST } },
    { id = FLAMETONGUE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, tags = TOTEM,
      power = 2500, sel = { NEAREST } },

    -- Restoration.
    { id = SEARING, act = D.ACT_STRIKE, cd = 30, range = 50, school = D.FIRE, tags = SPELL + TOTEM,
      power = 7000, sel = { NEAREST } },
    { id = MAGMA, act = D.ACT_AREA, cd = 40, radius = 24, school = D.FIRE, tags = TOTEM, power = 4000 },
    { id = FIRE_NOVA, act = D.ACT_AREA, cd = 200, radius = 25, origin = D.FIRE_ELEM, school = D.FIRE,
      tags = SPELL, power = 15000 },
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
  buffs = join({
    { id = FARSEER_BUFF, duration = 400, ultimate = 1, mods = { { stat = D.M_HASTE, value = 5000 } } },
    { id = COTE_BUFF, duration = 400, ultimate = 1, rankTo = 4, rankTag = TOTEM, endAbility = COTE_BURST },
    { id = FLURRY_BUFF, duration = 300, charges = 3, consumeTag = SWING,
      mods = { { stat = D.M_HASTE, tag = SWING, value = 3000 } } },
    { id = MASTERY_BUFF, duration = 200, cdTag = CHAIN, cdTo = 30 },
    { id = TIDE_BUFF, duration = 240, mods = { { stat = D.M_HASTE, value = 10000 } } },
  }, sharedBuffs),
  counters = {
    { id = MAELSTROM, cap = 3, decay = 600 },
    { id = ORBS, cap = 3, start = 3, refill = 100 },
  },
  wards = {
    { id = W_SEARING, kind = 20, hpBp = 1000, life = 600, elem = D.FIRE_ELEM, abilities = { SEARING } },
    { id = W_MAGMA, kind = 21, hpBp = 1000, life = 400, elem = D.FIRE_ELEM, abilities = { MAGMA } },
    { id = W_FLAMETONGUE, kind = 22, hpBp = 1000, life = 600, elem = D.FIRE_ELEM, abilities = { FLAMETONGUE },
      triggers = { { on = D.ON_HIT, tag = MELEE, effect = D.EFF_EXTRA, a = FLAMETONGUE, b = 1, c = 10000 } } },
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
  cards = join({
    -- Elemental. Lightning Bolt is the tower's own attack: the run owns its
    -- card from the start, for its Rank cards.
    { id = 403, kind = S, kit = 1, family = ELEMENTAL, icon = 136048, abilities = { LIGHTNING_BOLT } },
    { id = C_CHAIN, kind = S, family = ELEMENTAL, starter = 1, icon = 136015, abilities = { CHAIN_LIGHTNING } },
    { id = C_FLAME, kind = S, family = ELEMENTAL, icon = 135813, abilities = { FLAME_SHOCK } },
    { id = 408490, kind = S, family = ELEMENTAL, rarity = UNCOMMON, icon = 237582, abilities = { LAVA_BURST } },
    { id = 8056, kind = S, family = ELEMENTAL, icon = 135849, abilities = { FROST_SHOCK } },
    { id = 408438, kind = T, family = ELEMENTAL, rarity = UNCOMMON, icon = 136050, maxPicks = 3,
      triggers = { { on = D.ON_CAST, tag = LIGHTNING, noEcho = 1, chance = 1000, effect = D.EFF_ECHO,
        a = 4, b = 5000 } } },
    { id = 16578, kind = T, family = ELEMENTAL, icon = 135990, maxPicks = 3,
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
    { id = C_WINDFURY, kind = S, family = ENHANCEMENT, starter = 1, icon = 136018, abilities = { WEAPON_SWING },
      triggers = { { on = D.ON_HIT, ability = WEAPON_SWING, noEcho = 1, chance = 2000, effect = D.EFF_EXTRA,
        b = 2, c = 12000 } } },
    { id = C_STORMSTRIKE, kind = S, family = ENHANCEMENT, icon = 132314, abilities = { STORMSTRIKE } },
    { id = 60103, kind = S, family = ENHANCEMENT, rarity = UNCOMMON, icon = 236289, abilities = { LAVA_LASH } },
    { id = 324, kind = S, family = ENHANCEMENT, icon = 136051, abilities = { SHIELD_ZAP },
      triggers = { { on = D.ON_HIT_TAKEN, icd = 40, effect = D.EFF_ZAP, a = ORBS, b = SHIELD_ZAP } } },
    { id = 408498, kind = T, family = ENHANCEMENT, rarity = UNCOMMON, icon = 237584, maxPicks = 5, needs = MELEE,
      abilities = { MAELSTROM_BOLT },
      triggers = { { on = D.ON_HIT, tag = MELEE, chance = 2000, effect = D.EFF_COUNTER, a = MAELSTROM, b = 1,
        c = MAELSTROM_BOLT } } },
    { id = 16256, kind = T, family = ENHANCEMENT, rarity = UNCOMMON, icon = 132152, needs = MELEE,
      triggers = { { on = D.ON_CRIT, tag = MELEE, effect = D.EFF_BUFF, a = FLURRY_BUFF } } },
    { id = 16266, kind = T, family = ENHANCEMENT, icon = 135814, maxPicks = 3, needsCard = C_WINDFURY,
      chanceOf = C_WINDFURY, chanceBp = 500 },
    { id = 16255, kind = T, family = ENHANCEMENT, icon = 132325, maxPicks = 3,
      mods = { { stat = D.M_CRIT, value = 200 } } },
    { id = 8075, kind = S, family = ENHANCEMENT, icon = 136023, ward = W_STRENGTH, maxRank = 1 },
    { id = 8227, kind = S, family = ENHANCEMENT, rarity = UNCOMMON, icon = 136040, ward = W_FLAMETONGUE },
    -- Tree-gated: Feral Spirit, Stormstrike Reset. Each of the two extra
    -- swings of a Windfury proc rolls, about 20% per proc.
    { id = 51533, kind = S, family = ENHANCEMENT, rarity = RARE, icon = 237577, node = 9,
      abilities = { FERAL_SPIRIT } },
    { id = 1223031, kind = T, family = ENHANCEMENT, rarity = RARE, icon = 237581, needsCard = C_STORMSTRIKE,
      node = 10,
      triggers = { { on = D.ON_CAST, ability = WEAPON_SWING, onlyEcho = 1, chance = 1000, effect = D.EFF_RESET,
        a = STORMSTRIKE } } },

    -- Restoration.
    { id = 3599, kind = S, family = RESTORATION, starter = 1, icon = 135825, ward = W_SEARING },
    { id = 8190, kind = S, family = RESTORATION, icon = 135826, ward = W_MAGMA },
    { id = 408341, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 135824, abilities = { FIRE_NOVA } },
    { id = C_EARTHBIND, kind = S, family = RESTORATION, icon = 136102, ward = W_EARTHBIND, maxRank = 1 },
    { id = 192058, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 136013, ward = W_CAPACITOR },
    { id = 5675, kind = S, family = RESTORATION, rarity = UNCOMMON, icon = 136053, ward = W_SPRING, maxRank = 1 },
    { id = 16173, kind = T, family = RESTORATION, icon = 136057, maxPicks = 2, needs = TOTEM,
      mods = { { stat = D.M_LIFE, tag = TOTEM, value = 2500 } } },
    { id = 16189, kind = T, family = RESTORATION, icon = 136069, maxPicks = 2, needs = TOTEM,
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
  }, neutral),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; the Stoneclaw after any ultimate.
  -- Nodes 2, 3, 9, 10 and 13 open their cards for the draft.
  tree = {
    { id = 1, branch = ELEMENTAL, cost = 1, icon = 136015, ultimate = ULT_CHAIN },
    { id = 2, branch = ELEMENTAL, cost = 2, icon = 237582, after = { 1 } },
    { id = 3, branch = ELEMENTAL, cost = 2, icon = 136115, after = { 2 } },
    -- Elemental Reach: +10 spell range, the placeable 10 s sooner.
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
    -- Maelstrom Rage: during Rage of the Farseer every melee hit stacks.
    { id = 11, branch = ENHANCEMENT, cost = 3, icon = 237584, after = { 10 }, abilities = { RAGE_BOLT },
      triggers = { { on = D.ON_HIT, tag = MELEE, buff = FARSEER_BUFF, effect = D.EFF_COUNTER, a = MAELSTROM, b = 1,
        c = RAGE_BOLT } } },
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
  keep = keep,
  enemies = enemies,
  waves = waves,
}

Content.legacy = legacy
Content.sets.LEGACY = legacy

-- Presentation: a look per kind and an area flash per ability id, each
-- added only where the live content sets none.
local function fill(into, from)
  local keys, n = Int.sortedKeys(from)
  local i = 1
  while i <= n do
    if into[keys[i]] == nil then into[keys[i]] = from[keys[i]] end
    i = i + 1
  end
end

fill(Content.visual, {
  [K_TOWER] = { r = 120, g = 160, b = 255, size = 8 },
  [K_SWARMER] = { r = 200, g = 70, b = 60, size = 2 },
  [K_RUNNER] = { r = 240, g = 130, b = 50, size = 2 },
  [K_BRUISER] = { r = 150, g = 40, b = 30, size = 4 },
  [K_ARCHER] = { r = 230, g = 170, b = 60, size = 3 },
  [K_CASTER] = { r = 230, g = 110, b = 170, size = 3 },
  [K_HEALER] = { r = 120, g = 220, b = 110, size = 3 },
  [K_ELITE] = { r = 210, g = 30, b = 90, size = 4 },
  [K_ELITE_CASTER] = { r = 200, g = 60, b = 130, size = 3 },
  [K_MINIBOSS] = { r = 255, g = 100, b = 0, size = 6 },
  [K_BOSS] = { r = 255, g = 30, b = 30, size = 6 },
})
fill(Content.visual, {
  [20] = { r = 255, g = 120, b = 40, size = 2, fanX = 10, fanY = -10 },
  [21] = { r = 220, g = 60, b = 20, size = 2, fanX = 10, fanY = -10 },
  [22] = { r = 255, g = 170, b = 70, size = 2, fanX = 10, fanY = -10 },
  [23] = { r = 150, g = 110, b = 60, size = 2, fanX = -10, fanY = -10 },
  [24] = { r = 190, g = 150, b = 80, size = 2, fanX = -10, fanY = -10 },
  [25] = { r = 80, g = 160, b = 255, size = 2, fanX = -10, fanY = 10 },
  [26] = { r = 40, g = 110, b = 230, size = 2, fanX = -10, fanY = 10 },
  [27] = { r = 240, g = 240, b = 130, size = 2, fanX = 10, fanY = 10 },
  [28] = { r = 165, g = 150, b = 125, size = 3 },
  [30] = { r = 170, g = 195, b = 215, size = 2 },
})
fill(Content.areaVisual, {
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
})
