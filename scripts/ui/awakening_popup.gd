class_name AwakeningPopup
extends Control
## After a boss, on the map: "<ultimate> awakens" with what is new, its big picture and one button.
## Over everything else that waits there; it keeps the keys while it is open.

const ART := 216.0
const WIDTH := 600.0

var _time: float = 0.0
var _halo: Control


## Opens it when the ultimate of the run woke up since the last time (RunState.take_awakening). Null when not.
static func open_if_new(parent: Control) -> AwakeningPopup:
	var stage := RunState.take_awakening()
	if stage <= 0:
		return null
	var popup := AwakeningPopup.new()
	parent.add_child(popup)
	popup._build(RunState.ultimate(), stage)
	return popup


func _build(skill: CardData, stage: int) -> void:
	name = "Awakening"
	var color := UiKit.element_color(skill.element)
	var column := UiKit.popup_column(self, 10)
	column.custom_minimum_size.x = WIDTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(WIDTH, ART + 44)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(picture)
	var middle := Vector2(WIDTH / 2.0, ART / 2.0 + 22)
	_halo = Control.new()
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.draw.connect(_draw_halo.bind(middle, color))
	picture.add_child(_halo)
	var art := FormChoice.round_art(skill.art, middle, ART, Color.WHITE, color)
	art.name = "Art"
	picture.add_child(art)
	var heading := UiKit.title("%s awakens" % skill.display_name)
	heading.name = "Heading"
	heading.add_theme_font_size_override("font_size", 54)
	heading.add_theme_color_override("font_color", UltimateShow.bright(color))
	heading.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	heading.add_theme_constant_override("outline_size", 10)
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.name = "Stages"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for i in range(1, UltimateRules.STAGES + 1):
		row.add_child(gem(i <= stage, color, i == stage))
	var words := RulesText.create(skill.awakening_text(stage), skill.element, WIDTH - 40, 22, UiKit.INK, true)
	words.name = "Words"
	words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(words)
	var go := UiKit.primary_button("Continue", close, 220)
	go.name = "Continue"
	go.focus_mode = Control.FOCUS_NONE
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(go)
	Sfx.play("recipe_perfect", 0.7)


## One stage as a diamond: lit when awake, the newest larger.
static func gem(awake: bool, color: Color, newest: bool = false) -> Control:
	var stone := Control.new()
	stone.custom_minimum_size = Vector2(26, 26)
	stone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stone.draw.connect(func() -> void:
		var at := Vector2(13, 13)
		if awake:
			BossFx.glow(stone, at, 24.0 if newest else 16.0, Color(color, 0.8))
		for layer: Array in [[12.0 if newest else 9.0, UiKit.OUTLINE], [9.0 if newest else 6.5, color.lightened(0.35) if awake else Color("3a4a50")]]:
			var r: float = layer[0]
			stone.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), layer[1]))
	return stone


func close() -> void:
	if not is_queued_for_deletion():
		Sfx.play("card")
		visible = false
		queue_free()


func _process(delta: float) -> void:
	_time += delta
	_halo.queue_redraw()


## Rays that turn slowly behind the picture.
func _draw_halo(middle: Vector2, color: Color) -> void:
	BossFx.glow(_halo, middle, 230.0 + 8.0 * sin(_time * 2.4), Color(color, 0.85))
	for i in 16:
		var way := Vector2.from_angle(TAU * i / 16.0 + _time * 0.18)
		var side := way.orthogonal() * (13.0 if i % 2 == 0 else 7.0)
		var reach := ART / 2.0 + (40.0 if i % 2 == 0 else 24.0)
		_halo.draw_colored_polygon(PackedVector2Array([middle + way * (ART / 2.0 - 8.0) + side, middle + way * reach, middle + way * (ART / 2.0 - 8.0) - side]),
			Color(color.lightened(0.25), 0.75))


## Nothing below may hear the keys.
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not visible:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		close()
