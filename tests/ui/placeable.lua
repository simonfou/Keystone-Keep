-- The placeable's icon on the board, asked for because a player could not
-- see the cooldown of the Hunter's trap or of the other classes' objects, and
-- the right click that player expected to place it with.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

local STEP = 0.05
local TRAP_DISCIPLINE = 1310496

-- Each class's object: the icon of its tree node and its wait in seconds
-- before talents and cards, as the approved drawing lists them, except that
-- Void Tendrils (spell_priest_voidtendrils) and Ring of Frost
-- (spell_frost_ring of frost) have the icons of their own spells, asked for
-- because a gear and a shadow doll do not fit those names.
local OBJECTS = {
  { "HUNTER", 135840, 45 }, { "WARRIOR", 132483, 100 }, { "PALADIN", 135127, 60 }, { "ROGUE", 132289, 40 },
  { "PRIEST", 537022, 60 }, { "SHAMAN", 136097, 120 }, { "MAGE", 464484, 60 }, { "WARLOCK", 136162, 60 },
  { "DRUID", 136063, 60 },
}

local function click(c, ns, mouseButton, dx, dy)
  local x, y = ns.Board.frame:GetCenter()
  c.cursorX, c.cursorY = x + (dx or 60), y + (dy or -40)
  c.mouseDown(ns.Board.frame, mouseButton)
  c.advance(0.25, STEP)
end

-- A run of class on its first wave. It owns the object unless without is
-- set: the object's tree node comes after an ultimate's, so both are bought,
-- at a keystone level whose cap fits them.
local function run(class, opts, without)
  local c = T.client(opts)
  local ns = c.start()
  c.slash("/kk")
  c.slash("/kk class " .. class:lower())
  local spec = ns.Main.spec()
  if not without then
    local ult, place
    for i = 1, spec.nodeN do
      if spec.nodes[i].ultimate > 0 and not ult then ult = i end
      if spec.nodes[i].placeable == 1 then place = i end
    end
    local cost = spec.nodes[ult].cost + spec.nodes[place].cost
    local level = math.max(1, math.ceil(cost / spec.pointsPerLevel))
    c.slash("/kk grant " .. cost)
    if level > 1 then
      c.slash("/kk unlock " .. level)
      while ns.Main.level() < level do c.click(ns.Panels.frames.setup.up) end
    end
    c.click(ns.Menu.tile("talents"))
    c.click(ns.Panels.frames.talents.nodes[ult])
    c.click(ns.Panels.frames.talents.nodes[place])
    c.click(ns.Panels.frames.talents.back)
  end
  c.seedRandom(3)
  c.click(ns.Panels.frames.setup.start)
  if ns.Panels.current() == "draft" then c.click(ns.Panels.frames.draft.offers[1]) end
  c.advance(1, STEP)
  return c, ns, ns.Driver.getWorld()
end

-- The icon's parts as the client holds them: the frame on the board whose
-- textures and number are the icon's.
local function icon(ns)
  for _, f in ipairs(ns.Board.frame.children) do
    local point = f.scripts and f.points[1]
    if point and point.point == "BOTTOMRIGHT" then
      local parts = { frame = f }
      for _, r in ipairs(f.children) do
        if r.kind == "FontString" then
          parts.number = r
        elseif r.layer == "ARTWORK" and r.sublevel == 1 then
          parts.shade = r
        elseif r.layer == "ARTWORK" then
          parts.art = r
        elseif r.sublevel == 0 then
          parts.gold = r
        end
      end
      return parts
    end
  end
  error("no icon on the board", 2)
end

local function shows(ns, seconds, what)
  local i = icon(ns)
  check(i.frame:IsShown(), what .. ": the icon shows")
  if seconds == 0 then
    check(not i.art.desaturated, what .. ": in colour")
    check(i.gold:IsShown(), what .. ": the gold edge")
    check(not i.number:IsShown(), what .. ": no number")
    check(not i.shade:IsShown(), what .. ": no dark part")
  else
    check(i.art.desaturated, what .. ": grey")
    check(not i.gold:IsShown(), what .. ": no gold edge")
    check(i.number:IsShown(), what .. ": the number shows")
    eq(i.number.text, tostring(seconds), what .. ": the seconds")
    check(i.shade:IsShown(), what .. ": the dark part")
  end
end

-- The dark part's height over the icon's side.
local function dark(ns)
  local i = icon(ns)
  return i.shade:GetHeight() / i.frame:GetHeight()
end

local function near(actual, expected, what)
  check(math.abs(actual - expected) <= 0.011, ("%s: %.3f, not %.3f"):format(what, actual, expected))
end

-- The window's status line: its one unwrapped font string.
local function line(c)
  for _, r in ipairs(c.env.KeystoneKeepFrame.children) do
    if r.kind == "FontString" and r.wrap == false then return r.text end
  end
end

test("placeable: each class's icon and line read the full wait, 10 less ten seconds later, then ready", function()
  for _, object in ipairs(OBJECTS) do
    local class, texture, wait = object[1], object[2], object[3]
    local c, ns, world = run(class)
    local ready = string.format(ns.L.PLACE_READY_FMT, ns.L["PLACE_" .. class])
    eq(icon(ns).art.file, texture, class .. ": the object's icon")
    shows(ns, 0, class .. " before")
    eq(line(c), ready, class .. " before: the line")
    click(c, ns, "LeftButton")
    shows(ns, wait, class .. " placed")
    eq(tonumber(line(c):match("(%d+) s$")), wait, class .. " placed: the line's seconds")
    near(dark(ns), 1, class .. ": all dark when placed")
    c.advance(10, STEP)
    shows(ns, wait - 10, class .. " ten seconds on")
    eq(tonumber(line(c):match("(%d+) s$")), wait - 10, class .. " ten seconds on: the line's seconds")
    near(dark(ns), (wait - 10) / wait, class .. ": the share still to run")

    local row = ns.Sim.Trigger.rowOf(world, world.spec.tower.placeable)
    local frames = 0
    repeat
      if ns.Panels.current() == "draft" then
        local offer = ns.Panels.frames.draft.offers[1]
        if offer.enabled then c.click(offer) end
      end
      c.frame(STEP)
      frames = frames + 1
      check(world.status == "running" and frames < 4000, class .. ": the wait ends during the run")
    until world.abl.acc[row] <= 0
    c.advance(0.25, STEP)
    shows(ns, 0, class .. " ready again")
    eq(line(c), ready, class .. " ready again: the line")
  end
end, nil, 20)

test("placeable: every tree node named for the object shows its icon", function()
  for _, object in ipairs(OBJECTS) do
    local class, texture = object[1], object[2]
    local _, ns, world = run(class)
    local name = ns.L["PLACE_" .. class]
    for i = 1, world.spec.nodeN do
      local node = world.spec.nodes[i]
      local title = ns.L["NODE_" .. class .. "_" .. node.id]
      if node.placeable == 1 or title:sub(1, #name) == name then
        eq(ns.Panels.frames.talents.nodes[i].icon.file, texture, class .. ": " .. title .. " in the tree")
      end
    end
  end
end, nil, 2)

test("placeable: with Trap Discipline a new trap's icon starts at 27", function()
  local c, ns, world = run("HUNTER")
  T.own(world, TRAP_DISCIPLINE)
  click(c, ns, "LeftButton")
  shows(ns, 27, "placed")
  near(dark(ns), 1, "all dark when placed")
end)

test("placeable: a run restored mid-wait shows the wait left, and a paused run's number stands still", function()
  local c, ns = run("HUNTER")
  click(c, ns, "LeftButton")
  c.advance(10, STEP)
  c.fire("PLAYER_LOGOUT")
  local r = T.client({ saved = deepCopy(ns.db) })
  local rns = r.start()
  r.slash("/kk")
  shows(rns, 35, "restored")
  near(dark(rns), 35 / 45, "restored: the share still to run")
  r.advance(5, STEP)
  shows(rns, 35, "paused five seconds")
end)

test("placeable: a right click places the object as a left click does, also where the icon stands", function()
  for _, button in ipairs({ "LeftButton", "RightButton" }) do
    local c, ns, world = run("HUNTER")
    local i = icon(ns)
    eq(#c.takesMouse(i.frame), 0, "the icon takes no mouse, so its clicks reach the board")
    click(c, ns, "MiddleButton")
    shows(ns, 0, "a middle click")
    local x, y = i.frame:GetCenter()
    local bx, by = ns.Board.frame:GetCenter()
    click(c, ns, button, x - bx, y - by)
    shows(ns, 45, button .. " on the icon")
    c.advance(5, STEP)
    click(c, ns, button)
    shows(ns, 40, button .. " while waiting")
    local placed = 0
    for k = 1, world.inputLog.n do
      if world.inputLog.kind[k] == "place" then placed = placed + 1 end
    end
    eq(placed, 1, button .. ": one placement")
  end
end)

test("placeable: the icon stays in the board's bottom right corner at the smallest window and at both default windows", function()
  local cases = {
    { "768 units tall", { screenW = 1365, screenH = 768 }, nil, 23, 12 },
    { "1200 units tall", { screenW = 2133, screenH = 1200 }, nil, 32, 16 },
    { "the smallest window", { screenW = 1365, screenH = 768 }, { point = "CENTER", relPoint = "CENTER", x = 0, y = 0, w = 1, h = 1 }, 20, 11 },
    { "a large window dragged to its smallest", { screenW = 2133, screenH = 1200 }, "shrink", 20, 11 },
  }
  for _, case in ipairs(cases) do
    local what, screen, geometry, side, px = case[1], case[2], case[3], case[4], case[5]
    local c, ns = run("SHAMAN", screen)
    click(c, ns, "LeftButton")
    local frame = c.env.KeystoneKeepFrame
    if geometry == "shrink" then
      -- The grip dragged far up and left: the window stops at its least.
      for _, f in ipairs(frame.children) do
        if f.scripts and f.scripts.OnMouseDown and f.scripts.OnMouseUp then
          local x, y = f:GetCenter()
          c.hold(f, { { x, y }, { x - 2000, y + 2000 } })
          break
        end
      end
    elseif geometry then
      ns.db.window = geometry
      ns.Window.restoreGeometry()
      ns.Window.hide()
      ns.Window.show()
    end
    local i = icon(ns)
    local l, b, w, h = c.rect(i.frame)
    local bl, bb, bw = c.rect(ns.Board.frame)
    eq(w, side, what .. ": width")
    eq(h, side, what .. ": height")
    near(bl + bw - (l + w), 6, what .. ": from the board's right")
    near(b - bb, 6, what .. ": from the board's bottom")
    eq(i.number.lineHeight, px, what .. ": the number's size")
    near(i.shade:GetHeight() / side, 1, what .. ": the dark part follows the side")
  end
end)

test("placeable: the icon draws over the board and under the menu, and hides without the object or a running run", function()
  local c, ns = run("HUNTER", nil, true)
  check(not icon(ns).frame:IsShown(), "a run without the object")

  local c2, ns2, world = run("HUNTER")
  local level = icon(ns2).frame:GetFrameLevel()
  local overlay = ns2.Window.overlayFrames()
  check(level > ns2.Board.frame:GetFrameLevel() + 3, "over the enemies")
  check(level < overlay:GetFrameLevel(), "under the overlay")
  world.status = "won"
  ns2.Window.refresh()
  check(not icon(ns2).frame:IsShown(), "an ended run")
  world.status = "running"
  ns2.Window.refresh()
  check(icon(ns2).frame:IsShown(), "a run going on, as into Endless")
  ns2.Main.abandon()
  check(not icon(ns2).frame:IsShown(), "no run")
end)

test("placeable: a refresh that changes nothing calls no widget of the icon", function()
  local c, ns = run("HUNTER")
  click(c, ns, "LeftButton")
  local i = icon(ns)
  ns.Window.updateHud()
  c.resetCalls()
  ns.Window.updateHud()
  for name, part in pairs(i) do
    for _, method in ipairs({ "Show", "Hide", "SetText", "SetTexture", "SetDesaturated", "SetSize", "SetHeight",
      "SetPoint", "SetFont" }) do
      eq(c.callsOf(part, method), 0, name .. ": " .. method)
    end
  end
end)
