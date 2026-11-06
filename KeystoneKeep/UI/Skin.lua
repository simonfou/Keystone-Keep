local addonName, ns = ...

-- The tower's 3D model, drawn through Compat/Model.lua. While shown() is
-- true the board leaves the tower's square out; otherwise the square is
-- the tower's look.

local Skin = {}
ns.Skin = Skin

function Skin.create(canvas, board) end

function Skin.reset() end

function Skin.render(world, scale, towerPx) end

function Skin.shown()
	return false
end
