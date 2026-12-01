class_name AnimalEgyptianFX
extends Node2D
## D-140 / D-202: magias dos Animais em arte egípcia 2D. Porte 1:1 do protótipo aprovado pelo criador
## (prototypes/anubis-magics/anpu_seger_mekhat.html): SEGER (cabeças de chacal nos cantos, ondas, ícone de
## silêncio) e MEKHAT (balança, ânfora e pena). Sem dano: nada pisca nem treme. Sem ZAHAV.
## Coordenadas das animações: espaço de design 816×624 (lógico × 1.5). Marcas persistentes: lógico 544×416.

const DESIGN_SCALE := 1.5
const INK := Color("0a0608")
const PAPYRUS := Color("d4c198")

const SEGER_DUR := 2.8
const SNAP := 0.85          # a voz do alvo vira linha reta
const HIT_SEGER := 0.9      # primeiro quadro de 10 FPS depois do SNAP: o status entra aqui
const MEKHAT_DUR := 2.9
const LEVEL := 1.2          # os pratos se igualam: o status entra aqui
const MEKHAT_MARK_AT := 2.5
## D-206 (criador 2026-11-29): no cartão a balança fica translúcida (opacidade do conjunto) e o
## ganho aparece dentro dele, amarelo em ATK, AGI e DEF e azul em MAK e MEF.
const MEKHAT_CARD_ALPHA := 0.55
const STAT_YELLOW := Color("ffd84a")
const STAT_BLUE := Color("9cc2ff")
const FAIL_DUR := 0.8
const CUT := 7.0            # nuca do chacal escondida atrás da lateral

const PAL_DARK := {"main": Color("361c52"), "dark": Color("030106"), "light": Color("f2eef8"),
	"accent": Color("9b8ab0"), "stone": Color("361c52"), "grain": Color(0.949, 0.933, 0.973, 0.05)}
const PAL_LEAF := {"main": Color("265c3a"), "dark": Color("0f2617"), "light": Color("d4c198"),
	"accent": Color("8f2e2c"), "stone": Color("151710"), "grain": Color(0.831, 0.757, 0.596, 0.06)}
const PAL_AQUA := {"main": Color("2e6c8a"), "dark": Color("143347"), "light": Color("c9d7cf"),
	"accent": Color("a8693c"), "stone": Color("1b1512"), "grain": Color(0.831, 0.757, 0.596, 0.06)}
const JK_COAT := Color("09030f")
const JK_WHITE := Color("f2eef8")
const JK_LILAC := Color("9b8ab0")
const JK_VIOLET := Color("6b3a9e")


## Uma camada recortada: o Control corta, o filho desenha em coordenadas lógicas da tela.
class Layer:
	extends Control
	var fx: Node2D
	var op := Callable()

	func _draw() -> void:
		if op.is_valid():
			fx._c = self
			fx._base = Transform2D.IDENTITY.scaled(Vector2.ONE / 1.5)
			op.call()


var battle: Node
var hud: Control
var time := 0.0
var _effects: Array[Dictionary] = []
var _layers: Array = []
var _c: CanvasItem
var _base := Transform2D.IDENTITY


func _ready() -> void:
	z_index = 50  # como o SkillGrotesqueFX: abaixo do DamageLayer (z 100)


# ------------------------------------------------------------------ API

func play_seger(target: BattleUnit, lost: StringName = &"") -> float:
	return _add({"kind": "seger", "unit": target, "dur": SEGER_DUR, "lost": lost})


func play_mekhat(target: BattleUnit, plan: Dictionary) -> float:
	return _add({"kind": "mekhat", "unit": target, "dur": MEKHAT_DUR, "plan": plan})


## Silenciado tentando conjurar: os chacais latem de novo.
func play_fail(target: BattleUnit) -> float:
	for e in _effects:
		if e.kind == "fail" and e.unit == target:
			return float(e.at)
	return _add({"kind": "fail", "unit": target, "dur": FAIL_DUR})


func hit_age(skill: StringName) -> float:
	return LEVEL if skill == &"mekhat" else HIT_SEGER


func wait_age(start: float, age_needed: float) -> void:
	while is_inside_tree() and time - start < age_needed:
		await get_tree().process_frame


func is_busy() -> bool:
	return not _effects.is_empty()


func clear_all() -> void:
	_effects.clear()
	_compose()


## Avança o relógio (o jogo chama pelo _process; capturas e testes podem chamar direto).
func advance(delta: float) -> void:
	time += delta
	var had := not _effects.is_empty()
	for i in range(_effects.size() - 1, -1, -1):
		if time - float(_effects[i].at) >= float(_effects[i].dur):
			_effects.remove_at(i)
	if had:
		_compose()
		if hud != null:
			hud.queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


func _add(effect: Dictionary) -> float:
	effect["at"] = time
	_effects.append(effect)
	_compose()
	if hud != null:
		hud.queue_redraw()
	return time


# ------------------------------------------------------------------ geometria dos alvos (design)

static func _scale_rect(r: Rect2) -> Rect2:
	return Rect2(r.position * DESIGN_SCALE, r.size * DESIGN_SCALE)


## Retângulo lógico da figura ou do cartão; vazio quando a unidade não está na tela.
func _unit_rect(unit: BattleUnit) -> Rect2:
	if hud == null or unit == null:
		return Rect2()
	if unit.is_player:
		var p: int = hud.players.find(unit)
		return hud.status_rect(p) if p >= 0 else Rect2()
	var i: int = hud.opponents.find(unit)
	return hud.enemy_sprite_rect(i) if i >= 0 else Rect2()


## Caixa do mural: 216×148 sobre a figura, ou o próprio cartão.
func box_of(unit: BattleUnit) -> Rect2:
	var r := _scale_rect(_unit_rect(unit))
	if unit.is_player:
		return r
	var cy := r.position.y + r.size.y * (0.5 if unit.race == &"floater_eye" else 0.42)
	return Rect2(r.get_center().x - 108.0, cy - 74.0, 216.0, 148.0)


func _mouth_of(unit: BattleUnit) -> Vector2:
	if unit.is_player:
		var box := box_of(unit)
		return Vector2(box.position.x + box.size.x * 0.62, box.position.y + 38.0)
	var r := _scale_rect(_unit_rect(unit))
	return Vector2(r.get_center().x, r.position.y + r.size.y * (0.42 if unit.race == &"floater_eye" else 0.22))


static func _unfold(t: float, end: float) -> float:
	if t < 0.3:
		return clampf(t / 0.26, 0.0, 1.0)
	if t > end - 0.44:
		return clampf(1.0 - (t - (end - 0.44)) / 0.4, 0.0, 1.0)
	return 1.0


## Pose seca: o valor do último marco já alcançado.
static func _pose(t: float, list: Array) -> float:
	var value: float = list[0][1]
	for step in list:
		if t >= float(step[0]) - 0.0001:
			value = step[1]
	return value


static func _quantized(age: float) -> float:
	return floorf(age * 10.0 + 0.000001) / 10.0


# ------------------------------------------------------------------ composição das camadas

func _compose() -> void:
	var ops: Array = []
	for e in _effects:
		var unit: BattleUnit = e.unit
		if _unit_rect(unit).size == Vector2.ZERO:
			continue
		var age := time - float(e.at)
		match String(e.kind):
			"seger": _compose_seger(ops, e, _quantized(age))
			"mekhat": _compose_mekhat(ops, e, _quantized(age))
			"fail": _compose_fail(ops, e, age)
	while _layers.size() < ops.size():
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var layer := Layer.new()
		layer.fx = self
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(layer)
		add_child(clip)
		_layers.append(layer)
	for i in _layers.size():
		var layer: Control = _layers[i]
		var clip: Control = layer.get_parent()
		clip.visible = i < ops.size()
		if not clip.visible:
			layer.op = Callable()
			continue
		var area := Rect2(0, 0, 544, 416)
		if ops[i][0] != null:
			var d: Rect2 = ops[i][0]
			area = Rect2(d.position / DESIGN_SCALE, d.size / DESIGN_SCALE)
		clip.position = area.position
		clip.size = area.size
		layer.position = -area.position
		layer.size = Vector2(544, 416)
		layer.op = ops[i][1]
		layer.queue_redraw()
	# Terceiro item da operação = opacidade do conjunto; vale também para devolver as camadas livres.
	for i in _layers.size():
		var faded: bool = i < ops.size() and (ops[i] as Array).size() > 2
		_fade(_layers[i].get_parent(), float(ops[i][2]) if faded else 1.0)


## Opacidade de conjunto: o recorte entra num CanvasGroup (as formas não se misturam entre si) e
## sai dele quando a camada volta a ser opaca.
func _fade(clip: Control, alpha: float) -> void:
	var group := clip.get_parent() as CanvasGroup
	if alpha < 1.0:
		if group == null:
			group = CanvasGroup.new()
			var at := clip.get_index()
			add_child(group)
			move_child(group, at)
			clip.reparent(group, false)
		group.self_modulate = Color(1, 1, 1, alpha)
	elif group != null:
		var at := group.get_index()
		clip.reparent(self, false)
		move_child(clip, at)
		remove_child(group)
		group.queue_free()


## Três cabeças nos cantos. edge: lateral de onde saem; dir: para onde olham.
func _pack(box: Rect2, m: Vector2, ally: bool) -> Array:
	var left := box.position.x + 3.0
	var right := box.end.x - 3.0
	var bh := 4.0 if ally else 7.0
	var upper := func(edge: float, dir: float, sc: float) -> Dictionary:
		return {"edge": edge, "dir": dir, "sc": sc, "y": box.position.y + bh + 1.0 + 77.0 * sc}
	var lower := func(edge: float, dir: float, sc: float) -> Dictionary:
		return {"edge": edge, "dir": dir, "sc": sc, "y": box.end.y - bh - 1.0 + 30.0 * sc}
	if ally:
		return [upper.call(right, -1.0, 0.38), lower.call(right, -1.0, 0.38), lower.call(left, 1.0, 0.36)]
	return [upper.call(left, 1.0, 1.0), upper.call(right, -1.0, 1.0), lower.call(left, 1.0, 0.9)]


static func _muzzle(j: Dictionary) -> Vector2:
	return Vector2(float(j.edge) + float(j.dir) * (42.0 - CUT) * float(j.sc), float(j.y) - 43.0 * float(j.sc))


static func _head_clip(j: Dictionary) -> Rect2:
	return Rect2(float(j.edge) if float(j.dir) > 0.0 else float(j.edge) - 90.0, float(j.y) - 90.0, 90.0, 110.0)


static func _aim(from: Vector2, m: Vector2) -> Vector2:
	return Vector2(m.x + (-6.0 if from.x < m.x else 6.0), m.y)


func _compose_seger(ops: Array, e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var un := _unfold(t, SEGER_DUR)
	var m := _mouth_of(unit)
	if ally and un > 0.25:
		ops.append([box, _cartouche.bind(box, un, PAL_DARK, true)])
	if un > 0.25:
		var half := box.size.x * (1.0 - un) / 2.0
		var x0 := box.position.x + half + 3.0
		var x1 := box.end.x - half - 3.0
		var area := Rect2(x0 - 2.0, box.position.y, x1 - x0 + 4.0, box.size.y)
		if ally:
			area = area.intersection(box)
		ops.append([area, _voice.bind(t, m, ally)])
		var dogs := _pack(box, m, ally)
		if t >= 0.1 and t < 2.2:
			for i in dogs.size():
				var enter := _pose(t, [[0.1, 0.85], [0.2, 0.35], [0.25, 0.0], [1.85, 0.4], [2.0, 0.85]])
				var bark := 0.0
				for at_ in [0.3 + i * 0.1, SNAP - 0.2, SNAP + 0.15]:
					if t >= at_ - 0.001 and t < at_ + 0.17:
						bark = 1.0
				var head_area := area.intersection(_head_clip(dogs[i]))
				if head_area.size.x > 0.0 and head_area.size.y > 0.0:
					ops.append([head_area, _jackal.bind(dogs[i], bark, enter)])
		ops.append([area, _barks.bind(t, dogs, m, ally)])
	ops.append([null, _seger_over.bind(e, t)])


func _compose_mekhat(ops: Array, e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var un := _unfold(t, MEKHAT_DUR)
	if ally and un > 0.25:
		ops.append([box, _cartouche.bind(box, un, PAL_LEAF, true)])
	if un > 0.25:
		var cx := box.get_center().x
		var area := Rect2(cx - box.size.x * un / 2.0, box.position.y, box.size.x * un, box.size.y)
		if ally:
			ops.append([area, _scales.bind(e, t), MEKHAT_CARD_ALPHA])
		else:
			ops.append([area, _scales.bind(e, t)])
	ops.append([null, _mekhat_over.bind(e, t)])


func _compose_fail(ops: Array, e: Dictionary, age: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var m := _mouth_of(unit)
	var dogs := _pack(box, m, ally)
	for j in dogs:
		var head_area := _head_clip(j)
		if ally:
			head_area = head_area.intersection(box)
		ops.append([head_area, _jackal.bind(j, 1.0 if age < 0.3 else 0.0, 0.0)])
	ops.append([box if ally else null, _fail_waves.bind(age, dogs, m, ally)])


## Mural atrás das figuras inimigas: o HUD chama antes de desenhar os inimigos.
func draw_back(canvas: CanvasItem) -> void:
	if _effects.is_empty():
		return
	_c = canvas
	_base = Transform2D.IDENTITY.scaled(Vector2.ONE / DESIGN_SCALE)
	for e in _effects:
		var unit: BattleUnit = e.unit
		if unit.is_player or _unit_rect(unit).size == Vector2.ZERO:
			continue
		var t := _quantized(time - float(e.at))
		match String(e.kind):
			"seger": _cartouche(box_of(unit), _unfold(t, SEGER_DUR), PAL_DARK, false)
			"mekhat": _cartouche(box_of(unit), _unfold(t, MEKHAT_DUR), PAL_LEAF, false)
			"fail": _cartouche(box_of(unit), 1.0, PAL_DARK, false)
	canvas.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ marcas persistentes
## D-210: silêncio, MEKHAT, veneno e SLOW são etiquetas na fileira de status do HUD. Aqui ficam só
## os ganchos que a subclasse usa para a água do SLOW e as almas.

func draw_foe_marks(_canvas: CanvasItem, _unit: BattleUnit, _art: Rect2) -> void:
	pass


func draw_card_marks(_canvas: CanvasItem, _unit: BattleUnit, _card: Rect2) -> void:
	pass


## Chamado pelo HUD antes de desenhar a fileira do cartão.
func draw_card_water(_canvas: CanvasItem, _unit: BattleUnit, _card: Rect2, _shift: Vector2) -> void:
	pass


## Largura do cartão que a fileira deixa livre à esquerda.
func card_row_reserve(_unit: BattleUnit) -> float:
	return 0.0


## A etiqueta `id` ainda espera a animação chegar a ela?
func mark_pending(unit: BattleUnit, id: String) -> bool:
	return id == "mekhat" and _mekhat_running(unit)


## A etiqueta `id` ainda não apareceu, mas algo está voando até o lugar dela?
func mark_arriving(_unit: BattleUnit, _id: String) -> bool:
	return false


## A marca do Mekhat só entra no fim da animação.
func _mekhat_running(unit: BattleUnit) -> bool:
	for e in _effects:
		if e.kind == "mekhat" and e.unit == unit and _quantized(time - float(e.at)) < MEKHAT_MARK_AT:
			return true
	return false


# ------------------------------------------------------------------ primitivas chapadas

func _use(xf: Transform2D) -> void:
	_c.draw_set_transform_matrix(_base * xf)


func _poly(pts: PackedVector2Array, fill: Variant, stroke: Variant = INK, width: float = 1.0) -> void:
	if fill != null and Geometry2D.triangulate_polygon(pts).size() > 0:
		_c.draw_colored_polygon(pts, fill)
	if stroke != null:
		var closed := pts.duplicate()
		closed.append(pts[0])
		closed.append(pts[1])
		_c.draw_polyline(closed, stroke, width)


func _line(pts: PackedVector2Array, color: Color, width: float) -> void:
	_c.draw_polyline(pts, color, width)


static func _pts(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list:
		out.append(Vector2(p[0], p[1]))
	return out


func _text(s: String, at: Vector2, color: Color, px: int, bold: bool, align: int) -> void:
	var font: Font = hud.ui_bold if bold else hud.ui_font
	var width := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= width / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= width
	_c.draw_string(font, Vector2(x + 0.6, at.y + 0.6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.7))
	_c.draw_string(font, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _dark_tag(center: Vector2, tag: String, color: Color) -> void:
	var font: Font = hud.ui_bold
	var width := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var r := Rect2(center.x - (width + 12.0) / 2.0, center.y - 8.0, width + 12.0, 15.0)
	_c.draw_rect(r, Color(0.039, 0.024, 0.031, 0.92))
	_c.draw_rect(r, color, false, 1.0)
	_c.draw_string(font, Vector2(center.x - width / 2.0, center.y + 3.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


func _border(x: float, y: float, w: float, h: float, pal: Dictionary) -> void:
	_c.draw_rect(Rect2(x, y, w, h), INK)
	var step := 12.0 if h <= 5.0 else 14.0
	var colors: Array = [pal.main, pal.light, pal.accent, pal.dark]
	var bx := x + 1.5
	var i := 0
	while bx < x + w - 1.5:
		var bw := minf(step - 1.5, x + w - 1.5 - bx)
		if bw > 0.0:
			_c.draw_rect(Rect2(bx, y + 1.0, bw, maxf(1.0, h - 2.0)), colors[i % 4])
		i += 1
		bx += step


func _cartouche(box: Rect2, unfold: float, pal: Dictionary, ally: bool) -> void:
	if unfold <= 0.25:
		return
	_use(Transform2D.IDENTITY)
	var w := maxf(8.0, box.size.x * unfold)
	var x := box.position.x + (box.size.x - w) / 2.0
	var y := box.position.y
	var h := box.size.y
	var bh := 4.0 if ally else 7.0
	var stone: Color = pal.stone
	stone.a = 0.68 if ally else 0.96
	_c.draw_rect(Rect2(x, y, w, h), stone)
	var yy := y + bh + 3.0
	while yy < y + h - bh - 2.0:
		_c.draw_rect(Rect2(x + 3.0, yy, w - 6.0, 1.0), pal.grain)
		yy += 6.0
	_border(x, y, w, bh, pal)
	_border(x, y + h - bh, w, bh, pal)
	_c.draw_rect(Rect2(x, y, 3.0, h), INK)
	_c.draw_rect(Rect2(x + w - 3.0, y, 3.0, h), INK)
	_c.draw_rect(Rect2(x + 1.0, y + bh, 1.5, h - bh * 2.0), pal.light)
	_c.draw_rect(Rect2(x + w - 2.5, y + bh, 1.5, h - bh * 2.0), pal.light)


# ------------------------------------------------------------------ SEGER

func _jk_shape(pts: PackedVector2Array) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	closed.append(pts[1])
	_line(closed, JK_WHITE, 3.0)
	_poly(pts, JK_COAT, INK, 1.6)


## Cabeça de chacal de perfil, focinho para +x; a boca fica em (30, -44).
func _jackal_head(xf: Transform2D, bark: float) -> void:
	var head := xf * Transform2D(0.0, Vector2(8, -44)) * Transform2D(-bark * 0.16, Vector2.ZERO) * Transform2D(0.0, Vector2(-8, 44))
	var jaw := head * Transform2D(0.0, Vector2(15, -43)) * Transform2D(bark * 0.55, Vector2.ZERO) * Transform2D(0.0, Vector2(-15, 43))
	_use(jaw)
	_jk_shape(_pts([[14, -43], [36, -43], [35, -40], [22, -37], [12, -39]]))
	if bark > 0.0:
		for px in [24, 31]:
			_poly(_pts([[px - 2, -43], [px, -46.5], [px + 2, -43]]), JK_WHITE, INK, 0.8)
	_use(head)
	if bark > 0.0:
		_poly(_pts([[17, -43], [36, -44], [34, -41], [20, -39]]), JK_VIOLET, null)
	_jk_shape(_pts([[7, -50], [8, -76], [16, -57]]))
	_jk_shape(_pts([[15, -56], [22, -77], [24, -54]]))
	_jk_shape(_pts([[1, -50], [8, -57], [19, -56], [26, -51], [41, -48], [42, -44], [26, -43], [15, -43], [6, -41]]))
	_poly(_pts([[10, -56], [9.6, -68], [13.4, -58]]), JK_VIOLET, null)
	_poly(_pts([[18, -57], [21.4, -69], [22, -56]]), JK_VIOLET, null)
	_poly(_pts([[14, -52], [18.5, -54], [23, -50.5], [18, -49]]), JK_WHITE, INK, 1.0)
	_c.draw_rect(Rect2(17.6, -53.0, 1.8, 3.4), INK)
	_line(_pts([[14, -52], [7, -50]]), JK_LILAC, 1.4)
	_poly(_pts([[39, -48.5], [43, -48], [43, -45], [40, -45]]), JK_VIOLET, INK, 0.8)
	if bark > 0.0:
		for px in [25, 32]:
			_poly(_pts([[px - 2, -43], [px, -39.5], [px + 2, -43]]), JK_WHITE, INK, 0.8)


func _jackal(j: Dictionary, bark: float, enter: float) -> void:
	var sc: float = j.sc
	var dir: float = j.dir
	var origin := Vector2(float(j.edge) - dir * sc * (CUT + enter * 40.0), float(j.y) - (1.0 if bark > 0.0 else 0.0))
	_jackal_head(Transform2D(0.0, origin) * Transform2D.IDENTITY.scaled(Vector2(dir * sc, sc)), bark)


## A voz do alvo: dois traços por lado, uma dobra só; viram linhas retas e somem.
func _voice(t: float, m: Vector2, ally: bool) -> void:
	if t < 0.2 or t >= 1.25:
		return
	_use(Transform2D.IDENTITY)
	for side in [-1.0, 1.0]:
		for i in 2:
			var flat := t >= SNAP
			var k := 3 if flat else (int(floor(t * 10.0 + 0.000001)) + i * 2) % 6
			var x: float = m.x + side * ((3.0 if ally else 14.0) + k * (2.0 if ally else 6.0))
			var y := m.y + (i - 0.5) * (10.0 if ally else 16.0)
			var s := 5.0 if ally else 8.0
			var z := 0.0 if flat else s * 0.35
			var zig := PackedVector2Array([Vector2(x, y), Vector2(x + side * s * 0.5, y - z), Vector2(x + side * s, y)])
			_line(zig, INK, 3.4)
			_line(zig, PAL_DARK.light, 1.4)


## Onda do latido: um arco anguloso que cresce enquanto avança de a até b.
func _bark_wave(a: Vector2, b: Vector2, k: float, size: float, color: Color) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var u := (b - a).normalized()
	var c := a.lerp(b, k)
	var half := size * (0.5 + 0.7 * k)
	var bow := half * 0.5
	var pts := PackedVector2Array()
	for p in [Vector2(-1.0, 1.0), Vector2(-0.45, 0.2), Vector2(0.45, 0.2), Vector2(1.0, 1.0)]:
		pts.append(Vector2(c.x - u.y * p.x * half - u.x * p.y * bow, c.y + u.x * p.x * half - u.y * p.y * bow))
	_line(pts, INK, 6.0 if size > 9.0 else 3.8)
	_line(pts, color, 3.2 if size > 9.0 else 1.8)


func _barks(t: float, dogs: Array, m: Vector2, ally: bool) -> void:
	_use(Transform2D.IDENTITY)
	for i in dogs.size():
		var from := _muzzle(dogs[i])
		for at_ in [0.3 + i * 0.1, SNAP - 0.2, SNAP + 0.15]:
			for w in 2:
				_bark_wave(from, _aim(from, m), (t - at_ - w * 0.14) / 0.42, 5.0 if ally else 13.0,
					PAL_DARK.accent if w == 1 else PAL_DARK.light)


func _fail_waves(age: float, dogs: Array, m: Vector2, ally: bool) -> void:
	_use(Transform2D.IDENTITY)
	for j in dogs:
		var from := _muzzle(j)
		for w in 2:
			_bark_wave(from, _aim(from, m), (age - w * 0.14) / 0.42, 5.0 if ally else 13.0,
				PAL_DARK.accent if w == 1 else PAL_DARK.light)


## Fora do recorte: etiquetas e custo perdido.
func _seger_over(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var r := _scale_rect(_unit_rect(unit))
	var post := t - SNAP
	var lost: StringName = e.lost
	_use(Transform2D.IDENTITY)
	if not ally and t < SNAP and lost != &"":
		_dark_tag(Vector2(r.get_center().x, box.position.y - 11.0), "CASTING", PAL_DARK.light)
	if not ally and post > 0.3 and unit.is_silenced():
		_dark_tag(Vector2(r.get_center().x, box.position.y - 11.0), "SILENCE", PAL_DARK.accent)
	if lost != &"" and unit.is_silenced() and post > 0.04 and post < 1.35:
		var d := SkillBook.def(lost)
		var cost := int(d.get("pp", 0)) if unit.prays and int(d.get("pp", 0)) > 0 else int(d.get("en", 0))
		if cost > 0:
			var label := "-%d %s" % [cost, "PP" if unit.prays and int(d.get("pp", 0)) > 0 else "EN"]
			_text(label, Vector2(r.get_center().x, _under_header(r.position.y - 6.0 - minf(34.0, floorf(post * 12.0) * 3.2), 19)),
				PAL_DARK.light, 19, true, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ MEKHAT

## Faixa de zigue-zague do Nilo, aparada entre x0 e x1.
func _nile_band(x0: float, x1: float, y: float, amp: float, tooth: float, thick: float, phase: float, fill: Color, top: Color) -> void:
	var up := PackedVector2Array()
	var down: Array[Vector2] = []
	var x := x0 - tooth * 2.0
	var i := 0
	while x <= x1 + tooth * 2.0:
		var px := x + fmod(phase, tooth)
		var py := y + (amp if i % 2 == 1 else -amp)
		up.append(Vector2(px, py))
		down.push_front(Vector2(px, py + thick))
		i += 1
		x += tooth * 0.5
	var band := up.duplicate()
	band.append_array(PackedVector2Array(down))
	var window := PackedVector2Array([Vector2(x0, y - amp - 3.0), Vector2(x1, y - amp - 3.0),
		Vector2(x1, y + thick + amp + 2.0), Vector2(x0, y + thick + amp + 2.0)])
	for piece in Geometry2D.intersect_polygons(band, window):
		_poly(piece, fill, null)
		var edge: PackedVector2Array = piece.duplicate()
		edge.append(piece[0])
		_line(edge, INK, 1.6)
	for piece in Geometry2D.intersect_polyline_with_polygon(up, window):
		_line(piece, top, 1.8)


func _egypt_jar(xf: Transform2D, pal: Dictionary) -> void:
	_use(xf)
	var jar := _pts([[-7, -18], [7, -18], [5, -10], [14, -1], [12, 14], [4, 21], [-4, 21], [-12, 14], [-14, -1], [-5, -10]])
	_poly(jar, pal.accent, INK, 2.0)
	_line(_pts([[-11, -3], [11, -3]]), INK, 1.6)
	_line(_pts([[-13, 3], [13, 3]]), pal.light, 2.2)
	_line(_pts([[-11, 9], [11, 9]]), INK, 1.6)


func _maat_feather(at: Vector2, s: float, pal: Dictionary) -> void:
	_use(Transform2D(0.0, at) * Transform2D.IDENTITY.scaled(Vector2(s, s)))
	_poly(_pts([[0, 0], [-4, -6], [-5, -17], [-1, -24], [4, -25], [6, -18], [4, -7]]), pal.light, INK, 1.6)
	_line(_pts([[0, 0], [1.5, -21]]), pal.accent, 1.5)
	for i in range(1, 5):
		_line(_pts([[0.3 * i, -4.5 * i], [-4, -4.5 * i - 2.5]]), INK, 0.9)
	_use(Transform2D.IDENTITY)


## A balança de Maat: o lado fraco começa alto, a ânfora derrama a água do Nilo e os pratos se igualam.
func _scales(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var plan: Dictionary = e.plan
	var weak_stats: Array = plan.weak
	var pal := PAL_LEAF
	var water := PAL_AQUA
	var weak := -1 if weak_stats.is_empty() else (0 if weak_stats[0] == &"atk" else 1)
	var d := 1.0 if weak == 1 else -1.0
	var cx := box.get_center().x
	var beam_y := box.position.y + (31.0 if ally else 52.0)
	var base := box.end.y - (5.0 if ally else 12.0)
	var span := 70.0 if ally else 72.0
	_use(Transform2D.IDENTITY)
	var grow := clampf(t / 0.35, 0.0, 1.0)
	var lean := 0.0 if weak < 0 else _pose(t, [[0.0, 1.0], [0.75, 0.7], [0.9, 0.45], [1.0, 0.2], [LEVEL - 0.05, -0.08], [LEVEL + 0.05, 0.0]])
	var tilt := -d * lean * (0.1 if ally else 0.24)
	var foot := 9.0 if ally else 16.0
	var neck := 5.0 if ally else 9.0
	_poly(_pts([[cx - foot, base + 1], [cx + foot, base + 1], [cx + neck, base - neck], [cx - neck, base - neck]]), pal.accent, INK, 1.8)
	var pole := lerpf(base - 6.0, beam_y - 6.0, grow)
	_poly(_pts([[cx - 2.6, base - 6], [cx + 2.6, base - 6], [cx + 2.6, pole], [cx - 2.6, pole]]), pal.light, INK, 1.8)
	if grow >= 1.0:
		var ends: Array[Vector2] = []
		for s in [-1.0, 1.0]:
			ends.append(Vector2(cx + s * span * cos(tilt), beam_y + s * span * sin(tilt)))
		_line(PackedVector2Array(ends), INK, 6.0)
		_line(PackedVector2Array(ends), pal.light, 3.0)
		for i in 2:
			var end := ends[i]
			var drop := 12.0 if ally else 32.0
			var pw := 13.0 if ally else 20.0
			var py := end.y + drop
			for s in [-1.0, 1.0]:
				var cord := PackedVector2Array([end, Vector2(end.x + s * pw, py)])
				_line(cord, INK, 3.0)
				_line(cord, pal.light, 1.2)
			if i == weak and t >= 0.6:
				var level := _pose(t, [[0.6, 2.0], [0.75, 4.0], [0.9, 6.0], [1.05, 8.0]]) * (0.6 if ally else 1.2)
				_nile_band(end.x - pw + 3.0, end.x + pw - 3.0, py - level, 1.6, 8.0, level + 2.0, t * 40.0, water.main, water.light)
			var depth := 5.0 if ally else 8.0
			_poly(_pts([[end.x - pw - 3, py], [end.x + pw + 3, py], [end.x + pw * 0.6, py + depth], [end.x - pw * 0.6, py + depth]]), pal.accent, INK, 1.8)
			_line(_pts([[end.x - pw - 2, py + 1.2], [end.x + pw + 2, py + 1.2]]), pal.light, 1.6)
			_poly(_pts([[end.x - 4, end.y], [end.x, end.y - 4], [end.x + 4, end.y], [end.x, end.y + 4]]), pal.main, INK, 1.4)
		if weak >= 0 and t >= 0.35 and t < 1.55:
			var jx := ends[weak].x + d * (12.0 if ally else 22.0)
			var jy := box.position.y + (14.0 if ally else 22.0)
			var sc := 0.5 if ally else 0.85
			var turn := _pose(t, [[0.35, 0.15], [0.45, 0.45], [0.55, 0.62], [1.35, 0.35], [1.45, 0.1]])
			_egypt_jar(Transform2D(0.0, Vector2(jx, jy)) * Transform2D.IDENTITY.scaled(Vector2(-d * sc, sc)) * Transform2D(turn, Vector2.ZERO), water)
			_use(Transform2D.IDENTITY)
			if t >= 0.55 and t < 1.2:
				var sx := jx - d * (9.0 if ally else 17.0)
				var sy := jy + (3.0 if ally else 6.0)
				var stop := ends[weak].y + (11.0 if ally else 28.0)
				var zig := PackedVector2Array()
				var y := sy
				var n := 0
				while y <= minf(stop, sy + (t - 0.55) * 420.0):
					zig.append(Vector2(sx + (3.0 if (n + int(floor(t * 10.0 + 0.000001))) % 2 == 1 else -3.0), y))
					n += 1
					y += 5.0 if ally else 8.0
				if zig.size() > 1:
					_line(zig, INK, 4.4 if ally else 6.0)
					_line(zig, water.main, 2.4 if ally else 3.4)
					_line(zig, water.light, 1.1)
		if t >= LEVEL:
			var pop := _pose(t, [[LEVEL, 0.6], [LEVEL + 0.1, 1.15], [LEVEL + 0.2, 1.0]])
			_maat_feather(Vector2(cx, beam_y - 6.0), (0.5 if ally else 1.0) * pop, pal)
		else:
			_poly(_pts([[cx - 4, beam_y - 6], [cx + 4, beam_y - 6], [cx, beam_y - 13]]), pal.accent, INK, 1.4)


func _mekhat_over(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var r := _scale_rect(_unit_rect(unit))
	var plan: Dictionary = e.plan
	var post := t - LEVEL
	_use(Transform2D.IDENTITY)
	if not ally and post > 0.3:
		_dark_tag(Vector2(r.get_center().x, box.position.y - 11.0), "MEKHAT", PAL_LEAF.light)
	if not (plan.weak as Array).is_empty() and post > 0.04 and post < 1.5:
		var parts: Array[String] = []
		for stat: StringName in plan.weak:
			parts.append("+%d %s" % [int(plan.add[stat]), "DEF" if stat == &"defense" else String(stat).to_upper()])
		var rise := minf(34.0, floorf(post * 12.0) * 3.2)
		if ally:
			_mekhat_card_gain(plan.weak, parts, r, rise)
		else:
			_text("  ".join(parts), Vector2(r.get_center().x, _under_header(r.position.y - 20.0 - rise, 17)), PAL_LEAF.light, 17, true,
					HORIZONTAL_ALIGNMENT_CENTER)


## Texto que sobe de cima de uma figura grande (os gêmeos) para na fila de turnos, sem entrar no cabeçalho.
func _under_header(baseline: float, px: int) -> float:
	return maxf(baseline, (hud.TURN_STRIP_TOP + hud.TURN_STRIP_HEIGHT + 2.0) * DESIGN_SCALE + float(px))


static func stat_ink(stat: StringName) -> Color:
	return STAT_BLUE if stat in [&"mak", &"mef"] else STAT_YELLOW


## Base do texto dentro do cartão (design): sobe um pouco, de baixo do meio para o meio.
static func mekhat_gain_y(card: Rect2, rise: float) -> float:
	return card.get_center().y + 6.0 + (14.0 - rise / 34.0 * 14.0) * 0.5 * DESIGN_SCALE


## Uma linha centrada no cartão, cada atributo na sua cor.
func _mekhat_card_gain(stats: Array, parts: Array[String], card: Rect2, rise: float) -> void:
	var font: Font = hud.ui_bold
	var x := card.get_center().x - font.get_string_size("  ".join(parts), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2.0
	for i in parts.size():
		_text(parts[i], Vector2(x, mekhat_gain_y(card, rise)), stat_ink(stats[i]), 17, true, HORIZONTAL_ALIGNMENT_LEFT)
		x += font.get_string_size(parts[i] + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x


