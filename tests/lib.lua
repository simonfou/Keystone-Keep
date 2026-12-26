-- Test library: the helpers every test file shares, the test registry and
-- the runner. tests/run.lua loads it with the repository root and gets the
-- table T back; tests/engine/*.lua, tests/ui/*.lua and tests/classes/*.lua
-- are each called with T. Plain lua-5.1.

local root = ...
local T = { root = root }

-- The program the environment variable names, or default without one,
-- quoted for a shell.
local function program(variable, default)
  local name = os.getenv(variable)
  if not name or name == "" then name = default end
  return "'" .. name:gsub("'", "'\\''") .. "'"
end
-- The Lua 5.1 interpreter and compiler the tests start.
T.LUA, T.LUAC = program("KK_LUA", "lua-5.1"), program("KK_LUAC", "luac-5.1")

local Loader = dofile(root .. "/tests/loader.lua")
local Lint = loadfile(root .. "/tests/lint.lua")(root, T.LUAC)
local ns = Loader.load(root)
local Sim = ns.Sim
local D = Sim.Defs

T.Loader, T.Lint, T.ns, T.Sim, T.D = Loader, Lint, ns, Sim, D
T.RUN_LIMIT = 20000

-- The legacy set (tests/legacy.lua): a class set on the legacy roster,
-- held fixed, that the tests of the engine, the UI, the tools and this
-- library play wherever they need a whole class set, so that none of
-- them follows a class file. It is loaded into ns like a content file,
-- after the addon's content, and is not shipped.
T.LEGACY = "LEGACY"

-- Loads tests/legacy.lua into ns (a loaded addon's), under the
-- simulation's sandbox: Content.legacy, Content.sets.LEGACY,
-- Content.legacyKinds, and the looks it adds where none is set.
function T.loadLegacy(into)
  local chunk = assert(loadfile(root .. "/tests/legacy.lua"))
  setfenv(chunk, Loader.makeEnv())
  chunk(Loader.ADDON, into)
end
T.loadLegacy(ns)

-- Real runs of the legacy set, which the records tests play again
-- (tests/engine/e20_records.lua owns what they are, and
-- tests/engine/e21_endless.lua what the Endless one is), as the balance
-- bot plays them (tests/balance.lua, placing and spending): its greedy
-- picker on seed 8919 at keystone 1, also with every talent and Keep rank
-- the level allows (full), also carried on into Endless (endless), and at
-- keystone 2; its second family's picker on seed 16838 at keystone 1.
T.LEGACY_RUNS = {
  win = { picker = "greedy", keystone = 1, seed = 8919 },
  fullWin = { picker = "greedy", keystone = 1, seed = 8919, full = true },
  endless = { picker = "greedy", keystone = 1, seed = 8919, endless = true },
  win2 = { picker = "greedy", keystone = 2, seed = 8919 },
  loss = { picker = "family2", keystone = 1, seed = 16838 },
}
local legacyRuns = {}

-- The ended world of T.LEGACY_RUNS[name], played once a process: callers
-- read it and never change it.
function T.legacyRun(name)
  local w = legacyRuns[name]
  if w then return w end
  local run = assert(T.LEGACY_RUNS[name], name)
  local loadout
  if run.full then
    local spec = Sim.compile(Sim.contentFor(T.LEGACY))
    local nodes, keep = 0, {}
    for i = 1, spec.nodeN do nodes = nodes + spec.nodes[i].bit end
    for i = 1, spec.keepN do keep[i] = spec.keep[i].ranks end
    loadout = T.Balance.loadoutAt(Sim, T.LEGACY, { nodes = nodes, keep = keep, top = 1 }, run.keystone)
  end
  w = T.Balance.play(Sim, T.LEGACY, run.picker, run.keystone, run.seed, loadout,
    { place = true, spend = true, endless = run.endless }).world
  legacyRuns[name] = w
  return w
end

-- The legacy set's options for the measures and the class-test helpers
-- (tests/generic.lua lists the keys).
T.LEGACY_OPTIONS = {
  quiet = {
    -- Call of the Elements' drop puts every totem down fresh; a drop
    -- shows no event of its own.
    [3] = "the drop shows as new totems only",
  },
  -- The Chain Lightning ultimate's tree nodes act on the enemies it hits,
  -- so they need enemies that live through it.
  step = function(w)
    if w.tick == 400 then
      local ent = w.ent
      for i = 1, ent.orderN do
        local s = ent.order[i]
        if ent.alive[s] and ent.team[s] == Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
      end
    end
  end,
  -- Lightning Shield answers hits on the tower: retaliation.
  support = { 324 },
  families = { "elemental", "enhancement", "restoration" },
}

---------------------------------------------------------------------------
-- Checks

function T.fail(msg, level)
  error(msg, (level or 1) + 1)
end
local fail = T.fail

function T.eq(actual, expected, what)
  if actual ~= expected then
    fail(("%s: expected %s, got %s"):format(what or "value", tostring(expected), tostring(actual)), 2)
  end
end

function T.check(cond, what)
  if not cond then fail(what or "check failed", 2) end
end
local check = T.check

---------------------------------------------------------------------------
-- Values

local function sortedKeysAny(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == "number" or ta == "string" then return a < b end
    return tostring(a) < tostring(b)
  end)
  return keys
end
T.sortedKeysAny = sortedKeysAny

-- Deterministic fingerprint of a value graph, for "nothing changed" checks.
local function fingerprint(v, seen, out)
  seen, out = seen or {}, out or {}
  local tv = type(v)
  if tv == "table" then
    if seen[v] then out[#out + 1] = "<cycle>" return out end
    seen[v] = true
    out[#out + 1] = "{"
    for _, k in ipairs(sortedKeysAny(v)) do
      out[#out + 1] = tostring(k) .. "="
      fingerprint(v[k], seen, out)
    end
    out[#out + 1] = "}"
    seen[v] = nil
  elseif tv == "number" then
    out[#out + 1] = string.format("%.17g", v)
  else
    out[#out + 1] = tv .. ":" .. tostring(v)
  end
  return out
end
T.fingerprint = fingerprint

function T.fp(v) return table.concat(fingerprint(v), ",") end

function T.deepCopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, item in pairs(v) do t[k] = T.deepCopy(item) end
  return t
end

---------------------------------------------------------------------------
-- Runs

-- Queues every scripted input whose tick is the world's current tick. A
-- log replays from its header this way: before each step, every entry of
-- the world's tick, in log order.
function T.feed(world, inputs, cursor)
  while cursor <= #inputs and inputs[cursor][1] <= world.tick do
    local inp = inputs[cursor]
    if inp[1] == world.tick then Sim.queueInput(world, inp[2], inp[3], inp[4]) end
    cursor = cursor + 1
  end
  return cursor
end

function T.cursorFor(inputs, tick)
  local c = 1
  while c <= #inputs and inputs[c][1] < tick do c = c + 1 end
  return c
end

-- A world's input log as T.feed's list of { tick, kind, a, b }.
function T.logInputs(w)
  local log, out = w.inputLog, {}
  for i = 1, log.n do out[i] = { log.tick[i], log.kind[i], log.a[i], log.b[i] } end
  return out
end

-- Steps world to its end or tick limit, feeding inputs from cursor (by
-- default the first entry of the world's tick). A world restored from a
-- snapshot resumes its own log at entry inputLog.n + 1: a refresh or a
-- banish applied at its tick is already in the log. Stops at a draft left
-- with nothing queued, which never advances.
function T.runToEnd(world, inputs, limit, cursor)
  inputs = inputs or {}
  cursor = cursor or T.cursorFor(inputs, world.tick)
  while world.status == "running" and world.tick < (limit or T.RUN_LIMIT) do
    cursor = T.feed(world, inputs, cursor)
    if world.draft.open == 1 and world.queue.n == 0 then break end
    Sim.step(world)
  end
  return world
end

-- Takes card id, or its Rank card when rank is given, through a draft of
-- one offer.
function T.own(w, id, rank)
  local d = w.draft
  d.open, d.offerN, d.card[1], d.rank[1] = 1, 1, w.spec.cardIndex[id], rank or 0
  check(Sim.Draft.pick(w, 1), "picked " .. id)
end

-- The open draft's offers: card id and rank (0 for the card itself).
function T.offers(w)
  local out = {}
  for i = 1, w.draft.offerN do
    out[i] = { id = w.spec.cards[w.draft.card[i]].id, rank = w.draft.rank[i], icon = w.spec.cards[w.draft.card[i]].icon }
  end
  return out
end

-- The row of ability id owned by slot s, or 0.
function T.ownedRow(w, id, s)
  local a = w.spec.abilityIndex[id]
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 and w.abl.spec[r] == a and w.abl.owner[r] == s then return r end
  end
  return 0
end

function T.rowCount(w, id)
  local a, n = w.spec.abilityIndex[id], 0
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 and w.abl.spec[r] == a then n = n + 1 end
  end
  return n
end

-- Steps once and returns the events of kind pushed, as tables.
function T.stepFor(w, kind)
  local out = {}
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  Sim.drainEvents(w, function(k, a, b, x, y, v)
    if k == kind then out[#out + 1] = { a = a, b = b, x = x, y = y, v = v } end
  end)
  return out
end

-- Steps w to limit, calling drive(w) (if given) then each(w) (if given)
-- before every step, and returns the ability ids its shot, arc, area and
-- interrupt events show firing.
function T.firedIds(w, limit, drive, each)
  local seen = {}
  while w.status == "running" and w.tick < limit do
    if drive then drive(w) end
    if each then each(w) end
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, val)
      if kind == "shot" or kind == "arc" or kind == "interrupt" then seen[val] = true end
      if kind == "area" then seen[b] = true end
    end)
  end
  return seen
end

-- collectgarbage("collect") can shrink the Lua stack, and growing it back
-- later counts as an allocation; a deep call first keeps it large.
local function growStack(n)
  if n > 0 then return 1 + growStack(n - 1) end
  return 0
end
T.growStack = growStack

function T.allocatedKB(fn)
  collectgarbage("collect")
  collectgarbage("stop")
  growStack(200)
  local before = collectgarbage("count")
  fn()
  local after = collectgarbage("count")
  collectgarbage("restart")
  return after - before
end

---------------------------------------------------------------------------
-- Content

T.Balance = dofile(root .. "/tests/balance.lua")
T.Feel = assert(loadfile(root .. "/tests/feel.lua"))(T.Balance)

-- The kind of the first ordinary enemy (no boss or elite flag) in a
-- content's own roster, for tests that need one plain enemy on the board.
function T.ordinaryEnemy(content)
  for _, e in ipairs(content.enemies) do
    local flags = e.flags or 0
    if not Sim.Int.hasBit(flags, D.FLAG_BOSS) and not Sim.Int.hasBit(flags, D.FLAG_ELITE) then return e.kind end
  end
  error("the roster holds no ordinary enemy")
end

-- Eight short waves that bring the legacy roster's swarmers, archers,
-- bruisers, casters, healers, elites and boss to the tower early, apart
-- from the real waves, so that card tests do not move with the balance of
-- the real ones. T.withToughWaves puts them on a content with the roster
-- they name.
local K = ns.Content.legacyKinds
T.TOUGH_WAVES = {
  { at = 0, groups = { { enemy = K.SWARMER, count = 10, every = 10, delay = 0 } } },
  { at = 300, groups = {
    { enemy = K.SWARMER, count = 14, every = 8, delay = 0 },
    { enemy = K.ARCHER, count = 3, every = 40, delay = 20 },
  } },
  { at = 600, groups = {
    { enemy = K.BRUISER, count = 3, every = 50, delay = 0 },
    { enemy = K.SWARMER, count = 16, every = 6, delay = 30 },
  } },
  { at = 900, groups = {
    { enemy = K.CASTER, count = 3, every = 40, delay = 0 },
    { enemy = K.SWARMER, count = 18, every = 6, delay = 20 },
    { enemy = K.ARCHER, count = 4, every = 30, delay = 40 },
  } },
  { at = 1200, groups = {
    { enemy = K.ELITE, count = 1, every = 1, delay = 0 },
    { enemy = K.SWARMER, count = 20, every = 5, delay = 10 },
    { enemy = K.HEALER, count = 2, every = 60, delay = 40 },
  } },
  { at = 1500, groups = {
    { enemy = K.BRUISER, count = 5, every = 30, delay = 0 },
    { enemy = K.CASTER, count = 4, every = 40, delay = 20 },
    { enemy = K.SWARMER, count = 24, every = 4, delay = 40 },
  } },
  { at = 1800, groups = {
    { enemy = K.ELITE, count = 2, every = 60, delay = 0 },
    { enemy = K.ARCHER, count = 6, every = 20, delay = 10 },
    { enemy = K.HEALER, count = 2, every = 60, delay = 30 },
    { enemy = K.SWARMER, count = 26, every = 4, delay = 40 },
  } },
  { at = 2100, groups = {
    { enemy = K.BOSS, count = 1, every = 1, delay = 0 },
    { enemy = K.SWARMER, count = 30, every = 4, delay = 20 },
    { enemy = K.CASTER, count = 3, every = 60, delay = 60 },
  } },
}

-- Puts waves (T.TOUGH_WAVES by default; any waves of the legacy roster)
-- on content c with a copy of the legacy roster (the legacy set's) in
-- place of c's own, so that they run whatever roster c holds. Returns c.
function T.withToughWaves(c, waves)
  c.enemies = T.deepCopy(ns.Content.legacy.enemies)
  c.waves = T.deepCopy(waves or T.TOUGH_WAVES)
  return c
end

-- "WARRIOR" -> "Warrior", the class's file name.
function T.className(class)
  return class:sub(1, 1) .. class:sub(2):lower()
end

local function readFile(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end
T.readFile = readFile

function T.fileExists(path)
  local f = io.open(path, "rb")
  if f then f:close() end
  return f ~= nil
end

-- Every locale file the TOC lists, in its order, as { name, text }.
function T.localeSources()
  local out = {}
  for _, rel in ipairs(Lint.addonFiles(readFile(root .. "/KeystoneKeep/KeystoneKeep.toc"))) do
    if rel:match("^Locales/") then
      out[#out + 1] = { name = rel, text = readFile(root .. "/KeystoneKeep/" .. rel) }
    end
  end
  return out
end

-- Every locale string, from the locale files the TOC lists, loaded in its
-- order as the client loads them: key -> { text, file }, the file being
-- the one that set it first. Returns that map and the L table.
function T.localeKeys()
  local lns, out = {}, {}
  for _, src in ipairs(T.localeSources()) do
    assert(loadfile(root .. "/KeystoneKeep/" .. src.name))(Loader.ADDON, lns)
    for k, v in pairs(lns.L) do
      if not out[k] then out[k] = { text = v, file = src.name } end
    end
  end
  return out, lns.L
end

-- The card text: CARD_<id>, CARD_<id>_FACE, CARD_<id>_TIP and
-- CARD_<id>_NOTE and _RANKS, each with the file that sets it.
function T.cardText()
  local keys, L = T.localeKeys()
  local out = {}
  for k, v in pairs(keys) do
    local id, part = k:match("^CARD_(%d+)(.*)$")
    if id then out[k] = { id = tonumber(id), part = part, text = v.text, file = v.file } end
  end
  return out, L
end

-- The keys file sets (keys as T.localeKeys returns them) that are not the
-- class's own, sorted: the class's own are CLASS_ and PLACE_<class>, the
-- card keys (and _RANKS) of each of its shown cards (neutral cards aside),
-- NODE_<class>_<n>[_FACE] and BRANCH_<class>_<b> for the nodes and
-- branches of its tree, ABILITY_<class>_<id> for each ability
-- Content.towerAbility names, and LOOK_<class>_<id>[_FACE, _TIP, _NOTE]
-- for each of its shown cards Content.cardLook gives a look.
function T.strayLocaleKeys(class, content, keys, file)
  local spec = Sim.compile(content)
  local neutral, cards, nodes, branches = {}, {}, {}, {}
  local own = ns.Content.towerAbility and ns.Content.towerAbility[class] or {}
  local looks = ns.Content.cardLook and ns.Content.cardLook[class] or {}
  for _, c in ipairs(ns.Content.shared.cards) do neutral[c.id] = true end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.hidden == 0 and not neutral[card.id] then cards[card.id] = true end
  end
  for _, node in ipairs(content.tree or {}) do
    nodes[node.id] = true
    if node.branch then branches[node.branch] = true end
  end
  local pipOf, stateOf = {}, {}
  for _, e in ipairs(ns.Content.pips[class] or {}) do pipOf[e.ctr] = true end
  for _, e in ipairs(ns.Content.towerState[class] or {}) do stateOf[e.buff or e.card or e.kind] = true end
  local out = {}
  for _, key in ipairs(sortedKeysAny(keys)) do
    if keys[key].file == file then
      local id = tonumber(key:match("^CARD_(%d+)$") or key:match("^CARD_(%d+)_FACE$")
        or key:match("^CARD_(%d+)_TIP$") or key:match("^CARD_(%d+)_NOTE$")
        or key:match("^CARD_(%d+)_RANKS$") or "")
      local node = tonumber(key:match("^NODE_" .. class .. "_(%d+)$")
        or key:match("^NODE_" .. class .. "_(%d+)_FACE$") or "")
      local branch = tonumber(key:match("^BRANCH_" .. class .. "_(%d+)$") or "")
      local ability = tonumber(key:match("^ABILITY_" .. class .. "_(%d+)$") or "")
      local look = tonumber(key:match("^LOOK_" .. class .. "_(%d+)$") or key:match("^LOOK_" .. class .. "_(%d+)_FACE$")
        or key:match("^LOOK_" .. class .. "_(%d+)_TIP$") or key:match("^LOOK_" .. class .. "_(%d+)_NOTE$") or "")
      local pip = key:match("^PIP_" .. class .. "_(%d+)$") or key:match("^PIP_" .. class .. "_(%d+)_TIP$")
      local state = key:match("^HEROSTATE_" .. class .. "_(%d+)$")
      local ok = key == "CLASS_" .. class or key == "PLACE_" .. class
        or (pip and pipOf[tonumber(pip)]) or (state and stateOf[tonumber(state)])
        or (id and cards[id]) or (node and nodes[node]) or (branch and branches[branch])
        or (ability and own[ability]) or (look and cards[look] and looks[look])
      if not ok then out[#out + 1] = key end
    end
  end
  return out
end

-- Each class but the Shaman numbers its ids in its own block of 1000:
-- class k's ids lie in k * 1000 + 1 .. k * 1000 + 999 (docs/classes.md).
T.CLASS_BLOCK = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, MAGE = 7, WARLOCK = 8, DRUID = 9 }
T.BLOCK_RANGES = {
  ability = { 1, 399 }, status = { 400, 449 }, buff = { 450, 499 }, counter = { 500, 549 },
  ward = { 600, 699 }, pet = { 700, 799 }, kind = { 800, 999 },
}
T.ROSTER_KINDS = { 40, 199 }

-- What breaks the rules that let class sets live side by side, for
-- entries { class, content, block } (block nil: the Shaman's own ids). A
-- card id, an ability id or a tower, ward or pet kind belongs to one class
-- (kind 1, the shared tower, excepted; the neutral cards and the shared
-- buffs are the shared tables themselves); no class kind is in the
-- roster's range; every set's enemies and waves are both the roster's
-- (Content.roster); a class's own ids stay in its block.
function T.classSetProblems(entries)
  local shared = ns.Content.shared
  local problems = {}
  local function bad(msg) problems[#problems + 1] = msg end
  local sharedTable, neutralId = {}, {}
  for _, c in ipairs(shared.cards) do
    sharedTable[c] = true
    neutralId[c.id] = true
  end
  for _, b in ipairs(shared.buffs) do sharedTable[b] = true end
  local cardOf, abilityOf, kindOf = {}, {}, {}
  for _, e in ipairs(entries) do
    local c, class, k = e.content, e.class, e.block
    local function inBlock(id, what)
      local r = T.BLOCK_RANGES[what]
      if k and (id < k * 1000 + r[1] or id > k * 1000 + r[2]) then
        bad(("%s: %s %.0f outside its block"):format(class, what, id))
      end
    end
    local function once(map, id, what)
      if map[id] and map[id] ~= class then bad(("%s %.0f in %s and %s"):format(what, id, map[id], class)) end
      map[id] = class
    end
    local roster = ns.Content.roster
    if c.enemies ~= roster.enemies or c.waves ~= roster.waves then
      bad(class .. ": enemies and waves are not both the roster's")
    end
    for _, card in ipairs(c.cards or {}) do
      if not sharedTable[card] then
        if neutralId[card.id] then bad(("%s: card %.0f is a neutral card's id"):format(class, card.id)) end
        once(cardOf, card.id, "card")
      end
    end
    for _, a in ipairs(c.abilities or {}) do
      once(abilityOf, a.id, "ability")
      inBlock(a.id, "ability")
    end
    for _, x in ipairs(c.statuses or {}) do inBlock(x.id, "status") end
    for _, x in ipairs(c.buffs or {}) do
      if not sharedTable[x] then inBlock(x.id, "buff") end
    end
    for _, x in ipairs(c.counters or {}) do inBlock(x.id, "counter") end
    local kinds = {}
    if c.tower.kind ~= 1 then kinds[#kinds + 1] = c.tower.kind end
    for _, x in ipairs(c.wards or {}) do
      inBlock(x.id, "ward")
      kinds[#kinds + 1] = x.kind
    end
    for _, x in ipairs(c.pets or {}) do
      inBlock(x.id, "pet")
      kinds[#kinds + 1] = x.kind
    end
    for _, kind in ipairs(kinds) do
      if kind >= T.ROSTER_KINDS[1] and kind <= T.ROSTER_KINDS[2] then
        bad(("%s: kind %.0f in the roster's range"):format(class, kind))
      end
      once(kindOf, kind, "kind")
      inBlock(kind, "kind")
    end
  end
  return problems
end

-- The class sets in Content.classes order, as classSetProblems entries.
function T.realSets()
  local out = {}
  for _, class in ipairs(ns.Content.classes) do
    local c = ns.Content.sets[class]
    if c then out[#out + 1] = { class = class, content = c, block = T.CLASS_BLOCK[class] } end
  end
  return out
end

---------------------------------------------------------------------------
-- The draft

-- The expected draft candidates, worked out from the rules: key "id:rank"
-- to weight.
function T.expectedCandidates(w)
  local spec, picks = w.spec, w.card.picks
  local spells, fams = 0, {}
  -- An owned slot card counts for needs and exclusions while its ward
  -- holds its slot.
  local function stands(c)
    local card = spec.cards[c]
    return picks[c] > 0 and (card.ward == 0 or w.elem.spec[card.elem] == card.ward)
  end
  local function tagOwned(t)
    if Sim.Int.hasBit(spec.tower.tags, t) then return true end
    local u = w.cache.ultimate
    if u > 0 and Sim.Int.hasBit(spec.abilities[u].tags, t) then return true end
    local p = spec.tower.placeable
    if p > 0 and Sim.Trigger.rowOf(w, p) > 0 and Sim.Int.hasBit(spec.abilities[p].tags, t) then return true end
    for c = 1, spec.cardN do
      if stands(c) and Sim.Int.hasBit(spec.cards[c].tags, t) then return true end
    end
    return false
  end
  -- Kit cards neither take a slot nor weigh their family.
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if picks[c] > 0 and card.kit == 0 then
      fams[card.family] = true
      if card.kind == D.CARD_SPELL and card.ward == 0 then spells = spells + 1 end
    end
  end
  local out = {}
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    local blocked = false
    for i = 1, card.excludeN do
      if stands(card.excludes[i]) then blocked = true end
    end
    local fw = (card.family > 0 and fams[card.family]) and spec.familyWeight or 1
    -- Tree and Keep cards are never offered; a card a node opens waits for it.
    if card.hidden == 1 or (card.gate > 0 and picks[spec.nodes[card.gate].card] == 0) then blocked = true end
    if picks[c] < card.maxPicks and not blocked and (card.needs == 0 or tagOwned(card.needs))
      and (card.needsCard == 0 or stands(card.needsCard))
      and (card.kind ~= D.CARD_SPELL or card.ward > 0 or spells < spec.tower.spellSlots) then
      out[card.id .. ":0"] = spec.rarityWeight[card.rarity] * fw
    end
    local rank = Sim.Draft.rank(w, c)
    if card.kind == D.CARD_SPELL and rank > 0 and rank < card.maxRank then
      out[card.id .. ":" .. (rank + 1)] = spec.rarityWeight[1] * fw
    end
  end
  return out
end

-- The engine's candidates for a draft agree with the rules: the same
-- cards and ranks, and every weight the deal left alone.
function T.checkCandidates(w, what)
  local cand = T.expectedCandidates(w)
  local n = 0
  for _ in pairs(cand) do n = n + 1 end
  local d = w.draft
  local k = d.n
  Sim.Draft.open(w, 1)
  for i = 1, Sim.World.OFFER_MAX do d.card[i], d.rank[i] = 0, 0 end
  d.open, d.n, d.offerN = 0, k, 0
  Sim.drainEvents(w, function() end)
  local got = w.cache.cand
  T.eq(got.n, n, what .. ": candidates")
  for i = 1, got.n do
    local key = w.spec.cards[got.card[i]].id .. ":" .. got.rank[i]
    check(cand[key], what .. ": " .. key .. " is not a candidate")
    if got.weight[i] > 0 then T.eq(got.weight[i], cand[key], what .. ": the weight of " .. key) end
  end
end

-- A fresh mock game client (tests/client.lua): T.client(opts).
T.client = assert(loadfile(root .. "/tests/client.lua"))(T).new
-- Real boards on it, for the tests of what abilities draw there.
T.Board = assert(loadfile(root .. "/tests/board.lua"))(T)

-- The messages a mock client's error handler got with no recorder
-- installed: T.run fails the test that left any.
T.handedErrors = {}

-- Those messages joined, emptied; nil when there are none.
function T.takeHandedErrors()
  local list = T.handedErrors
  if #list == 0 then return nil end
  local out = table.concat(list, " | ")
  for i = #list, 1, -1 do list[i] = nil end
  return out
end

-- Whether r and its parents up to root (excluded) are shown.
local function shownUnder(r, root)
  while r and r ~= root do
    if not r:IsShown() then return false end
    r = r.parent
  end
  return r == root
end
T.shownUnder = shownUnder

-- The enabled buttons shown inside f.
function T.enabledButtons(c, f)
  local out = {}
  for _, b in ipairs(c.frames) do
    if b.kind == "Button" and b ~= f and b.enabled and shownUnder(b, f) then
      out[#out + 1] = b
    end
  end
  return out
end

-- The window's title bar gear, which opens the options panel: the button
-- that draws the settings atlas, or nil.
function T.gear(c)
  for _, f in ipairs(c.frames) do
    for _, r in ipairs(f.children) do
      if f.kind == "Button" and r.kind == "Texture" and r.atlas == "GM-icon-settings" then return f end
    end
  end
end

-- The grip in the window's bottom right corner.
function T.grip(c)
  for _, f in ipairs(c.frames) do
    if f.parent == c.env.KeystoneKeepFrame and f.kind == "Button" and f.scripts.OnMouseDown then return f end
  end
end

-- The window's left and top sides, width and height.
function T.place(c)
  local l, r, b, t = T.sides(c, c.env.KeystoneKeepFrame)
  return ("%g %g %g %g"):format(l, t, r - l, t - b)
end

---------------------------------------------------------------------------
-- Geometry, in screen pixels from the mock's anchors: the panels' layout
-- checks.

local E = 1e-6

-- The width a text takes in a font of px pixels, in units: the client's
-- default font runs about 5 units a character at 10 px, in proportion to
-- the font's size.
function T.textUnits(text, px)
  return #text * 5 * px / 10
end

local function textWidth(f)
  return T.textUnits(f:GetText() or "", f.lineHeight or 10)
end

-- Region r's sides on the screen: left, right, bottom, top. A font string
-- has no height of its own: its box runs one line down from its top. One
-- anchored at a single point with no width of its own is as wide as its
-- text, on the side its point gives.
function T.sides(c, r)
  local l, b, w, h = c.rect(r)
  if not l then return nil end
  if r.kind == "FontString" then
    local top = b + h
    if #r.points == 1 and not r.w then
      w = textWidth(r) * r:GetEffectiveScale()
      local point = r.points[1].point
      if point:find("RIGHT") then
        l = l - w
      elseif not point:find("LEFT") then
        l = l - w / 2
      end
    end
    return l, l + w, top - (r.lineHeight or 0) * r:GetEffectiveScale(), top
  end
  return l, l + w, b, b + h
end

function T.within(c, r, l, rt, b, t)
  local rl, rr, rb, rtop = T.sides(c, r)
  return rl ~= nil and rl >= l - E and rr <= rt + E and rb >= b - E and rtop <= t + E
end

-- A line that the client cuts short rather than wraps: one line, a fixed
-- width from both its ends, inside the box l..rt.
function T.oneLineInside(c, f, l, rt, what)
  T.eq(f.wrap, false, what .. ": one line, never wrapped")
  local fl, fr = T.sides(c, f)
  T.check(#f.points == 2 and fr - fl > 0, what .. ": a fixed width, from both ends")
  T.check(fl >= l - E and fr <= rt + E, what .. ": inside its box")
  T.check(textWidth(f) * f:GetEffectiveScale() <= fr - fl + E,
    ("%s: its text %q, about %.0f units, fits its box"):format(what, f:GetText() or "", textWidth(f)))
end

-- Whether two rectangles { left, right, bottom, top } overlap.
function T.overlap(a, b)
  return a[1] < b[2] - E and b[1] < a[2] - E and a[3] < b[4] - E and b[3] < a[4] - E
end

-- Why the window's overlay breaks its rule, or nil: a shown overlay holds
-- the menu or exactly one panel, shown in it (visible and laid out with a
-- rectangle too while the window is), with at least one enabled button.
function T.overlayProblem(c, ns)
  local overlay, menu = ns.Window.overlayFrames()
  if not overlay then return nil end
  if not overlay:IsShown() then return nil end
  local held, names = {}, {}
  if menu:IsShown() then
    held[#held + 1] = menu
    names[#names + 1] = "menu"
  end
  -- Every panel built so far: a section's is built on its first open.
  local panels = {}
  for name in pairs(ns.Panels.frames) do panels[#panels + 1] = name end
  table.sort(panels)
  for _, name in ipairs(panels) do
    local p = ns.Panels.frames[name]
    if p:IsShown() then
      held[#held + 1] = p
      names[#names + 1] = name
    end
  end
  if #held ~= 1 then return ("the overlay holds %d of the menu and the panels: %s"):format(#held, table.concat(names, " ")) end
  local content = held[1]
  if overlay:IsVisible() and not content:IsVisible() then return names[1] .. " is shown but not visible" end
  if overlay:IsVisible() and not c.rect(content) then return names[1] .. " has no rectangle: the client draws none of it" end
  local buttons = T.enabledButtons(c, content)
  if #buttons == 0 then return names[1] .. " shows no enabled button" end
  if content == menu then
    -- A menu button leads on only with a label and an action.
    local led = 0
    for _, b in ipairs(buttons) do
      if b.text and b.text ~= "" and b.kkAction then led = led + 1 end
    end
    if led == 0 then return "menu shows no button with a label and an action" end
  end
  return nil
end

---------------------------------------------------------------------------
-- A won run in the window

-- Frames until a cleared wave's draft is over its pause and its panel
-- shows; none for a draft that does not wait.
function T.showDraft(c, ans)
  local frames = 0
  while ans.Driver.holdsDraft() do
    T.check(frames < 20, "the draft's pause ends")
    c.frame(0.05)
    frames = frames + 1
  end
end

-- Wins the run playing on client c, whose addon is ans, at its next tick.
function T.winNow(c, ans)
  local world, step = ans.Driver.getWorld(), ans.Sim.step
  ans.Sim.step = function(w)
    step(w)
    w.status = "won"
  end
  for _ = 1, 10 do
    if world.status ~= "running" then break end
    c.frame(0.05)
  end
  ans.Sim.step = step
  T.eq(world.status, "won", "the run won")
end

-- Wins a run of class at keystone level, on client c whose addon is ans,
-- for a profile whose best for the class is best, through the Driver;
-- returns its world. What that best reaches of the achievements is earned
-- before the run, as the wins that raised it would have earned it. With
-- pick, the first offer of the draft the run opens with is picked first,
-- which reports the run's progress as a step of it.
function T.winAt(c, ans, class, level, best, pick)
  local Main, P = ans.Main, ans.Sim.Progress
  if Main.runInProgress() then Main.abandon() end
  T.check(Main.setClass(class), class .. " chosen")
  P.unlock(ans.db.profile, class, level)
  P.class(ans.db.profile, class).best = best
  ans.Achievements.update()
  Main.setLevel(level, class)
  Main.newRun()
  local world = ans.Driver.getWorld()
  T.eq(world.header.keystone, level, "the run's keystone")
  -- The run's first frame asks for its items; the win comes later.
  c.frame(0.05)
  if pick then
    T.eq(ans.Panels.current(), "draft", "the run's first draft open")
    c.click(ans.Panels.frames.draft.offers[1])
    c.frame(0.05)
  end
  c.time = c.time + 1
  T.winNow(c, ans)
  return world
end

---------------------------------------------------------------------------
-- Registry and runner

T.tests = {}

-- What a test costs the shards when it states nothing, in seconds.
T.DEFAULT_COST = 0.1

-- class: the class key a class test belongs to; nil for a core test.
-- cost: about how many seconds the test runs, for a test far slower than
-- T.DEFAULT_COST, so that the shards share the slow ones out.
function T.test(name, fn, class, cost)
  T.tests[#T.tests + 1] = { name = name, fn = fn, class = class, cost = cost }
end

-- Registers a row of title for every class key, "<CLASS>: title", run as
-- fn(class) under that class's filter, so that a change to one class
-- fails only that class's row.
function T.eachClass(title, fn, cost)
  for _, class in ipairs(ns.Content.classes) do
    T.test(class .. ": " .. title, function() return fn(class) end, class, cost)
  end
end

-- The Lua files of tests/<dir>, sorted by name, so the load order never
-- depends on the directory listing.
function T.testFiles(dir)
  local p = io.popen("ls -1 '" .. root:gsub("'", "'\\''") .. "/tests/" .. dir .. "' 2>/dev/null")
  local out = {}
  for name in p:read("*a"):gmatch("[^\n]+") do
    if name:match("%.lua$") then out[#out + 1] = name end
  end
  p:close()
  table.sort(out, function(a, b) return a < b end)
  return out
end

-- Loads every tests/<dir>/*.lua, called with T; they register core
-- tests.
local function loadCoreTests(dir)
  for _, name in ipairs(T.testFiles(dir)) do
    assert(loadfile(root .. "/tests/" .. dir .. "/" .. name))(T)
  end
end

-- The engine tests, tests/engine/*.lua.
function T.loadEngineTests() loadCoreTests("engine") end

-- The UI tests, tests/ui/*.lua, which drive the addon on the mock client.
function T.loadUiTests() loadCoreTests("ui") end

T.classOptions = {}
T.skippedClasses = {}

-- What the class test file at path returns, called with T; nil when there
-- is no file there. A file that does not load raises its load error, and
-- one that returns no table raises too.
function T.loadClassFile(path, name)
  local chunk, err = loadfile(path)
  if not chunk then
    local f = io.open(path, "r")
    if not f then return nil end
    f:close()
    error(err, 0)
  end
  local file = chunk(T)
  if type(file) ~= "table" then error((name or path) .. " returns no table", 0) end
  return file
end

-- What tests/classes/<class>.lua returns, loaded once; nil without one.
local classFiles = {}
function T.classFile(class)
  if classFiles[class] == nil then
    local name = "tests/classes/" .. class:lower() .. ".lua"
    classFiles[class] = T.loadClassFile(root .. "/" .. name, name) or false
  end
  return classFiles[class] or nil
end

-- Loads tests/classes/<class>.lua for every class in Content.classes
-- order. A file returns { options, tests = { { name, fn, cost }, ... } },
-- cost optional (see T.test); a class with a set gets the generic class
-- tests (tests/generic.lua) with its options, then its own tests. A class
-- with no set is skipped. A file that names no class fails the load.
function T.loadClassTests()
  local byName = {}
  for _, name in ipairs(T.testFiles("classes")) do byName[name] = true end
  local generic, _, _, feelGate, optionProblems, crowdWorld, randomGate =
    assert(loadfile(root .. "/tests/generic.lua"))(T)
  -- What a feel gate test runs, the option check and the generic
  -- registration, for the tests of the gate and the options themselves,
  -- the tick time tests' crowd world, and the random gate's limit a class
  -- page states.
  T.feelGate, T.optionProblems, T.registerClass, T.crowdWorld = feelGate, optionProblems, generic, crowdWorld
  T.randomGate = randomGate
  for _, class in ipairs(ns.Content.classes) do
    local name = class:lower() .. ".lua"
    if not byName[name] then error("tests/classes/" .. name .. " is missing", 0) end
    byName[name] = nil
    local file = T.classFile(class)
    local options = file.options or {}
    T.classOptions[class] = options
    if ns.Content.sets[class] then
      generic(class, options)
      for _, t in ipairs(file.tests or {}) do T.test(class .. ": " .. t[1], t[2], class, t[3]) end
    else
      T.skippedClasses[#T.skippedClasses + 1] = class
    end
  end
  local extra = sortedKeysAny(byName)
  if #extra > 0 then error("tests/classes/" .. extra[1] .. " names no class", 0) end
end

-- The test selection for the KK_* filters (nil: unset):
--   only   a substring of the test name (KK_ONLY)
--   class  a comma list of class keys whose class tests run (KK_CLASS)
--   core   "0" drops the core tests (KK_CORE)
--   shard  "i/n": the i-th of n shards of the selected tests (KK_SHARD).
--          The costliest test goes first to the shard with the least
--          cost so far (ties: the lower shard), and each shard runs its
--          tests in registration order; at equal costs that deals every
--          n-th test from the i-th.
-- A class that does not exist, or filters that leave no test, raise an
-- error: a misspelled filter must not read as a pass.
function T.select(tests, f)
  local classes
  if f.class and f.class ~= "" then
    local known = {}
    for _, class in ipairs(ns.Content.classes) do known[class] = true end
    classes = {}
    for c in f.class:gmatch("[^,%s]+") do
      if not known[c:upper()] then
        error(("KK_CLASS: no class %s; the classes are %s"):format(c, table.concat(ns.Content.classes, ", ")), 0)
      end
      classes[c:upper()] = true
    end
  end
  local out = {}
  for _, t in ipairs(tests) do
    local keep = true
    if t.class == nil and f.core == "0" then keep = false end
    if t.class ~= nil and classes and not classes[t.class] then keep = false end
    if f.only and not t.name:find(f.only, 1, true) then keep = false end
    if keep then out[#out + 1] = t end
  end
  -- Before the shards are dealt: one past a small selection is empty and
  -- passes.
  if #out == 0 then
    local set = {}
    for _, v in ipairs({ { "KK_ONLY", f.only }, { "KK_CLASS", f.class }, { "KK_CORE", f.core } }) do
      if v[2] then set[#set + 1] = v[1] .. "=" .. v[2] end
    end
    error("no test matches " .. table.concat(set, " "), 0)
  end
  if f.shard and f.shard ~= "" then
    local i, n = f.shard:match("^(%d+)/(%d+)$")
    i, n = tonumber(i), tonumber(n)
    if not i or n < 1 or i < 1 or i > n then error("KK_SHARD must be i/n with 1 <= i <= n", 0) end
    local function cost(j) return out[j].cost or T.DEFAULT_COST end
    local order = {}
    for j = 1, #out do order[j] = j end
    table.sort(order, function(x, y)
      if cost(x) ~= cost(y) then return cost(x) > cost(y) end
      return x < y
    end)
    local load, mine = {}, {}
    for s = 1, n do load[s] = 0 end
    for _, j in ipairs(order) do
      local s = 1
      for o = 2, n do
        if load[o] < load[s] then s = o end
      end
      load[s] = load[s] + cost(j)
      mine[j] = s == i
    end
    local part = {}
    for j, t in ipairs(out) do
      if mine[j] then part[#part + 1] = t end
    end
    out = part
  end
  return out
end

-- What the per-test check fingerprints: the Sim modules and the content
-- every run reads (the class sets, the fixture, the shared tables), not
-- the many sets the tests build for themselves. KK_STRICT=1 fingerprints
-- the whole of Content after every test; the whole of it is checked once
-- at the end either way.
local function stateView(strict)
  if strict then return { Sim = ns.Sim, Content = ns.Content } end
  local Content, view = ns.Content, {}
  for k, v in pairs(Content) do
    if k ~= "sets" then view[k] = v end
  end
  local sets = { TEST = Content.sets.TEST }
  for _, class in ipairs(Content.classes) do sets[class] = Content.sets[class] end
  view.sets = sets
  return { Sim = ns.Sim, Content = view }
end

-- Runs test t's function; returns whether it passed and, when not, why.
-- An error a mock client's handler got with no recorder fails it.
function T.runOne(t)
  T.takeHandedErrors()
  local ok, err = xpcall(t.fn, debug.traceback)
  local handed = T.takeHandedErrors()
  if ok and handed then
    ok, err = false, "a Lua error reached the client's error handler: " .. handed
  end
  return ok, err
end

-- Runs the selected tests; returns true when every one passed.
function T.run()
  local selected = T.select(T.tests, {
    only = os.getenv("KK_ONLY"), class = os.getenv("KK_CLASS"),
    core = os.getenv("KK_CORE"), shard = os.getenv("KK_SHARD"),
  })
  local strict = os.getenv("KK_STRICT") == "1"
  local whole = T.fp({ Sim = ns.Sim, Content = ns.Content })
  local baseline = T.fp(stateView(strict))
  local passed, failed = 0, 0
  local started = os.clock()
  local shard = os.getenv("KK_SHARD")
  if not shard or shard == "" or shard:match("^1/") then
    for _, class in ipairs(T.skippedClasses) do io.write(("skip %s: no content\n"):format(class)) end
  end
  local sets = ns.Content.sets
  for _, t in ipairs(selected) do
    local t0 = os.clock()
    local had = {}
    for k in pairs(sets) do had[k] = true end
    local ok, err = T.runOne(t)
    if not ok then
      -- A failed test may stop before it takes off the sets it added:
      -- they go here, so that its failure is the only one it causes.
      local added = {}
      for k in pairs(sets) do
        if not had[k] then added[#added + 1] = k end
      end
      for _, k in ipairs(added) do sets[k] = nil end
    end
    if ok then
      local now = T.fp(stateView(strict))
      if now ~= baseline then
        ok, err = false, "module state changed (Sim or Content tables were written)"
        baseline = now
      end
    end
    local dt = os.clock() - t0
    if ok then
      passed = passed + 1
      io.write(("ok   %s (%.2fs)\n"):format(t.name, dt))
    else
      failed = failed + 1
      io.write(("FAIL %s (%.2fs)\n"):format(t.name, dt))
      io.write("     " .. tostring(err):gsub("\n", "\n     ") .. "\n")
    end
  end
  if T.fp({ Sim = ns.Sim, Content = ns.Content }) ~= whole then
    failed = failed + 1
    io.write("FAIL module state: the Sim or Content tables changed during the run\n")
  end
  io.write(("%d passed, %d failed, %d total (%.1fs)\n"):format(passed, failed, #selected, os.clock() - started))
  return failed == 0
end

return T
