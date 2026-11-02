# Keystone Keep — class content

How the nine class sets share one engine and one set of presentation
tables. The mechanics are in [effects.md](effects.md); the design is in
[design.md](design.md).

## Shared content

`Content/Shared.lua` holds what every class set uses as is:

- the rules (`Content.shared.rules`), including `pointsPerLevel`, which
  the Keep reads from whichever class runs, and the thresholds every
  class is to share: `lowHpBp` (2000, the health share at or below which
  an enemy counts as low) and `blockBp` (5000, the share of a blocked hit
  that still lands). Compile checks both are 0 to 10000; no step reads
  them yet;
- the enemy roster (kinds 40-49), each enemy with its creature type (see
  [effects.md](effects.md#enemy-casts)), and its waves;
- the ten neutral cards and the buff one of them grants (buff id 6);
- the looks of the roster and of the default tower (kind 1);
- `Content.classes`, the nine class keys in the game's order.

A class set references these tables (`rules = Shared.rules`,
`enemies = Shared.enemies`, `waves = Shared.waves`) and puts the neutral
cards and the shared buffs after its own with `Shared.join`. It never
writes them: a change there changes every class.

## Ids

Content ids become array indices when a set compiles, so they only need
to be unique within their own kind of object, and may be as sparse as a
class likes. Two things are global across sets and need more care:

- `Content.visual`, keyed by content kind, and `Content.areaVisual`,
  keyed by ability id, which the board reads for every class;
- the locale keys `CARD_<id>`, keyed by card id.

So each class numbers every id it defines in its own block of 1000.
Class k uses `k * 1000 + 1` to `k * 1000 + 999`:

| Class | k |
| --- | --- |
| Warrior | 1 |
| Paladin | 2 |
| Hunter | 3 |
| Rogue | 4 |
| Priest | 5 |
| Mage | 7 |
| Warlock | 8 |
| Druid | 9 |

Within the block:

| Ids | Offset |
| --- | --- |
| Abilities | +1 .. +399 |
| Statuses | +400 .. +449 |
| Buffs | +450 .. +499 |
| Counters | +500 .. +549 |
| Wards | +600 .. +699 |
| Pets | +700 .. +799 |
| Kinds (tower, wards, pets) | +800 .. +999 |

- The Shaman keeps its own small ids: abilities 1-39, statuses 1-3, buffs
  1-5, counters 1-2, wards 101-109, pet 201, kinds 20-30.
- Kind 1 is the default tower, which any class may use; a class that wants
  its own tower look gives its tower a kind from its block.
- Kinds 40-99 belong to the roster. Kinds 2-19 are the test fixture's.
- Card ids are spell ids and icons are file ids, outside the blocks. A
  card id belongs to one class only, apart from the neutral cards.
- Tree node ids are 1 to 30 in every class: they are bits of a run's
  header, not presentation keys.

A test over every class set in `Content.classes` checks the blocks, that
no card id, ability id or tower, ward or pet kind appears in two classes,
that no class kind falls in the roster's range, and that no locale key is
set twice.

## Tags and marks

Tags and marks are bits 2^0 to 2^29. A `tags` field is a sum of them
(below 2^30); a filter (a modifier's tag, a trigger's tag, `consumeTag`,
`rankTag`, `cdTag`, a card's `needs`, `vsMark`, a Mark stage) names one.

- **Shared tags**, bits 2^0 to 2^11, mean the same in every class: SPELL,
  MELEE, TOTEM, ULT, PERIODIC, FIELD, SWING, PET and PLACE. The engine,
  the neutral cards and the Keep read only these. LIGHTNING (2^2), SHOCK
  (2^3) and CHAIN (2^10) mean something only to the Shaman; other classes
  leave them unused.
- **Class-local tags**, bits 2^12 (`Defs.TAG_LOCAL`) to 2^29: each class
  names its own as locals in its content file. Classes reuse the same
  bits, since a run only ever sees one class's content.
- **Class-local marks**, bits 2^0 to 2^17: a status carries only these
  (`Defs.MARK_LOCAL_MAX`). Each class numbers its own from 2^0; the
  Shaman's are FLAME and STORM.
- **Shared marks**, bits 2^18 to 2^29, are reserved for marks the engine
  will read from an enemy's state or creature type (`Defs.MARK_HELD` down
  to `Defs.MARK_UNHOLY`). No status may carry them, and no step reads
  them yet: a filter on one matches no enemy.

## Capacity

- A world has 128 ability rows. The tower's kit, its placeable, one
  ultimate and every card's own abilities (tree nodes included) take at
  most 64; wards and pets share the rest, and never take a row the tower
  may still need.
- Tags and marks, ids and kinds have the ranges above; the other limits
  (triggers, modifiers, counters, buffs, cards) are in
  [effects.md](effects.md#content-checks).
