class_name CardRaise
extends RefCounted
## After a world's boss one spell or hero of raisable() gets a free level, or skipping pays gold.
## `run` is RunState; the pending flag is its `card_raise`, so the autosave keeps it.


static func raisable(run: Node) -> Array[CardInstance]:
	var list: Array[CardInstance] = run.upgradable_spells()
	list.append_array(run.heroes().filter(func(c: CardInstance) -> bool: return c.level < RunLevels.card_cap(run, c)))
	return list


static func pending(run: Node) -> bool:
	return run.card_raise and not raisable(run).is_empty()


## A spell gains its level in all copies. Returns the text for the UI, "" if refused.
static func take(run: Node, card: CardInstance) -> String:
	if not pending(run) or not raisable(run).has(card):
		return ""
	run.card_raise = false
	if card.data.kind != CardData.Kind.HERO:
		return run.upgrade_spell(card.data)
	var text: String = run.level_hero(card)
	run.changed.emit()
	return text


static func skip(run: Node) -> void:
	if not pending(run):
		return
	run.card_raise = false
	run.gold += run.rules.card_raise_skip_gold
	run.changed.emit()
