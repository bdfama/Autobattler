class_name StatModEffect
extends Effect
## Changes stats for a while; negative amounts are debuffs. The same card again renews
## its change, different cards add up.

## ALWAYS, or only in the opening (BattleSim.OPENING_SECONDS) or after it.
enum When { ALWAYS, OPENING, LATE }

## On/off keys: the amount does not grow with level.
const FLAGS: Array[String] = ["undying", "unstoppable", "rootproof", "endless_burn"]
## Keys where a positive amount is bad for the unit.
const BAD_WHEN_POSITIVE: Array[String] = ["taken", "miss", "endless_burn"]
const WORDS := {
	"attack": "%s%% attack", "magic": "%s%% magic damage", "armor": "%s armor", "magic_resist": "%s magic resist",
	"crit": "%s%% crit chance", "resist": "%s elemental resist",
	"dealt": "%s%% damage", "taken": "%s%% damage taken",
	"crit_damage": "%s%% crit damage", "healed": "%s%% healing received", "lifesteal": "%s%% lifesteal",
	"dodge": "%s%% dodge", "miss": "%s%% miss chance", "reaction": "%s%% reaction damage",
}

## Key -> amount, see scripts/battle/CLAUDE.md.
@export var stats: Dictionary = {}
## 0 = the rest of the fight.
@export var seconds: float = 0.0
@export var seconds_per_level: float = 1.0
## Each level adds this share of the amounts.
@export var growth: float = 0.27
@export var when: When = When.ALWAYS


static func is_harmful(stat: String, amount: float) -> bool:
	return amount > 0.0 if stat in BAD_WHEN_POSITIVE else amount < 0.0


func get_stats(level: int) -> Dictionary:
	var out := {}
	for key in stats:
		var stat := String(key)
		var value := float(stats[key])
		if not stat in FLAGS:
			value *= 1.0 + growth * level
			match stat:
				"speed":
					value = _attacks_step(float(stats[key]), value)
				"regen":
					value = snappedf(value, 0.1)
				_:
					value = roundf(value)
		out[stat] = value
	return out


## Attacks per turn grow in halves (quarters for small amounts) and never reach 0.
static func _attacks_step(base: float, grown: float) -> float:
	var step := 0.5 if absf(base) >= 0.5 else 0.25
	return signf(base) * maxf(absf(snappedf(grown, step)), step)


func get_seconds(level: int) -> float:
	return seconds + seconds_per_level * level if seconds > 0.0 else 0.0


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.add_mod(t, sim.mod_key(self), get_stats(level), get_seconds(level), when)


## Short text for one set of amounts, also used by the "buff" event.
static func stat_text(amounts: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in amounts:
		parts.append(_stat_word(stat, amounts[stat]))
	return ", ".join(parts)


static func _stat_word(stat: String, value: float) -> String:
	match stat:
		"undying":
			return "can't drop below 1 HP"
		"unstoppable":
			return "immune to stun, root, silence and disarm"
		"rootproof":
			return "immune to root"
		"endless_burn":
			return "Burn that does not wear off"
		"speed":
			return GameRules.attacks_text(value)
		"burn_attackers":
			return "%s Burn on whoever hits" % number(value)
		"mana":
			return "%s%% %s skills" % [number(absf(value)), "faster" if value > 0.0 else "slower"]
		"regen":
			return "%s%% HP regen per turn" % number(value * GameRules.TURN_SECONDS)
	var signed := ("+" if value > 0.0 else "") + number(value)
	if stat.begins_with("resist:"):
		return "%s %s resist" % [signed, CardData.element_name(int(stat.get_slice(":", 1)))]
	if stat.begins_with("dealt:"):
		return "%s%% %s damage" % [signed, CardData.element_name(int(stat.get_slice(":", 1)))]
	var word: String = WORDS.get(stat, "%s " + stat)
	return word % (number(value) if stat in ["lifesteal", "dodge", "miss"] else signed)


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var amounts := get_stats(level)
	var gains: PackedStringArray = []
	var states: PackedStringArray = []
	var one := not is_plural()
	for stat: String in amounts:
		match stat:
			"undying":
				states.append("can't drop below 1 HP")
			"unstoppable":
				states.append("can't be stunned, rooted, silenced or disarmed")
			"rootproof":
				states.append("can't be rooted")
			"endless_burn":
				states.append("%s Burn" % ("keeps its" if one else "keep their"))
			_:
				gains.append(_stat_word(stat, amounts[stat]))
	var clauses: PackedStringArray = []
	if not gains.is_empty():
		clauses.append("%s %s" % ["gets" if one else "get", _join(gains)])
	clauses.append_array(states)
	var text := sentence(noun(circle)) + " " + _join(clauses)
	if seconds > 0.0:
		text += " for %s" % GameRules.duration_text(get_seconds(level))
	else:
		text += " for the fight"
	if when == When.OPENING:
		text += " (first %s only)" % GameRules.turns_text(BattleSim.OPENING_SECONDS)
	elif when == When.LATE:
		text += " (after %s)" % GameRules.turns_text(BattleSim.OPENING_SECONDS)
	return text


static func _join(parts: PackedStringArray) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[-1]
