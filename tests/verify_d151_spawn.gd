extends SceneTree
## D-188 (criador 2026-11-29): um inimigo novo a cada 18 s de exploração (8 s na lua cheia), em
## lugar aleatório do mundo; só o guardião já está no estrato. Rodar com APPDATA separado.

const SPAWN := preload("res://scripts/survival/survival_spawn.gd")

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
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = true
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	# O relógio é movido só pelo teste.
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _close(w: Control) -> void:
	w.queue_free()
	await process_frame


func _run() -> void:
	for st in [1, 2, 3, 4, 5]:
		await _stratum_checks(st)
	await _clock_checks()
	await _persistence_checks()
	SurvivalState.clear()
	print("D151 SPAWN CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


func _stratum_checks(st: int) -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 11, "stratum": st})
	var authored := SurvivalState.uses_authored_second()
	var w: Control = await _world()
	var warden := SurvivalStrata.warden_of(st)
	_check(w.enemies.entries.size() == 1 and String(w.enemies.entries[0].id) == warden,
			"stratum %d starts with the warden only (%d)" % [st, w.enemies.entries.size()])
	var safe := SurvivalStrata.sanctuary_zone(st, authored)
	var dist := SurvivalStrata.distances(w.grid, SurvivalStrata.entrance(st, authored), st, authored)
	var ids := {warden: true}
	var species := {}
	var cells := {}
	var eyes := 0
	for i in 60:
		var busy := {w.cell: true}
		for c in w.enemies.cells():
			busy[c] = true
		for npc in w.npcs:
			busy[npc.cell] = true
		for prop in w.all_props():
			busy[prop.cell] = true
		var e: Dictionary = w.spawn_enemy()
		_check(not e.is_empty(), "stratum %d spawn %d happens" % [st, i])
		if e.is_empty():
			continue
		var at: Vector2i = e.cell
		var tag := "stratum %d %s %s" % [st, e.id, at]
		_check(not ids.has(e.id), "unique id: " + tag)
		ids[e.id] = true
		species[e.species] = true
		cells[at] = true
		_check((SPAWN.pool(st).has(String(e.species)) or (SPAWN.pool(st).has(SPAWN.ANIMAL_SLOT) and SurvivalData.is_animal_id(String(e.species)))) and not bool(e.warden), "stratum species, never the warden: " + tag)
		_check(dist.has(at) and not safe.has_point(at) and not busy.has(at), "free reachable cell outside the sanctuary: " + tag)
		_check(w.enemy_sprites.has(String(e.id)), "it has a figure in the corridor: " + tag)
		_check(not SurvivalData.encounter_for(String(e.id), [], 11).is_empty(), "it opens a battle: " + tag)
		eyes += int(w.floater_sprites.has(String(e.id)))
	_check(species.size() >= 5, "stratum %d draws many species (%d)" % [st, species.size()])
	_check(cells.size() >= 55, "stratum %d draws many places (%d)" % [st, cells.size()])
	_check((eyes > 0) == (st == 2), "floating eyes only with stratum 2 spawns (st %d: %d)" % [st, eyes])
	await _close(w)
	# Mesma semente e mesma ordem, mesmos inimigos.
	var a := SPAWN.next(11, st, authored, 3, [], {})
	_check(a == SPAWN.next(11, st, authored, 3, [], {}), "stratum %d is seeded" % st)
	var differs := false
	for i in 8:
		differs = differs or SPAWN.next(12, st, authored, i, [], {}) != SPAWN.next(11, st, authored, i, [], {})
	_check(differs, "stratum %d: another seed, other enemies" % st)


## Inimigos que não são ghouls (D-189 solta um ghoul a cada surgimento na Necrópole).
func _foes(w: Control) -> int:
	return w.enemies.entries.filter(func(e: Dictionary) -> bool: return not bool(e.get("ghoul", false))).size()


func _clock_checks() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 5})
	var w: Control = await _world()
	_check(SPAWN.interval(0) == 18.0 and SPAWN.interval(SurvivalFortune.MOON_FULL) == 8.0, "18 s, 8 s on the full moon")
	w._tick_spawn(17.9)
	_check(_foes(w) == 1, "nothing before 18 s")
	w._tick_spawn(0.2)
	_check(_foes(w) == 3, "two enemies at 18 s (D-227)")
	w._tick_spawn(17.9)
	_check(_foes(w) == 3, "the clock restarts")
	w._moon_steps = SurvivalFortune.MOON_FULL * SurvivalFortune.MOON_STEPS
	w._tick_spawn(0.0)
	_check(_foes(w) == 6, "the full moon shortens a running clock and brings 3 (D-227)")
	w._tick_spawn(7.9)
	_check(_foes(w) == 6, "nothing before 8 s on the full moon")
	w._tick_spawn(0.2)
	_check(_foes(w) == 9, "three enemies at 8 s on the full moon (D-227)")
	var expected := 9
	for flag in ["map_open", "menu_open", "pause_open", "service_open", "event_open", "waystone_open"]:
		w.set(flag, true)
		w._tick_spawn(100.0)
		w.set(flag, false)
		expected += 3
		_check(_foes(w) == expected, "the clock never stops with " + flag)
	w.encounter_pending = true
	w._tick_spawn(100.0)
	w.encounter_pending = false
	expected += 3
	_check(_foes(w) == expected, "the clock never stops while a battle opens")
	await _close(w)


func _persistence_checks() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 9})
	var w: Control = await _world()
	var first: Dictionary = w.spawn_enemy()
	var second: Dictionary = w.spawn_enemy()
	w._tick_spawn(6.0)
	w._save_state()
	SurvivalState.save_to_file()
	var before: Array = w.enemies.serialise()
	await _close(w)
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "the save with spawned enemies loads")
	w = await _world()
	_check(w.enemies.serialise() == before, "the same enemies in the same places after reload")
	_check(is_equal_approx(w._spawn_clock, 6.0), "the clock resumes (%f)" % w._spawn_clock)
	await _close(w)
	SurvivalState.record_victory(String(first.id), 1, String(first.id))
	w = await _world()
	var ids: Array = w.enemies.entries.map(func(e: Dictionary) -> String: return String(e.id))
	_check(not ids.has(first.id) and ids.has(second.id), "a defeated spawn stays gone")
	for i in 40:
		var e: Dictionary = w.spawn_enemy()
		_check(String(e.id) != String(first.id), "a defeated id is never reused")
	w._save_state()
	var kept: int = w.enemies.entries.size()
	await _close(w)
	# Descer e voltar: cada estrato guarda os seus.
	SurvivalState._transition_stratum(2)
	_check((SurvivalState.data().spawned as Array).is_empty() and int(SurvivalState.data().spawn_count) == 0,
			"a new stratum starts empty")
	SurvivalState.save_to_file()
	_check(SurvivalState.load_from_file(), "the save with stratum history loads")
	SurvivalState._transition_stratum(1)
	w = await _world()
	_check(w.enemies.entries.size() == kept, "returning keeps the stratum's enemies (%d/%d)" % [w.enemies.entries.size(), kept])
	await _close(w)
	# Save antigo, sem os campos novos (nem no histórico).
	SurvivalState._transition_stratum(2)
	SurvivalState.save_to_file()
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SurvivalState.SAVE_PATH))
	for key in ["spawned", "spawn_count", "spawn_clock"]:
		parsed.state.erase(key)
		for step: Dictionary in parsed.state.stratum_history.values():
			step.erase(key)
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(parsed))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "a save from before D-188 still loads")
	_check((SurvivalState.data().spawned as Array).is_empty(), "and starts without spawned enemies")
