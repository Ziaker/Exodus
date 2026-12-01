extends SceneTree
## Item 3 (criador 2026-11-30): a linha inteira e o ponteiro de ritmo sempre ficam NA FRENTE
## do inimigo e de qualquer camada de VFX (incluindo o warp da silhueta em SkillGrotesqueFX z=47..50).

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
	SurvivalState.patch({"seed": 1, "encounter_id": "pixie"})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 10:
		await process_frame

	check(b.rhythm != null and b.counter != null, "Battle creates rhythm and counter bars")
	check(b.rhythm.z_index > b.hud.z_index, "rhythm z_index (%d) > hud z_index (%d)" % [b.rhythm.z_index, b.hud.z_index])
	check(b.counter.z_index > b.hud.z_index, "counter z_index (%d) > hud z_index (%d)" % [b.counter.z_index, b.hud.z_index])
	check(b.rhythm.z_index > b.fx.z_index, "rhythm z_index (%d) > BattleEffects z_index (%d)" % [b.rhythm.z_index, b.fx.z_index])
	check(b.rhythm.z_index > b.grotesque_fx.z_index,
			"rhythm z_index (%d) > SkillGrotesqueFX z_index (%d)" % [b.rhythm.z_index, b.grotesque_fx.z_index])
	check(b.rhythm.z_index > b.egyptian_fx.z_index,
			"rhythm z_index (%d) > AnimalEgyptianFX z_index (%d)" % [b.rhythm.z_index, b.egyptian_fx.z_index])
	check(b.rhythm.z_index > b.letter_fx.z_index,
			"rhythm z_index (%d) > SkillLetters z_index (%d)" % [b.rhythm.z_index, b.letter_fx.z_index])
	check(b.counter.z_index > b.grotesque_fx.z_index and b.counter.z_index > b.egyptian_fx.z_index,
			"counter z_index (%d) > VFX layers (%d, %d)" % [b.counter.z_index, b.grotesque_fx.z_index, b.egyptian_fx.z_index])

	for i in b.hud.opponents.size():
		var rail: Rect2 = b.hud.attack_rail_rect(i)
		check(rail.size.x > 0.0 and rail.size.y > 0.0, "attack_rail_rect(%d) has non-zero size" % i)

	b.queue_free()
	await process_frame
	print("VERIFY_RHYTHM_FRONT: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
