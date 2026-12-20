local addonName, ns = ...

-- The run's threat (World.threatOf: the kind of enemy every wave from the
-- third brings more of), named as "Threat: <name>" in outlined orange
-- letters: on the starter draft under its title (UI/Panels.lua, which
-- reads its words and colour here), and through every wave on a line of
-- the board's own frame right under the run's title (UI/RunTitle.lua).
-- Intent, from the in-game review: one small white line on the starter
-- draft went unseen, and the threat is asked to stand out there and to
-- stay in sight during the waves.
--
-- The line attaches under the title through RunTitle.anchor and shows
-- only while the title shows, so it hides with it while the run waits
-- (paused, a draft open, the run over), on content without pairs, and
-- steps down with it under an end boss's strip. Its font (the client's
-- GameFontNormalOutline: 12 px, a dark outline) shrinks in the title's
-- proportion, through SetFont as the title's does, and it never takes
-- more than the board's width less SIDE_PAD a side, on one line. Every
-- widget call runs only when what it shows changes.

local RunThreat = {}
ns.RunThreat = RunThreat

-- Orange, apart from the title's gold and the white of most words.
RunThreat.RGB = { 1, 0.5, 0.1 }

local FONT = "GameFontNormalOutline"
local SIDE_PAD = 4
-- Between the title's bottom and the line's top.
local GAP = 1

local floor = math.floor

local text
local fontFile, fontPx, fontFlags
-- The run the words were read for (its content, pair and threat) and
-- the words, nil for a run without a threat.
local wordsSpec, wordsPair, wordsThreat, words
-- What the line shows (nil: hidden), its size in px, the board side its
-- width was set for, and the font string it hangs under.
local shownText, shownPx, shownSide, shownUnder

-- The locale id of world's threat words, THREAT_NAME_<id> and
-- THREAT_ANSWER_<id>: its pair's own (Content.pairLines) where the pair
-- words it its own way, else the threat's number. nil for a run without
-- a threat.
function RunThreat.idOf(world)
	local t = world.threat
	if not t or t <= 0 then
		return nil
	end
	local Content = ns.Content
	local lines = world.spec.pairN > 1 and Content and Content.pairLines and Content.pairLines[world.pair] or nil
	return lines and lines.threat and lines.threat[t] or tostring(t)
end

-- "Threat: <name>" for threat id id.
function RunThreat.line(id)
	local L = ns.L
	return string.format(L.THREAT_FMT, L["THREAT_NAME_" .. id])
end

function RunThreat.create(canvas, boardFrame)
	text = boardFrame:CreateFontString(nil, "OVERLAY", FONT)
	text:SetWordWrap(false)
	text:SetJustifyH("CENTER")
	local rgb = RunThreat.RGB
	text:SetTextColor(rgb[1], rgb[2], rgb[3])
	text:Hide()
	fontFile, fontPx, fontFlags = text:GetFont()
	shownText, shownPx, shownSide, shownUnder = nil, fontPx, nil, nil
	wordsSpec, wordsPair, wordsThreat, words = nil, nil, nil, nil
end

-- world's line, read again only for another run's content, pair or
-- threat.
local function wordsOf(world)
	if world.spec ~= wordsSpec or world.pair ~= wordsPair or world.threat ~= wordsThreat then
		wordsSpec, wordsPair, wordsThreat = world.spec, world.pair, world.threat
		local id = RunThreat.idOf(world)
		words = id and RunThreat.line(id) or nil
	end
	return words
end

local function hide()
	if shownText then
		text:Hide()
		shownText = nil
	end
end

function RunThreat.reset()
	if text then
		hide()
	end
end

-- After RunTitle.render, with its side and grow: the title's place and
-- visibility as of this frame.
function RunThreat.render(world, side, grow)
	if not text then
		return
	end
	local RunTitle = ns.RunTitle
	local under, scale
	if RunTitle then
		under, scale = RunTitle.anchor()
	end
	local line = under and wordsOf(world)
	if not line then
		hide()
		return
	end
	if under ~= shownUnder then
		text:SetPoint("TOP", under, "BOTTOM", 0, -GAP)
		shownUnder = under
	end
	if line ~= shownText then
		text:SetText(line)
		if not shownText then
			text:Show()
		end
		shownText = line
	end
	local px = scale < 1 and floor(fontPx * scale + 0.5) or fontPx
	if px ~= shownPx and fontFile then
		text:SetFont(fontFile, px, fontFlags)
		shownPx = px
	end
	if side ~= shownSide then
		text:SetWidth(side - 2 * SIDE_PAD)
		shownSide = side
	end
end
