# New look: isometric battlefield, UI style, aimed spells

Goal (approved by Davy on 2026-12-22, mockups were made with PixelLab art):

## 1. Isometric board: BUILT (details in `scripts/ui/CLAUDE.md`)
- Floating island per world, `art/battlefields/<world>.png`, drawn at 2x nearest. 7x10 cells of 120x60 px on screen.
  Enemies top right, heroes bottom left. Units stay at 2x (about 96 px): the field must look big compared to the heroes.
- The field stays free: UI sits in the four corners.

## 2. UI style "Teal Grove" (not started)
- Colors: background 0f1c1e, panel 1f3f45, inset 13272b, trim b98d52, trim light f0cf8e, trim dark 64472a,
  text f5eedd, muted text a9c2bd, main button a84f28, glow 5fc4b0. Colors per card kind and rarity stay as they are.
- Pixel frames: dark outline, 2 px brass trim (light on top/left, dark on bottom/right), small diamond with a glow
  center on the corners of big panels, soft vertical gradient inside. Drawn on a 640x360 grid, shown at 2x.
- Font: Jersey 10 (text, 20 px steps) and Jersey 15 (titles), from Google Fonts, license OFL (add OFL.txt).
- One shared Godot Theme instead of styles per control, used on every screen.

## 3. Aimed spells (not started)
- Geometry: `BoardView.point_to_cell()` and `cell_center()`; a radius in cells is an ellipse twice as wide as high.
- `BattleSim.play_spell()` has no target cell yet. Spells keep the energy and use rules they have.
- Drag a card from the hand to the field: a radius circle follows the pointer, release to cast there. Right click or
  Esc cancels. Davy: "lijkt goed op het voorbeeld, inderdaad met een radius".
- Open: which spells keep hitting everything, the radius per spell, and damage after that change (measure win rates).

## 4. Damage monitor with a color per damage type: BUILT
- Asked by Davy. `team_stats()` rows have `by_type`; the bar of each unit is stacked in those colors, with a legend.

## Still open
- Units that stand close together overlap each other's bars and status text.
- Heroes: Davy wants no new PixelLab heroes for now. Mosswarden is in the game; the rest use placeholders.
- PixelLab scripts and mockups are in the project files folder `pixellab_trial/`.
