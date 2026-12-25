# Clear builds (David only)
Goal: the player finds a build alone. Each element counts one thing; magic sets it up, the SKILL pays off.
Approved by Davy 25 Dec: parts 1-4. Thresholds are a later job, do not build them here.
1. `ui`: remove the "Fits your build" mark everywhere (shop, relic choice), with its code and tests. Offers keep steering (`RunState.fits_build` stays).
2. Live number. `battle`: `CountDamageEffect.live_amount(sim, level) -> int` = damage now, without the Mult, scaled like the
   card's damage is in a fight; Burn looks at the living enemy with the most. `CardData.live_damage(sim, level) -> int` (-1 = card does not grow),
   also for the hero CARDs Thorn Burst, Wither and Chain Blink. `ui`: such a card in the hand shows that damage in its text, in the "better" color
   once it is above the base, with a small pop whenever it rises, also while the turn runs. No advice words.
3. `battle`: a hero SKILL counts as a card of its element, when it casts, for: Phoenix Feather, Tidal Pearl, Verdant Crown,
   Eclipse Battery, Storm Engine, Storm Conductor (the repeat casts the SKILL again), Battle Flame, Rising Tide, Monsoon. Never for
   repeats, enemies or companions of Gwyn. It also adds 1 to `counts.cards_this_turn` when played; Comet must not count itself.
4. `battle`: a SKILL (`HeroMoveData` slot SKILL, David's heroes, items' SKILLs too) that deals damage gets one line by its element
   (`element_for`). Extra damage per target, once per target per cast, before the Mult, x hero level:
   Fire +3 per Burn on the target; Earth +2 per 5 Thorns on your side; Water +6 per Block on your side;
   Light +2 per 10 HP healed this fight; Dark +8 per unit that died this fight; Lightning +4 per other card played this turn.
   Own file `scripts/battle/skill_lines.gd` (`SkillLines`), counts from `FightCounts`, numbers in one const table.
   No line on SKILLs without damage of their own. The preview (`DamagePreview`) includes it.
   `SkillLines.text(move, element, hero_level) -> String` ("" = none); `ui` shows it under the SKILL text wherever that text shows with a known hero.
5. `content`: texts of the relics and PASSIVEs of part 3 say "card or SKILL" where that is now true.
Checks: `battle` tests in `tests/skill_line_tests.gd` (public functions only), `ui` tests for part 1 and 2; whole suite once by the main session.
6. `content` (Davy: "poison moet naar dark"): Thorn Prick, Toxic Spores, Plague Bloom, Extinction Blight, Abyssal Drown become Dark;
   Thorn Prick is shown as "Venom Prick" (id stays). Bio-Mechanical Storm gives Shock for 1 turn instead of Poison. New Dark payoff Black Bloom.
   Lightning gets Full Circuit and Quick Spark. The ready deck Thorn Throne swaps thorn_prick for bramble_lash.
7. Thresholds (Davy: good idea, NEVER show the number). `battle`: `scripts/battle/element_surges.gd` (`ElementSurges`), once per fight per element,
   only for David. Fire: an enemy has 15 Burn -> all other enemies get as much Burn. Earth: 60 Thorns on your side -> all enemies take your Thorns
   as damage. Water: 6 Block on your side -> all enemies Stunned 1 turn, bosses half. Light: 150 HP healed -> the next hero that would fall stays
   and gets full HP, once. Dark: 2 enemies finished by Dark damage or Poison -> the SKILLs of all your heroes are ready. Lightning: 6 cards in one turn (SKILLs count) ->
   lightning on every enemy (24 x world card power), 2 energy, draw 2. Event `surge` {element, name, targets}; `closeness(element) -> float` 0..1 for the glow.
   `ui`: big banner with the name + dummy effect; the live number glows and shakes more by `closeness`. No threshold, no "9/15" anywhere.
