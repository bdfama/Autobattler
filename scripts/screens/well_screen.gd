extends Control
## Well: pay gold to heal (you and your heroes) and/or buy a blessing, a temporary buff
## for the next few fights.

## The row with the portraits of your heroes, below the well.
const PORTRAIT := 84.0
const PORTRAIT_GAP := 12
const PORTRAITS_Y := 626.0
const MAX_PORTRAITS := 7

var _blessings: Array[RelicData] = []
var _bought: Dictionary = {}
var _healed: bool = false
var _message: String = ""
var _root: Control


func _ready() -> void:
	var pool := CardDB.all_blessings()
	while _blessings.size() < 2 and not pool.is_empty():
		_blessings.append(pool.pop_at(RunState.rng.randi_range(0, pool.size() - 1)))
	_build()


func _build() -> void:
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	PlaceChoice.add_place(_root, "well")
	_add_portraits()
	PlaceChoice.add_flicker(_root, Vector2(640, 540), Color(0.3, 0.9, 0.85, 0.18))
	UiKit.run_header(_root)
	if _message != "":
		var msg := UiKit.label(_message, 17, Color("9be8b4"))
		msg.name = "Message"
		msg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		msg.offset_top = 64
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_root.add_child(msg)
	var rules := RunState.rules
	var row := PlaceChoice.tile_row(_root)
	var wounded := RunState.wounded_heroes()
	var drink := PlaceChoice.new().setup("water", "Drink", true, 72)
	drink.name = "Drink"
	drink.add_line("+%d%%" % rules.well_heal_percent, "heart")
	if wounded > 0:
		drink.add_line("%d wounded hero%s" % [wounded, "" if wounded == 1 else "es"])
	if _healed:
		drink.add_line("Done", "", UiKit.MUTED)
	else:
		drink.add_price(rules.well_heal_price)
	drink.tooltip_text = "Heal you and all your heroes %d%%." % rules.well_heal_percent
	drink.disabled = _healed or RunState.gold < rules.well_heal_price
	drink.pressed.connect(_heal)
	row.add_child(drink)
	for i in _blessings.size():
		var blessing := _blessings[i]
		var tile := PlaceChoice.new().setup("bless", blessing.display_name, false, 72)
		tile.name = "Blessing_%d" % i
		tile.add_rules(blessing.build_description())
		tile.add_line("%d fights" % rules.well_blessing_fights, "", UiKit.MUTED)
		if _bought.has(blessing):
			tile.add_line("Sold", "", UiKit.MUTED)
		else:
			tile.add_price(rules.well_blessing_price)
		tile.tooltip_text = blessing.build_description()
		tile.disabled = _bought.has(blessing) or RunState.gold < rules.well_blessing_price
		tile.pressed.connect(_bless.bind(blessing))
		row.add_child(tile)
	var leave := UiKit.button("Leave", func() -> void: EventBus.go_to("map"), 200)
	leave.name = "Leave"
	leave.position = Vector2(1056, 652)
	_root.add_child(leave)


## Your heroes with their portrait first; those without one show the usual disc.
func _add_portraits() -> void:
	var heroes := RunState.heroes()
	var with_portrait := func(hero: CardInstance) -> bool: return UnitSprite.portrait_of(hero.data.unit.art) != null
	var ordered: Array = heroes.filter(with_portrait)
	ordered.append_array(heroes.filter(func(hero: CardInstance) -> bool: return not with_portrait.call(hero)))
	var row := HBoxContainer.new()
	row.name = "Portraits"
	row.position = Vector2(0, PORTRAITS_Y)
	row.size = Vector2(1280, PORTRAIT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", PORTRAIT_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	for hero: CardInstance in ordered.slice(0, MAX_PORTRAITS):
		var picture := PieceIcon.make_hero_picture(hero.data, PORTRAIT, PORTRAIT,
			hero.origin == CardInstance.Origin.HYBRID, hero.level)
		picture.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
		row.add_child(picture)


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
