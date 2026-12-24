-- The board's per-frame widget calls at 500 entities with every module the
-- TOC loads: a steady frame makes none, and a busy one (every entity
-- moved, a full pool of bolts in flight, four ability rows fading) stays
-- within the sum of what each module may spend.

local T = ...
local Sim, D = T.Sim, T.D
local test, eq, check = T.test, T.eq, T.check

local ENTITIES = 500
local ELITES = 16
local BOLTS = 48
local ROWS = 4
local UNIT = 256

-- What each module may call on a busy frame, by name: Board one SetPoint
-- per moved entity, a square or a token (whose portrait and frame are
-- anchored to its ring); Bars a SetPoint for each moved bar's back and fill;
-- Bolts a SetPoint and a SetAlpha per live bolt; Labels a SetAlpha per
-- fading row; Tower one SetAlpha for the ring; the model none.
local ALLOWED = {
  Board = ENTITIES,
  Bars = 2 * ELITES,
  Bolts = 2 * BOLTS,
  Labels = ROWS,
  Tower = 1,
  Skin = 0,
}

-- The addon logged in on the mock, its window open, and a run at keystone
-- level keystone (1 by default) on the board's first wave, grown to 500
-- entities by copying an enemy: 16 of them elites. Returns the client, ns
-- and the world. build is what GetBuildInfo reports, in a list (the mock's
-- own by default), and class the run's (the Warrior by default).
local function busyBoard(keystone, build, class)
  local c = T.client()
  if build then c.env.GetBuildInfo = function() return unpack(build) end end
  local ns = c.start()
  c.slash("/kk")
  local Board = ns.Board
  local w = Sim.newRun({ seed = 3, keystone = keystone or 1, class = class or "WARRIOR" })
  for k = 1, w.spec.cardN do
    local card = w.spec.cards[k]
    if card.starter == 1 and card.hidden == 0 then
      T.own(w, card.id)
      break
    end
  end
  local foe
  for _ = 1, 2000 do
    Board.capture(w)
    Sim.step(w)
    Sim.drainEvents(w, Board.onEvent)
    for i = 1, w.ent.count do
      if w.ent.alive[i] and w.ent.team[i] == Sim.World.TEAM_ENEMY then foe = i end
    end
    if foe then break end
  end
  check(foe, "an enemy on the board")
  local ent = w.ent
  local nextId = 0
  for i = 1, ent.count do
    if ent.id[i] > nextId then nextId = ent.id[i] end
  end
  local n = ent.count
  for i = n + 1, ENTITIES do
    for _, col in pairs(ent) do
      if type(col) == "table" and col[foe] ~= nil then col[i] = col[foe] end
    end
    nextId = nextId + 1
    ent.id[i] = nextId
    ent.x[i] = ((i % 25) - 12) * 6 * UNIT
    ent.y[i] = (math.floor(i / 25) - 10) * 6 * UNIT
    ent.flags[i] = i - n <= ELITES and D.FLAG_ELITE or 0
  end
  ent.count = ENTITIES
  return c, ns, w
end

-- The budget's checks on the busy board of busyBoard().
local function holdsBudget(c, ns, w)
  local Board = ns.Board
  local ent, tower = w.ent, w.towerSlot
  local towerId = ent.id[tower]
  local t = 10
  local function render()
    Board.setTime(t)
    Board.render(w, 1)
  end
  -- Past the model's load timeout, so the model or the square is settled.
  for _ = 1, 3 do
    c.time = c.time + 2.5
    Board.capture(w)
    render()
  end
  -- The tower's square leaves the board while its model shows.
  local square = ns.Skin.shown() and 1 or 0
  eq(c.drawn(Board.frame) >= ENTITIES - 1 - square, true, "the entities drawn")

  local models = c.modelCalls or 0
  c.resetCalls()
  render()
  local total = 0
  for name, k in pairs(c.calls) do
    eq(k, 0, name .. " calls on a steady frame")
    total = total + k
  end
  eq(c.modelCalls or 0, models, "model calls on a steady frame")

  -- Four named abilities fired, then a full pool of bolts in flight in the
  -- rows' last 0.3 s, and every entity moved one unit.
  local Labels, named = ns.Labels, {}
  for a = 1, w.spec.abilityN do
    local id = w.spec.abilities[a].id
    if #named < ROWS and Labels.describe(w.spec, "WARRIOR", id) then named[#named + 1] = id end
  end
  eq(#named, ROWS, "four named Warrior abilities")
  for _, id in ipairs(named) do Board.onEvent("shot", towerId, 0, nil, nil, id) end
  render()
  t = t + 0.75
  -- The base attack's shots make bolts and no row.
  local base = w.spec.abilities[w.spec.tower.abilities[1]].id
  for k = 1, BOLTS do
    local i = tower % ENTITIES + k
    Board.onEvent("shot", towerId, ent.id[i], ent.x[tower], ent.y[tower], base)
    Board.onEvent("hit", 0, ent.id[i], ent.x[i], ent.y[i], 1)
  end
  render()
  eq(ns.Bolts.live(), BOLTS, "a full pool of bolts")
  t = t + 0.02
  Board.capture(w)
  for i = 1, ENTITIES do
    if i ~= tower then ent.x[i] = ent.x[i] + UNIT end
  end
  c.resetCalls()
  render()
  local allowed = 0
  for _, k in pairs(ALLOWED) do allowed = allowed + k end
  total = 0
  for _, k in pairs(c.calls) do total = total + k end
  eq(c.calls.SetAlpha, BOLTS + ROWS, "a SetAlpha per live bolt and per fading row")
  check(total > 0, "the busy frame moves things")
  check(total <= allowed, ("widget calls on a busy frame: %.0f, at most %.0f"):format(total, allowed))
  eq(c.calls.SetColorTexture + c.calls.SetVertexColor + c.calls.SetTexture + c.calls.SetText, 0,
    "no recolour, texture or text on a busy frame")
  eq(c.modelCalls or 0, models, "no model call on a busy frame")
  eq(c.calls.SetAtlas + c.calls.SetPortraitTextureFromCreatureDisplayID, 0, "no atlas or portrait on a busy frame")
end

test("budget: 500 entities with every module, a steady frame makes no widget call and a busy one stays in budget", function()
  holdsBudget(busyBoard())
end, nil, 1)

-- A busy frame at +9: a run with every affix, its regular enemies spread
-- over Battle Shout's stack counts from none to the row's most (elites
-- take none, as the rule gives them none), and one enemy in four at Wild
-- Rage's low mark: the slots LOW_AT past a multiple of four, which are
-- odd, so none of them is at CROSS_FROM's stacks (even slots). The board
-- tints a body from three stacks on, and a body at the low mark red over
-- that (UI/Board.lua). The slots RAGE_AT past a multiple of four fall to
-- the low mark later.
local CROSS_FROM = 2
local LOW_AT, RAGE_AT = 1, 3
-- A token's state shows on its ring and on its portrait: a token crossing
-- into a tint repaints both.
local TOKEN_RECOLOURS = 2

test("budget: at +9 bolstered and low-mark bodies hold the budget, and a body crossing into the bolstered tint or the low mark repaints only its ring and portrait", function()
  local c, ns, w = busyBoard(9)
  local Board, ent, cache = ns.Board, w.ent, w.cache
  local ENEMY = Sim.World.TEAM_ENEMY
  check(cache.bolMax > CROSS_FROM and cache.rageBp > 0, "Battle Shout and Wild Rage at +9")
  -- The most health at Wild Rage's low mark.
  local function lowMark(i) return math.floor(ent.maxHp[i] * w.spec.lowHpBp / D.BP) end
  local stacked, low = 0, 0
  for i = 1, ent.count do
    if ent.team[i] == ENEMY then
      if not Sim.Int.hasBit(ent.flags[i], D.FLAG_ELITE) then
        ent.bolster[i] = i % (cache.bolMax + 1)
        if ent.bolster[i] > CROSS_FROM then stacked = stacked + 1 end
      end
      if i % 4 == LOW_AT then
        ent.hp[i] = lowMark(i)
        low = low + 1
      end
    end
  end
  check(stacked >= 200 and low >= 100, ("%d bodies bolstered, %d at the low mark"):format(stacked, low))
  c.resetCalls()
  Board.render(w, 1)
  local tokens = c.calls.SetPortraitTextureFromCreatureDisplayID
  check(tokens >= ENTITIES - 10, "the enemies drawn as tokens: " .. tokens)
  holdsBudget(c, ns, w)

  -- Once the hits' flashes, the bolts and the rows are over: busy frames,
  -- every entity moved one unit in each.
  local function busyFrame()
    Board.capture(w)
    for i = 1, ENTITIES do
      if i ~= w.towerSlot then ent.x[i] = ent.x[i] + UNIT end
    end
    c.resetCalls()
    Board.render(w, 1)
    local calls = {}
    for name, k in pairs(c.calls) do calls[name] = k end
    return calls
  end
  -- what bodies cross into a tint before the first of two busy frames:
  -- that frame repaints a ring and a portrait per body, the next none, and
  -- the crossing adds no other call.
  local function crossing(what, cross)
    local n = cross()
    check(n >= 50, ("%s: %d bodies crossing"):format(what, n))
    local crossed = busyFrame()
    local after = busyFrame()
    eq(after.SetColorTexture + after.SetVertexColor, 0, what .. ": no recolour on the frame after")
    check(after.SetPoint >= ENTITIES - 1, what .. ": that frame moved them: " .. after.SetPoint)
    eq(crossed.SetColorTexture + crossed.SetVertexColor, n * TOKEN_RECOLOURS,
      what .. ": a ring and a portrait repainted per body crossing")
    -- SetPoint is left to the total: two busy frames of the same move, with
    -- no crossing, already differ by a call or two (510 to 512 measured).
    local total, allowed = 0, n * TOKEN_RECOLOURS
    for name, k in pairs(crossed) do
      if name ~= "SetColorTexture" and name ~= "SetVertexColor" and name ~= "SetPoint" then
        eq(k, after[name], ("%s: %s calls, the crossing adds none"):format(what, name))
      end
      total = total + k
    end
    for _, k in pairs(ALLOWED) do allowed = allowed + k end
    check(total <= allowed, ("%s: widget calls with bodies crossing: %.0f, at most %.0f"):format(what, total, allowed))
  end
  Board.setTime(20)
  Board.render(w, 1)
  -- Each body at two stacks gains a third.
  crossing("Battle Shout", function()
    local n = 0
    for i = 1, ent.count do
      if ent.team[i] == ENEMY and ent.bolster[i] == CROSS_FROM then
        ent.bolster[i] = CROSS_FROM + 1
        n = n + 1
      end
    end
    return n
  end)
  -- Regular bodies, tinted bolstered or untinted, fall to the low mark. An
  -- elite's fall would also move its health bar's fill, a cost of the bars
  -- that a fall without the tint makes too.
  crossing("Wild Rage", function()
    local n = 0
    for i = 1, ent.count do
      if ent.team[i] == ENEMY and i % 4 == RAGE_AT and not Sim.Int.hasBit(ent.flags[i], D.FLAG_ELITE) then
        ent.hp[i] = lowMark(i)
        n = n + 1
      end
    end
    return n
  end)
end, nil, 1)

-- The bursts and the announcement rows: what a busy frame may spend on
-- them on top of ALLOWED, a SetSize and a SetAlpha per live burst (its
-- anchor is set once) and a SetAlpha per fading row.
local BURSTS = 12
local LINES = 3
local BURST_ALLOWED = 2 * BURSTS + LINES

test("budget: a full pool of bursts and three fading announcement lines stay within their allowance, then cost nothing", function()
  local c, ns, w = busyBoard()
  local Board, ent = ns.Board, w.ent
  local t = 10
  local function render()
    Board.setTime(t)
    Board.render(w, 1)
  end
  for _ = 1, 3 do
    c.time = c.time + 2.5
    Board.capture(w)
    render()
  end
  c.resetCalls()
  render()
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  -- Three lines: the wave and two framed enemies standing on the board.
  ent.kind[2], ent.kind[3] = 60, 65
  ent.team[2], ent.team[3] = Sim.World.TEAM_ENEMY, Sim.World.TEAM_ENEMY
  w.wave = 1
  Board.onEvent("wave", 1, 1, 0, 0, 0)
  Board.onEvent("spawn", ent.id[2], 60, ent.x[2], ent.y[2], 0)
  Board.onEvent("spawn", ent.id[3], 65, ent.x[3], ent.y[3], 0)
  render()
  eq(#ns.Announce.rows(), LINES, "three rows")
  for k = 1, LINES do check(ns.Announce.rows()[k], k .. ": a line shows") end
  -- In the wave's and the lesser boss's fade, six explosions (two bursts
  -- each, a full pool) fresh, and everything moved.
  t = t + 1.8
  Board.setTime(t)
  for k = 1, BURSTS / 2 do Board.onEvent("explode", 9000 + k, 56, k * UNIT * 10, 0) end
  render()
  t = t + 0.05
  Board.capture(w)
  for i = 1, ENTITIES do
    if i ~= w.towerSlot then ent.x[i] = ent.x[i] + UNIT end
  end
  c.resetCalls()
  render()
  local fading = 0
  for _, row in ipairs(ns.Announce.rows()) do
    if row and row.alpha < 1 then fading = fading + 1 end
  end
  eq(fading, 2, "two lines fading")
  eq(c.calls.SetSize, BURSTS / 2, "the six blasts grow")
  eq(c.calls.SetAlpha - fading, BURSTS, "every burst fades")
  local total = 0
  for _, k in pairs(c.calls) do total = total + k end
  local allowed = BURST_ALLOWED
  for _, k in pairs(ALLOWED) do allowed = allowed + k end
  check(total <= allowed, ("widget calls with bursts and lines: %.0f, at most %.0f"):format(total, allowed))
  eq(c.calls.SetColorTexture + c.calls.SetVertexColor + c.calls.SetTexture + c.calls.SetText, 0,
    "no recolour, texture or text")
  -- All over: a steady frame again.
  t = t + 5
  render()
  c.resetCalls()
  render()
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls once they are over") end
end, nil, 1)

-- The impacts (UI/Impacts.lua), on Forever only: what a busy frame may
-- spend on them on top of ALLOWED, for each picture of a full pool a
-- SetPoint, a SetSize, a SetAlpha and a SetTexCoord.
local FOREVER = { "1.60.1", "71619", "Dec 22 2026", 16001 }
local IMPACTS, PICTURES = 6, 3
local IMPACT_ALLOWED = 4 * IMPACTS * PICTURES

-- Intent: the impacts' cost in the render loop is bounded and allocates
-- nothing, so a crowded board stays smooth.
test("budget: a full pool of impacts stays within its allowance and allocates nothing, then costs nothing", function()
  local c, ns, w = busyBoard(1, FOREVER)
  local Board, Impacts, ent = ns.Board, ns.Impacts, w.ent
  local MORTAL_STRIKE = 1012
  local t = 10
  local function render()
    Board.setTime(t)
    Board.render(w, 1)
  end
  -- Past the hero's load and the fade of its scene.
  for _ = 1, 10 do
    c.time = c.time + 2.5
    Board.capture(w)
    render()
  end
  c.resetCalls()
  render()
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  local before = #c.regions
  local struck = 0
  for i = 1, ENTITIES do
    -- Every fourth: far enough apart to have an impact each.
    if i ~= w.towerSlot and i % 4 == 0 and struck < IMPACTS then
      struck = struck + 1
      Board.onEvent("shot", ent.id[w.towerSlot], ent.id[i], 0, 0, MORTAL_STRIKE)
      Board.onEvent("hit", ent.id[w.towerSlot], ent.id[i], ent.x[i], ent.y[i], 20)
    end
  end
  render()
  eq(Impacts.live(), IMPACTS, "a full pool of impacts")
  local made = {}
  for i = before + 1, #c.regions do
    if c.regions[i].blendMode then made[#made + 1] = c.regions[i] end
  end
  eq(#made, IMPACTS * PICTURES, "their pictures")
  t = t + 0.05
  Board.capture(w)
  for i = 1, ENTITIES do
    if i ~= w.towerSlot then ent.x[i] = ent.x[i] + UNIT end
  end
  c.resetCalls()
  render()
  local total, allowed = 0, IMPACT_ALLOWED
  for _, k in pairs(c.calls) do total = total + k end
  for _, k in pairs(ALLOWED) do allowed = allowed + k end
  check(c.calls.SetTexCoord > 0 and c.calls.SetSize > 0, "the pictures turn and grow")
  check(total <= allowed, ("widget calls with impacts: %.0f, at most %.0f"):format(total, allowed))
  eq(c.calls.SetTexture + c.calls.SetBlendMode + c.calls.SetVertexColor + c.calls.SetColorTexture, 0,
    "no texture, blend or colour set while they play")

  -- The mock's own setters allocate, so the pictures' do nothing here.
  local function nothing() end
  for _, r in ipairs(made) do
    r.SetPoint, r.SetSize, r.SetAlpha, r.SetTexCoord = nothing, nothing, nothing, nothing
  end
  local scale = Board.frame:GetWidth() / (2 * w.arenaHalf)
  local kb = T.allocatedKB(function()
    for k = 1, 100 do Impacts.render(w, scale, t + k * 0.001, 1) end
  end)
  eq(Impacts.live(), IMPACTS, "still playing")
  eq(kb, 0, "KB allocated by 100 renders of a full pool")
  t = t + 5
  render()
  c.resetCalls()
  render()
  eq(Impacts.live(), 0, "all over")
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls once they are over") end
end, nil, 1)

-- The missiles (UI/Bolts.lua), on Forever only: what a busy frame may spend
-- on them on top of ALLOWED, for each picture of a full pool a SetPoint and
-- a SetTexCoord.
local MISSILES, LAYERS = 12, 3
local MISSILE_ALLOWED = 2 * MISSILES * LAYERS

-- Intent: a player asked for each spell's projectile, and the board must
-- stay as smooth under a crowd's fire as it was with the tracers.
test("budget: a full pool of missiles stays within its allowance and allocates nothing, then costs nothing", function()
  local c, ns, w = busyBoard(1, FOREVER, "MAGE")
  local Board, Bolts, ent = ns.Board, ns.Bolts, w.ent
  -- Each kind of picture among them: turned once, turning, a sheet's.
  local SPELLS = { 7060, 7040, 7041, 7020 }
  ns.Driver.getWorld = function() return w end
  local t = 10
  local function render()
    Board.setTime(t)
    Board.render(w, 1)
  end
  local function fire()
    local sent = 0
    for i = 1, ENTITIES do
      if i ~= w.towerSlot and sent < MISSILES then
        sent = sent + 1
        Bolts.onEvent("shot", ent.id[w.towerSlot], ent.id[i], 0, 0, SPELLS[sent % #SPELLS + 1])
        Bolts.onEvent("hit", ent.id[w.towerSlot], ent.id[i], ent.x[i], ent.y[i], 20)
      end
    end
  end
  -- Past the hero's load and the fade of its scene.
  for _ = 1, 10 do
    c.time = c.time + 2.5
    Board.capture(w)
    render()
  end
  local before = #c.regions
  fire()
  render()
  eq(Bolts.flying(), MISSILES, "a full pool of missiles")
  local made = {}
  for i = before + 1, #c.regions do made[#made + 1] = c.regions[i] end
  eq(#made, MISSILES * LAYERS, "their pictures")
  t = t + 0.05
  Board.capture(w)
  for i = 1, ENTITIES do
    if i ~= w.towerSlot then ent.x[i] = ent.x[i] + UNIT end
  end
  c.resetCalls()
  render()
  local total, allowed = 0, MISSILE_ALLOWED
  for _, k in pairs(c.calls) do total = total + k end
  for _, k in pairs(ALLOWED) do allowed = allowed + k end
  check(c.calls.SetTexCoord > 0, "the pictures turn")
  check(total <= allowed, ("widget calls with missiles: %.0f, at most %.0f"):format(total, allowed))
  eq(c.calls.SetTexture + c.calls.SetBlendMode + c.calls.SetVertexColor + c.calls.SetSize, 0,
    "no texture, blend, colour or size set while they fly")

  -- The mock's own setters allocate, so the pictures' do nothing here.
  local function nothing() end
  for _, r in ipairs(made) do r.SetPoint, r.SetTexCoord = nothing, nothing end
  local scale = Board.frame:GetWidth() / (2 * w.arenaHalf)
  local kb = T.allocatedKB(function()
    for k = 1, 100 do Bolts.render(scale, t + k * 0.001) end
  end)
  eq(Bolts.flying(), MISSILES, "still flying")
  eq(kb, 0, "KB allocated by 100 renders of a full pool")
  t = t + 1
  render()
  c.resetCalls()
  render()
  eq(Bolts.flying(), 0, "all landed")
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls once they have landed") end
  -- The next shots reuse the pictures.
  local count = #c.regions
  fire()
  render()
  eq(#c.regions, count, "regions after the next shots")
end, nil, 1)

-- Token kinds of the murlocs and the Scourge, regular, lesser bosses and
-- end bosses: every roster slot once. A kind of a later family (the
-- Defias, the gnolls and kobolds, the ogres, the demons) takes its slot's
-- ring, size, px and frame, and differs only by its display.
local TOKEN_KINDS = { 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66 }

test("budget: 500 entities drawn as tokens hold the same budget, a token moved costing one SetPoint as a square", function()
  local c, ns, w = busyBoard()
  local ent = w.ent
  local tokens, framed = 0, 0
  for i = 1, ent.count do
    if ent.team[i] == Sim.World.TEAM_ENEMY then
      local kind = TOKEN_KINDS[i % #TOKEN_KINDS + 1]
      ent.kind[i] = kind
      tokens = tokens + 1
      if kind >= 60 then framed = framed + 1 end
    end
  end
  check(tokens >= ENTITIES - 10, "the enemies all tokens: " .. tokens)
  c.resetCalls()
  ns.Board.render(w, 1)
  eq(c.calls.SetPortraitTextureFromCreatureDisplayID, tokens, "one portrait per token")
  eq(c.calls.SetAtlas, framed, "one frame per lesser or end boss")
  holdsBudget(c, ns, w)
end, nil, 1)
