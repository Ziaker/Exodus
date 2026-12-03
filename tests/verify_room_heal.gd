extends SceneTree
## Cura por sala (criador 2026-12-03): ver todos os tiles de uma sala do mapa autoral cura HP e EN
## do grupo todo, uma vez por sala por run; quem caiu continua caÃ­do; a sala fica azul no mapa.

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


func _world() -> Control:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7, "party": [SurvivalAllies.yoch_member("rh_y"), SurvivalAllies.anubis_member("rh_a")]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _hurt() -> void:
	var s := SurvivalState.data()
	var party: Array = (s.party as Array).duplicate(true)
	for m in party:
		m["hp"] = 1
		m["en"] = 0
	SurvivalState.patch({"fallen_hp": 1, "fallen_en": 0, "party": party})


func _run() -> void:
	var w: Control = await _world()
	var rooms: Array = w.heal_rooms()
	_check(rooms.size() >= 40, "the Necropolis has many healing rooms (%d)" % rooms.size())
	var room: Dictionary = rooms[rooms.size() / 2]
	var cells: Array = room.cells
	_check(cells.size() >= 15 and cells.size() <= 25, "a room is about a 5x5 (%d tiles)" % cells.size())
	_check(not w.room_healed(String(room.id)), "the room starts unhealed")

	# Tiles vistos sÃ³ em parte: nada acontece.
	_hurt()
	for i in cells.size() - 1:
		w.map_seen[cells[i]] = true
	w._check_room_heal()
	_check(SurvivalState.data().fallen_hp == 1, "a partly seen room does not heal")
	_check(not w.room_healed(String(room.id)), "a partly seen room is not marked")

	# Ãšltimo tile visto: cura o Fallen e o grupo (EN cheio), uma vez.
	w.map_seen[cells[cells.size() - 1]] = true
	w._check_room_heal()
	_check(w.room_healed(String(room.id)), "the fully seen room is marked done")
	_check(SurvivalState.data().fallen_hp == SurvivalState.fallen_max_hp(), "the Fallen is fully healed")
	_check(SurvivalState.data().fallen_en == SurvivalState.fallen_max_en(), "the Fallen EN is full")
	for m in SurvivalState.party():
		var st := SurvivalState.member_stats(m)
		_check(int(m.hp) == st.max_hp and int(m.en) == st.max_en, "ally %s is full" % m.name)
	_check(w._room_tint_cells().has(cells[0]) and w._tile_tint(cells[0]).a > 0.0, "the done room is tinted on the map")

	# SÃ³ uma vez por sala.
	_hurt()
	w._check_room_heal()
	_check(SurvivalState.data().fallen_hp == 1, "a room heals only once")

	# Quem caiu continua caÃ­do.
	var w2: Control = await _world()
	_check(SurvivalState.party().size() == 2, "the test party has two allies")
	var room2: Dictionary = w2.heal_rooms()[3]
	var party: Array = (SurvivalState.data().party as Array).duplicate(true)
	if not party.is_empty():
		party[0]["down"] = true
		party[0]["hp"] = 0
		SurvivalState.patch({"party": party})
		for c in room2.cells:
			w2.map_seen[c] = true
		w2._check_room_heal()
		var after: Dictionary = SurvivalState.party()[0]
		_check(bool(after.get("down", false)) and int(after.hp) == 0, "a fallen ally stays down")
		# Só o caído precisa de cura: a sala não diz "restored" (nada foi restaurado).
		_check(SurvivalState.needs_heal(true) and not SurvivalState.needs_heal(false),
				"a downed ally alone does not count as a room heal")

	# Salas que tocam o santuÃ¡rio ficam de fora.
	var safe := SurvivalStrata.sanctuary_zone(1, false)
	for r: Dictionary in w2.heal_rooms():
		for c: Vector2i in r.cells:
			if safe.has_point(c):
				_check(false, "room %s touches the sanctuary" % r.name)
				break

	# O estado sobrevive ao salvar e carregar.
	var done_before: Array = (SurvivalState.data().get("rooms_healed", []) as Array).duplicate()
	_check(done_before.size() == 1, "one room is recorded (%d)" % done_before.size())
	SurvivalState.save_to_file()
	var restored := SurvivalState.read_slot(SurvivalState.slot())
	_check(not restored.is_empty(), "the saved run reads back")
	_check(restored.get("rooms_healed", []) == done_before, "healed rooms survive save and load")
	SurvivalState.reset(true)
	_check((SurvivalState.data().get("rooms_healed", []) as Array).is_empty(), "a new run starts with no healed rooms")
	print("ROOM HEAL CHECKS PASSED: %d FAILED: %d" % [checks, 1 if failed else 0])
	quit(1 if failed else 0)

