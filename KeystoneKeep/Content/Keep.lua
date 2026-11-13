local addonName, ns = ...

-- The Keep: the account tree every class's content shares. A node adds
-- its modifiers once per rank, or gives draft uses per run per rank: a
-- Refresh (refresh) or a Banish (banish) to spend in the run's wave
-- drafts. Fortitude and Stoneskin alone change health and Armor: at full
-- ranks the tower has 20% more health and 15 more Armor, about 10% less
-- damage taken for a tower with Armor 40, at armorK 100.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs

Content.keepNodes = {
  { id = 1, ranks = 5, cost = 1, icon = 135987, mods = { { stat = D.M_MAX_HP, value = 400 } } },
  { id = 2, ranks = 5, cost = 1, icon = 135893, mods = { { stat = D.M_ARMOR, value = 3 } } },
  { id = 3, ranks = 3, cost = 1, icon = 134493, refresh = 1 },
  { id = 4, ranks = 3, cost = 1, icon = 136135, banish = 1 },
}
