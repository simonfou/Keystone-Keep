local addonName, ns = ...

-- Friends' best scores, on Forever only: the exchange behind the
-- Leaderboard's Friends page (docs/design.md, section 9). Opening the
-- Leaderboard asks each friend in the game for theirs; a friend's copy
-- answers with the runs themselves, its player's best win and best
-- Endless run, and sends one again when a run beats it. A run received
-- waits in the saved data until the Leaderboard has played it again: only
-- that says whether the score is real.
--
-- Two messages, each opening with PROTOCOL:
--   A                    send me your best runs
--   R<kind><i>/<n>:<...> part i of the n of a run's record (Sim.Records);
--                        kind is W (best win) or E (best Endless). 0/0
--                        stands for no such run
--
-- Bounds: nothing is sent, answered, kept or shown while the setting is
-- off, which it is until the player turns it on. Only a friend's messages
-- are read and only a friend is written to. An ask is answered once per
-- ANSWER_AGAIN seconds a friend, a friend asked once an opening and never
-- twice within ASK_AGAIN seconds, so no exchange of messages feeds
-- itself. Every send goes through one queue, BURST messages at once then
-- one a second, whose messages are dropped after EXPIRE seconds. A record
-- longer than TEXT_MAX, longer to play again than TICK_MAX or not of its
-- kind is not taken.

local Friends = {}
ns.Friends = Friends

-- Whether two players have seen the exchange work between two clients in
-- game. A released copy has no exchange, and shows nothing of it, until
-- this is true; a development copy has it, to run that test.
Friends.TESTED = false

Friends.VARIABLE = "KEYSTONEKEEP_FRIEND_SCORES"
Friends.PROTOCOL = "1"
Friends.ASK_AGAIN = 60
Friends.ANSWER_AGAIN = 10
Friends.BURST = 8
Friends.EXPIRE = 120
Friends.KEPT_MAX = 50
Friends.TEXT_MAX = 8000
Friends.TICK_MAX = 200000
-- A message holds 255 bytes, its head included.
Friends.CHUNK = 240

local QUEUE_MAX = 400
local PARTS_MAX = math.ceil(Friends.TEXT_MAX / Friends.CHUNK)
-- How old the friends list may be, in seconds: while the Leaderboard
-- shows, and when a message comes from nobody on it.
local LIST_AGE, LIST_AGE_UNKNOWN = 5, 2
local KIND = { W = "best", E = "endless" }
local NONE = {}

local prefixOk = false
local list, listAt -- Api.friends as last read, and when
local kept -- Friends.kept's answer, nil until built again
local changed = false -- what the Leaderboard shows changed
local queue = {} -- messages waiting: { id, text, friend, at }
local tokens, tokensAt = Friends.BURST, 0
local pumping = false -- a timer will send what waits
local openedAt -- when the Leaderboard last opened
local askedAt, answeredAt = {}, {} -- by friend's key
local wants = {} -- friends to ask again: they came after the last ask
local met = {} -- friends who sent anything this session
local got = {} -- friends whose scores came this session
local parts = {} -- records coming in, by friend's key and kind
local count = { sent = 0, heard = 0, last = nil }

function Friends.available()
	return ns.Client.key == "forever" and (ns.dev or Friends.TESTED)
end

-- On only when the player turned it on: no saved data, saved data that
-- did not load this session, or a copy without the exchange reads as off.
function Friends.isOn()
	local s = ns.db and ns.db.settings
	return Friends.available() and ns.state.savedUnread == false and ns.state.dbNewer ~= true
		and type(s) == "table" and s.friendScores == true
end

local function active()
	return Friends.isOn() and prefixOk
end

function Friends.setOn(on)
	local s = ns.db and ns.db.settings
	if not Friends.available() or type(on) ~= "boolean" or type(s) ~= "table" then
		return false
	end
	if on and (ns.state.savedUnread ~= false or ns.state.dbNewer) then
		return false
	end
	s.friendScores = on
	kept, changed = nil, true
	if on then
		-- The game's own checkbox may turn it on over an open Leaderboard.
		Friends.opened()
	else
		queue, parts, wants, askedAt = {}, {}, {}, {}
	end
	if ns.Window then
		ns.Window.optionsChanged()
	end
	return true
end

-- The friends, read again when the list is older than age seconds.
local function friends(age)
	local now = ns.Api.time()
	if not list or now - listAt >= age then
		local n = list and #list
		list, listAt = ns.Api.friends(), now
		kept = nil
		changed = changed or #list ~= n
	end
	return list
end

-- The queue ----------------------------------------------------------------

local function drop(id)
	for i = #queue, 1, -1 do
		if queue[i].id == id then
			table.remove(queue, i)
		end
	end
end

local pump

local function pumpLater()
	if not pumping and queue[1] then
		pumping = ns.Api.delay(1, function()
			pumping = false
			ns.Api.guarded(pump)
		end)
	end
end

-- Sends what waits, as far as the allowance goes. A message the client
-- holds back waits and spends the allowance; one it refuses takes the rest
-- of its record with it.
function pump()
	if not active() or ns.Api.appearsOffline() then
		queue = {}
		return
	end
	local now = ns.Api.time()
	tokens = math.min(Friends.BURST, tokens + math.max(0, now - tokensAt))
	tokensAt = now
	while queue[1] do
		local m = queue[1]
		if now - m.at > Friends.EXPIRE then
			drop(m.id)
		elseif tokens < 1 or ns.Api.chatRestricted() then
			break
		else
			local result, code = ns.Api.sendFriendData(m.text, m.friend.route, m.friend.target)
			count.last = code == nil and result or tostring(code)
			if result == "sent" then
				tokens = tokens - 1
				count.sent = count.sent + 1
				table.remove(queue, 1)
			elseif result == "wait" then
				tokens = 0
			else
				drop(m.id)
			end
		end
	end
	pumpLater()
end

local function push(f, id, text)
	if f.target ~= nil and #queue < QUEUE_MAX then
		queue[#queue + 1] = { id = f.key .. id, text = Friends.PROTOCOL .. text, friend = f, at = ns.Api.time() }
	end
end

-- Queues the player's best run of a kind for friend f, in place of what
-- still waited of the one before.
local function pushBest(f, letter)
	local entry = ns.Leaderboard.best(KIND[letter])
	local s = entry and entry.s
	drop(f.key .. letter)
	if not s then
		push(f, letter, "R" .. letter .. "0/0:")
	elseif #s <= Friends.TEXT_MAX then
		local n = math.ceil(#s / Friends.CHUNK)
		for i = 1, n do
			push(f, letter, string.format("R%s%.0f/%.0f:%s", letter, i, n,
				string.sub(s, (i - 1) * Friends.CHUNK + 1, i * Friends.CHUNK)))
		end
	end
end

-- What was received --------------------------------------------------------

-- The saved scores, whatever the saved data held: { [friend's key] =
-- { name, at (the server's time they were last heard), best, endless } },
-- the last two { s = record, verdict } as Sim.Records keeps the player's
-- own, or nil for no such run. A malformed friend or run is dropped, not
-- set aside: the friend sends it again.
function Friends.load(t)
	local out = {}
	local function run(e)
		if type(e) ~= "table" or type(e.s) ~= "string" or #e.s > Friends.TEXT_MAX then
			return nil
		end
		local Records = ns.Sim.Records
		local known = e.verdict == Records.VERIFIED or e.verdict == Records.DIFFERS
		return { s = e.s, verdict = known and e.verdict or nil }
	end
	for key, f in pairs(type(t) == "table" and t or {}) do
		if type(key) == "string" and type(f) == "table" and type(f.name) == "string" then
			local at = type(f.at) == "number" and f.at == f.at and f.at or 0
			out[key] = { name = f.name, at = at, best = run(f.best), endless = run(f.endless) }
		end
	end
	return out
end

-- The saved scores of friend f, made on first use. Past KEPT_MAX friends,
-- the one heard the longest ago goes.
local function scoresOf(f)
	local all = ns.db.friends
	local mine = all[f.key]
	if not mine then
		local n, oldest = 0, nil
		for key, other in pairs(all) do
			n = n + 1
			if not oldest or other.at < all[oldest].at or (other.at == all[oldest].at and key < oldest) then
				oldest = key
			end
		end
		if n >= Friends.KEPT_MAX then
			all[oldest] = nil
		end
		mine = {}
		all[f.key] = mine
	end
	mine.name, mine.at = f.name, ns.Api.serverTime() or 0
	return mine
end

-- Whether a friend's record may take its place on the Leaderboard: of its
-- kind, of a class this copy has, and no longer to play again than an
-- honest run.
local function sound(s, kind)
	local Records = ns.Sim.Records
	local r = Records.decode(s)
	if not r or r.tick > Friends.TICK_MAX then
		return false
	end
	if kind == "best" and r.status ~= "won" or kind == "endless" and not Records.isEndless(r) then
		return false
	end
	for _, class in ipairs(ns.Main.classes()) do
		if class == r.class then
			return true
		end
	end
	return false
end

-- Takes friend f's run of a kind, nil for none. The run already held
-- keeps its verdict, so each plays again once.
local function take(f, kind, s)
	if s and not sound(s, kind) then
		return
	end
	local mine = scoresOf(f)
	local held = mine[kind]
	if not s then
		mine[kind] = nil
	elseif not held or held.s ~= s then
		mine[kind] = { s = s }
	end
	got[f.key] = true
	kept, changed = nil, true
end

-- Part i of n of a record: the parts come in order, or the record is
-- given up until its first part comes again.
local function takePart(f, letter, i, n, text)
	local id = f.key .. letter
	if n == 0 then
		parts[id] = nil
		return take(f, KIND[letter], nil)
	end
	local p = parts[id]
	if i == 1 then
		p = { n = n, i = 0 }
	end
	parts[id] = nil
	if not p or n > PARTS_MAX or p.n ~= n or i ~= p.i + 1 then
		return
	end
	p.i, p[i] = i, text
	if i < n then
		parts[id] = p
	else
		take(f, KIND[letter], table.concat(p))
	end
end

local function asked(f)
	local now = ns.Api.time()
	local last = answeredAt[f.key]
	if last and now - last < Friends.ANSWER_AGAIN then
		return
	end
	answeredAt[f.key] = now
	-- Whoever asks has the exchange on by now, and may not have when this
	-- copy asked them.
	if not got[f.key] then
		wants[f.key] = true
	end
	pushBest(f, "W")
	pushBest(f, "E")
	pump()
end

local function heard(f, text)
	local head, rest = string.match(text, "^" .. Friends.PROTOCOL .. "(%u)(.*)$")
	if not head then
		return
	end
	count.heard = count.heard + 1
	met[f.key] = true
	if head == "A" then
		asked(f)
	elseif head == "R" then
		local letter, i, n, part = string.match(rest, "^(%u)(%d%d?)/(%d%d?):(.*)$")
		if KIND[letter] then
			takePart(f, letter, tonumber(i), tonumber(n), part)
		end
	end
end

-- The friend a message came from: field is ids or nameKey. A list that
-- does not hold them may be old.
local function sender(field, who)
	for _, age in ipairs({ math.huge, LIST_AGE_UNKNOWN }) do
		for _, f in ipairs(friends(age)) do
			local v = f[field]
			if v == who or type(v) == "table" and v[who] then
				return f
			end
		end
	end
	return nil
end

local function onWhisper(text, channel, from)
	local Client = ns.Client
	text, channel, from = Client.unsecret(text), Client.unsecret(channel), ns.Api.nameKey(from)
	if channel ~= "WHISPER" or type(text) ~= "string" or not from or not active() then
		return
	end
	local f = sender("nameKey", from)
	if f then
		heard(f, text)
	end
end

local function onBattleNet(text, from)
	local Client = ns.Client
	text, from = Client.unsecret(text), Client.unsecret(from)
	if type(text) ~= "string" or type(from) ~= "number" or not active() then
		return
	end
	local f = sender("ids", from)
	if f then
		-- A friend may run the game twice: the answer goes where the
		-- question came from.
		f.target = from
		heard(f, text)
	end
end

-- CHAT_MSG_ADDON and BN_CHAT_MSG_ADDON. Both fire for every addon's
-- messages: another prefix returns before anything is allocated.
function Friends.onAddonMessage(prefix, text, channel, from)
	if ns.Client.unsecret(prefix) == ns.Api.FRIENDS_PREFIX then
		ns.Api.guarded(onWhisper, text, channel, from)
	end
end

function Friends.onGameData(prefix, text, _, from)
	if ns.Client.unsecret(prefix) == ns.Api.FRIENDS_PREFIX then
		ns.Api.guarded(onBattleNet, text, from)
	end
end

-- The Leaderboard's side ---------------------------------------------------

-- The Leaderboard shows: its friends are asked, by the updates to come.
function Friends.opened()
	if active() then
		openedAt = ns.Api.time()
		ns.Api.refreshFriends()
	end
end

local function due(f, now)
	local last = askedAt[f.key]
	if not f.online then
		return false
	elseif not last then
		return true
	elseif wants[f.key] then
		return now - last >= Friends.ANSWER_AGAIN
	end
	return last < openedAt and now - last >= Friends.ASK_AGAIN
end

-- A frame of the Leaderboard: asks the friends in the game that this
-- opening has not asked yet. Returns true when what the Friends page shows
-- changed.
local nextLook = 0
function Friends.update()
	local now = ns.Api.time()
	if active() and openedAt and now >= nextLook and not ns.Api.appearsOffline() then
		nextLook = now + 1
		for _, f in ipairs(friends(LIST_AGE)) do
			if due(f, now) then
				askedAt[f.key], wants[f.key] = now, nil
				push(f, "A", "A")
			end
		end
		pump()
	end
	local was = changed
	changed = false
	return was
end

-- A run became the player's best of its kind: "best" or "endless". It goes
-- to the friends in the game who take part, those heard from this session
-- or whose scores are kept.
local function sendBest(letter)
	if not active() or ns.Api.appearsOffline() then
		return
	end
	for _, f in ipairs(friends(LIST_AGE)) do
		if f.online and (met[f.key] or ns.db.friends[f.key]) then
			pushBest(f, letter)
		end
	end
	pump()
end

function Friends.onNewBest(kind)
	ns.Api.guarded(sendBest, kind == "endless" and "E" or "W")
end

-- The kept scores of the friends the player has now, as { key, name,
-- best, endless } in the friends list's order; none while the exchange is
-- off. Somebody no longer a friend is not shown.
function Friends.kept()
	if not Friends.isOn() then
		return NONE
	end
	local now = friends(math.huge)
	if not kept then
		kept = {}
		for _, f in ipairs(now) do
			local mine = ns.db.friends[f.key]
			if mine then
				kept[#kept + 1] = { key = f.key, name = f.name, best = mine.best, endless = mine.endless }
			end
		end
	end
	return kept
end

-- The saved run of a kind kept for friend key, or nil.
function Friends.entry(key, kind)
	local mine = Friends.isOn() and ns.db.friends[key]
	return mine and mine[kind] or nil
end

-- For /kk state: friends in the game now, how many of them answered this
-- session, the messages sent and heard, and the client's last answer to a
-- send.
function Friends.status()
	local online, answered = 0, 0
	for _, f in ipairs(Friends.isOn() and friends(LIST_AGE) or NONE) do
		if f.online then
			online = online + 1
			answered = answered + (got[f.key] and 1 or 0)
		end
	end
	return online, answered, count.sent, count.heard, count.last
end

-- ADDON_LOADED: registers the prefix.
function Friends.init()
	if Friends.available() and not prefixOk then
		prefixOk = ns.Api.registerAddonPrefix(ns.Api.FRIENDS_PREFIX)
	end
end

if ns.events and Friends.available() then
	local version = ns.VersionCheck.onAddonMessage
	ns.events.CHAT_MSG_ADDON = function(prefix, text, channel, from)
		version(prefix, text, channel, from)
		Friends.onAddonMessage(prefix, text, channel, from)
	end
	ns.events.BN_CHAT_MSG_ADDON = Friends.onGameData
end
