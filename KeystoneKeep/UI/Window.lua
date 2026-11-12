local addonName, ns = ...

-- The game window: title bar, letterboxed arena, HUD line and the overlay
-- that holds the pause menu, the end screen and the panels (run setup, the
-- class tree, The Keep, the draft). Strata LOW so Blizzard's panels and
-- dialogs draw above it; keyboard input is never enabled, so typing,
-- casting and Escape keep their usual jobs. A left click on the board drops
-- the placeable.

local Window = {}
ns.Window = Window

local floor, min, max, ceil = math.floor, math.min, math.max, math.ceil

local TITLE_H = 22
local HUD_H = 30
local PAD = 4
local DEFAULT_SHARE = 0.40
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
local MENU_BUTTONS = 4
local MENU_TEXT = 72
local MENU_W = 160
local MENU_H = MENU_TEXT + MENU_BUTTONS * BUTTON_H + (MENU_BUTTONS - 1) * BUTTON_GAP
local MENU_MARGIN = 6
local MIN_MENU_SCALE = 0.1
local HINT_W = 320

local ANCHORS = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true,
	LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local frame, area, board, overlay, menu
local titleText, pauseButton
local overlayTitle, overlayHint
local overlayButtons = {}
local hpBack, hpFill, hpText, statusText, ultButton
-- The question asked before a click that would lose the run in progress:
-- the action's label, the action and the run it would lose. Never saved;
-- any other click, hiding the window or a resume drops it.
local confirm

Window.mainMenu = false
-- The menu panel shown while the main menu is open: "setup", "tree" or
-- "keep"; nil means "setup".
Window.screen = nil

local function round(v)
	return floor(v + 0.5)
end

local function uiHeight()
	return UIParent:GetHeight()
end

-- Width that makes the arena area square for a given window height.
local function widthFor(height)
	return height - TITLE_H - HUD_H + PAD
end

local function bounds()
	local h = uiHeight()
	local minH, maxH = h * MIN_SHARE, h * MAX_SHARE
	return widthFor(minH) * 0.8, minH, widthFor(maxH) * 1.25, maxH
end

local function defaults()
	local h = round(uiHeight() * DEFAULT_SHARE)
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

local function layoutBoard()
	local w, h = area:GetWidth(), area:GetHeight()
	local side = max(1, min(w, h))
	board:SetSize(side, side)
	ns.Panels.layout(w, h)
	if menu then
		local scale = max(MIN_MENU_SCALE, min(1, (side - 2 * MENU_MARGIN) / MENU_W, (side - 2 * MENU_MARGIN) / MENU_H))
		menu:SetScale(scale)
		overlayHint:SetWidth(max(MENU_W, min(HINT_W, side / scale - 40)))
	end
	if hpBack then
		hpBack:SetWidth(max(50, min(110, floor(frame:GetWidth() * 0.3))))
	end
	ns.Driver.markDirty()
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
	end)
	bar:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		saveGeometry()
	end)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(bar)
	bg:SetColorTexture(0.18, 0.16, 0.12, 1)

	titleText = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	titleText:SetPoint("LEFT", bar, "LEFT", 8, 0)

	local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton")
	close:SetSize(TITLE_H + 2, TITLE_H + 2)
	close:SetPoint("RIGHT", bar, "RIGHT", 1, 0)
	close:SetScript("OnClick", function()
		Window.hide()
	end)

	pauseButton = makeButton(bar, 60)
	pauseButton:SetHeight(TITLE_H - 4)
	pauseButton:SetPoint("RIGHT", close, "LEFT", -2, 0)
	pauseButton:SetScript("OnClick", function()
		ns.Driver.pause("user")
	end)
end

local function buildHud()
	hpBack = frame:CreateTexture(nil, "ARTWORK")
	hpBack:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD + 2, PAD + 4)
	hpBack:SetSize(110, HUD_H - 14)
	hpBack:SetColorTexture(0.25, 0.05, 0.05, 1)

	hpFill = frame:CreateTexture(nil, "ARTWORK", nil, 1)
	hpFill:SetPoint("TOPLEFT", hpBack, "TOPLEFT", 0, 0)
	hpFill:SetPoint("BOTTOMLEFT", hpBack, "BOTTOMLEFT", 0, 0)
	hpFill:SetWidth(110)
	hpFill:SetColorTexture(0.2, 0.75, 0.25, 1)

	hpText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hpText:SetPoint("CENTER", hpBack, "CENTER", 0, 0)

	ultButton = makeButton(frame, 112)
	ultButton:SetHeight(HUD_H - 10)
	ultButton:SetNormalFontObject("GameFontNormalSmall")
	ultButton:SetHighlightFontObject("GameFontHighlightSmall")
	ultButton:SetDisabledFontObject("GameFontDisableSmall")
	ultButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, PAD + 1)
	ultButton:SetScript("OnClick", function()
		Window.fireUltimate()
	end)
	ultButton:Hide()

	statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("LEFT", hpBack, "RIGHT", 8, 0)
	statusText:SetPoint("RIGHT", ultButton, "LEFT", -4, 0)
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
	end)
	grip:SetScript("OnMouseUp", function()
		frame:StopMovingOrSizing()
		saveGeometry()
	end)
end

local function buildOverlay()
	overlay = CreateFrame("Frame", nil, frame)
	overlay:SetAllPoints(area)
	overlay:SetFrameLevel(board:GetFrameLevel() + 10)
	overlay:EnableMouse(true)
	local bg = overlay:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(overlay)
	bg:SetColorTexture(0, 0, 0, 0.85)

	menu = CreateFrame("Frame", nil, overlay)
	menu:SetSize(MENU_W, MENU_H)
	menu:SetPoint("CENTER", board, "CENTER", 0, 0)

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

local function setButton(i, text, action, enabled)
	local b = overlayButtons[i]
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

local function showMainMenu()
	Window.mainMenu = true
	Window.screen = nil
	ns.Driver.pause("user")
	Window.refresh()
end

local function showTree()
	Window.mainMenu = true
	Window.screen = "tree"
	ns.Driver.pause("user")
	Window.refresh()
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
	if mouseButton ~= "LeftButton" then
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
	buildOverlay()

	-- Hiding always pauses and never abandons the run.
	frame:SetScript("OnHide", function()
		confirm = nil
		ns.Driver.pause("user")
	end)
	frame:SetScript("OnShow", function()
		local minW, minH, maxW, maxH = bounds()
		frame:SetResizeBounds(minW, minH, maxW, maxH)
		layoutBoard()
		Window.refresh()
	end)

	ns.Driver.attach(board)
	Window.restoreGeometry()
	return frame
end

-- Shows the menu block, its title (none when nil), hint and buttons
-- centred in it.
local function showMenu(title, hint)
	ns.Panels.hide()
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
end

local function showPanel(name)
	menu:Hide()
	overlay:Show()
	ns.Panels.show(name)
end

function Window.refresh()
	if not frame then
		return
	end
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

	if confirm then
		setButton(1, confirm.label, confirmed)
		setButton(2, L.CANCEL, cancel)
		setButton(3, nil)
		setButton(4, nil)
		showMenu(nil, L.CONFIRM_LOSE_RUN)
	elseif Window.mainMenu or not world then
		showPanel(Window.screen or "setup")
	elseif world.status == "faulted" then
		setButton(1, L.RESTART, restart)
		setButton(2, L.MAIN_MENU, showMainMenu)
		setButton(3, nil)
		setButton(4, nil)
		showMenu(L.FAULTED, L.FAULT_HINT)
	elseif world.status ~= "running" then
		if ns.Main.canAdvance(world) then
			setButton(1, string.format(L.NEXT_LEVEL_FMT, world.header.keystone + 1), nextLevel)
			setButton(2, L.RESTART, restart)
		else
			setButton(1, L.RESTART, restart)
			setButton(2, L.TALENTS, showTree)
		end
		setButton(3, L.MAIN_MENU, showMainMenu)
		setButton(4, nil)
		showMenu(world.status == "won" and L.VICTORY or L.DEFEAT, ns.Main.endHint(world))
	elseif Driver.pauses.user then
		setButton(1, L.RESUME, resume, not inCombat)
		setButton(2, L.RESTART, askRestart)
		setButton(3, L.MAIN_MENU, showMainMenu)
		setButton(4, L.ABANDON, askAbandon)
		showMenu(L.PAUSED, inCombat and L.COMBAT_HINT or L.PAUSED_HINT)
	elseif world.draft.open == 1 then
		showPanel("draft")
	else
		ns.Panels.hide()
		overlay:Hide()
	end
	Window.updateHud()
end

-- The placeable's line: ready, or the seconds until it is; nil when the
-- run does not own it.
local function placeText(L, world)
	local r = rowOf(world, world.spec.tower.placeable)
	if r == 0 then
		return nil
	end
	local name = L["PLACE_" .. world.header.class]
	local acc = world.abl.acc[r]
	if acc <= 0 then
		return string.format(L.PLACE_READY_FMT, name)
	end
	local haste = max(1, world.cache.haste[r])
	return string.format(L.PLACE_WAIT_FMT, name, ceil(acc / haste / (ns.Sim.TICK_RATE or 20)))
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
	if not world then
		titleText:SetText(L.TITLE)
		hpBack:Hide()
		hpFill:Hide()
		hpText:SetText("")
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

	local wave = string.format(L.WAVE_FMT, max(1, world.wave))
	titleText:SetText(string.format(L.RUN_TITLE_FMT, world.header.keystone, wave, world.spec.waveN))
	updateUltimate(L, world)

	local key = world.status
	if key == "running" and ns.Driver.isPaused() then
		key = "paused"
	end
	local text = key == "running" and placeText(L, world) or L["STATUS_" .. key]
	if ns.Main.unranked then
		text = text .. "   " .. L.UNRANKED
	end
	statusText:SetText(text)
end

function Window.isShown()
	return frame ~= nil and frame:IsShown()
end

function Window.show()
	if frame then
		frame:Show()
	end
end

function Window.hide()
	if frame then
		frame:Hide()
	end
end

function Window.toggle()
	if not frame then
		return
	end
	if frame:IsShown() then
		frame:Hide()
	else
		frame:Show()
	end
end
