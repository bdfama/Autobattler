class_name PerfectLines
extends RefCounted
## What HaloWisp says under PERFECT!: dry and sassy. A line never explains why the enemy still stands;
## those that say it does are only for a target that lives (STILL_STANDING).

const ALL: Array[String] = [
	"Omg, you must think you're so awesome.",
	"Perfect. You didn't even one-shot him, hahaha.",
	"Wow. What do you want, a medal?",
	"Cute. Now do it without the luck.",
	"Careful, your ego is blocking my light.",
	"I'd clap, but I can't be bothered.",
	"Big number. Does your mom know?",
	"Look at you, reading a card for once.",
	"Still standing, genius. But sure, perfect.",
	"Screenshot it. Nobody will believe you.",
	"Oh no, you're going to talk about this all day.",
	"Even I blinked. Don't get used to it.",
	"Was that on purpose? Be honest.",
	"Somebody finally read the tutorial.",
	"I've seen better. I've also seen you do worse.",
	"Relax, hero. It was one good turn.",
	"Great. Now he's angry AND still here.",
	"Ten out of ten. For effort. Mostly luck.",
	"My tail did not move. That's a compliment.",
	"You practiced that face in the mirror, right?",
	"Stop smiling. The fight isn't over.",
	"I'd write a song about it. A short one.",
	"Perfect! I say that to everyone, by the way.",
	"Okay, that was hot. Tell no one I said so.",
	"And you did it with THAT deck? Adorable.",
]
const STILL_STANDING: Array[String] = [ ## Untrue once the target is dead.
	"Perfect. You didn't even one-shot him, hahaha.",
	"Still standing, genius. But sure, perfect.",
	"Great. Now he's angry AND still here.",
	"Stop smiling. The fight isn't over.",
]


static func fitting(target_dead: bool) -> Array[String]:
	var lines := ALL.duplicate()
	if target_dead:
		for line in STILL_STANDING:
			lines.erase(line)
	return lines
