class_name TutorialSteps
extends RefCounted
## The steps of the tutorial, in the order they are tried (TutorialGuide). A step:
## id, on (screens), title, text(screen), when(screen) -> bool, target(screen) -> Array of
## Control, Rect2 (global) or [Control, Rect2] (a part of that control). Optional: do (no Next button), stuck(screen) (a "do" step that can't
## be done gets Next), until(screen) (ends it), left (ends when this screen opens), stop (ends the
## tutorial), avoid(screen) (more the box should keep clear of).
## Texts explain how things work and never what to build; numbers come from the game.

const SKILL_COUNT := 2
## Above an enemy token, where its plan stands.
const PLAN_ROOM := 44.0


static func all() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	steps.append_array(_map())
	steps.append_array(_prepare())
	steps.append_array(_fight())
	steps.append_array(_end_of_world())
	steps.append_array(_rewards())
	steps.append_array(_shop())
	return steps


# ---------------------------------------------------------------- map

static func _map() -> Array[Dictionary]:
	return [
		{"id": &"m_welcome", "on": ["map"], "title": "Welcome",
			"text": func(_s: Node) -> String: return "You are David. A run is %d worlds of %d fights: a normal one, an Epic and a boss. Win them all and Eternal mode opens. At 0 HP your run is over." \
				% [RunState.rules.worlds_per_run, RunState.map.size()],
			"when": func(_s: Node) -> bool: return RunState.act == 1 and RunState.current_node < 0,
			"target": func(s: Node) -> Array:
				return _title_of(s, "PickScreen") if _child(s, "PickScreen") != null else _named(s, ["WorldName"])},
		{"id": &"m_relic", "on": ["map"], "title": "Your start relic",
			"text": func(_s: Node) -> String: return "A relic works for the whole run. Pick any one.",
			"when": func(s: Node) -> bool: return _child(s, "PickScreen") != null and _pick_kind() == &"relic",
			"until": func(_s: Node) -> bool: return _pick_kind() != &"relic",
			"target": func(s: Node) -> Array: return _title_of(s, "PickScreen")},
		{"id": &"m_level", "on": ["map", "shop", "rewards"], "title": "Hero levels",
			"text": func(s: Node) -> String: return "A hero learns something each level. PASSIVE always works. SKILL comes into your hand as a card when it is ready. CARD adds a card to your deck while the hero is with you. Level %d brings its ULTIMATE." \
				% _max_level(s),
			"when": func(s: Node) -> bool: return _find_class(s, "LevelUpPicker") != null,
			"until": func(s: Node) -> bool: return _find_class(s, "LevelUpPicker") == null,
			"target": func(s: Node) -> Array:
				var picker := _find_class(s, "LevelUpPicker")
				return _by_prefix(picker, "Option_")},
		{"id": &"k_boss", "on": ["map"], "title": "The boss",
			"text": func(_s: Node) -> String: return "Each boss has one rule and some bans, shown here. A faster win, in turns and in time, gives a better chest.",
			"when": func(_s: Node) -> bool: return _next_node() != null and _next_node().type == MapNode.Type.BOSS,
			"target": func(s: Node) -> Array: return _named(s, ["Card_%d" % _next_node().index])},
		{"id": &"m_fight", "on": ["map"], "title": "Your next fight",
			"text": func(_s: Node) -> String: return "These are your next enemies. The top of the screen names the element most of them have. Elements can be strong or weak against each other; the Elements button shows how.",
			"when": func(_s: Node) -> bool: return RunState.act == 1 and RunState.current_node < 0 and _next_node() != null,
			"target": func(s: Node) -> Array: return _named(s, ["Card_%d" % _next_node().index]),
			"avoid": func(s: Node) -> Array: return _named(s, ["WorldElement", "ElementsButton"])},
		{"id": &"m_go", "on": ["map"], "title": "Off you go", "do": true, "left": "battle",
			"text": func(_s: Node) -> String: return "Press Fight.",
			"when": func(_s: Node) -> bool: return RunState.act == 1 and RunState.current_node < 0 and _next_node() != null,
			"target": func(s: Node) -> Array:
				var card := _child(s, "Card_%d" % _next_node().index)
				return [] if card == null else _named(card, ["Fight"])},
	]


# ---------------------------------------------------------------- preparing a fight

static func _prepare() -> Array[Dictionary]:
	return [
		{"id": &"b_place", "on": ["battle"], "title": "Place your hero", "do": true,
			"text": func(_s: Node) -> String: return "Drag your hero onto your half of the field, or click a spot there.",
			"when": func(s: Node) -> bool: return s.preparing() and _on_field().is_empty(),
			"until": func(_s: Node) -> bool: return not _on_field().is_empty(),
			"stuck": func(_s: Node) -> bool: return RunState.heroes().is_empty(),
			"target": func(s: Node) -> Array:
				var cards := _row_cards(s, RunState.bench())
				return cards if not cards.is_empty() else _named(s, ["Equip"]) if _equipping(s) else [_own_half()],
			"avoid": func(_s: Node) -> Array: return [_own_half()]},
		{"id": &"b_stats", "on": ["battle"], "title": "Hero stats",
			"text": func(_s: Node) -> String: return "Click your hero to see these. HP: health. ATTACK: basic attacks and CARDs. MAGIC: spells, heals and many SKILLs. DEF: less damage from basic attacks. CRIT: chance to hit harder. APT: attacks per turn; a step costs one.",
			"when": func(s: Node) -> bool: return s.preparing() and not _equipping(s) and not _on_field().is_empty(),
			"target": func(s: Node) -> Array:
				var summary: Control = s.get("_team").summary
				if summary.is_visible_in_tree():
					return [summary]
				var cell := RunState.hero_cell(_on_field()[0])
				return [Rect2(BoardView.cell_center(cell) - Vector2(36, 76) * BoardView.CAMERA, Vector2(72, 92) * BoardView.CAMERA)]},
		{"id": &"b_item", "on": ["battle"], "title": "Items", "do": true,
			"text": func(s: Node) -> String: return ("Drag your item into a slot of your hero." if _equipping(s)
				else "Press Equip and put your item in a slot.") + " A hero has as many slots as its level.",
			"when": func(s: Node) -> bool: return s.preparing() and RunState.current_node == 0 and not _has_item(),
			"until": func(_s: Node) -> bool: return _has_item(),
			"stuck": func(_s: Node) -> bool: return RunState.bag().is_empty() or not RunState.heroes().any(
				func(h: CardInstance) -> bool: return h.has_free_item_slot()),
			"target": func(s: Node) -> Array:
				if not _equipping(s):
					return _named(s, ["Equip"])
				var tiles := _by_prefix(s.get("_team").equip_screen, "Gear_")
				return tiles if not tiles.is_empty() else [s.get("_team").equip_screen.tray],
			"avoid": func(s: Node) -> Array:
				return _by_prefix(s.get("_team").equip_screen, "Hero_") if _equipping(s) else [_own_half()]},
		{"id": &"p_bench", "on": ["battle"], "title": "The bench",
			"text": func(_s: Node) -> String:
				var places := RunState.board_limit()
				return "%d %s on the field now. The others wait on the bench and still give your team a small passive. Swap field and bench only before the fight." \
					% [places, "hero fits" if places == 1 else "heroes fit"],
			"when": func(s: Node) -> bool: return s.preparing() and _later_fight() and not BenchPlaces.benched().is_empty(),
			"target": func(s: Node) -> Array: return [s.get("_bench_places")]},
		{"id": &"p_merge", "on": ["battle"], "title": "Merging",
			"text": func(_s: Node) -> String: return "Nature and Mech can become one hero with skills of both: drag one onto the other. It is Neutral, so no element is strong or weak against it, and it counts for none. Your choice.",
			"when": func(s: Node) -> bool: return s.preparing() and not _merge_pair().is_empty(),
			"until": func(_s: Node) -> bool: return RunState.heroes().any(func(h: CardInstance) -> bool: return h.part != null),
			"target": func(s: Node) -> Array:
				var cards := _row_cards(s, [_merge_pair()[1]] as Array[CardInstance])
				return cards if not cards.is_empty() else [s.get("_bench_places")]},
		{"id": &"b_start", "on": ["battle"], "title": "Start the fight", "do": true,
			"text": func(_s: Node) -> String: return "When you are ready, press Start battle.",
			"when": func(s: Node) -> bool: return s.preparing() and RunState.current_node == 0 and RunState.act == 1,
			"until": func(s: Node) -> bool: return not s.preparing(),
			"target": func(s: Node) -> Array: return _named(s, ["EquipStart" if _equipping(s) else "Main"]),
			"avoid": func(_s: Node) -> Array: return [_own_half()]},
	]


# ---------------------------------------------------------------- in the fight (while you plan)

static func _fight() -> Array[Dictionary]:
	return [
		{"id": &"f_cards", "on": ["battle"], "title": "Cards", "do": true,
			"text": func(s: Node) -> String: return "Cards cost energy; you get %d each turn and unused energy is lost. Cards you don't play stay in your hand. Click a card, or drag it onto the field." \
				% s.deck.energy_per_hand,
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.cards_played == 0 and not s.hand.is_empty(),
			"until": func(s: Node) -> bool: return s.sim != null and s.sim.cards_played > 0,
			"stuck": func(s: Node) -> bool: return s.sim.turn > 2 or not _can_play_any(s),
			"target": func(s: Node) -> Array: return _cards_of(s) + [s.get("_meter")],
			"avoid": func(_s: Node) -> Array: return [_field()]},
		{"id": &"f_plans", "on": ["battle"], "title": "Enemy plans",
			"text": func(_s: Node) -> String: return "Icons over the enemies show what they will do this turn. An enemy tagged %s goes for you. At 0 HP your run is over. Click an enemy to read it." % PlayerClassData.you_name(),
			"when": func(s: Node) -> bool: return _planning(s),
			"target": func(s: Node) -> Array: return _enemies(s)},
		{"id": &"f_skills", "on": ["battle"], "title": "Your own skills",
			"text": func(_s: Node) -> String: return "Your two skills, keys Q and W. They cost no energy. Your signature takes turns to get ready again; your ultimate's meter fills as you fight.",
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.player_skills.size() >= SKILL_COUNT,
			"target": func(s: Node) -> Array:
				return s.get("_player_tiles").get_children().filter(func(c: Node) -> bool: return c is Button)},
		{"id": &"f_end", "on": ["battle"], "title": "End turn", "do": true,
			"text": func(_s: Node) -> String: return "Press End turn, or Space. Then everyone fights by itself for one turn, and you plan again.",
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.turn == 1,
			"until": func(s: Node) -> bool: return s.sim != null and s.sim.turn >= 2,
			"target": func(s: Node) -> Array: return [s.get("_turn").button],
			"avoid": func(_s: Node) -> Array: return [_field()]},
		{"id": &"f_mult", "on": ["battle"], "title": "Mult",
			"text": func(_s: Node) -> String: return "Mult multiplies all your side's damage. A Chain card with the last card's element, or its opposite, raises it; another element breaks it. A Bridge never breaks and lets any element follow. A Detonate uses the Mult, then resets it.",
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.turn >= 2,
			"target": func(s: Node) -> Array: return [s.get("_mult_view")]},
		{"id": &"f_recipe", "on": ["battle"], "title": "Recipes",
			"text": func(_s: Node) -> String: return "Drag cards into this slot; that costs no energy. With %d in it, Brew makes one big Detonate of them. The elements and their order decide which recipe it is: try things out, your book keeps what you find." \
				% RecipeRules.SIZE,
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.turn >= 2 and s.sim.recipes.can_slot(),
			"target": func(s: Node) -> Array: return [s.get("_slot")]},
		{"id": &"f_defence", "on": ["battle"], "title": "Block and Shield",
			"text": func(_s: Node) -> String: return "Block: %s\nShield: %s" % [Terms.text_of("Block"), Terms.text_of("Shield")],
			"when": func(s: Node) -> bool: return _planning(s),
			"target": func(s: Node) -> Array: return [s.get("_you_bar")]},
		{"id": &"f_wisphalo", "on": ["battle"], "title": "WISPHALO",
			"text": func(_s: Node) -> String: return "WISPHALO ends long fights: from turn %d everyone, you too, loses a bigger share of HP at the end of each turn. Bosses lose half." \
				% RunState.rules.world_end_turn,
			"when": func(s: Node) -> bool: return _planning(s) \
				and (s.get("_turn").find_child("Whose", true, false) as Label).text.begins_with("WISPHALO"),
			"target": func(s: Node) -> Array: return [s.get("_turn")]},
	]


# ---------------------------------------------------------------- after the first boss

static func _end_of_world() -> Array[Dictionary]:
	return [
		{"id": &"e_world", "on": ["rewards", "shop"], "title": "World cleared",
			"text": func(_s: Node) -> String: return "You can place %d heroes now. The locked cards and heroes you found or bought in that world are yours now." \
				% RunState.board_limit(),
			"when": func(_s: Node) -> bool: return RunState.worlds_beaten() >= 1,
			"target": func(s: Node) -> Array:
				var found := _named(s, ["NewSlot"])
				return found if not found.is_empty() else _named(s, ["Cleared", "Title", "Gold"]).slice(0, 1)},
		{"id": &"e_end", "on": ["rewards", "shop"], "title": "That is all", "stop": true,
			"text": func(_s: Node) -> String: return "Spare cards are traded in the main menu, under Unlock cards. That ends the tutorial; your run goes on.",
			"when": func(_s: Node) -> bool: return RunState.worlds_beaten() >= 1,
			"target": func(s: Node) -> Array: return _named(s, ["ToShop", "Leave"])},
	]


# ---------------------------------------------------------------- rewards

static func _rewards() -> Array[Dictionary]:
	return [
		{"id": &"r_class", "on": ["rewards"], "title": "Fight class",
			"text": func(_s: Node) -> String: return "A faster win gives a better fight class (S, A, B or C), and a better class gives better rewards. Winning in few turns also pays extra gold.",
			"when": func(_s: Node) -> bool: return true,
			"target": func(s: Node) -> Array: return _named(s, ["RatingLine", "ChestClass", "Title"]).slice(0, 1),
			"avoid": func(s: Node) -> Array: return _named(s, ["Gains", "ToShop"])},
		{"id": &"r_take", "on": ["rewards"], "title": "Your reward",
			"text": func(_s: Node) -> String: return "Take what you like here, or pass.",
			"when": func(s: Node) -> bool: return _find_class(s, "FreeChoice") != null,
			"until": func(s: Node) -> bool: return _find_class(s, "FreeChoice") == null,
			"target": func(s: Node) -> Array:
				var choice := _find_class(s, "FreeChoice")
				return _named(choice, ["Title"])},
	]


# ---------------------------------------------------------------- shop

static func _shop() -> Array[Dictionary]:
	return [
		{"id": &"s_gold", "on": ["shop"], "title": "Gold",
			"text": func(_s: Node) -> String:
				var text := "Gold buys what is on the shelves. %s, after a won fight." % UiKit.interest_rule()
				if RunState.tutorial.gift > 0:
					text += " You were short today, so you got %d gold as a gift." % RunState.tutorial.gift
				return text,
			"when": func(_s: Node) -> bool: return true,
			"target": func(s: Node) -> Array: return _named(s, ["Gold", "Interest"])},
		{"id": &"s_hero", "on": ["shop"], "title": "A new hero", "do": true,
			"text": func(s: Node) -> String:
				var hero := CardDB.get_card(TutorialRun.SHOP_HERO)
				if _popup_of(s, hero.display_name) != null:
					return "Press Buy."
				return "Buy %s: click it, then Buy. It costs %d gold." % [hero.display_name, hero.get_shop_price()],
			"when": func(s: Node) -> bool: return not _owns_shop_hero() and _hero_slot(s) != null,
			"until": func(_s: Node) -> bool: return _owns_shop_hero(),
			"stuck": func(_s: Node) -> bool:
				var hero := CardDB.get_card(TutorialRun.SHOP_HERO)
				return RunState.gold < hero.get_shop_price() or not RunState.can_acquire(hero),
			"target": func(s: Node) -> Array:
				var popup := _popup_of(s, CardDB.get_card(TutorialRun.SHOP_HERO).display_name)
				return _named(popup, ["Buy"]) if popup != null else [_hero_slot(s)],
			"avoid": func(s: Node) -> Array:
				var popup := _popup_of(s, CardDB.get_card(TutorialRun.SHOP_HERO).display_name)
				return [] if popup == null else popup.get("_panels")},
		{"id": &"s_keep", "on": ["shop"], "title": "Keeping what you find",
			"text": func(_s: Node) -> String: return "A locked card or hero you find or buy is yours for good once you survive that world. A lost run unlocks nothing.",
			"when": func(_s: Node) -> bool: return true,
			"target": func(s: Node) -> Array: return _named(s, ["Section_heroes", "Section_cards"])},
		{"id": &"s_relic", "on": ["shop"], "title": "Relics",
			"text": func(_s: Node) -> String: return "Relics work for the whole run. This one has no element, so it is not tied to one.",
			"when": func(s: Node) -> bool: return _relic_slot(s) != null,
			"target": func(s: Node) -> Array: return [_relic_slot(s)]},
		{"id": &"s_extra", "on": ["shop"], "title": "Packs, reroll, lock",
			"text": func(_s: Node) -> String: return "A pack lets you pick one of several cards. Reroll brings new offers for gold. Lock keeps these offers for your next shop.",
			"when": func(_s: Node) -> bool: return true,
			"target": func(s: Node) -> Array: return _named(s, ["Section_pack", "Reroll", "Lock"])},
		{"id": &"s_spare", "on": ["shop"], "title": "Spares",
			"text": func(_s: Node) -> String: return "A hero or card you already own, taken again, becomes a spare when you survive the world. Under Unlock cards, trade %d spares for 1 new one, up to the highest rarity among them." \
				% CardFinds.TRADE_SIZE,
			"when": func(_s: Node) -> bool: return true,
			"target": func(s: Node) -> Array: return _named(s, ["Section_cards"])},
	]


# ---------------------------------------------------------------- finding things

static func _child(node: Node, child_name: String) -> Node:
	return null if node == null else node.find_child(child_name, true, false)


## The visible controls of these names.
static func _named(node: Node, names: Array) -> Array:
	var found := []
	for child_name: String in names:
		var control := _child(node, child_name) as Control
		if control != null and control.is_visible_in_tree():
			found.append(control)
	return found


static func _by_prefix(node: Node, prefix: String) -> Array:
	if node == null:
		return []
	return node.find_children(prefix + "*", "", true, false).filter(
		func(c: Node) -> bool: return c is Control and (c as Control).is_visible_in_tree())


static func _find_class(node: Node, type: String) -> Node:
	for child in node.get_children():
		if child.is_queued_for_deletion():
			continue
		var script := child.get_script() as Script
		if script != null and script.get_global_name() == type:
			return child
		var found := _find_class(child, type)
		if found != null:
			return found
	return null


## The words of the title of a popup, not the whole line they are centred in.
static func _title_of(screen: Node, popup: String) -> Array:
	var title := _child(_child(screen, popup), "Title") as Label
	if title == null:
		return []
	var width := title.get_minimum_size().x
	var area := title.get_global_rect()
	return [[title, Rect2(area.get_center().x - width / 2.0, area.position.y, width, area.size.y)]]


static func _pick_kind() -> StringName:
	return RunState.next_pick().get("kind", &"")


static func _next_node() -> MapNode:
	var options := RunState.available_nodes()
	return null if options.is_empty() else RunState.map[options[0]]


static func _max_level(screen: Node) -> int:
	if RunState.pending_level_ups.is_empty() or _find_class(screen, "LevelUpPicker") == null:
		return HeroMoveData.LEVELS
	return RunState.max_level_of((RunState.pending_level_ups[0]["card"] as CardInstance).data)


static func _on_field() -> Array:
	return RunState.heroes().filter(RunState.is_on_board)


static func _has_item() -> bool:
	return RunState.heroes().any(func(h: CardInstance) -> bool: return not h.items.is_empty())


static func _later_fight() -> bool:
	return RunState.act > 1 or RunState.current_node > 0


## [on the field, on the bench] that can be merged now, or [].
static func _merge_pair() -> Array:
	for keep: CardInstance in _on_field():
		for other in RunState.heroes():
			if not RunState.is_on_board(other) and RunState.can_merge_heroes(keep, other):
				return [keep, other]
	return []


static func _equipping(screen: Node) -> bool:
	return screen.get("_team").equipping()


## The cards of these heroes in the row under the field.
static func _row_cards(screen: Node, heroes: Array[CardInstance]) -> Array:
	var row: Control = screen.get("_team").row
	if not row.is_visible_in_tree():
		return []
	return _named(row, heroes.map(func(h: CardInstance) -> String: return "Hero_%d" % h.uid))


static func _field_rect(first_row: int) -> Rect2:
	var rect := Rect2(BoardView.cell_top(Vector2i(0, first_row)), Vector2.ZERO)
	for corner: Vector2i in [Vector2i(7, first_row), Vector2i(7, 10), Vector2i(0, 10)]:
		rect = rect.expand(BoardView.cell_top(corner))
	return rect


static func _own_half() -> Rect2:
	return _field_rect(5)


static func _field() -> Rect2:
	return _field_rect(0)


static func _planning(screen: Node) -> bool:
	var sim: BattleSim = screen.sim
	return sim != null and not screen.preparing() and sim.planning and not sim.finished and not screen.call("_busy")


static func _can_play_any(screen: Node) -> bool:
	return screen.hand.any(func(c: CardInstance) -> bool:
		return c.data.kind != CardData.Kind.CURSE and screen.sim.card_refusal(c) == "" \
			and screen.deck.cost_of(c) <= screen.energy)


static func _cards_of(screen: Node) -> Array:
	return screen.get("_hand_view").cards()


static func _enemies(screen: Node) -> Array:
	var tokens: Dictionary = screen.get("_tokens")
	var found := []
	for unit: BattleUnit in screen.sim.living(BattleSim.Team.ENEMY):
		if tokens.has(unit.id):
			var token: Control = tokens[unit.id]
			found.append([token, token.get_global_rect().grow_individual(0, PLAN_ROOM, 0, 0)])
	return found


static func _owns_shop_hero() -> bool:
	var hero := CardDB.get_card(TutorialRun.SHOP_HERO)
	return RunState.find_instance(hero) != null or RunState.reserve.has(hero)


static func _hero_slot(screen: Node) -> Control:
	var offers: Array = screen.get("_offers").get("heroes", [])
	var index := offers.find(CardDB.get_card(TutorialRun.SHOP_HERO))
	if index < 0 or screen.get("_sold").has("heroes%d" % index):
		return null
	return _child(screen, "Offer_heroes_%d" % index) as Control


static func _relic_slot(screen: Node) -> Control:
	var relics: Array = screen.get("_relics")
	for i in relics.size():
		if relics[i].id == RunState.tutorial.relic_id and not screen.get("_sold").has("relics%d" % i):
			return _child(screen, "Offer_relics_%d" % i) as Control
	return null


## The close-up of the offer with this name, or null.
static func _popup_of(screen: Node, title: String) -> Node:
	var popup := _find_class(screen, "OfferPopup")
	var label := _child(popup, "Title") as Label
	return popup if label != null and label.text == title else null
