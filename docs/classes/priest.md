# Priest

The Priest's class content (`Content/Priest.lua`, strings in
`Locales/enUS_Priest.lua`, tests in `tests/classes/priest.lua`): a
caster tower of light and shadow under its own shield. A heavy Smite at
its core and Holy Nova at its ring, built into Penance and Shadow Word:
Pain marks (Discipline), Holy Fire and stuns (Holy), or Mind Flay,
damage over time and control (Shadow). It runs on the shared neutral
cards and on the roster of the murlocs, the Scourge, the Defias, the
gnolls and kobolds, the ogres and the demons, two families a run
(`Content/Roster.lua`) with its rules, every enemy of which ends in
contact with the tower. This page holds its kit, its families, its tree,
the numbers its balance rests on, and where the content departs from the
1.x spells.

## Kit

- Unit 60: one rank-1 Smite.
- **Tower**: 990 health, Armor 20. A cloth tower: less health and Armor
  than the mail tower, and its kit shield in front of it. Every roster
  enemy reaches the tower and a hit costs at least 1 health, so the
  health is what the waves wear down.
- **Smite**, the base attack of every family: 115% Holy every 20 ticks at
  the nearest enemy within 60. It is the kit card 585 of the Holy family:
  the run owns it from the start and drafts its Rank cards. No Priest
  spell aimed at an enemy reaches past 72 (Penance) before a range
  card, so a tower with every enemy beyond that strikes nothing until
  an ultimate that takes the whole field.
- **Holy Nova**, the ring clear of every family: 50% Holy to every enemy
  within 20 of the tower, every 80 ticks, from the first wave. Each nova,
  a free one included, heals the tower 0.5% of its health. It is the kit
  card 15237 of the Holy family; its Rank cards raise it.
- **Power Word: Shield**: cast whenever the tower has neither the shield
  nor Weakened Soul. It absorbs 150 (250% of U) for up to 600 ticks, and
  each cast leaves Weakened Soul, a 300-tick lockout. It takes no slot and
  no Aura place, and it has no Rank cards: the absorb stays 150 for the
  whole run. Each cast empties Divine Aegis's store, whether the run owns
  the card or not, so the store only ever holds what the current shield
  absorbed. Divine Aegis, Soul Warding, Martyrdom, Crystalline Reflection
  and Ultimate Penitence build on it.
- **Silence**, the interrupt: every 400 ticks, the casting enemy within 60
  whose cast ends first loses its cast and cannot cast for 100 ticks. It
  deals no damage. The bolts and heals the roster starts on its way in
  (from 50 and 58 out) are in reach; a summoner casts where it stands.
- **Void Tendrils**, the placeable, opened by the root node 16: a ward of
  37.5% of the tower's health (371) with the tower's Armor, dropped within 90 for 300 ticks,
  every 1200. Every 10 ticks it roots (40 ticks) and taunts (20) the
  enemies within 20 of it that are not bosses.
- **Slots**: four spell slots, and two Aura places (card group 1) that
  take no spell slot. Nothing replaces an Aura: once both places are
  taken, no other Aura is offered. The Auras are Shadowguard, Feedback,
  Prayer of Mending and Shadowform (Shadowform is a Talent in the group).
- **Counters**: Inner Focus (3 Penance casts), Shadowguard's charges (3,
  refilled 200 ticks after the last is spent) and Divine Aegis's store
  (what the shield absorbed).
- **Action lane**: Penance and Mind Flay are channels on the tower's
  lane. One holds it for 60 ticks, or until its target dies; a ready
  Penance goes first.
- The Priest has no one-card slot and no starting slot card.
- Holy Nova's rank-1 hit deals 30 to a wave-1 forager (28 health at +1), which it
  kills, and 24 through a wave-1 skeleton's Armor (34 health, Armor 25); a
  rank-II nova deals 40. A skeleton needs two novas or a nova and a Smite.

## Families

| Family | Starter | Ring clear | Ultimate (node) |
| --- | --- | --- | --- |
| Discipline | Penance | Holy Nova; Divine Aegis when drafted | Ultimate Penitence: a full Power Word: Shield, then a Penance bolt at every enemy each second for 5 s (1) |
| Holy | Holy Fire | Holy Nova; Searing Light's free novas | Halo: 10 Holy Novas on every enemy at once, and Holy Fire's burn on every enemy but a boss (6) |
| Shadow | Mind Flay | Holy Nova; Mind Flay at the ring | Mind Sear: a Mind Flay tick on every enemy each second for 6 s, 50% slow (11) |

Each ultimate reads the rank of its family's spell: Penance, Holy Nova and
Mind Flay; Halo's burn reads Holy Fire's. Its hits deal 25% to a boss.

Every Priest spell takes the default rank step: +35% of its rank-1 power
per rank.

### Discipline

- **Penance** (starter): 3 Holy bolts of 75% every 240 ticks, at 0, 20
  and 40 ticks, within 72, each at the nearest enemy that carries the
  pain mark (a target of Shadow Word: Pain or Holy Fire), else the
  nearest.
- **Shadow Word: Pain**: a Discipline and Shadow card. 30% Shadow every
  60 ticks for 360, cooldown 120, on the healthiest enemy within 60
  without it: an elite or a boss when one is in reach, else the body
  likeliest to outlive a tick. The ring's bodies die before the first
  one.
- **Power in Light**: +15% per pick to Smite, Penance and Ultimate
  Penitence's volleys on a target of the pain mark. Three picks at most.
  It is offered once the run owns a card that puts the mark on: Shadow
  Word: Pain or Holy Fire. Halo's burn puts it on too, for 200 ticks
  after the run's Halo, too seldom to open the card.
- **Twin Disciplines**: +5% spell damage per pick.
- **Starshards**: 430% Arcane over 120 ticks (3 ticks of 143.34%) on the
  farthest enemy within 60, every 300 ticks: on the roster, a walker on
  its way in.
- **Inner Focus**: every third Penance cast arms three sure crits for the
  Penance bolts that follow.
- **Divine Aegis**: when the shield breaks, all it absorbed (150 at most)
  bursts on every enemy within 24 of the tower, as flat damage before
  Armor. Each new shield, Ultimate Penitence's included, starts the store
  empty, so a card drafted mid-run bursts one shield's absorb.
- **Soul Warding**: Weakened Soul lasts 220 ticks instead of 300.
- **Martyrdom**: a broken shield makes Penance ready at once.
- **Shadowguard** (Aura): 55% Shadow at an attacker, a melee hit or a
  bolt, 3 charges, at most once per 20 ticks. Retaliation: a support
  card.
- Tree-gated: **Feedback** (Aura, node 2), 85% Shadow at a casting enemy
  within 60, every 40 ticks at most; **Power Infusion** (node 4), +25%
  spell damage for 300 ticks, every 900.

### Holy

- **Holy Fire** (starter): 140% Holy and a burn of 5 ticks of 21%, every
  160 ticks, within 60, an elite or boss first, else the nearest enemy
  without the burn. Its burn puts the pain mark on.
- **Searing Light**: each burn tick has 10% per pick to cast a free Holy
  Nova, at most one per tick.
- **Confounding Flash**: every 400 ticks, the 8 nearest enemies within 30
  that a stun would take on (bosses aside) are stunned for 60 ticks and
  take 25% more Holy damage for 120. Nothing in it scales with rank, so it
  has no Rank cards.
- **Holy Reach**: +10% range for Smite and Holy Fire and +10% radius for
  Holy Nova per pick, two picks: 60 to 66 and 72, 20 to 22 and 24.
- **Specialization**: +2% Holy crit chance per pick.
- **Divine Fury**: Smite and Holy Fire cooldowns 10% shorter.
- Tree-gated: **Prayer of Mending** (Aura, node 7), when an enemy hits the
  tower, a melee hit or a bolt, a Holy bolt of 115% at the attacker that
  bounces to 4 more within 30, at most once per 200 ticks (retaliation: a
  support card); **Surge of Light** (node 8), a Holy crit makes Smite
  ready at once, at most once per 20 ticks.

### Shadow

- **Mind Flay** (starter): 3 ticks of 40% Shadow every 60 ticks, at 0, 20
  and 40, each at the nearest enemy within 40 with a 50% slow for 25
  ticks.
- **Improved Mind Flay**: +20% Mind Flay damage per pick.
- **Devouring Plague**: 8 ticks of 42.5% Shadow over 480 ticks, every 480,
  on the healthiest enemy within 60 without it.
- **Contagion**: a Plague host that dies passes the Plague, with the time
  it had left, to the 2 nearest enemies within 20 that lack it, bosses
  aside.
- **Shadow Weaving**: each Shadow hit or tick adds a stack of +3% Shadow
  damage taken for 300 ticks, 5 stacks at most.
- **Mind Blast**: 210% Shadow every 160 ticks, an elite or boss first.
- **Shadow Word: Death**: 370% Shadow every 360 ticks at the enemy with
  the least health among those at or under 20%. A target that lives costs
  the tower 5% of its health; the cast waits while paying would leave the
  tower under 10%.
- **Early Demise**: +30% crit chance for Shadow Word: Death.
- **Shadow Reach**: +20% range for Shadow spells (Mind Flay 48, Silence
  72).
- **Blackout**: each Shadow hit has 4% per pick to stun its target for 60
  ticks. It is offered once the run owns Mind Flay, whose ticks are the
  Shadow hits that land often on a target that lives: Shadow Word: Pain
  and Devouring Plague only tick, Shadow Word: Death's hits kill, and
  Mind Blast, Shadowguard and Feedback hit too seldom for a stun in most
  runs.
- **Vampiric Embrace**: 10% of the Shadow damage dealt heals the tower.
- Shadow Weaving and Vampiric Embrace are offered once the run deals
  Shadow damage: a Shadow card owned (Shadow Word: Pain, Shadowguard,
  Feedback, Mind Flay, Devouring Plague, Mind Blast, Shadow Word: Death)
  or Mind Sear.
- Tree-gated: **Shadowform** (Aura, node 12), +15% Shadow damage and Shadow
  crits at x2; **Mind Control** (node 13), the enemy with the most health
  within 40 that a stun would take on (never a boss) is stunned for 200
  ticks, every 900; **Psychic Scream** (node 14), up to 5 enemies within 20
  are stunned for 80 ticks, every 600.

### No family

- **Chastise**: 150% Holy and a 30-tick stun at the enemy with the most
  health within 60, every 600 ticks. Holy Words: each Smite takes 40 ticks
  off its cooldown, each Holy Nova 20. A Holy spell that belongs to no
  family: a racial, offered at the same weight whichever family the run
  owns. The gate counts it among the neutral cards, and no family's
  boss-alone build holds it.

### What answers what

| Threat | Answers |
| --- | --- |
| A cast (bolt, heal, summon) | Silence (kit), Chastise, Confounding Flash, Feedback, Psychic Scream, Blackout |
| A crowd at the ring | Holy Nova (kit), Searing Light, Divine Aegis, Contagion, Holy Reach |
| An elite or a boss | Holy Fire, Mind Blast (elite first), Shadow Word: Pain, Devouring Plague (healthiest first), Chastise, Shadow Word: Death, Penance |
| A heavy hit in contact | Power Word: Shield (kit), Soul Warding, Vampiric Embrace, Confounding Flash, Mind Control, Psychic Scream |
| Armor | none: no Priest card lowers Armor or ignores it |

## Tree

The root and 5 nodes per branch.

| Id | Branch | Cost | Node | Effect |
| --- | --- | --- | --- | --- |
| 1 | Discipline | 1 | Ultimate Penitence | the ultimate; its cast puts up a full Power Word: Shield, Weakened Soul or not |
| 2 | Discipline | 2 | Feedback | opens the card |
| 3 | Discipline | 2 | Crystalline Reflection | while the shield holds, each melee hit on the tower answers with 20% Holy at the attacker |
| 4 | Discipline | 3 | Power Infusion | opens the card |
| 5 | Discipline | 3 | Lasting Penitence | 4 more volleys (+80% to the ultimate's window) |
| 6 | Holy | 1 | Halo | the ultimate, with Holy Fire's burn on all but a boss |
| 7 | Holy | 2 | Prayer of Mending | opens the card |
| 8 | Holy | 2 | Surge of Light | opens the card |
| 9 | Holy | 3 | Divine Hymn | Holy Nova and Chastise ready as each wave starts |
| 10 | Holy | 3 | Returning Light | Halo hits every enemy again 20 ticks later |
| 11 | Shadow | 1 | Mind Sear | the ultimate |
| 12 | Shadow | 2 | Shadowform | opens the card |
| 13 | Shadow | 2 | Mind Control | opens the card |
| 14 | Shadow | 3 | Psychic Scream | opens the card |
| 15 | Shadow | 3 | Dark Inspiration | 2 more pulses (window 120 to 160 ticks) |
| 16 | root | 2 | Void Tendrils | the placeable, after any ultimate |

The two channelled ultimates are a buff that opens a window and a
pulse row on their node that fires once a second while it is up. Their
upgrade nodes lengthen the window through a tag of that ultimate alone,
so buff duration cards stretch them too.

Power Word: Shield is the kit's, in every run. Shadowform is a choice
the Shadow branch opens (node 12): no family's numbers below count on
it. Inner Fire is not in the content.

## Balance numbers

These readings were taken before keystone 1 was eased to 90% of the
ladder's enemy strength (rules version 44) and are held to the ladder's
limits. The nine classes' readings on the eased level are in
[classes.md](../classes.md#the-balance-gate).

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh priest <outdir>`) on its default windows: the rows read on
i = 23001-23240 (the scripts on its first 120), the value picker's table
learned from 1920 random runs on i = 21001-22920, the spread table from
1920 on i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 5 (2.1%) |
| G2 value picker | value: table, spread table, mean | 90 (37.5%), 92 (38.3%), mean 37.9% |
| G3 themes | value with Penance, Holy Fire, Mind Flay forced | 43 (17.9%), 90 (37.5%), 73 (30.4%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11 |
| G5 scripts and rules, of 120 | discipline, holy, shadow, greedy, breadth | 0, 2, 2, 2, 3 |
| G6 no prescribed build | the value picker's 206 wins pooled | 206 distinct card sets (100.0%), mean Jaccard 0.39, 97.6% with two cards or more of another family |
| G7 forced starters | the G3 rows, each at most 50% | 17.9%, 37.5%, 30.4% |

- Every row G1-G7 passes on this gate but G3: forced to Penance, the
  value picker wins 43 of 240 (17.9%) against the row's 20%. The wide
  windows below read that cell at 29.6% to 30.2%, so the miss is this
  window's, and the class is placed on the wide ones. The two tables lie
  0.8 points apart. G8 prints "not read" there: no threat has 200 of the
  240 runs.
- The value picker opens Holy Fire in every run. Its wave picks match
  the starter family's script in 34.8% of the drafts (random: 32.3%),
  and fall 14.1% in the starter's family, 39.3% in another family, 23.7%
  on neutral cards (Chastise among them) and 22.9% on kit Rank cards;
  the random picker's 34.5%, 39.4%, 15.5% and 10.6%.
- Cards in at least 80% of the wins under every forced starter: Twin
  Disciplines. The Penance opener's wins add Soul Warding, Penance and
  Divine Aegis; Holy Fire's, Confounding Flash and Holy Fire; Mind
  Flay's, Blackout and Mind Flay.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 99.9%, 85.2%, 87.7%; random 100.0%, 94.8%, 97.5%; the value
  picker 100.0%, 97.3%, 98.9%. Power Word: Shield and Holy Nova's heal
  keep the tower near full until Ras Frostwhisper (Gilnid where the
  Defias hold the heavy half, Hamhock where the ogres do, Lord
  Banehollow where the demons do); the random picker's losses end on
  wave 11 at the median, the value picker's on wave 12.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

**Placement.** The class is placed on the wide windows
([classes.md](../classes.md#the-balance-gate)):
`tools/gate.sh priest <outdir> report=101001 n=1920 learn=103001
runs=3840 spread=107001`. The value picker wins 814 and 834 of 1920
(42.4% and 43.4%), mean 42.9%; forced, Penance 30.2%, Holy Fire 42.4%
and Mind Flay 36.6%; the G8 value cells (both tables) read Swarms
52.6%, Casters 46.7%, Zombies 34.5% and Brutes 38.0%. Every row G1-G8
passes there. The second report window (`report=161001`, the same
tables) reads a mean of 38.5%, every row G1-G8 passing.

Chastise decides runs. That gate's two tables (its outdir's `tables/`
files) value it at 1.06 and 1.24 waves, the highest of the class's
cards; the next card but its own Rank card, Divine Aegis, reads 0.58
and 0.54. Chastise is a 150% bolt with a 1.5 s stun, and Smite 115%,
because the Discipline line build won 49 points at keystone 4 and 28 at
keystone 5 more with Chastise than without; the gaps are now 30 and 20.

### Runs

`tools/balance.lua`'s pickers on i = 4001-4060 (60 seeds), not used to
tune:

| Picker | Wins | Losses by wave |
| --- | --- | --- |
| greedy | 2% | 11 (45), 12 (14) |
| random | 0% | 11 (41), 12 (18), 16 (1) |
| discipline | 2% | 11 (46), 12 (13) |
| holy | 7% | 11 (51), 12 (4), 15 (1) |
| shadow | 0% | 11 (51), 12 (8), 15 (1) |
| always Skip | 0% | 10 (1), 11 (59) |

- The greedy and always-Skip pickers take the first starter in card
  order, Penance. A family script takes its family's cards in card
  order, whatever they are worth.
- What drafting is worth: a tower that skips every draft keeps a rank-I
  Smite, Penance and Holy Nova. They hold the swarm, but its Skips heal
  nothing and Ras Frostwhisper (Gilnid where the Defias hold the heavy
  half, Hamhock where the ogres do, Lord Banehollow where the demons do)
  leads wave 10 with 4400 health: the tower's health runs out on wave 11
  in 98 of i = 1-100, on wave 10 in the other 2.
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  on waves 11 and 12, and the random picker wins 12 of the first 60, at
  most 21 (`randomGate`).
- Boss alone (`tools/bossalone.lua priest`, keystone 5, 5 seeds), median
  ticks to kill a heavy end boss (Ramstein, Captain Greenskin, King
  Gordok or Lord Kazzak) and a light one (Aku'mai, Edwin VanCleef or
  Hogger), the same against each boss of a slot: Discipline 1542 and
  1269, Holy 2116 and 1843, Shadow 1504 and 1349 (x1.22 to x1.98 the
  roster's references of 1071 and 1037 ticks: Holy past x1.5 on both).
  The margins against the real tower, each the median of its five
  seeds: Discipline 39.60 and 55.00, Holy none lost and 495.00, Shadow
  13.56 and 14.78. Holy's "none lost" against a heavy boss is that
  median: three seeds lose no health, the other two lose 3 and 7. The
  boss-alone run is not tuned: it reads the tower's 990 health against
  the end boss's damage, and it drops the tree, so Ultimate Penitence's
  volleys, Halo's burn and Mind Sear's pulses are not in those figures.
  Holy's build holds no Chastise, which belongs to no family.
- Feel (`tools/feel.lua`, the family pickers, 20 seeds, i = 1-20). The
  family pickers' runs end on waves 11 and 12, but for one Discipline
  win:

| | Discipline | Holy | Shadow |
| --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 88.6% | 88.7% | 87.0% |
| Ordinary deaths within 28 | 89.9% | 89.7% | 88.3% |
| Ticks with 3+ within 28 | 55.0% | 52.5% | 52.6% |
| Alive per tick: mean, max | 18.9, 91 | 18.4, 73 | 18.4, 88 |
| Damage taken a run | 3139 | 2720 | 2787 |
| Top sources | Holy Nova 54%, Smite 29%, Penance 9%, Divine Aegis 4%, Chastise 1% | Holy Nova 58%, Smite 33%, Holy Fire 6% and its burn 2%, Divine Aegis 0.2% | Holy Nova 48%, Smite 27%, Mind Flay 21%, Mind Blast 3%, Devouring Plague 1% |

- The kit (Smite and Holy Nova) deals 75% to 92% of each family's
  damage at keystone 1: the families add their spells on top of it.
  About 86% of the damage taken is melee and 14% bolts, 59% to 64% of it
  absorbed by the shield.
- Every family holds the ranged limits with a far-death limit of 3%:
  Holy Nova kills most bodies at the ring, so 10% to 12% of the deaths
  fall beyond 28, and on a roster that ends in contact the default 60%
  is out of reach. The feel gate reads 8 seeds, two of each run threat
  (`tools/feel.lua priest family1,family2,family3 1 gate`): 9.9%, 10.2%
  and 11.5% of the ordinary deaths beyond 28. Alive per tick stays far
  under the role's limit of 250.

- Enemy casts and what stops them (`tools/feel.lua priest
  family1,family2,family3 1 20`: i = 1-20, 20 runs a family). A cast
  counts where its caster stood when it began. Interrupted: stopped by
  an Interrupt ability (Silence); stopped otherwise: by a stun, a knock
  or a lockout, or a bolt out of reach when it resolves.

| Casts | Discipline | Holy | Shadow |
| --- | --- | --- | --- |
| Started a run | 77.2 | 63.9 | 64.7 |
| Interrupted | 11.9% | 13.5% | 13.4% |
| Stopped otherwise | 0.3% | 0.0% | 0.0% |
| Bolts interrupted, within 28 / 28 to 60 | 6.4% / 14.4% | 7.1% / 17.2% | 7.3% / 16.8% |
| Heals interrupted, within 28 / 28 to 60 | 13.5% / 5.9% | 13.9% / 3.8% | 11.4% / 3.2% |
| Summons interrupted, within 28 / 28 to 60 | 48.6% / 3.3% | 47.1% / 3.7% | 63.2% / 0.0% |
| Summons started beyond 60, a run | 1.8, none interrupted | 1.6, none interrupted | 1.6, none interrupted |

## Departures from the 1.x spells

- **Channels**: a channel's later ticks are later firings of the same row,
  so each picks its own target; one whose target died picks the nearest
  enemy, which stands for "recast at once". Mind Flay's ticks land at 0,
  20 and 40 of each cycle rather than at 20, 40 and 60: the same cadence.
- **Holy Nova** is a kit spell, every family's ring clear, where 1.x
  makes it a Holy talent.
- **Penance**'s bolts deal 75%.
- **Shadow Word: Pain** has a cooldown, a third of its duration, which
  would keep three live at once. The cast takes the healthiest enemy in
  reach that lacks it, the body likeliest to outlive a tick; Devouring
  Plague takes the same choice.
- **Inner Focus**: the three sure crits go to the arming cast's two later
  bolts and the next cast's first: three sure crits for every three
  casts.
- **Twin Disciplines** raises every spell, channels included, by 5%
  instead of instant spells only.
- **Improved Mind Flay** is +20% Mind Flay damage per pick instead of +20%
  per tick over the one before: the same total over a full channel.
- **Shadowform** raises Smite's damage by 15% instead of turning Smite to
  Shadow.
- **Mind Control** holds its target with a 200-tick stun (Dominate)
  instead of turning it to the tower's side.
- **Psychic Scream** stuns up to 5 for 80 ticks instead of fearing; the
  stun still interrupts casts.
- **Spirit of Redemption** is replaced by **Divine Hymn**, Holy Nova and
  Chastise ready as each wave starts.
- **Surge of Light** fills the Holy branch's node 8.
- **Crystalline Reflection** strikes back for 20% of U at each melee
  attacker while the shield holds, rather than reflecting the damage the
  shield took.
- **Holy Nova**'s heal is 0.5% of the tower's health per nova: a little,
  sized against the cloth tower, on free novas too.
- **Feedback** is a strike on a casting enemy with a 40-tick cooldown, not
  an event on the cast's start; in practice it hits a cast once.
- **Shadowguard** answers one attack per 20 ticks rather than each
  attacker once per 60.
- **Halo**'s burn reads Holy Fire's rank and passes over a boss.
- **Silence** reaches 60: the roster casts from 50 and 58 on its way in.
- **Void Tendrils**: a root already taken can last up to 40 ticks after the
  ward is gone.
- Implementation defaults: the **Starshards**, **Feedback**, **Psychic
  Scream** and **Confounding Flash** cooldowns (300, 40, 600 and 400
  ticks), **Mind Control**'s range (40) and Confounding Flash's radius
  (30).
- Chastise, Confounding Flash, Starshards, Shadowguard and Feedback come
  from racial spells in the game. Every Priest drafts them; each card's
  note line names the race. Chastise alone belongs to no family: the
  draft weighs a card three times as much for a run that owns a card of
  its family, a Holy Fire run from its first draft for a Holy card, and
  Chastise decides runs (under Balance numbers), so every Priest is
  offered it alike.
- **Ultimate Penitence**, **Halo**, **Void Tendrils** and **Crystalline
  Reflection** have no 1.x counterpart and come from later expansions.

## Statuses on one enemy

Shadow Word: Pain, Holy Fire, Devouring Plague, Starshards, Confounding
Flash and Shadow Weaving can all sit on one enemy: the six status entries
an enemy holds, so nothing is evicted.
