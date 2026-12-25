-- The leaderboard's records (Sim.Records), from design.md section 9 and
-- the leaderboard the player chose to build on keystone records: each
-- class's best win kept whole enough to play again, checked by playing it
-- again; the rules version it was played under; the last runs played.
-- Built on real runs of the legacy set (T.LEGACY_RUNS), which no class
-- file changes.

local T = ...
local Sim = T.Sim
local Records = Sim.Records
local test, eq, check = T.test, T.eq, T.check

-- What the legacy runs are: their end, tick and inputs logged. The
-- full-loadout win logs 20 picks, 19 placements and its ultimate.
local RUNS = {
  win = { status = "won", wave = 20, tick = 9793, inputs = 21 },
  fullWin = { status = "won", wave = 20, tick = 10878, inputs = 40 },
  win2 = { status = "won", wave = 20, tick = 9981, inputs = 21 },
  loss = { status = "lost", wave = 17, tick = 9169, inputs = 17 },
}

local function run(name)
  local w = T.legacyRun(name)
  local want = RUNS[name]
  eq(("%s %d %d %d"):format(w.status, w.wave, w.tick, w.inputLog.n),
    ("%s %d %d %d"):format(want.status, want.wave, want.tick, want.inputs), name .. ": the fixture's run")
  return w
end

local function spec()
  return Sim.compile(Sim.contentFor(T.LEGACY))
end

-- Plays record r again to its verdict; the verdict and the ticks played.
local function verdictOf(r)
  local rp, why = Records.replay(r, spec())
  if not rp then return why, 0 end
  local steps = 0
  while true do
    local v = Records.advance(rp)
    steps = steps + 1
    if v then return v, steps end
    check(steps <= r.tick + 1, "the replay ends")
  end
end

-- Record s with fields changed and its checksum taken again, as a hand
-- that knows the format would.
local function forged(s, change)
  local r = assert(Records.decode(s))
  change(r)
  return Records.encode(r)
end

test("records: a won run's record decodes to what it holds; one edited by hand, cut short or of another kind is refused", function()
  local w = run("fullWin")
  local s = Records.encode(Records.fromWorld(w))
  eq(s:sub(1, 2), "KR", "a record opens with KR")
  local r = assert(Records.decode(s))
  eq(("%s %d %d %d %d %d"):format(r.class, r.keystone, r.wave, r.tick, r.seed, r.log.n),
    ("%s %d %d %d %d %d"):format(T.LEGACY, 1, 20, 10878, 8919, 40), "class, keystone, wave, tick, seed, inputs")
  eq(r.status, "won", "status")
  eq(r.sim, Sim.SIM_VERSION, "the rules version: the simulation's")
  eq(r.content, spec().hash, "the class content's hash")
  eq(r.nodes .. " " .. r.ult .. " " .. table.concat(r.keep, ","),
    w.header.nodes .. " " .. w.header.ult .. " " .. table.concat(w.header.keep, ","), "the run's talents and Keep ranks")
  eq(r.hash, Sim.hash(w), "the world's hash at the end")
  eq(Records.encode(r), s, "written again, the same text")
  -- The keystone raised by hand, the checksum left as it was: the text up
  -- to the last token (an uppercase letter ends each) is the edited
  -- record's, the last token the original's.
  local function checksum(text) return text:match("(%l*%u)$") end
  local raised = forged(s, function(e) e.keystone = 2 end)
  local edited = raised:sub(1, #raised - #checksum(raised)) .. checksum(s)
  check(edited ~= raised, "the checksum left as it was differs from the one taken again")
  local d, why = Records.decode(edited)
  eq(d, nil, "an edited record")
  eq(why, "record checksum mismatch", "why")
  eq(select(2, Records.decode(s:sub(1, -2))) ~= nil, true, "a record cut short is refused")
  eq(select(2, Records.decode(s .. "a")), "record has trailing data", "a record with more after its checksum")
  eq(select(2, Records.decode(Sim.snapshot(Sim.newRun({ seed = 1, keystone = 1, class = T.LEGACY })))), "not a record",
    "a saved run")
  eq(select(2, Records.decode(7)), "record is not a string", "a number")
end, nil, 1.0)

test("records: a won run and a lost run each play again from their records to verified, one tick at a time", function()
  for _, name in ipairs({ "fullWin", "loss" }) do
    local w = run(name)
    local r = assert(Records.decode(Records.encode(Records.fromWorld(w))))
    local rp = assert(Records.replay(r, spec()))
    eq(table.concat({ Records.progress(rp) }, "/"), "0/" .. RUNS[name].tick, name .. ": progress at the start")
    local v, steps = verdictOf(r)
    eq(v, Records.VERIFIED, name .. ": the verdict")
    eq(steps, RUNS[name].tick, name .. ": one advance a tick")
  end
end, nil, 1.8)

-- The window steps a run every frame, a draft open or not: steps that
-- apply no input while a draft waits, then one input a frame as the
-- clicks come. A replay queues a tick's inputs at once and takes no such
-- step.
test("records: a run stepped while its drafts wait, one input a step, plays again from its record to verified", function()
  local ref = run("fullWin")
  local log = ref.inputLog
  local live = Sim.newRun(T.deepCopy(ref.header))
  local c, idle = 1, 0
  while live.status == "running" do
    if live.draft.open == 1 then
      local tick = live.tick
      for _ = 1, 3 do
        Sim.step(live)
        idle = idle + 1
      end
      eq(live.tick, tick, "a waiting draft holds the tick")
      check(c <= log.n and log.tick[c] == tick, "the log has the draft's input at tick " .. tick)
      check(Sim.queueInput(live, log.kind[c], log.a[c], log.b[c]), "input " .. c .. " taken")
      c = c + 1
    else
      while c <= log.n and log.tick[c] == live.tick do
        check(Sim.queueInput(live, log.kind[c], log.a[c], log.b[c]), "input " .. c .. " taken")
        c = c + 1
      end
    end
    Sim.step(live)
  end
  eq(idle, 3 * 20, "three idle steps in each of the 20 drafts")
  eq(c, log.n + 1, "every input taken")
  eq(live.status .. " " .. live.tick, "won " .. RUNS.fullWin.tick, "the same end")
  local r = assert(Records.decode(Records.encode(Records.fromWorld(live))))
  eq(verdictOf(r), Records.VERIFIED, "its record plays again to verified")
end, nil, 1.5)

test("records: a record changed to claim more, with its checksum taken again, plays again to differs", function()
  local s = Records.encode(Records.fromWorld(run("win")))
  local lost = Records.encode(Records.fromWorld(run("loss")))
  local cases = {
    { "a higher keystone", s, function(r) r.keystone = 2 end },
    { "an input dropped", s, function(r)
        local log = r.log
        for i = 1, log.n - 1 do
          log.tick[i], log.kind[i], log.mask[i], log.a[i], log.b[i] =
            log.tick[i + 1], log.kind[i + 1], log.mask[i + 1], log.a[i + 1], log.b[i + 1]
        end
        log.n = log.n - 1
      end },
    { "a pick at a tick no draft is open", s, function(r) r.log.tick[2] = r.log.tick[2] + 1 end },
    { "another end hash", s, function(r) r.hash = r.hash + 1 end },
    { "a loss claimed as a win", lost, function(r) r.status = "won" end },
    { "a win claimed a tick earlier", s, function(r) r.tick = r.tick - 1 end },
  }
  for _, case in ipairs(cases) do
    local r = assert(Records.decode(forged(case[2], case[3])), case[1] .. ": decodes")
    eq(verdictOf(r), Records.DIFFERS, case[1])
  end
end, nil, 2.2)

test("records: a record of another rules version or other class content is not played again", function()
  local s = Records.encode(Records.fromWorld(run("win")))
  for _, case in ipairs({
    { "an older simulation", function(r) r.sim = Sim.SIM_VERSION - 1 end },
    { "other content", function(r) r.content = r.content + 1 end },
  }) do
    local r = assert(Records.decode(forged(s, case[2])))
    local rp, why = Records.replay(r, spec())
    eq(rp, nil, case[1] .. ": no replay")
    eq(why, "rules", case[1] .. ": why")
  end
end, nil, 0.4)

-- design.md section 9: older records show as unverified until beaten.
test("records: the last five runs, newest first; a class's best win gives way to a higher keystone, or to its own when it cannot be verified", function()
  local win, win2, loss = run("win"), run("win2"), run("loss")
  local store = Records.load(nil)
  eq(Records.note(store, loss), false, "a loss is no best")
  eq(store.best[T.LEGACY], nil, "no best yet")
  eq(Records.note(store, win), true, "the first win is the best")
  local first = store.best[T.LEGACY]
  eq(first.s, Records.encode(Records.fromWorld(win)), "its record")
  eq(first.verdict, nil, "not played again yet")
  eq(Records.note(store, win), false, "a win at the same keystone keeps the best")
  check(store.best[T.LEGACY] == first, "the same entry")
  eq(Records.note(store, win2), true, "a higher keystone beats it")
  eq(Records.decode(store.best[T.LEGACY].s).keystone, 2, "the best is the keystone 2 win")
  eq(Records.note(store, win), false, "a lower keystone does not")
  local seen = {}
  for i, e in ipairs(store.recent) do
    seen[i] = ("%s+%d %s %d"):format(e.class, e.keystone, e.status, e.wave)
    eq(e.sim, Sim.SIM_VERSION, "recent " .. i .. ": its rules version")
  end
  eq(table.concat(seen, ", "), table.concat({ "LEGACY+1 won 20", "LEGACY+2 won 20", "LEGACY+1 won 20",
    "LEGACY+1 won 20", "LEGACY+1 lost 17" }, ", "), "five runs, newest first")
  Records.note(store, loss)
  eq(#store.recent, Records.RECENT_MAX, "never more than five")
  eq(store.recent[1].status .. " " .. store.recent[5].status, "lost won", "the new loss first, the oldest loss dropped")

  -- A best that cannot be verified keeps its place against a lower win
  -- and gives way to a win at its keystone.
  local s2 = Records.encode(Records.fromWorld(win2))
  local olderRules = forged(s2, function(r) r.sim = r.sim - 1 end)
  for _, case in ipairs({
    { "under older rules", { s = olderRules } },
    { "under older content", { s = forged(s2, function(r) r.content = r.content + 1 end) } },
    { "found to differ", { s = s2, verdict = Records.DIFFERS } },
  }) do
    store.best[T.LEGACY] = case[2]
    eq(Records.note(store, win), false, case[1] .. ": a lower win keeps it")
    check(store.best[T.LEGACY] == case[2], case[1] .. ": the same entry")
    eq(Records.note(store, win2), true, case[1] .. ": a win at its keystone takes its place")
    eq(store.best[T.LEGACY].s, s2, case[1] .. ": the new win's record")
  end
  -- A verified best keeps its place against a win at its keystone.
  store.best[T.LEGACY] = { s = s2, verdict = Records.VERIFIED }
  eq(Records.note(store, win2), false, "a verified best stays")
  -- A best that no longer decodes gives way to any win.
  store.best[T.LEGACY] = { s = "KRbroken" }
  eq(Records.note(store, win), true, "a broken best gives way")
end, nil, 0.8)

-- A review before the first release found that one damaged key emptied
-- every best win, and that a damaged recent run took the older ones along.
test("records: saved records are made whole: a malformed best or recent run is dropped alone, and the load returns what it dropped", function()
  local s = Records.encode(Records.fromWorld(run("win")))
  local saved = {
    best = {
      LEGACY = { s = s, verdict = "verified" },
      PRIEST = { s = s, verdict = "trusted" },
      MAGE = { s = 12 },
      WARRIOR = "KRtext",
      [true] = { s = s },
    },
    recent = {
      { class = "LEGACY", keystone = 1, status = "won", wave = 20, sim = 44 },
      { class = "PRIEST", keystone = 3, status = "lost", wave = 9, sim = 43 },
      { class = "MAGE", keystone = 0, status = "won", wave = 20, sim = 44 },
      { class = "DRUID", keystone = 2, status = "won", wave = 20, sim = 44 },
    },
  }
  local store, dropped = Records.load(saved)
  check(store == saved, "repaired in place")
  eq(table.concat(T.sortedKeysAny(store.best), " "), "LEGACY PRIEST", "the bests kept")
  eq(store.best.LEGACY.verdict, "verified", "a verdict it knows")
  eq(store.best.PRIEST.verdict, nil, "a verdict it does not know, dropped")
  local recent = {}
  for i, e in ipairs(store.recent) do recent[i] = e.class end
  eq(table.concat(recent, " "), "LEGACY PRIEST DRUID", "the recent run after the keystone 0 one moves up")
  eq(T.fp(dropped), T.fp({
    best = { PRIEST = { verdict = "trusted" }, MAGE = { s = 12 }, WARRIOR = "KRtext", [true] = { s = s } },
    recent = { [3] = { class = "MAGE", keystone = 0, status = "won", wave = 20, sim = 44 } },
  }), "what was dropped")
  eq(select(2, Records.load(store)), nil, "loaded again, nothing more to drop")
  for _, case in ipairs({ { "a store of the wrong shape", { best = "x", recent = 5 } }, { "no saved records", nil } }) do
    local empty = Records.load(case[2])
    eq(next(empty.best), nil, case[1] .. ": no best")
    eq(#empty.recent, 0, case[1] .. ": no recent run")
  end
end, nil, 0.4)
