extends RefCounted
## BUILD=<style> of runs.gd: builds a deck for the style as the deck helper offers it and makes every choice
## of the run for it. Scores go by element, rarity, what you own and what the card is, never by card id.
## Loaded at runtime, so autoloads come in through setup() instead of by name.

const ELEMENT_STYLES := {"water": 1, "earth": 2, "fire": 3, "dark": 4, "light": 5, "lightning": 6}
const OTHER_STYLES: Array[String] = ["duo", "mixed", "heroes", "spells", "gold", "merge"]
const PAYOFF := 100.0 ## burn: the card that hits by the Burn on the target goes before everything.
const BURNS := 8.0 ## burn: added to a card that lays or grows Burn.
const BURN_HIGH := 14 ## burn: this much on a target is worth the payoff without a kill (two points of Fan the Flames).
const WASTE := 0.25 ## burn: an enemy under this share of its HP is not worth the payoff, unless that ends the fight.
const HITS := 4 ## Damage cards among the picked starter cards, while the elements have them.
const BUY := 5.0 ## A shop offer scoring this much fits the style.
const SPARE := 3.0 ## With gold left over, the next best general offer from this score.
const SMALL_DECK := 17 ## From this many spells on a new one has to be much better: a thin deck draws what counts.
const CLEARLY := 1.5 ## A bench money perk keeps a hero off the field unless it is 2 levels above the next.
const HOLD := 150 ## Gold the gold style keeps while something of its team pays by the gold held.
const LAST_FLOORS := 3 ## The shops this close to the final boss spend that down again.

var run: Node
var db: Node
var save: Node
var style := ""
var elements: Array[int] = [] ## What the style plays; empty = any.
var strict := false ## An element build: other elements are a bad fit.
var final_hp := -1 ## HP at the start of the final boss, -1 = not reached.
var final_left := -1
var earned := 0
var lost := "-" ## World, kind of fight and turns of the lost fight.
var services := 0


func setup(p_run: Node, p_db: Node, p_save: Node, p_style: String) -> bool:
	run = p_run
	db = p_db
	save = p_save
	style = p_style
	return ELEMENT_STYLES.has(style) or style == "burn" or style in OTHER_STYLES


# ---------------------------------------------------------------- deck

## The deck of this seed, as the deck helper builds it: own cards, 1 hero, 1 item, starter cards.
func deck(player: PlayerClassData, run_seed: int) -> Array[CardData]:
	final_hp = -1
	final_left = -1
	earned = 0
	lost = "-"
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("deck %d" % run_seed)
	strict = ELEMENT_STYLES.has(style) or style in ["duo", "burn"]
	elements.clear()
	var all := [1, 2, 3, 4, 5, 6]
	if style == "burn":
		elements.append(CardData.Element.FIRE)
	elif ELEMENT_STYLES.has(style):
		elements.append(ELEMENT_STYLES[style])
	elif style != "mixed":
		for i in (2 if style == "duo" else 1):
			elements.append(all.pop_at(dice.randi_range(0, all.size() - 1)))

	var made: Array[CardData] = []
	made.assign(player.own_cards)
	var heroes: Array = DeckHelper.heroes(player)
	var liked: Array = heroes.filter(func(c): return elements.is_empty() or _element(c) in elements)
	if style == "burn" and liked.any(burns):
		liked = liked.filter(burns)
	var hero: CardData = _any(liked, heroes, dice)
	var suited: Array = DeckHelper.items(player, hero, true)
	if suited.is_empty():
		suited = DeckHelper.items(player, hero, false)
	liked = suited.filter(func(c): return elements.is_empty() or c.element in elements)
	if style == "burn" and liked.any(burns):
		liked = liked.filter(burns)
	var item: CardData = _any(liked, suited, dice)

	var wanted: Array[CardData.Element] = []
	for e: int in (elements if not elements.is_empty() else all):
		wanted.append(e as CardData.Element)
	var pool: Array = DeckHelper.cards(player, wanted)
	var low := [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON]
	var cheap: Array = pool.filter(func(c): return c.rarity in low)
	var slots := DeckHelper.slots(player)
	var picked: Array[CardData] = []
	var rare: Array = pool.filter(func(c: CardData) -> bool:
		return c.rarity == CardData.Rarity.RARE and c.combo_type == CardData.ComboType.DETONATE)
	if style == "burn": # Its payoff and then every Burn card up to Rare, as many copies as a deck may hold.
		var open: Array = _shuffled(pool.filter(func(c: CardData) -> bool: return c.rarity in low + [CardData.Rarity.RARE]), dice)
		_take(picked, open.filter(is_payoff), 1, player)
		var appliers: Array = open.filter(burns)
		_take(picked, appliers + appliers, slots - picked.size(), player)
	elif not rare.is_empty():
		picked.append(rare[dice.randi_range(0, rare.size() - 1)])
	var twice := _shuffled(cheap + cheap, dice)
	if style == "gold": # The cards that pay, first.
		twice = twice.filter(_golden) + twice.filter(func(c): return not _golden(c))
		_take(picked, twice.filter(_golden), 2, player)
	_take(picked, twice.filter(_hits), HITS - picked.filter(_hits).size(), player)
	_take(picked, twice, slots - picked.size(), player)
	made.append_array(picked)
	made.append(hero)
	made.append(item)
	var problem: String = db.library.validate_deck(made, player)
	if problem != "":
		push_error("BUILD=%s seed %d: %s" % [style, run_seed, problem])
	return made


func _any(list: Array, fallback: Array, dice: RandomNumberGenerator) -> CardData:
	var from: Array = fallback if list.is_empty() else list
	return from[dice.randi_range(0, from.size() - 1)]


func _shuffled(list: Array, dice: RandomNumberGenerator) -> Array:
	var left := list.duplicate()
	for i in range(left.size() - 1, 0, -1):
		var j := dice.randi_range(0, i)
		var swap: Variant = left[i]
		left[i] = left[j]
		left[j] = swap
	return left


## Adds up to `count` cards of `pool` in order, 2 copies of a card at most.
func _take(into: Array[CardData], pool: Array, count: int, player: PlayerClassData) -> void:
	var added := 0
	for c: CardData in pool:
		if added < count and into.count(c) < mini(2, db.library.max_copies(c, player)):
			into.append(c)
			added += 1


func _hits(c: CardData) -> bool:
	return c.effects.any(func(e: Effect) -> bool: return e is DamageEffect)


func _golden(c: CardData) -> bool:
	return c.gold_on_kill > 0 or c.gold_in_recipe > 0


func _element(c: CardData) -> int:
	return c.unit.element if c.kind == CardData.Kind.HERO and c.unit != null else c.element


# ---------------------------------------------------------------- burn

## The payoff: damage that counts the Burn on the target.
func is_payoff(c: CardData) -> bool:
	return c.effects.any(func(e: Effect) -> bool: return e is CountDamageEffect and e.count == FightCounts.Kind.BURN)


## Lays Burn on enemies or grows it: a card, its gear, or a hero by its hits and skill.
func burns(c: CardData) -> bool:
	var all: Array = c.effects + c.linger_effects + c.item_on_hit_effects
	if c.kind == CardData.Kind.HERO and c.unit != null:
		all += c.unit.on_hit_effects + c.unit.ability_effects
	return all.any(_burn_effect)


func _burn_effect(e: Effect) -> bool:
	return (e is ApplyStatusEffect or e is MultiplyStatusEffect) and e.status == BattleUnit.Status.BURN \
			and e.targets_enemies()


## The highest level of a payoff in the deck, 0 without one.
func payoff_level() -> int:
	return run.deck.filter(func(c): return is_payoff(c.data)).reduce(func(top, c): return maxi(top, c.level), 0)


## PAYOFF_LEVEL=<n>: the payoff is at least this level for the final boss, with the perks of those levels.
func boost() -> void:
	var want := mini(int(OS.get_environment("PAYOFF_LEVEL")), run.rules.max_level)
	if style != "burn":
		return
	for c: CardInstance in run.deck.duplicate():
		while is_payoff(c.data) and c.level < want:
			var before: int = c.level
			run.upgrade_spell(c.data)
			level_ups()
			if c.level == before:
				break


## The cards of `hand` without the payoff: it is kept until burn_card() calls it.
func without_payoff(hand: Array) -> Array[CardInstance]:
	var rest: Array[CardInstance] = []
	rest.assign(hand if style != "burn" else hand.filter(func(c): return not is_payoff(c.data)))
	return rest


## What the burn style plays now: the payoff when it is worth it, else a card that lays Burn; null = neither.
func burn_card(sim: BattleSim, deck: FightDeck) -> CardInstance:
	if style != "burn":
		return null
	var playable: Array = deck.hand.filter(func(c): return c.data.is_castable() and deck.cost_of(c) <= deck.energy and deck.refusal(c) == "")
	var applier: CardInstance = null
	var best := []
	for c: CardInstance in playable:
		if is_payoff(c.data) or not burns(c.data):
			continue
		# One that lays Burn before one that only grows it, then by what the order gives.
		var rank := [int(c.data.effects.any(func(e): return e is ApplyStatusEffect)), BattleBot.worth(sim, c.data.combo_type, sim.outlook(c))]
		if applier == null or rank > best:
			applier = c
			best = rank
	for c: CardInstance in playable:
		if not is_payoff(c.data):
			continue
		var why := _ready(sim, c)
		# A kill or the last chance goes at once; high Burn waits while the next Burn card leaves energy for it.
		if why == 2 or (why == 1 and (applier == null or deck.cost_of(applier) + deck.cost_of(c) > deck.energy)):
			return c
	return applier


## 0 = keep it, 1 = the Burn is high, 2 = it kills, or there is no later.
func _ready(sim: BattleSim, card: CardInstance) -> int:
	var seen := DamagePreview.card(sim, card)
	var foes := sim.living(BattleSim.Team.ENEMY)
	if seen.is_empty() or foes.is_empty():
		return 0
	if foes.all(func(u): return seen.get(u.id, {}).get("kills", false)):
		return 2
	if sim.turn >= run.rules.world_end_turn or EnemyPlans.on_you(EnemyPlans.all(sim), sim)["deadly"]:
		return 2
	var high := false
	var toughest: int = foes.reduce(func(top, u): return maxi(top, u.max_hp), 0)
	var boss: bool = run.current_encounter().kind == EncounterData.Kind.BOSS
	for u: BattleUnit in foes:
		if not seen.has(u.id) or u.hp < u.max_hp * WASTE or (boss and u.max_hp < toughest): # A boss fight saves it for the boss.
			continue
		if seen[u.id]["kills"]:
			return 2
		high = high or u.get_status(BattleUnit.Status.BURN) >= BURN_HIGH
	return 1 if high else 0


# ---------------------------------------------------------------- scores

## 1 = plays it, 0 = neutral or no element of its own, -1 = another element.
func _fit(element: int) -> int:
	if elements.is_empty() or element == CardData.Element.NEUTRAL:
		return 0
	return 1 if element in elements else -1


func _known(c: CardData) -> bool:
	return run.find_instance(c) != null


func score(c: CardData) -> float:
	if not run.can_acquire(c):
		return -100.0
	var rank: float = RunOffers.rarity_rank(c.rarity)
	var known := 1.0 if _known(c) else 0.0
	var fit := float(_fit(_element(c)))
	var value := 0.0
	if c.kind == CardData.Kind.HERO:
		# A place on the field beats everything; one more now or after the next boss.
		var owned: int = run.heroes().size()
		var room := 0.0
		if owned < run.board_limit():
			room = 16.0
		elif owned < 3:
			room = 11.0
		value = rank + 5.0 * known + room + (2.0 if strict else 1.0) * fit
		if style == "gold" and owned >= run.board_limit() and owned < run.roster_limit() and known == 0.0 \
				and c.rarity in [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON]:
			value += 10.0 # A cheap one for a bench place.
		match style:
			"heroes": value += 8.0
			"spells": value = 4.0 * known # Never pays for a hero; the free picks level up the one it has.
			"merge":
				if _pairs_up(c):
					value += 8.0
	elif c.is_gear():
		var free: bool = run.heroes().any(func(h): return h.has_free_item_slot())
		value = rank + 4.0 * known + (4.0 if free else 0.0) + (3.0 if strict else 1.0) * fit
		match style:
			"heroes": value += 6.0
			"spells": value -= 3.0
	else:
		if strict:
			value = 2.0 + rank + 3.0 * known + (4.0 if fit > 0.0 else (1.0 if fit == 0.0 else -3.0))
		else:
			value = 2.0 + rank + 3.0 * known + 2.0 * fit
		match style:
			"mixed": value = 4.0 + 2.0 * rank + 3.0 * known
			"heroes": value = 2.0 + rank + known if known > 0.0 else 0.0
			"spells": value += 3.0 + 2.0 * known - (0.0 if known > 0.0 else 3.0)
			"gold": value = 2.0 + 2.0 * rank + 3.0 * known + fit
		if known == 0.0:
			value -= maxf(run.deck.filter(func(k): return k.data.is_castable()).size() - SMALL_DECK + 1.0, 0.0) * 2.0
	if style == "gold" and _golden(c):
		value += 20.0
	if style == "burn":
		if is_payoff(c):
			return value + PAYOFF
		if burns(c):
			value += BURNS
	return value


## A hero of the other kind (Nature or Mech) than one that still waits to be merged.
func _pairs_up(c: CardData) -> bool:
	if _known(c):
		return false
	var origin: int = run.offered_origin(c)
	var count := [0, 0, 0, 0]
	for hero in run.heroes():
		count[hero.origin] += 1
	var other := CardInstance.Origin.MECH if origin == CardInstance.Origin.NATURE else CardInstance.Origin.NATURE
	return count[other] > count[origin]


func _relic_elements(relic: RelicData) -> Array[int]:
	var found: Array[int] = []
	for effect in relic.effects:
		if effect is RuleRelicEffect:
			for need: String in effect.needs.split("|", false):
				if need.begins_with("element:"):
					found.append(int(need.get_slice(":", 1)))
		if effect is SwapCardRelicEffect:
			found.append(effect.to.element)
		elif "element" in effect and effect.element != 0:
			found.append(effect.element)
	return found


func relic_score(relic: RelicData) -> float:
	var value: float = 5.0 + RunOffers.rarity_rank(relic.rarity)
	var its := _relic_elements(relic)
	if not its.is_empty():
		if its.any(func(e: int) -> bool: return e in elements):
			value += 5.0 if strict else 2.0
		elif not elements.is_empty():
			value -= 4.0 if strict else 1.0
	if style == "burn" and relic.effects.any(func(e): return "status" in e and e.status == BattleUnit.Status.BURN):
		value += 4.0
	var needs := ""
	for effect in relic.effects:
		if effect is RuleRelicEffect:
			needs += effect.needs
	match style:
		"heroes":
			if relic.needs_heroes or needs.contains("class:") or needs.contains("type:"):
				value += 5.0
		"spells":
			if relic.needs_heroes or needs.contains("class:") or needs.contains("type:") or needs == "merged":
				value -= 6.0
		"merge":
			if needs.contains("merged") or needs.contains("type:"):
				value += 8.0
		"gold":
			var words := relic.build_description().to_lower()
			if words.contains("gold") and not words.contains("pay"):
				value += 20.0
	return value


## How much the style likes this level-up option of `hero`. A SKILL first: it fires by itself. Then a PASSIVE,
## last a CARD, which makes the deck thicker (measured: taking CARDs first loses far more runs).
func perk_score(perk: PerkData, hero: CardInstance) -> float:
	if OS.get_environment("NOMONEY") == "1" and (_bench_perk(perk) or _hoard(perk)):
		return -50.0
	if _bench_perk(perk):
		if _waits(hero):
			return 30.0 if style == "gold" else 9.0
		return 1.0
	if style == "gold" and _gold_perk(perk):
		return 3.0 if hero in _benched() else 28.0
	var own := elements.is_empty() or _element(hero.data) in elements
	var value := 5.0
	if perk.card != &"":
		value = 4.0 if own or style == "spells" else 2.0
	elif perk.skill != &"":
		value = 7.0
		if style == "heroes" or style == "merge":
			value = 6.0
	elif style == "heroes" or style == "merge":
		value = 7.0
	value += perk.hp_per_level * 0.05 + perk.strength_per_level * 0.3 + perk.attacks_per_turn
	if perk.pool_element >= 0 and perk.pool_element in elements:
		value += 0.5
	if perk.gold_per_win > 0:
		value += 20.0 if style == "gold" else 0.0
	if style == "burn" and perk.card != &"" and db.get_card(perk.card) != null and burns(db.get_card(perk.card)):
		value += 4.0
	return value


# ---------------------------------------------------------------- bench and gold

func _bench_perk(perk: PerkData) -> bool:
	return perk.description.begins_with("On the bench")


func _gold_perk(perk: PerkData) -> bool:
	return perk.gold_per_win > 0 or perk.description.to_lower().contains("gold")


## Worth more the more gold you hold.
func _hoard(perk: PerkData) -> bool:
	return perk.description.contains("gold you hold")


func _has_bench_perk(hero: CardInstance) -> bool:
	return hero.perks.any(_bench_perk)


## The heroes that wait when there are more than places, the lowest first to wait; a bench perk (or
## `extra`, as if it had one) counts as CLEARLY levels less.
func _benched(extra: CardInstance = null) -> Array:
	var list: Array = run.heroes()
	var places: int = mini(run.board_limit(), hero_cap())
	if list.size() <= places:
		return []
	var worth := func(h: CardInstance) -> float:
		return h.level - (CLEARLY if h == extra or _has_bench_perk(h) else 0.0) + (0.1 if h in run.board.values() else 0.0)
	list.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
	return list.slice(places)


## Would wait with a bench perk, and there is a paying place left for it.
func _waits(hero: CardInstance) -> bool:
	var waiting := _benched(hero)
	return hero in waiting and waiting.filter(func(h): return h != hero and _has_bench_perk(h)).size() < run.rules.bench_places


## Money perks that do something now: a bench one on a hero that waits, any other on the field.
func _working() -> Array[PerkData]:
	var found: Array[PerkData] = []
	var waiting: Array = run.bench()
	for h: CardInstance in run.heroes():
		for p: PerkData in h.perks:
			if _gold_perk(p) and _bench_perk(p) == (h in waiting):
				found.append(p)
	return found


func _last_shops() -> bool:
	return run.act == run.rules.worlds_per_run and run.current_node >= 0 \
		and run.map[run.current_node].floor_index >= run.act_floors() - 1 - LAST_FLOORS


## Gold the gold style does not spend.
func _hold() -> int:
	if style != "gold":
		return 0
	var held := _working().filter(_hoard)
	if held.is_empty():
		return 0
	var damage := held.any(func(p: PerkData) -> bool: return p.description.contains("damage") or p.description.contains("Strength"))
	return 0 if _last_shops() and not damage else HOLD


func _can(price: int) -> bool:
	return run.gold - price >= _hold()


## Places the heroes that should fight first, those that should wait last.
func order(waiting: Array) -> void:
	if not run.heroes().any(_has_bench_perk):
		return
	var out := _benched()
	waiting.sort_custom(func(a, b): return a.level > b.level if (a in out) == (b in out) else b in out)


# ---------------------------------------------------------------- choices

## Answers the oldest pending level-up: the best option, or the worst perk when one has to go.
func choose() -> void:
	var entry: Dictionary = run.pending_level_ups[0]
	var best := 0
	if not entry.has("detonates"):
		var options: Array = entry["options"]
		var sign := -1.0 if entry.has("drop") or entry.has("replace_with") else 1.0
		for i in options.size():
			if sign * perk_score(options[i], entry["card"]) > sign * perk_score(options[best], entry["card"]):
				best = i
	run.choose_perk(best)


func level_ups() -> void:
	while run.has_pending_level_up():
		choose()


func take_picks() -> void:
	while not run.next_pick().is_empty():
		var pick: Dictionary = run.next_pick()
		var options: Array = pick["options"]
		var relic: bool = pick["kind"] == &"relic"
		var best := 0
		for i in options.size():
			if (relic_score(options[i]) > relic_score(options[best])) if relic else (score(options[i]) > score(options[best])):
				best = i
		if not relic and score(options[best]) < SPARE and run.skip_pick():
			continue
		run.take_pick(best)
		level_ups()


## Takes up to `picks` of a card reward; a card that doesn't fit is left.
func take_reward(cards: Array, picks: int) -> void:
	var left := cards.duplicate()
	for i in picks:
		var best: CardData = null
		for c: CardData in left:
			if best == null or score(c) > score(best):
				best = c
		if best == null or score(best) < SPARE:
			return
		left.erase(best)
		run.acquire(best)
		level_ups()


## The free offers of a won fight that the plain bot takes by rarity: relic and cards.
func take_free(offer: Dictionary) -> void:
	var options: Array = offer["options"].duplicate()
	if offer["kind"] == &"card":
		take_reward(options, offer["picks"])
		return
	options.sort_custom(func(a, b): return relic_score(a) > relic_score(b))
	run.add_relic(options[0])
	run.pending_relic_choice = false
	level_ups()


## The free level of a world boss: the best hero, for spells the best spell.
func raise() -> void:
	if not run.has_card_raise():
		return
	var list: Array = run.raisable()
	var worth := func(c: CardInstance) -> float:
		if style == "burn" and is_payoff(c.data):
			return 1000.0
		if style == "burn" and c.data.kind != CardData.Kind.HERO and burns(c.data):
			return 500.0 + run.copies_of(c.data).size()
		if c.data.kind == CardData.Kind.HERO:
			return (0.0 if style == "spells" else 100.0) + c.level
		return 10.0 * _fit(c.data.element) + run.copies_of(c.data).size() * 3.0 + (2.0 if _hits(c.data) else 0.0)
	list.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
	run.raise_card(list[0])
	level_ups()


## How many heroes it puts on the board.
func hero_cap() -> int:
	return 1 if style == "spells" else 99


## It merges while it owns more heroes than this.
func merge_floor() -> int:
	if style == "gold": # Keeps its bench.
		return run.roster_limit()
	return 1 if style == "merge" else run.board_limit()


func always_merges() -> bool:
	return style == "merge"


## The one hero of the spells build is the highest it owns.
func before_placing() -> void:
	if run.heroes().any(_has_bench_perk):
		var out := _benched()
		for cell in run.board.keys():
			if run.board[cell] in out:
				run.board.erase(cell)
	if hero_cap() > 1:
		return
	for cell in run.board.keys():
		if run.bench().any(func(h): return h.level > run.board[cell].level):
			run.board.erase(cell)


# ---------------------------------------------------------------- shop

## One visit, after runs.gd healed: buys what fits, the service, packs, rerolls while `keep` gold stays,
## then the next best. Returns [unsold, rerolls, packs] for runs.gd to lock and leave.
func shop(offers: Dictionary, keep: int, reroll: bool, pack_on: bool) -> Array:
	var rerolls := 0
	var packs := 0
	var relics: Array[RelicData] = offers["relics"]
	var for_sale: Array[StringName] = []
	if pack_on:
		for_sale.assign(offers["packs"])
	var service: StringName = offers["service"]
	if style == "spells": # Its gold goes into the spells it has.
		_service(service)
		service = &""
	while true:
		for h: CardInstance in offers["fallen"]: # First: buy_back refuses what it can't pay.
			if style != "spells" or run.heroes().is_empty():
				run.buy_back(h)
		var shown: Array[CardData] = []
		shown.assign(offers["heroes"] + offers["gear"] + offers["cards"])
		_buy(shown, relics, BUY)
		for pack: StringName in for_sale.duplicate():
			if _wants_pack(pack) and _can(run.rules.pack_price) and _open(pack):
				packs += 1
				for_sale.erase(pack)
		var floor_gold := maxi(keep, _hold())
		if style == "gold" and _last_shops() and _hold() == 0:
			floor_gold = 0
		if not reroll or run.gold < run.reroll_price() + floor_gold or not run.reroll_shop():
			_buy(shown, relics, SPARE)
			_service(service) # With what is left over.
			var left: Array = relics.filter(func(r): return not run.relics.has(r))
			return [{"heroes": [], "gear": [], "cards": [], "relics": left, "packs": for_sale}, rerolls, packs]
		rerolls += 1
		relics = run.shop_relics(relics)
		offers = run.shop_offers(shown)
	return []


func _service(service: StringName) -> void:
	match service:
		&"upgrade":
			var spells: Array = run.upgradable_spells()
			spells = spells.filter(func(c): return style != "heroes" and run.upgrade_price(c.data) <= run.gold)
			if spells.is_empty():
				return
			spells.sort_custom(func(a, b): return score(a.data) > score(b.data))
			if _can(run.upgrade_price(spells[0].data)) and run.spend_gold(run.upgrade_price(spells[0].data)):
				run.upgrade_spell(spells[0].data)
				services += 1
				level_ups()
		&"remove":
			# Only thins: a plain level 1 card of another element, while enough cards stay.
			var castable: Array = run.deck.filter(func(c): return c.data.is_castable())
			var weak: Array = castable.filter(func(c): return c.level == 1 and _fit(c.data.element) < 0)
			if weak.is_empty():
				weak = castable.filter(func(c): return c.level == 1 and c.data.element == CardData.Element.NEUTRAL and c.data.rarity == CardData.Rarity.COMMON)
			if castable.size() > 10 and not weak.is_empty() and _can(run.rules.remove_price) and run.spend_gold(run.rules.remove_price):
				run.remove_card(weak[0])
				services += 1
		&"retrain":
			if _can(run.rules.retrain_price):
				_retrain()


## Swaps the weakest SKILL or PASSIVE when one of the three is clearly better.
func _retrain() -> void:
	if Retrain.refusal(run) != "":
		return
	var best := []
	var gain := 1.5
	for hero: CardInstance in Retrain.heroes(run):
		for old: PerkData in Retrain.swappable(hero):
			for new: PerkData in Retrain.options(run, hero, old):
				if perk_score(new, hero) - perk_score(old, hero) > gain:
					gain = perk_score(new, hero) - perk_score(old, hero)
					best = [hero, old, new]
	if not best.is_empty() and Retrain.take(run, best[0], best[1], best[2]) != "":
		services += 1


## Relics and cards in the order of their score, from `from` on, while the gold lasts.
func _buy(cards: Array[CardData], relics: Array[RelicData], from: float) -> void:
	var list: Array = []
	for r in relics:
		if not run.relics.has(r) and relic_score(r) >= from:
			list.append([relic_score(r), r])
	for c in cards:
		list.append([score(c), c])
	list.sort_custom(func(a, b): return a[0] > b[0])
	for entry in list:
		if entry[1] is RelicData:
			if not run.relics.has(entry[1]) and _can(run.relic_price(entry[1])) and run.spend_gold(run.relic_price(entry[1])):
				run.add_relic(entry[1])
				level_ups()
		# Scored again: what was bought before can have filled its place.
		# A hero for a free place is bought whatever it holds.
		elif score(entry[1]) >= from and (entry[1].kind == CardData.Kind.HERO or _can(entry[1].get_shop_price())) \
				and run.spend_gold(entry[1].get_shop_price()):
			run.acquire(entry[1])
			cards.erase(entry[1])
			level_ups()


func _wants_pack(pack: StringName) -> bool:
	match pack:
		&"heroes": return style in ["heroes", "merge"] or (style != "spells" and run.heroes().size() < (run.roster_limit() if style == "gold" else run.board_limit()))
		&"cards", &"combo": return style != "heroes"
		&"element": return style != "heroes" and (not strict or int(run.pack_state.element) in elements)
		&"gear": return style != "spells" and run.heroes().any(func(h): return h.has_free_item_slot())
		&"legendary": return true
	return false


func _open(pack: StringName) -> bool:
	var picks: Array = run.open_pack(pack)
	if picks.is_empty():
		return false
	take_reward(picks, 1)
	return true


# ---------------------------------------------------------------- report

func report(run_seed: int) -> void:
	var hero: CardInstance = null
	for h in run.heroes():
		if hero == null or h.level > hero.level:
			hero = h
	var relics: Array = run.relics.map(func(r): return String(r.id))
	print("B %s %d %d %d %d %d %s %s %s" % [style, run_seed, int(run.act > run.rules.worlds_per_run),
		mini(run.act, run.rules.worlds_per_run), final_hp, final_left, hero.data.id if hero != null else "-",
		",".join(relics) if not relics.is_empty() else "-", run.final_boss_id])
	# For builds.py: spells by element (0 neutral..6), of which in the style's elements, hero count, levels, gold.
	var count := [0, 0, 0, 0, 0, 0, 0]
	for c in run.deck:
		if c.data.is_castable():
			count[c.data.element] += 1
	var levels: Array = run.heroes().map(func(h): return h.level)
	var money: Array = []
	for h in run.heroes():
		money.append_array(h.perks.filter(_gold_perk).map(func(p): return String(p.id)))
	print("BS %s %d %s %s %d %d %d %d %d %s %d %s" % [style, run_seed, "/".join(count.map(func(n): return str(n))),
		",".join(elements.map(func(e): return str(e))) if not elements.is_empty() else "-",
		run.heroes().size(), levels.reduce(func(a, b): return a + b, 0), run.gold, earned, run.relics.size(), lost, services, ",".join(money) if not money.is_empty() else "-"])
