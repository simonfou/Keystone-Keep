-- UI/Board.lua on the mock client: what it draws, and a look for every
-- kind a class can put on the board.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

-- The board alone on a mock client, reading the looks in content.
-- Returns Board and a count of the textures it draws.
local function boardOn(content)
  local c = T.client()
  local bns = { Content = content }
  c.load("UI/Board.lua", bns)
  bns.Board.create(c.UIParent):SetSize(500, 500)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns.Board, function() return c.drawn(bns.Board.frame) end, c
end

local DISC = 130924

-- A texture's colour as "r,g,b" in 0-255: a square's colour texture, or a
-- disc's vertex colour.
local function rgb(r)
  local col = r.color or r.vertex
  return ("%.0f,%.0f,%.0f"):format(col[1] * 255, col[2] * 255, col[3] * 255)
end

-- The colours of the entity textures drawn under frame, sorted; shape
-- "disc" or "square" keeps only that shape.
local function colours(c, frame, shape)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, frame) and r:IsVisible() and #r.points == 1 and (r.color or r.vertex)
      and (shape == nil or (shape == "disc") == (r.file == DISC)) then
      out[#out + 1] = rgb(r)
    end
  end
  table.sort(out)
  return table.concat(out, " ")
end

test("board: a kind whose look is hidden is not drawn", function()
  check(ns.Content.sets.FXTOTEM, "the totem fixture of tests/run.lua")
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "FXTOTEM" })
  for _ = 1, 60 do Sim.step(w) end
  local ent, totemKind, live, totems = w.ent, 0, 0, 0
  for i = 1, ent.count do
    if ent.alive[i] then
      live = live + 1
      if ent.role[i] == D.ROLE_WARD and ent.elem[i] > 0 then
        if totemKind == 0 then totemKind = ent.kind[i] end
        if ent.kind[i] == totemKind then totems = totems + 1 end
      end
    end
  end
  check(totems > 0 and live > totems, "a totem among other entities")
  local visual = {}
  local Board, drawn = boardOn({ visual = visual })
  Board.render(w, 1)
  eq(drawn(), live, "every live entity drawn")
  visual[totemKind] = { r = 1, g = 2, b = 3, size = 2, hidden = true }
  Board.render(w, 1)
  eq(drawn(), live - totems, "the hidden kind no longer drawn")
  -- A fresh board never draws it.
  local Fresh, drawnFresh = boardOn({ visual = visual })
  Fresh.render(w, 1)
  eq(drawnFresh(), live - totems, "a fresh board skips it")
  visual[totemKind] = nil
  Board.render(w, 1)
  eq(drawn(), live, "shown again with its look back")
end)

-- Every kind class content can put on the board: its tower, the shared
-- roster (adds included), its wards (slot, dropped and placed) and its
-- pets; each once, sorted.
local function boardKinds(content)
  local seen, out = {}, {}
  local function add(kind)
    if not seen[kind] then
      seen[kind] = true
      out[#out + 1] = kind
    end
  end
  add(content.tower.kind)
  for _, e in ipairs(content.enemies) do add(e.kind) end
  for _, wd in ipairs(content.wards or {}) do add(wd.kind) end
  for _, p in ipairs(content.pets or {}) do add(p.kind) end
  table.sort(out)
  return out
end

-- The abilities whose firing flashes an area: areas and fields, splash
-- strikes and totem bursts.
local function areaAbilities(content)
  local out = {}
  for _, a in ipairs(content.abilities) do
    if a.act == D.ACT_AREA or a.act == D.ACT_FIELD or (a.splashBp or 0) > 0
      or (a.act == D.ACT_TOTEMS and (a.power or 0) > 0) then
      out[#out + 1] = a
    end
  end
  return out
end

-- Checks that every kind content can put on the board has a look, and
-- that a frame holding one of each draws: the tower and the enemies
-- without a display as squares, the other allies and the enemy tokens
-- round (with no Compat, a token is its ring's disc alone).
local function drawsEveryKind(class, content, arena)
  local Content = ns.Content
  local kinds = boardKinds(content)
  local hidden, discs, squares = 0, {}, {}
  for _, kind in ipairs(kinds) do
    local look = Content.visual[kind]
    check(look, ("%s: kind %.0f has no look"):format(class, kind))
    if look and look.hidden then
      hidden = hidden + 1
    elseif look then
      local enemy = kind >= T.ROSTER_KINDS[1] and kind <= T.ROSTER_KINDS[2]
      local square = (enemy and look.display == nil) or kind == content.tower.kind
      local into = square and squares or discs
      into[#into + 1] = ("%.0f,%.0f,%.0f"):format(look.r or 170, look.g or 170, look.b or 170)
    end
  end
  table.sort(discs)
  table.sort(squares)
  for _, a in ipairs(areaAbilities(content)) do
    if a.act == D.ACT_AREA or a.act == D.ACT_FIELD then
      check(Content.areaVisual[a.id], ("%s: area %.0f has no look"):format(class, a.id))
    end
  end
  -- One live entity of each kind, spread over the arena, every other
  -- one moving since the last tick.
  local n = #kinds
  local ent = { count = n, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {} }
  local w = { arenaHalf = arena, tick = 10, ent = ent }
  for i, kind in ipairs(kinds) do
    ent.alive[i], ent.id[i], ent.kind[i] = true, i, kind
    ent.team[i] = kind >= T.ROSTER_KINDS[1] and kind <= T.ROSTER_KINDS[2] and World.TEAM_ENEMY or World.TEAM_KEEP
    ent.x[i], ent.y[i], ent.radius[i] = (i - n / 2) * 2048, (i % 3 - 1) * 4096, 2048
    if kind == content.tower.kind then w.towerSlot = i end
  end
  local Board, drawn, c = boardOn(Content)
  Board.capture(w)
  for i = 1, n, 2 do ent.x[i] = ent.x[i] + 256 end
  Board.render(w, 0.5)
  eq(drawn(), n - hidden, class .. ": every kind drawn but the hidden ones")
  eq(colours(c, Board.frame, "square"), table.concat(squares, " "), class .. ": the tower and enemies square")
  eq(colours(c, Board.frame, "disc"), table.concat(discs, " "), class .. ": every other ally and every token round")
  -- The flashes the board can show: an area per ability, the field,
  -- a hit, a shot, a cast and a death.
  local areas = areaAbilities(content)
  for i, a in ipairs(areas) do Board.onEvent("area", i, a.id, 0, 0, 2048) end
  Board.onEvent("area", 1, areas[1] and areas[1].id or 0, 0, 0, 0)
  Board.onEvent("hit", 0, 1, 0, 0, 3)
  Board.onEvent("shot", 1, 2, 256, 256, 0)
  Board.onEvent("castStart", 2, 0, 0, 0, 20)
  Board.onEvent("death", 3, kinds[3], 512, 512, 0)
  Board.render(w, 1)
  check(drawn() > n - hidden, class .. ": the flashes drawn")
  Board.reset()
  Board.render({ arenaHalf = arena, tick = 11, ent = { count = 0 } }, 1)
  eq(drawn(), 0, class .. ": nothing after a reset")
end

test("board: every kind a class can put on the board has a look, and a frame holding one of each draws", function()
  local Content = ns.Content
  local arena = Sim.newRun({ seed = 1, keystone = 1, class = T.LEGACY }).arenaHalf
  local classes = 0
  for _, class in ipairs(Content.classes) do
    local content = Content.sets[class]
    if content then
      classes = classes + 1
      drawsEveryKind(class, content, arena)
    end
  end
  eq(classes, #Content.classes, "every class has a set")
end)

test("board: a class whose enemies include tokens draws them round among its squares", function()
  -- The legacy set's roster, all squares, and three of the roster's
  -- tokens.
  local Content = ns.Content
  local arena = Sim.newRun({ seed = 1, keystone = 1, class = T.LEGACY }).arenaHalf
  local class = T.LEGACY
  local content = Content.sets[class]
  local enemies, squares = {}, 0
  for i, e in ipairs(content.enemies) do
    enemies[i] = e
    if not Content.visual[e.kind].display then squares = squares + 1 end
  end
  eq(squares, #content.enemies, "its roster draws squares")
  for _, kind in ipairs({ 50, 60, 65 }) do
    check(Content.visual[kind].display, kind .. ": a token")
    enemies[#enemies + 1] = { kind = kind }
  end
  drawsEveryKind(class, setmetatable({ enemies = enemies }, { __index = content }), arena)
end)

-- Looks for hand-built worlds: the tower (1), an ally (80), a ground ward
-- (70), a mine (90) and an enemy (60).
local LOOKS = {
  visual = {
    [1] = { r = 120, g = 160, b = 255, size = 8 },
    [60] = { r = 200, g = 70, b = 60, size = 2 },
    [70] = { r = 180, g = 220, b = 255, size = 20, ground = true },
    [80] = { r = 255, g = 120, b = 40, size = 2 },
    [90] = { r = 90, g = 200, b = 120, size = 2 },
  },
}
local ENEMY = "200,70,60"
local ALLY = "255,120,40"
local MINE = "90,200,120"
-- Compiled wards for hand-built worlds: the ground ward and the ally do
-- not trip, the mine does.
local WARDS = { wardN = 3, wards = { { kind = 70, trip = 0 }, { kind = 80, trip = 0 }, { kind = 90, trip = 40 } } }

-- A hand-built world with the control columns: the tower in slot 1, then
-- one entity per kind of kinds after it (enemies for kind 60, allies for
-- any other), spread along x.
local function stateWorld(kinds)
  local ent = { count = 0, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {},
    stunUntil = {}, rootUntil = {}, slowUntil = {}, ctlBits = {}, wait = {} }
  local function add(kind)
    local i = ent.count + 1
    ent.count = i
    ent.alive[i], ent.id[i], ent.kind[i] = true, 100 + i, kind
    ent.team[i] = kind == 60 and World.TEAM_ENEMY or World.TEAM_KEEP
    ent.x[i], ent.y[i], ent.radius[i] = (i - 1) * 2048, 0, 512
    ent.stunUntil[i], ent.rootUntil[i], ent.slowUntil[i], ent.ctlBits[i], ent.wait[i] = 0, 0, 0, 0, 0
  end
  add(1)
  for _, kind in ipairs(kinds) do add(kind) end
  return { arenaHalf = World.ARENA_HALF, tick = 10, ent = ent, towerSlot = 1 }
end

-- The visible texture drawing entity id, or nil.
local function texOf(c, Board, id)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.kkId == id and c.under(r, Board.frame) and r:IsVisible() then return r end
  end
  return nil
end

-- A tint of Board.TINTS as "r,g,b" in 0-255.
local function tint(Board, name)
  local t = Board.TINTS[name]
  return ("%.0f,%.0f,%.0f"):format(t[1] * 255, t[2] * 255, t[3] * 255)
end

test("board: a stun, a root and a slow each tint an enemy until their tick, then its look comes back", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 60, 60, 60 })
  local ent = w.ent
  ent.stunUntil[2], ent.rootUntil[3], ent.slowUntil[4] = w.tick + 40, w.tick + 20, w.tick + 60
  local cases = { { 2, "stun", 40 }, { 3, "root", 20 }, { 4, "slow", 60 } }
  Board.render(w, 1)
  for _, k in ipairs(cases) do
    eq(rgb(texOf(c, Board, ent.id[k[1]])), tint(Board, k[2]), k[2] .. ": tinted")
  end
  local base = w.tick
  for _, k in ipairs(cases) do
    local t = texOf(c, Board, ent.id[k[1]])
    w.tick = base + k[3] - 1
    Board.render(w, 1)
    eq(rgb(t), tint(Board, k[2]), k[2] .. ": still on its last tick")
    w.tick = base + k[3]
    Board.render(w, 1)
    eq(rgb(t), ENEMY, k[2] .. ": its own look once it ends")
  end
end)

test("board: a stun shows over a root and a slow, a hit's flash over all, and the state comes back after it", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 60 })
  local ent = w.ent
  ent.stunUntil[2], ent.slowUntil[2], ent.rootUntil[2] = w.tick + 40, w.tick + 80, w.tick + 60
  Board.render(w, 1)
  local t = texOf(c, Board, ent.id[2])
  eq(rgb(t), tint(Board, "stun"), "the stun over the root and the slow")
  Board.onEvent("hit", 0, ent.id[2], nil, nil, 2)
  Board.render(w, 1)
  eq(rgb(t), "255,255,255", "the flash over the stun")
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(rgb(t), tint(Board, "stun"), "the stun after the flash")
  w.tick = w.tick + 40
  Board.render(w, 1)
  eq(rgb(t), tint(Board, "root"), "then the root")
  w.tick = w.tick + 20
  Board.render(w, 1)
  eq(rgb(t), tint(Board, "slow"), "then the slow")
  Board.onEvent("castStart", ent.id[2], 0, 0, 0, w.tick + 5)
  Board.render(w, 1)
  eq(rgb(t), tint(Board, "cast"), "a cast over the slow")
end)

test("board: a rallied enemy shows the bolstered tint from three stacks, under every state and the flash", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 60, 60, 60 })
  local ent = w.ent
  ent.bolster = { 0, 2, 3, 5 }
  Board.render(w, 1)
  eq(rgb(texOf(c, Board, ent.id[2])), ENEMY, "two stacks: its own look")
  eq(rgb(texOf(c, Board, ent.id[3])), tint(Board, "bolster"), "three stacks")
  eq(rgb(texOf(c, Board, ent.id[4])), tint(Board, "bolster"), "five stacks")
  ent.slowUntil[3] = w.tick + 20
  Board.render(w, 1)
  eq(rgb(texOf(c, Board, ent.id[3])), tint(Board, "slow"), "a state over the rally")
  ent.bolster[3] = 0
  ent.slowUntil[3] = 0
  Board.render(w, 1)
  eq(rgb(texOf(c, Board, ent.id[3])), ENEMY, "gone with the stacks")
end)

test("board: a frozen stun shows the frozen colour, and only while the stun lasts", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 60, 60 })
  local ent = w.ent
  ent.stunUntil[2], ent.ctlBits[2] = w.tick + 30, D.CTL_FROZEN
  ent.stunUntil[3], ent.ctlBits[3] = w.tick + 30, D.CTL_BREAKABLE
  Board.render(w, 1)
  eq(rgb(texOf(c, Board, ent.id[2])), tint(Board, "frozen"), "the frozen bit")
  eq(rgb(texOf(c, Board, ent.id[3])), tint(Board, "stun"), "a breakable stun is a stun")
  -- The bit stays until the enemy next acts unstunned.
  w.tick = w.tick + 30
  ent.slowUntil[2] = w.tick + 10
  Board.render(w, 1)
  eq(rgb(texOf(c, Board, ent.id[2])), tint(Board, "slow"), "the stun over, its bit left: not frozen")
end)

test("board: the state tints stay apart from the flash, the cast, each other and every enemy look", function()
  local Board = boardOn(LOOKS)
  local function dist(a, b)
    local d = 0
    for k = 1, 3 do d = d + ((a[k] - b[k]) * 255) ^ 2 end
    return math.sqrt(d)
  end
  local names, others, tokens = {}, {}, {}
  local function other(name, col)
    names[#names + 1] = name
    others[name] = col
  end
  other("flash", Board.TINTS.flash)
  other("cast", Board.TINTS.cast)
  local friend = ns.Content.summonLook(2, 165, 20)
  other("the keep's creatures", { friend.r / 255, friend.g / 255, friend.b / 255 })
  tokens["the keep's creatures"] = true
  for kind = T.ROSTER_KINDS[1], T.ROSTER_KINDS[2] do
    local v = ns.Content.visual[kind]
    if v then
      local name = ("enemy %.0f"):format(kind)
      other(name, { v.r / 255, v.g / 255, v.b / 255 })
      tokens[name] = v.display ~= nil
    end
  end
  check(#names > 10, "the enemy looks")
  -- A square's stun never paints a token, nor a token's stun a square;
  -- each other state paints both.
  local states = { "stun", "tokenStun", "frozen", "root", "slow", "bolster", "rage" }
  local apart = { stun = { tokenStun = true }, tokenStun = { stun = true } }
  for i, s in ipairs(states) do
    local col = Board.TINTS[s]
    for _, name in ipairs(names) do
      if not (s == "stun" and tokens[name]) then
        check(dist(col, others[name]) >= 60, ("%s within 60 of %s"):format(s, name))
      end
    end
    for j = i + 1, #states do
      if not (apart[s] and apart[s][states[j]]) then
        check(dist(col, Board.TINTS[states[j]]) >= 60, s .. " within 60 of " .. states[j])
      end
    end
  end
end)

test("board: allies but the tower draw as discs, enemies and the tower as squares", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 80, 60, 70 })
  local ent = w.ent
  Board.render(w, 1)
  local tower, ally, enemy = texOf(c, Board, ent.id[1]), texOf(c, Board, ent.id[2]), texOf(c, Board, ent.id[3])
  check(tower.file == nil and tower.color, "the tower a square")
  check(enemy.file == nil and enemy.color, "the enemy a square")
  eq(ally.file, DISC, "the ally a disc")
  eq(rgb(ally), "255,120,40", "in its look, as a vertex colour")
  -- A flash on the disc tints its vertex colour and keeps the disc.
  Board.onEvent("hit", 0, ent.id[2], nil, nil, 2)
  Board.render(w, 1)
  check(ally.file == DISC and rgb(ally) == "255,255,255", "the flash on the disc")
  -- Without a tower slot the tower is not known, so no ally is round.
  local Fresh, _, c2 = boardOn(LOOKS)
  w.towerSlot = nil
  Fresh.render(w, 1)
  check(texOf(c2, Fresh, ent.id[2]).file == nil, "no tower slot: the ally a square")
  eq(texOf(c2, Fresh, ent.id[4]).file, DISC, "no tower slot: a ground ward still a disc")
end)

test("board: a ground ward is a see-through disc under the enemies inside it", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 70, 60 })
  local ent = w.ent
  ent.x[3] = ent.x[2] + 512
  Board.render(w, 1)
  local ground, swarmer = texOf(c, Board, ent.id[2]), texOf(c, Board, ent.id[3])
  eq(ground.file, DISC, "a disc")
  check(ground.sublevel < swarmer.sublevel, "under the enemy")
  check(ground.alpha < 1, "see-through")
  eq(swarmer.alpha, 1, "the enemy opaque")
  check(ns.Content.visual[7810].ground, "the Blizzard is a ground look")
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetAlpha + c.calls.SetVertexColor + c.calls.SetTexture, 0, "no call on a steady frame")
end)

test("board: an enemy that reuses a ground ward's texture, or follows an ally's disc, is an opaque square", function()
  for _, kind in ipairs({ 80, 70 }) do
    local Board, _, c = boardOn(LOOKS)
    local w = stateWorld({ kind })
    local ent = w.ent
    Board.render(w, 1)
    local old = texOf(c, Board, ent.id[2])
    eq(old.file, DISC, kind .. ": the ally a disc")
    ent.alive[2] = false
    Board.render(w, 1)
    ent.alive[2], ent.id[2], ent.kind[2], ent.team[2] = true, 500, 60, World.TEAM_ENEMY
    Board.render(w, 1)
    local tex = texOf(c, Board, 500)
    if kind == 70 then
      check(tex == old, kind .. ": the enemy reuses the ground ward's texture, on the enemies' frame")
    else
      check(tex ~= old and tex.parent ~= old.parent, kind .. ": the enemy takes a texture of the enemies' frame")
    end
    check(tex.file == nil and tex.color, kind .. ": a square")
    eq(rgb(tex), ENEMY, kind .. ": in its look")
    eq(tex.vertex and table.concat(tex.vertex, ",") or "1,1,1,1", "1,1,1,1", kind .. ": the vertex colour reset")
    eq(tex.alpha, 1, kind .. ": opaque")
    eq(tex.sublevel, 1, kind .. ": on the enemies' sublevel")
  end
end)

-- Whether a mine burning its fuse blinks white on tick.
local function blinkOn(tick)
  return math.floor(tick / 5) % 2 == 1
end

test("board: only the wards that trip are mines; the others keep their look and alpha through the blink", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 70, 80, 90 })
  w.spec = WARDS
  local ent = w.ent
  local phases = {}
  for tick = 10, 29 do
    w.tick = tick
    Board.render(w, 1)
    local ground, ally, mine = texOf(c, Board, ent.id[2]), texOf(c, Board, ent.id[3]), texOf(c, Board, ent.id[4])
    eq(ground.alpha, 0.35, tick .. ": the ground ward see-through")
    eq(rgb(ground), "180,220,255", tick .. ": the ground ward in its look")
    eq(ally.alpha, 1, tick .. ": the ally opaque")
    eq(rgb(ally), ALLY, tick .. ": the ally in its look")
    eq(mine.alpha, 1, tick .. ": the burning mine lit")
    eq(rgb(mine), blinkOn(tick) and "255,255,255" or MINE, tick .. ": the burning mine blinks")
    phases[blinkOn(tick)] = true
  end
  check(phases[true] and phases[false], "both phases of the blink")
end)

test("board: a waiting mine never blinks, and a new waiting mine on its pooled texture is dim too", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 90 })
  w.spec = WARDS
  local ent = w.ent
  ent.wait[2] = 1
  for tick = 10, 29 do
    w.tick = tick
    Board.render(w, 1)
    local tex = texOf(c, Board, ent.id[2])
    eq(tex.alpha, 0.45, tick .. ": dim")
    eq(rgb(tex), MINE, tick .. ": in its look")
  end
  local tex = texOf(c, Board, ent.id[2])
  ent.alive[2] = false
  Board.render(w, 1)
  check(texOf(c, Board, ent.id[2]) == nil, "released")
  ent.alive[2], ent.id[2] = true, 600
  Board.render(w, 1)
  check(texOf(c, Board, 600) == tex, "the new mine takes the pooled texture")
  eq(tex.alpha, 0.45, "the new mine dim")
  eq(rgb(tex), MINE, "the new mine in its look")
end)

test("board: a mine first drawn already tripped flashes, unless the board was just reset", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({ 90 })
  w.spec = WARDS
  local ent = w.ent
  check(not blinkOn(w.tick), "a tick with the blink off")
  ent.alive[2] = false
  Board.render(w, 1)
  -- Dropped and tripped within one tick: never seen waiting.
  ent.alive[2] = true
  Board.render(w, 1)
  local tex = texOf(c, Board, ent.id[2])
  eq(rgb(tex), "255,255,255", "the trip flash")
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(rgb(tex), MINE, "its look after the flash")
  -- A reset (a world loaded or restored) finds it tripped: no flash.
  Board.reset()
  Board.setTime(1.3)
  Board.render(w, 1)
  eq(rgb(texOf(c, Board, ent.id[2])), MINE, "no flash after a reset")
  local Fresh, _, c2 = boardOn(LOOKS)
  Fresh.render(w, 1)
  eq(rgb(texOf(c2, Fresh, ent.id[2])), MINE, "no flash on a fresh board")
end)

-- The visible effect textures under the board: single CENTER anchors
-- that draw no entity.
local function effects(c, Board)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1
      and r.points[1].point == "CENTER" then
      out[#out + 1] = r
    end
  end
  return out
end

test("board: area flashes are discs in the area's colour under the enemies, sparks squares, a reused effect changes shape", function()
  local visual = setmetatable({ [95] = { r = 10, g = 20, b = 30, size = 3, display = 31 } }, { __index = LOOKS.visual })
  local Board, _, c = boardOn({ visual = visual, areaVisual = { [9001] = { r = 10, g = 200, b = 30 } } })
  local w = stateWorld({})
  Board.render(w, 1)
  Board.onEvent("area", 1, 9001, 0, 0, 2048)
  Board.render(w, 1)
  local list = effects(c, Board)
  eq(#list, 1, "one area")
  local area = list[1]
  eq(area.file, DISC, "a disc")
  eq(rgb(area), "10,200,30", "in its colour")
  eq(area.sublevel, 0, "under the entities")
  -- A token's death disc, then sparks: they take the sparks' ring in turn
  -- until the disc's texture comes back, as a square.
  Board.onEvent("death", 99, 95, 0, 0, 0)
  Board.render(w, 1)
  local disc
  for _, r in ipairs(effects(c, Board)) do
    if r ~= area then disc = r end
  end
  check(disc and disc.file == DISC, "the death a disc")
  check(area.parent ~= disc.parent and area.parent:GetFrameLevel() < disc.parent:GetFrameLevel(),
    "the area on the enemies' frame, the death over it")
  local shots = 0
  repeat
    Board.onEvent("shot", 1, 2, 256, 256, 0)
    shots = shots + 1
  until disc.file == nil or shots > 1000
  check(disc.file == nil and disc.color, "the death's texture reused by a spark, as a square")
  eq(table.concat(disc.vertex, ","), "1,1,1,1", "its vertex colour reset")
  eq(shots, 96, "after the ring's 96 textures")
  check(area.file == DISC, "no spark takes the area's texture")
  -- Areas take a ring of 32 of their own.
  for _ = 1, 31 do Board.onEvent("area", 1, 9001, 0, 0, 1024) end
  check(area.kkSize == 16, "the area's texture kept for 31 more areas")
  Board.onEvent("area", 1, 9001, 0, 0, 1024)
  check(area.kkSize == 8, "and reused by the 33rd")
  -- Once the flashes are over, a new area takes the first texture free
  -- and the ring makes none.
  local created = c.created.textures
  Board.setTime(2)
  Board.render(w, 1)
  Board.onEvent("area", 1, 9001, 0, 0, 512)
  check(area.kkSize == 4, "the first texture again")
  Board.onEvent("area", 1, 9001, 0, 0, 512)
  eq(c.created.textures, created, "no texture made")
  Board.onEvent("area", 1, 9001, 0, 0, 0)
  Board.render(w, 1)
  local field = 0
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.sublevel == 4 and c.under(r, Board.frame) and r:IsVisible() then
      field = field + 1
      check(r.file == nil and r.color, "the field flash a colour texture")
    end
  end
  eq(field, 1, "the field flash shown")
end)

-- A quiet legacy run with its Capacitor Totem (a mine: trip radius 40, 41
-- ticks once tripped) dropped, and a still swarmer 41 away from it.
local function capacitorRun()
  check(ns.Content.sets.LEGACYQUIET, "the quiet legacy set of tests/run.lua")
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "LEGACYQUIET" })
  T.own(w, 421)
  T.own(w, 192058)
  local s = w.elem.slot[D.AIR]
  check(s > 0 and w.ent.wait[s] == 1, "the Capacitor waits")
  local swarmer = 0
  local kind = T.ordinaryEnemy(ns.Content.sets.LEGACYQUIET)
  for i = 1, w.spec.enemyN do
    if w.spec.enemies[i].kind == kind then swarmer = i end
  end
  local foe = World.spawnEnemy(w, swarmer, 0)
  local ent = w.ent
  ent.x[foe], ent.y[foe], ent.dist[foe], ent.speed[foe] = ent.x[s] + 41 * 256, ent.y[s], 0, 0
  ent.hp[foe], ent.maxHp[foe] = 100000000, 100000000
  return w, s, foe
end

test("board: a mine is dim while it waits, flashes on the trip, then blinks while its fuse burns", function()
  local w, s, foe = capacitorRun()
  local ent = w.ent
  local Board, _, c = boardOn(ns.Content)
  local id = ent.id[s]
  local look = ns.Content.visual[ent.kind[s]]
  local own = ("%.0f,%.0f,%.0f"):format(look.r, look.g, look.b)
  -- Every frame of the wait, through both phases of the blink.
  for _ = 1, 20 do
    Sim.step(w)
    Board.render(w, 1)
    local tex = texOf(c, Board, id)
    eq(tex.alpha, 0.45, ("tick %.0f: dim while it waits"):format(w.tick))
    eq(rgb(tex), own, ("tick %.0f: no blink while it waits"):format(w.tick))
  end
  eq(ent.wait[s], 1, "no enemy within 40: still waiting")
  local tex = texOf(c, Board, id)
  eq(tex.file, DISC, "a disc")
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetAlpha, 0, "no alpha call while it keeps waiting")
  ent.x[foe] = ent.x[s] + 40 * 256
  w.grid.stale = true
  Sim.step(w)
  eq(ent.wait[s], 0, "an enemy at 40 trips it")
  local tripped = w.tick - 1
  Board.render(w, 1)
  eq(tex.alpha, 1, "lit once tripped")
  eq(rgb(tex), "255,255,255", "the flash on the trip")
  local now, seen, frames = 1, {}, 0
  while ent.alive[s] and ent.id[s] == id do
    now = now + 0.2
    Board.setTime(now)
    Board.render(w, 1)
    local white = math.floor(w.tick / 5) % 2 == 1
    eq(rgb(tex), white and "255,255,255" or own, ("tick %.0f: the blink"):format(w.tick))
    seen[white] = true
    frames = frames + 1
    Sim.step(w)
  end
  eq(frames, 41, "41 ticks of fuse")
  eq(w.tick - 1, tripped + 41, "it leaves 41 ticks after the trip")
  check(seen[true] and seen[false], "both phases of the blink")
  Board.render(w, 1)
  check(texOf(c, Board, id) == nil, "gone with the totem")
end)

test("board: the mines follow the content of the world drawn, from one run to the next", function()
  local Board, _, c = boardOn(ns.Content)
  local other = Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR" })
  for w = 1, other.spec.wardN or 0 do
    check(other.spec.wards[w].trip == 0, "no Warrior ward trips")
  end
  for _ = 1, 20 do Sim.step(other) end
  Board.render(other, 1)
  Board.reset()
  local w, s = capacitorRun()
  for _ = 1, 5 do Sim.step(w) end
  Board.render(w, 1)
  eq(texOf(c, Board, w.ent.id[s]).alpha, 0.45, "the Capacitor dim while it waits")
end)

test("board: a world restored from a snapshot shows the same states and mine looks", function()
  local w, s, foe = capacitorRun()
  local ent = w.ent
  local look = ns.Content.visual[ent.kind[s]]
  local own = ("%.0f,%.0f,%.0f"):format(look.r, look.g, look.b)
  ent.x[foe] = ent.x[s] + 40 * 256
  w.grid.stale = true
  Sim.step(w)
  local tripped = w.tick - 1
  local checked, midFuse = 0, nil
  while w.tick <= tripped + 50 do
    Sim.step(w)
    local t = w.tick - tripped
    -- Mid-fuse on a frame the blink is off, and once the pulse has stunned
    -- the foe.
    local mid = not midFuse and t >= 20 and not blinkOn(w.tick)
    if mid or t == 45 then
      local copy = assert(Sim.restore(Sim.snapshot(w)))
      local A, _, ca = boardOn(ns.Content)
      local B, _, cb = boardOn(ns.Content)
      A.render(w, 1)
      B.render(copy, 1)
      eq(colours(cb, B.frame), colours(ca, A.frame), ("%.0f ticks after the trip: the same colours"):format(t))
      if mid then
        midFuse = t
        local tex = texOf(cb, B, copy.ent.id[s])
        eq(tex.alpha, 1, "mid-fuse: the restored mine lit")
        eq(rgb(tex), own, "mid-fuse: the restored mine in its look, no trip flash")
      else
        check(ent.stunUntil[foe] > w.tick, "the foe stunned")
        eq(rgb(texOf(cb, B, copy.ent.id[foe])), tint(B, "stun"), "the restored foe stunned")
      end
      checked = checked + 1
    end
  end
  eq(checked, 2, "both restores checked")
end)

test("board: a steady frame of 500 enemies recolours nothing; 500 stunned recolour once at the start and once at the end", function()
  local Board, _, c = boardOn(LOOKS)
  local kinds = {}
  for i = 1, 499 do kinds[i] = 60 end
  local w = stateWorld(kinds)
  local ent = w.ent
  Board.render(w, 1)
  -- The colour and alpha calls of one render.
  local function calls()
    c.resetCalls()
    Board.render(w, 1)
    return ("%.0f %.0f %.0f"):format(c.calls.SetColorTexture, c.calls.SetVertexColor, c.calls.SetAlpha)
  end
  eq(calls(), "0 0 0", "a steady frame")
  for i = 2, ent.count do ent.stunUntil[i] = w.tick + 40 end
  eq(calls(), "499 0 0", "every enemy stunned: one recolour each")
  eq(calls(), "0 0 0", "stunned and steady")
  w.tick = w.tick + 40
  eq(calls(), "499 0 0", "the stun over: one recolour each")
  eq(calls(), "0 0 0", "steady again")
end)

test("board: an area takes a texture whose flash is over, else a new one, never a live flash's", function()
  local Board, _, c = boardOn({ visual = LOOKS.visual, areaVisual = { [9001] = { r = 10, g = 200, b = 30 } } })
  local w = stateWorld({})
  Board.render(w, 1)
  -- Areas 2 then 4 and 6 units across, 0.2 s apart; once the first is
  -- over, an area of 8 takes its texture, and the next, of 10, while the
  -- others still show, a texture of its own.
  Board.onEvent("area", 1, 9001, 0, 0, 256)
  Board.setTime(1.2)
  Board.onEvent("area", 1, 9001, 0, 0, 512)
  Board.onEvent("area", 1, 9001, 0, 0, 768)
  Board.setTime(1.4)
  Board.render(w, 1)
  local created = c.created.textures
  Board.onEvent("area", 1, 9001, 0, 0, 1024)
  eq(c.created.textures, created, "the over flash's texture reused")
  Board.onEvent("area", 1, 9001, 0, 0, 1280)
  eq(c.created.textures, created + 1, "a new texture while every other flash shows")
  Board.render(w, 1)
  local sizes = {}
  for _, r in ipairs(effects(c, Board)) do sizes[#sizes + 1] = r.kkSize end
  table.sort(sizes)
  eq(table.concat(sizes, ","), "4,6,8,10", "every live flash still shows")
end)

test("board: a critical hit's spark is a larger rose red, apart from a hit's pale gold, a death and an explosion", function()
  local Board, _, c = boardOn(LOOKS)
  local w = stateWorld({})
  Board.render(w, 1)
  -- A hit, a critical hit, a death and an explosion, each at its own x.
  Board.onEvent("hit", 1, 2, -40 * 256, 0, 20)
  Board.onEvent("hit", 1, 2, -20 * 256, 0, 21)
  Board.onEvent("death", 3, 60, 20 * 256, 0, 0)
  Board.onEvent("explode", 4, 60, 40 * 256, 0)
  Board.render(w, 1)
  local scale = 500 / (2 * World.ARENA_HALF)
  local at = {}
  for _, r in ipairs(effects(c, Board)) do
    local x = math.floor(r.points[1].x / scale / 256 + 0.5)
    at[x] = at[x] or {}
    table.insert(at[x], r)
  end
  local hit, crit = at[-40][1], at[-20][1]
  eq(rgb(hit), "255,255,191", "a hit's spark pale gold")
  eq(rgb(crit), "255,60,110", "a crit's rose red")
  check(hit.file == nil and crit.file == nil, "both squares")
  eq(hit.w, 1.5 * 256 * scale, "a hit's spark 1.5 units wide")
  eq(crit.w, 2.5 * 256 * scale, "a crit's 2.5")
  local function dist(a, b)
    local d = 0
    for k = 1, 3 do d = d + ((a[k] - b[k]) * 255) ^ 2 end
    return math.sqrt(d)
  end
  local function col(r) return r.color or r.vertex end
  local others = { at[20][1] }
  for _, r in ipairs(at[40]) do others[#others + 1] = r end
  eq(#others, 3, "a death and an explosion's blast and core")
  for _, r in ipairs(others) do
    check(dist(col(crit), col(r)) >= 60, ("the crit within 60 of %s"):format(rgb(r)))
  end
  check(dist(col(crit), col(hit)) >= 60, "the crit apart from a hit")
end)

-- The board alone on a mock client that counts its widget calls, with
-- an area's colour; time 1, nothing drawn yet.
local function injectBoard()
  local c = T.client({ inject = true })
  local bns = { Content = { visual = LOOKS.visual, areaVisual = { [9001] = { r = 10, g = 200, b = 30 } } } }
  c.load("UI/Board.lua", bns)
  bns.Board.create(c.UIParent):SetSize(500, 500)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns.Board, c
end

test("board: a widget call that raises while an effect takes its slot leaves every later frame drawing", function()
  -- Each effect on a board that has drawn none, so it takes a new slot:
  -- a spark, an area, a death, an explosion's two bursts, a split.
  local EVENTS = {
    { "shot", 1, 2, 256, 256, 0 },
    { "area", 1, 9001, 0, 0, 512 },
    { "death", 3, 60, 512, 0, 0 },
    { "explode", 4, 60, 1024, 0, 0 },
    { "split", 5, 2, 0, 1024, 60 },
  }
  local swept = 0
  for _, e in ipairs(EVENTS) do
    local n, fired = 0, nil
    repeat
      n = n + 1
      local Board, c = injectBoard()
      local w = stateWorld({ 60 })
      Board.render(w, 1)
      c.inject.target, c.inject.fired = n, nil
      c.inject.armed = true
      local ok = pcall(Board.onEvent, unpack(e))
      c.inject.armed = false
      fired = c.inject.fired
      if fired then
        swept = swept + 1
        check(not ok, e[1] .. " call " .. n .. ": the injected call raised")
        -- The frames after it, the same effect again, and a frame once
        -- every effect is over.
        for k = 1, 4 do
          Board.setTime(1 + 0.1 * k)
          local okR, err = pcall(Board.render, w, 1)
          check(okR, ("%s call %d (%s): frame %d raised %s"):format(e[1], n, fired, k, tostring(err)))
          if k == 2 then
            local okE, errE = pcall(Board.onEvent, unpack(e))
            check(okE, ("%s call %d (%s): the next %s raised %s"):format(e[1], n, fired, e[1], tostring(errE)))
          end
        end
        Board.setTime(9)
        local okR, err = pcall(Board.render, w, 1)
        check(okR, ("%s call %d (%s): the frame after the effects raised %s"):format(e[1], n, fired, tostring(err)))
      end
    until not fired
    check(n > 2, e[1] .. ": its widget calls swept (" .. (n - 1) .. ")")
  end
  io.write(("     %d widget calls forced to raise\n"):format(swept))
end)

test("board: after a reset the same effects take the same textures, and make none", function()
  local Board, c = injectBoard()
  local w = stateWorld({})
  Board.render(w, 1)
  -- Fewer sparks than the ring holds, then the same after a reset.
  for k = 1, 40 do Board.onEvent("shot", 1, 2, k * 256, 0, 0) end
  for k = 1, 3 do Board.onEvent("explode", 4, 60, k * 1024, 0, 0) end
  Board.render(w, 1)
  local created = c.created.textures
  Board.reset()
  Board.render(w, 1)
  for k = 1, 40 do Board.onEvent("shot", 1, 2, k * 256, 0, 0) end
  for k = 1, 3 do Board.onEvent("explode", 4, 60, k * 1024, 0, 0) end
  Board.render(w, 1)
  eq(c.created.textures, created, "no texture made by the replay")
end)
