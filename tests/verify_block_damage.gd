extends SceneTree
## Item 5 / D-208 (refinamento criador 2026-12-01): elites e mímicas usam match_sp() com o SP
## base dos 7 atributos do principal (sem somar max_es()), evitando inflar ATK/MAK/AGI do
## inimigo na run do Anpu e causar dano absurdo mesmo bloqueando.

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


func _run() -> void:
	# 1) Fallen run (max_es == 0): elite entra com o exato SP do Fallen.
	SurvivalState.reset(false, "fallen")
	var f_seed := 1
	for seed in 100:
		if SurvivalData.is_elite(seed, "pixie", 0):
			f_seed = seed
			break
	SurvivalState.patch({"seed": f_seed, "encounter_id": "pixie"})
	var bf: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	bf.suppress_scene_change = true
	root.add_child(bf)
	for _i in 6:
		await process_frame
	var f_elite: BattleUnit = bf.hud.opponents[0]
	check(f_elite.stats.sp_value() == bf._fallen.stats.sp_value(),
			"Fallen run: elite matches Fallen SP (%d == %d)" % [f_elite.stats.sp_value(), bf._fallen.stats.sp_value()])
	bf.queue_free()
	await process_frame

	# 2) Anpu run (max_es == 48, sp_value == 150): elite/mímica entra com SP base (102), não 150.
	SurvivalState.reset(false, "anpu")
	SurvivalState.patch({"seed": f_seed, "encounter_id": "pixie" + SurvivalFortune.MIMIC_TAG})
	var ba: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	ba.suppress_scene_change = true
	root.add_child(ba)
	for _i in 6:
		await process_frame
	var anpu: BattleUnit = ba._fallen
	var mimic: BattleUnit = ba.hud.opponents[0]
	var expected_sp := anpu.stats.sp_value() - anpu.stats.max_es()
	check(anpu.stats.max_es() == 48 and anpu.stats.sp_value() == 150,
			"Anpu starts at 150 SP including 48 ES (got sp=%d es=%d)" % [anpu.stats.sp_value(), anpu.stats.max_es()])
	check(mimic.stats.sp_value() == expected_sp,
			"Anpu run: mimic/elite enters at base 7-stat SP %d (not %d)" % [mimic.stats.sp_value(), anpu.stats.sp_value()])

	# 3) Medição real com BLOCK (RhythmResult.BEAM): não dá one-shot nem dano absurdo.
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var total_10 := 0
	var max_10 := 0
	for _i in 100:
		var r := BattleMath.physical_damage(10, mimic.stats.atk, mimic.stats.agi, anpu.stats.defense,
				mimic.stats.sp_value(), anpu.stats.sp_value(), rng)
		var d := BattleMath.scaled_damage(int(r.amount), BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.BEAM)
		total_10 += d
		if d > max_10:
			max_10 = d
	var avg_10 := float(total_10) / 100.0
	check(avg_10 <= 10.0 and max_10 < anpu.stats.max_hp / 2,
			"Blocked pow=10 mimic hit stays reasonable (avg=%.1f max=%d hp=%d)" % [avg_10, max_10, anpu.stats.max_hp])

	var r25 := BattleMath.physical_damage(25, mimic.stats.atk, mimic.stats.agi, anpu.stats.defense,
			mimic.stats.sp_value(), anpu.stats.sp_value(), rng)
	var d25 := BattleMath.scaled_damage(int(r25.amount), BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.BEAM)
	check(d25 < anpu.stats.max_hp,
			"Blocked pow=25 mimic skill does not one-shot Anpu (%d < %d)" % [d25, anpu.stats.max_hp])

	ba.queue_free()
	await process_frame
	print("VERIFY_BLOCK_DAMAGE: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
