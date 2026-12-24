class_name ChoiceKit
extends RefCounted
## Words and icons for the choices the map announces (RunState.choices_ahead).

## The choices named on the map itself and shown in gold.
const HEADLINE: Array[StringName] = [&"hero", &"recruit", &"fallen"]
const TEXTS := {&"hero": "Select hero", &"recruit": "Recruit hero", &"tile": "Buff tile", &"totem": "Totem",
	&"relic": "Relic", &"recipe": "Recipe page", &"fallen": "Buy back hero"}
const ICONS := {&"hero": "hero", &"recruit": "hero", &"tile": "slot", &"totem": "magic", &"recipe": "level",
	&"reward": "skill", &"fallen": "heart"}
const RELIC_ICON := "res://art/map/node_treasure.png"


static func text(choice: Dictionary) -> String:
	if choice["id"] == &"reward":
		if choice.get("chest", false):
			return "Cards from the chest" # How many depends on its class.
		var count: int = choice.get("count", 1)
		return "1 skill or card" if count == 1 else "%d skills or cards" % count
	return TEXTS[choice["id"]]


static func icon(id: StringName, side: int = 16) -> TextureRect:
	if id != &"relic":
		return UiKit.icon(ICONS[id], side)
	var rect := UiKit.icon("skill", side)
	rect.texture = load(RELIC_ICON)
	return rect


static func ordinal(number: int) -> String:
	var suffix := "th"
	if number % 100 < 11 or number % 100 > 13:
		suffix = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][number % 10]
	return "%d%s" % [number, suffix]


## The choices of a stop as they are said: a boss's cards come out of its chest.
static func of_node(node: MapNode, choices: Array) -> Array:
	if node.type != MapNode.Type.BOSS:
		return choices
	return choices.map(func(c: Dictionary) -> Dictionary: return c.merged({"chest": true}))


## One sentence that says when and what you choose.
static func sentence(choice: Dictionary) -> String:
	var said := ""
	match choice["id"]:
		&"hero":
			said = "after your %s win in this world you choose a new hero." % ordinal(CardDB.rules.hero_pick_win)
			if not choice.get("sure", true):
				said += " Whether that is here depends on the route."
		&"recruit":
			said = "a new hero wants to join after you beat the elite."
		&"tile":
			said = "after you beat the boss you choose a buff tile for your board."
		&"totem":
			said = "after you beat the boss you choose a totem."
		&"relic":
			said = "you choose a relic here."
		&"recipe":
			said = "after this fight you choose a recipe page."
		&"reward":
			said = "after this fight you choose your reward."
		&"fallen":
			said = "a fallen hero can be bought back in this shop."
	return "%s: %s" % [text(choice), said]


static func headlines(choices: Array) -> Array:
	return choices.filter(func(c: Dictionary) -> bool: return HEADLINE.has(c["id"]))


## The short tag of a stop on the map: {"text", "sure"}, or {} without a headline choice.
static func tag(choices: Array) -> Dictionary:
	var found := headlines(choices)
	if found.is_empty():
		return {}
	var sure := found.all(func(c: Dictionary) -> bool: return c.get("sure", true))
	var said := "2 heroes"
	if found.size() == 1:
		said = "Buy back" if found[0]["id"] == &"fallen" else text(found[0])
	return {"text": said if sure else said + "?", "sure": sure}


## Lines for a stop's tooltip: everything you choose there, then the headline choices explained.
static func tooltip_lines(choices: Array) -> String:
	if choices.is_empty():
		return ""
	var names: PackedStringArray = []
	for choice: Dictionary in choices:
		names.append(text(choice) + ("" if choice.get("sure", true) else "?"))
	var result := "\nYou choose: " + ", ".join(names)
	for choice: Dictionary in headlines(choices):
		result += "\n" + sentence(choice)
	return result
