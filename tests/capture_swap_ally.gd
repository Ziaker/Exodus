extends SceneTree
## Captura das telas de troca de aliado (inspeção visual).
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const OUT := "res://captures/swap_ally/"


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _shot(name: String) -> void:
	for _i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))


func _fill() -> void:
	SurvivalState.reset(true)
	var names := ["QUETZALCOATL", "PIXIE", "ONI", "MOTHMAN THE UNREASONABLY LONG", "JACK FROST", "KELPIE", "NUE", "LILIM", "SLIME", "ANGEL"]
	for i in 10:
		var m := SurvivalAllies.new_member(SurvivalState.new_uid(), "pixie", SurvivalAllies.stats_like_battle("pixie", SurvivalState.fallen_sp()), 1)
		m["name"] = names[i]
		if i == 2:
			m["down"] = true
		SurvivalState.add_member(m)


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	_fill()
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await process_frame
	var npc := {"id": "s1_swap", "role": "yoch", "name": "YOCH", "kind": "talk", "picture": SurvivalAllies.YOCH_PICTURE, "cell": Vector2i(1, 1), "pages": [""]}
	w.npcs.append(npc)
	w.active_event = npc
	w.event_open = true
	w.event_index = 0
	w.event_feedback = w.recruit_text(npc)
	w._redraw()
	await _shot("1_event_bar")
	w.confirm_event()
	w.reserve_index = 3
	await _shot("2_picker")
	w.confirm_reserve()
	await _shot("3_picker_confirm")
	w.queue_free()
	await process_frame
	_fill()
	var number := 0
	while not SurvivalAllies.offer_rolls(1, number + 1):
		number += 1
	SurvivalState.patch({"seed": 1, "encounter_id": "cerberus", "battles": number,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 600:
		if b.hud.mode == "plan":
			break
		await process_frame
	for f in b.hud.opponents:
		f.current_hp = 0
	b.state.round_number = 1
	b._show_result()
	for _i in 600:
		if b.offer_open:
			break
		await process_frame
	await _shot("4_offer")
	b.overlay_key(KEY_Z)
	b.overlay_key(KEY_DOWN)
	b.overlay_key(KEY_DOWN)
	await _shot("5_offer_pick")
	b.overlay_key(KEY_Z)
	await _shot("6_offer_pick_confirm")
	SANDBOX.end()
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
