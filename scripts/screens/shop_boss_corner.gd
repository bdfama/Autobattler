class_name ShopBossCorner
extends RefCounted
## The boss corner of the shop: who waits at the end of this world, Swap boss and Ban Breaker.
## Part of ShopScreen, which keeps the state.

## The boss corner: top right, between the header and the shelves.
const BOSS_AT := Vector2(704, 54)
const BOSS_SIZE := Vector2(560, 78)
var screen: ShopScreen


func _init(owner_screen: ShopScreen) -> void:
	screen = owner_screen


## Who waits at the end of this world and what it forbids, with what you can do about it.
func _build_boss() -> void:
	if not RunState.can_swap_boss():
		return
	var encounter := RunState.boss_encounter()
	var corner := OfferTile.plate(Color(ThreatPanel.BAN_FILL, 0.94), ThreatPanel.BAN_TRIM, 8)
	corner.name = "BossCorner"
	corner.position = BOSS_AT
	corner.size = BOSS_SIZE
	screen._root.add_child(corner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(row)
	row.add_child(_boss_picture(encounter))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var who := UiKit.heading(encounter.display_name, 18, UiKit.INK)
	who.name = "BossName"
	words.add_child(who)
	UiKit.fit_label(who, 250.0, 15)
	for i in RunState.bans.size():
		words.add_child(_ban_line(i))
	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 4)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(buttons)
	var price := RunState.boss_swap_price()
	var swap := _boss_button("Swap boss", "Free" if price == 0 else str(price), price > 0,
			RunState.gold >= price, _swap_boss)
	swap.name = "SwapBoss"
	swap.tooltip_text = "Another boss with other bans for this world."
	buttons.add_child(swap)
	var bought := RunState.has_ban_breaker
	var cost := RunState.rules.ban_breaker_price
	var breaker := _boss_button("Ban Breaker", "Ready" if bought else str(cost), not bought,
			not bought and RunState.gold >= cost, _buy_breaker)
	breaker.name = "BanBreaker"
	breaker.tooltip_text = "The bans do nothing in the first %d turns of this boss fight." % RunState.rules.ban_breaker_turns
	buttons.add_child(breaker)


func _boss_picture(encounter: EncounterData) -> TextureRect:
	var art: Texture2D = encounter.enemies[0].unit.art
	var rect := TextureRect.new()
	rect.name = "BossPicture"
	if art != null:
		var facing := art.resource_path.get_base_dir() + "/south-west.png"
		if ResourceLoader.exists(facing):
			art = load(facing)
		var crop := AtlasTexture.new()
		crop.atlas = art
		crop.region = art.get_image().get_used_rect()
		rect.texture = crop
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(62, 62)
	rect.tooltip_text = "%s waits at the end of this world." % encounter.display_name
	return rect


## The forbidden sign and the ban's title; the tooltip says the rest.
func _ban_line(index: int) -> HBoxContainer:
	var entry := RunState.bans[index]
	var data := ThreatPanel.ban_data(entry)
	var line := HBoxContainer.new()
	line.name = "Ban_%d" % index
	line.add_theme_constant_override("separation", 6)
	line.tooltip_text = data.describe(entry["element"])
	line.mouse_filter = Control.MOUSE_FILTER_STOP
	line.add_child(ThreatPanel.forbidden_sign(14))
	var title := UiKit.label(data.title(entry["element"]), 15, ThreatPanel.BAN_INK)
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(title)
	return line


## Words on the left, coin and price (or a word) on the right.
func _boss_button(text: String, value: String, coin: bool, can: bool, on_pressed: Callable) -> Button:
	var button := UiKit.button("", on_pressed, 190)
	button.custom_minimum_size = Vector2(190, 30)
	button.disabled = not can
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var word := UiKit.label(text, 15, UiKit.INK if can else UiKit.DISABLED_TEXT)
	word.add_theme_font_override("font", UiKit.medium_font())
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	if coin:
		row.add_child(UiKit.icon("coin", 16))
	var color := UiKit.COIN_COLOR if can else PlaceChoice.SHORT_COLOR
	if not coin:
		color = UiKit.BETTER
	var amount := UiKit.label(value, 15, color)
	amount.name = "Value"
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(amount)
	return button


func _swap_boss() -> void:
	if screen._refuse(RunState.boss_swap_price()) or not RunState.swap_boss():
		return
	screen._message = "%s waits for you now." % RunState.boss_encounter().display_name
	Sfx.play("coin")
	screen._build()


func _buy_breaker() -> void:
	if screen._refuse(RunState.rules.ban_breaker_price) or not RunState.buy_ban_breaker():
		return
	screen._message = "Ban Breaker ready for the boss."
	Sfx.play("coin")
	screen._build()
