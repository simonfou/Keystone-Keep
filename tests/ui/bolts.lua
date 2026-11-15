-- UI/Bolts.lua on the mock client: the tracer a shot or a chain's arc
-- sends to the hit that follows it, the pool's cap, and its cost.

local T = ...
local Sim = T.Sim
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

local SIDE = 500
local POOL = 48

-- Bolts alone on a canvas of SIDE units for the arena: returns the
-- module, the client, the canvas and the canvas units per 1/256 unit.
local function bolts()
  local c = T.client()
  local bns = {}
  c.load("UI/Bolts.lua", bns)
  local canvas = c.env.CreateFrame("Frame", nil, c.UIParent)
  canvas:SetSize(SIDE, SIDE)
  canvas:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Bolts.create(canvas, canvas)
  return bns.Bolts, c, canvas, SIDE / (2 * World.ARENA_HALF)
end

-- The bolts shown under canvas, each a single CENTER anchor.
local function shown(c, canvas)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, canvas) and r:IsVisible() then
      check(#r.points == 1 and r.points[1].point == "CENTER", "a bolt has a single CENTER anchor")
      out[#out + 1] = r
    end
  end
  return out
end

local function textures(c, canvas)
  local n = 0
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, canvas) then n = n + 1 end
  end
  return n
end

local function near(a, b, what)
  check(math.abs(a - b) < 1e-6, what .. ": " .. tostring(a) .. " against " .. tostring(b))
end

-- A bolt's side: 1.5 arena units, at least 2.
local function side(scale)
  return math.max(2, 1.5 * 256 * scale)
end

local function rgb(t)
  return ("%.2f,%.2f,%.2f"):format(t.color[1], t.color[2], t.color[3])
end

test("bolts: a tower shot and its hit send one bolt from the tower to the target", function()
  local Bolts, c, canvas, scale = bolts()
  Bolts.onEvent("shot", 1, 7, 0, 0, 5)
  Bolts.onEvent("hit", 1, 7, 2048, -1024, 6)
  eq(Bolts.live(), 1, "one bolt")
  Bolts.render(scale, 10)
  local list = shown(c, canvas)
  eq(#list, 1, "drawn")
  local b = list[1]
  near(b.points[1].x, 0, "from the tower, x")
  near(b.points[1].y, 0, "from the tower, y")
  eq(b.sublevel, 3, "over the entities")
  near(b.w, side(scale), "its width")
  near(b.h, side(scale), "its height")
  Bolts.render(scale, 10.06)
  near(b.points[1].x, 1024 * scale, "halfway, x")
  near(b.points[1].y, -512 * scale, "halfway, y")
  check(b.alpha < 1, "fading on its way")
  Bolts.render(scale, 10.125)
  eq(#shown(c, canvas), 0, "gone once it reaches the target")
  eq(Bolts.live(), 0, "none in flight")
end)

test("bolts: a chain over N targets sends its shot's bolt and N-1 arcs", function()
  local Bolts, c, canvas, scale = bolts()
  local n = 4
  Bolts.onEvent("shot", 1, 10, 0, 0, 5)
  Bolts.onEvent("hit", 1, 10, 256, 0, 6)
  for k = 2, n do
    Bolts.onEvent("arc", 8 + k, 9 + k, 256 * (k - 1), 0, 5)
    Bolts.onEvent("hit", 1, 9 + k, 256 * k, 0, 6)
  end
  Bolts.render(scale, 1)
  local list = shown(c, canvas)
  eq(#list, n, "one bolt per target")
  local arcs = 0
  for _, b in ipairs(list) do
    if b.color[3] == 1 and b.color[1] < 1 then arcs = arcs + 1 end
  end
  eq(arcs, n - 1, "the arcs in their own colour")
end)

test("bolts: a shot with no target, a hit with no shot or a second hit makes no bolt", function()
  local Bolts, c, canvas, scale = bolts()
  Bolts.onEvent("shot", 1, 0, 0, 0, 5)
  Bolts.onEvent("hit", 1, 7, 512, 0, 6)
  eq(Bolts.live(), 0, "no target, no bolt")
  Bolts.onEvent("shot", 1, 7, 0, 0, 5)
  Bolts.onEvent("hit", 1, 7, 512, 0, 6)
  Bolts.onEvent("hit", 1, 7, 512, 0, 2)
  eq(Bolts.live(), 1, "the burn's tick after the hit sends none")
  -- A shot whose hit did not come before the render is dropped.
  Bolts.onEvent("shot", 1, 8, 0, 0, 5)
  Bolts.render(scale, 1)
  Bolts.onEvent("hit", 1, 8, 512, 0, 6)
  eq(Bolts.live(), 1, "a note dropped at the render")
  eq(#shown(c, canvas), 1, "only the first bolt drawn")
end)

test("bolts: the pool never passes 48, the newest replacing the oldest, and reset hides every bolt", function()
  local Bolts, c, canvas, scale = bolts()
  for k = 1, 100 do
    Bolts.onEvent("shot", 1, 100 + k, 0, 0, 5)
    Bolts.onEvent("hit", 1, 100 + k, 256 * (k % 40), 512, 6)
  end
  eq(Bolts.live(), POOL, "48 in flight")
  Bolts.render(scale, 1)
  eq(#shown(c, canvas), POOL, "48 drawn")
  eq(textures(c, canvas), POOL, "48 textures made")
  Bolts.reset()
  eq(#shown(c, canvas), 0, "none after a reset")
  eq(Bolts.live(), 0, "none in flight after a reset")
  -- Nothing noted before the reset survives it.
  Bolts.onEvent("shot", 1, 7, 0, 0, 5)
  Bolts.reset()
  Bolts.onEvent("hit", 1, 7, 512, 0, 6)
  eq(Bolts.live(), 0, "the note dropped")
  for k = 1, 60 do
    Bolts.onEvent("shot", 1, k, 0, 0, 5)
    Bolts.onEvent("hit", 1, k, 512, 0, 6)
  end
  Bolts.render(scale, 2)
  eq(textures(c, canvas), POOL, "the pool reused")
  -- A reused slot starts over: every bolt in flight draws at its source.
  eq(Bolts.live(), POOL, "48 in flight again")
  local list = shown(c, canvas)
  eq(#list, POOL, "every reused slot drawn at its first render")
  for _, b in ipairs(list) do
    near(b.points[1].x, 0, "a reused slot from its source, x")
    near(b.points[1].y, 0, "a reused slot from its source, y")
    near(b.w, side(scale), "a reused slot's size")
  end
  -- Once more after they all landed, wrapping the pool again.
  Bolts.render(scale, 3)
  eq(Bolts.live(), 0, "all landed")
  for k = 1, 30 do
    Bolts.onEvent("shot", 1, k, 0, 0, 5)
    Bolts.onEvent("hit", 1, k, 512, 0, 6)
  end
  Bolts.render(scale, 4)
  eq(#shown(c, canvas), 30, "a second round drawn at its first render")
end)

test("bolts: an enemy's shot, which carries no ability, draws in its own colour", function()
  local Bolts, c, canvas, scale = bolts()
  Bolts.onEvent("shot", 1, 7, 0, 0, 5)
  Bolts.onEvent("hit", 1, 7, 512, 0, 6)
  Bolts.onEvent("shot", 30, 1, 1024, 1024, 0)
  Bolts.onEvent("hit", 30, 1, 0, 0, 4)
  Bolts.onEvent("arc", 7, 8, 512, 0, 5)
  Bolts.onEvent("hit", 1, 8, 768, 0, 6)
  eq(Bolts.live(), 3, "three bolts")
  Bolts.render(scale, 1)
  local byX = {}
  for _, b in ipairs(shown(c, canvas)) do byX[b.points[1].x] = b end
  local tower, enemy, arc = byX[0], byX[1024 * scale], byX[512 * scale]
  check(tower and enemy and arc, "each from its source")
  check(rgb(enemy) ~= rgb(tower), "an enemy's bolt unlike the tower's: " .. rgb(enemy))
  check(rgb(enemy) ~= rgb(arc), "an enemy's bolt unlike an arc")
end)

-- A namespace for Bolts with a run under way: the tower's abilities 5
-- (ranged) and 6 (melee).
local function withRun(bns)
  local world = { spec = { abilityIndex = { [5] = 1, [6] = 2 },
    abilities = { { tags = 0 }, { tags = Sim.Defs.TAG_MELEE + 8 } } } }
  bns.Sim = Sim
  bns.Driver = { getWorld = function() return world end }
  return world
end

test("bolts: a melee ability sends no bolt, for its shot or its arc; a ranged one still does", function()
  local c = T.client()
  local bns = {}
  withRun(bns)
  c.load("UI/Bolts.lua", bns)
  local canvas = c.env.CreateFrame("Frame", nil, c.UIParent)
  canvas:SetSize(SIDE, SIDE)
  canvas:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  local Bolts = bns.Bolts
  Bolts.create(canvas, canvas)
  Bolts.onEvent("shot", 1, 7, 0, 0, 6)
  Bolts.onEvent("hit", 1, 7, 512, 0, 6)
  eq(Bolts.live(), 0, "a melee strike")
  Bolts.onEvent("arc", 7, 8, 512, 0, 6)
  Bolts.onEvent("hit", 1, 8, 768, 0, 6)
  eq(Bolts.live(), 0, "a melee ability's arc")
  -- A ranged shot whose hit has not come, then a melee strike on the same
  -- target: the strike's hit takes no bolt from the earlier note.
  Bolts.onEvent("shot", 1, 9, 0, 0, 5)
  Bolts.onEvent("shot", 1, 9, 0, 0, 6)
  Bolts.onEvent("hit", 1, 9, 512, 0, 6)
  eq(Bolts.live(), 0, "no bolt from a note the strike replaced")
  Bolts.onEvent("shot", 1, 7, 0, 0, 5)
  Bolts.onEvent("hit", 1, 7, 512, 0, 6)
  eq(Bolts.live(), 1, "a ranged shot")
  Bolts.onEvent("arc", 7, 8, 512, 0, 5)
  Bolts.onEvent("hit", 1, 8, 768, 0, 6)
  eq(Bolts.live(), 2, "a ranged ability's arc")
  Bolts.onEvent("shot", 30, 1, 1024, 1024, 0)
  Bolts.onEvent("hit", 30, 1, 0, 0, 4)
  eq(Bolts.live(), 3, "an enemy's shot")
  -- An ability the run does not know is no melee one.
  Bolts.onEvent("shot", 1, 10, 0, 0, 99)
  Bolts.onEvent("hit", 1, 10, 512, 0, 6)
  eq(Bolts.live(), 4, "an unknown ability")
end)

-- Plays class with card owned on the board for ticks, and returns how
-- many of the tower's targeted shots were melee and ranged, and how many
-- bolts each kind sent.
local function boltsOf(class, card, ticks)
  local c = T.client()
  local bns = { Content = T.ns.Content, Sim = Sim }
  c.load("UI/Board.lua", bns)
  c.load("UI/Bolts.lua", bns)
  local Board, Bolts = bns.Board, bns.Bolts
  Board.create(c.UIParent):SetSize(SIDE, SIDE)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  local w = Sim.newRun({ seed = 11, keystone = 1, class = class })
  bns.Driver = { getWorld = function() return w end }
  T.own(w, card)
  local out = { melee = 0, ranged = 0, meleeBolts = 0, rangedBolts = 0 }
  local now = 1
  -- The kind of the tower's last shot at each target since the last hit.
  local last = {}
  for _ = 1, ticks do
    if w.status ~= "running" then break end
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    local towerId = w.ent.id[w.towerSlot]
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local before = Bolts.live()
      if kind == "shot" and a == towerId and b and b > 0 and v and v > 0 then
        local spec = w.spec.abilities[w.spec.abilityIndex[v]]
        local k = Sim.Int.hasBit(spec.tags, Sim.Defs.TAG_MELEE) and "melee" or "ranged"
        out[k] = out[k] + 1
        last[b] = k
      elseif kind == "shot" or kind == "arc" then
        if b then last[b] = nil end
      end
      Board.onEvent(kind, a, b, x, y, v)
      if kind == "hit" and b and Bolts.live() > before and last[b] then
        out[last[b] .. "Bolts"] = out[last[b] .. "Bolts"] + 1
      end
      if kind == "hit" and b then last[b] = nil end
    end)
    now = now + 0.2
    Board.setTime(now)
    Board.render(w, 1)
  end
  return out
end

test("bolts: on the board, a Feral Druid's strikes send no bolt and a Moonkin's casts send theirs", function()
  local feral = boltsOf("DRUID", 768, 3000)
  check(feral.melee > 10, "the Feral tower struck: " .. feral.melee)
  eq(feral.meleeBolts, 0, "no bolt from a melee strike")
  -- Feral Charge reaches a caster far from the tower: no melee ability.
  check(feral.ranged > 0, "Feral Charge fired")
  eq(feral.rangedBolts, feral.ranged, "a bolt for each Feral Charge")
  local moonkin = boltsOf("DRUID", 24858, 3000)
  check(moonkin.ranged > 20, "the Moonkin tower cast: " .. moonkin.ranged)
  eq(moonkin.rangedBolts, moonkin.ranged, "a bolt for each cast that hit")
end)

-- The Warlock's set on the shared roster, whose archers and casters shoot
-- at the tower.
local SHOOTING_SET = T.sharedSet("WARLOCK")

test("bolts: in a run, enemies' shots carry no ability and the tower's carry one", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = SHOOTING_SET })
  local towerShots, enemyShots = 0, 0
  for _ = 1, 6000 do
    if (towerShots > 0 and enemyShots > 0) or w.status ~= "running" then break end
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 1) end
    Sim.step(w)
    local towerId = w.ent.id[w.towerSlot]
    Sim.drainEvents(w, function(kind, a, b, _, _, v)
      if kind == "shot" and b and b > 0 then
        if a == towerId then
          check(v and v > 0, "a tower shot names its ability")
          towerShots = towerShots + 1
        elseif b == towerId then
          eq(v, 0, "an enemy's shot at the tower")
          enemyShots = enemyShots + 1
        end
      end
    end)
  end
  check(towerShots > 0 and enemyShots > 0, "both seen")
end)

test("bolts: a frame costs one SetPoint and one SetAlpha per bolt in flight, and nothing with none", function()
  local Bolts, c, _, scale = bolts()
  Bolts.render(scale, 1)
  c.resetCalls()
  Bolts.render(scale, 1.01)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " with no bolt") end
  for k = 1, POOL do
    Bolts.onEvent("shot", 1, k, 0, 0, 5)
    Bolts.onEvent("hit", 1, k, 256 * k, 512, 6)
  end
  Bolts.render(scale, 2)
  c.resetCalls()
  Bolts.render(scale, 2.05)
  for name, k in pairs(c.calls) do
    local want = (name == "SetPoint" or name == "SetAlpha") and POOL or 0
    eq(k, want, name .. " with 48 bolts")
  end
end)

test("bolts: on the board, a Shaman's Chain Lightning arcs each send a bolt, and an abandon leaves none", function()
  local c = T.client()
  local bns = { Content = T.ns.Content }
  c.load("UI/Board.lua", bns)
  c.load("UI/Bolts.lua", bns)
  local Board, Bolts = bns.Board, bns.Bolts
  Board.create(c.UIParent):SetSize(SIDE, SIDE)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  local w = Sim.newRun({ seed = 11, keystone = 1, class = "SHAMAN" })
  T.own(w, 421)
  local arcs, seen = 0, 0
  local now = 1
  for _ = 1, 3000 do
    if arcs > 0 or w.status ~= "running" then break end
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    local spawnedBefore = Bolts.live()
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if kind == "arc" then arcs = arcs + 1 end
      Board.onEvent(kind, a, b, x, y, v)
    end)
    seen = Bolts.live() - spawnedBefore
    now = now + 0.05
    Board.setTime(now)
    Board.render(w, 1)
  end
  check(arcs > 0, "Chain Lightning arced")
  check(seen >= arcs + 1, "its shot and every arc in flight")
  Board.reset()
  eq(Bolts.live(), 0, "none in flight after the reset")
  Board.render({ arenaHalf = World.ARENA_HALF, tick = 0, ent = { count = 0 } }, 1)
  eq(c.drawn(Board.frame), 0, "nothing left drawn")
end)
