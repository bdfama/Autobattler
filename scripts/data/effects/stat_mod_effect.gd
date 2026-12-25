class_name StatModEffect
extends Effect
## Changes stats for a while; negative amounts are debuffs. The same card again renews
## its change, different cards add up.

## ALWAYS, or only in the opening (BattleSim.OPENING_TURNS) or after it.
enum When { ALWAYS, OPENING, LATE }

## On/off keys: the amount does not grow with level.
const FLAGS: Array[String] = ["undying", "unstoppable", "endless_burn", "no_heal"]
## Keys where a positive amount is bad for the unit.
const BAD_WHEN_POSITIVE: Array[String] = ["taken", "hurt", "miss", "endless_burn", "no_heal"]
const WORDS := {
	"strength": "%s Strength", "crit": "%s%% Crit", "taken": "%s%% damage taken",
	"crit_damage": "%s%% Crit damage", "healed": "%s%% healing received", "lifesteal": "%s%% lifesteal",
	"dodge": "%s%% dodge", "miss": "%s%% miss chance", "reaction_hit": "%s damage on reactions",
	"extra_heal": "%s HP from every heal",
}

## Key -> amount, see scripts/battle/CLAUDE.md.
@export var stats: Dictionary = {}
## 0 = the rest of the fight.
@export var turns: float = 0.0
@export var turns_per_level: float = 0.2
## Each level adds this share of the amounts.
@export var growth: float = 0.27
@export var when: When = When.ALWAYS


static func is_harmful(stat: String, amount: float) -> bool:
	return amount > 0.0 if stat in BAD_WHEN_POSITIVE else amount < 0.0


func covers_player() -> bool:
	return float(stats.get("taken", 0.0)) < 0.0 or float(stats.get("hurt", 0.0)) < 0.0 \
		or float(stats.get("dodge", 0.0)) > 0.0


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


## Whole turns at this level; 0 = the rest of the fight.
func get_turns(level: int) -> float:
	return maxf(roundf(turns + turns_per_level * level), 1.0) if turns > 0.0 else 0.0


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		var amounts := get_stats(level)
		if source.team == BattleSim.Team.PLAYER:
			FlatHits.grow(amounts, sim.card_power)
		sim.add_mod(t, sim.mod_key(self), amounts, get_turns(level), when)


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
			return "immune to Stun"
		"endless_burn":
			return "Burn that does not wear off"
		"speed":
			return GameRules.attacks_text(value)
		"burn_attackers":
			return "%s Burn on whoever hits" % number(value)
		"mana":
			return "%s%% %s skills" % [number(absf(value)), "faster" if value > 0.0 else "slower"]
		"regen":
			return "%s%% of max HP healed per turn" % number(value)
		"hurt", "mend", "leech":
			return _own_verb(stat, value, false)
		"no_heal":
			return "can't be healed"
	var signed := ("+" if value > 0.0 else "") + number(value)
	if stat == "hit":
		return "%s damage on every hit" % signed
	if stat.begins_with("hit:"):
		return "%s %s damage on every hit" % [signed, CardData.element_name(int(stat.get_slice(":", 1)))]
	var word: String = WORDS.get(stat, "%s " + stat)
	return word % (number(value) if stat in ["lifesteal", "dodge", "miss"] else signed)


## "takes 3 less damage from every hit", "heals 6 HP at the end of each turn".
static func _own_verb(stat: String, value: float, plural: bool) -> String:
	var verb := ("take" if stat == "hurt" else "heal") + ("" if plural else "s")
	if stat == "leech":
		return "%s %s HP with every hit" % [verb, number(value)]
	if stat == "mend":
		return "%s %s HP at the end of each turn" % [verb, number(value)]
	return "%s %s %s damage from every hit" % [verb, number(absf(value)), "more" if value > 0.0 else "less"]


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
				states.append("can't be Stunned")
			"endless_burn":
				states.append("%s Burn" % ("keeps its" if one else "keep their"))
			"hurt", "mend", "leech":
				var value: float = amounts[stat]
				if target == Target.YOU or (player_text and target == Target.SELF): # Shown in HP.
					value = signf(value) * PlayerHp.to_hp(roundi(absf(value)))
				states.append(_own_verb(stat, value, not one or target == Target.YOU))
			"no_heal":
				states.append("can't be healed")
			_:
				gains.append(_stat_word(stat, amounts[stat]))
	var clauses: PackedStringArray = []
	if not gains.is_empty():
		clauses.append("%s %s" % ["gets" if one and target != Target.YOU else "get", join_words(gains)])
	clauses.append_array(states)
	var text := sentence(noun(circle)) + " " + join_words(clauses)
	if turns > 0.0:
		text += " for %s" % GameRules.duration_text(get_turns(level))
	else:
		text += " for the fight"
	if when == When.OPENING:
		text += " (first %s only)" % GameRules.turns_text(BattleSim.OPENING_TURNS)
	elif when == When.LATE:
		text += " (after %s)" % GameRules.turns_text(BattleSim.OPENING_TURNS)
	return text


static func join_words(parts: PackedStringArray) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[-1]
