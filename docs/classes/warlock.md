# Warlock

The Warlock's class content (`Content/Warlock.lua`, strings in
`Locales/enUS_Warlock.lua`, tests in `tests/classes/warlock.lua`): a
caster that wins over time, through damage-over-time effects, demons and
soul shards spent on its hardest spells. It plays the roster of the
murlocs, the Scourge, the Defias, the gnolls and kobolds, the ogres and
the demons, two families a run (`Content/Roster.lua`,
[enemies.md](../enemies.md)), every enemy of which ends in contact with
the tower. This page holds its kit, its three families, its tree, the
numbers its balance rests on, and where the content departs from the 1.x
spells or simplifies them.

## Kit

- Unit 90: one rank-1 Shadow Bolt. Tower 1680 health, Armor 20: cloth.
  Three spell slots. Ids from block 8.
- **Six active slots**: three spell slots and the Demon, Curse and Bane
  slots. A spell starter (Corruption, Immolate) takes a spell slot;
  Summon Imp takes the Demon slot. Rain of Fire holds the Air slot from
  the kit, which no card can take, as the base attack takes no slot.
- **Base attack, every family**: **Shadow Bolt**, 100% Shadow at the
  nearest enemy within 60 every 1.5 s, the kit card 686, whose Rank cards
  the run drafts. No starter replaces it. With no enemy within 60 the
  tower waits. It carries the Shadow Bolt tag (Pandemic) and the
  Destruction tag (Ruin).
- **Rain of Fire**, every family's ring clear: from the first tick it
  falls around the tower, up to two pulses of 55% Fire 1 s apart on every
  enemy within 20, then 6 s of clear sky; a rain every 7 s. A pulse waits
  for an enemy inside the ring, so a rain whose first pulse empties the
  ring, or comes late, gives one pulse. It is the kit card
  5740, whose Rank cards raise it, and a ward in the Air slot that comes
  with the kit. At rank 1 a pulse deals 49 to a wave-1 forager (28
  health at +1) and 39 through a wave-1 skeleton's Armor 25 (34 health): one
  pulse kills either.
- **Death Coil** is the interrupt: every 20 s, the casting enemy within
  60, 90% Shadow, a 3 s stun on the caster, and the tower heals all it
  deals. The bolts and heals the roster starts on its way in (from 50 to
  58 out) are in its reach.
- Exhaustion is the placeable, opened by the root node 16: cursed ground
  of radius 20 at a clicked point within 80, for 12 s, every 60 s. Every
  0.5 s it slows the enemies inside by 50% and marks them for 12 ticks;
  a marked enemy that dies gives a soul shard.
- **Soul shards** are a counter in tenths, 0 to 50 (5 shards), kept for
  the whole run. Every enemy death gives a tenth; a Drain Soul kill gives
  a whole shard (two with Soul Harvest), and so does a death in
  Exhaustion's ground. Seed of Corruption, Shadowburn and Soul Fire cost
  one shard; Hand of Gul'dan one to three. A spender waits until it can
  pay.
- **The Demon slot** (the Earth element slot) holds one demon card: Imp,
  Voidwalker, Succubus, Felhunter or Felguard, or Demonic Sacrifice. A
  new card replaces the one there, which the draft can offer again; the
  replaced demon leaves the board. A demon that falls comes back 10 s
  later. A run opened on Summon Imp starts with the Imp in the slot.
- **The Curse slot** (the Fire element slot) holds Curse of the Elements
  or Curse of Recklessness; **the Bane slot** (the Water element slot)
  holds Bane of Agony or Bane of Havoc. Same rule: one at a time, a
  replaced card can be drafted back.
- The Demon, Curse and Bane slots' wards are states with a hidden look,
  not tokens on the board. A slot's Rank cards reach its demon's attacks
  and its spell, the demon already standing included.
- **The demons** fight within a leash of the tower (40 for the Imp and
  the Voidwalker, 50 for the others) and are struck only when they taunt.
  Each goes for a branded enemy first, then the nearest; the Succubus
  first meets an enemy still walking in, the Felhunter a caster.
- No ability is MELEE-tagged: every family fights from range.

## The states the class always has

- **Demonology's demon comes with its starter**: Summon Imp is the
  family's starter card, so a Demonology run has its demon from the first
  wave. The other demons stay draft choices: the Demon slot holds one.
- **The curses and the banes stay cards**: a 1.x Warlock picks one curse
  per target, and the run's choice between the two of each slot is a
  real choice.
- **Demon Armor is not modelled**: the cloth tower's sustain is Death
  Coil's leech, Siphon Life and the demons that hold enemies off it.

## Families

| Family | Starter | Ring clear | Ultimate (node) |
| --- | --- | --- | --- |
| Affliction | Corruption | the kit's Rain of Fire | Bane of Doom: every enemy Doomed, 30 Corruption ticks at once 5 s later (1) |
| Demonology | Summon Imp | the kit's Rain of Fire | Inferno: 200% Fire on the field and a 2 s stun as an Infernal rises for 30 s (6) |
| Destruction | Immolate | the kit's Rain of Fire | Hellfire: 10 s of 300% of an Immolate tick a second, for 10% of the tower's health (11) |

### Affliction

- Corruption: 160% Shadow over 12 s (four ticks of 40%), at the farthest
  enemy that lacks it, a new enemy every 1.5 s. It waits while every
  enemy in range has it, so a refresh never cuts a running Corruption
  short.
- Bane of Agony (Bane slot): six ticks over 24 s that build up, one stack
  then two then three (17, 34, 51, 51, 51, 51 at rank I), 290% in all, at
  the healthiest enemy that lacks it.
- Siphon Life: 240% Shadow over 30 s; each tick heals the tower by 75% of
  its damage.
- Drain Soul: 30% Shadow every second at the weakest enemy within 50,
  three times as hard under 20% health. Its kill gives a soul shard.
- Wrack: every 12 s, six ticks of 50% Shadow over 6 s at the enemy
  carrying the most of the tower's damage-over-time effects; while it
  runs, its target takes 20% more from the tower's ticks (not from its
  hits). Wrack's own ticks are among them, so it deals 360% in all.
- Seed of Corruption: a shard for a seed on the healthiest enemy without
  one, every 10 s. After 6 s, or when its host dies first, it bursts for
  120% Shadow within 15 and leaves Corruption on everything it hits.
- Curse of the Elements (Curse slot, card name "Elemental Curse"): cursed
  enemies take 15% more damage, every school.
- Pandemic: Shadow Bolt and Drain Soul crits deal x2 instead of x1.5.
- Nightfall (needs Corruption): 4% of Corruption ticks loose a free
  Shadow Bolt at their carrier.
- Soul Siphon (needs Drain Soul): +12% Drain Soul per damage-over-time
  effect on its target, up to 5.
- Grim Reach (needs Corruption): a Corrupted enemy's death passes its
  Corruption, with the time it had left, to the nearest enemy within 25
  that lacks one; never onto a boss.
- Swift Corruption (node 2, needs Corruption): Corruption 10% stronger and
  a new enemy every second.
- Soul Harvest (node 3, needs Drain Soul): a Drain Soul kill gives a
  second shard.

### Demonology

- Summon Imp: 40% Fire every second at range 30, within 40 of the tower.
  It never taunts, so no enemy strikes it.
- Summon Voidwalker: 800 health and twice the tower's Armor; Torment
  taunts up to 12 enemies within 20 for 5 s, every 15 s, and it hits for
  30%.
- Summon Succubus: meets the enemies still walking in, 70% Shadow lash
  and a 3 s taunt that turns them on her.
- Summon Felhunter: hunts the casters; Spell Lock every 12 s at range 40,
  a 3 s lockout, and a 40% bite.
- Demonic Sacrifice (Demon slot, needs a demon): the demon is consumed for
  +15% damage, for as long as the card holds the slot.
- Searing Pain: 40% Fire every second at the nearest enemy.
- Hand of Gul'dan: every 10 s, one to three shards, a Wild Imp per shard
  (6 s, 15% Fire every second at range 40) and a burst of 80% Shadow at
  the nearest enemy and within 12 of it.
- Demonic Brand (needs Searing Pain): Searing Pain brands what it hits for
  10 s; the brand holds three demon hits, each adding 60% of the class
  unit.
- Unholy Power (needs a demon card or Hand of Gul'dan): +20% demon damage.
- Master Demonologist (same need, card name "Demonologist"): +10% damage,
  tower and demons.
- Improved Imp (needs the Imp): +30% Firebolt, and while the Imp holds the
  slot each melee hit on the tower burns its attacker for 16% Fire.
- Summon Felguard (node 7, Demon slot): 700 health; a 60% cleave on its
  target and one more enemy within 8, and every 10 s a charge on the
  nearest enemy within 50 for 30% and a 3 s stun.
- Demonic Knowledge (node 9): +15% spell damage, unless Demonic Sacrifice
  holds the slot.

### Destruction

- Immolate: 60% Fire and a burn of 100% over 15 s, every 2.5 s, at the
  farthest enemy that is not burning, else the nearest.
- Conflagrate (needs Immolate): 240% Fire on the healthiest burning enemy,
  every 8 s; it eats the Immolate.
- Shadowburn: a shard for 300% Shadow on the healthiest enemy under 20%
  health, every 8 s. The shard comes back when it kills, or when that
  enemy dies within 8 s.
- Soul Fire: a shard for 800% Fire on the toughest elite, else the
  toughest enemy, every 15 s.
- Bane of Havoc (Bane slot): the toughest enemy, elites first, takes 20%
  more damage until it dies; one enemy at a time.
- Curse of Recklessness (Curse slot, card name "Recklessness"): -67% Armor
  on cursed enemies.
- Ruin: Destruction spell crits deal x2. The Destruction spells: Shadow
  Bolt, Searing Pain, Immolate, Conflagrate, Shadowburn, Soul Fire,
  Rain of Fire and Incinerate.
- Aftermath (needs Immolate): +20% Immolate, hit and burn; each hit slows
  50% for 5 s.
- Improved Shadow Bolt (card name "Vulnerability"): a Shadow Bolt crit makes
  its target take 20% more Shadow damage from hits for 12 s.
- Pyroclasm: every Soul Fire hit stuns for 3 s, and so does a quarter of
  Rain of Fire's hits: each enemy a pulse hits rolls on its own. The Rain
  comes with the kit, so the draft offers it from the start.
- Incinerate (node 12): 80% Fire every 2 s, +25% on a burning enemy.
- Shadow and Flame (node 13, needs Conflagrate): Conflagrate puts a fresh
  Immolate back and gives +10% Shadow damage for 20 s; Shadowburn gives
  +10% Fire damage for 20 s, and its shard comes back whenever its target
  dies, its 8 s window stretched to 80 s.

## Tree

- Affliction: nodes 1-5; Demonology: 6-10; Destruction: 11-15; the root
  16 after any ultimate. Costs 1, 2, 2, 3, 3 down a branch, 2 for the
  root. Each branch is its ultimate and four nodes after it.
- Nodes 2, 3, 7, 9, 12 and 13 open a card for the draft: Swift
  Corruption, Soul Harvest, Summon Felguard, Demonic Knowledge,
  Incinerate and Shadow and Flame.
- Node 4, Malevolence: +5% crit chance for Shadow spells, +40% tower health.
  The health holds the tower at +7, where Mortal Wound cuts its leech.
- Node 5, Doomguard: the first enemy to die while Doomed calls a
  Doomguard for 20 s: 80% Shadow every 1.5 s at range 50, at Corruption's
  rank. At most one call per 10 s.
- Node 8, Fel Domination: a fallen demon comes back after 3 s.
- Node 10, Greater Infernal: the Infernal stays 45 s, its Immolation
  reaches 20.
- Node 14, Fire and Brimstone: +25% crit chance for Conflagrate.
- Node 15, Burning Hellfire: Hellfire also puts Immolate on every enemy
  it burns.
- The ultimates run at the rank of the family's core: Doom and the
  Doomguard at Corruption's, Inferno and the Infernal at Shadow Bolt's,
  Hellfire at Immolate's. A boss takes a quarter of an ultimate's damage
  and no stun.
- Doom is kept: no other status evicts it from a crowded enemy.
- Inferno calls the Infernal first, while the field still holds
  enemies, so it rises even when the meteor clears the field. The
  Infernal: 1500 health, Immolation of 40% Fire within 15 every second,
  and a 120% slam that taunts for 3 s.

## Departures from the 1.x spells

- **Rain of Fire is a kit spell at the tower**, every family's ring
  clear, in the place of 1.x's channelled Rain on a clicked spot.
- **Corruption and Immolate seek the farthest enemy that lacks them**,
  so that they land on the approach and kill there, rather than on the
  ring the Rain already clears.
- **A Wild Imp's Firebolt is 15% of the unit**, where the design gives
  30%; an enemy under Demonic Brand still takes 60% more of the unit
  from it. Balance numbers give the value the gate's tables read for
  Hand of Gul'dan, which calls the imps.
- **Death Coil comes every 20 s**, where the design gives 15 s. The
  tower heals all a coil deals, and the Casters threat casts the most
  for it to stop: its G8 cell is the class's highest, near the ceiling
  of 60% (Balance numbers).
- **Pyroclasm needs no card**: the Rain of Fire it stuns with comes with
  the kit.

## Feel

Every family is ranged (`feel` in the class's test options); on the
roster's contact waves the Rain of Fire at the tower kills most bodies
within 20. The feel gate reads 8 seeds, two of each run threat
(`Feel.gateSeeds`: the first seeds in i order that draw each threat,
passing over a seed whose family pair already has its share of the
eight, [classes.md](../classes.md)), and each family's far-death limit
sits under its share there.
`tools/feel.lua`, keystone 1, the family scripts: `tools/feel.lua
warlock family1,family2,family3 1 gate` for the gate's 8 seeds, and
`tools/feel.lua warlock` on 20 seeds (i = 1-20). A far death is an
ordinary enemy's death beyond 28 of the tower:

| Family | Far deaths, 8 seeds | Far deaths, 20 seeds | Far-death limit | Alive at once, 20 seeds |
| --- | --- | --- | --- | --- |
| Affliction | 7.8% | 8.3% | 6% | mean 19.6, max 95 |
| Demonology | 11.7% | 13.3% | 9% | mean 20.0, max 88 |
| Destruction | 17.2% | 15.8% | 14% | mean 20.1, max 85 |

The alive limit is the ranged role's 250 for each family.

Affliction's limit of 6% sits 1.8 points under its share on the gate's
seeds, and the draw of those 8 seeds is what a content change moves.
Over i = 1-100 its share reads 8.1%, and of 10,000 draws of 8 of those
seeds the lowest 1 in 100 read 6.12% or less: a gate reading other
seeds stays over the limit about 99 times in 100.

## Balance numbers

These readings were taken before keystone 1 was eased to 90% of the
ladder's enemy strength (rules version 44) and are held to the ladder's
limits. The nine classes' readings on the eased level are in
[classes.md](../classes.md#the-balance-gate).

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh warlock <outdir>`) on its default windows: the rows read
on i = 23001-23240 (the scripts on its first 120), the value picker's
table learned from 1920 random runs on i = 21001-22920, the spread table
from 1920 on i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 7 (2.9%) |
| G2 value picker | value: table, spread table, mean | 98 (40.8%), 89 (37.1%), mean 39.0% |
| G3 themes | value with Corruption, Summon Imp, Immolate forced | 80 (33.3%), 67 (27.9%), 98 (40.8%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11 |
| G5 scripts and rules, of 120 | affliction, demonology, destruction, greedy, breadth | 0, 0, 1, 0, 4 |
| G6 no prescribed build | the value picker's 245 wins pooled | 241 distinct card sets (98.4%), mean Jaccard 0.42, 100.0% with two cards or more of another family |
| G7 forced starters | the G3 rows, each at most 50% | 33.3%, 27.9%, 40.8% |

- Every row G1-G7 passes on this gate, and the two tables lie 3.8
  points apart. G8 prints "not read" there: no threat has 200 of the
  240 runs.
- The value picker opens Immolate in every run. Its wave picks match
  the starter family's script in 26.1% of the drafts (random: 33.9%),
  and fall 24.6% in the starter's family, 58.5% in another family,
  13.8% on neutral cards and 3.0% on kit Rank cards; the random
  picker's 38.4%, 42.0%, 14.7% and 5.0%.
- Cards in at least 80% of the wins under every forced starter: Summon
  Felhunter.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 88.0%, 65.9%, 49.0%; random 89.8%, 79.2%, 73.3%; the value picker
  90.8%, 84.5%, 81.7%. The random picker's losses end on wave 15 at the
  median, the value picker's on wave 18.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

**Placement.** The class is placed on the wide windows
([classes.md](../classes.md#the-balance-gate)):
`tools/gate.sh warlock <outdir> report=101001 n=1920 learn=103001
runs=3840 spread=107001`. The value picker wins 824 and 781 of 1920
(42.9% and 40.7%), mean 41.8%; forced, Corruption 34.1%, Summon Imp
33.7% and Immolate 42.9%; the G8 value cells (both tables) read Swarms
32.6%, Casters 55.9%, Zombies 34.7% and Brutes 44.4%. Every row G1-G8
passes there. The second report window (`report=161001`, the same
tables) reads a mean of 43.3%, 1.7 points under the band's top of 45%,
and the Casters cell at 59.9%, 4.0 points over the first window and 0.1
under the ceiling of 60%; every row G1-G8 passes there too.

Hand of Gul'dan on the wide windows: the gate's two tables (its
outdir's `tables/` files) value it at 1.35 and 1.19 waves, second to
Siphon Life's 1.51 and 1.59.

### The recipe

The lever is the tower's health; Armor stays at cloth's 20. Hand of
Gul'dan's lever is its Wild Imps: each lives 6 s, and its Firebolt deals
15% of the unit (Departures from the 1.x spells).

### Runs

- Always Skip, i = 1-100: no wins, the median end on wave 11 (92 runs on
  11, 8 on 10). Its first three seeds end on 11, 11 and 11.
- Random, i = 1-60: 1 win, under the suite's limit of 9.

- Enemy casts and what stops them (`tools/feel.lua warlock
  family1,family2,family3 1 20`: i = 1-20, 20 runs a family). A cast
  counts where its caster stood when it began. Interrupted: stopped by
  an Interrupt ability (Death Coil, and the Felhunter's Spell Lock once
  the run owns it); stopped otherwise: by a stun, a knock or a lockout,
  or a bolt out of reach when it resolves.

| Casts | Affliction | Demonology | Destruction |
| --- | --- | --- | --- |
| Started a run | 79.5 | 94.9 | 79.3 |
| Interrupted | 12.1% | 13.8% | 12.3% |
| Stopped otherwise | 0.1% | 0.0% | 0.8% |
| Bolts interrupted, within 28 / 28 to 60 | 9.9% / 13.8% | 14.0% / 14.9% | 8.0% / 14.3% |
| Heals interrupted, within 28 / 28 to 60 | 4.9% / 3.3% | 4.7% / 4.4% | 9.7% / 8.3% |
| Summons interrupted, within 28 / 28 to 60 | 61.5% / 0.0% | 58.3% / 3.9% | 41.7% / 0.0% |
| Summons started beyond 60, a run | 2.4, none interrupted | 2.9, none interrupted | 2.0, none interrupted |

## Implementation defaults

- Rank cards: Corruption, Agony, Siphon Life, Drain Soul, Wrack, Seed of
  Corruption, Searing Pain, Hand of Gul'dan, Immolate, Conflagrate,
  Shadowburn, Soul Fire, Rain of Fire, Incinerate and the demons (through
  the Demon slot) have them. Demonic Sacrifice, both curses and Bane of
  Havoc have none: nothing in them scales with rank. A card that takes a
  slot cuts the slot's rank to its own top rank.
- The selectors: the pure damage-over-time spells (Corruption, Agony,
  Siphon Life, Seed) only seek an enemy that lacks theirs, so a refresh
  never restarts Agony's build-up; Immolate falls back on the nearest
  enemy, so it keeps its hit.
- Drain Soul's under-20% bonus and Shadowburn's target use the shared low
  health line (20%).
- Death Coil's horror is its stun.
- Hand of Gul'dan's Wild Imps appear at the tower.
- Exhaustion's "dies inside" is a death within 12 ticks of standing
  inside the ground.
- Hellfire's health cost is 10% of the tower's current health.
- Drain Soul is a strike every second that picks the weakest enemy again
  each time, rather than a channel.
- The Felguard's Intercept is a 3 s stun at range 50 with no charge
  across the board.
- The Doomguard comes on the first death of a Doomed enemy, whatever
  killed it.
- Soul shards are kept in tenths, so that a death's tenth and a kill's
  whole shard share one counter.

## Simplifications

- **Demonic Sacrifice** is a Demon-slot card that gives a uniform +15%
  damage for as long as it holds the slot, whichever demon it consumed.
  The per-demon buffs and the Pact clause are dropped.
- **Bane of Havoc** is +20% damage taken by its target, from every
  source, rather than a copy of the damage dealt to other enemies.
- **Demonic Knowledge** is always on while no Sacrifice holds the slot,
  rather than scaling with the demon's stats.
- **The tree** keeps five nodes a branch: Lasting Doom, Amplify Curse,
  Soul Link and Decimation are cut; Demonic Pact's node holds Fel
  Domination instead, since the Pact clause it would build on is
  dropped; Curse of Recklessness is a pool card of the Destruction
  family rather than a node.
- **Curse of Recklessness** keeps its Armor reduction only; the attack
  power it gives the enemy is dropped.
- **Malevolence** and **Fire and Brimstone** are mechanics on their nodes,
  not cards.
- **Hellfire** is a pulse the node owns, gated on the ultimate's buff, so
  a longer buff gives more pulses.
- **Aftermath**'s +20% reaches both Immolate's hit and its burn, the same
  total as +50% on the hit alone; its daze is a 50% slow on every hit.
- **Demonic Brand** comes from its talent card on Searing Pain, not from a
  spell of its own.
- **Shadow and Flame**'s shard refund is Shadowburn's own, over a longer
  window, rather than a second refund on the cast: a target under 20%
  health that outlives 80 s gives none back.
- **Siphon Life** heals the tower by three quarters of its damage rather
  than all of it.
- **Life Tap and Dark Pact** are not cards: the game has no mana for
  them to trade.
- **Drain Life and Fear** are not cards, by choice: the engine could
  hold both (Drain Life as a leech strike, Fear as a stun that breaks on
  damage), but the kit and Affliction already cover leech (Death Coil,
  Siphon Life) and control (Death Coil, Exhaustion).

## Borrowed from later expansions

- **Summon Felguard** and **Incinerate**: the Felguard's Forever spell
  (427733) is on no skill line, so the card stands on its own; Incinerate
  (412758) is a learnable Forever spell.
- **Hand of Gul'dan** and the Wild Imps: Demonology needs a soul shard
  spender and a field of small demons, which no 1.x Demonology spell
  gives.
- **Seed of Corruption**: Affliction's only spell that spreads its
  effect over a pack.
- **The Bane slot and its naming**: Bane of Agony and Bane of Havoc
  (1225228, in Forever's data) split the banes from the curses, so that
  a run holds one of each.
- **Shadow and Flame**'s Immolate refresh and shard refund, and
  **Conflagrate** keeping its Immolate only through it.
- **Bane of Doom**'s naming and the Doomguard its death calls: the 1.x
  Curse of Doom only deals its damage.

## Statuses on one enemy

An enemy holds six status entries. Affliction brings up to six to one
target: Corruption, Agony, Siphon Life, Wrack, a Seed and a curse. With
Exhaustion's mark, Havoc or Vulnerability a seventh evicts the entry that
ends first; Havoc and Doom are kept, so they are never the ones evicted.
