-- UI/RunTitle.lua on the mock client: the run's family pair named along
-- the board's top edge, in outlined letters, through every wave of a
-- roster run. Intent, from the in-game review of the family pairs: the
-- pair's title showed only as the starter draft's title, nothing named the
-- pair during the waves, and the title is asked for at the top, as a
-- title, with an outline on its letters so they stand out.

local T = ...
local Sim, D = T.Sim, T.D
local test, eq, check = T.test, T.eq, T.check

local E = 1e-6
-- The board's side at the default window on a 768-unit UIParent, under
-- which the title's font shrinks with the board.
local REF = 251
-- The title's font and its size and flags (Forever's FontStyles.xml and
-- Fonts.xml: GameFontNormalLargeOutline inherits
-- SystemFont_Shadow_Large_Outline, Friz Quadrata 16 with outline NORMAL).
local FONT, FONT_PX, FONT_FLAGS = "GameFontNormalLargeOutline", 16, "OUTLINE"
-- The end boss's strip's name line: its font's size in px
-- (GameFontHighlightSmall, 10).
local STRIP_NAME_PX = 10

local function near(a, b, what, tol)
  check(math.abs(a - b) < (tol or E), ("%s: %.4f, expected %.4f"):format(what, a, b))
end

-- A Warrior run on the roster started from the setup panel, its starter
-- draft open, with the window at its default size or, with size
-- "smallest", at its smallest.
local function startRun(size)
  local saved = size == "smallest" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 1 } }
    or nil
  local c = T.client({ saved = saved })
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class warrior")
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  eq(ans.Panels.current(), "draft", "the starter draft")
  local w = ans.Driver.getWorld()
  check(w.spec.pairN > 1 and w.pair >= 1, "a run of content with family pairs")
  return c, ans, w
end

-- The font strings of the board's own frame: the title's, alone.
local function titleString(c, ans)
  local found = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == ans.Board.frame then found[#found + 1] = r end
  end
  eq(#found, 1, "one font string on the board's own frame")
  return found[1]
end

-- Frames of 0.15 s until done() holds or the run leaves "running",
-- calling each(n) after every frame; fails past 20000 frames.
local function playUntil(c, w, done, each)
  local n = 0
  repeat
    c.frame(0.15)
    n = n + 1
    if each then each(n) end
  until done() or w.status ~= "running" or n > 20000
  check(n <= 20000, "the run got there")
end

-- Where title f sits on board b: its top's distance under the board's
-- top edge, its centre's distance from the board's centre line, its
-- width, and its size in px on the screen.
local function place(c, f, b)
  local bl, bb, bw, bh = c.rect(b)
  local tl, tb, tw, th = c.rect(f)
  local s = f:GetEffectiveScale()
  return { drop = bb + bh - (tb + th), off = tl + tw / 2 - (bl + bw / 2), w = tw, px = f.lineHeight * s,
    side = bw, s = s }
end

test("run title: a roster run names its family pair at the top of the board through every wave, in outlined letters, hidden while a draft covers the board", function()
  local c, ans, w = startRun()
  local L, Board = ans.L, ans.Board
  local f = titleString(c, ans)
  local words = L["PAIR_" .. w.pair]
  eq(ans.Panels.frames.draft.title:GetText(), words, "the starter draft names the pair")
  check(not f:IsVisible(), "the board's title hidden under the starter draft")
  eq(f.font, FONT, "the outlined large font")
  local _, px, flags = f:GetFont()
  eq(px .. " " .. flags, FONT_PX .. " " .. FONT_FLAGS, "its size and its outline")
  eq(f.wrap, false, "one line, never wrapped")
  local p = ans.Panels.frames.draft
  for wave = 1, 3 do
    c.click(p.offers[1])
    local shown, hidden = 0, 0
    playUntil(c, w, function() return w.draft.open == 1 end, function(n)
      local plays = w.draft.open == 0 and w.status == "running"
      eq(f:IsVisible(), plays, ("wave %d, frame %d: shown exactly while the wave plays"):format(wave, n))
      if plays then
        shown = shown + 1
        eq(f:GetText(), words, "the pair's words")
      else
        hidden = hidden + 1
      end
      if n == 1 then
        local at = place(c, f, Board.frame)
        check(at.drop > 0 and at.drop <= 10 * at.s, ("wave %d: at the board's top edge, %.1f px down"):format(wave, at.drop))
        near(at.off, 0, "wave " .. wave .. ": centred on the board")
        near(at.px, FONT_PX * at.s, "wave " .. wave .. ": at full size on the default window")
      end
    end)
    eq(w.status, "running", "wave " .. wave .. ": the run goes on")
    check(w.wave >= wave and w.draft.n == wave, "wave " .. wave .. "'s draft")
    check(shown > 20, ("wave %d: shown for %d frames"):format(wave, shown))
    check(not f:IsVisible(), "wave " .. wave .. ": hidden under its draft")
    check(hidden >= 1, "wave " .. wave .. ": hidden once its draft opens")
  end
end, nil, 1)

test("run title: a pause and the run's end hide the title, a resume brings it back, and content without pairs shows none", function()
  local c, ans, w = startRun()
  local f = titleString(c, ans)
  c.click(ans.Panels.frames.draft.offers[1])
  c.advance(1, 0.15)
  check(f:IsVisible(), "shown while the first wave plays")
  ans.Driver.pause("user")
  c.frame(0.15)
  check(not f:IsVisible(), "hidden while paused")
  ans.Driver.unpause("user")
  c.frame(0.15)
  check(f:IsVisible(), "back once resumed")
  -- The tower down to 1 health: the first blow that lands ends the run,
  -- in a tick, as a lost run ends.
  local tower = w.towerSlot
  playUntil(c, w, function() return false end, function()
    if w.ent.hp[tower] > 1 then w.ent.hp[tower] = 1 end
  end)
  c.frame(0.15)
  eq(w.status, "lost", "the run lost")
  check(not f:IsVisible(), "hidden once the run is over")

  -- A one-pair copy of the Warrior's set declares no pairs: no title.
  local Content = ans.Content
  Content.sets.RT_PAIR3_WARRIOR = T.Balance.pairContent(Content.sets.WARRIOR, 3)
  local plain = ans.Sim.newRun({ seed = 1000 + 7919 * 3, keystone = 1, class = "RT_PAIR3_WARRIOR" })
  Content.sets.RT_PAIR3_WARRIOR = nil
  eq(plain.spec.pairN, 0, "content without pairs")
  ans.Driver.setWorld(plain)
  ans.Panels.refresh()
  c.click(ans.Panels.frames.draft.offers[1])
  local frames = 0
  playUntil(c, plain, function() return plain.draft.open == 1 end, function()
    if plain.draft.open == 0 then frames = frames + 1 end
    check(not f:IsVisible(), "no title on content without pairs")
  end)
  check(frames > 20, "the plain run's first wave played")
end, nil, 1)

test("run title: at the smallest window the font shrinks with the board and every pair's title fits on one line", function()
  local c, ans, w = startRun("smallest")
  local f = titleString(c, ans)
  local frame = c.env.KeystoneKeepFrame
  eq(frame:GetHeight(), frame.bounds[2], "the window at its smallest height")
  c.click(ans.Panels.frames.draft.offers[1])
  c.advance(1, 0.15)
  check(f:IsVisible(), "shown")
  local at = place(c, f, ans.Board.frame)
  check(at.side / at.s < REF, ("a board under the default side: %.1f"):format(at.side / at.s))
  local want = math.floor(FONT_PX * at.side / at.s / REF + 0.5)
  near(f.lineHeight, want, "the font shrunk with the board")
  local _, px, flags = f:GetFont()
  eq(px .. " " .. flags, want .. " " .. FONT_FLAGS, "still outlined")
  check(at.w < at.side and at.w > 0.9 * at.side, ("the title's width inside the board: %.1f of %.1f"):format(at.w, at.side))
  near(at.off, 0, "centred")
  -- Every pair's words in that font: the client's default font runs about
  -- 5 units a character at 10 px, in proportion to the font's size.
  local L = ans.L
  for pair = 1, w.spec.pairN do
    local words = L["PAIR_" .. pair]
    local width = #words * 5 * want / 10 * at.s
    check(width <= at.w + E, ("pair %d: %q about %.1f px in %.1f"):format(pair, words, width, at.w))
  end
end, nil, 1)

test("run title: every entity draws over it, and it steps under an end boss's strip while the strip shows", function()
  local c, ans, w = startRun()
  local Board = ans.Board
  local f = titleString(c, ans)
  c.click(ans.Panels.frames.draft.offers[1])
  playUntil(c, w, function()
    for i = 1, w.ent.count do
      if w.ent.alive[i] and w.ent.team[i] == Sim.World.TEAM_ENEMY then return true end
    end
    return false
  end)
  check(f:IsVisible(), "shown")
  -- The client draws a frame of a higher level over a lower one's
  -- regions, whatever their layers.
  local level, drawn = Board.frame:GetFrameLevel(), 0
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.kkId and c.under(r, Board.frame) and r:IsVisible() then
      check(r.parent ~= Board.frame and r.parent:GetFrameLevel() > level, "an entity on a frame over the board's")
      drawn = drawn + 1
    end
  end
  check(drawn >= 2, "the tower and an enemy drawn: " .. drawn)
  local top = place(c, f, Board.frame).drop

  -- An enemy flagged as an end boss puts the strip along the top edge.
  local boss
  for i = 1, w.ent.count do
    if w.ent.alive[i] and w.ent.team[i] == Sim.World.TEAM_ENEMY then boss = i end
  end
  local flags = w.ent.flags[boss]
  w.ent.flags[boss] = D.FLAG_BOSS
  Board.render(w, 1)
  local name = ans.L["ENEMY_" .. w.ent.kind[boss]]
  local line
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and c.under(r, Board.frame) and r:IsVisible() and (r:GetText() or ""):find(name, 1, true) then
      line = r
    end
  end
  check(line, "the strip's line names the boss")
  eq(line.lineHeight, STRIP_NAME_PX, "the strip's line font")
  local _, lb, _, lh = c.rect(line)
  local s = f:GetEffectiveScale()
  local lineBottom = lb + lh - STRIP_NAME_PX * s
  local _, tb, _, th = c.rect(f)
  check(tb + th < lineBottom - E, ("the title's top %.1f under the strip line's bottom %.1f"):format(tb + th, lineBottom))
  check(place(c, f, Board.frame).drop > top, "lower than without the strip")
  check(f:IsVisible(), "still shown")
  -- The boss gone, the title is back at the top.
  w.ent.flags[boss] = flags
  Board.render(w, 1)
  near(place(c, f, Board.frame).drop, top, "back at the top")
end, nil, 1)

test("run title: a steady frame makes no widget call for it, a resize sets its size once, and a line under it can anchor to it", function()
  local c, ans, w = startRun()
  local Board, Title = ans.Board, ans.RunTitle
  local f = titleString(c, ans)
  eq(Title.anchor(), nil, "nothing to anchor to while the title is hidden")
  c.click(ans.Panels.frames.draft.offers[1])
  c.advance(1, 0.15)
  check(f:IsVisible(), "shown")
  local at, scale = Title.anchor()
  eq(at, f, "a line under the title anchors to it")
  eq(scale, 1, "at full size")
  -- No step between the two renders: what the board shows stands still.
  Board.render(w, 1)
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  -- A board under the default side: the font set once, to the board's
  -- share, and the title still inside it.
  local side = REF * 0.8
  Board.frame:SetSize(side, side)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetFont, 1, "the font set once")
  near(f.lineHeight, math.floor(FONT_PX * 0.8 + 0.5), "the font at the board's share")
  local placed = place(c, f, Board.frame)
  check(placed.w < placed.side and placed.w > 0.9 * placed.side, "the title's width inside the board")
  at, scale = Title.anchor()
  near(scale, f.lineHeight / FONT_PX, "the anchor's scale follows the font")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on the next steady frame") end
end, nil, 1)
