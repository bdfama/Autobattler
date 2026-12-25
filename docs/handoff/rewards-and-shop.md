# Rewards apart from the shop, and four smaller F1 notes

Davy only plays David (Warrior) now. Gwyn (Mage) keeps every rule she has, unless said here.

## Part A
**run**
- A1. Levelling a spell of David (`upgrade_spell`, also via `acquire`, the shop service, `CardRaise`) only raises its
  numbers: no perk choice is queued. Gwyn keeps the choice. Decide it by a field on `PlayerClassData`, not by class id.
  Perks from old saves stay. Waiting perk choices for David's spells in an old save are dropped on resume.
- A2. Check every castable card David can own: each level must raise at least one number. List cards where nothing grows.
- A3. SKILLs from items come on top of the hero's own 2 (`HeroMoveData.MAX_SKILLS` counts chosen SKILLs only). So an item
  with a SKILL always fits an empty slot, and learning or merging never throws an item off (`_make_skill_room` goes).
  The Legendary and "only a hero" refusals stay.

**ui**
- A4. `OfferPopup`: all text stays inside the info card, for every card, hero, item and relic. Cause: a block heading
  ("LEGENDARY · Chain Blink (level 3 ULTIMATE)") does not wrap and widens the column; `_fit_text` checks only height.
  Headings wrap, width is checked too, smaller text is allowed (not under 15). Same font.
- A5. A hero can now have up to 2 own SKILLs + one per item slot. All must show and stay in bounds in the fight UI,
  hero popups and equip screen; no text may still say items count for the 2.

## Part B
**run**
- B1. `finish_battle` returns "rewards" after a won battle. New API: `open_rewards()` (today's free offers) and
  `leave_rewards()` (drops what was not taken, marks the rewards as done); `open_shop()` no longer has "free" and is rolled
  after the rewards. Resume: an old save in "shop"/"reward" on a battle node with rewards not done opens "rewards".
- B2. Never a hero or card at its highest level in the shop, never the same card twice in one shop (all sections, kept
  offers and rerolls too). An unsold offer that can't grow any more (after a buy, pack or upgrade) is replaced by a new
  one: public call for the screen, in its own small file. A full roster is no reason to replace.

**ui**
- B3. New screen "rewards" (`rewards_screen.gd`, scene, `main.gd`): after-fight line, chest, free level, free offers, picks and
  level-ups, one after another, no shop behind it; then a primary button "To the shop". Skipped when there is nothing to give or tell.
  That code leaves `shop_screen.gd`; the shop keeps the curse line. The shop calls B2 after each buy, pack and upgrade.

## Check
Own test group per team, new tests for each point, area docs updated. Whole suite once per part, by the main session.
