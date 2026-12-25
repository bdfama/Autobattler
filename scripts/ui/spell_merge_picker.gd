class_name SpellMergePicker
extends Control
## Merge two spells (RunState.merge_spells, only for a Player that can), like two heroes: click one,
## then another, or drag one onto the other. The MergePopup with the choices opens on top.
## Spells that can't be merged with the first are dim.

signal merged(kept: CardInstance, gone: CardInstance)

var first: CardInstance
var popup: MergePopup
var _grid: GridContainer
var _hint: Label
var _page: Control


static func open(host: Control, on_merged: Callable = Callable()) -> SpellMergePicker:
	var picker := SpellMergePicker.new()
	picker.name = "SpellMergePicker"
	if on_merged.is_valid():
		picker.merged.connect(on_merged)
	host.add_child(picker)
	return picker


## "Merged spells 1/2".
static func room_text() -> String:
	return "Merged spells %d/%d" % [RunState.merged_spells().size(), RunState.spell_merge_limit()]


## Whether there are two spells to merge at all, also when this fight's merge is used.
static func possible() -> bool:
	var cards := RunState.draw_pile()
	return cards.any(func(a: CardInstance) -> bool:
		return cards.any(func(b: CardInstance) -> bool: return RunState.are_mergeable_spells(a, b)))


static func _has_partner(card: CardInstance, cards: Array[CardInstance]) -> bool:
	return cards.any(func(b: CardInstance) -> bool: return RunState.can_merge_spells(card, b))


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var left := VBoxContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	left.add_theme_constant_override("separation", 10)
	add_child(left)
	_page = left
	left.add_child(UiKit.title("Merge two spells"))
	var room := UiKit.label(room_text(), 18, UiKit.GOLD if RunState.has_spell_merge_room() else UiKit.WORSE)
	room.name = "Room"
	room.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(room)
	_hint = UiKit.label("", 18, UiKit.MUTED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	var close := UiKit.button("Close", queue_free, 200)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(close)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func pick(card: CardInstance) -> void:
	Sfx.play("card")
	if first != null and RunState.can_merge_spells(first, card):
		request(first, card)
		return
	first = null if card == first else card
	_refresh()


## Opens the popup in which you choose what leads and the perk.
func request(keep: CardInstance, other: CardInstance) -> void:
	if not RunState.can_merge_spells(keep, other):
		return
	popup = MergePopup.new().setup(keep, other)
	popup.confirmed.connect(_merge)
	_page.visible = false # The animation plays there.
	popup.tree_exited.connect(func() -> void:
		popup = null
		if is_inside_tree() and not is_queued_for_deletion():
			first = null
			_page.visible = true
			_refresh())
	add_child(popup)


func _merge(keep: CardInstance, other: CardInstance, choice: Dictionary) -> void:
	RunState.merge_spells(keep, other, maxi(choice["pick"], 0), choice["detonate"])
	Sfx.play("merge")
	var host := get_parent() as Control
	merged.emit(keep, other)
	# Level-ups that still waited for one of the two.
	visible = false
	if LevelUpPicker.open_if_pending(host, func() -> void:
			merged.emit(keep, other)
			queue_free()) == null:
		queue_free()


func _refresh() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_hint.text = "Pick a spell, or drag one onto another. %s's own cards can't merge." % PlayerClassData.you_name() if first == null \
		else "Pick the spell to merge with %s." % first.base_name()
	var cards := RunState.draw_pile()
	if not RunState.has_spell_merge_room():
		_hint.text = RunState.NO_SPELL_ROOM
	for card in cards:
		if not _has_partner(card, cards):
			continue
		var view := SpellTile.new().setup_instance(card, true) as SpellTile
		view.name = "Spell_%d" % card.uid
		view.draggable = true
		view.pressed.connect(pick.bind(card))
		view.on_merge = request
		if card == first:
			view.modulate = Color(1.25, 1.2, 0.9)
		elif first != null and not RunState.can_merge_spells(first, card):
			view.modulate = Color(0.45, 0.45, 0.5)
		_grid.add_child(view)


## A card that takes another spell dropped on it.
class SpellTile extends CardView:
	var on_merge: Callable

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("card") is CardInstance and RunState.can_merge_spells(instance, data["card"])

	func _drop_data(_at: Vector2, data: Variant) -> void:
		on_merge.call(instance, data["card"])
