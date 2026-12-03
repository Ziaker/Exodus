class_name AscendFx
extends RefCounted
## RESERVADO para uma magia futura (criador 2026-12-03): a silhueta vira luz creme e se estica em
## colunas verticais que sobem com ritmos diferentes, deixando um anel de luz no chão e fagulhas ocre.
## Não está ligado a nada. Chame `AscendFx.draw(canvas, texture, art, age, ink, seed)` com age 0..DURATION.

const DURATION := 1.70
const OCRE := Color("e0a43a")
const CREAM := Color("f3e6c8")
const BOIL_FPS := 12.0


static func _hash(a: int, b: int, seed: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (seed * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h) % 10007) / 10007.0


static func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


static func _ease_in(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x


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


static func draw(canvas: CanvasItem, texture: Texture2D, art: Rect2, t: float, ink: Color, seed: int) -> void:
	var bt := floorf(t * BOIL_FPS) / BOIL_FPS
	var strips := 30
	var w := art.size.x / strips
	var tex_size := texture.get_size()
	_shadow(canvas, art, 1.0 - clampf((t - 0.5) / 0.6, 0.0, 1.0))
	var ring := clampf((t - 0.10) / 1.1, 0.0, 1.0)
	if ring > 0.0 and ring < 1.0:
		canvas.draw_set_transform(Vector2(art.get_center().x, art.end.y + 4.0), 0.0, Vector2(1.0, 0.16))
		canvas.draw_arc(Vector2.ZERO, art.size.x * (0.25 + 0.55 * _ease_out(ring)), 0.0, TAU, 40, Color(CREAM, 0.85 * (1.0 - ring)), 3.0)
		canvas.draw_arc(Vector2.ZERO, art.size.x * (0.2 + 0.45 * _ease_out(ring)), 0.0, TAU, 40, Color(OCRE, 0.6 * (1.0 - ring)), 2.0)
		canvas.draw_set_transform(Vector2.ZERO)
	var glow := _ease_out(t / 0.40)
	if t < 0.90:
		_halo(canvas, texture, art, Color(CREAM, 0.45 * glow * (1.0 - clampf((t - 0.5) / 0.4, 0.0, 1.0))), 3.0)
	for i in strips:
		var delay := 0.35 + _hash(i, 1, seed) * 0.35
		var src := Rect2(Vector2(i / float(strips) * tex_size.x, 0.0), Vector2(tex_size.x / strips, tex_size.y))
		var life := clampf((t - delay) / 1.0, 0.0, 1.0)
		if life >= 1.0:
			continue
		var col := ink.lerp(CREAM, glow)
		if life > 0.0:
			col = CREAM.lerp(OCRE, clampf((life - 0.25) * 1.6, 0.0, 1.0))
			col.a = 1.0 - _ease_in(clampf((life - 0.35) / 0.65, 0.0, 1.0))
		var rise := _ease_in(life) * (30.0 + 50.0 * _hash(i, 2, seed))
		var stretch := 1.0 + life * (0.25 + 0.55 * _hash(i, 3, seed))
		var h := art.size.y * stretch
		var sway := sin(bt * 14.0 + i * 0.9) * 2.0 * life
		canvas.draw_texture_rect_region(texture, Rect2(Vector2(art.position.x + i * w + sway, art.end.y - h - rise), Vector2(w + 0.6, h)), src, col)
	var sparks_t := t - 0.35
	if sparks_t > 0.0:
		for k in 16:
			var life := clampf((sparks_t - _hash(k, 4, seed) * 0.4) / 0.9, 0.0, 1.0)
			if life <= 0.0 or life >= 1.0:
				continue
			var x := art.position.x + art.size.x * (0.15 + 0.7 * _hash(k, 5, seed))
			var y := art.end.y - art.size.y * (0.1 + 0.8 * _hash(k, 6, seed)) - 70.0 * _ease_out(life)
			var sz := 3.0 + 2.0 * _hash(k, 7, seed)
			canvas.draw_rect(Rect2(Vector2(x, y), Vector2(sz, sz)), Color(OCRE, 1.0 - life))
	canvas.draw_set_transform(Vector2.ZERO)
