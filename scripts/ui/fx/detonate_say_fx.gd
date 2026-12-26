class_name DetonateSayFx
extends "res://scripts/ui/fx/wisp_line.gd"
## Detonate line (DUMMY, the HaloWisp figure and a line in pixels): HaloWisp says what a Detonate did.
## In full the first FULLS times of a run, then only a shout for the first one of a fight or a new best.
## Real time, holds nothing, takes no clicks. PERFECT and the cheer go before him.

const FULLS := 3
const MOST_IN_A_ROW := 34
const LINE_AT := Vector2(640, 264)
const FULL_SECONDS := 5.3
const FULL_GONE := 4.1
const SHORT_SECONDS := 2.5
const SHORT_GONE := 1.5

static var _rng := RandomNumberGenerator.new()
static var _last_text := ""
static var _run_seed := 0
static var _fulls := 0
static var _fight := 0
static var _heard := 0 ## Detonates of this fight that did damage.
static var _best := 0
## A Detonate on its way: heard, but its moment to be said has not come yet.
static var _card := {}
static var _skill := {}

var full := false


func _init(p_line: String = "", p_full: bool = false) -> void:
	name = "DetonateSayFx"
	full = p_full
	lasts = FULL_SECONDS if full else SHORT_SECONDS
	gone = FULL_GONE if full else SHORT_GONE
	_setup(_rng.randi_range(0, LOOKS - 1), p_line, rows_of(p_line), LINE_AT)


static func rows_of(text: String) -> PackedStringArray:
	return balanced(text, MOST_IN_A_ROW)


## Where the line lies, in screen pixels.
static func line_rect(text: String) -> Rect2:
	return PixelLine.rect_of(rows_of(text), LINE_AT)


## Forgets the run: its full lines and the best of the fight.
static func reset() -> void:
	_run_seed = 0
	_fulls = 0
	_fight = 0
	_heard = 0
	_best = 0
	_card = {}
	_skill = {}


## The texts for these facts (DetonateFacts), unfilled.
static func texts(p_full: bool, mult: float, what: String) -> Array[String]:
	if not p_full:
		return DetonateLines.SHORT
	if mult <= 1.0:
		return DetonateLines.EMPTY
	return DetonateLines.FULL if what == "" else DetonateLines.FULL_COUNT


## A text with the facts in it: {"mult", "damage", "what", "over"}. `factor` is that of a Detonate.
static func filled(text: String, facts: Dictionary, factor: float) -> String:
	var said := text.format({"mult": "%.1f" % facts["mult"], "hit": "%.1f" % (facts["mult"] * factor),
		"damage": UiKit.number(facts["damage"]), "what": facts.get("what", "")})
	if facts["over"] and (DetonateLines.FULL.has(text) or DetonateLines.FULL_COUNT.has(text)):
		said += DetonateLines.OVER
	return said


## What he says about a Detonate that did damage, {"line", "full"}; {} = he keeps quiet. With "quiet"
## in the facts it only counts for the best of the fight.
static func choose(run_seed: int, fight: int, facts: Dictionary, factor: float) -> Dictionary:
	if facts["damage"] <= 0:
		return {}
	if run_seed != _run_seed:
		_run_seed = run_seed
		_fulls = 0
		_fight = 0
	if fight != _fight:
		_fight = fight
		_heard = 0
		_best = 0
	var news: bool = _heard == 0 or facts["damage"] > _best
	_heard += 1
	_best = maxi(_best, facts["damage"])
	var long := _fulls < FULLS
	if facts.get("quiet", false) or not (long or news):
		return {}
	if long:
		_fulls += 1
	var from := texts(long, facts["mult"], facts.get("what", "")).duplicate()
	from.erase(_last_text)
	_last_text = from[_rng.randi_range(0, from.size() - 1)]
	return {"line": filled(_last_text, facts, factor), "full": long}


## Every event of the battle screen passes here, before it is shown. The damage is read where the
## whole play is still in the list: at the card, or at the cast of a hero skill.
static func hear(screen: BattleScreen, events: Array[Dictionary], index: int) -> void:
	var event := events[index]
	var sim := screen.sim
	if sim == null or screen._brew_events or screen._ultimate.active():
		return
	var is_enemy := func(id: String) -> bool:
		var unit := sim.find_unit(id)
		return unit != null and unit.team == BattleSim.Team.ENEMY
	match event["type"]:
		"spell", "skill_queued":
			var end := DetonateFacts.end_of(events, index)
			if end < 0:
				return
			var facts := DetonateFacts.mult_of(events[end], sim.mult.value())
			facts["sim"] = sim.get_instance_id()
			if event["type"] == "skill_queued":
				facts["unit"] = event["unit"]
				_skill = facts
				return
			if _card.get("sim", 0) == facts["sim"] and is_same(_card["end"], events[end]):
				return # The card goes off again: the first time counted it all.
			facts["damage"] = DetonateFacts.damage(events, index, end, is_enemy)
			facts["what"] = DetonateFacts.what_of(CardDB.get_card(StringName(event.get("card_id", ""))))
			facts["quiet"] = DetonateFacts.others_speak(events)
			facts["end"] = events[end]
			# Without a `mult` event he speaks when the last hit is shown.
			var at := end
			while at > index and events[at]["type"] != "mult" and not events[at]["type"] in ["damage", "lose_hp"]:
				at -= 1
			facts["at"] = events[at]
			_card = facts
		"skill":
			if _skill.get("sim", 0) != sim.get_instance_id() or _skill["unit"] != event["unit"]:
				return
			var facts := _skill
			_skill = {}
			facts["damage"] = DetonateFacts.damage(events, index, DetonateFacts.skill_end(events, index), is_enemy)
			facts["quiet"] = DetonateFacts.others_speak(events)
			_say(screen, facts)
	if _card.get("sim", 0) == sim.get_instance_id() and _card.has("at") and is_same(_card["at"], event):
		_card.erase("at")
		_say(screen, _card)


static func _say(screen: BattleScreen, facts: Dictionary) -> void:
	if _others_on(screen):
		facts["quiet"] = true
	var said := choose(RunState.seed_value, facts["sim"], facts, screen.sim.mult.detonate_factor())
	if said.is_empty():
		return
	for old in screen.find_children("DetonateSayFx*", "", false, false):
		old.free()
	var fx := DetonateSayFx.new(said["line"], said["full"])
	fx.covered = func() -> bool:
		return screen._info != null or screen._popup_open() or screen._ultimate.active() or is_instance_valid(screen._recipe_fx)
	screen.add_child(fx)


static func _others_on(screen: Node) -> bool:
	return not (screen.find_children("PerfectFx*", "", false, false) + screen.find_children("CheerFx*", "", false, false)).is_empty()


func advance(delta: float) -> void:
	if get_parent() != null and _others_on(get_parent()):
		queue_free()
		return
	super(delta)
