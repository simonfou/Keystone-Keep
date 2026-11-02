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
  first, 3 s stun, every 15 s.
- Mocking Banner is the placeable, opened by the root node 16: a banner
  that taunts the enemies within 30 for 10 s.
- Rage is the class counter (cap 100): 4 per Heroic Strike hit, 2 per
  Throw hit, 10 per Intercept, 15 per Charge, 10 per Improved Intercept
  leap, 2 per off-hand hit, 1 per melee hit the tower takes. Ranged hits
  give none.
- The stance slot is the Earth slot. Battle Stance (kit card 2457, +5%
  crit) holds it from the start; Berserker Stance (2458) replaces it. A
  stance has no Rank cards, and Battle Stance never comes back once
  replaced.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Arms | Rend | Bladestorm, 100% of Heroic Strike to every enemy within 60 each second for 6 s (1) |
| Fury | Whirlwind | Recklessness, every hit a critical strike for 15 s (6) |
| Protection | Revenge | Challenging Shout, a 180% Revenge counter-strike on every melee hit for 10 s (11) |

- Arms: Rend, Mortal Strike, Overpower (opened by hits on Rended enemies),
  Execute, Spearing Strike, Charge; talents Bloodthrill, Impale.
- Fury: Whirlwind, Berserker Stance, Bloodthirst, Death Wish, Heroic
  Throw, Piercing Howl; talents Dual Wield, Enrage, Flurry, Cruelty,
  Improved Intercept.
- Protection: Revenge, Shield Slam, Thunder Clap, Concussion Blow;
  talents Improved Revenge, Bastion, Improved Thunder Clap.
- Bosses take a quarter of each ultimate's area and counter-strikes, and
  Recklessness gives them +25% crit chance instead of certain crits (the
  shared ultimate rule).

## Tree

- Arms: nodes 1-5; Fury: 6-10; Protection: 11-15; the root 16 after any
  ultimate. Costs 1, 2, 2, 3, 3 down each branch.
- Nodes 2 (Weaponmaster), 3 (Sudden Death), 4 (Victory Rush), 7 (Raging
  Blow), 12 (Shield Bash) and 13 (Vanguard Charge) open cards for the
  draft.
- Nodes 5, 10 and 15 raise their ultimate: Bladestorm 8 s and Rending,
  Recklessness 20 s, Challenging Shout 15 s with counter-strikes at 150%.
- Nodes 8 (Gore Drinker), 9 (Berserker Rage) and 14 (Last Stand) open
  nothing yet: their cards wait for the features listed below.

## Departures from the design

- Each branch has five nodes after its ultimate's: Anger Management is an
  Arms talent (still pending), Piercing Howl a Fury spell.
- Rage is gained but nothing spends it yet: every spender fires on its
  cooldown alone, and Rage does not drain at a wave's end.
- The card powers sit about 1.4 times above the design's sketches, Throw
  at 80% with casters first, Heroic Throw and Spearing Strike casters
  first, Charge on a casting enemy first, then on one standing at range:
  with no Rage costs, no sustain and no pull, the class otherwise loses
  the ranged and boss waves the shared roster sends.
- The Fury cards come first in card order, so the starter draft offers
  Whirlwind, Rend, then Revenge.
- Rend deals 140% over 21 s, seven ticks of 20%.
- Revenge answers 15% of the melee hits the tower takes (at most one per
  2 s) instead of a block, and keeps the Protection family. With Improved
  Revenge it is a retaliation card, left out of the boss-alone build.
- Shield Slam's half of the base Armor is a constant 20 (28% of the
  unit), folded into its power so it ranks with the rest.
- Recklessness does not raise the damage the tower takes, nor does
  Berserker Stance.
- Challenging Shout is a buff with counter-strikes: it neither pulls nor
  silences.
- Weaponmaster's axe and sword are separate cards, one per run; the mace
  waits for armor penetration.
- Vanguard Charge is a Protection copy of Charge with its own id (the
  same icon); each excludes the other.
- Shield Bash locks out from its first pick. Gore Drinker comes from
  Bloodthirst and Death Wish only, and Last Stand is a 30% heal with a
  Thunder Clap (both still pending).
- Victory Rush strikes the nearest enemy a tick after the kill, at most
  once per second, and does not heal.
- Mortal Strike and Shield Slam aim at the healthiest enemy in reach;
  Concussion Blow at elites first.

## Pending

Each card or node that waits for an engine feature, and what the built
cards leave out until then, is listed in `tests/classes/warrior.lua`
(`pending`): Rage costs and Rage lost at a wave's end; cleave (Sweeping
Strikes, Cleave); heals (Gore Drinker, Victory Rush, Last Stand); a
cooldown cut (Raging Blow); a damage pool (Deep Wounds); armor
penetration and reduction (Weaponmaster Mace, Sunder Armor); mark and
per-ability crit modifiers (Mortal Strike, Overpower); block and damage
taken (Defensive Stance, Shield Block, Shield Specialization); pull and
silence (Taunt, Challenging Shout); attack slow (Thunder Clap, Last
Stand); ward Armor (Mocking Banner).
