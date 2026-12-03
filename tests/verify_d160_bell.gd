extends SceneTree
## D-197 (criador 2026-11-29): um sino por zona; 3 batidas seguidas no centro da barra; errando,
## recomeça; acertando, a zona inteira aparece no mapa. Rodar com APPDATA separado.

const BELL := preload("res://scripts/survival/survival_bell.gd")
const ROOMS := preload("res://scripts/survival/survival_rooms.gd")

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


func _world(fresh: bool = true) -> Control:
	if fresh:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": 7})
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


## Bate com o marcador na fração `at` do trilho.
func _strike(w: Control, at: float) -> void:
	w.bell_bar._elapsed = w.bell_bar.duration * at
	w.strike_bell()
	await process_frame
	await process_frame


func _zone_cells(w: Control, zone: String) -> Array:
	var out: Array = []
	for y in w.grid.size():
		for x in String(w.grid[y]).length():
			var c := Vector2i(x, y)
			if not w.is_wall(c) and SurvivalProps.necropole_zone_of(c).code == zone:
				out.append(c)
	return out


func _run() -> void:
	_layout_checks()
	await _play_checks()
	SurvivalState.clear()
	print("D160 BELL CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _layout_checks() -> void:
	for seed in 150:
		SurvivalState.reset()
		var lay := SurvivalStrata.layout(seed, 1)
		var zones := {}
		_check(lay.bells.size() == 5, "seed %d: five bells (%d)" % [seed, lay.bells.size()])
		var others: Array = (lay.chests + lay.waystones + lay.events + lay.hints + lay.confessors).map(func(o: Dictionary) -> Vector2i: return o.cell)
		others.append(lay.stairs.cell)
		others.append_array(lay.spare)
		for bell: Dictionary in lay.bells:
			zones[bell.zone] = true
			_check(SurvivalProps.necropole_zone_of(bell.cell).code == bell.zone, "seed %d: bell in its zone" % seed)
			_check(not ROOMS.squares_for(lay.maze, bell.cell, 1).is_empty(), "seed %d: bell in a room with space" % seed)
			for other: Vector2i in others:
				var gap: Vector2i = other - (bell.cell as Vector2i)
				_check(maxi(absi(gap.x), absi(gap.y)) >= 2, "seed %d: nothing touches the bell" % seed)
		_check(zones.size() == 5, "seed %d: one per zone" % seed)
		_check(lay.confessors.size() == 5, "seed %d: confessors still fit" % seed)
		_check(lay.spare.size() >= SurvivalAllies.encounter_count(seed, 1) + 1, "seed %d: recruits still fit" % seed)
	_check(SurvivalStrata.layout(7, 3).bells.is_empty(), "no bells outside the Necropolis")


func _play_checks() -> void:
	var w: Control = await _world()
	_check(w.bells.size() == 5 and w.bell_models.size() == 5, "five bells stand")
	var bell: Dictionary = w.bells[2]
	w.cell = bell.cell
	w._snap_to_state()
	_check(w.bell_near() == bell, "the bell answers on its square")
	var cells := _zone_cells(w, bell.zone)
	var unseen := cells.filter(func(c: Vector2i) -> bool: return not w.map_seen.has(c)).size()
	_check(unseen > 100, "most of the zone is unknown (%d)" % unseen)
	var other_before := _zone_cells(w, "I").filter(func(c: Vector2i) -> bool: return w.map_seen.has(c)).size()
	_check(w.talk() and w.bell_open and w.bell_bar.visible and w._is_modal_open(), "Z starts the ringing")
	var foes: int = w.enemies.entries.size()
	w._tick_spawn(100.0)
	# D-227 (2026-12-02): o relógio de surgimento nunca pausa, nem com o sino aberto.
	_check(w.enemies.entries.size() > foes, "the enemy clock keeps running while ringing (D-227)")
	await _strike(w, 0.5)
	_check(w.bell_hits == 1 and w.bell_open, "a centre strike counts")
	await _strike(w, 0.5)
	_check(w.bell_hits == 2, "two in a row")
	await _strike(w, 0.6)
	_check(w.bell_hits == 0 and w.bell_open and w.bell_bar.visible, "a side strike resets and the bar returns")
	await _strike(w, 0.5)
	await _strike(w, 0.05)
	_check(w.bell_hits == 0, "outside resets")
	await _strike(w, 0.5)
	w.bell_bar._elapsed = w.bell_bar.duration * 2.0
	w.bell_bar._process(0.01)
	await process_frame
	await process_frame
	_check(w.bell_hits == 0 and w.bell_open and w.bell_bar.visible, "letting the marker pass is a miss")
	await _strike(w, 0.5)
	w.close_bell()
	_check(not w.bell_open and not w.bell_bar.visible and not w.bell_rung(bell.id), "X lets go and spends nothing")
	w.talk()
	_check(w.bell_hits == 0, "a new try starts from zero")
	for i in 3:
		await _strike(w, 0.5)
	_check(not w.bell_open and w.bell_rung(bell.id), "three centre strikes ring it")
	_check(cells.all(func(c: Vector2i) -> bool: return w.map_seen.has(c)), "the whole zone is on the map (%d cells)" % cells.size())
	_check(_zone_cells(w, "I").filter(func(c: Vector2i) -> bool: return w.map_seen.has(c)).size() == other_before, "only that zone")
	_check(w.talk() and not w.bell_open, "a rung bell stays silent")
	w._redraw()
	w.toggle_map()
	for _i in 3:
		await process_frame
	w.toggle_map()
	w._save_state()
	w.queue_free()
	await process_frame
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the save loads")
	w = await _world(false)
	_check(w.bell_rung(bell.id) and cells.all(func(c: Vector2i) -> bool: return w.map_seen.has(c)), "it persists")
	w.queue_free()
	await process_frame
