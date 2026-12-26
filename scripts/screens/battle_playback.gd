class_name BattlePlayback
extends RefCounted
## Plays the events BattleSim hands out, in their order: projectiles, hits, boss and ultimate shows.
## Part of BattleScreen, which keeps the state.

## What a projectile brings along: these events of its target and shooter wait until it lands.
const WorldEndFx := preload("res://scripts/ui/fx/world_end_fx.gd")
const SurgeFx := preload("res://scripts/ui/fx/surge_fx.gd")

## Seconds a struck curse is still shown: long enough to slide in first.
const CURSE_SHOWN := 0.9

var screen: BattleScreen
var _fallen: FallenShow ## Made when the first hero falls.


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## A relic did something: its icon in the header lights up.
func _flash_relic(event: Dictionary) -> void:
	var icon := screen._header.find_child("Relic_%s" % event["id"], true, false) as Control
	if icon == null:
		icon = screen._header.find_child("MoreRelics", true, false) as Control # It did not fit in the bar.
	if icon == null:
		return
	icon.pivot_offset = icon.size / 2.0
	var tween := icon.create_tween()
	tween.tween_property(icon, "scale", Vector2(1.35, 1.35), 0.08)
	tween.parallel().tween_property(icon, "modulate", Color(1.8, 1.8, 1.4), 0.08)
	tween.tween_property(icon, "scale", Vector2.ONE, 0.25)
	tween.parallel().tween_property(icon, "modulate", Color.WHITE, 0.25)


## Who felled the hero `unit_id`, "" when it did not fall just now.
func fallen_words(unit_id: String) -> String:
	return _fallen.words(unit_id) if is_instance_valid(_fallen) else ""


## A fallen hero (its event says by what): the line over the place. Returns the words for the log.
func _show_fallen(event: Dictionary) -> String:
	if not event.has("cause"):
		return ""
	if not is_instance_valid(_fallen):
		_fallen = FallenShow.new()
		screen.add_child(_fallen)
		_fallen.setup(screen)
	_fallen.add(event)
	return ". " + FallenShow.line_of(event)


func _trigger_if_curse(card: CardInstance) -> void:
	if card.data.kind != CardData.Kind.CURSE or screen.sim == null or screen.sim.finished:
		return
	screen.sim.trigger_curse(card)
	_apply_events(screen.sim.take_events())
	screen._after(CURSE_SHOWN, _put_curse_away.bind(card))


## The curse has been seen: it drops out of the hand and goes to the discard (Dead Weight stays).
func _put_curse_away(card: CardInstance) -> void:
	if not screen.hand.has(card):
		return
	var view := screen._hand_view.card_of(card)
	screen.deck.put_curse_away(card)
	if screen.hand.has(card):
		return
	if view != null:
		screen._hand_view.toss([view.instance]) # Equal ones share a view; the rest come back at once.
	screen._refresh_hand()


## With `with_shots` ranged attacks fire a projectile and what they do shows when it lands.
func _apply_events(events: Array[Dictionary], with_shots: bool = true) -> void:
	if not events.is_empty():
		screen._fx_left = screen.FX_WINDOW
		screen._detonating = events.any(func(e: Dictionary) -> bool: return _is_detonate(e))
	var shot := {} # The projectile of the attack these events belong to.
	for index in events.size():
		var event := events[index]
		if with_shots and _wait_for_shot(event, shot):
			continue
		if event["type"] in ["attack", "spell", "skill", "ability", "boss_skill"]:
			shot = {}
		if with_shots:
			DetonateSayFx.hear(screen, events, index)
		if event["type"] == "ultimate" and with_shots:
			_show_ultimate(event, events.slice(index + 1))
			return # The rest is applied hit by hit.
		if event["type"] == "spell" and not screen._ultimate.active():
			screen._portrait.cast(screen.pace())
		if event["type"] == "spell" and not screen._ultimate.active() and screen._stage._spell_fx(event, events.slice(index + 1)):
			screen._after_events()
			return # The rest is applied when the spell lands.
		match event["type"]:
			"turn_start":
				if event["turn"] > 1:
					screen.deck.new_hand()
					screen._threat._freeze_hand()
					screen._on_new_hand()
			"round_start":
				screen._rounds.on_round_start(event)
			"called":
				screen._rounds.on_called(event)
			"turn_end":
				screen._refresh_hand.call_deferred()
			"mult": # After the return above, so it rises when the spell lands.
				screen._mult_view.on_event(event, screen.sim.mult)
				if _is_detonate(event):
					if with_shots:
						_sound("detonate", 1.0, 200)
						screen._fx.shake(7.0, 0.25)
				screen._heat_hand()
			"gold":
				screen._threat._on_gold(event)
			"move":
				var token: UnitToken = screen._tokens.get(event["unit"])
				if token != null:
					var step: Vector2i = (event["cell"] - token.cell).abs()
					var jump := maxi(step.x, step.y) > 1
					var hurry := 2.0 if screen._stage.runs(screen._unit_by_id(event["unit"])) else 1.0
					token.play_walk(event["cell"], screen.pace() * hurry)
					token.cell = event["cell"]
					token.remove_meta(&"jumping")
					screen._stage._glide(token, 0.15 / screen.pace() if jump else screen._stage.step_seconds(event["unit"]))
			"jump":
				screen._stage._on_jump(event)
			"cast_walk":
				screen._stage._float_note(event["unit"], "Walks", SpellAim.WALK_COLOR)
			"fusion", "fusion_end", "fusion_step", "zone", "zone_end", "perk":
				if event["type"] == "fusion_step" and event["step"] == "sprout":
					_add_summons(event)
				var line := screen._fusion.handle(event)
				if line != "":
					screen._write(line)
			"attack":
				if event["unit"] == "player":
					screen._portrait.attack(screen.pace())
				screen._fusion.handle(event)
				var sound := _attack_sound(event["unit"])
				if sound != "":
					_sound(sound, -8.0, 90)
				var token: UnitToken = screen._tokens.get(event["unit"])
				if token != null:
					token.play_attack(screen._stage._cell_of(event["target"]), screen.pace())
					screen._stage._hurry_glide(token)
					if not token.has_attack_sheet():
						token.flash()
				if with_shots:
					shot = _fire_shot(event)
					if shot.is_empty(): # A blow from close by.
						_boss_basic(event["unit"], event["target"])
			"damage":
				_on_damage(event, with_shots)
				_show_blocked(event["target"], event.get("blocked", 0))
				_show_blocked(event["target"], event.get("shielded", 0), "Shield")
				screen._stage._show_statuses(event["target"])
				var hit_token: UnitToken = screen._tokens.get(event["target"])
				if hit_token != null:
					hit_token.play_hit()
			"lose_hp":
				on_lose_hp(event, with_shots)
			"heal":
				_on_hp_change(event["target"], event["hp"], event["amount"], Color("7fd69c"))
			"block":
				_on_block(event["target"])
				screen._stage._show_statuses(event["target"])
				if event["amount"] < 0:
					var lost: int = -event["amount"]
					if event["target"] == "player":
						lost = PlayerHp.to_hp(lost)
					screen._stage._float_block_lost(event["target"], lost)
			"shield":
				if event["target"] == "player":
					screen._refresh_from_commander()
				elif screen._tokens.has(event["target"]):
					screen._tokens[event["target"]].set_shield(event["shield"], screen.sim.find_unit(event["target"]).max_hp)
			"revived":
				_on_revived(event)
				screen._refresh_hand()
			"miss":
				screen._stage._float_note(event["target"], "Miss", Color("dfe6e8"))
			"spot":
				if event["on"] and screen._tokens.has(event["unit"]):
					var spot: BoardLayout.Spot = event["spot"]
					screen._tokens[event["unit"]].pop_note(BoardLayout.spot_name(spot), BoardCell.PAD_COLORS[spot])
			"boss_rule":
				if screen._tokens.has(event["unit"]):
					screen._tokens[event["unit"]].pop_note(BossRulePanel.note_of(event),
						TippingPreview.HELPS if event["step"] == &"grow" else UiKit.GOLD)
					if with_shots:
						screen._boss_fx.rule(event)
			"tipping_point":
				TippingPreview.play(screen, event)
			"ultimate":
				screen._write("[color=#ffd36b]You unleash [b]%s[/b]![/color]" % event["name"])
			"undying":
				screen._stage._float_note(event["unit"], "Can't die", UiKit.GOLD)
				screen._fx.rise(screen._stage._token_center(event["unit"]), BattleFx.LIGHT_GLOW)
				screen._write("[color=#ffd36b]%s can't die.[/color]" % screen._name_of(event["unit"]))
			"banner":
				screen._fx.shake(5.0, 0.2)
				_sound("recipe_boom", -8.0)
			"mirror":
				if event["step"] == &"returned":
					screen._own_marks.returned(event["caster"])
					screen._stage._float_note(event["caster"], "Mirrored!", OwnSkillMarks.SILVER)
					_sound("recipe_perfect", -3.0)
					screen._write("[color=#cfe6ff]The Mirror Moon throws it back at %s.[/color]" % screen._name_of(event["caster"]))
			"taunt_you":
				if event["on"]:
					_banner("COME AT ME!", OwnSkillMarks.RED)
					screen._fx.shake(6.0, 0.25)
			"form":
				screen._portrait.pop_note((CardDB.library.player_skills[event["id"]] as CardData).display_name, UiKit.GOLD)
				_sound("recipe_perfect", -4.0)
			"ban":
				screen._threat._on_ban(event)
			"trick":
				screen._threat._on_trick(event)
			"totem":
				if screen._tokens.has(event["unit"]):
					screen._tokens[event["unit"]].pop_note(screen._name_of(event["unit"]), UiKit.GOLD)
			"cleanse":
				screen._stage._float_note(event["target"], "Cleansed", Color("aee8ff"))
				screen._stage._show_statuses(event["target"])
			"buff":
				screen._stage._show_statuses(event["target"])
				var bad := screen._stage.is_bad_note(event["text"])
				screen._stage._float_note(event["target"], TokenNumbers.short_note(event["text"]), Color("d9a6ff") if bad else Color("ffe38a"))
			"status":
				if screen._tokens.has(event["target"]):
					screen._stage._show_statuses(event["target"])
				elif event["target"] == "player":
					screen._refresh_from_commander()
				var found: Variant = BattleUnit.STATUS_NAMES.find_key(event["status"])
				if found != null and UnitToken.TIMED.has(found):
					screen._write("  %s: %s %s%s" % [screen._name_of(event["target"]), event["status"],
						"ends" if event["stacks"] < 0 else "for ", "" if event["stacks"] < 0 else GameRules.duration_text(event["stacks"])])
				else:
					screen._write("  %s: %+d %s" % [screen._name_of(event["target"]), event["stacks"], event["status"]])
			"died":
				_sound("kill")
				var token: UnitToken = screen._tokens.get(event["unit"])
				if token != null:
					screen._stage._hurry_glide(token)
					token.fade_out()
					var fallen := screen._unit_by_id(event["unit"])
					if fallen != null and fallen.summoned: # Its cell is free for the next one.
						token.mouse_filter = Control.MOUSE_FILTER_IGNORE
				screen._refresh_hand()
				screen._write("[color=#ff6b6b]%s is defeated%s[/color]" % [screen._name_of(event["unit"]), _show_fallen(event)])
			"spell":
				screen._write("You cast [b]%s[/b]" % event["name"])
				if with_shots:
					LegendShow.of(screen).on_spell(event)
			"recall_cards", "end_turn_request":
				LegendShow.of(screen).on_deck(event)
			"prism_night", "reckoning", "shared_fate", "passive":
				LegendShow.of(screen).on_event(event, with_shots)
			"mark":
				var token: UnitToken = screen._tokens.get(event["target"])
				if token != null:
					token.set_mark(event["element"])
			"reaction":
				screen._stage._on_reaction(event)
			"mana":
				if event["unit"] == "player":
					screen._you_bar.set_mana(event["mana"], event["max_mana"])
				var token: UnitToken = screen._tokens.get(event["unit"])
				if token != null:
					token.set_mana(event["mana"], event["max_mana"])
			"skill":
				screen._stage._on_skill(event)
			"ability":
				var cinematic := with_shots and BossFx.is_boss(screen._unit_by_id(event["unit"])) and screen._tokens.has(event["unit"])
				if event["unit"] == "player":
					screen._portrait.cast(screen.pace())
					screen._portrait.pop(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
				var token: UnitToken = screen._tokens.get(event["unit"])
				if token != null:
					token.play_cast(Vector2i(-1, -1), screen.pace())
					screen._stage._hurry_glide(token)
					var by := screen._unit_by_id(event["unit"])
					token.set_mana(0, by.max_mana if by != null else 1)
					if not cinematic: # A boss has its name across the field.
						token.pop_number(event["name"], Color("5ab4ff"))
				screen._write("[color=#5ab4ff]%s uses [b]%s[/b]![/color]" % [screen._name_of(event["unit"]), event["name"]])
				if BossFx.is_boss(screen._unit_by_id(event["unit"])):
					SaveManager.mark_boss_skill_seen(StringName("%s_signature" % screen._unit_by_id(event["unit"]).data.id))
				if cinematic:
					_boss_cast(event, events.slice(index + 1))
					screen._after_events()
					return # The rest is applied at the impact.
			"boss_skill":
				SaveManager.mark_boss_skill_seen(event["id"])
				screen._write(BossFx.log_line(event, screen._name_of(event["unit"])))
				var token: UnitToken = screen._tokens.get(event["unit"])
				if token != null:
					token.play_cast(Vector2i(-1, -1), screen.pace())
					screen._stage._hurry_glide(token)
					if with_shots and BossFx.is_boss(screen._unit_by_id(event["unit"])):
						_boss_cast(event, events.slice(index + 1))
						screen._after_events()
						return # The rest is applied at the impact.
			"recipes_back":
				var names := ", ".join(PackedStringArray(event["names"]))
				for unit in screen.sim.units:
					if BossFx.is_boss(unit):
						screen._stage._float_note(unit.id, "Spits out %s" % names, UiKit.GOLD)
				screen._write("[color=#d9a531]He spits out %s.[/color]" % names)
			"curse":
				screen._write("[color=#e08ab4]Curse! [b]%s[/b] strikes your side.[/color]" % event["name"])
			"relic":
				_sound("relic", -8.0, 250)
				_flash_relic(event)
			"halowisp":
				BattleWisp.of(screen).on_event(event, with_shots)
			"hand_costs", "fill_bridges":
				var before := screen.deck.hand.duplicate()
				screen.deck.wisp_event(event)
				screen._refresh_hand()
				# Every card with a new cost slides in again, and every new Bridge.
				screen._hand_view.deal(screen.deck.hand.filter(func(c: CardInstance) -> bool:
					return event["type"] == "hand_costs" or not before.has(c)))
			"world_end":
				_show_world_end(event, events.slice(index + 1))
				return # The rest is applied when the halo lands.
			"surge":
				_show_surge(event)
			"perfect":
				if with_shots:
					show_perfect(event["target"])
			"big_play":
				if with_shots:
					show_cheer()
			"draw_request":
				var drawn := screen.deck.draw(event["count"])
				if screen.deck.reshuffled:
					screen._write("[color=#aab6d6]Your played cards are shuffled back into your deck.[/color]")
				for drawn_card in drawn:
					_trigger_if_curse.call_deferred(drawn_card)
				screen._refresh_hand()
				screen._hand_view.deal(drawn)
			"return_card":
				if screen.deck.return_card(event) != null:
					screen._refresh_hand()
			"energy_request", "energy_regen":
				screen.deck.add_energy(event["amount"])
				screen._refresh_hand()
			"add_curse":
				var curse_data := CardDB.get_card(StringName(event["card_id"]))
				if curse_data != null:
					var loose: bool = event.get("fight_only", false)
					screen.deck.shuffle_in(CardInstance.new(curse_data) if loose else RunState.add_curse_card(curse_data))
				screen._write("[color=#e08ab4]%s is shuffled into %s[/color]" % [event["name"], "your draw pile for this fight."
					if event.get("fight_only", false) else "your deck. It stays until you remove it."])
			"battle_end":
				screen._finish._end_battle(event)
	screen._after_events()


## An ultimate: time stops, each of its hits brings the events after it, and what follows it waits for the end.
func _show_ultimate(event: Dictionary, rest: Array[Dictionary]) -> void:
	for shot in screen._shots.duplicate(): # What still flies lands first.
		_land_shot(shot, false)
	screen._look._clear_preview()
	# A cheer waits for the end: what the ultimate itself brings shows no extras.
	var ordered := rest.filter(func(e: Dictionary) -> bool: return e["type"] != "big_play")
	ordered.append_array(rest.filter(func(e: Dictionary) -> bool: return e["type"] == "big_play"))
	var parts := UltimateShow.split(ordered)
	var card: CardData = CardDB.library.player_skills.get(event["id"])
	screen._you_hp = screen._last_you_hp
	screen._ultimate.speed = screen.speed
	screen._ultimate.color_of = func(unit_id: String) -> Color:
		var unit := screen._unit_by_id(unit_id)
		return UiKit.element_color(unit.element) if unit != null else Color.WHITE
	screen._ultimate.play(event, card.element if card != null else CardData.Element.FIRE, parts["steps"],
		func(events: Array[Dictionary]) -> void: _apply_events(events, false),
		func() -> void:
			screen._you_hp = -1
			screen._refresh_from_commander()
			screen._fx_left = screen.FX_WINDOW
			_apply_events(parts["after"])
			if screen.phase == BattleScreen.Phase.FIGHT:
				screen._refresh_hand()
				for unit in screen.sim.units:
					screen._stage._show_statuses(unit.id))
	screen._write("[color=#ffd36b]You unleash [b]%s[/b]![/color]" % event["name"])
	_apply_events(parts["before"], false)


## Sends off the projectile of a ranged basic attack; {} for a blow from close by.
func _fire_shot(event: Dictionary) -> Dictionary:
	var unit := screen.sim.find_unit(event["unit"])
	var target: String = event["target"]
	if unit == null or not (screen._tokens.has(target) or target == "player") or screen._fusion.fires_mortar(unit.id):
		return {}
	var picture := ""
	var size := 1.0
	var delay := 0.0
	var from := screen._stage._token_center(unit.id)
	if unit.id == "player":
		if RunState.player_class != null:
			picture = ShotFx.PLAYER_SHOTS.get(RunState.player_class.id, "")
	elif screen._tokens.has(unit.id) and unit.data != null and _shoots(unit, target):
		picture = ShotFx.picture_of(unit.data, unit.element)
		size = unit.data.board_scale
		from.y += ShotFx.CHEST * size * BoardView.CAMERA
	if picture == "":
		return {}
	if unit.id == "player" or screen._tokens[unit.id].has_attack_sheet():
		delay = UnitSprite.WIND_UP_FRAMES * UnitSprite.WIND_UP_TIME
	var shot := {"unit": unit.id, "target": target, "events": [] as Array[Dictionary]}
	screen._shots.append(shot)
	var fly := ShotFx.new()
	screen._fx.add_child(fly)
	fly.setup(picture, UiKit.element_color(unit.element), from,
		screen._stage._token_center.bind(target), _land_shot.bind(shot), size, delay, screen.pace())
	return shot


## Ranged units always shoot; others only when something lets them hit further than the next cell.
func _shoots(unit: BattleUnit, target: String) -> bool:
	if unit.data.attack_range > 1:
		return true
	if target == "player": # A blocked enemy strikes from where it stands.
		return false
	var apart := (screen._stage._cell_of(target) - screen._stage._cell_of(unit.id)).abs()
	return maxi(apart.x, apart.y) > 1


## True when the event has to wait for a projectile: the hits of the attack that fired `shot`, and
## a death that such a hit causes.
func _wait_for_shot(event: Dictionary, shot: Dictionary) -> bool:
	if event["type"] == "died":
		for index in range(screen._shots.size() - 1, -1, -1):
			var held: Array[Dictionary] = screen._shots[index]["events"]
			if held.any(func(e: Dictionary) -> bool: return e["target"] == event["unit"]):
				var later := event.duplicate()
				later["target"] = event["unit"]
				held.append(later)
				return true
		return false
	if event["type"] == "gold":
		# A kill is paid when the projectile that made it arrives.
		var at: String = event["at"]
		for index in range(screen._shots.size() - 1, -1, -1):
			var held: Array[Dictionary] = screen._shots[index]["events"]
			if at != "" and held.any(func(e: Dictionary) -> bool: return e["target"] == at):
				var later := event.duplicate()
				later["target"] = at
				held.append(later)
				return true
		return false
	if shot.is_empty() or not event["type"] in screen.SHOT_EVENTS \
			or not event.get("target", "") in [shot["target"], shot["unit"]]:
		return false
	shot["events"].append(event)
	return true


## A projectile arrives: its hits show with the HP of this moment, which others may have changed.
## `current` is off for a shot cut short by a boss skill: the HP already counts that skill.
func _land_shot(shot: Dictionary, current: bool = true) -> void:
	if not screen._shots.has(shot):
		return # Already shown.
	screen._shots.erase(shot)
	_boss_basic(shot["unit"], shot["target"])
	var landed: Array[Dictionary] = []
	for event: Dictionary in shot["events"]:
		var unit := screen.sim.find_unit(event["target"])
		if event["type"] == "died" and unit != null and unit.is_alive():
			continue # Stood up again in the meantime.
		if current and event.has("hp") and unit != null:
			event = event.duplicate()
			event["hp"] = unit.hp
		landed.append(event)
	_apply_events(landed, false)


## A skill of a final boss (signature or extra): the events after it wait for the impact. What still flies lands first.
func _boss_cast(event: Dictionary, rest: Array[Dictionary]) -> void:
	for shot in screen._shots.duplicate():
		_land_shot(shot, false)
	if event["type"] == "ability":
		Sfx.play("flames", 0.6) # A low roar while it builds up.
		screen._boss_fx.cast(screen._unit_by_id(event["unit"]), event["name"], func() -> void:
			Sfx.play("recipe_boom", 0.8)
			_apply_events(rest))
		return
	Sfx.play("flames", 0.7, -6.0)
	screen._boss_fx.page_from = screen._slot.get_global_rect().get_center() if screen._slot != null else Vector2(640, 640)
	screen._boss_fx.closed_hands = screen.sim.boss_rules.closed_hands() if screen.sim.boss_rules != null else 0
	screen._boss_fx.skill(screen._unit_by_id(event["unit"]), event, func() -> void:
		Sfx.play("recipe_boom", 0.9, -5.0)
		_apply_events(rest)
		if BossFx.note_of(event) != "":
			screen._stage._float_note(event["unit"], BossFx.note_of(event), UiKit.GOLD))


func _boss_basic(unit_id: String, target: String) -> void:
	var unit := screen.sim.find_unit(unit_id) if screen.sim != null else null
	if BossFx.is_boss(unit) and screen.phase == BattleScreen.Phase.FIGHT:
		screen._boss_fx.basic(unit, target)


## Your HP fell from above a quarter of `max_hp` to a quarter or less, and you still stand.
static func low_health_crossed(before: int, after: int, max_hp: int) -> bool:
	return after > 0 and before * 4 > max_hp and after * 4 <= max_hp


## A fight sound. At higher speeds the same one comes less often and a bit softer.
func _sound(id: String, volume_db: float = 0.0, gap_msec: int = 0) -> void:
	var now := Time.get_ticks_msec()
	var gap := gap_msec + int(30.0 * (screen.speed - 1.0))
	if now - int(screen._sounded.get(id, -gap)) < gap:
		return
	screen._sounded[id] = now
	Sfx.play(id, randf_range(0.95, 1.05), volume_db - (screen.speed - 1.0))


## Units that join during the fight (spirits) get their token; later events move and hurt it.
func _add_summons(event: Dictionary) -> void:
	for index in (event["targets"] as Array).size():
		var unit := screen._unit_by_id(event["targets"][index])
		if unit == null or screen._tokens.has(unit.id):
			continue
		var token := SpiritArt.token(unit)
		screen._board.add_token(token, event["cells"][index]) # Where it appeared, it may have walked since.
		screen._tokens[unit.id] = token
		token.set_hp(unit.max_hp, unit.max_hp)
		token.fade_in()


## A fallen hero stands up again on its (maybe new) cell.
func _on_revived(event: Dictionary) -> void:
	if is_instance_valid(_fallen):
		_fallen.remove(event["unit"])
	var token: UnitToken = screen._tokens.get(event["unit"])
	var unit := screen._unit_by_id(event["unit"])
	if token == null or unit == null:
		return
	token.cell = event["cell"]
	screen._stage._stop_glide(token)
	token.position = screen._board.token_position(token, event["cell"])
	token.fade_in()
	token.set_hp(event["hp"], unit.max_hp)
	token.set_mark(CardData.Element.NEUTRAL)
	token.set_mana(unit.mana, unit.max_mana)
	screen._stage._show_statuses(event["unit"])
	token.pop_note("Revived!", Color("ffe38a"))
	screen._fx.rise(screen._stage._token_center(event["unit"]), BattleFx.LIGHT_GLOW)
	screen._write("[color=#ffe38a]%s is revived[/color]" % screen._name_of(event["unit"]))


## A Detonate went off; a brewed recipe sends the same event but has its own boom.
func _is_detonate(event: Dictionary) -> bool:
	return event["type"] == "mult" and event["id"] == TeamMult.DETONATE and not screen._brew_events


## Strong element hits are bigger with "!", weak ones small and grey, crits gold. A hit of
## your side that takes a large part of an enemy gets a big or a mega number (HitSize).
func _on_damage(event: Dictionary, loud: bool = true) -> void:
	var color := Color("ffd23f") if event.get("crit", false) else Color("ff6b6b")
	var effect: int = event.get("effect", 0)
	var font_size := 22
	if effect > 0:
		font_size = 29
	elif effect < 0:
		font_size = 17
		color = Color("a9b2b5")
	var grade := hit_grade(event)
	font_size = _step_up(grade, font_size, loud)
	if grade != HitSize.Size.MEGA:
		if event.get("crit", false):
			_sound("crit", -2.0)
		else:
			_sound("hit", -13.0 if effect < 0 else -7.0, 30)
	_on_hp_change(event["target"], event["hp"], -event["amount"], color, font_size, "!" if effect > 0 else "",
		grade == HitSize.Size.MEGA)


## Burn on an enemy takes the number steps of hits, in Fire; other losses keep their own color.
func on_lose_hp(event: Dictionary, loud: bool = true) -> void:
	var unit := screen.sim.find_unit(event["target"])
	var burn: bool = event.get("cause", "") == "Burn" and unit != null and unit.team == BattleSim.Team.ENEMY
	var grade := hit_grade(event) if burn else HitSize.Size.NORMAL
	_on_hp_change(event["target"], event["hp"], -event["amount"],
		UiKit.element_color(CardData.Element.FIRE) if burn else Color("c77dff"),
		_step_up(grade, 22, loud) if burn else 18, "", grade == HitSize.Size.MEGA, burn)


## The step of a number: its font size, and the sound and shake of a mega one.
func _step_up(grade: HitSize.Size, font_size: int, loud: bool) -> int:
	if grade == HitSize.Size.MEGA:
		_sound("mega", -6.0 if screen._detonating else 0.0, 150)
		if loud:
			screen._fx.shake(4.0, 0.2)
	return screen.BIG_HIT_FONT if grade == HitSize.Size.BIG else font_size


## Only hits on enemies that are not resisted count as big.
func hit_grade(event: Dictionary) -> HitSize.Size:
	var unit := screen.sim.find_unit(event["target"])
	if unit == null or unit.team != BattleSim.Team.ENEMY or int(event.get("effect", 0)) < 0:
		return HitSize.Size.NORMAL
	return HitSize.grade(event["amount"], unit.max_hp, unit.is_boss)


func _on_hp_change(unit_id: String, hp: int, delta: int, color: Color, font_size: int = 18, suffix: String = "",
		mega: bool = false, burn: bool = false) -> void:
	if unit_id == "player":
		if screen._you_hp >= 0:
			screen._you_hp = hp
		screen._refresh_from_commander()
		var you := screen.sim.commander
		if you.is_alive() and low_health_crossed(hp - delta, hp, you.max_hp): # Dying has its own sound.
			_sound("low_health", -4.0)
		if delta != 0:
			var shown := signi(delta) * PlayerHp.to_hp(absi(delta))
			screen._portrait.pop("%s%s%s" % ["+" if delta > 0 else "", UiKit.number(shown), suffix], color, font_size)
		if delta < 0:
			screen._portrait.hurt(screen.pace())
		return
	var token: UnitToken = screen._tokens.get(unit_id)
	var unit := screen.sim.find_unit(unit_id)
	if token != null and unit != null:
		token.set_hp(hp, unit.max_hp)
		if delta < 0:
			token.take_hit(-delta, unit.max_hp, screen.pace())
		if delta != 0:
			# Long while you play your cards, shorter in a fast turn.
			var seconds := TokenNumbers.NUMBER_TIME if screen.sim.planning else maxf(TokenNumbers.NUMBER_TIME / screen.pace(), 0.6)
			screen._number_left = maxf(screen._number_left, seconds)
			var text := "%s%s%s" % ["+" if delta > 0 else "", UiKit.number(delta), suffix]
			if mega:
				screen._number_left = maxf(screen._number_left, seconds + TokenNumbers.MEGA_EXTRA)
				TokenNumbers.pop_mega(token, text, seconds + TokenNumbers.MEGA_EXTRA, burn)
			else:
				token.pop_number(text, color, font_size, seconds, screen._ultimate.number_shift(), burn)


## Block that took (part of) a hit floats as its own number with a shield.
func _show_blocked(unit_id: String, blocked: int, word: String = "Blocked") -> void:
	if blocked <= 0:
		return
	if unit_id == "player":
		screen._portrait.pop_blocked("%s %s" % [word, UiKit.number(PlayerHp.to_hp(blocked))])
		screen._refresh_from_commander()
	elif screen._tokens.has(unit_id):
		screen._tokens[unit_id].pop_blocked("%s %s" % [word, UiKit.number(blocked)])


func _on_block(unit_id: String) -> void:
	if unit_id == "player":
		screen._refresh_from_commander()


## Big words over the field that fade by themselves.
## The rest waits for HaloWisp's halo to cover the field.
func _show_world_end(event: Dictionary, rest: Array[Dictionary]) -> void:
	for shot in screen._shots.duplicate(): # What still flies lands first.
		_land_shot(shot, false)
	screen._write(WorldEndFx.log_line(event))
	var healed: Array[Vector2] = []
	for later in rest:
		if later["type"] == "heal" and event.get("blessed", false):
			healed.append(screen._stage._token_center(later["target"]))
	for old in screen.find_children("WorldEndFx*", "", false, false):
		old.free()
	screen._fx_hold = true
	var halo := WorldEndFx.new(BoardView.cell_center(Vector2i(3, 5)), event, func() -> void:
		screen._fx.shake(12.0, 0.6)
		_sound("detonate")
		screen._fx_hold = false
		_apply_events(rest), healed)
	halo.speed = screen.speed
	screen.add_child(halo)


## HaloWisp says PERFECT!, when WispStage lets him.
func show_perfect(target: String) -> void:
	screen._wisp.request(WispStage.Kind.PERFECT, func() -> Node:
		var unit := screen.sim.find_unit(target)
		_sound("recipe_perfect")
		return PerfectFx.new(-1, "", unit != null and not unit.is_alive()))


## HaloWisp flies by with a kind word, when WispStage lets him.
func show_cheer() -> void:
	screen._wisp.request(WispStage.Kind.CHEER, func() -> Node:
		_sound("recipe_perfect", -6.0)
		return CheerFx.new(RunState.player_class != null and RunState.player_class.id == &"warrior"))


## An element broke loose: banner and a picture on every target; nothing waits for it.
func _show_surge(event: Dictionary) -> void:
	var spots: Array[Vector2] = []
	for id: String in event["targets"]:
		if screen._tokens.has(id):
			spots.append(screen._stage._token_center(id))
	var show := SurgeFx.new(event, spots, screen.find_children("SurgeFx*", "", false, false).size())
	show.speed = screen.speed
	screen.add_child(show, true)
	screen._write("[color=#%s][b]%s![/b][/color]" % [UiKit.element_color(event["element"]).lightened(0.25).to_html(false), event["name"]])
	screen._fx.shake(8.0, 0.3)
	_sound("detonate", -3.0)


func _banner(words: String, color: Color) -> void:
	var old := screen.get_node_or_null("Banner")
	if old != null:
		screen.remove_child(old)
		old.queue_free()
	var banner := UiKit.title(words)
	banner.name = "Banner"
	banner.z_index = 70
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.position = Vector2(0, 150)
	banner.size = Vector2(1280, 80)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 66)
	banner.add_theme_color_override("font_color", color)
	banner.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	banner.add_theme_constant_override("outline_size", 16)
	screen.add_child(banner)
	var tween := banner.create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(banner, "modulate:a", 0.0, 0.5)
	tween.tween_callback(banner.queue_free)


## The sound of a basic attack of a hero or of a Player who fights; "" for everyone else.
func _attack_sound(unit_id: String) -> String:
	if unit_id == "player":
		var class_id := String(RunState.player_class.id) if RunState.player_class != null else ""
		return "attack_" + class_id if Sfx.VARIANTS.has("attack_" + class_id) else ""
	var unit := screen._unit_by_id(unit_id)
	if unit == null or unit.team != BattleSim.Team.PLAYER or unit.card == null:
		return ""
	var id := "attack_" + String(UnitData.UnitClass.keys()[unit.data.unit_class]).to_lower()
	return id if Sfx.VARIANTS.has(id) else ""
