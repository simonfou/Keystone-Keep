local addonName, ns = ...

-- The outfits the tower's hero can wear in place of the keystone's
-- (Content.outfits), on Forever: which a class may wear, which are
-- unlocked, and the one the player chose for each class, saved as
-- settings.outfits[class] = the outfit's key. No key, a key the content
-- does not hold for the class, or one still locked dresses the keystone's
-- outfit; the saved key stays, so it dresses again once unlocked.
--
-- An outfit unlocks with the achievement step whose reward it is
-- (UI/Achievements.lua); nothing of the unlock is saved here.

local Outfit = {}
ns.Outfit = Outfit

local function outfits()
	local Content = ns.Content
	return Content and Content.outfits
end

local function armourOf(class)
	local Content = ns.Content
	local armour = Content and Content.classArmour
	return armour and armour[class]
end

-- On Forever only, where the hero dresses, and with outfits to wear.
function Outfit.enabled()
	local Client = ns.Client
	return Client ~= nil and Client.key == "forever" and outfits() ~= nil
end

-- Whether class may wear outfit: one of its class's own, or the shared
-- one of its armour type.
local function fits(outfit, class)
	if outfit.class then
		return outfit.class == class
	end
	return outfit.armour ~= nil and outfit.armour == armourOf(class)
end

-- Fills out with the outfits class may wear, in the content's order, and
-- returns how many.
function Outfit.list(class, out)
	local list, n = outfits(), 0
	for i = 1, list and #list or 0 do
		if fits(list[i], class) then
			n = n + 1
			out[n] = list[i]
		end
	end
	for i = n + 1, #out do
		out[i] = nil
	end
	return n
end

-- Whether outfit is unlocked: its achievement step earned.
function Outfit.unlocked(outfit)
	local Achievements = ns.Achievements
	return Achievements ~= nil and Achievements.outfitUnlocked(outfit.key)
end

-- The outfit of key, or nil.
function Outfit.find(key)
	local list = outfits()
	for i = 1, list and #list or 0 do
		if list[i].key == key then
			return list[i]
		end
	end
	return nil
end

local function saved()
	local db = ns.db
	local s = db and db.settings
	local t = s and s.outfits
	return type(t) == "table" and t or nil
end

-- The outfit class wears, unlocked and its own to wear, or nil for the
-- keystone's.
function Outfit.chosen(class)
	local t = saved()
	local key = t and t[class]
	if type(key) ~= "string" then
		return nil
	end
	local list = outfits()
	for i = 1, list and #list or 0 do
		local o = list[i]
		if o.key == key and fits(o, class) then
			return Outfit.unlocked(o) and o or nil
		end
	end
	return nil
end

-- The pieces outfit dresses for a player of faction: its own, or its
-- faction's version, the Alliance one for any other faction.
function Outfit.pieces(outfit, faction)
	if outfit.pieces then
		return outfit.pieces
	end
	local byFaction = outfit.faction
	return byFaction[faction] or byFaction.Alliance
end

-- The pieces class's chosen outfit dresses for a player of faction, or
-- nil for the keystone's outfit.
function Outfit.wear(class, faction)
	local o = Outfit.enabled() and Outfit.chosen(class)
	return o and Outfit.pieces(o, faction) or nil
end

-- outfit's name for a player of faction; nil names the keystone's.
function Outfit.name(outfit, faction)
	local L = ns.L
	if not outfit then
		return L.OUTFIT_KEYSTONE
	end
	if outfit.faction then
		local f = outfit.faction[faction] and faction or "Alliance"
		return L["OUTFIT_" .. outfit.key .. "_" .. f]
	end
	return L["OUTFIT_" .. outfit.key]
end

-- Saves outfit (nil: the keystone's) as class's choice, when class may
-- wear it and it is unlocked, and dresses the hero again. Returns
-- whether it was taken.
function Outfit.choose(class, outfit)
	if not Outfit.enabled() or type(class) ~= "string" then
		return false
	end
	if outfit and not (fits(outfit, class) and Outfit.unlocked(outfit)) then
		return false
	end
	local s = ns.db and ns.db.settings
	if type(s) ~= "table" then
		return false
	end
	if type(s.outfits) ~= "table" then
		s.outfits = {}
	end
	s.outfits[class] = outfit and outfit.key or nil
	local Skin = ns.Skin
	if Skin and Skin.restyle then
		Skin.restyle()
	end
	return true
end

local fit, options = {}, {}

-- Chooses the next outfit class may wear that is unlocked, step 1
-- forward or -1 back, the keystone's among them, wrapping. Returns
-- whether the choice changed.
function Outfit.cycle(class, step)
	if not Outfit.enabled() then
		return false
	end
	local m = Outfit.list(class, fit)
	options[1] = false
	local n = 1
	for i = 1, m do
		if Outfit.unlocked(fit[i]) then
			n = n + 1
			options[n] = fit[i]
		end
	end
	for i = n + 1, #options do
		options[i] = nil
	end
	if n < 2 then
		return false
	end
	local current, at = Outfit.chosen(class) or false, 1
	for i = 1, n do
		if options[i] == current then
			at = i
		end
	end
	return Outfit.choose(class, options[(at - 1 + step) % n + 1] or nil)
end

-- How outfit unlocks, for the setup panel's tooltip: its achievement's
-- goal and name; "" when no achievement unlocks it.
function Outfit.howTo(outfit)
	local Achievements = ns.Achievements
	local row = Achievements and Achievements.outfitStep(outfit.key)
	if not row then
		return ""
	end
	return string.format(ns.L.OUTFIT_HOW_FMT, Achievements.goal(row), Achievements.name(row))
end
