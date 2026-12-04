local addonName, ns = ...

-- Content every class shares: the neutral cards and the buff one of them
-- names, which each class set joins after its own; the shared rules, which
-- Content/Roster.lua copies field by field into the rules every class set
-- reads; the looks and the list of classes. The enemy roster and its waves
-- here are played by no class set, only in tests: every class plays
-- Content.roster. A class set never writes these tables; each set's
-- content hash covers what it takes. Distances are in arena units, times
-- in ticks (20 per second).

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local floorDiv = ns.Sim.Int.floorDiv

-- Enemy kinds 40-49; kind 1 is the tower every class may use.
local K_TOWER = 1
local K_SWARMER, K_BRUISER, K_ARCHER, K_CASTER, K_HEALER, K_ELITE, K_BOSS = 40, 41, 42, 43, 44, 45, 46
local K_RUNNER, K_ELITE_CASTER, K_MINIBOSS = 47, 48, 49
-- The buff the Sayge card grants; class buffs use other ids.
local SAYGE_BUFF = 6

local ST, T = D.CARD_STAT, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local BEAST, DEMON, UNDEAD, HUMANOID = D.CREATURE_BEAST, D.CREATURE_DEMON, D.CREATURE_UNDEAD, D.CREATURE_HUMANOID

local shared = {
  kinds = {
    SWARMER = K_SWARMER, BRUISER = K_BRUISER, ARCHER = K_ARCHER, CASTER = K_CASTER, HEALER = K_HEALER,
    ELITE = K_ELITE, BOSS = K_BOSS, RUNNER = K_RUNNER, ELITE_CASTER = K_ELITE_CASTER, MINIBOSS = K_MINIBOSS,
  },
  rules = {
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
  },
  enemies = {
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
  },
  waves = {},
  -- Neutral: world buffs and consumables, offered to every class after its
  -- own cards.
  cards = {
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
    { id = 23768, kind = T, rarity = RARE, icon = 134334,
      triggers = { { on = D.ON_WAVE, effect = D.EFF_BUFF, a = SAYGE_BUFF } } },
    { id = 24425, kind = T, rarity = EPIC, icon = 132107, needs = D.TAG_ULT,
      mods = { { stat = D.M_DAMAGE, tag = D.TAG_ULT, value = 3000 },
        { stat = D.M_BUFF_DURATION, tag = D.TAG_ULT, value = 3000 } } },
  },
  -- Appended after a class's own buffs.
  buffs = {
    { id = SAYGE_BUFF, duration = 200, mods = { { stat = D.M_DAMAGE, value = 2000 } } },
  },
}

-- A new list: a's entries, then b's. Neither list changes, so a class can
-- put the shared cards and buffs after its own.
function shared.join(a, b)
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

-- 19 waves of 30 s, then the boss's. A row is the wave's enemy health and
-- damage scale (bp), then its groups { kind, count }. Each group spreads
-- its spawns over the first 20 s of the wave, each one a second after the
-- one before it. Wave health (health x (Armor + 100) / 100, times the
-- scale) starts at 900 and grows 5% a wave, in a cycle of swarms, ranged
-- waves, Armor and casters; elites come on waves 5, 15 and 19, the
-- mini-boss on 10.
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
  shared.waves[w] = { at = (w - 1) * WAVE_TICKS, scale = row[1], groups = groups }
  w = w + 1
end

Content.shared = shared

-- Every class key, in the order the game lists classes. A key names a set
-- in Content.sets once that class has content.
Content.classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- Presentation only, outside the hashed content: Content.visual, a look
-- per content kind, and Content.areaVisual, an area flash colour per
-- ability id. Every class's keys share these two tables, so each set adds
-- its looks with addVisuals, which raises on a key that already has one
-- rather than let a later file overwrite it. Sizes are radii in arena
-- units.
local visual = Content.visual or {}
Content.visual = visual
local areaVisual = Content.areaVisual or {}
Content.areaVisual = areaVisual

-- Raises if a key of from already has a look in into.
local function checkFree(into, from, what, classKey)
  local keys, n = ns.Sim.Int.sortedKeys(from)
  local i = 1
  while i <= n do
    local k = keys[i]
    if into[k] ~= nil then error(classKey .. ": " .. what .. " " .. k .. " already has a look", 3) end
    i = i + 1
  end
end

local function addInto(into, from)
  local keys, n = ns.Sim.Int.sortedKeys(from)
  local i = 1
  while i <= n do
    into[keys[i]] = from[keys[i]]
    i = i + 1
  end
end

-- classKey names the set in the error; visuals is keyed by kind,
-- areaVisuals by ability id; either may be nil. Every key of both tables
-- is checked before either is added to, so nothing is added when a key
-- is taken.
function Content.addVisuals(classKey, visuals, areaVisuals)
  if visuals then checkFree(visual, visuals, "kind", classKey) end
  if areaVisuals then checkFree(areaVisual, areaVisuals, "ability", classKey) end
  if visuals then addInto(visual, visuals) end
  if areaVisuals then addInto(areaVisual, areaVisuals) end
end

Content.addVisuals("SHARED", {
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
