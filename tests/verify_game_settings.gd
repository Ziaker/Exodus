extends SceneTree
## Headless tests for GameSettings persistence, defaults, counter toggles, and corrupt fallback (D-222).

var checks := 0
var failures := 0
var _sandbox_path := ""


func _initialize() -> void:
	_sandbox_path = "user://exodus_settings_verify_%d.json" % OS.get_process_id()
	GameSettings.save_path_override = _sandbox_path
	GameSettings.clear_file()
	call_deferred("_run")


func _finalize() -> void:
	GameSettings.clear_file()
	GameSettings.save_path_override = ""


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + msg)


func _run() -> void:
	# 1. Defaults when no file exists
	check(GameSettings.rhythm_style() == &"scribble", "Default rhythm_style must be &'scribble' (Op. 1)")
	for key in GameSettings.COUNTER_KEYS:
		check(GameSettings.counter_option(key) == true, "Counter lever '%s' must default ON" % key)

	# 2. Switching styles and persisting
	check(GameSettings.set_rhythm_style(&"duat"), "set_rhythm_style('duat') succeeds")
	GameSettings.clear_cache()
	check(GameSettings.rhythm_style() == &"duat", "Reloaded rhythm_style persists as 'duat'")
	check(GameSettings.set_rhythm_style(&"topographic"), "set_rhythm_style('topographic') succeeds")
	check(not GameSettings.set_rhythm_style(&"invalid_style"), "Unknown rhythm style rejected")
	check(GameSettings.rhythm_style() == &"topographic", "Valid style preserved after invalid attempt")

	# 3. Counter levers toggle and persist
	check(GameSettings.set_counter_option("counter_slow_mo", false), "Toggle counter_slow_mo OFF")
	check(GameSettings.set_counter_option("counter_ai_waits", false), "Toggle counter_ai_waits OFF")
	GameSettings.clear_cache()
	check(not GameSettings.counter_option("counter_slow_mo"), "counter_slow_mo stays OFF across reload")
	check(not GameSettings.counter_option("counter_ai_waits"), "counter_ai_waits stays OFF across reload")
	check(GameSettings.counter_option("counter_wide_clash"), "Other levers stay ON")

	# 4. Corrupt JSON fallback
	var f := FileAccess.open(_sandbox_path, FileAccess.WRITE)
	f.store_string("{ broken json !!!")
	f.close()
	GameSettings.clear_cache()
	check(GameSettings.rhythm_style() == &"scribble", "Corrupt file safely falls back to &'scribble'")
	check(GameSettings.counter_option("counter_slow_mo") == true, "Corrupt file falls back counter toggles to true")

	# 5. Unknown style inside valid JSON sanitizes safely
	var f2 := FileAccess.open(_sandbox_path, FileAccess.WRITE)
	f2.store_string("{\"rhythm_style\":\"alien\",\"counter_wide_clash\":false}")
	f2.close()
	GameSettings.clear_cache()
	check(GameSettings.rhythm_style() == &"scribble", "Unknown style string sanitizes to default")
	check(GameSettings.counter_option("counter_wide_clash") == false, "Valid boolean preserved beside invalid style")

	# 6. reset_defaults()
	GameSettings.set_rhythm_style(&"duat")
	GameSettings.reset_defaults()
	check(GameSettings.rhythm_style() == &"scribble", "reset_defaults() restores &'scribble'")
	for key in GameSettings.COUNTER_KEYS:
		check(GameSettings.counter_option(key) == true, "reset_defaults() restores '%s' ON" % key)

	# 7. Velocidade do jogo: padrão, degraus, persistência, sanitização e restauração
	check(GameSettings.game_speed() == GameSettings.DEFAULT_GAME_SPEED, "game_speed defaults to %s" % GameSettings.DEFAULT_GAME_SPEED)
	check(GameSettings.set_game_speed(1.5), "set_game_speed(1.5) saves")
	GameSettings.clear_cache()
	check(GameSettings.game_speed() == 1.5, "game_speed 1.5 persists across reload")
	GameSettings.set_game_speed(1.6)
	check(GameSettings.game_speed() == 1.5, "an off-step value snaps to the nearest step (1.6 -> 1.5)")
	GameSettings.set_game_speed(99.0)
	check(GameSettings.game_speed() == GameSettings.GAME_SPEEDS.back(), "a huge value clamps to the last step")
	GameSettings.set_game_speed(-3.0)
	check(GameSettings.game_speed() == GameSettings.GAME_SPEEDS[0], "a negative value clamps to the first step")
	var f3 := FileAccess.open(_sandbox_path, FileAccess.WRITE)
	f3.store_string("{\"game_speed\":\"fast\"}")
	f3.close()
	GameSettings.clear_cache()
	check(GameSettings.game_speed() == GameSettings.DEFAULT_GAME_SPEED, "a non-numeric game_speed falls back to the default")
	check(GameSettings.nearest_speed(INF) == GameSettings.DEFAULT_GAME_SPEED, "a non-finite game_speed falls back to the default")
	GameSettings.set_game_speed(0.75)
	GameSettings.reset_defaults()
	check(GameSettings.game_speed() == GameSettings.DEFAULT_GAME_SPEED, "reset_defaults() restores the game speed")
	# GameSpeed: headless nunca altera o tempo; a tela de opções anda um degrau por vez e persiste
	var gs := load("res://scripts/core/game_speed.gd")
	check(gs.base() == 1.0, "headless: game speed never changes the engine time")
	var ov := SettingsOverlay.new()
	root.add_child(ov)
	await process_frame
	ov.step_game_speed(1)
	var idx_now := GameSettings.GAME_SPEEDS.find(GameSettings.DEFAULT_GAME_SPEED)
	check(is_equal_approx(GameSettings.game_speed(), GameSettings.GAME_SPEEDS[idx_now + 1]), "overlay: + moves one step up and saves")
	ov.step_game_speed(-1)
	ov.step_game_speed(-1)
	check(is_equal_approx(GameSettings.game_speed(), GameSettings.GAME_SPEEDS[idx_now - 1]), "overlay: - moves one step down and saves")
	for _i in 20:
		ov.step_game_speed(-1)
	check(GameSettings.game_speed() == GameSettings.GAME_SPEEDS[0], "overlay: stops at the first step")
	ov.queue_free()
	check(Engine.time_scale == 1.0, "headless: Engine.time_scale untouched by the option")

	print("VERIFY_GAME_SETTINGS: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
