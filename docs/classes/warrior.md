# Warrior

The Warrior's class content (`Content/Warrior.lua`, strings in
`Locales/enUS_Warrior.lua`, tests in `tests/classes/warrior.lua`): its
kit, its three families, its tree, and where the content departs from the
design or approximates it.

## Kit

- Unit 72: one rank-1 Heroic Strike. Tower 1000 health, Armor 40, five
  spell slots. Ids from block 1.
- Heroic Strike, the base attack, is the kit card 78: a 100% melee swing
  every 1.2 s at range 16, and when no enemy is in reach an 80% Throw at
  range 60 that takes casters first. Its Rank cards raise both, and the
  Bladestorm pulse and the off-hand swings rank with it.
- Intercept is the interrupt: a 50% leap at the caster whose cast ends
  first, 3 s stun, every 15 s. Improved Intercept brings it to 10 s and
  adds a leap of its own at an enemy standing at range (50%, 3 s stun,
  every 10 s), so the leap never spends Intercept's cooldown.
- Mocking Banner is the placeable, opened by the root node 16: a banner
  that taunts the enemies within 30 for 10 s.
- Rage is the class counter (cap 100): 4 per Heroic Strike hit, 2 per
  Throw hit, 10 per Intercept, 15 per Charge, 10 per Improved Intercept
  leap, 2 per off-hand hit, 1 per melee hit the tower takes. Ranged hits
  give none.
- The stance slot is the Earth slot. Battle Stance (kit card 2457, +5%
  crit) holds it from the start and has no Rank cards. It is the only
  stance for now: Berserker Stance and Defensive Stance differ from it
  only in the damage the tower takes, which the engine cannot change yet.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Arms | Rend | Bladestorm, 100% of Heroic Strike to every enemy within 60 each second for 6 s (1) |
| Fury | Whirlwind | Recklessness, every hit a critical strike for 15 s (6) |
| Protection | Revenge | Challenging Shout, a 180% Revenge counter-strike on every melee hit for 10 s (11) |

- Arms: Rend, Mortal Strike, Overpower (needs Rend; opened by hits on
  Rended enemies, +25% crit chance), Execute, Spearing Strike, Charge;
  talents Bloodthrill, Impale.
- Fury: Whirlwind, Bloodthirst, Death Wish, Heroic Throw, Piercing Howl;
  talents Dual Wield, Enrage, Flurry, Cruelty, Improved Intercept.
- Protection: Revenge, Shield Slam, Thunder Clap, Concussion Blow;
  talents Improved Revenge, Bastion, Improved Thunder Clap.
- Bosses take a quarter of each ultimate's area and counter-strikes, and
  Recklessness gives them +25% crit chance instead of certain crits (the
  shared ultimate rule).

## Tree

- Arms: nodes 1-5; Fury: 6-10; Protection: 11-15; the root 16 after any
  ultimate. Costs 1, 2, 2, 3, 3 down each branch.
- An ultimate's node owns the ultimate's parts: node 1 the Bladestorm
  pulse, node 11 the Challenging Shout counter-strike and the trigger that
  fires it. A run without the node has neither.
- Nodes 2 (Weaponmaster), 3 (Sudden Death), 4 (Victory Rush), 7 (Raging
  Blow) and 13 (Vanguard Charge) open cards for the draft.
- Nodes 5, 10 and 15 raise their ultimate: Bladestorm 8 s and Rending,
  Recklessness 20 s, Challenging Shout 15 s with counter-strikes at 150%.
- Nodes 8 (Gore Drinker), 9 (Berserker Rage), 12 (Shield Bash) and 14
  (Last Stand) open nothing yet: their cards wait for the features listed
  below.

## Departures from the design

- Each branch has five nodes after its ultimate's: Anger Management is an
  Arms talent (still pending), Piercing Howl a Fury spell.
- Rage is gained but nothing spends it yet: every spender fires on its
  cooldown alone, and Rage does not drain at a wave's end. Charge fires on
  its cooldown, not only while Rage is below 20, and Execute deals its
  fixed 350% with no bonus per extra Rage point.
- There is no global cooldown between abilities: each fires on its own
  cooldown, where the design has one ability per second, proc windows
  first, then slot order.
- Overpower strikes at once, on the Rended enemy whose hit opened it,
  instead of opening a 5 s window in which it is the next ability.
- Sudden Death's Execute strikes at once, on the enemy the melee hit
  struck, instead of letting the next Execute hit any target. It works
  without the Execute card.
- The card powers are raised above the design's. In the design: Rend
  105%, Whirlwind 100%, Revenge 120%, Shield Slam 200%, Thunder Clap 60%,
  Mortal Strike and Execute 250%, Overpower 150%, Spearing Strike 100%,
  Throw 40%. Here: 140%, 150%, 180%, 300%, 90%, 350%, 200%, 150% and
  80%. Throw takes casters
  first, as do Heroic Throw and Spearing Strike; Charge takes an enemy
  mid-cast first, then one standing at range. With no Rage costs, no
  sustain and no pull, the class otherwise loses the ranged and boss
  waves the shared roster sends.
- One effect of the 80% Throw: most enemies die to it before they reach
  the ring. Over runs of up to 20 waves the Throw fires 150-390 times
  against Heroic Strike's 50-130, Whirlwind 5-14 times and Revenge 3-14 times, so
  the Fury and Protection ring play shows little. The Throw returns toward
  40% once costs, pull and sustain exist.
- The Fury cards come first in card order, so the starter draft offers
  Whirlwind, Rend, then Revenge. The greedy picker takes the first
  starter, and the skip gate's greedy win rests on Fury's strength:
  at keystone 1 over 20 seeds Fury wins 90%, Arms and Protection 5%
  each. Raising Arms and Protection is part of the class's balance pass;
  once each wins a greedy run on its own, the starters follow the tree's
  branch order.
- Rend deals 140% over 21 s, seven ticks of 20%.
- Revenge answers 15% of the melee hits the tower takes (at most one per
  2 s) instead of a block, and keeps the Protection family. With Improved
  Revenge it is a retaliation card, left out of the boss-alone build.
- Shield Slam's half of the base Armor is a constant 20 (28% of the
  unit), folded into its power so it ranks with the rest.
- The Bladestorm pulse is not a melee hit: the cards that answer melee
  hits (Sudden Death, Overpower, Flurry, Weaponmaster Sword) do not hear
  it, so the ultimate's hits stay within the boss's quarter share.
- Recklessness does not raise the damage the tower takes.
- Challenging Shout is a buff with counter-strikes: it neither pulls nor
  silences.
- Weaponmaster's axe and sword are separate cards, one per run; the mace
  waits for armor penetration.
- Vanguard Charge is a Protection copy of Charge with its own id (the
  same icon); each excludes the other.
- Gore Drinker comes from Bloodthirst and Death Wish only, Last Stand is a
  30% heal with a Thunder Clap, and Shield Bash locks out from its first
  pick (all three still pending).
- Victory Rush strikes the nearest enemy a tick after the kill, at most
  once per second, and does not heal.
- Mortal Strike and Shield Slam aim at the healthiest enemy in reach;
  Concussion Blow at elites first.

## Pending

Each card or node that waits for an engine feature, and what the built
cards leave out until then, is listed in `tests/classes/warrior.lua`
(`pending`): Rage costs, Rage lost at a wave's end, Execute's bonus per
Rage point and Charge's Rage gate; the global cooldown and proc windows;
cleave (Sweeping Strikes, Cleave); heals (Gore Drinker, Victory Rush,
Last Stand); a cooldown cut (Raging Blow); a damage pool (Deep Wounds);
armor penetration and reduction (Weaponmaster Mace, Sunder Armor); mark
modifiers (Mortal Strike); block and damage taken (Berserker Stance,
Defensive Stance, Shield Block, Shield Specialization); pull and silence
(Taunt, Shield Bash, Challenging Shout); attack slow (Thunder Clap, Last
Stand); ward Armor (Mocking Banner).
