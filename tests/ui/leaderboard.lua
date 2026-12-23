-- The Leaderboard panel, chosen on 2026-12-21 as the leaderboard of
-- design.md section 9 built on keystone records first: the player's own
-- best win with each class, played again to verify it while the panel
-- shows and never in combat, the rules version, and the last runs. The
-- exchange with friends stays off. Built on real runs of the legacy set
-- (T.LEGACY_RUNS, tests/engine/e20_records.lua), offered after the
-- classes.

local T = ...
local test, eq, check = T.test, T.eq, T.check
local Records = T.Sim.Records

local STEP = 0.05
-- The verifier's cap on ticks a frame (UI/Leaderboard.lua MAX_TICKS): the
-- mock's profiling clock stands still within a frame, as a client's
-- without one does.
local MAX_TICKS = 50
local GOOD, BAD, GREY = "0.20,1.00,0.20", "1.00,0.40,0.40", "0.75,0.75,0.75"

local function rgb(t) return ("%.2f,%.2f,%.2f"):format(t[1], t[2], t[3]) end

-- A client whose classes include the legacy set, with saved as its saved
-- variables, logged in.
local function session(saved)
  local c = T.client({ saved = saved })
  local ns = c.loadAddon()
  T.loadLegacy(ns)
  local classes = ns.Content.classes
  classes[#classes + 1] = T.LEGACY
  c.fire("ADDON_LOADED", T.Loader.ADDON)
  c.fire("PLAYER_LOGIN")
  c.fire("PLAYER_ENTERING_WORLD")
  c.takePrinted()
  return c, ns
end

-- The saved variables a client writes at logout, with change applied.
local function savedWith(change)
  local c = session()
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  change(saved)
  return saved
end

local function record(name, change)
  local r = Records.fromWorld(T.legacyRun(name))
  if change then change(r) end
  return Records.encode(r)
end

-- The Leaderboard, opened from the setup panel.
local function open(c, ns)
  if not ns.Window.isShown() then c.slash("/kk") end
  eq(ns.Panels.current(), "setup", "the setup panel")
  c.click(ns.Menu.tile("records"))
  eq(ns.Panels.current(), "records", "the Leaderboard")
  return ns.Panels.frames.records
end

-- The shown rows, top down, as "name key state".
local function rowTexts(p)
  local out = {}
  for _, b in ipairs(p.rows) do
    if b:IsShown() then
      out[#out + 1] = ("%s %s %s"):format(b.name:GetText(), b.key:GetText(), b.state:GetText())
    end
  end
  return out
end

local function rowOf(p, ns, class)
  for _, b in ipairs(p.rows) do
    if b:IsShown() and b.name:GetText() == (ns.L["CLASS_" .. class]) then return b end
  end
end

-- Counts the verifier's ticks, played through.
local function countTicks(ns)
  local R = ns.Sim.Records
  local advance, n = R.advance, { ticks = 0 }
  R.advance = function(rp)
    n.ticks = n.ticks + 1
    return advance(rp)
  end
  return n
end

-- Frames until the legacy row's state is no longer a replay under way;
-- the frames taken and the most ticks one frame played.
local function untilVerdict(c, ns, p, count)
  local frames, most = 0, 0
  repeat
    local before = count.ticks
    c.frame(STEP)
    frames = frames + 1
    most = math.max(most, count.ticks - before)
    check(frames < 2000, "the replay ends")
  until ns.Leaderboard.checking() == nil and frames > 1
  return frames, most
end

test("leaderboard: Leaderboard's tile on the setup panel opens it with the rules version; Back returns to setup", function()
  local c, ns = session()
  local L = ns.L
  c.slash("/kk")
  local tile = ns.Menu.tile("records")
  eq(tile.name:GetText(), L.LEADERBOARD, "the tile's name")
  c.hover(tile)
  eq(c.tooltip.title .. " | " .. c.tooltip.lines[1], L.LEADERBOARD .. " | " .. L.LEADERBOARD_TIP, "its tooltip")
  local p = open(c, ns)
  eq(ns.Window.screen, "records", "the window's screen")
  eq(T.overlayProblem(c, ns), nil, "the overlay holds the Leaderboard alone")
  eq(p.title:GetText(), L.LEADERBOARD, "its title")
  eq(p.rules:GetText(), ("Your own records, rules version %d"):format(ns.Sim.SIM_VERSION), "the rules version")
  eq(p.recent[1]:GetText(), L.RECENT_NONE, "no runs yet")
  c.click(p.back)
  eq(ns.Panels.current(), "setup", "Back: the setup panel")
  eq(T.overlayProblem(c, ns), nil, "the overlay holds the setup panel alone")
end, nil, 0.6)

test("leaderboard: a win the window plays to its end is kept, plays again to Verified while the panel shows, and stays verified after a reload", function()
  -- The legacy win's run as the game saves it at logout, played from its
  -- record up to the tick after its last input: the window plays the
  -- rest.
  local r = assert(Records.decode(record("win")))
  local rp = assert(Records.replay(r, T.Sim.compile(T.Sim.contentFor(T.LEGACY))))
  local last = r.log.tick[r.log.n]
  while rp.world.tick <= last do eq(Records.advance(rp), nil, "running") end
  local saved = savedWith(function(s)
    s.run = T.Sim.snapshot(rp.world)
    s.settings.class = T.LEGACY
  end)
  local c, ns = session(saved)
  local L = ns.L
  c.slash("/kk")
  c.click(c.button(L.RESUME))
  local world = ns.Driver.getWorld()
  for _ = 1, 400 do
    if world.status ~= "running" then break end
    c.frame(3 * STEP)
  end
  eq(world.status .. " " .. world.tick, "won " .. r.tick, "the window played the run to its win")
  local store = ns.db.records
  eq(store.best[T.LEGACY].s, record("win"), "kept as the class's best, whole")
  eq(store.best[T.LEGACY].verdict, nil, "not played again yet")
  eq(("%s %d %s %d"):format(store.recent[1].class, store.recent[1].keystone, store.recent[1].status,
    store.recent[1].wave), "LEGACY 1 won 20", "first among the recent runs")
  c.click(c.button(L.MAIN_MENU))
  local p = open(c, ns)
  local row = rowOf(p, ns, T.LEGACY)
  eq(row.state:GetText(), L.RECORD_WAITING, "before a frame: not checked yet")
  local count = countTicks(ns)
  c.frame(STEP)
  eq(ns.Leaderboard.checking(), T.LEGACY, "the first frame starts its replay")
  eq(count.ticks, 0, "and plays no tick")
  c.frame(STEP)
  eq(row.state:GetText(), "Checking 0%", "a frame of 50 ticks: under 1% of the run")
  local frames, most = untilVerdict(c, ns, p, count)
  eq(count.ticks, r.tick, "every tick of the run played once")
  eq(most, MAX_TICKS, "at most 50 ticks a frame")
  check(frames >= math.ceil((r.tick - MAX_TICKS) / MAX_TICKS), "spread over frames: " .. frames)
  eq(row.state:GetText(), L.RECORD_VERIFIED, "Verified")
  eq(rgb(row.state.textColor), GOOD, "in green")
  eq(store.best[T.LEGACY].verdict, "verified", "the verdict kept with the record")
  eq(p.recent[1]:GetText(), "CLASS_LEGACY +1: won", "the win first among the recent runs")

  c.fire("PLAYER_LOGOUT")
  local c2, ns2 = session(c.env.KeystoneKeepDB)
  local count2 = countTicks(ns2)
  -- The won run is back on its victory screen (tests/ui/endless.lua).
  c2.slash("/kk")
  c2.click(c2.button(L.MAIN_MENU))
  local p2 = open(c2, ns2)
  eq(rowOf(p2, ns2, T.LEGACY).state:GetText(), L.RECORD_VERIFIED, "after a reload: Verified")
  for _ = 1, 5 do c2.frame(STEP) end
  eq(ns2.Leaderboard.checking(), nil, "nothing plays again")
  eq(count2.ticks, 0, "no tick played")
end, nil, 1.8)

test("leaderboard: the replay plays only while the panel shows, never in combat, and a record edited to claim more ends Replay differs", function()
  -- The legacy win claimed at keystone 2, its checksum taken again.
  local s = record("win", function(r) r.keystone = 2 end)
  local saved = savedWith(function(sv) sv.records = { best = { [T.LEGACY] = { s = s } } } end)
  local c, ns = session(saved)
  local L = ns.L
  local count = countTicks(ns)
  local p = open(c, ns)
  c.frame(STEP)
  c.frame(STEP)
  eq(count.ticks, MAX_TICKS, "a frame plays 50 ticks")
  c.click(p.back)
  for _ = 1, 5 do c.frame(STEP) end
  eq(count.ticks, MAX_TICKS, "on the setup panel: none")
  c.click(ns.Menu.tile("records"))
  c.frame(STEP)
  eq(count.ticks, 2 * MAX_TICKS, "the panel again: it goes on")
  c.slash("/kk")
  check(not ns.Window.isShown(), "the window closed")
  for _ = 1, 5 do c.frame(STEP) end
  eq(count.ticks, 2 * MAX_TICKS, "the window closed: none")
  c.slash("/kk")
  eq(ns.Panels.current(), "records", "the window opens on the Leaderboard")
  c.frame(STEP)
  eq(count.ticks, 3 * MAX_TICKS, "it goes on")
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  for _ = 1, 5 do c.frame(STEP) end
  eq(count.ticks, 3 * MAX_TICKS, "in combat: none")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  eq(ns.Panels.current(), "records", "after combat, the Leaderboard again")
  c.frame(STEP)
  eq(count.ticks, 4 * MAX_TICKS, "out of combat it goes on")
  untilVerdict(c, ns, p, count)
  local row = rowOf(p, ns, T.LEGACY)
  eq(row.key:GetText() .. " " .. row.state:GetText(), "+2 " .. L.RECORD_DIFFERS, "the claimed keystone, Replay differs")
  eq(rgb(row.state.textColor), BAD, "in red")
  eq(ns.db.records.best[T.LEGACY].verdict, "differs", "the verdict kept")
  c.hover(row)
  eq(c.tooltip.title .. " | " .. c.tooltip.lines[1], "CLASS_LEGACY | " .. L.RECORD_DIFFERS_TIP, "its tooltip")
end, nil, 1.0)

-- The panel's look with a record in each state, kept as the game saves
-- them: a verified win; under the Mage, another class's win raised to +4
-- by hand, which differs before it plays; one won under the last rules
-- version; a best won before records were kept; and five recent runs.
-- The best Endless runs likewise: the legacy one verified, the Mage's
-- another class's raised to +4 and wave 33, the Priest's under the last
-- rules version.
local function everyState()
  return savedWith(function(s)
    local P = T.Sim.Progress
    for class, best in pairs({ WARRIOR = 5, MAGE = 4, PRIEST = 3, LEGACY = 1 }) do
      P.class(s.profile, class).best = best
    end
    s.records = {
      best = {
        [T.LEGACY] = { s = record("win"), verdict = "verified" },
        MAGE = { s = record("win", function(r) r.keystone = 4 end) },
        PRIEST = { s = record("win", function(r) r.class, r.keystone, r.sim = "PRIEST", 3, r.sim - 1 end) },
      },
      endless = {
        [T.LEGACY] = { s = record("endless"), verdict = "verified" },
        MAGE = { s = record("endless", function(r) r.keystone, r.wave = 4, 33 end) },
        PRIEST = { s = record("endless", function(r) r.class, r.keystone, r.sim = "PRIEST", 3, r.sim - 1 end) },
      },
      recent = {
        { class = "LEGACY", keystone = 1, status = "won", wave = 20, sim = T.Sim.SIM_VERSION },
        { class = "WARRIOR", keystone = 6, status = "lost", wave = 14, sim = T.Sim.SIM_VERSION },
        { class = "PRIEST", keystone = 4, status = "lost", wave = 9, sim = T.Sim.SIM_VERSION },
        { class = "WARLOCK", keystone = 1, status = "lost", wave = 20, sim = T.Sim.SIM_VERSION },
        { class = "PRIEST", keystone = 3, status = "won", wave = 20, sim = T.Sim.SIM_VERSION - 1 },
      },
    }
  end)
end

test("leaderboard: a row a class, verified records first, then those that cannot be verified, then no win, each by keystone; every state explained", function()
  local c, ns = session(everyState())
  local L = ns.L
  local p = open(c, ns)
  local count = countTicks(ns)
  for _ = 1, 3 do c.frame(STEP) end
  eq(count.ticks, 0, "no tick played: the Mage's record differs before it plays")
  eq(ns.db.records.best.MAGE.verdict, "differs", "its verdict kept")
  local want = {
    "CLASS_LEGACY +1 " .. L.RECORD_VERIFIED,
    L.CLASS_WARRIOR .. " +5 " .. L.RECORD_UNKEPT,
    L.CLASS_MAGE .. " +4 " .. L.RECORD_DIFFERS,
    L.CLASS_PRIEST .. " +3 " .. L.RECORD_OLDER,
  }
  for _, class in ipairs(ns.Main.classes()) do
    if not ({ WARRIOR = true, MAGE = true, PRIEST = true, LEGACY = true })[class] then
      want[#want + 1] = L["CLASS_" .. class] .. "  " .. L.RECORD_NO_WIN
    end
  end
  eq(#want, #ns.Main.classes(), "one row a class")
  eq(table.concat(rowTexts(p), " | "), table.concat(want, " | "), "the rows, ranked")
  local colours = {}
  for i = 1, 4 do colours[i] = rgb(p.rows[i].state.textColor) end
  eq(table.concat(colours, " "), table.concat({ GOOD, GREY, BAD, GREY }, " "), "green, grey, red, grey")
  local tips = {
    { T.LEGACY, L.RECORD_VERIFIED_TIP },
    { "WARRIOR", L.RECORD_UNKEPT_TIP },
    { "MAGE", L.RECORD_DIFFERS_TIP },
    { "PRIEST", ("Won under rules version %d. A record counts under the rules it was won with: win this keystone "
      .. "again to replace it."):format(T.Sim.SIM_VERSION - 1) },
    { "DRUID", L.RECORD_NOWIN_TIP },
  }
  for _, tip in ipairs(tips) do
    local row = rowOf(p, ns, tip[1])
    c.hover(row)
    check(c.tooltip.owner == row, tip[1] .. ": the tooltip is the row's")
    eq(c.tooltip.lines[1], tip[2], tip[1] .. ": its tooltip")
  end
  local recent = {}
  for i = 1, #p.recent do recent[i] = p.recent[i]:GetText() end
  eq(table.concat(recent, " | "), table.concat({ "CLASS_LEGACY +1: won", L.CLASS_WARRIOR .. " +6: fell on wave 14",
    L.CLASS_PRIEST .. " +4: fell on wave 9", L.CLASS_WARLOCK .. " +1: fell on wave 20", L.CLASS_PRIEST .. " +3: won" },
    " | "), "the recent runs, newest first, as saved")
end, nil, 0.8)

test("leaderboard: the Endless column shows each class's best Endless run in its replay's colour, the row's tooltip names it, and rows of equal best keystone rank by it", function()
  -- Beside everyState's, two more +5 wins kept before records were, the
  -- Hunter's with an Endless to wave 30 at +2 and the Warlock's to wave
  -- 25: both rank above the Warrior's, which has none.
  local saved = everyState()
  local P = T.Sim.Progress
  for class, wave in pairs({ HUNTER = 30, WARLOCK = 25 }) do
    P.class(saved.profile, class).best = 5
    saved.records.endless[class] = { s = record("endless", function(r) r.class, r.keystone, r.wave = class, 2, wave end) }
  end
  local c, ns = session(saved)
  local L = ns.L
  local p = open(c, ns)
  for _ = 1, 8 do c.frame(STEP) end
  eq(p.headEndless:GetText(), L.RECORD_ENDLESS, "the column's head")
  local want = {
    { T.LEGACY, "+1 w31", GOOD, L.RECORD_VERIFIED },
    { "HUNTER", "+2 w30", GREY, L.RECORD_OLDER },
    { "WARLOCK", "+2 w25", GREY, L.RECORD_OLDER },
    { "WARRIOR", "", nil },
    { "MAGE", "+4 w33", BAD, L.RECORD_DIFFERS },
    { "PRIEST", "+3 w31", GREY, L.RECORD_OLDER },
  }
  local names, got = {}, {}
  for i, row in ipairs(want) do
    names[i] = L["CLASS_" .. row[1]]
    local b = p.rows[i]
    got[i] = b.name:GetText()
    eq(b.endless:GetText(), row[2], row[1] .. ": its Endless cell")
    c.hover(b)
    if row[3] then
      eq(rgb(b.endless.textColor), row[3], row[1] .. ": in its replay's colour")
      eq(c.tooltip.lines[2], L.RECORD_ENDLESS_TIP_FMT:format(tonumber(row[2]:match("%+(%d+)")),
        tonumber(row[2]:match("w(%d+)")), row[4]), row[1] .. ": the tooltip's second line")
    else
      eq(c.tooltip.lines[2], nil, row[1] .. ": no second line")
    end
  end
  eq(table.concat(got, " | "), table.concat(names, " | "), "the rows, the +5 wins ranked by their Endless runs")
end, nil, 0.7)

test("leaderboard: a win kept as a class's best Endless plays no tick and ends Replay differs", function()
  local saved = savedWith(function(s)
    s.records = { endless = { [T.LEGACY] = { s = record("win") } } }
  end)
  local c, ns = session(saved)
  local count = countTicks(ns)
  local p = open(c, ns)
  for _ = 1, 3 do c.frame(STEP) end
  eq(count.ticks, 0, "no tick played")
  eq(ns.db.records.endless[T.LEGACY].verdict, "differs", "its verdict kept")
  local row = rowOf(p, ns, T.LEGACY)
  eq(row.endless:GetText() .. " " .. rgb(row.endless.textColor), "+1 w20 " .. BAD, "the win's wave, in red")
end, nil, 0.6)

-- An honest lost run copied by hand into the best map: its replay ends as
-- recorded, so only its status tells it from a win (Records.note keeps
-- wins alone there).
test("leaderboard: a lost run kept as a class's best win plays no tick and ends Replay differs", function()
  local saved = savedWith(function(s)
    s.records = { best = { [T.LEGACY] = { s = record("loss") } } }
  end)
  local c, ns = session(saved)
  local L = ns.L
  local count = countTicks(ns)
  local p = open(c, ns)
  for _ = 1, 3 do c.frame(STEP) end
  eq(count.ticks, 0, "no tick played")
  eq(ns.db.records.best[T.LEGACY].verdict, "differs", "its verdict kept")
  local row = rowOf(p, ns, T.LEGACY)
  eq(row.key:GetText() .. " " .. row.state:GetText() .. " " .. rgb(row.state.textColor),
    "+1 " .. L.RECORD_DIFFERS .. " " .. BAD, "the loss's keystone, Replay differs in red")
end, nil, 0.6)

test("leaderboard: every head, row, recent run and Back sit inside the panel, each line's text fits it, and none overlap", function()
  local c, ns = session(everyState())
  local p = open(c, ns)
  for _, size in ipairs({ "default", "smallest" }) do
    if size == "smallest" then ns.Panels.layout(100, 100) end
    local pl, pr, pb, pt = T.sides(c, p)
    local boxes = {}
    local function add(name, r)
      check(T.within(c, r, pl, pr, pb, pt), size .. ": " .. name .. " inside the panel")
      local l, rt, b, t = T.sides(c, r)
      boxes[#boxes + 1] = { l, rt, b, t, name = name }
      if r.kind == "FontString" and r.w then
        local text = r:GetText() or ""
        check(T.textUnits(text, r.lineHeight) * r:GetEffectiveScale() <= rt - l + 1e-6,
          ("%s: %s %q fits its %.0f units"):format(size, name, text, r.w))
        eq(r.wrap, false, size .. ": " .. name .. " is one line")
      end
    end
    add("the title", p.title)
    add("the rules line", p.rules)
    add("the class head", p.headClass)
    add("the best head", p.headKey)
    add("the replay head", p.headState)
    add("the Endless head", p.headEndless)
    for i, b in ipairs(p.rows) do
      if b:IsShown() then
        for _, part in ipairs({ "name", "key", "state", "endless" }) do add("row " .. i .. "'s " .. part, b[part]) end
      end
    end
    add("the recent runs head", p.recentHead)
    for i = 1, #p.recent do add("recent run " .. i, p.recent[i]) end
    add("Back", p.back)
    for i = 2, #boxes do
      for j = 1, i - 1 do
        check(not T.overlap(boxes[i], boxes[j]), size .. ": " .. boxes[j].name .. " and " .. boxes[i].name .. " overlap")
      end
    end
  end
end, nil, 0.8)
