# Recipe as a special (Davy, 26 Dec)

Goal: the recipe is a special you build up over the run and fire as a big Detonate when you choose.
1. At most ONE entry (card or hero skill) per turn goes in the slot. A brew does not give a second one that turn.
2. Entries stay across turns, fights and worlds until you brew. A card in the slot is not in the fight deck.
3. Only the entry of this turn can be taken back (then you may put in another). Older ones are locked in; reordering always works.
4. A full slot waits: End turn no longer brews. Brewing under the ban Closed Book is refused.
5. PERFECT: right order AND `plan["mult"]` >= `rules.recipe_perfect_mult` (10.0). Right order alone is no longer PERFECT.

## battle (`scripts/battle/`, new rule in `scripts/data/game_rules.gd` group Recipes: `recipe_perfect_mult := 10.0`)
- `RecipeRules`: entries get "turn" (sim.turn; 0 = carried over); `can_slot()` also needs no entry put in this turn (own counter, so rule 1
  holds after a brew). `can_take_back(index) -> bool` (has a card and "turn" is this turn), used by `take_back` (which frees the turn).
  `slot_wait() -> bool`: not full, but this turn's entry is used.
- `load_slot(entries: Array[Dictionary])` before start(): copies them with turn 0 and recomputes "worth" of entries with a card.
- `can_brew()`: full, can_change, `slot_refusal(null) == ""`; `seal()` uses it.
- The fight ends (`_finish`, or brew() on a finished fight): only the plan is dropped, the slot stays. `carried() -> Array[Dictionary]` copies it.
- `plan["perfect"]: bool`. When true brew() emits the existing event `perfect` once (BlowLimit, first target); otherwise BlowLimit decides as for
  any card. `skip_perfect()` goes away if nothing uses it. The event `recipe` carries `perfect` too.
- `nothing_left_to_do`: a full slot only blocks when it can be brewed now or later in this fight; a part-filled one never blocks.
- `BattleBot`: brews only from `DETONATE_FROM` Mult on (or when a boss wants a Detonate); a slotted card leaves the deck until the brew.
## run (`scripts/autoload/`)
- `RunState.recipe_slot: Array[Dictionary]` (saved by reflection; entries without "turn"; art without a resource_path is saved as null). Small own
  file `run_recipes.gd` (`RunRecipes`): `keep(run, entries)` at the end of a fight, `entries(run)` for the next one. A card that is not in
  `run.deck` (removed, merged, hero card, fight-only) becomes an entry with card null that keeps name, element, worth, art. `fight_deck()` leaves out
  the cards in the slot. A new run starts empty; `end_run` clears it. Old saves: empty.
## ui (`scripts/ui/`, `scripts/screens/`)
- `BattleSlot`/`BattleScreen`: load `RunRecipes.entries` before start, `keep` when the fight is won, before any checkpoint. `_slotted` goes:
  use the cards in the slot; put them away (curses: remove from the run) only after a real brew. End turn never brews.
- `RecipeSlot`: heading "Recipe"; hint line "1 card per turn" / "Next card: next turn" / "Ready: brew it when you like"; tooltips say what can be taken back and
  that the rest stays until you brew, also after the fight. Brew button only when `can_brew()`.
- `RecipeBrew`: right order says "RIGHT ORDER!"; no PERFECT there, HaloWisp says it through the `perfect` event. Tutorial text `f_recipe` and hand hints follow the rules.
## balance: `tests/balance/runs.gd` carries the slot between fights. No tuning, one round comes later.
Check: groups recipe, tutorial, gold, fight_screen, then the whole suite. New tests per area. Guides in `docs/areas/`.
