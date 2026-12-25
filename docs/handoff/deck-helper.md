# Deck helper for David (deleted in the same PR)

Goal (Davy, 25 Dec): a helper that builds a deck in 3 steps. Step 1 choose a hero. Step 2 pick an item, for that
hero or for someone else later. Step 3 pick the starter cards: one element, two so you can multiply, or all.
Then a valid deck is loaded in the deck editor and can still be changed. Only for classes with `hero_limit` 1 (David).

Rules
- Do not touch deck rules, `ContentLibrary.validate_deck`, `SaveManager`, `warrior.tres` or `ready_decks.json`.
  Another thread changes these tonight: the deck goes from 15 to 13 cards with exactly 1 item. So never hard-code
  counts: deck = `own_cards` + hero + exactly 1 item + combat cards up to `player_class.deck_size()`.
- Only cards with `SaveManager.can_use_in_deck`, `fits_class`, not shelved; no curses, no trap/dead weight, no totems.
- Mult: a Chain card adds 0.2 after the same element, 0.5 after its opposite (`TeamMult.OPPOSITES`); any other
  element breaks the combo unless a Bridge comes between. So two opposites is the best "multiply" choice.

Part 1, team `run`: `scripts/data/deck_helper.gd` (`class_name DeckHelper`, static, pure) + `tests/deck_helper_tests.gd`
- `heroes(player_class)`, `items(player_class, hero, for_hero: bool)`: for_hero = items that suit this hero, best first
  (same element, or its stats suit the class of the hero); false = all the others. Together every open item once.
- `opposite(element)`, `build(player_class, hero, item, elements: Array[CardData.Element]) -> Array[CardData]`.
- Filling: elements take turns, so each gets an equal share (difference at most 1); mostly damage; about 1 in 4 a
  Bridge; at most 1 healing card per 5; at most 1 Detonate in all; copies within `max_copies`; cheap cards first, max
  one card of cost 3. Same input gives the same deck. Too few open cards of an element: fill from its opposite, then any.
- Tests: every hero with every single element, all 15 pairs and all six gives a deck `validate_deck` accepts, with
  exactly 1 item, on a fresh save (only starting unlocks); chosen elements only, when there are enough cards.

Part 2, team `ui`: `scripts/ui/deck_helper_view.gd` (`class_name DeckHelperView`), opened like `DeckShelf.open(...)`
- A button "Help me build" beside "My decks" in `deck_builder_screen.gd` and in the Deck tab of `player_setup_screen.gd`
  (only for David); result comes back through the same callback as the shelf.
- Full-screen popup, one step at a time, title "Deck helper", steps "1 Hero  2 Item  3 Starter cards", Back / Next.
  1 "Choose a hero": all open heroes with portrait, name, element, class; stats in the tooltip or below.
  2 "Pick an item": tabs "For <hero>" and "For someone else later"; picture, name, rules text of the chosen one.
  3 "Pick your starter cards": three choices "One element", "Two elements", "All elements", then the six element
    buttons. One = starts on the hero's element. Two = starts on the hero's element + its opposite. A hint line
    tells what it does to the Mult with the numbers from `CardDB.rules`. Below it the deck as card pictures, live.
  Last button "Build my deck"; notice after loading: "Your deck is ready. Good luck!".
- Tests (`tests/deck_helper_ui_tests.gd`): the three steps through real button presses give a valid deck in both
  screens; Esc closes only the popup; no button for Gwyn. One screenshot per step.
- One line about it in `docs/areas/ui-menus.md`.
