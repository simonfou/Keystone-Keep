local addonName, ns = ...

-- The board's announcements, in a band along its bottom edge, under the
-- tower and the ring around it: a line when a wave starts ("Wave 7", from
-- the wave event, with the window title's own wave text) and a line when
-- an enemy whose look has a frame rank spawns, with its name from the
-- locale key ENEMY_<kind>: a lesser boss ("elite") in a large gold line, an
-- end boss ("boss") in a larger one. The wave event comes only from
-- content whose waves have alternatives; other content shows no wave line.
-- A name the locale lacks shows nothing, never the key.
--
-- Each line shows for a few seconds and fades out over its last part. The
-- lines stack: up to three show at once, each keeping its row while it
-- shows; a new line renews the same line where it shows (two enemies of
-- one kind, one line), or takes the highest free row, or, with every row
-- taken, the row closest to its end among those an earlier render took.
-- An event is kept until the next render, which shows it only if it still
-- holds: a wave line for the wave the world is on, a boss line for an
-- enemy standing on the board. Events kept for one render merge first: a
-- wave event replaces the one kept before it, a name kept twice is kept
-- once (for its latest enemy). With more lines holding at one render than
-- rows, the ones shown are end bosses' first, then lesser bosses', then
-- the wave's, earlier before later within a rank; the same order picks
-- what a full list of kept events drops. While the run waits (paused, a
-- draft open, the run over) no line shows, and the lines already shown
-- leave, as the ability rows do. A board reset clears them all.
--
-- The band scales with the board below its default side, so a small
-- window keeps it under the tower. Every widget call runs only when what
-- a row shows changes: a row's text and font when it takes a line, its
-- alpha while it fades.

local Announce = {}
ns.Announce = Announce

local ROWS = 3
local ROW_HEIGHT = 24
local BOTTOM_PAD = 6
-- Levels over the canvas: the band's lines draw over the ability rows
-- (UI/Labels.lua, one level lower) and under the window's overlay, ten
-- levels over the board.
local LEVEL_LIFT = 4
-- The board's side at the default window (Board's REF_SIDE): at this side
-- and above the band keeps its size, below it scales down, at least to
-- MIN_SCALE.
local REF_SIDE = 251
local MIN_SCALE = 0.5
local PENDING_MAX = 8
-- Which line goes first when they do not all fit.
local PRIORITY = { wave = 1, elite = 2, boss = 3 }
local TEAM_KEEP = 1

-- What a line of each rank shows: its font (white or gold, both 16 px),
-- its scale over the row's (an end boss's line is 20 px), how long it
-- shows and how long its fade lasts, in seconds.
local STYLES = {
	wave = { font = "GameFontHighlightLarge", scale = 1, seconds = 2, fade = 0.6 },
	elite = { font = "GameFontNormalLarge", scale = 1, seconds = 2.5, fade = 0.8 },
	boss = { font = "GameFontNormalLarge", scale = 1.25, seconds = 3, fade = 1 },
}
Announce.STYLES = STYLES
local RANKS = { "wave", "elite", "boss" }

local holder
local rowFrame, rowFont = {}, {}
-- The rank a row shows (nil: free), its text, when it hides and its
-- alpha, as last set.
local rowRank, rowText, rowEnd, rowAlpha = {}, {}, {}, {}
-- The render that took each row, by renderN.
local rowTaken = {}
local renderN = 0
local busy = 0
local scaled, scaledSide

-- The lines drained since the last render: rank, the wave number or the
-- enemy's id, and the text.
local pendRank, pendKey, pendText = {}, {}, {}
local pendingN = 0

function Announce.create(parent)
	holder = CreateFrame("Frame", nil, parent)
	holder:SetAllPoints(parent)
	holder:SetFrameLevel(parent:GetFrameLevel() + LEVEL_LIFT)
	for k = 1, ROWS do
		local f = CreateFrame("Frame", nil, holder)
		f:SetSize(1, ROW_HEIGHT)
		f:SetPoint("CENTER", holder, "BOTTOM", 0, BOTTOM_PAD + ROW_HEIGHT / 2 + (ROWS - k) * ROW_HEIGHT)
		local fonts = {}
		for _, rank in ipairs(RANKS) do
			local style, on = STYLES[rank], f
			if style.scale ~= 1 then
				on = CreateFrame("Frame", nil, f)
				on:SetSize(1, 1)
				on:SetPoint("CENTER", f, "CENTER", 0, 0)
				on:SetScale(style.scale)
			end
			local text = on:CreateFontString(nil, "OVERLAY", style.font)
			text:SetPoint("CENTER", on, "CENTER", 0, 0)
			text:Hide()
			text.kkRank = rank
			fonts[rank] = text
		end
		rowFrame[k], rowFont[k] = f, fonts
	end
	scaled, scaledSide = 1, nil
end

local function freeRow(k)
	local rank = rowRank[k]
	if rank then
		rowFont[k][rank]:Hide()
		rowRank[k], rowEnd[k] = nil, nil
		busy = busy - 1
	end
end

local function clear()
	for k = 1, #rowFrame do
		freeRow(k)
	end
	pendingN = 0
end

function Announce.reset()
	clear()
end

-- The text of wave n, as the window's title shows it; nil without the
-- locale's format.
function Announce.waveText(n)
	local L = ns.L
	local fmt = L and rawget(L, "WAVE_FMT")
	if type(fmt) ~= "string" or not n then
		return nil
	end
	return string.format(fmt, n)
end

-- Removes kept event i, keeping the others' order.
local function unpend(i)
	for j = i, pendingN - 1 do
		pendRank[j], pendKey[j], pendText[j] = pendRank[j + 1], pendKey[j + 1], pendText[j + 1]
	end
	pendRank[pendingN], pendKey[pendingN], pendText[pendingN] = nil, nil, nil
	pendingN = pendingN - 1
end

-- The kept event that goes first: the latest of the lowest priority.
local function weakest()
	local pick
	for i = 1, pendingN do
		if not pick or PRIORITY[pendRank[i]] <= PRIORITY[pendRank[pick]] then
			pick = i
		end
	end
	return pick
end

local function push(rank, key, text)
	for i = 1, pendingN do
		if pendRank[i] == rank and (rank == "wave" or pendText[i] == text) then
			unpend(i)
			break
		end
	end
	if pendingN >= PENDING_MAX then
		local i = weakest()
		if PRIORITY[pendRank[i]] >= PRIORITY[rank] then
			return
		end
		unpend(i)
	end
	pendingN = pendingN + 1
	pendRank[pendingN], pendKey[pendingN], pendText[pendingN] = rank, key, text
end

function Announce.onEvent(kind, a, b, x, y, v)
	if kind == "wave" then
		local text = Announce.waveText(a)
		if text then
			push("wave", a, text)
		end
	elseif kind == "spawn" then
		local content = ns.Content
		local visual = content and content.visual
		local look = visual and b and visual[b]
		local rank = look and look.frame
		if rank == "elite" or rank == "boss" then
			-- Read raw: a key the locale lacks is no name.
			local L = ns.L
			local name = L and rawget(L, "ENEMY_" .. b)
			if type(name) == "string" and name ~= "" then
				push(rank, a, name)
			end
		end
	end
end

-- Shows a line of rank: it renews the same line where one shows, or
-- takes the highest free row, or the row closest to its end among those
-- an earlier render took.
local function show(rank, text, now)
	local pick
	for k = 1, ROWS do
		if rowRank[k] == rank and rowText[k] == text then
			pick = k
			break
		end
	end
	if not pick then
		for k = 1, ROWS do
			if not rowRank[k] then
				pick = k
				break
			end
		end
	end
	if not pick then
		for k = 1, ROWS do
			if rowTaken[k] ~= renderN and (not pick or rowEnd[k] < rowEnd[pick]) then
				pick = k
			end
		end
	end
	local k = pick
	rowTaken[k] = renderN
	local font = rowFont[k][rank]
	local was = rowRank[k]
	if was ~= rank then
		if was then
			rowFont[k][was]:Hide()
		else
			busy = busy + 1
		end
		font:Show()
		rowRank[k] = rank
		rowText[k] = nil
	end
	if rowText[k] ~= text then
		font:SetText(text)
		rowText[k] = text
	end
	rowEnd[k] = now + STYLES[rank].seconds
	if rowAlpha[k] ~= 1 then
		rowFrame[k]:SetAlpha(1)
		rowAlpha[k] = 1
	end
end

-- Whether the enemy of id stands on world's board.
local function standing(world, id)
	local ent = world.ent
	local alive, ids, teams = ent.alive, ent.id, ent.team
	for i = 1, ent.count do
		if ids[i] == id and alive[i] then
			return not (teams and teams[i] == TEAM_KEEP)
		end
	end
	return false
end

-- Shows the drained lines that still hold, oldest first; with more than
-- the rows, the weakest are dropped first.
local function commit(world, now)
	for i = pendingN, 1, -1 do
		local rank, key = pendRank[i], pendKey[i]
		local holds
		if rank == "wave" then
			holds = world.wave == nil or world.wave == key
		else
			holds = standing(world, key)
		end
		if not holds then
			unpend(i)
		end
	end
	while pendingN > ROWS do
		unpend(weakest())
	end
	renderN = renderN + 1
	for i = 1, pendingN do
		show(pendRank[i], pendText[i], now)
	end
	pendingN = 0
end

-- side is the board's side.
function Announce.render(world, now, side)
	if not holder then
		return
	end
	local Driver = ns.Driver
	local idle = (world.status and world.status ~= "running") or (world.draft and world.draft.open == 1)
		or (Driver and Driver.isPaused and Driver.isPaused())
	if idle then
		if busy > 0 or pendingN > 0 then
			clear()
		end
		return
	end
	if pendingN > 0 then
		commit(world, now)
	end
	if busy == 0 then
		return
	end
	if side ~= scaledSide then
		local s = side / REF_SIDE
		if s > 1 then
			s = 1
		elseif s < MIN_SCALE then
			s = MIN_SCALE
		end
		if s ~= scaled then
			holder:SetScale(s)
			scaled = s
		end
		scaledSide = side
	end
	for k = 1, ROWS do
		local rank = rowRank[k]
		if rank then
			local left = rowEnd[k] - now
			local fade = STYLES[rank].fade
			if left <= 0 then
				freeRow(k)
			elseif left < fade then
				local a = left / fade
				if rowAlpha[k] ~= a then
					rowFrame[k]:SetAlpha(a)
					rowAlpha[k] = a
				end
			end
		end
	end
end

-- What each row shows, top down, for the tests: { rank, text, alpha } or
-- false.
function Announce.rows()
	local out = {}
	for k = 1, ROWS do
		if rowRank[k] then
			out[k] = { rank = rowRank[k], text = rowText[k], alpha = rowAlpha[k] }
		else
			out[k] = false
		end
	end
	return out
end
