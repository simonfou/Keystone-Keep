# Warrior

The Warrior's class content (`Content/Warrior.lua`, strings in
`Locales/enUS_Warrior.lua`, tests in `tests/classes/warrior.lua`): a
plate tower that fights at its wall, spends Rage on one ability a
second, and stands in the swarm that walks into it. It runs on
`Content.roster` (the murlocs, the Scourge, the Defias, the gnolls and
kobolds, the ogres and the demons, two families a run,
[enemies.md](../enemies.md)) with its rules, under which a Skip heals
nothing: every enemy walks into contact, and its ranged damage is the
casts it makes on its way in.

## Kit

- Unit 72: one rank-1 Heroic Strike. Tower 1955 health, Armor 70, 5%
  dodge, five spell slots. Ids from block 1.
- Heroic Strike, the base attack of all three families, is the kit card
  78: a 100% melee swing every 1.2 s at reach 20, at the strongest
  enemy still walking in within that reach, else the nearest.
  It has no fallback: while no enemy stands in reach, the tower waits.
  Its Rank cards raise it, and the Bladestorm pulse and the off-hand
  swings rank with it.
- Every MELEE row reaches 28 or less (its range or radius), apart from
  the leaps (Intercept, Charge, Vanguard Charge and the Improved
  Intercept leap), which take the warrior to a target out of reach. A
  strike cast on its own reaches 16, the design's melee reach; the swing
  reaches 20 (see the departures), and so do the counter-strikes
  (Revenge, the Challenging Shout counter) and the off-hand hit of a
  Whirlwind. A test holds the 16 and the swing's 20. A strike fired by a
  hit (Overpower, Sudden Death's Execute, the Weaponmaster Sword swing)
  lands on that hit's target whatever its own range: up to 20 from the
  tower off a swing or a ring clear, and up to 60 off a leap. Intercept
  and the Improved Intercept leap are melee hits, so Sudden Death and
  the Weaponmaster Sword answer them, on the leap's target. Cleave hits
  an enemy within 8 of a target in reach, so its hits land within 28;
  Revenge's splash, within 14 of an attacker in contact (14 from the
  tower at most: its radius 8 and a roster body's 6), lands within 28
  too. Songflower, the neutral card of +10% range and area radius a
  pick, moves every one of these bounds out with it.
- Beyond 28 the Warrior strikes only an enemy that shows why on the
  board: a caster mid-cast (its purple cast tint), an elite or a boss (its
  frame). It never strikes an enemy walking in without a cast under way,
  apart from a strike fired by a leap's hit: it lands on the leap's
  target, whose cast the leap may have stopped, so it can show neither.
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
    and the attacks beyond 28 are under 8% of all. Two more per family
    with every tree node hold the same, the tree's areas (Bladestorm's
    pulse, Unending Storm's Rend, the banner's taunt) and the strikes a
    leap's hit fires aside; those land within 60.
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
  enemies within 30 for 10 s. It stands 10 s, every 100 s.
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
| Fury | Whirlwind | Recklessness, every hit a critical strike and 20% more damage taken for 15 s (6); for those 15 s, 25% of the damage the tower deals heals it |
| Protection | Revenge, with Thunder Clap | Challenging Shout, every enemy on the field but the bosses silenced and a Revenge counter-strike on every melee hit, for 10 s (11) |

All three families fight at the ring: Heroic Strike is the base attack
of each, and the feel gates hold each one to the melee role.

- The attack that clears the ring comes with each family's starter, so
  a run has it from its first tick, before any pick:
  - Arms: Sweeping Strikes, on the Rend card. Every 10 s, once two enemies
    stand within 20, it spends 10 Rage on a 10 s buff of 9 charges.
    Each melee hit while a charge is left, with another enemy within 16
    of its target, sweeps the ring: 100% to up to 7 enemies within 20 of
    the tower, at most once a tick. The sweep spends no charge and no
    Rage. Each firing of a melee ability spends one charge, a whole
    Whirlwind or Thunder Clap one. Extra attacks (Overpower, Weaponmaster
    Sword, Sudden Death) and Victory Rush's later strike do not sweep; an
    extra attack still spends its charge. Rend's Rank cards raise the
    sweep with Rend.
  - Fury: Whirlwind, its starter: 140% to up to 24 enemies within 20,
    needs two, every 3 s, 25 Rage.
  - Protection: Thunder Clap, on the Revenge card: 80% within 20,
    attacks 20% slower for 10 s, every 6 s, 15 Rage. Revenge's Rank cards
    raise Thunder Clap with Revenge (+35% each): the family picker takes
    them early, and Thunder Clap is 48% of Protection's damage (see
    Runs).
  - Each ring clear kills a wave-1 forager (28 health at +1) and a
    skeleton (34 health, Armor 25) in one rank-1 hit: the sweep deals 72 (57
    through the skeleton's Armor), Whirlwind 120 with Berserker Stance
    (96), Thunder Clap 57 (45).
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
  other enemy within 8 of its target for 100%), Piercing Howl (50% slow
  within 30 for 6 s); talents Dual Wield (a 50% off-hand swing and an
  off-hand hit on each Whirlwind target), Enrage (30% of hits taken:
  +15% damage for 12 s), Flurry, Cruelty, Unbridled Wrath, Raging Blows
  (5 Rage off Whirlwind; it needs Whirlwind, so only a Fury run is
  offered it), Improved Intercept (its leap takes elites and bosses as
  well as casters).
- Protection: Revenge (+15% block; 192% to the attacker and the two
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
  Challenging Shout 15 s with counter-strikes at 150%, and the banner
  stands 17.5 s. Recklessness's 25% leech keeps its 15 s.
- Rallying Shout's banner stands 17.5 s, not 20 s. Keystone 5 is the
  first level whose points buy node 15 for the Protection build, and no
  Arms or Fury build buys it at any level. Over 480 runs of that build
  at keystone 5 with its nodes and its Keep bought (`tools/gate.lua play
  warrior valueS3`, each tree on a value table learned on it at keystone
  5 from 3840 random runs on i = 260001-263840), seeds i = 152001-152480
  and 153001-153480 win 33.1% and 35.6% with a 20 s banner, where the
  ladder aims at one in five ([design.md](../design.md), section 5,
  "Keystone levels"); 24.2% and 24.2% at 17.5 s, 21.2% and 22.9% at
  15 s, 21.9% and 24.4% at 12.5 s, and 20.0% and 20.8% with the banner's
  own 10 s. Without its second counter-strike the node reads 34.0% and
  34.4%, and without its longer shout 29.6% and 32.3%: the banner is
  nearly all of its worth. At 17.5 s, seeds i = 240961-241440 read 24.4%
  (33.1% at 20 s), and keystone 6 reads 12.9% and 16.7% on the first two
  windows, on tables learned at that level.
- Each branch has five nodes, its ultimate's first: Anger Management is an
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
  - Last Stand: once a run, under 25% health, a heal of 8% and a
    Thunder Clap at Thunder Clap's rank (Revenge's). Its Thunder Clap
    needs an enemy within 20, so it waits for one. It is the run's one
    emergency heal: a run that falls under 25% gets it once.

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
- Last Stand heals 8% with a Thunder Clap, once a run, where the spell
  adds 30% health for 20 s on a cooldown of minutes.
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
  then the nearest enemy, rather than the healthiest enemy in reach.
- Pummel and Intimidating Shout are not cards: Intercept and Shield Bash
  are the interrupts, and Concussion Blow and Charge the stuns.
- Cleave reaches the nearest other enemy within 8 of the one hit,
  rather than one beside it. The Cleave row's own range is never read.
- Sweeping Strikes' sweep is an area around the tower, fired as a cleave
  of the melee hit that sets it off: 1.x Sweeping Strikes strikes one
  more enemy, and the ring holds a pack.
- Taunt makes a monster attack the warrior, and every roster enemy
  already walks into the tower: the card's effect is the cast it costs a
  caster, which stops and starts its cast cooldown over. It deals no
  damage.
- A stopped cast's caster waits its whole cast cooldown again, 4 to 12 s
  on the roster (the 4 s of Old Murk-Eye, Bazil Thredd and Gruff
  Swiftbite the shortest). Taunt's and Shield Bash's 3 s lockouts end
  inside it, so on this roster they change nothing and the faces leave
  them out.
- Challenging Shout makes every monster around attack the warrior: on a
  field where all of them already walk in, it stops every cast on the
  field but the bosses' and locks them out for 10 s, the class's one
  field-wide lockout. It fires once, as the ultimate's buff starts.

## Departures from the design's numbers

Each one is measured; the design's number comes first. A win rate below
is the value picker's with the family's starter forced, on
i = 20001-20120 with the balance gate's value table (`tools/gate.lua
play warrior valueS<k> 20001 120 <outdir> table=<the default gate's
WARRIOR-T1920-21001.txt>`, read with `tools/gate.lua summary`) and the
tower's 1955 health, with only the line's own numbers changed. With
the numbers as they are, those seeds read 34.2% with Arms, 20.0% with
Fury and 36.7% with Protection.

- Mortal Strike 250% and Overpower 150%; here 500% and 350%. The Arms
  starter's sweep is most of the family's damage, and a run that never
  drafts keeps it too, so the drafted Arms cards carry the family's lead
  over such a run. At the design's 250% and 150%, Arms wins 25.0%. A
  faster sweep (every 8 s, not 10 s) lifts Arms to 59.2%, with the run
  that never drafts still ending on wave 12 at the median.

- Sweeping Strikes: the next 5 melee hits strike one more enemy within
  16, every 10 s, a draftable spell; here the Arms starter carries it,
  9 hits each sweep up to 7 enemies at the ring, every 10 s, and its
  card is a talent that sweeps one more enemy per pick. It ranks with
  Rend, the card that carries it. Arms has no other attack that clears
  the ring: with a sweep of 1 enemy on 5 hits every 10 s, Arms wins no
  run, and its runs end on wave 7 at the median.
- Thunder Clap: a Protection spell card of 60% with Rank cards of its
  own; here the Revenge starter carries it at 80%, it ranks with Revenge,
  and its card is a talent of +30% Thunder Clap damage. With Thunder Clap
  held back (it waits for 64 enemies in its circle), Protection wins no
  run, and its runs end on wave 12 at the median.
- Revenge 120%, here 192%. With Thunder Clap's 80%, it brings the
  Protection starter up to the others: with Revenge at 120% and Thunder
  Clap at 50%, Protection wins 18.3%.
- Whirlwind strikes up to 8 enemies every 8 s for 100%, here up to 24
  every 3 s for 140%. A pack of the roster's swarm fills the ring by the
  dozen: with up to 8 every 8 s at 100%, Fury wins no run, and its runs
  end on wave 12 at the median. The 140% raises the Fury starter toward
  the others: with up to 24 every 3 s at 100%, Fury wins 15.8%.
- The stances are drafted in the design, one held at a time; here each
  comes with its family's starter and stays for the run.
- Defensive Stance gives +10% block and 10% less damage taken in the
  design, here 5% less damage taken alone (Revenge keeps its own +15%
  block). Held from the first tick with the starter, the design's
  numbers put Protection at 66.7%, 32.5 points or more over the other
  two starters.
- Cleave costs 10 Rage, here none: it is the same swing on a second
  target.
- Bloodthrill +10% per pick, here +5%: with three picks and Rend always
  on the boss, Overpower carried the Arms boss fight alone.
- Shield Block 2 sure blocks, here 1.
- Gore Drinker heals 1% per hit, here 0.4%: at 1% the Fury tower healed
  nearly all the boss's damage.
- Last Stand once a wave for 30%; here once a run for 8%. A 30% heal at
  every wave decided the run: over 480 runs of the Protection build at
  keystone 5 with its nodes and its Keep bought (`tools/gate.lua play
  warrior valueS3`, seeds i = 152001-152480), the build won 77% with the
  card and 26% with the card removed. At 8% once a run it won 33%, and
  24% once Rallying Shout's banner stood 17.5 s, not 20 s (see Tree).
- Berserker Rage at five enemies at the ring, here three, so it fires in
  normal play.
- Shield Bash's bash deals 50%: the design gives Shield Bash no damage.
- Heroic Strike reaches 16 and takes the nearest enemy; here it reaches
  20, the radius of the ring clears, and takes the strongest enemy still
  walking in before the nearest. A zombie crosses the last 5 units
  before contact in 13 ticks, under the swing's 24, and the nearest
  enemy is most often one already in contact: a swing at reach 16
  seldom meets a zombie before it bursts on the tower. At reach 16 on
  the nearest enemy, Rend, Whirlwind and Revenge forced win 7.5%, 8.3%
  and 12.5%.
- The plate tower has 1955 health and Armor 70, the most Armor of any
  tower (the mail towers carry 40 to 50). Every enemy that reaches the
  tower costs at least 1 health a hit, and the roster's swarm stands
  there by the dozen. The tower does not heal between waves, and on the
  roster's rules a Skip heals nothing, so its health is the budget of
  the whole run, and the runs are decided at the end boss on wave 20.
  The health is the one the balance gate places (see Balance): a run
  drafted by card value wins 36% to 40%, by the value table. One step of
  3% of it moves that by 7.5 to 14.1 points: on i = 20001-20120, with
  one value table, the value picker wins 50.8% at 2014 health, 36.7% at
  1955 and 29.2% at 1896.
- Bloodthirst heals once a strike, where the 1.x spell heals on each of
  the next 5 melee hits (Whirlwind's among them), so that the heal does
  not grow with the crowd at the ring. The value picker with Fury
  forced, with 0.2% a strike, drafts Bloodthirst in 8 of its 120 runs,
  and without the heal those seeds win as often (20.0%).

## Balance

These readings were taken before keystone 1 was eased to 90% of the
ladder's enemy strength (rules version 44) and are held to the ladder's
limits. The nine classes' readings on the eased level are in
[classes.md](../classes.md#the-balance-gate).

Keystone 1, no tree nodes, nothing bought.

### Balance numbers

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh warrior <outdir>`) on its default windows: the rows read
on i = 23001-23240 (the scripts on its first 120), the value picker's
table learned from 1920 random runs on i = 21001-22920, the spread table
from 1920 on i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 3 (1.2%) |
| G2 value picker | value: table, spread table, mean | 77 (32.1%), 68 (28.3%), mean 30.2% |
| G3 themes | value with Rend, Whirlwind, Revenge forced | 84 (35.0%), 39 (16.2%), 77 (32.1%): fails |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 12 |
| G5 scripts and rules, of 120 | arms, fury, protection, greedy, breadth | 1, 0, 0, 0, 3 |
| G6 no prescribed build | the 200 wins of the value picker and the forced starters | 200 distinct card sets (100.0%), mean Jaccard 0.40, 197 (98.5%) with two cards or more of another family |
| G7 forced starters | each at most 50% | 35.0%, 16.2%, 32.1% |

- G3 fails on this window: forced Whirlwind wins 39 of 240 (16.2%),
  under the floor of 20%. G2 passes, but the mean of the two tables,
  30.2%, is under the placed band of 35-45%; the two tables lie 3.8
  points apart. G8 prints "not read": 53 to 66 runs a threat. The class
  is placed on the wide windows (below).
- The value picker opens Revenge in every run. Its wave picks fall
  34.5% in the starter's family, 41.2% in another family, 15.1% on
  neutral cards and 9.3% on kit Rank cards; the random picker's 42.3%,
  39.6%, 13.1% and 5.0%.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 94.1%, 79.1%, 66.2%; random 93.4%, 80.7%, 70.8%; the value picker
  93.8%, 82.8%, 74.5%. By wave 9 a run drafted by card value holds 8.3
  points more health than no draft, a random draft 4.6. The random
  picker's losses end on wave 15 at the median, the value picker's on
  20.
- Cards in at least 80% of the value picker's wins under every starter:
  Dual Wield.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

**Placement.** The class is placed on the wide windows
([classes.md](../classes.md#the-balance-gate)): `tools/gate.sh warrior
<outdir> report=101001 n=1920 learn=103001 runs=3840 spread=107001`
reads the value picker at 750 and 789 wins of 1920 for its two tables
(39.1% and 41.1%, mean 40.1%), the forced starters at 40.4% (Rend),
21.9% (Whirlwind) and 39.1% (Revenge), and G8's cells (value, both
tables) at 40.9% on Swarms, 44.7% on Casters, 34.0% on Zombies and
40.9% on Brutes. Every row passes there; forced Whirlwind sits 1.9
points over its floor. The same command with `report=161001` reads a
mean of 38.7% and Brutes 35.9%, every row passing. On this page's
report window, the wide windows' tables (`tools/gate.sh warrior
<outdir> report=23001 n=240 learn=103001 runs=3840 spread=107001`) read
a mean of 41.9% and forced Whirlwind 57 of 240 (23.8%), every row
passing: the G3 failure above comes with the tables learned from 1920
runs.

The reading depends on the tables. With two other tables of the same
size (`learn=30001 spread=33841` in the first command), the same report
window reads the value picker at 693 and 700 wins of 1920 (36.1% and
36.5%, mean 36.3%) and forced Whirlwind at 23.5%, and `report=231001`
with those tables reads a mean of 35.9% (34.9% and 36.8%) and forced
Whirlwind at 23.2%, every row passing on both: the class sits between
the floor of the placed band and its middle, by the table. Forced
Whirlwind is the weak opener on every reading here, 16.2% to 23.8%, and
on the wide windows it is on no run threat the best starter or within 5
points of the best (G8's line on the starters).

### Runs

`tools/feel.lua` on 20 seeds (i = 1-20) and `tools/bossalone.lua` (5
seeds):

| Picker | Wins, i = 1-20 | Mean wave | Alive mean / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 0% | 15.2 | 20.5 / 88 | 1980 |
| arms | 0% | 15.2 | 20.6 / 92 | 1996 |
| fury | 0% | 14.8 | 20.1 / 82 | 1999 |
| protection | 0% | 16.9 | 22.5 / 102 | 2004 |

- The greedy picker takes the first starter in card order, Rend, so its
  runs are Arms runs with a wider mix of cards.
- A family script loses nearly every run: it takes its family's cards in
  card order, whatever they are worth.
- Always-Skip holds the ring on its starter alone (the sweep is most of
  its damage), but its Skips heal nothing and Ras Frostwhisper (Gilnid
  where the Defias hold the heavy half, Hamhock where the ogres do, Lord
  Banehollow where the demons do) leads wave 10 with 4400 health and
  blows of 76: its tower's health runs out on wave 12 (100 of 100 runs,
  i = 1-100, `tools/balance.lua skip,random 1 100 WARRIOR`), where 72 of
  the random picker's 100 runs reach wave 14 or later.
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  each on wave 12, and the random picker wins 6 of the first 60, at
  most 21 (`randomGate`).
- Beyond 28: the class test plays two runs a family (i = 201-202) and
  prints the tower's strikes whose target lies beyond 28
  (`KK_CLASS=WARRIOR tools/test.sh`): 60 of 1077 attacks (5.6%) for
  Arms, 49 of 739 (6.6%) for Fury, 22 of 1023 (2.2%) for Protection.
  Each is at a caster mid-cast, an elite or a boss, or is Intercept at a
  cast. Vanguard Charge and Last Stand come from tree nodes (13 and 14),
  which these runs leave out; the class's tests fire both.
- Where the damage lands (`tools/feel.lua`, 20 seeds from i = 1): Arms
  puts 97.5% of its damage on ordinary enemies within 28 (the sweep
  62.7%, Heroic Strike 24.5%, Spearing Strike 3.9%, Mortal Strike 2.6%,
  Overpower 1.6%); Fury 96.1% (Whirlwind 59.7%, Heroic Strike 25.0%,
  Cleave 6.6%, Dual Wield 2.6%, Intercept 1.9%); Protection 98.9%
  (Thunder Clap 48.2%, Heroic Strike 23.9%, Revenge 21.4%, Shield Slam
  2.9%).
- Feel, the same seeds: deaths within 28 are 99.6% (Arms), 99.3%
  (Fury), 99.9% (Protection), and ticks with three enemies or more
  within 28 45.7%, 46.3%, 53.6%. The feel gates hold every family to the
  melee role, with an alive mean limit of 18, not 25, and a limit of 35%
  on the ticks with three or more within 28, not 40%: each family clears
  the ring every 3 to 10 s, so the board holds 20 to 23 enemies on
  average (20.6, 20.1, 22.5 here) and the ring holds three for fewer
  ticks than the default limits expect. The deaths within 28 show the
  fight is at the ring. The crowd shares clear 35% by 10.7 points or
  more (on 40 seeds: 46.9%, 47.1%, 53.4%); the alive means clear 18 by
  2.1 to 4.5, a count of enemies rather than a share (on 40 seeds 21.2,
  21.3, 22.8: by 3.2 to 4.8). Fury's is the lowest here, and its runs
  end soonest: the waves that hold the most enemies come late.
- Execute fires little against the swarm: an ordinary enemy dies in one
  hit, so few stand at 20% health.
- Boss alone, against the real tower (`tools/bossalone.lua warrior`,
  keystone 5, 5 seeds), the same against each end boss of a slot:
  against a heavy end boss (Ramstein, Captain Greenskin, King Gordok or
  Lord Kazzak), Arms margin 11.57, Fury 10.40, Protection 6.47; against
  a light one (Aku'mai, Edwin VanCleef or Hogger), Arms 8.73, Fury
  10.13, Protection 8.35. Protection's times to kill are past x1.5 the
  roster's references of 1071 and 1037 ticks on both (x1.51 and x1.58),
  Fury's and Arms's inside (x1.40 and x1.42, x1.01 and x0.93). The
  boss-alone run is not tuned: the margin reads the tower's 1955 health
  against the end boss's damage, and that health is sized for the swarm
  that reaches the tower over 20 waves.
