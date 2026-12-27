# Paladin

The Paladin's class content (`Content/Paladin.lua`, strings in
`Locales/enUS_Paladin.lua`, tests in `tests/classes/paladin.lua`): a
plate tower of Holy melee. Holy Strike swings at whatever reaches the
ring, Consecration burns the ground around it, one Seal changes every
swing, and Judgement throws that Seal at a caster, an elite or the
toughest enemy in reach. The families build on it with Holy Shock and
Exorcism (Holy), a shield, blocks and blows that answer the enemies at
the ring (Protection), or a faster, heavier Judgement and execute
(Retribution). It runs on `Content.roster` (the murlocs, the Scourge,
the Defias, the gnolls and kobolds, the ogres and the demons, two
families a run, [enemies.md](../enemies.md)) with its rules, under which
a Skip heals nothing: every enemy walks into contact, and its ranged
damage is the casts it makes on its way in.

## Kit

- Unit 40: one rank-1 Holy Strike. Tower 1700 health, Armor 60, 5%
  dodge, five spell slots. Ids from block 2. A plate tower: more Armor
  than the mail towers (40 to 50), sized to stand in the
  swarm at the ring, where every body that reaches it costs at least 1
  health a hit.
- **Holy Strike**, the base attack of all three families, is the kit
  card 679: 100% Holy every 0.8 s at the nearest enemy within 24. It has
  no fallback: while no enemy stands in reach, the tower waits. The run
  owns it from the start and drafts its Rank cards.
- **Consecration**, the kit card 26573, owned from the start: 25% Holy
  to every enemy within 28 every 1 s, and every 8 s a second pulse of
  25% on the 4 nearest within 28. It is the ring clear of all three
  families, from the first wave on, and it drafts its Rank cards.
- **Judgement**: every 8 s within 60, at the nearest casting enemy, else
  the nearest elite or boss, else the enemy with the most health left,
  walking in, standing or held by a stun. With none within 60, it
  waits. It deals nothing itself: the Seal that holds the slot answers
  its cast with a judgement of its own on the same target.
- **The Seal slot**: one Seal at a time, a slot ward of the Earth element
  with no life and no look. Seal of Righteousness, the kit card 21084,
  holds it from the start and offers its Rank cards. Each Seal adds its
  effect to every Holy Strike hit and answers Judgement with its
  judgement. The six Seals share `maxRank` 4, so a change of Seal keeps
  the slot's rank, and a Seal's judgement and strike take that rank.
  Every ability works under every Seal: a Seal only changes what the
  swings and the judgements add. The draft is the only way to change
  Seal, and a replaced Seal, Righteousness included, can be drafted back.
- **Hammer of Justice**, the interrupt: every 15 s, a casting enemy
  within 60 loses its cast and is stunned for 2 s. A boss is never
  stunned; its cast is still cancelled.
- **Light's Hammer**, the placeable, opened by the root node 16: a ward of
  170 health (10% of the tower's) dropped within 80 for 14 s, every
  60 s. Every 2 s it deals 30% Holy and a 50% slow for 2 s to every
  enemy within 20.
- **Slots**: five spell slots. The Seals take the Seal slot, not a spell
  slot.
- **Counters**: Swift Judgement (3 swings), Reckoning's stored swings (4)
  and Templar's Bulwark's store (what the shield absorbed, 1700 at most).
- Every MELEE row reaches 28 or less with its splash: Holy Strike (24),
  Hammer of the Righteous (16, its splash 12) and Divine Storm (24). A
  test holds it. Songflower, the neutral card of +10% range and area
  radius a pick, moves these bounds out with it.
- Beyond 28 every family acts only on an enemy that shows why on the
  board: a caster mid-cast (its purple cast tint), an elite or a boss (its
  frame), or an enemy a stun holds (its tint). Judgement is the
  exception: with none of those in reach it takes the enemy with the
  most health within 60, so that a zombie or a Horror walking in is
  struck before it reaches the tower.
  - Judgement's own cast, its Seal's judgement and Righteous Fury's
    mark land on Judgement's target; Righteous Fury's marks around it
    take only enemies that stand, Hammer of Wrath only enemies that do
    not walk in, and Avenger's Shield, with no caster mid-cast, elite
    or boss in reach, only one that stands.
  - Holy Shock, Light's Vigil and Exorcism reach 60 and take a caster
    mid-cast, an elite or a boss there (see Holy); with none, an enemy
    at the ring, else they wait. They do so in any family that drafts
    them.
  - Hammer of Justice stops casts.
  - A test plays three runs of each family, of Protection and
    Retribution with Holy Shock, Light's Vigil and Exorcism owned, and of
    a tree loadout per branch (Glimmer of Light and Twin Vigil; Avenger's
    Shield; Avenging Wrath kept up a third of the time, and the Art of
    War). It watches every strike of a tower ability beyond 28, power 0
    included. Hammer of Justice, the two ultimates that hit every enemy
    on the board, the bounces of Avenger's Shield (a thrown arc),
    Judgement with what answers it on its target (its Seal's judgement
    and Righteous Fury's mark on the target, by their ids), and
    Songflower's own bound aside, each one is on an enemy that shows
    why. In the runs of Protection and Retribution with no Holy card and
    no tree, the attacks beyond 28 are under 12% of all, and under 5% of
    all without Judgement's and its answers'.
- The states a 1.x Paladin always has: a Seal (Righteousness from the
  start, and the Protection and Retribution starters are Seals, Fury and
  Command). Retribution Aura is a card, a choice the 1.x class makes too;
  the Blessings and the other Auras are not cards (see Not in the card
  set).

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Holy | Holy Shock | Holy Wrath: 600% Holy to every enemy, double on Undead and Demons, and a 2 s stun (1) |
| Protection | Seal of Fury | Templar's Bulwark: a shield of the tower's base health for 8 s; broken or run out, 300% of Holy Strike plus all it absorbed on every enemy (6) |
| Retribution | Seal of Command | Avenging Wrath: for 13 s, +30% damage, Judgement every second and Hammer of Wrath on any enemy that stands (11) |

Holy Wrath reads Holy Shock's rank and the Bulwark's burst Holy Strike's.
An ultimate's hits deal 25% to a boss; a boss is never stunned. Against a
boss, Avenging Wrath's damage counts for a quarter and Judgement keeps its
own pace.

Holy Wrath's double damage and Exorcism's sure crit read the Unholy
mark, which only Undead and Demons carry. On the roster two families
carry it, both in the heavy half: the Scourge, Undead but for its
Plagued Rat (a Beast), and the demons, every one a Demon, their Legion
Hound included. A run whose heavy half is the Scourge or the demons
meets enemies they read; a run whose heavy half is the Defias or the
ogres holds none: there Holy Wrath deals its plain damage and Exorcism
crits at the tower's crit chance alone. Their faces are the same in
every run, and the starter draft's title names the run's two families
before the first pick.

Every Paladin ability takes the default rank step: +35% of its rank-1
power per rank.

Three Seals belong to no family: Seal of Wisdom, Seal of the Crusader and
Seal of Justice. Like Seal of Righteousness, they are baseline Seals every
build can take (see Departures); each is listed below with the family it
serves best.

### Holy

- **Holy Shock** (starter): 450% Holy every 5 s within 60, at the
  nearest enemy carrying Light's Vigil, else the nearest caster
  mid-cast, else the farthest enemy at the ring; with none, it waits.
- **Light's Vigil** (Uncommon, needs Holy Shock): every 8 s, a mark on
  the elite or boss with the most health within 60, else on the enemy
  with the most health at the ring that neither casts nor is held, one
  at a time, for 30 s. Holy Shock spends it for +150% and is ready again
  at once.
- **Exorcism**: 600% Holy every 10 s within 60, at the caster mid-cast
  with the most health, else the elite or boss with the most health,
  else the enemy at the ring with the most health; a sure crit on Undead
  and Demons.
- **Seal of Wisdom** (no family): each Holy Strike hit has 20% to take 1 s
  off Holy Shock and Exorcism. Judgement: 300%.
- **Holy Power**: +10% crit chance to Holy Shock and Holy Strike per pick,
  two picks.
- **Illumination** (Uncommon, needs Holy Shock): a crit of Holy Shock or
  Exorcism takes 1 s off Holy Shock.
- **Divine Favor** (Rare, needs Holy Shock): every 20 s, the next Holy
  Shock within 20 s is a sure crit.
- **Infusion of Light** (Uncommon, needs Exorcism): a Holy Shock crit takes
  3 s off Exorcism.
- **Purifying Power** (Uncommon, needs Exorcism): Exorcism twice as fast.
- **Divine Precision**: Holy spells ignore 30% of Armor.
- Tree-gated: **Glimmer of Light** (Rare, node 2, needs Holy Shock), each
  Holy Shock hit leaves a Glimmer for 15 s, and each Holy Shock deals
  125% at its rank to the 3 nearest Glimmered enemies within 28, its own
  target included.

### Protection

- **Seal of Fury** (starter): each Holy Strike hit adds 20% Holy, and
  7.5% of the hits add 1 (2.5% of U) to a shield of at most 10% of the
  tower's health (170), up for 30 s from its last gain. Judgement: 150%,
  a 50% slow and the Judged mark for 8 s.
- **Holy Shield** (Uncommon): raised once an enemy stands at the ring
  (within 20), every 10 s: +30% block for 10 s or 4 blocks, and each
  block strikes the attacker for 150%.
- **Retribution Aura**: 40% Holy back at each melee attacker, every hit.
- **Hammer of the Righteous** (Uncommon): 150% Holy every 6 s at a Judged
  enemy within 16, else the nearest, and the 3 nearest within 12 of it;
  +30% on Judged enemies.
- **Fury Burst** (Uncommon, needs Seal of Fury): when the Fury shield
  breaks, 400% Holy to every enemy within 28.
- **Righteous Fury** (needs Seal of Fury): as Judgement fires, before the
  Seal's judgement lands, its target takes the Judged mark and a 50% slow
  for 8 s (renewed when it carries them already), then so do the 2
  nearest unjudged enemies within 20 of it that stand. It works under
  every Seal.
- **Reckoning** (Uncommon): each hit taken has 10% to store a swing, 4 at
  most. A Holy Strike hit releases one stored swing, whose hit releases
  the next, down to the trigger depth: 3 per swing.
- **Sacred Duty** (needs Seal of Fury): 20% more of the Holy Strike hits
  add 1 to the Fury shield per pick, two picks: 27.5% with one, 47.5% with
  both.
- Tree-gated: **Avenger's Shield** (Rare, node 7), 200% Holy every 15 s
  within 60 at a casting enemy, else an elite or a boss, else the nearest
  enemy that stands, bouncing to 2 more within 14 of each; +30% on Judged
  enemies, and every enemy hit is silenced for 3 s.

Holy Shield, Retribution Aura and Reckoning answer hits on the tower;
Fury Burst and Sacred Duty grow the Fury shield. They are the class's
retaliation and defence cards: the boss-alone measure leaves them out.

### Retribution

- **Seal of Command** (starter): each Holy Strike hit has 35% to add 70%
  Holy. Judgement: 450%, double on a stunned enemy.
- **Seal of the Crusader** (no family): Holy Strike 40% faster and 20%
  weaker. Judgement: 300% and 20% more Holy damage taken for 40 s.
- **Seal of Justice** (no family): each Holy Strike hit has 10% to stun
  for 2 s. Judgement: 300% and a 2 s stun, which stops a cast.
- **Hammer of Wrath** (Uncommon): 300% Holy every 6 s within 60 at the
  enemy with the lowest share of health among those at or under 20%
  that do not walk in (at the ring, mid-cast or held by a stun); under
  Avenging Wrath or the Art of War, any enemy that stands and no stun
  holds.
- **Divine Storm** (Uncommon): 120% Holy to every enemy within 24, every
  10 s.
- **Improved Judgement**: Judgement 25% faster per pick, two picks.
- **Swift Judgement**: every third Holy Strike makes Judgement ready.
- **Sacred Arbiter**: +20% Holy Strike damage, and Judgement's statuses,
  slows and stuns last twice as long (the Judged mark, the Crusader's
  Holy taken, Justice's stun).
- **Vengeance** (Uncommon): each crit gives +5% damage for 30 s, 3
  stacks.
- **Conviction**: +5% Holy Strike crit chance per pick, three picks.
- Tree-gated: **Twist of Light** (Rare, node 12), each Judgement makes the
  next Holy Strike within 8 s apply the Seal's strike twice.

## Tree

The root and 5 nodes per branch.

| Id | Branch | Cost | Node | Effect |
| --- | --- | --- | --- | --- |
| 1 | Holy | 1 | Holy Wrath | the ultimate |
| 2 | Holy | 2 | Glimmer of Light | opens the card |
| 3 | Holy | 2 | Twin Vigil | a tick after each Light's Vigil, a second mark within 28 on the elite or boss with the most health without one, else on the enemy with the most health without one that no stun holds |
| 4 | Holy | 3 | Wrath of the Light | +50% Holy Wrath, which makes Holy Shock ready; each Holy Shock hit heals the tower 0.3% of its health |
| 5 | Holy | 3 | Hallowed Hammer | Light's Hammer lasts 4 s longer, and each pulse leaves +20% Holy damage taken until the next |
| 6 | Protection | 1 | Templar's Bulwark | the ultimate, with its burst |
| 7 | Protection | 2 | Avenger's Shield | opens the card; Hammer of Justice every 10 s |
| 8 | Protection | 2 | Templar's Oath | +50% to the Bulwark's shield and to its 300% |
| 9 | Protection | 3 | Blessed Ground | Consecration within 34, Light's Hammer's radius +20% |
| 10 | Protection | 3 | Holy Bastion | +50% Holy Shield damage |
| 11 | Retribution | 1 | Avenging Wrath | the ultimate |
| 12 | Retribution | 2 | Twist of Light | opens the card |
| 13 | Retribution | 2 | Art of War | a Holy Strike crit lets the next Hammer of Wrath within 20 s hit any enemy that stands; the tower takes 8% less from each hit (Mitigation) |
| 14 | Retribution | 3 | Long Arm of the Law | Judgement reaches 80 |
| 15 | Retribution | 3 | Crusade | Avenging Wrath lasts 7 s longer |
| 16 | root | 2 | Light's Hammer | the placeable, after any ultimate |

Improved Hammer of Justice is no node of its own: its shorter cooldown
comes with node 7, so the Protection branch keeps five nodes.

## Balance

These readings were taken before keystone 1 was eased to 90% of the
ladder's enemy strength (rules version 44) and are held to the ladder's
limits. The nine classes' readings on the eased level are in
[classes.md](../classes.md#the-balance-gate).

Keystone 1, no tree nodes, nothing bought.

### Balance numbers

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh paladin <outdir> pair=1`) on its default windows, every
run under the murlocs and the Scourge, whose Undead carry the mark that
Holy Wrath and Exorcism read (as in pairs 2 and 4, the other two of the
eleven pairs whose heavy half is the Scourge). The demons' Demons carry
it too, in pairs 9, 10 and 11, whose heavy half is the demons; a run
whose heavy half is the Defias or the ogres (pairs 3 and 5 to 8) holds
no such enemy and wins less.
The rows read on i = 23001-23240 (the scripts on its first 120), the
value picker's table learned from 1920 random runs on i = 21001-22920,
the spread table from 1920 on i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 2 (0.8%) |
| G2 value picker | value: table, spread table, mean | 94 (39.2%), 87 (36.2%), mean 37.7% |
| G3 themes | value with Holy Shock, Seal of Fury, Seal of Command forced | 94 (39.2%), 56 (23.3%), 106 (44.2%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11 |
| G5 scripts and rules, of 120 | holy, protection, retribution, greedy, breadth | 3, 0, 7, 2, 1 |
| G6 no prescribed build | the 256 wins of the value picker and the forced starters pooled | 255 distinct card sets (99.6%), mean Jaccard 0.44, 99.6% with two cards or more of another family |
| G7 forced starters | each at most 50% | 39.2%, 23.3%, 44.2% |

- Every row passes on these windows, and the two tables lie 2.9 points
  apart. G8 prints "not read": 53 to 66 runs a threat.
- The value picker opens Holy Shock in every run. Its wave picks fall
  24.3% in the starter's family, 45.7% in another family, 19.7% on
  neutral cards; the random picker's 32.6%, 38.5% and 21.8%.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 91.7%, 73.2%, 57.7%; random 91.9%, 76.6%, 65.7%; the value picker
  92.4%, 80.7%, 72.4%. The random picker's losses end on wave 14 at the
  median, the value picker's on 19.
- Cards in at least 80% of the value picker's wins under every starter:
  Holy Shock, Exorcism and Swift Judgement.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

**Placement.** The class is placed on the wide windows
([classes.md](../classes.md#the-balance-gate)), `tools/gate.sh paladin
<outdir> report=101001 n=1920 learn=103001 runs=3840 spread=107001
pair=1`. Wins of 1920: the value picker 786 (40.9%) with its table and
783 (40.8%) with the spread table, a mean of 40.9%; Holy Shock, Seal of
Fury and Seal of Command forced 786 (40.9%), 609 (31.7%) and 942
(49.1%). G8, the value picker on both tables by run threat: Swarms
58.8%, Casters 45.6%, Zombies 30.5%, Brutes 28.7%. Every row passes
there. The second report window (`report=161001`, the same tables and
pair) reads a mean of 41.8%, every row passing; two readings sit within
2 points of their bound on both windows: Seal of Command forced, 49.1%
and 49.2% (at most 50%), and the Swarms cell, 58.8% and 59.3% (at most
60%).
With Seal of Command's judgement at 450% (here, from 500%), the gate's
independent tables (`tools/gate.sh paladin <outdir> report=101001 n=1920
learn=30001 runs=3840 spread=33841`) read Seal of Command forced 45.5% and
Seal of Fury forced 20.4%, both within G7 and G3 (at most 50%, and at least
20%); the value picker reads 41.2% and 34.4% on the two tables, mean 37.8%.
Seal of Fury sits 0.4 points over its floor, so a change to the Seals or
the cards around them can take it under.

### Runs

`tools/feel.lua` on 20 seeds (i = 1-20) and `tools/bossalone.lua` (5
seeds):

| Picker | Wins, i = 1-20 | Mean wave | Alive mean / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 0% | 14.2 | 20.4 / 93 | 1708 |
| holy | 0% | 14.8 | 20.6 / 84 | 1717 |
| protection | 0% | 13.2 | 18.5 / 81 | 1775 |
| retribution | 0% | 13.1 | 19.5 / 85 | 1709 |

- The greedy picker takes the first starter in card order, Holy Shock, so
  its runs are Holy runs with a wider mix of cards.
- A family script loses nearly every run: it takes its family's cards in
  card order, whatever they are worth.
- Always-Skip holds the ring on the kit (Holy Strike, Consecration and
  Judgement under Seal of Righteousness) and the first starter, Holy
  Shock, which it takes before it Skips every draft, but its Skips heal
  nothing: its tower's health runs out on wave 11 in all 60 runs of
  i = 1-60 (`tools/balance.lua skip,random 1 60 paladin`), where 34 of
  the random picker's 60 runs reach wave 13 or later.
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  on waves 11 and 12, and the random picker wins 4 of the first 60, at
  most 21 (`randomGate`).
- Consecration carries about half or more of every family's damage
  (59.1%, 50.4% and 58.1%), Holy Strike 13.3% to 17.8%; Holy Shock 10.5%
  and Exorcism 4.1% of Holy's, Retribution Aura 8.8% of Protection's,
  Seal of Command's judgement 13.8% of Retribution's. 96% to 98% of the
  ordinary deaths fall within 28.
- A rank-1 Consecration pulse deals 10 (8 through a skeleton's Armor):
  3 pulses kill a wave-1 forager at +1, 5 a skeleton. One Holy Strike swing,
  the strike and its Seal's strike, kills either: 40 under Seal of
  Righteousness; under Seal of Fury 40 on a forager, 38 on a skeleton.
- Protection's Fury shield takes 1-health hits of the bodies at the ring:
  it absorbs 2.3% of the damage taken.
- Feel gates, all three the melee role's with lower crowd limits: on the
  20 seeds Holy holds 20.6 enemies on average and 3 or more within 28 on
  48.5% of the ticks (limits 18 and 30), Protection 18.5 and 42.3% (16
  and 22), Retribution 19.5 and 48.4% (18 and 26); on 40 seeds
  (i = 1-40) 21.4 and 49.3%, 18.4 and 43.7%, 21.1 and 47.8%; on the
  gates' own seeds (`tools/feel.lua paladin family1,family2,family3 1
  gate`) 20.9 and 49.4%, 19.6 and 43.0%, 20.7 and 48.2%. Consecration
  thins the ring every second, so the role's 25 and 40% would measure
  the kit, not the family. The crowd shares clear their limits by 18
  points or more; the alive means, a count of enemies, by 1.5 to 2.6 on
  20 seeds and 2.4 to 3.4 on 40: the family scripts' runs end on wave
  13.1 to 14.8 on average, before the waves that hold the most enemies.
- Boss alone at keystone 5 (`tools/bossalone.lua paladin`, 5 seeds),
  against the real tower: margins 11.18 (Holy), 2.28 (Protection) and
  4.70 (Retribution) on Ramstein and Lord Kazzak, who carry the Unholy
  mark that Holy Wrath and Exorcism read; the same but Holy's 8.50 on
  Captain Greenskin and King Gordok, where Holy kills in 997 ticks
  against 897; 8.10, 2.22 and 4.53 on Aku'mai, Edwin VanCleef and
  Hogger. Protection kills slowly behind its retaliation cards, which
  stay out of the measure: its time is x2.29 and x2.23 the roster's
  references of 1071 and 1037 ticks, past x1.5. The boss-alone run is
  not tuned: the margin reads the tower's 1700 health against the end
  boss's damage, and that health is sized for the swarm that reaches the
  tower over 20 waves.

- Enemy casts and what stops them (`tools/feel.lua paladin
  family1,family2,family3 1 20`: i = 1-20, 20 runs a family). A cast
  counts where its caster stood when it began. Interrupted: stopped by
  an Interrupt ability (Hammer of Justice); stopped otherwise: by a
  stun, a knock or a lockout, or a bolt out of reach when it resolves.

| Casts | Holy | Protection | Retribution |
| --- | --- | --- | --- |
| Started a run | 85.2 | 68.4 | 71.5 |
| Interrupted | 14.6% | 16.3% | 15.0% |
| Stopped otherwise | 0.1% | 0.1% | 0.0% |
| Bolts interrupted, within 28 / 28 to 60 | 9.6% / 16.5% | 17.0% / 16.7% | 9.3% / 16.8% |
| Heals interrupted, within 28 / 28 to 60 | 3.3% / 3.1% | 9.1% / 7.5% | 8.7% / 1.8% |
| Summons interrupted, within 28 / 28 to 60 | 77.8% / 20.5% | 50.0% / 25.0% | 58.3% / 28.6% |
| Summons started beyond 60, a run | 2.8, none interrupted | 2.0, none interrupted | 2.0, none interrupted |

## Simplifications

- **Hammer of Justice** stuns any casting enemy, an elite too, for 2 s:
  control has no per-kind duration.
- **Holy Wrath** hits and stuns every enemy for 2 s, and deals double to
  Undead and Demons, which are stunned no longer than the rest.
- **Wrath of the Light** makes Holy Shock ready instead of putting Light's
  Vigil on the 3 strongest survivors: Holy Wrath kills most of what it
  hits, and the boss already carries a mark, so the marks found no target.
- **Templar's Bulwark**: damage cards and Templar's Oath scale the 300% of
  Holy Strike, not the absorbed part, which the burst adds as flat damage
  before Armor. Defence never feeds damage from outside the class.
- **Holy Bastion**: +50% Holy Shield damage, not 6 charges.
- **Blessed Ground**: Consecration within 34 and Light's Hammer 20% wider.
- **Sacred Arbiter** doubles the durations of Judgement's statuses, slows
  and stuns instead of renewing them on each Holy Strike.
- **Twist of Light** applies the Seal's strike twice on one swing after
  each Judgement; there is no book of past Seals to twist between. Seal of
  the Crusader has no strike, so it gains nothing.
- **Reckoning** releases 3 stored swings per Holy Strike hit (the trigger
  depth), the rest on the next.
- **Consecration** is a pulse around the tower, and its "first 4 enemies
  take double" a second pulse on the 4 nearest every 8 s.
- **Divine Storm** deals damage only, with no heal.
- **Righteous Fury** takes the 2 unjudged enemies nearest the judged one.
- **Glimmer of Light**'s "3 Glimmered enemies" is the burst's cap of the
  3 nearest Glimmered ones; Glimmers last 15 s.
- **Retribution Aura** answers melee hits only.
- **Templar's Bulwark** on a boss: the 300% of Holy Strike deals 25%, as
  every ultimate's hit, but the absorbed part is stored power, which a
  hit adds after the boss scale, so the boss takes all of it. It is
  damage the boss dealt into the shield, at most the tower's base health.

## Not in the card set

The Blessings, the Auras other than Retribution Aura, Repentance and
Reflected Light are not cards. The Blessings and the other Auras
strengthen a party, and the tower fights alone; Repentance, a long
incapacitate on one humanoid, would add a third single-target stun
beside Hammer of Justice and Seal of Justice. Reflected Light, 15% of
each hit taken back at its source, would return almost nothing: the
roster's hits on the tower are a few health each, and Retribution Aura
already answers the melee hits.

## Departures from the design's numbers

Each one is measured; the design's number comes first. A win rate here
is the value picker's (see Balance) with the family's starter forced, on
i = 20001-20120, every run under the murlocs and the Scourge, with a
value table learned under that pair (`tools/gate.lua log paladin 21001
1920 <dir> pair=1`, then `tools/gate.lua learn <table> 21001 22920
<dir>/runs/PALADIN-random-*.log`; played with `tools/gate.lua play
paladin valueS<k> 20001 120 <outdir> table=<table> pair=1`, read with
`tools/gate.lua summary`), the line's own numbers changed and nothing
else. As built it reads 42.5% with Holy Shock, 20.0% with Seal of Fury
and 39.2% with Seal of Command.

- **Tower health** 1300, here 1700: on the roster every enemy reaches
  the ring and a Skip heals nothing. At 1300 the three starters win
  2.5%, 2.5% and 5.8%.
- **Holy Shock** every 5 s, the design's number, with Light's Vigil's
  reset on top. At 8 s Holy Shock's runs win 31.7%, against 42.5% at
  5 s.
- **Holy Shock** 250%, here 450%, and **Exorcism** 400%, here 600%
  (every 10 s): beyond 28 they take only casters mid-cast, elites and
  bosses, so more of their casts land at the ring, where one body is
  worth less. With 250% and 400% every 15 s Holy Shock's runs win 12.5%;
  with Holy Shock 450% alone 26.7%; with both 42.5%.
- **Seal of Fury** adds 30% Holy and 15% of U to its shield on every
  hit, with a 300% judgement; here 20% and 1 (2.5% of U) on 7.5% of the
  hits, and 150%. Every body at the ring costs the tower at least 1
  health a hit, so each point of shield is a hit not taken: at the
  design's numbers Seal of Fury's runs win 75.8%, against 20.0% as
  built. The shield's cap (10% of the tower's health) holds.
- **Sacred Duty** raises the Fury shield's size by 50% a pick, here the
  chance of a gain by 20% of the hits a pick: the shield seldom holds
  more than a few points on the roster, so a larger cap never came into
  play.
- **Seal of Command** on 25% of hits with a 400% judgement, here 35% and
  450%; **Seal of the Crusader** -30% swing damage, here -20%; **Swift
  Judgement** every fifth swing, here every third. At the design's
  numbers Seal of Command's runs win 10.8%, and the Retribution build's
  boss-alone margins read 3.62 and 3.43 (4.70 and 4.53 as built).
- **Improved Judgement** -1 s per pick, here +25% speed per pick (6.4 s
  and 5.3 s): no modifier cuts a cooldown by a fixed amount.
- **Vengeance** lasts 30 s, Forever's duration, where the design gave
  none.

Departures from the design's rules, each for the reason given:

- **Consecration** is in the kit, owned from the start, where the design
  files it under Protection: it is a spell every 1.x Paladin learns, and
  every family needs a ring clear that hangs on no draft roll. Blessed
  Ground (node 9) stays the Protection branch's.
- **Judgement** takes a casting enemy, else an elite or a boss, else the
  enemy with the most health within 60, where the design says a casting
  enemy, else the farthest: the strongest is the one worth a judgement
  before it reaches the ring (a zombie's burst, a Horror's blows), where
  the farthest is whatever spawned last.
- **Hammer of the Righteous** within 16, its splash 12, where the design
  gives no range: it is a weapon strike, so its hits land within 28.
- **Avenger's Shield** bounces within 14, so a throw at the ring stays
  within 28, and aims at a casting enemy before an elite or the ring,
  where the design says Judged first: the design counts it among the
  Paladin's extra interrupts.
- **Righteous Fury**'s marks around Judgement's target and **Hammer of
  Wrath** take only enemies that stand (at the ring or stopped to cast),
  or that a stun holds, never one walking in. Righteous Fury's first
  mark goes on Judgement's target, wherever it is.
- **Holy Shield** is the 1.x spell: +30% block chance for 10 s or 4
  blocks, each block striking the attacker for 150%. The design deals
  the 150% to the next 4 melee attackers, blocked or not.
- **Seal of Wisdom, Seal of the Crusader and Seal of Justice** carry no
  family, where the design files Wisdom under Holy and the other two
  under Retribution. In 1.x they are spells every Paladin learns, as
  Righteousness is, while Seal of Command is a Retribution talent and
  Seal of Fury the Protection starter. A family card weighs three times
  as much in the draft once its family is owned, so filed under
  Retribution the two would be offered three times as often to a build
  that already holds Seal of Command, the family's own Seal.
- **The Holy family** keeps Holy Strike as its base attack, as the
  design has it, and its feel gate is the melee role's. Its spells reach
  60, but beyond 28 they act only on what shows why.
  **Holy Shock** takes a Vigil-marked enemy, else the nearest caster
  mid-cast, else the farthest enemy at the ring, where the design says
  the marked enemy, else the farthest: the farthest is one still walking
  in. An elite walking in is its target once Light's Vigil marks it.
  **Light's Vigil** and **Exorcism** take the strongest elite or boss
  first (Exorcism a caster mid-cast before it), else the strongest at
  the ring, where the design says the strongest; **Twin Vigil** marks
  within 28 and **Glimmer of Light** bursts within 28, where the design
  gives no bound.

## Implementation defaults

Numbers the design leaves open: Exorcism every 10 s; Hammer of the
Righteous every 6 s, its splash 12; Avenger's Shield every 15 s, 3
targets; Divine Storm every 10 s within 24; Holy Shield every 10 s once
an enemy stands within 20; Divine Favor every 20 s; Light's Hammer within
80; the Wisdom, Crusader and Justice judgements 300%. Seal of Wisdom's
"Holy cooldowns" are Holy Shock and Exorcism.

## Sources

- **Forever's own kit**: Holy Strike, Seal of Fury and its Improved Seal
  of Fury (Fury Burst), Light's Vigil, Templar's Bulwark, Hammer of the
  Righteous, Divine Precision, Infusion of Light, Purifying Power, Sacred
  Duty, Swift Judgement, Sacred Arbiter and Twist of Light are Forever
  spells and talents, beside the 1.x Seals, Judgement, Hammer of Justice,
  Holy Shock, Exorcism, Consecration, Holy Shield, Retribution Aura,
  Reckoning, Vengeance, Conviction, Holy Power, Illumination, Divine
  Favor, Holy Wrath and Hammer of Wrath. Many of them take a new effect
  here: the 1.x spell heals, restores mana or raises threat, where a
  tower needs damage.
- **Rune rows in the client data**: Avenging Wrath and Divine Storm, and
  the rune version of Exorcism, which hits any enemy and always crits
  Undead and Demons (the learned 1.x Exorcism hits only those).
- **From later expansions**: Light's Hammer (the placeable), Glimmer of
  Light, Avenger's Shield and the Art of War have no 1.x or Forever
  counterpart. Each fills a part the 1.x kit has no spell for: a ground
  spell to place, a Holy echo, a bouncing ranged interrupt for the
  Protection branch, and Retribution's free execute.

## Statuses on one enemy

Light's Vigil (or Twin Vigil's mark), the Glimmer, the Judged mark, the
Crusader's Holy taken and Hallowed Hammer's can all sit on one enemy:
five of the six status entries an enemy holds, so none has to make room
for another.
Twin Vigil's mark never joins Light's Vigil on one enemy.
