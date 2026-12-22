# Battlefields: more islands, other shapes, buff and debuff spots

Goal (Davy, 2026-12-22): more floating maps, no visible tiles, maps that are not a perfect rectangle, and spots that give a buff or debuff.

## Done
- Ice island `frost` (takes turns with `spire` in world 3). Tiles taken off the first three islands; dots mark free cells in preparation.

## To do
- More islands (one or two extra per world).
- Shapes: cells missing from the 7x10 grid. Needs `BattleSim` (walking, reinforcements, knockback, pull, revive), placement and the bot.
- Buff and debuff spots, readable on the floor without tiles. Check with whole simulated runs.

## Recipe
Scripts in the project files folder `pixellab_trial/`: `gen.py` (PixelLab `create_image_pro`, 632x424, 25 generations, verdant.png as layout),
`fit3.py` (stretches the result to the 7x10 floor), `do_frost.py` (example with touch-ups), `untile.py` (removes drawn tiles).
