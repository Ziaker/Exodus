extends SceneTree
## Item 8 (criador 2026-11-30): interações do overworld alimentam o canal visual visível
## (`notice_text` + `loot_toast`), sem que timers antigos apaguem um aviso mais novo.

const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _run() -> void:
	SurvivalState.reset()
	var w: Control = load("res://scenes/survival/SurvivalWorld.tscn").instantiate()
	root.add_child(w)
	for _i in 6:
		await process_frame

	# 1) Canal único feedback() atualiza notice_text e loot_toast.
	w.feedback("First notice")
	check(w.notice_text == "First notice" and w.loot_toast == "First notice",
			"feedback() sets both notice_text and loot_toast")

	# 2) Token de aviso: duas chamadas seguidas avançam o token e mantêm a mais recente.
	var t1: int = w._notice_token
	w.feedback("Second notice")
	check(w._notice_token > t1 and w.notice_text == "Second notice",
			"Consecutive feedback() advances notice token and keeps the newest text")

	# 3) _finish_event() emite aviso visível no banner 3D.
	w.notice_text = ""
	w.active_event = {"id": "ev_test"}
	w._finish_event("The seal breaks. +50M.")
	check(w.notice_text == "The seal breaks. +50M." and w.loot_toast == "The seal breaks. +50M.",
			"_finish_event() produces visible 3D banner feedback")

	# 4) Baú já aberto emite aviso visível.
	w.notice_text = ""
	SurvivalState.patch({"opened_chests": ["c_empty"]})
	w._interact_prop({"kind": "chest", "id": "c_empty", "name": "Chest", "cell": w.cell})
	check(w.notice_text == "Empty chest.", "Opened chest produces visible feedback")

	# 5) Waystone recém-ativado emite aviso visível e aciona VFX + zoom.
	w.notice_text = ""
	w._interact_prop({"kind": "waystone", "id": "ws_new", "name": "Waystone", "cell": w.cell})
	check(w.notice_text == "WAYSTONE ACTIVATED!" and w._fx_color == w.WORLD_FX_COLORS.waystone and w._fx_zoom > 0.0,
			"Newly activated waystone produces visible banner, waystone color and zoom pulse")

	# 6) Armadilha aciona cor de trap + shake de câmera e zera offsets ao fim de _fx_dur.
	w.trigger_world_fx("trap")
	check(w._fx_color == w.WORLD_FX_COLORS.trap and w._fx_shake > 0.0 and is_equal_approx(w._fx_age, 0.0),
			"trigger_world_fx('trap') activates red vignette and camera shake")
	for _i in 45:
		await process_frame
	check(w._fx_age >= w._fx_dur and is_equal_approx(w.camera.h_offset, 0.0) and is_equal_approx(w.camera.v_offset, 0.0),
			"Camera offsets reset cleanly after world FX duration")

	w.queue_free()
	await process_frame
	print("VERIFY_OVERWORLD_FEEDBACK: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
