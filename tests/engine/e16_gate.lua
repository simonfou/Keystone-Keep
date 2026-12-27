-- The balance gate's parts (tests/balance.lua and tools/gate.lua): the
-- draft log and its lines, the value-table learner on a hand-made log,
-- the value pickers and breadth on hand-made drafts, the measures the
-- gate reads from logged runs, the gate rules a class may declare, and
-- the tool's commands, its report rows read on hand-made gates of the
-- legacy set, with rules and without, and its loadouts. Ten short runs
-- of the legacy set are played, three of them in a tool process.

local T = ...
local Sim, ns = T.Sim, T.ns
local Balance = T.Balance
local test, eq, check = T.test, T.eq, T.check
local root = T.root

-- A hand-made log: four runs, a Skip (pick 0), a draft with no offers, a
-- Rank card, a key offered both in a starter draft and in a wave draft,
-- and keys whose effects tie.
local HAND_LOG = {
  "1 won 20 0/1/10,20,30 1/2/5,6,7:R 2/1/8,9 3/0/40,41",
  "2 lost 10 0/2/10,20,30 1/1/5,6,7:R 2/2/8,9 3/0/41,40",
  "3 lost 12 0/3/10,20,30 1/3/5,6,7:R 2/0/8,9 3/0/",
  "4 lost 15 0/1/10,20,5 1/2/6,5 2/1/9,8 3/0/40,41",
}

-- Its table, worked out from the definition (outcome 21 for a win, else
-- the wave; prior 10 runs at the mean outcome 14.5 on each side; rows by
-- effect, then key, both descending): 8 and 6, S:30 and 7:R, 41 and 40,
-- 9 and 5 tie on their effect and go by their key.
local HAND_TABLE = table.concat({
  "S:10 1.1667 2 2",
  "8 1.0909 1 3",
  "6 1.0909 1 3",
  "S:5 -0.0455 0 1",
  "41 -0.1923 0 3",
  "40 -0.1923 0 3",
  "S:30 -0.3939 1 2",
  "7:R -0.3939 1 2",
  "9 -0.6667 2 2",
  "5 -0.6667 2 2",
  "S:20 -0.7552 1 3",
}, "\n") .. "\n"

-- Keys 3 and 4 (and 5 and 1) round to the same value but differ in their
-- last bits: the rows go by the unrounded effect, so 3 comes before 4.
local NEAR_LOG = { "1 lost 16 1/0/2,4", "2 won 20 1/2/3,1", "3 lost 11 1/1/4,5" }
local NEAR_TABLE = "5 0.4545 0 1\n1 0.4545 1 0\n2 0.0000 0 1\n3 -0.4545 0 1\n4 -0.4545 1 1\n"

local function parsed(lines)
  local runs = {}
  for k, line in ipairs(lines) do runs[k] = Balance.parseLogLine(line) end
  return runs
end

local function parsedHandLog() return parsed(HAND_LOG) end

test("gate: a draft log line reads back to the same line", function()
  for _, line in ipairs(HAND_LOG) do
    local rec = Balance.parseLogLine(line)
    eq(Balance.logLine(rec.i, rec), line, "round trip")
  end
  local rec = Balance.parseLogLine(HAND_LOG[3])
  eq(rec.i .. " " .. rec.status .. " " .. rec.wave .. " " .. #rec.drafts, "3 lost 12 4", "the run")
  eq(#rec.drafts[4].keys, 0, "a draft with no offers")
  eq(rec.drafts[3].pick, 0, "a Skip")
  eq(table.concat(rec.drafts[2].keys, " "), "5 6 7:R", "the keys")
  check(Balance.parseLogLine("") == nil and Balance.parseLogLine("1 won x") == nil
    and Balance.parseLogLine("1 won 20 0/1") == nil, "not log lines")
end)

test("gate: the learner gives the table worked out for a hand-made log", function()
  local rows, mean, count = Balance.learnValues(parsedHandLog())
  eq(count, 4, "runs")
  eq(mean, 14.5, "mean outcome")
  eq(Balance.tableText(rows), HAND_TABLE, "the table's text")
  local values = Balance.valuesOf(rows)
  eq(values["S:10"], 1.1667, "a value is the rounded effect")
  eq(values["7:R"], -0.3939, "a Rank card's key")
  check(values["10"] == nil and values["S:5"] ~= nil and values["5"] ~= nil, "starter keys go apart")
  local read = Balance.parseTable(HAND_TABLE)
  for key, v in pairs(values) do eq(read[key], v, "the text reads back to the value of " .. key) end
  check(not pcall(Balance.learnValues, {}), "no runs, no table")
  eq(Balance.tableText((Balance.learnValues(parsed(NEAR_LOG)))), NEAR_TABLE, "rows by the unrounded effect")
end)

-- A hand-made world at a draft: offers { id, family, rank }, n the draft
-- number, owned card ids.
local function draftWorld(n, offers, owned)
  local cards, card, rank, picks = {}, {}, {}, {}
  for i, o in ipairs(offers) do
    cards[i] = { id = o[1], family = o[2] or 0, kit = 0, rarity = 0 }
    card[i], rank[i] = i, o[3] or 0
    picks[i] = 0
  end
  for i, o in ipairs(offers) do
    for _, id in ipairs(owned or {}) do
      if o[1] == id then picks[i] = 1 end
    end
  end
  return {
    spec = { cards = cards, cardN = #cards },
    draft = { n = n, offerN = #offers, card = card, rank = rank },
    card = { picks = picks },
  }
end

test("gate: the value picker takes the highest offer, the first on ties, an unknown key as 0, never Skip", function()
  local values = {
    ["5"] = 0.3, ["6"] = 0.5, ["7:R"] = 0.5, ["8"] = -0.2, ["9"] = -0.1, ["S:20"] = 0.4, ["S:10"] = 0.1, ["S:30"] = 0.2,
  }
  local pick = Balance.makePicker("value", nil, values)
  local state = { r = 1 }
  eq(pick(draftWorld(1, { { 5 }, { 6 }, { 7, 0, 2 } }), state), 2, "the first of two highest")
  eq(pick(draftWorld(1, { { 7, 0, 1 }, { 6 } }), state), 1, "a Rank card by its own key")
  eq(pick(draftWorld(1, { { 8 }, { 99 }, { 9 } }), state), 2, "an unknown key counts 0")
  eq(pick(draftWorld(1, { { 8 }, { 9 } }), state), 2, "never Skip, even when every offer rates under 0")
  eq(pick(draftWorld(1, { { 7 }, { 7, 0, 1 } }), state), 2, "a card and its Rank card go apart")
  eq(state.r, 1, "a wave draft draws nothing")
  eq(pick(draftWorld(1, {}), state), 0, "no offer: Skip")
  eq(pick(draftWorld(0, { { 10, 1 }, { 20, 2 }, { 30, 3 } }), state), 2, "the starter draft reads S: keys")
  eq(state.r, 1, "known starters draw nothing")
  -- Unknown starters: 807, 249 and 73 thousandths of 0.001 from the
  -- run's generator (16807, 282475249, 1622650073).
  eq(pick(draftWorld(0, { { 11, 1 }, { 21, 2 }, { 31, 3 } }), state), 1, "unknown starters by the generator")
  eq(state.r, 1622650073, "one draw an unknown starter")
  eq(pick(draftWorld(0, { { 11, 1 }, { 20, 2 } }), { r = 1 }), 2, "a known starter over the unknown one")
  -- An unknown wave key is worth 0 exactly, and an unknown starter that
  -- draws 16807 from r 1 is worth 0.000807.
  local near = Balance.makePicker("value", nil, { ["5"] = 0.0001, ["6"] = -0.0001, ["S:20"] = 0.001, ["S:30"] = 0.0008 })
  eq(near(draftWorld(1, { { 99 }, { 5 } }), { r = 1 }), 2, "a known 0.0001 over an unknown key")
  eq(near(draftWorld(1, { { 6 }, { 99 } }), { r = 1 }), 2, "an unknown key over a known -0.0001")
  eq(near(draftWorld(0, { { 11, 1 }, { 20, 2 } }), { r = 1 }), 2, "a known starter's 0.001 over 0.000807")
  eq(near(draftWorld(0, { { 30, 3 }, { 11, 1 } }), { r = 1 }), 2, "0.000807 over a known starter's 0.0008")
  check(not pcall(Balance.makePicker, "value"), "value needs a table")
  check(not pcall(Balance.makePicker, "valueS4", nil, values), "no family 4")
end)

test("gate: valueS<f> takes family f's starter, then plays as the value picker", function()
  local values = { ["S:10"] = 0.9, ["S:20"] = 0.5, ["S:30"] = 0.1, ["5"] = 0.1, ["6"] = 0.2 }
  local starters = { { 30, 3 }, { 10, 1 }, { 20, 2 } }
  for f, want in ipairs({ 2, 3, 1 }) do
    local state = { r = 1 }
    eq(Balance.makePicker("valueS" .. f, nil, values)(draftWorld(0, starters), state), want, "family " .. f)
    eq(state.r, 1, "the forced starter draws nothing")
  end
  local s2 = Balance.makePicker("valueS2", nil, values)
  eq(s2(draftWorld(1, { { 5 }, { 6 } }), { r = 1 }), 2, "then the highest offer")
  eq(s2(draftWorld(0, { { 30, 3 }, { 10, 1 } }), { r = 1 }), 2, "no starter of the family: the value rule")
end)

test("gate: breadth never takes an owned card while a new one is offered", function()
  local pick = Balance.makePicker("breadth")
  local owned = { 5, 6 }
  for r = 1, 40 do
    local state = { r = r }
    eq(pick(draftWorld(1, { { 5 }, { 8, 0, 1 }, { 7 }, { 6 } }, owned), state), 3, "the one new card, r " .. r)
    check(state.r ~= r, "a draw a draft")
  end
  local seen = {}
  for r = 1, 40 do
    local i = pick(draftWorld(1, { { 5 }, { 7 }, { 6 }, { 9 } }, owned), { r = r })
    check(i == 2 or i == 4, "a new card")
    seen[i] = true
  end
  check(seen[2] and seen[4], "either new card")
  seen = {}
  for r = 1, 40 do seen[pick(draftWorld(1, { { 5 }, { 6 }, { 7, 0, 1 } }, owned), { r = r })] = true end
  check(seen[1] and seen[2] and seen[3], "nothing new: any offer, a Rank card included")
  seen = {}
  for r = 1, 40 do seen[pick(draftWorld(0, { { 10, 1 }, { 20, 2 }, { 30, 3 } }), { r = r })] = true end
  check(seen[1] and seen[2] and seen[3], "a random starter")
  eq(pick(draftWorld(1, {}), { r = 1 }), 0, "no offer: Skip")
  -- From r 1 the generator gives 16807, 282475249, 1622650073, 984943658
  -- and 1144108930, one number a draft; of the offers 5, 7, 6, 9 and 10
  -- the new ones are offers 2, 4 and 5, and the pick is the
  -- (1 + r % 3)-th of them.
  local state, seq = { r = 1 }, {}
  for k = 1, 5 do seq[k] = pick(draftWorld(1, { { 5 }, { 7 }, { 6 }, { 9 }, { 10 } }, owned), state) end
  eq(table.concat(seq, " "), "4 4 5 5 4", "the picks from r 1")
  eq(state.r, 1144108930, "one draw a draft")
end)

-- Cards by id for hand-made runs: family, kit.
local HAND_CARDS = {
  ["100"] = { family = 1, kit = 0, rarity = 0 }, ["101"] = { family = 1, kit = 0, rarity = 1 },
  ["200"] = { family = 2, kit = 0, rarity = 0 }, ["201"] = { family = 2, kit = 0, rarity = 0 },
  ["202"] = { family = 2, kit = 0, rarity = 2 }, ["300"] = { family = 3, kit = 0, rarity = 0 },
  ["900"] = { family = 0, kit = 0, rarity = 3 }, ["50"] = { family = 1, kit = 1, rarity = 0 },
}

test("gate: a logged run's cards, families and script agreement, Jaccard, distinct sets and the core", function()
  -- Starter 100 (family 1); then 200, 101, 900, Rank 50, 201, Rank 101,
  -- Rank 202: two family-2 cards and one more as a Rank card only.
  local rec = Balance.parseLogLine(
    "1 won 20 0/1/100,200,300 1/1/200,101 2/2/202,101 3/1/900,300 4/2/202,50:R 5/1/201,101:R 6/2/900,101:R 7/1/202:R,300")
  local run = Balance.readRun(HAND_CARDS, rec)
  eq(run.starter .. " " .. run.family, "100 1", "the starter")
  eq(Balance.setText(run.set), "100,101,200,201,900", "the non-Rank cards")
  eq(run.byFamily[1] .. " " .. run.byFamily[2], "2 2", "the family cards")
  check(run.byFamily[0] == nil, "neutral cards count for no family")
  eq(("%d %d %d %d"):format(run.mix.same, run.mix.other, run.mix.neutral, run.mix.kit), "2 3 1 1", "the wave picks")
  -- The family-1 picker would take 101, 101, 900, 50:R, 101:R, 101:R and
  -- 202:R (another family's Rank card scores its rarity).
  eq(run.agree .. "/" .. run.drafts, "5/7", "agreement with the starter family's picker")
  check(Balance.crossesFamilies(run, 2), "two family-2 cards")
  check(not Balance.crossesFamilies(run, 3), "not three")
  local one = Balance.readRun(HAND_CARDS, Balance.parseLogLine("2 lost 9 0/2/100,200 1/1/101:R,200 2/1/100,300"))
  eq(one.family, 2, "a family-2 starter")
  check(not Balance.crossesFamilies(one, 2), "a Rank card is no second card")
  local same = Balance.readRun(HAND_CARDS, Balance.parseLogLine("3 lost 9 0/2/100,200 1/1/201,202 2/1/202,101"))
  check(not Balance.crossesFamilies(same, 2), "cards of the starter's own family do not cross")
  check(not pcall(Balance.readRun, HAND_CARDS, Balance.parseLogLine("4 lost 9 0/1/100 1/1/777")), "an unknown card stops it")
  -- 200 and 201, then 300 and 201, score 0 each for the family-1 picker:
  -- it takes the first of the tied offers.
  local tied = Balance.readRun(HAND_CARDS, Balance.parseLogLine("5 lost 9 0/1/100 1/1/200,201 2/1/300,201"))
  eq(tied.agree .. "/" .. tied.drafts, "2/2", "the first of tied offers")

  local a, b, c = { x = true, y = true, z = true }, { y = true, z = true, w = true }, { x = true }
  eq(Balance.jaccard(a, b), 0.5, "2 shared of 4")
  eq(Balance.jaccard(a, c), 1 / 3, "1 of 3")
  eq(Balance.jaccard({}, {}), 1, "two empty sets")
  eq(Balance.meanJaccard({ a, b, c }), (0.5 + 1 / 3 + 0) / 3, "the mean over the three pairs")
  check(Balance.meanJaccard({ a }) == nil, "no pair")
  eq(Balance.distinctSets({ a, { z = true, y = true, x = true }, b, c }), 3, "equal sets count once")
  eq(table.concat(Balance.coreOf({ a, b, { y = true }, { y = true, z = true }, c }, 0.8), " "), "y", "in 4 of 5")
  eq(table.concat(Balance.coreOf({ a, b, { y = true }, { y = true, z = true } }, 0.75), " "), "y z", "in 3 of 4")
  check(Balance.coreOf({}, 0.8) == nil, "no sets, no core")
  eq(Balance.trueMedian({ 13, 10, 12, 11 }), 11.5, "the mean of the two middle ones")
  eq(Balance.trueMedian({ 13, 10, 12 }), 12, "the middle one")
  check(Balance.trueMedian({}) == nil, "no median")
  check(Balance.rateAtMost(24, 240, 0, 240, 10) and not Balance.rateAtMost(25, 240, 0, 240, 10), "10% of 240")
  check(Balance.rateAtLeast(24, 240, 0, 240, 10) and not Balance.rateAtLeast(23, 240, 0, 240, 10), "at least 10%")
  check(Balance.rateAtLeast(47, 120, 93, 240, 0) and not Balance.rateAtLeast(46, 120, 93, 240, 0),
    "39.2 is at least 38.75, 38.3 is not")
  check(Balance.rateAtMost(28, 120, 93, 240, -15) and not Balance.rateAtMost(29, 120, 93, 240, -15),
    "23.3 is at most 38.75 - 15, 24.2 is not")
end)

test("gate: a logged run plays as the plain run, and its log names its picks", function()
  local seed = 1000 + 7919 * 3
  local plain = Balance.play(Sim, T.LEGACY, "random", 1, seed)
  -- The tower's health and maximum as each wave's draft opens.
  local atDraft = {}
  local logged = Balance.play(Sim, T.LEGACY, "random", 1, seed, nil, { log = true, after = function(w)
    if w.draft.open == 1 and not atDraft[w.wave] then
      atDraft[w.wave] = { w.ent.hp[w.towerSlot], w.ent.maxHp[w.towerSlot] }
    end
  end })
  eq(Sim.hash(logged.world), Sim.hash(plain.world), "the same run")
  check(plain.drafts == nil and plain.health == nil, "no log unasked")
  eq(logged.health[0], 100, "full health at the starter draft")
  local fractions, waves = 0, 0
  for wave in pairs(logged.health) do
    if wave > 0 then
      local hp, max = atDraft[wave][1], atDraft[wave][2]
      eq(logged.health[wave], (100 * hp - (100 * hp) % max) / max, "the percent after wave " .. wave .. ", rounded down")
      if (100 * hp) % max ~= 0 then fractions = fractions + 1 end
      waves = waves + 1
    end
  end
  check(waves >= 9 and fractions > 0, "percents with a fraction among " .. waves .. " waves")
  local picks = {}
  for _, e in ipairs(logged.drafts) do
    if e.pick > 0 then picks[#picks + 1] = e.keys[e.pick] end
  end
  local want = {}
  for k, id in ipairs(plain.picks) do want[k] = (id:gsub(":%d+$", ":R")) end
  eq(table.concat(picks, " "), table.concat(want, " "), "the log's picks")
  eq(logged.drafts[1].n, 0, "the starter draft first")
  local line = Balance.logLine(3, logged)
  eq(Balance.logLine(3, Balance.parseLogLine(line)), line, "its line reads back")
  -- A value table learned from that run plays.
  local values = Balance.valuesOf((Balance.learnValues({ Balance.parseLogLine(line) })))
  local v = Balance.play(Sim, T.LEGACY, "value", 1, seed, nil, { values = values })
  check(v.status ~= "running", "a value run ends")
end, nil, 6)

---------------------------------------------------------------------------
-- tools/gate.lua

local function shell(cmd)
  local p = io.popen(cmd .. " 2>&1")
  local out = p:read("*a")
  p:close()
  return out
end

local function tool(args)
  return shell("cd " .. ("'" .. root:gsub("'", "'\\''") .. "'") .. " && " .. T.LUA .. " tools/gate.lua " .. args)
end

local function toolStatus(args)
  return os.execute("cd '" .. root:gsub("'", "'\\''") .. "' && " .. T.LUA .. " tools/gate.lua " .. args .. " >/dev/null 2>&1")
end

local function tempDir()
  local path = os.tmpname()
  os.remove(path)
  assert(os.execute("mkdir -p '" .. path .. "'") == 0)
  return path
end

local function writeFile(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end

-- The digest a job's .meta names its table by: djb2 mod 2^32, in hex.
local function digest(text)
  local h = 5381
  for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
  return ("%08x"):format(h)
end

test("gate: tools/gate.lua learns the hand-made table and refuses a window with a run missing", function()
  local dir = tempDir()
  writeFile(dir .. "/a.log", table.concat({ HAND_LOG[1], HAND_LOG[2] }, "\n") .. "\n")
  -- A run logged twice counts once.
  writeFile(dir .. "/b.log", table.concat({ HAND_LOG[2], HAND_LOG[3], HAND_LOG[4] }, "\n") .. "\n")
  local out = tool(("learn %s/t.txt 1 4 %s/a.log %s/b.log"):format(dir, dir, dir))
  eq(out, dir .. "/t.txt: 4 runs, mean outcome 14.50, 11 keys\n", "what it prints")
  eq(readFile(dir .. "/t.txt"), HAND_TABLE, "the table")
  local narrow = tool(("learn %s/u.txt 2 3 %s/b.log"):format(dir, dir))
  eq(narrow, dir .. "/u.txt: 2 runs, mean outcome 11.00, 10 keys\n", "the window's runs only")
  check(toolStatus(("learn %s/v.txt 1 5 %s/a.log %s/b.log"):format(dir, dir, dir)) ~= 0, "no run 5")
  check(readFile(dir .. "/v.txt") == nil, "no table then")
  writeFile(dir .. "/c.log", HAND_LOG[4]:gsub("lost 15", "lost 16") .. "\n")
  check(toolStatus(("learn %s/w.txt 1 4 %s/a.log %s/b.log %s/c.log"):format(dir, dir, dir, dir)) ~= 0,
    "two different runs for one i")
  os.execute("rm -r '" .. dir .. "'")
end)

test("gate: tools/gate.lua play writes a run's lines once and stamps its outdir", function()
  local dir = tempDir()
  local out = tool("play legacy random 2 1 " .. dir)
  check(out:find("played " .. dir .. "/runs/LEGACY-random-2: 1 runs", 1, true), "played: " .. out)
  local r = Balance.play(Sim, T.LEGACY, "random", 1, 1000 + 7919 * 2, nil, { log = true })
  eq(readFile(dir .. "/runs/LEGACY-random-2.log"), Balance.logLine(2, r) .. "\n", "the log line")
  local trace = {}
  for k, wave in ipairs({ 3, 6, 9, 12, 15 }) do trace[k] = r.health[wave] and tostring(r.health[wave]) or "-" end
  eq(readFile(dir .. "/runs/LEGACY-random-2.runs"), ("2 %s %d %d %d T:%s %s\n"):format(r.status, r.wave,
    r.tick, r.hp, table.concat(trace, ","), table.concat(r.picks, " ")), "the run line")
  check(readFile(dir .. "/runs/LEGACY-random-2.meta"):find("^runs 1 secs %S+ table %-\n$"), "the meta line")
  eq(readFile(dir .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s\n"):format(
    Sim.contentHash(Sim.contentFor(T.LEGACY)), tostring(Sim.SIM_VERSION)), "the stamp")
  eq(tool("play legacy random 2 1 " .. dir), "done " .. dir .. "/runs/LEGACY-random-2\n", "not played again")
  check(toolStatus("play legacy random 2 1 " .. dir .. " keystone=2") ~= 0, "another keystone in that outdir")
  check(toolStatus("play legacy value 2 1 " .. dir) ~= 0, "value needs a table")
  check(toolStatus("play legacy nobody 2 1 " .. dir) ~= 0, "no such picker")
  -- A family name of the set's options plays as its family picker.
  local named = tool("play legacy elemental 2 1 " .. dir)
  check(named:find("played " .. dir .. "/runs/LEGACY-elemental-2: 1 runs", 1, true), "a family name: " .. named)
  local f1 = Balance.play(Sim, T.LEGACY, "family1", 1, 1000 + 7919 * 2)
  local status, wave, tick, hp, picks = readFile(dir .. "/runs/LEGACY-elemental-2.runs")
    :match("^2 (%S+) (%d+) (%d+) (%d+) T:%S+ (.*)\n$")
  eq(("%s %s %s %s %s"):format(status, wave, tick, hp, picks), ("%s %d %d %d %s"):format(f1.status, f1.wave, f1.tick,
    f1.hp, table.concat(f1.picks, " ")), "the run of family1")
  check(toolStatus("gate legacy " .. dir .. " runs report=1 learn=100 runs=60") ~= 0, "overlapping windows")
  os.execute("rm -r '" .. dir .. "'")
end, nil, 6)

test("gate: tools/gate.lua writes a file through a temporary file of its own", function()
  -- A directory stands at the one temporary name processes stamping the
  -- same new outdir would share: the stamp is written past it, whole.
  local dir = tempDir()
  assert(os.execute("mkdir '" .. dir .. "/stamp-LEGACY.txt.part'") == 0)
  eq(toolStatus("play legacy skip 2 1 " .. dir .. " shard=2/2"), 0, "a stamp and no job")
  eq(readFile(dir .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s\n"):format(
    Sim.contentHash(Sim.contentFor(T.LEGACY)), tostring(Sim.SIM_VERSION)), "the stamp")
  eq(shell("LC_ALL=C ls '" .. dir .. "'"), "runs\nstamp-LEGACY.txt\nstamp-LEGACY.txt.part\ntables\n",
    "no temporary file left")
  os.execute("rm -r '" .. dir .. "'")
end)

-- Hand-made gates of the legacy set, on report=1 learn=101 runs=2
-- spread=103 and n seeds: each cell's runs written as the tool's jobs
-- would be, so that the report's rows are read on runs whose numbers are
-- known. Each threshold is met exactly at its edge in a gate whose row
-- passes, so that a threshold moved by one step turns that row, and most
-- are missed in another gate.
local LEGACY_STARTER = { "421", "8232", "3599" }
local FILLER = "22888"
-- Per family: two cards of the next family (a win's cards of another
-- family) and cards of its own; neutral cards.
local OTHER = { { "60103", "16255" }, { "8190", "5675" }, { "8056", "408490" } }
local OWN = {
  { "16578", "16038", "16089", "408438" },
  { "16256", "16266", "324", "8075", "8227", "408498" },
  { "408341", "192058", "16173", "16189", "2484" },
}
local NEUTRAL = { "22888", "16323", "15366", "17538" }
-- Close sets: eight cards every one holds, two of each family and two
-- neutral ones, and one that varies.
local CLOSE = { "16578", "16038", "16256", "16266", "408341", "192058", "22888", "15366" }
local VARIANT = { "16089", "408438", "324", "8075", "8227", "16173", "16189", "2484", "17538" }

-- The wave picks of family f's k-th win: two cards of another family
-- (one with single), an own card and a neutral one; with close, CLOSE
-- and the k-th variant.
local function winPicks(f, k, mode)
  if mode == "close" then
    local list = {}
    for i, id in ipairs(CLOSE) do list[i] = id end
    list[#list + 1] = VARIANT[k]
    return list
  end
  local list = { OTHER[f][1] }
  if mode ~= "single" then list[#list + 1] = OTHER[f][2] end
  list[#list + 1] = OWN[f][(k - 1) % #OWN[f] + 1]
  list[#list + 1] = NEUTRAL[(k - 1) % #NEUTRAL + 1]
  return list
end

-- count wins of family f, the k-th as winPicks(f, from + k), modes[k] or
-- mode its mode.
local function wins(f, count, mode, from, modes)
  local list = { family = f }
  for k = 1, count do list[k] = winPicks(f, (from or 0) + k, (modes or {})[k] or mode) end
  return list
end

local function handRun(i, status, wave, family, picks)
  local drafts = { ("0/%d/%s"):format(family, table.concat(LEGACY_STARTER, ",")) }
  for k, id in ipairs(picks or {}) do drafts[#drafts + 1] = ("%d/1/%s,%s"):format(k, id, FILLER) end
  return ("%d %s %d %s"):format(i, status, wave, table.concat(drafts, " "))
end

-- n runs of the starter of winList's family (default 1): winList[i] the
-- wave picks of a won run i, the rest lost on wave 12. ends: instead,
-- each run's end wave (21: a win), all with no picks.
local function cellRuns(n, winList, ends)
  local out = {}
  for i = 1, n do
    if ends then
      out[i] = { ends[i] == 21 and "won" or "lost", math.min(ends[i], 20), "95,85,-,-,-", 1 }
    elseif winList and winList[i] then
      out[i] = { "won", 20, nil, winList.family, winList[i] }
    else
      out[i] = { "lost", 12, nil, winList and winList.family or 1 }
    end
  end
  return out
end

-- The runs of a cell from i = 1, in the tool's jobs of 60 seeds. class:
-- the class key the files are named by (default LEGACY).
local function writeCell(dir, label, runs, tableText, class)
  for first = 1, #runs, 60 do
    local runLines, logLines = {}, {}
    for i = first, math.min(#runs, first + 59) do
      local r = runs[i]
      runLines[#runLines + 1] = ("%d %s %d 100 0 T:%s\n"):format(i, r[1], r[2], r[3] or "90,80,70,-,-")
      logLines[#logLines + 1] = handRun(i, r[1], r[2], r[4], r[5]) .. "\n"
    end
    local base = dir .. "/runs/" .. (class or T.LEGACY) .. "-" .. label .. "-" .. first
    writeFile(base .. ".runs", table.concat(runLines))
    writeFile(base .. ".log", table.concat(logLines))
    writeFile(base .. ".meta", ("runs %d secs %d table %s\n"):format(#runLines, #runLines,
      tableText and digest(tableText) or "-"))
  end
end

-- k wins of family 1 with no wave picks.
local function count(k)
  local t = { family = 1 }
  for i = 1, k do t[i] = {} end
  return t
end

-- Wins of family f, one a list in variants: the common cards and that
-- list.
local function sharedWins(f, common, variants)
  local t = { family = f }
  for k, more in ipairs(variants) do
    local list = {}
    for i, id in ipairs(common) do list[i] = id end
    for _, id in ipairs(more) do list[#list + 1] = id end
    t[k] = list
  end
  return t
end

-- Nine family-1 wins: the starter, two family-2 cards and two neutral
-- ones in every set, and two cards no other set holds: every pair of sets
-- shares 5 of 9 cards, a mean Jaccard of 0.56.
local MID = sharedWins(1, { "60103", "16255", "22888", "16323" }, {
  { "8050", "408490" }, { "8056", "408438" }, { "16578", "16038" }, { "16089", "16166" }, { "77756", "17364" },
  { "324", "408498" }, { "16256", "16266" }, { "8075", "8227" }, { "51533", "1223031" },
})

local SKIP_ENDS = { 8, 9, 10, 11, 12, 13, 14, 14, 14, 15 }

-- The gates: n, random's wins, the forced cells' wins, value (a forced
-- cell's own runs by family, or wins of its own), the spread table's
-- value wins, the scripts' wins (family1-3, greedy, breadth), skip's end
-- waves; then the lines the report must print.
local GATES = {
  {
    name = "edges", n = 10, random = 1, value = 3, spread = 6, scripts = { 1, 0, 0, 0, 2 },
    forced = { wins(1, 2), wins(2, 3), wins(3, 4) },
    want = {
      "G1 careless: random 1/10 10.0%; at most 10%: pass\n",
      -- Placed on its own table, not on the mean of the two.
      "G2 value picker: value 4/10 40.0%; spread table 6/10 60.0%; mean 50.0%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): no; at least G1 + 30: yes; pass\n",
      -- valueS1 at 20% misses G1 + 15 alone.
      "G3 themes: valueS1 2/10 20.0% short, valueS2 3/10 30.0% ok, valueS3 4/10 40.0% ok; "
        .. "each at least 20%, G1 + 15 and the best - 30: FAIL\n",
      "G4 floor: skip lost 10/10, 9 of the losses on waves 8-14 (90.0%, at least 90%), median end wave 12.5 (10-13): pass\n",
      "G5 scripts and rules: family1 1/5 20.0%, family2 0/5 0.0%, family3 0/5 0.0%, greedy 0/5 0.0%, "
        .. "breadth 2/5 40.0%; each at most G2 - 15 (25.0%): FAIL\n",
      "G6 no prescribed build: 9 wins pooled (4 free wins were a forced run's own and count once); "
        .. "distinct card sets 9 (100.0%, at least 95%); mean Jaccard %s (at most 0.60); "
        .. "2+ cards of another family 9 (100.0%, at least 90%): pass\n",
      "spread: value with the spread table 6/10 60.0%, 20.0 points from G2; within 12: no, not decided\n",
      "gate: FAIL G3 G5, reading not decided\n",
      "value picker's starters: 3599 ",
      "health % after waves 3 / 6 / 9 (a run ended before counts 0): skip 95.0 / 85.0 / 0.0; "
        .. "random 90.0 / 80.0 / 70.0; value 90.0 / 80.0 / 70.0\n",
    },
    alone = {
      "G2 value picker: value 4/10 40.0%; within 30-50%: yes; within 35-45% (placed): yes; at least G1 + 30: yes; pass\n",
    },
  },
  {
    name = "close", n = 20, random = 0, value = 3, spread = 10, scripts = { 3, 0, 0, 0, 0 },
    forced = { wins(1, 3, "close"), wins(2, 4, "close"), wins(3, 9, "close") },
    skip = { 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 14, 14, 14, 14, 15, 15 },
    want = {
      -- A mean of 47.5%, one win over the placed reading's top.
      "G2 value picker: value 9/20 45.0%; spread table 10/20 50.0%; mean 47.5%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): no; at least G1 + 30: yes; pass\n",
      -- valueS1 at 15% misses the 20% floor alone (G1 + 15 and the best -
      -- 30 are 15).
      "G3 themes: valueS1 3/20 15.0% short, valueS2 4/20 20.0% ok, valueS3 9/20 45.0% ok;",
      "G4 floor: skip lost 20/20, 18 of the losses on waves 8-14 (90.0%, at least 90%), median end wave 12.5 (10-13): pass\n",
      "G5 scripts and rules: family1 3/10 30.0%, family2 0/10 0.0%, family3 0/10 0.0%, greedy 0/10 0.0%, "
        .. "breadth 0/10 0.0%; each at most G2 - 15 (30.0%): pass\n",
      -- Close sets: G6 misses the Jaccard limit alone.
      "G6 no prescribed build: 16 wins pooled (9 free wins were a forced run's own and count once); "
        .. "distinct card sets 16 (100.0%, at least 95%); mean Jaccard %s (at most 0.60); "
        .. "2+ cards of another family 16 (100.0%, at least 90%): FAIL\n",
      "spread: value with the spread table 10/20 50.0%, 5.0 points from G2; within 12: yes, decided\n",
      "gate: FAIL G3 G6, reading decided\n",
    },
    alone = {
      "G2 value picker: value 9/20 45.0%; within 30-50%: yes; within 35-45% (placed): yes; at least G1 + 30: yes; pass\n",
    },
  },
  {
    name = "single", n = 10, random = 0, value = 1, spread = 3, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 3), wins(2, 4), wins(3, 7, nil, 0, { "single", "single" }) },
    skip = { 7, 7, 10, 11, 12, 12, 13, 13, 14, 15 },
    want = {
      "G1 careless: random 0/10 0.0%; at most 10%: pass\n",
      "G2 value picker: value 3/10 30.0%; spread table 3/10 30.0%; mean 30.0%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): no; at least G1 + 30: yes; pass\n",
      -- valueS1 at 30% misses the best - 30 alone.
      "G3 themes: valueS1 3/10 30.0% short, valueS2 4/10 40.0% ok, valueS3 7/10 70.0% ok;",
      "G4 floor: skip lost 10/10, 7 of the losses on waves 8-14 (70.0%, at least 90%), median end wave 12.0 (10-13): FAIL\n",
      -- Two wins hold one card of another family: G6 misses that limit
      -- alone.
      "G6 no prescribed build: 14 wins pooled (3 free wins were a forced run's own and count once); "
        .. "distinct card sets 14 (100.0%, at least 95%); mean Jaccard %s (at most 0.60); "
        .. "2+ cards of another family 12 (85.7%, at least 90%): FAIL\n",
      -- valueS3 at 70% carries the class.
      "G7 forced starters: valueS1 3/10 30.0% ok, valueS2 4/10 40.0% ok, valueS3 7/10 70.0% over; "
        .. "each at most 50%: FAIL\n",
      "gate: FAIL G3 G4 G6 G7, reading decided\n",
    },
  },
  {
    name = "same", n = 10, random = 2, value = wins(3, 6, nil, 4), spread = 6, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 3), wins(2, 3), wins(3, 4, nil, 0) },
    sameAs = { 3, 4, 3 },
    skip = { 13, 13, 13, 14, 14, 14, 14, 14, 14, 14 },
    want = {
      "G1 careless: random 2/10 20.0%; at most 10%: FAIL\n",
      "G2 value picker: value 6/10 60.0%; spread table 6/10 60.0%; mean 60.0%; within 30-50%: no; "
        .. "within 35-45% (placed, on the mean): no; at least G1 + 30: yes; FAIL\n",
      "G4 floor: skip lost 10/10, 10 of the losses on waves 8-14 (100.0%, at least 90%), median end wave 14.0 (10-13): FAIL\n",
      -- valueS3's fourth win holds its third's cards: G6 misses the
      -- distinct sets alone.
      "G6 no prescribed build: 16 wins pooled (0 free wins were a forced run's own and count once); "
        .. "distinct card sets 15 (93.8%, at least 95%); mean Jaccard %s (at most 0.60); "
        .. "2+ cards of another family 16 (100.0%, at least 90%): FAIL\n",
      "gate: FAIL G1 G2 G3 G4 G6, reading decided\n",
    },
  },
  {
    name = "none", n = 10, random = 0, value = 3, spread = 0, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 0), wins(2, 0), wins(3, 0) },
    skip = { 8, 9, 10, 11, 12, 13, 14, 14, 14, 21 },
    want = {
      "G2 value picker: value 0/10 0.0%; spread table 0/10 0.0%; mean 0.0%; within 30-50%: no;",
      "G4 floor: skip lost 9/10,",
      "G5 scripts and rules: family1 0/5 0.0%, family2 0/5 0.0%, family3 0/5 0.0%, greedy 0/5 0.0%, "
        .. "breadth 0/5 0.0%; each at most G2 - 15 (-15.0%): FAIL\n",
      "G6 no prescribed build: 0 wins pooled (0 free wins were a forced run's own and count once); distinct card "
        .. "sets 0 (-, at least 95%); mean Jaccard - (at most 0.60); 2+ cards of another family 0 (-, at least 90%): "
        .. "FAIL (fewer than 2 wins)\n",
      "meta core of valueS1 (cards in at least 80% of its 0 wins): no wins\n",
      "meta core under every starter: - (a starter has no wins)\n",
      "meta core of value: no wins\n",
      "gate: FAIL G2 G3 G4 G5 G6, reading decided\n",
    },
  },
  {
    -- valueS1's fifth win holds its first's cards, and valueS3's first two
    -- hold one card of another family.
    name = "upper edges", n = 20, random = 2, value = 3, spread = 8, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 5), wins(2, 5), wins(3, 10, nil, 0, { "single", "single" }) },
    skip = { 10, 11, 12, 12, 12, 13, 13, 13, 13, 13, 13, 13, 13, 13, 14, 14, 14, 14, 15, 15 },
    want = {
      -- Placed on the mean of the two tables, at its top, not on its own.
      "G2 value picker: value 10/20 50.0%; spread table 8/20 40.0%; mean 45.0%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): yes; at least G1 + 30: yes; pass\n",
      "G3 themes: valueS1 5/20 25.0% ok, valueS2 5/20 25.0% ok, valueS3 10/20 50.0% ok; "
        .. "each at least 20%, G1 + 15 and the best - 30: pass\n",
      "G4 floor: skip lost 20/20, 18 of the losses on waves 8-14 (90.0%, at least 90%), median end wave 13.0 (10-13): pass\n",
      "G6 no prescribed build: 20 wins pooled (10 free wins were a forced run's own and count once); "
        .. "distinct card sets 19 (95.0%, at least 95%); mean Jaccard %s (at most 0.60); "
        .. "2+ cards of another family 18 (90.0%, at least 90%): pass\n",
      -- valueS3 at 50% exactly: at the cap, not over it.
      "G7 forced starters: valueS1 5/20 25.0% ok, valueS2 5/20 25.0% ok, valueS3 10/20 50.0% ok; "
        .. "each at most 50%: pass\n",
      "gate: pass, reading decided\n",
    },
    alone = {
      "G2 value picker: value 10/20 50.0%; within 30-50%: yes; within 35-45% (placed): no; at least G1 + 30: yes; pass\n",
    },
  },
  {
    name = "lower edges", n = 20, random = 0, value = 2, spread = 7, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 4), wins(2, 7), wins(3, 4) },
    skip = { 8, 8, 9, 9, 9, 10, 10, 10, 10, 10, 10, 10, 11, 11, 12, 12, 13, 14, 14, 15 },
    want = {
      "G2 value picker: value 7/20 35.0%; spread table 7/20 35.0%; mean 35.0%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): yes; at least G1 + 30: yes; pass\n",
      "G4 floor: skip lost 20/20, 19 of the losses on waves 8-14 (95.0%, at least 90%), median end wave 10.0 (10-13): pass\n",
    },
    alone = {
      "G2 value picker: value 7/20 35.0%; within 30-50%: yes; within 35-45% (placed): yes; at least G1 + 30: yes; pass\n",
    },
  },
  {
    -- Wins whose sets share 5 of 9 cards: a mean Jaccard over 0.50 that
    -- passes; and a spread of 3 wins in 25, 12 points. The mean of the two
    -- tables is placed though the spread table alone reads over 45%.
    name = "middle", n = 25, random = 0, value = MID, spread = 12, scripts = { 0, 0, 0, 0, 0 }, jaccardOver = 0.50,
    forced = { wins(1, 0), wins(2, 0), wins(3, 0) },
    skip = { 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12 },
    want = {
      "G2 value picker: value 9/25 36.0%; spread table 12/25 48.0%; mean 42.0%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): yes; at least G1 + 30: yes; pass\n",
      "G6 no prescribed build: 9 wins pooled (0 free wins were a forced run's own and count once); "
        .. "distinct card sets 9 (100.0%, at least 95%); mean Jaccard 0.56 (at most 0.60); "
        .. "2+ cards of another family 9 (100.0%, at least 90%): pass\n",
      "spread: value with the spread table 12/25 48.0%, 12.0 points from G2; within 12: yes, decided\n",
    },
  },
  {
    -- value reads 12 points above the spread table: decided.
    name = "spread below", n = 25, random = 0, value = wins(1, 12), spread = 9, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 0), wins(2, 0), wins(3, 0) },
    skip = { 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12 },
    want = {
      "G2 value picker: value 12/25 48.0%; spread table 9/25 36.0%; mean 42.0%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): yes; at least G1 + 30: yes; pass\n",
      "spread: value with the spread table 9/25 36.0%, 12.0 points from G2; within 12: yes, decided\n",
    },
  },
  {
    -- value reads 15 points above the spread table: not decided; and a
    -- mean of 32.5%, one win under the placed reading's floor, though
    -- the first table alone reads 40%.
    name = "placed under", n = 20, random = 0, value = wins(1, 8), spread = 5, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 0), wins(2, 0), wins(3, 0) },
    skip = { 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12 },
    want = {
      "G2 value picker: value 8/20 40.0%; spread table 5/20 25.0%; mean 32.5%; within 30-50%: yes; "
        .. "within 35-45% (placed, on the mean): no; at least G1 + 30: yes; pass\n",
      "spread: value with the spread table 5/20 25.0%, 15.0 points from G2; within 12: no, not decided\n",
      "gate: FAIL G3 G6, reading not decided\n",
    },
  },
  {
    -- Two wins whose sets share 3 of their 5 cards: a mean Jaccard of
    -- 0.60 exactly, which passes.
    name = "jaccard edge", n = 10, random = 0, value = sharedWins(1, { "60103", "16255" }, { { "22888" }, { "16323" } }),
    spread = 2, scripts = { 0, 0, 0, 0, 0 }, jaccardIs = 0.60,
    forced = { wins(1, 0), wins(2, 0), wins(3, 0) },
    want = {
      "G6 no prescribed build: 2 wins pooled (0 free wins were a forced run's own and count once); "
        .. "distinct card sets 2 (100.0%, at least 95%); mean Jaccard 0.60 (at most 0.60); "
        .. "2+ cards of another family 2 (100.0%, at least 90%): pass\n",
    },
  },
  {
    -- valueS1 at 50% exactly, valueS2 one win over it: G7 at both edges
    -- of its cap on one gate.
    name = "cap", n = 40, random = 0, value = 1, spread = 16, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 20), wins(2, 21), wins(3, 12) },
    skip = { 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12,
      12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12 },
    want = {
      "G3 themes: valueS1 20/40 50.0% ok, valueS2 21/40 52.5% ok, valueS3 12/40 30.0% ok; "
        .. "each at least 20%, G1 + 15 and the best - 30: pass\n",
      "G7 forced starters: valueS1 20/40 50.0% ok, valueS2 21/40 52.5% over, valueS3 12/40 30.0% ok; "
        .. "each at most 50%: FAIL\n",
      "gate: FAIL G6 G7, reading decided\n",
    },
  },
  {
    -- The starters' wins cross families by starter: family 3's in 9 of
    -- 10 (90%, at the limit), family 1's in none of 4, so the pooled
    -- part reads 9 of 14; family 2 has no win. A class's gate rules read
    -- it on some starters' wins (tools/gate.lua report rules=).
    name = "cross by starter", n = 20, random = 0, value = 3, spread = 8, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 4, "single"), wins(2, 0), wins(3, 10, nil, 0, { "single" }) },
    skip = { 10, 11, 12, 12, 12, 13, 13, 13, 13, 13, 13, 13, 13, 13, 14, 14, 14, 14, 15, 15 },
    want = {
      "G6 no prescribed build: 14 wins pooled (10 free wins were a forced run's own and count once); "
        .. "distinct card sets 14 (100.0%, at least 95%); mean Jaccard %s (at most 0.60); "
        .. "2+ cards of another family 9 (64.3%, at least 90%): FAIL\n",
      "gate: FAIL G3 G6, reading decided\n",
    },
  },
  {
    -- Each starter's wins hold three common cards and one of their own;
    -- 22888 is common to all three, 16323 to the first two. 8050 is in 4
    -- of valueS1's 5 wins (in its core), 77756 in 3 of valueS2's 4 (not
    -- in its core).
    name = "cores", n = 10, random = 0, spread = 3, scripts = { 0, 0, 0, 0, 0 },
    forced = {
      sharedWins(1, { "22888", "16323", "16578" },
        { { "16038", "8050" }, { "16089", "8050" }, { "408438", "8050" }, { "60103", "8050" }, { "16255" } }),
      sharedWins(2, { "22888", "16323", "16256" }, { { "16266", "77756" }, { "324", "77756" }, { "8075", "77756" }, { "8227" } }),
      sharedWins(3, { "22888", "15366", "408341" }, { { "192058" }, { "16173" }, { "16189" }, { "2484" }, { "8056" } }),
    },
    value = sharedWins(1, { "17538", "16578" }, { { "8050" }, { "77756" }, { "16166" } }),
    cores = {
      { "16323", "16578", "22888", "421", "8050" }, { "16256", "16323", "22888", "8232" },
      { "15366", "22888", "3599", "408341" },
      every = { "22888" }, value = { "16578", "17538", "421" },
    },
    want = {},
  },
}

-- Writes gate g into dir; returns the read runs of the wins the report
-- pools for G6 (forced, then value's own).
local function handGate(dir, g)
  os.execute("mkdir -p '" .. dir .. "/runs' '" .. dir .. "/tables'")
  local A, B = "S:421 0.5 1 2\n", "S:3599 0.5 1 2\n"
  writeFile(dir .. "/tables/LEGACY-T2-101.txt", A)
  writeFile(dir .. "/tables/LEGACY-T2-103.txt", B)
  local forced = {}
  for f = 1, 3 do
    local list = g.forced[f]
    if g.sameAs and g.sameAs[1] == f then list[g.sameAs[2]] = list[g.sameAs[3]] end
    forced[f] = cellRuns(g.n, list)
    writeCell(dir, "valueS" .. f .. "-LEGACY-T2-101", forced[f], A)
  end
  local value = type(g.value) == "number" and forced[g.value] or cellRuns(g.n, g.value)
  writeCell(dir, "value-LEGACY-T2-101", value, A)
  writeCell(dir, "value-LEGACY-T2-103", cellRuns(g.n, count(g.spread)), B)
  writeCell(dir, "random", cellRuns(g.n, count(g.random)))
  writeCell(dir, "skip", cellRuns(g.n, nil, g.skip or SKIP_ENDS))
  for k, label in ipairs({ "family1", "family2", "family3", "greedy", "breadth" }) do
    writeCell(dir, label, cellRuns(math.floor(g.n / 2), count(g.scripts[k])))
  end
  local byId = Balance.cardsById(Sim.compile(Sim.contentFor(T.LEGACY)))
  local pooled = {}
  local function add(runs)
    for i, r in ipairs(runs) do
      if r[1] == "won" then pooled[#pooled + 1] = Balance.readRun(byId, Balance.parseLogLine(handRun(i, r[1], r[2], r[4], r[5]))) end
    end
  end
  for f = 1, 3 do add(forced[f]) end
  if type(g.value) ~= "number" then add(value) end
  return pooled
end

test("gate: tools/gate.lua report reads each gate row at its threshold on hand-made gates", function()
  for _, g in ipairs(GATES) do
    local dir = tempDir()
    local pooled = handGate(dir, g)
    local args = (" report=1 n=%d learn=101 runs=2 spread=103"):format(g.n)
    local out = tool("report legacy " .. dir .. args)
    local sets = {}
    for k, run in ipairs(pooled) do sets[k] = run.set end
    local jac = Balance.meanJaccard(sets)
    if g.name == "close" then check(jac > 0.60, "close sets: " .. jac) elseif jac then check(jac <= 0.60, g.name .. ": " .. jac) end
    if g.jaccardOver then check(jac > g.jaccardOver, g.name .. ": " .. jac) end
    if g.jaccardIs then eq(jac, g.jaccardIs, g.name .. ": the mean Jaccard") end
    local want = {}
    for k, line in ipairs(g.want) do want[k] = line end
    if g.cores then
      local L = T.localeKeys()
      local function named(keys)
        local out = {}
        for k, key in ipairs(keys) do
          local s = L["CARD_" .. key]
          out[k] = s and (key .. " " .. s.text) or key
        end
        return table.concat(out, ", ")
      end
      for f = 1, 3 do
        want[#want + 1] = ("meta core of valueS%d (cards in at least 80%% of its %d wins): %s\n"):format(f,
          #g.forced[f], named(g.cores[f]))
      end
      want[#want + 1] = "meta core under every starter: " .. named(g.cores.every) .. "\n"
      want[#want + 1] = "meta core of value: " .. named(g.cores.value) .. "\n"
    end
    for _, line in ipairs(want) do
      if line:find("mean Jaccard %s", 1, true) then line = line:gsub("%%s", ("%.2f"):format(jac)) end
      check(out:find(line, 1, true), g.name .. ": missing " .. line .. "\n" .. out)
    end
    -- Without a spread table, the placed reading is the first table's.
    if g.alone then
      local alone = tool("report legacy " .. dir .. (" report=1 n=%d learn=101 runs=2 spread=none"):format(g.n))
      for _, line in ipairs(g.alone) do
        check(alone:find(line, 1, true), g.name .. ", no spread table: missing " .. line .. "\n" .. alone)
      end
    end
    if g.name == "edges" then
      check(out:find("windows: report i 1-10 (scripts i 1-5); table LEGACY-T2-101.txt from random i 101-102; "
        .. "spread table LEGACY-T2-103.txt from random i 103-104\n", 1, true), "the windows")
      eq(readFile(dir .. "/report-LEGACY-T2-101-1-n10-spread103.txt"), out, "the report's file")
      -- Other windows, another file.
      local none = tool("report legacy " .. dir .. " report=1 n=10 learn=101 runs=2 spread=none")
      check(none:find("spread: not learned\n", 1, true), "no spread table")
      eq(readFile(dir .. "/report-LEGACY-T2-101-1-n10-spreadnone.txt"), none, "the report's file without a spread")
      eq(readFile(dir .. "/report-LEGACY-T2-101-1-n10-spread103.txt"), out, "the first report's file kept")
    end
    os.execute("rm -r '" .. dir .. "'")
  end
  local empty = tempDir()
  check(toolStatus("report legacy " .. empty .. " report=1 n=10 learn=101 runs=2 spread=103") ~= 0,
    "missing jobs stop the report")
  -- The default windows: 1920-run tables from i 21001 and i 30001, the
  -- report window from i 23001.
  local out = tool("report legacy " .. empty)
  check(out:find(empty .. "/tables/LEGACY-T1920-21001.txt\n", 1, true)
    and out:find(empty .. "/tables/LEGACY-T1920-30001.txt\n", 1, true)
    and out:find(empty .. "/runs/LEGACY-random-23001.runs\n", 1, true)
    and out:find(empty .. "/runs/LEGACY-random-23181.runs\n", 1, true)
    and not out:find(empty .. "/runs/LEGACY-random-23241.runs\n", 1, true), "the defaults: " .. out)
  out = tool("report legacy " .. empty .. " runs=960")
  check(out:find(empty .. "/tables/LEGACY-T960-21001.txt\n", 1, true)
    and out:find(empty .. "/tables/LEGACY-T960-30001.txt\n", 1, true), "960 runs: " .. out)
  check(toolStatus("report legacy " .. empty .. " learn=29001 runs=1920") ~= 0, "a learning window into the spread one")
  -- At the edge: windows that share one seed are refused, windows that
  -- touch end to end are not.
  out = tool("report legacy " .. empty .. " learn=28082 runs=1920")
  check(out:find("the learn window (i 28082-30001) overlaps the spread window (i 30001-31920)", 1, true),
    "one seed shared: " .. out)
  out = tool("report legacy " .. empty .. " learn=28081 runs=1920")
  check(not out:find("overlaps", 1, true) and out:find(empty .. "/tables/LEGACY-T1920-28081.txt\n", 1, true),
    "windows end to end: " .. out)
  -- Every pair of windows, each way round: one seed shared at the start
  -- or at the end of the other window (the default report i 23001-23240,
  -- learn i 21001-22920, spread i 30001-31920), then the window one seed
  -- further, end to end, which is taken (its jobs are then missing).
  for _, case in ipairs({
    { "learn=31920", "the learn window (i 31920-33839) overlaps the spread window (i 30001-31920)",
      "learn=31921", "/tables/LEGACY-T1920-31921.txt\n" },
    { "report=29762", "the report window (i 29762-30001) overlaps the spread window (i 30001-31920)",
      "report=29761", "/runs/LEGACY-random-29761.runs\n" },
    { "report=31920", "the report window (i 31920-32159) overlaps the spread window (i 30001-31920)",
      "report=31921", "/runs/LEGACY-random-31921.runs\n" },
    { "report=20762", "the report window (i 20762-21001) overlaps the learn window (i 21001-22920)",
      "report=20761", "/runs/LEGACY-random-20761.runs\n" },
    { "report=22920", "the report window (i 22920-23159) overlaps the learn window (i 21001-22920)",
      "report=22921", "/runs/LEGACY-random-22921.runs\n" },
  }) do
    out = tool("report legacy " .. empty .. " " .. case[1])
    check(out:find(case[2], 1, true), case[1] .. ", one seed shared: " .. out)
    out = tool("report legacy " .. empty .. " " .. case[3])
    check(not out:find("overlaps", 1, true) and out:find(empty .. case[4], 1, true), case[3] .. ", end to end: " .. out)
  end
  os.execute("rm -r '" .. empty .. "'")
end, nil, 6)

test("gate: Balance.gateRules takes a starter's own G3 floor and G6's cross starters, and refuses the rest", function()
  local none = Balance.gateRules(nil)
  check(next(none.floors) == nil and none.crossOn == nil, "no rules")
  local r = Balance.gateRules({ floors = { [3] = 15, [1] = 0 }, crossOn = { 2, 1 } })
  eq(r.floors[3] .. " " .. r.floors[1], "15 0", "the floors")
  check(r.floors[2] == nil, "no floor of its own for family 2")
  check(r.crossOn[1] and r.crossOn[2] and not r.crossOn[3], "the cross starters")
  eq(Balance.gateRules({ floors = { [2] = 100 } }).floors[2], 100, "a floor of 100%")
  for _, bad in ipairs({
    { "x", "gate: the rules are a table" },
    { { floor = { [3] = 15 } }, "gate: unknown rule floor" },
    { { floors = 15 }, "gate.floors: a table { [family] = percent }" },
    { { floors = { [4] = 15 } }, "gate.floors: no family 4" },
    { { floors = { [0] = 15 } }, "gate.floors: no family 0" },
    { { floors = { [3] = 15.5 } }, "gate.floors[3]: a whole percent 0-100, not 15.5" },
    { { floors = { [3] = 101 } }, "gate.floors[3]: a whole percent 0-100, not 101" },
    { { floors = { [3] = -1 } }, "gate.floors[3]: a whole percent 0-100, not -1" },
    { { floors = { [3] = "15" } }, "gate.floors[3]: a whole percent 0-100, not 15" },
    { { crossOn = {} }, "gate.crossOn: a list of families" },
    { { crossOn = 1 }, "gate.crossOn: a list of families" },
    { { crossOn = { 1, x = 2 } }, "gate.crossOn: a list of families" },
    { { crossOn = { 1, 4 } }, "gate.crossOn: no family 4" },
    { { crossOn = { 1, 1 } }, "gate.crossOn: family 1 twice" },
  }) do
    local ok, err = pcall(Balance.gateRules, bad[1])
    check(not ok, "refused: " .. bad[2])
    eq(err, bad[2], "its message")
  end
  -- A class's options carry them under gate: a rule refused is an option
  -- problem, so that the suite fails to load the class.
  eq(table.concat(T.optionProblems({ gate = { floors = { [3] = 15 } } }), "; "), "", "gate is an option")
  eq(table.concat(T.optionProblems({ gate = { crossOn = { 5 } } }), "; "), "gate.crossOn: no family 5", "a bad rule")
end)

-- A rules file in dir: the table rules as Lua source.
local function rulesFile(dir, name, source)
  local path = dir .. "/" .. name .. ".lua"
  writeFile(path, "return " .. source .. "\n")
  return path
end

local function gateNamed(name)
  for _, g in ipairs(GATES) do
    if g.name == name then return g end
  end
  error("no hand-made gate " .. name)
end

test("gate: tools/gate.lua report reads a class by its gate rules: a starter's own floor, the cross part on some starters", function()
  local args = " report=1 n=20 learn=101 runs=2 spread=103"
  -- G3: valueS1 at 15% misses the 20% floor alone ("close").
  local dir = tempDir()
  handGate(dir, gateNamed("close"))
  local plain = tool("report legacy " .. dir .. args)
  check(not plain:find("\nrules ", 1, true), "no rules line without rules: " .. plain)
  local saved = readFile(dir .. "/report-LEGACY-T2-101-1-n20-spread103.txt")
  eq(saved, plain, "the report's file")
  local cases = {
    { "{ floors = { [1] = 15 } }", "G3's floor for valueS1 is 15%, not 20%",
      "G3 themes: valueS1 3/20 15.0% ok (floor 15%), valueS2 4/20 20.0% ok, valueS3 9/20 45.0% ok; "
        .. "each at least 20% (valueS1 15%), G1 + 15 and the best - 30: pass\n", "gate: FAIL G6, reading decided\n" },
    -- One point over its reading: short again.
    { "{ floors = { [1] = 16 } }", "G3's floor for valueS1 is 16%, not 20%",
      "G3 themes: valueS1 3/20 15.0% short (floor 16%), valueS2 4/20 20.0% ok, valueS3 9/20 45.0% ok; "
        .. "each at least 20% (valueS1 16%), G1 + 15 and the best - 30: FAIL\n", "gate: FAIL G3 G6, reading decided\n" },
    -- Another starter's floor leaves valueS1's at 20%.
    { "{ floors = { [2] = 15 } }", "G3's floor for valueS2 is 15%, not 20%",
      "G3 themes: valueS1 3/20 15.0% short, valueS2 4/20 20.0% ok (floor 15%), valueS3 9/20 45.0% ok; "
        .. "each at least 20% (valueS2 15%), G1 + 15 and the best - 30: FAIL\n", "gate: FAIL G3 G6, reading decided\n" },
  }
  for k, case in ipairs(cases) do
    local path = rulesFile(dir, "r" .. k, case[1])
    local out = tool("report legacy " .. dir .. args .. " rules=" .. path)
    for _, line in ipairs({ ("rules (%s): %s\n"):format(path, case[2]), case[3], case[4] }) do
      check(out:find(line, 1, true), case[1] .. ": missing " .. line .. "\n" .. out)
    end
    eq(readFile(dir .. "/report-LEGACY-T2-101-1-n20-spread103-rules-r" .. k .. ".txt"), out, "its own file")
  end
  -- rules=none prints the rows as written, a line saying so added.
  local none = tool("report legacy " .. dir .. args .. " rules=none")
  eq(none:gsub("rules %(rules=none%): none\n", "", 1), plain, "rules=none: the rows as written")
  check(none:find("\nrules (rules=none): none\n", 1, true), "its line")
  eq(readFile(dir .. "/report-LEGACY-T2-101-1-n20-spread103-rulesnone.txt"), none, "its own file")
  eq(readFile(dir .. "/report-LEGACY-T2-101-1-n20-spread103.txt"), saved, "the plain report's file kept")
  -- A floor under 20% keeps G1 + 15: valueS1 at 20% with random at 10%
  -- stays short ("edges").
  local edges = tempDir()
  handGate(edges, gateNamed("edges"))
  local out = tool("report legacy " .. edges .. " report=1 n=10 learn=101 runs=2 spread=103 rules="
    .. rulesFile(edges, "zero", "{ floors = { [1] = 0 } }"))
  check(out:find("G3 themes: valueS1 2/10 20.0% short (floor 0%),", 1, true), "G1 + 15 holds: " .. out)
  -- A floor met keeps the best - 30: valueS1 at its 15% floor and at G1 +
  -- 15, one win under 50% - 30 with valueS3 at 50%, stays short, where
  -- valueS2 at 20% meets it at its edge.
  local far = tempDir()
  handGate(far, { n = 20, random = 0, value = 3, spread = 10, scripts = { 0, 0, 0, 0, 0 },
    forced = { wins(1, 3), wins(2, 4), wins(3, 10) }, skip = gateNamed("close").skip })
  out = tool("report legacy " .. far .. args .. " rules=" .. rulesFile(far, "floor", "{ floors = { [1] = 15 } }"))
  check(out:find("G3 themes: valueS1 3/20 15.0% short (floor 15%), valueS2 4/20 20.0% ok, valueS3 10/20 50.0% ok; "
    .. "each at least 20% (valueS1 15%), G1 + 15 and the best - 30: FAIL\n", 1, true), "the best - 30 holds: " .. out)
  os.execute("rm -r '" .. far .. "'")
  check(toolStatus("report legacy " .. edges .. " report=1 n=10 learn=101 runs=2 spread=103 rules="
    .. rulesFile(edges, "bad", "{ floors = { [3] = 150 } }")) ~= 0, "a rule refused stops the report")
  check(toolStatus("report legacy " .. edges .. " report=1 n=10 learn=101 runs=2 spread=103 rules="
    .. edges .. "/nofile.lua") ~= 0, "no rules file")
  check(toolStatus("report legacy " .. edges .. " report=1 n=10 learn=101 runs=2 spread=103 rule=none") ~= 0,
    "a misspelt option stops it")
  os.execute("rm -r '" .. dir .. "' '" .. edges .. "'")

  -- G6's cross part by starter ("cross by starter"): gated on family 3's
  -- wins, 9 of 10 at the 90% limit, it passes; on family 1's, or family
  -- 2's (no win), or both 1 and 3, it fails.
  dir = tempDir()
  handGate(dir, gateNamed("cross by starter"))
  local head = "G6 no prescribed build: 14 wins pooled (10 free wins were a forced run's own and count once); "
    .. "distinct card sets 14 (100.0%, at least 95%); mean Jaccard "
  for k, case in ipairs({
    { "{ crossOn = { 3 } }", "G6's cross-family part is gated on the wins opened by family 3 (restoration) alone",
      "2+ cards of another family 9 (64.3%); on the wins opened by family 3 (restoration), 9 of 10 (90.0%, at least 90%); "
        .. "not gated: family 1 (elemental) 0 of 4 (0.0%): pass\n", "gate: FAIL G3, reading decided\n" },
    { "{ crossOn = { 1 } }", "G6's cross-family part is gated on the wins opened by family 1 (elemental) alone",
      "2+ cards of another family 9 (64.3%); on the wins opened by family 1 (elemental), 0 of 4 (0.0%, at least 90%); "
        .. "not gated: family 3 (restoration) 9 of 10 (90.0%): FAIL\n", "gate: FAIL G3 G6, reading decided\n" },
    { "{ crossOn = { 2 } }", "G6's cross-family part is gated on the wins opened by family 2 (enhancement) alone",
      "2+ cards of another family 9 (64.3%); on the wins opened by family 2 (enhancement), 0 of 0 (-, at least 90%); "
        .. "not gated: family 1 (elemental) 0 of 4 (0.0%), family 3 (restoration) 9 of 10 (90.0%): FAIL\n",
      "gate: FAIL G3 G6, reading decided\n" },
    { "{ crossOn = { 3, 1 } }",
      "G6's cross-family part is gated on the wins opened by family 1 (elemental) and family 3 (restoration) alone",
      "2+ cards of another family 9 (64.3%); on the wins opened by family 1 (elemental) and family 3 (restoration), "
        .. "9 of 14 (64.3%, at least 90%): FAIL\n", "gate: FAIL G3 G6, reading decided\n" },
  }) do
    local path = rulesFile(dir, "c" .. k, case[1])
    local out = tool("report legacy " .. dir .. args .. " rules=" .. path)
    check(out:find(("rules (%s): %s\n"):format(path, case[2]), 1, true), case[1] .. ": its rules line\n" .. out)
    local g6 = out:match("\n(G6 [^\n]*\n)")
    check(g6 and g6:sub(1, #head) == head and g6:find("(at most 0.60); " .. case[3], 1, true),
      case[1] .. ": its G6 line\n" .. tostring(g6))
    check(out:find(case[4], 1, true), case[1] .. ": " .. case[4] .. out)
  end
  os.execute("rm -r '" .. dir .. "'")
  -- Under the limit by one win in ten ("upper edges": family 3's wins
  -- cross in 8 of 10), where the pooled part passes at 18 of 20.
  dir = tempDir()
  handGate(dir, gateNamed("upper edges"))
  local out = tool("report legacy " .. dir .. args .. " rules=" .. rulesFile(dir, "c3", "{ crossOn = { 3 } }"))
  check(out:find("2+ cards of another family 18 (90.0%); on the wins opened by family 3 (restoration), 8 of 10 "
    .. "(80.0%, at least 90%); not gated: family 1 (elemental) 5 of 5 (100.0%), family 2 (enhancement) 5 of 5 (100.0%): "
    .. "FAIL\n", 1, true), "8 of 10: " .. out)
  check(out:find("gate: FAIL G6, reading decided\n", 1, true), "G6 alone: " .. out)
  os.execute("rm -r '" .. dir .. "'")
end, nil, 6)

test("gate: tools/gate.lua rules names each class's own gate rules and no other's", function()
  local L = T.ns.Content
  local classes = { T.LEGACY }
  for _, class in ipairs(L.classes) do
    if L.sets[class] then classes[#classes + 1] = class end
  end
  local ruled = 0
  for _, class in ipairs(classes) do
    local options = class == T.LEGACY and T.LEGACY_OPTIONS or T.classOptions[class] or {}
    local rules = Balance.gateRules(options.gate)
    local names = options.families or {}
    local parts = {}
    for f = 1, 3 do
      if rules.floors[f] then parts[#parts + 1] = ("G3's floor for valueS%d is %d%%, not 20%%"):format(f, rules.floors[f]) end
    end
    if rules.crossOn then
      local on = {}
      for f = 1, 3 do
        if rules.crossOn[f] then on[#on + 1] = ("family %d (%s)"):format(f, names[f]) end
      end
      parts[#parts + 1] = "G6's cross-family part is gated on the wins opened by " .. table.concat(on, " and ") .. " alone"
    end
    if #parts > 0 then ruled = ruled + 1 end
    eq(tool("rules " .. class:lower()), ("%s rules (the class's test options): %s\n"):format(class,
      #parts > 0 and table.concat(parts, "; ") or "none"), class .. "'s rules")
    eq(tool("rules " .. class:lower() .. " rules=none"), class .. " rules (rules=none): none\n", class .. ", rules=none")
  end
  check(ruled > 0 or #classes == 1, "a class with rules of its own")
end)

test("gate: tools/gate.lua report, given no rules=, reads each class by the gate rules of its test options", function()
  -- A hand-made gate of each class that states gate rules, on 100 seeds:
  -- random never wins, a starter with a floor of its own wins exactly
  -- that share, the others 40%. Read with no rules=, the report names the
  -- class's rules, the floored starter reads by its own floor and the
  -- cross part by the families the class names; rules=none reads the
  -- same runs by the rows as written.
  local n, args = 100, " report=1 n=100 learn=101 runs=2 spread=103"
  local ruled = 0
  for _, class in ipairs(T.ns.Content.classes) do
    local options = T.ns.Content.sets[class] and T.classOptions[class] or {}
    local rules = Balance.gateRules(options.gate)
    if next(rules.floors) or rules.crossOn then
      ruled = ruled + 1
      local dir = tempDir()
      os.execute("mkdir -p '" .. dir .. "/runs' '" .. dir .. "/tables'")
      local A, B = "S:1 0.5 1 2\n", "S:2 0.5 1 2\n"
      writeFile(dir .. "/tables/" .. class .. "-T2-101.txt", A)
      writeFile(dir .. "/tables/" .. class .. "-T2-103.txt", B)
      local share = {}
      for f = 1, 3 do
        share[f] = rules.floors[f] or 40
        writeCell(dir, "valueS" .. f .. "-" .. class .. "-T2-101", cellRuns(n, count(share[f])), A, class)
      end
      writeCell(dir, "value-" .. class .. "-T2-101", cellRuns(n, count(40)), A, class)
      writeCell(dir, "value-" .. class .. "-T2-103", cellRuns(n, count(40)), B, class)
      writeCell(dir, "random", cellRuns(n), nil, class)
      local ends = {}
      for i = 1, n do ends[i] = 11 end
      writeCell(dir, "skip", cellRuns(n, nil, ends), nil, class)
      for _, label in ipairs({ "family1", "family2", "family3", "greedy", "breadth" }) do
        writeCell(dir, label, cellRuns(n / 2), nil, class)
      end
      local out = tool("report " .. class:lower() .. " " .. dir .. args)
      local named = tool("rules " .. class:lower()):match("^%S+ rules %(the class's test options%): (.*)\n$")
      check(named and named ~= "none", class .. ": its rules")
      check(out:find("\nrules (the class's test options): " .. tostring(named) .. "\n", 1, true),
        class .. ": the rules line\n" .. out)
      local none = tool("report " .. class:lower() .. " " .. dir .. args .. " rules=none")
      -- valueS<f>'s part of the G3 line.
      local function g3(text, f)
        local line = text:match("\n(G3 [^\n]*)") or ""
        return line:match("valueS" .. f .. " ([^,;]*)")
      end
      for f = 1, 3 do
        local floor = rules.floors[f]
        if floor then
          -- G1 + 15 is 15% and the best - 30 is 10%.
          local ok = floor >= 15
          eq(g3(out, f), ("%d/100 %d.0%% %s (floor %d%%)"):format(floor, floor, ok and "ok" or "short", floor),
            class .. ": valueS" .. f .. " by its own floor")
          eq(g3(none, f), ("%d/100 %d.0%% %s"):format(floor, floor, floor >= Balance.G3_FLOOR and ok and "ok" or "short"),
            class .. ": valueS" .. f .. " by the rows as written")
        end
      end
      if rules.crossOn then
        local on = {}
        for f = 1, 3 do
          if rules.crossOn[f] then on[#on + 1] = ("family %d (%s)"):format(f, options.families[f]) end
        end
        check(out:find("; on the wins opened by " .. table.concat(on, " and ") .. ", ", 1, true),
          class .. ": the cross part on its families\n" .. out)
        check(not none:find("on the wins opened by", 1, true), class .. ": rules=none, the cross part on every win")
      end
      eq(readFile(dir .. "/report-" .. class .. "-T2-101-1-n100-spread103.txt"), out, class .. ": the report's file")
      os.execute("rm -r '" .. dir .. "'")
    end
  end
  check(ruled > 0, "a class that states gate rules")
end, nil, 6)

test("gate: tools/gate.lua plays a loadout, as the keystone trims it, and stamps it", function()
  local dir = tempDir()
  local seed = 1000 + 7919 * 2
  -- Keystone 1's caps, 4 class points and 4 Keep points, trim nodes 1, 2
  -- and 3 (1 + 2 + 2 points) to nodes 1 and 2, and Fortitude 5 to 4.
  local whole = { nodes = 7, ult = 0, keep = { 5 } }
  local at = Balance.loadoutAt(Sim, T.LEGACY, whole, 1)
  local untrimmed = Balance.loadoutAt(Sim, T.LEGACY, whole, 2)
  eq(("%.0f %s"):format(untrimmed.nodes, table.concat(untrimmed.keep, ",")), "7 5,0,0,0", "keystone 2 takes it whole")
  local ranks = {}
  for i, r in ipairs(at.keep) do ranks[i] = ("%d"):format(r) end
  local text = ("nodes %.0f ult %.0f keep %s"):format(at.nodes, at.ult, table.concat(ranks, ","))
  eq(text, "nodes 3 ult 1 keep 4,0,0,0", "the loadout keystone 1 takes")
  local out = tool("play legacy random 2 1 " .. dir .. " nodes=1,2,3 keep=5")
  check(out:find("loadout at keystone 1: " .. text .. "\n", 1, true), "it prints the loadout: " .. out)
  eq(readFile(dir .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s %s\n"):format(
    Sim.contentHash(Sim.contentFor(T.LEGACY)), tostring(Sim.SIM_VERSION), text), "the stamp names it")
  local r = Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true })
  eq(readFile(dir .. "/runs/LEGACY-random-2.log"), Balance.logLine(2, r) .. "\n", "the loadout's run")
  local status, wave, hp = readFile(dir .. "/runs/LEGACY-random-2.runs"):match("^2 (%S+) (%d+) %d+ (%d+) ")
  eq(("%s %s %s"):format(status, wave, hp), ("%s %d %d"):format(r.status, r.wave, r.hp), "its run line")
  local plain = Balance.play(Sim, T.LEGACY, "random", 1, seed)
  check(Sim.hash(plain.world) ~= Sim.hash(r.world), "the loadout changes the run")
  check(not pcall(Balance.play, Sim, T.LEGACY, "random", 1, seed, untrimmed), "keystone 1 refuses it untrimmed")
  -- The same loadout written otherwise is the same stamp; another, or
  -- none, is refused.
  eq(tool("play legacy random 2 1 " .. dir .. " keep=5,0 nodes=3,1,2 ult=0 top=0 spend=0"),
    "loadout at keystone 1: " .. text .. "\n" .. "done " .. dir .. "/runs/LEGACY-random-2\n", "not played again")
  check(toolStatus("play legacy random 2 1 " .. dir) ~= 0, "nothing bought, in a loadout's outdir")
  check(toolStatus("play legacy random 2 1 " .. dir .. " nodes=1 keep=2") ~= 0, "another loadout")
  check(toolStatus("play legacy random 2 1 " .. dir .. " nodes=1,2,3 keep=5 spend=1") ~= 0, "other spending")
  -- On an outdir of its own, so that no stamp refuses it first.
  local fresh = tempDir()
  for _, bad in ipairs({ "nodes=17", "nodes=0", "nodes=1,1", "keep=-1", "keep=x", "ult=x", "node=1",
    "top=4", "keep=1 top=-1", "keep=1 top=x", ("keep=1 top=%d"):format(Sim.Defs.KEYSTONE_MAX + 1), "spend=2",
    "spend=x", "place=2", "place=x", "ultfrom=0", "ultfrom=x", "ultfrom=1.5" }) do
    check(toolStatus("play legacy random 2 1 " .. fresh .. " " .. bad) ~= 0, bad .. " refused")
  end
  check(readFile(fresh .. "/stamp-LEGACY.txt") == nil, "nothing stamped")
  os.execute("rm -r '" .. fresh .. "'")
  -- The report reads the outdir by its loadout and names it.
  local hand = tempDir()
  handGate(hand, gateNamed("edges"))
  local args = " report=1 n=10 learn=101 runs=2 spread=103"
  out = tool("report legacy " .. hand .. args .. " nodes=1,2,3 keep=5")
  check(out:find(("^gate LEGACY, keystone 1, content %.0f, loadout %s\n"):format(Sim.contentHash(Sim.contentFor(T.LEGACY)),
    text:gsub("%p", "%%%0"))), "the report names the loadout: " .. out)
  check(toolStatus("report legacy " .. hand .. args) ~= 0, "the report refuses another loadout")
  os.execute("rm -r '" .. dir .. "' '" .. hand .. "'")
end, nil, 6)

test("gate: tools/gate.lua takes the whole Keep at keystone 1 below a higher claimed level, and spends uses", function()
  local seed = 1000 + 7919 * 2
  local content = Sim.contentHash(Sim.contentFor(T.LEGACY))
  -- top=4: a milestone claimed at keystone 4 lifts the Keep's cap to 16
  -- points, so that 5, 5, 3 and 3 ranks fit at keystone 1; top=0 leaves
  -- keystone 1's 4.
  local dir = tempDir()
  local at = Balance.loadoutAt(Sim, T.LEGACY, { nodes = 0, ult = 0, keep = { 5, 5, 3, 3 }, top = 4 }, 1)
  eq(table.concat(at.keep, ","), "5,5,3,3", "the whole Keep under a claim at keystone 4")
  eq(table.concat(Balance.loadoutAt(Sim, T.LEGACY, { keep = { 5, 5, 3, 3 }, top = 0 }, 1).keep, ","), "4,0,0,0",
    "top 0 trims it")
  local text = "nodes 0 ult 0 keep 5,5,3,3 top 4"
  local out = tool("play legacy random 2 1 " .. dir .. " keep=5,5,3,3 top=4")
  check(out:find("loadout at keystone 1: " .. text .. "\n", 1, true), "it prints the loadout: " .. out)
  eq(readFile(dir .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s %s\n"):format(content,
    tostring(Sim.SIM_VERSION), text), "the stamp names the level")
  local r = Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true })
  eq(readFile(dir .. "/runs/LEGACY-random-2.log"), Balance.logLine(2, r) .. "\n", "the whole Keep's run")
  local zero = tool("play legacy random 2 1 " .. dir .. "/zero keep=5,5,3,3 top=0")
  check(zero:find("loadout at keystone 1: nodes 0 ult 0 keep 4,0,0,0\n", 1, true), "top=0: " .. zero)
  check(toolStatus("play legacy random 2 1 " .. dir .. " keep=5,5,3,3") ~= 0, "no top= in an outdir of top 4")
  -- spend=1: the runs spend the Refresh and Banish uses the Keep gives,
  -- as Balance.play's spend does, and the stamp and the report say so.
  local spent = tempDir()
  local uses = Balance.loadoutAt(Sim, T.LEGACY, { keep = { 0, 0, 3, 3 }, top = 4 }, 1)
  local s = Balance.play(Sim, T.LEGACY, "random", 1, seed, uses, { log = true, spend = true })
  local u = Balance.play(Sim, T.LEGACY, "random", 1, seed, uses, { log = true })
  check(s.refreshes + s.banishes > 0 and Balance.logLine(2, s) ~= Balance.logLine(2, u), "uses spent change the run")
  out = tool("play legacy random 2 1 " .. spent .. " keep=0,0,3,3 top=4 spend=1")
  check(out:find("the runs spend their Refresh and Banish uses\n", 1, true), "it says so: " .. out)
  eq(readFile(spent .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s nodes 0 ult 0 keep 0,0,3,3 "
    .. "top 4 spend\n"):format(content, tostring(Sim.SIM_VERSION)), "the stamp names the spending")
  eq(readFile(spent .. "/runs/LEGACY-random-2.log"), Balance.logLine(2, s) .. "\n", "the run that spends")
  check(toolStatus("play legacy random 2 1 " .. spent .. " keep=0,0,3,3 top=4") ~= 0, "unspent, in an outdir that spends")
  local hand = tempDir()
  handGate(hand, gateNamed("edges"))
  out = tool("report legacy " .. hand .. " report=1 n=10 learn=101 runs=2 spread=103 keep=0,0,3,3 top=4 spend=1")
  check(out:find(("^gate LEGACY, keystone 1, content %.0f, loadout nodes 0 ult 0 keep 0,0,3,3 top 4, "
    .. "Refresh and Banish spent\n"):format(content)), "the report names both: " .. out)
  os.execute("rm -r '" .. dir .. "' '" .. spent .. "' '" .. hand .. "'")
end, nil, 6)

test("gate: tools/gate.lua drops the placeable and fires the ultimate at an elite when told to", function()
  local seed = 1000 + 7919 * 2
  local content = Sim.contentHash(Sim.contentFor(T.LEGACY))
  local at = Balance.loadoutAt(Sim, T.LEGACY, { nodes = 1 + 2 ^ 15, ult = 1, keep = {} }, 1)
  local text = "nodes 32769 ult 1 keep 0,0,0,0"
  local plain = Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true })
  local placed = Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true, place = true })
  local early = Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true, ultFrom = 1 })
  local both = Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true, place = true, ultFrom = 1 })
  -- A run's line in a .runs file opens with its status, wave, tick and
  -- the tower's health at the end.
  local function head(r) return ("2 %s %d %d %d "):format(r.status, r.wave, r.tick, r.hp) end
  local function ran(path, r)
    local text = readFile(path)
    return text ~= nil and text:sub(1, #head(r)) == head(r)
  end
  local lines = {}
  for i, r in ipairs({ plain, placed, early, both }) do lines[i] = head(r) end
  for i = 1, 4 do
    for j = i + 1, 4 do check(lines[i] ~= lines[j], ("runs %d and %d differ"):format(i, j)) end
  end
  -- ultFrom above the last wave is the end boss alone.
  eq(head(Balance.play(Sim, T.LEGACY, "random", 1, seed, at, { log = true, ultFrom = 99 })), lines[1],
    "an elite from wave 99 on: never")
  local dir = tempDir()
  local out = tool("play legacy random 2 1 " .. dir .. " nodes=1,16 place=1 ultfrom=1")
  check(out:find("the runs drop the placeable at the nearest enemy\n"
    .. "the runs fire the ultimate at an elite from wave 1\n", 1, true), "it says so: " .. out)
  eq(readFile(dir .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s %s place ultfrom 1\n"):format(
    content, tostring(Sim.SIM_VERSION), text), "the stamp names both")
  check(ran(dir .. "/runs/LEGACY-random-2.runs", both), "the run that places and fires early")
  check(toolStatus("play legacy random 2 1 " .. dir .. " nodes=1,16") ~= 0, "neither, in an outdir of both")
  check(toolStatus("play legacy random 2 1 " .. dir .. " nodes=1,16 place=1") ~= 0, "no timing, in an outdir of both")
  check(toolStatus("play legacy random 2 1 " .. dir .. " nodes=1,16 place=1 ultfrom=2") ~= 0, "another wave")
  out = tool("play legacy random 2 1 " .. dir .. "/one nodes=1,16 place=1")
  check(ran(dir .. "/one/runs/LEGACY-random-2.runs", placed), "the run that places")
  out = tool("play legacy random 2 1 " .. dir .. "/none nodes=1,16")
  eq(readFile(dir .. "/none/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s %s\n"):format(content,
    tostring(Sim.SIM_VERSION), text), "with neither, the stamp is unchanged")
  check(ran(dir .. "/none/runs/LEGACY-random-2.runs", plain), "and the run")
  local hand = tempDir()
  handGate(hand, gateNamed("edges"))
  out = tool("report legacy " .. hand .. " report=1 n=10 learn=101 runs=2 spread=103 nodes=1,16 place=1 ultfrom=10")
  check(out:find(("^gate LEGACY, keystone 1, content %.0f, loadout " .. text .. ", placeable dropped, "
    .. "ultimate at an elite from wave 10\n"):format(content)), "the report names both: " .. out)
  os.execute("rm -r '" .. dir .. "' '" .. hand .. "'")
end, nil, 6)

test("gate: tools/gate.lua with tables= borrows another gate's tables: no learning job, no table learned, a report named apart", function()
  local dir, other, fresh = tempDir(), tempDir(), tempDir()
  local g = GATES[1]
  handGate(dir, g)
  local args = (" report=1 n=%d learn=101 runs=2 spread=103"):format(g.n)
  local own = tool("report legacy " .. dir .. args)
  -- The same runs in an outdir that holds no table.
  os.execute(("cp -r '%s/runs' '%s/runs'"):format(dir, other))
  check(toolStatus("report legacy " .. other .. args) ~= 0, "no table of its own")
  local borrowed = tool("report legacy " .. other .. args .. " tables=" .. dir)
  local line = ("tables: borrowed from %s, not learned on this gate's content\n"):format(dir)
  local at = borrowed:find(line, 1, true)
  check(at, "the report names the borrowed tables: " .. borrowed)
  eq(borrowed:sub(1, at - 1) .. borrowed:sub(at + #line), own, "the rows of the gate the tables come from")
  local saved = ("%s/report-LEGACY-T2-101-1-n%d-spread103"):format(other, g.n)
  eq(readFile(saved .. "-borrowed.txt"), borrowed, "saved under a name of its own")
  check(readFile(saved .. ".txt") == nil, "not under the plain name")
  -- The learn step checks the tables and learns none.
  eq(tool("gate legacy " .. other .. " learn" .. args .. " tables=" .. dir),
    ("borrowed %s/tables/LEGACY-T2-101.txt\nborrowed %s/tables/LEGACY-T2-103.txt\n"):format(dir, dir), "the learn step")
  check(readFile(other .. "/tables/LEGACY-T2-101.txt") == nil, "no table written")
  check(toolStatus("gate legacy " .. other .. " learn" .. args .. " tables=" .. other) ~= 0, "a table missing there")
  -- The runs step plays the report window alone; the values step plays
  -- with the borrowed tables, under their names.
  local small = " report=1 n=2 learn=101 runs=2 spread=103 tables=" .. dir
  local runs = tool("gate legacy " .. fresh .. " runs" .. small)
  check(runs:find("played " .. fresh .. "/runs/LEGACY-random-1: 2 runs", 1, true), "the report window: " .. runs)
  check(not runs:find("-random-101", 1, true) and not runs:find("-random-103", 1, true), "no learning job: " .. runs)
  check(readFile(fresh .. "/runs/LEGACY-random-101.runs") == nil, "no learning run")
  local values = tool("gate legacy " .. fresh .. " values" .. small)
  for _, label in ipairs({ "value-LEGACY-T2-101", "value-LEGACY-T2-103", "valueS3-LEGACY-T2-101" }) do
    check(values:find(("played %s/runs/LEGACY-%s-1: 2 runs"):format(fresh, label), 1, true), label .. ": " .. values)
  end
  eq(readFile(fresh .. "/runs/LEGACY-value-LEGACY-T2-103-1.meta"):match("table (%S+)"),
    digest(readFile(dir .. "/tables/LEGACY-T2-103.txt")), "the borrowed table's digest")
  -- Without tables=, the same step lists the learning windows.
  local plain = tool("gate legacy " .. fresh .. " runs report=1 n=2 learn=101 runs=2 spread=103")
  check(plain:find("/runs/LEGACY-random-101: 2 runs", 1, true) and plain:find("/runs/LEGACY-random-103: 2 runs", 1, true),
    "the learning jobs of a gate of its own: " .. plain)
  os.execute(("rm -r '%s' '%s' '%s'"):format(dir, other, fresh))
end, nil, 6)

---------------------------------------------------------------------------
-- G8, the cells by run threat

-- Runs i = 1 .. n of a hand-made cell where run i's threat is
-- (i - 1) % 4 + 1, so the k-th run of threat t is i = t + 4 (k - 1): it
-- is won when k <= won[t], and ends on wave(t, k).
local function threatOfHand(i) return (i - 1) % 4 + 1 end
local function threatRuns(n, won, wave)
  local out = {}
  for i = 1, n do
    local t = threatOfHand(i)
    local k = (i - t) / 4 + 1
    local w = k <= (won[t] or 0)
    out[i] = { i = i, status = w and "won" or "lost", wave = w and 20 or (wave and wave(t, k) or 12) }
  end
  return out
end

-- A hand-made report's cells: random, two value cells, skip and three
-- forced cells, each over n runs; skip runs win only as g.skipWon says.
local function threatHand(n, g)
  local skipWave = g.skip or function(t, k) return k % 2 == 1 and 8 or 14 end
  local cells = { random = threatRuns(n, g.random), skip = threatRuns(n, g.skipWon or {}, skipWave),
    values = { threatRuns(n, g.valueA), threatRuns(n, g.valueB) }, forced = {} }
  for f = 1, 3 do cells.forced[f] = threatRuns(n, g.forced[f]) end
  return Balance.threatCells(cells, 4, threatOfHand)
end

local G8_EDGES = {
  random = { 20, 0, 5, 10 },
  valueA = { 50, 120, 60, 80 },
  valueB = { 50, 120, 70, 80 },
  forced = { { 60, 60, 60, 60 }, { 50, 58, 40, 61 }, { 10, 10, 10, 10 } },
}

test("gate: G8 reads the report's cells by run threat, holds at its edges and reads nothing under 200 runs a threat",
  function()
  local rows, read = threatHand(800, G8_EDGES)
  check(read, "200 runs a threat: read")
  local got = {}
  for t, r in ipairs(rows) do
    got[t] = ("%d %d %d/%d %d %d %s %d,%d,%d"):format(r.n, r.random, r.value, r.valueN, r.values[1], r.values[2],
      tostring(r.median), r.forced[1], r.forced[2], r.forced[3])
  end
  eq(table.concat(got, " | "), "200 20 100/400 50 50 11 60,50,10 | 200 0 240/400 120 120 11 60,58,10 | "
    .. "200 5 130/400 60 70 11 60,40,10 | 200 10 160/400 80 80 11 60,61,10", "each threat's cells")
  -- At the edges: random 10%, value 25% and 60%, skip median 11.
  for t = 1, 4 do check(Balance.threatHolds(rows[t]), "threat " .. t .. " holds at its edges") end
  -- One past each edge.
  local function holds(change)
    local g = T.deepCopy(G8_EDGES)
    change(g)
    local r = threatHand(800, g)
    local all = true
    for t = 1, 4 do all = all and Balance.threatHolds(r[t]) end
    return all
  end
  check(not holds(function(g) g.random[1] = 21 end), "random 10.5%")
  check(not holds(function(g) g.valueA[1] = 49 end), "value 24.75%")
  check(not holds(function(g) g.valueA[2] = 121 end), "value 60.25%")
  local function skipAt(lo, hi)
    local g = T.deepCopy(G8_EDGES)
    g.skip = function(t, k) return k % 2 == 1 and lo or hi end
    local cells = threatHand(800, g)
    return Balance.threatHolds(cells[1]), cells[1].median
  end
  local ok, m = skipAt(7, 8)
  check(not ok and m == 7.5, "skip median 7.5")
  ok, m = skipAt(14, 15)
  check(not ok and m == 14.5, "skip median 14.5")
  ok, m = skipAt(8, 8)
  check(ok and m == 8, "skip median 8")
  ok, m = skipAt(14, 14)
  check(ok and m == 14, "skip median 14")
  -- The skip median reads the lost runs alone: 150 of each threat's 200
  -- skip runs won (wave 20), the 50 lost ones ended on wave 12.
  local won = T.deepCopy(G8_EDGES)
  won.skipWon = { 150, 150, 150, 150 }
  won.skip = function() return 12 end
  local wonRows = threatHand(800, won)
  eq(#wonRows[1].ends .. " " .. tostring(wonRows[1].median), "50 12", "the skip median of the lost runs")
  check(Balance.threatHolds(wonRows[1]), "skip wins do not move the median")
  -- 199 runs of each threat: not read.
  local _, short = threatHand(796, G8_EDGES)
  check(not short, "199 runs a threat: not read")
  eq(Balance.G8_RUNS, 200, "the runs a threat G8 needs")
  -- The starter target read literally: valueS3 is nowhere within 5 of the
  -- best; give it threat 3 and every starter is near the best somewhere,
  -- none the best everywhere; then let valueS1 lead on every threat.
  local target, best = Balance.starterTarget(rows)
  check(not target, "valueS3 never near the best")
  eq(table.concat(best[1], ",") .. " " .. table.concat(best[4], ","), "1 2", "the best starters")
  local g = T.deepCopy(G8_EDGES)
  g.forced[3][3] = 62
  check(Balance.starterTarget(threatHand(800, g)), "each starter near the best on a threat, none best on all")
  g.forced[1] = { 70, 70, 70, 70 }
  g.forced[2] = { 66, 66, 66, 66 }
  g.forced[3] = { 60, 60, 66, 60 }
  check(not Balance.starterTarget(threatHand(800, g)), "valueS1 the best on every threat")
  -- Within 5 points of the best: valueS2 is near the best on threat 1
  -- alone, at 50 of 200 against 60 (5.0 points), and not at 49 (5.5).
  g.forced[1] = { 60, 60, 60, 10 }
  g.forced[2] = { 50, 10, 10, 10 }
  g.forced[3] = { 10, 10, 10, 60 }
  check(Balance.starterTarget(threatHand(800, g)), "valueS2 5.0 points under the best: near")
  g.forced[2][1] = 49
  check(not Balance.starterTarget(threatHand(800, g)), "valueS2 5.5 points under the best: not near")
end)

test("gate: tools/gate.lua report prints G8 by each run's threat on a set with threats, and none without", function()
  local dir = tempDir()
  os.execute("mkdir -p '" .. dir .. "/runs' '" .. dir .. "/tables'")
  local A, B = "S:421 0.5 1 2\n", "S:3599 0.5 1 2\n"
  writeFile(dir .. "/tables/WARRIOR-T2-101.txt", A)
  writeFile(dir .. "/tables/WARRIOR-T2-103.txt", B)
  -- Seeds i = 1 .. 12 draw threats 2 2 3 1 2 2 2 2 1 2 2 1: random wins
  -- i 4 and 9 (Swarms), value i 3 (Zombies) on the first table and i 1
  -- (Casters) on the second, valueS2 i 12 (Swarms).
  local function cell(winners, n)
    local out = {}
    for i = 1, n or 12 do out[i] = { winners[i] and "won" or "lost", winners[i] and 20 or 11, nil, 1 } end
    return out
  end
  writeCell(dir, "random", cell({ [4] = true, [9] = true }), nil, "WARRIOR")
  writeCell(dir, "skip", cell({}), nil, "WARRIOR")
  writeCell(dir, "value-WARRIOR-T2-101", cell({ [3] = true }), A, "WARRIOR")
  writeCell(dir, "value-WARRIOR-T2-103", cell({ [1] = true }), B, "WARRIOR")
  writeCell(dir, "valueS1-WARRIOR-T2-101", cell({}), A, "WARRIOR")
  writeCell(dir, "valueS2-WARRIOR-T2-101", cell({ [12] = true }), A, "WARRIOR")
  writeCell(dir, "valueS3-WARRIOR-T2-101", cell({}), A, "WARRIOR")
  for _, label in ipairs({ "family1", "family2", "family3", "greedy", "breadth" }) do
    writeCell(dir, label, cell({}, 6), nil, "WARRIOR")
  end
  local out = tool("report warrior " .. dir .. " report=1 n=12 learn=101 runs=2 spread=103")
  local want = "G8 threats (reported, not gated): Swarms n 3: random 2/3 66.7%, value 0/6 0.0%, skip median end wave "
    .. "11.0; Casters n 8: random 0/8 0.0%, value 1/16 6.2%, skip median end wave 11.0; Zombies n 1: random 0/1 0.0%, "
    .. "value 1/2 50.0%, skip median end wave 11.0; Brutes n 0: random 0/0 -, value 0/0 -, skip median end wave -; "
    .. "value spread 50.0 points; value 60-95%, random at most 35%, skip median end wave 8-14 on every threat: not read: "
    .. "under 200 runs a threat\n"
  check(out:find(want, 1, true), "the G8 line: " .. out)
  check(out:find("G8 starters by threat (information): Swarms: valueS1 0/3 0.0%, valueS2 1/3 33.3%, valueS3 0/3 "
    .. "0.0%, best valueS2; ", 1, true), "the starters' line: " .. out)
  local verdictLine = out:match("\ngate: ([^\n]*)")
  check(verdictLine and not verdictLine:find("G8", 1, true), "G8 is not part of the verdict: " .. tostring(verdictLine))
  -- The Warrior's set draws the roster's family pairs: G9 follows G8,
  -- the same cells by each run's pair.
  local war = Sim.compile(Sim.contentFor("WARRIOR"))
  local function runsOf(winners)
    local out = {}
    for i = 1, 12 do out[i] = { i = i, status = winners[i] and "won" or "lost", wave = winners[i] and 20 or 11 } end
    return out
  end
  local rows, read = Balance.pairCells({ random = runsOf({ [4] = true, [9] = true }), skip = runsOf({}),
    values = { runsOf({ [3] = true }), runsOf({ [1] = true }) },
    forced = { runsOf({}), runsOf({ [12] = true }), runsOf({}) } }, war.pairN,
    function(i) return Sim.World.pairOf(war, 1000 + 7919 * i) end)
  local g8, g9 = out:find("\nG8 threats", 1, true), out:find("\n" .. Balance.pairLines(rows, read, Balance.EASED_TARGET.g8), 1, true)
  check(g8 and g9 and g8 < g9, "the G9 lines of the roster's pairs, after G8: " .. out)
  -- Without a spread table each value cell reads the first table alone:
  -- Zombies 1 of 1, Swarms and Casters none, so the spread is 100 points.
  local one = tool("report warrior " .. dir .. " report=1 n=12 learn=101 runs=2 spread=none")
  check(one:find("Zombies n 1: random 0/1 0.0%, value 1/1 100.0%, skip median end wave 11.0; ", 1, true)
    and one:find("; value spread 100.0 points; ", 1, true), "the G8 line with one table: " .. one)
  os.execute("rm -r '" .. dir .. "'")
  -- The legacy set draws no threat: no G8 line.
  local legacy = tempDir()
  handGate(legacy, GATES[1])
  local plain = tool("report legacy " .. legacy .. (" report=1 n=%d learn=101 runs=2 spread=103"):format(GATES[1].n))
  check(plain:find("G7 forced starters", 1, true), "a report: " .. plain)
  check(not plain:find("G8", 1, true), "no G8 line without threats: " .. plain)
  check(not plain:find("G9", 1, true), "no G9 line without family pairs: " .. plain)
  os.execute("rm -r '" .. legacy .. "'")
end, nil, 2)

-- G9 and pair=, through the tool itself on a set with family pairs: the
-- Warrior's set under two pairs, pair 1 its waves under the roster's pair
-- 1, the Forager and the Rat swapped in pair 2. One source builds it here
-- and, through a preload that wraps the tool's load of tests/lib.lua, in
-- the tool's process.
local PAIRED_WARRIOR = [=[
return function(T)
  local war, k = T.ns.Content.sets.WARRIOR, T.ns.Content.roster.kinds
  local set = {}
  for key, v in pairs(war) do set[key] = v end
  set.rules = T.deepCopy(war.rules)
  set.rules.pairs = 2
  set.waves = T.Balance.pairContent(war, 1).waves
  local swap = { [k.FORAGER] = k.RAT, [k.RAT] = k.FORAGER }
  for _, wave in ipairs(set.waves) do
    for _, groups in ipairs(T.Balance.groupLists(wave)) do
      for _, g in ipairs(groups) do g.enemies, g.enemy = { g.enemy, swap[g.enemy] or g.enemy }, nil end
    end
  end
  return set
end
]=]

test("gate: tools/gate.lua prints G9 by each run's pair, and plays, stamps and reports one pair alone with pair=", function()
  local paired = assert(loadstring(PAIRED_WARRIOR))()(T)
  local dir = tempDir()
  local preload = dir .. "/preload.lua"
  writeFile(preload, ("local build = assert(loadstring(%q))()\n"):format(PAIRED_WARRIOR) .. [[
local load = loadfile
loadfile = function(path, ...)
  local chunk, err = load(path, ...)
  if chunk and path:match("tests/lib%.lua$") then
    return function(...)
      local T = chunk(...)
      T.ns.Content.sets.WARRIOR = build(T)
      return T
    end
  end
  return chunk, err
end
]])
  local function pairedTool(args)
    return shell(("(cd '%s' && %s -e 'dofile(\"%s\")' tools/gate.lua %s) 2>&1; echo \"exit $?\""):format(
      root:gsub("'", "'\\''"), T.LUA, preload, args))
  end
  -- The report of hand-made cells on the paired set: G9 after G8, its
  -- counts by the simulation's pair draw.
  local hand = dir .. "/hand"
  os.execute("mkdir -p '" .. hand .. "/runs' '" .. hand .. "/tables'")
  local A, B = "S:421 0.5 1 2\n", "S:3599 0.5 1 2\n"
  writeFile(hand .. "/tables/WARRIOR-T2-101.txt", A)
  writeFile(hand .. "/tables/WARRIOR-T2-103.txt", B)
  local function cell(winners, n)
    local out = {}
    for i = 1, n or 12 do out[i] = { winners[i] and "won" or "lost", winners[i] and 20 or 11, nil, 1 } end
    return out
  end
  local won = { random = { [4] = true }, value = { [3] = true, [8] = true }, valueS2 = { [12] = true } }
  writeCell(hand, "random", cell(won.random), nil, "WARRIOR")
  writeCell(hand, "skip", cell({}), nil, "WARRIOR")
  writeCell(hand, "value-WARRIOR-T2-101", cell(won.value), A, "WARRIOR")
  writeCell(hand, "value-WARRIOR-T2-103", cell({}), B, "WARRIOR")
  writeCell(hand, "valueS1-WARRIOR-T2-101", cell({}), A, "WARRIOR")
  writeCell(hand, "valueS2-WARRIOR-T2-101", cell(won.valueS2), A, "WARRIOR")
  writeCell(hand, "valueS3-WARRIOR-T2-101", cell({}), A, "WARRIOR")
  for _, label in ipairs({ "family1", "family2", "family3", "greedy", "breadth" }) do
    writeCell(hand, label, cell({}, 6), nil, "WARRIOR")
  end
  local spec = Sim.compile(paired)
  local function runs(winners)
    local out = {}
    for i = 1, 12 do out[i] = { i = i, status = winners[i] and "won" or "lost", wave = winners[i] and 20 or 11 } end
    return out
  end
  local rows, read = Balance.pairCells({ random = runs(won.random), skip = runs({}),
    values = { runs(won.value), runs({}) }, forced = { runs({}), runs(won.valueS2), runs({}) } }, 2,
    function(i) return Sim.World.pairOf(spec, 1000 + 7919 * i) end)
  local lines = Balance.pairLines(rows, read, Balance.EASED_TARGET.g8)
  check(rows[1].n > 0 and rows[2].n > 0 and rows[1].n + rows[2].n == 12, "both pairs in the window")
  local out = pairedTool("report warrior '" .. hand .. "' report=1 n=12 learn=101 runs=2 spread=103")
  check(out:find("\nexit 0\n", 1, true), "the report: " .. out)
  local g8, g9 = out:find("\nG8 threats", 1, true), out:find("\n" .. lines, 1, true)
  check(g8 and g9 and g8 < g9, "the G9 lines, after G8: " .. out)
  local verdictLine = out:match("\ngate: ([^\n]*)")
  check(verdictLine and not verdictLine:find("G9", 1, true), "G9 is not part of the verdict: " .. tostring(verdictLine))
  eq(readFile(hand .. "/stamp-WARRIOR.txt"), ("class WARRIOR content %.0f keystone 1 sim %s\n"):format(
    Sim.contentHash(paired), tostring(Sim.SIM_VERSION)), "the paired set's stamp")
  -- pair=2: the copy plays, the stamp names the pair, and an outdir of
  -- the copy refuses the set itself.
  local alone = Balance.pairContent(paired, 2)
  ns.Content.sets.FXG_P2 = alone
  local played = dir .. "/p2"
  out = pairedTool("play warrior random 2 1 '" .. played .. "' pair=2")
  check(out:find("played " .. played .. "/runs/WARRIOR-random-2: 1 runs", 1, true), "played: " .. out)
  local r = Balance.play(Sim, "FXG_P2", "random", 1, 1000 + 7919 * 2, nil, { log = true })
  ns.Content.sets.FXG_P2 = nil
  local trace = {}
  for k, wave in ipairs({ 3, 6, 9, 12, 15 }) do trace[k] = r.health[wave] and tostring(r.health[wave]) or "-" end
  eq(readFile(played .. "/runs/WARRIOR-random-2.runs"), ("2 %s %d %d %d T:%s %s\n"):format(r.status, r.wave, r.tick,
    r.hp, table.concat(trace, ","), table.concat(r.picks, " ")), "the run of pair 2 alone")
  eq(readFile(played .. "/stamp-WARRIOR.txt"), ("class WARRIOR content %.0f keystone 1 sim %s pair 2\n"):format(
    Sim.contentHash(alone), tostring(Sim.SIM_VERSION)), "the stamp names the pair")
  out = pairedTool("play warrior random 2 1 '" .. played .. "'")
  check(out:find("holds runs of other content", 1, true) and out:find("\nexit 2\n", 1, true),
    "the set itself refused there: " .. out)
  -- A report under pair=2: its header names the pair, and no G9.
  local single = dir .. "/single"
  os.execute("cp -r '" .. hand .. "' '" .. single .. "' && rm '" .. single .. "/stamp-WARRIOR.txt'")
  out = pairedTool("report warrior '" .. single .. "' report=1 n=12 learn=101 runs=2 spread=103 pair=2")
  check(out:find(("gate WARRIOR, keystone 1, content %.0f, family pair 2 alone\n"):format(Sim.contentHash(alone)),
    1, true), "the header: " .. out)
  check(out:find("\nG8 threats", 1, true) and not out:find("G9", 1, true), "G8 and no G9 under one pair: " .. out)
  os.execute("rm -r '" .. dir .. "'")
end, nil, 3)

test("gate: tools/gate.lua affixes= plays a copy with the rows given, stamps its own content hash and refuses a mix", function()
  local plain = tempDir()
  tool("play legacy random 2 1 " .. plain)
  -- No rows is the same runs on a copy whose hash is its own: the runs
  -- file is byte for byte the plain one's, and the stamp names the copy.
  local none = tempDir()
  tool("play legacy random 2 1 " .. none .. " affixes=none")
  local noneHash = Sim.contentHash(Balance.affixContent(Sim.contentFor(T.LEGACY), {}))
  check(noneHash ~= Sim.contentHash(Sim.contentFor(T.LEGACY)), "the copy's hash is not the tree's")
  eq(readFile(none .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s\n"):format(
    noneHash, tostring(Sim.SIM_VERSION)), "the stamp names the copy's hash")
  eq(readFile(none .. "/runs/LEGACY-random-2.runs"), readFile(plain .. "/runs/LEGACY-random-2.runs"), "affixes=none plays the same run")
  check(toolStatus("play legacy random 2 1 " .. none) ~= 0, "the tree's content in the copy's outdir")
  check(toolStatus("play legacy random 2 1 " .. plain .. " affixes=none") ~= 0, "the copy in the tree's outdir")
  -- A file of rows: +100% health and damage on the regular enemies from
  -- level 1 makes another run, and its stamp holds its own hash.
  local rows = tempDir()
  writeFile(rows .. "/rows.lua", "return { { id = 1, kind = 1, from = 1, who = 1, hpBp = 10000, dmgBp = 10000 } }\n")
  local fortified = tempDir()
  tool("play legacy random 2 1 " .. fortified .. " affixes=" .. rows .. "/rows.lua")
  local copyHash = Sim.contentHash(Balance.affixContent(Sim.contentFor(T.LEGACY),
    { { id = 1, kind = 1, from = 1, who = 1, hpBp = 10000, dmgBp = 10000 } }))
  eq(readFile(fortified .. "/stamp-LEGACY.txt"), ("class LEGACY content %.0f keystone 1 sim %s\n"):format(
    copyHash, tostring(Sim.SIM_VERSION)), "the stamp of a file of rows")
  local c = Balance.affixContent(Sim.contentFor(T.LEGACY), { { id = 1, kind = 1, from = 1, who = 1, hpBp = 10000, dmgBp = 10000 } })
  eq(c.rules.affixes[1].hpBp, 10000, "the copy holds the rows")
  check(Sim.contentFor(T.LEGACY).rules.affixes == nil, "the tree's content is untouched")
  -- Refusals: a missing file, rows the compile refuses, a table that is not a list.
  local fresh = tempDir()
  check(toolStatus("play legacy random 2 1 " .. fresh .. " affixes=" .. rows .. "/none.lua") ~= 0, "no such file")
  writeFile(rows .. "/bad.lua", "return { { id = 1, kind = 1, from = 1, who = 1, hpBp = 10001, dmgBp = 0 } }\n")
  local out = tool("play legacy random 2 1 " .. fresh .. " affixes=" .. rows .. "/bad.lua")
  check(out:find("content field hpBp out of range", 1, true), "bad rows: " .. out)
  os.execute("rm -r '" .. plain .. "' '" .. none .. "' '" .. rows .. "' '" .. fortified .. "' '" .. fresh .. "'")
end)

-- The audit of a player's report that keystone 1 could not be beaten:
-- the eased levels got an easier gate target of their own.
test("gate: a level the roster's rules ease is held to the eased limits, the others to the ladder's", function()
  local spec = Sim.compile(Sim.contentFor("WARRIOR"))
  eq(Balance.target(spec, 1), Balance.EASED_TARGET, "keystone 1")
  eq(Balance.target(spec, 2), Balance.EASED_TARGET, "keystone 2")
  eq(Balance.target(spec, 3), Balance.TARGET, "keystone 3")
  eq(Balance.target(spec, 9), Balance.TARGET, "keystone 9")
end)
