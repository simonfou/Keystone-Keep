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
