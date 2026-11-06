local addonName, ns = ...

-- Health bars over the elites, the mini-boss and the boss, and the boss's
-- strip along the board's top edge. Board.render calls entity() for each
-- drawn entity whose flags are above 0, with its canvas offsets and size,
-- then finish() once after its entity loop.

local Bars = {}
ns.Bars = Bars

function Bars.create(canvas, board) end

function Bars.reset() end

-- flags sums Defs.FLAG_*; x and y are offsets from the canvas centre, px
-- the entity's drawn size.
function Bars.entity(id, flags, hp, maxHp, x, y, px) end

-- Hides the bars this frame did not use.
function Bars.finish(world, scale) end
