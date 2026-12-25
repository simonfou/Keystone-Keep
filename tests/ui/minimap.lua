-- The minimap button (UI/MinimapButton.lua), asked for so that the game
-- opens with a click instead of typing /kk: a click does what /kk does,
-- the button stays on the minimap's edge wherever it is dragged and after
-- a reload, and /kk still works on a client where the button cannot be
-- built. And the addon's entry in the client's own menu of addons, the
-- addon compartment, which does the same.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

local function session(opts)
  local c = T.client(opts)
  local ns = c.start()
  return c, ns
end

-- The button's centre, as an angle in degrees around the minimap's
-- centre, and its distance from that centre.
local function polar(c, b)
  local mx, my = c.minimap:GetCenter()
  local x, y = b:GetCenter()
  return math.deg(math.atan2(y - my, x - mx)) % 360, math.sqrt((x - mx) ^ 2 + (y - my) ^ 2)
end

-- Whether the minimap's round edge runs through button b.
local function onEdge(c, b)
  local _, d = polar(c, b)
  local edge, half = c.minimap:GetWidth() / 2, b:GetWidth() / 2
  return d - half < edge and edge < d + half
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

test("minimap button: a click opens and closes the window as /kk does, in combat too", function()
  local c, ns = session()
  local L, Window = ns.L, ns.Window
  local b = ns.MinimapButton.frame
  check(b ~= nil and b.parent == c.minimap and b:IsVisible(), "a button shows on the minimap")
  check(onEdge(c, b), "on the minimap's edge")
  local angle = polar(c, b)
  check(angle > 180 and angle < 270, "at the lower left, where Forever's minimap has no button: " .. angle)
  check(not Window.isShown(), "the window starts closed")
  c.click(b)
  check(Window.isShown(), "a click opens the window")
  eq(ns.Panels.current(), "setup", "on the setup screen")
  c.slash("/kk")
  check(not Window.isShown(), "/kk closes what the click opened")
  c.click(b)
  c.click(b)
  check(not Window.isShown(), "a second click closes it")

  -- The tooltip says what the click does, to the left of a button on the
  -- screen's right half.
  b.scripts.OnEnter(b)
  eq(c.tooltip.title, L.TITLE, "the tooltip's title")
  eq(c.tooltip.lines[1], L.MINIMAP_CLICK, "its first line")
  eq(c.tooltip.anchor, "ANCHOR_LEFT", "to the button's left")
  b.scripts.OnLeave(b)

  -- In combat a click waits for combat's end, as /kk does.
  c.takePrinted()
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  c.click(b)
  check(not Window.isShown(), "no window in combat")
  eq(table.concat(c.takePrinted(), " | "), "|cff66bbffKeystone Keep|r: " .. L.IN_COMBAT, "the combat line")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  check(Window.isShown(), "the window opens when combat ends")
end)

test("minimap button: a drag moves it along the minimap's edge, where it stays after a reload", function()
  local c, ns = session()
  local b = ns.MinimapButton.frame
  local mx, my = c.minimap:GetCenter()
  -- Out past the map's right, then straight above its centre.
  c.drag(b, { { mx + 300, my - 20 }, { mx + 150, my + 150 }, { mx, my + 300 } })
  local angle = polar(c, b)
  check(near(angle, 90), "straight above the minimap's centre: " .. angle)
  check(onEdge(c, b), "on the edge, however far the cursor went")
  eq(ns.db.settings.minimapAngle, 90, "the spot saved")
  c.click(b)
  check(ns.Window.isShown(), "a click still opens the window")

  -- A spot inside the map is pushed back to its edge.
  c.drag(b, { { mx - 10, my - 10 } })
  check(near((polar(c, b)), 225) and onEdge(c, b), "dragged to the lower left inside the map: on the edge")
  c.drag(b, { { mx + 400, my + 30 }, { mx - 1, my + 400 } })
  eq(ns.db.settings.minimapAngle, 90, "whole degrees saved")

  c.fire("PLAYER_LOGOUT")
  local c2, ns2 = session({ saved = deepCopy(c.env.KeystoneKeepDB) })
  local b2 = ns2.MinimapButton.frame
  check(near((polar(c2, b2)), 90) and onEdge(c2, b2), "after a reload it stands where it was left")

  -- A saved spot that is no whole number of degrees from 0 to 359 puts it
  -- back at the lower left.
  for _, bad in ipairs({ "north", -1, 360, 12.5, 0 / 0, 1 / 0 }) do
    local c3, ns3 = session({ saved = { settings = { minimapAngle = bad } } })
    local b3 = ns3.MinimapButton.frame
    check(ns3.db.settings.minimapAngle == nil, tostring(bad) .. ": dropped")
    check(near((polar(c3, b3)), 225) and onEdge(c3, b3), tostring(bad) .. ": at the lower left, on the edge")
  end
end)

-- Bug: hidden during a drag, by the minimap's own toggle or with the whole
-- interface (Alt+Z), the button came back following the cursor with no
-- mouse button held, and its new spot was lost. The client sends a hidden
-- frame no OnDragStop, so the drag here ends without one.
test("minimap button: hidden during a drag, it comes back where the cursor had it, no longer follows it, and a reload keeps that spot", function()
  for _, hidden in ipairs({ "minimap", "UIParent" }) do
    local what = hidden .. " hidden: "
    local c, ns = session()
    local b = ns.MinimapButton.frame
    local mx, my = c.minimap:GetCenter()
    b.scripts.OnDragStart(b, "LeftButton")
    c.cursorX, c.cursorY = mx - 300, my
    c.frame(0.05)
    c[hidden]:Hide()
    c.cursorX, c.cursorY = mx, my + 300
    c[hidden]:Show()
    c.frame(0.05)
    local angle = polar(c, b)
    check(near(angle, 180) and onEdge(c, b), what .. "left of the minimap, not above it with the cursor: " .. angle)

    c.fire("PLAYER_LOGOUT")
    local c2, ns2 = session({ saved = deepCopy(c.env.KeystoneKeepDB) })
    angle = polar(c2, ns2.MinimapButton.frame)
    check(near(angle, 180), what .. "after a reload, left of the minimap: " .. angle)
  end
end)

test("minimap button: without a minimap, or with one that raises, /kk still opens the window", function()
  local c, ns = session({ noMinimap = true })
  check(ns.MinimapButton.frame == nil, "no button")
  local printed = table.concat(c.takePrinted(), " | ")
  check(printed:find(string.format(ns.L.MISSING_API, "Minimap", "minimap"), 1, true), "the client is told: " .. printed)
  c.slash("/kk")
  check(ns.Window.isShown(), "/kk opens the window")

  c = T.client()
  local errors = c.recordErrors()
  c.minimap.GetWidth = function() error("KK-BROKEN minimap", 0) end
  ns = c.start()
  eq(table.concat(errors, " | "), "KK-BROKEN minimap", "the error handed on, once")
  check(ns.MinimapButton.frame == nil, "no button kept")
  for _, f in ipairs(c.frames) do
    check(not (f.parent == c.minimap and f:IsVisible()), "nothing left showing on the minimap")
  end
  c.slash("/kk")
  check(ns.Window.isShown(), "/kk opens the window")
end)

test("addon compartment: a click on the addon's entry opens the window and another closes it, as /kk does", function()
  local c, ns = session()
  c.compartment()
  check(ns.Window.isShown(), "a click opens the window")
  eq(ns.Panels.current(), "setup", "on the setup screen")
  c.compartment()
  check(not ns.Window.isShown(), "a second click closes it")
  c.slash("/kk")
  c.compartment()
  check(not ns.Window.isShown(), "a click closes what /kk opened")
end)
