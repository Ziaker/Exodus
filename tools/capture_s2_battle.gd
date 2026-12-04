extends SceneTree
## Captura janelada de batalhas do Estrato 2: inimigo comum e Guardião (fundo = arena do Santuário).


func _initialize() -> void:
	call_deferred("_run")


func _shot(encounter: String, file: String, cell: Variant = null) -> void:
	SurvivalState.reset(false, "fallen")
	SurvivalState.patch({"seed": 7, "stratum": 2, "authored_second": true, "encounter_id": encounter, "encounter_instance": encounter})
	if cell != null:
		SurvivalState.patch({"cell": cell, "facing": 1})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 90:
		await process_frame
	var path := ProjectSettings.globalize_path("res://captures/%s.png" % file)
	root.get_texture().get_image().save_png(path)
	print("CAPTURED: ", path)
	b.queue_free()
	await process_frame


func _run() -> void:
	var map = load("res://scripts/survival/sanctuary_of_the_other_map.gd")
	var o: Vector2i = map.origin()
	var data := load("res://assets/generated/survival/sanctuary_of_the_other/visual.tres") as JSON
	var seen := {}
	var foe := String(SurvivalData.stratum_enemy_defs(7, 2, true)[0].id)
	for item: Array in data.data.zona_por_celula:
		var zone := String(item[2])
		if seen.has(zone):
			continue
		seen[zone] = true
		await _shot(foe, "s2_room_%s" % zone, [o.x + int(item[0]), o.y - int(item[1])])
	await _shot(SurvivalStrata.warden_of(2), "s2_battle_warden")
	quit(0)
