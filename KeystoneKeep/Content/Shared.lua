local addonName, ns = ...

-- Content every class shares: the neutral cards and the buff one of them
-- names, which each class set joins after its own; the shared rules, which
-- Content/Roster.lua copies field by field into the rules every class set
-- reads; the tower's look and the list of classes. Every class plays the
-- enemies and waves of Content.roster. A class set never writes these
-- tables; each set's content hash covers what it takes. Distances are in
-- arena units, times in ticks (20 per second).

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs

-- Kind 1 is the tower every class may use.
local K_TOWER = 1
-- The buff the Sayge card grants; class buffs use other ids.
local SAYGE_BUFF = 6

local ST, T = D.CARD_STAT, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4

local shared = {
  rules = {
    spawnRadius = 100,
    armorK = 100,
    -- The draft after the mini-boss wave opens on a Rare or better card.
    rareDraft = 10,
    -- A milestone pays one point, four per keystone level. The Keep and its
    -- cap read it from whichever class runs, so every class shares it.
    pointsPerLevel = 4,
    -- An enemy at or below this share of its health (bp) carries the low
    -- mark, for every class's executes; a blocked melee hit on the tower deals
    -- blockBp of its damage (bp). Compile checks both.
    lowHpBp = 2000,
    blockBp = 5000,
  },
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

-- Raises message unless ok: a content file's checks of its own tables
-- as it loads.
function shared.check(ok, message)
  if not ok then error(message, 2) end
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

-- The look of a creature that fights for the keep, which the board draws
-- as a token: the round portrait of display, a CreatureDisplayInfo id, in
-- a ring of the one colour every such creature wears, apart from every
-- enemy role's (Content/RosterLooks.lua) and every tint the board paints.
-- size is its radius in arena units, px its portrait's smallest side at
-- the default window. pet is true for the one that stays with the hero,
-- which draws over the others.
local FRIEND = { r = 200, g = 205, b = 215 }
function Content.summonLook(size, display, px, pet)
  return { r = FRIEND.r, g = FRIEND.g, b = FRIEND.b, size = size, display = display, px = px, pet = pet }
end

Content.addVisuals("SHARED", {
  [K_TOWER] = { r = 120, g = 160, b = 255, size = 8 },
})
