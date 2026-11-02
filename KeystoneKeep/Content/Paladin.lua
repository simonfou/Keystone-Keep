local addonName, ns = ...

-- The Paladin's class set, registered as Content.sets.PALADIN. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 2 (2001-2999, docs/classes.md): abilities
-- 2001-2399, statuses 2400-2449, buffs 2450-2499, counters
-- 2500-2549, wards 2600-2699, pets 2700-2799, kinds 2800-2999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("PALADIN", visuals, areaVisuals).
