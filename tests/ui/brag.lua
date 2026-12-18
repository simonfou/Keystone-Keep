-- The brag: the addon's one chat send, its settings and its mute, on mock
-- clients that count every chat line any entry point sends (c.sent).

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- A logged-in client, Forever unless opts.classic, with the game's
-- settings panel unless opts.settings is false, in a guild and a group.
local function client(opts)
  opts = opts or {}
  local c = T.client({ settings = opts.settings ~= false, saved = opts.saved })
  if not opts.classic then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
    c.env.issecretvalue = function() return false end
  end
  c.inGuild, c.inGroup = true, true
  c.seedRandom(3)
  local ns = c.start()
  c.takePrinted()
  return c, ns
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
