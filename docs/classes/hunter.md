# Hunter

The Hunter's class content (`Content/Hunter.lua`, strings in
`Locales/enUS_Hunter.lua`, tests in `tests/classes/hunter.lua`): a mail
tower that shoots. A steady Auto Shot at its core, Multi-Shot to clear
its ring and a wolf at its side, built into hawks, a hunting beast and
Kill Command (Beast Mastery), cast shots on the marked or toughest enemy
(Marksmanship), or traps thrown under the enemies and strikes at the wall
(Survival). It runs on the shared neutral cards and on the roster of the
Scourge and the murlocs (`Content/Roster.lua`) with its rules, every enemy
of which ends in contact with the tower. This page holds its kit, its
families, its tree, the numbers its balance rests on, and where the
content departs from the 1.x spells.

## Kit

- Unit 36; a rank-1 Auto Shot deals 95% of it (34). Tower 2700 health,
  Armor 40 (mail), five spell slots. The Hunter has no shield and no
  heal: every roster enemy reaches the tower and a hit costs at least 1
  health, so the health is what the waves wear down, and the wolf,
  Scatter Shot and the traps are its defence.
- **Auto Shot**, every family's base attack: 95% every 0.6 s at the
  nearest enemy within 70 that is not stunned, else the nearest. It is a
  ranged attack, never a melee hit, and sits on the tower's action lane,
  so it waits while Aimed Shot or Sniper Shot casts. With no enemy within
  70 the tower waits. It is the kit card 75, whose Rank cards the run
  drafts.
- **Multi-Shot**, every family's ring clear: every 6 s, 135% on the 3
  nearest enemies within 70, the ones at the wall first, on a cooldown of
  its own. It is the kit card 2643; its Rank cards raise it.
- **Scatter Shot**, the interrupt: every 12 s, the casting enemy within
  70 whose cast ends first takes 50%, loses its cast and is disoriented
  for 4 s, a stun that the next damage it takes breaks. The bolts and
  heals the roster starts on its way in (from 50 to 58 out) are in reach;
  a summoner casts where it stands.
- **Frost Trap**, the placeable, opened by the root node 16: a mine set
  within 90 every 45 s. It waits up to 60 s for an enemy within 6, then
  for 15 s every enemy within 16 of it is slowed 60% (a boss half as
  much).
- **The pet slot** (element Earth): a one-card slot whose card is a beast.
  The wolf of Call Pet (kit card 883) holds it from the start: 300 health
  and the tower's Armor, a 60% bite every 1 s at the enemy nearest to it
  within 30 of the tower. It guards the tower and holds no enemy on
  itself. Each beast's ward calls its one pet and calls it again 10 s
  after it falls. A beast starts at rank I and gains a rank every 3 waves
  it holds the slot, up to its card's top rank: the wolf stops at rank
  II, a drafted beast grows to IV. A beast card offers no Rank card.
  Replacing the beast sends the old pet off, puts the slot back at rank I
  and drops the training bound to the slot; the replaced card can be
  drafted again, the wolf's included (as a Rare card).
- **The Aspect slot** (element Air): Aspect of the Hawk or Aspect of the
  Monkey, one at a time.
- **Counter**: Mongoose Bite's charges (3 at most, emptied 10 s after the
  last gain).

### States the 1.x Hunter always has

- **The pet**: the 1.x Hunter fights beside a pet in every
  specialisation, so the wolf comes with the kit for every family, at the
  slot's rank II at most; a drafted beast replaces it.
- **Auto Shot** and **Multi-Shot** are the 1.x Hunter's baseline shots,
  in the kit for every family.
- **The Aspects** stay cards: in 1.x a Hunter holds one Aspect at a time
  and switches between them, a real choice (ranged damage or dodge).

## Families

| Family | Starter | Ring clear | Ultimate (node) |
| --- | --- | --- | --- |
| Beast Mastery | Summon Hawk | Multi-Shot | Bestial Wrath: for 20 s pets and hawks deal double and act 50% faster, the beast cannot die, and 2 hawks join (1) |
| Marksmanship | Aimed Shot | Multi-Shot | Rapid Fire: Auto Shot and the ranged attacks fire 3 times as fast for 15 s (6) |
| Survival | Explosive Trap | Multi-Shot; the Explosive burst at the wall | Wildfire Bomb: 550% Fire and a burn on every enemy, and every trap thrown again (11) |

- Each ring clear kills a wave-1 forager (32 health) and a wave-1
  skeleton (38 health, Armor 25) in one rank-1 hit: Multi-Shot deals 48
  (38 through the skeleton's Armor), the Explosive burst 54 (43).
- Every family is ranged: Auto Shot at 70 is its base attack. Survival
  adds strikes within 20 and traps under the enemies at the wall, a
  hybrid that the feel gates read as ranged (its melee strikes deal 6% of
  its damage, below).
- Bestial Wrath's hawks act at Summon Hawk's rank and Wildfire Bomb at
  Explosive Trap's. Ultimate hits deal 25% to a boss, and an ultimate buff
  gives a boss part of its boost (`docs/effects.md`).
- Every Hunter spell takes the default rank step: +35% of its rank-1
  power per rank.

### Beast Mastery

The beast's own attacks carry the class's beast tag, which Kill Command,
Frenzy, Focused Fire's gate and the training read; the hawks' carry the
pet tag only. "Pet" cards (Unleashed Fury, Ferocity, Bestial Wrath) raise
the beast and the hawks alike.

- **Summon Hawk** (starter): every 6 s a hawk dives for 189% on the
  marked enemy, else the nearest within 70, then fights for 6 s within 30
  of the tower, 49% every 0.75 s. One hawk at a time; enemies never
  attack it.
- **Kill Command**: every 6 s, the beast's next 4 hits within 6 s deal
  +150%.
- **Intimidation** (talent on the beast): every 20 s the beast's sure
  crit for 80% stuns for 3 s the casting enemy within 40 of it, else the
  enemy it fights. These bites carry the pet tag, not the beast tag.
- **Boar**, **Gorilla**, **Wind Serpent** (pet slot, Rare) and **Core
  Hound** (pet slot, Epic, node 3): beasts that hunt within 50 of the
  tower and walk to the casters first (the roster's spear throwers,
  oracles, banshees and summoners), else to the enemy nearest to them.
  - Boar: 105% gores that hold the enemy on the boar for 2 s, and a
    charge from 30 away every 5 s, 50% and a 1 s stun, a caster mid-cast
    first.
  - Gorilla: 75% smashes that hold, and every 5 s a 135% Nature stomp
    within 10 of it.
  - Wind Serpent: a 150% Nature breath every 1.5 s at range 30, with no
    hold, so enemies seldom strike it.
  - Core Hound: 75% bites that hold, and every 3 s a Lava Breath on 2
    enemies, 50% Fire and a burn that slows their casts by 25%.
- **Unleashed Fury**: +20% pet damage per pick, 3 picks. **Ferocity**:
  +10% pet crit chance per pick, 2 picks. **Focused Fire**: +8% damage per
  pick, 2 picks, offered while a beast holds the slot.
- **Training**, bound to the pet slot and offered while a beast holds it:
  Great Stamina (+25% beast health, 3 picks), Natural Armor (+20 beast
  Armor, 3 picks) and Growl (a taunt of 5 s on the enemies within 12 of
  the beast, every 5 s) defend; Bite (200% every 10 s), Claw (50% every
  1.5 s) and Dash (+40% beast speed) attack. A new beast starts
  untrained.
- Tree-gated: **Frenzy** (node 2), 20% of the beast's crits give it +30%
  haste for 8 s; **Core Hound** (node 3).

### Marksmanship

- **Aimed Shot** (starter): a 1.5 s cast, then 840% at the marked enemy,
  else the toughest within 70, every 6 s, on a cooldown of its own beside
  Multi-Shot's.
- **Arcane Shot**: 180% Arcane through all Armor, at the marked enemy,
  else the nearest, every 5 s.
- **Serpent Sting**: a Nature sting every 4 s on the toughest enemy within
  70 that lacks it.
- **Hunter's Mark**: marks the toughest enemy within 70; the mark lasts
  until it dies, one enemy at a time, and makes it take +20% damage from
  every Hunter hit and tick.
- **Volley**: every 15 s, a rain dropped on the densest cell within 70
  pulses 6 times, 1 s apart, for 55% Arcane within 12.
- **Concussive Shot**: every 12 s, the toughest enemy within 70 that is
  still walking is slowed 50% for 4 s. It deals no damage.
- **Aspect of the Hawk** (Aspect slot): +10% ranged damage.
  **Mortal Shots**: +30% crit damage for the ranged attacks.
- **Rapid Killing**: a kill, or the death of an enemy under Serpent
  Sting, gives the next shot (Aimed, Multi, Arcane or Sniper) +25%,
  within 20 s.
- **Barrage**: +15% per pick to Aimed Shot, Multi-Shot and Volley, and one
  more target per pick for Multi-Shot. 2 picks. **Hawk Eye**: +8 range per
  pick for the ranged attacks, and Multi-Shot's radius with them. 3
  picks.
- Tree-gated: **Lone Wolf** (node 7, pet slot), the pet sent off and +20%
  damage; **Sniper Shot** (node 8), a 2 s cast, then 900% at the
  farthest enemy within 99, every 15 s, and +15 range for the next 3
  shots within 10 s.

### Survival

The traps are thrown mines. Explosive Trap lands under the nearest enemy
that stands, at the wall once the swarm reaches it, else where the
nearest walking enemy will be in 1 s. Immolation Trap goes to the
toughest enemy within 70, ahead of it while it walks, under it once it
stands. A trap waits 20 s for an enemy within 4, then goes off; one of
each kind waits at a time.

- **Explosive Trap** (starter): every 8 s; 150% Fire within 12, and a
  burn of 10 ticks of 13.5% over 10 s.
- **Immolation Trap**: every 15 s; on the one enemy that set it off, a
  hit of 66.67% Fire, then a burn of 14 more ticks of 66.67% (1000% in
  all).
- **Freezing Trap**: every 15 s, under a casting enemy, else ahead of the
  toughest walking enemy, else under the toughest; it freezes the enemy
  that set it off for 10 s. The freeze stops a cast and breaks on the
  next damage; Auto Shot leaves a frozen enemy alone while another stands
  in reach.
- **Raptor Strike**: 290% at the nearest enemy within 20, every 5 s.
- **Lacerate**: a bleed over 21 s, every 10 s, on the nearest enemy within
  20 that lacks it.
- **Mongoose Bite**: +10% dodge; each dodged hit gives a charge (3 at
  most), and each charge bites the nearest enemy within 20 for 400%, one
  every 1 s.
- **Aspect of the Monkey** (Aspect slot, card name "Monkey Aspect"): +8%
  dodge.
- **Entrapment**: every trap hit roots its target for 5 s. It is offered
  with a fire trap: a Freezing Trap deals no hit.
- **Clever Traps**: +15% per pick to the fire traps' damage and to the
  frost traps' control and slow durations. 2 picks.
- **Survivalist's Discipline** (card name "Trap Discipline"): -40% trap
  cooldowns (+66.67% speed), the Frost Trap placeable included. One pick.
- Tree-gated: **Strider Kick** (node 12), 220% at the toughest enemy
  within 20, knocked back 30, every 10 s; **Lacerating Strikes** (node
  13), 40% of each Raptor Strike and Mongoose Bite hit bleeds again over
  21 s, offered with one of the two.

## Tree

The root and 5 nodes per branch.

| Id | Branch | Cost | Node | Effect |
| --- | --- | --- | --- | --- |
| 1 | Beast Mastery | 1 | Bestial Wrath | the ultimate, and its 2 hawks |
| 2 | Beast Mastery | 2 | Frenzy | opens the card |
| 3 | Beast Mastery | 2 | Core Hound | opens the card |
| 4 | Beast Mastery | 3 | Bestial Swiftness | the beast runs 30% faster and hunts 20 farther |
| 5 | Beast Mastery | 3 | Improved Wrath | Bestial Wrath and its hawks last 25% longer, and 2 more hawks |
| 6 | Marksmanship | 1 | Rapid Fire | the ultimate |
| 7 | Marksmanship | 2 | Lone Wolf | opens the card |
| 8 | Marksmanship | 2 | Sniper Shot | opens the card |
| 9 | Marksmanship | 3 | Improved Scatter Shot | Scatter Shot every 9 s |
| 10 | Marksmanship | 3 | Trueshot Aura | Rapid Fire lasts 20 s, and the pets and hawks act 3 times as fast with it |
| 11 | Survival | 1 | Wildfire Bomb | the ultimate, and every owned trap thrown again |
| 12 | Survival | 2 | Strider Kick | opens the card |
| 13 | Survival | 2 | Lacerating Strikes | opens the card |
| 14 | Survival | 3 | Entrapment Frost | the Frost Trap's slick also roots the enemies in it for 3 s, once per trap |
| 15 | Survival | 3 | Improved Wildfire | Wildfire Bomb's burn lasts 5 s longer |
| 16 | root | 2 | Frost Trap | the placeable, after any ultimate |

Each ultimate's own tag scopes the node that lengthens it (Improved Wrath,
Trueshot Aura, Improved Wildfire), so a duration bonus for one ultimate
never reaches another.

## Balance numbers

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh`) on its class windows: the rows read on i = 36001-36240
(the scripts on its first 120), the value picker's table learned from
1920 random runs on i = 37001-38920, the spread table from 1920 on
i = 39001-40920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 2 (0.8%) |
| G2 value picker | value: table, spread table, mean | 104 (43.3%), 93 (38.8%), mean 41.0% |
| G3 themes | value with Summon Hawk, Aimed Shot, Explosive Trap forced | 79 (32.9%), 60 (25.0%), 104 (43.3%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11 |
| G5 scripts and rules, of 120 | beast mastery, marksmanship, survival, greedy, breadth | 0, 0, 0, 0, 2 |
| G6 no prescribed build | the 243 wins of the value picker and the forced starters pooled | 241 distinct card sets (99.2%), mean Jaccard 0.39, 100% with two cards or more of another family |
| G7 forced starters | each at most 50% | 32.9%, 25.0%, 43.3% |

- The class is placed: the mean of the two tables is within 35-45%, no
  starter forced reads over 50%, and the two tables lie 4.6 points
  apart.
- The value picker opens Explosive Trap in every run, so its G2 row and
  the forced Explosive Trap row are the same runs. Its wave picks fall
  25.4% in the starter's family, 58.5% in another family, 13.1% on
  neutral cards and 2.9% on kit Rank cards; the random picker's 37.9%,
  48.4%, 10.2% and 3.5%.
- Explosive Trap and Growl are in at least 80% of the wins under every
  starter: the trap at the wall, and a beast that holds the wall's
  enemies on itself. Monkey Aspect joins them in the wins opened by
  Explosive Trap, Claw in those opened by Summon Hawk or Aimed Shot.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 96.0%, 79.5%, 63.9%; random 94.8%, 84.5%, 75.8%; the value picker
  96.5%, 88.9%, 83.9%. The random picker's losses end on wave 13 at the
  median, the value picker's on 19.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

### Runs

`tools/balance.lua`'s pickers on i = 4001-4060 (60 seeds), not used to
tune:

| Picker | Wins | Losses by wave |
| --- | --- | --- |
| greedy | 0% | 12 (28), 13 (18), 14 (6), 15 (4), 16 (3), 19 (1) |
| random | 2% | 11 (2), 12 (25), 13 (9), 14 (6), 15 (11), 16 (2), 17 (2), 18 (2) |
| beast mastery | 0% | 12 (24), 13 (17), 14 (5), 15 (10), 16 (2), 17 (1), 19 (1) |
| marksmanship | 0% | 11 (11), 12 (29), 13 (8), 14 (4), 15 (5), 17 (3) |
| survival | 0% | 12 (33), 13 (10), 14 (6), 15 (6), 16 (2), 17 (2), 20 (1) |
| always Skip | 0% | 11 (30), 12 (30) |

- The greedy and always-Skip pickers take the first starter in card
  order, Summon Hawk. A family script takes its family's cards in card
  order, whatever they are worth, and loses every run.
- What drafting is worth: a tower that skips every draft keeps a rank-I
  Auto Shot, Multi-Shot, Scatter Shot, the wolf and Summon Hawk. They
  hold the swarm on the first waves, but its Skips heal nothing and Ras
  Frostwhisper leads wave 10: always-Skip runs end on wave 11 or 12
  (53 on 11, 47 on 12 on i = 1-100).
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  and the random picker wins 0 of the first 60, at most 9
  (`randomGate`).
- Feel (`tools/feel.lua`, the family pickers, 20 seeds, i = 1-20):

| | Beast Mastery | Marksmanship | Survival |
| --- | --- | --- | --- |
| Wins, mean wave | 0%, 14.3 | 0%, 13.6 | 0%, 13.8 |
| Damage on ordinary enemies within 28 | 69.8% | 74.7% | 69.8% |
| Ordinary deaths beyond 28 | 26.0% | 19.3% | 26.5% |
| Ticks with 3+ within 28 | 47.4% | 62.5% | 45.0% |
| Alive per tick: mean, max | 21.9, 94 | 23.3, 111 | 19.6, 84 |
| Damage taken a run | 2754 | 2727 | 2754 |
| Top sources | Auto Shot 39%, the hawk's talons 16%, Multi-Shot 14%, the gorilla's smash 6%, the wolf 5% | Auto Shot 33%, Aimed Shot 19%, Multi-Shot 16%, the wolf 13%, Volley 8% | Auto Shot 40%, the Explosive burst 20%, Multi-Shot 13%, the wolf 10%, Mongoose Bite 4% |

- Every family's runs end near wave 14. Auto Shot and Multi-Shot deal
  about half of each family's damage; most bodies die within 28, where
  Multi-Shot clears the wall.
- Each family holds the ranged limits with a far-death limit at least
  10 points under its share above: 14% for Beast Mastery, 8% for
  Marksmanship and 15% for Survival. On a roster that ends in contact the
  default 60% is out of a ring-clearing kit's reach. Survival is a
  hybrid: its strikes reach 20 and its traps land at the wall, but Auto
  Shot at 70 stays its base attack and its melee strikes deal 5% of its
  damage, so its gate reads the ranged limits.
- What the kit stops, in share of the casts started (i = 4001-4040, 40
  runs a family): Scatter Shot's 12 s cooldown is its limit, since every
  cast the roster starts on its way in lies within 70.

| Casts started (a run) | Beast Mastery | Marksmanship | Survival |
| --- | --- | --- | --- |
| On the approach | 61.2 | 48.0 | 60.6 |
| In contact | 31.8 | 34.7 | 23.1 |
| Scatter Shot stops: approach / contact | 14.0% / 20.4% | 15.4% / 17.3% | 14.7% / 24.1% |
| The beast stops: approach / contact | 0.6% / 2.6% | 0.0% / 0.3% | 0.2% / 1.0% |
| Freezing Trap stops: approach / contact | 0.0% / 0.0% | 0.2% / 0.1% | 1.0% / 1.5% |
| Scatter Shots a run | 15.0 | 13.4 | 14.4 |

- From wave 3 on (the same runs), Multi-Shot fires every 120 ticks (6 s)
  at the median and the 90th percentile with an enemy within 28, in
  every family. In Survival the Explosive burst comes every 160 ticks
  (its 8 s cooldown) at the median and the 90th percentile, and every 96
  (4.8 s) once Trap Discipline is owned; the pooled median of the two,
  145 on these runs, moves with how many runs draft Trap Discipline.

## Departures from the 1.x spells

- **Multi-Shot** is a kit spell for every family, the ring clear, every
  6 s on a cooldown of its own. The 1.x spell comes every 10 s, and the
  Forever client's Aimed Shot shares its cooldown with Multi-Shot: a
  shared or 10 s cooldown would leave the wall standing longer than the
  3-9 s a ring clear allows once Aimed Shot is owned, while the separate
  6 s one clears it every 120 ticks at the median from wave 3 on, in
  every family (Runs, above). It keeps the 1.x spell's 3 targets: at 6
  or 10 targets (a probe at 3000 health, the family pickers, 20 seeds) the board's alive mean stays near 22 while the family
  scripts win 5-10% and 10-35% instead of none: a stronger kit lifts the
  runs that draft nothing.
- **Explosive Trap** is thrown under the nearest enemy that stands, the
  wall once the swarm reaches it: the 1.x trap lies at the Hunter's
  feet. A tower cannot walk to the enemy, so its traps are thrown. Its
  burst is Survival's second ring clear, every 160 ticks from wave 3 on
  (96 with Trap Discipline; Balance numbers).
- **Scatter Shot** comes every 12 s rather than every 30 s, so the
  interrupt answers casts in every wave; Improved Scatter Shot (node 9)
  brings it to 9 s.
- **Intimidation** is a talent on the beast (an interrupt with a fallback
  bite) rather than a spell: the stun comes from the beast, at a caster
  within 40 of it, else at the enemy it fights.
- **Hunting**: a drafted beast walks to the nearest caster within its
  leash first, else to the enemy nearest to it; its abilities pick their
  targets within their own range of it.
- **Auto Shot** gets Rank cards like every base attack, though the game's
  Auto Shot has no ranks.
- **Aimed Shot and Sniper Shot** cast on the tower's action lane: Auto
  Shot waits for them, and the hit lands as the cast starts.
- **Rapid Fire** hastes Auto Shot and the ranged attacks only, not Summon
  Hawk; Trueshot Aura carries the pets and hawks.
- **Focused Fire** is +8% damage at all times, offered while a beast
  holds the slot, rather than "while the pet lives": a fallen beast is
  back within 10 s.
- **Lacerating Strikes** bleeds from Raptor Strike and Mongoose Bite
  hits: 40% of each hit's damage before Armor goes into one bleed pool per
  enemy.
- **The pet slot**: each beast is a slot card whose ward refills its pet;
  growth (a rank every 3 waves) stands for the pet's level. The starting
  wolf stops at rank II, so a run that never drafts a beast does not grow
  a rank-IV pet for free. The beasts are fixed by kind rather than tamed.
- **Training** is bound to the beast that holds the slot: a new beast
  starts untrained, and the training can be drafted again. The ids are
  the pet trainer's rank-1 spells; the values are sized for the game
  rather than read from the trainer's ranks.
- **Lone Wolf** is a card of the pet slot that sends the pet off, rather
  than a talent that excludes the pet cards; taking a beast back ends it.
- **Mongoose Bite** keeps the dodge charges, spent one bite at a time.
- **Boar**: "stun on arrival" is a charge every 5 s from 30 away.
- **Summon Hawk**'s hawk lasts until the next is summoned, one at a time,
  and its dive takes the marked enemy, else the nearest: the tower has no
  current target to share.
- **Hunter's Mark** raises the damage the marked enemy takes from every
  Hunter source by 20%, rather than the ranged attack power of its
  attackers.
- **Concussive Shot** dazes the toughest walking enemy, so the slow lands
  on what is still coming in; a boss takes half the slow.
- **Sniper Shot** reaches 99 rather than range + 40: no range reaches the
  spawn ring at 100.
- **Immolation Trap**'s first tick lands as the trap's hit, which lays
  the burn, so Entrapment roots the enemy that set it off.
- **Survivalist's Discipline** is the Forever talent's -40% on the trap
  cooldowns, in one pick.
- **Strider Kick** on a boss moves nothing; the kick still stops a cast.
- **Improved Scatter Shot** fills the Marksmanship node 9 with a shorter
  Scatter Shot cooldown; **Entrapment Frost** fills the Survival node 14.
- **Aspect of the Beast** is left out: Aspect of the Hawk and Aspect of
  the Monkey hold the Aspect slot. **Deterrence** is dropped with the tree
  trim (5 nodes per branch).

## Borrowed from later expansions

- **Wildfire Bomb** (the Survival ultimate) has no 1.x counterpart: the
  Survival talents hold no 1.x spell that acts on the whole field, and
  each family needs one.
- **Rapid Fire**'s triple pace and **Trueshot Aura** as a pet haste follow
  the ultimate template: each ultimate is a short window of a family's
  core.
- **Summon Hawk**, **Kill Command**, **Lone Wolf**, **Rapid Killing**,
  **Sniper Shot**, **Strider Kick**, **Lacerate**, **Lacerating Strikes**,
  **Focused Fire**, **Survivalist's Discipline** and the Core Hound are
  the Forever client's own spells and talents, not later expansions'.

## Statuses on one enemy

Hunter's Mark, Serpent Sting, Explosive Trap's burn, Immolation Trap's
burn, Lacerate and Lacerating Strikes' pool can all sit on one enemy (a
Core Hound's Lava Breath or Wildfire Bomb's burn as well, for short
spells): the mark is kept, so an eviction takes a burn that ends first,
never the mark.
