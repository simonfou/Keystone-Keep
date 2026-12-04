-- The class sets that play the roster of Content/Roster.lua: which sets
-- they are, the rules they read (the shared rules but the Skip heal and
-- the keystone step, and the run threats) and the other sets' rules;
-- then where an always-Skip run of each ends, a few seeds each, one row
-- a class.

local T = ...
local Sim, ns = T.Sim, T.ns
local test, eq, check = T.test, T.eq, T.check

local R = ns.Content.roster
local SHARED = ns.Content.shared.rules

-- Whether class's set plays the roster: its waves are the roster's.
local function onRoster(class)
  local set = ns.Content.sets[class]
  return set ~= nil and set.waves == R.waves
end

-- Per class on the roster and seed index i (seed 1000 + 7919 i), the
-- wave an always-Skip run at keystone 1 ends on; false for a class off
-- the roster, which has no Skip ends. Every class has an entry, in
-- Content.classes order, one a class with a blank line between, so that
-- a class that moves onto the roster changes its own line only and two
-- such changes merge apart.
local SKIP_SEEDS = 3
local SKIP_ENDS = {
  WARRIOR = "12 12 12",

  PALADIN = "11 11 11",

  HUNTER = "12 12 12",

  ROGUE = "11 11 11",

  PRIEST = "11 11 11",

  SHAMAN = "11 11 11",

  MAGE = "10 10 10",

  WARLOCK = "11 11 11",

  DRUID = "12 12 11",
}

test("roster sets: the roster's rules are the shared rules with no Skip heal, an 8% keystone step and four run threats; its sets read them",
  function()
  local n = 0
  for k, v in pairs(SHARED) do
    n = n + 1
    if k ~= "skipHealBp" then eq(R.rules[k], v, "the roster's " .. k) end
  end
  for k in pairs(R.rules) do
    check(k == "skipHealBp" or k == "keystoneBp" or k == "threats" or SHARED[k] ~= nil,
      "the roster's rules hold no " .. k .. " of their own")
  end
  check(n >= 6, "the shared rules read")
  eq(R.rules.skipHealBp, 0, "a Skip heals nothing")
  eq(SHARED.keystoneBp, nil, "the shared rules keep the default keystone step")
  eq(R.rules.keystoneBp, 800, "a keystone level adds 8%")
  eq(R.rules.threats, 4, "four run threats")
  local on, off, listed = 0, 0, {}
  for _, class in ipairs(ns.Content.classes) do
    listed[class] = true
    local set = ns.Content.sets[class]
    if set then
      local spec = Sim.compile(Sim.contentFor(class))
      if onRoster(class) then
        on = on + 1
        check(set.enemies == R.enemies, class .. ": the roster's enemies")
        check(set.rules == R.rules, class .. ": the roster's rules")
        eq(spec.skipHealBp, 0, class .. ": Skip heals nothing")
        eq(spec.keystoneBp, 800, class .. ": a keystone level adds 8%")
      else
        off = off + 1
        check(set.rules == SHARED, class .. ": the shared rules")
        eq(spec.skipHealBp, 300, class .. ": Skip heals 3%")
      end
    end
  end
  check(on >= 1, "a set on the roster")
  eq(off, 0, "every class set plays the roster")
  for class in pairs(SKIP_ENDS) do check(listed[class], class .. " has an entry in SKIP_ENDS but is not a class") end
end)

T.eachClass("roster sets: an always-Skip run ends on waves 8-14, on the wave it ended on", function(class)
  check(SKIP_ENDS[class] ~= nil, class .. " has an entry in SKIP_ENDS")
  if not onRoster(class) then
    eq(SKIP_ENDS[class], false, class .. " is off the roster: no Skip ends")
    return
  end
  eq(type(SKIP_ENDS[class]), "string", class .. " is on the roster: its Skip ends are pinned")
  local ends = {}
  for i = 1, SKIP_SEEDS do
    local seed = 1000 + 7919 * i
    local r = T.Balance.play(Sim, class, "skip", 1, seed)
    eq(r.status, "lost", class .. ", seed " .. seed)
    check(r.wave >= 8 and r.wave <= 14, ("%s, seed %d: ends on wave %d"):format(class, seed, r.wave))
    ends[i] = tostring(r.wave)
  end
  eq(table.concat(ends, " "), SKIP_ENDS[class], class .. ": the waves its always-Skip runs end on")
end, 1)
