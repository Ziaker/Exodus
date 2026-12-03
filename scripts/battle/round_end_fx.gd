class_name RoundEndFX
extends Control
## D-229: feedback de FIM DE ROUND (prototipo A2 escolhido pelo criador, 2026-12-02).
## 1) cada nome da faixa de turnos leva um corte rubro com clarao, faiscas e tremor;
## 2) a faixa some e "ROUND NN  END" bate grande no lugar dela (risco de luz, tremor forte, arena escurece);
## 3) a faixa renasce nome a nome com estouro ocre e o contador do canto pisca.
## O controlador espera `relit` (momento em que o round seguinte comeca e o HUD anuncia "ROUND NN+1");
## o estouro dos nomes termina por cima do novo round.

signal relit

const DURATION := 2.6
const TURN_DURATION := 0.34  # corte de fim de turno (so o golpe, sem batida nem renascer)
const STRIKE_FIRST := 0.06
const STRIKE_LAST := 0.30
const SLAM_T := 0.42
const RELIGHT_T := 0.76
const OCRE := Color("b17a35")
const RUBRO := Color("b0302c")
const AMEIXA := Color("1c0e11")
const CREME := Color("fff9f2")
const COUNTER := Rect2(5, 1, 50, 14)

var hud: Control
var battle: Node
var age := 0.0
var playing := false
var round_number := 1
var _relit_sent := false
var _shaken := {}
var _turn_unit: BattleUnit = null  # != null: modo corte de turno (so esta unidade)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func is_busy() -> bool:
	return playing


## Toca o efeito do fim do round `n`; retorna logo (aguarde `relit`).
func play(n: int) -> void:
	round_number = n
	age = 0.0
	_turn_unit = null
	playing = true
	_relit_sent = false
	_shaken.clear()
	set_process(true)
	queue_redraw()


## Corte de linhas no fim do turno de UM combatente (ideia provisoria; liga/desliga nas configuracoes).
## Retorna quando o golpe termina.
func play_turn_cut(unit: BattleUnit) -> void:
	_turn_unit = unit
	age = 0.0
	playing = true
	_relit_sent = false
	_shaken.clear()
	set_process(true)
	queue_redraw()
	while playing and is_inside_tree():
		await get_tree().process_frame


func _turn_index() -> int:
	var entries: Array = hud.turn_strip_entries()
	for i in entries.size():
		if entries[i].unit == _turn_unit:
			return i
	return -1


func _process(delta: float) -> void:
	age += delta
	if _turn_unit != null:
		if age >= TURN_DURATION or _turn_index() < 0:
			playing = false
			_turn_unit = null
			set_process(false)
		elif not _shaken.has("turn") and age / TURN_DURATION >= 0.1:
			_shaken["turn"] = true
			_camera_shake(2.0, 0.07)
		queue_redraw()
		return
	var t := age / DURATION
	var rects: Array = hud.turn_strip_rects()
	for i in rects.size():
		var st := _strike_t(i, rects.size())
		if t >= st and not _shaken.has(i):
			_shaken[i] = true
			_camera_shake(2.0, 0.07)
	if t >= SLAM_T and not _shaken.has("slam"):
		_shaken["slam"] = true
		_camera_shake(4.0, 0.14)
	if t >= RELIGHT_T and not _relit_sent:
		_relit_sent = true
		relit.emit()
	if age >= DURATION:
		playing = false
		set_process(false)
	queue_redraw()


func _camera_shake(px: float, dur: float) -> void:
	if battle != null and battle.get("grotesque_fx") != null:
		battle.grotesque_fx.camera_shake(px, dur)


func _strike_t(i: int, n: int) -> float:
	return lerpf(STRIKE_FIRST, STRIKE_LAST, float(i) / maxf(1.0, n - 1))


func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3) + c * pow(x - 1.0, 2)


func _pulse(t: float, at: float, w: float) -> float:
	return maxf(0.0, 1.0 - absf(t - at) / w)


func _font() -> Font:
	return hud.ui_bold


func _txt(s: String, center: Vector2, px: int, col: Color) -> void:
	var f := _font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := (center - Vector2(w * 0.5, -px * 0.35)).round()
	for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		draw_string(f, at + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(AMEIXA, col.a))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw() -> void:
	if not playing or hud == null:
		return
	if _turn_unit != null:
		_draw_turn_cut()
		return
	var t := age / DURATION
	var rects: Array = hud.turn_strip_rects()
	if rects.is_empty():
		return
	var strip_box: Rect2 = rects[0]
	for rr in rects:
		strip_box = strip_box.merge(rr)
	strip_box = strip_box.grow(2)
	var cy := strip_box.get_center().y
	var stage_h := 298.0  # so a arena (o log e os paineis ficam legiveis)
	# arena escurece da batida ate o renascer
	var dim := _ease((t - SLAM_T + 0.02) / 0.05) * (1.0 - _ease((t - RELIGHT_T) / 0.1))
	if dim > 0.0:
		draw_rect(Rect2(0, 16, size.x, stage_h - 16), Color(AMEIXA, 0.55 * dim))
	# 1) golpes
	for i in rects.size():
		var r: Rect2 = rects[i]
		var st := _strike_t(i, rects.size())
		var k := _ease((t - st) / 0.03)
		if k > 0.0 and t < SLAM_T - 0.02:
			var flash := _pulse(t, st + 0.015, 0.03)
			if flash > 0.0:
				draw_rect(r.grow(2), Color(CREME, 0.85 * flash))
			var y := r.position.y + r.size.y * 0.5
			var a := Vector2(r.position.x - 4, y + 3)
			var b := Vector2(r.end.x + 4, y - 3)
			draw_line(a, a.lerp(b, k), RUBRO, 3.0)
			draw_line(a + Vector2(0, -1), a.lerp(b, k) + Vector2(0, -1), Color(CREME, 0.5 * flash), 1.0)
			var sp := _ease((t - st) / 0.1)
			if sp > 0.0 and sp < 1.0:
				for j in 8:
					var ang := -PI * 0.5 + (j - 3.5) * 0.45 + i
					var d := (6.0 + 16.0 * sp) * 1.2
					var p := r.get_center() + Vector2(cos(ang), sin(ang) * 0.6) * d + Vector2(0, 6.0 * sp * sp)
					draw_rect(Rect2(p.round(), Vector2(2, 2) if j % 2 == 0 else Vector2(1, 1)), Color(OCRE.lightened(0.3), 1.0 - sp))
	# 2) batida
	if t >= SLAM_T - 0.02 and t < RELIGHT_T + 0.02:
		var label := "ROUND %02d  END" % round_number
		var land := _back((t - SLAM_T + 0.02) / 0.06)
		var px := int(round(lerpf(32.0, 15.0, land)))
		var w := _font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var box := Rect2(Vector2(strip_box.get_center().x - w * 0.5 - 12, cy - px * 0.5 - 4).round(), Vector2(w + 24, px + 8).round())
		# tudo da batida (cobertura, moldura, texto) some junto, sem sobrar caixa escura no renascer
		var fade := 1.0 - _ease((t - RELIGHT_T + 0.04) / 0.05)
		draw_rect(strip_box.merge(box), Color(AMEIXA, fade))
		draw_rect(box, Color(RUBRO, fade), false, 2.0)
		var burst := _pulse(t, SLAM_T + 0.01, 0.05)
		if burst > 0.0:
			draw_rect(Rect2(0, cy - 1, size.x, 2), Color(OCRE, burst))
			draw_rect(Rect2(0, cy - 2, size.x, 4), Color(OCRE, 0.35 * burst))
			draw_rect(box.grow(3), Color(CREME, 0.6 * burst), false, 1.0)
		_txt(label, box.get_center() + Vector2(0, -1), px, Color(CREME, fade))
	# 3) renascer
	for i in rects.size():
		var r: Rect2 = rects[i]
		var pop := _pulse(t, RELIGHT_T + 0.02 + i * 0.035, 0.04)
		if pop > 0.0:
			var g := r.grow(1 + int(pop * 3))
			draw_rect(g, Color(OCRE, 0.55 * pop))
			draw_rect(g, Color(CREME, pop), false, 1.0)
	var cflash := _pulse(t, RELIGHT_T + 0.03, 0.06)
	if cflash > 0.0:
		draw_rect(COUNTER.grow(1), Color(OCRE, 0.5 * cflash))


## Mesmo golpe rubro do fim de round (clarao, risco, faiscas), so na faixa do combatente que acabou de agir.
func _draw_turn_cut() -> void:
	var idx := _turn_index()
	if idx < 0:
		return
	var rects: Array = hud.turn_strip_rects()
	if idx >= rects.size():
		return
	var r: Rect2 = rects[idx]
	var t := age / TURN_DURATION
	var st := 0.1
	var k := _ease((t - st) / 0.25)
	if k <= 0.0:
		return
	var flash := _pulse(t, st + 0.08, 0.2)
	if flash > 0.0:
		draw_rect(r.grow(2), Color(CREME, 0.85 * flash))
	var y := r.position.y + r.size.y * 0.5
	var a := Vector2(r.position.x - 4, y + 3)
	var b := Vector2(r.end.x + 4, y - 3)
	draw_line(a, a.lerp(b, k), RUBRO, 3.0)
	draw_line(a + Vector2(0, -1), a.lerp(b, k) + Vector2(0, -1), Color(CREME, 0.5 * flash), 1.0)
	var sp := _ease((t - st) / 0.6)
	if sp > 0.0 and sp < 1.0:
		for j in 8:
			var ang := -PI * 0.5 + (j - 3.5) * 0.45 + idx
			var d := (6.0 + 16.0 * sp) * 1.2
			var p := r.get_center() + Vector2(cos(ang), sin(ang) * 0.6) * d + Vector2(0, 6.0 * sp * sp)
			draw_rect(Rect2(p.round(), Vector2(2, 2) if j % 2 == 0 else Vector2(1, 1)), Color(OCRE.lightened(0.3), 1.0 - sp))
