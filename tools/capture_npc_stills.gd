extends SceneTree
## Fotos (PNG) do NPC ao lado do jogador, com a HUD inteira (lua incluída), para inspeção de recorte e de texto.
## Rodar (janela): Godot_v4.7.2-stable_win64_console.exe --path . -s tools/capture_npc_stills.gd -- <quantos> <saltar>
const SANDBOX := preload("res://tests/progress_sandbox.gd")
var w: Control


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _idle() -> void:
	await process_frame
	var n := 0
	while w.busy and n < 90:
		await process_frame
		n += 1


func _entries() -> Array:
	var out: Array = []
	var f := FileAccess.open("res://captures/npc_survey.txt", FileAccess.READ)
	while f != null and not f.eof_reached():
		var line := f.get_line()
		if not line.begins_with("NPC ") or not " -> [" in line:
			continue
		var rest := line.substr(line.find(" -> [") + 5).trim_suffix("]")
		var p := rest.split(", ")
		out.append({"file": line.substr(4, line.find(" -> [") - 4), "stratum": int(p[0]), "seed": int(p[1]), "id": String(p[2]).trim_prefix("\"").trim_suffix("\"")})
	return out


func _run() -> void:
	ProgressStore.save_path_override = "user://capture_npc_stills.json"
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 10
	var skip := int(args[1]) if args.size() > 1 else 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/stills"))
	var done := 0
	var idx := 0
	for e in _entries():
		idx += 1
		if idx <= skip or done >= count:
			continue
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": int(e.seed), "stratum": int(e.stratum), "enemies": []})
		w = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		root.add_child(w)
		await _frames(3)
		w.enemies_enabled = false
		var npc: Dictionary = {}
		for n in w.npcs:
			if String(n.get("id", "")) == String(e.id):
				npc = n
		if npc.is_empty() or not w.npc_sprites.has(w._npc_key(npc)):
			w.queue_free()
			await process_frame
			continue
		var placed := false
		for d in 4:
			var c: Vector2i = npc.cell - w.DIRS[d]
			if not w.is_wall(c) and w._can_step(c, npc.cell):
				w.cell = c
				w.facing = d
				placed = true
				break
		if not placed:
			w.queue_free()
			await process_frame
			continue
		w._snap_to_state()
		w.refresh_front_picture()
		await _frames(40)
		var img := root.get_texture().get_image()
		var path := "res://captures/stills/%03d_%s.png" % [idx, String(e.id)]
		img.save_png(ProjectSettings.globalize_path(path))
		print("STILL ", path, " picture_visible=", w.npc_picture.visible)
		done += 1
		w.queue_free()
		await process_frame
	ProgressStore.clear()
	quit(0)
