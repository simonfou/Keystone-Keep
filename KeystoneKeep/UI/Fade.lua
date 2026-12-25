local addonName, ns = ...

-- How see-through the window is. While the player moves with the mouse
-- anywhere but over it, it fades so the way ahead shows through, and the
-- run plays on; a flight keeps it opaque, as does the mouse over it. In
-- combat, with the setting on, it stays up fainter still and takes no
-- mouse: every click and hover reaches the game behind it. With the
-- setting off, combat hides it (Core/Namespace.lua).
--
-- Giving up the mouse needs no protected call: EnableMouse is refused in
-- combat on protected frames only, and no frame here is one or hangs from
-- one.

local Fade = {}
ns.Fade = Fade

Fade.COMBAT_VARIABLE = "KEYSTONEKEEP_COMBAT_FADE"

local MOVING_ALPHA = 0.5
local COMBAT_ALPHA = 0.2
-- Alpha a second: a fade to half takes 0.2 s.
local SPEED = 2.5

local frame
-- The alpha last set. GetAlpha answers a 32-bit float, which may never
-- equal the one asked for.
local alpha = 1
-- True from the start of a fight the window stays up in to its end.
local inFight = false
-- The frames that gave up the mouse for the fight.
local passing = {}

local function settings()
	return ns.db and ns.db.settings
end

-- Whether combat fades the window instead of hiding it.
function Fade.combatOn()
	local s = settings()
	return type(s) == "table" and s.combatFade == true
end

-- Takes effect from the next fight.
function Fade.setCombatOn(on)
	local s = settings()
	if type(s) ~= "table" or type(on) ~= "boolean" then
		return false
	end
	s.combatFade = on
	ns.Window.optionsChanged()
	return true
end

local function target()
	if inFight then
		return COMBAT_ALPHA
	end
	if ns.Api.playerMoving() and not frame:IsMouseOver() and not ns.Api.onTaxi() then
		return MOVING_ALPHA
	end
	return 1
end

local function onUpdate(_, elapsed)
	local to = target()
	if alpha == to then
		return
	end
	local step = elapsed * SPEED
	if alpha > to then
		alpha = math.max(to, alpha - step)
	else
		alpha = math.min(to, alpha + step)
	end
	frame:SetAlpha(alpha)
end

function Fade.attach(window)
	frame = window
	frame:SetScript("OnUpdate", onUpdate)
end

-- Every frame, shown or not: one that shows later in the fight must not
-- take the mouse either. None is made in a fight: that takes a click on
-- the window. Each is listed before it gives the mouse up, so an error on
-- the way leaves none that leaveCombat would miss.
local function passMouse(f)
	if f:IsMouseEnabled() then
		passing[#passing + 1] = f
		f:EnableMouse(false)
		ns.Api.hideTooltip(f)
	end
	local children = { f:GetChildren() }
	for i = 1, #children do
		passMouse(children[i])
	end
end

-- A fight began with the window up.
function Fade.enterCombat()
	inFight = true
	passMouse(frame)
end

function Fade.leaveCombat()
	inFight = false
	for i = #passing, 1, -1 do
		passing[i]:EnableMouse(true)
		passing[i] = nil
	end
end
