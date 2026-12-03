class_name EnemyDeathFx
extends RefCounted
## Protótipo (criador 2026-12-03, 4ª versão): morte de inimigo SIMPLES e RÁPIDA, desenhada no HUD de
## combate sobre a silhueta (substitui o sumiço instantâneo). Sem partículas, sem cenário próprio.
## Reservados para magias futuras: EyeCollapseFx (olho que suga) e AscendFx (colunas de luz subindo).
## Escolha a opção com EXODUS_DEATH_STYLE (1, 2 ou 3) ou `EnemyDeathFx.style`.
##   1 · PISCAR: a silhueta pisca em creme duas vezes e some. 0,30 s.
##   2 · ACHATAR: a silhueta achata no chão como uma linha rubra e some. 0,30 s.
##   4 · PISCAR + PIXELAR (escolha do criador): pisca em creme duas vezes e então pixela. 0,35 s.
##   3 · PIXELAR: a silhueta se desfaz em pixels de 4 px por pontilhado (Bayer), sem brasas. 0,40 s.
## Só desenho: nenhuma regra de combate muda.

const DURATIONS := {1: 0.30, 2: 0.30, 3: 0.40, 4: 0.35}
const RUBRO := Color("c0302a")
const CREAM := Color("f3e6c8")
const BLINK_STEP := 0.05
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var style: int = _env_style()


static func _env_style() -> int:
	var raw := OS.get_environment("EXODUS_DEATH_STYLE")
	return clampi(int(raw), 1, 4) if not raw.is_empty() else 4


static func duration() -> float:
	return float(DURATIONS[clampi(style, 1, 4)])


## `ink` é a cor da silhueta viva (preto; verde nos Floater Eyes). `seed` não é usado nas opções simples.
static func draw(canvas: CanvasItem, texture: Texture2D, art: Rect2, age: float, ink: Color, _seed: int) -> void:
	if age >= duration():
		return
	match clampi(style, 1, 4):
		1: _blink(canvas, texture, art, age, ink)
		2: _squash(canvas, texture, art, age, ink)
		3: _pixelate(canvas, texture, art, age, ink, DURATIONS[3])
		4: _combo(canvas, texture, art, age, ink)


# 1 · PISCAR: creme, tinta, creme, some (cada fase = 3 quadros a 60 FPS... 0,075 s).
static func _blink(canvas: CanvasItem, texture: Texture2D, art: Rect2, t: float, ink: Color) -> void:
	var phase := int(t / BLINK_STEP)
	if phase == 0 or phase == 2:
		canvas.draw_texture_rect(texture, art, false, CREAM)
	elif phase == 1:
		canvas.draw_texture_rect(texture, art, false, ink)


# 2 · ACHATAR: a altura cai a zero rente ao chão; a cor passa de creme a rubro.
static func _squash(canvas: CanvasItem, texture: Texture2D, art: Rect2, t: float, ink: Color) -> void:
	var k := clampf(t / DURATIONS[2], 0.0, 1.0)
	var h := art.size.y * (1.0 - k * k)
	var wide := 1.0 + 0.5 * k
	var w := art.size.x * wide
	var col := CREAM.lerp(RUBRO, clampf(k * 2.0, 0.0, 1.0))
	if k < 0.2:
		col = ink.lerp(CREAM, k / 0.2)
	canvas.draw_texture_rect(texture, Rect2(Vector2(art.get_center().x - w * 0.5, art.end.y - h), Vector2(w, maxf(h, 1.0))), false, col)


# 3 · PIXELAR: pixels somem em ordem Bayer + de baixo para cima, sem brasas.
static func _pixelate(canvas: CanvasItem, texture: Texture2D, art: Rect2, t: float, ink: Color, total: float) -> void:
	var px := 4.0
	var cols := int(ceil(art.size.x / px))
	var rows := int(ceil(art.size.y / px))
	var tex_size := texture.get_size()
	var lim := clampf(t / total, 0.0, 1.0) * 1.05
	var col := ink.lerp(CREAM, clampf(1.0 - t / 0.08, 0.0, 1.0))
	for r in rows:
		for c in cols:
			var th := (float(BAYER[(r % 4) * 4 + (c % 4)]) + 0.5) / 16.0 * 0.6 + (1.0 - float(r) / rows) * 0.4
			if lim > th:
				continue
			var src := Rect2(Vector2(c * px / art.size.x * tex_size.x, r * px / art.size.y * tex_size.y),
					Vector2(px / art.size.x * tex_size.x, px / art.size.y * tex_size.y))
			canvas.draw_texture_rect_region(texture, Rect2(art.position + Vector2(c * px, r * px), Vector2(px, px)), src, col)


# 4 · PISCAR + PIXELAR: três fases de 0,05 s (creme, tinta, creme) e depois pixela por 0,20 s.
static func _combo(canvas: CanvasItem, texture: Texture2D, art: Rect2, t: float, ink: Color) -> void:
	if t < BLINK_STEP * 3.0:
		_blink(canvas, texture, art, t, ink)
	else:
		_pixelate(canvas, texture, art, t - BLINK_STEP * 3.0, CREAM, 0.20)
