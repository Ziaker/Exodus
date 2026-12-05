extends SceneTree
## Capturas reais (janela) dos menus dos 20 consumíveis D-241. Uso:
##   Godot --path . --script res://tools/capture_d241_items.gd
## Não toca no save real: usa um arquivo de captura por processo.

const CAPTURE_DIR := "res://captures/d241_items/"

var shots := 0


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(label: String) -> void:
	await _frames(5)
	shots += 1
	var img: Image = root.get_texture().get_image()
	var path := CAPTURE_DIR + "%02d_%s.png" % [shots, label]
	img.save_png(ProjectSettings.globalize_path(path))
	print("CAPTURED: ", path, " ", img.get_size())


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	SurvivalState.SAVE_PATH = "user://capture_d241_%d.json" % OS.get_process_id()
	await _battle_shots()
	await _world_shots()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalState.SAVE_PATH))
	SurvivalState.clear()
	quit(0)


func _battle_shots() -> void:
	SurvivalState.reset()
	var ally := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	var patch := {"seed": 7, "encounter_id": "beelzebub", "encounter_instance": "beelzebub",
		"party": [ally], "gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 20, "mef": 20, "agi": 30}}
	for id in ["desert_dates", "barley_cake", "djed_amulet", "myrrh_oil", "black_kohl", "bitumen_jar",
			"natron_salt", "broken_sistrum", "pitch_vessel", "scorpion_seal", "flint_shard", "broken_ankh"]:
		patch[id] = 1
	SurvivalState.patch(patch)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	await _frames(30)
	for u in b.state.units:
		if u != b._fallen:
			u.acts_available = 0
			u.stored_acts = 0
	b._refresh_all()
	var call := func() -> void:
		await b._execute_command(b._fallen, "ITEM")
	call.call()
	for _i in 300:
		if b.hud != null and b.hud.mode == "item":
			break
		await process_frame
	await _shot("battle_item_menu_12_items")
	print("ITEM LABELS: ", b.hud.command_options)
	b.cancel_item()
	await _frames(5)
	# Oferta de absorção com o aviso do Heart Scarab.
	SurvivalState.patch({"heart_scarab": 2})
	var old: Array[Dictionary] = [{"kind": "stat", "stat": &"atk", "amount": 1, "rarity": "COMMON", "label": "+1 ATK"}]
	var reroll := func() -> Array:
		return [{"kind": "stat", "stat": &"agi", "amount": 2, "rarity": "RARE", "label": "+2 AGI"}]
	var call2 := func() -> void:
		await b._wait_absorb_choice(old, "ABSORPTION REWARD", [], reroll)
	call2.call()
	for _i in 300:
		if b.hud != null and b.hud.mode == "absorb_choice":
			break
		await process_frame
	await _shot("absorb_heart_scarab_hint")
	b.reroll_absorb_choice()
	await _shot("absorb_heart_scarab_rerolled")
	b.submit_absorb_choice(0)
	await _frames(5)
	b.queue_free()
	await _frames(5)


func _world_shots() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "macca": 500,
		"waystone_scarab": 1, "blood_scarab": 1, "lunar_shard": 1, "pomegranate_offering": 1,
		"tyet_knot": 1, "debtors_seal": 1, "merchants_weight": 2})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	await _frames(20)
	w.toggle_menu()
	await _frames(5)
	await _shot("map_bag_new_items")
	w.toggle_menu()
	await _frames(5)
	w.open_shop()
	min_shop_index = 0
	for i in w.shop_rows().size():
		if String(w.shop_rows()[i].get("kind", "")) == "free_reroll":
			min_shop_index = i
	w.shop_index = min_shop_index
	w._redraw()
	await _shot("shop_merchants_weight")
	w.queue_free()
	await _frames(5)


var min_shop_index := 0
