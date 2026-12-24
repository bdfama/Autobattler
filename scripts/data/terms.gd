class_name Terms
extends RefCounted
## The only game words a player has to learn, each with one meaning and one way of counting.
## Every card, skill, relic, perk, tile, combo and boss text uses these; anything else is said in plain words.
## (Chain, Bridge, Detonate, recipes, marks and reactions are the card system and have their own explanations.)

const TEXT := {
	"Mult": "Multiplies all damage of your side. Grows with every fitting card, back to x1 after a break or a Detonate.",
	"Power": "Multiplies all damage of your side for the whole run. Grows with every fight you win.",
	"Strength": "Every hit deals 1% more damage per point of Strength.",
	"Crit": "Chance in % that an attack deals 50% more damage.",
	"Block": "Takes damage before HP does. Stays until it is used up.",
	"Regen": "Heals 5 HP per point, five times a turn. One point less each time.",
	"Thorns": "Every hit on this unit deals 5 damage per point back to the attacker.",
	"Burn": "Loses 5 HP per point, five times a turn. One point less each time.",
	"Poison": "Loses 5 HP per point, five times a turn. One point less each time.",
	"Weak": "Deals 25% less damage.",
	"Shock": "Takes 25% more damage.",
	"Stun": "Skips its attacks, walking and skill for as long as it lasts.",
}

## Words of the old rules that no text may show any more.
const RETIRED: Array[String] = ["armor", "resist", "resistance", "resists", "magic damage", "magic power", "magic resist",
	"silence", "silenced", "disarm", "disarmed", "root", "rooted", "roots", "charge", "charges", "charged", "mana", "shield", "shields",
	"reflect", "reflects", "freeze", "freezes", "frozen", "hp regen"]


static func text_of(term: String) -> String:
	return TEXT.get(term, "")
