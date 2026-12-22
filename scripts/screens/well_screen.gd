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
	if RunState.wounded_heroes() > 0:
		var info := UiKit.stat("hero", "%d wounded" % RunState.wounded_heroes(), 16, UiKit.WORSE, "Heroes that miss HP")
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(info)
	if _message != "":
		var msg := UiKit.label(_message, 16, Color("7fd69c"))
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(msg)
	var rules := RunState.rules
	var heal := UiKit.price_button("Heal all %d%%" % rules.well_heal_percent, rules.well_heal_price, _heal, 440, "",
		not _healed and RunState.gold >= rules.well_heal_price, true)
	heal.tooltip_text = "Heals you and all heroes %d%% of their HP." % rules.well_heal_percent
	column.add_child(heal)
	for blessing in _blessings:
		var sold := _bought.has(blessing)
		var button := UiKit.relic_card(blessing, _bless.bind(blessing), "Sold" if sold else "%d fights" % rules.well_blessing_fights,
			440, 0 if sold else rules.well_blessing_price)
		button.disabled = _bought.has(blessing) or RunState.gold < rules.well_blessing_price
		column.add_child(button)
	column.add_child(UiKit.button("Leave", func() -> void: EventBus.go_to("map"), 440))


func _heal() -> void:
	if RunState.well_heal():
		_healed = true
		_message = "Healed."
		_build()


func _bless(blessing: RelicData) -> void:
	if RunState.well_bless(blessing):
		_bought[blessing] = true
		_message = "+ %s" % blessing.display_name
		_build()
