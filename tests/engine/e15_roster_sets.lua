-- The class sets that play the roster of Content/Roster.lua: which sets
-- they are, the rules they read (the shared rules but the Skip heal and
-- the keystone step, the run threats and the family pairs) and the other
-- sets' rules; then where an always-Skip run of each ends, a few seeds
-- each, one row a class.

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

  PALADIN = "12 12 11",

  HUNTER = "12 12 12",

  ROGUE = "13 12 11",

  PRIEST = "11 11 12",

  SHAMAN = "11 11 11",

  MAGE = "10 10 10",

  WARLOCK = "12 11 11",

  DRUID = "13 12 11",
}

test("roster sets: the roster's rules are the shared rules with no Skip heal, an 8% keystone step to level 5 and 2.5% above, Fortified at level 6 in place of that step, four run threats and eleven family pairs; its sets read them",
  function()
  local n = 0
  for k, v in pairs(SHARED) do
    n = n + 1
    if k ~= "skipHealBp" then eq(R.rules[k], v, "the roster's " .. k) end
  end
  for k in pairs(R.rules) do
    check(k == "skipHealBp" or k == "keystoneBp" or k == "keystoneHighFrom" or k == "keystoneHighBp"
      or k == "keystoneEase" or k == "affixes" or k == "keystoneSteps" or k == "threats" or k == "pairs"
      or SHARED[k] ~= nil,
      "the roster's rules hold no " .. k .. " of their own")
  end
  check(n >= 6, "the shared rules read")
  eq(R.rules.skipHealBp, 0, "a Skip heals nothing")
  eq(SHARED.keystoneBp, nil, "the shared rules keep the default keystone step")
  eq(R.rules.keystoneBp, 800, "a keystone level adds 8%")
  eq(R.rules.keystoneHighFrom, 5, "up to level 5")
  eq(R.rules.keystoneHighBp, 250, "and 2.5% a level above it")
  eq(SHARED.keystoneEase, nil, "the shared rules ease no level")
  eq(R.rules.keystoneSteps[6], 0, "level 6 takes no hidden step: Fortified is its pressure")
  eq(#R.rules.affixes, 5, "five affixes")
  local fortified = R.rules.affixes[1]
  eq(fortified.id .. " " .. fortified.from .. " " .. fortified.who .. " " .. fortified.hpBp .. " " .. fortified.dmgBp,
    "1 6 " .. Sim.Defs.AFFIX_REGULAR .. " 300 300", "Fortified: regular enemies, +3% health and damage, from level 6")
  local mortal = R.rules.affixes[2]
  eq(mortal.id .. " " .. mortal.kind .. " " .. mortal.from .. " " .. mortal.stepBp .. " " .. mortal.stacks .. " " .. mortal.ticks,
    "2 " .. Sim.Defs.AFFIX_WOUND .. " 7 900 10 100", "Mortal Wound: 9% a stack, ten stacks, 5 s, from level 7")
  local shout = R.rules.affixes[3]
  eq(shout.id .. " " .. shout.kind .. " " .. shout.from .. " " .. shout.bp .. " " .. shout.stacks .. " " .. shout.radius,
    "3 " .. Sim.Defs.AFFIX_BOLSTER .. " 7 200 5 20", "Bolstering: 2% a stack, from level 7")
  local tyrant = R.rules.affixes[4]
  eq(tyrant.id .. " " .. tyrant.kind .. " " .. tyrant.from .. " " .. tyrant.who .. " " .. tyrant.hpBp .. " " .. tyrant.dmgBp,
    "4 " .. Sim.Defs.AFFIX_SCALE .. " 8 " .. Sim.Defs.AFFIX_BOSSES .. " 600 600", "Tyrannical: elites and bosses, +6%, from level 8")
  eq(R.rules.keystoneSteps[7] .. R.rules.keystoneSteps[8] .. R.rules.keystoneSteps[9], "000", "levels 7 to 9 take no hidden step")
  local rage = R.rules.affixes[5]
  eq(rage.id .. " " .. rage.kind .. " " .. rage.from .. " " .. rage.bp, "5 " .. Sim.Defs.AFFIX_RAGE .. " 9 4000",
    "Raging: +40% under the low mark, from level 9")
  eq(R.rules.threats, 4, "four run threats")
  eq(R.rules.pairs, 11, "eleven family pairs")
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
        eq(spec.keystoneHighFrom, 5, class .. ": up to level 5")
        eq(spec.keystoneHighBp, 250, class .. ": 2.5% a level above it")
        eq(spec.pairN, 11, class .. ": eleven family pairs")
        -- The player's report that +1 cannot be passed even with every
        -- talent: +1 and +2 play 90% of the ladder's 10000 and 10800, and
        -- +3 up play the ladder's own numbers.
        for k, f in ipairs({ 9000, 9720, 11664, 12597, 13604, 13604, 13604, 13604, 13604 }) do
          local run = Sim.newRun({ seed = 7, keystone = k, class = class })
          eq(run.cache.enemyBp, f, class .. ": the scale at level " .. k)
          eq(run.cache.hpReg, k >= 6 and Sim.Int.bp(f, 10300) or f, class .. ": regular health at level " .. k)
          eq(run.cache.hpBig, k >= 8 and Sim.Int.bp(f, 10600) or f, class .. ": elite and boss health at level " .. k)
          eq(run.cache.dmgBig, k >= 8 and Sim.Int.bp(f, 10600) or f, class .. ": elite and boss damage at level " .. k)
        end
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

-- A card that only listens (no ability, ward or modifier of its own, each
-- of its triggers on one named ability) does nothing in a run where none
-- of those abilities can be owned. Beside each starter, with the whole
-- tree: when every card that brings them is shut out by the starter, the
-- draft must not offer the card. An ability no card brings (a pet's, a
-- ward's own) is not judged.
T.eachClass("roster sets: a card that only answers abilities a starter shuts out is not offered beside that starter",
  function(class)
    if not onRoster(class) then return end
    local D = Sim.Defs
    local at = T.Balance.loadoutAt(Sim, class, { nodes = 2 ^ 16 - 1, ult = 1 }, 9)
    local function run()
      return Sim.newRun({ seed = 3, keystone = 9, class = class, nodes = at.nodes, ult = at.ult, keep = at.keep })
    end
    local spec = run().spec
    local always, from = {}, {}
    for k = 1, spec.tower.abilityN do always[spec.tower.abilities[k]] = true end
    for c = 1, spec.cardN do
      local card = spec.cards[c]
      local function brings(a)
        if card.kit == 1 then
          always[a] = true
        else
          from[a] = from[a] or {}
          from[a][#from[a] + 1] = c
        end
      end
      for k = 1, card.abilityN do brings(card.abilities[k]) end
      if card.ward > 0 then
        local ward = spec.wards[card.ward]
        for k = 1, ward.abilityN do brings(ward.abilities[k]) end
      end
    end
    local function excludes(a, b)
      for k = 1, spec.cards[a].excludeN do
        if spec.cards[a].excludes[k] == b then return true end
      end
      return false
    end
    -- Whether card c can be owned in a run that started on card s: a
    -- starter shuts out only the cards it excludes.
    local function beside(c, s)
      return c == s or not excludes(c, s)
    end
    local starters, judged = 0, 0
    for s = 1, spec.cardN do
      if spec.cards[s].starter == 1 and spec.cards[s].kit == 0 then
        starters = starters + 1
        for c = 1, spec.cardN do
          local card = spec.cards[c]
          local listens = card.hidden == 0 and card.kit == 0 and card.starter == 0 and card.triggerN > 0
            and card.abilityN == 0 and card.ward == 0 and card.modN == 0
          local heard = false
          if listens then
            for k = 1, card.triggerN do
              local a = spec.triggers[card.triggers[k]].ability
              if a == 0 or always[a] or not from[a] then
                heard = true
              else
                for _, p in ipairs(from[a]) do
                  if beside(p, s) then heard = true end
                end
              end
            end
          end
          if listens and not heard then
            judged = judged + 1
            local w = run()
            T.own(w, spec.cards[s].id)
            local need = card.needsCard
            if need > 0 and need ~= s and beside(need, s) then T.own(w, spec.cards[need].id) end
            check(not T.expectedCandidates(w)[card.id .. ":0"],
              ("%s: card %d answers only abilities that starter %d shuts out, and is offered beside it"):format(class,
                card.id, spec.cards[s].id))
            T.checkCandidates(w, class .. " beside starter " .. spec.cards[s].id)
          end
        end
      end
    end
    eq(starters, 3, class .. ": three starters")
    -- The Shaman's Stormstrike Reset hears the Windfury swing alone: two
    -- starters shut it out.
    if class == "SHAMAN" then eq(judged, 2, "SHAMAN: Stormstrike Reset beside two starters") end
  end)
