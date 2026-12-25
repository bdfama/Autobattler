class_name CardRaise
extends RefCounted
## After a world's boss one card of upgradable_spells() gets a free level. `run` is RunState; the
## pending flag is its `card_raise`, so the autosave keeps it.


static func pending(run: Node) -> bool:
	return run.card_raise and not run.upgradable_spells().is_empty()


## Returns upgrade_spell()'s text, "" if refused.
static func take(run: Node, data: CardData) -> String:
	if not pending(run) or not run.upgradable_spells().any(func(c: CardInstance) -> bool: return c.data == data):
		return ""
	run.card_raise = false
	return run.upgrade_spell(data)
