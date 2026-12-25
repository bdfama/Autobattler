class_name HeroStatBlock
extends RefCounted
## The six stats of a hero, the same names in the same order on every screen. Values come from
## HeroStats.of() (cards, popups) or from a unit of a sim (of_unit: relics and buffs included).

const KEYS: Array[StringName] = [&"hp", &"attack", &"magic", &"defense", &"crit", &"attacks"]
const LABELS := {&"hp": "HP", &"attack": "ATTACK", &"magic": "MAGIC", &"defense": "DEF", &"crit": "CRIT", &"attacks": "APT"}
const ICONS := {&"hp": "heart", &"attack": "sword", &"magic": "magic", &"defense": "armor", &"crit": "crit", &"attacks": "speed"}
const APT_TIP := "APT: attacks per turn. A step costs one attack"
const TIPS := {
	&"hp": "HP: how much damage it takes before it falls",
	&"attack": "ATTACK: basic attacks and CARDs",
	&"magic": "MAGIC: what spells, heals and many SKILLs are calculated from",
	&"defense": "DEF: each point takes 1% off basic attacks, at most 60%",
	&"crit": "CRIT: chance that an attack, CARD or SKILL deals more damage",
	&"attacks": APT_TIP,
}


static func of_unit(unit: BattleUnit) -> Dictionary:
	var magic := unit.skill_magic
	if not unit.kit and unit.data != null and unit.data.hero_class != null:
		magic = roundi(unit.total_skill_power(RunState.rules)) # Its skills run on Skill power.
	return {&"hp": unit.max_hp, &"attack": unit.attack, &"magic": magic, &"defense": unit.skill_armor,
		&"crit": unit.crit_chance, &"attacks": unit.hits_per_turn()}


static func text(stats: Dictionary, key: StringName) -> String:
	if key == &"crit":
		return "%d%%" % int(stats[key])
	if key == &"attacks":
		return HeroPanel.hits_text(stats[key])
	return str(int(stats[key]))


## [label, value] per stat.
static func rows(stats: Dictionary) -> Array:
	return KEYS.map(func(key: StringName) -> Array: return [LABELS[key], text(stats, key)])


## One "Stat_<key>" per stat, with its name (or only its icon) and the value. `shown` replaces values.
static func grid(stats: Dictionary, columns: int, font_size: int, words: bool = true, shown: Dictionary = {}) -> GridContainer:
	var made := GridContainer.new()
	made.name = "StatBlock"
	made.columns = columns
	made.add_theme_constant_override("h_separation", 14 if words else 8)
	made.add_theme_constant_override("v_separation", 0)
	made.mouse_filter = Control.MOUSE_FILTER_PASS
	for key in KEYS:
		var cell := HBoxContainer.new()
		cell.name = "Stat_%s" % key
		cell.add_theme_constant_override("separation", 4)
		cell.tooltip_text = TIPS[key]
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var title: Control = UiKit.label(LABELS[key], font_size, UiKit.MUTED) if words else UiKit.icon(ICONS[key], 16)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(title)
		var value := UiKit.label(shown.get(key, text(stats, key)), font_size, UiKit.INK)
		value.name = "Value"
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(value)
		made.add_child(cell)
	return made
