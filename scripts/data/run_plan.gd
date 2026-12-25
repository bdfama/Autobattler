class_name RunPlan
extends Resource
## The per-world numbers of one run length: data/run_plans/worlds_N.tres. GameRules.use_worlds()
## puts them on the rules, where the comments of these fields are. Lists hold one value per world.

## The fields a plan fills; rules.tres holds none of them.
const FIELDS: Array[StringName] = [&"act_names", &"boss_slots", &"hero_join_levels", &"bans_per_world", &"quota_rare", &"quota_epic",
		&"quota_legendary", &"legendary_pack_first", &"legendary_pack_last", &"recipe_act_power", &"mult_gain_per_act",
		&"mark_damage", &"enemy_hp_start", &"enemy_hp_end", &"enemy_attack_start", &"enemy_attack_end",
		&"enemy_skill_start", &"enemy_skill_end"]

@export var act_names: Array[String] = []
@export var boss_slots: Array[int] = []
@export var hero_join_levels: Array[int] = []
@export var bans_per_world: Array[int] = []
@export var quota_rare: Array[int] = []
@export var quota_epic: Array[int] = []
@export var quota_legendary: Array[int] = []
@export var legendary_pack_first: int = 0
@export var legendary_pack_last: int = 0
@export var recipe_act_power: Array[float] = []
@export var mult_gain_per_act: Array[float] = []
@export var mark_damage: Array[float] = []
@export var enemy_hp_start: Array[float] = []
@export var enemy_hp_end: Array[float] = []
@export var enemy_attack_start: Array[float] = []
@export var enemy_attack_end: Array[float] = []
@export var enemy_skill_start: Array[float] = []
@export var enemy_skill_end: Array[float] = []


static func path_of(worlds: int) -> String:
	return "res://data/run_plans/worlds_%d.tres" % worlds
