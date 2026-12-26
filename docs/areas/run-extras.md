# Run: Recipes, tutorial, adventure

- Secret recipes (`data/recipes`; fight rules in `battle-mult.md`): `SaveManager.recipe_book(class_id)` -> `RecipeBook` (known, order, hints; saves itself). The book starts empty and is kept across runs; its button shows after the first find or hint (`is_open()`). `all_open`: the development version with "Dev: all open" shows every recipe; what was really found stays apart. Headless runs keep the real book. Every recipe has one fixed strength (`recipe_act_power` per world); no levels or upgrades, and no page after a fight. Shop pack kind &"recipes" uses `open_recipe_pack()` (`random_recipes`: unknown recipes only, so no pack with fewer than `pack_options` left). Taking is `apply_recipe_page()`.
- Tutorial (`TutorialRun` in `scripts/data/tutorial_run.gd`, fixed content in `tutorial_plan.gd`): `start_tutorial(seed)` is a warrior run with the starting deck, the class's own skills and Cryo-Frame; saved decks are not used or changed. World 1 comes from `TutorialPlan.SEED` whatever the seed or save: map, openings, ban, no boss swap, start relics without rerolls, draw order, first-fight rewards, boss relics, three shops, level choices; a fallen hero is wounded, not buried. From world 2 on (`next_world`) the run is normal on the given seed. All hooks go through `fixes(run)` (guide on, act 1).
  - Shops: `required(run)`, `buy_refusal(run, price, thing)`, `leave_refusal(run)` (only what the gold can pay is required); the gift tops up once per shop; rerolls keep required offers.
  - Merge before the Epic: `must_merge(run)`, `merge_pair(run)`. Recipe step: `recipe_card(sim, hand)`.
  - `stop()` = skip (sets `SaveManager.tutorial_done`); `finish()` = the guide's end, also earns the `tutorial` achievement (`data/achievements`, `SaveManager.earn_achievement`, `CardDB.all_achievements()`). Tests: group `tutorial`.
- `rules.recipes_enabled` false: no pages offered or sold.
- Recipe slot between fights (`RunRecipes`, `RunState.recipe_slot`, saved): `keep(run, carried)` when a fight is won, `entries(run)` for `RecipeRules.load_slot()`. A card that left `run.deck` becomes an entry with card null. `fight_deck()` leaves slotted cards out, `draw_pile()` does not. Start and end of a run empty it; a card whose data left the game loses its entry.

## Adventure
- `SaveManager.adventure_progress()` -> `AdventureProgress` (story: `AdventureStory`, `data/adventure/story.json`); it saves itself, not part of `RunState`.
- Menu: `chapters()` (state `locked|open|done|hidden`, roads, `in_progress`), `notes()`, `story.notes_total()`.
- Play: `start_chapter(id, restart=false)` (resumes a half chapter), then show `current()` until it is empty.
- Step kinds and their keys are listed at the top of `adventure_progress.gd`: `lines|fight|cards|ending` -> `advance()`, `choice_hero|choice_build` -> `choose(id)`, `side_offer` -> `take_side(bool)`.
- `skip_fights` (default true): fight and cards steps still appear once, with `skipped`. A fight with encounter "" is not built yet.
