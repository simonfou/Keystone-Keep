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
--   - for a family the class's feel option marks, its feel gate's verdict
--     at these seeds; with melee or ranged as the fifth argument, every
--     family picker's verdict against that role's default limits
--     instead, marked or not.
-- The measuring leaves the runs as they are: with verify, the tool plays
-- each seed plain and measured instead and compares the final world
-- hash, tick and status (exit code 1 on any difference).
-- Seed i is 1000 + 7919 * i, as for tools/balance.lua. The same arguments
-- print the same numbers.
-- Usage, from the repo root:
--   lua-5.1 tools/feel.lua [class|all] [pickers] [levels] [seeds] [verify|melee|ranged]
--   class: a class key or all (default all); pickers: comma list (default
--   greedy,family1,family2,family3; a class's family names work too);
--   levels: comma list (default 1); seeds: runs per cell (default 20);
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
local seedN = tonumber(arg[4]) or 20
local verify = arg[5] == "verify"
local asRole = (arg[5] == "melee" or arg[5] == "ranged") and arg[5] or nil
if arg[5] and not verify and not asRole then
  io.write("the fifth argument is verify, melee, ranged or nothing\n")
  os.exit(1)
end
local classes = {}
for _, class in ipairs(Content.classes) do
  if Content.sets[class] and (which == "ALL" or which == class) then classes[#classes + 1] = class end
end
if #classes == 0 then
  io.write("no class set named " .. which .. "\n")
  os.exit(1)
end
local seeds = Feel.seeds(seedN)

-- Names, for the report only.
local L = T.localeKeys()
local function str(key) return L[key] and L[key].text end
-- A kind of the shared roster by its name there; any other by its
-- number and, on a boss or an elite, that flag.
local kindName = {}
for name, k in pairs(Content.shared.kinds) do kindName[k] = name:lower() end
local function kindOf(k, content)
  if kindName[k] then return kindName[k] end
  for _, e in ipairs(content.enemies) do
    if e.kind == k then
      local flags = e.flags or 0
      if Sim.Int.hasBit(flags, Sim.Defs.FLAG_BOSS) then return ("kind %d (boss)"):format(k) end
      if Sim.Int.hasBit(flags, Sim.Defs.FLAG_ELITE) then return ("kind %d (elite)"):format(k) end
    end
  end
  return "kind " .. tostring(k)
end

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

local function pct(a, b)
  if b == 0 then return "-" end
  return ("%.1f%%"):format(100 * a / b)
end

local function sortedBy(t, value)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local va, vb = value(t[a]), value(t[b])
    if va ~= vb then return va > vb end
    return tostring(a) < tostring(b)
  end)
  return keys
end

local function report(cell, names, gate, ability, status)
  local s = Feel.stats(cell)
  local content = Content.sets[cell.class]
  local runs = cell.runs
  local w = io.write
  w(("\n%s %s%s, keystone %d, %d seeds: wins %.0f%%, mean wave %.1f [%s]\n"):format(cell.class, cell.picker,
    names and Balance.familyOf(cell.picker, names) and (" (" .. names[Balance.familyOf(cell.picker, names)] .. ")")
      or "", cell.level, runs, s.winRate, s.meanWave, table.concat(cell.results, " ")))
  w(("  damage %.0f/run: ordinary enemies %.1f%% within %d, MELEE %.1f%% (+DoT %.1f%%); "
    .. "all enemies %.1f%% within %d, MELEE %.1f%% (+DoT %.1f%%); MELEE damage within %d %.1f%%%s\n"):format(
    s.damage / runs, s.nearDamage, Feel.RING, s.meleeOrd, s.meleeDotOrd, s.nearDamageAll, Feel.RING, s.melee,
    s.meleeDot, Feel.RING, s.meleeNear, s.unattributed > 0 and (", unattributed %.1f%%"):format(s.unattributed) or ""))
  local top = {}
  for i, key in ipairs(sortedBy(cell.ab, function(a) return a.dmg end)) do
    if i > 5 then break end
    local a = cell.ab[key]
    local nm = key == "reflect" and "reflect" or key == "unattributed" and "unattributed"
      or (a.dot and status[a.id] or ability[a.id]) or key
    local tags = {}
    if a.melee then tags[#tags + 1] = "MELEE" end
    if a.role ~= "tower" and a.role ~= "dot" then tags[#tags + 1] = a.role end
    top[#top + 1] = ("%s%s %s"):format(nm, #tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or "",
      pct(a.dmg, s.damage))
  end
  w("  top sources: " .. table.concat(top, "; ") .. "\n")
  local function buckets(t)
    local out = {}
    for b = 1, 5 do out[b] = ("%s %.1f%%"):format(Feel.BUCKET_NAMES[b], t[b]) end
    return table.concat(out, ", ")
  end
  w(("  deaths %.1f/run: all %s\n"):format(s.deaths / runs, buckets(s.deathAll)))
  w(("    ordinary %s; %.1f%% within %d, %.1f%% beyond\n"):format(buckets(s.deathOrd), s.nearDeaths, Feel.RING,
    s.farDeaths))
  w(("  alive per tick: mean %.1f, median %d, p95 %d, max %d; ticks with %d+ within %d: %.1f%%\n"):format(
    s.aliveMean, s.aliveMedian, s.aliveP95, s.aliveMax, Feel.CROWD, Feel.RING, s.crowdTicks))
  local kinds = {}
  for i, k in ipairs(sortedBy(cell.takenKind, function(v) return v end)) do
    if i > 5 then break end
    kinds[#kinds + 1] = ("%s %s"):format(kindOf(k, content), pct(cell.takenKind[k], cell.taken))
  end
  w(("  damage taken %.0f/run (absorbed %s): melee %.1f%%, ranged %.1f%%, bolt %.1f%%; by kind %s\n"):format(
    cell.taken / runs, pct(cell.absorbed, cell.taken), s.takenCat.melee, s.takenCat.ranged, s.takenCat.bolt,
    #kinds > 0 and table.concat(kinds, ", ") or "-"))
  local killers = {}
  for _, k in ipairs(sortedBy(cell.killers, function(v) return v end)) do
    local kind, cat = k:match("^(%d+)/(.+)$")
    killers[#killers + 1] = ("%s/%s x%d"):format(kind and kindOf(tonumber(kind), content) or k, cat or "?",
      cell.killers[k])
  end
  if #killers > 0 then w("  killing blows in lost runs: " .. table.concat(killers, ", ") .. "\n") end
  if s.enemySide > 0 or s.enemySideDeaths > 0 then
    w(("  enemies hurt by enemies: damage %.0f/run, deaths %.1f/run\n"):format(s.enemySide / runs,
      s.enemySideDeaths / runs))
  end
  if gate then
    local missed = Feel.judge(s, gate)
    w(("  feel gate (%s): %s\n"):format(gate.role, #missed == 0 and "holds" or ("misses " .. table.concat(missed, "; "))))
  end
end

local bad = 0
for _, class in ipairs(classes) do
  local file = T.classFile(class)
  if not file then error("tests/classes/" .. class:lower() .. ".lua is missing: it names the families", 0) end
  local options = file.options or {}
  local names = options.families
  local gateOf = {}
  for _, g in ipairs(Feel.gates(options)) do gateOf[g.family] = g end
  local ability, status = namesOf(class)
  for _, level in ipairs(levels) do
    local at = Balance.loadoutAt(Sim, class, { nodes = 0, ult = 0, keep = {} }, level)
    for _, picker in ipairs(pickers) do
      if verify then
        for _, seed in ipairs(seeds) do
          local plain = Balance.play(Sim, class, picker, level, seed, at, { names = names })
          local r = Feel.play(Sim, class, picker, level, seed, at, { names = names }, Feel.newCell(class, picker, level))
          local same = Sim.hash(plain.world) == Sim.hash(r.world) and plain.tick == r.tick and plain.status == r.status
          if not same then bad = bad + 1 end
          io.write(("verify %s %s L%d seed %d: %s\n"):format(class, picker, level, seed, same and "same" or "DIFFERENT"))
        end
      else
        local cell = Feel.measure(Sim, class, picker, level, seeds, { names = names })
        local f = Balance.familyOf(picker, names)
        local gate = f and gateOf[f]
        if f and asRole then gate = Feel.gates({ feel = { [f] = asRole } })[1] end
        report(cell, names, gate, ability, status)
      end
    end
  end
end
if verify then
  io.write(bad == 0 and "verify: every measured run matches its plain run\n" or ("verify: " .. bad .. " runs differ\n"))
  os.exit(bad == 0 and 0 or 1)
end
