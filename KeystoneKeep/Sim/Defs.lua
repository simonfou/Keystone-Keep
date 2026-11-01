local addonName, ns = ...

-- Codes shared by the simulation and the content. Content is integers only,
-- so every kind of ability, target rule, status, modifier and trigger is one
-- of these numbers. Codes are part of the content hash: never renumber one.

local Sim = ns.Sim

local Defs = {}
Sim.Defs = Defs

-- Entity roles.
Defs.ROLE_TOWER = 1
Defs.ROLE_ENEMY = 2
Defs.ROLE_WARD = 3
Defs.ROLE_PET = 4

-- Enemy flags (sums of these).
Defs.FLAG_ELITE = 1
Defs.FLAG_BOSS = 2

-- Damage schools.
Defs.PHYSICAL = 1
Defs.NATURE = 2
Defs.FIRE = 3
Defs.FROST = 4
Defs.HOLY = 5
Defs.SHADOW = 6
Defs.ARCANE = 7

-- Ability tags, one bit each; an ability's tags field is their sum.
Defs.TAG_SPELL = 1
Defs.TAG_MELEE = 2
Defs.TAG_LIGHTNING = 4
Defs.TAG_SHOCK = 8
Defs.TAG_TOTEM = 16
Defs.TAG_ULT = 32
Defs.TAG_PERIODIC = 64
Defs.TAG_FIELD = 128
Defs.TAG_SWING = 256
Defs.TAG_PET = 512

-- What an ability does when it fires.
Defs.ACT_STRIKE = 1     -- one target from the selector
Defs.ACT_CHAIN = 2      -- a first target, then jumps
Defs.ACT_AREA = 3       -- every enemy within a radius of the origin
Defs.ACT_FIELD = 4      -- every enemy on the field

-- Where an area is centred.
Defs.ORIGIN_OWNER = 0

-- Selector stages: a filter and a score. Stages run in order; the first
-- stage that finds a target wins.
Defs.F_ANY = 0
Defs.F_ELITE = 1        -- elite or boss
Defs.F_LACKS = 2        -- lacks the status named by the stage parameter
Defs.F_MARK = 3         -- carries a status with one of the parameter's mark bits

Defs.S_NEAREST = 1
Defs.S_HPMAX = 2

-- Statuses on enemies: mark bits a status can carry.
Defs.MARK_FLAME = 1

-- Modifier stats. A modifier applies to abilities whose tags include its
-- tag (0: every ability) and whose school is its school (0: any school).
Defs.M_DAMAGE = 1       -- bp added to damage
Defs.M_HASTE = 2        -- bp added to cooldown speed
Defs.M_CRIT = 3         -- bp added to crit chance
Defs.M_CRIT_MULT = 4    -- bp added to the crit multiplier
Defs.M_VS_ELITE = 5     -- bp added to damage against elites and bosses
Defs.M_RANGE = 6        -- arena units added to range
Defs.M_RADIUS = 7       -- bp added to area radius
Defs.M_DURATION = 8     -- bp added to status duration
Defs.MOD_STATS = 8

-- Base crit: 5% for x1.5.
Defs.BASE_CRIT = 500
Defs.BASE_CRIT_MULT = 15000

-- Control: immunity to root and stun after either ends.
Defs.CC_IMMUNE_TICKS = 40
Defs.BOSS_TAUNT_TICKS = 60
Defs.BOSS_SLOW_SCALE = 5000
Defs.BOSS_FIELD_SCALE = 2500

Defs.BP = 10000
