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

-- The colours of the entity textures drawn under frame, as "r,g,b" in
-- 0-255, sorted.
local function colours(c, frame)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, frame) and r:IsVisible() and #r.points == 1 and r.color then
      out[#out + 1] = ("%.0f,%.0f,%.0f"):format(r.color[1] * 255, r.color[2] * 255, r.color[3] * 255)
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

test("board: every kind a class can put on the board has a look, and a frame holding one of each draws", function()
  local Content = ns.Content
  local arena = Sim.newRun({ seed = 1, keystone = 1, class = "SHAMAN" }).arenaHalf
  local classes = 0
  for _, class in ipairs(Content.classes) do
    local content = Content.sets[class]
    if content then
      classes = classes + 1
      local kinds = boardKinds(content)
      local hidden, want = 0, {}
      for _, kind in ipairs(kinds) do
        local look = Content.visual[kind]
        check(look, ("%s: kind %.0f has no look"):format(class, kind))
        if look and look.hidden then
          hidden = hidden + 1
        elseif look then
          want[#want + 1] = ("%.0f,%.0f,%.0f"):format(look.r or 170, look.g or 170, look.b or 170)
        end
      end
      table.sort(want)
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
      end
      local Board, drawn, c = boardOn(Content)
      Board.capture(w)
      for i = 1, n, 2 do ent.x[i] = ent.x[i] + 256 end
      Board.render(w, 0.5)
      eq(drawn(), n - hidden, class .. ": every kind drawn but the hidden ones")
      eq(colours(c, Board.frame), table.concat(want, " "), class .. ": each in its own look")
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
  end
  eq(classes, #Content.classes, "every class has a set")
end)
