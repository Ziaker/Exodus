extends Control
## D-049 (creator, 2026-11-22): counter-attack exchange on two rails. Top rail is the
## opponent's (red pointer, right to left, speed by AGI ratio); bottom rail is the
## player's (white pointer, left to right). Each side presses once; the enemy AI
## presses at a random moment. A press while both pointers still move and sit within
## 2% of each other is a perfect interruption. Drawn with primitives only.

signal finished(result: Dictionary)

const RAIL_GAP := 3.0
const RED_POINTER := Color("ff2a2a")
const WHITE_POINTER := Color("ffffff")
const BEAM_COLOR := Color("d0aa64")
const POINT_COLOR := Color("80df9c")

## "panel": the two rails inside the reacting hero's status panel.
## "enemy": the two rails over the counter-attacking enemy's column.
var style := "panel"
var visual_style: StringName = &""
var red_rect := Rect2()
var white_rect := Rect2()
var white_duration := 1.0
var red_duration := 1.0
var white_half := BattleMath.POINT_HALF_WIDTH
var red_half := BattleMath.POINT_HALF_WIDTH
var white_blast_half := BattleMath.BEAM_HALF_WIDTH
var red_blast_half := BattleMath.BEAM_HALF_WIDTH
var white_ptr_px: int = BattleMath.DEFAULT_POINTER_PX
var red_ptr_px: int = BattleMath.DEFAULT_POINTER_PX
var wide_clash_enabled := true
var slow_mo_enabled := true
var clash_gap := BattleMath.WIDE_INTERRUPT_GAP
var ai_press_time := 0.5
## Se false, a IA adia o aperto enquanto os ponteiros estiverem alinhados (nao toma a interrupcao perfeita).
var ai_perfect_ok := true
## Plano B da IA: se o heroi apertar antes do encontro (sem perfeita), ela larga o encontro e aperta na marca neste instante (-1 = sem plano B).
var ai_mark_time := -1.0
var _ai_deferred := false
var elapsed := 0.0
var _anim_elapsed := 0.0
var running := false
var white_stop := -1.0
var red_stop := -1.0
var white_result: int = BattleMath.RhythmResult.MISS
var red_result: int = BattleMath.RhythmResult.MISS
var white_perfect := false
var red_perfect := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = preload("res://scripts/battle/playable_hud.gd").SCREEN
	hide()


func _white_ptr_half() -> float:
	var w := maxf(1.0, white_rect.size.x - (2.0 if style == "panel" else 0.0))
	return BattleMath.pointer_half_width(float(white_ptr_px), w)


func _red_ptr_half() -> float:
	var w := maxf(1.0, red_rect.size.x - (2.0 if style == "panel" else 0.0))
	return BattleMath.pointer_half_width(float(red_ptr_px), w)


func _recompute_clash_gap() -> void:
	clash_gap = BattleMath.counter_clash_gap(_white_ptr_half(), _red_ptr_half(), wide_clash_enabled)


func start(kind: String, top: Rect2, bottom: Rect2, white_seconds: float, red_seconds: float,
		white_point_half: float, red_point_half: float, ai_time: float,
		opts: Dictionary = {}) -> void:
	style = kind
	red_rect = top
	white_rect = bottom
	white_duration = maxf(0.05, white_seconds)
	red_duration = maxf(0.05, red_seconds)
	white_half = clampf(white_point_half, BattleMath.POINT_MIN_HALF_WIDTH * 0.5, BattleMath.BEAM_HALF_WIDTH * 0.9)
	red_half = clampf(red_point_half, BattleMath.POINT_MIN_HALF_WIDTH * 0.5, BattleMath.BEAM_HALF_WIDTH * 0.9)
	white_blast_half = clampf(float(opts.get("white_blast_half", BattleMath.BEAM_HALF_WIDTH)),
		maxf(BattleMath.BLAST_MIN_HALF_WIDTH, white_half + 0.015), BattleMath.BLAST_MAX_HALF_WIDTH)
	red_blast_half = clampf(float(opts.get("red_blast_half", BattleMath.BEAM_HALF_WIDTH)),
		maxf(BattleMath.BLAST_MIN_HALF_WIDTH, red_half + 0.015), BattleMath.BLAST_MAX_HALF_WIDTH)
	white_ptr_px = clampi(int(opts.get("white_ptr_px", BattleMath.DEFAULT_POINTER_PX)),
		BattleMath.MIN_POINTER_PX, BattleMath.MAX_POINTER_PX)
	red_ptr_px = clampi(int(opts.get("red_ptr_px", BattleMath.DEFAULT_POINTER_PX)),
		BattleMath.MIN_POINTER_PX, BattleMath.MAX_POINTER_PX)
	wide_clash_enabled = bool(opts.get("wide_clash", GameSettings.counter_option("counter_wide_clash")))
	slow_mo_enabled = bool(opts.get("slow_mo", GameSettings.counter_option("counter_slow_mo")))
	_recompute_clash_gap()
	ai_press_time = clampf(ai_time, 0.0, red_duration)
	ai_perfect_ok = bool(opts.get("ai_perfect_ok", true))
	ai_mark_time = float(opts.get("ai_mark_time", -1.0))
	_ai_deferred = false
	elapsed = 0.0
	_anim_elapsed = 0.0
	white_stop = -1.0
	red_stop = -1.0
	white_result = BattleMath.RhythmResult.MISS
	red_result = BattleMath.RhythmResult.MISS
	white_perfect = false
	red_perfect = false
	running = true
	show()
	queue_redraw()


func white_moving() -> bool:
	return running and white_stop < 0.0 and elapsed < white_duration


func red_moving() -> bool:
	return running and red_stop < 0.0 and elapsed < red_duration


## Positions as fractions of the rail measured from the left edge.
func white_position() -> float:
	if white_stop >= 0.0: return white_stop
	return clampf(elapsed / white_duration, 0.0, 1.0)


func red_position() -> float:
	if red_stop >= 0.0: return red_stop
	return 1.0 - clampf(elapsed / red_duration, 0.0, 1.0)


func both_moving() -> bool:
	return white_moving() and red_moving()


func in_slow_mo() -> bool:
	return slow_mo_enabled and both_moving() and absf(white_position() - red_position()) <= BattleMath.COUNTER_SLOWMO_RANGE


func is_aligned_now() -> bool:
	return both_moving() and BattleMath.pointers_aligned(white_position(), red_position(), clash_gap)


## The player's Z / Enter / click.
func press_player() -> void:
	if not white_moving(): return
	white_perfect = both_moving() and BattleMath.pointers_aligned(white_position(), red_position(), clash_gap)
	white_stop = white_position()
	white_result = BattleMath.rhythm_zone(white_stop, white_half, white_blast_half, _white_ptr_half())
	if white_perfect:
		# A perfect press interrupts the other side at once: its pointer freezes.
		red_stop = red_position()
	elif red_stop < 0.0 and ai_mark_time >= 0.0:
		ai_press_time = clampf(maxf(ai_mark_time, elapsed), 0.0, red_duration)
		_ai_deferred = false
	_check_done()


func _press_ai() -> void:
	if not red_moving(): return
	red_perfect = both_moving() and BattleMath.pointers_aligned(white_position(), red_position(), clash_gap)
	red_stop = red_position()
	red_result = BattleMath.rhythm_zone(red_stop, red_half, red_blast_half, _red_ptr_half())
	if red_perfect:
		white_stop = white_position()
	_check_done()


func _process(delta: float) -> void:
	if not running: return
	_anim_elapsed += delta
	var eff_delta := delta * (BattleMath.COUNTER_SLOWMO_SCALE if in_slow_mo() else 1.0)
	elapsed += eff_delta
	if red_stop < 0.0 and elapsed >= ai_press_time:
		if not ai_perfect_ok and is_aligned_now():
			# Nao toma a perfeita: espera os ponteiros se separarem e aperta no instante atual.
			_ai_deferred = true
		else:
			# Evaluate the AI press at its own moment, not at the end of a long frame.
			var now := elapsed
			if not _ai_deferred:
				elapsed = minf(now, ai_press_time)
			_press_ai()
			elapsed = now
	if running and white_stop < 0.0 and elapsed >= white_duration:
		white_stop = 1.0
		white_result = BattleMath.RhythmResult.MISS
	if running and red_stop < 0.0 and elapsed >= red_duration:
		red_stop = 0.0
		red_result = BattleMath.RhythmResult.MISS
	_check_done()
	queue_redraw()


func _check_done() -> void:
	if not running or white_stop < 0.0 or red_stop < 0.0: return
	_emit()


## Tests and drivers: resolve the exchange with known results.
func finish(white: int, red: int, perfect_white := false, perfect_red := false) -> void:
	if not running: return
	white_result = white
	red_result = red
	white_perfect = perfect_white
	red_perfect = perfect_red
	white_stop = maxf(0.0, white_stop)
	red_stop = maxf(0.0, red_stop)
	_emit()


func _emit() -> void:
	running = false
	hide()
	finished.emit({"player": white_result, "enemy": red_result,
		"player_perfect": white_perfect, "enemy_perfect": red_perfect})


func _draw() -> void:
	if not running: return
	var chosen_style := visual_style if visual_style != &"" else GameSettings.rhythm_style()
	var w_pos := white_position()
	var r_pos := red_position()
	var red_frozen: Array[Dictionary] = []
	if red_stop >= 0.0:
		red_frozen.append({"pos": red_stop, "result": red_result})
	var white_frozen: Array[Dictionary] = []
	if white_stop >= 0.0:
		white_frozen.append({"pos": white_stop, "result": white_result})
	RhythmVisuals.draw_rail(self, red_rect, {
		"style": chosen_style,
		"mode": "counter_enemy",
		"marks": [0.5],
		"point_half": red_half,
		"blast_half": red_blast_half,
		"ptr_half": _red_ptr_half(),
		"ptr_px": red_ptr_px,
		"progress": r_pos,
		"elapsed": _anim_elapsed,
		"frozen_marks": red_frozen,
		"is_enemy": true,
		"accent_color": RED_POINTER,
		"show_pointer": red_stop < 0.0,
	})
	RhythmVisuals.draw_rail(self, white_rect, {
		"style": chosen_style,
		"mode": "counter_hero",
		"marks": [0.5],
		"point_half": white_half,
		"blast_half": white_blast_half,
		"ptr_half": _white_ptr_half(),
		"ptr_px": white_ptr_px,
		"progress": w_pos,
		"elapsed": _anim_elapsed,
		"frozen_marks": white_frozen,
		"is_enemy": false,
		"accent_color": WHITE_POINTER,
		"show_pointer": white_stop < 0.0,
	})
	RhythmVisuals.draw_counter_bridge(self, red_rect, white_rect, {
		"style": chosen_style,
		"in_slow_mo": in_slow_mo(),
		"aligned": is_aligned_now(),
		"red_pos": r_pos,
		"white_pos": w_pos,
		"elapsed": _anim_elapsed,
	})
