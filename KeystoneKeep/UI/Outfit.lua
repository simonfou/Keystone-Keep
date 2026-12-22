local addonName, ns = ...

-- The outfits the tower's hero can wear in place of the keystone's
-- (Content.outfits), on Forever: which a class may wear, which are
-- unlocked, and the one the player chose for each class, saved as
-- settings.outfits[class] = the outfit's key. No key, a key the content
-- does not hold for the class, or one still locked dresses the keystone's
-- outfit; the saved key stays, so it dresses again once unlocked.
--
-- For now an outfit unlocks by keystone, a rule of this file alone that
-- the achievements are to replace: a class outfit at a win at keystone
-- CLASS_AT with its class, a shared one at a win at SHARED_AT with a class
-- of its armour type. Both read the bests the profile already holds:
-- nothing of the unlock is saved.

local Outfit = {}
ns.Outfit = Outfit

Outfit.CLASS_AT = 5
Outfit.SHARED_AT = 7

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

-- Whether class may wear outfit: its own class outfit, or the shared one
-- of its armour type.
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

-- The keystone a win unlocks outfit at.
function Outfit.at(outfit)
	return outfit.class and Outfit.CLASS_AT or Outfit.SHARED_AT
end

local function bestOf(class, which, best)
	if class == which then
		return best
	end
	local Main = ns.Main
	local b = Main and Main.best and Main.best(class)
	return type(b) == "number" and b or 0
end

-- Whether outfit is unlocked when class which has best and every other
-- class the best its profile holds.
local function unlockedWith(outfit, which, best)
	local at = Outfit.at(outfit)
	if outfit.class then
		return bestOf(outfit.class, which, best) >= at
	end
	local armour = ns.Content.classArmour
	for class, a in pairs(armour) do
		if a == outfit.armour and bestOf(class, which, best) >= at then
			return true
		end
	end
	return false
end

function Outfit.unlocked(outfit)
	return unlockedWith(outfit, nil, nil)
end

-- The outfits a win of class's that raised its best from before to after
-- unlocked, in the content's order, into out; returns how many.
function Outfit.unlockedBy(class, before, after, out)
	local list, n = outfits(), 0
	for i = 1, list and #list or 0 do
		local o = list[i]
		if fits(o, class) and not unlockedWith(o, class, before) and unlockedWith(o, class, after) then
			n = n + 1
			out[n] = o
		end
	end
	for i = n + 1, #out do
		out[i] = nil
	end
	return n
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

-- How outfit unlocks, for the setup panel's tooltip.
function Outfit.howTo(outfit)
	local L = ns.L
	if outfit.class then
		return string.format(L.OUTFIT_CLASS_HOW_FMT, Outfit.at(outfit), L["CLASS_" .. outfit.class])
	end
	local names = {}
	local classes = ns.Content.classes
	for i = 1, #classes do
		if armourOf(classes[i]) == outfit.armour then
			names[#names + 1] = L["CLASS_" .. classes[i]]
		end
	end
	local n = #names
	local who = n > 1 and table.concat(names, L.LIST_SEP, 1, n - 1) .. L.LIST_LAST .. names[n] or names[1] or ""
	return string.format(L.OUTFIT_SHARED_HOW_FMT, Outfit.at(outfit), who)
end
