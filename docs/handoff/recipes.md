# Secret recipes (take the place of the charms)

Newest rules (26 Dec, Davy) win over the text below: one card per turn, the slot stays the whole run until you brew, End turn never brews, PERFECT from Mult x10 in the right order. See `docs/areas/battle-mult.md`.

Davy, 2026-12-23. Playable example of the look and the flow: /mnt/project-files/ui_review/recipes (site/extra.js),
https://claude.ai/artifact/7237WeqpQv1PxDHuhGEPbg

## Rules
- Slot with 4 places. Putting a card in is free, but only once the energy of the hand is spent: per leftover card
  you choose the slot or throwing it away. Hero skill cards may go in too, your own 2 skills not. The slot keeps
  its cards when a new hand comes; it is empty at the start of a fight.
- Four cards wait for the Brew button (or End turn); until then they can be dragged into another order or taken back. The elements decide the recipe (any order). It is always a Detonate:
  cards together x 2 x (Mult + 4) x wheel x `power`; then the Mult and the combo start over.
- The right elements in the wrong order: half the damage (`recipe_wrong_order`), the effects stay. NICE for a recipe, PERFECT in the right order.
- No recipe: half of the cards together x Mult, on one enemy, no effect, no wheel, and a dull sound. The Mult
  stays (Claude's choice).
- Damage grows per world (`recipe_act_power`: x1 / x1.5 / x1.8); a card without damage counts as a basic strike of its level.
- Curses (Hex and others) may go in at Mult x2 or more; brewing burns them out of the deck for good.
- Wheel: only extra damage, never less than x1; which wheel depends on the Mult (`rules.recipe_wheels`).
- 25 recipes per Player (`data/recipes`, `RecipeData`): 12 with their own skill, 13 dummies that borrow a combo.
- Book: starts empty; the tab appears after the first find or hint; kept across runs. A hint comes only when
  the first three are right and just the last one is wrong. The perfect order is known as far as it was found.
- Pages take the place of charms, 1 of 3. Elites and bosses give upgrades only: a known recipe to Lv 2 (double damage, the maximum) or an element (+50% for every recipe with it, stacks). The shop pack teaches new recipes. All for this run.
- Charms stay in the repo behind `rules.charms_enabled` (false).

## Interfaces
`RecipeData`: key(), right_count(elements), missing(elements).

Battle, `RecipeRules` = `sim.recipes` (scripts/battle/recipe_rules.gd):
- `sim.use_recipes(list: Array[RecipeData], levels: Dictionary)` before start(); levels = id -> level (default 1).
- `slot`: Array[Dictionary] {name, element, worth, art: Texture2D or null}. `elements() -> Array[int]`.
- `can_slot() -> bool` (fewer than 4, no brew waiting, fight running), `slot_card(card: CardInstance) -> bool` (the caller
  takes it out of the hand; no use is spent), `slot_skill(unit: BattleUnit) -> bool` (the ready skill leaves
  without a cast, its charge starts over, no Mult).
- `pending() -> Dictionary`: empty, or the plan of a full slot, fixed once: {recipe: RecipeData or null, elements,
  worth, right, mult, wheel: PackedFloat32Array, part: int, factor, damage, level}. `wheel_now()` = the wheel at this Mult.
- `brew()` carries it out. Event `recipe` {id, right, damage, targets, elements}; the bot brews at once.
Run:
- `SaveManager.recipe_book(class_id)` -> RecipeBook (scripts/autoload/recipe_book.gd, RefCounted): `known(id) -> bool`,
  `order_known(id) -> int`, `hint(id) -> Array`, `count()`, `is_open()` (anything found or hinted), `unseen` (bool, for the glow),
  `note_brew(elements) -> Dictionary` {recipe, is_new, near: RecipeData or null, near_elements}, `learn(id)` (order known too).
- `RunState.recipes() -> Array[RecipeData]` of this Player, `recipe_levels: Dictionary`, `recipe_offer: Array[RecipeData]`,
  `take_recipe_offer(i) -> bool`, `skip_recipe_offer()`, `random_recipes(count)`, `apply_recipe_page(recipe)`,
  `open_recipe_pack() -> Array[RecipeData]`, pack kind `&"recipes"`.
UI: RecipeSlot, RecipeBrew (cards, NICE / PERFECT, wheel, sum), RecipeFx (the pictures), RecipeBookView, RecipePagePicker.

## Status
Built and in the fight screen (2026-12-23). Open: 13 dummies per Player still need their own skill, balance is not measured,
the names and numbers are not confirmed by Davy.

## Order of work (done)
1. battle + run (own files). 2. ui widgets. 3. The slot in battle_screen.gd, on top of the new hand of the run thread.
