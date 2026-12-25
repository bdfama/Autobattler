# Heroes clearly strong and weak (Davy, 25 Dec). David only, no balance round, no PixelLab.
## Rules
- Wheel, one way: Water > Fire > Earth > Lightning > Water. The attacker does `rules.element_strong` 1.5x along the arrow and
  `rules.element_weak` 0.5x against it. Light and Dark: 1.5x to each other. Same element stays 0.8x (`element_same`), everything else 1x. Card combos (Mult chain "same or opposite", TeamMult.OPPOSITES) do not change.
- Every merged hero is neutral, also of two equal elements: as target and with basic attacks 1x, and it does not count as
  a hero of an element (relics, facts, shop). Its CARDs, SKILLs, ULTIMATE keep their own element (strong/weak as usual).
- Hero stats look the same everywhere: HP, ATTACK, MAGIC, DEF, CRIT, APT (attacks per turn).
## Parts, in this order
- battle: the rule (`BattleSim.element_factor(rules, attack, target)`), merged = neutral unit with skills keeping their
  element, Prismatic Paradox turns strong and weak around (text in data/), effects for 3 new relics for merged heroes.
- run: merged heroes don't count as an element hero (build/deck elements); neutral relics show in the shop once you have
  a merged hero (`needs` "merged").
- ui: stat block everywhere; map screen says which element most enemies of this world have; in preparation each enemy
  shows what it is weak to, hovering your hero marks strong/weak enemies; enemy info, elements view, help texts.
- content: 3 relics for neutral heroes with borrowed icons, run fx_list_cli if needed; docs/content_guide.json wheel texts.
## Check
Own test group per team, then `bash tests/run_parallel.sh`.
