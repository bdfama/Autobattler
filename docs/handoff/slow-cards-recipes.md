# Slow and Blind, 5 recipes (approved by Davy 26 Dec)

Cards for David, Rare, Water, `data/cards/spells/builds/`:
- cold_snap, 2, Detonate: Deal 30 damage in a circle. Double on Slowed enemies.
- glacier_spike, 1, Chain: Deal 20 damage to an enemy, +10 for each Slowed enemy.

Relics, `data/relics/set/`, rules in `BuildRelics`:
- avalanche (Rare): When a Slowed enemy dies, all other Slowed enemies take 15 damage per world. A death by Avalanche sets it off again.
- frozen_assets (Common): When a Slowed enemy dies, gain 3 gold. Up to 15 gold per fight.
- sticky_fingers (Rare): Each hit on a Blinded enemy steals 1 gold, up to 15 per fight. Each steal has a 1% chance to also steal a random item.
- wellspring (Rare, element Water): When a Water card heals a hero, that hero also gains 3 Regen.

Gold goes through `GoldRules` (new kind, `relic`), summoned / called enemies and bombs pay nothing. A stolen item: the sim only counts it
(`sim.counts.stolen_items`, event); the run gives a random item after a WON fight.

Recipes for David, `data/recipes`, power 0.4, all enemies, own `fx` borrowed for now (first form: /mnt/project-files/hero_builds/new_recipes/):
- warrior_deep_grove 4x Earth: All heroes gain 5 Regen.
- warrior_midnight 4x Dark: Silence all enemies for 1 turn.
- warrior_high_noon 4x Light: Blind all enemies for 1 turn.
- warrior_storm_king 4x Lightning: Heroes get +1 APT for 1 turn.
- warrior_twilight Dark-Light-Dark-Light: All heroes heal 10.
- A recipe with at least 2 Fire or Lightning cards (together, in its own order) heals David 25% of max HP instead of 12%, for both numbers a
  constant in `RecipeRules`. The text of every recipe in the book says how much it heals ("Heals {you} 25 HP").
