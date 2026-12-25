-- The addon's entry in the game's key bindings list (Bindings.xml). The
-- intent is docs/design.md, section 3: a key binding is one of the ways to
-- open the window, and does what /kk does.

local T = ...
local test, eq, check = T.test, T.eq, T.check

test("key binding: the game's list has one Keystone Keep entry, which its search finds by the addon's name", function()
  local c = T.client()
  c.start()
  local list = c.keyBindings()
  eq(#list, 1, "entries")
  eq(list[1].section, "Keystone Keep", "the section it stands in")
  eq(list[1].name, "Open or close Keystone Keep", "its name")
end)

test("key binding: its key opens and closes the window as /kk does, in combat too", function()
  local c = T.client()
  local ns = c.start()
  local Window = ns.Window
  local action = c.keyBindings()[1].action
  check(not Window.isShown(), "the window starts closed")
  c.pressBinding(action)
  check(Window.isShown(), "the key opens it")
  eq(ns.Panels.current(), "setup", "on the setup screen")
  c.pressBinding(action)
  check(not Window.isShown(), "the key closes it")
  c.slash("/kk")
  c.pressBinding(action)
  check(not Window.isShown(), "the key closes what /kk opened")

  c.takePrinted()
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  c.pressBinding(action)
  check(not Window.isShown(), "no window in combat")
  eq(table.concat(c.takePrinted(), " | "), "|cff66bbffKeystone Keep|r: The window opens when combat ends.", "the combat line")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  check(Window.isShown(), "the window opens when combat ends")
end)
