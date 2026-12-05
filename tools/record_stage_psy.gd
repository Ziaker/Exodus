extends SceneTree
## Grava VÍDEO do fundo psicodélico (protótipo) na luta real do Survival (D-246: visual animado = vídeo).
## Uso: Godot --path . --resolution 816x624 --fixed-fps 30 --write-movie <arquivo.avi> --script res://tools/record_stage_psy.gd -- <estrato 1|2> <modo -1..8> <segundos> [intensidade]
## modo -1 = sem efeito (referência). Saves isolados em captures/ (APPDATA apontando para lá).


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stratum := int(args[0]) if args.size() > 0 else 1
	var mode := int(args[1]) if args.size() > 1 else 0
	var seconds := float(args[2]) if args.size() > 2 else 8.0
	var amount := float(args[3]) if args.size() > 3 else 1.0
	if args.size() > 4 and String(args[4]) == "cfg":
		# caminho real do jogador: vem das CONFIGURAÇÕES salvas (sem meta)
		var d := GameSettings.defaults()
		d["stage_fx"] = String(GameSettings.STAGE_FX_IDS[mode + 1])
		d["stage_fx_amount"] = amount
		GameSettings.save_settings(d)
	elif mode >= 0:
		Engine.set_meta("exodus_stage_psy", mode)
		Engine.set_meta("exodus_stage_psy_amount", amount)
	SurvivalState.reset(stratum == 2)
	if stratum >= 2:
		SurvivalState.patch({"stratum": stratum})
	SurvivalState.patch({"encounter_id": SurvivalStrata.warden_of(stratum)})
	if change_scene_to_file(SurvivalData.BATTLE_SCENE) != OK:
		quit(1)
		return
	await scene_changed
	await create_timer(seconds).timeout
	quit(0)
