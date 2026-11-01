local addonName, ns = ...

-- Placeholder content: one tower, three enemies, a short schedule. Distances
-- are in arena units, speeds in 1/256 unit per tick, times in ticks (20 per
-- second). Everything in `fixture` is simulation data and is covered by the
-- content hash; `visual` is presentation only.

local Content = ns.Content or {}
ns.Content = Content

local TOWER, SWARMER, BRUISER, ARCHER = 1, 2, 3, 4

Content.fixture = {
  rules = {
    spawnRadius = 100,
    armorK = 100,
  },
  tower = {
    kind = TOWER, x = 0, y = 0, radius = 8,
    hp = 800, armor = 40,
    range = 60, damage = 30, cooldown = 7,
  },
  enemies = {
    { kind = SWARMER, hp = 40, armor = 0, radius = 2, speed = 160, damage = 6, cooldown = 20, range = 0 },
    { kind = BRUISER, hp = 240, armor = 60, radius = 4, speed = 80, damage = 25, cooldown = 30, range = 0 },
    { kind = ARCHER, hp = 60, armor = 0, radius = 3, speed = 120, damage = 9, cooldown = 30, range = 45 },
  },
  waves = {
    { at = 0, groups = {
      { enemy = SWARMER, count = 8, every = 12, delay = 0 },
    } },
    { at = 300, groups = {
      { enemy = SWARMER, count = 10, every = 8, delay = 0 },
      { enemy = ARCHER, count = 3, every = 40, delay = 20 },
    } },
    { at = 650, groups = {
      { enemy = BRUISER, count = 3, every = 50, delay = 0 },
      { enemy = SWARMER, count = 14, every = 6, delay = 30 },
      { enemy = ARCHER, count = 4, every = 30, delay = 60 },
    } },
  },
}

Content.visual = {
  [TOWER] = { r = 120, g = 160, b = 255, size = 8 },
  [SWARMER] = { r = 200, g = 70, b = 60, size = 2 },
  [BRUISER] = { r = 150, g = 40, b = 30, size = 4 },
  [ARCHER] = { r = 230, g = 170, b = 60, size = 3 },
}
