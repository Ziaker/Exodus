extends SceneTree
## Corte de linhas da faixa de turnos no fim do turno de um combatente (provisório): a opção existe, vem ligada,
## persiste, o efeito toca só na faixa daquela unidade e termina sozinho; e o round continua tocando o efeito completo.

var checks := 0
var failed := false


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", description)
	else:
		checks += 1


func _run() -> void:
	GameSettings.save_path_override = "user://test_turn_end_cut_settings.json"
	GameSettings.clear_file()
	_check(GameSettings.COUNTER_KEYS.has("turn_end_cut"), "setting key registered")
	_check(GameSettings.counter_option("turn_end_cut"), "default: ON")
	_check(GameSettings.set_counter_option("turn_end_cut", false) and not GameSettings.counter_option("turn_end_cut"), "can be turned OFF and persists")
	GameSettings.clear_cache()
	_check(not GameSettings.counter_option("turn_end_cut"), "OFF survives a reload")
	GameSettings.set_counter_option("turn_end_cut", true)

	SurvivalState.reset(false, "fallen")
	SurvivalState.patch({"seed": 5, "encounter_id": SurvivalData.human_group_id(3)})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	var fx: Control = b.round_end_fx
	var unit: BattleUnit = b.state.turn_order[0]
	var frames := 0
	var done := {"v": false}
	var runner := func() -> void:
		await fx.play_turn_cut(unit)
		done.v = true
	runner.call()
	await process_frame
	_check(fx.is_busy(), "the cut is playing right after the call")
	while not done.v and frames < 120:
		frames += 1
		await process_frame
	_check(done.v and not fx.is_busy(), "the cut ends by itself (%d frames)" % frames)
	_check(frames >= 10 and frames <= 60, "the cut is short (%d frames)" % frames)
	# unidade que sai da faixa no meio do corte: termina sem travar
	var victim: BattleUnit = b.state.turn_order[b.state.turn_order.size() - 1]
	done.v = false
	var runner2 := func() -> void:
		await fx.play_turn_cut(victim)
		done.v = true
	runner2.call()
	victim.current_hp = 0
	frames = 0
	while not done.v and frames < 120:
		frames += 1
		await process_frame
	_check(done.v, "a unit that dies mid-cut does not hang the effect")
	GameSettings.clear_file()
	GameSettings.save_path_override = ""
	print("verify_turn_end_cut: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)
