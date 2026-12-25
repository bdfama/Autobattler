class_name BattleSim
extends RefCounted
## Pure battle logic on a 7x10 board, advanced in fixed ticks (10 per second).
## No nodes and a seeded RNG: the same setup, seed and spell timings give the same fight.
## The battle screen calls step() as time passes and plays the returned events.
##
## Rows 0-4 are the enemy side (row 4 is their front), rows 5-9 are the player side
## (row 5 is the front). When no heroes are left, enemies hit the player directly.

enum Team { PLAYER, ENEMY }

const TICKS_PER_SECOND := 10
const BOARD_WIDTH := 7
const BOARD_HEIGHT := 10
const PLAYER_FIRST_ROW := 5
## Ticks after a stun ends during which the unit cannot be stunned again.
const STUN_IMMUNITY_TICKS := 20
## `aim` of a spell or skill that is not aimed, or that leaves the choice to best_(skill_)aim().
const NO_AIM := Vector2.INF
## A cone opens twice this many degrees and always reaches this far past the nearest enemy.
const CONE_HALF_ANGLE := 40.0
const CONE_PAST := 1.5
const AIM_EPSILON := 0.001
## BattleUnit.flags key of a hero: id of the enemy the player sent it at (play_skill).
const ORDER := "order"
## Assassins: from the death of their prey to the next jump.
const JUMP_DELAY_TICKS := 4
## Ticks between two queued skill casts, so each can be seen.
const QUEUE_GAP_TICKS := 3
## Player heroes: tolerance on cast_range, half length of their ROW / COLUMN strips, walking
## pace per cell to get in range and the longest a cast waits for that.
const CAST_TOLERANCE := 0.15
const STRIP_HALF := 2.5
const CAST_WALK_TICKS := 2.5
const CAST_WALK_MAX_TICKS := 40
## `until` of a change that lasts the whole fight.
const NEVER := 1 << 30
## Statuses a cleanse removes, in this order.
const DEBUFF_STATUSES: Array[int] = [BattleUnit.Status.STUN, BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE,
	BattleUnit.Status.BURN, BattleUnit.Status.POISON]
## The opening: Rush classes and relics work now, Stall ones after it.
const OPENING_TURNS := 2
const COOLDOWN_EPSILON := 0.001

## Damage types of the damage monitor, in the order it draws them.
const DAMAGE_TYPES: Array[StringName] = [&"physical", &"magic", &"fire", &"water", &"earth", &"dark", &"light", &"lightning", &"poison", &"other"]
const ELEMENT_TYPES := {
	CardData.Element.WATER: &"water",
	CardData.Element.EARTH: &"earth",
	CardData.Element.FIRE: &"fire",
	CardData.Element.DARK: &"dark",
	CardData.Element.LIGHT: &"light",
	CardData.Element.LIGHTNING: &"lightning",
}
## HP loss that ignores block, by its cause; everything else is "other".
const CAUSE_TYPES := {"Burn": &"fire", "Poison": &"poison", "Thorns": &"physical", "Thorn Armor": &"physical", "Ember": &"fire",
	"Reflect": &"physical"}
## HP loss that the Mult never raises: executes and damage by the target's max HP.
const NO_MULT_CAUSES: Array[String] = ["Frost", "Execute", "Ember", "Giant Slayer"]
## Events that skip_to_end() passes on; the rest is only there to be watched.
const SKIP_KEEPS: Array[String] = ["turn_start", "turn_end", "skill_gone", "died", "add_curse", "draw_request", "return_card", "energy_request", "energy_regen", "revived", "mult", "world_end", "zone_end", "gold", "ban", "trick", "battle_end"]
## Where You stand: just outside the left back corner. Only enemies walking up to you use it;
## it is not on the board and commander.cell is not set to it.
const PLAYER_CELL := Vector2i(0, 10)
const NOWHERE := Vector2i(-1, -1)

var rules: GameRules
var units: Array[BattleUnit] = [] ## Heroes and enemies on the board.
var commander: BattleUnit ## The player. Not on the board.
## Heroes that only give their skill cards (use_companions). Not in `units`.
var companions: Array[BattleUnit] = []
## Curse cards enemies added to your deck this fight.
var added_curses: Array[CardData] = []
var relics: Array[RelicData] = []
## Shape and floor spots of the battlefield.
var layout: BoardLayout
## Skill combos (from data/combos), set before heroes are built. Static so every sim
## shares the loaded list; ContentLibrary fills it.
static var combos: Array[SkillComboData] = []
## rules.hero_element_pairs, for everything that shows or uses an element pair of a hero.
static var hero_pairs: bool = false
## What a Bridge between two elements that don't fit adds (from data/bridges).
static var bridges: Array[SkillComboData] = []
## Every relic, for The Rulebreaker's Dice. ContentLibrary fills it.
static var relic_pool: Array[RelicData] = []
## Multiplies the damage of your side; use_charms() seats the charms.
var mult: TeamMult
## The timed charms; empty without any.
var charm_rules := CharmRules.new()
## Gold earned in the fight (heroes, cards, recipes).
var gold_rules: GoldRules
## The recipe slot; does nothing without use_recipes().
var recipes: RecipeRules
## A full charge bar of your side becomes a free skill card instead of casting when the turn runs
## (the battle screen and bots set it). See ready_skills() and play_skill().
var hold_skills: bool = false
## Unit with a waiting skill card -> {"saved" (charge for the next bar), "since" (turn)}, oldest first.
var _held: Dictionary = {}
## The RuleRelicEffects at work; null when there are none.
var relic_rules: RelicRules = null
## Buff tiles under the starting heroes; null when there are none.
var tile_rules: BuffTileRules = null
## Fusion skills of merged heroes and perks with a fight rule; null when there are none.
var fusion_rules: FusionRules = null
var perk_rules: PerkRules = null
## The rule of the boss (EncounterData.rule); null without one.
var boss_rules: BossRules
var boss_skills: BossSkills ## Null without a boss with extra skills.
## The first enemy of the encounter: the boss, or the leader of an Epic.
var leader: BattleUnit
var ban_rules: BanRules = null ## What the boss forbids (use_bans); null without.
var trick_rules: TrickRules = null ## The trick of an Epic; null without.
## The gold of the run that a thief or a toll can take (use_purse).
var purse: int = 0
var bond_rules: BondRules = null ## Hearts between you and your heroes.
var totem_rules: TotemRules = null ## Null without a totem that has a rule.
## Heroes walking to cast: unit -> {"aim", "factor" (Mult), "saved" (mana), "until", "next"}.
var _casting: Dictionary = {} ## Unit -> skill that waits: queued for the turn, or walking there.
var _queue_ready: int = 0 ## First tick the next queued skill may cast.
var linger_rules := LingerRules.new()
var _mult_override: float = -1.0 ## The Mult of a delayed cast, -1 = the current one.
## Strength of the repeat that is resolving (Void Twin).
var _repeat_factor: float = 1.0
var tick: int = 0
## The turn, from 1.
var turn: int = 1
## The fight stands still and the player plays; end_turn() lets it run for one turn.
var planning: bool = true
var finished: bool = false
var winner: String = ""
var rng := RandomNumberGenerator.new()
## Commands with their turn and tick, so a fight can be replayed exactly.
var command_log: Array[Dictionary] = []
## For the run log (RunLog): the hardest hit of your side on an enemy, and the cards and skills played.
var biggest_hit: int = 0
var cards_played: int = 0

var _events: Array[Dictionary] = []
## The player's gear holder; null = no You rules (no own attacks).
var _you: CardInstance = null
var _you_fights: bool = false
## Your own skills, and how many turns each has charged (full = ready; an ultimate has a meter instead).
var player_skills: Array[CardInstance] = []
var _player_charge: Array[int] = []
var skill_rules := PlayerSkillRules.new()
## The other PASSIVEs of heroes and the rules of items; null without them.
var hero_rules: HeroRules = null
## Element of everything that resolves now, instead of its own (Prism Split); -1 = no.
var element_override: int = -1
## Regen, Burn and the rest of the end of a turn is being counted.
var _ticking: bool = false
var ultimates := UltimateRules.new()
## The meter of your ultimate, 0..100; RunState takes it to the next fight.
var ultimate_charge: float:
	get:
		return ultimates.charge
	set(value):
		ultimates.charge = value
## Skill -> the cards you can choose from when you play it (CardData.choices).
var _own_choices: Dictionary = {}
## A card from the hand resolves in the turn of a Totality: its damage reaches every enemy.
var _total: bool = false
## What happened so far, for cards that grow with a build.
var counts := FightCounts.new()
var _hero_count: int = 0
var _act_number: int = 1
## A relic already saved a hero this fight.
var _cheated_death: bool = false
## World End decided the fight against You.
var lost_to_world_end: bool = false
## World End is taking its toll: the result is decided after all of it, and at its last step nobody
## comes back.
var _world_ending: int = 0 ## The percent of the step being resolved; 0 = none.
var _run_max_hp: int = 1
var _lifesteal_pool: float = 0.0
## Target of the SELF effects of the spell being played.
var _spell_focus: BattleUnit = null
## The unit the player clicked for the card or skill being played, or null: single-target effects
## that can reach it take it first.
var _chosen: BattleUnit = null
## Circle of the aimed card whose own effects are resolving; NO_AIM = no limit.
var _aim: Vector2 = NO_AIM
var _aim_radius: float = 0.0
var _aim_shape: CardData.AimShape = CardData.AimShape.CIRCLE
var _aim_enemies: bool = false
## True while a reaction resolves: amounts are scaled and nothing marks or reacts.
var _reacting: bool = false
## Skills that set off marks: ignore the mark cooldown / react at full strength.
var _trigger_mark: bool = false
var _amplify_mark: bool = false
var _full_reaction: bool = false
## A hero skill sets off one reaction per cast, however many enemies it hits.
var _skill_reacted: bool = false
var _in_hero_skill: bool = false
## Strength and name of the reaction that is resolving.
var _reaction_factor: float = 1.0
var _reaction_name: String = ""
var _reaction_element: int = -1 ## Element of the hit that set the reaction off; its damage is booked as that type.
## Damage dealt by relics leaves no marks.
var _no_marks: bool = false
var _current_element: int = -1
## A card, skill or recipe resolves, and the units whose Block stopped it (begin_skill).
var _in_skill: bool = false
var _stopped: Dictionary = {}
## Unit whose effect is being applied: gets credit for statuses, healing and block.
var _caster: BattleUnit = null
## The source that damage, healing, block and statuses are booked on (FightSources);
## saved and restored along with _caster. Empty = not traced.
var _source: Dictionary = {}
var _sources := FightSources.new()
## True while an ability, skill or spell resolves: its damage counts as magic in the damage monitor.
var _magic: bool = false
## The spell whose own effects are resolving, for its level bonuses; empty for everything else
## (reactions, relic effects, perks).
var _spell: Dictionary = {}
## Factor on the damage of cards in this world (PlayerClassData.card_power()); set before start().
var card_power: float = 1.0
## Part of a hit that You take (PlayerClassData.damage_taken); set before start().
var damage_taken: float = 0.25
## Heroes that fell this fight, first one first.
var _fallen: Array[BattleUnit] = []
## Extra percent damage of the reaction that is resolving ("reaction" stat).
var _reaction_damage: float = 0.0
## Kind of the encounter being fought; picks the enemy HP factor.
var _encounter_kind: EncounterData.Kind = EncounterData.Kind.NORMAL
var _class_hp: float = 1.0
var _class_attack: float = 1.0
## Floors of this world before this fight.
var _floor_number: int = 1


## heroes: Array of {"card": CardInstance, "cell": Vector2i}.
## relic_stacks: relic id -> stacks of relics that grow during the run.
## p_class_hp: extra enemy HP factor of the chosen Player (PlayerClassData.enemy_hp_factor()); p_class_attack: the same for attack.
## Heroes and enemies placed on a missing cell of `p_layout` move to the nearest free one.
func _init(p_rules: GameRules, player_hp: int, player_max_hp: int, heroes: Array, encounter: EncounterData,
		floor_number: int, p_relics: Array[RelicData], seed_value: int, act: int = 1,
		you: CardInstance = null, relic_stacks: Dictionary = {}, p_layout: BoardLayout = null, p_class_hp: float = 1.0,
		p_class_attack: float = 1.0) -> void:
	rules = p_rules
	_class_hp = p_class_hp
	_class_attack = p_class_attack
	mult = TeamMult.new(rules, _emit)
	mult.scale_gains(rules.mult_gain_factor(act))
	recipes = RecipeRules.new(self)
	gold_rules = GoldRules.new(self, encounter)
	layout = p_layout if p_layout != null else BoardLayout.plain()
	relics = p_relics
	rng.seed = seed_value
	relic_rules = RelicRules.create(relics, relic_stacks, rng, relic_pool)
	if relic_rules != null:
		heroes = relic_rules.fuse(heroes)
	commander = BattleUnit.new()
	commander.id = "player"
	commander.display_name = you.get_display_name() if you != null and you.is_you else "You"
	commander.is_commander = true
	commander.team = Team.PLAYER
	commander.max_hp = player_max_hp
	commander.hp = player_hp
	_you = you
	_hero_count = heroes.filter(func(entry: Dictionary) -> bool: return not entry["card"].data.is_totem()).size()
	_run_max_hp = player_max_hp
	_act_number = act
	_floor_number = floor_number
	_setup_you(floor_number, act)
	var hero_cells: Dictionary = {}
	for entry in heroes:
		if layout.has_cell(entry["cell"]):
			hero_cells[entry["cell"]] = true
	for entry in heroes:
		var card: CardInstance = entry.get("build", entry["card"])
		var unit := _make_unit(card.data.unit, card.level, Team.PLAYER, _start_cell(entry["cell"], hero_cells, PLAYER_FIRST_ROW, BOARD_HEIGHT - 1))
		unit.card = entry["card"]
		unit.kit = card.uses_kit()
		_equip(unit, card)
		if unit.is_totem():
			unit.max_hp = int(round(unit.max_hp * totem_growth()))
			unit.attack = 0
			unit.max_mana = 0
		else:
			if _zone_of(unit.cell) == card.data.unit.preferred_zone:
				unit.attack = int(round(unit.attack * (1.0 + rules.zone_bonus)))
			_apply_hero_relics(unit)
		HeroRules.finish_stats(unit)
		# Damage taken in earlier fights stays until a campfire or well heals it.
		unit.hp = maxi(int(round(unit.max_hp * (1.0 - card.wound))), 1)
		units.append(unit)
	_encounter_kind = encounter.kind
	var taken: Dictionary = {}
	for slot in encounter.enemies:
		if slot != null and slot.unit != null and layout.has_cell(slot.cell):
			taken[slot.cell] = true
	for slot in encounter.enemies:
		if slot != null and slot.unit != null:
			var cell := _start_cell(slot.cell, taken, 0, PLAYER_FIRST_ROW - 1)
			# Beside a boss with a rule the others grow with the worlds too.
			var level := slot.level if encounter.rule == null else mini(slot.level, act)
			units.append(_make_unit(slot.unit, level, Team.ENEMY, cell))
			if leader == null:
				leader = units.back()
	_add_reinforcements(encounter, act, taken)
	for unit in units + ([commander] as Array[BattleUnit]):
		set_bar(unit)
	if encounter.kind == EncounterData.Kind.BOSS:
		_mark_bosses()
	EnemyPlans.head_start(units)
	for i in units.size():
		units[i].id = "%s_%d" % ["hero" if units[i].team == Team.PLAYER else "enemy", i]
	boss_rules = BossRules.create(self, encounter, act)
	boss_skills = BossSkills.create(self, encounter, act)
	trick_rules = TrickRules.create(self, encounter, act)
	_register_sources()
	if relic_rules != null:
		relic_rules.setup(self)
	tile_rules = BuffTileRules.create(self)
	if tile_rules != null:
		tile_rules.setup(self)
	fusion_rules = FusionRules.create(self)
	hero_rules = HeroRules.create(self) # First: Heart of the Team shares PASSIVEs.
	perk_rules = PerkRules.create(self)
	bond_rules = BondRules.create(self)
	totem_rules = TotemRules.create(self)


## Everything a hero brings: merged-in half, gear, perks and skills.
func _equip(unit: BattleUnit, card: CardInstance) -> void:
	if card.part != null and card.part.unit != null:
		_apply_part(unit, card.part.unit, card.part_level)
	for item in card.items:
		_apply_item(unit, item)
		for perk in item.perks:
			perk.apply_to_unit(unit)
	for perk in card.perks:
		perk.apply_to_unit(unit)
	_add_skills(unit, card)
	_add_hero_skills(unit, card)


func _apply_hero_relics(unit: BattleUnit) -> void:
	for relic in relics:
		for effect in relic.effects:
			if effect != null:
				effect.apply_to_hero(unit)


## Factor on the HP and damage of totems in this world.
func totem_growth() -> float:
	return pow(rules.totem_hp_per_act, maxi(_act_number - 1, 0))


## Where a unit that was put on `cell` starts: elsewhere when that cell is missing.
func _start_cell(cell: Vector2i, taken: Dictionary, rows_from: int, rows_to: int) -> Vector2i:
	if not layout.gone.has(cell):
		return cell
	var free := layout.nearest_free(cell, taken, rows_from, rows_to)
	taken[free] = true
	return free


## The player as a fighter (with gear) and what relics give You (whenever `you` is given).
func _setup_you(floor_number: int, act: int) -> void:
	if _you == null:
		return
	var health := float(commander.hp) / commander.max_hp
	_you_fights = not _you.items.is_empty()
	if _you_fights:
		var floors := floor_number - 1 + rules.map_floors * (act - 1)
		commander.attack = int(round(rules.you_attack * (1.0 + rules.you_attack_per_floor * floors)))
		_set_attack_speed(commander, rules.you_attack_interval)
		commander.attack_range = BOARD_WIDTH + BOARD_HEIGHT
		for item in _you.items:
			if commander.element == CardData.Element.NEUTRAL:
				commander.element = item.data.element
			_apply_item(commander, item)
			for perk in item.perks:
				perk.apply_to_unit(commander)
		_add_skills(commander, _you)
	var strength := 0
	var hp_percent := 0
	for relic in relics:
		for effect in relic.effects:
			if effect != null:
				strength += effect.you_strength(_hero_count)
				hp_percent += effect.you_hp_percent()
	commander.strength += strength
	commander.max_hp = int(round(commander.max_hp * (1.0 + hp_percent / 100.0)))
	# The same fraction as in the run, so bonus HP never heals you between fights.
	commander.hp = maxi(floori(commander.max_hp * health), 1)


## Hybrid heroes: a share of the merged-in hero's stats, plus its on-hit effects and ability.
func _apply_part(unit: BattleUnit, part: UnitData, level: int) -> void:
	unit.merged = true
	unit.part_element = part.element
	if HeroMoveData.has_kit(part) and unit.card != null and unit.card.uses_kit():
		_take_best(unit, part, level)
		return
	var share := rules.hybrid_stat_share
	var mult := rules.level_multiplier(level)
	unit.max_hp += int(round(part.hp_at(level, mult) * share))
	unit.hp = unit.max_hp
	unit.attack += int(round(part.attack_at(level, mult) * share))
	unit.crit_chance += int(round(part.crit_chance * share))
	unit.hp_regen += part.hp_regen * share
	unit.skill_magic += int(round(part.magic_power * share))
	unit.skill_armor += int(round(part.armor * share))
	unit.start_block += part.block * share
	for effect in part.on_hit_effects:
		if effect != null:
			unit.part_on_hit.append({"effect": effect, "level": level, "element": part.element})
	if part.hero_class != null:
		# The part's skills are as strong as that hero would be at the merged level.
		unit.part_power = part.skill_power_at(unit.level)
		unit.merge_bonus = rules.pure_merge_bonus if part.element == unit.element else 0.0
		if unit.max_mana <= 0:
			unit.max_mana = part.ability_mana
	elif part.has_ability():
		unit.part_ability = {"name": part.ability_name, "effects": part.ability_effects, "level": level,
			"element": part.element}
		if unit.max_mana <= 0:
			unit.max_mana = part.ability_mana
			unit.ability_name = part.ability_name


## A merged hero of David: the higher of both for every stat.
func _take_best(unit: BattleUnit, part: UnitData, level: int) -> void:
	var other := _make_unit(part, level, Team.PLAYER, unit.cell)
	unit.max_hp = maxi(unit.max_hp, other.max_hp)
	unit.hp = unit.max_hp
	unit.attack = maxi(unit.attack, other.attack)
	unit.skill_magic = maxi(unit.skill_magic, other.skill_magic)
	unit.skill_armor = maxi(unit.skill_armor, other.skill_armor)
	unit.crit_chance = maxi(unit.crit_chance, other.crit_chance)
	unit.attack_ticks = minf(unit.attack_ticks, other.attack_ticks)
	unit.attack_range = maxi(unit.attack_range, other.attack_range)
	unit.hp_regen = maxf(unit.hp_regen, other.hp_regen)


## Active skills: every pair of different elements with a matching combo fuses into it.
## A fused skill card (`part`) only combines with its own other half.
## A unit without an ability of its own gets a mana bar for its skills.
func _add_skills(unit: BattleUnit, card: CardInstance) -> void:
	for skill in card.skills:
		for data: CardData in [skill.data, skill.part]:
			if data != null and data.is_passive():
				unit.skill_sources.append({"id": data.id, "name": data.display_name})
	var remaining: Array[CardInstance] = []
	var fused_cards: Array[CardInstance] = []
	for skill in card.skills:
		if skill.part != null:
			fused_cards.append(skill)
		elif not skill.data.is_passive():
			remaining.append(skill)
	var index := 0
	while index < remaining.size():
		var a := remaining[index]
		var fused := false
		for b: CardInstance in remaining.slice(index + 1):
			var combo := _combo_for(a.data.element, b.data.element) if hero_pairs else null
			if combo == null:
				continue
			_add_combo_cast(unit, combo, mini(a.level, b.level))
			remaining.erase(a)
			remaining.erase(b)
			fused = true
			break
		if not fused:
			index += 1
	for skill in remaining:
		_add_cast(unit, skill.data, skill.level)
	for skill in fused_cards:
		var both_active := not skill.data.is_passive() and not skill.part.is_passive()
		var combo := _combo_for(skill.data.element, skill.part.element) if both_active and hero_pairs else null
		if combo != null:
			_add_combo_cast(unit, combo, mini(skill.level, skill.part_level))
			continue
		if not skill.data.is_passive():
			_add_cast(unit, skill.data, skill.level)
		if not skill.part.is_passive():
			_add_cast(unit, skill.part, skill.part_level)
	if unit.max_mana <= 0 and not unit.skill_casts.is_empty():
		var mana := 999
		for cast in unit.skill_casts:
			mana = mini(mana, cast["mana"])
		unit.max_mana = mana
		unit.ability_name = unit.skill_casts[0]["name"]


func _add_cast(unit: BattleUnit, data: CardData, level: int) -> void:
	if unit.kit and data.gear_skill != &"":
		return # One of its SKILLs (_add_hero_skills).
	unit.skill_sources.append({"id": data.id, "name": data.display_name})
	unit.skill_casts.append({"id": data.id, "name": data.display_name, "effects": data.effects, "level": level,
		"element": data.element, "fx": String(CardData.Element.keys()[data.element]).to_lower(), "combo": false,
		"mana": data.skill_mana, "combo_type": data.combo_type})


func _add_combo_cast(unit: BattleUnit, combo: SkillComboData, level: int) -> void:
	unit.skill_sources.append({"id": combo.id, "name": combo.display_name})
	unit.skill_casts.append({"id": combo.id, "name": combo.display_name, "effects": combo.effects, "level": level,
		"element": combo.element_a, "fx": _combo_fx(combo), "combo": true, "mana": combo.mana,
		"combo_type": CardData.ComboType.CHAIN})


static func _combo_fx(combo: SkillComboData) -> String:
	return String(SkillComboData.Fx.keys()[combo.fx]).to_lower()


func _combo_for(a: int, b: int) -> SkillComboData:
	if a == b:
		return null
	for combo: SkillComboData in combos:
		if combo.matches(a, b):
			return combo
	return null


## Seats the charms (CharmRules); call before start(). `context`: {"gold", "bosses"} of the run.
## Board conditions are fixed here, so a hero that falls does not lower the Mult.
func use_charms(charms: Array[CharmData], context: Dictionary) -> void:
	var elements: Dictionary = {}
	var facts := {"heroes": 0, "neutral": 0, "front": 0, "merged": 0,
		"gold": int(context.get("gold", 0)), "bosses": int(context.get("bosses", 0)),
		"element": CardData.Element.NEUTRAL, "front_units": []}
	for unit in units:
		if unit.team != Team.PLAYER:
			continue
		if unit.is_totem():
			# No hero, but a shield for the front still reaches it.
			if _zone_of(unit.cell) == UnitData.Zone.FRONT:
				facts["front_units"].append(unit)
			continue
		facts["heroes"] += 1
		if unit.element == CardData.Element.NEUTRAL:
			facts["neutral"] += 1
		else:
			elements[unit.element] = true
			facts["element"] = int(unit.element)
		if _zone_of(unit.cell) == UnitData.Zone.FRONT:
			facts["front"] += 1
			facts["front_units"].append(unit)
		if unit.merged:
			facts["merged"] += 1
	facts["elements"] = elements.size()
	charm_rules.setup(charms, facts, mult, rules)


## The recipes of this Player, their levels (id -> level, default 1) and the element upgrades
## (element -> times taken); call before start().
func use_recipes(list: Array[RecipeData], levels: Dictionary, element_boosts: Dictionary = {}) -> void:
	recipes.setup(list, levels, element_boosts)


## The recipe gold of this Player (PlayerClassData); call before start().
func use_gold(recipe_gold: int, recipe_gold_per_right: int) -> void:
	gold_rules.use_gold(recipe_gold, recipe_gold_per_right)


## The bans of this boss, {"id": StringName, "element": int} each; call before start(), boss fights only.
## They do nothing in turns 1..off_turns.
func use_bans(bans: Array[Dictionary], off_turns: int = 0) -> void:
	ban_rules = BanRules.create(self, bans, off_turns)


## The gold of the run; call before start(). gold_lost() says what is gone of it at the end.
func use_purse(gold: int) -> void:
	purse = maxi(gold, 0)


## Tolls, gold stolen for good and what a living thief still carries.
func gold_lost() -> int:
	return (ban_rules.tolled if ban_rules != null else 0) + (trick_rules.gold_gone() if trick_rules != null else 0)


## You spend gold of the run during the fight; false when the purse holds less. Not part of gold_lost().
func spend_purse(amount: int) -> bool:
	if amount > purse:
		return false
	purse -= amount
	return true


# One question for the screen and the bots: "" = fine, else in a few words what a ban or trick has against it.
# Energy, charge and stuns are not asked here.

## A card of the deck or an own skill.
func card_refusal(card: CardInstance) -> String:
	if trick_rules != null and trick_rules.frozen.has(card):
		return "Frozen this turn"
	if not card.data.moves.is_empty():
		var refusal := fusion_rules.moves.refusal(self, card) if fusion_rules != null else "This hero is not in the fight"
		if refusal != "":
			return refusal
	return ban_rules.card_refusal(self, card) if ban_rules != null else ""


## The hero that brings a CARD or ULTIMATE, while it lives.
func unit_of(card: CardInstance) -> BattleUnit:
	if card.hero == null:
		return null
	for unit in units:
		if unit.card == card.hero and unit.is_alive():
			return unit
	return null


## The unit the player clicked for what resolves now, or null.
func chosen_unit() -> BattleUnit:
	return _chosen if _chosen != null and _chosen.is_alive() else null


## The skill card of a hero.
func skill_refusal(unit: BattleUnit) -> String:
	if trick_rules != null and trick_rules.jailed == unit:
		return "Locked by the %s" % trick_rules.data.display_name
	return ban_rules.skill_refusal(unit) if ban_rules != null else ""


func own_skill_refusal(index: int) -> String:
	if is_own_skill_locked(index):
		return "Locked by the %s" % trick_rules.data.display_name
	if index < 0 or index >= player_skills.size():
		return ""
	var refusal := card_refusal(player_skills[index])
	return refusal if refusal != "" else skill_rules.refusal(self, player_skills[index].data)


## Putting `card` in the recipe slot; null asks for the slot itself.
func slot_refusal(card: CardInstance) -> String:
	if card != null and trick_rules != null and trick_rules.frozen.has(card):
		return "Frozen this turn"
	return ban_rules.slot_refusal(self) if ban_rules != null else ""


## Energy on top of what `card` costs. Own skills and bond cards are no cards of the deck.
func extra_cost(card: CardInstance) -> int:
	if is_own_skill(card):
		return 0
	if relic_rules != null and relic_rules.has(&"weightless"):
		return -card.get_cost()
	if is_bond_card(card):
		return 0
	var extra := trick_rules.extra_cost() if trick_rules != null else 0
	return extra if card.data.moves.is_empty() or fusion_rules == null else extra + fusion_rules.moves.extra_cost(self, card)


## One of your own skills, or a card one of them lets you choose.
func is_own_skill(card: CardInstance) -> bool:
	return player_skills.has(card) or _own_choices.values().any(func(cards: Array) -> bool: return cards.has(card))


## The cards own skill `index` lets you choose from, for play_player_skill() and outlook(); empty for most.
func own_skill_choices(index: int) -> Array[CardInstance]:
	var result: Array[CardInstance] = []
	if index >= 0 and index < player_skills.size():
		result.assign(_own_choices.get(player_skills[index], []))
	return result


func is_own_skill_locked(index: int) -> bool:
	return trick_rules != null and index >= 0 and trick_rules.jailed_skill == index


func _is_jailed(unit: BattleUnit) -> bool:
	return trick_rules != null and trick_rules.jailed == unit


## A bond card belongs to a hero, not to the deck.
static func is_bond_card(card: CardInstance) -> bool:
	return card.data.effects.any(func(e: Effect) -> bool: return e is BondEffect)


## The living hero with the highest level, then the most attack, then the first; null without one.
func strongest_hero() -> BattleUnit:
	return strongest_of(living(Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))


static func strongest_of(heroes: Array) -> BattleUnit:
	var best: BattleUnit = null
	for unit: BattleUnit in heroes:
		if best == null or unit.level > best.level or (unit.level == best.level and unit.attack > best.attack):
			best = unit
	return best


## Gold earned in this fight, and per kind and unit: {"kind", "unit", "amount"}.
func gold_earned() -> int:
	return gold_rules.earned()


func gold_rows() -> Array[Dictionary]:
	return gold_rules.rows()


## Gives You your own skills; call before start(). They start partly charged and grow with the world.
## `p_ultimate_charge` is what the meter of the ultimate had left after the last fight.
func use_player_skills(cards: Array[CardData], p_ultimate_charge: float = 0.0) -> void:
	player_skills.clear()
	_player_charge.clear()
	_own_choices.clear()
	for data in cards:
		var card := CardInstance.new(data, clampi(_act_number, 1, rules.max_level))
		player_skills.append(card)
		_player_charge.append(mini(rules.player_skill_start_turns, data.player_charge_turns()))
		if not data.choices.is_empty():
			_own_choices[card] = data.choices.map(func(c: CardData) -> CardInstance: return CardInstance.new(c, card.level))
	ultimates.setup(player_skills, p_ultimate_charge)


## Heroes that are not on the board but give their skill cards; call before start().
## They charge per turn like the others and cast from PLAYER_CELL without a limit on
## their range; what they give their side goes to You and the totems. Fusion skills need a hero
## on the board, so they leave those out.
func use_companions(cards: Array[CardInstance]) -> void:
	for card in cards:
		var unit := _make_unit(card.data.unit, card.level, Team.PLAYER, PLAYER_CELL)
		unit.companion = true
		unit.id = "companion_%d" % companions.size()
		unit.card = card
		_equip(unit, card)
		unit.hero_skills.assign(unit.hero_skills.filter(func(s: Dictionary) -> bool: return not s.has("fusion")))
		_apply_hero_relics(unit)
		unit.hp = unit.max_hp
		commander.block += unit.block
		unit.block = 0
		companions.append(unit)
	if relic_rules != null:
		relic_rules.setup_companions(self)
	for unit in companions:
		if not unit.perk_rules.is_empty():
			if perk_rules == null:
				perk_rules = PerkRules.new()
			perk_rules.register(self, unit)
		_register_unit(unit)
		unit.max_mana = 0
		unit.mana = 0
		if not next_cast(unit).is_empty():
			unit.max_mana = GameRules.CHARGE_PER_TURN
			unit.mana = 0
			set_bar(unit)


## Whom a companion helps: You first, then the pieces on the board.
func _companion_team() -> Array[BattleUnit]:
	var team: Array[BattleUnit] = []
	if commander.is_alive():
		team.append(commander)
	team.append_array(living(Team.PLAYER))
	return team


## Enemy HP factor of a floor (GameRules.enemy_hp_start / enemy_hp_end, Eternal eternal_hp_growth).
static func enemy_hp_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return _enemy_curve(p_rules, p_rules.enemy_hp_start, p_rules.enemy_hp_end, p_rules.eternal_hp_growth, floor_number, act)


static func enemy_attack_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return _enemy_curve(p_rules, p_rules.enemy_attack_start, p_rules.enemy_attack_end, p_rules.eternal_attack_growth,
		floor_number, act)


static func enemy_skill_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return _enemy_curve(p_rules, p_rules.enemy_skill_start, p_rules.enemy_skill_end, p_rules.eternal_attack_growth,
		floor_number, act)


## A straight line from the start of a world to its boss floor; after the last world of the run it goes on
## from that world's end, per floor.
static func _enemy_curve(p_rules: GameRules, starts: Array[float], ends: Array[float], growth: float,
		floor_number: int, act: int) -> float:
	var floors_done := maxi(floor_number - 1, 0)
	var world := clampi(mini(act, p_rules.worlds_per_run), 1, starts.size())
	if act > p_rules.worlds_per_run:
		return ends[world - 1] * pow(growth, (act - p_rules.worlds_per_run - 1) * p_rules.map_floors + floors_done + 1)
	var share := clampf(float(floors_done) / maxi(p_rules.map_floors - 1, 1), 0.0, 1.0)
	return lerpf(starts[world - 1], ends[world - 1], share)


## From act 2 on, normal and elite fights bring extra enemies (copies of the encounter's
## units) so the board fills up as the run goes on. The one that leads an Epic comes once.
func _add_reinforcements(encounter: EncounterData, act: int, taken: Dictionary) -> void:
	if encounter.kind == EncounterData.Kind.BOSS or act <= 1:
		return
	var pool: Array[EncounterSlot] = []
	for slot in encounter.enemies:
		if slot != null and slot.unit != null and not ((encounter.champion or encounter.trick != null) and slot == encounter.enemies[0]):
			pool.append(slot)
	if pool.is_empty():
		return
	var extra := mini(int(act * rules.reinforcements_per_act), 8)
	for i in extra:
		var slot := pool[rng.randi_range(0, pool.size() - 1)]
		var cell := Vector2i(-1, -1)
		for attempt in 30:
			var candidate := Vector2i(rng.randi_range(0, BOARD_WIDTH - 1), rng.randi_range(0, PLAYER_FIRST_ROW - 1))
			if not taken.has(candidate) and layout.has_cell(candidate):
				cell = candidate
				break
		if cell == Vector2i(-1, -1):
			return
		taken[cell] = true
		units.append(_make_unit(slot.unit, slot.level, Team.ENEMY, cell))


## The toughest enemy type of a boss fight is the boss.
func _mark_bosses() -> void:
	var toughest: UnitData = null
	for unit in units:
		if unit.team == Team.ENEMY and (toughest == null or unit.data.max_hp > toughest.max_hp):
			toughest = unit.data
	for unit in units:
		unit.is_boss = unit.team == Team.ENEMY and unit.data == toughest


func _make_unit(data: UnitData, level: int, team: Team, cell: Vector2i) -> BattleUnit:
	var unit := BattleUnit.new()
	unit.data = data
	unit.team = team
	unit.display_name = data.display_name
	unit.element = data.element
	unit.level = level
	unit.cell = cell
	var hp_mult := rules.level_multiplier(level)
	var attack_mult := hp_mult
	if team == Team.ENEMY:
		hp_mult *= _enemy_hp_factor() * enemy_hp_curve(rules, _floor_number, _act_number) * _class_hp
		attack_mult *= _enemy_attack_factor() * enemy_attack_curve(rules, _floor_number, _act_number) * _class_attack
		unit.skill_factor = enemy_skill_curve(rules, _floor_number, _act_number) * _class_attack
	if data.hero_class != null and team == Team.PLAYER:
		hp_mult = data.hp_at(level, 1.0) / data.max_hp
		attack_mult = data.attack_at(level, 1.0) / data.attack
	unit.max_hp = int(round(data.max_hp * hp_mult))
	unit.hp = unit.max_hp
	unit.attack = int(round(data.attack * attack_mult))
	_set_attack_speed(unit, data.attack_interval)
	unit.move_ticks = maxi(int(round(data.move_interval * rules.move_tempo * TICKS_PER_SECOND)), 1)
	unit.attack_range = data.attack_range
	unit.on_hit_effects = data.on_hit_effects.duplicate()
	unit.crit_chance = data.crit_chance
	unit.skill_magic = data.magic_power
	unit.skill_armor = data.armor
	unit.start_block = data.block
	if data.hero_class != null:
		_apply_class(unit, data.hero_class, level)
	elif data.has_ability():
		unit.max_mana = data.ability_mana
		unit.ability_name = data.ability_name
		unit.ability_effects = data.ability_effects.duplicate()
	return unit


## Class growth of a hero besides HP and attack.
func _apply_class(unit: BattleUnit, hero_class: HeroClassData, level: int) -> void:
	var up := level - 1
	unit.crit_chance += hero_class.crit_growth * up
	unit.skill_magic += hero_class.magic_growth * up
	unit.skill_armor += hero_class.armor_growth * up
	unit.max_mana = hero_class.skill_mana
	# The old start mana as a share of a turn, so a one-turn skill is never ready in turn 1.
	var start := unit.data.start_mana + hero_class.start_mana_growth * up
	unit.mana = mini(roundi(start * float(GameRules.CHARGE_PER_TURN) / maxi(hero_class.skill_mana, 1)), GameRules.CHARGE_PER_TURN - 1)
	unit.hp_regen = unit.data.hp_regen + hero_class.hp_regen_growth * up


## The picked skills of a hero, own and merged-in ones in turns.
func _add_hero_skills(unit: BattleUnit, card: CardInstance) -> void:
	if card.data.unit.hero_class == null:
		return
	unit.base_power = unit.skill_power(false)
	if card.uses_kit():
		for move: HeroMoveData in card.move_skills() + card.item_moves():
			unit.hero_skills.append({"unit": card.data.unit, "index": -1, "part": false, "fusion": move})
		# Two SKILLs share the bar and take turns, so it fills twice as fast.
		unit.charge_rate *= maxi(unit.hero_skills.size(), 1)
		if unit.hero_skills.is_empty() and unit.skill_casts.is_empty():
			unit.max_mana = 0
			unit.mana = 0
		return
	var own := card.active_skills(false)
	var part := card.active_skills(true)
	# A merged hero casts the fusion skill of the half it keeps first.
	if card.part != null and card.part.unit != null:
		var fusion := FusionSkillData.of(card.data.unit)
		if fusion != null:
			unit.hero_skills.append({"unit": card.data.unit, "index": -1, "part": false, "fusion": fusion})
	for i in maxi(own.size(), part.size()):
		if i < own.size():
			unit.hero_skills.append({"unit": card.data.unit, "index": own[i], "part": false})
		if i < part.size():
			unit.hero_skills.append({"unit": card.part.unit, "index": part[i], "part": true})


func _enemy_hp_factor() -> float:
	match _encounter_kind:
		EncounterData.Kind.ELITE:
			return rules.elite_hp_factor
		EncounterData.Kind.BOSS:
			return rules.boss_hp_factor
	return rules.enemy_hp_factor


func _enemy_attack_factor() -> float:
	match _encounter_kind:
		EncounterData.Kind.ELITE:
			return rules.elite_attack_factor
		EncounterData.Kind.BOSS:
			return rules.boss_attack_factor
	return rules.enemy_attack_factor


## The attack interval as a whole number of hits per turn.
func _set_attack_speed(unit: BattleUnit, interval: float) -> void:
	unit.turn_ticks = turn_ticks()
	unit.attack_ticks = unit.turn_ticks / UnitData.hits_in_turn(interval, rules.turn_seconds, rules.attack_tempo)


func turn_ticks() -> int:
	return maxi(roundi(rules.turn_seconds * TICKS_PER_SECOND), 1)


## Ticks left of the running turn; a whole turn while planning.
func turn_ticks_left() -> int:
	return turn_ticks() - tick % turn_ticks()


## A gear piece; a fused skill (`part`) does the work of both, with their bonuses added up.
func _apply_item(unit: BattleUnit, item: CardInstance) -> void:
	_apply_gear(unit, item.data, item.level)
	if item.part != null:
		_apply_gear(unit, item.part, item.part_level)


func _apply_gear(unit: BattleUnit, data: CardData, level: int) -> void:
	unit.attack += data.bonus_attack * level
	unit.max_hp += data.bonus_hp * level
	unit.hp += data.bonus_hp * level
	if data.bonus_hp_percent != 0:
		var more := roundi(unit.max_hp * CardData.gear_percent(data.bonus_hp_percent, level) / 100.0)
		unit.max_hp += more
		unit.hp += more
	unit.attack += roundi(unit.attack * CardData.gear_percent(data.bonus_attack_percent, level) / 100.0)
	unit.skill_magic += roundi(unit.skill_magic * CardData.gear_percent(data.bonus_magic_percent, level) / 100.0)
	unit.skill_armor += roundi(unit.skill_armor * CardData.gear_percent(data.bonus_defense_percent, level) / 100.0)
	if unit.data == null:
		unit.strength += data.your_strength(level)
	if data.gear_rule != &"":
		unit.gear_rules[data.gear_rule] = maxi(int(unit.gear_rules.get(data.gear_rule, 0)), level)
	unit.start_block += data.bonus_block
	if data.bonus_thorns != 0:
		unit.change_status(BattleUnit.Status.THORNS, data.bonus_thorns * level)
	if not data.bonus_stats.is_empty():
		add_mod(unit, "gear:%s" % data.id, data.gear_stats(level), 0.0)
	unit.crit_chance += data.bonus_crit * level
	unit.bonus_hits += data.bonus_attacks * level
	unit.strength += data.bonus_strength * level
	var skill := {"id": data.id, "name": data.display_name} if data.kind == CardData.Kind.SKILL else {}
	if data.every_n_attacks > 0:
		var stun_turns := 0.0
		if data.nth_attack_stun > 0.0:
			stun_turns = data.nth_attack_stun + data.nth_attack_stun_per_level * (level - 1)
		unit.nth_attacks.append({"every": data.every_n_attacks, "damage": data.nth_attack_damage * level,
			"stun_ticks": ticks(stun_turns), "element": data.element, "count": 0, "skill": skill})
	for effect in data.item_on_hit_effects:
		if effect != null:
			unit.item_on_hit.append({"effect": effect, "level": level, "element": data.element, "skill": skill})


static func zone_of_row(row: int) -> UnitData.Zone:
	var depth := row - PLAYER_FIRST_ROW
	if depth <= 1:
		return UnitData.Zone.FRONT
	if depth == 2:
		return UnitData.Zone.MIDDLE
	return UnitData.Zone.BACK


func _zone_of(cell: Vector2i) -> UnitData.Zone:
	return zone_of_row(cell.y)


# ---------------------------------------------------------------- running

## Call once before the first step(). Applies relic start effects.
func start() -> Array[Dictionary]:
	_emit("battle_start", {})
	_emit("turn_start", {"turn": turn})
	_emit("mult", {"value": mult.value(), "gain": mult.value() - 1.0, "id": &"start", "index": -1})
	# Set directly: it is what the unit brings, not Block that somebody gave.
	for unit: BattleUnit in units + ([commander] as Array[BattleUnit]):
		unit.block += int(unit.start_block + 0.001)
		unit.block = mini(unit.block, rules.max_block)
	for relic in relics:
		for effect in relic.effects:
			if effect != null:
				_start_relic(relic, effect)
	for unit in units:
		if unit.team != Team.PLAYER or unit.data.hero_class == null:
			continue
		var assassin := unit.data.unit_class == UnitData.UnitClass.ASSASSIN
		if (assassin or _zone_of(unit.cell) == UnitData.Zone.MIDDLE) \
				and (relic_rules.jumps(unit) if relic_rules != null else assassin):
			# They jump when the first turn runs. Assassins hunt all fight long; others (relics) jump once.
			unit.flags["opening_jump"] = true
			if assassin:
				unit.flags["jump_at"] = tick
				unit.flags["prey"] = ""
	if relic_rules != null:
		relic_rules.on_start(self)
	if hero_rules != null:
		hero_rules.on_start(self)
	if tile_rules != null:
		tile_rules.on_start(self)
	for unit in units:
		if is_hunter(unit) and unit.data.hunt == UnitData.Hunt.BACKLINE:
			unit.flags["opening_jump"] = true
			unit.flags["jump_at"] = tick
			unit.flags["prey"] = ""
	if ban_rules != null:
		ban_rules.on_start(self)
	if trick_rules != null:
		trick_rules.on_start(self)
	_sync_spots()
	return _take_events()


## The living enemy with the lowest HP; ties: the nearest, then the first.
func _lowest_hp_foe(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for foe in living(Team.ENEMY):
		if foe.flags.has("wake"):
			continue
		if best == null or foe.hp < best.hp \
				or (foe.hp == best.hp and _distance_sq(unit.cell, foe.cell) < _distance_sq(unit.cell, best.cell)):
			best = foe
	return best


## The enemy the player sent this hero at, while it is there to be hit; else null. The order itself
## stays until that enemy dies or the player aims another skill of the hero at an enemy.
func ordered_target(unit: BattleUnit) -> BattleUnit:
	if unit.team != Team.PLAYER or not unit.flags.has(ORDER):
		return null
	var foe := find_unit(unit.flags[ORDER])
	if foe == null or not foe.is_alive() or foe.team != Team.ENEMY or foe.flags.has("wake"):
		return null
	return foe


## The enemy a played skill card sends its hero at: the clicked one, else the one nearest the aim
## the player gave (NO_AIM = none). A click on your own side gives no order.
func _order_pick(unit: BattleUnit, aim: Vector2, focus: BattleUnit) -> BattleUnit:
	if unit.team != Team.PLAYER or unit.is_commander or unit.companion or unit.is_totem():
		return null
	if focus != null and focus.is_alive():
		return focus if focus.team == Team.ENEMY else null
	if aim == NO_AIM:
		return null
	var best: BattleUnit = null
	for foe in skill_aim_targets(unit, aim):
		if best == null or Vector2(foe.cell).distance_squared_to(aim) < Vector2(best.cell).distance_squared_to(aim):
			best = foe
	return best


# ---------------------------------------------------------------- hunters (UnitData.Hunt)

func is_hunter(unit: BattleUnit) -> bool:
	return unit.team == Team.ENEMY and unit.data != null and unit.data.hunt != UnitData.Hunt.NEAREST and not unit.summoned


## Whom a hunting enemy goes for now: a taunt or the nearest totem draws all of them, else its own choice.
## Null = You (PLAYER), or nobody on the field to hunt. Changes nothing, EnemyPlans asks it too.
func hunt_target(unit: BattleUnit) -> BattleUnit:
	var drawn := _drawn_to(unit)
	if drawn != null or unit.data.hunt == UnitData.Hunt.PLAYER:
		return drawn
	var heroes := living(Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.flags.has("wake"))
	if unit.data.hunt == UnitData.Hunt.WEAKEST:
		var weakest: BattleUnit = null
		for hero: BattleUnit in heroes:
			if weakest == null or hero.hp < weakest.hp:
				weakest = hero
		return weakest
	var prey := find_unit(unit.flags.get("prey", ""))
	if prey != null and heroes.has(prey):
		return prey
	# Heroes that jump away first are no longer at the back.
	var staying := heroes.filter(func(u: BattleUnit) -> bool: return not (u.flags.has("opening_jump") and can_act(u)))
	var last: BattleUnit = null
	for hero: BattleUnit in (heroes if staying.is_empty() else staying):
		if last == null or hero.cell.y > last.cell.y \
				or (hero.cell.y == last.cell.y and _distance_sq(unit.cell, hero.cell) < _distance_sq(unit.cell, last.cell)):
			last = hero
	return last


func _drawn_to(unit: BattleUnit) -> BattleUnit:
	var taunt := fusion_rules.taunter(self, unit) if fusion_rules != null else null
	if taunt == null and totem_rules != null:
		taunt = totem_rules.nearest_taunt(self, unit)
	if taunt != null:
		return taunt
	var nearest: BattleUnit = null
	for other in living(Team.PLAYER):
		if other.is_totem() and not other.flags.has("wake") \
				and (nearest == null or _distance(unit.cell, other.cell) < _distance(unit.cell, nearest.cell)):
			nearest = other
	return nearest


## Whether a BACKLINE hunter jumps to its next target instead of walking.
func will_jump(unit: BattleUnit) -> bool:
	return is_hunter(unit) and unit.flags.has("jump_at") and _drawn_to(unit) == null and not skill_rules.draws(unit)


## The turn starts to run: every hunter looks up its target again, as it was announced.
func _aim_hunters() -> void:
	for unit in units:
		if unit.is_alive() and is_hunter(unit) and not _taunted_by_totem(unit):
			unit.target = hunt_target(unit)


## _act() hands the target of a taunting totem out itself, with its event.
func _taunted_by_totem(unit: BattleUnit) -> bool:
	return totem_rules != null and totem_rules.nearest_taunt(self, unit) != null


## The target of a hunter during the turn: drawn away, still the one it chose, or a new one.
func _hunter_aim(unit: BattleUnit) -> BattleUnit:
	var target := unit.target
	if _taunted_by_totem(unit):
		return target
	if unit.data.hunt == UnitData.Hunt.PLAYER or target == null or not target.is_alive() or target.flags.has("wake"):
		return hunt_target(unit)
	var drawn := _drawn_to(unit)
	return drawn if drawn != null else target


## Jumps next to its prey (hero Assassins: the lowest-HP enemy, hunters: the hero furthest back); false
## when it could not yet.
func _jump(unit: BattleUnit) -> bool:
	var prey := hunt_target(unit) if unit.team == Team.ENEMY else ordered_target(unit)
	if prey == null and unit.team == Team.PLAYER:
		prey = _lowest_hp_foe(unit)
	if prey == null:
		return false
	var first := not unit.flags.has("jumped")
	unit.target = prey
	if unit.flags.has("prey"):
		unit.flags["prey"] = prey.id
	if first or _distance(unit.cell, prey.cell) > 1:
		var from := unit.cell
		if not place_behind(unit, prey):
			return false
		_emit("jump", {"unit": unit.id, "from": from, "to": unit.cell, "target": prey.id})
		unit.flags["jumped"] = true
		if first and relic_rules != null and unit.team == Team.PLAYER:
			relic_rules.after_jump(self, unit)
	unit.flags.erase("jump_at")
	return true


## The first running tick: everyone who jumps does so before anyone acts.
func _opening_jumps() -> void:
	for unit in units:
		if unit.flags.erase("opening_jump") and can_act(unit) and (unit.team == Team.PLAYER or will_jump(unit)):
			_jump(unit)


## Keeps an assassin on its prey and jumps to the next one. True when that used up the tick.
func _hunt(unit: BattleUnit) -> bool:
	if unit.flags.has("taken") or (unit.team == Team.ENEMY and _drawn_to(unit) != null):
		return false
	var ordered := ordered_target(unit)
	if ordered != null and unit.flags["prey"] != ordered.id:
		unit.flags["prey"] = ordered.id
		unit.flags["jump_at"] = tick
	var prey := find_unit(unit.flags["prey"])
	if prey == null or not prey.is_alive():
		if not unit.flags.has("jump_at"):
			unit.flags["jump_at"] = tick + JUMP_DELAY_TICKS
	elif not unit.flags.has("jump_at"):
		if not prey.flags.has("wake"):
			unit.target = prey
		return false
	if (tile_rules != null and tile_rules.stands_still(unit)) \
			or (living(Team.ENEMY).is_empty() if unit.team == Team.PLAYER else hunt_target(unit) == null):
		return false
	if tick < unit.flags["jump_at"]:
		return true
	if _jump(unit):
		return true
	if ordered != null:
		# No room behind the ordered enemy: walk to it.
		unit.flags.erase("jump_at")
		unit.target = ordered
	return false


## Puts `unit` on a free cell behind `prey` (seen from the side of `unit`) and makes it the target; false when there is none.
func place_behind(unit: BattleUnit, prey: BattleUnit) -> bool:
	for offset: Vector2i in [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var cell := prey.cell + (offset if unit.team == Team.PLAYER else Vector2i(offset.x, -offset.y))
		if layout.has_cell(cell) and unit_at(cell) == null:
			place_unit(unit, cell)
			unit.target = prey
			# A teleport of a relic, perk or tile hands an assassin a new prey.
			if unit.flags.has("prey"):
				unit.flags["prey"] = prey.id
			return true
	return false


## Ticks of a duration in turns.
func ticks(turns: float) -> int:
	return roundi(turns * turn_ticks())


## Ends the planning: the next turn_ticks() steps run the fight. False while it already runs.
func end_turn() -> bool:
	if finished or not planning:
		return false
	planning = false
	command_log.append({"tick": tick, "turn": turn, "end_turn": true})
	return true


## Ends the planning and runs the whole turn at once; returns its events. Headless fights.
func run_turn() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not end_turn():
		return events
	while not finished and not planning:
		events.append_array(step())
	return events


## Advances one tick (0.1 s). Returns what happened in this tick. While planning the fight stands
## still and this only hands out the events of the player's commands.
func step() -> Array[Dictionary]:
	if finished:
		return []
	if planning:
		return _take_events()
	tick += 1
	if ban_rules != null:
		ban_rules.on_tick(self)
	if tick % turn_ticks() == 1:
		_aim_hunters()
	if tick == 1:
		_opening_jumps()
	charm_rules.on_tick(self)
	# What runs out with the turn still counts for its payments (_end_of_turn).
	if tick % turn_ticks() != 0:
		_tick_mods()
	if relic_rules != null:
		relic_rules.on_tick(self)
	if tile_rules != null:
		tile_rules.on_tick(self)
	if fusion_rules != null:
		fusion_rules.on_tick(self)
	if perk_rules != null:
		perk_rules.on_tick(self)
	if bond_rules != null:
		bond_rules.on_tick(self)
	if boss_rules != null:
		boss_rules.on_tick(self)
	if boss_skills != null:
		boss_skills.on_tick(self)
	if totem_rules != null:
		totem_rules.on_tick(self)
	_release_queued()
	linger_rules.on_tick(self)
	_tick_bars()
	skill_rules.on_tick(self)
	for unit in units:
		if unit.is_alive() and not finished:
			_act(unit)
	if _you_fights and commander.is_alive() and not finished:
		_act_you()
	_check_end()
	_sync_spots()
	if not finished and tick % turn_ticks() == 0:
		_next_turn()
	return _take_events()


## The turn is over: World End, then skills charge and the player plays again.
func _next_turn() -> void:
	_end_of_turn()
	_check_end()
	if finished:
		return
	_world_end()
	if finished:
		return
	if trick_rules != null:
		trick_rules.on_turn_end(self)
		if finished:
			return
	skill_rules.on_turn_end(self)
	ultimates.on_turn_end()
	_emit("turn_end", {"turn": turn})
	planning = true
	counts.cards_this_turn = 0
	_charge_turn()
	_count_down_statuses()
	turn += 1
	if ban_rules != null:
		ban_rules.on_turn(self)
	EnemyPlans.draw_targets(self)
	_emit("turn_start", {"turn": turn})
	if trick_rules != null:
		trick_rules.on_turn(self)


## What happens once per turn, while the turn that ends is still running.
func _end_of_turn() -> void:
	for unit in units + ([commander] as Array[BattleUnit]):
		unit.flags.erase("overheal_block") # Overheal gives 1 Block once per turn.
	if tile_rules != null:
		tile_rules.on_turn_end(self)
	for unit in companions:
		_tick_regen(unit)
	_ticking = true
	for unit in _all_living():
		_turn_statuses(unit)
		_tick_regen(unit)
		_tick_spot(unit)
	_ticking = false
	if hero_rules != null and not finished:
		hero_rules.on_turn_end(self)
	if relic_rules != null:
		relic_rules.on_turn_end(self)
	if not finished:
		_relic_hook(func(effect: RelicEffect) -> bool: return effect.on_turn(self, turn))
		if rules.energy_regen_turns > 0 and turn % rules.energy_regen_turns == 0:
			_emit("energy_regen", {"amount": 1})
	_tick_mods()


## One turn of charge for every living unit with a bar. A waiting card does not charge the next;
## stun and relics stop it as they stop all charge.
func _charge_turn() -> void:
	for unit in units + ([commander] as Array[BattleUnit]) + companions:
		if unit.max_mana <= 0 or not unit.is_alive() or is_silenced(unit) or _held.has(unit) or _casting.has(unit) \
				or _is_jailed(unit):
			continue
		var amount := _turn_charge(unit)
		if unit.companion:
			_fill(unit, amount)
		else:
			gain_mana(unit, amount)
	for i in player_skills.size():
		var full := player_skills[i].data.player_charge_turns() # 0 for an ultimate
		if _player_charge[i] < full and not is_own_skill_locked(i):
			_player_charge[i] += 1
			if _player_charge[i] == full:
				_emit("player_skill_ready", {"index": i})


## Relics that changed the mana regeneration ("mregen") and buff tiles change this.
func _turn_charge(unit: BattleUnit) -> int:
	return maxi(roundi(GameRules.CHARGE_PER_TURN * unit.charge_rate * maxf(1.0 + unit.bonus_of("mregen") / 100.0, 0.0)), 0)


## Turns the next skill of `unit` needs: 2 for a Detonate or a heavy skill, else 1.
func charge_turns(unit: BattleUnit) -> int:
	if not unit.hero_skills.is_empty():
		var entry := _hero_entry(unit, unit.next_skill)
		if entry.has("fusion"):
			return entry["fusion"].charge if entry["fusion"] is HeroMoveData else 1
		return HeroSkill.charge_turns(entry["index"])
	if not unit.ability_effects.is_empty() or not unit.part_ability.is_empty():
		var size := unit.data.ability_mana if unit.data != null else 0
		return 3 if size >= rules.slow_ability_mana else 2 if size >= rules.heavy_ability_mana else 1
	if not unit.skill_casts.is_empty() and unit.skill_casts[0]["combo_type"] == CardData.ComboType.DETONATE:
		return 2
	return 1


## Sizes the bar for the next skill; call after that changed.
func set_bar(unit: BattleUnit) -> void:
	if unit.max_mana <= 0:
		return
	var size := maxi(roundi(charge_turns(unit) * GameRules.CHARGE_PER_TURN * unit.charge_factor), 1)
	if size == unit.max_mana:
		return
	unit.max_mana = size
	if not _held.has(unit):
		unit.mana = mini(unit.mana, size - 1)
	_emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": size})


## Every running tick: full bars cast (or become a card), fallen units lose their card, and without
## hold_skills waiting cards are cast.
func _tick_bars() -> void:
	for unit in units + companions + ([commander] as Array[BattleUnit]):
		if finished:
			return
		if _held.has(unit):
			if not unit.companion and not unit.is_alive():
				_drop_card(unit)
			elif not hold_skills and _playable(unit):
				var saved: int = _held[unit]["saved"]
				_remove_card(unit, false)
				_cast_held(unit, saved)
		elif unit.max_mana > 0 and unit.mana >= unit.max_mana:
			_release(unit)


## A full bar: a skill card for your side with hold_skills, else it casts now.
func _release(unit: BattleUnit) -> void:
	if finished or not unit.is_alive() or unit.flags.has("taken") or _casting.has(unit) or not _playable(unit) \
			or (bond_rules != null and bond_rules.entranced(self, unit)):
		return
	if _holds(unit):
		_hold(unit)
		return
	var carry := mini(unit.charge_carry, unit.max_mana - 1)
	unit.charge_carry = 0
	unit.mana = 0
	unit.mana = carry
	_cast_or_walk(unit, NO_AIM, carry)


func _holds(unit: BattleUnit) -> bool:
	return hold_skills and unit.team == Team.PLAYER and not next_cast(unit).is_empty()


func _hold(unit: BattleUnit) -> void:
	_held[unit] = {"saved": mini(unit.charge_carry, unit.max_mana - 1), "since": turn}
	unit.charge_carry = 0
	_emit("skill_ready", {"unit": unit.id})


## What the unlock goals count (RunState.note_fight), once the fight is over.
func unlock_facts() -> Dictionary:
	return skill_rules.unlock_facts(self)


## Runs until the end without spells. Used by tests and balance reports.
func run_to_end() -> String:
	start()
	while not finished:
		end_turn()
		step()
	return winner


## Whether a hero still fights on the board; totems don't count.
func _has_fighters() -> bool:
	return living(Team.PLAYER).any(func(u: BattleUnit) -> bool: return not u.is_totem())


## Your heroes on the board are gone or held hostage: You are your own ally and the target of the enemies.
func _stands_alone() -> bool:
	return not living(Team.PLAYER).any(func(u: BattleUnit) -> bool:
		return not u.is_totem() and (ban_rules == null or ban_rules.hostage != u))


## Enemies that keep the fight going; a bomb is none.
func _enemies_left() -> bool:
	return living(Team.ENEMY).any(func(u: BattleUnit) -> bool: return not u.flags.has(TrickRules.BOMB))


## True when only waiting is left: no living heroes, no companions, You have no gear that fights
## and no card in `hand` can be cast, now or once enough energy has come in. A frozen card comes back.
func nothing_left_to_do(hand: Array[CardInstance]) -> bool:
	if finished or recipes.is_full() or recipes.is_waiting() or _you_fights or not player_skills.is_empty() or _has_fighters() \
			or companions.any(func(u: BattleUnit) -> bool: return u.max_mana > 0):
		return false
	for card in hand:
		if card.data.is_castable() and card.get_cost() + extra_cost(card) <= rules.max_energy \
				and (ban_rules == null or ban_rules.card_refusal(self, card) == ""):
			return false
	return true


## Runs the rest of the fight at once, with the same result as watching it. Pauses when
## a card is drawn or a hero returns, because then the player may have something to do again.
## Returns only the events that still matter, plus one HP change and one move per unit.
func skip_to_end() -> Array[Dictionary]:
	var hp_before: Dictionary = {}
	var cell_before: Dictionary = {}
	for unit in everyone():
		hp_before[unit] = unit.hp
		cell_before[unit] = unit.cell
	var kept: Array[Dictionary] = []
	var paused := false
	# Nobody is there to play skill cards: waiting ones are cast now, new ones at once.
	var holding := hold_skills
	hold_skills = false
	# It stops between two turns, where the player can play again.
	while not finished and not (paused and planning):
		end_turn()
		for event in step():
			if event["type"] in SKIP_KEEPS:
				kept.append(event)
			paused = paused or event["type"] == "draw_request"
		paused = paused or _has_fighters()
	hold_skills = holding
	for unit: BattleUnit in hp_before:
		if unit.hp != hp_before[unit]:
			report_hp(unit, "Skipped", unit.hp - hp_before[unit])
	for unit: BattleUnit in cell_before:
		if unit.is_alive() and unit.cell != cell_before[unit]:
			_emit("move", {"unit": unit.id, "cell": unit.cell})
	var out := _take_events()
	out.append_array(kept)
	return out


## Plays a spell card now. Returns false while the turn runs or when the battle is over.
## `aim` is the center of an aimed card's area in cell units; NO_AIM picks best_aim().
## `focus` is the clicked unit: a hero or You for SELF effects, else who a single-target effect hits.
func play_spell(card: CardInstance, focus: BattleUnit = null, aim: Vector2 = NO_AIM) -> bool:
	if finished or not planning or card_refusal(card) != "":
		return false
	var radius := spell_radius(card)
	if not card.data.is_aimed():
		aim = NO_AIM
	elif aim == NO_AIM:
		aim = best_aim(card) if focus == null else Vector2(focus.cell)
	command_log.append({"tick": tick, "turn": turn, "card": String(card.data.id), "level": card.level,
		"focus": focus.id if focus != null else "", "aim": aim})
	cards_played += 1
	_chosen = focus if focus != null and focus.is_alive() else null
	_spell_focus = _chosen if _chosen != null and _chosen.team == Team.PLAYER and not card.data.is_aimed() else null
	_emit("spell", {"name": card.get_display_name(), "card_id": String(card.data.id),
		"aim": aim, "radius": radius, "shape": card.data.aim_shape})
	var outer_skill := begin_skill()
	var from_hand := not is_own_skill(card)
	if from_hand:
		ultimates.on_played(self, &"card", card.data.combo_type)
		skill_rules.count_spell(int(card.data.element))
		if not is_bond_card(card):
			if ban_rules != null:
				ban_rules.pay_toll(self)
			if trick_rules != null:
				trick_rules.on_card(self)
	_count_card(_combo_element(card.data), card.data.cost, card.data.combo_type)
	if relic_rules != null and from_hand:
		relic_rules.elements.on_card(self, relic_rules, int(card.data.element))
	var casts := 1 + card.perk_bonus(&"spell_echo") + (1 if from_hand and skill_rules.take_echo() else 0)
	if totem_rules != null and not card.data.ultimate:
		casts += totem_rules.on_spell(self, card.data)
	var extra: Array[Dictionary] = []
	var prism := 0.0
	if from_hand and fusion_rules != null:
		extra = fusion_rules.moves.repeats(self, card, _chosen)
	if from_hand and hero_rules != null:
		prism = hero_rules.prism_share(self)
	var clicked := _chosen
	var element_relics: ElementRelics = relic_rules.elements if relic_rules != null and from_hand else null
	if element_relics != null:
		element_relics.before_card(relic_rules)
	_resolve_spell(card, aim, radius, from_hand, casts)
	for again in extra:
		if not finished:
			_play_again(card, again["focus"], again["element"], 1.0)
	if prism > 0.0 and not finished:
		_play_again(card, clicked, -1, prism)
	if from_hand and fusion_rules != null and not finished:
		fusion_rules.moves.note_card(self, card, clicked)
	if element_relics != null:
		if element_relics.repeats_card(self, relic_rules, int(card.data.element)):
			_play_again(card, clicked, -1, 1.0)
		element_relics.after_card(self, relic_rules, int(card.data.element))
	_chosen = null
	_spell_focus = null
	end_skill(outer_skill)
	_end_detonate()
	_relic_hook(func(effect: RelicEffect) -> bool: return effect.on_card_played(self))
	if bond_rules != null:
		bond_rules.on_card_played(self, card)
	counts.cards_this_turn += 1
	if hero_rules != null and from_hand and not finished:
		hero_rules.on_card(self, card)
	_check_end()
	_sync_spots()
	return true


## The effects of a card, `casts` times; everything that was resolving goes on afterwards.
func _resolve_spell(card: CardInstance, aim: Vector2, radius: float, from_hand: bool, casts: int) -> void:
	var before := [_source, _current_element, _magic, _caster, _aim, _aim_radius, _aim_shape, _aim_enemies, _total, _spell, _chosen,
		_spell_focus, gold_rules.casting]
	_source = FightSources.source(&"spell", card.data.id, card.data.display_name, commander)
	_row(_source)["uses"] += 1
	_current_element = card.data.element
	_magic = true
	_caster = commander
	_aim = aim
	_aim_radius = radius
	_aim_shape = card.data.aim_shape
	_aim_enemies = card.data.aims_at_enemies()
	_total = from_hand and skill_rules.wide
	if _total and aim != NO_AIM:
		_aim_radius = PlayerSkillRules.WHOLE_FIELD
		_aim_shape = CardData.AimShape.CIRCLE
	_spell = {"card": String(card.data.id), "effects": card.data.effects, "group": card.data.spell_group,
		"level": card.effect_level(), "touched": [], "healed": [], "factor": 1.0, "hits": [], "deaths": counts.enemy_deaths,
		"team_hit": _team_hit() if from_hand and card.data.moves.is_empty() else 0, "helped": {}}
	gold_rules.casting = card
	for _cast in casts:
		if not card.data.moves.is_empty():
			var hero := unit_of(card)
			if hero != null and not finished:
				fusion_rules.moves.play(fusion_rules, self, hero, card.data)
			continue
		for i in card.data.effects.size():
			if card.data.effects[i] == null:
				continue
			_current_element = element_override if element_override >= 0 else card.data.effect_element(i)
			_spell["factor"] = _spell_factor(card.data, _current_element)
			# Two copies of one spell share their effects; as halves they still add up.
			if card.data.is_merged_spell():
				_spell["index"] = i
			card.data.effects[i].apply(self, commander, card.effect_level() - 1)
	_current_element = card.data.element
	gold_rules.casting = null
	if totem_rules != null:
		totem_rules.after_spell(self, _spell["hits"])
	if card.data.linger_turns > 0 and _aim != NO_AIM:
		linger_rules.add(self, card, casts)
	var merge_combo := card.data.merge_combo()
	if merge_combo != null:
		_cast_pair(merge_combo, &"merge", card.effect_level())
	if _spell_level(CardData.SpellGroup.BUFF) >= 3:
		for unit: BattleUnit in _spell["touched"]:
			if unit.team == Team.PLAYER and unit.is_alive():
				add_mana(unit, GameRules.charge_share(10))
	_spell = {}
	_total = false
	_aim = NO_AIM
	_chosen = null
	for perk in card.perks:
		for effect in perk.cast_effects:
			if effect != null:
				effect.apply(self, commander, 0)
	_caster = null
	_magic = false
	_current_element = -1
	_source = before[0]
	_current_element = before[1]
	_magic = before[2]
	_caster = before[3]
	_aim = before[4]
	_aim_radius = before[5]
	_aim_shape = before[6]
	_aim_enemies = before[7]
	_total = before[8]
	_spell = before[9]
	_chosen = before[10]
	_spell_focus = before[11]
	gold_rules.casting = before[12]


## The card once more, at a share of its strength, on `focus` and in another element (-1 = its own).
func _play_again(card: CardInstance, focus: BattleUnit, element: int, share: float) -> void:
	var before := [element_override, _repeat_factor, _chosen, _spell_focus]
	element_override = element
	_repeat_factor *= share
	_chosen = focus if focus != null and focus.is_alive() else null
	_spell_focus = _chosen if _chosen != null and _chosen.team == Team.PLAYER and not card.data.is_aimed() else null
	var aim := NO_AIM
	if card.data.is_aimed():
		aim = best_aim(card) if _chosen == null else Vector2(_chosen.cell)
	_emit("spell", {"name": card.get_display_name(), "card_id": String(card.data.id), "aim": aim, "radius": spell_radius(card),
		"shape": card.data.aim_shape})
	_resolve_spell(card, aim, spell_radius(card), true, 1)
	element_override = before[0]
	_repeat_factor = before[1]
	_chosen = before[2]
	_spell_focus = before[3]


## A card resolves again for free, without counting as played (Open Grave).
func resolve_again(card: CardInstance, focus: BattleUnit, element: int) -> void:
	_play_again(card, focus, element, 1.0)


## What the first hit of a plain card on each enemy gets on top: the highest ATTACK or MAGIC of your heroes.
func _team_hit() -> int:
	var best := 0
	for unit in units:
		if unit.kit and unit.is_alive() and unit.team == Team.PLAYER:
			best = maxi(best, maxi(unit.attack, unit.skill_magic))
	return best


## An enemy died since the spell that resolves now was played, also by what it set off.
func spell_killed() -> bool:
	return not _spell.is_empty() and counts.enemy_deaths > int(_spell.get("deaths", counts.enemy_deaths))


## Radius of an aimed card (half the thickness of a line) with everything that widens it; 0 = not aimed.
func spell_radius(card: CardInstance) -> float:
	if not card.data.is_aimed():
		return 0.0
	return card.data.aim_radius * (totem_rules.area_factor(card.data) if totem_rules != null else 1.0)


## Factor on the damage of a spell's effects of `element`.
func _spell_factor(data: CardData, element: int) -> float:
	var factor := 1.0 + GameRules.SAME_ELEMENT_MERGE_BONUS / 100.0 if data.has_same_element_bonus() else 1.0
	if hero_rules != null:
		factor *= hero_rules.water_factor(self, element)
	return factor * card_power * (totem_rules.power_factor(element) if totem_rules != null else 1.0)


## The element a card counts as in the combo: of a merged spell the half that fits, the first
## one when both or none do.
func _combo_element(data: CardData) -> int:
	if not data.is_merged_spell():
		return int(data.element)
	var first := int(data.halves[0].element)
	var second := int(data.halves[1].element)
	return second if mult.fits(second) and not mult.fits(first) else first


## What playing this card now adds to the Mult: the order and the open windows of the charms.
## Changes nothing and rolls no dice.
func mult_gain(card: CardInstance, aim: Vector2 = NO_AIM) -> float:
	if finished:
		return 0.0
	return outlook(card, aim)["gain"]


## What playing this card now does to the combo; changes nothing and rolls no dice:
## {"gain": change of the Mult, "mult": what it hits with, "after": the Mult afterwards, "breaks",
## "kind": &"bridge" / &"break" / &"" and the skill of that pair: "skill" (id), "skill_name", "skill_text"}.
func outlook(card: CardInstance, aim: Vector2 = NO_AIM) -> Dictionary:
	return _outlook(_combo_element(card.data), card.data.cost, card.data.combo_type)


## outlook() of the skill card of `unit`.
func outlook_skill(unit: BattleUnit, aim: Vector2 = NO_AIM) -> Dictionary:
	var card := next_cast(unit)
	return _outlook(card["element"], 0, card["combo_type"], hero_pairs)


func _outlook(element: int, cost: int, type: int, pairs := true) -> Dictionary:
	var hits := mult.preview(element, cost, type)
	var detonates := type == CardData.ComboType.DETONATE
	var after := 1.0 if detonates and not mult.detonate_keeps else hits
	var link := mult.link_of(element, type)
	var pair := _pair_of(link) if pairs else null
	return {"gain": after - mult.value(), "mult": hits * (mult.detonate_factor() if detonates else 1.0), "after": after,
		"breaks": mult.breaks(element, type), "kind": link["kind"] if pair != null else &"",
		"skill": pair.id if pair != null else &"", "skill_name": pair.display_name if pair != null else "",
		"skill_text": pair.build_description(_pair_level()) if pair != null else ""}


func _pair_of(link: Dictionary) -> SkillComboData:
	if link.is_empty():
		return null
	for pair: SkillComboData in (bridges if link["kind"] == &"bridge" else combos):
		if pair.matches(link["from"], link["to"]):
			return pair
	return null


## The skills of element pairs grow with the world.
func _pair_level() -> int:
	return maxi(_act_number, 1) * 2 - 1


## A card is played: the order and the Mult, then the skill of the two elements it linked (with `pairs`).
func _count_card(element: int, cost: int, type: int, pairs := true) -> void:
	var link := mult.link_of(element, type)
	var pair := _pair_of(link) if pairs else null
	mult.count_card(element, cost, type)
	charm_rules.on_card()
	if ban_rules != null:
		ban_rules.on_card(self, type)
	if boss_rules != null:
		boss_rules.on_card(self, element, type)
	if boss_skills != null:
		boss_skills.on_card(element)
	if pair != null:
		_cast_pair(pair, link["kind"])


## The Detonate that was just played is done.
func _end_detonate() -> void:
	if mult.end_detonate() and relic_rules != null:
		relic_rules.elements.on_detonate(self, relic_rules)


## You cast the skill of a break, a Bridge or a merged spell (`level`, 0 = that of the world).
## It leaves no marks and sets off no reactions.
func _cast_pair(pair: SkillComboData, kind: StringName, level: int = 0) -> void:
	if finished:
		return
	if level <= 0:
		level = _pair_level()
	var foes := living(Team.ENEMY)
	var target: BattleUnit = null
	if not foes.is_empty():
		target = chosen_foe()
		if target == null:
			target = _closest_to_aim(foes) if _aim != NO_AIM and _aim_enemies else _closest_to_source(commander, foes)
	var shape := _effect_shape(pair.effects)
	_emit("skill", {"unit": commander.id, "name": pair.display_name, "fx": _combo_fx(pair), "combo": true, "kind": kind,
		"aoe": shape["aoe"], "allies": shape["allies"], "target": target.id if target != null else ""})
	var previous := [_current_element, _magic, _caster, _spell_focus, _aim, _spell, _source, _no_marks, _chosen]
	_source = FightSources.source(&"reaction", pair.id, pair.display_name, commander)
	_row(_source)["uses"] += 1
	_spell = {}
	_current_element = pair.element_a
	_magic = true
	_caster = commander
	_spell_focus = null
	_aim = NO_AIM
	_chosen = null
	_no_marks = true
	var outer_skill := begin_skill()
	for effect in pair.effects:
		if effect != null:
			effect.apply(self, commander, level - 1, target if effect.targets_enemies() else null)
	end_skill(outer_skill)
	if relic_rules != null and not finished:
		relic_rules.on_pair(self, pair)
	_current_element = previous[0]
	_magic = previous[1]
	_caster = previous[2]
	_spell_focus = previous[3]
	_aim = previous[4]
	_spell = previous[5]
	_source = previous[6]
	_no_marks = previous[7]
	_chosen = previous[8]


## Living units an aimed card would hit with its area at `aim`: not everyone inside when it only
## picks some of them (a random pick shows all it can choose from). `chosen` is the clicked unit.
func aim_targets(card: CardInstance, aim: Vector2, chosen: BattleUnit = null) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if not card.data.is_aimed():
		return result
	var enemies := card.data.aims_at_enemies()
	var side := living(Team.ENEMY if enemies else Team.PLAYER)
	var inside := _in_area(side, aim, spell_radius(card), card.data.aim_shape)
	for effect in card.data.effects:
		if effect == null or effect.targets_enemies() != enemies:
			continue
		for unit in _aim_picks(effect, inside, aim, chosen):
			if not result.has(unit):
				result.append(unit)
	# A player without fighters is their own ally, wherever they aim.
	if not enemies and _stands_alone() and commander.is_alive():
		result.append(commander)
	return result


## The units `inside` the area that `effect` picks, like get_targets() does.
func _aim_picks(effect: Effect, inside: Array[BattleUnit], aim: Vector2, chosen: BattleUnit) -> Array[BattleUnit]:
	match effect.target:
		Effect.Target.ENEMY, Effect.Target.ALLY:
			var rest := inside.duplicate()
			var result: Array[BattleUnit] = []
			while result.size() < effect.target_count and not rest.is_empty():
				var next := chosen if rest.has(chosen) else _closest_to(rest, aim)
				result.append(next)
				rest.erase(next)
			return result
		Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY, Effect.Target.WEAKEST_ENEMY, \
				Effect.Target.STRONGEST_ENEMY, Effect.Target.FULLEST_ENEMY:
			return _pick(inside, effect.target, effect.target_count, chosen)
		Effect.Target.SELF:
			return []
	return inside


## The enemy the player clicked for what is being played, or null.
func chosen_foe() -> BattleUnit:
	return _chosen if _chosen != null and _chosen.is_alive() and _chosen.team == Team.ENEMY else null


## Units to click one of when playing `card`, which has no area to aim: enemies for a card that hits
## one of them, heroes and You for one that goes on a chosen hero. Empty = it is played at once.
func card_picks(card: CardInstance) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if card.data.is_aimed() or not card.data.is_castable():
		return result
	for move in card.data.moves:
		for unit in _move_picks(move, unit_of(card)):
			if not result.has(unit):
				result.append(unit)
	if Effect.any_picks_enemy(card.data.effects):
		result.append_array(living(Team.ENEMY))
	if is_own_skill(card):
		# Skills of the Player are about the Player, but for the one that calls a hero.
		if PlayerSkillRules.mode_of(card.data) == PlayerSkillEffect.Mode.WAR_HORN:
			result.append_array(skill_rules.callable_heroes(self))
	elif card.data.needs_target() and not living(Team.PLAYER).is_empty():
		result.append_array(living(Team.PLAYER))
		result.append(commander)
	return result


## Who you can click for a CARD, SKILL or ULTIMATE.
func _move_picks(move: HeroMoveData, unit: BattleUnit) -> Array[BattleUnit]:
	match move.pick:
		HeroMoveData.Pick.ENEMY:
			return living(Team.ENEMY)
		HeroMoveData.Pick.HERO, HeroMoveData.Pick.OTHER_HERO:
			var heroes := living(Team.PLAYER)
			heroes.assign(heroes.filter(func(u: BattleUnit) -> bool:
				return not u.is_totem() and (u != unit or move.pick == HeroMoveData.Pick.HERO)))
			return heroes
	return [] as Array[BattleUnit]


## The same for the next skill of `unit` when it has no shape to aim: enemies when a fusion or gear
## skill or an ability hits one of them, heroes in reach when it helps the weakest one.
func skill_picks(unit: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if not skill_aim(unit).is_empty():
		return result
	var at_enemy := Effect.any_picks_enemy(unit.ability_effects) \
		or (not unit.part_ability.is_empty() and Effect.any_picks_enemy(unit.part_ability["effects"])) \
		or unit.skill_casts.any(func(cast: Dictionary) -> bool: return Effect.any_picks_enemy(cast["effects"]))
	if not unit.hero_skills.is_empty():
		var entry := _hero_entry(unit, unit.next_skill)
		if entry.has("fusion") and entry["fusion"] is HeroMoveData:
			result.append_array(_move_picks(entry["fusion"], unit))
			at_enemy = at_enemy and not result.any(func(u: BattleUnit) -> bool: return u.team == Team.ENEMY)
		elif entry.has("fusion"):
			at_enemy = at_enemy or FusionRules.PICKS.has(entry["fusion"].id)
		else:
			var skill: Dictionary = HeroSkill.TEMPLATES[entry["index"]]
			if (skill.has("shield") or skill.has("heal") or skill.get("buff", "") == "allies") and not unit.companion \
					and (entry["unit"] as UnitData).hero_class.support_reach == HeroClassData.Reach.WEAKEST_ALLY:
				result.append_array(_support_picks(unit))
	if at_enemy:
		result.append_array(living(Team.ENEMY))
	return result


## Heroes within the cast range of `unit`.
func _support_picks(unit: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	result.assign(living(unit.team).filter(func(u: BattleUnit) -> bool: return _in_reach(unit.cell, Vector2(u.cell), _cast_range(unit))))
	return result


## Where to aim when nobody does (a cell; lines and circles smaller than a cell also try half cells): most units in the area, then most missing HP (heals)
## or closest to your side, then the best centered. Does not use the rng.
func best_aim(card: CardInstance) -> Vector2:
	if PlayerSkillRules.mode_of(card.data) == PlayerSkillEffect.Mode.BANNER:
		return Vector2(skill_rules.banner_spot(self, card.data, NO_AIM))
	var enemies := card.data.aims_at_enemies()
	var side := living(Team.ENEMY if enemies else Team.PLAYER)
	var heals := card.data.effects.any(func(e: Effect) -> bool:
		return (e is HealEffect or e is ReviveEffect) and not e.targets_enemies())
	var wanted := _wanted_target(card.data, side, enemies, heals)
	var best := Vector2(BOARD_WIDTH / 2, 2 if enemies else PLAYER_FIRST_ROW + 2)
	var best_score: Array = []
	var radius := spell_radius(card)
	# A line or a small circle that hits everyone inside can sit between cells to cover more.
	var small := card.data.aim_shape == CardData.AimShape.CIRCLE and radius < 1.0 \
		and card.data.effects.any(func(e: Effect) -> bool: return e != null and e.target == Effect.Target.ALL_ENEMIES)
	var step_x := 0.5 if small or card.data.aim_shape == CardData.AimShape.COLUMN else 1.0
	var step_y := 0.5 if small or card.data.aim_shape == CardData.AimShape.ROW else 1.0
	for row in int((BOARD_HEIGHT - 1) / step_y) + 1:
		for column in int((BOARD_WIDTH - 1) / step_x) + 1:
			var spot := Vector2(column * step_x, row * step_y)
			var hit := _in_area(side, spot, radius, card.data.aim_shape)
			if hit.is_empty():
				continue
			var priority := 0
			var spread := 0.0
			for unit in hit:
				priority += unit.max_hp - unit.hp if heals else unit.cell.y
				spread += spot.distance_squared_to(Vector2(unit.cell))
			var has_wanted := 0
			var near := 0.0
			if not wanted.is_empty():
				var unit: BattleUnit = wanted["unit"]
				has_wanted = int(hit.has(unit))
				if wanted["center"]:
					near = -spot.distance_squared_to(Vector2(unit.cell))
			# Compared in order, higher wins.
			var score: Array = [has_wanted, near, hit.size(), priority, -spread, spot.y, -absf(spot.x - BOARD_WIDTH / 2), -spot.x]
			if best_score.is_empty() or score > best_score:
				best = spot
				best_score = score
	return best


## The one unit a single-target card must reach: {"unit", "center": aim right at it}; empty = none.
func _wanted_target(data: CardData, side: Array[BattleUnit], enemies: bool, heals: bool) -> Dictionary:
	if side.is_empty():
		return {}
	for effect in data.effects:
		if effect == null or effect.targets_enemies() != enemies:
			continue
		var kind := effect.target
		var center := false
		if kind == Effect.Target.ALLY and not heals:
			kind = Effect.Target.STRONGEST_ALLY
			center = true
		elif kind == Effect.Target.ENEMY and (effect is StatModEffect or effect is ManaEffect or effect is CorruptEffect):
			kind = Effect.Target.STRONGEST_ENEMY
			center = true
		elif kind == Effect.Target.ALLY:
			kind = Effect.Target.WEAKEST_ALLY
			center = true
		elif not kind in [Effect.Target.WEAKEST_ENEMY, Effect.Target.STRONGEST_ENEMY, Effect.Target.FULLEST_ENEMY,
				Effect.Target.STRONGEST_ALLY]:
			continue
		return {"unit": _ranked(side, kind), "center": center}
	return {}


## The first of `candidates` that is the weakest, strongest or fullest.
func _ranked(candidates: Array[BattleUnit], kind: Effect.Target) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		match kind:
			Effect.Target.WEAKEST_ALLY, Effect.Target.WEAKEST_ENEMY:
				if unit.hp * best.max_hp < best.hp * unit.max_hp:
					best = unit
			Effect.Target.STRONGEST_ALLY, Effect.Target.STRONGEST_ENEMY:
				if unit.attack > best.attack:
					best = unit
			Effect.Target.FULLEST_ENEMY:
				if unit.mana * maxi(best.max_mana, 1) > best.mana * maxi(unit.max_mana, 1):
					best = unit
	return best


## A cone starts at `origin` and points at `center`; with `center` on the origin, to `forward`.
func _in_area(candidates: Array[BattleUnit], center: Vector2, radius: float, shape: CardData.AimShape,
		origin: Vector2 = Vector2.ZERO, forward: Vector2 = Vector2.UP, half_length: float = INF) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	var direction := center - origin
	if direction.length() <= AIM_EPSILON:
		direction = forward
	for unit in candidates:
		var cell := Vector2(unit.cell)
		var distance: float
		match shape:
			CardData.AimShape.ROW:
				if absf(cell.x - center.x) > half_length + AIM_EPSILON:
					continue
				distance = absf(cell.y - center.y)
			CardData.AimShape.COLUMN:
				if absf(cell.y - center.y) > half_length + AIM_EPSILON:
					continue
				distance = absf(cell.x - center.x)
			CardData.AimShape.CONE:
				var to_cell := cell - origin
				if absf(direction.angle_to(to_cell)) > deg_to_rad(CONE_HALF_ANGLE) + AIM_EPSILON:
					continue
				distance = to_cell.length()
			_:
				distance = cell.distance_to(center)
		if distance <= radius + AIM_EPSILON:
			result.append(unit)
	return result


## A curse card was drawn: its effects hit your side. Source is the player.
func trigger_curse(card: CardInstance) -> void:
	if finished:
		return
	command_log.append({"tick": tick, "turn": turn, "curse": true, "card": String(card.data.id), "level": card.level})
	_emit("curse", {"name": card.get_display_name(), "card_id": String(card.data.id)})
	var previous_source := _source
	_source = {}
	_current_element = CardData.Element.NEUTRAL
	_caster = commander
	for effect in card.data.effects:
		if effect != null:
			effect.apply(self, commander, 0)
	_source = previous_source
	_caster = null
	_current_element = -1
	_check_end()
	_sync_spots()


func take_events() -> Array[Dictionary]:
	return _take_events()


func _act(unit: BattleUnit) -> void:
	if unit.flags.has("wake"):
		return
	if unit.stun_ticks > 0:
		# Cooldowns stand still while stunned.
		unit.stun_ticks -= 1
		if unit.stun_ticks == 0:
			_end_stun(unit)
		return
	unit.stun_immune_ticks = maxi(unit.stun_immune_ticks - 1, 0)
	if unit.is_totem() or unit.flags.has(TrickRules.BOMB) or (bond_rules != null and bond_rules.entranced(self, unit)):
		return
	unit.attack_cooldown -= 1
	unit.move_cooldown -= 1
	if is_walking_to_cast(unit):
		_walk_to_cast(unit)
		return
	if skill_rules.draws(unit):
		# Come at Me: it goes for You at once, from wherever it stands.
		if unit.attack_cooldown <= COOLDOWN_EPSILON:
			_restart_cooldown(unit, _attack_interval(unit))
			_attack(unit, commander)
		return
	if unit.flags.has("prey") and _hunt(unit):
		return
	var hunts := is_hunter(unit)
	if hunts:
		unit.target = _hunter_aim(unit)
	var ordered := ordered_target(unit)
	if ordered != null:
		unit.target = ordered
	var flies := hunts and unit.target == null and unit.data.hunt == UnitData.Hunt.PLAYER
	if not flies and (unit.target == null or not unit.target.is_alive() or unit.target.flags.has("wake")):
		unit.target = _find_target(unit)
	# A hero that cannot walk does not wait for a target out of reach.
	if tile_rules != null and tile_rules.stands_still(unit) and unit.target != null \
			and _distance(unit.cell, unit.target.cell) > unit.attack_range:
		unit.target = _find_target(unit)
	var taunt := fusion_rules.taunter(self, unit) if fusion_rules != null else null
	if taunt == null and totem_rules != null:
		taunt = totem_rules.taunter(self, unit)
	if taunt != null:
		unit.target = taunt
	var siege := fusion_rules != null and fusion_rules.sieging(unit)
	var foe := unit.target
	if foe == null:
		# No heroes left, or it flies past them: enemies walk up to the player and hit. They wait while one is only hidden.
		if unit.team == Team.ENEMY and (flies or fusion_rules == null or not fusion_rules.any_hidden(self)) \
				and (bond_rules == null or not bond_rules.hidden()):
			_advance_on_player(unit)
		return
	unit.flags.erase("at_player")
	if hero_rules != null and hero_rules.rests(unit):
		return
	if siege or _distance(unit.cell, foe.cell) <= unit.attack_range:
		if unit.attack_cooldown <= COOLDOWN_EPSILON:
			_restart_cooldown(unit, _attack_interval(unit))
			if unit.summoned:
				fusion_rules.summon_attack(self, unit, foe)
				return
			if relic_rules != null:
				if relic_rules.intercept(self, unit, foe):
					return
				foe = relic_rules.attack_target(self, unit, foe)
			_attack(unit, foe)
	elif unit.attack_cooldown <= COOLDOWN_EPSILON and unit.move_cooldown <= 0:
		if tile_rules != null and tile_rules.stands_still(unit):
			return
		var from := unit.cell
		_move_towards(unit, foe.cell)
		if unit.cell != from:
			_pay_step(unit)
		else:
			unit.move_cooldown = unit.move_ticks # Blocked: look again in a moment.


## A step of one cell uses up one attack: walking and hitting share one clock. Slow units never
## take longer than a turn / rules.min_steps_per_turn; walking bonuses keep their ratio.
func _pay_step(unit: BattleUnit) -> void:
	var factor := 1.0 if tile_rules == null else tile_rules.step_factor(self, unit)
	if perk_rules != null and perk_rules.standing(unit):
		factor *= 0.5
	var longest := turn_ticks() / maxf(rules.min_steps_per_turn, 0.01)
	_restart_cooldown(unit, minf(_attack_interval(unit), longest) * factor)


## Walks into attack range of PLAYER_CELL. An enemy that cannot get any closer, because the
## cells are taken or missing, hits from where it stands, so a fight never hangs.
func _advance_on_player(unit: BattleUnit) -> void:
	if _distance(unit.cell, PLAYER_CELL) <= unit.attack_range:
		unit.flags["at_player"] = true
	elif unit.attack_cooldown <= COOLDOWN_EPSILON and unit.move_cooldown <= 0:
		var step_to := _step_to_player(unit)
		if step_to != unit.cell:
			unit.flags.erase("at_player")
			# NOWHERE or a taken cell: a comrade is in the way for a moment.
			if step_to != NOWHERE and unit_at(step_to) == null:
				place_unit(unit, step_to)
				_pay_step(unit)
			return
		# Stuck: look for a way again after a step's time.
		unit.move_cooldown = unit.move_ticks
		unit.flags["at_player"] = true
	elif not unit.flags.has("at_player"):
		return
	if unit.attack_cooldown <= COOLDOWN_EPSILON:
		_restart_cooldown(unit, _attack_interval(unit))
		_attack(unit, commander)


## The first step towards a cell from which `unit` is closer to being in range of the player:
## unit.cell when there is none, NOWHERE or a taken cell when it has to wait.
func _step_to_player(unit: BattleUnit) -> Vector2i:
	var free := _search_player(unit, false)
	if free["short"] <= 0:
		return free["step"]
	var waiting := _search_player(unit, true)
	if waiting["short"] < free["short"]:
		return waiting["step"] if unit_at(waiting["step"]) == null else NOWHERE
	return free["step"]


## Breadth-first over the floor: the reachable cell that leaves the fewest cells between
## `unit` and attack range, then the fewest steps. With `past_walkers` it also goes through
## comrades closer to the player that are still on their way (so two never wait on each other).
func _search_player(unit: BattleUnit, past_walkers: bool) -> Dictionary:
	var best := {"step": unit.cell, "short": _distance(unit.cell, PLAYER_CELL) - unit.attack_range}
	var own := _distance(unit.cell, PLAYER_CELL)
	var first: Dictionary = {unit.cell: unit.cell} ## Cell -> first step towards it.
	var frontier: Array[Vector2i] = [unit.cell]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		var found_distance := 1 << 30
		for from in frontier:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var cell := from + Vector2i(dx, dy)
					if first.has(cell) or not layout.has_cell(cell):
						continue
					var other := unit_at(cell)
					if other != null and not (past_walkers and _is_walking(other) and _distance(cell, PLAYER_CELL) < own \
							and (other.team == unit.team or not is_hunter(unit))):
						continue
					first[cell] = cell if from == unit.cell else first[from]
					next.append(cell)
					var short := maxi(_distance(cell, PLAYER_CELL) - unit.attack_range, 0)
					var distance := _distance_sq(cell, PLAYER_CELL)
					# Fewer cells short wins; among equals the fewest steps, then the nearest.
					if short < best["short"] or (short == best["short"] and distance < found_distance and found_distance < (1 << 30)):
						best = {"step": first[cell], "short": short}
						found_distance = distance
		frontier = next
	return best


## Whether a comrade in the way is expected to move on.
func _is_walking(unit: BattleUnit) -> bool:
	return can_act(unit) and not unit.flags.has("at_player")


## The player's own basic attack, at the enemy closest to your side.
func _act_you() -> void:
	if commander.stun_ticks > 0:
		commander.stun_ticks -= 1
		if commander.stun_ticks == 0:
			_end_stun(commander)
		return
	commander.attack_cooldown -= 1
	var foes := living(Team.ENEMY)
	if foes.is_empty():
		return
	commander.target = _closest_to_source(commander, foes)
	if commander.attack_cooldown <= COOLDOWN_EPSILON:
		_restart_cooldown(commander, commander.attack_interval_ticks())
		_attack(commander, commander.target)


## Keeps the part of a tick a hit came late, so the fractions of speed add up over turns; time
## spent out of reach is not saved.
func _restart_cooldown(unit: BattleUnit, interval: float) -> void:
	unit.attack_cooldown = interval + (unit.attack_cooldown if unit.attack_cooldown > -1.0 + COOLDOWN_EPSILON else 0.0)


## The turn at whose end World End first strikes.
func world_end_start() -> int:
	return rules.world_end_turn - int(_doomsday("early"))


## Percent of max HP everyone loses at the end of `p_turn`; 0 before World End.
func world_end_percent(p_turn: int) -> int:
	var step_index := p_turn - world_end_start()
	if step_index < 0 or rules.world_end_steps.is_empty():
		return 0
	return roundi(rules.world_end_steps[mini(step_index, rules.world_end_steps.size() - 1)] * 100.0)


## Whether World End at the end of `p_turn` passes You and your side by (Doomsday Clock).
func world_end_spares(p_turn: int) -> bool:
	var step_index := p_turn - world_end_start()
	return step_index >= 0 and step_index < int(_doomsday("spared"))


## Turns that still run in full before World End strikes; 0 = it strikes when this turn ends.
func turns_until_world_end() -> int:
	return maxi(world_end_start() - turn, 0)


func _doomsday(key: String) -> float:
	return relic_rules.val(&"doomsday", key) if relic_rules != null and relic_rules.has(&"doomsday") else 0.0


## Everyone loses the same share of max HP at the same moment: no Block, resists, Mult, thorns or
## reflect. Below 100% saves still work; the last step nothing survives. The win is checked first.
func _world_end() -> void:
	var percent := world_end_percent(turn)
	if percent <= 0:
		return
	var spared := world_end_spares(turn)
	var last := percent >= 100
	_emit("world_end", {"turn": turn, "percent": percent, "spared": spared})
	var hit: Array[BattleUnit] = []
	var lost: Dictionary = {}
	for unit in _all_living():
		# A taken-over enemy is still an enemy here.
		if spared and unit.team == Team.PLAYER and not unit.flags.has("taken"):
			continue
		var before := unit.hp
		if last:
			unit.hp = 0
		else:
			_drop_hp(unit, maxi(roundi(unit.max_hp * percent / 100.0), 1))
		if not last:
			_cheat_death(unit)
		hit.append(unit)
		lost[unit] = maxi(before - unit.hp, 0)
		unit.stats["taken"] += lost[unit]
	_world_ending = percent
	if not _enemies_left():
		commander.hp = maxi(commander.hp, 1)
	for unit in hit:
		_emit("lose_hp", {"target": unit.id, "amount": lost[unit], "cause": "World End", "hp": unit.hp})
	for unit in hit:
		if unit.is_alive():
			_check_half_hp(unit)
			continue
		unit.flags.erase("wake")
		if unit.flags.has("taken"):
			fusion_rules.give_back(self, unit)
		_on_died(unit)
	_world_ending = 0
	if not _enemies_left():
		commander.hp = maxi(commander.hp, 1)
		_finish("player")
	elif last or not commander.is_alive():
		commander.hp = 0
		lost_to_world_end = true
		_finish("enemies")


func _attack(unit: BattleUnit, foe: BattleUnit) -> void:
	_emit("attack", {"unit": unit.id, "target": foe.id})
	unit.attacks_made += 1
	var attack_source := _unit_source(unit, &"attack", &"", "Basic attack")
	if not attack_source.is_empty():
		_row(attack_source)["uses"] += 1
	if _misses(unit, foe) or (tile_rules != null and tile_rules.negates(self, unit, foe)) \
			or (perk_rules != null and perk_rules.dodges(self, unit, foe)):
		_emit("miss", {"source": unit.id, "target": foe.id})
		return
	gold_rules.on_attack(unit) # Before the damage: the last hit of a fight still pays.
	var strength := unit.attack
	var previous_source := _source
	_source = attack_source
	var twin := tile_rules.twin_percent(unit) if tile_rules != null else 0.0
	if twin > 0.0:
		for i in 2:
			deal_damage(unit, foe, maxi(int(round(strength * twin / 100.0)), 1), true)
	else:
		deal_damage(unit, foe, strength, true)
	if foe.is_alive() or foe.is_commander:
		_caster = unit
		for effect in unit.on_hit_effects:
			if effect != null:
				effect.apply(self, unit, unit.level - 1, foe)
		for entry in unit.part_on_hit:
			_current_element = entry["element"]
			(entry["effect"] as Effect).apply(self, unit, entry["level"] - 1, foe)
		_current_element = -1
		for entry in unit.item_on_hit:
			_current_element = entry["element"]
			_source = _gear_source(unit, entry["skill"], attack_source)
			(entry["effect"] as Effect).apply(self, unit, entry["level"] - 1, foe)
			_current_element = -1
		_caster = null
	_source = attack_source
	_count_attack(unit, foe)
	if tile_rules != null:
		tile_rules.after_attack(self, unit, foe)
	if perk_rules != null:
		perk_rules.after_attack(self, unit, foe, strength)
	if fusion_rules != null:
		fusion_rules.after_attack(self, unit, foe, strength)
	if hero_rules != null and not finished:
		hero_rules.after_attack(self, unit, foe, strength)
	if bond_rules != null:
		bond_rules.after_attack(self, unit, foe, strength)
	if totem_rules != null:
		totem_rules.after_attack(self, unit, foe)
	_source = previous_source
	if unit.team == Team.PLAYER and foe.is_alive():
		_relic_hook(func(effect: RelicEffect) -> bool: return effect.on_attack(self, unit, foe))


## "miss" of the attacker and "dodge" of the target. No rng roll when both are 0.
func _misses(unit: BattleUnit, foe: BattleUnit) -> bool:
	var miss := unit.mod_of("miss") / 100.0
	var dodge := foe.mod_of("dodge") / 100.0
	var chance := 1.0 - (1.0 - miss) * (1.0 - dodge)
	return chance > 0.0 and rng.randf() < chance


## Hit-count passives: every Nth basic attack adds its bonus .
func _count_attack(unit: BattleUnit, foe: BattleUnit) -> void:
	for passive in unit.nth_attacks:
		passive["count"] += 1
		if passive["count"] % int(passive["every"]) != 0 or not foe.is_alive():
			continue
		var previous_source := _source
		_source = _gear_source(unit, passive["skill"], _source)
		if passive["damage"] > 0:
			_current_element = passive["element"]
			deal_damage(unit, foe, passive["damage"])
			_current_element = -1
		_source = previous_source
		if passive["stun_ticks"] > 0:
			stun(foe, passive["stun_ticks"])


## Stuns for a number of ticks (bosses: half). Ignored while stunned or just recovered,
## and on the player.
func stun(target: BattleUnit, ticks: int) -> void:
	if skill_rules.mirrors(self, target):
		skill_rules.note_back([&"stun", 0, float(ticks)])
		return
	if finished or not target.is_alive() or target.is_commander or target.companion or target.stun_ticks > 0 or target.stun_immune_ticks > 0 \
			or target.mod_of("unstoppable") > 0.0 or target.flags.has("ashes"):
		return
	if target.is_boss:
		ticks = int(round(ticks / 2.0))
	if ticks <= 0:
		return
	target.stun_ticks = ticks
	target.statuses[BattleUnit.Status.STUN] = ceili(ticks / float(turn_ticks()))
	_emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN],
		"stacks": ticks / float(turn_ticks()),
		"text": target.status_text()})


func _end_stun(unit: BattleUnit) -> void:
	var left := unit.get_status(BattleUnit.Status.STUN)
	unit.statuses.erase(BattleUnit.Status.STUN)
	unit.stun_immune_ticks = STUN_IMMUNITY_TICKS
	_emit("status", {"target": unit.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN], "stacks": -left,
		"text": unit.status_text()})


## Adds charge (100 = one turn); a full bar casts the unit's ability, or
## becomes a skill card. While planning nothing casts: it waits until the turn runs.
func gain_mana(unit: BattleUnit, amount: int) -> void:
	if unit.companion:
		return # Only turns charge it.
	if relic_rules != null:
		unit = relic_rules.mana_receiver(self, unit)
	if unit == null or unit.max_mana <= 0 or finished or unit.flags.has("taken") or unit.stun_ticks > 0 or is_silenced(unit) \
			or _is_jailed(unit) or is_walking_to_cast(unit) \
			or (bond_rules != null and bond_rules.entranced(self, unit)):
		return
	if unit.mod_of("mana") != 0.0:
		amount = maxi(int(round(amount * (1.0 + unit.mod_of("mana") / 100.0))), 0)
	if _held.has(unit) or is_queued(unit):
		_save_mana(unit, amount)
		return
	_fill(unit, amount)


func _fill(unit: BattleUnit, amount: int) -> void:
	var total := unit.mana + amount
	unit.mana = mini(total, unit.max_mana)
	_emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
	if unit.mana < unit.max_mana:
		return
	unit.charge_carry = mini(unit.charge_carry + total - unit.max_mana, unit.max_mana - 1)
	if _holds(unit):
		_hold(unit)
	elif not planning:
		_release(unit)


## Charge from a card or relic effect: it never casts in the middle of something else. A bar it
## fills becomes a skill card; without cards it stops just short and the next charge casts.
func add_mana(unit: BattleUnit, amount: int) -> void:
	if unit.companion or unit.max_mana <= 0 or finished or amount <= 0 or unit.flags.has("taken") or is_walking_to_cast(unit) \
			or is_silenced(unit) or _is_jailed(unit):
		return
	if _held.has(unit) or is_queued(unit):
		_save_mana(unit, amount)
		return
	if unit.mana + amount >= unit.max_mana and _holds(unit) and _playable(unit):
		_fill(unit, amount)
		return
	unit.mana = clampi(unit.mana + amount, 0, unit.max_mana - 1)
	_emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})


## Mana that comes in while the skill card waits goes to the next bar, so waiting for the
## right moment in the order costs nothing. _start_bar() hands it out.
func _save_mana(unit: BattleUnit, amount: int) -> void:
	var entry: Dictionary = _held[unit] if _held.has(unit) else _casting[unit]
	entry["saved"] += maxi(amount, 0)


## The areas spells left on the board: {"id", "card_id", "name", "kind", "cells", "turns",
## "turns_left", "element", "aim", "radius", "shape"}.
func lingering() -> Array[Dictionary]:
	return linger_rules.list(self)


# ---------------------------------------------------------------- skill cards

## The waiting skill cards, oldest first: {"unit", "id", "name", "element", "playable",
## "companion", "waited" (turns it is ready), "turns" (0), "charge_turns", "time_left" (1),
## "seconds" (0)}. A ready card never runs out.
func ready_skills() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if finished:
		return result
	for unit: BattleUnit in _held:
		var card := next_cast(unit)
		card["unit"] = unit
		card["time_left"] = 1.0
		card["playable"] = _playable(unit)
		card["companion"] = unit.companion
		card["turns"] = 0
		card["charge_turns"] = charge_turns(unit)
		card["waited"] = turn - int(_held[unit]["since"])
		card["queued"] = false
		result.append(card)
	return result


## A card for every living unit with a skill, in a fixed order, also while it still charges:
## the entry of ready_skills() plus "charge" 0..1, "ready" and "queued" (played, casts when the
## turn runs); "turns" is how many turn ends it still needs.
func skill_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if finished:
		return result
	var ready := {}
	for card in ready_skills():
		ready[card["unit"]] = card
	for unit in everyone() + companions:
		if ready.has(unit):
			ready[unit]["charge"] = 1.0
			ready[unit]["ready"] = true
			result.append(ready[unit])
		elif unit.max_mana > 0 and not unit.flags.has("taken") and not next_cast(unit).is_empty():
			var card := next_cast(unit)
			var turns := ceili(float(unit.max_mana - unit.mana) / maxi(_turn_charge(unit), 1))
			card.merge({"unit": unit, "time_left": 1.0, "playable": false, "ready": false, "walking": is_walking_to_cast(unit),
				"queued": is_queued(unit),
				"charge": clampf(float(unit.mana) / unit.max_mana, 0.0, 1.0), "companion": unit.companion, "waited": 0,
				"turns": turns, "charge_turns": charge_turns(unit)})
			result.append(card)
	return result


## Your own skills in their order: {"index", "card", "name", "element", "combo_type", "charge" 0..1,
## "ready", "turns" until it is, "charge_turns", "ultimate", "awakening" (bosses beaten, 0..3)}. An ultimate
## has no turns: its charge is its meter.
func player_skill_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if finished:
		return result
	for i in player_skills.size():
		var data := player_skills[i].data
		var full := data.player_charge_turns()
		var left := 0 if data.ultimate else full - _player_charge[i]
		var share := ultimates.charge / UltimateRules.FULL if data.ultimate else 1.0 - float(left) / maxi(full, 1)
		result.append({"index": i, "card": player_skills[i], "name": data.display_name, "element": int(data.element),
			"combo_type": data.combo_type, "charge": share, "ready": _own_skill_full(i), "turns": left, "charge_turns": full,
			"ultimate": data.ultimate, "awakening": UltimateRules.stage_of(player_skills[i].level) if data.ultimate else 0})
	return result


func _own_skill_full(index: int) -> bool:
	var data := player_skills[index].data
	return ultimates.is_full() if data.ultimate else _player_charge[index] >= data.player_charge_turns()


## Plays your own skill `index` like a card; it starts to charge again. Whoever calls it pays its cost.
## outlook(player_skills[index], aim) says what it does to the combo. `choice` picks one of
## own_skill_choices(), which is then what is played; -1 leaves that to the sim. A refused skill keeps its
## charge and its meter.
func play_player_skill(index: int, aim: Vector2 = NO_AIM, focus: BattleUnit = null, choice: int = -1) -> bool:
	if finished or not planning or index < 0 or index >= player_skills.size() or not _own_skill_full(index) \
			or own_skill_refusal(index) != "":
		return false
	var card := player_skills[index]
	var choices := own_skill_choices(index)
	if not choices.is_empty():
		if choice < 0:
			choice = PlayerSkillRules.auto_choice(self, card.data.choices)
		if choice >= choices.size() or card_refusal(choices[choice]) != "":
			return false
		card = choices[choice]
	match PlayerSkillRules.mode_of(card.data):
		PlayerSkillEffect.Mode.WAR_HORN:
			if focus != null and not skill_rules.callable_heroes(self).has(focus):
				return false
		PlayerSkillEffect.Mode.BANNER:
			var cell := skill_rules.banner_spot(self, card.data, Vector2(focus.cell) if aim == NO_AIM and focus != null else aim)
			if cell == NOWHERE:
				return false
			aim = Vector2(cell)
	_player_charge[index] = 0
	if card.data.ultimate:
		ultimates.begin(self, card)
	var played := play_spell(card, focus, aim)
	ultimates.end(self)
	if played and not choices.is_empty():
		_emit("form", {"id": card.data.id, "turns": PlayerSkillRules.form_turns(card)})
	return played


## Plays the skill card of `unit`: the order and the Mult count now, the skill casts when the turn
## runs (_release_queued). `aim` is for an aimed skill (skill_aim), NO_AIM picks best_skill_aim(); an
## aim that hits nobody is refused. `focus` is the clicked unit (skill_picks), null leaves the choice
## to the skill.
func play_skill(unit: BattleUnit, aim: Vector2 = NO_AIM, focus: BattleUnit = null) -> bool:
	if finished or not planning or not _held.has(unit) or not _playable(unit):
		return false
	var by_hand := aim != NO_AIM
	if skill_aim(unit).is_empty():
		aim = NO_AIM
	elif aim == NO_AIM:
		aim = best_skill_aim(unit)
	elif skill_aim_targets(unit, aim).is_empty():
		return false
	var card := next_cast(unit)
	var order := _order_pick(unit, aim if by_hand else NO_AIM, focus)
	# "auto": nobody aimed, so a replay passes NO_AIM and gives no order either.
	command_log.append({"tick": tick, "turn": turn, "skill": unit.id, "aim": aim,
		"focus": focus.id if focus != null else "", "auto": not by_hand})
	cards_played += 1
	_chosen = focus if focus != null and focus.is_alive() else null
	var saved: int = _held[unit]["saved"]
	_remove_card(unit, true)
	if order != null:
		unit.flags[ORDER] = order.id
		_emit("steer", {"unit": unit.id, "target": order.id})
	ultimates.on_played(self, &"hero_skill", card["combo_type"])
	_count_card(card["element"], 0, card["combo_type"], hero_pairs)
	if unit.is_alive() and not finished:
		# A Detonate keeps the Mult it hits with; the combo itself starts over now.
		_casting[unit] = {"queued": true, "aim": aim, "factor": mult.hit_value(), "saved": saved, "chosen": _chosen}
		unit.mana = 0
		_emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
		_emit("skill_queued", {"unit": unit.id, "aim": aim})
	_chosen = null
	_end_detonate()
	_check_end()
	_sync_spots()
	return true


## A played skill that has not cast yet.
func is_queued(unit: BattleUnit) -> bool:
	return _casting.has(unit) and _casting[unit].has("queued")


## Where the queued skill of `unit` is aimed; NO_AIM without one.
func queued_aim(unit: BattleUnit) -> Vector2:
	return _casting[unit]["aim"] if is_queued(unit) else NO_AIM


## One queued skill in the order they were played, every QUEUE_GAP_TICKS. A stunned caster waits
## and the others go first; a fallen one has lost it (_on_died).
func _release_queued() -> void:
	if tick < _queue_ready or finished:
		return
	for unit: BattleUnit in _casting.keys():
		if not is_queued(unit) or not can_act(unit) or (bond_rules != null and bond_rules.entranced(self, unit)):
			continue
		var entry: Dictionary = _casting[unit]
		_casting.erase(unit)
		_queue_ready = tick + QUEUE_GAP_TICKS
		var chosen: BattleUnit = entry["chosen"]
		var lost := chosen != null and not chosen.is_alive()
		if lost:
			chosen = null
		var aim: Vector2 = entry["aim"]
		if aim != NO_AIM and (lost or skill_aim_targets(unit, aim).is_empty()):
			aim = _follow_aim(unit, chosen)
		_mult_override = entry["factor"]
		_chosen = chosen
		_cast_held(unit, entry["saved"], aim)
		_chosen = null
		_mult_override = -1.0
		return


## What playing the skill card of `unit` now adds to the Mult; 0 without one.
## Changes nothing and rolls no dice.
func mult_gain_skill(unit: BattleUnit, aim: Vector2 = NO_AIM) -> float:
	if finished or not _held.has(unit):
		return 0.0
	return outlook_skill(unit, aim)["gain"]


## What cast_all() shows for `unit` next, as {"id", "name", "element", "combo_type"}: its next hero or
## fusion skill, else its ability, else its first gear skill. Empty when it has none.
func next_cast(unit: BattleUnit) -> Dictionary:
	if not unit.hero_skills.is_empty():
		var entry := _hero_entry(unit, unit.next_skill)
		var source: UnitData = entry["unit"]
		if entry.has("fusion"):
			return {"id": entry["fusion"].id, "name": entry["fusion"].display_name,
				"element": entry["fusion"].element_for(source.element) if entry["fusion"] is HeroMoveData else int(source.element),
				"combo_type": _skill_type(entry["fusion"].combo_type) if entry["fusion"] is HeroMoveData else CardData.ComboType.CHAIN}
		return {"id": _skill_id(source, entry["index"]), "name": source.skill_names[entry["index"]], "element": int(source.element),
			"combo_type": _skill_type(HeroSkill.combo_type(entry["index"]))}
	if not unit.ability_effects.is_empty():
		return {"id": &"ability", "name": unit.ability_name, "element": int(unit.element), "combo_type": CardData.ComboType.CHAIN}
	if not unit.part_ability.is_empty():
		return {"id": &"part_ability", "name": unit.part_ability["name"], "element": int(unit.part_ability["element"]),
			"combo_type": CardData.ComboType.CHAIN}
	if not unit.skill_casts.is_empty():
		var cast := unit.skill_casts[0]
		return {"id": cast["id"], "name": cast["name"], "element": int(cast["element"]),
			"combo_type": _skill_type(cast["combo_type"])}
	return {}


## The combo type a hero's skill has now: a ban can make a Detonate a Chain.
func _skill_type(type: int) -> int:
	return ban_rules.skill_type(self, type) if ban_rules != null else type


func is_holding(unit: BattleUnit) -> bool:
	return _held.has(unit)


func _hero_entry(unit: BattleUnit, index: int) -> Dictionary:
	return unit.hero_skills[maxi(index, 0) % unit.hero_skills.size()]


func _playable(unit: BattleUnit) -> bool:
	return can_act(unit) and not _is_jailed(unit)


func _remove_card(unit: BattleUnit, played: bool) -> void:
	_held.erase(unit)
	_emit("skill_gone", {"unit": unit.id, "played": played})


## A fallen unit loses its card and the full bar with it.
func _drop_card(unit: BattleUnit) -> void:
	unit.mana = 0
	_emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
	_remove_card(unit, false)


## Fills the bar after a used card with the mana saved while it waited, as if it came in now: a
## full bar is ready again at once. Call it when the bar has the size of the next skill.
func _start_bar(unit: BattleUnit, saved: int) -> void:
	if saved <= 0 or finished or not unit.is_alive() or unit.max_mana <= 0:
		return
	if unit.companion:
		_fill(unit, saved)
	else:
		add_mana(unit, saved)


## `saved`: the mana it gained while the card waited, the start of the next bar.
func _cast_held(unit: BattleUnit, saved: int, aim: Vector2 = NO_AIM) -> void:
	unit.mana = 0
	_emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
	var ordered := ordered_target(unit)
	if ordered != null:
		unit.target = ordered
	if unit.target == null or not unit.target.is_alive():
		var foes := living(Team.ENEMY)
		if unit.is_commander or unit.companion:
			unit.target = null if foes.is_empty() else _closest_to_source(unit, foes)
		else:
			unit.target = _find_target(unit)
	_cast_or_walk(unit, aim, saved)
	if not _casting.has(unit): # Else the walk hands it out after the cast.
		_start_bar(unit, saved)


# ---------------------------------------------------------------- cast range

## Casts now, or, when the aim is out of reach, first walks there. `saved`: mana for the next
## bar, which only starts filling after the cast.
func _cast_or_walk(unit: BattleUnit, aim: Vector2, saved: int) -> void:
	if _cast_range(unit) < INF and not skill_aim(unit).is_empty():
		# Counting the card can kill or move the one it was aimed at: then aim again.
		if aim != NO_AIM and skill_aim_targets(unit, aim).is_empty():
			aim = NO_AIM
		var wanted := best_skill_aim(unit) if aim == NO_AIM else aim
		if wanted != NO_AIM:
			var plan := cast_plan(unit, wanted)
			if not plan["in_range"] and plan["possible"]:
				# Counted now, as if it was cast: the delayed cast keeps this Mult.
				_casting[unit] = {"aim": wanted, "factor": mult.hit_value() if _mult_override < 0.0 else _mult_override, "saved": saved, "until": tick + CAST_WALK_MAX_TICKS,
					"next": float(tick), "chosen": _chosen}
				unit.mana = 0
				_emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
				_emit("cast_walk", {"unit": unit.id, "cell": plan["cell"], "aim": wanted})
				return
			if not plan["in_range"]:
				aim = NO_AIM
	cast_all(unit, {}, aim)


func is_walking_to_cast(unit: BattleUnit) -> bool:
	return _casting.has(unit) and not _casting[unit].has("queued")


func _walk_to_cast(unit: BattleUnit) -> void:
	var entry: Dictionary = _casting[unit]
	if tick < entry["until"]:
		if tick < entry["next"]:
			return
		# The enemies walked away from the aim: follow them instead of hitting nobody.
		if skill_aim_targets(unit, entry["aim"]).is_empty():
			var again := _follow_aim(unit, entry["chosen"])
			if again != NO_AIM:
				entry["aim"] = again
		var plan := cast_plan(unit, entry["aim"])
		if not plan["in_range"] and plan["possible"]:
			var step_to := _path_step(unit, plan["cell"], true)
			if step_to != unit.cell:
				entry["next"] = maxf(entry["next"] + CAST_WALK_TICKS, tick + 1.0)
				place_unit(unit, step_to)
			return
	_casting.erase(unit)
	var aim: Vector2 = entry["aim"]
	# Out of reach (time is up) or nobody there any more: the best aim from here, or nothing.
	if not _in_reach(unit.cell, aim, _aim_range(unit)) or skill_aim_targets(unit, aim).is_empty():
		aim = NO_AIM
	_mult_override = entry["factor"]
	_chosen = entry["chosen"]
	cast_all(unit, {}, aim)
	_chosen = null
	_mult_override = -1.0
	_start_bar(unit, entry["saved"])


## The new aim of a walking hero: at the enemy the player picked while it lives, else the best one.
func _follow_aim(unit: BattleUnit, chosen: BattleUnit) -> Vector2:
	if chosen != null and chosen.is_alive() and skill_aim_targets(unit, Vector2(chosen.cell)).has(chosen):
		return Vector2(chosen.cell)
	return best_skill_aim(unit)


## How far a hero skill reaches from the caster's cell; INF for enemies, companions and You.
func _cast_range(unit: BattleUnit) -> float:
	if unit.team != Team.PLAYER or unit.is_commander or unit.companion or unit.data.hero_class == null:
		return INF
	return unit.data.hero_class.cast_range


## How far the next skill of `unit` can be aimed: its cast range, less for a short cone.
func _aim_range(unit: BattleUnit) -> float:
	return skill_aim(unit).get("range", _cast_range(unit))


func _in_reach(from: Vector2i, point: Vector2, reach: float) -> bool:
	return Vector2(from).distance_to(point) <= reach + CAST_TOLERANCE


## Where `unit` casts a skill aimed at `aim`: {"in_range", "cell" (its own when in range),
## "steps", "possible"}. Else the free cell the fewest steps away that reaches the aim, around
## other units if it can. No rng.
func cast_plan(unit: BattleUnit, aim: Vector2) -> Dictionary:
	var reach := _aim_range(unit)
	if reach == INF or _in_reach(unit.cell, aim, reach):
		return {"in_range": true, "cell": unit.cell, "steps": 0, "possible": true}
	return _plan_walk(unit, aim, reach, _walk_maps(unit))


## The floor cells by walking distance, around the units and through them.
func _walk_maps(unit: BattleUnit) -> Array:
	if tile_rules != null and tile_rules.stands_still(unit):
		return []
	var maps: Array = []
	for through_units: bool in [false, true]:
		var seen: Dictionary = {unit.cell: true}
		var frontier: Array[Vector2i] = [unit.cell]
		var layers: Array = []
		while not frontier.is_empty():
			var next: Array[Vector2i] = []
			for from in frontier:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var cell := from + Vector2i(dx, dy)
						if seen.has(cell) or not layout.has_cell(cell) or (not through_units and unit_at(cell) != null):
							continue
						seen[cell] = true
						next.append(cell)
			layers.append(next)
			frontier = next
		maps.append(layers)
	return maps


## Among cells equally far: nearest the aim, then the lowest row on screen, then the left one.
func _plan_walk(unit: BattleUnit, aim: Vector2, reach: float, maps: Array) -> Dictionary:
	for layers: Array in maps:
		for i in layers.size():
			var best := NOWHERE
			var best_score: Array = []
			for cell: Vector2i in layers[i]:
				if not _in_reach(cell, aim, reach) or unit_at(cell) != null:
					continue
				var score: Array = [-Vector2(cell).distance_squared_to(aim), cell.y, -cell.x]
				if best_score.is_empty() or score > best_score:
					best = cell
					best_score = score
			if best != NOWHERE:
				return {"in_range": false, "cell": best, "steps": i + 1, "possible": true}
	return {"in_range": false, "cell": unit.cell, "steps": 0, "possible": false}


## Ability, merged-in ability, the next hero skill and gear skills: together one skill.
## `echo` is the queued repeat of a buff tile; it casts the same hero skill again.
## `aim` is the player's aim for the hero skill; repeats pick their own.
func cast_all(unit: BattleUnit, echo: Dictionary = {}, aim: Vector2 = NO_AIM) -> void:
	if perk_rules != null:
		perk_rules.on_cast_start(unit)
	var outer_skill := begin_skill()
	var twin := fusion_rules != null and fusion_rules.twin_active(unit)
	var cast_index := -1
	var outer_split := echo.has("split")
	var outer: Dictionary = tile_rules.begin_cast(self, unit, echo) if tile_rules != null else {}
	if not unit.ability_effects.is_empty():
		_emit("ability", {"unit": unit.id, "name": unit.ability_name})
		_magic = true
		_caster = unit
		var previous_source := _source
		_source = _cast_source(unit, &"hero_skill", &"ability", unit.ability_name)
		var mirrored := unit.ability_effects.any(func(e: Effect) -> bool:
			return e != null and (e.targets_enemies() or e is AddCurseCardEffect)) and skill_rules.begin_mirror(self, unit)
		for effect in unit.ability_effects:
			if effect != null:
				effect.apply(self, unit, unit.level - 1, _cast_focus(unit))
		if mirrored:
			skill_rules.end_mirror(self)
		_source = previous_source
		_caster = null
		_magic = false
		if boss_rules != null:
			boss_rules.on_cast(self, unit)
	if not unit.part_ability.is_empty() and not finished:
		var part := unit.part_ability
		_emit("ability", {"unit": unit.id, "name": part["name"]})
		_current_element = part["element"]
		_magic = true
		_caster = unit
		var previous_source := _source
		_source = _cast_source(unit, &"hero_skill", &"part_ability", part["name"])
		for effect: Effect in part["effects"]:
			if effect != null:
				effect.apply(self, unit, part["level"] - 1, _cast_focus(unit))
		_source = previous_source
		_caster = null
		_magic = false
		_current_element = -1
	if not unit.hero_skills.is_empty() and not finished:
		var index: int = unit.next_skill if echo.is_empty() else echo["skill"]
		var skill := _hero_entry(unit, index)
		if echo.is_empty():
			unit.next_skill += 1
		cast_index = maxi(index, 0)
		# Prism Split waits for a skill that is not a fusion skill.
		var split := echo.is_empty() and unit.flags.has("split") and not skill.has("fusion")
		if split:
			unit.flags.erase("split")
		cast_hero_skill(unit, skill, 1.0, aim)
		if split:
			echo = {"skill": cast_index, "perk": true, "split": true}
	for cast in unit.skill_casts:
		if finished:
			break
		var shape := _effect_shape(cast["effects"])
		_emit("skill", {"unit": unit.id, "name": cast["name"], "fx": cast["fx"], "combo": cast["combo"], "aoe": shape["aoe"],
			"allies": shape["allies"], "target": _cast_focus(unit).id if _cast_focus(unit) != null else ""})
		_current_element = cast["element"]
		_magic = true
		_caster = unit
		var previous_source := _source
		_source = _cast_source(unit, &"skill", cast["id"], cast["name"])
		for effect: Effect in cast["effects"]:
			if effect != null:
				effect.apply(self, unit, cast["level"] - 1, _cast_focus(unit))
		_source = previous_source
		_caster = null
		_magic = false
		_current_element = -1
	if twin:
		_repeat_by_twin(unit, cast_index)
	if tile_rules != null:
		tile_rules.end_cast(self, outer)
	if echo.has("split") and not outer_split:
		if not finished and unit.is_alive():
			fusion_rules.split_repeat(self, unit, echo)
	elif perk_rules != null:
		perk_rules.after_cast(self, unit, echo, cast_index)
	end_skill(outer_skill)
	unit.skill_aims.clear()
	if echo.is_empty():
		set_bar(unit)
	_check_end()


## Who the ability and the gear skills of `unit` hit: the clicked enemy, else its own target.
func _cast_focus(unit: BattleUnit) -> BattleUnit:
	var foe := chosen_foe()
	return foe if foe != null and unit.team == Team.PLAYER else unit.target


## The Void Twin casts the same skills again, weaker; not the fusion skill itself.
func _repeat_by_twin(unit: BattleUnit, index: int) -> void:
	var share := fusion_rules.twin_share(unit)
	if share <= 0.0 or finished or not unit.is_alive():
		return
	if index >= 0 and not unit.hero_skills.is_empty():
		var entry := unit.hero_skills[index % unit.hero_skills.size()]
		if not entry.has("fusion") or entry["fusion"] is HeroMoveData:
			cast_hero_skill(unit, entry, share)
	for cast in unit.skill_casts:
		if finished:
			break
		var previous := [_current_element, _magic, _caster, _source]
		_current_element = cast["element"]
		_magic = true
		_caster = unit
		_source = _unit_source(unit, &"skill", cast["id"], cast["name"])
		_repeat_factor = share
		for effect: Effect in cast["effects"]:
			if effect != null:
				effect.apply(self, unit, cast["level"] - 1, _cast_focus(unit))
		_repeat_factor = 1.0
		_current_element = previous[0]
		_magic = previous[1]
		_caster = previous[2]
		_source = previous[3]


# ---------------------------------------------------------------- hero skills

## The area of the next skill of `unit` when the player can aim it: {"shape", "radius",
## "origin", "element", "range" (cast range), "half_length" (of a ROW / COLUMN strip)}; empty
## for skills without damage, fusion, gear and other casts.
func skill_aim(unit: BattleUnit) -> Dictionary:
	if unit.hero_skills.is_empty():
		return {}
	return _skill_area(unit, _hero_entry(unit, unit.next_skill))


## Enemies the next skill of `unit` hits when aimed at `aim` (cell units), cast from the cell
## of cast_plan().
func skill_aim_targets(unit: BattleUnit, aim: Vector2) -> Array[BattleUnit]:
	var area := skill_aim(unit)
	if area.is_empty():
		return [] as Array[BattleUnit]
	var plan := cast_plan(unit, aim)
	if not plan["possible"]:
		return [] as Array[BattleUnit]
	area["origin"] = Vector2(plan["cell"])
	return _area_targets(unit, area, aim)


## Where to aim the next skill when nobody does: in range if that hits anyone, else where the
## hero has to walk for. NO_AIM when it is not aimed or there is no enemy. Does not use the rng.
func best_skill_aim(unit: BattleUnit) -> Vector2:
	var area := skill_aim(unit)
	if area.is_empty():
		return NO_AIM
	return _best_area_aim(unit, _hero_entry(unit, unit.next_skill), area, true)


func _skill_foes(unit: BattleUnit) -> Array[BattleUnit]:
	return living(Team.ENEMY if unit.team == Team.PLAYER else Team.PLAYER)


func _skill_area(unit: BattleUnit, entry: Dictionary) -> Dictionary:
	if entry.has("fusion") or not HeroSkill.TEMPLATES[entry["index"]].has("damage"):
		return {}
	var source: UnitData = entry["unit"]
	var shape := HeroSkill.shape_of(source, entry["index"])
	var radius := HeroSkill.radius_of(source, entry["index"])
	var origin := Vector2(unit.cell)
	var reach := _cast_range(unit)
	if shape == CardData.AimShape.CONE:
		if reach < INF:
			radius = minf(radius, reach + 1.0)
			# A cone shorter than the cast range only hits up close: the hero has to walk for it.
			reach = minf(reach, radius - CAST_TOLERANCE)
		else:
			var nearest := INF
			for foe in _skill_foes(unit):
				nearest = minf(nearest, origin.distance_to(Vector2(foe.cell)))
			if nearest < INF:
				radius = maxf(radius, nearest + CONE_PAST)
	return {"shape": shape, "radius": radius, "origin": origin, "element": int(source.element), "range": reach,
		"half_length": STRIP_HALF if reach < INF else INF}


func _area_targets(unit: BattleUnit, area: Dictionary, aim: Vector2) -> Array[BattleUnit]:
	return _in_area(_skill_foes(unit), aim, area["radius"], area["shape"], area["origin"],
		Vector2.UP if unit.team == Team.PLAYER else Vector2.DOWN, area["half_length"])


## Most enemies, then (Assassins) the lowest-HP one among them, then like best_aim. Only aims
## in range; with `may_walk` also the others when none of those hits.
func _best_area_aim(unit: BattleUnit, entry: Dictionary, area: Dictionary, may_walk: bool = false) -> Vector2:
	var foes := _skill_foes(unit)
	if foes.is_empty():
		return NO_AIM
	var prey: BattleUnit = null
	if (entry["unit"] as UnitData).hero_class.unit_class == UnitData.UnitClass.ASSASSIN:
		for foe in foes:
			if prey == null or foe.hp < prey.hp:
				prey = foe
	var reach: float = area["range"]
	var spots := _aim_spots(foes, area["shape"], area["radius"], area["origin"], reach)
	var best := _pick_aim(unit, area, foes, prey, spots, [])
	if best == NO_AIM and may_walk and reach < INF:
		var maps := _walk_maps(unit)
		if not maps.is_empty():
			best = _pick_aim(unit, area, foes, prey, spots, maps)
	return best


## The best of `spots`: those in range when `maps` is empty, else those to walk for.
func _pick_aim(unit: BattleUnit, area: Dictionary, foes: Array[BattleUnit], prey: BattleUnit, spots: Array[Vector2],
		maps: Array) -> Vector2:
	var shape: CardData.AimShape = area["shape"]
	var reach: float = area["range"]
	var best := NO_AIM
	var best_score: Array = []
	for spot in spots:
		var origin := Vector2(unit.cell)
		var steps := 0
		if reach < INF and _in_reach(unit.cell, spot, reach) != maps.is_empty():
			continue
		var there := area
		if not maps.is_empty():
			var plan := _plan_walk(unit, spot, reach, maps)
			if not plan["possible"]:
				continue
			origin = Vector2(plan["cell"])
			steps = plan["steps"]
			there = area.merged({"origin": origin}, true)
		var hit := _area_targets(unit, there, spot)
		if hit.is_empty() or (not best_score.is_empty() and hit.size() < best_score[0]):
			continue
		var priority := 0
		var spread := 0.0
		for foe in hit:
			priority += foe.cell.y
			if shape == CardData.AimShape.CONE:
				spread += pow((spot - origin).angle_to(Vector2(foe.cell) - origin), 2.0)
			else:
				spread += spot.distance_squared_to(Vector2(foe.cell))
		# Compared in order, higher wins.
		var score: Array = [hit.size(), int(hit.has(prey)), -steps, priority, -spread, spot.y, -absf(spot.x - BOARD_WIDTH / 2), -spot.x]
		if best_score.is_empty() or score > best_score:
			best = spot
			best_score = score
	return best


## Aim points worth trying: cells near the enemies (circle), whole and half rows or columns,
## or (cone) straight at each enemy and with that enemy on either edge. With a cast range the
## strips are tried along their length too, and cones also aim as far as the hero reaches.
func _aim_spots(foes: Array[BattleUnit], shape: CardData.AimShape, radius: float, origin: Vector2,
		reach: float = INF) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	match shape:
		CardData.AimShape.ROW:
			for row in BOARD_HEIGHT * 2 - 1:
				if reach == INF:
					spots.append(Vector2(BOARD_WIDTH / 2, row * 0.5))
					continue
				for column in BOARD_WIDTH:
					spots.append(Vector2(column, row * 0.5))
		CardData.AimShape.COLUMN:
			for column in BOARD_WIDTH * 2 - 1:
				if reach == INF:
					spots.append(Vector2(column * 0.5, 2))
					continue
				for row in BOARD_HEIGHT:
					spots.append(Vector2(column * 0.5, row))
		CardData.AimShape.CONE:
			var edge := deg_to_rad(CONE_HALF_ANGLE)
			for foe in foes:
				for angle: float in [0.0, edge, -edge]:
					var toward := (Vector2(foe.cell) - origin).rotated(angle)
					spots.append(origin + (toward if reach == INF else toward.limit_length(reach)))
				if reach < INF:
					spots.append(Vector2(foe.cell))
		_:
			var low := foes[0].cell
			var high := foes[0].cell
			for foe in foes:
				low = low.min(foe.cell)
				high = high.max(foe.cell)
			var around := int(radius)
			for row in range(maxi(low.y - around, 0), mini(high.y + around, BOARD_HEIGHT - 1) + 1):
				for column in range(maxi(low.x - around, 0), mini(high.x + around, BOARD_WIDTH - 1) + 1):
					spots.append(Vector2(column, row))
	return spots

## Casts one HeroSkill. Its element is that of the hero it came from.
func cast_hero_skill(unit: BattleUnit, entry: Dictionary, strength: float = 1.0, aim: Vector2 = NO_AIM) -> void:
	if entry.has("fusion"):
		fusion_rules.cast(self, unit, entry, strength)
		return
	var source: UnitData = entry["unit"]
	var hero_class := source.hero_class
	var index: int = entry["index"]
	var skill: Dictionary = HeroSkill.TEMPLATES[index]
	var status := HeroSkill.status_of(source, index)
	var power := _merged_power(unit, entry["part"]) * strength * _timing_factor(hero_class)
	if relic_rules != null:
		power *= relic_rules.skill_factor()
	var share := HeroSkill.share_of(source, index)
	var foes: Array[BattleUnit] = []
	var area := _skill_area(unit, entry)
	if not area.is_empty():
		if aim == NO_AIM:
			aim = _best_area_aim(unit, entry, area)
		if aim != NO_AIM:
			foes = _area_targets(unit, area, aim)
		# The closest one first: the screen turns to it.
		if not foes.is_empty():
			var closest := _closest_to_source(unit, foes)
			foes.erase(closest)
			foes.push_front(closest)
	var allies: Array[BattleUnit] = []
	if skill.has("shield") or skill.has("heal") or skill.get("buff", "") == "allies":
		allies = reach_targets(unit, hero_class.support_reach, _cast_range(unit))
	var shown := {"unit": unit.id, "name": source.skill_names[index], "fx": String(CardData.Element.keys()[source.element]).to_lower(),
		"combo": false, "aoe": false, "allies": foes.is_empty(), "target": foes[0].id if not foes.is_empty() else "",
		"targets": (foes if not foes.is_empty() else allies).map(func(u: BattleUnit) -> String: return u.id)}
	if not area.is_empty() and aim != NO_AIM:
		shown["area"] = {"shape": area["shape"], "radius": area["radius"], "origin": area["origin"], "aim": aim,
			"half_length": area["half_length"]}
	_emit("skill", shown)
	_caster = unit
	_current_element = source.element
	var previous_source := _source
	_source = _cast_source(unit, &"hero_skill", _skill_id(source, index), source.skill_names[index])
	_skill_reacted = false
	_in_hero_skill = true
	for foe in foes:
		_trigger_mark = skill.get("trigger", false)
		_amplify_mark = skill.get("amplify", false)
		_deal_skill_damage(unit, foe, HeroSkill.exact_damage(power, skill["damage"], share), hero_class.magic_damage)
		_trigger_mark = false
		_amplify_mark = false
		if finished or not foe.is_alive():
			continue
		if skill.has("status") and status != HeroSkill.NO_STATUS:
			add_status(foe, status, HeroSkill.dot_stacks(power * skill["dot"] * share * share, status) if HeroSkill.is_dot(status) else HeroSkill.status_stacks(status, skill["status"], share))
		if skill.has("sap") and not foe.is_commander:
			add_status(foe, BattleUnit.Status.WEAK, int(skill["sap"]))
	_in_hero_skill = false
	for ally in allies:
		if finished:
			break
		if skill.has("shield"):
			gain_block(ally)
		if skill.has("heal"):
			heal(ally, HeroSkill.amount(power, skill["heal"], hero_class.support_share))
		if skill.has("mana") and ally != unit:
			# Straight into the bar: a skill never makes another hero cast in the middle of it.
			add_mana(ally, GameRules.charge_share(int(skill["mana"])))
	if skill.has("buff") and not finished:
		var buff := HeroSkill.buff_of(source, index)
		var buff_share := hero_class.support_share if skill["buff"] == "allies" else 1.0
		var buffed: Array[BattleUnit] = [unit]
		if unit.companion:
			buffed = _companion_buffed(unit, buff)
		elif skill["buff"] == "allies":
			buffed = allies
		for target in buffed:
			add_buff(target, buff, HeroSkill.buff_amount(buff, unit.level, power, buff_share))
	if skill.has("cleanse") and status != HeroSkill.NO_STATUS:
		for ally in _companion_team() if unit.companion else living(unit.team):
			if not _in_reach(unit.cell, Vector2(ally.cell), _cast_range(unit)):
				continue
			var stacks := ally.get_status(status)
			if stacks > 0:
				cleanse(ally, 0, [status] as Array[int])
	_source = previous_source
	_caster = null
	_current_element = -1
	if relic_rules != null:
		relic_rules.on_cast(self, unit, entry, foes, power)


## A buff of a companion raises its own power, and helps You and the totems where the stat does
## anything for them.
func _companion_buffed(unit: BattleUnit, buff: HeroSkill.Buff) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = [unit]
	for ally in _companion_team():
		var works := true
		match buff:
			HeroSkill.Buff.STRENGTH:
				works = not ally.is_totem()
			HeroSkill.Buff.CRIT:
				works = ally.attack > 0
		if works:
			result.append(ally)
	return result


## Rush classes hit harder in the opening, Stall classes after it.
func _timing_factor(hero_class: HeroClassData) -> float:
	var opening := relic_rules.is_opening(self) if relic_rules != null else tick < ticks(OPENING_TURNS)
	match hero_class.timing:
		HeroClassData.Timing.RUSH:
			return 1.0 + (rules.timing_bonus if opening else 0.0)
		HeroClassData.Timing.STALL:
			return 1.0 + (0.0 if opening else rules.timing_bonus)
	return 1.0


## Power of the own or merged-in skills, including what the other half adds (capped).
func _merged_power(unit: BattleUnit, of_part: bool) -> float:
	return unit.total_skill_power(rules, of_part)


func _deal_skill_damage(source: BattleUnit, target: BattleUnit, amount: float, magic: bool) -> void:
	_magic = magic
	deal_damage(source, target, amount)
	_magic = false


## Units a hero skill reaches (HeroClassData.Reach). Allies only within `cast_range` of the
## caster; You always counts.
func reach_targets(unit: BattleUnit, reach: HeroClassData.Reach, cast_range: float = INF) -> Array[BattleUnit]:
	var foes := living(Team.ENEMY if unit.team == Team.PLAYER else Team.PLAYER)
	var result: Array[BattleUnit] = []
	if unit.companion and reach in [HeroClassData.Reach.SELF, HeroClassData.Reach.SELF_AND_ADJACENT,
			HeroClassData.Reach.WEAKEST_ALLY, HeroClassData.Reach.ALL_ALLIES]:
		var team := _companion_team()
		return _pick(team, Effect.Target.WEAKEST_ALLY, 1) if reach == HeroClassData.Reach.WEAKEST_ALLY else team
	match reach:
		HeroClassData.Reach.SELF:
			result.append(unit)
			return result
		HeroClassData.Reach.ALL_ALLIES:
			result.assign(living(unit.team).filter(func(u: BattleUnit) -> bool: return _in_reach(unit.cell, Vector2(u.cell), cast_range)))
			return result
		HeroClassData.Reach.SELF_AND_ADJACENT:
			result.assign(living(unit.team).filter(func(u: BattleUnit) -> bool: return _distance(u.cell, unit.cell) <= 1))
			return result
		HeroClassData.Reach.WEAKEST_ALLY:
			var all := get_targets(unit, Effect.Target.WEAKEST_ALLY)
			if _chosen != null and _support_picks(unit).has(_chosen):
				result.append(_chosen)
				result.append_array(all.filter(func(u: BattleUnit) -> bool: return u.is_commander))
				return result
			if cast_range == INF or all.all(func(u: BattleUnit) -> bool: return u.is_commander or _in_reach(unit.cell, Vector2(u.cell), cast_range)):
				return all
			var near := living(unit.team).filter(func(u: BattleUnit) -> bool: return _in_reach(unit.cell, Vector2(u.cell), cast_range))
			result.assign(_pick(near, Effect.Target.WEAKEST_ALLY, 1))
			result.append_array(all.filter(func(u: BattleUnit) -> bool: return u.is_commander))
			return result
	if foes.is_empty():
		return result
	var front := unit.target if unit.target != null and unit.target.is_alive() else _closest_to_source(unit, foes)
	match reach:
		HeroClassData.Reach.MARKED:
			var marked := foes.filter(func(u: BattleUnit) -> bool: return u.mark != CardData.Element.NEUTRAL)
			result.append(front if marked.is_empty() or marked.has(front) else marked[0])
		HeroClassData.Reach.LOWEST_HP:
			var weakest := foes[0]
			for foe in foes:
				if foe.hp < weakest.hp:
					weakest = foe
			result.append(weakest)
		HeroClassData.Reach.REAR:
			var rear := foes[0].cell.y
			for foe in foes:
				rear = mini(rear, foe.cell.y)
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.y <= rear + 1))
		HeroClassData.Reach.ALL_ENEMIES:
			result = foes
		HeroClassData.Reach.ADJACENT:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return _distance(u.cell, unit.cell) <= 1))
		HeroClassData.Reach.LINE:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.x == front.cell.x))
		HeroClassData.Reach.CONE:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return _distance(u.cell, front.cell) <= 1 and u.cell.y <= front.cell.y))
		HeroClassData.Reach.WIDE:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return _distance(u.cell, front.cell) <= 2))
	if result.is_empty():
		result.append(front)
	return result


## A hero skill's buff of `amount` points (Crit: percent). Block and Regen are used up; the
## others wear off after HeroSkill.BUFF_TURNS, and the same buff again only renews them.
func add_buff(target: BattleUnit, stat: HeroSkill.Buff, amount: int) -> void:
	if target.companion and stat in [HeroSkill.Buff.BLOCK, HeroSkill.Buff.REGEN, HeroSkill.Buff.THORNS]:
		return
	if stat == HeroSkill.Buff.BLOCK:
		gain_block(target)
		return
	if stat == HeroSkill.Buff.REGEN:
		add_status(target, BattleUnit.Status.REGEN, amount)
		return
	for buff in target.buffs:
		if buff["stat"] == stat and signi(buff["amount"]) == signi(amount):
			buff["until"] = tick + ticks(HeroSkill.BUFF_TURNS)
			return
	target.change_stat(stat, amount)
	target.buffs.append({"stat": stat, "amount": amount, "until": tick + ticks(HeroSkill.BUFF_TURNS)})
	_emit("buff", {"target": target.id, "text": HeroSkill.buff_text(stat, amount)})


## HP regeneration and buffs that run out, when the turn ends.
func _tick_regen(unit: BattleUnit) -> void:
	for buff in unit.buffs.duplicate():
		if tick >= buff["until"]:
			unit.change_stat(buff["stat"], -buff["amount"])
			unit.buffs.erase(buff)
	if not unit.is_alive() or finished:
		return
	if unit.mod_of("regen") > 0.0 and wants_heal(unit):
		var previous_source := _source
		_source = _mod_source(unit, "regen")
		heal(unit, maxi(int(round(unit.max_hp * unit.mod_of("regen") / 100.0)), 1), unit)
		_source = previous_source
	var hp_regen := unit.hp_regen * maxf(1.0 + unit.bonus_of("regenp") / 100.0, 0.0) + unit.bonus_of("regen")
	if hp_regen > 0.0 and unit.is_alive() and wants_heal(unit):
		var previous_source := _source
		_source = {}
		if relic_rules != null and (unit.bonus_of("regen") > 0.0 or unit.bonus_of("regenp") > 0.0):
			_source = relic_rules.stat_source(self, unit, ["regen", "regenp"])
		heal(unit, maxi(int(round(unit.max_hp * hp_regen / 100.0)), 1), unit)
		_source = previous_source


func _effect_shape(effects: Array) -> Dictionary:
	var aoe := false
	var allies := false
	for effect: Effect in effects:
		if effect != null:
			aoe = aoe or effect.target == Effect.Target.ALL_ENEMIES
			allies = allies or effect.target in [Effect.Target.ALL_ALLIES, Effect.Target.WEAKEST_ALLY,
				Effect.Target.STRONGEST_ALLY, Effect.Target.ALLY]
	return {"aoe": aoe, "allies": allies}


## An affliction picked up mid-fight takes effect right away.
func apply_affliction(affliction: RelicData) -> void:
	for effect in affliction.effects:
		if effect != null:
			_start_relic(affliction, effect)


func _find_target(unit: BattleUnit) -> BattleUnit:
	if hero_rules != null and hero_rules.prey(self, unit) != null:
		return hero_rules.prey(self, unit)
	var best: BattleUnit = null
	var best_distance := 999
	for other in units:
		if other.team == unit.team or not other.is_alive() or other.flags.has("wake"):
			continue
		var d := _distance(unit.cell, other.cell)
		if relic_rules != null:
			d = relic_rules.target_score(other, d)
		if d < best_distance:
			best = other
			best_distance = d
	return best


func _move_towards(unit: BattleUnit, goal: Vector2i) -> void:
	# Greedy steps can get stuck behind a missing part of the floor.
	if not layout.gone.is_empty():
		var next := _path_step(unit, goal)
		if next != unit.cell:
			place_unit(unit, next)
		return
	var best := unit.cell
	var best_score := _distance(unit.cell, goal) * 100 + _distance_sq(unit.cell, goal)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var cell := unit.cell + Vector2i(dx, dy)
			if not is_on_board(cell) or unit_at(cell) != null:
				continue
			var score := _distance(cell, goal) * 100 + _distance_sq(cell, goal)
			if score < best_score:
				best = cell
				best_score = score
	if best != unit.cell:
		place_unit(unit, best)


## First step of a shortest walk to a cell in range of `goal`: around other units, or,
## when they close every way, along the shape of the floor if that step is free.
func _path_step(unit: BattleUnit, goal: Vector2i, exact: bool = false) -> Vector2i:
	var next := _search_step(unit, goal, false, exact)
	if next == unit.cell:
		next = _search_step(unit, goal, true, exact)
	return next if next == unit.cell or unit_at(next) == null else unit.cell


## Breadth-first; of the cells equally many steps away the one nearest `goal` wins.
func _search_step(unit: BattleUnit, goal: Vector2i, through_units: bool, exact: bool = false) -> Vector2i:
	var reach := 0 if exact else maxi(unit.attack_range, 1)
	var first: Dictionary = {unit.cell: unit.cell} ## Cell -> first step towards it.
	var frontier: Array[Vector2i] = [unit.cell]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		var best := unit.cell
		var best_distance := 1 << 30
		for from in frontier:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var cell := from + Vector2i(dx, dy)
					if first.has(cell) or not layout.has_cell(cell) or (not through_units and unit_at(cell) != null):
						continue
					first[cell] = cell if from == unit.cell else first[from]
					next.append(cell)
					if _distance(cell, goal) <= reach and _distance_sq(cell, goal) < best_distance:
						best = first[cell]
						best_distance = _distance_sq(cell, goal)
		if best != unit.cell:
			return best
		frontier = next
	return unit.cell


func place_unit(unit: BattleUnit, cell: Vector2i) -> void:
	unit.cell = cell
	_emit("move", {"unit": unit.id, "cell": cell})
	_update_spot(unit)


# ---------------------------------------------------------------- floor spots

## The BoardLayout.Spot that works on a unit, or -1. You are not on the board.
func spot_of(unit: BattleUnit) -> int:
	if boss_rules != null and unit == boss_rules.boss:
		return -1
	return -1 if unit.is_commander else layout.spots.get(unit.cell, -1)


## Tells the screen when a unit steps on or off a spot (dying steps off).
func _update_spot(unit: BattleUnit) -> void:
	var now := spot_of(unit) if unit.is_alive() else -1
	if now == unit.spot:
		return
	if unit.spot >= 0:
		_emit("spot", {"unit": unit.id, "spot": unit.spot, "on": false})
	unit.spot = now
	if now >= 0:
		_emit("spot", {"unit": unit.id, "spot": now, "on": true})


func _sync_spots() -> void:
	if tile_rules != null:
		tile_rules.sync(self)
	if layout.spots.is_empty():
		return
	for unit in units:
		_update_spot(unit)


## Ember, when the turn ends.
func _tick_spot(unit: BattleUnit) -> void:
	if not unit.is_alive() or finished or unit.flags.has("wake"):
		return
	if spot_of(unit) == BoardLayout.Spot.EMBER:
		var previous_source := _source
		if unit.team == Team.ENEMY:
			_source = FightSources.source(&"other", &"ember", "Ember floor", commander)
		lose_hp(unit, maxi(int(round(unit.max_hp * rules.spot_ember_percent / 100.0)), 1), "Ember")
		_source = previous_source


func _attack_interval(unit: BattleUnit, extra: float = 0.0) -> float:
	if spot_of(unit) == BoardLayout.Spot.MIRE:
		extra -= rules.spot_mire_attacks
	var ticks := unit.attack_interval_ticks(extra)
	if perk_rules != null and perk_rules.standing(unit):
		ticks = maxf(ticks / 2.0, 1.0)
	if hero_rules != null:
		ticks = hero_rules.hasted(unit, ticks)
	return ticks if fusion_rules == null else fusion_rules.hasted(unit, ticks)


## Weak, Shock and Silence last whole turns.
func _count_down_statuses() -> void:
	for unit in _all_living():
		for timed: BattleUnit.Status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE]:
			if unit.get_status(timed) > 0:
				unit.change_status(timed, -1)


func is_silenced(unit: BattleUnit) -> bool:
	return unit.get_status(BattleUnit.Status.SILENCE) > 0


## Burn, Poison and Regen work once, when a turn ends.
func _turn_statuses(unit: BattleUnit) -> void:
	if not unit.is_alive() or finished:
		return
	# The player is hit softer than heroes, also by damage over time.
	var factor := damage_taken if unit.is_commander else 1.0
	var burn := unit.get_status(BattleUnit.Status.BURN)
	if burn > 0:
		_source = unit.status_rows.get(BattleUnit.Status.BURN, {})
		lose_hp(unit, maxi(int(round(burn * BattleUnit.BURN_POWER * factor)), 1), "Burn", _status_source(unit, BattleUnit.Status.BURN))
		_source = {}
		if unit.mod_of("endless_burn") <= 0.0 and not (hero_rules != null and hero_rules.burn_stays(self, unit)):
			unit.change_status(BattleUnit.Status.BURN, -burn)
	var poison := unit.get_status(BattleUnit.Status.POISON)
	if poison > 0 and unit.is_alive():
		_source = unit.status_rows.get(BattleUnit.Status.POISON, {})
		lose_hp(unit, maxi(int(round(poison * BattleUnit.POISON_POWER * factor)), 1), "Poison", _status_source(unit, BattleUnit.Status.POISON))
		_source = {}
		unit.change_status(BattleUnit.Status.POISON, -1)
	var regen := unit.get_status(BattleUnit.Status.REGEN)
	if regen > 0 and unit.is_alive():
		_source = unit.status_rows.get(BattleUnit.Status.REGEN, {})
		heal(unit, regen * BattleUnit.REGEN_POWER, _status_source(unit, BattleUnit.Status.REGEN))
		_source = {}
		unit.change_status(BattleUnit.Status.REGEN, -1)


func _check_end() -> void:
	if finished or _world_ending > 0:
		return
	if not commander.is_alive():
		_finish("enemies")
	elif not _enemies_left():
		_finish("player")


func _finish(p_winner: String) -> void:
	ultimates.end(self) # Before battle_end: HP can come back.
	linger_rules.clear(self)
	finished = true
	winner = p_winner
	recipes.drop()
	if perk_rules != null:
		perk_rules.on_finish(self)
	if trick_rules != null:
		trick_rules.on_finish(self, winner)
	# Break unit -> target references so the units can be freed.
	for unit in units + companions:
		unit.target = null
	commander.target = null
	_emit("battle_end", {"winner": winner, "player_hp": _run_hp(), "seconds": tick / float(TICKS_PER_SECOND)})


## The player's HP on the run's scale: the same fraction of the run's max, rounded up.
func _run_hp() -> int:
	if commander.max_hp == _run_max_hp:
		return commander.hp
	return ceili(float(commander.hp * _run_max_hp) / commander.max_hp)


# ---------------------------------------------------------------- fight stats

## Totals per unit of one side, highest damage first; the player's side includes "You".
## Valid at any tick, also after the fight.
func team_stats(team: Team = Team.PLAYER) -> Array[Dictionary]:
	var side: Array[BattleUnit] = []
	for unit in units:
		if unit.team == team and not unit.summoned:
			side.append(unit)
	if team == Team.PLAYER:
		side.append_array(companions)
		side.append(commander)
	var order := range(side.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: int = side[a].stats["damage"]
		var second: int = side[b].stats["damage"]
		return first > second or (first == second and a < b))
	var rows: Array[Dictionary] = []
	for i: int in order:
		var unit := side[i]
		rows.append({"unit": unit, "name": unit.display_name, "damage": unit.stats["damage"], "taken": unit.stats["taken"],
			"healing": unit.stats["healing"], "blocked": unit.stats["blocked"], "shield": unit.stats["shield"],
			"kills": unit.stats["kills"], "by_type": unit.stats["by_type"].duplicate(), "alive": unit.is_alive()})
	return rows


## Totals per attack, skill, hero ability, spell, reaction and relic of the player's side, the
## most damage + healing + shield first. "damage" is counted like in team_stats(); "strong" and
## "weak" are its parts from hits the element wheel raised or lowered. Valid at any tick.
func source_stats() -> Array[Dictionary]:
	return _sources.rows()


## Books what follows on this relic; returns the source to hand back to restore_source().
func use_relic(relic: RelicData) -> Dictionary:
	var previous := _source
	_source = _relic_source(relic) if relic != null else {}
	return previous


func restore_source(previous: Dictionary) -> void:
	_source = previous


func current_source() -> Dictionary:
	return _source


func _relic_source(relic: RelicData) -> Dictionary:
	return FightSources.source(&"relic", relic.id, relic.display_name, commander)


## Empty for enemies: only the player's side is tracked.
func _unit_source(unit: BattleUnit, kind: StringName, id: StringName, source_name: String) -> Dictionary:
	return FightSources.source(kind, id, source_name, unit) if unit.team == Team.PLAYER else {}


## Like _unit_source, and counts one use.
func _cast_source(unit: BattleUnit, kind: StringName, id: StringName, source_name: String) -> Dictionary:
	var from := _unit_source(unit, kind, id, source_name)
	if not from.is_empty():
		_row(from)["uses"] += 1
	return from


## On-hit and hit-count effects: a skill card has its own row, other gear counts as the attack.
func _gear_source(unit: BattleUnit, skill: Dictionary, otherwise: Dictionary) -> Dictionary:
	return otherwise if skill.is_empty() else _cast_source(unit, &"skill", skill["id"], skill["name"])


## The source of the latest stat change that holds this stat.
func _mod_source(unit: BattleUnit, stat: String) -> Dictionary:
	for i in range(unit.mods.size() - 1, -1, -1):
		if unit.mods[i]["stats"].has(stat):
			return unit.mods[i]["source"]
	return {}


static func _skill_id(data: UnitData, index: int) -> StringName:
	return StringName("%s_%d" % [data.id, index])


func _row(from: Dictionary) -> Dictionary:
	return _sources.row(from, find_unit(from["owner"]))


## The row to book on: the current source, else "other" of the unit that gets the credit.
func _booked(unit: BattleUnit) -> Dictionary:
	return _row(_source if not _source.is_empty() else FightSources.source(&"other", &"", "Other", unit))


## Runs a relic's start-of-fight hook; one that did something counts as used once.
func _start_relic(relic: RelicData, effect: RelicEffect) -> void:
	var previous := use_relic(relic)
	effect.on_battle_start(self)
	_source = previous
	for row in _sources.rows():
		if row["kind"] == &"relic" and row["id"] == relic.id and row["uses"] == 0:
			_row(_relic_source(relic))["uses"] = 1


## Every skill and ability gets a row up front, so the ones that did nothing show too.
func _register_sources() -> void:
	for unit in units + ([commander] as Array[BattleUnit]):
		if unit.team == Team.PLAYER:
			_register_unit(unit)


func _register_unit(unit: BattleUnit) -> void:
	for skill in unit.skill_sources:
		_row(FightSources.source(&"skill", skill["id"], skill["name"], unit))
	if not unit.ability_effects.is_empty():
		_row(FightSources.source(&"hero_skill", &"ability", unit.ability_name, unit))
	if not unit.part_ability.is_empty():
		_row(FightSources.source(&"hero_skill", &"part_ability", unit.part_ability["name"], unit))
	for entry in unit.hero_skills:
		if entry.has("fusion"):
			_row(FightSources.source(&"fusion", entry["fusion"].id, entry["fusion"].display_name, unit))
			continue
		var data: UnitData = entry["unit"]
		_row(FightSources.source(&"hero_skill", _skill_id(data, entry["index"]), data.skill_names[entry["index"]], unit))


## Who applied a status; null when nobody did (relics, perks).
func _status_source(unit: BattleUnit, status: BattleUnit.Status) -> BattleUnit:
	return find_unit(unit.status_sources.get(status, ""))


## Type of a hit for the damage monitor: attacks are physical, magic goes by its element.
static func damage_type(element: int, magic: bool) -> StringName:
	return ELEMENT_TYPES.get(element, &"magic") if magic else &"physical"


## Books removed HP + block, also per damage type (DAMAGE_TYPES). Uncredited damage to enemies counts for the player.
func _record_damage(source: BattleUnit, target: BattleUnit, removed: int, type: StringName, wheel: float = 1.0,
		base: int = -1) -> void:
	target.stats["taken"] += removed
	if source == null and target.team == Team.ENEMY:
		source = commander
	if source == null or source.team == target.team:
		return
	source.stats["damage"] += removed
	if removed > 0:
		var by_type: Dictionary = source.stats["by_type"]
		by_type[type] = int(by_type.get(type, 0)) + removed
	if source.team == Team.PLAYER:
		var booked := _booked(source)
		booked["damage"] += removed
		if removed > 0:
			var typed: Dictionary = booked["by_type"]
			typed[type] = int(typed.get(type, 0)) + removed
		if wheel > 1.0:
			booked["strong"] += removed
		elif wheel < 1.0:
			booked["weak"] += removed
	if removed > 0 and not target.is_alive():
		source.stats["kills"] += 1
	# Healing from damage works with the amount before the Mult.
	var dealt := removed if base < 0 else base
	if source == commander and dealt > 0:
		_lifesteal(dealt)


## Relics that heal You for part of your damage; fractions add up over hits.
func _lifesteal(dealt: int) -> void:
	var percent := 0
	for relic in relics:
		for effect in relic.effects:
			if effect != null:
				percent += effect.you_lifesteal_percent()
	if percent <= 0 or not commander.is_alive():
		return
	_lifesteal_pool += dealt * percent / 100.0
	var amount := int(_lifesteal_pool + 0.0001)
	if amount <= 0:
		return
	_lifesteal_pool -= amount
	if commander.hp < commander.max_hp:
		var reacting := _reacting
		_reacting = false
		var previous_source := _source
		for relic in relics:
			if relic.effects.any(func(e: RelicEffect) -> bool: return e != null and e.you_lifesteal_percent() > 0):
				_source = _relic_source(relic)
				break
		heal(commander, amount, commander)
		_source = previous_source
		_reacting = reacting


# ---------------------------------------------------------------- relics

## Living heroes and You.
func everyone() -> Array[BattleUnit]:
	var list := living(Team.PLAYER)
	if commander.is_alive():
		list.append(commander)
	return list


## Asks every relic effect to react; those that did are reported for the UI.
func _relic_hook(hook: Callable) -> void:
	for relic in relics:
		for effect in relic.effects:
			if finished:
				return
			if effect == null:
				continue
			var previous := use_relic(relic)
			var fired: bool = hook.call(effect)
			_source = previous
			if fired:
				report_relic(relic)


## Runs relic effects as magic of `element`, one level higher per world. It can happen in
## the middle of another effect, so the state of that one is put back afterwards.
func apply_relic_effects(effects: Array[Effect], source: BattleUnit, element: CardData.Element, focus: BattleUnit = null) -> bool:
	if finished:
		return false
	var previous := [_current_element, _magic, _caster, _spell_focus, _reacting, _aim, _spell, _source, _chosen]
	_spell = {}
	_current_element = element
	_magic = true
	_caster = source
	_spell_focus = null
	_aim = NO_AIM
	_chosen = null
	_reacting = false
	for effect in effects:
		if effect != null:
			effect.apply(self, source, _act_number - 1, focus)
	_current_element = previous[0]
	_magic = previous[1]
	_caster = previous[2]
	_spell_focus = previous[3]
	_reacting = previous[4]
	_aim = previous[5]
	_spell = previous[6]
	_source = previous[7]
	_chosen = previous[8]
	return true


func _first_attack_crit() -> float:
	var best := 0.0
	for relic in relics:
		for effect in relic.effects:
			if effect != null:
				best = maxf(best, effect.first_attack_crit())
	return best


## Once per fight a relic keeps a falling hero on its feet.
func _cheat_death(target: BattleUnit) -> void:
	_saves(target)
	if perk_rules != null:
		perk_rules.save(self, target)


func _saves(target: BattleUnit) -> void:
	if tile_rules != null:
		tile_rules.save(self, target)
	if target.is_alive() or target.team != Team.PLAYER or target.is_commander:
		return
	if relic_rules != null and relic_rules.save(self, target):
		return
	if _cheated_death:
		return
	for relic in relics:
		for effect in relic.effects:
			var percent := effect.cheat_death_percent() if effect != null else 0
			if percent > 0:
				_cheated_death = true
				target.hp = maxi(int(round(target.max_hp * percent / 100.0)), 1)
				report_relic(relic)
				return


func _check_half_hp(target: BattleUnit) -> void:
	if target.team != Team.PLAYER or target.is_totem() or target.was_below_half or not target.is_alive() or target.hp * 2 >= target.max_hp:
		return
	target.was_below_half = true
	_relic_hook(func(effect: RelicEffect) -> bool: return effect.on_half_hp(self, target))


func _on_died(unit: BattleUnit, killer: BattleUnit = null) -> void:
	_emit("died", {"unit": unit.id})
	if unit.summoned:
		unit.target = null
		return
	counts.on_died(unit)
	if unit.team == Team.ENEMY:
		ultimates.on_enemy_died(self, unit)
	if unit.team == Team.PLAYER and not unit.is_commander:
		_fallen.append(unit)
	# Before _check_end(): what the boss forbids and the leader does is over, its bombs too.
	if ban_rules != null:
		ban_rules.on_died(self, unit)
	if trick_rules != null:
		trick_rules.on_died(self, unit)
	gold_rules.on_died(unit, killer) # Before _check_end(): the last kill pays.
	if fusion_rules != null:
		fusion_rules.on_died(self, unit)
	if perk_rules != null:
		perk_rules.on_died(self, unit, killer)
	if hero_rules != null:
		hero_rules.on_died(self, unit, killer)
	if totem_rules != null:
		totem_rules.on_died(unit)
	_check_end()
	if not finished:
		if unit.team == Team.ENEMY:
			_renew_on_kill(killer)
		_spread_debuffs(unit)
	if relic_rules != null and not unit.is_commander:
		relic_rules.on_died(self, unit, killer)
	if tile_rules != null:
		tile_rules.on_died(self, unit, killer)
	if unit.team == Team.ENEMY:
		_relic_hook(func(effect: RelicEffect) -> bool: return effect.on_enemy_died(self))
	# Last, so relics that pass on a fallen hero's mana still see it.
	if _held.has(unit) and not unit.is_alive():
		_drop_card(unit)
	if not unit.is_alive():
		_casting.erase(unit) # The cast is lost.
	for hunter in units:
		if hunter.flags.get("prey", "") == unit.id and not hunter.flags.has("jump_at"):
			hunter.flags["jump_at"] = tick + JUMP_DELAY_TICKS
		if not unit.is_alive() and hunter.flags.get(ORDER, "") == unit.id:
			hunter.flags.erase(ORDER)


# ---------------------------------------------------------------- API for effects

## Targets of an effect, remembered for the level bonuses of a spell.
func effect_targets(source: BattleUnit, effect: Effect, focus: BattleUnit = null) -> Array[BattleUnit]:
	var result := living(Team.ENEMY) if _hits_all(source, effect) \
		else get_targets(source, effect.target, focus, effect.target_count, _chosen)
	if not _spell.is_empty():
		for unit in result:
			if not _spell["touched"].has(unit):
				_spell["touched"].append(unit)
	return result


## Totality: the damage of a card from the hand reaches everybody, also of one that hits a single enemy.
func _hits_all(source: BattleUnit, effect: Effect) -> bool:
	return _total and effect is DamageEffect and effect.targets_enemies() and source.is_commander and not _spell.is_empty() \
		and not _reacting


## `focus` is the unit being hit; `chosen` the one the player clicked, taken first when it can be reached.
func get_targets(source: BattleUnit, target: Effect.Target, focus: BattleUnit = null, count: int = 1,
		chosen: BattleUnit = null) -> Array[BattleUnit]:
	var foe_team := Team.ENEMY if source.team == Team.PLAYER else Team.PLAYER
	var foes := living(foe_team)
	var allies := living(source.team)
	if fusion_rules != null and source.team == Team.ENEMY:
		foes = fusion_rules.seen_by_enemies(self, foes)
	if ban_rules != null and source.team == Team.ENEMY:
		foes = ban_rules.seen_by_enemies(foes)
	# Without heroes on the board (totems are none) the player is their own ally, also outside the area.
	var solo := source.team == Team.PLAYER and not source.companion and _stands_alone()
	if source.companion:
		allies = _companion_team()
	# An aimed card only reaches its area on the side it aims at.
	var aimed := source.is_commander and _aim != NO_AIM
	if aimed and _aim_enemies:
		foes = _in_area(foes, _aim, _aim_radius, _aim_shape)
	elif aimed:
		allies = _in_area(allies, _aim, _aim_radius, _aim_shape)
	var result: Array[BattleUnit] = []
	match target:
		Effect.Target.ENEMY:
			var rest := foes.duplicate()
			if focus != null and focus.is_alive():
				result.append(focus)
				rest.erase(focus)
			elif rest.has(chosen) and count > 0 and not _reacting:
				result.append(chosen)
				rest.erase(chosen)
			while result.size() < count and not rest.is_empty() and not _reacting:
				var next := _closest_to_aim(rest) if aimed and _aim_enemies else _closest_to_source(source, rest)
				result.append(next)
				rest.erase(next)
		Effect.Target.RANDOM_ENEMY:
			var rest := foes.duplicate()
			# The targets this enemy announced, as far as they still stand.
			while result.size() < count and _in_skill and not source.skill_aims.is_empty():
				var next: BattleUnit = source.skill_aims.pop_front()
				if rest.has(next):
					result.append(next)
					rest.erase(next)
			while result.size() < count and not rest.is_empty():
				var next: BattleUnit = rest[rng.randi_range(0, rest.size() - 1)]
				result.append(next)
				rest.erase(next)
		Effect.Target.ALL_ENEMIES:
			result = foes
		Effect.Target.SELF:
			if source.is_commander and _spell_focus != null:
				if _spell_focus.is_alive():
					result.append(_spell_focus)
			elif source.companion:
				if commander.is_alive():
					result.append(commander)
			elif source.is_alive():
				result.append(source)
		Effect.Target.ALL_ALLIES:
			result = allies
		Effect.Target.YOU:
			if source.team == Team.PLAYER and commander.is_alive():
				result.append(commander)
		Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY:
			result = _pick(allies, target, count, chosen)
		Effect.Target.WEAKEST_ENEMY, Effect.Target.STRONGEST_ENEMY, Effect.Target.FULLEST_ENEMY:
			result = _pick(foes, target, count, chosen)
		Effect.Target.ALLY:
			var rest := allies.duplicate()
			while result.size() < count and not rest.is_empty():
				var next: BattleUnit = chosen
				if not rest.has(chosen):
					next = _closest_to_aim(rest) if aimed and not _aim_enemies else _closest_to_source(source, rest)
				result.append(next)
				rest.erase(next)
	if target in Effect.ENEMY_TARGETS:
		result = skill_rules.aimed_at(self, source, result)
	var friendly := target in [Effect.Target.ALL_ALLIES, Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY, Effect.Target.ALLY]
	if solo and commander.is_alive() and friendly:
		result.append(commander)
	# Enemies with no heroes in front of them target the player.
	if result.is_empty() and source.team == Team.ENEMY and target != Effect.Target.SELF and not friendly \
			and (fusion_rules == null or not fusion_rules.any_hidden(self)):
		result.append(commander)
	return result


func _pick(candidates: Array[BattleUnit], kind: Effect.Target, count: int, chosen: BattleUnit = null) -> Array[BattleUnit]:
	var rest := candidates.duplicate()
	var result: Array[BattleUnit] = []
	while result.size() < count and not rest.is_empty():
		var next := chosen if rest.has(chosen) else _ranked(rest, kind)
		result.append(next)
		rest.erase(next)
	return result


func _closest_to_aim(candidates: Array[BattleUnit]) -> BattleUnit:
	return _closest_to(candidates, _aim)


func _closest_to(candidates: Array[BattleUnit], spot: Vector2) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		if Vector2(unit.cell).distance_squared_to(spot) < Vector2(best.cell).distance_squared_to(spot):
			best = unit
	return best


## Spells hit the enemy closest to your side; units hit the closest enemy to themselves.
func _closest_to_source(source: BattleUnit, candidates: Array[BattleUnit]) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		if source.is_commander or source.companion:
			if unit.cell.y > best.cell.y or (unit.cell.y == best.cell.y and absi(unit.cell.x - 3) < absi(best.cell.x - 3)):
				best = unit
		elif _distance(source.cell, unit.cell) < _distance(source.cell, best.cell):
			best = unit
	return best


## `basic_attack` hits can crit. The attacker's Strength raises every hit.
## `options` come from hit_options() for card and ability effects.
func deal_damage(source: BattleUnit, target: BattleUnit, amount: float, basic_attack: bool = false,
		options: Dictionary = {}) -> void:
	if not target.is_alive() or target.companion or target.flags.has("wake"):
		return
	if skill_rules.mirrors(self, target):
		skill_rules.note_hit(self, source, target, amount)
		return
	if target.summoned:
		fusion_rules.hurt_summon(self, source, target, int(round(_scaled_hit(amount) * source.strength_factor())), "", basic_attack)
		return
	if (perk_rules != null and not basic_attack and perk_rules.dodges(self, source, target)) or _untouchable(target, source):
		_emit("miss", {"source": source.id, "target": target.id})
		return
	var element: int = _current_element if _current_element >= 0 else int(source.element)
	if relic_rules != null:
		element = relic_rules.hit_element(self, source, element, basic_attack)
		if relic_rules.elements.tracking and target.team == Team.ENEMY:
			relic_rules.elements.card_hits[target] = true
	var damage := _scaled_hit(amount) * source.strength_factor()
	if source.get_status(BattleUnit.Status.WEAK) > 0:
		damage *= rules.weak_factor
	# A direct hit of the spell itself: not of a reaction, a relic or a pair skill on the way.
	if not _spell.is_empty() and source.is_commander and target.team == Team.ENEMY and not _reacting and not _no_marks:
		damage *= _spell["factor"]
		if not _spell["helped"].has(target):
			_spell["helped"][target] = true
			damage += _spell["team_hit"] * _repeat_factor
		_spell["hits"].append({"target": target, "element": element, "amount": amount * float(_spell["factor"])})
	var crit := false
	var crit_factor := rules.crit_multiplier
	if relic_rules != null:
		crit_factor = relic_rules.crit_multiplier(source, crit_factor)
	crit_factor += source.mod_of("crit_damage") / 100.0
	if options.get("crit", 0) > 0 and rng.randi_range(1, 100) <= options["crit"]:
		crit = true
		damage *= crit_factor
	var crits: bool = basic_attack or (source.kit and _in_hero_skill and not _reacting)
	if crits and source.crit_chance > 0 and rng.randi_range(1, 100) <= mini(source.crit_chance, 100 if source.data == null or source.data.hero_class == null else rules.max_crit):
		crit = true
		damage *= crit_factor
	if basic_attack and source.team == Team.PLAYER and source.attacks_made == 1:
		var sure_crit := _first_attack_crit()
		if sure_crit > 0.0:
			damage *= maxf(sure_crit / (crit_factor if crit else 1.0), 1.0)
			crit = true
	if charm_rules.takes_crit(source, basic_attack) and not crit:
		crit = true
		damage *= crit_factor
	if bond_rules != null and not crit and bond_rules.crits(source, basic_attack):
		crit = true
		damage *= crit_factor
	if perk_rules != null:
		if not crit and perk_rules.forced_crit(source, basic_attack):
			crit = true
			damage *= crit_factor
		damage *= perk_rules.damage_factor(self, source)
	if source.kit and not _reacting:
		if not crit and ((crits and fusion_rules != null and fusion_rules.moves.forced_crit(self, source, target, basic_attack))
				or (basic_attack and hero_rules != null and hero_rules.forced_crit(source))):
			crit = true
			damage *= crit_factor
		if basic_attack:
			damage *= HeroMoves.aim_factor(source)
		if hero_rules != null:
			damage *= hero_rules.damage_factor(self, source)
	if tile_rules != null:
		var forced := tile_rules.forced_crit(source, target, basic_attack, crit, crit_factor, _reacting)
		if forced > 0.0:
			crit = true
			damage *= forced
		damage *= tile_rules.damage_factor(self, source, target, _reacting)
		if _magic and not basic_attack and not _reacting:
			tile_rules.note_skill_hit(source, target, roundi(amount), element)
	if relic_rules != null:
		damage *= relic_rules.damage_factor(self, source, target, element, basic_attack)
		if basic_attack and not crit:
			damage *= relic_rules.no_crit_factor(source)
	damage *= _enemy_factor(source, basic_attack)
	if ban_rules != null:
		damage *= ban_rules.damage_factor(self, source, element, basic_attack, _source.get("kind", &""))
	var true_damage: bool = options.get("true", false) or (tile_rules != null and tile_rules.is_true(source, _magic))
	var pierce := 100 if true_damage else block_pierce(source, element, options.get("pierce", 0))
	var wheel := relic_rules.wheel(self, source, target, element) if relic_rules != null else element_factor(rules, element, target.element)
	if true_damage:
		wheel = 1.0
	damage = _target_side(damage, source, target, element, options, wheel)
	if basic_attack and not true_damage:
		damage *= defense_factor(target)
	var returned := 0.0
	if target == commander and skill_rules.draws(source):
		returned = damage / maxf(damage_taken, 0.01) # In full: as it would hit a hero.
		damage *= skill_rules.strike_share()
	var total := maxi(int(round(damage)), 0)
	# What rounding cut off comes back under the Mult, so a hit is only rounded once.
	var rest := damage - total
	if fusion_rules != null:
		total = fusion_rules.incoming(self, source, target, total, basic_attack)
	if relic_rules != null:
		total = relic_rules.absorb(self, target, total)
	if tile_rules != null:
		total = tile_rules.incoming(self, source, target, total)
	if boss_rules != null:
		total = boss_rules.incoming(target, total)
	if options.get("strip_block", false):
		target.block = 0
		_stopped.erase(target)
	# The Mult goes in here, once. Whatever derives from this hit (healing, reflects, relics)
	# gets the amounts without it.
	var unmultiplied := total
	if total > 0:
		total = maxi(int(round((total + rest) * _mult_factor(source, target))), 0)
	if perk_rules != null and perk_rules.guard(self, source, target,
			total - (0 if basic_attack or not would_block(target) else stopped_part(total, pierce))):
		total = 0
	if bond_rules != null:
		total = bond_rules.incoming(self, source, target, total, basic_attack)
	var blocked := 0 if basic_attack else take_block(target, total, pierce)
	var hp_loss := total - blocked
	var hp_before := target.hp
	_drop_hp(target, hp_loss)
	target.stats["blocked"] += blocked
	var removed := hp_before - target.hp
	var base_blocked := mini(blocked, unmultiplied)
	var base_removed := mini(removed, unmultiplied - base_blocked)
	if fusion_rules != null:
		fusion_rules.note_taken(target, base_blocked + base_removed)
	if target == commander:
		counts.you_lost += removed
	_cheat_death(target)
	_record_damage(source, target, blocked + removed, damage_type(_reaction_element if _reacting else element, _magic), wheel,
		base_blocked + base_removed)
	_emit("damage", {"source": source.id, "target": target.id, "amount": hp_loss, "blocked": blocked,
		"hp": target.hp, "block": target.block, "element": element, "crit": crit, "basic": basic_attack,
		"effect": signi(int(signf(wheel - 1.0)))})
	if source.team == Team.PLAYER and target.team == Team.ENEMY:
		biggest_hit = maxi(biggest_hit, hp_loss)
	var thorns := target.get_status(BattleUnit.Status.THORNS)
	if thorns > 0 and source != target and not source.is_commander and source.is_alive():
		var thorns_source := _status_source(target, BattleUnit.Status.THORNS)
		var previous_source := _source
		_source = target.status_rows.get(BattleUnit.Status.THORNS, {})
		lose_hp(source, thorns * BattleUnit.THORNS_POWER, "Thorns", thorns_source if thorns_source != null else target)
		_source = previous_source
	if returned > 0.0:
		skill_rules.strike_back(self, source, returned)
	var burn := int(target.mod_of("burn_attackers"))
	if burn > 0 and source != target and not source.is_commander and source.is_alive():
		var caster := _caster
		_caster = target
		var previous_source := _source
		_source = _mod_source(target, "burn_attackers")
		add_status(source, BattleUnit.Status.BURN, burn)
		_source = previous_source
		_caster = caster
	_mod_lifesteal(source, target, base_removed)
	_check_half_hp(target)
	if not target.is_alive():
		_on_died(target, source)
	elif hp_loss > 0 and source.team == Team.PLAYER and target.team == Team.ENEMY:
		_mark_or_react(source, target, element)
	if relic_rules != null:
		relic_rules.after_hit(self, source, target, base_removed, base_blocked, basic_attack, element)
	if tile_rules != null:
		tile_rules.after_hit(self, source, target, base_removed, base_blocked, basic_attack, crit)
	if perk_rules != null:
		perk_rules.after_hit(self, source, target)
	if fusion_rules != null and source.team != target.team:
		fusion_rules.after_hit(self, source, target)
		fusion_rules.moves.on_hp_lost(fusion_rules, self, source, target, removed)
	if hero_rules != null and source.team != target.team and not finished:
		hero_rules.after_hit(self, source, target, base_removed, basic_attack, crit)


## DEFENSE of a hero: each point takes 1% off a basic attack.
static func defense_factor(target: BattleUnit) -> float:
	return 1.0 - clampi(target.skill_armor, 0, HeroMoves.DEFENSE_CAP) / 100.0 if target.kit else 1.0


## Nothing of the other side can hit it now (Smoke Bomb, First Shadow).
func _untouchable(target: BattleUnit, source: BattleUnit) -> bool:
	return source.team != target.team and target.kit and \
			(HeroMoves.untouchable(self, target) or (hero_rules != null and hero_rules.untouchable(self, target)))


## Percent of a hit that ignores Block: the effect's own, tiles and relics.
func block_pierce(source: BattleUnit, element: int, pierce: int) -> int:
	if tile_rules != null:
		pierce += tile_rules.skill_pierce(source)
	if relic_rules != null:
		pierce += relic_rules.block_pierce(source, element)
	return clampi(pierce, 0, 100)


## What the damage of an enemy is multiplied by: the size of its skills, and the rule of a boss.
func _enemy_factor(source: BattleUnit, basic_attack: bool) -> float:
	var factor := 1.0
	if not basic_attack and source.team == Team.ENEMY and not (boss_skills != null and boss_skills.casting):
		factor = source.skill_factor
	if boss_rules != null:
		factor *= boss_rules.damage_factor(self, source, basic_attack)
	return factor


# Block stops skills, never basic attacks: 1 point stops everything one cast does to a unit, all its hits and
# debuffs. What hits outside a cast (an area on the ground, a relic) counts as a skill of one hit.

## A card, skill or recipe starts to resolve. Give the result to end_skill() when it is done.
func begin_skill() -> Array:
	var previous := [_in_skill, _stopped]
	_in_skill = true
	_stopped = {}
	return previous


func end_skill(previous: Array) -> void:
	_in_skill = previous[0]
	_stopped = previous[1]


## Whether Block stops (or already stopped) the skill that resolves now, for `target`.
func would_block(target: BattleUnit) -> bool:
	return target.block > 0 or _stopped.has(target)


## Block stopped the skill that resolves now for `target`.
func is_stopped(target: BattleUnit) -> bool:
	return _stopped.has(target)


## The skill that resolves now is over for `target` (bonds that hold Block for others use this).
func stop_skill(target: BattleUnit) -> void:
	if _in_skill:
		_stopped[target] = true


## The skill meets the Block of `target`: the first time one point is used up. True when it is stopped.
func use_block(target: BattleUnit) -> bool:
	if _stopped.has(target):
		return true
	if hero_rules != null:
		var holder := hero_rules.shield_of(self, target)
		if holder != target:
			holder.block -= 1
			stop_skill(target)
			_emit("block", {"target": holder.id, "amount": -1, "block": holder.block})
			return true
	if target.block <= 0:
		return false
	target.block -= 1
	stop_skill(target)
	if hero_rules != null:
		hero_rules.on_blocked(self, _caster, target)
	return true


## Damage that Block stops of a hit of `total`: all but the pierced part.
static func stopped_part(total: int, pierce: int) -> int:
	return 0 if total <= 0 or pierce >= 100 else total - int(round(total * pierce / 100.0))


## A hit of a skill meets Block. Returns the damage it stopped (damage_preview, bonds and guards use it too).
func take_block(target: BattleUnit, total: int, pierce: int = 0) -> int:
	return stopped_part(total, pierce) if total > 0 and pierce < 100 and use_block(target) else 0


## Something harmful of a skill of the other side, other than damage: true when Block stops it.
func _debuff_stopped(target: BattleUnit) -> bool:
	if not _in_skill or _caster == null or _caster.team == target.team:
		return false
	if _untouchable(target, _caster):
		return true
	var before := target.block
	var stopped := use_block(target)
	if target.block < before:
		_emit("block", {"target": target.id, "amount": -1, "block": target.block})
	return stopped


## Everything on the target's side of a hit.
func _target_side(damage: float, source: BattleUnit, target: BattleUnit, element: int, options: Dictionary,
		wheel: float) -> float:
	if target.get_status(BattleUnit.Status.SHOCK) > 0:
		damage *= rules.shock_factor
	var poison := target.get_status(BattleUnit.Status.POISON)
	if poison > 0:
		damage *= 1.0 + minf(poison * rules.poison_damage_taken, rules.poison_damage_cap)
	damage *= wheel
	damage *= maxf(1.0 + source.mod_of("dealt:%d" % element) / 100.0, 0.0)
	damage *= 1.0 + target.mod_of("taken") / 100.0
	if _reacting:
		damage *= 1.0 + _reaction_damage / 100.0
	if options.get("execute_bonus", 0) != 0 and target.hp * 100 < target.max_hp * int(options["execute_below"]):
		damage *= 1.0 + options["execute_bonus"] / 100.0
	if source.team == Team.PLAYER:
		for relic in relics:
			for effect in relic.effects:
				if effect != null:
					damage *= effect.damage_multiplier(element)
	if target.is_commander and source.team == Team.ENEMY:
		damage *= damage_taken
	return damage


## The Mult on a hit: only your side's damage to enemies (uncredited damage counts as yours).
func _mult_factor(source: BattleUnit, target: BattleUnit) -> float:
	if target.team != Team.ENEMY or (source != null and source.team != Team.PLAYER):
		return 1.0
	return (mult.hit_value() if _mult_override < 0.0 else _mult_override) * mult.damage_share


## Opposite elements (TeamMult.OPPOSITES) are strong against each other, both ways. An element
## hits its own for element_same. Everything else is 1.
static func element_factor(p_rules: GameRules, attack_element: int, target_element: int) -> float:
	if TeamMult.opposites(attack_element, target_element):
		return p_rules.element_strong
	if attack_element == target_element and attack_element != CardData.Element.NEUTRAL:
		return p_rules.element_same
	return 1.0


## Whether hits of this unit mark enemies and set off reactions: You (your cards) and totems do,
## heroes and what they summon only with GameRules.hero_element_pairs.
func mixes_elements(source: BattleUnit) -> bool:
	return hero_pairs or source.is_commander or source.is_totem()


## Player-side elemental damage marks an enemy; a different element on a marked enemy
## consumes the mark and sets off the matching combo at reduced power.
func _mark_or_react(source: BattleUnit, target: BattleUnit, element: int) -> void:
	if not mixes_elements(source):
		return
	var mark_bonus := 0
	if _spell_level(CardData.SpellGroup.DAMAGE) >= 2:
		mark_bonus = 30 if _spell["level"] >= 4 else 15
	if not _reacting and not _no_marks and element != CardData.Element.NEUTRAL and element == target.mark:
		target.mark_bonus = maxi(target.mark_bonus, mark_bonus)
	if finished or _reacting or _no_marks or element == CardData.Element.NEUTRAL or element == target.mark \
			or (tick < target.mark_ready_tick and not _trigger_mark) \
			or (_in_hero_skill and _skill_reacted):
		return
	var rain := fusion_rules.rain_cooldown(turn_ticks()) if fusion_rules != null else 0
	if rain > 0 and tick < int(target.flags.get("rain_ready", 0)):
		return
	var combo := _combo_for(target.mark, element) if target.mark != CardData.Element.NEUTRAL else null
	if combo == null:
		target.mark = element
		target.mark_bonus = mark_bonus
		_emit("mark", {"target": target.id, "element": element})
		return
	var strength := target.mark_bonus
	target.mark_bonus = 0
	var old_mark := target.mark
	target.mark = CardData.Element.NEUTRAL
	target.mark_ready_tick = tick + ticks(rules.reaction_cooldown_turns)
	if rain > 0:
		target.mark_ready_tick = tick + rain
		target.flags["rain_ready"] = tick + rain
	_emit("mark", {"target": target.id, "element": target.mark})
	var shape := _effect_shape(combo.effects)
	_emit("reaction", {"unit": source.id, "target": target.id, "name": combo.display_name, "fx": _combo_fx(combo),
		"aoe": shape["aoe"], "allies": shape["allies"]})
	charm_rules.on_reaction(tick)
	var previous := [_current_element, _magic, _caster, _spell_focus, _aim, _spell, _source, _chosen]
	_source = _unit_source(source, &"reaction", combo.id, combo.display_name)
	if not _source.is_empty():
		_row(_source)["uses"] += 1
	_spell = {}
	_current_element = combo.element_a
	_magic = true
	_caster = source
	_spell_focus = null
	_aim = NO_AIM
	_chosen = null
	_reacting = true
	_reaction_name = combo.display_name
	_reaction_element = element
	_reaction_factor = relic_rules.reaction_factor(source, combo) if relic_rules != null else 1.0
	_reaction_factor *= 1.0 + strength / 100.0
	_reaction_damage = source.mod_of("reaction")
	_full_reaction = _amplify_mark
	_skill_reacted = true
	for effect in combo.effects:
		if effect != null:
			effect.apply(self, source, source.level - 1, target)
	_reacting = false
	_full_reaction = false
	_current_element = previous[0]
	_magic = previous[1]
	_caster = previous[2]
	_spell_focus = previous[3]
	_aim = previous[4]
	_spell = previous[5]
	_source = previous[6]
	_chosen = previous[7]
	if relic_rules != null:
		relic_rules.on_reaction(self, source, target, combo, old_mark)


## Leaves a mark (or sets off a reaction) as if this unit hit the enemy with `element`. At most
## one reaction together with the skill that was just cast.
func mark_enemy(source: BattleUnit, target: BattleUnit, element: int) -> void:
	_in_hero_skill = true
	_mark_or_react(source, target, element)
	_in_hero_skill = false


func set_mark(target: BattleUnit, element: int) -> void:
	target.mark = element
	target.mark_bonus = 0
	_emit("mark", {"target": target.id, "element": element})


## Damage by a relic on behalf of a hero: a fixed amount that leaves no mark.
func relic_damage(source: BattleUnit, target: BattleUnit, amount: int, element: int) -> void:
	if finished or amount <= 0:
		return
	var previous := [_current_element, _magic, _reacting, _no_marks]
	_current_element = element
	_reacting = false
	_no_marks = true
	_deal_skill_damage(source, target, amount, element != CardData.Element.NEUTRAL)
	_current_element = previous[0]
	_magic = previous[1]
	_reacting = previous[2]
	_no_marks = previous[3]


## A hit of a fusion skill, apart from whatever is resolving. `reacted` says whether this cast
## already set off its reaction; returns that for the next hit. Without `marks` it leaves none.
func isolated_hit(source: BattleUnit, target: BattleUnit, amount: float, element: int, magic: bool,
		from: Dictionary, reacted: bool, marks: bool) -> bool:
	if finished or not target.is_alive():
		return reacted
	var previous := [_current_element, _magic, _caster, _source, _reacting, _no_marks, _in_hero_skill, _skill_reacted,
		_spell, _aim, _trigger_mark, _amplify_mark]
	_current_element = element
	_caster = source
	_source = from
	_reacting = false
	_no_marks = not marks
	_in_hero_skill = true
	_skill_reacted = reacted
	_spell = {}
	_aim = NO_AIM
	_trigger_mark = false
	_amplify_mark = false
	_deal_skill_damage(source, target, amount, magic)
	var result := _skill_reacted
	_current_element = previous[0]
	_magic = previous[1]
	_caster = previous[2]
	_source = previous[3]
	_reacting = previous[4]
	_no_marks = previous[5]
	_in_hero_skill = previous[6]
	_skill_reacted = previous[7]
	_spell = previous[8]
	_aim = previous[9]
	_trigger_mark = previous[10]
	_amplify_mark = previous[11]
	return result


func is_reacting() -> bool:
	return _reacting


func reaction_name() -> String:
	return _reaction_name if _reacting else ""


func is_magic() -> bool:
	return _magic


## _scaled() for a hit, which is not rounded yet.
func _scaled_hit(amount: float) -> float:
	if tile_rules != null and amount > 0.0:
		amount = tile_rules.echo_hit(amount)
	if _repeat_factor != 1.0 and amount > 0.0:
		amount = maxf(amount * _repeat_factor, 1.0)
	if not _reacting or amount <= 0.0:
		return amount
	return maxf(amount * (1.0 if _full_reaction else rules.reaction_power) * _reaction_factor, 1.0)


## Damage, healing, block and status amounts while a reaction resolves.
func _scaled(amount: int) -> int:
	if tile_rules != null and amount > 0:
		amount = tile_rules.echo_scale(amount)
	if _repeat_factor != 1.0 and amount > 0:
		amount = maxi(int(round(amount * _repeat_factor)), 1)
	if not _reacting or amount <= 0:
		return amount
	return maxi(int(round(amount * (1.0 if _full_reaction else rules.reaction_power) * _reaction_factor)), 1)


## HP loss that ignores Block and Strength (Burn, Poison, Thorns). `amount` is before the Mult; pass
## `multiplied` false for damage by the target's max HP.
func lose_hp(target: BattleUnit, amount: int, cause: String, source: BattleUnit = null, multiplied: bool = true) -> void:
	if not target.is_alive() or target.companion or target.flags.has("wake") or skill_rules.mirrors(self, target):
		return
	if target.summoned:
		fusion_rules.hurt_summon(self, source, target, amount, cause)
		return
	if tile_rules != null and (cause == "Burn" or cause == "Poison"):
		amount = tile_rules.incoming(self, source, target, amount)
	elif tile_rules != null and cause != "Guard":
		amount = tile_rules.guarded(self, target, amount)
	if fusion_rules != null:
		amount = fusion_rules.reduced(target, amount)
		if cause != "Guard":
			amount = fusion_rules.redirected(self, source, target, amount)
	if boss_rules != null:
		amount = boss_rules.incoming(target, amount)
	var unmultiplied := amount
	if multiplied and not cause in NO_MULT_CAUSES:
		amount = int(round(amount * _mult_factor(source, target)))
	if perk_rules != null and cause != "Guard" and perk_rules.guard(self, source, target, amount):
		amount = 0
	if bond_rules != null:
		amount = bond_rules.loss(self, target, amount)
	var hp_before := target.hp
	_drop_hp(target, amount)
	var removed := hp_before - target.hp
	var base_removed := mini(removed, unmultiplied)
	if fusion_rules != null:
		fusion_rules.note_taken(target, base_removed)
	if target == commander:
		counts.you_lost += removed
	_cheat_death(target)
	_record_damage(source, target, removed, CAUSE_TYPES.get(cause, &"other"), 1.0, base_removed)
	if relic_rules != null and (cause == "Burn" or cause == "Poison"):
		relic_rules.after_dot(self, source, base_removed)
	_emit("lose_hp", {"target": target.id, "amount": amount, "cause": cause, "hp": target.hp})
	_check_half_hp(target)
	if not target.is_alive():
		_on_died(target, source)
	if tile_rules != null:
		tile_rules.after_loss(self, target)
	if fusion_rules != null and target.team == Team.ENEMY and (source == null or source.team == Team.PLAYER):
		fusion_rules.moves.on_hp_lost(fusion_rules, self, source, target, removed)


## Tells the screen that a relic changed a unit's HP outside heal() and lose_hp().
func report_hp(unit: BattleUnit, cause: String, change: int) -> void:
	if change >= 0:
		_emit("heal", {"target": unit.id, "amount": change, "hp": unit.hp})
	else:
		_emit("lose_hp", {"target": unit.id, "amount": -change, "cause": cause, "hp": unit.hp})


func report_relic(relic: RelicData) -> void:
	_row(_relic_source(relic))["uses"] += 1
	_emit("relic", {"id": String(relic.id), "name": relic.display_name})


func can_act(unit: BattleUnit) -> bool:
	return unit.is_alive() and unit.stun_ticks == 0 and not unit.flags.has("wake")


## Whether the bond card may be played now.
func bond_ready() -> bool:
	return bond_rules != null and bond_rules.ready(self)


static func cells_apart(a: Vector2i, b: Vector2i) -> int:
	return _distance(a, b)


## Every source gives 1 Block at a time, up to rules.max_block.
func gain_block(target: BattleUnit) -> void:
	if target.companion or target.block >= rules.max_block \
			or (relic_rules != null and not relic_rules.may_gain_block(self, _caster, target)):
		return
	const amount := 1
	target.block += amount
	var giver := _caster if _caster != null else target
	giver.stats["shield"] += amount
	if giver.team == Team.PLAYER:
		_booked(giver)["shield"] += amount
	_emit("block", {"target": target.id, "amount": amount, "block": target.block})
	if hero_rules != null:
		hero_rules.share_buff(self, target, gain_block)


## Returns what did not fit (overheal).
func heal(target: BattleUnit, amount: int, source: BattleUnit = null) -> int:
	if target.companion:
		return 0
	amount = _scaled(amount)
	if source == null:
		source = _caster if _caster != null else target
	if relic_rules != null:
		amount = relic_rules.heal_amount(self, source, target, amount, _current_element)
	if target.mod_of("healed") != 0.0:
		amount = maxi(int(round(amount * (1.0 + target.mod_of("healed") / 100.0))), 0)
	var swarm := fusion_rules.swarm(target) if fusion_rules != null else {}
	if not swarm.is_empty():
		amount *= 2
	var before := target.hp
	target.hp = mini(target.hp + amount, target.max_hp)
	source.stats["healing"] += target.hp - before
	if source.team == Team.PLAYER:
		_booked(source)["healing"] += target.hp - before
	_emit("heal", {"target": target.id, "amount": target.hp - before, "hp": target.hp})
	var over := maxi(amount - (target.hp - before), 0)
	if hero_rules != null and not finished:
		hero_rules.on_heal(self, target, over, _ticking)
	if over > 0 and not swarm.is_empty():
		fusion_rules.overheal_block(self, swarm, target)
		return 0
	return over if tile_rules == null else tile_rules.overheal(self, target, over)


## Whether healing this unit does anything now.
func wants_heal(unit: BattleUnit) -> bool:
	return unit.hp < unit.max_hp or (tile_rules != null and tile_rules.overheals(unit)) \
		or (fusion_rules != null and not fusion_rules.swarm(unit).is_empty())


func add_status(target: BattleUnit, status: BattleUnit.Status, stacks: int) -> void:
	# Numbers of retired statuses do nothing.
	if target.companion or not BattleUnit.STATUS_NAMES.has(status):
		return
	if stacks > 0 and status in DEBUFF_STATUSES and skill_rules.mirrors(self, target):
		skill_rules.note_back([&"status", status, float(stacks)])
		return
	if stacks > 0 and status in DEBUFF_STATUSES and _debuff_stopped(target):
		return
	if status == BattleUnit.Status.STUN and stacks <= 0:
		cleanse(target, 0, [status] as Array[int])
		return
	# Heroes are never silenced by enemies; it weakens them instead.
	if status == BattleUnit.Status.SILENCE and stacks > 0 and target.team == Team.PLAYER \
			and _caster != null and _caster.team == Team.ENEMY:
		status = BattleUnit.Status.WEAK
	stacks = _scaled(stacks)
	if stacks > 0 and _immune(target, status):
		return
	if relic_rules != null and stacks > 0:
		stacks = relic_rules.status_stacks(self, _caster, target, status, stacks, _current_element)
		if stacks <= 0:
			return
	if status == BattleUnit.Status.STUN:
		stun(target, stacks * turn_ticks() / 2)
		return
	target.change_status(status, stacks)
	if stacks > 0:
		if _caster != null:
			target.status_sources[status] = _caster.id
		else:
			target.status_sources.erase(status)
		if _source.is_empty():
			target.status_rows.erase(status)
		else:
			target.status_rows[status] = _source
	_emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": stacks,
		"text": target.status_text()})
	if hero_rules != null and stacks > 0 and not status in DEBUFF_STATUSES:
		hero_rules.share_buff(self, target, func(unit: BattleUnit) -> void: add_status(unit, status, stacks))


## Enemy effect: a curse card goes into the player's deck (RunState adds it after the
## event; the sim only records it so headless runs can see it too).
func add_curse_card(curse: CardData) -> void:
	if added_curses.size() >= rules.max_curses_per_fight or skill_rules.stops_skill():
		return
	added_curses.append(curse)
	_emit("add_curse", {"card_id": String(curse.id), "name": curse.display_name})


## Asks the battle screen to draw cards (the sim does not own the hand).
func request_draw(count: int) -> void:
	_emit("draw_request", {"count": count})


func request_energy(amount: int) -> void:
	_emit("energy_request", {"amount": amount})


## Asks for a card that was played back in the hand.
func request_card(card: CardInstance) -> void:
	_emit("return_card", {"card": card.uid, "hero": 0})


## The same for any CARD of a hero.
func request_hero_card(unit: BattleUnit) -> void:
	_emit("return_card", {"card": 0, "hero": unit.card.uid if unit.card != null else 0})


# ---------------------------------------------------------------- spell building blocks

## Level (1-4) of the resolving spell if it is of `group`, else 0.
func _spell_level(group: CardData.SpellGroup) -> int:
	return int(_spell["level"]) if not _spell.is_empty() and _spell["group"] == group else 0


## DamageEffect fields plus the level bonuses of a damage spell.
func hit_options(effect: DamageEffect) -> Dictionary:
	var level := _spell_level(CardData.SpellGroup.DAMAGE)
	return {"pierce": 100 if effect.true_damage else mini(effect.pierce + (15 if level >= 3 else 0), 100), "true": effect.true_damage,
		"strip_block": effect.strip_block, "execute_below": effect.execute_below, "execute_bonus": effect.execute_bonus,
		"crit": 20 if level >= 4 else 0}


## A heal by an effect, with the level bonuses of a healing spell.
func spell_heal(target: BattleUnit, amount: int) -> void:
	var level := _spell_level(CardData.SpellGroup.HEALING)
	if level >= 2 and target.hp * 2 < target.max_hp:
		amount = int(round(amount * 1.1))
	var first: bool = level > 0 and not _spell["healed"].has(target)
	if first:
		_spell["healed"].append(target)
		if level >= 4:
			cleanse(target, 1)
	var over := heal(target, amount)
	if level >= 4 and over > 0 and not target.flags.has("overheal_block"):
		# 1 Block, once per turn.
		target.flags["overheal_block"] = true
		gain_block(target)
	if first and level >= 3:
		add_mod(target, "level:regen", {"regen": 4.0}, 1.0)


## Key under which an effect's stat change is renewed.
func mod_key(effect: Effect) -> String:
	if _spell.is_empty():
		return "effect:%d" % effect.get_instance_id()
	return "%s#%d" % [_spell["card"], _spell.get("index", _spell["effects"].find(effect))]


## A stat change for `turns` (0 = the rest of the fight). The same key only renews it.
func add_mod(target: BattleUnit, key: String, stats: Dictionary, turns: float,
		when: int = StatModEffect.When.ALWAYS) -> void:
	if finished or not target.is_alive() or target.companion:
		return
	var harmful := false
	for stat: String in stats:
		harmful = harmful or StatModEffect.is_harmful(stat, stats[stat])
	if harmful and skill_rules.mirrors(self, target):
		skill_rules.note_back([&"mod", key, stats, turns, when])
		return
	if harmful and _debuff_stopped(target):
		return
	var length := ticks(turns)
	var entry := {"key": key, "source": _source, "card": _spell.get("card", ""), "stats": stats.duplicate(), "ticks": length,
		"until": tick + length if length > 0 else NEVER, "when": when,
		"renew": target.team == Team.PLAYER and _spell_level(CardData.SpellGroup.BUFF) >= 4}
	var index := -1
	for i in target.mods.size():
		if target.mods[i]["key"] == key:
			index = i
	if index < 0:
		target.mods.append(entry)
		_emit("buff", {"target": target.id, "text": StatModEffect.stat_text(stats)})
	else:
		target.mods[index] = entry
	_refresh_mods(target)
	if hero_rules != null and not harmful:
		hero_rules.share_buff(self, target, func(unit: BattleUnit) -> void: add_mod(unit, key, stats, turns, when))
	if harmful and not key.begins_with("level:"):
		_note_debuff(target, -1, turns if turns > 0.0 else -1.0)


## Called for every status an effect applies, for the level bonuses of debuff spells.
func note_status(target: BattleUnit, status: int, stacks: int) -> void:
	if status in DEBUFF_STATUSES and target.get_status(status as BattleUnit.Status) > 0:
		var turns := float(stacks) # Weak, Shock, Silence: turns; Poison: points that last a turn each.
		if status == BattleUnit.Status.STUN:
			turns = stacks / 2.0
		elif status == BattleUnit.Status.BURN:
			turns = 1.0
		_note_debuff(target, status, turns)


## Level 3 of a debuff spell cuts healing while it lasts, level 4 remembers what moves on death.
func _note_debuff(target: BattleUnit, status: int, turns: float) -> void:
	var level := _spell_level(CardData.SpellGroup.DEBUFF)
	if level < 3 or target.team != Team.ENEMY or not target.is_alive():
		return
	var key := "level:healed:%s" % _spell["card"]
	var until := NEVER if turns < 0.0 else tick + ticks(turns)
	for entry in target.mods:
		if entry["key"] == key:
			until = maxi(until, entry["until"])
	add_mod(target, key, {"healed": -20.0}, 0.0 if until == NEVER else float(until - tick) / turn_ticks())
	if level < 4:
		return
	if target.spread.get("card", "") != _spell["card"]:
		target.spread = {"card": _spell["card"], "statuses": []}
	if status >= 0 and not target.spread["statuses"].has(status):
		target.spread["statuses"].append(status)


## The card's debuffs that are still on a dying enemy jump to the nearest one, once.
func _spread_debuffs(unit: BattleUnit) -> void:
	if unit.spread.is_empty():
		return
	var info := unit.spread
	unit.spread = {}
	var next: BattleUnit = null
	for other in living(unit.team):
		if next == null or _distance(other.cell, unit.cell) < _distance(next.cell, unit.cell):
			next = other
	if next == null:
		return
	# Not part of whatever killed the unit.
	var previous := [_reacting, _caster, _spell, _source]
	_reacting = false
	_caster = commander
	_spell = {}
	for status: int in info["statuses"]:
		var stacks := unit.get_status(status as BattleUnit.Status)
		if stacks > 0:
			_source = unit.status_rows.get(status, {})
			add_status(next, status as BattleUnit.Status, stacks)
	for entry in unit.mods:
		if entry["card"] == info["card"] and tick < entry["until"]:
			next.mods = next.mods.filter(func(m: Dictionary) -> bool: return m["key"] != entry["key"])
			next.mods.append(entry.duplicate(true))
			_emit("buff", {"target": next.id, "text": StatModEffect.stat_text(entry["stats"])})
	_refresh_mods(next)
	_reacting = previous[0]
	_caster = previous[1]
	_spell = previous[2]
	_source = previous[3]


## Level 4 of a buff spell: a kill by a buffed unit starts its duration again for everyone.
func _renew_on_kill(killer: BattleUnit) -> void:
	if killer == null:
		return
	var cards: Array[String] = []
	for entry in killer.mods:
		if entry["renew"]:
			cards.append(entry["card"])
	if cards.is_empty():
		return
	for unit in units + ([commander] as Array[BattleUnit]):
		for entry in unit.mods:
			if entry["renew"] and entry["card"] in cards and entry["ticks"] > 0:
				entry["until"] = tick + entry["ticks"]


## Drops changes that ran out; a change made before step n lasts exactly its ticks.
func _tick_mods() -> void:
	for unit in units:
		if not unit.mods.is_empty():
			_expire_mods(unit)
	if not commander.mods.is_empty():
		_expire_mods(commander)


func _expire_mods(unit: BattleUnit) -> void:
	unit.mods = unit.mods.filter(func(m: Dictionary) -> bool: return tick <= m["until"])
	_refresh_mods(unit)


func is_opening() -> bool:
	return relic_rules.is_opening(self) if relic_rules != null else tick < ticks(OPENING_TURNS)


## Adds up the working changes and puts the difference into the unit's fields.
func _refresh_mods(unit: BattleUnit) -> void:
	var total := {}
	var opening := is_opening()
	for entry in unit.mods:
		if (entry["when"] == StatModEffect.When.OPENING and not opening) or (entry["when"] == StatModEffect.When.LATE and opening):
			continue
		for stat: String in entry["stats"]:
			total[stat] = float(total.get(stat, 0.0)) + float(entry["stats"][stat])
	for stat: String in ["dodge", "miss", "lifesteal"]:
		if total.has(stat):
			total[stat] = clampf(total[stat], 0.0, 60.0)
	if total.has("taken"):
		total["taken"] = maxf(total["taken"], -60.0)
	unit.mod = total
	unit.strength += _mod_change(unit, "strength", total.get("strength", 0.0))
	unit.crit_chance += _mod_change(unit, "crit", total.get("crit", 0.0))


func _mod_change(unit: BattleUnit, stat: String, amount: float) -> int:
	var value := int(round(amount))
	var change := value - int(unit.mod_applied.get(stat, 0))
	unit.mod_applied[stat] = value
	return change


func _immune(target: BattleUnit, status: BattleUnit.Status) -> bool:
	if target.flags.has("ashes"):
		return true
	if tile_rules != null and tile_rules.immune(target, status):
		return true
	return target.mod_of("unstoppable") > 0.0 and status == BattleUnit.Status.STUN


## Takes HP down to the floor of what can't die now.
func _drop_hp(target: BattleUnit, loss: int) -> void:
	if loss > 0 and loss >= target.hp:
		ultimates.note_save(self, target)
	target.hp = maxi(target.hp - loss, _hp_floor(target))


func _hp_floor(target: BattleUnit) -> int:
	if ultimates.undying(self, target):
		return 1
	if (fusion_rules != null and fusion_rules.undying(target)) or (perk_rules != null and perk_rules.standing(target)) or (bond_rules != null and bond_rules.holds(target)):
		return 1
	if tile_rules != null and tile_rules.undying(self, target):
		return 1
	return 1 if target.mod_of("undying") > 0.0 else 0


## The "lifesteal" stat; You get a third of it, like of relic lifesteal.
func _mod_lifesteal(source: BattleUnit, target: BattleUnit, removed: int) -> void:
	var percent := source.mod_of("lifesteal")
	if percent <= 0.0 or removed <= 0 or _reacting or source.team == target.team or not source.is_alive():
		return
	if source.is_commander:
		percent *= RelicRules.YOU_STEAL
	var stored: float = source.flags.get("mod_leech", 0.0) + removed * percent / 100.0
	var whole := int(stored + 0.0001)
	source.flags["mod_leech"] = stored - whole
	if whole > 0 and wants_heal(source):
		var previous_source := _source
		_source = _mod_source(source, "lifesteal")
		heal(source, whole, source)
		_source = previous_source


func drain_mana(unit: BattleUnit, amount: int) -> void:
	if skill_rules.mirrors(self, unit):
		skill_rules.note_back([&"drain", 0, float(amount)])
		return
	if unit.companion or unit.max_mana <= 0 or finished or amount <= 0 or _debuff_stopped(unit):
		return
	unit.mana = maxi(unit.mana - amount, 0)
	_emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
	# A bar that is no longer full takes its skill card along.
	if _held.has(unit) and unit.mana < unit.max_mana:
		_remove_card(unit, false)


## Removes up to `count` debuffs (0 = all): statuses in `only`, or every debuff status and
## the harmful part of stat changes.
func cleanse(unit: BattleUnit, count: int = 0, only: Array[int] = []) -> void:
	var removed := 0
	for status: int in DEBUFF_STATUSES if only.is_empty() else only:
		if (count > 0 and removed >= count) or unit.get_status(status as BattleUnit.Status) <= 0:
			continue
		if status == BattleUnit.Status.STUN:
			unit.stun_ticks = 0
			_end_stun(unit)
		else:
			add_status(unit, status as BattleUnit.Status, -unit.get_status(status as BattleUnit.Status))
		removed += 1
	if only.is_empty():
		removed += _strip_mods(unit, true, count - removed if count > 0 else 0, count > 0 and removed >= count)
	if removed > 0:
		_emit("cleanse", {"target": unit.id, "count": removed})


## Takes the harmful (or helpful) stats out of up to `count` changes (0 = all).
func _strip_mods(unit: BattleUnit, harmful: bool, count: int, done: bool = false) -> int:
	var removed := 0
	for entry in unit.mods.duplicate():
		if done or (count > 0 and removed >= count):
			break
		# Buff tiles cannot be taken away.
		if String(entry["key"]).begins_with("tile"):
			continue
		var stats: Dictionary = entry["stats"]
		var drop := stats.keys().filter(func(stat: String) -> bool:
			return StatModEffect.is_harmful(stat, stats[stat]) == harmful and float(stats[stat]) != 0.0)
		if drop.is_empty():
			continue
		for stat: String in drop:
			stats.erase(stat)
		if stats.is_empty():
			unit.mods.erase(entry)
		removed += 1
	if removed > 0:
		_refresh_mods(unit)
	return removed


func corrupt(target: BattleUnit, weak_turns: int) -> void:
	if skill_rules.mirrors(self, target):
		skill_rules.note_back([&"corrupt", 0, float(weak_turns)])
		return
	var kinds := 0
	for status: BattleUnit.Status in [BattleUnit.Status.STRENGTH, BattleUnit.Status.REGEN, BattleUnit.Status.THORNS]:
		if target.get_status(status) > 0:
			add_status(target, status, -target.get_status(status))
			kinds += 1
	if target.block > 0:
		_emit("block", {"target": target.id, "amount": -target.block, "block": 0})
		target.block = 0
		kinds += 1
	if _strip_mods(target, false, 0) > 0:
		kinds += 1
	if kinds > 0 and weak_turns > 0:
		add_status(target, BattleUnit.Status.WEAK, kinds * weak_turns)
		note_status(target, BattleUnit.Status.WEAK, kinds * weak_turns)


## Brings back the first fallen hero; null when there is none.
func revive(team: int, hp_percent: int) -> BattleUnit:
	if team != Team.PLAYER or finished or _world_ending >= 100:
		return null
	while not _fallen.is_empty():
		var unit: BattleUnit = _fallen.pop_front()
		if unit.is_alive():
			continue
		var cell := _free_cell(Vector2(unit.cell), unit)
		unit.mods.clear()
		_refresh_mods(unit)
		unit.statuses.clear()
		unit.status_sources.clear()
		unit.status_rows.clear()
		unit.block = 0
		unit.mark = CardData.Element.NEUTRAL
		unit.stun_ticks = 0
		unit.attack_cooldown = 0
		unit.move_cooldown = 0
		unit.target = null
		for flag in ["wake", "sleep", "pod", "phoenix"]:
			unit.flags.erase(flag)
		unit.cell = cell
		unit.hp = clampi(int(round(unit.max_hp * hp_percent / 100.0)), 1, unit.max_hp)
		_emit("revived", {"unit": unit.id, "cell": cell, "hp": unit.hp})
		if tile_rules != null:
			tile_rules.on_revived(self, unit)
		if _spell_level(CardData.SpellGroup.HEALING) >= 3:
			add_mod(unit, "level:regen", {"regen": 4.0}, 1.0)
		return unit
	return null


## The free cell (or the one `unit` stands on) nearest to `center`.
func _free_cell(center: Vector2, unit: BattleUnit) -> Vector2i:
	var best := unit.cell
	var best_distance := INF
	for y in BOARD_HEIGHT:
		for x in BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if not layout.has_cell(cell):
				continue
			var there := unit_at(cell)
			var distance := center.distance_squared_to(Vector2(cell))
			if (there == null or there == unit) and distance < best_distance:
				best = cell
				best_distance = distance
	return best


## Moves the units one after the other to the free cells nearest the aim point.
func pull(targets: Array[BattleUnit]) -> void:
	if targets.is_empty():
		return
	var center := _aim
	if center == NO_AIM:
		center = Vector2.ZERO
		for unit in targets:
			center += Vector2(unit.cell) / targets.size()
	var rest := targets.duplicate()
	while not rest.is_empty():
		var next: BattleUnit = rest[0]
		for unit: BattleUnit in rest:
			if center.distance_squared_to(Vector2(unit.cell)) < center.distance_squared_to(Vector2(next.cell)):
				next = unit
		rest.erase(next)
		if next.is_boss or next.is_commander:
			continue
		var cell := _free_cell(center, next)
		if center.distance_squared_to(Vector2(cell)) < center.distance_squared_to(Vector2(next.cell)):
			place_unit(next, cell)


# ---------------------------------------------------------------- helpers

func living(team: Team) -> Array[BattleUnit]:
	var alive: Array[BattleUnit] = []
	for unit in units:
		if unit.team == team and unit.is_alive() and not unit.summoned:
			alive.append(unit)
	return alive


func _all_living() -> Array[BattleUnit]:
	var alive: Array[BattleUnit] = []
	for unit in units:
		if unit.is_alive():
			alive.append(unit)
	if commander.is_alive():
		alive.append(commander)
	return alive


func unit_at(cell: Vector2i) -> BattleUnit:
	for unit in units:
		if unit.is_alive() and unit.cell == cell:
			return unit
	return null


func find_unit(unit_id: String) -> BattleUnit:
	if unit_id == "player":
		return commander
	for unit in units:
		if unit.id == unit_id:
			return unit
	for unit in companions:
		if unit.id == unit_id:
			return unit
	return null


static func is_on_board(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < BOARD_WIDTH and cell.y >= 0 and cell.y < BOARD_HEIGHT


static func is_player_cell(cell: Vector2i) -> bool:
	return is_on_board(cell) and cell.y >= PLAYER_FIRST_ROW


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _distance_sq(a: Vector2i, b: Vector2i) -> int:
	return (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)


func _emit(type: String, data: Dictionary) -> void:
	data["type"] = type
	data["tick"] = tick
	_events.append(data)


func _take_events() -> Array[Dictionary]:
	var out := _events
	_events = []
	return out
