extends SceneTree
## Vídeo real com TODOS os NPCs que o mundo gera (lista em captures/npc_survey.txt, de tools/survey_npcs.gd): para cada um o
## jogador anda com as ações reais (request FORWARD/TURN), chega ao lado, vira, se afasta, vira de volta, gira. Nada de câmera forçada.
## Rodar: Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 30 --write-movie captures/npc_all.avi -s tools/capture_npc_all.gd
const SANDBOX := preload("res://tests/progress_sandbox.gd")
var w: Control
var label: Label


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _idle(max_frames: int = 90) -> void:
	await process_frame
	var n := 0
	while w.busy and n < max_frames:
		await process_frame
		n += 1


func _act(a: int, wait_after: int = 2) -> void:
	await _idle()
	w.request(a)
	await process_frame
	await _idle()
	await _frames(wait_after)


func _entries() -> Array:
	var out: Array = []
	var f := FileAccess.open("res://captures/npc_survey.txt", FileAccess.READ)
	while f != null and not f.eof_reached():
		var line := f.get_line()
		if not line.begins_with("NPC ") or not " -> [" in line:
			continue
		var name := line.substr(4, line.find(" -> [") - 4)
		var rest := line.substr(line.find(" -> [") + 5).trim_suffix("]")
		var p := rest.split(", ")
		out.append({"file": name, "stratum": int(p[0]), "seed": int(p[1]), "id": String(p[2]).trim_prefix("\"").trim_suffix("\"")})
	return out


func _line_start(npc: Dictionary) -> Array:
	# melhor ponto de partida: reta livre (andável) até o NPC, preferindo 4 tiles e parede atrás
	var best := []
	var best_score := -1
	for d in 4:
		for dist in [4, 3, 2]:
			var ok := true
			for k in range(dist, 0, -1):
				var from: Vector2i = npc.cell - w.DIRS[d] * (k + 1)
				var to: Vector2i = npc.cell - w.DIRS[d] * k
				if w.is_wall(to) or not w._can_step(from, to):
					ok = false
			var c: Vector2i = npc.cell - w.DIRS[d] * dist
			if not ok or w.is_wall(c):
				continue
			var score: int = dist * 2 + (1 if w.is_wall(c - w.DIRS[d]) else 0)
			if score > best_score:
				best_score = score
				best = [c, d, dist]
	return best


func _run() -> void:
	ProgressStore.save_path_override = "user://capture_npc_all.json"
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	label = Label.new()
	label.position = Vector2(14, 468)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	var entries := _entries()
	print("NPCs na lista: ", entries.size())
	var idx := 0
	var skipped: Array = []
	for e in entries:
		idx += 1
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
			skipped.append(e.id)
			w.queue_free()
			await process_frame
			continue
		var st := _line_start(npc)
		if st.is_empty():
			skipped.append(String(e.id) + "(sem reta livre)")
			w.queue_free()
			await process_frame
			continue
		label.text = "%d/%d  %s  [estrato %d · semente %d]  %s" % [idx, entries.size(), String(e.id), e.stratum, e.seed, String(npc.get("role", ""))]
		w.cell = st[0]
		w.facing = st[1]
		w._snap_to_state()
		w.refresh_front_picture()
		await _frames(30)
		var sp: Sprite3D = w.npc_sprites[w._npc_key(npc)]
		var on_screen: bool = not w.camera.is_position_behind(sp.global_position) and Rect2(Vector2.ZERO, Vector2(816, 500)).has_point(w.camera.unproject_position(sp.global_position))
		print("CLIP %d %s start_frame=%d dist=%d visible_at_start=%s" % [idx, e.id, Engine.get_frames_drawn(), st[2], on_screen])
		# andar até ficar ao lado (ações reais)
		for _s in int(st[2]) - 1:
			await _act(w.Act.FORWARD)
		await _frames(45)
		print("CLIP %d adjacent_frame=%d picture_visible=%s sprite_visible=%s" % [idx, Engine.get_frames_drawn(), w.npc_picture.visible, sp.visible])
		# virar as costas, andar 2 tiles, virar de volta e olhar de longe
		await _act(w.Act.TURN_BACK)
		await _act(w.Act.FORWARD)
		await _act(w.Act.FORWARD)
		await _act(w.Act.TURN_BACK)
		await _frames(30)
		# girar no lugar e voltar a encarar o NPC
		await _act(w.Act.TURN_RIGHT)
		await _frames(10)
		await _act(w.Act.TURN_LEFT)
		await _frames(25)
		w.queue_free()
		await process_frame
	print("pulados: ", skipped)
	ProgressStore.clear()
	quit(0)
