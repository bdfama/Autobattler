class_name PlayerSkillBar
extends Control
## Your own skills on the field beside your figure: one SkillCard per entry of
## BattleSim.player_skill_cards(), named "PlayerSkill_<index>".

## The mouse button went down on skill `index`.
signal played(index: int)

const CARD_WIDTH := 60.0
const GAP := 6.0
## Number keys are for the heroes' skills, these for yours.
const KEYS: Array[Key] = [KEY_Q, KEY_W, KEY_E]

var cards: Array[SkillCard] = []


func _init() -> void:
	name = "PlayerSkills"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(sim: BattleSim) -> void:
	clear()
	for row in sim.player_skill_cards():
		var instance: CardInstance = row["card"]
		var card := SkillCard.new().setup(CARD_WIDTH, instance.data.art, row["element"])
		card.name = "PlayerSkill_%d" % row["index"]
		card.position.x = row["index"] * (CARD_WIDTH + GAP)
		card.info = SkillInfo.of_player(instance)
		card.pressed.connect(func(_at: Vector2) -> void: played.emit(row["index"]))
		add_child(card)
		cards.append(card)
	size = Vector2(cards.size() * (CARD_WIDTH + GAP), SkillCard.HEIGHT)
	refresh(sim)


func refresh(sim: BattleSim) -> void:
	for row in sim.player_skill_cards():
		var card := cards[row["index"]]
		card.set_state(row["charge"], row["ready"], true, 1.0, 0.0, 0)
		card.set_words("Ready" if row["ready"] else "%ds" % ceili(row["seconds"]), OS.get_keycode_string(KEYS[row["index"]]) if row["ready"] else "")


func clear() -> void:
	for card in cards:
		remove_child(card)
		card.queue_free()
	cards.clear()
