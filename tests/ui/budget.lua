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

-- The addon logged in on the mock, its window open, and a Warrior run on
-- the board's first wave, grown to 500 entities by copying an enemy:
-- 16 of them elites. Returns the client, ns and the world.
local function busyBoard()
  local c = T.client()
  local ns = c.start()
  c.slash("/kk")
  local Board = ns.Board
  local w = Sim.newRun({ seed = 3, keystone = 1, class = "WARRIOR" })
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

-- The roster's token kinds, regular, lesser bosses and end bosses.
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
