extends SceneTree
## Writes everything the merge overview needs as JSON, straight from the game data.
##   godot --headless --path . -s tools/merge_overview/export.gd -- <file.json>
## tools/merge_overview/build.py runs this; the page itself is made there.

const LEVEL := 2 ## Two level 1 halves always give level 2.


func _initialize() -> void:
	var lib := ContentLibrary.new()
	lib.load_all()
	var data := {"level": LEVEL, "stat_share": lib.rules.hybrid_stat_share, "merges_per_fight": lib.rules.merges_per_fight,
		"same_bonus": GameRules.SAME_ELEMENT_MERGE_BONUS, "heroes": [], "shelved": [], "spells": [], "own": [], "combos": []}
	for card: CardData in _sorted(lib.cards.values()):
		if card.kind == CardData.Kind.HERO and not card.is_totem():
			if card.shelved:
				data["shelved"].append(card.display_name)
			else:
				data["heroes"].append(_hero(card))
	var mage: PlayerClassData = lib.classes[&"mage"]
	for card: CardData in _sorted(lib.active_cards()):
		if not card.is_castable() or not card.fits_class(mage.id):
			continue
		# Davy 2026-12-24: the personal cards of the Mage don't merge.
		if card.for_class == mage.id or mage.own_cards.has(card):
			data["own"].append(card.display_name)
		else:
			data["spells"].append(_spell(card))
	for combo: SkillComboData in lib.combos.values():
		var fx := String(SkillComboData.Fx.find_key(combo.fx)).to_lower()
		data["combos"].append({"id": combo.id, "name": combo.display_name, "text": combo.build_description(LEVEL),
			"a": _element(combo.element_a), "b": _element(combo.element_b), "fx": fx,
			"sheet": BattleFx.COMBO_FRAMES.has(fx)})
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(data, "\t"))
	quit(0)


func _sorted(cards: Array) -> Array:
	cards.sort_custom(func(a: CardData, b: CardData) -> bool: return a.display_name < b.display_name)
	return cards


func _element(value: CardData.Element) -> String:
	return CardData.element_name(value).to_lower()


func _hero(card: CardData) -> Dictionary:
	var unit := card.unit
	var fusion := FusionSkillData.of(unit)
	var skills: Array = []
	for index in HeroSkill.choices(LEVEL):
		skills.append([unit.skill_names[index], HeroSkill.describe(unit, index, LEVEL, unit.skill_power_at(LEVEL))])
	return {"id": unit.id, "name": card.display_name, "element": _element(unit.element), "class": unit.type_name(),
		"type": String(UnitData.HeroType.find_key(unit.hero_type)).to_lower(),
		"dir": unit.art.resource_path.get_base_dir().trim_prefix("res://"), "skills": skills,
		"fusion": [fusion.display_name, fusion.describe(unit, LEVEL)] if fusion != null else null}


func _spell(card: CardData) -> Dictionary:
	return {"id": card.id, "name": card.display_name, "element": _element(card.element), "cost": card.cost, "uses": card.max_uses,
		"rarity": CardData.rarity_name(card.rarity), "type": CardData.combo_type_name(card.combo_type),
		"text": card.build_description(LEVEL), "art": card.art.resource_path.trim_prefix("res://") if card.art != null else ""}
