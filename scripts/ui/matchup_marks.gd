class_name MatchupMarks
extends RefCounted
## The arrows on the waiting enemies for one of your heroes, while preparing.

var _shown: CardInstance


## The board was built anew: nothing is marked.
func reset() -> void:
	_shown = null


## `look` makes a sim with the enemies of the fight; only asked when the hero changes.
func show_for(hero: CardInstance, board: BoardView, look: Callable) -> void:
	if hero != null and (hero.is_you or hero.data == null or hero.data.kind != CardData.Kind.HERO):
		hero = null
	if hero == _shown:
		return
	_shown = hero
	var sim: BattleSim = look.call() if hero != null else null
	var mine: BattleUnit = RunState.preview_unit(hero) if hero != null else null
	for enemy: EncounterSlot in RunState.current_encounter().enemies:
		if enemy == null or enemy.unit == null:
			continue
		var token := board.token_on(enemy.cell)
		if token == null or not token.is_enemy():
			continue
		var how := 0
		if hero != null:
			for unit in sim.units:
				if unit.team == BattleSim.Team.ENEMY and unit.cell == enemy.cell:
					how = Matchup.of_hero(sim, mine, unit)
		token.set_matchup(how)
