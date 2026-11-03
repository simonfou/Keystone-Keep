# Paladin

The Paladin's class content (`Content/Paladin.lua`, strings in
`Locales/enUS_Paladin.lua`, tests in `tests/classes/paladin.lua`): a plate
tower of Holy melee. Holy Strike swings at whatever reaches the ring, one
Seal changes every swing, and Judgement throws that Seal at range. The
families build on it with Holy Shock and Exorcism (Holy), a shield, blocks
and blows that answer the enemies at the ring (Protection), or a faster,
heavier Judgement and execute (Retribution).

## Kit

- Unit 40: one rank-1 Holy Strike.
- **Tower**: 1300 health, Armor 60, 5% dodge. A plate tower: more health
  and Armor than the mail towers (1000 and 40), with its damage at the
  ring rather than at range.
- **Holy Strike**, the base attack: 100% Holy every 16 ticks at the
  nearest enemy within 24. It is the kit card 679: the run owns it from
  the start and drafts its Rank cards.
- **Judgement**: every 120 ticks, at the nearest casting enemy within 60,
  else the nearest enemy that attacks at range, else the farthest. It
  deals nothing itself: the Seal that holds the slot answers its cast with
  a judgement of its own on the same target.
- **The Seal slot**: one Seal at a time, a slot ward of the Earth element
  with no life and no look. Seal of Righteousness, the kit card 21084,
  holds it from the start and offers its Rank cards. Each Seal adds its
  effect to every Holy Strike hit and answers Judgement with its
  judgement. The six Seals share `maxRank` 4, so a change of Seal keeps
  the slot's rank. A Seal's judgement and strike take the slot's rank.
- **Hammer of Justice**, the interrupt: every 300 ticks, a casting enemy
  within 60 loses its cast and is stunned for 40 ticks. A boss is never
  stunned; its cast is still cancelled.
- **Light's Hammer**, the placeable, opened by the root node 16: a ward of
  130 health (10% of the tower's) dropped within 80 for 280 ticks, every
  1200. Every 40 ticks it deals 30% Holy and a 50% slow for 40 ticks to
  every enemy within 20.
- **Slots**: five spell slots. The Seals take the Seal slot, not a spell
  slot.
- **Counters**: Swift Judgement (3 swings), Reckoning's stored swings (4)
  and Templar's Bulwark's store (what the shield absorbed, 1300 at most).

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Holy | Holy Shock | Holy Wrath: 600% Holy to every enemy, double on Undead and Demons, and a 40-tick stun (1) |
| Protection | Seal of Fury | Templar's Bulwark: a shield of the tower's base health for 160 ticks; broken or run out, 300% of Holy Strike plus all it absorbed on every enemy (6) |
| Retribution | Seal of Command | Avenging Wrath: for 400 ticks, +30% damage, Judgement every 20 ticks and Hammer of Wrath on any enemy (11) |

Holy Wrath reads Holy Shock's rank and the Bulwark's burst Holy Strike's.
An ultimate's hits deal 25% to a boss; a boss is never stunned. Against a
boss, Avenging Wrath's damage counts for a quarter and Judgement keeps its
own pace.

Every Paladin ability takes the default rank step: +35% of its rank-1
power per rank.

Three Seals belong to no family: Seal of Wisdom, Seal of the Crusader and
Seal of Justice. Like Seal of Righteousness, they are baseline Seals every
build can take; the family pickers of the balance tool swap Seals whenever
one is offered, and a family Seal on another family's run would cost that
run its own.

### Holy

- **Holy Shock** (starter): 250% Holy every 160 ticks within 60, at the
  nearest enemy carrying Light's Vigil, else the nearest that attacks at
  range, else the nearest.
- **Light's Vigil** (Uncommon, needs Holy Shock): every 160 ticks, a mark
  on the enemy with the most health within 60, one at a time, for 600
  ticks. Holy Shock spends it for +150% and is ready again at once.
- **Exorcism**: 400% Holy every 300 ticks at the enemy with the most
  health within 60; a sure crit on Undead and Demons.
- **Seal of Wisdom** (no family): each Holy Strike hit has 20% to take 20
  ticks off Holy Shock and Exorcism. Judgement: 300%.
- **Holy Power**: +10% crit chance to Holy Shock and Holy Strike per pick,
  two picks.
- **Illumination** (Uncommon, needs Holy Shock): a crit of Holy Shock or
  Exorcism takes 20 ticks off Holy Shock.
- **Divine Favor** (Rare, needs Holy Shock): every 400 ticks, the next
  Holy Shock within 400 ticks is a sure crit.
- **Infusion of Light** (Uncommon, needs Exorcism): a Holy Shock crit takes
  60 ticks off Exorcism.
- **Purifying Power** (Uncommon, needs Exorcism): Exorcism twice as fast.
- **Divine Precision**: Holy spells ignore 30% of Armor.
- Tree-gated: **Glimmer of Light** (Rare, node 2, needs Holy Shock), each
  Holy Shock hit leaves a Glimmer for 300 ticks, and each Holy Shock deals
  125% at its rank to the 3 nearest Glimmered enemies, its own target
  included.

### Protection

- **Seal of Fury** (starter): each Holy Strike hit adds 30% Holy and 6
  (15% of U) to a shield of at most 10% of the tower's health (130), up for
  600 ticks from its last gain. Judgement: 300%, a 50% slow and the Judged
  mark for 160 ticks.
- **Consecration**: 25% Holy to every enemy within 28 every 20 ticks, and
  every 160 ticks a second pulse of 25% on the 4 nearest within 28.
- **Holy Shield** (Uncommon): raised once an enemy stands at the ring
  (within 20), every 200 ticks: +30% block for 200 ticks or 4 blocks, and
  each block strikes the attacker for 150%.
- **Retribution Aura**: 40% Holy back at each melee attacker, every hit.
- **Hammer of the Righteous** (Uncommon): 150% Holy every 120 ticks at a
  Judged enemy within 60, else the nearest, and the 3 nearest within 12 of
  it; +30% on Judged enemies.
- **Fury Burst** (Uncommon, needs Seal of Fury): when the Fury shield
  breaks, 400% Holy to every enemy within 28.
- **Righteous Fury** (needs Seal of Fury): Fury's judgement also judges
  and slows the 2 nearest unjudged enemies within 20 of its target.
- **Reckoning** (Uncommon): each hit taken has 10% to store a swing, 4 at
  most. A Holy Strike hit releases one stored swing, whose hit releases
  the next, down to the trigger depth: 3 per swing.
- **Sacred Duty** (needs Seal of Fury): +50% Fury shield size per pick, two
  picks.
- **Reflected Light**: 15% of each hit taken, melee or ranged, back at the
  attacker.
- Tree-gated: **Avenger's Shield** (Rare, node 7), 200% Holy every 300
  ticks at a casting enemy within 60, else a Judged one, else the nearest,
  bouncing to 2 more within 25 of each; +30% on Judged enemies, and every
  enemy hit is silenced for 60 ticks.

### Retribution

- **Seal of Command** (starter): each Holy Strike hit has 35% to add 70%
  Holy. Judgement: 500%, double on a stunned enemy.
- **Seal of the Crusader** (no family): Holy Strike 40% faster and 20%
  weaker. Judgement: 300% and 20% more Holy damage taken for 800 ticks.
- **Seal of Justice** (no family): each Holy Strike hit has 10% to stun
  for 40 ticks. Judgement: 300% and a 40-tick stun, which stops a cast.
- **Hammer of Wrath** (Uncommon): 300% Holy every 120 ticks at the enemy
  with the least health among those at or under 20% within 60; any enemy
  under Avenging Wrath or the Art of War.
- **Divine Storm** (Uncommon): 120% Holy to every enemy within 24, every
  200 ticks.
- **Improved Judgement**: Judgement 25% faster per pick, two picks.
- **Swift Judgement**: every third Holy Strike makes Judgement ready.
- **Sacred Arbiter**: +20% Holy Strike damage, and Judgement's statuses,
  slows and stuns last twice as long (the Judged mark, the Crusader's
  Holy taken, Justice's stun).
- **Vengeance** (Uncommon): each crit gives +5% damage for 600 ticks, 3
  stacks.
- **Conviction**: +5% Holy Strike crit chance per pick, three picks.
- Tree-gated: **Twist of Light** (Rare, node 12), each Judgement makes the
  next Holy Strike within 160 ticks apply the Seal's strike twice.

## Tree

The root and 5 nodes per branch.

| Id | Branch | Cost | Node | Effect |
| --- | --- | --- | --- | --- |
| 1 | Holy | 1 | Holy Wrath | the ultimate |
| 2 | Holy | 2 | Glimmer of Light | opens the card |
| 3 | Holy | 2 | Twin Vigil | a tick after each Light's Vigil, a second mark on the enemy with the most health without one |
| 4 | Holy | 3 | Wrath of the Light | +50% Holy Wrath, which makes Holy Shock ready |
| 5 | Holy | 3 | Hallowed Hammer | Light's Hammer lasts 80 ticks longer, and each pulse leaves +20% Holy damage taken until the next |
| 6 | Protection | 1 | Templar's Bulwark | the ultimate, with its burst |
| 7 | Protection | 2 | Avenger's Shield | opens the card; Hammer of Justice every 200 ticks |
| 8 | Protection | 2 | Templar's Oath | +50% to the Bulwark's shield and to its 300% |
| 9 | Protection | 3 | Blessed Ground | Consecration within 34, Light's Hammer's radius +20% |
| 10 | Protection | 3 | Holy Bastion | +50% Holy Shield damage |
| 11 | Retribution | 1 | Avenging Wrath | the ultimate |
| 12 | Retribution | 2 | Twist of Light | opens the card |
| 13 | Retribution | 2 | Art of War | a Holy Strike crit lets the next Hammer of Wrath within 400 ticks hit any enemy |
| 14 | Retribution | 3 | Long Arm of the Law | Judgement reaches 80 |
| 15 | Retribution | 3 | Crusade | Avenging Wrath lasts 100 ticks longer |
| 16 | root | 2 | Light's Hammer | the placeable, after any ultimate |

## Sizing

- **Powers**: the kit and the family cards at the default rank step,
  sized for the plate tower against the shared roster: Holy Strike 100%
  every 16 ticks, the Seals' strikes 25-30% on every hit (Command 70% on
  35%), the judgements 300% (Command 500%) every 120 ticks, Holy Shock
  250% every 160, Exorcism 400% every 300, Hammer of the Righteous 150%
  on up to 4, Hammer of Wrath 300%, Divine Storm 120%.
- **Measured** (`tools/balance.lua`, 30 seeds, keystone 1;
  `tools/bossalone.lua`): the greedy picker wins 90% of seeds, Holy 93%,
  Protection 83% and Retribution 73%, while an always-Skip run falls at
  wave 13. Alone against the boss, each family's margin is 1.84 (Holy),
  2.47 (Protection) and 1.67 (Retribution), and its median time 1.12,
  1.91 and 1.18 times the reference: Protection kills slowly behind the
  most durable tower. The boss-alone build drops the tree, so the
  ultimates, Light's Hammer and the tree-gated cards are not in those
  figures.
- The always-Skip run gets further than the mail towers' (wave 13): the
  kit alone, Holy Strike with Seal of Righteousness and Judgement on the
  plate tower, holds the early waves. Weakening it costs the drafted
  families more than it costs the always-Skip run.
- The tower's health and Armor carry the class: most of its damage lands
  at the ring, so it takes the melee pack's hits that a ranged tower
  kills on the way in.

## Departures and approximations

- **Judgement** fires every 120 ticks (6 s) rather than 8 s, and aims at a
  casting enemy, then an enemy at range, then the farthest: Holy Strike
  covers the ring, so Judgement is the answer to what stays out of it.
- **Holy Shock** fires every 160 ticks (8 s), and seeks an enemy at range
  before a nearer one.
- **Seals** follow the slot-card rule: one at a time, sharing `maxRank` 4.
  Seal of Wisdom, Seal of the Crusader and Seal of Justice have no family.
- **Seal of Command**: 35% of hits, with a 500% judgement; **Seal of the
  Crusader**: -20% swing damage; **Improved Judgement**: +25% speed per
  pick; **Swift Judgement**: every third swing; **Vengeance**: 600 ticks
  (the Forever text).
- **Hammer of Justice** is the class's interrupt: it takes a casting
  enemy, any kind, and stuns it 40 ticks.
- **Holy Wrath** stuns every enemy for 40 ticks, not only Undead and
  Demons, and deals double to Undead and Demons.
- **Wrath of the Light** makes Holy Shock ready instead of marking
  enemies: Holy Wrath kills most of what it hits, so marks put after it
  found no target.
- **Templar's Bulwark**: Templar's Oath scales the shield and the 300%,
  not the absorbed part, which the burst adds as flat damage before Armor.
- **Holy Bastion**: +50% Holy Shield damage.
- **Blessed Ground**: +20% Light's Hammer radius, and Consecration within
  34.
- **Sacred Arbiter** doubles the durations of Judgement's statuses, slows
  and stuns.
- **Twist of Light** applies the Seal's strike twice on one swing after
  each Judgement; Seal of the Crusader has no strike, so it gains nothing.
- **Reckoning** releases 3 stored swings per Holy Strike hit (the trigger
  depth), the rest on the next.
- **Retribution Aura** answers melee hits only; **Reflected Light** every
  hit.
- Implementation defaults: **Consecration** as two areas (every 20 ticks
  around the tower, every 160 on the 4 nearest), **Holy Shield** raised
  once an enemy stands within 20, **Divine Favor** every 400 ticks,
  **Light's Hammer**'s 1200-tick cooldown and range 80, Glimmer of Light's
  300-tick Glimmer and 100 radius, Hammer of the Righteous's splash of 12.
- **Light's Hammer**, **Glimmer of Light**, **Avenger's Shield**, the **Art
  of War**, **Avenging Wrath**, **Divine Storm**, **Hammer of the
  Righteous**, **Templar's Bulwark** and **Light's Vigil** have no 1.x
  counterpart and come from later expansions or Season of Discovery runes.
  **Exorcism** hitting any enemy, **Infusion of Light** and **Purifying
  Power** follow the rune versions.

## Statuses on one enemy

Light's Vigil (or Twin Vigil's mark), the Glimmer, the Judged mark, the
Crusader's Holy taken and Hallowed Hammer's can all sit on one enemy:
five of the six status entries an enemy holds, so none has to make room
for another.
Twin Vigil's mark never joins Light's Vigil on one enemy.
