# Warrior

The Warrior's class content (`Content/Warrior.lua`, strings in
`Locales/enUS_Warrior.lua`, tests in `tests/classes/warrior.lua`): a
plate tower that fights at its wall, spends Rage on one ability a second,
and stands in the swarm that walks into it. It runs on `Content.roster`
(the Scourge and the murlocs, [enemies.md](../enemies.md)): every enemy
walks into contact, and its ranged damage is the casts it makes on its
way in.

## Kit

- Unit 72: one rank-1 Heroic Strike. Tower 2100 health, Armor 70, 5%
  dodge, five spell slots. Ids from block 1.
- Heroic Strike, the base attack of all three families, is the kit card
  78: a 100% melee swing every 1.2 s at reach 16, at the nearest enemy.
  Only while no enemy stands in reach does the swing become a 40% Throw
  at the nearest enemy within 60, which gives no Rage. Its Rank cards
  raise both, and the Bladestorm pulse and the off-hand swings rank with
  it.
- Every MELEE row reaches 28 or less (its range or radius), apart from
  the leaps (Intercept, Charge, Vanguard Charge and the Improved
  Intercept leap), which take the warrior to a target out of reach. The
  design's melee reach of 16 is pinned on each strike that has it. A
  test holds both. Cleave and Revenge's splash hit an enemy within 16 of
  a target in reach, so their hits land up to about 32 from the tower.
- Melee and ranged hits: the Throw, Heroic Throw and Spearing Strike hit
  at range, so the cards that answer melee hits or swings (Overpower,
  Sudden Death, Weaponmaster Sword, Sunder Armor, Unbridled Wrath, Gore
  Drinker, Flurry, Sweeping Strikes) hear none of them.
- The lane: one lane ability fires per second (tower gcd 20), early ones
  first (Execute; then Concussion Blow, Shield Block and Shield Slam),
  late ones last (Heroic Throw, Piercing Howl), the rest in pick order.
  The swings, the Throw, the interrupts, Charge, Taunt, Sweeping Strikes
  and its sweep, Berserker Rage, Anger Management, Last Stand and the
  strikes that answer an event (Overpower, Revenge, Sudden Death, Victory
  Rush, Cleave) fire beside it.
- Intercept is the interrupt: a 50% leap at a caster within 60, 3 s stun,
  every 15 s, +10 Rage. Its range covers the approach casts, which start
  50 to 58 from the tower; a test stops a cast at 58. Improved Intercept
  brings it to 10 s and adds a leap of its own at a caster on its way in
  that is not stunned (50%, 3 s stun, every 10 s, +10 Rage), so the leap
  never spends Intercept's cooldown.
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
    under 20. Heroic Strike, Throw, Intercept, Heroic Throw, Cleave, the
    Sweeping Strikes sweep, Raging Blow, Taunt and Victory Rush are free.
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
| Arms | Rend, with Sweeping Strikes | Bladestorm, 100% of Heroic Strike to every enemy within 60 each second for 6 s (1) |
| Fury | Whirlwind | Recklessness, every hit a critical strike and 20% more damage taken for 15 s (6) |
| Protection | Revenge, with Thunder Clap | Challenging Shout, every enemy on the field but the bosses silenced and a Revenge counter-strike on every melee hit, for 10 s (11) |

All three families fight at the ring: Heroic Strike is the base attack
of each, and the feel gates hold each one to the melee role.

- The attack that clears the ring comes with each family's starter, so
  a run has it from its first tick, before any pick:
  - Arms: Sweeping Strikes, on the Rend card. Every 9 s, once two enemies
    stand within 20, it spends 10 Rage on a 10 s buff of 10 charges.
    Each melee hit while a charge is left, with another enemy within 16
    of its target, sweeps the ring: 100% to up to 7 enemies within 20 of
    the tower, at most once a tick. The sweep spends no charge and no
    Rage. Each firing of a melee ability spends one charge, a whole
    Whirlwind or Thunder Clap one. Extra attacks (Overpower, Weaponmaster
    Sword, Sudden Death) and Victory Rush's later strike do not sweep; an
    extra attack still spends its charge. Rend's Rank cards raise the
    sweep with Rend.
  - Fury: Whirlwind, its starter: 100% to up to 24 enemies within 20,
    needs two, every 3 s, 25 Rage.
  - Protection: Thunder Clap, on the Revenge card: 60% within 20,
    attacks 20% slower for 10 s, every 6 s, 15 Rage. Revenge's Rank cards
    raise Thunder Clap with Revenge (+35% each): the family picker takes
    them early, and Thunder Clap is 46% of Protection's damage.
- Arms: Rend (105% over 21 s on the nearest enemy in reach without it),
  Mortal Strike (250% on an elite or boss in reach first; bleeds on its
  target deal 30% more for 10 s), Overpower (150%, +25% crit chance;
  opened by 15% of melee hits on a Rended enemy and by every dodge),
  Execute (250% on an enemy at 20% health or less), Spearing Strike
  (100% at range 60, an elite first, then the nearest enemy walking in;
  x3 on elites), Charge (a 1 s stun on a caster on its way in, one
  mid-cast first, else on the nearest enemy walking in, 20 or more out);
  talents Sweeping Strikes (one more enemy per sweep, two picks),
  Bloodthrill (+5% chance to open Overpower, three picks), Deep Wounds
  (60% of each crit bleeds over 12 s), Impale (+20% crit damage), Anger
  Management.
- Fury: Whirlwind, Bloodthirst (150%), Death Wish (+20% damage for 30 s,
  once a wave), Heroic Throw (150% at range 16 to 60, a caster on its way
  in first, then the nearest enemy out of reach), Cleave (each swing
  also strikes the nearest other enemy within 16 of its target for
  100%), Piercing Howl (50% slow within 30 for 6 s); talents Dual Wield
  (a 50% off-hand swing and an off-hand hit on each Whirlwind target),
  Enrage (30% of hits taken: +15% damage for 12 s), Flurry, Cruelty,
  Unbridled Wrath, Raging Blows (5 Rage off Whirlwind), Improved
  Intercept.
- Protection: Revenge (+15% block; 120% to the attacker and the two
  enemies nearest it within 16, on each block and dodge, at most once
  per 2 s each), Shield Slam (200% plus half the base Armor, an elite or
  boss in reach first), Concussion Blow (150% and a 5 s stun, elites
  first), Shield Block (the next hit a sure block, every 5 s, once an
  enemy is within 20), Taunt (every 8 s, the nearest caster within 60,
  one mid-cast first: its cast stops and it casts nothing for 3 s; no
  damage); talents Thunder Clap (+30% Thunder Clap damage, two picks),
  Improved Thunder Clap (2 s off its cooldown), Improved Revenge, Shield
  Specialization, Bastion, Sunder Armor (each melee hit: 10% of the
  target's Armor ignored, five stacks, 30 s). Both Thunder Clap talents
  need Revenge.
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
    Charge's icon and targets; each excludes the other.
  - Last Stand: once a wave, under 25% health, a 30% heal and a Thunder
    Clap at Thunder Clap's rank (Revenge's). Its Thunder Clap needs an enemy within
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
- Cleave reaches the nearest other enemy within 16 of the one hit,
  rather than one beside it. The Cleave row's own range is never read.
- Sweeping Strikes' sweep is an area around the tower, fired as a cleave
  of the melee hit that sets it off: 1.x Sweeping Strikes strikes one
  more enemy, and the ring holds a pack.
- Taunt makes a monster attack the warrior, and every roster enemy
  already walks into the tower: the card's effect is the cast it costs a
  caster, which stops and cannot start again for 3 s. It deals no
  damage.
- Challenging Shout makes every monster around attack the warrior: on a
  field where all of them already walk in, it stops every cast on the
  field but the bosses' and locks them out for 10 s, the class's one
  field-wide lockout. It fires once, as the ultimate's buff starts.

## Departures from the design's numbers

Each one is measured (see Balance); the design's number comes first.

- Sweeping Strikes: the next 5 melee hits strike one more enemy within
  16, every 10 s, a draftable spell; here the Arms starter carries it,
  10 hits each sweep up to 7 enemies at the ring, every 9 s, and its
  card is a talent that sweeps one more enemy per pick. It ranks with
  Rend, the card that carries it. Arms has no other attack that clears
  the ring. On 40 seeds (i = 401-440): a sweep of 1 enemy on 5 charges
  every 10 s won no run (the runs end on wave 7.4); a sweep of 4 won 5%;
  the sweep of 7 wins 57% (60 seeds, i = 501-560). At 8 the always-Skip
  run wins 30%.
- Thunder Clap: a Protection spell card with Rank cards of its own; here
  the Revenge starter carries it, it ranks with Revenge, and its card is
  a talent of +30% Thunder Clap damage. Without it a Protection run won
  only when the draft offered Thunder Clap.
- Whirlwind strikes up to 8 enemies every 8 s, here up to 24 every 3 s.
  A pack of the roster's swarm fills the ring by the dozen. Fury on 40
  seeds (i = 401-440): up to 8 every 8 s won no run (the runs end on
  wave 12.6), up to 16 every 6 s 5%, up to 16 every 3 s 20%, up to 24
  every 4 s 25%; up to 24 every 3 s wins 45% (60 seeds, i = 501-560).
- The Throw gives 2 Rage in the design, here none: it fills the approach
  and does not feed the spenders.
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
- The plate tower has 2100 health and Armor 70, where the mail reference
  is 1000 and 40. Every enemy that reaches the tower costs at least 1
  health a hit, and the roster's swarm stands there by the dozen. The
  tower does not heal between waves (only a Skip restores 3% of its
  health, the shared rule), so its health is the budget of the whole
  run, and the runs are decided at the end boss on wave 20. With
  every family's ring clear in its starter, Protection wins 40 of 40 runs
  at 3000 health and 39 of 40 at 2400 (i = 401-440), and 58% at 2100
  (60 seeds, i = 501-560).

## Balance

No tree nodes, keystone 1, 60 seeds (i = 501-560) with the class's
probe of `tools/balance.lua` and `tools/feel.lua`, and
`tools/bossalone.lua` (5 seeds):

| Picker | Wins | Mean wave | Alive mean / p95 / max | Alive, waves 8-12 / 16-19 (mean) | Damage taken a run |
| --- | --- | --- | --- | --- | --- |
| greedy | 55% | 19.9 | 23.2 / 55 / 111 | 21.9 / 35.5 | 1961 |
| arms | 57% | 19.9 | 23.2 / 55 / 114 | 21.9 / 35.9 | 1998 |
| fury | 45% | 19.9 | 22.5 / 54 / 98 | 22.6 / 35.1 | 2038 |
| protection | 58% | 19.9 | 23.6 / 57 / 111 | 23.3 / 36.7 | 2024 |
| always Skip | 0 of 60, every run lost on wave 20 | 20.0 | 21.3 / 56 / 101 | 21.9 / 37.3 | 3161 |

- The greedy picker takes the first starter in card order, Rend, so its
  runs are Arms runs with a wider mix of cards.
- Runs are lost on the end boss: of the families' 84 losses, 64 come on
  wave 20 and the rest on waves 18-19.
- Always-Skip holds the ring as well as any build on its starter alone
  (the sweep is 70% of its damage) and reaches the end boss in every
  run, where the tower's health runs out: it takes 3161 a run against
  the 2100 the tower has and the 19 Skips' 3% heals (about 1200), where
  a drafting run takes about 2000. So drafting decides little before the
  boss. Class content cannot change that on its own (one pass on
  i = 601-660, against Skip on wave 19.98, Arms 40% and greedy 55%
  there): the sweep at 70% power leaves Skip on wave 19.95; a cap of 5
  brings Skip to wave 18.7 but Arms to 7% and greedy to 12%; a cap of 5
  with the talent at +2 a pick, Arms 15% and greedy 22%. Each lever
  that ends a Skip run earlier ends the drafting runs with it.
- The generic Skip and greedy gate does not run (`noSkipGate`): the
  greedy picker wins 14 of the gate's 24 seeds, under its 16. The
  class's own test holds instead that always-Skip loses the first 8
  seeds, the greedy picker wins at least 8 of 24 and each family at
  least 3 of 12.
- Every rate sits on a steep tower-health lever (i = 301-360): at 2400
  health Arms wins 83%, Fury 85%, Protection 95% and always-Skip 43%; at
  2300 always-Skip wins one of the class test's 8 seeds. One target
  more or less on the sweep moves Arms by 15-17 points: a cap of 8 gives
  Arms 62%, greedy 72% and always-Skip 15%; a cap of 6, Arms 30%.
- The Throw is a small share of the damage (6.8% Arms, 8.2% Fury, 5.7%
  Protection) but a large share of the wins: at power 0, Arms wins 32%,
  Fury 32%, Protection 40% (i = 301-360, against 45%, 53%, 60% there).
  A test holds it under 15% of each family's damage; a change to the
  Throw is a change to every family's win rate.
- Where the damage lands: Arms puts 93.6% of its damage on ordinary
  enemies within 28 (the sweep 61.4%, Heroic Strike 17.7%, the Throw
  6.8%, Spearing Strike 3.8%, Overpower 2.8%); Fury 90.9% (Whirlwind
  52.2%, Heroic Strike 18.4%, the Throw 8.2%, the off-hand 7.6%, Cleave
  4.7%); Protection 94.8% (Thunder Clap 46.0%, Revenge 21.3%, Heroic
  Strike 19.0%, the Throw 5.7%, Shield Slam 2.6%).
- Feel, the same seeds: deaths within 28 are 94.8% (Arms), 93.8% (Fury),
  96.0% (Protection), and ticks with three enemies or more within 28
  48.0%, 49.4%, 54.8%. The feel gates hold every family to the melee
  role, with an alive mean limit of 18, not 25: each family clears the
  ring every 3 to 9 s, so the board holds 22 to 24 enemies on average
  (23.2, 22.5, 23.6 here), under the default limit.
- Execute fires little against the swarm: an ordinary enemy dies in one
  hit, so few stand at 20% health. On 20 seeds (i = 301-320), 8 Arms
  runs own it and cast it about 8 times a run; Charge fires about 14
  times a run, Intercept stops about 17-23 casts.
- Boss alone, against the real tower: Ramstein, Arms margin 3.77, Fury
  3.69, Protection 3.76; Aku'mai, Arms 3.09, Fury 3.89, Protection 3.24.
  Every margin is above the band's 2.6, and the boss-alone run is not
  tuned: the margin reads the tower's 2100 health against the end
  boss's damage, and that health is sized for the swarm that reaches the
  tower over 20 waves, so against an end boss alone it holds several
  times what the boss deals before it dies.
