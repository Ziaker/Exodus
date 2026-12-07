extends SceneTree
## D-255: smoke do fluxo real de ITEM com uma pedra de skill e uma de prece.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class StoneBattle extends "res://scripts/survival/survival_battle.gd":
	var scripted: Array[BattleUnit] = []
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _skill_attack_timing(_a: BattleUnit, _b: BattleUnit, marks: Array[float], _auto: bool) -> Array[int]:
		var out: Array[int] = []
		for _m in marks: out.append(BattleMath.RhythmResult.POINT)
		return out
	func _skill_defense_timing(_d: BattleUnit, _a: BattleUnit, marks: Array[float], _paid: bool) -> Array[int]:
		var out: Array[int] = []
		for _m in marks: out.append(BattleMath.RhythmResult.MISS)
		return out
	func _pause_result() -> void: return
	func _await_confirm(_k: String) -> void: return
	func _wait_target(_side: String = "enemy") -> BattleUnit:
		return scripted.pop_front() if not scripted.is_empty() else null
	func _pick_ally() -> BattleUnit:
		return scripted.pop_front() if not scripted.is_empty() else null

var checks := 0
var failed := false
var b: StoneBattle
var hero: BattleUnit
var ally: BattleUnit
var foes: Array[BattleUnit] = []


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failed = true
		printerr("FAIL: " + why)
		print("FAIL: ", why)


func _run() -> void:
	SurvivalState.reset()
	var ally_member := SurvivalAllies.yoch_member("m1")
	ally_member["pp"] = 3
	SurvivalState.patch({
		"seed": 1, "encounter_id": "beelzebub", "encounter_instance": "beelzebub",
		"party": [ally_member],
		"casting_stone_ignoma": 1, "casting_stone_refuah": 1,
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40},
	})
	BattleUnit.damage_multiplier = 1.0
	b = StoneBattle.new()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 30:
		await process_frame
	b.casting_stone_variant = "NONE"
	hero = b._fallen
	ally = b._ally
	for u: BattleUnit in b.state.units:
		if not u.is_player: foes.append(u)
	for u in [hero, ally]:
		u.stats.max_hp = 500
		u.current_hp = 500
		u.stats.max_en = 80
		u.current_en = 80
	for f in foes:
		f.stats.max_hp = 500
		f.current_hp = 500
		f.stats.defense = 1
		f.stats.mef = 1
		f.stats.atk = 0
		f.stats.mak = 0
		f.stats.es_bearer = false
		f.current_es = 0
		f.es_broken = true
		f.acts_available = 0
	b._refresh_all()
	b.hud.mode = "busy"

	var hp0 := hero.current_hp
	var en0 := hero.current_en
	var acts0 := 4
	hero.acts_available = acts0
	hero.turn_open_acts = acts0
	hero.turn_acted = false
	b.turn_owner = hero
	b.hud.mode = "plan"
	b.scripted.assign([foes[0]])
	var done := [false, false]
	var call := func() -> void:
		var ok: bool = await b._execute_command(hero, "ITEM")
		done[0] = true
		done[1] = ok
	call.call()
	for _i in 600:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find("casting_stone_ignoma")
			if at >= 0: b.submit_item(at)
		elif b.hud != null and b.hud.mode == "target":
			var units: Array = b.target_units()
			var at: int = units.find(foes[0])
			if at >= 0: b.submit_target(at)
		if done[0]: break
		await process_frame
	check(bool(done[1]), "IGNOMA stone cast resolved")
	check(int(SurvivalState.data().get("casting_stone_ignoma", 0)) == 0, "IGNOMA stone consumed")
	# D-255 (613c356): toda pedra custa 1 ACT fixo, inclusive IGNOMA.
	check(hero.acts_available == acts0 - 1, "IGNOMA stone paid 1 ACT (got %d)" % hero.acts_available)
	check(hero.current_hp == hp0 and hero.current_en == en0, "IGNOMA stone paid no HP/EN")
	check(foes[0].current_hp < 500, "IGNOMA stone dealt damage")

	# Prece em pedra: Yoch (PP) usa Refuah sem perder PP.
	hero.current_hp = 400
	ally.current_pp = 3
	ally.acts_available = 4
	ally.turn_open_acts = 4
	ally.turn_acted = false
	b.turn_owner = ally
	b.hud.mode = "plan"
	b.scripted.assign([hero])
	var done2 := [false, false]
	var call2 := func() -> void:
		var ok: bool = await b._execute_command(ally, "ITEM")
		done2[0] = true
		done2[1] = ok
	call2.call()
	for _i in 600:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find("casting_stone_refuah")
			if at >= 0: b.submit_item(at)
		elif b.hud != null and b.hud.mode == "target":
			var units: Array = b.target_units()
			var at: int = units.find(hero)
			if at >= 0: b.submit_target(at)
		if done2[0]: break
		await process_frame
	check(bool(done2[1]), "REFUAH stone cast resolved")
	check(int(SurvivalState.data().get("casting_stone_refuah", 0)) == 0, "REFUAH stone consumed")
	check(hero.current_hp == 420, "REFUAH stone healed 20 (got %d)" % hero.current_hp)
	check(ally.current_pp == 3, "REFUAH stone paid no PP (got %d)" % ally.current_pp)
	check(ally.acts_available == 3, "REFUAH stone paid 1 ACT (got %d)" % ally.acts_available)
	print("SMOKE CHECKS: %d FAILED: %s" % [checks, str(failed)])
	SurvivalState.clear()
	b.queue_free()
	await process_frame
	SANDBOX.end()
	quit(1 if failed else 0)
