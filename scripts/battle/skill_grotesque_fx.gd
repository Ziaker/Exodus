class_name SkillGrotesqueFX
extends Node2D
## D-125 (criador 2026-11-27): motor reutilizável dos VFX de ataques NÃO-reza — Anatômico Grotesco de
## Rabisco (boil de 12 FPS) + Interferência Hipnótica (Moiré na GPU) + distorção febril do alvo.
## Porte 1:1 das primitivas dos HTMLs aprovados (docs/vfx_refs/d124_d125/). Guia: docs/NON_PRAYER_VFX_STYLE.md.
##
## Todas as primitivas desenham no espaço de DESIGN do HTML (816 de largura): o nó escala o espaço lógico do
## jogo (544x416) por 1,5, então um quadrado de Moiré de 5 px de design é exatamente 5 px reais na janela
## 816x624. Os efeitos específicos de cada ataque (Fases 4 e 5) usam esta base via `add_effect()`.
##
## Regras estruturais (D-125): ouro `#ffd84a` só existe em ZAHAV (`palette_for`); letras hebraicas só no híbrido
## `Ignoma Esh` (`draw_hebrew_tri_word`); camada abaixo do DamageLayer (z_index 100) e recortada entre o HUD
## superior e o Battle Log.

const DESIGN_SCALE := 1.5                 # px de design por px lógico (544 -> 816)
const STEP := 5.0                         # célula do Moiré, px de design
const STAGE_TOP := 22.0                   # px lógicos: abaixo do HUD superior
const VEIL_COLOR := Color(4.0 / 255.0, 1.0 / 255.0, 8.0 / 255.0)
const BONE := Color("e8ddd0")             # flash de inversão dos impact frames
const BONE_SOFT := Color("efe6d5")
const GOLD := Color("ffd84a")
const FIRE_HEBREW: Array[Color] = [Color("ff7a1f"), Color("ffd84a"), Color("ffffff")]
const MOIRE_SHADER := preload("res://assets/shaders/hypnotic_moire.gdshader")
const WARP_SHADER := preload("res://assets/shaders/target_fever_warp.gdshader")
const SPLIT_SHADER := preload("res://assets/shaders/target_split.gdshader")

## Paletas canônicas (docs/NON_PRAYER_VFX_STYLE.md §4). `deep` = preenchimento escuro.
const PAL_BLOOD := {"accent": Color("a81c2e"), "hi": Color("efe6d5"), "hi_soft": Color("e8ddd0"), "deep": Color("24050a")}
const PAL_ZAHAV_BLOOD := {"accent": Color("a81c2e"), "hi": Color("ffd84a"), "deep": Color("26080d")}
const PAL_ABYSS_DARK := {"accent": Color("361c52"), "hi": Color("9b8ab0"), "hi_breath": Color("a997bd"), "deep": Color("09030f")}
const PAL_FIRE_NORMAL := {"accent": Color("c94c14"), "hi": Color("f2d9b6"), "deep": Color("240903")}
const PAL_ZAHAV_FIRE := {"accent": Color("d95b16"), "hi": Color("ffd84a"), "deep": Color("290d04")}
## D-131 (Lote 2): paletas dos 7 ataques (zero ouro nas normais; `#ffd84a` só no ZAHAV).
const PAL_STONE := {"accent": Color("6d5e52"), "hi": Color("d9cfc2"), "deep": Color("16110e")}
const PAL_ENERGY := {"accent": Color("553675"), "hi": Color("c9bde0"), "deep": Color("0b0514")}
const PAL_BLUE_STAT := {"accent": Color("25568a"), "hi": Color("9fc9ec"), "deep": Color("061124")}
const PAL_ZAHAV_BLUE := {"accent": Color("2b669e"), "hi": Color("ffd84a"), "deep": Color("08162b")}
const PAL_SUN_NORMAL := {"accent": Color("c94c14"), "hi": Color("f2d9b6"), "deep": Color("240903")}
## D-139 (Lote 3): paletas de Blade Dance (normal, zero ouro) e Stone Body (ZAHAV, outline/veios dourados).
const PAL_BLADE := {"accent": Color("8c1d30"), "hi": Color("dfe4ee"), "deep": Color("17070c")}
const PAL_ZAHAV_STONE := {"accent": Color("8c7252"), "hi": Color("ffd84a"), "deep": Color("1b140d")}
## D-220 (Lote 5): paleta elétrica sem ouro (`#ffd84a` é proibido fora de ZAHAV).
const PAL_THUNDER := {"accent": Color("1f6cb8"), "hi": Color("d8f3ff"), "deep": Color("061324")}
## D-222 (Lote 6A): paletas canônicas (`#ffd84a` apenas em `PRIMAL ROAR`, ZAHAV inato de `HOWL`).
const PAL_HOWL := {"accent": Color("8c3a5e"), "hi": Color("efe4d8"), "deep": Color("1e0814")}
const PAL_PRIMAL_ROAR := {"accent": Color("c94816"), "hi": Color("ffd84a"), "deep": Color("240904")}
const PAL_UMBRAL := {"accent": Color("5e2c8a"), "hi": Color("e8dff5"), "deep": Color("0d0418")}
const PAL_VENOM := {"accent": Color("5ea824"), "hi": Color("e6f5b8"), "deep": Color("0e1f06")}
const PAL_MEND := {"accent": Color("2f8a5b"), "hi": Color("e6f2e1"), "deep": Color("091f14")}
## Preenchimentos de corpo (negro abissal) usados pelos rabiscos.
const FILL_BODY := Color("050208")
const FILL_BODY_DARK := Color("030106")
const FILL_BODY_ABYSS := Color("020005")

## Perfis de limiar do Moiré por HTML canônico (cada ataque usa a função do seu arquivo; ver README).
const MOIRE_PROFILES := {
	&"v2": {"threshold": 0.30, "hi_t": 1.28, "mid_t": 0.72, "alpha_k": 1.45, "alpha_cap": 0.92},
	&"v3": {"threshold": 0.26, "hi_t": 1.30, "mid_t": 0.72, "alpha_k": 1.50, "alpha_cap": 0.95},
	&"v4": {"threshold": 0.30, "hi_t": 1.30, "mid_t": 0.72, "alpha_k": 1.45, "alpha_cap": 0.92},
}

var battle: Node
var hud: Control
var font: SystemFont
var time := 0.0
## Campos de Moiré vivos: key -> {"rect": ColorRect, "spec": Dictionary}.
var _fields: Dictionary = {}
var _fields_layer: Node2D
var _veil: ColorRect
var _darken := 0.0
## Efeitos desenhados em _draw: {"at": float, "dur": float, "draw": Callable(fx, age)}.
var _effects: Array[Dictionary] = []
## Desenha a camada de trás (`"back"` dos efeitos) no espaço de design.
class BackLayer extends Node2D:
	var fx: Node2D
	func _process(_d: float) -> void:
		queue_redraw()
	## Preenche um polígono possivelmente auto-intersectado (leque a partir do centroide se a triangulação falhar).
	func fill_poly(pts: PackedVector2Array, col: Color) -> void:
		if pts.size() < 3: return
		if not Geometry2D.triangulate_polygon(pts).is_empty():
			draw_colored_polygon(pts, col)
			return
		var centroid := Vector2.ZERO
		for p in pts: centroid += p
		centroid /= float(pts.size())
		for i in pts.size():
			var tri := PackedVector2Array([centroid, pts[i], pts[(i + 1) % pts.size()]])
			if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > 0.01:
				draw_colored_polygon(tri, col)
	func _draw() -> void:
		if fx == null: return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / fx.DESIGN_SCALE)
		for e in fx._effects:
			var back: Callable = e.get("back", Callable())
			if back.is_valid():
				back.call(fx, fx.time - float(e.at), self)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Distorção febril: unit.id -> {"unit", "at", "dur", "amp", "invert", "sprite"}.
var _warps: Dictionary = {}
## Camada de trás (garganta do Dark Breath, que fica ATRÁS do cone de Moiré): {"back": Callable}.
var _back_layer: Node2D
## Sprites do warp dos inimigos: ficam na camada MAIS BAIXA do motor (z 47), atrás de qualquer efeito (regra do criador:
## nenhum efeito aparece atrás da figura).
var _warp_layer: Node2D
## Camadas recortadas fora do Battle Log (tira superior + tira inferior) e recorte estrito por cartão aliado (`MEND`).
class ClipLayer extends Control:
	var fx: Node2D
	var key: StringName = &"clipped_draw"
	func _draw() -> void:
		if fx == null:
			return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / fx.DESIGN_SCALE)
		for e in fx._effects:
			var cd: Callable = e.get(key, Callable())
			if cd.is_valid():
				cd.call(fx, fx.time - float(e.at), self)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _top_clip: Control
var _top_layer: ClipLayer
var _bot_clip: Control
var _bot_layer: ClipLayer
var _card_clip: Control
var _card_layer: ClipLayer
var _shake_until := -1.0
var _shake_px := 0.0
var _shaking := false
var _canvas := Transform2D.IDENTITY


func _ready() -> void:
	z_index = 50  # abaixo do DamageLayer (z 100) e das janelas; PrayFX/SkillLetters ficam acima
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Tahoma", "Arial", "David Libre"])
	font.font_weight = 800
	_warp_layer = Node2D.new()
	_warp_layer.z_index = -3
	add_child(_warp_layer)
	_back_layer = BackLayer.new()
	_back_layer.fx = self
	_back_layer.z_index = -2  # atrás do Moiré
	add_child(_back_layer)
	_fields_layer = Node2D.new()
	_fields_layer.z_index = -1  # o Moiré fica ATRÁS dos rabiscos desenhados por este nó
	add_child(_fields_layer)
	_veil = ColorRect.new()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(VEIL_COLOR, 0.0)
	_veil.visible = false
	_fields_layer.add_child(_veil)
	_place_veil()
	_top_clip = Control.new()
	_top_clip.clip_contents = true
	_top_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_layer = ClipLayer.new()
	_top_layer.fx = self
	_top_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_clip.add_child(_top_layer)
	add_child(_top_clip)
	_bot_clip = Control.new()
	_bot_clip.clip_contents = true
	_bot_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_layer = ClipLayer.new()
	_bot_layer.fx = self
	_bot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_clip.add_child(_bot_layer)
	add_child(_bot_clip)
	_card_clip = Control.new()
	_card_clip.clip_contents = true
	_card_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_clip.visible = false
	_card_layer = ClipLayer.new()
	_card_layer.fx = self
	_card_layer.key = &"card_draw"
	_card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_clip.add_child(_card_layer)
	add_child(_card_clip)
	_place_clips()


func _place_clips() -> void:
	if _top_clip == null or _bot_clip == null:
		return
	var log_top: float = hud.BATTLE_LOG_RECT.position.y if hud != null else 300.0
	var log_bot: float = hud.BATTLE_LOG_RECT.end.y if hud != null else (300.0 + 176.0 / 3.0)
	var scr: Vector2 = hud.SCREEN if hud != null else Vector2(544.0, 416.0)
	_top_clip.position = Vector2.ZERO
	_top_clip.size = Vector2(scr.x, maxf(0.0, log_top))
	_top_layer.position = Vector2.ZERO
	_top_layer.size = scr
	_bot_clip.position = Vector2(0.0, log_bot)
	_bot_clip.size = Vector2(scr.x, maxf(0.0, scr.y - log_bot))
	_bot_layer.position = -_bot_clip.position
	_bot_layer.size = scr
	if _card_clip != null and _card_layer != null:
		var crect_d := Rect2()
		for e in _effects:
			var r: Rect2 = e.get("card_clip_rect", Rect2())
			if r.size.x > 0.0 and r.size.y > 0.0:
				crect_d = r
				break
		if crect_d.size.x > 0.0 and crect_d.size.y > 0.0:
			var lb_d := _log_bottom_d()
			if crect_d.position.y < lb_d:
				var dy := lb_d - crect_d.position.y
				crect_d.position.y = lb_d
				crect_d.size.y = maxf(0.0, crect_d.size.y - dy)
			var crect_l := Rect2(crect_d.position / DESIGN_SCALE, crect_d.size / DESIGN_SCALE)
			_card_clip.visible = crect_l.size.x > 0.0 and crect_l.size.y > 0.0
			_card_clip.position = crect_l.position
			_card_clip.size = crect_l.size
			_card_layer.position = -crect_l.position
			_card_layer.size = scr
		else:
			_card_clip.visible = false


func _exit_tree() -> void:
	if _shaking:
		_end_shake()
	_clear_warps()


# ------------------------------------------------------------------ paletas e hash (regra D-125)

## Paleta da família (&"blood" | &"abyss" | &"fire"). O ouro `#ffd84a` só aparece com `is_zahav == true`.
static func palette_for(family: StringName, is_zahav: bool) -> Dictionary:
	if is_zahav:
		match family:
			&"blood": return PAL_ZAHAV_BLOOD.duplicate()
			&"blue": return PAL_ZAHAV_BLUE.duplicate()
			&"fire": return PAL_ZAHAV_FIRE.duplicate()
			&"stone": return PAL_ZAHAV_STONE.duplicate()
			&"howl": return PAL_PRIMAL_ROAR.duplicate()
			_:
				var p: Dictionary = PAL_ABYSS_DARK.duplicate()
				p["hi"] = GOLD
				return p
	match family:
		&"blood": return PAL_BLOOD.duplicate()
		&"fire": return PAL_FIRE_NORMAL.duplicate()
		&"stone": return PAL_STONE.duplicate()
		&"energy": return PAL_ENERGY.duplicate()
		&"blue": return PAL_BLUE_STAT.duplicate()
		&"sun": return PAL_SUN_NORMAL.duplicate()
		&"blade": return PAL_BLADE.duplicate()
		&"thunder": return PAL_THUNDER.duplicate()
		&"howl": return PAL_HOWL.duplicate()
		&"mend": return PAL_MEND.duplicate()
		&"umbral": return PAL_UMBRAL.duplicate()
		&"venom": return PAL_VENOM.duplicate()
		_: return PAL_ABYSS_DARK.duplicate()


## hash(n) = fract(sin(n * 127.1 + 311.7) * 43758.5453) — jitter determinístico (não usa randf).
static func sketch_hash(n: float) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floor(s)


## f_idx = floor(t * 12): o rabisco só muda 12 vezes por segundo.
static func boil_index(t: float) -> int:
	return int(floor(t * 12.0))


## Vértices com jitter do quadro `f_idx` (sketchyPoly): jx/jy = (hash(f*31+i*7 / f*47+i*13) - 0.5) * jitter * 2.
func sketchy_pts(pts: PackedVector2Array, f_idx: int, jitter: float = 2.4) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var jx := (sketch_hash(float(f_idx * 31 + i * 7)) - 0.5) * jitter * 2.0
		var jy := (sketch_hash(float(f_idx * 47 + i * 13)) - 0.5) * jitter * 2.0
		out.append(pts[i] + Vector2(jx, jy))
	return out


# ------------------------------------------------------------------ conversão lógico <-> design

static func to_design(logical: Vector2) -> Vector2:
	return logical * DESIGN_SCALE


static func to_logical(design: Vector2) -> Vector2:
	return design / DESIGN_SCALE


## Retângulo do palco recortado entre o HUD superior e o Battle Log (px lógicos).
func stage_rect() -> Rect2:
	var bottom: float = 300.0
	var width: float = 544.0
	if hud != null:
		bottom = hud.BATTLE_LOG_RECT.position.y
		width = hud.SCREEN.x
	return Rect2(0.0, STAGE_TOP, width, bottom - STAGE_TOP)


func _place_veil() -> void:
	if _veil == null:
		return
	var r := stage_rect()
	_veil.position = r.position
	_veil.size = r.size


# ------------------------------------------------------------------ campos de Moiré (GPU)

## Cria/atualiza o campo `key`. Medidas no espaço de DESIGN. Chaves de `spec`:
##   mode 0 (radial): "cx", "cy", "rx", "ry".   mode 1 (cone da boca): "mouth" (Vector2), "reach", "dir_x".
##   comuns: "env", "pal" (Dictionary), "profile" (&"v2"/&"v3"/&"v4"), "dark_bias" (bool), "dark_col" (Color).
func set_field(key: StringName, spec: Dictionary) -> void:
	var rect: ColorRect = null
	if _fields.has(key):
		rect = _fields[key].rect
	else:
		rect = ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.color = Color.WHITE
		var mat := ShaderMaterial.new()
		mat.shader = MOIRE_SHADER
		rect.material = mat
		_fields_layer.add_child(rect)
		_fields[key] = {"rect": rect, "spec": spec}
	_fields[key].spec = spec
	var mode := int(spec.get("mode", 0))
	var area_d: Rect2
	if mode == 0:
		var cx := float(spec.cx)
		var cy := float(spec.cy)
		var rx := float(spec.rx)
		var ry := float(spec.ry)
		area_d = Rect2(cx - rx, cy - ry, rx * 2.0, ry * 2.0)
	else:
		var mouth: Vector2 = spec.mouth
		var reach := float(spec.reach)
		var dir := float(spec.get("dir_x", 1.0))
		var half := (16.0 + reach * 0.21 / float(spec.get("cone_scale", 1.0))) * float(spec.get("cone_scale", 1.0))
		var x0 := mouth.x if dir > 0.0 else mouth.x - reach
		area_d = Rect2(x0, mouth.y - half, reach, half * 2.0)
	# o retângulo coberto é recortado ao palco (o Moiré nunca passa do HUD superior nem do Battle Log)
	var stage_d := Rect2(stage_rect().position * DESIGN_SCALE, stage_rect().size * DESIGN_SCALE)
	# D-131: no cartão do aliado o Moiré é "livre" (HTML allowOverCards: passa do palco); `min_y` segura a borda de cima
	# (a marca de Mark of Sun nunca invade o Battle Log).
	if bool(spec.get("free", false)):
		var screen: Vector2 = hud.SCREEN if hud != null else Vector2(544.0, 416.0)
		stage_d = Rect2(0.0, STAGE_TOP * DESIGN_SCALE, screen.x * DESIGN_SCALE, (screen.y - STAGE_TOP) * DESIGN_SCALE)
	if spec.has("min_y"):
		var top := maxf(stage_d.position.y, float(spec.min_y))
		stage_d = Rect2(stage_d.position.x, top, stage_d.size.x, maxf(0.0, stage_d.end.y - top))
	if spec.has("clip_rect"):
		stage_d = stage_d.intersection(spec.clip_rect as Rect2)
	var clipped := area_d.intersection(stage_d)
	if clipped.size.x <= 0.0 or clipped.size.y <= 0.0 or float(spec.get("env", 1.0)) <= 0.02:
		rect.visible = false
		return
	rect.visible = true
	rect.position = clipped.position / DESIGN_SCALE
	rect.size = clipped.size / DESIGN_SCALE
	var mat: ShaderMaterial = rect.material
	var pal: Dictionary = spec.get("pal", PAL_BLOOD)
	var profile: Dictionary = MOIRE_PROFILES[spec.get("profile", &"v4")]
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("time_val", time)
	mat.set_shader_parameter("env", float(spec.get("env", 1.0)))
	mat.set_shader_parameter("dark_bias", bool(spec.get("dark_bias", false)))
	mat.set_shader_parameter("rect_size", clipped.size)
	mat.set_shader_parameter("rect_origin", clipped.position)
	for k in profile:
		mat.set_shader_parameter(k, float(profile[k]))
	var hi_key := "hi_breath" if (mode == 1 and pal.has("hi_breath")) else "hi"
	mat.set_shader_parameter("col_hi", pal[hi_key])
	mat.set_shader_parameter("col_accent", pal.accent)
	mat.set_shader_parameter("col_dark", spec.get("dark_col", FILL_BODY_DARK if bool(spec.get("dark_bias", false)) or mode == 1 else FILL_BODY))
	if mode == 1:
		var mouth_d: Vector2 = spec.mouth
		mat.set_shader_parameter("mouth_pos", mouth_d)
		mat.set_shader_parameter("reach", float(spec.reach))
		mat.set_shader_parameter("dir_x", float(spec.get("dir_x", 1.0)))
		mat.set_shader_parameter("cone_scale", float(spec.get("cone_scale", 1.0)))


func clear_field(key: StringName) -> void:
	if _fields.has(key):
		(_fields[key].rect as ColorRect).queue_free()
		_fields.erase(key)


## `include_sun` false: a marca persistente de Mark of Sun (campo `sunm_*`) sobrevive ao fim de um efeito.
func clear_fields(include_sun: bool = false) -> void:
	for key in _fields.keys():
		if include_sun or not _is_sun_key(key):
			clear_field(key)


## Campos de efeito vivos (a marca persistente de Mark of Sun não conta como efeito em andamento).
func field_count() -> int:
	var n := 0
	for key in _fields.keys():
		if not _is_sun_key(key):
			n += 1
	return n


## Véu `rgba(4,1,8,darken)` só sobre o palco (entre o HUD superior e o Battle Log).
func set_darken(amount: float) -> void:
	_darken = clampf(amount, 0.0, 1.0)
	_place_veil()
	_veil.visible = _darken > 0.01
	_veil.color = Color(VEIL_COLOR, _darken)


func darken() -> float:
	return _darken


# ------------------------------------------------------------------ shake e distorção febril do alvo

## Tremor de tela de `px` pixels por `dur` segundos (não disputa com o tremor do PrayFX).
func camera_shake(px: float, dur: float) -> void:
	_shake_px = maxf(_shake_px, px)
	_shake_until = maxf(_shake_until, time + dur)


func _shake_step() -> void:
	var active := time < _shake_until
	var pray_shaking := false
	if battle != null and battle.get("prayer") != null and battle.prayer != null and battle.prayer.fx != null:
		pray_shaking = bool(battle.prayer.fx.get("_shaking"))
	if active and not pray_shaking:
		if not _shaking:
			_shaking = true
			_canvas = get_viewport().canvas_transform
		var k := clampf((_shake_until - time) / maxf(0.001, _shake_until - (_shake_until - 0.2)), 0.0, 1.0)
		var off := Vector2(sketch_hash(time * 60.0) - 0.5, sketch_hash(time * 60.0 + 9.0) - 0.5) * 2.0 * _shake_px * minf(1.0, k)
		get_viewport().canvas_transform = _canvas.translated(off.round())
	else:
		if _shaking:
			_end_shake()
		if not active:
			_shake_px = 0.0


func _end_shake() -> void:
	_shaking = false
	get_viewport().canvas_transform = _canvas


## Distorção febril do alvo: `amp` px de design decaindo por `dur`s; o flash osso de inversão dura
## `invert_dur`s desde o início. Inimigo: sprite sobreposto com `target_fever_warp`; herói: o cartão ondula.
func trigger_target_warp(unit: BattleUnit, amp: float, dur: float, invert_dur: float = 0.0) -> void:
	if unit == null or hud == null:
		return
	_stop_warp(unit.id)
	var entry := {"unit": unit, "at": time, "dur": dur, "amp": amp, "invert": invert_dur, "sprite": null}
	var index: int = hud.opponents.find(unit)
	if index >= 0 and not unit.is_player:
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture = hud.silhouettes[index % hud.silhouettes.size()]
		var mat := ShaderMaterial.new()
		mat.shader = WARP_SHADER
		sprite.material = mat
		_warp_layer.add_child(sprite)
		entry.sprite = sprite
		hud.warp_hidden[unit.id] = true
	_warps[unit.id] = entry


## Distorção dirigida quadro a quadro pelo efeito (amplitude e inversão calculadas pela coreografia).
func drive_target_warp(unit: BattleUnit, amp: float, invert_mix: float = 0.0) -> void:
	if unit == null or hud == null:
		return
	if not _warps.has(unit.id) or not bool(_warps[unit.id].get("manual", false)):
		trigger_target_warp(unit, 1.0, 9999.0, 0.0)
		if _warps.has(unit.id):
			_warps[unit.id]["manual"] = true
	if _warps.has(unit.id):
		_warps[unit.id]["drive_amp"] = amp
		_warps[unit.id]["drive_inv"] = invert_mix


func release_target_warp(unit: BattleUnit) -> void:
	if unit != null:
		_stop_warp(unit.id)


func _stop_warp(unit_id: StringName) -> void:
	if not _warps.has(unit_id):
		return
	var entry: Dictionary = _warps[unit_id]
	if entry.sprite != null:
		(entry.sprite as Sprite2D).queue_free()
	if hud != null:
		hud.warp_hidden.erase(unit_id)
		hud.warp_card.erase(unit_id)
	_warps.erase(unit_id)


func _clear_warps() -> void:
	for id in _warps.keys():
		_stop_warp(id)
	for id in _splits.keys():
		_stop_split(id)


# ------------------------------------------------------------------ D-222 6B: alvo cortado ao meio (UMBRAL SYPHON)

## unit.id -> {"rect": ColorRect, "unit": BattleUnit, "foe": bool}.
var _splits: Dictionary = {}


## Corta o alvo ao meio no eixo horizontal: `split` px de design de deslocamento (0 = inteiro). Inimigo: a silhueta e
## trocada por um overlay (com warp febril, inversao osso e tremor); heroi: o cartao que o HUD desenhou e partido.
func drive_target_split(unit: BattleUnit, split: float, warp_amp: float = 0.0, invert_mix: float = 0.0, shake_x: float = 0.0) -> void:
	if unit == null or hud == null:
		return
	var foe_index: int = hud.opponents.find(unit) if not unit.is_player else -1
	if foe_index < 0:
		# Cartão aliado: a leitura da tela não devolve o quadro composto neste renderizador, então o cartão não
		# é partido em duas metades; ele desliza inteiro na direção da metade de cima (cisalhamento aproximado).
		var sx := 0.55 * split / DESIGN_SCALE
		var sy := 0.22 * absf(split) / DESIGN_SCALE
		if split > 0.05:
			hud.warp_card[unit.id] = Vector2(-sx, -sy)
		return
	var entry: Dictionary
	if _splits.has(unit.id):
		entry = _splits[unit.id]
	else:
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.color = Color.WHITE
		var mat := ShaderMaterial.new()
		mat.shader = SPLIT_SHADER
		rect.material = mat
		_warp_layer.add_child(rect)
		entry = {"rect": rect, "unit": unit, "foe": foe_index >= 0}
		_splits[unit.id] = entry
		if foe_index >= 0:
			hud.warp_hidden[unit.id] = true
			var sil_tex: Texture2D = hud.silhouettes[foe_index % hud.silhouettes.size()]
			(rect.material as ShaderMaterial).set_shader_parameter("sil", sil_tex)
	var rect: ColorRect = entry.rect
	var mat: ShaderMaterial = rect.material
	if true:
		if foe_index < 0:
			_stop_split(unit.id)
			return
		var art: Rect2 = hud.enemy_sprite_rect(foe_index)
		art.position += hud.shake_offset(unit)
		var pad := Vector2(48.0, 28.0)
		rect.position = art.position - pad
		rect.size = art.size + pad * 2.0
		mat.set_shader_parameter("rect_size", art.size)
		mat.set_shader_parameter("pad", pad)
		mat.set_shader_parameter("split", split)
		mat.set_shader_parameter("warp_amp", warp_amp)
		mat.set_shader_parameter("shake_x", shake_x)
		mat.set_shader_parameter("time_val", time)
		mat.set_shader_parameter("invert_mix", invert_mix)
		mat.set_shader_parameter("px_scale", DESIGN_SCALE)
	else:
		var idx: int = hud.players.find(unit)
		var card: Rect2 = hud.ally_rect(unit) if unit.is_soul else hud.status_rect(maxi(0, idx))
		var pad_c := Vector2(24.0, 14.0)
		rect.position = card.position - pad_c
		rect.size = card.size + pad_c * 2.0
		mat.set_shader_parameter("card", Vector4(card.position.x, card.position.y, card.size.x, card.size.y))
		mat.set_shader_parameter("split", split)
		mat.set_shader_parameter("invert_mix", invert_mix)
		mat.set_shader_parameter("px_scale", DESIGN_SCALE)


func release_target_split(unit: BattleUnit) -> void:
	if unit != null:
		_stop_split(unit.id)


func _stop_split(unit_id: StringName) -> void:
	if not _splits.has(unit_id):
		return
	var entry: Dictionary = _splits[unit_id]
	(entry.rect as ColorRect).queue_free()
	if hud != null:
		hud.warp_hidden.erase(unit_id)
	_splits.erase(unit_id)


func split_count() -> int:
	return _splits.size()



func warp_count() -> int:
	return _warps.size()


func _warp_step() -> void:
	for id in _warps.keys():
		var entry: Dictionary = _warps[id]
		var age := time - float(entry.at)
		var manual: bool = bool(entry.get("manual", false))
		if not manual and age >= float(entry.dur):
			_stop_warp(id)
			continue
		var env := 1.0 - age / maxf(0.001, float(entry.dur))
		var amp := float(entry.amp) * env
		if manual:
			amp = float(entry.get("drive_amp", 0.0))
		var unit: BattleUnit = entry.unit
		if entry.sprite != null:
			var index: int = hud.opponents.find(unit)
			if index < 0 or not unit.is_alive():  # morreu no dano: a silhueta do warp some e a morte do HUD toca
				_stop_warp(id)
				continue
			var art: Rect2 = hud.enemy_sprite_rect(index)
			art.position += hud.shake_offset(unit)
			var sprite: Sprite2D = entry.sprite
			var tex_size := sprite.texture.get_size()
			sprite.position = art.position
			sprite.scale = art.size / tex_size
			var mat: ShaderMaterial = sprite.material
			mat.set_shader_parameter("warp_amp", amp)
			mat.set_shader_parameter("time_val", time)
			mat.set_shader_parameter("invert_mix", float(entry.get("drive_inv", 0.0)) if manual else (1.0 if age < float(entry.invert) else 0.0))
			mat.set_shader_parameter("rect_size", art.size)
			mat.set_shader_parameter("px_scale", DESIGN_SCALE)
		else:
			# herói: o cartão ondula na mesma equação (wx do HTML), em px lógicos
			var wx := sin(age * 20.0 * 3.0) * amp + cos(age * 12.0 * 3.0) * amp * 0.5
			hud.warp_card[id] = Vector2(wx / DESIGN_SCALE, 0.0)


# ------------------------------------------------------------------ efeitos desenhados + ciclo de vida

## Registra um efeito desenhado: `drawer.call(self, age)` roda em _draw (já no espaço de design) até `dur`.
## `updater.call(self, age)` roda todo quadro (campos, véu, warps); `on_end.call(self)` ao terminar; `back` desenha atrás do Moiré.
func add_effect(dur: float, drawer: Callable, updater: Callable = Callable(), on_end: Callable = Callable(),
		back: Callable = Callable(), clipped_draw: Callable = Callable(),
		card_draw: Callable = Callable(), card_clip_rect: Rect2 = Rect2(), start_age: float = 0.0) -> float:
	# D-255: start_age > 0 salta o voo do VFX original; a pedra já fez o trajeto e o
	# impacto começa no contato. O retorno também recua, então _gfx_wait não espera de novo.
	_effects.append({"at": time - start_age, "dur": dur, "draw": drawer, "update": updater, "end": on_end,
		"back": back, "clipped_draw": clipped_draw, "card_draw": card_draw, "card_clip_rect": card_clip_rect})
	return time - start_age


func effect_count() -> int:
	return _effects.size()


func is_busy() -> bool:
	return not _effects.is_empty() or field_count() > 0 or not _warps.is_empty() or not _splits.is_empty() or _darken > 0.01 or time < _shake_until


func clear_all() -> void:
	for e in _effects:
		var on_end: Callable = e.end
		if on_end.is_valid():
			on_end.call(self)
	_effects.clear()
	clear_fields(true)
	_sun_pulse.clear()
	_sturdy_pulse.clear()
	_clear_warps()
	set_darken(0.0)
	_shake_until = -1.0


func _process(delta: float) -> void:
	time += delta
	for i in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[i]
		var age := time - float(e.at)
		if age >= float(e.dur):
			var on_end: Callable = e.end
			if on_end.is_valid():
				on_end.call(self)
			_effects.remove_at(i)
		else:
			var upd: Callable = e.update
			if upd.is_valid():
				upd.call(self, age)
	_warp_step()
	_shake_step()
	_sun_step()
	for key in _fields.keys():
		var spec: Dictionary = _fields[key].spec
		set_field(key, spec)  # atualiza time_val do shader
	_place_clips()
	if _top_layer != null:
		_top_layer.queue_redraw()
	if _bot_layer != null:
		_bot_layer.queue_redraw()
	if _card_layer != null and _card_clip != null and _card_clip.visible:
		_card_layer.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / DESIGN_SCALE)
	for e in _effects:
		var drawer: Callable = e.draw
		if drawer.is_valid():
			drawer.call(self, time - float(e.at))
	_draw_suns()
	_draw_sturdies()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ primitivas 1:1 dos HTMLs (espaço de design)

func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	if pts.size() > 0:
		out.append(pts[0])
	return out


func _fill_poly_on(canvas: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(pts)
	if not tri.is_empty():
		canvas.draw_colored_polygon(pts, col)
		return
	# polígono auto-intersectado pelo jitter: leque a partir do centroide (sempre válido)
	var centroid := Vector2.ZERO
	for p in pts:
		centroid += p
	centroid /= float(pts.size())
	for i in pts.size():
		var tri_pts := PackedVector2Array([centroid, pts[i], pts[(i + 1) % pts.size()]])
		if absf((tri_pts[1] - tri_pts[0]).cross(tri_pts[2] - tri_pts[0])) > 0.01:
			# draw_primitive não triangula: triângulos quase degenerados faziam draw_colored_polygon falhar.
			canvas.draw_primitive(tri_pts, PackedColorArray([col, col, col]), PackedVector2Array())


func _fill_poly(pts: PackedVector2Array, col: Color) -> void:
	_fill_poly_on(self, pts, col)


## drawSketchShape: preenchimento escuro + 1º traço `pal.hi` + 2º traço deslocado (f_idx+77, jitter*1.45) `pal.accent`.
func _draw_sketch_shape_on(canvas: CanvasItem, pts: PackedVector2Array, f_idx: int, pal: Dictionary,
		jitter: float = 2.4, fill_col: Color = FILL_BODY, line_w: float = 2.0, alpha: float = 1.0) -> void:
	var first := sketchy_pts(pts, f_idx, jitter)
	if fill_col.a > 0.0:
		_fill_poly_on(canvas, first, Color(fill_col, fill_col.a * alpha))
	var hi: Color = pal.hi
	canvas.draw_polyline(_closed(first), Color(hi, hi.a * alpha), line_w, false)
	var second := sketchy_pts(pts, f_idx + 77, jitter * 1.45)
	var accent: Color = pal.accent
	canvas.draw_polyline(_closed(second), Color(accent, accent.a * alpha), maxf(1.1, line_w * 0.65), false)


func draw_sketch_shape(pts: PackedVector2Array, f_idx: int, pal: Dictionary, jitter: float = 2.4,
		fill_col: Color = FILL_BODY, line_w: float = 2.0, alpha: float = 1.0) -> void:
	_draw_sketch_shape_on(self, pts, f_idx, pal, jitter, fill_col, line_w, alpha)


## drawSketchEye: 12 vértices; olho aberto com pupila trêmula, ou fenda fechada com risco em X (cegueira).
func draw_sketch_eye(cx: float, cy: float, rx: float, ry: float, f_idx: int, pal: Dictionary,
		closed: bool = false, dark_iris: bool = false, alpha: float = 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		var a := (float(i) / 12.0) * TAU
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * (ry * 0.18 if closed else ry)))
	var fill: Color = Color("040108") if closed else (Color("b8abc9") if dark_iris else pal.hi)
	draw_sketch_shape(pts, f_idx, pal, 1.4, fill, 2.0, alpha)
	if not closed:
		var pupil := Vector2(cx + (sketch_hash(float(f_idx * 13)) - 0.5) * rx * 0.25, cy)
		draw_circle(pupil, minf(rx, ry) * 0.58, Color(FILL_BODY_DARK, alpha))
	else:
		var hi: Color = pal.hi
		var col := Color(hi, hi.a * alpha)
		draw_line(Vector2(cx - rx * 1.15, cy - ry * 0.95), Vector2(cx + rx * 1.15, cy + ry * 0.95), col, 1.8, false)
		draw_line(Vector2(cx + rx * 1.15, cy - ry * 0.95), Vector2(cx - rx * 1.15, cy + ry * 0.95), col, 1.8, false)


## Os 11 vértices da chama. "v3" (baseW = 24*scale) é a de Ignoma; "v4" usa os valores arredondados de Ignoma Esh.
static func flame_points(cx: float, cy: float, scale: float, variant: StringName = &"v3") -> PackedVector2Array:
	if variant == &"v4":
		return PackedVector2Array([
			Vector2(cx - 14 * scale, cy + 16 * scale), Vector2(cx - 24 * scale, cy + 2 * scale), Vector2(cx - 19 * scale, cy - 16 * scale),
			Vector2(cx - 10 * scale, cy - 6 * scale), Vector2(cx - 7 * scale, cy - 36 * scale), Vector2(cx, cy - 16 * scale),
			Vector2(cx + 3 * scale, cy - 44 * scale), Vector2(cx + 8 * scale, cy - 14 * scale), Vector2(cx + 16 * scale, cy - 28 * scale),
			Vector2(cx + 22 * scale, cy + 4 * scale), Vector2(cx + 13 * scale, cy + 18 * scale)])
	var base_w := 24.0 * scale
	return PackedVector2Array([
		Vector2(cx - base_w * 0.6, cy + 16 * scale), Vector2(cx - base_w, cy + 2 * scale), Vector2(cx - base_w * 0.78, cy - 16 * scale),
		Vector2(cx - base_w * 0.42, cy - 6 * scale), Vector2(cx - base_w * 0.28, cy - 36 * scale), Vector2(cx, cy - 16 * scale),
		Vector2(cx + base_w * 0.14, cy - 44 * scale), Vector2(cx + base_w * 0.34, cy - 14 * scale), Vector2(cx + base_w * 0.68, cy - 28 * scale),
		Vector2(cx + base_w * 0.92, cy + 4 * scale), Vector2(cx + base_w * 0.55, cy + 18 * scale)])


func _draw_sketch_flame_on(canvas: CanvasItem, cx: float, cy: float, scale: float, f_idx: int, pal: Dictionary,
		fill_col: Color = FILL_BODY, alpha: float = 1.0, variant: StringName = &"v3") -> void:
	var pts := flame_points(cx, cy, scale, variant)
	_draw_sketch_shape_on(canvas, pts, f_idx, pal, 3.2 * minf(1.4, scale), fill_col, 2.2, alpha)
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(Vector2(cx + (p.x - cx) * 0.52, cy + 4.0 * scale + (p.y - cy) * 0.55))
	var accent: Color = pal.accent
	_fill_poly_on(canvas, sketchy_pts(inner, f_idx + 19, 2.0), Color(accent, accent.a * alpha))


## drawSketchFlame: 11 vértices + língua interna preenchida com `pal.accent` (0.52 / 0.55), SEM olho.
func draw_sketch_flame(cx: float, cy: float, scale: float, f_idx: int, pal: Dictionary,
		fill_col: Color = FILL_BODY, alpha: float = 1.0, variant: StringName = &"v3") -> void:
	_draw_sketch_flame_on(self, cx, cy, scale, f_idx, pal, fill_col, alpha, variant)


## drawHebrewTriWord: palavra hebraica RTL em 3 cores (`FIRE_HEBREW`). SÓ para híbridos (Ignoma Esh = `אש`).
## Cada glifo é desenhado sozinho (nunca mistura ASCII na mesma chamada) com a largura real do glifo.
func draw_hebrew_tri_word(word: String, center: Vector2, px: int, alpha: float) -> void:
	if alpha <= 0.01 or word.is_empty():
		return
	var n := word.length()
	var widths: Array[float] = []
	var total_w := 0.0
	var pad := 1.5
	for i in n:
		var ch := word.substr(i, 1)
		var w := float(px) * 0.34 if ch == " " else maxf(float(px) * 0.24, font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		widths.append(w)
		total_w += w + (pad if i < n - 1 else 0.0)
	var cursor_x := center.x + total_w * 0.5
	for i in n:
		var ch := word.substr(i, 1)
		cursor_x -= widths[i]
		if ch != " ":
			var col: Color = FIRE_HEBREW[i % FIRE_HEBREW.size()]
			var pos := Vector2(cursor_x, center.y)
			draw_string_outline(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(FILL_BODY, alpha * 0.9))
			draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, alpha))
		cursor_x -= pad


# ------------------------------------------------------------------ coreografias dos 8 ataques (Fases 4 e 5)
## Porte 1:1 das funções canônicas dos HTMLs (docs/vfx_refs/d124_d125/README.md): tempos, hit times, envelopes,
## geometria relativa ao alvo e camadas são os dos HTMLs. As formas são escaladas por `k` = altura do sprite do
## alvo / 100 (a altura do inimigo no HTML), porque os sprites do jogo são maiores que as caixas do HTML.
## Momentos de impacto (segundos desde o início do efeito), para o controlador sincronizar a mecânica:
const HIT_MAZZ := 0.56
const HIT_STING := 0.50
const HIT_SPINE: Array[float] = [0.44, 1.04]
const HIT_VULN := 0.64
const HIT_UMBRAL := 0.62
const HIT_IGNOMA := 0.62
const HIT_ESH: Array[float] = [0.62, 1.04]
const DURATIONS := {&"mazz_bite": 2.35, &"fang_sting": 2.35, &"fang_spine": 2.70, &"vuln_pierce": 2.45,
	&"dark_breath": 2.95, &"umbral_gaze": 2.85, &"ignoma": 2.45, &"ignoma_esh": 2.85,
	# D-131 (README do canônico). Mark of Sun: só o ACENDER (0,65 s); depois vale a marca persistente.
	&"stone_crush": 2.55, &"energy_blow": 2.65, &"drain_claw": 2.25, &"vital_claws": 2.40, &"weaken": 2.45, &"weakenen": 2.50,
	&"mark_of_sun": 0.67,
	# D-139 (Lote 3: Twin Fang, Blade Dance, Rock Body, Stone Body [ZAHAV]).
	&"twin_fang": 2.35, &"blade_dance": 2.94, &"rock_body": 1.15, &"stone_body": 1.35,
	# D-220 (Lote 5: Thunder Call, Soul Leech, Ember Ignoma [ZAHAV]).
	&"thunder_call": 2.10, &"soul_leech": 1.55, &"ember_ignoma": 2.25,
	# D-222 (Lote 6A: HOWL, PRIMAL ROAR [ZAHAV], MEND).
	&"howl": 2.35, &"primal_roar": 2.75, &"mend": 2.45,
	# D-222 (Lote 6B: UMBRAL SYPHON, VENOM BITE).
	&"umbral_syphon": 2.85, &"venom_bite": 2.55}
const HIT_TWIN_FANG: Array[float] = [0.28, 0.86]
const BLADE_DANCE_START := 0.34
const BLADE_DANCE_STEP := 0.33
const HIT_ROCK_BODY := 0.44
const HIT_STONE_BODY := 0.62
const HIT_HOWL := 0.32
const HIT_PRIMAL_ROAR := 0.38
const HIT_MEND := 0.72
const STURDY_HOLD_DUR := 0.55
const STURDY_BREAK_DUR := 0.60
var _sturdy_pulse: Dictionary = {}


static func blade_dance_hit_age(index: int) -> float:
	return BLADE_DANCE_START + float(maxi(0, index)) * BLADE_DANCE_STEP
const HEBREW_ALPHABET := "אבגדהוזחטיכלמנסעפצקרשת"
const BREATH_SPEED := 640.0
const BREATH_START := 0.26


## Geometria de uma unidade no espaço de design: centro, escala `k`, altura e pés.
## Ordem do criador (2026-11-27): todos os efeitos grotescos saem com 85% do tamanho anterior nos inimigos.
## Ordem do criador (2026-11-28): nos cartões do jogador, efeitos grotescos são no mínimo 20% menores (0,72× = -28%).
const EFFECT_SCALE := 0.85
const ALLY_CARD_SCALE := 0.72


func unit_geom(u: BattleUnit) -> Dictionary:
	if u.is_player:
		var idx: int = hud.players.find(u)
		var card: Rect2 = hud.ally_rect(u) if u.is_soul else hud.status_rect(maxi(0, idx))
		# Efeito centrado no cartão do herói, sem recorte ao cartão (D-137), porém 28% menor que em inimigos (criador 2026-11-28).
		var ref := _enemy_reference()
		var ak: float = float(ref.k) * ALLY_CARD_SCALE
		var ah: float = float(ref.h) * ALLY_CARD_SCALE
		var c: Vector2 = to_design(card.get_center())
		return {"c": c, "k": ak, "h": ah, "feet": c.y + ah * 0.5, "origin": c,
			"card": Rect2(to_design(card.position), to_design(card.size))}
	var index: int = maxi(0, hud.opponents.find(u))
	var rect: Rect2 = hud.enemy_sprite_rect(index)
	var cc: Vector2 = to_design(rect.get_center())
	var hd: float = rect.size.y * DESIGN_SCALE
	return {"c": cc, "k": clampf(hd / 100.0, 1.0, 2.6) * EFFECT_SCALE, "h": hd, "feet": to_design(Vector2(0, rect.end.y)).y, "origin": cc}


## Tamanho do efeito num inimigo (referência para o efeito nos cartões dos aliados).
func _enemy_reference() -> Dictionary:
	for u in hud.opponents:
		if u.is_alive():
			return unit_geom(u)
	return {"c": Vector2(408.0, 280.0), "k": 2.2, "h": 220.0, "feet": 390.0, "origin": Vector2(408.0, 280.0)}


func _origin_of(caster: BattleUnit) -> Vector2:
	if caster == null:
		return Vector2(140.0, 420.0)
	return unit_geom(caster).origin


## Quando o sopro do Dark Breath chega em `unit` (segundos desde o início): breathStart + distância / 640.
func breath_hit_age(caster: BattleUnit, unit: BattleUnit) -> float:
	var mx := 104.0 if (caster == null or caster.is_player) else 816.0 - 104.0
	return BREATH_START + absf(float(unit_geom(unit).c.x) - mx) / BREATH_SPEED


## Espera até `age_needed` segundos depois de `start` (o controlador aplica o dano nesse momento).
func wait_age(start: float, age_needed: float) -> void:
	while is_inside_tree() and time - start < age_needed:
		await get_tree().process_frame


func _q(age: float) -> float:
	return floor(age * 12.0) / 12.0


func _pb() -> Dictionary:
	var p: Dictionary = PAL_BLOOD.duplicate()
	p["hi"] = BONE_SOFT
	return p


func _pb_v3() -> Dictionary:
	var p: Dictionary = PAL_BLOOD.duplicate()
	p["hi"] = BONE
	return p


## Desenha `body` com a origem em `c` e a escala `k` (coordenadas relativas ao alvo, como nos HTMLs).
func _local(c: Vector2, k: float, flip: float = 1.0) -> void:
	draw_set_transform(c / DESIGN_SCALE, 0.0, Vector2(k * flip, k) / DESIGN_SCALE)


func _unlocal() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / DESIGN_SCALE)


func _release_all(units: Array) -> void:
	for u in units:
		release_target_warp(u)
		release_target_split(u)
	clear_fields()
	set_darken(0.0)


# ---- 1. MAZZ BITE (v2 renderMazzBite) -------------------------------------------------------------------------
func play_mazz_bite(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var pal := _pb()
	var st := {"shaken": false}
	return add_effect(DURATIONS[&"mazz_bite"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var hit := qt >= HIT_MAZZ
		var age := maxf(0.0, qt - HIT_MAZZ)
		if t > 0.16 and age < 0.85:
			var p := pow(maxf(0.0, qt - 0.16) / (HIT_MAZZ - 0.16), 1.8) if not hit else 1.0  # qt (12 FPS) pode ficar abaixo de 0,16: base negativa dava NaN
			var a := minf(1.0, 0.35 + 0.65 * p) if not hit else maxf(0.0, 1.0 - age / 0.85)
			var gap := (1.0 - p) * 52.0 if not hit else 0.0
			_local(c, k)
			for dir in [-1, 1]:
				var by: float = dir * (12.0 + gap)
				var pts := PackedVector2Array()
				pts.append(Vector2(-74.0, by + dir * 28.0))
				for i in range(-5, 6):
					var tx := float(i) * 12.0
					var th := (sketch_hash(float(i * 19 + dir * 7)) * 20.0 + 12.0) * (1.55 if absi(i) == 2 else 1.0)
					pts.append(Vector2(tx - 4.0, by))
					pts.append(Vector2(tx + (sketch_hash(float(i * 11)) - 0.5) * 6.0, by - dir * th))
					pts.append(Vector2(tx + 4.0, by))
				pts.append(Vector2(74.0, by + dir * 28.0))
				draw_sketch_shape(pts, f_idx + dir * 5, pal, 2.4, FILL_BODY, 2.0, a)
			if hit and age < 0.65:
				draw_sketch_eye(-62.0, -34.0, 13.0, 6.0, f_idx + 1, pal, false, false, a)
				draw_sketch_eye(64.0, -26.0, 11.0, 5.0, f_idx + 2, pal, false, false, a)
				draw_sketch_eye(-48.0, 38.0, 10.0, 4.5, f_idx + 3, pal, false, false, a)
			_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var hit := qt >= HIT_MAZZ
			var age := maxf(0.0, qt - HIT_MAZZ)
			var env := pow(qt / HIT_MAZZ, 1.6) * 0.65 if not hit else maxf(0.0, 1.0 - age / 1.0)
			set_field(&"mazz", {"mode": 0, "cx": c.x, "cy": c.y, "rx": (48.0 + env * 74.0) * k, "ry": (42.0 + env * 62.0) * k,
				"env": env, "pal": pal, "profile": &"v2"})
			drive_target_warp(target, env * 11.0 * k, 1.0 if (hit and age < 0.14) else 0.0)
			if hit and not st.shaken:
				st.shaken = true
			if hit and age < 0.25:
				camera_shake(5.0, 0.12),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 2. FANG STING (v2 renderFangSting) -----------------------------------------------------------------------
func play_fang_sting(caster: BattleUnit, target: BattleUnit, landed_point: bool = true) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var pal := _pb()
	var flip := 1.0 if (caster == null or caster.is_player) else -1.0
	return add_effect(DURATIONS[&"fang_sting"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var hit := qt >= HIT_STING
		var age := maxf(0.0, qt - HIT_STING)
		if age < 0.65:
			var ext := pow(qt / HIT_STING, 1.5) * 0.55 if not hit else minf(1.0, 0.55 + age * 4.0)
			var a := 0.85 if not hit else maxf(0.0, 1.0 - age / 0.65)
			_local(c, k, flip)
			var x0 := -155.0
			var y0 := 62.0
			var x1 := x0 + 285.0 * ext
			var y1 := y0 - 115.0 * ext
			draw_sketch_shape(PackedVector2Array([Vector2(x0 - 8.0, y0 - 12.0), Vector2(x0 + 95.0 * ext, y0 - 44.0 * ext), Vector2(x1, y1),
				Vector2(x0 + 100.0 * ext, y0 - 26.0 * ext), Vector2(x0 + 10.0, y0 + 10.0)]), f_idx, pal, 2.2, FILL_BODY, 2.0, a)
			if hit:
				for i in 8:
					var ang := -0.6 + (sketch_hash(float(i * 17)) - 0.5) * 1.4
					var d := 14.0 + age * (90.0 + sketch_hash(float(i * 23)) * 130.0)
					var sx := cos(ang) * d
					var sy := sin(ang) * d + 85.0 * age * age
					draw_sketch_shape(PackedVector2Array([Vector2(sx - 3.0, sy - 2.0), Vector2(sx + 5.0, sy), Vector2(sx - 2.0, sy + 5.0)]),
						f_idx + i, pal, 1.4, pal.accent, 2.0, a)
			_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var hit := qt >= HIT_STING
			var age := maxf(0.0, qt - HIT_STING)
			var env := maxf(0.0, 1.0 - age / 0.95) if hit else 0.0
			if hit:
				set_field(&"sting", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 88.0 * env * k, "ry": 26.0 * env * k, "env": env, "pal": pal, "profile": &"v2"})
			drive_target_warp(target, env * 8.0 * k, 1.0 if (hit and age < 0.14) else 0.0),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 3. FANG SPINE [ZAHAV] (v3 renderFangSpine) ---------------------------------------------------------------
func play_fang_spine(caster: BattleUnit, targets: Array) -> float:
	var t0: BattleUnit = targets[0]
	var t1: BattleUnit = targets[1] if targets.size() > 1 else targets[0]
	var g0 := unit_geom(t0)
	var g1 := unit_geom(t1)
	var pal := palette_for(&"blood", true)
	var same := t0 == t1
	var all_units: Array = [t0] if same else [t0, t1]
	var geoms: Array = [g0, g1]
	var units: Array = [t0, t1]
	return add_effect(DURATIONS[&"fang_spine"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		if qt >= 0.42 and qt <= 1.38:
			var prog := minf(1.0, (qt - 0.42) / 0.62)
			var fade := 1.0 if qt < 1.08 else maxf(0.0, 1.0 - (qt - 1.08) / 0.3)
			var segs := maxi(1, int(floor(prog * 10.0)))
			var k_s: float = (float(g0.k) + float(g1.k)) * 0.5
			for i in segs:
				var p := float(i) / 9.0
				var vx: float
				var vy: float
				if same:
					vx = float(g0.c.x) + (p - 0.5) * 2.0 * 60.0 * k_s
					vy = float(g0.c.y) - sin(p * PI) * 72.0 * k_s
				else:
					vx = lerpf(float(g0.c.x), float(g1.c.x), p)
					vy = lerpf(float(g0.c.y), float(g1.c.y), p) - sin(p * PI) * 72.0 * k_s
				_local(Vector2(vx, vy), k_s)
				draw_sketch_shape(PackedVector2Array([Vector2(-8, -5), Vector2(0, -17), Vector2(8, -5), Vector2(6, 7), Vector2(-6, 7)]),
					f_idx + i * 3, pal, 1.8, FILL_BODY, 2.0, fade)
				_unlocal()
		for hi in 2:
			var age := qt - HIT_SPINE[hi]
			if age < 0.0 or age > 0.88:
				continue
			var gg: Dictionary = geoms[hi]
			var a := maxf(0.0, 1.0 - age / 0.88)
			var open := minf(1.0, age / 0.14)
			_local(gg.c, gg.k)
			var kk := -1.5
			while kk <= 1.5:
				var y0 := kk * 22.0
				for side in [-1, 1]:
					var reach := (56.0 + (2.0 - absf(kk)) * 12.0) * open
					draw_sketch_shape(PackedVector2Array([
						Vector2(side * 6.0, y0 - 5.0), Vector2(side * (reach * 0.65), y0 - 16.0 * open),
						Vector2(side * reach, y0 + 6.0 * open), Vector2(side * (reach * 0.58), y0 - 4.0 * open),
						Vector2(side * 4.0, y0 + 5.0)]), f_idx + int(round(kk * 7.0)) + side * 5 + hi * 13, pal, 2.0, FILL_BODY, 2.0, a)
				kk += 1.0
			for d in 8:
				var ang := (float(d) / 8.0) * TAU + 0.2
				var dist := 16.0 + age * 115.0
				var bx := cos(ang) * dist
				var by := sin(ang) * dist + 70.0 * age * age
				draw_sketch_shape(PackedVector2Array([Vector2(bx - 3.0, by - 3.0), Vector2(bx + 5.0, by), Vector2(bx - 1.0, by + 5.0)]),
					f_idx + d, pal, 1.2, pal.accent, 1.3, a)
			_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			set_darken(0.16)
			var env_by: Array = [0.0, 0.0]
			var inv_by: Array = [0.0, 0.0]
			for hi in 2:
				var age := qt - HIT_SPINE[hi]
				var gg: Dictionary = geoms[hi]
				if age >= 0.0 and age < 0.95:
					var env := 1.0 - age / 0.95
					set_field(StringName("spine%d" % hi), {"mode": 0, "cx": gg.c.x, "cy": gg.c.y, "rx": (76.0 * env + 18.0) * gg.k, "ry": (60.0 * env + 14.0) * gg.k,
						"env": env, "pal": pal, "profile": &"v3"})
				else:
					clear_field(StringName("spine%d" % hi))
				if age >= 0.0 and age < 0.9:
					env_by[hi] = (1.0 - age / 0.9) * 9.0 * float(gg.k)
					inv_by[hi] = 1.0 if age < 0.14 else 0.0
			for hi in 2:
				if env_by[hi] > 0.0 or (same and hi == 0):
					var amp: float = maxf(env_by[0], env_by[1]) if same else env_by[hi]
					var inv: float = maxf(inv_by[0], inv_by[1]) if same else inv_by[hi]
					drive_target_warp(units[hi], amp, inv)
				elif not same:
					drive_target_warp(units[hi], 0.0, 0.0),
		func(_fx: Node2D) -> void: _release_all(all_units))


# ---- 4. VULN PIERCE (v3 renderVulnPierce) ---------------------------------------------------------------------
func play_vuln_pierce(caster: BattleUnit, target: BattleUnit, doubled: bool = true) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var pal := _pb_v3()  # normal: ZERO dourado
	return add_effect(DURATIONS[&"vuln_pierce"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var hit := qt >= HIT_VULN
		var age := maxf(0.0, qt - HIT_VULN)
		_local(c, k)
		if not hit:
			var gg := minf(1.0, qt / 0.45)
			draw_sketch_eye(0.0, 0.0, 26.0 * gg, 12.0 * gg, f_idx, pal, false)
		elif age < 0.72:
			var a := maxf(0.0, 1.0 - age / 0.72)
			draw_sketch_shape(PackedVector2Array([Vector2(-190, -10), Vector2(195, 0), Vector2(-190, 10)]), f_idx, pal, 2.8, FILL_BODY, 2.2, a)
			for i in 10:
				var ang := (float(i) / 10.0) * TAU + 0.3
				var d := 16.0 + age * 150.0
				var sx := cos(ang) * d
				var sy := sin(ang) * d * 0.7
				draw_sketch_shape(PackedVector2Array([Vector2(sx - 6.0, sy - 4.0), Vector2(sx + 7.0, sy), Vector2(sx - 2.0, sy + 6.0)]),
					f_idx + i * 5, pal, 1.8, FILL_BODY, 2.0, a)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var hit := qt >= HIT_VULN
			var age := maxf(0.0, qt - HIT_VULN)
			var env := (qt / HIT_VULN) * 0.45 if not hit else maxf(0.0, 1.0 - age / 0.95)
			set_darken(0.14)
			set_field(&"vuln", {"mode": 0, "cx": c.x, "cy": c.y, "rx": (44.0 + env * 86.0) * k, "ry": (36.0 + env * 66.0) * k,
				"env": env, "pal": pal, "profile": &"v3"})
			drive_target_warp(target, env * 12.0 * k, 1.0 if (hit and age < 0.16) else 0.0),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 5. DARK BREATH v2 (v4 renderDarkBreath) ------------------------------------------------------------------
func play_dark_breath(caster: BattleUnit, targets: Array, dodged_ids: Array = []) -> float:
	var pal := palette_for(&"abyss", false)
	pal["hi"] = PAL_ABYSS_DARK.hi_breath
	var player_cast := caster == null or caster.is_player
	var dir := 1.0 if player_cast else -1.0
	var geoms: Array = []
	var k := 1.0
	var my := 0.0
	for u in targets:
		var gg := unit_geom(u)
		geoms.append(gg)
		k += float(gg.k)
		my += float(gg.c.y)
	k = (k - 1.0) / maxf(1.0, float(targets.size()))
	my = my / maxf(1.0, float(targets.size()))
	# Alvos aliados: o sopro roda na linha dos CARTOES (a boca fica na borda direita, na altura dos cartoes), nunca sobre a
	# figura do inimigo que ataca (ordem do criador).
	var mx := 104.0 if player_cast else 816.0 - 104.0
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 4242
	var streams: Array = []
	for i in 28:
		streams.append({"delay": 0.28 + (float(i) / 28.0) * 0.95, "spread": (sketch_hash(float(i * 19 + 3)) - 0.5) * 0.44,
			"spd": 360.0 + sketch_hash(float(i * 23)) * 260.0, "wf": 0.04 + sketch_hash(float(i * 7)) * 0.05,
			"wa": 8.0 + sketch_hash(float(i * 11)) * 18.0, "life": 0.65 + sketch_hash(float(i * 13)) * 0.55,
			"thick": 1.4 + sketch_hash(float(i * 5)) * 2.2})
	var puffs: Array = []
	for i in 22:
		puffs.append({"delay": 0.30 + (float(i) / 22.0) * 1.05, "spread": (sketch_hash(float(i * 31 + 1)) - 0.5) * 0.42,
			"spd": 290.0 + sketch_hash(float(i * 41)) * 210.0, "base_r": 9.0 + sketch_hash(float(i * 17)) * 14.0,
			"life": 0.7 + sketch_hash(float(i * 29)) * 0.55})
	var open_of := func(t: float) -> float:
		return t / 0.28 if t < 0.28 else (1.0 if t < 1.95 else maxf(0.0, 1.0 - (t - 1.95) / 0.5))
	var jaw_of := func(t: float) -> float:
		var b_age := maxf(0.0, t - BREATH_START)
		var pulse := sin(t * 26.0) * 2.6 if (b_age > 0.0 and t < 1.95) else 0.0
		return 44.0 * k * float(open_of.call(t)) + pulse * k
	return add_effect(DURATIONS[&"dark_breath"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var open: float = open_of.call(t)
		var b_age := maxf(0.0, t - BREATH_START)
		var jaw: float = jaw_of.call(t)
		# 2) alvos atingidos: olho riscado em X (somente quem não desviou)
		for i in targets.size():
			var u: BattleUnit = targets[i]
			if dodged_ids.has(u.id):
				continue
			var gg: Dictionary = geoms[i]
			var hit_t := BREATH_START + absf(float(gg.c.x) - mx) / BREATH_SPEED
			var age := qt - hit_t
			if age >= 0.0 and age < 1.5:
				var fa := maxf(0.0, 1.0 - maxf(0.0, age - 0.8) / 0.7)
				draw_sketch_eye(float(gg.c.x), float(gg.c.y) - 34.0 * float(gg.k), 17.0 * float(gg.k), 7.0 * float(gg.k), f_idx + i * 9, pal, true, false, fa)
		# 3) correntes de ar e nuvens negras, de dentro da garganta
		if b_age > 0.0:
			for si in streams.size():
				var s: Dictionary = streams[si]
				var sa := t - float(s.delay)
				if sa < 0.0 or sa > float(s.life):
					continue
				var kk := sa / float(s.life)
				var a := (kk / 0.15 if kk < 0.15 else 1.0 - (kk - 0.15) / 0.85) * 0.88
				var dist_head := sa * float(s.spd)
				var dist_tail := maxf(0.0, dist_head - (78.0 + kk * 92.0))
				var line := PackedVector2Array()
				for j in 9:
					var d := dist_tail + (dist_head - dist_tail) * (float(j) / 8.0)
					var px: float = mx - 4.0 * dir + cos(float(s.spread)) * d * dir
					var py: float = my + sin(float(s.spread)) * d + sin(d * float(s.wf) - t * 18.0 + float(si)) * float(s.wa) * k * (d / 320.0)
					line.append(Vector2(px, py))
				var col: Color = pal.hi if si % 3 == 0 else pal.accent
				draw_polyline(line, Color(col, a), float(s.thick) * (1.0 - kk * 0.4) * k, false)
			for pi in puffs.size():
				var p: Dictionary = puffs[pi]
				var pa := qt - float(p.delay)
				if pa < 0.0 or pa > float(p.life):
					continue
				var kk := pa / float(p.life)
				var a := (kk / 0.15 if kk < 0.15 else 1.0 - (kk - 0.15) / 0.85) * 0.80
				var d := pa * float(p.spd)
				var px: float = mx + 2.0 * dir + cos(float(p.spread)) * d * dir
				var py: float = my + sin(float(p.spread)) * d + sin(d * 0.04 + float(pi)) * 14.0 * k
				var rad := float(p.base_r) * k * (0.45 + kk * 1.45)
				var pts := PackedVector2Array()
				for v in 9:
					var ang := (float(v) / 9.0) * TAU
					var rr := rad * (0.75 + sketch_hash(float(pi * 13 + v * 5)) * 0.5)
					pts.append(Vector2(px + cos(ang) * rr, py + sin(ang) * rr))
				draw_sketch_shape(pts, f_idx + pi * 3, pal, 2.2, Color("040108"), 1.4, a)
		# 4) maxilares + dentes tortos POR CIMA do sopro
		if open > 0.02:
			var al := minf(1.0, open * 1.2)
			var upper := PackedVector2Array()
			for v in [Vector2(-44, -6), Vector2(-16, -jaw / k - 18), Vector2(34, -jaw / k - 4), Vector2(22, -jaw / k + 16), Vector2(14, -jaw / k + 4),
					Vector2(6, -jaw / k + 18), Vector2(-2, -jaw / k + 5), Vector2(-12, -jaw / k + 14), Vector2(-24, -4)]:
				upper.append(Vector2(mx + v.x * dir * k, my + v.y * k))
			draw_sketch_shape(upper, f_idx + 5, pal, 2.0 * k, FILL_BODY, 2.0, al)
			var lower := PackedVector2Array()
			for v in [Vector2(-44, 6), Vector2(-24, 4), Vector2(-10, jaw / k - 14), Vector2(-2, jaw / k - 5), Vector2(8, jaw / k - 18),
					Vector2(16, jaw / k - 5), Vector2(26, jaw / k - 15), Vector2(32, jaw / k + 6), Vector2(-16, jaw / k + 18)]:
				lower.append(Vector2(mx + v.x * dir * k, my + v.y * k))
			draw_sketch_shape(lower, f_idx + 11, pal, 2.0 * k, FILL_BODY, 2.0, al),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var b_age := maxf(0.0, t - BREATH_START)
			var reach := minf(816.0 - mx + 40.0 if player_cast else mx + 40.0, b_age * BREATH_SPEED) if b_age > 0.0 else 0.0
			var breath_env := minf(1.0, b_age / 0.25) if t < 2.0 else maxf(0.0, 1.0 - (t - 2.0) / 0.75)
			var dark := 0.48 * minf(1.0, t / 0.3) * (1.0 if t < 2.15 else maxf(0.0, 1.0 - (t - 2.15) / 0.75))
			set_darken(dark)
			if b_age > 0.0:
				set_field(&"breath", {"mode": 1, "mouth": Vector2(mx - 6.0 * dir, my), "reach": reach, "dir_x": dir, "env": breath_env * 0.92,
					"pal": pal, "profile": &"v4", "cone_scale": k})
			for i in targets.size():
				var u: BattleUnit = targets[i]
				if dodged_ids.has(u.id):
					continue
				var gg: Dictionary = geoms[i]
				var hit_t := BREATH_START + absf(float(gg.c.x) - mx) / BREATH_SPEED
				var age := qt - hit_t
				var env := 1.0 - age / 1.2 if (age >= 0.0 and age < 1.2) else 0.0
				drive_target_warp(u, env * 11.0 * float(gg.k), 0.0),  # 0 de dano: sem flash de inversão
		func(_fx: Node2D) -> void: _release_all(targets),
		func(_fx: Node2D, t: float, canvas: Node2D) -> void:
			# camada 0: garganta negra funda, ATRÁS do cone de Moiré
			var open: float = open_of.call(t)
			if open <= 0.02:
				return
			var jaw: float = jaw_of.call(t)
			var f_idx := boil_index(t)
			var th := PackedVector2Array()
			for v in [Vector2(-46, -10), Vector2(-18, -jaw / k - 10), Vector2(18, -jaw / k + 6), Vector2(22, 0), Vector2(18, jaw / k - 6),
					Vector2(-18, jaw / k + 10), Vector2(-46, 10)]:
				th.append(Vector2(mx + v.x * dir * k, my + v.y * k))
			canvas.fill_poly(sketchy_pts(th, f_idx, 2.2 * k), Color("020005", minf(1.0, open * 1.2)))
			var hi: Color = pal.hi
			canvas.draw_polyline(_closed(sketchy_pts(th, f_idx, 2.2 * k)), Color(hi, minf(1.0, open * 1.2)), 1.6, false))


# ---- 6. UMBRAL GAZE (v3 renderUmbralGaze) ---------------------------------------------------------------------
func play_umbral_gaze(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var fy: float = float(g.h) * 0.52  # relativo ao centro: os pés do alvo
	var pal := palette_for(&"abyss", false)
	return add_effect(DURATIONS[&"umbral_gaze"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var hit := qt >= HIT_UMBRAL
		var age := maxf(0.0, qt - HIT_UMBRAL)
		var fade := 1.0 if qt < 2.25 else maxf(0.0, 1.0 - (qt - 2.25) / 0.6)
		var gg := minf(1.0, qt / 0.42)
		draw_sketch_eye(c.x, c.y + fy, 76.0 * gg * k, 17.0 * gg * k, f_idx, pal, false, true, fade)
		if hit:
			var r := minf(1.0, age / 0.16)
			_local(Vector2(c.x, c.y + fy), k)
			var i := 0
			for ox in [-48.0, -24.0, 0.0, 24.0, 48.0]:
				var sh := (92.0 + float(i % 2) * 38.0) * r
				var bend := float(i - 2) * -10.0
				draw_sketch_shape(PackedVector2Array([Vector2(ox - 6.0, 0.0), Vector2(ox + bend * 0.5 - 4.0, -sh * 0.55), Vector2(ox + bend, -sh),
					Vector2(ox + bend * 0.5 + 5.0, -sh * 0.55), Vector2(ox + 6.0, 0.0)]), f_idx + i * 7, pal, 2.5, FILL_BODY_DARK, 1.6, fade)
				i += 1
			_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var hit := qt >= HIT_UMBRAL
			var age := maxf(0.0, qt - HIT_UMBRAL)
			var fade := 1.0 if qt < 2.25 else maxf(0.0, 1.0 - (qt - 2.25) / 0.6)
			var env := minf(0.95, qt / 0.45) * fade
			set_darken(0.56 * env)
			set_field(&"umbral", {"mode": 0, "cx": c.x, "cy": c.y + 18.0 * k, "rx": 96.0 * env * k, "ry": 78.0 * env * k, "env": env * 0.92,
				"pal": pal, "profile": &"v3", "dark_bias": true})
			drive_target_warp(target, env * 8.0 * k, 1.0 if (hit and age < 0.12) else 0.0),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 7. IGNOMA (v3 renderIgnoma) ------------------------------------------------------------------------------
func play_ignoma(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var src := _origin_of(caster)
	var pal := palette_for(&"fire", false)
	var arc := 52.0 * k
	var pos_at := func(p: float) -> Vector2:
		return Vector2(src.x + (c.x - src.x) * p, src.y + (c.y - src.y) * p - sin(p * PI) * arc)
	# D-255: com uma pedra, o voo da chama é substituído pelo voo da rocha.
	var stone_impact := HIT_IGNOMA if SkillBook.is_stone_cast() else 0.0
	return add_effect(DURATIONS[&"ignoma"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var hit := qt >= HIT_IGNOMA
		var age := maxf(0.0, qt - HIT_IGNOMA)
		var p := minf(1.0, qt / HIT_IGNOMA)
		if not hit:
			var p2 := maxf(0.0, p - 0.12)
			var tp: Vector2 = pos_at.call(p2)
			var bp: Vector2 = pos_at.call(p)
			draw_sketch_flame(tp.x, tp.y, 0.55 * k, f_idx + 5, pal, pal.deep, 0.55)
			draw_sketch_flame(bp.x, bp.y, 1.0 * k, f_idx, pal, pal.deep, 0.96)
		elif age < 0.95:
			var kk := age / 0.95
			var a := 1.0 - kk
			draw_sketch_flame(c.x, c.y + (12.0 - kk * 24.0) * k, (1.45 + kk * 0.7) * k, f_idx, pal, pal.deep, a)
			draw_sketch_flame(c.x - (36.0 + kk * 24.0) * k, c.y + (18.0 - kk * 14.0) * k, 0.85 * k, f_idx + 7, pal, pal.deep, a)
			draw_sketch_flame(c.x + (36.0 + kk * 24.0) * k, c.y + (18.0 - kk * 14.0) * k, 0.85 * k, f_idx + 13, pal, pal.deep, a),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var hit := qt >= HIT_IGNOMA
			var age := maxf(0.0, qt - HIT_IGNOMA)
			var env := 0.55 if not hit else maxf(0.0, 1.0 - age / 0.95)
			var p := minf(1.0, qt / HIT_IGNOMA)
			var bp: Vector2 = pos_at.call(p) if not hit else c
			set_darken(env * 0.22 if hit else 0.1)
			set_field(&"ignoma", {"mode": 0, "cx": bp.x, "cy": bp.y, "rx": (44.0 if not hit else 44.0 + (1.0 - env) * 96.0) * k,
				"ry": (38.0 if not hit else 38.0 + (1.0 - env) * 78.0) * k, "env": env, "pal": pal, "profile": &"v3"})
			drive_target_warp(target, (env * 10.0 * k) if hit else 0.0, 1.0 if (hit and age < 0.14) else 0.0),
		func(_fx: Node2D) -> void: _release_all([target]),
		Callable(), Callable(), Callable(), Rect2(), stone_impact)


# ---- 8. IGNOMA ESH [ZAHAV] (v4 renderIgnomaEsh) ---------------------------------------------------------------
func play_ignoma_esh(caster: BattleUnit, targets: Array) -> float:
	var t0: BattleUnit = targets[0]
	var t1: BattleUnit = targets[1] if targets.size() > 1 else targets[0]
	var units: Array = [t0, t1]
	var geoms: Array = [unit_geom(t0), unit_geom(t1)]
	var src := _origin_of(caster)
	var pal := palette_for(&"fire", true)
	var rng_e := RandomNumberGenerator.new()
	rng_e.seed = 7788
	var starts: Array[float] = [0.08, 0.44]
	var arcs: Array[float] = [52.0, 82.0]
	var bursts: Array = []
	for oi in 2:
		var burst: Array = []
		for i in 38:
			var a := (float(i) / 38.0) * TAU + (rng_e.randf() - 0.5) * 0.2
			var sp := 68.0 + rng_e.randf() * 185.0
			burst.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 22.0, "ch": ("אש".substr(i % 2, 1)) if i % 3 == 0 else HEBREW_ALPHABET.substr(rng_e.randi_range(0, HEBREW_ALPHABET.length() - 1), 1),
				"sz": 12.0 + rng_e.randf() * 11.0, "ci": i % 3, "life": 0.54 + rng_e.randf() * 0.48})
		bursts.append(burst)
	var pos_at := func(oi: int, p: float) -> Vector2:
		var gg: Dictionary = geoms[oi]
		var k: float = gg.k
		return Vector2(src.x + (float(gg.c.x) - src.x) * p, src.y + (float(gg.c.y) - src.y) * p - sin(p * PI) * arcs[oi] * k)
	return add_effect(DURATIONS[&"ignoma_esh"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		for oi in 2:
			var gg: Dictionary = geoms[oi]
			var k: float = gg.k
			if qt >= starts[oi] and qt < HIT_ESH[oi]:
				var p := (qt - starts[oi]) / (HIT_ESH[oi] - starts[oi])
				var bp: Vector2 = pos_at.call(oi, p)
				draw_sketch_flame(bp.x, bp.y, 0.95 * k, f_idx + oi * 5, pal, pal.deep, 1.0, &"v4")
				draw_hebrew_tri_word("אש", Vector2(bp.x, bp.y + 4.0 * k), int(round(18.0 * k)), 0.95)
			elif t >= HIT_ESH[oi]:
				var age := t - HIT_ESH[oi]
				var c: Vector2 = gg.c
				if age < 0.55:
					draw_sketch_flame(c.x, c.y + (8.0 - age * 24.0) * k, (1.35 + age * 1.1) * k, f_idx + oi * 7, pal, Color(0, 0, 0, 0), maxf(0.0, 1.0 - age / 0.55), &"v4")
				for b in bursts[oi]:
					if age > float(b.life):
						continue
					var a := maxf(0.0, 1.0 - age / float(b.life))
					var col: Color = FIRE_HEBREW[int(b.ci)]
					var ks := sqrt(k)
					var pos := Vector2(c.x + float(b.vx) * age * ks, c.y + float(b.vy) * age * ks + 85.0 * age * age * ks)
					var stage_d := Rect2(stage_rect().position * DESIGN_SCALE, stage_rect().size * DESIGN_SCALE).grow(-14.0)
					if not stage_d.has_point(pos):
						continue  # as letras nunca cobrem o HUD superior, o Battle Log nem os cartoes (D-125)
					draw_string(font, pos, str(b.ch), HORIZONTAL_ALIGNMENT_CENTER, -1, int(float(b.sz) * ks), Color(col, a))
				if age < 0.95:
					draw_hebrew_tri_word("אש", Vector2(c.x, c.y - (26.0 + age * 20.0) * k), int(round(32.0 * k)), 1.0 - age / 0.95),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			set_darken(0.22)
			var warp_amp: Array = [0.0, 0.0]
			var warp_inv: Array = [0.0, 0.0]
			for oi in 2:
				var gg: Dictionary = geoms[oi]
				var k: float = gg.k
				var key := StringName("esh%d" % oi)
				if qt >= starts[oi] and qt < HIT_ESH[oi]:
					var p := (qt - starts[oi]) / (HIT_ESH[oi] - starts[oi])
					var bp: Vector2 = pos_at.call(oi, p)  # o Moiré segue EXATAMENTE o arco da própria bola (52 / 82)
					set_field(key, {"mode": 0, "cx": bp.x, "cy": bp.y, "rx": 42.0 * k, "ry": 36.0 * k, "env": 0.55, "pal": pal, "profile": &"v4"})
				elif qt >= HIT_ESH[oi] and qt - HIT_ESH[oi] < 0.95:
					var env := 1.0 - (qt - HIT_ESH[oi]) / 0.95
					set_field(key, {"mode": 0, "cx": gg.c.x, "cy": gg.c.y, "rx": (46.0 + (1.0 - env) * 88.0) * k, "ry": (40.0 + (1.0 - env) * 74.0) * k,
						"env": env, "pal": pal, "profile": &"v4"})
				else:
					clear_field(key)
				var age := qt - HIT_ESH[oi]
				if age >= 0.0 and age < 0.9:
					warp_amp[oi] = (1.0 - age / 0.9) * 9.0 * k
					warp_inv[oi] = 1.0 if age < 0.14 else 0.0
			for oi in 2:
				if units[0] == units[1] and oi == 1:
					continue
				var amp: float = maxf(warp_amp[0], warp_amp[1]) if units[0] == units[1] else warp_amp[oi]
				var inv: float = maxf(warp_inv[0], warp_inv[1]) if units[0] == units[1] else warp_inv[oi]
				drive_target_warp(units[oi], amp, inv),
		func(_fx: Node2D) -> void: _release_all(units))


# ====================================================================================================================
# D-131 (criador 2026-11-27): Lote 2 — Stone Crush, Energy Blow, Drain Claw, Vital Claws [ZAHAV], Weaken, Weakenen [ZAHAV]
# e Mark of Sun. Porte 1:1 de docs/vfx_refs/d131/d131_skills_vfx_canon.html (README: tempos, camadas, paletas). O alvo é
# sempre o referencial local (centro `c`, escala `k`): num inimigo é a figura; num aliado é o CARTÃO, com o MESMO k.
# Em aliados o Moiré é "livre" (pode passar do palco, HTML `allowOverCards`) e a marca persistente de Mark of Sun nunca
# invade o Battle Log (`min_y`).
# ====================================================================================================================

const HIT_STONE := 0.62
const HIT_ENERGY := 0.56
const HIT_DRAIN := 0.36
const HIT_VITAL_CLAWS: Array[float] = [0.34, 0.48]
const HIT_VITAL := 0.48              # a mecânica fecha com a 2ª garra (o número aparece nesse instante)
const HIT_WEAKEN := 0.58
const HIT_WEAKENEN: Array[float] = [0.78, 0.90]
const HIT_SUN := 0.65                # a marca acende
const SUN_TRIGGER_DUR := 0.48
const INK_DEEP := Color("050208")
const EN_PAL := {"accent": Color("2c5078"), "hi": Color("9fc9ec")}
const EN_DROP_PAL := {"accent": Color("2b669e"), "hi": Color("ffd84a")}

## id da unidade -> intensidade (0..1) do pulso do sol enquanto o clarão de um golpe dura.
var _sun_pulse: Dictionary = {}


# ---- primitivas novas (porte de drawSketchLine / drawSketchOrb / drawSingleImpaleClaw / drawSolarHitFlare) -------

## drawSketchLine: traço aberto sujo (um só traço de `col`).
func draw_sketch_line(pts: PackedVector2Array, f_idx: int, col: Color, line_w: float = 2.0, jitter: float = 2.0, alpha: float = 1.0) -> void:
	if pts.size() < 2:
		return
	draw_polyline(sketchy_pts(pts, f_idx, jitter), Color(col, col.a * alpha), line_w, false)


## drawSketchOrb: esfera rabiscada (2 anéis tortos girando em sentidos opostos + núcleo escuro).
func _draw_sketch_orb(center: Vector2, radius: float, f_idx: int, pal: Dictionary, alpha: float = 1.0) -> void:
	for kk in [1, 0]:
		var rr: float = radius * (0.62 + float(kk) * 0.38)
		var pts := PackedVector2Array()
		for i in 14:
			var a := (float(i) / 14.0) * TAU + float(f_idx) * (0.18 if kk == 1 else -0.16)
			var wob := 1.0 + (sketch_hash(float(f_idx * 17 + i * 11 + kk * 53)) - 0.5) * 0.24
			pts.append(center + Vector2(cos(a), sin(a)) * rr * wob)
		var fill_col: Color = pal.deep if kk == 0 else Color(0, 0, 0, 0)
		draw_sketch_shape(pts, f_idx + kk * 23, pal, 2.0 + float(kk) * 0.6, fill_col, 2.3 if kk == 1 else 1.6, alpha)
	var core := PackedVector2Array()
	for i in 9:
		var a2 := (float(i) / 9.0) * TAU
		core.append(center + Vector2(cos(a2), sin(a2)) * radius * 0.32)
	_fill_poly(sketchy_pts(core, f_idx + 91, 1.2), Color(FILL_BODY_DARK, alpha))


## drawSingleImpaleClaw: UMA garra afiada com a ponta em `tip` (px de design absolutos), `angle` e comprimento `length`
## (unidades locais, escaladas por `k`). Desenha no próprio transform (rotação) e devolve ao de design.
func _draw_single_impale_claw(tip: Vector2, angle: float, length: float, k: float, f_idx: int, pal: Dictionary, alpha: float = 1.0) -> void:
	if alpha <= 0.01:
		return
	var claw := PackedVector2Array([
		Vector2(0, 0), Vector2(-length * 0.28, -length * 0.14), Vector2(-length * 0.65, -length * 0.18), Vector2(-length, -length * 0.08),
		Vector2(-length * 0.92, length * 0.12), Vector2(-length * 0.52, length * 0.06), Vector2(-length * 0.22, length * 0.04)])
	draw_set_transform(tip / DESIGN_SCALE, angle, Vector2(k, k) / DESIGN_SCALE)
	draw_sketch_shape(claw, f_idx, pal, 1.9, FILL_BODY, 2.2, alpha)
	_unlocal()


## drawSolarHitFlare: anel solar rabiscado + estrela de 8 raios finos + núcleo breve de clarão osso-quente. SEM triângulos,
## SEM cone trapezoide. `min_y` (design) segura os pontos acima do limite (aliado: logo abaixo do Battle Log).
func _draw_solar_hit_flare(center: Vector2, trig_prog: float, trig_env: float, f_idx: int, pal: Dictionary, min_y: float, ally_mode: bool, k: float = 1.0) -> void:
	if trig_env <= 0.02:
		return
	var ring_r := (14.0 + trig_prog * 56.0) * k
	var ring := PackedVector2Array()
	for i in 14:
		var a := (float(i) / 14.0) * TAU + float(f_idx) * 0.14
		ring.append(Vector2(center.x + cos(a) * ring_r, maxf(min_y, center.y + sin(a) * ring_r * (0.56 if ally_mode else 0.88))))
	draw_sketch_shape(ring, f_idx + 17, pal, 2.4, Color(0, 0, 0, 0), 2.2, trig_env)
	var main_len := (30.0 + (1.0 - trig_prog) * 44.0) * k
	var diag_len := main_len * 0.58
	for i in 8:
		var a2 := (float(i) / 8.0) * TAU + (0.0 if i % 2 == 0 else 0.08)
		var len := main_len if i % 2 == 0 else diag_len
		var ry_scale := 0.58 if ally_mode else 0.95
		var p1 := Vector2(center.x + cos(a2) * 6.0 * k, maxf(min_y, center.y + sin(a2) * 6.0 * ry_scale * k))
		var p2 := Vector2(center.x + cos(a2) * len, maxf(min_y, center.y + sin(a2) * len * ry_scale))
		draw_sketch_line(PackedVector2Array([p1, p2]), f_idx + i * 9, pal.hi, 2.6 if i % 2 == 0 else 1.6, 1.8, trig_env)
		draw_sketch_line(PackedVector2Array([p1, p2]), f_idx + i * 9 + 41, pal.accent, 1.2, 2.2, trig_env)
	if trig_prog < 0.42:
		var core_r := (1.0 - trig_prog / 0.42) * 18.0 * k
		var core := PackedVector2Array()
		for i in 10:
			var a3 := (float(i) / 10.0) * TAU
			core.append(Vector2(center.x + cos(a3) * core_r, maxf(min_y, center.y + sin(a3) * core_r * (0.7 if ally_mode else 1.0))))
		var hi: Color = pal.hi
		_fill_poly(sketchy_pts(core, f_idx + 61, 1.6), Color(hi, hi.a * trig_env))


## Olho de Energy Blow (a íris escura `#261838` do HTML D-131; a claro é `#b8abc9`).
func _draw_eye_d131(cx: float, cy: float, rx: float, ry: float, f_idx: int, pal: Dictionary, dark_iris: bool, alpha: float = 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		var a := (float(i) / 12.0) * TAU
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	draw_sketch_shape(pts, f_idx, pal, 1.4, Color("261838") if dark_iris else Color("b8abc9"), 2.0, alpha)
	var pupil := Vector2(cx + (sketch_hash(float(f_idx * 13 + 5)) - 0.5) * rx * 0.35, cy + (sketch_hash(float(f_idx * 19 + 9)) - 0.5) * ry * 0.25)
	var pr := maxf(2.5, minf(rx, ry) * 0.42)
	var pp := PackedVector2Array()
	for i in 8:
		var a2 := (float(i) / 8.0) * TAU
		pp.append(pupil + Vector2(cos(a2), sin(a2)) * pr)
	_fill_poly(sketchy_pts(pp, f_idx + 5, 0.9), Color(FILL_BODY_DARK, alpha))


## Gota (losango) de Drain Claw / Vital Claws que sobe do alvo ao conjurador.
func _draw_drop(p: Vector2, sz: float, f_idx: int, pal: Dictionary, fill_col: Color, diamond_en: bool = false) -> void:
	var pts: PackedVector2Array
	if diamond_en:
		pts = PackedVector2Array([Vector2(p.x, p.y - sz * 1.2), Vector2(p.x + sz, p.y), Vector2(p.x, p.y + sz * 1.2), Vector2(p.x - sz, p.y)])
	else:
		pts = PackedVector2Array([Vector2(p.x + sz * 1.3, p.y), Vector2(p.x, p.y - sz), Vector2(p.x - sz * 1.1, p.y), Vector2(p.x, p.y + sz)])
	draw_sketch_shape(pts, f_idx, pal, 1.1, fill_col, 1.5)


## Seta descendente de Weaken / Weakenen: haste (traço) + ponta em V.
func _draw_weak_arrow(ax: float, ay: float, ln: float, f_idx: int, hi_col: Color, accent: Color, big: bool, alpha: float) -> void:
	draw_sketch_line(PackedVector2Array([Vector2(ax, ay - ln), Vector2(ax, ay)]), f_idx, hi_col, 2.0 if big else 1.9, 1.4 if big else 1.3, alpha)
	var wing := 5.0 if big else 4.5
	var up := 6.0 if big else 5.5
	draw_sketch_line(PackedVector2Array([Vector2(ax - wing, ay - up), Vector2(ax, ay), Vector2(ax + wing, ay - up)]), f_idx + 3, accent, 1.8, 1.1 if big else 1.0, alpha)


# ---- 1. STONE CRUSH (renderStoneCrush) -----------------------------------------------------------------------------
func play_stone_crush(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var cv := (_origin_of(caster) - c) / k
	var pal := palette_for(&"stone", false)
	var arc := 85.0 if ally else 118.0
	var floor_y := 26.0 if ally else 52.0
	var debris: Array = []
	for i in 14:
		var a := -PI * 0.92 + (float(i) / 13.0) * PI * 0.84 + (sketch_hash(float(i * 17)) - 0.5) * 0.18
		var sp := 110.0 + sketch_hash(float(i * 31)) * 195.0
		debris.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 45.0, "r": 5.0 + sketch_hash(float(i * 19)) * 10.0,
			"rot": sketch_hash(float(i * 13)) * TAU, "vr": (sketch_hash(float(i * 23)) - 0.5) * 8.0})
	var cracks: Array = []
	for i in 7:
		cracks.append({"a": (float(i) / 7.0) * TAU + sketch_hash(float(i * 11)) * 0.4, "len": 38.0 + sketch_hash(float(i * 29)) * 56.0})
	return add_effect(DURATIONS[&"stone_crush"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post := maxf(0.0, t - HIT_STONE)
		var impact_env := maxf(0.0, 1.0 - post / 1.15) if post > 0.0 else 0.0
		_local(c, k)
		if post > 0.0 and impact_env > 0.05:
			var grow := minf(1.0, post / 0.18)
			var gy := 18.0 if ally else floor_y
			for idx in cracks.size():
				var cr: Dictionary = cracks[idx]
				var m := Vector2(cos(cr.a) * cr.len * 0.5 * grow, gy + sin(cr.a) * cr.len * 0.2 * grow)
				var e := Vector2(cos(cr.a) * cr.len * grow, gy + sin(cr.a) * cr.len * 0.32 * grow)
				var line := PackedVector2Array([Vector2(0, gy), m, e])
				var al := minf(1.0, impact_env * 1.4)
				draw_sketch_line(line, f_idx + idx * 7, INK_DEEP, 4.5, 1.8, al)
				draw_sketch_line(line, f_idx + idx * 7 + 3, pal.hi, 1.4, 1.5, al)
		if t < HIT_STONE + 0.14:
			var p := minf(1.0, t / HIT_STONE)
			var ease := p * p * (1.25 - 0.25 * p)
			var e1 := minf(1.0, ease)
			var b := Vector2(cv.x * (1.0 - e1), cv.y + (-6.0 - cv.y) * e1 - sin(p * PI) * arc)
			var rscale := 0.65 + p * 0.55
			var rot := t * 5.2
			var boulder := PackedVector2Array()
			for i in 13:
				var ang := (float(i) / 13.0) * TAU + rot
				var rad := (26.0 + sketch_hash(float(i * 19 + 3)) * 15.0) * rscale
				boulder.append(Vector2(b.x + cos(ang) * rad, b.y + sin(ang) * rad * 0.88))
			draw_sketch_shape(boulder, f_idx, pal, 3.0, FILL_BODY, 2.6)
			draw_sketch_line(PackedVector2Array([boulder[1], b, boulder[7]]), f_idx + 5, pal.accent, 1.8, 1.6)
			draw_sketch_line(PackedVector2Array([boulder[4], b + Vector2(4, -2), boulder[10]]), f_idx + 9, pal.hi, 1.2, 1.4)
		if post > 0.0 and post < 1.35:
			var da := maxf(0.0, 1.0 - post / 1.35)
			for idx in debris.size():
				var d: Dictionary = debris[idx]
				var dx: float = d.vx * post
				var dy: float = d.vy * post + 0.5 * 520.0 * post * post
				if dy > floor_y:
					dy = floor_y - absf(dy - floor_y) * 0.32
				var ang2: float = d.rot + d.vr * post
				var poly := PackedVector2Array()
				for kk in 5:
					var a2 := ang2 + (float(kk) / 5.0) * TAU
					var r: float = d.r * (0.7 + sketch_hash(float(idx * 7 + kk * 13)) * 0.55)
					poly.append(Vector2(dx + cos(a2) * r, dy + sin(a2) * r))
				draw_sketch_shape(poly, f_idx + idx * 5, pal, 1.4, FILL_BODY, 1.6, da)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - HIT_STONE)
			var impact_env := maxf(0.0, 1.0 - post / 1.15) if post > 0.0 else 0.0
			if post > 0.0:
				set_field(&"stone", {"mode": 0, "cx": c.x, "cy": c.y + (0.0 if ally else 22.0 * k), "rx": 132.0 * k, "ry": 68.0 * k,
					"env": impact_env * 0.95, "pal": pal, "profile": &"v4", "free": ally})
			else:
				var p := minf(1.0, t / HIT_STONE)
				var bp := Vector2(cv.x * (1.0 - p), cv.y + (-8.0 - cv.y) * p - sin(p * PI) * arc)
				set_field(&"stone", {"mode": 0, "cx": c.x + bp.x * k, "cy": c.y + bp.y * k, "rx": 54.0 * k, "ry": 48.0 * k,
					"env": 0.55, "pal": pal, "profile": &"v4", "free": ally})
			drive_target_warp(target, impact_env * 13.0 * k, 1.0 if (post > 0.0 and post < 0.16) else 0.0)
			set_darken(impact_env * 0.24)
			if post > 0.0 and post < 0.42:
				camera_shake((1.0 - post / 0.42) * 11.0, 0.06),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 2. ENERGY BLOW (renderEnergyBlow) -----------------------------------------------------------------------------
func play_energy_blow(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var cv := (_origin_of(caster) - c) / k
	var pal := palette_for(&"energy", false)
	var strands: Array = []
	for i in 16:
		strands.append({"delay": 0.64 + (float(i) / 16.0) * 0.48, "arc": (sketch_hash(float(i * 19)) - 0.5) * 110.0,
			"ox": (sketch_hash(float(i * 7)) - 0.5) * 40.0, "oy": (sketch_hash(float(i * 13)) - 0.5) * 52.0, "life": 0.72 + sketch_hash(float(i * 29)) * 0.32})
	return add_effect(DURATIONS[&"energy_blow"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post := maxf(0.0, t - HIT_ENERGY)
		var charge_env := t / HIT_ENERGY if t < HIT_ENERGY else 0.0
		_local(c, k)
		if t < HIT_ENERGY:
			var s := 1.0 - charge_env * 0.35
			_draw_eye_d131(0.0, -4.0, 30.0 * s, 16.0 * s, f_idx, pal, true)
			for i in 8:
				var a := (float(i) / 8.0) * TAU + t * 2.2
				var r1 := 92.0 * (1.0 - charge_env * 0.75) + 16.0
				var r2 := r1 + 24.0
				draw_sketch_line(PackedVector2Array([Vector2(cos(a) * r1, sin(a) * r1), Vector2(cos(a) * r2, sin(a) * r2)]), f_idx + i * 5, pal.hi, 1.8, 1.6)
		if post > 0.0 and post < 0.72:
			var p := post / 0.72
			var b_scale := 0.45 + p * 1.15
			var burst := PackedVector2Array()
			for i in 24:
				var a2 := (float(i) / 24.0) * TAU + float(f_idx) * 0.06
				var rad := (58.0 + sketch_hash(float(i * 19)) * 32.0 if i % 2 == 0 else 22.0 + sketch_hash(float(i * 7)) * 10.0) * b_scale
				burst.append(Vector2(cos(a2) * rad, sin(a2) * rad * 0.85))
			draw_sketch_shape(burst, f_idx, pal, 3.4, FILL_BODY if p < 0.35 else Color(0, 0, 0, 0), 2.5, maxf(0.0, 1.0 - p))
		if post > 0.08:
			for idx in strands.size():
				var st: Dictionary = strands[idx]
				var lt: float = t - st.delay
				if lt < 0.0 or lt > st.life:
					continue
				var u: float = lt / st.life
				var sx: float = st.ox
				var sy: float = st.oy
				var pts := PackedVector2Array()
				for kk in 6:
					var ku := clampf(u - 0.24 + (float(kk) / 5.0) * 0.30, 0.0, 1.0)
					pts.append(Vector2(sx + (cv.x - sx) * ku, sy + (cv.y - sy) * ku + sin(ku * PI) * st.arc))
				var al := sin(u * PI)
				draw_sketch_line(pts, f_idx + idx * 7, EN_PAL.hi, 2.2, 2.0, al)
				draw_sketch_line(pts, f_idx + idx * 7 + 31, EN_PAL.accent, 1.3, 2.6, al)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - HIT_ENERGY)
			var charge_env := t / HIT_ENERGY if t < HIT_ENERGY else 0.0
			var blast_env := maxf(0.0, 1.0 - post / 1.25) if post > 0.0 else 0.0
			if t < HIT_ENERGY:
				var r := (110.0 * (1.0 - charge_env * 0.72) + 18.0) * k
				set_field(&"energy", {"mode": 0, "cx": c.x, "cy": c.y, "rx": r, "ry": r * 0.85, "env": 0.85, "pal": pal, "profile": &"v3", "dark_bias": true, "free": ally})
			else:
				set_field(&"energy", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 122.0 * (0.7 + (1.0 - blast_env) * 0.4) * k, "ry": 96.0 * k,
					"env": blast_env, "pal": pal, "profile": &"v3", "dark_bias": true, "free": ally})
			drive_target_warp(target, (charge_env * 5.0 if t < HIT_ENERGY else blast_env * 12.0) * k, 1.0 if (post > 0.0 and post < 0.15) else 0.0)
			set_darken(maxf(charge_env * 0.34, blast_env * 0.40))
			if post > 0.0 and post < 0.36:
				camera_shake((1.0 - post / 0.36) * 9.0, 0.06),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 3. DRAIN CLAW / 3Z. VITAL CLAWS -------------------------------------------------------------------------------
func play_drain_claw(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var cv := (_origin_of(caster) - c) / k
	var pal := palette_for(&"blood", false)
	var drops: Array = []
	for i in 6:
		drops.append({"delay": 0.44 + float(i) * 0.12, "arc": -20.0 - sketch_hash(float(i * 19)) * 34.0, "sz": 4.5 + sketch_hash(float(i * 13)) * 3.0, "life": 0.58})
	return add_effect(DURATIONS[&"drain_claw"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post := maxf(0.0, t - HIT_DRAIN)
		if t < 1.38:
			var tip: Vector2
			var alpha := 1.0
			if t < HIT_DRAIN:
				var p := t / HIT_DRAIN
				var ease := p * p
				tip = Vector2(-105.0 * (1.0 - ease), 42.0 * (1.0 - ease))
			elif t < 1.05:
				tip = Vector2((sketch_hash(float(f_idx * 11)) - 0.5) * 3.0, (sketch_hash(float(f_idx * 17)) - 0.5) * 3.0)
			else:
				var out := (t - 1.05) / 0.33
				tip = Vector2(-out * 75.0, out * 30.0)
				alpha = maxf(0.0, 1.0 - out)
			_draw_single_impale_claw(c + tip * k, -0.36, 86.0, k, f_idx, pal, alpha)
		if post > 0.05:
			_local(c, k)
			for idx in drops.size():
				var d: Dictionary = drops[idx]
				var lt: float = t - d.delay
				if lt < 0.0 or lt > d.life:
					continue
				var u: float = lt / d.life
				var p2 := Vector2(cv.x * u, cv.y * u + sin(u * PI) * d.arc)
				_draw_drop(p2, d.sz, f_idx + idx * 7, pal, pal.accent)
			_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - HIT_DRAIN)
			var env := maxf(0.0, 1.0 - maxf(0.0, post - 0.95) / 0.72) if post > 0.0 else 0.0
			if post > 0.0:
				set_field(&"drain", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 70.0 * k, "ry": 56.0 * k, "env": env * 0.80, "pal": pal, "profile": &"v4", "free": target.is_player})
			drive_target_warp(target, env * 7.5 * k, 1.0 if (post > 0.0 and post < 0.12) else 0.0)
			set_darken(env * 0.16)
			if post > 0.0 and post < 0.28:
				camera_shake((1.0 - post / 0.28) * 6.5, 0.06),
		func(_fx: Node2D) -> void: _release_all([target]))


func play_vital_claws(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var cv := (_origin_of(caster) - c) / k
	var pal := palette_for(&"blood", true)
	var hp_drops: Array = []
	for i in 6:
		hp_drops.append({"delay": 0.54 + float(i) * 0.12, "arc": -22.0 - sketch_hash(float(i * 19)) * 38.0, "sz": 4.5 + sketch_hash(float(i * 13)) * 3.0, "life": 0.60})
	var en_drops: Array = []
	for i in 5:
		en_drops.append({"delay": 0.60 + float(i) * 0.13, "arc": 22.0 + sketch_hash(float(i * 29)) * 36.0, "sz": 4.0 + sketch_hash(float(i * 7)) * 2.5, "life": 0.60})
	return add_effect(DURATIONS[&"vital_claws"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post2 := maxf(0.0, t - HIT_VITAL_CLAWS[1])
		if t < 1.50:
			var tip1: Vector2
			var a1 := 1.0
			if t < HIT_VITAL_CLAWS[0]:
				var p := t / HIT_VITAL_CLAWS[0]
				var e := p * p
				tip1 = Vector2(-10.0 - 95.0 * (1.0 - e), 38.0 * (1.0 - e))
			elif t < 1.16:
				tip1 = Vector2(-10.0 + (sketch_hash(float(f_idx * 11)) - 0.5) * 3.0, 0.0)
			else:
				var out := (t - 1.16) / 0.34
				tip1 = Vector2(-10.0 - out * 72.0, out * 28.0)
				a1 = maxf(0.0, 1.0 - out)
			_draw_single_impale_claw(c + tip1 * k, -0.34, 92.0, k, f_idx, pal, a1)
		if t > 0.12 and t < 1.56:
			var tip2: Vector2
			var a2 := 1.0
			if t < HIT_VITAL_CLAWS[1]:
				var p2 := (t - 0.12) / (HIT_VITAL_CLAWS[1] - 0.12)
				var e2 := p2 * p2
				tip2 = Vector2(10.0 + 95.0 * (1.0 - e2), -34.0 * (1.0 - e2))
			elif t < 1.22:
				tip2 = Vector2(10.0 + (sketch_hash(float(f_idx * 19)) - 0.5) * 3.0, 0.0)
			else:
				var out2 := (t - 1.22) / 0.34
				tip2 = Vector2(10.0 + out2 * 72.0, -out2 * 28.0)
				a2 = maxf(0.0, 1.0 - out2)
			_draw_single_impale_claw(c + tip2 * k, PI - 0.34, 92.0, k, f_idx + 37, pal, a2)
		if post2 > 0.04:
			_local(c, k)
			for idx in hp_drops.size():
				var d: Dictionary = hp_drops[idx]
				var lt: float = t - d.delay
				if lt < 0.0 or lt > d.life:
					continue
				var u: float = lt / d.life
				_draw_drop(Vector2(cv.x * u, cv.y * u + sin(u * PI) * d.arc), d.sz, f_idx + idx * 7, pal, Color("a81c2e"))
			for idx in en_drops.size():
				var d2: Dictionary = en_drops[idx]
				var lt2: float = t - d2.delay
				if lt2 < 0.0 or lt2 > d2.life:
					continue
				var u2: float = lt2 / d2.life
				_draw_drop(Vector2(cv.x * u2, cv.y * u2 + sin(u2 * PI) * d2.arc), d2.sz, f_idx + idx * 11, EN_DROP_PAL, Color("5d98c9"), true)
			_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post1 := maxf(0.0, t - HIT_VITAL_CLAWS[0])
			var post2 := maxf(0.0, t - HIT_VITAL_CLAWS[1])
			var env := maxf(0.0, 1.0 - maxf(0.0, post1 - 1.05) / 0.75) if post1 > 0.0 else 0.0
			var inv := (post1 > 0.0 and post1 < 0.08) or (post2 > 0.0 and post2 < 0.12)
			if post1 > 0.0:
				set_field(&"vital", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 82.0 * k, "ry": 66.0 * k, "env": env * 0.86, "pal": pal, "profile": &"v4", "free": target.is_player})
			drive_target_warp(target, env * 9.5 * k, 1.0 if inv else 0.0)
			set_darken(0.20 * (1.0 if t < 1.9 else maxf(0.0, 1.0 - (t - 1.9) / 0.5)))
			if post1 > 0.0 and post1 < 0.42:
				camera_shake((1.0 - post1 / 0.42) * 8.0, 0.06),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 4. WEAKEN / 4Z. WEAKENEN ----------------------------------------------------------------------------------------
func _weak_arrows() -> Array:
	var out: Array = []
	for i in 7:
		out.append({"ox": (sketch_hash(float(i * 17)) - 0.5) * 66.0, "delay": (float(i) / 7.0) * 0.55, "spd": 44.0 + sketch_hash(float(i * 29)) * 32.0, "len": 13.0 + sketch_hash(float(i * 11)) * 11.0})
	return out


func play_weaken(caster: BattleUnit, target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var cv := (_origin_of(caster) - c) / k
	var pal := palette_for(&"blue", false)
	var arrows := _weak_arrows()
	return add_effect(DURATIONS[&"weaken"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post := maxf(0.0, t - HIT_WEAKEN)
		var env := maxf(0.0, 1.0 - maxf(0.0, post - 1.0) / 0.78) if post > 0.0 else 0.0
		_local(c, k)
		if t < HIT_WEAKEN + 0.16:
			var p := minf(1.0, t / HIT_WEAKEN)
			var o := Vector2(cv.x * (1.0 - p), cv.y * (1.0 - p) - sin(p * PI) * 44.0)
			var r := 22.0 + sin(t * 16.0) * 2.5 if t < HIT_WEAKEN else 22.0 * (1.0 + ((t - HIT_WEAKEN) / 0.16) * 1.4)
			_draw_sketch_orb(o, r, f_idx, pal, 1.0 if t < HIT_WEAKEN else maxf(0.0, 1.0 - (t - HIT_WEAKEN) / 0.16))
		if post > 0.04 and env > 0.05:
			for idx in arrows.size():
				var ar: Dictionary = arrows[idx]
				var lt := fmod(post + ar.delay, 0.85)
				_draw_weak_arrow(ar.ox, -42.0 + lt * ar.spd * 1.5, ar.len, f_idx + idx * 7, pal.hi, pal.accent, true, minf(1.0, env * 1.25))
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - HIT_WEAKEN)
			var env := maxf(0.0, 1.0 - maxf(0.0, post - 1.0) / 0.78) if post > 0.0 else 0.0
			if t < HIT_WEAKEN:
				var p := t / HIT_WEAKEN
				set_field(&"weaken", {"mode": 0, "cx": c.x + cv.x * (1.0 - p) * k, "cy": c.y + (cv.y * (1.0 - p) - sin(p * PI) * 44.0) * k,
					"rx": 46.0 * k, "ry": 46.0 * k, "env": 0.75, "pal": pal, "profile": &"v4", "free": target.is_player})
			else:
				set_field(&"weaken", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 92.0 * k, "ry": 84.0 * k, "env": env * 0.90, "pal": pal, "profile": &"v4", "free": target.is_player})
			drive_target_warp(target, env * 7.5 * k, 0.0)
			set_darken(env * 0.24),
		func(_fx: Node2D) -> void: _release_all([target]))


func play_weakenen(caster: BattleUnit, victims: Array) -> float:
	var t1: BattleUnit = victims[0]
	var t2: BattleUnit = victims[1] if victims.size() > 1 else victims[0]
	var single := t1 == t2
	var g1 := unit_geom(t1)
	var g2 := unit_geom(t2)
	var pal := palette_for(&"blue", true)
	var arrows := _weak_arrows()
	var kk: float = (float(g1.k) + float(g2.k)) * 0.5
	var origin := _origin_of(caster) + Vector2(0.0, (10.0 if t1.is_player else -36.0) * kk)
	var geoms: Array = [g1, g2]
	var units: Array = [t1, t2]
	var hits: Array[float] = [HIT_WEAKENEN[0], HIT_WEAKENEN[1]]
	var starts: Array[float] = [0.36, 0.42]
	var arcs: Array[float] = [42.0, 62.0]
	var ally := t1.is_player
	var all_units: Array = [t1] if single else [t1, t2]
	return add_effect(DURATIONS[&"weakenen"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		if t < 0.42:
			var p := minf(1.0, t / 0.36)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / DESIGN_SCALE)
			_draw_sketch_orb(origin, (14.0 + p * 18.0) * kk, f_idx, pal)
		for oi in (1 if single else 2):
			var gg: Dictionary = geoms[oi]
			var tc: Vector2 = gg.c
			var hit: float = hits[oi]
			var post := maxf(0.0, t - hit)
			var env := maxf(0.0, 1.0 - maxf(0.0, post - (0.95 if oi == 0 else 0.88)) / 0.65) if post > 0.0 else 0.0
			if t >= starts[oi] and t < hit + 0.15:
				var p2 := minf(1.0, (t - starts[oi]) / (hit - starts[oi]))
				var o := origin.lerp(tc, p2) - Vector2(0.0, sin(p2 * PI) * arcs[oi] * kk)
				var r := 24.0 * kk if t < hit else 24.0 * kk * (1.0 + ((t - hit) / 0.15) * 1.35)
				_draw_sketch_orb(o, r, f_idx + oi * 19, pal, 1.0 if t < hit else maxf(0.0, 1.0 - (t - hit) / 0.15))
			if post > 0.03 and env > 0.04:
				_local(tc, gg.k)
				for idx in arrows.size():
					var ar: Dictionary = arrows[idx]
					var lt := fmod(post + ar.delay, 0.85)
					_draw_weak_arrow(ar.ox, -40.0 + lt * ar.spd * 1.45, ar.len, f_idx + idx * 7 + oi * 29, GOLD, pal.accent, false, minf(1.0, env * 1.25))
				_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var any_env := 0.0
			for oi in (1 if single else 2):
				var gg: Dictionary = geoms[oi]
				var hit: float = hits[oi]
				var post := maxf(0.0, t - hit)
				var env := maxf(0.0, 1.0 - maxf(0.0, post - (0.95 if oi == 0 else 0.88)) / 0.65) if post > 0.0 else 0.0
				any_env = maxf(any_env, env)
				var key := StringName("weakenen%d" % oi)
				if t >= starts[oi] and t < hit:
					var p2 := minf(1.0, (t - starts[oi]) / (hit - starts[oi]))
					var o: Vector2 = origin.lerp(gg.c, p2) - Vector2(0.0, sin(p2 * PI) * arcs[oi] * kk)
					set_field(key, {"mode": 0, "cx": o.x, "cy": o.y, "rx": 38.0 * kk, "ry": 38.0 * kk, "env": 0.65, "pal": pal, "profile": &"v4", "free": ally})
				elif post > 0.03 and env > 0.04:
					set_field(key, {"mode": 0, "cx": gg.c.x, "cy": gg.c.y, "rx": 84.0 * gg.k, "ry": 76.0 * gg.k, "env": env * 0.88, "pal": pal, "profile": &"v4", "free": ally})
				else:
					clear_field(key)
				drive_target_warp(units[oi], env * 7.5 * gg.k, 0.0)
			if t < 0.42:
				var p := minf(1.0, t / 0.36)
				set_field(&"weakenen_src", {"mode": 0, "cx": origin.x, "cy": origin.y, "rx": (44.0 * p + 12.0) * kk, "ry": (44.0 * p + 12.0) * kk, "env": 0.70, "pal": pal, "profile": &"v4", "free": ally})
			else:
				clear_field(&"weakenen_src")
			set_darken(0.22 * (1.0 if t < 2.0 else maxf(0.0, 1.0 - (t - 2.0) / 0.5))),
		func(_fx: Node2D) -> void: _release_all(all_units))


# ---- 5. MARK OF SUN: acender, marca persistente e disparo -------------------------------------------------------------

func _is_sun_key(key: StringName) -> bool:
	return String(key).begins_with("sunm_")


## Onde o sol de `u` fica. Inimigo: acima da cabeça (abaixo do HUD superior), escalado por k. Aliado: no meio
## horizontal no extremo canto direito do cartão (`card.end.x`, `card.get_center().y`), sem cortar na tela nem
## invadir o Battle Log ou a fileira de ícones de status na borda inferior.
func sun_spot(u: BattleUnit) -> Dictionary:
	var g := unit_geom(u)
	if u.is_player:
		var card: Rect2 = g.card
		var log_bottom: float = hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE
		return {"p": Vector2(card.end.x, card.get_center().y), "r": 8.5, "ray_min": 4.5, "ray_var": 4.5, "ray_jit": 1.1, "ray_w": 1.4,
			"disc_jit": 1.3, "disc_w": 1.8, "halo": Vector2(24.0, 18.0), "ally": true, "min_y": log_bottom + 2.0, "k": 1.0, "card": card}
	var k: float = g.k
	var top := maxf(float(g.c.y) - 80.0 * k, STAGE_TOP * DESIGN_SCALE + 34.0 * k)
	return {"p": Vector2(g.c.x, top), "r": 15.0 * k, "ray_min": 10.0 * k, "ray_var": 10.0 * k, "ray_jit": 1.9, "ray_w": 1.8,
		"disc_jit": 2.2, "disc_w": 2.4, "halo": Vector2(52.0 * k, 36.0 * k), "ally": false, "min_y": STAGE_TOP * DESIGN_SCALE, "k": k}


## O sol (12 raios tortos + disco + miolo): SEM triângulos soltos. `hits` = cargas restantes (contador só no aliado).
func _draw_sun_body(spot: Dictionary, grow: float, pulse_env: float, hits: int, f_idx: int, t: float, alpha: float = 1.0) -> void:
	var pal := palette_for(&"sun", false)
	var p: Vector2 = spot.p
	var pulse := 1.0 + sin(t * 9.0) * 0.05 + pulse_env * 0.28
	var sr: float = float(spot.r) * grow * pulse
	if sr < 1.2:
		return
	var j_scale := clampf(grow, 0.0, 1.0)
	var ray_j := float(spot.ray_jit) * j_scale
	var disc_j := minf(float(spot.disc_jit) * j_scale, sr * 0.16)
	var inner_j := minf(1.1 * j_scale, sr * 0.08)
	var ally: bool = spot.ally
	for i in 12:
		var a := (float(i) / 12.0) * TAU + floorf(t * 12.0) * 0.04
		var ln: float = (float(spot.ray_min) + sketch_hash(float(i * 19 + 5)) * float(spot.ray_var)) * grow * pulse
		var r_in := sr * 0.90
		var r_out := sr + ln
		var spread := 0.14
		draw_sketch_shape(PackedVector2Array([
			p + Vector2(cos(a - spread), sin(a - spread)) * r_in, p + Vector2(cos(a), sin(a)) * r_out, p + Vector2(cos(a + spread), sin(a + spread)) * r_in]),
			f_idx + i * 7, pal, ray_j, pal.deep, float(spot.ray_w), alpha)
	var disc := PackedVector2Array()
	for i in 14:
		var a2 := (float(i) / 14.0) * TAU
		disc.append(p + Vector2(cos(a2), sin(a2)) * sr)
	draw_sketch_shape(disc, f_idx, pal, disc_j, pal.deep, float(spot.disc_w), alpha)
	var inner := PackedVector2Array()
	for q in disc:
		inner.append(p + (q - p) * 0.48)
	var core_col: Color = pal.hi if pulse_env > 0.2 else pal.accent
	_fill_poly(sketchy_pts(inner, f_idx + 31, inner_j), Color(core_col, core_col.a * alpha))
	if ally and grow > 0.45:
		var hi: Color = pal.hi
		var count_pos := p + Vector2(-16.0 - 30.0, 4.0)
		draw_string_outline(font, count_pos, "×%d" % hits, HORIZONTAL_ALIGNMENT_RIGHT, 30.0, 10, 3, Color(0.04, 0.02, 0.02, 0.9 * alpha))
		draw_string(font, count_pos, "×%d" % hits, HORIZONTAL_ALIGNMENT_RIGHT, 30.0, 10, Color(hi, hi.a * alpha))


func _sun_field_spec(spot: Dictionary, grow: float, env: float) -> Dictionary:
	var halo: Vector2 = spot.halo
	var spec := {"mode": 0, "cx": spot.p.x, "cy": spot.p.y, "rx": halo.x * grow, "ry": halo.y * grow, "env": env, "pal": palette_for(&"sun", false), "profile": &"v4"}
	if bool(spot.ally):
		spec["free"] = true
		spec["min_y"] = spot.min_y
	return spec


## Marca persistente: todo quadro, para cada unidade viva com `sun_mark_hits > 0` o sol fica no lugar dela (campo Moiré contido).
func _sun_step() -> void:
	if hud == null or hud.get("players") == null:
		return
	var live := {}
	for list in [hud.players, hud.opponents]:
		for u in list:
			if u.is_alive() and u.sun_mark_hits > 0:
				var key := StringName("sunm_%s" % u.id)
				live[key] = true
				var pulse := float(_sun_pulse.get(u.id, 0.0))
				set_field(key, _sun_field_spec(sun_spot(u), 1.0, minf(1.0, 0.72 + pulse * 0.25)))
	for key in _fields.keys():
		if _is_sun_key(key) and not live.has(key):
			clear_field(key)


func _draw_suns() -> void:
	if hud == null or hud.get("players") == null:
		return
	var f_idx := boil_index(time)
	for list in [hud.players, hud.opponents]:
		for u in list:
			if u.is_alive() and u.sun_mark_hits > 0:
				_draw_sun_body(sun_spot(u), 1.0, float(_sun_pulse.get(u.id, 0.0)), u.sun_mark_hits, f_idx, time)


func has_sun(u: BattleUnit) -> bool:
	return _fields.has(StringName("sunm_%s" % u.id))


## O sol cresce sobre o alvo (grow 0..1 em 0,65 s) e passa para a marca persistente quando a mecânica a acende.
func play_mark_of_sun(caster: BattleUnit, target: BattleUnit) -> float:
	var spot := sun_spot(target)
	var g := unit_geom(target)
	var k: float = g.k
	return add_effect(DURATIONS[&"mark_of_sun"], func(_fx: Node2D, t: float) -> void:
		var grow := minf(1.0, t / HIT_SUN)
		_draw_sun_body(spot, grow, 0.0, 3, boil_index(t), t),
		func(_fx: Node2D, t: float) -> void:
			var grow := minf(1.0, t / HIT_SUN)
			set_field(&"sunc_cast", _sun_field_spec(spot, grow, 0.72 * grow))
			drive_target_warp(target, grow * 3.5 * k, 0.0)
			set_darken(0.24 * grow),
		func(_fx: Node2D) -> void:
			clear_field(&"sunc_cast")
			_release_all([target]))


## +20 MAGI: clarão solar (anel + estrela fina + núcleo breve + pulso Moiré contido) sobre o alvo, em ambos os lados.
func play_mark_of_sun_trigger(target: BattleUnit) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var pal := palette_for(&"sun", false)
	var min_y: float = hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE + 2.0 if ally else STAGE_TOP * DESIGN_SCALE
	var kf: float = 1.0 if ally else k
	var key := StringName("sunc_flare%d" % int(time * 1000.0))
	return add_effect(SUN_TRIGGER_DUR, func(_fx: Node2D, t: float) -> void:
		var prog := minf(1.0, t / SUN_TRIGGER_DUR)
		var env := pow(1.0 - prog, 1.3)
		_draw_solar_hit_flare(c, prog, env, boil_index(t), pal, min_y, ally, kf),
		func(_fx: Node2D, t: float) -> void:
			var prog := minf(1.0, t / SUN_TRIGGER_DUR)
			var env := pow(1.0 - prog, 1.3)
			_sun_pulse[target.id] = env
			var spec := {"mode": 0, "cx": c.x, "cy": c.y, "rx": (56.0 + prog * 36.0) * kf, "ry": (42.0 + prog * 24.0) * kf, "env": env * 0.92, "pal": pal, "profile": &"v4"}
			if ally:
				spec["free"] = true
				spec["min_y"] = min_y
			set_field(key, spec)
			drive_target_warp(target, env * (8.5 if ally else 9.0) * (1.0 if ally else k), 1.0 if t < 0.09 else 0.0),
		func(_fx: Node2D) -> void:
			clear_field(key)
			_sun_pulse.erase(target.id)
			release_target_warp(target))


# ======================================================================================================================
# D-139 (Lote 3 — 4/4 aprovados de 1ª): Twin Fang, Blade Dance, Rock Body, Stone Body [ZAHAV] + STURDY persistente
# Referência canônica 1:1: docs/vfx_refs/d139/d139_skills_vfx_canon.html (docs/vfx_refs/d139/README.md).
# ======================================================================================================================

## Primitiva 1:1 de drawTwinFangPair (d139_skills_vfx_canon.html L497-525).
func _draw_twin_fang_pair(center: Vector2, angle: float, sc: float, progress: float, f_idx: int, pal: Dictionary, alpha: float) -> void:
	if alpha <= 0.02:
		return
	var slide := (progress - 0.5) * 110.0 * sc
	var spread := 16.0 * sc
	var ln := 62.0 * sc
	var thick := 11.0 * sc
	var cs := cos(angle)
	var sn := sin(angle)
	var rot_pt := func(lx: float, ly: float) -> Vector2:
		return center + Vector2(lx * cs - ly * sn, lx * sn + ly * cs)
	for si in 2:
		var side := -1.0 if si == 0 else 1.0
		var oy := side * spread
		var fang := PackedVector2Array([
			rot_pt.call(slide + ln * 0.55, oy + side * 4.0 * sc),
			rot_pt.call(slide + ln * 0.10, oy - thick * 0.55),
			rot_pt.call(slide - ln * 0.48, oy - thick * 0.85),
			rot_pt.call(slide - ln * 0.58, oy + thick * 0.15),
			rot_pt.call(slide - ln * 0.18, oy + thick * 0.55),
			rot_pt.call(slide + ln * 0.24, oy + thick * 0.35),
		])
		draw_sketch_shape(fang, f_idx + si * 23, pal, 2.0 * sc, FILL_BODY, 2.0 * minf(1.3, sc), alpha)
		draw_sketch_line(PackedVector2Array([
			rot_pt.call(slide - ln * 0.34, oy - thick * 0.15),
			rot_pt.call(slide + ln * 0.16, oy + side * 1.2),
		]), f_idx + si * 37 + 9, pal.accent, 1.4, 1.3, alpha)


## Primitiva 1:1 de drawParallelGashes (d139_skills_vfx_canon.html L527-542).
func _draw_parallel_gashes(center: Vector2, angle: float, ln: float, spread: float, grow: float, alpha: float,
		f_idx: int, pal: Dictionary, bold: bool = false) -> void:
	if alpha <= 0.02 or grow <= 0.02:
		return
	var half := ln * 0.5 * grow
	var cs := cos(angle)
	var sn := sin(angle)
	var rot_pt := func(lx: float, ly: float) -> Vector2:
		return center + Vector2(lx * cs - ly * sn, lx * sn + ly * cs)
	for si in 2:
		var side := -1.0 if si == 0 else 1.0
		var y := side * spread
		var pts := PackedVector2Array([
			rot_pt.call(-half, y),
			rot_pt.call(-half * 0.3, y + side * 2.5),
			rot_pt.call(half * 0.3, y - side * 2.0),
			rot_pt.call(half, y),
		])
		draw_sketch_line(pts, f_idx + si * 19, FILL_BODY, 6.2 if bold else 4.2, 1.8, alpha)
		draw_sketch_line(pts, f_idx + si * 19 + 5, pal.accent, 3.2 if bold else 2.2, 1.6, alpha)
		draw_sketch_line(pts, f_idx + si * 19 + 11, pal.hi, 1.5 if bold else 1.1, 1.2, alpha)


## Primitiva 1:1 de drawCurvedBladeSlash (d139_skills_vfx_canon.html L669-702).
func _draw_curved_blade_slash(center: Vector2, angle: float, sc: float, prog: float, f_idx: int, pal: Dictionary, alpha: float) -> void:
	if alpha <= 0.02:
		return
	var cs := cos(angle)
	var sn := sin(angle)
	var rot_pt := func(lx: float, ly: float) -> Vector2:
		return center + Vector2(lx * cs - ly * sn, lx * sn + ly * cs)
	var sweep := -1.0 + prog * 2.0
	var r_arc := 68.0 * sc
	var crescent := PackedVector2Array()
	for i in 9:
		var u := -0.9 + (float(i) / 8.0) * 1.8 * minf(1.0, prog * 1.6)
		crescent.append(rot_pt.call(sin(u) * r_arc, -cos(u) * 26.0 * sc + 10.0 * sc))
	for i in range(8, -1, -1):
		var u := -0.9 + (float(i) / 8.0) * 1.8 * minf(1.0, prog * 1.6)
		crescent.append(rot_pt.call(sin(u) * (r_arc * 0.78), -cos(u) * 12.0 * sc + 12.0 * sc))
	draw_sketch_shape(crescent, f_idx, pal, 2.2 * sc, FILL_BODY, 2.0, alpha)
	var bx := sweep * 52.0 * sc
	var blade := PackedVector2Array([
		rot_pt.call(bx + 46.0 * sc, -10.0 * sc),
		rot_pt.call(bx + 12.0 * sc, -14.0 * sc),
		rot_pt.call(bx - 36.0 * sc, -4.0 * sc),
		rot_pt.call(bx - 48.0 * sc, 6.0 * sc),
		rot_pt.call(bx - 12.0 * sc, 6.0 * sc),
		rot_pt.call(bx + 26.0 * sc, -2.0 * sc),
	])
	draw_sketch_shape(blade, f_idx + 29, pal, 1.9 * sc, FILL_BODY, 2.2, alpha)
	draw_sketch_line(PackedVector2Array([
		rot_pt.call(bx - 32.0 * sc, 1.0),
		rot_pt.call(bx + 36.0 * sc, -8.0 * sc),
	]), f_idx + 43, pal.hi, 1.6, 1.2, alpha)


## Primitiva 1:1 de drawRockPlate (d139_skills_vfx_canon.html L864-882).
func _draw_rock_plate(center: Vector2, rx: float, ry: float, rot: float, seed_v: int, f_idx: int,
		pal: Dictionary, is_zahav: bool, alpha: float = 1.0) -> void:
	if alpha <= 0.02:
		return
	var cs := cos(rot)
	var sn := sin(rot)
	var pts := PackedVector2Array()
	for i in 7:
		var a := (float(i) / 7.0) * TAU
		var r_mod := 0.78 + sketch_hash(float(seed_v + i * 11)) * 0.42
		var lx := cos(a) * rx * r_mod
		var ly := sin(a) * ry * r_mod
		pts.append(center + Vector2(lx * cs - ly * sn, lx * sn + ly * cs))
	draw_sketch_shape(pts, f_idx + seed_v, pal, 2.1 if is_zahav else 1.7, FILL_BODY, 2.3 if is_zahav else 1.9, alpha)
	var vein_col: Color = pal.hi if is_zahav else pal.accent
	draw_sketch_line(PackedVector2Array([pts[0], center, pts[3]]), f_idx + seed_v + 13, vein_col, 1.5 if is_zahav else 1.2, 1.1, alpha)
	if is_zahav:
		var mid := center + Vector2(2.0 * cs + sn, 2.0 * sn - cs)
		draw_sketch_line(PackedVector2Array([pts[2], mid, pts[5]]), f_idx + seed_v + 29, pal.accent, 1.1, 1.1, alpha)


## Primitiva 1:1 de drawSturdyBadge (d139_skills_vfx_canon.html L885-901).
func _draw_sturdy_badge(center: Vector2, r: float, f_idx: int, pal: Dictionary, is_zahav: bool, pulse: float = 0.0, alpha: float = 1.0) -> void:
	var s := 1.0 + pulse * 0.22
	var pts := PackedVector2Array([
		center + Vector2(0.0, -r * 1.15 * s),
		center + Vector2(r * 0.95 * s, -r * 0.55 * s),
		center + Vector2(r * 0.80 * s, r * 0.48 * s),
		center + Vector2(0.0, r * 1.12 * s),
		center + Vector2(-r * 0.80 * s, r * 0.48 * s),
		center + Vector2(-r * 0.95 * s, -r * 0.55 * s),
	])
	draw_sketch_shape(pts, f_idx, pal, 1.2, pal.deep, 2.1 if is_zahav else 1.7, alpha)
	draw_sketch_line(PackedVector2Array([
		center + Vector2(0.0, -r * 0.65 * s),
		center + Vector2(r * 0.16 * s, 0.0),
		center + Vector2(-r * 0.14 * s, r * 0.62 * s),
	]), f_idx + 17, pal.hi, 1.4, 0.9, alpha)
	if is_zahav:
		draw_sketch_line(PackedVector2Array([
			center + Vector2(-r * 0.5 * s, -r * 0.1 * s),
			center + Vector2(r * 0.5 * s, -r * 0.1 * s),
		]), f_idx + 31, pal.accent, 1.2, 0.9, alpha)


# ---- 1. TWIN FANG (renderTwinFang, normal, ZERO ouro) ----------------------------------------------------------------
func play_twin_fang(_caster: BattleUnit, target: BattleUnit, combo_active: bool = true) -> float:
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var pal := palette_for(&"blood", false)
	var hit1 := HIT_TWIN_FANG[0]
	var hit2 := HIT_TWIN_FANG[1]
	var splats1: Array = []
	for i in 7:
		var a := -0.8 + (float(i) / 6.0) * 2.2 + (sketch_hash(float(i * 17)) - 0.5) * 0.2
		var sp := 55.0 + sketch_hash(float(i * 29)) * 85.0
		splats1.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 24.0, "r": 3.2 + sketch_hash(float(i * 11)) * 3.8})
	var splats2: Array = []
	for i in 12:
		var a := -PI + (float(i) / 11.0) * PI * 1.9 + (sketch_hash(float(i * 23)) - 0.5) * 0.25
		var sp := 75.0 + sketch_hash(float(i * 37)) * 130.0
		splats2.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 34.0, "r": 3.8 + sketch_hash(float(i * 13)) * 5.2})
	var s2 := 1.32 if combo_active else 1.0
	return add_effect(DURATIONS[&"twin_fang"], func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post1 := maxf(0.0, t - hit1)
		var post2 := maxf(0.0, t - hit2)
		_local(c, k)
		if post1 > 0.0 and t < 1.85:
			var g1 := minf(1.0, post1 / 0.12)
			var a1 := 0.92 if t < hit2 else maxf(0.0, 1.0 - (t - hit2) / 0.98)
			_draw_parallel_gashes(Vector2.ZERO, -0.58, 104.0, 14.0, g1, a1, f_idx, pal, false)
		if combo_active and t > hit1 + 0.18 and t < hit2 + 0.04:
			var cp := (t - (hit1 + 0.18)) / (hit2 - hit1 - 0.14)
			var cr := 56.0 * (1.0 - cp * 0.62)
			var ring := PackedVector2Array()
			for i in 12:
				var a := (float(i) / 12.0) * TAU + float(f_idx) * 0.16
				ring.append(Vector2(cos(a) * cr, sin(a) * cr * 0.72))
			draw_sketch_shape(ring, f_idx + 51, pal, 2.2, Color(0, 0, 0, 0), 1.8, sin(minf(1.0, cp) * PI) * 0.85)
		if post2 > 0.0 and t < 2.20:
			var g2 := minf(1.0, post2 / 0.11)
			var a2 := maxf(0.0, 1.0 - maxf(0.0, post2 - 0.35) / 0.95)
			_draw_parallel_gashes(Vector2.ZERO, 0.62, 134.0 if combo_active else 108.0, 18.0 if combo_active else 14.0, g2, a2, f_idx + 33, pal, combo_active)
		if t > 0.06 and t < hit1 + 0.24:
			var p := minf(1.0, (t - 0.06) / (hit1 + 0.18 - 0.06))
			var al := 1.0 if t < hit1 + 0.08 else maxf(0.0, 1.0 - (t - (hit1 + 0.08)) / 0.16)
			_draw_twin_fang_pair(Vector2.ZERO, -0.58, 0.96, p, f_idx, pal, al)
		if t > hit2 - 0.20 and t < hit2 + 0.34:
			var p2 := minf(1.0, (t - (hit2 - 0.20)) / 0.44)
			var al2 := 1.0 if t < hit2 + 0.12 else maxf(0.0, 1.0 - (t - (hit2 + 0.12)) / 0.22)
			_draw_twin_fang_pair(Vector2.ZERO, 0.62, s2, p2, f_idx + 61, pal, al2)
		if post1 > 0.0 and post1 < 0.55:
			var sa1 := maxf(0.0, 1.0 - post1 / 0.55)
			for i in splats1.size():
				var s: Dictionary = splats1[i]
				var p := Vector2(s.vx * post1, s.vy * post1 + 170.0 * post1 * post1)
				var r: float = s.r
				draw_sketch_shape(PackedVector2Array([p + Vector2(r, 0), p + Vector2(0, -r), p + Vector2(-r, 0), p + Vector2(0, r)]), f_idx + i * 7, pal, 1.0, pal.accent, 1.2, sa1)
		if post2 > 0.0 and post2 < 0.78:
			var sa2 := maxf(0.0, 1.0 - post2 / 0.78)
			for i in splats2.size():
				var s: Dictionary = splats2[i]
				var p := Vector2(s.vx * post2, s.vy * post2 + 210.0 * post2 * post2)
				var r: float = s.r
				draw_sketch_shape(PackedVector2Array([p + Vector2(r * 1.2, 0), p + Vector2(0, -r), p + Vector2(-r * 1.1, 0), p + Vector2(0, r)]), f_idx + i * 11 + 31, pal, 1.2, pal.accent, 1.4, sa2)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post1 := maxf(0.0, t - hit1)
			var post2 := maxf(0.0, t - hit2)
			var env1 := maxf(0.0, 1.0 - post1 / 0.72) if post1 > 0.0 else 0.0
			var env2 := maxf(0.0, 1.0 - post2 / 1.15) if post2 > 0.0 else 0.0
			if env2 > 0.02:
				set_field(&"twin_fang", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 108.0 * k, "ry": 82.0 * k, "env": env2 * 0.94, "pal": pal, "profile": &"v4", "free": ally})
			elif env1 > 0.02:
				set_field(&"twin_fang", {"mode": 0, "cx": c.x, "cy": c.y, "rx": 68.0 * k, "ry": 54.0 * k, "env": env1 * 0.76, "pal": pal, "profile": &"v4", "free": ally})
			else:
				clear_field(&"twin_fang")
			var inv := 1.0 if ((post1 > 0.0 and post1 < 0.09) or (post2 > 0.0 and post2 < 0.14)) else 0.0
			drive_target_warp(target, maxf(env1 * 5.5, env2 * 10.5) * k, inv)
			if post1 > 0.0 and post1 < 0.20:
				camera_shake(5.0, 0.08)
			if post2 > 0.0 and post2 < 0.34:
				camera_shake(9.5, 0.12)
			set_darken(maxf(env1 * 0.12, env2 * 0.22)),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- 2. BLADE DANCE (renderBladeDance, alvo intercalado, normal, ZERO ouro) ------------------------------------------
func play_blade_dance(caster: BattleUnit, hit_targets: Array) -> float:
	if hit_targets.is_empty():
		return -1.0
	var pal := palette_for(&"blade", false)
	var angles: Array[float] = [-0.62, 0.72, -0.45, 0.88, -0.32]
	var n := hit_targets.size()
	var dur := BLADE_DANCE_START + float(n) * BLADE_DANCE_STEP + 0.95
	var last_hit_t := blade_dance_hit_age(n - 1)
	var origin := _origin_of(caster)
	var ally: bool = (hit_targets[0] as BattleUnit).is_player
	var hits: Array = []
	var unique_units: Array = []
	for i in n:
		var u: BattleUnit = hit_targets[i]
		if not unique_units.has(u):
			unique_units.append(u)
		var g := unit_geom(u)
		var ang: float = angles[i % angles.size()]
		var sc := 0.92 + (float(i) / float(maxi(1, n - 1))) * 0.30
		var sparks: Array = []
		for si in 6:
			var sa := ang + (sketch_hash(float(i * 41 + si * 17)) - 0.5) * 1.3
			var sp := 68.0 + sketch_hash(float(i * 19 + si * 23)) * 95.0
			sparks.append({"vx": cos(sa) * sp, "vy": sin(sa) * sp, "len": 9.0 + sketch_hash(float(i * 7 + si * 31)) * 11.0})
		hits.append({"u": u, "c": g.c, "k": g.k, "t_hit": blade_dance_hit_age(i), "angle": ang, "scale": sc, "sparks": sparks})
	return add_effect(dur, func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / DESIGN_SCALE)
		# 1) Fita/rastro de salto intercalado (com laço lateral quando from == to para 1 alvo vivo)
		for i in n:
			var h: Dictionary = hits[i]
			var from_pos: Vector2 = origin if i == 0 else hits[i - 1].c
			var to_pos: Vector2 = h.c
			var start_t: float = 0.04 if i == 0 else float(hits[i - 1].t_hit) + 0.04
			var h_dur := maxf(0.08, float(h.t_hit) - start_t)
			var lt := t - start_t
			if lt >= 0.0 and t < float(h.t_hit) + 0.42:
				var p := minf(1.0, lt / h_dur)
				var fade := maxf(0.0, 1.0 - (t - float(h.t_hit)) / 0.42) if t > float(h.t_hit) else 1.0
				var pts := PackedVector2Array()
				var hk: float = h.k
				if from_pos.distance_to(to_pos) < 8.0:
					# 1 alvo vivo: laço curvo lateral saindo e retornando ao alvo único
					var side := -1.0 if i % 2 == 0 else 1.0
					for s_i in 9:
						var u := (float(s_i) / 8.0) * p
						var a := u * TAU
						pts.append(to_pos + Vector2(sin(a) * 58.0 * hk * side, -sin(u * PI) * 44.0 * hk))
				else:
					var arc_h := (-44.0 if i % 2 == 0 else 34.0) * (0.72 if ally else 1.0) * hk
					for s_i in 9:
						var u := (float(s_i) / 8.0) * p
						pts.append(from_pos.lerp(to_pos, u) + Vector2(0.0, sin(u * PI) * arc_h))
				var al := fade * 0.85
				draw_sketch_line(pts, f_idx + i * 17, FILL_BODY, 5.0, 2.0, al)
				draw_sketch_line(pts, f_idx + i * 17 + 3, pal.accent, 2.6, 1.8, al)
				draw_sketch_line(pts, f_idx + i * 17 + 9, pal.hi, 1.3, 1.3, al)
		# 2) Cortes, cicatrizes residuais e faíscas por golpe
		for hi in n:
			var h: Dictionary = hits[hi]
			var post := t - float(h.t_hit)
			var tc: Vector2 = h.c
			var hk: float = h.k
			var ang: float = h.angle
			var sc: float = h.scale
			if post >= 0.0 and t < last_hit_t + 0.72:
				var g_len := minf(1.0, post / 0.09)
				var a_scar := maxf(0.0, 1.0 - (t - (last_hit_t + 0.15)) / 0.57) if t > last_hit_t + 0.15 else 0.82
				var L := 58.0 * sc * g_len * hk
				var cs := cos(ang)
				var sn := sin(ang)
				var p0 := tc + Vector2(-L * cs, -L * sn)
				var pm := tc + Vector2(3.0 * hk * sn, -3.0 * hk * cs)
				var p1 := tc + Vector2(L * cs, L * sn)
				draw_sketch_line(PackedVector2Array([p0, pm, p1]), f_idx + hi * 23, FILL_BODY, 4.6, 1.6, a_scar)
				draw_sketch_line(PackedVector2Array([p0, pm, p1]), f_idx + hi * 23 + 5, pal.accent, 2.4, 1.4, a_scar)
				draw_sketch_line(PackedVector2Array([tc + Vector2(-L * 0.85 * cs, -L * 0.85 * sn), tc + Vector2(L * 0.85 * cs, L * 0.85 * sn)]), f_idx + hi * 23 + 11, pal.hi, 1.2, 1.0, a_scar)
			if post >= -0.10 and post < 0.28:
				var prog := (post + 0.10) / 0.38
				var al := 1.0 if post < 0.12 else maxf(0.0, 1.0 - (post - 0.12) / 0.16)
				_draw_curved_blade_slash(tc, ang, sc * hk, prog, f_idx + hi * 31, pal, al)
			if post >= 0.0 and post < 0.34:
				var sp_a := maxf(0.0, 1.0 - post / 0.34)
				for si in (h.sparks as Array).size():
					var sp: Dictionary = h.sparks[si]
					var x1 := tc.x + float(sp.vx) * post * hk
					var y1 := tc.y + float(sp.vy) * post * hk
					var sa := atan2(float(sp.vy), float(sp.vx))
					var sl := float(sp.len) * hk
					draw_sketch_line(PackedVector2Array([Vector2(x1, y1), Vector2(x1 - cos(sa) * sl, y1 - sin(sa) * sl)]),
						f_idx + hi * 13 + si * 7, pal.hi if si % 2 == 0 else pal.accent, 1.6, 1.1, sp_a),
		func(_fx: Node2D, t: float) -> void:
			var dance_env := 0.0
			if t < last_hit_t + 0.75:
				dance_env = minf(1.0, t / 0.25) * (maxf(0.0, 1.0 - (t - (last_hit_t + 0.20)) / 0.55) if t > last_hit_t + 0.20 else 1.0)
			var warp_max := {}
			var inv_map := {}
			for hi in n:
				var h: Dictionary = hits[hi]
				var post := t - float(h.t_hit)
				var fkey := StringName("bd_%d" % hi)
				if post >= -0.08 and post < 0.68:
					var env := maxf(0.0, 1.0 - post / 0.56) if post >= 0.0 else maxf(0.0, 1.0 + post / 0.08) * 0.45
					var tc: Vector2 = h.c
					var hk: float = h.k
					var sc: float = h.scale
					set_field(fkey, {"mode": 0, "cx": tc.x, "cy": tc.y, "rx": 76.0 * sc * hk, "ry": 58.0 * sc * hk, "env": env * 0.86, "pal": pal, "profile": &"v4", "free": ally})
				else:
					clear_field(fkey)
				if post >= 0.0:
					var u: BattleUnit = h.u
					var env_w := maxf(0.0, 1.0 - post / 0.52)
					warp_max[u.id] = maxf(float(warp_max.get(u.id, 0.0)), env_w * 9.5 * float(h.k))
					if post < 0.085:
						inv_map[u.id] = 1.0
					if post < 0.16:
						camera_shake(6.0 + float(hi) * 1.1, 0.08)
			for u in unique_units:
				drive_target_warp(u, float(warp_max.get(u.id, 0.0)), float(inv_map.get(u.id, 0.0)))
			set_darken(dance_env * 0.28),
		func(_fx: Node2D) -> void:
			for hi in n:
				clear_field(StringName("bd_%d" % hi))
			_release_all(unique_units))


# ---- 3 & 4. ROCK BODY (normal) & STONE BODY [ZAHAV] + STURDY persistente ---------------------------------------------
func play_rock_body(user: BattleUnit) -> float:
	return _play_stone_armor(user, palette_for(&"stone", false), false)


func play_stone_body(user: BattleUnit) -> float:
	return _play_stone_armor(user, palette_for(&"stone", true), true)


func _play_stone_armor(user: BattleUnit, pal: Dictionary, is_zahav: bool) -> float:
	var g := unit_geom(user)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := user.is_player
	var lock_t := HIT_STONE_BODY if is_zahav else HIT_ROCK_BODY
	var dur: float = DURATIONS[&"stone_body"] if is_zahav else DURATIONS[&"rock_body"]
	var count := 10 if is_zahav else 7
	var plates: Array = []
	for i in count:
		var a := (float(i) / float(count)) * TAU + (sketch_hash(float(i * 19)) - 0.5) * 0.24
		var d_start := (124.0 if is_zahav else 96.0) + sketch_hash(float(i * 13)) * 28.0
		var d_end := (38.0 if is_zahav else 30.0) + sketch_hash(float(i * 29)) * 10.0
		var delay := ((0.0 if i < 5 else 0.20) + float(i % 5) * 0.03) if is_zahav else float(i) * 0.035
		plates.append({
			"a": a, "d0": d_start, "d1": d_end, "delay": delay,
			"rx": (19.0 if is_zahav else 14.0) + sketch_hash(float(i * 31)) * 9.0,
			"ry": (14.0 if is_zahav else 10.0) + sketch_hash(float(i * 23)) * 7.0,
			"rot": a + (sketch_hash(float(i * 43)) - 0.5) * 0.6,
			"seed": i * 17 + 5,
		})
	var dust: Array = []
	for i in count + 4:
		var a := (float(i) / float(count + 4)) * TAU + sketch_hash(float(i * 11)) * 0.3
		var sp := 42.0 + sketch_hash(float(i * 29)) * 85.0
		dust.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 12.0, "r": 3.5 + sketch_hash(float(i * 17)) * 5.5})
	var up_arrows: Array = []
	for i in 6:
		up_arrows.append({"ox": (sketch_hash(float(i * 17)) - 0.5) * 62.0, "delay": (float(i) / 6.0) * 0.45,
			"spd": 38.0 + sketch_hash(float(i * 31)) * 24.0, "len": 12.0 + sketch_hash(float(i * 7)) * 8.0})
	var key := &"stone_body_f" if is_zahav else &"rock_body_f"
	return add_effect(dur, func(_fx: Node2D, t: float) -> void:
		var f_idx := boil_index(t)
		var post := maxf(0.0, t - lock_t)
		_local(c, k)
		if t < lock_t + 0.62:
			var fade_after := maxf(0.0, 1.0 - (t - (lock_t + 0.18)) / 0.44) if t > lock_t + 0.18 else 1.0
			for pl in plates:
				var lt := maxf(0.0, t - float(pl.delay))
				var p_dur := maxf(0.18, lock_t - float(pl.delay))
				var p := minf(1.0, lt / p_dur)
				var ease := 1.0 - pow(1.0 - p, 3.0)
				var dist := float(pl.d0) + (float(pl.d1) - float(pl.d0)) * ease
				var px := cos(float(pl.a)) * dist * (1.15 if ally else 0.92)
				var py := sin(float(pl.a)) * dist * (0.56 if ally else 1.05)
				_draw_rock_plate(Vector2(px, py), float(pl.rx), float(pl.ry), float(pl.rot) + (1.0 - ease) * 0.6, int(pl.seed), f_idx, pal, is_zahav, fade_after)
		if post > 0.0 and post < 0.56:
			var p := post / 0.56
			var al := 1.0 - p
			var ring_r := 26.0 + p * (76.0 if is_zahav else 56.0)
			var ring := PackedVector2Array()
			for i in 12:
				var a := (float(i) / 12.0) * TAU
				ring.append(Vector2(cos(a) * ring_r, sin(a) * ring_r * (0.52 if ally else 0.92)))
			draw_sketch_shape(ring, f_idx + 55, pal, 2.2, Color(0, 0, 0, 0), 2.4 if is_zahav else 1.9, al)
			for idx in dust.size():
				var d: Dictionary = dust[idx]
				var dp := Vector2(float(d.vx) * post, float(d.vy) * post + 95.0 * post * post)
				var r: float = d.r
				draw_sketch_shape(PackedVector2Array([dp + Vector2(r, 0), dp + Vector2(0, -r * 0.8), dp + Vector2(-r, 0), dp + Vector2(0, r * 0.8)]), f_idx + idx * 7, pal, 1.0, FILL_BODY, 1.3, al)
		if is_zahav and post > 0.04 and post < 0.72:
			var a_up := minf(1.0, post / 0.15) * (maxf(0.0, 1.0 - (post - 0.45) / 0.27) if post > 0.45 else 1.0)
			for idx in up_arrows.size():
				var ar: Dictionary = up_arrows[idx]
				var lt := fmod(post + float(ar.delay), 0.68)
				var ax: float = ar.ox
				var ay := 22.0 - lt * float(ar.spd) * 1.4
				draw_sketch_line(PackedVector2Array([Vector2(ax, ay + float(ar.len)), Vector2(ax, ay)]), f_idx + idx * 9, pal.hi, 1.9, 1.1, a_up)
				draw_sketch_line(PackedVector2Array([Vector2(ax - 4.5, ay + 5.5), Vector2(ax, ay), Vector2(ax + 4.5, ay + 5.5)]), f_idx + idx * 9 + 3, pal.accent, 1.6, 0.9, a_up)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - lock_t)
			var lock_env := maxf(0.0, 1.0 - post / 0.72) if post > 0.0 else 0.0
			var m_env := (t / lock_t) * 0.62 if t < lock_t else lock_env * 0.90
			set_field(key, {"mode": 0, "cx": c.x, "cy": c.y, "rx": (104.0 if is_zahav else 78.0) * k, "ry": (78.0 if is_zahav else 58.0) * k, "env": m_env, "pal": pal, "profile": &"v4", "free": ally})
			if post > 0.0 and post < 0.24:
				camera_shake(8.5 if is_zahav else 5.5, 0.10)
			set_darken((0.24 if is_zahav else 0.14) * minf(1.0, t / 0.35) * (maxf(0.0, 1.0 - (t - (dur - 0.35)) / 0.35) if t > dur - 0.35 else 1.0)),
		func(_fx: Node2D) -> void:
			clear_field(key)
			_release_all([user]))


## Geometria persistente de STURDY num aliado: 100% dentro do cartão abaixo do Battle Log (0 px sobre o log,
## D-137). Nos inimigos o STURDY é o contorno de pedra (draw_stone_outline, D-217).
func sturdy_spot(u: BattleUnit) -> Dictionary:
	var card: Rect2 = unit_geom(u).card
	var log_bottom: float = hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE
	var shift_x := 44.0 if u.sun_mark_hits > 0 else 22.0
	var badge_pos := Vector2(card.end.x - shift_x, maxf(log_bottom + 12.0, card.position.y + minf(35.0, card.size.y * 0.66)))
	return {"card": card, "badge": badge_pos, "r": 10.0 if u.sturdy_zahav else 8.5, "min_y": log_bottom + 2.0}


func _draw_sturdies() -> void:
	if hud == null or hud.get("players") == null:
		return
	# D-217: nos inimigos o STURDY é o contorno de pedra, que o HUD desenha junto da silhueta.
	var f_idx := boil_index(time)
	for u: BattleUnit in hud.players:
		if not u.is_alive() or not u.has_status(&"sturdy"):
			continue
		var is_zahav: bool = u.sturdy_zahav
		var pal := palette_for(&"stone", is_zahav)
		var spot := sturdy_spot(u)
		var pulse := float(_sturdy_pulse.get(u.id, 0.0))
		var card: Rect2 = spot.card
		var x0 := card.position.x
		var y0 := maxf(float(spot.min_y), card.position.y)
		var x1 := card.end.x
		var y1 := card.end.y
		var clen := 15.0 if is_zahav else 11.0
		var corners: Array = [
			PackedVector2Array([Vector2(x0, y0 + clen), Vector2(x0, y0), Vector2(x0 + clen, y0)]),
			PackedVector2Array([Vector2(x1 - clen, y0), Vector2(x1, y0), Vector2(x1, y0 + clen)]),
			PackedVector2Array([Vector2(x0, y1 - clen), Vector2(x0, y1), Vector2(x0 + clen, y1)]),
			PackedVector2Array([Vector2(x1 - clen, y1), Vector2(x1, y1), Vector2(x1, y1 - clen)]),
		]
		for ci in corners.size():
			draw_sketch_line(corners[ci], f_idx + ci * 11, pal.hi, 2.6 if is_zahav else 2.0, 0.9)
			draw_sketch_line(corners[ci], f_idx + ci * 11 + 31, pal.accent, 1.3, 1.2)
		_draw_sturdy_badge(spot.badge, float(spot.r), f_idx, pal, is_zahav, pulse)


## D-217 (criador 2026-11-30): o STURDY de um inimigo é o contorno de pedra da própria figura, rabiscado
## e animado, sem pedras nem escudo em volta. `canvas` é o HUD, para o contorno ficar sob menus e marcas e
## acompanhar o bote; `art` é a caixa em que a silhueta acabou de ser desenhada (lógico).
func draw_stone_outline(canvas: CanvasItem, unit: BattleUnit, texture: Texture2D, art: Rect2, alpha: float = 1.0) -> void:
	if not unit.has_status(&"sturdy") or alpha <= 0.02:
		return
	var is_zahav := unit.sturdy_zahav
	var pal := palette_for(&"stone", is_zahav)
	# Segurar um COUNTER engrossa o contorno por um instante.
	var pulse := float(_sturdy_pulse.get(unit.id, 0.0))
	var f_idx := boil_index(time)
	var outlines := silhouette_outlines(texture)
	for n in outlines.size():
		var shape := PackedVector2Array()
		for p: Vector2 in outlines[n]:
			shape.append(art.position + p * art.size)
		shape.append(shape[0])
		# Tremor e espessuras da prévia aprovada, em pixels de design (1,5 por unidade do HUD).
		var hi: Color = pal.hi
		var accent: Color = pal.accent
		canvas.draw_polyline(_boiled(shape, f_idx + n * 5, 1.2), Color(hi, hi.a * 0.95 * alpha),
				(2.2 + pulse * 1.4) / DESIGN_SCALE, false)
		canvas.draw_polyline(_boiled(shape, f_idx + n * 5 + 31, 2.0), Color(accent, accent.a * 0.8 * alpha),
				(1.2 + pulse) / DESIGN_SCALE, false)


func _boiled(shape: PackedVector2Array, f_idx: int, jitter: float) -> PackedVector2Array:
	var out := sketchy_pts(shape, f_idx, jitter / DESIGN_SCALE)
	out[out.size() - 1] = out[0]  # o traço fecha onde começou
	return out


## textura -> contornos opacos em coordenadas 0..1 da arte.
var _outline_cache: Dictionary = {}


func silhouette_outlines(texture: Texture2D) -> Array:
	if not _outline_cache.has(texture):
		var image := texture.get_image()
		var bits := BitMap.new()
		bits.create_from_image_alpha(image, 0.5)
		var size := Vector2(image.get_size())
		var out: Array = []
		for poly: PackedVector2Array in bits.opaque_to_polygons(Rect2i(Vector2i.ZERO, image.get_size()), 1.6):
			var box := Rect2(poly[0], Vector2.ZERO)
			for p in poly:
				box = box.expand(p)
			# Ciscos soltos e a sombra solta de algumas artes não ganham contorno.
			if box.get_area() < size.x * size.y * 0.004 or box.size.y < size.y * 0.06:
				continue
			var normal := PackedVector2Array()
			for p in poly:
				normal.append(p / size)
			out.append(normal)
		_outline_cache[texture] = out
	return _outline_cache[texture]


## Pulso de resistência de STURDY ao segurar um COUNTER sem ser interrompido (L1020-1045 do HTML canônico).
func play_sturdy_hold(unit: BattleUnit) -> float:
	var g := unit_geom(unit)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := unit.is_player
	var is_zahav := unit.sturdy_zahav
	var pal := palette_for(&"stone", is_zahav)
	var key := StringName("sturdy_h_%d" % int(time * 1000.0))
	return add_effect(STURDY_HOLD_DUR, func(_fx: Node2D, t: float) -> void:
		var p := minf(1.0, t / STURDY_HOLD_DUR)
		var al := 1.0 - p
		var f_idx := boil_index(t)
		_local(c, k)
		var rad := 28.0 + p * 44.0
		var arc := PackedVector2Array()
		for i in 13:
			var a := -PI * 0.90 + (float(i) / 12.0) * PI * 1.80
			arc.append(Vector2(cos(a) * rad * (1.45 if ally else 1.05), sin(a) * rad * (0.68 if ally else 1.05)))
		draw_sketch_line(arc, f_idx + 73, pal.hi, 3.2 if is_zahav else 2.5, 2.0, al)
		draw_sketch_line(arc, f_idx + 79, pal.accent, 1.8, 2.5, al)
		for i in 6:
			var a := (float(i) / 6.0) * TAU + 0.3
			var r1 := 18.0 + p * 26.0
			var r2 := r1 + 18.0
			var ys := 0.68 if ally else 1.0
			draw_sketch_line(PackedVector2Array([Vector2(cos(a) * r1, sin(a) * r1 * ys), Vector2(cos(a) * r2, sin(a) * r2 * ys)]), f_idx + i * 13, pal.hi, 2.0, 1.4, al)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var p := minf(1.0, t / STURDY_HOLD_DUR)
			var env := pow(1.0 - p, 1.3)
			_sturdy_pulse[unit.id] = env
			set_field(key, {"mode": 0, "cx": c.x, "cy": c.y, "rx": (74.0 + p * 28.0) * k, "ry": (52.0 + p * 18.0) * k, "env": env * 0.85, "pal": pal, "profile": &"v4", "free": ally})
			if t < 0.16:
				camera_shake(4.0, 0.06),
		func(_fx: Node2D) -> void:
			clear_field(key)
			_sturdy_pulse.erase(unit.id))


## Estilhaçamento de STURDY quando o escudo bloqueia um efeito debilitante e se consome no processo.
func play_sturdy_break(unit: BattleUnit, is_zahav: bool = false) -> float:
	var g := unit_geom(unit)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := unit.is_player
	var zahav := is_zahav or unit.sturdy_zahav
	var pal := palette_for(&"stone", zahav)
	var shards: Array = []
	for i in 8:
		var a := (float(i) / 8.0) * TAU + (sketch_hash(float(i * 19)) - 0.5) * 0.3
		var sp := 85.0 + sketch_hash(float(i * 31)) * 120.0
		shards.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 28.0, "rx": 9.0 + sketch_hash(float(i * 11)) * 6.0, "ry": 7.0 + sketch_hash(float(i * 23)) * 5.0, "rot": a, "vr": (sketch_hash(float(i * 13)) - 0.5) * 9.0, "seed": i * 17 + 9})
	var key := StringName("sturdy_b_%d" % int(time * 1000.0))
	return add_effect(STURDY_BREAK_DUR, func(_fx: Node2D, t: float) -> void:
		var p := minf(1.0, t / STURDY_BREAK_DUR)
		var al := 1.0 - p
		var f_idx := boil_index(t)
		_local(c, k)
		for sh in shards:
			var pos := Vector2(float(sh.vx) * t, float(sh.vy) * t + 220.0 * t * t)
			_draw_rock_plate(pos, float(sh.rx), float(sh.ry), float(sh.rot) + float(sh.vr) * t, int(sh.seed), f_idx, pal, zahav, al)
		_unlocal(),
		func(_fx: Node2D, t: float) -> void:
			var p := minf(1.0, t / STURDY_BREAK_DUR)
			var env := pow(1.0 - p, 1.4)
			set_field(key, {"mode": 0, "cx": c.x, "cy": c.y, "rx": (68.0 + p * 34.0) * k, "ry": (52.0 + p * 22.0) * k, "env": env * 0.78, "pal": pal, "profile": &"v4", "free": ally})
			if t < 0.14:
				camera_shake(5.5, 0.08),
		func(_fx: Node2D) -> void:
			clear_field(key))


# ====================================================================================================================
# D-220 (Lote 5): Thunder Call, Soul Leech e Ember Ignoma [ZAHAV de Mazik] — Dual Inimigos + Cartões 256×52 (×0.72)
# ====================================================================================================================

const HIT_SOUL_LEECH := 0.36


static func thunder_hit_age(target_idx: int, bolt_idx: int) -> float:
	return 0.06 + float(maxi(0, target_idx)) * 0.16 + (0.22 if bolt_idx == 0 else 0.38)


static func ember_ignoma_hit_age(target_idx: int) -> float:
	return 0.06 + float(maxi(0, target_idx)) * 0.14 + 0.42


func _log_top_d() -> float:
	return hud.BATTLE_LOG_RECT.position.y * DESIGN_SCALE if hud != null else 450.0


func _log_bottom_d() -> float:
	return (hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE + 2.0) if hud != null else 506.0


func _in_log_band_d(y: float, pad: float = 0.0) -> bool:
	return y >= (_log_top_d() - pad) and y <= (_log_bottom_d() + pad)


## Desenha uma linha rabiscada pulando a faixa do Battle Log (`0 px` sobre BATTLE_LOG_RECT).
func _draw_sketch_line_outside_log(pts: PackedVector2Array, f_idx: int, col: Color, line_w: float, jitter: float, alpha: float) -> void:
	if pts.size() < 2:
		return
	var jpts := sketchy_pts(pts, f_idx, jitter)
	var lt := _log_top_d()
	var lb := _log_bottom_d()
	var dcol := Color(col, col.a * alpha)
	for i in range(jpts.size() - 1):
		var a := jpts[i]
		var b := jpts[i + 1]
		var a_in := a.y >= lt and a.y <= lb
		var b_in := b.y >= lt and b.y <= lb
		if a_in and b_in:
			continue
		if a_in or b_in:
			var edge := lt if (a.y < lt or b.y < lt) else lb
			var dy := b.y - a.y
			var u := clampf((edge - a.y) / dy, 0.0, 1.0) if absf(dy) > 0.001 else 0.5
			var cut := a.lerp(b, u)
			if a_in:
				draw_line(cut, b, dcol, line_w, false)
			else:
				draw_line(a, cut, dcol, line_w, false)
		elif (a.y < lt and b.y > lb) or (a.y > lb and b.y < lt):
			var dy := b.y - a.y
			var u1 := clampf((lt - a.y) / dy, 0.0, 1.0)
			var u2 := clampf((lb - a.y) / dy, 0.0, 1.0)
			if a.y < lt:
				draw_line(a, a.lerp(b, u1), dcol, line_w, false)
				draw_line(a.lerp(b, u2), b, dcol, line_w, false)
			else:
				draw_line(a, a.lerp(b, u2), dcol, line_w, false)
				draw_line(a.lerp(b, u1), b, dcol, line_w, false)
		else:
			draw_line(a, b, dcol, line_w, false)


# ---- D-220 #1: THUNDER CALL (3T MAGI, STORM 1–2 raios) --------------------------------------------------------
func play_thunder_call(_caster: BattleUnit, targets: Array, bolt_counts: Dictionary = {}) -> float:
	var units: Array[BattleUnit] = []
	var geoms: Array = []
	var counts: Array[int] = []
	for u in targets:
		if u is BattleUnit and (u as BattleUnit).is_alive():
			var bu := u as BattleUnit
			units.append(bu)
			geoms.append(unit_geom(bu))
			counts.append(clampi(int(bolt_counts.get(bu.id, 1)), 1, 2))
	if units.is_empty():
		return -1.0
	var pal := palette_for(&"thunder", false)
	var dur := maxf(1.65, thunder_hit_age(units.size() - 1, 1) + 0.85)
	var sparks: Array = []
	for i in 8:
		var ang := (float(i) / 8.0) * TAU + sketch_hash(float(i * 13)) * 0.4
		var spd := 62.0 + sketch_hash(float(i * 29)) * 90.0
		sparks.append({"vx": cos(ang) * spd, "vy": sin(ang) * spd - 16.0, "r": 2.8 + sketch_hash(float(i * 7)) * 3.4})
	return add_effect(dur, func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var log_bot := _log_bottom_d()
		for ui in units.size():
			var u := units[ui]
			var gg: Dictionary = geoms[ui]
			var c: Vector2 = gg.c
			var k: float = gg.k
			var ally := u.is_player
			var n_bolts := counts[ui]
			var t0 := 0.06 + float(ui) * 0.16
			var hit1 := thunder_hit_age(ui, 0)
			var hit2 := thunder_hit_age(ui, 1)
			var hit_last := hit2 if n_bolts >= 2 else hit1
			if qt < t0 or qt > hit_last + 0.65:
				continue
			var ally_min_y := log_bot + 3.5
			var sky_y: float
			var bolt_end_y: float
			if ally:
				var card: Rect2 = gg.get("card", Rect2(c - Vector2(120.0, 36.0), Vector2(240.0, 72.0)))
				sky_y = maxf(ally_min_y + 6.5, card.position.y + 8.0)
				bolt_end_y = clampf(card.end.y - 5.0, sky_y + 22.0, 616.0)
			else:
				sky_y = maxf(104.0, c.y - 122.0 * k)
				bolt_end_y = c.y + 12.0 * k
			var reach_h := maxf(24.0, bolt_end_y - sky_y)
			var fade := 1.0 if qt <= hit_last + 0.25 else clampf(1.0 - (qt - (hit_last + 0.25)) / 0.40, 0.0, 1.0)
			var gdy := (4.5 if ally else 9.0) * k
			var gash := PackedVector2Array([
				Vector2(c.x - 40.0 * k, sky_y), Vector2(c.x - 15.0 * k, maxf(ally_min_y, sky_y - gdy) if ally else sky_y - gdy),
				Vector2(c.x + 8.0 * k, maxf(ally_min_y, sky_y - gdy * 0.7) if ally else sky_y - gdy * 0.7), Vector2(c.x + 40.0 * k, sky_y + 2.0),
				Vector2(c.x + 17.0 * k, sky_y + gdy), Vector2(c.x - 14.0 * k, sky_y + gdy * 0.8),
			])
			draw_sketch_shape(gash, f_idx + ui * 5 + 1, pal, (1.6 if ally else 2.6) * k, FILL_BODY, maxf(1.4, 2.0 * k), fade)
			var b1_on := qt >= t0 + 0.14 and qt <= hit1 + 0.34
			var b2_on := n_bolts >= 2 and qt >= hit2 - 0.08 and qt <= hit2 + 0.36
			for bi in 2:
				if (bi == 0 and not b1_on) or (bi == 1 and not b2_on):
					continue
				var ox := (16.0 * k) if bi == 1 else 0.0
				var b_age := qt - (hit1 if bi == 0 else hit2)
				var ba := fade * (clampf(1.0 - maxf(0.0, b_age) / 0.36, 0.2, 1.0))
				var seed_off := ui * 17 + bi * 13 + 3
				var left := PackedVector2Array()
				var right: Array[Vector2] = []
				var steps := 6
				for si in range(steps + 1):
					var u_s := float(si) / float(steps)
					var zig := 0.0 if (si == 0 or si == steps) else (sketch_hash(float((f_idx + seed_off) * 19 + si * 11)) - 0.5) * 32.0 * k
					var hw := (1.0 - u_s * 0.58) * (7.5 if ally else 9.5) * k
					var px := c.x + ox + zig
					var raw_py := sky_y + 3.0 + u_s * maxf(16.0, reach_h - 3.0)
					var py := clampf(raw_py, ally_min_y, 617.0) if ally else raw_py
					left.append(Vector2(px - hw, py))
					right.push_front(Vector2(px + hw, py))
				var bolt_pts := left.duplicate()
				for rp in right:
					bolt_pts.append(rp)
				draw_sketch_shape(bolt_pts, f_idx + seed_off, pal, (1.6 if ally else 2.4) * k, FILL_BODY, maxf(1.4, 2.0 * k), ba)
				var bx := left[2].x + 6.0 * k
				var by := sky_y + reach_h * 0.42
				var dir_b := 1.0 if bi == 0 else -1.0
				var b_y1 := clampf(by + (12.0 if ally else 18.0) * k, ally_min_y, 617.0) if ally else (by + 18.0 * k)
				var b_y2 := clampf(by + (22.0 if ally else 34.0) * k, ally_min_y, 617.0) if ally else (by + 34.0 * k)
				draw_sketch_line(PackedVector2Array([
					Vector2(bx, clampf(by, ally_min_y, 617.0) if ally else by),
					Vector2(bx + dir_b * 22.0 * k, b_y1),
					Vector2(bx + dir_b * 34.0 * k, b_y2),
				]), f_idx + seed_off + 9, pal.hi, maxf(1.2, 1.8 * k), (1.4 if ally else 2.0) * k, ba)
			var sp_age := qt - hit1
			if sp_age >= 0.0 and sp_age < 0.48:
				var sa := clampf(1.0 - sp_age / 0.48, 0.0, 1.0)
				for si in sparks.size():
					var sp: Dictionary = sparks[si]
					var sx := c.x + float(sp.vx) * sp_age * k
					var sy := c.y + float(sp.vy) * sp_age * k + 110.0 * sp_age * sp_age * k
					if ally and (sy < ally_min_y + 2.0 or sy > 617.0):
						continue
					var sr := float(sp.r) * k
					draw_sketch_shape(PackedVector2Array([
						Vector2(sx - sr, sy), Vector2(sx + sr, sy - sr), Vector2(sx, sy + sr),
					]), f_idx + si + ui * 7, pal, 1.4 * k, FILL_BODY, maxf(1.2, 1.5 * k), sa),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var any_foe := false
			for ui in units.size():
				if not units[ui].is_player:
					any_foe = true
					break
			set_darken(sin(clampf(qt / dur, 0.0, 1.0) * PI) * 0.22 if any_foe else 0.0)
			var log_bot := _log_bottom_d()
			for ui in units.size():
				var u := units[ui]
				var gg: Dictionary = geoms[ui]
				var c: Vector2 = gg.c
				var k: float = gg.k
				var ally := u.is_player
				var n_bolts := counts[ui]
				var hit1 := thunder_hit_age(ui, 0)
				var hit2 := thunder_hit_age(ui, 1)
				var post1 := maxf(0.0, qt - hit1)
				var post2 := maxf(0.0, qt - hit2) if n_bolts >= 2 else 0.0
				var env1 := clampf(1.0 - post1 / 0.85, 0.0, 1.0) if qt >= hit1 else 0.0
				var env2 := clampf(1.0 - post2 / 0.85, 0.0, 1.0) if (n_bolts >= 2 and qt >= hit2) else 0.0
				var env := maxf(env1, env2)
				var key := StringName("th_%d" % ui)
				if env > 0.02:
					var spec := {"mode": 0, "cx": c.x, "cy": c.y, "rx": 78.0 * k, "ry": 64.0 * k, "env": env, "pal": pal, "profile": &"v4", "free": ally}
					if ally:
						spec["min_y"] = log_bot
					set_field(key, spec)
				else:
					clear_field(key)
				var inv := 1.0 if ((qt >= hit1 and post1 < 0.13) or (n_bolts >= 2 and qt >= hit2 and post2 < 0.13)) else 0.0
				drive_target_warp(u, maxf(env1 * 8.0, env2 * 10.0) * k, inv)
				if (qt >= hit1 and post1 < 0.16) or (n_bolts >= 2 and qt >= hit2 and post2 < 0.16):
					camera_shake(5.5, 0.10),
		func(_fx: Node2D) -> void: _release_all(units))


# ---- D-220 #2: SOUL LEECH (1T PHYS rework + cura 5 + floor(ATK/2) HP) ------------------------------------------
func play_soul_leech(caster: BattleUnit, target: BattleUnit) -> float:
	if target == null:
		return -1.0
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var src := _origin_of(caster)
	var pal := palette_for(&"blood", false)
	var splats: Array = []
	for i in 9:
		var ang := -PI + (float(i) / 8.0) * PI * 1.9 + (sketch_hash(float(i * 19)) - 0.5) * 0.25
		var sp := 68.0 + sketch_hash(float(i * 31)) * 110.0
		splats.append({"vx": cos(ang) * sp, "vy": sin(ang) * sp - 24.0, "r": 3.4 + sketch_hash(float(i * 13)) * 4.4})
	var strands: Array = []
	for i in 12:
		strands.append({
			"ox": (sketch_hash(float(i * 17)) - 0.5) * 34.0,
			"oy": (sketch_hash(float(i * 23)) - 0.5) * 34.0,
			"arc": (sketch_hash(float(i * 29)) - 0.5) * 68.0,
			"delay": 0.42 + (float(i) / 12.0) * 0.28,
			"life": 0.66,
		})
	return add_effect(DURATIONS[&"soul_leech"], func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var post := maxf(0.0, qt - HIT_SOUL_LEECH)
		var log_bot := _log_bottom_d()
		if qt < 1.24:
			var open_p := 1.0 - pow(clampf(qt / HIT_SOUL_LEECH, 0.0, 1.0), 2.0) if qt < HIT_SOUL_LEECH else minf(0.45, maxf(0.0, (post - 0.12) / 0.72))
			var ja := 1.0 if qt < 0.85 else clampf(1.0 - (qt - 0.85) / 0.39, 0.0, 1.0)
			var ys := 0.44 if ally else 1.0
			var jcy := clampf(c.y, log_bot + 28.0, 592.0) if ally else c.y
			var gap := (22.0 if ally else 48.0) * open_p * k
			var mw := (42.0 if ally else 48.0) * k
			var top_pts := PackedVector2Array([
				Vector2(c.x - mw * 1.10, jcy - gap - 18.0 * k * ys), Vector2(c.x - mw * 0.62, jcy - gap - 32.0 * k * ys),
				Vector2(c.x, jcy - gap - 36.0 * k * ys), Vector2(c.x + mw * 0.65, jcy - gap - 28.0 * k * ys), Vector2(c.x + mw * 1.12, jcy - gap - 14.0 * k * ys),
				Vector2(c.x + mw * 0.72, jcy - gap + 14.0 * k * ys), Vector2(c.x + mw * 0.36, jcy - gap - 2.0 * k * ys),
				Vector2(c.x + mw * 0.06, jcy - gap + 18.0 * k * ys), Vector2(c.x - mw * 0.28, jcy - gap - 2.0 * k * ys), Vector2(c.x - mw * 0.68, jcy - gap + 15.0 * k * ys),
			])
			var bot_pts := PackedVector2Array([
				Vector2(c.x - mw * 1.05, jcy + gap + 14.0 * k * ys), Vector2(c.x - mw * 0.64, jcy + gap - 14.0 * k * ys),
				Vector2(c.x - mw * 0.26, jcy + gap + 3.0 * k * ys), Vector2(c.x + mw * 0.08, jcy + gap - 16.0 * k * ys),
				Vector2(c.x + mw * 0.42, jcy + gap + 4.0 * k * ys), Vector2(c.x + mw * 0.76, jcy + gap - 12.0 * k * ys),
				Vector2(c.x + mw * 1.08, jcy + gap + 18.0 * k * ys), Vector2(c.x + mw * 0.56, jcy + gap + 32.0 * k * ys),
				Vector2(c.x, jcy + gap + 35.0 * k * ys), Vector2(c.x - mw * 0.60, jcy + gap + 30.0 * k * ys),
			])
			if ally:
				for pi in top_pts.size():
					top_pts[pi].y = clampf(top_pts[pi].y, log_bot + 4.0, 616.0)
				for pi in bot_pts.size():
					bot_pts[pi].y = clampf(bot_pts[pi].y, log_bot + 4.0, 616.0)
			draw_sketch_shape(top_pts, f_idx, pal, (1.6 if ally else 2.4) * k, FILL_BODY, maxf(1.5, 2.1 * k), ja)
			draw_sketch_shape(bot_pts, f_idx + 17, pal, (1.6 if ally else 2.4) * k, FILL_BODY, maxf(1.5, 2.1 * k), ja)
		if post > 0.0 and post < 0.72:
			var sa := clampf(1.0 - post / 0.72, 0.0, 1.0)
			for si in splats.size():
				var s: Dictionary = splats[si]
				var sx := c.x + float(s.vx) * post * k
				var sy := c.y + float(s.vy) * post * k + 150.0 * post * post * k
				if ally and (sy < log_bot + 4.0 or sy > 617.0):
					continue
				var sr := float(s.r) * k
				draw_sketch_shape(PackedVector2Array([
					Vector2(sx - sr, sy), Vector2(sx + sr, sy - sr * 0.8), Vector2(sx + sr * 0.4, sy + sr),
				]), f_idx + si, pal, 1.5 * k, FILL_BODY, maxf(1.2, 1.5 * k), sa)
		if post > 0.04:
			for si in strands.size():
				var st: Dictionary = strands[si]
				var lt := qt - float(st.delay)
				if lt < 0.0 or lt > float(st.life):
					continue
				var u := lt / float(st.life)
				var sx := c.x + float(st.ox) * k
				var sy := c.y + float(st.oy) * k
				var pts := PackedVector2Array()
				for p_i in 6:
					var ku := clampf(u - 0.22 + (float(p_i) / 5.0) * 0.28, 0.0, 1.0)
					pts.append(Vector2(lerpf(sx, src.x, ku), lerpf(sy, src.y, ku) + sin(ku * PI) * float(st.arc) * k))
				var st_a := sin(u * PI)
				_draw_sketch_line_outside_log(pts, f_idx + si * 7, pal.hi, maxf(1.4, 2.1 * k), 1.5 * k, st_a)
				_draw_sketch_line_outside_log(pts, f_idx + si * 7 + 3, pal.accent, maxf(1.1, 1.4 * k), 1.9 * k, st_a)
		if qt >= 0.84 and qt < 1.38:
			var ra := clampf(1.0 - (qt - 0.84) / 0.54, 0.0, 1.0)
			var rr := (14.0 + (1.0 - ra) * 26.0) * k
			var ring := PackedVector2Array()
			for ri in 10:
				var a := (float(ri) / 10.0) * TAU
				ring.append(Vector2(src.x + cos(a) * rr, src.y + sin(a) * rr * 0.65))
			draw_sketch_shape(ring, f_idx + 41, pal, 1.6 * k, Color(0, 0, 0, 0), 1.6, ra),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var post := maxf(0.0, qt - HIT_SOUL_LEECH)
			var env := clampf(1.0 - post / 1.02, 0.0, 1.0) if qt >= HIT_SOUL_LEECH else clampf(qt / HIT_SOUL_LEECH, 0.0, 1.0) * 0.65
			set_darken(0.18 if (not ally and qt < 1.38) else 0.0)
			var spec := {"mode": 0, "cx": c.x, "cy": c.y, "rx": 86.0 * k, "ry": 66.0 * k, "env": env, "pal": pal, "profile": &"v4", "free": ally}
			if ally:
				spec["min_y"] = _log_bottom_d()
			set_field(&"s_leech", spec)
			drive_target_warp(target, env * 9.5 * k, 1.0 if (qt >= HIT_SOUL_LEECH and post < 0.14) else 0.0)
			if qt >= HIT_SOUL_LEECH and post < 0.18:
				camera_shake(5.0, 0.10),
		func(_fx: Node2D) -> void: _release_all([target]))


# ---- D-220 #3: EMBER IGNOMA [ZAHAV de Mazik] (3T MAGI, #ffd84a inato, DETONATE, ZERO hebraico) ----------------
func play_ember_ignoma(caster: BattleUnit, targets: Array, detonated_ids: Array = []) -> float:
	var units: Array[BattleUnit] = []
	var geoms: Array = []
	for u in targets:
		if u is BattleUnit and (u as BattleUnit).is_alive():
			var bu := u as BattleUnit
			units.append(bu)
			geoms.append(unit_geom(bu))
	if units.is_empty():
		return -1.0
	var src := _origin_of(caster)
	var pal := palette_for(&"fire", true)
	var dur := maxf(1.90, ember_ignoma_hit_age(units.size() - 1) + 1.05)
	var embers: Array = []
	for i in 12:
		var ang := -PI + (float(i) / 11.0) * PI * 1.9
		var spd := 75.0 + sketch_hash(float(i * 37)) * 115.0
		embers.append({"vx": cos(ang) * spd, "vy": sin(ang) * spd - 30.0, "r": 3.2 + sketch_hash(float(i * 11)) * 4.2})
	return add_effect(dur, func(_fx: Node2D, t: float) -> void:
		var qt := _q(t)
		var f_idx := boil_index(t)
		var log_bot := _log_bottom_d()
		for ui in units.size():
			var u := units[ui]
			var gg: Dictionary = geoms[ui]
			var c: Vector2 = gg.c
			var k: float = gg.k
			var ally := u.is_player
			var is_det := detonated_ids.has(u.id)
			var t0 := 0.06 + float(ui) * 0.14
			var hit_i := ember_ignoma_hit_age(ui)
			var arc_h := (42.0 if ally else (52.0 + float(ui) * 14.0)) * k
			if qt < hit_i:
				continue
			var post := qt - hit_i
			var base_y := clampf(c.y + 18.0 * k, log_bot + 44.0, 602.0) if ally else c.y
			if post < 1.15:
				var pp := post / 1.15
				var fa := clampf(1.0 - pp * 0.85, 0.0, 1.0)
				if ally:
					draw_sketch_flame(c.x, base_y - post * 5.0 * k, (0.64 - pp * 0.18) * k, f_idx + ui * 7, pal, pal.deep, fa, &"v4")
					draw_sketch_flame(c.x - 22.0 * k, base_y + 4.0 - post * 4.0 * k, 0.44 * k, f_idx + ui * 7 + 9, pal, pal.deep, fa, &"v4")
					draw_sketch_flame(c.x + 22.0 * k, base_y + 5.0 - post * 4.0 * k, 0.46 * k, f_idx + ui * 7 + 17, pal, pal.deep, fa, &"v4")
				else:
					draw_sketch_flame(c.x, base_y - post * 22.0 * k, (1.15 - pp * 0.45) * k, f_idx + ui * 7, pal, pal.deep, fa, &"v4")
					draw_sketch_flame(c.x - 26.0 * k, base_y + 6.0 * k - post * 16.0 * k, 0.68 * k, f_idx + ui * 7 + 9, pal, pal.deep, fa, &"v4")
					draw_sketch_flame(c.x + 26.0 * k, base_y + 8.0 * k - post * 18.0 * k, 0.72 * k, f_idx + ui * 7 + 17, pal, pal.deep, fa, &"v4")
			if is_det and post >= 0.06 and post < 0.78:
				var d_age := post - 0.06
				var dp := d_age / 0.72
				var da := clampf(1.0 - dp, 0.0, 1.0)
				var rad := ((18.0 + dp * 26.0) if ally else (24.0 + dp * 52.0)) * k
				var ry_mul := 0.56 if ally else 0.78
				var dcy := clampf(c.y, log_bot + 26.0, 594.0) if ally else c.y
				var ring := PackedVector2Array()
				for ri in 16:
					var a := (float(ri) / 16.0) * TAU + float(f_idx) * 0.05
					var rr := rad * (1.0 if ri % 2 == 0 else 0.58)
					var ry := dcy + sin(a) * rr * ry_mul
					if ally:
						ry = clampf(ry, log_bot + 4.0, 616.0)
					ring.append(Vector2(c.x + cos(a) * rr, ry))
				draw_sketch_shape(ring, f_idx + 23 + ui * 11, pal, (1.8 if ally else 2.8) * k, pal.deep if dp < 0.30 else Color(0, 0, 0, 0), maxf(1.4, 2.2 * k), da)
				for ei in embers.size():
					var em: Dictionary = embers[ei]
					var ex := c.x + float(em.vx) * d_age * k
					var ey := dcy + float(em.vy) * d_age * k + 140.0 * d_age * d_age * k
					if ally and (ey < log_bot + 4.0 or ey > 617.0):
						continue
					var er := float(em.r) * k
					draw_sketch_shape(PackedVector2Array([
						Vector2(ex - er, ey), Vector2(ex + er, ey - er), Vector2(ex, ey + er),
					]), f_idx + ei + ui * 13, pal, 1.5 * k, pal.deep, maxf(1.2, 1.5 * k), da),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var any_foe := false
			for u in units:
				if not u.is_player:
					any_foe = true
					break
			set_darken(0.20 if (any_foe and qt < dur - 0.35) else 0.0)
			var log_bot := _log_bottom_d()
			for ui in units.size():
				var u := units[ui]
				var gg: Dictionary = geoms[ui]
				var c: Vector2 = gg.c
				var k: float = gg.k
				var ally := u.is_player
				var is_det := detonated_ids.has(u.id)
				var t0 := 0.06 + float(ui) * 0.14
				var hit_i := ember_ignoma_hit_age(ui)
				var arc_h := (42.0 if ally else (52.0 + float(ui) * 14.0)) * k
				var key := StringName("eign_%d" % ui)
				if qt >= t0 and qt < hit_i:
					var p := clampf((qt - t0) / maxf(0.01, hit_i - t0), 0.0, 1.0)
					var bp := Vector2(lerpf(src.x, c.x, p), lerpf(src.y, c.y, p) - sin(p * PI) * arc_h)
					var over_cards := bp.y >= log_bot
					if _in_log_band_d(bp.y, 12.0 * k):
						clear_field(key)
					else:
						var fspec := {"mode": 0, "cx": bp.x, "cy": bp.y, "rx": 52.0 * k, "ry": 44.0 * k, "env": 0.68, "pal": pal, "profile": &"v4", "free": over_cards}
						if over_cards:
							fspec["min_y"] = log_bot
						set_field(key, fspec)
				elif qt >= hit_i and qt < hit_i + 1.05:
					var post := qt - hit_i
					var env := clampf(1.0 - post / 1.05, 0.0, 1.0)
					var spec := {"mode": 0, "cx": c.x, "cy": c.y, "rx": 86.0 * k, "ry": 66.0 * k, "env": env, "pal": pal, "profile": &"v4", "free": ally}
					if ally:
						spec["min_y"] = log_bot
					set_field(key, spec)
					var inv := 1.0 if (post < 0.13 or (is_det and post >= 0.06 and post < 0.19)) else 0.0
					drive_target_warp(u, (9.0 if is_det else 8.0) * env * k, inv)
					if post < 0.18:
						camera_shake(6.0, 0.10)
				else:
					clear_field(key)
					drive_target_warp(u, 0.0, 0.0),
		func(_fx: Node2D) -> void: _release_all(units),
		Callable(),
		func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			for ui in units.size():
				var u := units[ui]
				var gg: Dictionary = geoms[ui]
				var c: Vector2 = gg.c
				var k: float = gg.k
				var ally := u.is_player
				var t0 := 0.06 + float(ui) * 0.14
				var hit_i := ember_ignoma_hit_age(ui)
				if qt < t0 or qt >= hit_i:
					continue
				var arc_h := (42.0 if ally else (52.0 + float(ui) * 14.0)) * k
				var p := clampf((qt - t0) / maxf(0.01, hit_i - t0), 0.0, 1.0)
				var p2 := maxf(0.0, p - 0.10)
				var bp := Vector2(lerpf(src.x, c.x, p), lerpf(src.y, c.y, p) - sin(p * PI) * arc_h)
				var tp := Vector2(lerpf(src.x, c.x, p2), lerpf(src.y, c.y, p2) - sin(p2 * PI) * arc_h)
				_draw_sketch_flame_on(canvas, tp.x, tp.y, 0.55 * k, f_idx + ui * 5 + 5, pal, pal.deep, 0.65, &"v4")
				_draw_sketch_flame_on(canvas, bp.x, bp.y, 1.0 * k, f_idx + ui * 5, pal, pal.deep, 0.98, &"v4"))


# ---- D-222 Lote 6A: Helpers compartilhados + HOWL, PRIMAL ROAR [ZAHAV], MEND ---------------------------------

static func _e_in(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return c * c * c


static func _e_out(u: float) -> float:
	var c := 1.0 - clampf(u, 0.0, 1.0)
	return 1.0 - c * c * c


static func _e_io(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5


static func _e_back(u: float) -> float:
	var c := clampf(u, 0.0, 1.0) - 1.0
	var s := 1.70158
	return 1.0 + (s + 1.0) * c * c * c + s * c * c


func _draw_sketch_line_on(canvas: CanvasItem, pts: PackedVector2Array, f_idx: int, col: Color,
		line_w: float = 2.0, jitter: float = 1.6, alpha: float = 1.0) -> void:
	if pts.size() < 2 or alpha <= 0.01:
		return
	var jpts := sketchy_pts(pts, f_idx, jitter)
	canvas.draw_polyline(jpts, Color(col, col.a * alpha), line_w, false)


func _draw_ring_poly_on(canvas: CanvasItem, cx: float, cy: float, rx: float, ry: float, spikes: int,
		rot: float, f_idx: int, pal: Dictionary, k: float, jitter: float = 2.2, line_w: float = 2.0, alpha: float = 1.0) -> void:
	var pts := PackedVector2Array()
	var total := spikes * 2
	for i in total:
		var a := (float(i) / float(total)) * TAU + rot
		var m := 1.0 if i % 2 == 0 else 0.78
		pts.append(Vector2(cx + cos(a) * rx * m, cy + sin(a) * ry * m))
	_draw_sketch_shape_on(canvas, pts, f_idx, pal, jitter * k, Color(0, 0, 0, 0), maxf(1.4, line_w * k), alpha)


func _draw_atk_chevron_on(canvas: CanvasItem, cx: float, cy: float, sc: float, f_idx: int,
		pal: Dictionary, k: float, alpha: float = 1.0) -> void:
	var s := sc * k
	var pts := PackedVector2Array([
		Vector2(cx - 10.0 * s, cy + 5.0 * s),
		Vector2(cx, cy - 11.0 * s),
		Vector2(cx + 10.0 * s, cy + 5.0 * s),
		Vector2(cx + 4.0 * s, cy + 5.0 * s),
		Vector2(cx + 4.0 * s, cy + 14.0 * s),
		Vector2(cx - 4.0 * s, cy + 14.0 * s),
		Vector2(cx - 4.0 * s, cy + 5.0 * s),
	])
	_draw_sketch_shape_on(canvas, pts, f_idx, pal, 1.5 * k, FILL_BODY, maxf(1.3, 1.8 * k), alpha)


func _draw_grotesque_maw_on(canvas: CanvasItem, cx: float, cy: float, open_p: float, sc: float, f_idx: int,
		pal: Dictionary, mode: StringName = &"howl", alpha: float = 1.0, venom_drip: float = 0.0,
		smear: float = 0.0, t_sec: float = 0.0) -> void:
	if alpha <= 0.01:
		return
	var op := clampf(open_p, 0.06, 1.35)
	var is_roar := mode == &"roar"
	var is_bite := mode == &"bite"
	var hw := (50.0 if is_roar else (42.0 if is_bite else 40.0)) * sc * (0.86 + (1.0 - minf(1.0, op)) * 0.14)
	var hh := (10.0 + op * (40.0 if is_roar else 34.0)) * sc
	var cav_pts := PackedVector2Array([
		Vector2(cx - hw, cy),
		Vector2(cx - hw * 0.68, cy - hh * 0.80),
		Vector2(cx, cy - hh),
		Vector2(cx + hw * 0.68, cy - hh * 0.80),
		Vector2(cx + hw, cy),
		Vector2(cx + hw * 0.66, cy + hh * 0.82),
		Vector2(cx, cy + hh),
		Vector2(cx - hw * 0.66, cy + hh * 0.82),
	])
	_draw_sketch_shape_on(canvas, cav_pts, f_idx + 2, pal, 1.9 * sc, Color.BLACK, maxf(1.6, 2.3 * sc), alpha)
	var fang_mul := 1.45 if is_bite else (1.22 if is_roar else 1.05)
	var hi_col := Color(pal.hi as Color, (pal.hi as Color).a * alpha)
	var ink_col := Color(0.0, 0.0, 0.0, alpha)
	var tooth_w := maxf(1.3, 1.8 * sc)
	var upper: Array[Array] = [
		[-0.58, -0.74, 11.0, 20.0 * fang_mul],
		[-0.20, -0.88, 8.5, 12.0],
		[0.20, -0.88, 8.5, 12.0],
		[0.58, -0.74, 11.0, 20.0 * fang_mul],
	]
	for ti in upper.size():
		var td: Array = upper[ti]
		var bx := cx + hw * float(td[0])
		var by := cy + hh * float(td[1])
		var tw := float(td[2]) * sc
		var tl := minf(hh * 1.45, float(td[3]) * sc)
		var pts := sketchy_pts(PackedVector2Array([
			Vector2(bx - tw * 0.5, by), Vector2(bx + tw * 0.5, by), Vector2(bx, by + tl),
		]), f_idx + 50 + ti * 5, 0.9 * sc)
		_fill_poly_on(canvas, pts, hi_col)
		canvas.draw_polyline(_closed(pts), ink_col, tooth_w, false)
	var lower: Array[Array] = [
		[-0.42, 0.80, 10.0, 17.0 * fang_mul],
		[0.00, 0.90, 9.0, 13.0],
		[0.42, 0.80, 10.0, 17.0 * fang_mul],
	]
	for ti in lower.size():
		var td: Array = lower[ti]
		var bx := cx + hw * float(td[0])
		var by := cy + hh * float(td[1])
		var tw := float(td[2]) * sc
		var tl := minf(hh * 1.45, float(td[3]) * sc)
		var pts := sketchy_pts(PackedVector2Array([
			Vector2(bx - tw * 0.5, by), Vector2(bx + tw * 0.5, by), Vector2(bx, by - tl),
		]), f_idx + 80 + ti * 5, 0.9 * sc)
		_fill_poly_on(canvas, pts, hi_col)
		canvas.draw_polyline(_closed(pts), ink_col, tooth_w, false)
	# D-222 VENOM BITE: gotas de veneno nas pontas dos 2 caninos superiores.
	if is_bite and venom_drip > 0.05:
		for si in 2:
			var sxp := -0.58 if si == 0 else 0.58
			var tip_x := cx + hw * sxp
			var tip_y := cy + hh * -0.74 + minf(hh * 1.45, 20.0 * fang_mul * sc)
			var drop_y := tip_y + fmod(t_sec * 44.0 + float(si) * 9.0, 14.0) * sc * venom_drip
			var dr := 4.0 * sc * venom_drip
			var drop := PackedVector2Array([Vector2(tip_x, drop_y - dr * 1.3), Vector2(tip_x + dr * 0.85, drop_y),
				Vector2(tip_x, drop_y + dr), Vector2(tip_x - dr * 0.85, drop_y)])
			_draw_sketch_shape_on(canvas, drop, f_idx + 120 + si * 7, pal, 0.8 * sc, pal.accent, maxf(1.2, 1.4 * sc), alpha)
	# Risco de impacto ao fechar a mordida.
	if is_bite and smear > 0.05:
		for si in 2:
			var bx := cx + hw * (-0.58 if si == 0 else 0.58)
			_draw_sketch_line_on(canvas, PackedVector2Array([Vector2(bx, cy - 32.0 * sc), Vector2(bx, cy + 32.0 * sc)]),
				f_idx + 140 + si * 5, pal.hi, maxf(1.6, 2.8 * sc), 1.6 * sc, smear * alpha)


func play_howl(target: BattleUnit) -> float:
	if target == null:
		return -1.0
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var pal := palette_for(&"howl", false)
	var dur: float = DURATIONS[&"howl"]
	var shards: Array = []
	for i in 12:
		var ang := (float(i) / 12.0) * TAU + (sketch_hash(float(i * 17)) - 0.5) * 0.25
		var spd := 72.0 + sketch_hash(float(i * 29)) * 96.0
		shards.append({"vx": cos(ang) * spd, "vy": sin(ang) * spd, "r": 2.6 + sketch_hash(float(i * 11)) * 2.8})
	return add_effect(dur, Callable(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_HOWL)
			var env := maxf(0.0, 1.0 - post / 1.45) if post > 0.0 else _e_in(qt / HIT_HOWL) * 0.65
			var shake := (1.0 - post / 0.36) * 6.5 * k * (1.0 if f_idx % 2 == 0 else -1.0) if (post > 0.0 and post < 0.36) else 0.0
			set_darken(0.20 if (not ally and qt < 1.90) else 0.0)
			var log_bot := _log_bottom_d()
			var cy := clampf(c.y, log_bot + 26.0, 594.0) if ally else (c.y - 6.0)
			if env > 0.02:
				var fspec := {"mode": 0, "cx": c.x + shake, "cy": cy, "rx": 98.0 * k, "ry": (54.0 if ally else 72.0) * k,
					"env": env, "pal": pal, "profile": &"v4", "free": ally}
				if ally:
					fspec["min_y"] = log_bot
				set_field(&"howl_f", fspec)
			else:
				clear_field(&"howl_f")
			var warp_amp := maxf(0.0, 1.0 - post / 0.75) * 6.5 * k if post > 0.0 else 0.0
			drive_target_warp(target, warp_amp, 1.0 if (post > 0.0 and post < 0.10) else 0.0)
			if post > 0.0 and post < 0.16 and not ally:
				camera_shake(4.5, 0.08),
		func(_fx: Node2D) -> void: _release_all([target]),
		Callable(),
		func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_HOWL)
			var log_bot := _log_bottom_d()
			var shake := (1.0 - post / 0.36) * 6.5 * k * (1.0 if f_idx % 2 == 0 else -1.0) if (post > 0.0 and post < 0.36) else 0.0
			var cx := c.x + shake
			var maw_sc := minf(k * 0.50, 29.0 / 49.1) if ally else (k * 0.92)
			var cy := clampf(c.y, log_bot + 40.0, 588.0) if ally else (c.y - 6.0)
			var open_p := 0.0
			if qt < 0.24:
				open_p = 0.14 - _e_io(qt / 0.24) * 0.08
			elif qt < 0.52:
				open_p = 0.06 + _e_back((qt - 0.24) / 0.28) * 1.04
			elif qt < 1.32:
				open_p = 1.05 + sin((qt - 0.52) * 32.0) * 0.10
			elif qt < 1.68:
				open_p = maxf(0.0, 1.05 * (1.0 - _e_in((qt - 1.32) / 0.36)))
			for w in 3:
				var lt := post - float(w) * 0.22
				if lt <= 0.0 or lt > 0.90:
					continue
				var u := _e_out(lt / 0.90)
				var rx := (48.0 + u * 86.0) * k
				var ry := ((22.0 + u * 24.0) if ally else (32.0 + u * 54.0)) * k
				_draw_ring_poly_on(canvas, cx, cy, rx, ry, 10, float(w) * 0.3 + float(f_idx) * 0.04,
					f_idx + w * 13, pal, k, 2.2, 2.2 - u * 0.9, maxf(0.0, 1.0 - u))
			if qt < 1.68:
				var ma := _e_out(qt / 0.12) if qt < 0.12 else (1.0 - (qt - 1.45) / 0.23 if qt > 1.45 else 1.0)
				_draw_grotesque_maw_on(canvas, cx, cy, open_p, maw_sc, f_idx, pal, &"howl", clampf(ma, 0.0, 1.0))
			if post > 0.16 and post < 1.62:
				var p := (post - 0.16) / 1.46
				var ca := sin(p * PI)
				var ch_rise := (14.0 if ally else 26.0) * k * p
				_draw_atk_chevron_on(canvas, cx - 52.0 * k, cy - (6.0 if ally else 12.0) * k - ch_rise, 0.72 if ally else 0.80, f_idx + 5, pal, k, ca)
				_draw_atk_chevron_on(canvas, cx + 52.0 * k, cy - (8.0 if ally else 16.0) * k - ch_rise * 1.12, 0.78 if ally else 0.90, f_idx + 21, pal, k, ca)
				if p <= 0.62:
					for si in shards.size():
						var s: Dictionary = shards[si]
						var sx := cx + float(s.vx) * post * 0.8 * k
						var sy := cy + float(s.vy) * post * (0.45 if ally else 0.8) * k
						if ally and (sy < log_bot + 3.0 or sy > 618.0):
							continue
						var r := float(s.r) * k
						_draw_sketch_shape_on(canvas, PackedVector2Array([
							Vector2(sx - r, sy), Vector2(sx + r, sy - r * 0.6), Vector2(sx, sy + r),
						]), f_idx + si, pal, 1.3 * k, FILL_BODY, maxf(1.1, 1.4 * k), ca))


func play_primal_roar(caster: BattleUnit, team: Array) -> float:
	var units: Array[BattleUnit] = []
	var geoms: Array = []
	if caster != null and caster.is_alive():
		units.append(caster)
	for u in team:
		if u is BattleUnit and (u as BattleUnit).is_alive() and not units.has(u):
			units.append(u as BattleUnit)
	if units.is_empty():
		return -1.0
	for u in units:
		geoms.append(unit_geom(u))
	var pal := palette_for(&"howl", true)
	var dur: float = DURATIONS[&"primal_roar"]
	return add_effect(dur, Callable(),
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_PRIMAL_ROAR)
			var wave_t := maxf(0.0, qt - 0.80)
			var env := maxf(0.0, 1.0 - post / 1.75) if post > 0.0 else _e_in(qt / HIT_PRIMAL_ROAR) * 0.78
			var shake := (1.0 - post / 0.45) * 9.0 * float(geoms[0].k) * (1.0 if f_idx % 2 == 0 else -1.0) if (post > 0.0 and post < 0.45) else 0.0
			var any_foe := false
			for u in units:
				if not u.is_player:
					any_foe = true
					break
			set_darken(0.25 if (any_foe and qt < 2.20) else 0.0)
			var log_bot := _log_bottom_d()
			for ui in units.size():
				var u := units[ui]
				var gg: Dictionary = geoms[ui]
				var is_main := ui == 0
				var uc: Vector2 = gg.c
				var uk: float = gg.k
				var ally := u.is_player
				var cy := clampf(uc.y, log_bot + 26.0, 594.0) if ally else (uc.y - 4.0)
				var u_env := env if is_main else maxf(0.0, env - 0.25)
				var key := StringName("primal_%d" % ui)
				if u_env > 0.02:
					var spec := {"mode": 0, "cx": uc.x + (shake if is_main else 0.0), "cy": cy,
						"rx": (128.0 if is_main else 80.0) * uk, "ry": ((52.0 if is_main else 42.0) if ally else (92.0 if is_main else 60.0)) * uk,
						"env": u_env, "pal": pal, "profile": &"v4", "free": ally}
					if ally:
						spec["min_y"] = log_bot
					set_field(key, spec)
				else:
					clear_field(key)
				var w_amp := (maxf(0.0, 1.0 - post / 0.85) * 9.5 * uk if post > 0.0 else 0.0) if is_main else (maxf(0.0, 1.0 - wave_t / 0.70) * 6.5 * uk if wave_t > 0.0 else 0.0)
				var inv := 1.0 if ((is_main and post > 0.0 and post < 0.14) or (not is_main and wave_t > 0.0 and wave_t < 0.12)) else 0.0
				drive_target_warp(u, w_amp, inv)
			if any_foe and post > 0.0 and post < 0.25:
				camera_shake(6.5, 0.12),
		func(_fx: Node2D) -> void: _release_all(units),
		Callable(),
		func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_PRIMAL_ROAR)
			var wave_t := maxf(0.0, qt - 0.80)
			var log_bot := _log_bottom_d()
			var gg0: Dictionary = geoms[0]
			var c0: Vector2 = gg0.c
			var k0: float = gg0.k
			var ally0 := units[0].is_player
			var shake := (1.0 - post / 0.45) * 9.0 * k0 * (1.0 if f_idx % 2 == 0 else -1.0) if (post > 0.0 and post < 0.45) else 0.0
			var cx0 := c0.x + shake
			var maw_sc0 := minf(k0 * 0.52, 31.0 / 62.0) if ally0 else (k0 * 1.04)
			var cy0 := clampf(c0.y, log_bot + 40.0, 588.0) if ally0 else (c0.y - 4.0)
			var open_p := 0.0
			if qt < 0.28:
				open_p = 0.16 - _e_io(qt / 0.28) * 0.10
			elif qt < 0.58:
				open_p = 0.06 + _e_back((qt - 0.28) / 0.30) * 1.18
			elif qt < 1.55:
				open_p = 1.18 + sin((qt - 0.58) * 34.0) * 0.12
			elif qt < 1.92:
				open_p = maxf(0.0, 1.18 * (1.0 - _e_in((qt - 1.55) / 0.37)))
			for w in 4:
				var lt := post - float(w) * 0.17
				if lt <= 0.0 or lt > 1.05:
					continue
				var u := _e_out(lt / 1.05)
				var rx := (52.0 + u * 270.0) * k0
				var ry := ((20.0 + u * 24.0) if ally0 else (34.0 + u * 96.0)) * k0
				_draw_ring_poly_on(canvas, cx0, cy0, rx, ry, 14, float(w) * 0.25 + float(f_idx) * 0.04,
					f_idx + w * 11, pal, k0, 2.8, 2.6 - u * 0.8, maxf(0.0, 1.0 - u))
			if post > 0.12 and post < 1.32:
				var arc_a := sin(((post - 0.12) / 1.20) * PI)
				for ui in range(1, units.size()):
					var gg_u: Dictionary = geoms[ui]
					var uc: Vector2 = gg_u.c
					var u_ally := units[ui].is_player
					var ucy := clampf(uc.y, log_bot + 32.0, 588.0) if u_ally else (uc.y - 4.0)
					var mid_x := (cx0 + uc.x) * 0.5
					var arc_y := (cy0 + ucy) * 0.5 + (8.0 if ally0 else (-20.0 if ui == 1 else 20.0)) * k0
					_draw_sketch_line_on(canvas, PackedVector2Array([
						Vector2(cx0, cy0), Vector2(mid_x, arc_y), Vector2(uc.x, ucy),
					]), f_idx + ui * 9, pal.hi, maxf(1.5, 2.5 * k0), 2.4 * k0, arc_a)
			if wave_t > 0.0 and wave_t < 1.50:
				var p := wave_t / 1.50
				var wa := sin(p * PI)
				for ui in units.size():
					var gg_u: Dictionary = geoms[ui]
					var uc: Vector2 = gg_u.c
					var uk: float = gg_u.k
					var u_ally := units[ui].is_player
					var ucx := uc.x + (shake if ui == 0 else 0.0)
					var ucy := cy0 if ui == 0 else (clampf(uc.y, log_bot + 32.0, 588.0) if u_ally else (uc.y - 4.0))
					_draw_ring_poly_on(canvas, ucx, ucy, (24.0 + p * 44.0) * uk, ((12.0 + p * 16.0) if u_ally else (16.0 + p * 32.0)) * uk,
						8, p * 2.0, f_idx + 29 + ui * 5, pal, uk, 2.0, 2.0, wa)
			if qt < 1.92:
				var ma := _e_out(qt / 0.12) if qt < 0.12 else (1.0 - (qt - 1.65) / 0.27 if qt > 1.65 else 1.0)
				_draw_grotesque_maw_on(canvas, cx0, cy0, open_p, maw_sc0, f_idx, pal, &"roar", clampf(ma, 0.0, 1.0))
			if wave_t > 0.0 and wave_t < 1.50:
				var p := wave_t / 1.50
				var wa := sin(p * PI)
				for ui in units.size():
					var gg_u: Dictionary = geoms[ui]
					var uc: Vector2 = gg_u.c
					var uk: float = gg_u.k
					var u_ally := units[ui].is_player
					var ucx := uc.x + (shake if ui == 0 else 0.0)
					var ucy := cy0 if ui == 0 else (clampf(uc.y, log_bot + 32.0, 588.0) if u_ally else (uc.y - 4.0))
					var ch_rise := (14.0 if u_ally else 28.0) * uk * p
					_draw_atk_chevron_on(canvas, ucx - (42.0 if ui == 0 else 28.0) * uk, ucy - (4.0 if u_ally else 8.0) * uk - ch_rise, 0.72 if u_ally else 0.84, f_idx + 5 + ui * 3, pal, uk, wa)
					_draw_atk_chevron_on(canvas, ucx + (42.0 if ui == 0 else 28.0) * uk, ucy - (8.0 if u_ally else 14.0) * uk - ch_rise * 1.18, 0.80 if u_ally else 0.96, f_idx + 17 + ui * 3, pal, uk, wa))


func play_mend(target: BattleUnit) -> float:
	if target == null:
		return -1.0
	var g := unit_geom(target)
	var c: Vector2 = g.c
	var k: float = g.k
	var ally := target.is_player
	var card_r: Rect2 = g.get("card", Rect2(c - Vector2(128.0, 26.0), Vector2(256.0, 52.0)))
	var pal := palette_for(&"mend", false)
	var pal_burn := {"hi": Color("ff9234"), "accent": Color("c94816")}
	var pal_bleed := {"hi": Color("efe6d5"), "accent": Color("a81c2e")}
	var dur: float = DURATIONS[&"mend"]
	var shards: Array = []
	for i in 10:
		var ang := -PI + (float(i) / 9.0) * PI * 1.9 + (sketch_hash(float(i * 19)) - 0.5) * 0.25
		var spd := 64.0 + sketch_hash(float(i * 31)) * 96.0
		shards.append({
			"ox": (sketch_hash(float(i * 41)) - 0.5) * (card_r.size.x * 0.75),
			"vx": cos(ang) * spd, "vy": sin(ang) * spd - 20.0,
			"r": 3.0 + sketch_hash(float(i * 13)) * 3.6, "burn": i % 2 == 0,
		})
	var foe_draw := Callable()
	var full_card_draw := Callable()
	if not ally:
		foe_draw = func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_MEND)
			if qt < 1.15:
				var p := minf(1.0, qt / 0.65)
				var w := 44.0 * k
				var h := 32.0 * k
				for i in range(-2, 3):
					var yy := c.y + float(i) * (h * 0.42)
					var prog := clampf((p - float(absi(i)) * 0.08) * 1.4, 0.0, 1.0)
					if prog <= 0.0:
						continue
					var span := w * (1.0 - prog * 0.18)
					var mid_off := (5.0 if i % 2 == 0 else -5.0) * k
					draw_sketch_line(PackedVector2Array([
						Vector2(c.x - span, yy - 7.0 * k), Vector2(c.x, yy + mid_off), Vector2(c.x + span, yy + 7.0 * k),
					]), f_idx + i * 7, pal.hi, maxf(1.4, 2.0 * k), 1.8 * k)
					if prog > 0.70:
						draw_sketch_shape(PackedVector2Array([
							Vector2(c.x - 4.0 * k, yy), Vector2(c.x, yy - 4.0 * k), Vector2(c.x + 4.0 * k, yy), Vector2(c.x, yy + 4.0 * k),
						]), f_idx + i * 11, pal, 1.0 * k, FILL_BODY, maxf(1.2, 1.5 * k))
			if post > 0.0 and post < 0.72:
				var sa := clampf(1.0 - post / 0.72, 0.0, 1.0)
				for si in shards.size():
					var s: Dictionary = shards[si]
					var sx := c.x + float(s.vx) * post * k
					var sy := c.y + float(s.vy) * post * k + 120.0 * post * post * k
					var r := float(s.r) * k
					var sp_pal := pal_burn if bool(s.burn) else pal_bleed
					draw_sketch_shape(PackedVector2Array([
						Vector2(sx - r, sy), Vector2(sx + r, sy - r * 0.8), Vector2(sx + r * 0.3, sy + r),
					]), f_idx + si * 5, sp_pal, 1.5 * k, FILL_BODY, maxf(1.2, 1.5 * k), sa)
			if post > 0.08 and post < 1.50:
				var p := (post - 0.08) / 1.42
				var ca := sin(p * PI)
				for ci in 3:
					var ox := (float(ci) - 1.0) * 26.0 * k
					var oy := c.y - float(ci % 2) * 10.0 * k - p * (34.0 + float(ci) * 8.0) * k
					var r := (8.0 if ci == 1 else 6.0) * k
					draw_sketch_shape(PackedVector2Array([
						Vector2(c.x + ox - r * 0.35, oy - r), Vector2(c.x + ox + r * 0.35, oy - r),
						Vector2(c.x + ox + r * 0.35, oy - r * 0.35), Vector2(c.x + ox + r, oy - r * 0.35),
						Vector2(c.x + ox + r, oy + r * 0.35), Vector2(c.x + ox + r * 0.35, oy + r * 0.35),
						Vector2(c.x + ox + r * 0.35, oy + r), Vector2(c.x + ox - r * 0.35, oy + r),
						Vector2(c.x + ox - r * 0.35, oy + r * 0.35), Vector2(c.x + ox - r, oy + r * 0.35),
						Vector2(c.x + ox - r, oy - r * 0.35), Vector2(c.x + ox - r * 0.35, oy - r * 0.35),
					]), f_idx + ci * 9, pal, 1.2 * k, pal.deep, maxf(1.3, 1.7 * k), ca)
	else:
		full_card_draw = func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_MEND)
			var rx := card_r.position.x
			var ry := card_r.position.y
			var rw := card_r.size.x
			var rh := card_r.size.y
			var mid_x := rx + rw * 0.5
			var mid_y := ry + rh * 0.52
			var pad := 2.5
			if qt < 2.15:
				var border_env := sin((qt / 2.15) * PI)
				if border_env > 0.05:
					_draw_sketch_shape_on(canvas, PackedVector2Array([
						Vector2(rx + pad, ry + pad), Vector2(rx + rw - pad, ry + pad),
						Vector2(rx + rw - pad, ry + rh - pad), Vector2(rx + pad, ry + rh - pad),
					]), f_idx + 4, pal, 1.3, Color(0, 0, 0, 0), 2.0, border_env * 0.85)
			if qt < 1.20:
				var x_start := rx + 6.0
				var x_end := rx + rw - 6.0
				var zip_p := _e_out(qt / HIT_MEND)
				var fade_out := clampf(1.0 - (qt - 0.82) / 0.38, 0.0, 1.0) if qt > 0.82 else 1.0
				_draw_sketch_line_on(canvas, PackedVector2Array([
					Vector2(x_start, mid_y), Vector2(mid_x - 45.0, mid_y - 3.0),
					Vector2(mid_x + 35.0, mid_y + 3.0), Vector2(x_end, mid_y),
				]), f_idx + 7, pal.accent, 2.2, 1.6, fade_out)
				for si in 10:
					var u := float(si) / 9.0
					if zip_p < u * 0.85:
						break
					var loc_p := _e_back(clampf((zip_p - u * 0.85) / 0.18, 0.0, 1.0))
					var sx := x_start + u * (x_end - x_start)
					var spread := 14.0 * minf(1.15, loc_p)
					_draw_sketch_line_on(canvas, PackedVector2Array([Vector2(sx - 8.0, mid_y - spread), Vector2(sx + 8.0, mid_y + spread)]),
						f_idx + si * 5, pal.hi, 1.8, 1.1, fade_out)
					_draw_sketch_line_on(canvas, PackedVector2Array([Vector2(sx - 8.0, mid_y + spread), Vector2(sx + 8.0, mid_y - spread)]),
						f_idx + si * 5 + 3, pal.hi, 1.8, 1.1, fade_out)
					_draw_sketch_shape_on(canvas, PackedVector2Array([
						Vector2(sx - 3.0, mid_y), Vector2(sx, mid_y - 3.5), Vector2(sx + 3.0, mid_y), Vector2(sx, mid_y + 3.5),
					]), f_idx + si * 11, pal, 0.7, FILL_BODY, 1.3, fade_out)
			if qt > 0.68 and qt < 1.25:
				var sw_u := _e_io((qt - 0.68) / 0.52)
				var sw_x := rx - 14.0 + sw_u * (rw + 28.0)
				_draw_sketch_shape_on(canvas, PackedVector2Array([
					Vector2(sw_x - 10.0, ry + 1.0), Vector2(sw_x + 12.0, ry + 1.0),
					Vector2(sw_x + 4.0, ry + rh - 1.0), Vector2(sw_x - 18.0, ry + rh - 1.0),
				]), f_idx + 19, pal, 1.4, pal.hi, 1.8, 0.85)
			if post > 0.06 and post < 1.55:
				var p := (post - 0.06) / 1.49
				var ca := sin(p * PI)
				for ci in 5:
					var ccx := rx + rw * (0.10 + float(ci) * 0.20)
					var ccy := ry + rh * 0.76 - p * (28.0 + float(ci % 2) * 8.0)
					var r := 7.5 if ci == 2 else 5.8
					_draw_sketch_shape_on(canvas, PackedVector2Array([
						Vector2(ccx - r * 0.35, ccy - r), Vector2(ccx + r * 0.35, ccy - r),
						Vector2(ccx + r * 0.35, ccy - r * 0.35), Vector2(ccx + r, ccy - r * 0.35),
						Vector2(ccx + r, ccy + r * 0.35), Vector2(ccx + r * 0.35, ccy + r * 0.35),
						Vector2(ccx + r * 0.35, ccy + r), Vector2(ccx - r * 0.35, ccy + r),
						Vector2(ccx - r * 0.35, ccy + r * 0.35), Vector2(ccx - r, ccy + r * 0.35),
						Vector2(ccx - r, ccy - r * 0.35), Vector2(ccx - r * 0.35, ccy - r * 0.35),
					]), f_idx + ci * 13, pal, 1.0, pal.deep, 1.4, ca)
	var clipped_shards := Callable()
	if ally:
		clipped_shards = func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var qt := _q(t)
			var f_idx := boil_index(t)
			var post := maxf(0.0, qt - HIT_MEND)
			if post > 0.0 and post < 0.72:
				var log_bot := _log_bottom_d()
				var sa := clampf(1.0 - post / 0.72, 0.0, 1.0)
				for si in shards.size():
					var s: Dictionary = shards[si]
					var sx := c.x + float(s.ox) * 0.9 + float(s.vx) * post * 0.55
					var sy := c.y + float(s.vy) * post * 0.65 + 90.0 * post * post
					if sy < log_bot + 2.0 or sy > 619.0:
						continue
					var r := float(s.r) * k
					var sp_pal := pal_burn if bool(s.burn) else pal_bleed
					_draw_sketch_shape_on(canvas, PackedVector2Array([
						Vector2(sx - r, sy), Vector2(sx + r, sy - r * 0.8), Vector2(sx + r * 0.3, sy + r),
					]), f_idx + si * 5, sp_pal, 1.2 * k, FILL_BODY, 1.3, sa)
	return add_effect(dur, foe_draw,
		func(_fx: Node2D, t: float) -> void:
			var qt := _q(t)
			var post := maxf(0.0, qt - HIT_MEND)
			var env := maxf(0.0, 1.0 - post / 1.35) if post > 0.0 else minf(1.0, qt / HIT_MEND) * 0.82
			set_darken(0.16 if (not ally and qt < 1.95) else 0.0)
			if env > 0.02:
				if ally:
					set_field(&"mend_f", {
						"mode": 0, "cx": card_r.position.x + card_r.size.x * 0.5,
						"cy": card_r.position.y + card_r.size.y * 0.5,
						"rx": card_r.size.x * 0.58, "ry": card_r.size.y * 0.85,
						"env": env * 0.92, "pal": pal, "profile": &"v4",
						"free": true, "min_y": _log_bottom_d(), "clip_rect": card_r,
					})
				else:
					set_field(&"mend_f", {
						"mode": 0, "cx": c.x, "cy": c.y, "rx": 86.0 * k, "ry": 66.0 * k,
						"env": env, "pal": pal, "profile": &"v4",
					})
			else:
				clear_field(&"mend_f")
			var w_amp := (qt / HIT_MEND) * 4.5 * k if qt < HIT_MEND else maxf(0.0, 1.0 - post / 0.50) * 4.0 * k
			drive_target_warp(target, w_amp, 1.0 if (post > 0.0 and post < 0.11) else 0.0),
		func(_fx: Node2D) -> void: _release_all([target]),
		Callable(),
		clipped_shards,
		full_card_draw,
		card_r if ally else Rect2())


# ---- D-222 Lote 6B: UMBRAL SYPHON e VENOM BITE ------------------------------------------------------------------
# Referencia canonica: docs/vfx_refs/d222/batch6_skills_vfx_canon.html (renderUmbralSyphon / renderVenomBite).
# O movimento usa o tempo continuo (como o HTML); so o rabisco (f_idx) treme a 12 FPS.
const HIT_UMBRAL_SYPHON := 1.24          # o golpe fecha (hit-stop 1.24-1.35 s); o dano e aplicado aqui
const HIT_VENOM_BITE := 0.36             # contato da mordida; o dano e o VENOM arrancado saem aqui
const VENOM_ABSORB_AT := 1.12            # os orbes chegam ao conjurador: +HP e +2 VENOM


static func _e_in_expo(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 0.0 if c <= 0.0 else pow(2.0, 10.0 * c - 10.0)


static func _e_out_expo(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 1.0 if c >= 1.0 else 1.0 - pow(2.0, -10.0 * c)


## drawGrotesqueEye: cavidade octogonal (aberta = `pal.hi`) e pupila em losango olhando para `look`.
func _draw_grotesque_eye_on(canvas: CanvasItem, cx: float, cy: float, rx: float, ry: float, look: Vector2,
		open_amt: float, f_idx: int, pal: Dictionary, k: float, alpha: float = 1.0) -> void:
	var o := clampf(open_amt, 0.12, 1.0)
	var ey := ry * o
	var sock := PackedVector2Array([
		Vector2(cx - rx, cy), Vector2(cx - rx * 0.5, cy - ey * 0.85), Vector2(cx, cy - ey),
		Vector2(cx + rx * 0.5, cy - ey * 0.85), Vector2(cx + rx, cy), Vector2(cx + rx * 0.5, cy + ey * 0.85),
		Vector2(cx, cy + ey), Vector2(cx - rx * 0.5, cy + ey * 0.85)])
	var fill: Color = pal.hi if o > 0.25 else pal.deep
	_draw_sketch_shape_on(canvas, sock, f_idx, pal, 1.3 * k, fill, maxf(1.2, 1.7 * k), alpha)
	if o > 0.28:
		var px := cx + look.x * rx * 0.36
		var py := cy + look.y * ey * 0.34
		var pr := maxf(2.2, rx * 0.30)
		var phr := maxf(2.6, ey * 0.65)
		var pupil := sketchy_pts(PackedVector2Array([Vector2(px, py - phr), Vector2(px + pr, py),
			Vector2(px, py + phr), Vector2(px - pr, py)]), f_idx + 11, 0.7 * k)
		_fill_poly_on(canvas, pupil, Color(FILL_BODY_DARK, alpha))
		var accent: Color = pal.accent
		canvas.draw_polyline(_closed(pupil), Color(accent, accent.a * alpha), maxf(1.0, 1.2 * k), false)


## Foice de 6 olhos que sobe da poca de sombras nos pes de (tx, ty) e corta o alvo ao meio.
func _draw_umbral_scythe_on(canvas: CanvasItem, tx: float, ty: float, feet_y: float, t: float, k: float, ally: bool,
		pal: Dictionary, sparks: Array) -> void:
	var f_idx := boil_index(t)
	var post_cut := maxf(0.0, t - HIT_UMBRAL_SYPHON)
	# 1) Poca sombria nos pes com squash & stretch (antecipacao -> retracao).
	var pool_scale := 0.0
	if t < 0.45:
		pool_scale = _e_back(t / 0.45)
	elif t < 2.15:
		pool_scale = 1.0 + sin(t * 14.0) * 0.04
	else:
		pool_scale = maxf(0.0, 1.0 - _e_in((t - 2.15) / 0.65))
	if pool_scale > 0.04:
		var pw := 56.0 * pool_scale * k
		var ph := (9.0 if ally else 13.0) * (1.25 - 0.25 * pool_scale) * pool_scale * k
		var pool := PackedVector2Array([
			Vector2(tx - pw, feet_y), Vector2(tx - pw * 0.72, feet_y - ph), Vector2(tx - pw * 0.2, feet_y - ph * 0.6),
			Vector2(tx + pw * 0.25, feet_y - ph * 1.1), Vector2(tx + pw * 0.78, feet_y - ph * 0.85),
			Vector2(tx + pw, feet_y + ph * 0.25), Vector2(tx + pw * 0.48, feet_y + ph), Vector2(tx - pw * 0.5, feet_y + ph * 0.9)])
		_draw_sketch_shape_on(canvas, pool, f_idx + 2, pal, 2.0 * k, FILL_BODY, maxf(1.3, 1.9 * k))
	# 2) Emergencia, wind-up, golpe em arco e recuo da foice.
	if t > 0.28 and t < 2.45:
		var vis := 1.0
		if t < 0.88:
			vis = _e_out_expo((t - 0.28) / 0.60)
		elif t > 1.98:
			vis = maxf(0.0, 1.0 - _e_in((t - 1.98) / 0.47))
		var deg := 15.0
		if t < 0.88:
			deg = 15.0 + _e_io((t - 0.28) / 0.60) * 18.0
		elif t < 1.12:
			deg = 33.0 + _e_back((t - 0.88) / 0.24) * 40.0
		elif t < 1.18:
			deg = 73.0 + sin(t * 95.0) * 1.5
		elif t < 1.28:
			deg = 73.0 - _e_in_expo((t - 1.18) / 0.10) * 168.0
		elif t < 1.36:
			deg = -95.0
		else:
			var rt := clampf((t - 1.36) / 0.55, 0.0, 1.0)
			deg = -95.0 + sin(rt * PI * 2.5) * exp(-rt * 3.5) * 26.0 + rt * 18.0
		if vis > 0.05:
			var rad := deg_to_rad(deg)
			var total_len := (50.0 if ally else 108.0) * k * vis
			var top_y := feet_y - cos(rad * 0.5) * total_len
			var top_x := tx + sin(rad) * (44.0 if ally else 88.0) * k * vis
			var segs := 5
			var left_pts := PackedVector2Array()
			var right_pts := PackedVector2Array()
			for i in segs + 1:
				var u := float(i) / float(segs)
				var lag := sin(u * PI) * (rad * 22.0 * k) + sin(t * 14.0 - u * 2.8) * 5.0 * k
				var px := tx + (top_x - tx) * u + lag * (1.0 - u * 0.4)
				var py := feet_y + (top_y - feet_y) * u
				var hw := (7.2 - u * 3.0) * k
				left_pts.append(Vector2(px - hw, py))
				right_pts.insert(0, Vector2(px + hw, py))
			var a := minf(1.0, vis * 1.25)
			_draw_sketch_shape_on(canvas, left_pts + right_pts, f_idx + 5, pal, 2.0 * k, FILL_BODY, maxf(1.4, 2.0 * k), a)
			# Lamina curva acoplada ao angulo da haste (sem flip ao cruzar 0 graus).
			var b_len := (46.0 if ally else 74.0) * k * vis
			var b_ang := rad - 2.15
			var b_dir := Vector2(sin(b_ang), -cos(b_ang))
			var nrm := Vector2(-b_dir.y, b_dir.x)
			var top := Vector2(top_x, top_y)
			var blade_mid := top + b_dir * b_len * 0.52 + nrm * 14.0 * k * vis
			var blade_tip := top + b_dir * b_len - nrm * 10.0 * k * vis
			var blade := PackedVector2Array([
				top + nrm * 6.0 * k, blade_mid, blade_tip,
				blade_mid - nrm * 16.0 * k * vis, top - nrm * 10.0 * k])
			_draw_sketch_shape_on(canvas, blade, f_idx + 13, pal, 2.2 * k, FILL_BODY, maxf(1.6, 2.3 * k), a)
			# 6 olhos abrindo em cascata e olhando para o alvo.
			var eye_specs: Array = [
				[blade_mid - nrm * 4.0 * k * vis, 8.2 * k, 5.2 * k],
				[blade_tip * 0.45 + blade_mid * 0.55, 6.8 * k, 4.4 * k],
				[Vector2(top_x, top_y + 2.0 * k), 8.0 * k, 5.0 * k],
				[Vector2(tx + (top_x - tx) * 0.65, feet_y + (top_y - feet_y) * 0.65), 6.8 * k, 4.4 * k],
				[Vector2(tx + (top_x - tx) * 0.40, feet_y + (top_y - feet_y) * 0.40), 6.4 * k, 4.0 * k],
				[Vector2(tx + (top_x - tx) * 0.18, feet_y + (top_y - feet_y) * 0.18), 5.8 * k, 3.6 * k]]
			for ei in eye_specs.size():
				var es: Array = eye_specs[ei]
				var ep: Vector2 = es[0]
				var open := clampf((t - (0.34 + float(ei) * 0.08)) / 0.16, 0.0, 1.0)
				var look := Vector2(tx, ty) - ep
				look = look / maxf(look.length(), 0.001)
				_draw_grotesque_eye_on(canvas, ep.x, ep.y, float(es[1]), float(es[2]), look, open, f_idx + ei * 11, pal, k, a)
	# 3) Smear em arco gigante durante o corte rapido.
	if t >= 1.18 and t <= 1.42:
		var sp := clampf((t - 1.18) / 0.24, 0.0, 1.0)
		var span := (78.0 + sp * 34.0) * k
		var smear := PackedVector2Array([
			Vector2(tx + span, ty - 26.0 * k * (1.0 - sp * 0.5)), Vector2(tx + span * 0.2, ty - 10.0 * k),
			Vector2(tx - span, ty - 2.0 * k), Vector2(tx - span * 0.9, ty + 14.0 * k),
			Vector2(tx + span * 0.15, ty + 6.0 * k), Vector2(tx + span * 0.85, ty - 8.0 * k)])
		_draw_sketch_shape_on(canvas, smear, f_idx + 31, pal, 2.5 * k, pal.hi, maxf(1.6, 2.5 * k), sin(sp * PI))
	# 4) Linha de corte brilhante + faiscas tangenciais ao longo da bisseccao.
	if post_cut > 0.0 and post_cut < 0.88:
		var cp := post_cut / 0.88
		var span2 := (64.0 + cp * 28.0) * k
		var slash := PackedVector2Array([
			Vector2(tx - span2, ty - 3.0 * k), Vector2(tx, ty - 7.0 * k * (1.0 - cp * 0.7)),
			Vector2(tx + span2, ty + 2.0 * k), Vector2(tx, ty + 7.0 * k * (1.0 - cp * 0.7))])
		var fade := maxf(0.0, 1.0 - cp)
		_draw_sketch_shape_on(canvas, slash, f_idx + 41, pal, 2.4 * k, pal.hi, maxf(1.5, 2.2 * k), fade)
		for si in sparks.size():
			var sp_d: Dictionary = sparks[si]
			var sx := tx + float(sp_d.vx) * post_cut * k
			var sy := ty + float(sp_d.vy) * post_cut * k
			var r := float(sp_d.r) * k
			_draw_sketch_shape_on(canvas, PackedVector2Array([Vector2(sx - r, sy), Vector2(sx + r, sy - r * 0.7), Vector2(sx, sy + r)]),
				f_idx + si * 7, pal, 1.4 * k, FILL_BODY, maxf(1.2, 1.5 * k), fade)


func play_umbral_syphon(_caster: BattleUnit, target: BattleUnit) -> float:
	if target == null:
		return -1.0
	var g := unit_geom(target)
	var ally := target.is_player
	var k: float = g.k
	var tx: float = g.c.x
	var ty: float = g.c.y
	var feet_y: float = ((g.card as Rect2).end.y - 2.0) if ally else (ty + float(g.h) * 0.52)
	var pal := palette_for(&"umbral", false)
	var sparks: Array = []
	for i in 16:
		var side := -1.0 if i % 2 == 0 else 1.0
		sparks.append({"vx": side * (95.0 + sketch_hash(float(i * 31)) * 135.0),
			"vy": (sketch_hash(float(i * 13)) - 0.5) * 84.0, "r": 3.0 + sketch_hash(float(i * 7)) * 4.2})
	var shake_of := func(t: float) -> float:
		var post := maxf(0.0, t - HIT_UMBRAL_SYPHON)
		return (1.0 - post / 0.32) * 10.0 * k * (1.0 if boil_index(t) % 2 == 0 else -1.0) if (post > 0.0 and post < 0.32) else 0.0
	return add_effect(DURATIONS[&"umbral_syphon"], Callable(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - HIT_UMBRAL_SYPHON)
			var env := maxf(0.0, 1.0 - post / 1.35) if post > 0.0 else _e_out(t / 0.45) * 0.85
			var inv := t >= HIT_UMBRAL_SYPHON and t <= 1.35
			var warp_amp := maxf(0.0, 1.0 - post / 0.82) * 10.5 * k if post > 0.0 else 0.0
			var split_shift := sin(clampf((post - 0.04) / 1.01, 0.0, 1.0) * PI) * 17.0 * k if (post > 0.04 and post < 1.05) else 0.0
			var shake: float = shake_of.call(t)
			set_darken(0.30 if (not ally and t < 2.35) else 0.0)
			var log_bot := _log_bottom_d()
			if env > 0.02:
				var spec := {"mode": 0, "cx": tx + shake, "cy": ty + 10.0 * k, "rx": 102.0 * k, "ry": 74.0 * k, "env": env,
					"pal": pal, "profile": &"v3", "dark_bias": true, "free": ally}
				if ally:
					spec["min_y"] = log_bot
				set_field(&"umbral_f", spec)
			else:
				clear_field(&"umbral_f")
			if ally:
				drive_target_warp(target, warp_amp, 1.0 if inv else 0.0)
				drive_target_split(target, split_shift, 0.0, 1.0 if inv else 0.0)
			else:
				drive_target_split(target, split_shift, warp_amp, 1.0 if inv else 0.0, shake)
				if post > 0.0 and post < 0.12:
					camera_shake(5.0, 0.08),
		func(_fx: Node2D) -> void:
			clear_field(&"umbral_f")
			_release_all([target]),
		Callable(),
		func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var shake: float = shake_of.call(t)
			_draw_umbral_scythe_on(canvas, tx + shake, ty, feet_y, t, k, ally, pal, sparks))


func play_venom_bite(caster: BattleUnit, target: BattleUnit) -> float:
	if target == null:
		return -1.0
	var g := unit_geom(target)
	var ally := target.is_player
	var k: float = g.k
	var tx: float = g.c.x
	var ty: float = g.c.y
	var cg := unit_geom(caster if caster != null else target)
	var caster_is_hero := caster != null and caster.is_player
	var ux: float = cg.c.x
	var uy: float = ((cg.card as Rect2).position.y + (cg.card as Rect2).size.y * 0.48) if caster_is_hero else (float(cg.c.y) + 12.0)
	if caster == target:
		uy -= 26.0 * k
	var pal := palette_for(&"venom", false)
	var droplets: Array = []
	for i in 10:
		var a := -PI + (float(i) / 9.0) * PI * 1.9
		var sp := 66.0 + sketch_hash(float(i * 17)) * 98.0
		droplets.append({"vx": cos(a) * sp, "vy": sin(a) * sp - 20.0, "r": 3.2 + sketch_hash(float(i * 11)) * 3.8})
	var orbs: Array = []
	for i in 6:
		orbs.append({"ox": (sketch_hash(float(i * 19)) - 0.5) * 34.0, "oy": (sketch_hash(float(i * 23)) - 0.5) * 28.0,
			"arc": (-1.0 if i % 2 == 0 else 1.0) * (34.0 + sketch_hash(float(i * 29)) * 38.0),
			"delay": 0.48 + (float(i) / 6.0) * 0.24, "life": 0.62})
	var shake_of := func(t: float) -> float:
		var post := maxf(0.0, t - HIT_VENOM_BITE)
		return (1.0 - post / 0.24) * 8.0 * k * (1.0 if boil_index(t) % 2 == 0 else -1.0) if (post > 0.0 and post < 0.24) else 0.0
	return add_effect(DURATIONS[&"venom_bite"], Callable(),
		func(_fx: Node2D, t: float) -> void:
			var post := maxf(0.0, t - HIT_VENOM_BITE)
			var post_abs := maxf(0.0, t - VENOM_ABSORB_AT)
			var env := maxf(0.0, 1.0 - post / 1.15) if post > 0.0 else _e_out(t / HIT_VENOM_BITE) * 0.85
			var inv_target := t >= HIT_VENOM_BITE and post < 0.12
			var warp_amp := maxf(0.0, 1.0 - post / 0.65) * 8.5 * k if post > 0.0 else 0.0
			var shake: float = shake_of.call(t)
			set_darken(0.20 if (not ally and t < 2.0) else 0.0)
			var log_bot := _log_bottom_d()
			if env > 0.02:
				var spec := {"mode": 0, "cx": tx + shake, "cy": ty, "rx": 88.0 * k, "ry": 66.0 * k, "env": env,
					"pal": pal, "profile": &"v4", "free": ally}
				if ally:
					spec["min_y"] = log_bot
				set_field(&"venom_f", spec)
			else:
				clear_field(&"venom_f")
			if post_abs > 0.0 and post_abs < 1.15:
				var ap := post_abs / 1.15
				var cspec := {"mode": 0, "cx": ux, "cy": uy, "rx": 56.0 * k, "ry": 42.0 * k, "env": (1.0 - ap) * 0.78,
					"pal": pal, "profile": &"v4", "free": caster_is_hero}
				if caster_is_hero:
					cspec["min_y"] = log_bot
				set_field(&"venom_self_f", cspec)
			else:
				clear_field(&"venom_self_f")
			drive_target_warp(target, warp_amp, 1.0 if inv_target else 0.0)
			if post > 0.0 and post < 0.10 and not ally:
				camera_shake(4.0, 0.06),
		func(_fx: Node2D) -> void:
			clear_field(&"venom_f")
			clear_field(&"venom_self_f")
			_release_all([target]),
		Callable(),
		func(_fx: Node2D, t: float, canvas: CanvasItem) -> void:
			var f_idx := boil_index(t)
			var post := maxf(0.0, t - HIT_VENOM_BITE)
			var post_abs := maxf(0.0, t - VENOM_ABSORB_AT)
			var cx := tx + float(shake_of.call(t))
			# Boca de vibora: abre larga gotejando -> fecha violenta com smear -> solta devagar.
			var open_p := 1.05
			var smear := 0.0
			if t < 0.26:
				open_p = 0.72 + _e_back(t / 0.26) * 0.45
			elif t < HIT_VENOM_BITE:
				open_p = 1.17 - _e_in_expo((t - 0.26) / (HIT_VENOM_BITE - 0.26)) * 1.08
				smear = 1.0
			elif t < 0.52:
				open_p = 0.08
				smear = 1.0 - (t - HIT_VENOM_BITE) / 0.16
			else:
				open_p = 0.08 + minf(0.45, (t - 0.52) / 0.55) * 0.8
			if t < 1.18:
				var ma := 1.0 - (t - 0.96) / 0.22 if t > 0.96 else 1.0
				_draw_grotesque_maw_on(canvas, cx, ty, open_p, k * 0.94, f_idx, pal, &"bite", clampf(ma, 0.0, 1.0),
					1.0 if t < 0.42 else 0.35, smear, t)
			# Gotas toxicas ao contato.
			if post > 0.0 and post < 0.72:
				for di in droplets.size():
					var d: Dictionary = droplets[di]
					var dx := cx + float(d.vx) * post * k
					var dy := ty + float(d.vy) * post * k + 145.0 * post * post * k
					var r := float(d.r) * k
					_draw_sketch_shape_on(canvas, PackedVector2Array([Vector2(dx - r, dy), Vector2(dx + r, dy - r * 0.7), Vector2(dx, dy + r)]),
						f_idx + di * 3, pal, 1.4 * k, FILL_BODY, maxf(1.2, 1.5 * k))
			# Acumulos de veneno arrancados ate o usuario (+10 HP por acumulo).
			if post > 0.08:
				for oi in orbs.size():
					var st: Dictionary = orbs[oi]
					var lt := t - float(st.delay)
					if lt < 0.0 or lt > float(st.life):
						continue
					var u := lt / float(st.life)
					var src := Vector2(cx + float(st.ox) * k, ty + float(st.oy) * k)
					var line := PackedVector2Array()
					for s in 6:
						var ku := clampf(u - 0.22 + (float(s) / 5.0) * 0.28, 0.0, 1.0)
						line.append(Vector2(src.x + (ux - src.x) * ku, src.y + (uy - src.y) * ku + sin(ku * PI) * float(st.arc) * k))
					var fade := sin(u * PI)
					_draw_sketch_line_on(canvas, line, f_idx + oi * 7, pal.hi, maxf(1.5, 2.2 * k), 1.6 * k, fade)
					var head: Vector2 = line[line.size() - 1]
					var hr := 5.2 * k
					_draw_sketch_shape_on(canvas, PackedVector2Array([Vector2(head.x - hr, head.y), Vector2(head.x, head.y - hr),
						Vector2(head.x + hr, head.y), Vector2(head.x, head.y + hr)]), f_idx + oi * 11, pal, 1.2 * k,
						Color("0e1f06"), 1.4 * k, fade)
			# Bolhas de autoveneno (+2 VENOM no usuario).
			if post_abs > 0.0 and post_abs < 1.15:
				var ap := post_abs / 1.15
				var fade_b := sin(ap * PI)
				for b in 4:
					var bx := ux + (float(b) - 1.5) * 18.0 * k
					var by := uy - 6.0 * k - ap * (20.0 + float(b) * 6.0) * k
					var br := 4.8 * k
					_draw_sketch_shape_on(canvas, PackedVector2Array([Vector2(bx, by - br), Vector2(bx + br, by),
						Vector2(bx, by + br), Vector2(bx - br, by)]), f_idx + b * 13, pal, 1.3 * k, Color("0e1f06"), 1.4 * k, fade_b))
