# Audio credits

- `music/menu_1.ogg`, `music/menu_2.ogg`, `music/fight_1.ogg`, `music/fight_shadow.ogg`, `music/battle_won.ogg`, `music/boss_1.ogg` and `music/final_boss.ogg`: supplied by Davy.
- Other `music/*.ogg`: original music for this game, composed in code and rendered with FluidSynth.
- Instruments: FluidR3 GM soundfont by Frank Wen, MIT licence.
- `sfx/low_health.wav` and `sfx/you_die.wav`: made in code for this game, see `tools/audio/player_sounds.py`.
- `sfx/attack_*.wav`: made in code for this game, see `tools/audio/attack_sounds.py`.

## Loudness

Every song in the game is about -16 LUFS. `originals/` keeps the untouched versions of songs that were
levelled; `python3 tools/audio/level_music.py` makes the game versions from them, `--check` measures all songs.
