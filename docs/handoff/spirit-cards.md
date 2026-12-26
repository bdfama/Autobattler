# 6 cards and 2 relics (approved by Davy 26 Dec)

Cards for David (`for_class = &"warrior"`), all Rare (`rarity = 2`), `data/cards/spells/builds/`. Base numbers are level 1; a level adds
about 45%. New `FightCounts` kinds go at the END of the enum (the number is saved in `.tres`).

| id | element, cost, type | text |
|---|---|---|
| ghost_parade | Earth 2 Detonate | 20 damage in a circle, +20 for each Spirit you have (`SPIRITS`: living ones of HeroMoves) |
| raised_fist | Light 2 Detonate | 30 damage to an enemy, +3 for each Strength on your strongest hero (`TOP_STRENGTH`: highest `strength_total()` of a living hero) |
| bullseye | Lightning 2 Detonate | 30 damage to an enemy, +10 for each Crit last turn (`CRITS_LAST_TURN`: Crits of your side from the start of the last turn's planning until this one) |
| chorus | Water 2 Detonate | 25 damage in a circle, +15 for each SKILL used this turn (`SKILLS_TURN`: SKILL cards played this turn) |
| lone_guard | Lightning 1 Chain | {you} gains 10 Shield for each hero place that was empty at the start of the fight (`OPEN_PLACES`; heroes that fall later don't count) |
| ghost_light | Earth 1 Chain | A Spirit fights for you for 2 turns: 60 HP, 15 ATTACK. Numbers x `card_power`; also without Spiritmask or any hero |

Relics, `data/relics/set/`, `RuleRelicEffect`:
- keen_eye (Common): heroes +10% Crit, only `mods`.
- encore (Rare, needs_heroes): each SKILL a hero uses: your side's hits +1 damage per world for the rest of the fight, at most +10 per
  world. Points in `RelicPoints.hit`, stacks in `RelicRules.build_state`; counted like Rain Gauge.

- `battle`: kinds, a Shield-per-count effect, a Spirit effect, encore, tests in `tests/spirit_card_tests.gd`, first form of the 8 `.tres`.
- main session: icons, texts, fx list, damage check (one turn on one enemy at most 25k, Lightning 50k), suite.
