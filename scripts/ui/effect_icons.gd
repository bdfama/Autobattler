class_name EffectIcons
extends RefCounted
## What a skill or reaction does as icons and numbers instead of a sentence: a list of parts
## {"icon": ui icon or "", "element": icon of that element, "text", "color", "who"}, drawn by
## `row`. The full sentence belongs in the tooltip.

const REACH := {
	HeroClassData.Reach.NEAREST: "", HeroClassData.Reach.SELF: "", HeroClassData.Reach.MARKED: "marked",
	HeroClassData.Reach.REAR: "rear", HeroClassData.Reach.LOWEST_HP: "weakest", HeroClassData.Reach.ADJACENT: "near",
	HeroClassData.Reach.LINE: "line", HeroClassData.Reach.CONE: "cone", HeroClassData.Reach.WIDE: "wide",
	HeroClassData.Reach.ALL_ENEMIES: "all", HeroClassData.Reach.WEAKEST_ALLY: "weakest",
	HeroClassData.Reach.SELF_AND_ADJACENT: "near", HeroClassData.Reach.ALL_ALLIES: "all",
}
const BUFF_ICONS := {
	HeroSkill.Buff.STRENGTH: "up", HeroSkill.Buff.REGEN: "heal", HeroSkill.Buff.BLOCK: "block",
	HeroSkill.Buff.THORNS: "status/thorns", HeroSkill.Buff.CRIT: "crit",
}

static func _part(icon: String, text: String, color: Color, who: String = "", element: int = -1) -> Dictionary:
	return {"icon": icon, "text": text, "color": color, "who": who, "element": element}


static func _status(status: int, text: String, who: String = "") -> Dictionary:
	var color := RulesText.readable(UnitToken.STATUS_COLORS.get(status, Color.GRAY))
	return _part("", "%s %s" % [text, BattleUnit.STATUS_NAMES[status]], color, who)


## A HeroSkill template of `unit`, with the numbers of HeroSkill.describe().
static func of_hero_skill(unit: UnitData, index: int, level: int) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var skill: Dictionary = HeroSkill.TEMPLATES[index]
	var hero_class := unit.hero_class
	var power := unit.skill_power_at(level)
	var share := HeroSkill.share_of(unit, index)
	var support: String = REACH[hero_class.support_reach]
	var status := HeroSkill.status_of(unit, index)
	if skill.has("damage"):
		parts.append(_part("", str(HeroSkill.damage(power, skill["damage"], share)), RulesText.ELEMENT_TEXT[unit.element],
			HeroSkill.SHAPE_TEXT[HeroSkill.shape_of(unit, index)], unit.element))
	if skill.has("status") and status != HeroSkill.NO_STATUS:
		parts.append(_status(status, str(HeroSkill.dot_stacks(power * skill["dot"] * share * share, status)) if HeroSkill.is_dot(status)
			else GameRules.duration_text(HeroSkill.status_turns(status, skill["status"], share))))
	if skill.has("sap"):
		parts.append(_status(BattleUnit.Status.WEAK, GameRules.duration_text(skill["sap"])))
	if BattleSim.hero_pairs and (skill.get("amplify", false) or skill.get("trigger", false)):
		parts.append(_part("", "reaction" + ("+" if skill.get("amplify", false) else ""), RulesText.VALUE))
	if skill.has("shield"):
		parts.append(_part("block", "1", RulesText.BLOCK, support))
	if skill.has("heal"):
		parts.append(_part("heal", str(HeroSkill.amount(power, skill["heal"], hero_class.support_share)), RulesText.HEAL, support))
	if skill.has("mana"):
		parts.append(_part("mana", GameRules.charge_text(GameRules.charge_share(skill["mana"])) + " sooner", RulesText.MANA))
	if skill.has("buff"):
		var buff := HeroSkill.buff_of(unit, index)
		var own: bool = skill["buff"] == "self"
		var amount := HeroSkill.buff_amount(buff, level, power, 1.0 if own else hero_class.support_share)
		var text := "+%d%%" % amount if buff == HeroSkill.Buff.CRIT else "+%d" % amount
		parts.append(_part(BUFF_ICONS[buff], text, RulesText.BLOCK if buff == HeroSkill.Buff.BLOCK else RulesText.VALUE,
			"" if own else support))
	if skill.has("cleanse") and status != HeroSkill.NO_STATUS and status != BattleUnit.Status.POISON:
		parts.append(_part("", "no %s" % BattleUnit.STATUS_NAMES[status], RulesText.HEAL))
	return parts


## A list of effects; damage takes `element`. Effects without a short form keep their own words.
static func of_effects(effects: Array, level: int, element: int) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for effect: Effect in effects:
		if effect == null:
			continue
		var who := ""
		if effect.target == Effect.Target.ALL_ENEMIES or effect.target == Effect.Target.ALL_ALLIES:
			who = "all"
		elif effect.target_suffix() != "":
			who = effect.target_suffix().trim_prefix(" to ").trim_prefix("your ")
		if effect is DamageEffect:
			var hits := " x%d" % effect.hits if effect.hits > 1 else ""
			parts.append(_part("", str(effect.get_amount(level - 1)) + hits, RulesText.ELEMENT_TEXT[element], who, element))
		elif effect is HealEffect:
			parts.append(_part("heal", str(effect.get_amount(level - 1)), RulesText.HEAL, who))
		elif effect is BlockEffect:
			parts.append(_part("block", "1", RulesText.BLOCK, who))
		elif effect is ApplyStatusEffect:
			var stacks: int = effect.get_stacks(level - 1)
			parts.append(_status(effect.status, GameRules.duration_text(effect.get_turns(level - 1)) if UnitToken.TIMED.has(effect.status)
				else str(stacks), who))
		else:
			parts.append(_part("", effect.describe(level - 1), UiKit.INK))
	return parts


## A skill card: what it casts, or for a passive what it adds.
static func of_skill_card(data: CardData, level: int) -> Array[Dictionary]:
	if not data.is_passive():
		return of_effects(data.effects, level, data.element)
	var parts: Array[Dictionary] = []
	for entry: Array in [["sword", data.bonus_attack, ""], ["heart", data.bonus_hp, ""], ["block", data.bonus_block, ""], ["speed", data.bonus_attacks, ""],
			["crit", data.bonus_crit, "%"], ["up", data.bonus_strength, ""]]:
		if entry[1] != 0:
			parts.append(_part(entry[0], ("+%s%s" if entry[1] > 0 else "%s%s") % [Effect.number(entry[1] * level), entry[2]], RulesText.VALUE))
	for entry: Array in [["sword", data.bonus_attack_per_level], ["magic", data.bonus_magic_per_level], ["heart", data.bonus_hp_per_level],
			["armor", data.bonus_defense_per_level]]:
		if entry[1] != 0:
			parts.append(_part(entry[0], "%+d x Lv" % CardData.gear_points(entry[1], level), RulesText.VALUE))
	if data.gear_rule != &"":
		parts.append(_part("up", "Special", RulesText.VALUE))
	if data.granted_card != null:
		parts.append(_part("", "%d× %s" % [data.granted_count, data.granted_card.display_name], RulesText.VALUE))
		parts.append_array(of_effects(data.granted_card.effects.slice(0, 2), level, data.granted_card.element))
	if data.bonus_thorns != 0:
		parts.append(_status(BattleUnit.Status.THORNS, str(data.bonus_thorns * level)))
	if not data.bonus_stats.is_empty():
		parts.append(_part("", StatModEffect.stat_text(data.gear_stats(level)), RulesText.VALUE))
	for part in of_effects(data.item_on_hit_effects, level, data.element):
		part["who"] = "per hit"
		parts.append(part)
	if data.every_n_attacks > 0:
		if data.nth_attack_damage != 0:
			parts.append(_part("", "+%d" % (data.nth_attack_damage * level), RulesText.ELEMENT_TEXT[data.element],
				"every %d hits" % data.every_n_attacks, data.element))
		if data.nth_attack_stun > 0.0:
			parts.append(_status(BattleUnit.Status.STUN, GameRules.duration_text(data.nth_attack_stun
				+ data.nth_attack_stun_per_level * (level - 1)), "every %d hits" % data.every_n_attacks))
	return parts


static func row(parts: Array[Dictionary], size: int = 15) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in parts.size():
		var part := parts[i]
		if i > 0:
			box.add_child(words("·", size, UiKit.MUTED))
		if part["element"] > CardData.Element.NEUTRAL:
			box.add_child(HeroPanel.element_icon(part["element"], 20))
		elif part["icon"] != "":
			box.add_child(UiKit.icon(part["icon"], 16))
		box.add_child(words(part["text"], size, part["color"], true))
		if part["who"] != "":
			box.add_child(words(part["who"], size, UiKit.MUTED))
	return box


static func words(text: String, size: int, color: Color, strong: bool = false) -> Label:
	var label := UiKit.label(text, size, color)
	if strong:
		label.add_theme_font_override("font", UiKit.heading_font())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
