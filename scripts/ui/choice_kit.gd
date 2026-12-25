class_name ChoiceKit
extends RefCounted
## Words and icons for the choices the map announces (RunState.choices_ahead).

## The choices named on the map itself and shown in gold.
const HEADLINE: Array[StringName] = [&"slot", &"spells"]
const TEXTS := {&"spells": "Extra spell", &"totem": "Totem", &"relic": "Relic"}
const ICONS := {&"slot": "hero", &"raise": "skill", &"spells": "skill", &"totem": "magic", &"reward": "skill"}
const RELIC_ICON := "res://art/map/node_treasure.png"


## The hero slots the boss of this world gives, or just gave.
static func new_slots() -> int:
	return RunState.rules.slots_after(RunState.act) - RunState.rules.slots_after(RunState.act - 1)


static func slot_words() -> String:
	return "%d new hero slots" % new_slots() if new_slots() > 1 else "New hero slot"


static func text(choice: Dictionary) -> String:
	if choice["id"] == &"slot":
		return slot_words()
	if choice["id"] == &"reward":
		if choice.get("chest", false):
			return "Cards from the chest" # How many depends on its class.
		var count: int = choice.get("count", 1)
		return "1 skill or card" if count == 1 else "%d skills or cards" % count
	if choice["id"] == &"raise":
		return "Free level-up or %d gold" % RunState.rules.card_raise_skip_gold
	return TEXTS[choice["id"]]


static func icon(id: StringName, side: int = 16) -> TextureRect:
	if id != &"relic":
		return UiKit.icon(ICONS[id], side)
	var rect := UiKit.icon("skill", side)
	rect.texture = load(RELIC_ICON)
	return rect


## The choices of a stop as they are said: a boss's cards come out of its chest.
static func of_node(node: MapNode, choices: Array) -> Array:
	if node.type != MapNode.Type.BOSS:
		return choices
	return choices.map(func(c: Dictionary) -> Dictionary: return c.merged({"chest": true}))


## One sentence that says when and what you choose.
static func sentence(choice: Dictionary) -> String:
	var said := ""
	match choice["id"]:
		&"slot":
			said = "after you beat the boss you can place %s." % ("%d more heroes" % new_slots() if new_slots() > 1 else "one more hero")
		&"raise":
			said = "after you beat the boss a hero or spell gains a level, or you take the gold."
		&"spells":
			said = "you choose an extra spell and can merge one more spell."
		&"totem":
			said = "after you beat the boss you choose a totem."
		&"relic":
			said = "you choose a relic here."
		&"reward":
			said = "after this fight you choose your reward."
	return "%s: %s" % [text(choice), said]


static func headlines(choices: Array) -> Array:
	return choices.filter(func(c: Dictionary) -> bool: return HEADLINE.has(c["id"]))


## Lines for a stop's tooltip: everything you choose there, then the headline choices explained.
static func tooltip_lines(choices: Array) -> String:
	if choices.is_empty():
		return ""
	var names: PackedStringArray = []
	for choice: Dictionary in choices:
		names.append(text(choice))
	var result := "\nYou choose: " + ", ".join(names)
	for choice: Dictionary in headlines(choices):
		result += "\n" + sentence(choice)
	return result
