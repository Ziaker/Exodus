extends SceneTree
## Toda batalha do Estrato 2 (mapa autoral) usa o fundo do Santuário como arena, não só a dos gêmeos.

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _arena_for(encounter: String) -> bool:
	SurvivalState.reset(false, "fallen")
	SurvivalState.patch({"seed": 7, "stratum": 2, "authored_second": true, "encounter_id": encounter, "encounter_instance": encounter})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 120:
		await process_frame
	var found: bool = b.stage != null and b.stage.get_node_or_null("SanctuaryArena") != null
	b.queue_free()
	await process_frame
	return found


func _run() -> void:
	var common := String(SurvivalData.stratum_enemy_defs(7, 2, true)[0].id)
	var ok_common: bool = await _arena_for(common)
	var ok_warden: bool = await _arena_for(SurvivalStrata.warden_of(2))
	print("common foe arena: ", ok_common, " | warden arena: ", ok_warden)
	failed = not (ok_common and ok_warden)
	print("verify_s2_battle_arena: ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)
