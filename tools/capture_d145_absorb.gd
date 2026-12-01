extends SceneTree
## D-182: captura do feedback em tempo real da absorção — barra de SP projetada
## durante o mash e letras vermelhas + RESIST na falha.
## Rodar: Godot --resolution 816x624 --path . -s tools/capture_d145_absorb.gd

class CapBattle extends "res://scripts/battle/playable_controller.gd":
	func _enemy_skill_pick(_n: int) -> int: return 0
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _defender_reaction(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _absorb_roll() -> float: return 100.0


const OUT := "res://captures/d145_absorb"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ProgressStore.save_path_override = "user://capture_d145_absorb_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _save(name: String) -> void:
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT.path_join(name + ".png")))
	print("CAPTURED: ", name)


func _wait(b: Control, modes: Array) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while b.hud.mode not in modes and Time.get_ticks_msec() < deadline:
		await process_frame


func _run() -> void:
	var b := CapBattle.new()
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.offer_reserve = true
	root.add_child(b)
	await _wait(b, ["plan"])
	await _frames(20)
	b._fallen.acts_available = 4
	b.hud.opponents[0].current_sp = 60  # projeção visível; roll 100 ainda falha
	b._refresh_all()
	b.submit_plan(b.hud.plan_options.find("ABSORB"))
	await _frames(10)
	b.submit_target(0)
	await _frames(10)
	await _save("01_mash_open")
	for i in 6:
		b.handle_confirm()
		await _frames(6)
	await _save("02_mash_projected_sp")
	# A janela do mash dura ABSORB_SECONDS (2 s); o RESIST só existe depois do resultado.
	# Espera o fail_at nascer e captura com o VFX ainda jovem (FAIL_TIME = 0.7 s).
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if b.absorb_fx.fail_at > 0.0 and b.absorb_fx.time - b.absorb_fx.fail_at < 0.2:
			break
		await process_frame
	print("FAIL VFX AGE: ", b.absorb_fx.time - b.absorb_fx.fail_at)
	await _save("03_fail_resist")
	b.queue_free()
	await _frames(4)
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	quit(0)
