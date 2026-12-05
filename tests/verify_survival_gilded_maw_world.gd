extends SceneTree

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)


func _occludes(visual: Node3D, surface: String, from: Vector3, to: Vector3) -> bool:
	for mesh: MeshInstance3D in visual.find_children(surface, "MeshInstance3D", false, false):
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(
					from, to, mesh.to_global(faces[i]), mesh.to_global(faces[i + 1]),
					mesh.to_global(faces[i + 2])) != null:
				return true
	return false


func _wall_occludes(visual: Node3D, from: Vector3, to: Vector3) -> bool:
	return _occludes(visual, "EnclosingWalls*", from, to)


func _verify_cave(visual: Node3D, world: Control) -> void:
	var covered := 0
	for room: Dictionary in MAP.rooms().values():
		var eye := Vector3(float(room.center[0]), world.EYE_HEIGHT, float(room.center[1]))
		if _occludes(visual, "EnclosingCeiling*", eye, eye + Vector3.UP * world.camera.far):
			covered += 1
	check(covered == 50, "%d of the 50 room centers have real stone overhead" % covered)
	for id: String in ["III-L2", "III-L3"]:
		var pair: Array = MAP.rooms()[id].center
		var outer_x := 2 if id == "III-L2" else -2
		var eye := Vector3(float(pair[0]) + outer_x, world.EYE_HEIGHT, float(pair[1]))
		check(not _occludes(visual, "EnclosingCeiling*", eye, eye + Vector3.UP * world.camera.far),
			"%s still opens up at the cave mouth" % id)
	var spots := visual.find_children("GoldenSpot*", "SpotLight3D", true, false)
	check(spots.size() == 100, "%d of the 100 gold cores light their room with a spot" % spots.size())
	for lamp: SpotLight3D in spots:
		var direction := -lamp.global_basis.z
		check(direction.y < 0.0 and lamp.spot_range > lamp.global_position.y
				and lamp.light_color.r > lamp.light_color.g and lamp.light_color.g > lamp.light_color.b,
			"%s casts a warm light cone reaching the floor" % lamp.get_path())
	print("GILDED CAVE | room roofs=%d | gold spots=%d" % [covered, spots.size()])


func _verify_coin_jumps(visual: GildedMawVisual, ocean: Node3D) -> void:
	var coins := ocean.find_children("Coin in the breaker*", "MeshInstance3D", true, false)
	check(coins.size() == 14, "both coasts keep the fourteen modeled offshore coins")
	var airborne := {}
	var landed := {}
	var touches := {}
	for coin: MeshInstance3D in coins:
		var material := coin.material_override as ShaderMaterial
		check(material != null and material.shader == visual.SEA_COIN_JUMPS.COIN_SHADER,
			"%s shows a gold reflection as it tumbles" % coin.name)
	for _tick in 200:
		visual._sea_coin_jumps.advance(0.06)
		for coin: MeshInstance3D in coins:
			if not coin.visible:
				continue
			var bounds := coin.mesh.get_aabb()
			var point := coin.to_global(bounds.get_center())
			var direction := signf(point.x - ocean.global_position.x)
			var offshore := absf(point.x - ocean.global_position.x)
			var on_rim := offshore > 17.5 and offshore < 17.5 + visual.LOOKOUT_LIP_DEPTH
			if point.y > 0.45 and offshore > 18.0:
				airborne[coin] = true
			elif airborne.has(coin) and on_rim:
				var bottom := point.y - bounds.size.y * coin.global_transform.basis.y.length() * 0.5
				if is_equal_approx(bottom, visual.LOOKOUT_LIP_HEIGHT + 0.005):
					landed[coin] = true
					touches[direction] = true
	check(airborne.size() == coins.size(), "all the modeled coins visibly rise offshore over a full cycle")
	check(landed.size() == coins.size() and touches.has(-1.0) and touches.has(1.0),
		"all fourteen coins eventually land on their dry outer rims after rising offshore")


func _verify_cathedral_walls(visual: GildedMawVisual) -> void:
	var cathedral_walls := 0
	var walls := visual.find_children("EnclosingWalls*", "MeshInstance3D", false, false)
	for wall: MeshInstance3D in walls:
		var bounds := wall.global_transform * wall.get_aabb()
		var cathedral := bounds.position.z >= 39.0 and bounds.end.z <= 80.0
		var expected := GildedMawVisual.DARK if cathedral else GildedMawVisual.STONE
		var material := wall.material_override as ShaderMaterial
		check(material != null and material.get_shader_parameter("tone") == expected,
			"D-243 wall material matches the approved Cathedral comparison at %s" % wall.name)
		cathedral_walls += int(cathedral)
	check(cathedral_walls == 5 and walls.size() > cathedral_walls,
		"D-243 covers the five wall meshes shown in B and checks the other zones")
	for floor_mesh: MeshInstance3D in visual.find_children("WalkableFloor*", "MeshInstance3D", false, false):
		var floor_material := floor_mesh.material_override as ShaderMaterial
		check(floor_material != null and floor_material.get_shader_parameter("tone") == GildedMawVisual.STONE,
			"D-243 retains the existing floor stone")
	print("GILDED CATHEDRAL | dark wall meshes=%d | other wall meshes=%d" %
		[cathedral_walls, walls.size() - cathedral_walls])


func _verify_fountains(visual: GildedMawVisual) -> void:
	var anchor: Array = MAP.rooms()["II-P3"].center
	var cell := Vector2i(int(anchor[0]), int(anchor[1]))
	var rooms := visual.find_children("RoomArchitecture_II-*", "Node3D", false, false)
	var coins: Array[Node] = []
	var streams: Array[Node] = []
	var spots := visual.find_children("GoldenSpot*", "SpotLight3D", false, false)
	var fountain_spots := {}
	var baseline := {}
	var samples := {}
	var phase_origins := {}
	for room: Node3D in rooms:
		coins.append_array(room.find_children("Caught coin*", "MeshInstance3D", true, false))
		streams.append_array(room.find_children("Ascending money spine*", "MeshInstance3D", true, false))
		for spot: SpotLight3D in spots:
			var offset := (spot.global_position - room.global_position).abs()
			if offset.x < 2.5 and offset.z < 2.5:
				fountain_spots[spot] = true
				samples[spot] = PackedFloat64Array()
	for spot: SpotLight3D in spots:
		baseline[spot] = spot.light_energy
	check(rooms.size() == 10, "all ten fountain rooms were sampled")
	check(not coins.is_empty() and not streams.is_empty(), "the sculpted fountain contains jet meshes and coins")
	var upward_highlights := 0
	for stream: MeshInstance3D in streams:
		var material := stream.get_active_material(0) as ShaderMaterial
		if material != null and material.shader == GildedMawVisual.CURRENT_SHADER \
				and material.get_shader_parameter("ascending") == true:
			upward_highlights += 1
			phase_origins[material.get_shader_parameter("fountain_origin_y")] = true
	check(upward_highlights == streams.size(), "the original jet meshes carry ascending reflections")
	check(phase_origins.size() >= 2, "different reservoir heights set different reflection phases")
	var rises := {}
	var wraps := {}
	var ghosts := 0
	var flicker := {}
	visual.advance(cell, 0.0)
	for _i in 120:
		var prior := {}
		for coin: MeshInstance3D in coins:
			prior[coin] = [coin.global_position.y, coin.visible]
		visual.advance(cell, 0.04)
		for spot: SpotLight3D in spots:
			if not is_equal_approx(spot.light_energy, baseline[spot]):
				flicker[spot] = true
		for spot: SpotLight3D in samples:
			var history: PackedFloat64Array = samples[spot]
			history.append(spot.light_energy)
			samples[spot] = history
		for coin: MeshInstance3D in coins:
			var change := coin.global_position.y - float(prior[coin][0])
			if change > 0.0001 and coin.visible:
				rises[coin] = true
			if change < -0.1:
				wraps[coin] = true
				if coin.visible or bool(prior[coin][1]):
					ghosts += 1
	check(rises.size() == coins.size(), "each authored coin rises in the fountain")
	check(wraps.size() == coins.size() and ghosts == 0, "the return is concealed by the basin and reservoir")
	check(fountain_spots.size() == 20 and flicker.size() == fountain_spots.size()
			and flicker.keys().all(func(spot: SpotLight3D) -> bool: return fountain_spots.has(spot)),
		"only the twenty existing fountain spots follow the moving reflections")
	var phase_profiles := {}
	for history: PackedFloat64Array in samples.values():
		var peak: float = Array(history).max()
		var profile := PackedInt32Array()
		for energy: float in history:
			profile.append(roundi(100.0 * energy / peak))
		phase_profiles[profile] = true
	check(phase_profiles.size() >= 2, "the two reservoirs do not pulse in lockstep")
	print("GILDED FOUNTAINS | streams=%d ascending=%d cycles=%d visible wraps=%d" % [
		upward_highlights, rises.size(), wraps.size(), ghosts])
	print("GILDED FOUNTAIN SPOTS | fountain spots=%d changing=%d phase profiles=%d" % [
		fountain_spots.size(), flicker.size(), phase_profiles.size()])


func _run() -> void:
	var backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)

	SurvivalState.reset(true)
	var entrance := MAP.entrance()
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [entrance.x, entrance.y], "enemies": []})
	check(SurvivalState._valid_state(SurvivalState.data()), "authored D3 save accepts its entrance cell")
	var invalid := SurvivalState.data().duplicate(true)
	invalid.cell = [0, 0]
	check(not SurvivalState._valid_state(invalid), "authored D3 save rejects a wall cell")
	var world: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	world.battle_scene = ""
	root.add_child(world)
	await process_frame
	await process_frame
	check(world.grid == MAP.rows(), "modern D3 world uses the authored 50-room map")
	check(world._gilded_visual != null, "modern D3 world installs The Gilded Maw visual")
	if world._gilded_visual != null:
		var visual: Node3D = world._gilded_visual
		var eye: float = world.EYE_HEIGHT
		check(visual.find_child("GoldSkyModel", true, false) == null,
			"D-242 does not mount the old wavy sky dome")
		var environments := visual.find_children("*", "WorldEnvironment", false, false)
		var horizon_background := environments[0] as WorldEnvironment if environments.size() == 1 else null
		check(horizon_background != null and horizon_background.environment.background_mode == Environment.BG_COLOR
				and horizon_background.environment.background_color.is_equal_approx(Color("191613")),
			"D-242 reveals the existing background shown in option B")
		_verify_cave(visual, world)
		_verify_cathedral_walls(visual)
		check(not _wall_occludes(visual, Vector3(35, eye, 100), Vector3(42, eye, 100)),
			"east overlook is open at eye level")
		check(not _wall_occludes(visual, Vector3(5, eye, 100), Vector3(-2, eye, 100)),
			"west overlook is open at eye level")
		check(_wall_occludes(visual, Vector3(35, 0.04, 100), Vector3(42, 0.04, 100))
				and world.is_wall(Vector2i(38, 100)) and world.is_wall(Vector2i(2, 100)),
			"the exterior retains its visible base and non-walkable boundary")
		var sea := visual.find_child("Monetary sea field east*", true, false) as MeshInstance3D
		check(sea != null and sea.get_aabb().size.x >= 30.0,
			"the east overlook has a continuous offshore mesh stretching to the horizon")
		var ocean := visual.get_node("DrownedHorizon")
		var surfaces := ocean.find_children("Monetary sea field*", "MeshInstance3D", true, false)
		var breakers := ocean.find_children("Far gold crest*", "MeshInstance3D", true, false)
		check(surfaces.size() == 2 and breakers.size() == 4,
			"the offshore scene exposes water and waves on both coasts")
		for surface: MeshInstance3D in surfaces + breakers:
			for i in surface.mesh.get_surface_count():
				var material := surface.get_active_material(i) as ShaderMaterial
				check(material != null and material.shader == GildedMawVisual.CURRENT_SHADER,
					"%s uses the running gold shader" % surface.name)
		for tower: MeshInstance3D in ocean.find_children("Drowned horizon tower*", "MeshInstance3D", true, false):
			check(not (tower.get_active_material(0) is ShaderMaterial),
				"the current is separate from the submerged stonework")
		_verify_coin_jumps(visual, ocean)
		_verify_fountains(visual)
		var rooms := visual.find_children("RoomArchitecture_*", "Node3D", false, false)
		check(rooms.size() == 50, "all 50 rooms have spatial geometry")
		check(visual.find_children("WalkableFloor*", "MeshInstance3D", false, false).size() > 1,
			"the main route lies on 3D floor meshes")
		check(visual.find_children("EnclosingCeiling*", "MeshInstance3D", false, false).size() > 1,
			"room and corridor roofs are spatial meshes")
		check(visual.find_children("BlenderVault", "Node3D", true, false).size() == 50,
			"all courtyards instantiate a Blender model")
		check(visual.find_children("GoldCore*", "MeshInstance3D", true, false).size() == 100,
			"each court has two modeled gold light sources")
		for feature in ["Dislocated ingot", "Inverted reservoir", "Far gold crest",
				"Concentric lock", "Tooth coffer"]:
			check(not visual.find_children(feature + "*", "MeshInstance3D", true, false).is_empty(),
				"the Blender scene contains " + feature)
		var backdrop := world.find_child("FarBackdrop", true, false) as MeshInstance3D
		check(backdrop != null and not backdrop.visible, "camera carries no image of the environment")
		for piece: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = piece.mesh
			var vertices := 0
			for index in mesh.get_surface_count():
				vertices += mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX].size()
			check(vertices <= 3000, "%s respects the mesh vertex budget" % piece.name)
	world.queue_free()
	await process_frame

	# Conexão real da economia com a cena de batalha: escolhe uma semente cujo líder é ladrão,
	# chama o mesmo pós-turno usado pela IA e confirma saldo, acúmulo e fuga.
	var enemy_id := ""
	for candidate: String in SurvivalStrata.ids_for(3):
		if not SurvivalStrata.is_warden(candidate):
			enemy_id = candidate
			break
	var thief_seed := 1
	while RULES.role(thief_seed, enemy_id, 0) != &"thief" or SurvivalFortune.is_treasure(thief_seed, enemy_id):
		thief_seed += 1
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": thief_seed, "stratum": 3, "cell": [entrance.x, entrance.y],
		"encounter_id": enemy_id, "encounter_instance": enemy_id, "macca": 100,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 80}})
	var battle: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	await process_frame
	await process_frame
	var thief: BattleUnit = null
	for unit: BattleUnit in battle.state.units:
		if unit.id == &"foe_0":
			thief = unit
			break
	check(thief != null and battle._gilded_roles.get(&"foe_0", &"") == &"thief",
		"authored D3 battle assigns the deterministic thief role")
	if thief != null:
		for _turn in 3:
			battle._gilded_thief_after_turn(thief)
		check(int(SurvivalState.data().macca) == 72 and int(battle._gilded_stolen.get(thief.id, 0)) == 28,
			"real battle thief takes 28 Macca across three current-balance turns")
		check(thief.fled, "real battle thief flees after its third turn")
	battle.queue_free()
	await process_frame

	SurvivalState.reset(false)
	var legacy_entrance := SurvivalStrata.entrance(3, false)
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [legacy_entrance.x, legacy_entrance.y], "enemies": []})
	var legacy: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	legacy.battle_scene = ""
	root.add_child(legacy)
	await process_frame
	check(legacy._gilded_visual == null, "legacy D3 keeps the generated neutral visual")
	check(legacy.grid != MAP.rows(), "legacy D3 keeps its generated maze")
	legacy.queue_free()
	await process_frame

	SurvivalState.clear()
	if not backup.is_empty():
		var file := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(backup)
			file.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	print("GILDED MAW WORLD | failures=%d" % failed)
	quit(int(failed != 0))
