local addonName, ns = ...

-- The Hunter's class set, registered as Content.sets.HUNTER. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 3 (3001-3999, docs/classes.md): abilities
-- 3001-3399, statuses 3400-3449, buffs 3450-3499, counters
-- 3500-3549, wards 3600-3699, pets 3700-3799, kinds 3800-3999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("HUNTER", visuals, areaVisuals).
