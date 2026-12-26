class_name Terms
extends RefCounted
## The only game words a player has to learn, each with one meaning and one way of counting.
## Every card, skill, relic, perk, tile, combo and boss text uses these; anything else is said in plain words.
## (Chain, Bridge, Detonate, recipes, marks and reactions are the card system and have their own explanations.)

const TEXT := {
	"Mult": "Multiplies all damage of your side. Grows with every fitting card, back to x1 after a break or a Detonate.",
	"Strength": "Every hit deals 1 more damage per point of Strength.",
	"Crit": "Chance in % that an attack deals 50% more damage.",
	"Block": "Each point stops one whole skill or card: its damage and its debuffs. Basic attacks go through. 3 at most.",
	"Shield": "Each point takes one point of damage from basic attacks, until your next turn. Skills go through.",
	"Regen": "Heals 2 HP per point when the turn ends, then one point less.",
	"Thorns": "Every hit on this unit deals 1 damage per point back to the attacker.",
	"Burn": "Loses 3 HP per point when the turn ends. Then all of it is gone.",
	"Poison": "Loses 1 HP per point when the turn ends, then one point less. Takes 3% more damage per point, at most 45%.",
	"Weak": "Deals 35% less damage.",
	"Shock": "Takes 25% more damage.",
	"Stun": "Skips its attacks, walking and skill for as long as it lasts.",
	"Silence": "Its skill makes no progress.",
	"Rage": "3 more attacks per turn and 1 Strength. Its SKILL can't be cast, but still charges. Does not add up.",
	"Slow": "2 attacks fewer per turn, a boss 1 fewer. Does not add up.",
	"Blind": "Half of its attacks miss. Does not add up.",
}

## Words of the old rules that no text may show any more.
const RETIRED: Array[String] = ["armor", "resist", "resistance", "resists", "magic damage", "magic power", "magic resist",
	"disarm", "disarmed", "root", "rooted", "roots", "charge", "charges", "charged", "mana", 
	"reflect", "reflects", "freeze", "freezes", "frozen", "hp regen"]


static func text_of(term: String) -> String:
	return TEXT.get(term, "")
