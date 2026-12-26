class_name BattleSlot
extends RefCounted
## The recipe slot during a fight: putting cards in, taking them out and dragging to it.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


func _add_slot() -> void:
	if not RunState.rules.recipes_enabled:
		return
	screen.sim.use_recipes(RunState.recipes())
	for recipe in RunState.recipes(): # What a boss can tear out of your book.
		if RecipeKit.book().known(recipe.id):
			screen.sim.recipes.known.append(recipe.id)
	screen.sim.recipes.load_slot(RunRecipes.entries(RunState)) # What earlier fights left in it.
	if RunState.player_class != null:
		screen.sim.use_gold(RunState.player_class.recipe_gold, RunState.player_class.recipe_gold_per_right)
	screen._slot = RecipeSlot.new().setup(screen.sim.recipes, RecipeKit.book())
	screen._slot.name = "RecipeSlot"
	screen._slot.position = screen.SLOT_AT
	screen._slot.take_requested.connect(take_back)
	screen._slot.move_requested.connect(move_slot)
	screen._slot.brew_requested.connect(brew_slot)
	screen.add_child(screen._slot)
	screen.move_child(screen._slot, screen._hand_view.get_index()) # The hand lies over it.


## The slot takes cards during your whole turn.
func _slot_open() -> bool:
	return screen._slot != null and screen.phase == BattleScreen.Phase.FIGHT and not screen._busy() and screen.sim.recipes.can_slot()


## In your turn, until the brew: reorder, take out, Brew. Also when it is full.
func _slot_changeable() -> bool:
	return screen._slot != null and screen.phase == BattleScreen.Phase.FIGHT and not screen._busy() and screen.sim.recipes.can_change()


## A deck card that may go in the slot. It only does so by a drag onto the slot.
func _can_slot_card(card: CardInstance) -> bool:
	return card != null and _slot_open() and screen.hand.has(card) and not screen.deck.kept.has(card) \
			and (card.data.is_castable() or screen.sim.recipes.can_burn(card)) and screen.sim.slot_refusal(card) == ""


## A curse in the hand that the slot takes now: it glows.
func _burnable(card: CardInstance) -> bool:
	return screen._slot != null and screen.sim.planning and screen.sim.recipes.can_slot() and screen.sim.recipes.can_burn(card) and screen.hand.has(card)


func _curse_hint(card: CardInstance) -> String:
	var rules := RunState.rules
	if not rules.recipes_enabled:
		return "%s is a curse: it can't be played. Remove it at a shop." % card.data.display_name
	if screen.sim != null and screen.sim.slot_refusal(card) != "":
		return "%s: you can't burn it now." % screen.sim.slot_refusal(card)
	if screen.sim != null and screen.sim.recipes.can_burn(card):
		if screen.sim.recipes.slot_wait():
			return "You can burn it in the recipe slot next turn."
		return "Drag it into the recipe slot to burn it for good."
	return "At Mult %s you can burn it in the recipe slot." % RecipeKit.factor_text(rules.recipe_burn_mult)


func slot_card(card: CardInstance) -> bool:
	if not _can_slot_card(card) or not screen.sim.recipes.slot_card(card):
		return false
	screen.deck.take(card)
	_after_slot()
	return true


## A ready skill card of a hero goes in the slot instead of being cast.
func slot_skill(unit: BattleUnit) -> bool:
	var faces := {}
	for row: Dictionary in screen.sim.skill_cards():
		if row["unit"] == unit:
			faces[row["name"]] = FightCards.skill_face(unit, row)
	if not _slot_open() or not screen.sim.recipes.slot_skill(unit):
		return false
	screen._slot.skill_faces.merge(faces, true)
	_after_slot()
	return true


## A click on the card of this turn gives it back to the hand.
func take_back(index: int) -> bool:
	if not _slot_changeable():
		return false
	var card := screen.sim.recipes.take_back(index)
	if card == null:
		return false
	screen.deck.give_back(card)
	Sfx.play("card")
	screen._refresh_hand()
	return true


func move_slot(from: int, to: int) -> bool:
	if not _slot_changeable() or not screen.sim.recipes.move(from, to):
		return false
	Sfx.play("recipe_put")
	screen._play._apply_events(screen.sim.take_events())
	screen._refresh_hand()
	return true


## The Brew button: the full slot is sealed and becomes its super skill.
func brew_slot() -> bool:
	if not _slot_changeable() or not screen.sim.recipes.is_full():
		return false
	screen._aim.cancel()
	screen._look.close_enemy()
	_drop_slot_drag()
	if not screen.sim.recipes.seal():
		return false
	screen._brew()
	return true


## After a brew the cards go to this fight's discard; a burned curse leaves the run.
func _put_away(used: Array[Dictionary]) -> void:
	for entry in used:
		var card: CardInstance = entry["card"]
		if card == null:
			continue
		if card.data.kind != CardData.Kind.CURSE:
			screen.deck.put_away(card)
		elif RunState.deck.has(card): # Not a curse of this fight only.
			RunState.remove_card(card)


func _after_slot() -> void:
	screen._aim.cancel()
	Sfx.play("recipe_put")
	screen._slot.flash()
	screen._play._apply_events(screen.sim.take_events())
	screen._refresh_hand()


## A skill with a shape is aimed at once. One without is cast when the button is let go, so
## it can still be dragged to the slot.
func _on_skill_card_pressed(unit: BattleUnit, at: Vector2) -> void:
	if _slot_open() and screen.sim.skill_refusal(unit) == "":
		screen._skill_drag = unit
		if not screen._needs_pointing(unit):
			return
	screen.play_skill(unit, at)


func _drop_slot_drag() -> void:
	screen._slot_drag = null
	screen._skill_drag = null
	screen._over_slot = false
	if screen._slot != null:
		screen._slot.cancel_drag()
	if screen._slot_ghost != null:
		screen._slot_ghost.queue_free()
		screen._slot_ghost = null
	if screen._slot != null:
		screen._slot.set_dragging(false)


## True when the event was for the slot: a card dropped on it.
func _slot_input(event: InputEventMouse) -> bool:
	if event == null or screen._brewing:
		return false
	if event is InputEventMouseMotion and screen._slot_ghost == null and (screen._slot_drag != null or screen._skill_drag != null):
		var view := screen._hand_view.card_of(screen._slot_drag) if screen._slot_drag != null else screen._hand_view.card_for_unit(screen._skill_drag)
		if view != null and not view.covers_point(event.global_position):
			screen._slot_ghost = TextureRect.new()
			screen._slot_ghost.name = "SlotGhost"
			screen._slot_ghost.texture = screen._slot_drag.data.art if screen._slot_drag != null else FightCards.portrait_of(screen._skill_drag)
			screen._slot_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			screen._slot_ghost.size = Vector2(56, 56)
			screen._slot_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen._slot_ghost.z_index = 4
			screen.add_child(screen._slot_ghost)
			screen._slot.set_dragging(true)
	if screen._slot_ghost != null:
		screen._slot_ghost.global_position = event.global_position - screen._slot_ghost.size / 2.0
		if event is InputEventMouseMotion and screen._over_slot != screen._slot.takes(event.global_position):
			screen._over_slot = not screen._over_slot
			screen._cards._update_hint()
	var click := event as InputEventMouseButton
	if click == null:
		return false
	var on_slot := screen._slot.takes(click.global_position)
	if not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var card := screen._slot_drag
		var unit := screen._skill_drag
		_drop_slot_drag()
		var place := screen._slot.cell_at(click.global_position)
		if card != null and on_slot:
			return _insert(slot_card(card), place)
		if unit == null:
			return false
		if on_slot:
			return _insert(slot_skill(unit), place)
		if not screen._aim.active() and not screen._needs_pointing(unit):
			var held := screen._hand_view.card_for_unit(unit)
			if (held != null and held.covers_point(click.global_position)) or not screen._ui_covers(click.global_position):
				screen.cast_skill(unit)
		return false
	return false


## A card dropped on a filled place goes in there, the others shift.
func _insert(slotted: bool, place: int) -> bool:
	if slotted and place >= 0:
		move_slot(screen.sim.recipes.slot.size() - 1, place)
	return slotted


## Pays for one more spin of the recipe wheel; the gold is gone, also when the new part is worse.
func _respin() -> Dictionary:
	var cost := screen.sim.recipes.respin_cost()
	if cost <= 0 or RunState.gold < cost or not screen.sim.spend_purse(cost):
		return {}
	RunState.spend_gold(cost)
	screen._threat._show_gold()
	screen.sim.recipes.respin()
	return screen.sim.recipes.pending()
