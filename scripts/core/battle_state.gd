class_name BattleState
extends RefCounted

## Round/act bookkeeping. Pure logic so it can be exercised headless.

var units: Array[BattleUnit] = []
var round_number: int = 0
var turn_order: Array[BattleUnit] = []
var turn_index: int = 0

func add_unit(unit: BattleUnit) -> void:
	units.append(unit)

func alive_units() -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for unit in units:
		if unit.is_alive():
			result.append(unit)
	return result

func strongest_opposite(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for other in units:
		if not other.is_alive() or other.is_player == unit.is_player:
			continue
		if best == null or other.current_sp > best.current_sp:
			best = other
	return best

## D-143 (2.5 DREAD): rodada em que os inimigos agem primeiro (0 = nunca).
var foes_first_round := 0

func start_round() -> void:
	round_number += 1
	turn_order.clear()
	for unit in units:
		if not unit.is_alive():
			continue
		# D-193: o ES quebrado volta antes de qualquer ação da rodada.
		unit.es_round_start()
		# D-005: 2 fresh acts + stored acts + dominance bonus, capped at 4.
		# Excess is deferred back into the stock instead of being discarded.
		var acts := 2 + unit.stored_acts
		var rival := strongest_opposite(unit)
		if rival != null and BattleMath.dominance_ratio(unit.current_sp, rival.current_sp) \
			> BattleMath.THRESHOLD_RATIO:
			acts += 1
		unit.stored_acts = 0
		unit.acts_available = clampi(acts, 0, BattleMath.MAX_AVAILABLE_ACTS)
		unit.turn_open_acts = unit.acts_available
		unit.turn_acted = false
		unit.store_acts(maxi(0, acts - BattleMath.MAX_AVAILABLE_ACTS))
		turn_order.append(unit)
	turn_order.sort_custom(_faster_first)
	# D-143 (2.5 DREAD, Survival): nesta rodada os inimigos agem antes de todos os heróis.
	if round_number == foes_first_round:
		var foes: Array[BattleUnit] = []
		var heroes: Array[BattleUnit] = []
		for unit in turn_order:
			if unit.is_player:
				heroes.append(unit)
			else:
				foes.append(unit)
		turn_order = foes + heroes
	turn_index = 0


## D-204 AK: o SLOW aplicado no meio do round manda o alvo para o fim da ordem já neste round.
func act_last(unit: BattleUnit) -> void:
	var at := turn_order.find(unit)
	if at < 0:
		return
	if turn_index >= turn_order.size():
		turn_index = 0
	turn_order.remove_at(at)
	if at < turn_index:
		turn_index -= 1
	turn_order.append(unit)


## D-204 IMIUT: a alma entra no round em andamento pela AGI; se a vez dela já passou, age no fim.
## Recebe os ACT de um round normal.
func join_now(unit: BattleUnit) -> void:
	add_unit(unit)
	var rival := strongest_opposite(unit)
	var acts := 2
	if rival != null and BattleMath.dominance_ratio(unit.current_sp, rival.current_sp) > BattleMath.THRESHOLD_RATIO:
		acts += 1
	unit.acts_available = clampi(acts, 0, BattleMath.MAX_AVAILABLE_ACTS)
	unit.turn_open_acts = unit.acts_available
	unit.turn_acted = false
	var slot := 0
	while slot < turn_order.size() and not _faster_first(unit, turn_order[slot]):
		slot += 1
	if slot < turn_index:
		turn_order.append(unit)
	else:
		turn_order.insert(slot, unit)


## Creator 2026-11-23: fastest first; equal AGI goes to the higher SP at the start of
## the round. Equal AGI and SP has no rule yet (PENDENTE).
func _faster_first(a: BattleUnit, b: BattleUnit) -> bool:
	# D-106 SLOW (FROST BREATH): a slowed unit acts after everyone who is not.
	if a.has_status(&"slow") != b.has_status(&"slow"):
		return b.has_status(&"slow")
	if a.effective_agi() != b.effective_agi():
		return a.effective_agi() > b.effective_agi()
	return a.current_sp > b.current_sp


## Creator 2026-11-23 (replaces D-044's A,A,B,B): each call is a new turn. The next
## combatant in speed order with acts left takes it, runs the whole queue it plans
## (two queued attacks spend both acts in that one turn) and hands over; the cycle
## repeats until nobody has acts, e.g. Fallen > enemy > Yoch > enemy > Fallen.
## Reactions still spend from the same act pool.
func next_actor() -> BattleUnit:
	var scanned: int = 0
	while scanned < turn_order.size():
		if turn_index >= turn_order.size():
			turn_index = 0
		var unit := turn_order[turn_index]
		turn_index += 1
		scanned += 1
		if unit.is_alive() and unit.acts_available > 0:
			return unit
	return null


func end_round() -> void:
	for unit in units:
		if unit.slow_ends_round:
			unit.remove_status(&"slow")  # D-204 AK: "até o fim do round"
		if unit.has_status(&"drowsy"):
			unit.remove_status(&"drowsy")
		if unit.has_status(&"shesasa_bound"):
			unit.remove_status(&"shesasa_bound")
		unit.seshen_magi_penalty = 0
		if unit.is_alive():
			unit.recover_en(0.2)
			unit.es_round_end()
			if unit.acts_available > 0:
				unit.store_acts(unit.acts_available)
				unit.acts_available = 0


## Creator 2026-11-23: the battle ends as soon as Fallen falls, even with the ally up
## (death cutscene, then the title screen).
func fallen_fell() -> bool:
	for unit in units:
		if unit.is_fallen and not unit.is_alive():
			return true
	return false


func is_over() -> bool:
	if fallen_fell():
		return true
	var players_alive := false
	var enemies_alive := false
	for unit in units:
		if not unit.is_alive():
			continue
		if unit.is_player:
			players_alive = true
		else:
			enemies_alive = true
	return not players_alive or not enemies_alive


func player_victory() -> bool:
	if fallen_fell():
		return false
	for unit in units:
		if not unit.is_player and unit.is_alive():
			return false
	return true
