extends SceneTree
## Samples the authored Survival scene for the Blender vault generator.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const OUT := "res://captures/gilded_vault_modules/"
const SURFACES := ["WalkableFloor", "EnclosingWalls", "EnclosingCeiling"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := ProjectSettings.globalize_path(OUT + "profile/").replace("\\", "/").to_lower()
	if not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(profile):
		push_error("Use the dedicated gilded_vault_modules/profile APPDATA.")
		quit(2)
		return
	var filename := "grid.json"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--grid-label="):
			var label := argument.trim_prefix("--grid-label=")
			if not label.is_valid_identifier():
				push_error("The grid label must be an identifier.")
				quit(2)
				return
			filename = "grid_" + label + ".json"
	SurvivalState.reset(true)
	var cell := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [cell.x, cell.y], "enemies": []})
	var world: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	world.battle_scene = ""
	world.enemies_enabled = false
	root.add_child(world)
	await process_frame
	var visual: Node3D = world._gilded_visual
	if visual == null or world.grid != MAP.rows():
		push_error("The authored stratum did not mount the current grid.")
		quit(3)
		return
	var rooms := MAP.rooms()
	var centers := {}
	for id: String in rooms:
		var room := visual.get_node_or_null("RoomArchitecture_" + id) as Node3D
		var landmark := room.get_node_or_null("BlenderVault") as Node3D if room != null else null
		if landmark == null:
			push_error("Missing vault at " + id)
			quit(3)
			return
		rooms[id]["yaw"] = landmark.rotation.y
		rooms[id]["position"] = _vector(landmark.global_position)
		rooms[id]["resource"] = landmark.scene_file_path.get_file().get_basename()
		centers[Vector2i(int(rooms[id].center[0]), int(rooms[id].center[1]))] = id
	var tiles := {}
	var quad_counts := {}
	for label: String in SURFACES:
		quad_counts[label] = 0
		for node: MeshInstance3D in visual.find_children(label + "*", "MeshInstance3D", false, false):
			var points := node.mesh.get_faces()
			if points.size() % 6 != 0:
				push_error("Expected two triangles per quad in " + label)
				quit(3)
				return
			for i in range(0, points.size(), 6):
				var a := node.to_global(points[i])
				var b := node.to_global(points[i + 1])
				var c := node.to_global(points[i + 2])
				var d := node.to_global(points[i + 5])
				if points[i] != points[i + 3] or points[i + 2] != points[i + 4]:
					push_error("Unexpected triangle order in " + label)
					quit(3)
					return
				var inside := (a + b + c + d) * 0.25
				var normal := (c - a).cross(b - a).normalized()
				if label == "EnclosingWalls":
					if absf(normal.y) < 0.01:
						inside += normal * 0.25
					else:
						# The seaward lip extends beyond its owning cell.
						if absf(a.x - b.x) < 0.001:
							inside.x = a.x - signf(d.x - a.x) * 0.5
						else:
							inside.z = a.z - signf(d.z - a.z) * 0.5
				var owner := Vector2i(roundi(inside.x), roundi(inside.z))
				if world.is_wall(owner):
					push_error("A %s quad was assigned outside the walkable grid at %s" % [label, owner])
					quit(3)
					return
				var key := "%s,%s" % [owner.x, owner.y]
				if not tiles.has(key):
					tiles[key] = {}
				if not tiles[key].has(label):
					tiles[key][label] = []
				# Blender uses a counterclockwise front. Its axes are converted by the importer.
				tiles[key][label].append([_vector(d), _vector(c), _vector(b), _vector(a)])
				quad_counts[label] += 1
	var spots: Array[Dictionary] = []
	for light: SpotLight3D in visual.find_children("GoldenSpot*", "SpotLight3D", true, false):
		spots.append({"at": _vector(light.global_position), "direction": _vector(-light.global_basis.z),
			"color": [light.light_color.r, light.light_color.g, light.light_color.b],
			"energy": light.light_energy, "range": light.spot_range, "angle": light.spot_angle})
	var report := {
		"tiles": tiles, "rooms": rooms, "connections": MAP.connections(),
		"room_tiles": MAP.DATA.data.room_tiles,
		"anchors": MAP.zone_anchors().map(func(anchor: Dictionary) -> String: return centers[anchor.cell]),
		"camera": {"offset": _vector(world.camera.position), "fov": world.camera.fov,
			"near": world.camera.near, "far": world.camera.far,
			"width": world.viewport.size.x, "height": world.viewport.size.y},
		"quads": quad_counts,
		"spots": spots,
	}
	var output := FileAccess.open(OUT + filename, FileAccess.WRITE)
	if output == null:
		push_error("Could not write the Blender vault grid contract.")
		quit(3)
		return
	output.store_string(JSON.stringify(report) + "\n")
	output.close()
	print("D03 VAULT GRID | rooms=%d tiles=%d quads=%s spots=%d" % [rooms.size(), tiles.size(), str(quad_counts), spots.size()])
	world.queue_free()
	await process_frame
	quit(0)


func _vector(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]
