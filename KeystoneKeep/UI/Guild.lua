local addonName, ns = ...

-- The guild's best scores, on Forever only: the exchange behind the
-- Leaderboard's Guild page (docs/design.md, section 9). Unlike a friend's,
-- a guild member's run never travels and is never played again: each copy
-- plays its own best win and best Endless run again once, and sends the
-- scores alone, on the guild channel.
--
-- Two messages, each opening with PROTOCOL:
--   A                        send me your scores
--   S;<number>;<win>;<run>   the scores: <win> is rules,class,keystone,hash
--                            of the best win, <run> is
--                            rules,class,keystone,wave,hash of the best
--                            Endless run, each "-" for none
-- <number> is the sender's account as this guild knows it: rows of two
-- characters with one number are one player, and two guilds get two numbers.
--
-- Bounds: nothing is sent, answered, kept or shown while the setting is
-- off. A copy sends once a login (or on joining a guild), once for a new
-- best, and answers an ask at most once in ANSWER_AGAIN seconds. Scores
-- are saved per guild, KEPT_MAX members in each of CLUBS_MAX guilds, for
-- KEEP_SECONDS without news. While the client does not name the guild,
-- nothing is sent and what is heard stays in memory.

local Guild = {}
ns.Guild = Guild

Guild.VARIABLE = "KEYSTONEKEEP_GUILD_SCORES"
Guild.PROTOCOL = "1"
Guild.KEPT_MAX = 200
Guild.CLUBS_MAX = 5
Guild.KEEP_SECONDS = 30 * 24 * 3600
Guild.LOGIN_DELAY_MAX = 10
Guild.ANSWER_DELAY_MAX = 3
Guild.ANSWER_AGAIN = 60
Guild.ASK_AGAIN = 60
Guild.ANSWERED_AGAIN = 300
Guild.TEXT_MAX = 120
Guild.WAVE_MAX = 50

-- Seconds between two looks while nothing is being checked.
local STEP = 0.25
local NUMBER_PRIME = 67108859

local prefixOk = false
local frame
local club -- the guild last seen: nil not yet known, false none
local held = {} -- rows heard while the client does not name the guild
local myName -- this character as the guild channel writes it
local sendWanted, sendDelay, sendAt = false, 0, nil
local answerAt, answeredAt, askHeardAt, answerHeardAt
local askWanted, askedAt = false, nil
local nextLook = 0
local playing = false -- a check is under way: look every frame
local changed = false
local count = { sent = 0, heard = 0, last = nil }
local parsed = setmetatable({}, { __mode = "k" })
local rowsNow -- set below put, which it calls

function Guild.available()
	return ns.Client.key == "forever"
end

-- On unless the player turned it off; no saved data, or saved data that did
-- not load this session, reads as off.
function Guild.isOn()
	local s = ns.db and ns.db.settings
	return Guild.available() and ns.state.savedUnread == false and ns.state.dbNewer ~= true
		and type(s) == "table" and s.guildScores == true
end

local function active()
	return Guild.isOn() and prefixOk
end

local function forget()
	held, sendAt, answerAt, answeredAt, askHeardAt, answerHeardAt, askedAt = {}, nil, nil, nil, nil, nil, nil
	changed = true
end

-- A random wait of up to max seconds, so that a guild's copies do not all
-- send at once.
local function spread(max)
	return math.random(0, max * 1000) / 1000
end

local function wantSend(delayMax)
	sendWanted, sendDelay, sendAt = true, spread(delayMax), nil
end

function Guild.setOn(on)
	local s = ns.db and ns.db.settings
	if not Guild.available() or type(on) ~= "boolean" or type(s) ~= "table" then
		return false
	end
	if on and (ns.state.savedUnread ~= false or ns.state.dbNewer) then
		return false
	end
	local was = s.guildScores
	s.guildScores = on
	forget()
	if not on then
		sendWanted, askWanted = false, false
	elseif was ~= true then
		wantSend(0)
		Guild.opened()
	end
	if ns.Window then
		ns.Window.optionsChanged()
	end
	return true
end

-- What a message says ------------------------------------------------------

local function whole(text, min, max)
	local n = #text <= 20 and string.match(text, "^%-?%d+$") and tonumber(text)
	return n and n >= min and n <= max and n or nil
end

local function knownClass(class)
	for _, c in ipairs(ns.Main.classes()) do
		if c == class then
			return true
		end
	end
	return false
end

local function parseRun(text, endless)
	local fields = {}
	for field in string.gmatch(text .. ",", "([^,]*),") do
		fields[#fields + 1] = field
	end
	if #fields ~= (endless and 5 or 4) then
		return nil
	end
	local run = {
		sim = whole(fields[1], 1, 1000000),
		class = knownClass(fields[2]) and fields[2] or nil,
		keystone = whole(fields[3], 1, ns.Sim.Defs.KEYSTONE_MAX),
		hash = whole(fields[#fields], -2 ^ 53, 2 ^ 53),
	}
	if endless then
		run.wave = whole(fields[4], 0, Guild.WAVE_MAX)
	end
	if run.sim and run.class and run.keystone and run.hash and (not endless or run.wave) then
		return run
	end
	return nil
end

-- { number, best, endless } of a scores message, or nil for anything else.
function Guild.parse(text)
	if type(text) ~= "string" or #text > Guild.TEXT_MAX then
		return nil
	end
	local number, win, run = string.match(text, "^" .. Guild.PROTOCOL .. "S;(%d+);([^;]+);([^;]+)$")
	number = number and whole(number, 0, NUMBER_PRIME)
	if not number then
		return nil
	end
	local out = { number = number }
	if win ~= "-" then
		out.best = parseRun(win, false)
		if not out.best then
			return nil
		end
	end
	if run ~= "-" then
		out.endless = parseRun(run, true)
		if not out.endless then
			return nil
		end
	end
	return out
end

local function read(row)
	local m = parsed[row]
	if m == nil then
		m = Guild.parse(row.m) or false
		parsed[row] = m
	end
	return m or nil
end

-- The saved data -----------------------------------------------------------

local function time(v)
	return type(v) == "number" and v >= 0 and v < math.huge and v or 0
end

-- The saved guilds, whatever the saved data held: { a, b (the account's
-- two secrets), clubs = { [guild] = { used, rows = { [member's key] =
-- { n (name as heard), at, m (the message) } } } } }.
function Guild.load(t)
	t = type(t) == "table" and t or {}
	local out = { clubs = {} }
	if type(t.a) == "number" and type(t.b) == "number" then
		out.a, out.b = t.a, t.b
	end
	for id, c in pairs(type(t.clubs) == "table" and t.clubs or {}) do
		if type(id) == "string" and type(c) == "table" and type(c.rows) == "table" then
			local rows = {}
			for key, row in pairs(c.rows) do
				if type(key) == "string" and type(row) == "table" and type(row.n) == "string" and type(row.m) == "string"
					and #row.m <= Guild.TEXT_MAX then
					rows[key] = { n = row.n, at = time(row.at), m = row.m }
				end
			end
			out.clubs[id] = { used = time(c.used), rows = rows }
		end
	end
	return out
end

local function stale(row, now)
	return now and row.at > 0 and now - row.at > Guild.KEEP_SECONDS
end

-- Drops the stale rows, then the longest unheard past KEPT_MAX.
local function trim(rows)
	local now = ns.Api.serverTime()
	while true do
		local n, oldest = 0, nil
		for key, row in pairs(rows) do
			if stale(row, now) then
				rows[key] = nil
			else
				n = n + 1
				if not oldest or row.at < rows[oldest].at or (row.at == rows[oldest].at and key < oldest) then
					oldest = key
				end
			end
		end
		if n <= Guild.KEPT_MAX then
			return
		end
		rows[oldest] = nil
	end
end

local function savedClub(id)
	local clubs = ns.db.guild.clubs
	local mine = clubs[id]
	if not mine then
		mine = { used = 0, rows = {} }
		clubs[id] = mine
	end
	mine.used = ns.Api.serverTime() or mine.used
	local n, oldest = 0, nil
	for other, c in pairs(clubs) do
		n = n + 1
		if other ~= id and (not oldest or c.used < clubs[oldest].used) then
			oldest = other
		end
	end
	if n > Guild.CLUBS_MAX then
		clubs[oldest] = nil
	end
	return mine
end

-- Reads which guild the character is in, and drops what was meant for
-- another. Returns its number, nil when unknown or in none.
local function sync()
	if not ns.Api.inGuild() then
		if club ~= false then
			forget()
		end
		club = false
		return nil
	end
	local id = ns.Api.guildClubId()
	if id and id ~= club then
		if club then
			forget()
		end
		if club ~= nil then
			wantSend(Guild.LOGIN_DELAY_MAX)
		end
		club, changed = id, true
	end
	return id
end

-- The player ---------------------------------------------------------------

-- The account's number as guild id knows it. Squaring keeps two guilds'
-- numbers from being matched by arithmetic on their ids.
local function numberFor(id)
	local g = ns.db.guild
	if not g.a then
		g.a, g.b = ns.Api.freshSeed(), ns.Api.freshSeed()
	end
	local x = g.a % NUMBER_PRIME
	for i = 1, #id do
		x = (x * x + g.b % NUMBER_PRIME + string.byte(id, i)) % NUMBER_PRIME
	end
	return x
end

local function selfKey()
	local name, second = ns.Api.playerName()
	return name and ns.Api.nameKey(second and (name .. "-" .. second) or name)
end

-- The player's best run of a kind as it is sent: only one a replay of this
-- copy's verified, with its values read from the record itself.
local function ownRun(kind)
	local entry, r = ns.Leaderboard.best(kind)
	if not entry or entry.verdict ~= ns.Sim.Records.VERIFIED then
		return nil
	end
	return r
end

local function message(id)
	local win, run = ownRun("best"), ownRun("endless")
	return string.format("%sS;%.0f;%s;%s", Guild.PROTOCOL, numberFor(id),
		win and string.format("%.0f,%s,%.0f,%.0f", win.sim, win.class, win.keystone, win.hash) or "-",
		run and string.format("%.0f,%s,%.0f,%.0f,%.0f", run.sim, run.class, run.keystone,
			math.min(run.wave, Guild.WAVE_MAX), run.hash) or "-")
end

-- Sending ------------------------------------------------------------------

local function send(text)
	if ns.Api.chatRestricted() then
		return "wait"
	end
	local result, code = ns.Api.sendGuildData(text)
	count.last = code == nil and result or tostring(code)
	if result == "sent" then
		count.sent = count.sent + 1
	end
	return result
end

local function panelShows()
	local p = ns.Panels and ns.Panels.frames and ns.Panels.frames.records
	return p ~= nil and p:IsVisible()
end

local function ask(now)
	if askedAt and now - askedAt < Guild.ASK_AGAIN
		or answerHeardAt and now - answerHeardAt < Guild.ANSWERED_AGAIN then
		askWanted = false
		return
	end
	local result = send(Guild.PROTOCOL .. "A")
	if result ~= "wait" then
		askWanted, askedAt, askHeardAt = false, now, now
	end
end

-- Asked before the guarded call, which allocates.
local function due()
	return active() and (playing or ns.Api.time() >= nextLook)
end

local function update()
	local now = ns.Api.time()
	nextLook, playing = now + STEP, false
	local id = sync()
	if not id or ns.Api.appearsOffline() then
		return
	end
	rowsNow()
	if askWanted then
		ask(now)
	end
	if not (sendWanted or answerAt) then
		return
	end
	if ns.Leaderboard.unchecked() then
		-- Nothing plays in combat, so there is no frame to ask for.
		playing = not ns.state.inCombat
		-- The Leaderboard's own frame plays it while it shows.
		if not panelShows() then
			ns.Leaderboard.update(true)
		end
		return
	end
	if sendWanted and not sendAt then
		sendAt = now + sendDelay
	end
	local answering = answerAt and now >= answerAt
	if answering or (sendAt and now >= sendAt) then
		local result = send(message(id))
		if result == "wait" then
			return
		end
		-- One message serves the login, the new best and whoever asked.
		if answerAt then
			answeredAt = now
		end
		sendWanted, sendAt, answerAt = false, nil, nil
	end
end

-- Hearing ------------------------------------------------------------------

local function shares(a, b)
	return a ~= nil and b ~= nil and a.hash == b.hash
end

-- Puts a member's row in rows: one row a player, and one a run, whoever
-- sent it first. A row with no run drops the player's; held keeps it, to
-- drop the saved one once the guild is named.
local function put(rows, key, row)
	local m = read(row)
	if not m then
		return
	end
	if m.best or m.endless then
		if shares(m.best, ownRun("best")) or shares(m.endless, ownRun("endless")) then
			return
		end
		for other, there in pairs(rows) do
			local o = read(there)
			if other ~= key and o and o.number ~= m.number
				and (shares(m.best, o.best) or shares(m.endless, o.endless)) then
				return
			end
		end
	end
	for other, there in pairs(rows) do
		local o = read(there)
		if o and o.number == m.number then
			rows[other] = nil
		end
	end
	rows[key] = (m.best or m.endless or rows == held) and row or nil
	trim(rows)
	changed = true
end

-- The rows of the guild the character is in now: saved under its number,
-- in memory while the client does not give one.
function rowsNow()
	local id = ns.Api.guildClubId()
	if not id then
		return held, nil
	end
	local rows = savedClub(id).rows
	for key, row in pairs(held) do
		held[key] = nil
		put(rows, key, row)
	end
	return rows, id
end

local function take(key, name, text)
	put(rowsNow(), key, { n = name, at = ns.Api.serverTime() or 0, m = text })
end

local function heard(text, channel, from)
	local Client = ns.Client
	text, channel, from = Client.unsecret(text), Client.unsecret(channel), Client.unsecret(from)
	local key = ns.Api.nameKey(from)
	if channel ~= "GUILD" or type(text) ~= "string" or not key or not active() or not ns.Api.inGuild() then
		return
	end
	local id = sync()
	local own = key == selfKey()
	if text == Guild.PROTOCOL .. "A" then
		count.heard = count.heard + 1
		if not own then
			local now = ns.Api.time()
			askHeardAt = now
			answerAt = answerAt or math.max(now + spread(Guild.ANSWER_DELAY_MAX),
				answeredAt and answeredAt + Guild.ANSWER_AGAIN or 0)
		end
		return
	end
	local m = Guild.parse(text)
	if not m then
		return
	end
	count.heard = count.heard + 1
	if own or (id and m.number == numberFor(id)) then
		if own then
			myName, changed = from, true
		end
		return
	end
	local now = ns.Api.time()
	if askHeardAt and now - askHeardAt <= Guild.ANSWER_AGAIN + Guild.ANSWER_DELAY_MAX then
		answerHeardAt = now
	end
	take(key, from, text)
end

-- CHAT_MSG_ADDON. It fires for every addon's messages: another prefix
-- returns before anything is allocated.
function Guild.onAddonMessage(prefix, text, channel, from)
	if ns.Client.unsecret(prefix) == ns.Api.GUILD_PREFIX then
		ns.Api.guarded(heard, text, channel, from)
	end
end

function Guild.onGuildUpdate()
	if active() then
		ns.Api.guarded(sync)
	end
end

-- The Leaderboard's side ---------------------------------------------------

-- The Guild page shows: the guild is asked, by the updates to come.
function Guild.opened()
	if active() then
		askWanted, nextLook = true, 0
	end
end

-- A run became the player's best of its kind over every class.
function Guild.onNewBest()
	if active() then
		wantSend(0)
	end
end

-- Whether what the Guild page shows changed since the last call.
function Guild.changed()
	local was = changed
	changed = false
	return was
end

function Guild.checking()
	return active() and club and (sendWanted or answerAt ~= nil) or false
end

-- The other members heard in the character's guild, as { name, best,
-- endless } in no order: none while sharing is off. A member the game no
-- longer lists is left out, once it shows it knows this character by the
-- name the channel writes.
function Guild.members()
	local out = {}
	if not Guild.isOn() or not ns.Api.inGuild() then
		return out
	end
	local rows = rowsNow()
	local now = ns.Api.serverTime()
	local roster = myName and ns.Api.guildMember(myName) == true
	for key, row in pairs(rows) do
		local m = read(row)
		if m and (m.best or m.endless) and not stale(row, now) and not (roster and ns.Api.guildMember(row.n) == false) then
			out[#out + 1] = { name = key, best = m.best, endless = m.endless }
		end
	end
	return out
end

-- For /kk state.
function Guild.status()
	return Guild.isOn() and #Guild.members() or 0, count.sent, count.heard, count.last
end

-- The first loading screen of the session: the login's message is due, and
-- a frame of its own runs the exchange with the window closed too.
function Guild.onEnteringWorld()
	if frame or not Guild.available() or not prefixOk then
		return
	end
	wantSend(Guild.LOGIN_DELAY_MAX)
	frame = CreateFrame("Frame")
	frame:SetScript("OnUpdate", function()
		if due() then
			ns.Api.guarded(update)
		end
	end)
end

-- ADDON_LOADED: registers the prefix.
function Guild.init()
	if Guild.available() and not prefixOk then
		prefixOk = ns.Api.registerAddonPrefix(ns.Api.GUILD_PREFIX)
	end
end

if ns.events and Guild.available() then
	local before = ns.events.CHAT_MSG_ADDON
	ns.events.CHAT_MSG_ADDON = function(prefix, text, channel, from)
		before(prefix, text, channel, from)
		Guild.onAddonMessage(prefix, text, channel, from)
	end
	ns.events.PLAYER_GUILD_UPDATE = Guild.onGuildUpdate
end
