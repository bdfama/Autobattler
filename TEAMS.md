# Teams

Who builds what, on which model. Every thread and every agent follows this file. Only Davy changes it.

## Models
| Work | Model |
|---|---|
| Plan a job that touches two or more areas, and check the result | Opus, kept short |
| Plan and check a job inside one area | Sonnet |
| Build: `battle`, `run`, `ui`, `balance` | Sonnet |
| Build: `content` (cards, relics, enemies, numbers in `data/`) | Haiku |
| Fable | Never in a build. Only when Davy asks for it by name. |

The main session of a build thread plans, delegates, checks and reports. It writes no code itself above
20 lines.

## Teams
| Team | Owns | Picks up |
|---|---|---|
| `battle` | `scripts/battle/`, `scripts/data/effects/`, `scripts/data/relics/` | Fight rules, skills, statuses, enemy behaviour, what a relic or effect does in a fight |
| `run` | `scripts/autoload/`, `scripts/leaderboard/`, other `scripts/data/` | Worlds, shop, rewards, chest, deck, merges, levels, unlocks, saves |
| `ui` | `scripts/ui/`, `scripts/screens/`, `scenes/` | Every screen, the board, card looks, fight effects, menus, texts on screen |
| `content` | `data/` (not the numbers below) | New or changed cards, heroes, items, relics, enemies, encounters that use rules that exist |
| `balance` | numbers in `data/`, `tests/balance/` | Win rates, fight length, prices, damage and HP numbers |
| art | `art/` | Separate art thread. Build threads make no PixelLab art. |

Who goes first when a job needs more than one team: `battle`, then `run`, then `ui`, then `content`,
then `balance`. A card that needs a new effect is `battle` first, then `content`.

## One job, step by step
1. Jobs may run side by side only when they touch different teams' folders (Davy, 25 Dec). Two jobs never
   work in the same area at once. A new topic is a new thread.
2. The main session writes the job down in at most 30 lines in `docs/handoff/<topic>.md`: goal, rules with
   their numbers, which team does which part, how to check it. Design questions go to Davy before building.
3. The teams build in the order above. Each team gets its part of that file, not the whole conversation.
4. A team runs only its own test group: `ONLY=<group> godot --headless --path . -s tests/run_tests.gd`.
5. The main session runs the whole suite once (`bash tests/run_parallel.sh`), commits, pushes, opens the PR.
6. The handoff file is deleted in the same PR. What a later thread must know goes in the area guide.

## Rules nobody deviates from
- A team stays in its own folders. If another area must change, it says so and stops.
- Replace means remove. A job that replaces a system deletes the old one, its tests and its lines in the
  guides in the same PR. Nothing stays in the code switched off. Git keeps the history.
- Davy works on David only for now. Gwyn's code stays and must keep passing its tests, but gets no new work.
- An area guide (`CLAUDE.md` in an area) stays under 8 KB: rules that prevent mistakes and where things
  are. No history. Details go in `docs/areas/<topic>.md`, read only when the job is about that topic.
- Read a guide, then grep. Never read a script or tool output of more than about 200 lines in one go.
- New tests call public functions only, never names that start with `_`.
- New code goes in the smallest file that fits. `battle_sim.gd`, `battle_screen.gd` and `run_state.gd` do
  not grow: a new rule gets its own file, like `RelicRules` and `BossRules`.
- Every new or changed fight effect is a dummy until Davy starts an art batch.
- A team answers in at most 10 lines: what changed, test result, open points. No code, no logs.
- Balance is measured once, at the end of a job, not after every change.

## Split the job or stop
- More than three teams, or more than about an hour of building: split it into two jobs.
- The same test run started five times without getting green: stop and report what fails.
- A rule that is unclear or conflicts with an older one: ask Davy, do not guess and build.
