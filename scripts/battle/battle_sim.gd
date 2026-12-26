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
	BattleUnit.Status.BURN, BattleUnit.Status.POISON, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]
## The opening: Rush classes and relics work now, Stall ones after it.
const OPENING_TURNS := 2
const COOLDOWN_EPSILON := 0.001

## Damage types of the damage monitor, in the order it draws them.
const DAMAGE_TYPES: Array[StringName] = [&"physical", &"magic", &"fire", &"water", &"earth", &"dark", &"light", &"lightning", &"other"]
const ELEMENT_TYPES := {
	CardData.Element.WATER: &"water",
	CardData.Element.EARTH: &"earth",
	CardData.Element.FIRE: &"fire",
	CardData.Element.DARK: &"dark",
	CardData.Element.LIGHT: &"light",
	CardData.Element.LIGHTNING: &"lightning",
}
## HP loss that ignores block, by its cause; everything else is "other".
const CAUSE_TYPES := {"Burn": &"fire", "Thorns": &"physical", "Thorn Armor": &"physical", "Ember": &"fire",
	"Reflect": &"physical"}
## HP loss that the Mult never raises: executes and damage by the target's max HP.
const NO_MULT_CAUSES: Array[String] = ["Frost", "Execute", "Ember", "Giant Slayer"]
## Events that skip_to_end() passes on; the rest is only there to be watched.
const SKIP_KEEPS: Array[String] = ["turn_start", "turn_end", "skill_gone", "died", "add_curse", "draw_request", "return_card", "energy_request", "energy_regen", "revived", "mult", "world_end", "zone_end", "gold", "ban", "trick", "battle_end", "round_start", "halowisp"]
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
## Multiplies the damage of your side.
var mult: TeamMult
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
## Fusion skills of merged heroes and perks with a fight rule; null when there are none.
var fusion_rules: FusionRules = null
var perk_rules: PerkRules = null
## The rule of the boss (EncounterData.rule); null without one.
var boss_rules: BossRules
var boss_skills: BossSkills ## Null without a boss with extra skills.
## The first enemy of the encounter: the boss, or the leader of an Epic.
var leader: BattleUnit
var blows := BlowLimit.new() ## A boss or Elite never dies in one blow.
var ban_rules: BanRules = null ## What the boss forbids (use_bans); null without.
var trick_rules: TrickRules = null ## The trick of an Epic; null without.
## The gold of the run that a thief or a toll can take (use_purse).
var purse: int = 0
var totem_rules: TotemRules = null ## Null without a totem that has a rule.
var bench_rules: BenchRules = null ## Passives of the bench (set_bench).
var money_rules: MoneyRules = null ## Money PASSIVEs of the bench (set_bench).
## Heroes walking to cast: unit -> {"aim", "factor" (Mult), "saved" (mana), "until", "next"}.
var _casting: Dictionary = {} ## Unit -> skill that waits: queued for the turn, or walking there.
var _queue_ready: int = 0 ## First tick the next queued skill may cast.
var linger_rules := LingerRules.new()
var wisp_cards := WispCards.new() ## The HaloWisp Legendaries.
var legends := LegendCards.new() ## The other Legendary cards.
var _mult_override: float = -1.0 ## The Mult of a delayed cast, -1 = the current one.
## Strength of the repeat that is resolving (Void Twin).
var _repeat_factor: float = 1.0
var tick: int = 0
## The turn, from 1.
var turn: int = 1
## The round of the fight, from 1 (use_next_round), and when it began.
var round: int = 1
var round_start_turn: int = 1
var round_start_tick: int = 0
var round_rules: RoundRules = null ## Null in a fight of one round.
var next_passives: Dictionary = {} ## use_passives() of the second round.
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
## A dry run (TurnForecast): no crits, and no attack of an enemy misses.
var forecasting: bool = false

var _events: Array[Dictionary] = []
var recorder := Callable() ## Gets every batch of events once (FightLog).
## The player's gear holder; null = no You rules (no own attacks).
var _you: CardInstance = null
var _you_fights: bool = false
## Your own skills, and how many turns each has charged (full = ready; an ultimate has a meter instead).
var player_skills: Array[CardInstance] = []
var _player_charge: Array[int] = []
var skill_rules := PlayerSkillRules.new()
var marks: MarkRules = null ## use_marks(); null without them.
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
var surges := ElementSurges.new(self)
var _hero_count: int = 0
var world: int = 1 ## World of the fight, at least 1.
## A relic already saved a hero this fight.
var _cheated_death: bool = false
## WISPHALO decided the fight against You.
var lost_to_world_end: bool = false
## While it strikes (`ending`) the result waits, and at its last step nobody comes back.
var wisphalo := WisphaloRules.new()
var _run_max_hp: int = 1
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
## Extra points of damage of the reaction that is resolving ("reaction_hit" stat and marks).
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
	world = maxi(act, 1)
	relic_rules = RelicRules.create(relics, relic_stacks, rng, relic_pool, world)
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
	_floor_number = floor_number
	FightSetup._setup_you(self, floor_number, act)
	var hero_cells: Dictionary = {}
	for entry in heroes:
		if layout.has_cell(entry["cell"]):
			hero_cells[entry["cell"]] = true
	for entry in heroes:
		var card: CardInstance = entry.get("build", entry["card"])
		var unit := _make_unit(card.data.unit, card.level, Team.PLAYER, FightSetup._start_cell(self, entry["cell"], hero_cells, PLAYER_FIRST_ROW, BOARD_HEIGHT - 1))
		unit.card = entry["card"]
		unit.kit = card.uses_kit()
		FightSetup._equip(self, unit, card)
		if unit.is_totem():
			unit.max_hp = int(round(unit.max_hp * totem_growth()))
			unit.attack = 0
			unit.max_mana = 0
		else:
			if _zone_of(unit.cell) == card.data.unit.preferred_zone:
				unit.attack = int(round(unit.attack * (1.0 + rules.zone_bonus)))
			FightSetup._apply_hero_relics(self, unit)
		HeroRules.finish_stats(unit)
		# Damage taken in earlier fights stays until a shop heals it.
		unit.hp = maxi(int(round(unit.max_hp * (1.0 - card.wound))), 1)
		units.append(unit)
	_encounter_kind = encounter.kind
	var taken: Dictionary = {}
	for slot in encounter.enemies:
		if slot != null and slot.unit != null and layout.has_cell(slot.cell):
			taken[slot.cell] = true
	for slot in encounter.enemies:
		if slot != null and slot.unit != null:
			var cell := FightSetup._start_cell(self, slot.cell, taken, 0, FightSetup.last_row(slot.unit))
			# Beside a boss with a rule the others grow with the worlds too.
			var level := slot.level if encounter.rule == null else mini(slot.level, act)
			units.append(FightSetup._make_enemy(self, slot, level, cell))
			if leader == null:
				leader = units.back()
	FightSetup._add_reinforcements(self, encounter, act, taken)
	UnitPassives.number_slots(units.filter(func(u: BattleUnit) -> bool: return u.team == Team.ENEMY), encounter)
	for unit in units + ([commander] as Array[BattleUnit]):
		set_bar(unit)
	if encounter.kind == EncounterData.Kind.BOSS:
		FightSetup._mark_bosses(self, encounter, units)
	EnemyPlans.head_start(units)
	for i in units.size():
		units[i].id = "%s_%d" % ["hero" if units[i].team == Team.PLAYER else "enemy", i]
	boss_rules = BossRules.create(self, encounter, act)
	boss_skills = BossSkills.create(self, encounter, act)
	trick_rules = TrickRules.create(self, encounter, act)
	blows.setup(self, encounter)
	FightBooking._register_sources(self)
	if relic_rules != null:
		relic_rules.setup(self)
	fusion_rules = FusionRules.create(self)
	hero_rules = HeroRules.create(self) # First: Heart of the Team shares PASSIVEs.
	perk_rules = PerkRules.create(self)
	totem_rules = TotemRules.create(self)


## Factor on the HP and damage of totems in this world.
func totem_growth() -> float:
	return pow(rules.totem_hp_per_act, maxi(world - 1, 0))


## A second round: its enemies come when the first ones are all dead (RoundRules). Call once, before start().
## `next_marks` is use_marks' count for that round, -1 = the same.
func use_next_round(encounter: EncounterData, next_marks: int = -1) -> void:
	if encounter != null and round_rules == null and tick == 0:
		round_rules = RoundRules.create(self, encounter, next_marks)


func rounds() -> int:
	return 1 if round_rules == null else 2


## Gives enemies passives: index in EncounterData.enemies -> Array of PassiveData ids. Call before
## start(); the second round (`for_round` 2) has its own dictionary.
func use_passives(given: Dictionary, for_round: int = 1) -> void:
	if for_round <= 1:
		UnitPassives.give(units, given)
	else:
		next_passives = given


## The encounter of the round still to come, or null.
func next_encounter() -> EncounterData:
	return round_rules.next_encounter() if round_rules != null else null


## `p_turn` counted from the start of the round.
func round_turn(p_turn: int) -> int:
	return p_turn - round_start_turn + 1


## The recipes of this Player; call before start().
func use_recipes(list: Array[RecipeData]) -> void:
	recipes.setup(list)


## The recipe gold of this Player (PlayerClassData); call before start().
func use_gold(recipe_gold: int, recipe_gold_per_right: int) -> void:
	gold_rules.use_gold(recipe_gold, recipe_gold_per_right)


## The bans of this boss, {"id": StringName, "element": int} each; call before start(), boss fights only.
## They do nothing in turns 1..off_turns.
func use_bans(bans: Array[Dictionary], off_turns: int = 0) -> void:
	if round_rules != null and round_rules.hold_bans(bans, off_turns):
		return
	ban_rules = BanRules.create(self, bans, off_turns)


## Enemies that go for You, `count` a turn (MarkRules), at `share` of rules.mark_damage; call before start().
func use_marks(count: int, share: float = 1.0) -> void:
	marks = MarkRules.new(self, count, share) if count > 0 else null


## The gold of the run; call before start(). gold_lost() says what is gone of it at the end.
func use_purse(gold: int) -> void:
	purse = maxi(gold, 0)
	if money_rules != null and planning and tick == 0:
		money_rules.refresh(self)


## Tolls, gold stolen for good and what a living thief still carries.
func gold_lost() -> int:
	return (ban_rules.tolled if ban_rules != null else 0) + (trick_rules.gold_gone() if trick_rules != null else 0) \
			+ (round_rules.gold_gone if round_rules != null else 0)


## You spend gold of the run during the fight; false when the purse holds less. Not part of gold_lost().
func spend_purse(amount: int) -> bool:
	if amount > purse:
		return false
	purse -= amount
	return true


# One question for the screen and the bots: "" = fine, else in a few words what a ban or trick has against it.
# Energy, charge and stuns are not asked here.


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
		FightSetup._equip(self, unit, card)
		unit.hero_skills.assign(unit.hero_skills.filter(func(s: Dictionary) -> bool: return not s.has("fusion")))
		FightSetup._apply_hero_relics(self, unit)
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
		FightBooking._register_unit(self, unit)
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


## The heroes on the bench give the team their passives (BenchRules). Only before the first End
## turn: swapping field and bench is over then. Calling it again replaces the earlier bench.
func set_bench(heroes: Array[CardInstance]) -> void:
	if finished or not planning or tick > 0:
		return
	if bench_rules == null:
		bench_rules = BenchRules.new()
	bench_rules.apply(self, heroes)
	if money_rules == null:
		money_rules = MoneyRules.new()
	money_rules.set_bench(self, heroes)


func turn_ticks() -> int:
	return maxi(roundi(rules.turn_seconds * TICKS_PER_SECOND), 1)


## Ticks left of the running turn; a whole turn while planning.
func turn_ticks_left() -> int:
	return turn_ticks() - tick % turn_ticks()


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
				FightBooking._start_relic(self, relic, effect)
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
	for unit in units:
		if is_hunter(unit) and unit.data.hunt == UnitData.Hunt.BACKLINE:
			unit.flags["opening_jump"] = true
			unit.flags["jump_at"] = tick
			unit.flags["prey"] = ""
	if ban_rules != null:
		ban_rules.on_start(self)
	if trick_rules != null:
		trick_rules.on_start(self)
	if round_rules != null:
		round_rules.apply_mark_share(self)
	if marks != null:
		marks.draw()
	_sync_spots()
	return _take_events()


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


## Ticks of a duration in turns.
func ticks(turns: float) -> int:
	return roundi(turns * turn_ticks())


## Ends the planning: the next turn_ticks() steps run the fight. False while it already runs.
func end_turn() -> bool:
	if round_rules != null:
		round_rules.settle(self)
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
		MoveRules._aim_hunters(self)
	if tick == round_start_tick + 1:
		MoveRules._opening_jumps(self)
	# What runs out with the turn still counts for its payments (_end_of_turn).
	if tick % turn_ticks() != 0:
		_tick_mods()
	if relic_rules != null:
		relic_rules.on_tick(self)
	if fusion_rules != null:
		fusion_rules.on_tick(self)
	if perk_rules != null:
		perk_rules.on_tick(self)
	if boss_rules != null:
		boss_rules.on_tick(self)
	if boss_skills != null:
		boss_skills.on_tick(self)
	if totem_rules != null:
		totem_rules.on_tick(self)
	_release_queued()
	linger_rules.on_tick(self)
	SkillHand._tick_bars(self)
	skill_rules.on_tick(self)
	for unit in units:
		if unit.is_alive() and not finished:
			_act(unit)
	if _you_fights and commander.is_alive() and not finished:
		MoveRules._act_you(self)
	surges.check()
	_check_end()
	_sync_spots()
	if not finished and tick % turn_ticks() == 0:
		_next_turn()
	return _take_events()


## The turn is over: WISPHALO, then skills charge and the player plays again.
func _next_turn() -> void:
	BuildRelics.turn_ends(self)
	_end_of_turn()
	BuildRelics.flush(self) # Of Burn deaths, while the enemies are still Slowed.
	_check_end()
	if finished:
		return
	wisphalo.strike(self)
	if finished:
		return
	if trick_rules != null and not legends.stolen.running:
		trick_rules.on_turn_end(self)
		if finished:
			return
	skill_rules.on_turn_end(self)
	ultimates.on_turn_end()
	_emit("turn_end", {"turn": turn})
	planning = true
	ShieldRules.expire(self)
	counts.cards_this_turn = 0
	SkillHand._charge_turn(self)
	StatusRules._count_down_statuses(self)
	turn += 1
	if ban_rules != null:
		ban_rules.on_turn(self)
	if marks != null:
		marks.draw()
	if fusion_rules != null:
		fusion_rules.moves.renew_elders(self)
	EnemyPlans.draw_targets(self)
	_emit("turn_start", {"turn": turn})
	if boss_rules != null:
		boss_rules.on_turn(self)
	counts.on_turn_start()
	BuildRelics.on_turn_start(self)
	if trick_rules != null:
		trick_rules.on_turn(self)
	legends.on_turn(self)
	if round_rules != null:
		round_rules.settle(self)
	if not finished:
		wisp_cards.on_turn_start(self)


## What happens once per turn, while the turn that ends is still running.
func _end_of_turn() -> void:
	for unit in units + ([commander] as Array[BattleUnit]):
		unit.flags.erase("overheal_block") # Overheal gives 1 Block once per turn.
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
	if bench_rules != null and not finished:
		bench_rules.on_turn_end(self)
	if not finished:
		_relic_hook(func(effect: RelicEffect) -> bool: return effect.on_turn(self, turn))
		if rules.energy_regen_turns > 0 and turn % rules.energy_regen_turns == 0:
			_emit("energy_regen", {"amount": 1})
	_tick_mods()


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
	if finished or wisp_cards.drunk_turns > 0 or recipes.holds_fight() or _you_fights or not player_skills.is_empty() or _has_fighters() \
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


## The enemy the player clicked for what is being played, or null.
func chosen_foe() -> BattleUnit:
	return _chosen if _chosen != null and _chosen.is_alive() and _chosen.team == Team.ENEMY else null


func take_events() -> Array[Dictionary]:
	if round_rules != null:
		round_rules.settle(self)
	return _take_events()


## WISPHALO (WisphaloRules): the turn at whose end it first strikes.
func world_end_start() -> int:
	return wisphalo.start(self)


func world_end_percent(p_turn: int) -> int:
	return wisphalo.percent(self, p_turn)


func world_end_spares(p_turn: int) -> bool:
	return wisphalo.spares(self, p_turn)


## Turns that still run in full before WISPHALO strikes; 0 = it strikes when this turn ends.
func turns_until_world_end() -> int:
	return maxi(world_end_start() - turn, 0)


## The areas spells left on the board: {"id", "card_id", "name", "kind", "cells", "turns",
## "turns_left", "element", "aim", "radius", "shape"}.
func lingering() -> Array[Dictionary]:
	return linger_rules.list(self)


## An affliction picked up mid-fight takes effect right away.
func apply_affliction(affliction: RelicData) -> void:
	for effect in affliction.effects:
		if effect != null:
			FightBooking._start_relic(self, affliction, effect)


## `settled` = false in the middle of an effect: a next round waits until it is done.
func _check_end(settled: bool = true) -> void:
	if finished or wisphalo.ending > 0:
		return
	if not commander.is_alive():
		_finish("enemies")
	elif not _enemies_left():
		if round_rules == null or not round_rules.pending():
			_finish("player")
		elif settled:
			round_rules.settle(self)


func _finish(p_winner: String) -> void:
	ultimates.end(self) # Before battle_end: HP can come back.
	linger_rules.clear(self)
	finished = true
	winner = p_winner
	recipes.drop_plan()
	if perk_rules != null:
		perk_rules.on_finish(self)
	if trick_rules != null:
		trick_rules.on_finish(self, winner)
	if money_rules != null and winner == "player":
		money_rules.on_won(self) # After the thief gave the gold back.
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
			effect.apply(self, source, world - 1, focus)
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


# ---------------------------------------------------------------- API for effects

static func element_factor(p_rules: GameRules, attack_element: int, target_element: int) -> float:
	return ElementWheel.factor(p_rules, attack_element, target_element)


func is_reacting() -> bool:
	return _reacting


func is_magic() -> bool:
	return _magic


## Damage, healing, block and status amounts while a reaction resolves.
func _scaled(amount: int) -> int:
	if _repeat_factor != 1.0 and amount > 0:
		amount = maxi(int(round(amount * _repeat_factor)), 1)
	if not _reacting or amount <= 0:
		return amount
	return maxi(int(round(amount * (1.0 if _full_reaction else rules.reaction_power))), 1)


## Tells the screen that a relic changed a unit's HP outside heal() and lose_hp().
func report_hp(unit: BattleUnit, cause: String, change: int) -> void:
	if change >= 0:
		_emit("heal", {"target": unit.id, "amount": change, "hp": unit.hp})
	else:
		_emit("lose_hp", {"target": unit.id, "amount": -change, "cause": cause, "hp": unit.hp})


func report_relic(relic: RelicData) -> void:
	_row(FightBooking._relic_source(self, relic))["uses"] += 1
	_emit("relic", {"id": String(relic.id), "name": relic.display_name})


func can_act(unit: BattleUnit) -> bool:
	return unit.is_alive() and unit.stun_ticks == 0 and not unit.flags.has("wake") \
		and not legends.stolen.misses_turn(unit)


static func cells_apart(a: Vector2i, b: Vector2i) -> int:
	return _distance(a, b)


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
		"strip_block": effect.strip_block,
		"crit": 20 if level >= 4 else 0}


func is_opening() -> bool:
	return relic_rules.is_opening(self) if relic_rules != null else tick < ticks(OPENING_TURNS)


# ---------------------------------------------------------------- damage and target picking
# The rules live in their own files; these keep the calls on the sim.

# HitRules (hit_rules.gd)

func deal_damage(source: BattleUnit, target: BattleUnit, amount: float, basic_attack: bool = false,
		options: Dictionary = {}) -> void:
	HitRules.deal_damage(self, source, target, amount, basic_attack, options)

static func defense_factor(target: BattleUnit) -> float:
	return HitRules.defense_factor(target)

func block_pierce(source: BattleUnit, element: int, pierce: int) -> int:
	return HitRules.block_pierce(self, source, element, pierce)

func _enemy_factor(source: BattleUnit, basic_attack: bool) -> float:
	return HitRules.enemy_factor(self, source, basic_attack)

func _target_side(damage: float, source: BattleUnit, target: BattleUnit, element: int, options: Dictionary,
		wheel: float) -> float:
	return HitRules.target_side(self, damage, source, target, element, options, wheel)

func _mult_factor(source: BattleUnit, target: BattleUnit) -> float:
	return HitRules.mult_factor(self, source, target)

func _scaled_hit(amount: float) -> float:
	return HitRules.scaled_hit(self, amount)

func lose_hp(target: BattleUnit, amount: int, cause: String, source: BattleUnit = null, multiplied: bool = true) -> void:
	HitRules.lose_hp(self, target, amount, cause, source, multiplied)

func relic_damage(source: BattleUnit, target: BattleUnit, amount: int, element: int) -> void:
	HitRules.relic_damage(self, source, target, amount, element)

func isolated_hit(source: BattleUnit, target: BattleUnit, amount: float, element: int, magic: bool,
		from: Dictionary, reacted: bool, marks: bool) -> bool:
	return HitRules.isolated_hit(self, source, target, amount, element, magic, from, reacted, marks)

func _attack(unit: BattleUnit, foe: BattleUnit) -> void:
	HitRules.attack(self, unit, foe)

# BlockRules (block_rules.gd)

func begin_skill() -> Array:
	return BlockRules.begin_skill(self)

func end_skill(previous: Array) -> void:
	BlockRules.end_skill(self, previous)

func would_block(target: BattleUnit) -> bool:
	return BlockRules.would_block(self, target)

func is_stopped(target: BattleUnit) -> bool:
	return BlockRules.is_stopped(self, target)

func stop_skill(target: BattleUnit) -> void:
	BlockRules.stop_skill(self, target)

func use_block(target: BattleUnit) -> bool:
	return BlockRules.use_block(self, target)

static func stopped_part(total: int, pierce: int) -> int:
	return BlockRules.stopped_part(total, pierce)

func take_block(target: BattleUnit, total: int, pierce: int = 0) -> int:
	return BlockRules.take_block(self, target, total, pierce)

func _debuff_stopped(target: BattleUnit) -> bool:
	return BlockRules.debuff_stopped(self, target)

# ReactionRules (reaction_rules.gd)

func mixes_elements(source: BattleUnit) -> bool:
	return ReactionRules.mixes_elements(source)

func _mark_or_react(source: BattleUnit, target: BattleUnit, element: int) -> void:
	ReactionRules.mark_or_react(self, source, target, element)

func mark_enemy(source: BattleUnit, target: BattleUnit, element: int) -> void:
	ReactionRules.mark_enemy(self, source, target, element)

func set_mark(target: BattleUnit, element: int) -> void:
	ReactionRules.set_mark(self, target, element)

# TargetRules (target_rules.gd)

func effect_targets(source: BattleUnit, effect: Effect, focus: BattleUnit = null) -> Array[BattleUnit]:
	return TargetRules.effect_targets(self, source, effect, focus)

func _hits_all(source: BattleUnit, effect: Effect) -> bool:
	return TargetRules.hits_all(self, source, effect)

func get_targets(source: BattleUnit, target: Effect.Target, focus: BattleUnit = null, count: int = 1,
		chosen: BattleUnit = null) -> Array[BattleUnit]:
	return TargetRules.get_targets(self, source, target, focus, count, chosen)

func _pick(candidates: Array[BattleUnit], kind: Effect.Target, count: int, chosen: BattleUnit = null) -> Array[BattleUnit]:
	return TargetRules.pick(candidates, kind, count, chosen)

func _closest_to_aim(candidates: Array[BattleUnit]) -> BattleUnit:
	return TargetRules.closest_to_aim(self, candidates)

func _closest_to(candidates: Array[BattleUnit], spot: Vector2) -> BattleUnit:
	return TargetRules.closest_to(candidates, spot)

func _closest_to_source(source: BattleUnit, candidates: Array[BattleUnit]) -> BattleUnit:
	return TargetRules.closest_to_source(source, candidates)

func reach_targets(unit: BattleUnit, reach: HeroClassData.Reach, cast_range: float = INF) -> Array[BattleUnit]:
	return TargetRules.reach_targets(self, unit, reach, cast_range)

func _ranked(candidates: Array[BattleUnit], kind: Effect.Target) -> BattleUnit:
	return TargetRules.ranked(candidates, kind)

func _in_area(candidates: Array[BattleUnit], center: Vector2, radius: float, shape: CardData.AimShape,
		origin: Vector2 = Vector2.ZERO, forward: Vector2 = Vector2.UP, half_length: float = INF) -> Array[BattleUnit]:
	return TargetRules.in_area(candidates, center, radius, shape, origin, forward, half_length)

func _find_target(unit: BattleUnit) -> BattleUnit:
	return TargetRules.find_target(self, unit)

func _lowest_hp_foe(unit: BattleUnit) -> BattleUnit:
	return TargetRules.lowest_hp_foe(self, unit)

# AimRules (aim_rules.gd)

func aim_targets(card: CardInstance, aim: Vector2, chosen: BattleUnit = null) -> Array[BattleUnit]:
	return AimRules.aim_targets(self, card, aim, chosen)

func card_picks(card: CardInstance) -> Array[BattleUnit]:
	return AimRules.card_picks(self, card)

func skill_picks(unit: BattleUnit) -> Array[BattleUnit]:
	return AimRules.skill_picks(self, unit)

func best_aim(card: CardInstance) -> Vector2:
	return AimRules.best_aim(self, card)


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
	if recorder.is_valid() and not out.is_empty(): recorder.call(out)
	return out


# ---------------------------------------------------------------- moved out (forwarders)

# card_refusals.gd
func card_refusal(card: CardInstance) -> String:
	return CardRefusals.card_refusal(self, card)
func skill_refusal(unit: BattleUnit) -> String:
	return CardRefusals.skill_refusal(self, unit)
func own_skill_refusal(index: int) -> String:
	return CardRefusals.own_skill_refusal(self, index)
func slot_refusal(card: CardInstance) -> String:
	return CardRefusals.slot_refusal(self, card)
func extra_cost(card: CardInstance) -> int:
	return CardRefusals.extra_cost(self, card)
func is_own_skill(card: CardInstance) -> bool:
	return CardRefusals.is_own_skill(self, card)
func own_skill_choices(index: int) -> Array[CardInstance]:
	return CardRefusals.own_skill_choices(self, index)
func is_own_skill_locked(index: int) -> bool:
	return CardRefusals.is_own_skill_locked(self, index)
func _is_jailed(unit: BattleUnit) -> bool:
	return CardRefusals._is_jailed(self, unit)

# spell_play.gd
func play_spell(card: CardInstance, focus: BattleUnit = null, aim: Vector2 = NO_AIM) -> bool:
	return SpellPlay.play_spell(self, card, focus, aim)
func resolve_again(card: CardInstance, focus: BattleUnit, element: int) -> void:
	SpellPlay.resolve_again(self, card, focus, element)
func _team_hit() -> int:
	return SpellPlay._team_hit(self)
func spell_killed() -> bool:
	return SpellPlay.spell_killed(self)
func spell_radius(card: CardInstance) -> float:
	return SpellPlay.spell_radius(self, card)
func _spell_factor(data: CardData, element: int) -> float:
	return SpellPlay._spell_factor(self, data, element)
func trigger_curse(card: CardInstance) -> void:
	SpellPlay.trigger_curse(self, card)

# card_order.gd
func _combo_element(data: CardData) -> int:
	return CardOrder._combo_element(self, data)
func mult_gain(card: CardInstance, aim: Vector2 = NO_AIM) -> float:
	return CardOrder.mult_gain(self, card, aim)
func outlook(card: CardInstance, aim: Vector2 = NO_AIM) -> Dictionary:
	return CardOrder.outlook(self, card, aim)
func outlook_skill(unit: BattleUnit, aim: Vector2 = NO_AIM) -> Dictionary:
	return CardOrder.outlook_skill(self, unit, aim)
func _outlook(element: int, cost: int, type: int, pairs := true) -> Dictionary:
	return CardOrder._outlook(self, element, cost, type, pairs)
func _pair_of(link: Dictionary) -> SkillComboData:
	return CardOrder._pair_of(self, link)
func _pair_level() -> int:
	return CardOrder._pair_level(self)
func _count_card(element: int, cost: int, type: int, pairs := true) -> void:
	CardOrder._count_card(self, element, cost, type, pairs)
func _cast_pair(pair: SkillComboData, kind: StringName, level: int = 0) -> void:
	CardOrder._cast_pair(self, pair, kind, level)
func mult_gain_skill(unit: BattleUnit, aim: Vector2 = NO_AIM) -> float:
	return CardOrder.mult_gain_skill(self, unit, aim)

# own_skills.gd
func use_player_skills(cards: Array[CardData], p_ultimate_charge: float = 0.0) -> void:
	OwnSkills.use_player_skills(self, cards, p_ultimate_charge)
func player_skill_cards() -> Array[Dictionary]:
	return OwnSkills.player_skill_cards(self)
func play_player_skill(index: int, aim: Vector2 = NO_AIM, focus: BattleUnit = null, choice: int = -1) -> bool:
	return OwnSkills.play_player_skill(self, index, aim, focus, choice)

# skill_hand.gd
func set_bar(unit: BattleUnit) -> void:
	SkillHand.set_bar(self, unit)
func charge_turns(unit: BattleUnit) -> int:
	return SkillHand.charge_turns(self, unit)
func gain_mana(unit: BattleUnit, amount: int) -> void:
	SkillHand.gain_mana(self, unit, amount)
func _fill(unit: BattleUnit, amount: int) -> void:
	SkillHand._fill(self, unit, amount)
func add_mana(unit: BattleUnit, amount: int) -> void:
	SkillHand.add_mana(self, unit, amount)
func ready_skills() -> Array[Dictionary]:
	return SkillHand.ready_skills(self)
func skill_cards() -> Array[Dictionary]:
	return SkillHand.skill_cards(self)
func play_skill(unit: BattleUnit, aim: Vector2 = NO_AIM, focus: BattleUnit = null) -> bool:
	return SkillHand.play_skill(self, unit, aim, focus)
func is_queued(unit: BattleUnit) -> bool:
	return SkillHand.is_queued(self, unit)
func queued_aim(unit: BattleUnit) -> Vector2:
	return SkillHand.queued_aim(self, unit)
func _release_queued() -> void:
	SkillHand._release_queued(self)
func next_cast(unit: BattleUnit) -> Dictionary:
	return SkillHand.next_cast(self, unit)
func is_holding(unit: BattleUnit) -> bool:
	return SkillHand.is_holding(self, unit)
func _hero_entry(unit: BattleUnit, index: int) -> Dictionary:
	return SkillHand._hero_entry(self, unit, index)
func _playable(unit: BattleUnit) -> bool:
	return SkillHand._playable(self, unit)
func _remove_card(unit: BattleUnit, played: bool) -> void:
	SkillHand._remove_card(self, unit, played)
func _start_bar(unit: BattleUnit, saved: int) -> void:
	SkillHand._start_bar(self, unit, saved)
func is_walking_to_cast(unit: BattleUnit) -> bool:
	return SkillHand.is_walking_to_cast(self, unit)

# cast_aim.gd
func _cast_range(unit: BattleUnit) -> float:
	return CastAim._cast_range(self, unit)
func _in_reach(from: Vector2i, point: Vector2, reach: float) -> bool:
	return CastAim._in_reach(self, from, point, reach)
func cast_plan(unit: BattleUnit, aim: Vector2) -> Dictionary:
	return CastAim.cast_plan(self, unit, aim)
func skill_aim(unit: BattleUnit) -> Dictionary:
	return CastAim.skill_aim(self, unit)
func skill_aim_targets(unit: BattleUnit, aim: Vector2) -> Array[BattleUnit]:
	return CastAim.skill_aim_targets(self, unit, aim)
func best_skill_aim(unit: BattleUnit) -> Vector2:
	return CastAim.best_skill_aim(self, unit)

# skill_casting.gd
func cast_all(unit: BattleUnit, echo: Dictionary = {}, aim: Vector2 = NO_AIM) -> void:
	SkillCasting.cast_all(self, unit, echo, aim)
func _cast_focus(unit: BattleUnit) -> BattleUnit:
	return SkillCasting._cast_focus(self, unit)
func cast_hero_skill(unit: BattleUnit, entry: Dictionary, strength: float = 1.0, aim: Vector2 = NO_AIM) -> void:
	SkillCasting.cast_hero_skill(self, unit, entry, strength, aim)
func _timing_factor(hero_class: HeroClassData) -> float:
	return SkillCasting._timing_factor(self, hero_class)
func _merged_power(unit: BattleUnit, of_part: bool) -> float:
	return SkillCasting._merged_power(self, unit, of_part)
func _deal_skill_damage(source: BattleUnit, target: BattleUnit, amount: float, magic: bool) -> void:
	SkillCasting._deal_skill_damage(self, source, target, amount, magic)
func add_buff(target: BattleUnit, stat: HeroSkill.Buff, amount: int) -> void:
	SkillCasting.add_buff(self, target, stat, amount)
func _effect_shape(effects: Array) -> Dictionary:
	return SkillCasting._effect_shape(self, effects)

# status_rules.gd
func stun(target: BattleUnit, ticks: int) -> void:
	StatusRules.stun(self, target, ticks)
func _end_stun(unit: BattleUnit) -> void:
	StatusRules._end_stun(self, unit)
func gain_block(target: BattleUnit) -> void:
	StatusRules.gain_block(self, target)
func heal(target: BattleUnit, amount: int, source: BattleUnit = null) -> int:
	return StatusRules.heal(self, target, amount, source)
func wants_heal(unit: BattleUnit) -> bool:
	return StatusRules.wants_heal(self, unit)
func add_status(target: BattleUnit, status: BattleUnit.Status, stacks: int) -> void:
	StatusRules.add_status(self, target, status, stacks)
func spell_heal(target: BattleUnit, amount: int) -> void:
	StatusRules.spell_heal(self, target, amount)
func mod_key(effect: Effect) -> String:
	return StatusRules.mod_key(self, effect)
func add_mod(target: BattleUnit, key: String, stats: Dictionary, turns: float, when: int = StatModEffect.When.ALWAYS) -> void:
	StatusRules.add_mod(self, target, key, stats, turns, when)
func note_status(target: BattleUnit, status: int, stacks: int) -> void:
	StatusRules.note_status(self, target, status, stacks)
func _tick_mods() -> void:
	StatusRules._tick_mods(self)
func _refresh_mods(unit: BattleUnit) -> void:
	StatusRules._refresh_mods(self, unit)
func _immune(target: BattleUnit, status: BattleUnit.Status) -> bool:
	return StatusRules._immune(self, target, status)
func drain_mana(unit: BattleUnit, amount: int) -> void:
	StatusRules.drain_mana(self, unit, amount)
func cleanse(unit: BattleUnit, count: int = 0, only: Array[int] = []) -> void:
	StatusRules.cleanse(self, unit, count, only)
func corrupt(target: BattleUnit, weak_turns: int) -> void:
	StatusRules.corrupt(self, target, weak_turns)
func _mod_leech(source: BattleUnit, target: BattleUnit, removed: int, shielded: int = 0) -> void:
	StatusRules._mod_leech(self, source, target, removed, shielded)
func _tick_regen(unit: BattleUnit) -> void:
	StatusRules._tick_regen(self, unit)
func is_silenced(unit: BattleUnit) -> bool:
	return StatusRules.is_silenced(self, unit)
func _turn_statuses(unit: BattleUnit) -> void:
	StatusRules._turn_statuses(self, unit)

# move_rules.gd
func is_hunter(unit: BattleUnit) -> bool:
	return MoveRules.is_hunter(self, unit)
func hunt_target(unit: BattleUnit) -> BattleUnit:
	return MoveRules.hunt_target(self, unit)
func _drawn_to(unit: BattleUnit) -> BattleUnit:
	return MoveRules._drawn_to(self, unit)
func will_jump(unit: BattleUnit) -> bool:
	return MoveRules.will_jump(self, unit)
func _hunter_aim(unit: BattleUnit) -> BattleUnit:
	return MoveRules._hunter_aim(self, unit)
func _hunt(unit: BattleUnit) -> bool:
	return MoveRules._hunt(self, unit)
func place_behind(unit: BattleUnit, prey: BattleUnit) -> bool:
	return MoveRules.place_behind(self, unit, prey)
func _act(unit: BattleUnit) -> void:
	MoveRules._act(self, unit)
func place_unit(unit: BattleUnit, cell: Vector2i) -> void:
	MoveRules.place_unit(self, unit, cell)
func spot_of(unit: BattleUnit) -> int:
	return MoveRules.spot_of(self, unit)
func _sync_spots() -> void:
	MoveRules._sync_spots(self)
func _tick_spot(unit: BattleUnit) -> void:
	MoveRules._tick_spot(self, unit)
func _attack_interval(unit: BattleUnit, extra: float = 0.0) -> float:
	return MoveRules._attack_interval(self, unit, extra)
func pull(targets: Array[BattleUnit]) -> void:
	MoveRules.pull(self, targets)

# fight_booking.gd
func team_stats(team: Team = Team.PLAYER) -> Array[Dictionary]:
	return FightBooking.team_stats(self, team)
func source_stats() -> Array[Dictionary]:
	return FightBooking.source_stats(self)
func use_relic(relic: RelicData) -> Dictionary:
	return FightBooking.use_relic(self, relic)
func restore_source(previous: Dictionary) -> void:
	FightBooking.restore_source(self, previous)
func current_source() -> Dictionary:
	return FightBooking.current_source(self)
func _unit_source(unit: BattleUnit, kind: StringName, id: StringName, source_name: String) -> Dictionary:
	return FightBooking._unit_source(self, unit, kind, id, source_name)
func _cast_source(unit: BattleUnit, kind: StringName, id: StringName, source_name: String) -> Dictionary:
	return FightBooking._cast_source(self, unit, kind, id, source_name)
func _gear_source(unit: BattleUnit, skill: Dictionary, otherwise: Dictionary) -> Dictionary:
	return FightBooking._gear_source(self, unit, skill, otherwise)
func _mod_source(unit: BattleUnit, stat: String) -> Dictionary:
	return FightBooking._mod_source(self, unit, stat)
static func _skill_id(data: UnitData, index: int) -> StringName:
	return FightBooking._skill_id(data, index)
func _row(from: Dictionary) -> Dictionary:
	return FightBooking._row(self, from)
func _booked(unit: BattleUnit) -> Dictionary:
	return FightBooking._booked(self, unit)
func _status_source(unit: BattleUnit, status: BattleUnit.Status) -> BattleUnit:
	return FightBooking._status_source(self, unit, status)
static func damage_type(element: int, magic: bool) -> StringName:
	return FightBooking.damage_type(element, magic)
func _record_damage(source: BattleUnit, target: BattleUnit, removed: int, type: StringName, wheel: float = 1.0, base: int = -1) -> void:
	FightBooking._record_damage(self, source, target, removed, type, wheel, base)

# death_rules.gd
func _drop_hp(target: BattleUnit, loss: int) -> void:
	DeathRules._drop_hp(self, target, loss)
func _hp_floor(target: BattleUnit) -> int:
	return DeathRules._hp_floor(self, target)
func _cheat_death(target: BattleUnit) -> void:
	DeathRules._cheat_death(self, target)
func _check_half_hp(target: BattleUnit) -> void:
	DeathRules._check_half_hp(self, target)
func _on_died(unit: BattleUnit, killer: BattleUnit = null) -> void:
	DeathRules._on_died(self, unit, killer)
func revive(team: int, hp_percent: int, hp: int = 0) -> BattleUnit:
	return DeathRules.revive(self, team, hp_percent, hp)
func _free_cell(center: Vector2, unit: BattleUnit) -> Vector2i:
	return DeathRules._free_cell(self, center, unit)

# fight_setup.gd
static func _combo_fx(combo: SkillComboData) -> String:
	return FightSetup._combo_fx(combo)
func _combo_for(a: int, b: int) -> SkillComboData:
	return FightSetup._combo_for(self, a, b)
static func enemy_hp_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return FightSetup.enemy_hp_curve(p_rules, floor_number, act)
static func enemy_attack_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return FightSetup.enemy_attack_curve(p_rules, floor_number, act)
static func enemy_skill_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return FightSetup.enemy_skill_curve(p_rules, floor_number, act)
func _make_unit(data: UnitData, level: int, team: Team, cell: Vector2i) -> BattleUnit:
	return FightSetup._make_unit(self, data, level, team, cell)
