local addonName, ns = ...

-- Thin wrappers over every game global, C_ namespace, event and frame of the
-- client that the addon uses outside its own frames. UI/ calls these instead
-- of the globals, so this file is the one place to change per client.

local Api = {}
ns.Api = Api

local _G = _G
local Client = ns.Client
local floor = math.floor

-- Feature -> the paths it needs. A missing path disables only its feature.
local REQUIREMENTS = {
	{ feature = "core", path = "CreateFrame" },
	{ feature = "core", path = "UIParent" },
	{ feature = "core", path = "GetTime" },
	{ feature = "core", path = "InCombatLockdown" },
	{ feature = "slash", path = "SlashCmdList" },
	{ feature = "timer", path = "C_Timer.After" },
	{ feature = "budget", path = "debugprofilestop" },
	{ feature = "profiler", path = "C_AddOnProfiler.GetAddOnMetric" },
	{ feature = "profiler", path = "Enum.AddOnProfilerMetric" },
	{ feature = "gamemenu", path = "GameMenuFrame" },
	{ feature = "errorstack", path = "debugstack" },
	{ feature = "errorhandler", path = "geterrorhandler" },
	{ feature = "tooltip", path = "GameTooltip" },
	{ feature = "cursor", path = "GetCursorPosition" },
	{ feature = "minimap", path = "Minimap" },
	{ feature = "faction", path = "UnitFactionGroup" },
	{ feature = "race", path = "UnitRace" },
	{ feature = "flight", path = "UnitOnTaxi" },
	{ feature = "movement", path = "IsPlayerMoving" },
}

local features = {}
Api.features = features

function Api.selfCheck()
	for i = 1, #REQUIREMENTS do
		local r = REQUIREMENTS[i]
		if features[r.feature] == nil then
			features[r.feature] = true
		end
		if not Client.has(r.path) then
			features[r.feature] = false
			Client.warn("MISSING_API", r.path, r.feature)
		end
	end
	if not Client.getFunction("C_AddOns.GetAddOnMetadata")
		and not Client.getFunction("GetAddOnMetadata") then
		Client.warn("MISSING_API", "C_AddOns.GetAddOnMetadata", "metadata")
	end
end

function Api.has(feature)
	return features[feature] ~= false
end

-- Saved variables and the few globals the addon defines on purpose.
function Api.getSaved(name)
	return _G[name]
end

function Api.setSaved(name, value)
	_G[name] = value
end

function Api.setGlobal(name, value)
	_G[name] = value
end

function Api.print(msg)
	local out = _G.print
	if out then
		out("|cff66bbffKeystone Keep|r: " .. tostring(msg))
	end
end

function Api.time()
	return _G.GetTime()
end

function Api.inCombat()
	local fn = _G.InCombatLockdown
	if not fn then
		return false
	end
	return Client.unsecret(fn()) == true
end

-- Milliseconds from an arbitrary origin, for budgets only. Never reaches the
-- simulation.
local debugprofilestop = _G.debugprofilestop
function Api.profileMs()
	if debugprofilestop then
		return debugprofilestop()
	end
	return 0
end

function Api.addonMetadata(field)
	local fn = Client.getFunction("C_AddOns.GetAddOnMetadata")
		or Client.getFunction("GetAddOnMetadata")
	if not fn then
		return nil
	end
	local ok, value = pcall(fn, addonName, field)
	if ok then
		return Client.unsecret(value)
	end
	return nil
end

-- AddOn profiler readout, in milliseconds or counts; nil when unavailable.
function Api.addonMetric(metricName)
	local get = Client.getFunction("C_AddOnProfiler.GetAddOnMetric")
	local metric = Client.lookup("Enum.AddOnProfilerMetric." .. metricName)
	if not get or metric == nil then
		return nil
	end
	local ok, value = pcall(get, addonName, metric)
	if ok then
		return Client.unsecret(value)
	end
	return nil
end

function Api.stack()
	local fn = _G.debugstack
	if fn then
		return fn(3)
	end
	return nil
end

-- Hands msg to the client's error handler, which shows it as it shows any
-- Lua error. false when the client has no handler or the handler fails.
function Api.reportError(msg)
	local get = Client.getFunction("geterrorhandler")
	if not get then
		return false
	end
	local ok, handler = pcall(get)
	if not ok or type(handler) ~= "function" then
		return false
	end
	return (pcall(handler, msg))
end

local function handOn(err)
	Api.reportError(tostring(err))
	return err
end

-- Runs fn(...) so that an error goes to the client's error handler and
-- never stops the caller.
function Api.guarded(fn, ...)
	local n, args = select("#", ...), { ... }
	xpcall(function()
		fn(unpack(args, 1, n))
	end, handOn)
end

-- Whether Blizzard's game menu is shown; nil when the client has none.
function Api.gameMenuShown()
	local menu = _G.GameMenuFrame
	if type(menu) ~= "table" or type(menu.IsShown) ~= "function" then
		return nil
	end
	return menu:IsShown() and true or false
end

-- Event registration. Each event is registered on its own pcall so that one
-- unknown event name disables only that event.
local eventFrame
function Api.registerEvents(handlers, dispatch)
	if not eventFrame then
		eventFrame = _G.CreateFrame("Frame")
		eventFrame:SetScript("OnEvent", function(_, event, ...)
			dispatch(event, ...)
		end)
	end
	local names = {}
	for event in pairs(handlers) do
		names[#names + 1] = event
	end
	table.sort(names)
	for i = 1, #names do
		local ok = pcall(eventFrame.RegisterEvent, eventFrame, names[i])
		if not ok then
			Client.warn("MISSING_EVENT", names[i])
		end
	end
end

function Api.registerSlash(key, aliases, fn)
	local list = _G.SlashCmdList
	if type(list) ~= "table" then
		return false
	end
	for i = 1, #aliases do
		_G["SLASH_" .. key .. i] = aliases[i]
	end
	list[key] = fn
	return true
end

-- Hooks only: Blizzard's game menu keeps its own scripts.
function Api.hookGameMenu(onShow, onHide)
	local menu = _G.GameMenuFrame
	if type(menu) ~= "table" or type(menu.HookScript) ~= "function" then
		return false
	end
	menu:HookScript("OnShow", onShow)
	menu:HookScript("OnHide", onHide)
	return true
end

-- Whether the player is on a flight; false when unknown. Any value but
-- nil and false is on, as Blizzard's own code reads it.
function Api.onTaxi()
	local fn = Client.getFunction("UnitOnTaxi")
	if not fn then
		return false
	end
	local ok, v = pcall(fn, "player")
	if not ok then
		return false
	end
	v = Client.unsecret(v)
	return v ~= nil and v ~= false
end

-- Whether the player's character moves; false when unknown.
function Api.playerMoving()
	local fn = _G.IsPlayerMoving
	return fn ~= nil and Client.unsecret(fn()) == true
end

-- Whether the player is AFK; nil when unknown: Forever can keep the answer
-- secret in a dungeon or a raid.
function Api.isAfk()
	local fn = Client.getFunction("UnitIsAFK")
	if not fn then
		return nil
	end
	local ok, v = pcall(fn, "player")
	v = Client.unsecret(v)
	if not ok or type(v) ~= "boolean" then
		return nil
	end
	return v
end

-- Calls fn after each TakeTaxiNode, the call every flight map makes when
-- the player picks a destination: the flight may still be refused. A
-- post-hook, so Blizzard's function stays its own. false when the client
-- has no such call.
function Api.hookTaxiTaken(fn)
	local hook = Client.getFunction("hooksecurefunc")
	if not hook or not Client.getFunction("TakeTaxiNode") then
		return false
	end
	return (pcall(hook, "TakeTaxiNode", fn))
end

-- The cursor in frame's coordinates, or nil.
function Api.cursor(frame)
	local fn = _G.GetCursorPosition
	if not fn then
		return nil
	end
	local x, y = fn()
	local scale = frame:GetEffectiveScale()
	if not x or not y or not scale or scale <= 0 then
		return nil
	end
	return x / scale, y / scale
end

-- The client's minimap frame, or nil when it has none.
function Api.minimap()
	local m = _G.Minimap
	if type(m) ~= "table" or type(m.GetWidth) ~= "function" then
		return nil
	end
	return m
end

-- The player's faction, "Alliance" or "Horde", or nil.
function Api.playerFaction()
	local fn = Client.getFunction("UnitFactionGroup")
	if not fn then
		return nil
	end
	local ok, faction = pcall(fn, "player")
	faction = ok and Client.unsecret(faction) or nil
	return type(faction) == "string" and faction or nil
end

-- The player's race as its file name, such as "Tauren", or nil.
function Api.playerRace()
	local fn = Client.getFunction("UnitRace")
	if not fn then
		return nil
	end
	local ok, _, race = pcall(fn, "player")
	race = ok and Client.unsecret(race) or nil
	return type(race) == "string" and race or nil
end

-- The player's race id (UnitRace's third result), or nil.
function Api.playerRaceID()
	local fn = Client.getFunction("UnitRace")
	if not fn then
		return nil
	end
	local ok, _, _, id = pcall(fn, "player")
	id = ok and Client.unsecret(id) or nil
	return type(id) == "number" and id == id and id or nil
end

-- Item data, for the tower's hero: C_Item's request and lookups, looked
-- up once. The client loads an item's record on request, asynchronously.
local itemFns
local function itemApi()
	if not itemFns then
		itemFns = {
			request = Client.getFunction("C_Item.RequestLoadItemDataByID") or false,
			cached = Client.getFunction("C_Item.IsItemDataCachedByID") or false,
			name = Client.getFunction("C_Item.GetItemNameByID") or false,
		}
	end
	return itemFns
end

-- Whether the client can request an item's data and tell when it is in.
function Api.canLoadItems()
	local f = itemApi()
	return f.request ~= false and (f.cached ~= false or f.name ~= false)
end

-- Asks the client to load item id's data; whether the call took.
function Api.requestItem(id)
	local request = itemApi().request
	if not request then
		return false
	end
	return (pcall(request, id))
end

-- The item's name once its data is in, or nil.
function Api.itemName(id)
	local get = itemApi().name
	if not get then
		return nil
	end
	local ok, name = pcall(get, id)
	name = ok and Client.unsecret(name) or nil
	if type(name) ~= "string" or name == "" then
		return nil
	end
	return name
end

-- Whether item id's data is in: the client's own answer, or else a name
-- the client gives for it.
function Api.itemCached(id)
	local cached = itemApi().cached
	if cached then
		local ok, v = pcall(cached, id)
		if ok and Client.unsecret(v) == true then
			return true
		end
	end
	return Api.itemName(id) ~= nil
end

-- Whether the client draws a creature's portrait on a plain texture.
function Api.hasPortrait()
	return Client.getFunction("SetPortraitTextureFromCreatureDisplayID") ~= nil
end

-- Draws the portrait of creature display on texture (round: the face on
-- a black disc). false when the client cannot.
function Api.setPortrait(texture, display)
	local fn = Client.getFunction("SetPortraitTextureFromCreatureDisplayID")
	if not fn then
		return false
	end
	return (pcall(fn, texture, display))
end

-- Whether the client has the atlas name: atlas names differ per client.
-- Asked once per name.
local atlasKnown = {}
function Api.hasAtlas(name)
	local known = atlasKnown[name]
	if known == nil then
		local get = Client.getFunction("C_Texture.GetAtlasInfo")
		local ok, info = false, nil
		if get then
			ok, info = pcall(get, name)
		end
		known = ok and type(info) == "table"
		atlasKnown[name] = known
	end
	return known
end

-- Sets texture to the atlas name at the size its anchors give. false
-- when the client lacks the atlas.
function Api.setAtlas(texture, name)
	if not Api.hasAtlas(name) then
		return false
	end
	return (pcall(texture.SetAtlas, texture, name, false))
end

-- lines: { text, r, g, b } each, wrapped to the tooltip's width. anchor
-- is SetOwner's ("ANCHOR_RIGHT" when nil).
function Api.showTooltip(owner, title, lines, anchor)
	local tip = _G.GameTooltip
	if not tip then
		return
	end
	tip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	tip:SetText(title, 1, 0.82, 0)
	for i = 1, #lines do
		local l = lines[i]
		tip:AddLine(l.text, l.r, l.g, l.b, true)
	end
	tip:Show()
end

function Api.hideTooltip(owner)
	local tip = _G.GameTooltip
	if tip and tip:GetOwner() == owner then
		tip:Hide()
	end
end

-- Chat. A line leaves the addon only through Api.sendChat.
local CHAT_TYPES = { GUILD = true, PARTY = true, SAY = true }
local CHAT_MAX_BYTES = 255

-- The addon's one chat send. It sends only while the saved data loaded
-- this session and holds bragMuted == false exactly, on Forever, to one
-- of CHAT_TYPES, a single plain line of 1 to CHAT_MAX_BYTES bytes.
-- Returns whether the client took the call; the client gives no other
-- answer.
function Api.sendChat(text, chatType)
	if ns.state.savedUnread ~= false or ns.state.dbNewer or type(ns.db) ~= "table"
		or type(ns.db.settings) ~= "table" or ns.db.settings.bragMuted ~= false then
		return false
	end
	if Client.key ~= "forever" then
		return false
	end
	if not CHAT_TYPES[chatType] or type(text) ~= "string" or text == ""
		or #text > CHAT_MAX_BYTES or string.find(text, "[|\r\n]") then
		return false
	end
	local send = Client.getFunction("C_ChatInfo.SendChatMessage")
	if not send then
		return false
	end
	return (pcall(send, text, chatType))
end

-- Addon messages never show in any chat window. Three prefixes: the version
-- notice's and the guild's scores', to the guild only, and the friends'
-- scores', to one friend at a time. The client allows each prefix so many
-- messages, so no feature spends another's.
Api.ADDON_PREFIX = "KeystoneKeep"
Api.FRIENDS_PREFIX = "KeystoneKeepFr"
Api.GUILD_PREFIX = "KeystoneKeepGd"
local ADDON_TEXT_MAX = 16
local ADDON_BYTES_MAX = 255

-- Registers prefix (ADDON_PREFIX when nil) with the client, on Forever
-- only. Whether it is registered: newly, or already.
function Api.registerAddonPrefix(prefix)
	if Client.key ~= "forever" then
		return false
	end
	local register = Client.getFunction("C_ChatInfo.RegisterAddonMessagePrefix")
	if not register then
		return false
	end
	local ok, result = pcall(register, prefix or Api.ADDON_PREFIX)
	if not ok then
		return false
	end
	result = Client.unsecret(result)
	local success = Client.lookup("Enum.RegisterAddonMessagePrefixResult.Success")
	local duplicate = Client.lookup("Enum.RegisterAddonMessagePrefixResult.DuplicatePrefix")
	return result == (success or 0) or result == (duplicate or 1) or result == true
end

-- The version notice's one message. It sends only while the saved data
-- loaded this session and holds versionNotice == true exactly, on Forever,
-- under ADDON_PREFIX to the guild, a text that is a version "a.b.c" alone.
-- Returns whether the client queued it; a refusal, a throttle, a lockdown
-- or an error is false, and nothing is retried.
function Api.sendAddonVersion(text)
	if ns.state.savedUnread ~= false or ns.state.dbNewer or type(ns.db) ~= "table"
		or type(ns.db.settings) ~= "table" or ns.db.settings.versionNotice ~= true then
		return false
	end
	if Client.key ~= "forever" then
		return false
	end
	if type(text) ~= "string" or #text > ADDON_TEXT_MAX or not string.find(text, "^%d+%.%d+%.%d+$") then
		return false
	end
	local send = Client.getFunction("C_ChatInfo.SendAddonMessage")
	if not send then
		return false
	end
	local ok, result = pcall(send, Api.ADDON_PREFIX, text, "GUILD")
	if not ok then
		return false
	end
	result = Client.unsecret(result)
	local success = Client.lookup("Enum.SendAddonMessageResult.Success")
	return result == (success or 0) or result == true
end

-- Reads the client's answer to a send that raised nothing: "sent" (also
-- for no answer at all), "wait" (a throttle or a lockdown) or "refused",
-- then the answer itself.
local function sendResult(ok, result)
	if not ok then
		return "refused"
	end
	result = Client.unsecret(result)
	local function is(name, number)
		return result == (Client.lookup("Enum.SendAddonMessageResult." .. name) or number)
	end
	if result == nil or is("Success", 0) or result == true then
		return "sent", result
	elseif is("AddonMessageThrottle", 3) or is("ChannelThrottle", 8) or is("AddOnMessageLockdown", 11) then
		return "wait", result
	end
	return "refused", result
end

-- Sends text under GUILD_PREFIX to the guild, on Forever, only while the
-- saved data loaded this session and holds guildScores == true exactly.
-- Returns what sendResult does.
function Api.sendGuildData(text)
	if ns.state.savedUnread ~= false or ns.state.dbNewer or type(ns.db) ~= "table"
		or type(ns.db.settings) ~= "table" or ns.db.settings.guildScores ~= true then
		return "refused"
	end
	local send = Client.key == "forever" and Client.getFunction("C_ChatInfo.SendAddonMessage")
	if not send or type(text) ~= "string" or text == "" or #text > ADDON_BYTES_MAX then
		return "refused"
	end
	return sendResult(pcall(send, Api.GUILD_PREFIX, text, "GUILD"))
end

-- Sends text under FRIENDS_PREFIX to one friend, as Api.friends gives them:
-- over Battle.net to a game account's id (route "BN"), else as an addon
-- whisper to a character's name. It sends only while the saved data loaded
-- this session and holds friendScores == true exactly, on Forever. Returns
-- "sent", "wait" (the client holds addon messages back for now: a throttle
-- or a lockdown) or "refused", then the client's own answer when it gave
-- one. A call that answers nothing raised nothing: it reads as sent.
function Api.sendFriendData(text, route, target)
	if ns.state.savedUnread ~= false or ns.state.dbNewer or type(ns.db) ~= "table"
		or type(ns.db.settings) ~= "table" or ns.db.settings.friendScores ~= true then
		return "refused"
	end
	if Client.key ~= "forever" then
		return "refused"
	end
	if type(text) ~= "string" or text == "" or #text > ADDON_BYTES_MAX then
		return "refused"
	end
	local ok, result
	if route == "BN" then
		local send = Client.getFunction("C_BattleNet.SendGameData")
		if not send or type(target) ~= "number" then
			return "refused"
		end
		ok, result = pcall(send, target, Api.FRIENDS_PREFIX, text)
	else
		local send = Client.getFunction("C_ChatInfo.SendAddonMessage")
		if not send or type(target) ~= "string" or target == "" then
			return "refused"
		end
		ok, result = pcall(send, Api.FRIENDS_PREFIX, text, "WHISPER", target)
	end
	return sendResult(ok, result)
end

-- What fn(...) answers, or nil when the client lacks fn, it raises or its
-- answer is secret.
local function answer(path, ...)
	local fn = Client.getFunction(path)
	if not fn then
		return nil
	end
	local ok, value = pcall(fn, ...)
	if not ok then
		return nil
	end
	return Client.unsecret(value)
end

local function text(v)
	v = Client.unsecret(v)
	return type(v) == "string" and v ~= "" and v or nil
end

-- A character's name as one key, whichever way the client writes it: the
-- friends list, a whisper's sender and UnitName may each add the realm, or
-- part a Forever surname from its name with a space or a hyphen. The
-- player's own realm and Forever's ruleset realms ("CAMWOWUS1Realm2PvP")
-- are dropped, every other hyphen reads as a space.
function Api.nameKey(name)
	name = text(name)
	if not name then
		return nil
	end
	local lead, realm = string.match(name, "^(.+)%-([^%-]+)$")
	if realm and (realm == answer("GetNormalizedRealmName")
		or string.find(string.lower(realm), "^camwow%a+%d+realm%d+%a*$")) then
		name = lead
	end
	return (string.gsub(name, "[%s%-]+", " "))
end

-- The Battle.net friends, each with the game accounts that run this game
-- now. battleTag is the account's lasting name; accountName may be a text
-- the client reads for the screen only, and bnetAccountID lasts a session.
local function battleNetFriends(out, characters)
	local total = answer("BNGetNumFriends")
	local program = Client.lookup("BNET_CLIENT_WOW") or "WoW"
	local project = Client.lookup("WOW_PROJECT_ID")
	for i = 1, type(total) == "number" and total or 0 do
		local account = answer("C_BattleNet.GetFriendAccountInfo", i)
		local tag = type(account) == "table" and text(account.battleTag)
		if tag then
			local f = { key = "B:" .. tag, name = string.match(tag, "^(.+)#%d+$") or tag, route = "BN", online = false,
				ids = {} }
			local n = answer("C_BattleNet.GetFriendNumGameAccounts", i)
			for j = 1, type(n) == "number" and n or 0 do
				local g = answer("C_BattleNet.GetFriendGameAccountInfo", i, j)
				local id = type(g) == "table" and Client.unsecret(g.gameAccountID)
				if type(id) == "number" and Client.unsecret(g.isOnline) == true and Client.unsecret(g.clientProgram) == program
					and Client.unsecret(g.wowProjectID) == project then
					f.ids[id] = true
					if not f.online then
						f.online, f.target = true, id
					end
					local guid = text(g.playerGuid)
					if guid then
						characters[guid] = true
					end
				end
			end
			out[#out + 1] = f
		end
	end
end

-- The characters on the friends list, but for those already in out as a
-- Battle.net friend's (characters: their GUIDs).
local function characterFriends(out, characters)
	if answer("C_FriendList.IsLegacyFriendSystemEnabled") == false then
		return
	end
	local total = answer("C_FriendList.GetNumFriends")
	for i = 1, type(total) == "number" and total or 0 do
		local info = answer("C_FriendList.GetFriendInfoByIndex", i)
		local name = type(info) == "table" and text(info.name)
		local guid = type(info) == "table" and text(info.guid)
		if name and guid and not characters[guid] then
			out[#out + 1] = { key = "C:" .. guid, name = name, route = "WHISPER", target = name,
				online = Client.unsecret(info.connected) == true, nameKey = Api.nameKey(name) }
		end
	end
end

-- The player's friends, Battle.net's first, on Forever: { key (lasts across
-- sessions), name, online (in this game now), route and target (what
-- Api.sendFriendData takes; no target while offline on Battle.net), then
-- ids (the game accounts Battle.net gives a message's sender as) or
-- nameKey (a whisper's sender, by Api.nameKey) }. A friend on both lists
-- counts once, as the Battle.net one.
function Api.friends()
	local out, characters = {}, {}
	if Client.key == "forever" then
		battleNetFriends(out, characters)
		characterFriends(out, characters)
	end
	return out
end

-- Asks the server for the friends list again: the client may hold none
-- until something asks.
function Api.refreshFriends()
	if answer("C_FriendList.IsLegacyFriendSystemEnabled") ~= false then
		answer("C_FriendList.ShowFriends")
	end
end

-- Whether the player shows as offline to their Battle.net friends; false
-- when the client does not say.
function Api.appearsOffline()
	local get = Client.getFunction("BNGetInfo")
	if not get then
		return false
	end
	local ok, _, _, id = pcall(get)
	id = ok and Client.unsecret(id) or nil
	local info = id ~= nil and answer("C_BattleNet.GetAccountInfoByID", id)
	return type(info) == "table" and Client.unsecret(info.appearOffline) == true
end

-- Runs fn once, seconds from now, on the client's timer. false when the
-- client has no timer or refuses the call: then fn never runs.
function Api.delay(seconds, fn)
	local after = Client.getFunction("C_Timer.After")
	if not after then
		return false
	end
	return (pcall(after, seconds, fn))
end

-- The server's clock in whole seconds, or nil.
function Api.serverTime()
	local fn = Client.getFunction("GetServerTime")
	if not fn then
		return nil
	end
	local ok, v = pcall(fn)
	v = ok and Client.unsecret(v) or nil
	if type(v) ~= "number" or v ~= v or v < 0 or v ~= floor(v) then
		return nil
	end
	return v
end

-- The day of server time t, as "15 Jan 2027" in the client's time zone,
-- or nil.
function Api.formatDate(t)
	local fn = Client.getFunction("date")
	if not fn then
		return nil
	end
	local ok, v = pcall(fn, "%d %b %Y", t)
	v = ok and Client.unsecret(v) or nil
	return type(v) == "string" and v or nil
end

-- The player's name and its second part (a surname or a realm), each a
-- string or nil.
function Api.playerName()
	local fn = Client.getFunction("UnitName")
	if not fn then
		return nil
	end
	local ok, name, second = pcall(fn, "player")
	if not ok then
		return nil
	end
	name, second = Client.unsecret(name), Client.unsecret(second)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	if type(second) ~= "string" or second == "" then
		second = nil
	end
	return name, second
end

-- Whether the player is in a guild; false when unknown.
function Api.inGuild()
	local fn = Client.getFunction("IsInGuild")
	if not fn then
		return false
	end
	local ok, v = pcall(fn)
	return ok and Client.unsecret(v) == true
end

-- The game's own number for the player's guild, as a string, or nil while
-- the client gives none.
function Api.guildClubId()
	local id = answer("C_Club.GetGuildClubId")
	if type(id) == "number" and id > 0 then
		return string.format("%.0f", id)
	end
	return type(id) == "string" and id ~= "" and id or nil
end

-- Whether the guild's roster lists name; nil when the client does not say.
function Api.guildMember(name)
	local is = answer("C_GuildInfo.MemberExistsByName", name)
	if type(is) == "boolean" then
		return is
	end
	return nil
end

-- Whether the player is in a party or raid of their own, not an instance
-- group; false when unknown.
function Api.inGroup()
	local fn = Client.getFunction("IsInGroup")
	local home = Client.lookup("LE_PARTY_CATEGORY_HOME")
	if not fn or home == nil then
		return false
	end
	local ok, v = pcall(fn, home)
	return ok and Client.unsecret(v) == true
end

-- Whether the client restricts chat sent by addons right now; true when
-- it cannot say.
function Api.chatRestricted()
	local fn = Client.getFunction("C_ChatInfo.InChatMessagingLockdown")
	if not fn then
		return true
	end
	local ok, v = pcall(fn)
	return not ok or Client.unsecret(v) ~= false
end

-- Registers the addon's category in the game's settings, on Forever only:
-- a checkbox, with def.spellSound a second one beside it, a dropdown, with
-- def.combat a second one, and with def.friends, def.guild and def.check2 a
-- checkbox each, in a vertical list. def = { name, check = { variable, label, tooltip, default, get,
-- set }, spellSound = (as check), choice = { variable, label, tooltip,
-- default, get, set, options = { { value, label }, ... } }, combat = (as
-- choice), friends = (as check), guild = (as check), check2 = (as check) }.
-- Returns the category's id, or nil when the client has no settings panel.
-- Raises when the panel refuses an argument.
function Api.registerSettings(def)
	if Client.key ~= "forever" then
		return nil
	end
	local S = Client.lookup("Settings")
	if type(S) ~= "table" then
		return nil
	end
	local category = S.RegisterVerticalLayoutCategory(def.name)
	local function checkbox(c)
		if c then
			local setting = S.RegisterProxySetting(category, c.variable, "boolean", c.label, c.default, c.get, c.set)
			S.CreateCheckbox(category, setting, c.tooltip)
		end
	end
	checkbox(def.check)
	checkbox(def.spellSound)
	local function dropdown(d)
		local setting = S.RegisterProxySetting(category, d.variable, "string", d.label, d.default, d.get, d.set)
		-- The options are built here, so a call that fails leaves no category;
		-- the panel then only reads them.
		local container = S.CreateControlTextContainer()
		for i = 1, #d.options do
			container:Add(d.options[i].value, d.options[i].label)
		end
		local data = container:GetData()
		S.CreateDropdown(category, setting, function()
			return data
		end, d.tooltip)
	end
	dropdown(def.choice)
	if def.combat then
		dropdown(def.combat)
	end
	checkbox(def.friends)
	checkbox(def.guild)
	checkbox(def.check2)
	S.RegisterAddOnCategory(category)
	return category:GetID()
end

-- Opens the game's settings at category id, on Forever only. false when
-- it cannot.
function Api.openSettings(id)
	if Client.key ~= "forever" or id == nil then
		return false
	end
	local open = Client.getFunction("Settings.OpenToCategory")
	if not open then
		return false
	end
	return (pcall(open, id))
end

-- A fresh run seed in 1 .. 2^31 - 2. Draws stay at 16 bits each: stock
-- Lua 5.1 overflows on ranges of 2^31, and the client's generator cannot be
-- seeded, so the seed is the only randomness that leaves this layer.
function Api.freshSeed()
	local random = math.random
	local hi, lo
	if random then
		hi = random(0, 32767)
		lo = random(0, 65535)
	else
		local t = floor(Api.profileMs() * 1000)
		hi = floor(t / 65536) % 32768
		lo = t % 65536
	end
	return (hi * 65536 + lo) % 2147483646 + 1
end
