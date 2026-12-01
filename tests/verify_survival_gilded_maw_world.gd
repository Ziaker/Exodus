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
		var sky_clip := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(sky_clip != null and sky_clip.is_playing(), "the imported Blender sky clip is running")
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
