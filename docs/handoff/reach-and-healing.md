# Reach of heroes, no needless walking, healing for David

From Davy's F1 notes of 25 Dec 21:32-21:37. David only; Gwyn has no heroes, her tests must keep passing.

## Rules
1. Reach (`data/hero_classes/`): Ranger the whole field (`attack_range` 9, `cast_range` 11), Mage three quarters
   (7 / 7.5), Cleric half (5 / 5). Warrior, Sentinel, Assassin unchanged. Basic attacks count in king's steps, skills in cells.
   Ranges of enemies stay. A relic, item or perk that sets or adds reach must still do something, or say which ones don't.
2. A hero with an enemy in attack reach never walks by itself: if its target is out of reach and it has no order
   (`ordered_target`), it switches to the nearest enemy it can hit and attacks. An order keeps its rule (Davy: the hero walks
   there and keeps attacking), and a skill you aimed out of reach still walks first. Assassins and enemies unchanged.
   A skill nobody aimed is cast from where the hero stands whenever that hits anyone.
3. Every heal for all heroes also heals David, once, whatever it comes from (cards, hero skills, hero moves, perks, items,
   relics, recipes, bench): he gets the full amount as a hero would. Its text says so: "all heroes and David" (use the class's
   player name, `PlayerClassData.you_name()`; "You" where the text already speaks to You). Effects that already have a line of
   their own for You stay single (`ShieldRules.names_you`). A heal for one hero, or for heroes in a zone or near an aim, does not change.
   Shield, Block and stat boosts do not change.

## Teams
`battle` does all of it, including the three class files and texts in `data/` that are written by hand (exception to its folder).
Main session: numbers of the damage on David, after "2 worlds" is on main.
