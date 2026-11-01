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
3. Statuses that are due: damage-over-time ticks and expiry, then the
   triggers those ticks queued.
4. Enemies: finish or hold a cast; otherwise move, then cast or attack. A
   melee hit on the keep runs its hit-taken triggers at once.
5. Ability rows fire, in row order.
6. Delayed actions that are due fire, oldest first.
7. Keep buffs that ended expire; counters decay or refill.
8. Dead entities leave the spawn-order list and their slots are freed.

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
- A passive row never fires on its own: only triggers fire it, and its
  cooldown does not apply.

What an ability does when it fires (`act`):

| Act | Effect |
| --- | --- |
| Strike | One target from the selector. |
| Chain | A first target from the selector, then up to `jumps - 1` bounces, each to the nearest enemy not hit yet within `jumpRange` of the last target, `falloff` bp weaker than the hit before (never below 1 once it deals damage). |
| Area | Every enemy within `radius` of the owner; past `cap`, the nearest ones (ties: lower id). Waits while the area is empty. |
| Field | Every live enemy, in spawn order. |
| Interrupt | The casting enemy in range whose cast ends first (ties: lower id): cancels the cast, locks the caster out of casting for `lockTicks`, then hits it. Waits while nobody in range casts. |
| Buff | A keep buff, while any enemy is alive. |

A trigger can fire a row with a forced target, at a power in bp of the
ability's own, and as an echo (see Triggers).

## Targeting

Queries read the enemy grid, a 16 x 16 cell index. Spawns and enemy moves
mark it stale, and the next query rebuilds it, so a tick in which nothing
looks for a target never builds it. Distances are centre to centre. Ties always go to the lower spawn id, and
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
   rank by default), x the power of an echo or extra attack when it is not
   100%.
2. Damage modifiers that match the ability's tags and school. Against a
   boss, a buff whose spec sets `bossBp` counts for that share of its value
   (an ultimate's buff gives a boss a quarter of its bonus).
3. Target bonuses: `vsBp` against a target with the `vsMark` mark, the
   elite-and-boss bonus.
4. Crit: 5% base chance plus modifiers, x1.5 plus modifiers.
5. Boss scale: a screen-wide hit (the Field act, which always carries the
   field tag) deals 25% to a boss.
6. Armor: damage reduction A / (A + K), rounded in the target's favour,
   minimum 1.

Every damage value is clamped at 2^28, so no product reaches 2^53 and every
stored value fits 32 bits.

Then the status and the control of the ability, if the target survived.
Each hit queues the on-hit triggers, then on-crit for a crit and on-kill for
a kill.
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
- A duration modifier never cuts a status below 1 tick.

## Control

Control lives in fixed fields on each entity. It counts enemy phases: N
ticks of control applied during tick T hold the enemy phases of ticks
T + 1 to T + N, and each end field holds the first tick it no longer holds.
The cast lockout of an interrupt counts the same way.

- **Slow**: the strongest slow wins; at equal strength the longer one. It
  scales movement speed.
- **Root**: no movement; the enemy still attacks once in place.
- **Stun**: no movement, attack or cast. A stun that takes cancels the
  enemy's cast; a root does not.
- A root or stun takes only on an enemy that is neither held nor immune.
  When it ends, the enemy is immune to both for 40 ticks (2 s), so control
  can never be chained forever.
- A boss is never rooted or stunned, but either one cancels its cast unless
  it comes from an ultimate. A slow on a boss is halved.

## Enemy casts

An enemy with a cast kind casts once in position, when its cast cooldown is
over and it is not locked out; its cast cooldown counts down every tick it
is not casting or stunned.

- While casting it neither moves nor attacks. The cast resolves `castTicks`
  later unless an interrupt or a stun cancels it; a cancelled cast starts
  its cast cooldown over.
- **Bolt**: `castPower` damage to the keep, through the keep's armor.
- **Heal**: restores `castPower` to the enemy with the lowest health share
  within `castRange` (the healer included; ties: lower id), up to its
  maximum. A healer starts a cast only while someone in range is hurt and
  attacks otherwise.
- Enemy actions walk the spawn-order list and never read the grid.

## Triggers

A trigger listens to one event, optionally only for abilities with a tag,
one ability, or (for damage-over-time ticks) one status, and runs one
effect.

| Event | When |
| --- | --- |
| On hit | a keep ability's hit landed |
| On crit | that hit was a crit |
| On kill | that hit killed |
| On cast | a keep ability fired; aimed at its first target (none for an area, a field or a buff) |
| On tick | a damage-over-time tick |
| On hit taken | a melee enemy hit the keep; aimed at the attacker |

| Effect | Does |
| --- | --- |
| Echo | the same ability again on the same target `a` ticks later, at `b` bp (Elemental Overload) |
| Extra | ability `a` (0: the same) `b` times now on the same target, at `c` bp (Windfury) |
| Counter | counter `a` gains `b`; at its cap ability `c` fires and the counter empties (Maelstrom) |
| Reset | ability `a` is ready at once (Lava Surge) |
| Buff | keep buff `a` (Flurry) |
| Zap | if counter `a` holds any, ability `b` hits the target and spends one (Lightning Shield) |

- An event never runs a trigger inline: matching triggers join a queue,
  which runs first in, first out once the action that caused them is done.
  An ability's cast triggers and buff charges come after all of its hits.
- A trigger with a chance below 100% draws from the PROC stream when it
  runs; a trigger on its internal cooldown is skipped without a draw.
- Actions a trigger causes carry its depth plus one; at depth 3 they queue
  nothing more, so no loop of triggers can run away.
- A trigger marked `noEcho` ignores echoes and extra attacks: a Windfury
  swing never Windfuries, an overload never overloads.
- An effect aimed at a target that died, or whose slot now holds another
  entity, does nothing.

## Keep buffs and counters

- A keep buff has an end tick, its own modifiers (counted while it is up)
  and optional charges. Applying it again refreshes it. A buff with a
  `consumeTag` spends a charge each time an ability with that tag fires and
  ends with its last charge.
- A counter holds 0 to its cap. It empties `decay` ticks after its last
  gain, and refills to its cap `refill` ticks after it reached 0.

## Modifiers

A modifier is (stat, tag, school, value): it applies to abilities whose tags
include its tag (0: all) and whose school is its school (0: all). Stats:
damage, haste, crit chance, crit multiplier, damage against elites and
bosses, range, area radius, status duration.

A modded range or radius stays between 0 and twice the arena's width.

The list is derived state: rebuilt from the run's sources (the tower's own
modifiers and those of active keep buffs) whenever a source changes, never
saved. Haste per
ability row is cached the same way and recomputed when the list changes.

## Content checks

The compiler rejects content that could never work or would break the
invariants:

- A tag filter (modifier tag, trigger tag, `consumeTag`), a Mark stage's
  parameter and `vsMark` each name a single bit. A Lacks stage names a
  status and a Mark stage names a mark.
- Strike, Chain and Interrupt need a range, an Area a radius, a chain with
  more than one jump a jump range.
- Only the Field act carries the field tag; a Field act without it gets it.
- A caster needs a cast time, a cast cooldown and a power; a healer a cast
  range. No enemy may outrange the tower's base attack.

## Random draws

Crits and trigger chances draw from their own streams (CRIT, PROC; PICK
for card offers), separate from the spawn streams, so the build never changes which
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
| castStart | caster id, cast kind | caster position | end tick |
| cast | caster id, target id | caster position | cast kind |
| castStop | caster id, 0 | caster position | locked until |
| interrupt | source id, caster id | caster position | ability id |
| heal | healer id, target id | target position | health restored |
| buff | buff id, 1 applied / 0 ended | 0, 0 | end tick |

## Saved state

A snapshot writes live slots (and the tower's) with their used status
entries, every ability row, the keep buffs, counters, delayed actions and
each trigger's next ready tick, the streams, the input queue and log. The
trigger queue is always empty between ticks, so it is never saved. A freed
slot holds only zeros, so it is not written. Derived values (the modifier
list, cached haste, the trigger table, stream handles, the grid and scratch
lists) are rebuilt on restore and never hashed.

## Not built yet

In build order, for the Shaman first:

1. Wards (totems in element slots), the placeable, taunts, pets, the
   ultimate input and its boss rules.
2. Cards and the draft: owned cards add ability rows, ranks, modifiers and
   triggers.
3. Release 1: cast bars and channels, shared gates (global cooldown,
   finishers), ground zones, shields, splash, knockback and pull, damage
   mirroring, creature types.
