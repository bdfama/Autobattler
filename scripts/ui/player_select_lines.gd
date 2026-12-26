class_name PlayerSelectLines
extends RefCounted
## What HaloWisp says on the player selection: sassy and cynical, one line per switch.
## Never a hint about which Player is better.

const OF := {
	&"warrior": [
		"The Warrior. Big blade, big coat, whole team of heroes.",
		"David. Shouts orders and calls it a strategy.",
		"He brought friends. Somebody has to carry the excuses.",
		"That skull on his shoulder? Previous advisor. No pressure.",
		"No shirt under the coat. In this weather. Heroic.",
		"He leads from the front. Mostly so they can't see him flinch.",
	],
	&"mage": [
		"No team, just spells, totems and great hair.",
		"Gwyn. Works alone. Not that anyone offered.",
		"She hides behind totems. Sorry, 'deploys' them.",
		"That staff has a moon on it. Subtle.",
		"She merges spells like other people stack dirty plates.",
		"Borrows skills from heroes. Has not returned a single one.",
	],
}
## For a Player who is still locked.
const LOCKED: Array[String] = [
	"Locked. Staring won't help. I tried.",
	"Not yet. Go earn it, I'll be here. Judging.",
	"No autograph for strangers. Win something first.",
]


## A random line for this Player, never `last` again.
static func pick(id: StringName, locked: bool, last: String) -> String:
	var lines: Array = LOCKED if locked else OF.get(id, [])
	var open := lines.filter(func(line: String) -> bool: return line != last)
	return open.pick_random() if not open.is_empty() else ""
