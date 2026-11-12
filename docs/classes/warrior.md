# Warrior

The Warrior's class content (`Content/Warrior.lua`, strings in
`Locales/enUS_Warrior.lua`, tests in `tests/classes/warrior.lua`): a
plate tower that fights at its wall, spends Rage on one ability a second,
and stands in the swarm that walks into it. It runs on `Content.roster`
(the Scourge and the murlocs, [enemies.md](../enemies.md)): every enemy
walks into contact, and its ranged damage is the casts it makes on its
way in.

## Kit

- Unit 72: one rank-1 Heroic Strike. Tower 3000 health, Armor 70, 5%
  dodge, five spell slots. Ids from block 1.
- Heroic Strike, the base attack of all three families, is the kit card
  78: a 100% melee swing every 1.2 s at reach 16, at the nearest enemy.
  Only while no enemy stands in reach does the swing become a 40% Throw
  at the nearest enemy within 60, which gives no Rage. Its Rank cards
  raise both, and the Bladestorm pulse and the off-hand swings rank with
  it.
- Every MELEE attack reaches 28 or less from the tower, apart from the
  leaps (Intercept, Charge, Vanguard Charge and the Improved Intercept
  leap), which take the warrior to a target out of reach. A test holds
  it.
- Melee and ranged hits: the Throw, Heroic Throw and Spearing Strike hit
  at range, so the cards that answer melee hits or swings (Overpower,
  Sudden Death, Weaponmaster Sword, Sunder Armor, Unbridled Wrath, Gore
  Drinker, Flurry, Sweeping Strikes) hear none of them.
- The lane: one lane ability fires per second (tower gcd 20), early ones
  first (Execute; then Concussion Blow, Shield Block and Shield Slam),
  late ones last (Heroic Throw, Piercing Howl), the rest in pick order.
  The swings, the Throw, the interrupts, Charge, Taunt, Sweeping Strikes,
  Berserker Rage, Anger Management, Last Stand and the strikes that
  answer an event (Overpower, Revenge, Sudden Death, Victory Rush, Cleave)
  fire beside it.
- Intercept is the interrupt: a 50% leap at a caster within 60, 3 s stun,
  every 15 s, +10 Rage. Its range covers the approach casts, which start
  50 to 58 from the tower. Improved Intercept brings it to 10 s and adds
  a leap of its own at a caster on its way in that is not stunned (50%,
  3 s stun, every 10 s, +10 Rage), so the leap never spends Intercept's
  cooldown.
- Mocking Banner is the placeable, opened by the root node 16: a banner
  with 20% of the tower's health and all of its Armor that taunts the
  enemies within 30 for 10 s. It stands 10 s, every 60 s.
- Rage is the class counter, 0 to 100, halved at each wave start.
  - Gains: 4 per Heroic Strike hit, 2 per off-hand hit, 1 per melee hit
    taken (casts give none), 10 per Intercept or Improved Intercept leap,
    15 per Charge, 5 per block with Shield Specialization, 3 on 20% of
    melee hits per Unbridled Wrath, 1 every 3 s with Anger Management.
    Berserker Rage doubles the gain from hits taken.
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
| Protection | Revenge | Challenging Shout, every enemy on the field silenced and a Revenge counter-strike on every melee hit, for 10 s (11) |

All three families fight at the ring: Heroic Strike is the base attack
of each, and the feel gates hold each one to the melee role.

- Arms: Rend (105% over 21 s on the nearest enemy in reach without it),
  Mortal Strike (250% on an elite or boss in reach first; bleeds on its
  target deal 30% more for 10 s), Overpower (150%, +25% crit chance;
  opened by 15% of melee hits on a Rended enemy and by every dodge),
  Execute (250% on an enemy at 20% health or less), Spearing Strike
  (100% at range 60, an elite first, then the nearest enemy walking in;
  x3 on elites), Charge (a 1 s stun on a caster on its way in, one
  mid-cast first, else on the nearest enemy walking in, 20 or more out),
  Sweeping Strikes (the next 5 melee hits strike the nearest other enemy
  within 16 of their target, every 10 s, once two enemies are within
  20); talents Bloodthrill (+5% chance to open Overpower, three picks),
  Deep Wounds (60% of each crit bleeds over 12 s), Impale (+20% crit
  damage), Anger Management. Arms has no attack that clears the ring.
- Fury: Whirlwind (100% to up to 16 enemies within 20, needs two, every
  6 s), Bloodthirst (150%), Death Wish (+20% damage for 30 s, once a
  wave), Heroic Throw (150% at range, a caster on its way in first, then
  the nearest enemy out of reach), Cleave (each swing also strikes the
  nearest other enemy within 16 of its target for 100%), Piercing Howl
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
  (every 8 s, the nearest caster within 60, one mid-cast first, turns on
  the tower: its cast stops and it casts nothing for 3 s); talents
  Improved Revenge, Shield Specialization, Bastion, Improved Thunder
  Clap, Sunder Armor (each melee hit: 10% of the target's Armor ignored,
  five stacks, 30 s).
- The attack that clears the ring: Fury's Whirlwind, its starter.
  Protection's Revenge, its starter, answers every block and dodge with
  three targets, and Thunder Clap adds an area when it is drafted. Arms
  has none.
- A block lands half the hit (the shared rule).
- Bosses take a quarter of each ultimate's area and counter-strikes,
  Recklessness gives them +25% crit chance instead of certain crits, and
  Challenging Shout's silence leaves them alone (the shared ultimate
  rules).
- The bosses are melee enemies: every family meets them at the ring.

## Tree

- Arms: nodes 1-5; Fury: 6-10; Protection: 11-15; the root 16 after any
  ultimate. Costs 1, 2, 2, 3, 3 down each branch.
- An ultimate's node owns the ultimate's parts: node 1 the Bladestorm
  pulse, node 11 the Challenging Shout silence and counter-strike and the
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
    20, so it waits for one. Winning runs seldom fall under 25%, so it is
    an emergency button that most runs never press.

## Simplifications

- Gore Drinker answers Bloodthirst and Death Wish only, not Enrage.
- Last Stand is a 30% heal with a Thunder Clap, not a health increase.
- Shield Bash locks out from its first pick, with no talent for it.
- Overpower, Revenge, Sudden Death and Victory Rush strike as soon as
  their event happens, at its enemy or the nearest one, instead of
  opening a window in which they are the next lane ability.
- Revenge's 2 s limit is kept apart for blocks and for dodges (one
  trigger each), so a block and a dodge in the same 2 s both answer.
- Improved Intercept's leap is a row of its own, on its own 10 s timer
  beside Intercept's: the interrupt act fires only on casts, and a leap
  that spent Intercept's cooldown would leave the casters free.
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
- Cleave and Sweeping Strikes reach the nearest other enemy within 16 of
  the one hit, rather than one beside it.
- Taunt makes a monster attack the warrior, and every roster enemy
  already walks into the tower: the card's effect is the cast it costs a
  caster, which stops and cannot start again for 3 s.
- Challenging Shout makes every monster around attack the warrior: on a
  field where all of them already walk in, it silences them all for
  10 s, the class's one field-wide lockout.

## Departures from the design's numbers

Each one is measured (see Balance); the design's number comes first.

- Whirlwind strikes up to 8 enemies every 8 s, here up to 16 every 6 s.
  A pack of the roster's swarm fills the ring by the dozen. With the
  tower at 3000 (20 seeds), Fury won 17-25% every 6 s up to 12, 40%
  every 7 s up to 16, 40% every 6 s up to 14, and 55% every 6 s up to
  16.
- Cleave costs 10 Rage, here none: it is the same swing on a second
  target.
- Bloodthrill +10% per pick, here +5%: with three picks and Rend always
  on the boss, Overpower carried the Arms boss fight alone.
- Shield Block 2 sure blocks, here 1.
- Gore Drinker heals 1% per hit, here 0.4%: at 1% the Fury tower healed
  nearly all the boss's damage.
- Berserker Rage at five enemies at the ring, here three, so it fires in
  normal play.
- Shield Bash's bash deals 50%: the design gives Shield Bash no damage.
- The plate tower has 3000 health and Armor 70, where the mail reference
  is 1000 and 40. Every enemy that reaches the tower costs at least 1
  health a hit, and the roster's swarm stands there by the dozen: at
  1400 every family lost every run (Fury by wave 10.8, Protection by
  12.6, 20 seeds). With infinite health a Protection run took 4699 over
  its 20 waves, Fury 23 000, Arms 73 000 (its board fills).

## Balance

No tree nodes, keystone 1, measured with `tools/balance.lua` (30 seeds),
`tools/feel.lua` (20 seeds) and `tools/bossalone.lua` (5 seeds):

| Picker | Wins | Mean wave | Alive mean / p95 / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 0% | 8.4 | 82.7 / 177 / 242 | 3015 |
| arms | 0% | 8.4 | 84.7 / 178 / 242 | 3045 |
| fury | 47% | 19.6 | 25.7 / 62 / 165 | 2837 |
| protection | 47% | 17.6 | 31.1 / 73 / 165 | 2719 |
| always Skip | 0%, dies at wave 7.1 | | | |

- The greedy picker takes the first starter in card order, Rend, so its
  runs are Arms runs with a wider mix of cards. Arms has no attack that
  clears the ring, and loses by wave 7 to 9 as the swarm piles up.
  The generic Skip and greedy gate does not run (`noSkipGate`); the
  class's own test holds instead that always-Skip loses and that Fury
  and Protection each win at least 4 of the first 12 seeds.
- Where the damage lands (20 seeds): Fury puts 91.6% of its damage on
  ordinary enemies within 28 (Whirlwind 42.2%, Heroic Strike 22.9%,
  Dual Wield 9.1%, Cleave 7.7%, the Throw 4.8%); Protection 96.7%
  (Revenge 33.8%, Thunder Clap 30.4%, Heroic Strike 23.6%, the Throw
  3.3%); Arms 96.7% (Heroic Strike 45.2%, Thunder Clap 25.8%,
  Overpower 7.7%).
- The feel gates hold every family to the melee role; Fury's alive mean
  limit is 20, not 25: Whirlwind clears the ring every 6 s.
- Boss alone, against the real tower: Ramstein, Arms margin 13.27, Fury
  7.87, Protection 3.94; Aku'mai, Arms 4.41, Fury 8.82, Protection 3.83.
  Every margin is above 2.6: the end bosses deal too little to a tower
  sized for the swarm, and the Mocking Banner, placed in every boss-alone
  run, has 20% of that health.
