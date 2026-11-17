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

- Unit 36; a rank-1 Auto Shot deals 95% of it (34). Tower 2900 health,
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

- **Summon Hawk** (starter): every 6 s a hawk dives for 135% on the
  marked enemy, else the nearest within 70, then fights for 6 s within 30
  of the tower, 35% every 0.75 s. One hawk at a time; enemies never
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

BALANCE_BLOCK

## Departures from the 1.x spells

- **Multi-Shot** is a kit spell for every family, the ring clear, on a
  cooldown of its own beside Aimed Shot's, as in 1.x. It keeps the 1.x
  spell's 3 targets: at 6 or 10 targets (3000 health, the family pickers,
  20 seeds) the board's alive mean stays near 22 while the family
  scripts win 5-10% and 10-35% instead of none: a stronger kit lifts the
  runs that draft nothing.
- **Explosive Trap** is thrown under the nearest enemy that stands, the
  wall once the swarm reaches it: the 1.x trap lies at the Hunter's
  feet. A tower cannot walk to the enemy, so its traps are thrown.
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
