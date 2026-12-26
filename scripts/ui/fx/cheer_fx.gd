class_name CheerFx
extends "res://scripts/ui/fx/wisp_line.gd"
## Cheer (DUMMY, the HaloWisp figure and a line in pixels): one blow of your side killed several
## enemies, HaloWisp flies by and for once says something nice. The line leaves like one of the lines
## of PERFECT. Real time, holds nothing, takes no clicks and frees itself. WispStage decides when he comes.

const MOST_IN_A_ROW := 26
const LINE_AT := Vector2(640, 264) ## Under him, above the middle of the screen.

static var _rng := RandomNumberGenerator.new()
static var _last_look := -1
static var _last_line := ""

## `david`: the player is David, so his own lines come up too. A look and a line for tests and
## films; left out, both are random.
func _init(david: bool = false, p_look: int = -1, p_line: String = "") -> void:
	name = "CheerFx"
	var picked := p_look if p_look >= 0 else _other_look()
	var words := p_line if p_line != "" else _other_line(david)
	_last_look = picked
	_last_line = words
	_setup(picked, words, rows_of(words), LINE_AT)


static func _other_look() -> int:
	var pick := _rng.randi_range(0, LOOKS - (1 if _last_look < 0 else 2))
	return pick + 1 if _last_look >= 0 and pick >= _last_look else pick


static func lines_for(david: bool) -> Array[String]:
	var lines: Array[String] = CheerLines.ANYONE.duplicate()
	if david:
		lines.append_array(CheerLines.DAVID)
	return lines


static func _other_line(david: bool) -> String:
	var lines := lines_for(david)
	lines.erase(_last_line)
	return lines[_rng.randi_range(0, lines.size() - 1)]


static func rows_of(text: String) -> PackedStringArray:
	return balanced(text, MOST_IN_A_ROW)


## Where the line lies, in screen pixels.
static func line_rect(text: String) -> Rect2:
	return PixelLine.rect_of(rows_of(text), LINE_AT)
