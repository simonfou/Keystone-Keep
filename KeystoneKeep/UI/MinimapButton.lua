local addonName, ns = ...

-- The minimap button: a round button on the minimap's edge whose click
-- does what /kk does. A drag slides it along the edge; the angle it stops
-- at is kept in the saved settings as settings.minimapAngle, whole
-- degrees counter-clockwise from the minimap's right, so it stands there
-- again after a reload.

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local atan2, cos, sin, rad, deg, floor = math.atan2, math.cos, math.sin, math.rad, math.deg, math.floor

-- The TOC's IconTexture, which the AddOns list shows beside the name.
local ICON = "Interface\\Icons\\Spell_Nature_BloodLust"
-- Classic Era's mail button on the minimap (Blizzard_Minimap Minimap.xml)
-- draws its icon and ring this way; Forever's own UI draws with the same
-- ring and highlight files.
local RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
local DISC = "Interface\\Minimap\\UI-Minimap-Background"
local GLOW = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
local SIZE = 33
local RING_SIZE = 52
local ICON_SIZE = 18
local ICON_X, ICON_Y = 7, -6
-- The lower left, clear of the clock, the calendar, the tracking and mail
-- icons and the zoom buttons that Forever's Minimap.xml places.
MinimapButton.DEFAULT_ANGLE = 225
-- How far past the minimap's edge the button's centre stands: half of it
-- lies over the map, half outside.
MinimapButton.OUTSET = 5

local button, minimap

local function settings()
	local db = ns.db
	return db and db.settings
end

-- The saved angle, or the default when none is saved.
function MinimapButton.angle()
	local s = settings()
	local a = s and s.minimapAngle
	if type(a) == "number" then
		return a
	end
	return MinimapButton.DEFAULT_ANGLE
end

-- Sets the button's centre at angle a (degrees) on a circle around the
-- minimap's centre, OUTSET past its edge. The width is read at each
-- placement, so a minimap resized since keeps the button on its edge.
local function place(b, a)
	local r = minimap:GetWidth() / 2 + MinimapButton.OUTSET
	local t = rad(a)
	b:ClearAllPoints()
	b:SetPoint("CENTER", minimap, "CENTER", r * cos(t), r * sin(t))
end

-- The cursor's angle around the minimap's centre, in degrees from 0 to
-- 360; nil when the client gives no cursor.
local function cursorAngle()
	local x, y = ns.Api.cursor(minimap)
	local cx, cy = minimap:GetCenter()
	if not x or not cx then
		return nil
	end
	return deg(atan2(y - cy, x - cx)) % 360
end

local function follow()
	local a = cursorAngle()
	if a then
		button.dragAngle = a
		place(button, a)
	end
end

local function onDragStart(self)
	ns.Api.hideTooltip(self)
	self.dragAngle = nil
	self:SetScript("OnUpdate", follow)
end

local function onDragStop(self)
	self:SetScript("OnUpdate", nil)
	local a = self.dragAngle
	local s = settings()
	if a and s then
		s.minimapAngle = floor(a + 0.5) % 360
		place(self, s.minimapAngle)
	end
	self.dragAngle = nil
end

local function onEnter(self)
	local L = ns.L
	-- To the left on the screen's right half, where the minimap usually
	-- sits, so the tooltip leaves the map and the button in view.
	local x = self:GetCenter()
	local anchor = x and x * self:GetEffectiveScale() > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2
		and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
	ns.Api.showTooltip(self, L.TITLE, {
		{ text = L.MINIMAP_CLICK, r = 1, g = 1, b = 1 },
		{ text = L.MINIMAP_DRAG, r = 0.7, g = 0.7, b = 0.7 },
	}, anchor)
end

local function onLeave(self)
	ns.Api.hideTooltip(self)
end

-- Builds the button on the minimap, once. false when the client has no
-- minimap. A build that raises leaves its frame hidden.
function MinimapButton.create()
	if button then
		return true
	end
	minimap = ns.Api.minimap()
	if not minimap then
		return false
	end
	local b = CreateFrame("Button", "KeystoneKeepMinimapButton", minimap)
	b:Hide()
	-- Over the map and its ring, which draw at the LOW strata.
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:SetSize(SIZE, SIZE)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture(GLOW, "ADD")

	local disc = b:CreateTexture(nil, "BACKGROUND")
	disc:SetTexture(DISC)
	disc:SetSize(ICON_SIZE + 2, ICON_SIZE + 2)
	disc:SetPoint("TOPLEFT", b, "TOPLEFT", ICON_X, ICON_Y + 1)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ICON)
	-- Cut the icon file's own frame, which the ring would show doubled.
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetSize(ICON_SIZE, ICON_SIZE)
	icon:SetPoint("TOPLEFT", b, "TOPLEFT", ICON_X, ICON_Y)
	local ring = b:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(RING)
	ring:SetSize(RING_SIZE, RING_SIZE)
	ring:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

	b:SetScript("OnClick", function()
		ns.Main.toggle()
	end)
	b:SetScript("OnDragStart", onDragStart)
	b:SetScript("OnDragStop", onDragStop)
	-- The client sends a hidden frame no OnDragStop: a button hidden with
	-- the minimap during a drag would follow the cursor once shown again,
	-- with no mouse button held.
	b:SetScript("OnHide", onDragStop)
	b:SetScript("OnEnter", onEnter)
	b:SetScript("OnLeave", onLeave)

	place(b, MinimapButton.angle())
	b:Show()
	button = b
	MinimapButton.frame = b
	return true
end
