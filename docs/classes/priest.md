# Priest

The Priest's class content (`Content/Priest.lua`, strings in
`Locales/enUS_Priest.lua`, tests in `tests/classes/priest.lua`): a caster
tower of light and shadow. A heavy Smite at its core, built into Penance
and Shadow Word: Pain marks (Discipline), Holy Nova and Holy Fire (Holy),
or Mind Flay, damage over time and control (Shadow). All area damage
comes from the tower or covers the whole field.

Part of the designed content waits for engine features; the last section
and the `pending` list in the class's tests name each part and what it
waits for.

## Kit

- Unit 60: one rank-1 Smite. Tower 1000 health, Armor 40.
- **Smite**, the base attack: 100% Holy every 20 ticks at the nearest
  enemy within 60. It is the kit card 585 of the Holy family: the run owns
  it from the start and drafts its Rank cards.
- **Silence**, the interrupt: every 400 ticks, the casting enemy within 60
  whose cast ends first loses its cast and cannot cast for 100 ticks. It
  deals no damage.
- **Void Tendrils**, the placeable, opened by the root node 16: a ward of
  30% of the tower's health dropped within 90 for 300 ticks, every 1200.
  Every 10 ticks it roots (40 ticks) and taunts (20) the enemies within 20
  of it that are not bosses.
- **Slots**: four spell slots, and two Aura places (card group 1) that
  take no spell slot. Nothing replaces an Aura: once both places are
  taken, no other Aura is offered. The Auras are Shadowguard, Feedback,
  Prayer of Mending and Shadowform (Shadowform is a Talent in the group).
- **Counters**: Inner Focus (3 Penance casts) and Shadowguard's charges
  (3, refilled 200 ticks after the last is spent).
- The Priest has no one-card slot and no starting slot card.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Discipline | Penance | Ultimate Penitence: a 3-bolt volley at every enemy each second for 5 s (1) |
| Holy | Holy Nova | Halo: 10 Holy Novas on every enemy at once, with Holy Fire's burn (6) |
| Shadow | Mind Flay | Mind Sear: a Mind Flay tick on every enemy each second for 6 s, 50% slow (11) |

Each ultimate reads the rank of its family's spell: Penance, Holy Nova and
Mind Flay. Its hits deal 25% to a boss.

### Discipline

- **Penance** (starter): 3 Holy bolts of 100% every 200 ticks, at 0, 20
  and 40 ticks, each at the nearest enemy that carries the pain mark (a
  target of Shadow Word: Pain or Holy Fire), else the nearest. The bolts
  after the first are later firings of the same row, so each picks its own
  target.
- **Shadow Word: Pain**: a Discipline and Shadow card. 30% Shadow every
  60 ticks for 360, on one new target per cast (cooldown 120), so about
  three live at once.
- **Twin Disciplines**: +5% spell damage per pick.
- **Shadowguard** (Aura): 55% Shadow at a melee attacker, 3 charges, at
  most once per 20 ticks. Retaliation: a support card.
- **Starshards**: 430% Arcane over 120 ticks on the farthest enemy within
  60, every 300 ticks.
- **Inner Focus**: every third Penance cast arms three sure crits for the
  Penance bolts that follow.
- Tree-gated: **Feedback** (Aura, node 2), 85% Shadow at a casting enemy
  within 60, every 40 ticks at most; **Power Infusion** (node 4), +25%
  spell damage for 300 ticks, every 900.

### Holy

- **Holy Nova** (starter): 50% Holy to every enemy within 20, every 80
  ticks.
- **Holy Fire**: 170% Holy and a burn of 5 ticks of 21%, every 160 ticks;
  an elite or boss first, else the nearest enemy without the burn.
- **Searing Light**: each burn tick has 10% per pick to cast a free Holy
  Nova, at most one per tick.
- **Chastise**: 290% Holy and a 40-tick stun at the enemy with the most
  health within 60, every 600 ticks.
- **Confounding Flash**: every 400 ticks, the 8 nearest enemies within 30
  that a stun would take on (bosses aside) are stunned for 60 ticks.
  Nothing in it scales with rank, so it has no Rank cards.
- **Holy Reach**: +10% Holy range, and each Holy Nova also hits every
  enemy burning with Holy Fire beyond 20, its ring (within 100).
- **Specialization**: +2% Holy crit chance per pick.
- **Divine Fury**: Smite and Holy Fire 10% faster.
- Tree-gated: **Prayer of Mending** (Aura, node 7), when a melee enemy hits
  the tower, a Holy bolt of 115% at it that bounces to 4 more enemies
  within 30, at most once per 200 ticks (retaliation: a support card);
  **Surge of Light** (node 8), a Holy crit makes Smite ready at once, at
  most once per 20 ticks.

### Shadow

- **Mind Flay** (starter): 3 ticks of 45% Shadow every 60 ticks, at 0, 20
  and 40, each at the nearest enemy within 40 with a 50% slow for 25
  ticks.
- **Improved Mind Flay**: +20% Mind Flay damage per pick.
- **Devouring Plague**: 8 ticks of 42.5% Shadow over 480 ticks, every 480,
  on an enemy without it.
- **Mind Blast**: 210% Shadow every 160 ticks, an elite or boss first.
- **Shadow Reach**: +20% range for Shadow spells (Mind Flay reaches the
  ranged line at 48).
- **Blackout**: each Shadow hit has 4% per pick to stun its target for 60
  ticks.
- Tree-gated: **Shadowform** (Aura, node 12), +15% Shadow damage and Shadow
  crits at x2; **Mind Control** (node 13), the enemy with the most health
  within 40 that a stun would take on (never a boss) is stunned for 200
  ticks, every 900; **Psychic Scream** (node 14), up to 5 enemies within 20
  are stunned for 80 ticks, every 600.

## Tree

| Id | Branch | Cost | Node | Effect |
| --- | --- | --- | --- | --- |
| 1 | Discipline | 1 | Ultimate Penitence | the ultimate |
| 2 | Discipline | 2 | Feedback | opens the card |
| 3 | Discipline | 2 | Crystalline Reflection | none yet (waits for shields); its face says so |
| 4 | Discipline | 3 | Power Infusion | opens the card |
| 5 | Discipline | 3 | Lasting Penitence | 2 more volleys (+40% to the ultimate's window) |
| 6 | Holy | 1 | Halo | the ultimate |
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

## Departures and approximations

- **Penance** deals 3 bolts of 100% every 200 ticks, against the design's
  65% every 240: with the design's numbers the greedy picker loses all
  three of the draft gate's seeds at keystone 1 and wins 3 of seeds 1-30.
  Ultimate Penitence's volley follows it: three bolts, 300%.
- **The class is not sized yet.** At keystone 1 an always-Skip run loses
  every seed, and the greedy picker wins all three of the gate's seeds but
  only 10 of `tools/balance.lua`'s 30 (and 14 of seeds 1-30); the Shaman's
  greedy picker wins about 97%. The gate result rests on its seeds: a
  change to any random draw can flip it. At keystone 5 the greedy picker
  reaches wave 11.2 on average, against the Shaman's 17.6, and each
  family's boss-alone median (`tools/bossalone.lua`) is 1.55 to 1.88
  times the reference.
- **Channels**: Penance and Mind Flay each run on their own cooldown. The
  design's shared channel, where a ready Penance goes first and Mind Flay
  waits for it, changes only a run that holds both.
- **Mind Flay**'s ticks land at 0, 20 and 40 of each cycle rather than at
  20, 40 and 60: the same cadence. A tick whose target died picks the
  nearest enemy, which stands for "recast at once".
- **Shadow Word: Pain**'s limit of three live comes from its cooldown, a
  third of its duration; haste can raise it a little.
- **Inner Focus**: the three sure crits go to the arming cast's two later
  bolts and the next cast's first, three per three casts as designed.
- **Twin Disciplines** raises every spell, channels included, instead of
  instant spells only.
- **Improved Mind Flay** is +20% Mind Flay damage per pick instead of +20%
  per tick over the one before: the same total over a full channel.
- **Shadowform** raises Smite's damage by 15% instead of turning Smite to
  Shadow.
- **Mind Control** holds its target with a 200-tick stun instead of
  turning it to the tower's side.
- **Psychic Scream** stuns instead of fearing; the stun still interrupts
  casts.
- **Spirit of Redemption** is replaced by **Divine Hymn**, Holy Nova and
  Chastise ready as each wave starts.
- **Surge of Light** fills the Holy branch's fifth node.
- **Feedback** is a strike on a casting enemy with a 40-tick cooldown, not
  an event on the cast's start; in practice it hits a cast once.
- **Shadowguard** answers one attack per 20 ticks rather than each
  attacker once per 60, and, like Prayer of Mending, melee hits only.
- **Halo** puts its burn on a boss too, at the ultimate's 25%, and the burn
  reads Holy Nova's rank.
- **Void Tendrils**: a root already taken can last up to 40 ticks after the
  ward is gone.
- **Holy Reach**'s nova keeps out the enemies within 20, Holy Nova's base
  ring. A radius card (such as the neutral +10% radius one) widens Holy
  Nova but not that bound, so a burning enemy between 20 and the wider
  ring takes both novas of one cast.
- **Confounding Flash** stuns only: its +25% Holy damage taken waits for
  the engine.
- **Starshards**, **Feedback**, **Psychic Scream** and **Confounding
  Flash** cooldowns, **Mind Control**'s range and Confounding Flash's
  radius are set here (300, 40, 600, 400 ticks; 40; 30); the design
  leaves them open.
- Chastise, Confounding Flash, Starshards, Shadowguard and Feedback come
  from racial spells in the game. Every Priest drafts them; their
  tooltips are to name the race, which waits for a locale key.
- **Shadow Word: Death** waits whole: its execute aim can be built, but
  without its health cost it would be stronger than designed.

## Statuses on one enemy

Shadow Word: Pain, Holy Fire, Devouring Plague and Starshards can all sit
on one enemy: four of its six status entries, so nothing is evicted.

## Waiting for the engine

| Part | Waits for |
| --- | --- |
| Power in Light, on Penance and on Ultimate Penitence's volleys (a modifier on each tag) | damage modifiers against marked targets |
| Power Word: Shield, Soul Warding | shields |
| Divine Aegis, Martyrdom | shields and their break event |
| Crystalline Reflection (node 3) | shields |
| Ultimate Penitence's shield on cast | shields |
| Confounding Flash's +25% Holy damage taken | damage-taken debuffs |
| Contagion | the death event and status spread |
| Shadow Weaving | status stacks, trigger-applied statuses, damage-taken debuffs |
| Shadow Word: Death, Early Demise | health costs |
| Vampiric Embrace | leech |
| Chastise's Holy Words (cooldown cuts per Smite and Holy Nova) | cooldown cuts |
| Shadowguard and Prayer of Mending on ranged attacks and bolts | ranged tower hits |
| The shared channel of Penance and Mind Flay | the action lane |
| The racial cards' tooltip note naming the race | a locale key for a card note |
| Holy Reach's bound following Holy Nova's widened ring | an area bound read from another ability's radius |
