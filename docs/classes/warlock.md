# Warlock

The Warlock's class content (`Content/Warlock.lua`, strings in
`Locales/enUS_Warlock.lua`, tests in `tests/classes/warlock.lua`): a
caster that wins over time, through damage-over-time effects, demons and
soul shards spent on its hardest spells. It plays the roster of the
Scourge and the murlocs (`Content/Roster.lua`,
[enemies.md](../enemies.md)), every enemy of which ends in contact with
the tower. This page holds its kit, its three families, its tree, the
numbers its balance rests on, and where the content departs from the
1.x spells or simplifies them.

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
  with the kit. At rank 1 a pulse deals 49 to a wave-1 forager (32
  health) and 39 through a wave-1 skeleton's Armor 25 (38 health): one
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
- Curse of the Elements (Curse slot): cursed enemies take 15% more
  damage, every school.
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
- Master Demonologist (same need): +10% damage, tower and demons.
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
- Curse of Recklessness (Curse slot): -67% Armor on cursed enemies.
- Ruin: Destruction spell crits deal x2. The Destruction spells: Shadow
  Bolt, Searing Pain, Immolate, Conflagrate, Shadowburn, Soul Fire,
  Rain of Fire and Incinerate.
- Aftermath (needs Immolate): +20% Immolate, hit and burn; each hit slows
  50% for 5 s.
- Improved Shadow Bolt: a Shadow Bolt crit makes its target take 20% more
  Shadow damage from hits for 12 s.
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
- Node 4, Malevolence: +5% crit chance for Shadow spells.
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

Measures in this section are on the kit as built, no tree nodes,
keystone 1, each beside the same measure of one change to it: the value
picker's wins on i = 20001-20120, the window the tower's health was
tuned on, with the first table the balance gate learned on this content
(a picker that opens Summon Imp in every run), then the same picker with
Corruption and with Immolate forced as its starter. As built it wins
34.2%, 33.3% with Corruption and 39.2% with Immolate, its losses ending
on wave 17 at the median.

- **Rain of Fire is a kit spell at the tower**, every family's ring
  clear, in the place of 1.x's channelled Rain on a clicked spot.
  Without it (no Rain and no kit card 5740) the three read 0.0%, 0.0%
  and 0.8%, the runs ending on waves 4 to 6 at the median.
- **Corruption and Immolate seek the farthest enemy that lacks them**,
  so that they land on the approach and kill there, rather than on the
  ring the Rain already clears. With the nearest enemy that lacks them
  instead: 25.0%, 8.3% and 11.7%.
- **A Wild Imp's Firebolt is 15% of the unit**, where the design's was
  30%; an enemy under Demonic Brand still takes 60% more of the unit
  from it. At 30%, on the balance gate's report window with the tables
  it learned there, the value picker won 74% to 79% of the runs that
  owned Hand of Gul'dan and 20% to 30% of the others: one card decided
  the run. At 15% it wins 58% and 39%.
- **Death Coil comes every 20 s**, where the design's was 15 s. The
  tower heals all a coil deals, and the Casters threat casts the most
  for it to stop: with the Firebolt at 15% and the coil at 15 s, no
  tower health held both the Swarms threat over 25% and the Casters
  threat under 60% (25.2% and 61.9% at 1440 health).
- **Pyroclasm needs no card**: the Rain of Fire it stuns with comes with
  the kit.

## Feel

Every family is ranged (`feel` in the class's test options); on the
roster's contact waves the Rain of Fire at the tower kills most bodies
within 20. The feel gate reads 8 seeds, two of each run threat, and
each family's far-death limit sits under its share there.
`tools/feel.lua`, keystone 1, the family scripts:

| Family | Far deaths, 8 seeds | Far deaths, 20 seeds | Far-death limit | Alive at once, 20 seeds |
| --- | --- | --- | --- | --- |
| Affliction | 8.5% | 8.9% | 6% | mean 19.1, max 81 |
| Demonology | 11.7% | 13.5% | 9% | mean 19.3, max 77 |
| Destruction | 17.0% | 16.6% | 14% | mean 19.0, max 78 |

The alive limit is the ranged role's 250 for each family.

## Balance numbers

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh`) on its class windows: the rows read on i = 51001-51240
(the scripts on its first 120), the value picker's table learned from
1920 random runs on i = 52001-53920, the spread table from 1920 on
i = 54001-55920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 3 (1.2%) |
| G2 value picker | value: table, spread table, mean | 79 (32.9%), 90 (37.5%), mean 35.2% |
| G3 themes | value with Corruption, Summon Imp, Immolate forced | 73 (30.4%), 79 (32.9%), 80 (33.3%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 10 |
| G5 scripts and rules, of 120 | affliction, demonology, destruction, greedy, breadth | 1, 2, 0, 2, 6 |
| G6 no prescribed build | the value picker's 232 wins pooled | 230 distinct card sets (99.1%), mean Jaccard 0.43, 99.6% with two cards or more of another family |

- The class is placed: the mean of the two tables is within 35-45%, no
  starter forced reads over 50%, and the two tables lie 4.6 points
  apart.
- The same content on a second set of windows (rows on i = 41001-41240,
  tables from i = 42001-43920 and 44001-45920): random 10 (4.2%); the
  value picker 97 (40.4%) and 102 (42.5%), mean 41.5%; the openers 81
  (33.8%), 97 (40.4%) and 89 (37.1%). Every row passes there too. Over
  the four tables the value picker wins 368 of 960 (38.3%), random 13
  of 480 (2.7%).
- Hand of Gul'dan is the strongest card. Both tables value it at about
  3.2 waves, the next card at about 1.2. On the rows' window the value
  picker drafts it in 33% to 35% of its runs and wins 66% to 67% of
  those; without it the first table wins 14.8% and the spread table
  23.0%. The 3 wins of random hold it.
- The value picker opens Summon Imp in every run. Cards in at least 80%
  of its wins under every starter: Demonologist, Curse of the Elements,
  Summon Felhunter and Summon Succubus.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 84.8%, 59.6%, 41.9%; random 87.3%, 74.6%, 67.1%; the value picker
  88.2%, 82.8%, 79.3%.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

### The recipe

The lever is the tower's health; Armor stays at cloth's 20. On
i = 41001-41240, each with the tables its own gate learns on
i = 42001-43920 and 44001-45920: 1300 health reads as above; 1450 reads
random 7.1%, the value picker 50.8% and 49.2%, and two openers over
50%.

Hand of Gul'dan's lever is its Wild Imps' life. With imps that stay
12 s, the same windows read random 9.2%, and the value picker wins 93.5%
to 95.4% of the runs that draft Hand and 14.4% to 18.0% of the others:
one rare card decides the run. At 6 s they read random 4.2%, and 71.0%
to 76.2% against 21.2% to 24.5%.

### Runs

- Always Skip, i = 1-100: no wins, the median end on wave 10 (64 runs on
  10, 36 on 11). Its first three seeds end on 10, 10 and 10.
- Random, i = 1-60: no wins, under the suite's limit of 9.
- The interrupt on the family scripts, i = 1-20: Death Coil stops 14% to
  15% of the casts started on the approach and 15% to 20% of those
  started in contact; on the Demonology script the Felhunter adds 2% of
  the approach casts and 3% of the contact casts.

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
