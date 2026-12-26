-- A real board on the mock client, for the tests of what the tower's
-- abilities draw on it (tests/ui/impacts.lua and tests/ui/missiles.lua): a
-- run played in the window, and a board of real enemies standing still,
-- drawn by hand or by the driver.

local T = ...
local Sim = T.Sim
local World = Sim.World
local eq, check = T.eq, T.check

local UNIT = 256
local STEP = 0.05

local Board = {}

-- The addon started with its window open, on Forever, or on Classic Era
-- with era.
function Board.client(era)
  local c = T.client()
  if not era then c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", 16001 end end
  local ns = c.start()
  eq(ns.Client.key, era and "classic_era" or "forever", "the client")
  c.slash("/kk")
  return c, ns
end

-- The box around pictures: left, right, bottom and top from the board's
-- centre.
function Board.box(c, ns, list)
  local bl, br, bb, bt = T.sides(c, ns.Board.frame)
  local cx, cy = (bl + br) / 2, (bb + bt) / 2
  local L, R, B, Tp = math.huge, -math.huge, math.huge, -math.huge
  for _, r in ipairs(list) do
    local l, rt, b, t = T.sides(c, r)
    L, R, B, Tp = math.min(L, l), math.max(R, rt), math.min(B, b), math.max(Tp, t)
  end
  return L - cx, R - cx, B - cy, Tp - cy, br - bl
end

-- The ring of the token of enemy id, a texture of its own on the board.
function Board.ringOf(c, ns, id)
  for _, r in ipairs(c.regions) do
    if r.kkId == id and r:IsVisible() and c.under(r, ns.Board.frame) then return r end
  end
end

-- The centre of enemy id's token, in px from the board's centre, or nil.
function Board.middleOf(c, ns, id)
  local ring = Board.ringOf(c, ns, id)
  if not ring then return nil end
  local l, r, b, t = Board.box(c, ns, { ring })
  return (l + r) / 2, (b + t) / 2
end

-- A run started in the window as class, with cards picked, and the list
-- of the events its last frame drew; a hit's drawnX and drawnY are where
-- its enemy's token stood as it landed.
function Board.played(class, cards, seed, era)
  local c, ns = Board.client(era)
  c.slash("/kk class " .. class:lower())
  c.seedRandom(seed or 5)
  c.click(ns.Panels.frames.setup.start)
  local w = ns.Driver.getWorld()
  for _, id in ipairs(cards or {}) do T.own(w, id) end
  local events, real = {}, ns.Board.onEvent
  ns.Board.onEvent = function(kind, a, b, x, y, v)
    local e = { kind = kind, a = a, b = b, x = x, y = y, v = v }
    if kind == "hit" and a ~= b then e.drawnX, e.drawnY = Board.middleOf(c, ns, b) end
    events[#events + 1] = e
    return real(kind, a, b, x, y, v)
  end
  local function frame(elapsed)
    for i = #events, 1, -1 do events[i] = nil end
    local offer = ns.Panels.current() == "draft" and ns.Panels.frames.draft.offers[1]
    if offer and offer.enabled then c.click(offer) end
    c.frame(elapsed or STEP)
    return events
  end
  return c, ns, w, frame
end

-- Frames on until one drew an event found by find; returns it.
function Board.untilEvent(frame, w, find, what)
  for _ = 1, 6000 do
    if w.status ~= "running" then break end
    local events = frame()
    for k, e in ipairs(events) do
      if find(e, events[k + 1]) then return e, events[k + 1] end
    end
  end
  T.fail(what .. " never came")
end

-- Whether ability of w's class deals damage as it strikes: the simulation
-- pushes a hit for no other.
function Board.deals(w, ability)
  local as = w.spec.abilities[w.spec.abilityIndex[ability]]
  return as.power > 0 or as.perPoint > 0 or as.addCounter > 0
end

-- A board of real enemies of a class's run standing still, driven one
-- event at a time: strike(k, ability) sends the k-th enemy what the
-- simulation pushes for ability, its shot and, if it deals damage, its hit;
-- hit(k) lands a hit of the tower's with no shot, as a burn's tick does; and
-- render draws the board some seconds later.
function Board.still(class, era, n)
  local c, ns = Board.client(era)
  local w = Sim.newRun({ seed = 3, keystone = 1, class = class })
  for k = 1, w.spec.cardN do
    local card = w.spec.cards[k]
    if card.starter == 1 and card.hidden == 0 then
      T.own(w, card.id)
      break
    end
  end
  local foes = {}
  for _ = 1, 4000 do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    foes = {}
    for i = 1, w.ent.count do
      if w.ent.alive[i] and w.ent.team[i] == World.TEAM_ENEMY then foes[#foes + 1] = i end
    end
    if #foes >= n then break end
  end
  check(#foes >= n, n .. " enemies on the board")
  -- The board's modules read the run under way from the driver.
  ns.Driver.getWorld = function() return w end
  local s = { c = c, ns = ns, w = w, foes = foes, tower = w.ent.id[w.towerSlot], t = 100 }
  -- Spread out in two rows, clear of the tower and of each other.
  for k, i in ipairs(foes) do
    w.ent.x[i], w.ent.y[i] = ((k - 1) % 5 - 2) * 36 * UNIT, (k <= 5 and -1 or 1) * 60 * UNIT
  end
  function s.id(k) return w.ent.id[foes[k]] end
  function s.render(seconds)
    s.t = s.t + (seconds or 0)
    ns.Board.setTime(s.t)
    ns.Board.capture(w)
    ns.Board.render(w, 1)
  end
  function s.strike(k, ability)
    local i = foes[k]
    ns.Board.onEvent("shot", s.tower, w.ent.id[i], 0, 0, ability)
    if Board.deals(w, ability) then s.hit(k) end
  end
  function s.hit(k)
    local i = foes[k]
    ns.Board.onEvent("hit", s.tower, w.ent.id[i], w.ent.x[i], w.ent.y[i], 20)
  end
  -- The same hit without its shot, pushed by the simulation: the driver
  -- hands it to the board.
  function s.simHit(k)
    local i = foes[k]
    World.pushEvent(w, "hit", s.tower, w.ent.id[i], w.ent.x[i], w.ent.y[i], 20)
  end
  s.render()
  return s
end

-- Each way several steps come before one render: the seconds of each frame
-- up to it, and whether renders are slow, so that the driver skips the one
-- between them.
local SEVERAL = {
  { "two steps a frame", { 2 * STEP } },
  { "three steps a frame", { 3 * STEP } },
  { "a frame a step, its render skipped", { STEP, STEP }, true },
}

-- For each of those ways, has the driver run a still board s of make()
-- with step(s, n) in place of the simulation's n-th step, then calls
-- drawn(s, what) after the render.
function Board.severalSteps(make, step, drawn)
  for _, way in ipairs(SEVERAL) do
    local what, frames, slow = unpack(way)
    local s = make()
    local ns = s.ns
    local ms, renders, render = 0, 0, ns.Board.render
    ns.Api.profileMs = function() return ms end
    ns.Board.render = function(...)
      render(...)
      renders = renders + 1
      if slow then ms = ms + 2 end
    end
    local steps = 0
    ns.Sim.step = function()
      steps = steps + 1
      step(s, steps)
    end
    ns.Driver.setWorld(s.w)
    if slow then
      s.c.frame(0)
      eq(renders, 1, what .. ": renders before the steps")
    end
    local before = renders
    for _, seconds in ipairs(frames) do s.c.frame(seconds) end
    check(steps >= 2, what .. ": steps run, " .. steps)
    eq(renders - before, 1, what .. ": renders since the first step")
    drawn(s, what)
  end
end

return Board
