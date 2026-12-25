-- The window's place and size: the title bar moves it and its bottom right
-- corner sizes it, between 25% and 75% of the screen's height (design.md
-- section 3), and a /reload brings it back as it was left. On a 1920 by
-- 1080 screen, where it opens 40 from the left edge, 384 by 432.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

-- A client on saved with the window open.
local function session(saved)
  local c = T.client({ saved = saved })
  local ns = c.start()
  c.slash("/kk")
  return c, ns
end

local function reload(c)
  c.fire("PLAYER_LOGOUT")
  return session(deepCopy(c.env.KeystoneKeepDB))
end

-- The window's left and top sides, width and height.
local function place(c)
  local l, r, b, t = T.sides(c, c.env.KeystoneKeepFrame)
  return ("%g %g %g %g"):format(l, t, r - l, t - b)
end

-- The grip in the window's bottom right corner.
local function grip(c)
  for _, f in ipairs(c.frames) do
    if f.parent == c.env.KeystoneKeepFrame and f.kind == "Button" and f.scripts.OnMouseDown then return f end
  end
end

test("window: dragged by its title bar it follows the cursor, stays where it is dropped, and a /reload brings it back there", function()
  local c, ns = session()
  eq(place(c), "40 810 384 432", "where it opens")
  -- The top left corner of each drop: near each corner and edge of the
  -- screen and in its middle, so that the client anchors the window by
  -- another point each time.
  local x, y, left, top = 100, 800, 40, 810
  for _, to in ipairs({ { 10, 1070 }, { 768, 1070 }, { 1500, 1070 }, { 10, 760 }, { 768, 760 }, { 1500, 760 },
    { 10, 440 }, { 768, 440 }, { 1500, 440 } }) do
    local bar = c.button(ns.L.PAUSE).parent
    local nx, ny = x + to[1] - left, y + to[2] - top
    c.drag(bar, { { x, y }, { (x + nx) / 2, y }, { nx, ny } })
    x, y, left, top = nx, ny, to[1], to[2]
    local want = ("%d %d 384 432"):format(left, top)
    eq(place(c), want, "dropped")
    c.cursorX, c.cursorY = 960, 540
    c.frame(0.05)
    eq(place(c), want, "the cursor gone on without it")
    c, ns = reload(c)
    eq(place(c), want, "after a /reload")
  end
end)

test("window: sized by its corner the board follows, within a quarter and three quarters of the screen's height, and a /reload keeps the size", function()
  local c, ns = session()
  -- Each travel of the cursor from the grip, each from the size the last
  -- one left: the window then, and the board's side.
  for _, case in ipairs({
    { 100, -50, "40 810 484 482", 430 },
    { 1000, -700, "40 810 952.5 810", 758 },
    { -1000, 700, "40 810 200 270", 192 },
  }) do
    local g = grip(c)
    local x, y = g:GetCenter()
    c.hold(g, { { x, y }, { x + case[1] / 2, y }, { x + case[1], y + case[2] } })
    local what = ("%+d %+d: "):format(case[1], case[2])
    eq(place(c), case[3], what .. "the window")
    eq(ns.Board.frame:GetWidth(), case[4], what .. "the board")
    c.cursorX, c.cursorY = 960, 540
    c.frame(0.05)
    eq(place(c), case[3], what .. "the cursor gone on without it")
    c, ns = reload(c)
    eq(place(c), case[3], what .. "after a /reload")
  end
end)

-- The ways the window hides under a held button, each with its way back.
local HIDES = {
  { name = "combat", hide = function(c)
      c.inCombat = true
      c.fire("PLAYER_REGEN_DISABLED")
    end, show = function(c)
      c.inCombat = false
      c.fire("PLAYER_REGEN_ENABLED")
    end },
  { name = "/kk", hide = function(c) c.slash("/kk") end, show = function(c) c.slash("/kk") end },
}

-- Bug: the window came back from combat stuck to the cursor, with no
-- button held, and its new place was lost.
test("window: hidden while it is dragged or sized, it comes back where the cursor had it, no longer follows it, and a /reload keeps that place", function()
  for _, by in ipairs(HIDES) do
    for _, case in ipairs({ { "dragged", "240 710 384 432" }, { "sized", "40 810 584 532" } }) do
      local c, ns = session()
      local what = by.name .. ", " .. case[1] .. ": "
      local function hide()
        by.hide(c)
        check(not ns.Window.isShown(), what .. "the window hides")
      end
      if case[1] == "dragged" then
        c.drag(c.button(ns.L.PAUSE).parent, { { 100, 800 }, { 300, 700 } }, hide)
      else
        local x, y = grip(c):GetCenter()
        c.hold(grip(c), { { x, y }, { x + 200, y - 100 } }, hide)
      end
      c.cursorX, c.cursorY = 960, 540
      by.show(c)
      c.frame(0.05)
      check(ns.Window.isShown(), what .. "the window shows again")
      eq(place(c), case[2], what .. "shown again, the cursor gone on without it")
      c, ns = reload(c)
      eq(place(c), case[2], what .. "after a /reload")
    end
  end
end)
