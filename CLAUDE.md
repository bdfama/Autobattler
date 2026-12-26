# WispHalo (repo and folders: Autobattler)

Roguelite deckbuilder autobattler (Godot 4.7.2, GDScript only). Build a deck, place heroes on a
TFT-style board, auto-battle, play spells during the fight, win 2 worlds of 3 fights (`rules.worlds_per_run`): a normal one, an Epic, a boss
(world 2 is the hard finale),
then endless Eternal mode with a 2-week leaderboard.

## Language rule
- Talk to Davy in **Dutch**.
- Everything in the game and repo is **English**: UI text, card names, code, comments, commits.

## How work is split (every session)
**Read [`TEAMS.md`](TEAMS.md) first and follow it: teams, models, order of work and fixed rules. Nobody
deviates from it; only Davy changes it.** Short version: one topic per thread; the main session plans,
delegates to the area agents, checks and reports; jobs run side by side only when they touch different
teams' folders.

Also:
- **The cloud session designs and builds; a session on Davy's PC only does local things**: pull updates,
  check Godot, use local tools. Both see Davy's messages, so the PC session does not analyse or build.
- **Leave a handoff** when work stops halfway: a pushed commit that passes the tests, plus the file in
  `docs/handoff/<topic>.md` (goal, done, still to do, decisions).

| Area guide | Team |
|---|---|
| `scripts/battle/CLAUDE.md` | `battle` |
| `scripts/autoload/CLAUDE.md` | `run` |
| `scripts/ui/CLAUDE.md` | `ui` |
| `data/CLAUDE.md` | `content`, `balance` |

Details per topic are in `docs/areas/`; read one only when the job is about that topic.
Every team adds tests for its own area in `tests/`.

## Stack and folders
- Art: Aseprite pixel art exported to `art/` (cards 96x144 template, 6 elements: Water, Earth, Fire, Dark, Light, Lightning). Code threads ignore Aseprite and its MCP.
- `data/` content resources, `scripts/` (autoload, data, battle, screens, ui, dev, leaderboard), `scenes/`, `tests/`, `feedback/` (DevChat inbox, git-ignored), `addons/`.
- Autoloads: `EventBus` (`go_to("map")`), `SaveManager`, `CardDB` (content + `rules`), `RunState`, `MusicPlayer`, `Sfx`, `DevChat`.

## Conventions
- GDScript style guide: `snake_case` files/functions/vars, `PascalCase` class_name, `UPPER_SNAKE_CASE` constants.
- Static typing everywhere. One `class_name` per script; data classes extend `Resource`.
- Prefer signals over direct node references across scenes.
- Gameplay logic never depends on frame timing; keep it in pure scripts (`BattleSim`, `RunState`) so it runs headless.
- The game is called WispHalo, but the custom user dir stays `Godot/app_userdata/Autobattler`: changing it loses the saves.
- Never commit API keys; local secrets go in `*.local.cfg` (git-ignored). Talo lives in git-ignored `addons/talo/`.

## Effects start as a dummy
Every new or changed fight effect (spell, skill, merge, recipe, enemy skill, totem...) is drawn simply in code and
counts as a **dummy** until it gets real pixel art. Don't make PixelLab art for effects along the way: Davy says when
a batch may be made. After adding content or an effect run `godot --headless --path . -s scripts/dev/fx_list_cli.gd`:
it puts new effects as a dummy in `data/effects.json` and writes the overview `docs/effects.md`. Fill in `need` (what
the picture should show) and `priority` there. The tests fail while an effect is not on the list.

## Testing
- All tests: `bash tests/run_parallel.sh` (4 at a time, under 2 minutes; exit code 0 = pass). One group: `ONLY=fusion godot --headless --path . -s tests/run_tests.gd`.
- After adding a `class_name` or assets: `godot --headless --path . --import`.
- Headless start: `godot --headless --path . --quit-after 30`.

## Git
- Commit `*.uid` and `*.import` files. Never commit `.godot/`.
