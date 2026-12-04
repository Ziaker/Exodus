extends SceneTree
## Para cada uma das 40 salas (5 zonas): quanto tempo até um olho viajante chegar a 3 tiles de quem está no centro dela.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "defeated": [SurvivalStrata.warden_of(1)]})
	SurvivalState.descend()
	var world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var visual = world._sanctuary_visual
	world.set_process(false)
	var tr = visual._travelers
	var wait := {}   # sala -> primeiro segundo em que um olho passa a <= 3 tiles do centro
	var centers := {}
	for room: String in visual._data.salas:
		var c: Array = visual._data.salas[room].centro
		centers[room] = Vector3(float(c[0]), 0.21, -float(c[1]))
	var minutes := 20
	for step in minutes * 60 * 5:
		var time := float(step) / 5.0
		for t in tr.travelers:
			t.tau = time
			var p: Vector3 = t.trajectory.at(time)
			for room: String in centers:
				if not wait.has(room) and p.distance_to(centers[room]) <= 3.0:
					wait[room] = time
	var by_zone := {}
	for room: String in centers:
		var z := room.get_slice("-", 0)
		var w: float = wait.get(room, -1.0)
		by_zone[z] = by_zone.get(z, []) + [w]
	for z in ["I", "II", "III", "IV", "V"]:
		var list: Array = by_zone[z]
		var never := list.filter(func(x: float) -> bool: return x < 0.0).size()
		var seen := list.filter(func(x: float) -> bool: return x >= 0.0)
		print("ZONE %s | rooms %d | never visited in %d min: %d | first visit (s) min %.0f max %.0f" % [z, list.size(), minutes, never, seen.min() if not seen.is_empty() else -1.0, seen.max() if not seen.is_empty() else -1.0])
	quit(0)
