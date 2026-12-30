local addonName, ns = ...

-- The Rush: an unranked short run (design.md section 5). Each class's Rush
-- set is derived from its ranked set and hashed on its own, so that tuning
-- a Rush changes no ranked content hash, saved run or record.

local Content = ns.Content
local Int = ns.Sim.Int

local Rush = {}
Content.rush = Rush

Rush.WAVES = 10
Rush.WAVE_TICKS = 300
Rush.RARE_DRAFT = 4
Rush.KEYSTONE = 1

-- Enemy health and damage of a class's Rush, in percent of its ranked
-- waves' at keystone 1. Set per class so that a player who stays in one
-- family wins more than one Rush in three with every class, and about
-- three in five over the nine (tools/rush.lua).
Rush.SCALE_PCT = {
  WARRIOR = 138,
  PALADIN = 124,
  HUNTER = 112,
  ROGUE = 135,
  PRIEST = 118,
  SHAMAN = 99,
  MAGE = 97,
  WARLOCK = 118,
  DRUID = 125,
}

local function copy(t)
  local out = {}
  local keys, n = Int.sortedKeys(t)
  for i = 1, n do out[keys[i]] = t[keys[i]] end
  return out
end

-- The content set of class's Rush. It shares every table of the ranked set
-- it does not change.
function Rush.set(class)
  local base = Content.sets[class]
  local pct = Rush.SCALE_PCT[class]
  if not base or not pct then return nil end
  local set = copy(base)
  local waves = {}
  for i = 1, Rush.WAVES do
    local w = copy(base.waves[i])
    w.at = (i - 1) * Rush.WAVE_TICKS
    w.scale = Int.floorDiv(w.scale * pct, 100)
    waves[i] = w
  end
  set.waves = waves
  local rules = copy(base.rules)
  rules.rareDraft = Rush.RARE_DRAFT
  -- The loadout is given, not bought: no point cap may refuse it.
  rules.pointsPerLevel = 0
  set.rules = rules
  return set
end

-- The ids of the class tree's ultimate nodes, in tree order. spec is the
-- class's compiled Rush set.
function Rush.ultimates(spec)
  local out, n = {}, 0
  for i = 1, spec.nodeN do
    if spec.nodes[i].ultimate > 0 then
      n = n + 1
      out[n] = spec.nodes[i].id
    end
  end
  return out
end

-- The header of a new Rush: the placeable's node and the chosen
-- ultimate's, and nothing the player bought.
function Rush.header(spec, class, ult, seed)
  local nodes = 0
  for i = 1, spec.nodeN do
    local node = spec.nodes[i]
    if node.placeable == 1 or node.id == ult then nodes = nodes + node.bit end
  end
  local keep = {}
  for i = 1, spec.keepN do keep[i] = 0 end
  return { seed = seed, keystone = Rush.KEYSTONE, class = class, nodes = nodes, keep = keep, ult = ult }
end
