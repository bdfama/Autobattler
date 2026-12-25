# Runs of 2 worlds (replaces the 3 worlds this branch built first)

Davy, 25 Dec 21:42: a run is won after world 2 (6 fights, world 2 is the hard finale), then Eternal.
F1 note 21:30: after a world boss only the new slot, no free hero, and one upgrade instead of two.

## Rules
- `worlds_per_run` 2, every per-world list 2 entries: names Verdant Vale, Ashen Wastes; join levels 1/2; bans 1/2;
  Rare 5/7, Epic 2/4, Legendary 1/2; Legendary pack after fights 3-5; recipe power 1/1.4; mult gain 1/1.3; thief 5/10;
  enemy hp 0.7-3.8 / 4.4-9, attack 2.6-2.8 / 2.8-6, skill 2.8-2.8 / 2.8-7, mark_damage 1.8/1.4.
- Bosses: 2 of the 4 per run, finale rotates; swap never brings a beaten boss. Slots 1/2, Eternal +1 per world.
- Old saves (3 or 4 worlds, `gone` in settle_worlds): in world 2 = the finale; past world 2 = won, Eternal; already won
  runs keep Eternal number and score.
- After a world boss, classes that place heroes (David): the slot, a relic (chest), and ONE upgrade (free level or 100
  gold, CardRaise). No `deck_hero` pick, no card reward. The pick for a fallen hero stays. Gwyn keeps what she had.

## Who
1. `run`: code, rules lists, tests, run guides, root CLAUDE.md. 2. `ui`: map/world bar/chest/reward texts and screens.
3. `balance`: one measurement (main session). "David vaker in gevaar brengen" owns marks and hero reach.
