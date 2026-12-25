# Tutorial for a new player (David only)

Goal: a real run with a guide on top, started from a button on Player setup whenever you want. After the
last step the run simply goes on. Davy: explains HOW things work, never which build to take, never a hidden
threshold (element surges are not mentioned). No numbers typed in texts: read them from `RunState.rules`, `Terms`, prices.

## Part 1, team run: `scripts/data/tutorial_run.gd` (`TutorialRun`), little in `run_state.gd`
- `RunState.start_tutorial(seed := 0)`: a normal warrior run with the class's own starting deck, but Cryo-Frame (Mech)
  as its hero, so it can merge with Bloom Engine (Nature). The saved deck and named decks stay untouched.
- `RunState.tutorial: TutorialRun` (never null, saved with the run; old saves load as off): `on: bool`,
  `seen: Array[StringName]` (step ids), `mark(id)`, `has_seen(id)`, `stop()` (skip or end; the run goes on).
- First shop of a tutorial run always sells Bloom Engine among the heroes and one neutral relic (no element, fits
  David) among the relics. If the gold is short of both prices together, the difference is a gift: `gift: int`
  (paid once, 0 if none; the guide tells it). Reloading the shop gives the same offers and no second gift.
- Bloom Engine follows the normal unlock rule: found, yours for good once the world is survived.
- `SaveManager.tutorial_done: bool` (saved; true when the guide reaches its end or is skipped).

## Part 2, team ui: `scripts/ui/tutorial_guide.gd` (added by `main.gd` like PauseMenu) + `scripts/ui/tutorial_steps.gd` (the list)
- Button "Tutorial" on Player setup, for David only; soft gold rim until `tutorial_done`.
- A step = id, screen, `when` (state is right), target (control or board area, looked up every frame), title, text, and what ends it:
  "Next" or the player doing it. One box beside its target, a gold frame around it, never over it; the game stays
  playable; steps not seen on a screen come back the next time it opens. "Skip tutorial" in the box. The guide takes no keys.
- Steps: map: what a run is; start relic; level choice (PASSIVE, SKILL, CARD, level 3 ultimate); next fight, strong and weak elements.
  Battle: place the hero, its stats (HP, ATTACK, MAGIC, DEF, CRIT, APT), item, start; energy and cards; enemy plans and
  who goes for David (0 HP = run over); own two skills; End turn; Mult; Block and Shield; WISPHALO when it shows.
  Rewards: fight class. Shop: gold and interest, buy Bloom Engine (+ gift), finding = unlock after the world, neutral relic,
  packs, reroll, lock, spares and the 3-for-1 trade. Second fight: field place and bench, merging: always neutral, your choice.
  Boss: its rule and bans, the chest, a new hero place. After the boss: what is unlocked now, where to trade, end.

## Check
Tests `tutorial` (run) and `tutorial_ui`: every step id appears in a bot-driven run; saved deck untouched; resume keeps the
place; texts pass the terms test. Screenshots of each screen. Balance numbers stay out of this job ("David in balans brengen").
