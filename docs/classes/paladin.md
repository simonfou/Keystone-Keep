# Paladin

The Paladin's class content (`Content/Paladin.lua`, strings in
`Locales/enUS_Paladin.lua`, tests in `tests/classes/paladin.lua`): a plate
tower of Holy melee. Holy Strike swings at whatever reaches the ring,
Consecration burns the ground around it, one Seal changes every swing,
and Judgement throws that Seal at what stands or casts. The families
build on it with Holy Shock and Exorcism (Holy), a shield, blocks and
blows that answer the enemies at the ring (Protection), or a faster,
heavier Judgement and execute (Retribution). It runs on `Content.roster`
(the Scourge and the murlocs, [enemies.md](../enemies.md)) with its
rules, under which a Skip heals nothing: every enemy walks into contact,
and its ranged damage is the casts it makes on its way in.

## Kit

- Unit 40: one rank-1 Holy Strike. Tower 1900 health, Armor 60, 5%
  dodge, five spell slots. Ids from block 2. A plate tower: more health
  and Armor than the mail towers (1000 and 40), sized to stand in the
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
  the nearest elite or boss, else the nearest enemy that stands (at the
  ring, or stopped: never one walking in, nor one held by a stun). With
  none, it waits. It deals nothing itself: the Seal that holds the slot
  answers its cast with a judgement of its own on the same target.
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
  190 health (10% of the tower's) dropped within 80 for 14 s, every
  60 s. Every 2 s it deals 30% Holy and a 50% slow for 2 s to every
  enemy within 20.
- **Slots**: five spell slots. The Seals take the Seal slot, not a spell
  slot.
- **Counters**: Swift Judgement (3 swings), Reckoning's stored swings (4)
  and Templar's Bulwark's store (what the shield absorbed, 1900 at most).
- Every MELEE row reaches 28 or less with its splash: Holy Strike (24),
  Hammer of the Righteous (16, its splash 12) and Divine Storm (24). A
  test holds it. Songflower, the neutral card of +10% range and area
  radius a pick, moves these bounds out with it.
- Beyond 28 the Protection and Retribution families act only on an enemy
  that shows why on the board: a caster mid-cast (its cast bar), an
  elite or a boss (its frame).
  - Judgement takes a caster mid-cast, an elite or a boss, and beyond 28
    nothing else; Righteous Fury's marks, Avenger's Shield and Hammer of
    Wrath take only enemies that stand.
  - Hammer of Justice stops casts.
  - A test plays two runs per family and watches every strike of a tower
    ability beyond 28, power 0 included: Hammer of Justice aside, each one
    is on a caster mid-cast, an elite or a boss, and the attacks beyond
    28 are under 5% of all.
  - The Holy cards Holy Shock, Light's Vigil and Exorcism reach 60 on any
    enemy, in the Holy family's runs and in any other that drafts them
    (see Departures).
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
| Retribution | Seal of Command | Avenging Wrath: for 20 s, +30% damage, Judgement every second and Hammer of Wrath on any enemy that stands (11) |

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

- **Holy Shock** (starter): 250% Holy every 5 s within 60, at the
  nearest enemy carrying Light's Vigil, else the farthest.
- **Light's Vigil** (Uncommon, needs Holy Shock): every 8 s, a mark on
  the enemy with the most health within 60, one at a time, for 30 s.
  Holy Shock spends it for +150% and is ready again at once.
- **Exorcism**: 400% Holy every 15 s at the enemy with the most health
  within 60; a sure crit on Undead and Demons.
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
  125% at its rank to the 3 nearest Glimmered enemies, its own target
  included.

### Protection

- **Seal of Fury** (starter): each Holy Strike hit adds 30% Holy, and 6
  hits in 10 add 1 (2.5% of U) to a shield of at most 10% of the tower's
  health (190), up for 30 s from its last gain. Judgement: 300%, a 50%
  slow and the Judged mark for 8 s.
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
- **Sacred Duty** (needs Seal of Fury): +50% Fury shield size per pick, two
  picks.
- Tree-gated: **Avenger's Shield** (Rare, node 7), 200% Holy every 15 s
  within 60 at a casting enemy, else an elite or a boss, else the nearest
  enemy that stands, bouncing to 2 more within 14 of each; +30% on Judged
  enemies, and every enemy hit is silenced for 3 s.

Holy Shield, Retribution Aura and Reckoning answer hits on the tower;
Fury Burst and Sacred Duty grow the Fury shield. They are the class's
retaliation and defence cards: the boss-alone measure leaves them out.

### Retribution

- **Seal of Command** (starter): each Holy Strike hit has 35% to add 70%
  Holy. Judgement: 500%, double on a stunned enemy.
- **Seal of the Crusader** (no family): Holy Strike 40% faster and 20%
  weaker. Judgement: 300% and 20% more Holy damage taken for 40 s.
- **Seal of Justice** (no family): each Holy Strike hit has 10% to stun
  for 2 s. Judgement: 300% and a 2 s stun, which stops a cast.
- **Hammer of Wrath** (Uncommon): 300% Holy every 6 s within 60 at the
  enemy with the least health among those at or under 20% that stand;
  under Avenging Wrath or the Art of War, any enemy that stands and no
  stun holds.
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
| 3 | Holy | 2 | Twin Vigil | a tick after each Light's Vigil, a second mark on the enemy with the most health without one |
| 4 | Holy | 3 | Wrath of the Light | +50% Holy Wrath, which makes Holy Shock ready |
| 5 | Holy | 3 | Hallowed Hammer | Light's Hammer lasts 4 s longer, and each pulse leaves +20% Holy damage taken until the next |
| 6 | Protection | 1 | Templar's Bulwark | the ultimate, with its burst |
| 7 | Protection | 2 | Avenger's Shield | opens the card; Hammer of Justice every 10 s |
| 8 | Protection | 2 | Templar's Oath | +50% to the Bulwark's shield and to its 300% |
| 9 | Protection | 3 | Blessed Ground | Consecration within 34, Light's Hammer's radius +20% |
| 10 | Protection | 3 | Holy Bastion | +50% Holy Shield damage |
| 11 | Retribution | 1 | Avenging Wrath | the ultimate |
| 12 | Retribution | 2 | Twist of Light | opens the card |
| 13 | Retribution | 2 | Art of War | a Holy Strike crit lets the next Hammer of Wrath within 20 s hit any enemy that stands |
| 14 | Retribution | 3 | Long Arm of the Law | Judgement reaches 80 |
| 15 | Retribution | 3 | Crusade | Avenging Wrath lasts 5 s longer |
| 16 | root | 2 | Light's Hammer | the placeable, after any ultimate |

Improved Hammer of Justice is no node of its own: its shorter cooldown
comes with node 7, so the Protection branch keeps five nodes.

## Balance

No tree nodes, keystone 1, with `tools/balance.lua`'s pickers on 60
seeds (i = 2001-2060) and, for the families, on the 240 seeds
i = 2001-2240 (tuned on i = 1-100); `tools/feel.lua` on 20 (i = 1-20)
and `tools/bossalone.lua` (5 seeds):

| Picker | Wins, i = 2001-2060 | Wins, i = 2001-2240 | Alive mean / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 33% | | 23.3 / 90 | 1878 |
| random | 30% | | | |
| holy | 38% | 39% | 22.3 / 90 | 1839 |
| protection | 67% | 68% | 20.9 / 78 | 1794 |
| retribution | 45% | 48% | 22.3 / 79 | 1858 |
| always Skip | 0 of 60, at wave 12 (28), 13 (27) or 14 (5) | | | |

- The greedy picker takes the first starter in card order, Holy Shock, so
  its runs are Holy runs with a wider mix of cards.
- Runs are lost late: of the families' 90 losses on i = 2001-2060, 70
  come on wave 19 or 20, the other 20 on 15 to 18.
- Consecration carries about half of every family's damage (49% to 60%
  on i = 1-20), Holy Strike 13% to 17%. The ring holds 21 to 22 enemies
  on average, and 93% to 99% of the ordinary deaths fall within 28.
- Always-Skip holds the ring on the kit alone (Holy Strike, Consecration
  and Judgement under Seal of Righteousness), but its Skips heal nothing:
  its tower's health runs out between waves 12 and 14, where nearly every
  drafting run reaches wave 16 or later.
- Protection wins most: its Fury shield takes the 1-health hits of the
  bodies at the ring (it absorbs 9% of the damage taken). With no gain at
  all its picker won 15% of i = 1-60; with a gain of 1 on every hit, 72%.
- Keystone 5 (i = 2001-2060, no gate): Holy 0%, Protection 3%,
  Retribution 0%, at about wave 12 to 14.
- Boss alone at keystone 7, against the real tower: margins 2.68 (Holy),
  1.40 (Protection) and 2.44 (Retribution) on Ramstein, 2.70, 1.47 and
  2.62 on Aku'mai. Protection kills slowly behind its retaliation cards,
  which stay out of the measure: its time is x2.09 the reference.
- Casts the kit stops (i = 1-20): 11% to 12% of the casts started on the
  approach and 25% to 35% of those started at contact; another 17% to
  21% of the approach casts end with their caster's death.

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
each hit taken back at its source, carried 0.3% of the damage owned
from the start of a run on the roster: the roster's hits on the tower
are a few health each, so its share rounds to nothing, and Retribution
Aura already answers the melee hits.

## Departures from the design's numbers

Each one is measured (see Balance); the design's number comes first.

- **Tower health** 1300, here 1900: on the roster every enemy reaches
  the ring and a Skip heals nothing. At 1300 the Holy and Retribution
  pickers won none of 10 seeds, and Protection 5.
- **Holy Shock** every 5 s, the design's number, with Light's Vigil's
  reset on top. At 8 s the Holy picker won 23% of i = 1-60 at 1800
  health, against 40% at 5 s.
- **Seal of Fury** adds 15% of U to its shield on every hit, here 1 (2.5%
  of U) on 6 hits in 10. Every body at the ring costs the tower at least
  1 health a hit, so each point of shield is a hit not taken: at 6 a hit
  the Protection picker won 90% of i = 1-100, at 1 a hit 69%, at 1 on 6
  hits in 10 60%. The shield's cap (10% of the tower's health) holds.
- **Seal of Command** on 25% of hits with a 400% judgement, here 35% and
  500%; **Seal of the Crusader** -30% swing damage, here -20%; **Swift
  Judgement** every fifth swing, here every third. At the design's numbers
  the Retribution picker won 50% of 60 seeds on the shared roster, and
  its boss-alone margin was 1.16.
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
  nearest enemy that stands, where the design says a casting enemy, else
  the farthest: on the roster every enemy walks into contact, so the
  farthest is one still walking in, with nothing on the board to show why
  the tower strikes it.
- **Hammer of the Righteous** within 16, its splash 12, where the design
  gives no range: it is a weapon strike, so its hits land within 28.
- **Avenger's Shield** bounces within 14, so a throw at the ring stays
  within 28, and aims at a casting enemy before an elite or the ring,
  where the design says Judged first: the design counts it among the
  Paladin's extra interrupts.
- **Righteous Fury** and **Hammer of Wrath** take only enemies that stand
  (at the ring or stopped to cast), never one walking in.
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
  design has it: Holy Shock and Exorcism reach 60 on any enemy, but 93%
  of its kills fall within 28, so its feel gate is the melee role's.

## Implementation defaults

Numbers the design leaves open: Exorcism every 15 s; Hammer of the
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
