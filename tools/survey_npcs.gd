extends SceneTree
## Levanta quais NPCs (papel/tipo/figura) o mundo realmente gera por estrato e semente. Uso: Godot --headless -s tools/survey_npcs.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var seen := {}
	for stratum in [1, 2, 3, 4, 5]:
		for seed in range(1, 25):
			SurvivalState.reset(true)
			SurvivalState.patch({"seed": seed, "stratum": stratum, "enemies": []})
			var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
			w.battle_scene = ""
			root.add_child(w)
			await process_frame
			for npc in w.npcs:
				var key := String(npc.get("picture", "")).get_file()
				if not seen.has(key):
					seen[key] = [stratum, seed, String(npc.get("id", ""))]
			w.queue_free()
			await process_frame
	for k in seen:
		print("NPC ", k, " -> ", seen[k])
	print("EVENT_DEFS: ", SurvivalData.EVENT_DEFS.keys())
	quit(0)
