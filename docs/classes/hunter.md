# Hunter

The Hunter's class content (`Content/Hunter.lua`, strings in
`Locales/enUS_Hunter.lua`, tests in `tests/classes/hunter.lua`): a mail
tower that shoots. A steady Auto Shot at its core and a beast at its side,
built into hawks, a trained pet and Kill Command (Beast Mastery), cast
shots on the marked or toughest enemy (Marksmanship), or traps thrown on
the enemies' paths and melee strikes at the wall (Survival). This page
holds its kit, its three families, its tree, the numbers its balance
rests on, and where the content departs from the 1.x spells or
simplifies them.

## Kit

- Unit 36: one rank-1 Auto Shot. Ids from block 3.
- **Tower**: 1000 health, Armor 40: the mail tower. The Hunter has no
  shield and no heal; its defence is the wolf at the wall, Scatter Shot,
  Freezing Trap and the Frost Trap's slow.
- **Auto Shot**, the base attack: 95% every 12 ticks at the nearest enemy
  within 70 that is not stunned (else the nearest). It is a ranged attack,
  never a melee hit. It sits on the tower's action lane, so it waits while
  Aimed Shot or Sniper Shot casts. It is the kit card 75: the run owns it
  from the start and drafts its Rank cards.
- **Scatter Shot**, the interrupt: every 240 ticks, the casting enemy
  within 70 whose cast ends first takes 50%, loses its cast and is
  disoriented for 80 ticks, a stun that the next damage it takes breaks.
- **Frost Trap**, the placeable, opened by the root node 16: a mine set
  within 90 every 900 ticks. It waits up to 1200 ticks for an enemy within
  6, then for 300 ticks every enemy within 16 of it is slowed 60% (an
  enemy that leaves recovers within 5 ticks; a boss is slowed half as
  much).
- **The pet slot** (element Earth): a one-card slot whose card is a beast.
  The wolf of Call Pet (kit card 883) holds it from the start. Each beast's
  ward calls its one pet and calls it again 200 ticks after it falls. A
  beast starts at rank I and gains a rank every 3 waves it holds the slot,
  up to its card's `maxRank`: the wolf stops at rank II, a drafted beast
  grows to IV. A beast card offers no Rank card. Replacing the beast sends
  the old pet off, puts the slot back at rank I and drops the training
  bound to the slot; the replaced card can be drafted again, the wolf's
  included (as a Rare card).
- **The Aspect slot** (element Air): Aspect of the Hawk or Aspect of the
  Monkey, one at a time.
- **Slots**: five spell slots.
- **Counter**: Mongoose Bite's charges (3 at most, emptied 200 ticks after
  the last gain).
- **Action lane**: Auto Shot, Aimed Shot (30 ticks) and Sniper Shot (40
  ticks). A ready Aimed Shot goes before a ready Sniper Shot.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Beast Mastery | Summon Hawk | Bestial Wrath: for 20 s pets and hawks deal double and act 50% faster, the beast cannot die, and 2 hawks join (1) |
| Marksmanship | Aimed Shot | Rapid Fire: Auto Shot and the ranged attacks fire 3 times as fast for 15 s (6) |
| Survival | Explosive Trap | Wildfire Bomb: 550% Fire and a 270% burn on every enemy, and every trap thrown again (11) |

Bestial Wrath's hawks act at Summon Hawk's rank and Wildfire Bomb at
Explosive Trap's. Ultimate hits deal 25% to a boss, and an ultimate buff
gives a boss part of its boost (`docs/effects.md`).

Every Hunter spell takes the default rank step: +35% of its rank-1 power
per rank.

### Beast Mastery

The beast's own attacks carry the class's beast tag, which Kill Command,
Frenzy, Focused Fire's gate and the training read; the hawks' carry the
pet tag only. "Pet" cards (Unleashed Fury, Ferocity, Bestial Wrath) raise
the beast and the hawks alike.

- **Call Pet** (kit, pet slot): the wolf, 300 health and the tower's
  Armor, which bites for 60% every 20 ticks the enemy nearest to it within
  30 of the tower. It guards the tower and holds no enemy on itself.
- **Summon Hawk** (starter): every 120 ticks a hawk dives for 135% on the
  marked enemy, else on an enemy that stopped at range, else the nearest
  within 70, then fights for 120 ticks within 30 of the tower, 35% every 15
  ticks. One hawk at a time; enemies never attack it.
- **Kill Command**: every 120 ticks, the beast's next 4 hits within 120
  ticks deal +150%.
- **Intimidation** (talent on the beast): every 400 ticks the beast's sure
  crit for 80% stuns for 60 ticks the casting enemy within 40 of it, else
  the enemy it fights. These bites carry the pet tag, not the beast tag:
  Unleashed Fury and Ferocity raise them, Kill Command and Frenzy do not
  hear them.
- **Boar**, **Gorilla**, **Wind Serpent** (pet slot, Rare) and **Core
  Hound** (pet slot, Epic, node 3): beasts that hunt within 50 of the
  tower, as far as the casters and archers stand, and walk to the archers
  and casters first.
  - Boar: 105% gores that hold the enemy on the boar 40 phases, and a
    charge from 30 away every 100 ticks, 50% and a 20-tick stun, a caster
    first.
  - Gorilla: 75% smashes that hold, and every 100 ticks a 135% Nature
    stomp within 10 of it.
  - Wind Serpent: a 150% Nature breath every 30 ticks at range 30, with no
    hold, so enemies seldom strike it.
  - Core Hound: 75% bites that hold, and every 60 ticks a Lava Breath on
    2 enemies, 50% Fire and a burn of 5 ticks of 10% that slows their casts
    by 25%.
- **Unleashed Fury**: +20% pet damage per pick, 3 picks.
- **Ferocity**: +10% pet crit chance per pick, 2 picks.
- **Focused Fire**: +8% damage per pick, 2 picks, offered while a beast
  holds the slot.
- **Training**, bound to the pet slot and offered while a beast holds it:
  Great Stamina (+25% beast health, 3 picks), Natural Armor (+20 beast
  Armor, 3 picks) and Growl (a taunt of 100 phases on the enemies within
  12 of the beast, every 100 ticks) defend; Bite (200% every 200 ticks),
  Claw (50% every 30 ticks) and Dash (+40% beast speed) attack. Bite and
  Claw act at the beast's rank, so they grow as it levels. A new beast
  starts untrained.
- Tree-gated: **Frenzy** (node 2), 20% of the beast's crits give it +30%
  haste for 160 ticks; **Core Hound** (node 3).

### Marksmanship

- **Aimed Shot** (starter): a 30-tick cast, then 600% at the marked
  enemy, else the toughest within 70, every 120 ticks.
- **Multi-Shot**: 135% on the 3 nearest enemies within 70, every 120
  ticks, only while 3 stand in reach. With both cards, Multi-Shot fires
  when 3 enemies stand in reach and Aimed Shot in its place otherwise: one
  cooldown for the pair.
- **Arcane Shot**: 180% Arcane through all Armor, at the marked enemy,
  else the nearest, every 100 ticks.
- **Serpent Sting**: 5 ticks of 50% Nature over 300 ticks, every 80 ticks,
  on the toughest enemy within 70 that lacks it.
- **Hunter's Mark**: marks the toughest enemy within 70; the mark lasts
  until it dies, one enemy at a time, and makes it take +20% damage from
  every Hunter hit and tick.
- **Volley**: every 300 ticks, a rain dropped on the densest cell within
  70 pulses 6 times, 20 ticks apart, for 55% Arcane within 12.
- **Concussive Shot**: every 240 ticks, the toughest enemy within 70 that
  is still walking is slowed 50% for 80 ticks. It deals no damage.
- **Aspect of the Hawk** (Aspect slot): +10% ranged damage.
- **Mortal Shots**: +30% crit damage for the ranged attacks.
- **Rapid Killing**: a kill, or the death of an enemy under Serpent
  Sting, gives the next shot (Aimed, Multi, Arcane or Sniper) +25%,
  within 400 ticks.
- **Barrage**: +15% per pick to Aimed Shot, Multi-Shot and Volley, and one
  more target per pick for Multi-Shot. 2 picks.
- **Hawk Eye**: +8 range per pick for the ranged attacks, and Multi-Shot's
  radius with them. 3 picks.
- Tree-gated: **Lone Wolf** (node 7, pet slot), the pet sent off and +20%
  damage; **Sniper Shot** (node 8), a 40-tick cast, then 900% at the
  farthest enemy within 99, every 300 ticks, and +15 range for the next 3
  shots within 200 ticks.

### Survival

The traps are thrown mines. Explosive Trap lands where a walking enemy
will be in 20 ticks; with none walking, under an enemy that stopped at
range, never at the wall. Immolation Trap goes to the toughest enemy
within 70, ahead of it while it walks, under it once it stands, a boss at
the wall included. A trap waits 400 ticks for an enemy within 4, then
goes off; one of each kind waits at a time.

- **Explosive Trap** (starter): every 160 ticks; 200% Fire within 12, and a
  burn of 10 ticks of 18%.
- **Immolation Trap**: every 300 ticks; on the one enemy that set it off,
  a hit of 66.67% Fire, then a burn of 14 more ticks of 66.67% over 280
  ticks (1000% in all).
- **Freezing Trap**: every 300 ticks, under a casting enemy, else ahead of
  the toughest walking enemy, else under the toughest ranged one; it
  freezes the enemy that set it off for 200 ticks. The freeze stops a cast
  and breaks on the next damage; Auto Shot leaves a frozen enemy alone
  while another stands in reach.
- **Raptor Strike**: 290% at the nearest enemy within 20, every 100 ticks.
- **Lacerate**: 21 ticks of 31.9% bleed over 420 ticks, every 200 ticks,
  on the nearest enemy within 20 that lacks it.
- **Mongoose Bite**: +10% dodge; each dodged hit gives a charge (3 at
  most), and each charge bites the nearest enemy within 20 for 400%, one
  every 20 ticks.
- **Aspect of the Monkey** (Aspect slot, card name "Monkey Aspect"): +8%
  dodge.
- **Entrapment**: every trap hit roots its target for 100 ticks.
- **Clever Traps**: +15% per pick to the fire traps' damage and to the
  frost traps' control and slow durations. 2 picks.
- **Survivalist's Discipline** (card name "Trap Discipline"): -40% trap
  cooldowns (+66.67% speed), the Frost Trap placeable included. One pick.
- Tree-gated: **Strider Kick** (node 12), 220% at the toughest enemy
  within 20, knocked back 30, every 200 ticks; **Lacerating Strikes**
  (node 13), 40% of each Raptor Strike and Mongoose Bite hit bleeds again
  over 420 ticks.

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
| 9 | Marksmanship | 3 | Improved Scatter Shot | Scatter Shot every 180 ticks |
| 10 | Marksmanship | 3 | Trueshot Aura | Rapid Fire lasts 400 ticks, and the pets and hawks act 3 times as fast with it |
| 11 | Survival | 1 | Wildfire Bomb | the ultimate, and every owned trap thrown again |
| 12 | Survival | 2 | Strider Kick | opens the card |
| 13 | Survival | 2 | Lacerating Strikes | opens the card |
| 14 | Survival | 3 | Entrapment Frost | the Frost Trap's slick also roots the enemies in it for 60 ticks, once per trap |
| 15 | Survival | 3 | Improved Wildfire | Wildfire Bomb's burn lasts 100 ticks longer |
| 16 | root | 2 | Frost Trap | the placeable, after any ultimate |

Each ultimate's own tag scopes the node that lengthens it (Improved Wrath,
Trueshot Aura, Improved Wildfire), so a duration bonus for one ultimate
never reaches another. Trueshot Aura's pet haste is a second ultimate
buff that Rapid Fire's cast applies.

## Balance

- **Powers**: the base attack, the wolf and the starters are sized so an
  always-Skip run falls well before the boss: Auto Shot 95% every 12
  ticks, the wolf 60% every 20 ticks within 30 of the tower, the hawk 135%
  and 35% every 15 ticks. The drafted beasts out-hit the wolf, hunt
  farther and grow to rank IV, so a beast build outgrows the kit.
- The wolf neither holds enemies nor leaves the tower's side: a wolf that
  holds every enemy it bites, or hunts as far as the casters stand, would
  carry an always-Skip run to the boss. The beasts that hold are drafted.
- Beast cards are Rare, and so is the wolf's card drafted back: a beast
  change resets the slot's rank and training, so the draft offers one
  seldom.
- **Measured** (`tools/balance.lua`, keystone 1, 30 seeds): an
  always-Skip run wins none and falls at wave 14 on average (12 to 16);
  the greedy picker wins 97%, Beast Mastery 100%, Marksmanship 100% and
  Survival 87%. At keystone 5 an always-Skip run falls at wave 11, the
  greedy picker wins none, and the families win 7%, 3% and 0%.
- **Alone against the boss** (`tools/bossalone.lua`, 5 seeds, against the
  class's own 1000-health tower): Beast Mastery 1685 ticks (x1.16 the
  1450-tick reference), margin 1.15; Marksmanship 1534 (x1.06), margin
  1.19; Survival 2229 (x1.54), margin 0.78. The median margin is 1.15,
  against the Shaman's 1.59. The boss-alone build drops the tree, so the
  ultimates are not in those figures.
- **Tick time** at 500 entities with every card: x1.44 the Shaman's
  (0.61 against 0.43 ms).
- Survival is the slowest family on a lone boss, as the Shaman's
  Restoration is: once the boss stands at the wall, Explosive Trap finds
  nothing to land under, and Immolation Trap, Raptor Strike and Lacerate
  carry the fight.

## Design decisions applied

- **Tree trim** (5 nodes per branch): Deterrence is dropped; Intimidation
  and Rapid Killing are ordinary cards, not gated.
- **The boss stays melee**: Survival's melee strikes and Immolation Trap
  under the toughest enemy rely on a boss that walks to the wall.
- **No single-target scaler**: every family passes the boss-alone
  measure without one, Survival included (its trap fallback to a boss at
  the wall is not applied).
- **One-card simplifications**: Arcane Shot and Summon Hawk keep separate
  cooldowns; Rapid Fire hastes the ranged attacks only; Focused Fire is
  +8% at all times; Lacerating Strikes bleeds from Raptor Strike and
  Mongoose Bite hits; Auto Shot gets generated Rank cards.
- **Tower by armour type**: mail, the reference 1000 health and 40 Armor.
- **The pet slot**: a new beast starts at rank I and levels every 3 waves
  it holds the slot; the training is bound to the beast and offered again
  for the next one; a replaced starting beast can be drafted back.

## Departures and approximations

- **Auto Shot** gets generated Rank cards like every base attack, though
  the game's Auto Shot has no ranks.
- **Aimed Shot and Sniper Shot** cast on the tower's action lane: Auto
  Shot waits for them, and the hit lands as the cast starts.
- **Multi-Shot and Aimed Shot** share one cooldown through the lane's
  fallback (Multi-Shot when 3 enemies stand in reach, Aimed Shot in its
  place otherwise). **Arcane Shot and Summon Hawk** keep separate
  cooldowns.
- **Rapid Fire** hastes Auto Shot and the ranged attacks only, not Summon
  Hawk; Trueshot Aura carries the pets and hawks.
- **Focused Fire** is +8% damage at all times, offered while a beast
  holds the slot, rather than "while the pet lives": a fallen beast is
  back within 200 ticks.
- **Lacerating Strikes** bleeds from Raptor Strike and Mongoose Bite
  hits: 40% of each hit's damage before Armor goes into one bleed pool
  per enemy, paid over 420 ticks.
- **The pet slot**: each beast is a slot card whose ward refills its pet;
  growth (a rank every 3 waves) stands for the pet's level. The starting
  wolf stops at rank II, so a run that never drafts a beast does not grow
  a rank-IV pet for free. The beasts are fixed by kind rather than tamed.
- **Hunting**: a drafted beast walks to the nearest archer or caster within
  its leash first, else the enemy nearest to it; its abilities pick their
  targets within their own range of it.
- **Training** is bound to the beast that holds the slot: a new beast
  starts untrained, and the training can be drafted again. The ids are the
  pet trainer's rank-1 spells; the values are sized for the game rather
  than read from the trainer's ranks: Great Stamina +25% health, Natural
  Armor +20 Armor, Growl a taunt every 5 s, Bite 200%, Claw 50%, Dash +40%
  speed at all times.
- **Lone Wolf** is a card of the pet slot that sends the pet off, rather
  than a talent that excludes the pet cards; taking a beast back ends it.
  Kill Command and Intimidation stay owned under it and do nothing, and
  the training, Kill Command and Focused Fire are not offered while it
  holds the slot.
- **Intimidation** is a talent on the beast (an interrupt with a fallback
  bite) rather than a spell: the stun comes from the beast, at a caster
  within 40 of it, else at the enemy it fights.
- **Mongoose Bite** keeps the dodge charges: up to 3, spent one bite at a
  time. It is retaliation, left out of the boss-alone build with Aspect of
  the Monkey (defence).
- **Boar**: "stun on arrival" is a charge every 100 ticks from 30 away.
- **Summon Hawk**'s hawk lasts until the next is summoned, one at a time,
  and its dive takes the marked enemy, else one that stopped at range: the
  tower has no current target to share.
- **Bestial Wrath**'s 2 hawks are a pet of their own (4 at most), so
  Summon Hawk's one-hawk cap never sends them off; they act at Summon
  Hawk's rank.
- **Hunter's Mark** raises the damage the marked enemy takes from every
  Hunter source by 20%, rather than the ranged attack power of its
  attackers.
- **Concussive Shot** dazes the toughest walking enemy, so the slow lands
  on what is still coming in; a boss takes half the slow.
- **Sniper Shot** reaches 99 rather than range + 40: no range reaches the
  spawn ring at 100.
- **Scatter Shot** comes every 12 s rather than every 30 s, so the
  interrupt answers at least one cast a wave; Improved Scatter Shot (node
  9) brings it to 9 s.
- **Traps** are thrown on the enemies' paths and set off within 4, with
  no arming time. The Frost Trap placeable keeps the game's cast at a
  point and its wait.
- **Immolation Trap**'s first tick lands as the trap's hit, which lays
  the burn, so Entrapment roots the enemy that set it off; the burn then
  ticks 14 more times over 14 s.
- **Survivalist's Discipline** is the Forever talent's -40% on the trap
  cooldowns, in one pick.
- **Strider Kick** on a boss moves nothing; the kick still stops a cast.
- **Bestial Swiftness** adds 20 to the beasts' hunting range (50 to 70,
  the wolf 30 to 50).
- **Improved Scatter Shot** fills the Marksmanship node 9 with a shorter
  Scatter Shot cooldown; **Entrapment Frost** fills the Survival node 14.
- **Aspect of the Beast** is left out: Aspect of the Hawk and Aspect of
  the Monkey hold the Aspect slot, and the game has no stealth for it to
  answer. **Deterrence** is dropped with the trim (see above).
- Implementation defaults: Scatter Shot's cooldown (240 ticks) and
  disorient (80); the trap throws' lead (20 ticks), wait (400) and
  trigger radius (4); Immolation and Freezing Trap cooldowns (300);
  Volley's pulses (6 every 20 ticks) and radius (12); Serpent Sting's
  cooldown (80); Concussive Shot's cooldown (240) and slow (50% for 80);
  the beasts' health, speed, Armor and hunting ranges (30 and 50); the
  hawk's life (120) and hunting range (30); Mongoose Bite's charge life
  (200); Wildfire Bomb's burn (6 ticks of 45%).

## Borrowed from later expansions

- **Wildfire Bomb** (the Survival ultimate) has no 1.x counterpart: the
  Survival talents hold no 1.x spell that acts on the whole field, and
  each family needs one.
- **Rapid Fire**'s triple pace and **Trueshot Aura** as a pet haste follow
  the ultimate template: each ultimate is a short window of a family's
  core, and the 1.x Trueshot Aura (+ranged attack power) has nothing to
  carry into it.
- **Thrown traps**: the game's 1.x traps lie at the Hunter's feet. A
  tower cannot walk to the enemy, so its traps are thrown onto the paths.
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
