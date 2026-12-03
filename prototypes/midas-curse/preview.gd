extends SceneTree
## Isolated visual rehearsal of the character effect from §16 of the master brief.
## Launch with open_preview.cmd so the scenes use their own Godot user directory.

const CAMPAIGN := preload("res://scenes/battle/BattlePlayable.tscn")
const SURVIVAL := preload("res://scenes/survival/SurvivalBattle.tscn")
const MINERAL := preload("res://prototypes/midas-curse/mineral.gdshader")
const GROTESQUE := preload("res://scripts/battle/skill_grotesque_fx.gd")
const OUTPUT := "res://captures/gilded_midas_characters/"
const WINDOW_SIZE := Vector2i(816, 681)
const LABELS := ["Campanha · 1 cartão", "Campanha · 2 cartões", "Survival · 3 cartões"]
const SURFACES := ["Figuras e cartões", "Somente figuras", "Somente cartões"]

var battle: Control
var masks: Array[TextureRect] = []
var marks: Node2D
var layout: OptionButton
var surfaces: OptionButton
var slider: HSlider
var play: Button
var growth := 0.0
var elapsed := 0.0
var failures := 0
var loading := false
var capture := false
var record := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var profile := ProjectSettings.globalize_path(OUTPUT + "profile/").replace("\\", "/").to_lower()
	if not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(profile):
		push_error("Abra pelo open_preview.cmd. A prévia requer um diretório de save separado.")
		quit(2)
		return
	capture = "--capture" in OS.get_cmdline_user_args()
	record = "--record" in OS.get_cmdline_user_args()
	root.title = "EXODUS · Boca Dourada · Estudo de Midas"
	_toolbar()
	layout.select(2)
	await _load_battle(2)
	process_frame.connect(_animate)
	if capture:
		await _capture_frames()
		quit(1 if failures else 0)
	else:
		play.button_pressed = true


func _toolbar() -> void:
	var overlay := CanvasLayer.new()
	overlay.transform = Transform2D.IDENTITY.scaled(Vector2.ONE / 1.5)
	root.add_child(overlay)
	var background := ColorRect.new()
	background.position.y = 624.0
	background.size = Vector2(816, 57)
	background.color = Color("1c1511")
	overlay.add_child(background)
	var row := HBoxContainer.new()
	row.position = Vector2(12, 636)
	row.add_theme_constant_override("separation", 9)
	overlay.add_child(row)
	surfaces = OptionButton.new()
	for label in SURFACES:
		surfaces.add_item(label)
	row.add_child(surfaces)
	layout = OptionButton.new()
	for label in LABELS:
		layout.add_item(label)
	row.add_child(layout)
	layout.item_selected.connect(_load_battle)
	var label := Label.new()
	label.text = "Avanço visual"
	row.add_child(label)
	slider = HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.001
	slider.custom_minimum_size.x = 150.0
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void:
		growth = value
		play.button_pressed = false)
	row.add_child(slider)
	play = Button.new()
	play.toggle_mode = true
	play.text = "Animar"
	play.toggled.connect(func(active: bool) -> void:
		if active:
			growth = 0.0
		play.text = "Pausar" if active else "Animar")
	row.add_child(play)


func _load_battle(index: int) -> void:
	if loading:
		return
	loading = true
	layout.disabled = true
	if is_instance_valid(battle):
		battle.queue_free()
		await process_frame
	masks.clear()
	if index == 2:
		SurvivalState.reset(true)
		var pixie := SurvivalAllies.new_member(
			"midas_preview_pixie", "high_pixie", SurvivalAllies.stats_like_battle("high_pixie", 73), 3)
		var encounter := SurvivalStrata.ids_for(3)[0]
		var seed := 7
		for candidate in range(seed, seed + 64):
			if SurvivalData.FLOATER_EYE_ID not in SurvivalData.encounter_for(encounter, [], candidate):
				seed = candidate
				break
		SurvivalState.patch({"stratum": 3, "seed": seed, "encounter_id": encounter,
			"party": [pixie, SurvivalAllies.yoch_member("midas_preview_yoch")]})
		battle = SURVIVAL.instantiate()
		battle.suppress_scene_change = true
	else:
		battle = CAMPAIGN.instantiate()
	root.add_child(battle)
	# The battle sets the normal 816 × 624 game layout on entry. Add space for
	# the review controls below it, preserving the HUD's existing pixel scale.
	root.content_scale_size = Vector2i(544, 454)
	root.size = WINDOW_SIZE
	for _i in 10:
		await process_frame
	battle.hud.mode = "busy"
	battle.set_process_input(false)
	battle.set_process_unhandled_input(false)
	battle.hud.set_process_input(false)
	battle.hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if index == 0 and battle.hud.players.size() > 1:
		battle.hud.players = battle.hud.players.slice(0, 1)

	for i in battle.hud.opponents.size():
		var patch := TextureRect.new()
		patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		patch.texture = battle.hud.silhouettes[i % battle.hud.silhouettes.size()]
		patch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		patch.stretch_mode = TextureRect.STRETCH_SCALE
		var mineral := ShaderMaterial.new()
		mineral.shader = MINERAL
		mineral.set_shader_parameter("variation", float(i + 1))
		patch.material = mineral
		battle.hud.add_child(patch)
		masks.append(patch)
	marks = Node2D.new()
	marks.draw.connect(_draw_cards)
	battle.hud.add_child(marks)
	layout.disabled = false
	loading = false


func _animate() -> void:
	if loading:
		return
	if not capture:
		var delta := root.get_process_delta_time()
		if play.button_pressed:
			elapsed += delta
			growth = minf(growth + delta / 5.0, 1.0)
			slider.set_value_no_signal(growth)
			if growth >= 1.0:
				play.button_pressed = false
	_update_effect()


func _update_effect() -> void:
	for i in masks.size():
		var patch := masks[i]
		var unit: BattleUnit = battle.hud.opponents[i]
		patch.visible = surfaces.selected != 2 and growth > 0.0 and unit.race != &"floater_eye"
		var target: Rect2 = battle.hud.enemy_sprite_rect(i)
		patch.position = target.position
		patch.size = target.size
		var mineral: ShaderMaterial = patch.material
		mineral.set_shader_parameter("aspect", target.size.x / target.size.y)
		mineral.set_shader_parameter("growth", growth)
		mineral.set_shader_parameter("elapsed", elapsed)
	marks.visible = surfaces.selected != 1 and growth > 0.0
	marks.queue_redraw()


func _draw_cards() -> void:
	for i in battle.hud.players.size():
		var card: Rect2 = battle.hud.status_rect(i)
		_card_seam(Vector2(card.end.x + 1.0, card.end.y - 1.5), i)


func _card_seam(anchor: Vector2, index: int) -> void:
	var scale := GROTESQUE.ALLY_CARD_SCALE
	var spine := PackedVector2Array([Vector2.ZERO, Vector2(-6, -2), Vector2(-10, 0),
		Vector2(-16, -4), Vector2(-21, -1), Vector2(-28, -3), Vector2(-39, 0)])
	var rim := Color("db9d51")
	for i in spine.size() - 1:
		var length := clampf(growth * float(spine.size()) - float(i), 0.0, 1.0)
		if is_zero_approx(length):
			break
		var a := anchor + spine[i] * scale
		var b := anchor + spine[i].lerp(spine[i + 1], length) * scale
		marks.draw_line(a, b, Color("573219"), 3.0 * scale, true)
		marks.draw_line(a, b, rim, 1.0 * scale, true)
		if growth > 0.30 + 0.10 * i:
			var height := (2.0 + fmod(float(i * 7 + index * 3), 5.0)) * growth * scale
			marks.draw_colored_polygon(PackedVector2Array([a + Vector2(1, 1),
				a + Vector2(-height * 0.45, -height), b + Vector2(-1, 1)]), Color("a76c35"))
			marks.draw_line(a + Vector2(-height * 0.45, -height), b, Color("eaba76"), scale, true)
	# The deposit extends past the right frame edge and along the lower rim.
	var rising := anchor + Vector2(1.4, -5.5 * growth) * scale
	marks.draw_line(anchor, rising, rim, 1.8 * scale, true)


func _capture_frames() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	_check_layout(3)
	await _take("01_sem_midas", 0, 0.0)
	await _take("02_veios_nas_figuras", 1, 0.24)
	await _take("03_incrustacao_survival", 0, 0.57)
	await _take("04_crosta_survival", 0, 0.94)
	await _take("05_tres_cartoes", 2, 0.86)
	if record:
		await _capture_motion()
	layout.select(1)
	await _load_battle(1)
	_check_layout(2)
	await _take("06_dois_cartoes", 2, 0.86)
	layout.select(0)
	await _load_battle(0)
	_check_layout(1)
	await _take("07_um_cartao", 2, 0.86)
	print("MIDAS VISUAL | failures=", failures, " | user_dir=", OS.get_user_data_dir())


func _check_layout(count: int) -> void:
	var hud: Control = battle.hud
	var outside_log := true
	for i in hud.players.size():
		var card: Rect2 = hud.status_rect(i)
		outside_log = outside_log and card.end.y - 9.0 > hud.BATTLE_LOG_RECT.end.y
	var legal: bool = hud.players.size() == count and outside_log and not masks.is_empty()
	if not legal:
		failures += 1
	print("MIDAS LAYOUT | cards=", hud.players.size(), " | foes=", masks.size(),
		" | outside_log=", outside_log, " | valid=", legal)


func _take(name: String, surface: int, amount: float) -> void:
	growth = amount
	slider.set_value_no_signal(amount)
	surfaces.select(surface)
	_update_effect()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png(ProjectSettings.globalize_path(OUTPUT + name + ".png"))
	if result != OK or image.get_size() != WINDOW_SIZE:
		failures += 1
	print("MIDAS CAPTURE | ", name, " | ", image.get_size(), " | save=", result)


func _capture_motion() -> void:
	var folder := ProjectSettings.globalize_path(OUTPUT + "motion/")
	DirAccess.make_dir_recursive_absolute(folder)
	surfaces.select(0)
	for frame in 120:
		elapsed = frame / 24.0
		growth = smoothstep(0.25, 4.4, elapsed)
		slider.set_value_no_signal(growth)
		_update_effect()
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(folder.path_join("%04d.png" % frame)) != OK:
			failures += 1
			break
	print("MIDAS MOTION | 120 frames expected at 24 fps")
