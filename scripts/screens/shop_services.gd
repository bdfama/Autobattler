class_name ShopServices
extends RefCounted
## The one service of a shop: Remove, Upgrade, Heal or Retrain.
## Part of ShopScreen, which keeps the state.

var screen: ShopScreen
var _removed_here: bool = false
var _upgraded_here: bool = false


func _init(owner_screen: ShopScreen) -> void:
	screen = owner_screen


## The one service of this shop: Remove or Upgrade once (a click opens the deck at once), or
## Heal as often as you pay. A reroll leaves it.
func _fill_service(slot: Control) -> void:
	if screen._service == &"":
		slot.name = "NoService"
		return
	slot.name = "Service"
	if screen._service == &"heal":
		_fill_heal(slot)
		return
	if screen._service == &"retrain":
		_fill_retrain(slot)
		return
	var rules := RunState.rules
	var removing := screen._service == &"remove"
	var price := rules.remove_price if removing else RunState.cheapest_upgrade()
	var used := _removed_here if removing else _upgraded_here
	var nothing := RunState.deck.size() <= 1 if removing else RunState.upgradable_spells().is_empty()
	var tile := OfferTile.new().setup(load(OfferTile.DIR + ("remove.png" if removing else "upgrade.png")), false)
	tile.name = "Remove" if removing else "Upgrade"
	tile.tooltip_text = ("Remove a card, hero or skill from your deck" if removing \
		else "Upgrade a spell: all its copies gain a level. The price goes up with its level: %s" % ", ".join(rules.upgrade_spell_prices)) + " (once per shop)"
	if used:
		tile.tooltip_text += "\nAlready used in this shop."
	elif nothing:
		tile.tooltip_text += "\nNothing to %s." % ("remove" if removing else "upgrade")
	tile.disabled = used or nothing or RunState.gold < price
	if used or nothing:
		tile.dim()
	tile.pressed.connect(_remove if removing else _upgrade)
	slot.add_child(tile)
	slot.add_child(screen._price_plate(-1, "Used") if used else screen._price_plate(price))


## Once per shop: swaps a SKILL or PASSIVE of a hero (RetrainPicker).
func _fill_retrain(slot: Control) -> void:
	var tile := OfferTile.new().setup(load(OfferTile.DIR + "upgrade.png"), false)
	tile.name = "Retrain"
	var refusal := Retrain.refusal(RunState)
	tile.tooltip_text = "Retrain: swap a SKILL or PASSIVE of a hero for 1 of 3 others (once per shop)"
	if refusal != "":
		tile.tooltip_text += "\n" + refusal
		tile.disabled = true
		if RunState.retrained or Retrain.heroes(RunState).is_empty():
			tile.dim()
	tile.pressed.connect(_retrain)
	slot.add_child(tile)
	_add_service_word(tile, "Retrain")
	slot.add_child(screen._price_plate(-1, "Used") if RunState.retrained else screen._price_plate(RunState.rules.retrain_price))


func _retrain() -> void:
	if screen._refuse(RunState.rules.retrain_price):
		return
	var picker := RetrainPicker.new()
	picker.done.connect(func(message: String) -> void:
		screen._message = message
		Sfx.play("coin")
		screen._build())
	screen.add_child(picker)


## Heals you and all heroes for gold; off when nobody is hurt or gold is short.
func _fill_heal(slot: Control) -> void:
	var rules := RunState.rules
	var tile := OfferTile.new().setup(load("res://art/ui/icon_heal.png"), false)
	tile.name = "Heal"
	var hurt := RunState.needs_healing()
	tile.tooltip_text = "Heal: you and all your heroes get back %d%% of their HP" % rules.heal_percent
	if not hurt:
		tile.tooltip_text += "\nNobody is hurt."
		tile.dim()
	elif RunState.gold < rules.heal_price:
		tile.tooltip_text += "\nNot enough gold."
	tile.disabled = not hurt or RunState.gold < rules.heal_price
	tile.pressed.connect(_heal)
	slot.add_child(tile)
	_add_service_word(tile, "Heal %d%%" % rules.heal_percent)
	slot.add_child(screen._price_plate(rules.heal_price))


## The name of a service over the foot of its tile.
func _add_service_word(tile: Control, text: String) -> void:
	var word := UiKit.heading(text, 15, UiKit.INK)
	word.name = "Word"
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.position = Vector2(0, OfferTile.SIDE - 30)
	word.size = Vector2(OfferTile.SIDE, 22)
	word.add_theme_color_override("font_outline_color", Color.BLACK)
	word.add_theme_constant_override("outline_size", 4)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(word)


func _heal() -> void:
	if screen._refuse(RunState.rules.heal_price):
		return
	var before := RunState.hp
	if not RunState.buy_heal():
		return
	Sfx.play("coin")
	screen._message = "Healed: your HP %d > %d" % [before, RunState.hp] if RunState.hp != before else "Your heroes are healed."
	screen._build()


func _upgrade() -> void:
	if screen._refuse(RunState.cheapest_upgrade()):
		return
	var picker := DeckPicker.new()
	picker.price_of = func(card: CardInstance) -> int: return RunState.upgrade_price(card.data)
	picker.setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if screen._refuse(RunState.upgrade_price(card.data)):
			return
		if RunState.spend_gold(RunState.upgrade_price(card.data)):
			screen._message = RunState.upgrade_spell(card.data)
			Sfx.play("coin")
			_upgraded_here = true
		screen._build()
		LevelUpPicker.open_if_pending(screen, screen._build))
	screen.add_child(picker)


func _remove() -> void:
	if screen._refuse(RunState.rules.remove_price):
		return
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card, hero or skill?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.remove_price):
			RunState.remove_card(card)
			Sfx.play("coin")
			_removed_here = true
			screen._message = "%s removed." % card.data.display_name
		screen._build())
	screen.add_child(picker)
