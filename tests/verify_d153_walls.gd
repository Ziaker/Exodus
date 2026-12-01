extends SceneTree
## D-190 (criador 2026-11-29): 3 paredes falsas por run na Necrópole. Por sorteio, nicho com baú
## dourado ou atalho; revelam-se batendo 3×, pela luz pendular (jogador a até 3 casas) ou pelo NPC
## de pista (se o jogador já passou por lá); depois Z abre. Pêndulo em todas as salas; 3 NPCs,
## um por parede. Rodar com APPDATA separado.

const WALLS := preload("res://scripts/survival/survival_walls.gd")
const ROOMS := preload("res://scripts/survival/survival_rooms.gd")
const SEEDS := 150

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _world(seed: int, fresh: bool = true) -> Control:
	if fresh:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": seed})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = true
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _close(node: Node) -> void:
	node.queue_free()
	await process_frame


## Casa vizinha aberta de onde se encara a parede: {cell, facing}.
func _approach(w: Control, wall: Dictionary) -> Dictionary:
	for d in 4:
		var from: Vector2i = wall.cell - w.DIRS[d]
		if not w.is_wall(from) and SurvivalStrata.edge_is_open(from, wall.cell, 1) and not w._is_stair_cell(from):
			return {"cell": from, "facing": d}
	return {}


func _stand(w: Control, spot: Dictionary) -> void:
	w.cell = spot.cell
	w.facing = spot.facing
	w.busy = false
	w._snap_to_state()


func _run() -> void:
	_placement_checks()
	await _play_checks()
	await _light_checks()
	await _hint_checks()
	SurvivalState.clear()
	print("D153 WALL CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _placement_checks() -> void:
	var kinds := {"reward": 0, "shortcut": 0}
	var start := SurvivalStrata.NECROPOLE.entrance()
	var posts := {}
	for post: Dictionary in preload("res://scripts/survival/survival_posts.gd").all():
		posts[post.cell] = true
		posts[post.cell + Vector2i.DOWN] = true
	_check(WALLS.lamp_anchors().size() == 55, "a pendulum for every room")
	for seed in SEEDS:
		SurvivalState.reset()
		var rows := SurvivalFortune.necropole_rows(seed)
		var walls := WALLS.for_seed(seed)
		_check(walls.size() == 3, "seed %d: 3 walls (%d)" % [seed, walls.size()])
		var closed := {}
		var rooms := {}
		for wall: Dictionary in walls:
			var c: Vector2i = wall.cell
			var tag := "seed %d %s %s" % [seed, wall.kind, c]
			kinds[wall.kind] += 1
			closed[c] = true
			rooms[SurvivalProps.necropole_zone_of(c).room] = true
			_check(SurvivalStrata.is_floor(rows, c) and not posts.has(c) and not SurvivalStrata.sanctuary_zone(1).has_point(c), "free spot " + tag)
			_check(WALLS.beam_reaches(c), "the light reaches " + tag)
			if wall.kind == "reward":
				var squares := ROOMS.squares_for(rows, c, 1)
				_check(not squares.is_empty() and not squares.has(c), "a niche against a room wall " + tag)
		_check(rooms.size() == 3, "seed %d: three rooms" % seed)
		var total := WALLS._walk(rows, start, {}).size()
		_check(WALLS._walk(rows, start, closed).size() == total - 3, "seed %d: closed walls cut nothing" % seed)
		for wall: Dictionary in walls:
			if wall.kind == "shortcut":
				var ends: Array[Vector2i] = []
				for d: Vector2i in SurvivalProps.DIRS:
					var n: Vector2i = wall.cell + d
					if SurvivalStrata.is_floor(rows, n) and SurvivalStrata.edge_is_open(wall.cell, n, 1):
						ends.append(n)
				_check(ends.size() == 2 and int(WALLS._walk(rows, ends[0], closed).get(ends[1], 0)) >= 20, "seed %d: a real shortcut" % seed)
		var lay := SurvivalStrata.layout(seed, 1)
		_check(lay.false_walls == walls and lay.hints.size() == 3, "seed %d: three strangers" % seed)
		var objects: Array = (lay.chests + lay.waystones.slice(1) + lay.events).map(func(o: Dictionary) -> Vector2i: return o.cell)
		objects.append(lay.stairs.cell)
		objects.append_array(lay.spare)
		if not lay.special_room.is_empty():
			objects.append(lay.special_room.cell)
		var told := {}
		for hint: Dictionary in lay.hints:
			told[hint.wall] = true
			var squares := ROOMS.squares_for(lay.maze, hint.cell, 1)
			_check(not squares.is_empty() and not objects.has(hint.cell) and not closed.has(hint.cell), "seed %d: stranger in a room" % seed)
			_check(WALLS._walk(rows, start, closed).has(hint.cell), "seed %d: stranger reachable" % seed)
			objects.append(hint.cell)
			_check(ResourceLoader.exists(WALLS.hint_picture(seed, hint.id)), "seed %d: the stranger has a figure" % seed)
		_check(told.size() == 3, "seed %d: one stranger per wall" % seed)
		for wall: Dictionary in walls:
			for other: Vector2i in objects:
				var gap: Vector2i = other - (wall.cell as Vector2i)
				_check(gap != Vector2i.ZERO, "seed %d: nothing inside a wall" % seed)
				if wall.kind == "reward":
					_check(maxi(absi(gap.x), absi(gap.y)) >= 2, "seed %d: room around the niche chest (%s %s)" % [seed, wall.cell, other])
	var share := float(kinds.reward) / float(kinds.reward + kinds.shortcut)
	_check(share > 0.42 and share < 0.58, "reward or shortcut half and half (%.3f)" % share)
	print("D153 reward share %.3f" % share)


func _seed_with(kind: String) -> int:
	for seed in range(1, 500):
		if WALLS.for_seed(seed).any(func(w: Dictionary) -> bool: return w.kind == kind):
			return seed
	return 1


func _play_checks() -> void:
	for kind: String in ["reward", "shortcut"]:
		var seed := _seed_with(kind)
		var w: Control = await _world(seed)
		var wall: Dictionary = w.false_walls.filter(func(x: Dictionary) -> bool: return x.kind == kind)[0]
		var at: Vector2i = wall.cell
		_check(w.false_walls.size() == 3 and w.wall_models.size() == 3, "three stone blocks stand")
		_check(w.is_wall(at), "the closed wall is a wall")
		var spot := _approach(w, wall)
		_check(not spot.is_empty(), "the wall can be faced")
		_stand(w, spot)
		_check(not w._can_step(w.cell, at), "it cannot be walked through")
		_check(not w.chests.any(func(c: Dictionary) -> bool: return c.cell == at), "no chest shows before opening")
		w.talk()
		_check(w.is_wall(at), "Z does nothing before it is revealed")
		for i in 2:
			w.request(w.Act.FORWARD)
			w.busy = false
		_check(not bool(w._wall_state(wall.id).revealed) and w.cell == spot.cell, "two knocks are not enough")
		w.request(w.Act.FORWARD)
		w.busy = false
		_check(bool(w._wall_state(wall.id).revealed), "the third knock reveals it")
		_check(w.is_wall(at) and (w.wall_models[wall.id].find_child("Cracks", true, false) as Node3D).visible, "revealed, still closed, cracked")
		w._redraw()
		w.automap.queue_redraw()
		w.toggle_map()
		for _i in 3:
			await process_frame
		w.toggle_map()
		w._save_state()
		await _close(w)
		Engine.remove_meta(SurvivalState.META_KEY)
		_check(SurvivalState.load_from_file(), "the save loads with a revealed wall")
		w = await _world(seed, false)
		_stand(w, spot)
		_check(w.is_wall(at) and bool(w._wall_state(wall.id).revealed), "revealed after reload")
		_check(w.talk(), "Z opens it")
		_check(not w.is_wall(at) and bool(w._wall_state(wall.id).open) and not w.wall_models.has(wall.id), "open")
		if kind == "reward":
			var chest: Dictionary = w.prop_near()
			_check(chest.get("cell", Vector2i(-1, -1)) == at and chest.get("tier", "") == "rare", "a golden chest in the niche")
			_check(w.talk() and (SurvivalState.data().opened_chests as Array).has(chest.id), "its loot can be taken")
		else:
			_check(w._can_step(w.cell, at), "the passage is open")
		w._save_state()
		await _close(w)
		Engine.remove_meta(SurvivalState.META_KEY)
		_check(SurvivalState.load_from_file(), "the save loads with an open wall")
		w = await _world(seed, false)
		_check(not w.is_wall(at) and w.wall_models.size() == 2, "stays open")
		_check(w.chests.filter(func(c: Dictionary) -> bool: return c.cell == at).size() == int(kind == "reward"), "the chest stays in the niche")
		await _close(w)


func _light_checks() -> void:
	var tested := 0
	for seed in [1, 2, 3, 4, 5, 6]:
		var w: Control = await _world(seed)
		var rig: Node = w.viewport.find_children("*", "SpotLight3D", true, false)[0].get_parent()
		_check(rig.lamps.size() == 55, "55 pendulums in the world")
		for wall: Dictionary in w.false_walls:
			# Longe: a luz passa e nada acontece.
			w.cell = wall.cell + Vector2i(4, 0)
			for k in 60:
				rig.clock = rig.PERIOD * k / 60.0
				rig.place_lights()
				w._tick_walls()
			_check(not bool(w._wall_state(wall.id).revealed), "seed %d %s: too far for the light" % [seed, wall.id])
			w.cell = wall.cell + Vector2i(2, 1)
			var revealed := false
			for k in 240:
				rig.clock = rig.PERIOD * k / 240.0
				rig.place_lights()
				w._tick_walls()
				if bool(w._wall_state(wall.id).revealed):
					revealed = true
					break
			_check(revealed, "seed %d %s %s: the swinging light reveals it" % [seed, wall.id, wall.cell])
			tested += 1
		await _close(w)
	_check(tested == 18, "walls lit in play")


func _hint_checks() -> void:
	var w: Control = await _world(11)
	var strangers: Array = w.npcs.filter(func(n: Dictionary) -> bool: return n.get("role", "") == "hint")
	_check(strangers.size() == 3 and strangers.all(func(n: Dictionary) -> bool: return w.npc_sprites.has(w._npc_key(n))), "three strangers on the map")
	var npc: Dictionary = strangers[0]
	var wall: Dictionary = w.false_walls.filter(func(x: Dictionary) -> bool: return x.id == npc.wall)[0]
	w.cell = npc.cell
	w._snap_to_state()
	w.visited.clear()
	w.visited[npc.cell] = true
	_check(w.talk() and w.dialogue.is_open, "the stranger talks")
	_check(not bool(w._wall_state(wall.id).revealed), "not walked there yet: no mark")
	w.dialogue.close() if w.dialogue.has_method("close") else null
	w.dialogue.is_open = false
	w.visited[wall.cell + Vector2i(1, 0)] = true
	_check(w.talk() and bool(w._wall_state(wall.id).revealed), "walked past: the stranger marks it")
	for other: Dictionary in w.false_walls:
		if other.id != wall.id:
			_check(not bool(w._wall_state(other.id).revealed), "only its own wall")
	_check(String(w.use_hint(npc)).begins_with("You already"), "nothing more to tell")
	await _close(w)
	w = await _world(11, true)
	SurvivalState.patch({"stratum": 3})
	await _close(w)
	w = await _world(11, false)
	_check(w.false_walls.is_empty() and w.wall_models.is_empty(), "no false walls outside the Necropolis")
	await _close(w)
