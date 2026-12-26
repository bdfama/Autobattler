class_name AdventureScenePlayer
extends Control
## The stage of an adventure chapter: the text box at the bottom (speaker, portrait, one line) and
## the room above it for choices and cards. A click beside those emits `clicked`.

signal clicked

const BOX := Rect2(40, 510, 1200, 190)
const ROOM := Rect2(0, 110, 1280, 390)
const PORTRAIT := Vector2(150, 150)
const ART := "res://art/units/%s/%s.png"
const ART_NAMES: Array[String] = ["portrait", "face", "south"]
const SLANT := 0.2 ## Narration leans, as there is no italic of the pixel font.

var _picture := TextureRect.new()
var _speaker: Label
var _text: Label
var _room := CenterContainer.new()
var _box := PanelContainer.new()
var _upright: Font
var _leaning := FontVariation.new()


func _init() -> void:
	name = "ScenePlayer"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_room.position = ROOM.position
	_room.size = ROOM.size
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_room)

	_box.name = "Box"
	_box.position = BOX.position
	_box.size = BOX.size
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", UiKit.big_panel_style(Color(0.02, 0.05, 0.06, 0.94)))
	add_child(_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(row)
	_picture.name = "Portrait"
	_picture.custom_minimum_size = PORTRAIT
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	_speaker = UiKit.heading("", 26)
	_speaker.name = "Speaker"
	column.add_child(_speaker)
	_text = UiKit.label("", 24)
	_text.name = "Line"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_text)
	_upright = _text.get_theme_font("font")
	_leaning.base_font = UiKit.medium_font()
	_leaning.variation_transform = Transform2D(Vector2(1, SLANT), Vector2(0, 1), Vector2.ZERO)


## The first picture there is of `unit_id`, or null.
static func portrait_of(unit_id: String) -> Texture2D:
	if unit_id == "":
		return null
	for art: String in ART_NAMES:
		var path := ART % [unit_id, art]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## A line in the box; speaker "" = narration. An empty `text` hides the box.
func say(speaker: String, text: String, portrait: String = "") -> void:
	_box.visible = text != ""
	_speaker.text = speaker
	_speaker.visible = speaker != ""
	_text.text = text
	_text.add_theme_font_override("font", _leaning if speaker == "" else _upright)
	_text.add_theme_color_override("font_color", UiKit.MUTED if speaker == "" else UiKit.INK)
	_picture.texture = portrait_of(portrait)
	_picture.visible = _picture.texture != null


## A new empty column in the room above the box, for buttons and cards.
func room() -> VBoxContainer:
	clear_room()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_room.add_child(column)
	return column


func clear_room() -> void:
	for old: Node in _room.get_children():
		_room.remove_child(old)
		old.queue_free()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()
