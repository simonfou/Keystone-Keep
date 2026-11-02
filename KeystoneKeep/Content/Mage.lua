local addonName, ns = ...

-- The Mage's class set, registered as Content.sets.MAGE. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 7 (7001-7999, docs/classes.md): abilities
-- 7001-7399, statuses 7400-7449, buffs 7450-7499, counters
-- 7500-7549, wards 7600-7699, pets 7700-7799, kinds 7800-7999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("MAGE", visuals, areaVisuals).
