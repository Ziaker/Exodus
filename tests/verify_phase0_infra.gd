extends SceneTree
## Fase 0 (D-221 + infra de motor):
## 1) D-221: AnimalEgyptianFX e DuatFX avançam de forma contínua/fluida, sem quantização 10 FPS.
## 2) BattleMath.physical_damage com flat_power=true não soma ATK/MAK do atacante (e com untyped=true dá power puro).
## 3) SkillFx.fx_cond_met com req_venom=true exige alvo vivo com venom_stacks > 0.
## 4) PlayableController + PlayableHUD com target_side="any" inclui opponents + players e destaca corretamente.
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _unit(id: StringName, hp: int, atk: int, def_val: int, player := false) -> BattleUnit:
	var s := UnitStats.new()
	s.max_hp = hp
	s.max_en = 30
	s.atk = atk
	s.mak = atk
	s.defense = def_val
	s.mef = def_val
	s.agi = 8
	return BattleUnit.new(id, String(id), s, player)


func _run() -> void:
	_test_fluid_egyptian_vfx()
	_test_flat_power_damage()
	_test_req_venom_cond()
	await _test_any_targeting()
	print("VERIFY_PHASE0_INFRA: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_fluid_egyptian_vfx() -> void:
	var anim := AnimalEgyptianFX.new()
	var duat := DuatFX.new()
	check(not anim.has_method("_quantized"), "AnimalEgyptianFX removed _quantized (D-221)")
	check(not duat.has_method("_quantized"), "DuatFX removed _quantized (D-221)")
	var foe := _unit(&"foe_fx", 40, 10, 5, false)
	duat.advance(0.10)
	duat.play_ak(foe)
	var e := duat._effects[0]
	duat.advance(0.43)
	var age_a: float = duat._age(e)
	duat.advance(0.05)
	var age_b: float = duat._age(e)
	check(absf(age_a - 0.43) < 0.001, "DuatFX _age tracks continuous sub-frame time 0.43 (got %.4f)" % age_a)
	check(absf(age_b - 0.48) < 0.001, "DuatFX _age tracks continuous sub-frame time 0.48 (got %.4f)" % age_b)
	check(not is_equal_approx(age_a, age_b), "DuatFX does not quantize 0.43 and 0.48 to 0.4 (D-221)")
	anim.advance(0.20)
	anim.play_seger(foe)
	anim.advance(0.55)
	check(absf((anim.time - float(anim._effects[0].at)) - 0.55) < 0.001,
		"AnimalEgyptianFX tracks continuous sub-frame age 0.55 without 10 FPS clamp")
	anim.free()
	duat.free()


func _test_flat_power_damage() -> void:
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 42
	rng_b.seed = 42
	var res_low: Dictionary = BattleMath.physical_damage(25, 5.0, 8, 6, 100, 100, rng_a, false, true)
	var res_high: Dictionary = BattleMath.physical_damage(25, 50.0, 8, 6, 100, 100, rng_b, false, true)
	check(is_equal_approx(float(res_low.base), 19.0), "flat_power=true computes base = power - def (25 - 6 = 19, got %.2f)" % float(res_low.base))
	check(is_equal_approx(float(res_low.base), float(res_high.base)) and int(res_low.amount) == int(res_high.amount),
		"flat_power=true ignores attacker ATK/MAK completely (ATK 5 == ATK 50)")
	var res_zero: Dictionary = BattleMath.physical_damage(15, 99.0, 8, 20, 100, 100, rng_a, false, true)
	check(is_equal_approx(float(res_zero.base), 0.0), "flat_power=true clamps base at 0 when DEF >= power")
	var res_untyped: Dictionary = BattleMath.physical_damage(25, 50.0, 8, 99, 100, 100, rng_a, true, true)
	check(is_equal_approx(float(res_untyped.base), 25.0), "flat_power=true + untyped=true uses pure power=25")


func _test_req_venom_cond() -> void:
	var u := _unit(&"v_target", 40, 10, 5, false)
	var fx := {"req_venom": true}
	check(not SkillFx.fx_cond_met(fx, null, false), "req_venom fails on null target")
	u.venom_stacks = 0
	check(not SkillFx.fx_cond_met(fx, u, false), "req_venom fails when venom_stacks == 0")
	u.venom_stacks = 2
	check(SkillFx.fx_cond_met(fx, u, false), "req_venom passes when alive and venom_stacks > 0")
	u.current_hp = 0
	check(not SkillFx.fx_cond_met(fx, u, false), "req_venom fails when target is dead")


func _test_any_targeting() -> void:
	var ctrl_script: Script = load("res://scripts/battle/playable_controller.gd")
	var b = ctrl_script.new()
	root.add_child(b)
	for _i in 10:
		await process_frame
	b.target_side = "any"
	var all_targets: Array[BattleUnit] = b.target_units()
	var expected_size: int = b.hud.opponents.size() + b.hud.players.size()
	check(all_targets.size() == expected_size and expected_size >= 4, "target_side='any' returns opponents + players")
	check(all_targets[0] == b.hud.opponents[0], "First targets in 'any' are opponents")
	check(all_targets[b.hud.opponents.size()] == b.hud.players[0], "Players follow opponents in 'any'")
	b.hud.mode = "target"
	b.hud.target = b.hud.opponents.size()
	var player_marks: Dictionary = b.hud.mark_targets()
	check(player_marks.has("player:0") and not player_marks.has("enemy:0"),
		"HUD mark_targets highlights player:0 when cursor is on ally in 'any' mode")
	b.hud.target = 0
	var enemy_marks: Dictionary = b.hud.mark_targets()
	check(enemy_marks.has("enemy:0") and not enemy_marks.has("player:0"),
		"HUD mark_targets highlights enemy:0 when cursor is on foe in 'any' mode")
	b._target_filter_skill = &""
	b.queue_free()
	await process_frame
