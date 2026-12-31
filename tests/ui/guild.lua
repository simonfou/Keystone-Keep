-- The guild's best scores on the Leaderboard (docs/design.md, section 9:
-- "Guild scores"). The intent, the owner's: the Leaderboard shows the guild
-- as it shows friends, shared automatically, cached, and one list per guild
-- for an account with characters in two. Mock copies hand each other their
-- messages here, as the game's guild channel would; the runs are real ones
-- of the legacy set (T.LEGACY_RUNS). That the game delivers them, nothing
-- here shows.

local T = ...
local test, eq, check = T.test, T.eq, T.check
local Records = T.Sim.Records

local STEP = 0.05
local PREFIX = "KeystoneKeepGd"

local function record(name, change)
  local r = Records.fromWorld(T.legacyRun(name))
  if change then change(r) end
  return Records.encode(r)
end

local function copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = copy(v) end
  return out
end

-- A character logged in on Forever, the legacy set among their classes.
-- opts: runs ({ best, endless } records), saved (the account's saved data),
-- club (the guild's number, "4101" by default; false for no guild), before
-- (called with the client before the addon loads).
local function player(name, opts)
  opts = opts or {}
  local c = T.client({ settings = true, saved = copy(opts.saved), serverTime = opts.serverTime })
  c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", 16001 end
  c.env.issecretvalue = function(v) return v == c.SECRET end
  c.playerName, c.playerSurname = name:match("^(%S+) (%S+)$")
  if opts.club ~= false then c.inGuild, c.guildClub = true, opts.club or "4101" end
  -- Every mock client draws from one seed, where two games do not.
  c.seedRandom(#name * 7919 + name:byte(1) * 131 + name:byte(-1))
  if opts.before then opts.before(c) end
  local ns = c.loadAddon()
  T.loadLegacy(ns)
  local classes = ns.Content.classes
  classes[#classes + 1] = T.LEGACY
  c.fire("ADDON_LOADED", T.Loader.ADDON)
  for kind, s in pairs(opts.runs or {}) do ns.db.records[kind][T.LEGACY] = { s = s } end
  c.fire("PLAYER_LOGIN")
  c.fire("PLAYER_ENTERING_WORLD")
  c.takePrinted()
  local me = { c = c, ns = ns, name = name, sender = name:gsub(" ", "-") .. "-CAMWOWUS1Realm2PvP", out = {}, texts = {} }
  c.onAddonSend = function(prefix, text, chatType)
    if prefix == PREFIX then
      eq(chatType, "GUILD", "the guild's scores go to the guild channel only")
      me.out[#me.out + 1] = { text = text, club = c.guildClub }
      me.texts[#me.texts + 1] = text
    end
  end
  return me
end

-- Runs the copies for seconds; a message reaches every copy whose
-- character is in the sender's guild, the sender's own included.
local function run(players, seconds)
  for _ = 1, math.floor(seconds / STEP + 0.5) do
    for _, me in ipairs(players) do me.c.frame(STEP) end
    for _, from in ipairs(players) do
      local out = from.out
      from.out = {}
      for _, m in ipairs(out) do
        for _, to in ipairs(players) do
          if to.c.inGuild and to.c.guildClub == m.club then to.c.addonMessage(PREFIX, m.text, "GUILD", from.sender) end
        end
      end
    end
  end
end

-- Runs until nobody checks or waits to send, then a few seconds more.
local function settle(players)
  run(players, 1)
  local spent = 0
  local function busy()
    for _, me in ipairs(players) do
      if me.ns.Guild.checking() then return true end
    end
    return false
  end
  while busy() do
    run(players, 1)
    spent = spent + 1
    check(spent < 200, "the checks and the sends end")
  end
  run(players, 4)
end

local function openGuild(me)
  local c, ns = me.c, me.ns
  if not ns.Window.isShown() then c.slash("/kk") end
  if ns.Panels.current() ~= "records" then c.click(ns.Menu.tile("records")) end
  local p = ns.Panels.frames.records
  c.click(p.tabs[3])
  return p
end

-- The shown rows, top down, as "name|key|class|endless".
local function rows(p)
  local out = {}
  for _, b in ipairs(p.rows) do
    if b:IsShown() then
      out[#out + 1] = table.concat({ b.name:GetText(), b.key:GetText(), b.state:GetText(), b.endless:GetText() }, "|")
    end
  end
  return table.concat(out, " ; ")
end

local function runOf(name)
  return Records.fromWorld(T.legacyRun(name))
end

-- "+1 w23": how a row shows a run kept into Endless.
local function endlessText(name)
  local r = runOf(name)
  return ("+%d w%d"):format(r.keystone, r.wave)
end

-- A member's message as their copy words it, for members no mock plays.
local function scores(number, keystone, opts)
  opts = opts or {}
  return ("1S;%d;%d,%s,%d,%d;%s"):format(number, opts.sim or T.Sim.SIM_VERSION, opts.class or "ROGUE", keystone,
    opts.hash or (number * 7 + keystone), opts.endless or "-")
end

local function hear(me, name, text, channel, prefix)
  me.c.addonMessage(prefix or PREFIX, text, channel or "GUILD", (name:gsub(" ", "-")) .. "-CAMWOWUS1Realm2PvP")
end

local function classText(me)
  return me.ns.L["CLASS_" .. T.LEGACY] or T.LEGACY
end

test("guild: two members sharing, on from install, each see the other's best win, class and best Endless run, and nobody plays the other's", function()
  local a = player("Maren Ashfield", { runs = { best = record("win2") } })
  local b = player("Tobin Hale", { runs = { best = record("win"), endless = record("endless") } })
  local function replays(me)
    local count, replay = { n = 0 }, me.ns.Sim.Records.replay
    me.ns.Sim.Records.replay = function(...)
      count.n = count.n + 1
      return replay(...)
    end
    count.restore = function() me.ns.Sim.Records.replay = replay end
    return count
  end
  local ra, rb = replays(a), replays(b)
  local pa, pb = openGuild(a), openGuild(b)
  settle({ a, b })
  ra.restore()
  rb.restore()
  eq(ra.n .. " " .. rb.n, "1 2", "each copy played its own runs alone")
  local class, wave = classText(a), endlessText("endless")
  eq(rows(pa), "You|+2|" .. class .. "| ; Tobin Hale|+1|" .. class .. "|" .. wave, "the first member's page")
  eq(rows(pb), "Maren Ashfield|+2|" .. class .. "| ; You|+1|" .. class .. "|" .. wave, "the second member's page")
  eq(pa.headState:GetText(), "Class", "no replay column: the reader's copy did not play these runs")
  eq(pa.guildRank:GetText(), "You are 1st of 2", "the player's own rank")
  check(pa.guildRank:IsVisible(), "the rank is on screen")
  eq(pb.guildRank:GetText(), "You are 2nd of 2", "and the other's")
  for _, me in ipairs({ a, b }) do
    check(#me.texts <= 3, me.name .. " sent " .. #me.texts .. ": an ask, the login's scores, one answer")
    for _, text in ipairs(me.texts) do check(#text <= 90, "one short message: " .. text) end
  end
  a.c.takePrinted()
  a.c.slash("/kk state")
  check(table.concat(a.c.takePrinted(), "\n"):find(("Guild scores: 1 kept, %d sent, "):format(#a.texts), 1, true),
    "/kk state tells the exchange")
end, nil, 3)

test("guild: an update from 0.1.3 starts sharing with the guild on, friends' sharing as it was, and a saved choice is kept", function()
  for _, case in ipairs({
    { "a profile from 0.1.3", { friendScores = false }, true, false },
    { "one that shares with friends", { friendScores = true }, true, true },
    { "sharing turned off", { guildScores = false }, false, false },
    { "a damaged choice", { guildScores = "yes" }, false, false },
  }) do
    local me = player("Maren Ashfield", { saved = { schema = 1, settings = case[2] } })
    eq(me.ns.Guild.isOn(), case[3], case[1] .. ": the guild's")
    eq(me.ns.Friends.isOn(), case[4], case[1] .. ": the friends'")
  end
end)

test("guild: heard scores stay after a restart with nobody online, and a checked best is not played again", function()
  local a = player("Maren Ashfield", { runs = { best = record("win2") } })
  local b = player("Tobin Hale", { runs = { best = record("win") } })
  settle({ a, b })
  eq(a.ns.db.records.best[T.LEGACY].verdict, Records.VERIFIED, "the check's verdict is saved")
  a.c.fire("PLAYER_LOGOUT")
  local again = player("Maren Ashfield", { saved = a.c.env.KeystoneKeepDB })
  local replays = 0
  local replay = again.ns.Sim.Records.replay
  again.ns.Sim.Records.replay = function(...)
    replays = replays + 1
    return replay(...)
  end
  eq(rows(openGuild(again)), "You|+2|" .. classText(a) .. "| ; Tobin Hale|+1|" .. classText(a) .. "|", "the list, filled at once")
  run({ again }, 12)
  eq(replays, 0, "nothing played again")
  check(table.concat(again.texts, " "):find("1S;%d+;%d+," .. T.LEGACY .. ",2,"), "and the login's scores went out")
  again.ns.Sim.Records.replay = replay
end, nil, 3)

test("guild: one account in two guilds keeps a list for each, and each guild sees the scores under the character it knows", function()
  -- The observers hold no run: two copies of one run make one row.
  local x = player("Xara Fen")
  local y = player("Yorick Dale", { club = "5202" })
  local a = player("Maren Ashfield", { runs = { best = record("win") } })
  settle({ x, y, a })
  a.c.fire("PLAYER_LOGOUT")
  local account = a.c.env.KeystoneKeepDB
  local b = player("Brann Stone", { saved = account, club = "5202" })
  local pb = openGuild(b)
  settle({ x, y, b })
  local class = classText(x)
  eq(rows(pb), "You|+1|" .. class .. "|", "guild Y's list holds nobody of guild X")
  eq(rows(openGuild(y)), "Brann Stone|+1|" .. class .. "| ; You|||", "guild Y knows the scores under B")
  eq(rows(openGuild(x)), "Maren Ashfield|+1|" .. class .. "| ; You|||", "guild X under A")
  check(a.texts[#a.texts]:match("^1S;(%d+);") ~= b.texts[#b.texts]:match("^1S;(%d+);"),
    "the two guilds get two numbers for the account")

  -- A best won on A reaches guild Y at B's next login.
  b.c.fire("PLAYER_LOGOUT")
  local saved = b.c.env.KeystoneKeepDB
  saved.records.best[T.LEGACY] = { s = record("win2") }
  local b2 = player("Brann Stone", { saved = saved, club = "5202" })
  settle({ y, b2 })
  eq(rows(openGuild(y)), "Brann Stone|+2|" .. class .. "| ; You|||", "after B logs in")

  -- A third character of the account, in guild X like A: one row.
  local d = player("Cael Moor", { saved = b2.ns.db })
  settle({ x, d })
  eq(rows(openGuild(x)), "Cael Moor|+2|" .. class .. "| ; You|||", "one row, under the last to log in")
  d.ns.db.records.best[T.LEGACY] = { s = record("win2", function(r) r.keystone = 3 end), verdict = Records.VERIFIED }
  d.ns.Guild.onNewBest()
  settle({ x, d })
  eq(rows(openGuild(x)), "Cael Moor|+3|" .. class .. "| ; You|||", "still one row after a new best")
end, nil, 6)

test("guild: leaving or changing guild mid-session changes the list at once, and nothing meant for the old guild goes to the new one", function()
  local me = player("Maren Ashfield", { runs = { best = record("win") } })
  local p = openGuild(me)
  settle({ me })
  hear(me, "Tobin Hale", scores(12, 4))
  run({ me }, 1)
  eq(#me.ns.Guild.members(), 1, "a member of the first guild")
  hear(me, "Tobin Hale", "1A")
  me.c.inGuild = false
  me.c.fire("PLAYER_GUILD_UPDATE", "player")
  run({ me }, 1)
  eq(p.guildLine:GetText(), "You are not in a guild.", "left: said so")
  eq(rows(p), "", "and no list")
  local sent = #me.texts
  me.c.inGuild, me.c.guildClub = true, "5202"
  me.c.fire("PLAYER_GUILD_UPDATE", "player")
  run({ me }, 12)
  eq(#me.ns.Guild.members(), 0, "the new guild's list is its own")
  eq(#me.texts - sent, 1, "one message on joining")
  local number = me.texts[#me.texts]:match("^1S;(%d+);")
  check(number and number ~= me.texts[sent]:match("^1S;(%d+);"), "under the new guild's number")
  me.c.guildClub = "4101"
  me.c.fire("PLAYER_GUILD_UPDATE", "player")
  run({ me }, 1)
  eq(#me.ns.Guild.members(), 1, "back: the first guild's cache")
end, nil, 2)

test("guild: while the client names no guild number, nothing is sent and what is heard is saved only once it does", function()
  local me = player("Maren Ashfield", { club = false, before = function(c) c.inGuild = true end })
  hear(me, "Tobin Hale", scores(12, 4))
  run({ me }, 12)
  eq(#me.texts, 0, "nothing sent")
  eq(next(me.ns.db.guild.clubs), nil, "nothing saved")
  eq(#me.ns.Guild.members(), 1, "shown for the session")
  me.c.guildClub = "4101"
  run({ me }, 12)
  check(me.ns.db.guild.clubs["4101"].rows["Tobin Hale"], "saved under the number once known")
  eq(#me.texts, 1, "and the login's message goes")

  -- Unnamed again: one account under a second name, and one with no run left.
  hear(me, "Mira Stone", scores(20, 2))
  me.c.guildClub = nil
  hear(me, "Tobin Alt", scores(12, 5))
  hear(me, "Mira Stone", "1S;20;-;-")
  eq(#me.ns.Guild.members(), 1, "unnamed, only the run heard since is shown")
  me.c.guildClub = "4101"
  local names = {}
  for _, m in ipairs(me.ns.Guild.members()) do names[#names + 1] = m.name end
  eq(table.concat(names, " ; "), "Tobin Alt", "one row an account, under the last heard; none for no run")
end)

test("guild: a saved best edited by hand, or one that does not replay as recorded, is not sent", function()
  local good = record("win2")
  for _, case in ipairs({
    { "a character changed", good:sub(1, -3) .. (good:sub(-2, -2) == "1" and "2" or "1") .. good:sub(-1) },
    { "the checksum rebuilt", record("win2", function(r) r.keystone = 9 end) },
  }) do
    local me = player("Maren Ashfield", { runs = { best = case[2] } })
    settle({ me })
    run({ me }, 12)
    eq(#me.texts, 1, case[1] .. ": the login's message")
    check(me.texts[1]:find("^1S;%d+;%-;%-$"), case[1] .. ": with no score in it, got " .. me.texts[1])
  end
end, nil, 3)

test("guild: a new best is sent once, after this copy played it again", function()
  local me = player("Maren Ashfield")
  settle({ me })
  run({ me }, 12)
  local sent = #me.texts
  me.ns.db.records.best[T.LEGACY] = { s = record("win") }
  me.ns.Guild.onNewBest()
  run({ me }, STEP)
  eq(#me.texts, sent, "not before the check")
  settle({ me })
  eq(#me.texts, sent + 1, "once")
  eq(me.ns.db.records.best[T.LEGACY].verdict, Records.VERIFIED, "played again first")
  check(me.texts[#me.texts]:find("," .. T.LEGACY .. ",1,"), "with the new score")
end, nil, 2)

test("guild: a check waiting through a fight looks a few times a second, not every frame", function()
  local me = player("Maren Ashfield", { runs = { best = record("win2") } })
  me.c.inCombat = true
  me.c.fire("PLAYER_REGEN_DISABLED")
  local looks, club = 0, me.ns.Api.guildClubId
  run({ me }, 12)
  me.ns.Api.guildClubId = function()
    looks = looks + 1
    return club()
  end
  run({ me }, 2)
  me.ns.Api.guildClubId = club
  eq(#me.texts, 0, "nothing sent unchecked")
  check(looks > 0 and looks <= 30, looks .. " reads of the guild's number in 40 frames")
end)

test("guild: off, a copy sends, answers, keeps and shows nothing; the button turns it on and asks, and Defaults turns it on", function()
  local me = player("Maren Ashfield", { saved = { schema = 1, settings = { guildScores = false } } })
  local p = openGuild(me)
  hear(me, "Tobin Hale", "1A")
  hear(me, "Tobin Hale", scores(12, 4))
  run({ me }, 15)
  eq(#me.texts, 0, "nothing sent")
  eq(next(me.ns.db.guild.clubs), nil, "nothing kept")
  eq(rows(p), "", "nothing shown")
  eq(p.guildLine:GetText(), me.ns.L.GUILD_OFF, "it says sharing is off")
  eq(p.share:GetText(), "Share with my guild", "with the button")
  me.c.click(p.share)
  run({ me }, 1)
  eq(me.ns.db.settings.guildScores, true, "one click turns it on")
  eq(me.texts[1], "1A", "and asks the guild")
  check(not p.share:IsShown(), "the button goes")
  me.ns.Guild.setOn(false)
  me.c.settingsDefaults()
  eq(me.ns.db.settings.guildScores, true, "Defaults turns it on")

  local shut = player("Maren Ashfield")
  shut.c.fire("SAVED_VARIABLES_TOO_LARGE", T.Loader.ADDON)
  run({ shut }, 15)
  eq(tostring(shut.ns.Guild.isOn()) .. " " .. #shut.texts, "false 0", "saved data that did not load reads as off")
  eq(shut.ns.Guild.setOn(true), false, "and cannot be turned on")
end)

test("guild: an answer goes out at most once a minute, and only messages of the guild's own shape add a row", function()
  local me = player("Maren Ashfield")
  run({ me }, 12)
  eq(#me.texts, 1, "the login's message")
  for _ = 1, 100 do hear(me, "Tobin Hale", "1A") end
  run({ me }, 5)
  eq(#me.texts, 2, "a hundred asks, one answer")
  for i = 1, 100 do hear(me, "Asker Nr" .. i, "1A") end
  run({ me }, 50)
  eq(#me.texts, 2, "no second answer within the minute")
  run({ me }, 10)
  eq(#me.texts, 3, "then one")

  local good = scores(12, 4)
  for what, args in pairs({
    ["by whisper"] = { good, "WHISPER" },
    ["under another prefix"] = { good, "GUILD", "KeystoneKeepFr" },
    ["cut short"] = { good:sub(1, -4) },
    ["of an unknown class"] = { scores(12, 4, { class = "NECROMANCER" }) },
    ["past keystone 1000"] = { scores(12, 1001) },
    ["past wave 50"] = { scores(12, 4, { endless = T.Sim.SIM_VERSION .. ",ROGUE,4,51,99" }) },
  }) do
    hear(me, "Tobin Hale", args[1], args[2], args[3])
    eq(#me.ns.Guild.members(), 0, what .. ": no row")
  end
  hear(me, "Tobin Hale", good)
  eq(#me.ns.Guild.members(), 1, "the well formed one")
  hear(me, "Sela Frost", scores(13, 4, { hash = 12 * 7 + 4 }))
  eq(#me.ns.Guild.members(), 1, "the same run under a second name: the first name's row")
  eq(me.ns.Guild.members()[1].name, "Tobin Hale", "the first heard")
end, nil, 2)

test("guild: a score under another rules number is listed last, in grey, and its tooltip names the version", function()
  local me = player("Maren Ashfield", { runs = { best = record("win") } })
  local p = openGuild(me)
  settle({ me })
  hear(me, "Old Timer", scores(12, 9, { sim = T.Sim.SIM_VERSION - 1 }))
  hear(me, "Tobin Hale", scores(13, 1))
  run({ me }, 1)
  local names = {}
  for _, b in ipairs(p.rows) do
    if b:IsShown() then names[#names + 1] = b.name:GetText() end
  end
  eq(table.concat(names, " ; "), "You ; Tobin Hale ; Old Timer", "the older rules last, though its keystone is higher")
  local old = p.rows[3]
  eq(old.key.textColor[1], 0.75, "in grey")
  eq(p.rows[2].key.textColor[1], 1, "and the others in white")
  me.c.hover(old)
  check(table.concat(me.c.tooltip.lines, "\n"):find("Won under rules version " .. (T.Sim.SIM_VERSION - 1), 1, true),
    "the tooltip names the version")

  -- A current win beside an Endless run won under the older rules.
  hear(me, "Tobin Hale", scores(13, 1, { endless = ("%d,ROGUE,1,20,4242"):format(T.Sim.SIM_VERSION - 1) }))
  run({ me }, 1)
  local mixed = p.rows[1]
  eq(mixed.name:GetText(), "Tobin Hale", "the Endless run breaks the tie")
  eq(mixed.key.textColor[1] .. " " .. mixed.endless.textColor[1], "1 0.75", "the Endless score alone in grey")
  me.c.hover(mixed)
  check(table.concat(me.c.tooltip.lines, "\n"):find("Won under rules version " .. (T.Sim.SIM_VERSION - 1), 1, true),
    "and its version named")
end, nil, 1)

test("guild: the list pages by twelve with the player's rank, and holds 200 members a guild, five guilds, for 30 days", function()
  local me = player("Maren Ashfield", { runs = { best = record("win2") }, serverTime = 1800000000 })
  local p = openGuild(me)
  settle({ me })
  for i = 1, 40 do hear(me, "Member Nr" .. i, scores(100 + i, i <= 4 and 5 or 1)) end
  run({ me }, 1)
  eq(p.guildRank:GetText(), "You are 5th of 41", "four members ahead")
  eq(p.guildPage:GetText(), "1 of 4", "the pages")
  local shown = select(2, rows(p):gsub(" ; ", "")) + 1
  eq(shown, 12, "twelve a page")
  for _ = 1, 3 do me.c.click(p.arrows[2]) end
  eq(p.guildPage:GetText(), "4 of 4", "the last page")
  eq(select(2, rows(p):gsub(" ; ", "")) + 1, 5, "with the five left")
  eq(p.guildRank:GetText(), "You are 5th of 41", "the rank shows on every page")
  me.c.click(p.tabs[1])
  check(not p.guildRank:IsVisible(), "not on the player's own page")
  me.c.click(p.tabs[3])
  check(p.guildRank:IsVisible(), "and back on the Guild page")

  for i = 41, 260 do
    me.c.serverTime = 1800000000 + i
    hear(me, "Member Nr" .. i, scores(100 + i, 1))
  end
  eq(#me.ns.Guild.members(), 200, "the 200 heard last")
  me.c.serverTime = 1800000000 + 260 + 30 * 24 * 3600 + 1
  eq(#me.ns.Guild.members(), 0, "gone after 30 days without news")

  for i = 1, 7 do
    me.c.serverTime = 1800000000 + i
    me.c.guildClub = tostring(7000 + i)
    me.c.fire("PLAYER_GUILD_UPDATE", "player")
    hear(me, "Member Nr1", scores(101, 1))
  end
  local n = 0
  for _ in pairs(me.ns.db.guild.clubs) do n = n + 1 end
  eq(n, 5, "five guilds")
  check(me.ns.db.guild.clubs["7007"] and not me.ns.db.guild.clubs["7001"], "the oldest went")
end, nil, 3)

test("guild: a member the roster no longer lists is hidden, once the roster knows this character by the channel's name", function()
  local me = player("Maren Ashfield", { runs = { best = record("win") } })
  settle({ me })
  hear(me, "Tobin Hale", scores(12, 4))
  me.c.guildRoster = {}
  eq(#me.ns.Guild.members(), 1, "a roster that does not know the player's own name hides nobody")
  me.c.guildRoster = { [me.sender] = true }
  eq(#me.ns.Guild.members(), 0, "then the one who left is hidden")
  me.c.guildRoster["Tobin-Hale-CAMWOWUS1Realm2PvP"] = true
  eq(#me.ns.Guild.members(), 1, "and a member shows")
end, nil, 1)
