# Handoff: four more Legendaries and boss passives (all approved by Davy, 26 Dec)

All cards: Legendary, David only, once per deck (rarity), `fixed_level`, dummy effect. Numbers are Claude's. Each job is its own PR, after Tipping Point (`tipping-point.md`).

## A. Cards
1. Stolen Hour: Light, Bridge, 2 energy, once per fight. "The turn ends now and a new one begins. Your heroes attack, Burn and Regen tick, SKILLs move on. The enemies miss their turn." The rest of the hand and energy is given up; the new turn draws and gets energy as usual.
2. Déjà Vu: Lightning, Bridge, 1 energy, once per fight. "Your hand becomes the cards you played last turn. Not this card." At most the hand limit; cards in hand go back to the deck. HaloWisp cards and skills are not copied.
3. Prism Night: Dark, Bridge, 2 energy. "For 2 turns every card is every element. Nothing breaks the Mult, and every breakout can go off." This turn and the next.
4. Army of the Fallen: Earth, Chain, 2 energy. "Everything that died this fight, yours and theirs, rises as a Spirit on your side for 2 turns. At most 8." Deaths of round 1 count in round 2; the Spirits and cap of PR 235.

## B. Passives, always shown in advance on the boss panel
- Fixed, always: Worldeater: Burn never ticks on him (stacks stay, count for Burn It Down and Firestorm). Hollow Queen: no Silence. First Champion: never misses a turn (Stolen Hour's skip, Stun) and no Blind. Moth Empress: grows each turn, no Slow.
- Random beside it, drawn per run: every boss 1, the final boss (world 2; Eternal bosses too, Claude's choice) 2, every Elite 1 (1.2, 2.2 and the Elite in round 1 of 2.3). Never double, never what the fixed one already does.
- Pool of 14: Fireproof (Burn never ticks, hits normal), Timeless (never misses a turn: no skip, no Stun), Clear Mind (no Silence), Sharp Eyes (no Blind), Unshaken (no Slow), Sealed Wounds (no Poison), Thornproof (Thorns do nothing to him), Rooted (can't be moved or pulled), Watchful (can't be crit), Spirit Ward (Spirits and summons do half damage to him), Thick Hide (first hit of each turn does nothing), Second Wind (once, at half HP, throws off every status), Grudge (Strength after each Detonate of yours), Hungry (heals a little when anything dies, either side).

## C. Approved later (26 Dec 14:39)
- Reckoning: Light, Detonate, 2 energy. "Deal 20 damage to every enemy for each different status on it: Burn, Poison, Weak, Shock, Stun, Silence, Slow, Blind. Then remove them." Per enemy; the Mult applies as for any Detonate.
- Shared Fate: Water, Bridge, 2 energy. "Pick a hero. For the rest of the fight, every Block, Shield, Thorns, Regen and heal that David gets, that hero gets too, and the other way round." Only gains after it is played, never passed back, Block keeps its maximum of 3.
- Poison CAN be cleansed like any debuff, on both sides (replaces "no cleanse removes Poison").
- Railgun Pierce: Rare, 1 energy, Chain. "Deal 20 damage in a column. Ignores Block." (was 10, 25% ignores Block).

## Status
- [x] A battle  - [ ] C battle  - [ ] A+C ui  - [ ] A+C content  - [x] B battle  - [ ] B run  - [ ] B ui  - [ ] B content
