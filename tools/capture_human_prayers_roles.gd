extends SceneTree
## Itens 2 e 3 da auditoria visual: (2) cada reza de aliado humano pelo caminho real prayer.execute,
## fotografando cartoes + inimigo; (3) papel do heroi no cartao (hero_role_cue) nos cartoes alargados.
## Slot 3 do Survival, nunca o slot 1.
const OUT := "res://captures/fx_cards/human_prayers"
var b: Control
var done := false


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_human_prayers_roles.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(tag + ".png")))


func _cast(unit: BattleUnit, detail: Dictionary) -> void:
	done = false
	await b.prayer.execute(unit, detail, false)
	done = true


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var hid := "human_s1_cantor"
	var h := SurvivalAllies.new_member("h1", hid, SurvivalAllies.stats_like_battle(hid, 120), 3)
	h["spells"] = PrayerBook.human_pool_ids()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	SurvivalState.patch({"seed": 7, "stratum": 1, "encounter_id": "pixie", "party": [h, q],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 10, "mak": 15, "defense": 5, "mef": 5, "agi": 40}})
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(30)
	var heroes: Array = b.hud.players
	var foes: Array = b.hud.opponents
	var human: BattleUnit = heroes[1]
	print("HUMAN ", human.display_name, " prays=", human.prays, " card=", b.hud.status_rect(1))
	# ---- item 3: papeis do heroi no cartao
	var combos := [
		["ATTACK", "DEFEND", "COUNTER"],
		["TARGET", "REACT", "ATTACK"],
		["DEFEND", "TARGET", "REACT"],
	]
	for ci in combos.size():
		b._clear_roles()
		for k in 3:
			b._set_role(heroes[k], combos[ci][k])
		await _frames(30)
		await _shot("role_%d" % ci)
		for k in 3:
			print("ROLE ", combos[ci][k], " card", k, " ", b.hud.hero_role_cue(k))
	b._clear_roles()
	await _frames(10)
	# ---- item 2: rezas
	var ids: Array = ["pray"]
	for s in PrayerBook.human_pool_ids():
		ids.append(s)
	for sid in ids:
		var id := StringName(sid)
		for u: BattleUnit in heroes + foes:
			u.statuses.clear()
		(heroes[0] as BattleUnit).current_hp = maxi(1, (heroes[0] as BattleUnit).stats.max_hp / 3)
		human.current_hp = maxi(1, human.stats.max_hp / 2)
		human.current_pp = PrayerBook.MAX_PP
		human.acts_available = 4
		var target: BattleUnit = human
		var ent := PrayerBook.entry(id)
		match String(ent.get("target", "self")):
			"enemy", "enemies":
				target = foes[0]
			"ally":
				target = heroes[0]
		var detail := {"pray": id, "target": target, "extra": 0, "paid": 0, "owed": 0}
		_cast(human, detail)
		var at := 0
		for k in [6, 16, 30, 50, 75, 105]:
			await _frames(k - at)
			at = k
			await _shot("%s_t%03d" % [sid, k])
		for _w in 600:
			if done:
				break
			await process_frame
		print("PRAYER ", sid, " done=", done)
		await _frames(60)
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
