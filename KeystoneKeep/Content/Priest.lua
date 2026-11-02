local addonName, ns = ...

-- The Priest's class set, registered as Content.sets.PRIEST. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 5 (5001-5999, docs/classes.md): abilities
-- 5001-5399, statuses 5400-5449, buffs 5450-5499, counters
-- 5500-5549, wards 5600-5699, pets 5700-5799, kinds 5800-5999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("PRIEST", visuals, areaVisuals).
