# Unlocks, deed cards, packs, trade, fair rarity (David only)
Each part is merged by itself. Gwyn: no new work, tests stay green. Gems unlock stays where a card has a gem cost.
1. Unlocks (run -> ui). Lock rules live in one place (`UnlockRules` + GameRules), easy to change:
   start heroes Warbanner + Cryo-Frame, every other hero locked; spells Rare/Epic/Legendary locked, Common/Uncommon open;
   relics, items, skills open. Locked cards CAN show up in a run (shop, rewards, packs, picks); taken/bought + that
   world survived = unlocked. Locked cards can't be put in a deck. David's start deck uses a start hero.
   Debug "all open" stays. An existing save keeps everything it had (old default-open cards are granted once).
   Gwyn-only spells (for_class mage) never reach David.
2. Deed cards (battle -> run -> ui -> content): unlocked only by totals over all runs, aim 2-4 runs; NEVER in any pack
   (also not after unlock); not offered anywhere while locked. damage dealt: supernova_core; damage taken (heroes+You):
   oceanic_sovereign; attacks: quantum_haste; magic damage: chrono_shatter; crits: eclipse_execution; healing:
   world_tree_miracle; thorns damage: ironwood_bulwark; poison damage: extinction_blight; burn damage:
   thermite_annihilation; enemies killed by a Detonate: orbital_strike; damage stopped by Shield+Block: primal_awakening.
3. More pack kinds; a Legendary pack exactly once per run, 1 in 3 one option is Legendary, else Epic.
4. Trade outside the run: 3 owned (unlocked) cards -> 1 random card you don't own, rarity of the highest; all of that
   rarity owned -> one lower. No deed, Gwyn-only, relic or item results. (Duplicates: agent decides how copies are
   counted; a card found again while already unlocked counts as a spare copy.)
5. Fair rarity: about a fixed number of Rare/Epic/Legendary offers per world (cards, relics, items together),
   random which/when, shortfall made up later, high fight class gives a bit extra on top.
