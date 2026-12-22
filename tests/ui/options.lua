-- The options panel, asked for on 2026-12-19: the brag's mute in the
-- addon itself, in a menu a gear beside the title bar's Pause button
-- opens. Its boxes are the settings the game's settings panel shows too.

local T = ...
local test, eq, check = T.test, T.eq, T.check

local ADDON = T.Loader.ADDON
local TOO_LARGE = { { "SAVED_VARIABLES_TOO_LARGE", ADDON }, { "ADDON_LOADED", ADDON }, { "PLAYER_LOGIN" },
  { "PLAYER_ENTERING_WORLD" } }
-- A saved window smaller than the client lets it be: the window opens at
-- its smallest.
local SMALLEST = { point = "LEFT", relPoint = "LEFT", x = 0, y = 0, w = 1, h = 1 }

-- A logged-in client with the window open, Forever unless opts.classic,
-- with the game's settings panel unless opts.settings is false. With
-- opts.events, the addon is loaded and those events are fired in order
-- instead of the login's own.
local function client(opts)
  opts = opts or {}
  local c = T.client({ settings = opts.settings ~= false, saved = opts.saved })
  if not opts.classic then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
    c.env.issecretvalue = function() return false end
  end
  c.inGuild, c.inGroup = true, true
  c.seedRandom(3)
  local ns
  if opts.events then
    ns = c.loadAddon()
    for _, e in ipairs(opts.events) do c.fire(e[1], e[2]) end
  else
    ns = c.start()
  end
  c.slash("/kk")
  c.takePrinted()
  return c, ns
end

-- The options panel, opened by a click on the gear.
local function open(c, ns)
  c.click(T.gear(c))
  return ns.Panels.frames.options
end

-- A run started from the setup panel, its first offer picked, playing.
local function play(c, ns)
  c.click(c.button(ns.L.START_RUN))
  c.click(ns.Panels.frames.draft.offers[1])
  c.advance(0.5)
  check(not ns.Driver.isPaused(), "the run plays")
end

-- The window's title bar: the title, the Pause button and the close
-- button, found by what they are rather than by the addon's locals.
local function titleBar(c, ns)
  local pause = c.button(ns.L.PAUSE)
  local bar = pause.parent
  local title, close
  for _, r in ipairs(bar.children) do
    if r.kind == "FontString" then title = r end
    if r.template == "UIPanelCloseButton" then close = r end
  end
  return bar, title, pause, close
end

-- Left and right edges on screen.
local function span(c, r)
  local l, _, w = c.rect(r)
  return l, l + w
end

test("options: on Forever, a gear left of Pause opens the options over the paused run", function()
  local c, ns = client({ saved = { schema = 1, window = SMALLEST } })
  local L = ns.L
  local gear = T.gear(c)
  check(gear and gear:IsVisible(), "the gear shows")
  -- At the smallest window, the title, the gear, Pause and the close
  -- button sit in that order across the bar without overlapping.
  local bar, title, pause, close = titleBar(c, ns)
  local bl, bb, bw, bh = c.rect(bar)
  local gl, gb, gw, gh = c.rect(gear)
  check(gb >= bb and gb + gh <= bb + bh, "the gear fits the bar's height")
  local tl, tr = span(c, title)
  local pl, pr = span(c, pause)
  local cl = span(c, close)
  check(tl >= bl, "the title starts inside the bar")
  check(tr > tl, "the title keeps room")
  check(tr <= gl, ("the title ends before the gear: %s, %s"):format(tr, gl))
  check(gl + gw <= pl, ("the gear ends before Pause: %s, %s"):format(gl + gw, pl))
  check(pr <= cl, "Pause ends before the close button")
  check(cl < bl + bw, "the close button starts inside the bar")
  eq(title.wrap, false, "the title keeps one line, cut short where it is longer")

  c.hover(gear)
  eq(c.tooltip.title, L.OPTIONS, "the gear's tooltip names the options")
  eq(c.tooltip.owner, gear, "on the gear")
  check(not c.tooltip:IsShown(), "gone once the pointer leaves")

  play(c, ns)
  local p = open(c, ns)
  eq(ns.Panels.current(), "options", "the gear opens the options")
  check(p:IsVisible(), "the options panel shows")
  eq(p.title:GetText(), L.OPTIONS, "under its title")
  eq(T.overlayProblem(c, ns), nil, "the overlay holds the options panel alone")
  check(ns.Driver.pauses.user, "the run pauses")
  check(not pause.enabled, "Pause takes no click while it is paused")
  local world = ns.Driver.getWorld()
  local tick = world.tick
  c.advance(1)
  eq(world.tick, tick, "the run stands still behind the panel")

  c.click(p.back)
  check(not p:IsShown(), "Back closes the options")
  check(ns.Driver.pauses.user, "the run stays paused")
  c.click(c.button(L.RESUME))
  c.advance(1)
  check(world.tick > tick, "Resume on the pause menu plays the run on")

  open(c, ns)
  c.click(T.gear(c))
  check(not p:IsShown(), "the gear again closes the options")
  check(#c.buttons(L.RESUME) == 1, "on the pause menu")
end, nil, 0.6)

test("options: the mute box, the game's settings checkbox and /kk mute are one switch", function()
  local c, ns = client()
  local game = c.panel.settings[ns.Brag.MUTE_VARIABLE]
  local p = open(c, ns)
  local mute = p.mute
  eq(mute.labelText:GetText(), game:GetName(), "the box has the game's checkbox's name")
  check(mute.enabled, "the box takes a click")
  eq(mute:GetChecked(), false, "unchecked at install: the brag is on")
  c.click(mute)
  eq(ns.db.settings.bragMuted, true, "a click mutes the brag")
  check(ns.Brag.muted(), "muted")
  eq(game:GetValue(), true, "the game's checkbox reads checked")
  eq(mute:GetChecked(), true, "the box reads checked")
  c.slash("/kk unmute")
  eq(mute:GetChecked(), false, "/kk unmute unchecks the open panel's box")
  game:SetValue(true)
  eq(mute:GetChecked(), true, "the game's checkbox checks the open panel's box")
  c.click(mute)
  eq(ns.db.settings.bragMuted, false, "a second click unmutes")
  eq(game:GetValue(), false, "the game's checkbox reads unchecked")

  -- A click on the box's label counts as one on the box.
  local s = mute:GetEffectiveScale()
  local ml, mr = span(c, mute)
  local _, lr = span(c, mute.labelText)
  check(mute.hitInsets and mr - mute.hitInsets[2] * s >= lr,
    ("the box's click area reaches the end of its label: %s, %s"):format(mr - (mute.hitInsets or { 0, 0 })[2] * s, lr))
  check(ml - mute.hitInsets[1] * s <= ml, "and starts at the box")

  c.click(mute)
  c.fire("PLAYER_LOGOUT")
  c, ns = client({ saved = c.env.KeystoneKeepDB })
  eq(open(c, ns).mute:GetChecked(), true, "checked after a reload")
end, nil, 0.65)

test("options: the channel buttons pick one channel and the version box the notice, as the game's panel does", function()
  local c, ns = client()
  local channel = c.panel.settings[ns.Brag.CHANNEL_VARIABLE]
  local notice = c.panel.settings[ns.VersionCheck.VARIABLE]
  local dropdown
  for _, ctl in ipairs(c.panel.controls) do
    if ctl.setting == channel then dropdown = ctl end
  end
  local p = open(c, ns)
  local shown, listed = {}, {}
  for i, r in ipairs(p.channels) do shown[i] = r.kkChannel .. " " .. r.labelText:GetText() end
  for i, d in ipairs(dropdown.options()) do listed[i] = d.value .. " " .. d.label end
  eq(table.concat(shown, ", "), table.concat(listed, ", "), "the game's dropdown's choices, in its order")
  local function checked()
    local out = {}
    for _, r in ipairs(p.channels) do
      if r:GetChecked() then out[#out + 1] = r.kkChannel end
    end
    return table.concat(out, " ")
  end
  eq(checked(), "GUILD", "Guild at install")
  c.click(p.channels[2])
  eq(ns.db.settings.bragChannel, "PARTY", "a click on Party picks it")
  eq(channel:GetValue(), "PARTY", "the game's dropdown reads Party")
  eq(checked(), "PARTY", "Party alone checked")
  c.click(p.channels[2])
  eq(checked(), "PARTY", "a second click on Party keeps it checked")
  channel:SetValue("SAY")
  eq(checked(), "SAY", "the game's dropdown moves the open panel's choice")

  local on = notice:GetValue()
  eq(p.version:GetChecked(), on, "the version box reads the notice's setting")
  check(p.version.enabled, "the version box takes a click")
  c.click(p.version)
  eq(ns.db.settings.versionNotice, not on, "a click turns the notice over")
  eq(notice:GetValue(), not on, "the game's checkbox reads it")
  notice:SetValue(on)
  eq(p.version:GetChecked(), on, "the game's checkbox moves the open panel's box")
  eq(p.hint:GetText(), "", "no hint while every change takes")
end, nil, 0.45)

-- The spell-sound mute, asked for on 2026-12-22: "Il va falloir mettre un
-- mute sur le son des spell dans les options", beside the chat mute, in
-- the addon's panel and the game's settings.
test("options: the spell-sound mute sits beside the chat mute and is the game's checkbox too", function()
  local c, ns = client()
  local setting = c.panel.settings[ns.Skin.SOUND_VARIABLE]
  check(setting, "the game's panel has it")
  eq(setting.varType .. " " .. setting.label .. " " .. tostring(setting.default), "boolean " .. ns.L.SETTING_SPELL_SOUND .. " true",
    "a boolean, defaulting to muted as the chat mute does")
  local p = open(c, ns)
  eq(p.spellSound.labelText:GetText(), ns.L.SETTING_SPELL_SOUND, "its label")
  eq(ns.db.settings.spellSoundMuted, false, "off at install")
  eq(p.spellSound:GetChecked(), false, "unchecked")
  c.click(p.spellSound)
  eq(ns.db.settings.spellSoundMuted, true, "a click mutes")
  eq(setting:GetValue(), true, "the game's checkbox reads it")
  eq(p.mute:GetChecked(), false, "the chat mute stays as it was")
  setting:SetValue(false)
  eq(p.spellSound:GetChecked(), false, "the game's checkbox moves the open panel's box")
  eq(ns.db.settings.spellSoundMuted, false, "unmuted")
  c.click(p.spellSound)
  c.fire("PLAYER_LOGOUT")
  c, ns = client({ saved = c.env.KeystoneKeepDB })
  eq(open(c, ns).spellSound:GetChecked(), true, "muted after a reload")
end, nil, 0.6)

test("options: saved data that did not load or a damaged value keeps the spell sounds muted", function()
  local c, ns = client({ events = TOO_LARGE })
  local p = open(c, ns)
  eq(p.spellSound:GetChecked(), true, "reads muted")
  check(not p.spellSound.enabled, "and takes no click")
  eq(ns.Skin.setSoundMuted(false), false, "unmuting is refused")
  eq(ns.db.settings.spellSoundMuted, true, "the fresh data holds it muted")
  for _, v in ipairs({ "yes", 1 }) do
    local c2, ns2 = client({ saved = { schema = 1, settings = { spellSoundMuted = v } } })
    eq(ns2.db.settings.spellSoundMuted, true, "a saved " .. type(v) .. " reads as muted")
    eq(ns2.Skin.soundMuted(), true, "and mutes")
  end
  local c3, ns3 = client({ saved = { schema = 1, settings = { spellSoundMuted = false } } })
  eq(ns3.Skin.soundMuted(), false, "a saved false plays")
  local c4, ns4 = client({ classic = true })
  eq(ns4.Skin.soundMuted(), true, "Classic Era reads as muted")
end, nil, 0.6)

test("options: saved data that did not load holds the mute on, and the hint says why", function()
  local c, ns = client({ events = TOO_LARGE })
  local p = open(c, ns)
  eq(p.mute:GetChecked(), true, "the mute reads checked")
  check(not p.mute.enabled, "and takes no click")
  eq(p.version:GetChecked(), false, "the version notice reads off")
  check(not p.version.enabled, "and takes no click")
  eq(p.hint:GetText(), ns.L.BRAG_SAVED_UNREAD, "the hint says why")
  check(p.channels[1].enabled, "the channel still takes a click")
  eq(T.overlayProblem(c, ns), nil, "Back still leads out")

  c, ns = client({ settings = false })
  p = open(c, ns)
  eq(p.hint:GetText(), ns.L.SETTINGS_MISSING, "without the game's settings panel, the hint says nothing is posted")
  c.click(p.mute)
  eq(ns.db.settings.bragMuted, true, "the box still mutes")
end, nil, 0.6)

test("options: Classic Era has no gear and no options panel", function()
  local c, ns = client({ classic = true })
  eq(T.gear(c), nil, "no gear")
  local _, title, pause = titleBar(c, ns)
  local _, tr = span(c, title)
  local pl = span(c, pause)
  check(tr <= pl, "the title ends before Pause")
  ns.Window.openOptions()
  eq(ns.Window.options, false, "Window.openOptions does nothing")
  check(ns.Panels.current() ~= "options", "the setup panel stays: " .. tostring(ns.Panels.current()))
end, nil, 0.5)

test("options: closing the window or a new run closes the options", function()
  local c, ns = client()
  local p = open(c, ns)
  local _, _, _, close = titleBar(c, ns)
  c.click(close)
  c.slash("/kk")
  check(not p:IsShown(), "the window opens again without the options")
  eq(ns.Window.options, false, "closed")
  open(c, ns)
  c.slash("/kk new")
  check(not p:IsShown(), "a new run's draft shows instead")
  eq(ns.Panels.current(), "draft", "the draft")
end, nil, 0.55)

test("options: an options panel that fails to show gives way to the fallback menu, whose Resume leads past it", function()
  local c, ns = client()
  local errors = c.recordErrors()
  local show = ns.Panels.show
  ns.Panels.show = function(name)
    if name == "options" then error("KK-BROKEN options", 0) end
    return show(name)
  end
  play(c, ns)
  c.click(T.gear(c))
  eq((errors[1] or ""):match("^[^\n]*"), "KK-BROKEN options", "the error handed, before its stack")
  eq(#c.buttons(ns.L.ABANDON), 1, "the fallback menu")
  eq(T.overlayProblem(c, ns), nil, "the overlay's rule")
  c.click(c.button(ns.L.RESUME))
  eq(#errors, 1, "Resume shows no broken panel again")
  check(not ns.Driver.isPaused(), "the run goes on")
end, nil, 0.6)
