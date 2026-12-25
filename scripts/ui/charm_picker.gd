class_name CharmPicker
extends Control
## Full-screen overlay: take 1 of the offered charms ("Choice_<i>": a click shows it up close,
## with "Take") or skip. With all seats full it then asks which seat to replace ("Replace_<i>").
## "View deck" opens the team screen on top. Skipping
## with full seats pays gold. Emits `finished` with a message ("" when
## skipped) and frees itself. `closable` adds "Close": back without choosing, the offer stays.

signal finished(message: String)

const CHOICE_WIDTH := 230.0
const SEAT_WIDTH := 190.0

var _title: String
var _charms: Array[CharmData] = []
## func(index: int, replace_index: int) -> bool
var _take: Callable
var _body: VBoxContainer
var _done: bool = false
var closable: bool = false
## Set: "Skip" calls this instead of RunState.skip_charm_offer (nothing is paid).
var skip_action: Callable


func setup(title: String, charms: Array[CharmData], take: Callable) -> CharmPicker:
	_title = title
	_charms = charms.duplicate()
	_take = take
	name = "CharmPicker"
	return self


## The offer of the run (start, elites and bosses).
static func open_offer(host: Control, p_closable: bool = false) -> CharmPicker:
	if RunState.charm_offer.is_empty():
		return null
	var picker := CharmPicker.new().setup("Choose a charm", RunState.charm_offer, RunState.take_charm_offer)
	picker.closable = p_closable
	picker.finished.connect(func(_message: String) -> void:
		var gold := host.find_child("Gold", true, false) # The header, after a paid skip.
		if gold != null:
			(gold.get_node("Value") as Label).text = str(RunState.gold))
	host.add_child(picker)
	return picker


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_body = UiKit.centered_column(self, 20)
	_show_choices()


func _clear() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _heading(text: String) -> Label:
	var label := UiKit.title(text)
	_body.add_child(label)
	return label


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_body.add_child(row)
	return row


func _show_choices() -> void:
	_clear()
	_heading(_title)
	var row := _row()
	for i in _charms.size():
		row.add_child(_charm_slot(_charms[i], "Choice_%d" % i, CHOICE_WIDTH, func() -> void:
			OfferPopup.open_reward(self, OfferPopup.charm_info(_charms[i]), _pick.bind(i))))
	if not RunState.charms.is_empty():
		var yours := _row()
		yours.add_child(UiKit.heading("Yours", 20))
		var bar := CharmBar.new().setup(false)
		yours.add_child(bar)
	var paid := 0 if skip_action.is_valid() else RunState.charm_skip_gold()
	var skip := UiKit.button("Skip", _skip, 140) if paid == 0 \
		else UiKit.icon_button("Skip", "coin", "+%d" % paid, UiKit.COIN_COLOR, _skip, 140)
	skip.name = "Skip"
	skip.tooltip_text = "Take no charm" if paid == 0 else "Take no charm. Your seats are full, so you get %d gold." % paid
	var foot := _row()
	foot.add_child(TeamScreen.deck_button(self))
	foot.add_child(skip)
	if closable:
		skip.visible = paid > 0 # Without gold to get, skipping is closing.
		var shut := UiKit.button("Close", queue_free, 140)
		shut.name = "CloseChoice"
		foot.add_child(shut)


func _show_seats(index: int) -> void:
	_clear()
	var chosen := _charms[index]
	_heading("Replace which charm?")
	_row().add_child(_charm_slot(chosen, "Chosen", CHOICE_WIDTH, Callable()))
	_row().add_child(UiKit.heading("Yours", 20))
	var row := _row()
	for seat in RunState.charms.size():
		row.add_child(_charm_slot(RunState.charms[seat], "Replace_%d" % seat, SEAT_WIDTH, _replace.bind(index, seat)))
	var back := UiKit.button("Back", _show_choices, 140)
	back.name = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(back)


## The shop's tile with the name and what the charm does under it.
func _charm_slot(charm: CharmData, node_name: String, width: float, on_pressed: Callable) -> Control:
	var tile := OfferTile.for_icon(charm.art, CharmBar.tooltip_of(charm), charm.rarity)
	var plate := CharmBar.time_plate(charm, 15)
	tile.add_child(plate)
	CharmBar.in_corner(plate, Vector2(OfferTile.SIDE, OfferTile.SIDE) - Vector2(8, 8))
	if on_pressed.is_valid():
		tile.pressed.connect(on_pressed)
	return OfferTile.slot(tile, node_name, charm.display_name, "", charm.build_description(), width)


func _pick(index: int) -> void:
	if _done:
		return
	if RunState.charms.size() >= RunState.rules.charm_seats:
		_show_seats(index)
		return
	_replace(index, -1)


func _replace(index: int, seat: int) -> void:
	if _done or not _take.call(index, seat):
		return
	Sfx.play("relic")
	_finish("%s gained." % _charms[index].display_name)


func _skip() -> void:
	if _done:
		return
	if skip_action.is_valid():
		skip_action.call()
		_finish("")
		return
	var paid := RunState.skip_charm_offer()
	if paid > 0:
		Sfx.play("coin")
	_finish("+%d gold" % paid if paid > 0 else "")


func _finish(message: String) -> void:
	if _done:
		return
	_done = true
	finished.emit(message)
	queue_free()
