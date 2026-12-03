extends SceneTree
## Criador 2026-12-03: humanos genéricos (HUMAN A/B/C) ganham nome de classe sorteado a partir do
## arquétipo de IA que usam, nunca só uma letra.

var failures := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	ProgressStore.save_path_override = "user://human_class_progress.json"
	call_deferred("_run")


func _run() -> void:
	var labels: Array = SurvivalStrata.TEMPERAMENT_LABELS.keys()
	# Função pura: sempre um arquétipo válido, determinística, e sem repetir enquanto sobra algum livre.
	for sd in [1, 7, 42, 977]:
		var used: Array = []
		for slot in 3:
			var c := SurvivalData.human_class_pick(sd, "humans_s1", slot, used)
			check(labels.has(c), "seed %d slot %d: valid archetype (%s)" % [sd, slot, c])
			check(not used.has(c), "seed %d slot %d: no repeat while free (%s in %s)" % [sd, slot, c, used])
			check(c == SurvivalData.human_class_pick(sd, "humans_s1", slot, used), "deterministic")
			used.append(c)
	# Em luta real: nenhum inimigo humano genérico se chama "Human X" e o nome bate com o arquétipo da IA.
	var seen_generic := 0
	for sd in [42, 7, 101, 555, 9001]:
		SurvivalState.reset()
		SurvivalState.patch({"seed": sd, "stratum": 1, "encounter_id": "humans_s1",
			"party": [SurvivalAllies.anubis_member("t")],
			"gains": {"max_hp": 100, "max_en": 30, "atk": 12, "mak": 16, "defense": 5, "mef": 5, "agi": 40}})
		var battle: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		battle.suppress_scene_change = true
		root.add_child(battle)
		for _i in 600:
			if battle.hud != null and battle.hud.mode == "plan":
				break
			if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
				battle.proceed()
			await process_frame
		var names_seen: Array = []
		for foe: BattleUnit in battle.hud.opponents:
			var shown := String(foe.display_name)
			names_seen.append(shown)
			check(not shown.to_upper().begins_with("HUMAN "), "seed %d: no letter-only name (%s)" % [sd, shown])
			if foe.has_meta("human_temperament"):
				seen_generic += 1
				var t := String(foe.get_meta("human_temperament"))
				check(shown.to_upper() == String(SurvivalStrata.TEMPERAMENT_LABELS[t]), "seed %d: name %s matches archetype %s" % [sd, shown, t])
				check(battle.temperament_of(foe) == t, "seed %d: AI uses archetype %s" % [sd, t])
		print("seed %d foes: %s" % [sd, names_seen])
		battle.queue_free()
		await process_frame
	check(seen_generic > 0, "at least one generic human was fought across the seeds")
	print("HUMAN CLASS NAMES: generic=%d failures=%d" % [seen_generic, failures])
	quit(1 if failures > 0 else 0)
