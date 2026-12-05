class_name CastingStoneFX
extends Control
## D-255: apresentação reutilizável do arremesso da Casting Stone, ANTES do VFX original.
##
## Três variantes experimentais (A/B/C), selecionadas por `battle.casting_stone_variant`:
##   A — arco com gravação que se desfaz no impacto;
##   B — impulso curto e fragmentação em glifos;
##   C — rotação com rastro de tinta/energia.
## Nenhuma aplica dano, gasta ACT, abre reação ou cria evento: só desenha e espera. A magia
## original roda depois, pelo fluxo normal. "NONE" desliga a camada (testes de mecânica).

var battle: Node
var hud: Control
var _active := false
var _t := 0.0
var _duration := 0.62
var _contact_at := 0.48
var _variant := "A"
var _source := Vector2.ZERO
var _target := Vector2.ZERO
var _targets: Array[Vector2] = []
var _ink := Color("e7c873")
var _rng := RandomNumberGenerator.new()


func play(unit: BattleUnit, spell: StringName, target: BattleUnit, stone_id: String, target_kind: String) -> void:
	if battle == null or hud == null or not is_inside_tree():
		return
	_variant = String(battle.get("casting_stone_variant"))
	if _variant == "NONE" or _variant.is_empty():
		return
	_source = _anchor(unit)
	_targets.clear()
	match target_kind:
		"all_enemies":
			for foe: BattleUnit in hud.opponents:
				if foe.is_alive():
					_targets.append(_anchor(foe))
		"all_allies":
			for ally: BattleUnit in hud.players:
				if ally.is_alive():
					_targets.append(_anchor(ally))
		_:
			if target != null and target.is_alive():
				_targets.append(_anchor(target))
			else:
				_targets.append(_source)
	if _targets.is_empty():
		_targets.append(_source)
	_target = _targets[0]
	_ink = _origin_ink(SurvivalCastingStones.origin(stone_id))
	_duration = 0.68 if _variant == "A" else (0.58 if _variant == "B" else 0.74)
	# A rocha se desfaz/impacta em 78% do voo; a magia original começa NESTE quadro.
	# O estilhaço continua por baixo do VFX original até `_duration`.
	_contact_at = _duration * 0.78
	_t = 0.0
	_active = true
	visible = true
	_rng.seed = absi(String(spell).hash() * 31 + int(_t * 1000.0) + 17)
	set_process(true)
	queue_redraw()
	while _active and is_inside_tree() and _t < _contact_at:
		await get_tree().process_frame
	# Não desativa aqui: o tail do estilhaço termina em _process/_draw.
	queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	if _t >= _duration:
		_active = false
		visible = false
		set_process(false)
	queue_redraw()


func _origin_ink(origin: String) -> Color:
	match origin:
		"animal": return Color("6fd4c3")
		"prayer": return Color("f5e08e")
		_: return Color("e7a05a")


func _anchor(unit: BattleUnit) -> Vector2:
	if unit == null or hud == null:
		return size * 0.5
	var pi: int = hud.players.find(unit)
	if pi >= 0:
		return hud.status_rect(pi).get_center() + Vector2(0, -12)
	var ei: int = hud.opponents.find(unit)
	if ei >= 0:
		return hud.enemy_sprite_rect(ei).get_center()
	return size * 0.5


func _draw() -> void:
	if not _active:
		return
	var t := clampf(_t / _duration, 0.0, 1.0)
	match _variant:
		"B": _draw_b(t)
		"C": _draw_c(t)
		_: _draw_a(t)


func _draw_a(t: float) -> void:
	var travel := clampf(t / 0.78, 0.0, 1.0)
	var ease_t := travel * travel * (3.0 - 2.0 * travel)
	var ctrl := (_source + _target) * 0.5 + Vector2(0, -92.0)
	var pos := _bezier(_source, ctrl, _target, ease_t)
	var scale := 1.0
	if t < 0.12:
		var k := t / 0.12
		pos = _source
		scale = 0.25 + 0.75 * k
		draw_arc(_source, 18.0 + 10.0 * k, 0, TAU, 28, Color(_ink.r, _ink.g, _ink.b, 0.45 * k), 1.6)
		_draw_stone(pos, scale, -0.4, 0.55 + 0.45 * k)
		return
	# Rastro de poeira/energia atrás da pedra.
	for i in 7:
		var back := _bezier(_source, ctrl, _target, maxf(0.0, ease_t - float(i) * 0.030))
		draw_circle(back, 4.4 - float(i) * 0.42, Color(_ink.r, _ink.g, _ink.b, 0.32 - float(i) * 0.038))
	if t <= 0.80:
		_draw_stone(pos, scale, ease_t * TAU * 1.6, 1.0)
	if t > 0.78:
		_draw_burst(_target, (t - 0.78) / 0.22, _targets)


func _draw_b(t: float) -> void:
	var mid := _source.lerp(_target, 0.52) + Vector2(0, -26.0)
	if t < 0.16:
		var k := t / 0.16
		_draw_stone(_source, 0.3 + 0.7 * k, -0.5, k)
		draw_arc(_source, 14.0 + 8.0 * k, 0, TAU, 24, Color(_ink.r, _ink.g, _ink.b, 0.35), 1.5)
		return
	if t < 0.38:
		var k := (t - 0.16) / 0.22
		var pos := _source.lerp(mid, k)
		# Impulso curto: linhas de velocidade.
		for i in 4:
			var off := Vector2(0, (float(i) - 1.5) * 5.0)
			draw_line(pos + off, pos + off - (_source.direction_to(mid) * (22.0 + 8.0 * float(i))),
				Color(_ink.r, _ink.g, _ink.b, 0.40), 1.2)
		_draw_stone(pos, 1.0, k * 1.8, 1.0)
		return
	if t < 0.78:
		var k := (t - 0.38) / 0.40
		# A pedra se fragmenta em glifos que continuam até o alvo.
		for i in 10:
			var spread := Vector2(cos(TAU * float(i) / 10.0), sin(TAU * float(i) / 10.0)) * (12.0 + 18.0 * k)
			var p := mid.lerp(_target, k) + spread * (1.0 - k)
			_draw_glyph(p, 6.5 + 2.5 * (1.0 - k), k * TAU * 2.0, Color(_ink.r, _ink.g, _ink.b, 0.85))
		return
	_draw_burst(_target, (t - 0.78) / 0.22, _targets)


func _draw_c(t: float) -> void:
	var travel := clampf(t / 0.78, 0.0, 1.0)
	var ease_t := travel * travel * (3.0 - 2.0 * travel)
	var ctrl := (_source + _target) * 0.5 + Vector2(34.0, -64.0)
	var pos := _bezier(_source, ctrl, _target, ease_t)
	if t < 0.14:
		var k := t / 0.14
		draw_arc(_source, 18.0 + 12.0 * k, 0, TAU, 28, Color(_ink.r, _ink.g, _ink.b, 0.50 * k), 1.8)
		_draw_stone(_source, 0.3 + 0.7 * k, -0.8 + k * 1.2, k)
		return
	if t < 0.78:
		# Rastro de tinta: fita senoidal com espessura e alpha decrescentes.
		var prev := _bezier(_source, ctrl, _target, maxf(0.0, ease_t - 0.02))
		for i in 16:
			var bt := maxf(0.0, ease_t - float(i) * 0.022)
			var p := _bezier(_source, ctrl, _target, bt)
			var bend := Vector2(0, sin(bt * 18.0 + float(i) * 0.8) * 8.0)
			p += bend * (1.0 - bt)
			draw_line(prev, p, Color(_ink.r, _ink.g, _ink.b, 0.42 - float(i) * 0.021),
				6.2 - float(i) * 0.30)
			prev = p
		_draw_stone(pos, 1.0, ease_t * TAU * 2.8, 1.0)
		return
	_draw_burst(_target, (t - 0.78) / 0.22, _targets)


func _draw_stone(pos: Vector2, scale: float, rot: float, alpha: float) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var a := rot + TAU * float(i) / 9.0
		var r := (12.0 + sin(float(i) * 2.7) * 2.5) * scale
		pts.append(pos + Vector2(cos(a), sin(a)) * r)
	draw_circle(pos + Vector2(1, 5), 12.0 * scale, Color(0.02, 0.01, 0.0, 0.50 * alpha))
	draw_colored_polygon(pts, Color(0.13, 0.08, 0.05, alpha))
	draw_polyline(pts, Color(_ink.r, _ink.g, _ink.b, alpha), 2.0)
	# Gravação: um pequeno ankh/inscrição legível no corpo da pedra.
	var up := Vector2(cos(rot - 0.4), sin(rot - 0.4))
	var right := Vector2(-up.y, up.x)
	draw_line(pos - up * 5.6 * scale, pos + up * 5.6 * scale, Color(_ink.r, _ink.g, _ink.b, alpha), 1.8)
	draw_line(pos - right * 4.2 * scale, pos + right * 4.2 * scale, Color(_ink.r, _ink.g, _ink.b, alpha), 1.5)
	draw_circle(pos - up * 3.4 * scale, 2.0 * scale, Color(_ink.r, _ink.g, _ink.b, alpha))


func _draw_glyph(pos: Vector2, size_px: float, rot: float, col: Color) -> void:
	var a := Vector2(cos(rot), sin(rot)) * size_px
	var b := Vector2(-a.y, a.x)
	draw_line(pos - a, pos + a, col, 1.2)
	draw_line(pos - b, pos, col, 1.0)
	draw_circle(pos, 1.2, col)


func _draw_burst(pos: Vector2, k: float, targets: Array[Vector2]) -> void:
	var ease_k := 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 2.0)
	draw_arc(pos, 12.0 + 56.0 * ease_k, 0, TAU, 40,
		Color(_ink.r, _ink.g, _ink.b, 0.60 * (1.0 - ease_k)), 2.4)
	for i in 12:
		var a := TAU * float(i) / 12.0 + 0.3
		var dir := Vector2(cos(a), sin(a))
		var p0 := pos + dir * (10.0 + 24.0 * ease_k)
		var p1 := p0 + dir * 22.0 * (1.0 - ease_k)
		draw_line(p0, p1, Color(_ink.r, _ink.g, _ink.b, 0.85 * (1.0 - ease_k)), 2.2)
	for target in targets:
		if target == pos:
			continue
		var d := pos.direction_to(target)
		var p := pos.lerp(target, ease_k)
		draw_line(pos, p, Color(_ink.r, _ink.g, _ink.b, 0.35 * (1.0 - ease_k)), 1.4)
		draw_circle(p, 2.6 * (1.0 - ease_k), Color(_ink.r, _ink.g, _ink.b, 0.8 * (1.0 - ease_k)))


func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * a + 2.0 * u * t * b + t * t * c
