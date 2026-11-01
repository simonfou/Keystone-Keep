local addonName, ns = ...

-- The game window: title bar, letterboxed arena, HUD line and the overlay
-- that holds the pause menu, the end screen and the main menu. Strata LOW so
-- Blizzard's panels and dialogs draw above it; keyboard input is never
-- enabled, so typing, casting and Escape keep their usual jobs.

local Window = {}
ns.Window = Window

local floor, min, max = math.floor, math.min, math.max

local TITLE_H = 22
local HUD_H = 30
local PAD = 4
local DEFAULT_SHARE = 0.40
local MIN_SHARE = 0.25
local MAX_SHARE = 0.75
local DEFAULT_X = 40
local DEFAULT_Y_SHARE = 0.05

local ANCHORS = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true,
	LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local frame, area, board, overlay
local titleText, pauseButton
local overlayTitle, overlayHint
local overlayButtons = {}
local hpBack, hpFill, hpText, statusText

Window.mainMenu = false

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

	statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	statusText:SetPoint("LEFT", hpBack, "RIGHT", 8, 0)
	statusText:SetPoint("RIGHT", frame, "RIGHT", -22, 0)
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
	bg:SetColorTexture(0, 0, 0, 0.6)

	overlayTitle = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	overlayTitle:SetPoint("BOTTOM", overlay, "CENTER", 0, 48)

	overlayHint = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	overlayHint:SetPoint("TOP", overlayTitle, "BOTTOM", 0, -6)
	overlayHint:SetWidth(200)

	for i = 1, 3 do
		local b = makeButton(overlay, 130)
		b:SetPoint("TOP", overlay, "CENTER", 0, 16 - (i - 1) * 28)
		b:SetScript("OnClick", function(self)
			if self.kkAction then
				self.kkAction()
			end
		end)
		overlayButtons[i] = b
	end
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

local function showMainMenu()
	Window.mainMenu = true
	ns.Driver.pause("user")
end

local function newRun()
	ns.Main.newRun()
end

local function back()
	Window.mainMenu = false
	Window.refresh()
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
	area:SetScript("OnSizeChanged", layoutBoard)

	buildHud()
	buildOverlay()

	-- Hiding always pauses and never abandons the run.
	frame:SetScript("OnHide", function()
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

function Window.refresh()
	if not frame then
		return
	end
	local L = ns.L
	titleText:SetText(L.TITLE)
	local world = ns.Driver.getWorld()
	local Driver = ns.Driver
	local running = world and world.status == "running"
	local inCombat = Driver.pauses.combat == true

	pauseButton:SetText(L.PAUSE)
	pauseButton:SetEnabled((running and not Driver.isPaused() and not Window.mainMenu) and true or false)

	local title, hint
	if Window.mainMenu or not world then
		title = L.TITLE
		hint = world and "" or L.NO_RUN
		setButton(1, L.NEW_RUN, newRun, ns.Main.simReady())
		setButton(2, world and L.BACK, back)
		setButton(3, nil)
	elseif world.status == "faulted" then
		title, hint = L.FAULTED, L.FAULT_HINT
		setButton(1, L.RESTART, restart)
		setButton(2, L.MAIN_MENU, showMainMenu)
		setButton(3, nil)
	elseif world.status ~= "running" then
		title = world.status == "won" and L.VICTORY or L.DEFEAT
		hint = ""
		setButton(1, L.RESTART, restart)
		setButton(2, L.MAIN_MENU, showMainMenu)
		setButton(3, nil)
	elseif Driver.pauses.user then
		title = L.PAUSED
		hint = inCombat and L.COMBAT_HINT or L.PAUSED_HINT
		setButton(1, L.RESUME, resume, not inCombat)
		setButton(2, L.RESTART, restart)
		setButton(3, L.MAIN_MENU, showMainMenu)
	end

	if title then
		overlayTitle:SetText(title)
		overlayHint:SetText(hint)
		overlay:Show()
	else
		overlay:Hide()
	end
	Window.updateHud()
end

function Window.updateHud()
	if not frame or not frame:IsShown() then
		return
	end
	local L = ns.L
	local world = ns.Driver.getWorld()
	if not world then
		hpBack:Hide()
		hpFill:Hide()
		hpText:SetText("")
		statusText:SetText("")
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

	local key = world.status
	if key == "running" and ns.Driver.isPaused() then
		key = "paused"
	end
	local text = string.format(L.STATUS_FMT, world.tick, L["STATUS_" .. key])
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
