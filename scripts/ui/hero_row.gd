class_name HeroRow
extends Control
## The heroes as cards at the bottom of the field while you place them: the bench first, then
## the ones on the field. It lies where the hand lies in the fight.

## Cards stay between the You bar and the right edge of the hand.
const LEFT := 356.0
const RIGHT := 1120.0
const TOP := 590.0
const GAP := 8.0
## Narrower than this, the cards overlap instead of shrinking further.
const MIN_WIDTH := 86.0
## How far the cards sink while a hero is carried, so the field under them is free.
const SUNK := 48.0
## While one is carried off the field they only make room for the text of the bench zone.
const ZONE_SUNK := 20.0

var team: TeamPanel
var cards: Array[HeroRowCard] = []
var _title: Label
var _sunk: float = 0.0
var _carried: CardInstance
var _pointed: CardInstance ## The hero whose badge the pointer is on.


func setup(p_team: TeamPanel) -> HeroRow:
	team = p_team
	name = "HeroRow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = UiKit.heading("", 18)
	_title.name = "RowTitle"
	_title.add_theme_color_override("font_outline_color", UiKit.BACKGROUND)
	_title.add_theme_constant_override("outline_size", 4)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(LEFT, TOP - 36) # Over the Merge badges.
	_title.size = Vector2(RIGHT - LEFT, 24)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	return self


func set_title(text: String) -> void:
	_title.text = text


func rebuild() -> void:
	for card in cards:
		remove_child(card)
		card.queue_free()
	cards.clear()
	_pointed = null
	var listed := team.listed_heroes()
	var count := listed.size()
	if count == 0:
		return
	var room := RIGHT - LEFT
	var width := clampf(floorf((room - GAP * (count - 1)) / count), MIN_WIDTH, HeroRowCard.WIDTH)
	var step := width + GAP
	if count > 1:
		step = minf(step, (room - width) / (count - 1))
	var left := roundf((LEFT + RIGHT - width - step * (count - 1)) / 2.0)
	for i in count:
		var hero := listed[i]
		var placed := RunState.is_on_board(hero)
		var cost: int = team.hero_cost.call(hero) if not placed and team.hero_cost.is_valid() else 0
		var affordable: bool = cost == 0 or not team.affordable.is_valid() or team.affordable.call(hero)
		var card := HeroRowCard.new().setup_card(hero, width, cost, affordable)
		card.name = "Hero_%d" % hero.uid
		card.position = Vector2(left + step * i, TOP + _sunk)
		add_child(card)
		cards.append(card)
		_wire(card)


## `carried` is the drop data of what is held or dragged, or {}.
func set_carry(carried: Dictionary) -> void:
	var card: CardInstance = carried.get("card")
	_sunk = 0.0
	if carried.has("hero_cell"):
		_sunk = ZONE_SUNK
	elif TeamPanel._is_hero(card):
		_sunk = SUNK
	for view in cards:
		view.position.y = TOP + _sunk
	var hero: CardInstance = RunState.board.get(carried["hero_cell"]) if carried.has("hero_cell") else card
	_carried = hero if TeamPanel._is_hero(hero) else null
	_mark()
	_title.visible = not carried.has("hero_cell") # The bench zone says what happens there.


## Lights up who the carried hero (else the one whose badge is pointed at) can merge with; the
## others dim.
func _mark() -> void:
	var hero := _carried if _carried != null else _pointed
	var partners: Array[CardInstance] = MergeBadge.partners(hero)
	for view in cards:
		var fits := partners.has(view.piece)
		view.set_carry(1 if fits else (-1 if not partners.is_empty() and view.piece != hero else 0),
			hero.base_name() if fits else "", view.piece == _carried)


## True on a card.
func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and cards.any(
		func(c: HeroRowCard) -> bool: return c.get_global_rect().has_point(point))


func _wire(card: HeroRowCard) -> void:
	card.clicked.connect(team._on_hero_clicked)
	if card.badge != null:
		card.badge.pressed.connect(team.use_badge.bind(card.piece))
		card.badge.pointed.connect(func(on: bool) -> void:
			_pointed = card.piece if on else null
			_mark())
	card.right_clicked.connect(func(_icon: PieceIcon) -> void: CardZoom.open_piece(card, card.piece))
	card.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
		if data.has("hero_cell"):
			return RunState.board.get(data["hero_cell"]) != i.piece
		var piece: CardInstance = data.get("card")
		return TeamPanel._is_gear(piece) or (TeamPanel._is_hero(piece) and piece != i.piece)
	card.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void:
		team.drop_on_hero(RunState.board[data["hero_cell"]] if data.has("hero_cell") else data["card"], i.piece))
