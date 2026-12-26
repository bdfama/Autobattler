class_name HaloWispLines
extends RefCounted
## What HaloWisp, the cynical little guide, says in the tutorial: one line per step (TutorialSteps
## ids), above the explanation. The line is only attitude; everything the player has to know is in
## the step's own text. Never a hint about which choice is better.

const TUTORIAL := {
	&"m_welcome": "Oh great. A new one. I'm HaloWisp, try to keep up.",
	&"m_relic": "Shiny things. Go on, stare at them.",
	&"m_level": "Your hero is about to learn something. Your turn next.",
	&"m_level_pick": "Take your time. I'm only immortal.",
	&"k_rounds": "You thought that was all of them? Adorable.",
	&"k_boss": "Big, angry and full of rules. Like me, but bigger.",
	&"m_fight": "Look, enemies. They're not impressed either.",
	&"m_elements": "See that shiny button? Press it. I'll wait.",
	&"m_wheel": "Arrows. Even you can follow arrows.",
	&"m_close": "Enough art for today.",
	&"m_go": "Go on, champ. What could go wrong?",
	&"b_place": "Heroes don't walk there by themselves. Diva behaviour.",
	&"b_stats": "Numbers! Your favourite. No? Shame.",
	&"b_item": "You packed something and forgot it. Classic.",
	&"p_bench": "Someone has to sit this one out. Not me.",
	&"p_merge": "Two heroes, one body. Don't make it weird.",
	&"b_start": "Ready? You don't look ready.",
	&"f_cards": "Cards. You play them. Groundbreaking, I know.",
	&"f_david": "He can use a hand. Yes, you. Him. Whatever.",
	&"f_plans": "They tell you what they'll do. And people still lose.",
	&"f_skills": "Two buttons just for you. Try not to lose them.",
	&"f_end": "Done already? Bold.",
	&"f_mult": "Now it gets clever. Deep breath.",
	&"f_recipe": "Throw things in a pot and hope. Science!",
	&"f_slot": "Pot. Ingredient. You can manage.",
	&"f_full": "Patience. I know, a new word.",
	&"f_brew": "The big button. You've been staring at it all fight.",
	&"f_defence": "For when you'd rather not get hit. Fancy that.",
	&"f_wisphalo": "Too slow. Now I get involved.",
	&"e_world": "You survived a whole world. I had money on the boss.",
	&"e_end": "That's all I've got. Don't cry, it's embarrassing.",
	&"r_class": "You get a grade. Yes, like school. Sorry.",
	&"r_take": "Free stuff. You're welcome.",
	&"e_raise": "A free upgrade. Look at you, being spoiled.",
	&"s_gold": "Money. It leaves faster than it comes.",
	&"s_hero": "You could use some friends. Buy one.",
	&"s2_hero": "Another one of those. You collect them now.",
	&"s2_relic": "Shiny. You know the drill.",
	&"s_keep": "Finders keepers. Terms and conditions apply.",
	&"s_choose": "You want everything. Your wallet disagrees.",
	&"s_relic": "More shiny things. I see a pattern.",
	&"s_extra": "Mystery bags! Nobody ever regretted those.",
	&"s_spare": "Bought it twice? Sure, let's call it a plan.",
}

## When the player wants to skip the tutorial.
const SKIP := "Leaving me already? Rude. Your run goes on without my wisdom."


static func of_step(id: StringName) -> String:
	return TUTORIAL.get(id, "")
