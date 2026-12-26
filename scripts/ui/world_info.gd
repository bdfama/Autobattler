class_name WorldInfo
extends RefCounted
## What a world and its fights look like and are said: sky and island pictures, element and
## tooltip of a fight.

const ART := "res://art/map/"
const WORLD_ELEMENT := {"verdant": "earth", "ember": "fire", "spire": "dark", "light": "light"}
const NODE_ICONS := {MapNode.Type.FIGHT: "node_fight", MapNode.Type.ELITE: "node_elite", MapNode.Type.BOSS: "node_boss"}


## The island set of an act: "verdant", "ember", "spire" or "light".
static func world_of(act: int) -> String:
	return String(BoardLayout.WORLDS[posmod(act - 1, BoardLayout.WORLDS.size())][0])


static func element_name_of(element: CardData.Element) -> String:
	return String(CardData.Element.keys()[element]).to_lower()


## The icon of a kind of fight (52 px).
static func big_icon_of(node: MapNode) -> Texture2D:
	return load("res://art/icons/%s.png" % NODE_ICONS.get(node.type, "node_fight"))


## "Fight", "Epic" or "Boss".
static func role_of(node: MapNode) -> String:
	return "Fight" if node.type == MapNode.Type.FIGHT else node.label()


## "2x Goblin, Shaman Lv2": equal enemies counted together.
static func enemies_text(encounter: EncounterData) -> String:
	var counts := {}
	for slot in encounter.enemies:
		if slot != null and slot.unit != null:
			var said := "%s%s" % [slot.unit.display_name, " Lv%d" % slot.level if slot.level > 1 else ""]
			counts[said] = counts.get(said, 0) + 1
	var parts: PackedStringArray = []
	for said: String in counts:
		parts.append(said if counts[said] == 1 else "%dx %s" % [counts[said], said])
	return ", ".join(parts)


static func tooltip(node: MapNode) -> String:
	if node.encounter == null:
		return node.label()
	var text := "%s (%s)\n%s\nMain element: %s" % [node.encounter.display_name, node.label(), node.encounter.describe(),
		CardData.element_name(node.encounter.main_element())]
	if node.opening != null:
		text += "\n%s" % RoundPeek.both(node.opening, node.encounter)
	if node.type == MapNode.Type.ELITE:
		text += "\nRisk: it curses you."
	elif node.type == MapNode.Type.BOSS and not RunState.is_eternal():
		text += "\nReward: a treasure chest. Fewer turns and less time give a higher class."
	return text + ChoiceKit.tooltip_lines(ChoiceKit.of_node(node, RunState.choices_ahead(node.index).get(node.index, [])))
