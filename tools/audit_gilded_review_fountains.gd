extends SceneTree
## Checks the standalone review file after reopening it without source scripts or assets.

const PACKAGE := "res://Boca_Dourada_Visita.scn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var packed := load(PACKAGE) as PackedScene
	if packed == null or not ResourceLoader.get_dependencies(PACKAGE).is_empty():
		_fail("The review scene must open without external resources.")
		return
	var stage := packed.instantiate() as Node3D
	root.add_child(stage)
	if arguments.size() == 2 and arguments[1] == "geometry":
		stage.get_node("Filtro").hide()
		root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	var fountains := stage.get_node_or_null("Fontes")
	if fountains == null or fountains.get("flow") == null:
		_fail("The native review scene has no running fountain flow.")
		return
	var flow = fountains.get("flow")
	var start_time: float = flow._time
	for frame in 3:
		await process_frame
	fountains.set_process(false)
	if flow._time <= start_time:
		_fail("The packaged fountain controller did not advance during normal scene processing.")
		return
	flow.advance(-flow._time)
	var report := _audit_motion(stage, flow)
	if report.is_empty():
		return
	if not arguments.is_empty() and not await _capture(stage, flow, arguments[0]):
		_fail("Could not capture the fountains.")
		return
	print("D03 REVIEW FOUNTAINS ", JSON.stringify(report))
	quit()


func _audit_motion(stage: Node3D, flow) -> Dictionary:
	var rooms := stage.get_node("Abobadas/Modulos").find_children("II-*", "Node3D", false, false)
	var coins: Array[Node] = []
	var streams: Array[Node] = []
	var atlas_spots := stage.get_node("Abobadas/Focos").find_children("*", "SpotLight3D", false, false)
	var active_spots := {}
	var phases := {}
	var court_count := 0
	for room: Node3D in rooms:
		if "--" in String(room.name):
			continue
		court_count += 1
		coins.append_array(room.find_children("Caught coin*", "MeshInstance3D", true, false))
		streams.append_array(room.find_children("Ascending money spine*", "MeshInstance3D", true, false))
	for jet in flow._jets:
		if jet.spot != null:
			active_spots[jet.spot] = true
	for stream: MeshInstance3D in streams:
		var material := stream.get_active_material(0) as ShaderMaterial
		if material == null or material.get_shader_parameter("ascending") != true:
			_fail("A fountain lost its rising reflections: " + String(stream.get_path()))
			return {}
		phases[material.get_shader_parameter("fountain_origin_y")] = true
	if court_count != 10 or coins.size() != 164 or streams.size() != 52 or active_spots.size() != 20 \
			or atlas_spots.size() != 100 or phases.size() < 2:
		_fail("Unexpected fountain inventory: %s" % [ [court_count, coins.size(), streams.size(), active_spots.size(), phases.size()] ])
		return {}
	var movement := _audit_cycles(flow, coins, atlas_spots)
	if movement.is_empty():
		return {}
	if movement.changed_spots.size() != active_spots.size():
		_fail("The wrong number of spotlights respond to the fountains.")
		return {}
	for spot: SpotLight3D in movement.changed_spots:
		if not active_spots.has(spot):
			_fail("A spotlight outside the fountain binding changed.")
			return {}
	return {"rooms": court_count, "streams": streams.size(), "coins_rising": movement.rising,
		"hidden_returns": movement.returns, "moving_spots": active_spots.size(), "phase_origins": phases.size()}


func _audit_cycles(flow, coins: Array[Node], spots: Array[Node]) -> Dictionary:
	var rising := {}
	var returning := {}
	var changed := {}
	var light_baseline := {}
	for spot: SpotLight3D in spots:
		light_baseline[spot] = spot.light_energy
	for sample in range(120):
		var prior := {}
		for coin: MeshInstance3D in coins:
			prior[coin] = [coin.global_position.y, coin.visible]
		flow.advance(0.04)
		for coin: MeshInstance3D in coins:
			var motion := coin.global_position.y - float(prior[coin][0])
			if motion > 0.0001 and coin.visible:
				rising[coin] = true
			if motion < -0.10:
				if coin.visible or bool(prior[coin][1]):
					_fail("An ascending coin visibly resets: " + String(coin.get_path()))
					return {}
				returning[coin] = true
		for spot: SpotLight3D in spots:
			if not is_equal_approx(spot.light_energy, float(light_baseline[spot])):
				changed[spot] = true
	if rising.size() != coins.size() or returning.size() != coins.size():
		_fail("The test did not see every coin rise and cycle.")
		return {}
	return {"rising": rising.size(), "returns": returning.size(), "changed_spots": changed}


func _capture(stage: Node3D, flow, folder: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var rig := stage.get_node("Olho") as Node3D
	var view := rig.get_node("Visao") as Camera3D
	var room := stage.get_node("Abobadas/Modulos/II-P3") as Node3D
	# Frame the modeled basin and the inverted reservoir as a pair, from inside the room.
	for side in 2:
		var basin := room.find_child("Catch basin %d*" % side, true, false) as MeshInstance3D
		var reservoir := room.find_child("Inverted reservoir %d*" % side, true, false) as MeshInstance3D
		if basin == null or reservoir == null:
			return false
		var bottom := basin.to_global(basin.get_aabb().get_center())
		var top := reservoir.to_global(reservoir.get_aabb().get_center())
		var target := (bottom + top) * 0.5
		var approach := Vector3(room.global_position.x - target.x, 0.0, room.global_position.z - target.z).normalized()
		rig.global_position = Vector3(target.x, rig.position.y, target.z) + approach * 2.65
		view.look_at(target)
		var safe_frame := root.get_visible_rect().grow(-24.0)
		if not safe_frame.has_point(view.unproject_position(bottom)) or not safe_frame.has_point(view.unproject_position(top)):
			return false
		for frame in 96:
			flow.advance(1.0 / 24.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			if picture == null or picture.save_png(folder.path_join("%04d.png" % (side * 96 + frame))) != OK:
				return false
	print("D03 REVIEW FOUNTAINS VIDEO | 192 frames")
	return true


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
