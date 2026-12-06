extends SceneTree
## D-255: grava o protótipo C (ou A/B) do arremesso na arena/HUD reais.
## Cenários: enemy (IGNOMA), self (MEND), ally (Refuah), magen (1 aliado), thunder (1 inimigo).
## Uso:
##   Godot --path . --resolution 816x624 --fixed-fps 30 \
##     --write-movie captures/casting_stones/C_<cenario>.avi \
##     --script res://tools/record_casting_stone_variants.gd -- C <cenario>

const OUT_DIR := "res://captures/casting_stones/"

class RecBattle extends "res://scripts/survival/survival_battle.gd":
	var scripted: Array[BattleUnit] = []
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _maybe_player_reaction(_d: BattleUnit, _a: BattleUnit) -> bool: return false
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

var b: RecBattle
var hero: BattleUnit
var ally: BattleUnit
var foes: Array[BattleUnit] = []
var variant := "C"
var scenario := "enemy"


func _initialize() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	variant = String(args[0]) if args.size() > 0 else "C"
	scenario = String(args[1]) if args.size() > 1 else "enemy"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	SurvivalState.SAVE_PATH = "user://record_casting_stone_%d.json" % OS.get_process_id()
	SurvivalState.reset()
	var yoch := SurvivalAllies.yoch_member("m1")
	yoch["pp"] = 6
	SurvivalState.patch({
		"seed": 1, "encounter_id": "beelzebub", "encounter_instance": "beelzebub",
		"party": [yoch],
		"casting_stone_ignoma": 3, "casting_stone_mend": 3,
		"casting_stone_refuah": 3, "casting_stone_magen": 3,
		"casting_stone_thunder_call": 3,
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40},
	})
	BattleUnit.damage_multiplier = 1.0
	b = RecBattle.new()
	b.suppress_scene_change = true
	root.add_child(b)
	await _frames(30)
	b.casting_stone_variant = variant
	b.rng.seed = 12345
	b.run_rng.seed = 12345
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
	match scenario:
		"self":
			hero.current_hp = 400
		"ally":
			ally.current_hp = 400
	b._refresh_all()
	b.hud.mode = "busy"
	await _wait(1.0)
	match scenario:
		"enemy":
			await _cast_stone("casting_stone_ignoma", foes[0])
		"self":
			await _cast_stone("casting_stone_mend", hero)
		"ally":
			await _cast_stone("casting_stone_refuah", ally)
		"magen", "allies":
			await _cast_stone("casting_stone_magen", ally)
		"thunder":
			await _cast_stone("casting_stone_thunder_call", foes[0])
	await _wait(2.4)
	SurvivalState.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalState.SAVE_PATH))
	quit(0)


func _cast_stone(item_id: String, target: BattleUnit) -> void:
	hero.acts_available = 4
	hero.turn_open_acts = 4
	hero.turn_acted = false
	b.turn_owner = hero
	b.hud.mode = "plan"
	b.scripted.clear()
	if target != null:
		b.scripted.append(target)
	var done := [false, false]
	var call := func() -> void:
		done[1] = await b._execute_command(hero, "ITEM")
		done[0] = true
	call.call()
	var item_done := false
	var target_done := false
	for _i in 900:
		if b.hud != null and b.hud.mode == "item" and not item_done:
			var at: int = b.item_ids.find(item_id)
			if at >= 0:
				b.hud.command_index = at
				b._refresh_all()
				await _wait(1.4)
				if b.hud != null and b.hud.mode == "item":
					b.submit_item(at)
					item_done = true
		elif b.hud != null and b.hud.mode == "target" and not target_done:
			var units: Array = b.target_units()
			var at: int = units.find(target)
			if at >= 0:
				b.hud.target = at
				b._refresh_all()
				await _wait(1.0)
				if b.hud != null and b.hud.mode == "target":
					b.submit_target(at)
					target_done = true
		if done[0]: break
		await process_frame
	b.hud.mode = "busy"
	b._refresh_all()
