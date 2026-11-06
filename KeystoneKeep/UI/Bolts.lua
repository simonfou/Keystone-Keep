local addonName, ns = ...

-- Bolts in flight and chain arcs, drawn from the shot and arc events to
-- the hit that follows them.

local Bolts = {}
ns.Bolts = Bolts

function Bolts.create(canvas, board) end

function Bolts.reset() end

function Bolts.onEvent(kind, a, b, x, y, v) end

function Bolts.render(scale, now) end
