# New look: isometric battlefield, UI style, aimed spells

Goal (approved by Davy on 2026-12-22, mockups were made with PixelLab art):

## 1. Isometric board: BUILT (details in `scripts/ui/CLAUDE.md`)
- Floating island per world, `art/battlefields/<world>.png`, drawn at 2x nearest. 7x10 cells of 120x60 px on screen.
  Enemies top right, heroes bottom left. Units stay at 2x (about 96 px): the field must look big compared to the heroes.
- The field stays free: UI sits in the four corners.

## 2. UI style "Teal Grove": BUILT (how to use it in `scripts/ui/CLAUDE.md`)
- Open: long card texts and names use the smooth font where the pixel font does not fit.

## 3. Aimed spells: BUILT (details in `scripts/ui/CLAUDE.md` and `scripts/battle/CLAUDE.md`)
- `CardData.aim_radius` per spell: life drain 0.8, fireball and mending light 1.2, judgement and poison cloud 2.0,
  inferno, tidal wave, healing potion and war cry 2.2. No spell hits the whole field any more; fireball became an area spell.
- Whole simulated runs (100 per build, bot aims at the biggest group) stayed within noise, so damage is unchanged.

## 4. Damage monitor with a color per damage type: BUILT
- Asked by Davy. `team_stats()` rows have `by_type`; the bar of each unit is stacked in those colors, with a legend.

## Still open
- Heroes: Davy wants no new PixelLab heroes for now. Mosswarden is in the game; the rest use placeholders.
- PixelLab scripts and mockups are in the project files folder `pixellab_trial/`.
