extends SceneTree
## Exports the authored Survival landings for the Blender Monetary Fluid library.

const MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const OUTPUT := "res://assets/generated/ambiente-e-interacoes/the_gilded_maw/oceano_estudo/sea_coin_tracks.json"
const PROFILE := "res://captures/gilded_fluid_presets/profile_export/"


func _initialize() -> void:
	_run.call_deferred()


func _blender(point: Vector3) -> Array[float]:
	return [point.x, -point.z, point.y]


func _run() -> void:
	var expected := ProjectSettings.globalize_path(PROFILE).replace("\\", "/").to_lower()
	var data_dir := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if not data_dir.begins_with(expected):
		push_error("Use an isolated Godot profile under " + PROFILE)
		quit(2)
		return
	var entrance := MAP.entrance()
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 731, "stratum": 3, "cell": [entrance.x, entrance.y], "enemies": []})
	var world: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	world.enemies_enabled = false
	world.battle_scene = ""
	root.add_child(world)
	var visual := world._gilded_visual as GildedMawVisual
	if visual == null:
		push_error("The Gilded Maw visual must load before exporting sea tracks")
		quit(1)
		return
	var origin: Vector3 = visual.get_node("DrownedHorizon").global_position
	var routes: Array[Dictionary] = []
	var coast := {}
	var floors := {}
	for id in ["III-L2", "III-L3"]:
		var center: Array = MAP.rooms()[id].center
		var side := 1 if id == "III-L2" else -1
		var local_x := float(center[0]) - origin.x
		var local_y := origin.z - float(center[1])
		floors[str(side)] = [local_x - 2.5, local_x + 2.5, local_y - 2.5, local_y + 2.5]
	for route in visual._sea_coin_jumps._leaps:
		var landing: Vector3 = route.landing - origin
		var side := int(signf(landing.x))
		var spin: Quaternion = route.final_spin
		routes.append({
			"id": String(route.coin.name),
			"source": _blender(route.source - origin),
			"landing": _blender(landing),
			"spin_axis": _blender(route.spin_axis),
			"spin_start": route.spin_start, "spin_travel": route.spin_travel,
			"final_spin": [spin.w, spin.x, -spin.z, spin.y],
			"scale": route.scale_factor, "duration": route.duration, "height": route.height,
			"rest": route.rest, "period": route.period, "phase": route.phase,
		})
		coast[str(side)] = landing.x
	if routes.size() != 14 or coast.size() != 2:
		push_error("Expected fourteen routes to two dry coasts")
		quit(1)
		return
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write sea route library: %s" % error_string(FileAccess.get_open_error()))
		quit(1)
		return
	file.store_string(JSON.stringify({"routes": routes, "coast": coast, "floors": floors,
		"lip_depth": visual.LOOKOUT_LIP_DEPTH, "lip_height": visual.LOOKOUT_LIP_HEIGHT,
		"settle": visual.SEA_COIN_JUMPS.SETTLE_TIME, "recess": visual.SEA_COIN_JUMPS.RECESS_TIME}, "\t") + "\n")
	file.close()
	print("FLUID SEA | routes=%d dry coasts=%d" % [routes.size(), coast.size()])
	quit(0)
