class_name HeroMoveData
extends FusionSkillData
## Something a hero of David can do (data/hero_moves/<id>.tres): one of its two CARDs, its ULTIMATE,
## or a SKILL of its class. The numbers are times a stat of the hero, so the sum can be shown.
## The rules are in scripts/battle/hero_moves.gd and the files it lists (*_moves.gd), those of the older ones in the FusionSets.

const MOVES := "res://data/hero_moves"
const ATTACK := &"attack"
const MAGIC := &"magic"
const DEFENSE := &"defense"
const LEVELS := 3 ## A hero stops growing here.
const MAX_SKILLS := 2 ## Chosen SKILLs; those of items come on top.

enum Slot { SKILL, CARD_1, CARD_2, ULTIMATE }
## Who you click when you use it.
enum Pick { NONE, ENEMY, HERO, OTHER_HERO }

@export var slot: Slot = Slot.SKILL
## Unit id of the hero that brings the CARD or ULTIMATE.
@export var owner: StringName
## Of a SKILL: the only class that gets it.
@export var unit_class: UnitData.UnitClass = UnitData.UnitClass.WARRIOR
## The stat that the "_power" values multiply; empty = no sum.
@export var stat: StringName
@export var pick: Pick = Pick.NONE
@export var combo_type: CardData.ComboType = CardData.ComboType.CHAIN
@export var cost: int = 1
## SKILLs: turns until it is ready again.
@export var charge: int = 2
## A SKILL that an item gives (CardData.gear_skill): no class can choose it.
@export var from_item: bool = false
## CardData.Element of the damage; -1 = that of the hero.
@export var own_element: int = -1

## Off: heroes use the shared HeroSkill templates, like the companions of Gwyn always do.
static var enabled := true
static var _by_owner: Dictionary = {}
static var _by_class: Dictionary = {}
static var _by_id: Dictionary = {}


static func _load_all() -> void:
	if not _by_id.is_empty():
		return
	for file in ResourceLoader.list_directory(MOVES):
		if not file.ends_with(".tres"):
			continue
		var move: HeroMoveData = load("%s/%s" % [MOVES, file])
		_by_id[move.id] = move
		if move.slot == Slot.SKILL:
			if not move.from_item:
				_by_class.get_or_add(move.unit_class, []).append(move)
		else:
			_by_owner.get_or_add(move.owner, {})[move.slot] = move


static func by_id(move_id: StringName) -> HeroMoveData:
	_load_all()
	return _by_id.get(move_id)


static func all() -> Array:
	_load_all()
	return _by_id.values()


## Whether this hero has its own CARDs and ULTIMATE.
static func has_kit(unit: UnitData) -> bool:
	_load_all()
	return enabled and unit != null and _by_owner.has(unit.id)


## Every CARD and ULTIMATE of a hero up to a level; which CARDs it has: CardInstance.hero_moves().
static func cards_of(unit: UnitData, level: int) -> Array[HeroMoveData]:
	_load_all()
	var list: Array[HeroMoveData] = []
	var own: Dictionary = _by_owner.get(unit.id, {}) if unit != null else {}
	for wanted in range(Slot.CARD_1, mini(level, LEVELS) + 1):
		if own.has(wanted):
			list.append(own[wanted])
	return list


static func owns(unit: UnitData, move: HeroMoveData) -> bool:
	return unit != null and move.owner == unit.id


static func skills_of(for_class: UnitData.UnitClass) -> Array:
	_load_all()
	return _by_class.get(for_class, [])


static func stat_name(which: StringName) -> String:
	return String(which).to_upper()


func element_for(hero_element: int) -> int:
	return own_element if own_element >= 0 else hero_element


func is_ultimate() -> bool:
	return slot == Slot.ULTIMATE


## `stats`: the stats of the hero by name. {x} is the amount of "x_power", {x_sum} the sum behind it.
func describe_with(stats: Dictionary) -> String:
	return PlayerClassData.fill_you(_describe_with(stats))


func _describe_with(stats: Dictionary) -> String:
	var filled := {}
	for key: String in values:
		if not key.ends_with("_power"):
			filled[key] = Effect.number(value(key))
			continue
		var name := key.trim_suffix("_power")
		var times := value(key)
		if stats.is_empty(): # Of no hero in particular: only the sum.
			filled[name] = sum_text(times)
			filled[name + "_sum"] = ""
			continue
		filled[name] = maxi(roundi(float(stats.get(stat, 0)) * times), 1)
		filled[name + "_sum"] = "(%s)" % sum_text(times)
	var text := description.format(filled)
	return text.replace("  ", " ").replace(" .", ".").replace(" ,", ",").replace(" :", ":") if stats.is_empty() else text


func sum_text(times: float) -> String:
	return "%s x %s" % [Effect.number(times), stat_name(stat)]


## The stats of a hero in a fight.
static func stats_of(unit: BattleUnit) -> Dictionary:
	return {ATTACK: unit.attack, MAGIC: unit.skill_magic, DEFENSE: unit.skill_armor}


## The card in your deck for this move.
func make_card(unit: UnitData, stats: Dictionary) -> CardData:
	var card := CardData.new()
	card.id = StringName("move_%s" % id)
	card.display_name = display_name
	card.kind = CardData.Kind.SPELL
	card.element = unit.element
	card.combo_type = combo_type
	card.rarity = CardData.Rarity.LEGENDARY if is_ultimate() else CardData.Rarity.COMMON
	card.cost = cost
	card.art = unit.art
	card.moves = [self] as Array[HeroMoveData]
	card.in_reward_pool = false
	card.description = describe_with(stats)
	return card
