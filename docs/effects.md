# Keystone Keep — effect system

How classes, cards and enemies turn into simulation behaviour. Every class
is built from the same small set of primitives; a class that needs a new one
adds it here for all classes. Content describes abilities and statuses as
integer data (codes in `Sim/Defs.lua`); the simulation interprets that data.
Design intent and rules are in [design.md](design.md); this file covers the
mechanics. The Field reference at the end lists every content field with
its unit, range and default.

## Units

- Time in ticks, 20 per second.
- Distances in 1/256 arena unit inside the simulation; content writes arena
  units and the compiler converts them.
- Percentages in basis points (bp): 10000 = 100%.
- Damage as a power in bp of the class's base unit U, one rank-1 hit of its
  base attack.

## Tick order

1. Inputs queued for this tick: the placeable, the ultimate, a draft's
   refreshes, banishes and pick, in queue order (a pick applies at once:
   a slot card's ward drops, a talent's rows join a standing slot ward).
   While a draft is open, the step ends here and the tick does not
   advance.
2. A wave that starts picks its alternative (see Waves), scales the
   counters that keep a share of what they hold (`waveBp`), raises the
   slots that grow (see Slot cards), runs its wave-start triggers, then
   the wave schedule spawns.
3. Statuses that are due: damage-over-time and pool ticks and expiry,
   then the triggers those ticks queued.
4. Enemies: finish or hold a cast; otherwise start a cast where they
   stand (a summoner, or a caster on its approach), or move, then cast or
   attack (a disarmed enemy holds its attack, see Control). A
   melee hit on the keep may be dodged or blocked, and runs its hit-taken,
   block or dodge triggers at once, with the break triggers of the
   shields it emptied; a hit from range runs only its ranged hit-taken
   triggers (see Tower defence). A melee hit on a ward or pet runs its
   ally-hit triggers at once.
5. Pets pick a target when due, within their leash, and move; a leashed
   pet with no target walks back to the tower.
6. Ability rows fire: the early rows, the normal rows in row order, then
   the late rows (see Priority passes); a ready member of the action lane
   fires only while the lane is open (see The action lane).
7. Delayed actions that are due fire, oldest first.
8. Keep buffs that ended expire (and fire their end ability); counters
   decay or refill, but a held counter does not decay.
9. Wards and pets whose life is over run their expiry triggers while they
   still stand, then leave, one at a time in ally order, and a waiting
   mine with an enemy within its trip radius trips; empty element slots
   that are due drop their totem again.
10. Dead entities leave the spawn-order list and their slots are freed,
    with the ability rows they owned; then the tick's deaths spawn their
    adds into free slots, the ones just freed included (see Enemies that
    split or explode).
11. The tick advances; a wave cleared early brings the next wave to the
    new tick (see Waves); when the new tick starts a wave, the draft for
    the wave that just ended opens.

A death during a step only clears the entity's `alive` flag; its slot is
freed at the end of the tick, so no phase of that tick can see it reused.
Only death spawns (step 10) take a slot in the tick that freed it, once
every phase is over.
Damage that kills a ward or pet first checks the undying buffs, then runs
a bursting ally's expiry triggers while it still stands (see Allies).

## Ability rows

Every ability the keep side owns is one row in `world.abl`: the ability spec,
the owner (slot and id), the rank (1-4) and a cooldown accumulator in
bp-ticks.

- Each tick the accumulator drops by the owner's rate for that ability:
  10000 plus the haste modifiers that match its tags and school (never below
  1000). At 0 or below the ability is ready.
- Firing adds the cooldown (`cd`, ticks) x 10000. The overshoot carries
  over, so haste is exact: a 20-tick cooldown at +50% haste fires 45
  times in 600 ticks. A keep buff's cooldown override can shorten the
  cooldown added (see Keep buffs).
- A ready ability with no target waits; it fires as soon as one appears.
  A ready row whose gates fail, or that cannot pay its cost, waits the
  same way, and one with a fallback fires that instead (see Gates, Costs
  and Fallbacks).
- A row whose owner died (or whose slot now holds another entity) does
  nothing, from that moment: triggers and inputs that look up an ability
  skip it, before compaction frees it.
- A passive row never fires on its own: only triggers fire it, and its
  cooldown does not apply.
- A manual row (the placeable, the ultimate) counts its cooldown down but
  fires only on the player's input: no trigger fires it, now or later.
- A waiting mine's rows are out of reach: they hold, no trigger fires or
  resets them, and a cooldown override leaves their fuse alone.
- `delay` starts a new row's accumulator at that many ticks (a totem's
  fuse).
- A row acts at its own rank, at the rank of the ability `rankOf` names
  (1 when that ability is not owned), or at `fixedRank`.

What an ability does when it fires (`act`):

| Act | Effect |
| --- | --- |
| Strike | One target from the selector. With a `splash` radius, then every other enemy within it of where the target stood, dead or alive (past `cap`, the nearest ones), at `splashBp` of the hit; area radius modifiers apply to the splash. |
| Chain | A first target from the selector, then up to `jumps - 1` bounces, each to the nearest enemy not hit yet within `jumpRange` of the last target, `falloff` bp weaker than the hit before (never below 1 once it deals damage). With `jumpCtr`, `jumpsPer` (1 by default) more bounces per point that counter holds as it fires, before the firing spends; 16 hits at most (Arcane Barrage). |
| Area | Every enemy within `radius` of the owner, of the live totem of the `origin` element, (origin Target) of the entity a trigger aimed it at, or (origin Allies) of the allies with the most enemies in it (see Allies), that passes its filter and stands at least `minRange` from that centre (with `minRangeOf`, the radius of that ability as its radius modifiers leave it); past `cap`, the nearest ones (ties: lower id). Waits while nobody in the area passes, that totem is missing or no target was given. |
| Field | Every live enemy that passes its filter, in spawn order. A filtered Field waits while none passes. |
| Interrupt | The casting enemy in range whose cast ends first (ties: lower id): cancels the cast, locks the caster out of casting for `lockTicks`, then hits it. Waits while nobody in range casts. |
| Buff | A keep buff, while any enemy is alive; with `idle` 1, also with none (an end ability that must run on an empty field: the Druid's return to Cat Form). |
| Place | Manual only: the `ward` at the point the player picks (any 32-bit point), pulled back within `range` of the owner. |
| Summon | `count` pets of spec `pet` at the owner, while any enemy is alive; past `petCap` live pets of that spec, the oldest leave first. With `perUnit` 1, `count` per whole `cost` the firing spends (one at least), at most `petCap` (Hand of Gul'dan). With `refill` 1, its cooldown counts down only while fewer than `petCap` of its pets stand, and it summons only the missing ones (a Hunter's pet, a Felguard). |
| Drop | The `ward` at the target the selector picks (see Allies), its oldest live wards of that spec leaving past `wardCap`. Never manual. |
| Totems | A burst of `power` within `radius` of every live totem (when it has power; past `cap`, the nearest ones), then every totem the tower owns dropped fresh. Waits while the tower owns none. |

A trigger can fire a row with a forced target, at a power in bp of the
ability's own, and as an echo (see Triggers).

### Priority passes

An ability's `prio` (1 to 15, 8 by default) sets the pass its timed rows
tick in, in step 6:

1. **Early**: the rows below 8, by prio, then by row.
2. **Normal**: the rows at 8, in row order, as if there were no others.
3. **Late**: the rows above 8, by prio, then by row.

- Each row ticks once per tick, in its own pass; the passes only order
  them. So an early row takes a target, a buff charge or a counter's
  charge before a normal row can.
- With every row at 8 there is a single pass, in row order.
- The early and late lists are derived, never saved: built at the start
  of step 6 once a row was added or freed since the last build, and built
  again before the late pass when a row was added during the step. So a
  row added during a pass never takes the index of a freed row that pass
  still lists. A row added during the step (a summon, a fresh totem)
  ticks the same tick only when its pass is still to come: a late row added before the late pass, a
  normal row that takes a free row past the one being ticked and within
  the rows the normal pass started with; any other from the next tick.
- Only the tower's abilities (its kit, placeable, ultimates and cards,
  tree nodes included) and those of its slot wards (wards with an
  element) take a prio other than 8: a pet's or a placed ward's rows
  always tick in the normal pass.
- No boss rule: a prio changes when a row fires, never what it does.

### Gates

Conditions a firing must meet. Content sets any of:

| Field | The firing needs |
| --- | --- |
| `needBuff` | that keep buff up |
| `noBuff`, `buffLeft` | that keep buff not up, or ending within `buffLeft` ticks (0 by default) |
| `noBuff2` | a second keep buff not up (no `buffLeft` window): a shield's lockout |
| `minTargets`, `maxTargets` | from `minTargets` to `maxTargets` live enemies (0 to 64 each) within `crowdRadius` of the owner that pass the row's area filter |
| `crowdElite` | an elite or a boss within `crowdRadius` of the owner that passes the area filter; with a count set, either that or the count |
| `hpBelow` | the tower's health at most that share (bp) of its maximum |
| `hpFloorBp` | paying the row's health cost leaves the tower at least that share (bp) of its maximum (see Tower defence) |

- A buff is **up** from the tick it starts to the tick before its end
  tick. It still counts as active for a trigger's `buff` through step 8
  of its end tick (unless the trigger is `buffUp`), but a gate stops a
  tick earlier, so a buff of d ticks gates a row of cooldown c exactly
  d / c times (200 and 20: 10 times).
- With `buffLeft`, a row that keeps its own buff up refreshes it
  `buffLeft` ticks before it ends; without it, on its end tick, before
  it expires.
- An Area without a `crowdRadius` counts the enemies its own area holds:
  within its modded radius of its own centre, through its filter and
  `minRange`, those it would hit before `cap`. Any other act needs a
  `crowdRadius` for a count or an elite.
- A `crowdRadius` count goes through the row's area filter: an Area's, a
  Field's or a Buff's one stage. Every other act counts every enemy: a
  Strike's or a Chain's stages are preferences tried in order, not a
  restriction, so Multi-Shot counts the whole pack whatever it aims at
  first. A Buff's stage filters its count alone.
- With `crowdElite` and a count, the crowd gate passes on an elite or a
  boss within the radius, or else on the count (Adrenaline Rush: 3
  enemies or an elite within 20, so a lone boss passes). Without a count
  it needs the elite or boss.
- Gates are checked when the row fires, on every path: the row loop, an
  extra attack, an echo, a later firing (at its own target or at the
  trigger's), a cleave, a full counter, a zap and a buff's end ability. A failing gate is no target: the row keeps its
  accumulator and adds no cooldown, a full counter stays full, a zap
  keeps its charge, and the firing draws nothing (a trigger's own chance
  roll comes before it).
- No gate on a manual ability (the placeable, an ultimate).
- No boss rule beyond the elite gate, which a boss passes.

### Costs

A row may cost points of a counter (`ctr`): Rage, combo points, soul
shards in tenths, Arcane Charges.

| Field | Meaning |
| --- | --- |
| `cost` | the least the counter must hold, and what a firing spends |
| `costMax` | spends up to this much when the counter holds it (`cost` by default) |
| `spendAll` | 1: spends everything the counter holds, from `cost` up (an Execute, a finisher); no `costMax` with it |
| `costStep` | above `cost`, the spend goes in whole steps of this (1 by default): `cost` 10 and `costStep` 10 spend whole shards |
| `perPoint` | bp of U added to the ability's power per point spent above `cost` (Execute) |
| `statusPerPoint` | bp of U added to the power of the ability's damage-over-time status per point spent above `cost` (Rupture) |
| `durationPerPoint` | ticks added to the base duration of the ability's status per point spent above `cost`, before duration modifiers |
| `controlPerPoint` | ticks added to each slow, root, stun and attack slow the ability sets, per point spent above `cost`, before duration modifiers (Kidney Shot) |
| `perUnit` | 1 on a Summon: one `count` per whole `cost` spent |
| `below` | fires only while the counter holds less than this (a builder that stops at 5) |

- With v the counter's value and m the cost modifiers that match the
  ability's tags and school (`M_COST`), the cost is c = `cost` + m and
  the top `costMax` + m, both at least 0, so a modifier moves the whole
  range. With `spendAll` the top is v itself, which no modifier moves: a
  cost reduction lets it fire sooner and still spend everything. A
  firing needs v >= c, and v < `below` when it is set; it then spends
  c + floor((min(v, top) - c) / `costStep`) x `costStep`.
- The check comes with the gates, on every firing path: the row loop, an
  extra attack, an echo, a later firing (at its own target or at the
  trigger's), a full counter, a zap and a buff's end ability. A row that
  cannot pay is no target: it waits ready and fires on the first tick it
  can, a trigger's firing of it does nothing, and it draws nothing.
- A cleave is the one exception: the same swing landing on a second
  target, it pays no cost, spends no buff charge and counts no points
  above the cost (`perPoint` adds nothing, a `perUnit` Summon makes one
  `count`); its gates still hold.
- The spend lands once the act is done, after its cast triggers and buff
  charges are queued and before the trigger queue runs. So a counter
  read during the act (a counter-scaled modifier, `jumpCtr`) reads it
  before the spend, and the gains the firing causes (a builder's own
  hit) land after it.
- `perPoint` scales the hit, not the status the ability applies; the
  three status and control fields scale those instead. All of them count
  the points above the shifted cost c, and a cleave counts none.
- A held counter (see Keep buffs and counters) is paid but keeps what
  it holds.
- No cost on a manual ability. No boss rule.

### The action lane

A tower with a lane member has one action lane: its members fire one at
a time, and each firing holds the lane for a cast or a channel. The
tower's global cooldown (`tower.gcd`, ticks; 0 when it has none) is the
busy time of a member that sets none.

- A member is an ability with `lane` 1, held only by the tower or its
  slot wards (a slot ward's members join the tower's lane), timed
  (neither passive nor manual). Its `busy` (ticks; the tower's `gcd` by
  default) is how long the lane stays closed after it fires. A member
  with `channel` 1 (a Strike, a Chain or an Interrupt) channels on its
  first target: when that target is dead, or its slot holds another
  entity, at the start of a tick's row loop, the lane opens on that
  tick. A fallback off the lane that fires in a channel's place holds
  the lane for the whole busy time.
- In the row loop only: a ready member fires only when the tick is at or
  past the lane's open tick, and its firing closes the lane until
  tick + max(1, floor(`busy` x 10000 / rate)), with the row's haste rate
  (10000 plus its haste modifiers, at least 1000), so haste shortens a
  cast as it does a cooldown. At the slowest rate a busy time of b holds
  the lane 10 b ticks.
- The passes set the order (see Priority passes): an early member takes
  an open lane before a normal one, a normal one before a late one, and
  rows in row order within a pass. A member that does not fire (no
  target, a gate, a cost it cannot pay) leaves the lane open for the
  next.
- A waiting member keeps its accumulator, as a row with no target does.
  While the lane is closed its fallback does not fire either.
- A fallback that fires in a member's place counts as the lane's firing.
  A fallback that is a lane member itself closes the lane for its own
  `busy`; any other (a passive Throw, a timed row off the lane) for the
  busy of the member that named it.
- Triggers fire members outside the lane: an extra attack, an echo, a
  later firing, a full counter, a zap or an end ability fires a member
  whether the lane is open or not, and leaves it as it was.
- A firing's hit lands as it fires: the busy time after it is the cast
  bar. Each closing pushes a `lane` event (owner, ability, the tick the
  lane opens); `world.laneAt` holds that tick. A channel that ends early
  pushes one for the tower with ability 0 and the tick it ends.
- No boss rule.

### Fallbacks

`orElse` names another ability of the same owner: a passive one (the
bash for Shield Bash), or a timed one with its own row (Aimed Shot for
Multi-Shot).

- In the row loop only, when a ready row does not fire, for any reason
  (no target, a gate, a cost it cannot pay), its fallback fires in its
  place, at depth 0 and with no forced target. A timed fallback that
  cannot pay is as one that is not ready.
- A passive fallback fires at once. A timed fallback fires only when its
  own row is ready, and then as that row's own ready firing: it adds its
  own cooldown, under the same override and boss rule.
- While its owner holds a row naming it, a timed fallback's row counts
  its cooldown down but never fires on its own: it fires in that row's
  place only, so the pair keeps one tempo (one shot per period, Multi-Shot
  when it can, Aimed Shot otherwise), whatever their passes and rows.
  Triggers still fire it as any row.
- If the fallback fires, the row keeps the cooldown it added; otherwise
  the row waits as before (a timed fallback not ready yet holds it).
- Triggers that fire the row (extra attacks, echoes, counters) never
  fall back.
- A fallback is not manual, has no fallback of its own and is no Area
  centred on a target; the row that names it is timed, not manual. Every
  holder of that row (the tower, or each ward or pet that lists it) holds
  the fallback too.

## Targeting

Queries read the enemy grid, a 16 x 16 cell index. Spawns and enemy moves
mark it stale, and the next query rebuilds it, so a tick in which nothing
looks for a target never builds it. Distances are centre to centre. Ties always go to the lower spawn id, and
lists come back cells row by row, spawn order within a cell, so every query
is deterministic.

A selector is up to three stages, tried in order; the first stage that finds
a target wins. Each stage is a filter and a score, and may name a keep
`buff`: such a stage is skipped while that buff is not up (Hammer of
Wrath anywhere in range while Avenging Wrath is up, the nearest enemy
otherwise). A buff is up as for a gate (see Gates).

A stage's filter may carry two more conditions, each of which must hold
as well:

- `nomark` (one mark bit): the enemy does not carry it (Mark Caster with
  `nomark` Boss: a caster that is no boss).
- `hold = 1`: a root or a stun applied now would take on the enemy: it
  is no boss, and neither held nor immune at its next phase (see
  Control). Roots aims at Mark Walking with `hold`, so it never spends
  its cooldown on a boss or on a walker just freed from a root. A freeze
  whose boss slow matters needs a stage without it (see Stun kinds).

| Filter | Keeps |
| --- | --- |
| Any | every enemy |
| Elite | elites and bosses |
| Lacks | enemies without the named status |
| Mark | enemies carrying the named mark bit (see Marks) |
| No mark | enemies without it |

| Score | Picks |
| --- | --- |
| Nearest | the closest to the owner (a ring walk over the grid that stops early) |
| Most health | the highest current health |
| Farthest | the farthest from the owner |
| Least health | the lowest current health |
| Lowest share | the lowest health as a share of its maximum, in 1/2^20 |
| Random | one of those that pass, uniformly, in query order: one draw from the PICK stream when two or more pass, none otherwise |
| Dense | the grid cell holding the most of those that pass (ties: the lower cell, row by row), then the one nearest that cell's centre |
| Marks | the most status entries carrying the Mark filter's class-local mark, then the most stacks among them, then the most health |

- Every score looks only at the enemies within [`minRange`, range] of the
  owner that pass the filter; ties go to the lower id.
- Dense counts per 12.5-unit grid cell, so a pack astride a cell edge
  counts as two. Marks needs a Mark filter on a class-local mark (2^0 to
  2^17); an entry of a status that does not stack counts one stack.
- No boss rule: a boss is scored like any enemy. A filter keeps it out
  (No mark Boss, `nomark` Boss or `hold`).

Example, Lava Burst: an elite or boss first, else the marked enemy with the
most health, else the nearest enemy.

### Marks

A mark is one bit, 2^0 to 2^29, that a filter, `vsMark` or a trigger
names (see [classes.md](classes.md#tags-and-marks)).

- **Class-local marks** (2^0 to 2^17) come from status entries: an enemy
  carries one while a status carrying it is on it.
- **Shared marks** (2^18 to 2^29; 2^24 names none) come from the enemy
  itself, read when the query runs, never stored and never saved:

| Mark | Carried while |
| --- | --- |
| HELD | rooted or stunned (`rootUntil` or `stunUntil` past the current tick) |
| STUNNED | stunned |
| FROZEN | stunned by a freeze (see Control) |
| LOW | health at or below `rules.lowHpBp` (2000: 20%) of its maximum; `hp x 10000 <= maxHp x lowHpBp`, below 2^53 at any health |
| CASTING | casting |
| BOSS | it is a boss |
| WALKING | moving: not held, not casting, with speed left after its slow, and short of where it stops (its stop distance, or its reach of the source of a taunt that holds it) |
| CASTER | its spec has a cast |
| UNDEAD, DEMON | its spec's creature type |
| UNHOLY | Undead or Demon |

- CASTER, UNDEAD, DEMON and UNHOLY are compiled into each enemy spec's
  `marks`; the other creature types give none.
- A status never carries a shared mark, so a hit with a shared `vsMark`
  spends no charge.
- Boss rule: none of its own, but a boss is never rooted or stunned, so it
  is never HELD, STUNNED or FROZEN, and a slow on it is halved, so it
  keeps WALKING.
- A keep buff's `marks` count as carried by the targets of the abilities
  that spend its charges (see Keep buffs): for their `vsMark`,
  `critMark` and the modifiers against a mark, never for a filter, a
  score or a trigger.
- WALKING reads movement alone: a boss and an enemy immune to control
  walk too. A root or stun aimed at walkers adds `hold` to its stage.

### Area filters

An Area or a Field may carry one `sel` stage. Its filter and parameter,
with its `nomark` and `hold`, choose who the act hits; its score is not
read, and it names no buff. A Buff may carry one such stage too, read only
by its crowd gate.

- An Area waits while no enemy in its area passes. A filtered Field waits
  while no live enemy passes; an unfiltered one fires while any enemy
  lives.
- An Area's `minRange` drops the enemies closer than that to its centre,
  for its hits and its own crowd count alike. With `minRangeOf` (an
  ability with a radius) instead, that bound is the named ability's
  radius after its own radius modifiers, read as the Area fires: Holy
  Reach's outer nova starts where Holy Nova's ring ends, widened or not.
  A bound that a modifier pushes past the Area's own radius leaves it
  nobody to hit, and it waits.
- The crowd gates count through the same filter (see Gates).
- A mine trips only on an enemy that passes its abilities' filter (see
  Allies).
- Ring of Frost (Lacks its freeze) catches each enemy once; Void
  Tendrils (No mark Boss) never roots the boss.
- No boss rule beyond the filter.

## Damage pipeline

`Effect.prepare` computes once per firing what does not depend on the
target; `Effect.strike` applies it to each target. Each stage floors:

1. Base: U x the ability's power, x (10000 + rankBp x (rank - 1)) (+35% per
   rank by default), x the power of an echo or extra attack when it is not
   100%.
2. Damage modifiers that match the ability's tags and school. Against a
   boss, an ultimate's buff and rank boost count only in part (see
   Ultimates).
3. Target bonuses: `vsBp` against a target with the `vsMark` mark (a
   shared mark counts: `vsMark` LOW is an execute), the elite-and-boss
   bonus with the ability's `eliteBp`, the damage modifiers against a
   mark the target carries (see Modifiers), and the damage its statuses
   make it take from hits (`takenBp`).
4. Crit: 5% base chance plus modifiers and the ability's `critBp`, plus
   the crit chance modifiers against a mark the target carries; x1.5 plus
   modifiers. Against a target with the ability's `critMark` the crit is
   sure and draws nothing.
5. Boss scale: a screen-wide hit (the Field act, which always carries the
   field tag) or an ultimate's hit (the ultimate tag) deals 25% to a boss.
6. Stored power: an ability's `addCounter` adds what that counter holds,
   as it is, and the firing empties it (see Tower defence). An ability of
   no power hits only when the counter holds something.
7. Armor: damage reduction A / (A + K), with K the content's
   `rules.armorK`, rounded in the target's favour, minimum 1. A hit ignores a share of the Armor: the Armor penetration
   modifiers, the ability's `pierceBp` and the target's `armorDown`
   debuffs, summed and at most all of it. A is then A - floor(A x
   share / 10000).

Every damage value is clamped at 2^28, so no product reaches 2^53 and every
stored value fits 32 bits.

Then the status and the control of the ability, if the target survived.
A hit with leech heals the tower its share of the health it removed.
Each hit queues the on-hit triggers, then on-crit for a crit and on-kill for
a kill.
Damage-over-time ticks never crit and skip stages 1-4: their per-tick value
is fixed when the status is applied (rank and the damage modifiers for the
status's school, with the periodic tag and the status's own tags). On a
boss that value also takes the boss's share of an ultimate's boost and
the boss scale of stage 5. A tick deals that value once per stack, then
takes the damage its target's statuses make it take from ticks
(`takenBp`), each step clamped at 2^28. Its Armor loses only the
target's `armorDown` share: modifiers against a mark and penetration do
not reach a tick.

## Statuses

Each entity has 6 status entries: spec, end tick, next tick, value,
stacks.

- Applying a status the target already has refreshes it in place: new end,
  new value, same tick phase, and the stacks applied added up to its
  `stackCap` (for one that builds up, its stacks set to those applied).
  No event.
- Otherwise it takes the first empty entry, or evicts the entry that ends
  first (ties: the lower entry) among those that are not `keep`. With
  every entry `keep`, the new status is dropped.
- `stackCap` (1 to 100, 1 by default) is how many stacks an entry holds.
  An ability's `stacks` (1 by default) is how many a hit adds; a Status
  effect and a spread add 1 and copy the dead enemy's, respectively. A
  stacking damage-over-time tick deals its value once per stack; a
  status with charges never stacks.
- A status with `growStacks` (0 to 100; it needs a period and a
  `stackCap` of 2 or more) builds up: after each of its ticks its entry
  gains that many stacks, up to its cap, with its end and per-stack value
  kept, so it still ends at its duration (Bane of Agony: 1, 2, 3 ...
  stacks). Applied again, it starts over from the stacks applied. A
  Status effect never puts a status from that status's own tick, which
  would refresh its end on every tick.
- An ability's `consume` names a status that the hit removes from a
  target that survived, after the hit's damage counted its stacks and
  before the ability's own status is applied; the entry ends with a
  status event whose end is the current tick (Envenom, Conflagrate).
- A `pool` status holds damage instead of a value per tick: each tick
  deals floor(what is left / ticks left, this one included), so the last
  tick deals the rest, through the target's Armor. Only the Pool effect
  fills it (see Triggers), for the status's own duration with no
  modifier. A fill resets the end and keeps the phase; one that adds
  (Ignite) adds to what is left, one that does not keeps the larger
  amount (Deep Wounds).
- A `unique` status is on one enemy at most: a Strike without a splash
  that applies it waits while any live enemy carries it, whether its
  selector or a trigger (an Extra, a Cleave, a Later at) aims it
  (Hunter's Mark).
- Debuffs a status gives its carrier, while it lasts:
  - `takenBp`: damage taken from the keep, per stack (-10,000 to
    100,000 bp, at most 1000% either way at the cap of stacks), only of
    `takenSchool` and with `takenTag` when they are set; `takenDot` 0
    for hits and ticks, 1 for ticks only, 2 for hits only.
  - `armorDown`: a share of its Armor that hits and ticks ignore, per
    stack (Sunder Armor).
  - `weakenBp`: its attacks and bolts deal that much less; the strongest
    entry counts, not its stacks (Demoralizing Shout).
  - `castSlowBp`: a cast it starts takes that much longer; the strongest
    entry counts (Curse of Tongues).
  Each scan runs only in content that has the debuff.
- A status's `tags` join the periodic tag on its ticks: the tick
  triggers' `tag` filter and the damage-taken `takenTag` read them, and
  its value reads the damage modifiers of those tags too.
- A status can carry class-local mark bits (Flame Shock and Frost Shock
  both carry the flame mark that Lava Burst reads).
- `stDue` on each entity is the next tick one of its statuses ticks or
  ends; an entity with nothing due costs one compare per tick.
- A damage-over-time status ticks every `period` ticks from its application
  while the tick is not past its end.
- A duration modifier never cuts a status below 1 tick.
- A status with `charges` is a mark that hits spend: a hit that gets its
  mark's `vsBp` bonus spends one charge of the first entry carrying that
  mark with charges, and the status ends with its last charge (a status
  event whose end is the current tick). It deals no damage, changes no
  damage taken and no Armor (no hit would spend a charge for those); a
  refresh restores every charge (Stormstrike).
- The charge goes after the hit's own hit, crit and kill triggers are
  queued, so a trigger `mark` hears the hit that spent the last charge,
  as its damage got the bonus.

## Control

Control lives in fixed fields on each entity. It counts enemy phases: N
ticks of control hold the target's next N phases, and each end field holds
the first tick it no longer holds. The next phase is this tick's when the
target has not acted yet (control from an input, a status tick or an
earlier enemy's hit), else the next tick's (control from abilities and
delayed actions). The cast lockout of an interrupt and a taunt count the
same way. A hit lands its control once its damage is done, on a target
that survived it, after its status: slow, root or stun, then its
lockout, attack slow and knock, then its taunt. An ability
of no power still lands them.

- **Slow** (`slowBp` of its speed, for `slowTicks`): the strongest slow
  wins; at equal strength the longer one. It scales movement speed.
- **Root** (`rootTicks`): no movement; the enemy still attacks once in place.
- **Stun** (`stunTicks`): no movement, attack or cast. A stun that takes cancels the
  enemy's cast; a root does not.
- A root or stun takes only on an enemy that is neither held nor immune.
  When it ends, the enemy is immune to both for 40 ticks (2 s), so control
  can never be chained forever.
- A boss is never rooted or stunned, but either one cancels its cast unless
  it comes from an ultimate. A slow on a boss is halved.
- **Duration**: the duration modifiers that match an ability's tags and
  school (`M_DURATION`, as for its status) stretch its slow, root, stun
  and attack slow too, after `controlPerPoint`: never under 1 tick nor
  over 1,000,000. The lockout and the taunt keep their ticks.

### Lockouts

- An ability's `lockTicks` on any act that hits other than an Interrupt
  locks its target out of casting for that many of its phases, whether it
  is casting or not: a cast under way is cancelled (its cast cooldown
  starts over, a `castStop` event); otherwise the lockout alone, a
  `control` event of kind 5. A longer lockout already there is kept.
- An Interrupt keeps its own rule: it aims at a caster and locks out only
  the cast it stops, as a kick does. Aimed by a trigger at an enemy that
  is not casting, it only hits. A lockout meant to land whether the
  target casts or not (a silence on a proc) goes on another act, a
  Strike for one.
- Boss rule: an ultimate's lockout (the ultimate tag) leaves a boss alone;
  any other cancels and locks it as any enemy.

### Attack slows

- An ability's `atkSlowBp` (1 to 10,000) and `atkSlowTicks` slow its
  target's attacks: each attack it starts while the slow holds waits
  `cooldown - 1 + cooldown x atkSlowBp / 10000` ticks before the next,
  rounded down; the cooldown running when the slow lands is kept. Casts
  are not slowed (see `castSlowBp`).
- The strongest wins; at equal strength the longer.
- `atkSlowBp` 10000 disarms: the enemy holds its attack while it lasts
  and attacks as soon as it ends, once its cooldown is over.
- Boss rule: halved, so a disarm slows a boss's attacks by 50%.
- A `control` event of kind 4 with its end.

### Knock

- `knock` (units): the enemy moves that much farther from the tower, at
  most to the spawn ring: along its ray, or, once it has left its ray,
  along the line from the tower through it. Its cast is cancelled, the
  grid goes stale and a `knock` event gives its new distance; it walks
  back in.
- Boss rule: a boss never moves; a knock only cancels its cast, unless
  it comes from an ultimate.

### Stun kinds

- An enemy's `ctlBits` holds the kind of its stun, set when a stun
  takes and cleared by the next stun that takes, or when the enemy acts
  free of it: 1 breakable, 2 frozen.
- `breakable = 1` (with `stunTicks`): any damage to the carrier, a hit
  or a tick from any source, ends the stun once the firing that landed
  it is over. It holds none of its phases from its next one, its
  immunity runs from there, and a `control` stun event gives that end.
  The firing that lands it never breaks it: not its own hit (which lands
  before the stun), nor its other targets' hits, nor the triggers it
  causes (an on-hit Extra of the stun's tag, a proc of a proc), which
  run before that firing ends. Any later firing does, another row's in
  the same tick included.
- `freeze = 1` (with `stunTicks`): the stun is a freeze, and its target
  carries the FROZEN mark while it holds. On an elite it holds half its
  ticks (at least 1).
- Boss rule: a freeze slows a boss by 25% (2500 bp, not halved) for its
  ticks instead, the strongest slow winning as ever, and cancels its
  cast unless it comes from an ultimate. A `hold` stage never passes a
  boss, so a freeze meant to reach one (its slow, its cast cancel, a
  trigger on its hit) aims with a stage without `hold`, alone or after
  the `hold` stage.

## Enemy casts

An enemy with a cast kind (`castKind`) starts a cast when its cast
cooldown (`castEvery` ticks) is over and it is not locked out: a summoner
wherever it stands, instead of moving, any other caster once in position,
instead of attacking. Its cast cooldown counts down every tick it is not
casting or stunned, from 0 at its spawn.

- **Approach casts.** A Bolt or Heal caster with `castFrom` (units, 0 by
  default: none) also starts a cast on its way in, instead of moving that
  tick, once its phase begins within `castFrom` of its target and short
  of its stop distance: of the tower, measured along its ray (or
  straight, once it has left its ray), or of the source of a taunt that
  holds it. Its cast cooldown and lockout gate it as any cast, and a
  healer also needs someone hurt within `castRange`. A rooted caster
  within reach still casts. When the cast resolves or is cancelled it
  walks on; once in position it casts on its cooldown and attacks in
  between, as any caster does. `castFrom` is not a reach: the tower's
  base attack need not match it. A `castFrom` at or inside the stop
  distance changes nothing while that distance holds; it acts only once
  the stop distance shrinks, when a taunt brings a melee caster to touch
  its source.
- While casting it neither moves nor attacks. The cast resolves `castTicks`
  later unless an interrupt or a stun cancels it; a cancelled cast starts
  its cast cooldown over.
- **Bolt**: `castPower` damage to the caster's target (the tower, or the
  ally that taunted it), through its armor, from where it was cast. A
  bolt whose target is out of reach when it resolves (a taunt began or
  broke during the cast) fizzles with a `castStop` event, and its cast
  cooldown starts over. Its reach is the caster's stop distance from that
  target, or its `castFrom` when that is farther, plus one unit.
- **Heal**: restores `castPower` to the enemy with the lowest health share
  within `castRange` (the healer included; ties: lower id), up to its
  maximum. A healer starts a cast only while someone in range is hurt,
  and otherwise walks on or, in position, attacks.
- **Summon**: calls `castCount` enemies of the `castEnemy` kind on the
  rays 4, -4, 8, -8 ... steps (of 256 around the tower) beside the
  caster's (its spawn ray, or the ray nearest where it stands once it has
  left it), at the caster's distance from the tower (at most the spawn
  distance), with the current wave's scale. An add runs its first phase
  on the next tick. A summoner calls neither a summoner nor a boss.
- Bolts and heals scale with the keystone level like enemy damage.
- A `weakenBp` debuff cuts an enemy's attacks and bolts (not its heals),
  and a hit taken carries the weakened amount; a `castSlowBp` debuff
  lengthens a cast as it starts (see Statuses).
- Enemy actions walk the spawn-order list and never read the grid.

An enemy's `creature` is its creature type, the client's CreatureType id
(`Defs.CREATURE_*`: Beast 1, Dragonkin 2, Demon 3, Elemental 4, Giant 5,
Undead 6, Humanoid 7, Critter 8, Mechanical 9; 0 for none). The compiled
spec keeps it and gives the enemy its shared marks from it: an Undead
the Undead and Unholy marks, a Demon the Demon and Unholy marks, which
filters, modifiers and crits read. No step reads the type itself.

## Enemies that split or explode

- **Death spawns.** An enemy with `deathEnemy` (an enemy kind) and
  `deathCount` (1 to 10) spawns that many enemies of that kind where it
  fell, however it died: a keep hit (an area, an ultimate, an echo, a
  later firing), a status tick, a reflect or its own fuse. They stand on
  the rays 4, -4, 8, -8 ... steps beside its ray (its spawn ray, or the
  ray nearest where it fell once it had left it), at its distance from
  the tower when it died (at most the spawn distance), at the current
  wave's scale, as a summoner's adds do.
- The spawns come at the end of the tick, once its phases are over and
  the dead have left their slots, death after death in the order they
  died and each death's adds in ray order: an area, a field or the
  enemies' walk in progress never meets them, and every add runs its
  first phase on the next tick. A death while a draft holds the run
  spawns at the end of that step. A world too full spawns what fits, the
  first rays first (the dead's own slot counts as free); a run that the
  tick ended (a lost tower) spawns nothing.
- Each split pushes a `split` event before its adds' spawn events. The
  adds are ordinary enemies: they keep the wave from clearing early and
  so the draft from opening early, and the run is not won while they
  stand, except by the last wave's boss rule (a boss of the last wave
  that splits wins the run when it dies, its adds standing). A
  `deathEnemy` is never a boss, never has a `deathEnemy` of its own and,
  as a summoner, never calls an enemy that has one: one level, no chain,
  and no cycle through a summoner. A boss or an elite may split.
- **Fuse.** An enemy with `fuse` 1 dies with its first attack: once the
  attack has resolved as any attack does, landed, blocked, dodged or
  absorbed by a shield, at the tower or at the ward or pet that taunted
  it, with its hit-taken, block, dodge or ally-hit triggers run, it
  explodes where it stands: an `explode` event, then its `death` event.
  The death is an ordinary one: the death triggers and their counters
  hear it, and a fuse enemy with `deathEnemy` splits. No hit of the keep
  killed it, so no kill trigger runs and no ability gets credit. A fuse
  enemy killed before it attacks, or by its own attack's reflect, dies of
  that and does not explode; one whose attack kills the tower ends the
  run first; a disarmed one holds its attack and its fuse.

## Waves, keystone levels and the end of a run

- A wave starts at its `at` tick; each group spawns `count` enemies every
  `every` ticks from `delay` after the start, on rays drawn from the spawn
  stream, at `rules.spawnRadius` from the tower. Survivors carry over into
  the next wave.
- **Packs.** A group with `pack` spawns that many enemies per event, so
  `count` (a whole number of packs) brings `count / pack` events,
  `every` ticks apart. One draw gives the event's centre ray; the bodies
  stand in rows of `rows` (all of the pack by default), the front row on
  the spawn ring and each row behind it 3 units farther out, so the pack
  walks in as a clump. A row of k bodies spreads evenly over the rays
  `-arc` to `arc` around the centre (`arc` 0 by default: one ray): body j
  (0 to k - 1) sits arc x (2j - k + 1) / (k - 1) rays off, rounded half
  away from 0, a single body on the centre; a short back row spreads its
  own bodies over the whole arc. Bodies spawn front row first, each row
  from its lowest offset up, so their ids follow that order. Arc 4 in
  rows of 4 gives offsets -4, -1, 1, 4; a back row of 3 gives -4, 0, 4.
  `pack` 1 (the default) is one enemy per draw, as without the field.
  A body behind the spawn ring walks in like any other; a knock never
  takes it farther out (it stays where it stands), and a summoner there
  calls its adds on the ring.
- **Relative direction.** A group with `turn` (rays, 0 to 255) draws
  nothing: each of its events is centred `turn` rays from the centre of
  the previous event of its wave (any group's, its own included), so
  `turn` 128 sends a pack to the opposite side of the one before it. The
  previous event is the one spawned last: by tick, and within a tick
  by group, each group's due events in turn. A wave's first event always draws: a
  group with `turn` needs a group listed before it, in its wave or
  alternative, whose first event is due no later (see Content checks), so
  some event of its wave always comes first. The turn pairs with whatever
  spawned last, not with a named group: for a pack to land opposite one
  given group's, the two groups share `delay` and `every`, the turning
  one listed after it.
- **Alternatives.** A wave may list `alts`, alternative group sets, in
  place of `groups`; they share the wave's `at` and `scale`. As the wave
  starts, the first draw of its own spawn stream picks one, with even
  odds; its groups are the wave's and the others' never spawn. The pick
  depends only on the seed: a wave cleared early, or a build that kills
  faster, picks the same set and sends the same enemies on the same rays.
  Everything that reads a wave's groups reads the picked set: the
  spawns, the spawns still to come, early clear and the win test. Before
  a wave starts its alternatives count for nothing, and no win comes
  while any wave's alternative is still to pick. With family pairs, an
  alternative that lists `pair` belongs to that pair alone, and a group
  may name its enemy under each pair (Family pairs, below).
- **Run threats.** Content whose `rules.threats` is n (1 to 8) draws one
  threat per run, 1 to n with even odds: the first draw of SPAWN
  substream 0, which no wave uses, on a copy of that stream's words, so
  it reads the seed alone, moves no stream of the run and is the same on
  every replay and restore. The world holds it as `threat` (0 without
  threats), derived from the seed and never saved. A group may then list
  `counts`, its count under each threat: the run spawns
  `counts[threat]` of it in place of `count` (`World.groupFull`), and the
  schedule, the spawns still to come and a snapshot's bounds read that.
  Content without threats ignores `counts`: every group spawns its
  `count`.
- **Family pairs.** Content whose `rules.pairs` is n (1 to 32) draws one
  family pair per run, 1 to n with even odds: the second draw of SPAWN
  substream 0, the threat's being the first, on a copy of that stream's
  words. It reads the seed alone, moves no stream of the run and leaves
  a seed's threat as it is, whatever the pairs; with one pair it draws
  nothing. The world holds it as `pair` (0 without pairs), derived from
  the seed and never saved. Content with pairs writes one wave table for
  every pair:
  - A group may list `enemies`, its enemy under each pair, in place of
    `enemy`: the run spawns `enemies[pair]` (`World.groupEnemy`), with
    the group's counts, timing and pack. A group with `enemy` spawns that
    kind under every pair. A group's kinds are all bosses or none, so it
    is a boss group under every pair or under none, and the last wave's
    boss groups decide the win alike under each pair: the run is won
    once its own pair's bosses have spawned and died. Elites are not held
    alike: a group may name an elite under one pair and an ordinary enemy
    under another. Whatever reads the elite flag (the elite bonus, the
    frozen hold, the tools' `ultfrom`) reads each spawned enemy's own
    kind, so it holds per pair; keeping a slot elite under every pair is
    the content's choice.
  - A wave's alternative may list `pair`, the pair it belongs to, for a
    shape of that pair's own; an alternative without it belongs to every
    pair. As a wave whose alternatives list pairs starts, the same first
    draw of its own spawn stream picks one of the run's pair's
    alternatives, in list order, with even odds (one draw even when the
    pair has a single alternative). A wave whose alternatives list no
    pair picks among all of them, by the same draw and arithmetic as
    content without pairs, whatever its groups' `enemies`.
  - A snapshot's picks must be alternatives of the run's pair.
- A wave cleared early pulls the schedule forward: once every enemy of
  the waves so far has spawned and none is left, the next wave (and the
  draft before it) starts with the next tick, and every spawn still to
  come moves as much earlier. The run keeps the total shift; a snapshot's
  shift is at most the last wave's `at`.
- Keystone level k multiplies enemy health, damage and cast power by (1 +
  `keystoneBp`)^(k - 1) (10% by default), compounding in bp with the
  product rounded down at each level, and capped at x100. With
  `keystoneHighFrom` set, each level above it adds `keystoneHighBp` in
  place of `keystoneBp`; a level named in `keystoneSteps` takes that
  step (0 to 10,000 bp) in place of either. A level named in `keystoneEase`
  plays that share of its own scale (1 to 10,000 bp, rounded down), and no
  other level reads it. Each affix row of kind scale
  active at the level (`rules.affixes`, below) multiplies that scale for
  the regular enemies, or for the elites and bosses, as health and as
  damage, before the wave's scale. A wave's `scale` (bp, 100% by default) multiplies
  the health and melee damage of its own enemies and of the adds summoned
  or spawned on a death during it on top of that, under the same cap;
  bolts and heals take the keystone level only. Melee damage keeps the
  keystone level's fraction: the base times the wave's scale is rounded
  down, and the fraction of that times the keystone scale is one more
  point for that share of the bodies, by the body's id (a hit of 3 at +8%
  is 3 for 76 bodies in 100 and 4 for 24). So a wave's damage grows with
  every level even when a body's hit is a few points; a scale of 100% has
  no fraction. A full world holds a wave's spawns (and their draws) until a
  slot frees; a pack event waits, with its draw and every spawn after it,
  until the whole pack fits. Health is at least 1 and at most
  1,000,000,000; damage rounds down.
- The run is lost when the tower dies. It is won when every scheduled
  enemy has spawned and none is left, or, when the last wave has boss
  groups, once those have all spawned and no boss stands: the adds left
  standing then do not count. Adds that a death spawns are enemies like
  the others for both rules. With alternatives on the last wave, its
  boss groups are the picked set's: a set with one boss or several ends
  the run once they are all dead, a set without one only once every
  enemy is.

## Triggers

A trigger listens to one event, optionally only for abilities with a tag,
one ability, (for damage-over-time ticks) one status, (for a death) a
status the dead enemy carried, a target's mark or a school, and runs one
effect.

| Event | When |
| --- | --- |
| On hit | a keep ability's hit landed |
| On crit | that hit was a crit |
| On kill | that hit killed |
| On cast | a keep ability fired; aimed at its first target (none for an area, a field or a buff) |
| On tick | a damage-over-time tick |
| On hit taken | a melee enemy hit the tower (`ranged` 1: or a ranged attack or a bolt did); aimed at the attacker |
| On break | a hit emptied a shield; aimed at the attacker |
| On block | the tower blocked a melee hit; aimed at the attacker |
| On dodge | the tower dodged a melee hit; aimed at the attacker |
| On wave start | a wave started, before its spawns |
| On expiry | a ward's or pet's life ran out, before it leaves, or damage killed a bursting one; aimed at it |
| On ally hit | a melee enemy's hit landed on a ward or pet; aimed at the attacker, with the damage as its amount |
| On death | an enemy died, from any source (a hit, a status tick, a reflect, a fuse); aimed at it |

| Effect | Does |
| --- | --- |
| Echo | the same ability again on the same target `a` ticks later, at `b` bp (Elemental Overload) |
| Extra | ability `a` (0: the same) `b` times now on the same target, at `c` bp (Windfury) |
| Counter | counter `a` gains `b`; at its cap ability `c` fires and the counter empties (Maelstrom) |
| Reset | ability `a` is ready at once (Lava Surge); with `a` 0, the row mode `b` picks (see Cooldown effects) |
| Buff | keep buff `a` (Flurry) |
| Zap | if counter `a` holds any, ability `b` hits the target and spends one (Lightning Shield) |
| Later | ability `a` fires `b` ticks later at `c` bp, choosing its own target (Call of the Spirits) |
| Spend | counter `a` loses `b`, everything it holds for 0 (Rogue spends) |
| Ready | counter `a` gains `b`; at its cap, ability `c`'s row is ready at once and the counter empties (Swift Judgement) |
| Cut | ability `a`'s row loses `b` ticks of cooldown; with `a` 0, every row with tag `c` (see Cooldown effects) |
| Heal | the tower heals `a` bp of its maximum health (Victory Rush) |
| Cleave | ability `a` (0: the same) fires now, as an echo at `c` bp, at the nearest other live enemy within `b` of the target (Sweeping Strikes) |
| Status | status `a` on the live enemy target, ranked by the causing row or by ability `b`'s (Shadow Weaving) |
| Spread | the dead enemy's status `a` goes to the `b` nearest live enemies within `c` of it that lack it (Contagion) |
| Later at | ability `a` fires `b` ticks later at the target, at `c` bp, as an echo (Living Bomb) |
| Reflect | the target takes `b` bp of the event's amount, through its Armor (Fire Ward); on a hit taken, a block, a dodge or an ally hit |
| Shield | shield buff `a` gains `b` bp of U, up to its own cap; applied holding that much when it is not up (Seal of Fury: each strike builds its shield) |
| Pool | `b` bp of the hit's damage before Armor goes into pool status `a` on the live enemy target; `c` 1 adds (at most 2^28), 0 keeps the larger (Ignite, Deep Wounds) |

- An event never runs a trigger inline: matching triggers join a queue,
  which runs first in, first out once the action that caused them is done.
  An ability's cast triggers and buff charges come after all of its hits.
- A trigger with a chance below 100% draws from the PROC stream when it
  runs; a trigger on its internal cooldown (`icd` ticks after it last
  ran) is skipped without a draw.
- Actions a trigger causes carry its depth plus one; at depth 3 they queue
  nothing more, so no loop of triggers can run away. A death at depth 3
  still queues the death triggers that fire no ability (a Counter with no
  ability, a Buff, a Spend, a Ready, a Cut, a Reset, a Heal, a Spread, a
  Shield):
  each enemy dies once, so they cannot run away, and every death counts
  (a shard on every kill of a burst chain).
- A trigger marked `noEcho` ignores echoes and extra attacks: a Windfury
  swing never Windfuries, an overload never overloads. One marked
  `onlyEcho` hears them alone: Stormstrike Reset rolls on each Windfury
  swing, not on every swing.
- An expiry trigger can name an element (`elem`): only that element's
  totem runs it (Totemic Recall, on a Fire totem). Its `tag` filter
  reads the expiring ally's tags; some ward or pet must carry that tag.
- An ally-hit trigger is rowless like a hit taken: no ability, tag or
  school filter, no Echo.
- A trigger can name a keep buff (`buff`): it runs only while that buff
  is up (Maelstrom Rage, during Rage of the Farseer). A break trigger's
  buff names a shield: it runs only on that shield's break. A hit-taken
  or block trigger's buff also matches a shield that the same hit broke,
  so a reflect while shielded hears the hit that breaks the shield.
  With `buffUp` 1, the buff filter reads the window an ability gate
  reads: the buff up, not on its end tick (see Gates). The Druid's
  spends of the points made in Bear Form use it, so the tick Bear Form
  ends is Cat Form's for those triggers as for the gates. A break
  trigger takes no `buffUp`.
- A trigger can name a mark (`mark`, one bit, shared marks included): it
  is queued only when the event aims at an enemy carrying that mark when
  the event happens (Overpower on a Rended target). The kill's and the
  death's target is read as it died. Every event takes one but a wave
  start and an expiry, which aim at no enemy. A cast aimed at nobody (an
  area, a field, a buff) never matches, so the compile refuses a mark on
  the cast of a named ability that aims at nobody, and so too a Zap, a
  Status, a Later at or a Cleave there.
- A tick carries the periodic tag and its status's `tags`, and the
  status's school: a tick trigger's `tag` filter reads those tags.
- A trigger can name a school (`school`, 1 to 7): it hears only events of
  that school, the causing ability's, or for a tick the ticking status's
  (Shadow Weaving on Shadow hits). Hit, crit, kill, cast and tick events
  take one.
- A death trigger's `status` names a status the dead enemy carried when
  it died (a Corruption that jumps on death).
- Marks, schools and a death's status are filters on the event, checked
  when it is queued: a failed one draws nothing. No boss rule.
- A later firing joins the delayed actions, like an echo, and goes with
  its ability row the same way. It fires as an echo: a `noEcho` trigger
  ignores it and an `onlyEcho` one hears it.
- An effect aimed at a target that died, or whose slot now holds another
  entity, does nothing; only a Cleave, and on a death a Spread and an
  Extra of an Area centred on its target, work from a target that died
  this tick (see Deaths).
- A delayed action goes with its ability row: when the row is freed, the
  action is dropped, so a slot's next row never fires it.
- A row's cooldown is added before it fires, so a reset its own hit
  triggers makes it ready again.
- A counter at its cap whose ability finds no target stays full and fires
  on the next gain.
- Ready only readies the row: the row loop fires it, on that tick when
  its pass is still to come, else on the next. A counter at its cap
  whose ability is not owned, or is ready already, stays full, so its
  next gain readies it. A spend takes what the counter holds at most.
- The queue holds 2048 entries, two per hit of a field over every enemy;
  past that an entry is dropped, and `cache.trq.dropped` counts it (it
  is derived state: never saved, 0 again on restore). The generic tough
  runs and the 500-entity crowd tests (zero allocation, tick time)
  require it to stay 0, so content whose field kill floods the queue
  fails there. A field kill of 500 enemies with one death trigger
  queues 500 entries.
- The delayed actions hold 64 entries; past that a new one is dropped,
  and `cache.delayDropped` counts it (derived state too: never saved, 0
  again on restore). The same runs and tests require it to stay 0.

### Deaths

- Every enemy death queues the death triggers, whatever caused it: a
  hit, a status tick, a reflect, an echo, a later firing or a fuse. At the
  trigger depth limit only those that fire no ability queue (see
  Triggers). A death
  carries no ability row, so its triggers take no `ability`, `tag` or
  `school` and no echo effect; a death caused by an echo or an extra
  attack is one for `noEcho`.
- A hit that kills queues its hit, crit and kill triggers first, then the
  death's; a status tick that kills queues its tick triggers first.
- The death is aimed at the enemy that died. Its slot keeps the enemy's
  position and statuses until the end of the tick, so the effects that
  work from where it fell read them there: a Spread, an Extra of an Area
  centred on its target (a burst where it fell) and a Cleave. An Extra
  of a Summon or a Buff, which aim at no enemy, fits it too (a
  Doomguard on a kill). Effects that need a live target (Zap, Status,
  Later at) and an Extra of any other ability never fit a death.
- A Spread copies the dead enemy's entry of status `a`, its value and its
  time left (1 tick at least), to the `b` (1 to 16) nearest live enemies
  within `c` arena units of where it fell that lack the status, nearest
  first (ties: the lower spawn id). An enemy that has the status keeps
  its own entry; a full set of entries evicts as any application does.
  Only a death spreads.
- Boss rule: a Spread never lands on a boss (a boss is passed over, the
  next nearest takes it), since the copy keeps the value it had and
  would skip the boss scale.

### Event amounts

Each queue entry carries its event's amount, never saved: the trigger
queue is empty between ticks.

| Event | Amount |
| --- | --- |
| Hit, crit, kill | the hit's damage before Armor (after crit and the boss scale) |
| Hit taken | the damage that reached the tower, before damage taken and Armor (`blockBp` of it on a block) |
| Block, dodge | the attacker's whole damage |
| Break | the hit as it reached the shields, after damage taken and Armor |
| Any other | 0 |

A Reflect deals `b` bp of the amount (1 to 100,000 bp), floored, to the
attacker: through its Armor, with no crit, no modifier and no hit, crit
or kill trigger; a kill it makes is a death. Only a hit taken, a block
or a dodge reflects.
No boss rule: a boss takes the share of what it dealt.

### Cooldown effects

A Cut or a Reset moves a timed row's cooldown: an active row that is
neither passive nor manual, whose owner stands and is no waiting mine.
A row made ready fires from the row loop: on that tick when its pass is
still to come, else on the next.

- **Cut** takes `b` ticks (1 to 100,000) of cooldown off, as `b` x 10000
  bp-ticks, never below ready; a ready row is untouched.
  - `a` names an ability: its first live row (the tower's, a totem's or
    a pet's). With a counter `c`, the cut happens only while `c` is below
    its cap, and then `c` gains 1: at most cap cuts until something
    spends it (Heating Up's three per Pyroblast).
  - `a` 0: every timed row whose tags include tag `c` (0: every timed
    row), the tower's and its allies' (wards and pets: Shifting Power).
- **Reset** with `a` 0 picks a row by its mode `b`, and makes it ready:
  - `b` 0: the row that caused the event (a hit, crit, kill or cast);
  - `b` 1: among the timed rows of the tower and of its element wards
    (totems and slot wards, which stand at the tower and share its lane)
    whose tags include tag `c` (0: all of them) still cooling, the one
    with the most cooldown left (its accumulator, in bp-ticks); a pet's
    or a placed ward's rows are never candidates;
  - `b` 2: among the same, the one with the longest base cooldown;
  - ties go to the lower row.
- A Cut of a row firing under an ultimate buff's cooldown override at a
  boss leaves its boss refund (see Ultimates) in place: the row gets the
  override's cut back, less the Cut. A Reset there makes the row ready
  and gets nothing back.
- No other boss rule.

### Heal, cleave, status and later at the target

- **Heal** restores `a` bp (1 to 10,000) of the tower's maximum health,
  floored, never past the maximum, with a `heal` event from the tower to
  itself; at full health it does nothing. Any event may heal.
- **Cleave** fires ability `a`, or with `a` 0 the causing row, at once as
  an echo at `c` bp (at most 1000%), at the nearest live enemy other than
  the target within `b` arena units (1 to 140) of it; it works from a
  target that died on that hit (a kill's, a death's). A `noEcho` cleave
  trigger does not hear the cleave's own hits. It is the same swing on a
  second target: no cost, no buff charge, no points above the cost (see
  Costs); its gates hold. Not on a wave start or an expiry.
- **Status** puts status `a` on the live enemy target as the causing row
  would: at its rank (and an active rank boost), with its tags for the
  damage and duration modifiers and their boss rule (see Damage
  pipeline). With no causing row (a tick, a hit taken), at rank 1 with
  the periodic tag and the status's school. With `b`, ability `b`'s
  first live row (the tower's, a ward's or a pet's) stands in for the
  causing row, on any event, so a status ranks with its own card (a
  poison proc on a weapon hit); none owned, nothing is applied. Not on a
  wave start, an expiry or a death.
- **Later at** queues ability `a` `b` ticks later (1 to 100,000) at the
  live enemy target, at `c` bp (at most 1000%), as an echo, with the
  trigger's depth; it is dropped when the target died or its slot holds
  another entity by then. It may name an Area centred on its target. Not
  on a wave start, an expiry or a death.

## Keep buffs and counters

- A keep buff has an end tick, its own modifiers (counted while it is up)
  and optional charges. Applying it again refreshes it. A buff with a
  `consumeTag` spends a charge each time an ability with that tag fires and
  ends with its last charge.
- A buff lasts its duration plus the buff duration modifiers that match
  its tags (an ultimate's buff has the ultimate tag), never less than 1
  tick.
- A buff with a cooldown override (`cdTo`, `cdTag`) makes every ability
  with that tag fire again after at most `cdTo` ticks while it is up, and
  when it starts makes those still on cooldown ready at once. One override
  applies at a time: the shortest, with its own tag (Elemental Mastery).
  An ultimate's override does not reach a boss (see Ultimates).
- A counter holds 0 to its cap (at most 1000; 1,000,000,000 for a
  `store`, a counter that holds an amount rather than charges). It
  empties `decay` ticks after its last gain, and refills to its cap
  `refill` ticks after it reached 0.
- `waveBp` (bp, 10000 by default): at each wave start, before the
  wave-start triggers, the counter keeps that share of what it holds,
  rounded down (Rage halves at 5000). Emptied so, it counts as reaching
  0 for its refill.
- `fade` 1: its decay counts from the gain that lifted it from 0, not
  from its last gain, so charges built in a row all fade together
  (Arcane Charges 300 ticks after the first).
- `hold` (a keep buff): while that buff is up (as for a gate) the
  counter does not decay, its decay counting again from the last tick of
  the hold, and spends (a cost, a Spend, a zap) leave it as it is (Arcane
  Power). A wave start's share and a full counter's or Ready's emptying
  still apply.
- A buff marked `ultimate` is an ultimate's: its modifiers count in part
  against a boss. A buff with `rankTo` makes every ability with its
  `rankTag` act at that rank while it is up (never lower than its own).
  One rank boost applies at a time: the highest, with its own tag (ties:
  the earlier buff row). A buff with an `endAbility` fires that ability
  when it runs out or, for a shield, breaks; not when its last charge is
  spent. The end ability fires as any firing does, so with no enemy
  alive a Buff end ability fires (and runs its cast triggers) only when
  it is `idle`.
- `spendOn` (`ON_BLOCK` or `ON_DODGE`, with charges): the buff spends a
  charge each time the tower blocks or dodges, after that event's
  triggers are queued, and ends with its last charge.
- `stackCap` (1 to 10): applied again while up, the buff refreshes and
  gains a stack, up to the cap; its modifiers count once per stack. The
  buff event's `b` is its stack count.
- `marks` (with a `consumeTag`): while the buff is up, the hits of the
  abilities with that tag count their targets as carrying these marks,
  for their `vsMark`, `critMark` and the modifiers against a mark
  ("treat as frozen": Fingers of Frost lends Ice Lance the FROZEN mark).
  The firing reads them before it spends the buff's charge, so the hits
  of the firing that spends the last charge still have them.

## Tower defence

The tower's defences are opt-in: content without them takes the plain
path, with no draw, scan or saved column for them.

A melee hit on the tower, in order:

1. Avoid (content with block or dodge): dodge takes the low draws, block
   the next ones, from one PROC draw per hit, in the attackers' spawn
   order. Nothing is drawn when the outcome is sure: no chance at all,
   or a block of 100% with no dodge. A dodged hit deals nothing and is
   no hit taken: it pushes an avoid event and queues the dodge triggers,
   and the queue runs. A blocked hit lands `rules.blockBp` of its damage
   (50%), with an avoid event.
2. Damage taken (`M_TAKEN`), from every source, no tag or school: the
   hit scales by 100% plus their sum, never under 10%. Then the tower's
   Armor.
3. Mitigation (`M_MITIGATION`), from every source, no tag or school:
   their sum (90% at most) of what Armor left is removed, in whole
   points. The fraction is carried to the tower's next hit, so the
   share holds over a run even on hits of a few points: at 10%, a hit
   of 1 lands nine times and is removed whole the tenth. A hit removed
   whole removes no health, has no hit event and reaches no shield.
   The fraction owed is saved with the run.
4. Shields absorb what they can, in buff-row order, each with an absorb
   event; what a shield takes goes to its `store` counter. A hit
   absorbed whole removes no health and has no hit event.
5. The rest removes health. A shield the hit emptied then breaks,
   unless the hit killed the tower: its break triggers are queued, aimed
   at the attacker, while it still stands; then it ends and its end
   ability fires. Several break in buff-row order.
6. The hit-taken triggers, and on a block the block triggers, are
   queued, and the queue runs. Their buff filter still matches a shield
   this hit broke.

A ranged attack or a bolt is never avoided; it goes through steps 2 to
4 the same way, and its hit-taken triggers are only those marked
`ranged`, run at once.

- **Shields.** A keep buff with `shield` 1 holds an absorb. Its cap is
  `shieldBp` of the tower's base health (`tower.hp`), plus a power at a
  rank, scaled by the shield modifiers (`M_SHIELD`, 21) on the buff's
  tags; 0 to 2^28. The power is the shield's own `shieldPower` (bp of
  U) at the rank of the ability `shieldRank` names (rank 1 with none, or
  while that ability is not owned), whoever applies it; for a shield
  without one, the power of the Buff act's row that applies it, at that
  row's rank (none from a trigger). A rank boost counts either way. Its
  own cap (the base share and its own power) is what a trigger's Buff
  effect and a Shield effect give it, so it is the same from its act, a
  trigger or a Shield effect: the route for a shield on an ultimate's
  cast is a cast trigger's Buff effect on a shield with its own power.
  Applied, it holds at least `shieldFill` of that cap (100% by default)
  and never loses a larger absorb: applied again while up, it refills.
  A shield has no charges, no `consumeTag` and no stacks. Its end
  ability fires on its break as on its end.
- **Shield effect.** `EFF_SHIELD` (18) adds `b` bp of U to shield `a`,
  up to its own cap, keeping its end; a shield holding more keeps it,
  one not up is applied holding that much. It needs a shield with a cap
  of its own.
- **Stored power.** An ability's `addCounter` names a counter (a
  `store`, usually a shield's): each of its hits deals what the counter
  holds as flat damage, added after the boss scale and before Armor, so
  no damage modifier, target bonus, crit or boss scale changes it, and
  the firing empties it, held or not. A splash or a chain's bounce adds
  all of it too; the firing's echoes, extra attacks and cleaves run once
  it is empty (Divine Aegis: the shield's absorbed damage released by its
  break).
- **Block and dodge.** `M_BLOCK` (16) and `M_DODGE` (17), no tag or
  school, cached with the modifier list: dodge 0 to 75%, block 0 to what
  dodge leaves of 100%.
- **Health costs.** An ability's `hpCostBp` costs the tower that share
  of its maximum health (`hpCostOf` 1: of its current health), paid once
  the act is done, never below 1 health, through no Armor or shield and
  with no trigger, as one hit event from the tower to itself. With
  `hpCostKill` 1 it is paid only when its first target still stands
  (Shadow Word: Death); a Strike, a Chain or an Interrupt. `hpFloorBp` is
  a gate: the firing waits while paying would leave the tower under that
  share of its maximum. An echo pays; a cleave does not.
- **Leech.** An ability's `leechBp`, a status's `leechBp` and the leech
  modifiers (`M_LEECH`, 22) on its tags and school heal the tower that
  share of the health a hit or a tick removed (the health a kill took,
  not the hit), never past its maximum, with a heal event from the
  tower to itself.

## Allies

Wards and pets are keep-side entities with their own ability rows, freed
with them; they never take a row the tower's kit and cards may still
need. They are not in the enemy grid. Enemies never target an ally
unless it taunted them.

- **Slots.** The tower has four one-card slots, numbered by the element
  codes (Earth, Fire, Water, Air: the Shaman's totems are one use of
  them). Each holds one ward spec and a rank. The slot's ward stands at
  the tower, so its abilities fire from there, and lives `life` ticks (0:
  until replaced); `redrop` ticks after it expired or died, the slot drops
  it again. A live slot ward's modifiers and triggers count; they stop
  with it. A ward's health is `hpBp` of the tower's. Enemies never attack
  it unless it taunts. A slot ward meant as a state rather than an object
  on the board (a Seal, an Aspect, a Mage's armor) has `life` 0, no
  taunt and a `hidden` look, which the board does not draw. To the
  engine every slot ward is a totem: it carries the Totem tag, and the
  Totems act and an expiry trigger's element see it. A slot card that replaces the ward of
  its slot also sends off the old ward's pets (see Slot cards).
- A ward's or pet's life takes the life modifiers that match its tags: a
  ward's own, those of its abilities and the totem tag for a totem; a
  pet's, its abilities' and the pet tag. Between 1 and 1,000,000 ticks. A
  ward with `fixedLife` ignores them (Capacitor Totem's cycle).
- **Mines.** A ward with a `trip` radius waits from its drop: its ability
  rows hold while its life runs. At the end of a tick on which an enemy
  stands within `trip` of it, it trips: its rows start, and it leaves
  `tripLife` ticks later, whatever was left of its life. Capacitor Totem
  trips at 40 and pulses at the end of its 40-tick fuse.
- A mine's abilities share one area filter (a strike's stages and an
  unfiltered Area let every enemy through), and the trip takes it: an
  enemy the filter refuses walks over the mine without tripping it (a
  root trap that spares the boss waits for another enemy).
- Each drop of a ward also carries the abilities of the owned talents that
  add to it (`onWard`), at the ward's rank: a talent picked while the ward
  stands joins its next drop (Earthbound). A slot ward with no life and
  no trip drops only when a card puts it in its slot, so its talents
  join it at the pick instead (see Slot cards).
- When a ward's or pet's life runs out, its expiry triggers run while it
  still stands, then it leaves. Its modifiers and triggers stop at once:
  a later expiry on the same tick no longer counts them. A ward or pet
  that dies or is replaced does not run them.
- **The placeable** drops its ward at the point the player picks, within
  its range, and replaces the live ward of the same spec.
- **Pets** walk straight at their target and stop at `reach`, centre to
  centre. A pet picks the enemy nearest to it at most every 20 ticks, and
  at once when its target is gone; with `stay` 1 it keeps a live target
  instead of picking again. Its abilities fire from its position.
- **Pet control.** A pet's `sel` (up to three stages: filter, `param`,
  `nomark`, `hold`; no score but Nearest and no buff) picks its target: the nearest
  enemy that passes the first stage any enemy passes (a Felhunter takes
  a caster first). With a `leash` (0 to 140 units, plus the leash
  modifiers on its tags), it takes only enemies within that distance of
  the tower, ties by lower id, drops a target that leaves it, and with
  none walks back to its reach plus the tower's radius from the tower.
  A pet's `tags` (with the pet tag and its abilities' tags) are what its
  modifiers, a card's `onPets` and an undying buff read.
- **Pet modifiers.** Movement (`M_MOVE`, bp), pet health (`M_PET_HP`,
  bp) and pet Armor (`M_PET_ARMOR`, Armor added) apply to the pets whose
  tags match, at the summon and again after every modifier rebuild: a
  live pet's health moves by as much as its maximum did, between 1 and
  the maximum. Speed stays 1 to 25,600, health 1 to the health cap.
- **Pet Armor.** A pet's Armor is `armorBp` (0 to 100,000, 0 by default)
  of the tower's base Armor plus its pet Armor modifiers, 0 to 100,000;
  its hits taken go through it (Natural Armor on a taunting pet).
- **Drops.** A Drop act puts its `ward` at the target its selector picks,
  within `range` (`minRange` excluded): at the target's position, or,
  with a `lead` (1 to 200 ticks) and a target walking its ray, ahead of
  it on that ray, at its distance minus `lead` ticks of its walk at its
  current (slowed) speed, never closer than its stop distance nor
  `minRange`. Before it lands, while `wardCap` (1 to 8, 1 by default) or
  more wards of that spec stand, the oldest leaves, with an `expire`
  event and no expiry trigger, so `wardCap` stand after it. The drop
  emits a `shot` at its target, and its cast triggers aim at that
  target. A mine dropped under a standing enemy
  trips at the end of that tick. Only the tower and its slot wards hold
  a Drop, and it is never manual (Freezing Trap, Explosive Trap).
- **Areas on the allies.** An Area with origin Allies scores each
  candidate, the tower first with `withTower` 1, then the live pets in
  ally order, by the enemies its area takes there (0 when they fail the
  crowd gates). The `allies` (1 to 16, 1 by default) best scores above 0,
  ties by candidate order, each get the area, past `cap` its nearest, with
  one prepared hit and one `area` event each. It waits while no candidate
  scores.
- **Undying.** A keep buff with an `undyingTag` (one bit) keeps the wards
  and pets whose tags carry it at 1 health while it is up: damage that
  would kill them leaves them at 1 (Bestial Wrath: the pet cannot die).
- **Burst.** A ward or pet with `burst` 1 runs its expiry triggers when
  damage kills it, too: they run and drain while it still stands, then
  it dies. An expiry trigger's `tag` filter reads the ally's tags (a
  ward's own and its abilities', with the totem tag on a slot ward; a
  pet's as above), so a bloom can name the treants alone.
- **Ward Armor.** A ward with `armorBp` (0 to 100,000) has that share of
  the tower's base Armor, set at its drop; its hits taken go through it.
- **Cards on pets.** A talent with `onPets` (one bit) adds its abilities
  to the pets whose tags carry the bit: every pet with no life that
  stands when it is first picked takes them at once, at its rank, and
  every pet summoned while it is owned takes them at its summon. A pet
  with a life that already stands does not (Grove Guardians on new
  treants only). A pet stands within its reach of its targets, so each
  of those abilities reaches at least as far as the pets' `reach`.
- **Taunts.** A hit from an ability with `tauntTicks` taunts the target for
  that many enemy phases, counted like control. A taunted enemy leaves its
  ray for good: it walks straight at the source and attacks it, a ranged
  one from its range; when the taunt ends or the source is gone it walks
  straight at the tower. The latest taunt wins. A boss is held 60 phases
  at most, and the source that taunted it last cannot taunt it again.
- Only the tower's hits taken run the hit-taken triggers. A melee hit
  that lands on a ward or pet runs the ally-hit triggers instead, aimed
  at the attacker and carrying the damage dealt (Thorns on a taunting
  pet).

## Ultimates

The ultimate is a manual ability the player fires once per run; it waits
(and stays unspent) while it has no target.

- A boss takes a quarter of what an ultimate adds. With B the boost an
  ultimate's buff or rank boost gives a hit (damage times speed), a boss
  hit deals (1 + 0.25 x (B - 1)) / B of the boosted hit, so the boss
  takes 25% of the extra damage per second. Example: +50% haste makes a
  100 bolt hit a boss for 75.
- Crit chance, crit damage and the elite bonus from an ultimate's buff
  count for a quarter against a boss.
- A damage-over-time value on a boss takes a quarter of the damage part
  only: haste does not speed up its ticks.
- An ultimate's own hits (the ultimate tag) deal 25% to a boss, like a
  screen-wide hit.
- A row loop firing on the cooldown override of an ultimate's buff whose
  first target is a boss gets back what the override cut (its cooldown
  less `cdTo`), unless that firing made the row ready (a reset); a Cut
  the firing causes is taken off what it gets back: a boss sees the ability
  at its own pace while other enemies see it at the override's (Avenging
  Wrath). A firing with no first target (an area, a field, a buff) keeps
  the override.
- Call of the Elements is built from parts: a buff with a rank boost on
  totems and an end ability that bursts and drops every totem, plus an
  on-cast trigger that drops every totem fresh.

## Modifiers

A modifier is (stat, tag, school, value): it applies to abilities whose tags
include its tag (0: all) and whose school is its school (0: all). Stats:
damage, haste, crit chance, crit multiplier, damage against elites and
bosses, range in arena units, range as a share (applied after the arena
units), area radius, status and control duration (see Control), counter cost (see Costs), trigger chance (see
below). Four stats apply to something other
than an ability: ally life (by the ally's tags), keep buff duration (by the
buff's tags), neither with a school, and the tower's max health and Armor
(no tag or school). Max health and Armor sit only on the tower and its
cards, the sources that change when they are set. The tower's damage
taken (15), block (16) and dodge (17) take no tag or school and come
from any source; a shield modifier (21) takes the shield buff's tags and
no school; a leech modifier (22) matches like a damage modifier (see
Tower defence). A pet's leash (23, arena units), movement (24, bp), max
health (25, bp) and Armor (26, Armor added) match the pet's tags and
take no school, and each reaches some pet (see Allies). A modded life
or buff duration stays between 1 and 1,000,000 ticks.

A modded range stays between 0 and 1 arena unit inside the spawn ring; a
modded radius between 0 and twice the arena's width.

The tower's max health is set at the start of a run and after every pick,
between 1 and 1,000,000,000; its health moves by as much as the maximum,
between 1 and the maximum. Its Armor is set at the same times, between 0
and 100,000.

A damage, crit chance, crit multiplier or elite modifier may name a
counter (`ctr`): it then counts its value once per point that counter
holds when the stat is read, as the ability fires (+15% damage per Arcane
Charge). A gain or a spend needs no rebuild of the list, and only these
stats, which nothing caches, may scale so.

A chance modifier (`M_CHANCE`, 19) names a tag and no school: it adds
its bp to the chance of every active trigger whose chance tag is that
tag (Venom on the poison procs), with the trigger's own chance, picks
and boosts, clamped to 0 to 10,000. A trigger's chance tag is its
`chanceTag` (one bit), or its `tag` filter when it names none: a proc
that listens to weapon hits reads its chance by its own family's tag,
and a rowless trigger (a death, a hit taken) can take one. A trigger
with neither takes none. A chance modifier that matches no trigger's
chance tag is refused.
It applies from the tower, cards, live totems and keep buffs alike, and
follows them: a buff's counts while it is up.

An Armor penetration modifier (`M_ARMOR_PEN`, 18) adds its bp to the
share of a target's Armor the ability's hits ignore (see Damage
pipeline). A cap modifier (`M_CAP`, 20) adds targets to the cap of an
Area or a splash, which stays 0 to 1024 (World.MAX_ENT); a cap of 0 is
allowed there, so the ability hits nobody, and an Area waits, until a
modifier raises it. Such a cap needs a cap modifier with a positive value
somewhere in the content (the tower, a card, a buff, a ward) whose tag
and school match the ability.

A damage or crit chance modifier may name a mark (`mark`, one bit,
shared marks included): it applies only to hits on a target that
carries it, at stage 3 or 4 (+20% against a bleeding target). With
`each` it counts once per status entry carrying a class-local mark, up
to `each` (Fire Power: +3% per Fire effect, at most 4); with `perStack
= 1` as well, once per stack of those entries (+5% per stack of Deadly
Poison), where an entry of a status that does not stack counts one.
These rows sit in their own list of at most 8 per class, which no other
sum reads, so they cannot scale with a counter and stay off keep buffs;
a damage-over-time tick never reads them.

The list is derived state: rebuilt from the run's sources (the tower's own
modifiers, those of its cards, of live totems and of active keep buffs)
whenever a source changes, never saved. Haste per ability row is cached the
same way and recomputed when the list changes, and the early and late
pass lists when a row is added. The trigger table and each
trigger's chance are built the same way from the tower's triggers, its
cards' and those of live totems, and each chance again whenever the
modifier list is rebuilt.

## Content checks

The compiler rejects content that could never work or would break the
invariants:

- A tag filter (modifier tag, trigger tag, `consumeTag`), a Mark or No
  mark stage's parameter, a trigger's `mark` and `vsMark` each name a
  single bit, 2^0 to 2^29; a `tags` field is below 2^30. A status carries
  class-local marks only (below 2^18). A Lacks stage names a status and a
  Mark or No mark stage names a mark (see
  [classes.md](classes.md#tags-and-marks)).
- A stage's filter is 0 to 4 and its score 1 to 8; a stage's `buff` is a
  known buff. A Marks score needs a Mark filter on a class-local mark. An
  Area or a Field has one stage at most, with no buff, and needs no score.
- A stage's `nomark` names one bit, not the bit its Mark filter needs;
  `hold` is 0 or 1 and never joins a Mark filter on HELD, STUNNED or
  BOSS.
- Only a Strike, a Chain, a Drop, an Area, a Field and a Buff read a
  stage; a Buff's one stage needs a `crowdRadius`. An Area's `minRange`
  is below its radius. `minRangeOf` sits only on an Area without a
  `minRange`, and names an ability with a radius below the Area's.
- Control: `breakable` and `freeze` are 0 or 1, `knock` 0 to 140 units,
  `atkSlowBp` 0 to 10,000 and `atkSlowTicks` 0 to 100,000, the two set
  together. `breakable` and `freeze` need a `stunTicks`. `lockTicks`,
  `knock` and an attack slow need an act that hits (a Strike, Chain,
  Area, Field, Interrupt or Totems). A keep buff's `marks` (below 2^30)
  need its `consumeTag`.
- A mine's abilities share one area filter.
- A trigger's `mark` needs an event aimed at an enemy (not a wave start or
  an expiry); its `school` (0 to 7) an event with an ability or a status
  (not a hit taken, a wave start or an expiry).
- A cast trigger's `mark` with an `ability` needs a Strike, a Chain, a
  Drop or an Interrupt, whose cast has a target. A trigger's `school`
  equals the school of the `ability` it names, and on a tick that of its
  `status`.
- Strike, Chain and Interrupt need a range, an Area a radius, a chain with
  more than one jump a jump range.
- Only the Field act carries the field tag; a Field act without it gets it.
- A Place act needs a ward and a range and is always manual; a Summon a
  pet, and summons at most `petCap`; a Totems burst with power a radius;
  a rank boost a tag. Only an Area has an `origin`; one centred on a
  trigger's target is passive. A splash needs a Strike and a share. The
  tower's placeable must be a Place act; its ultimate, and every tree
  node's, is made manual.
- A mine has both a trip radius and a life once tripped, and at least one
  ability; each ability's `delay` (its fuse) ends before that life.
- A status with charges deals no damage. A cooldown override needs a
  single-bit tag. A max health or Armor modifier has no tag or school and
  sits on the tower or a card; a life or buff duration modifier has no
  school.
- Health is at most 1,000,000,000; a life or duration at most 1,000,000
  ticks.
- A trigger cannot be both `noEcho` and `onlyEcho`; only an expiry
  trigger names an element.
- A status tick, a hit taken, a wave start, an expiry and a death come
  from no ability row: their triggers name no `ability` and no `tag`, which could
  never match, are not `onlyEcho`, and are neither Echo nor Extra of the
  same ability (nor a Cleave of it). An event that carries no ability
  row follows the same rules. A wave start and an expiry have no enemy target:
  no Zap, a wave start's Extra fires no Area centred on a target, and an
  expiry's Extra fires an Area centred on the ally.
- The tower's starting totems each need an element, one per element. A
  placed ward has no element. Only a totem (a ward with an element) has
  modifiers and triggers. A ward's health is at most the tower's.
- A pet's `reach` is within the range of each of its ranged abilities.
- A summoner, and only a summoner, names an enemy kind and a count (at
  most 10); it needs a cast time and a cast cooldown but no power. The
  enemy it calls exists and is neither a summoner nor a boss. A wave's
  scale is 1 to 100000 bp; `keystoneBp` and `keystoneHighBp` at most
  10000; `keystoneHighFrom` at most 1000.
- The rare draft comes after a wave other than the last.
- A Spell card adds abilities or a totem, not both, and is picked once;
  only a Spell card adds a totem or starts a run. A Talent's own
  abilities are passive or timed (a Buff or Summon act on its own
  cooldown), unless it adds them to a ward or is picked once (`maxPicks`
  1, a tree node's card among them), when any act but Place may own a
  timed row; only a Talent with abilities adds to a ward. A Stat card adds modifiers only. Each ability and totem
  has one owner: the tower's kit, a ward, a pet or one card. A card's
  `needs` names one tag; it cannot exclude itself. Starters fit one
  offer, and the draft's total weight stays within one exact draw.
- A kit card is a Spell card of the tower's own abilities, or of one of
  its starting totems, with no trigger and no starter flag; it owns
  nothing. No other card names a starting totem.
- A slot ward with `life` 0 never taunts, through its own abilities or
  those its talents add.
- A tower has at most 8 card groups of 1 to 8 places. A card's `group`
  names one of them, on a Spell card or a Talent picked once that is no
  kit, starter or slot card. A card's `family2` differs from its
  `family`, which it needs; `needsFamily` is 1 to 3, never on a starter
  or kit card.
- `needsCard` and `chanceOf` name another card. A chance boost needs a
  value and a card with triggers. `maxRank` is 1 to 4.
- The tower's kit and every card's abilities but those added to a ward
  fill at most half the 128 ability rows.
- With cards, each wave starts after the one before (a draft sits between
  them). At most 125 waves, so every wave has its random streams.
- A group's `pack` is 1 to 1023 (the world's slots but the tower's), and
  its `count` a whole number of packs; `rows` is 1 to `pack`, `arc` 0 to
  127 rays and `turn` 0 to 255. A pack's back row starts at most 140
  units out (the farthest spawn ring): with `spawnRadius` 100, 14 rows. A
  group with `turn` needs a group listed before it in its wave (or its
  alternative) whose `delay` is no later than its own and that spawns
  under every threat (`count` above 0, or each of its `counts`).
- `rules.threats` is 0 to 8. A group that lists `counts` may have
  `count` 0; without counts, `count` is 1 to 1000. With threats, a
  group's `counts` is a list of exactly that many counts, each 0 to 1000
  and a whole number of packs, and the group spawns the count of the
  run's threat; without threats, `counts` is not read and the group
  spawns its `count` (nothing at 0). A group of a boss enemy spawns a
  boss in every run: its `count` is above 0 without threats, and each of
  its `counts` above 0 with them.
- A wave lists `groups` or `alts`, not both; `alts` is a list of 2 to
  16 alternatives with no gap, each a table with `groups` (a list of at
  least one) and no `at` or `scale` of its own.
- `rules.pairs` is 0 to 32. An alternative's `pair` is 1 to
  `rules.pairs`; content without pairs lists none, and no wave or group
  lists one. A wave whose alternatives list pairs holds at least one
  alternative for each pair (its own or one without `pair`).
- A group lists `enemy` or `enemies`, not both. `enemies` needs pairs:
  it is a list of exactly `rules.pairs` kinds with no gap, each a kind of
  the content's enemies, and either all of them carry the boss flag or
  none does.
- An echo needs a delay of at least 1 tick and a power; an extra attack
  a power. Both powers are at most 1000%. A later firing, at its own
  target or at the trigger's, needs an ability, a delay of 1 to 100,000
  ticks and a power of at most 1000%.
- No trigger names a manual ability for an extra attack, a later firing
  (either kind), a cleave, a cut, a full counter or a zap (the ultimate
  stays once per run, a drop stays the player's), and a later firing at
  its own target, which has none, never names an area centred on one.
- A death is rowless as above. Its `status` filter names a status the
  dead enemy carried; a `status` filter needs a tick or a death. It has
  no `school`, no Zap, Status or Later at, and its Extra fires only an
  Area centred on its target, a Summon or a Buff. Only a death spreads; a Spread names a
  status, reaches 1 to 16 enemies and has a radius of 1 to 140.
- A Cut has 1 to 100,000 ticks; with an ability, a timed one (not
  passive) and optionally a counter `c`, else a single-bit tag `c` (0:
  every row, up to 2^29). A Reset names an ability with `b` and `c` 0,
  or no ability and a mode `b` of 0 to 2: mode 0 has no `c` and needs a
  hit, crit, kill or cast; modes 1 and 2 take a tag `c`. Every other
  effect's `c` is at most 1,000,000.
- A Heal is 1 to 10,000 bp. A Cleave has a radius of 1 to 140 and a
  power of at most 1000%, and is not on a wave start or an expiry. A
  Status names a status and optionally an ability `b`, and a Status or
  a Later at at the target is not on a wave start, an expiry or a death.
  On the cast of a named ability that aims at nobody (not a Strike, a
  Chain, a Drop or an Interrupt), no mark, Zap, Status, Later at or
  Cleave. A Reflect has a share of 1 to 100,000 bp and only a hit taken,
  a block, a dodge or a hit on an ally reflects. A Pool names a pool
  status, takes 1 to 100,000 bp of the hit, keeps the larger or adds
  (`c` 0 or 1), and listens to a hit or a crit. A Status and a spread
  put no pool and no unique status, and a tick's Status effect never
  puts the ticking status itself.
- A chance modifier names a tag and no school, never scales with a
  counter, and matches some trigger's chance tag; a trigger's
  `chanceTag` is one bit.
- A mark modifier is a damage or crit chance modifier with one mark bit,
  no counter and |`value`| x max(`each`, 1) within 100,000; at most 8
  per class, none on a keep buff. `each` (0 to 600) needs a mark, and
  `perStack` (0 or 1) needs `each`.
- A status's `stackCap` is 1 to 100, never with charges; `growStacks`
  is 0 to 100 and needs a period and a `stackCap` above 1; a status with
  charges has no `takenBp` and no `armorDown`; `armorDown`,
  `weakenBp` are 0 to 10,000, `castSlowBp` 0 to 100,000 and `takenDot`
  0 to 2; a taken school or tag needs a share; its `tags` never hold the
  field tag. A pool has a period, a duration of at least one period, and
  no power, charges or stacks; it comes only from a Pool effect.
- An ability's `stacks` (1 to 100) needs a stacking status; `consume`
  names a status and needs an act that hits (not a Buff, a Place or a
  Summon); a unique status comes from a Strike without a splash.
  `pierceBp` is 0 to 10,000, `critBp` -10,000 to 10,000, `eliteBp`
  -10,000 to 100,000 and `critMark` one bit. A `cap` of 0 needs an Area
  or a splash, and a cap modifier with a positive value that matches its
  tags and school.
- A tick trigger's `tag` is one some status's ticks carry (the periodic
  tag, or the `tags` of a status with a period).
- `statusPerPoint` needs a damage-over-time status, `durationPerPoint`
  a status and `controlPerPoint` a slow, root, stun or attack slow; each needs a cost
  with `costMax` above `cost` or `spendAll`, and keeps the status's
  power within 1,000,000 bp, its duration within 1,000,000 ticks and the
  control within 100,000 ticks at the most points.
- Tree nodes have distinct ids from 1 to 30, a cost of 1 to 100, and
  come after earlier nodes only. A node that unlocks the placeable needs
  the tower to have one. The ultimates come from the tree or from the
  tower, not both. Keep nodes have distinct ids, 1 to 10 ranks and a
  cost of 1 to 100, 0 to 10 Refreshes and Banishes per rank, and add no
  abilities or triggers. A card's `node` names a tree
  node; a starter or kit card names none. `pointsPerLevel` is at most 100.
- `prio` is 1 to 15, and other than 8 only on abilities that the tower or
  slot wards alone hold (every ward or pet listing it is a slot ward). A gate names known buffs; `buffLeft` needs a
  `noBuff`; `minTargets` and `maxTargets` are 0 to 64, the minimum at
  most the maximum; a count or an elite gate needs a `crowdRadius`
  (0 to 140) unless the act is an Area, and a `crowdRadius` needs one of
  them; `hpBelow` is 0 to 10000. A manual ability has no gate, no cost and no
  fallback. A fallback is not manual, without a fallback of its own, not
  an Area centred on a target, and held by every owner (the tower, or
  each ward or pet) of the timed ability naming it.
- A cost names a counter: `ctr` with `cost`, `costMax`, `spendAll` or
  `below`, and `costMax` from `cost` to the counter's cap; `below` at
  most the cap and above `cost`; `costStep` and `perPoint` only with a
  counter;
  `spendAll` is 0 or 1, with `cost` at most the cap and no `costMax`,
  and counts as a `costMax` at the cap below; `perPoint` only on a
  Strike, Chain, Area, Field, Interrupt or Totems, and it needs
  `costMax` above `cost` or `spendAll`, with `power` plus `perPoint` x
  (`costMax` - `cost`, or the cap with `spendAll`) at most 10,000,000 bp;
  `perUnit` only on a Summon with a `cost` of 1 or more, `count` x
  floor(`costMax` / `cost`) within `petCap`. No cost on a manual
  ability. `jumpCtr` only on a Chain with a jump range; `jumpsPer` (1
  to 16) only with it.
- A counter's cap is 1 to 1000, or to 1,000,000,000 for a `store`;
  `waveBp` is 0 to 10000; `fade` needs a `decay`; `hold` names a buff.
  A counter-scaled modifier is a damage, crit chance, crit multiplier or
  elite modifier whose value times its counter's cap is within 100,000
  either way. Spend needs a counter, Ready a counter, a gain and a
  timed (not passive) ability.
- `lane` is 0 or 1, on a timed ability that the tower or slot wards
  alone hold; a member needs a `busy` time (1 to 10,000 ticks) or a
  tower `gcd` (0 to 10,000); a `busy` needs `lane`, and a `gcd` a
  member. `channel` is 0 or 1, on a lane member that is a Strike, a
  Chain or an Interrupt.
- Every modifier that can be active at once fits the list of 128: the
  tower's, every card's, the largest totem of each element and the 16
  largest buffs.
- Tower defence: a damage taken, block, dodge or mitigation modifier
  has no tag or school, a shield modifier no school. A shield has no charges, no
  `consumeTag` and no `stackCap`; `shieldBp`, `shieldPower`,
  `shieldRank`, `shieldFill` (1 to 10,000) and `store` need a shield,
  and `shieldRank` needs a `shieldPower`. Every shield gets a cap: a
  trigger's Buff effect and a Shield effect (with an amount) name one
  with a cap of its own (a base share or its own power); a Buff act of
  a shield without one has a power, and of a shield with its own power
  none. Its fill share of the smallest cap it can get (rank 1, no
  modifier) is at least 1. A buff's `stackCap` is 1 to 10, its modifiers
  within 100,000 at the cap; `spendOn` is a block or a dodge, with
  charges. Break, block and dodge triggers are rowless like a hit taken
  and take no school; a break trigger's `buff` is a shield; a `buffUp`
  needs a `buff` and no break; only a hit taken is `ranged`. `hpCostOf`,
  `hpCostKill` and `hpFloorBp` need a `hpCostBp`; `hpCostKill` a
  Strike, a Chain or an Interrupt; an ability's `leechBp` and
  `addCounter` an act that hits, a status's `leechBp` damage.
- Allies: a Drop needs a ward without an element, a range and a
  selector, is never manual nor the ultimate, consumes nothing and sits
  only on the tower or its slot wards; `lead` (0 to 200) and `wardCap`
  (1 to 8) only on a Drop. `allies` (1 to 16) and `withTower` only on an
  Area with origin Allies. `refill` only on a Summon. A pet's `leash` is
  0 to 140, its `burst` 0 or 1; its `sel` has at most three stages, with
  no score but Nearest and no buff. A leash, movement, pet health or pet
  Armor modifier has no school and reaches some pet: one whose tags
  carry its tag (0: every pet), with a leash for a leash modifier. A
  buff's `undyingTag` and a card's `onPets` are one bit; the undying tag
  is some ward's or pet's; an `onPets` card is a talent with abilities
  and no `onWard`, its bit some pet's tag, and none of its abilities
  reaches less far than such a pet's `reach`. A ward's or pet's
  `armorBp` is 0 to 100,000. An expiry trigger's tag is some ward's or
  pet's.
- Slot growth: `rankReset` and `growWaves` (0 to 100) sit only on a slot
  ward that stands until replaced (an element, no life, no trip), and
  `growWaves` needs `rankReset`. A bound card (`bound`, an element) is a
  talent or stat card of the draft (not a spell, kit, starter or grouped
  card) whose slot some ward holds; its abilities join that slot's ward
  (`onWard`) or its pets (`onPets`, on pets that slot's wards summon
  alone). A card whose `needsCard` is bound is bound to the same slot.
- Enemy, ward, pet and tower kinds are all distinct.
- A caster needs a cast time, a cast cooldown and a power; a healer a cast
  range. A creature type is 0 to 9.
- `castFrom` (0 to 140 units, at most the spawn radius) goes only on a
  Bolt or Heal caster: a summoner already casts wherever it stands.
- `deathEnemy` and `deathCount` come together. The kind is some enemy's,
  no boss, has no `deathEnemy` of its own and, if it summons, calls no
  enemy with a `deathEnemy`. `fuse` is 0 or 1.

## Cards and the draft

A run whose content has starter cards opens on the starter draft: every
starter card, in card order, with no Skip. With any cards, a draft opens
at the end of every wave but the last (in Endless, every wave up to the
one before the enrage's, design.md section 5), offering only Skip when no
card is eligible. An open draft freezes the run: a step applies only the draft's
inputs (picks, refreshes and banishes) and the tick does not advance, so
an unattended run advances at most one wave; the step whose pick closes
the draft plays its tick. While a draft is open only a pick, a refresh or
a banish is accepted as input, each only then.

| Kind | Adds, at each pick |
| --- | --- |
| Spell | tower ability rows at rank 1, or the ward of a slot; picked once, raised by Rank cards |
| Rank | (generated) the next rank of an owned spell: every row it added, or its slot |
| Talent | its modifiers and triggers, up to `maxPicks` times; its passive and timed abilities join on the first pick, or every later drop of its ward (and, for a slot ward that stands until replaced, that ward at once). A Talent picked once (`maxPicks` 1, every tree node) may own a timed row of any act but Place: a node's gated pulse for its ultimate's buff |
| Stat | its modifiers, up to `maxPicks` times |

- A kit card (`kit`) is owned from the start, for the Rank cards of the
  tower's own abilities (Lightning Bolt) or of a starting slot ward (see
  Slot cards). It takes no spell slot and does not count as owning its
  family. A kit card of the tower's abilities stays owned for the whole
  run; a starting slot card is owned while its ward holds the slot.
- A card's modifier counts once per pick (value times picks); a card's
  trigger rolls once, at its chance times its picks, plus `chanceBp` times
  the picks of each card whose `chanceOf` names it (at most 100%).
- A slot card (a Spell card whose ward has an element; a totem card for
  the Shaman) takes no spell slot and replaces the ward of its slot at
  once: the new ward drops fresh, the slot keeps its rank up to the new
  card's `maxRank`, and the card it replaces is no longer owned (it can
  be drafted again), a starting slot card included.
- An offer holds `offers` cards (3), drawn by weight without replacement,
  never two with the same icon. A card's weight is its rarity's (60, 28,
  10, 2 for Common to Epic) times `familyWeight` (3) when the run owns a
  card of its family or of its second family (once, not per family), kit
  cards aside. A Rank card weighs as a Common card of its spell's
  families.
- Eligible: a Spell card not owned (a slot card always, a grouped card
  while its group has a free place, any other while one of `spellSlots`
  (3) is free); the Rank card of an owned spell below its `maxRank` (4 by
  default), a slot card's only while its ward holds the slot; a Talent or
  Stat card below its pick limit (a grouped Talent while its group has a
  free place) whose `needs` tag the tower, the run's ultimate or an owned
  card has
  (the Ultimate tag counts only through the run's ultimate, since the kit
  can hold an ability only an ultimate fires, and when a tree node
  unlocks the placeable, its tags count only in a run that has it); any
  card only once the card its `needsCard` names is owned, and the run owns
  a non-kit card of the family its `needsFamily` names; never a card
  that an owned card excludes (exclusions go both ways). A slot card
  counts for tags, `needsCard` and exclusions only while its ward holds
  its slot (see Slot cards).
- The draft after wave `rareDraft` (none by default) draws its first
  offer among the Rare and Epic candidates while any is eligible; a Rank
  card counts as Common. Its other offers, and every other draft, draw as
  above.
- Skip restores `skipHealBp` of the tower's health (3% by default, none
  on `Content.roster`'s rules), never past its maximum.

### Refresh and Banish

A run starts with the Refresh and Banish uses its Keep ranks give (see
Loadout) and spends them in wave drafts only: the starter draft takes
neither. Each one leaves the draft open, and several can be spent in one
draft while uses are left.

- `refresh` (no argument) deals a whole new draft that shows none of the
  icons shown just before it. It is taken only while the draft shows
  `offers` offers, a Refresh is left, and at least `offers` distinct
  icons that no shown offer has are left among the eligible cards and the
  Rank cards that can come; so it always deals a full draft. The rare
  draft's first offer follows the rare rule.
- `banish i` takes offer i's card out of the run's drafts for the rest
  of the run, then deals a whole new draft without spending a Refresh:
  never the banished card's icon (a card sharing it, a Rank card
  included, is left out of that new draft only), and none of the icons
  shown just before while at least
  `offers` other icons are left; with fewer, the other shown cards may
  be dealt again and the draft may be shorter, down to Skip alone. It is
  taken while a Banish is left and offer i is shown (1 to the offer
  count). A banned card is never offered again; banning a Rank card stops
  the later Rank cards of its spell, which keeps its rank; a card gated
  on the banned card waits for something else to meet its gate. A
  replaced slot card that was banned is never offered back.
- No check reads the input queue, and within one draft the offer count,
  the uses left and the full-draft check of a Refresh only ever go down
  as its inputs apply. So every input taken after earlier inputs of the
  same draft would have been taken before them: a step applies the
  draft's queued inputs in order, a pick after a refresh or a banish
  taking the offer of the new draft at its index, and an input the draft
  no longer allows when it applies (a second refresh with one use left)
  does nothing.
- One tick logs at most 32 inputs, the queue's size. In a wave draft the
  32nd place takes only Skip, which always applies, so a draft that has
  logged 31 inputs can still close, and nothing is taken after the 32nd.
- Replay: from the header, before each step, queue every logged input
  whose tick is the world's tick, in log order; every entry is taken
  again, and the queue holds them all. The refreshes, banishes and pick
  of one draft share one tick.
- Resume: a world restored from a snapshot resumes its own log at entry
  `inputLog.n + 1`, never at the first entry of its tick, which would
  queue again a refresh or a banish already applied.

### Slot cards

A one-card typed slot (a Seal, an Aspect, a pet, an Opener) is an element
slot whose ward has `life` 0 and a `hidden` look; its cards are Spell
cards that name that ward. These rules make it a slot rather than a totem:

- **A starting slot card.** A kit card may name a ward among the tower's
  starting `totems`, instead of abilities. The run owns it from the start
  and its ward holds the slot; it offers the slot's Rank cards (Seal of
  Righteousness to rank 4). From then on it is a slot card like the
  others: a slot card that replaces it keeps the rank, up to its own
  `maxRank`, and the starting card is no longer owned, so it offers no
  Rank card and the draft can offer it again (a Paladin goes back to
  Seal of Righteousness). Drafted back, its ward drops fresh, with the
  rows of the owned talents that add to it, and the slot keeps its rank
  up to the starting card's `maxRank`; its Rank cards are offered again.
- **What an offer of it reads.** Its own `rarity` (Common by default),
  `family` (none by default) and `icon`, as any card: no field is
  required beyond those every card has. Like every kit card it never
  counts as owning its family, so drafting it back weighs no other card
  up. A starter or kit card is never gated (`node`, `needsFamily`).
- **What follows its ward.** Its tags (its ward's, those of the ward's
  abilities included), its modifiers and the card itself count for other
  cards' `needs`, `needsCard` and exclusions only while it is owned,
  that is while its ward holds the slot: the talents of a replaced Seal
  or beast leave the draft, a card it excluded can be drafted, and both
  turn back when it returns. Exclusions go both ways, so a card it
  excludes, owned while it is out, keeps it from coming back. Rank
  cards are not picks of their own: they raise the slot's rank, which
  stays with the slot whichever of its cards holds it.
- **Pets leave with their slot ward.** When a slot card replaces the ward
  of its slot, the live pets of every pet spec that the old ward's Summon
  abilities name, its own and those of the talents that add to it
  (`onWard`), leave at once, in ally order, each with an `expire` event
  and no expiry trigger; then the old ward leaves and the new one drops.
  This happens when the pick is applied, in step 1. A pet of another
  spec stays, and so does every pet of that spec whoever summoned it, so
  a beast's pet spec belongs to its ward alone. Nothing else (a death, a
  redrop, the Totems act) sends pets off.
- A slot ward with `life` 0 never taunts, so enemies never attack it; it
  holds its slot until a card replaces it.
- **Talents of a standing slot ward.** A slot ward with no `life` and no
  `trip` drops only when a card puts it in its slot. A talent that adds
  to such a ward (`onWard`) and is picked while the ward holds its slot
  adds its abilities to the live ward at once, when the pick is applied
  in step 1: in the talent's order, at the slot's rank, each with its
  start delay, as a drop of the ward would give them (Improved Seal, a
  beast's extra summon). They take the lowest free rows, as any row
  added during a run, while a drop lays out the ward's own rows first and
  then its talents' in card order. A joined row can so sit below the
  ward's own rows and, in a pass, fire before them on the same tick; with
  two talents of one ward the order follows the picks. A talent row that
  must fire after the ward's own rows takes a later `prio`. They run
  in step 6 of the same tick: a row with no `delay` fires on the pick's
  tick, one with a `delay` of d ticks on the d-th tick counting the
  pick's. Rank cards of the slot raise them with the ward's own rows.
  When a card later replaces the ward they leave with it, its talent's
  pets with them; the new ward takes only the rows of talents that name
  it, and the old ward, drafted back, takes them again at its drop. A
  talent picked while another ward holds the slot waits for its ward's
  drop, and a ward that drops again (a totem with a life, a slot mine)
  takes it at its next drop. A talent picked again adds no second row.
- **The slot's rank reaches its pets.** A Rank card of the slot, like a
  growth, raises at once the rows of the live ward and those of the live
  pets of the pet specs its ward's Summons name (its own and its
  talents'), the rows talents added to them included: a pet a refill keeps standing (a Warlock's demon)
  takes the rank without being summoned again. A pet of another spec
  keeps its rank.
- **What stays with a talent.** Only a talent's rows follow its ward. Its
  own modifiers and triggers count while the talent is owned, whichever
  ward holds the slot. A bonus meant for one Seal or beast only is
  scoped to it: a modifier `tag` (or a trigger `ability` or `tag`) that
  only that ward's rows carry, or modifiers and triggers on the ward
  spec, which count only while it stands.
- **The slot's rank across a change.** A card that takes the slot cuts
  its rank to its own `maxRank`, and the ranks above are lost: a round
  trip through a card with a lower `maxRank` comes back at that rank. The
  cards of a slot a run is meant to switch back and forth (the Seals)
  share one `maxRank`, so a change costs no rank.
- **A rank that resets and grows.** A slot ward with `rankReset` 1 puts
  the slot back at rank 1 when its card takes the slot, a starting card
  drafted back included (a new pet starts untrained). With `growWaves`
  n as well, the slot gains a rank at the start of every n-th wave its
  occupant held to its end, up to its card's `maxRank`: from the wave
  `since` it took the slot (0 for a starting card, the wave just ended
  for a pick), the rank is 1 + floor((wave - 1 - since) / n). A Hunter's
  starting beast (n 3) reaches rank 2 at the start of wave 4 and rank 3
  at wave 7. The slot ward's rows and those of its live pets take the
  new rank. The cards of such a ward offer no Rank card.
- **Cards bound to a slot.** A talent or stat card with `bound` (an
  element) is owned for the slot's occupant only. The draft offers it
  only while a ward holds that slot. When a slot card replaces that
  ward, every card bound to the slot is no longer owned: its modifiers
  and triggers stop, its rows leave with the old ward and its pets, the
  draft can offer it again (up to its `maxPicks` anew), and the cards
  gated on it close (a pet's training). A card gated on a bound card
  (`needsCard`) is bound to the same slot, so it leaves with it.
- No boss rule. At most four slots (the element codes); the Shaman's
  totems use them all.

### Card groups

A tower's `groups` lists capacity groups: `groups = { 2 }` is one group
of two places (at most 8 groups, 1 to 8 places each). A card's `group`
names one, by position.

- A grouped card is a Spell card or a Talent picked once (`maxPicks` 1),
  never a kit, starter or slot card. It may still name a tree node.
- It takes no spell slot: a grouped Spell card leaves `spellSlots`
  free, and ranks up like any spell.
- It is eligible while its group holds fewer owned cards than its
  places. Nothing replaces a grouped card: a full group offers no more
  of its cards (the Priest's two Aura places).
- Read at each draft only; no tick step and no boss rule.

### Second families and family gates

- `family2` gives a card a second family (1 to 3, not its first, and
  only on a card that has a first). The card counts as owning both
  families, for the family weight of other cards and for family gates,
  and its own weight is multiplied once when either of its families is
  owned (Shadow Word: Pain for Discipline and Shadow).
- `needsFamily` (1 to 3) makes a card eligible only while the run owns a
  non-kit card of that family, first or second (the Rogue's poison
  boosters, for Assassination only). A starter or kit card has none.
- Read at each draft only; no tick step and no boss rule.

## The class tree and The Keep

Content can define a class tree (`tree`) and The Keep (`keep`), a tree
shared by every class. Their nodes are bought between runs (see Progress
below); a run only reads which nodes it owns.

- A tree node has an id (1-30), a branch, a cost and the nodes it comes
  after (`after`: any one of them, each earlier in the tree). It can carry
  an ultimate, unlock the tower's placeable (`placeable`), and add
  abilities, modifiers and triggers like a Talent card, to the tower or to
  the ward it names (`onWard`).
- A Keep node has an id, up to 10 ranks and a cost per rank. Each rank
  adds its modifiers and gives its draft uses per run (`refresh`,
  `banish`); a node may carry either or both. It adds no abilities or
  triggers.
- Each node compiles to a hidden Talent card that the run owns from its
  start (a tree node once, a Keep node once per rank) and the draft never
  offers, so its modifiers, triggers and ward abilities work as any
  card's do.
- A card can name a node (`node`): the draft offers it only in a run that
  owns that node.
- When a node unlocks the placeable, the tower has it only in a run that
  owns such a node. When the tree carries the ultimates, the run takes
  the ultimate of the node its header names, or none.

### Loadout

A run's header carries its loadout: `nodes`, the sum of 2^(id - 1) over the
nodes it owns; `keep`, each Keep node's rank in content order; `ult`, the
node whose ultimate it takes (0: the tower's own, if any). Only a missing
field counts as 0. A new run and a restore both reject a loadout that
names a node the content lacks, owns a node without one it comes after,
costs more than `pointsPerLevel` points per keystone level (when set),
ranks a Keep node past its maximum, or takes the ultimate of a node it
does not own or that has none. The Keep's point cap is Progress's alone:
a header's Keep ranks are checked against their maximum only. A run's
Refresh and Banish uses are, per kind, the sum over Keep nodes of the
node's rank times its uses per rank (`Sim.draftUses`); a replay derives
them from the header.

### Progress

`Sim.Progress` reads and writes the saved profile and makes a new run's
header; no step depends on it.

- Milestones are waves 5, 10 and 15 survived, and the win. Each pays one
  class point and one Keep point, once per class and keystone level. A
  win opens the next level.
- A class buys its tree nodes with its own points, each after one it
  comes after; the Keep buys ranks with the points of every class.
  Respec refunds every point, at no cost.
- A run takes the nodes bought while they fit `pointsPerLevel` x its
  level: the chosen ultimate's node first, then the placeable's, then the
  rest in tree order, each with the cheapest bought chain to a node it
  comes after. Its ultimate is the chosen one when that node is taken,
  else the first taken node's. The Keep ranks, in content order, fit
  `pointsPerLevel` x its level or, when higher, the highest level any
  class has claimed a milestone at. Points past either cap stay banked.
- A claim counts the wave in progress, or the next one while the draft
  after a wave is open (`Progress.waveOf`).
- A damaged profile loads whole: a field or an entry that is malformed is
  dropped alone. A dropped field starts over, but a dropped or missing
  `unlocked` is the level after the class's best win. `Sim.Records` loads
  the best wins, the Endless bests and the recent runs the same way.
- The addon keeps what a load drops in the saved data, in the lists
  `profileBroken` and `recordsBroken`, until the player resets their
  progress. It never reads them.
- Keep ranks are saved by Keep node id, so they stay on their node when
  the content adds or moves one.
- `Progress.repair` fits a profile to the content and to its points: it
  drops node bits and Keep nodes the content lacks, nodes owned without
  one they come after, and ranks past their maximum, then the last nodes
  in tree order while the class spent more than it earned, and the last
  Keep ranks while the Keep did. An ultimate
  no longer owned falls back to the first owned one. The addon runs it
  on the first use of each profile.

## Random draws

Crits and trigger chances draw from their own streams (CRIT, PROC),
separate from the spawn streams, so the build never changes which enemies
a wave sends, and a crit never shifts a proc. Each wave owns a SPAWN
substream: a wave with alternatives draws its pick first, as it starts,
then each spawn event draws its ray (one draw per enemy, or per pack;
none for a relative direction). Card offers draw from DRAFT,
one substream per draft, so the offers of a draft do not depend on how
many draws earlier drafts made. A refresh or a banish redeals from its
draft's own substream, after that draft's deal, so a run that spends no
use draws as one without them. A run that goes on into Endless adds a
SPAWN substream for each Endless wave and a DRAFT substream for each
Endless draft as it goes on, never inside a step: an Endless wave draws
its replayed wave's pick and spawns from its own, so the waves it
replays draw anew. Chance modifiers change a trigger's
chance, not its stream: a trigger they lift to 100% or drop to 0 stops
drawing. A Random selector stage draws from PICK,
once per pick among two or more enemies. The tower's block and dodge
draw from PROC, once per melee hit whose outcome is uncertain. A roll draws only when
its chance is strictly between 0 and 100%: a forced or impossible roll
leaves its stream untouched.

## Events

The simulation pushes presentation events into a ring buffer of 4096 entries
and never reads them back. Each event is (kind, a, b, x, y, v). The wave
event comes only in content with alternatives, once per wave start,
before that wave's spawns:

| Kind | a, b | x, y | v |
| --- | --- | --- | --- |
| spawn | id, content kind | position | |
| shot | source id, target id (0: a buff, a summon or a placed ward) | source position | ability id (0: an enemy's ranged attack) |
| arc | from id, to id | from position | ability id |
| area | source id, ability id | centre | radius |
| hit | source id, target id (the tower to itself: a health cost) | target position | damage x 2 + crit bit |
| status | target id, status id | target position | end tick |
| control | target id, 1 slow / 2 root / 3 stun / 4 attack slow / 5 lockout | target position | end tick |
| knock | enemy id, 0 | its new position | its new distance |
| death | id, content kind | position | |
| explode | id, content kind | position | |
| split | dead enemy id, adds spawned | where it fell | the adds' content kind |
| castStart | caster id, cast kind | caster position | end tick |
| cast | caster id, target id (0: a summon) | caster position | cast kind |
| castStop | caster id, 0 | caster position | locked until |
| interrupt | source id, caster id | caster position | ability id |
| heal | healer id (0: Skip; the tower for a trigger's heal or a leech), target id | target position | health restored |
| buff | buff id, stacks (1 for a buff that does not stack) / 0 ended | 0, 0 | end tick |
| absorb | attacker id, shield buff id | tower position | damage absorbed |
| avoid | attacker id, 1 block / 2 dodge | tower position | the attacker's damage |
| lane | owner id, ability id (0: a channel ended early) | owner position | first tick the lane is open |
| taunt | enemy id, source id | enemy position | first tick no longer held |
| expire | ward or pet id, content kind | position | |
| draft | draft number (0: starter), offer count | 0, 0 | |
| wave | wave number, its picked alternative (0: none) | 0, 0 | |
| pick | card id (0: Skip), rank (0: the card itself) | 0, 0 | |
| refresh | draft number, offer count after the redeal | 0, 0 | Refreshes left |
| banish | banished card's id, its rank (0: the card itself) | 0, 0 | Banishes left |

## Saved state

A snapshot writes the header and its loadout, live slots (and the tower's), with their attack
slow and stun kind only for content whose abilities set them, and with their used status
entries (their stacks only for content with a stacking status; restore
gives every used entry 1 otherwise), every ability row, the action lane's open tick and its channel
target's slot and id (only for content with a lane), the keep buffs
(each used row's absorb only for content with a shield, its stacks only
for content with a stacking buff; restore gives every used row 1),
counters, delayed actions and each trigger's next ready tick, the element slots (each filled slot's
start wave only for content with a slot that grows), each card's picks, the
draft and its offers (then, only for content whose Keep gives draft uses,
the Refresh and Banish uses left and each card's banned bit), the wave schedule (the spawns to come, each group's
spawns left and next event, each wave's picked alternative only for
content with alternatives and only for the waves that have them, and each
wave's last event direction only for content with a relative direction),
the streams, the input queue and log. The trigger
queue is always empty between ticks, so it is never saved, nor are its
event amounts; so is the list of the tick's deaths still to spawn their
adds. A freed slot holds only zeros, so it is not written. Derived
values (the modifier list, cached haste, the trigger table, stream handles,
the grid and scratch lists) are rebuilt on restore and never hashed.

The header names the run's class and the hash of its content. Restore
reads the class first and compiles that class's set only; the snapshot
resumes on it while the set's hash still matches, and is rejected when
the class has no set or its content changed.

Restore rejects a snapshot holding a value the step cannot run on: a role
that does not match its team, a position or distance outside twice the
arena's width, a target on the wrong side, a spent row other than the
ultimate, an element slot that does not hold its own totem, a live
ward of an element other than the one its slot holds, a slot
holding a ward that is neither an owned card's nor a starting totem no
card names,
an empty slot that starts filled, an input
argument outside 32 bits, health above its maximum or a maximum below 1,
a tower maximum or Armor its modifiers do not give, a loadout that does
not fit the content, a tree or Keep card not owned as the loadout says,
tower ability rows other than those its kit, placeable (when owned),
ultimate and owned cards give, once each, a live ward holding a row
other than its own abilities and those of the owned talents that add to
it, or one more often than they list it,
a status with charges holding none or more than it has, a status value
outside 0 to 2^28, a used entry with stacks outside 1 to its `stackCap`
or an empty one with any, a keep buff's absorb outside 0 to 2^28 or on
a buff that is no shield, its stacks outside 1 to its `stackCap`, a
free buff row holding either, an attack slow or a stun kind on
anything but an enemy, an attack slow outside 0 to 10,000 or ending
before tick 0, a stun kind outside 0 to 3 or, in a running world, on
an enemy whose stun ended before the current tick, a lane that
opens before tick 0 or more than 100,000 ticks ahead, a channel target
slot outside the live range, a negative channel target id, or a slot
without an id or an id without a slot, a slot card
owned while another ward holds its slot (so never two owned cards of one
slot) or whose slot ranks above its `maxRank`, a kit card of the
tower's abilities not owned exactly once, a group
holding more owned cards than its places, a ward with neither a life nor
a trip that has an end of life, a ward whose Armor is not its share of
the tower's, a pet whose speed, max health or Armor its spec and
modifiers do not give, a slot's start wave below 0 or past the current
wave, a growing slot whose rank is not the one its waves give, a bound
card owned while no ward holds its slot,
a wave's alternative not picked exactly once the wave has started, a
group's spawns left below 0, above its count or not a whole number of
packs, a group of an alternative still to pick that spawned or one of an
alternative passed over with spawns left, spawns to come other than the
sum of those left in the waves without alternatives and the picked sets,
a wave's last direction outside 0 to 255,
draft uses left below 0 or above what the header's Keep ranks give, or
any spent before the first wave draft, a banned bit other than 0 or 1, on
a hidden card, or banned cards other than the Banishes spent in number,
an offer the
draft could not have dealt (a banned card among them), a queued input
that does not match the draft (only picks, refreshes and banishes while
one is open, none of them otherwise; a queued refresh with an argument or
one the draft does not allow, a queued banish without its index or one
the draft does not allow, checked once the offers are), and the like.
The count of logged refreshes and banishes is not checked against the
uses spent: a logged input can apply as a no-op.

## Field reference

Every field the compiler accepts, by the table it sits in, with its unit,
its range and its default; "required" means the compiler refuses content
without it. The sections above give each field's rules, and Content
checks the combinations the compiler refuses. Units:

- ticks (20 per second); for control, a lockout or a taunt, ticks count
  enemy phases (see Control);
- bp (10000 = 100%); "bp of U" is a power in bp of the class unit;
- units: arena units, which the compiler turns into 1/256 units;
- speed: 1/256 arena unit per tick;
- a bit: one tag or mark bit, 2^0 to 2^29; bits: a sum of such bits,
  below 2^30;
- an id names an entry of the content table of that kind (0: none).

### Content

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `unit` | health, 1 to 100,000 | required | U, the class unit: the damage of power 10000 at rank 1 |
| `rules` | table | required | the rules below |
| `tower` | table | required | the tower below |
| `abilities`, `statuses`, `buffs`, `counters`, `wards`, `pets`, `cards`, `enemies` | lists | none | the entries below, each with a unique `id` (1 to 1,000,000; a card's id 1 to 2^31 - 2, its spell id) |
| `waves` | list | none | the wave schedule below |
| `tree`, `keep` | lists | none | the class tree's nodes and The Keep's |

### Rules (`rules`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `armorK` | 1 to 100,000 | required | K in the Armor reduction A / (A + K) |
| `spawnRadius` | units, 1 to 140 | required | the spawn ring's distance from the tower; no range reaches it |
| `offers` | cards, 1 to 4 | 3 | cards in an offer |
| `skipHealBp` | bp, 0 to 10,000 | 300 | the tower's health a Skip restores |
| `familyWeight` | 1 to 10 | 3 | weight factor of a card of an owned family |
| `keystoneBp` | bp, 0 to 10,000 | 1000 | enemy health, damage and cast power per keystone level above 1, compounding |
| `keystoneHighFrom` | level, 0 to 1,000 | 0 (none) | the level above which a level adds `keystoneHighBp` in place of `keystoneBp` |
| `keystoneHighBp` | bp, 0 to 10,000 | 0 | enemy health, damage and cast power per keystone level above `keystoneHighFrom` |
| `keystoneSteps` | table, level (2 to 1,000) to bp (0 to 10,000) | none | the step into a named level, in place of `keystoneBp` or `keystoneHighBp` |
| `keystoneEase` | table, level (1 to 1,000) to bp (1 to 10,000) | none | the share of a named level's enemy scale that the level plays; the levels above it keep theirs |
| `affixes` | list of at most 8 rows | none | keystone affixes: a row is active from its `from` level up (see below) |
| `rareDraft` | wave, 0 to 1000 | 0 (none) | the draft after this wave opens on a Rare or better card |
| `pointsPerLevel` | points, 0 to 100 | 0 (no cap) | tree points a run may spend per keystone level |
| `lowHpBp` | bp, 0 to 10,000 | 2000 | the health share at or below which an enemy carries LOW |
| `blockBp` | bp, 0 to 10,000 | 5000 | the share of a blocked hit that lands |
| `threats` | 0 to 8 | 0 (none) | run threats the seed draws one of; groups may list `counts` |
| `pairs` | 0 to 32 | 0 (none) | family pairs the seed draws one of; alternatives may list `pair`, groups `enemies` |
| `rarityWeights` | list of 4, each 1 to 1000 | 60, 28, 10, 2 | offer weight per rarity, Common to Epic |

An affix row is `{ id, kind, from, ... }`: `id` 1 to 8, unique; `kind` the
rule it runs; `from` the first keystone level it is active at, 1 to 1,000
(it stays active at every level above). At most one row per kind and
target. Kind `AFFIX_SCALE` takes `who` (`AFFIX_REGULAR`: enemies with
neither the elite nor the boss flag, adds and summons included;
`AFFIX_BOSSES`: elites and bosses), `hpBp` and `dmgBp` (0 to 10,000): the
health, melee damage and cast power of those enemies are multiplied by
(1 + bp) once, in the keystone scale, under the same cap. The affixes of a
level are a function of its keystone and the content, so they are not
stored in a run; the rows are part of the content hash, so a saved run
made under other rows is refused.

A `AFFIX_WOUND` row (Mortal Wound) has `stepBp` (1 to 10,000), `stacks`
(1 to 15) and `ticks` (1 to 1200), with `stepBp * stacks` at most 10,000.
Each melee hit the tower takes that is not dodged (a blocked one counts)
adds a stack up to `stacks` and sets all of them to lapse `ticks` after
it; ranged hits and casts add none. While stacks stand, every heal of the
tower (leech, a trigger's heal) is cut by `stepBp` a stack of what
heals, rounded down with the lost fraction carried to the next heal. The
stacks, their lapse tick and the carry are saved (snapshot format 17).

An `AFFIX_BOLSTER` row (Bolstering) has `bp` (1 to 2,000), `stacks` (1 to
10) and `radius` (units, 1 to 140). A regular enemy (neither elite nor
boss) that dies of a hit (a tower, ward, pet or status hit; not its own
explosion) gives one stack to each living regular enemy within `radius` of
where it fell, at the end of the tick once the dead are freed and before the
tick's death spawns, so a body killed in the same tick gives nothing and a
split's adds are never rallied by it. A stack adds `bp` of the body's
health, rounded down with a point more for the share of the bodies its id
names (the spawn's rule), to its maximum and its current health, and `bp`
to the damage of its plain attack by the same rule, whether that attack is
melee or ranged; a cast takes none. Stacks stop at `stacks`, are saved in
a per-enemy column (snapshot format 18, written only in content with such
a row) and are zeroed with the slot. The board tints a body at three stacks
or more.

An `AFFIX_RAGE` row (Raging) has `bp` (1 to 10,000). A regular or elite
enemy (never one with the boss flag) whose health is at or under the low
mark (`rules.lowHpBp`) hits `bp` harder with its plain attack, melee or ranged,
and with a bolt. Its plain attack multiplies into the same product as Bolstering's stacks, then takes the
one-point share by id; a bolt's power takes a plain `bp` inside the bolt
branch, so an enemy heal never grows. Nothing is saved. The board tints
such an enemy red, over the Bolstering tint.

### Tower (`tower`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `kind` | 1 to 100,000 | required | content kind, for the board; distinct from every enemy, ward and pet kind |
| `hp` | health, 1 to 10^9 | required | base maximum health |
| `armor` | Armor, 0 to 100,000 | required | base Armor |
| `radius` | units, 1 to 50 | required | body radius; melee enemies stop at it plus their own |
| `x`, `y` | units, -100 to 100 | required | position |
| `abilities` | ability ids | required | the kit; the first is the base attack |
| `mods`, `triggers` | lists | none | modifiers and triggers that always count |
| `totems` | ward ids | none | starting slot wards, one per element |
| `groups` | list of 1 to 8 places each, at most 8 | none | card groups, named by position |
| `spellSlots` | 0 to 8 | 3 | spell cards a run holds outside slots and groups |
| `gcd` | ticks, 0 to 10,000 | 0 | the action lane's busy time for a member without its own |
| `placeable` | ability id | 0 | the Place act the player drops |
| `ultimate` | ability id | 0 | the tower's own ultimate, when the tree carries none |

### Abilities (`abilities`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `act` | 1 to 10 | required | Strike, Chain, Area, Field, Interrupt, Buff, Place, Summon, Totems, Drop (`Defs.ACT_*`) |
| `school` | 1 to 7 | required | Physical, Nature, Fire, Frost, Holy, Shadow, Arcane |
| `cd` | ticks, 1 to 100,000 | required | cooldown; haste shortens it |
| `tags` | bits | 0 | what modifiers, triggers, cards and buffs match |
| `power` | bp of U, 0 to 1,000,000 | 0 | the hit at rank 1; for Totems the burst |
| `rankBp` | bp, 0 to 100,000 | 3500 | power added per rank above 1 |
| `rankOf`, `fixedRank` | ability id; rank 0 to 4 | 0, 0 | act at that ability's rank, or at a fixed one |
| `passive`, `manual` | 0 or 1 | 0 | fired only by triggers; fired only by the player |
| `idle` | 0 or 1 | 0 | a Buff that fires with no enemy alive; only a Buff takes it |
| `delay` | ticks, 0 to 100,000 | 0 | a new row's first wait (a fuse) |
| `prio` | 1 to 15 | 8 | the pass a timed row fires in |
| `range`, `minRange` | units, 0 to 140 | 0 | the target band from the owner; for a Place, how far from the owner the ward may land |
| `sel` | up to 3 stages | none | the selector (Selector stages below) |
| `radius` | units, 0 to 140 | 0 | an Area's or a Totems burst's radius |
| `origin` | 0 to 6 | 0 | an Area's centre: 0 the owner, 1 to 4 that element's totem, 5 the trigger's target, 6 the allies |
| `minRangeOf` | ability id | 0 | an Area's inner bound is that ability's modded radius |
| `allies`, `withTower` | 1 to 16; 0 or 1 | 1, 0 | an Area on the allies: how many centres, the tower among the candidates |
| `cap` | targets, 0 to 1024 | 1024 | the most targets of an Area, a splash or a Totems burst |
| `jumps`, `jumpRange`, `falloff` | 1 to 16; units 0 to 140; bp 0 to 10,000 | 1, 0, 0 | a Chain's hits, bounce reach, loss per bounce |
| `jumpCtr`, `jumpsPer` | counter id; 1 to 16 | 0, 1 | bounces added per point that counter holds |
| `splash`, `splashBp` | units 0 to 140; bp 0 to 10,000 | 0, 0 | a Strike's splash radius and share |
| `status` | status id | 0 | the status a hit applies |
| `stacks` | 1 to 100 | 1 | stacks a hit adds |
| `consume` | status id | 0 | the status a hit removes from a survivor |
| `vsMark`, `vsBp` | a bit; bp -10,000 to 100,000 | 0, 0 | damage added against a target with that mark |
| `eliteBp` | bp, -10,000 to 100,000 | 0 | damage added against elites and bosses |
| `critBp` | bp, -10,000 to 10,000 | 0 | crit chance added |
| `critMark` | a bit | 0 | a sure crit against a target with that mark |
| `pierceBp` | bp, 0 to 10,000 | 0 | the share of the target's Armor ignored |
| `leechBp` | bp, 0 to 10,000 | 0 | the share of the health removed that heals the tower |
| `addCounter` | counter id | 0 | stored power each hit adds, emptied by the firing |
| `slowBp`, `slowTicks` | bp 0 to 10,000; ticks 0 to 100,000 | 0, 0 | movement speed taken away, and for how long |
| `rootTicks`, `stunTicks` | ticks, 0 to 100,000 | 0 | root and stun |
| `breakable`, `freeze` | 0 or 1 | 0 | the stun's kind |
| `atkSlowBp`, `atkSlowTicks` | bp 0 to 10,000; ticks 0 to 100,000 | 0, 0 | attack slow (10,000: disarm) |
| `lockTicks` | ticks, 0 to 100,000 | 0 | cast lockout |
| `knock` | units, 0 to 140 | 0 | pushed that far out |
| `tauntTicks` | ticks, 0 to 100,000 | 0 | taunt toward the owner |
| `needBuff`, `noBuff`, `noBuff2` | buff ids | 0 | gates on keep buffs |
| `buffLeft` | ticks, 0 to 1,000,000 | 0 | `noBuff` passes this close to that buff's end |
| `minTargets`, `maxTargets` | enemies, 0 to 64 | 0, -1 (no maximum) | the crowd count gate |
| `crowdRadius`, `crowdElite` | units 0 to 140; 0 or 1 | 0, 0 | where the crowd gate counts; an elite or boss passes it |
| `hpBelow` | bp, 0 to 10,000 | 0 (no gate) | fires only at or under that share of the tower's health |
| `orElse` | ability id | 0 | the fallback |
| `ctr`, `cost` | counter id; points 0 to 10^9 | 0, 0 | the counter paid and the least spent |
| `costMax` | points, `cost` to 10^9 | `cost` | the most spent |
| `spendAll` | 0 or 1 | 0 | spends all the counter holds |
| `costStep` | points, 1 to 10^9 | 1 | the step of a spend above `cost` |
| `below` | points, 0 to 10^9 | 0 (no bound) | fires only while the counter holds less |
| `perPoint`, `statusPerPoint` | bp of U, 0 to 100,000; 0 to 1,000,000 | 0, 0 | power added to the hit, to its status, per point above the cost |
| `durationPerPoint`, `controlPerPoint` | ticks, 0 to 100,000 | 0, 0 | status and control ticks added per point above the cost |
| `perUnit` | 0 or 1 | 0 | a Summon's `count` per whole `cost` spent |
| `lane`, `busy`, `channel` | 0 or 1; ticks 0 to 10,000; 0 or 1 | 0, 0 (the tower's `gcd`), 0 | action lane membership, its busy time, a channel |
| `hpCostBp` | bp, 0 to 10,000 | 0 | health cost, of the tower's maximum health |
| `hpCostOf`, `hpCostKill` | 0 or 1 | 0 | of its current health; only when the target stands |
| `hpFloorBp` | bp, 0 to 10,000 | 0 | waits while paying would leave less |
| `buff` | buff id | 0 | a Buff act's keep buff |
| `ward` | ward id | 0 | a Place's or a Drop's ward |
| `lead`, `wardCap` | ticks 0 to 200; wards 1 to 8 | 0, 1 | a Drop lands ahead of a walker; its wards standing |
| `pet`, `count`, `petCap` | pet id; 1 to 16; 1 to 16 | 0, 1, 16 | a Summon's pet, pets per firing, most standing. On a Strike, `pet` alone: its live pets with no target take the enemy the strike hit, if it lives, and with `stay` 1 keep it (Summon Hawk's dive) |
| `refill` | 0 or 1 | 0 | a Summon tops its pets up to `petCap` |

### Selector stages (`sel`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `filter` | 0 to 4 | required | Any, Elite, Lacks, Mark, No mark (`Defs.F_*`) |
| `param` | status id, or a bit | 0 | Lacks: the status; Mark and No mark: the mark |
| `score` | 1 to 8 | required on a Strike, a Chain or a Drop; an Area's, a Field's or a Buff's is not read | Nearest, Most health, Farthest, Least health, Lowest share, Random, Dense, Marks (`Defs.S_*`) |
| `buff` | buff id | 0 | the stage counts only while that buff is up |
| `nomark` | a bit | 0 | the enemy lacks that mark too |
| `hold` | 0 or 1 | 0 | a root or stun would take on the enemy |

A pet's `sel` takes `filter`, `param`, `nomark` and `hold`; its score is
always Nearest.

### Statuses (`statuses`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `duration` | ticks, 1 to 1,000,000 | required | how long it lasts |
| `period` | ticks, 0 to 100,000 | 0 (no ticks) | time between ticks |
| `power` | bp of U, 0 to 1,000,000 | 0 | each tick at rank 1 |
| `rankBp` | bp, 0 to 100,000 | 3500 | power added per rank above 1 |
| `school` | 0 to 7 | 0 (none) | its ticks' school |
| `tags` | bits | 0 | its ticks' tags, besides the periodic tag |
| `mark` | class-local bits, below 2^18 | 0 | marks its carrier holds |
| `charges` | 0 to 100 | 0 | hits that spend it |
| `stackCap`, `growStacks` | 1 to 100; 0 to 100 | 1, 0 | stacks held; stacks gained per own tick |
| `pool` | 0 or 1 | 0 | holds an amount its ticks share out |
| `unique` | 0 or 1 | 0 | on one enemy at most |
| `keep` | 0 or 1 | 0 | never evicted |
| `leechBp` | bp, 0 to 10,000 | 0 | the share of a tick's health that heals the tower |
| `takenBp` | bp per stack, -10,000 to 100,000 | 0 | damage its carrier takes from the keep |
| `takenSchool`, `takenTag`, `takenDot` | 0 to 7; a bit; 0 to 2 | 0, 0, 0 | of that school, that tag, and 0 hits and ticks, 1 ticks, 2 hits |
| `armorDown` | bp per stack, 0 to 10,000 | 0 | the share of the carrier's Armor ignored |
| `weakenBp` | bp, 0 to 10,000 | 0 | its attacks and bolts deal less |
| `castSlowBp` | bp, 0 to 100,000 | 0 | its casts take longer |

### Keep buffs (`buffs`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `duration` | ticks, 1 to 1,000,000 | required | how long it lasts |
| `mods` | list | none | its modifiers, counted while it is up |
| `tags` | bits | 0 | what buff duration and shield modifiers match |
| `charges`, `consumeTag` | 0 to 1000; a bit | 0, 0 | firings of that tag that spend it |
| `spendOn` | 0, 11 or 12 | 0 | a block or a dodge spends a charge |
| `stackCap` | 1 to 10 | 1 | stacks held |
| `ultimate` | 0 or 1 | 0 | an ultimate's buff (counts in part on a boss) |
| `rankTo`, `rankTag` | rank 0 to 4; a bit | 0, 0 | abilities of that tag act at that rank |
| `cdTo`, `cdTag` | ticks 0 to 100,000; a bit | 0, 0 | abilities of that tag fire again within that |
| `endAbility` | ability id | 0 | fires when it ends |
| `marks` | bits | 0 | marks the targets of its `consumeTag` count as carrying |
| `undyingTag` | a bit | 0 | allies with that tag stay at 1 health |
| `shield` | 0 or 1 | 0 | holds an absorb |
| `shieldBp` | bp of the tower's base health, 0 to 10,000 | 0 | the cap's base share |
| `shieldPower`, `shieldRank` | bp of U 0 to 1,000,000; ability id | 0, 0 | the cap's own power, at that ability's rank |
| `shieldFill` | bp, 1 to 10,000 | 10,000 | the least of its cap it holds when applied |
| `store` | counter id | 0 | the counter what it absorbs goes to |

### Counters (`counters`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `cap` | points, 1 to 1000 (10^9 for a store) | required | the most it holds |
| `store` | 0 or 1 | 0 | holds an amount rather than charges |
| `start` | points, 0 to `cap` | 0 | what it holds at the start of a run |
| `decay` | ticks, 0 to 100,000 | 0 (never) | empties that long after its last gain |
| `fade` | 0 or 1 | 0 | decay counts from the gain that lifted it from 0 |
| `refill` | ticks, 0 to 100,000 | 0 (never) | refills to its cap that long after reaching 0 |
| `waveBp` | bp, 0 to 10,000 | 10,000 | the share it keeps at each wave start |
| `hold` | buff id | 0 | no decay and no spend while that buff is up |

### Modifiers (`mods`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `stat` | 1 to 27 | required | what it changes (below) |
| `value` | the stat's unit, -100,000 to 100,000 | required | how much |
| `tag` | a bit | 0 (any) | abilities, buffs, allies or triggers carrying it |
| `school` | 0 to 7 | 0 (any) | abilities of that school |
| `ctr` | counter id | 0 | counted once per point that counter holds |
| `mark`, `each`, `perStack` | a bit; 0 to 600; 0 or 1 | 0, 0, 0 | only against a target with that mark; once per entry, per stack |

| Stat | Code | Unit of `value` |
| --- | --- | --- |
| damage, haste, crit chance, crit multiplier, against elites | 1 to 5 | bp |
| range | 6 | units |
| radius, status and control duration, ally life, max health, buff duration, range share | 7 to 12 | bp |
| Armor | 13 | Armor |
| cost | 14 | points |
| damage taken, block, dodge, Armor penetration, trigger chance | 15 to 19 | bp |
| cap | 20 | targets |
| shield, leech | 21, 22 | bp |
| pet leash | 23 | units |
| pet movement, pet health | 24, 25 | bp |
| pet Armor | 26 | Armor |
| mitigation | 27 | bp |

### Triggers (`triggers`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `on` | 1 to 13 | required | the event (`Defs.ON_*`) |
| `effect` | 1 to 18 | required | the effect (`Defs.EFF_*`) |
| `a`, `b` | 0 to 1,000,000 | 0 | the effect's arguments (see Triggers) |
| `c` | 0 to 2^29 | 0 | the third argument; a tag bit for a Cut or a Reset that names no ability |
| `chance` | bp, 0 to 10,000 | 10,000 | the chance it runs |
| `icd` | ticks, 0 to 100,000 | 0 | internal cooldown: skipped that long after it ran |
| `chanceTag` | a bit | its `tag` | what chance modifiers read |
| `tag`, `ability`, `status`, `school` | a bit; ids; 0 to 7 | 0 (any) | filters on the event's source |
| `buff` | buff id | 0 | runs only while that buff is up (a break: that shield) |
| `buffUp` | 0 or 1 | 0 | the `buff` filter reads a gate's window: not on the buff's end tick; needs a `buff`, no break |
| `mark` | a bit | 0 | the event's enemy carries that mark |
| `elem` | element, 0 to 4 | 0 | an expiry of that element's totem only |
| `noEcho`, `onlyEcho` | 0 or 1 | 0 | ignores echoes and extra attacks; hears them alone |
| `ranged` | 0 or 1 | 0 | a hit taken from range or a bolt counts too |

### Wards (`wards`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `kind` | 1 to 100,000 | required | content kind, for the board |
| `hpBp` | bp of the tower's health, 1 to 10,000 | required | its health |
| `radius` | units, 1 to 50 | 2 | body radius |
| `abilities`, `mods`, `triggers` | lists | none | its rows; modifiers and triggers only on a totem |
| `tags` | bits | 0 | added to its abilities' (and the totem tag) |
| `elem` | element, 0 to 4 | 0 | its slot: a totem or slot ward; 0 a placed or dropped ward |
| `life` | ticks, 0 to 1,000,000 | 0 (no end) | how long it stands |
| `fixedLife` | 0 or 1 | 0 | life modifiers leave it |
| `redrop` | ticks, 1 to 100,000 | 20 | a slot drops it again that long after it left |
| `trip`, `tripLife` | units 0 to 140; ticks 0 to 1,000,000 | 0, 0 | a mine's trip radius and life once tripped |
| `armorBp` | bp of the tower's base Armor, 0 to 100,000 | 0 | its Armor |
| `burst` | 0 or 1 | 0 | runs its expiry triggers when killed |
| `rankReset`, `growWaves` | 0 or 1; waves 0 to 100 | 0, 0 | its card sets the slot to rank 1; a rank per that many waves held |

### Pets (`pets`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `kind` | 1 to 100,000 | required | content kind, for the board |
| `hp` | health, 1 to 10^9 | required | its health |
| `speed` | speed, 1 to 25,600 | required | its movement |
| `reach` | units, 1 to 140 | required | where it stops from its target, centre to centre |
| `radius` | units, 1 to 50 | 2 | body radius |
| `abilities` | ability ids | none | its rows |
| `tags` | bits | 0 | added to its abilities' and the pet tag |
| `sel` | up to 3 stages | none (any enemy) | its target |
| `leash` | units, 0 to 140 | 0 (none) | it takes enemies only that close to the tower |
| `stay` | 0 or 1 | 0 | it keeps a live target until it dies or leaves the leash |
| `life` | ticks, 0 to 1,000,000 | 0 (no end) | how long it stands |
| `burst` | 0 or 1 | 0 | runs its expiry triggers when killed |
| `armorBp` | bp of the tower's base Armor, 0 to 100,000 | 0 | its Armor |

### Cards (`cards`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `kind` | 1 to 3 | required | Spell, Talent, Stat (`Defs.CARD_*`) |
| `icon` | file id, 1 to 2^31 - 2 | required | its face's icon; no offer holds two of one icon |
| `abilities`, `mods`, `triggers` | lists | none | what it adds |
| `ward` | ward id | 0 | a Spell card's totem or slot ward |
| `tags` | bits | those of its abilities and ward | what other cards' `needs` read |
| `rarity` | 1 to 4 | 1 (Common) | its offer weight |
| `family`, `family2` | 0 to 3 | 0, 0 | its families |
| `needsFamily` | 0 to 3 | 0 | offered only with a card of that family owned |
| `needs` | a bit | 0 | offered only with that tag owned |
| `needsCard` | card id | 0 | offered only with that card owned |
| `excludes` | card ids | none | cards it cannot be owned with, both ways |
| `maxPicks` | 1 to 16 | 1 | how often a Talent or Stat card is picked |
| `maxRank` | 1 to 4 | 4 | a Spell card's top rank |
| `starter`, `kit` | 0 or 1 | 0 | in the starter draft; owned from the start |
| `group` | 0 to 8 | 0 (none) | the card group it takes a place of |
| `chanceOf`, `chanceBp` | card id; bp 0 to 10,000 | 0, 0 | adds chance to that card's triggers per pick |
| `onWard` | ward id | 0 | a Talent's abilities join that ward |
| `onPets` | a bit | 0 | a Talent's abilities join the pets with that tag |
| `bound` | element, 0 to 4 | 0 | owned for that slot's occupant only |
| `node` | tree node id, 0 to 30 | 0 | offered only in a run that owns that node |

### Tree and Keep nodes (`tree`, `keep`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `id` | 1 to 30 | required | its bit in a loadout (tree) or its saved key (Keep) |
| `icon` | file id | required | its face's icon |
| `cost` | points, 1 to 100 | required | its price (a Keep node's, per rank) |
| `branch` | 0 to 3 | 0 | a tree node's family branch |
| `after` | node ids | none | a tree node is bought after any one of these |
| `ultimate` | ability id | 0 | the ultimate a tree node carries |
| `placeable` | 0 or 1 | 0 | a tree node unlocks the tower's placeable |
| `abilities`, `mods`, `triggers`, `onWard`, `onPets` | as a Talent card's | none | what a tree node adds |
| `ranks` | 1 to 10 | required | a Keep node's ranks; it adds `mods`, `refresh` and `banish` only |
| `refresh` | uses, 0 to 10 | 0 | a Keep node's Refreshes per run per rank |
| `banish` | uses, 0 to 10 | 0 | a Keep node's Banishes per run per rank |

### Enemies (`enemies`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `kind` | 1 to 100,000 | required | content kind, named by wave groups |
| `hp`, `armor` | health 1 to 10^9; Armor 0 to 100,000 | required | before the wave and keystone scales |
| `radius` | units, 1 to 50 | required | body radius |
| `speed` | speed, 1 to 25,600 | required | its walk |
| `damage` | health, 0 to 1,000,000 | required | each attack |
| `cooldown` | ticks, 1 to 100,000 | required | between attacks |
| `range` | units, 0 to 140 | required | its attack range; 0 melee |
| `flags` | 0 to 3 | 0 | 1 elite, 2 boss |
| `creature` | 0 to 9 | 0 | creature type (`Defs.CREATURE_*`) |
| `castKind` | 0 to 3 | 0 (none) | Bolt, Heal, Summon (`Defs.CAST_*`) |
| `castTicks`, `castEvery` | ticks, 0 to 100,000 | 0, 0 | the cast's length; its cooldown |
| `castPower` | health, 0 to 1,000,000 | 0 | a bolt's damage or a heal |
| `castRange` | units, 0 to 140 | 0 | a healer's reach |
| `castFrom` | units, 0 to 140, at most `spawnRadius` | 0 (none) | a Bolt or Heal caster casts on its approach from this distance of its target; none at or inside its stop distance |
| `castEnemy`, `castCount` | enemy kind; 0 to 10 | 0, 0 | a summoner's adds |
| `deathEnemy`, `deathCount` | enemy kind; 0 to 10 | 0, 0 | the enemies it spawns where it dies |
| `fuse` | 0 or 1 | 0 | it dies with its first attack |

### Waves (`waves`)

| Field | Unit, range | Default | What |
| --- | --- | --- | --- |
| `at` | tick, from the previous wave's to 10,000,000 | required | when it starts |
| `scale` | bp, 1 to 100,000 | 10,000 | its enemies' health and melee damage |
| `groups` | list | none | its spawn groups |
| `alts` | 2 to 16 sets, each `{ groups = ... }` | none | alternative group sets, one picked as the wave starts (in place of `groups`) |
| `pair` | 1 to `rules.pairs` | none (every pair) | an alternative's family pair: it is picked only in that pair's runs |
| `enemy` | enemy kind | required (or `enemies`) | a group's enemy |
| `enemies` | list of `rules.pairs` enemy kinds | none | a group's enemy under each family pair, in place of `enemy`; all bosses or none |
| `count` | 1 to 1000 (0 to 1000 with `counts`) | required | a group's enemies |
| `counts` | list of `rules.threats` counts, each 0 to 1000 | none | a group's enemies under each run threat, in place of `count`; ignored without threats |
| `every` | ticks, 1 to 100,000 | required | between a group's spawn events (one enemy each, or one pack) |
| `delay` | ticks, 0 to 100,000 | required | a group's first spawn after the wave starts |
| `pack` | 1 to 1023, dividing `count` | 1 | enemies per spawn event |
| `rows` | 1 to `pack` | `pack` | a pack's bodies per row; each later row starts 3 units farther out |
| `arc` | rays, 0 to 127 | 0 | the half-width of a pack's rows around its centre |
| `turn` | rays, 0 to 255 | none (drawn) | each event's centre this many rays from the previous event of its wave, without a draw |

## Not built yet

In build order, for the Shaman first:

1. The fourth offer, as a Keep node (not built).
2. The board's cast bar (not built: the simulation gives it the `lane`
   event and `world.laneAt`, and nothing on the board reads them) and
   ground zones (not built). The Keep has four nodes, not the dozen once planned.
