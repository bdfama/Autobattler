# Handoff: Davy's notes of 25 Dec (David only; Gwyn stays as is; no balance round, no new art)

1. battle: Come at Me (PlayerSkillRules) also draws enemy SKILLS to David, not only normal attacks. Every
   damaging or debuffing enemy/boss skill that would hit a hero hits David instead (a skill on several heroes
   hits him once); the card's "less" and hit back apply to it too. Self buffs, heals, summons stay as they are.
   The test gives enemies mana / skill charge, so they really cast.
2. battle: playing a Bridge card gives a little Mult: +0.1 (a new number in GameRules, grows per world like the
   other gains). Halo Bridge still gives the most. A muted element gives 0. Preview shows it.
3. run: David (the Warrior) can no longer hold items; Gwyn (the Mage) keeps hers, so it is per class. Items on
   David in an old save go back to the bag on load. Relics that only add item slots to You are not offered to David.
4. ui: David gets no item panel/slot and cannot be a drop or click target for gear (map, equip screen, battle).
5. ui: LevelUpPicker: all SKILL/PASSIVE boxes the same size and tidy (also the "which one goes" popups).
6. ui: in rules texts "(1.5 x MAGIC)" parts are smaller; MAGIC purple, Crit red, Strength and ATTACK blue.
7. all: update card/term texts that are now wrong (e.g. a Bridge gives no Mult).

Check: each team runs its own ONLY=<group>; then bash tests/run_parallel.sh.
