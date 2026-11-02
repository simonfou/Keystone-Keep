local addonName, ns = ...

-- The Warrior's class set, registered as Content.sets.WARRIOR. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 1 (1001-1999, docs/classes.md): abilities
-- 1001-1399, statuses 1400-1449, buffs 1450-1499, counters
-- 1500-1549, wards 1600-1699, pets 1700-1799, kinds 1800-1999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("WARRIOR", visuals, areaVisuals).
