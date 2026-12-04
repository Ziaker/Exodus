extends SceneTree
## Captura do ABSORB atual (escolha de alvo e aperto) em varios cenarios, antes do overhaul visual.
## Slot 3 do Survival, nunca o slot 1. Saida: captures/absorb_fb/now_*.png
const OUT := "res://captures/absorb_fb/styles"
var b: Control
var tag := ""


func _initialize() -> void:
	GameSettings.save_path_override = "user://capture_absorb_styles_settings.json"
	ProgressStore.save_path_override = "user://capture_absorb_fb.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(tag + ".png")))


func _start(extra: Dictionary) -> void:
	if b != null:
		b.queue_free()
		await process_frame
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var h := SurvivalAllies.new_member("h1", "human_s1_cantor", SurvivalAllies.stats_like_battle("human_s1_cantor", 120), 3)
	h["spells"] = PrayerBook.human_pool_ids()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	var patch := {"seed": 7, "stratum": 1, "encounter_id": "pixie", "party": [h, q],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 10, "mak": 15, "defense": 5, "mef": 5, "agi": 40}}
	patch.merge(extra, true)
	SurvivalState.patch(patch)
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(60)


func _set_sp(hero: BattleUnit, foe: BattleUnit, hs: int, fs: int) -> void:
	hero.current_sp = hs
	foe.current_sp = fs
	b.hud.track_sp()


func _run() -> void:
	for st in [&"current", &"a", &"b", &"c"]:
		GameSettings.set_absorb_style(st)
		tag = String(st)
		await _run_one()
	GameSettings.clear_file()
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)


func _run_one() -> void:
	# 1) Pixie sozinho: base 18 (real), base 0 (heroi atras) e base alta (heroi muito a frente)
	await _start({})
	var hero: BattleUnit = b.hud.players[b.hud.actor]
	var foe: BattleUnit = b.hud.opponents[0]
	var tot := hero.current_sp + foe.current_sp
	print("1 HERO sp=", hero.current_sp, " FOE ", foe.display_name, " sp=", foe.current_sp, " race=", foe.race)
	var cases := {"b18": [hero.current_sp, foe.current_sp], "b00": [64, tot - 64], "b100": [tot - 64, 64]}
	for key in cases:
		_set_sp(hero, foe, cases[key][0], cases[key][1])
		b.hud.mode = "target"
		b.hud.target = 0
		b._absorb_targeting = true
		await _frames(70)
		print("RECT ", key, " ", b.hud.enemy_sprite_rect(0))
		await _shot("%s_%s_alvo" % [tag, key])
		b._absorb_targeting = false
		b.hud.mode = "absorb"
		b._mash_actor = hero
		b._mash_target = foe
		b._mash_active = true
		for p in [0, 5, 10]:
			b._mash_count = p
			await _frames(12)
			await _shot("%s_%s_aperto%02d" % [tag, key, p])
		b._mash_active = false
	# 2) Pixie + ghoul: dois inimigos absorviveis, cursor em cada um
	await _start({"encounter_ghoul": "haunt_ghoul"})
	hero = b.hud.players[b.hud.actor]
	print("2 foes=", b.hud.opponents.size())
	for f in b.hud.opponents:
		print("  foe ", f.display_name, " sp=", f.current_sp, " race=", f.race)
	b.hud.mode = "target"
	b._absorb_targeting = true
	for i in b.hud.opponents.size():
		b.hud.target = i
		await _frames(20)
		print("RECT duo ", i, " ", b.hud.enemy_sprite_rect(i))
		await _shot("%s_duo_alvo%d" % [tag, i])
	# 3) Humanos: nao absorviveis
	await _start({"encounter_id": "humans_s1"})
	print("3 foes=", b.hud.opponents.size())
	for f in b.hud.opponents:
		print("  foe ", f.display_name, " sp=", f.current_sp, " race=", f.race)
	b.hud.mode = "target"
	b.hud.target = 0
	b._absorb_targeting = true
	await _frames(20)
	for i in 3:
		print("RECT hum ", i, " ", b.hud.enemy_sprite_rect(i))
	await _shot("%s_humanos_alvo0" % tag)

