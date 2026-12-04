extends SceneTree
## Vídeo janelado: o jogador anda de verdade (teclas) pelas 5 zonas do Estrato 2, sem outra interação. Em cada sala-marco
## espera até 20 s para ver um olho viajante passar. Uso: godot --path . --fixed-fps 30 --write-movie captures/x.avi -s tools/capture_sanctuary_walk.gd

var stops: Array = ["I-01", "I-05", "II-01", "II-05", "III-01", "III-05", "IV-01", "IV-05", "V-01", "V-05"]
const DWELL := 20.0
const NEAR := 4.0
var w: Node
var visual
var origin: Vector2i
var log_lines: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		w._unhandled_input(ev)


func _idle() -> void:
	while w.busy:
		await process_frame


func _face(direction: int) -> void:
	while w.facing != direction:
		var right: int = posmod(direction - w.facing, 4)
		_key(KEY_RIGHT if right <= 2 else KEY_LEFT)
		await process_frame
		await _idle()


func _path(from: Vector2i, to: Vector2i) -> Array[int]:
	var previous := {from: -1}
	var came := {}
	var queue: Array[Vector2i] = [from]
	var index := 0
	while index < queue.size() and not previous.has(to):
		var c: Vector2i = queue[index]
		index += 1
		for d in 4:
			var n: Vector2i = c + w.DIRS[d]
			if previous.has(n) or w.is_wall(n) or not w._can_step(c, n):
				continue
			previous[n] = d
			came[n] = c
			queue.append(n)
	var steps: Array[int] = []
	if not previous.has(to):
		return steps
	var at := to
	while at != from:
		steps.push_front(int(previous[at]))
		at = came[at]
	return steps


func _walk_to(target: Vector2i) -> bool:
	var steps := _path(w.cell, target)
	if steps.is_empty() and w.cell != target:
		return false
	for d in steps:
		await _face(d)
		_key(KEY_UP)
		await process_frame
		await _idle()
		if w.get_tree() == null or not is_instance_valid(w) or not w.is_inside_tree():
			return false
	return true


func _eye_near() -> float:
	var player: Vector3 = visual._camera.global_position - visual._offset
	var best := INF
	for t in visual._travelers.travelers:
		best = minf(best, t.position.distance_to(player))
	return best


func _run() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "defeated": [SurvivalStrata.warden_of(1)]})
	SurvivalState.descend()
	SurvivalState.patch({"enemies": []})
	if OS.has_environment("STOPS"):
		stops = OS.get_environment("STOPS").split(",")
	if OS.has_environment("START"):
		var data: Dictionary = (load("res://assets/generated/survival/sanctuary_of_the_other/visual.tres") as JSON).data
		var c0: Array = data.salas[OS.get_environment("START")].centro
		var o0: Vector2i = load("res://scripts/survival/sanctuary_of_the_other_map.gd").origin()
		SurvivalState.patch({"cell": [o0.x + int(c0[0]), o0.y - int(c0[1])], "facing": 0})
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	visual = w._sanctuary_visual
	origin = load("res://scripts/survival/sanctuary_of_the_other_map.gd").origin()
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var label := Label.new()
	label.position = Vector2(14, 440)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	for stop in stops:
		var c: Array = visual._data.salas[stop].centro
		var target := origin + Vector2i(int(c[0]), -int(c[1]))
		label.text = "→ sala %s" % stop
		var ok: bool = await _walk_to(target)
		print("WALK | %s reached=%s at %s" % [stop, ok, w.cell])
		label.text = "sala %s" % stop
		var waited := 0.0
		var closest := INF
		while waited < DWELL:
			await process_frame
			waited += 1.0 / 30.0
			closest = minf(closest, _eye_near())
			if closest <= NEAR and waited > 6.0:
				break
		print("WALK | %s waited %.1f s, closest eye %.2f tiles, stares so far %d" % [stop, waited, closest, _stares()])
	print("WALK | done, total stares %d" % _stares())
	quit(0)


func _stares() -> int:
	var n := 0
	for t in visual._travelers.travelers:
		n += t.stares
	return n
