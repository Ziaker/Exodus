extends SceneTree
## Criador 2026-12-03: ao definir uma ação, o log mostra a ação já definida (QUEUED) e a que está
## prestes a ser definida (NEXT).
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var failures := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func wait_plan(battle: Control) -> void:
	for _i in 120:
		if battle.hud.mode == "plan" and not battle.hud.command_options.is_empty():
			return
		await process_frame


func _run() -> void:
	var battle: Control = load("res://scripts/battle/playable_controller.gd").new()
	root.add_child(battle)
	await wait_plan(battle)
	var lines: Array = battle.hud.visible_log_lines()
	var joined := " | ".join(lines)
	check(not joined.contains("QUEUED"), "nothing queued yet: no QUEUED line (%s)" % joined)
	check(joined.contains("NEXT  FIGHT"), "plan cursor on FIGHT shows NEXT  FIGHT (%s)" % joined)
	# Define a primeira ação (ATTACK no primeiro inimigo) sem executar.
	battle.submit_plan(0)
	for _i in 120:
		if battle.hud.mode in ["target", "skill"]:
			break
		await process_frame
	if battle.hud.mode == "skill":
		battle.submit_skill(0)
		for _i in 60:
			await process_frame
	if battle.hud.mode == "target":
		battle.submit_target(0)
	await wait_plan(battle)
	lines = battle.hud.visible_log_lines()
	joined = " | ".join(lines)
	check(not battle._planned.is_empty(), "an action was queued (mode %s)" % battle.hud.mode)
	check(joined.contains("QUEUED  "), "queued action shown (%s)" % joined)
	check(joined.contains("NEXT  "), "next action shown (%s)" % joined)
	print("PLAN LOG LINES: ", joined, " failures=", failures)
	quit(1 if failures > 0 else 0)
