class_name EyeCollapseFx
extends RefCounted
## RESERVADO para uma magia futura (criador 2026-12-03): um olho grotesco se abre no peito do alvo,
## o encara e a silhueta é sugada para dentro dele em blocos, deixando uma mancha no chão.
## Era a opção 3 do protótipo de morte dos inimigos; guardada aqui sem estar ligada a nada.
## Uso: EyeCollapseFx.draw(canvas, silhueta, caixa_da_arte, idade_em_segundos, tinta, semente) por DURATION s.

const DURATION := 1.85
const RUBRO := Color("c0302a")
const RUBRO_DEEP := Color("6e1817")
const CREAM := Color("f3e6c8")
const BOIL_FPS := 12.0


static func draw(canvas: CanvasItem, texture: Texture2D, art: Rect2, age: float, ink: Color, seed: int) -> void:
	_eye(canvas, texture, art, age, ink, seed)
	canvas.draw_set_transform(Vector2.ZERO)


static func _ease_in(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x


static func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


static func _boil(t: float) -> float:
	return floorf(t * BOIL_FPS) / BOIL_FPS


static func _shadow(canvas: CanvasItem, art: Rect2, alpha: float) -> void:
	if alpha <= 0.0:
		return
	canvas.draw_set_transform(Vector2(art.get_center().x, art.end.y + 4.0), 0.0, Vector2(1.0, 6.0 / 44.0))
	canvas.draw_circle(Vector2.ZERO, art.size.x * 0.42, Color(0, 0, 0, alpha))
	canvas.draw_set_transform(Vector2.ZERO)


static func _halo(canvas: CanvasItem, texture: Texture2D, art: Rect2, color: Color, spread: float) -> void:
	if color.a <= 0.0:
		return
	for o in [Vector2(spread, 0), Vector2(-spread, 0), Vector2(0, spread), Vector2(0, -spread)]:
		canvas.draw_texture_rect(texture, Rect2(art.position + o, art.size), false, color)


# ------------------------------------------------------------------ 3 · OLHO

static func _draw_eye(canvas: CanvasItem, center: Vector2, w: float, openness: float, look: Vector2, glow: float) -> void:
	if openness <= 0.02:
		canvas.draw_line(center - Vector2(w * 0.5, 0), center + Vector2(w * 0.5, 0), RUBRO, 2.0)
		return
	var h := w * 0.28 * openness
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var u := -1.0 + 2.0 * float(i) / n
		var y := h * (1.0 - u * u)
		upper.append(center + Vector2(u * w * 0.5, -y))
		lower.append(center + Vector2(u * w * 0.5, y * 0.8))
	var poly := PackedVector2Array(upper)
	for i in range(lower.size() - 1, -1, -1):
		poly.append(lower[i])
	if glow > 0.0:
		for g in 3:
			canvas.draw_circle(center, w * (0.55 + 0.14 * g), Color(RUBRO, glow * 0.12))
	canvas.draw_colored_polygon(poly, CREAM)
	var iris_r := minf(h * 0.95, w * 0.17)
	canvas.draw_circle(center + look, iris_r, RUBRO)
	canvas.draw_circle(center + look, iris_r * 0.62, RUBRO_DEEP)
	canvas.draw_rect(Rect2(center + look - Vector2(1.5, iris_r * 0.85), Vector2(3.0, iris_r * 1.7)), Color.BLACK)
	var outline := PackedVector2Array(upper)
	canvas.draw_polyline(outline, RUBRO, 2.0)
	canvas.draw_polyline(lower, RUBRO, 2.0)
	for i in 7:
		var u := -0.75 + 1.5 * float(i) / 6.0
		var base := center + Vector2(u * w * 0.5, -h * (1.0 - u * u))
		canvas.draw_line(base, base + Vector2(u * 4.0, -5.0 - 3.0 * openness), RUBRO, 1.5)


static func _eye(canvas: CanvasItem, texture: Texture2D, art: Rect2, t: float, ink: Color, seed: int) -> void:
	var total: float = DURATION
	var bt := _boil(t)
	var open_t := clampf((t - 0.12) / 0.33, 0.0, 1.0)
	var close_t := clampf((t - 1.45) / 0.32, 0.0, 1.0)
	var openness := _ease_out(open_t) * (1.0 - _ease_in(close_t))
	var pull := t - 0.85
	var eye_c := Vector2(art.get_center().x, art.position.y + art.size.y * 0.36)
	var eye_w := art.size.x * 0.62
	var fade := 1.0 - clampf((t - 1.5) / (total - 1.5), 0.0, 1.0)
	# Mancha escura que o olho deixa no chão.
	_shadow(canvas, art, 1.0)
	if t > 1.1:
		var stain := clampf((t - 1.1) / 0.4, 0.0, 1.0) * fade
		canvas.draw_set_transform(Vector2(art.get_center().x, art.end.y + 3.0), 0.0, Vector2(1.0, 0.14))
		canvas.draw_circle(Vector2.ZERO, art.size.x * 0.4, Color(RUBRO_DEEP, stain * 0.9))
		canvas.draw_circle(Vector2.ZERO, art.size.x * 0.3, Color(0, 0, 0, stain))
		canvas.draw_set_transform(Vector2.ZERO)
	var cols := 9
	var rows := 13
	var cell := Vector2(art.size.x / cols, art.size.y / rows)
	var tex_size := texture.get_size()
	var tremor_amp := clampf((t - 0.45) / 0.4, 0.0, 1.0) * (1.0 - clampf(pull / 0.3, 0.0, 1.0))
	var any_left := false
	if pull < 0.0:
		_halo(canvas, texture, art, Color(RUBRO, 0.45 * clampf(t / 0.3, 0.0, 1.0) * (0.7 + 0.3 * sin(bt * 26.0))), 3.0)
	for r in rows:
		for c in cols:
			var src := Rect2(Vector2(c / float(cols) * tex_size.x, r / float(rows) * tex_size.y),
					Vector2(tex_size.x / cols, tex_size.y / rows))
			var home := art.position + Vector2(c * cell.x, r * cell.y)
			var center := home + cell * 0.5
			var dist := (center - eye_c).length() / maxf(1.0, art.size.length() * 0.5)
			var life := clampf((pull - dist * 0.4) / 0.38, 0.0, 1.0)
			if life >= 1.0:
				continue
			any_left = true
			var tremor := Vector2(sin(bt * 70.0 + c * 2.3 + r) * tremor_amp * 1.6, cos(bt * 60.0 + r * 1.7) * tremor_amp * 0.8)
			var pos := center.lerp(eye_c, _ease_in(life))
			var swirl := (eye_c - center).orthogonal().normalized() * sin(life * PI) * 20.0 * (1.0 if (c + r) % 2 == 0 else -1.0)
			var size := cell * (1.0 - 0.85 * life) + Vector2(0.6, 0.6)
			var col := ink
			if t < 0.12:
				col = ink.lerp(CREAM, 1.0 - t / 0.12)
			if life > 0.0:
				col = ink.lerp(RUBRO, clampf(life * 2.0, 0.0, 1.0)).lerp(CREAM, clampf((life - 0.55) * 2.0, 0.0, 1.0))
			col.a = 1.0 - _ease_in(clampf((life - 0.6) / 0.4, 0.0, 1.0))
			var d := Rect2(pos + swirl + tremor - size * 0.5, size)
			canvas.draw_texture_rect_region(texture, d, src, col)
	var look := Vector2(sin(bt * 5.0) * 2.0, cos(bt * 4.0) * 1.0)
	_draw_eye(canvas, eye_c, eye_w * (1.0 + 0.25 * clampf(pull / 0.5, 0.0, 1.0)), openness, look, clampf(open_t, 0.0, 1.0) * (1.0 - close_t))
