# New card set for David (Davy, 26 Dec)
Goal: every non-Legendary card of David gets a clear text: one thing per card, a named status, you click the target, small round numbers.
Per card: `/mnt/project-files/card_overview/proposals.txt` (line 3 = Davy's decisions, they win). Legendaries and Gwyn-only cards stay.
Order: battle A, then battle B beside ui, then content, then the whole suite. Gwyn's tests stay green. Balance has its own thread afterwards.

## Battle A: statuses, cross, targets
- New statuses, whole turns, counted down like Weak. They never stack: a second one keeps the longest. RAGE (buff): +5 APT, +1 Strength,
  its SKILL can't be cast (the bar still charges; `skill_refusal` says why). SLOW (debuff): -2 APT, a boss only -1. BLIND (debuff): 50% of its attacks miss.
- `AimShape.CROSS`: the aimed cell and its arms (row and column) as far as `aim_radius`.
- A card for ONE hero without an area waits for a click: heroes and totems, David too when an effect on it can work on him (heal, Regen, Block, Shield,
  Thorns, cleanse, dodge). `CardData.not_on_player` leaves him out (Coolant Flush). Replaces `DavidHeal`'s heal-only rule. Cards for buffs that only a hero can use (Rage, APT, Crit, SKILL) never list him.
- A card with Block, Shield, Thorns or a heal for a row, circle or all heroes always reaches David, and its text says so.
- A heal of N on a card heals David N HP (points through `PlayerHp`), never growing with the world; on heroes it grows with `card_power`.
- Texts: "a hero" / "DAVID or a hero" for a clicked one, "in a cross", "in a large circle" from radius 2.

## Battle B: effects
- once per battle (`CardData.once_per_battle`, both rounds, out of the deck until the fight is over, text "Once per battle."); heal a share of missing HP; SKILL ready N turns sooner or at once;
  +N Burn on every attack of a hero; heal per hit given or taken; remove Block; double damage on a Burning enemy or below half HP;
  Silence that a Dark hit makes 1 turn longer (at most 3 turns in all); rise once with N HP when a hero dies this fight; Rage 2 turns in the opening; `you_effects`: what the card does instead when dropped on David;
  Pull without an aim; attacks that always Crit; jump to the next enemy.

## Battle C: Poison and Burn (Davy, 26 Dec)
- Poison = can't be healed, for N turns, no damage, no extra damage taken; adds up to at most 5 turns; no cleanse removes it (Claude's choice). Every use: `/mnt/project-files/card_overview/poison.md`.
- Doubling Burn (Stoke, Fan the Flames, Hellmouth) never takes it above 50; Firestorm goes off at 50 Burn on one enemy, never shown. Other Burn has no cap.

## UI
- Chips, icons (drawn or existing art), colors and term texts for the 3 statuses; cross in `AimCircle`, its symbol and impact; click on David for every card that allows it; a used once-per-battle card is gone from the deck view.

## Not confirmed by Davy (Claude's readings)
Berserk on one hero, Battle Hymn 2 turns in the opening, Flow State on one clicked hero, Fresh Blood pays only on a kill, Slow does not stack and is -1 on a boss.
