class_name FightCards
extends RefCounted
## What a card of the fight screen shows: CardFace info for deck cards and hero skills, their
## pictures, and the turns a skill still needs to charge.

const SPELL_ART := "res://art/cards/spells/%s.png"

static var _pools: Dictionary = {} ## element -> Array of picture paths


## The picture of a hero skill: the art of the spell of the same name, else one of its element.
static func skill_picture(skill_name: String, id: StringName, element: int) -> Texture2D:
	var path := SPELL_ART % skill_name.to_snake_case()
	if ResourceLoader.exists(path):
		return load(path)
	if not _pools.has(element):
		var pool: Array = []
		for card: CardData in CardDB.library.cards.values():
			if card.element == element and card.is_castable() and card.art != null and card.art.resource_path != "":
				pool.append(card.art.resource_path)
		pool.sort()
		_pools[element] = pool
	var choices: Array = _pools[element]
	return load(choices[absi(hash(String(id))) % choices.size()]) if not choices.is_empty() else UiKit.icon_texture("skill")


## Picture of the skill a unit casts next; for You the gear that casts.
static func picture_of(unit: BattleUnit, row: Dictionary) -> Texture2D:
	if unit.is_commander:
		var gear: CardData = CardDB.library.cards.get(row["id"])
		var art: Texture2D = PieceIcon.picture_texture(gear) if gear != null else null
		return art if art != null else UiKit.icon_texture("skill")
	return skill_picture(row["name"], row["id"], row["element"])


static func portrait_of(unit: BattleUnit) -> Texture2D:
	if unit.is_commander:
		return RunState.player_class.figure if RunState.player_class.figure != null else UiKit.icon_texture("hero")
	var portrait := UnitSprite.portrait_of(unit.data.art, UnitSprite.merged_look(unit.card))
	if portrait != null:
		return portrait
	return unit.data.art if unit.data.art != null else UiKit.icon_texture("hero")


## Turns a whole bar of this skill takes.
static func _turns_of(unit: BattleUnit, row: Dictionary) -> int:
	return row.get("charge_turns", maxi(roundi(float(unit.max_mana) / GameRules.CHARGE_PER_TURN), 1))


## Name and full text of the skill a unit casts next (SkillInfo.make).
static func skill_info(unit: BattleUnit, row: Dictionary) -> Dictionary:
	var title: String = row["name"]
	if unit.is_commander:
		var gear: CardData = CardDB.library.cards.get(row["id"])
		return SkillInfo.make(title, gear.build_description() if gear != null else "", row["element"], _turns_of(unit, row))
	if unit.card != null:
		for info in SkillInfo.of_card(unit.card) + (SkillInfo.of_card(unit.card, true) if unit.card.part != null else []):
			if info["title"] == title:
				return info
	return SkillInfo.make(title, unit.data.ability_text(unit.level), row["element"], _turns_of(unit, row))


## CardFace info of a hero skill card.
static func skill_face(unit: BattleUnit, row: Dictionary) -> Dictionary:
	var reach := 0
	if not unit.is_commander and not unit.companion and unit.data.hero_class != null:
		reach = int(unit.data.hero_class.cast_range)
	var shape: int = skill_info(unit, row).get("shape", -1)
	if reach > 0 and shape == CardData.AimShape.CONE and not unit.hero_skills.is_empty():
		var entry: Dictionary = unit.hero_skills[maxi(unit.next_skill, 0) % unit.hero_skills.size()]
		if not entry.has("fusion"):
			reach = mini(reach, int(HeroSkill.radius_of(entry["unit"], entry["index"]))) # A short cone: the hero walks closer.
	return {"kind": "Your skill" if unit.is_commander else "Hero skill", "turns": _turns_of(unit, row),
		"caster": PlayerClassData.you_name() if unit.is_commander else unit.display_name, "shape": shape,
		"title": row["name"], "element": row["element"], "combo_type": row["combo_type"],
		"picture": picture_of(unit, row), "pixel": unit.is_commander, "text": skill_info(unit, row)["text"],
		"cost": "", "portrait": portrait_of(unit), "rarity": -1, "chip": "", "range": reach, "level": unit.level}


## CardFace info of a card of the deck.
static func card_face(card: CardInstance) -> Dictionary:
	var data := card.data
	var picture := data.art
	var pixel := not data.is_castable()
	if picture == null:
		picture = PieceIcon.picture_texture(data)
		pixel = true
	return {"title": data.display_name, "element": data.element, "combo_type": data.combo_type,
		"picture": picture, "pixel": pixel,
		"text": data.merge_face_text(card.effect_level()) if data.is_merged_spell() else data.build_description(card.level), "cost": str(card.get_cost()),
		"portrait": null, "rarity": data.rarity if UiKit.has_rarity(data) else -1,
		"chip": "", "range": 0, "level": card.level, "card": card}


## CardFace info of one of your own skills (the Q and W tiles).
static func own_face(card: CardInstance) -> Dictionary:
	var info := card_face(card)
	var figure := RunState.player_class.figure
	info.merge({"cost": "", "chip": "", "portrait": figure if figure != null else UiKit.icon_texture("hero"),
		"kind": "Your skill", "turns": card.data.player_charge_turns(), "caster": PlayerClassData.you_name()}, true)
	if card.data.ultimate:
		info.merge({"kind": SkillInfo.ULTIMATE_LINE, "text": SkillInfo.base_text(card), "notes": SkillInfo.ultimate_notes(card)}, true)
	return info


## Turn ends until the skill of `unit` is ready; 0 when it is.
static func turns_left(sim: BattleSim, unit: BattleUnit) -> int:
	if unit.max_mana <= 0 or sim.is_holding(unit):
		return 0
	var per_turn := maxf(GameRules.CHARGE_PER_TURN * unit.charge_rate * maxf(1.0 + unit.bonus_of("mregen") / 100.0, 0.0), 1.0)
	return maxi(ceili((unit.max_mana - unit.mana) / per_turn), 1)


static func ready_text(turns: int) -> String:
	return "Ready" if turns <= 0 else "Ready in %d turn%s" % [turns, "" if turns == 1 else "s"]
