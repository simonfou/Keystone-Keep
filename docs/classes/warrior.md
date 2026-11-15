# Warrior

The Warrior's class content (`Content/Warrior.lua`, strings in
`Locales/enUS_Warrior.lua`, tests in `tests/classes/warrior.lua`): a
plate tower that fights at its wall, spends Rage on one ability a second,
and stands in the swarm that walks into it. It runs on `Content.roster`
(the Scourge and the murlocs, [enemies.md](../enemies.md)) with its
rules, under which a Skip heals nothing: every enemy walks into contact,
and its ranged damage is the casts it makes on its way in.

## Kit

- Unit 72: one rank-1 Heroic Strike. Tower 2450 health, Armor 70, 5%
  dodge, five spell slots. Ids from block 1.
- Heroic Strike, the base attack of all three families, is the kit card
  78: a 100% melee swing every 1.2 s at reach 16, at the nearest enemy.
  It has no fallback: while no enemy stands in reach, the tower waits.
  Its Rank cards raise it, and the Bladestorm pulse and the off-hand
  swings rank with it.
- Every MELEE row reaches 28 or less (its range or radius), apart from
  the leaps (Intercept, Charge, Vanguard Charge and the Improved
  Intercept leap), which take the warrior to a target out of reach. The
  design's melee reach of 16 is pinned on each strike that has it. A
  test holds both. Cleave hits an enemy within 12 of a target in reach,
  so its hits land within 28; Revenge's splash, within 14 of an attacker
  in contact (14 from the tower at most: its radius 8 and a roster
  body's 6), lands within 28 too. Songflower, the neutral card of +10%
  range and area radius a pick, moves every one of these bounds out with
  it.
- Beyond 28 the Warrior strikes only an enemy that shows why on the
  board: a caster mid-cast (its cast bar), an elite or a boss (its
  frame). It never strikes an enemy walking in without a cast under way.
  - Heroic Throw and Taunt take a caster mid-cast, and nothing else.
  - Spearing Strike, Charge, Vanguard Charge and the Improved Intercept
    leap take a caster mid-cast first (a leap only one that its stun
    holds, so no boss and no stunned enemy), else an elite or a boss.
  - Intercept stops casts.
  - Three areas reach past 28 onto any enemy: Piercing Howl's slow (30
    around the tower), and from tree nodes Bladestorm's pulse (60, with
    Unending Storm's Rend) and Mocking Banner's taunt (30 around the
    banner). Each shows as its own flash.
  - A test plays two runs per family and watches every application of a
    tower ability beyond 28, power 0 included: Intercept and Piercing
    Howl aside, each one is on a caster mid-cast, an elite or a boss,
    and the attacks beyond 28 are under 8% of all.
- Melee and ranged hits: Heroic Throw and Spearing Strike hit at range,
  so the cards that answer melee hits or swings (Overpower, Sudden
  Death, Weaponmaster Sword, Sunder Armor, Unbridled Wrath, Gore
  Drinker, Flurry, Sweeping Strikes) hear neither.
- The lane: one lane ability fires per second (tower gcd 20), early ones
  first (Execute; then Concussion Blow, Shield Block and Shield Slam),
  late ones last (Piercing Howl), the rest in pick order. The swings,
  the interrupts, Heroic Throw, Charge, Taunt, Sweeping Strikes and its
  sweep, Berserker Rage, Anger Management, Last Stand and the strikes
  that answer an event (Overpower, Revenge, Sudden Death, Victory Rush,
  Cleave) fire beside it.
- Intercept is the interrupt: a 50% leap at a caster within 60, 3 s stun,
  every 15 s, +10 Rage. Its range covers the approach casts, which start
  50 to 58 from the tower; a test stops a cast at 58. Improved Intercept
  brings it to 10 s and adds a leap of its own at a caster mid-cast that
  its stun holds, else at an elite or a boss (50%, 3 s stun, every 10 s,
  +10 Rage), so the leap never spends Intercept's cooldown.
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
    under 20. Heroic Strike, Intercept, Heroic Throw, Cleave, the
    Sweeping Strikes sweep, Raging Blow, Taunt and Victory Rush are free.
- The stance comes with the family's starter and stays for the run: Rend
  gives Battle Stance, Whirlwind Berserker Stance, Revenge Defensive
  Stance. The starters exclude one another, so a run has one stance. No
  stance is a card or holds a slot, and the tower's badge shows the
  stance of the starter owned. Every ability works in every stance; each
  stance gives its three abilities +20% damage and a 20% faster
  cooldown, through modifiers on its starter scoped by class-local tags
  that only those abilities carry:

  | Stance | Starter | Its abilities | Its own effect |
  | --- | --- | --- | --- |
  | Battle | Rend | Rend (and its bleed), Overpower, Charge (and Vanguard Charge) | +5% crit, 5 Rage off Overpower and Execute |
  | Berserker | Whirlwind | Whirlwind, Bloodthirst, Intercept | +5% crit, 10% more damage taken |
  | Defensive | Revenge | Revenge, Shield Slam, Shield Bash | 5% less damage taken |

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
    stand within 20, it spends 10 Rage on a 10 s buff of 9 charges.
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
  - Protection: Thunder Clap, on the Revenge card: 50% within 20,
    attacks 20% slower for 10 s, every 6 s, 15 Rage. Revenge's Rank cards
    raise Thunder Clap with Revenge (+35% each): the family picker takes
    them early, and Thunder Clap is 49% of Protection's damage.
- Arms: Rend (105% over 21 s on the nearest enemy in reach without it),
  Mortal Strike (500% on an elite or boss in reach first; bleeds on its
  target deal 30% more for 10 s), Overpower (350%, +25% crit chance;
  opened by 15% of melee hits on a Rended enemy and by every dodge; in
  a Fury or Protection run, which has no Rend, by the dodges alone),
  Execute (250% on an enemy at 20% health or less), Spearing Strike
  (100% at range 60 at a caster mid-cast, else an elite or a boss; x3 on
  elites), Charge (+15 Rage and a 1 s stun, 20 or more out, only under
  20 Rage: a caster mid-cast that the stun holds, else an elite or a
  boss);
  talents Sweeping Strikes (one more enemy per sweep, two picks),
  Bloodthrill (+5% chance to open Overpower, three picks), Deep Wounds
  (60% of each crit bleeds over 12 s), Impale (+20% crit damage), Anger
  Management.
- Fury: Whirlwind, Bloodthirst (150%; each strike heals the tower 0.2%
  of its health), Death Wish (+20% damage for 30 s,
  once a wave), Heroic Throw (150% at range 16 to 60, every 6 s, at a
  caster mid-cast only), Cleave (each swing also strikes the nearest
  other enemy within 12 of its target for 100%), Piercing Howl (50% slow
  within 30 for 6 s); talents Dual Wield (a 50% off-hand swing and an
  off-hand hit on each Whirlwind target), Enrage (30% of hits taken:
  +15% damage for 12 s), Flurry, Cruelty, Unbridled Wrath, Raging Blows
  (5 Rage off Whirlwind; it needs Whirlwind, so only a Fury run is
  offered it), Improved Intercept (its leap takes elites and bosses as
  well as casters).
- Protection: Revenge (+15% block; 120% to the attacker and the two
  enemies nearest it within 14, on each block and dodge, at most once
  per 2 s each), Shield Slam (200% plus a flat 30, an elite or boss in
  reach first), Concussion Blow (150% and a 5 s stun, elites first),
  Shield Block (the next hit a sure block, every 5 s, once an enemy is
  within 20), Taunt (every 8 s, the nearest caster mid-cast within 60:
  its cast stops and its cast cooldown starts over; no damage); talents
  Thunder Clap (+30% Thunder Clap damage, two picks), Improved Thunder
  Clap (2 s off its cooldown), Improved Revenge, Shield Specialization,
  Bastion, Sunder Armor (each melee hit: 10% of the target's Armor
  ignored, five stacks, 30 s). Both Thunder Clap talents need Revenge.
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
    deal +10% and heal 0.4% each. It needs Bloodthirst, so a run that
    cannot fire it is not offered it.
  - Berserker Rage: double Rage from hits taken for 10 s, on its own once
    three enemies are at the ring, every 30 s.
  - Shield Bash: every 12 s, an interrupt at the ring (range 20) that
    stops a cast, whose caster's cast cooldown starts over; with no cast
    under way at the ring, a 50% bash at the nearest enemy in reach
    instead, which spends the cooldown.
  - Vanguard Charge: Charge for Protection builds, with its own id and
    Charge's icon and targets; each excludes the other.
  - Last Stand: once a wave, under 25% health, a 30% heal and a Thunder
    Clap at Thunder Clap's rank (Revenge's). Its Thunder Clap needs an
    enemy within 20, so it waits for one. Winning runs seldom fall under
    25%, so it is an emergency button that most runs never press.

## Ability rows

- The ability rows above the tower name an ability after the card or
  node that lists it (`UI/Labels.lua`), unless `Content.towerAbility`
  gives it a name and icon of its own. Two starters list a second spell
  beside the one they are named for, and that spell reads its own name:
  the Rend card's Sweeping Strikes (its buff and its sweep) reads
  Sweeping Strikes, and the Revenge card's Thunder Clap reads Thunder
  Clap, each with its spell's icon. Intercept, a kit ability, reads its
  own name too.
- Every other ability reads the card or node that lists it, its talent
  procs included: Sudden Death's Execute reads Sudden Death, Improved
  Intercept's leap Improved Intercept, Dual Wield's off-hand swings Dual
  Wield, Last Stand's Thunder Clap Last Stand, Shield Bash's bash Shield
  Bash, Unending Storm's Rend Unending Storm, and Challenging Shout's
  silence and counter-strikes Challenging Shout. Heroic Strike, the base
  attack, has no row.
- A class test holds every ability's row, its name and icon, and plays a
  whole run of each family with its ultimate called, holding every row
  the tower shows to them.

## Simplifications

- Bloodthirst heals the tower 0.2% of its health each time it strikes,
  where the 1.x spell's next five melee hits each restore a little
  health: one heal a strike stays the same size whatever the hits that
  follow.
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
- Shield Slam's Armor part is a flat 30 (42% of the unit), folded into
  its power so it ranks with the rest.
- The Bladestorm pulse is not a melee hit: the cards that answer melee
  hits (Sudden Death, Overpower, Flurry, Weaponmaster Sword) do not hear
  it.
- Mortal Strike and Shield Slam take an elite or a boss in reach first,
  then the nearest enemy, rather than the healthiest enemy in reach:
  scoring health on every lane pass costs too much at 500 enemies.
- Pummel and Intimidating Shout are not cards: Intercept and Shield Bash
  are the interrupts, and Concussion Blow and Charge the stuns.
- Cleave reaches the nearest other enemy within 12 of the one hit,
  rather than one beside it. The Cleave row's own range is never read.
- Sweeping Strikes' sweep is an area around the tower, fired as a cleave
  of the melee hit that sets it off: 1.x Sweeping Strikes strikes one
  more enemy, and the ring holds a pack.
- Taunt makes a monster attack the warrior, and every roster enemy
  already walks into the tower: the card's effect is the cast it costs a
  caster, which stops and starts its cast cooldown over. It deals no
  damage.
- A stopped cast's caster waits its whole cast cooldown again, 4 to 12 s
  on the roster (Murk-Eye's 4 s the shortest). Taunt's and Shield Bash's
  3 s lockouts end inside it, so on this roster they change nothing and
  the faces leave them out.
- Challenging Shout makes every monster around attack the warrior: on a
  field where all of them already walk in, it stops every cast on the
  field but the bosses' and locks them out for 10 s, the class's one
  field-wide lockout. It fires once, as the ultimate's buff starts.

## Departures from the design's numbers

Each one is measured (see Balance); the design's number comes first.

- Mortal Strike 250% and Overpower 150%; here 500% and 350%. The Arms
  starter's sweep is most of the family's damage, and a run that never
  drafts keeps it too, so the drafted Arms cards carry the family's lead
  over such a run. With Mortal Strike at 350% and Overpower at the
  design's 150%, the Arms picker wins 32% of 60 seeds (i = 1-60) where
  Fury and Protection win 55%; at 400% and
  300%, 45%; at 500% and 350%, 50%. A faster sweep (every 8 s, not 9 s) gives Arms as much, but
  the run that never drafts gains with it and lives a wave longer.

- Sweeping Strikes: the next 5 melee hits strike one more enemy within
  16, every 10 s, a draftable spell; here the Arms starter carries it,
  9 hits each sweep up to 7 enemies at the ring, every 9 s, and its
  card is a talent that sweeps one more enemy per pick. It ranks with
  Rend, the card that carries it. Arms has no other attack that clears
  the ring. On 40 seeds (i = 401-440): a sweep of 1 enemy on 5 charges
  every 10 s won no run (the runs end on wave 7.4); a sweep of 4 won 5%.
  On 120 seeds (i = 701-820), Arms wins 53% with 9 charges, 33% with a
  cap of 6, 37% at 20 Rage, 18% every 12 s; on 60 of them
  (i = 701-760), 63% with 9 charges and 82% with 10.
- Thunder Clap: a Protection spell card with Rank cards of its own; here
  the Revenge starter carries it at 50%, it ranks with Revenge, and its
  card is a talent of +30% Thunder Clap damage. Without it a Protection
  run won only when the draft offered Thunder Clap. At 60% Protection
  wins 57% on i = 701-760, against 60% at 50%: its power is not what
  sets Protection's rate.
- Whirlwind strikes up to 8 enemies every 8 s, here up to 24 every 3 s.
  A pack of the roster's swarm fills the ring by the dozen. Fury on 40
  seeds (i = 401-440): up to 8 every 8 s won no run (the runs end on
  wave 12.6), up to 16 every 6 s 5%, up to 16 every 3 s 20%, up to 24
  every 4 s 25%.
- The stances are drafted in the design, one held at a time; here each
  comes with its family's starter and stays for the run.
- Defensive Stance gives +10% block and 10% less damage taken in the
  design, here 5% less damage taken alone (Revenge keeps its own +15%
  block). Held from the first tick with the starter, the design's
  numbers put Protection at 76% (i = 1321-1440, 120 seeds), over the
  band's 70%; +5% block and 5% less taken gave 57% over 360 seeds, 5%
  less taken alone 56% (i = 1321-1500, 180 seeds). Taunt every 10 s
  instead of 8 left it at 63-66%.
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
- The plate tower has 2450 health and Armor 70, where the mail reference
  is 1000 and 40. Every enemy that reaches the tower costs at least 1
  health a hit, and the roster's swarm stands there by the dozen. The
  tower does not heal between waves, and on the roster's rules a Skip
  heals nothing, so its health is the budget of the whole run, and the
  runs are decided at the end boss on wave 20. On 60 seeds (i = 1-60),
  with Bloodthirst's heal, Mortal Strike at 350% and Overpower at 150%,
  Arms wins 32% at 2450 health and 42% at 2500, Fury 55% and 67%,
  Protection 55% and 67%.
- Bloodthirst's heal: without it the Fury picker wins 25% of 20 seeds
  at 2500 health; with 0.2% a strike, 67% of 60, and 55% at 2450. A heal
  on every melee hit of the 1.x spell (5 hits a strike, Whirlwind's
  among them) gives Fury 85% to 95% whatever its size, from 0.05% a hit.

## Balance

No tree nodes, keystone 1, with `tools/balance.lua`'s pickers on seeds
no tuning looked at (tuned on i = 1-60 and others named below): for the
families, the 240 seeds i = 7001-7240, and for every picker the first 60
of them (i = 7001-7060), since one window of 60 seeds strays from the
240 by up to 6 points (Arms' four windows of 60 read 43% to 52%, against
46% over the 240);
`tools/feel.lua` on 20 (i = 1-20) and `tools/bossalone.lua` (5 seeds):

| Picker | Wins, i = 7001-7060 | Wins, i = 7001-7240 | Alive mean / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 53% | | 23.7 / 113 | 2278 |
| random | 60% | | | |
| arms | 47% | 46% | 23.9 / 112 | 2332 |
| fury | 62% | 61% | 22.4 / 93 | 2518 |
| protection | 60% | 58% | 24.0 / 105 | 2420 |
| always Skip | 0 of 60, at wave 13 (20), 14 (21) or 15 (19) | | | |

- The greedy picker takes the first starter in card order, Rend, so its
  runs are Arms runs with a wider mix of cards.
- Runs are lost late: of the families' 79 losses on i = 7001-7060, 73
  come on wave 19 or 20, the other 6 on 15 to 18.
- Always-Skip holds the ring on its starter alone (the sweep is most of
  its damage), but its Skips heal nothing and Ras Frostwhisper leads
  wave 10 with 2750 health and blows of 48: its tower's health runs out
  between waves 13 and 16 (16 in 1 of 100 runs, i = 1-100), where nearly
  every drafting run reaches wave 16 or later.
- The random picker wins about as often as the family pickers: its runs
  take the first starter and then whatever the draft offers, and nearly
  every card helps a tower that fights at the ring.
- Keystones 5 and 9 (i = 601-660, no gate): every family picker loses
  every run, at about wave 15 and 11.
- The generic Skip and greedy gate does not run (`noSkipGate`): the
  greedy picker wins about half its runs, under the gate's 16 of 24.
  The class's own test holds instead that always-Skip loses the first 8
  seeds, the greedy picker wins at least 8 of 24 and each family at
  least 3 of 12.
- Beyond 28 (i = 601-660): the attacks a run (tower shots and areas)
  whose target or centre lies beyond 28, and their share of all the
  attacks fired. Each is at a caster mid-cast, an elite or a boss, or is
  Intercept at a cast.

  | Picker | A run | Share | What lands beyond 28, a run |
  | --- | --- | --- | --- |
  | greedy | 28 | 3.1% | Intercept 13; Charge 8, Spearing Strike 4, the leap 2 |
  | arms | 23 | 2.7% | Intercept 13; Charge 5, Spearing Strike 4, the leap 1 |
  | fury | 22 | 2.8% | Intercept 12; the leap 9, Heroic Throw 0.5 |
  | protection | 26 | 3.1% | Intercept 12; Taunt 14 |
  | always Skip | 8 | 1.7% | Intercept 8 |

  Piercing Howl fires 15 times a run in the Fury runs that cast it (41
  of 60).
- Casts a run, in the runs that cast it (i = 601-660): Spearing Strike
  23 (Arms, 46 runs of 60), Charge 8 (Arms, 37 runs), Heroic Throw 19
  (Fury, 50 runs), the Improved Intercept leap 15 (Fury, 45 runs), Taunt
  22 (Protection, 54 runs), Intercept 18 to 26 in every run (12 in an
  always-Skip run, which ends by wave 16). Vanguard Charge and Last
  Stand come from tree nodes (13 and 14), which these runs leave out;
  the class's tests fire both.
- Where the damage lands (`tools/feel.lua`, 20 seeds from i = 1): Arms
  puts 97.5% of its damage on ordinary enemies within 28 (the sweep
  63.0%, Heroic Strike 19.9%, Spearing Strike 4.8%, Overpower 3.8%,
  Mortal Strike 3.6%); Fury 95.7% (Whirlwind 58.3%, Heroic Strike 23.0%,
  Cleave 6.6%, Dual Wield 4.3%, Bloodthirst 3.0%); Protection 98.8%
  (Thunder Clap 47.8%, Heroic Strike 22.2%, Revenge 21.2%, Shield Slam
  4.2%).
- Feel, the same seeds: deaths within 28 are 99.5% (Arms), 99.0%
  (Fury), 99.9% (Protection), and ticks with three enemies or more
  within 28 48.6%, 46.9%, 56.1%. The feel gates hold every family to the
  melee role, with an alive mean limit of 18, not 25, and a limit of 35%
  on the ticks with three or more within 28, not 40%: each family clears
  the ring every 3 to 9 s, so the board holds 22 to 24 enemies on
  average (23.9, 22.4, 24.0 here) and the ring holds three for fewer
  ticks than the default limits expect. The deaths within 28 show the
  fight is at the ring. The crowd shares clear 35% by 11.9 points or
  more (on 40 seeds: 48.8%, 46.7%, 54.9%); the alive means clear 18 by
  4.4 to 6.0, a count of enemies rather than a share.
- Execute fires little against the swarm: an ordinary enemy dies in one
  hit, so few stand at 20% health.
- Boss alone, against the real tower: Ramstein, Arms margin 6.43, Fury
  4.79, Protection 3.41; Aku'mai, Arms 5.44, Fury 6.28, Protection 4.02.
  Every margin is above the band's 2.6. Protection's time to kill is
  outside the 1.5x spread on both (x1.65 and x1.73 the reference). The
  boss-alone run is not tuned:
  the margin reads the tower's 2450 health
  against the end boss's damage, and that health is sized for the swarm
  that reaches the tower over 20 waves, so against an end boss alone it
  holds several times what the boss deals before it dies.
