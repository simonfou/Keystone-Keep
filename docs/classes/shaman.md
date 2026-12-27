# Shaman

The Shaman's class content (`Content/Shaman.lua`, strings in
`Locales/enUS_Shaman.lua`, tests in `tests/classes/shaman.lua`): a mail
tower that casts Lightning Bolt and clears its ring with Fire Nova, and
builds on one of three starters: Chain Lightning through the swarm, a
Windfury-imbued weapon that fights in contact, or totems. It runs on the
shared neutral cards and on the roster of the murlocs, the Scourge, the
Defias, the gnolls and kobolds, the ogres and the demons, two families a
run (`Content/Roster.lua`) with its rules, every enemy of which ends in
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
  never stops those.
- **Fire Nova**: every 9 s, 72% Fire to every enemy within 20 of the
  tower, where its totems stand: the ring clear of every family from the
  first wave. It is the kit card 408341; its Rank cards raise it and
  Totemic Recall's burst.
- Stoneclaw Totem is the placeable, opened by the root node 16: a totem
  of 25% of the tower's health for 15 s, every 120 s, that taunts the
  enemies within 30 for 15 s, every 2 s.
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
- Each ring clear kills a wave-1 forager (28 health at +1) and a
  wave-1 skeleton (34 health, Armor 25) in one rank-1 hit: Fire Nova deals 64
  (51 through the skeleton's Armor), the swing's cleave 64 (51), Chain
  Lightning's first jump 112 (89).

## Tree

- Elemental: nodes 1-6; Enhancement: 7-11; Restoration: 12-15; the root
  16 after any ultimate.
- Nodes 2 (Lava Surge), 3 (Elemental Mastery), 9 (Feral Spirit: two
  wolves for 15 s, every 135 s), 10 (Stormstrike Reset: each extra swing
  of Windfury has 10% to make Stormstrike ready; offered only to a run
  that owns Stormstrike and the Windfury swing) and 13 (Mana Tide
  Totem) open a card for the draft.
- Elemental Reach (node 4) adds 10 to every spell's range and readies
  the placeable 40 s sooner. Earth Shock reaches 60 without it, and 70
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

These readings were taken before keystone 1 was eased to 90% of the
ladder's enemy strength (rules version 44) and are held to the ladder's
limits. The nine classes' readings on the eased level are in
[classes.md](../classes.md#the-balance-gate).

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh shaman <outdir>`) on its default windows: the rows read on
i = 23001-23240 (the scripts on its first 120), the value picker's table
learned from 1920 random runs on i = 21001-22920, the spread table from
1920 on i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 6 (2.5%) |
| G2 value picker | value: table, spread table, mean | 89 (37.1%), 107 (44.6%), mean 40.8% |
| G3 themes | value with Chain Lightning, Windfury Weapon, Searing Totem forced | 89 (37.1%), 88 (36.7%), 37 (15.4%): FAIL |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11 |
| G5 scripts and rules, of 120 | elemental, enhancement, restoration, greedy, breadth | 0, 0, 0, 0, 3 |
| G6 no prescribed build | the 214 wins of the value picker and the forced starters pooled | 212 distinct card sets (99.1%), mean Jaccard 0.38, 100% with two cards or more of another family |
| G7 forced starters | each at most 50% | 37.1%, 36.7%, 15.4% |

- G3 fails on these windows: the Searing Totem opener reads 15.4%, over
  its own floor of 15% but under G1 + 15 (17.5%), and the gate prints
  "FAIL G3". Every other row passes, and the two tables lie 7.5 points
  apart. G8 prints "not read": 53 to 66 runs a threat.
- G3's floor is 20% for the other two openers. For this opener the
  floor is 15%, the class's `gate` test option (`floors = { [3] = 15 }`);
  G1 + 15 and the best starter - 30 still hold it. It opens the build
  the other two openers also reach (Earthbind, Mana Spring and Magma
  Totem are in at least 80% of the wins under every starter), with a
  weaker first card: on these windows it wins 15.4% where they win 37.1%
  and 36.7%.
- The value picker opens Chain Lightning in every run. Its wave picks
  match the starter family's script in 19.4% of the drafts (random:
  33.6%), and fall 23.6% in the starter's family, 47.9% in another
  family, 18.3% on neutral cards and 10.3% on kit Rank cards; the random
  picker's 42.7%, 32.0%, 14.6% and 10.6%.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 91.4%, 67.6%, 51.1%; random 89.6%, 73.3%, 62.0%; the value picker
  93.7%, 84.9%, 81.5%. The random picker's losses end on wave 11 at the
  median, the value picker's on 20.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

**Placement.** The class is placed on the wide windows
([classes.md](../classes.md#the-balance-gate)), `tools/gate.sh shaman
<outdir> report=101001 n=1920 learn=103001 runs=3840 spread=107001`.
Wins of 1920: the value picker 795 (41.4%) with its table and 853
(44.4%) with the spread table, a mean of 42.9%; Chain Lightning,
Windfury Weapon and Searing Totem forced 795 (41.4%), 637 (33.2%) and
344 (17.9%: under the 20% the other openers keep, over its own floor of
15%). G8, the value picker on both tables
by run threat: Swarms 43.2%, Casters 36.6%, Zombies 53.5%, Brutes
38.2%. G6 fails there: 1666 distinct card sets in the 1776 wins pooled
(93.8%, under 95%), and the gate prints "FAIL G6". The second report
window (`report=161001`, the same tables) reads a mean of 42.5%, Searing
Totem forced 16.7% (over its floor of 15% again), Swarms 47.5% and
Brutes 35.1%, and G6 fails there
too (1596 of 1716, 93.0%). Every other row passes on both.

### Runs

`tools/balance.lua`'s pickers on i = 4001-4060 (60 seeds), not used to
tune:

| Picker | Wins | Losses by wave |
| --- | --- | --- |
| greedy | 0% | 11 (53), 12 (4), 14 (2), 15 (1) |
| random | 2% | 10 (1), 11 (31), 12 (4), 13 (3), 14 (3), 15 (6), 16 (3), 17 (4), 19 (1), 20 (3) |
| elemental | 0% | 11 (56), 12 (1), 13 (2), 14 (1) |
| enhancement | 0% | 11 (46), 12 (11), 13 (3) |
| restoration | 0% | 10 (6), 11 (49), 12 (3), 13 (1), 15 (1) |
| always Skip | 0% | 10 (1), 11 (59) |

- The greedy and always-Skip pickers take the first starter in card
  order, Chain Lightning. A family script takes its family's cards in
  card order, whatever they are worth, and loses every run.
- What drafting is worth: a tower that skips every draft keeps a rank-I
  Lightning Bolt, Chain Lightning and Fire Nova. They hold the swarm,
  but its Skips heal nothing and Ras Frostwhisper (Gilnid where the
  Defias hold the heavy half, Hamhock where the ogres do, Lord
  Banehollow where the demons do) leads wave 10 with 4400 health and
  blows of 76: its health runs out on wave 11 in 59 of the 60 runs.
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  on wave 11, and the random picker wins 8 of the first 60, at most 21
  (`randomGate`).
- Boss alone (`tools/bossalone.lua shaman`, keystone 5, 5 seeds), median
  ticks to kill a heavy end boss (Ramstein, Captain Greenskin, King
  Gordok or Lord Kazzak) and a light one (Aku'mai, Edwin VanCleef or
  Hogger), the same against each boss of a slot: Elemental 952 and 930,
  Enhancement 1071 and 1037, Restoration 1382 and 1302 (x0.89 to x1.29
  the roster's references of 1071 and 1037 ticks; none past x1.5). The
  margins against the real tower: Elemental 6.65 and 5.72, Enhancement
  7.29 and 6.91, Restoration 3.56 and 3.47. The boss-alone run is not
  tuned: it reads the tower's 1556 health against the end boss's damage.
- Feel (`tools/feel.lua`, the family pickers, 20 seeds, i = 1-20). The
  family pickers' runs end near wave 11; Enhancement is also read on
  the test-local tougher tower its feel gate plays (twice the health),
  whose runs win 5 of the 20 (the tool's line on that copy gives the
  first four rows and its wins):

| | Elemental | Enhancement | Enhancement, tougher tower | Restoration |
| --- | --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 63.8% | 96.9% | 96.7% | 78.6% |
| Ordinary deaths within 28 | 67.6% | 99.4% | 99.1% | 82.1% |
| Ticks with 3+ within 28 | 33.2% | 44.2% | 47.5% | 45.6% |
| Alive per tick: mean, max | 16.7, 89 | 18.0, 89 | 22.3, 109 | 17.7, 73 |
| Damage taken a run | 1572 | 2116 | | 1564 |
| Top sources | Chain Lightning 46%, Lightning Bolt 25%, Fire Nova 17%, Frost Shock 3%, Earth Shock 3% | Weapon Swing 50%, Fire Nova 31%, Lava Lash 8%, Earth Shock 3%, Lightning Shield 3% | | Fire Nova 31%, Lightning Bolt 24%, Searing Totem 21%, Magma Totem 14%, Capacitor Totem 4% |

- The kit's Lightning Bolt and Fire Nova deal 42% of Elemental's damage
  and 56% of Restoration's, and Fire Nova 30.5% of Enhancement's: under
  the imbue Lightning Bolt does not fire. Earth Shock deals 2.7% of
  Elemental's and 3.1% of Enhancement's.
- Elemental holds the ranged limits with a far-death limit of 20%:
  Fire Nova clears its ring and Chain Lightning's jumps run through it,
  so most of its kills fall within 28, and on a roster that ends in
  contact the default 60% is out of its reach. Enhancement holds the
  melee limits with an alive-mean limit of 19 and a crowd limit of 35%:
  the swing's cleave and Fire Nova keep fewer enemies standing than the
  role's mean of 25. Its gate plays the tougher tower, since the board
  fills on the waves after 11, which the shipped tower's family runs do
  not reach (alive mean 18.0 there). On the gates' own seeds
  (`tools/feel.lua shaman family1,family2 1 gate`) Elemental's ordinary
  deaths beyond 28 read 29.7%, and the tougher tower's alive mean 22.8
  and crowd share 47.3%. Restoration has no feel gate: its totems fight
  from the tower and its Searing Totem reaches 50, which neither role's
  limits describe.
- Enhancement's damage is 60.5% MELEE, the swing and Lava Lash most of
  it; Fire Nova, its ring clear, deals 30.5%. Its melee strikes take
  targets within 20, and the swing's and Lava Lash's splashes reach 12
  past their target, so a strike beyond 28 is such a splash; Earth Shock
  strikes only a caster mid-cast, and the Maelstrom bolts beyond 28 land
  on a caster mid-cast, an elite or a boss (a class test holds it). Its
  ordinary kills beyond 28 are 0.6% on the 20 seeds above.

- Enemy casts and what stops them (`tools/feel.lua shaman
  family1,family2,family3 1 20`: i = 1-20, 20 runs a family). A cast
  counts where its caster stood when it began. Interrupted: stopped by
  an Interrupt ability (Earth Shock); stopped otherwise: by a stun, a
  knock or a lockout, or a bolt out of reach when it resolves.

| Casts | Elemental | Enhancement | Restoration |
| --- | --- | --- | --- |
| Started a run | 50.4 | 56.6 | 49.6 |
| Interrupted | 19.3% | 18.9% | 20.6% |
| Stopped otherwise | 0.0% | 0.0% | 0.5% |
| Bolts interrupted, within 28 / 28 to 60 | 21.4% / 18.5% | 18.6% / 18.0% | 26.2% / 19.1% |
| Heals interrupted, within 28 / 28 to 60 | 18.2% / 36.4% | 35.0% / 50.0% | 11.1% / 28.6% |
| Summons interrupted, within 28 / 28 to 60 | 66.7% / 32.1% | 46.2% / 33.3% | 50.0% / 40.7% |
| Summons started beyond 60, a run | 1.9, none interrupted | 1.6, none interrupted | 1.6, none interrupted |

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

- Its Elemental branch has six nodes and its Restoration branch four;
  the other classes take five per branch.
- Lightning Shield's zaps answer hits on the tower: a retaliation card,
  left out of the boss-alone build.
