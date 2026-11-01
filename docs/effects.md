# Keystone Keep — effect system

How classes, cards and enemies turn into simulation behaviour. Every class
is built from the same small set of primitives; a class that needs a new one
adds it here for all classes. Content describes abilities and statuses as
integer data (codes in `Sim/Defs.lua`); the simulation interprets that data.
Design intent and rules are in [design.md](design.md); this file covers the
mechanics.

## Units

- Time in ticks, 20 per second.
- Distances in 1/256 arena unit inside the simulation; content writes arena
  units and the compiler converts them.
- Percentages in basis points (bp): 10000 = 100%.
- Damage as a power in bp of the class's base unit U, one rank-1 hit of its
  base attack.

## Tick order

1. Inputs queued for this tick.
2. Spawns from the wave schedule.
3. Statuses that are due: damage-over-time ticks and expiry.
4. Enemies: move, then attack.
5. The enemy grid is rebuilt from the new positions.
6. Ability rows fire, in row order.
7. Dead entities leave the spawn-order list and their slots are freed.

A death during a step only clears the entity's `alive` flag; its slot is
freed at the end of the tick, so it can never be reused within that tick.

## Ability rows

Every ability the keep side owns is one row in `world.abl`: the ability spec,
the owner (slot and id), the rank (1-4) and a cooldown accumulator in
bp-ticks.

- Each tick the accumulator drops by the owner's rate for that ability:
  10000 plus the haste modifiers that match its tags and school (never below
  1000). At 0 or below the ability is ready.
- Firing adds the cooldown x 10000. The overshoot carries over, so haste is
  exact: a 20-tick cooldown at +50% haste fires 45 times in 600 ticks.
- A ready ability with no target waits; it fires as soon as one appears.
- A row whose owner died (or whose slot now holds another entity) does
  nothing.

What an ability does when it fires (`act`):

| Act | Effect |
| --- | --- |
| Strike | One target from the selector. |
| Chain | A first target from the selector, then up to `jumps - 1` bounces, each to the nearest enemy not hit yet within `jumpRange` of the last target, `falloff` bp weaker than the hit before. |
| Area | Every enemy within `radius` of the owner, up to `cap`. Waits while the area is empty. |
| Field | Every live enemy, in spawn order. |

## Targeting

Queries read the enemy grid, a 16 x 16 cell index rebuilt once per tick.
Distances are centre to centre. Ties always go to the lower spawn id, and
lists come back cells row by row, spawn order within a cell, so every query
is deterministic.

A selector is up to three stages, tried in order; the first stage that finds
a target wins. Each stage is a filter and a score:

| Filter | Keeps |
| --- | --- |
| Any | every enemy |
| Elite | elites and bosses |
| Lacks | enemies without the named status |
| Mark | enemies carrying a status with the named mark bit |

| Score | Picks |
| --- | --- |
| Nearest | the closest to the owner (a ring walk over the grid that stops early) |
| Most health | the highest current health in range |

Example, Lava Burst: an elite or boss first, else the marked enemy with the
most health, else the nearest enemy.

## Damage pipeline

`Effect.prepare` computes once per firing what does not depend on the
target; `Effect.strike` applies it to each target. Each stage floors:

1. Base: U x the ability's power, x (10000 + rankBp x (rank - 1)) (+35% per
   rank by default), x the echo factor when one applies.
2. Damage modifiers that match the ability's tags and school.
3. Target bonuses: `vsBp` against a target with the `vsMark` mark, the
   elite-and-boss bonus.
4. Crit: 5% base chance plus modifiers, x1.5 plus modifiers.
5. Boss scale: a screen-wide (Field) hit deals 25% to a boss.
6. Armor: damage reduction A / (A + K), rounded in the target's favour,
   minimum 1.

Then the status and the control of the ability, if the target survived.
Damage-over-time ticks never crit and skip stages 1-4: their per-tick value
is fixed when the status is applied (rank and the damage modifiers for the
status's school, with the periodic tag).

## Statuses

Each entity has 6 status entries: spec, end tick, next tick, value.

- Applying a status the target already has refreshes it in place: new end,
  new value, same tick phase. No event.
- Otherwise it takes the first empty entry, or evicts the entry that ends
  first (ties: the lower entry).
- A status can carry mark bits (Flame Shock and Frost Shock both carry the
  flame mark that Lava Burst reads).
- `stDue` on each entity is the next tick one of its statuses ticks or
  ends; an entity with nothing due costs one compare per tick.
- A damage-over-time status ticks every `period` ticks from its application
  while the tick is not past its end.

## Control

Control lives in fixed fields on each entity.

- **Slow**: the strongest slow wins; at equal strength the longer one. It
  scales movement speed.
- **Root**: no movement; the enemy still attacks once in place.
- **Stun**: no movement, attack or cast.
- A root or stun takes only on an enemy that is neither held nor immune.
  When it ends, the enemy is immune to both for 40 ticks (2 s), so control
  can never be chained forever.
- A boss is never rooted or stunned (each still interrupts its cast once
  enemy casts exist), and a slow on a boss is halved.

## Modifiers

A modifier is (stat, tag, school, value): it applies to abilities whose tags
include its tag (0: all) and whose school is its school (0: all). Stats:
damage, haste, crit chance, crit multiplier, damage against elites and
bosses, range, area radius, status duration.

The list is derived state: rebuilt from the run's sources (today the
tower's own modifiers) whenever a source changes, never saved. Haste per
ability row is cached the same way and recomputed when the list changes.

## Random draws

Crits and procs draw from their own streams (CRIT, PROC; PICK for card
offers), separate from the spawn streams, so the build never changes which
enemies a wave sends, and a crit never shifts a proc. A roll draws only when
its chance is strictly between 0 and 100%: a forced or impossible roll
leaves its stream untouched.

## Events

The simulation pushes presentation events into a ring buffer of 4096 entries
and never reads them back. Each event is (kind, a, b, x, y, v):

| Kind | a, b | x, y | v |
| --- | --- | --- | --- |
| spawn | id, content kind | position | |
| shot | source id, target id | source position | ability id |
| arc | from id, to id | from position | ability id |
| area | source id, ability id | centre | radius |
| hit | source id, target id | target position | damage x 2 + crit bit |
| status | target id, status id | target position | end tick |
| control | target id, 1 slow / 2 root / 3 stun | target position | end tick |
| death | id, content kind | position | |

## Saved state

A snapshot writes live slots (and the tower's) with their used status
entries, every ability row, the streams, the input queue and log. A freed
slot holds only zeros, so it is not written. Derived values (the modifier
list, cached haste, stream handles, scratch lists) are rebuilt on restore and
never hashed.

## Not built yet

In build order, for the Shaman first:

1. Enemy casts and the built-in interrupt; trigger queue (on hit, crit,
   kill, damage-over-time tick, hit taken); delayed actions (echoes);
   extra attacks; cooldown resets; counters (Maelstrom, Lightning Shield
   orbs); keep-side buffs with their own modifiers.
2. Wards (totems in element slots), the placeable, taunts, pets, the
   ultimate input and its boss rules.
3. Cards and the draft: owned cards add ability rows, ranks, modifiers and
   triggers.
4. Release 1: cast bars and channels, shared gates (global cooldown,
   finishers), ground zones, shields, splash, knockback and pull, damage
   mirroring, creature types.
