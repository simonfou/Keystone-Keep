local addonName, ns = ...

-- The only code that reaches the client's model API (ModelScene and its
-- actors). Every function answers nil or false when the API is not there,
-- and the tower then keeps its 2D look.
--
-- Framing: the actor's bounding box is centred on the origin and the
-- camera stands back far enough to hold the sphere around it, looking
-- down at Model.PITCH, with a directional light along its view.
--
-- The hero: the player's own character on an actor of its own scene,
-- under a plain holder frame (Model.newHero). The unit's model is
-- loaded (Model.loadUnit), then undressed and dressed one item at a time
-- (Model.dress), and framed from the front (Model.frameHero). Model.ready
-- tells when the dressed model is drawn, and Model.wears whether every
-- slot reads back an item; a client without that reader has only the
-- try-ons' own answers to tell.

local Model = {}
ns.Model = Model

local _G = _G
local Client = ns.Client
local sin, cos, sqrt, huge = math.sin, math.cos, math.sqrt, math.huge

Model.FOV = 0.6
Model.PITCH = 0.35
local YAW = math.pi - 0.5
local NEAR_CLIP, FAR_CLIP = 0.1, 500
local AMBIENT, DIFFUSE = 0.7, 0.8
local LIGHT_DIRECTIONAL = 0
-- A box whose half diagonal is under this is no model to frame.
local MIN_RADIUS = 0.01

-- The hero's camera: level, with a wider field of view, and the fixed
-- place that frames a whole body when the actor gives no box.
local HERO_FOV = 0.7
local HERO_PITCH = 0
local HERO_YAW = math.pi
local HERO_CAMERA_X, HERO_CAMERA_Z = -4.2, 1.1
-- A unit model's box whose height is outside these is no body to frame.
local HERO_HEIGHT_MIN, HERO_HEIGHT_MAX = 0.5, 5
-- Item slots (INVSLOT_*): the main hand, and the ranged slot a bow may
-- take instead of it.
local MAIN_HAND, RANGED = 16, 18
-- Enum.ItemTryOnReason when the client lacks the enum.
local TRY_ON_SUCCESS, TRY_ON_PENDING = 0, 3

local SCENE_METHODS = {
	"CreateActor", "SetCameraPosition", "SetCameraOrientationByYawPitchRoll", "SetCameraFieldOfView",
	"SetCameraNearClip", "SetCameraFarClip", "SetLightVisible", "SetLightType", "SetLightDirection",
	"SetLightAmbientColor", "SetLightDiffuseColor", "SetPaused", "SetFrameLevel", "SetSize", "SetPoint",
	"SetAlpha", "Show", "Hide",
}
local ACTOR_METHODS = {
	"SetModelByCreatureDisplayID", "IsLoaded", "GetActiveBoundingBox", "SetUseCenterForOrigin",
	"SetPosition", "SetYaw",
}
local HOLDER_METHODS = { "SetFrameLevel", "SetAllPoints", "SetAlpha", "Show", "Hide" }
local HERO_METHODS = {
	"SetModelByUnit", "Undress", "TryOn", "IsLoaded", "SetUseCenterForOrigin", "SetPosition", "SetYaw",
}

-- Set once a scene could not be made: the client lacks the API.
local missing = false
-- Set once a hero could not be made.
local heroMissing = false

local function hasAll(obj, methods)
	if type(obj) ~= "table" then
		return false
	end
	for i = 1, #methods do
		if type(obj[methods[i]]) ~= "function" then
			return false
		end
	end
	return true
end

-- A scene and its actor under parent, or nil. A client without the API
-- is warned about once and never asked again.
function Model.newScene(parent)
	if missing then
		return nil
	end
	local ok, scene = pcall(_G.CreateFrame, "ModelScene", nil, parent)
	local actor
	if ok and hasAll(scene, SCENE_METHODS) then
		local made, a = pcall(scene.CreateActor, scene)
		if made and hasAll(a, ACTOR_METHODS) then
			actor = a
		end
	end
	if actor then
		return scene, actor
	end
	missing = true
	if ok and type(scene) == "table" and type(scene.Hide) == "function" then
		scene:Hide()
	end
	Client.warn("MISSING_API", "ModelScene", "models")
	-- Warnings are printed at login; this one comes later, so it is
	-- printed at once.
	if ns.L and ns.Api then
		Client.reportWarnings()
	end
	return nil
end

-- A plain holder frame under parent at alpha 0, a scene in it and the
-- hero's actor, or nil. A client without the API is warned about once
-- and never asked again.
function Model.newHero(parent)
	if heroMissing or missing then
		return nil
	end
	local ok, holder = pcall(_G.CreateFrame, "Frame", nil, parent)
	local scene, actor
	if ok and hasAll(holder, HOLDER_METHODS) then
		holder:SetAlpha(0)
		local made, s = pcall(_G.CreateFrame, "ModelScene", nil, holder)
		if made and hasAll(s, SCENE_METHODS) then
			scene = s
			local got, a = pcall(s.CreateActor, s)
			if got and hasAll(a, HERO_METHODS) then
				actor = a
			end
		end
	end
	if actor then
		return holder, scene, actor
	end
	heroMissing = true
	if scene then
		scene:Hide()
	end
	if ok and type(holder) == "table" and type(holder.Hide) == "function" then
		holder:Hide()
	end
	Client.warn("MISSING_API", "ModelScene:SetModelByUnit", "the tower's hero")
	if ns.L and ns.Api then
		Client.reportWarnings()
	end
	return nil
end

-- Whether actor took the creature display.
function Model.load(actor, display)
	local ok, success = pcall(actor.SetModelByCreatureDisplayID, actor, display)
	return ok and Client.unsecret(success) ~= false
end

-- Loads the player's character on actor, in its own gear, weapons in
-- hand and in its native form, as the race customRaceID names when given;
-- whether the call took (nil or a secret counts as started). A client
-- that raises on the race argument loads the player's own character
-- instead, so a hero never goes missing for it.
function Model.loadUnit(actor, customRaceID)
	if customRaceID then
		local ok, success = pcall(actor.SetModelByUnit, actor, "player", false, true, false, true, false, customRaceID)
		if ok then
			return Client.unsecret(success) ~= false
		end
	end
	local ok, success = pcall(actor.SetModelByUnit, actor, "player", false, true, false, true, false)
	return ok and Client.unsecret(success) ~= false
end

-- The try-on answers Success and DataPending, looked up once.
local trySuccess, tryPending
local function tryOnReasons()
	if not trySuccess then
		local reasons = Client.lookup("Enum.ItemTryOnReason")
		trySuccess, tryPending = TRY_ON_SUCCESS, TRY_ON_PENDING
		if type(reasons) == "table" then
			if type(reasons.Success) == "number" then
				trySuccess = reasons.Success
			end
			if type(reasons.DataPending) == "number" then
				tryPending = reasons.DataPending
			end
		end
	end
	return trySuccess, tryPending
end

-- Undresses actor and tries on links[1..n] in order, each in the hand
-- hands[i] names (nil: wherever the item goes). "failed" when a call
-- raised or the client refused an item, "pending" when it still waits
-- for an item's data, else "ok". The second result is true when every
-- try-on answered Success; an answer of nil or a secret is no refusal
-- and no success, and leaves it false.
function Model.dress(actor, links, hands, n)
	if not pcall(actor.Undress, actor) then
		return "failed", false
	end
	local success, waits = tryOnReasons()
	local pending, sure, handReset = false, true, false
	for i = 1, n do
		local hand = hands[i]
		local ok, reason
		if hand then
			if not handReset then
				handReset = true
				local reset = actor.ResetNextHandSlot
				if type(reset) == "function" then
					pcall(reset, actor)
				end
			end
			ok, reason = pcall(actor.TryOn, actor, links[i], hand)
		else
			ok, reason = pcall(actor.TryOn, actor, links[i])
		end
		if not ok then
			return "failed", false
		end
		reason = Client.unsecret(reason)
		if reason == waits then
			pending = true
		elseif reason == nil then
			sure = false
		elseif reason ~= success then
			return "failed", false
		end
	end
	return pending and "pending" or "ok", sure
end

-- Whether the actor's model is loaded and, where the client tells, its
-- geometry is ready.
function Model.ready(actor)
	if not Model.loaded(actor) then
		return false
	end
	local geo = actor.IsGeoReady
	if type(geo) ~= "function" then
		return true
	end
	local ok, ready = pcall(geo, actor)
	return ok and Client.unsecret(ready) == true
end

local function appearance(get, actor, slot)
	local ok, info = pcall(get, actor, slot)
	info = ok and Client.unsecret(info) or nil
	if type(info) ~= "table" then
		return nil
	end
	local id = Client.unsecret(info.appearanceID)
	return type(id) == "number" and id or 0
end

-- Whether actor wears an item in each of slots[1..n], read back from the
-- client: nil when the client has no reader, false when a slot answers
-- nothing, a secret or no appearance (the client's own UI reads an
-- answer of nothing as an empty slot); an appearance that is not a
-- number above 0, NaN included, is none. A main hand may sit in the ranged
-- slot. Also false when one of bare[1..m], slots the outfit leaves
-- empty, reads back an appearance: the body holds an item it was not
-- dressed in, such as the player's own.
function Model.wears(actor, slots, n, bare, m)
	local get = actor.GetItemTransmogInfo
	if type(get) ~= "function" then
		return nil
	end
	for i = 1, n do
		local slot = slots[i]
		local id = appearance(get, actor, slot)
		if not (id and id > 0) and slot == MAIN_HAND then
			id = appearance(get, actor, RANGED)
		end
		if not (id and id > 0) then
			return false
		end
	end
	for i = 1, m or 0 do
		local id = appearance(get, actor, bare[i])
		if id and id > 0 then
			return false
		end
	end
	return true
end

-- Whether the actor's model has finished loading.
function Model.loaded(actor)
	local ok, done = pcall(actor.IsLoaded, actor)
	return ok and Client.unsecret(done) == true
end

local function finite(v)
	return type(v) == "number" and v == v and v ~= huge and v ~= -huge
end

-- x, y, z of a vector3: a GetXYZ method or x, y and z fields.
local function xyz(v)
	if type(v) ~= "table" then
		return nil
	end
	if type(v.GetXYZ) == "function" then
		local ok, x, y, z = pcall(v.GetXYZ, v)
		if ok then
			return x, y, z
		end
		return nil
	end
	return v.x, v.y, v.z
end

-- The box of six numbers a client's answer gives, or nil.
local function parseBox(x1, y1, z1, x2, y2, z2)
	if type(x1) == "table" then
		local low, high = x1, y1
		x1, y1, z1 = xyz(low)
		x2, y2, z2 = xyz(high)
	end
	if not (finite(x1) and finite(y1) and finite(z1) and finite(x2) and finite(y2) and finite(z2)) then
		return nil
	end
	if x2 < x1 or y2 < y1 or z2 <= z1 then
		return nil
	end
	local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
	if sqrt(dx * dx + dy * dy + dz * dz) / 2 < MIN_RADIUS then
		return nil
	end
	return { x1, y1, z1, x2, y2, z2 }
end

-- The actor's bounding box as a table of six numbers (the low corner,
-- then the high one), or nil. The client answers six numbers or two
-- vectors, and nothing for a model with no geometry; a box that is flat
-- on its height or holds no volume is no box.
function Model.box(actor)
	local ok, x1, y1, z1, x2, y2, z2 = pcall(actor.GetActiveBoundingBox, actor)
	if not ok then
		return nil
	end
	return parseBox(x1, y1, z1, x2, y2, z2)
end

-- The hero's box: nil when the client gives none, false when it gives
-- one that holds no body.
local function heroBox(actor)
	local get = actor.GetActiveBoundingBox
	if type(get) ~= "function" then
		return nil
	end
	local ok, x1, y1, z1, x2, y2, z2 = pcall(get, actor)
	if not ok or x1 == nil then
		return nil
	end
	local box = parseBox(x1, y1, z1, x2, y2, z2)
	if not box then
		return false
	end
	local height = box[6] - box[3]
	if height < HERO_HEIGHT_MIN or height > HERO_HEIGHT_MAX then
		return false
	end
	return box
end

-- The camera position for a box and its distance from the box's centre:
-- zoom times the distance at which the field of view holds the sphere
-- around the box. Pure.
function Model.camera(box, zoom, pitch, fov)
	local dx, dy, dz = box[4] - box[1], box[5] - box[2], box[6] - box[3]
	local r = sqrt(dx * dx + dy * dy + dz * dz) / 2
	local d = (zoom or 1) * r / sin((fov or Model.FOV) / 2)
	local p = pitch or Model.PITCH
	return -d * cos(p), 0, d * sin(p), d
end

-- The camera at x, y, z looking along pitch, and the light along its
-- view.
local function aim(scene, x, y, z, p, fov)
	scene:SetCameraPosition(x, y, z)
	scene:SetCameraOrientationByYawPitchRoll(0, p, 0)
	scene:SetCameraFieldOfView(fov)
	scene:SetCameraNearClip(NEAR_CLIP)
	scene:SetCameraFarClip(FAR_CLIP)
	scene:SetLightVisible(true)
	scene:SetLightType(LIGHT_DIRECTIONAL)
	scene:SetLightDirection(cos(p), 0, -sin(p))
	scene:SetLightAmbientColor(AMBIENT, AMBIENT, AMBIENT)
	scene:SetLightDiffuseColor(DIFFUSE, DIFFUSE, DIFFUSE)
end

local function place(scene, actor, box, zoom)
	local p = Model.PITCH
	local x, y, z = Model.camera(box, zoom, p)
	actor:SetUseCenterForOrigin(true, true, true)
	actor:SetPosition(0, 0, 0)
	actor:SetYaw(YAW)
	aim(scene, x, y, z, p, Model.FOV)
end

-- Frames the loaded actor's box in the scene; whether every call took.
function Model.frame(scene, actor, box, zoom)
	return (pcall(place, scene, actor, box, zoom))
end

-- The whole body from the front: centred from its box when the client
-- gives one, else from the fixed camera with the model's feet at the
-- origin.
local function placeHero(scene, actor, box, zoom)
	local x, y, z
	if box then
		x, y, z = Model.camera(box, zoom, HERO_PITCH, HERO_FOV)
		actor:SetUseCenterForOrigin(true, true, true)
	else
		x, y, z = HERO_CAMERA_X * (zoom or 1), 0, HERO_CAMERA_Z
		actor:SetUseCenterForOrigin(false, false, false)
	end
	actor:SetPosition(0, 0, 0)
	actor:SetYaw(HERO_YAW)
	aim(scene, x, y, z, HERO_PITCH, HERO_FOV)
end

-- Frames the dressed hero; false when its box holds no body or a call
-- failed.
function Model.frameHero(scene, actor, zoom)
	local box = heroBox(actor)
	if box == false then
		return false
	end
	return (pcall(placeHero, scene, actor, box, zoom))
end

-- Pauses or resumes the scene's animations, never the game's own pause.
function Model.pause(scene, paused)
	pcall(scene.SetPaused, scene, paused, false)
end

-- Set once the client raised on a speed: no speed is passed again. Set
-- once the client raised on the plain call and took a speed of 1: every
-- call passes a speed from then on, 1 for a stand.
local speedRefused, plainRefused = false, false

-- Plays AnimationData id anim on the actor at speed (1 when nil), and
-- returns the speed the call was given: a client that raises on a speed
-- gets the plain call at once, and never a speed again; a client that
-- raises on the plain call gets a speed of 1 instead. Optional: an actor
-- without SetAnimation keeps its model as it is, and the answer is nil.
function Model.animate(actor, anim, speed)
	local set = actor.SetAnimation
	if type(set) ~= "function" then
		return nil
	end
	speed = speed or 1
	if not speedRefused and (speed ~= 1 or plainRefused) then
		if pcall(set, actor, anim, nil, speed) then
			return speed
		end
		speedRefused = true
	end
	if plainRefused or pcall(set, actor, anim) then
		return 1
	end
	if not speedRefused and pcall(set, actor, anim, nil, 1) then
		plainRefused = true
	end
	return 1
end

-- How large a kit's particles draw while it plays, against their own
-- size. A cast kit's particles reach past the scene's rectangle, which
-- cuts them along a straight edge in game, even with the hero's scene at
-- three times the body; the scene's size is kept and the particles shrink.
Model.KIT_PARTICLE_SCALE = 0.5

-- Sets or, with nil, lifts the actor's particle scale. Optional: a client
-- without the call, or one that raises, keeps the particles' size; one
-- that refuses nil gets 1, their own size.
local function particleScale(actor, scale)
	local set = actor.SetParticleOverrideScale
	if type(set) ~= "function" then
		return
	end
	if not pcall(set, actor, scale) and scale == nil then
		pcall(set, actor, 1)
	end
end

-- Plays spell visual kit on actor once (oneShot), after clearing the kit
-- it held: the actor keeps one kit at a time. Its particles draw at
-- KIT_PARTICLE_SCALE until clearKit. Whether the kit was given: an actor
-- without SetSpellVisualKit, or a call that raises, plays none and the
-- model keeps what it plays.
function Model.playKit(actor, kit)
	local set = actor.SetSpellVisualKit
	if type(set) ~= "function" then
		return false
	end
	pcall(set, actor, 0)
	particleScale(actor, Model.KIT_PARTICLE_SCALE)
	if pcall(set, actor, kit, true) then
		return true
	end
	particleScale(actor, nil)
	return false
end

-- Clears the actor's kit and its particle scale. A oneShot kit ends by
-- itself, but the client goes on answering its number, so a kit is
-- cleared by the caller.
function Model.clearKit(actor)
	local set = actor.SetSpellVisualKit
	if type(set) == "function" then
		pcall(set, actor, 0)
		particleScale(actor, nil)
	end
end
