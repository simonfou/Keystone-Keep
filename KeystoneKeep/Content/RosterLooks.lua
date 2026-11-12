local addonName, ns = ...

-- Presentation only, outside the hashed content: the looks of the Scourge
-- and murloc roster, kinds 50-66, which the board draws as tokens
-- (UI/Board.lua). r, g and b are the ring's colour, by the enemy's role;
-- size the simulation's radius in arena units; display the
-- CreatureDisplayInfo id of the portrait; px the portrait's smallest side
-- at the default window; frame the rank whose elite frame surrounds the
-- portrait: "elite" for a lesser boss, "boss" for an end boss. Each kind's
-- name is the locale key ENEMY_<kind>.

local Content = ns.Content

local SWARMER = { 200, 70, 60 }
local RUNNER = { 255, 140, 30 }
local BRUISER = { 170, 110, 70 }
local SHOOTER = { 30, 200, 190 }
local CASTER = { 255, 80, 170 }
local HEALER = { 70, 220, 90 }
local SAPPER = { 255, 30, 30 }
local SUMMONER = { 255, 170, 225 }
local GOLD = { 255, 200, 40 }

local function look(ring, size, display, px, frame)
  return { r = ring[1], g = ring[2], b = ring[3], size = size, display = display, px = px, frame = frame }
end

Content.addVisuals("ROSTER", {
  [50] = look(SWARMER, 2, 31, 16), -- Murloc Forager
  [51] = look(RUNNER, 2, 1762, 16), -- Murloc Coastrunner
  [52] = look(SHOOTER, 2, 346, 20), -- Murloc Hunter
  [53] = look(HEALER, 3, 3619, 20), -- Murloc Oracle
  [54] = look(SWARMER, 2, 1418, 16), -- Plagued Rat
  [55] = look(SWARMER, 2, 158, 16), -- Risen Skeleton
  [56] = look(SAPPER, 3, 1201, 20), -- Bloated Zombie
  [57] = look(BRUISER, 4, 1061, 20), -- Stitched Horror
  [58] = look(CASTER, 3, 915, 20), -- Wailing Banshee
  [59] = look(SUMMONER, 3, 1245, 20), -- Skeletal Summoner
  [60] = look(GOLD, 4, 391, 28, "elite"), -- Murkdeep
  [61] = look(GOLD, 4, 5243, 28, "elite"), -- Old Murk-Eye
  [62] = look(GOLD, 5, 12073, 28, "elite"), -- Rattlegore
  [63] = look(GOLD, 4, 4972, 28, "elite"), -- Lady Sarevess
  [64] = look(GOLD, 5, 7919, 28, "elite"), -- Ras Frostwhisper
  [65] = look(GOLD, 6, 12818, 44, "boss"), -- Ramstein the Gorger
  [66] = look(GOLD, 6, 2837, 44, "boss"), -- Aku'mai
})
