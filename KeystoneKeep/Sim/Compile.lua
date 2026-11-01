local addonName, ns = ...

-- Content: its canonical hash, and the compiler that checks it and turns it
-- into the read-only spec a world runs on. Content distances are in arena
-- units and become 1/256 units here; ids become array indices.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Snapshot = Sim.Snapshot

local SUB = World.SUB
local MAX_ID = 1000000

local function hashValue(sink, v)
  local tv = type(v)
  if tv == "number" then
    sink:int(1)
    sink:int(v)
  elseif tv == "string" then
    sink:int(2)
    local n = string.len(v)
    sink:int(n)
    for i = 1, n do sink:int(string.byte(v, i)) end
  elseif tv == "table" then
    local keys, n = Int.sortedKeys(v)
    sink:int(3)
    sink:int(n)
    for i = 1, n do
      local k = keys[i]
      local item = v[k]
      if type(item) == "string" then error("content values must be integers", 0) end
      hashValue(sink, k)
      hashValue(sink, item)
    end
  else
    error("content holds a " .. tv, 0)
  end
end

-- Canonical hash of the simulation content: keys in byte order, integers
-- only. Presentation data (names, icons, colours) is not part of it.
function Sim.contentHash(content)
  local sink = Snapshot.newHasher()
  hashValue(sink, content)
  return Snapshot.digest(sink)
end

local function need(t, key, lo, hi)
  local v = t[key]
  if not Int.isInt(v) or v < lo or v > hi then
    error("content field " .. key .. " out of range", 0)
  end
  return v
end

local function opt(t, key, lo, hi, default)
  if t[key] == nil then return default end
  return need(t, key, lo, hi)
end

local function listCount(t)
  local n = 0
  if t == nil then return 0 end
  while t[n + 1] ~= nil do n = n + 1 end
  return n
end

-- Maps each entry's id to its index; ids must be unique.
local function indexById(list, n, what)
  local index = {}
  for i = 1, n do
    local id = need(list[i], "id", 1, MAX_ID)
    if index[id] then error("duplicate " .. what .. " id", 0) end
    index[id] = i
  end
  return index
end

local function compileStatus(t)
  return {
    id = t.id,
    period = opt(t, "period", 0, 100000, 0),
    power = opt(t, "power", 0, 1000000, 0),
    rankBp = opt(t, "rankBp", 0, 100000, 3500),
    duration = need(t, "duration", 1, 1000000),
    school = opt(t, "school", 0, 7, 0),
    mark = opt(t, "mark", 0, 1048576, 0),
  }
end

local function statusIndex(spec, id)
  if id == 0 then return 0 end
  local p = spec.statusIndex[id]
  if not p then error("content names an unknown status", 0) end
  return p
end

local function compileAbility(spec, t)
  local as = {
    id = t.id,
    act = need(t, "act", Defs.ACT_STRIKE, Defs.ACT_FIELD),
    cd = need(t, "cd", 1, 100000),
    range = opt(t, "range", 0, 140, 0) * SUB,
    minRange = opt(t, "minRange", 0, 140, 0) * SUB,
    school = need(t, "school", 1, 7),
    tags = opt(t, "tags", 0, 1048575, 0),
    power = opt(t, "power", 0, 1000000, 0),
    rankBp = opt(t, "rankBp", 0, 100000, 3500),
    status = statusIndex(spec, opt(t, "status", 0, MAX_ID, 0)),
    slowBp = opt(t, "slowBp", 0, 10000, 0),
    slowTicks = opt(t, "slowTicks", 0, 100000, 0),
    rootTicks = opt(t, "rootTicks", 0, 100000, 0),
    stunTicks = opt(t, "stunTicks", 0, 100000, 0),
    jumps = opt(t, "jumps", 1, 16, 1),
    jumpRange = opt(t, "jumpRange", 0, 140, 0) * SUB,
    falloff = opt(t, "falloff", 0, 10000, 0),
    radius = opt(t, "radius", 0, 140, 0) * SUB,
    cap = opt(t, "cap", 1, World.MAX_ENT, World.MAX_ENT),
    vsMark = opt(t, "vsMark", 0, 1048576, 0),
    vsBp = opt(t, "vsBp", -10000, 100000, 0),
    selN = 0, selFilter = {}, selScore = {}, selParam = {},
  }
  if as.range >= spec.spawnDist then error("an ability reaches past the spawn ring", 0) end
  local n = listCount(t.sel)
  if (as.act == Defs.ACT_STRIKE or as.act == Defs.ACT_CHAIN) and n == 0 then
    error("a targeted ability needs a selector", 0)
  end
  if n > 3 then error("at most three selector stages", 0) end
  for k = 1, n do
    local stage = t.sel[k]
    local filter = need(stage, "filter", Defs.F_ANY, Defs.F_MARK)
    local param = opt(stage, "param", 0, MAX_ID, 0)
    if filter == Defs.F_LACKS then param = statusIndex(spec, param) end
    as.selFilter[k] = filter
    as.selScore[k] = need(stage, "score", Defs.S_NEAREST, Defs.S_HPMAX)
    as.selParam[k] = param
  end
  as.selN = n
  return as
end

local function compileMods(list)
  local mods, n = {}, listCount(list)
  for i = 1, n do
    local m = list[i]
    mods[i] = {
      stat = need(m, "stat", 1, Defs.MOD_STATS),
      tag = opt(m, "tag", 0, 1048576, 0),
      school = opt(m, "school", 0, 7, 0),
      value = need(m, "value", -100000, 100000),
    }
  end
  return mods, n
end

-- Converts content into a read-only spec.
function Sim.compile(content)
  local spec = { hash = Sim.contentHash(content) }
  local rules = content.rules
  spec.armorK = need(rules, "armorK", 1, 100000)
  spec.spawnDist = need(rules, "spawnRadius", 1, 140) * SUB
  spec.unit = need(content, "unit", 1, 100000)

  spec.statusN = listCount(content.statuses)
  spec.statusIndex = indexById(content.statuses, spec.statusN, "status")
  spec.statuses = {}
  for i = 1, spec.statusN do spec.statuses[i] = compileStatus(content.statuses[i]) end

  spec.abilityN = listCount(content.abilities)
  spec.abilityIndex = indexById(content.abilities, spec.abilityN, "ability")
  spec.abilities = {}
  for i = 1, spec.abilityN do spec.abilities[i] = compileAbility(spec, content.abilities[i]) end

  local t = content.tower
  spec.tower = {
    kind = need(t, "kind", 1, 100000),
    hp = need(t, "hp", 1, 1000000000),
    armor = need(t, "armor", 0, 100000),
    radius = need(t, "radius", 1, 50) * SUB,
    x = need(t, "x", -100, 100) * SUB,
    y = need(t, "y", -100, 100) * SUB,
    abilityN = listCount(t.abilities),
    abilities = {},
  }
  spec.tower.mods, spec.tower.modN = compileMods(t.mods)
  if spec.tower.abilityN == 0 then error("the tower needs a base attack", 0) end
  for i = 1, spec.tower.abilityN do
    local a = spec.abilityIndex[t.abilities[i]]
    if not a then error("the tower names an unknown ability", 0) end
    spec.tower.abilities[i] = a
  end
  -- The base attack's reach: no enemy may stand beyond it.
  local reach = spec.abilities[spec.tower.abilities[1]].range

  spec.enemies = {}
  spec.enemyN = listCount(content.enemies)
  for i = 1, spec.enemyN do
    local e = content.enemies[i]
    local es = {
      kind = need(e, "kind", 1, 100000),
      hp = need(e, "hp", 1, 1000000000),
      armor = need(e, "armor", 0, 100000),
      radius = need(e, "radius", 1, 50) * SUB,
      speed = need(e, "speed", 1, 25600),
      damage = need(e, "damage", 0, 1000000),
      cooldown = need(e, "cooldown", 1, 100000),
      range = need(e, "range", 0, 140) * SUB,
      flags = opt(e, "flags", 0, Defs.FLAG_ELITE + Defs.FLAG_BOSS, 0),
    }
    if es.range > reach then error("an enemy outranges the tower", 0) end
    if es.kind == spec.tower.kind then error("duplicate content kind", 0) end
    for j = 1, i - 1 do
      if spec.enemies[j].kind == es.kind then error("duplicate content kind", 0) end
    end
    spec.enemies[i] = es
  end

  spec.waveN = listCount(content.waves)
  spec.waveAt = {}
  spec.groupN = 0
  spec.groupWave, spec.groupEnemy, spec.groupCount, spec.groupEvery, spec.groupAt = {}, {}, {}, {}, {}
  local last = 0
  for w = 1, spec.waveN do
    local wave = content.waves[w]
    local at = need(wave, "at", last, 10000000)
    last = at
    spec.waveAt[w] = at
    for g = 1, listCount(wave.groups) do
      local grp = wave.groups[g]
      local kind = need(grp, "enemy", 1, 100000)
      local e = 0
      for i = 1, spec.enemyN do
        if spec.enemies[i].kind == kind then e = i end
      end
      if e == 0 then error("wave group names an unknown enemy", 0) end
      local n = spec.groupN + 1
      spec.groupN = n
      spec.groupWave[n] = w
      spec.groupEnemy[n] = e
      spec.groupCount[n] = need(grp, "count", 1, 1000)
      spec.groupEvery[n] = need(grp, "every", 1, 100000)
      spec.groupAt[n] = at + need(grp, "delay", 0, 100000)
    end
  end
  return spec
end
