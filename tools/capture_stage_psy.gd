extends SceneTree
## Captura o fundo psicodélico (protótipo) na luta REAL do Survival, por estrato e por opção.
## Uso: Godot --resolution 816x624 --script res://tools/capture_stage_psy.gd -- <estrato 1|2> <modo -1|0|1|2> <saida_dir>
## modo -1 = sem efeito (referência). Saves isolados dentro de captures/ (ver AGENTS/NECROPOLE_SATURNINA.md).

const MAP := preload("res://scripts/survival/necropole_map.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stratum := int(args[0]) if args.size() > 0 else 1
	var mode := int(args[1]) if args.size() > 1 else 0
	var out := String(args[2]) if args.size() > 2 else "res://captures/stage_psy"
	var amount := float(args[3]) if args.size() > 3 else 1.0
	var times: Array = [2.5, 4.5]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	if mode >= 0:
		Engine.set_meta("exodus_stage_psy", mode)
		Engine.set_meta("exodus_stage_psy_amount", amount)
	SurvivalState.reset(stratum == 2)
	if stratum == 2:
		SurvivalState.patch({"stratum": 2})
	var warden := SurvivalStrata.warden_of(stratum)
	SurvivalState.patch({"encounter_id": warden})
	if change_scene_to_file(SurvivalData.BATTLE_SCENE) != OK:
		quit(1)
		return
	await scene_changed
	var last := 0.0
	for i in times.size():
		await create_timer(float(times[i]) - last).timeout
		last = float(times[i])
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var name := "s%d_m%d_%d.png" % [stratum, mode, i]
		img.save_png(ProjectSettings.globalize_path(out).path_join(name))
	print("OK ", stratum, " ", mode)
	quit(0)
