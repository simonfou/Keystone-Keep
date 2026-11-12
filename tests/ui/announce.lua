-- UI/Announce.lua and the board's bursts on the mock client: a line when a
-- wave starts and when a framed enemy spawns, a burst when a fuse enemy
-- explodes and when an enemy splits; their text, place, size, timing,
-- fade and colour, two at once, a missing name, a full pool, a reset, a
-- restore, the calls they make, and legacy content's calls unchanged by
-- the module.
-- Built on small content of its own, registered at load as
-- Content.sets.AN_*: waves with alternatives, a sapper (kind 56, fuse), a
-- splitter (kind 59, into three kind 54), a lesser boss (kind 60) and an
-- end boss (kind 65) that spawn together.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

local UNIT = 256
local REF = 251
local DISC = 130924
local STEP = 0.05
-- The kinds of the fixture.
local SAPPER, SPLITTER, RAT, ELITE, BOSS, GRUNT = 56, 59, 54, 60, 65, 50
-- The font of each rank, and its size in px (Forever's FontStyles.xml and
-- Fonts.xml: both inherit SystemFont_Shadow_Large, 16); an end boss's line
-- is drawn at 1.25 times.
local FONTS = { wave = "GameFontHighlightLarge", elite = "GameFontNormalLarge", boss = "GameFontNormalLarge" }
local FONT_PX = { GameFontHighlightLarge = 16, GameFontNormalLarge = 16 }
local BOSS_SCALE = 1.25
-- How long each rank's line shows, and how long its fade lasts.
local SHOW = { wave = { 2, 0.6 }, elite = { 2.5, 0.8 }, boss = { 3, 1 } }
-- The rows' centres over the board's bottom edge at scale 1, top down.
local ROW_Y = { 66, 42, 18 }

local localeL
local function locale()
  if not localeL then
    local _, L = T.localeKeys()
    localeL = L
  end
  return localeL
end

local function g(kind, count, every, delay)
  return { enemy = kind, count = count, every = every, delay = delay }
end

local function alt(...)
  return { groups = { ... } }
end

local function enemy(kind, more)
  local e = { kind = kind, hp = 100, armor = 0, radius = 3, speed = 1, damage = 0, cooldown = 20, range = 0 }
  for k, v in pairs(more or {}) do e[k] = v end
  return e
end

-- A tower that never falls and a row that never fires; a sapper that
-- walks in fast and bursts on its first attack; a still splitter into
-- three rats; a still lesser boss and end boss. Wave 1 (alternatives): the
-- sapper, with or without a grunt; wave 2 at 200 (alternatives): the
-- lesser boss and the end boss in the same tick, with or without a
-- grunt; wave 3 at 400: the splitter. waves replaces the waves.
local function fixture(waves)
  return {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 } },
    abilities = {
      { id = 1, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 99, school = D.FROST, tags = D.TAG_SPELL,
        power = 1000000, sel = { { filter = D.F_ANY, score = D.S_NEAREST } } },
    },
    statuses = {},
    enemies = {
      enemy(SAPPER, { damage = 40, fuse = 1, speed = 400 }),
      enemy(SPLITTER, { deathEnemy = RAT, deathCount = 3 }),
      enemy(RAT, { hp = 50, radius = 2 }),
      enemy(ELITE, { hp = 1000000000, radius = 4, flags = D.FLAG_ELITE }),
      enemy(BOSS, { hp = 1000000000, radius = 6, flags = D.FLAG_BOSS }),
      enemy(GRUNT),
    },
    waves = waves or {
      { at = 0, alts = { alt(g(SAPPER, 1, 1, 0)), alt(g(SAPPER, 1, 1, 0), g(GRUNT, 1, 1, 0)) } },
      { at = 200, alts = { alt(g(ELITE, 1, 1, 0), g(BOSS, 1, 1, 0)),
        alt(g(ELITE, 1, 1, 0), g(BOSS, 1, 1, 0), g(GRUNT, 1, 1, 0)) } },
      { at = 400, groups = { g(SPLITTER, 1, 1, 0) } },
    },
  }
end

ns.Content.sets.AN_RUN = fixture()
-- The same enemies with plain waves: no wave event.
ns.Content.sets.AN_PLAIN = fixture({
  { at = 0, groups = { g(SAPPER, 1, 1, 0) } },
  { at = 200, groups = { g(ELITE, 1, 1, 0), g(BOSS, 1, 1, 0) } },
  { at = 400, groups = { g(SPLITTER, 1, 1, 0) } },
})

-- The board and the announcements on a mock client, side units wide,
-- with Compat, the addon's looks and strings (opts.L replaces them,
-- opts.noLocale leaves them out). opts.noAnnounce leaves the module out,
-- opts.modules lists more UI modules to load. Returns Board, the client
-- and the ns.
local function annBoard(opts, side)
  opts = opts or {}
  local c = T.client(opts)
  local bns = { Content = opts.content or ns.Content, Sim = Sim }
  if not opts.noLocale then bns.L = opts.L or locale() end
  c.load("Compat/Client.lua", bns)
  c.load("Compat/Api.lua", bns)
  c.load("UI/Board.lua", bns)
  for _, name in ipairs(opts.modules or {}) do c.load("UI/" .. name .. ".lua", bns) end
  if not opts.noAnnounce then c.load("UI/Announce.lua", bns) end
  bns.Board.create(c.UIParent):SetSize(side or REF, side or REF)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns.Board, c, bns
end

-- The tower in slot 1, then one entity per kind (enemies for the
-- roster's kinds), spread along x.
local function handWorld(kinds)
  local ent = { count = 0, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {} }
  local function add(kind)
    local i = ent.count + 1
    ent.count = i
    ent.alive[i], ent.id[i], ent.kind[i] = true, 100 + i, kind
    ent.team[i] = kind >= 40 and kind <= 99 and World.TEAM_ENEMY or World.TEAM_KEEP
    ent.x[i], ent.y[i], ent.radius[i] = -20480 + (i - 1) * 2560, 6400, 512
  end
  add(1)
  for _, kind in ipairs(kinds) do add(kind) end
  return { arenaHalf = World.ARENA_HALF, tick = 10, ent = ent, towerSlot = 1 }
end

-- A region's alpha times its parents'.
local function alphaOf(r)
  local a = 1
  while r do
    a = a * (r.alpha or 1)
    r = r.parent
  end
  return a
end

-- The announcement lines shown on the board, top down: { text, rank,
-- font, alpha, y (the centre over the board's bottom edge), x (the centre
-- off the board's centre), top, height
-- (the font's px on the screen), scale }.
local function lines(c, Board)
  local out = {}
  local left, bottom, width = c.rect(Board.frame)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.kkRank and c.under(r, Board.frame) and r:IsVisible() then
      local l, b, w, h = c.rect(r)
      local s = r:GetEffectiveScale()
      local y = b + h / 2 - bottom
      out[#out + 1] = { text = r:GetText(), rank = r.kkRank, font = r.font, alpha = alphaOf(r), y = y,
        x = l + w / 2 - left - width / 2,
        top = y + FONT_PX[r.font] * s / 2, height = FONT_PX[r.font] * s, scale = s }
    end
  end
  table.sort(out, function(a, b) return a.y > b.y end)
  return out
end

-- The lines as "rank:text" top down, joined by "|".
local function said(c, Board)
  local out = {}
  for _, l in ipairs(lines(c, Board)) do out[#out + 1] = l.rank .. ":" .. tostring(l.text) end
  return table.concat(out, "|")
end

-- The visible textures on the board that draw no entity and have one
-- centre anchor, with their layer, sublevel, size, centre and colour.
local function effects(c, Board)
  local out = {}
  local bl, bb, bw, bh = c.rect(Board.frame)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1
      and r.points[1].point == "CENTER" then
      local l, b, w, h = c.rect(r)
      local col = r.color or r.vertex
      out[#out + 1] = { tex = r, layer = r.layer .. " " .. tostring(r.sublevel), w = w, h = h,
        x = l + w / 2 - (bl + bw / 2), y = b + h / 2 - (bb + bh / 2), alpha = r.alpha, disc = r.file == DISC,
        rgb = ("%.0f,%.0f,%.0f"):format(col[1] * 255, col[2] * 255, col[3] * 255) }
    end
  end
  return out
end

-- The effects on layer ("ARTWORK 4" ...).
local function onLayer(c, Board, layer)
  local out = {}
  for _, e in ipairs(effects(c, Board)) do
    if e.layer == layer then out[#out + 1] = e end
  end
  return out
end

local BLAST, CORE, SPLIT, DEATH, AREA = "ARTWORK 4", "ARTWORK 5", "BORDER 1", "ARTWORK 3", "BORDER 0"

local function near(a, b, what, tol)
  check(math.abs(a - b) < (tol or 1e-6), ("%s: %.6f, expected %.6f"):format(what, a, b))
end

local function dist(a, b)
  local d = 0
  for k = 1, 3 do d = d + (a[k] - b[k]) ^ 2 end
  return math.sqrt(d)
end

local function rgbOf(s)
  local r, gg, b = s:match("^(%d+),(%d+),(%d+)$")
  return { tonumber(r), tonumber(gg), tonumber(b) }
end

-- Steps world w once on Board, draining its events into it, at time t;
-- returns the events of the step by kind.
local function frame(Board, w, t)
  Board.capture(w)
  Sim.step(w)
  Board.setTime(t)
  local seen = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    seen[kind] = seen[kind] or {}
    seen[kind][#seen[kind] + 1] = { a = a, b = b, x = x, y = y, v = v }
    Board.onEvent(kind, a, b, x, y, v)
  end)
  Board.render(w, 1)
  return seen
end

-- The slot of enemy kind standing in w, or nil.
local function slotOfKind(w, kind)
  for i = 1, w.ent.count do
    if w.ent.alive[i] and w.ent.kind[i] == kind then return i end
  end
end

---------------------------------------------------------------------------
-- The fixture's run, end to end.

test("announce: a run with wave alternatives announces each wave and its bosses as they arrive, never before", function()
  local Board, c = annBoard()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "AN_RUN" })
  Sim.drainEvents(w, function() end)
  Board.render(w, 1)
  eq(said(c, Board), "", "nothing before the first step")
  local t = 1
  local waves, bossesAt, explodedAt, splitAt = {}, nil, nil, nil
  while w.tick < 460 do
    t = t + STEP
    local before = w.wave
    local seen = frame(Board, w, t)
    if w.wave ~= before then
      check(seen.wave and #seen.wave == 1, ("tick %.0f: one wave event as wave %.0f starts"):format(w.tick, w.wave))
      eq(seen.wave[1].a, w.wave, "the wave event's number")
      waves[#waves + 1] = w.wave
      local top = lines(c, Board)[1]
      eq(top and top.text, "Wave " .. w.wave, w.wave .. ": the line")
      eq(top and top.rank, "wave", w.wave .. ": a wave line")
      if w.wave == 2 then
        bossesAt = t
        eq(said(c, Board), "wave:Wave 2|elite:Murkdeep|boss:Ramstein the Gorger",
          "wave 2: its line, then the lesser boss and the end boss, stacked")
      end
    elseif seen.wave then
      check(false, "a wave event with no wave start")
    end
    if not bossesAt then
      check(not said(c, Board):find("elite:", 1, true) and not said(c, Board):find("boss:", 1, true),
        ("tick %.0f: no boss named before it spawns"):format(w.tick))
    end
    if seen.explode then
      explodedAt = t
      eq(#onLayer(c, Board, BLAST), 1, "the sapper's blast")
      eq(onLayer(c, Board, BLAST)[1].rgb, "255,30,30", "in scarlet")
      eq(#onLayer(c, Board, CORE), 1, "its core")
      local discs = 0
      for _, e in ipairs(onLayer(c, Board, DEATH)) do
        if e.disc and e.rgb == "217,64,51" then discs = discs + 1 end
      end
      eq(discs, 1, "and its death disc")
    end
    if w.wave == 3 and not splitAt and slotOfKind(w, SPLITTER) then
      -- The splitter dies to a keep hit; its split comes at the end of the
      -- next tick.
      check(Sim.Effect.damage(w, w.towerSlot, slotOfKind(w, SPLITTER), 1000000000, 0), "the splitter dies")
      t = t + STEP
      local split = frame(Board, w, t)
      check(split.split and split.split[1].b == 3, "a split of three")
      splitAt = t
      local rings = onLayer(c, Board, SPLIT)
      eq(#rings, 1, "the split's disc")
      eq(rings[1].rgb, "200,70,60", "in its adds' colour")
    end
  end
  eq(table.concat(waves, " "), "1 2 3", "three waves announced")
  check(explodedAt and explodedAt < bossesAt, "the sapper burst in wave 1")
  check(splitAt, "the splitter split")
  -- Long after: nothing left.
  t = t + 5
  Board.setTime(t)
  Board.render(w, 1)
  eq(said(c, Board), "", "every line gone")
  eq(#effects(c, Board), 0, "every effect gone")
end, nil, 1)

test("announce: content without the wave event shows no wave line, its bosses still named as they spawn", function()
  local Board, c = annBoard()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "AN_PLAIN" })
  local t, waveEvents, named = 1, 0, ""
  while w.tick < 260 do
    t = t + STEP
    local seen = frame(Board, w, t)
    if seen.wave then waveEvents = waveEvents + 1 end
    for _, l in ipairs(lines(c, Board)) do
      check(l.rank ~= "wave", "no wave line")
      if not named:find(l.text, 1, true) then named = named .. l.text .. ";" end
    end
  end
  eq(waveEvents, 0, "no wave event")
  eq(named, "Murkdeep;Ramstein the Gorger;", "the bosses named")
  -- The fixture of tests/run.lua neither.
  local f = Sim.newRun({ seed = 3, keystone = 1, class = "TEST" })
  while f.tick < 400 do
    t = t + STEP
    local seen = frame(Board, f, t)
    check(not seen.wave and not seen.explode and not seen.split, "the fixture pushes none of the new events")
    eq(said(c, Board), "", "the fixture: no line")
  end
end)

---------------------------------------------------------------------------
-- Lines.

test("announce: each line's text, font, place under the tower, and timing with its fade", function()
  for _, k in ipairs({ { "wave", "Wave 7" }, { "elite", "Murkdeep" }, { "boss", "Ramstein the Gorger" } }) do
    local rank, text = k[1], k[2]
    local Board, c = annBoard()
    local w = handWorld({ ELITE, BOSS })
    w.wave = 7
    Board.render(w, 1)
    if rank == "wave" then
      Board.onEvent("wave", 7, 2, 0, 0, 0)
    else
      local i = rank == "elite" and 2 or 3
      Board.onEvent("spawn", w.ent.id[i], w.ent.kind[i], w.ent.x[i], w.ent.y[i], 0)
    end
    eq(said(c, Board), "", rank .. ": nothing before the render")
    Board.render(w, 1)
    local l = lines(c, Board)
    eq(#l, 1, rank .. ": one line")
    eq(l[1].text, text, rank .. ": its text")
    eq(l[1].font, FONTS[rank], rank .. ": its font")
    eq(l[1].alpha, 1, rank .. ": opaque")
    near(l[1].y, ROW_Y[1], rank .. ": in the top row of the band")
    near(l[1].x, 0, rank .. ": centred")
    -- Under the tower and the ring of its ultimate (1.6 times its side).
    local towerPx = 2 * 8 * UNIT * REF / (2 * World.ARENA_HALF)
    check(l[1].top < REF / 2 - 1.6 * towerPx / 2, rank .. ": under the tower's ring")
    local seconds, fade = SHOW[rank][1], SHOW[rank][2]
    Board.setTime(1 + seconds - fade - 0.01)
    Board.render(w, 1)
    eq(lines(c, Board)[1].alpha, 1, rank .. ": opaque until its fade")
    Board.setTime(1 + seconds - fade / 2)
    Board.render(w, 1)
    near(lines(c, Board)[1].alpha, 0.5, rank .. ": half faded halfway through its fade")
    Board.setTime(1 + seconds - 0.01)
    Board.render(w, 1)
    check(#lines(c, Board) == 1 and lines(c, Board)[1].alpha < 0.05, rank .. ": almost gone at its end")
    Board.setTime(1 + seconds)
    Board.render(w, 1)
    eq(#lines(c, Board), 0, rank .. ": gone after " .. seconds .. " s")
  end
end)

test("announce: an end boss's line is larger than a lesser boss's, and a wave's apart from both", function()
  check(FONTS.wave ~= FONTS.elite and FONTS.wave ~= FONTS.boss, "the wave line in its own font")
  local Board, c = annBoard()
  local w = handWorld({ ELITE, BOSS })
  w.wave = 1
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
  Board.onEvent("wave", 1, 1, 0, 0, 0)
  Board.render(w, 1)
  local l = lines(c, Board)
  eq(#l, 3, "three lines")
  near(l[1].height, 16, "the lesser boss's line 16 px")
  near(l[2].height, 16 * BOSS_SCALE, "the end boss's line 20 px")
  near(l[3].height, 16, "the wave's line 16 px")
  near(l[2].x, 0, "the end boss's line centred")
  near(l[2].y, ROW_Y[2], "in its row")
end)

test("announce: two framed enemies at once and a boss while a wave line shows stack; a fourth takes the row nearest its end", function()
  local Board, c, bns = annBoard()
  local w = handWorld({ ELITE, BOSS, 61, 66 })
  w.wave = 3
  local id = w.ent.id
  Board.onEvent("spawn", id[2], ELITE, 0, 0, 0)
  Board.onEvent("spawn", id[3], BOSS, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep|boss:Ramstein the Gorger", "two at once, in their spawn order")
  local l = lines(c, Board)
  near(l[1].y, ROW_Y[1], "the first in the top row")
  near(l[2].y, ROW_Y[2], "the second under it")
  check(l[1].y - l[1].height / 2 >= l[2].top, "apart")
  -- A wave line while they show: the third row.
  Board.setTime(1.5)
  Board.onEvent("wave", 3, 1, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep|boss:Ramstein the Gorger|wave:Wave 3", "the wave line under them")
  near(lines(c, Board)[3].y, ROW_Y[3], "in the third row")
  -- A fourth line: the row closest to its end, the lesser boss's (ends at
  -- 3.5, the end boss's at 4, the wave's at 3.5 but later in the rows).
  Board.setTime(1.6)
  Board.onEvent("spawn", id[5], 66, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "boss:Aku'mai|boss:Ramstein the Gorger|wave:Wave 3", "Aku'mai takes the lesser boss's row")
  -- The rows keep their place as lines end.
  Board.setTime(3.6)
  Board.render(w, 1)
  eq(said(c, Board), "boss:Aku'mai|boss:Ramstein the Gorger", "the wave line gone")
  l = lines(c, Board)
  near(l[1].y, ROW_Y[1], "Aku'mai in its row")
  near(l[2].y, ROW_Y[2], "Ramstein in its row")
  -- A free row is the highest one.
  Board.onEvent("spawn", id[4], 61, 0, 0, 0)
  Board.render(w, 1)
  near(lines(c, Board)[3].y, ROW_Y[3], "the third row, the only free one")
  eq(bns.Announce.rows()[3].text, "Old Murk-Eye", "Old Murk-Eye")
end)

test("announce: a name the locale lacks shows nothing, never its key; nor a wave without the format", function()
  local L = setmetatable({ ENEMY_65 = "Ramstein the Gorger" }, { __index = function(_, key) return key end })
  local Board, c = annBoard({ L = L })
  local w = handWorld({ ELITE, BOSS })
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.onEvent("wave", 1, 1, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "", "no name for Murkdeep, no wave format: nothing")
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" then
      check(r.text == nil or not tostring(r.text):find("ENEMY_", 1, true), "no raw key set")
      check(r.text == nil or not tostring(r.text):find("WAVE_FMT", 1, true), "no raw format set")
    end
  end
  Board.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "boss:Ramstein the Gorger", "the named one shows")
  -- An empty name is no name; no locale at all, no line.
  local B2, c2 = annBoard({ L = { ENEMY_60 = "" } })
  B2.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  B2.render(w, 1)
  eq(said(c2, B2), "", "an empty name")
  local B3, c3 = annBoard({ noLocale = true })
  B3.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
  B3.onEvent("wave", 1, 1, 0, 0, 0)
  B3.render(w, 1)
  eq(said(c3, B3), "", "no locale")
end)

test("announce: only a framed enemy standing on the board is named; a regular token, an ally or a gone enemy is not", function()
  local Board, c = annBoard()
  local w = handWorld({ 50, 56, ELITE, BOSS })
  local id = w.ent.id
  -- Regular tokens and a kind without a look's frame.
  Board.onEvent("spawn", id[2], 50, 0, 0, 0)
  Board.onEvent("spawn", id[3], 56, 0, 0, 0)
  Board.onEvent("spawn", id[1], 1, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "", "no line for regular tokens or the tower")
  -- A framed kind on the keep's team, an id not on the board, one that
  -- died before the render.
  w.ent.team[4] = World.TEAM_KEEP
  Board.onEvent("spawn", id[4], ELITE, 0, 0, 0)
  Board.onEvent("spawn", 999, BOSS, 0, 0, 0)
  w.ent.alive[5] = false
  Board.onEvent("spawn", id[5], BOSS, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "", "none of them")
  -- A wave event for another wave than the world's.
  w.wave = 4
  Board.onEvent("wave", 3, 1, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "", "a stale wave")
  Board.onEvent("wave", 4, 1, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "wave:Wave 4", "the world's wave")
end)

test("announce: while the run waits no line shows, and the lines shown leave", function()
  local Board, c = annBoard()
  local w = handWorld({ ELITE })
  w.status, w.draft = "running", { open = 0 }
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep", "shown while running")
  w.draft.open = 1
  Board.render(w, 1)
  eq(said(c, Board), "", "a draft open: gone")
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.render(w, 1)
  w.draft.open = 0
  Board.render(w, 1)
  eq(said(c, Board), "", "a line drained during the draft is dropped")
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.render(w, 1)
  w.status = "won"
  Board.render(w, 1)
  eq(said(c, Board), "", "the run over: gone")
end)

test("announce: the band shrinks with a small board and keeps its size on a large one, always under the tower", function()
  for _, side in ipairs({ 115, REF / 2, REF, 2 * REF, 3 * REF }) do
    local Board, c = annBoard(nil, side)
    local w = handWorld({ ELITE, BOSS, 61 })
    w.wave = 2
    Board.onEvent("wave", 2, 1, 0, 0, 0)
    Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
    Board.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
    Board.render(w, 1)
    local l = lines(c, Board)
    eq(#l, 3, side .. ": three lines")
    local s = math.max(0.5, math.min(1, side / REF))
    near(l[1].scale, s, side .. ": the band's scale")
    near(l[3].y, ROW_Y[3] * s, side .. ": the bottom row")
    check(l[3].y - l[3].height / 2 >= 0, side .. ": inside the board")
    local towerPx = math.max(2, 2 * 8 * UNIT * side / (2 * World.ARENA_HALF))
    check(l[1].top < side / 2 - 1.6 * towerPx / 2, ("%.0f: the top line (%.1f) under the tower's ring (%.1f)"):format(
      side, l[1].top, side / 2 - 1.6 * towerPx / 2))
  end
end)

test("announce: a pause shorter than a line's time takes it away for good, and drops what comes during it", function()
  local Board, c, bns = annBoard()
  local paused = false
  bns.Driver = { isPaused = function() return paused end }
  local w = handWorld({ ELITE, BOSS })
  w.status, w.draft = "running", { open = 0 }
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep", "shown while running")
  paused = true
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(said(c, Board), "", "paused: gone")
  Board.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
  Board.setTime(1.4)
  Board.render(w, 1)
  eq(said(c, Board), "", "a line drained while paused does not show")
  paused = false
  for _, t in ipairs({ 1.5, 2, 3 }) do
    Board.setTime(t)
    Board.render(w, 1)
    eq(said(c, Board), "", t .. ": resumed within the line's time, nothing comes back")
  end
end)

test("announce: a board resized while lines show rescales the band, under the tower at every side", function()
  local Board, c = annBoard()
  local w = handWorld({ ELITE, BOSS, 61 })
  w.wave = 2
  Board.onEvent("wave", 2, 1, 0, 0, 0)
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
  Board.render(w, 1)
  near(lines(c, Board)[1].scale, 1, "the first scale")
  for _, side in ipairs({ REF / 2, 164, 115, REF, 2 * REF, REF * 0.75 }) do
    Board.frame:SetSize(side, side)
    Board.render(w, 1)
    local l = lines(c, Board)
    eq(#l, 3, side .. ": the three lines still show")
    local s = math.max(0.5, math.min(1, side / REF))
    near(l[1].scale, s, side .. ": the band's scale")
    for k = 1, 3 do near(l[k].y, ROW_Y[k] * s, side .. ": row " .. k) end
    local towerPx = math.max(2, 2 * 8 * UNIT * side / (2 * World.ARENA_HALF))
    check(l[1].top < side / 2 - 1.6 * towerPx / 2, ("%.0f: the top line (%.1f) under the tower's ring (%.1f)"):format(
      side, l[1].top, side / 2 - 1.6 * towerPx / 2))
  end
end)

test("announce: kept events merge, so a run of one lesser boss's spawns never hides the end boss after it", function()
  local kinds = {}
  for k = 1, 9 do kinds[k] = ELITE end
  kinds[10] = BOSS
  local Board, c = annBoard()
  local w = handWorld(kinds)
  for i = 2, 11 do Board.onEvent("spawn", w.ent.id[i], w.ent.kind[i], 0, 0, 0) end
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep|boss:Ramstein the Gorger", "nine lesser bosses of one kind, one line, and the end boss")
  -- Nine of one kind leave room for another lesser boss after them.
  kinds[10] = 61
  local B1, c1 = annBoard()
  local w1 = handWorld(kinds)
  for i = 2, 11 do B1.onEvent("spawn", w1.ent.id[i], w1.ent.kind[i], 0, 0, 0) end
  B1.render(w1, 1)
  eq(said(c1, B1), "elite:Murkdeep|elite:Old Murk-Eye", "nine of one kind and another")
  -- The kept name is the latest enemy's: the first ones gone, it still shows.
  local B2, c2 = annBoard()
  local w2 = handWorld({ ELITE, ELITE })
  B2.onEvent("spawn", w2.ent.id[2], ELITE, 0, 0, 0)
  B2.onEvent("spawn", w2.ent.id[3], ELITE, 0, 0, 0)
  w2.ent.alive[2] = false
  B2.render(w2, 1)
  eq(said(c2, B2), "elite:Murkdeep", "one of the two still stands")
  -- Three wave events before one render: the latest only.
  local B3, c3 = annBoard()
  local w3 = handWorld({})
  w3.wave = 3
  for n = 1, 3 do B3.onEvent("wave", n, 1, 0, 0, 0) end
  B3.render(w3, 1)
  eq(said(c3, B3), "wave:Wave 3", "the world's wave")
end)

test("announce: more lines than rows at once show end bosses first and the wave last, and a full list keeps an end boss", function()
  -- The wave and three framed enemies on one tick: the wave line, which
  -- the title also reads, is the one left out.
  local Board, c = annBoard()
  local w = handWorld({ ELITE, 61, BOSS })
  w.wave = 5
  Board.onEvent("wave", 5, 1, 0, 0, 0)
  for i = 2, 4 do Board.onEvent("spawn", w.ent.id[i], w.ent.kind[i], 0, 0, 0) end
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep|elite:Old Murk-Eye|boss:Ramstein the Gorger", "the three bosses, in spawn order")
  -- Four lesser bosses and an end boss: the end boss and the first two.
  local B2, c2 = annBoard()
  local w2 = handWorld({ ELITE, 61, 62, 63, BOSS })
  w2.wave = 1
  for i = 2, 6 do B2.onEvent("spawn", w2.ent.id[i], w2.ent.kind[i], 0, 0, 0) end
  B2.onEvent("wave", 1, 1, 0, 0, 0)
  B2.render(w2, 1)
  local L = locale()
  eq(said(c2, B2), "elite:" .. L.ENEMY_60 .. "|elite:" .. L.ENEMY_61 .. "|boss:Ramstein the Gorger", "the end boss and the first two")
  -- A full list of kept events (eight names) still takes an end boss, in
  -- place of the latest lesser boss.
  local visual, names = {}, {}
  for k, v in pairs(ns.Content.visual) do visual[k] = v end
  for k, v in pairs(L) do names[k] = v end
  local kinds = {}
  for k = 1, 10 do
    kinds[k] = 200 + k
    visual[200 + k] = { r = 200, g = 200, b = 200, frame = "elite" }
    names["ENEMY_" .. (200 + k)] = "Elite " .. k
  end
  kinds[11] = BOSS
  local B3, c3 = annBoard({ content = { visual = visual }, L = names })
  local w3 = handWorld(kinds)
  for i = 2, 12 do w3.ent.team[i] = World.TEAM_ENEMY end
  for i = 2, 12 do B3.onEvent("spawn", w3.ent.id[i], w3.ent.kind[i], 0, 0, 0) end
  B3.render(w3, 1)
  eq(said(c3, B3), "elite:Elite 1|elite:Elite 2|boss:Ramstein the Gorger", "ten lesser bosses then an end boss")
end)

test("announce: a line never takes a row another line took at the same render", function()
  -- Two end bosses show; at 1.5 s the wave and two lesser bosses arrive
  -- together: the wave takes the free row, the lesser bosses the end
  -- bosses' rows, though the wave's ends sooner.
  local Board, c = annBoard()
  local w = handWorld({ BOSS, 66, ELITE, 61 })
  w.wave = 2
  local id = w.ent.id
  Board.onEvent("spawn", id[2], BOSS, 0, 0, 0)
  Board.onEvent("spawn", id[3], 66, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "boss:Ramstein the Gorger|boss:Aku'mai", "two end bosses")
  Board.setTime(1.5)
  Board.onEvent("wave", 2, 1, 0, 0, 0)
  Board.onEvent("spawn", id[4], ELITE, 0, 0, 0)
  Board.onEvent("spawn", id[5], 61, 0, 0, 0)
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep|elite:Old Murk-Eye|wave:Wave 2", "all three new lines read")
  Board.setTime(3.4)
  Board.render(w, 1)
  eq(said(c, Board), "elite:Murkdeep|elite:Old Murk-Eye|wave:Wave 2", "each for its time")
end)

test("announce: a line costs its calls once, then nothing until its fade, one SetAlpha a frame while it fades", function()
  local Board, c = annBoard()
  local w = handWorld({ ELITE })
  Board.render(w, 1)
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. ": a steady frame before any line") end
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetText, 1, "one text")
  eq(c.calls.Show, 1, "one show")
  eq(c.calls.SetAlpha, 1, "one alpha")
  c.resetCalls()
  Board.setTime(2)
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. ": a steady frame while it shows") end
  for i = 1, 3 do
    Board.setTime(2.8 + i * 0.1)
    c.resetCalls()
    Board.render(w, 1)
    eq(c.calls.SetAlpha, 1, i .. ": one SetAlpha while it fades")
    local total = 0
    for _, k in pairs(c.calls) do total = total + k end
    eq(total, 1, i .. ": nothing else")
  end
  Board.setTime(4)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.Hide, 1, "one hide at its end")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. ": a steady frame after it") end
  -- The same enemy again while its line shows: the line is renewed, no
  -- text set, opaque again from its fade.
  Board.setTime(10)
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.render(w, 1)
  Board.setTime(12)
  Board.render(w, 1)
  check(lines(c, Board)[1].alpha < 1, "fading")
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetText, 0, "the same text: none set")
  eq(lines(c, Board)[1].alpha, 1, "opaque again")
  eq(said(c, Board), "elite:Murkdeep", "one line")
  Board.setTime(12 + 2.5 - 0.01)
  Board.render(w, 1)
  eq(#lines(c, Board), 1, "renewed for its whole time")
  Board.setTime(12 + 2.5)
  Board.render(w, 1)
  eq(#lines(c, Board), 0, "then gone")
  local created = c.created.fonts + c.created.frames + c.created.textures
  for k = 1, 20 do
    Board.setTime(20 + k)
    Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
    Board.render(w, 1)
  end
  eq(c.created.fonts + c.created.frames + c.created.textures, created, "nothing created for later lines")
end)

---------------------------------------------------------------------------
-- Bursts.

-- The sapper's look: its death disc's width in arena units and floor.
local function sapperDeath()
  local v = ns.Content.visual[SAPPER]
  return 2 * v.size * 1.25, v.px * 1.25
end

test("announce: an explosion is a scarlet blast growing from the death disc's size over a pale core, apart from a death", function()
  for _, side in ipairs({ REF, 2 * REF }) do
    local Board, c = annBoard(nil, side)
    local w = handWorld({ SAPPER })
    Board.render(w, 1)
    local x, y = 30 * UNIT, -12 * UNIT
    Board.onEvent("explode", w.ent.id[2], SAPPER, x, y)
    Board.onEvent("death", w.ent.id[2], SAPPER, x, y, 0)
    w.ent.alive[2] = false
    Board.render(w, 1)
    local scale, grow = side / (2 * World.ARENA_HALF), side / REF
    local units, floorPx = sapperDeath()
    local from = math.max(units * UNIT * scale, floorPx * grow)
    local blast, core, death = onLayer(c, Board, BLAST), onLayer(c, Board, CORE), onLayer(c, Board, DEATH)
    eq(#blast, 1, side .. ": a blast")
    eq(#core, 1, side .. ": a core")
    eq(#death, 1, side .. ": the death disc")
    blast, core, death = blast[1], core[1], death[1]
    for _, e in ipairs({ blast, core }) do
      check(e.disc, side .. ": round")
      near(e.x, x * scale, side .. ": at the sapper's x")
      near(e.y, y * scale, side .. ": at the sapper's y")
    end
    eq(blast.rgb, "255,30,30", side .. ": the blast scarlet")
    eq(core.rgb, "255,225,140", side .. ": the core pale gold")
    near(blast.w, from, side .. ": the blast starts at the death disc's width")
    near(death.w, from, side .. ": the death disc's width")
    near(core.w, from, side .. ": the core as wide")
    near(blast.alpha, 0.85, side .. ": the blast's alpha")
    near(core.alpha, 1, side .. ": the core opaque")
    -- Over the death disc and the entities.
    check(blast.tex.sublevel > death.tex.sublevel and core.tex.sublevel > blast.tex.sublevel, side .. ": over the death")
    check(dist(rgbOf(blast.rgb), rgbOf(death.rgb)) >= 40 or blast.w ~= death.w, side .. ": apart in colour")
    -- Halfway: grown, half faded; the core and the death gone.
    Board.setTime(1.25)
    Board.render(w, 1)
    blast = onLayer(c, Board, BLAST)[1]
    near(blast.w, from * (1 + 1.5 * 0.5), side .. ": halfway, 1.75 times its start")
    near(blast.alpha, 0.85 * 0.5, side .. ": halfway, half faded")
    eq(#onLayer(c, Board, CORE), 0, side .. ": the core gone after 0.2 s")
    near(onLayer(c, Board, DEATH)[1].w, from, side .. ": the death disc keeps its width")
    Board.setTime(1.3)
    Board.render(w, 1)
    eq(#onLayer(c, Board, DEATH), 0, side .. ": the death gone after 0.3 s")
    eq(#onLayer(c, Board, BLAST), 1, side .. ": the blast outlasts it")
    Board.setTime(1.49)
    Board.render(w, 1)
    near(onLayer(c, Board, BLAST)[1].w, from * (1 + 1.5 * 0.98), side .. ": near its end, near 2.5 times", 1e-3)
    Board.setTime(1.5)
    Board.render(w, 1)
    eq(#effects(c, Board), 0, side .. ": gone after 0.5 s")
  end
end)

test("announce: an explosion reads apart from an area flash and from a plain death", function()
  local Board, c = annBoard({ content = { visual = ns.Content.visual, areaVisual = { [9001] = { r = 255, g = 30, b = 30 } } } })
  local w = handWorld({ SAPPER, 50 })
  Board.render(w, 1)
  local units = sapperDeath()
  Board.onEvent("area", 1, 9001, 0, 0, units * UNIT / 2)
  Board.onEvent("death", w.ent.id[3], 50, 2560, 0, 0)
  Board.render(w, 1)
  local area, death = onLayer(c, Board, AREA), onLayer(c, Board, DEATH)
  eq(#area, 1, "the area flash")
  eq(#death, 1, "the death")
  eq(#onLayer(c, Board, BLAST) + #onLayer(c, Board, CORE), 0, "neither makes a burst")
  local aw, dw = area[1].w, death[1].w
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(onLayer(c, Board, AREA)[1].w, aw, "the area does not grow")
  eq(onLayer(c, Board, DEATH)[1].w, dw, "the death does not grow")
  check(onLayer(c, Board, AREA)[1].alpha < 0.35, "the area see-through")
  -- An explosion: over the entities, opaque, growing.
  Board.onEvent("explode", w.ent.id[2], SAPPER, 0, 0)
  Board.render(w, 1)
  local blast = onLayer(c, Board, BLAST)[1]
  eq(blast.tex.layer, "ARTWORK", "the blast over the entities, the area under them")
  check(blast.alpha > 2 * 0.35, "the blast far more opaque than an area")
  Board.setTime(1.4)
  Board.render(w, 1)
  check(onLayer(c, Board, BLAST)[1].w > blast.w, "the blast grows")
  -- A fuse enemy drawn as a square explodes from the square's width.
  local B2, c2 = annBoard()
  local w2 = handWorld({ 41 })
  B2.render(w2, 1)
  B2.onEvent("explode", w2.ent.id[2], 41, 0, 0)
  B2.render(w2, 1)
  near(onLayer(c2, B2, BLAST)[1].w, 4 * UNIT * REF / (2 * World.ARENA_HALF), "a square's: 4 units")
end)

test("announce: a split is a disc in its adds' colour growing under them at the split's place; a split of 0 shows nothing", function()
  for _, side in ipairs({ REF, 3 * REF }) do
    local Board, c = annBoard(nil, side)
    local w = handWorld({ SPLITTER, RAT })
    Board.render(w, 1)
    local x, y = -40 * UNIT, 25 * UNIT
    Board.onEvent("split", w.ent.id[2], 0, x, y, RAT)
    Board.render(w, 1)
    eq(#effects(c, Board), 0, side .. ": a split of 0, nothing")
    Board.onEvent("split", w.ent.id[2], 3, x, y, RAT)
    Board.render(w, 1)
    local scale, grow = side / (2 * World.ARENA_HALF), side / REF
    local s = onLayer(c, Board, SPLIT)
    eq(#s, 1, side .. ": one split disc")
    s = s[1]
    check(s.disc, side .. ": round")
    local rat = ns.Content.visual[RAT]
    eq(s.rgb, ("%.0f,%.0f,%.0f"):format(rat.r, rat.g, rat.b), side .. ": the adds' colour")
    near(s.x, x * scale, side .. ": at x")
    near(s.y, y * scale, side .. ": at y")
    near(s.alpha, 0.6, side .. ": see-through")
    local from, to = math.max(6 * UNIT * scale, 12 * grow), math.max(20 * UNIT * scale, 40 * grow)
    near(s.w, from, side .. ": its start")
    local rat2 = nil
    for _, r in ipairs(c.regions) do
      if r.kkId == w.ent.id[3] then rat2 = r end
    end
    check(s.tex.layer == "BORDER" and rat2.layer == "ARTWORK", side .. ": under the adds")
    eq(s.tex.sublevel, 1, side .. ": over the area flashes and ground looks")
    Board.setTime(1.2)
    Board.render(w, 1)
    s = onLayer(c, Board, SPLIT)[1]
    near(s.w, from + (to - from) * 0.5, side .. ": halfway")
    near(s.alpha, 0.3, side .. ": half faded")
    Board.setTime(1.4)
    Board.render(w, 1)
    eq(#effects(c, Board), 0, side .. ": gone after 0.4 s")
  end
  -- The adds' colour follows their kind; an unknown kind is grey.
  local Board, c = annBoard()
  local w = handWorld({})
  Board.onEvent("split", 5, 2, 0, 0, 58)
  Board.onEvent("split", 6, 2, 0, 0, 12345)
  Board.render(w, 1)
  local got = {}
  for _, e in ipairs(onLayer(c, Board, SPLIT)) do got[#got + 1] = e.rgb end
  table.sort(got)
  eq(table.concat(got, " "), "170,170,170 255,80,170", "a caster's pink and the default grey")
end)

test("announce: a full burst pool takes the oldest burst's textures, creates none after warm-up and raises nothing", function()
  local Board, c = annBoard()
  local w = handWorld({})
  Board.render(w, 1)
  local created
  for k = 1, 7 do
    if k == 7 then created = c.created.textures end
    Board.onEvent("explode", k, SAPPER, k * 2560, 0)
  end
  Board.render(w, 1)
  eq(#effects(c, Board), 12, "twelve bursts: the pool")
  eq(c.created.textures, created, "the seventh created nothing")
  local xs = {}
  for _, e in ipairs(effects(c, Board)) do xs[("%.0f"):format(e.x)] = true end
  local scale = REF / (2 * World.ARENA_HALF)
  check(not xs[("%.0f"):format(2560 * scale)], "the first explosion's gone")
  check(xs[("%.0f"):format(7 * 2560 * scale)], "the seventh's shown")
  for k = 1, 40 do
    Board.onEvent(k % 2 == 0 and "explode" or "split", k, k % 2 == 0 and SAPPER or 3, 0, 0, RAT)
  end
  Board.render(w, 1)
  eq(c.created.textures, created, "forty more create nothing")
  check(#effects(c, Board) <= 12, "never more than the pool")
end)

test("announce: splits never take an explosion's textures; an explosion takes the oldest split's", function()
  -- A sapper bursts, then a pack of eleven splitters dies on the same tick.
  local Board, c = annBoard()
  local w = handWorld({})
  Board.render(w, 1)
  local x = 10 * UNIT
  Board.onEvent("explode", 1, SAPPER, x, 0)
  for k = 1, 11 do Board.onEvent("split", 100 + k, 3, -x, 0, RAT) end
  Board.render(w, 1)
  eq(#onLayer(c, Board, BLAST), 1, "the blast stays")
  eq(#onLayer(c, Board, CORE), 1, "and its core")
  eq(#onLayer(c, Board, SPLIT), 10, "the splits fill the rest of the pool")
  local scale = REF / (2 * World.ARENA_HALF)
  near(onLayer(c, Board, BLAST)[1].x, x * scale, "the blast at the sapper")
  -- The core over (0.2 s), a new split takes its texture, not a live split's.
  Board.setTime(1.25)
  Board.render(w, 1)
  eq(#onLayer(c, Board, CORE), 0, "the core over")
  Board.onEvent("split", 200, 3, -x, 0, RAT)
  Board.render(w, 1)
  eq(#onLayer(c, Board, BLAST) .. " " .. #onLayer(c, Board, SPLIT), "1 11", "the blast and eleven splits")
  Board.setTime(1.6)
  Board.render(w, 1)
  -- Sixty explosions, then thirty splits: the latest six explosions.
  local created = c.created.textures
  for k = 1, 60 do Board.onEvent("explode", 1000 + k, SAPPER, k * UNIT, 0) end
  for k = 1, 30 do Board.onEvent("split", 2000 + k, 3, 0, 0, RAT) end
  Board.render(w, 1)
  eq(#onLayer(c, Board, BLAST) .. " " .. #onLayer(c, Board, CORE) .. " " .. #onLayer(c, Board, SPLIT), "6 6 0",
    "six blasts and their cores, no split")
  local xs = {}
  for _, e in ipairs(onLayer(c, Board, BLAST)) do xs[#xs + 1] = ("%.2f"):format(e.x / (UNIT * scale)) end
  table.sort(xs)
  eq(table.concat(xs, " "), "55.00 56.00 57.00 58.00 59.00 60.00", "the latest six")
  eq(c.created.textures, created, "nothing created")
  -- A full pool of splits: an explosion takes the two oldest.
  local B2, c2 = annBoard()
  B2.render(w, 1)
  for k = 1, 12 do B2.onEvent("split", k, 3, k * UNIT, 0, RAT) end
  B2.onEvent("explode", 99, SAPPER, 0, 0)
  B2.render(w, 1)
  eq(#onLayer(c2, B2, BLAST) .. " " .. #onLayer(c2, B2, CORE) .. " " .. #onLayer(c2, B2, SPLIT), "1 1 10",
    "the explosion and ten splits")
  local sx = {}
  for _, e in ipairs(onLayer(c2, B2, SPLIT)) do sx[("%.0f"):format(e.x / (UNIT * scale))] = true end
  check(not sx["1"] and not sx["2"] and sx["3"] and sx["12"], "the two oldest splits gone")
  -- A burst over takes its texture back before any live one.
  B2.setTime(1.45)
  B2.render(w, 1)
  eq(#onLayer(c2, B2, SPLIT), 0, "the splits over")
  B2.onEvent("split", 50, 3, 0, 0, RAT)
  B2.render(w, 1)
  eq(#onLayer(c2, B2, BLAST) .. " " .. #onLayer(c2, B2, SPLIT), "1 1", "a new split beside the live blast")
end)

test("announce: a live burst follows the board when it is resized", function()
  local Board, c = annBoard()
  local w = handWorld({})
  Board.render(w, 1)
  local x, y = 30 * UNIT, -12 * UNIT
  Board.onEvent("explode", 1, SAPPER, x, y)
  Board.onEvent("split", 2, 3, -x, y, RAT)
  Board.render(w, 1)
  for k, side in ipairs({ REF / 2, 2 * REF }) do
    Board.frame:SetSize(side, side)
    Board.setTime(1 + 0.1 * k)
    Board.render(w, 1)
    local scale = side / (2 * World.ARENA_HALF)
    local blast, split = onLayer(c, Board, BLAST)[1], onLayer(c, Board, SPLIT)[1]
    near(blast.x, x * scale, side .. ": the blast's x")
    near(blast.y, y * scale, side .. ": the blast's y")
    near(split.x, -x * scale, side .. ": the split's x")
    near(split.y, y * scale, side .. ": the split's y")
  end
end)

test("announce: a burst sets its size and alpha a frame while it lives, its anchor once, and nothing once gone", function()
  local Board, c = annBoard()
  local w = handWorld({})
  Board.render(w, 1)
  Board.onEvent("explode", 1, SAPPER, 2560, 0)
  Board.onEvent("split", 2, 3, -2560, 0, RAT)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPoint, 3, "one anchor per burst")
  eq(c.calls.Show, 0, "new textures show as created")
  -- Nine splits fill the rest of the pool; once all are over, the next
  -- bursts take the first three textures again, hidden since.
  Board.setTime(1.6)
  Board.render(w, 1)
  eq(#effects(c, Board), 0, "the first bursts gone")
  for k = 1, 9 do Board.onEvent("split", k, 1, 0, 0, RAT) end
  Board.render(w, 1)
  Board.setTime(2.1)
  Board.render(w, 1)
  eq(#effects(c, Board), 0, "the splits gone")
  Board.onEvent("explode", 1, SAPPER, 2560, 0)
  Board.onEvent("split", 2, 3, -2560, 0, RAT)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPoint, 3, "one anchor per burst again")
  eq(c.calls.Show, 3, "one show per reused texture")
  Board.setTime(2.2)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPoint, 0, "no anchor once placed")
  eq(c.calls.SetSize, 2, "the blast and the split grow, the core does not")
  eq(c.calls.SetAlpha, 3, "every live burst fades")
  eq(c.calls.SetVertexColor + c.calls.SetColorTexture + c.calls.SetTexture + c.calls.Show, 0, "nothing else")
  Board.setTime(3)
  Board.render(w, 1)
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. ": a steady frame once they are gone") end
end)

---------------------------------------------------------------------------
-- Reset, restore and replay.

test("announce: a board reset clears every line and burst, and the next world starts with none", function()
  local Board, c = annBoard()
  local w = handWorld({ ELITE, BOSS })
  w.wave = 1
  Board.onEvent("wave", 1, 1, 0, 0, 0)
  Board.onEvent("spawn", w.ent.id[2], ELITE, 0, 0, 0)
  Board.render(w, 1)
  Board.onEvent("spawn", w.ent.id[3], BOSS, 0, 0, 0)
  Board.onEvent("explode", 9, SAPPER, 0, 0)
  Board.onEvent("split", 9, 2, 0, 0, RAT)
  Board.render(w, 1)
  check(#effects(c, Board) > 0 and #lines(c, Board) == 3, "bursts and lines shown")
  Board.reset()
  eq(#effects(c, Board) + #lines(c, Board), 0, "hidden by the reset itself")
  Board.render(w, 1)
  eq(said(c, Board), "", "no line, none pending")
  eq(#effects(c, Board), 0, "no burst")
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and c.under(r, Board.frame) then check(not r:IsShown(), "every line hidden") end
  end
end)

test("announce: a restored run shows no line of its past, and announces what comes after", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "AN_RUN" })
  local Board, c = annBoard()
  local t = 1
  while w.wave < 2 do
    t = t + STEP
    frame(Board, w, t)
  end
  eq(said(c, Board), "wave:Wave 2|elite:Murkdeep|boss:Ramstein the Gorger", "the live run's lines")
  local copy = assert(Sim.restore(Sim.snapshot(w)))
  for _, B in ipairs({ "fresh", "reset" }) do
    local R, rc
    if B == "fresh" then
      R, rc = annBoard()
    else
      R, rc = Board, c
      R.reset()
    end
    local r = assert(Sim.restore(Sim.snapshot(w)))
    R.setTime(t)
    R.render(r, 1)
    eq(said(rc, R), "", B .. ": nothing from the past")
    local tt, third = t, false
    while r.tick < 460 do
      tt = tt + STEP
      local before = r.wave
      frame(R, r, tt)
      local s = said(rc, R)
      check(not s:find("Murkdeep", 1, true) and not s:find("Ramstein", 1, true), B .. ": the standing bosses not named")
      if r.wave ~= before then
        eq(s, "wave:Wave 3", B .. ": the next wave announced")
        third = true
      end
    end
    check(third, B .. ": the third wave came")
  end
  check(copy.wave == 2, "the copy on wave 2")
end, nil, 1)

test("announce: in the addon, a world handed to the driver with its past pending shows none of it", function()
  local c = T.client()
  local ans = c.start()
  ans.Content.sets.AN_RUN = fixture()
  c.slash("/kk")
  local w = ans.Sim.newRun({ seed = 7, keystone = 1, class = "AN_RUN" })
  -- Replayed headless up to wave 2, its events left in its buffer.
  while w.wave < 2 do ans.Sim.step(w) end
  check(w.events.n > 0, "events pending")
  ans.Window.mainMenu = false
  ans.Driver.setWorld(w)
  ans.Driver.unpause("user")
  check(not ans.Driver.isPaused(), "running")
  local board = ans.Board.frame
  for _ = 1, 5 do
    c.frame(STEP)
    eq(said(c, ans.Board), "", "no line from the past")
  end
  local shown = false
  while w.tick < 460 and not shown do
    c.frame(STEP)
    shown = said(c, ans.Board) == "wave:Wave 3"
  end
  check(shown, "the third wave announced as it starts")
  -- Over the canvas and the tower's model, under the pause menu's overlay
  -- (board + 10), every rank's line.
  local level = board:GetFrameLevel()
  local ranks, lowest = 0, math.huge
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.kkRank and c.under(r, board) then
      ranks = ranks + 1
      local l = r.parent:GetFrameLevel()
      check(l > level + 2 and l < level + 10, ("a %s line's level %.0f, board %.0f"):format(r.kkRank, l, level))
      lowest = math.min(lowest, l)
    end
  end
  eq(ranks, 9, "three ranks in three rows")
  -- The ability rows (the canvas's frames holding a small font) draw over
  -- the canvas and under the band's lines.
  local canvas, rows = board.children[2], 0
  check(canvas and canvas.kind == "Frame" and canvas:GetFrameLevel() == level + 3, "the canvas")
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.font == "GameFontHighlightSmall" and r.parent.parent == canvas then
      rows = rows + 1
      local l = r.parent:GetFrameLevel()
      check(l > level + 3 and l < lowest, ("an ability row's level %.0f, the band's %.0f"):format(l, lowest))
    end
  end
  eq(rows, 4, "four ability rows")
  -- The title and the line read the same wave text.
  local title
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.font == "GameFontNormal" and r:IsVisible() and r.text
      and tostring(r.text):find("Wave", 1, true) then title = r.text end
  end
  eq(title, "+1   Wave 3/3", "the title")
  check(board:IsVisible(), "the board shown")
end, nil, 1)

test("announce: before its first wave, as during the starter draft, the title reads wave 1", function()
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  local w = ans.Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR" })
  eq(w.wave, 0, "no wave started")
  eq(w.draft.open, 1, "the starter draft open")
  ans.Window.mainMenu = false
  ans.Driver.setWorld(w)
  ans.Window.updateHud()
  c.frame(STEP)
  local title
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.font == "GameFontNormal" and r:IsVisible() and r.text
      and tostring(r.text):find("Wave", 1, true) then title = r.text end
  end
  eq(title, ("+1   Wave 1/%.0f"):format(w.spec.waveN), "the title")
  eq(said(c, ans.Board), "", "no line")
end, nil, 1)

---------------------------------------------------------------------------
-- Legacy content.

-- The widget calls of each frame of a run of class on a board, with
-- Announce or without; and the board's created regions.
local function runCalls(class, withAnnounce, ticks)
  local Board, c = annBoard({ noAnnounce = not withAnnounce, modules = { "Bars", "Labels", "Bolts" } })
  local w = Sim.newRun({ seed = 11, keystone = 1, class = class })
  local out, t = {}, 1
  for k = 1, ticks do
    -- A draft takes its first offer.
    if w.draft.open == 1 then check(Sim.Draft.pick(w, 1), class .. ": a draft taken") end
    t = t + STEP
    c.resetCalls()
    frame(Board, w, t)
    local counts = {}
    for _, m in ipairs({ "SetPoint", "SetSize", "SetWidth", "SetAlpha", "SetColorTexture", "SetVertexColor",
      "SetTexture", "SetText", "Show", "Hide", "SetAtlas", "SetPortraitTextureFromCreatureDisplayID" }) do
      counts[#counts + 1] = c.calls[m]
    end
    out[k] = table.concat(counts, ",")
  end
  return out
end

test("announce: legacy content makes exactly the widget calls it made without the announcements", function()
  -- The fixture and the first class on the shared roster, whose waves
  -- have no alternatives.
  local classes = { "TEST" }
  for _, class in ipairs(ns.Content.classes) do
    local set = ns.Content.sets[class]
    if set and set.waves == ns.Content.shared.waves then
      classes[2] = class
      break
    end
  end
  for _, class in ipairs(classes) do
    local without, with = runCalls(class, false, 400), runCalls(class, true, 400)
    local same, busy = true, 0
    for k = 1, #without do
      if without[k] ~= with[k] then
        same = false
        check(false, ("%s frame %.0f: %s without, %s with"):format(class, k, without[k], with[k]))
        break
      end
      if without[k] ~= "0,0,0,0,0,0,0,0,0,0,0,0" then busy = busy + 1 end
    end
    check(same and busy > 50, class .. ": the same calls on every frame, many of them busy")
  end
end, nil, 1)
