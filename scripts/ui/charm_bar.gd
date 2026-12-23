class_name CharmBar
extends Control
## The five charm seats ("Charm_0".."Charm_4"), left to right. Lit when the charm counts, dim
## otherwise. Outside a fight charms move by drag or by clicking two seats.

const SEAT := 36.0
const GAP := 3.0

var editable: bool = false
## Seat picked up by a click, -1 = none.
var picked: int = -1
var _mult: TeamMult ## The fight's Mult; null outside a fight.
var _follows_run: bool = true


func _init() -> void:
	name = "Charms"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(width(), SEAT)
	custom_minimum_size = size


static func width() -> float:
	return RunState.rules.charm_seats * (SEAT + GAP) - GAP


func setup(p_editable: bool) -> CharmBar:
	editable = p_editable
	RunState.changed.connect(refresh)
	refresh()
	return self


## The charms are fixed from here on; `mult` says which count.
func set_fight(mult: TeamMult) -> void:
	_mult = mult
	editable = false
	picked = -1
	_follows_run = false
	_build(_active_in_fight())


func update_fight() -> void:
	for i in RunState.charms.size():
		var seat := get_node_or_null("Charm_%d" % i) as Button
		if seat != null:
			_light(seat, _mult.active(i))


func refresh() -> void:
	if not _follows_run:
		return
	var active: Array = RunState.start_mult()["active"] if not RunState.charms.is_empty() else []
	_build(active)


## The charm in this seat raised the Mult.
func flash(index: int) -> void:
	var seat := get_node_or_null("Charm_%d" % index) as Control
	if seat == null:
		return
	seat.pivot_offset = seat.size / 2.0
	var tween := seat.create_tween()
	tween.tween_property(seat, "scale", Vector2(1.4, 1.4), 0.08)
	tween.parallel().tween_property(seat, "self_modulate", Color(2.0, 1.8, 1.2), 0.08)
	tween.tween_property(seat, "scale", Vector2.ONE, 0.3)
	tween.parallel().tween_property(seat, "self_modulate", Color.WHITE, 0.3)


static func tooltip_of(charm: CharmData) -> String:
	return "%s · %s\n%s" % [charm.display_name, CardData.rarity_name(charm.rarity), charm.build_description()]


func _active_in_fight() -> Array:
	var active: Array = []
	for i in RunState.charms.size():
		active.append(_mult.active(i))
	return active


func _build(active: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in RunState.rules.charm_seats:
		var charm: CharmData = RunState.charms[i] if i < RunState.charms.size() else null
		var seat := Button.new()
		seat.name = "Charm_%d" % i
		seat.position = Vector2(i * (SEAT + GAP), 0)
		seat.size = Vector2(SEAT, SEAT)
		seat.focus_mode = Control.FOCUS_NONE
		var rim := UiKit.TRIM_DARK
		var fill := Color(UiKit.INSET, 0.92)
		if charm != null:
			rim = UiKit.rarity_color(charm.rarity)
			fill = UiKit.PANEL
		if picked == i:
			rim = Color.WHITE
		var style := UiKit.panel_style(fill, rim, 2 if charm != null else 1)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			seat.add_theme_stylebox_override(state, style)
		seat.tooltip_text = tooltip_of(charm) if charm != null else "Empty charm seat"
		if charm != null:
			var icon := TextureRect.new()
			icon.name = "Art"
			icon.texture = charm.art
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.position = Vector2(2, 2)
			icon.size = Vector2(SEAT - 4, SEAT - 4)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seat.add_child(icon)
			_light(seat, i < active.size() and active[i])
		seat.pressed.connect(_click.bind(i))
		seat.set_drag_forwarding(_drag_from.bind(i), _can_drop_on, _drop_on.bind(i))
		add_child(seat)


func _light(seat: Button, on: bool) -> void:
	seat.set_meta(&"lit", on)
	var icon := seat.get_node_or_null("Art") as TextureRect
	if icon != null:
		icon.modulate = Color.WHITE if on else Color(0.42, 0.45, 0.48, 0.85)


func _click(index: int) -> void:
	if not editable:
		return
	if picked < 0:
		if index >= RunState.charms.size():
			return
		picked = index
		refresh()
		return
	var from := picked
	picked = -1
	RunState.move_charm(from, mini(index, RunState.charms.size() - 1))
	refresh()


func _drag_from(_at: Vector2, index: int) -> Variant:
	if not editable or index >= RunState.charms.size():
		return null
	var preview := TextureRect.new()
	preview.texture = RunState.charms[index].art
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(32, 32)
	set_drag_preview(preview)
	return {"charm_seat": index}


func _can_drop_on(_at: Vector2, data: Variant) -> bool:
	return editable and data is Dictionary and data.has("charm_seat")


func _drop_on(_at: Vector2, data: Variant, index: int) -> void:
	picked = -1
	RunState.move_charm(data["charm_seat"], mini(index, RunState.charms.size() - 1))
	refresh()
