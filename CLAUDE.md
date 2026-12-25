# WispHalo (repo and folders: Autobattler)

Roguelite deckbuilder autobattler (Godot 4.7.2, GDScript only). Build a deck, place heroes on a
TFT-style board, auto-battle, play spells during the fight, win 4 worlds of 3 fights (`rules.worlds_per_run`): a normal one, an Epic, a boss,
then endless Eternal mode with a 2-week leaderboard.

## Language rule
- Talk to Davy in **Dutch**.
- Everything in the game and repo is **English**: UI text, card names, code, comments, commits.

## How work is split (every session)
Long conversations cost the most tokens. So: one topic per session, and the work goes to the area agents.
1. **One topic, one short thread.** A new topic gets a new thread. When a topic is done and pushed, stop.
2. **The main session only plans, delegates, checks and reports.** Davy wants several agents to pick things
   up: hand each part to the agent below, with the goal, the files and the numbers it needs. Only do it
   yourself when it is a change of a few lines.
3. **One owner per file.** Agents run side by side only when their areas don't overlap. `battle` before
   `run` before `ui` when one needs the other's code. Never two sessions on the same area at once.
4. **Read only your area's CLAUDE.md**, then search with grep. Don't read whole scripts or tool output of
   more than ~200 lines.
5. **Agents answer in at most 10 lines**: what changed, test result, open points. No code or logs.
6. **The cloud session designs and builds; a session on Davy's PC only does local things**: pull updates,
   check Godot, use local tools. Both see Davy's messages, so the PC session does not analyse or build.
7. **Leave a handoff** when work stops halfway: a pushed commit that passes the tests, plus a short file in
   `docs/handoff/<topic>.md` (goal, done, still to do, decisions). Delete it when the topic is finished.

| Topic | Agent | Owns | Details |
|---|---|---|---|
| Fight rules, skills, relic rules | `battle` | `scripts/battle/`, `scripts/data/effects/`, `scripts/data/relics/` | `scripts/battle/CLAUDE.md` |
| Map, shop, deck, acts, saves, relic slots | `run` | `scripts/autoload/`, `scripts/leaderboard/`, other `scripts/data/` | `scripts/autoload/CLAUDE.md` |
| Screens, board, effects, menus | `ui` | `scripts/ui/`, `scripts/screens/`, `scenes/` | `scripts/ui/CLAUDE.md` |
| Cards, heroes, relics, enemies, numbers | `content` | `data/` | `data/CLAUDE.md` |
| Win rates and measuring | `balance` | numbers in `data/`, `tests/balance/` | `data/CLAUDE.md` |
| Pixel art | separate art thread | `art/` | code threads ignore Aseprite |

Every agent adds tests for its own area in `tests/`. The main session runs the whole suite once, commits and pushes.

## Stack and folders
- Art: Aseprite pixel art exported to `art/` (cards 96x144 template, 5 elements: Water, Nature, Fire, Shadow, Light). Code threads ignore Aseprite and its MCP.
- `data/` content resources, `scripts/` (autoload, data, battle, screens, ui, dev, leaderboard), `scenes/`, `tests/`, `feedback/` (DevChat inbox, git-ignored), `addons/`.
- Autoloads: `EventBus` (`go_to("map")`), `SaveManager`, `CardDB` (content + `rules`), `RunState`, `MusicPlayer`, `DevChat`.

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
