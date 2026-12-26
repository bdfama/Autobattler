# New fight screen and pixel art UI

Goal (Davy, 26 Dec): the fight screen of the approved example, in the game. Pictures of the example:
`/mnt/project-files/pixel_ui/v3/nieuw.png` (an enemy selected) and `dicht.png` (nothing selected); its source with all
sizes is `/mnt/project-files/pixel_ui/src/page.html`. 1 art pixel = 1 logical pixel (1280x720). David only.

Art is in the repo already: `art/ui/frames/` (nine-patches), `icon_*` / `small_*` / `combo_*` / `status/*` /
`cards/icon_*` (all 32x32 now), `art/units/<enemy>/face.png` (64x64), `player_warrior/portrait_{hurt,low,attack}.png`.

## Part 1, ui: frames and icons in the whole game
- `PixelFrame` draws the new nine-patches instead of its lines: panel (corners 36), bar (17/20), bar_gold for GOLD
  borders, button (14/15), button_on for hover/selected, primary (18/20) and primary_down, slot, tag. Colored borders
  that mean something (rarity, element, status) keep their color. Small boxes where the corners do not fit get a simple thin frame.
- Icons: every place draws them at its own size; none at the picture's natural size. Smooth when shrunk, sharp at 2x.
- Header buttons of the fight and other screens get an icon (damage, log, speed_1/2/4, wheel, deck).

## Part 2, ui: the layout of the fight
- `PlayerFigure` goes (class, tests, guide lines). A new `PlayerPortrait` part on the plate takes over its public calls
  (chest, attack, cast, hurt, die, dead, pop, pop_blocked, pop_note, set_hover, highlight): numbers, notes, projectiles, boss attacks
  and danger arrows go to the portrait bottom left. The plate is `plate.png` at about (2, 528), see the example.
- Faces: normal; hurt about 0.5 s after a hit; attack while attacking or casting; low below 30% HP (as DangerView) as the resting face.
  Order: attack, hurt, low, normal. Another player class without these pictures keeps its one portrait.
- Enemy list left at (8, 154), 262 wide, tiles of 66 high, 5 apart: face, name, HP bar with number, statuses, plan of this
  turn, red tag when it goes for David. More than 6 enemies: smaller tiles, never under the plate (y 528).
  A click opens its details. A dead enemy leaves the list. Same order all fight long. Both rounds.
- While a card or skill for an enemy is held, tiles are targets like the unit on the board: valid ones glow, the
  one under the pointer shows the expected damage on its bar, dropping or clicking there plays it. An aimed circle lands on that unit.
- Details right, one panel of about 340x356 at (934, 54), over the hero rail: enemies, heroes and David, also while preparing where
  it fits. It replaces HeroSummary, the wide HeroPanel in the fight and the place of EnemyInfo. Long text scrolls. Closing it shows the rail again. Nothing may
  cover the Mult (top left) or the recipe.
- Move what stood in the way: monitor, threats, taunt button, boss rule, round names, fallen chips (`fallen_show.gd`), hint.

## Part 3, ui: David lights up
- As soon as a card or own skill that can be played on David is picked up or selected (`DavidTarget`), the portrait clearly lights up: gold rim, pulsing
  glow and a small label "David" / "Drop here". Also on hover of such a card, weaker. Cards that cannot go on David never light him up.
- The tutorial has or gets a step that explains it with David's portrait lit; it uses the same light. Texts in `tutorial_steps.gd`, HaloWisp says one line above it.

## Check
Screenshots at 1280x720 and 2560x1440 of: preparing, fight with 3 and with the most enemies, details of enemy / hybrid hero / David, a held card
over a tile, a card for David held, boss with rule and bans, David low, shop, map, main menu. No text cut off, no overlaps.
Tests per part with `ONLY=<group>`; the whole suite once at the end by the main session.
