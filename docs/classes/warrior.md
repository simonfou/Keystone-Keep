# Warrior

The Warrior's class content (`Content/Warrior.lua`, strings in
`Locales/enUS_Warrior.lua`, tests in `tests/classes/warrior.lua`): a
plate tower that fights at its wall, spends Rage on one ability a second,
and reaches the enemies that stay back with throws, charges and taunts.

## Kit

- Unit 72: one rank-1 Heroic Strike. Tower 1400 health, Armor 70, 5%
  dodge, five spell slots. Ids from block 1.
- Heroic Strike, the base attack, is the kit card 78: a 100% melee swing
  every 1 s at reach 16. With no enemy in reach the swing is a 60% Throw
  at range 60 that takes the weakest enemy standing at range first. Its
  Rank cards raise both, and the Bladestorm pulse and the off-hand swings
  rank with it.
- Melee and ranged hits: the Throw, Heroic Throw and Spearing Strike hit
  at range, so the cards that answer melee hits or swings (Overpower,
  Sudden Death, Weaponmaster Sword, Sunder Armor, Unbridled Wrath, Gore
  Drinker, Flurry, Sweeping Strikes) hear none of them. Intercept,
  Charge and the Improved Intercept leap take the warrior to their
  target: melee hits.
- The lane: one lane ability fires per second (tower gcd 20), early ones
  first (Execute; then Concussion Blow, Shield Block and Shield Slam),
  late ones last (Heroic Throw, Piercing Howl), the rest in pick order.
  The swings, the Throw, the interrupts, Charge, Taunt, Sweeping Strikes,
  Berserker Rage, Anger Management, Last Stand and the strikes that
  answer an event (Overpower, Revenge, Sudden Death, Victory Rush, Cleave)
  fire beside it.
- Intercept is the interrupt: a 50% leap at a caster, 3 s stun, every
  15 s, +10 Rage. Improved Intercept brings it to 10 s and adds a leap of
  its own at an enemy standing at range (50%, 3 s stun, every 10 s,
  +10 Rage), so the leap never spends Intercept's cooldown.
- Mocking Banner is the placeable, opened by the root node 16: a banner
  with 20% of the tower's health and all of its Armor that taunts the
  enemies within 30 for 10 s. It stands 10 s, every 60 s.
- Rage is the class counter, 0 to 100, halved at each wave start.
  - Gains: 4 per Heroic Strike hit, 2 per Throw or off-hand hit, 1 per
    melee hit taken (ranged hits give none), 10 per Intercept or Improved
    Intercept leap, 15 per Charge, 5 per block with Shield Specialization,
    3 on 20% of melee hits per Unbridled Wrath, 1 every 3 s with Anger
    Management. Berserker Rage doubles the gain from hits taken.
  - Costs: Rend 10, Mortal Strike 20, Overpower 5, Execute 15 and then
    all the rest (+3% per point above 15), Spearing Strike 10, Sweeping
    Strikes 10, Whirlwind 25, Bloodthirst 20, Death Wish 10, Piercing
    Howl 10, Revenge 5, Shield Slam 20, Thunder Clap 15, Concussion Blow
    15, Shield Block 10, Shield Bash 10 (its bash too). Charge needs Rage
    under 20. Heroic Strike, Throw, Intercept, Heroic Throw, Cleave,
    Raging Blow, Taunt and Victory Rush are free.
- The stance slot is the Earth slot: Battle Stance (kit card 2457) holds
  it from the start. Berserker Stance (2458) and Defensive Stance (71)
  replace the stance standing, and a replaced stance can be drafted
  back. The three share one rank, so no stance has Rank cards. Every
  ability works in every stance; each stance gives its three abilities
  +20% damage and a 20% faster cooldown, through modifiers scoped by
  class-local tags that only those abilities carry:

  | Stance | Its abilities | Its own effect |
  | --- | --- | --- |
  | Battle | Rend (and its bleed), Overpower, Charge (and Vanguard Charge) | +5% crit, 5 Rage off Overpower and Execute |
  | Berserker | Whirlwind, Bloodthirst, Intercept | +5% crit, 10% more damage taken |
  | Defensive | Revenge, Shield Slam, Shield Bash | +10% block, 10% less damage taken |

- Statuses that can stand together on one enemy: Rend, Mortal Strike's
  wound, Deep Wounds and Sunder Armor, four of the six entries.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Arms | Rend | Bladestorm, 100% of Heroic Strike to every enemy within 60 each second for 6 s (1) |
| Fury | Whirlwind | Recklessness, every hit a critical strike and 20% more damage taken for 15 s (6) |
| Protection | Revenge | Challenging Shout, every ranged enemy pulled into the ring, the field silenced and a Revenge counter-strike on every melee hit, for 10 s (11) |

- Arms: Rend (105% over 21 s on the nearest enemy in reach without it),
  Mortal Strike (250% on an elite or boss in reach first; bleeds on its
  target deal 30% more for 10 s), Overpower (150%, +25% crit chance;
  opened by 15% of melee hits on a Rended enemy and by every dodge),
  Execute (250% on an enemy at 20% health or less), Spearing Strike
  (100% at range 60, elites first, x3 on elites), Charge (a 1 s stun on
  an enemy mid-cast or at range), Sweeping Strikes (the next 5 melee hits
  strike one more enemy, every 10 s, once two enemies are within 20);
  talents Bloodthrill (+5% chance to open Overpower, three picks), Deep
  Wounds (60% of each crit bleeds over 12 s), Impale (+20% crit damage),
  Anger Management.
- Fury: Whirlwind (100% to 8 enemies within 20, needs two, every 8 s),
  Bloodthirst (150%), Death Wish (+20% damage for 30 s, once a wave),
  Heroic Throw (150% at range), Cleave (each swing also strikes the
  nearest other enemy within 28 of its target for 100%), Piercing Howl
  (50% slow within 30 for 6 s); talents Dual Wield (a 50% off-hand swing
  and an off-hand hit on each Whirlwind target), Enrage (30% of hits
  taken: +15% damage for 12 s), Flurry, Cruelty, Unbridled Wrath, Raging
  Blows (5 Rage off Whirlwind), Improved Intercept.
- Protection: Revenge (+15% block; 120% to the attacker and the two
  enemies nearest it on each block and dodge, at most once per 2 s each),
  Shield Slam (200% plus half the base Armor, an elite or boss in reach
  first), Thunder Clap (60% within 20, attacks 20% slower for 10 s),
  Concussion Blow (150% and a 5 s stun, elites first), Shield Block (the
  next hit a sure block, every 5 s, once an enemy is at the ring), Taunt
  (the nearest enemy at range walks into the ring, every 8 s); talents
  Improved Revenge, Shield Specialization, Bastion, Improved Thunder Clap,
  Sunder Armor (each melee hit: 10% of the target's Armor ignored, five
  stacks, 30 s).
- A block lands half the hit (the shared rule).
- Bosses take a quarter of each ultimate's area and counter-strikes,
  Recklessness gives them +25% crit chance instead of certain crits, and
  Challenging Shout's silence leaves them alone (the shared ultimate
  rules).
- The boss stays a melee enemy: every family meets it at the ring.

## Tree

- Arms: nodes 1-5; Fury: 6-10; Protection: 11-15; the root 16 after any
  ultimate. Costs 1, 2, 2, 3, 3 down each branch.
- An ultimate's node owns the ultimate's parts: node 1 the Bladestorm
  pulse, node 11 the Challenging Shout pull and counter-strike and the
  trigger that fires it.
- Nodes that open cards for the draft: 2 (Weaponmaster), 3 (Sudden
  Death), 4 (Victory Rush), 7 (Raging Blow), 8 (Gore Drinker), 9
  (Berserker Rage), 12 (Shield Bash), 13 (Vanguard Charge), 14 (Last
  Stand).
- Nodes 5, 10 and 15 raise their ultimate: Bladestorm 8 s and Rending
  every enemy it hits; Recklessness 20 s with no extra damage taken;
  Challenging Shout 15 s with counter-strikes at 150%.
- Each branch has five nodes after its ultimate's: Anger Management is an
  Arms talent and Piercing Howl a Fury spell, not nodes.
- The node cards:
  - Weaponmaster is three cards, one weapon per run: the axe (+5% crit),
    the mace (15% of Armor ignored), the sword (5% of melee hits add a
    swing). Each excludes the others.
  - Sudden Death: 10% of melee hits add a 250% Execute at Execute's rank,
    with or without the Execute card.
  - Victory Rush: after a kill, a 150% strike at the nearest enemy a tick
    later (at most once per second) and a 2% heal.
  - Raging Blow: 115%, only while Enraged; each cast while Enraged cuts
    1 s off its cooldown. It needs Enrage.
  - Gore Drinker: Bloodthirst and Death Wish make the next 3 melee hits
    deal +10% and heal 0.4% each.
  - Berserker Rage: double Rage from hits taken for 10 s, on its own once
    three enemies are at the ring, every 30 s.
  - Shield Bash: every 12 s, an interrupt at the ring (range 20) that
    locks out the cast it stops for 3 s; with no cast under way at the
    ring, a 50% bash at the nearest enemy in reach instead, which spends
    the cooldown.
  - Vanguard Charge: Charge for Protection builds, with its own id and
    Charge's icon; each excludes the other.
  - Last Stand: once a wave, under 25% health, a 30% heal and a Thunder
    Clap at Thunder Clap's rank. Its Thunder Clap needs an enemy within
    20, so it waits for one: a tower worn down by archers alone gets it
    when the next enemy reaches the ring. Winning runs seldom fall under
    25%, so it is an emergency button that most runs never press.

## Simplifications

- Gore Drinker answers Bloodthirst and Death Wish only, not Enrage.
- Last Stand is a 30% heal with a Thunder Clap, not a health increase.
- Shield Bash locks out from its first pick, with no talent for it.
- Overpower, Revenge, Sudden Death and Victory Rush strike as soon as
  their event happens, at its enemy or the nearest one, instead of
  opening a window in which they are the next lane ability.
- Revenge's 2 s limit is kept apart for blocks and for dodges (one
  trigger each), so a block and a dodge in the same 2 s both answer.
- Improved Intercept's leap at ranged enemies is a row of its own, on its
  own 10 s timer beside Intercept's: the interrupt act fires only on
  casts, and a leap that spent Intercept's cooldown would leave the
  casters free.
- Rend goes on the nearest enemy in reach without it, on a 6 s lane
  cooldown, rather than on every enemy as soon as it can.
- Rage halves at each wave start rather than at the previous wave's end:
  the same Rage carries into the next wave.
- Shield Slam's half of the base Armor is a constant 30 (42% of the
  unit), folded into its power so it ranks with the rest.
- The Bladestorm pulse is not a melee hit: the cards that answer melee
  hits (Sudden Death, Overpower, Flurry, Weaponmaster Sword) do not hear
  it.
- Mortal Strike and Shield Slam take an elite or a boss in reach first,
  then the nearest enemy, rather than the healthiest enemy in reach:
  scoring health on every lane pass costs too much at 500 enemies.
- Pummel and Intimidating Shout are not cards: Intercept and Shield Bash
  are the interrupts, and Concussion Blow and Charge the stuns.
- Cleave and Sweeping Strikes reach the nearest other enemy within 28 of
  the one hit, rather than one beside it: enemies come to the ring one
  by one, and the nearest other one mostly stands 16 to 40 units away.

## Departures from the design's numbers

Each one is measured (see Balance); the design's number comes first.

- Heroic Strike swings every 1.2 s, here every 1 s; the Throw deals 40%,
  here 60%. Archers and casters stand at 45 and outrange the swing, so
  the Throw is the class's answer to them in every family, and the
  swing kills what reaches the ring. With the tower at 1300 and 60 (30
  seeds, keystone 1): at 1.2 s and 40% greedy wins 7%, the families
  7-23%; at 1.2 s and 50%, 13% and 27-53%; at 1 s and 40%, 37% and
  43-73%; at 1 s and 50%, 50% and 53-90%. More health and Armor cannot
  stand in for the damage: at 1.2 s and 40% with 1700 and 80 greedy wins
  20%, and at 1 s and 40% with 1600 and 80, 47%, while 1600 and 80 alone
  put every family's boss-alone margin over 2.6 (2.73-3.31).
- Cleave costs 10 Rage, here none: it is the same swing on a second
  target. As an extra strike paid 10 Rage, around the swing's target
  within 16, it fired on 1.8% of Fury's swings (30 seeds); as a free
  cleave within 28 it fires on 23%.
- Bloodthrill +10% per pick, here +5%: with three picks and Rend always
  on the boss, Overpower carried the Arms boss fight alone.
- Shield Block 2 sure blocks, here 1.
- Gore Drinker heals 1% per hit, here 0.4%: at 1% the Fury tower healed
  nearly all the boss's damage.
- Berserker Rage at five enemies at the ring, here three, so it fires in
  normal play.
- Shield Bash's bash deals 50%: the design gives Shield Bash no damage.
- The plate tower has 1400 health and Armor 70, where the mail reference
  is 1000 and 40. With every other number as on this page, 1300 and 60
  win 63% with greedy; the boss-alone margin caps the rise (1600 and 80
  put every family over 2.6).

## Balance

No tree nodes, measured with `tools/balance.lua` (60 seeds at keystone 1,
40 at keystone 5) and `tools/bossalone.lua` (5 seeds):

| Picker | Keystone 1 | Keystone 5 (40 seeds) |
| --- | --- | --- |
| greedy | 82% | 5%, wave 14.3 |
| arms | 87% | 3%, wave 14.7 |
| fury | 100% | 3%, wave 18.1 |
| protection | 98% | 15%, wave 15.9 |
| always Skip | 0%, dies at wave 13.0 | 0%, wave 11.0 |

- The greedy picker takes the first starter in card order, Rend, so its
  runs are Arms runs with a wider mix of cards. Its losses fall mostly
  on the boss wave.
- Boss alone, against the real tower: Arms margin 2.33 (time x1.00),
  Fury 2.33 (x1.18), Protection 2.31 (x1.48); median 2.33. No family
  needed a scaler, so Protection's prepared one (Shield Slam reset by a
  block) is not applied.
- Less damage than the mail tower, more durability: over waves 1-19 an
  enemy lives 6.9 s on average against the greedy Warrior (6.0-6.8 s
  against the families), 4.5 s against the greedy Shaman (30 seeds).
- The tick at 500 entities takes 0.68 ms headless, 1.6 times the
  Shaman's 0.42 ms.
