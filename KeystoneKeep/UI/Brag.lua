local addonName, ns = ...

-- The brag: one chat line when a run sets a new personal best (a win at a
-- keystone above the class's best), on the channel chosen in the game's
-- settings, unless the player muted it. On Forever only. Muted, nothing
-- is sent, and Api.sendChat checks the mute again before a line leaves.

local Brag = {}
ns.Brag = Brag

Brag.MUTE_VARIABLE = "KEYSTONEKEEP_BRAG_MUTED"
Brag.CHANNEL_VARIABLE = "KEYSTONEKEEP_BRAG_CHANNEL"
Brag.CHANNELS = { "GUILD", "PARTY", "SAY" }
Brag.DEFAULT_CHANNEL = "GUILD"

-- The settings category's id once registered. Nothing is posted without
-- it, so the switch that stops a post is always in the panel.
Brag.panel = nil
local registerTried = false

local function settings()
	return ns.db and ns.db.settings
end

function Brag.enabled()
	return ns.Client.key == "forever"
end

-- Muted unless the player unmuted it and that can be read: no saved data,
-- saved data that did not load this session, or another client than
-- Forever reads as muted.
function Brag.muted()
	local s = settings()
	return ns.state.savedUnread ~= false or ns.state.dbNewer == true or not Brag.enabled()
		or type(s) ~= "table" or s.bragMuted ~= false
end

function Brag.channel()
	local s = settings()
	local ch = s and s.bragChannel
	if ch == "GUILD" or ch == "PARTY" or ch == "SAY" then
		return ch
	end
	return Brag.DEFAULT_CHANNEL
end

function Brag.channelLabel(ch)
	local L = ns.L
	if ch == "PARTY" then
		return L.BRAG_PARTY
	elseif ch == "SAY" then
		return L.BRAG_SAY
	end
	return L.BRAG_GUILD
end

-- Sets the mute and, when tell is set (the slash commands), prints its
-- state. Unmuting is refused while the saved data did not load: the
-- value would land in data this session does not read.
function Brag.setMuted(muted, tell)
	local L = ns.L
	if not Brag.enabled() then
		if tell then
			ns.Api.print(L.BRAG_FOREVER_ONLY)
		end
		return false
	end
	local s = settings()
	if type(s) ~= "table" or type(muted) ~= "boolean" then
		return false
	end
	if not muted and (ns.state.savedUnread ~= false or ns.state.dbNewer) then
		if tell then
			ns.Api.print(L.BRAG_SAVED_UNREAD)
		end
		return false
	end
	s.bragMuted = muted
	if tell then
		if muted then
			ns.Api.print(L.MUTED_ON)
		else
			ns.Api.print(string.format(L.MUTED_OFF_FMT, Brag.channelLabel(Brag.channel())))
			if not Brag.panel then
				ns.Api.print(L.SETTINGS_MISSING)
			end
		end
	end
	return true
end

function Brag.setChannel(ch)
	local s = settings()
	if type(s) ~= "table" or (ch ~= "GUILD" and ch ~= "PARTY" and ch ~= "SAY") then
		return false
	end
	s.bragChannel = ch
	return true
end

-- Registers the category once per session, on Forever. The mute's
-- default is true: the panel's Defaults button sets each setting to its
-- default, so a reset can only mute. A panel that refuses the
-- registration leaves Brag.panel nil, and nothing is posted.
function Brag.registerSettings()
	if registerTried or not Brag.enabled() then
		return Brag.panel ~= nil
	end
	registerTried = true
	local L = ns.L
	local options = {}
	for i = 1, #Brag.CHANNELS do
		options[i] = { value = Brag.CHANNELS[i], label = Brag.channelLabel(Brag.CHANNELS[i]) }
	end
	local ok, id = pcall(ns.Api.registerSettings, {
		name = L.TITLE,
		check = {
			variable = Brag.MUTE_VARIABLE, label = L.SETTING_MUTE, tooltip = L.SETTING_MUTE_TIP, default = true,
			get = Brag.muted, set = function(v) Brag.setMuted(v) end,
		},
		choice = {
			variable = Brag.CHANNEL_VARIABLE, label = L.SETTING_CHANNEL, tooltip = L.SETTING_CHANNEL_TIP,
			default = Brag.DEFAULT_CHANNEL, get = Brag.channel, set = function(v) Brag.setChannel(v) end,
			options = options,
		},
	})
	Brag.panel = ok and id or nil
	return Brag.panel ~= nil
end

function Brag.openSettings()
	local L = ns.L
	if not Brag.enabled() then
		ns.Api.print(L.BRAG_FOREVER_ONLY)
	elseif ns.Api.inCombat() then
		ns.Api.print(L.SETTINGS_IN_COMBAT)
	elseif not Brag.panel then
		ns.Api.print(L.SETTINGS_MISSING)
	elseif not ns.Api.openSettings(Brag.panel) then
		ns.Api.print(L.SETTINGS_OPEN_FAILED)
	end
end
