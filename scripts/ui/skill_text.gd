class_name SkillText
extends RefCounted
## SKILL texts of a known hero, with the line of its element under it (SkillLines).


static func with_line(text: String, move: HeroMoveData, element: int, hero_level: int) -> String:
	var line := SkillLines.text(move, element, hero_level)
	return text if line == "" else "%s\n%s" % [text, line]


## CardInstance.kit_rows() with the line under each SKILL text.
static func rows(hero: CardInstance, upcoming: bool = false) -> Array[Dictionary]:
	var list := hero.kit_rows(upcoming)
	var moves := hero.move_skills() + hero.item_moves()
	for row in list:
		if not String(row["word"]).begins_with("SKILL"):
			continue
		for move: HeroMoveData in moves:
			if move.display_name == row["title"]:
				row["text"] = with_line(row["text"], move, hero.data.unit.element, hero.level)
				break
	return list


## The text of a choice that gives a SKILL (or anything else), for this hero at `hero_level`.
static func of_perk(perk: PerkData, stats: Dictionary, hero: CardInstance, hero_level: int) -> String:
	var text := perk.text_for(stats)
	return text if perk.skill == &"" else with_line(text, perk.move_of(), hero.data.unit.element, hero_level)
