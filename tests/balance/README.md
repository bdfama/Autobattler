# Balance scripts
- `N=40 bash tests/balance/runs.sh`: whole simulated runs (warrior/mage, with heroes, alone, both). Shows the
  share that clears each act, median floor and per act the win rate, fight length and cards played (~15 s).
- `python3 tests/balance/teams.py hero 2 1 6 400`: random teams of level 2 in act 1, floor 6. Shows how much
  each class (c), element (e) and hero (h) adds to the margin. `pair` does the same for merged heroes.
- Try a rule without editing files: `SET=enemy_hp_factor=1.2 bash ...` or as the last argument of `teams.py`.
- Targets: runs with heroes about 40%, alone 15-20% (high risk, high reward); classes within 0.05 margin.
