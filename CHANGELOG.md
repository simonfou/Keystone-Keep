# Changelog

Versions follow the `## Version` line of `KeystoneKeep/KeystoneKeep.toc`. The
save format, the simulation rules and the content are versioned separately
inside the addon.

## Unreleased

### Changed

- WoW Forever is the only client of the first release: the TOC lists interface
  16001 only, and the README and design brief no longer name Classic Era as a
  target. The Classic Era compatibility code stays.

### Added

- Reset progress… at the bottom of the Options panel (WoW Forever): after a
  confirmation in the window, erases the run in progress, the profile, the
  records, the achievements and the codex, and keeps the settings. The chat
  post of a new best stays silent until a win beats the best from before the
  reset.
- Addon shell: one TOC for Classic Era and Forever, client detection by
  interface number, and a compatibility layer that wraps every game API the
  addon uses.
- Account-wide saved data with a schema version.
- Game window: movable and resizable, drawn below Blizzard's panels, never
  takes keyboard focus; hides and pauses in combat and comes back paused.
- Pause menu (Resume, Restart, Main menu, Abandon run); a paused run never
  resumes on its own.
- Fixed-tick driver at 20 ticks per second with capped catch-up; a Lua error
  during a tick stops the run and keeps its last good state.
- Board drawn from pooled textures, interpolated between ticks.
- The run in progress is saved at logout and restored paused at login. A
  won run is saved too and comes back to its victory screen, with what it
  earned and Endless still on offer, until a new run or another class
  drops it; the setup screen says so while it waits.
- Slash commands `/kk`, `/kk new`, `/kk reset` and `/kk perf`.
- MIT licence.
- Effect system core (simulation rules 2, save format 2): abilities defined
  as data, with cooldowns that haste shortens exactly; a damage pipeline with
  ranks, modifiers, target bonuses, crits, the boss scale and armor; target
  selectors, chains, areas and field-wide hits; statuses with damage over
  time and marks; slows, roots and stuns with an immunity window and boss
  rules; separate random streams for crits and procs.
- Triggers and enemy casts (simulation rules 3, save format 3): enemies that
  cast bolts at the keep or heal each other, and a built-in interrupt that
  locks the caster out; triggers on hit, crit, kill, cast, damage-over-time
  tick and hit taken, run in order after the action that caused them, with
  chances, internal cooldowns and a depth cap; delayed echoes, extra
  attacks, cooldown resets, counters that fire an ability at their cap, and
  zaps that spend a counter; keep buffs with modifiers, charges and a boss
  share of their bonus. The enemy grid is rebuilt only when a query needs
  it.
- Allies and the ultimate (simulation rules 4, save format 4): totems in
  four element slots that the tower drops again after they expire or die,
  with their own abilities, auras and triggers; a placeable ward dropped at
  a point the player picks; taunts that pull enemies off their ray to the
  ward or pet that taunted them; summoned pets that chase and bite; a
  manual ultimate fired once per run. Abilities can burst from a totem,
  start on a fuse, read another ability's rank or a fixed one, and buffs
  can raise a tag's rank and fire an ability when they end. A boss takes a
  quarter of what an ultimate adds, speed included.
- Cards and the draft (simulation rules 5, save format 5): Spell, Rank,
  Talent and Stat cards defined as data; a starter draft, then a draft at
  each wave end that freezes the run until a pick or Skip (only Skip when
  no card is eligible); offers weighted
  by rarity and owned families, never two with the same icon; spell slots,
  pick limits, tag needs and exclusions; Rank cards for owned spells; totem
  cards that replace the totem of their element and keep its rank; card
  modifiers and trigger chances that stack per pick.
- The Shaman: its kit (Lightning Bolt and Earth Shock), 34 class cards
  across Elemental, Enhancement and Restoration, 10 neutral cards, three
  ultimates (Chain Lightning, Rage of the Farseer, Call of the Elements) and
  Stoneclaw Totem as the placeable, with their names and card faces in the
  locale table. New primitives for them: splash hits, marks
  with charges, timed talents, cooldown overrides, buff and totem duration
  modifiers, max health and range-share modifiers, totem expiry triggers and
  wave-start triggers.
- Enemies, waves and keystone levels (simulation rules 6): a roster of
  swarmers, runners, bruisers, archers, casters, healers, elites, an elite
  caster, a mini-boss and a boss, the last two calling adds as they walk;
  20 waves of 30 s with a scale per wave; keystone levels that add 10% enemy
  health, damage and cast power each, compounding; the boss wave won once
  the boss dies; a draft after the mini-boss wave that opens on a Rare or
  better card. `tools/balance.lua` plays scripted pickers headless and
  reports win rates per keystone level.
- The Shaman's class tree and The Keep (simulation rules 7, save format 6):
  16 tree nodes across Elemental, Enhancement and Restoration, each branch
  opening with its ultimate, five nodes that open cards for the draft and
  one that unlocks Stoneclaw Totem; two Keep nodes shared by every class
  (+4% health and +3 Armor per rank, five ranks each). A run's header
  carries its loadout, checked against the content and the keystone level.
  Milestones (waves 5, 10 and 15 survived, and the win) pay class and Keep
  points once per class and level, a win opens the next level, and respec
  is free. New primitives: Armor modifiers, triggers that wait for a keep
  buff, and later firings. `tools/balance.lua` takes a loadout.
- Playable Shaman runs in the window: a setup screen (class, keystone level
  picker, ultimate, free points), the class tree and The Keep with tooltips,
  buy and respec; the draft screen (starter spells, rank cards, rarity
  colours, Skip); a HUD with wave, keystone level, the placeable's cooldown
  and the ultimate button; a click on the board drops Stoneclaw Totem. Area
  flashes, hit sparks, casting enemies tinted, totems fanned around the
  tower. Milestones are claimed as the run reaches them; a win offers the
  next level. Test commands `/kk grant <n>` and `/kk unlock <n>`.
- A run's nodes: the chosen ultimate's first, then the placeable's, then
  the rest in tree order, so a capped level keeps both.
- A wave cleared before its 30 s are up brings the draft and the next wave
  at once, and the spawns still to come move as much earlier (simulation
  rules 8, save format 7). Stoneclaw Totem comes back every 30 s, 20 s
  with Elemental Reach.
- The menus hide the board behind them, their buttons sit under the hint
  however many lines it takes, and the end screen counts a run's points
  across a reload.
- Mines (simulation rules 9, save format 8): a ward that waits for an
  enemy within its trip radius, its abilities on hold, then starts them
  and leaves a set time later. Capacitor Totem is one: it trips when an
  enemy comes within 40, stuns within 40 at the end of its 2 s fuse, and
  comes back 20 s after it tripped.
- Sturdier progress and content checks (simulation rules 10):
  - a restore rejects tower abilities that the run's loadout and picks do
    not give;
  - Keep ranks are saved by node id, so they stay on their node when the
    Keep gains or reorders nodes;
  - a profile spent past its points, or holding nodes the content lacks,
    is fitted back to its content and points on first use;
  - content is rejected when a starter or kit card waits for a tree node,
    a trigger fires a manual ability, or a later firing names an area
    centred on a target;
  - a header field set to false is rejected rather than read as 0.
- Spirit of Zandalar is offered only to a run that has an ultimate, and
  Maelstrom Rage fires its own bolt without Maelstrom Weapon.
- `tools/balance.lua` trims a loadout to each keystone level's point caps,
  as the game does, instead of stopping.
- Triggers, mines and saved drafts (simulation rules 11):
  - a run saved while its draft offers a card that needs the ultimate
    restores;
  - no trigger fires the ultimate or the placeable again, by an echo, an
    extra firing of the cast or a firing already queued;
  - a waiting mine is out of every trigger's reach, and a cooldown
    override leaves its fuse alone;
  - when a tree node unlocks the placeable, a card that needs its tag
    waits for that node;
  - a profile drops a node it holds without one it comes after;
  - content is rejected when a full counter or a zap names a manual
    ability, a mine leaves before its fuse ends, or a wave start fires an
    area centred on a target.
- Shared content for every class: the rules, the enemy roster and its
  waves, the neutral cards and their buff live in one shared set that
  every class set references. Enemies carry a creature type (Beast,
  Undead, Demon, Humanoid). Each class numbers its ids in its own block,
  a world holds 128 ability rows, and tags and marks run to bit 2^29,
  split into shared and class-local ranges. A restore compiles only the
  set its snapshot names.
- Ability rows (simulation rules 12 and 13): priorities within a tick,
  gates on a firing (a keep buff up or not, enemies or an elite in reach,
  the tower's health) and a fallback when a row cannot fire; talents and tree nodes that own timed
  rows.
- Targeting (simulation rules 14 and 15): shared marks read from an
  enemy's state (held, stunned, low, casting, walking, melee, boss,
  caster, Undead, Demon), selector stages that score and filter, area and
  trigger filters, and stages that skip marked or held enemies.
- Slots and the draft (simulation rules 16 to 18): one-card slots (a
  stance, a Seal, a pet, a demon, an Aura group) with a starting card that
  the draft can offer again once replaced, card groups with a number of
  places, and family gates; talents that join the ward standing in a
  slot.
- Resources and the action lane (simulation rules 19 and 20, save format
  9): counters such as Rage, combo points, Arcane Charges and soul
  shards, with costs, spend-all finishers, decay, a share kept at each
  wave start and a hold while a buff is up; one global cooldown and cast bar per tower,
  with casts and channels.
- Trigger events (simulation rules 21 and 22): triggers on an enemy's
  death, with spreads from where it fell; cooldown cuts and resets,
  heals, free cleaves, reflects and statuses fired by triggers; proc
  chance modifiers by tag.
- Statuses (simulation rules 23 and 24, save format 10): stacks and
  statuses that build up by themselves, pools that share what a hit
  filled (Ignite, Deep Wounds), damage-taken, Armor and attack debuffs,
  marks one enemy holds at a time, statuses newer ones never evict, and
  damage modifiers per status or stack on the target; finishers that
  scale a status or a control by the points spent.
- Tower defence (simulation rules 25 and 26, save format 11): shields
  with their own cap, break triggers and stored power, block and dodge,
  damage taken, health costs and leech, stacking buffs.
- Control (simulation rules 27 and 28, save format 12): pulls and knocks,
  lockouts that stop any cast, attack slows and disarms, stuns that
  damage breaks and freezes, with their duration modifiers; a boss never
  moves, an attack slow holds it half as hard and a freeze only slows
  it and stops its cast.
- Allies (simulation rules 29 and 30, save format 13): wards dropped at a
  target (Flamestrike, Blizzard, traps), areas centred on the tower or the
  pets, pets with a leash, their own selector, Armor and health
  modifiers, and pet slots whose beast grows a rank every 3 waves and
  whose training cards stay with that beast.
- Eight more classes, each with its kit, three families of cards, a
  16-node tree with three ultimates and a placeable, its strings and a
  tower whose Armor follows its armour type (its health is in the class's
  entry under Changed):
  - the Warrior (plate, Armor 70): Rage, a stance with each starter,
    47 cards across Arms, Fury and Protection; Bladestorm, Recklessness
    and Challenging Shout; Mocking Banner;
  - the Paladin (plate, Armor 60): Seals and Judgement, 34 cards
    across Holy, Protection and Retribution; Holy Wrath, Templar's
    Bulwark and Avenging Wrath; Light's Hammer;
  - the Hunter (mail, Armor 40): Auto Shot, a beast that levels
    with the waves, 45 cards across Beast Mastery, Marksmanship and
    Survival; Bestial Wrath, Rapid Fire and Wildfire Bomb; Frost Trap;
  - the Rogue (leather, Armor 30): combo points, Stealth at every
    wave start, openers and poisons, 49 cards across Assassination,
    Combat and Subtlety; Venom, Killing Spree and Shadow Dance; Distract;
  - the Priest (cloth, Armor 20): a kit Power Word: Shield, two
    Auras, 37 cards across Discipline, Holy and Shadow; Ultimate
    Penitence, Halo and Mind Sear; Void Tendrils;
  - the Mage (cloth, Armor 20): Arcane Charges, burns and freezes,
    a Ward slot, 41 cards across Arcane, Fire and Frost; Arcane Power,
    Combustion and Blizzard; Ring of Frost;
  - the Warlock (cloth, Armor 20): damage over time, soul shards
    and demons, 40 cards across Affliction, Demonology and Destruction;
    Bane of Doom, Inferno and Hellfire; Exhaustion;
  - the Druid (leather, Armor 30): Wrath and three forms, treants,
    38 cards across Balance, Feral and Restoration; Hurricane, Berserk
    and Tranquility; Nature's Grasp.
- Balance tools for every class: `tools/balance.lua` takes the class,
  family pickers by index or name and an auto-placer for the placeable;
  `tools/bossalone.lua` measures each family alone against each end boss
  at keystone 5, with its time to kill against the median of every
  class's families and its margin against the class's real tower.
- Headless tests for every class set, run in parallel shards by
  `tools/test.sh`: budgets and id blocks, strings, tough runs that fire
  every ability, exact restores, zero allocation and tick time at 500
  enemies, the skip gate as a win rate over 24 seeds, the tree; each
  class's content hash is pinned.
- A class picker on the setup screen: arrows step through the classes
  on offer and wrap around, the last class chosen is remembered across a
  reload, and the keystone level, points, ultimate and tree follow the
  choice. A run in progress keeps its own class; choosing another class
  after a run has ended drops its end screen. Test command
  `/kk class <name>`, by class key or name.
- A question before a click that would lose the run in progress: the
  pause menu's Restart and Abandon run, and Start run during a run, ask
  once in the window, the run staying paused; Cancel goes back with
  nothing changed. The end and fault screens and `/kk new` do not ask.
  The menus scale down with the window, so that every button stays on
  the board at its smallest size.
- Headless UI tests on a mock client: every class picked, played with
  its drafts, placeable and ultimate, and abandoned through the window
  with no frame or texture left behind; every string the UI shows checked
  against the locale files; a look for every kind a class can put on the
  board.
- Board visuals, presentation only (no simulation rule, save format or
  content hash changes):
  - allies other than the tower draw as discs and enemies as squares;
    ground wards (Blizzard, Flamestrike, Ring of Frost, Rain of Fire, the
    cursed ground, Volley) are see-through discs under the enemies inside
    them; area flashes are discs, and every splash strike has an area
    look of its own;
  - a stunned, frozen, rooted or slowed enemy takes that state's colour
    while it lasts; a mine is dim while it waits, flashes when it trips
    and blinks while its fuse burns;
  - bolts fly from each shot and chain arc to the hit that follows, the
    enemies' in a colour of their own;
  - health bars over elites, mini-bosses and the boss, and the boss's
    health on a strip along the board's top edge;
  - the tower's state on a badge (form, Seal, stance, Aspect, Armor or
    Stealth, with the tower half transparent in Stealth), a ring under
    the tower while a buff ultimate runs, and counters as pips under it;
  - the name and icon of each ability the tower fires, above it for 1 s,
    at most four rows, the base attack left out;
  - the Warrior's tower in its class colour;
  - on Forever, the player's own character on the tower as its hero (a
    race of their faction that can play the class when theirs cannot, such
    as an Orc for an Undead Hunter),
    dressed in the played class's outfit: white vendor pieces of its
    armour type and a plain weapon at first, then one piece of the
    class's dungeon set per keystone won (wrist, waist, feet, hands,
    legs, shoulder, chest, head), its prestige weapon from keystone
    9, then the pieces of Forever's own tier 1 set of the class its
    Champion achievement unlocked, one a win from keystone 10 to 15
    (feet, hands, legs, shoulder, chest, head, each over the dungeon
    set's piece; the wrists and waist keep it);
    it shows only once no try-on was refused and every slot reads
    back as the outfit dresses it (or, on a client without that reader,
    every try-on answered Success), and dresses again behind alpha 0
    when the board was hidden or the player's model changed. The 2D
    tower stands in while it dresses, and the class's display once it
    failed. A win that raises the class's best names the piece earned
    on the end screen;
  - on Forever, thirteen tower skins: outfits the hero wears instead of
    its keystone outfit, one per class (its rank 13 honour set, in the
    player's faction's version) and one per armour type (a Scholomance
    set), with the keystone's weapon still in hand. The achievements
    unlock them: a class outfit with its class's Adept, a win at
    keystone +5 with it, a shared one with its armour type's Veteran,
    a win at +7 with a class of that type. Run setup chooses one per
    class, with a tooltip naming the achievement that unlocks each, and
    the end screen names an outfit a win unlocked under its achievement;
  - a 3D model on the tower for every class in a ModelScene, shown on
    Classic Era and on Forever when the hero cannot show (the Shaman's Earth totem, the Warrior's battle standard of the
    player's faction, the Paladin's charger, the Priest's Spirit of
    Redemption, the Warlock's dreadsteed, the Druid's current form, over
    the hero too, the Hunter's wolf, the Mage's water elemental and the
    Rogue's SI:7 agent, or a Deathstalker for the Horde), with the 2D
    tower whenever the model API, the load or its framing fails;
  - the tower's model plays an attack animation when the tower fires a
    melee ability and a cast animation for any other: the Druid's form,
    and every class's hero (a two-handed swing, a bow shot, a dagger
    strike or a spell cast). Of the shots of one frame, the ability with
    the longest cooldown gestures. A gesture is never restarted before
    it had its time: it plays up to 1.5 times faster when the tower's
    shots come closer than its length, a shot that lands earlier starts
    none, and the model stands again shortly after. A pause stands a
    gesture before the model pauses, and the end screen lets it finish
    and stand;
  - on Forever, the rarest ability of a render that has a spell visual
    plays its cast kit on the hero, or on the creature display that
    stands in for it, once, gesture or not, its particles at half size,
    cleared after three seconds (Whirlwind's after one, Fan of Knives'
    after a quarter) and on a pause, a reset,
    a hidden board or a new world (Content/SpellKits.lua,
    presentation only: no simulation or content change). Buffs, the base
    attack and abilities without a visual play none; a spell-sound mute
    in the options, beside the chat mute, leaves out the kits that carry a
    sound;
  - draft offers framed by card kind, a tooltip with the card's full
    name, face and note, and Rank faces that read "+1 rank: <name>
    <numeral>".
  A steady frame of 500 entities makes no widget call. Headless tests run
  every class on a mock Forever client and hold a busy frame of 500
  entities to each module's widget-call allowance.
- Approach casts (simulation rules 31): an enemy's `castFrom` lets a
  Bolt or Heal caster stop and cast on its way in once it stands within
  that distance of its target, then walk on to contact; a bolt cast from
  there lands from where it was cast. A healer waiting on its approach
  scans for a hurt ally in about half the time.
- Packs (simulation rules 32, save format 14): a wave group spawns its
  enemies in packs of `pack` bodies on neighbouring rays, spread over
  `arc` rays to either side, in rows of `rows` 3 units apart; `turn`
  centres a pack a set number of rays from the pack spawned before it,
  so two groups come from opposite sides. A world without room for a
  whole pack holds it and every later spawn.
- Wave alternatives (simulation rules 32, save format 14): a wave may
  list 2 to 16 alternatives, and the first draw of its spawn stream
  picks one as it starts, so the seed alone decides which enemies a run
  meets. On the last wave the boss rule reads the picked alternative's
  bosses. A `wave` event marks each wave start.
- Death spawns and the fuse (simulation rules 33): `deathEnemy` and
  `deathCount` spawn adds where an enemy fell, however it died, with a
  `split` event; `fuse` makes an enemy die once its attack resolves,
  with an `explode` event. Compile refuses chains and cycles of death
  spawns and summons.
- Idle buffs (simulation rules 34): a Buff ability with `idle` fires with
  no enemy alive, so a buff's end ability runs its cast triggers on an
  empty field. A trigger with `buffUp` reads its buff as an ability gate
  does, not on the buff's end tick.
- The Scourge and murloc roster: kinds 50-66, ten regular enemies, five
  lesser bosses and two end bosses (Ramstein the Gorger, Aku'mai), every
  one walking into contact, and 20 waves of three alternatives, four on
  wave 20. Lesser bosses open waves 5, 10 and 15, and each end boss
  comes in half the runs. Every class set runs on this roster.
- Portrait tokens, presentation only: the roster's enemies draw as
  their creature's round portrait on a ring in their role's colour, with
  a size floor by role and rank; lesser bosses wear the target frame's gold
  dragon and end bosses the winged one, and every roster enemy has a
  name, shown on the boss strip. A stunned token takes a paler tint than
  a square, so it stays apart from the gold.
- Announcements and bursts, presentation only: a band along the board's
  bottom edge names each wave of content with alternatives and each
  lesser or end boss as it spawns, end bosses first when lines overflow;
  a fuse enemy's death bursts in scarlet and a split shows a disc in the
  adds' colour, explosions first when bursts overflow. A restored or
  replayed run announces nothing of its past.
- Feel measures: `tools/feel.lua` prints where the tower side's damage
  lands and where enemies die, by distance from the tower, how many stay
  alive, the damage the tower takes by source and kind, and fuse deaths;
  with `verify` it checks that measuring leaves a run unchanged. A
  class's `feel` option opts a family into a gate over 8 seeds that
  holds it to melee or ranged limits; the seed count `gate` plays the
  feel gates' own seeds.
- Balance tools on a set's own roster: `tools/bossalone.lua` takes the
  end bosses of the set's last wave and its alternatives, and measures
  every family against each of them; the node margins default to the
  set's one end boss and refuse a set with several.
- Refresh and Banish (simulation rules 35, save format 15): two Keep nodes
  of 3 ranks, each rank giving one use per run. In a wave draft, Refresh
  deals a new full draft that leaves out the cards shown, and Banish takes
  an offered card out of the run's drafts for the rest of the run and
  deals a new draft. A run that spends neither plays as before. Runs saved
  in format 14 are not resumed.
- `tools/balance.lua` takes `spend` (1: the runs spend their Refresh and
  Banish uses) and `first` (the first seed index).
- Run threats (simulation rules 36): content may declare `threats`, and
  the seed draws one per run, before the starter draft, which names it
  on its second line; a wave group may list its count under each threat.
  The roster declares four (swarms, casters, zombies, brutes), and from
  wave 3 to 19, wave 10 aside, every alternative leans towards the drawn
  one: a share of its escort goes to that threat's enemies. Runs saved
  under rules 35 are not resumed. The balance gate's report adds G8, its
  cells by threat, reported and not gated, and the feel gates read two
  seeds of each threat.
- Refresh and Banish buttons beside Skip in a wave draft, with the uses
  left in the corner. Banish arms first: the next card clicked is banished
  and a new draft is dealt; Banish, Cancel or a right click stops it.
- A fallback menu when a Lua error stops the window from drawing its menu,
  a panel or the HUD: a title, a hint and buttons that need nothing of
  what failed (Resume, Close and Abandon run for a run in progress, which
  it pauses; Restart and Close for an ended run; Close with no run). Its
  Abandon run takes no click for half a second. The error still reaches
  the client's error handler, once per refresh, with its stack. When the
  fallback cannot draw either, the overlay hides and the title bar's
  button resumes and pauses the run. An error in the window's layout as
  it shows no longer stops its content and HUD from drawing, and a window
  that fails to build at login stays hidden and keeps the saved run.
- An error in a frame update (the board's events, its drawing or the
  HUD) reaches the client's error handler once per message and is kept
  for `/kk state`, and the run goes on: a spark or burst whose drawing
  raised is hidden, and the frames after it draw. An error in the game
  menu's hooks at login is handed on the same way and the saved run is
  still restored.
- The window is at least 200 units wide, the width at which the HUD's
  health bar and ultimate button stand side by side, and the bar is 72
  units wide at most, which leaves the status line the rest.
- The HUD shows the placeable's wait at the run's own haste right after
  a saved run comes back.
- Saved data whose schema is not a whole number from 1 up loads as the
  first schema.
- `/kk state` prints the window's state in at most nine chat lines, for
  a screenshot: the version, the run, the pauses, the screen, the sizes,
  the overlay and panels, the tower's hero (none, loading, shown, or
  failed and the step it failed at: item data, unit model, try-on
  refused, settle or framing), and the last error the window caught. It reads
  only, and a part it cannot read prints why on its own line.
- Headless UI tests that force each widget call the window's refresh
  makes, through every transition of the window, to raise one at a time;
  the mock client can run scripts as the client does, hands their errors
  to an error handler that fails the test unless it records them, and checks
  that no field the addon sets on a region takes a name it keeps state
  under.
- Keystone damage and mitigation (simulation rules 37, save format 16):
  an enemy's melee damage keeps the keystone level's fraction as one
  more point for that share of the bodies, so every level adds its 8%
  even to a hit of a few points; level 1 plays as before. A mitigation
  modifier (`M_MITIGATION`) removes its share of each hit on the tower
  after Armor, the fraction carried to the tower's next hit. Stoneskin
  gives 2% less damage taken per rank through it, in place of 3 Armor:
  10% at full ranks for every tower. Runs saved in format 15 are not
  resumed.
- Fortitude gives 2% tower health per rank, 10% at full ranks, in place
  of 4% and 20%.
- Mage: Combustion lasts 36 s in place of 12 s. Combustion+ (node 10)
  gives +100% Fire damage while Combustion lasts, in place of a longer
  Combustion. Cold Snap (node 14) also makes Blizzard's storm last 16 s
  in place of 8 s.
- Shaman: Stoneclaw Totem comes back every 120 s in place of 30 s
  (Elemental Reach readies it 40 s sooner), and Feral Spirit every 135 s
  in place of 45 s.
- Priest: Ultimate Penitence throws one Penance bolt a second at every
  enemy in place of three, and Crystalline Reflection answers with 20%
  in place of 40%.
- Paladin: Avenging Wrath lasts 13 s in place of 20 s and Crusade adds
  7 s in place of 5 s. The Art of War also removes 8% of each hit on the
  tower. Wrath of the Light also heals the tower 0.3% of its health on
  each Holy Shock hit.
- Warrior: Mocking Banner comes back every 100 s in place of 60 s, and
  Rallying Shout makes it stand 20 s. For Recklessness's 15 s, 25% of the
  damage the tower deals heals it.
- Druid: Tranquility keeps 1 treant of its own in place of 3, so the
  grove holds 6 treants at most, and Grove Guardians' taunt takes the 3
  nearest enemies within 16 in place of all of them.
- Warrior: Last Stand heals 8% of the tower's health once a run, in
  place of 30% once a wave.
- The balance driver's value pickers spend Refresh and Banish by their
  value table (`Balance.spendChoice`): a draft whose best offer is under
  the table's top third loses its lowest-valued card to a Banish, or is
  refreshed. The family pickers spend as before.
- Family pairs: content may declare `pairs`, and the seed draws one per
  run after the threat, from the same copy of its stream, so a seed's
  threat does not move. A wave's alternative may list the pair it
  belongs to, and a wave whose alternatives list pairs picks among the
  run's pair's.
- A wave group may name its enemy under each family pair (`enemies`, one
  kind a pair, all bosses or none), so one wave table serves every pair:
  the run spawns its pair's kind with the group's counts, timing and
  packs. Content may declare up to 32 pairs. Compile refuses a list of
  the wrong length, a list in content without pairs, a group naming both
  forms, an unknown kind, bosses mixed with other enemies, and a `pair`
  on a wave or a group.
- Balance tools and family pairs: the gate's report adds G9, its cells by
  pair, reported and not gated, on a set that draws two or more pairs;
  `pair=<p>` plays a set under one pair alone (`Balance.pairContent`, a
  copy of the set), so a pair reads on every seed of a window and two
  pairs compare seed for seed. The feel gates' seeds weigh the pairs as
  alike as eight seeds allow beside the threats, and the boss lists and
  `tools/bossalone.lua` measure the end bosses of every pair.
- The Defias Brotherhood, the roster's third family (simulation rules
  38): kinds 67-83. Its thieves and their leaders (Garrick Padfoot,
  Bazil Thredd, Klaven Mortwake, Edwin VanCleef) fill the light half,
  the Deadmines crew with its goblins and Westfall's harvest golems (the
  Foe Reaper 4000, Gilnid, Captain Greenskin) the heavy half. Each Defias
  kind holds the numbers of the murloc or Scourge kind of its slot, so
  every pair plays the same counts, health, damage and timings; its
  creature type, portrait and name are its own. `Content/Roster.lua`
  refuses at load a slot whose kinds differ in a number or whose adds
  leave their family.
- The gnolls and kobolds, the roster's fourth family: kinds 84-87, 94,
  95, 97 and 100, the light half only. The Kobold Miner, the Riverpaw
  Outrunner, Scout and Mystic, the lesser bosses Narg the Taskmaster,
  Gruff Swiftbite and Sergeant Brashclaw, and Hogger as the end boss.
  Each holds the numbers of the murloc kind of its slot; its creature
  type (Humanoid), portrait and name are its own.
- The ogres, the roster's fifth family: kinds 105-110, 113, 115 and
  116, the heavy half only. The Mo'grosh Ogre, Enforcer, Brute and
  Shaman, the Firegut Ogre and the Mosh'Ogg Lord, the lesser bosses
  Rhahk'Zor and Hamhock, and King Gordok as the end boss. Each holds the
  numbers of the Scourge kind of its slot; its creature type (Humanoid),
  portrait and name are its own.
- The demons of the Burning Legion, the roster's sixth family: kinds
  122-127, 130, 132 and 133, the heavy half only. The Legion Hound, the
  Lesser Felguard, the Searing Infernal, the Felguard, the Mannoroc
  Lasher and the Xavian Hellcaller, the lesser bosses Lord Azrethoc and
  Lord Banehollow, and Lord Kazzak as the end boss. Each holds the
  numbers of the Scourge kind of its slot; its portrait and name are its
  own, and every one is a Demon, the hound swarm included, so the
  Paladin's Holy Wrath and Exorcism read their Unholy mark.
- The roster draws one of eleven family pairs from the seed, with even
  odds: the murlocs and the Scourge, the Defias and the Scourge, the
  murlocs and the Defias, the gnolls and kobolds and the Scourge, the
  gnolls and kobolds and the Defias, the murlocs and the ogres, the
  Defias and the ogres, the gnolls and kobolds and the ogres, the murlocs
  and the demons, the Defias and the demons, or the gnolls and kobolds
  and the demons. Its waves are written in seventeen slots, and each
  group names its slot's kind under each pair.
- The starter draft's title names the run's two families on content
  that draws pairs ("Defias and the Scourge", "Gnolls and the Scourge",
  "Murlocs and ogres", "Murlocs and the Legion"), and the Sappers
  threat's line names the run's sapper: "Zombies: stop them before they
  burst", "Sappers: stop them before they burst" in a run whose heavy
  half is the Defias, "Fireguts: stop them before they blow" in a run
  whose heavy half is the ogres, or "Infernals: stop them before they
  hit" in a run whose heavy half is the demons.
- The brag, on WoW Forever: a new personal best (a win at a keystone
  above the class's best) posts one line in guild, party or say chat, on
  from install and muted by a checkbox in the game's settings under
  AddOns; muted, the addon sends no chat line at all, and the settings'
  Defaults button can only mute. `/kk settings`, `/kk mute` and
  `/kk unmute`. A second load event for the addon keeps the session's
  data, so another addon clearing the saved variable cannot unmute the
  brag; `/kk unmute` without a settings panel prints one line, not two
  that contradict.
- The version notice, on WoW Forever: a few seconds after login, in a
  guild, the addon sends its version to the guild's copies of the addon
  in one addon message that no chat window shows. A newer version heard
  prints "Keystone Keep 0.2.0 is available; this is 0.1.0." once per
  session in the player's own chat window, and is kept three days so the
  next login tells it again. An older version heard gets one reply after
  a random 1 to 5 seconds, dropped when somebody answers first, and none
  within 10 seconds of an answer; one send per 10 seconds at most, and
  one message per newer copy at most after a login while messages arrive
  within 2.5 seconds. On from install; a checkbox in the addon's settings
  turns it off, independently of the brag's mute, and off it sends,
  answers and prints nothing.
- Keystone affixes (simulation rules 39), the first: Fortified from +6,
  which gives regular enemies, adds included, 4% more health and damage.
  It takes the place of level 6's 2.5% step; levels 7 to 9 keep their 2.5%
  step until their own affixes are built, and +1 to +5 play as before. The
  setup panel names a level's affixes ("Affixes begin at +6" at +5), the
  starter draft names the run's, the window's title bar shows the run's as
  icons where the window is wide enough to keep the whole title, and
  hovering the title lists them with their rules; a win that opens a level
  names what it adds, and `/kk state` lists their ids. A run in progress
  from an earlier version is dropped. Content may now declare affix rows
  and a step per keystone level; `tools/gate.lua` takes
  `affixes=<file>|none` to play a set with other rows.
- Mortal Wound from +7 (simulation rules 40, snapshot format 17): each
  melee hit the tower takes that is not dodged adds a stack, up to ten,
  each cutting the tower's healing by 9% for five seconds after the last
  hit. The tower's health bar shows the affix's icon with the number of
  stacks it bears, and the setup panel and the tooltip name the affix. A
  run in progress from an earlier version is dropped.
- Battle Shout (Bolstering) from +7 (simulation rules 41, snapshot format
  18): when a regular enemy dies of a hit, each regular enemy within 20
  units gains a stack, 3% more health and melee damage, up to 5. A body
  at three stacks is tinted green on the board. Enemies killed in the same
  tick, a fuse's own explosion, elites and bosses neither give nor take.
  A run in progress from an earlier version is dropped.
- Tyrannical from +8 (simulation rules 42): elites and bosses have 10% more
  health, melee damage and cast power. Levels 7 and 8 no longer take the
  hidden 2.5% step, their affixes being their pressure. `tools/bossalone.lua`
  takes `keystone=N` to measure at another level with its affixes.
- Wild Rage (Raging) from +9 (simulation rules 43): a regular or elite enemy
  at or under the low mark (20% health) hits and bolts 40% harder; end
  bosses are spared. Such an enemy is tinted red on the board, under the
  hit flash, a cast and a control state and over Battle Shout's green.
  Level 9 no longer takes the hidden 2.5% step.
- An options panel, on WoW Forever: a gear left of the title bar's Pause
  button opens it over the window and pauses the run; Back shows what it
  covered, so a run goes on only on Resume. It holds the brag's mute, its chat channel and the
  version notice's switch, the same settings the game's panel under
  AddOns shows, and either place shows a change made in the other. While
  saved data did not load, the mute stays checked and the notice off, and
  the panel says why. The window's title now stops short of the title bar's
  buttons.
- The tower's counters say what they are: each row of pips starts with the
  icon of the card (or the ability) that fills its counter and lights its pips in the
  counter's own colour (Maelstrom Weapon violet, Lightning Shield blue),
  Rage stays a red bar, and the state badge has a black edge and a thin
  gold line. Hovering the tower shows a tooltip: its state's name, then
  each shown counter's name, value over cap and what it does. Lightning
  Shield's orbs and Shadowguard's charges, which start full, show only once
  their card is owned; before, the Shaman and the Priest showed them from
  the first tick without it.
- The run's family pair as a title on the board, presentation only: a run
  that draws a family pair names it along the board's top edge
  ("Defias and the Scourge") through every wave, in gold letters with a
  dark outline, under the enemies that walk across it. It hides while a
  draft, the pause menu or the end screen covers the board, shrinks with
  the board below the default window, and steps under an end boss's
  health strip while that shows. Before, the pair was named only as the
  starter draft's title.
- A Leaderboard, opened from the setup panel: the player's own best win
  with each class and the last five runs, under the rules version
  (the simulation version). Each new best win is kept with its seed and
  inputs and played again in the background while the panel is open and
  out of combat, a few ticks a frame, then marked Verified or Replay
  differs. A kept best that is not a win, which only a save edited by
  hand holds, shows Replay differs without playing. A best won under
  earlier rules shows Older rules, and a best won before this version,
  which kept no run, shows Unverified, until a win at that keystone
  replaces it. The exchange of records with friends stays off until a
  test between two clients passes in game.
- A Codex, opened from its tile on the home: one entry for every card,
  enemy, boss and affix, each unseen, then seen, then picked, killed or
  beaten. A card is seen when a draft offers it and picked once a run owns
  it; an enemy or boss is seen when it appears and killed when it dies,
  except by its own explosion; an affix is seen when a run is played at a
  keystone it is active at and beaten when such a run is won. Four tabs
  (Cards by class and the neutral ones, Enemies and Bosses by family, and
  Affixes) show an unseen entry as a question mark with no name, a seen one
  in grey and a completed one in colour with a gold border, with a tooltip
  for each. The tile counts the entries completed over the total. Kept for
  the account in the saved data; only the run played in the window counts.
- Achievements, opened from their tile on the home: forty-one goals a
  profile reaches once for good, on four tabs. Each class has an Adept, a
  win at keystone +5 with it, a Champion of six steps, wins at +10 to +15,
  and a Survivor, Endless wave 30 with it; each armour type a Veteran, a
  win at +7 with a class of that type; the codex eight (100 and 220
  entries completed, every entry, every card of one class, every neutral
  card, every enemy, every boss, every affix beaten); Endless two, with
  any class (the enrage at wave 50, and wave 30 at keystone +10 or
  higher). Each row shows its goal, its progress and, on Forever, what it
  unlocks: the Adepts, Survivors and Veterans the tower skins, each
  Champion step a tier 1 piece of its class, the only way either unlocks
  now. A run names
  each step it earns in the chat and on its end screen. Kept for the
  account in the saved data; at the first login a profile earns, without a
  word, what its bests and codex already reach, so it keeps every outfit
  and tier 1 piece it had. Each class's second dungeon set (Battlegear of
  Heroism, Soulforge Armor and the rest, in Forever's own copy) is a tower
  skin of its own, which the class's Survivor unlocks.
- Taking off on a flight path opens the window, once a flight: a run in
  progress waits paused on its pause menu, and with no run the setup screen
  shows. A take-off in combat opens it when combat ends; a fear or a
  refused flight opens nothing.
- A minimap button: a round button with the addon's icon on the minimap's
  edge, at its lower left at first. A click opens or closes the window as
  `/kk` does, in combat too; its tooltip says so. A drag slides it along
  the minimap's edge, and the angle it stops at is kept in the saved
  settings, so it stands there again after a reload. A client without a
  minimap gets no button and keeps `/kk`.
- Endless: a win's end screen offers Endless after the next level (or
  after Restart), with its rules on the button's tooltip. The run goes on
  with the same build. Its waves replay the last ten official waves in
  turn, each drawn again from that wave's alternatives, so a lesser boss
  opens waves 25, 35 and 45 and an end boss waves 30 and 40; each is 6%
  stronger than the one before, compounding from wave 20's scale, and the
  enrage at wave 50 ends the run. A draft follows each wave, the ultimate
  starts charged again and the Refresh and Banish uses left carry over.
  The title names the Endless wave, and the end screen the wave the run
  fell on and a new best Endless. Endless claims no milestone and changes
  no official run: the simulation and save format versions stay as they
  were, and a run saved in Endless resumes there. The Leaderboard keeps
  each class's best Endless run, ranked by keystone level then wave,
  plays it again after the class's best win and shows it in an Endless
  column ("+3 w31") in its state's colour, with a line of its own on the
  row's tooltip; rows of the same best keystone rank by it, and the
  recent runs mark an Endless run. A replay now also checks the wave its
  record claims. Endless's waves count for the achievements as the run
  reaches them: the furthest wave each class reached at each keystone is
  kept for the account.

### Changed

- The main menu is a home of tiles. The setup screen keeps its top (class,
  keystone level, affixes, best win, ultimate, Start run, and Back beside
  Start run while a run is in progress) and shows a grid of tiles under it,
  three to a row, one for each section: Talents, Achievements, Codex, Leaderboard, and Options on Forever.
  A click opens the section's screen, with a title and a Back to the home.
  The two free-points lines left the home: they are the Talents tile's
  status line and tooltip. Sections register through `ns.Menu.register`
  (`UI/Menu.lua`), which later screens use to add their own tile. The gear
  beside Pause still opens Options. Nothing is saved for it.
- Warrior: Rallying Shout makes Mocking Banner stand 17.5 s, down from
  20 s. With 20 s the Protection build won about a third of its runs at
  keystone 5 (33.1% and 35.6% on two windows of 480 seeds), where the
  ladder aims at one in five; at 17.5 s it wins 24.2% on both, and
  24.4% on a third window read once.
- The starter draft names the run's threat on a line of its own under
  the title, in outlined orange letters ("Threat: Brutes"), and the
  answer it asks of the tower on the line below ("Armor cuts, single
  targets"), where one small white line read "Brutes: armor cuts, single
  targets". The three starters sit lower to make room. Through every
  wave the threat's name stays under the run's title at the top of the
  board ("Threat: Brutes"), in the same orange letters, and hides with
  the title.
- The tower's model, the hero or a creature, draws 1.5 times larger: its
  scene is 42 arena units on a side, up from 28. It stands where it
  stood, its feet near the tower's bottom edge, and grows upward; the
  ability rows stay above it.
- The tower's hero draws whole: its boots no longer end at the scene's
  bottom edge, nor its bow at a side. The client draws a body larger than
  the box the camera frames, so the hero's camera stands 5.5 times as far
  on a scene 5.5 times as wide (231 arena units), which keeps the body
  at the same size and reaches past the board's edges, so no edge of the
  scene cuts a cast visual. Its soles stand where they stood
  before, about 14 arena units under the tower's centre, where the scene's
  bottom edge used to cut them at 10. The ability rows stay where they were,
  drawn over the scene.
- A class's content compiles in less than half the time, to the same
  content hash: the hash reads each integer without a helper call, and a
  wave group finds its enemy by kind in a table. Opening the window takes
  about 30 ms and starting a run about 44 ms of headless Lua, down from
  66 ms and 81 ms.
- Seal of Command's Judgement deals 450% of U, down from 500%, so the
  Paladin's forced Seal of Command wins 45.5% of its runs on the balance
  gate's independent tables, under the 50% bound.
- A class's content compiles when the class is first chosen, shown or
  played, not all nine at the first window open, and a run's random
  streams jump from its first stream: opening the window takes about
  11 ms and starting a run about 22 ms of headless Lua, down from 117 ms
  and 61 ms.
- The Warrior runs on the Scourge and murloc roster as a melee tower of
  1955 health and Armor 70. Heroic Strike reaches 20 and takes the
  strongest enemy still walking in before the nearest; it has no thrown
  fallback: with no enemy in reach the tower waits. Beyond 28 it strikes
  only a caster mid-cast, an elite or a boss (Heroic Throw, Taunt,
  Spearing Strike, Charge and the leaps), Intercept and Piercing Howl's
  slow aside, and a strike a leap's hit fires (Sudden Death, the
  Weaponmaster Sword), which lands on the leap's target. Each family's
  starter brings its stance (Rend Battle Stance, Whirlwind Berserker
  Stance, Revenge Defensive Stance) and its ring clear (Rend's Sweeping
  Strikes, Whirlwind, Revenge's Thunder Clap); the starters exclude one
  another, and the stance cards and their slot are removed. Raging Blows
  needs Whirlwind, and Gore Drinker needs Bloodthirst. Mortal Strike
  deals 500%, Overpower 350%, Whirlwind 140%, Revenge 192% and Thunder
  Clap 80%, and each Bloodthirst heals the tower 0.2% of its health.
- Taunt pulls nothing: it stops the cast of the nearest caster mid-cast
  within 60, every 8 s, and deals no damage. The Warrior's ultimate
  Challenging Shout no longer pulls the field: as it starts, it stops
  every cast on the field but the bosses' and silences those enemies for
  10 s, and it keeps its counter-strikes. A stopped cast's caster waits
  its whole cast cooldown again (4 to 12 s on the roster).
- The Druid runs on the same roster with 1225 health and three starters:
  Moonkin Form (Starfire at 200%, and Typhoon to clear the ring), Feral
  (Claw and combo points in Cat Form, a Bear Form that comes on by
  itself once 4 enemies stand within 16 and Swipes, and 30% more tower
  health) and Tree of Life (a treant every 8 s, and 105% more tower
  health). A form casts nothing: Wrath never fires in Cat or Bear Form,
  and only a node ultimate the player calls does. The Feral starter is
  named Feral.
- A Druid's shift drops what the form built, as in 1.x: Bear Form starts
  with no combo point and holds none (a builder that fires in it gains
  none), and Cat Form comes back with no Swipe toward Maul, on an empty
  field too, then gets Furor's 2 points; the tick Bear Form ends is Cat
  Form's, so every builder that fires on it keeps its point; bleeds
  stay. Ferocious Bite and Rip spend from three points: Bite 150% a
  point, Rip 30% a second a point.
- In a Feral run the Druid's kit card reads as Claw, its icon, face and
  note, in the draft and its tooltips; Balance and Restoration keep
  Wrath.
- Every face and note of a Druid or Warrior card fits one draft line, 36
  characters at most; what a face has no room for moves to the card's
  note. A draft or Keep line too long for its box ends in an ellipsis,
  and the tooltip shows it in full.
- The board draws enemies under the tower's model. A token that stands
  inside the tower's disc draws at its edge, and its hits, shots, death,
  explosion and split with it. A token under an elite frame shows no
  ring.
- The tower's badge leaves out a form the model already shows, and the
  model plays no animation for a buff the tower fires. A run restored
  paused at login loads its tower's model while it waits.
- The ability rows above the tower name a starter's own spells apart
  from its card: Claw, Ferocious Bite, Swipe, Starfire, Eclipse Starfire
  and Typhoon for the Druid, with Cat Form for the shift back and the
  form's hold; Sweeping Strikes and Thunder Clap for the Warrior. A
  talent's proc keeps its card's name.
- Rage shows as a red bar under the tower. A crit's spark is rose red
  and larger than a hit's.
- A melee ability sends no bolt from the tower to its target; its hit
  shows on the target. Ranged abilities, chain arcs and enemies' bolts
  keep theirs.
- Slip'kik's Savvy takes a marksman's icon (132177) in place of a
  healing spell's.
- The pre-commit hook runs the suite at the lowest CPU priority. A commit
  that stages only class files and core test files runs those classes'
  tests and the core tests; `KK_HOOK_FULL=1` runs every test.
- Compile refuses a boss group that spawns no boss in some run, under
  any threat.
- The inputs one tick logs are capped at 32, the queue's size, the 32nd
  only a Skip, so a draft's log always replays.
- The class tree and The Keep share one Talents screen, each with its own
  points and Respec; the setup panel has one Talents button.
- The window shows its new menu or panel before it hides the old one, so
  that a shown overlay always holds one of them. The Talents screen lays
  its icons out again after a layout that stopped part way.
- The Feral starter brings Maul, 300% every third Swipe of one Bear
  Form, named on its note; the Maul card leaves the draft. Rip takes the
  healthiest enemy in reach without its bleed, an elite or a boss first,
  and Ferocious Bite takes the points once every enemy in reach bleeds
  from it. Wrath's card has no note.
- The counters' pips and bars stand inside the tower's square, stacked
  up from its bottom edge, and the badge takes its top left quarter:
  no enemy token draws there.
- Each pack of the roster spawns as one row, every body on a ray of its
  own at least 3 rays from its neighbours, so that no two tokens of a
  pack cover each other as they walk in. Ras Frostwhisper has 2750
  health and leads every alternative of wave 10.
- On the roster a Skip heals nothing, and its button reads Skip. Under
  rules that heal on a Skip the button reads the heal in whole percent,
  1% at least.
- The Paladin runs on the roster as a plate tower of Holy melee with
  1700 health and Armor 60. Holy Strike swings at the nearest enemy
  within 24 and has no fallback; Consecration is in the kit as every
  family's ring clear (25% to every enemy within 28 each second); one
  Seal adds its effect to every swing, and Judgement throws it at a
  caster mid-cast, else an elite or a boss, else the enemy with the most
  health within 60. Beyond 28 the rest of the tower acts only on a
  caster mid-cast, an elite, a boss or an enemy a stun holds: Holy
  Shock (450% every 5 s) takes an enemy under Light's Vigil, then a
  caster mid-cast, then an enemy at the ring;
  Exorcism (600% every 10 s) a caster mid-cast, an elite or a boss,
  then an enemy at the ring; with none they wait. Seal of Fury adds 20%
  Holy and a shield point on 7.5% of swings, each Sacred Duty on 20%
  more, and its judgement deals 150%.
- The Rogue runs on the roster as a leather tower of 2444 health and
  Armor 30 that fights at its wall. Sinister Strike reaches 18 and has
  no fallback; Fan of Knives (45% to the 16 nearest within 20 every
  2 s) is in the kit as every family's ring clear; Shuriken Toss hits 5
  enemies within 21. With the most range a run can own (+30%), every
  strike still lands within 28. Beyond it only Kick, Between the Eyes
  and Sap reach out, at a caster mid-cast, an elite or a boss; Venom,
  cast by hand, poisons the whole field.
- The Shaman runs on the roster as a mail tower of 1556 health and
  Armor 50, with Fire Nova (72% to every enemy within 20 every 9 s) in
  the kit as every family's ring clear; Lightning Bolt deals 90%, Earth
  Shock 108% and Call of the Elements' burst 135%, Chain Lightning 135%
  to its first target and the Searing Totem's bolt 137%. Windfury
  Weapon makes Enhancement a melee tower: its swing (144% at the nearest
  within 20 every 2.5 s, half of it on the 5 enemies nearest its
  target) takes Lightning Bolt's place for the run, and the card gives
  35% more tower health. Windfury Weapon and eight ranged cards (Chain
  Lightning, Flame Shock, Lava Burst, Frost Shock, Elemental Alacrity,
  Searing Totem, Capacitor Totem, Totemic Mastery) keep each other out
  of a run's drafts. The Maelstrom bolts strike only a caster mid-cast,
  an elite or a boss, and Strength of Earth Totem and Flametongue Totem
  are offered only to a tower with a melee attack. Stormstrike Reset,
  which answers Windfury's extra swings, is offered only to a run that
  owns Windfury Weapon and Stormstrike.
- The roster is harder. Its waves scale enemy health and damage by 1.6
  on waves 1-14 and by 1.63 to 1.81 from wave 15, so a tower that holds
  only its starter is pressed from the first wave. Its casts carry more
  power before that scale: a hunter's bolt 5, a banshee's 10, an
  oracle's heal 36, the bolts of Old Murk-Eye, Lady Sarevess and
  Aku'mai 36 and Ras Frostwhisper's 58. A tower that drafts cards by
  what they are worth wins about two runs in five at keystone 1 with
  nothing bought; one that drafts at random wins one in ten or fewer,
  and one that always Skips never wins.
- Each roster class's tower health, with some powers of its starters,
  sets how hard the class is; each class's entry in this section gives
  its numbers. Armor, not health, follows the armour type.
- `tools/gate.sh <class> <outdir>` runs a class's balance gate at
  keystone 1: random, always-Skip, scripted and card-value drafts on
  windows of seeds, read as seven rows that pass or fail, among them no
  starter winning more than half its runs. A class may state its own
  rule for a row, and the report names it. A gate can borrow another
  gate's card-value tables (`tables=<outdir>`) to read a small change in
  about a third of the runs, and run under LuaJIT (`KK_GATE_LUA`). Its
  runs can drop the placeable at the nearest enemy (`place=1`) and fire
  the ultimate at an elite from a given wave (`ultfrom=<wave>`); without
  these they never drop it and fire the ultimate on wave 20 only.
- The Hunter runs on the roster as a mail tower of 2700 health and
  Armor 40. Auto Shot reaches 70 and waits with no enemy in reach;
  Multi-Shot (135% to the 3 nearest within 70 every 6 s, on a cooldown
  of its own) is in the kit as every family's ring clear. Explosive Trap
  is thrown under the nearest enemy that stands, for 150% Fire and a
  burn of 13.5% a second; Summon Hawk's dive deals 189% and Aimed Shot
  840%. A drafted beast hunts the casters first; Freezing Trap and
  Intimidation take a caster first, else the toughest enemy and the
  beast's foe. Entrapment is offered with a fire trap, Lacerating
  Strikes with Raptor Strike or Mongoose Bite.
- The Priest runs on the roster as a cloth tower of 990 health and Armor
  20, with Holy Nova (50% Holy within 20 every 4 s, each healing the
  tower 0.5%) in the kit as every family's ring clear; Holy Fire is
  Holy's starter. Chastise belongs to no family: the draft offers it at
  its rarity's weight whichever family the run owns. Penance deals 3
  bolts of 75%. Shadow Word: Pain and Devouring Plague go on the
  healthiest enemy in reach without them. Holy Reach is +10% range for
  Smite and Holy Fire and +10% Holy Nova radius per pick, two picks.
  Power in Light is offered with Shadow Word: Pain or Holy Fire,
  Blackout with Mind Flay, Shadow Weaving and Vampiric Embrace with a
  card that deals Shadow damage.
- The Mage runs on the roster as a cloth tower of 887 health and Armor
  20, with Arcane Explosion (140% Arcane to every enemy within 24 every
  3 s) in the kit as every family's ring clear; it builds no Arcane
  Charge. Arcane Missiles deals 40% a missile. Frost Armor is worn from
  the start in the Armor slot, slows melee attackers and adds no Armor;
  Mage Armor replaces it. Seven talents are offered only once the run
  owns what makes them act: Shatter, Fingers of Frost, Missile Barrage,
  Heating Up, Critical Mass, Fire Power and Winter's Chill.
- The Warlock runs on the roster as a cloth tower of 1680 health and
  Armor 20, with three spell slots beside the Demon, Curse and Bane
  slots. Rain of Fire falls around the tower from the kit, every
  family's ring clear: up to two pulses of 55% Fire within 20, every
  7 s. Corruption (160% over 12 s) and Immolate go first on the farthest
  enemy without them; the Succubus meets the enemies still walking in.
  Pyroclasm is offered from the start: each enemy a Rain pulse hits has
  a 25% chance to be stunned. Hand of Gul'dan's Wild Imps stay 6 s and
  cast a 15% Firebolt. Death Coil comes every 20 s.
- On the roster a keystone level adds 8% enemy health, damage and cast
  power up to level 5 and 2.5% a level above it, compounding, where the
  shared rules keep 10% at every level. Content sets the step above a
  level with `keystoneHighFrom` and `keystoneHighBp`; without them every
  level adds `keystoneBp`.
- The nine classes play the roster, the only one the addon ships. The
  earlier roster of ranged archers and casters (kinds 40-49) and its
  fixed waves are gone from the content, and with them three engine
  rules only it used: the `pull` control, the melee mark and the compile
  check that no enemy outranges the tower's base attack.
- The HUD's line for a ready placeable reads "<placeable> ready". It fits
  the default window of a 1080-unit screen for every class, at the text
  width measured on the client (up to 6.4 units a character).
  Mocking Banner's node says to click the board, as the eight other
  placeables' nodes do.
- The affixes are sized against the ladder's targets for levels 6 to 9
  (simulation rules 44): Fortified gives 3% (was 4%), a Battle Shout
  stack 2% (was 3%) and Tyrannical 6% (was 10%); Mortal Wound keeps 9% a
  stack and Wild Rage 40%. The Warlock's Malevolence node also gives the
  tower 40% more health, so that its main build is not stopped at +7,
  where Mortal Wound cuts the healing it lives on. A run in progress from
  an earlier version is dropped.
- The texts of cards, talents, affixes and achievements say what each
  ability does. Wrong numbers and effects are corrected: the Shaman's
  ultimate Chain Lightning deals 600% at Chain Lightning's rank, not 600%
  of the spell; Shadow Dance's strikes deal 400%, not an Ambush's 500%;
  Frostfire Bolt chills and leaves no burn. Limits a text left out are
  on it: what an effect works on, how often it acts, what it costs, its
  stack cap and the quarter a boss takes of an ultimate. The Mage's
  talents Cold Snap and Blizzard+ name the Blizzard ultimate, the
  Achievements tooltip names Endless, and "Armor" has one spelling. No
  rule changed.
