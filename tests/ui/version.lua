-- The version notice: its compatibility calls (the addon message prefix,
-- the one addon message send, the timer, the server clock, the player's
-- name), on mock clients that count every send (c.sent).

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- A logged-in client, Forever unless opts.classic, with the game's
-- settings panel unless opts.settings is false, in a guild unless
-- opts.noGuild. opts.version is the TOC's Version field ("0.1.0-dev" by
-- default), opts.saved the saved data, opts.noTimer and opts.noServerTime
-- drop those APIs; opts.before(c) runs before the addon loads. The login's
-- prints are kept for c.takePrinted only with opts.keepPrinted.
local function client(opts)
  opts = opts or {}
  local c = T.client({ settings = opts.settings ~= false, saved = opts.saved, noTimer = opts.noTimer,
    noServerTime = opts.noServerTime })
  if not opts.classic then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  end
  c.env.issecretvalue = function(v) return v == c.SECRET end
  c.tocVersion = opts.version or "0.1.0-dev"
  c.inGuild = not opts.noGuild
  c.seedRandom(opts.seed or 3)
  if opts.before then opts.before(c) end
  local ns
  if opts.events then
    ns = c.loadAddon()
    for _, e in ipairs(opts.events) do c.fire(e[1], e[2]) end
  else
    ns = c.start()
  end
  if not opts.keepPrinted then c.takePrinted() end
  return c, ns
end

-- The addon messages among c.sent from index from on.
local function addonSends(c, from)
  local out = {}
  for i = from or 1, #c.sent do
    if c.sent[i].api == "C_ChatInfo.SendAddonMessage" then out[#out + 1] = c.sent[i] end
  end
  return out
end

test("version: the compatibility layer registers the addon's prefix on Forever only", function()
  local c, ns = client()
  local Api = ns.Api
  eq(Api.ADDON_PREFIX, "KeystoneKeep", "the prefix")
  check(#Api.ADDON_PREFIX <= 16, "the prefix fits the client's 16 characters")
  check(Api.registerAddonPrefix(), "registered, or registered already")
  check(c.prefixes.KeystoneKeep, "the client knows it")
  check(Api.registerAddonPrefix(), "a duplicate counts as registered")
  for _, r in ipairs({ 2, 3, false, "x", c.SECRET }) do
    c.prefixResult = r
    eq(Api.registerAddonPrefix(), false, "an answer of " .. tostring(r))
  end
  c.prefixResult = true
  check(Api.registerAddonPrefix(), "true, as an older client answers")
  c.prefixResult = nil
  c.prefixRaise = true
  eq(Api.registerAddonPrefix(), false, "a call that raises")
  c.prefixRaise = false
  local register = c.env.C_ChatInfo.RegisterAddonMessagePrefix
  c.env.C_ChatInfo.RegisterAddonMessagePrefix = nil
  eq(Api.registerAddonPrefix(), false, "no registration API")
  c.env.C_ChatInfo.RegisterAddonMessagePrefix = register
  c.env.Enum = nil
  check(Api.registerAddonPrefix(), "the client's numbers without its Enum table")
  c = client({ classic = true })
  eq(c.ns.Api.registerAddonPrefix(), false, "Classic Era: not registered")
  eq(next(c.prefixes), nil, "Classic Era: no prefix registered at all")
  eq(#c.sent, 0, "nothing sent")
end)

test("version: the compatibility layer's addon message takes a version to the guild and refuses every bad case", function()
  local c, ns = client({ version = "test" })
  local Api, settings = ns.Api, ns.db.settings
  settings.versionNotice = true
  check(Api.sendAddonVersion("0.1.0"), "a version, queued")
  check(Api.sendAddonVersion("99.999.999"), "the largest")
  eq(#c.sent, 2, "two sends")
  local s = c.sent[1]
  eq(s.api .. " " .. s.prefix .. " " .. s.text .. " " .. s.chatType .. " " .. tostring(s.target),
    "C_ChatInfo.SendAddonMessage KeystoneKeep 0.1.0 GUILD nil", "the send")
  local function none(what, fn)
    local before = #c.sent
    eq(fn(), false, what .. ": refused")
    eq(#c.sent, before, what .. ": nothing sent")
  end
  for _, v in ipairs({ false, "yes", 1 }) do
    settings.versionNotice = v
    none("versionNotice " .. tostring(v), function() return Api.sendAddonVersion("0.1.0") end)
  end
  settings.versionNotice = nil
  none("versionNotice nil", function() return Api.sendAddonVersion("0.1.0") end)
  settings.versionNotice = true
  ns.db.settings = nil
  none("no settings table", function() return Api.sendAddonVersion("0.1.0") end)
  ns.db.settings = settings
  local db = ns.db
  ns.db = nil
  none("no saved data", function() return Api.sendAddonVersion("0.1.0") end)
  ns.db = db
  ns.state.savedUnread = true
  none("saved data unread", function() return Api.sendAddonVersion("0.1.0") end)
  ns.state.savedUnread = false
  ns.state.dbNewer = true
  none("data from a newer version", function() return Api.sendAddonVersion("0.1.0") end)
  ns.state.dbNewer = nil
  for _, text in ipairs({ "0.1.0-dev", "1.2", "1.2.3.4", "a.b.c", "", " 1.2.3", "1.2.3 ", "1..3", "12345678.123456.1",
    "1.2.3|r", "1.2.3\n" }) do
    none("text " .. text, function() return Api.sendAddonVersion(text) end)
  end
  none("no text", function() return Api.sendAddonVersion(nil) end)
  none("a number", function() return Api.sendAddonVersion(1) end)
  local send = c.env.C_ChatInfo.SendAddonMessage
  c.env.C_ChatInfo.SendAddonMessage = nil
  none("no send API", function() return Api.sendAddonVersion("0.1.0") end)
  c.env.C_ChatInfo.SendAddonMessage = send
  ns.Client.key = "classic_era"
  none("another client", function() return Api.sendAddonVersion("0.1.0") end)
  ns.Client.key = "forever"
  eq(#c.sent, 2, "still two sends")
  for _, r in ipairs({ 3, 5, 8, 11, 12, false, c.SECRET }) do
    c.addonResult = r
    local before = #c.sent
    eq(Api.sendAddonVersion("0.1.0"), false, "an answer of " .. tostring(r) .. " is no success")
    eq(#c.sent, before + 1, "an answer of " .. tostring(r) .. ": tried once")
  end
  c.addonResult = nil
  eq(Api.sendAddonVersion("0.1.0"), false, "no answer is no success")
  c.addonResult = true
  check(Api.sendAddonVersion("0.1.0"), "true, as an older client answers")
  c.addonResult = 0
  c.addonRaise = true
  local before = #c.sent
  eq(Api.sendAddonVersion("0.1.0"), false, "a send that raises returns false")
  eq(#c.sent, before + 1, "it was tried once")
  c.addonRaise = false
  c.env.Enum = nil
  check(Api.sendAddonVersion("0.1.0"), "the client's numbers without its Enum table")
  for _, m in ipairs(addonSends(c)) do
    eq(m.prefix .. " " .. m.chatType, "KeystoneKeep GUILD", "every addon message: the prefix, to the guild")
  end
  eq(#addonSends(c), #c.sent, "no other send")
end)

test("version: the compatibility layer's timer, server clock and player name", function()
  local c, ns = client({ version = "test" })
  local Api = ns.Api
  local ran = 0
  check(Api.delay(2, function() ran = ran + 1 end), "the timer takes the call")
  c.advance(1.9)
  eq(ran, 0, "not before its delay")
  c.advance(0.2)
  eq(ran, 1, "once at its delay")
  c.advance(5)
  eq(ran, 1, "once only")
  eq(Api.delay("x", function() end), false, "a call the timer refuses")
  eq(Api.serverTime(), c.serverTime + math.floor(c.time), "the server clock")
  for _, v in ipairs({ c.SECRET, "1", 1.5, -1, 0 / 0 }) do
    c.env.GetServerTime = function() return v end
    eq(Api.serverTime(), nil, "a clock answering " .. tostring(v))
  end
  c.env.GetServerTime = function() error("no") end
  eq(Api.serverTime(), nil, "a clock that raises")
  local name, second = Api.playerName()
  eq(name .. " " .. second, "Tester Mock", "the player's name")
  c.playerSurname = nil
  eq(select("#", Api.playerName()) .. " " .. tostring(select(2, Api.playerName())), "2 nil", "no second part")
  c.playerName = c.SECRET
  eq(Api.playerName(), nil, "a secret name")
  c.env.UnitName = nil
  eq(Api.playerName(), nil, "no UnitName")
  c = client({ version = "test", noTimer = true, noServerTime = true })
  ran = 0
  eq(c.ns.Api.delay(1, function() ran = ran + 1 end), false, "no timer: refused")
  c.advance(3)
  eq(ran, 0, "no timer: never runs")
  eq(c.ns.Api.serverTime(), nil, "no server clock")
  eq(#c.sent, 0, "nothing sent")
end)

local ADDON = T.Loader.ADDON
local PREFIX = "KeystoneKeep"
local PRINT = "|cff66bbffKeystone Keep|r: "
local LOGIN_AT = 5.1 -- seconds after the login's loading screen, past the login send

-- The version notice's own lines among the messages printed since the
-- last call.
local function notices(c)
  local out = {}
  for _, msg in ipairs(c.takePrinted()) do
    if msg:find(" is available; this is ", 1, true) then out[#out + 1] = msg end
  end
  return out
end

local function line(ns, newer)
  return PRINT .. ns.L.VERSION_NEWER_FMT:format(newer, ns.VersionCheck.own())
end

-- A guild member's version message, as the client delivers it.
local function hear(c, text, opts)
  opts = opts or {}
  c.addonMessage(opts.prefix or PREFIX, text, opts.channel or "GUILD", opts.sender or "Other Member")
end

-- The saved data a logout leaves, and a client logged in on it,
-- opts.later seconds of server time later.
local function reload(c, opts)
  opts = opts or {}
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  local serverTime = c.serverTime + math.floor(c.time) + (opts.later or 0)
  local before = opts.before
  opts.saved = saved
  opts.before = function(c2)
    c2.serverTime = serverTime
    if before then before(c2) end
  end
  return client(opts)
end

test("version: the TOC's version reads as its leading a.b.c; parse takes a strict a.b.c within its bounds", function()
  local _, ns = client({ version = "test" })
  local V = ns.VersionCheck
  for field, want in pairs({ ["0.1.0-dev"] = "0.1.0", ["1.2.3"] = "1.2.3", ["10.20.30 beta"] = "10.20.30",
    ["2.0.0a"] = "2.0.0", ["007.000.001"] = "7.0.1", ["99.999.999"] = "99.999.999" }) do
    eq(V.fromToc(field), want, "the field " .. field)
  end
  for _, field in ipairs({ "test", "", "v1.2.3", "1.2", "1.2.3.4", "100.0.0", "1.1000.0", "1.0.1000", "-1.2.3",
    " 1.2.3", "1.2.3.", "0000000000001.2.3" }) do
    eq(V.fromToc(field), nil, "the field '" .. field .. "'")
  end
  eq(V.fromToc(nil), nil, "no field")
  eq(V.fromToc(5), nil, "a number")
  for _, text in ipairs({ "0.0.0", "99.999.999", "1.2.3", "007.1.1", "000000000000.1.1" }) do
    check(V.parse(text), "parses " .. text)
  end
  eq(select("#", V.parse("1.20.300")) .. " " .. table.concat({ V.parse("1.20.300") }, " "), "3 1 20 300", "the numbers")
  for _, text in ipairs({ "100.1.1", "1.1000.1", "1.1.1000", "1.2", "1.2.3.4", "1.2.3-dev", "-1.2.3", " 1.2.3",
    "1.2.3 ", "1. 2.3", "a.b.c", "", "0000000000001.2.3", "1.2.3\n", "1.2.3|r", "1,2,3", "1.2.3\0" }) do
    eq(V.parse(text), nil, "refuses '" .. text .. "'")
  end
  for _, v in ipairs({ 1, true, {} }) do eq(V.parse(v), nil, "refuses a " .. type(v)) end
  check(V.key("1.2.3") < V.key("1.10.0") and V.key("1.10.0") < V.key("2.0.0") and V.key("0.9.999") < V.key("1.0.0"),
    "versions order by their numbers, not their text")
  eq(V.key("01.02.03"), V.key("1.2.3"), "leading zeros change nothing")
end)

test("version: one guild message a few seconds after login, none again on a later loading screen", function()
  local c, ns = client()
  eq(ns.VersionCheck.own(), "0.1.0", "the version, from 0.1.0-dev")
  check(c.prefixes[PREFIX], "the prefix registered")
  local registered = false
  for _, f in ipairs(c.frames) do
    if f.events.CHAT_MSG_ADDON then registered = true end
  end
  check(registered, "CHAT_MSG_ADDON registered")
  eq(#c.sent, 0, "nothing at once")
  c.advance(4.9)
  eq(#c.sent, 0, "nothing before the delay")
  c.advance(0.2)
  eq(#c.sent, 1, "one message")
  local s = c.sent[1]
  eq(s.api .. " " .. s.prefix .. " " .. s.text .. " " .. s.chatType, "C_ChatInfo.SendAddonMessage KeystoneKeep 0.1.0 GUILD",
    "the version alone, to the guild, under the prefix")
  c.advance(30)
  c.fire("PLAYER_ENTERING_WORLD")
  c.fire("ADDON_LOADED", ADDON)
  c.advance(30)
  c.fire("PLAYER_ENTERING_WORLD")
  c.advance(30)
  eq(#c.sent, 1, "no second message in the session")
  eq(#c.timers, 0, "no timer left")
  eq(#notices(c), 0, "no line")
end, nil, 0.5)

test("version: no message outside a guild, with the setting off, without a version, a timer or the panel", function()
  local cases = {
    { "outside a guild", { noGuild = true } },
    { "the setting off", { saved = { schema = 1, settings = { versionNotice = false } } } },
    { "a TOC version that is no a.b.c", { version = "test" } },
    { "a TOC version 1.2", { version = "1.2" } },
    { "no timer", { noTimer = true } },
    { "no settings panel", { settings = false } },
    { "a settings call that fails", { before = function(c) c.settingsRaise = "RegisterAddOnCategory" end } },
    { "the prefix refused", { before = function(c) c.prefixResult = 3 end } },
    { "the prefix registration raising", { before = function(c) c.prefixRaise = true end } },
    { "no prefix registration", { before = function(c) c.env.C_ChatInfo.RegisterAddonMessagePrefix = nil end } },
    { "no guild API", { before = function(c) c.env.IsInGuild = nil end } },
    { "a chat lockdown", { before = function(c) c.chatLockdown = true end } },
    { "no lockdown API", { before = function(c) c.env.C_ChatInfo.InChatMessagingLockdown = nil end } },
  }
  for _, case in ipairs(cases) do
    local c, ns = client(case[2])
    local errors = c.recordErrors()
    c.advance(30)
    hear(c, "0.0.1")
    c.advance(30)
    eq(#c.sent, 0, case[1] .. ": nothing sent")
    eq(#errors, 0, case[1] .. ": no error")
  end
  local c = client({ noGuild = true })
  c.advance(4)
  c.inGuild = true
  c.advance(1.2)
  eq(#c.sent, 1, "in a guild by the time the delay ends: one message")
end, nil, 2)

test("version: on Classic Era nothing registers, nothing is sent and nothing raises", function()
  local c, ns = client({ classic = true, saved = { schema = 1, settings = { versionNotice = true } } })
  local errors = c.recordErrors()
  eq(ns.Client.key, "classic_era", "Classic Era")
  eq(next(c.prefixes), nil, "no prefix")
  for _, f in ipairs(c.frames) do
    check(not f.events.CHAT_MSG_ADDON, "CHAT_MSG_ADDON not registered")
  end
  eq(#c.panel.categories, 0, "no settings")
  eq(ns.VersionCheck.isOn(), false, "reads off")
  eq(ns.VersionCheck.setOn(true), false, "cannot be turned on")
  c.advance(30)
  hear(c, "0.0.1")
  hear(c, "9.9.9")
  ns.VersionCheck.onAddonMessage(PREFIX, "0.0.1", "GUILD", "Other Member")
  ns.VersionCheck.onAddonMessage(PREFIX, "9.9.9", "GUILD", "Other Member")
  c.advance(30)
  eq(#c.sent, 0, "nothing sent")
  eq(#notices(c), 0, "no line")
  eq(ns.db.versionSeen, nil, "nothing kept")
  eq(#errors, 0, "no error")
end, nil, 0.5)

test("version: a send the client refuses, raises or throttles is dropped, never retried", function()
  for _, how in ipairs({ "raise", 3, 5, 8, 11, 12, false, "secret", "none" }) do
    local c = client({ before = function(c0)
      if how == "raise" then c0.addonRaise = true
      elseif how == "secret" then c0.addonResult = c0.SECRET
      elseif how == "none" then c0.addonResult = nil
      else c0.addonResult = how end
    end })
    local errors = c.recordErrors()
    c.advance(LOGIN_AT)
    eq(#c.sent, 1, tostring(how) .. ": one attempt")
    hear(c, "0.0.1")
    c.advance(30)
    eq(#c.sent, 1, tostring(how) .. ": the attempt opened the window: a reply within it is dropped")
    c.advance(60)
    eq(#c.sent, 1, tostring(how) .. ": no retry")
    hear(c, "0.0.1")
    c.advance(10)
    eq(#c.sent, 2, tostring(how) .. ": an older version later gets its one reply attempt")
    c.advance(60)
    eq(#c.sent, 2, tostring(how) .. ": and no retry")
    eq(#errors, 0, tostring(how) .. ": no error")
    eq(#c.timers, 0, tostring(how) .. ": no timer left")
  end
  local c = client()
  c.env.C_ChatInfo.SendAddonMessage = nil
  local errors = c.recordErrors()
  c.advance(30)
  hear(c, "0.0.1")
  c.advance(30)
  eq(#c.sent .. " " .. #errors, "0 0", "no send API: nothing sent, no error")
end, nil, 2)

test("version: a newer version is told once per session and kept", function()
  local c, ns = client()
  c.advance(LOGIN_AT)
  hear(c, "0.2.0")
  eq(table.concat(notices(c), " | "), line(ns, "0.2.0"), "one line")
  eq(ns.L.VERSION_NEWER_FMT:format("0.2.0", "0.1.0"), "Keystone Keep 0.2.0 is available; this is 0.1.0.", "the words")
  eq(ns.db.versionSeen.version .. " " .. ns.db.versionSeen.at, "0.2.0 " .. (c.serverTime + math.floor(c.time)), "kept with the time")
  hear(c, "0.2.0", { sender = "Third Member" })
  hear(c, "0.3.0")
  hear(c, "0.2.5")
  c.advance(30)
  eq(#notices(c), 0, "no second line in the session")
  eq(ns.db.versionSeen.version, "0.3.0", "the newest kept")
  eq(#c.sent, 1, "only the login message: a newer version gets no reply")
end, nil, 0.5)

test("version: a kept newer version is told again at the next login while newer and fresh, else dropped", function()
  local c, ns = client()
  c.advance(LOGIN_AT)
  hear(c, "0.2.0")
  notices(c)
  local at = ns.db.versionSeen.at
  -- The next login, a day later: told once, at its first loading screen.
  local c2, ns2 = reload(c, { later = 24 * 3600, keepPrinted = true })
  eq(table.concat(notices(c2), " | "), line(ns2, "0.2.0"), "told at the login")
  eq(ns2.db.versionSeen.at, at, "kept with the time it was heard")
  c2.fire("PLAYER_ENTERING_WORLD")
  hear(c2, "0.2.0")
  eq(#notices(c2), 0, "a later loading screen, or hearing it again, tells nothing more")
  eq(ns2.db.versionSeen.at, c2.serverTime + math.floor(c2.time), "hearing it again refreshes the time")
  -- Stale: more than three days after it was last heard.
  local c3, ns3 = reload(c2, { later = 3 * 24 * 3600 + 1, keepPrinted = true })
  eq(#notices(c3), 0, "stale: not told")
  eq(ns3.db.versionSeen, nil, "stale: dropped")
  -- Within three days: told.
  c, ns = client()
  hear(c, "0.2.0")
  c2, ns2 = reload(c, { later = 3 * 24 * 3600 - 10, keepPrinted = true })
  eq(#notices(c2), 1, "three days less ten seconds: told")
  -- No longer newer: the installed copy caught up.
  for _, v in ipairs({ "0.2.0", "0.3.0" }) do
    c, ns = client()
    hear(c, "0.2.0")
    c2, ns2 = reload(c, { version = v, keepPrinted = true })
    eq(#notices(c2), 0, "installed " .. v .. ": not told")
    eq(ns2.db.versionSeen, nil, "installed " .. v .. ": dropped")
  end
  -- A newer one kept stays when a less new one is heard; a stale one does not.
  c, ns = client()
  hear(c, "0.3.0")
  hear(c, "0.2.0")
  eq(ns.db.versionSeen.version, "0.3.0", "the newest stays")
  ns.db.versionSeen.at = ns.db.versionSeen.at - 3 * 24 * 3600 - 1
  hear(c, "0.2.0")
  eq(ns.db.versionSeen.version, "0.2.0", "a stale newest is replaced")
end, nil, 1.5)

test("version: a kept version that is damaged, from the future or unreadable is dropped", function()
  local now = 1800000000
  local cases = {
    { "a string", "0.2.0" }, { "no time", { version = "0.2.0" } }, { "a text time", { version = "0.2.0", at = "x" } },
    { "a malformed version", { version = "0.2", at = now } }, { "a version out of bounds", { version = "100.0.0", at = now } },
    { "a numeric version", { version = 2, at = now } }, { "a time ahead of the server", { version = "0.2.0", at = now + 10 } },
    { "an older version", { version = "0.0.9", at = now } }, { "the same version", { version = "0.1.0", at = now } },
    { "a time that is not a number value", { version = "0.2.0", at = 0 / 0 } },
  }
  for _, case in ipairs(cases) do
    local c, ns = client({ saved = { schema = 1, settings = {}, versionSeen = case[2] }, keepPrinted = true })
    eq(#notices(c), 0, case[1] .. ": not told")
    eq(ns.db.versionSeen, nil, case[1] .. ": dropped")
  end
  local c, ns = client({ saved = { schema = 1, settings = {}, versionSeen = { version = "0.2.0", at = now - 10 } },
    keepPrinted = true })
  eq(table.concat(notices(c), " | "), line(ns, "0.2.0"), "a good one is told")
  c, ns = client({ noServerTime = true, saved = { schema = 1, settings = {}, versionSeen = { version = "0.2.0", at = now } } })
  eq(ns.db.versionSeen.version, "0.2.0", "no server clock: left as it is")
  hear(c, "0.3.0")
  eq(ns.db.versionSeen.version, "0.2.0", "no server clock: nothing new kept")
end, nil, 1.5)

test("version: an older version gets one reply after 1 to 5 seconds", function()
  local c, ns = client()
  c.advance(30)
  local base = #c.sent
  hear(c, "0.0.9")
  hear(c, "0.0.8", { sender = "Third Member" })
  hear(c, "0.0.9")
  c.advance(0.95, 0.05)
  eq(#c.sent, base, "nothing within the first second")
  c.advance(4.1, 0.05)
  eq(#c.sent, base + 1, "one reply within five seconds")
  eq(c.sent[#c.sent].text .. " " .. c.sent[#c.sent].chatType, "0.1.0 GUILD", "this version, to the guild")
  c.advance(60)
  eq(#c.sent, base + 1, "one reply for the three messages")
  eq(#notices(c), 0, "no line")
  -- The delay spreads over 1 to 5 seconds.
  local delays = {}
  for seed = 1, 40 do
    local c2 = client({ seed = seed })
    c2.advance(30)
    hear(c2, "0.0.9")
    local t0 = c2.time
    for _ = 1, 120 do
      c2.frame(0.05)
      if #c2.sent > 1 then break end
    end
    eq(#c2.sent, 2, "seed " .. seed .. ": the reply")
    delays[#delays + 1] = c2.time - t0
  end
  table.sort(delays)
  check(delays[1] >= 1 - 1e-9 and delays[#delays] <= 5.05 + 1e-9, "every delay in 1 to 5 s: " .. delays[1] .. " .. " .. delays[#delays])
  check(delays[#delays] - delays[1] > 2, "the delays spread: " .. delays[1] .. " .. " .. delays[#delays])
end, nil, 3)

test("version: a pending reply is cancelled when somebody answers with this version or a newer one", function()
  for _, answer in ipairs({ "0.1.0", "0.2.0", "0.1.1" }) do
    local c, ns = client()
    c.advance(30)
    local base = #c.sent
    hear(c, "0.0.9")
    c.advance(0.5)
    hear(c, answer, { sender = "Third Member" })
    c.advance(30)
    eq(#c.sent, base, answer .. ": no reply")
  end
  local c = client()
  c.advance(30)
  local base = #c.sent
  hear(c, "0.0.9")
  c.advance(0.5)
  hear(c, "0.0.10", { sender = "Third Member" })
  c.advance(30)
  eq(#c.sent, base + 1, "an older answer cancels nothing")
end, nil, 1)

test("version: an older version heard within ten seconds of an answer gets no reply", function()
  for _, answer in ipairs({ "0.1.0", "0.2.0" }) do
    local c = client()
    c.advance(30)
    local base = #c.sent
    hear(c, "0.0.9")
    c.advance(0.5)
    hear(c, answer, { sender = "Third Member" })
    c.advance(9)
    hear(c, "0.0.8", { sender = "Fourth Member" })
    c.advance(30)
    eq(#c.sent, base, answer .. ", then an older version 9 s later: counted as answered, no reply")
    hear(c, "0.0.8", { sender = "Fourth Member" })
    c.advance(10)
    eq(#c.sent, base + 1, answer .. ": an older version heard later than that gets its reply")
  end
  local c = client()
  c.advance(30)
  local base = #c.sent
  hear(c, "0.0.10", { sender = "Third Member" })
  hear(c, "0.0.9")
  c.advance(10)
  eq(#c.sent, base + 1, "an older version heard first counts as no answer")
end, nil, 1)

test("version: one send per ten seconds at most, whatever triggers it", function()
  local c, ns = client()
  local times = {}
  c.onAddonSend = function() times[#times + 1] = c.time end
  c.advance(LOGIN_AT)
  eq(#times, 1, "the login message")
  hear(c, "0.0.9")
  c.advance(30)
  eq(#times, 1, "an older version heard just after the login message: its reply falls in the window and is dropped")
  for i = 1, 40 do
    hear(c, "0.0." .. i)
    c.advance(1)
  end
  c.advance(30)
  check(#times >= 3, "older versions every second for 40 s: answered, " .. (#times - 1) .. " replies")
  for i = 2, #times do
    check(times[i] - times[i - 1] >= 10 - 1e-9, ("sends %d and %d: %.2f s apart"):format(i - 1, i, times[i] - times[i - 1]))
  end
end, nil, 0.5)

test("version: an equal version, the player's own echo and a reply's echo trigger nothing", function()
  local c, ns = client()
  c.advance(30)
  local base = #c.sent
  hear(c, "0.1.0")
  hear(c, "000.001.000")
  for _, me in ipairs({ "Tester Mock", "Tester-Mock", "Tester" }) do
    hear(c, "0.0.9", { sender = me })
    hear(c, "0.9.0", { sender = me })
  end
  c.advance(30)
  eq(#c.sent, base, "nothing sent")
  eq(#notices(c), 0, "no line")
  eq(ns.db.versionSeen, nil, "nothing kept")
  c.playerSurname = nil
  hear(c, "0.0.9", { sender = "Tester Other" })
  c.advance(10)
  eq(#c.sent, base + 1, "another player sharing the first name is no echo")
end, nil, 0.5)

test("version: a malformed, secret, wrong-channel or wrong-prefix message is ignored without error", function()
  -- Each message alone, on a client of its own, as an older and as a
  -- newer version: no reply, no line, nothing kept.
  local cases = {}
  for _, text in ipairs({ "0.0", "0.0.9.1", "0.0.9-dev", "v0.0.9", "1000.0.0", "0.0.9 ", "", "0.0.0000000000009",
    "9.9.9.9", "x", "9.9.9-dev", "9.9.1000", "9.9", 5, {} }) do
    cases[#cases + 1] = { "text " .. tostring(text), PREFIX, text, "GUILD", "Other Member" }
  end
  for _, text in ipairs({ "9.9.9", "0.0.9" }) do
    for _, ch in ipairs({ "PARTY", "RAID", "WHISPER", "OFFICER", "guild", "SAY" }) do
      cases[#cases + 1] = { text .. " on " .. ch, PREFIX, text, ch, "Other Member" }
    end
    for _, prefix in ipairs({ "KeystoneKeepX", "keystonekeep", "Other", "" }) do
      cases[#cases + 1] = { text .. " under " .. prefix, prefix, text, "GUILD", "Other Member" }
    end
    cases[#cases + 1] = { text .. ", a secret channel", PREFIX, text, "SECRET", "Other Member" }
    cases[#cases + 1] = { text .. ", a secret prefix", "SECRET", text, "GUILD", "Other Member" }
    cases[#cases + 1] = { text .. ", no prefix", nil, text, "GUILD", "Other Member" }
    cases[#cases + 1] = { text .. ", no channel", PREFIX, text, nil, "Other Member" }
  end
  cases[#cases + 1] = { "a secret text", PREFIX, "SECRET", "GUILD", "Other Member" }
  cases[#cases + 1] = { "nothing at all" }
  for _, case in ipairs(cases) do
    local c, ns = client()
    local errors = c.recordErrors()
    c.advance(30)
    local function v(x) return x == "SECRET" and c.SECRET or x end
    c.addonMessage(v(case[2]), v(case[3]), v(case[4]), case[5])
    c.advance(30)
    eq(#c.sent, 1, case[1] .. ": only the login message")
    eq(#notices(c), 0, case[1] .. ": no line")
    eq(ns.db.versionSeen, nil, case[1] .. ": nothing kept")
    eq(#errors, 0, case[1] .. ": no error")
  end
  -- A sender that is secret, missing or no string is no echo.
  for _, sender in ipairs({ "SECRET", false, 5 }) do
    local c = client()
    c.advance(30)
    c.addonMessage(PREFIX, "0.0.9", "GUILD", sender == "SECRET" and c.SECRET or sender or nil)
    c.advance(30)
    eq(#c.sent, 2, "a sender " .. tostring(sender) .. ": the reply")
  end
end, nil, 3)

test("version: an error in the notice goes to the client's handler and the caller goes on", function()
  local c, ns = client()
  local errors = c.recordErrors()
  c.advance(LOGIN_AT)
  ns.L.VERSION_NEWER_FMT = {}
  hear(c, "0.2.0")
  eq(#errors, 1, "one error handed on")
  c.advance(30)
  hear(c, "0.0.9")
  c.advance(10)
  eq(#c.sent, 2, "the notice still answers")
end, nil, 0.3)

-- A guild of mock clients on one channel: an addon message reaches every
-- member, the sender's own echo included, latency seconds after it is
-- sent. g.log lists every send, { from, text, at }.
local function guild(latency)
  local g = { members = {}, queue = {}, time = 0, latency = latency or 0, log = {} }
  -- A member logs in with version; with delayMs its reply delay is fixed,
  -- or, a list, taken one per draw with the last kept.
  function g.join(version, delayMs)
    local i = #g.members + 1
    local m = { version = version, name = "Member" .. i .. " Guild" }
    local c, ns = client({ version = version, seed = 17 * i + 5, before = function(c0)
      c0.playerName, c0.playerSurname = "Member" .. i, "Guild"
      c0.onAddonSend = function(prefix, text, chatType)
        g.log[#g.log + 1] = { from = i, text = text, at = g.time }
        for _, to in ipairs(g.members) do
          g.queue[#g.queue + 1] = { at = g.time + g.latency, to = to, prefix = prefix, text = text, chatType = chatType,
            sender = m.name }
        end
      end
    end })
    if type(delayMs) == "table" then
      local list = { unpack(delayMs) }
      c.env.math.random = function()
        local d = list[1]
        if #list > 1 then table.remove(list, 1) end
        return d
      end
    elseif delayMs then
      c.env.math.random = function() return delayMs end
    end
    m.c, m.ns, m.errors = c, ns, c.recordErrors()
    g.members[i] = m
    return m
  end
  local function flush()
    local due, keep = {}, {}
    for _, q in ipairs(g.queue) do
      if q.at <= g.time + 1e-9 then due[#due + 1] = q else keep[#keep + 1] = q end
    end
    g.queue = keep
    for _, q in ipairs(due) do q.to.c.addonMessage(q.prefix, q.text, q.chatType, q.sender) end
  end
  -- Every member's frames, in turn, for seconds; a message due is
  -- delivered after each member's frame.
  function g.run(seconds, step)
    step = step or 0.1
    for _ = 1, math.floor(seconds / step + 0.5) do
      g.time = g.time + step
      for _, m in ipairs(g.members) do
        m.c.frame(step)
        flush()
      end
    end
  end
  -- Whether nothing more can happen: no message in flight, no timer left.
  function g.quiet()
    if #g.queue > 0 then return false end
    for _, m in ipairs(g.members) do
      if #m.c.timers > 0 then return false end
    end
    return true
  end
  -- Problems: a member that sent twice within ten seconds, an error.
  function g.problems()
    local out, last = {}, {}
    for _, e in ipairs(g.log) do
      if last[e.from] and e.at - last[e.from] < 10 - 1e-9 then
        out[#out + 1] = ("member %d sent at %.1f and %.1f"):format(e.from, last[e.from], e.at)
      end
      last[e.from] = e.at
    end
    for i, m in ipairs(g.members) do
      if #m.errors > 0 then out[#out + 1] = ("member %d: %s"):format(i, m.errors[1]) end
    end
    return table.concat(out, "; ")
  end
  return g
end

local function keyOf(ns, v) return ns.VersionCheck.key(ns.VersionCheck.fromToc(v)) end

-- The members already online whose version is newer than v: how many, and
-- how many distinct versions they run.
local function newer(g, v)
  local ns = g.members[1].ns
  local n, distinct, seen = 0, 0, {}
  for _, m in ipairs(g.members) do
    if keyOf(ns, m.version) > keyOf(ns, v) then
      n = n + 1
      if not seen[m.version] then seen[m.version], distinct = true, distinct + 1 end
    end
  end
  return n, distinct
end

-- Logs in a member of version v into g once the others are quiet; returns
-- how many messages the login set off, the newcomer included.
local function login(g, v, delayMs)
  local before = #g.log
  local m = g.join(v, delayMs)
  g.run(60)
  check(g.quiet(), v .. ": quiet a minute after the login")
  return #g.log - before, m
end

local MIXED = { "0.1.0", "0.1.0", "0.2.0", "0.2.0", "0.3.0", "0.1.5", "0.2.0", "0.1.0" }

test("version: a guild of mixed versions, delivery at once: a login sets off at most 1 + the newer versions online", function()
  for _, v in ipairs({ "0.0.9", "0.1.0", "0.1.2", "0.2.0", "0.2.5", "0.3.0", "0.4.0" }) do
    local g = guild(0)
    for _, mv in ipairs(MIXED) do g.join(mv) end
    g.run(30)
    check(g.quiet(), v .. ": the guild settles")
    eq(#g.log, #MIXED, v .. ": eight members logging in together: one message each, the replies fall in the window")
    local _, distinct = newer(g, v)
    local sent, m = login(g, v)
    check(sent <= 1 + distinct, ("%s: %d messages, bound 1 + %d"):format(v, sent, distinct))
    check(sent >= 1, v .. ": the login message")
    if distinct > 0 then
      eq(#notices(m.c), 1, v .. ": the newcomer is told a newer version")
      check(sent >= 2, v .. ": somebody newer answered")
    else
      eq(#notices(m.c), 0, v .. ": the newcomer runs the newest: no line")
    end
    eq(g.problems(), "", v .. ": no member sent twice in ten seconds, no error")
  end
end, nil, 8)

-- The bound for any latency: every send falls within distinct * (5 +
-- latency) seconds of the login, one link of a chain at a time, and each
-- newer member sends once per ten seconds at most.
local function anyLatencyBound(n, distinct, latency)
  return 1 + n * (1 + math.floor(distinct * (5 + latency) / 10))
end

test("version: crossing replies, every member drawing the same delay: each newer member sends once", function()
  for _, v in ipairs({ "0.0.9", "0.1.0", "0.2.0", "0.3.0" }) do
    for _, latency in ipairs({ 0.3, 1 }) do
      local g = guild(latency)
      for _, mv in ipairs(MIXED) do g.join(mv, 3000) end
      g.run(30)
      local n, distinct = newer(g, v)
      local before = #g.log
      local sent = login(g, v, 3000)
      check(sent <= 1 + n, ("%s, %.1f s: %d messages, one per newer member: 1 + %d"):format(v, latency, sent, n))
      check(sent <= anyLatencyBound(n, distinct, latency), v .. ": within the bound for any latency")
      local by = {}
      for i = before + 1, #g.log do
        local from = g.log[i].from
        by[from] = (by[from] or 0) + 1
        check(by[from] == 1, ("%s, %.1f s: member %d sent twice"):format(v, latency, from))
      end
      eq(g.problems(), "", v .. ": no member sent twice in ten seconds, no error")
    end
  end
end, nil, 8)

test("version: the bound 1 + the newer versions is reached when the least new answer first, and no further", function()
  local g = guild(0)
  for i, mv in ipairs({ "0.1.0", "0.2.0", "0.3.0", "0.4.0" }) do g.join(mv, 1000 * i) end
  g.run(30)
  local sent = login(g, "0.0.1")
  eq(sent, 5, "the login and one answer per newer version, each least new first")
  local order = {}
  for i = #g.log - 3, #g.log do order[#order + 1] = g.log[i].text end
  eq(table.concat(order, " "), "0.1.0 0.2.0 0.3.0 0.4.0", "each answer newer than the last")
  g = guild(0)
  for i, mv in ipairs({ "0.1.0", "0.2.0", "0.3.0", "0.4.0" }) do g.join(mv, 5000 - 1000 * i) end
  g.run(30)
  eq(login(g, "0.0.1"), 2, "the newest answers first: the others' replies are cancelled")
  eq(g.problems(), "", "no member sent twice in ten seconds, no error")
end, nil, 3)

test("version: a reply cancelled by an answer is not set off again by a crossing reply", function()
  -- Z (0.3.0) answers first; X (0.1.0) answers before Z's message reaches
  -- it; Z's message cancels Y's (0.2.0) reply, and X's, heard just after,
  -- counts as answered: Y never sends, so nothing sets Z off again.
  local g = guild(0.3)
  g.join("0.1.0", { 1200 })
  g.join("0.2.0", { 5000, 5000 })
  g.join("0.3.0", { 1000, 1000, 5000 })
  g.run(30)
  local before = #g.log
  local sent = login(g, "0.0.1", 3000)
  local got = {}
  for i = before + 1, #g.log do got[#got + 1] = g.log[i].from .. ":" .. g.log[i].text end
  eq(table.concat(got, " "), "4:0.0.1 3:0.3.0 1:0.1.0", "the login, Z, X; Y stays quiet")
  eq(sent, 3, "three messages: at most one per newer member")
  eq(g.problems(), "", "no member sent twice in ten seconds, no error")
end, nil, 1)

test("version: replies answering replies, newest first in waves: each newer member sends once at most", function()
  -- Every other version answers at once, newest first, 20 ms apart; the
  -- rest wait the longest delay; every later draw waits the longest delay
  -- that clears the member's throttle, newest first. A reply answered by
  -- a reply would make the count grow with the square of the members.
  for _, n in ipairs({ 6, 10 }) do
    local g = guild(0.2)
    for i = 1, n do g.join(string.format("0.%d.0", 10 + n - i)) end
    g.run(30)
    for i, m in ipairs(g.members) do
      local draws = 0
      m.c.env.math.random = function(a, b)
        draws = draws + 1
        if draws == 1 then return i % 2 == 1 and a + 20 * i or b end
        local last
        for _, e in ipairs(g.log) do
          if e.from == i then last = e.at end
        end
        local d = b - 20 * (n + 1 - i)
        return (not last or g.time + d / 1000 - last >= 10) and d or a + 20 * i
      end
    end
    local before = #g.log
    local x = g.join("0.0.1", 3000)
    g.run(120, 0.01)
    check(g.quiet(), n .. " members: quiet two minutes after the login")
    local sent = #g.log - before
    check(sent <= 1 + n, ("%d members: %d messages, at most 1 + %d"):format(n, sent, n))
    local by = {}
    for i = before + 1, #g.log do
      local from = g.log[i].from
      by[from] = (by[from] or 0) + 1
      check(by[from] == 1, ("%d members: member %d sent twice"):format(n, from))
    end
    eq(#notices(x.c), 1, n .. " members: the newcomer is told a newer version")
    eq(g.problems(), "", n .. " members: no member sent twice in ten seconds, no error")
  end
end, nil, 6)

test("version: twenty members of random versions and delays settle with no storm", function()
  local versions = { "0.1.0", "0.1.1", "0.2.0", "0.3.0", "1.0.0" }
  for round = 1, 3 do
    local state = round * 7919
    local function pick(n)
      state = (state * 1103515245 + 12345) % 2147483648
      return 1 + state % n
    end
    local g = guild(0.2 * (round - 1))
    for _ = 1, 19 do g.join(versions[pick(#versions)]) end
    g.run(30)
    check(#g.log <= 19, "round " .. round .. ": nineteen members logging in together: " .. #g.log)
    for _, v in ipairs({ versions[pick(#versions)], "0.0.1" }) do
      local n, distinct = newer(g, v)
      local sent = login(g, v)
      local bound = round == 1 and 1 + distinct or 1 + n
      check(sent <= bound, ("round %d, %s: %d messages, bound %d"):format(round, v, sent, bound))
      check(sent <= anyLatencyBound(n, distinct, g.latency), ("round %d, %s: within the bound for any latency"):format(round, v))
      g.run(30)
    end
    eq(g.problems(), "", "round " .. round .. ": no member sent twice in ten seconds, no error")
  end
end, nil, 10)

-- The version notice's setting and the brag's mute setting.
local function settingOf(c, ns)
  return c.panel.settings[ns.VersionCheck.VARIABLE], c.panel.settings[ns.Brag.MUTE_VARIABLE]
end

test("version: its checkbox, last in the addon's settings, is on by default and drives the saved field", function()
  local c, ns = client()
  local L = ns.L
  local setting, mute = settingOf(c, ns)
  check(setting, "the setting registered")
  eq(setting.varType .. " " .. setting.label .. " " .. tostring(setting.default), "boolean " .. L.SETTING_VERSION .. " true",
    "a boolean, on by default")
  local box = c.panel.controls[#c.panel.controls]
  eq(box.kind, "checkbox", "a checkbox")
  check(box.setting == setting, "the last control")
  eq(box.tooltip, L.SETTING_VERSION_TIP, "its tooltip")
  check(box.parent == nil, "no parent initializer")
  eq(ns.db.settings.versionNotice, true, "on at install")
  eq(setting:GetValue(), true, "the checkbox reads checked")
  setting:SetValue(false)
  eq(ns.db.settings.versionNotice, false, "unchecking turns it off")
  eq(setting:GetValue(), false, "the checkbox reads unchecked")
  eq(ns.db.settings.bragMuted, false, "the brag's mute untouched")
  setting:SetValue(true)
  eq(ns.db.settings.versionNotice, true, "checking turns it on")
  mute:SetValue(true)
  eq(ns.db.settings.versionNotice, true, "muting the brag leaves it on")
  c.advance(LOGIN_AT)
  eq(#addonSends(c), 1, "the brag muted: the version message still goes")
  eq(#c.sent, 1, "and nothing else")
  setting:SetValue(false)
  c.fire("PLAYER_LOGOUT")
  eq(c.env.KeystoneKeepDB.settings.versionNotice, false, "saved off")
  local c2, ns2 = client({ saved = c.env.KeystoneKeepDB })
  eq(settingOf(c2, ns2):GetValue(), false, "off after a reload")
  c2, ns2 = client({ saved = { schema = 1, settings = { class = "MAGE" } } })
  eq(ns2.db.settings.versionNotice, true, "a profile from before the feature: on")
  for _, v in ipairs({ "yes", 0, {}, "true" }) do
    c2, ns2 = client({ saved = { schema = 1, settings = { versionNotice = v } } })
    eq(ns2.db.settings.versionNotice, false, "a saved " .. type(v) .. " reads as off")
    c2.advance(30)
    eq(#c2.sent, 0, "a saved " .. type(v) .. ": nothing sent")
  end
  for _, which in ipairs({ "this category", "every category" }) do
    setting:SetValue(false)
    c.settingsDefaults(which == "this category" and ns.Brag.panel or nil)
    eq(ns.db.settings.versionNotice, true, which .. ": Defaults turns it on, its default")
  end
end, nil, 1)

test("version: saved data that did not load keeps the notice off for the session, and saved off", function()
  local LOGIN = { { "ADDON_LOADED", ADDON }, { "PLAYER_LOGIN" }, { "PLAYER_ENTERING_WORLD" } }
  local before = { { "SAVED_VARIABLES_TOO_LARGE", ADDON } }
  for _, e in ipairs(LOGIN) do before[#before + 1] = e end
  local after = {}
  for _, e in ipairs(LOGIN) do after[#after + 1] = e end
  after[#after + 1] = { "SAVED_VARIABLES_TOO_LARGE", ADDON }
  local cases = {
    { "a save that is no table", { saved = 5 } },
    { "settings that are no table", { saved = { schema = 1, settings = "x", versionSeen = { version = "0.2.0", at = 1 } } } },
    { "too large, before ADDON_LOADED", { events = before } },
    { "too large, after login", { events = after } },
  }
  for _, case in ipairs(cases) do
    local what = case[1]
    local c, ns = client(case[2])
    local setting = settingOf(c, ns)
    eq(ns.db.settings.versionNotice, false, what .. ": the fresh data holds it off")
    eq(setting:GetValue(), false, what .. ": the checkbox reads unchecked")
    setting:SetValue(true)
    eq(ns.VersionCheck.setOn(true), false, what .. ": turning it on is refused")
    c.settingsDefaults()
    eq(ns.db.settings.versionNotice, false, what .. ": still off, Defaults included")
    c.advance(30)
    hear(c, "0.0.1")
    hear(c, "9.9.9")
    c.advance(30)
    eq(#c.sent, 0, what .. ": nothing sent")
    eq(#notices(c), 0, what .. ": no line")
    c.fire("PLAYER_LOGOUT")
    local c2, ns2 = client({ saved = c.env.KeystoneKeepDB })
    eq(ns2.db.settings.versionNotice, false, what .. ": off in the next session")
    c2.advance(30)
    eq(#c2.sent, 0, what .. ": nothing sent in the next session")
    settingOf(c2, ns2):SetValue(true)
    eq(ns2.db.settings.versionNotice, true, what .. ": the player can turn it on then")
  end
  local c, ns = client({ saved = { schema = 99, settings = { versionNotice = true } } })
  check(ns.state.dbNewer, "data from a newer version")
  eq(ns.VersionCheck.isOn(), false, "a newer version: off for the session")
  eq(settingOf(c, ns):GetValue(), false, "a newer version: the checkbox reads unchecked")
  c.advance(30)
  hear(c, "0.0.1")
  hear(c, "9.9.9")
  c.advance(30)
  eq(#c.sent .. " " .. #notices(c), "0 0", "a newer version: nothing sent, no line")
  eq(ns.db.versionSeen, nil, "a newer version: nothing kept")
  c.fire("PLAYER_LOGOUT")
  eq(c.env.KeystoneKeepDB.settings.versionNotice, true, "a newer version's data is left as it is")
end, nil, 2)

test("version: off, no code path sends an addon message or tells a version", function()
  local c, ns = client({ saved = { schema = 1, settings = { versionNotice = false } } })
  local V = ns.VersionCheck
  local setting, mute = settingOf(c, ns)
  local function none(what)
    eq(#addonSends(c), 0, what .. ": addon messages sent")
    eq(#notices(c), 0, what .. ": version lines printed")
    eq(ns.db.settings.versionNotice, false, what .. ": still off")
    eq(ns.db.versionSeen, nil, what .. ": nothing kept")
  end
  eq(setting:GetValue(), false, "the checkbox reads unchecked")
  c.advance(30)
  none("the login")
  for _, ch in ipairs({ "GUILD", "PARTY", "RAID", "WHISPER" }) do
    for _, v in ipairs({ "0.0.1", "0.1.0", "9.9.9", "x", "0.0.1-dev" }) do
      hear(c, v, { channel = ch })
      c.advance(10)
      none(ch .. " " .. v)
    end
  end
  c.fire("PLAYER_ENTERING_WORLD")
  c.fire("ADDON_LOADED", ADDON)
  c.fire("PLAYER_ENTERING_WORLD")
  c.advance(30)
  none("loading screens and ADDON_LOADED again")
  local events = {}
  for e in pairs(c.EVENTS) do events[#events + 1] = e end
  table.sort(events)
  local args = { ADDON_LOADED = ADDON, ADDON_ACTION_FORBIDDEN = ADDON, ADDON_ACTION_BLOCKED = ADDON,
    SAVED_VARIABLES_TOO_LARGE = "OtherAddon", CHAT_MSG_ADDON = PREFIX }
  for _, e in ipairs(events) do
    c.fire(e, args[e], "0.0.1", "GUILD", "Other Member")
    c.advance(10)
    none("the event " .. e)
  end
  for _, cmd in ipairs({ "", "", "new", "reset", "perf", "state", "settings", "mute", "unmute", "class mage", "junk" }) do
    c.slash("/kk " .. cmd)
    c.advance(10)
    none("/kk " .. cmd)
  end
  mute:SetValue(true)
  mute:SetValue(false)
  c.panel.settings[ns.Brag.CHANNEL_VARIABLE]:SetValue("SAY")
  c.advance(10)
  none("the brag's settings")
  local calls = {
    parse = { { "1.2.3" } }, key = { { "1.2.3" } }, fromToc = { { "0.1.0-dev" } }, enabled = { {} }, own = { {} },
    isOn = { {} }, setOn = { { false }, { "yes" }, { 1 } }, init = { {} }, onEnteringWorld = { {} },
    onAddonMessage = { { PREFIX, "0.0.1", "GUILD", "Other Member" }, { PREFIX, "9.9.9", "GUILD", "Other Member" },
      { PREFIX, "0.1.0", "GUILD", "Other Member" } },
  }
  local names = {}
  for name, v in pairs(V) do
    if type(v) == "function" then names[#names + 1] = name end
  end
  table.sort(names)
  for _, name in ipairs(names) do
    check(calls[name], "VersionCheck." .. name .. " has its plausible arguments here")
    for _, a in ipairs(calls[name]) do
      V[name](unpack(a, 1, 4))
      c.advance(10)
      none("VersionCheck." .. name)
    end
  end
  eq(ns.Api.sendAddonVersion("0.1.0"), false, "the compatibility layer refuses")
  none("Api.sendAddonVersion")
  c.fire("PLAYER_LOGOUT")
  local c2, ns2 = client({ saved = c.env.KeystoneKeepDB })
  c, ns = c2, ns2
  c.advance(30)
  hear(c, "0.0.1")
  hear(c, "9.9.9")
  c.advance(30)
  none("the next session")
  -- Not vacuous: on, the same client sends and answers.
  settingOf(c, ns):SetValue(true)
  hear(c, "0.0.1")
  c.advance(10)
  eq(#addonSends(c), 1, "turned on: an older version gets its reply")
end, nil, 2)

test("version: turned off while the login message or a reply waits, nothing is sent", function()
  local c, ns = client()
  c.advance(2)
  settingOf(c, ns):SetValue(false)
  c.advance(30)
  eq(#c.sent, 0, "off before the login delay ends: no login message")
  c, ns = client()
  c.advance(30)
  hear(c, "0.0.9")
  c.advance(0.5)
  settingOf(c, ns):SetValue(false)
  c.advance(10)
  eq(#c.sent, 1, "off while a reply waits: only the login message")
  settingOf(c, ns):SetValue(true)
  c.advance(10)
  eq(#c.sent, 1, "on again: the cancelled reply stays cancelled")
end, nil, 0.3)
