local addonName, ns = ...

-- Presentation only, outside the hashed content: the creature displays
-- the tower's 3D model shows, keyed by class. A class with no entry keeps
-- the 2D tower.

local Content = ns.Content or {}
ns.Content = Content

Content.skins = {}
