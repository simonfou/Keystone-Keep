-- The version notice: its compatibility calls (the addon message prefix,
-- the one addon message send, the timer, the server clock, the player's
-- name), on mock clients that count every send (c.sent).

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- A logged-in client, Forever unless opts.classic, with the game's
-- settings panel unless opts.settings is false, in a guild unless
-- opts.noGuild. opts.version is the TOC's Version field ("0.1.0-dev" by
-- default), opts.saved the saved data, opts.noTimer and opts.noServerTime
-- drop those APIs; opts.before(c) runs before the addon loads.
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
  c.takePrinted()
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
