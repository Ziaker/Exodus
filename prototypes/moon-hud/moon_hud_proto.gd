extends SceneTree
## PROTÓTIPO da HUD da lua. Abrir por `abrir.cmd` (usa um save separado, nunca o do jogador).
## Teclas: 1 / 2 / 3 = variação | R / T = fase anterior / seguinte | P = ciclo automático.
## Com `-- --capture`, grava as imagens em captures/moon_hud_proto/ e fecha.

const WORLD := preload("res://prototypes/moon-hud/moon_proto_world.gd")
const OUT := "res://captures/moon_hud_proto"

var w: Control
var _auto := false
var _held := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("EXODUS_PROTO_SANDBOX") != "1":
		printerr("Abra por prototypes/moon-hud/abrir.cmd: sem ele o protótipo sobrescreveria o seu save.")
		quit(1)
		return
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "macca": 40})
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.set_script(WORLD)
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 10:
		await process_frame
	if OS.get_cmdline_user_args().has("--capture"):
		await _capture()
		quit(0)
		return
	_hint()
	process_frame.connect(_tick)


func _hint() -> void:
	DisplayServer.window_set_title("LUA %s   |   1/2/3 variação   R/T fase   P automático" % w.VARIANT_NAMES[w.variant])


func _pressed(key: Key) -> bool:
	var down := Input.is_physical_key_pressed(key)
	var fresh: bool = down and not _held.get(key, false)
	_held[key] = down
	return fresh


func _tick() -> void:
	if not is_instance_valid(w):
		return
	var dirty := false
	for i in 3:
		if _pressed(KEY_1 + i):
			w.variant = i
			dirty = true
			_hint()
	var step: int = SurvivalFortune.MOON_STEPS
	if _pressed(KEY_R):
		w._moon_steps = posmod((w._moon_steps / step - 1) * step, step * 8)
		dirty = true
	if _pressed(KEY_T):
		w._moon_steps = posmod((w._moon_steps / step + 1) * step, step * 8)
		dirty = true
	if _pressed(KEY_P):
		_auto = not _auto
	if _auto:
		w._moon_steps = posmod(w._moon_steps + 1, step * 8)
		dirty = true
	if dirty:
		w._redraw()


func _frame() -> Image:
	w._redraw()
	for _i in 8:
		await process_frame
	return root.get_texture().get_image()


func _capture() -> void:
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var step: int = SurvivalFortune.MOON_STEPS
	var crop := [Rect2i(6, 6, 200, 110), Rect2i(6, 6, 170, 180), Rect2i(6, 6, 210, 340)]
	for v in 3:
		w.variant = v
		var cw: int = crop[v].size.x
		var ch: int = crop[v].size.y
		var sheet := Image.create(cw * 4 + 12, ch * 2 + 4, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.45, 0.45, 0.45))
		for i in 8:
			w._moon_steps = i * step + 30
			var img: Image = await _frame()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, crop[v], Vector2i((i % 4) * (cw + 4), (i / 4) * (ch + 4)))
			if i == 3 or i == 7:
				print(img.save_png(dir.path_join("%s_tela_%s.png" % ["ABC"[v], "half" if i == 3 else "full"])))
		sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
		print("SHEET ", "ABC"[v], " ", sheet.save_png(dir.path_join("%s_8_fases.png" % "ABC"[v])))
		# Com o aviso do topo na tela, para conferir sobreposição.
		w._moon_steps = 7 * step + 30
		w.show_notice("YOCH IS SOMEWHERE IN THIS STRATUM")
		print((await _frame()).save_png(dir.path_join("%s_tela_aviso.png" % "ABC"[v])))
		w.show_notice("")
	print("CAPTURES DONE")
