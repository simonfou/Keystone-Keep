local addonName, ns = ...

-- The hero's figure on the main menu (UI/Panels.lua's setup screen), in a
-- place of its own between the class line and the outfit line: the class
-- on the menu, dressed as its run would dress it (UI/Hero.lua), on a
-- scene that takes no mouse and draws under the menu's text.
--
-- The place is MIN_HIGH to MAX_HIGH units high, or 0 where the menu would
-- have to shrink past its least scale to hold MIN_HIGH, and there is none
-- on a client where no hero dresses. Nothing in the menu moves while the
-- figure loads or fails: it shows only fully dressed, and after ICON_AFTER
-- seconds without one the class's icon stands in until it is ready.
--
-- The frame under the place runs only while the figure loads, waits to be
-- tried again or owes its icon, and not at all while the menu is closed.

local MenuHero = {}
ns.MenuHero = MenuHero

local floor, min, max = math.floor, math.min, math.max

local MIN_HIGH, MAX_HIGH = 72, 120
-- Under the class line, so that the outfit line, which the menu hangs
-- 14 units plus the place's height under it, keeps the same gap.
local GAP = 7
-- The body's height in the place's: tall helmets take the rest.
local BODY = 0.88
-- The scene's side in places' heights: the client cuts a model at its
-- scene's edges.
local SCENE = 3
-- Where a framed hero's soles draw under its scene's centre, in sides of a
-- scene at the distance its box asks: measured in game on the board's
-- hero (26.9 units at a side of 42), whose body stands centred.
local SOLES = 26.9 / 42
-- The camera's distance in the box's, for a body BODY of the place high.
local ROOM = SCENE * 2 * SOLES / BODY
local ICON, ICON_CROP = 40, 0.08
local ICON_AFTER = 1
-- The longest a frame counts towards the icon.
local FRAME_GAP = 0.25

local Hero = ns.Hero
local hero = Hero.new(ROOM)

local stage, driver, icon
local high = 0
-- What the figure was last started for, and its class.
local key, wanted
-- Seconds of frames without this figure since it was last wanted or on
-- screen. A failure or a retry leaves the count, so that the icon stands
-- until the figure does.
local blank = 0
local ids, hands, slots, tier1 = {}, {}, {}, {}

-- The place's height in an area of areaW by areaH pixels, for a menu of
-- width units whose other lines take base units of height, scaled to fit
-- and never below minScale. Pure.
function MenuHero.height(areaW, areaH, base, width, minScale)
	local s = min(1, areaW / width)
	if areaH / (base + MIN_HIGH) < minScale then
		return 0
	end
	return max(MIN_HIGH, min(MAX_HIGH, floor(areaH / s - base)))
end

local update

-- Shows what the hero's state calls for; whether frames still have to run.
local function sync()
	local shown = hero.state == "shown"
	if shown then
		blank = 0
	end
	hero:setAlpha(shown and 1 or 0)
	local standIn = not shown and wanted ~= nil and blank >= ICON_AFTER
	if standIn then
		icon:Show()
	else
		icon:Hide()
	end
	return hero:busy() or hero:retries() or (not shown and wanted ~= nil and not standIn)
end

function update(_, elapsed)
	hero:step()
	if hero.state ~= "shown" then
		blank = blank + min(elapsed, FRAME_GAP)
	end
	if not sync() then
		driver:SetScript("OnUpdate", nil)
	end
end

local function wake()
	if driver then
		driver:SetScript("OnUpdate", update)
	end
end

-- A figure off the screen may have to be loaded or dressed again.
function hero.onDim()
	wake()
end

function hero.onMade(holder, scene)
	local level = stage:GetFrameLevel()
	holder:SetFrameLevel(level)
	holder:SetAllPoints(stage)
	scene:SetFrameLevel(level)
end

-- Makes the place under anchor, the menu's class line, on panel, whose
-- text draws over it. Whether there is one: false on a client where no
-- hero dresses.
function MenuHero.create(panel, anchor)
	local Api = ns.Api
	if not Hero.client() or not Api or not Api.canLoadItems() then
		return false
	end
	stage = CreateFrame("Frame", nil, panel)
	stage:SetFrameLevel(panel:GetFrameLevel() - 1)
	stage:SetPoint("TOP", anchor, "BOTTOM", 0, -GAP)
	stage:SetSize(1, 1)
	stage:Hide()
	hero.parent = stage
	if not hero:make() then
		stage = nil
		return false
	end
	-- On a frame of its own over the holder, which is at alpha 0 while the
	-- icon stands in.
	driver = CreateFrame("Frame", nil, stage)
	driver:SetAllPoints(stage)
	icon = driver:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER", stage, "CENTER", 0, 0)
	icon:SetSize(ICON, ICON)
	icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
	icon:Hide()
	stage:SetScript("OnHide", function()
		hero:hidden()
		driver:SetScript("OnUpdate", nil)
	end)
	stage:SetScript("OnShow", wake)
	return true
end

-- Gives the place units of height; 0 takes it away.
function MenuHero.resize(units)
	if not stage then
		return
	end
	high = units
	if units == 0 then
		stage:Hide()
		return
	end
	stage:SetSize(units, units)
	local side = SCENE * units
	hero.scene:SetSize(side, side)
	hero.scene:ClearAllPoints()
	-- The soles come to the place's bottom edge.
	hero.scene:SetPoint("CENTER", stage, "BOTTOM", 0, BODY * units / 2)
	stage:Show()
end

-- Dresses the figure as class, unless it already is what class would wear.
function MenuHero.show(class)
	local Api = ns.Api
	if not stage or high == 0 then
		return
	end
	local skins = ns.Content and ns.Content.skins
	local entry = skins and skins[class] and skins[class].hero
	wanted = entry and class or nil
	local next
	if entry then
		local faction = Api.playerFaction()
		local Outfit, Achievements = ns.Outfit, ns.Achievements
		local wear = Outfit and Outfit.wear(class, faction)
		local unlocked = Achievements and Achievements.tier1(class, tier1)
		local n = ns.Skin.outfit(entry, ns.Main.best(class), ids, hands, slots, wear, unlocked, ns.Skin.gift(class))
		next = class .. " " .. tostring(ns.Skin.heroRace(class, Api.playerRaceID(), faction)) .. " "
			.. table.concat(ids, ",", 1, n)
	end
	if next ~= key then
		key, blank = next, 0
		icon:SetTexture(ns.Content.classIcons[class])
		hero:stop()
		hero:start(class, entry)
	end
	sync()
	wake()
end

-- The figure's state for /kk state (Hero:status): "none" where the menu
-- has no place for it.
function MenuHero.status()
	if not stage or high == 0 then
		return "none", 0
	end
	return hero:status()
end
