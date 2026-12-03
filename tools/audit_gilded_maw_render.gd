extends SceneTree
## Measures the real Survival world in its OpenGL window, with an isolated run slot.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const OUT := "res://captures/gilded_render_audit/"
const ROOM_ATLAS := OUT + "room_atlas/"
const WARMUP_FRAMES := 36
const SAMPLE_FRAMES := 120
const VIEWS := [
	{"room": "I-P1", "step": Vector2i(0, 2), "facing": 0, "view": "I_cunhagem"},
	{"room": "II-P3", "step": Vector2i(0, 2), "facing": 0, "view": "II_fontes"},
	{"room": "III-P3", "step": Vector2i(0, 2), "facing": 0, "view": "III_interior"},
	{"room": "III-L2", "step": Vector2i(2, 0), "facing": 1, "view": "III_leste"},
	{"room": "III-L3", "step": Vector2i(-2, 0), "facing": 3, "view": "III_oeste"},
	{"room": "IV-P4", "step": Vector2i(0, 2), "facing": 0, "view": "IV_fechaduras"},
	{"room": "V-P6", "step": Vector2i(0, 2), "facing": 0, "view": "V_mandibula"},
]

var world: Control
var view: SubViewport
var failures := 0
var capture_dir := OUT
var atlas_dir := ROOM_ATLAS


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := ProjectSettings.globalize_path(OUT + "profile/").replace("\\", "/").to_lower()
	if not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(profile) or DisplayServer.get_name() == "headless":
		push_error("This audit requires a window and the dedicated gilded_render_audit/profile APPDATA.")
		quit(2)
		return

	root.title = "EXODUS · Perfil da Boca Dourada"
	var args := OS.get_cmdline_user_args()
	var atlas := "--room-atlas" in args
	if atlas:
		for argument in args:
			if argument.begins_with("--atlas-label="):
				var label := argument.trim_prefix("--atlas-label=")
				if not label.is_valid_identifier():
					push_error("The atlas label must be an identifier.")
					quit(2)
					return
				atlas_dir = ROOM_ATLAS.trim_suffix("/") + "_" + label + "/"
	var batch_trial := "--batch-loose-metal" in args and not atlas
	if batch_trial:
		capture_dir = OUT + "batch_trial/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_dir))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	SurvivalState.reset(true)
	var start := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [start.x, start.y], "enemies": [], "spawned": []})
	world = load(SurvivalData.WORLD_SCENE).instantiate()
	world.battle_scene = ""
	world.enemies_enabled = false
	var before_mount := Time.get_ticks_usec()
	root.add_child(world)
	var mount_ms := (Time.get_ticks_usec() - before_mount) / 1000.0
	var batching := {}
	if batch_trial and world._gilded_visual != null:
		batching = _batch_loose_metal(world._gilded_visual)
	await RenderingServer.frame_post_draw
	var first_draw_ms := (Time.get_ticks_usec() - before_mount) / 1000.0
	view = world.viewport
	if world._gilded_visual == null or view == null:
		push_error("The authored third stratum did not mount its 3D content.")
		quit(2)
		return
	if atlas:
		var status := await _capture_room_atlas()
		world.queue_free()
		await process_frame
		SurvivalState.clear()
		quit(status)
		return
	var records: Array[Dictionary] = []
	for scene in VIEWS:
		await _pose(scene)
		var samples := _empty_samples()
		var last := Time.get_ticks_usec()
		for _frame in SAMPLE_FRAMES:
			await RenderingServer.frame_post_draw
			last = _sample(samples, last)
		records.append(_summarize(scene.view, samples))
		var image := root.get_texture().get_image()
		if image == null or image.save_png(ProjectSettings.globalize_path(capture_dir + scene.view + ".png")) != OK:
			failures += 1

	records.append(await _profile_motion())
	var inventory := _inventory(world._gilded_visual)
	var native_models := _native_catalog()
	var report := {
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"backend": RenderingServer.get_current_rendering_driver_name(),
		"vsync": DisplayServer.window_get_vsync_mode(),
		"canvas": [_dimension(root.size), _dimension(view.size)],
		"startup_ms": {"mount": mount_ms, "first_draw": first_draw_ms},
		"batch_trial": batching,
		"allocation_bytes": {
			"static_cpu": Performance.get_monitor(Performance.MEMORY_STATIC),
			"video_reported": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
			"buffers_reported": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
			"textures_reported": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		},
		"visual_nodes": inventory,
		"native_models": native_models,
		"views": records,
		"failures": failures,
	}
	var file := FileAccess.open(capture_dir + "runtime.json", FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("GILDED RENDER | mount=%.1fms | first_draw=%.1fms | meshes=%d | failures=%d"
		% [mount_ms, first_draw_ms, int(inventory.mesh_instances), failures])
	world.queue_free()
	await process_frame
	SurvivalState.clear()
	quit(int(failures != 0))


func _dimension(value: Vector2i) -> Array[int]:
	return [value.x, value.y]


func _pose(scene: Dictionary) -> void:
	var center: Array = MAP.rooms()[scene.room].center
	_set_pose(Vector2i(int(center[0]), int(center[1])) + scene.step, int(scene.facing))
	for _frame in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw


func _set_pose(cell: Vector2i, facing: int) -> void:
	world.cell = cell
	world.facing = facing
	world._snap_to_state()
	world._map_cell(world.cell)
	world.refresh_front_picture()


func _atlas_frame(cell: Vector2i, facing: int, file_name: String) -> bool:
	if world.is_wall(cell):
		return false
	_set_pose(cell, facing)
	# A zone-change toast belongs to the landing transition, not the room record.
	world.notice_text = ""
	world._redraw()
	world._gilded_visual.advance(cell, 0.0)
	# Wait for the 3D viewport and its filtered composition to land in the same pose.
	for _frame in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	if world.pivot.position != Vector3(cell.x, 0.0, cell.y) or world.facing != facing:
		return false
	var image := root.get_texture().get_image()
	var frame := Rect2i(world.FRAME_RECT)
	if image == null or not Rect2i(Vector2i.ZERO, image.get_size()).encloses(frame):
		return false
	return image.get_region(frame).save_png(ProjectSettings.globalize_path(atlas_dir + file_name)) == OK


func _capture_room_atlas() -> int:
	if world.grid != MAP.rows() or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(atlas_dir)) != OK:
		push_error("Could not start the atlas on the authored third stratum.")
		return 3
	var visual: Node3D = world._gilded_visual
	var sky := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if sky != null:
		sky.pause()
		sky.seek(0.0, true)
	var rooms := MAP.rooms()
	var records: Array[Dictionary] = []
	var coast: Array[Dictionary] = []
	for id: String in rooms:
		var room: Dictionary = rooms[id]
		var center := Vector2i(int(room.center[0]), int(room.center[1]))
		var landmark := visual.get_node_or_null("RoomArchitecture_" + id + "/BlenderVault") as Node3D
		if landmark == null or landmark.scene_file_path.is_empty():
			push_error("Missing model at " + id)
			return 3
		var frames: Array[String] = []
		for facing in world.DIRS.size():
			var file_name := "%s_%d.png" % [id, facing]
			if not await _atlas_frame(center, facing, file_name):
				push_error("Could not capture " + file_name)
				return 4
			frames.append(file_name)
		records.append({"id": id, "zone": room.zone, "kind": room.kind, "center": _dimension(center),
			"model": landmark.scene_file_path.get_file(), "yaw": landmark.rotation.y, "frames": frames})
	for lookout: Dictionary in VIEWS:
		if not String(lookout.view).begins_with("III_") or lookout.step.x == 0:
			continue
		var center: Array = rooms[lookout.room].center
		var cell := Vector2i(int(center[0]), int(center[1])) + Vector2i(lookout.step)
		var frame := String(lookout.view) + ".png"
		if not await _atlas_frame(cell, lookout.facing, frame):
			push_error("Could not capture " + frame)
			return 4
		coast.append({"room": lookout.room, "cell": _dimension(cell), "frame": frame})
	var file := FileAccess.open(atlas_dir + "rooms.json", FileAccess.WRITE)
	if file == null:
		return 4
	file.store_string(JSON.stringify({"order": MAP.DATA.data.zone_order, "rooms": records, "coast": coast}, "\t"))
	file.close()
	print("GILDED ROOM ATLAS | %d rooms, %d center frames, %d coast frames" % [records.size(),
		records.size() * world.DIRS.size(), coast.size()])
	return 0


func _empty_samples() -> Dictionary:
	return {"ms": [], "draws": [], "triangles": [], "objects": []}


func _sample(samples: Dictionary, previous: int) -> int:
	var now := Time.get_ticks_usec()
	samples.ms.append((now - previous) / 1000.0)
	samples.draws.append(view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	samples.triangles.append(view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	samples.objects.append(view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME))
	return now


func _summarize(label: String, source: Dictionary) -> Dictionary:
	for values: Array in source.values():
		values.sort()
	var n: int = source.ms.size()
	if n < 2 or source.draws.back() <= 0:
		failures += 1
		push_error("Renderer counters missing at " + label)
		return {"view": label, "frames": n, "missing": true}
	var summary := {
		"view": label, "frames": n,
		"ms_p50": source.ms[n / 2], "ms_p95": source.ms[mini(n - 1, ceili(n * 0.95) - 1)],
		"draw_min": source.draws.front(), "draw_max": source.draws.back(),
		"primitives_max": source.triangles.back(), "objects_max": source.objects.back(),
	}
	print("GILDED VIEW %s | frames=%d p50=%.2fms p95=%.2fms draws=%d..%d primitives=%d"
		% [label, n, summary.ms_p50, summary.ms_p95, summary.draw_min, summary.draw_max, summary.primitives_max])
	return summary


func _profile_motion() -> Dictionary:
	await _pose(VIEWS[2])
	var samples := _empty_samples()
	for command in [world.Act.FORWARD, world.Act.TURN_BACK, world.Act.FORWARD, world.Act.TURN_BACK]:
		world.request(command)
		if not world.busy:
			failures += 1
			continue
		var last := Time.get_ticks_usec()
		var count := 0
		while world.busy and count < 540:
			await RenderingServer.frame_post_draw
			last = _sample(samples, last)
			count += 1
		if world.busy:
			failures += 1
			break
	return _summarize("III_passos_e_giros", samples)


func _batch_loose_metal(visual: GildedMawVisual) -> Dictionary:
	# Benchmark-only conversion of the existing stones, grouped by room and
	# material so that a visible room does not submit every other room's batch.
	var dropped := 0
	var grouped := 0
	for room: Node3D in visual.find_children("RoomArchitecture_*", "Node3D", false, false):
		var groups := {}
		for piece: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			if piece.mesh != visual._stone_mesh:
				continue
			var material := piece.material_override
			if not groups.has(material):
				groups[material] = []
			groups[material].append(piece)
		for material: Material in groups:
			var leaves: Array = groups[material]
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.mesh = visual._stone_mesh
			mesh.instance_count = leaves.size()
			var bounds := AABB()
			for i in leaves.size():
				var leaf: MeshInstance3D = leaves[i]
				var local := room.global_transform.affine_inverse() * leaf.global_transform
				mesh.set_instance_transform(i, local)
				var stone_bounds := local * mesh.mesh.get_aabb()
				bounds = stone_bounds if i == 0 else bounds.merge(stone_bounds)
				leaf.queue_free()
				dropped += 1
			mesh.custom_aabb = bounds
			var draw := MultiMeshInstance3D.new()
			draw.multimesh = mesh
			draw.material_override = material
			room.add_child(draw)
			grouped += 1
	return {"stones": dropped, "batches": grouped}


func _inventory(visual: Node3D) -> Dictionary:
	var instances := visual.find_children("*", "MeshInstance3D", true, false)
	var batches := visual.find_children("*", "MultiMeshInstance3D", true, false)
	var meshes := {}
	var materials := {}
	var leaf_meshes := 0
	for node: MeshInstance3D in instances:
		var mesh := node.mesh
		if mesh == null:
			continue
		meshes[mesh.get_instance_id()] = true
		if mesh == visual._stone_mesh:
			leaf_meshes += 1
		for surface in mesh.get_surface_count():
			var mat := node.get_active_material(surface)
			if mat != null:
				materials[mat.get_instance_id()] = true
	for batch: MultiMeshInstance3D in batches:
		meshes[batch.multimesh.mesh.get_instance_id()] = true
		var mat := batch.material_override
		if mat != null:
			materials[mat.get_instance_id()] = true
	return {
		"mesh_instances": instances.size(), "unique_mesh_resources": meshes.size(),
		"active_material_resources": materials.size(), "loose_stones": leaf_meshes,
		"multimeshes": batches.size(),
	}


func _native_catalog() -> Array[Dictionary]:
	var paths: Array[String] = []
	for zone in range(1, 6):
		for variant in 3:
			paths.append(GildedMawVisual.LANDMARK_ROOT + "zone_%d_%d.scn" % [zone, variant])
	for id in ["sea_horizon", "sea_lookout"]:
		paths.append(GildedMawVisual.LANDMARK_ROOT + id + ".scn")
	paths.append(GildedMawVisual.MODEL_ROOT + "gold_cloud_vault.scn")

	var models: Array[Dictionary] = []
	for path in paths:
		var scene := load(path) as PackedScene
		if scene == null:
			failures += 1
			continue
		var model := scene.instantiate() as Node3D
		var vertices := 0
		var triangles := 0
		var surfaces := 0
		var uv_surfaces := 0
		var normal_surfaces := 0
		var with_texture := 0
		var with_emission_texture := 0
		var box := AABB()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var transform := part.transform
			var parent := part.get_parent_node_3d()
			while parent != null:
				transform = parent.transform * transform
				parent = parent.get_parent_node_3d()
			var bounds := transform * part.mesh.get_aabb()
			box = bounds if surfaces == 0 else box.merge(bounds)
			for i in part.mesh.get_surface_count():
				var arrays := part.mesh.surface_get_arrays(i)
				var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else []
				var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else []
				var indices = arrays[Mesh.ARRAY_INDEX]
				vertices += positions.size()
				triangles += (indices.size() if indices != null and not indices.is_empty() else positions.size()) / 3
				surfaces += 1
				uv_surfaces += int(uv.size() == positions.size())
				normal_surfaces += int(normals.size() == positions.size())
				var material := part.get_active_material(i) as BaseMaterial3D
				with_texture += int(material != null and material.albedo_texture != null)
				with_emission_texture += int(material != null and material.emission_texture != null)
		if vertices <= 0 or vertices > 3000 or surfaces != uv_surfaces or surfaces != normal_surfaces:
			failures += 1
			push_error("Native mesh budget or attributes failed at " + path)
		models.append({
			"scene": path, "vertices": vertices, "triangles": triangles, "surfaces": surfaces,
			"uv_surfaces": uv_surfaces, "normal_surfaces": normal_surfaces, "with_albedo_texture": with_texture,
			"with_emission_texture": with_emission_texture,
			"bounds_min": [box.position.x, box.position.y, box.position.z],
			"bounds_max": [box.end.x, box.end.y, box.end.z],
			"animation_players": model.find_children("*", "AnimationPlayer", true, false).size(),
		})
		model.free()
	return models
