extends SceneTree
## Vídeo janelado: um olho viajante vem na direção do jogador parado numa sala, para, encara e depois segue viagem.
## Uso: godot --path . --fixed-fps 30 --write-movie captures/olhos_viajantes.avi -s tools/capture_sanctuary_eyes.gd

const SECONDS := 26.0
var _world: Node
var _frames := 0
var _seen := {}


func _initialize() -> void:
	call_deferred("_run")


func _spawn() -> Node:
	var world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(world)
	return world


func _run() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "defeated": [SurvivalStrata.warden_of(1)]})
	SurvivalState.descend()
	var probe := _spawn()
	await process_frame
	await process_frame
	var visual = probe._sanctuary_visual
	probe.set_process(false)
	var t = visual._travelers.travelers[int(OS.get_environment("EYE")) if OS.has_environment("EYE") else 0]
	var meet: Vector3 = t.trajectory.at(10.0)
	var before: Vector3 = t.trajectory.at(6.0)
	var origin: Vector2i = load("res://scripts/survival/sanctuary_of_the_other_map.gd").origin()
	var cell := Vector2i(roundi(meet.x), roundi(-meet.z))
	var toward := Vector2(before.x - meet.x, -(before.z - meet.z))
	var facing := 0
	if absf(toward.x) > absf(toward.y):
		facing = 1 if toward.x > 0.0 else 3
	else:
		facing = 2 if toward.y > 0.0 else 0
	print("EYES | player cell ", cell, " facing ", facing, " meets traveler at tau=10")
	probe.queue_free()
	await process_frame
	SurvivalState.patch({"cell": [cell.x, cell.y], "facing": facing})
	_world = _spawn()
	await process_frame


func _process(delta: float) -> bool:
	if _world == null:
		return false
	_frames += 1
	if _frames == 1:
		var v = _world._sanctuary_visual
		if v != null:
			for tr in v._travelers.travelers:
				tr.stares = 0
	var vis = _world._sanctuary_visual
	if vis != null:
		for i in vis._travelers.travelers.size():
			var tr = vis._travelers.travelers[i]
			if tr.stares != _seen.get(i, 0):
				_seen[i] = tr.stares
				print("EYES | traveler %d starts staring at t=%.1fs, eye at %s, camera at %s, node visible=%s" % [i, _frames / 30.0, tr.position, vis._camera.global_position - vis._offset, tr.eye.node.visible])
	if _frames >= int(SECONDS * 30.0):
		var v = _world._sanctuary_visual
		var stared := 0
		for tr in v._travelers.travelers:
			stared += tr.stares
		print("EYES | stares during the video: ", stared)
		quit(0)
	return false
