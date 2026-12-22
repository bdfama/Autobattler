extends Control
## Well: pay gold to heal (you and your heroes) and/or buy a blessing, a temporary buff
## for the next few fights.

var _blessings: Array[RelicData] = []
var _bought: Dictionary = {}
var _healed: bool = false
var _message: String = ""
var _root: Control


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	var pool := CardDB.all_blessings()
	while _blessings.size() < 2 and not pool.is_empty():
		_blessings.append(pool.pop_at(RunState.rng.randi_range(0, pool.size() - 1)))
	_build()


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	var column := UiKit.screen_panel(_root, 14, true)
	column.add_child(UiKit.title("Well"))
	var info := UiKit.label("Wounded heroes: %d   ·   HP %d/%d" % [RunState.wounded_heroes(), RunState.hp, RunState.max_hp], 16, UiKit.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	if _message != "":
		var msg := UiKit.label(_message, 16, Color("7fd69c"))
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(msg)
	var rules := RunState.rules
	var heal := UiKit.primary_button("Drink: heal you and all heroes %d%% (%dg)" % [rules.well_heal_percent, rules.well_heal_price], _heal, 440)
	heal.disabled = _healed or RunState.gold < rules.well_heal_price
	column.add_child(heal)
	for blessing in _blessings:
		var text := "Sold" if _bought.has(blessing) else "%s: %s, %d fights (%dg)" % [blessing.display_name,
			blessing.build_description(), rules.well_blessing_fights, rules.well_blessing_price]
		var button := UiKit.relic_button(text, _bless.bind(blessing), 440)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = _bought.has(blessing) or RunState.gold < rules.well_blessing_price
		column.add_child(button)
	column.add_child(UiKit.button("Leave", func() -> void: EventBus.go_to("map"), 440))


func _heal() -> void:
	if RunState.well_heal():
		_healed = true
		_message = "The water mends your wounds."
		_build()


func _bless(blessing: RelicData) -> void:
	if RunState.well_bless(blessing):
		_bought[blessing] = true
		_message = "%s for the next %d fights." % [blessing.display_name, RunState.rules.well_blessing_fights]
		_build()
