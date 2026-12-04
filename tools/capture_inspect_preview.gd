extends SceneTree
## Captura o painel INSPECT (texto em linhas + VFX ao vivo). Uso: Godot --path . -s tools/capture_inspect_preview.gd [ids,separados,por,virgula]
## Precisa de janela (GPU). Salva captures/inspect_<skill>_<n>.png em vários instantes do loop.

const DEFAULT_IDS := "shesasa,mazz_bite,howl,mend,rock_body,blade_dance,seger,lunge"


func _initialize() -> void:
	call_deferred("_run")


func _snap(name: String) -> void:
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	img.save_png(ProjectSettings.globalize_path("res://captures/inspect_%s.png" % name))


func _run() -> void:
	var ids := DEFAULT_IDS
	if not OS.get_cmdline_user_args().is_empty():
		ids = OS.get_cmdline_user_args()[0]
	var list: Array = Array(ids.split(","))
	var palette := &"B"
	var shots := 5
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		palette = StringName(args[1])
	if args.size() > 2:
		shots = int(args[2])
	SurvivalState.reset(true)
	var yoch := SurvivalAllies.yoch_member("y")
	yoch["spells"] = list.duplicate()  # no codex, o Yoch "conhece" as rezas pedidas (aparecem como vistas)
	SurvivalState.patch({"seed": 5, "skills": list, "party": [yoch]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	for _i in 6:
		await process_frame
	w.show_notice("")
	w.inspect_palette = palette
	var codex := args.size() > 3 and args[3] == "codex"
	w.toggle_menu()
	if codex:
		w.menu_tab = 2
		w.codex_mode = "spells"
	else:
		w.menu_index = 0
		w.confirm_menu()
	var entries: Array = w.spell_codex_entries() if codex else []
	for i in list.size():
		if codex:
			for k in entries.size():
				if String(entries[k].id) == String(list[i]) or String(entries[k].name).to_lower() == String(list[i]).to_lower():
					w.codex_index = k
		else:
			w.inspect_index = i
		w._redraw()
		for shot in shots:
			await create_timer(0.4).timeout
			await _snap("%s_%s_%d" % [palette, list[i], shot])
	quit()
