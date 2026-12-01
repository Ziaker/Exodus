extends SceneTree

const MAP := preload("res://scripts/survival/sanctuary_of_the_other_map.gd")
const GILDED_MAW := preload("res://scripts/survival/the_gilded_maw_map.gd")

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed += 1
		push_error(message)


func _run() -> void:
	var rows := MAP.rows()
	var origin := MAP.entrance()
	var reachable := SurvivalStrata.distances(rows, origin, 2, true)
	_check(reachable.size() == 1475 and reachable.get(MAP.arena()) == 290, "Authored floor graph")
	var longest_walk := 0
	for index in 200:
		var seed := index * 7919 + 3
		var layout := SurvivalStrata.layout(seed, 2, true)
		_check(layout.demons[layout.warden] == MAP.arena(), "Warden stays at the authored arena")
		_check(not layout.stairs.is_empty() and not layout.return_stairs.is_empty(), "Both stairways must exist")
		if not layout.stairs.is_empty() and not layout.return_stairs.is_empty():
			var walkable := rows.duplicate()
			var stairs: Array[Vector2i] = [layout.stairs.cell, layout.return_stairs.cell]
			for stair in stairs:
				var row: String = walkable[stair.y]
				walkable[stair.y] = row.left(stair.x) + "#" + row.substr(stair.x + 1)
			var route := SurvivalStrata.distances(walkable, origin, 2, true)
			_check(route.size() == reachable.size() - stairs.size() and route.has(MAP.arena()),
				"The stairways must not disconnect the authored floor (seed %d)" % seed)
			longest_walk = maxi(longest_walk, int(route.get(MAP.arena(), 0)))
		var occupied := {}
		for enemy in layout.demons.values():
			occupy(enemy, reachable, occupied)
		var props: Array = layout.events + layout.extra_demons + layout.waystones + layout.chests + layout.traps
		props.append_array([layout.stairs, layout.return_stairs, layout.special_room, layout.wanderer])
		for prop: Dictionary in props:
			if prop.has("cell"):
				occupy(prop.cell, reachable, occupied)
	print("SANCTUARY | 200 layouts with both stairs excluded | longest shortest walk to the arena: ", longest_walk, " steps")

	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "defeated": [SurvivalStrata.warden_of(1)]})
	_check(SurvivalState.descend(), "New run descends through the normal progression")
	_check(SurvivalState.data().cell == [origin.x, origin.y], "First arrival uses the authored entrance")
	_check(SurvivalState.load_from_file() and SurvivalState.uses_authored_second(), "New save retains its map")
	var world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	_check(world.grid == rows and world._sanctuary_visual != null, "SurvivalWorld loads the authored art and grid")
	var last_room := origin
	var remembered_route: RefCounted
	var remembered_time := 0.0
	if world._sanctuary_visual != null:
		var visual: Node = world._sanctuary_visual
		_check(visual._background.texture != null and visual._eyes.rooms.size() > 0 and visual._corridors.eyes.size() == 34,
			"Background, room eyes and corridor globes are installed")
		var seen: Dictionary = {}
		for room: String in visual._data.salas:
			var center: Array = visual._data.salas[room].centro
			var target := MAP.origin() + Vector2i(int(center[0]), -int(center[1]))
			var zone := room.get_slice("-", 0)
			visual.advance(target, 0.0)
			_check(visual._sectors.montados.has(zone) and visual._eyes.rooms.has(room), "Mount the scenery and eyes for " + room)
			seen[zone] = true
		_check(seen.size() == 5, "All five authored sectors are present")
		var distant: Array = visual._data.salas["V-01"].centro
		last_room = MAP.origin() + Vector2i(int(distant[0]), -int(distant[1]))
		remembered_route = visual._eyes._trajectories.values().front()
		world.set_process(false)
		visual.advance(origin, 3.0)
		remembered_time = visual._elapsed
	for edge: Array in MAP.DATA.data.blocked_edges:
		var a := Vector2i(int(edge[0][0]), int(edge[0][1]))
		var b := Vector2i(int(edge[1][0]), int(edge[1][1]))
		_check(not world._can_reach_adjacent(a, b) and not world._can_reach_adjacent(b, a), "Thin wall blocks both directions")
	world.queue_free()
	await process_frame

	SurvivalState.patch({"cell": [last_room.x, last_room.y]})
	var started := Time.get_ticks_msec()
	var reopened: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(reopened)
	var active = reopened._sanctuary_visual
	_check(active != null and active._sectors.montados.has("V"), "Resume directly inside the final sector")
	if active != null:
		print("SANCTUARY | clock before scene exit ", remembered_time, " | clock after reentry ", active._elapsed)
		_check(is_equal_approx(active._elapsed, remembered_time), "Scene reload continues the same in-memory clock")
		_check(active._eyes._trajectories.values().front() == remembered_route, "Reopening reuses the baked eye routes")
		active.advance(last_room, 0.0)
		var eye = active._eyes.rooms["V-01"][0]
		var expected: Vector3 = eye.trajectory.at(remembered_time) + active._offset
		_check(eye.node.global_position.is_equal_approx(expected), "The scene resumes the eye position at that phase")
	print("SANCTUARY | reopening in V-01: ", Time.get_ticks_msec() - started, " ms")
	reopened.queue_free()
	await process_frame

	_check(SurvivalState.load_from_file(), "A save inside the final sector is valid")
	var restored_world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(restored_world)
	var restored_visual = restored_world._sanctuary_visual
	_check(restored_visual != null and is_zero_approx(restored_visual._elapsed),
		"Loading the save starts a fresh visual clock even with the same seed")
	restored_world.queue_free()
	await process_frame

	_check(SurvivalState.ascend() and SurvivalState.descend(), "The same run can leave and reenter the Sanctuary")
	var restored: Array = SurvivalState.data().cell
	_check(Vector2i(int(restored[0]), int(restored[1])) == last_room, "Returning restores the authored location")
	_check(not SurvivalState.descend() and SurvivalState.stratum() == 2, "The arena warden still gates the next stratum")
	SurvivalState.record_victory(SurvivalStrata.warden_of(2), 0)
	_check(SurvivalState.descend() and SurvivalState.stratum() == 3, "Defeating the warden unlocks the next stratum")
	_check(SurvivalState.maze_rows() == GILDED_MAW.rows(), "Modern run enters the authored Gilded Maw on stratum three")
	var old := SurvivalState.reset()
	old.erase("authored_second")
	var legacy_entrance := SurvivalStrata.entrance(2)
	old.merge({"stratum": 2, "seed": 7, "cell": [legacy_entrance.x, legacy_entrance.y]}, true)
	SurvivalState.save_to_file()
	_check(SurvivalState.load_from_file() and not SurvivalState.uses_authored_second(), "Saves without a map flag remain legacy")
	_check(SurvivalState.maze_rows() == SurvivalStrata.maze(7, 2), "Legacy save retains the generated floor")
	var legacy_world: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	root.add_child(legacy_world)
	await process_frame
	_check(legacy_world._sanctuary_visual == null and legacy_world.grid == SurvivalStrata.maze(7, 2),
		"Legacy save opens the generated floor in SurvivalWorld")
	legacy_world.queue_free()
	await process_frame
	SurvivalState.clear()
	print("SANCTUARY | 200 seeds | ", _failed, " failures")
	quit(int(_failed != 0))


func occupy(cell: Vector2i, reachable: Dictionary, occupied: Dictionary) -> void:
	_check(reachable.has(cell) and not occupied.has(cell), "Invalid or duplicate placement at %s" % cell)
	occupied[cell] = true
