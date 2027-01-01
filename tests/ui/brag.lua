-- The brag: the addon's one chat send, its settings and its mute, on mock
-- clients that count every chat line any entry point sends (c.sent).

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- A logged-in client, Forever unless opts.classic, with the game's
-- settings panel unless opts.settings is false, in a guild and a group.
-- opts.settingsRaise names a Settings function that raises.
-- With opts.events, the addon is loaded and those events are fired in
-- order instead of the login's own.
local function client(opts)
  opts = opts or {}
  local c = T.client({ settings = opts.settings ~= false, saved = opts.saved })
  c.settingsRaise = opts.settingsRaise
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
-- the one send. The three addon messages are pinned below, and the one
-- read of C_Club, the guild's number.
local FORBIDDEN = { "C_Club", "BNSendWhisper", "ChatEdit_", "ChatFrame_OpenChat",
  "RunMacro", "DoEmote", "PerformEmote" }

test("brag: the chat send is named in one place only, and the mute is its first test", function()
  local sources = addonSources()
  check(#sources > 40, "the addon's files: " .. #sources)
  local where, addonWhere = {}, {}
  for _, f in ipairs(sources) do
    for _ = 1, count(f.text, "SendChatMessage") do where[#where + 1] = f.rel end
    -- The send's own name; its result enum's name is counted apart.
    for _ = 1, count(f.text, "SendAddonMessage") - count(f.text, "SendAddonMessageResult") do
      addonWhere[#addonWhere + 1] = f.rel
    end
    if f.rel ~= "Compat/Api.lua" then
      eq(count(f.text, "SendAddonMessageResult"), 0, f.rel .. " names the addon message result")
      eq(count(f.text, "SendGameData"), 0, f.rel .. " names the Battle.net send")
    end
    for _, name in ipairs(FORBIDDEN) do
      local reads = count(f.text, '"C_Club.GetGuildClubId"')
      eq(count(f.text, name) - (name == "C_Club" and f.rel == "Compat/Api.lua" and reads or 0), 0, f.rel .. " names " .. name)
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
  -- The three addon messages, each sent from one function whose first test
  -- reads its own setting: the version and the guild's scores to the guild
  -- only, the friends' scores to one friend only.
  eq(table.concat(addonWhere, " "), "Compat/Api.lua Compat/Api.lua Compat/Api.lua",
    "the files naming the addon message send, once each time")
  eq(count(api, '"C_ChatInfo.SendAddonMessage"'), 3, "C_ChatInfo's addon message sends, looked up by path")
  eq(count(api, "SendGameData"), 1, "the Battle.net send, named once")
  for _, send in ipairs({
    { head = "sendAddonVersion(text)", off = "false", setting = "versionNotice",
      calls = { 'pcall(send, Api.ADDON_PREFIX, text, "GUILD")' } },
    { head = "sendGuildData(text)", off = '"refused"', setting = "guildScores",
      calls = { 'pcall(send, Api.GUILD_PREFIX, text, "GUILD")' } },
    { head = "sendFriendData(text, route, target)", off = '"refused"', setting = "friendScores",
      calls = { 'pcall(send, Api.FRIENDS_PREFIX, text, "WHISPER", target)', "pcall(send, target, Api.FRIENDS_PREFIX, text)" } },
  }) do
    local from = api:find("\nfunction Api." .. send.head .. "\n", 1, true)
    check(from, "Api." .. send.head .. " is defined")
    local abody = api:sub(from, api:find("\nend\n", from, true))
    local acond, answer = abody:match("^[^\n]*\n[^\n]*\n%s*if%s+(.-)%s+then%s+return (%S+)%s+end")
    check(acond and acond:find("ns.db.settings." .. send.setting .. " ~= true", 1, true),
      send.head .. ": its first test reads " .. send.setting .. " ~= true")
    eq(answer, send.off, send.head .. ": and sends nothing")
    check(acond:find("ns.state.savedUnread ~= false", 1, true) and acond:find("ns.state.dbNewer", 1, true),
      "saved data that did not load fails that first test: " .. acond)
    check(not acond:gsub("type%(", ""):find("%("), "that first test calls no function but type: " .. acond)
    eq(count(abody, "pcall(send"), #send.calls, send.head .. ": its sends")
    for _, call in ipairs(send.calls) do check(abody:find(call, 1, true), send.head .. ": " .. call) end
  end
  eq(count(api, "pcall(send, Api.") + count(api, "pcall(send, target"), 4, "no other addon message call")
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
    c, ns = client({ saved = { schema = 1, settings = { bragMuted = v, bragChannel = "SAY" } } })
    eq(ns.db.settings.bragMuted, true, "a saved mute of " .. type(v) .. " " .. tostring(v) .. " reads as muted")
    eq(ns.db.settings.bragChannel, "SAY", "the saved channel kept")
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
  eq(#c.panel.controls, 7, "seven controls: the brag's mute, the spell-sound mute beside it, the channel, the combat fade, the friends' scores, the guild's, then the version notice's checkbox")
  local box, drop = c.panel.controls[1], c.panel.controls[3]
  eq(c.panel.controls[2].setting, c.panel.settings[ns.Skin.SOUND_VARIABLE], "the spell-sound mute beside the brag's")
  eq(c.panel.controls[7].setting, c.panel.settings[ns.VersionCheck.VARIABLE], "the version notice's last")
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
    eq(c.settingsDefaults(which == "this category" and id or nil), 7, which .. ": seven settings reset")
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
    eq(ns.db.settings.bragMuted, true, what .. ": the fresh data holds the mute")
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
    eq(ns.db.settings.bragMuted, true, case[1] .. ": the fresh settings hold the mute")
    shut(c, ns, case[1])
    c.slash("/kk unmute")
    eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.BRAG_SAVED_UNREAD, case[1] .. ": /kk unmute says why not")
    controls(c, ns):SetValue(false)
    eq(ns.db.settings.bragMuted, true, case[1] .. ": unchecking is refused")
    shut(c, ns, case[1] .. ", after an unmute")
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
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.MUTED_OFF_NO_PANEL, "/kk unmute says one thing: unmuted, nothing posted")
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

local STEP = 0.05

-- Starts a run of class at keystone level, opened first, and returns its
-- world. A run in progress is abandoned first.
local function start(c, ns, class, level)
  level = level or 1
  if ns.Main.runInProgress() then ns.Main.abandon() end
  check(ns.Main.setClass(class), "the class " .. class .. " chosen")
  ns.Sim.Progress.unlock(ns.db.profile, class, level)
  ns.Main.setLevel(level, class)
  ns.Main.newRun()
  local world = ns.Driver.getWorld()
  check(world and world.status == "running", "a run of " .. class .. " started")
  eq(world.header.class .. " " .. world.header.keystone, class .. " " .. level, "the run's class and level")
  return world
end

-- Ends the running world with status through the Driver's frames.
local function endByDriver(c, ns, world, status)
  local step = ns.Sim.step
  ns.Sim.step = function(w)
    step(w)
    w.status = status
  end
  for _ = 1, 5 do
    if world.status ~= "running" then break end
    c.frame(STEP)
  end
  ns.Sim.step = step
  eq(world.status, status, "the run ended " .. status)
end

-- A win at level for class, through the Driver.
local function win(c, ns, class, level)
  local world = start(c, ns, class, level)
  endByDriver(c, ns, world, "won")
  return world
end

local function best(ns, class)
  return ns.Sim.Progress.class(ns.db.profile, class).best
end

-- The brag's own local lines, all of which open with these words.
local function bragLines(printed)
  local out = {}
  for _, msg in ipairs(printed) do
    if msg:find("Your new best", 1, true) then out[#out + 1] = msg end
  end
  return out
end

local PREFIX = "|cff66bbffKeystone Keep|r: "

-- Whether the end screen shows text.
local function shows(c, text)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.text == text and r:IsVisible() then return true end
  end
  return false
end

test("brag: muted, no code path sends a chat line", function()
  local c, ns = client()
  local L, Brag, Main = ns.L, ns.Brag, ns.Main
  local mute, channel = controls(c, ns)
  mute:SetValue(true)
  local function none(what)
    eq(#c.sent, 0, what .. ": chat lines sent")
    eq(table.concat(bragLines(c.takePrinted()), " | "), "", what .. ": brag lines printed")
    check(Brag.muted(), what .. ": still muted")
  end
  local level = 0
  for _, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    channel:SetValue(ch)
    level = level + 1
    win(c, ns, "MAGE", level)
    eq(best(ns, "MAGE"), level, ch .. ": the Driver's win raised the best")
    none(ch .. ": a new best through the Driver")
    level = level + 1
    local world = start(c, ns, "MAGE", level)
    world.status = "won"
    Main.onProgress(world)
    eq(best(ns, "MAGE"), level, ch .. ": the direct win raised the best")
    none(ch .. ": a new best called directly")
    world = start(c, ns, "MAGE", level)
    world.status = "won"
    Main.onProgress(world)
    none(ch .. ": the same level won again")
    world = start(c, ns, "MAGE", level)
    endByDriver(c, ns, world, "lost")
    none(ch .. ": a loss")
    world = start(c, ns, "MAGE", level)
    ns.Driver.markFaulted("test fault", world.tick)
    c.frame(STEP)
    Main.onProgress(world)
    none(ch .. ": a faulted run")
    start(c, ns, "MAGE", level)
    Main.abandon()
    check(ns.Driver.getWorld() == nil, ch .. ": abandoned")
    none(ch .. ": an abandon")
    level = level + 1
    world = start(c, ns, "MAGE", level)
    Main.unranked = true
    endByDriver(c, ns, world, "won")
    none(ch .. ": an unranked win")
    level = level + 1
    c.slash("/kk class mage")
    c.slash("/kk unlock " .. level)
    world = win(c, ns, "MAGE", level)
    none(ch .. ": a win after /kk unlock " .. level)
    c.chatLockdown = true
    level = level + 1
    win(c, ns, "MAGE", level)
    none(ch .. ": a new best in a chat lockdown")
    c.chatLockdown = false
    level = level + 1
    win(c, ns, "MAGE", level)
    none(ch .. ": a new best after the lockdown")
  end
  for _, cmd in ipairs({ "", "new", "reset", "perf", "state", "grant 1", "unlock 2", "invincible", "class mage", "settings",
    "mute", "junk" }) do
    c.slash("/kk " .. cmd)
    none("/kk " .. cmd)
  end
  local events = {}
  for e in pairs(c.EVENTS) do events[#events + 1] = e end
  table.sort(events)
  check(#events >= 9, "the events: " .. #events)
  local args = { ADDON_LOADED = ADDON, ADDON_ACTION_FORBIDDEN = ADDON, ADDON_ACTION_BLOCKED = ADDON,
    SAVED_VARIABLES_TOO_LARGE = "OtherAddon" }
  for _, e in ipairs(events) do
    c.fire(e, args[e], "C_ChatInfo.SendChatMessage")
    none("the event " .. e)
  end
  for _, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    channel:SetValue(ch)
    level = level + 1
    win(c, ns, "MAGE", level)
    none(ch .. ": a new best after every event")
  end
  local world = ns.Driver.getWorld()
  local calls = {
    postWaiting = { {} }, waiting = { { world } }, channel = { {} }, channelLabel = { { "SAY" } }, enabled = { {} }, floor = { { "MAGE" } }, line = { { "MAGE", 5 } }, muted = { {} },
    onNewBest = { { world, "MAGE", 99 }, { world, "WARRIOR", 1 } }, onRefused = { {} }, openSettings = { {} },
    registerSettings = { {} }, setChannel = { { "GUILD" }, { "PARTY" }, { "SAY" }, { "RAID" } },
    setMuted = { { true }, { true, true } },
    unreadSaved = { {} },
  }
  local names = {}
  for name, v in pairs(Brag) do
    if type(v) == "function" then names[#names + 1] = name end
  end
  table.sort(names)
  for _, name in ipairs(names) do
    check(calls[name], "Brag." .. name .. " has its plausible arguments here")
    for _, a in ipairs(calls[name]) do
      Brag[name](unpack(a, 1, 3))
      none("Brag." .. name)
    end
  end
  for _, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    eq(ns.Api.sendChat(Brag.line("MAGE", 5), ch), false, ch .. ": Api.sendChat refuses")
    none(ch .. ": Api.sendChat")
  end
  level = level + 1
  world = win(c, ns, "MAGE", level)
  none("a new best won muted")
  c.slash("/kk unmute")
  check(not Brag.muted(), "unmuted")
  for _ = 1, 5 do c.frame(STEP) end
  Main.onProgress(world)
  eq(#c.sent, 0, "a best won muted is not posted later")
  eq(table.concat(bragLines(c.takePrinted()), " | "), "", "nor told later")
end, nil, 8)

test("brag: the pin is not vacuous: unmuted, each channel's new best sends one line", function()
  local c, ns = client()
  c.indoors = true -- Say posts by itself in an instance
  local _, channel = controls(c, ns)
  local level = 0
  for _, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    channel:SetValue(ch)
    level = level + 1
    local before = #c.sent
    win(c, ns, "MAGE", level)
    eq(#c.sent, before + 1, ch .. ": one line")
    eq(c.sent[#c.sent].chatType, ch, ch .. ": its chat type")
  end
end, nil, 1)

-- The owner asked on 2026-12-30 to be invincible, to test this line in
-- chat: /kk invincible (tests/ui/invincible.lua). Its win must post as a
-- real first best does, in each channel in turn.
test("brag: an invincible run's win posts the line a class's first best posts, in each channel, and that first best still posts", function()
  local c, ns = client()
  c.indoors = true -- Say posts by itself in an instance
  local L = ns.L
  local _, channel = controls(c, ns)
  local LINE = "[Keystone Keep] New personal best: keystone +1 cleared with the Mage. Beat that."
  check(ns.Main.setClass("MAGE"), "the Mage chosen")
  for i, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    channel:SetValue(ch)
    c.takePrinted()
    c.slash("/kk invincible")
    check(lines(c):find(L.INVINCIBLE_POSTS_FMT:format(ns.Brag.channelLabel(ch), 1, "Mage"), 1, true),
      ch .. ": the command says where its win will be posted")
    endByDriver(c, ns, ns.Driver.getWorld(), "won")
    eq(#c.sent, i, ch .. ": one line more")
    eq(c.sent[i].chatType .. " " .. c.sent[i].text, ch .. " " .. LINE, ch .. ": the send")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_SENT_FMT:format(ns.Brag.channelLabel(ch)),
      ch .. ": the local line")
    eq(best(ns, "MAGE"), 0, ch .. ": no best kept")
  end
  win(c, ns, "MAGE", 1)
  eq(best(ns, "MAGE"), 1, "the real first best")
  eq(#c.sent, 4, "it posts too")
  eq(c.sent[4].text, LINE, "the same line")
end, nil, 1)

test("brag: an invincible run's win posts nothing where a real one would not, and the command says why", function()
  local c, ns = client()
  local L = ns.L
  local function none(what, why)
    c.takePrinted()
    c.slash("/kk invincible")
    check(lines(c):find(why, 1, true), what .. ": the command says why")
    local before = #c.sent
    endByDriver(c, ns, ns.Driver.getWorld(), "won")
    eq(#c.sent, before, what .. ": nothing sent")
    eq(table.concat(bragLines(c.takePrinted()), " | "), "", what .. ": no brag line")
  end
  check(ns.Main.setClass("MAGE"), "the Mage chosen")
  c.slash("/kk mute")
  none("muted", L.INVINCIBLE_MUTED)
  c.slash("/kk unmute")
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 1, "a real win at +2")
  ns.Main.setLevel(2, "MAGE")
  none("at the class's best", L.INVINCIBLE_NO_BEST_FMT:format(2, "Mage", 2))
  ns.Main.setLevel(1, "MAGE")
  none("below it", L.INVINCIBLE_NO_BEST_FMT:format(1, "Mage", 2))
end, nil, 1)

test("brag: a new install posts a new best to Guild", function()
  local c, ns = client()
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 1, "one line")
  eq(c.sent[1].chatType, "GUILD", "to Guild")
end, nil, 0.6)

test("brag: each channel posts one line to its own chat type", function()
  local c, ns = client()
  c.indoors = true -- Say posts by itself in an instance
  local L, Brag = ns.L, ns.Brag
  local _, channel = controls(c, ns)
  for i, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    channel:SetValue(ch)
    c.takePrinted()
    win(c, ns, "WARRIOR", i)
    eq(#c.sent, i, ch .. ": one line more")
    local s = c.sent[i]
    eq(s.api .. " " .. s.chatType, "C_ChatInfo.SendChatMessage " .. ch, ch .. ": the send")
    eq(s.text, Brag.line("WARRIOR", i), ch .. ": the line")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_SENT_FMT:format(Brag.channelLabel(ch)),
      ch .. ": the local line names the channel")
  end
  eq(c.sent[1].text, "[Keystone Keep] New personal best: keystone +1 cleared with the Warrior. Beat that.", "the words")
end, nil, 1.2)

test("brag: no guild or no group posts nothing and tries no other channel", function()
  local c, ns = client()
  local L = ns.L
  local _, channel = controls(c, ns)
  c.inGuild = false
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "Guild, no guild: nothing sent")
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_NO_GUILD, "one local line")
  c.inGuild, c.inGroup = true, false
  channel:SetValue("PARTY")
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 0, "Party, no group, in a guild: nothing sent")
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_NO_GROUP, "one local line")
end, nil, 0.8)

test("brag: a second best in the same session posts again; the same best twice once", function()
  local c, ns = client()
  win(c, ns, "MAGE", 1)
  win(c, ns, "MAGE", 2)
  local world = win(c, ns, "MAGE", 2)
  ns.Main.onProgress(world)
  ns.Brag.onNewBest(world, "MAGE", 2)
  eq(#c.sent, 2, "two lines")
  check(c.sent[1].text:find("+1 ", 1, true) and c.sent[2].text:find("+2 ", 1, true), "+1, then +2")
end, nil, 1)

test("brag: a run that is no new best posts nothing", function()
  local c, ns = client()
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 1, "the first win at +2 posts")
  c.takePrinted()
  local world = start(c, ns, "MAGE", 2)
  endByDriver(c, ns, world, "lost")
  win(c, ns, "MAGE", 1)
  win(c, ns, "MAGE", 2)
  world = start(c, ns, "MAGE", 3)
  ns.Driver.markFaulted("test fault", world.tick)
  c.frame(STEP)
  ns.Main.onProgress(world)
  world = start(c, ns, "MAGE", 3)
  ns.Main.unranked = true
  endByDriver(c, ns, world, "won")
  eq(#c.sent, 1, "a loss, a win below and at the best, a fault and an unranked win post nothing")
  eq(table.concat(bragLines(c.takePrinted()), " | "), "", "and print no brag line")
end, nil, 1.5)

test("brag: at most one line per run end", function()
  local c, ns = client()
  local world = win(c, ns, "MAGE", 1)
  for _ = 1, 5 do ns.Main.onProgress(world) end
  for _ = 1, 5 do c.frame(STEP) end
  eq(#c.sent, 1, "one line")
end, nil, 0.6)

test("brag: without a settings panel nothing is posted", function()
  local c, ns = client({ settings = false })
  check(not ns.Brag.muted(), "unmuted")
  win(c, ns, "MAGE", 1)
  eq(best(ns, "MAGE"), 1, "a new best")
  eq(#c.sent, 0, "nothing sent")
  eq(table.concat(bragLines(c.takePrinted()), " | "), "", "no brag line")
end, nil, 0.6)

test("brag: the line fits a chat line for every class and keystone", function()
  local c, ns = client()
  local L, Brag = ns.L, ns.Brag
  local longest = 0
  for _, class in ipairs(ns.Content.classes) do
    for _, level in ipairs({ 1, 9, 10, 99, 100, 999, ns.Sim.Defs.KEYSTONE_MAX }) do
      local line = Brag.line(class, level)
      check(#line <= 255, class .. " +" .. level .. ": " .. #line .. " bytes")
      check(not line:find("[|\r\n]"), class .. " +" .. level .. ": no escape, CR or LF")
      check(line:find(L.TITLE, 1, true) and line:find("+" .. level .. " ", 1, true), class .. ": " .. line)
      check(line:find(L["CLASS_" .. class], 1, true) and line:sub(-10) == "Beat that.", class .. ": " .. line)
      if #line > longest then longest = #line end
    end
  end
  eq(ns.Sim.Defs.KEYSTONE_MAX, 1000, "keystones go to +1000")
  check(longest < 255, "the longest line: " .. longest .. " bytes")
  eq(Brag.line("WARRIOR", 4), "[Keystone Keep] New personal best: keystone +4 cleared with the Warrior. Beat that.",
    "the line")
  eq(#c.sent, 0, "nothing sent")
end)

test("brag: a refusal or a lockdown posts nothing more and the run end goes on", function()
  local L
  for _, how in ipairs({ "chatRefuse", "chatForbid", "chatBlock" }) do
    local c, ns = client()
    L = ns.L
    c[how] = true
    local errors = c.recordErrors()
    local world = win(c, ns, "MAGE", 1)
    eq(#c.sent, 1, how .. ": one attempt")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_REFUSED_FMT:format("Guild"),
      how .. ": told once")
    check(shows(c, L.VICTORY), how .. ": the end screen shows")
    eq(world.status, "won", how .. ": the run won")
    eq(#errors, 0, how .. ": no error handed on")
    win(c, ns, "WARRIOR", 1)
    eq(#c.sent, 1, how .. ": a second best makes no attempt on the refused channel")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_REFUSED_FMT:format("Guild"),
      how .. ": and offers the button again")
  end
  local c, ns = client()
  c.chatLockdown = true
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "lockdown: no attempt")
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_RESTRICTED, "lockdown: told")
  c.chatLockdown = false
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 1, "after the lockdown a new best posts")
end, nil, 2.5)

test("brag: an error in the brag is handed to the client's handler and sends nothing", function()
  local c, ns = client()
  local errors = c.recordErrors()
  ns.L.BRAG_LINE_FMT = {}
  local world = win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "nothing sent")
  eq(#errors, 1, "one error handed on")
  eq(best(ns, "MAGE"), 1, "the best is kept")
  check(shows(c, ns.L.VICTORY), "the end screen shows")
  eq(world.status, "won", "the run won")
end, nil, 0.6)

test("brag: on Classic Era, saved data that did not load, or after a Defaults reset, a new best sends nothing", function()
  local c, ns = client({ classic = true })
  ns.db.settings.bragMuted = false
  win(c, ns, "MAGE", 1)
  eq(best(ns, "MAGE"), 1, "Classic Era: a new best")
  eq(#c.sent, 0, "Classic Era: nothing sent")
  eq(table.concat(bragLines(c.takePrinted()), " | "), "", "Classic Era: no brag line")
  c, ns = client({ events = { { "SAVED_VARIABLES_TOO_LARGE", ADDON }, unpack(LOGIN) } })
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "too large: nothing sent")
  eq(table.concat(bragLines(c.takePrinted()), " | "), "", "too large: no brag line")
  c, ns = client({ saved = { schema = ns.SCHEMA + 1, settings = { bragMuted = false } } })
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "newer data: nothing sent")
  for _, saved in ipairs({ 5, { schema = 1, settings = "x" } }) do
    c, ns = client({ saved = saved })
    win(c, ns, "MAGE", 1)
    eq(#c.sent, 0, "damaged saved data: nothing sent")
  end
  c, ns = client()
  c.settingsDefaults(ns.Brag.panel)
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "after Defaults: nothing sent")
  c.settingsDefaults()
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 0, "after Defaults for every category: nothing sent")
end, nil, 2.5)

test("brag: saved data that did not load keeps the brag muted in the next session", function()
  local before = { { "SAVED_VARIABLES_TOO_LARGE", ADDON } }
  for _, e in ipairs(LOGIN) do before[#before + 1] = e end
  local after = {}
  for _, e in ipairs(LOGIN) do after[#after + 1] = e end
  after[#after + 1] = { "SAVED_VARIABLES_TOO_LARGE", ADDON }
  local cases = {
    { "a save that is no table", { saved = 5 } },
    { "settings that are no table", { saved = { schema = 1, settings = "x" } } },
    { "too large, before ADDON_LOADED", { events = before } },
    { "too large, after login", { events = after } },
  }
  for _, case in ipairs(cases) do
    local what = case[1]
    local c, ns = client(case[2])
    win(c, ns, "MAGE", 1)
    eq(#c.sent, 0, what .. ": nothing sent in the session that read it")
    c.fire("PLAYER_LOGOUT")
    local saved = c.env.KeystoneKeepDB
    eq(saved.settings.bragMuted, true, what .. ": the mute is saved")
    c, ns = client({ saved = saved })
    check(ns.Brag.muted(), what .. ": muted in the next session")
    eq(controls(c, ns):GetValue(), true, what .. ": the checkbox reads checked")
    win(c, ns, "MAGE", 2)
    eq(#c.sent, 0, what .. ": nothing sent in the next session")
    c.slash("/kk unmute")
    check(not ns.Brag.muted(), what .. ": the player can unmute it then")
    win(c, ns, "MAGE", 3)
    eq(#c.sent, 1, what .. ": unmuted, a new best posts")
  end
  local c, ns = client({ saved = { schema = 99, settings = { bragMuted = false, bragChannel = "SAY" } } })
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "a newer version: nothing sent")
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  eq(saved.schema .. " " .. tostring(saved.settings.bragMuted) .. " " .. saved.settings.bragChannel, "99 false SAY",
    "a newer version's data is left as it is")
  c, ns = client({ saved = saved })
  check(ns.Brag.muted(), "a newer version: muted again in the next session")
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 0, "a newer version: nothing sent in the next session")
end, nil, 3)

test("brag: a saved channel the addon does not know mutes the brag", function()
  for _, v in ipairs({ "RAID", "INSTANCE_CHAT", "WHISPER", 5, "party", "guild", "", {} }) do
    local what = "a saved channel " .. type(v) .. " " .. tostring(v)
    local c, ns = client({ saved = { schema = 1, settings = { bragMuted = false, bragChannel = v } } })
    eq(tostring(ns.db.settings.bragMuted) .. " " .. ns.db.settings.bragChannel, "true GUILD", what .. ": muted, shown as Guild")
    check(ns.Brag.muted(), what .. ": muted")
    win(c, ns, "MAGE", 1)
    eq(#c.sent, 0, what .. ": nothing sent")
  end
  local c, ns = client({ saved = { schema = 99, settings = { bragMuted = false, bragChannel = "RAID" } } })
  eq(ns.db.settings.bragMuted, true, "a newer version's unknown channel: the mute is saved")
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "a newer version's unknown channel: nothing sent")
  c, ns = client({ saved = { schema = 1, settings = { bragMuted = false } } })
  eq(tostring(ns.db.settings.bragMuted) .. " " .. ns.db.settings.bragChannel, "false GUILD", "no saved channel: Guild")
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 1, "no saved channel: one line")
  eq(c.sent[1].chatType, "GUILD", "no saved channel: to Guild")
end, nil, 2)

test("brag: a settings call that fails at registration leaves no panel and posts nothing", function()
  for _, name in ipairs({ "RegisterVerticalLayoutCategory", "RegisterProxySetting", "CreateCheckbox", "CreateDropdown",
    "CreateControlTextContainer", "RegisterAddOnCategory" }) do
    local c, ns = client({ settingsRaise = name })
    eq(ns.Brag.panel, nil, name .. ": no panel id")
    local registered = 0
    for _, cat in ipairs(c.panel.categories) do
      if cat.registered then registered = registered + 1 end
    end
    eq(registered, 0, name .. ": no category registered")
    check(not ns.Brag.muted(), name .. ": unmuted")
    win(c, ns, "MAGE", 1)
    eq(#c.sent, 0, name .. ": nothing sent")
  end
  local c, ns = client()
  c.settingsRaise = "CreateControlTextContainer"
  local got = {}
  for _, o in ipairs(c.panel.controls[3].options()) do got[#got + 1] = o.value end
  eq(table.concat(got, " "), "GUILD PARTY SAY", "the dropdown's options need no settings call once registered")
end, nil, 2)

test("brag: a chat restriction the client cannot report is a restriction, and only a plain false lifts it", function()
  local c, ns = client()
  local Api = ns.Api
  local lock = c.env.C_ChatInfo.InChatMessagingLockdown
  eq(Api.chatRestricted(), false, "the client says no lockdown")
  c.chatLockdown = true
  eq(Api.chatRestricted(), true, "the client says lockdown")
  c.chatLockdown = false
  c.env.C_ChatInfo.InChatMessagingLockdown = nil
  eq(Api.chatRestricted(), true, "no lockdown call: restricted")
  c.env.C_ChatInfo.InChatMessagingLockdown = function() error("boom") end
  eq(Api.chatRestricted(), true, "a call that raises: restricted")
  c.env.C_ChatInfo.InChatMessagingLockdown = function() return nil end
  eq(Api.chatRestricted(), true, "an answer that is no boolean: restricted")
  c.env.C_ChatInfo.InChatMessagingLockdown = lock
  eq(Api.chatRestricted(), false, "back to a plain false")
  c.env.C_ChatInfo.InChatMessagingLockdown = nil
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "a new best sends nothing while the client cannot say")
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. ns.L.BRAG_RESTRICTED, "and the player is told")
end, nil, 1)

test("brag: a refused-call event outside the brag's own send stops nothing", function()
  local c, ns = client()
  c.fire("ADDON_ACTION_FORBIDDEN", ADDON, "SomethingElse")
  c.fire("ADDON_ACTION_BLOCKED", ADDON, "SomethingElse")
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 1, "the brag still posts")
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. string.format(ns.L.BRAG_SENT_FMT, ns.L.BRAG_GUILD), "told it posted")
  c.chatForbid = true
  win(c, ns, "MAGE", 2)
  eq(#c.sent, 2, "a refusal during the send stops it")
  c.chatForbid = false
  win(c, ns, "MAGE", 3)
  eq(#c.sent, 2, "and it stays stopped")
end, nil, 1.5)

test("brag: a second ADDON_LOADED after another addon cleared the saved global keeps the mute and the data", function()
  local c, ns = client()
  c.slash("/kk mute")
  local db = ns.db
  c.env.KeystoneKeepDB = nil
  c.fire("ADDON_LOADED", ADDON)
  check(ns.db == db, "the session's data is kept")
  check(c.env.KeystoneKeepDB == db, "the saved global is put back")
  eq(db.settings.bragMuted, true, "still muted")
  check(ns.Brag.muted(), "muted")
  c.fire("PLAYER_LOGOUT")
  eq(c.env.KeystoneKeepDB.settings.bragMuted, true, "the mute is saved at logout")
  win(c, ns, "MAGE", 1)
  eq(#c.sent, 0, "nothing sent")
end, nil, 0.6)

test("brag: /kk mute says the saved data did not load, not that the mute is saved, when it did not", function()
  local c, ns = client({ saved = 5 })
  c.slash("/kk mute")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.BRAG_SAVED_UNREAD, "unreadable saved data")
  c, ns = client()
  c.slash("/kk mute")
  eq(lines(c), "|cff66bbffKeystone Keep|r: " .. ns.L.MUTED_ON, "data that loaded: saved at logout")
end, nil, 0.4)

-- The buttons of the end screen, top to bottom.
local function menu(c)
  local found = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Button" and r.kkAction and r:IsVisible() then
      local _, b = c.rect(r)
      found[#found + 1] = { text = r.text, bottom = b }
    end
  end
  table.sort(found, function(a, b) return a.bottom > b.bottom end)
  local out = {}
  for i, f in ipairs(found) do out[i] = f.text end
  return table.concat(out, " / ")
end

-- The lines the game took.
local function left(c)
  local out = {}
  for _, s in ipairs(c.sent) do
    if not s.refused then out[#out + 1] = s.chatType end
  end
  return table.concat(out, " ")
end

-- A player reported that a new best was refused while the channel was
-- Guild: a guild linked to Discord takes no line sent without a click. The
-- same goes for Say outdoors. The asked fix is a Brag button, first on the
-- victory screen, shown only when the game refused the line. Its tooltip
-- names the chat and opens to the lower right; once the line is sent it
-- stays in place, greyed.
test("brag: a line the game refuses at the win is posted by the victory screen's button", function()
  for _, case in ipairs({ { ch = "GUILD", name = "Guild", linked = true }, { ch = "SAY", name = "Say" } }) do
    local c, ns = client()
    local L = ns.L
    local _, channel = controls(c, ns)
    c.guildLinked = case.linked
    channel:SetValue(case.ch)
    win(c, ns, "MAGE", 3)
    eq(left(c), "", case.name .. ": nothing left at the win")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_REFUSED_FMT:format(case.name),
      case.name .. ": the player is told, with the channel")
    eq(menu(c), "Brag / Keystone +4 / Endless / Restart / Main menu", case.name .. ": the button")
    c.hover(c.button("Brag"))
    eq(c.tooltip.lines[1], "Posts your new best in " .. case.name .. " chat.", case.name .. ": the tooltip")
    eq(c.tooltip.anchor, "ANCHOR_BOTTOMRIGHT", case.name .. ": the tooltip opens to the lower right")
    local brag = c.button("Brag")
    c.click(brag)
    eq(left(c), case.ch, case.name .. ": the click posted it")
    eq(c.sent[#c.sent].text, "[Keystone Keep] New personal best: keystone +3 cleared with the Mage. Beat that.",
      case.name .. ": the line of that win")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_SENT_FMT:format(case.name), case.name .. ": told")
    eq(menu(c), "Brag / Keystone +4 / Endless / Restart / Main menu", case.name .. ": the button stays in place")
    eq(brag:IsEnabled(), false, case.name .. ": greyed")
  end
end, nil, 2)

test("brag: a line the game takes at the win gets no button", function()
  local c, ns = client()
  local _, channel = controls(c, ns)
  for level, ch in ipairs({ "GUILD", "PARTY", "SAY" }) do
    c.indoors = ch == "SAY"
    channel:SetValue(ch)
    win(c, ns, "MAGE", level)
    eq(#c.sent, level, ch .. ": posted by itself")
    check(not menu(c):find("Brag", 1, true), ch .. ": " .. menu(c))
  end
end, nil, 1)

-- One refused channel must not silence the others: after a refused Say,
-- Guild takes its line with no click.
test("brag: a refusal stops only its own channel", function()
  local c, ns = client()
  local L = ns.L
  local _, channel = controls(c, ns)
  channel:SetValue("SAY")
  win(c, ns, "MAGE", 3)
  channel:SetValue("GUILD")
  c.takePrinted()
  win(c, ns, "MAGE", 4)
  eq(left(c), "GUILD", "the +4 posted to Guild by itself")
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_SENT_FMT:format("Guild"), "told it posted")
  check(not menu(c):find("Brag", 1, true), menu(c))
end, nil, 1)

-- The player's client runs other addons: one of them being blocked while
-- the line goes out is not a refusal of that line.
test("brag: another addon blocked while the line goes out does not count as a refusal", function()
  for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    local c, ns = client()
    c.onChatSend = function() c.fire(event, "OtherAddon", "UNKNOWN()") end
    win(c, ns, "MAGE", 3)
    eq(left(c), "GUILD", event .. ": the line left")
    eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. ns.L.BRAG_SENT_FMT:format("Guild"), event .. ": told so")
    check(not menu(c):find("Brag", 1, true), menu(c))
  end
end, nil, 1)

test("brag: the button's tooltip names the chosen channel, stays after a refused click and hides when muted", function()
  local c, ns = client()
  local L = ns.L
  local mute, channel = controls(c, ns)
  c.guildLinked = true
  win(c, ns, "MAGE", 3)
  local function tip()
    c.hover(c.button("Brag"))
    return c.tooltip.lines[1]
  end
  channel:SetValue("PARTY")
  eq(tip(), "Posts your new best in Party chat.", "the channel changed")
  channel:SetValue("GUILD")
  c.chatBlock = true
  c.takePrinted()
  c.click(c.button("Brag"))
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_CLICK_REFUSED_FMT:format("Guild"),
    "a refused click is told")
  check(menu(c):find("Brag", 1, true), "and the button stays: " .. menu(c))
  c.chatBlock = false
  c.chatLockdown = true
  c.click(c.button("Brag"))
  eq(table.concat(bragLines(c.takePrinted()), " | "), PREFIX .. L.BRAG_RESTRICTED, "a lockdown at the click")
  c.chatLockdown = false
  c.slash("/kk mute")
  check(not menu(c):find("Brag", 1, true), "/kk mute: " .. menu(c))
  mute:SetValue(false)
  check(menu(c):find("Brag", 1, true), "unmuted: " .. menu(c))
  eq(left(c), "", "nothing left")
end, nil, 1.2)

test("brag: the next keystone drops the refused line", function()
  local c, ns = client()
  c.guildLinked = true
  win(c, ns, "MAGE", 3)
  c.click(c.button("Restart"))
  endByDriver(c, ns, ns.Driver.getWorld(), "won")
  check(not menu(c):find("Brag", 1, true), "the same keystone won again: " .. menu(c))
end, nil, 1)
