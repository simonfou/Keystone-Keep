local addonName, ns = ...

-- The run's title along the board's top edge: in content that draws
-- family pairs, the words that name the run's pair (Content.pairLines,
-- the starter draft's own title), so the run tells which families it
-- fights through every wave, not only on the starter draft. It shows
-- while the run plays and hides while it waits (paused, a draft open,
-- the run over), when the window's overlay covers the board. Content
-- without pairs, or a pair without words, shows none.
--
-- Its letters are outlined (the client's GameFontNormalLargeOutline:
-- gold, 16 px, a dark outline and shadow), so they stand out from the
-- floor and from the tokens that cross them. The title is a font string
-- of the board's own frame, which every entity's frame draws over: an
-- enemy walking in at the top edge is never hidden under it.
--
-- Below the board's default side the font shrinks with the board, at
-- least to MIN_SCALE, and the title never takes more than the board's
-- width less SIDE_PAD a side, on one line: a longer one is cut short.
-- Not every client gives a font string a scale of its own, so the size
-- goes through SetFont, with the font object's own file and flags; at
-- full size the font object's font stays as it is. While an end boss's
-- strip shows along the top edge (UI/Bars.lua), the title steps down
-- under it. Every widget call runs only when what it shows changes.
--
-- A line under the title (the run's threat, for one) attaches through
-- RunTitle.anchor and follows the title's rules by showing only while it
-- answers.

local RunTitle = {}
ns.RunTitle = RunTitle

local FONT = "GameFontNormalLargeOutline"
local TOP_PAD = 6
local SIDE_PAD = 4
-- Between the end boss's strip and the title under it.
local STRIP_GAP = 3
local MIN_SCALE = 0.5

local floor = math.floor

local board, text
-- The font object's font: file, size in px and flags.
local fontFile, fontPx, fontFlags
-- What the title shows (nil: hidden), its size in px, the board side its
-- width was set for, and its offset down from the board's top edge.
local shownText, shownPx, shownSide, shownDrop

function RunTitle.create(canvas, boardFrame)
	board = boardFrame
	text = board:CreateFontString(nil, "OVERLAY", FONT)
	text:SetWordWrap(false)
	text:SetJustifyH("CENTER")
	text:Hide()
	fontFile, fontPx, fontFlags = text:GetFont()
	shownText, shownPx, shownSide, shownDrop = nil, fontPx, nil, nil
end

-- The title's words for world, or nil when it has none or while its run
-- waits.
local function titleOf(world)
	local spec = world.spec
	if not spec or not spec.pairN or spec.pairN <= 1 or not world.pair then
		return nil
	end
	if world.status ~= "running" or not world.draft or world.draft.open == 1 then
		return nil
	end
	local Driver = ns.Driver
	if Driver and Driver.isPaused() then
		return nil
	end
	local Content, L = ns.Content, ns.L
	local lines = Content and Content.pairLines and Content.pairLines[world.pair]
	-- Read raw: a key the locale lacks is no title.
	local words = lines and L and rawget(L, lines.title)
	if type(words) ~= "string" or words == "" then
		return nil
	end
	return words
end

local function hide()
	if shownText then
		text:Hide()
		shownText = nil
	end
end

function RunTitle.reset()
	if text then
		hide()
	end
end

-- side is the board's side, grow that side over the board's side at the
-- default window.
function RunTitle.render(world, side, grow)
	if not text then
		return
	end
	local words = titleOf(world)
	if not words then
		hide()
		return
	end
	if words ~= shownText then
		text:SetText(words)
		if not shownText then
			text:Show()
		end
		shownText = words
	end
	if side ~= shownSide then
		local s = grow
		if s > 1 then
			s = 1
		elseif s < MIN_SCALE then
			s = MIN_SCALE
		end
		local px = s < 1 and floor(fontPx * s + 0.5) or fontPx
		if px ~= shownPx and fontFile then
			text:SetFont(fontFile, px, fontFlags)
			shownPx = px
		end
		text:SetWidth(side - 2 * SIDE_PAD)
		shownSide = side
	end
	local Bars = ns.Bars
	local strip = Bars and Bars.stripBottom and Bars.stripBottom()
	local drop = strip and strip + STRIP_GAP or TOP_PAD
	if drop ~= shownDrop then
		text:SetPoint("TOP", board, "TOP", 0, -drop)
		shownDrop = drop
	end
end

-- The font string a line under the title anchors its TOP to (at its
-- BOTTOM), and the title's size over its full size, which that line's
-- own font may follow; nil while the title is hidden. As of the last
-- render.
function RunTitle.anchor()
	if not shownText then
		return nil
	end
	return text, shownPx / fontPx
end
