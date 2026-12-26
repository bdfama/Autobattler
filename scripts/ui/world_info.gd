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


## "Fight", "Epic", "Elite" (Eternal) or "Boss".
static func role_of(node: MapNode) -> String:
	if node.type == MapNode.Type.ELITE and node.encounter != null and elite_count(node.encounter) > 0:
		return "Elite"
	return "Fight" if node.type == MapNode.Type.FIGHT else node.label()


static func elite_count(encounter: EncounterData) -> int:
	return encounter.enemies.filter(func(s: EncounterSlot) -> bool: return s != null and s.elite).size()


## The short name of a fight. A squad of Eternal put together from several says what it is,
## not all its names.
static func place_title(encounter: EncounterData) -> String:
	if encounter.parts.size() <= 1:
		return encounter.display_name
	var elites := elite_count(encounter)
	var said := "1 Elite" if elites == 1 else "%d Elites" % elites
	if encounter.kind == EncounterData.Kind.BOSS:
		return "%s + %s" % [encounter.parts[0].display_name, said]
	return said + (" + mobs" if encounter.with_mobs else "")


## "2x Goblin, Shaman", see EncounterData.describe(). With Elites (Eternal) they are named apart:
## "Boss: X · Elite: A", "2 Elites: A, B · with 3x Goblin".
static func enemies_text(encounter: EncounterData) -> String:
	if elite_count(encounter) == 0:
		return encounter.describe()
	var boss := ""
	var elites := PackedStringArray()
	var others := EncounterData.new()
	for i in encounter.enemies.size():
		var slot := encounter.enemies[i]
		if slot == null or slot.unit == null:
			continue
		if slot.elite:
			elites.append(slot.unit.display_name)
		elif i == 0 and encounter.kind == EncounterData.Kind.BOSS:
			boss = slot.unit.display_name
		else:
			others.enemies.append(slot)
	var said := PackedStringArray()
	if boss != "":
		said.append("Boss: %s" % boss)
	said.append("%s: %s" % ["Elite" if elites.size() == 1 else "%d Elites" % elites.size(), ", ".join(elites)])
	if not others.enemies.is_empty():
		said.append("with %s" % others.describe())
	return " · ".join(said)


static func tooltip(node: MapNode) -> String:
	if node.encounter == null:
		return node.label()
	var text := "%s (%s)\n%s\nMain element: %s" % [place_title(node.encounter), role_of(node), enemies_text(node.encounter),
		CardData.element_name(node.encounter.main_element())]
	if node.opening != null:
		text += "\n%s" % RoundPeek.both(node.opening, node.encounter)
	for key: String in ["opening", "main"]:
		for found in PassiveLines.of_round(node, key):
			text += "\nPassives of %s:\n%s" % [found["unit"].display_name, PassiveLines.texts(found["rows"])]
	if node.type == MapNode.Type.ELITE:
		text += "\nRisk: it curses you."
	elif node.type == MapNode.Type.BOSS and not RunState.is_eternal():
		text += "\nReward: a treasure chest. Fewer turns and less time give a higher class."
	return text + ChoiceKit.tooltip_lines(ChoiceKit.of_node(node, RunState.choices_ahead(node.index).get(node.index, [])))
