class_name TutorialSteps
extends RefCounted
## The steps of the tutorial, in the order they are tried (TutorialGuide). A step:
## id, on (screens), title, text(screen), when(screen) -> bool, target(screen) -> Array of
## Control, Rect2 (global) or [Control, Rect2] (a part of that control). Optional: do (no Next button), stuck(screen) (a "do" step that can't
## be done gets Next), until(screen) (ends it), left (ends when this screen opens), stop (ends the
## tutorial), avoid(screen) (more the box should keep clear of), options(screen) (what the player
## chooses between: the box never lies over it, if needed as a low bar along an edge), small (a
## narrow box), repeat (never marked seen: it shows each time it fits; until(screen) is when it is
## done).
## Texts explain how things work and never what to build; numbers come from the game.

const SKILL_COUNT := 2
## Above an enemy token, where its plan stands.
const PLAN_ROOM := 44.0
## The bar with the buttons at the top.
const HEADER := Rect2(0, 0, 1280, 50)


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
			"alone": true},
		{"id": &"m_relic", "on": ["map"], "title": "Your start relic",
			"text": func(s: Node) -> String: return _relic_words(s),
			"when": func(s: Node) -> bool: return _child(s, "PickScreen") != null and _pick_kind() == &"relic",
			"until": func(_s: Node) -> bool: return _pick_kind() != &"relic",
			"target": func(s: Node) -> Array: return _relic_tiles(s),
			"options": func(s: Node) -> Array: return _relic_tiles(s)},
		{"id": &"m_level", "on": ["map", "shop", "rewards"], "title": "Hero levels",
			"text": func(s: Node) -> String: return "A hero learns something each level. PASSIVE always works. SKILL comes into your hand as a card when it is ready. CARD adds a card to your deck while the hero is with you. Level %d brings its ULTIMATE." \
				% _max_level(s),
			"when": func(s: Node) -> bool: return _find_class(s, "LevelUpPicker") != null,
			"until": func(s: Node) -> bool: return _find_class(s, "LevelUpPicker") == null,
			"target": func(s: Node) -> Array: return _level_options(s),
			"options": func(s: Node) -> Array: return _level_facts(s)},
		{"id": &"m_level_pick", "on": ["map", "shop", "rewards"], "title": "Choosing",
			"text": func(_s: Node) -> String: return "A PASSIVE works without you doing anything. A SKILL costs no energy but needs turns. A CARD shows its energy cost and can be played whenever you draw it. A CARD you skip does not come back.",
			"when": func(s: Node) -> bool: return _find_class(s, "LevelUpPicker") != null and _choosing_perk(),
			"until": func(s: Node) -> bool: return _find_class(s, "LevelUpPicker") == null,
			"target": func(s: Node) -> Array: return _level_options(s),
			"options": func(s: Node) -> Array: return _level_facts(s)},
		{"id": &"k_rounds", "on": ["map"], "title": "Two rounds",
			"text": func(_s: Node) -> String: return "This fight has 2 rounds. Beat all enemies of round 1 and the next ones come. There is no break: your HP, heroes and hand stay as they are.",
			"when": func(_s: Node) -> bool: return _next_node() != null and _next_node().opening != null,
			"target": func(s: Node) -> Array: return _named(s, ["Card_%d" % _next_node().index])},
		{"id": &"k_boss", "on": ["map"], "title": "The boss",
			"text": func(_s: Node) -> String: return "Each boss has one rule and some bans, shown here. A faster win, in turns and in time, gives a better chest.",
			"when": func(_s: Node) -> bool: return _next_node() != null and _next_node().type == MapNode.Type.BOSS,
			"target": func(s: Node) -> Array: return _named(s, ["Card_%d" % _next_node().index])},
		{"id": &"m_fight", "on": ["map"], "title": "Your next fight",
			"text": func(_s: Node) -> String: return "These are your next enemies. The top of the screen names the element most of them have.",
			"when": func(_s: Node) -> bool: return _first_fight(),
			"target": func(s: Node) -> Array: return _named(s, ["Card_%d" % _next_node().index]),
			"avoid": func(s: Node) -> Array: return _named(s, ["WorldElement", "ElementsButton"])},
		{"id": &"m_elements", "on": ["map"], "title": "Elements", "do": true,
			"text": func(_s: Node) -> String: return "Elements can be strong or weak against each other. Press Elements to see how.",
			"when": func(s: Node) -> bool: return _first_fight() and not _elements_open(s) \
				and not RunState.tutorial.has_seen(&"m_wheel"),
			"until": func(s: Node) -> bool: return _elements_open(s),
			"stuck": func(s: Node) -> bool: return _named(s, ["ElementsButton"]).is_empty(),
			"target": func(s: Node) -> Array:
				var button := _named(s, ["ElementsButton"])
				return button if not button.is_empty() else _named(s, ["Card_%d" % _next_node().index]),
			"avoid": func(s: Node) -> Array:
				return _named(s, ["WorldElement"]) + _named(_child(s, "Card_%d" % _next_node().index), ["Fight"])},
		{"id": &"m_wheel", "on": ["map"], "title": "Strong and weak",
			"text": func(_s: Node) -> String:
				var rules := RunState.rules
				var strong := ElementsView._number(rules.element_strong)
				return "An arrow points at the element that takes more: x%s damage. Against the arrow it is only x%s. Light and Dark hit each other for x%s." \
					% [strong, ElementsView._number(rules.element_weak), strong],
			"when": func(s: Node) -> bool: return _first_fight() and _elements_open(s),
			"until": func(s: Node) -> bool: return not _elements_open(s),
			"target": func(s: Node) -> Array: return _wheel(s),
			"avoid": func(s: Node) -> Array:
				return _named(_find_class(s, "TeamScreen"), ["Tab_3", "Combo", "Strength", "Close"])},
		{"id": &"m_close", "on": ["map"], "title": "Back to the map", "do": true,
			"text": func(_s: Node) -> String: return "Press Close, or Esc.",
			"when": func(s: Node) -> bool: return _first_fight() and RunState.tutorial.has_seen(&"m_wheel") \
				and _find_class(s, "TeamScreen") != null,
			"until": func(s: Node) -> bool: return _find_class(s, "TeamScreen") == null,
			"target": func(s: Node) -> Array: return _named(_find_class(s, "TeamScreen"), ["Close"])},
		{"id": &"m_go", "on": ["map"], "title": "Off you go", "do": true, "left": "battle",
			"text": func(_s: Node) -> String: return "Press Fight.",
			"when": func(_s: Node) -> bool: return _first_fight(),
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
				var details: Control = s.get("_team").details
				if details.is_visible_in_tree():
					return [details]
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
		{"id": &"p_merge", "on": ["battle"], "title": "Merging", "do": true,
			"text": func(s: Node) -> String: return _merge_words(s),
			"when": func(s: Node) -> bool: return s.preparing() and RunState.tutorial.must_merge(RunState),
			"until": func(_s: Node) -> bool: return not RunState.tutorial.must_merge(RunState),
			"target": func(s: Node) -> Array:
				var popup := _find_class(s, "MergePopup")
				return _named(popup, ["Confirm"]) if popup != null else _merge_spots(s),
			"options": func(s: Node) -> Array:
				var popup := _find_class(s, "MergePopup")
				return _merge_popup_parts(popup) if popup != null \
					else _merge_spots(s) + [s.get("_hint")]}, # Where a refused start says why.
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
			"text": func(s: Node) -> String: return "Cards cost energy; you get %d each turn and unused energy is lost. Unplayed cards stay in your hand. Click a card to pick it up, then click the field, or drag it there. Right click puts it back. With only one target it plays at once." \
				% s.deck.energy_per_hand,
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.cards_played == 0 and not s.hand.is_empty(),
			"until": func(s: Node) -> bool: return s.sim != null and s.sim.cards_played > 0,
			"stuck": func(s: Node) -> bool: return s.sim.turn > 2 or not _can_play_any(s),
			"target": func(s: Node) -> Array: return _cards_of(s) + [s.get("_meter")],
			"avoid": func(_s: Node) -> Array: return [_field()]},
		{"id": &"f_david", "on": ["battle"], "title": "Cards for you",
			"text": func(s: Node) -> String: return "%s can also go on %s: when he lights up, click him or drop it on him." \
				% ["It" if _david_card(s) == null else _david_card(s).data.display_name, PlayerClassData.you_name()],
			"when": func(s: Node) -> bool: return _david_card(s) != null,
			"until": func(s: Node) -> bool: return _planning(s) and not s.hand.any(
				func(c: CardInstance) -> bool: return DavidTarget.takes(c.data)),
			"target": func(s: Node) -> Array: return [s.get("_portrait")] + ([] if _david_card(s) == null \
				else [s.get("_hand_view").card_of(_david_card(s))]),
			"avoid": func(s: Node) -> Array: return [_field(), HEADER, s.get("_foe_list"), s.get("_mult_view")] + _cards_of(s),
			"options": func(s: Node) -> Array: return _cards_of(s) + [HEADER]},
		{"id": &"f_plans", "on": ["battle"], "title": "Enemy plans",
			"text": func(_s: Node) -> String: return "The list at the left and the icons over the enemies show what they will do this turn. An enemy tagged %s goes for you. At 0 HP your run is over. Click an enemy to read it." % PlayerClassData.you_name(),
			"when": func(s: Node) -> bool: return _planning(s),
			"target": func(s: Node) -> Array: return _enemies(s)},
		{"id": &"f_recipe", "on": ["battle"], "title": "Recipes", "do": true,
			"text": func(s: Node) -> String: return "Drag %s into this slot. It is free, one card per turn, and stays until you brew, even after the fight. %d cards make a Detonate; elements and order decide the recipe." \
				% [_recipe_card(s).data.display_name if _recipe_card(s) != null else "a card", RecipeRules.SIZE],
			"when": func(s: Node) -> bool: return _recipe_card(s) != null and s.sim.recipes.slot.is_empty(),
			"until": func(s: Node) -> bool: return s.sim != null and not s.sim.recipes.slot.is_empty(),
			"target": func(s: Node) -> Array: return _recipe_spots(s),
			"avoid": func(s: Node) -> Array: return [_field(), HEADER] + _cards_of(s)},
		{"id": &"f_end", "on": ["battle"], "title": "End turn", "do": true,
			"text": func(_s: Node) -> String: return "Press End turn, or Space. Then everyone fights by itself for one turn, and you plan again.",
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.turn == 1,
			"until": func(s: Node) -> bool: return s.sim != null and s.sim.turn >= 2,
			"target": func(s: Node) -> Array: return [s.get("_turn").button],
			"avoid": func(_s: Node) -> Array: return [_field()]},
		{"id": &"f_skills", "on": ["battle"], "title": "Your own skills",
			"text": func(_s: Node) -> String: return "Your two skills, keys Q and W. They cost no energy. Your signature takes turns to get ready again; your ultimate's meter fills as you fight.",
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.turn >= 2 and s.sim.player_skills.size() >= SKILL_COUNT,
			"target": func(s: Node) -> Array:
				return s.get("_player_tiles").get_children().filter(func(c: Node) -> bool: return c is Button)},
		{"id": &"f_mult", "on": ["battle"], "title": "Mult",
			"text": func(_s: Node) -> String: return "Mult multiplies all your side's damage. A Chain card with the last card's element, or its opposite, raises it; another element breaks it. A Bridge never breaks and lets any element follow. A Detonate uses the Mult, then resets it.",
			"when": func(s: Node) -> bool: return _planning(s) and s.sim.turn >= 2,
			"target": func(s: Node) -> Array: return [s.get("_mult_view")]},
		{"id": &"f_defence", "on": ["battle"], "title": "Block and Shield",
			"text": func(_s: Node) -> String: return "Block: %s\nShield: %s" % [Terms.text_of("Block"), Terms.text_of("Shield")],
			"when": func(s: Node) -> bool: return _planning(s),
			"target": func(s: Node) -> Array: return [s.get("_you_bar")]},
		{"id": &"f_brew", "on": ["battle"], "title": "Brew", "do": true,
			"text": func(_s: Node) -> String: return "The slot is full. Press Brew: this %s is what you saved it for." \
				% ("boss" if _node_type() == MapNode.Type.BOSS else "Epic"),
			"when": func(s: Node) -> bool: return _slot_full(s) and _brew_time(s),
			"until": func(s: Node) -> bool: return s.sim != null and s.sim.recipes != null and s.get("_slot") != null \
				and s.sim.recipes.can_change() and not s.sim.recipes.is_full(),
			"stuck": func(s: Node) -> bool: return _named(s.get("_slot"), ["Brew"]).is_empty(),
			"target": func(s: Node) -> Array: return [s.get("_slot")]},
		{"id": &"f_full", "on": ["battle"], "title": "A full slot",
			"text": func(_s: Node) -> String: return "The slot is full and stays full. It can wait for %s." \
				% ("round 2" if _node_type() == MapNode.Type.ELITE else "the Epic"),
			"when": func(s: Node) -> bool: return _slot_full(s) and not _brew_time(s) \
				and RunState.tutorial.fixes(RunState),
			"target": func(s: Node) -> Array: return [s.get("_slot")]},
		{"id": &"f_wisphalo", "on": ["battle"], "title": "WISPHALO",
			"text": func(_s: Node) -> String: return "WISPHALO ends long fights: from turn %d of a round everyone, you too, loses a bigger share of HP at the end of each turn. Bosses lose half." \
				% RunState.rules.world_end_turn,
			"when": func(s: Node) -> bool: return _planning(s) \
				and (s.get("_turn").find_child("Whose", true, false) as Label).text.begins_with("WISPHALO"),
			"target": func(s: Node) -> Array: return [s.get("_turn")]},
		{"id": &"f_slot", "on": ["battle"], "title": "Recipe slot", "do": true, "small": true, "repeat": true,
			"text": func(s: Node) -> String: return "" if _recipe_card(s) == null \
				else "Put %s in the slot." % _recipe_card(s).data.display_name,
			"when": func(s: Node) -> bool: return _recipe_card(s) != null and RunState.tutorial.has_seen(&"f_recipe"),
			"until": func(s: Node) -> bool: return s.sim != null and (s.sim.recipes.slot_wait() or s.sim.recipes.is_full()),
			"target": func(s: Node) -> Array: return _recipe_spots(s),
			"avoid": func(s: Node) -> Array: return [_field(), HEADER] + _cards_of(s)},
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
			"target": func(s: Node) -> Array: return _named(s, ["ToShop", "Leave"]),
			"avoid": func(s: Node) -> Array: return _named(s, ["RatingLine", "ChestClass", "Title"])},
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
			"text": func(s: Node) -> String:
				var choice := _find_class(s, "FreeChoice") as FreeChoice
				if choice != null and choice.offer["kind"] == &"card":
					return "\"New\" adds a card, \"Lv 1 > 2\" makes all your copies stronger. A bigger deck means each card comes by less often. You may take nothing."
				return "Read what each one does and compare it with your team and deck. You may take nothing.",
			"when": func(s: Node) -> bool: return _find_class(s, "FreeChoice") != null,
			"until": func(s: Node) -> bool: return _find_class(s, "FreeChoice") == null,
			"target": func(s: Node) -> Array: return _reward_tiles(s),
			"options": func(s: Node) -> Array:
				return _reward_tiles(s) + _named(_find_class(s, "FreeChoice"), ["Title", "CloseChoice"])},
		{"id": &"e_raise", "on": ["rewards"], "title": "A free level",
			"text": func(_s: Node) -> String: return "One free level: for a card (all your copies) or a hero, who gets a new choice. Or skip it for %d gold." \
				% RunState.rules.card_raise_skip_gold,
			"when": func(s: Node) -> bool: return _child(s, "CardRaise") != null,
			"until": func(s: Node) -> bool: return _child(s, "CardRaise") == null,
			"target": func(s: Node) -> Array: return _scrolls(_child(s, "CardRaise")),
			"options": func(s: Node) -> Array:
				return _scrolls(_child(s, "CardRaise")) + _named(_child(s, "CardRaise"), ["CloseDeck"])},
	]


# ---------------------------------------------------------------- shop

static func _shop() -> Array[Dictionary]:
	return [
		{"id": &"s_gold", "on": ["shop"], "title": "Gold",
			"text": func(_s: Node) -> String:
				var text := "Gold buys what is on the shelves. %s, after a won fight." % UiKit.interest_rule()
				if RunState.tutorial.gift > 0:
					text += " You were short, so you got %d gold: enough for what you must buy." % RunState.tutorial.gift
				return text,
			"when": func(_s: Node) -> bool: return _first_shop(),
			"target": func(s: Node) -> Array: return _named(s, ["Gold", "Interest"])},
		{"id": &"s_hero", "on": ["shop"], "title": "A new hero", "do": true,
			"text": func(s: Node) -> String:
				var hero := CardDB.get_card(TutorialRun.SHOP_HERO)
				if _popup_of(s, hero.display_name) != null:
					return "Press Buy."
				return "Buy %s: click it, then Buy. It costs %d gold." % [hero.display_name, hero.get_shop_price()],
			"when": func(s: Node) -> bool: return _first_shop() and not _owns_shop_hero() and _hero_slot(s) != null,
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
			"when": func(_s: Node) -> bool: return _first_shop(),
			"target": func(s: Node) -> Array: return _named(s, ["Section_heroes", "Section_cards"])},
		{"id": &"s_choose", "on": ["shop"], "title": "Choosing what to buy",
			"text": func(_s: Node) -> String: return "You can't buy everything. A hero fights every turn (field places: %d, others go to the bench), a card needs energy, a relic always works, and gold you keep earns interest." \
				% RunState.board_limit(),
			"when": func(_s: Node) -> bool: return _first_shop(),
			"target": func(s: Node) -> Array: return _named(s, ["Gold"]),
			"options": func(s: Node) -> Array:
				return _by_prefix(s, "Offer_") + _by_prefix(s, "Pack_") \
					+ _named(s, ["Service", "Reroll", "Lock", "Leave", "BanBreaker", "SwapBoss"])},
		{"id": &"s_relic", "on": ["shop"], "title": "Relics",
			"text": func(_s: Node) -> String: return "Relics work for the whole run. This one has no element, so it is not tied to one.",
			"when": func(s: Node) -> bool: return _first_shop() and _relic_slot(s) != null,
			"target": func(s: Node) -> Array: return [_relic_slot(s)]},
		{"id": &"s_extra", "on": ["shop"], "title": "Packs, reroll, lock",
			"text": func(_s: Node) -> String: return "A pack lets you pick one of several cards. Reroll brings new offers for gold. Lock keeps these offers for your next shop.",
			"when": func(_s: Node) -> bool: return _first_shop(),
			"target": func(s: Node) -> Array: return _named(s, ["Section_pack", "Reroll", "Lock"])},
		{"id": &"s_spare", "on": ["shop"], "title": "Spares",
			"text": func(_s: Node) -> String: return "A hero or card you already own, taken again, becomes a spare when you survive the world. Under Unlock cards, trade %d spares for 1 new one, up to the highest rarity among them." \
				% CardFinds.TRADE_SIZE,
			"when": func(_s: Node) -> bool: return _first_shop(),
			"target": func(s: Node) -> Array: return _named(s, ["Section_cards"])},
		{"id": &"s2_hero", "on": ["shop"], "title": "Level up", "do": true, "small": true,
			"text": func(s: Node) -> String:
				var card := _required_card()
				if card == null:
					return ""
				return "Press Buy." if _popup_of(s, card.display_name) != null \
					else "Buy %s again: that makes level 2." % card.display_name,
			"when": func(s: Node) -> bool: return _second_shop() and not _required_spot(s, _required_card()).is_empty(),
			"until": func(_s: Node) -> bool: return _required_card() == null,
			"target": func(s: Node) -> Array: return _required_spot(s, _required_card()),
			"avoid": func(s: Node) -> Array: return _popup_panels(s)},
		{"id": &"s2_relic", "on": ["shop"], "title": "A relic", "do": true, "small": true,
			"text": func(s: Node) -> String:
				var relic := _required_relic()
				if relic == null:
					return ""
				return "Press Buy." if _popup_of(s, relic.display_name) != null else "Buy %s." % relic.display_name,
			"when": func(s: Node) -> bool: return _second_shop() and not _required_spot(s, _required_relic()).is_empty(),
			"until": func(_s: Node) -> bool: return _required_relic() == null,
			"target": func(s: Node) -> Array: return _required_spot(s, _required_relic()),
			"avoid": func(s: Node) -> Array: return _popup_panels(s)},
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


static func _pick_kind() -> StringName:
	return RunState.next_pick().get("kind", &"")


static func _relic_tiles(screen: Node) -> Array:
	return _by_prefix(_child(screen, "PickScreen"), "Pick_")


## How to weigh a start relic, with what the deck holds now.
static func _relic_words(screen: Node) -> String:
	var text := "A relic works the whole run: read what it asks for and see if your deck does that. %s One click takes it." % _deck_elements()
	var pick := RunState.next_pick()
	if pick.get("options", []).any(func(r: RelicData) -> bool: return not RunState.start_relic_cards(r).is_empty()):
		text += " An element relic brings cards of its element."
	var popup := _child(screen, "PickScreen")
	var left := RunState.start_relic_rerolls_left()
	if popup != null and left > 0:
		text += " Reroll shows other relics, %d more time%s." % [left, "" if left == 1 else "s"]
	return text


## "Your deck: 4 Fire, 2 Water, 5 without element."
static func _deck_elements() -> String:
	var counts := {}
	for card in RunState.draw_pile():
		counts[card.data.element] = int(counts.get(card.data.element, 0)) + 1
	var parts: Array[String] = []
	for element in range(1, CardData.Element.size()):
		if counts.has(element):
			parts.append("%d %s" % [counts[element], CardData.element_name(element as CardData.Element)])
	if counts.has(CardData.Element.NEUTRAL):
		parts.append("%d without element" % counts[CardData.Element.NEUTRAL])
	return "Your deck: %s." % ", ".join(parts)


static func _level_options(screen: Node) -> Array:
	return _by_prefix(_find_class(screen, "LevelUpPicker"), "Option_")


## The choices and the hero they are for.
static func _level_facts(screen: Node) -> Array:
	var picker := _find_class(screen, "LevelUpPicker")
	var facts := _level_options(screen) + _named(picker, ["Hero", "Stats"])
	for stats: Control in _named(picker, ["Stats"]):
		facts.append(stats.get_parent().get_child(0)) # The heading above it.
	return facts


## The level-up on screen offers PASSIVE, SKILL and CARD.
static func _choosing_perk() -> bool:
	if RunState.pending_level_ups.is_empty():
		return false
	var entry: Dictionary = RunState.pending_level_ups[0]
	return entry.has("options") and not entry.has("drop") and not entry.has("replace_with") \
		and (entry["card"] as CardInstance).uses_kit()


static func _first_fight() -> bool:
	return RunState.act == 1 and RunState.current_node < 0 and _next_node() != null


static func _elements_open(screen: Node) -> bool:
	var team := _find_class(screen, "TeamScreen") as TeamScreen
	return team != null and team.tab == TeamScreen.Tab.ELEMENTS


## One frame around the wheel and its names.
static func _wheel(screen: Node) -> Array:
	var nodes := _by_prefix(_find_class(screen, "TeamScreen"), "Element_")
	if nodes.is_empty():
		return []
	var area := (nodes[0] as Control).get_global_rect()
	for node: Control in nodes:
		area = area.merge(node.get_global_rect())
	return [[nodes[0], area.grow_individual(16, 34, 16, 30)]]


static func _reward_tiles(screen: Node) -> Array:
	var choice := _find_class(screen, "FreeChoice")
	return _by_prefix(choice, "Reward_") + _by_prefix(choice, "Relic_") + _by_prefix(choice, "Totem_")


## The list of cards of a DeckPicker.
static func _scrolls(picker: Node) -> Array:
	if picker == null:
		return []
	return picker.find_children("*", "ScrollContainer", true, false).slice(0, 1)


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


## A card in the hand that can be played on David now, or null.
static func _david_card(screen: Node) -> CardInstance:
	if not _planning(screen):
		return null
	for card: CardInstance in screen.hand:
		if DavidTarget.can(screen.sim, card) and screen.deck.cost_of(card) <= screen.energy:
			return card
	return null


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


static func _node_type() -> int:
	return -1 if RunState.current_node < 0 else RunState.map[RunState.current_node].type


static func _first_shop() -> bool:
	return RunState.act == 1 and RunState.current_node == 0


static func _second_shop() -> bool:
	return RunState.act == 1 and RunState.current_node == 1


## The hero the shop asks for now, or null.
static func _required_card() -> CardData:
	for thing in RunState.tutorial.required(RunState):
		if thing is CardData:
			return thing
	return null


static func _required_relic() -> RelicData:
	for thing in RunState.tutorial.required(RunState):
		if thing is RelicData:
			return thing
	return null


## Its tile on the shelf, or the Buy button once the close-up is open.
static func _required_spot(screen: Node, thing: Resource) -> Array:
	if thing == null:
		return []
	var popup := _popup_of(screen, String(thing.get("display_name")))
	if popup != null:
		return _named(popup, ["Buy"])
	var key := "relics" if thing is RelicData else "heroes"
	var offers: Array = screen.get("_relics") if thing is RelicData else screen.get("_offers").get("heroes", [])
	for i in offers.size():
		if offers[i] == thing and not screen.get("_sold").has(key + str(i)):
			return _named(screen, ["Offer_%s_%d" % [key, i]])
	return []


static func _popup_panels(screen: Node) -> Array:
	var popup := _find_class(screen, "OfferPopup")
	return [] if popup == null else popup.get("_panels")


## The card for the recipe slot now (TutorialRun), or null.
static func _recipe_card(screen: Node) -> CardInstance:
	if not _planning(screen) or screen.get("_slot") == null or not RunState.tutorial.fixes(RunState):
		return null
	var hand: Array[CardInstance] = []
	for card: CardInstance in screen.hand:
		if not screen.deck.kept.has(card):
			hand.append(card)
	return RunState.tutorial.recipe_card(screen.sim, hand)


## That card in the hand, and the slot.
static func _recipe_spots(screen: Node) -> Array:
	var card := _recipe_card(screen)
	if card == null:
		return []
	var view: Control = screen.get("_hand_view").card_of(card)
	return [screen.get("_slot")] if view == null else [view, screen.get("_slot")]


static func _slot_full(screen: Node) -> bool:
	return _planning(screen) and screen.get("_slot") != null and screen.sim.recipes.is_full()


## The fight the slot was saved for: round 2 of the Epic, or the boss.
static func _brew_time(screen: Node) -> bool:
	if not RunState.tutorial.fixes(RunState):
		return false
	return _node_type() == MapNode.Type.BOSS or (_node_type() == MapNode.Type.ELITE and screen.sim.round >= 2)


## Where the two heroes to merge are: their cell on the field, else their card under it.
static func _merge_spots(screen: Node) -> Array:
	var spots := []
	for hero: CardInstance in RunState.tutorial.merge_pair(RunState):
		if RunState.is_on_board(hero):
			var cell := RunState.hero_cell(hero)
			spots.append(Rect2(BoardView.cell_center(cell) - Vector2(36, 76) * BoardView.CAMERA,
				Vector2(72, 92) * BoardView.CAMERA))
		else:
			var cards := _row_cards(screen, [hero] as Array[CardInstance])
			if cards.is_empty():
				var equip: Node = screen.get("_team").equip_screen
				cards = _named(equip, ["Hero_%d" % hero.uid]) if _equipping(screen) else [screen.get("_bench_places")]
			spots.append_array(cards)
	return spots


static func _merge_words(screen: Node) -> String:
	if _find_class(screen, "MergePopup") != null:
		return "Pick what your new hero keeps, then press Merge. It can't be undone."
	var pair := RunState.tutorial.merge_pair(RunState)
	if pair.is_empty():
		return ""
	var moved: CardInstance = pair[0]
	var target: CardInstance = pair[1]
	if RunState.is_on_board(moved) and not RunState.is_on_board(target):
		moved = pair[1]
		target = pair[0]
	return "Drag %s onto %s. They become one hero with the skills of both, and that frees a place. You can't start before you merge." \
		% [moved.data.display_name, target.data.display_name]


## The panel of the merge popup.
static func _merge_popup_parts(popup: Node) -> Array:
	return popup.find_children("*", "PanelContainer", true, false).slice(0, 1)
