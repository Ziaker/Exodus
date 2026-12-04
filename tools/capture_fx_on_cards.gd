extends SceneTree
## Efeitos visuais sobre os 3 cartoes alargados (e sobre os inimigos): toca cada play_* e fotografa a faixa
## do log + cartoes em dois instantes. Saida: captures/fx_cards/<fx>/<metodo>_<t>.png
## Godot --resolution 816x624 --fixed-fps 60 --path . -s res://tools/capture_fx_on_cards.gd -- <grotesque|egyptian>
const OUT := "res://captures/fx_cards"
var battle: Control
var report: Array[String] = []


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_fx_cards.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _setup() -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	var s := SurvivalAllies.new_member("c2", "shuten_douji", SurvivalAllies.stats_like_battle("shuten_douji", 120), 3)
	SurvivalState.patch({"seed": 7, "stratum": 1, "encounter_id": "pixie", "party": [q, s],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 10, "mak": 15, "defense": 5, "mef": 5, "agi": 40}})
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	for _i in 1500:
		if battle.hud != null and battle.hud.mode == "plan":
			break
		await process_frame
	await _frames(30)


func _arg_for(name: String, heroes: Array, foes: Array) -> Variant:
	match name:
		"caster", "_caster":
			return foes[0]
		"target", "unit", "victim", "user":
			return heroes[2]
		"targets", "victims", "hit_targets", "team":
			return heroes
	return null


func _clear() -> void:
	for u: BattleUnit in battle.hud.players + battle.hud.opponents:
		if u != null:
			u.statuses.clear()
			u.venom_stacks = 0
			u.venom_clouds.clear()


func _shot(folder: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var crop := img.get_region(Rect2i(0, 300, 816, 324))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.path_join(folder)))
	crop.save_png(ProjectSettings.globalize_path(OUT.path_join(folder).path_join(name + ".png")))


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	var user_args := OS.get_cmdline_user_args()
	var which: String = String(user_args[0]) if not user_args.is_empty() else "grotesque"
	var only: PackedStringArray = PackedStringArray(String(user_args[1]).split(",")) if user_args.size() > 1 else PackedStringArray()
	await _setup()
	var fx: Node = battle.grotesque_fx if which == "grotesque" else battle.egyptian_fx
	var heroes: Array = battle.hud.players
	var foes: Array = battle.hud.opponents
	print("HEROES ", heroes.size(), " card2=", battle.hud.status_rect(2))
	for m in fx.get_method_list():
		var mname := String(m.name)
		if not mname.begins_with("play_") or (not only.is_empty() and not only.has(mname)):
			continue
		var args: Array = []
		var ok := true
		var defaults: int = (m.default_args as Array).size()
		var required: int = (m.args as Array).size() - defaults
		for i in (m.args as Array).size():
			var a: Dictionary = m.args[i]
			var v: Variant = _arg_for(String(a.name), heroes, foes)
			if v == null:
				if i < required:
					ok = false
				break
			args.append(v)
		if not ok:
			report.append("SKIP %s (%s)" % [mname, ", ".join((m.args as Array).map(func(a): return String(a.name)))])
			continue
		_clear()
		var dur: Variant = fx.callv(mname, args)
		if only.is_empty():
			await _frames(22)
			await _shot(which, mname + "_a")
			await _frames(26)
			await _shot(which, mname + "_b")
		else:
			var at := 0
			for k in [10, 25, 45, 70, 100]:
				await _frames(k - at)
				at = k
				await _shot(which, "%s_t%03d" % [mname, k])
		report.append("OK %s dur=%s" % [mname, str(dur)])
		await _frames(int(minf(float(dur if dur != null else 1.0), 2.0) * 60.0))
	for line in report:
		print("REPORT ", line)
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
