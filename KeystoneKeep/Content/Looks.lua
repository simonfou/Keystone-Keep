local addonName, ns = ...

-- Presentation only, outside the hashed content, like Content.visual.
-- Content.towerColor gives a class's tower a colour of its own, read
-- through the run header's class, where classes share a tower kind.

local Content = ns.Content or {}
ns.Content = Content

Content.towerColor = {
  WARRIOR = { r = 199, g = 156, b = 110 },
}
