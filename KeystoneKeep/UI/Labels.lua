local addonName, ns = ...

-- The name and icon of each ability the tower fires, stacked above it for
-- a moment. Board.onEvent passes every drained event on, and Board.isTowerId
-- tells the tower's own events from the others.

local Labels = {}
ns.Labels = Labels

function Labels.create(canvas, board) end

function Labels.reset() end

function Labels.onEvent(kind, a, b, x, y, v) end

function Labels.render(world, scale, now, towerPx) end
