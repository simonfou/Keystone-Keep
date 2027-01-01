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

-- The highest keystone the class had won before a reset: the brag posts
-- only a win above it, so the guild never reads a "new best" from someone
-- who has done more. 0 when the player never reset.
function Brag.floor(class)
	local s = ns.db and ns.db.resetBest
	local n = type(s) == "table" and s[class]
	return type(n) == "number" and n or 0
end

function Brag.unreadSaved()
	return ns.state.savedUnread ~= false or ns.state.dbNewer == true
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

-- The last new best the game refused to post, for its run's victory screen;
-- sent once the button's line left.
local waiting

-- Tells the window that a setting changed, whichever control changed it.
-- With a line waiting, the end screen's button depends on the mute and the
-- channel too, so more than the options panel is drawn again.
local function changed()
	if not ns.Window then
		return
	end
	if waiting then
		ns.Window.refresh()
	else
		ns.Window.optionsChanged()
	end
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
	changed()
	if tell then
		if muted then
			-- Saved data that did not load is not the data the mute is saved
			-- into, so "saved at logout" would be untrue of it.
			ns.Api.print(Brag.unreadSaved() and L.BRAG_SAVED_UNREAD or L.MUTED_ON)
		elseif not Brag.panel then
			ns.Api.print(L.MUTED_OFF_NO_PANEL)
		else
			ns.Api.print(string.format(L.MUTED_OFF_FMT, Brag.channelLabel(Brag.channel())))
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
	changed()
	return true
end

-- Registers the category once per session, on Forever, with the version
-- notice's checkbox last. The mute's default is true: the panel's
-- Defaults button sets each setting to its default, so a reset can only
-- mute. A panel that refuses the registration leaves Brag.panel nil, and
-- nothing is posted and no version message sent.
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
	local combat = {}
	for i, choice in ipairs(ns.Fade.COMBAT_CHOICES) do
		combat[i] = { value = choice, label = ns.Fade.combatLabel(choice) }
	end
	local ok, id = pcall(ns.Api.registerSettings, {
		name = L.TITLE,
		check = {
			variable = Brag.MUTE_VARIABLE, label = L.SETTING_MUTE, tooltip = L.SETTING_MUTE_TIP, default = true,
			get = Brag.muted, set = function(v) Brag.setMuted(v) end,
		},
		spellSound = ns.Skin and {
			variable = ns.Skin.SOUND_VARIABLE, label = L.SETTING_SPELL_SOUND, tooltip = L.SETTING_SPELL_SOUND_TIP, default = true,
			get = ns.Skin.soundMuted, set = function(v) ns.Skin.setSoundMuted(v) end,
		} or nil,
		choice = {
			variable = Brag.CHANNEL_VARIABLE, label = L.SETTING_CHANNEL, tooltip = L.SETTING_CHANNEL_TIP,
			default = Brag.DEFAULT_CHANNEL, get = Brag.channel, set = function(v) Brag.setChannel(v) end,
			options = options,
		},
		combat = {
			variable = ns.Fade.COMBAT_VARIABLE, label = L.SETTING_COMBAT, tooltip = L.SETTING_COMBAT_TIP,
			default = ns.Fade.COMBAT_CHOICES[1], get = ns.Fade.combatChoice,
			set = function(v) ns.Fade.setCombatChoice(v) end, options = combat,
		},
		friends = ns.Friends.available() and {
			variable = ns.Friends.VARIABLE, label = L.SETTING_FRIENDS, tooltip = L.SETTING_FRIENDS_TIP, default = false,
			get = ns.Friends.isOn, set = function(v) ns.Friends.setOn(v) end,
		} or nil,
		guild = ns.Guild.available() and {
			variable = ns.Guild.VARIABLE, label = L.SETTING_GUILD, tooltip = L.SETTING_GUILD_TIP, default = true,
			get = ns.Guild.isOn, set = function(v) ns.Guild.setOn(v) end,
		} or nil,
		check2 = ns.VersionCheck and {
			variable = ns.VersionCheck.VARIABLE, label = L.SETTING_VERSION, tooltip = L.SETTING_VERSION_TIP, default = true,
			get = ns.VersionCheck.isOn, set = function(v) ns.VersionCheck.setOn(v) end,
		} or nil,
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

local sentLevel = {} -- [class] = the level last posted this session
local handledWorld -- the run whose end was last handled
local sending = false -- a send is in progress
local blocked = false -- the client blocked the send in progress
-- [channel] = true once the client refused a line there this session: no
-- line goes to it by itself again before the next login or /reload.
local refusedOn = {}

-- The line posted: plain text, no escape sequence.
function Brag.line(class, level)
	return string.format(ns.L.BRAG_LINE_FMT, level, ns.L["CLASS_" .. class])
end

-- ADDON_ACTION_FORBIDDEN and ADDON_ACTION_BLOCKED naming this addon:
-- either one during a send means the line did not leave.
function Brag.onRefused()
	if sending then
		blocked = true
	end
end

-- Whether the client took line on ch. The client's events arrive inside
-- the send, and its call can succeed for a line it blocked.
local function send(line, ch)
	sending, blocked = true, false
	local ok = ns.Api.sendChat(line, ch)
	sending = false
	if ok and not blocked then
		return true
	end
	refusedOn[ch] = true
	return false
end

-- Why ch cannot be sent to now, or nil.
local function unavailable(ch)
	if ch == "GUILD" and not ns.Api.inGuild() then
		return "noGuild"
	end
	if ch == "PARTY" and not ns.Api.inGroup() then
		return "noGroup"
	end
	if ns.Api.chatRestricted() then
		return "restricted"
	end
end

-- Why nothing was posted, or nil when the client took the line. The
-- guards run in this order: mute, new best (above the best before any
-- reset too), already handled, panel,
-- channel, restriction, a channel refused before. No channel stands in for
-- another.
local function post(world, class, level)
	if Brag.muted() then
		return "muted"
	end
	if type(world) ~= "table" or world.status ~= "won" or ns.Main.unranked then
		return "rank"
	end
	-- An invincible win keeps no best, so it neither reads nor sets the level
	-- posted: the next one posts too, and so does a real first best.
	local kept = not world.invincible
	if type(level) ~= "number" or handledWorld == world or (kept and (sentLevel[class] or 0) >= level)
		or Brag.floor(class) >= level then
		return "done"
	end
	if not Brag.panel then
		return "panel"
	end
	handledWorld = world
	local ch = Brag.channel()
	local why = unavailable(ch)
	if why then
		return why
	end
	if refusedOn[ch] or not send(Brag.line(class, level), ch) then
		waiting = { world = world, class = class, level = level, kept = kept }
		return "refused"
	end
	if kept then
		sentLevel[class] = level
	end
	return nil
end

-- Tells the player why post or the button sent nothing.
local function explain(why)
	local L = ns.L
	if why == "noGuild" then
		ns.Api.print(L.BRAG_NO_GUILD)
	elseif why == "noGroup" then
		ns.Api.print(L.BRAG_NO_GROUP)
	elseif why == "restricted" then
		ns.Api.print(L.BRAG_RESTRICTED)
	end
end

local function sent(ch)
	ns.Api.print(string.format(ns.L.BRAG_SENT_FMT, Brag.channelLabel(ch)))
end

-- Posts, then tells the player in their own chat frame what happened;
-- muted, it tells nothing.
local function handle(world, class, level)
	local why = post(world, class, level)
	if why == nil then
		sent(Brag.channel())
	elseif why == "refused" then
		ns.Api.print(string.format(ns.L.BRAG_REFUSED_FMT, Brag.channelLabel(Brag.channel())))
	else
		explain(why)
	end
end

-- The line refused at world's win, for its end screen's button, or nil.
function Brag.waiting(world)
	return waiting and waiting.world == world and not Brag.muted() and waiting or nil
end

-- The end screen's button: the click is the player's own act, which the
-- game asks for where it refuses a line an addon sends by itself.
function Brag.postWaiting()
	if not waiting or waiting.sent or Brag.muted() then
		return
	end
	local ch = Brag.channel()
	local why = unavailable(ch)
	if why then
		explain(why)
	elseif not send(Brag.line(waiting.class, waiting.level), ch) then
		ns.Api.print(string.format(ns.L.BRAG_CLICK_REFUSED_FMT, Brag.channelLabel(ch)))
	else
		if waiting.kept then
			sentLevel[waiting.class] = waiting.level
		end
		waiting.sent = true
		sent(ch)
		ns.Window.refresh()
	end
end

local function reportError(err)
	ns.Api.reportError(tostring(err))
	return err
end

-- Called by Main.onProgress when a won run raised the class's best to
-- level, or an invincible one would have. Never raises: an error is
-- handed to the client's error handler and the run's end goes on.
function Brag.onNewBest(world, class, level)
	local ok = xpcall(function()
		handle(world, class, level)
	end, reportError)
	if not ok then
		sending = false
	end
end
