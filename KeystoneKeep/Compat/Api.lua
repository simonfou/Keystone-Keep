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
	{ feature = "faction", path = "UnitFactionGroup" },
	{ feature = "race", path = "UnitRace" },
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

local timerFrame
local pending = {}
function Api.after(seconds, fn)
	local after = Client.getFunction("C_Timer.After")
	if after then
		after(seconds, fn)
		return
	end
	-- Fallback: run on the next frame regardless of the delay.
	pending[#pending + 1] = fn
	if not timerFrame then
		timerFrame = _G.CreateFrame("Frame")
		timerFrame:SetScript("OnUpdate", function(self)
			self:Hide()
			local n = #pending
			for i = 1, n do
				local f = pending[i]
				pending[i] = nil
				f()
			end
		end)
	end
	timerFrame:Show()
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

-- lines: { text, r, g, b } each, wrapped to the tooltip's width.
function Api.showTooltip(owner, title, lines)
	local tip = _G.GameTooltip
	if not tip then
		return
	end
	tip:SetOwner(owner, "ANCHOR_RIGHT")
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
