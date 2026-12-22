# Battlefields: more islands, other shapes, buff and debuff spots

Goal (Davy, 2026-12-22): more floating maps, no visible tiles, maps that are not a perfect rectangle, and spots that give a buff or debuff.

## Done
- Ice island, no drawn tiles, dots only while placing, landing cell lights up.
- Shapes and floor spots: `BoardLayout` (`scripts/battle/board_layout.gd`). Three cut islands made from the existing art without PixelLab.
- Buff tiles are earned: 61 tiles from Davy's list (`data/buff_tiles/`), choose front, middle or back after each of the first three bosses. Debuff spots only on the enemy half: world 1 none, 2 one, 3 two (Davy, 2026-12-22).
- Numbers and places of the spots are Claude's first choice (`GameRules.spot_*`, `BoardLayout`).

## To do (waiting for Davy)
- More islands with new art: 25 PixelLab generations each. Davy wants the generations for heroes and UI first.

## Recipe
Scripts in the project files folder `pixellab_trial/`: `gen.py` (PixelLab `create_image_pro`, 632x424, 25 generations, verdant.png as layout),
`fit3.py` (stretches the result to the 7x10 floor), `do_frost.py` (example with touch-ups), `untile.py` (removes drawn tiles),
`cut.py` (cuts corners off a finished island, free).
