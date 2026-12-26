# Cleanup step 4: delete switched-off systems (Davy, 25 Dec 2026)

Old version: commit 2637569d on main (the tag push was refused by the session proxy).

Delete only:
1. Charms (`rules.charms_enabled`): data, rules, UI, offers, tests, balance scripts.
2. Hearts and campfire talk (`rules.hearts_enabled`): bonds, love, bond card, talk UI, data/bonds.
3. Rest and well screens and route map leftovers that only they use (also the campfire options and well offers).
4. The 4th HERO level: a hero stops at 3. Spells, skill cards, totems and player skills keep level 4.
5. Shelved heroes (`shelved = true` in data/cards/heroes) with their units, moves, perks, fusion skills, bonds,
   effects. Shelved spells and the `shelved` flag stay.

Keep: old saves load (a missing card, charm or bond in a save is dropped, never breaks the save; a save on a
rest/well screen opens the map); the game plays the same (same seeded balance numbers); simulate-then-playback
and EventBus as they are; secret recipes, Mult, bench passives, blessings used elsewhere, Gwyn.
When in doubt whether something is still used: leave it and report it.
Tests only disappear together with the system they test (tests using a shelved hero as a fixture switch to an
active one). Report which tests and how many.

Order for removal (callers first, so each step still compiles): ui, run, battle, then data and balance scripts.
