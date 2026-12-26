-- The friends' best scores on the Leaderboard (docs/design.md, section 9:
-- "Friends' scores"). The intent, the owner's: friends' best scores reach
-- the Leaderboard, off by default, with their own setting. Two copies of
-- the addon on two mock clients hand each other their messages here, as
-- the game's servers would; the runs are real ones of the legacy set
-- (T.LEGACY_RUNS). Whether the game's servers do it is the test two
-- players run in game.

local T = ...
local test, eq, check = T.test, T.eq, T.check
local Records = T.Sim.Records

local STEP = 0.05
local PREFIX = "KeystoneKeepFr"

local function record(name, change)
  local r = Records.fromWorld(T.legacyRun(name))
  if change then change(r) end
  return Records.encode(r)
end

-- A player logged in on Forever, the legacy set among their classes:
-- { c, ns, name (as a friends list writes it), sender (as a whisper of
-- theirs names it), guid, tag, game }. runs names the records they hold,
-- { best, endless }; the option is on unless off.
local function player(name, runs, off, opts)
  opts = opts or {}
  local c = T.client({ settings = true, saved = opts.saved })
  c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", 16001 end
  c.env.issecretvalue = function(v) return v == c.SECRET end
  c.playerName, c.playerSurname = name:match("^(%S+) (%S+)$")
  local ns = c.loadAddon()
  T.loadLegacy(ns)
  local classes = ns.Content.classes
  classes[#classes + 1] = T.LEGACY
  for _, e in ipairs(opts.events or { { "ADDON_LOADED", T.Loader.ADDON }, { "PLAYER_LOGIN" }, { "PLAYER_ENTERING_WORLD" } }) do
    c.fire(e[1], e[2])
  end
  c.takePrinted()
  for kind, s in pairs(runs or {}) do ns.db.records[kind][T.LEGACY] = { s = s } end
  if not off then check(ns.Friends.setOn(true), name .. " turns the option on") end
  return { c = c, ns = ns, name = name, sender = name:gsub(" ", "-") .. "-CAMWOWUS1Realm2PvP", guid = "Player-1-" .. name,
    tag = name:match("^%S+") .. "#1234", game = #name * 1000, out = {}, sends = {} }
end

local function sendsOf(me)
  local out = {}
  for _, s in ipairs(me.c.sent) do
    if s.prefix == PREFIX then out[#out + 1] = s end
  end
  return out
end

-- Makes a and b each other's friends, on Battle.net or by character, and
-- keeps what each sends for run to hand over.
local function befriend(a, b, battleNet)
  for _, pair in ipairs({ { a, b }, { b, a } }) do
    local me, you = pair[1], pair[2]
    if battleNet then
      me.c.bnFriends = { { battleTag = you.tag, games = { { gameAccountID = you.game, clientProgram = "WoW",
        wowProjectID = 20, isOnline = true, playerGuid = you.guid } } } }
    else
      me.c.friends = { { name = you.name, guid = you.guid, connected = true } }
    end
    me.c.onAddonSend = function(prefix, text, chatType, target)
      if prefix == PREFIX then
        me.out[#me.out + 1] = { text = text, chatType = chatType, target = target }
        me.sends[#me.sends + 1] = me.c.time
      end
    end
  end
end

local function deliver(me, you)
  local out = me.out
  me.out = {}
  for _, m in ipairs(out) do
    if m.chatType == "WHISPER" and m.target == you.name and you.c.prefixes[PREFIX] then
      you.c.addonMessage(PREFIX, m.text, "WHISPER", me.sender)
    elseif m.chatType == "BN" and m.target == you.game and you.c.prefixes[PREFIX] then
      you.c.gameData(PREFIX, m.text, me.game)
    end
  end
end

local function run(a, b, seconds)
  for _ = 1, math.floor(seconds / STEP + 0.5) do
    a.c.frame(STEP)
    b.c.frame(STEP)
    deliver(a, b)
    deliver(b, a)
  end
end

-- Runs both until neither plays a run again and no message waits, then
-- three seconds more, which would show anything still to come.
local function settle(a, b)
  local quiet, spent = 0, 0
  while quiet < 3 do
    local sent = #a.sends + #b.sends
    run(a, b, 1)
    local busy = a.ns.Leaderboard.checking() or b.ns.Leaderboard.checking() or #a.sends + #b.sends ~= sent
    quiet, spent = busy and 0 or quiet + 1, spent + 1
    check(spent < 200, "the exchange and the replays end")
  end
end

-- Whether the client's allowance for one prefix, ten messages and one more
-- each second, held for every send.
local function withinAllowance(sends)
  local left, at = 10, 0
  for _, t in ipairs(sends) do
    left, at = math.min(10, left + t - at) - 1, t
    if left < 0 then return false end
  end
  return true
end

-- The Leaderboard's Friends page, opened as a player opens it.
local function openFriends(me)
  local c, ns = me.c, me.ns
  if not ns.Window.isShown() then c.slash("/kk") end
  if ns.Panels.current() ~= "records" then c.click(ns.Menu.tile("records")) end
  local p = ns.Panels.frames.records
  c.click(p.tabs[2])
  return p
end

-- The shown rows, top down, as "name key state endless".
local function rows(p)
  local out = {}
  for _, b in ipairs(p.rows) do
    if b:IsShown() then
      out[#out + 1] = table.concat({ b.name:GetText(), b.key:GetText(), b.state:GetText(), b.endless:GetText() }, " ")
    end
  end
  return table.concat(out, " | ")
end

-- "+1 w23": how a row shows a run kept into Endless.
local function endlessText(name)
  local r = Records.fromWorld(T.legacyRun(name))
  return ("+%d w%d"):format(r.keystone, r.wave)
end

for _, battleNet in ipairs({ false, true }) do
  local how = battleNet and "on Battle.net" or "on the friends list"
  test("friends: two copies with the option on, friends " .. how .. ", each show the other's best win and Endless, played again to Verified", function()
    local a = player("Maren Ashfield", { best = record("win2") })
    local b = player("Tobin Hale", { best = record("win"), endless = record("endless") })
    befriend(a, b, battleNet)
    local pa, pb = openFriends(a), openFriends(b)
    settle(a, b)
    local first = battleNet and { "Maren", "Tobin" } or { a.name, b.name }
    local wave = endlessText("endless")
    eq(rows(pa), "You +2 Verified  | " .. first[2] .. " +1 Verified " .. wave, "the first player's page")
    eq(rows(pb), first[1] .. " +2 Verified  | You +1 Verified " .. wave, "the second player's page")
    check(not pa.friendsLine:GetText():find("%S"), "nothing more to say")
    a.c.takePrinted()
    a.c.slash("/kk state")
    check(table.concat(a.c.takePrinted(), "\n"):find(("Friends' scores: 1 in game, 1 answered, %d sent, "):format(#a.sends), 1, true),
      "/kk state tells the exchange, for a screenshot")
    for _, me in ipairs({ a, b }) do
      local sent = sendsOf(me)
      check(#sent > 0 and withinAllowance(me.sends), me.name .. ": " .. #sent .. " messages, never past the client's allowance")
      for _, s in ipairs(sent) do
        eq(s.api .. " " .. s.chatType, battleNet and "C_BattleNet.SendGameData BN" or "C_ChatInfo.SendAddonMessage WHISPER",
          "the way it went")
      end
    end
    local before = #a.c.sent + #b.c.sent
    a.c.click(pa.back)
    openFriends(a)
    run(a, b, 5)
    eq(#a.c.sent + #b.c.sent, before, "opened again within a minute: nothing sent")

    a.c.fire("PLAYER_LOGOUT")
    local again = player(a.name, nil, true, { saved = a.c.env.KeystoneKeepDB })
    again.c.friends, again.c.bnFriends = a.c.friends, a.c.bnFriends
    eq(rows(openFriends(again)), rows(pa), "after a reload, the same rows, still verified")
  end, nil, 3)
end

test("friends: a friend with no win yet shows so, and one who erased their progress loses their row's runs", function()
  local a, b = player("Maren Ashfield"), player("Tobin Hale", { best = record("win"), endless = record("endless") })
  befriend(a, b)
  local pa, pb = openFriends(a), openFriends(b)
  settle(a, b)
  eq(rows(pb), "You +1 Verified " .. endlessText("endless") .. " | Maren Ashfield  No win yet ", "a friend with no win")
  b.ns.Main.resetProgress()
  a.c.click(pa.back)
  run(a, b, 61)
  openFriends(a)
  run(a, b, 5)
  eq(rows(pa), "You  No win yet  | Tobin Hale  No win yet ", "their runs went with their progress")
  check(b.ns.db.friends["C:" .. a.guid], "their reset keeps what friends sent")
  check(b.ns.Friends.isOn(), "and the setting")
end, nil, 2)

test("friends: a new best win reaches a friend who has the Leaderboard open without them asking", function()
  local a = player("Maren Ashfield", { best = record("win") })
  local b = player("Tobin Hale")
  befriend(a, b)
  local pb = openFriends(b)
  settle(a, b)
  eq(rows(pb), "Maren Ashfield +1 Verified  | You  No win yet ", "their first best")
  local asked = #b.c.sent
  a.ns.Leaderboard.onRunEnd(T.legacyRun("win"))
  run(a, b, 2)
  eq(rows(pb):sub(1, 27), "Maren Ashfield +1 Verified ", "a run that beats nothing sends nothing new")
  a.ns.Leaderboard.onRunEnd(T.legacyRun("win2"))
  a.ns.Leaderboard.onRunEnd(T.legacyRun("endless"))
  settle(a, b)
  eq(rows(pb), "Maren Ashfield +2 Verified " .. endlessText("endless") .. " | You  No win yet ", "both new bests")
  eq(#b.c.sent, asked, "the friend asked nothing more")
end, nil, 2)

test("friends: off at install and for any saved value but true; off, a copy asks, answers, keeps and shows nothing", function()
  local a = player("Maren Ashfield", { best = record("win") }, true)
  local b = player("Tobin Hale", { best = record("win2") })
  local L = a.ns.L
  eq(a.ns.db.settings.friendScores, false, "off at install")
  befriend(a, b)
  local pa, pb = openFriends(a), openFriends(b)
  settle(a, b)
  eq(rows(pa), "", "off: no row")
  eq(pa.friendsLine:GetText(), L.FRIENDS_OFF, "off: the page says how to turn it on")
  eq(rows(pb), "You +2 Verified ", "their friend sees nobody")
  eq(pb.friendsLine:GetText(), L.FRIENDS_NONE, "and is told what a friend needs")
  a.ns.Leaderboard.onRunEnd(T.legacyRun("win2"))
  run(a, b, 2)
  eq(#sendsOf(a), 0, "off: a question, an opened Leaderboard and a new best send nothing")
  eq(next(a.ns.db.friends), nil, "off: nothing kept")

  a.c.panel.settings[a.ns.Friends.VARIABLE]:SetValue(true)
  run(a, b, 15)
  check(rows(pa):find("Tobin Hale", 1, true) and rows(pb):find("Maren Ashfield", 1, true),
    "turned on in the game's settings over the open page, both see each other")
  a.ns.Friends.setOn(false)
  run(a, b, 15)
  eq(rows(pa), "", "off again: no row")
  a.ns.Friends.setOn(true)
  a.c.frame(STEP)
  check(rows(pa):find("Tobin Hale", 1, true), "on again: the scores it kept")
  a.ns.Friends.setOn(false)
  local sent = #sendsOf(a)
  b.c.click(pb.back)
  run(a, b, 61)
  openFriends(b)
  run(a, b, 10)
  eq(#sendsOf(a), sent, "off again: a new question gets no answer")

  a.c.fire("PLAYER_LOGOUT")
  local saved = a.c.env.KeystoneKeepDB
  for _, odd in ipairs({ "true", 1, {} }) do
    saved.settings.friendScores = odd
    eq(player(a.name, nil, true, { saved = saved }).ns.db.settings.friendScores, false, "saved as a " .. type(odd) .. ": off")
  end
  saved.settings.friendScores = true
  local addon = T.Loader.ADDON
  local unread = player(a.name, nil, true, { saved = saved, events = { { "SAVED_VARIABLES_TOO_LARGE", addon },
    { "ADDON_LOADED", addon }, { "PLAYER_LOGIN" }, { "PLAYER_ENTERING_WORLD" } } })
  check(not unread.ns.Friends.isOn() and not unread.ns.Friends.setOn(true), "saved data that did not load: off, and stays off")
end, nil, 3)

test("friends: a record edited to claim more ends Replay differs, on the friend's page and never as a best to share", function()
  local a = player("Maren Ashfield")
  local b = player("Tobin Hale", { best = record("win", function(r) r.keystone = 9 end) })
  befriend(a, b)
  local pa = openFriends(a)
  settle(a, b)
  eq(rows(pa), "Tobin Hale +9 Replay differs  | You  No win yet " , "the friend's page")
  local pb = openFriends(b)
  settle(a, b)
  check(rows(pb):find("You  No win yet", 1, true), "their own copy found it too, no best left: " .. rows(pb))
end, nil, 1)

test("friends: only a friend is answered and read, and a malformed, oversized or foreign record is not taken", function()
  local a = player("Maren Ashfield", { best = record("win") })
  local b = player("Tobin Hale")
  befriend(a, b)
  local pa = openFriends(a)
  a.c.frame(STEP)
  a.out = {}
  local asked = #sendsOf(a)
  local c, best = a.c, record("win2")
  local function parts(kind, s, n)
    local size = 240
    n = n or math.ceil(#s / size)
    for i = 1, math.min(n, 99) do
      c.addonMessage(PREFIX, ("1R%s%d/%d:%s"):format(kind, i, n, s:sub((i - 1) * size + 1, i * size)), "WHISPER", b.sender)
    end
  end
  c.addonMessage(PREFIX, "1A", "WHISPER", "Someone-Else-CAMWOWUS1Realm2PvP")
  c.addonMessage(PREFIX, "1A", "GUILD", b.sender)
  c.addonMessage("KeystoneKeep", "1A", "WHISPER", b.sender)
  c.gameData(PREFIX, "1A", 424242)
  c.advance(3, STEP)
  eq(#sendsOf(a), asked, "a stranger, a guild message, another prefix and an unknown game account get no answer")
  for _, text in ipairs({ "", "1", "2A", "1Z", "1R", "1RW", "1RW1/1", "1RX1/1:" .. best:sub(1, 200), "1RW0/3:x", "1RW2/2:x",
    "1RW1/99:x", c.SECRET }) do
    c.addonMessage(PREFIX, text, "WHISPER", b.sender)
  end
  c.addonMessage(PREFIX, "1RW1/1:" .. best:sub(1, 200), "WHISPER", c.SECRET)
  parts("W", best:sub(1, -2))
  parts("W", record("loss"))
  parts("E", best)
  parts("W", record("win", function(r) r.class = "NOBODY" end))
  parts("W", record("win", function(r) r.tick = 200001 end))
  parts("W", best .. ("x"):rep(9000))
  c.addonMessage(PREFIX, ("1RW1/2:%s"):format(best:sub(1, 240)), "WHISPER", b.sender)
  c.addonMessage(PREFIX, ("1RW1/2:%s"):format(best:sub(1, 240)), "WHISPER", b.sender)
  eq(next(a.ns.db.friends), nil, "nothing kept: truncated, lost, of the other kind, of no class here, too long or half sent")
  c.addonMessage(PREFIX, ("1RW2/2:%s"):format(best:sub(241)), "WHISPER", b.sender)
  c.advance(20, STEP)
  eq(rows(pa), "Tobin Hale +2 Verified  | You +1 Verified ", "the whole record, in order, is")
end, nil, 1)

test("friends: each friend is asked once and answered once however often they ask, one message a second past the first eight", function()
  local a = player("Maren Ashfield", { best = record("win"), endless = record("endless") })
  local b = player("Tobin Hale")
  befriend(a, b)
  for i = 2, 30 do
    a.c.friends[i] = { name = ("Friend N%d"):format(i), guid = "Player-1-N" .. i, connected = i <= 20 }
  end
  openFriends(a)
  a.c.advance(1, STEP)
  check(#sendsOf(a) <= 9, "a full friends list: " .. #sendsOf(a) .. " messages in the first second")
  a.c.advance(30, STEP)
  local to, asks = {}, 0
  for _, s in ipairs(sendsOf(a)) do
    asks = asks + 1
    check(s.text == "1A" and not to[s.target], s.target .. " asked once")
    to[s.target] = true
  end
  eq(asks, 20, "the twenty friends in the game, not the ten who are away")
  check(withinAllowance(a.sends), "within the client's allowance")
  a.c.advance(10, STEP)
  local before = #sendsOf(a)
  for _ = 1, 50 do a.c.addonMessage(PREFIX, "1A", "WHISPER", b.sender) end
  a.c.advance(9, STEP)
  local texts = {}
  for i, s in ipairs(sendsOf(a)) do
    if i > before then texts[#texts + 1] = s.text:match("^1%u%a?[%d/]*") end
  end
  eq(table.concat(texts, " "), "1RW1/1 1RE1/2 1RE2/2 1A",
    "fifty questions at once: one answer, a win and an Endless run, and one question to who takes part now")
end, nil, 1)

test("friends: what the client holds back is sent once it allows it, what it refuses is dropped, and a player who appears offline sends nothing", function()
  local a = player("Maren Ashfield", { best = record("win"), endless = record("endless") })
  local b = player("Tobin Hale")
  befriend(a, b)
  a.c.appearOffline = true
  local pa = openFriends(a)
  a.c.advance(2, STEP)
  a.c.addonMessage(PREFIX, "1A", "WHISPER", b.sender)
  a.c.advance(2, STEP)
  eq(#sendsOf(a), 0, "appearing offline: neither a question nor an answer")
  a.c.appearOffline = false
  a.c.addonResult = 3
  a.c.advance(3, STEP)
  local held = #sendsOf(a)
  check(held >= 1 and held <= 4, "held back: tried again a second at a time, " .. held .. " times")
  a.out, a.c.addonResult = {}, nil
  a.c.advance(3, STEP)
  eq(#a.out, 1, "allowed again, by a client that answers nothing: the question goes, once")
  a.c.addonResult = 12
  a.c.advance(10, STEP)
  local before = #sendsOf(a)
  a.c.addonMessage(PREFIX, "1A", "WHISPER", b.sender)
  a.c.advance(5, STEP)
  local tried = {}
  for i, s in ipairs(sendsOf(a)) do
    if i > before then tried[#tried + 1] = s.text:match("^1%u%a?[%d/]*") end
  end
  eq(table.concat(tried, " "), "1RW1/1 1RE1/2 1A",
    "refused: each run and the question tried once, the Endless run's second part not at all")
  check(pa:IsShown(), "the Leaderboard still shows")
end, nil, 1)

test("friends: the box in Options and the game's own checkbox are one switch, off by Defaults", function()
  local a = player("Maren Ashfield", nil, true)
  local c, ns = a.c, a.ns
  local setting = c.panel.settings[ns.Friends.VARIABLE]
  eq(setting.label .. " " .. tostring(setting.default), "Share best scores with friends false", "the game's checkbox")
  c.slash("/kk")
  c.click(T.gear(c))
  local p = ns.Panels.frames.options
  eq(p.friends.labelText:GetText(), setting.label, "the box beside it")
  check(not p.friends:GetChecked(), "unchecked at install")
  c.click(p.friends)
  check(ns.db.settings.friendScores == true and setting:GetValue() == true, "the box turns it on")
  c.settingsDefaults(ns.Brag.panel)
  eq(ns.db.settings.friendScores, false, "Defaults turns it off")
  check(not p.friends:GetChecked(), "and the box shows it")
  setting:SetValue(true)
  check(p.friends:GetChecked(), "the game's checkbox moves the box")
  local pl, pr, pb, pt = T.sides(c, p)
  local boxes = {}
  for _, w in ipairs({ p.mute, p.mute.labelText, p.spellSound, p.spellSound.labelText, p.channel, p.combat, p.friends,
    p.friends.labelText, p.version, p.version.labelText, p.reset, p.back }) do
    check(T.within(c, w, pl, pr, pb, pt), "inside the panel")
    local l, r, bottom, top = T.sides(c, w)
    boxes[#boxes + 1] = { l, r, bottom, top }
    for i = 1, #boxes - 1 do check(not T.overlap(boxes[i], boxes[#boxes]), "options " .. i .. " and " .. #boxes .. " overlap") end
  end
end, nil, 0.5)

test("friends: the Friends page fits a long friends list, its head, rows and lines inside the panel, none over another", function()
  local a = player("Maren Ashfield", { best = record("win2"), endless = record("endless") })
  local c, ns = a.c, a.ns
  for i = 1, 20 do
    local guid = "Player-1-N" .. i
    c.friends[i] = { name = ("Friendnumb%02d"):format(i), guid = guid, connected = false }
    ns.db.friends["C:" .. guid] = { name = c.friends[i].name, at = i, best = { s = record("win"), verdict = i % 3 == 0 and "differs" or nil },
      endless = { s = record("endless"), verdict = "verified" } }
  end
  local p = openFriends(a)
  local function layout(which)
    local pl, pr, pb, pt = T.sides(c, p)
    local boxes = {}
    local function add(name, r)
      if not r:IsVisible() or not (r.kind ~= "FontString" or (r:GetText() or ""):find("%S")) then return end
      check(T.within(c, r, pl, pr, pb, pt), which .. ": " .. name .. " inside the panel")
      local l, rt, b, t = T.sides(c, r)
      for _, o in ipairs(boxes) do
        check(not T.overlap(o, { l, rt, b, t }), which .. ": " .. o.name .. " and " .. name .. " overlap")
      end
      boxes[#boxes + 1] = { l, rt, b, t, name = name }
    end
    for _, name in ipairs({ "title", "rules", "headClass", "headKey", "headState", "headEndless", "friendsLine", "recentHead", "back" }) do
      add(name, p[name])
    end
    for i, t in ipairs(p.tabs) do add("tab " .. i, t) end
    for i, b in ipairs(p.rows) do
      for _, part in ipairs({ "name", "key", "state", "endless" }) do
        local f = b[part]
        add("row " .. i .. "'s " .. part, f)
        if f:IsVisible() then
          check(T.textUnits(f:GetText() or "", f.lineHeight) <= f.w, "row " .. i .. "'s " .. part .. " fits: " .. (f:GetText() or ""))
        end
      end
    end
    for i, f in ipairs(p.recent) do add("recent run " .. i, f) end
    return #boxes
  end
  local shown = 0
  for _, b in ipairs(p.rows) do shown = shown + (b:IsShown() and 1 or 0) end
  eq(shown .. " " .. p.friendsLine:GetText(), "13 And 8 more.", "twenty friends and the player: the rows shown, and the rest told")
  layout("a long list")
  c.click(p.tabs[1])
  layout("the player's own records")
  ns.Friends.setOn(false)
  c.click(p.tabs[2])
  layout("off")
  c.friends = {}
  ns.Friends.setOn(true)
  c.advance(6, STEP)
  eq(p.friendsLine:GetText(), ns.L.FRIENDS_NONE, "no friend heard from")
  layout("no friend")
end, nil, 1)

test("friends: hovering a friend's row says whose run it is, with which class, and what playing it again found", function()
  local a = player("Maren Ashfield", { best = record("win") })
  local b = player("Tobin Hale", { best = record("win2"), endless = record("endless") })
  befriend(a, b)
  local p = openFriends(a)
  settle(a, b)
  a.c.hover(p.rows[1])
  local r = Records.fromWorld(T.legacyRun("endless"))
  eq(a.c.tooltip.title .. " | " .. table.concat(a.c.tooltip.lines, " | "), "Tobin Hale | Best win: +2 with the CLASS_LEGACY."
    .. " | Your copy played this run again, and it ended as your friend's copy recorded it. | Best Endless: +1, wave "
    .. r.wave .. " with the CLASS_LEGACY (Verified)", "a friend's row")
  a.c.hover(p.rows[2])
  eq(a.c.tooltip.title .. " | " .. a.c.tooltip.lines[2], "You | " .. a.ns.L.RECORD_VERIFIED_TIP, "the player's own")
end, nil, 1)
