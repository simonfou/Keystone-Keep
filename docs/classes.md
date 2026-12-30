# Keystone Keep — class content

How the nine class sets share one engine and one set of presentation
tables. The mechanics are in [effects.md](effects.md); the design is in
[design.md](design.md).

## The classes

In `Content.classes` order. The tower's Armor keeps the class's armour
type: plate 60 to 70, mail 40 to 50, leather 30, cloth 20. Its health
places the class. Every class plays the roster, and a tower has the
health at which the balance gate ([below](#the-balance-gate)), before
keystone 1 was eased, read a run drafted by card value within the placed
band of 35-45% and a random draft at 10% or less, so the health follows the class's kit and not its
armour type: the mail Hunter has the most, the cloth Mage the least. U
is the class's unit (`unit`),
the damage its powers are written against; the id block is the one
under [Ids](#ids).

| Class | Armour | Tower health / Armor | Families | U | Id block | Content |
| --- | --- | --- | --- | --- | --- | --- |
| Warrior | plate | 1955 / 70 | Arms, Fury, Protection | 72 (one rank-1 Heroic Strike) | 1 | [warrior.md](classes/warrior.md) |
| Paladin | plate | 1700 / 60 | Holy, Protection, Retribution | 40 (one rank-1 Holy Strike) | 2 | [paladin.md](classes/paladin.md) |
| Hunter | mail | 2700 / 40 | Beast Mastery, Marksmanship, Survival | 36 (one rank-1 Auto Shot) | 3 | [hunter.md](classes/hunter.md) |
| Rogue | leather | 2444 / 30 | Assassination, Combat, Subtlety | 40 (one rank-1 Sinister Strike) | 4 | [rogue.md](classes/rogue.md) |
| Priest | cloth | 990 / 20 | Discipline, Holy, Shadow | 60 (one rank-1 Smite) | 5 | [priest.md](classes/priest.md) |
| Shaman | mail | 1556 / 50 | Elemental, Enhancement, Restoration | 90 (a rank-1 Lightning Bolt deals 81) | its own small ids | [shaman.md](classes/shaman.md) |
| Mage | cloth | 887 / 20 | Arcane, Fire, Frost | 30 (one rank-1 Shoot) | 7 | [mage.md](classes/mage.md) |
| Warlock | cloth | 1680 / 20 | Affliction, Demonology, Destruction | 90 (one rank-1 Shadow Bolt) | 8 | [warlock.md](classes/warlock.md) |
| Druid | leather | 1225 / 30 | Balance, Feral, Restoration | 60 (one rank-1 Wrath) | 9 | [druid.md](classes/druid.md) |

The Warrior, Paladin and Rogue towers also dodge 5% of hits.

## Files of a class

Each class owns four files, and touches no other:

| File | Holds |
| --- | --- |
| `KeystoneKeep/Content/<Class>.lua` | the class set, registered as `Content.sets.<CLASS>`, and its looks |
| `KeystoneKeep/Locales/enUS_<Class>.lua` | the class's strings |
| `tests/classes/<class>.lua` | the options of the generic class tests and the class's own tests |
| `docs/classes/<class>.md` | the class content: kit, families, tree, departures from the design |

The TOC lists every class's content and locale file, in
`Content.classes` order. A class whose file registers no set, or whose
set does not compile, is left out: `Main.classes()` lists only the
classes whose set compiles, and the tests skip a class without a set
with one line. A class's content uses only what the engine (`Sim/`) and
the shared content offer; where it approximates a primitive the engine
lacks, its doc says so.

## Content file rules

A content file is data, loaded by the client and by the headless tests
under the same lint as the simulation, with stricter globals:

- no global at all: no `error`, `pairs`, `ipairs`, `type`, `math` or
  `string`. Everything comes through `ns` (`ns.Sim.Defs`,
  `ns.Sim.Int`, `ns.Content.shared`);
- no `#`, `/`, `%` or `^`: arithmetic goes through `ns.Sim.Int`
  (`floorDiv`, `floorMod`), loops run on `while t[i]`, bits are written
  out (`2 ^ n` is fine in tests, not in content);
- integers only.

A Sim, Content or Locales file the TOC does not list fails the lint.

## Looks

`Content.visual` (by kind) and `Content.areaVisual` (by ability id) are
shared by every class. A class adds its looks with

```lua
Content.addVisuals("WARRIOR", { [1800] = { r = 200, g = 150, b = 90, size = 3 } },
  { [1012] = { r = 255, g = 200, b = 120 } })
```

which raises at load when a key already has a look, so two classes never
overwrite each other. A look with `hidden = true` is not drawn: every
slot ward with an element and `life` 0 (a Seal, an Aspect, a pet slot)
needs one, and the generic compile test checks it.

The board (`UI/Board.lua`) draws a look by its fields:

| Field | Meaning |
| --- | --- |
| `r`, `g`, `b` | the colour, 0-255 (170 grey when absent) |
| `size` | the radius in arena units, as the simulation's |
| `hidden` | not drawn |
| `ground` | a see-through disc under the enemies |
| `cracks` | on a `ground` look: on Forever, the cracked, glowing ground of the `blast` impact in place of the disc, for as long as the ward lives (Flamestrike) |
| `fanX`, `fanY` | an offset from the entity, in arena units |
| `display` | the CreatureDisplayInfo id of an enemy of the roster or a creature that fights for the keep: the look is a **token** |
| `px` | a token's smallest portrait side at the default window (absent: no floor) |
| `frame` | an enemy token's rank: `"elite"` (a lesser boss) or `"boss"` (an end boss) |
| `pet` | on a creature of the keep: the one that stays with the hero, drawn over the others |

Without `display`, an enemy is a square, the tower a square and the
keep's other allies (totems, traps, the Arcane Orb) discs. A token is
the creature's round portrait
(`SetPortraitTextureFromCreatureDisplayID`, a face on a black disc) on a
disc in the look's colour that shows as a ring around it, 1.25 times the
portrait's side (1.4 for an end boss). The portrait's side is the radius's
or `px` grown with the board (`px` holds at the default board side of 251
units and doubles with a board twice that), whichever is larger. The
ring takes the hit flash, the cast, the control and the affix tints as a
square does; the portrait takes all but the flash too, so a state reads
on the face. A token's stun is paler than a square's, so a stunned
elite stays apart from its gold. A lesser boss wears the target frame's
elite dragon (atlas `UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold`) and an end boss
the winged one (`...-Gold-Winged`), sized and placed around the portrait
as the target frame places them, the portrait centred in the frame's
opening; the frame dims while the flash lasts, and a health bar rests
over the frame where it rises over the ring. Under a frame the ring is
fully transparent, so nothing of it shows outside the frame: the frame is
the token's border, and the ring keeps its size, which places the token.
A client without the atlas keeps the ring alone, and a client without
the portrait call draws the ring's disc. A token's death leaves a
fading disc as wide as the token was drawn. End bosses draw over lesser
bosses over regular tokens; ground looks and area flashes lie under every
enemy.

A creature that fights for the keep (a Hunter's beast or hawk, a demon, a
treant, a spirit wolf) takes its look from
`Content.summonLook(size, display, px, pet)` (`Content/Shared.lua`), so
all of them wear one silver ring that no enemy role has:

```lua
Content.addVisuals("HUNTER", { [3820] = Content.summonLook(2, 165, 20, true) })
```

Its token draws over the enemies', and the hero's own pet (`pet`) over
the other summons. It takes no health bar and no announcement. A totem or
a trap keeps its disc: the client draws all four totems with one wooden
face, and the disc's colour is what tells the element.

The board draws on two frames. The low one, under the tower's model
(`UI/Skin.lua`), holds the enemies, the keep's creatures, the ground
looks, the area flashes, the splits and Frost Nova's impact; the canvas,
over the model, holds the tower, the keep's other allies, the sparks,
deaths and explosions, the other impacts, and the tower's overlay. So no
token or enemy's square covers the tower, its model or its overlay; what
the canvas draws for one (its health bar, a bolt, a missile, a spark, a
death, an explosion or an impact) can still cross them. Over the canvas, the ability rows
(`UI/Labels.lua`) draw under the wave and boss announcements
(`UI/Announce.lua`), both under the window's overlay.
Under both frames, on the board's own frame, the run's title
(`UI/RunTitle.lua`) names the run's family pair along the top edge in
`GameFontNormalLargeOutline` (16 px, gold, outlined) while the run plays,
so every entity draws over it; it steps under the boss's health strip
while that shows. The run's threat (`UI/RunThreat.lua`) hangs right under
it, "Threat: <name>" in `GameFontNormalOutline` (12 px, orange,
outlined), shown and sized as the title is. An enemy's token is never
drawn over the tower either: where its ring's disc would overlap the
disc of the tower's square (the tower look's size, whether the square or
the model shows), the token is drawn pushed out along the ray from the
tower's centre through its position until the two discs touch, straight
down from a token on the tower's centre. Only the drawing moves, never
the simulation's position, and a steady token costs no call. A hit on a
token, its shot, its death, its explosion and its split are pushed out
the same way, the token's width from the event's position, so its death
disc touches the tower as the token did and an explosion or a split
grows from there.
A creature of the keep stands where its enemy does, and several called
together stand on one point. So its token draws beside its place: the
hero's pet 10 arena units to the left of the line from the tower through
it, each other on the first side no live one holds, of 10 to the right, 24
to the left and 24 to the right. Nearer the tower's centre than 16 units
that distance shrinks to none, so a creature that walks through the tower
draws as a straight line under the tower's model, at 1.2 times its walk's
pace 10 units aside and 1.8 times at 24. One called onto the tower's centre
draws beside the disc, touching it, and joins its place over the first 40
units it walks. A creature that stands still draws still. Its hits, its
shots, its missiles and its death draw where its token is.
Square enemies are not pushed. The roster's tokens are in
`Content/RosterLooks.lua`, their names in `Locales/enUS.lua` as
`ENEMY_<kind>`, which the boss's health strip shows.

A look's `frame` also announces the enemy when it spawns (`UI/Announce.lua`):
its `ENEMY_<kind>` name shows in a band along the board's bottom edge,
under the tower and its ring, in `GameFontNormalLarge` (16 px, gold) for a
lesser boss for 2.5 s and in the same font scaled 1.25 times (20 px) for
an end boss for 3 s, fading over the last 0.8 s or 1 s. A wave start of content
whose waves have alternatives (the `wave` event) shows `WAVE_FMT`'s text,
the window title's own ("Wave 7"), in `GameFontHighlightLarge` (16 px,
white) for 2 s, fading over the last 0.6 s. The band holds three rows
that stack: a new line renews the same line where it shows (two enemies
of one kind make one line), or takes the highest free row, or, with all
three taken, the row closest to its end among those an earlier render
took; a line keeps its row while it shows. A line shows only at the
render after its event, and only if it still holds: the world's current
wave, an enemy standing on the board. Events kept for one render merge:
a later wave event replaces an earlier one, and a name kept twice is
kept once. With more lines holding at one render than rows, end bosses'
lines show first, then lesser bosses', then the wave's, earlier before
later within a rank; the same order picks what a full list of eight kept
events drops. A name the locale lacks shows nothing. No line
shows while the run waits (paused, a draft, the run over), a board reset
clears them, and a world handed to the driver drops the events it holds,
so a restored or replayed run tells nothing of its past. Below the default
board side the band scales down with the board (at least to half).

A fuse enemy's `explode` event bursts at its position: a scarlet (255, 30,
30) disc at 0.85 alpha that grows from its death disc's width to 2.5 times
it over 0.5 s while it fades, over a pale gold (255, 225, 140) core of
that width that fades over 0.2 s, both over the entities and the death
disc. A death is a still disc or square (0.3 s) and an area flash a still
see-through disc under the entities (0.35 s), so the burst reads apart
from both. A `split` event that spawned adds shows a disc in the adds'
colour at 0.6 alpha, under the entities, growing from 6 to 20 arena units
across (at least 12 to 40 px at the default board, grown with it) over
0.4 s; a split of no add shows nothing. Bursts take a pool of twelve
slots of their own, apart from the sparks, each with a texture on either
frame (an explosion's on the canvas, a split's on the low one). A new burst takes a slot
whose burst is over; in a full pool an explosion takes the oldest split's
texture, or with none the oldest burst's, and a split takes the oldest
split's or shows nothing, so splits never hide an explosion. A live burst sets its size and alpha each frame;
once over, it costs nothing.

A hit leaves a pale gold (255, 255, 191) spark 1.5 arena units wide; a
critical hit (the `hit` event's value odd: twice the damage, plus one on
a crit) leaves a rose red (255, 60, 110) one 2.5 units wide, apart from
the hit's gold and the explosion's scarlet. Sparks take a ring of 96
textures in turn. Area flashes take a ring of their own, at most 32: a
texture whose flash is over, else a new one, else the next in turn, so
the ring grows no larger than the flashes shown at once.

### Impacts

On Forever, a strike of the tower's own also shows what hit
(`UI/Impacts.lua`): up to four flat pictures of the client's spell
textures on the enemy, over its spark and its death disc and under the
health bars, that turn, grow, step through a sheet's frames and fade
within a second; the fire of `blast` and `pillar` takes 1.4 s, and the
ground `blast` leaves glowing 2.1 s. Classic Era shows none. Its look is
a name of that file's `LOOKS`, read from `Content/SpellKits.lua`, outside
the hashed content:

- `Content.impactOf[CLASS][ability]`: the ability's own look, or `false`
  for none;
- else none for a pet's attack, `Content.impactMelee` for a melee ability
  and `Content.impactSchool[school]` for any other.

A new class's abilities show an impact with no entry; an entry gives one a
look closer to its spell. A buff, a drop, a ward and a summon show none.
`blast`, `pillar`, `flames`, `icetrap` and `frostnova` lie on the
ground: they show once, centred on the ability's area and sized by its
width, taken as at least 28 px at the default board (a Hunter's trap as
it goes off, Frost Nova). `blast`, Explosive Trap's, spreads to one and
a half times that width and sends a column of fire up from it, almost
three of them high, as the ground model it shares with Flamestrike does.
Flamestrike's `pillar` is that fire alone: its ward shows the cracked
ground itself, until it stops burning (`cracks`), and both at once would
be twice as bright. Frost Nova's, centred on the tower, draws under its
model. An area with any other look shows it on each enemy it hits,
wherever the board draws that enemy: an end boss at the tower is drawn
past the radius that reaches it.

A look is as large as its target is drawn, between 20 and 44 px at the
default board, follows it, and stays where it died. Six impacts show at
once. When they all do, a new one takes the place of the commonest (then
the oldest) if its ability is rarer, or as rare and from a later render,
else it does not show. An ultimate's ability is the rarest; the others
rank by their cooldown, but one that is triggered, spends points or
needs a buff ranks at three seconds at least, over every base attack:
its cooldown does not tell how often it comes. The hero's gesture and
cast visual go by the same rank. Enemies the same look hits in one
render, less than 7 arena units apart, share one impact: the pictures
add light, and a pile of them is a white blot. A hit that no strike came
before (a burn's tick, a cost the tower pays itself) shows none, and a
pause, a run's end, a reset and a new world hide them all.

The frames and the turns are texture coordinates set at each render, which
both clients have, so an impact follows the board's clock and allocates
nothing. A full pool costs at most 72 widget calls a frame, and none once
it is over.

### Missiles

A shot sends something from the tower to its target (`UI/Bolts.lua`). On
Classic Era, it is a tracer, a small square in flight for 0.12 s, and
nothing for a melee ability; every shot flashes a square where it leaves
from. On Forever, it is a missile, with no flash: up to three flat
pictures of the client's spell textures, turned to fly nose first, that
spin or step through a sheet's frames on their way. Its look is a name of
`LOOKS` in `UI/Bolts.lua`, read from `Content/SpellKits.lua`, outside the
hashed content:

- `Content.missileOf[CLASS][ability]`: the ability's own, for a spell that
  has a missile in the game. A melee ability flies it too (Righteous
  Hammer is thrown), and so does an area. `false` sends nothing: a strike
  at arm's length with no melee tag, such as a poison, a Seal's hit or
  Riposte; what another ability's hit or cast sets off on its own target,
  such as Frostbite or a talent's stun; a Judgement, since its Seal's own
  flies; a taunt or a mark, such as Hunter's Mark; a strike whose pet flies
  there itself, such as Summon Hawk's dive;
- without an entry, nothing for a melee ability, an area, a drop (a trap,
  Flamestrike) or a pet's bite (a pet's strike that reaches 8 units or
  less), and `Content.missileSchool[school]` for any other: a small bolt.

A new class's ranged abilities fly a missile with no entry; its procs on a
hit need `false`. An enemy's shot keeps its flash and a red tracer on both
clients.

A missile flies for 0.15 to 0.26 s, whatever the distance. The hit has
already landed in the simulation and its impact shows at once, so the
missile trails it as the tracer does, and its flight is short enough for
the two to read as one strike. A shot that deals no damage (Serpent Sting,
Concussive Shot, a curse) lands no hit: its missile leaves in the same
frame all the same, for where its target is drawn. An area around the
tower (Multi-Shot) sends one missile to each enemy it hits, a ward's
(Volley's pulse) one to its centre, and the jumps of a chain fly on from
enemy to enemy. Missiles draw over the enemies, their sparks and their
deaths, and under the impacts. Twelve show at once, the newest taking the
place of the oldest; a pause, a run's end, a reset and a new world hide
them all, tracers too; they make no sound. A full pool costs at most 72
widget calls a frame, allocates nothing, and costs nothing once it has
landed.

### The tower's overlay

`UI/Tower.lua` draws over the tower what `Content/Looks.lua` lists by
class: `towerState`, the states its badge shows (first match wins);
`ultRing`, the buffs that ring it while they run; and `pips`, the
counters, one icon or bar per counter above 0, in the list's order, with
no place kept for one that does not show. The icons stand side by side in
one row centred under the tower, their top 0.46 of its side below its
bottom edge; a bar stands there too, under the icons where a list has both.
They draw over the enemies behind them. The badge takes the tower's square's
top left quarter: the board keeps every enemy token out of the tower's disc,
so no token draws where it is. While
the tower's hero shows, whose legs fill that quarter, the badge stands
over its head instead, its top at `Skin.top`, right under the ability
rows, and the tooltip's mouse area reaches up to it. A `pips` entry is

| Field | Meaning |
| --- | --- |
| `ctr` | the counter's content id |
| `n`, `per` | an icon counts 1 per `per` points, up to `n` (at most 5), where its edge turns gold |
| `icon` | the counter's icon, a FileDataID: the card or node that fills the counter, or the ability that fills or spends it where no one card does. Its side is 0.516 of the tower's |
| `cards` | card ids, one of which must be owned for the row to show. Required for a counter that starts above 0 |
| `bar` | `true`: a bar in place of an icon, 2.5 of the tower's side wide and 0.2 high, filled by the counter's share of its `cap` |
| `r`, `g`, `b` | a bar's fill colour, 0-255 (white when absent) |

A row's name and its line on the tower's tooltip are the locale keys
`PIP_<CLASS>_<ctr>` and `PIP_<CLASS>_<ctr>_TIP`, and a state's name
`HEROSTATE_<CLASS>_<buff, card or kind>`. The Warrior's Rage is a bar in
red (255, 0, 0). A bar whose value
changes costs one `SetWidth`; a steady bar costs nothing.

The badge leaves out a state the tower's model shows: while the model
(`UI/Skin.lua`) shows the display of a state of `Content.skins`, a badge
for that same buff or card does not show (a Druid in Cat Form needs no
Cat Form icon). A tower drawn without a model, a model still loading or
failed, or a model showing something else (the player's character as
the tower's hero, the Warrior's standard) keeps its badge. A skin state
names a buff, a card or a slot ward; a ward state holds while its ward
holds the slot, so its display stays on the tower while the ward's pet
or totem is down.

### The ability rows

`UI/Labels.lua` stacks over the tower, for a second, the name and icon
of each ability the tower fires. An ability reads the card that lists it
(its name and icon), the tree node that lists it or whose ultimate it is
(the node's name and icon) or the placeable (`PLACE_<CLASS>`).
`Content.towerAbility` in `Content/Looks.lua` gives an ability a name
and icon of its own instead, by class: content id -> icon, a FileDataID,
its name the string `ABILITY_<CLASS>_<id>`. An entry is an ability of
its class that a list puts on the tower, the tower's own or a card's or
tree node's: a kit ability no card lists (Intercept), or a spell a card
lists beside the one the card is named for (the Rend card's Sweeping
Strikes, the Feral card's Claw). A ward's ability, a node's ultimate and
the base attack take no entry; a shared test holds the rule. What fires
in an ability's place, or as a buff it starts ends, reads that
ability's name. The base attack and what fires in its place have no
row, and nor do the wards' and pets' own shots.

## Strings

`Locales/enUS_<Class>.lua` sets, on `ns.L`:

- `CLASS_<CLASS>`, the class name, and `PLACE_<CLASS>`, the placeable's
  short name;
- `BRANCH_<CLASS>_1` to `_3`, the family names;
- `NODE_<CLASS>_<id>` and `NODE_<CLASS>_<id>_FACE` for every tree node;
- `ABILITY_<CLASS>_<id>` for every ability `Content.towerAbility` names
  (see The ability rows);
- `CARD_<id>`, the name, at most 18 characters; `CARD_<id>_FACE`, at most
  42 characters, starting with a digit or a sign; `CARD_<id>_TIP`, the
  game's full name, only where the card shortens it; `CARD_<id>_NOTE`,
  optional, at most 42 characters, a line the draft shows under the
  card's face (the race of a racial card). A card without one shows
  nothing more. Rank cards add II, III or IV to their spell's name, which
  must still fit, and show the note in the tooltip and, until the spell
  has a damage share, under their line. A note is written for rank I: on a
  card above it, a percentage in the note that the rank raises shows at
  the card's rank. It is found by its value, so no other percentage in the
  note may equal it;
- `CARD_<id>_RANKS`, optional: the wording of the card's Rank line, where
  the line made from data (`189% to 238% Arcane, ...`) would not fit 42
  characters or must name a part. `{n}` stands for number n as "old to
  new" with its percent sign, `{n>}` for "old>new" without. The numbers
  come in this order: the ward's abilities', its pets', then the card's
  own, each a hit then its damage over time. What a hit gains per point
  above its cost has no number: a line made from data ends with it, and
  under a template the tooltip gives it;
- `LOOK_<CLASS>_<id>`, `_FACE` and optional `_NOTE` and `_TIP`, under the
  same limits, for every card `Content.cardLook` gives a look.

`Content.cardLook` in `Content/Looks.lua` lets a card read as another
name while a card of its class is owned, by class: card id ->
`{ card = <id>, icon = <FileDataID>, shows = <ability id> }`, `shows`
being the one ability whose numbers the Rank cards' lines then give, as
the look's face does. While `card` is owned, the draft
(the card and its Rank cards, their tooltips) and the ability rows show
the `LOOK_` strings and the look's icon in place of the card's; the
card's id, numbers and ranks stay its own. The Druid's kit card, Wrath,
reads as Claw in a Feral run, the base attack its Rank cards raise
there.

A missing string shows as its key. `Locales/enUS.lua` keeps the interface
strings and the neutral cards'.

A draft offer shows each of its texts on one line of a fixed width
inside the card; the client cuts a longer text short, and the card's
tooltip shows it in full. The line is 249 units, about 43 characters of
the 10 px font, fewer where wide letters or digits crowd it, so a
character limit does not guarantee a fit. The class tests hold every
card's face and note to 36 characters, which leaves room for those wide
ones; the generic limit of 42 is looser. A Rank card's line is made from
the data, and a UI test also measures each one against the card with the
letter widths read in the game. A node's face shows only in the talent's
tooltip, which wraps, and has no limit.

A text says what the ability does, with its numbers and its limits: how
often it acts, what it costs, its stack cap, what it leaves out, and the
quarter a boss takes of an ultimate. A percentage of damage is of the
class's unit; one that is of another spell names that spell, and only
when it is true of its number. The class tests build the numbers of
these texts from the content data.

## Tree

- The root node 16 opens the placeable, after any ultimate node
  (`after = { 1, 6, 11 }`).
- Branch b takes nodes `5(b - 1) + 1` to `5b`, the first being its
  ultimate: ultimates at 1, 6 and 11.
- Costs 1, 2, 2, 3 and 3 down a branch; 2 for the root.
- The Shaman departs: Elemental takes nodes 1-6 (costs 1, 2, 2, 3, 3, 3),
  Enhancement 7-11 and Restoration 12-15 (costs 1, 2, 3, 3), so its
  ultimates sit at 1, 7 and 12 and its root at `after = { 1, 7, 12 }`
  ([classes/shaman.md](classes/shaman.md)).
- A node that raises an ultimate names a tag of that ultimate alone, since
  a node's card is owned whichever ultimate the run takes.

## Tests

`tests/classes/<class>.lua` is called with the test library `T`
(`tests/lib.lua`: checks, run helpers, the tough waves, the locale and id
checks) and returns

```lua
local T = ...
return {
  options = { quiet = { [1007] = "why no event shows it" }, support = { 12345 } },
  tests = { { "what it checks", function() ... end }, { "a slow one", function() ... end, 20 } },
}
```

A test's optional third field is its cost in seconds, for one far slower
than 0.1 s, so that the shards share the slow ones out.

Every class with a set runs the generic class tests (`tests/generic.lua`)
with its options, then its own tests:

- **compile**: the set compiles within the budgets (64 tower rows, 64
  triggers, 128 modifiers in force, 8 counters, 16 buffs, 128 cards with
  the tree and the Keep), which it prints, its ids stay in its block
  and apart from every other class's, and its slot wards look hidden;
- **strings**: every card, node, branch, the class and its placeable have
  their strings in the class's locale file, within the limits above,
  Rank card names included; the file sets no other key;
- **tough runs**, one per ultimate: a tower that does not fall owns every
  card (a group's places taken in turn: the run of the i-th ultimate
  starts at the group's card (i - 1) times its places, in card order and
  wrapping, so the runs together own up to places times ultimates
  cards of a group), takes each slot's cards in turn (the starting one
  included), uses its ultimate and placeable, on the eight tough waves
  and the legacy roster they name (`T.withToughWaves`, whatever roster
  the set holds);
  every ability fires, every status, buff and counter is reached, no
  presentation event and no trigger queue entry is dropped, and the
  status evictions are reported;
- **determinism**, per ultimate: the same seed gives the same run, and a
  snapshot at many ticks restores to the same run;
- **zero allocation** and the **tick time** with every card at 500
  entities, against the legacy test set's (at most 3 times), with no trigger
  queue entry dropped there either (a field kill whose per-hit or death
  triggers overflow the 2048 entries fails here);
- **the gate**, at keystone 1 (`gateLevel`), seed i being
  `tools/balance.lua`'s `1000 + 7919 * i`. On the roster, a careless
  draft is meant to lose: an always-Skip run loses on each of the first 8
  seeds, ending on waves 8-14, and a random one wins at most `randomGate`
  of the first 60 (21, 35%, unless the class states another limit); these
  are the cheap checks of the class's balance
  gate (`tools/gate.sh`, below), which the suite does not run. Off the
  roster, an always-Skip run loses on each of the first 8 seeds and a
  greedy one wins at least 16 of the first 24 (`noSkipGate` turns that
  off); a rate, so that a shared change that moves single runs does not
  flip it;
- **the tree**: every node's ability fires in a run that owns the tree;
- **the feel gates**, only for the families the `feel` option marks (see
  below).

The tests of the engine, the UI, the tools and the test library play no
class: they play the fixture, test sets of their own, or the legacy set.
`tests/legacy.lua` holds that set, registered as `LEGACY` and never
shipped: the Shaman's kit, cards and tree with its own copies of the
rules, the legacy roster and its 20 waves, the neutral cards, the Sayge
buff and the Keep, sharing no table with the live content. Its card
strings resolve through the live locale by card id, so no test asserts
their text; its looks are the live ones. A change to one class then
fails only that class's tests: its file, and its own rows of the tests
that cover every class (named `<CLASS>: ...`, registered with
`T.eachClass` or by class). Where a shared test file pins a value per
class (the content hashes, the abilities named apart, the label rows),
each class's entry stands on its own line with a blank line around it,
so that changes to two classes merge apart.

The options (`tests/generic.lua` lists them) name what a class's content
needs: abilities no event shows (`quiet`), a driver step (`step`), the
inputs, the run length, the support cards the boss-alone build leaves out
(`support`), the families' names (`families`), the families' feel
roles (`feel`) and the sets their gates play (`feelSets`), on the
roster the random gate's limit (`randomGate`, stated only where it
differs from 9), and the rules the balance gate reads the class by where
they differ from its rows (`gate`, under The balance gate below). A key
the list does not hold, or a gate rule `Balance.gateRules` does not
take, fails the load, so a misspelt option cannot leave its tests out.

### Feel gates

`feel` marks a family as melee or ranged and holds it to that role's feel
limits:

```lua
feel = {
  [1] = "melee",                              -- family 1, default limits
  [3] = { role = "ranged", farDeaths = 55 },  -- family 3, one limit changed
}
```

A family the option leaves out has no gate, and a class without the
option has none. Each marked family gets one test that plays the family
picker over 8 seeds `1000 + 7919 * i` (`Feel.GATE_SEEDS`) at `gateLevel`
(default 1), with no tree nodes, ultimate or Keep ranks, and measures
the runs as `tools/feel.lua` does. On content without run threats the
seeds are i = 1 to 8; on content with threats they are the first seeds
of each threat in i order, eight over the threat count rounded down of
each, so that every threat weighs alike in the gate: two of each of the
roster's four (i = 1 to 8 alone draw six caster runs). The gate then
reads eight seeds when the threat count divides eight (1, 2, 4 or 8
threats, or none), fewer otherwise (six with three threats). On content
that draws two or more family pairs, a seed is also passed over once its
pair has its share of those seeds: their number over the pairs rounded
down, one more for the first pairs to reach it while the remainder lasts
(eight of the eleven pairs once each, as on the roster; 1 each over
eight pairs; 2, 2, 2, 1 and 1 over five; 2, 2, 1, 1, 1, 1 over six).
The pairs' counts differ by one at most: up to as many pairs as the gate
reads seeds, every pair gets one; past that, that many pairs get one
each and the others none. The test takes about 2.5 s (8 runs) and states
a cost of 3 s to the shards. It fails on every limit the family misses,
and prints the numbers it read.

The default limits sit in `Feel.GATES` (`tests/feel.lua`); shares are in
percent (of the health the tower side removes, for damage), and an
ordinary enemy carries neither the boss nor the elite flag. Every enemy
alive counts toward the density limits, bosses and elites included:

| Limit | Melee | Ranged | Fails when it is |
| --- | --- | --- | --- |
| `nearDamage` | 60 | | under: share of the damage on ordinary enemies that lands within 28 of the tower |
| `nearDeaths` | 60 | | under: share of ordinary enemies that die within 28 |
| `farDeaths` | | 60 | under: share of ordinary enemies that die beyond 28 |
| `crowdTicks` | 40 | | under: share of ticks with 3 or more enemies within 28 |
| `aliveMean` | 25 | | under: mean enemies alive per tick |
| `aliveMax` | 250 | 250 | over: most enemies alive at once |

A table entry may set any of these limits, whatever its role; an unknown
role, limit or family fails the load. One tower cannot meet both roles:
the melee limits ask enemies to die at the tower, the ranged one asks
them to die away from it.

The gates read these limits only. They do not time how long an enemy
stays out of every ability's reach, hold the 95th percentile of enemies
alive to a band (`tools/feel.lua` prints it), or check that a MELEE
strike lands within 28 (the tool prints the share of MELEE damage that
does).

Eight seeds keep a gate cheap and its verdict fixed, but they sample
little, and a family near a limit can flip with a small content change.
`tools/feel.lua` with a seed count plays seeds i = 1 to that count
(`Feel.seeds`), not the gate's: over 20 or 40 seeds it shows how far a
family sits from its limits. With `gate` in place of the seed count it
plays the gate's own seeds (`Feel.gateSeeds`; on the roster i = 1, 2,
3, 4, 9, 19, 21 and 30), so its numbers are the test's. On the 25
families the options mark, read on the class's own set, `gate` and 40
seeds (which hold the gate's eight) give a family's share of ordinary
deaths within 28 within 1.5 points of each other and its crowd share
within 2.9, and the gate's seeds read a lower `aliveMax` for 22 of them
and the same for 3. `lua-5.1 tools/feel.lua <class> <family> <level> 20
melee` prints that verdict for a family no option marks yet.

A gate plays the class's own set, unless `feelSets = { [family] = key }`
names a test-local copy the class's test file adds to `Content.sets`,
such as a tougher tower: a family whose script runs end before the waves
its limits are about is read on runs that reach them. The class's own
tests pin that copy against its set, and its page states what the copy
changes. `tools/feel.lua` reads such a family's verdict on the copy: its
gate line names the copy and a line of the copy's numbers follows, while
the cell above it is the class's own set; with `melee` or `ranged` as the
fifth argument the verdict is read on the class's own set.

The tests of the measures themselves run on fixtures (`tests/run.lua`):
a board staged hit by hit, whose every count is checked; a whole run
whose measures are pinned; a tower that kills at range, which fails the
melee limits, and one that kills at contact, which holds them.

Filters, as environment variables of `lua-5.1 tests/run.lua`:

| Variable | Selects |
| --- | --- |
| `KK_CLASS=WARRIOR` | that class's tests (a comma list works) and the core tests |
| `KK_CORE=0` | no core tests |
| `KK_ONLY=<text>` | the tests whose name contains the text |
| `KK_SHARD=i/n` | the i-th of n shards of the selected tests, the slow ones shared out by their stated cost |
| `KK_STRICT=1` | checks the whole of `Content` for writes after every test |

A class that does not exist, or filters that match no test, fail the run.

`tools/test.sh` runs the suite in parallel shards; the pre-commit hook
uses it. A commit that stages only files of classes (a class's content
file, its test file, its page) and core test files runs those classes'
tests and the core tests; any other staged file, or `KK_HOOK_FULL=1`,
runs every test. Run both whole suites (`tools/test.sh`, then with
`KK_STRICT=1`) before merging a branch.

`tools/test.sh` starts a shard per core it may run on, at most 8;
`tools/test.sh 2` starts two. `KK_HOOK_SHARDS=2 git commit` gives the hook
that count. To choose the cores as well, `taskset -c 2,3 git commit` runs
one shard on each of those two.

## Balance tools

The tools take a class key and read the class's test options. They run
on the class set's own roster: the boss-alone bosses are its end bosses,
the first boss of its last wave or of each of that wave's alternatives.

- `lua-5.1 tools/balance.lua [pickers] [levels] [seeds] [class] [nodes]
  [ult] [keep] [place] [spend] [first]` plays seeds of runs with scripted
  pickers and prints win rates, waves and the cards picked. The pickers
  are `skip`, `random`, `greedy` and `family1` to `family3`; the class's
  family names (`families` in its options) stand for the same. With
  `place` 1, the auto-placer drops the placeable at the enemy nearest the
  tower whenever it is ready, so a placeable that carries a family
  counts. With `spend` 1, the runs spend their Refresh and Banish uses
  (`keep` gives the ranks, such as `0,0,3,3`): in each wave draft, banish
  a card of another family than the one the run steers to, else refresh
  when no offer is of that family or a Rank card of it or of the kit;
  each line then ends with the uses spent per run. `first` is the first
  seed index (default 1): the runs play seeds `1000 + 7919 * i` for
  `i = first .. first + seeds - 1`. The keep ranks are trimmed to the
  level's Keep cap (4 points a level, nodes in content order), so
  `0,0,3,3` takes `0,0,3,1` at keystone 1.
- `lua-5.1 tools/bossalone.lua [class|all] [seeds] [node] [keystone=N]` measures each family
  alone against each end boss at keystone 5 (or at level N with its affixes, a report with no pinned reference), at the scale of the wave
  that brings it, with no affix on top. The build is the
  family's starter and cards in card order, each only when the draft
  could offer it to the build so far (spells up to the spell slots, one
  card per slot, talents at their pick limit), spells and the base
  attack at rank IV, the family's ultimate fired as soon as the boss
  stands, and the auto-placer on; the class's `support` cards (defence
  and retaliation) stay out. It
  prints each seed's ticks to kill and their median, and the ratio to
  that boss's reference: the median, over every family of the nine
  classes, of the family's median time against that boss, pinned in
  `tests/balance.lua` (`Balance.BOSS_REFERENCE`, one entry per end boss
  of `Content.roster`) so that one class's tuning never moves another's
  reference. A family past 1.5 times its boss's reference is marked
  "past x1.5": the mark is a report, not a failure, and a faster family
  is not marked. The end bosses of one slot hold rows equal but for
  their creature type and that of the adds they call, so every class
  reads the same numbers against them but the Paladin, whose Holy Wrath
  and Exorcism read the Unholy mark that Undead and Demons carry.
  The run's tower has 2,000,000 health so that it never falls, which
  alone would read a plate class's extra health as nothing. So the tool
  also prints each family's **margin**, from a second run per seed with
  the same build against the class's real tower: its own health and
  Armor, so that everything sized from its health works as in play
  (`shieldBp` shields, heals of a share of its maximum, health costs,
  `hpBelow` gates, ward health), with its shields, block and dodge,
  damage taken, heals and leech. The tool keeps that tower standing:
  whenever its health ends a step under 10% of its maximum, it adds
  back half its maximum and counts that as lost (an `hpBelow` gate at
  10% or less then opens only when one step's damage crosses it). The margin is the time the boss would
  need to kill the real tower, at the net health per tick it lost, over
  the time the run took to kill the boss; that is, its maximum health
  over the health the kill cost it, health costs included. The median
  over the seeds is printed. A margin under 1 means the real tower
  falls first, and the line says so; a tower that loses no health reads
  "none lost". A seed whose tower falls from above the floor in one
  tick, or whose boss outlives the run's limit, has no margin, and the
  line then reads "-" alone.
  The build drops the tree, so the rows an ultimate's own node carries
  (a Bladestorm pulse, a Challenging Shout counter-strike) are missing
  from these numbers. With `node`, each family adds a line with two more
  margins and times, from runs that own the node the family's ultimate
  sits on: one with the ultimate fired as above, so that only the node's
  rows differ, and one with it fired once the boss stands at the tower
  rather than as it appears, so that a pulse with a radius reaches it.
  The first margin, the times and the marks stay as they are without
  `node`; the node margins are reported, not gated. The bosses are the
  set's own end bosses (`Balance.endBosses`: the first boss of the last
  wave, or of each of its alternatives, each boss once; on a set with
  family pairs, that first boss under each pair, so every pair's end
  bosses are measured, and each names the pairs it ends), drawn from
  `Balance.bosses`: each enemy of the set's roster with the boss flag
  that a wave brings, in its groups or in any of its alternatives, under
  any family pair (a group's `enemies` included; a wave, alternative or
  group field it does not read stops it, so a boss cannot hide there).
  The node margins' default is the set's one end boss
  (`Balance.endBoss`, which refuses a set with several, so that no
  measure stands for one end boss of many). An end boss stands at the
  last wave's scale, where every pair it ends meets it, even when a wave
  before brings it under another pair. Each class names each of its end
  bosses, with the pairs it ends on a set with pairs and its reference,
  and measures every family against each (on `Content.roster`:
  Ramstein, Captain Greenskin, King Gordok, Lord Kazzak, Aku'mai, Edwin
  VanCleef and Hogger). The report ends with the read: per end boss,
  the median of every family it measured (a family with no median
  counts as the slowest) and how many of them lie past x1.5; with
  `all`, that median is the one `Balance.BOSS_REFERENCE` pins. The
  report is `Balance.bossAloneReport`, which a test also runs on a set
  of its own.
- `lua-5.1 tools/feel.lua [class|all] [pickers] [levels] [seeds] [verify|melee|ranged]`
  plays seeds of runs (default: every class, `greedy` and `family1` to
  `family3`, keystone 1, 20 seeds, seed i being `1000 + 7919 * i`: a
  count n plays i = 1 to n, `Feel.seeds`; `gate` as `seeds` plays the
  feel gates' own, `Feel.gateSeeds`) with
  `tools/balance.lua`'s default loadout and prints, per class, picker and
  level, what the runs feel like (`tests/feel.lua` measures it):
  - the tower side's damage (health its hits, damage over time and
    reflects remove from enemies, after Armor, overkill left out): the
    share that lands on an enemy within 28
    of the tower, over ordinary enemies and over all, beside the
    MELEE-tagged share (direct hits, then with the MELEE damage over
    time: a status with the tag, or one a MELEE ability puts), the share
    of MELEE damage within 28, and the top five sources;
  - where enemies die, by distance from the tower at death (0-16, 16-28,
    28-45, 45-70, beyond 70; upper-inclusive, on 1/16 unit), every enemy
    and ordinary ones, and the share of ordinary enemies dying within 28
    and beyond;
  - enemies alive per tick (mean, median, 95th percentile, max) and the
    share of ticks with 3 or more within 28, sampled at the end of every
    step that moves the tick;
  - the damage the tower takes, health removed and shields' soak, by
    source (melee: an enemy with no range; ranged: one with a range;
    bolt: a finished cast) and by
    enemy kind, and the killing blows of lost runs;
  - damage and deaths that enemies dealt to enemies, when there are any:
    they count in none of the shares above, and a death no hit reports
    is not seen;
  - fuse deaths, per run, when there are any: an enemy that dies with
    its own attack (`fuse`) was killed by no hit, so it counts apart, in
    none of the shares above;
  - enemy casts, when any started: the casts a run, and the shares that
    an Interrupt ability stopped (interrupted), that anything else
    stopped (a stun, a knock, a lockout, a bolt out of reach when it
    resolves) and that finished, the rest being under way when their
    caster died or the run ended, or heals that found nobody hurt in
    reach; then bolts, heals and summons each by
    where the caster stood when the cast began (within 28, 28 to 60,
    beyond 60, the reach of most interrupts);
  - the win rate and the mean wave reached; for a family the class's
    `feel` option marks, its gate's verdict at these seeds, and with
    `melee` or `ranged` as the fifth argument, every family picker's
    verdict against that role's default limits.

  The report of a cell is `Feel.report`, and a kind's name in it
  `Feel.kindName`: its name in `Content.roster.kinds` or, with the
  legacy test set loaded, `Content.legacyKinds`; any other kind by its
  number, marked when it is a boss or an elite.

  The measuring watches the run through `Balance.play`'s `after` hook and
  through wrappers around `Sim.Effect.hurt`, `Sim.Buff.absorb`,
  `Sim.Effect.explode` and `Sim.World.pushEvent` (the casts, read from
  the run's own events) that call the originals, put in place for the
  run and taken off after it.
  It does not change a run: with `verify`, the tool plays each seed plain
  and measured and compares the final world hash, tick and status, and a
  test does the same for one seed of each class's first family and of
  three second families (shields, drains and melee kits among them).

### The balance gate

A class on the roster is meant to be hard for a careless drafter, fair
for one who drafts by what the cards are worth, and won by no build
written in advance. Keystone 1 is the way in (the rules' `keystoneEase`),
so the gate reads it by an easier target (`Balance.EASED_TARGET`); a
level the rules do not ease is read by `Balance.TARGET`. `tools/gate.sh <class> <outdir>` measures that: it
runs the class's whole gate at keystone 1 with nothing bought, and is run
before a content change to a roster class is handed over. Its outputs go
to the outdir, outside the repo. Its runs are too many for the suite,
which keeps two cheap checks of it (always-Skip and random, the gate
under Tests). The family pickers and the greedy one are builds written
in advance: the gate holds them under the value picker (G5, below)
rather than to a share of wins of their own, and they still drive the
coverage tests.

The stand-in for a player who drafts by value is the **value picker**
(`value` in `tests/balance.lua`): it takes the offer its card-value table
rates highest, the first on ties, counts a key the table does not hold
as 0, and never Skips; `valueS1` to `valueS3` take that family's starter
first. The table is learned from logged random runs on a graded outcome
(`Balance.learnValues`): a run's outcome y is the wave it ended on, 21 for
a win, and an offer's key (the card id, `<id>:R` for a Rank card,
`S:<id>` in the starter draft) is worth

```text
(sum of y when picked + 10 m) / (times picked + 10)
  - (sum of y when offered and not picked + 10 m) / (times not picked + 10)
```

m being the mean outcome of the learning runs, so that a key seen a few
times stays near 0. The values are rounded to 4 decimals, the table's
rows sort by the unrounded value, then key, both descending, and a table
read back from its text plays as the one learned. A starter the table never saw counts
a value under 0.001 drawn from the run's own generator. The learning runs
are `random`'s, on seeds no gate row is read on; their count is the
`runs` option (1920 by default).

The rows, each on its report window of 240 seeds unless it says
otherwise (percentages are of wins, thresholds inclusive):

| Row | Reads | Passes when |
| --- | --- | --- |
| G1 careless | `random` | at most 10%; eased level: 35% |
| G2 value picker | `value` | 30-50%, eased level: 60-95%, and at least G1 + 30 (35-45%, eased level: 80-90%, is the placed reading, below) |
| G3 themes | `valueS1` to `valueS3` | each at least 20% (or the class's floor for that starter, below), at least G1 + 15, at most 30 points under the best of the three |
| G4 floor | `skip` | loses every run, at least 90% of its losses on waves 8-14, the median end wave 10-13 |
| G5 scripts and rules | `family1` to `family3`, `greedy`, `breadth`, on the first 120 seeds | each at most G2 - 15 |
| G6 no prescribed build | the value picker's wins, `value` and `valueS1` to `valueS3` pooled | at least 2 wins; distinct non-Rank card sets in at least 95% of them (eased level: 90%, since its more frequent wins repeat more sets); mean pairwise Jaccard of those sets at most 0.60; at least 90% of them hold 2 or more non-Rank cards of one family other than the starter's (neutral and kit cards not counted; on the wins the class names, below) |
| G7 forced starters | `valueS1` to `valueS3` | each at most 50%; eased level: 95% |
| G8 threats (reported) | `random`, `value`, `skip` and `valueS1` to `valueS3`, per run threat | not gated: per threat, value 25-60% (eased level: 60-95%), random at most 10% (35%), the median end wave of skip's losses 8-14, once each threat has 200 runs (below) |
| G9 pairs (reported) | the same, per family pair | not gated: G8's limits per pair, once each pair has 200 runs (below) |

A `value` run that is the very run a `valueS` one played on its seed (the
same starter, so the same draft log) counts once in G6. `breadth` takes a
random starter, then a random one of the offers it does not own yet (not
a Rank card), else any offer. A second table, learned the same way on a
disjoint window of `random` runs, reads `value` again: the class's reading
is decided when the two lie within 12 points. One table's reading moves
by several points with the window it was learned on, and the mean of two
tables halves the variance of that, so its spread falls to about 0.7 of
one table's (1 / sqrt 2): a class is placed when the mean of the two
tables' wins is 35-45%, eased level 80-90% (without a spread table, the first table's
wins). The band, the gap and every other row read the first table.

G7 keeps one opener from carrying the class: a starter that wins more
than half its forced runs is a build the draft leads to, whatever the
rest of the offers are. The eased level is meant to be won by most
drafts, so there G7 only refuses a starter that all but cannot lose.

On a set with run threats (the roster's), the report prints **G8
threats** after G7, reported and outside the gate's verdict: per threat,
its report runs, `random`'s wins, `value`'s wins (both tables' runs when
there are two, as G2's placed reading), and the median end wave of
`skip`'s lost runs, as G4 reads it (a won run does not enter it),
then the spread between the best and the worst value cell. A run's
threat is the simulation's own draw on its seed (`World.threatOf`), so
the job files hold nothing new. G8 is read only once every threat has 200
report runs (`Balance.G8_RUNS`): the default report window of 240 seeds
prints "not read", and n = 1920 gives about 480 runs a threat. It holds
when every value cell is 25-60%, every random cell at most 10% and every
skip median end wave 8-14 (on the eased level 60-95% and 35%): the floor keeps a threat's draw from deciding a
run, and the ceiling leaves a class its better and its worse threats. A
second line, for information, gives
`valueS1` to `valueS3` per threat, the best starter on each, and whether
each starter is the best or within 5 points of it on some threat while
none is the best on every threat.

The value picker reads no threat. At the gate's learning runs, tables
learned per threat hold no card-by-threat difference the learner can tell
from noise, so a threat-aware picker plays as the blind one; G2 stays the
blind reading and G8 carries each threat's share of the wins.

On a set that draws two or more family pairs, **G9 pairs** follows G8,
reported and outside the verdict: the same cells and the same two lines,
per pair (`Balance.pairCells`, `Balance.pairLines`), a run's pair being
the simulation's draw on its seed (`World.pairOf`). It is read once
every pair has 200 report runs (`Balance.G9_RUNS`) and holds by G8's
limits on every pair. The draw spreads the runs unevenly, so 200 runs a
pair takes more than 200 times the pairs: on the seeds i = 260001-263840,
2610 report runs with 11 pairs and 3414 with 15 (at 3000, the smallest of
15 pairs holds 173). To read one pair at full size, or two pairs on the
same seeds, play the set under that pair alone with `pair=` (below).

A class is **placed on the wide windows**:

```text
tools/gate.sh <class> <outdir> report=101001 n=1920 learn=103001 runs=3840 spread=107001
```

and read again on a second report window with the same tables,
`report=161001` and `tables=<the first outdir>` beside the same
options. The default windows give the quick verdicts (a change's first
reading, the gate a class page quotes row by row), not the placement:
over 240 seeds a win rate near 40% carries a standard error of about 3
points (sqrt(0.4 x 0.6 / 240)), G8 gets about 60 runs a threat where it
needs 200, so it prints "not read", and the two tables are learned on
1920 runs each, half of the wide windows' 3840. On the nine roster
classes, the default windows' G2 mean reads from 9.9 points under the
wide reading to 0.4 over it, 3.6 points from it on average and under it
for eight of the nine, while the two wide report windows read the nine
means within 1.6 points of each other. A class page gives its placement
in a paragraph headed **Placement.**: the wide reading's G2, G3 and G8
rows, then the second window's mean and any of its readings that moves
by more than 3 points or sits within 2 points of a bound.

Keystone 1 on the eased level (rules version 45), no tree nodes, nothing
bought, on the default windows. Wins of 240; G2 is the mean of the two
tables, G7 the three forced starters:

| Class | G1 random | G2 value picker | G7 forced starters |
| --- | --- | --- | --- |
| Warrior | 9.6% | 82.1% | 67.1%, 56.2%, 80.4% |
| Paladin | 6.2% | 81.9% | 82.9%, 72.1%, 89.2% |
| Hunter | 7.9% | 82.7% | 67.1%, 62.1%, 84.6% |
| Rogue | 5.0% | 67.5% | 68.8%, 68.3%, 58.3% |
| Priest | 33.3% | 92.1% | 85.8%, 90.8%, 91.7% |
| Shaman | 12.1% | 84.2% | 84.6%, 68.8%, 63.3% |
| Mage | 17.1% | 89.2% | 82.9%, 88.3%, 88.8% |
| Warlock | 22.1% | 81.2% | 74.6%, 83.8%, 81.7% |
| Druid | 8.8% | 72.5% | 74.6%, 69.6%, 86.7% |

A class may state **gate rules**, the `gate` table of its test options
(`Balance.gateRules` checks it, and a rule it refuses fails the class's
load), where a row's default reads a kit wrongly. The class page says
why for each rule. Two rules exist:

- `floors = { [f] = pct }`: G3's floor for `valueS<f>` is `pct`, a whole
  percent, rather than 20%; the starter's other two clauses stay. The
  Shaman states 15% for Searing Totem.
- `crossOn = { f, ... }`: G6's cross-family part is gated on the wins
  opened by those families' starters alone, and the report prints the
  others beside it, not gated. The Druid states Moonkin Form: a form is
  a family, and Cat Form casts nothing.

The report names the rules it applied on a line of its own, and each
row they change says so.

The report then prints, unjudged: the value picker's starters; how often
its wave picks match what its starter family's picker would take from the
same offers, and the share of its wave picks in the starter's family,
another family, neutral cards and kit Rank cards, against `random`'s; the
mean health percent after waves 3, 6 and 9 of `skip`, `random` and `value`
(a run that ended before counts 0); the losses' median end wave; and the
cards in at least 80% of the wins of each `valueS`, of all three (the meta
core) and of `value`. The kit's share of the damage is `tools/feel.lua`'s
reading.

`tools/gate.lua` holds the steps (its header gives every command and file
format):

- `play <class> <picker> <first> <count> <outdir> [table=<file>]
  [shard=i/n] [keystone=k] [nodes=<ids>] [ult=<id>] [keep=<ranks>]
  [top=<level>] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none]` plays
  seeds `1000 + 7919 * i` with a
  `tests/balance.lua` picker (the class's family names stand for
  `family1` to `family3`, as in `tools/balance.lua`) in jobs of 60, each
  writing the runs' lines, their draft logs and its CPU time; with
  `shard=i/n` one process plays every n-th job. A job already complete
  is not played again, so a cut gate resumes, and an outdir stamped
  with other content, another keystone, another loadout or other
  spending, placing, ultimate timing or pair is refused, so runs of two
  contents never mix. `nodes=`,
  `ult=` and `keep=` give a loadout as `tools/balance.lua` takes them:
  the runs take the part the point caps allow (`Balance.loadoutAt`),
  which `play` prints; without them nothing is bought. The Keep's cap
  is 4 points a level of the run's keystone, or of the highest level at
  which the profile has claimed a milestone when that is higher:
  `top=<level>` gives that level (default 0, none claimed), so that a
  run at keystone 1 can hold the whole Keep. The runs leave their
  Refresh and Banish uses unspent unless `spend=1`, which spends them as
  `tools/balance.lua`'s spend option does (`Balance.spendChoice`); the
  Keep's ranks that only add uses buy nothing without it. A value
  picker spends by its table instead of by family: while the best offer
  of a wave draft is under a good offer's value (the value at two thirds
  of the table's wave keys, sorted), it banishes the lowest-valued offer
  that is neither a Rank card nor a kit card, else it refreshes. The runs
  never drop the placeable unless `place=1`, which drops it at the
  nearest enemy whenever it is ready (`Balance.autoPlace`), and they
  fire the ultimate when an end boss stands, on wave 20: with
  `ultfrom=<wave>` they also fire it as soon as an elite stands from
  that wave on. Without the two, a bought placeable does nothing and an
  ultimate nothing before wave 20, so a read of a loadout that owns them
  measures a player who never clicks. With `pair=<p>`, on a set that
  declares family pairs, every run plays pair p whatever its seed draws:
  the process plays the set's copy under that pair alone
  (`Balance.pairContent`: its rules declare no pairs, each group names
  its kind under p, and each wave whose alternatives list pairs keeps
  p's). A seed plays there as it does on the set when it draws p, so a
  new pair compares with the shipped one seed for seed, on any window
  and at its full size. The copy is content of its own, with its own
  hash: the stamp names the pair, its runs need an outdir of their own,
  and a value picker needs tables learned on it. The engine knows no
  forced pair, so a copy's run replays and restores as any run does;
  the cost is that a pair holding a single alternative of some wave has
  no copy (its wave would hold groups, which draw nothing as the wave
  starts), and the copy's wave picks are numbered among that pair's
  alternatives. With `affixes=<file>` the set's keystone affixes are
  replaced by the rows that Lua file returns (a `keystoneSteps` field on
  the returned table replaces the set's steps), or all taken away with
  `affixes=none` (`Balance.affixContent`): for a level without one
  affix, or a grid of sizes, with no edit to the tree. The copy's
  content hash is its own and the stamp holds it, so its runs need an
  outdir of their own. `log` is `play` with `random`.
- `learn <table> <first> <last> <log>...` learns a table from the runs of
  a window, every one of them logged.
- `gate <class> <outdir> <step>` runs the steps of the whole gate
  (`runs`, `learn`, `values`) and `report` prints and saves the rows;
  both take the windows: `report=` (default 23001), `learn=` (21001),
  `runs=` (1920), `n=` (240), `spread=` (30001, or `none`), and a
  loadout and `pair=` as `play` does, which the report's header names.
  The windows must not overlap. `report` reads the class by its gate
  rules; `rules=<file>` reads it by the table that Lua file returns,
  `rules=none` by none. Each set of windows and rules saves its report
  under a file name of its own. `tables=<outdir>` borrows the two tables
  of another gate's outdir in place of learning them: `runs` plays no
  learning or spread run, `learn` only checks that both tables are
  there, and the report names the borrowed outdir and is saved as
  `...-borrowed.txt`. Such a gate is the report's own 2280 runs of the
  6120. Its tables value the cards as the other gate's content did, so
  it reads a change that barely moves the cards' worth, such as a step
  of tower health; a gate that learns its own tables closes a class.
- `rules <class> [rules=<file>|none]` prints the rules a report would
  apply.
- `summary <runs file>...` prints the wins, losses and health of job files,
  for a reading outside the gate.

Every command but `learn` and `summary` stops on an option it does not
take.

`tools/gate.sh <class> <outdir> [options]` runs `runs` and `values` in 4
processes (`KK_GATE_JOBS`) under `nice -n 19`, `learn` between them, then
`report`. A gate on the default windows is 6120 runs (4920 in `runs`:
1920 learning and 1920 spread runs, 240 `random` and 240 `skip` runs,
600 script runs; 1200 in `values`), at 0.2 to 0.7 s of CPU a run on the
roster classes (the value pickers cost the most): 5 to 18 minutes with 4
processes. Tables and runs stay in the outdir, so a
gate on the same content with other windows reuses what they share, and
any table file can be played again with `play ... table=<file>`.
`KK_GATE_LUA` names the interpreter of the gate's processes (default
`KK_LUA`, or `lua-5.1`). The simulation computes on integers and never
depends on a table's iteration order, so LuaJIT plays the same runs about
3.5 times faster: a job's `.runs` and `.log` files are the same bytes under
both interpreters. The test suite runs under `lua-5.1`, the client's
language version.

## Shared content

`Content/Shared.lua` holds what every class set takes from it:

- the ten neutral cards and the buff one of them grants (buff id 6),
  which a class set puts after its own cards and buffs with
  `Shared.join`;
- the shared rules (`Content.shared.rules`): `spawnRadius`, `armorK`,
  `rareDraft`, `pointsPerLevel`, which the Keep reads from whichever
  class runs, and the thresholds every class shares: `lowHpBp` (2000,
  the health share at or below which an enemy carries the LOW mark, for
  every class's executes) and `blockBp` (5000, the share of a blocked
  hit that still lands). Compile checks both are 0 to 10000. No class
  set reads this table itself: `Content/Roster.lua` copies these six
  fields one by one into `Content.roster.rules`, which every class set
  reads, so a field added here reaches a class only once Roster.lua
  copies it;
- the look of the default tower (kind 1);
- `Content.classes`, the nine class keys in the game's order.

A class set never writes these tables: a change to the neutral cards,
the shared buffs or a copied rule changes every class.

Every class set runs on one roster, its `enemies` and `waves` both that
roster's own tables:

- `Content.roster` (`Content/Roster.lua`, kinds 50-133): six families,
  the murlocs, the Scourge, the Defias, the gnolls and kobolds, the
  ogres and the demons, of which a run meets the two of the family pair
  its seed draws, every enemy walking into contact, and 20 waves of
  packs whose alternatives the run's seed draws, with lesser bosses on
  waves 5, 10 and 15 and an end boss on 20 ([enemies.md](enemies.md)). A
  set on it references `Content.roster.enemies` and
  `Content.roster.waves`, and `Content.roster.rules` for its rules: the
  shared rules, except that a Skip heals nothing and a keystone level
  adds 8% up to level 5 and 2.5% above it, and levels 1 and 2 play 90%
  of that ([enemies.md](enemies.md#the-rules)).

A test over every class set checks the pair: both `Content.roster`'s own
tables, never a copy.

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
  1-5 and 7, counters 1-2, wards 101-109, pet 201, kinds 20-30.
- Kind 1 is the default tower, which any class may use; a class that wants
  its own tower look gives its tower a kind from its block.
- Kinds 40-199 belong to enemies: 50-133 are the roster's, drawn as
  tokens: 50-66 the murlocs and the Scourge (50-59 regular enemies,
  60-64 lesser bosses, 65-66 end bosses), 67-83 the Defias, each its
  slot's kind + 17 (67-76, 77-81, 82-83), 84-87, 94, 95, 97 and 100 the
  gnolls and kobolds, each its light slot's kind + 34, 105-110, 113, 115
  and 116 the ogres, each its heavy slot's kind + 51, and 122-127, 130,
  132 and 133 the demons, each its heavy slot's kind + 68; 40-49 are the
  legacy test set's roster, which no class plays and the addon does not
  ship. Kinds 2-19 are the test fixture's.
- Card ids are spell ids and icons are file ids, outside the blocks. A
  card id belongs to one class only, apart from the neutral cards.
- Tree node ids are 1 to 30 in every class: they are bits of a run's
  header, not presentation keys.
- Within that range, kinds 50-133 are `Content.roster`'s
  (`Content.roster.kinds`: FORAGER 50, COASTRUNNER 51, HUNTER 52, ORACLE
  53, RAT 54, SKELETON 55, ZOMBIE 56, HORROR 57, BANSHEE 58, SUMMONER
  59, MURKDEEP 60, MURKEYE 61, RATTLEGORE 62, SAREVESS 63, RAS 64,
  RAMSTEIN 65, AKUMAI 66, THUG 67, NIGHTRUNNER 68, HIGHWAYMAN 69,
  SQUALLSHAPER 70, PIRATE 71, WATCHER 72, ENGINEER 73, SHREDDER 74,
  EVOKER 75, TASKMASTER 76, PADFOOT 77, THREDD 78, FOEREAPER 79,
  MORTWAKE 80, GILNID 81, GREENSKIN 82, VANCLEEF 83, KOBOLD 84,
  OUTRUNNER 85, SCOUT 86, MYSTIC 87, NARG 94, SWIFTBITE 95, BRASHCLAW
  97, HOGGER 100, OGRE 105, ENFORCER 106, FIREGUT 107, OGREBRUTE 108,
  OGRESHAMAN 109, OGRELORD 110, RHAHKZOR 113, HAMHOCK 115, GORDOK 116,
  HOUND 122, LESSERFEL 123, INFERNAL 124, FELGUARD 125, LASHER 126,
  HELLCALLER 127, AZRETHOC 130, BANEHOLLOW 132, KAZZAK 133).

A test over every class set in `Content.classes` checks the blocks, that
no card id, ability id or tower, ward or pet kind appears in two classes,
that no class kind falls in the rosters' range, that a set's enemies and
waves are both one roster's, and that no locale key is set twice.

## Tags and marks

Tags and marks are bits 2^0 to 2^29. A `tags` field is a sum of them
(below 2^30); a filter (a modifier's tag, a trigger's tag or mark,
`consumeTag`, `rankTag`, `cdTag`, a card's `needs`, `vsMark`, a Mark or
No mark stage, a stage's `nomark`) names one.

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
- **Shared marks**, bits 2^18 to 2^29 (`Defs.MARK_HELD` down to
  `Defs.MARK_UNHOLY`), mean the same in every class: the engine reads
  them from an enemy's state (held, stunned, low, casting, walking), its
  flags (boss) and its spec (caster, Undead,
  Demon, Unholy) and the kind of its stun (frozen); see
  [effects.md](effects.md#marks). No status may carry them.

## Slots, groups and families

What a class's cards may use, from [effects.md](effects.md#slot-cards):

- **Slots.** At most four one-card slots (the element codes 1 to 4).
  Each is a ward with `elem`, `life` 0, no taunt and a hidden look; its
  cards are Spell cards naming that ward. A slot that starts filled lists
  its ward in `tower.totems` and owns it through a kit card (`kit = 1`,
  `ward`), whose Rank cards rank the slot. Once replaced, the starting
  card is unowned like any slot card and the draft can offer it again
  (its own `rarity`, Common by default, and `family`); the cards that
  need it or its tags leave the draft while it is out and come back
  with it. A beast or demon slot's ward owns a refilling Summon
  (`refill = 1`) of a pet spec of its own: its pets leave when a card
  replaces it. A talent that adds to a slot ward (`onWard`) joins it at
  the pick when that ward stands, and its rows leave with it; picked
  while another ward holds the slot, it waits for its ward. The talent's own modifiers and
  triggers stay with the talent in every ward: scope them with a `tag`
  only that ward's rows carry, or put them on the ward spec. A card that
  takes a slot cuts its rank to the card's `maxRank`, so the cards of a
  slot meant to be switched back and forth (the Seals) share one
  `maxRank`.
- **Pet slots.** A pet slot's wards set `rankReset = 1` (a new beast
  starts at rank 1, the starting one drafted back too) and `growWaves`
  (3 for the Hunter: rank 2 at wave 4, rank 3 at wave 7, up to the
  card's `maxRank`); their cards then offer no Rank cards. A slot
  without growth (a Warlock's demons) keeps its Rank cards, and each
  one reaches the standing pet at once. Training
  cards carry `bound` = the slot's element: owned for the current
  occupant only, offered again for the next one. A card gated on a
  training card (`needsCard`) carries the same `bound`, which compile
  requires. A training card's abilities go on the slot's pets
  (`onPets`, a tag only that slot's pets carry) or its ward (`onWard`).
  Pets take a `leash`, `stay` (it keeps its target until it dies), a `sel`
  (a Felhunter's caster first), an
  `armorBp` (their share of the tower's base Armor) and the `M_LEASH`,
  `M_MOVE`, `M_PET_HP` and `M_PET_ARMOR` (Armor added: Natural Armor)
  modifiers on their tags; each modifier must reach some pet.
- **What a pet's selector does.** `sel` steers only where the pet walks:
  it reconsiders its target every 20 ticks while that target lives, and
  its abilities pick their own targets within their range of the pet. A
  pet ability meant for one kind of enemy (an interrupt on casters) so
  needs a range that covers them from where the pet fights: a melee
  reach catches few casts, since a cast often ends before the pet has
  retargeted and walked to the caster.
- **Groups.** `tower.groups = { places, ... }` and a card's `group`, for
  places that are neither spell slots nor one-card slots (the Priest's two
  Auras).
- **Families.** `family2` for a card of two families; `needsFamily` for a
  card only one family's builds may draft.

## Resources and the action lane

What the engine reads, from [effects.md](effects.md#costs):

- **Counters.** At most 8, each capped at 1000, or at 1,000,000,000 for
  a `store`. A counter may keep a share of itself at each wave start
  (`waveBp`, Rage at 5000), fade from its first gain (`fade`) and stop
  decaying and spending while a buff is up (`hold`). Triggers gain
  (Counter), spend (Spend) or ready an ability at the cap (Ready).
- **Costs.** An ability's `ctr` and `cost` (with `costMax` or
  `spendAll`, `costStep`, `perPoint`, `perUnit` and `below`) make it a
  spender or a capped builder; `M_COST` modifiers shift the cost, and
  a `spendAll` spender still spends everything. Damage, crit and elite
  modifiers with a `ctr` scale with that counter, and a Chain's
  `jumpCtr` bounces once more per point.
- **The lane.** `tower.gcd` and `lane` (with `busy`, a cast or a
  channel, and `channel` for one its target's death ends) on abilities
  the tower or its slot wards alone hold. Its order is the priority
  passes' order; trigger firings stay outside it.

## Trigger events and effects

What the engine reads, from [effects.md](effects.md#deaths):

- **Deaths.** `ON_DEATH` hears every enemy death; its `status` filter
  names a status the dead enemy carried. From where it fell: a Spread
  (`EFF_SPREAD`, Contagion, Corruption jumps; never onto a boss), an
  Area centred on its target through an Extra, a Cleave; an Extra of a
  Summon or a Buff (a Doomguard); counters, buffs, heals, cuts and
  resets as on any event. At the trigger depth limit only the death
  triggers that fire no ability still run (a shard on every death).
- **Cooldowns.** `EFF_CUT` takes ticks off one ability's row (with a
  counter that caps the cuts) or every row with a tag (wards' and pets'
  included); `EFF_RESET` with no ability resets the causing row or the
  row with a tag, the tower's or an element ward's (a slot ward's
  included, not a pet's), that has the most cooldown left or the longest
  base cooldown.
- **Effects at the target.** `EFF_HEAL` (a share of the tower's
  maximum), `EFF_CLEAVE` (the ability again beside the target, free:
  no cost, no buff charge), `EFF_STATUS` (a status at the causing row's
  rank, or with `b` at that ability's row's rank: a poison proc ranked
  by the poison's own card), `EFF_LATER_AT` (an
  ability at the target after a delay), `EFF_REFLECT` (a share of a hit
  taken, blocked, dodged or landed on an ally, back at the attacker).
- **Chances.** `M_CHANCE` modifiers raise or lower the chance of the
  triggers whose chance tag is theirs: a trigger's `chanceTag`, else its
  `tag` filter. Give each proc family a class-local tag and put it in
  `chanceTag` on its triggers, apart from what they listen to: the
  poison procs listen to `tag` MELEE with `chanceTag` POISON, so Venom
  (`M_CHANCE` POISON) lifts them alone, and a death trigger can take
  one. A chance modifier that reaches no trigger is refused.
- **The queue.** 2048 entries at a time; the tough runs and the
  500-entity crowd tests fail on a dropped one, so a field pulse should carry its effect in its own
  fields (`status`, `slowBp`) rather than in one trigger per hit.

## Statuses and damage modifiers

What the engine reads, from [effects.md](effects.md#statuses) and
[effects.md](effects.md#damage-pipeline). Every field is opt-in: content
that leaves them out pays nothing for them.

- **Stacks.** A status's `stackCap` and an ability's `stacks` (Sunder
  Armor, Deadly Poison); a stacking DoT ticks once per stack. A status's
  `growStacks` builds it up by itself after each tick, keeping its end
  (Bane of Agony); never put a status again from its own tick. An
  ability's `consume` removes a status after its hit counted the stacks
  (Envenom).
- **Pools.** A `pool` status filled by `EFF_POOL` from a hit or a crit:
  `c` 1 adds (Ignite), 0 keeps the larger (Deep Wounds). The ticks share
  what is left and go through Armor.
- **Against marks.** A damage or crit chance modifier's `mark` (local
  or shared: LOW, HELD, STUNNED, UNHOLY), with `each` per status entry
  carrying a local one (Fire Power: per Fire effect) or, with
  `perStack = 1`, per stack of those entries (Winter's Chill); at most 8
  per class, none on a keep buff, none on a tick. An ability's
  `critMark` is a sure crit against its mark. The Marks score ranks by
  entries, then stacks (the most DoTs, then the most-dosed).
- **On the hit.** An ability's `pierceBp`, `critBp` and `eliteBp`;
  `M_ARMOR_PEN` (18) and `M_CAP` (20), which can raise a `cap` of 0 on
  an Area or a splash; a `cap` of 0 compiles only with a cap modifier in
  the content (a card's counts) that matches the ability.
- **Debuffs.** A status's `takenBp` (with `takenSchool`, `takenTag`,
  `takenDot`), `armorDown`, `weakenBp` and `castSlowBp`; `unique` for a
  mark on one enemy (Hunter's Mark, from a Strike without a splash),
  `keep` for a status that newer ones never evict (Doom); `tags` its
  ticks carry for tick triggers and modifiers. A status with charges
  takes no `takenBp` or `armorDown`: only a hit's `vsMark` spends a
  charge, so a "next N hits" bonus is a charged mark that the consumers'
  `vsMark` and `vsBp` read.
- **Finishers.** `statusPerPoint`, `durationPerPoint` and
  `controlPerPoint` scale the status and the control by the points spent
  above the cost (Rupture, Kidney Shot).
- **Delayed actions.** 64 at a time; like the queue, the tough runs and
  the crowd tests fail on a dropped one.

## Tower defence

What the engine reads, from [effects.md](effects.md#tower-defence).
Every field is opt-in: content that leaves them out pays nothing for
them.

- **Shields.** A keep buff's `shield`, `shieldBp` (a share of the
  tower's base health), `shieldPower` (bp of U) with `shieldRank` (the
  ability whose rank scales it), `shieldFill` and `store`; for a shield
  without `shieldPower`, the applying Buff act's power at its rank adds
  to the cap instead. `M_SHIELD` modifiers on the buff's tags scale it.
  A shield that a trigger applies or tops up needs a cap of its own
  (`shieldBp` or `shieldPower`): a kit shield that an ultimate's cast
  also gives (Ultimate Penitence) takes `shieldPower`, ranked by its
  Buff act, and the cast's `ON_CAST` Buff trigger applies it full.
  `ON_BREAK` triggers (with `buff` naming the shield) run while it
  stands, then its `endAbility` fires; hit-taken and block triggers
  with that `buff` still hear the hit that broke it (a reflect while
  shielded). `EFF_SHIELD` tops one up from a trigger (Seal of Fury's
  strikes). An ability's `addCounter` deals a store's points as flat
  damage, which nothing scales, and empties it (Divine Aegis's burst on
  the break). A lockout buff applied by an `ON_CAST` Buff trigger and
  read by the ability's `noBuff2` gate keeps the shield from being
  recast at once (Weakened Soul).
- **Block and dodge.** `M_BLOCK` and `M_DODGE` modifiers, `ON_BLOCK`
  and `ON_DODGE` triggers (`EFF_REFLECT` included), a buff's `spendOn`
  with charges (a block that spends a charge of Shield Block).
- **Damage taken.** `M_TAKEN` modifiers (Defensive Stance, Shield
  Wall); never under 10%.
- **From range.** A hit-taken trigger's `ranged` 1 also hears ranged
  attacks and bolts.
- **Health costs and leech.** An ability's `hpCostBp` (`hpCostOf`,
  `hpCostKill`, `hpFloorBp`); `leechBp` on abilities and statuses,
  `M_LEECH` modifiers.
- **Stacking buffs.** A buff's `stackCap` (2 to 10); its modifiers
  count once per stack.

## Control

What the engine reads, from [effects.md](effects.md#control). Every
field is opt-in: content that leaves them out pays nothing for them, and
saves no column for them.

- **Lockouts.** `lockTicks` on any act that hits locks its target out of
  casting, casting or not (Challenging Shout's silence, Garrote); an
  Interrupt keeps locking out only the cast it stops (Shield Bash), so a proc's
  silence aimed at its hit target is a Strike, not an Interrupt. An
  ultimate's leaves a boss alone.
- **Attack slows.** `atkSlowBp` with `atkSlowTicks` (Thunder Clap);
  10000 disarms (Distract), halved on a boss.
- **Knock.** `knock` pushes an enemy back along its ray (Typhoon). A
  boss never moves.
- **Stun kinds.** `breakable = 1` on a stun that any damage ends
  (Scatter Shot, Gouge, Sap), from the next firing on: the stun's own
  firing, its on-hit procs included, never breaks it. `freeze = 1` on a
  freeze, which holds an elite half as long, only slows a boss, and
  gives the FROZEN mark. A `hold` stage never passes a boss: a freeze
  meant to slow a boss or cancel its cast (or to fire a trigger on a
  boss) aims with a stage without `hold`. A
  keep buff's `marks` with its `consumeTag` lend its spenders a mark
  ("treat as frozen": Fingers of Frost).
- **Duration.** `M_DURATION` modifiers stretch slows, roots, stuns and
  attack slows by tag and school, as they stretch statuses (Brutal
  Impact, Clever Traps).
- **An inner bound from another ring.** An Area's `minRangeOf` names an
  ability whose radius, after its radius modifiers, is the Area's
  `minRange` (Holy Reach outside Holy Nova's ring).

## Capacity

- A world has 128 ability rows. The tower's kit, its placeable, one
  ultimate and every card's own abilities (tree nodes included) take at
  most 64; wards and pets share the rest, and never take a row the tower
  may still need. A talent's `onPets` abilities sit on the pets, not in
  the tower's 64.
- A Drop keeps at most `wardCap` (8) wards of its spec; an Area on the
  allies takes at most 16 centres.
- Tags and marks, ids and kinds have the ranges above; the other limits
  (triggers, modifiers, counters, buffs, cards) are in
  [effects.md](effects.md#content-checks).
