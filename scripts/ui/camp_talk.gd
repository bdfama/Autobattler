class_name CampTalk
extends Control
## The hearts and "..." bubbles above the heroes at the campfire; opens the TalkBox.

var _row: Control ## The option tiles, hidden while talking.
var _buttons: Array[Button] = []
var _bubbles: Array[Control] = []


## Heroes with something to talk about come first at the fire.
static func ordered(heroes: Array[CardInstance]) -> Array[CardInstance]:
	if not RunState.rules.hearts_enabled:
		return heroes
	var result: Array[CardInstance] = []
	for talks: bool in [true, false]:
		for hero in heroes:
			if (BondData.of(hero.data.unit) != null) == talks:
				result.append(hero)
	return result


## `spots` is what PlaceChoice.add_heroes returned: hero -> its TextureRect.
func setup(spots: Dictionary, row: Control) -> CampTalk:
	name = "CampTalk"
	_row = row
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for hero: CardInstance in spots:
		if BondData.of(hero.data.unit) != null:
			_add_hero(hero, spots[hero])
	return self


## The drawn part of the sprite, on screen.
static func _body(sprite: TextureRect) -> Rect2:
	var image := sprite.texture.get_image()
	var used := image.get_used_rect() if image != null else Rect2i(Vector2i.ZERO, Vector2i(sprite.texture.get_size()))
	return Rect2(sprite.position + Vector2(used.position) * 2.0, Vector2(used.size) * 2.0)


func _add_hero(hero: CardInstance, sprite: TextureRect) -> void:
	var body := _body(sprite)
	var hearts := BondHearts.create(hero.bond, 2)
	hearts.name = "Hearts_%d" % hero.uid
	hearts.position = Vector2(body.get_center().x - hearts.size.x / 2.0, body.position.y - 26.0).round()
	add_child(hearts)
	if not RunState.can_talk(hero):
		return
	var button := Button.new()
	button.name = "Talk_%d" % hero.uid
	button.tooltip_text = "Talk to %s" % hero.data.display_name
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.position = Vector2(body.position.x, body.position.y - 64.0)
	button.size = Vector2(body.size.x, body.size.y + 64.0)
	button.pressed.connect(talk.bind(hero, sprite, hearts))
	add_child(button)
	_buttons.append(button)
	var bubble := _bubble()
	bubble.position = Vector2(body.get_center().x - bubble.size.x / 2.0, body.position.y - 56.0).round()
	add_child(bubble)
	_bubbles.append(bubble)
	var bob := bubble.create_tween().set_loops()
	bob.tween_interval(0.55)
	bob.tween_property(bubble, "position:y", bubble.position.y - 5.0, 0.0)
	bob.tween_interval(0.55)
	bob.tween_property(bubble, "position:y", bubble.position.y, 0.0)
	var light := func() -> void:
		var on := button.is_hovered() or button.has_focus()
		sprite.modulate = Color(1.35, 1.35, 1.35) if on else Color.WHITE
		bubble.modulate = Color(1.0, 0.85, 0.45) if on else Color.WHITE
	for change: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		change.connect(light)


func _bubble() -> Control:
	var bubble := Panel.new()
	bubble.name = "Bubble"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f3e6d0")
	style.set_border_width_all(2)
	style.border_color = BondHearts.OUTLINE
	bubble.add_theme_stylebox_override("panel", style)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.size = Vector2(34, 22)
	for i in 3: # Three square dots.
		var dot := ColorRect.new()
		dot.color = BondHearts.OUTLINE
		dot.position = Vector2(8 + i * 7, 10)
		dot.size = Vector2(4, 4)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.add_child(dot)
	return bubble


func talk(hero: CardInstance, sprite: TextureRect, hearts: BondHearts) -> void:
	if not RunState.can_talk(hero) or get_parent().has_node("TalkBox"):
		return
	_row.visible = false
	_show_prompts(false)
	sprite.modulate = Color.WHITE
	var box := TalkBox.new().setup(hero)
	box.answered.connect(func(result: Dictionary) -> void:
		hearts.halves = hero.bond
		if result["love"] and BondData.of(hero.data.unit).romance:
			BondHearts.float_up(self, Vector2(_body(sprite).get_center().x, _body(sprite).position.y)))
	box.closed.connect(func() -> void:
		_row.visible = true
		_show_prompts(true)
		(_row.get_child(0) as Control).grab_focus.call_deferred())
	get_parent().add_child(box)


## Bubbles and click areas; gone for good once a talk has counted.
func _show_prompts(on: bool) -> void:
	var allowed := on and RunState.deck.any(func(c: CardInstance) -> bool: return RunState.can_talk(c))
	for i in _buttons.size():
		_buttons[i].visible = allowed
		_bubbles[i].visible = allowed
