extends SceneTree
## D-230: luta contra cada Animal com o Fallen só reagindo (sem timing): a IA do Animal precisa lançar o kit
## inteiro sem erro de script e sem travar. Registra quais magias do kit foram anunciadas.
const SANDBOX := preload("res://tests/progress_sandbox.gd")


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _run() -> void:
	var fails := 0
	var used_all := {}
	var ids := SurvivalData.animal_ids()
	for k in ids.size() * 3:
		var id: String = ids[k % ids.size()]
		SurvivalState.reset(true, "fallen")
		SurvivalState.patch({"seed": 11 + k, "stratum": 1 + k % 5, "encounter_id": id, "encounter_instance": "%s#%d" % [id, k + 2],
				"fallen_hp": 9999, "gains": {"max_hp": 9999, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 0}})
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		var announced := {}
		var frames := 0
		var last_mode := ""
		var stuck := 0
		while frames < 4000:
			frames += 1
			await process_frame
			if b.hud == null:
				continue
			var m: String = b.hud.mode
			if m == last_mode:
				stuck += 1
			else:
				stuck = 0
				last_mode = m
			var sk: StringName = b._announced_skill if "_announced_skill" in b else &""
			if sk != &"":
				announced[sk] = true
			match m:
				"plan", "command":
					b.submit_plan(b._commands(b._fallen).find("PASS"))
					b.exec_plan()
				"react": b.answer_reaction(false)
				"target": b.submit_target(b.first_living_target())
				"continue", "announce": b.proceed()
				"timing", "counter": b.handle_confirm()
			if m == "result" or m == "death":
				break # luta acabou (vitória/derrota): nada mais a exercitar
			if m == "offer":
				b.answer_offer(false) # a oferta de recrutar espera entrada do jogador
			if b.state != null and b.state.round_number >= 14:
				break
			if stuck > 900:
				print("STUCK in mode %s (%s)" % [m, id])
				fails += 1
				break
		var f: BattleUnit = b.hud.opponents[0]
		var kit := Array(f.skills)
		for s in announced:
			used_all[s] = true
		print("%s kit=%d announced=%s round=%d frames=%d" % [id, kit.size(), str(announced.keys()), b.state.round_number, frames])
		b.queue_free()
		for _i in 5:
			await process_frame
	print("ANNOUNCED OVERALL: ", used_all.keys())
	print("SOAK fails=%d" % fails)
	quit(1 if fails > 0 else 0)
