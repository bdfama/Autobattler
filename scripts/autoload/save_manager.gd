extends Node
## Meta progression that survives between runs: gems, unlocked cards, stats.

signal gems_changed(gems: int)

const SAVE_PATH := "user://save.json"

var gems: int = 0
var unlocked_cards: PackedStringArray = []
var runs_played: int = 0
var runs_won: int = 0
var best_floor: int = 0


func _ready() -> void:
	load_game()


func is_card_unlocked(card: CardData) -> bool:
	return card.unlocked_by_default or unlocked_cards.has(String(card.id))


func try_unlock(card: CardData) -> bool:
	if is_card_unlocked(card) or gems < card.unlock_cost_gems:
		return false
	gems -= card.unlock_cost_gems
	unlocked_cards.append(String(card.id))
	gems_changed.emit(gems)
	save_game()
	return true


func add_gems(amount: int) -> void:
	gems += amount
	gems_changed.emit(gems)
	save_game()


func record_run(victory: bool, floor_reached: int) -> void:
	runs_played += 1
	if victory:
		runs_won += 1
	best_floor = maxi(best_floor, floor_reached)
	save_game()


func save_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({
		"version": 1,
		"gems": gems,
		"unlocked_cards": Array(unlocked_cards),
		"runs_played": runs_played,
		"runs_won": runs_won,
		"best_floor": best_floor,
	}, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary:
		push_warning("Save file is unreadable, starting fresh.")
		return
	gems = int(data.get("gems", 0))
	unlocked_cards = PackedStringArray(data.get("unlocked_cards", []))
	runs_played = int(data.get("runs_played", 0))
	runs_won = int(data.get("runs_won", 0))
	best_floor = int(data.get("best_floor", 0))


func reset_progress() -> void:
	gems = 0
	unlocked_cards.clear()
	runs_played = 0
	runs_won = 0
	best_floor = 0
	gems_changed.emit(gems)
	save_game()
