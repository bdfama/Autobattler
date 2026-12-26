class_name HeroPanel
extends RefCounted
## What a panel about a hero or you says: its stats, texts, gold traits and gear captions.
## DetailsPanel and the Heroes tab draw them.

## Shown wherever attacks per turn are.
const STEP_TIP := "A step costs one attack"
const STAT_NAMES := {
	"heart": "HP", "block": "Block at the start", "sword": "Attack", "speed": "APT: attacks per turn. " + STEP_TIP, "range": "Attack range",
	"crit": "CRIT: chance that an attack, CARD or SKILL deals more damage", "attack": "ATTACK: basic attacks and CARDs", "armor": "DEFENSE: each point takes 1% off basic attacks, at most 60%", "up": "Strength", "magic": "Skill power", "mana": "Turns until a skill is ready",
}

## The named texts of a hero or you: [own blocks, blocks of the merged-in half].
## A block is {"name", "text", "element"} with "title", "info" and "fusion" where they apply.
static func blocks_of(hero: CardInstance, stats: BattleUnit) -> Array:
	return [_you_blocks(hero, stats), []] if hero.is_you else _hero_blocks(hero, stats)


static func _you_blocks(you: CardInstance, stats: BattleUnit) -> Array:
	var blocks := _cast_blocks(stats)
	blocks.append_array(_passive_blocks(you))
	if you.items.is_empty() and you.item_slots() > 0:
		blocks.append(_block("Give yourself a skill to fight along.", CardData.Element.NEUTRAL))
	return blocks


## The gold traits of a hero's classes at its level (both halves of a merged one, each once).
static func gold_lines(hero: CardInstance) -> PackedStringArray:
	var lines: PackedStringArray = []
	if hero.is_you:
		return lines
	for data: CardData in [hero.data, hero.part]:
		if data == null or data.unit == null or data.unit.hero_class == null:
			continue
		var text := data.unit.hero_class.gold_text(hero.level, RunState.rules)
		if text != "" and not lines.has(text):
			lines.append(text)
	return lines


## A coin with the gold traits beside it.
static func gold_row(lines: PackedStringArray) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "GoldTrait"
	row.add_theme_constant_override("separation", 6)
	var coin := UiKit.icon("coin", 16)
	coin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(coin)
	var text := "\n".join(lines)
	var words := RulesText.create(text, CardData.Element.NEUTRAL, 0.0, 15)
	words.name = "Words"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.tooltip_text = text
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(words)
	return row


## One block of the text column: the name on its own line, its effect below.
static func _block(line: String, element: CardData.Element) -> Dictionary:
	var colon := line.find(": ")
	if colon < 0:
		return {"name": "", "text": line, "element": element}
	return {"name": line.left(colon), "text": line.substr(colon + 2), "element": element}


static func _cast_blocks(stats: BattleUnit) -> Array:
	var blocks: Array = []
	for cast in stats.skill_casts:
		var block := {"name": "Combo skill" if cast["combo"] else "Skill", "text": "", "title": cast["name"],
			"element": CardData.Element.NEUTRAL}
		var info := _cast_info(stats.card, cast["name"])
		if not info.is_empty():
			block["info"] = info
		blocks.append(block)
	return blocks


## The popup of a skill that comes from equipped gear.
static func _cast_info(holder: CardInstance, title: String) -> Dictionary:
	if holder == null:
		return {}
	for gear in holder.items:
		var combo := gear.fused_combo()
		if combo != null and combo.display_name == title:
			var level := mini(gear.level, gear.part_level)
			return SkillInfo.make(title, combo.build_description(level), combo.element_a, 1)
		for half: Array in [[gear.data, gear.level], [gear.part, gear.part_level]]:
			var data: CardData = half[0]
			if data != null and data.display_name == title:
				return SkillInfo.make(title, data.build_description(half[1]), data.element, SkillInfo.card_turns(data))
	return {}


static func _passive_blocks(holder: CardInstance) -> Array:
	var blocks: Array = []
	for gear in holder.items:
		if gear.data.is_passive():
			blocks.append({"name": gear.data.display_name, "element": gear.data.element,
				"text": gear.data.build_description(gear.level).trim_prefix("Passive: ")})
		if gear.part != null and gear.part.is_passive():
			blocks.append({"name": gear.part.display_name, "element": gear.part.element,
				"text": gear.part.build_description(gear.part_level).trim_prefix("Passive: ")})
	return blocks


## Ability and on-hit passive of a hero, plus those of the hero merged into it.
static func hero_lines(hero: CardInstance) -> PackedStringArray:
	if hero.uses_kit():
		return PackedStringArray(SkillText.rows(hero).map(func(r: Dictionary) -> String: return "%s: %s" % [r["title"], r["text"]]))
	if hero.data.unit.hero_class != null:
		return hero.skill_lines()
	var lines := _unit_lines(hero.data.unit, hero.level)
	if hero.part != null and hero.part.unit != null:
		lines.append("Merged with %s Lv%d" % [hero.part.display_name, hero.part_level])
		lines.append_array(_unit_lines(hero.part.unit, hero.part_level))
	return lines


static func _unit_lines(unit: UnitData, level: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	if unit.has_ability():
		lines.append(unit.ability_text(level))
	for effect in unit.on_hit_effects:
		if effect != null:
			lines.append("Passive: on hit, %s." % effect.describe(level - 1).to_lower())
	return lines


static func _hero_blocks(hero: CardInstance, stats: BattleUnit) -> Array:
	var blocks: Array = []
	var merged: Array = []
	var element := hero.data.element
	var in_part := false
	for line in hero_lines(hero):
		if line.begins_with("Merged with") and hero.part != null: # Only splits the halves.
			element = hero.part.element
			in_part = true
			continue
		(merged if in_part else blocks).append(_block(line, element))
	for half: Array in [[blocks, false], [merged, true]]: # Both halves can have a skill of the same name.
		for block: Dictionary in half[0]:
			for info: Dictionary in SkillInfo.of_card(hero, half[1]):
				if info["title"] == block["name"]:
					block["info"] = info
					block["element"] = info["element"] # An item's SKILL keeps its own element.
					block["fusion"] = info.get("fusion", false)
	# Next to the one skill of the other half, so both columns stay short.
	if not merged.is_empty():
		for block: Dictionary in blocks.duplicate():
			if block.get("fusion", false):
				blocks.erase(block)
				merged.push_front(block)
	var extra := _cast_blocks(stats)
	extra.append_array(_passive_blocks(hero))
	for perk in hero.perks if not hero.uses_kit() else []:
		extra.append({"name": perk.display_name, "text": perk.build_description(), "element": hero.data.element})
	blocks.append_array(extra)
	if blocks.is_empty():
		blocks.append(_block("No ability. Equip a skill to give it one.", element))
	return [blocks, merged]


## "hp/max" as shown: You count in points in a fight, so yours go back to HP.
static func hp_text(unit: BattleUnit) -> String:
	if unit.is_commander:
		return "%d/%d" % [PlayerHp.to_hp(unit.hp), PlayerHp.to_hp(unit.max_hp)]
	return "%d/%d" % [unit.hp, unit.max_hp]


## Hits per turn: "2", or with one decimal for a fraction ("2.4").
static func hits_text(hits: float) -> String:
	return str(snappedf(hits, 0.1)).trim_suffix(".0")


## What a stat is; for the skill power also where it comes from.
static func stat_tip(id: String, unit: BattleUnit) -> String:
	if unit.kit and id == "magic":
		return "MAGIC: what spells, heals and many SKILLs are calculated from"
	if unit.kit and id == "sword":
		return STAT_NAMES["attack"]
	if unit.kit and id == "armor":
		return STAT_NAMES["armor"]
	if id != "magic":
		return STAT_NAMES.get(id, "")
	return "Skill power: how hard its skills hit, heal and Block. " + unit.data.hero_class.power_source()


## [icon id, value] per stat. A hero: the six of HeroStatBlock first, the rest after them.
static func stat_rows(unit: BattleUnit, you: bool) -> Array:
	var block := str(BlockShields.yours(UnitToken.start_block(unit)) if unit.is_commander else UnitToken.start_block(unit))
	var rows: Array = []
	if you:
		# Without gear you don't attack; with it you reach the whole board.
		var fights := unit.attack > 0
		rows = [["heart", hp_text(unit)], ["block", block], ["sword", str(unit.attack) if fights else "-"],
			["speed", hits_text(unit.hits_per_turn()) if fights else "-"], ["range", "all" if fights else "-"],
			["crit", "%d%%" % unit.crit_chance]]
	else:
		var stats := HeroStatBlock.of_unit(unit)
		for key in HeroStatBlock.KEYS:
			rows.append([HeroStatBlock.ICONS[key], hp_text(unit) if key == &"hp" else HeroStatBlock.text(stats, key)])
		rows.append_array([["block", block], ["range", str(unit.attack_range)]])
	if unit.strength_total() != 0:
		rows.append(["up", str(unit.strength_total())])
	if you and rows.size() % 2 == 1:
		rows.append(["mana", str(maxi(roundi(float(unit.max_mana) / GameRules.CHARGE_PER_TURN), 1)) if unit.max_mana > 0 else "-"])
	return rows


## What an empty or locked gear slot says.
static func slot_caption(hero: CardInstance, index: int) -> String:
	if index < hero.item_slots():
		return "Empty"
	return "Act %d" % (index - RunState.rules.you_slots + 2) if hero.is_you else "Level %d" % (index + 1)


static func element_icon(element: CardData.Element, side: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(RulesText.ICON % CardData.element_name(element).to_lower())
	icon.texture_filter = UiKit.picture_filter(icon.texture, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(side, side)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
