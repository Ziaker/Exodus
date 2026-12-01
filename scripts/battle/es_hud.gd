extends RefCounted
## D-193 HUD do Escudo Mágico, escolhido pelo criador (2026-11-29) no protótipo
## prototypes/es-hud/es_hud_vidro_v2.html: ícone de escudo + número em azul claro (mais claro que
## o EN) no cartão e sob a figura; quebrado mostra o texto BROKEN em vermelho (efeito de status);
## a quebra desfaz uma lâmina em pixels sobre o cartão inteiro e em volta da figura.
## O escudo pisca em branco quando leva dano (criador 2026-11-29).
## Nada além disso (criador: não acrescentar efeito que ele não pediu).

const INK := Color("c4efff")
const FILL := Color("78b9d6")
const EMPTY := Color("14222c")
const BROKEN_INK := Color("ff4a3d")
## Escudo em pixels: '#' contorno, '+' miolo (enche conforme o ES).
const SHIELD: Array[String] = [
	"###########", "#+++++++++#", "#+++++++++#", "#+++++++++#", "#+++++++++#", "#+++++++++#",
	".#+++++++#.", ".#+++++++#.", "..#+++++#..", "...#+++#...", "....#+#....", ".....#.....",
]
const BREAK_SECONDS := 0.85
## Piscada do escudo ao levar dano.
const BLINK_SECONDS := 0.4
const BLINK_HZ := 12.0
const BREAK_STEPS := 24.0
const BLOCK := 4.0
## Lâmina em volta da figura (proporções do retângulo dela) e ponto do impacto.
const PANE: Array[Vector2] = [Vector2(0.492, 0.015), Vector2(0.825, 0.154), Vector2(0.984, 0.446),
	Vector2(0.889, 0.769), Vector2(0.667, 0.969), Vector2(0.317, 0.969), Vector2(0.079, 0.754),
	Vector2(0.016, 0.431), Vector2(0.175, 0.138)]
const PANE_IMPACT := Vector2(0.603, 0.369)
const CARD_IMPACT := Vector2(0.62, 0.45)

## id da unidade -> {"es", "broken", "break" e "hit" (segundos desde a quebra / o golpe)}.
var _state: Dictionary = {}


func state_of(unit: BattleUnit) -> Dictionary:
	if not _state.has(unit.id):
		_state[unit.id] = {"es": unit.current_es, "broken": unit.es_broken, "break": 99.0, "hit": 99.0}
	return _state[unit.id]


## Percebe o golpe e a quebra comparando com o quadro anterior.
func tick(delta: float, units: Array) -> void:
	for unit: BattleUnit in units:
		if not unit.stats.es_bearer:
			continue
		var a := state_of(unit)
		a["break"] = float(a["break"]) + delta
		a.hit = float(a.hit) + delta
		if unit.current_es < int(a.es) and not unit.es_broken:
			a.hit = 0.0
		a.es = unit.current_es
		if unit.es_broken and not a.broken:
			a["break"] = 0.0
		elif not unit.es_broken:
			a["break"] = 99.0
		a.broken = unit.es_broken


func breaking(unit: BattleUnit) -> bool:
	return unit.stats.es_bearer and float(state_of(unit)["break"]) <= BREAK_SECONDS


## Quadro branco da piscada.
func blinking(unit: BattleUnit) -> bool:
	var age := float(state_of(unit).hit)
	return age < BLINK_SECONDS and int(age * BLINK_HZ) % 2 == 0


func _number(unit: BattleUnit, with_max: bool) -> String:
	var value := str(unit.current_es)
	return value + "/%d" % unit.max_es() if with_max else value


func _icon_width(px: int) -> float:
	return 11.0 * float(px) / 13.0 + 3.0


## Largura de "ícone + número" ou de BROKEN.
func block_width(hud: Control, unit: BattleUnit, px: int, with_max: bool) -> float:
	if unit.es_broken:
		return hud._width("BROKEN", px, true)
	var value := str(unit.max_es())
	if with_max:
		value += "/%d" % unit.max_es()
	return _icon_width(px) + hud._width(value, px, true)


func _shield(hud: Control, at: Vector2, size: float, share: float, alpha: float, white: bool) -> void:
	var level := 11 - int(round(share * 10.0))
	for row in SHIELD.size():
		for col in SHIELD[row].length():
			var mark := SHIELD[row][col]
			if mark == ".":
				continue
			var ink := INK if mark == "#" else (FILL if row >= level and share > 0.0 else EMPTY)
			if white and mark != ".":
				ink = Color.WHITE
			hud.draw_rect(Rect2(at + Vector2(col, row) * size, Vector2(size + 0.05, size + 0.05)), Color(ink, alpha))


## "ícone + número" (ou BROKEN em vermelho) com a linha de base em `at`.
func draw_value(hud: Control, unit: BattleUnit, at: Vector2, px: int, with_max: bool, alpha: float = 1.0) -> void:
	if unit.es_broken:
		hud._str("BROKEN", at.x, at.y, Color(BROKEN_INK, alpha), px, true,
				HORIZONTAL_ALIGNMENT_LEFT, Color(0, 0, 0, 0.8 * alpha))
		return
	var share := clampf(float(unit.current_es) / float(maxi(1, unit.max_es())), 0.0, 1.0)
	var white := blinking(unit)
	_shield(hud, at + Vector2(0, -float(px) + 1.0), float(px) / 13.0, share, alpha, white)
	hud._str(_number(unit, with_max), at.x + _icon_width(px), at.y, Color(Color.WHITE if white else INK, alpha), px, true,
			HORIZONTAL_ALIGNMENT_LEFT, Color(0, 0, 0, 0.8 * alpha))


## A quebra sobre o cartão inteiro.
func draw_card_overlay(hud: Control, unit: BattleUnit, card: Rect2) -> void:
	if breaking(unit):
		_pixels(hud, float(state_of(unit)["break"]), card, card.position + card.size * CARD_IMPACT,
				PackedVector2Array(), card, unit)


## Distância dos pés da figura à base do valor: uma linha própria abaixo da fileira de status (D-210).
const FOE_VALUE_DROP := 36.0


## Lâmina em pixels em volta da figura (nunca sobre o Battle Log) e o valor sob ela.
func draw_foe(hud: Control, unit: BattleUnit, art: Rect2) -> void:
	if breaking(unit):
		var pane := art.grow_individual(4.0, 14.0, 4.0, 8.0)
		var shape := PackedVector2Array()
		for p in PANE:
			shape.append(pane.position + pane.size * p)
		var limit := Rect2(0.0, 0.0, hud.SCREEN.x, hud.BATTLE_LOG_RECT.position.y)
		_pixels(hud, float(state_of(unit)["break"]), pane, pane.position + pane.size * PANE_IMPACT, shape, limit, unit)
	var px := 10 if unit.es_broken else 11
	var width := block_width(hud, unit, px, false)
	draw_value(hud, unit, Vector2(art.get_center().x - width * 0.5, art.end.y + FOE_VALUE_DROP), px, false)


## A lâmina azul acende e se desfaz em blocos a partir do impacto; alguns caem.
## `shape` vazio = retângulo inteiro; `limit` é o que nunca é ultrapassado.
func _pixels(hud: Control, age: float, area: Rect2, impact: Vector2, shape: PackedVector2Array, limit: Rect2,
		unit: BattleUnit) -> void:
	var t := floorf(age * BREAK_STEPS) / BREAK_STEPS
	if t > BREAK_SECONDS:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + absi(String(unit.id).hash())
	var far := area.size.length() * 0.75
	var rows := int(ceil(area.size.y / BLOCK))
	var cols := int(ceil(area.size.x / BLOCK))
	for row in rows:
		for col in cols:
			var r := rng.randf()
			var p := area.position + Vector2(col, row) * BLOCK
			if not shape.is_empty() and not Geometry2D.is_point_in_polygon(p + Vector2.ONE * BLOCK * 0.5, shape):
				continue
			var start := 0.14 + p.distance_to(impact) / far * 0.42 + r * 0.08
			var local := t - start
			if local < 0.0:
				var alpha := 0.55 if t < 0.1 else (0.3 if (row + col) % 2 == 0 else 0.1)
				_block(hud, Rect2(p, Vector2(BLOCK, BLOCK)), limit, Color(INK, alpha))
			elif local < 0.2 and r > 0.68:
				var drop := floorf(local * local * 220.0 / 2.0) * 2.0
				var side := BLOCK - 1.0 if local < 0.12 else 2.0
				_block(hud, Rect2(p + Vector2(0, drop), Vector2(side, side)), limit,
						Color(INK, 0.75 if local < 0.12 else 0.4))


func _block(hud: Control, r: Rect2, limit: Rect2, ink: Color) -> void:
	var clipped := r.intersection(limit)
	if clipped.size.x > 0.0 and clipped.size.y > 0.0:
		hud.draw_rect(clipped, ink)
