extends Node
## Short sound effects (audio/sfx/<id>.wav) on their own bus, separate from the music.

signal enabled_changed(on: bool)
signal volume_changed(value: float)

const SFX_DIR := "res://audio/sfx/"
const BUS := &"Sfx"
const DEFAULT_VOLUME := 0.7
## Level of the bus at DEFAULT_VOLUME.
const VOLUME_DB := -8.0
const PLAYERS := 16
## The same sound again within this time is skipped, so a big fight does not turn into noise.
const MIN_GAP_MSEC := 45
## Sounds with several recordings: "hit" plays hit_1, hit_2 or hit_3.
const VARIANTS := {"hit": 3, "attack_warrior": 2, "attack_sentinel": 2, "attack_assassin": 2,
	"attack_ranger": 2, "attack_mage": 2, "attack_cleric": 2}
## Semitones of a major pentatonic scale, so every step of a chain sounds in tune.
const CHAIN_SCALE: Array[int] = [0, 2, 4, 7, 9]
## Steps after which the chain stays on its highest tone.
const CHAIN_TOP := 14

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_played: Dictionary = {} ## id -> msec


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	_apply_volume()
	for i in PLAYERS:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
		add_child(player)
		_players.append(player)


## Plays a sound. Returns false when it was skipped (off, unknown, or just played).
func play(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> bool:
	if not SaveManager.sfx_on or SaveManager.sfx_volume <= 0.0:
		return false
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -MIN_GAP_MSEC)) < MIN_GAP_MSEC:
		return false
	var path := path_for(id, randi() % int(VARIANTS.get(id, 1)))
	if not ResourceLoader.exists(path):
		push_warning("Missing sound: %s" % path)
		return false
	_last_played[id] = now
	var player := _players[_next]
	_next = (_next + 1) % PLAYERS
	player.stream = load(path)
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()
	return true


## The tick of a chain of `count`: one tone higher with every step.
func play_chain(count: int) -> bool:
	return play("chain", chain_pitch(count))


static func chain_pitch(count: int) -> float:
	var step := clampi(count - 1, 0, CHAIN_TOP)
	var size := CHAIN_SCALE.size()
	return pow(2.0, (CHAIN_SCALE[step % size] + 12 * (step / size)) / 12.0)


static func path_for(id: String, variant: int = 0) -> String:
	return SFX_DIR + id + ("_%d" % (variant + 1) if VARIANTS.has(id) else "") + ".wav"


func set_enabled(on: bool) -> void:
	if on == SaveManager.sfx_on:
		return
	SaveManager.sfx_on = on
	SaveManager.save_game()
	enabled_changed.emit(on)


## 0..1 for all effects. Does not write the save file; the caller does that when the change is done.
func set_volume(value: float) -> void:
	SaveManager.sfx_volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	volume_changed.emit(SaveManager.sfx_volume)


func _apply_volume() -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(BUS),
		SaveManager.sfx_volume / DEFAULT_VOLUME * db_to_linear(VOLUME_DB))
