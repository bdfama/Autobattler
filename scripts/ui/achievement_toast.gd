class_name AchievementToast
extends CanvasLayer
## Top centre, for a few seconds: an achievement that was just earned
## (SaveManager.achievement_earned), with HaloWisp casting beside it (not in a fight: WispStage). The
## mouse goes through it. Several wait their turn.

const GROUP := &"achievement_toast"
const LAYER := 95
const SECONDS := 4.0
const FADE := 0.4
const TOP := 56.0
const WIDTH := 360.0
const ZOOM := 2
const GAP := 6.0

var _waiting: Array[AchievementData] = []
var _left: float = 0.0
var _root: Control
var _panel: PanelContainer
var _title: Label
var _text: Label
var _figure: HaloWispFigure


func _init() -> void:
	name = "AchievementToast"
	add_to_group(GROUP)
	layer = LAYER
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.INSET, 0.98), UiKit.GOLD, 3))
	_panel.custom_minimum_size.x = WIDTH
	_root.add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	_panel.add_child(column)
	for label: Label in [UiKit.label("Achievement", 17, UiKit.MUTED), UiKit.heading("", 28, UiKit.GOLD),
			UiKit.label("", 17, UiKit.INK)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
	_title = column.get_child(1)
	_title.name = "Title"
	_text = column.get_child(2)
	_text.name = "Text"
	_figure = HaloWispFigure.new(ZOOM)
	_figure.name = "HaloWisp"
	_figure.facing = "south-east"
	_root.add_child(_figure)


func _ready() -> void:
	SaveManager.achievement_earned.connect(_on_earned)


func showing() -> bool:
	return _root.visible


## Passes `delta` seconds of the toast's clock.
func advance(delta: float) -> void:
	if not _root.visible:
		return
	_left -= delta
	_show_figure()
	_root.modulate.a = clampf(minf(_left, SECONDS - _left) / FADE, 0.0, 1.0)
	if _left > 0.0:
		return
	_root.visible = false
	_next()


func _process(delta: float) -> void:
	advance(delta)


func _on_earned(id: StringName) -> void:
	for data: AchievementData in CardDB.all_achievements():
		if data.id == id:
			_waiting.append(data)
	if not _root.visible:
		_next()


func _next() -> void:
	if _waiting.is_empty():
		return
	var data: AchievementData = _waiting.pop_front()
	_title.text = data.title
	_text.text = data.text
	_panel.size = Vector2.ZERO
	var box := _panel.get_combined_minimum_size()
	var own := HaloWispFigure.size_at(ZOOM)
	_panel.position = Vector2(roundf((1280.0 - box.x) / 2.0), TOP)
	_figure.position = Vector2(_panel.position.x - GAP - own.x, roundf(TOP + (box.y - own.y) / 2.0))
	_show_figure()
	_figure.cast()
	_left = SECONDS
	_root.modulate.a = 0.0
	_root.visible = true
	Sfx.play("relic")


## Over a battle screen the panel comes alone.
func _show_figure() -> void:
	_figure.visible = get_tree().get_nodes_in_group(WispStage.GROUP).is_empty()
