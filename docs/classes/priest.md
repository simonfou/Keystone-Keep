# Priest

The Priest's class content (`Content/Priest.lua`, strings in
`Locales/enUS_Priest.lua`, tests in `tests/classes/priest.lua`): a caster
tower of light and shadow under its own shield. A heavy Smite at its core,
built into Penance and Shadow Word: Pain marks (Discipline), Holy Nova and
Holy Fire (Holy), or Mind Flay, damage over time and control (Shadow). All
area damage comes from the tower or covers the whole field.

## Kit

- Unit 60: one rank-1 Smite.
- **Tower**: 800 health, Armor 20. A cloth tower: less health and Armor
  than the mail tower, and its kit shield in front of it.
- **Smite**, the base attack: 100% Holy every 20 ticks at the nearest
  enemy within 60. It is the kit card 585 of the Holy family: the run owns
  it from the start and drafts its Rank cards.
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
  deals no damage.
- **Void Tendrils**, the placeable, opened by the root node 16: a ward of
  300 health (37.5% of the tower's) with the tower's Armor, dropped
  within 90 for 300 ticks, every 1200. Every 10 ticks it roots (40 ticks)
  and taunts (20) the enemies within 20 of it that are not bosses.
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

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Discipline | Penance | Ultimate Penitence: a full Power Word: Shield, then a 3-bolt volley at every enemy each second for 5 s (1) |
| Holy | Holy Nova | Halo: 10 Holy Novas on every enemy at once, and Holy Fire's burn on every enemy but a boss (6) |
| Shadow | Mind Flay | Mind Sear: a Mind Flay tick on every enemy each second for 6 s, 50% slow (11) |

Each ultimate reads the rank of its family's spell: Penance, Holy Nova and
Mind Flay; Halo's burn reads Holy Fire's. Its hits deal 25% to a boss.

Every Priest spell takes the default rank step: +35% of its rank-1 power
per rank.

### Discipline

- **Penance** (starter): 3 Holy bolts of 65% every 240 ticks, at 0, 20
  and 40 ticks, each at the nearest enemy that carries the pain mark (a
  target of Shadow Word: Pain or Holy Fire), else the nearest.
- **Shadow Word: Pain**: a Discipline and Shadow card. 30% Shadow every
  60 ticks for 360, on one new target per cast (cooldown 120), so about
  three live at once.
- **Power in Light**: +15% per pick to Smite, Penance and Ultimate
  Penitence's volleys on a target of the pain mark. Three picks at most.
- **Twin Disciplines**: +5% spell damage per pick.
- **Starshards**: 430% Arcane over 120 ticks (3 ticks of 143.34%) on the
  farthest enemy within 60, every 300 ticks.
- **Inner Focus**: every third Penance cast arms three sure crits for the
  Penance bolts that follow.
- **Divine Aegis**: when the shield breaks, all it absorbed (150 at most)
  bursts on every enemy within 24 of the tower, as flat damage before
  Armor. Each new shield, Ultimate Penitence's included, starts the store
  empty, so a card drafted mid-run bursts one shield's absorb.
- **Soul Warding**: Weakened Soul lasts 220 ticks instead of 300.
- **Martyrdom**: a broken shield makes Penance ready at once.
- **Shadowguard** (Aura): 55% Shadow at an attacker, melee or ranged, 3
  charges, at most once per 20 ticks. Retaliation: a support card.
- Tree-gated: **Feedback** (Aura, node 2), 85% Shadow at a casting enemy
  within 60, every 40 ticks at most; **Power Infusion** (node 4), +25%
  spell damage for 300 ticks, every 900.

### Holy

- **Holy Nova** (starter): 50% Holy to every enemy within 20, every 80
  ticks. Each nova, a free one included, heals the tower 0.5% of its
  health.
- **Holy Fire**: 170% Holy and a burn of 5 ticks of 21%, every 160 ticks;
  an elite or boss first, else the nearest enemy without the burn.
- **Searing Light**: each burn tick has 10% per pick to cast a free Holy
  Nova, at most one per tick.
- **Chastise**: 290% Holy and a 40-tick stun at the enemy with the most
  health within 60, every 600 ticks. Holy Words: each Smite takes 40 ticks
  off its cooldown, each Holy Nova 20.
- **Confounding Flash**: every 400 ticks, the 8 nearest enemies within 30
  that a stun would take on (bosses aside) are stunned for 60 ticks and
  take 25% more Holy damage for 120. Nothing in it scales with rank, so it
  has no Rank cards.
- **Holy Reach**: +10% range for Smite and Holy Fire and +10% radius for
  Holy Nova (20 to 22), and each Holy Nova also hits every enemy burning
  with Holy Fire beyond its ring (within 110). That outer nova starts
  where Holy Nova's ring ends, widened or not.
- **Specialization**: +2% Holy crit chance per pick.
- **Divine Fury**: Smite and Holy Fire 10% faster.
- Tree-gated: **Prayer of Mending** (Aura, node 7), when an enemy hits the
  tower, melee or ranged, a Holy bolt of 115% at the attacker that
  bounces to 4 more within 30, at most once per 200 ticks (retaliation: a
  support card); **Surge of Light** (node 8), a Holy crit makes Smite
  ready at once, at most once per 20 ticks.

### Shadow

- **Mind Flay** (starter): 3 ticks of 40% Shadow every 60 ticks, at 0, 20
  and 40, each at the nearest enemy within 40 with a 50% slow for 25
  ticks.
- **Improved Mind Flay**: +20% Mind Flay damage per pick.
- **Devouring Plague**: 8 ticks of 42.5% Shadow over 480 ticks, every 480,
  on an enemy without it.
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
- **Shadow Reach**: +20% range for Shadow spells (Mind Flay reaches the
  ranged line at 48).
- **Blackout**: each Shadow hit has 4% per pick to stun its target for 60
  ticks.
- **Vampiric Embrace**: 10% of the Shadow damage dealt heals the tower.
- Tree-gated: **Shadowform** (Aura, node 12), +15% Shadow damage and Shadow
  crits at x2; **Mind Control** (node 13), the enemy with the most health
  within 40 that a stun would take on (never a boss) is stunned for 200
  ticks, every 900; **Psychic Scream** (node 14), up to 5 enemies within 20
  are stunned for 80 ticks, every 600.

## Tree

The root and 5 nodes per branch.

| Id | Branch | Cost | Node | Effect |
| --- | --- | --- | --- | --- |
| 1 | Discipline | 1 | Ultimate Penitence | the ultimate; its cast puts up a full Power Word: Shield, Weakened Soul or not |
| 2 | Discipline | 2 | Feedback | opens the card |
| 3 | Discipline | 2 | Crystalline Reflection | while the shield holds, each melee hit on the tower answers with 40% Holy at the attacker |
| 4 | Discipline | 3 | Power Infusion | opens the card |
| 5 | Discipline | 3 | Lasting Penitence | 2 more volleys (+40% to the ultimate's window) |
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

## Sizing

- **Powers**: the family spells, at the default rank step, are sized for
  the cloth tower against the shared roster: Penance 65% a bolt every 240
  ticks, Pain 30% a tick, Starshards 430%, Feedback 85%, Holy Fire 170%
  plus 105% of burn, Chastise 290%, Mind Flay 40% a tick, Plague 42.5% a
  tick, Mind Blast 210%, Shadow Word: Death 370%. The tower's durability
  and the starter's damage set how far an always-Skip run gets; the
  other cards set how far a drafted run gets past it.
- **Measured** (`tools/balance.lua`, 30 seeds; `tools/bossalone.lua`): at
  keystone 1 the greedy, random, Discipline and Holy pickers win every
  seed and the Shadow picker 97%, while an always-Skip run falls at wave
  12. At keystone 5 the pickers win 0-13% (greedy 0%, random 3%,
  Discipline 0%, Holy 7%, Shadow 13%) and always-Skip falls at wave 8.
  Alone against the boss, each family's margin is 1.01 (Discipline), 1.68
  (Holy) and 1.24 (Shadow), and its median time 1.61, 1.60 and 1.46 times
  the reference: a slower kill than the mail tower, by a tower that holds
  longer than the boss needs. The boss-alone build drops the tree, so
  Ultimate Penitence's volleys, Halo's burn and Mind Sear's pulses are
  not in those figures.
- The shield's absorb is the class's base value for the whole run: Rank
  cards on it would let a rank-IV shield take nearly every melee hit of
  the boss.

## Departures and approximations

- **Channels**: a channel's later ticks are later firings of the same row,
  so each picks its own target; one whose target died picks the nearest
  enemy, which stands for "recast at once". Mind Flay's ticks land at 0,
  20 and 40 of each cycle rather than at 20, 40 and 60: the same cadence.
- **Shadow Word: Pain**'s limit of three live comes from its cooldown, a
  third of its duration; haste can raise it a little.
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
- **Crystalline Reflection** strikes back for 40% of U at each melee
  attacker while the shield holds, rather than reflecting the damage the
  shield took.
- **Holy Nova**'s heal is 0.5% of the tower's health per nova: a little,
  sized against the cloth tower, on free novas too.
- **Holy Reach** keeps the talent's range and radius and adds the outer
  nova on burning enemies. Holy Fire kills most of what it hits, so few
  burning enemies stand beyond the ring: the outer nova fires about once
  or twice a run, mostly on elites and bruisers.
- **Feedback** is a strike on a casting enemy with a 40-tick cooldown, not
  an event on the cast's start; in practice it hits a cast once.
- **Shadowguard** answers one attack per 20 ticks rather than each
  attacker once per 60.
- **Halo**'s burn reads Holy Fire's rank and passes over a boss.
- **Void Tendrils**: a root already taken can last up to 40 ticks after the
  ward is gone.
- Implementation defaults: the **Starshards**, **Feedback**, **Psychic
  Scream** and **Confounding Flash** cooldowns (300, 40, 600 and 400
  ticks), **Mind Control**'s range (40) and Confounding Flash's radius
  (30).
- Chastise, Confounding Flash, Starshards, Shadowguard and Feedback come
  from racial spells in the game. Every Priest drafts them; each card's
  note line names the race.
- **Ultimate Penitence**, **Halo**, **Void Tendrils** and **Crystalline
  Reflection** have no 1.x counterpart and come from later expansions.

## Statuses on one enemy

Shadow Word: Pain, Holy Fire, Devouring Plague, Starshards, Confounding
Flash and Shadow Weaving can all sit on one enemy: the six status entries
an enemy holds, so nothing is evicted.
