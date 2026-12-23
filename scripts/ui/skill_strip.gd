class_name SkillStrip
extends Control
## The row of SkillCards left of the hand, one per entry of BattleSim.skill_cards(), named
## "Skill_<unit id>". The cards shrink when there are many.

## The mouse button went down on the card of `unit`, at this screen position.
signal played(unit: BattleUnit, at: Vector2)

const MAX_WIDTH := 380.0
const CARD_WIDTH := 60.0
const MIN_CARD_WIDTH := 42.0
const GAP := 4.0

## Cards in the order shown.
var units: Array[BattleUnit] = []
var _cards: Dictionary = {} ## BattleUnit -> SkillCard
var _width: float = CARD_WIDTH


func _init() -> void:
	name = "Skills"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(0, SkillCard.HEIGHT)


## Follows the sim: cards appear, fill, get ready and go.
func refresh(sim: BattleSim) -> void:
	var entries := sim.skill_cards()
	var width := clampf(floorf(MAX_WIDTH / maxi(entries.size(), 1)) - GAP, MIN_CARD_WIDTH, CARD_WIDTH)
	var now: Array[BattleUnit] = []
	for entry in entries:
		now.append(entry["unit"])
	for unit: BattleUnit in _cards.keys():
		if not now.has(unit) or width != _width:
			var old: SkillCard = _cards[unit]
			remove_child(old)
			old.queue_free()
			_cards.erase(unit)
	_width = width
	units = now
	for i in entries.size():
		var entry := entries[i]
		var unit: BattleUnit = entry["unit"]
		var card: SkillCard = _cards.get(unit)
		if card == null or card.element != entry["element"]:
			if card != null:
				remove_child(card)
				card.queue_free()
			card = SkillCard.new().setup(width, picture_of(unit, entry), entry["element"])
			card.name = "Skill_%s" % unit.id
			card.pressed.connect(func(at: Vector2) -> void: played.emit(unit, at))
			add_child(card)
			_cards[unit] = card
		card.position = Vector2(i * (width + GAP), 0)
		if card.info.get("title", "") != entry["name"]:
			card.info = info_of(unit, entry)
		card.set_shape(sim.skill_aim(unit).get("shape", -1))
		card.set_state(entry["charge"], entry["ready"], entry["playable"], entry["time_left"],
			entry["time_left"] * sim.rules.skill_card_seconds if entry["ready"] else 0.0,
			i + 1 if i < 9 else 0, "Stun" if unit.stun_ticks > 0 else "Silent")
	size = Vector2(maxf(entries.size() * (width + GAP) - GAP, 0.0), SkillCard.HEIGHT)


func card_of(unit: BattleUnit) -> SkillCard:
	return _cards.get(unit)


func clear() -> void:
	for card: SkillCard in _cards.values():
		remove_child(card)
		card.queue_free()
	_cards.clear()
	units.clear()
	size.x = 0


## The hero's portrait; for You the gear that casts.
static func picture_of(unit: BattleUnit, entry: Dictionary) -> Texture2D:
	if unit.is_commander:
		var gear: CardData = CardDB.library.cards.get(entry["id"])
		var art: Texture2D = PieceIcon.picture_texture(gear) if gear != null else null
		return art if art != null else UiKit.icon_texture("skill")
	var portrait := UnitSprite.portrait_of(unit.data.art)
	if portrait != null:
		return portrait
	return unit.data.art if unit.data.art != null else UiKit.icon_texture("hero")


## Name and full text of the skill for the popup.
static func info_of(unit: BattleUnit, entry: Dictionary) -> Dictionary:
	var title: String = entry["name"]
	if unit.is_commander:
		var gear: CardData = CardDB.library.cards.get(entry["id"])
		return SkillInfo.make(title, gear.build_description() if gear != null else "", entry["element"], unit.max_mana)
	if unit.card != null:
		for info in SkillInfo.of_card(unit.card) + (SkillInfo.of_card(unit.card, true) if unit.card.part != null else []):
			if info["title"] == title:
				return info
	return SkillInfo.make(title, unit.data.ability_text(unit.level), entry["element"], unit.max_mana)
