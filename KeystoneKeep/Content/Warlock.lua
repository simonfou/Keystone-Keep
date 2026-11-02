local addonName, ns = ...

-- The Warlock's class set, registered as Content.sets.WARLOCK. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 8 (8001-8999, docs/classes.md): abilities
-- 8001-8399, statuses 8400-8449, buffs 8450-8499, counters
-- 8500-8549, wards 8600-8699, pets 8700-8799, kinds 8800-8999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("WARLOCK", visuals, areaVisuals).
