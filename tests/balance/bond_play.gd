extends RefCounted
## When the bots play the bond card (runs.gd, bonds.gd).
const FROM_TICK := 30
const LATE_TICK := 150

## Sunrise Vow waits for a fallen hero or a long fight, the others go from second 3.
static func moment(sim, bond_id: StringName) -> bool:
	if bond_id == &"solpetal":
		return sim.tick >= LATE_TICK or sim.units.any(func(u): return u.team == 0 and u.card != null and not u.is_alive())
	return sim.tick >= FROM_TICK
