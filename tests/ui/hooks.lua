-- The overlay modules' hooks in UI/Board.lua on the mock client: what
-- Board calls on each of them, and when; the tower's class colour; what
-- a pooled texture keeps across entities; the mock's call counts.

local T = ...
local Sim, ns = T.Sim, T.ns
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

-- Each overlay module and the functions Board may call on it.
local MODULES = {
  { name = "Bars", fns = { "create", "reset", "entity", "finish" } },
  { name = "Tower", fns = { "create", "reset", "onEvent", "noteHidden", "render", "alpha" } },
  { name = "Labels", fns = { "create", "reset", "onEvent", "render" } },
  { name = "Bolts", fns = { "create", "reset", "onEvent", "render" } },
  { name = "Skin", fns = { "create", "reset", "onEvent", "render", "shown" } },
}
local RENDER_ORDER = "Bars.finish Tower.render Labels.render Bolts.render Skin.render"

-- The board and the overlay modules on a mock client, reading the looks
-- in content. Every module function logs its calls: calls["Bars.entity"]
-- lists each call's arguments, and order the render-phase calls by name.
local function hooked(content)
  local c = T.client()
  local bns = { Content = content or ns.Content }
  c.load("UI/Board.lua", bns)
  c.load("UI/Hero.lua", bns)
  for _, m in ipairs(MODULES) do c.load("UI/" .. m.name .. ".lua", bns) end
  local calls, order = {}, {}
  for _, m in ipairs(MODULES) do
    local M = bns[m.name]
    check(M, m.name .. " defines its module")
    for _, fn in ipairs(m.fns) do
      local f, key = M[fn], m.name .. "." .. fn
      check(type(f) == "function", key .. " is defined")
      local log = {}
      calls[key] = log
      M[fn] = function(...)
        log[#log + 1] = { ... }
        if fn == "finish" or fn == "render" then order[#order + 1] = key end
        return f(...)
      end
    end
  end
  local Board = bns.Board
  Board.create(c.UIParent):SetSize(500, 500)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  Board.setTime(1)
  return Board, c, calls, bns, order
end

local function count(calls, key) return #calls[key] end

-- The visible entity textures under frame (a single CENTER anchor).
local function entityTextures(c, frame)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, frame) and r:IsVisible() and #r.points == 1
      and r.points[1].point == "CENTER" then
      out[#out + 1] = r
    end
  end
  return out
end

local function rgb(t)
  local col = t.color
  return ("%.0f,%.0f,%.0f"):format(col[1] * 255, col[2] * 255, col[3] * 255)
end

-- A hand-built world on looks kinds 1 (the tower), 50 (hidden) and 60:
-- the tower in slot 1, a hidden ward in slot 2, an elite in slot 3, the
-- boss in slot 4 and a regular enemy in slot 5.
local LOOKS = {
  visual = {
    [1] = { r = 120, g = 160, b = 255 },
    [50] = { r = 1, g = 2, b = 3, hidden = true },
    [60] = { r = 200, g = 60, b = 60 },
  },
}
local function handWorld()
  local ent = {
    count = 5, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {},
    flags = {}, hp = {}, maxHp = {},
  }
  local kinds = { 1, 50, 60, 60, 60 }
  local flags = { 0, 0, 1, 2, 0 }
  for i = 1, ent.count do
    ent.alive[i], ent.id[i], ent.kind[i] = true, 100 + i, kinds[i]
    ent.team[i] = i <= 2 and World.TEAM_KEEP or World.TEAM_ENEMY
    ent.x[i], ent.y[i], ent.radius[i] = (i - 1) * 2048, (i - 3) * 1024, 1024
    ent.flags[i], ent.hp[i], ent.maxHp[i] = flags[i], 30 * i, 60 * i
  end
  return { arenaHalf = World.ARENA_HALF, tick = 10, ent = ent, towerSlot = 1, header = { class = "SHAMAN" } }
end

test("hooks: Board creates and resets every overlay module once, with the canvas and the board", function()
  local Board, _, calls = hooked(LOOKS)
  for _, m in ipairs(MODULES) do
    local log = calls[m.name .. ".create"]
    eq(#log, 1, m.name .. ": created once")
    check(log[1][2] == Board.frame, m.name .. ": given the board")
    local canvas = log[1][1]
    check(canvas and canvas.parent == Board.frame and canvas.kind == "Frame", m.name .. ": given the canvas")
  end
  Board.reset()
  Board.reset()
  for _, m in ipairs(MODULES) do eq(count(calls, m.name .. ".reset"), 2, m.name .. ": reset with the board") end
end)

test("hooks: every drained event reaches Tower, Labels, Bolts and Skin once, after the board's own handling", function()
  local Board, _, calls = hooked()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "TEST" })
  local events, last = 0, nil
  for _ = 1, 400 do
    Sim.step(w)
    Sim.drainEvents(w, function(...)
      events = events + 1
      last = { ... }
      Board.onEvent(...)
    end)
  end
  check(events > 10, "the run made events")
  for _, name in ipairs({ "Tower", "Labels", "Bolts", "Skin" }) do
    local log = calls[name .. ".onEvent"]
    eq(#log, events, name .. ": once per event")
    for k = 1, 6 do eq(log[#log][k], last[k], name .. ": argument " .. k) end
  end
end)

test("hooks: each render calls the overlay modules once, in order, with the tower's texture and size", function()
  local Board, c, calls, _, order = hooked(LOOKS)
  local w = handWorld()
  Board.render(w, 1)
  eq(table.concat(order, " "), RENDER_ORDER, "after the entity loop, in order")
  eq(count(calls, "Skin.shown"), 1, "Skin asked once")
  local scale = 500 / (2 * w.arenaHalf)
  local tr = calls["Tower.render"][1]
  check(tr[1] == w and tr[2] == scale and tr[3] == 1, "Tower.render: world, scale and now")
  local tex, px = tr[4], tr[5]
  check(tex and tex.kkId == 101, "Tower.render: the tower's texture")
  eq(px, tex.w, "Tower.render: the tower's size")
  eq(rgb(tex), "120,160,255", "the tower's look")
  local lr = calls["Labels.render"][1]
  check(lr[1] == w and lr[2] == scale and lr[3] == 1 and lr[4] == px, "Labels.render: world, scale, now, size")
  local br = calls["Bolts.render"][1]
  check(br[1] == scale and br[2] == 1, "Bolts.render: scale and now")
  local sr = calls["Skin.render"][1]
  check(sr[1] == w and sr[2] == scale and sr[3] == px, "Skin.render: world, scale and size")
  local bf = calls["Bars.finish"][1]
  check(bf[1] == w and bf[2] == scale, "Bars.finish: world and scale")
  eq(#entityTextures(c, Board.frame), 4, "every entity drawn but the hidden one")

  -- One Bars.entity per flagged entity, at its canvas offset and size.
  local bars = calls["Bars.entity"]
  eq(#bars, 2, "the elite and the boss")
  for k, slot in ipairs({ 3, 4 }) do
    local a, ent = bars[k], w.ent
    eq(a[1], ent.id[slot], "id")
    eq(a[2], ent.flags[slot], "flags")
    eq(a[3], ent.hp[slot], "hp")
    eq(a[4], ent.maxHp[slot], "maxHp")
    eq(a[5], ent.x[slot] * scale, "x on the canvas")
    eq(a[6], ent.y[slot] * scale, "y on the canvas")
    eq(a[7], ent.radius[slot] * 2 * scale, "drawn size")
  end
  Board.render(w, 1)
  eq(table.concat(order, " "), RENDER_ORDER .. " " .. RENDER_ORDER, "once more on the next render")
  eq(#bars, 4, "again on the next render")
end)

test("hooks: hidden looks are noted to Tower, and isTowerId holds for the tower and live hidden wards", function()
  local Board, _, calls = hooked(LOOKS)
  local w = handWorld()
  check(not Board.isTowerId(101), "nothing before the first render")
  Board.render(w, 1)
  local noted = calls["Tower.noteHidden"]
  eq(#noted, 1, "the hidden ward noted")
  check(noted[1][1] == 50 and noted[1][2] == 102, "with its kind and id")
  check(Board.isTowerId(101), "the tower")
  check(Board.isTowerId(102), "the hidden ward")
  check(not Board.isTowerId(103) and not Board.isTowerId(105), "not an enemy")
  check(not Board.isTowerId(nil), "not nil")
  w.ent.alive[2] = false
  Board.render(w, 1)
  eq(#noted, 1, "a dead ward is not noted")
  check(not Board.isTowerId(102), "nor counted as the tower")
  check(Board.isTowerId(101), "the tower still")
  Board.reset()
  check(not Board.isTowerId(101), "nothing after a reset")
end)

test("hooks: the tower's square leaves the board while the skin shows, and comes back", function()
  local Board, c, calls, bns = hooked(LOOKS)
  local w = handWorld()
  Board.render(w, 1)
  local drawn = c.drawn(Board.frame)
  local shown = true
  bns.Skin.shown = function() return shown end
  Board.render(w, 1)
  eq(c.drawn(Board.frame), drawn - 1, "the square hidden")
  local tex = calls["Tower.render"][2][4]
  check(tex and not tex:IsShown(), "Tower still gets the hidden square")
  shown = false
  Board.render(w, 1)
  eq(c.drawn(Board.frame), drawn, "the square back")
end)

test("hooks: a world without the overlay columns renders with every module loaded", function()
  local Board, c, calls = hooked(LOOKS)
  local ent = { count = 2, alive = { true, true }, id = { 1, 2 }, kind = { 1, 60 }, team = { 1, 2 },
    x = { 0, 2048 }, y = { 0, 0 }, radius = { 1024, 1024 } }
  Board.render({ arenaHalf = World.ARENA_HALF, tick = 1, ent = ent }, 1)
  eq(c.drawn(Board.frame), 2, "both drawn")
  eq(count(calls, "Bars.entity"), 0, "no bars without flags")
  check(calls["Tower.render"][1][4] == nil, "no tower without a tower slot")
  eq(rgb(entityTextures(c, Board.frame)[1]), "120,160,255", "the kind's own look without a header")
end)

-- The colour the tower of class draws after a few ticks of a run, and
-- after a hit's flash on it ends.
local function towerColour(class)
  local Board, _, calls = hooked()
  local w = Sim.newRun({ seed = 3, keystone = 1, class = class })
  for _ = 1, 5 do Sim.step(w) end
  Board.render(w, 1)
  local tex = calls["Tower.render"][1][4]
  check(tex, class .. ": the tower drawn")
  local first = rgb(tex)
  Board.onEvent("hit", 0, w.ent.id[w.towerSlot], nil, nil, 2)
  Board.render(w, 1)
  eq(rgb(tex), "255,255,255", class .. ": the flash")
  Board.setTime(2)
  Board.render(w, 1)
  eq(rgb(tex), first, class .. ": its colour after the flash")
  return first
end

test("hooks: the Warrior's tower draws in the class colour, the legacy set's in the shared tower look", function()
  eq(towerColour("WARRIOR"), "199,156,110", "the Warrior")
  eq(towerColour(T.LEGACY), "120,160,255", "the legacy set")
end)

test("hooks: a texture an ally leaves dimmed is at full alpha when another ally reuses it", function()
  local Board, c = hooked(LOOKS)
  local ent = { count = 3, alive = { true, false, false }, id = { 1, 0, 0 }, kind = { 1, 60, 60 },
    team = { World.TEAM_KEEP, World.TEAM_KEEP, World.TEAM_ENEMY }, x = { 0, 2048, 4096 }, y = { 0, 0, 0 },
    radius = { 1024, 1024, 1024 } }
  local w = { arenaHalf = World.ARENA_HALF, tick = 1, ent = ent }
  Board.render(w, 1)
  local list = entityTextures(c, Board.frame)
  eq(#list, 1, "the ally drawn")
  local tex = list[1]
  tex:SetAlpha(0.4)
  ent.alive[1] = false
  Board.render(w, 1)
  eq(#entityTextures(c, Board.frame), 0, "the ally gone")
  ent.alive[2], ent.id[2] = true, 2
  Board.render(w, 1)
  list = entityTextures(c, Board.frame)
  check(#list == 1 and list[1] == tex, "the other ally reuses the texture")
  eq(tex.alpha, 1, "at full alpha")
  eq(tex.sublevel, 2, "on the allies' sublevel")
  eq(rgb(tex), "200,60,60", "in its look")
  -- An enemy draws on a texture of its own frame, at full alpha too.
  ent.alive[3], ent.id[3] = true, 3
  Board.render(w, 1)
  list = entityTextures(c, Board.frame)
  eq(#list, 2, "the enemy drawn beside the ally")
  for _, t in ipairs(list) do
    if t ~= tex then
      check(t.parent ~= tex.parent, "on the enemies' frame")
      eq(t.alpha, 1, "the enemy at full alpha")
      eq(t.sublevel, 1, "on the enemies' sublevel")
    end
  end
end)

test("hooks: a steady frame of 500 entities with every module loaded makes no widget call", function()
  local Board, c = hooked(LOOKS)
  local n = 500
  local ent = { count = n, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {},
    flags = {}, hp = {}, maxHp = {} }
  for i = 1, n do
    ent.alive[i], ent.id[i] = true, i
    ent.kind[i] = i == 1 and 1 or i == 2 and 50 or 60
    ent.team[i] = i <= 2 and World.TEAM_KEEP or World.TEAM_ENEMY
    ent.x[i], ent.y[i], ent.radius[i] = (i % 25 - 12) * 1024, (math.floor(i / 25) - 10) * 1024, 512
    ent.flags[i], ent.hp[i], ent.maxHp[i] = i % 100 == 0 and 1 or 0, 10, 20
  end
  local w = { arenaHalf = World.ARENA_HALF, tick = 10, ent = ent, towerSlot = 1, header = { class = "WARRIOR" } }
  Board.capture(w)
  Board.render(w, 1)
  eq(c.drawn(Board.frame), n - 1, "every entity but the hidden one drawn")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
end)

test("hooks: the mock records vertex colours and texture coordinates, and counts widget calls", function()
  local c = T.client()
  local f = c.env.CreateFrame("Frame", nil, c.UIParent)
  local t = f:CreateTexture(nil, "ARTWORK")
  c.resetCalls()
  t:SetVertexColor(0.1, 0.2, 0.3)
  eq(table.concat(t.vertex, ","), "0.1,0.2,0.3,1", "the vertex colour, alpha 1 by default")
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  eq(table.concat(t.texCoord, ","), "0.08,0.92,0.08,0.92", "the texture coordinates")
  t:SetPoint("CENTER", f, "CENTER", 0, 0)
  t:SetAllPoints(f)
  t:Hide()
  t:Show()
  f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"):SetText("x")
  eq(c.calls.SetVertexColor, 1, "SetVertexColor")
  eq(c.calls.SetPoint, 1, "SetPoint, and not the anchors of SetAllPoints")
  eq(c.calls.Hide + c.calls.Show, 2, "Show and Hide")
  eq(c.calls.SetText, 1, "SetText")
  c.resetCalls()
  eq(c.calls.SetPoint, 0, "zeroed")
end)
