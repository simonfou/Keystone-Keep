-- The window's fade (design.md section 3, "Fade while moving" and
-- "Combat"): half see-through while the player moves with the mouse
-- elsewhere, opaque on a flight and under the mouse; and, by a setting,
-- fainter still in combat with every click passing through, instead of
-- hidden. On the mock client.

local T = ...
local test, eq, check = T.test, T.eq, T.check

local STEP = 0.05
-- Longer than any fade takes.
local SETTLE = 1
-- What the window is drawn at.
local OPAQUE, WALKING, FIGHTING = 1, 0.5, 0.2

-- The client on Forever, logged in, with the cursor off the window.
local function client(saved)
  local c = T.client({ settings = true, saved = saved })
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function() return false end
  c.cursorX, c.cursorY = 1500, 200
  local ns = c.start()
  c.seedRandom(5)
  return c, ns, c.env.KeystoneKeepFrame
end

local function fading() return { schema = 1, settings = { combatFade = true } } end

-- The same with a run that plays, its starter picked.
local function playing(saved)
  local c, ns, window = client(saved)
  c.slash("/kk new")
  c.click(ns.Panels.frames.draft.offers[1])
  c.advance(1, STEP)
  check(not ns.Driver.isPaused(), "the run plays")
  return c, ns, window
end

local function drawnAt(c, window, alpha, what)
  c.advance(SETTLE, STEP)
  check(window:IsVisible(), what .. ": the window shows")
  eq(window:GetEffectiveAlpha(), alpha, what)
end

local function startFight(c)
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
end

local function endFight(c)
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
end

-- Puts the cursor on the middle of frame f.
local function pointAt(c, f)
  local l, b, w, h = c.rect(f)
  c.cursorX, c.cursorY = l + w / 2, b + h / 2
end

-- The frames of the window that take the mouse, shown or not, by their
-- place in the client's list.
local function mouseFrames(c, window)
  local out = {}
  for i, f in ipairs(c.frames) do
    if f.mouse and c.under(f, window) then out[#out + 1] = i end
  end
  return table.concat(out, " ")
end

test("fade: walking with the mouse elsewhere fades the window and the run plays on; a stop, the mouse over it or a flight makes it opaque", function()
  local c, ns, window = playing()
  local world = ns.Driver.getWorld()
  drawnAt(c, window, OPAQUE, "standing")
  c.moving = true
  local tick = world.tick
  drawnAt(c, window, WALKING, "walking")
  check(world.tick > tick, "the run plays on")
  local x, y = c.cursorX, c.cursorY
  pointAt(c, c.button(ns.L.PAUSE))
  drawnAt(c, window, OPAQUE, "walking, the mouse on the window's Pause button")
  c.cursorX, c.cursorY = x, y
  drawnAt(c, window, WALKING, "the mouse off again")
  c.moving = false
  drawnAt(c, window, OPAQUE, "stopped")
  c.moving, c.onTaxi = true, true
  drawnAt(c, window, OPAQUE, "on a flight")
end, nil, 0.6)

test("fade: with the setting on, combat keeps the window up, faint and out of the mouse's way, then one click resumes", function()
  local c, ns, window = playing(fading())
  local L = ns.L
  local world = ns.Driver.getWorld()
  -- What the window holds as the fight starts, over the run.
  local BEFORE = {
    { name = "the run", open = function() end },
    { name = "the options", open = function() c.click(T.gear(c)) end },
    { name = "a question", open = function()
        c.click(c.button(L.PAUSE))
        c.click(c.button(L.RESTART))
      end },
  }
  for _, it in ipairs(BEFORE) do
    it.open()
    local gear, before = T.gear(c), mouseFrames(c, window)
    pointAt(c, gear)
    gear.scripts.OnEnter(gear)
    check(c.tooltip:IsShown(), it.name .. ": a tooltip under the mouse")
    startFight(c)
    check(not c.tooltip:IsShown(), it.name .. ": the tooltip gone")
    eq(#c.takesMouse(window), 0, it.name .. ": frames that take the mouse in the fight")
    local tick = world.tick
    c.moving = true
    drawnAt(c, window, FIGHTING, it.name .. ": in combat, walking with the mouse over it")
    eq(#c.takesMouse(window), 0, it.name .. ": frames that take the mouse later in the fight")
    -- A loading screen in the fight reads combat again.
    c.fire("PLAYER_ENTERING_WORLD")
    c.moving = false
    endFight(c)
    drawnAt(c, window, OPAQUE, it.name .. ": after the fight")
    eq(world.tick, tick, it.name .. ": ticks played before the click")
    eq(T.overlayProblem(c, ns), nil, it.name .. ": the pause menu drawn")
    c.click(c.button(L.RESUME))
    c.advance(0.5, STEP)
    check(world.tick > tick, it.name .. ": one click resumes")
    eq(mouseFrames(c, window), before, it.name .. ": the frames that take the mouse again")
  end
end, nil, 1)

test("fade: combat that fades the window while it is dragged or sized lets go of it and keeps its place", function()
  -- It opens 40 from the left edge, its top at 810, 384 by 432.
  for _, case in ipairs({ { "dragged", "240 710 384 432" }, { "sized", "40 810 584 532" } }) do
    local what = case[1] .. ": "
    local c, ns, window = client(fading())
    c.slash("/kk")
    local function fight()
      startFight(c)
      check(window:IsShown(), what .. "the window stays up")
    end
    if case[1] == "dragged" then
      c.drag(c.button(ns.L.PAUSE).parent, { { 100, 800 }, { 300, 700 } }, fight)
    else
      local x, y = T.grip(c):GetCenter()
      c.hold(T.grip(c), { { x, y }, { x + 200, y - 100 } }, fight)
    end
    c.cursorX, c.cursorY = 960, 540
    c.advance(SETTLE, STEP)
    eq(T.place(c), case[2], what .. "in the fight, the cursor gone on without it")
    endFight(c)
    c.fire("PLAYER_LOGOUT")
    c = client(c.env.KeystoneKeepDB)
    c.slash("/kk")
    eq(T.place(c), case[2], what .. "after a reload")
  end
end, nil, 0.6)

test("fade: /kk closes the window faded in combat, and a second one opens it when combat ends", function()
  local c, ns, window = playing(fading())
  c.takePrinted()
  startFight(c)
  c.slash("/kk")
  check(not window:IsShown(), "closed in the fight")
  eq(#c.takePrinted(), 0, "lines printed")
  endFight(c)
  c.advance(SETTLE, STEP)
  check(not window:IsShown(), "still closed after it")
  c.slash("/kk")
  drawnAt(c, window, OPAQUE, "opened again")
  c.click(c.button(ns.L.RESUME))
  startFight(c)
  c.slash("/kk")
  c.slash("/kk")
  check(not window:IsShown(), "closed until the fight ends")
  eq(#c.takePrinted(), 1, "the line that says when it opens")
  endFight(c)
  drawnAt(c, window, OPAQUE, "opened by the end of the fight")
  c.click(c.button(ns.L.RESUME))
end, nil, 0.6)

test("fade: the box in the options and the game's checkbox are one setting, off at install, kept over a reload and off again by Defaults", function()
  local c, ns = client()
  c.slash("/kk")
  local game = c.panel.settings[ns.Fade.COMBAT_VARIABLE]
  c.click(T.gear(c))
  local p = ns.Panels.frames.options
  local function reads(on, what)
    eq(p.combatFade:GetChecked(), on, what .. ": the box")
    eq(game:GetValue(), on, what .. ": the game's checkbox")
    eq(ns.db.settings.combatFade, on, what .. ": the saved setting")
  end
  reads(false, "at install")
  c.click(p.combatFade)
  reads(true, "a click on the box")
  c.click(p.combatFade)
  reads(false, "a second click")
  game:SetValue(true)
  reads(true, "the game's checkbox checked")
  c.settingsDefaults(ns.Brag.panel)
  reads(false, "the Defaults button")
  game:SetValue(true)
  c.fire("PLAYER_LOGOUT")
  local _, after = client(c.env.KeystoneKeepDB)
  eq(after.db.settings.combatFade, true, "after a reload")
  for _, damaged in ipairs({ "yes", 1, {} }) do
    _, after = client({ schema = 1, settings = { combatFade = damaged } })
    eq(after.db.settings.combatFade, false, "a saved " .. type(damaged))
  end
end, nil, 0.8)
