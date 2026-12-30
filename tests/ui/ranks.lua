-- What a draft card says about ranks. The intent, the player's ask: "see
-- what the rank ups do, not just +1 rank to X", and know "what I am taking
-- as an upgrade, whether it is worth it".

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local test, eq, check = T.test, T.eq, T.check

local GREEN = "|cff1eff00"
-- The class unit the simulated hits use, large enough that whole numbers
-- keep a percent.
local UNIT = 3000

local function plain(s)
  return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- A class with a tower that does not fall, no crits, no point cap, one
-- far-off spawn and a large damage unit.
local CLASSES = { "MAGE", "ROGUE", "WARLOCK", "DRUID" }
for _, class in ipairs(CLASSES) do
  local c = T.deepCopy(ns.Content.sets[class])
  c.unit = UNIT
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.tower.mods = c.tower.mods or {}
  c.tower.mods[#c.tower.mods + 1] = { stat = D.M_CRIT, value = -500 }
  c.waves = { { at = 0, groups = { { enemy = T.ordinaryEnemy(c), count = 1, every = 1, delay = 100000 } } } }
  ns.Content.sets[class .. "_RANKS"] = c
end

-- An enemy standing by the tower that outlasts the test.
local function park(w)
  local s = Sim.World.spawnEnemy(w, T.ordinaryEnemy(ns.Content.sets[w.header.class]), 0)
  local ent = w.ent
  ent.x[s], ent.y[s] = 0, 15 * Sim.World.SUB
  ent.dist[s], ent.speed[s] = 0, 0
  ent.hp[s], ent.maxHp[s] = 1000000000, 1000000000
  return s
end

-- Plays ticks ticks; calls hit(source ability id, amount) for each hit on
-- enemy slot s.
local function play(w, s, ticks, hit)
  local id, from = w.ent.id[s], 0
  for _ = 1, ticks do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if kind == "shot" then
        from = v
      elseif kind == "area" then
        from = b
      elseif kind == "hit" and b == id then
        hit(from, (v - v % 2) / 2)
      end
    end)
  end
end

-- The distinct amounts card id's run deals at rank that it does not deal
-- at the other rank, largest first.
local function amounts(class, id, rank)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class .. "_RANKS" })
  T.own(w, id)
  for r = 2, rank do T.own(w, id, r) end
  local seen = {}
  play(w, park(w), 1500, function(_, amount) seen[amount] = true end)
  return seen
end

local function only(a, b)
  local out = {}
  for amount in pairs(a) do
    if not b[amount] then out[#out + 1] = amount end
  end
  table.sort(out, function(x, y) return x > y end)
  return out
end

-- A world a card's lines can be read from without a run.
local function bare(class)
  local spec = Sim.compile(ns.Content.sets[class])
  return { spec = spec, header = { class = class }, card = { picks = {} }, abl = { n = 0, state = {}, spec = {} } }
end

local ALL = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- A client with every locale string, for the lines themselves.
local function lines()
  return T.client().start()
end

test("ranks: the sample cards name what grows, from what to what", function()
  local ans = lines()
  local function line(class, id, rank)
    local w = bare(class)
    return plain(ans.Ranks.line(w, w.spec.cardIndex[id], rank, "CARD_" .. id))
  end
  eq(line("MAGE", 1449, 3), "189% to 238% Arcane", "Arcane Explosion III")
  eq(line("MAGE", 133, 3), "250% to 315% Fire, 54% to 68% burn", "Fireball III")
  eq(line("MAGE", 11366, 4), "1870% to 2255% Fire, 255% to 308% burn", "Pyroblast IV")
  eq(line("MAGE", 400613, 2), "40% to 54% burn, 250% to 338% Fire", "Living Bomb II: its burn once")
  eq(line("ROGUE", 1943, 2), "40%/s to 54%/s bleed", "Rupture: a second, as its card reads")
  eq(line("WARLOCK", 697, 2), "Bite 30% to 41% Shadow", "Voidwalker: the taunt does not grow")
  eq(line("DRUID", 24858, 2), "Stars 200>350%, 240>420%, wind 70>116%", "Moonkin Form")
  eq(line("PALADIN", 21084, 2), "Judgement 300% to 405%, swing 25% to 34%", "Righteousness")
  eq(line("WARRIOR", 772, 2), "Bleed 105% to 142%, sweep 100% to 135%", "Rend")
  eq(line("HUNTER", 1293241, 2), "Dive 104% to 140%, bite 27% to 36%", "Summon Hawk")
  -- What a finisher gains per point is raised too: in the line where it
  -- fits, else in the tooltip.
  eq(line("WARRIOR", 20662, 2), "250% to 338% Physical, 3% to 4% a Rage", "Execute")
  eq(line("ROGUE", 400009, 2), "1000% to 1350% Physical", "Between the Eyes")
  local function spent(class, id)
    local w = bare(class)
    local out = ans.Ranks.spent(w, w.spec.cardIndex[id], 2, "CARD_" .. id)
    return plain(table.concat(out, "\n"))
  end
  eq(spent("ROGUE", 1752), "Eviscerate: 100% to 135% a point above the cost", "Sinister Strike's card")
  eq(spent("ROGUE", 400009), "Between the Eyes: 170% to 230% a point above the cost", "Between the Eyes")
  eq(spent("DRUID", 768), "Ferocious Bite: 150% to 203% a point above the cost", "Feral")
  eq(spent("WARRIOR", 20662), "", "Execute's line says it already")
  -- The new value alone is green.
  local w = bare("MAGE")
  eq(ans.Ranks.line(w, w.spec.cardIndex[1449], 3, "CARD_1449"),
    "189% to " .. GREEN .. "238%|r Arcane", "the new value in green")
end)

test("ranks: a simulated hit grows by what the card says", function()
  local ans = lines()
  -- Card id, the ranks compared and, for each number the card says grows,
  -- its old and new value.
  local samples = {
    { "MAGE", 1449, 2, 3, { { 189, 238 } } },
    { "MAGE", 133, 2, 3, { { 250, 315 }, { 54, 68 } } },
    { "ROGUE", 1943, 2, 3, { { 54, 68 } } },
    { "WARLOCK", 697, 2, 3, { { 41, 51 } } },
    { "DRUID", 24858, 2, 3, { { 350, 500 }, { 116, 161 } } },
  }
  for _, s in ipairs(samples) do
    local class, id, low, high, grows = s[1], s[2], s[3], s[4], s[5]
    local w = bare(class)
    local said = plain(ans.Ranks.line(w, w.spec.cardIndex[id], high, "CARD_" .. id))
    local before, after = amounts(class, id, low), amounts(class, id, high)
    local old, new = only(before, after), only(after, before)
    eq(#old, #new, class .. " " .. id .. ": as many hits change")
    for _, g in ipairs(grows) do
      check(said:find(g[1] .. "%D+" .. g[2]), class .. " " .. id .. ": the card says " .. g[1] .. " to " .. g[2] .. ": " .. said)
      local found = false
      for i = 1, #old do
        -- Within what rounding to whole percent leaves open.
        if math.abs(new[i] / old[i] - g[2] / g[1]) < 0.02 then found = true end
      end
      check(found, class .. " " .. id .. ": no hit grows " .. g[1] .. " to " .. g[2] .. " times: "
        .. table.concat(old, " ") .. " to " .. table.concat(new, " "))
    end
  end
end)

test("ranks: a card shows each spell's share of the damage of the last 3 waves", function()
  local ans = lines()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "MAGE_RANKS" })
  T.own(w, 5143)
  T.own(w, 133)
  local s = park(w)
  local spec = w.spec
  local function share(id)
    return ans.Ranks.share(w, spec.cardIndex[id], "CARD_" .. id)
  end
  eq(share(133), nil, "blank before any damage")
  -- Arcane Missiles' hits are its own alone (ability 7020), so its share
  -- can be read from the hit events.
  local total, missiles = 0, 0
  play(w, s, 1200, function(from, amount)
    total = total + amount
    if from == 7020 then missiles = missiles + amount end
  end)
  check(total > 0, "the enemy was hit")
  eq(share(5143), ("%.0f%% of your damage, last wave"):format(math.floor(100 * missiles / total + 0.5)),
    "Arcane Missiles' share")
  -- The Mage's damage here: Shoot, Arcane Explosion and the two picked.
  local sum = 0
  for _, id in ipairs({ 5143, 133, 5019, 1449 }) do
    local text = share(id)
    check(text, "a share for " .. id)
    local percent = tonumber(text:match("^(%d+)%% of your damage, last wave$"))
    check(percent, "the share's words: " .. text)
    sum = sum + percent
  end
  check(math.abs(sum - 100) <= 2, "the shares add up to the whole: " .. sum)
  -- Waves older than the last three no longer count.
  w.wave = w.wave + 3
  eq(share(133), nil, "nothing counted in the last three waves")
end)

test("ranks: two spells with one damage over time each count their own ticks", function()
  local ans = lines()
  -- Corruption and Seed of Corruption put the same status on an enemy.
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "WARLOCK_RANKS" })
  T.own(w, 172)
  T.own(w, 27243)
  local spec, s = w.spec, park(w)
  -- Seed of Corruption spends shards, which only kills give.
  local shards = spec.abilities[spec.cards[spec.cardIndex[27243]].abilities[1]].ctr
  for _ = 1, 12 do
    w.ctr.value[shards] = spec.counters[shards].cap
    play(w, s, 100, function() end)
  end
  local function share(id)
    local text = ans.Ranks.share(w, spec.cardIndex[id], "CARD_" .. id)
    check(text, "a share for " .. id)
    return tonumber(text:match("^(%d+)%% of your damage, last wave$"))
  end
  local corruption, seed = share(172), share(27243)
  check(corruption > 0 and seed > 0, "both dealt damage")
  -- With the starter's two spells they cannot pass the whole unless one
  -- tick is counted for both; each share rounds by half a percent at most.
  local sum = corruption + seed + share(686) + share(5740)
  check(sum <= 102, "each tick counted once: " .. sum)
end)

test("ranks: the share is blank after a reload until a wave has been played", function()
  local ans = lines()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "MAGE_RANKS" })
  T.own(w, 133)
  local s = park(w)
  play(w, s, 400, function() end)
  local function share(world)
    return ans.Ranks.share(world, world.spec.cardIndex[133], "CARD_133")
  end
  check(share(w), "a share while playing")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(share(r), nil, "blank in the restored run")
  -- The rest of the wave under way is only part of it: still blank.
  play(r, s, 400, function() end)
  eq(share(r), nil, "blank while the wave the reload cut goes on")
  r.wave = r.wave + 1
  play(r, s, 400, function() end)
  check(share(r), "a share again once a whole wave was counted")
end)

test("ranks: the damage count changes nothing in the run", function()
  -- Fills the count with values no fight made, so that a step which read
  -- any of them would go differently.
  local function poison(w)
    local t = w.cache.tally
    for _, b in ipairs(t.buckets) do
      b.wave, b.total = w.wave, 1000000000
      for i = 1, t.abilityN do b.ability[i] = 1000000000 end
      for i = 1, t.statusN do b.status[i] = 1000000000 end
    end
    for k = 1, #t.from do t.from[k] = 1 end
  end
  local function run(touch)
    local w = Sim.newRun({ seed = 11, keystone = 1, class = "MAGE" })
    for _ = 1, 1500 do
      -- The starter draft cannot be skipped; later ones are.
      if w.draft.open == 1 then Sim.queueInput(w, "pick", w.draft.n == 0 and 1 or 0) end
      if touch then poison(w) end
      Sim.step(w)
    end
    check(w.tick > 1000, "the run was fought: " .. w.tick)
    return Sim.snapshot(w)
  end
  eq(run(true), run(false), "the same run whatever was counted")
end)

-- A run started from the setup panel, its starter draft open.
local function draftOpen(class)
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class " .. class)
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  eq(ans.Panels.current(), "draft", "the starter draft")
  return c, ans, ans.Driver.getWorld()
end

local function offer(c, ans, w, id, rank)
  local d = w.draft
  d.offerN, d.card[1], d.rank[1] = 1, w.spec.cardIndex[id], rank
  ans.Panels.refresh()
  local b = ans.Panels.frames.draft.offers[1]
  c.hover(b)
  return { face = plain(b.face:GetText()), third = b.note:IsShown() and b.note:GetText() or nil, tip = c.tooltip.lines }
end

local function tipOf(lines_)
  local out = {}
  for i, l in ipairs(lines_) do out[i] = plain(l) end
  return table.concat(out, "\n")
end

test("ranks: a Rank card's tooltip gives the damage, the other spells it raises and the note", function()
  local c, ans, w = draftOpen("mage")
  local got = offer(c, ans, w, 1449, 3)
  eq(got.face, "189% to 238% Arcane", "the card's second line")
  eq(tipOf(got.tip), "189% to 238% Arcane\nBefore bonuses: 57 to 71 a hit\nNothing else changes.",
    "Arcane Explosion III")
  eq(got.third, nil, "no share before a wave was played, and no note")
  c, ans, w = draftOpen("druid")
  got = offer(c, ans, w, 5176, 2)
  local tip = tipOf(got.tip)
  check(not tip:find("Also raises"), "no other spell the run does not own: " .. tip)
  c, ans, w = draftOpen("warrior")
  T.own(w, 20662)
  T.own(w, 29725)
  tip = tipOf(offer(c, ans, w, 20662, 2).tip)
  check(tip:find("\nAlso raises Sudden Death: 250%% to 338%% Physical, 3%% to 4%% a Rage\n"),
    "the other spell the run owns: " .. tip)
  -- Execute IV's gain per Rage grows from 3.7 to 4.4 damage, which whole
  -- numbers would give as 4 to 4.
  tip = tipOf(offer(c, ans, w, 20662, 4).tip)
  check(tip:find("\nBefore bonuses: 306 to 369 Physical, 3%.7 to 4%.4 a Rage\n"), "a change that shows: " .. tip)
  c, ans, w = draftOpen("rogue")
  tip = tipOf(offer(c, ans, w, 1752, 2).tip)
  check(tip:find("\nEviscerate: 100%% to 135%% a point above the cost\n"), "what the line has no room for: " .. tip)
  c, ans, w = draftOpen("paladin")
  got = offer(c, ans, w, 21084, 2)
  eq(plain(got.third), "Judgement: 405% Holy", "the spell's note while there is no share")
  check(tipOf(got.tip):find("\nNothing else changes.\nJudgement: 405% Holy", 1, true), "the note in the tooltip")
end)

-- The intent: a note never gives a rank I number beside a line that gives
-- a higher one.
test("ranks: a note gives the numbers its rank raises at the card's rank, and no other", function()
  local ans = lines()
  -- Every note a rank changes, as it reads at rank III.
  local expected = {
    ["WARRIOR 20662"] = "15 Rage; each one above adds 5%",
    ["WARRIOR 6572"] = "Defensive Stance; Thunder Clap 136%",
    ["PALADIN 21084"] = "Judgement: 510% Holy",
    ["PALADIN 20166"] = "Judgement: 510% Holy",
    ["PALADIN 1311649"] = "Judgement: 255%, 50% slow, mark 8 s",
    ["PALADIN 20375"] = "Judgement: 765%, x2 on a stunned foe",
    ["PALADIN 21082"] = "Judgement 510%, +20% Holy taken 40 s",
    ["PALADIN 20164"] = "Judgement: 510% and a 2 s stun",
    ["SHAMAN 51533"] = "Each bites for 102% a second, taunts",
    ["SHAMAN 192058"] = "85% Nature within 40; back in 20 s",
    ["MAGE 400613"] = "A 68% burn; the blast burns the same",
    ["DRUID 24858"] = "+5% crit, +30 Armor; 161% Typhoon 7 s",
    ["DRUID 439748"] = "Each star: 68% to foes within 8",
    ["DRUID 768"] = "Bite 255%/pt; Bear: 119% Swipe, Maul",
  }
  for _, class in ipairs(ALL) do
    local w = bare(class)
    for i = 1, w.spec.cardN do
      local def = w.spec.cards[i]
      if def.kind == D.CARD_SPELL and def.hidden == 0 and def.noRanks == 0 and def.maxRank >= 3 then
        for _, key in ipairs({ "CARD_" .. def.id, "LOOK_" .. class .. "_" .. def.id }) do
          local note = rawget(ans.L, key .. "_NOTE")
          if note then
            local id = class .. " " .. def.id
            eq(ans.Ranks.noteAt(w, i, 1, key, note), note, id .. ": as written at rank I")
            eq(plain(ans.Ranks.noteAt(w, i, 3, key, note)), expected[id] or note, id .. " at rank III")
            expected[id] = nil
          end
        end
      end
    end
  end
  eq(next(expected), nil, "every note listed was read")
end)

-- The card font's letter widths (Friz Quadrata at 10), read in the game
-- from space to z in character order, in hundredths of a unit. Their sum
-- runs a little over the width the game gives a whole line.
local ADVANCES = [[
333 500 667 683 600 767 933 500 350 350 667 675 342 433 342 508 683 592 683 675 683 675 683 675 683 683 342
342 592 675 592 592 925 850 683 758 767 600 517 842 842 350 342 692 600 1092 842 925 600 942 692 600 600 842
683 1092 767 683 683 425 442 350 600 592 583 600 675 600 683 600 433 683 675 342 342 600 342 1008 675 683 683
683 433 517 433 675 600 925 600 600 600]]

local function widthOf()
  local glyph, code = {}, 32
  for advance in ADVANCES:gmatch("%d+") do
    glyph[string.char(code)] = tonumber(advance) / 100
    code = code + 1
  end
  return function(text)
    local width = 0
    for char in text:gmatch(".") do width = width + glyph[char] end
    return width
  end
end

test("ranks: every Rank card's line fits its card at the game's letter widths", function()
  local c, ans = draftOpen("mage")
  local card = ans.Panels.frames.draft.offers[1].face:GetWidth()
  local width, cut, read = widthOf(), {}, 0
  for _, class in ipairs(ALL) do
    local w = bare(class)
    for i = 1, w.spec.cardN do
      local def = w.spec.cards[i]
      if def.kind == D.CARD_SPELL and def.hidden == 0 and def.noRanks == 0 then
        local keys = { "CARD_" .. def.id }
        local look = "LOOK_" .. class .. "_" .. def.id
        if rawget(ans.L, look .. "_FACE") then keys[2] = look end
        for _, key in ipairs(keys) do
          for rank = 2, def.maxRank do
            local line = ans.Ranks.line(w, i, rank, key)
            if line then
              read = read + 1
              local need = width(plain(line))
              if need > card then cut[#cut + 1] = ("%s %s %d: %.1f"):format(class, key, rank, need) end
            end
          end
        end
      end
    end
  end
  check(read > 0, "lines read")
  eq(table.concat(cut, "\n"), "", "lines wider than " .. card .. " units")
end)

test("ranks: a card for a taken slot says what it replaces and the rank it keeps", function()
  local c, ans, w = draftOpen("paladin")
  local spec = w.spec
  T.own(w, 21084)
  local got = offer(c, ans, w, 20375, 0)
  eq(got.face, "35% of swings add 70% Holy", "at rank I the card reads as ever")
  eq(got.third, "Replaces Righteousness, keeps rank I", "what it replaces")
  check(tipOf(got.tip):find("\nJudgement: 450%, x2 on a stunned foe\n", 1, true), "its note as ever too")
  T.own(w, 21084, 2)
  got = offer(c, ans, w, 20375, 0)
  eq(got.face, "35% of swings add 95% Holy", "its numbers at the rank the slot keeps")
  eq(got.third, "Replaces Righteousness, keeps rank II", "the rank kept")
  check(tipOf(got.tip):find("\nJudgement: 608%, x2 on a stunned foe\n", 1, true), "the note at the rank the slot keeps")
  eq(spec.cards[spec.cardIndex[21084]].maxRank, 4, "a seal ranks")
end)

test("ranks: a card says when it takes its slot back to rank I", function()
  -- A new beast starts at rank I.
  local c, ans, w = draftOpen("hunter")
  T.own(w, 25012)
  T.own(w, 25012, 2)
  eq(offer(c, ans, w, 1264455, 0).third, "Replaces Wind Serpent, now at rank I", "a Hunter beast")
  -- A card with one rank lowers the slot to it.
  c, ans, w = draftOpen("warlock")
  T.own(w, 980)
  eq(offer(c, ans, w, 1225228, 0).third, "Replaces Bane of Agony", "nothing lost at rank I")
  T.own(w, 980, 2)
  T.own(w, 980, 3)
  eq(offer(c, ans, w, 1225228, 0).third, "Replaces Bane of Agony, now at rank I", "the ranks lost")
  T.own(w, 1225228)
  eq(w.elem.rank[w.spec.cards[w.spec.cardIndex[1225228]].elem], 1, "as the draft takes it")
end)

test("ranks: Light's Vigil offers no rank up", function()
  local spec = Sim.compile(ns.Content.sets.PALADIN)
  eq(spec.cards[spec.cardIndex[1310911]].maxRank, 1, "Light's Vigil")
end)
