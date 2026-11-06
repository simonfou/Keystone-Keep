local addonName, ns = ...

-- The only code that reaches the client's model API (ModelScene and its
-- actors). Every function answers nil or false when the API is not there,
-- and the tower then keeps its 2D look.
--
-- Framing: the actor's bounding box is centred on the origin and the
-- camera stands back far enough to hold the sphere around it, looking
-- down at Model.PITCH, with a directional light along its view.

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

-- Set once a scene could not be made: the client lacks the API.
local missing = false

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

-- Whether actor took the creature display.
function Model.load(actor, display)
	local ok, success = pcall(actor.SetModelByCreatureDisplayID, actor, display)
	return ok and Client.unsecret(success) ~= false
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

-- The actor's bounding box as a table of six numbers (the low corner,
-- then the high one), or nil. The client answers six numbers or two
-- vectors, and nothing for a model with no geometry; a box that is flat
-- on its height or holds no volume is no box.
function Model.box(actor)
	local ok, x1, y1, z1, x2, y2, z2 = pcall(actor.GetActiveBoundingBox, actor)
	if not ok then
		return nil
	end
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

-- The camera position for a box and its distance from the box's centre:
-- zoom times the distance at which the field of view holds the sphere
-- around the box. Pure.
function Model.camera(box, zoom, pitch)
	local dx, dy, dz = box[4] - box[1], box[5] - box[2], box[6] - box[3]
	local r = sqrt(dx * dx + dy * dy + dz * dz) / 2
	local d = (zoom or 1) * r / sin(Model.FOV / 2)
	local p = pitch or Model.PITCH
	return -d * cos(p), 0, d * sin(p), d
end

local function place(scene, actor, box, zoom)
	local p = Model.PITCH
	local x, y, z = Model.camera(box, zoom, p)
	actor:SetUseCenterForOrigin(true, true, true)
	actor:SetPosition(0, 0, 0)
	actor:SetYaw(YAW)
	scene:SetCameraPosition(x, y, z)
	scene:SetCameraOrientationByYawPitchRoll(0, p, 0)
	scene:SetCameraFieldOfView(Model.FOV)
	scene:SetCameraNearClip(NEAR_CLIP)
	scene:SetCameraFarClip(FAR_CLIP)
	scene:SetLightVisible(true)
	scene:SetLightType(LIGHT_DIRECTIONAL)
	scene:SetLightDirection(cos(p), 0, -sin(p))
	scene:SetLightAmbientColor(AMBIENT, AMBIENT, AMBIENT)
	scene:SetLightDiffuseColor(DIFFUSE, DIFFUSE, DIFFUSE)
end

-- Frames the loaded actor's box in the scene; whether every call took.
function Model.frame(scene, actor, box, zoom)
	return (pcall(place, scene, actor, box, zoom))
end

-- Pauses or resumes the scene's animations, never the game's own pause.
function Model.pause(scene, paused)
	pcall(scene.SetPaused, scene, paused, false)
end

-- Plays AnimationData id anim on the actor. Optional: an actor without
-- SetAnimation keeps its model as it is.
function Model.animate(actor, anim)
	local set = actor.SetAnimation
	if type(set) == "function" then
		pcall(set, actor, anim)
	end
end
