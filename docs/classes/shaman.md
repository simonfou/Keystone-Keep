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

- Unit 90: one rank-1 Lightning Bolt. Tower 2550 health, Armor 50
  (mail, between the Druid's leather and the Warrior's plate), three
  spell slots. Every roster enemy reaches the tower and a hit costs at
  least 1 health, so the health is what the waves wear down.
- **Base attacks.** Elemental and Restoration cast **Lightning Bolt**:
  100% Nature at the nearest enemy within 60 every 1.5 s, the kit card
  403, whose Rank cards the run drafts. Enhancement's is the swing that
  Windfury Weapon brings (below). With the weapon imbued, Lightning Bolt
  waits for the rest of the run, and with no enemy within 20 an
  Enhancement tower waits.
- **Earth Shock**: every 12 s, the casting enemy within 60, its cast
  stopped and the caster locked out 2 s, then a 120% Nature hit. It
  fires only at a caster mid-cast. The bolts and heals the roster starts
  on its way in (from 50 to 58 out) are in reach. A summoner casts where
  it stands, and its summons started beyond 60 are not: Earth Shock
  never stops those (shares under Balance numbers).
- **Fire Nova**: every 9 s, 80% Fire to every enemy within 20 of the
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

- **Chain Lightning**: every 5 s, 150% at the nearest within 60, then up
  to 15 jumps, each to the nearest enemy not hit yet within 20, each 7%
  weaker than the one before. The starter carries Elemental's damage
  through the swarm.
- **Windfury Weapon** imbues the weapon as the first enemy comes, for
  the run (the tower's state badge shows it): the swing: 120% Physical
  at the nearest within 20 every 2.5 s, and 50% of it on the 5 enemies
  nearest its target within 12, at Lightning Bolt's rank, so the kit
  card's Rank cards raise it. 20% of swings add 2 extra swings, each at
  120% of the swing's power (144% at rank I). The card gives +35% tower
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
  stays full and the next melee hit fires it. Maelstrom Rage (node 11)
  fires the same bolt.
- **Stormstrike**: every 8 s, 200% at an elite within 20 first, else the
  nearest. **Lava Lash**: every 6 s, 250% Fire at the nearest within 20,
  and 50% of it within 12 of its target.
- Strength of Earth Totem (+15% melee damage) and Flametongue Totem act
  on melee hits alone, so they need a melee attack. Flametongue follows
  the tower's own melee hits (the swing, Stormstrike, Lava Lash), each
  on its target; a wolf's bite does not set it off.
- **Searing Totem** starts Restoration: a 70% bolt every 1.5 s at the
  nearest within 50 from the Fire slot, beside the tower's own Lightning
  Bolt.

## Tree

- Elemental: nodes 1-6; Enhancement: 7-11; Restoration: 12-15; the root
  16 after any ultimate.
- Nodes 2, 3, 9, 10 and 13 open a card for the draft.
- Elemental Reach (node 4) adds 10 to every spell's range and readies
  the placeable 10 s sooner. Earth Shock reaches 60 without it, and 70
  with it, past where any roster enemy starts a cast.

## Card text and ability rows

- The swing's row reads **Weapon Swing**, with the melee icon. While
  Windfury Weapon is owned, Lightning Bolt's card and its Rank cards read
  as Weapon Swing, since they raise it (`Content.cardLook`), and its face
  says the swing cleaves.
- Windfury Weapon's face reads the swing and its proc; its note says
  that Lightning Bolt stops and gives the health.

## Balance numbers

No tree nodes, keystone 1, on the roster. Win rates from
`tools/balance.lua`'s pickers (seed i = 1000 + 7919 i): 60 seeds
(i = 2001 to 2060) and, for the families, the 240 seeds i = 2001 to
2240; feel from `tools/feel.lua` (20 seeds, i = 1 to 20); boss alone from
`tools/bossalone.lua`:

| Picker | Wins, i = 2001-2060 | Wins, i = 2001-2240 | Losses by wave, i = 2001-2060 |
| --- | --- | --- | --- |
| greedy | 60% | | 19 (4), 20 (20) |
| random | 80% | | 14 (1), 16 (1), 18 (3), 19 (1), 20 (6) |
| elemental | 47% | 52% | 18 (2), 19 (9), 20 (21) |
| enhancement | 62% | 61% | 18 (1), 19 (10), 20 (12) |
| restoration | 57% | 57% | 15 (1), 18 (3), 19 (8), 20 (14) |
| always Skip | 0% | | 13 (23), 14 (20), 15 (17) |

- The greedy and always-Skip pickers take the first starter in card
  order, Chain Lightning.
- What drafting is worth: a tower that skips every draft keeps a rank-I
  Lightning Bolt, Chain Lightning and Fire Nova. They hold the swarm, but
  Ras Frostwhisper (wave 10) and the waves after him wear the tower down.
- The random picker wins more often than any family picker: the family
  pickers take only their family's cards, and leave totem slots empty
  that the random picker fills.
- Keystones 5 and 9 (i = 2001-2060, no gate): the family pickers win no
  run, the greedy picker 1 of 60 and the random picker 6 of 60 at
  keystone 5; the runs end around waves 13 to 14 at keystone 5 and wave
  11 at keystone 9.
- Boss alone (`tools/bossalone.lua`, keystone 7, 5 seeds), median ticks
  to kill Ramstein and Aku'mai: Elemental 1263 and 1187, Enhancement
  1455 and 1418, Restoration 2341 and 2286, which is 1.6 times the
  reference and outside its 1.5 spread: a flag, not a gate. Its margin
  against the boss's health is 2.1 and 2.3, Elemental's 4.7 and 5.1.
- Feel (`tools/feel.lua`, the family pickers):

| | Elemental | Enhancement | Restoration |
| --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 67.7% | 96.8% | 72.5% |
| Ordinary deaths within 28 | 70.0% | 98.6% | 76.2% |
| Ticks with 3+ within 28 | 36.3% | 49.2% | 37.3% |
| Alive per tick: mean, max | 21.1, 105 | 23.7, 107 | 21.5, 106 |
| Damage taken a run | 2352 | 3188 | 2205 |
| Top sources | Chain Lightning 43%, Lightning Bolt 23%, Fire Nova 19%, Lava Burst 5%, Frost Shock 4% | Weapon Swing 42%, Fire Nova 30%, Lava Lash 10%, Lightning Shield 5%, Maelstrom Weapon 4% | Magma Totem 28%, Fire Nova 23%, Lightning Bolt 23%, Searing Totem 10%, Capacitor Totem 9% |

- Elemental holds the ranged limits with a far-death limit of 20%:
  Fire Nova clears its ring and Chain Lightning's jumps run through it,
  so most of its kills fall within 28, and on a roster that ends in
  contact the default 60% is out of its reach. Enhancement holds the
  melee limits with an alive-mean limit of 19 and a crowd limit of 35%:
  the swing's cleave and Fire Nova keep fewer enemies standing than the
  role's mean of 25. Restoration has no feel gate: its totems fight from
  the tower and its Searing Totem reaches 50, which neither role's limits
  describe.
- Enhancement's damage is 54% MELEE, the swing and Lava Lash most of it;
  Fire Nova, its ring clear, deals 30%. Its kills beyond 28 (1.4%) come
  from Earth Shock and the Maelstrom bolts.
- On the seeds i = 2001-2060 the gates hold as well: Elemental's share
  of kills beyond 28 is 28.2%, Enhancement's alive mean 23.8 and its
  crowd share 49.3%.

## Departures from the 1.x spells

- **Chain Lightning** hits up to 16 enemies, 7% weaker a jump, for 150%
  every 5 s; the 1.x spell hits 3, 30% weaker a jump. With 3 targets
  Elemental is the swarm's damage at the ring no longer: on tuning seeds
  it won no run at keystone 1.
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
  from 50 and 58 on its way in. At 50 it misses every cast started at
  58, and Elemental's wins fall by 7 points on tuning seeds.

## Ids

The Shaman keeps its own small ids rather than an id block: abilities
1-39, statuses 1-3, buffs 1-5 and 7 (6 is the shared buff), counters 1-2,
wards 101-109, pet 201, kinds 20-30.

## Other departures from the common rules

- Its Elemental branch has six nodes; the other classes take five per
  branch.
- Lightning Shield's zaps answer hits on the tower: a retaliation card,
  left out of the boss-alone build.
