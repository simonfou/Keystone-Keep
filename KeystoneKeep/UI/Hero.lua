local addonName, ns = ...

-- The player's own character, dressed in the outfit a class's best
-- keystone gives (Skin.outfit), or the armour of the outfit the player
-- chose for the class (UI/Outfit.lua): an object with a scene and a state
-- of its own, one for the board (UI/Skin.lua) and one for the main menu
-- (UI/MenuHero.lua).
--
-- Every item's data is requested and waited for, then the unit's model is
-- loaded, undressed and dressed, and the gates (no try-on refused, the
-- model and its geometry ready, every slot read back as the outfit
-- dresses it, or every try-on answered Success where the client has no
-- reader, a settle, a framing) pass before state is "shown". The owner
-- raises the holder's alpha above 0 (setAlpha) only then. Anything that
-- may have touched the model (hidden(), the player's model changing)
-- drops the alpha to 0 at once and dresses it again. The client can
-- withhold the player's model for a while, around a loading screen for
-- one, so a failed hero is loaded again after RETRY_SECONDS or at once
-- when the model changes. Items' data is not asked for twice: that
-- failure lasts until the next start.
--
-- The owner steps it once a frame while it is under way or waits to try
-- again, and gets told of three things: onMade(holder, scene), once the
-- frames exist; onDim(), when the alpha goes to 0 and a new load or dress
-- may follow; onShown(), when state turns "shown".

local Hero = {}
ns.Hero = Hero
Hero.__index = Hero

local min = math.min

-- The longest gap between two polls a wait counts: steps stop while the
-- owner is hidden.
local POLL_GAP = 0.25
-- The waits, in seconds of steps: the items' data, the unit's model, and
-- the settle after dressing (at least, at most). A try-on that waits on
-- data is tried again every REDRESS_GAP.
local ITEM_SECONDS = 6
local UNIT_SECONDS = 3
-- Seconds of steps a failed hero's stand-in shows before the next try.
local RETRY_SECONDS = 5
local SETTLE_MIN = 0.5
local SETTLE_MAX = 3
local REDRESS_GAP = 0.5

-- The steps a hero fails at: its items' data, the unit's model, a try-on
-- refused (or a dress call that raised), the settle, the framing.
local FAILED_ITEMS, FAILED_UNIT, FAILED_TRY_ON, FAILED_SETTLE, FAILED_FRAMING = 1, 2, 3, 4, 5
Hero.FAILED_ITEMS, Hero.FAILED_UNIT, Hero.FAILED_TRY_ON = FAILED_ITEMS, FAILED_UNIT, FAILED_TRY_ON
Hero.FAILED_SETTLE, Hero.FAILED_FRAMING = FAILED_SETTLE, FAILED_FRAMING

-- The INVSLOT of the slots read back empty on a dressed hero when its
-- outfit leaves them bare: the head, the shoulders, and the shirt, back
-- and tabard no outfit holds.
local BARE = { 1, 3, 4, 15, 19 }

local function now()
	local Api = ns.Api
	return Api and Api.time() or 0
end

-- Whether the client is one the hero dresses on.
function Hero.client()
	local Client = ns.Client
	return Client ~= nil and Client.key == "forever"
end

-- Every hero made, for the player's model changes.
local heroes = {}

local function nothing() end

-- A hero with no frames yet: they are made under its parent, which the
-- owner sets, by make() or the first start. room is how many times as far
-- as its box asks the camera stands.
--
-- state is "none", "items" (waiting for the items' data), "unit" (the
-- unit's model loading), "dress" (dressed, settling), "shown" or
-- "failed", and failed the FAILED_* step it stopped at, 0 while none did.
function Hero.new(room)
	local h = setmetatable({
		room = room, state = "none", failed = 0, visible = false, alpha = 0,
		onMade = nothing, onDim = nothing, onShown = nothing,
		-- The outfit: item ids, "item:<id>" links, the hand each takes
		-- (nil: wherever it goes) and the slot read back; and the slots of
		-- BARE it leaves empty.
		n = 0, bareN = 0, ids = {}, links = {}, hands = {}, slots = {}, bare = {},
		-- The tier 1 slots the class has unlocked, then those its run's win
		-- would unlock: start's, filled again at each one.
		tier1 = {},
		waited = 0, polledAt = 0, dressedAt = 0,
		-- Whether the client took the current load of the unit's model.
		taken = false,
		-- Whether the last dress waits on data, whether every try-on of it
		-- answered Success, and whether the next step dresses again.
		pending = false, sure = false, redress = false,
	}, Hero)
	heroes[#heroes + 1] = h
	return h
end

-- Makes the holder, scene and actor once; whether they exist.
function Hero:make()
	if not self.holder then
		local Model = ns.Model
		if not Model or not self.parent then
			return false
		end
		local holder, scene, actor = Model.newHero(self.parent)
		if not holder then
			return false
		end
		self.holder, self.scene, self.actor = holder, scene, actor
		self.onMade(holder, scene)
		scene:Hide()
		holder:Hide()
		self.visible, self.alpha = false, 0
	end
	return true
end

function Hero:setAlpha(alpha)
	if self.holder and alpha ~= self.alpha then
		self.holder:SetAlpha(alpha)
		self.alpha = alpha
	end
end

-- The holder's alpha to 0, at once: nothing the hero holds shows.
function Hero:dim()
	self:setAlpha(0)
	self.onDim()
end

local function hide(self)
	self:dim()
	if self.visible then
		self.scene:Hide()
		self.holder:Hide()
		self.visible = false
	end
end

-- The holder and the scene shown, at alpha 0: a hidden scene may not
-- load its model.
local function unhide(self)
	if not self.visible then
		self.holder:Show()
		self.scene:Show()
		self.visible = true
	end
end

function Hero:stop()
	hide(self)
	self.state, self.n, self.failed = "none", 0, 0
	self.attack, self.cast = nil, nil
end

-- Gives the hero up at step (a FAILED_* value), until the next try.
local function fail(self, step)
	hide(self)
	self.state, self.failed = "failed", step
	self.waited, self.polledAt = 0, now()
end

-- Whether a load is under way, the first or one after a failure.
function Hero:busy()
	local state = self.state
	return state == "items" or state == "unit" or state == "dress"
end

-- Whether a failed hero will be loaded again by itself.
function Hero:retries()
	return self.state == "failed" and self.failed ~= FAILED_ITEMS
end

-- The class's best keystone as the saved progress holds it; 0 without
-- one.
local function bestOf(class)
	local Main = ns.Main
	local best = Main and Main.best and Main.best(class)
	return type(best) == "number" and best or 0
end

-- Starts dressing class's hero entry: requests every item of its outfit,
-- and those a win of keystone would earn (none when nil), the set's piece
-- or weapon and the tier 1 pieces it would unlock, for the end screen to
-- name.
function Hero:start(class, entry, keystone)
	local Model, Api, Skin = ns.Model, ns.Api, ns.Skin
	if not entry or not Hero.client() or not Model or not Api or not Api.canLoadItems() or not self:make() then
		return
	end
	local best = bestOf(class)
	local Outfit, Achievements = ns.Outfit, ns.Achievements
	local wear = Outfit and Outfit.wear(class, Api.playerFaction())
	local unlocked = Achievements and Achievements.tier1(class, self.tier1)
	local ids, slots = self.ids, self.slots
	local n = Skin.outfit(entry, best, ids, self.hands, slots, wear, unlocked, Skin.gift(class))
	if n == 0 then
		return
	end
	for i = 1, n do
		self.links[i] = "item:" .. ids[i]
		Api.requestItem(ids[i])
	end
	self.n = n
	local m = 0
	for k = 1, #BARE do
		local slot, held = BARE[k], false
		for i = 1, n do
			if slots[i] == slot then
				held = true
			end
		end
		if not held then
			m = m + 1
			self.bare[m] = slot
		end
	end
	self.bareN = m
	if type(keystone) == "number" then
		if keystone > best then
			local reward = Skin.rewardItem(class, keystone)
			if reward then
				Api.requestItem(reward)
			end
		end
		if Achievements and entry.tier1 then
			for slot in pairs(Achievements.tier1By(class, keystone, self.tier1)) do
				local id = entry.tier1[slot]
				if id then
					Api.requestItem(id)
				end
			end
		end
	end
	self.zoom, self.attack, self.cast = entry.zoom, entry.attack, entry.cast
	self.race = Skin.heroRace(class, Api.playerRaceID(), Api.playerFaction())
	self.state, self.waited, self.polledAt, self.redress, self.failed = "items", 0, now(), false, 0
end

-- Seconds of steps the current state has waited.
local function wait(self)
	local t = now()
	self.waited = self.waited + min(t - self.polledAt, POLL_GAP)
	self.polledAt = t
	return self.waited
end

local function dress(self)
	local result, sure = ns.Model.dress(self.actor, self.links, self.hands, self.n)
	if result == "failed" then
		fail(self, FAILED_TRY_ON)
		return
	end
	self.pending, self.sure, self.redress, self.dressedAt = result == "pending", sure, false, self.waited
end

-- Whether the dressed hero wears its whole outfit: every slot read back
-- and the bare ones empty, or, on a client without the reader, every
-- try-on answered Success.
local function worn(self)
	local all = ns.Model.wears(self.actor, self.slots, self.n, self.bare, self.bareN)
	if all == nil then
		return self.sure
	end
	return all
end

local function advance(self)
	local Model = ns.Model
	if self.state == "items" then
		local Api = ns.Api
		for i = 1, self.n do
			if not Api.itemCached(self.ids[i]) then
				if wait(self) >= ITEM_SECONDS then
					fail(self, FAILED_ITEMS)
				end
				return
			end
		end
		unhide(self)
		self.state, self.waited, self.polledAt = "unit", 0, now()
		self.taken = Model.loadUnit(self.actor, self.race)
	elseif self.state == "unit" then
		if self.taken and Model.loaded(self.actor) then
			self.state, self.waited, self.polledAt = "dress", 0, now()
			dress(self)
		elseif wait(self) >= UNIT_SECONDS then
			fail(self, FAILED_UNIT)
		elseif not self.taken then
			-- A refusal says the model is not ready yet, as a slow load does.
			self.taken = Model.loadUnit(self.actor, self.race)
		end
	elseif self.state == "dress" then
		if self.redress then
			self.waited, self.polledAt = 0, now()
			dress(self)
			return
		end
		local waited = wait(self)
		if self.pending then
			if waited - self.dressedAt >= REDRESS_GAP then
				dress(self)
			end
		elseif waited - self.dressedAt >= SETTLE_MIN and Model.ready(self.actor) and worn(self) then
			if Model.frameHero(self.scene, self.actor, (self.zoom or 1) * self.room) then
				self.state, self.failed = "shown", 0
				self.onShown()
			else
				fail(self, FAILED_FRAMING)
			end
			return
		end
		if self.state == "dress" and waited >= SETTLE_MAX then
			fail(self, FAILED_SETTLE)
		end
	end
end

-- One frame's share of the load, and of the wait before the next try.
function Hero:step()
	if self:retries() and wait(self) >= RETRY_SECONDS then
		self.state, self.waited, self.polledAt = "items", 0, now()
	end
	if self:busy() then
		advance(self)
	end
end

-- The owner hidden: whatever the hero wears is dressed again before it
-- shows.
function Hero:hidden()
	if self.state == "shown" or self.state == "dress" then
		self:dim()
		self.state, self.redress = "dress", true
		self.waited, self.polledAt = 0, now()
	end
end

-- The player's model changed (gear, a mount, a form): the unit's model is
-- loaded and dressed again before it shows.
function Hero:modelChanged()
	local state = self.state
	if state == "unit" or state == "dress" or state == "shown" or self:retries() then
		self:dim()
		self.state, self.waited, self.polledAt = "items", 0, now()
	end
end

-- "none", "loading", "shown" or "failed", and the step it failed at (0
-- unless it failed). A retry still answers "failed".
function Hero:status()
	if self:busy() and self.failed == 0 then
		return "loading", 0
	end
	if self.failed ~= 0 then
		return "failed", self.failed
	end
	return self.state, self.failed
end

-- The player's model changing: every hero dresses again.
function Hero.onUnitModel(unit)
	if unit ~= "player" then
		return
	end
	for i = 1, #heroes do
		heroes[i]:modelChanged()
	end
end

-- The client has one handler an event, so it tells every hero.
if ns.events and Hero.client() then
	ns.events.UNIT_MODEL_CHANGED = Hero.onUnitModel
end
