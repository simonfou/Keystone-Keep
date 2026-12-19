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

-- Tags and marks are bits 2^0 .. 2^29: a tags or marks field is a sum of
-- them below 2^30, and a filter names one of them.
Defs.BIT_TOP = 536870912
Defs.BITS_MAX = 1073741823

-- Ability tags, one bit each; an ability's tags field is their sum. Bits
-- 2^0 .. 2^11 are shared: the engine, the neutral cards and the Keep read
-- them, and they mean the same in every class. LIGHTNING, SHOCK and CHAIN
-- mean something only to the Shaman's content; other classes leave those
-- bits unused. Bits 2^12 .. 2^29 (TAG_LOCAL and up) are class-local: each
-- class names its own, and a run only ever sees one class's content.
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
Defs.TAG_CHAIN = 1024
Defs.TAG_PLACE = 2048
Defs.TAG_LOCAL = 4096

-- What an ability does when it fires.
Defs.ACT_STRIKE = 1     -- one target from the selector
Defs.ACT_CHAIN = 2      -- a first target, then jumps
Defs.ACT_AREA = 3       -- every enemy within a radius of the origin
Defs.ACT_FIELD = 4      -- every enemy on the field
Defs.ACT_INTERRUPT = 5  -- the casting enemy in range whose cast ends first
Defs.ACT_BUFF = 6       -- a keep buff, while any enemy is alive
Defs.ACT_PLACE = 7      -- the placeable: a ward at a point the player picks
Defs.ACT_SUMMON = 8     -- pets at the owner
Defs.ACT_TOTEMS = 9     -- a burst around every live totem, then every totem dropped fresh
Defs.ACT_DROP = 10      -- a ward at a selected enemy, or ahead of it on its path
Defs.ACTS = 10

-- Where an area is centred (origin): the owner, the live totem of an
-- element (1 .. ELEMENTS), the entity a trigger aimed it at, or the keep
-- allies (the tower and the live pets) with the most enemies around them.
Defs.ORIGIN_OWNER = 0
Defs.ORIGIN_TARGET = 5
Defs.ORIGIN_ALLY = 6

-- An ability's priority (prio, 1 .. 15): the row loop fires the rows
-- below this one first and those above it last.
Defs.PRIO_NORMAL = 8

-- Totem elements: one slot each.
Defs.EARTH = 1
Defs.FIRE_ELEM = 2
Defs.WATER = 3
Defs.AIR = 4
Defs.ELEMENTS = 4

-- Enemy creature types, the client's CreatureType ids (0: none). Content
-- data only: the board and the codex may show them.
Defs.CREATURE_BEAST = 1
Defs.CREATURE_DRAGONKIN = 2
Defs.CREATURE_DEMON = 3
Defs.CREATURE_ELEMENTAL = 4
Defs.CREATURE_GIANT = 5
Defs.CREATURE_UNDEAD = 6
Defs.CREATURE_HUMANOID = 7
Defs.CREATURE_CRITTER = 8
Defs.CREATURE_MECHANICAL = 9
Defs.CREATURE_MAX = 9

-- Enemy cast kinds.
Defs.CAST_BOLT = 1      -- damage to the tower
Defs.CAST_HEAL = 2      -- heals the most hurt enemy within castRange
Defs.CAST_SUMMON = 3    -- calls castCount enemies of kind castEnemy beside it

-- Trigger events. A trigger listens to one of them, optionally filtered by
-- the ability's tags, the ability itself, (for damage over time) the
-- status, (for a death) a status the dead enemy carried, the target's
-- mark or the school, and runs one effect.
Defs.ON_HIT = 1         -- a keep ability's hit landed
Defs.ON_CRIT = 2        -- that hit was a crit
Defs.ON_KILL = 3        -- that hit killed
Defs.ON_CAST = 4        -- a keep ability fired
Defs.ON_DOT = 5         -- a damage-over-time tick
Defs.ON_HIT_TAKEN = 6   -- a melee enemy hit the tower (with ranged, any enemy hit)
Defs.ON_WAVE = 7        -- a wave started
Defs.ON_EXPIRE = 8      -- a ward's or pet's life ran out
Defs.ON_DEATH = 9       -- an enemy died, from any source
Defs.ON_BREAK = 10      -- a hit emptied a shield buff on the tower
Defs.ON_BLOCK = 11      -- the tower blocked a melee hit
Defs.ON_DODGE = 12      -- the tower dodged a melee hit
Defs.ON_ALLY_HIT = 13   -- a melee enemy hit a ward or a pet
Defs.ON_EVENTS = 13

-- Trigger effects; a, b and c are the trigger's parameters.
Defs.EFF_ECHO = 1       -- the same ability again on the same target, a ticks later, at b bp
Defs.EFF_EXTRA = 2      -- ability a (0: the same) b times now on the same target, at c bp
Defs.EFF_COUNTER = 3    -- counter a gains b; at its cap, ability c fires and the counter empties
Defs.EFF_RESET = 4      -- ability a is ready at once; with a 0, a row the mode b picks (tag c)
Defs.EFF_BUFF = 5       -- keep buff a
Defs.EFF_ZAP = 6        -- if counter a holds any, ability b hits the attacker and spends one
Defs.EFF_LATER = 7      -- ability a fires b ticks later at c bp, choosing its own target
Defs.EFF_CUT = 8        -- ability a's cooldown (0: every row with tag c) loses b ticks
Defs.EFF_HEAL = 9       -- the tower heals a bp of its maximum health
Defs.EFF_CLEAVE = 10    -- ability a (0: the same) at the nearest other enemy within b of the target, at c bp
Defs.EFF_STATUS = 11    -- status a on the target
Defs.EFF_SPREAD = 12    -- the dead target's status a to the b nearest enemies within c that lack it
Defs.EFF_SPEND = 13     -- counter a loses b (0: all it holds)
Defs.EFF_READY = 14     -- counter a gains b; at its cap, ability c is ready at once and the counter empties
Defs.EFF_LATER_AT = 15  -- ability a fires b ticks later at the target, at c bp
Defs.EFF_POOL = 16      -- pool status a on the target gains b bp of the event's amount (c: keep or add)
Defs.EFF_REFLECT = 17   -- the target takes b bp of the event's amount
Defs.EFF_SHIELD = 18    -- shield buff a gains b bp of the class unit, up to its base cap
Defs.EFFECTS = 18

-- Triggers queued from a trigger's own actions stop at this depth.
Defs.TRIGGER_DEPTH = 3
-- The most an echo or extra attack can scale its ability, in bp.
Defs.TRIGGER_POWER_MAX = 100000

-- Selector stages: a filter and a score. Stages run in order; the first
-- stage that finds a target wins. An Area's or a Field's one stage is a
-- filter only.
Defs.F_ANY = 0
Defs.F_ELITE = 1        -- elite or boss
Defs.F_LACKS = 2        -- lacks the status named by the stage parameter
Defs.F_MARK = 3         -- carries the mark bit named by the stage parameter
Defs.F_NOMARK = 4       -- does not carry that mark bit
Defs.FILTERS = 4

Defs.S_NEAREST = 1      -- the closest to the owner
Defs.S_HPMAX = 2        -- the most health
Defs.S_FARTHEST = 3     -- the farthest from the owner
Defs.S_HPMIN = 4        -- the least health
Defs.S_HPLOW = 5        -- the lowest share of its maximum health
Defs.S_RANDOM = 6       -- one at random (the PICK stream)
Defs.S_DENSE = 7        -- the one nearest the centre of the fullest grid cell
Defs.S_MARKS = 8        -- the most entries carrying the Mark stage's mark, then stacks
Defs.SCORES = 8

-- A status entry stacks at most this many times.
Defs.STACK_MAX = 100
-- A status's damage taken applies to: hits and ticks, ticks only, hits
-- only.
Defs.TAKEN_ALL = 0
Defs.TAKEN_TICKS = 1
Defs.TAKEN_HITS = 2

-- Statuses on enemies: mark bits a status can carry. Bits 2^0 .. 2^17
-- are class-local (MARK_LOCAL_MAX is all of them): each class names its
-- own, and the Shaman's are FLAME and STORM. A status carries class-local
-- marks only.
Defs.MARK_FLAME = 1
Defs.MARK_STORM = 2
Defs.MARK_LOCAL_MAX = 262143
-- Bits 2^18 .. 2^29 are shared marks: the engine reads them from an
-- enemy's state or its spec (Target.hasMark), never from a status, so no
-- status carries them and no hit spends them. HELD: rooted or stunned.
-- FROZEN: stunned by a freeze. LOW: health at or below rules.lowHpBp
-- of its maximum. WALKING: on the move, not held, casting or slowed to a
-- stop. CASTER: its spec has a cast. UNHOLY: Undead or Demon. Bit 2^24
-- names no mark.
Defs.MARK_HELD = 536870912
Defs.MARK_STUNNED = 268435456
Defs.MARK_FROZEN = 134217728
Defs.MARK_LOW = 67108864
Defs.MARK_CASTING = 33554432
Defs.MARK_BOSS = 8388608
Defs.MARK_WALKING = 4194304
Defs.MARK_CASTER = 2097152
Defs.MARK_UNDEAD = 1048576
Defs.MARK_DEMON = 524288
Defs.MARK_UNHOLY = 262144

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
Defs.M_LIFE = 9         -- bp added to the life of wards and pets (by the ally's tags)
Defs.M_MAX_HP = 10      -- bp added to the tower's max health (tag and school 0)
Defs.M_BUFF_DURATION = 11 -- bp added to keep buff duration (by the buff's tags)
Defs.M_RANGE_BP = 12    -- bp added to range, after the arena units of M_RANGE
Defs.M_ARMOR = 13       -- Armor added to the tower's (tag and school 0)
Defs.M_COST = 14        -- points added to an ability's counter cost (never below 0)
Defs.M_TAKEN = 15       -- bp added to the damage the tower takes, before Armor (tag and school 0)
Defs.M_BLOCK = 16       -- bp added to the tower's block chance against melee hits (tag and school 0)
Defs.M_DODGE = 17       -- bp added to the tower's dodge chance against melee hits (tag and school 0)
Defs.M_ARMOR_PEN = 18   -- bp of the target's Armor a hit ignores
Defs.M_CHANCE = 19      -- bp added to the chance of the triggers whose tag is the modifier's
Defs.M_CAP = 20         -- targets added to the cap of an Area or a splash
Defs.M_SHIELD = 21      -- bp added to the absorb cap of shield buffs (by the buff's tags, no school)
Defs.M_LEECH = 22       -- bp of the health a hit or tick removes that heals the tower
Defs.M_LEASH = 23       -- arena units added to a pet's leash (by the pet's tags, no school)
Defs.M_MOVE = 24        -- bp added to a pet's speed (by the pet's tags, no school)
Defs.M_PET_HP = 25      -- bp added to a pet's max health (by the pet's tags, no school)
Defs.M_PET_ARMOR = 26   -- Armor added to a pet's (by the pet's tags, no school)
-- A damage or crit chance modifier with a mark applies only to hits on
-- targets carrying that mark.
Defs.M_MITIGATION = 27  -- bp of each hit on the tower removed after Armor, the fraction carried to its next hit (tag and school 0)
Defs.MOD_STATS = 27

-- Card kinds. A Spell card adds tower abilities or a totem and has ranks;
-- a Talent or Stat card adds its modifiers and triggers once per pick.
-- Rank cards are not content: the draft makes them for owned spells. A
-- kit card is a Spell card the run owns from the start, for the Rank cards
-- of the tower's own abilities or of a starting slot ward.
Defs.CARD_SPELL = 1
Defs.CARD_TALENT = 2
Defs.CARD_STAT = 3
Defs.CARD_KINDS = 3
-- Rarities, Common to Epic, and build families (0: neutral).
Defs.RARITIES = 4
Defs.FAMILIES = 3
-- Card groups: a tower names at most GROUP_MAX, each of 1 .. GROUP_MAX
-- places.
Defs.GROUP_MAX = 8
Defs.MAX_RANK = 4
-- Class tree and Keep node ids: 1 .. NODE_MAX, one bit each in a run's
-- header.
Defs.NODE_MAX = 30
-- A run header's seed and keystone level: 1 .. these.
Defs.SEED_MAX = 2147483646
Defs.KEYSTONE_MAX = 1000

-- Bounds of health and of lives and durations in ticks, in content and
-- after modifiers.
Defs.MAX_HP = 1000000000
Defs.MAX_TICKS = 1000000
-- The largest keystone scaling of enemy health and damage, in bp (x100).
Defs.SCALE_MAX = 1000000
-- Keystone affixes (rules.affixes): the engine rule a row runs, and for a
-- scale row the enemies it reaches (regular ones, or elites and bosses).
-- 5 and 6 stay free for alternates; AFFIX_MAX bounds a row's id.
Defs.AFFIX_SCALE, Defs.AFFIX_WOUND, Defs.AFFIX_BOLSTER, Defs.AFFIX_RAGE = 1, 2, 3, 4
Defs.AFFIX_REGULAR, Defs.AFFIX_BOSSES = 1, 2
Defs.AFFIX_MAX = 8
-- The rarity a guaranteed draft offer has at least.
Defs.RARE = 3

-- Base crit: 5% for x1.5.
Defs.BASE_CRIT = 500
Defs.BASE_CRIT_MULT = 15000

-- The tower dodges at most this share of melee hits; block takes what
-- dodge leaves of 10000.
Defs.DODGE_MAX = 7500
-- The largest share of a hit the tower's mitigation removes, in bp.
Defs.MITIGATION_MAX = 9000

-- Control: immunity to root and stun after either ends.
Defs.CC_IMMUNE_TICKS = 40
Defs.BOSS_TAUNT_TICKS = 60
Defs.BOSS_SLOW_SCALE = 5000
-- What a freeze does to a boss instead: a slow of this strength for its
-- stun's ticks.
Defs.FREEZE_BOSS_SLOW = 2500
-- The kind of the stun an enemy is under (its ctlBits): one that any
-- damage ends, a freeze.
Defs.CTL_BREAKABLE = 1
Defs.CTL_FROZEN = 2
-- Screen-wide and ultimate hits on a boss, and a boss's share of the boost
-- of an ultimate buff.
Defs.BOSS_FIELD_SCALE = 2500
Defs.BOSS_ULT_SHARE = 2500

-- Pets choose a new target at most this often.
Defs.RETARGET_TICKS = 20

Defs.BP = 10000

-- Every damage value is clamped here, so no product in the pipeline
-- reaches 2^53 and every stored value fits 32 bits.
Defs.DAMAGE_CAP = 268435456
