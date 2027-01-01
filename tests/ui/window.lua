-- The window's overlay never left empty, and its fallback menu: each
-- widget call Window.refresh makes during a transition of the window is
-- forced to raise, one at a time, on a mock client that runs scripts as
-- the client does; after each, a shown overlay holds the menu or one
-- panel with an enabled button, the error reached the client's handler
-- once and is kept, and the fallback's buttons lead on. Then /kk state,
-- and the fields the mock keeps its own state under.

local T = ...
local test, eq, check, deepCopy, fp = T.test, T.eq, T.check, T.deepCopy, T.fp

local STEP = 0.05

-- The message of an error handed to the client's handler, without the
-- stack that follows it.
local function message(text)
  return (text:match("^[^\n]*"))
end

-- A Mage run in its first wave draft, saved at logout, with the Keep's
-- Refresh and Banish bought so that the draft shows both. Built once.
local savedRun
local function draftSave()
  if savedRun then return savedRun end
  local c = T.client()
  local ns = c.start()
  c.slash("/kk")
  c.slash("/kk class mage")
  c.slash("/kk grant 20")
  local Main, P = ns.Main, ns.Sim.Progress
  local spec, profile = Main.spec(), Main.profile()
  for i = 1, spec.keepN do
    if spec.keep[i].refresh > 0 or spec.keep[i].banish > 0 then P.buyKeep(spec, profile, i) end
  end
  c.seedRandom(5)
  c.click(ns.Panels.frames.setup.start)
  c.click(ns.Panels.frames.draft.offers[1])
  local w = ns.Driver.getWorld()
  while not (w.draft.open == 1 and w.draft.n >= 1) do ns.Sim.step(w) end
  c.fire("PLAYER_LOGOUT")
  savedRun = deepCopy(ns.db)
  return savedRun
end

-- A client on the saved draft run whose scripts run as the client runs
-- them, with fault injection and an error recorder; Window.refresh is
-- watched: the overlay's rule is checked whenever an outermost call
-- returns, and w.inRefresh() says whether a call runs in Window.refresh
-- itself rather than in a script it set off. Logs in unless noLogin.
-- With forever, the client is Forever with the game's settings panel,
-- so the title bar has the options' gear.
local function session(noLogin, forever)
  local c = T.client({ saved = deepCopy(draftSave()), scriptErrors = true, inject = true, settings = forever })
  if forever then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
    c.env.issecretvalue = function() return false end
  end
  local errors = c.recordErrors()
  local ns = c.loadAddon()
  local w = { problems = {}, errors = errors }
  local stack = {}
  local refresh = ns.Window.refresh
  -- w.refreshes counts the outermost calls; w.firedIn is the one during
  -- which the injected call raised.
  w.refreshes = 0
  ns.Window.refresh = function()
    stack[#stack + 1] = c.scriptDepth
    refresh()
    stack[#stack] = nil
    if #stack == 0 then
      w.refreshes = w.refreshes + 1
      if c.inject.fired and not w.firedIn then w.firedIn = w.refreshes end
      local problem = T.overlayProblem(c, ns)
      if problem then w.problems[#w.problems + 1] = problem end
    end
  end
  function w.inRefresh()
    return #stack > 0 and c.scriptDepth == stack[#stack]
  end
  c.inject.filter = w.inRefresh
  if not noLogin then
    c.fire("ADDON_LOADED", T.Loader.ADDON)
    c.fire("PLAYER_LOGIN")
    c.fire("PLAYER_ENTERING_WORLD")
  end
  return c, ns, w
end

local function login(c)
  c.fire("ADDON_LOADED", T.Loader.ADDON)
  c.fire("PLAYER_LOGIN")
  c.fire("PLAYER_ENTERING_WORLD")
end

local function click(c, ns, key)
  c.click(c.button(ns.L[key]))
end

local function pickAndPlay(c, ns)
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 3 do c.frame(STEP) end
end

-- Each transition: prep brings a logged-in session (window hidden, the
-- run paused in its wave draft) to where it starts; act is the
-- transition, during which the injection is armed.
-- cost: about how many seconds its sweep takes.
local TRANSITIONS = {
  { name = "login with a restored run in a wave draft", cost = 1.4, noLogin = true, act = login },
  { name = "first show", cost = 0.8, act = function(c) c.slash("/kk") end },
  { name = "Resume", cost = 1.4, prep = function(c) c.slash("/kk") end,
    act = function(c, ns) click(c, ns, "RESUME") end },
  { name = "Pause", cost = 0.8, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
      pickAndPlay(c, ns)
    end, act = function(c, ns) click(c, ns, "PAUSE") end },
  { name = "Main menu", cost = 1.2, prep = function(c) c.slash("/kk") end,
    act = function(c, ns) click(c, ns, "MAIN_MENU") end },
  { name = "Talents", cost = 2.0, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "MAIN_MENU")
    end, act = function(c, ns) c.click(ns.Menu.tile("talents")) end },
  { name = "Back from Talents", cost = 1.3, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "MAIN_MENU")
      c.click(ns.Menu.tile("talents"))
    end, act = function(c, ns) c.click(ns.Panels.frames.talents.back) end },
  { name = "Back to the run", cost = 0.8, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "MAIN_MENU")
    end, act = function(c, ns) c.click(ns.Panels.frames.setup.back) end },
  { name = "a pick", cost = 0.6, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
    end, act = function(c, ns)
      c.click(ns.Panels.frames.draft.offers[1])
      c.frame(STEP)
    end },
  { name = "the game menu shown", cost = 1.8, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
    end, act = function(c) c.gameMenu:Show() end },
  { name = "the game menu hidden", cost = 0.8, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
      c.gameMenu:Show()
    end, act = function(c) c.gameMenu:Hide() end },
  { name = "entering combat", cost = 1.8, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
    end, act = function(c)
      c.inCombat = true
      c.fire("PLAYER_REGEN_DISABLED")
    end },
  { name = "leaving combat", cost = 0.8, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
      c.inCombat = true
      c.fire("PLAYER_REGEN_DISABLED")
    end, act = function(c)
      c.inCombat = false
      c.fire("PLAYER_REGEN_ENABLED")
    end },
  { name = "a run's end", cost = 1.1, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
      pickAndPlay(c, ns)
      -- This client's own Sim: the next step ends the run.
      local step = ns.Sim.step
      ns.Sim.step = function(world)
        step(world)
        world.status = "lost"
      end
    end, act = function(c) c.frame(STEP) end },
  { name = "Abandon run asked", cost = 0.8, prep = function(c) c.slash("/kk") end,
    act = function(c, ns) click(c, ns, "ABANDON") end },
  { name = "Abandon run answered", cost = 1.1, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "ABANDON")
    end, act = function(c, ns) click(c, ns, "ABANDON") end },
  { name = "Restart asked", cost = 0.8, prep = function(c) c.slash("/kk") end,
    act = function(c, ns) click(c, ns, "RESTART") end },
  { name = "Restart answered", cost = 2.6, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESTART")
    end, act = function(c, ns) click(c, ns, "RESTART") end },
  -- The options panel (the gear's, on Forever), asked for on 2026-12-19
  -- to hold the brag's mute in the addon itself.
  { name = "Options from the pause menu", cost = 1.0, forever = true, prep = function(c) c.slash("/kk") end,
    act = function(c) c.click(T.gear(c)) end },
  { name = "Options over a running run", cost = 1.0, forever = true, prep = function(c, ns)
      c.slash("/kk")
      click(c, ns, "RESUME")
      pickAndPlay(c, ns)
    end, act = function(c) c.click(T.gear(c)) end },
  { name = "Back from Options", cost = 0.85, forever = true, prep = function(c)
      c.slash("/kk")
      c.click(T.gear(c))
    end, act = function(c, ns) c.click(ns.Panels.frames.options.back) end },
  { name = "the gear again closing Options", cost = 0.85, forever = true, prep = function(c)
      c.slash("/kk")
      c.click(T.gear(c))
    end, act = function(c) c.click(T.gear(c)) end },
  { name = "a click on Options' mute", cost = 0.95, forever = true, prep = function(c)
      c.slash("/kk")
      c.click(T.gear(c))
    end, act = function(c, ns) c.click(ns.Panels.frames.options.mute) end },
}

-- Runs transition tr with the injection's target (0: none). Returns the
-- session after it.
local function play(tr, target)
  local c, ns, w = session(tr.noLogin, tr.forever)
  if tr.prep then tr.prep(c, ns) end
  check(#w.errors == 0, tr.name .. ": the way there raises nothing: " .. table.concat(w.errors, " | "))
  local inj = c.inject
  inj.n, inj.target, inj.fired, inj.sites = 0, target, nil, {}
  w.refreshes, w.firedIn = 0, nil
  inj.armed = true
  tr.act(c, ns)
  inj.armed = false
  return c, ns, w
end

-- The fallback menu's enabled buttons when the overlay shows it (the
-- window itself may be hidden), else nil.
local function fallbackButtons(c, ns)
  local overlay, menu = ns.Window.overlayFrames()
  if not (overlay:IsShown() and menu:IsShown()) then return nil end
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == menu and r.text == ns.L.UI_ERROR and r:IsShown() then
      return T.enabledButtons(c, menu)
    end
  end
  return nil
end

-- Whether the run can go on from here, the window shown: it runs, or an
-- enabled button leads back to it (Resume, Back, an offer of its draft);
-- an ended run can restart; no run is the run dropped.
local function goesOn(c, ns)
  local world = ns.Driver.getWorld()
  if not world then return true end
  local function enabled(text)
    for _, b in ipairs(c.buttons(text)) do
      if b.enabled then return true end
    end
    return false
  end
  if world.status ~= "running" then return enabled(ns.L.RESTART) end
  if not ns.Driver.isPaused() then return true end
  local offers = ns.Panels.frames.draft.offers
  return enabled(ns.L.RESUME) or enabled(ns.L.BACK) or (offers[1]:IsVisible() and offers[1].enabled)
end

-- After the fallback's button labelled key was clicked: what must hold.
local AFTER_CLICK = {
  RESUME = function(c, ns)
    local world = ns.Driver.getWorld()
    return world and world.status == "running" and not ns.Driver.pauses.user and not ns.Window.mainMenu
  end,
  ABANDON = function(_, ns) return ns.Driver.getWorld() == nil end,
  RESTART = function(_, ns, before)
    local world = ns.Driver.getWorld()
    return world and world ~= before and world.status == "running"
  end,
  CLOSE = function(c, ns)
    if ns.Window.isShown() then return false end
    c.slash("/kk")
    return ns.Window.isShown() and goesOn(c, ns)
  end,
}

local function keyOf(ns, text)
  for _, key in ipairs({ "RESUME", "ABANDON", "RESTART", "CLOSE" }) do
    if ns.L[key] == text then return key end
  end
  return tostring(text)
end

-- Every call site Window.refresh reaches during tr, as the first call of
-- each "file:line method" in order: the sweep's targets.
local function targets(tr)
  local c, _, w = play(tr, 0)
  check(#w.problems == 0, tr.name .. ": the overlay's rule holds with no error: " .. table.concat(w.problems, "; "))
  check(#w.errors == 0, tr.name .. ": no error with none injected: " .. table.concat(w.errors, " | "))
  local out, seen = {}, {}
  for n, site in ipairs(c.inject.sites) do
    if not seen[site] then
      seen[site] = true
      out[#out + 1] = { n = n, site = site }
    end
  end
  check(#out > 0, tr.name .. ": Window.refresh makes widget calls")
  return out
end

-- Forces each target call of tr to raise in turn and checks what follows.
-- Where the fallback shows at the end, one of its buttons is clicked, in
-- turn from one target to the next.
local function sweep(tr)
  local list = targets(tr)
  local fallbacks = 0
  for i, t in ipairs(list) do
    local what = ("%s, call %d (%s)"):format(tr.name, t.n, t.site)
    local c, ns, w = play(tr, t.n)
    local fired = c.inject.fired
    check(fired, what .. ": the call raised")
    eq(table.concat(w.problems, "; "), "", what .. ": the overlay's rule at each refresh")
    eq(T.overlayProblem(c, ns), nil, what .. ": the overlay's rule after")
    eq(#w.errors, 1, what .. ": errors handed to the client's handler")
    eq(c.clientReports, 0, what .. ": caught in Window.refresh, not by the client")
    check(w.errors[1]:find(fired, 1, true), what .. ": the handler got it: " .. w.errors[1])
    check((ns.Window.lastError() or ""):find(fired, 1, true), what .. ": the message kept")
    local lines = ns.Window.stateLines()
    check(lines[#lines]:find("KK-INJECTED", 1, true), what .. ": /kk state shows it: " .. lines[#lines])
    local buttons = fallbackButtons(c, ns)
    if w.firedIn == w.refreshes then
      check(buttons, what .. ": the last refresh raised, so the fallback shows")
    end
    if buttons and ns.Window.isShown() then
      fallbacks = fallbacks + 1
      check(#buttons >= 1, what .. ": the fallback has a button")
      local b = buttons[(i - 1) % #buttons + 1]
      local key = keyOf(ns, b.text)
      local before = ns.Driver.getWorld()
      c.time = c.time + 1
      c.click(b)
      eq(#w.errors, 1, what .. ": " .. key .. " raises nothing")
      check(AFTER_CLICK[key] and AFTER_CLICK[key](c, ns, before), what .. ": " .. key .. " leads on")
    elseif not ns.Window.isShown() and not ns.state.inCombat then
      c.slash("/kk")
    end
    eq(table.concat(w.problems, "; "), "", what .. ": the overlay's rule after the way on")
    eq(T.overlayProblem(c, ns), nil, what .. ": and at the end")
    check(goesOn(c, ns) or not ns.Window.isShown(), what .. ": the run can go on or is dropped")
    eq(#w.errors, 1, what .. ": nothing else raised")
  end
  return #list, fallbacks
end

for _, tr in ipairs(TRANSITIONS) do
  test("window: every widget call Window.refresh makes at " .. tr.name .. " raising in turn leaves a way on",
    function() sweep(tr) end, nil, tr.cost or 1)
end

---------------------------------------------------------------------------
-- The fallback menu, with a part made to raise on purpose.

-- Makes Panels.show raise for the panels named in the returned set.
local function breakPanels(ns)
  local broken = {}
  local show = ns.Panels.show
  ns.Panels.show = function(name)
    if broken[name] then error("KK-BROKEN " .. name, 0) end
    return show(name)
  end
  return broken
end

-- The visible texts of the menu, in region order.
local function menuTexts(c, ns)
  local _, menu = ns.Window.overlayFrames()
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == menu and r:IsVisible() and r.text and r.text ~= "" then
      out[#out + 1] = r.text
    end
  end
  return table.concat(out, " / ")
end

-- The keys of the menu's enabled buttons, while it is visible.
local function buttonKeys(c, ns)
  local _, menu = ns.Window.overlayFrames()
  if not menu:IsVisible() then return "(no menu)" end
  local out = {}
  for _, b in ipairs(T.enabledButtons(c, menu)) do out[#out + 1] = keyOf(ns, b.text) end
  return table.concat(out, " ")
end

-- The HUD's status line.
local function statusText(c, ns)
  local frame = c.env.KeystoneKeepFrame
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == frame and r.wrap == false then return r.text end
  end
end

test("window: the fallback menu offers Resume, Abandon run and Close for a run in progress, each leading on", function()
  local c, ns, w = session()
  local L = ns.L
  local broken = breakPanels(ns)
  c.slash("/kk")
  broken.draft = true
  click(c, ns, "RESUME")
  eq(menuTexts(c, ns), L.UI_ERROR_HINT .. " / " .. L.UI_ERROR, "the fallback's title and hint")
  eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", "its buttons")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  eq(ns.Panels.current(), nil, "no panel shown")
  check(ns.Driver.pauses.user, "the run stays paused")
  eq(c.button(L.PAUSE).enabled, false, "the title bar's Pause is off")
  eq(statusText(c, ns), L.STATUS_paused, "the HUD ran")
  eq(#w.errors, 1, "one error handed")
  eq(w.errors[1], "KK-BROKEN draft\nstack", "the error itself, then its stack")
  eq(ns.Window.lastError(), "KK-BROKEN draft", "and kept")
  -- Still broken, Resume shows the fallback again; mended, the draft.
  click(c, ns, "RESUME")
  eq(#w.errors, 2, "a second refresh, a second error")
  eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", "the fallback again")
  broken.draft = nil
  click(c, ns, "RESUME")
  eq(ns.Panels.current(), "draft", "Resume: the draft")
  check(not ns.Driver.isPaused(), "the run goes on")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule on the draft")
  eq(table.concat(w.problems, "; "), "", "at every refresh")

  -- Abandon run drops the run at once.
  c, ns, w = session()
  broken = breakPanels(ns)
  c.slash("/kk")
  broken.draft = true
  click(c, ns, "RESUME")
  -- It takes no click at first: a double click on the menu it replaced
  -- drops no run.
  local run = ns.Driver.getWorld()
  click(c, ns, "ABANDON")
  c.time = c.time + 0.49
  click(c, ns, "ABANDON")
  check(ns.Driver.getWorld() == run, "Abandon run within half a second: the run stays")
  -- The wait starts over each time the fallback comes up again.
  c.time = c.time + 5
  broken.draft = nil
  click(c, ns, "RESUME")
  eq(ns.Panels.current(), "draft", "mended: the draft")
  broken.draft = true
  ns.Window.refresh()
  click(c, ns, "ABANDON")
  check(ns.Driver.getWorld() == run, "Abandon run as the fallback comes up again: the run stays")
  c.time = c.time + 0.51
  click(c, ns, "ABANDON")
  check(ns.Driver.getWorld() == nil, "Abandon run: no run")
  eq(ns.db.run, nil, "nor a saved one")
  eq(ns.Panels.current(), "setup", "the setup panel")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule on the setup panel")

  -- Close hides the window; it opens on the pause menu.
  c, ns, w = session()
  broken = breakPanels(ns)
  c.slash("/kk")
  broken.draft = true
  click(c, ns, "RESUME")
  click(c, ns, "CLOSE")
  check(not ns.Window.isShown(), "Close hides the window")
  broken.draft = nil
  c.slash("/kk")
  check(c.button(ns.L.RESUME).enabled, "the pause menu's Resume")
  eq(table.concat(w.problems, "; "), "", "the overlay's rule at every refresh")
  eq(#w.errors, 1, "one error in all")
end, nil, 0.5)

test("window: the fallback pauses a run that was running, offers Restart for an ended run and Close with no run", function()
  local c, ns, w = session()
  local L = ns.L
  c.slash("/kk")
  click(c, ns, "RESUME")
  pickAndPlay(c, ns)
  check(not ns.Driver.isPaused() and not ns.Window.overlayFrames():IsShown(), "the run runs, no overlay")
  local hud = ns.Window.updateHud
  local failHud = true
  ns.Window.updateHud = function()
    if failHud then
      failHud = false
      error("KK-BROKEN hud", 0)
    end
    return hud()
  end
  ns.Window.refresh()
  eq(menuTexts(c, ns), L.UI_ERROR_HINT .. " / " .. L.UI_ERROR, "an error in the HUD: the fallback")
  check(ns.Driver.pauses.user, "which paused the run")
  eq(statusText(c, ns), L.STATUS_paused, "the HUD drawn again after it")
  eq(message(w.errors[1]), "KK-BROKEN hud", "the HUD's error handed")
  ns.Window.updateHud = hud
  click(c, ns, "RESUME")
  check(not ns.Driver.isPaused(), "Resume: the run goes on")
  eq(ns.Window.overlayFrames():IsShown(), false, "with no overlay")

  -- An ended run: Restart and Close.
  local world = ns.Driver.getWorld()
  world.status = "lost"
  local endHint = ns.Main.endHint
  ns.Main.endHint = function() error("KK-BROKEN end", 0) end
  ns.Window.refresh()
  eq(buttonKeys(c, ns), "RESTART CLOSE", "an ended run's fallback")
  ns.Main.endHint = endHint
  click(c, ns, "RESTART")
  local second = ns.Driver.getWorld()
  check(second ~= world and second.status == "running", "Restart: a new run")
  eq(ns.Panels.current(), "draft", "on its starter draft")

  -- No run: Close alone.
  click(c, ns, "PAUSE")
  click(c, ns, "ABANDON")
  click(c, ns, "ABANDON")
  check(ns.Driver.getWorld() == nil, "the run abandoned")
  local broken = breakPanels(ns)
  broken.setup = true
  ns.Window.refresh()
  eq(buttonKeys(c, ns), "CLOSE", "no run: Close alone")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  click(c, ns, "CLOSE")
  check(not ns.Window.isShown(), "Close hides the window")
  -- Hiding pauses and refreshes, and the setup panel still raises.
  eq(#w.errors, 4, "four errors, one per refresh that raised")
  eq(table.concat(w.problems, "; "), "", "the overlay's rule at every refresh")
end, nil, 0.3)

test("window: the content's error is handed once per refresh, the HUD still runs after it, and is kept", function()
  local c, ns, w = session()
  c.slash("/kk")
  -- The content raising whatever it shows: a panel or the menu.
  local show, hide, contentBroken = ns.Panels.show, ns.Panels.hide, false
  ns.Panels.show = function(name)
    if contentBroken then error("KK-BROKEN content", 0) end
    return show(name)
  end
  ns.Panels.hide = function()
    if contentBroken then error("KK-BROKEN content", 0) end
    return hide()
  end
  local hud, hudRuns, hudBroken = ns.Window.updateHud, 0, false
  ns.Window.updateHud = function()
    hudRuns = hudRuns + 1
    if hudBroken then error("KK-BROKEN hud", 0) end
    return hud()
  end
  contentBroken = true
  ns.Window.refresh()
  eq(hudRuns, 1, "the HUD ran after the content's error")
  eq(#w.errors, 1, "one error")
  eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", "the fallback, its panels hidden without Panels.hide")
  -- Both parts raising in one refresh: handed once, the content's kept.
  hudBroken = true
  ns.Window.refresh()
  eq(#w.errors, 2, "content and HUD raising: handed once")
  eq(ns.Window.lastError(), "KK-BROKEN content", "the content's error kept")
  -- The HUD alone raising.
  contentBroken = false
  ns.Window.refresh()
  eq(#w.errors, 3, "the HUD alone: handed once more")
  eq(ns.Window.lastError(), "KK-BROKEN hud", "and kept")
  eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", "the fallback")
  -- A running run whose content keeps raising: the fallback pauses it
  -- without a second report from the refresh that pause sets off.
  hudBroken = false
  click(c, ns, "RESUME")
  pickAndPlay(c, ns)
  check(not ns.Driver.isPaused(), "the run runs")
  contentBroken = true
  ns.Window.refresh()
  eq(#w.errors, 4, "a running run: handed once")
  check(ns.Driver.pauses.user, "paused by the fallback")
  eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", "the fallback over it")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  eq(table.concat(w.problems, "; "), "", "at every refresh")
end, nil, 0.2)

test("window: when the fallback cannot draw either, the overlay hides, and the error is still handed and kept", function()
  local c, ns, w = session()
  c.slash("/kk")
  local overlay, menu = ns.Window.overlayFrames()
  -- The overlay left empty by some other fault, then a refresh whose
  -- content and fallback both raise.
  menu:Hide()
  local getWorld = ns.Driver.getWorld
  ns.Driver.getWorld = function() error("KK-BROKEN world", 0) end
  ns.Window.refresh()
  check(not overlay:IsShown(), "the overlay hidden")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  eq(#w.errors, 1, "handed once")
  eq(message(w.errors[1]), "KK-BROKEN world", "the error itself")
  eq(ns.Window.lastError(), "KK-BROKEN world", "kept")
  ns.Driver.getWorld = getWorld
  ns.Window.refresh()
  check(c.button(ns.L.RESUME).enabled, "mended: the pause menu")
end, nil, 0.1)

test("window: a Talents layout stopped by an error lays out in full the next time the screen shows", function()
  local tr = { name = "Talents", prep = function(c, ns)
    c.slash("/kk")
    click(c, ns, "MAIN_MENU")
  end, act = function(c, ns) c.click(ns.Menu.tile("talents")) end }
  -- The last icon's texture raises: every icon before it is laid out.
  local dry = play(tr, 0)
  local target
  for n, site in ipairs(dry.inject.sites) do
    if site:match("^UI/Panels%.lua:%d+ CreateTexture$") then target = n end
  end
  check(target, "the layout creates its icons")
  local c, ns, w = play(tr, target)
  eq(#w.errors, 1, "the layout raised")
  click(c, ns, "RESUME")
  click(c, ns, "PAUSE")
  click(c, ns, "MAIN_MENU")
  c.click(ns.Menu.tile("talents"))
  eq(ns.Panels.current(), "talents", "the Talents screen")
  local p, spec = ns.Panels.frames.talents, ns.Main.spec()
  for i = 1, spec.nodeN do check(p.nodes[i] and p.nodes[i]:IsVisible(), "tree node " .. i .. " laid out") end
  for i = 1, spec.keepN do check(p.keepIcons[i] and p.keepIcons[i]:IsVisible(), "Keep node " .. i .. " laid out") end
  eq(#w.errors, 1, "and nothing else raised")
end, nil, 0.2)

test("window: with no error handler, or one that raises, the fallback still shows and the error is kept", function()
  for _, variant in ipairs({ "none", "raises" }) do
    local c = T.client({ saved = deepCopy(draftSave()) })
    if variant == "none" then
      c.env.geterrorhandler = nil
    else
      c.env.geterrorhandler = function() return function() error("the handler failed") end end
    end
    local ns = c.start()
    local printed = table.concat(c.takePrinted(), " | ")
    if variant == "none" then
      check(printed:find("geterrorhandler is missing", 1, true), "the missing API is reported: " .. printed)
      eq(ns.Api.has("errorhandler"), false, "the feature is off")
    else
      eq(ns.Api.has("errorhandler"), true, "the feature is on")
    end
    eq(ns.Api.reportError("probe"), false, variant .. ": nothing handed")
    local broken = breakPanels(ns)
    c.slash("/kk")
    broken.draft = true
    c.click(c.button(ns.L.RESUME))
    eq(ns.Window.lastError(), "KK-BROKEN draft", variant .. ": kept")
    eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", variant .. ": the fallback")
    eq(c.handled, 0, variant .. ": no handler reached")
  end
end, nil, 0.2)

test("window: switching the overlay's content shows the new before it hides the old", function()
  local c, ns, w = session()
  local overlay, menu = ns.Window.overlayFrames()
  -- A section's panel is built on its first open; this one is built
  -- before the watch starts, so the watch sees its shows and hides.
  ns.Menu.panel("talents")
  local content = { menu = menu }
  for name, p in pairs(ns.Panels.frames) do content[name] = p end
  local empty, log = {}, {}
  local function shownContent()
    local n = 0
    for _, f in pairs(content) do
      if f:IsShown() then n = n + 1 end
    end
    return n
  end
  local function watchFrame(f, name)
    local show, hide = f.Show, f.Hide
    f.Show = function(self)
      local was = self:IsShown()
      show(self)
      if not was then log[#log + 1] = "+" .. name end
      if overlay:IsShown() and shownContent() == 0 then empty[#empty + 1] = "+" .. name end
    end
    f.Hide = function(self)
      local was = self:IsShown()
      hide(self)
      if was then log[#log + 1] = "-" .. name end
      if overlay:IsShown() and shownContent() == 0 then empty[#empty + 1] = "-" .. name end
    end
  end
  watchFrame(overlay, "overlay")
  for name, f in pairs(content) do watchFrame(f, name) end
  local L = ns.L
  local steps = {
    { "show", function() c.slash("/kk") end },
    { "main menu", function() click(c, ns, "MAIN_MENU") end, "+setup -menu" },
    { "talents", function() c.click(ns.Menu.tile("talents")) end, "+talents -setup" },
    { "back", function() c.click(ns.Panels.frames.talents.back) end, "+setup -talents" },
    { "back to the run", function() c.click(ns.Panels.frames.setup.back) end, "+menu -setup" },
    { "resume", function() click(c, ns, "RESUME") end, "+draft -menu" },
    { "pick", function() pickAndPlay(c, ns) end, "-overlay -draft" },
    { "pause", function() click(c, ns, "PAUSE") end, "+menu +overlay" },
  }
  for _, s in ipairs(steps) do
    log = {}
    s[2]()
    if s[3] then eq(table.concat(log, " "), s[3], s[1] .. ": the order") end
  end
  eq(table.concat(empty, " "), "", "the overlay never shown empty")
  check(menu:IsVisible() and c.button(L.RESUME), "the pause menu at the end")
  eq(#w.errors, 0, "no error")
end, nil, 0.1)

test("the mock: an error handed to the client's handler fails the test unless it installed a recorder", function()
  local ok, err = T.runOne({ fn = function() T.client().env.geterrorhandler()("probe") end })
  check(not ok and err:find("probe", 1, true), "a test that handed an error fails: " .. tostring(err))
  ok = T.runOne({ fn = function()
    local c = T.client()
    c.recordErrors()
    c.env.geterrorhandler()("probe")
  end })
  check(ok, "a test that recorded it passes")
  local c = T.client({ scriptErrors = true })
  c.env.geterrorhandler()("probe")
  eq(T.takeHandedErrors(), "probe", "the runner gets the message")
  eq(T.takeHandedErrors(), nil, "once")
  local errors = c.recordErrors()
  c.env.geterrorhandler()("kept")
  eq(table.concat(errors, " "), "kept", "a recorder keeps it")
  eq(T.takeHandedErrors(), nil, "and the runner gets nothing")
  local f = c.env.CreateFrame("Button")
  f:SetScript("OnClick", function() error("in a script", 0) end)
  c.click(f)
  eq(errors[2], "in a script", "a script's error goes to the handler and the click returns")
  eq(c.clientReports, 1, "counted as the client's report")
  local plain = T.client()
  local g = plain.env.CreateFrame("Button")
  g:SetScript("OnClick", function() error("raised", 0) end)
  check(not pcall(plain.click, g), "without scriptErrors a script's error reaches the test")
end)

---------------------------------------------------------------------------
-- /kk state

-- What a chat line shows: colour codes out, "||" as "|".
local function visible(msg)
  return (msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("||", "|"))
end

-- The lines /kk state prints, as the chat shows them, past its prefix;
-- at most 11, so that one screenshot holds them (the friends' and the
-- guild's scores have one each on Forever only), each at most 100
-- characters shown in full.
local PREFIX = "Keystone Keep: "
local function stateLines(c, what)
  c.takePrinted()
  c.slash("/kk state")
  local out = {}
  for _, line in ipairs(c.takePrinted()) do
    local v = visible(line)
    check(#v <= 100, what .. ": a line of " .. #v .. " characters: " .. v)
    eq(v:sub(1, #PREFIX), PREFIX, what .. ": the chat prefix")
    out[#out + 1] = v:sub(#PREFIX + 1)
  end
  check(#out >= 1 and #out <= 11, what .. ": " .. #out .. " lines")
  return out
end

-- Everything /kk state could change: the world, the pauses, the saved
-- data, the window's own state and every region's.
local function everything(c, ns)
  local world = ns.Driver.getWorld()
  local regions = {}
  for i, r in ipairs(c.regions) do
    regions[i] = table.concat({ tostring(r.shown), tostring(r.text), tostring(r.enabled), tostring(r.scale),
      tostring(r.alpha), tostring(#r.points) }, ",")
  end
  return table.concat({
    world and tostring(ns.Sim.hash(world)) or "no world", world and ns.Sim.snapshot(world) or "",
    fp(ns.Driver.pauses), fp(ns.db), fp(ns.state), tostring(ns.Window.mainMenu), tostring(ns.Window.screen),
    tostring(ns.Window.options),
    tostring(ns.Window.lastError()), tostring(ns.Panels.current()), tostring(#c.regions), table.concat(regions, ";"),
  }, "|")
end

-- /kk state in the session's state: its lines; it makes no widget call
-- that the mock counts and changes nothing.
local function readState(c, ns, what)
  local before = everything(c, ns)
  c.resetCalls()
  local lines = stateLines(c, what)
  for name, n in pairs(c.calls) do eq(n, 0, what .. ": " .. name .. " calls") end
  check(everything(c, ns) == before, what .. ": /kk state changed nothing")
  return lines
end

local function has(lines, text)
  for _, line in ipairs(lines) do
    if line:find(text, 1, true) then return true end
  end
  return false
end

test("/kk state: at most eleven lines of at most 100 characters in every state, and it changes nothing", function()
  -- Before the window exists.
  local c = T.client()
  local ns = c.loadAddon()
  c.fire("ADDON_LOADED", T.Loader.ADDON)
  local L = ns.L
  local lines = readState(c, ns, "before login")
  check(has(lines, L.STATE_NO_WINDOW) and has(lines, L.STATE_NO_RUN), "before login: no window, no run")
  eq(#lines, 7, "before login: the frame lines left out")
  eq(lines[6], "Hero: none; menu figure: none", "before login: no hero")
  -- No run, never shown, then shown.
  c.fire("PLAYER_LOGIN")
  lines = readState(c, ns, "no run, never shown")
  check(has(lines, "Window shown no") and has(lines, L.STATE_NO_RUN), "no run, never shown")
  c.slash("/kk")
  lines = readState(c, ns, "no run, shown")
  eq(#lines, 9, "no run, shown: nine lines")
  eq(lines[8], "Hero: none; menu figure: none", "the hero line: no hero on Classic Era")
  check(lines[7]:find("^Panels: setup 1/1/"), "the setup panel shown: " .. lines[7])
  eq(lines[1], "Version test, SIM_VERSION " .. ns.Sim.SIM_VERSION .. ", FMT " .. ns.Sim.FMT, "the version line")

  -- A restored run never shown, then the end of every transition.
  local w
  c, ns, w = session()
  local world = ns.Driver.getWorld()
  lines = readState(c, ns, "restored, never shown")
  local d = world.draft
  eq(lines[2], ("Run MAGE +1 tick %.0f wave %.0f running; draft open, %.0f offers; Refresh %.0f Banish %.0f"):format(
    world.tick, world.wave, d.offerN, d.refresh, d.banish), "the run line")
  eq(lines[3], "Pauses: user; in combat no; game menu shown no", "the pauses line")
  eq(lines[4], "Window.mainMenu false, Window.screen nil, confirmation no, options no", "the screen line")
  eq(lines[9], L.STATE_NO_ERROR, "no error kept")
  for _, tr in ipairs(TRANSITIONS) do
    c, ns = play(tr, 0)
    readState(c, ns, tr.name)
  end
  c, ns = play(TRANSITIONS[4], 0)
  c.gameMenu:Show()
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  lines = readState(c, ns, "every pause")
  eq(lines[3], "Pauses: user menu combat; in combat yes; game menu shown yes", "the pauses in their order")
  c, ns = play(TRANSITIONS[15], 0)
  check(has(readState(c, ns, "a question"), "confirmation yes"), "a question pending")
  for _, tr in ipairs(TRANSITIONS) do
    if tr.name == "Options from the pause menu" then c, ns = play(tr, 0) end
  end
  check(has(readState(c, ns, "the options open"), "options yes"), "the options panel open")

  -- An error kept, cut to fit.
  c, ns, w = play(TRANSITIONS[3], 1)
  lines = readState(c, ns, "an error kept")
  check(lines[9]:find("Last error: .-UI/Window%.lua:%d+: KK%-INJECTED 1"), "the error line: " .. lines[9])
  eq(#w.errors, 1, "the error itself was handed once")
  -- A long error is cut; a "|" in one is doubled for the chat.
  local hide = ns.Panels.hide
  for _, n in ipairs({ 80, 300 }) do
    ns.Panels.hide = function() error("KK-LONG " .. string.rep("x", n), 0) end
    ns.Window.refresh()
    lines = readState(c, ns, "a long error kept")
    eq(#lines[9], 85, n .. ": the error line cut to fit")
    check(lines[9]:find("^Last error: KK%-LONG xxx.*%.%.%.$"), n .. ": with an ellipsis: " .. lines[9])
  end
  ns.Panels.hide = function() error("KK|PIPE", 0) end
  ns.Window.refresh()
  ns.Panels.hide = hide
  c.takePrinted()
  c.slash("/kk state")
  local printed = c.takePrinted()
  eq(printed[#printed]:sub(-#"Last error: KK||PIPE"), "Last error: KK||PIPE", "the pipe doubled")
  eq(#w.errors, 4, "each error handed once")
end, nil, 1.2)

test("/kk state: a part that raises prints why on its own line, and the command never raises", function()
  local c, ns, w = session()
  c.slash("/kk")
  local frame = c.env.KeystoneKeepFrame
  local overlay = ns.Window.overlayFrames()
  local draft = ns.Panels.frames.draft
  local getWorld, gameMenuShown, heroStatus = ns.Driver.getWorld, ns.Api.gameMenuShown, ns.Skin.heroStatus
  local function raise() error("KK-BROKEN part", 0) end
  local parts = {
    { "sizes", function() frame.GetWidth = raise end, function() frame.GetWidth = nil end },
    { "overlay", function() overlay.IsVisible = raise end, function() overlay.IsVisible = nil end },
    { "panels", function() draft.IsVisible = raise end, function() draft.IsVisible = nil end },
    { "run", function() ns.Driver.getWorld = raise end, function() ns.Driver.getWorld = getWorld end },
    { "pauses", function() ns.Api.gameMenuShown = raise end, function() ns.Api.gameMenuShown = gameMenuShown end },
    { "hero", function() ns.Skin.heroStatus = raise end, function() ns.Skin.heroStatus = heroStatus end },
  }
  for _, part in ipairs(parts) do
    local name = part[1]
    part[2]()
    local lines = stateLines(c, name)
    eq(#lines, 9, name .. ": nine lines")
    local hit = 0
    for _, line in ipairs(lines) do
      if line:find("unreadable", 1, true) then
        hit = hit + 1
        eq(line, name .. ": unreadable (KK-BROKEN part)", name .. ": why")
      end
    end
    eq(hit, 1, name .. ": one line broken")
    part[3]()
    lines = stateLines(c, name .. " mended")
    eq(#lines, 9, name .. " mended: nine lines")
    check(not has(lines, "unreadable"), name .. " mended")
  end
  -- The locale table gone: each line prints its name.
  local L = ns.L
  ns.L = nil
  eq(table.concat(stateLines(c, "no locale"), " "), "version run pauses screen sizes overlay panels hero error",
    "each part's name")
  ns.L = L
  eq(#w.errors, 0, "nothing raised")
end, nil, 0.1)

---------------------------------------------------------------------------
-- The mock's own fields

local function indexOf(list, item)
  for i, x in ipairs(list) do
    if x == item then return i end
  end
end

test("window: a layout error as the window shows still draws the content and the HUD, and is handed and kept", function()
  -- With a restored run: the pause menu and the HUD.
  local c, ns, w = session()
  local L = ns.L
  local layout = ns.Panels.layout
  ns.Panels.layout = function() error("KK-BROKEN layout", 0) end
  c.slash("/kk")
  check(ns.Window.isShown(), "the window shows")
  eq(buttonKeys(c, ns), "RESUME RESTART Main menu Rush ABANDON", "the pause menu")
  eq(statusText(c, ns), L.STATUS_paused, "the HUD written")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  eq(#w.errors, 1, "handed once")
  eq(message(w.errors[1]), "KK-BROKEN layout", "the layout's error")
  eq(c.clientReports, 0, "caught in the window, not by the client")
  eq(ns.Window.lastError(), "KK-BROKEN layout", "and kept")
  ns.Panels.layout = layout

  -- With no run, on the very first show: the setup panel, never the menu
  -- as it was created.
  c = T.client({ scriptErrors = true })
  local errors = c.recordErrors()
  ns = c.start()
  ns.Panels.layout = function() error("KK-BROKEN layout", 0) end
  c.slash("/kk")
  eq(ns.Panels.current(), "setup", "no run: the setup panel")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  local _, menu = ns.Window.overlayFrames()
  check(not menu:IsShown(), "the menu hidden")
  eq(#errors, 1, "handed once")
  eq(ns.Window.lastError(), "KK-BROKEN layout", "and kept")
end, nil, 0.2)

test("window: a window that fails to build stays hidden, says so, and the saved run is kept", function()
  local c, ns, w = session(true)
  local saved = c.env.KeystoneKeepDB.run
  check(type(saved) == "string", "a run in the saved data")
  ns.Board.create = function() error("KK-BROKEN board", 0) end
  login(c)
  eq(#w.errors, 1, "the error handed once")
  check(message(w.errors[1]):find("KK-BROKEN board", 1, true), "the build's error: " .. w.errors[1])
  eq(c.clientReports, 0, "caught at login, not by the client")
  check(ns.Driver.getWorld() == nil, "no run restored")
  c.takePrinted()
  c.slash("/kk")
  check(not ns.Window.isShown(), "/kk shows nothing")
  local printed = c.takePrinted()
  check(printed[#printed]:find(ns.L.UI_ERROR_HINT, 1, true), "and says why: " .. tostring(printed[#printed]))
  ns.Window.show()
  check(not ns.Window.isShown(), "nor does Window.show")
  ns.Window.refresh()
  check(has(ns.Window.stateLines(), "KK-BROKEN board"), "/kk state names the error")
  c.fire("PLAYER_LOGOUT")
  eq(ns.db.run, saved, "the saved run is still there at logout")
  eq(#w.errors, 1, "and nothing else raised")
end, nil, 0.1)

test("window: the HUD's bar, status line and ultimate's button never overlap; the placeable's lines fit at 1080's default", function()
  -- Up to 6.4 px a character in the status line's 10 px font, as measured
  -- on the client. The lines are checked at the default window of a
  -- 1080-unit screen; on shorter screens the default window is narrower
  -- than they are.
  local function textW(text) return #text * 6.4 end
  for _, screenH in ipairs({ 668, 768, 1080 }) do
    for _, size in ipairs({ "smallest", "default" }) do
      local what = screenH .. " " .. size
      local saved = size == "smallest" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 1 } }
        or nil
      local c = T.client({ saved = saved, screenH = screenH })
      local ns = c.start()
      c.slash("/kk")
      local frame = c.env.KeystoneKeepFrame
      if size == "smallest" then eq(frame:GetWidth(), frame.bounds[1], what .. ": the smallest width") end
      local status
      for _, r in ipairs(c.regions) do
        if r.kind == "FontString" and r.parent == frame and r.wrap == false then status = r end
      end
      -- The status line runs from the bar's right to the button's left.
      local bar, button = status.points[1].rel, status.points[2].rel
      local fl, _, fw = c.rect(frame)
      local bl, _, bw = c.rect(bar)
      local sl, _, sw = c.rect(status)
      local ul, _, uw = c.rect(button)
      check(bl >= fl and ul + uw <= fl + fw, what .. ": the bar and the button inside the window")
      check(bw >= 50, ("%s: the bar %.1f wide"):format(what, bw))
      check(sw >= 0, ("%s: the status line %.1f wide"):format(what, sw))
      check(bl + bw <= sl and sl + sw <= ul, ("%s: bar %.1f-%.1f, status %.1f-%.1f, button from %.1f"):format(what,
        bl, bl + bw, sl, sl + sw, ul))
      if size == "default" and screenH == 1080 then
        local L = ns.L
        for _, class in ipairs(ns.Content.classes) do
          local name = L["PLACE_" .. class]
          for _, line in ipairs({ L.PLACE_READY_FMT:format(name), L.PLACE_WAIT_FMT:format(name, 99) }) do
            check(textW(line) <= sw, ("%s: %q, about %d px, fits the status line's %.1f"):format(what, line,
              textW(line), sw))
          end
        end
      end
    end
  end
end, nil, 0.2)

test("window: when hooking the game menu raises at login, the saved run is restored and kept, and the error handed", function()
  local c, ns, w = session(true)
  local saved = c.env.KeystoneKeepDB.run
  check(type(saved) == "string", "a run in the saved data")
  ns.Api.hookGameMenu = function() error("KK-BROKEN hook", 0) end
  login(c)
  eq(#w.errors, 1, "the error handed once")
  eq(message(w.errors[1]), "KK-BROKEN hook", "the hook's error")
  eq(c.clientReports, 0, "caught at login, not by the client")
  check(ns.Driver.getWorld() ~= nil, "the run restored")
  eq(ns.Window.lastError(), "KK-BROKEN hook", "and the error kept")
  c.fire("PLAYER_LOGOUT")
  check(type(ns.db.run) == "string", "a run still in the saved data at logout")
end, nil, 0.1)

test("window: a run restored with its placeable cooling shows the wait the cooldown gives, in a draft and in a wave", function()
  -- A Warrior run that places its banner and saves in the next wave
  -- draft, the banner still cooling.
  local c = T.client()
  local ns = c.start()
  c.slash("/kk")
  c.slash("/kk class warrior")
  local spec = ns.Main.spec()
  -- The placeable's node comes after an ultimate's: both, at a keystone
  -- level whose cap fits their cost.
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
  c.seedRandom(3)
  c.click(ns.Panels.frames.setup.start)
  local world = ns.Driver.getWorld()
  local row = ns.Sim.Trigger.rowOf(world, world.spec.tower.placeable)
  check(row > 0, "the run owns the banner")
  local as = world.spec.abilities[world.abl.spec[row]]
  local placed = false
  local frames = 0
  repeat
    if ns.Panels.current() == "draft" then
      local offer = ns.Panels.frames.draft.offers[1]
      if offer.enabled then c.click(offer) end
    elseif world.wave >= 2 and not placed and world.abl.acc[row] <= 0 then
      local x, y = ns.Board.frame:GetCenter()
      c.cursorX, c.cursorY = x + 24, y - 12
      c.mouseDown(ns.Board.frame)
      placed = true
    end
    c.frame(STEP)
    frames = frames + 1
  until (placed and world.draft.open == 1 and world.abl.acc[row] > 0) or frames > 6000
  check(placed and world.draft.open == 1 and world.abl.acc[row] > 0, "saved in a draft with the banner cooling")
  c.fire("PLAYER_LOGOUT")
  local saved = deepCopy(ns.db)
  -- The longest wait the cooldown gives, in whole seconds, at no haste.
  local most = math.ceil(as.cd / (ns.Sim.TICK_RATE or 20))
  local function wait(cl, what)
    local text = statusText(cl, cl.ns) or ""
    local s = tonumber(text:match("(%d+) s$"))
    check(s and s >= 1 and s <= most, ("%s: %q, a wait of 1 to %d s"):format(what, text, most))
  end
  c = T.client({ saved = deepCopy(saved) })
  c.ns = c.start()
  c.slash("/kk")
  click(c, c.ns, "RESUME")
  for _ = 1, 5 do c.frame(STEP) end
  eq(c.ns.Driver.getWorld().draft.open, 1, "back in the draft")
  wait(c, "in the draft")
  c.click(c.ns.Panels.frames.draft.offers[1])
  for _ = 1, 5 do c.frame(STEP) end
  wait(c, "in the wave")
end, nil, 0.3)

test("window: an error in a frame's events, render or HUD is handed once and kept, and the run reaches its draft", function()
  local c, ns, w = session()
  c.slash("/kk")
  click(c, ns, "RESUME")
  c.click(ns.Panels.frames.draft.offers[1])
  local world = ns.Driver.getWorld()
  for _ = 1, 3 do c.frame(STEP) end
  eq(world.draft.open, 0, "the wave plays")
  local Board, Window = ns.Board, ns.Window
  local onEvent, render, updateHud = Board.onEvent, Board.render, Window.updateHud
  Board.onEvent = function() error("KK-BROKEN event", 0) end
  Board.render = function() error("KK-BROKEN render", 0) end
  -- The HUD raises only when a frame update calls it.
  Window.updateHud = function(...)
    if debug.getinfo(2, "S").source:find("UI/Driver.lua", 1, true) then error("KK-BROKEN hud", 0) end
    return updateHud(...)
  end
  local frames = 0
  repeat
    c.frame(STEP)
    frames = frames + 1
  until world.draft.open == 1 or frames > 4000
  eq(world.draft.open, 1, "the run reaches its next draft")
  T.showDraft(c, ns)
  eq(ns.Panels.current(), "draft", "the draft panel shows")
  local got = {}
  for i, e in ipairs(w.errors) do got[i] = message(e) end
  table.sort(got)
  eq(table.concat(got, " | "), "KK-BROKEN event | KK-BROKEN hud | KK-BROKEN render",
    "each error handed once over " .. frames .. " frames")
  eq(c.clientReports, 0, "caught in the frame, not by the client")
  check(Window.lastError():find("KK-BROKEN", 1, true), "and kept: " .. tostring(Window.lastError()))
  Board.onEvent, Board.render, Window.updateHud = onEvent, render, updateHud
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 40 do c.frame(STEP) end
  eq(#w.errors, 3, "the frames after draw with nothing raised")
  -- Another error, or one in a new world, is handed again.
  Board.render = function() error("KK-BROKEN render again", 0) end
  for _ = 1, 3 do c.frame(STEP) end
  eq(#w.errors, 4, "a new message handed")
  eq(message(w.errors[4]), "KK-BROKEN render again", "the new message")
  Board.render = render
end, nil, 0.3)

test("window: when the fallback cannot draw either, the title bar's button resumes and pauses the run", function()
  local c, ns, w = session()
  local L = ns.L
  c.slash("/kk")
  local overlay = ns.Window.overlayFrames()
  local pause = c.button(L.PAUSE)
  eq(pause.enabled, false, "paused: the button is off")
  -- Every menu button's label raising: the pause menu and the fallback
  -- both fail.
  local resume = c.button(L.RESUME)
  local setText = resume.SetText
  resume.SetText = function() error("KK-BROKEN label", 0) end
  ns.Window.refresh()
  check(not overlay:IsShown(), "the overlay hidden")
  eq(pause.enabled, true, "the title bar's button on")
  check(ns.Driver.pauses.user, "the run still paused")
  eq(#w.errors, 1, "handed once")
  c.click(pause)
  check(not ns.Driver.pauses.user, "a click resumes the run")
  eq(pause.enabled, true, "the button stays on")
  c.click(pause)
  check(ns.Driver.pauses.user, "a second click pauses it")
  -- Mended: the pause menu, and the button pauses only.
  resume.SetText = setText
  ns.Window.refresh()
  eq(buttonKeys(c, ns), "RESUME RESTART Main menu Rush ABANDON", "mended: the pause menu")
  eq(pause.enabled, false, "and the button off while paused")
  eq(table.concat(w.problems, "; "), "", "the overlay's rule at every refresh")
end, nil, 0.1)

test("window: the fallback hides a shown panel frame by frame when Panels.hide raises", function()
  local c, ns, w = session()
  c.slash("/kk")
  click(c, ns, "RESUME")
  local draft = ns.Panels.frames.draft
  check(draft:IsShown(), "the draft panel shown")
  ns.Panels.show = function() error("KK-BROKEN show", 0) end
  ns.Panels.hide = function() error("KK-BROKEN hide", 0) end
  ns.Window.refresh()
  eq(buttonKeys(c, ns), "RESUME CLOSE ABANDON", "the fallback")
  check(not draft:IsShown(), "the draft panel hidden")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  eq(#w.errors, 1, "handed once")
end, nil, 0.1)

test("/kk state: sizes, and scale and alpha as drawn, with \"?\" for a reading the client lacks", function()
  local c, ns = session()
  c.slash("/kk")
  local board = ns.Board.frame
  local area, frame = board.parent, c.env.KeystoneKeepFrame
  local function size(r) return ("%.0fx%.0f"):format(r:GetWidth(), r:GetHeight()) end
  check(size(area) ~= size(board) and size(frame) ~= size(area), "three different sizes")
  local lines = ns.Window.stateLines()
  eq(lines[5], ("Window shown yes %s, area %s, board %s"):format(size(frame), size(area), size(board)), "the sizes line")
  local overlay, menu = ns.Window.overlayFrames()
  eq(lines[6], ("Overlay (shown/visible/scale/alpha) 1/1/%.2f/1.0, menu 1/1/%.2f/1.0"):format(
    overlay:GetEffectiveScale(), menu:GetEffectiveScale()), "the overlay line")
  -- A scale and an alpha set on a parent show on the child's reading.
  frame:SetScale(0.004)
  overlay:SetAlpha(0)
  lines = ns.Window.stateLines()
  check(lines[6]:find("Overlay (shown/visible/scale/alpha) 1/1/0.00/0.0, menu 1/1/0.00/0.0", 1, true),
    "a parent's scale and alpha: " .. lines[6])
  frame:SetScale(1)
  overlay:SetAlpha(1)
  menu.GetEffectiveAlpha = false
  lines = ns.Window.stateLines()
  check(lines[6]:find(("menu 1/1/%.2f/?"):format(menu:GetEffectiveScale()), 1, true), "a missing reading: " .. lines[6])
  menu.GetEffectiveAlpha = nil
end, nil, 0.1)

test("window: an error handed to the client's handler carries its stack when the client gives one", function()
  local c, ns, w = session()
  local broken = breakPanels(ns)
  c.slash("/kk")
  broken.draft = true
  c.env.debugstack = function() return "KK-STACK" end
  click(c, ns, "RESUME")
  eq(w.errors[1], "KK-BROKEN draft\nKK-STACK", "the message, then the stack")
  eq(ns.Window.lastError(), "KK-BROKEN draft", "the message alone kept")
  c.env.debugstack = nil
  click(c, ns, "RESUME")
  eq(w.errors[2], "KK-BROKEN draft", "no stack on a client without one")
end, nil, 0.1)

test("the mock: no field the addon sets on a region holds a value of a kind the mock keeps there", function()
  local c = T.client({ saved = deepCopy(draftSave()), scriptErrors = true })
  local errors = c.recordErrors()
  local ns = c.start()
  local P = ns.Panels.frames
  c.slash("/kk")
  click(c, ns, "RESUME")
  for _, b in ipairs(P.draft.offers) do c.hover(b) end
  c.hover(P.draft.refresh)
  c.hover(P.draft.banish)
  c.click(P.draft.banish)
  c.time = c.time + 1
  c.click(P.draft.banish)
  c.time = c.time + 1
  pickAndPlay(c, ns)
  for _ = 1, 40 do c.frame(STEP) end
  click(c, ns, "PAUSE")
  click(c, ns, "MAIN_MENU")
  c.click(ns.Menu.tile("talents"))
  for _, b in ipairs(P.talents.nodes) do c.hover(b) end
  for _, b in ipairs(P.talents.keepIcons) do c.hover(b) end
  c.click(P.talents.back)
  c.click(P.setup.start)
  click(c, ns, "CANCEL")
  c.click(P.setup.back)
  click(c, ns, "ABANDON")
  click(c, ns, "ABANDON")
  c.click(P.setup.start)
  c.click(P.draft.offers[1])
  for _ = 1, 20 do c.frame(STEP) end
  ns.Driver.getWorld().status = "lost"
  ns.Window.refresh()
  click(c, ns, "RESTART")
  for _ = 1, 5 do c.frame(STEP) end
  ns.Driver.markFaulted("probe", ns.Driver.getWorld().tick)
  local broken = breakPanels(ns)
  broken.setup = true
  click(c, ns, "MAIN_MENU")
  broken.setup = nil
  c.slash("/kk state")
  c.gameMenu:Show()
  c.gameMenu:Hide()
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  c.slash("/kk reset")
  -- Main menu pauses and refreshes, then refreshes: the setup panel
  -- raises in both.
  eq(#errors, 2, "two errors raised on purpose")
  eq(message(errors[1]) .. " | " .. message(errors[2]), "KK-BROKEN setup | KK-BROKEN setup", "the errors themselves")
  eq(table.concat(c.fieldProblems(), ", "), "", "fields of the wrong kind")
  -- The check itself: a frame's level and its anchors taken over.
  local setup = P.setup
  setup.level, setup.points = setup.title, setup.title
  local i = indexOf(c.regions, setup)
  eq(table.concat(c.fieldProblems(), ", "), ("Frame %d.level holds table, Frame %d.points holds table"):format(i, i),
    "the check sees both")
end, nil, 0.3)
