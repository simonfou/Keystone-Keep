local addonName, ns = ...

-- The only code that reaches the client's model API (ModelScene and its
-- actors). Every function answers nil or false when the API is not there,
-- and the tower then keeps its 2D look.

local Model = {}
ns.Model = Model

-- A scene and its actor under parent, or nil.
function Model.newScene(parent)
	return nil
end

-- Whether actor took the creature display.
function Model.load(actor, display)
	return false
end

-- The actor's bounding box as six numbers, or nil.
function Model.box(actor)
	return nil
end

-- The camera for a box, or nil.
function Model.camera(box, zoom, pitch)
	return nil
end

function Model.frame(scene, actor, box) end
