class_name HitSize
extends RefCounted
## How big a hit is, for its damage number: by its share of the target's max HP, lower for a
## boss. Tuned on bot runs so a normal fight has about one to four mega hits, often one.

enum Size { NORMAL, BIG, MEGA }

const BIG_SHARE := 0.15
const MEGA_SHARE := 0.3
const BOSS_BIG_SHARE := 0.05
const BOSS_MEGA_SHARE := 0.1


static func grade(amount: int, max_hp: int, boss: bool = false) -> Size:
	if amount <= 0 or max_hp <= 0:
		return Size.NORMAL
	var share := float(amount) / max_hp
	if share >= (BOSS_MEGA_SHARE if boss else MEGA_SHARE):
		return Size.MEGA
	return Size.BIG if share >= (BOSS_BIG_SHARE if boss else BIG_SHARE) else Size.NORMAL
