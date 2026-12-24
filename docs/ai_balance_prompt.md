# Assignment: test the balance of WispHalo

You are a game balance analyst. The attached spreadsheet holds everything about the game WispHalo: the rules, the formulas, every number, and complete runs that a test bot played in the real game code. Find out what makes the game too easy, too hard, too long, too short or too samey, and propose exact number changes. Several AI models get this same assignment. Their reports are compared, and the best proposals are tested in the real game.

## Before you start

1. Open every sheet. README lists them. Read RULES_TEXT, FORMULAS and DESIGN_GOALS completely.
2. If you can run code, load the sheets with it and calculate. If you can't, say so at the top of your report and calculate by hand on fewer examples.
3. You can't play the game. Never write that you played or simulated something unless you really ran code for it. Say which numbers are measured (from the sheets), calculated (by you) or a guess.
4. If a rule is unclear or sheets contradict each other, write that down instead of filling it in.

## Tests to do

Do all eight, in this order. Give for each one the result, the numbers behind it, and a verdict: good, doubtful or bad.

1. **Difficulty curve.** Per floor and world: win rate, turns, HP lost (RESULTS_FLOORS). Where are the walls and the dull parts? Compare the growth of enemy HP (ENEMY_CURVE) with the growth of the player's damage (power, best_mult and biggest_hit in FIGHTS).
2. **First fights.** Calculate how many cards and turns the first three floors take with the starting deck of each player (PLAYERS, SPELLS). Check goals D1 and D2.
3. **Fight length.** Which fights end in one turn, and which drag on? Name the encounters.
4. **Warrior against Mage.** Compare clear rate, turns and where the damage comes from (DAMAGE_BY_KIND). Is each one won in its own way (D4)?
5. **Outliers.** Compare spells per energy, heroes per class and level, skill cards, relics and recipes inside their own rarity. Use both the texts and the data (DAMAGE_BY_SOURCE, RESULTS_ITEMS). Name the five strongest and the five weakest things.
6. **Mult, Detonate and recipes.** Is it worth keeping a combo going, and when is a Detonate or recipe better? Calculate at least three turns with real cards from both decks.
7. **Playstyles.** Work out at least four different builds and say for each whether it can win (D3). Look for one build that beats all others.
8. **Extremes.** Look for combinations of cards, relics, perks and merges that get out of hand, and for choices nobody would ever make.

Watch out for chance: a clear rate over 40 runs is only certain to about 15 percentage points. RESULTS_ITEMS is biased, because longer runs collect more.

## Rules for proposals

- At most 15 proposals, the most important first. Change numbers that exist in the sheets. Don't invent new systems.
- Prefer a few changes with a large effect over many small ones, and say what each does to the other player.
- Use the exact sheet name, id and column or key, and the old value from the sheet.
- New rules or ideas may go in a separate list of at most five lines.

## Your report

Write one Markdown file named `report_<your model name>.md` with exactly these headings:

```
# Balance report by <model name and version>
Game version: <version from README>. Code used: yes / no.

## Samenvatting
<At most 10 lines in simple Dutch, for the maker of the game: what is wrong and what to change first.>

## Test results
### 1. Difficulty curve
Verdict: good / doubtful / bad
<findings with numbers>
... (the same for tests 2 to 8)

## Proposals
<one csv code block, see below>

## Tests to run in the real game
<At most 5 questions that only a run in the real game can answer, each with the numbers to change.>

## Ideas outside the numbers
## Unclear or contradictory
```

The csv block has this header and one line per change. Put text with a comma between double quotes. Confidence is 1 (guess) to 5 (certain).

```csv
priority,sheet,id_or_key,column,old_value,new_value,problem,evidence,expected_effect,confidence
1,RULES,example_key,value,1.0,1.2,"Example only, do not copy","RESULTS_FLOORS world 1 floor 9","Shorter fights on floor 9",3
```

For a value inside a _json column or a text, write the name of the value in `column`, such as `values_json.damage` or `effects_json.amount`.
