extends Control
## Runs CombatSim once, then plays the event list back with simple animations.
## Speed: 1x / 2x / 4x, or Skip to jump to the result.

const BASE_DELAYS := {
	"turn_start": 0.5,
	"card_played": 0.7,
	"enemy_action": 0.7,
	"damage": 0.35,
	"lose_hp": 0.35,
	"block": 0.25,
	"heal": 0.25,
	"status": 0.25,
	"died": 0.4,
}

var _events: Array[Dictionary] = []
var _views: Dictionary = {} ## unit id -> UnitView
var _speed: float = 1.0
var _skipping: bool = false
var _log: RichTextLabel
var _card_slot: CenterContainer
var _turn_label: Label
var _energy_label: Label
var _end_panel: Control


func _ready() -> void:
	var encounter := RunState.current_encounter
	var sim := CombatSim.new(RunState.hero, RunState.hp, RunState.deck, encounter.enemies, RunState.next_combat_seed())
	_events = sim.run()
	_build_ui(sim)
	_play()


func _build_ui(sim: CombatSim) -> void:
	UiKit.run_header(self)

	var enemy_row := HBoxContainer.new()
	enemy_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	enemy_row.offset_top = 50
	enemy_row.offset_left = 420
	enemy_row.offset_right = -20
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 14)
	add_child(enemy_row)
	for enemy in sim.enemies:
		var view := UnitView.new().setup(enemy.id, enemy.display_name, enemy.enemy_data.element, enemy.enemy_data.art)
		enemy_row.add_child(view)
		_views[enemy.id] = view

	var hero_box := VBoxContainer.new()
	hero_box.position = Vector2(30, 60)
	add_child(hero_box)
	var hero_view := UnitView.new().setup("hero", RunState.hero.display_name, CardData.Element.NEUTRAL, RunState.hero.art)
	hero_box.add_child(hero_view)
	_views["hero"] = hero_view
	_energy_label = UiKit.label("", 18, UiKit.GOLD)
	hero_box.add_child(_energy_label)

	_card_slot = CenterContainer.new()
	_card_slot.position = Vector2(250, 60)
	_card_slot.custom_minimum_size = Vector2(200, 300)
	add_child(_card_slot)

	_turn_label = UiKit.label("", 22, UiKit.GOLD)
	_turn_label.position = Vector2(30, 450)
	add_child(_turn_label)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.position = Vector2(30, 490)
	_log.size = Vector2(820, 210)
	_log.add_theme_font_size_override("normal_font_size", 15)
	add_child(_log)

	var controls := HBoxContainer.new()
	controls.position = Vector2(880, 650)
	controls.add_theme_constant_override("separation", 8)
	add_child(controls)
	for speed in [1.0, 2.0, 4.0]:
		controls.add_child(UiKit.button("%dx" % int(speed), func() -> void: _speed = speed, 70))
	controls.add_child(UiKit.button("Skip", func() -> void: _skipping = true, 90))


func _play() -> void:
	for event in _events:
		if not is_inside_tree():
			return
		_apply(event)
		if not _skipping:
			var delay: float = BASE_DELAYS.get(event["type"], 0.1) / _speed
			await get_tree().create_timer(delay, false).timeout
	_show_end(_events.back())


func _apply(event: Dictionary) -> void:
	var units: Dictionary = event["units"]
	for id in units:
		if _views.has(id):
			_views[id].refresh(units[id])
	_energy_label.text = "Energy %d" % event.get("energy", 0)
	match event["type"]:
		"turn_start":
			_turn_label.text = "Turn %d" % event["turn"]
			_write("[color=#d9a531]— Turn %d —[/color]" % event["turn"])
		"card_played":
			_show_card(StringName(event["card_id"]), event["level"])
			_write("You play [b]%s[/b]" % event["name"])
		"enemy_action":
			_clear_card()
			_write("%s uses [b]%s[/b]" % [_name_of(event["actor"]), event["name"]])
		"damage":
			var view: UnitView = _views[event["target"]]
			if not _skipping:
				view.shake()
				if event["amount"] > 0:
					view.pop_number("-%d" % event["amount"], Color("ff6b6b"))
				if event["blocked"] > 0:
					view.pop_number("blocked %d" % event["blocked"], Color("8fc8ff"))
			_write("  %s takes %d damage%s" % [_name_of(event["target"]), event["amount"],
				" (%d blocked)" % event["blocked"] if event["blocked"] > 0 else ""])
		"lose_hp":
			if not _skipping:
				_views[event["target"]].pop_number("-%d" % event["amount"], Color("c77dff"))
			_write("  %s loses %d HP from %s" % [_name_of(event["target"]), event["amount"], event["cause"]])
		"heal":
			if not _skipping and event["amount"] > 0:
				_views[event["target"]].pop_number("+%d" % event["amount"], Color("7fd69c"))
		"block":
			if not _skipping:
				_views[event["target"]].pop_number("+%d block" % event["amount"], Color("8fc8ff"))
		"status":
			_write("  %s: %+d %s" % [_name_of(event["target"]), event["stacks"], event["status"]])
		"died":
			_write("[color=#ff6b6b]%s is defeated[/color]" % _name_of(event["target"]))


func _show_card(card_id: StringName, level: int) -> void:
	_clear_card()
	var data := CardDB.get_card(card_id)
	if data != null:
		_card_slot.add_child(CardView.new().setup(data, level, false))


func _clear_card() -> void:
	for child in _card_slot.get_children():
		child.queue_free()


func _name_of(id: String) -> String:
	if id == "hero":
		return RunState.hero.display_name
	var index := int(id.trim_prefix("enemy_"))
	return RunState.current_encounter.enemies[index].display_name


func _write(line: String) -> void:
	_log.append_text(line + "\n")


func _show_end(end_event: Dictionary) -> void:
	_clear_card()
	var winner: String = end_event["winner"]
	_end_panel = PanelContainer.new()
	_end_panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	_end_panel.position = Vector2(470, 260)
	add_child(_end_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_end_panel.add_child(column)
	var text := {"hero": "You win!", "enemies": "You were defeated", "draw": "Out of time: defeat"}
	column.add_child(UiKit.title(text[winner]))
	column.add_child(UiKit.button("Continue", func() -> void:
		EventBus.go_to(RunState.finish_combat(winner, end_event["hero_hp"])), 260))
