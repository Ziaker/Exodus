extends SceneTree
## Headless tests for SettingsOverlay and its 3 integrations (TitleScreen, SurvivalWorld Pause, Main Mode DungeonProto Pause).

const TITLE_SCENE := "res://scenes/title/Title.tscn"
const DUNGEON_SCENE := "res://prototypes/dungeon-crawler/DungeonProto.tscn"

var checks := 0
var failures := 0
var _settings_path := ""


func _initialize() -> void:
	_settings_path = "user://exodus_settings_overlay_verify_%d.json" % OS.get_process_id()
	GameSettings.save_path_override = _settings_path
	GameSettings.reset_defaults()
	call_deferred("_run")


func _finalize() -> void:
	GameSettings.clear_file()
	GameSettings.save_path_override = ""


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + msg)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)


func _run() -> void:
	# 1. Standalone SettingsOverlay interaction (styles, counter toggles, all 4 modes, apply/restore)
	var ov := SettingsOverlay.new()
	root.add_child(ov)
	await process_frame
	check(ov.selected_style() == &"scribble", "SettingsOverlay initializes with Op. 1 Principal ('scribble')")
	for key in GameSettings.COUNTER_KEYS:
		check(ov.counter_enabled(key) == true, "Overlay toggle '%s' starts ON" % key)

	ov.select_style(&"duat")
	check(ov.selected_style() == &"duat", "Can select Op. 2 Duat")
	check(GameSettings.rhythm_style() == &"duat", "Selecting a style saves it immediately (no APPLY needed)")
	ov.toggle_counter_option("counter_slow_mo")
	check(not ov.counter_enabled("counter_slow_mo"), "Can toggle slow_mo OFF in draft")
	check(GameSettings.counter_option("counter_slow_mo") == false, "Toggling a counter option saves it immediately")

	for mode in ["attack", "lunge", "defense", "counter"]:
		ov.set_test_mode(mode)
		ov._pass_elapsed = 0.50 if mode != "lunge" else 0.35
		ov.press_test_hit()
		if mode == "lunge":
			ov._pass_elapsed = 0.65
			ov.press_test_hit()
		await process_frame
	ov.adjust_ptr_px(4)
	check(ov.test_ptr_px == BattleMath.DEFAULT_POINTER_PX + 4, "PTR stepper increments live")
	ov.apply_and_close()
	await process_frame
	check(GameSettings.rhythm_style() == &"duat", "Applying saves selected style to GameSettings")
	check(GameSettings.counter_option("counter_slow_mo") == false, "Applying saves toggled counter option")

	# Re-open and restore defaults back to Op. 1
	var ov2 := SettingsOverlay.new()
	root.add_child(ov2)
	await process_frame
	ov2.restore_defaults()
	check(ov2.selected_style() == &"scribble" and GameSettings.rhythm_style() == &"scribble",
		"Restaurar Padrão resets back to Op. 1 Principal ('scribble')")
	ov2.cancel_and_close()
	await process_frame

	# 2. TitleScreen -> Options opens SettingsOverlay
	var title: Control = load(TITLE_SCENE).instantiate()
	root.add_child(title)
	await process_frame
	title.index = title.COMMANDS.find("Options")
	title.confirm()
	await process_frame
	check(title.settings_overlay != null and is_instance_valid(title.settings_overlay),
		"TitleScreen Options opens SettingsOverlay")
	_key(KEY_ESCAPE)
	await process_frame
	check(title.settings_overlay == null, "Escape closes SettingsOverlay from TitleScreen")
	title.queue_free()
	await process_frame

	# 3. Main Mode (DungeonProto) ESC Pause -> SETTINGS opens SettingsOverlay
	var proto: Control = load(DUNGEON_SCENE).instantiate()
	proto.enemies_enabled = false
	root.add_child(proto)
	for _i in 6:
		await process_frame
	_key(KEY_ESCAPE)
	await process_frame
	check(proto.main_pause_open == true, "ESC opens Main Mode Pause menu in DungeonProto")
	proto.main_pause_index = 1 # SETTINGS
	check(proto.confirm_main_pause() == "SETTINGS", "Main Mode Pause confirms SETTINGS")
	await process_frame
	check(proto.settings_overlay != null and is_instance_valid(proto.settings_overlay),
		"Main Mode Pause opens SettingsOverlay")
	_key(KEY_ESCAPE)
	await process_frame
	check(proto.settings_overlay == null and proto.main_pause_open == true,
		"Closing SettingsOverlay returns to Main Mode Pause cleanly")
	_key(KEY_ESCAPE)
	await process_frame
	check(not proto.main_pause_open, "Second ESC resumes Main Mode")
	proto.queue_free()
	await process_frame

	# 4. Survival Mode Pause -> SETTINGS opens SettingsOverlay (without breaking Main Mode pause override)
	SurvivalState.reset()
	SurvivalState.patch({"seed": 31, "continues": 3})
	var sw: Control = load("res://scripts/survival/survival_world.gd").new()
	root.add_child(sw)
	for _i in 6:
		await process_frame
	sw.toggle_pause()
	await process_frame
	check(sw.pause_open and not sw.main_pause_open, "Survival uses Survival pause, not base pause")
	var opts: Array = sw._pause_options()
	var s_idx := opts.find_custom(func(d: Dictionary) -> bool: return String(d.id) == "settings")
	check(s_idx >= 0, "Survival Pause menu includes SETTINGS option")
	sw.pause_index = s_idx
	check(sw.confirm_pause() == "settings", "Confirming Survival SETTINGS returns 'settings'")
	await process_frame
	check(sw.settings_overlay != null and is_instance_valid(sw.settings_overlay),
		"Survival Pause opens SettingsOverlay")
	sw.settings_overlay.cancel_and_close()
	await process_frame
	check(sw.settings_overlay == null and sw.pause_open, "Closing SettingsOverlay returns to Survival Pause")
	sw.queue_free()
	await process_frame
	SurvivalState.clear()

	print("VERIFY_SETTINGS_OVERLAY: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
