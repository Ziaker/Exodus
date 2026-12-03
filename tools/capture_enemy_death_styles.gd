extends SceneTree
## Protótipo (criador 2026-12-03): 3 opções de animação de morte dos inimigos (EnemyDeathFx) no combate real.
## Um clipe por opção, 60 FPS: o inimigo da esquerda cai em 0,3 s e o da direita em 1,0 s; o do meio segue vivo.
## Usage: Godot --resolution 1088x832 --path . -s res://tools/capture_enemy_death_styles.gd -- <out_dir>

const FPS := 60.0
const FRAMES := 190

var battle: Control
var folder := ""


func _initialize() -> void:
	ProgressStore.save_path_override = "user://death_styles_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _setup_battle() -> void:
	SurvivalState.reset()
	var anpu := SurvivalAllies.anubis_member("cap_a")
	anpu.stats.agi = 99
	SurvivalState.patch({"seed": 42, "stratum": 1, "encounter_id": "humans_s1",
		"party": [anpu, SurvivalAllies.yoch_member("cap_y")],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 12, "mak": 16, "defense": 5, "mef": 5, "agi": 40}})
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	for _i in 1500:
		if battle.hud != null and battle.hud.mode == "plan":
			break
		if battle.hud != null and battle.hud.mode == "react":
			battle.handle_back()
		if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
			battle.proceed()
		await process_frame
	await _frames(60)
	battle.process_mode = Node.PROCESS_MODE_DISABLED


func _record(style: int) -> void:
	EnemyDeathFx.style = style
	var hud = battle.hud
	var foes: Array = hud.opponents
	for u: BattleUnit in foes:
		u.current_hp = u.stats.max_hp
	hud._death_age.clear()
	hud._foe_seen_alive.clear()
	var name_ := "death_style_%d" % style
	var f := FileAccess.open(folder.path_join(name_ + ".rgb"), FileAccess.WRITE)
	assert(f != null)
	var dt := 1.0 / FPS
	var w := 0
	var h := 0
	for i in FRAMES:
		var t := float(i) * dt
		if i == int(0.3 * FPS):
			foes[0].current_hp = 0
		if i == int(1.0 * FPS) and foes.size() > 2:
			foes[2].current_hp = 0
		hud._process(dt)
		hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img.get_format() != Image.FORMAT_RGB8:
			img.convert(Image.FORMAT_RGB8)
		w = img.get_width()
		h = img.get_height()
		f.store_buffer(img.get_data())
	f.close()
	print("CLIP_OK: %s %dx%d %d" % [name_, w, h, FRAMES])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else "captures/death_styles"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	for s in [4]:
		await _record(s)
	print("ALL_CLIPS_DONE")
	quit(0)
