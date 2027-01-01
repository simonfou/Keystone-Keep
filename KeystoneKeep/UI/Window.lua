local addonName, ns = ...

-- The game window: title bar, letterboxed arena, HUD line and the overlay
-- that holds the pause menu, the end screen and the panels (run setup,
-- talents, the draft). Strata LOW so Blizzard's panels and dialogs draw
-- above it; keyboard input is never enabled, so typing, casting and Escape
-- keep their usual jobs. A left or right click on the board drops the
-- placeable.
--
-- The placeable's wait shows twice: the status line's words, and its icon
-- (its tree node's) in the board's bottom right corner, in colour with a
-- gold edge when ready, grey with a dark part and the seconds while it
-- waits. The icon takes no mouse, so a click on it lands on the board. It
-- shows while the run is running and owns the placeable.
--
-- A shown overlay always holds the menu or one panel with a button that
-- works: switching shows the new content before it hides the old, and a
-- Lua error while Window.refresh builds the content or the HUD gives way
-- to a fallback menu, then reaches the client's error handler. When the
-- fallback cannot draw either, the overlay hides and the title bar's
-- button pauses and resumes the run.
--
-- On Forever, a gear left of that button opens the options panel over
-- whatever the overlay held: the brag's, the version notice's and the
-- combat fade's settings, the same ones the game's settings panel shows.
--
-- The run's keystone affixes show as their icons (Content.affixIcon) at
-- the title's right end, before the buttons, where the window is wide
-- enough to leave the whole title (TITLE_ROOM), and the title bar's
-- tooltip lists each one's name and rule; the tower's health bar carries
-- Mortal Wound's icon and stack count while its stacks stand. Each is set
-- only when what it shows changes (another run or level, another count,
-- a resize across the width they need), never on a frame that changes
-- nothing.

local Window = {}
ns.Window = Window

local floor, min, max, ceil = math.floor, math.min, math.max, math.ceil

local TITLE_H = 22
local HUD_H = 30
local PAD = 4
-- The HUD along the bottom edge: the tower's health bar from the left,
-- the ultimate's button from the right, the status line between them.
-- The bar takes 30% of the window's width between its least and most.
local HP_LEFT, HP_MIN_W, HP_MAX_W = PAD + 2, 50, 72
local ULT_W, ULT_RIGHT = 112, 20
local STATUS_GAP_L, STATUS_GAP_R = 8, 4
-- The narrowest window: the bar at its least and the button, with the
-- status line 0 wide between them.
local HUD_MIN_W = HP_LEFT + HP_MIN_W + STATUS_GAP_L + STATUS_GAP_R + ULT_W + ULT_RIGHT
-- A window never resized opens DEFAULT_SHARE of the screen high, or, where
-- that is under DEFAULT_HEIGHT units, up to TALL_SHARE: on a small screen
-- the menu needs the room for the hero's figure at its usual text size.
local DEFAULT_SHARE = 0.40
local TALL_SHARE, DEFAULT_HEIGHT = 0.47, 480
local MIN_SHARE = 0.25
local MAX_SHARE = 0.75
local DEFAULT_X = 40
local DEFAULT_Y_SHARE = 0.05
-- The menus' block: the title and the hint over up to four buttons, scaled
-- down as one so that every button stays on the board, MENU_MARGIN from
-- its edges. The text sits above the first button and grows upward.
local BUTTON_W = 130
local BUTTON_H = 22
local BUTTON_GAP = 6
local MENU_BUTTONS = 5
local MENU_TEXT = 72
local MENU_W = 160
local MENU_H = MENU_TEXT + MENU_BUTTONS * BUTTON_H + (MENU_BUTTONS - 1) * BUTTON_GAP
local MENU_MARGIN = 6
local MIN_MENU_SCALE = 0.1
local HINT_W = 320
-- The title bar's gear: Forever's own settings icon (the raid frame
-- manager's), or the gear item icon, FileDataID 134063, on a client
-- without that atlas.
local GEAR = TITLE_H - 4
local GEAR_ATLAS = "GM-icon-settings"
local GEAR_HOVER_ATLAS = "GM-icon-settings-hover"
local GEAR_ICON = 134063
-- The title bar, left to right: the title from TITLE_X; the run's affix
-- icons, AFFIX_GAP apart, the last one TITLE_GAP short of the buttons;
-- the gear, GEAR_GAP short of Pause; Pause, PAUSE_GAP short of the close
-- button, which stands CLOSE_OUT past the bar's right edge. The title
-- ends TITLE_GAP short of the first icon, or of the buttons while none
-- shows.
local TITLE_X = 8
local AFFIX_ICON = TITLE_H - 6
local AFFIX_GAP = 2
local TITLE_GAP = 4
local GEAR_GAP = 4
local PAUSE_W = 60
local PAUSE_GAP = 2
local CLOSE_OUT = 1
-- The room the icons leave the title, or none shows: the widest run
-- title, "+99   Wave 20/20", is 102.6 units in the game's own font at
-- GameFontNormal's size (12). A window of default size on a 768-unit
-- tall screen keeps that beside one icon on Forever, so a longer list
-- waits for a wider window; the title's tooltip lists them at any width.
local TITLE_ROOM = 103
-- Every icon in this file is trimmed of its border by ICON_TRIM a side.
local ICON_TRIM = 0.08
-- Mortal Wound's icon at the health bar's right end, standing WOUND_OUT
-- past it into the status line's gap: the health's text keeps the bar
-- less the rest, room at the bar's widest for "2500 / 2500" (61 units in
-- the game's font at its size, 10), and the status line keeps a gap.
local WOUND_ICON, WOUND_OUT = 14, 4
-- The placeable's icon: PLACE_IN units in from the board's bottom right
-- corner, its side PLACE_SHARE of the board's between PLACE_MIN and
-- PLACE_MAX. PLACE_LIFT frame levels over the board draw it over the
-- enemies and the board's effects and under the overlay, which stands 10
-- over.
local PLACE_SHARE, PLACE_MIN, PLACE_MAX = 0.075, 20, 32
local PLACE_IN, PLACE_LIFT = 6, 9
-- The seconds' size in px as a share of the icon's side, up to the font's
-- own: at the smallest side three digits still fit.
local PLACE_TEXT = 0.55
local PLACE_DARK = 0.6
-- The dark part moves in this many steps of the whole wait.
local PLACE_STEPS = 100

local ANCHORS = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true,
	LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local frame, area, board, overlay, menu
local titleBar, titleText, pauseButton, gearButton
-- The buttons' leftmost, which the title and its affix icons end before,
-- and how far its left edge stands from the bar's right one.
local titleEnd, buttonsW
-- The affix icons' textures, made as a run first needs them; the spec
-- and level whose affixes they show, those affixes, and how many icons
-- show (all of them, or none).
local affixIcons = {}
local affixSpec, affixLevel, affixList, affixN = nil, nil, nil, 0
local affixShown = 0
local showAffixes
local overlayTitle, overlayHint
local overlayButtons = {}
local hpBack, hpFill, hpText, statusText, ultButton
-- Mortal Wound's icon and count on the health bar, and the count shown
-- (0: none).
local woundIcon, woundCount
local woundShown = 0
-- The placeable's icon and its parts, the number's font (file, size, flags),
-- and what they show, so that a widget changes only when that does: the
-- side, the px, the spec whose texture is set, whether it shows and waits,
-- the dark share and the seconds.
local placeIcon, placeArt, placeGold, placeShade, placeNumber
local placeFont, placeFontPx, placeFontFlags
local placeSide, placePx, placeSpec, placeTexture
local placeShown, placeWaiting = false, nil
local placeShare, placeSeconds = 0, nil
-- The question asked before a click that would lose the run in progress:
-- the action's label, the action and the run it would lose. Never saved;
-- any other click, hiding the window, combat or a resume drops it.
local confirm
-- The message of the last error Window.refresh caught, for /kk state.
local lastError
-- True while the fallback menu pauses the run: the refresh that pause
-- sets off does nothing.
local inFallback = false
-- The time the fallback menu came up, nil while it is not shown: its
-- Abandon run takes no click for FALLBACK_LOCK seconds, so the second
-- click of a double click on the menu it replaced drops no run.
local fallbackSince
local FALLBACK_LOCK = 0.5
-- True after a refresh whose fallback failed too: the title bar's button
-- then resumes a paused run as well as pausing a running one.
local stuck = false
-- True once Window.create has built every part.
local built = false
-- True while the window follows the cursor, moved or sized.
local held = false
-- The stack of the error the guard below last caught, when the client
-- gives one.
local caughtStack

Window.mainMenu = false
-- The menu panel shown while the main menu is open: a section's id (see
-- UI/Menu.lua); nil means the home, "setup". Never saved.
Window.screen = nil
-- True while the options panel the gear opened shows over whatever the
-- overlay holds otherwise. Never saved; hiding the window, combat, starting
-- a run or the fallback menu closes it.
Window.options = false

local function round(v)
	return floor(v + 0.5)
end

local function uiHeight()
	return UIParent:GetHeight()
end

-- Width that makes the arena area about square (PAD narrower than tall)
-- for a given window height.
local function widthFor(height)
	return height - TITLE_H - HUD_H + PAD
end

local function bounds()
	local h = uiHeight()
	local minH, maxH = h * MIN_SHARE, h * MAX_SHARE
	return max(HUD_MIN_W, widthFor(minH) * 0.8), minH, max(HUD_MIN_W, widthFor(maxH) * 1.25), maxH
end

local function defaults()
	local screen = uiHeight()
	local h = round(max(screen * DEFAULT_SHARE, min(screen * TALL_SHARE, DEFAULT_HEIGHT)))
	return {
		point = "LEFT",
		relPoint = "LEFT",
		x = DEFAULT_X,
		y = round(uiHeight() * DEFAULT_Y_SHARE),
		w = round(widthFor(h)),
		h = h,
	}
end

local function validGeometry(g)
	return type(g) == "table"
		and ANCHORS[g.point] and ANCHORS[g.relPoint]
		and type(g.x) == "number" and type(g.y) == "number"
		and type(g.w) == "number" and type(g.h) == "number"
end

local function applyGeometry(g)
	local minW, minH, maxW, maxH = bounds()
	frame:SetResizeBounds(minW, minH, maxW, maxH)
	frame:ClearAllPoints()
	frame:SetPoint(g.point, UIParent, g.relPoint, g.x, g.y)
	frame:SetSize(max(minW, min(maxW, g.w)), max(minH, min(maxH, g.h)))
end

local function saveGeometry()
	local point, _, relPoint, x, y = frame:GetPoint(1)
	if not point then
		return
	end
	ns.db.window = {
		point = point,
		relPoint = relPoint,
		x = round(x),
		y = round(y),
		w = round(frame:GetWidth()),
		h = round(frame:GetHeight()),
	}
end

-- Ends the move or resize in progress, if there is one, and saves the
-- place it leaves the window in. A hidden frame gets no OnDragStop and no
-- OnMouseUp, nor may one that gave up the mouse, so the window's OnHide and
-- the combat fade end it as well: the window would go on following the
-- cursor with no button held.
local function letGo()
	if not held then
		return
	end
	held = false
	frame:StopMovingOrSizing()
	saveGeometry()
end

function Window.restoreGeometry()
	if not frame then
		return
	end
	local g = ns.db and ns.db.window
	if validGeometry(g) then
		applyGeometry(g)
	else
		applyGeometry(defaults())
	end
end

function Window.resetGeometry()
	if ns.db then
		ns.db.window = nil
	end
	if frame then
		applyGeometry(defaults())
	end
end

local function makeButton(parent, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	return b
end

local function setShown(region, on)
	if on then
		region:Show()
	else
		region:Hide()
	end
end

local function sizePlaceIcon(boardSide)
	local side = floor(max(PLACE_MIN, min(PLACE_MAX, boardSide * PLACE_SHARE)) + 0.5)
	if side == placeSide then
		return
	end
	placeSide = side
	placeIcon:SetSize(side, side)
	placeShade:SetHeight(side * placeShare)
	local px = min(placeFontPx, floor(side * PLACE_TEXT))
	if px ~= placePx and placeFont then
		placeNumber:SetFont(placeFont, px, placeFontFlags)
		placePx = px
	end
end

local function layoutBoard()
	local w, h = area:GetWidth(), area:GetHeight()
	local side = max(1, min(w, h))
	board:SetSize(side, side)
	if placeIcon then
		sizePlaceIcon(side)
	end
	ns.Panels.layout(w, h)
	if menu then
		local scale = max(MIN_MENU_SCALE, min(1, (side - 2 * MENU_MARGIN) / MENU_W, (side - 2 * MENU_MARGIN) / MENU_H))
		menu:SetScale(scale)
		overlayHint:SetWidth(max(MENU_W, min(HINT_W, side / scale - 40)))
	end
	if hpBack then
		-- Never so wide that the status line's width goes below 0.
		local fw = frame:GetWidth()
		hpBack:SetWidth(max(HP_MIN_W, min(HP_MAX_W, floor(fw * 0.3), floor(fw - HUD_MIN_W + HP_MIN_W))))
	end
	if titleBar then
		showAffixes(affixSpec, affixLevel)
	end
	ns.Driver.markDirty()
end

-- Whether the window offers the options panel: the settings it holds
-- exist on Forever only.
function Window.hasOptions()
	return ns.Brag ~= nil and ns.Brag.enabled()
end

local function buildGear(bar)
	gearButton = CreateFrame("Button", nil, bar)
	gearButton:SetSize(GEAR, GEAR)
	gearButton:SetPoint("RIGHT", pauseButton, "LEFT", -GEAR_GAP, 0)
	local icon = gearButton:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(gearButton)
	if ns.Api.setAtlas(icon, GEAR_ATLAS) then
		local glow = gearButton:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints(gearButton)
		if not ns.Api.setAtlas(glow, GEAR_HOVER_ATLAS) then
			glow:Hide()
		end
	else
		icon:SetTexture(GEAR_ICON)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		gearButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	end
	gearButton:SetScript("OnClick", function()
		Window.toggleOptions()
	end)
	gearButton:SetScript("OnEnter", function(self)
		ns.Api.showTooltip(self, ns.L.OPTIONS, {})
	end)
	gearButton:SetScript("OnLeave", function(self)
		ns.Api.hideTooltip(self)
	end)
end

local function buildTitleBar()
	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	bar:SetHeight(TITLE_H)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		frame:StartMoving()
		held = true
	end)
	bar:SetScript("OnDragStop", letGo)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(bar)
	bg:SetColorTexture(0.18, 0.16, 0.12, 1)

	titleBar = bar
	titleText = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	titleText:SetPoint("LEFT", bar, "LEFT", TITLE_X, 0)
	-- The title's tooltip: the run's affixes, while it has any.
	bar:SetScript("OnEnter", function(self)
		local world = ns.Driver.getWorld()
		if not world then
			return
		end
		local lines = {}
		for i, text in ipairs(ns.Main.affixTipLines(world.spec, world.header.keystone)) do
			lines[i] = { text = text, r = 1, g = 1, b = 1 }
		end
		if #lines > 0 then
			ns.Api.showTooltip(self, ns.L.AFFIXES, lines)
		end
	end)
	bar:SetScript("OnLeave", function(self)
		ns.Api.hideTooltip(self)
	end)

	local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton")
	close:SetSize(TITLE_H + 2, TITLE_H + 2)
	close:SetPoint("RIGHT", bar, "RIGHT", CLOSE_OUT, 0)
	close:SetScript("OnClick", function()
		Window.hide()
	end)

	pauseButton = makeButton(bar, PAUSE_W)
	pauseButton:SetHeight(TITLE_H - 4)
	pauseButton:SetPoint("RIGHT", close, "LEFT", -PAUSE_GAP, 0)
	pauseButton:SetScript("OnClick", function()
		if stuck and ns.Driver.pauses.user then
			ns.Driver.unpause("user")
		else
			ns.Driver.pause("user")
		end
	end)

	-- The title ends where the buttons begin, or the affix icons before
	-- them; the client cuts a longer one short.
	local rightmost = pauseButton
	buttonsW = TITLE_H + 2 - CLOSE_OUT + PAUSE_GAP + PAUSE_W
	if Window.hasOptions() then
		buildGear(bar)
		rightmost = gearButton
		buttonsW = buttonsW + GEAR_GAP + GEAR
	end
	titleEnd = rightmost
	titleText:SetPoint("RIGHT", rightmost, "LEFT", -TITLE_GAP, 0)
	titleText:SetJustifyH("LEFT")
	titleText:SetWordWrap(false)
end

-- Shows the icons of the affixes active at level k of spec (none for a
-- nil spec) at the title's right end, the title ending before them; none
-- where they would leave the title less than TITLE_ROOM. Asked with the
-- HUD and as the window resizes, so a paused run's icons follow too.
function showAffixes(spec, k)
	local fresh = spec ~= affixSpec or k ~= affixLevel
	if fresh then
		affixSpec, affixLevel, affixList, affixN = spec, k, nil, 0
		if spec then
			affixList, affixN = ns.Sim.affixesAt(spec, k)
		end
	end
	local n = affixN
	local step = AFFIX_ICON + AFFIX_GAP
	if n > 0 and titleBar:GetWidth() < TITLE_X + TITLE_ROOM + TITLE_GAP + n * step - AFFIX_GAP + TITLE_GAP + buttonsW then
		n = 0
	end
	if not fresh and n == affixShown then
		return
	end
	local list, icons = affixList, ns.Content.affixIcon
	for i = 1, n do
		local t = affixIcons[i]
		if not t then
			t = titleBar:CreateTexture(nil, "ARTWORK")
			t:SetSize(AFFIX_ICON, AFFIX_ICON)
			t:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
			affixIcons[i] = t
		end
		t:SetTexture(icons[list[i].id])
		t:SetPoint("RIGHT", titleEnd, "LEFT", -TITLE_GAP - (n - i) * step, 0)
		t:Show()
	end
	for i = n + 1, affixShown do
		affixIcons[i]:Hide()
	end
	if (n > 0) ~= (affixShown > 0) then
		if n > 0 then
			titleText:SetPoint("RIGHT", affixIcons[1], "LEFT", -TITLE_GAP, 0)
		else
			titleText:SetPoint("RIGHT", titleEnd, "LEFT", -TITLE_GAP, 0)
		end
	end
	affixShown = n
end

-- Shows the icon of spec's Mortal Wound on the health bar with count
-- stacks, or hides it at 0, the health's text centred in what the icon
-- leaves.
local function showWound(count, spec)
	if count == woundShown then
		return
	end
	if count > 0 then
		if woundShown == 0 then
			local wound = ns.Sim.Defs.AFFIX_WOUND
			for i = 1, spec.affixN do
				local a = spec.affixes[i]
				if a.kind == wound then
					woundIcon:SetTexture(ns.Content.affixIcon[a.id])
				end
			end
			woundIcon:Show()
			woundCount:Show()
			hpText:SetPoint("CENTER", hpBack, "CENTER", -(WOUND_ICON - WOUND_OUT) / 2, 0)
		end
		woundCount:SetText(tostring(count))
	else
		woundIcon:Hide()
		woundCount:Hide()
		hpText:SetPoint("CENTER", hpBack, "CENTER", 0, 0)
	end
	woundShown = count
end

local function buildHud()
	hpBack = frame:CreateTexture(nil, "ARTWORK")
	hpBack:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", HP_LEFT, PAD + 4)
	hpBack:SetSize(HP_MAX_W, HUD_H - 14)
	hpBack:SetColorTexture(0.25, 0.05, 0.05, 1)

	hpFill = frame:CreateTexture(nil, "ARTWORK", nil, 1)
	hpFill:SetPoint("TOPLEFT", hpBack, "TOPLEFT", 0, 0)
	hpFill:SetPoint("BOTTOMLEFT", hpBack, "BOTTOMLEFT", 0, 0)
	hpFill:SetWidth(HP_MAX_W)
	hpFill:SetColorTexture(0.2, 0.75, 0.25, 1)

	hpText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hpText:SetPoint("CENTER", hpBack, "CENTER", 0, 0)

	woundIcon = frame:CreateTexture(nil, "ARTWORK", nil, 2)
	woundIcon:SetSize(WOUND_ICON, WOUND_ICON)
	woundIcon:SetPoint("RIGHT", hpBack, "RIGHT", WOUND_OUT, 0)
	woundIcon:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
	woundIcon:Hide()
	woundCount = frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	woundCount:SetPoint("BOTTOMRIGHT", woundIcon, "BOTTOMRIGHT", 0, -1)
	woundCount:Hide()

	ultButton = makeButton(frame, ULT_W)
	ultButton:SetHeight(HUD_H - 10)
	ultButton:SetNormalFontObject("GameFontNormalSmall")
	ultButton:SetHighlightFontObject("GameFontHighlightSmall")
	ultButton:SetDisabledFontObject("GameFontDisableSmall")
	ultButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -ULT_RIGHT, PAD + 1)
	ultButton:SetScript("OnClick", function()
		Window.fireUltimate()
	end)
	ultButton:Hide()

	statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("LEFT", hpBack, "RIGHT", STATUS_GAP_L, 0)
	statusText:SetPoint("RIGHT", ultButton, "LEFT", -STATUS_GAP_R, 0)
	statusText:SetJustifyH("LEFT")
	statusText:SetWordWrap(false)

	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function()
		frame:StartSizing("BOTTOMRIGHT")
		held = true
	end)
	grip:SetScript("OnMouseUp", letGo)
end

local function buildPlaceIcon()
	placeIcon = CreateFrame("Frame", nil, board)
	placeIcon:SetPoint("BOTTOMRIGHT", board, "BOTTOMRIGHT", -PLACE_IN, PLACE_IN)
	placeIcon:SetFrameLevel(board:GetFrameLevel() + PLACE_LIFT)
	placeIcon:Hide()
	-- A gold edge outside a black one, as on the tower's state badge.
	placeGold = placeIcon:CreateTexture(nil, "BACKGROUND", nil, 0)
	placeGold:SetPoint("TOPLEFT", placeIcon, "TOPLEFT", -2, 2)
	placeGold:SetPoint("BOTTOMRIGHT", placeIcon, "BOTTOMRIGHT", 2, -2)
	placeGold:SetColorTexture(1, 0.82, 0.25, 1)
	local black = placeIcon:CreateTexture(nil, "BACKGROUND", nil, 1)
	black:SetPoint("TOPLEFT", placeIcon, "TOPLEFT", -1, 1)
	black:SetPoint("BOTTOMRIGHT", placeIcon, "BOTTOMRIGHT", 1, -1)
	black:SetColorTexture(0, 0, 0, 1)
	placeArt = placeIcon:CreateTexture(nil, "ARTWORK")
	placeArt:SetAllPoints(placeIcon)
	placeArt:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
	placeShade = placeIcon:CreateTexture(nil, "ARTWORK", nil, 1)
	placeShade:SetPoint("TOPLEFT", placeIcon, "TOPLEFT", 0, 0)
	placeShade:SetPoint("TOPRIGHT", placeIcon, "TOPRIGHT", 0, 0)
	placeShade:SetColorTexture(0, 0, 0, PLACE_DARK)
	placeShade:Hide()
	placeNumber = placeIcon:CreateFontString(nil, "OVERLAY", "GameFontNormalLargeOutline")
	placeNumber:SetPoint("CENTER", placeIcon, "CENTER", 0, 0)
	placeNumber:SetTextColor(1, 1, 1)
	placeNumber:Hide()
	placeFont, placeFontPx, placeFontFlags = placeNumber:GetFont()
	placePx = placeFontPx
	sizePlaceIcon(board:GetWidth())
end

local function buildOverlay()
	overlay = CreateFrame("Frame", nil, frame)
	overlay:SetAllPoints(area)
	overlay:SetFrameLevel(board:GetFrameLevel() + 10)
	overlay:EnableMouse(true)
	local bg = overlay:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(overlay)
	bg:SetColorTexture(0, 0, 0, 0.85)

	-- The overlay's centre is the board's. Anchored to the board, which has
	-- no size until the window's first show, the menu was laid out with no
	-- rectangle while the window was hidden, and the client did not lay it
	-- out again when the board got its size: the first open after a login
	-- or /reload drew no menu until the window was moved (Forever 1.60,
	-- 2026-12-22).
	menu = CreateFrame("Frame", nil, overlay)
	menu:SetSize(MENU_W, MENU_H)
	menu:SetPoint("CENTER", overlay, "CENTER", 0, 0)

	for i = 1, MENU_BUTTONS do
		local b = makeButton(menu, BUTTON_W)
		if i > 1 then
			b:SetPoint("TOP", overlayButtons[i - 1], "BOTTOM", 0, -BUTTON_GAP)
		end
		-- Any click drops the question; the one that answers it gets it.
		b:SetScript("OnClick", function(self)
			local asked = confirm
			confirm = nil
			if self.kkAction then
				self.kkAction(asked)
			end
		end)
		b:SetScript("OnEnter", function(self)
			if self.kkTip then
				ns.Api.showTooltip(self, self:GetText(), { { text = self.kkTip, r = 1, g = 1, b = 1 } },
					-- The first button's opens downward, clear of the text above it.
					i == 1 and "ANCHOR_BOTTOMRIGHT" or nil)
			end
		end)
		b:SetScript("OnLeave", function(self)
			ns.Api.hideTooltip(self)
		end)
		overlayButtons[i] = b
	end

	-- The text sits above the buttons, however many lines the hint takes.
	overlayHint = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	overlayHint:SetPoint("BOTTOM", overlayButtons[1], "TOP", 0, 12)
	overlayHint:SetWidth(MENU_W)

	overlayTitle = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	overlayTitle:SetPoint("BOTTOM", overlayHint, "TOP", 0, 6)
	ns.Panels.create(overlay)
end

-- Shows overlay button i with text, its click running action, and tip as
-- its tooltip (none when nil); hides it when text is nil.
local function setButton(i, text, action, enabled, tip)
	local b = overlayButtons[i]
	b.kkTip = tip
	if not text then
		b:Hide()
		return
	end
	b:SetText(text)
	b.kkAction = action
	b:SetEnabled(enabled ~= false)
	b:Show()
end

local function resume()
	ns.Driver.unpause("user")
end

local function restart()
	ns.Main.restart()
end

local function nextLevel()
	ns.Main.nextLevel()
end

-- Endless runs at once, though a reload, a hidden window or the main menu
-- left the won run paused: the click is the player's Resume.
local function endless()
	if ns.Driver.endless() then
		ns.Driver.unpause("user")
	end
end

local function abandon()
	ns.Main.abandon()
end

-- Runs action, or, while a run is in progress, first asks whether to lose
-- it: the button labelled label then runs action, Cancel goes back to the
-- screen shown before. The run stays paused while the question shows.
function Window.confirmLoss(label, action)
	if not ns.Main.runInProgress() then
		action()
		return
	end
	confirm = { label = label, action = action, world = ns.Driver.getWorld() }
	Window.refresh()
end

local function confirmed(asked)
	if asked then
		asked.action()
	end
	Window.refresh()
end

local function cancel()
	Window.refresh()
end

local function askRestart()
	Window.confirmLoss(ns.L.RESTART, restart)
end

local function askAbandon()
	Window.confirmLoss(ns.L.ABANDON, abandon)
end

-- The main menu is the ranked run's: a Rush is saved on the way to it.
local function showMainMenu()
	ns.Main.leaveRush()
	Window.mainMenu = true
	Window.screen = nil
	ns.Driver.pause("user")
	Window.refresh()
end

-- The Rush button: the saved Rush if one waits, else the screen that
-- picks a new one's ultimate, which goes back to where it was opened.
function Window.openRush()
	if ns.Main.rushWaiting() and ns.Main.resumeRush() then
		Window.mainMenu = false
		Window.screen = nil
	else
		Window.rushFromRun = ns.Driver.getWorld() ~= nil and not Window.mainMenu
		Window.mainMenu = true
		Window.screen = "rush"
		ns.Driver.pause("user")
	end
	Window.refresh()
end

local function showTalents()
	Window.mainMenu = true
	Window.screen = "talents"
	ns.Driver.pause("user")
	Window.refresh()
end

-- Opens the options panel. The run pauses as it does for the main menu:
-- the panel covers the board, and closing it shows the pause menu, so the
-- run resumes only on the player's Resume.
function Window.openOptions()
	if not Window.hasOptions() then
		return
	end
	-- Opened from its tile, Options already shows as the screen: the gear
	-- changes nothing, so one Back still returns to the home.
	if Window.screen == "options" and ns.Panels.current() == "options" then
		return
	end
	confirm = nil
	Window.options = true
	ns.Driver.pause("user")
	Window.refresh()
end

-- Closes the options panel and shows what it covered.
function Window.closeOptions()
	Window.options = false
	Window.refresh()
end

function Window.toggleOptions()
	if Window.options then
		Window.closeOptions()
	else
		Window.openOptions()
	end
end

-- Called after an option changed anywhere (the options panel, the game's
-- settings panel, a slash command): a shown options panel reads it again.
function Window.optionsChanged()
	if Window.options or Window.screen == "options" then
		Window.refresh()
	end
end

-- Leaves the main menu for the run in progress.
function Window.back()
	Window.mainMenu = false
	Window.screen = nil
	Window.refresh()
end

-- The tower's row of ability spec a, or 0 when the run does not own it.
local function rowOf(world, a)
	if a == 0 then
		return 0
	end
	return ns.Sim.Trigger.rowOf(world, a)
end

-- Whether the run takes input now: running, unpaused and no draft open.
local function live(world)
	return world ~= nil and world.status == "running" and not ns.Driver.isPaused() and world.draft.open == 0
end

function Window.fireUltimate()
	local world = ns.Driver.getWorld()
	if not live(world) then
		return
	end
	local r = rowOf(world, world.cache.ultimate)
	if r > 0 and world.abl.state[r] == ns.Sim.World.ABL_ACTIVE then
		ns.Sim.queueInput(world, "ult")
	end
end

local function onBoardClick(_, mouseButton)
	if mouseButton ~= "LeftButton" and mouseButton ~= "RightButton" then
		return
	end
	local world = ns.Driver.getWorld()
	if not live(world) then
		return
	end
	local r = rowOf(world, world.spec.tower.placeable)
	if r == 0 or world.abl.acc[r] > 0 then
		return
	end
	local x, y = ns.Board.cursorToArena(world)
	if x then
		ns.Sim.queueInput(world, "place", x, y)
	end
end

-- The guard's handler: the message, with the stack kept aside for the
-- client's error handler.
local function errorText(err)
	caughtStack = ns.Api.stack()
	return tostring(err)
end

-- Keeps msg for /kk state and hands it, with its stack when there is one,
-- to the client's error handler.
local function report(msg, stack)
	lastError = msg
	if type(stack) == "string" and stack ~= "" then
		ns.Api.reportError(msg .. "\n" .. stack)
	else
		ns.Api.reportError(msg)
	end
end

-- Drops what does not outlast the window: the question asked and the
-- options panel.
local function closeAsides()
	confirm = nil
	Window.options = false
end

local function layoutWindow()
	local minW, minH, maxW, maxH = bounds()
	frame:SetResizeBounds(minW, minH, maxW, maxH)
	layoutBoard()
end

function Window.create()
	if frame then
		return frame
	end
	frame = CreateFrame("Frame", "KeystoneKeepFrame", UIParent)
	frame:Hide()
	frame:SetFrameStrata("LOW")
	frame:SetDontSavePosition(true)
	frame:SetMovable(true)
	frame:SetResizable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)

	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(frame)
	bg:SetColorTexture(0.05, 0.05, 0.06, 0.92)

	buildTitleBar()

	area = CreateFrame("Frame", nil, frame)
	area:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -TITLE_H)
	area:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, HUD_H)
	board = ns.Board.create(area)
	board:SetPoint("CENTER", area, "CENTER", 0, 0)
	board:EnableMouse(true)
	board:SetScript("OnMouseDown", onBoardClick)
	area:SetScript("OnSizeChanged", layoutBoard)

	buildHud()
	buildPlaceIcon()
	buildOverlay()

	-- Hiding always pauses and never abandons the run.
	frame:SetScript("OnHide", function()
		closeAsides()
		ns.Driver.pause("user")
		letGo()
	end)
	-- The layout runs under a guard, so the content and the HUD refresh
	-- whatever it did; its error is then handed and kept as theirs are.
	frame:SetScript("OnShow", function()
		local ok, err = xpcall(layoutWindow, errorText)
		local stack = caughtStack
		Window.refresh()
		if not ok then
			report(err, stack)
		end
	end)

	ns.Driver.attach(board)
	ns.Fade.attach(frame)
	Window.restoreGeometry()
	built = true
	return frame
end

-- Called when Window.create raised: the window stays hidden for the
-- session, and err is handed and kept.
function Window.createFailed(err)
	built = false
	if frame then
		pcall(frame.Hide, frame)
	end
	report(tostring(err), nil)
end

-- Hides every panel's frame, each on its own, when Panels.hide fails.
local function hidePanelFrames()
	if pcall(ns.Panels.hide) then
		return
	end
	for _, p in pairs(ns.Panels.frames) do
		pcall(p.Hide, p)
	end
end

-- Shows the menu block, its title (none when nil), hint and buttons
-- centred in it, then hides the panels (with hidePanels when given).
local function showMenu(title, hint, hidePanels)
	local n = 0
	for i = 1, #overlayButtons do
		if overlayButtons[i]:IsShown() then
			n = i
		end
	end
	local block = MENU_TEXT + n * BUTTON_H + max(0, n - 1) * BUTTON_GAP
	overlayButtons[1]:SetPoint("TOP", menu, "TOP", 0, -(MENU_TEXT + (MENU_H - block) / 2))
	if title then
		overlayTitle:SetText(title)
		overlayTitle:Show()
	else
		overlayTitle:SetText("")
		overlayTitle:Hide()
	end
	overlayHint:SetText(hint)
	menu:Show()
	overlay:Show()
	if hidePanels then
		hidePanels()
	else
		ns.Panels.hide()
	end
end

-- Shows panel name, then the overlay, then hides the menu.
local function showPanel(name)
	ns.Panels.show(name)
	overlay:Show()
	menu:Hide()
end

-- What the overlay and the title bar show for the current state.
local function showContent()
	local L = ns.L
	local world = ns.Driver.getWorld()
	local Driver = ns.Driver
	local running = world and world.status == "running"
	local inCombat = Driver.pauses.combat == true
	if confirm and (confirm.world ~= world or not running or not Driver.pauses.user) then
		confirm = nil
	end

	pauseButton:SetText(L.PAUSE)
	pauseButton:SetEnabled((running and not Driver.isPaused() and not Window.mainMenu) and true or false)

	if Window.options then
		showPanel("options")
	elseif confirm then
		setButton(1, confirm.label, confirmed)
		setButton(2, L.CANCEL, cancel)
		setButton(3, nil)
		setButton(4, nil)
		setButton(5, nil)
		showMenu(nil, ns.Main.isRush() and L.RUSH_CONFIRM_LOSE or L.CONFIRM_LOSE_RUN)
	elseif Window.mainMenu or not world then
		showPanel(Window.screen or "setup")
	elseif world.status == "faulted" then
		setButton(1, L.RESTART, restart)
		setButton(2, L.MAIN_MENU, showMainMenu)
		setButton(3, nil)
		setButton(4, nil)
		setButton(5, nil)
		showMenu(L.FAULTED, L.FAULT_HINT)
	elseif world.status ~= "running" then
		-- A win offers Endless second, after the next level or Restart.
		local i = 1
		local function add(text, action, tip, enabled)
			setButton(i, text, action, enabled, tip)
			i = i + 1
		end
		-- Brag stands first. Once the line is sent it stays, greyed, so that
		-- no other button moves under the pointer: a second click of a double
		-- click would otherwise start the next keystone.
		local brag = ns.Brag.waiting(world)
		if brag then
			add(L.BRAG_BUTTON, ns.Brag.postWaiting,
				string.format(L.BRAG_BUTTON_TIP_FMT, ns.Brag.channelLabel(ns.Brag.channel())), not brag.sent)
		end
		if ns.Main.isRush(world) then
			add(L.RUSH_AGAIN, restart)
		elseif ns.Main.canAdvance(world) then
			add(string.format(L.NEXT_LEVEL_FMT, world.header.keystone + 1), nextLevel)
			if ns.Main.canEndless(world) then
				add(L.ENDLESS, endless, ns.Main.endlessTip(world))
			end
			add(L.RESTART, restart)
		else
			add(L.RESTART, restart)
			if ns.Main.canEndless(world) then
				add(L.ENDLESS, endless, ns.Main.endlessTip(world))
			end
			add(L.TALENTS, showTalents)
		end
		add(L.MAIN_MENU, showMainMenu)
		for j = i, MENU_BUTTONS do
			setButton(j, nil)
		end
		local title = world.status == "won" and L.VICTORY or L.DEFEAT
		if world.endless then
			title = L.ENDLESS_OVER
		end
		showMenu(title, ns.Main.endHint(world))
	elseif Driver.pauses.user then
		setButton(1, L.RESUME, resume, not inCombat)
		setButton(2, L.RESTART, askRestart)
		setButton(3, L.MAIN_MENU, showMainMenu)
		if ns.Main.isRush(world) then
			setButton(4, L.ABANDON, askAbandon)
			setButton(5, nil)
		else
			setButton(4, ns.Main.rushWaiting() and L.RUSH_RESUME or L.RUSH, Window.openRush, ns.Main.rushReady())
			setButton(5, L.ABANDON, askAbandon)
		end
		showMenu(L.PAUSED, inCombat and L.COMBAT_HINT or L.PAUSED_HINT)
	elseif world.draft.open == 1 and not Driver.holdsDraft() then
		showPanel("draft")
	else
		overlay:Hide()
		ns.Panels.hide()
	end
end

local function closeWindow()
	Window.hide()
end

-- The fallback's Resume: back to the run, out of the main menu.
local function fallbackResume()
	Window.mainMenu = false
	Window.screen = nil
	if ns.Driver.pauses.user then
		ns.Driver.unpause("user")
	else
		Window.refresh()
	end
end

local function fallbackAbandon()
	if fallbackSince and ns.Api.time() < fallbackSince + FALLBACK_LOCK then
		return
	end
	if ns.Main.runInProgress() then
		ns.Main.abandon()
	else
		Window.refresh()
	end
end

-- The menu shown when the content failed. Its buttons lead where that
-- content is not needed: a run in progress, paused here, can resume or be
-- dropped without a question; an ended run can restart; the window can
-- close. Abandon run sits last, where no other menu has a button that
-- costs nothing, and takes no click at first (FALLBACK_LOCK). It closes
-- the options panel and the menu screen, which may be the content that
-- failed: else every button, and every reopening of the window, would lead
-- back to it.
local function showFallback()
	confirm = nil
	Window.options = false
	Window.screen = nil
	local L, Driver = ns.L, ns.Driver
	local world = Driver.getWorld()
	if world and world.status == "running" then
		if not Driver.pauses.user then
			inFallback = true
			pcall(Driver.pause, "user")
			inFallback = false
		end
		pauseButton:SetEnabled(false)
		setButton(1, L.RESUME, fallbackResume, Driver.pauses.combat ~= true)
		setButton(2, L.CLOSE, closeWindow)
		setButton(3, L.ABANDON, fallbackAbandon)
	elseif world then
		setButton(1, L.RESTART, restart)
		setButton(2, L.CLOSE, closeWindow)
		setButton(3, nil)
	else
		setButton(1, L.CLOSE, closeWindow)
		setButton(2, nil)
		setButton(3, nil)
	end
	setButton(4, nil)
	setButton(5, nil)
	showMenu(L.UI_ERROR, L.UI_ERROR_HINT, hidePanelFrames)
	if not fallbackSince then
		fallbackSince = ns.Api.time()
	end
end

-- Shows the fallback menu; when that fails too, hides the overlay and
-- leaves the title bar's button as the way to resume or pause the run.
local function fallBack()
	if pcall(showFallback) then
		return
	end
	fallbackSince = nil
	stuck = true
	pcall(overlay.Hide, overlay)
	pcall(pauseButton.SetEnabled, pauseButton, true)
end

-- Builds the overlay's content, then the HUD, each under its own guard.
-- The first error caught goes to the fallback menu and, once per refresh,
-- to the client's error handler.
function Window.refresh()
	if not built or inFallback then
		return
	end
	local failed, stack
	stuck = false
	local ok, err = xpcall(showContent, errorText)
	if ok then
		fallbackSince = nil
	else
		failed, stack = err, caughtStack
		fallBack()
	end
	ok, err = xpcall(Window.updateHud, errorText)
	if not ok and not failed then
		failed, stack = err, caughtStack
		fallBack()
		pcall(Window.updateHud)
	end
	if failed then
		report(failed, stack)
	end
end

-- The message of the last error Window.refresh or a frame update caught,
-- or nil.
function Window.lastError()
	return lastError
end

-- Keeps msg for /kk state and hands it, with stack when there is one, to
-- the client's error handler: an error a frame update caught.
function Window.reportError(msg, stack)
	report(msg, stack)
end

-- The overlay and the menu frame in it; nil before Window.create.
function Window.overlayFrames()
	return overlay, menu
end

-- The placeable's row and the whole seconds until it is ready (0: ready);
-- nil when the run does not own it. The status line and the icon both read
-- it.
local function placeWait(world)
	local r = rowOf(world, world.spec.tower.placeable)
	if r == 0 then
		return nil
	end
	local acc = world.abl.acc[r]
	if acc <= 0 then
		return r, 0
	end
	-- The row's haste is cached once a tick has run since the modifiers
	-- changed; until then (a restored run, a draft) it is read here, which
	-- writes nothing.
	local haste
	if world.cache.dirty then
		local as = world.spec.abilities[world.abl.spec[r]]
		haste = ns.Sim.Mods.rate(world, as.tags, as.school)
	else
		haste = max(1, world.cache.haste[r])
	end
	return r, ceil(acc / haste / (ns.Sim.TICK_RATE or 20))
end

local function placeText(L, world)
	local r, seconds = placeWait(world)
	if not r then
		return nil
	end
	local name = L["PLACE_" .. world.header.class]
	if seconds == 0 then
		return string.format(L.PLACE_READY_FMT, name)
	end
	return string.format(L.PLACE_WAIT_FMT, name, seconds)
end

-- The icon of the tree node that opens spec's placeable, or nil.
local function placeTextureOf(spec)
	for i = 1, spec.nodeN do
		local node = spec.nodes[i]
		if node.placeable == 1 then
			return spec.cards[node.card].icon
		end
	end
end

-- Shows the placeable's icon for world as it stands, or hides it: for no
-- world, a run that is not running and one without the placeable.
local function updatePlaceIcon(world)
	local r, seconds
	if world and world.status == "running" then
		r, seconds = placeWait(world)
	end
	local spec = nil
	if r then
		spec = world.spec
	end
	if spec and spec ~= placeSpec then
		placeSpec, placeTexture = spec, placeTextureOf(spec)
		if placeTexture then
			placeArt:SetTexture(placeTexture)
		end
	end
	local show = spec ~= nil and placeTexture ~= nil
	if show ~= placeShown then
		setShown(placeIcon, show)
		placeShown = show
	end
	if not show then
		return
	end
	local waiting = seconds > 0
	if waiting ~= placeWaiting then
		placeArt:SetDesaturated(waiting)
		setShown(placeGold, not waiting)
		setShown(placeShade, waiting)
		setShown(placeNumber, waiting)
		placeWaiting = waiting
	end
	-- The share of the wait still to run, which haste does not change: it
	-- shortens the wait and what is left of it alike.
	local share = 0
	if waiting then
		local full = world.spec.abilities[world.abl.spec[r]].cd * ns.Sim.Defs.BP
		share = ceil(min(1, world.abl.acc[r] / full) * PLACE_STEPS) / PLACE_STEPS
	end
	if share ~= placeShare then
		placeShade:SetHeight(placeSide * share)
		placeShare = share
	end
	if waiting and seconds ~= placeSeconds then
		placeNumber:SetText(tostring(seconds))
		placeSeconds = seconds
	end
end

local function updateUltimate(L, world)
	local u = world.cache.ultimate
	if u == 0 then
		ultButton:Hide()
		return
	end
	local h = world.header
	local name = h.ult > 0 and L["NODE_" .. h.class .. "_" .. h.ult] or L.ULTIMATE
	local r = rowOf(world, u)
	if r > 0 and world.abl.state[r] == ns.Sim.World.ABL_ACTIVE then
		ultButton:SetText(name)
		ultButton:SetEnabled(live(world))
	else
		ultButton:SetText(L.ULT_SPENT)
		ultButton:Disable()
	end
	ultButton:Show()
end

function Window.updateHud()
	if not frame or not frame:IsShown() then
		return
	end
	local L = ns.L
	local world = ns.Driver.getWorld()
	updatePlaceIcon(world)
	if not world then
		titleText:SetText(L.TITLE)
		showAffixes(nil)
		hpBack:Hide()
		hpFill:Hide()
		hpText:SetText("")
		showWound(0)
		statusText:SetText("")
		ultButton:Hide()
		return
	end
	local ent, slot = world.ent, world.towerSlot
	local hp = slot and ent.hp[slot] or 0
	local maxHp = slot and ent.maxHp[slot] or 0
	local share = maxHp > 0 and max(0, min(1, hp / maxHp)) or 0
	hpBack:Show()
	if share > 0 then
		hpFill:SetWidth(hpBack:GetWidth() * share)
		hpFill:Show()
	else
		hpFill:Hide()
	end
	hpText:SetText(string.format(L.TOWER_HP_FMT, max(0, hp), maxHp))
	showWound(ns.Sim.woundStacks(world), world.spec)

	if ns.Main.isRush(world) then
		local wave = string.format(L.WAVE_FMT, max(1, world.wave))
		titleText:SetText(string.format(L.RUSH_RUN_TITLE_FMT, wave, world.spec.waveN))
	elseif world.endless then
		local wave = string.format(L.ENDLESS_WAVE_FMT, world.wave)
		titleText:SetText(string.format(L.RUN_TITLE_ENDLESS_FMT, world.header.keystone, wave))
	else
		local wave = string.format(L.WAVE_FMT, max(1, world.wave))
		titleText:SetText(string.format(L.RUN_TITLE_FMT, world.header.keystone, wave, world.spec.waveN))
	end
	showAffixes(world.spec, world.header.keystone)
	updateUltimate(L, world)

	local key = world.status
	if key == "running" and ns.Driver.isPaused() then
		key = "paused"
	end
	local text = key == "running" and placeText(L, world) or L["STATUS_" .. key]
	if key == "lost" and world.endless then
		text = L.ENDLESS_OVER
	end
	if ns.Main.unranked and not ns.Main.isRush(world) then
		text = text .. "   " .. L.UNRANKED
	end
	if world.invincible then
		text = text .. "   " .. L.INVINCIBLE
	end
	statusText:SetText(text)
end

---------------------------------------------------------------------------
-- /kk state: the window's state in at most eleven chat lines, each at most
-- STATE_CHARS characters after the chat prefix, for a screenshot. Reads
-- only; a line that raises prints why instead.

local STATE_CHARS = 85
local PAUSE_ORDER = { "user", "menu", "combat" }
-- The locale key of each hero state, and of each step a hero fails at
-- (Hero's FAILED_* values, in order).
local HERO_STATES = { none = "STATE_HERO_NONE", loading = "STATE_HERO_LOADING", shown = "STATE_HERO_SHOWN" }
local HERO_STEPS = { "STATE_HERO_ITEMS", "STATE_HERO_UNIT", "STATE_HERO_TRY_ON", "STATE_HERO_SETTLE",
	"STATE_HERO_FRAMING" }

-- A hero's line of /kk state, from its status.
local function heroLine(L, line, failedLine, state, step)
	if state == "failed" then
		local key = HERO_STEPS[step]
		return string.format(failedLine, key and L[key] or tostring(step))
	end
	local key = HERO_STATES[state]
	return string.format(line, key and L[key] or tostring(state))
end

local function flag(L, v)
	if v == nil then
		return "?"
	end
	return v and L.STATE_YES or L.STATE_NO
end

local function extent(r)
	return string.format("%.0fx%.0f", r:GetWidth(), r:GetHeight())
end

-- A number a region's method answers, formatted, or "?" when the method
-- is missing or raises.
local function reading(r, method, pattern)
	local fn = r[method]
	if type(fn) ~= "function" then
		return "?"
	end
	local ok, v = pcall(fn, r)
	if not ok or type(v) ~= "number" then
		return "?"
	end
	return string.format(pattern, v)
end

-- shown/visible/scale/alpha, the last two as drawn: with every parent's.
local function looks(r)
	return string.format("%.0f/%.0f/%s/%s", r:IsShown() and 1 or 0, r:IsVisible() and 1 or 0,
		reading(r, "GetEffectiveScale", "%.2f"), reading(r, "GetEffectiveAlpha", "%.1f"))
end

-- The pause reasons set: PAUSE_ORDER's first, then any other by name.
local function pauseNames(L)
	local pauses, out, known, rest = ns.Driver.pauses, {}, {}, {}
	for i = 1, #PAUSE_ORDER do
		local reason = PAUSE_ORDER[i]
		known[reason] = true
		if pauses[reason] then
			out[#out + 1] = reason
		end
	end
	for reason in pairs(pauses) do
		if not known[reason] then
			rest[#rest + 1] = tostring(reason)
		end
	end
	table.sort(rest, function(a, b)
		return a < b
	end)
	for i = 1, #rest do
		out[#out + 1] = rest[i]
	end
	return #out > 0 and table.concat(out, " ") or L.STATE_NONE
end

local STATE = {
	{ "version", function(L)
		local Sim = ns.Sim
		return string.format(L.STATE_VERSION_FMT, tostring(ns.version), tostring(Sim and Sim.SIM_VERSION),
			tostring(Sim and Sim.FMT))
	end },
	{ "run", function(L)
		local world = ns.Driver.getWorld()
		if not world then
			return L.STATE_NO_RUN
		end
		local h, d = world.header, world.draft
		local draft = L.STATE_NO_DRAFT
		if d.open == 1 then
			draft = string.format(L.STATE_DRAFT_FMT, tostring(d.offerN))
		end
		local list, n = ns.Sim.affixesAt(world.spec, h.keystone)
		local ids = {}
		for i = 1, n do
			ids[i] = tostring(list[i].id)
		end
		return string.format(L.STATE_RUN_FMT, tostring(h.class), tostring(h.keystone),
			n > 0 and string.format(L.STATE_AFFIXES_FMT, table.concat(ids, ",")) or "", tostring(world.tick),
			tostring(world.wave), tostring(world.status), draft, tostring(d.refresh), tostring(d.banish))
	end },
	{ "pauses", function(L)
		return string.format(L.STATE_PAUSES_FMT, pauseNames(L), flag(L, ns.state.inCombat), flag(L, ns.Api.gameMenuShown()))
	end },
	{ "screen", function(L)
		return string.format(L.STATE_SCREEN_FMT, tostring(Window.mainMenu), tostring(Window.screen), flag(L, confirm ~= nil),
			flag(L, Window.options))
	end },
	{ "sizes", function(L)
		if not frame then
			return L.STATE_NO_WINDOW
		end
		return string.format(L.STATE_SIZES_FMT, flag(L, frame:IsShown() and true or false), extent(frame), extent(area),
			extent(board))
	end },
	{ "overlay", function(L)
		if frame then
			return string.format(L.STATE_OVERLAY_FMT, looks(overlay), looks(menu))
		end
	end },
	{ "panels", function(L)
		if frame then
			local p = ns.Panels.frames
			return string.format(L.STATE_PANELS_FMT, looks(p.setup), p.talents and looks(p.talents) or "-", looks(p.draft))
		end
	end },
	-- One line for both heroes: with friends and guild sharing on, the other
	-- entries already fill the rest of the limit.
	{ "hero", function(L)
		local Skin = ns.Skin
		local state, step = "none", 0
		if Skin and Skin.heroStatus then
			state, step = Skin.heroStatus()
		end
		local run = heroLine(L, L.STATE_HERO_FMT, L.STATE_HERO_FAILED_FMT, state, step)
		state, step = "none", 0
		if ns.MenuHero then
			state, step = ns.MenuHero.status()
		end
		return run .. "; " .. heroLine(L, L.STATE_MENU_HERO_FMT, L.STATE_MENU_HERO_FAILED_FMT, state, step)
	end },
	{ "friends", function(L)
		if not ns.Friends.available() then
			return nil
		elseif not ns.Friends.isOn() then
			return L.STATE_FRIENDS_OFF
		end
		local online, answered, sent, heard, last = ns.Friends.status()
		return string.format(L.STATE_FRIENDS_FMT, online, answered, sent, heard, last or L.STATE_NONE)
	end },
	{ "guild", function(L)
		if not ns.Guild.available() then
			return nil
		elseif not ns.Guild.isOn() then
			return L.STATE_GUILD_OFF
		end
		local members, sent, heard, last = ns.Guild.status()
		return string.format(L.STATE_GUILD_FMT, members, sent, heard, last or L.STATE_NONE)
	end },
	{ "error", function(L)
		if not lastError then
			return L.STATE_NO_ERROR
		end
		local text = string.gsub(lastError, "[^%s:]*KeystoneKeep[/\\]", "")
		return string.format(L.STATE_ERROR_FMT, text)
	end },
}

-- One chat line: control characters as spaces, cut to STATE_CHARS, and
-- "|" doubled so that the chat shows it as typed.
local function chatLine(text)
	text = string.gsub(text, "%c", " ")
	if #text > STATE_CHARS then
		text = string.sub(text, 1, STATE_CHARS - 3) .. "..."
	end
	return (string.gsub(text, "|", "||"))
end

local function broken(L, name, err)
	return string.format(L.STATE_BROKEN_FMT, name, tostring(err))
end

-- The lines /kk state prints; never raises.
function Window.stateLines()
	local L, out = ns.L, {}
	for i = 1, #STATE do
		local name, build = STATE[i][1], STATE[i][2]
		local ok, text = pcall(build, L)
		if not ok then
			local shown, line = pcall(broken, L, name, text)
			text = shown and line or name
		end
		if type(text) == "string" then
			out[#out + 1] = chatLine(text)
		end
	end
	return out
end

function Window.printState()
	local ok, lines = pcall(Window.stateLines)
	if not ok then
		return
	end
	for i = 1, #lines do
		pcall(ns.Api.print, lines[i])
	end
end

function Window.isShown()
	return frame ~= nil and frame:IsShown()
end

function Window.show()
	if built then
		frame:Show()
	end
end

function Window.hide()
	if frame then
		frame:Hide()
	end
end

-- Combat that pauses the run begins with the window shown. With Fade, it stays
-- up under the fade, showing what it would show on coming back from
-- hiding. Returns whether it stays.
function Window.stayForCombat()
	if ns.Fade.combatChoice() ~= "fade" then
		return false
	end
	letGo()
	closeAsides()
	Window.refresh()
	ns.Fade.enterCombat()
	return true
end

function Window.toggle()
	if not built then
		-- A window that failed to build stays hidden.
		if frame then
			ns.Api.print(ns.L.UI_ERROR_HINT)
		end
		return
	end
	if frame:IsShown() then
		frame:Hide()
	else
		frame:Show()
	end
end
