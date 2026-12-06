extends SceneTree
## D-255: captura a barra real do Stonekeeper com o efeito da pedra destacada.
## Uso: Godot --path . --resolution 816x624 --script res://tools/capture_stone_vendor.gd

const OUT := "res://captures/casting_stones/vendor_stonekeeper.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SurvivalState.SAVE_PATH = "user://capture_stone_vendor_%d.json" % OS.get_process_id()
	SurvivalState.reset()
	var seed := 0
	for s in range(1, 400):
		var lay := SurvivalStrata.layout(s, 1, false)
		for npc: Dictionary in lay.get("stone_npcs", []):
			if String(npc.kind) == "stonekeeper":
				seed = s
				break
		if seed > 0:
			break
	SurvivalState.patch({"seed": seed, "macca": 1000})
	var w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 40:
		await process_frame
	var enc := SurvivalCastingStones.encounter_id(1, "stonekeeper")
	var rec := SurvivalState.ensure_stone_encounter(enc, "stonekeeper")
	w.active_event = {"id": enc, "kind": "stonekeeper", "name": "THE STONEKEEPER", "pages": [""]}
	w.event_open = true
	w.event_index = 0
	w.event_feedback = w._stone_intro("stonekeeper", rec)
	w._redraw()
	for _i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT))
	print("saved ", OUT, " ", img.get_size())
	w.queue_free()
	SurvivalState.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalState.SAVE_PATH))
	quit(0)
