class_name EternalSquad
extends RefCounted
## Puts the fights of Eternal together from the encounters in the data. The data files are never
## changed: every slot is a copy.

const MOB_LEVEL := 3
## Enemy cells: columns 0 to 6, rows 0 (back) to 4 (front).
const COLUMNS := 7
const ROWS := 5
## Two leads (boss, Elites) are never closer than this (in cells, diagonals count as one).
const LEAD_GAP := 2


## NORMAL part: all its slots at level 3. ELITE part: its first slot as an Elite (own level), plus
## its company at level 3 `with_mobs`. BOSS part: its first slot only, and it always comes first.
## Leads stand before the mobs in `enemies`; the first part gives the kind, id, rule and trick.
static func compose(parts: Array[EncounterData], with_mobs: bool) -> EncounterData:
	var ordered: Array[EncounterData] = []
	ordered.append_array(parts.filter(func(p: EncounterData) -> bool: return p.kind == EncounterData.Kind.BOSS))
	ordered.append_array(parts.filter(func(p: EncounterData) -> bool: return p.kind != EncounterData.Kind.BOSS))
	var made := EncounterData.new()
	if ordered.is_empty():
		return made
	var first := ordered[0]
	made.id = first.id
	made.kind = first.kind
	made.rule = first.rule
	made.trick = null if first.kind == EncounterData.Kind.BOSS else first.trick
	made.champion = first.champion
	made.final_boss = first.final_boss
	made.min_floor = first.min_floor
	made.min_act = first.min_act
	made.fight = first.fight
	made.parts = ordered
	made.with_mobs = with_mobs
	var leads: Array[EncounterSlot] = []
	var mobs: Array[EncounterSlot] = []
	var names := PackedStringArray()
	made.gold_min = 0
	made.gold_max = 0
	for part in ordered:
		names.append(part.display_name)
		made.gold_min = maxi(made.gold_min, part.gold_min)
		made.gold_max = maxi(made.gold_max, part.gold_max)
		for i in part.enemies.size():
			var slot: EncounterSlot = part.enemies[i].duplicate()
			var lead := i == 0 and part.kind != EncounterData.Kind.NORMAL
			if lead:
				slot.elite = part.kind == EncounterData.Kind.ELITE
				leads.append(slot)
			elif part.kind == EncounterData.Kind.NORMAL or (part.kind == EncounterData.Kind.ELITE and with_mobs):
				slot.level = MOB_LEVEL
				mobs.append(slot)
	made.display_name = " & ".join(names)
	var taken: Array[Vector2i] = []
	var placed_leads: Array[Vector2i] = []
	for slot in leads:
		slot.cell = _free_cell(slot.cell, taken, placed_leads)
		taken.append(slot.cell)
		placed_leads.append(slot.cell)
	for slot in mobs:
		slot.cell = _free_cell(slot.cell, taken, [] as Array[Vector2i])
		taken.append(slot.cell)
	made.enemies.append_array(leads)
	made.enemies.append_array(mobs)
	return made


## The free cell nearest to `wanted` that keeps its distance to the cells in `apart`.
static func _free_cell(wanted: Vector2i, taken: Array[Vector2i], apart: Array[Vector2i]) -> Vector2i:
	var best := wanted
	var best_score := -1
	for y in ROWS:
		for x in COLUMNS:
			var cell := Vector2i(x, y)
			if taken.has(cell) or apart.any(func(other: Vector2i) -> bool:
					return maxi(absi(other.x - x), absi(other.y - y)) < LEAD_GAP):
				continue
			var score := (absi(x - wanted.x) + absi(y - wanted.y)) * 10 + absi(y - wanted.y)
			if best_score < 0 or score < best_score:
				best = cell
				best_score = score
	return best
