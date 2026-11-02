local addonName, ns = ...

-- The Druid's class set, registered as Content.sets.DRUID. While this file
-- registers no set, the game and the tests skip the class.
-- Ids come from block 9 (9001-9999, docs/classes.md): abilities
-- 9001-9399, statuses 9400-9449, buffs 9450-9499, counters
-- 9500-9549, wards 9600-9699, pets 9700-9799, kinds 9800-9999.
-- Tags are class-local from Defs.TAG_LOCAL, marks from 2^0. Looks go
-- through Content.addVisuals("DRUID", visuals, areaVisuals).
