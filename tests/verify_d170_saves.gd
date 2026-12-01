extends SceneTree
## D-207 (criador 2026-11-30): CONTINUE / NEW RUN e 3 saves. O save 1 é o arquivo de antes;
## NEW RUN por cima de um save ocupado pede um segundo Z; nada muda até o personagem ser
## confirmado; NEW RUN e DAILY dentro do jogo usam o save atual; a morte esvazia só o save atual;
## o progresso entre runs (meta) é um só.
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failures := 0
var _backup := {}


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)
		print("FAIL: " + reason)


func _wait_scene(path: String, limit := 300) -> bool:
	for _i in limit:
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


## Espera a troca de tela interna terminar (escurece e clareia).
func _settle(c: Control) -> void:
	for _i in 200:
		if not is_instance_valid(c) or not c.leaving():
			break
		await process_frame
	await process_frame


func _key(c: Control, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	c._unhandled_input(e)


func _text(slot: int) -> String:
	var path := SurvivalState.slot_path(slot)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _wipe() -> void:
	for n in SurvivalState.SLOT_COUNT:
		SurvivalState.set_slot(n + 1)
		SurvivalState.clear()
	SurvivalState.set_slot(1)


func _make(slot: int, who: String, patch := {}) -> void:
	SurvivalState.set_slot(slot)
	SurvivalState.reset(true, who)
	if not patch.is_empty():
		SurvivalState.patch(patch)
	Engine.remove_meta(SurvivalState.META_KEY)


func _open() -> Control:
	change_scene_to_file(SurvivalSaves.SCENE)
	await _wait_scene(SurvivalSaves.SCENE)
	await process_frame
	return current_scene


func _run() -> void:
	for n in SurvivalState.SLOT_COUNT:
		var path := SurvivalState.slot_path(n + 1)
		if FileAccess.file_exists(path):
			_backup[path] = FileAccess.get_file_as_string(path)
	_slots()
	_old_save()
	await _empty_screen()
	await _continue_flow()
	await _new_run_flow()
	await _overwrite()
	await _in_game()
	_wipe()
	for path: String in _backup:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(_backup[path])
		f.close()
	print("VERIFY_D170_SAVES: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _slots() -> void:
	_wipe()
	check(SurvivalState.slot_path(1) == SurvivalState.SAVE_PATH, "Save 1 is the file from before")
	check(SurvivalState.slot_path(2) != SurvivalState.slot_path(3) and SurvivalState.slot_path(2) != SurvivalState.SAVE_PATH, "Three files")
	for n in 3:
		check(SurvivalState.summary(n + 1).is_empty(), "Save %d starts empty" % (n + 1))
	_make(2, "anpu", {"macca": 140, "stratum": 1, "continues": 2})
	check(SurvivalState.summary(1).is_empty() and SurvivalState.summary(3).is_empty(), "Only save 2 was written")
	var sum := SurvivalState.summary(2)
	check(String(sum.hero) == "ANPU" and sum.macca == 140 and sum.stratum == 1 and sum.continues == 2 and sum.max_continues == 3,
			"Summary %s" % str(sum))
	check(not Engine.has_meta(SurvivalState.META_KEY), "Reading a summary loads nothing")
	_make(3, "fallen", {"macca": 315, "omen": 4, "continues": 1})
	check(SurvivalState.summary(3).max_continues == 2, "OMEN 4 shows 2 continues at most")
	var two := _text(2)
	_make(1, "fallen")
	check(_text(2) == two, "Writing save 1 leaves save 2 alone")
	# a run na memória nunca vai para outro save
	SurvivalState.set_slot(2)
	check(SurvivalState.load_from_file() and SurvivalState.anpu_run(), "Load save 2")
	SurvivalState.set_slot(3)
	check(not Engine.has_meta(SurvivalState.META_KEY), "Changing save drops the run in memory")
	SurvivalState.save_to_file()
	check(SurvivalState.summary(3).macca == 315, "Save 3 untouched")
	# a morte esvazia só o save em uso
	SurvivalState.set_slot(2)
	SurvivalState.load_from_file()
	SurvivalState.clear()
	check(SurvivalState.summary(2).is_empty() and not SurvivalState.summary(1).is_empty() and not SurvivalState.summary(3).is_empty(),
			"Clearing empties only the current save")
	var f := FileAccess.open(SurvivalState.slot_path(2), FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	check(SurvivalState.summary(2).is_empty(), "An unreadable file shows as empty")


func _old_save() -> void:
	_wipe()
	var s := SurvivalState.reset(true).duplicate(true)
	s["macca"] = 77
	var f := FileAccess.open("user://exodus_survival_run.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SurvivalState.SAVE_VERSION, "state": s}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.summary(1).macca == 77, "The single save from before is save 1")


func _empty_screen() -> void:
	_wipe()
	var c := await _open()
	check(c.screen == "menu" and c.heading() == "SURVIVAL" and c.MENU == ["CONTINUE", "NEW RUN"], "Menu")
	check(not c.is_enabled(0) and c.is_enabled(1) and c.index == 1, "CONTINUE off without a save")
	_key(c, KEY_UP)
	_key(c, KEY_Z)
	await _settle(c)
	check(c.screen == "menu", "A disabled CONTINUE does nothing")
	var screen := Rect2(Vector2.ZERO, Vector2(816, 624))
	check(screen.encloses(c.MENU_WINDOW) and screen.encloses(c.LIST) and screen.encloses(c.CARD) and not c.LIST.intersects(c.CARD), "Windows on screen")
	_key(c, KEY_DOWN)
	_key(c, KEY_Z)
	await _settle(c)
	check(c.screen == "list" and c.mode == "new" and c.heading() == "NEW RUN" and c.index == 0, "NEW RUN list")
	check(c.sheet_lines(0)[0].text == "EMPTY" and c.is_enabled(2), "Empty saves can be picked")
	for line: Dictionary in c.sheet_lines(0):
		check(c.CARD.has_point(line.at), "Line inside the sheet")
	_key(c, KEY_X)
	await _settle(c)
	check(c.screen == "menu" and c.index == 1, "X returns to the menu")


func _continue_flow() -> void:
	_wipe()
	_make(2, "anpu", {"macca": 140, "continues": 2})
	_make(3, "fallen", {"macca": 315, "continues": 1})
	var c := await _open()
	check(c.index == 0 and c.is_enabled(0), "CONTINUE selected when there is a save")
	_key(c, KEY_Z)
	await _settle(c)
	check(c.screen == "list" and c.heading() == "CONTINUE" and c.index == 1, "The first used save is selected")
	var lines: Array = c.sheet_lines(1).map(func(l: Dictionary) -> String: return l.text)
	check(lines == ["ANPU", "STRATUM 1/5", "MACCA 140M", "CONTINUES 2/3"], "Sheet %s" % str(lines))
	for line: Dictionary in c.sheet_lines(1):
		var w: float = c.font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.px).x
		check(line.at.x + w < c.CARD.end.x - 6.0 and line.at.y < c.CARD.end.y - 8.0, "Fits: " + line.text)
	_key(c, KEY_UP)
	check(c.index == 0 and not c.is_enabled(0), "An empty save is off in CONTINUE")
	_key(c, KEY_Z)
	await _settle(c)
	check(c.screen == "list", "It cannot be continued")
	# mouse
	var move := InputEventMouseMotion.new()
	move.position = c.row_rect(2).get_center()
	root.push_input(move, true)
	await process_frame
	check(c.index == 2, "The mouse selects")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = c.row_rect(2).get_center()
	root.push_input(click, true)
	check(await _wait_scene(SurvivalData.WORLD_SCENE), "A click continues the run")
	check(SurvivalState.slot() == 3 and int(SurvivalState.data().macca) == 315 and not SurvivalState.anpu_run(), "Save 3 is playing")
	var two := _text(2)
	SurvivalState.patch({"macca": 400})
	check(SurvivalState.summary(3).macca == 400 and _text(2) == two, "The game writes only save 3")
	current_scene.queue_free()
	await process_frame


func _new_run_flow() -> void:
	_wipe()
	_make(1, "fallen", {"macca": 11})
	var one := _text(1)
	var c := await _open()
	_key(c, KEY_DOWN)
	_key(c, KEY_Z)
	await _settle(c)
	_key(c, KEY_DOWN)
	_key(c, KEY_Z)
	check(c.armed == -1 and c.leaving(), "An empty save needs no warning")
	check(await _wait_scene(SurvivalSelect.SCENE), "Character selection")
	check(SurvivalState.summary(2).is_empty() and _text(1) == one, "Nothing written yet")
	_key(current_scene, KEY_X)
	check(await _wait_scene(SurvivalSaves.SCENE), "X returns to the saves")
	await process_frame
	c = current_scene
	check(c.screen == "list" and c.mode == "new" and c.index == 1, "Back on the same save")
	check(not Engine.has_meta(SurvivalSaves.PENDING_META) and not Engine.has_meta(SurvivalSaves.RETURN_META), "No leftovers")
	_key(c, KEY_Z)
	check(await _wait_scene(SurvivalSelect.SCENE), "Selection again")
	current_scene.move_cursor(1)
	current_scene.confirm()
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "Cutscene")
	check(SurvivalState.slot() == 2 and SurvivalState.anpu_run() and String(SurvivalState.summary(2).hero) == "ANPU", "Anpu run on save 2")
	check(_text(1) == one, "Save 1 untouched")
	current_scene.queue_free()
	await process_frame


func _overwrite() -> void:
	_wipe()
	_make(1, "anpu", {"macca": 140})
	var one := _text(1)
	var c := await _open()
	_key(c, KEY_DOWN)
	_key(c, KEY_Z)
	await _settle(c)
	_key(c, KEY_Z)
	check(c.armed == 0 and not c.leaving() and c.warning() == "ERASE SAVE 1? Press Z again. X cancels.", "Warning on a used save")
	var w: float = c.font.get_string_size(c.warning(), HORIZONTAL_ALIGNMENT_LEFT, -1, c.WARNING_PX).x
	check(w < 816.0 and c.WARNING_Y > c.CARD.end.y + 18.0, "Warning below the sheet")
	_key(c, KEY_X)
	check(c.armed == -1 and c.screen == "list" and not c.leaving(), "X cancels only the warning")
	_key(c, KEY_Z)
	_key(c, KEY_DOWN)
	check(c.armed == -1, "Moving disarms")
	_key(c, KEY_UP)
	_key(c, KEY_Z)
	_key(c, KEY_Z)
	check(await _wait_scene(SurvivalSelect.SCENE), "Second Z goes on")
	check(_text(1) == one, "Still not erased")
	_key(current_scene, KEY_X)
	check(await _wait_scene(SurvivalSaves.SCENE) and _text(1) == one, "X keeps the old run")
	await process_frame
	c = current_scene
	_key(c, KEY_Z)
	_key(c, KEY_Z)
	check(await _wait_scene(SurvivalSelect.SCENE), "Selection")
	current_scene.confirm()
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "Cutscene")
	check(not SurvivalState.anpu_run() and int(SurvivalState.summary(1).macca) == SurvivalData.STARTING_MACCA, "Save 1 replaced")
	current_scene.queue_free()
	await process_frame


func _in_game() -> void:
	_wipe()
	_make(1, "fallen", {"macca": 11})
	_make(3, "anpu", {"macca": 22})
	var one := _text(1)
	SurvivalState.set_slot(3)
	SurvivalState.load_from_file()
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	current_scene = w
	await process_frame
	w._choose_new_run()
	check(await _wait_scene(SurvivalSelect.SCENE), "NEW RUN in game goes to the selection")
	current_scene.confirm()
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "Cutscene")
	check(SurvivalState.slot() == 3 and not SurvivalState.anpu_run() and int(SurvivalState.summary(3).macca) == SurvivalData.STARTING_MACCA, "On the current save")
	check(_text(1) == one, "Save 1 untouched")
	current_scene.queue_free()
	await process_frame
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	current_scene = w
	await process_frame
	w._start_run(SurvivalData.daily_seed())
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "DAILY")
	check(SurvivalState.slot() == 3 and int(SurvivalState.data().seed) == SurvivalData.daily_seed() and _text(1) == one, "DAILY on the current save")
	current_scene.queue_free()
	await process_frame
