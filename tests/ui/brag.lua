-- The brag: the addon's one chat send, its settings and its mute, on mock
-- clients that count every chat line any entry point sends (c.sent).

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- A logged-in client, Forever unless opts.classic, with the game's
-- settings panel unless opts.settings is false, in a guild and a group.
-- With opts.events, the addon is loaded and those events are fired in
-- order instead of the login's own.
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
  c.takePrinted()
  return c, ns
end

local ADDON = T.Loader.ADDON
local LOGIN = { { "ADDON_LOADED", ADDON }, { "PLAYER_LOGIN" }, { "PLAYER_ENTERING_WORLD" } }

-- The brag's local lines among the messages printed since the last call.
local function lines(c)
  return table.concat(c.takePrinted(), " | ")
end

-- Every Lua file under KeystoneKeep/, and the TOC, as { rel, text }.
local function addonSources()
  local p = io.popen("cd '" .. T.root:gsub("'", "'\\''") .. "/KeystoneKeep' && find . -type f \\( -name '*.lua' -o -name '*.toc' \\) | sort")
  local out = {}
  for rel in p:read("*a"):gmatch("[^\n]+") do
    rel = rel:gsub("^%./", "")
    out[#out + 1] = { rel = rel, text = T.readFile(T.root .. "/KeystoneKeep/" .. rel) }
  end
  p:close()
  return out
end

local function count(text, plain)
  local n, pos = 0, 1
  while true do
    local s, e = text:find(plain, pos, true)
    if not s then return n end
    n, pos = n + 1, e + 1
  end
end

-- Names that would put a line in chat, or run one, by another way than
-- the one send.
local FORBIDDEN = { "SendAddonMessage", "C_Club", "BNSendWhisper", "SendGameData", "ChatEdit_", "ChatFrame_OpenChat",
  "RunMacro", "DoEmote", "PerformEmote" }

test("brag: the chat send is named in one place only, and the mute is its first test", function()
  local sources = addonSources()
  check(#sources > 40, "the addon's files: " .. #sources)
  local where = {}
  for _, f in ipairs(sources) do
    for _ = 1, count(f.text, "SendChatMessage") do where[#where + 1] = f.rel end
    for _, name in ipairs(FORBIDDEN) do
      eq(count(f.text, name), 0, f.rel .. " names " .. name)
    end
    if f.rel ~= "Compat/Api.lua" then
      eq(count(f.text, "InChatMessagingLockdown"), 0, f.rel .. " names the chat lockdown")
    end
  end
  eq(table.concat(where, " "), "Compat/Api.lua", "the files naming the chat send, once each time")
  local api = T.readFile(T.root .. "/KeystoneKeep/Compat/Api.lua")
  eq(count(api, '"C_ChatInfo.SendChatMessage"'), 1, "the one name is C_ChatInfo's send, looked up by path")
  eq(count(api, "InChatMessagingLockdown"), 1, "the chat lockdown, named once")
  local body = api:match("\nfunction Api%.sendChat%(text, chatType%)\n(.-)\nend\n")
  check(body, "Api.sendChat(text, chatType) is defined")
  local cond = body:match("^%s*if%s+(.-)%s+then%s+return false%s+end")
  check(cond, "the body opens with a test that returns false: " .. body:sub(1, 120))
  check(cond:find("ns.db.settings.bragMuted ~= false", 1, true), "that first test reads bragMuted ~= false: " .. cond)
  check(cond:find('type(ns.db) ~= "table"', 1, true) and cond:find('type(ns.db.settings) ~= "table"', 1, true),
    "no saved data or no settings table fails that first test: " .. cond)
  check(cond:find("ns.state.savedUnread ~= false", 1, true) and cond:find("ns.state.dbNewer", 1, true),
    "saved data that did not load fails that first test: " .. cond)
  check(not cond:gsub("type%(", ""):find("%("), "that first test calls no function but type: " .. cond)
end)

test("brag: the compatibility layer's send takes a good line once each and refuses every bad case", function()
  local c, ns = client()
  local Api, settings = ns.Api, ns.db.settings
  settings.bragMuted = false
  local long = string.rep("a", 255)
  check(Api.sendChat(long, "GUILD"), "a 255-byte line to GUILD")
  check(Api.sendChat("party line", "PARTY"), "PARTY")
  check(Api.sendChat("say line", "SAY"), "SAY")
  eq(#c.sent, 3, "three good lines, three sends")
  eq(c.sent[1].api .. " " .. c.sent[1].chatType, "C_ChatInfo.SendChatMessage GUILD", "the first send")
  eq(c.sent[1].text, long, "its text")
  local function none(what, fn)
    local before = #c.sent
    eq(fn(), false, what .. ": refused")
    eq(#c.sent, before, what .. ": nothing sent")
  end
  for _, v in ipairs({ true, "no", 0 }) do
    settings.bragMuted = v
    none("bragMuted " .. tostring(v), function() return Api.sendChat("line", "GUILD") end)
  end
  settings.bragMuted = nil
  none("bragMuted nil", function() return Api.sendChat("line", "GUILD") end)
  settings.bragMuted = false
  ns.db.settings = nil
  none("no settings table", function() return Api.sendChat("line", "GUILD") end)
  ns.db.settings = settings
  local db = ns.db
  ns.db = nil
  none("no saved data", function() return Api.sendChat("line", "GUILD") end)
  ns.db = db
  for _, chatType in ipairs({ "RAID", "WHISPER", "YELL", "guild", "CHANNEL" }) do
    none("chat type " .. chatType, function() return Api.sendChat("line", chatType) end)
  end
  none("no chat type", function() return Api.sendChat("line") end)
  for what, text in pairs({ empty = "", long = long .. "a", pipe = "a|cffff0000b", newline = "a\nb", ["return"] = "a\rb" }) do
    none("text " .. what, function() return Api.sendChat(text, "SAY") end)
  end
  none("no text", function() return Api.sendChat(nil, "SAY") end)
  none("a number", function() return Api.sendChat(5, "SAY") end)
  local send = c.env.C_ChatInfo.SendChatMessage
  c.env.C_ChatInfo.SendChatMessage = nil
  none("no send API", function() return Api.sendChat("line", "SAY") end)
  c.env.C_ChatInfo.SendChatMessage = send
  ns.Client.key = "classic_era"
  none("another client", function() return Api.sendChat("line", "SAY") end)
  ns.Client.key = "forever"
  eq(#c.sent, 3, "still three sends")
  c.chatRefuse = true
  eq(Api.sendChat("line", "SAY"), false, "a send that raises returns false")
  eq(#c.sent, 4, "it was tried once")
end)

-- A settings definition with one checkbox and one dropdown.
local function definition(state)
  return {
    name = "Test",
    check = { variable = "TEST_CHECK", label = "Check", tooltip = "tip", default = true,
      get = function() return state.check end, set = function(v) state.check = v end },
    choice = { variable = "TEST_CHOICE", label = "Choice", tooltip = "tip", default = "A",
      get = function() return state.choice end, set = function(v) state.choice = v end,
      options = { { value = "A", label = "a" }, { value = "B", label = "b" } } },
  }
end

test("brag: the compatibility layer registers a settings category on Forever", function()
  local c, ns = client()
  local before = #c.panel.categories
  local state = { check = false, choice = "B" }
  local id = ns.Api.registerSettings(definition(state))
  eq(#c.panel.categories, before + 1, "one category more")
  local cat = c.panel.categories[#c.panel.categories]
  eq(id, cat.id, "its id")
  check(cat.registered, "registered as an AddOn category")
  local s = c.panel.settings.TEST_CHECK
  eq(s.varType .. " " .. tostring(s.default), "boolean true", "the checkbox's setting")
  eq(c.panel.settings.TEST_CHOICE.varType, "string", "the dropdown's setting")
  local options = c.panel.controls[#c.panel.controls].options()
  eq(#options .. " " .. options[1].value .. options[2].value, "2 AB", "the dropdown's options")
  for _, ctl in ipairs(c.panel.controls) do
    check(ctl.parent == nil and ctl.predicate == nil, ctl.kind .. ": no parent initializer")
  end
  check(ns.Api.openSettings(id), "it opens")
  eq(c.panel.opened[#c.panel.opened], id, "at its id")
  eq(#c.sent, 0, "nothing sent")
end)

test("brag: on Classic Era the compatibility layer registers no settings and sends nothing", function()
  local c, ns = client({ classic = true })
  eq(ns.Client.key, "classic_era", "the client is Classic Era")
  ns.db.settings.bragMuted = false
  local before = #c.panel.categories
  eq(ns.Api.registerSettings(definition({ check = false, choice = "A" })), nil, "no category id")
  eq(#c.panel.categories, before, "no category registered")
  eq(ns.Api.openSettings(1), false, "nothing opens")
  for _, chatType in ipairs({ "GUILD", "PARTY", "SAY" }) do
    eq(ns.Api.sendChat("line", chatType), false, chatType .. ": refused")
  end
  eq(#c.sent, 0, "nothing sent")
  eq(#c.panel.opened, 0, "nothing opened")
end)

-- The checkbox's and the dropdown's settings.
local function controls(c, ns)
  return c.panel.settings[ns.Brag.MUTE_VARIABLE], c.panel.settings[ns.Brag.CHANNEL_VARIABLE]
end

test("brag: on at install, and for a profile made before the feature", function()
  local c, ns = client()
  eq(tostring(ns.db.settings.bragMuted) .. " " .. ns.db.settings.bragChannel, "false GUILD", "a new install")
  local mute, channel = controls(c, ns)
  eq(mute:GetValue(), false, "the checkbox reads unchecked")
  eq(channel:GetValue(), "GUILD", "the dropdown reads Guild")
  check(not ns.Brag.muted(), "the brag is on")
  c, ns = client({ saved = { schema = 1, settings = { class = "MAGE", levels = { MAGE = 1 } } } })
  eq(tostring(ns.db.settings.bragMuted) .. " " .. ns.db.settings.bragChannel, "false GUILD", "a profile from before")
  eq(ns.db.settings.class, "MAGE", "its class kept")
  for _, v in ipairs({ "yes", 0, {}, "false" }) do
    c, ns = client({ saved = { schema = 1, settings = { bragMuted = v, bragChannel = "RAID" } } })
    eq(ns.db.settings.bragMuted, true, "a saved mute of " .. type(v) .. " " .. tostring(v) .. " reads as muted")
    eq(ns.db.settings.bragChannel, "GUILD", "a saved channel RAID reads as Guild")
    check(ns.Brag.muted(), "muted")
  end
  c, ns = client({ saved = { schema = 1, settings = { bragMuted = false, bragChannel = "SAY" } } })
  eq(tostring(ns.db.settings.bragMuted) .. " " .. ns.db.settings.bragChannel, "false SAY", "saved values kept")
  eq(#c.sent, 0, "nothing sent")
end, nil, 0.8)

test("brag: the settings panel's controls drive the saved fields", function()
  local c, ns = client()
  local L, Brag = ns.L, ns.Brag
  eq(#c.panel.categories, 1, "one category")
  local cat = c.panel.categories[1]
  eq(cat.name, L.TITLE, "named after the addon")
  check(cat.registered, "registered as an AddOn category")
  eq(Brag.panel, cat.id, "the brag knows its id")
  local mute, channel = controls(c, ns)
  eq(mute.varType .. " " .. mute.label .. " " .. tostring(mute.default), "boolean " .. L.SETTING_MUTE .. " true",
    "the checkbox's setting, muted by default")
  eq(channel.varType .. " " .. channel.label .. " " .. channel.default, "string " .. L.SETTING_CHANNEL .. " GUILD",
    "the dropdown's setting")
  eq(#c.panel.controls, 2, "two controls")
  local box, drop = c.panel.controls[1], c.panel.controls[2]
  eq(box.kind .. " " .. drop.kind, "checkbox dropdown", "a checkbox, then a dropdown")
  check(box.setting == mute and drop.setting == channel, "each on its setting")
  eq(box.tooltip .. "|" .. drop.tooltip, L.SETTING_MUTE_TIP .. "|" .. L.SETTING_CHANNEL_TIP, "the tooltips")
  local options, got = drop.options(), {}
  for _, o in ipairs(options) do got[#got + 1] = o.value .. "=" .. o.label end
  eq(table.concat(got, " "), "GUILD=" .. L.BRAG_GUILD .. " PARTY=" .. L.BRAG_PARTY .. " SAY=" .. L.BRAG_SAY,
    "the options, in order")
  check(box.parent == nil and drop.parent == nil, "no parent initializer")
  mute:SetValue(true)
  eq(ns.db.settings.bragMuted, true, "checking mutes")
  eq(mute:GetValue(), true, "the checkbox reads checked")
  mute:SetValue(false)
  eq(ns.db.settings.bragMuted, false, "unchecking unmutes")
  for _, ch in ipairs({ "SAY", "PARTY", "GUILD" }) do
    channel:SetValue(ch)
    eq(ns.db.settings.bragChannel, ch, "the dropdown sets " .. ch)
  end
  channel:SetValue("RAID")
  eq(ns.db.settings.bragChannel, "GUILD", "RAID is refused")
  check(not pcall(channel.SetValue, channel, 5), "a number is refused by the panel")
  c.slash("/kk mute")
  eq(ns.db.settings.bragMuted, true, "/kk mute")
  eq(mute:GetValue(), true, "the checkbox follows")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. L.MUTED_ON, "/kk mute says so")
  c.slash("/kk unmute")
  eq(ns.db.settings.bragMuted, false, "/kk unmute")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. L.MUTED_OFF_FMT:format(L.BRAG_GUILD), "/kk unmute names the channel")
  c.slash("/kk settings")
  eq(table.concat(c.panel.opened, " "), tostring(cat.id), "/kk settings opens the category")
  eq(lines(c), "", "silently")
  c.inCombat = true
  c.slash("/kk settings")
  eq(#c.panel.opened, 1, "nothing opens in combat")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. L.SETTINGS_IN_COMBAT, "in combat")
  c.inCombat = false
  c.settingsOpenFails = true
  c.slash("/kk settings")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. L.SETTINGS_OPEN_FAILED, "a panel that does not open")
  for _, cmd in ipairs({ "/kk settings", "/kk mute", "/kk unmute" }) do
    check(L.SLASH_USAGE:find(cmd, 1, true), "the usage line lists " .. cmd)
  end
  eq(#c.sent, 0, "nothing sent")
end, nil, 0.4)

test("brag: the panel's Defaults button never unmutes", function()
  local c, ns = client()
  local id = ns.Brag.panel
  local mute, channel = controls(c, ns)
  c.slash("/kk mute")
  channel:SetValue("SAY")
  for _, which in ipairs({ "this category", "every category" }) do
    eq(c.settingsDefaults(which == "this category" and id or nil), 2, which .. ": two settings reset")
    eq(ns.db.settings.bragMuted, true, which .. ": still muted")
    eq(mute:GetValue(), true, which .. ": the checkbox still checked")
    eq(ns.db.settings.bragChannel, "GUILD", which .. ": the channel back to Guild")
    channel:SetValue("SAY")
  end
  for _, which in ipairs({ "this category", "every category" }) do
    c.slash("/kk unmute")
    check(not ns.Brag.muted(), which .. ": unmuted before the reset")
    c.settingsDefaults(which == "this category" and id or nil)
    eq(ns.db.settings.bragMuted, true, which .. ": an unmuted brag is muted by a reset")
    check(ns.Brag.muted(), which .. ": muted")
    eq(ns.Api.sendChat("line", "GUILD"), false, which .. ": the send refuses")
  end
  eq(#c.sent, 0, "nothing sent")
end, nil, 0.4)

test("brag: saved data that did not load keeps the brag muted for the session", function()
  local function shut(c, ns, what)
    check(ns.Brag.muted(), what .. ": muted")
    for _, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
      eq(ns.Api.sendChat("line", ch), false, what .. ": the send refuses " .. ch)
    end
    eq(#c.sent, 0, what .. ": nothing sent")
  end
  local before = { { "SAVED_VARIABLES_TOO_LARGE", ADDON } }
  for _, e in ipairs(LOGIN) do before[#before + 1] = e end
  local after = {}
  for _, e in ipairs(LOGIN) do after[#after + 1] = e end
  after[#after + 1] = { "SAVED_VARIABLES_TOO_LARGE", ADDON }
  for what, events in pairs({ ["too large, before ADDON_LOADED"] = before, ["too large, after login"] = after }) do
    local c, ns = client({ events = events })
    eq(ns.db.settings.bragMuted, false, what .. ": the fresh data reads unmuted")
    shut(c, ns, what)
    c.slash("/kk unmute")
    eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.BRAG_SAVED_UNREAD, what .. ": /kk unmute says why not")
    local mute = controls(c, ns)
    eq(mute:GetValue(), true, what .. ": the checkbox reads checked")
    mute:SetValue(false)
    shut(c, ns, what .. ", unchecked")
    c.fire("ADDON_LOADED", ADDON)
    shut(c, ns, what .. ", ADDON_LOADED again")
    eq(#c.panel.categories, 1, what .. ": one category")
  end
  local c, ns = client({ events = { { "SAVED_VARIABLES_TOO_LARGE", "OtherAddon" }, unpack(LOGIN) } })
  check(not ns.Brag.muted(), "another addon's data too large: on")
  c, ns = client({ saved = { schema = ns.SCHEMA + 1, settings = { bragMuted = false } } })
  check(ns.state.dbNewer, "data from a newer version")
  shut(c, ns, "a newer version")
  c.slash("/kk unmute")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.BRAG_SAVED_UNREAD, "a newer version: /kk unmute says why not")
  c.slash("/kk mute")
  eq(ns.db.settings.bragMuted, true, "muting is taken")
  for _, case in ipairs({ { "a save that is no table", 5 }, { "settings that are no table", { schema = 1, settings = "x" } } }) do
    c, ns = client({ saved = case[2] })
    eq(ns.db.settings.bragMuted, false, case[1] .. ": the fresh settings read unmuted")
    shut(c, ns, case[1])
  end
end, nil, 1.2)

test("brag: on Classic Era there is no settings category and the slash commands change nothing", function()
  local c, ns = client({ classic = true })
  eq(#c.panel.categories, 0, "no category")
  eq(ns.Brag.panel, nil, "no panel id")
  check(ns.Brag.muted(), "muted")
  for _, cmd in ipairs({ "/kk unmute", "/kk mute", "/kk settings" }) do
    c.slash(cmd)
    eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.BRAG_FOREVER_ONLY, cmd .. " says Forever only")
    eq(ns.db.settings.bragMuted, false, cmd .. ": the saved field unchanged")
  end
  eq(#c.panel.opened, 0, "nothing opened")
  eq(#c.sent, 0, "nothing sent")
end, nil, 0.3)

test("brag: ADDON_LOADED again registers no second category", function()
  local c, ns = client()
  local id = ns.Brag.panel
  c.fire("ADDON_LOADED", ADDON)
  c.fire("ADDON_LOADED", ADDON)
  eq(#c.panel.categories, 1, "one category")
  eq(ns.Brag.panel, id, "the same id")
end, nil, 0.3)

test("brag: without a settings panel the slash commands say so", function()
  local c, ns = client({ settings = false })
  eq(ns.Brag.panel, nil, "no panel id")
  c.slash("/kk settings")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.SETTINGS_MISSING, "/kk settings")
  c.slash("/kk unmute")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.MUTED_OFF_FMT:format(ns.L.BRAG_GUILD)
    .. " | |cff66bbffKeystone Keep|r: " .. ns.L.SETTINGS_MISSING, "/kk unmute")
  eq(#c.sent, 0, "nothing sent")
end, nil, 0.3)

test("brag: the mute survives a reload", function()
  local c, ns = client()
  c.slash("/kk mute")
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  eq(saved.settings.bragMuted, true, "saved muted")
  c, ns = client({ saved = saved })
  eq(ns.db.settings.bragMuted, true, "still muted after the reload")
  eq(controls(c, ns):GetValue(), true, "the checkbox reads checked")
end, nil, 0.4)
