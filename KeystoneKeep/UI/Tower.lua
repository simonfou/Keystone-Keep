local addonName, ns = ...

-- The overlay on the tower: its state badge, the ring of a running
-- ultimate and the counter pips. Board.render reports each live entity
-- whose look is hidden (a slot ward that stands for a state) through
-- noteHidden(), then calls render() once after its entity loop with the
-- tower's texture and drawn size.

local Tower = {}
ns.Tower = Tower

function Tower.create(canvas, board) end

function Tower.reset() end

function Tower.onEvent(kind, a, b, x, y, v) end

function Tower.noteHidden(kind, id) end

-- towerTex is nil while the tower is not on the board.
function Tower.render(world, scale, now, towerTex, towerPx) end

-- The tower's opacity for its current state.
function Tower.alpha()
	return 1
end
