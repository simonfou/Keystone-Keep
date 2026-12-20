local addonName, ns = ...

-- The version notice, on Forever only. A few seconds after the first
-- loading screen of a session, the addon tells the guild's copies of the
-- addon its version, in one addon message that no chat window shows. A
-- newer version heard from the guild is told to the player once per
-- session in their own chat window, and kept a few days so the next login
-- tells it again. An older version heard gets one reply with this
-- version, after a random delay, unless somebody answers first.
--
-- Bounds: every send goes through send(), which allows one per THROTTLE
-- seconds and is the only caller of Api.sendAddonVersion; a reply is
-- scheduled only for a version older than this one and carries this one;
-- one reply at most is pending; an equal version triggers nothing; a
-- newer one triggers only the local line; an older version heard within
-- ANSWERED seconds of an equal or newer one gets no reply, so a reply
-- that crosses an answer does not re-arm the reply that answer
-- cancelled. Off in the settings, nothing is sent, answered or shown.

local VersionCheck = {}
ns.VersionCheck = VersionCheck

VersionCheck.VARIABLE = "KEYSTONEKEEP_VERSION_NOTICE"
VersionCheck.LOGIN_DELAY = 5
VersionCheck.REPLY_MIN_MS = 1000
VersionCheck.REPLY_MAX_MS = 5000
VersionCheck.THROTTLE = 10
VersionCheck.ANSWERED = 10
VersionCheck.KEEP_SECONDS = 3 * 24 * 3600
VersionCheck.TEXT_MAX = 16
VersionCheck.A_MAX = 99
VersionCheck.B_MAX = 999
VersionCheck.C_MAX = 999

local KEY_A, KEY_B = 1000000, 1000

-- The version text's three numbers, or nil: digits and two dots, at most
-- TEXT_MAX characters, each number within its bound.
function VersionCheck.parse(text)
	if type(text) ~= "string" or #text > VersionCheck.TEXT_MAX then
		return nil
	end
	local a, b, c = string.match(text, "^(%d+)%.(%d+)%.(%d+)$")
	if not a then
		return nil
	end
	a, b, c = tonumber(a), tonumber(b), tonumber(c)
	if a > VersionCheck.A_MAX or b > VersionCheck.B_MAX or c > VersionCheck.C_MAX then
		return nil
	end
	return a, b, c
end

-- A number that orders versions as their three numbers do, or nil.
function VersionCheck.key(text)
	local a, b, c = VersionCheck.parse(text)
	if not a then
		return nil
	end
	return a * KEY_A + b * KEY_B + c
end

local function textOf(key)
	local a = math.floor(key / KEY_A)
	local b = math.floor((key - a * KEY_A) / KEY_B)
	return string.format("%.0f.%.0f.%.0f", a, b, key - a * KEY_A - b * KEY_B)
end

-- The leading "a.b.c" of the TOC's Version field ("0.1.0-dev" gives
-- "0.1.0"), or nil when the field does not open with one.
function VersionCheck.fromToc(field)
	if type(field) ~= "string" then
		return nil
	end
	local lead, rest = string.match(field, "^(%d+%.%d+%.%d+)(.*)$")
	if not lead or string.find(rest, "^%.") then
		return nil
	end
	local key = VersionCheck.key(lead)
	return key and textOf(key) or nil
end

local ownKey, ownText -- this copy's version, once read at ADDON_LOADED
local prefixOk = false -- the prefix is registered
local initDone = false
local entered = false -- the first loading screen of the session is past
local noticeShown = false -- the newer-version line was printed this session
local lastSend -- the GetTime of the last send attempted
local pending -- the token of the reply waiting on its timer, or nil
local answeredAt -- the GetTime of the last version heard equal or newer
local tokens = 0

local function settings()
	return ns.db and ns.db.settings
end

function VersionCheck.enabled()
	return ns.Client.key == "forever"
end

-- This copy's version text, or nil.
function VersionCheck.own()
	return ownText
end

-- On unless the player turned it off or that cannot be read: no saved
-- data, saved data that did not load this session, or another client
-- than Forever reads as off.
function VersionCheck.isOn()
	local s = settings()
	return VersionCheck.enabled() and ns.state.savedUnread == false and ns.state.dbNewer ~= true
		and type(s) == "table" and s.versionNotice == true
end

-- Whether the notice works now: on, a version of its own, its prefix
-- registered, and the settings panel that holds its switch registered.
local function active()
	return VersionCheck.isOn() and ownKey ~= nil and prefixOk and ns.Brag ~= nil and ns.Brag.panel ~= nil
end

function VersionCheck.setOn(on)
	if not VersionCheck.enabled() or type(on) ~= "boolean" then
		return false
	end
	local s = settings()
	if type(s) ~= "table" then
		return false
	end
	if on and (ns.state.savedUnread ~= false or ns.state.dbNewer) then
		return false
	end
	s.versionNotice = on
	if not on then
		pending = nil
	end
	if ns.Window then
		ns.Window.optionsChanged()
	end
	return true
end

local function reportError(err)
	ns.Api.reportError(tostring(err))
	return err
end

-- Runs fn(...) so that an error goes to the client's error handler and
-- never stops the caller.
local function guarded(fn, ...)
	local n, args = select("#", ...), { ... }
	xpcall(function()
		fn(unpack(args, 1, n))
	end, reportError)
end

-- The one way out: at most one attempt per THROTTLE seconds, whatever its
-- answer, and only while the notice is active, in a guild, with the chat
-- unrestricted. Any send answers what a pending reply would have said.
local function send()
	if not active() or not ns.Api.inGuild() or ns.Api.chatRestricted() then
		return false
	end
	local now = ns.Api.time()
	if lastSend and now - lastSend < VersionCheck.THROTTLE then
		return false
	end
	lastSend = now
	pending = nil
	return ns.Api.sendAddonVersion(ownText)
end

local function notify(newer)
	if noticeShown then
		return
	end
	noticeShown = true
	ns.Api.print(string.format(ns.L.VERSION_NEWER_FMT, newer, ownText))
end

-- The kept version's key while it is newer than this one and was heard
-- within KEEP_SECONDS of now, else nil.
local function keptKey(seen, now)
	local key = type(seen) == "table" and VersionCheck.key(seen.version)
	local at = type(seen) == "table" and seen.at
	if not key or key <= ownKey or type(at) ~= "number" or at ~= at or at > now
		or now - at > VersionCheck.KEEP_SECONDS then
		return nil
	end
	return key
end

-- Keeps key as the newest version heard, with the server's time; a kept
-- one that is newer and still fresh stays. Without a server clock
-- nothing is kept.
local function remember(key)
	local now = ns.Api.serverTime()
	local db = ns.db
	if not now or type(db) ~= "table" then
		return
	end
	local kept = keptKey(db.versionSeen, now)
	if kept and kept > key then
		return
	end
	db.versionSeen = { version = textOf(key), at = now }
end

-- At the first loading screen: the version kept from an earlier session
-- is told again while it is newer than this one and fresh; otherwise it
-- is dropped. Without a server clock it is left as it is.
local function recall()
	local db = ns.db
	local now = ns.Api.serverTime()
	if db.versionSeen == nil or not now then
		return
	end
	local key = keptKey(db.versionSeen, now)
	if not key then
		db.versionSeen = nil
		return
	end
	notify(textOf(key))
end

local function loginSend()
	send()
end

local function replyDue(token)
	if pending ~= token then
		return
	end
	pending = nil
	send()
end

-- One reply, after a random delay; none while one waits, and none
-- without a timer.
local function scheduleReply()
	if pending then
		return
	end
	tokens = tokens + 1
	local token = tokens
	local delay = math.random(VersionCheck.REPLY_MIN_MS, VersionCheck.REPLY_MAX_MS) / 1000
	pending = token
	if not ns.Api.delay(delay, function()
		guarded(replyDue, token)
	end) then
		pending = nil
	end
end

-- Whether sender names the player: the echo of their own message.
local function isSelf(sender)
	local name, second = ns.Api.playerName()
	if not name then
		return false
	end
	if sender == name then
		return true
	end
	return second ~= nil and (sender == name .. " " .. second or sender == name .. "-" .. second)
end

local function heard(prefix, text, channel, sender)
	local Client = ns.Client
	prefix, text = Client.unsecret(prefix), Client.unsecret(text)
	channel, sender = Client.unsecret(channel), Client.unsecret(sender)
	if prefix ~= ns.Api.ADDON_PREFIX or channel ~= "GUILD" or not active() then
		return
	end
	if type(sender) == "string" and isSelf(sender) then
		return
	end
	local key = VersionCheck.key(text)
	if not key then
		return
	end
	local now = ns.Api.time()
	if key >= ownKey then
		-- Somebody answered: a reply waiting says nothing more, and an
		-- older version heard within ANSWERED seconds counts as answered.
		pending = nil
		answeredAt = now
	end
	if key > ownKey then
		remember(key)
		notify(textOf(key))
	elseif key < ownKey and not (answeredAt and now - answeredAt < VersionCheck.ANSWERED) then
		scheduleReply()
	end
end

-- CHAT_MSG_ADDON, registered on Forever only. It fires for every addon's
-- messages: another prefix returns before anything is allocated.
function VersionCheck.onAddonMessage(prefix, text, channel, sender)
	if ns.Client.unsecret(prefix) ~= ns.Api.ADDON_PREFIX then
		return
	end
	guarded(heard, prefix, text, channel, sender)
end

local function enter()
	if entered or not VersionCheck.enabled() then
		return
	end
	entered = true
	if not active() then
		return
	end
	recall()
	ns.Api.delay(VersionCheck.LOGIN_DELAY, function()
		guarded(loginSend)
	end)
end

-- PLAYER_ENTERING_WORLD: the first one of the session only.
function VersionCheck.onEnteringWorld()
	guarded(enter)
end

-- ADDON_LOADED: reads this copy's version and registers the prefix, on
-- Forever, once per session.
function VersionCheck.init()
	if initDone or not VersionCheck.enabled() then
		return
	end
	initDone = true
	local key = VersionCheck.key(VersionCheck.fromToc(ns.Api.addonMetadata("Version")))
	ownKey = key
	ownText = key and textOf(key) or nil
	prefixOk = ns.Api.registerAddonPrefix()
end

if ns.events and VersionCheck.enabled() then
	ns.events.CHAT_MSG_ADDON = VersionCheck.onAddonMessage
end
