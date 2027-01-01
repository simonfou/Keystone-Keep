-- The question asked before a click that would lose the run in progress:
-- the pause menu's Abandon run and Restart, and the setup panel's Start
-- run during a run. The first click only asks; Cancel changes nothing;
-- the answer does what the click did. The question drops with the window,
-- at a reload and on every other way out. The menus' buttons stay on the
-- board at the window's smallest and default sizes.

local T = ...
local test, eq, check, deepCopy, fp = T.test, T.eq, T.check, T.deepCopy, T.fp

local STEP = 0.05

local function session(opts)
  local c = T.client(opts)
  return c, c.start()
end

-- A Mage run started from the setup panel, its starter taken and a few
-- seconds played, then paused: the pause menu shows.
local function pausedRun(c, ns)
  c.slash("/kk")
  c.slash("/kk class mage")
  c.seedRandom(3)
  c.click(ns.Panels.frames.setup.start)
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 60 do c.frame(STEP) end
  c.click(c.button(ns.L.PAUSE))
  return ns.Driver.getWorld()
end

-- The labels of the visible buttons on the overlay's menu, in order.
local function menuLabels(c, ns)
  local L, out = ns.L, {}
  for _, key in ipairs({ "RESUME", "RESTART", "MAIN_MENU", "ABANDON", "START_RUN", "CANCEL" }) do
    for _ = 1, #c.buttons(L[key]) do out[#out + 1] = key end
  end
  return table.concat(out, " ")
end

-- Everything a click could change: the world, the saved data, the pause
-- state and the screen shown.
local function state(c, ns)
  local world = ns.Driver.getWorld()
  return {
    world = world, tick = world and world.tick, worldFp = world and fp(world),
    snapshot = world and ns.Sim.snapshot(world),
    run = ns.db.run, runPoints = fp(ns.db.runPoints), settings = fp(ns.db.settings),
    profile = fp(ns.db.profile), fault = fp(ns.db.fault), pauses = fp(ns.Driver.pauses),
    mainMenu = ns.Window.mainMenu, screen = tostring(ns.Window.screen), panel = tostring(ns.Panels.current()),
    labels = menuLabels(c, ns),
  }
end

-- The visible text of the window's overlay, title, status bar and the
-- board under the overlay aside.
local function shownText(c)
  local out, frame = {}, c.env.KeystoneKeepFrame
  local board = c.ns and c.ns.Board and c.ns.Board.frame
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r:IsVisible() and r.text and r.text ~= "" and c.under(r, frame)
      and r.parent ~= frame and r.parent.kind ~= "Button" and r.parent.parent ~= frame
      and not (board and c.under(r, board)) then
      out[#out + 1] = r.text
    end
  end
  return out
end

local function same(a, b, what)
  for key, value in pairs(a) do
    check(b[key] == value, what .. ": " .. key .. " unchanged")
  end
end

-- The three clicks: the screen each is on, opened from the pause menu, and
-- the button it is; the action the old click ran; what the answer leaves.
local CLICKS = {
  {
    key = "ABANDON",
    open = function() end,
    button = function(c, ns) return c.button(ns.L.ABANDON) end,
    before = function(ns) ns.Main.abandon() end,
  },
  {
    key = "RESTART",
    open = function() end,
    button = function(c, ns) return c.button(ns.L.RESTART) end,
    before = function(ns) ns.Main.restart() end,
  },
  {
    key = "START_RUN",
    open = function(c, ns) c.click(c.button(ns.L.MAIN_MENU)) end,
    button = function(_, ns) return ns.Panels.frames.setup.start end,
    before = function(ns) ns.Main.newRun() end,
  },
}

-- What a session looks like after its run was replaced or dropped, to
-- compare two sessions played alike.
local function outcome(c, ns)
  local world = ns.Driver.getWorld()
  return table.concat({
    world and ns.Sim.snapshot(world) or "no world", tostring(world and world.status),
    tostring(ns.db.run), fp(ns.db.runPoints), fp(ns.db.settings), fp(ns.db.profile), fp(ns.db.fault),
    fp(ns.Driver.pauses), tostring(ns.Window.mainMenu), tostring(ns.Window.screen),
    tostring(ns.Panels.current()), menuLabels(c, ns),
  }, "|")
end

test("ui: Abandon run, Restart and Start run during a run ask first; Cancel changes nothing; the answer does the click", function()
  for _, click in ipairs(CLICKS) do
    local c, ns = session()
    local L = ns.L
    local world = pausedRun(c, ns)
    check(world and world.status == "running", click.key .. ": a run in progress")
    -- The saved run as a reload would write it.
    c.fire("PLAYER_LOGOUT")
    check(type(ns.db.run) == "string", click.key .. ": the run saved")
    click.open(c, ns)
    local screen = state(c, ns)
    if click.key == "START_RUN" then
      eq(ns.Panels.current(), "setup", "the setup panel during a run")
      eq(ns.Panels.frames.setup.hint:GetText(), L.NEW_RUN_HINT, "its hint")
    else
      eq(screen.labels, "RESUME RESTART MAIN_MENU ABANDON", click.key .. ": the pause menu")
    end

    for round = 1, 2 do
      local what = click.key .. " " .. round
      c.click(click.button(c, ns))
      local asked = state(c, ns)
      eq(asked.labels, click.key .. " CANCEL", what .. ": the question's two buttons")
      eq(#c.buttons(L[click.key]), 1, what .. ": one button named after the action")
      eq(c.buttons(L.CANCEL)[1]:GetText(), L.CANCEL, what .. ": and Cancel")
      eq(table.concat(shownText(c), " / "), L.CONFIRM_LOSE_RUN, what .. ": the question line, alone")
      check(not ns.Panels.frames.setup:IsVisible(), what .. ": the question replaces the screen")
      for key in pairs(screen) do
        if key ~= "labels" and key ~= "panel" then check(asked[key] == screen[key], what .. ": " .. key .. " unchanged by the question") end
      end
      check(ns.Driver.isPaused(), what .. ": the run stays paused")
      for _ = 1, 20 do c.frame(STEP) end
      eq(ns.Driver.getWorld().tick, screen.tick, what .. ": no tick while the question shows")
      c.click(c.button(L.CANCEL))
      same(screen, state(c, ns), what .. ": Cancel")
      eq(#c.buttons(L.CANCEL), 0, what .. ": the question gone")
    end

    -- The answer, against a session played alike whose click runs the
    -- action at once as before.
    c.seedRandom(11)
    c.click(click.button(c, ns))
    c.click(c.button(L[click.key]))
    local c2, ns2 = session()
    pausedRun(c2, ns2)
    c2.fire("PLAYER_LOGOUT")
    click.open(c2, ns2)
    c2.seedRandom(11)
    click.before(ns2)
    eq(outcome(c, ns), outcome(c2, ns2), click.key .. ": the answer does what the click did")
    eq(#c.buttons(L.CANCEL), 0, click.key .. ": no question left")
    local now = ns.Driver.getWorld()
    if click.key == "ABANDON" then
      check(now == nil and ns.db.run == nil and ns.db.runPoints == nil, "the run and its saved data dropped")
      eq(ns.Panels.current(), "setup", "the setup panel")
    else
      check(now and now ~= world and now.status == "running", click.key .. ": a new run")
      check(not ns.Driver.isPaused(), click.key .. ": running")
    end
  end
end, nil, 4)

test("ui: hiding the window, combat, a resume, /kk new and a reload drop the question", function()
  local c, ns = session()
  local L, Driver = ns.L, ns.Driver
  local world = pausedRun(c, ns)
  local tick = world.tick

  -- The /kk toggle.
  c.click(c.button(L.ABANDON))
  eq(menuLabels(c, ns), "ABANDON CANCEL", "asked")
  c.slash("/kk")
  check(not ns.Window.isShown(), "the window hidden")
  c.slash("/kk")
  eq(menuLabels(c, ns), "RESUME RESTART MAIN_MENU ABANDON", "/kk toggle: back on the pause menu")
  -- The close button.
  c.click(c.button(L.RESTART))
  eq(menuLabels(c, ns), "RESTART CANCEL", "asked again")
  local close
  for _, f in ipairs(c.frames) do
    if f.template == "UIPanelCloseButton" and f:IsVisible() then close = f end
  end
  c.click(close)
  c.slash("/kk")
  eq(menuLabels(c, ns), "RESUME RESTART MAIN_MENU ABANDON", "the close button: back on the pause menu")
  -- Combat hides the window; it comes back on the pause menu.
  c.click(c.button(L.ABANDON))
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  check(not ns.Window.isShown(), "combat hides the window")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  check(ns.Window.isShown(), "back after combat")
  eq(menuLabels(c, ns), "RESUME RESTART MAIN_MENU ABANDON", "combat: back on the pause menu")
  -- Another world set while the run stays paused: not the run asked about.
  c.click(c.button(L.RESTART))
  Driver.setWorld(ns.Sim.restore(ns.Sim.snapshot(world), ns.Main.spec))
  eq(#c.buttons(L.CANCEL), 0, "a run swapped under the question drops it")
  eq(menuLabels(c, ns), "RESUME RESTART MAIN_MENU ABANDON", "the pause menu for the run now shown")
  Driver.setWorld(world)
  -- A resume by any route.
  c.click(c.button(L.ABANDON))
  Driver.unpause("user")
  eq(#c.buttons(L.CANCEL), 0, "a resume drops the question")
  eq(Driver.getWorld(), world, "the same run")
  for _ = 1, 10 do c.frame(STEP) end
  c.click(c.button(L.PAUSE))
  eq(world.tick > tick, true, "the run ran on")
  -- /kk new asks nothing, and drops a question asked.
  c.click(c.button(L.ABANDON))
  c.seedRandom(5)
  c.slash("/kk new")
  local fresh = Driver.getWorld()
  check(fresh ~= world and fresh.status == "running" and not Driver.isPaused(), "/kk new starts a run at once")
  eq(#c.buttons(L.CANCEL), 0, "no question")

  -- A reload while the question shows: the run comes back paused, on the
  -- pause menu, as it was saved.
  for _ = 1, 30 do c.frame(STEP) end
  c.click(c.button(L.PAUSE))
  c.click(c.button(L.ABANDON))
  c.fire("PLAYER_LOGOUT")
  local saved = deepCopy(c.env.KeystoneKeepDB)
  check(type(saved.run) == "string", "the run saved with the question up")
  eq(saved.run, ns.Sim.snapshot(fresh), "the run as it stands")
  local c2, ns2 = session({ saved = saved })
  c2.slash("/kk")
  local back = ns2.Driver.getWorld()
  check(back and back.status == "running", "the run restored")
  eq(ns2.Sim.snapshot(back), saved.run, "unchanged")
  eq(menuLabels(c2, ns2), "RESUME RESTART MAIN_MENU ABANDON", "the reload: the pause menu, no question")
end)

test("ui: the end screen's Restart, the fault screen's Restart, Start run with no run and /kk new never ask", function()
  local c, ns = session()
  local L, Driver = ns.L, ns.Driver
  local world = pausedRun(c, ns)
  world.status = "lost"
  ns.Window.refresh()
  c.click(c.button(L.RESTART))
  local second = Driver.getWorld()
  check(second ~= world and second.status == "running", "the end screen's Restart restarts at once")
  eq(#c.buttons(L.CANCEL), 0, "no question after the end screen")

  for _ = 1, 10 do c.frame(STEP) end
  Driver.markFaulted("probe", second.tick)
  c.click(c.button(L.RESTART))
  local third = Driver.getWorld()
  check(third ~= second and third.status == "running", "the fault screen's Restart restarts at once")
  eq(#c.buttons(L.CANCEL), 0, "no question after the fault screen")

  -- An ended run from the main menu: Start run asks nothing.
  third.status = "won"
  ns.Window.refresh()
  c.click(c.button(L.MAIN_MENU))
  c.click(ns.Panels.frames.setup.start)
  check(Driver.getWorld() ~= third and Driver.getWorld().status == "running", "Start run after an ended run")
  eq(#c.buttons(L.CANCEL), 0, "no question")

  -- No run at all.
  c.click(c.button(L.PAUSE))
  c.click(c.button(L.ABANDON))
  c.click(c.button(L.ABANDON))
  check(Driver.getWorld() == nil, "abandoned")
  c.click(ns.Panels.frames.setup.start)
  check(Driver.getWorld() and not Driver.isPaused(), "Start run with no run starts at once")

  -- /kk new over a run in progress, paused or running.
  local before = Driver.getWorld()
  c.slash("/kk new")
  check(Driver.getWorld() ~= before, "/kk new over a running run")
  before = Driver.getWorld()
  c.click(c.button(L.PAUSE))
  c.slash("/kk new")
  check(Driver.getWorld() ~= before and not Driver.isPaused(), "/kk new over a paused run")
  eq(#c.buttons(L.CANCEL), 0, "never a question")
end)

-- Whether the rectangle of region r lies inside that of frame f.
local function inside(c, r, f)
  local l, b, w, h = c.rect(r)
  local fl, fb, fw, fh = c.rect(f)
  local e = 1e-6
  return l ~= nil and l >= fl - e and b >= fb - e and l + w <= fl + fw + e and b + h <= fb + fh + e
end

local function onBoard(c, ns, labels, what)
  local L, board, n = ns.L, ns.Board.frame, 0
  for key in labels:gmatch("%S+") do
    local b = c.button(L[key])
    check(inside(c, b, board), what .. ": " .. key .. " inside the board")
    n = n + 1
  end
  return n
end

test("ui: every button of the pause menu, the question and the end screen stays on the board, smallest, default and narrow", function()
  for _, screenH in ipairs({ 768, 668, 1080 }) do
    for _, size in ipairs({ "smallest", "default", "narrow" }) do
      local what = screenH .. " " .. size
      local saved = size == "smallest" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 1 } }
        or size == "narrow" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 100000 } }
        or nil
      local c, ns = session({ saved = saved, screenH = screenH })
      pausedRun(c, ns)
      local frame = c.env.KeystoneKeepFrame
      if size == "smallest" then
        local minW, minH = frame.bounds[1], frame.bounds[2]
        eq(frame:GetHeight(), minH, what .. ": the window at its smallest height")
        eq(frame:GetWidth(), minW, what .. ": and width")
        check(math.abs(minH - screenH / 4) < 1e-9, what .. ": a quarter of the screen")
      elseif size == "default" then
        eq(frame:GetHeight(), ({ [768] = 361, [668] = 314, [1080] = 480 })[screenH], what .. ": the default height")
      else
        eq(frame:GetWidth(), frame.bounds[1], what .. ": the smallest width")
        eq(frame:GetHeight(), frame.bounds[4], what .. ": the largest height")
      end
      local board = ns.Board.frame
      check(math.abs(board:GetWidth() - board:GetHeight()) < 1e-9, what .. ": a square board")
      eq(onBoard(c, ns, "RESUME RESTART MAIN_MENU ABANDON", what .. " pause menu"), 4, what .. ": four buttons")
      c.click(c.button(ns.L.ABANDON))
      eq(onBoard(c, ns, "ABANDON CANCEL", what .. " question"), 2, what .. ": two buttons")
      c.click(c.button(ns.L.CANCEL))
      c.click(c.button(ns.L.MAIN_MENU))
      c.click(ns.Panels.frames.setup.start)
      eq(onBoard(c, ns, "START_RUN CANCEL", what .. " Start run question"), 2, what .. ": two buttons")
      c.click(c.button(ns.L.CANCEL))
      c.click(ns.Panels.frames.setup.back)
      ns.Driver.getWorld().status = "lost"
      ns.Window.refresh()
      eq(onBoard(c, ns, "RESTART TALENTS MAIN_MENU", what .. " end screen"), 3, what .. ": three buttons")
    end
  end
end, nil, 1)
