class_name HeroSkill
extends RefCounted
## The skills of heroes that have a HeroClassData. All heroes share these 16 templates; the
## class decides whom they reach and how hard they hit, the hero adds its element, names,
## statuses and buff stats (UnitData.skill_*).

enum Buff {
	STRENGTH = 0, REGEN = 1, BLOCK = 2, THORNS = 3, CRIT = 4,
}

const DAMAGE_FACTOR := 3.0

const BUFF_NAMES := {
	Buff.STRENGTH: "Strength", Buff.REGEN: "Regen", Buff.BLOCK: "Block", Buff.THORNS: "Thorns", Buff.CRIT: "Crit",
}
## Points of Strength and percent of Crit at level 1; +25% of it per level.
## Regen and Thorns scale with skill power instead, Block is a count (buff_amount).
const BUFF_AMOUNTS := {Buff.STRENGTH: 24, Buff.REGEN: 0, Buff.BLOCK: 0, Buff.THORNS: 0, Buff.CRIT: 20}
## Regen: share of the skill power that the buff is worth.
const BUFF_POWER := 0.5
## Skill power per point of Thorns.
const THORNS_POWER := 5.0
const BUFF_TURNS := 2
## Stun from a hero skill always lasts this long, whatever the template says.
const STUN_TURNS := 0.5
const NO_STATUS := -1

## Skills per level: 3, 3, 5, 5. A hero uses PICKS of those of its current level.
const PICKS := 3
## From this level on, and in every merged hero, one of the skills is a Detonate of your choice
## (DETONATES, also those of other levels).
const DETONATE_LEVEL := 3
const FIRST_INDEX: Array[int] = [0, 3, 6, 11]
const COUNTS: Array[int] = [3, 3, 5, 5]
const DEFAULT_PICKS: Array = [[0, 1, 2], [3, 4, 5], [6, 9, 10], [11, 12, 14]]

## damage: power on enemies in the skill's shape ("area": the larger version of it).
## status: turns of Weak, Shock and Silence (Stun: STUN_TURNS), or `dot` power for Burn and Poison.
## shield: Block for the support reach (+1 from level 3). heal: power on the support reach. mana: for the support reach. buff: "self" or
## "allies" (support reach). sap: turns of Weak for the target. trigger: sets off a mark
## without cooldown. amplify: that reaction at full strength. cleanse: all heroes lose the status.
const TEMPLATES: Array[Dictionary] = [
	{"damage": 2.0},
	{"damage": 0.7, "status": 1, "dot": 1.4},
	{"buff": "self", "shield": 2},
	{"damage": 1.6, "status": 1, "dot": 0.8},
	{"shield": 2},
	{"heal": 0.9, "mana": 12},
	{"damage": 3.0, "trigger": true},
	{"damage": 0.8, "status": 1, "dot": 1.5, "buff": "self"},
	{"damage": 1.9, "sap": 2},
	{"damage": 0.8, "status": 1, "dot": 0.6, "heal": 1.6},
	{"damage": 1.9, "area": true, "status": 1, "dot": 0.7},
	{"damage": 3.6, "trigger": true, "amplify": true},
	{"shield": 1, "buff": "allies"},
	{"damage": 1.9, "status": 1, "dot": 1.2},
	{"damage": 2.1, "area": true, "status": 1, "dot": 0.8},
	{"heal": 1.6, "mana": 15, "cleanse": true},
]

## Skill slots that are not Chain cards: shields and buffs are Bridges, the heaviest hits of
## tier 3 and 4 are Detonates.
const BRIDGES: Array[int] = [2, 4, 12]
const DETONATES: Array[int] = [6, 11, 14]
## Heavy skills that charge two turns: the Detonates and the large "area" hits.
const HEAVY: Array[int] = [6, 10, 11, 14]

## Damaging skills per shape: radius in cells and share of the power each target gets,
## as [normal, "area"]. Row and column: half thickness. Cone: length (BattleSim makes it
## longer when the nearest enemy is further). Shapes that reach more get a lower share.
const SHAPE_STATS := {
	CardData.AimShape.CIRCLE: {"radius": [1.5, 2.3], "share": [0.6, 0.5]},
	CardData.AimShape.ROW: {"radius": [0.4, 1.0], "share": [0.65, 0.5]},
	CardData.AimShape.COLUMN: {"radius": [0.4, 1.0], "share": [0.85, 0.65]},
	CardData.AimShape.CONE: {"radius": [3.5, 5.0], "share": [0.65, 0.55]},
}
const SHAPE_TEXT := {
	CardData.AimShape.CIRCLE: "circle", CardData.AimShape.ROW: "row",
	CardData.AimShape.COLUMN: "column", CardData.AimShape.CONE: "cone",
}


static func _buff_share(unit: UnitData, index: int) -> float:
	return unit.hero_class.support_share if TEMPLATES[index]["buff"] == "allies" else 1.0


## Turns skill `index` needs to charge.
static func charge_turns(index: int) -> int:
	return 2 if index in HEAVY else 1


## The shape of damaging skill `index`: the class's shapes in turn over the damaging templates.
static func shape_of(unit: UnitData, index: int) -> CardData.AimShape:
	var position := 0
	for i in index:
		position += int(TEMPLATES[i].has("damage"))
	var shapes := unit.hero_class.shapes
	return shapes[position % shapes.size()]


static func combo_type(index: int) -> CardData.ComboType:
	if index in BRIDGES:
		return CardData.ComboType.BRIDGE
	return CardData.ComboType.DETONATE if index in DETONATES else CardData.ComboType.CHAIN


static func radius_of(unit: UnitData, index: int) -> float:
	var shape := shape_of(unit, index)
	var radius: float = SHAPE_STATS[shape]["radius"][int(TEMPLATES[index].get("area", false))]
	return radius * unit.hero_class.circle_scale if shape == CardData.AimShape.CIRCLE else radius


## Part of the power each enemy gets from damaging skill `index`.
static func share_of(unit: UnitData, index: int) -> float:
	if not TEMPLATES[index].has("damage"):
		return 1.0
	return SHAPE_STATS[shape_of(unit, index)]["share"][int(TEMPLATES[index].get("area", false))]


## Indexes of the skills a hero can choose from at this level.
static func choices(level: int) -> Array[int]:
	var tier := clampi(level, 1, FIRST_INDEX.size()) - 1
	var list: Array[int] = []
	for i in COUNTS[tier]:
		list.append(FIRST_INDEX[tier] + i)
	return list


static func default_picks(level: int) -> Array[int]:
	var list: Array[int] = []
	list.assign(DEFAULT_PICKS[clampi(level, 1, DEFAULT_PICKS.size()) - 1])
	return list


## The Detonate a hero has when you chose none.
static func default_detonate(level: int) -> int:
	return DETONATES[1] if level >= 4 else DETONATES[0]


## Block of the shield of skill `index`.
static func shield_count(hero_class: HeroClassData, index: int, level: int) -> int:
	return int(TEMPLATES[index]["shield"]) + hero_class.skill_block + (1 if level >= 3 else 0)


## Points (Crit: percent) of a buff. `share` is the part of the power each target gets.
static func buff_amount(buff: Buff, level: int, power: float = 0.0, share: float = 1.0) -> int:
	match buff:
		Buff.BLOCK:
			return 2 if level >= 3 else 1
		Buff.REGEN:
			return dot_stacks(power * BUFF_POWER * share, BattleUnit.Status.REGEN)
		Buff.THORNS:
			return maxi(int(round(power * share / THORNS_POWER)), 1)
	return int(round(BUFF_AMOUNTS.get(buff, 0) * (1.0 + 0.25 * (level - 1))))


## "+24 Strength", "+20% Crit", "60 Block".
static func buff_text(buff: Buff, value: int) -> String:
	match buff:
		Buff.STRENGTH:
			return "%+d Strength" % value
		Buff.CRIT:
			return "%+d%% Crit" % value
	return "%d %s" % [value, BUFF_NAMES.get(buff, "")]


## The skill's status of a hero, NO_STATUS when it has none that exists.
static func status_of(unit: UnitData, index: int) -> int:
	var status := unit.skill_statuses[index]
	return status if BattleUnit.STATUS_NAMES.has(status) else NO_STATUS


## The buff of skill `index`.
static func buff_of(unit: UnitData, index: int) -> Buff:
	var value := unit.skill_buffs[index]
	return (value if BUFF_NAMES.has(value) else Buff.CRIT) as Buff


## Turns the status of a skill lasts on each target.
static func status_turns(status: int, turns: int, share: float) -> float:
	return STUN_TURNS if status == BattleUnit.Status.STUN else float(control_turns(turns, share))


## What BattleSim.add_status() takes for it.
static func status_stacks(status: int, turns: int, share: float) -> int:
	var length := status_turns(status, turns, share)
	return GameRules.stun_units(length) if status == BattleUnit.Status.STUN else int(length)


static func is_dot(status: int) -> bool:
	return status == BattleUnit.Status.BURN or status == BattleUnit.Status.POISON


## Poison and Burn add up over casts, so skills that reach many (low share) give far less.
## Points of Burn, Poison or Regen that together do about `damage`. Burn works once; n points
## of the others do n + (n-1) + ... + 1 times their power.
static func dot_stacks(damage: float, status: int) -> int:
	if status == BattleUnit.Status.BURN:
		return maxi(int(round(damage / BattleUnit.BURN_POWER)), 1)
	var per_point := BattleUnit.REGEN_POWER if status == BattleUnit.Status.REGEN else BattleUnit.POISON_POWER
	return maxi(int(round((sqrt(8.0 * damage / per_point + 1.0) - 1.0) / 2.0)), 1)


## Weak, Shock and Silence last shorter on skills that reach many, never under a turn.
static func control_turns(turns: int, share: float) -> int:
	return maxi(int(round(turns * share)), 1)


## Stacks of a status that stays, like Thorns.
static func stacks(power: float, factor: float) -> int:
	return maxi(int(round(power * factor / BattleUnit.THORNS_POWER)), 1)


## Damage of a hero skill on each enemy it reaches. A skill comes once a turn or less, so it must
## take a visible part of a health bar, well above a basic attack.
static func damage(power: float, factor: float, share: float) -> int:
	return roundi(exact_damage(power, factor, share))


## Unrounded, for the hit itself.
static func exact_damage(power: float, factor: float, share: float) -> float:
	return maxf(power * factor * DAMAGE_FACTOR * share, 1.0)


static func amount(power: float, factor: float, share: float) -> int:
	return maxi(int(round(power * factor * share)), 1)


## The same in a few words, for the small card front: "16 damage, 3 Burn".
static func describe_short(unit: UnitData, index: int, level: int, power: float) -> String:
	var skill := TEMPLATES[index]
	var hero_class := unit.hero_class
	var share := share_of(unit, index)
	var status := status_of(unit, index)
	var parts: PackedStringArray = []
	if skill.has("damage"):
		parts.append("%d damage in a %s" % [damage(power, skill["damage"], share), SHAPE_TEXT[shape_of(unit, index)]])
	if skill.has("status") and status != NO_STATUS:
		parts.append("%d %s" % [dot_stacks(power * skill["dot"] * share * share, status), BattleUnit.STATUS_NAMES[status]] if is_dot(status) else "%s for %s" % [BattleUnit.STATUS_NAMES[status], GameRules.duration_text(status_turns(status, skill["status"], share))])
	if skill.has("shield"):
		parts.append("%d Block" % shield_count(hero_class, index, level))
	if skill.has("heal"):
		parts.append("heal %d" % amount(power, skill["heal"], hero_class.support_share))
	if skill.has("buff"):
		var buff := buff_of(unit, index)
		parts.append(buff_text(buff, buff_amount(buff, level, power, _buff_share(unit, index))))
	return ", ".join(parts)


## What skill `index` of `unit` does, e.g. "Deal 16 Fire damage to the front enemy."
static func describe(unit: UnitData, index: int, level: int, power: float) -> String:
	var skill := TEMPLATES[index]
	var hero_class := unit.hero_class
	var parts: PackedStringArray = []
	var share := share_of(unit, index)
	var status := status_of(unit, index)
	if skill.has("damage"):
		parts.append("Deal %d %s damage to enemies in a %s" % [damage(power, skill["damage"], share), CardData.element_name(unit.element), SHAPE_TEXT[shape_of(unit, index)]])
	if skill.has("status") and status != NO_STATUS:
		if is_dot(status):
			parts.append("Apply %d %s" % [dot_stacks(power * skill["dot"] * share * share, status), BattleUnit.STATUS_NAMES[status]])
		else:
			parts.append("%s for %s" % [BattleUnit.STATUS_NAMES[status], GameRules.duration_text(status_turns(status, skill["status"], share))])
	if skill.has("sap"):
		parts.append("Weak for %s" % GameRules.duration_text(skill["sap"]))
	if not BattleSim.hero_pairs:
		pass # Heroes set off no reactions.
	elif skill.get("amplify", false):
		parts.append("Sets off its mark at full strength")
	elif skill.get("trigger", false):
		parts.append("Always sets off its mark")
	var support: String = HeroClassData.REACH_TEXT[hero_class.support_reach]
	if skill.has("shield"):
		parts.append("Give %d Block to %s" % [shield_count(hero_class, index, level), support])
	if skill.has("heal"):
		parts.append("Heal %d on %s" % [amount(power, skill["heal"], hero_class.support_share), support])
	if skill.has("mana"):
		parts.append("The others are %s closer to their next skill" % GameRules.charge_text(GameRules.charge_share(skill["mana"])))
	if skill.has("buff"):
		var buff := buff_of(unit, index)
		var text := "%s %s" % ["Gain" if skill["buff"] == "self" else "They get",
			buff_text(buff, buff_amount(buff, level, power, _buff_share(unit, index)))]
		# Block and Regen are used up, the others wear off.
		if not buff in [Buff.BLOCK, Buff.REGEN]:
			text += " for %s" % GameRules.duration_text(BUFF_TURNS)
		parts.append(text)
	if skill.has("cleanse") and status != NO_STATUS:
		parts.append("Cleanses %s" % BattleUnit.STATUS_NAMES[status])
	return ". ".join(parts) + "."
