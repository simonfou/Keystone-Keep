-- Endless in the window (design.md section 5): any win offers it on the
-- victory screen as a button, not a tile; it carries the run on with the
-- same build, earns no points, and once it ends shows the wave it fell on
-- and goes to the Leaderboard's Endless column (design.md section 9).
-- Built on the legacy set's real win (T.LEGACY_RUNS.win), played by the
-- window to its end.

local T = ...
local test, eq, check = T.test, T.eq, T.check
local Records = T.Sim.Records

local STEP = 0.05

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

-- The legacy win, played from its record up to the tick after its last
-- input and saved as the game saves it at logout, then resumed in a new
-- session whose window plays it to the win. The client, its addon, the
-- won world and the win's record.
local function won()
  local s = Records.encode(Records.fromWorld(T.legacyRun("win")))
  local r = assert(Records.decode(s))
  local rp = assert(Records.replay(r, T.Sim.compile(T.Sim.contentFor(T.LEGACY))))
  local last = r.log.tick[r.log.n]
  while rp.world.tick <= last do eq(Records.advance(rp), nil, "running") end
  local c0 = session()
  c0.fire("PLAYER_LOGOUT")
  local saved = c0.env.KeystoneKeepDB
  saved.run = T.Sim.snapshot(rp.world)
  saved.settings.class = T.LEGACY
  local c, ns = session(saved)
  c.slash("/kk")
  c.click(c.button(ns.L.RESUME))
  local world = ns.Driver.getWorld()
  for _ = 1, 400 do
    if world.status ~= "running" then break end
    c.frame(3 * STEP)
  end
  eq(world.status .. " " .. world.tick, "won " .. r.tick, "the window played the run to its win")
  return c, ns, world, s
end

-- The texts of list top down, joined by sep.
local function topDown(c, list, sep)
  local tops, out = {}, {}
  for _, r in ipairs(list) do tops[r] = select(4, T.sides(c, r)) end
  table.sort(list, function(a, b) return tops[a] > tops[b] end)
  for i, r in ipairs(list) do out[i] = r:GetText() end
  return table.concat(out, sep)
end

-- The end screen's title and line, and its buttons, top down.
local function endScreen(c, ns)
  local _, menu = ns.Window.overlayFrames()
  local texts = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == menu and r:IsVisible() and r.text and r.text ~= "" then
      texts[#texts + 1] = r
    end
  end
  return topDown(c, texts, " / "), topDown(c, T.enabledButtons(c, menu), " | ")
end

-- The run title on the title bar.
local function title(c, ns)
  for _, r in ipairs(c.button(ns.L.PAUSE).parent.children) do
    if r.kind == "FontString" then return r:GetText() end
  end
end

test("endless: the victory screen offers Endless after the next level, its rules on its tooltip; a click carries the run on into the draft after wave 20, the title following its waves", function()
  local c, ns, world = won()
  local L = ns.L
  local _, buttons = endScreen(c, ns)
  eq(buttons, table.concat({ L.NEXT_LEVEL_FMT:format(2), L.ENDLESS, L.RESTART, L.MAIN_MENU }, " | "),
    "the victory screen's buttons")
  c.hover(c.button(L.ENDLESS))
  eq(c.tooltip.title, L.ENDLESS, "the tooltip's title")
  eq(c.tooltip.lines[1], L.ENDLESS_TIP_FMT:format(20, 6, 10, 50),
    "its rules: past wave 20, 6% a wave, a boss every 10 waves, the enrage at wave 50")
  c.click(c.button(L.ENDLESS))
  eq(world.status .. " " .. tostring(world.endless), "running true", "the run goes on, in Endless")
  eq(ns.Panels.current(), "draft", "the draft shows")
  eq(ns.Panels.frames.draft.sub:GetText(), L.DRAFT_ENDLESS_FMT:format(20), "after wave 20")
  eq(title(c, ns), "+1   " .. L.ENDLESS_WAVE_FMT:format(20), "the title names the Endless wave")
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 10 do c.frame(STEP) end
  eq(world.wave, 21, "the first Endless wave started")
  eq(title(c, ns), "+1   " .. L.ENDLESS_WAVE_FMT:format(21), "and the title follows it")
end, nil, 0.9)

test("endless: played to its end in the window, an Endless run names the wave it fell on and is kept beside the win as the class's best Endless, which plays again to Verified", function()
  local c, ns, world, win = won()
  local L = ns.L
  c.click(c.button(L.ENDLESS))
  local frames = 0
  while world.status == "running" do
    if world.draft.open == 1 then c.click(ns.Panels.frames.draft.offers[1]) end
    c.frame(3 * STEP)
    frames = frames + 1
    check(frames < 20000, "the run ends")
  end
  eq(world.status, "lost", "the Endless run fell")
  local wave = world.wave
  check(wave > 20, "past wave 20: " .. wave)
  local texts, buttons = endScreen(c, ns)
  eq(texts, L.ENDLESS_OVER .. " / " .. L.ENDLESS_FELL_FMT:format(wave) .. "\n" .. L.ENDLESS_BEST_FMT:format(1, wave),
    "the end screen: the wave it fell on, a new best Endless")
  eq(buttons, table.concat({ L.NEXT_LEVEL_FMT:format(2), L.RESTART, L.MAIN_MENU }, " | "), "no Endless again")
  local store = ns.db.records
  eq(store.best[T.LEGACY].s, win, "the win kept as the class's best")
  local r = assert(Records.decode(store.endless[T.LEGACY].s))
  eq(("%s %d %d %s"):format(r.status, r.keystone, r.wave, tostring(Records.isEndless(r))), "lost 1 " .. wave .. " true",
    "the Endless run kept as its best Endless")
  local e1, e2 = store.recent[1], store.recent[2]
  eq(("%s %d %s | %s %d %s"):format(e1.status, e1.wave, tostring(e1.endless), e2.status, e2.wave, tostring(e2.endless)),
    ("lost %d true | won 20 nil"):format(wave), "the recent runs: the Endless run, then the win")
  c.click(c.button(L.MAIN_MENU))
  c.click(ns.Menu.tile("records"))
  local p = ns.Panels.frames.records
  frames = 0
  repeat
    c.frame(STEP)
    frames = frames + 1
    check(frames < 4000, "the replays end")
  until store.best[T.LEGACY].verdict and store.endless[T.LEGACY].verdict
  eq(store.best[T.LEGACY].verdict .. " " .. store.endless[T.LEGACY].verdict, "verified verified", "both played again")
  c.frame(STEP)
  local row
  for _, b in ipairs(p.rows) do
    if b:IsShown() and b.name:GetText() == L["CLASS_" .. T.LEGACY] then row = b end
  end
  eq(row.endless:GetText(), ("+1 w%d"):format(wave), "the Endless column")
  eq(p.recent[1]:GetText(), L.RECENT_ENDLESS_FMT:format("CLASS_LEGACY", 1, wave), "first among the recent runs")
end, nil, 2.5)

-- A run saved in Endless resumes in Endless after a reload; once it ends,
-- the records note it once, as an Endless run.
test("endless: an Endless run resumed after a reload is noted once when it ends", function()
  local r = assert(Records.decode(Records.encode(Records.fromWorld(T.legacyRun("endless")))))
  local rp = assert(Records.replay(r, T.Sim.compile(T.Sim.contentFor(T.LEGACY))))
  local last = r.log.tick[r.log.n]
  while rp.world.tick <= last do eq(Records.advance(rp), nil, "running") end
  local c0 = session()
  c0.fire("PLAYER_LOGOUT")
  local saved = c0.env.KeystoneKeepDB
  saved.run = T.Sim.snapshot(rp.world)
  saved.settings.class = T.LEGACY
  local c, ns = session(saved)
  c.slash("/kk")
  c.click(c.button(ns.L.RESUME))
  local world = ns.Driver.getWorld()
  check(world.endless, "resumed in Endless")
  for _ = 1, 2000 do
    if world.status ~= "running" then break end
    c.frame(3 * STEP)
  end
  eq(world.status .. " " .. world.tick, "lost " .. r.tick, "the window played it to its recorded end")
  local recent = ns.db.records.recent
  eq(#recent, 1, "noted once")
  eq(("%s %d %s"):format(recent[1].status, recent[1].wave, tostring(recent[1].endless)), "lost 31 true", "as an Endless run")
  eq(ns.db.records.endless[T.LEGACY].s, Records.encode(r), "its record, the class's best Endless")
end, nil, 1.3)
