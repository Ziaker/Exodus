extends SceneTree
## Captura o fundo LIMPO (só o palco, sem HUD/inimigos) de um estrato, para as referências da aba FUNDO PSICODÉLICO.
## Uso: Godot --resolution 816x624 --script res://tools/capture_stage_ref.gd -- <estrato 1|2> <saida.png>


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stratum := int(args[0]) if args.size() > 0 else 1
	var out := String(args[1]) if args.size() > 1 else "res://captures/stage_psy/ref.png"
	SurvivalState.reset(stratum == 2)
	if stratum == 2:
		SurvivalState.patch({"stratum": 2})
	SurvivalState.patch({"encounter_id": SurvivalStrata.warden_of(stratum)})
	if change_scene_to_file(SurvivalData.BATTLE_SCENE) != OK:
		quit(1)
		return
	await scene_changed
	await create_timer(3.0).timeout
	var scene := current_scene
	var stage: Control = scene.get("stage")
	var r := stage.get_global_rect()
	print("STAGE ", r)
	# esconde tudo que não é o palco (e os ancestrais dele)
	var keep: Array[Node] = []
	var n: Node = stage
	while n != null and n != scene:
		keep.append(n)
		n = n.get_parent()
	for c in scene.get_children():
		if c is CanvasItem and not keep.has(c):
			c.visible = false
	for c in stage.get_parent().get_children():
		if c is CanvasItem and c != stage:
			c.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image().get_region(Rect2i(r))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out).get_base_dir())
	img.save_png(ProjectSettings.globalize_path(out))
	quit(0)
