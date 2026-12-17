-- Feel report: plays seeds of a class at keystone levels with scripted
-- pickers (tests/balance.lua), with tools/balance.lua's default loadout
-- (no tree nodes, no ultimate, no Keep ranks, the auto-placer off), and
-- prints for each picker and level what the runs feel like
-- (tests/feel.lua):
--   - the tower side's damage: the share that lands on an enemy within
--     28 of the tower, over ordinary enemies (no boss or elite flag) and
--     over all, the MELEE-tagged share beside it (direct hits, then with
--     the MELEE damage over time), and the top sources by ability;
--   - where enemies die, by distance bucket (0-16, 16-28, 28-45, 45-70,
--     beyond 70), every enemy and ordinary ones, and the share of
--     ordinary enemies that die within 28;
--   - density: enemies alive per tick (mean, median, 95th percentile,
--     max) and the share of ticks with 3 or more enemies within 28;
--   - the damage the tower takes (health removed and shield absorbed) by
--     source (melee hits, ranged attacks, cast bolts) and by enemy kind,
--     and what landed the killing blow in lost runs;
--   - the win rate and the mean wave reached;
--   - damage and deaths among enemies that enemies dealt, when any;
--   - fuse deaths (enemies that died with their own attack, in no share
--     above), per run, when any;
--   - enemy casts, when any started: per run, and the shares an Interrupt
--     ability stopped, that anything else stopped (a stun, a knock, a
--     lockout, a bolt out of reach) and that finished; then a line for
--     bolts, heals and summons, each by where the caster stood when the
--     cast started (within 28, 28-60, beyond 60);
--   - for a family the class's feel option marks, its feel gate's verdict
--     at these seeds, read on the set its gate plays: the class's own,
--     or the one the class's feelSets option names for the family, and
--     then the line names that set and a line of its numbers follows;
--     with melee or ranged as the fifth argument, every family picker's
--     verdict on the class's own set against that role's default limits
--     instead, marked or not.
-- The measuring leaves the runs as they are: with verify, the tool plays
-- each seed plain and measured instead and compares the final world
-- hash, tick and status (exit code 1 on any difference).
-- Seed i is 1000 + 7919 * i, as for tools/balance.lua. The same arguments
-- print the same numbers.
-- Usage, from the repo root:
--   lua-5.1 tools/feel.lua [class|all] [pickers] [levels] [seeds] [verify|melee|ranged]
--   class: a class key, legacy (the tests' legacy set) or all (default
--   all, the classes only); pickers: comma list (default
--   greedy,family1,family2,family3; a class's family names work too);
--   levels: comma list (default 1); seeds: runs per cell (default 20),
--   or the word gate for the feel gates' own seeds (Feel.gateSeeds of
--   the set played: on the roster, two seeds of each run threat);
--   verify: the word verify for the hash check; melee or ranged: the
--   role whose default limits judge every family picker

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local T = loadfile(root .. "/tests/lib.lua")(root)
local Sim, Balance, Feel, Content = T.Sim, T.Balance, T.Feel, T.ns.Content

local function list(s, default)
  if not s or s == "" then return default end
  local out = {}
  for item in s:gmatch("[^,]+") do out[#out + 1] = tonumber(item) or item end
  return out
end

local which = (arg[1] or "all"):upper()
local pickers = list(arg[2], { "greedy", "family1", "family2", "family3" })
local levels = list(arg[3], { 1 })
local gateSeeds = arg[4] == "gate"
local seedN = tonumber(arg[4]) or 20
local verify = arg[5] == "verify"
local asRole = (arg[5] == "melee" or arg[5] == "ranged") and arg[5] or nil
if arg[5] and not verify and not asRole then
  io.write("the fifth argument is verify, melee, ranged or nothing\n")
  os.exit(1)
end
-- The tests' legacy set (tests/legacy.lua) answers to its own key, with
-- its options, so that a test can read the report on a set no class file
-- moves; all plays the classes only.
local classes = {}
if which == T.LEGACY then classes[1] = T.LEGACY end
for _, class in ipairs(Content.classes) do
  if Content.sets[class] and (which == "ALL" or which == class) then classes[#classes + 1] = class end
end
if #classes == 0 then
  io.write("no class set named " .. which .. "\n")
  os.exit(1)
end
-- The seeds of a cell on set: the feel gates' own, or the first seedN.
local function seedsOf(set)
  if gateSeeds then return Feel.gateSeeds(Sim, set) end
  return Feel.seeds(seedN)
end

-- Names, for the report only.
local L = T.localeKeys()
local function str(key) return L[key] and L[key].text end
-- Ability and status names of a class: the tower's own string, else the
-- card that lists it (#k and the id for its later abilities), else the tree node
-- whose ultimate it is; a status by the abilities that put it.
local function namesOf(class)
  local content = Content.sets[class]
  local spec = Sim.compile(Sim.contentFor(class))
  local byAbility = {}
  for _, card in ipairs(content.cards or {}) do
    local cname = str("CARD_" .. card.id)
    for k, id in ipairs(card.abilities or {}) do
      if cname and byAbility[id] == nil then byAbility[id] = cname .. (k > 1 and (" #" .. k .. " [" .. id .. "]") or "") end
    end
  end
  for _, node in ipairs(content.tree or {}) do
    if node.ultimate and byAbility[node.ultimate] == nil then
      byAbility[node.ultimate] = str("NODE_" .. class .. "_" .. node.id)
    end
  end
  local ability, status = {}, {}
  for _, as in ipairs(spec.abilities) do
    ability[as.id] = str("ABILITY_" .. class .. "_" .. as.id) or byAbility[as.id] or ("ability " .. as.id)
  end
  for p, sp in ipairs(spec.statuses or {}) do
    local by = {}
    for _, as in ipairs(spec.abilities) do
      if as.status == p then by[#by + 1] = ability[as.id] end
    end
    status[sp.id] = (#by > 0 and table.concat(by, "/") or ("status " .. sp.id)) .. " over time"
  end
  return ability, status
end

-- Each cell's report is Feel.report (tests/feel.lua).
local bad = 0
for _, class in ipairs(classes) do
  local file = class == T.LEGACY and { options = T.LEGACY_OPTIONS } or T.classFile(class)
  if not file then error("tests/classes/" .. class:lower() .. ".lua is missing: it names the families", 0) end
  local options = file.options or {}
  local names = options.families
  local gateOf = {}
  for _, g in ipairs(Feel.gates(options)) do gateOf[g.family] = g end
  local setOf = options.feelSets or {}
  local ability, status = namesOf(class)
  for _, level in ipairs(levels) do
    local at = Balance.loadoutAt(Sim, class, { nodes = 0, ult = 0, keep = {} }, level)
    for _, picker in ipairs(pickers) do
      if verify then
        for _, seed in ipairs(seedsOf(class)) do
          local plain = Balance.play(Sim, class, picker, level, seed, at, { names = names })
          local r = Feel.play(Sim, class, picker, level, seed, at, { names = names }, Feel.newCell(class, picker, level))
          local same = Sim.hash(plain.world) == Sim.hash(r.world) and plain.tick == r.tick and plain.status == r.status
          if not same then bad = bad + 1 end
          io.write(("verify %s %s L%d seed %d: %s\n"):format(class, picker, level, seed, same and "same" or "DIFFERENT"))
        end
      else
        local cell = Feel.measure(Sim, class, picker, level, seedsOf(class), { names = names })
        local f = Balance.familyOf(picker, names)
        local gate = f and gateOf[f]
        local gateSet = gate and setOf[f]
        if f and asRole then gate, gateSet = Feel.gates({ feel = { [f] = asRole } })[1], nil end
        Feel.report(Sim, Content, cell, names, not gateSet and gate or nil, ability, status, io.write)
        if gateSet then
          local seeds = seedsOf(gateSet)
          local s = Feel.stats(Feel.measure(Sim, gateSet, picker, level, seeds, { names = names }))
          local missed = Feel.judge(s, gate)
          io.write(("  feel gate (%s) on %s: %s\n"):format(gate.role, gateSet,
            #missed == 0 and "holds" or ("misses " .. table.concat(missed, "; "))))
          io.write(("    %s, %d seeds: %s\n"):format(gateSet, #seeds, Feel.summary(s)))
        end
      end
    end
  end
end
if verify then
  io.write(bad == 0 and "verify: every measured run matches its plain run\n" or ("verify: " .. bad .. " runs differ\n"))
  os.exit(bad == 0 and 0 or 1)
end
