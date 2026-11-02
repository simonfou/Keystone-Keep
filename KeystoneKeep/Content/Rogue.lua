local addonName, ns = ...

-- The Rogue's class set, registered as Content.sets.ROGUE. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 4 (4001-4999, docs/classes.md): abilities
-- 4001-4399, statuses 4400-4449, buffs 4450-4499, counters
-- 4500-4549, wards 4600-4699, pets 4700-4799, kinds 4800-4999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("ROGUE", visuals, areaVisuals).
