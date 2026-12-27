# Keystone Keep — enemies

`Content/Roster.lua` registers `Content.roster`: the enemies of six
families, the murlocs, the Scourge, the Defias Brotherhood, the gnolls
and kobolds, the ogres and the demons of the Burning Legion, and 20
waves whose alternatives a run's seed draws.
A run meets two of the families, the family pair its seed draws
(Families, slots and pairs, below). Every class set runs on it, its
`enemies` and `waves` both the roster's own tables (see
[classes.md](classes.md#shared-content)). Field meanings are in
[effects.md](effects.md#enemies-enemies): enemy casts, approach casts,
packs, alternatives, death spawns and fuses.

Units as everywhere: distances in arena units (the spawn ring at 100,
the tower's radius 8), speeds in 1/256 unit per tick, times in ticks (20
per second), scales in bp.

## The contact rule

- Every enemy of the roster has `range = 0`: it walks its ray to the
  tower and stops in contact with it (its stop distance is the tower's
  radius plus its own). None holds a stand-off range.
- Ranged damage comes only from casts. A Bolt or Heal caster casts on
  its way in once it stands within its `castFrom` (58, or 50 for the
  banshee, the evoker, the Mo'grosh shaman and the Mannoroc lasher) and
  its cast cooldown is over, then walks on; at contact it casts on its
  cooldown and attacks in between. A summoner casts wherever it stands,
  from its spawn on.
- Every approach cast starts within 58 of the tower. On every ray the
  rounded position of a caster stopped at 58 measures inside 60, so a
  range-60 interrupt reaches each approach cast; a melee-range
  interrupt reaches the casts made at contact.
- An enemy swings on the tick it reaches the tower, and every hit costs
  at least 1 health after Armor. Damage taken grows with the number of
  bodies that arrive, so swarm bodies deal little per hit on long
  cooldowns (2 every 6 to 8 s).

## The rules

The roster's rules (`Content.roster.rules`) are the shared rules field
by field, except that a Skip heals nothing (`skipHealBp = 0`; the shared
rules heal 3%) and that a keystone level adds 8% enemy health, damage
and cast power up to level 5 (`keystoneBp = 800`; the shared rules keep
the default 10%) and 2.5% a level above it (`keystoneHighFrom = 5`,
`keystoneHighBp = 250`; the shared rules have no such step), except that
levels 6 to 9 take no step of their own (`keystoneSteps = { [6] = 0, [7] = 0,
[8] = 0, [9] = 0 }`): their pressure is their affixes (`affixes`). Levels 1
and 2 are the way in and play 90% of the ladder's scale (`keystoneEase =
{ [1] = 9000, [2] = 9000 }`): enemy health, damage and cast power are 90% at
level 1 and 97.2% at level 2, level 3 and up unchanged at 116.64% and more,
so the step from level 2 to 3 is 20%. Endless after a win plays its run's
level, so it is eased with levels 1 and 2. Fortified gives
every regular enemy, adds included, 3% more health, melee damage and cast
power from level 6 up; Tyrannical, from level 8, gives elites and bosses
6% more of each, and Raging (Wild Rage), from level 9, makes a regular or
elite enemy at or under the low mark hit and bolt 40% harder.
Every body
that reaches the tower costs health whatever the build, so a free heal
on each Skip would carry a tower that never drafts further: with the
shared rules' 3% (`skipHealBp = 300` in the roster's rules), the runs
that skip every draft (`tools/balance.lua skip 1 100 <class>`) end at
the median over seeds i = 1-100 on wave 13 (Warrior), 12 (Paladin), 14
(Rogue, 25 of its 100 runs reaching wave 15), 11 (Shaman), 13 (Druid),
12 (Hunter), 11 (Priest), 10 (Mage) and 11 (Warlock), against 12, 11,
11, 11, 11, 12, 11, 10 and 11 with no heal.
Every class set reads these rules. A Skip on this roster gives no reward,
where the design brief's gives a small one; the draft's Skip button
reads plain "Skip", with no heal.

## Roles

| Role | Enemies | What it asks of the tower |
| --- | --- | --- |
| Swarmer | Murloc Forager, Plagued Rat, Risen Skeleton (armoured); Defias Thug, Defias Pirate, Harvest Watcher (armoured); Kobold Miner; Mo'grosh Ogre, Mo'grosh Enforcer (armoured); Legion Hound, Lesser Felguard (armoured) | Area damage: packs of 8 to 16 bodies of 15 to 30 effective health |
| Runner | Murloc Coastrunner, Defias Night Runner, Riverpaw Outrunner | A reaction: it reaches the ring first, at twice a forager's speed |
| Shooter | Murloc Hunter, Defias Highwayman, Riverpaw Scout | A short bolt (a spear, a knife, an arrow) from 58, then melee |
| Healer | Murloc Oracle, Defias Squallshaper, Riverpaw Mystic | Kill order or an interrupt: it heals the most hurt within 30 |
| Caster | Wailing Banshee, Defias Evoker, Mo'grosh Shaman, Mannoroc Lasher | An interrupt: a 1.5 s bolt from 50 |
| Sapper | Bloated Zombie, Goblin Engineer, Firegut Ogre, Searing Infernal | Reach: it dies with its first hit (`fuse`), a heavy one |
| Bruiser, splitter | Stitched Horror, Goblin Shredder, Mo'grosh Brute, Felguard | Armor cuts, then area damage: it dies into four swarmers of its half (rats, pirates, ogres, hounds) |
| Summoner | Skeletal Summoner, Defias Taskmaster, Mosh'Ogg Lord, Xavian Hellcaller | Kill order: it calls three armoured swarmers (skeletons, watchers, enforcers, lesser felguards) every 10 s |
| Lesser boss | five elites a pair | A wave of its own on waves 5, 10 and 15 |
| End boss | two a pair: Ramstein the Gorger, Aku'mai, Captain Greenskin, Edwin VanCleef, Hogger, King Gordok, Lord Kazzak | The last wave: the run is won when it dies |

## Families, slots and pairs

The roster's kinds fill seventeen slots, each a role in one of two
halves. The light half is fast, fragile and many: a swarm, a runner, a
shooter, a healer, three lesser bosses and an end boss. The heavy half
is slow and armoured, with death mechanics: a swarm, an armoured swarm,
a sapper, a brute that splits, a caster, a summoner, two lesser bosses
and an end boss. A summon or a death spawn stays in its half.

- The murlocs fill the light half: runners, spear throws and a healer.
- The Scourge fills the heavy half: a split, a sapper, a summoner and a
  real caster.
- The Defias Brotherhood fills both: its thieves and their leaders the
  light half, the Deadmines crew the heavy half, with its goblin
  engineering and Westfall's harvest golems.
- The gnolls and kobolds fill the light half only: the Riverpaw gnolls
  of Elwynn Forest and Westfall, and the kobolds of the Elwynn mines.
- The ogres fill the heavy half only: Loch Modan's Mo'grosh clan, a
  Firegut of the Burning Steppes, a Mosh'Ogg lord of Stranglethorn Vale,
  and the ogre bosses of the Deadmines, the Stockade and Dire Maul.
- The demons of the Burning Legion fill the heavy half only:
  Ashenvale's felhounds, felguards, infernals, Mannoroc lashers and
  Xavian satyrs, with Lord Azrethoc of Desolace, Felwood's Lord
  Banehollow and Lord Kazzak of the Blasted Lands.

A run meets one light half and one heavy half of two families, its
family pair:

| Pair | Light half | Heavy half | Starter draft's title |
| --- | --- | --- | --- |
| 1 | the murlocs | the Scourge | Murlocs and the Scourge |
| 2 | the Defias | the Scourge | Defias and the Scourge |
| 3 | the murlocs | the Defias | Murlocs and the Defias |
| 4 | the gnolls and kobolds | the Scourge | Gnolls and the Scourge |
| 5 | the gnolls and kobolds | the Defias | Gnolls and the Defias |
| 6 | the murlocs | the ogres | Murlocs and ogres |
| 7 | the Defias | the ogres | Defias and ogres |
| 8 | the gnolls and kobolds | the ogres | Gnolls and ogres |
| 9 | the murlocs | the demons | Murlocs and the Legion |
| 10 | the Defias | the demons | Defias and the Legion |
| 11 | the gnolls and kobolds | the demons | Gnolls and the Legion |

| Slot | Half | Role | Murlocs or Scourge | Defias | Gnolls and kobolds | Ogres | Demons |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SW1 | light | swarm; L5S's call | Murloc Forager 50 | Defias Thug 67 | Kobold Miner 84 | | |
| RUN | light | runner; L5X's death spawn | Murloc Coastrunner 51 | Defias Night Runner 68 | Riverpaw Outrunner 85 | | |
| SHO | light | shooter | Murloc Hunter 52 | Defias Highwayman 69 | Riverpaw Scout 86 | | |
| HEA | light | healer | Murloc Oracle 53 | Defias Squallshaper 70 | Riverpaw Mystic 87 | | |
| SW2 | heavy | swarm; BRU's split, H20's call | Plagued Rat 54 | Defias Pirate 71 | | Mo'grosh Ogre 105 | Legion Hound 122 |
| ARM | heavy | armoured swarm; SUM's call, H5's split | Risen Skeleton 55 | Harvest Watcher 72 | | Mo'grosh Enforcer 106 | Lesser Felguard 123 |
| SAP | heavy | sapper | Bloated Zombie 56 | Goblin Engineer 73 | | Firegut Ogre 107 | Searing Infernal 124 |
| BRU | heavy | brute, splitter | Stitched Horror 57 | Goblin Shredder 74 | | Mo'grosh Brute 108 | Felguard 125 |
| CAS | heavy | caster | Wailing Banshee 58 | Defias Evoker 75 | | Mo'grosh Shaman 109 | Mannoroc Lasher 126 |
| SUM | heavy | summoner | Skeletal Summoner 59 | Defias Taskmaster 76 | | Mosh'Ogg Lord 110 | Xavian Hellcaller 127 |
| L5S | light | lesser boss, waves 5 and 15 | Murkdeep 60 | Garrick Padfoot 77 | Narg the Taskmaster 94 | | |
| L5X | light | lesser boss, wave 5 | Old Murk-Eye 61 | Bazil Thredd 78 | Gruff Swiftbite 95 | | |
| H5 | heavy | lesser boss, waves 5 and 15 | Rattlegore 62 | Foe Reaper 4000 79 | | Rhahk'Zor 113 | Lord Azrethoc 130 |
| L15 | light | lesser boss, wave 15 | Lady Sarevess 63 | Klaven Mortwake 80 | Sergeant Brashclaw 97 | | |
| H10 | heavy | lesser boss, wave 10 | Ras Frostwhisper 64 | Gilnid 81 | | Hamhock 115 | Lord Banehollow 132 |
| H20 | heavy | end boss | Ramstein the Gorger 65 | Captain Greenskin 82 | | King Gordok 116 | Lord Kazzak 133 |
| L20 | light | end boss | Aku'mai 66 | Edwin VanCleef 83 | Hogger 100 | | |

Every kind of a slot holds that slot's numbers: each Defias kind is the
murloc or Scourge kind of its slot + 17, each gnoll or kobold kind the
murloc kind of its slot + 34 (the heavy slots' kinds of that block, 88
to 93, 96, 98 and 99, are free), each ogre kind the Scourge kind of its
slot + 51 (the light slots' kinds of that block, 101 to 104, 111, 112,
114 and 117, are free), each demon kind the Scourge kind of its slot +
68 (118 to 121, 128, 129, 131 and 134 free), and its row is that kind's
field for field (health, Armor, radius, speed, melee, cast, flags,
fuse), with its own creature type and the adds of its own family. So
every pair plays the same counts, health, damage and timings: a seed
draws the same waves and picks whatever its pair, and its run differs
only where a card reads a creature type (the Paladin's, which read the
Undead and the Demons). `Content/Roster.lua` checks this as it loads and
raises an error on a slot whose kinds differ in any field but their
kind, creature type and adds, or in effective health, or whose adds are
not the same pair's kinds of the add's slot.

Walk is the time from the spawn ring to contact, casts aside. Health and
damage are before the wave and keystone scales.

### Murlocs (Humanoid)

Melee is damage every so many ticks; a cast is its cast time, then its
cooldown.

| Kind | Key | Health, Armor | Speed (walk) | Melee | Cast |
| --- | --- | --- | --- | --- | --- |
| 50 | FORAGER | 20, 0 | 160 (7.2 s) | 2 every 160 | |
| 51 | COASTRUNNER | 25, 0 | 320 (3.6 s) | 2 every 120 | |
| 52 | HUNTER | 35, 0 | 160 (7.2 s) | 4 every 160 | Bolt 5 from 58: 0.5 s, then 5 s |
| 53 | ORACLE | 50, 0 | 140 (8.2 s) | 4 every 160 | Heal 36 within 30, from 58: 1.5 s, then 5 s |

### The Scourge (Undead; the rat a Beast)

| Kind | Key | Health, Armor | Speed (walk) | Melee | Cast or death |
| --- | --- | --- | --- | --- | --- |
| 54 | RAT | 15, 0 | 176 (6.5 s) | 2 every 160 | |
| 55 | SKELETON | 24, 25 | 128 (9.0 s) | 3 every 160 | |
| 56 | ZOMBIE | 60, 0 | 96 (11.9 s) | 40, once | `fuse`: dies with its first attack |
| 57 | HORROR | 160, 60 | 72 (15.6 s) | 12 every 80 | Dies into 4 rats |
| 58 | BANSHEE | 70, 0 | 112 (10.2 s) | 4 every 160 | Bolt 10 from 50: 1.5 s, then 7 s |
| 59 | SUMMONER | 90, 20 | 100 (11.4 s) | 4 every 160 | Summons 3 skeletons: 2 s, then 8 s |

### The Defias Brotherhood (Humanoid; the harvest golems and the shredder Mechanical)

Each holds its slot's row: a regular's in the tables above, a boss's
under Bosses below. Display is the portrait's CreatureDisplayInfo id
(`Content/RosterLooks.lua`); each kind takes its slot's ring, size,
portrait side (px) and frame.

| Kind | Key | Name | Slot | Display |
| --- | --- | --- | --- | --- |
| 67 | THUG | Defias Thug | SW1 | 184 |
| 68 | NIGHTRUNNER | Defias Night Runner | RUN | 231 |
| 69 | HIGHWAYMAN | Defias Highwayman | SHO | 149 |
| 70 | SQUALLSHAPER | Defias Squallshaper | HEA | 129 |
| 71 | PIRATE | Defias Pirate | SW2 | 128 |
| 72 | WATCHER | Harvest Watcher | ARM | 71 |
| 73 | ENGINEER | Goblin Engineer | SAP | 1140 |
| 74 | SHREDDER | Goblin Shredder | BRU | 1269 |
| 75 | EVOKER | Defias Evoker | CAS | 277 |
| 76 | TASKMASTER | Defias Taskmaster | SUM | 184 |
| 77 | PADFOOT | Garrick Padfoot | L5S | 508 |
| 78 | THREDD | Bazil Thredd | L5X | 576 |
| 79 | FOEREAPER | Foe Reaper 4000 | H5 | 548 |
| 80 | MORTWAKE | Klaven Mortwake | L15 | 208 |
| 81 | GILNID | Gilnid | H10 | 1302 |
| 82 | GREENSKIN | Captain Greenskin | H20 | 1302 |
| 83 | VANCLEEF | Edwin VanCleef | L20 | 210 |

The names are 1.x creatures and characters of Elwynn Forest, Westfall,
Duskwood, the Stockade and the Deadmines, but for the Goblin Shredder.
Their kits are their slots': the Squallshaper heals, the Engineer
bursts, the Taskmaster calls golems and VanCleef throws daggers because
their slots do. Klaven Mortwake is the Defias of the tower in Westfall's
Dust Plains. The two halves never meet in a run, so the Thug and the
Taskmaster share a display. The Goblin Engineer, Gilnid and Captain
Greenskin share one goblin face, told apart by ring and frame (a
sapper's ring, an elite's and an end boss's frame), and the Shredder's
pilot wears it too.

### The gnolls and kobolds (Humanoid, light half only)

Each holds its slot's murloc row, the regulars' in the Murlocs table
above, the bosses' under Bosses below; display and look as for the
Defias.

| Kind | Key | Name | Slot | Display |
| --- | --- | --- | --- | --- |
| 84 | KOBOLD | Kobold Miner | SW1 | 373 |
| 85 | OUTRUNNER | Riverpaw Outrunner | RUN | 512 |
| 86 | SCOUT | Riverpaw Scout | SHO | 374 |
| 87 | MYSTIC | Riverpaw Mystic | HEA | 502 |
| 94 | NARG | Narg the Taskmaster | L5S | 774 |
| 95 | SWIFTBITE | Gruff Swiftbite | L5X | 493 |
| 97 | BRASHCLAW | Sergeant Brashclaw | L15 | 609 |
| 100 | HOGGER | Hogger | L20 | 384 |

The names are 1.x creatures of Elwynn Forest and Westfall: the Riverpaw
gnolls of Hogger's camp and the Westfall farms, and the kobolds of the
Fargodeep and Jasperlode mines. Hogger is an elite in 1.x; Narg the
Taskmaster, Gruff Swiftbite and Sergeant Brashclaw are rares. Their kits
are their slots': the Mystic heals, Narg calls his miners, and Gruff
Swiftbite, Sergeant Brashclaw and Hogger throw from 58 because their
slots do. Gruff Swiftbite and Sergeant Brashclaw wear another clan's
skin than their own, so that no two of the half's regulars and lesser
bosses share a face. Hogger and the Riverpaw Outrunner share one face,
told apart by size and frame (an end boss's).

### The ogres (Humanoid, heavy half only)

Each holds its slot's Scourge row, the regulars' in the Scourge table
above, the bosses' under Bosses below; display and look as for the
Defias.

| Kind | Key | Name | Slot | Display |
| --- | --- | --- | --- | --- |
| 105 | OGRE | Mo'grosh Ogre | SW2 | 1122 |
| 106 | ENFORCER | Mo'grosh Enforcer | ARM | 10706 |
| 107 | FIREGUT | Firegut Ogre | SAP | 11549 |
| 108 | OGREBRUTE | Mo'grosh Brute | BRU | 10710 |
| 109 | OGRESHAMAN | Mo'grosh Shaman | CAS | 1045 |
| 110 | OGRELORD | Mosh'Ogg Lord | SUM | 11569 |
| 113 | RHAHKZOR | Rhahk'Zor | H5 | 14403 |
| 115 | HAMHOCK | Hamhock | H10 | 3250 |
| 116 | GORDOK | King Gordok | H20 | 11583 |

The names are 1.x creatures and characters: the Mo'grosh clan of Loch
Modan (its ogres, enforcers, brutes and shamans), a Firegut ogre of the
Burning Steppes, a Mosh'Ogg lord of Stranglethorn Vale, Rhahk'Zor, the
Deadmines' foreman, Hamhock of the Stockade and King Gordok of Dire
Maul. Most are elites in 1.x, the Firegut ogre a normal creature. Their
kits are their slots': the Shaman's bolt starts at 50, the Firegut
bursts at contact with its torch, the Mosh'Ogg lord calls enforcers,
Rhahk'Zor dies into them, Hamhock bolts from 58 and King Gordok calls
his ogres because their slots do. The six regulars wear the six skins
of one ogre body, so the Enforcer and the Brute wear blue and black
rather than their own beige. Rhahk'Zor and the Mo'grosh Ogre share the
beige face, told apart by size and frame (an elite's). Hamhock is a
two-headed ogre mage, King Gordok an armoured warlord.

### The demons (Demon, heavy half only)

Each holds its slot's Scourge row, the regulars' in the Scourge table
above, the bosses' under Bosses below; display and look as for the
Defias.

| Kind | Key | Name | Slot | Display |
| --- | --- | --- | --- | --- |
| 122 | HOUND | Legion Hound | SW2 | 7949 |
| 123 | LESSERFEL | Lesser Felguard | ARM | 5049 |
| 124 | INFERNAL | Searing Infernal | SAP | 10905 |
| 125 | FELGUARD | Felguard | BRU | 5048 |
| 126 | LASHER | Mannoroc Lasher | CAS | 2834 |
| 127 | HELLCALLER | Xavian Hellcaller | SUM | 11345 |
| 130 | AZRETHOC | Lord Azrethoc | H5 | 4426 |
| 132 | BANEHOLLOW | Lord Banehollow | H10 | 8611 |
| 133 | KAZZAK | Lord Kazzak | H20 | 12449 |

The names are 1.x creatures and characters of the Burning Legion:
Ashenvale's Legion hounds (felhounds), lesser felguards, searing
infernals, felguards and Mannoroc lashers (succubi), a hellcaller of
Ashenvale's Xavian satyrs, Lord Azrethoc of the Mannoroc Coven in
Desolace (a doomguard), Lord Banehollow of Felwood (a dreadlord) and
Lord Kazzak of the Blasted Lands. The regulars are normal creatures in
1.x, Lord Azrethoc and Lord Banehollow elites and Lord Kazzak a world
boss; every one is a Demon, the satyr too. Their kits are their slots':
the lasher's bolt starts at 50, the infernal bursts at contact, the
hellcaller calls lesser felguards, the felguard dies into hounds and
Lord Azrethoc into lesser felguards, Lord Banehollow bolts from 58 and
Lord Kazzak calls hounds because their slots do. Each wears its own 1.x
display; the two felguards are one body told apart by skin, yellow for
the lesser felguard and blue for the felguard.

Undead carry the Undead and Unholy marks, Demons the Demon and Unholy
marks; Beasts, Humanoids and Mechanicals carry no mark. So the Unholy
mark that the Paladin's Holy Wrath and Exorcism read stands in a run's
heavy half only: on every Scourge kind but the rat (pairs 1, 2 and 4)
and on every demon kind (pairs 9, 10 and 11). A run whose heavy half is
the Defias or the ogres (pairs 3 and 5 to 8) holds no enemy that
carries it. Every caster carries the Caster mark.

## Bosses

The lesser bosses, five a pair, carry the elite flag: stuns, roots and
knocks work on them, and a freeze lasts half as long. The end bosses,
two a pair, carry the boss flag and the boss rules of
[design.md](design.md): never stunned, frozen, rooted or knocked back,
though each of these still cancels a cast unless it comes from an
ultimate; a taunt holds one 3 s at most; slows are halved; screen-wide
damage deals 25%.

| Kind | Key | Tier, waves | Health, Armor | Speed (walk) | Melee | Mechanic |
| --- | --- | --- | --- | --- | --- | --- |
| 60 | MURKDEEP (Murkdeep) | elite, 5 and 15 | 520, 30 | 120 (9.4 s) | 12 every 30 | Summons 6 foragers at its spawn: 1.5 s, then 10 s |
| 61 | MURKEYE (Old Murk-Eye) | elite, 5 | 450, 30 | 140 (8.0 s) | 10 every 30 | Bolt 36 from 58: 1 s, then 4 s; dies into 5 coastrunners |
| 62 | RATTLEGORE (Rattlegore) | elite, 5 and 15 | 300, 100 | 70 (15.9 s) | 20 every 40 | Armor 100; dies into 6 skeletons |
| 63 | SAREVESS (Lady Sarevess) | elite, 15 | 1000, 30 | 100 (11.3 s) | 8 every 30 | Bolt 36 from 58: 1.5 s, then 5 s |
| 64 | RAS (Ras Frostwhisper) | elite, 10 | 2750, 50 | 80 (13.9 s) | 48 every 40 | Bolt 58 from 58: 2 s, then 10 s; the interrupt check and the draft check |
| 65 | RAMSTEIN (Ramstein the Gorger) | boss, 20 | 4800, 70 | 56 (19.7 s) | 12 every 40 | Summons 8 rats at his spawn: 2 s, then 12 s |
| 66 | AKUMAI (Aku'mai) | boss, 20 (Beast) | 6000, 35 | 64 (17.2 s) | 10 every 40 | Bolt 36 from 58: 1.5 s, then 7 s |

The Defias, the gnoll and kobold, the ogre and the demon bosses hold
their slot's row, with the adds of their own family:

| Kind | Key | Slot, waves | As | Mechanic |
| --- | --- | --- | --- | --- |
| 77 | PADFOOT (Garrick Padfoot) | L5S, 5 and 15 | Murkdeep | Summons 6 thugs at his spawn |
| 78 | THREDD (Bazil Thredd) | L5X, 5 | Old Murk-Eye | Bolt 36 from 58; dies into 5 night runners |
| 79 | FOEREAPER (Foe Reaper 4000) | H5, 5 and 15 | Rattlegore | Armor 100; dies into 6 harvest watchers |
| 80 | MORTWAKE (Klaven Mortwake) | L15, 15 | Lady Sarevess | Bolt 36 from 58 |
| 81 | GILNID (Gilnid) | H10, 10 | Ras Frostwhisper | Bolt 58 from 58; the interrupt check and the draft check |
| 82 | GREENSKIN (Captain Greenskin) | H20, 20 | Ramstein the Gorger | Summons 8 pirates at his spawn |
| 83 | VANCLEEF (Edwin VanCleef) | L20, 20 | Aku'mai | Bolt 36 from 58 |
| 94 | NARG (Narg the Taskmaster) | L5S, 5 and 15 | Murkdeep | Summons 6 kobold miners at his spawn |
| 95 | SWIFTBITE (Gruff Swiftbite) | L5X, 5 | Old Murk-Eye | Bolt 36 from 58; dies into 5 Riverpaw outrunners |
| 97 | BRASHCLAW (Sergeant Brashclaw) | L15, 15 | Lady Sarevess | Bolt 36 from 58 |
| 100 | HOGGER (Hogger) | L20, 20 | Aku'mai | Bolt 36 from 58 |
| 113 | RHAHKZOR (Rhahk'Zor) | H5, 5 and 15 | Rattlegore | Armor 100; dies into 6 Mo'grosh enforcers |
| 115 | HAMHOCK (Hamhock) | H10, 10 | Ras Frostwhisper | Bolt 58 from 58; the interrupt check and the draft check |
| 116 | GORDOK (King Gordok) | H20, 20 | Ramstein the Gorger | Summons 8 Mo'grosh ogres at his spawn |
| 130 | AZRETHOC (Lord Azrethoc) | H5, 5 and 15 | Rattlegore | Armor 100; dies into 6 lesser felguards |
| 132 | BANEHOLLOW (Lord Banehollow) | H10, 10 | Ras Frostwhisper | Bolt 58 from 58; the interrupt check and the draft check |
| 133 | KAZZAK (Lord Kazzak) | H20, 20 | Ramstein the Gorger | Summons 8 Legion hounds at his spawn |

Every add (a summon or a death spawn) is a regular enemy that spawns
nothing itself: no boss, no chain. A pair's two end bosses hold about
the same effective health (8160 and 8100 at scale 1).

## How a run is drawn

- Every wave lists alternatives: three, and four on wave 20. As a wave
  starts, the first draw of its own spawn stream picks one with even
  odds; the others never spawn. Each wave picks on its own, so a lesser
  boss may come twice in a run (on 5, then on 15); met again, it comes
  with the later wave's scale and a larger escort.
- Waves 5, 10 and 15 open on a lesser boss, one per alternative. Wave 10
  holds the heavy half's H10 boss in all three, Ras Frostwhisper or, in
  a run whose heavy half is the Defias, Gilnid, the ogres, Hamhock, or
  the demons, Lord Banehollow (a heavy escort and two light ones):
  the draft check. A tower that holds only its starter kills him
  slowly and takes his blows all the while, and the waves after him wear
  down what health it keeps: a run of a class on this roster that never
  drafts ends between waves 8 and 12 (median 10 to 12 by class, over
  seeds i = 1-240, `tools/balance.lua skip 1 240 <class>`), while a
  drafted build kills him first. Wave 20 holds each of the pair's two
  end bosses in two of its four alternatives, so each comes in half the
  runs of its pair. Its bosses are the picked alternative's: the run is
  won when that boss dies, whatever stands.
- The picks depend on the seed alone: a wave cleared early, or a build
  that kills faster, picks the same and sends the same enemies on the
  same rays. A run replays and restores bit for bit.
- Before any wave, the seed draws the run's threat (Run threats, below),
  one of four with even odds: the first draw of spawn substream 0, which
  no wave uses (wave k draws from substream k). The draw reads a copy of
  that stream's state, so it moves no stream of the run. It is known
  before the starter draft, which names it, and never saved: a restored
  run draws it again from its seed. Content without threats (the tests'
  example sets) draws none.
- The roster declares eleven family pairs (`rules.pairs = 11`, see
  [effects.md](effects.md#waves-keystone-levels-and-the-end-of-a-run)),
  and the seed draws the run's pair with even odds: the second draw of
  the same copy of spawn substream 0, so a seed's threat is the same
  with or without pairs. Like the threat, the pair is known before the
  starter draft, whose title names it, as the board's title does through
  every wave, and never saved: a restored run draws it again from its
  seed.
- One wave table serves every pair. The waves are written in slots, and
  each group names one kind a pair (`enemies`, its slot's kind under
  pairs 1 to 11) and spawns its run's pair's kind, with the same
  counts, timing and packs. So a wave picks its alternative by the same
  draw whatever the pair, and the threat leans it alike. A shape of one
  pair's own would be an alternative that lists that pair, picked by
  the same first draw among the run's pair's alternatives only; the
  roster lists none.
- Content that declares no pairs draws none: the tests' example sets,
  and the one-pair copies the balance tools play (`pair=<p>`,
  `Balance.pairContent`), which spawn one pair's kinds on every seed.

## Run threats

Every run of the roster has one threat, drawn as it starts (How a run is
drawn) and named on the starter draft. From wave 3 to wave 19, wave 10
aside, every alternative leans towards it: the threat's own enemies take
a share of the alternative's escort from the other threats' enemies, and
a package of them joins the wave. Waves 1, 2, 10 and 20 and every boss
group are the same under every threat. A threat's enemies are those its
answer is asked of, by slot, so each threat holds its slots' kinds in
every pair:

| Threat | Shown as | Asks for | Slots | Kinds |
| --- | --- | --- | --- | --- |
| 1 Swarms | Swarms | area damage | SW1, RUN, SW2 | Forager, Coastrunner, Rat; Thug, Night Runner, Pirate; Kobold Miner, Outrunner; Mo'grosh Ogre; Legion Hound |
| 2 Casters | Casters | an interrupt or a kill order | SHO, HEA, CAS, SUM | Hunter, Oracle, Banshee, Summoner; Highwayman, Squallshaper, Evoker, Taskmaster; Scout, Mystic; Mo'grosh Shaman, Mosh'Ogg Lord; Mannoroc Lasher, Xavian Hellcaller |
| 3 Sappers | Zombies; Sappers where the Defias hold the heavy half; Fireguts where the ogres do; Infernals where the demons do | a kill before contact, or a sure block | SAP | Zombie; Goblin Engineer; Firegut Ogre; Searing Infernal |
| 4 Brutes | Brutes | Armor cuts and single-target damage | BRU, ARM | Horror, Skeleton; Shredder, Harvest Watcher; Mo'grosh Brute, Mo'grosh Enforcer; Felguard, Lesser Felguard |

The starter draft names the threat under its title, "Threat: <name>" in
outlined orange letters, and the answer it asks of the tower on the line
below: Swarms, "Hit many at once"; Casters, "Interrupt or focus them";
Zombies, "Stop them before they burst" (in a run whose heavy half is the
Defias, pairs 3 and 5, whose sapper is the Goblin Engineer, Sappers with
the same answer; in a run whose heavy half is the ogres, pairs 6 to 8,
whose sapper is the Firegut Ogre, Fireguts, "Stop them before they
blow"; in a run whose heavy half is the demons, pairs 9 to 11, whose
sapper is the Searing Infernal, Infernals, "Stop them before they
hit"); and Brutes, "Armor cuts, single targets". Through every wave the
"Threat: <name>" line stays under the run's title at the top of the
board, hidden with the title. The lesser and end bosses (kinds 60-66,
77-83, 94, 95, 97, 100, 113, 115, 116, 130, 132 and 133) belong to no
threat and never move.

The rule works on effective health (EH): a body's health x (Armor + 100),
plus `deathCount` x the EH of its death spawn, before the wave scale. An
alternative's escort is its groups but the boss's. Under threat t:

- **The share**: `escort EH x THREAT_SHARE[t] / 10000`, 2000 bp (20%) for
  every threat.
- **The package**'s target is `share x 10000 / THREAT_WEIGHT[t]` of EH,
  the weights being 6500, 38000, 65000 and 12000 bp: a swarm package
  carries 1.54 times the EH it takes, a caster package 0.26, a sapper
  package 0.15 and a brute package 0.83, since a body that costs the
  tower more per point of health asks the same answer with less of it.
  Its groups name slots, so each spawns its slot's kind in the run's
  pair; below, the kinds of pair 1 name them. Its groups, in the whole
  packs nearest to their part of the target:
  - Swarms: the alternative's first swarm group that is not the runner
    (the heavy swarm, the Rat, when it has none), in that group's pack
    size, delay 40.
  - Casters: Banshee pairs, delay 120, for half the EH, at least one
    pair; then Hunter triples, delay 80, for the other half (none when
    it rounds to 0).
  - Sappers: Zombie pairs, delay 100; a single Zombie when the pairs
    round to 0.
  - Brutes: Horrors one at a time, delay 0, for half the EH, at least
    one; then Skeleton packs of 8, delay 20, for the EH left, when any
    is left.
  - A group of e events comes every `min(200, (400 - delay) / (e - 1))`
    ticks, so its last event is due by tick 400.
- **The donors**, every group of another threat's kinds, give `take =
  min(share + max(0, package EH - target), donors' EH)` in proportion,
  the package's EH counted in its whole packs: each keeps `pack x
  round(count x (donors - take) / donors / pack)` bodies (rounded half
  up). What a package's minimum adds past its target, the donors give
  health for health. The alternative's first group keeps at least one
  pack. The threat's own groups and the boss's keep their count.

Each leaning alternative lists, after its own groups, the four packages'
groups with `count` 0 and `counts` holding their count under each threat
(0 under the other three); a group of its own that some threat moves
lists `counts` too. Content without threats reads `count` alone, so the
same waves spawn their own groups only.

Under its threat, each leaning alternative's escort EH moves by x0.99 to
x1.34 under Swarms, x0.76 to x0.99 under Casters, x0.77 to x0.96 under
Sappers and x0.87 to x1.08 under Brutes. Over the leaning alternatives,
the threat's kinds hold this share of the escort's EH under that threat,
against their mean share under the other three: Swarms 87.2% (56.3%),
Casters 29.1% (9.6%), Sappers 8.8% (1.8%), Brutes 36.3% (11.9%), the
same in every pair; and every leaning alternative holds a package of
each threat.

## Wave shapes

A wave is a few pack events, not a stream: each group spawns its
`count` in packs of `pack` bodies spread over `arc` rays to either side
of the pack's centre, `rows` bodies to a row, every `every` ticks from
`delay`. A boss opens its wave alone at tick 0. The shapes and bodies
below are the alternatives' own groups, their counts without threats;
from wave 3 to 19, wave 10 aside, an alternative also lists its threat
packages' groups after them, and the run's threat moves its counts (Run
threats).

The shapes, the wave table and the counts below name pair 1's kinds.
Each group is a slot and spawns its slot's kind in the run's pair, so a
shape belongs to no pair: in a Defias + Scourge run a Tide is thugs and
Two shores sets thugs against rats, in a murlocs + Defias run foragers
against pirates, in a gnolls + Defias run kobold miners against pirates,
in a Defias + ogres run thugs against Mo'grosh ogres, in a gnolls +
demons run kobold miners against Legion hounds. A shape's half is the
half its groups' slots belong to.

Every pack spawns as one row (`rows = pack`), each body on a ray of its
own and at least 3 rays (of 256) from its neighbours: a pack's `arc` is
the least that gives that gap, `floor((3 x (pack - 1) + 1) / 2)`.

| Pack | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 10 | 12 | 14 | 16 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Arc | 0 | 2 | 3 | 5 | 6 | 8 | 9 | 11 | 14 | 17 | 20 | 23 |

Bodies of one pack walk their own rays, so none walks onto another's
position on the way in. The board's reference size is 251 pixels
(about 1.25 pixels per unit), the default window's board on a UI 768
units high; a UI 1080 high draws it at 376 pixels, where every spacing
below is 1.5 times as wide. At 251 pixels, rays 3 apart stay more than a pixel
apart down to about 11 units from the centre, so the bodies of a pack
never share a drawn position at spawn or while walking in. Near the
tower the board pushes every token out of the tower's disc, to about 16
units from the centre, where rays 3 apart lie about 1.5 pixels apart.

The tokens are about 20 pixels wide, so packmates still overlap. A
body's nearest packmate stands 9.3 pixels away at spawn (100 units out),
5.6 at 60 units, 2.9 at 30 and 1.5 at the contact ring: it covers 54%,
73%, 86% and 93% of the token's width. A pack spawns as a fan of
half-covered portraits, closes in as it walks, and reaches the tower as
a short, thick stack along the ring where the end tokens show their
faces. Bodies of different packs and the adds that spawn beside their
caster overlap as well. At the smallest window, rays 3 apart come under
a pixel apart within about 25 units of the centre on a 768 UI (a
107-pixel board) and within about 16 on a 1080 UI (170 pixels), and
packmates there can share a drawn position.

| Shape | Half | What it is |
| --- | --- | --- |
| Tide | light | Forager packs every 3 s, a runner pack first |
| Plague, Scramble | heavy, mixed | Rat packs; Scramble adds runners |
| Two shores, Flood, Pincer | both | Forager packs and rat packs from opposite sides (`turn = 128` on the rat group), the first two on the same tick; Pincer adds zombies and hunters |
| Rush | light | Runners in front, foragers behind |
| Ossuary | heavy | Rats with slow skeleton packs |
| Volley, Spear wall | light, mixed | Hunters behind a swarm (Spear wall: behind skeletons) |
| Wall | heavy | Horrors at tick 0, rats around them, banshees behind |
| Rot, Burst | mixed | Sappers walking in a swarm (Rot: with a Horror) |
| Shoal | light | Hunters, runners and oracles in a forager tide |
| Wail | mixed | Banshees behind skeleton packs: interrupt waves |
| Oracle tide | light | Oracles behind forager packs: kill order |
| Graveyard | heavy | One Horror, banshees, skeletons, rats |
| Necropolis | heavy | Summoners behind skeleton packs and rats |

A turn pairs a pack with the pack spawned just before it in its wave,
whatever its group. Two shores and the Floods hold foragers and rats
alone, so every rat pack lands opposite a forager pack: the one on its
own tick where the two groups share `every` (waves 3 and 17), the latest
one before it where they do not (waves 1 and 11). Wave 16's Pincer
shares `every` too, and all four of its rat packs land opposite a
forager pack. The Pincers of waves 13 and 19 do not, and their zombie
packs spawn in between: 3 of wave 13's 4 rat packs and 2 of wave 19's 5
land opposite a forager pack, the others opposite a zombie pack. Under
a run threat the counts of these groups move and the threat's package
spawns among their packs, so a turned pack may land opposite a package
pack (a banshee pair or a zombie, say) or a pack of another group: the
groups and pairings named above are those of the waves without threats.

Roles enter one by one: hunters from wave 3, the Horror from 4, bosses
from 5, banshees from 6, oracles from 7, zombies from 8, summoners from 9.
The table counts each alternative's bodies without run threats; under a
threat, waves 3 to 19 but 10 move by its package and donors (Run
threats).

| Wave | Scale | Alternatives (bodies) |
| --- | --- | --- |
| 1 | 16000 | Tide (52), Plague (62), Two shores (56) |
| 2 | 16000 | Rush (48), Ossuary (50), Scramble (60) |
| 3 | 16000 | Volley (50), Spear wall (58), Flood (64) |
| 4 | 16000 | Wall (42), Rot (53), Shoal (54) |
| 5 | 16000 | Murkdeep: Tide (69), Rattlegore: Ossuary (55), Old Murk-Eye: Rush (61) |
| 6 | 16000 | Wail (42), Volley (64), Graveyard (43) |
| 7 | 16000 | Oracle tide (68), Wail (52), Scramble (85) |
| 8 | 16000 | Rot (69), Shoal (61), Burst (68) |
| 9 | 16000 | Necropolis (70), Wall (54), Oracle tide (69) |
| 10 | 16000 | Ras Frostwhisper: Necropolis (71), Ras Frostwhisper: Volley (83), Ras Frostwhisper: Shoal (97) |
| 11 | 16000 | Flood (108), Graveyard (73), Burst (82) |
| 12 | 16000 | Spear wall (92), Oracle tide (84), Rot (85) |
| 13 | 16000 | Wall (78), Pincer (110), Wail (70) |
| 14 | 16000 | Necropolis (84), Shoal (90), Burst (94) |
| 15 | 16330 | Lady Sarevess: Rot (112), Murkdeep: Graveyard (126), Rattlegore: Oracle tide (129) |
| 16 | 16675 | Pincer (124), Wall (106), Volley (104) |
| 17 | 17020 | Graveyard (111), Oracle tide (114), Flood (160) |
| 18 | 17365 | Necropolis (114), Burst (116), Shoal (121) |
| 19 | 17710 | Pincer (146), Rot (151), Wail (112) |
| 20 | 18055 | Ramstein: Necropolis (99), Ramstein: Shoal (77), Aku'mai: Oracle tide (93), Aku'mai: Graveyard (82) |

## The numbers

- **Bodies.** 42 to 160 a wave, 1468 to 1882 a run over all draws,
  without run threats, not counting summons and death spawns. A wave's
  groups spawn within its first 20 s (every group's last event by tick
  400), so bodies arrive at 2 to 8 a second, and most of the board is
  bodies still walking in.
- **Health.** The scale column is max(16000, 1.15 x a base scale), the
  base scale being 10000 on wave 1 and 300 more a wave: 16000 on waves 1-14, so that a tower holding only its
  starter is pressed from wave 1, then 16330 to 18055, 345 more a wave.
  It scales enemy health and damage alike. A wave's effective health
  (health x (Armor + 100) / 100 x the wave's scale, death spawns
  included, summons not) is 1000 x 1.09^(w - 1), times 1.6 on wave 5,
  3.5 on wave 10 and 1.5 on wave 15 with their lesser boss, times the
  wave's scale over the base scale; wave 20 holds its end boss and
  0.6 times its wave's share. Every alternative sits within 12% of its
  wave's target.
- **Casts.** The bolts and the oracle's heal (`castPower`, before the
  wave and keystone scales): 5 (hunter), 10 (banshee), 36 (the oracle's
  heal, Old Murk-Eye, Lady Sarevess, Aku'mai) and 58 (Ras Frostwhisper);
  each Defias, gnoll, kobold, ogre or demon kind casts its slot's.
- **What it asks.** At wave 1's scale and +1 a forager has 28 health and
  a rat 21, and one base hit kills either; a skeleton (34 health behind
  Armor 25) can take two. So a single-target tower kills one or two bodies a
  second whatever their health. The
  waves count on an attack that clears the contact ring every 4 to 7 s
  from wave 3 on; without one the board fills (against a tower that never
  kills, the world's 1023 enemy slots fill before the last wave).
- The tests pin every row, each Defias, gnoll, kobold, ogre or demon row
  against its slot's, every alternative's bodies and effective health,
  which boss each alternative holds, each group's kind under each pair,
  count, pack, delay, interval and turn, the packs' timing, rows, arcs
  and the rays their bodies spawn on, the two-sided shapes and which
  pack each turned one lands opposite, and the roster's content hash
  (`tests/engine/e13_roster.lua`); the rules the sets on the roster read
  and the wave a few always-Skip runs of each end on
  (`tests/engine/e15_roster_sets.lua`).
