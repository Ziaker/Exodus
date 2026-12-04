extends SceneTree
## Reopens the anonymous native coastal study in a project with no source files.

const PACKAGE := "res://Boca_Dourada_Visita.scn"
const CLIP := &"salto"
const FRAME_RATE := 24
const APPROACH_FRAMES := 4 * FRAME_RATE
const LOOKOUT_FRAMES := 6 * FRAME_RATE
const COAST_LIP := 0.12


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or DisplayServer.get_name() == "headless":
		_fail("Pass the grid contract and capture folder to the graphical renderer.")
		return
	var grid: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var packed := ResourceLoader.load(PACKAGE, "PackedScene") as PackedScene
	if packed == null or not ResourceLoader.get_dependencies(PACKAGE).is_empty():
		_fail("The native scene requires source files.")
		return
	var stage := packed.instantiate() as Node3D
	root.add_child(stage)
	_mount_lip_shapes(stage)
	await process_frame
	await physics_frame
	var anatomy := _verify_anatomy(stage)
	if anatomy.is_empty():
		return
	var landings := _verify_coins(stage)
	if landings.is_empty():
		return
	var output := args[1]
	DirAccess.make_dir_recursive_absolute(output)
	if not await _capture(stage, grid, output):
		_fail("A coastal capture or animation check failed.")
		return
	print("D03 COAST REVIEW ", JSON.stringify({
		"scene": anatomy, "landings": landings, "captures_per_shore": APPROACH_FRAMES + LOOKOUT_FRAMES,
		"approach_frames": APPROACH_FRAMES,
	}))
	quit()


func _verify_anatomy(stage: Node3D) -> Dictionary:
	var sky := stage.get_node("Olho/Ceu_Dourado/AnimationPlayer") as AnimationPlayer
	var sea := stage.get_node("Oceano")
	var walls := stage.get_node("Abobadas/Modulos")
	var fields := sea.find_children("Monetary sea field*", "MeshInstance3D", true, false)
	var crests := sea.find_children("Far gold crest*", "MeshInstance3D", true, false)
	var list := sky.get_animation_list()
	if list.is_empty() or not sky.is_playing() or walls.get_child_count() != 109 or fields.size() != 2 or crests.size() != 4:
		_fail("The standalone room, sky or ocean inventory differs from the authored scene.")
		return {}
	for surface: MeshInstance3D in fields + crests:
		var material: Material = surface.material_override
		if material == null:
			material = surface.get_surface_override_material(0)
		if not material is ShaderMaterial:
			_fail("The native ocean lost its current shader.")
			return {}
	return {"modules": walls.get_child_count(), "fields": fields.size(), "crests": crests.size(),
			"sky_animation": list[0]}


func _mount_lip_shapes(stage: Node3D) -> void:
	for id: String in ["III-L2", "III-L3"]:
		var model := stage.get_node("Abobadas/Modulos/" + id)
		for mesh: MeshInstance3D in model.find_children("EnclosingWalls*", "MeshInstance3D", true, false):
			var body := StaticBody3D.new()
			stage.add_child(body)
			body.global_transform = mesh.global_transform
			var collision := CollisionShape3D.new()
			collision.shape = mesh.mesh.create_trimesh_shape()
			collision.shape.backface_collision = true
			body.add_child(collision)


func _verify_coins(stage: Node3D) -> Dictionary:
	var landings := {"east": 0, "west": 0}
	var specifications: Array = stage.get_meta("coin_routes")
	if specifications.size() != 14:
		_fail("Expected all fourteen authored coin routes.")
		return {}
	for route: Dictionary in specifications:
		var player := stage.get_node(route.player) as AnimationPlayer
		var coin := stage.get_node(route.coin) as MeshInstance3D
		var clip := player.get_animation(CLIP)
		if clip == null or clip.loop_mode != Animation.LOOP_LINEAR or not is_equal_approx(clip.length, float(route.period)):
			_fail("Missing individual loop on " + String(route.coin))
			return {}
		_seek_age(player, route, route.period - 0.03)
		if coin.visible:
			_fail("The coin never disappears under the rim.")
			return {}
		_seek_age(player, route, 0.04)
		if not coin.visible:
			_fail("The coin does not start its next jump.")
			return {}
		_seek_age(player, route, route.duration * 0.5)
		if not coin.visible or coin.to_global(coin.get_aabb().get_center()).y < 0.35:
			_fail("The coin never crosses above the sea.")
			return {}
		_seek_age(player, route, route.duration + route.settle + route.rest * 0.5)
		var center := coin.to_global(coin.get_aabb().get_center())
		var expected := Vector3(route.landing[0], route.landing[1], route.landing[2])
		var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.3, Vector3(center.x, 0.0, center.z))
		var impact := root.world_3d.direct_space_state.intersect_ray(query)
		if not coin.visible or center.distance_to(expected) > 0.001 or impact.is_empty() or not is_equal_approx(impact.position.y, COAST_LIP):
			_fail("The coin fails to settle on the dry lookout ledge: " + String(route.coin))
			return {}
		var shore := "east" if center.x > 20.0 else "west"
		landings[shore] += 1
	if landings.east == 0 or landings.west == 0:
		_fail("One lookout never receives any of the coin jumps.")
		return {}
	return landings


func _seek_age(player: AnimationPlayer, route: Dictionary, age: float) -> void:
	player.play(CLIP)
	player.seek(fposmod(age - route.phase, route.period), true)
	player.pause()


func _capture(stage: Node3D, grid: Dictionary, output: String) -> bool:
	var rig := stage.get_node("Olho") as Node3D
	var camera := rig.get_node("Visao") as Camera3D
	var sky := rig.get_node("Ceu_Dourado")
	var basis_before: Basis = sky.global_basis
	var offset: Array = grid.camera.offset
	var routes: Array = stage.get_meta("coin_routes")
	for side in [1, -1]:
		var id := "III-L2" if side == 1 else "III-L3"
		var center: Array = grid.rooms[id].center
		var approach: Array = grid.rooms["III-P3" if side == 1 else "III-P4"].center
		var name := "leste" if side == 1 else "oeste"
		var finish := Vector3(float(center[0]) + side * (2.0 - float(offset[2])),
			offset[1], float(center[1]) + side * float(offset[0]))
		var start := Vector3(float(approach[0]) - side * float(offset[2]),
			offset[1], float(center[1]) + side * float(offset[0]))
		for x in range(int(approach[0]), int(center[0]) + 3 * side, side):
			if not grid.tiles.has("%d,%d" % [x, int(center[1])]):
				return false
		rig.global_position = start
		camera.look_at(rig.global_position + Vector3(side, 0, 0))
		if not sky.global_basis.is_equal_approx(basis_before):
			return false
		var directory := output.path_join(name)
		DirAccess.make_dir_recursive_absolute(directory)
		for frame in APPROACH_FRAMES + LOOKOUT_FRAMES:
			rig.global_position = start.lerp(finish, minf(float(frame) / APPROACH_FRAMES, 1.0))
			for route: Dictionary in routes:
				var player := stage.get_node(route.player) as AnimationPlayer
				_seek_age(player, route, float(frame) / FRAME_RATE + route.phase)
			await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			if picture == null or picture.save_png(directory.path_join("%04d.png" % frame)) != OK:
				return false
	return true


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
