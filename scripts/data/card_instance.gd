class_name CardInstance
extends RefCounted
## A card owned during a run: the card data plus its level and attached items.

## Every hero is Nature or Mech. Merging one of each makes a Hybrid.
enum Origin { NONE, NATURE, MECH, HYBRID }

static var _next_uid: int = 1

var uid: int
var data: CardData
var level: int = 1
## For heroes: equipped gear (items and skills share the same slots, see item_slots()).
var items: Array[CardInstance] = []
## The equipped gear that is a skill (read only, equip through `items`).
var skills: Array[CardInstance]:
	get:
		var list: Array[CardInstance] = []
		for item in items:
			if item.data.kind == CardData.Kind.SKILL:
				list.append(item)
		return list
## Perks picked on level-ups (heroes and items).
var perks: Array[PerkData] = []
## Heroes: fraction of max HP missing, carried between fights (0 = healthy).
## Campfires and wells heal it.
var wound: float = 0.0
## Heroes: scars from fights that ended at low HP (relic Veteran's Scar).
var scars: int = 0
var origin: Origin = Origin.NONE
## Heroes: picked skills per level and half, "2" or "2p" (part) -> Array[int] of HeroSkill indexes.
var skill_picks: Dictionary = {}
## Hybrid heroes and fused skills: the card that was merged into this one, and its level.
## A hybrid adds rules.hybrid_stat_share of that hero's stats plus its whole ability and
## passives; a fused skill does the work of both skills in one slot.
var part: CardData
var part_level: int = 1
## Gear: stuck on its holder since a fight started. Freed at some campfires and after each world.
var locked: bool = false
## Heroes: half hearts with you, 0 to BondData.LOVE. Only one hero per run gets above BondData.CLOSE.
var bond: int = 0
## Heroes: whose bond skill you share ("" = its own); a merge can bring in the love of the other half.
var bond_unit: StringName = &""
## Heroes of a class that does not place them: they only give their skill cards, and hold no gear.
var offstage: bool = false
## A class's own card (PlayerClassData.own_cards): it never merges.
var own_card: bool = false
## The player as a gear holder (RunState.you). Has `slots` gear slots and no unit.
var is_you: bool = false
var slots: int = 0
## The hero that brings this fight card (HeroMoveData); its level goes with that hero.
var hero: CardInstance


## The element this hero is hit as and counts as: a merged hero is neutral (its skills keep theirs).
func defense_element() -> int:
	return CardData.Element.NEUTRAL if part != null else int(data.element)


## A hero with its own CARDs, ULTIMATE and SKILLs (HeroMoveData).
func uses_kit() -> bool:
	return data != null and data.kind == CardData.Kind.HERO and not offstage and HeroMoveData.has_kit(data.unit)


## The SKILLs of its items; they count for the two it can have.
func item_moves() -> Array[HeroMoveData]:
	var list: Array[HeroMoveData] = []
	for item in items:
		for piece: CardData in [item.data, item.part]:
			if piece != null and piece.gear_skill != &"":
				list.append(HeroMoveData.by_id(piece.gear_skill))
	return list


## The SKILLs it chose at its levels.
func move_skills() -> Array[HeroMoveData]:
	var list: Array[HeroMoveData] = []
	for perk in perks:
		if perk.skill != &"" and HeroMoveData.by_id(perk.skill) != null:
			list.append(HeroMoveData.by_id(perk.skill))
	return list


## Everything it can do, in order: CARDs, ULTIMATE, SKILLs, PASSIVEs. {"title", "text" (with the sums), "element",
## "turns" (0 = no charge), "word" (what it is), "combo_type" (not for a PASSIVE), "glyph" (icon id)}.
## `upcoming`: also the CARDs still to choose and the ULTIMATE of the next levels, with that level in the word.
func kit_rows(upcoming := false) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stats := HeroStats.for_texts(self)
	var owned := hero_moves()
	var brings := owned
	if upcoming and part == null:
		# A CARD that was skipped does not come back; without any choice made all are still shown.
		brings = HeroMoveData.cards_of(data.unit, HeroMoveData.LEVELS).filter(func(m: HeroMoveData) -> bool:
			return owned.has(m) or m.slot > level or perks.is_empty())
	for move in brings:
		var word := "ULTIMATE · %d energy · once per fight" % move.cost if move.is_ultimate() else "CARD · %d energy" % move.cost
		var has := owned.has(move)
		rows.append({"title": move.display_name, "text": move.describe_with(stats), "turns": 0, "combo_type": move.combo_type,
			"element": part.unit.element if part != null and HeroMoveData.owns(part.unit, move) else data.unit.element,
			"word": word if has else "Level %d: %s" % [move.slot, word],
			"short": ("" if has else "level %d " % move.slot) + word.get_slice(" ·", 0), "glyph": "magic" if move.is_ultimate() else "sword"})
	for move: HeroMoveData in move_skills() + item_moves():
		rows.append({"title": move.display_name, "text": move.describe_with(stats), "turns": move.charge, "combo_type": move.combo_type,
			"element": move.element_for(data.unit.element), "word": "SKILL · free, every %s" % ("turn" if move.charge == 1 else "%d turns" % move.charge),
			"glyph": "skill"})
	for perk in perks:
		if perk.skill == &"" and perk.card == &"":
			rows.append({"title": perk.display_name, "text": perk.build_description(), "turns": 0, "element": data.unit.element,
				"word": "PASSIVE", "glyph": "up"})
	return rows


## The CARDs it chose (perks) and, from the last level on, the ULTIMATE; a merged hero has those of both.
func hero_moves() -> Array[HeroMoveData]:
	var list: Array[HeroMoveData] = []
	var chosen := perks.map(func(p: PerkData) -> StringName: return p.card)
	for unit: UnitData in [data.unit, part.unit if part != null else null]:
		for move in HeroMoveData.cards_of(unit, level):
			if move.is_ultimate() or chosen.has(move.id):
				list.append(move)
	return list


const DETONATE_KEY := "d" ## In skill_picks.


func _init(p_data: CardData = null, p_level: int = 1) -> void:
	uid = _next_uid
	_next_uid += 1
	data = p_data
	level = p_level


func get_cost() -> int:
	return maxi(data.cost + perk_bonus(&"spell_cost"), 0)


## Level of the effects: the card level plus spell perks.
func effect_level() -> int:
	return level + perk_bonus(&"spell_levels")


func get_display_name() -> String:
	if is_you:
		return PlayerClassData.you_name()
	# A combo is as strong as its weakest half.
	var shown_level := mini(level, part_level) if fused_combo() != null else level
	return base_name() + (" Lv%d" % shown_level if shown_level > 1 else "")


## The name without the level; a fused skill has its combo's name or both names.
func base_name() -> String:
	var combo := fused_combo()
	if combo != null:
		return combo.display_name
	if part != null and data.kind == CardData.Kind.SKILL:
		return data.display_name + " + " + part.display_name
	return data.display_name


## The combo a fused skill casts: two active skills of different elements. Null otherwise, and
## always while hero pairs are off (GameRules.hero_element_pairs).
func fused_combo() -> SkillComboData:
	if not BattleSim.hero_pairs or part == null or data.kind != CardData.Kind.SKILL or data.is_passive() or part.is_passive():
		return null
	if data.element == part.element:
		return null
	for combo: SkillComboData in BattleSim.combos:
		if combo.matches(data.element, part.element):
			return combo
	return null


## The bond skill you share with this hero, or null.
func bond_skill() -> BondData:
	if bond < BondData.LOVE or data == null or data.unit == null:
		return null
	return BondData.by_id(bond_unit if bond_unit != &"" else data.unit.id)


func origin_name() -> String:
	return "Hybrid" if origin == Origin.HYBRID else String(Origin.keys()[origin]).capitalize()


func get_description() -> String:
	if is_you:
		return ""
	if part == null:
		return data.build_description(effect_level()) + perk_text()
	if data.kind == CardData.Kind.HERO:
		return _hybrid_text() + perk_text()
	return _fused_text() + perk_text()


## A hybrid does both heroes' abilities and on-hit passives.
func _hybrid_text() -> String:
	if data.unit != null and data.unit.hero_class != null:
		return "\n".join(skill_lines())
	var lines: PackedStringArray = [data.build_description(level)]
	# Generated hero texts hold no ability, custom descriptions do.
	if data.description == "" and data.unit != null and data.unit.has_ability():
		lines.append(data.unit.ability_text(level))
	if part.description != "" or part.unit == null:
		lines.append(part.build_description(part_level))
	else:
		if part.unit.has_ability():
			lines.append(part.unit.ability_text(part_level))
		for effect in part.unit.on_hit_effects:
			if effect != null:
				lines.append("On hit: " + effect.describe(0))
	return "\n".join(lines)


## Two active skills of different elements read as their combo, others as both texts.
func _fused_text() -> String:
	var combo := fused_combo()
	if combo != null:
		return "%s: %s. %s\n%s + %s" % [GameRules.after_text(1), combo.display_name, combo.build_description(mini(effect_level(), part_level)),
			data.display_name, part.display_name]
	return data.build_description(effect_level()) + "\n" + part.build_description(part_level)


## "\nPerk: ..." lines for every picked perk, or "".
func perk_text() -> String:
	var text := ""
	if uses_kit():
		return text # In skill_lines() already.
	for perk in perks:
		text += "\n%s: %s" % [perk.display_name, perk.build_description()]
	return text


## Sum of a run bonus field (gold_per_win, draw_bonus, energy_bonus) over the perks.
func perk_bonus(field: StringName) -> int:
	var total := 0
	for perk in perks:
		total += int(perk.get(field))
	return total


func _picks_key(of_part: bool) -> String:
	return "%d%s" % [level, "p" if of_part else ""]


## Whether one of its skills is a Detonate you choose: from HeroSkill.DETONATE_LEVEL and when merged.
func has_detonate() -> bool:
	if data == null or data.unit == null or data.unit.hero_class == null:
		return false
	return level >= HeroSkill.DETONATE_LEVEL or (part != null and part.unit != null)


## HeroSkill index of the Detonate. The choice stays when the hero levels up.
func detonate_skill() -> int:
	var stored: Array = skill_picks.get(DETONATE_KEY, [])
	return int(stored[0]) if not stored.is_empty() and int(stored[0]) in HeroSkill.DETONATES else HeroSkill.default_detonate(level)


func pick_detonate(index: int) -> void:
	if index in HeroSkill.DETONATES:
		skill_picks[DETONATE_KEY] = [index] as Array[int]


## The skills to choose from next to the Detonate: own ones, or those of the merged-in hero.
func skill_choices(of_part: bool) -> Array[int]:
	var list := HeroSkill.choices(level)
	if not of_part and has_detonate():
		list.erase(detonate_skill())
	return list


## Own skills next to the Detonate. It takes one of the places from level 3; below that a merged
## hero gets it on top.
func own_picks() -> int:
	return HeroSkill.PICKS - (1 if level >= HeroSkill.DETONATE_LEVEL else 0)


## HeroSkill indexes this hero uses at its level: its own (the Detonate first) or those of the
## merged-in hero, which count as the same level: all of them, without those you clicked away.
func active_skills(of_part: bool) -> Array[int]:
	var source := part if of_part else data
	var list: Array[int] = []
	if source == null or source.unit == null or source.unit.hero_class == null:
		return list
	var choices := skill_choices(of_part)
	var stored: Array = skill_picks.get(_picks_key(of_part), choices if of_part else HeroSkill.default_picks(level))
	list.assign(stored.filter(func(i: int) -> bool: return choices.has(i)))
	if of_part:
		return list
	list = list.slice(-own_picks())
	for index in choices: # A place the Detonate left.
		if list.size() < own_picks() and not list.has(index):
			list.append(index)
	if has_detonate():
		list.push_front(detonate_skill())
	return list


## The active skills of a class hero and those from the hero merged into it, after the fusion
## skill of a merged hero, which is cast first.
func skill_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	if uses_kit():
		for row in kit_rows():
			lines.append("%s: %s" % [row["title"], row["text"]])
		return lines
	var fusion := FusionSkillData.of(data.unit) if part != null else null
	if fusion != null:
		lines.append("%s: %s" % [fusion.display_name, fusion.describe(data.unit, level)])
	lines.append_array(data.unit.skill_lines(level, active_skills(false)))
	if part != null and part.unit != null and part.unit.hero_class != null:
		lines.append("Merged with %s (%s):" % [part.display_name, CardData.element_name(part.element)])
		lines.append_array(part.unit.skill_lines(level, active_skills(true)))
	return lines


## Own skills: swaps one in, the oldest pick makes room; used ones can't be switched off. Skills of
## the merged-in hero go on and off.
func pick_skill(index: int, of_part: bool) -> void:
	if not skill_choices(of_part).has(index):
		return
	var list := active_skills(of_part)
	if of_part:
		if list.has(index):
			list.erase(index)
		else:
			list.append(index)
			list.sort()
	else:
		if list.has(index):
			return
		if has_detonate():
			list.pop_front()
		list.append(index)
		list = list.slice(-own_picks())
	skill_picks[_picks_key(of_part)] = list


## Gear slots of a hero (items and skills): one per level.
func item_slots() -> int:
	if is_you:
		return slots
	return level if data.kind == CardData.Kind.HERO and not offstage and not data.is_totem() else 0


func has_free_item_slot() -> bool:
	return items.size() < item_slots()
