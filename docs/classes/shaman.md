# Shaman

The Shaman's class content (`Content/Shaman.lua`, strings in
`Locales/enUS_Shaman.lua`, tests in `tests/classes/shaman.lua`): a mail
tower that casts Lightning Bolt and clears its ring with Fire Nova, and
builds on one of three starters: Chain Lightning through the swarm, a
Windfury-imbued weapon that fights in contact, or totems. It runs on the
shared neutral cards and on the roster of the Scourge and the murlocs
(`Content/Roster.lua`) with its rules, every enemy of which ends in
contact with the tower. This page holds its kit, its families, its tree,
the numbers its balance rests on, and where the content departs from the
1.x spells.

## Kit

- Unit 90; a rank-1 Lightning Bolt deals 90% of it (81). Tower 1556
  health, Armor 50 (mail, its Armor between the leather towers' and the
  plate towers'), three spell slots. Every roster enemy reaches the
  tower and a hit costs at least 1 health, so the health is what the
  waves wear down.
- **Base attacks.** Elemental and Restoration cast **Lightning Bolt**:
  90% Nature at the nearest enemy within 60 every 1.5 s, the kit card
  403, whose Rank cards the run drafts. Enhancement's is the swing that
  Windfury Weapon brings (below). With the weapon imbued, Lightning Bolt
  waits for the rest of the run, and with no enemy within 20 an
  Enhancement tower waits.
- **Earth Shock**: every 12 s, the casting enemy within 60, its cast
  stopped and the caster locked out 2 s, then a 108% Nature hit. It
  fires only at a caster mid-cast. The bolts and heals the roster starts
  on its way in (from 50 to 58 out) are in reach. A summoner casts where
  it stands, and its summons started beyond 60 are not: Earth Shock
  never stops those (shares under Balance numbers).
- **Fire Nova**: every 9 s, 72% Fire to every enemy within 20 of the
  tower, where its totems stand: the ring clear of every family from the
  first wave. It is the kit card 408341; its Rank cards raise it and
  Totemic Recall's burst.
- Stoneclaw Totem is the placeable, opened by the root node 16.
- Four element slots (Earth, Fire, Water, Air) hold one totem each. A
  totem card replaces the slot's totem and keeps the slot's rank up to its
  own top rank.

## Families

| Family | Starter | Ring clear | Ultimate (node) |
| --- | --- | --- | --- |
| Elemental | Chain Lightning | Fire Nova; Chain Lightning's jumps | Chain Lightning, one bolt on every enemy (1) |
| Enhancement | Windfury Weapon | Fire Nova; the swing's cleave | Rage of the Farseer, +50% speed for 20 s (7) |
| Restoration | Searing Totem | Fire Nova; Magma Totem when drafted | Call of the Elements, every totem at rank IV, then a burst (12) |

- **Chain Lightning**: every 5 s, 135% at the nearest within 60, then up
  to 15 jumps, each to the nearest enemy not hit yet within 20, each 7%
  weaker than the one before. The starter carries Elemental's damage
  through the swarm.
- **Windfury Weapon** imbues the weapon as the first enemy comes, for
  the run (the tower's state badge shows it): the swing: 144% Physical
  at the nearest within 20 every 2.5 s, and 50% of it on the 5 enemies
  nearest its target within 12, at Lightning Bolt's rank, so the kit
  card's Rank cards raise it. 20% of swings add 2 extra swings, each at
  120% of the swing's power (172% at rank I). The card gives +35% tower
  health: the tower fights inside the swarm. It has no Rank cards of
  its own. Windfury rolls once a swing and Maelstrom Weapon stacks once
  a tick, however many enemies the cleave hits.
- Windfury Weapon shuts out, both ways, the other starters and the
  other families' cards that strike past the swing's reach at whatever
  comes, widen the totems' areas past it or raise only the Lightning
  casts the imbue holds back: Chain Lightning, Flame Shock, Lava Burst,
  Frost Shock, Elemental Alacrity, Searing Totem, Capacitor Totem,
  Totemic Mastery.
- Enhancement reaches past 28 only for a reason on the board: Earth
  Shock at a caster mid-cast, and the Maelstrom bolts. Maelstrom Weapon
  fills a counter of 3 on melee hits, lost 30 s after the last gain; at
  3 a 200% Nature bolt at Lightning Bolt's rank strikes a caster
  mid-cast within 60, else an elite or a boss. With neither, the counter
  stays full, and the bolt goes on a later melee hit that adds to it,
  once a caster casts or an elite or a boss is in reach. Maelstrom Rage
  (node 11) fires the same bolt.
- **Stormstrike**: every 8 s, 200% at an elite within 20 first, else the
  nearest. **Lava Lash**: every 6 s, 250% Fire at the nearest within 20,
  and 50% of it within 12 of its target.
- Strength of Earth Totem (+15% melee damage) and Flametongue Totem act
  on melee hits alone, so they need a melee attack. Flametongue follows
  the tower's own melee hits (the swing, Stormstrike, Lava Lash), each
  on its target; a wolf's bite does not set it off.
- **Searing Totem** starts Restoration: a 137% bolt every 1.5 s at the
  nearest within 50 from the Fire slot, beside the tower's own Lightning
  Bolt.
- Each ring clear kills a wave-1 forager (32 health) and a wave-1
  skeleton (38 health, Armor 25) in one rank-1 hit: Fire Nova deals 64
  (51 through the skeleton's Armor), the swing's cleave 64 (51), Chain
  Lightning's first jump 112 (89).

## Tree

- Elemental: nodes 1-6; Enhancement: 7-11; Restoration: 12-15; the root
  16 after any ultimate.
- Nodes 2, 3, 9, 10 and 13 open a card for the draft.
- Elemental Reach (node 4) adds 10 to every spell's range and readies
  the placeable 10 s sooner. Earth Shock reaches 60 without it, and 70
  with it. The bolts and heals the roster starts on its way in (from 50
  to 58 out) are in reach either way; the summons started beyond 60 are
  not, with it or without it, since on the roster they start beyond 70.

## Card text and ability rows

- The swing's row reads **Weapon Swing**, with the melee icon. While
  Windfury Weapon is owned, Lightning Bolt's card and its Rank cards read
  as Weapon Swing, since they raise it (`Content.cardLook`), and its face
  says the swing cleaves.
- Windfury Weapon's face reads the swing and its proc; its note says
  that Lightning Bolt stops and gives the health.

## Balance numbers

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh`) on its class windows: the rows read on i = 23001-23240
(the scripts on its first 120), the value picker's table learned from
1920 random runs on i = 21001-22920, the spread table from 1920 on
i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 7 (2.9%) |
| G2 value picker | value: table, spread table, mean | 94 (39.2%), 110 (45.8%), mean 42.5% |
| G3 themes | value with Chain Lightning, Windfury Weapon, Searing Totem forced | 94 (39.2%), 96 (40.0%), 46 (19.2%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11 |
| G5 scripts and rules, of 120 | elemental, enhancement, restoration, greedy, breadth | 0, 0, 0, 0, 5 |
| G6 no prescribed build | the value picker's 236 wins pooled | 231 distinct card sets (97.9%), mean Jaccard 0.37, 100% with two cards or more of another family |

- The class is placed: the mean of the two tables is within 35-45%, no
  starter forced reads over 50%, and the two tables lie 6.7 points
  apart.
- The Searing Totem opener reads 19.2%, under G3's floor of 20%, and
  above its two other clauses (G1 + 15, the best starter - 30). For
  this opener the floor is 15%, the class's `gate` test option
  (`floors = { [3] = 15 }`), and the tool's gate line reads pass under
  it: it opens the build the other two openers also reach
  (Earthbind, Mana Spring and Magma Totem are in at least 80% of the
  wins under every starter, and Searing Totem in the Chain Lightning
  opener's), with a weaker first card, and wins about one run in five
  where they win two in five.
- The value picker opens Chain Lightning in every run. Its wave picks
  match the starter family's script in 23.5% of the drafts (random:
  33.4%), and fall 26.6% in the starter's family, 45.4% in another
  family, 18.8% on neutral cards and 9.2% on kit Rank cards; the random
  picker's 42.7%, 32.4%, 14.6% and 10.3%.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 91.6%, 70.9%, 54.8%; random 89.7%, 74.2%, 63.2%; the value picker
  93.8%, 86.8%, 83.6%. The random picker's losses end on wave 11 at the
  median, the value picker's on 20.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

### Runs

`tools/balance.lua`'s pickers on i = 4001-4060 (60 seeds), not used to
tune:

| Picker | Wins | Losses by wave |
| --- | --- | --- |
| greedy | 0% | 11 (55), 12 (3), 13 (1), 14 (1) |
| random | 2% | 10 (1), 11 (31), 12 (4), 13 (2), 14 (2), 15 (9), 16 (1), 18 (1), 19 (3), 20 (5) |
| elemental | 0% | 11 (60) |
| enhancement | 0% | 11 (45), 12 (7), 13 (8) |
| restoration | 0% | 10 (2), 11 (52), 12 (4), 14 (1), 16 (1) |
| always Skip | 0% | 10 (1), 11 (59) |

- The greedy and always-Skip pickers take the first starter in card
  order, Chain Lightning. A family script takes its family's cards in
  card order, whatever they are worth, and loses nearly every run.
- What drafting is worth: a tower that skips every draft keeps a rank-I
  Lightning Bolt, Chain Lightning and Fire Nova. They hold the swarm,
  but its Skips heal nothing and Ras Frostwhisper leads wave 10 with
  2750 health and blows of 48: its health runs out on wave 11.
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  on wave 11, and the random picker wins 1 of the first 60, at most 9
  (`randomGate`).
- Boss alone (`tools/bossalone.lua`, keystone 7, 5 seeds), median ticks
  to kill Ramstein and Aku'mai: Elemental 1495 and 1418, Enhancement
  1552 and 1468, Restoration 2132 and 2080 (1.47 and 1.43 times the
  reference, inside its 1.5 spread). The margins against the boss's
  health: Elemental 1.95 and 2.20, Enhancement 2.62 and 2.76,
  Restoration 1.28 and 1.38. The boss-alone run is not tuned: it reads
  the tower's 1556 health against the end boss's damage.
- Feel (`tools/feel.lua`, the family pickers, 20 seeds, i = 1-20). The
  family pickers' runs end near wave 11; Enhancement is also read on
  the test-local tougher tower its feel gate plays (twice the health),
  whose runs go on to wave 18 on average:

| | Elemental | Enhancement | Enhancement, tougher tower | Restoration |
| --- | --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 62.7% | 97.9% | 97.2% | 78.0% |
| Ordinary deaths within 28 | 65.4% | 99.4% | 99.2% | 81.1% |
| Ticks with 3+ within 28 | 32.3% | 48.8% | 51.7% | 48.7% |
| Alive per tick: mean, max | 16.7, 74 | 18.8, 77 | 23.2, 105 | 18.3, 70 |
| Damage taken a run | 1572 | 2116 | 4215 | 1564 |
| Top sources | Chain Lightning 46%, Lightning Bolt 25%, Fire Nova 17%, Magma Totem 4%, Frost Shock 4% | Weapon Swing 54%, Fire Nova 29%, Lava Lash 7%, Lightning Shield 3%, Earth Shock 2% | Weapon Swing 47%, Fire Nova 30%, Lava Lash 12%, Lightning Shield 3%, Maelstrom Weapon 3% | Fire Nova 30%, Lightning Bolt 25%, Searing Totem 20%, Magma Totem 16%, Capacitor Totem 5% |

- The kit (Lightning Bolt, Earth Shock and Fire Nova) deals 43% of
  Elemental's damage, 31% of Enhancement's and 57% of Restoration's;
  Earth Shock's part is 2-3% in each, and under the imbue Lightning
  Bolt does not fire.
- Elemental holds the ranged limits with a far-death limit of 20%:
  Fire Nova clears its ring and Chain Lightning's jumps run through it,
  so most of its kills fall within 28, and on a roster that ends in
  contact the default 60% is out of its reach. Enhancement holds the
  melee limits with an alive-mean limit of 19 and a crowd limit of 35%:
  the swing's cleave and Fire Nova keep fewer enemies standing than the
  role's mean of 25. Its gate plays the tougher tower, since the board
  fills on the waves after 11, which the shipped tower's family runs do
  not reach (alive mean 18.8 there). Restoration has no feel gate: its
  totems fight from the tower and its Searing Totem reaches 50, which
  neither role's limits describe.
- Enhancement's damage is 63% MELEE, the swing and Lava Lash most of it;
  Fire Nova, its ring clear, deals 29%. Every strike it makes beyond 28
  at an enemy with no cast bar, elite frame or boss frame is a splash of
  the swing or Lava Lash, on an enemy within 12 of a target in reach:
  0.65 a run, at 31.5 at most (i = 4001-4040, 40 runs). The Maelstrom
  bolts' hits beyond 28 all land on a caster mid-cast, an elite or a
  boss, and so do Earth Shock's. Its kills beyond 28 are 0.6%.
- What Earth Shock stops, in share of the casts started (i = 4001-4040,
  40 runs a family): the 12 s cooldown is the limit for bolts, and reach
  for the summons started beyond 60.

| Casts started | Elemental | Enhancement | Restoration |
| --- | --- | --- | --- |
| Bolts, beyond 28 | 16.7% | 14.9% | 16.9% |
| Bolts, within 28 | 23.2% | 26.5% | 29.3% |
| Heals, beyond 28 / within 28 | 42.9% / 24.1% | 41.7% / 19.5% | 13.3% / 14.7% |
| Summons, 28 to 60 / within 28 | 53.3% / 63.2% | 44.0% / 53.8% | 43.1% / 69.6% |
| Summons started beyond 60 (stopped: none) | 63 of 127 | 63 of 139 | 67 of 141 |

## Departures from the 1.x spells

- **Chain Lightning** hits up to 16 enemies, 7% weaker a jump, for 135%
  every 5 s; the 1.x spell hits 3, 30% weaker a jump. With 3 targets
  Elemental would no longer carry the swarm's damage at the ring.
- **Fire Nova** is a kit spell at the tower, every family's ring clear,
  in the place of 1.x's Fire Nova Totem, which bursts once after a few
  seconds.
- **The swing cleaves**: 50% on the 5 enemies nearest its target. A 1.x
  weapon hits one; without the cleave the swing does not clear the ring
  every few seconds.
- **Windfury Weapon gives +35% tower health**, as Cat Form's starter
  gives the Druid's: Enhancement fights in contact with the whole
  swarm.
- **Earth Shock reaches 60**, the 1.x spell 20 yards: the roster casts
  from 50 and 58 on its way in, and at 50 it would miss every cast
  started at 58.

## Ids

The Shaman keeps its own small ids rather than an id block: abilities
1-39, statuses 1-3, buffs 1-5 and 7 (6 is the shared buff), counters 1-2,
wards 101-109, pet 201, kinds 20-30.

## Other departures from the common rules

- Its Elemental branch has six nodes; the other classes take five per
  branch.
- Lightning Shield's zaps answer hits on the tower: a retaliation card,
  left out of the boss-alone build.
