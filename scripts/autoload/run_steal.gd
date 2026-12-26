class_name RunSteal
extends RefCounted
## Items stolen in a fight (relic Sticky Fingers): the sim only counts them, a won fight hands
## them over. One per run, saved with it. Called through RunState.steal_items().

## (act, node) of the last fight paid out.
var fight := Vector2i(-1, -1)
## What that fight stole, for the screen after it.
var items: Array[CardData] = []


## `count` random items into the bag, drawn like the shop's gear; fewer when none are left.
## Once per fight: later calls return what the first one gave.
func take(run: Node, count: int) -> Array[CardData]:
	var here := Vector2i(run.act, run.current_node)
	if here == fight:
		return items
	fight = here
	var pool: Array = run._offer_pool().filter(func(c: CardData) -> bool: return c.is_gear())
	items = RunOffers.draw_offers(run, pool, count, Callable(), 0.0, true)
	for item in items:
		run.acquire(item)
	return items
