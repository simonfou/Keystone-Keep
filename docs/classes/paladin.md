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
  the slot's rank, and a Seal's judgement and strike take that rank.
  Every ability works under every Seal: a Seal only changes what the
  swings and the judgements add. The draft is the only way to change
  Seal, and a replaced Seal, Righteousness included, can be drafted back.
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
build can take (see Departures); each is listed below with the family it
serves best.

### Holy

- **Holy Shock** (starter): 250% Holy every 160 ticks within 60, at the
  nearest enemy carrying Light's Vigil, else the farthest.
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
- **Righteous Fury** (needs Seal of Fury): as Judgement fires, before the
  Seal's judgement lands, its target takes the Judged mark and a 50% slow
  for 160 ticks (renewed when it carries them already), then so do the 2
  nearest unjudged enemies within 20 of it. It works under every Seal.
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

Holy Shield, Retribution Aura, Reckoning and Reflected Light answer hits
on the tower; Fury Burst and Sacred Duty grow the Fury shield. They are
the class's retaliation and defence cards: the boss-alone measure leaves
them out.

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

Improved Hammer of Justice is no node of its own: its shorter cooldown
comes with node 7, so the Protection branch keeps five nodes.

## Balance

Measured with `tools/balance.lua` (no tree nodes; 40 seeds at keystone
1, 30 at keystone 5) and `tools/bossalone.lua` (5 seeds):

| Picker | Keystone 1 | Keystone 5 |
| --- | --- | --- |
| greedy | 90% | 3%, wave 12.4 |
| holy | 85% | 0%, wave 12.3 |
| protection | 88% | 20%, wave 16.0 |
| retribution | 78% | 0%, wave 13.1 |
| always Skip | 0%, dies at wave 12.7 | 0%, wave 10.2 |

- The greedy picker takes the first starter in card order, Holy Shock, so
  its runs are Holy runs with a wider mix of cards. Each family picker
  wins 78% or more on its own, so the greedy win does not rest on that
  order.
- Holy Shock aims at the farthest enemy in reach. Aimed at the nearest
  enemy that attacks at range instead, the Holy picker won 95% of the
  same 40 seeds; the farthest keeps the three families closer together.
- The always-Skip run gets further than the mail towers' (wave 13 of 20):
  the kit alone, Holy Strike with Seal of Righteousness and Judgement on
  the plate tower, holds the early waves, and it falls well before the
  boss. Weakening the kit costs the drafted families more than it costs
  the always-Skip run.
- Boss alone, against the real tower: margins 1.84 (Holy), 2.47
  (Protection) and 1.67 (Retribution), median 1.84; times x1.12, x1.91
  and x1.18 the reference. Protection kills slowly behind the most
  durable tower: its damage is Consecration, Hammer of the Righteous and
  the Fury judgement, and its retaliation cards stay out of the measure.
  No family needed a scaler, so the prepared ones (Protection: the Judged
  bonus extends to Holy Strike; Retribution: the Art of War as a family
  card) are not applied. The boss-alone build drops the tree, so the
  ultimates, Light's Hammer and the tree-gated cards are not in those
  figures.
- The tower's health and Armor carry the class: most of its damage lands
  at the ring, so it takes the melee pack's hits that a ranged tower
  kills on the way in.
- The tick at 500 entities takes 0.70 to 0.77 ms headless, 1.7 to 1.8
  times the Shaman's.

## Simplifications

- **Hammer of Justice** stuns any casting enemy, an elite too, for 40
  ticks: control has no per-kind duration.
- **Holy Wrath** hits and stuns every enemy for 40 ticks, and deals double
  to Undead and Demons, which are stunned no longer than the rest.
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
  take double" a second pulse on the 4 nearest every 160 ticks.
- **Divine Storm** deals damage only, with no heal.
- **Righteous Fury** takes the 2 unjudged enemies nearest the judged one.
- **Glimmer of Light**'s "3 Glimmered enemies" is the burst's cap of the
  3 nearest Glimmered ones; Glimmers last 300 ticks.
- **Retribution Aura** answers melee hits only; **Reflected Light** every
  hit, melee and ranged, at 15% of its damage.
- **Templar's Bulwark** on a boss: the 300% of Holy Strike deals 25%, as
  every ultimate's hit, but the absorbed part is stored power, which a
  hit adds after the boss scale, so the boss takes all of it. It is
  damage the boss dealt into the shield, at most the tower's base health.

## Not in the card set

The Blessings, the Auras other than Retribution Aura, and Repentance are
not cards. The Blessings and the other Auras strengthen a party, and the
tower fights alone; Repentance, a long incapacitate on one humanoid,
would add a third single-target stun beside Hammer of Justice and Seal of
Justice.

## Departures from the design's numbers

Each one is measured (see Balance); the design's number comes first.

- **Judgement** every 160 ticks at a casting enemy, else the farthest;
  here every 120, and it seeks an enemy at range before the farthest:
  Holy Strike covers the ring, so Judgement is the answer to what stays
  out of it. As designed, the Protection and Retribution pickers won 27%
  and 0% of 30 seeds, falling to the archers; seeking ranged enemies at
  160 raised them to 53% and 43%.
- **Holy Shock** every 100 ticks, here 160, with Light's Vigil's reset on
  top, and closer to the 1.x spell's long cooldown: at 100 the Holy picker
  won every seed and its boss-alone margin rose to 2.06, while the other
  families stayed where they were.
- **Seal of Command** on 25% of hits with a 400% judgement, here 35% and
  500%; **Seal of the Crusader** -30% swing damage, here -20%; **Swift
  Judgement** every fifth swing, here every third. At the design's numbers
  the Retribution picker won 50% of 60 seeds and its boss-alone margin was
  1.16.
- **Improved Judgement** -20 ticks per pick, here +25% speed per pick (96
  and 80 ticks): no modifier cuts a cooldown by a fixed amount.
- **Vengeance** lasts 600 ticks, Forever's duration, where the design
  gave none.

Departures from the design's rules, each for the reason given:

- **Avenger's Shield** aims at a casting enemy before a Judged one, where
  the design says Judged first: the design also counts it among the
  Paladin's extra interrupts, and under Seal of Fury a Judged enemy is
  almost always in reach, so Judged first would leave casts to finish.
- **Holy Shield** is the 1.x spell: +30% block chance for 200 ticks or 4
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

## Implementation defaults

Numbers the design leaves open: Exorcism every 300 ticks; Hammer of the
Righteous every 120 ticks within 60, its splash 12; Avenger's Shield
every 300 ticks, 3 targets, jumps of 25; Divine Storm every 200 ticks
within 24; Holy Shield every 200 ticks once an enemy stands within 20;
Divine Favor every 400 ticks; Light's Hammer within 80; the Wisdom,
Crusader and Justice judgements 300%. Seal of Wisdom's "Holy cooldowns"
are Holy Shock and Exorcism.

## Sources

- **Forever's own kit**: Holy Strike, Seal of Fury and its Improved Seal
  of Fury (Fury Burst), Light's Vigil, Templar's Bulwark, Hammer of the
  Righteous, Divine Precision, Infusion of Light, Purifying Power, Sacred
  Duty, Swift Judgement, Sacred Arbiter and Twist of Light are Forever
  spells and talents, beside the
  1.x Seals, Judgement, Hammer of Justice, Holy Shock, Exorcism,
  Consecration, Holy Shield, Retribution Aura, Reckoning, Vengeance,
  Conviction, Holy Power, Illumination, Divine Favor, Holy Wrath and
  Hammer of Wrath. Many of them take a new effect here: the 1.x spell
  heals, restores mana or raises threat, where a tower needs damage.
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
