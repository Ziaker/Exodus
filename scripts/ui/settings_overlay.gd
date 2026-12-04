class_name SettingsOverlay
extends Control

## Reusable CONFIGURAÇÕES -> Linhas de Ritmo overlay (D-222).
## Shared across Title Screen ("Options"), Survival Pause ("SETTINGS"), and Main Mode Pause ("SETTINGS").
## Lets players switch all 3 rail styles, toggle the 5 counter-attack interruption levers,
## test pointer/BLAST widths interactively at canonical 1.0s cadence, apply, or restore Op. 1 defaults.

signal closed(applied: bool)

const SCREEN := Vector2(816.0, 624.0)
const BG_SCRIM := Color(0.03, 0.025, 0.035, 0.88)
const PANEL_BG := Color("120e14f5")
const CARD_BG := Color("1a151de6")
const GOLD := Color("f5e08e")
const GOLD_DIM := Color("a8894c")
const INK := Color("ece9dc")
const MUTED := Color("9d96a8")
const GREEN := Color("81e6a8")
const RED := Color("ff5c5c")
const CYAN := Color("7fd4ff")

const STYLE_CARDS := [
	{"id": &"scribble", "title": "1 · Tinta & Rabisco", "badge": "PRINCIPAL · 10 FPS", "sub": "Carvão, giz e hachura rabiscada"},
	{"id": &"duat", "title": "2 · Linho & Lâmina", "badge": "DUAT · FLUIDO", "sub": "Fita em entalhe, cartucho e obelisco"},
	{"id": &"topographic", "title": "3 · Perfil & Pinça", "badge": "SMT · RELEVO", "sub": "Degraus de tensão e pinça [ ]"},
]

const COUNTER_TOGGLES := [
	{"key": "counter_wide_clash", "label": "Janela + Largura do Ponteiro"},
	{"key": "counter_slow_mo", "label": "Câmera Lenta 0.55× no Encontro"},
	{"key": "counter_ai_waits", "label": "IA Estratégica no Contra-Ataque"},
	{"key": "counter_sp_tiebreak", "label": "Desempate em POINT por SP/AGI"},
	{"key": "turn_end_cut", "label": "Corte de linhas no fim do turno"},
]

const GameSpeed := preload("res://scripts/core/game_speed.gd")
const SPEED_FOCUS := 8  ## linha de foco da velocidade do jogo (entre as alavancas e os botões do rodapé)
const SP_STYLE_FOCUS := 9  ## linha de foco do estilo da barra de SP (pedido do criador, 2026-12-04)
const ABSORB_STYLE_FOCUS := 10  ## linha de foco do visual da chance de ABSORB (pedido do criador, 2026-12-04)
const FOCUS_ROWS := 14  ## 3 estilos + 5 alavancas + velocidade + barra de SP + ABSORB + 3 botões do rodapé
const SP_STYLE_LABELS := {&"current": "ATUAL", &"a": "A", &"b": "B", &"c": "C"}
const ABSORB_STYLE_LABELS := {&"current": "ATUAL (SEM MARCA)", &"a": "A  NÚMERO", &"b": "B  MEDIDOR", &"c": "C  CARTÃO"}

const TEST_MODES := [
	{"id": "attack", "label": "Ataque"},
	{"id": "lunge", "label": "2× Lunge"},
	{"id": "defense", "label": "Bloqueio"},
	{"id": "counter", "label": "Contra-Atq"},
]

var ui_font: Font
var ui_bold: Font

## Draft settings edited live inside the overlay until Aplicar or Voltar.
var draft: Dictionary = {}
var saved_style: StringName = GameSettings.DEFAULT_RHYTHM_STYLE

## Arena interactive test state (runs at canonical BattleMath.RHYTHM_FIXED_SECONDS = 1.0s).
var test_mode: String = "attack"
var test_ptr_px: int = BattleMath.DEFAULT_POINTER_PX
var test_blast_half: float = BattleMath.BEAM_HALF_WIDTH
var test_point_half: float = BattleMath.POINT_HALF_WIDTH

var _anim_time: float = 0.0
var _pass_elapsed: float = 0.0
var _pass_duration: float = BattleMath.RHYTHM_FIXED_SECONDS
var _frozen_marks: Array[Dictionary] = []
var _test_results: Array[int] = []
var _hold_timer: float = 0.0

## Counter test sub-state
var _c_white_stop: float = -1.0
var _c_red_stop: float = -1.0
var _c_red_dur: float = 1.0
var _c_ai_time: float = 0.78
var _c_white_res: int = BattleMath.RhythmResult.MISS
var _c_red_res: int = BattleMath.RhythmResult.MISS
var _c_white_perf: bool = false
var _c_red_perf: bool = false

var _result_title: String = "Pressione Z, Espaço ou clique na arena"
var _result_sub: String = "Teste o timing real com largura de ponteiro e BLAST"
var _result_color: Color = INK

## Interactive hitboxes rebuilt each draw pass + keyboard focus row.
var _hitboxes: Array[Dictionary] = []
var _focus_index: int = 0
var _arena_box := Rect2(396, 144, 366, 174)


func _ready() -> void:
	name = "SettingsOverlay"
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2.ZERO
	size = SCREEN
	z_index = 200
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui_font = SystemFont.new()
	(ui_font as SystemFont).font_names = PackedStringArray(["Tahoma", "Arial", "sans-serif"])
	ui_bold = SystemFont.new()
	(ui_bold as SystemFont).font_names = PackedStringArray(["Tahoma", "Arial", "sans-serif"])
	(ui_bold as SystemFont).font_weight = 700
	reload_from_settings()


func reload_from_settings() -> void:
	draft = GameSettings.load_settings()
	saved_style = StringName(str(draft.get("rhythm_style", String(GameSettings.DEFAULT_RHYTHM_STYLE))))
	_sync_focus_to_style()
	_reset_arena_cycle()
	queue_redraw()


func _sync_focus_to_style() -> void:
	var cur := selected_style()
	for i in STYLE_CARDS.size():
		if STYLE_CARDS[i].id == cur:
			_focus_index = i
			return


func selected_style() -> StringName:
	return StringName(str(draft.get("rhythm_style", String(GameSettings.DEFAULT_RHYTHM_STYLE))))


func counter_enabled(key: String) -> bool:
	return bool(draft.get(key, true))


func select_style(style: StringName) -> void:
	if not GameSettings.RHYTHM_STYLES.has(style):
		return
	draft["rhythm_style"] = String(style)
	# Escolher o estilo vale na hora: salva sem exigir APLICAR & SALVAR.
	GameSettings.save_settings(draft)
	saved_style = GameSettings.rhythm_style()
	_sync_focus_to_style()
	queue_redraw()


func toggle_counter_option(key: String) -> void:
	if not GameSettings.COUNTER_KEYS.has(key):
		return
	draft[key] = not bool(draft.get(key, true))
	GameSettings.save_settings(draft)
	if test_mode == "counter":
		_reset_arena_cycle()
	queue_redraw()


func game_speed() -> float:
	return GameSettings.nearest_speed(draft.get("game_speed", GameSettings.DEFAULT_GAME_SPEED))


## Passa ao degrau seguinte (+1) ou anterior (-1) e vale na hora (salva e aplica).
func step_game_speed(direction: int) -> void:
	var idx := GameSettings.GAME_SPEEDS.find(game_speed())
	idx = clampi(idx + (1 if direction > 0 else -1), 0, GameSettings.GAME_SPEEDS.size() - 1)
	draft["game_speed"] = GameSettings.GAME_SPEEDS[idx]
	GameSettings.save_settings(draft)
	GameSpeed.apply()
	queue_redraw()


func sp_bar_style() -> StringName:
	var name := StringName(str(draft.get("sp_bar_style", String(GameSettings.DEFAULT_SP_BAR_STYLE))))
	return name if GameSettings.SP_BAR_STYLES.has(name) else GameSettings.DEFAULT_SP_BAR_STYLE


## Passa ao visual seguinte (+1) ou anterior (-1) da barra de SP (circular) e vale na hora (salva).
func step_sp_style(direction: int) -> void:
	var idx := GameSettings.SP_BAR_STYLES.find(sp_bar_style())
	idx = posmod(idx + (1 if direction > 0 else -1), GameSettings.SP_BAR_STYLES.size())
	draft["sp_bar_style"] = String(GameSettings.SP_BAR_STYLES[idx])
	GameSettings.save_settings(draft)
	queue_redraw()


func absorb_style() -> StringName:
	var name := StringName(str(draft.get("absorb_style", String(GameSettings.DEFAULT_ABSORB_STYLE))))
	return name if GameSettings.ABSORB_STYLES.has(name) else GameSettings.DEFAULT_ABSORB_STYLE


## Passa ao visual seguinte (+1) ou anterior (-1) da chance de ABSORB (circular) e vale na hora (salva).
func step_absorb_style(direction: int) -> void:
	var idx := GameSettings.ABSORB_STYLES.find(absorb_style())
	idx = posmod(idx + (1 if direction > 0 else -1), GameSettings.ABSORB_STYLES.size())
	draft["absorb_style"] = String(GameSettings.ABSORB_STYLES[idx])
	GameSettings.save_settings(draft)
	queue_redraw()


func set_test_mode(mode: String) -> void:
	test_mode = mode
	_reset_arena_cycle()
	queue_redraw()


func adjust_ptr_px(delta_px: int) -> void:
	test_ptr_px = clampi(test_ptr_px + delta_px, BattleMath.MIN_POINTER_PX, BattleMath.MAX_POINTER_PX)
	queue_redraw()


func adjust_blast_half(delta_val: float) -> void:
	test_blast_half = clampf(test_blast_half + delta_val, BattleMath.BLAST_MIN_HALF_WIDTH, BattleMath.BLAST_MAX_HALF_WIDTH)
	queue_redraw()


func apply_and_close() -> void:
	GameSettings.save_settings(draft)
	saved_style = GameSettings.rhythm_style()
	_result_title = "Configurações salvas!"
	_result_sub = "Estilo ativo: " + _style_title(saved_style)
	_result_color = GREEN
	closed.emit(true)
	queue_free()


func restore_defaults() -> void:
	draft = GameSettings.defaults()
	GameSettings.reset_defaults()
	GameSpeed.apply()
	saved_style = GameSettings.rhythm_style()
	test_ptr_px = BattleMath.DEFAULT_POINTER_PX
	test_blast_half = BattleMath.BEAM_HALF_WIDTH
	_focus_index = 0
	_reset_arena_cycle()
	_result_title = "Padrão restaurado (Opção 1 · Tinta & Rabisco)"
	_result_sub = "Todas as 5 alavancas de contra-ataque ligadas"
	_result_color = GOLD
	queue_redraw()


func cancel_and_close() -> void:
	closed.emit(false)
	queue_free()


func _style_title(style: StringName) -> String:
	for c in STYLE_CARDS:
		if c.id == style:
			return String(c.title)
	return String(style)


func _current_marks() -> Array[float]:
	if test_mode == "lunge":
		return [0.35, 0.65]
	return [0.5]


func _arena_rail_rects() -> Dictionary:
	var box := _arena_box
	var single := Rect2(box.position.x + 18.0, box.position.y + 84.0, box.size.x - 36.0, 26.0)
	if test_mode == "defense":
		single = Rect2(box.position.x + 22.0, box.position.y + 88.0, box.size.x - 44.0, 22.0)
	var top := Rect2(box.position.x + 18.0, box.position.y + 62.0, box.size.x - 36.0, 24.0)
	var bottom := Rect2(box.position.x + 18.0, box.position.y + 106.0, box.size.x - 36.0, 24.0)
	return {"single": single, "top": top, "bottom": bottom}


func _arena_ptr_half(rail_w: float) -> float:
	return BattleMath.pointer_half_width(float(test_ptr_px), maxf(1.0, rail_w))


func _reset_arena_cycle() -> void:
	_pass_elapsed = 0.0
	_pass_duration = BattleMath.RHYTHM_FIXED_SECONDS
	_frozen_marks.clear()
	_test_results.clear()
	_hold_timer = 0.0
	_c_white_stop = -1.0
	_c_red_stop = -1.0
	_c_red_dur = BattleMath.RHYTHM_FIXED_SECONDS
	if counter_enabled("counter_ai_waits"):
		# IA estratégica: espera o ponteiro vermelho chegar à marca (centro); se o encontro cai na mesma zona, aperta nele.
		var t_cross := BattleMath.counter_crossing_time(_pass_duration, _c_red_dur)
		var t_mark := 0.5 * _c_red_dur
		_c_ai_time = t_cross if absf(t_cross - t_mark) <= BattleMath.POINT_HALF_WIDTH * _c_red_dur * 0.9 else t_mark
	else:
		_c_ai_time = 0.32
	_c_white_res = BattleMath.RhythmResult.MISS
	_c_red_res = BattleMath.RhythmResult.MISS
	_c_white_perf = false
	_c_red_perf = false


func _counter_white_pos() -> float:
	return _c_white_stop if _c_white_stop >= 0.0 else clampf(_pass_elapsed / _pass_duration, 0.0, 1.0)


func _counter_red_pos() -> float:
	return _c_red_stop if _c_red_stop >= 0.0 else (1.0 - clampf(_pass_elapsed / _c_red_dur, 0.0, 1.0))


func _counter_in_slow_mo() -> bool:
	if test_mode != "counter" or not counter_enabled("counter_slow_mo"):
		return false
	if _c_white_stop >= 0.0 or _c_red_stop >= 0.0 or _hold_timer > 0.0:
		return false
	return absf(_counter_white_pos() - _counter_red_pos()) <= BattleMath.COUNTER_SLOWMO_RANGE


func _counter_gap() -> float:
	var w_rect: Rect2 = _arena_rail_rects().bottom
	var ph := _arena_ptr_half(w_rect.size.x)
	return BattleMath.counter_clash_gap(ph, ph, counter_enabled("counter_wide_clash"))


func _counter_aligned_now() -> bool:
	if test_mode != "counter" or _c_white_stop >= 0.0 or _c_red_stop >= 0.0 or _hold_timer > 0.0:
		return false
	return BattleMath.pointers_aligned(_counter_white_pos(), _counter_red_pos(), _counter_gap())


func _result_label(res: int) -> String:
	match res:
		BattleMath.RhythmResult.POINT: return "POINT (100%)"
		BattleMath.RhythmResult.BEAM: return "BLAST (80%)"
	return "TRILHA (50%)"


func press_test_hit() -> void:
	if _hold_timer > 0.0:
		_reset_arena_cycle()
		queue_redraw()
		return
	var rects := _arena_rail_rects()
	var marks := _current_marks()
	var eff_blast := BattleMath.clamp_blast_for_marks(test_blast_half, marks, test_point_half)

	if test_mode == "counter":
		if _c_white_stop >= 0.0:
			return
		var wp := _counter_white_pos()
		var rp := _counter_red_pos()
		var ph := _arena_ptr_half(rects.bottom.size.x)
		_c_white_perf = (_c_red_stop < 0.0) and BattleMath.pointers_aligned(wp, rp, _counter_gap())
		_c_white_stop = wp
		_c_white_res = BattleMath.rhythm_zone(wp, test_point_half, eff_blast, ph)
		if _c_white_perf:
			_c_red_stop = rp
			_finalize_counter_test()
		elif _c_red_stop >= 0.0:
			_finalize_counter_test()
		queue_redraw()
		return

	var single_rect: Rect2 = rects.single
	var ph := _arena_ptr_half(single_rect.size.x)
	var prog := clampf(_pass_elapsed / _pass_duration, 0.0, 1.0)
	while _test_results.size() < marks.size() - 1:
		var i := _test_results.size()
		if prog <= (marks[i] + marks[i + 1]) * 0.5:
			break
		_test_results.append(BattleMath.RhythmResult.MISS)
	if _test_results.size() < marks.size():
		var res := BattleMath.rhythm_zone_at(prog, marks[_test_results.size()], test_point_half, eff_blast, ph)
		_test_results.append(res)
		_frozen_marks.append({"pos": prog, "result": res})
	if _test_results.size() >= marks.size():
		_hold_timer = 0.75
		if marks.size() == 2:
			_result_title = "2× Lunge: %s | %s" % [_result_label(_test_results[0]), _result_label(_test_results[1])]
		elif test_mode == "defense":
			var d_res := _test_results[0]
			_result_title = "Bloqueio: DESVIO (0 dano)" if d_res == BattleMath.RhythmResult.POINT else ("Bloqueio: BLOQUEADO (50%)" if d_res == BattleMath.RhythmResult.BEAM else "Bloqueio: FALHOU")
		else:
			_result_title = "Ataque: " + _result_label(_test_results[0])
		var best := BattleMath.RhythmResult.POINT if _test_results.has(BattleMath.RhythmResult.POINT) else (BattleMath.RhythmResult.BEAM if _test_results.has(BattleMath.RhythmResult.BEAM) else BattleMath.RhythmResult.MISS)
		_result_color = GREEN if best == BattleMath.RhythmResult.POINT else (GOLD if best == BattleMath.RhythmResult.BEAM else RED)
		_result_sub = "PTR=%dpx | BLAST=±%d%% | Ciclo 1.00s" % [test_ptr_px, int(round(eff_blast * 100.0))]
	queue_redraw()


func _finalize_counter_test() -> void:
	_hold_timer = 0.90
	var tie_w := BattleMath.CounterWinner.PLAYER if counter_enabled("counter_sp_tiebreak") else BattleMath.CounterWinner.TIE
	var out := BattleMath.resolve_counter(_c_white_res, _c_red_res, _c_white_perf, _c_red_perf, tie_w)
	if bool(out.perfect) and int(out.winner) == BattleMath.CounterWinner.PLAYER:
		_result_title = "INTERRUPÇÃO PERFEITA! (+16 SP)"
		_result_color = GREEN
	elif int(out.winner) == BattleMath.CounterWinner.PLAYER:
		_result_title = "DESEMPATE SP/AGI — VENCE! (+4 SP)" if bool(out.get("tiebreak", false)) else "INTERRUPÇÃO NORMAL (+4 SP)"
		_result_color = CYAN
	elif int(out.winner) == BattleMath.CounterWinner.ENEMY:
		_result_title = "Inimigo venceu o contra-ataque"
		_result_color = RED
	else:
		_result_title = "EMPATE DE CONTRA-ATAQUE"
		_result_color = GOLD
	_result_sub = "Você: %s | Inimigo: %s" % [_result_label(_c_white_res), _result_label(_c_red_res)]


func _process(delta: float) -> void:
	_anim_time += delta
	if _hold_timer > 0.0:
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			_reset_arena_cycle()
		queue_redraw()
		return

	if test_mode == "counter":
		var eff_delta := delta * (BattleMath.COUNTER_SLOWMO_SCALE if _counter_in_slow_mo() else 1.0)
		_pass_elapsed += eff_delta
		if _c_red_stop < 0.0 and _pass_elapsed >= _c_ai_time:
			var r_rect: Rect2 = _arena_rail_rects().top
			var rp := 1.0 - clampf(_c_ai_time / _c_red_dur, 0.0, 1.0)
			var wp := clampf(_c_ai_time / _pass_duration, 0.0, 1.0)
			_c_red_perf = (_c_white_stop < 0.0) and BattleMath.pointers_aligned(wp, rp, _counter_gap())
			_c_red_stop = rp
			_c_red_res = BattleMath.rhythm_zone(rp, test_point_half, test_blast_half, _arena_ptr_half(r_rect.size.x))
			if _c_red_perf:
				_c_white_stop = wp
				_finalize_counter_test()
		if _c_white_stop < 0.0 and _pass_elapsed >= _pass_duration:
			_c_white_stop = 1.0
			_c_white_res = BattleMath.RhythmResult.MISS
		if _c_red_stop < 0.0 and _pass_elapsed >= _c_red_dur:
			_c_red_stop = 0.0
			_c_red_res = BattleMath.RhythmResult.MISS
		if _c_white_stop >= 0.0 and _c_red_stop >= 0.0 and _hold_timer <= 0.0:
			_finalize_counter_test()
	else:
		_pass_elapsed += delta
		if _pass_elapsed >= _pass_duration:
			var marks := _current_marks()
			if not _test_results.is_empty():
				while _test_results.size() < marks.size():
					_test_results.append(BattleMath.RhythmResult.MISS)
				_hold_timer = 0.55
				_result_title = "Tempo esgotado na trilha"
				_result_color = MUTED
			else:
				_pass_elapsed = fmod(_pass_elapsed, _pass_duration)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = (event as InputEventMouseButton).position
		for hb in _hitboxes:
			if (hb.rect as Rect2).has_point(pos):
				_activate_action(String(hb.action), hb.get("arg"))
				get_viewport().set_input_as_handled()
				return
		if _arena_box.has_point(pos):
			press_test_hit()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		var pos: Vector2 = (event as InputEventMouseMotion).position
		for i in _hitboxes.size():
			if (_hitboxes[i].rect as Rect2).has_point(pos):
				_focus_index = i
				queue_redraw()
				return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).keycode
	match k:
		KEY_ESCAPE, KEY_X:
			cancel_and_close()
			get_viewport().set_input_as_handled()
		KEY_UP:
			_focus_index = posmod(_focus_index - 1, FOCUS_ROWS)
			if _focus_index < 3:
				select_style(STYLE_CARDS[_focus_index].id)
			queue_redraw()
			get_viewport().set_input_as_handled()
		KEY_DOWN:
			_focus_index = posmod(_focus_index + 1, FOCUS_ROWS)
			if _focus_index < 3:
				select_style(STYLE_CARDS[_focus_index].id)
			queue_redraw()
			get_viewport().set_input_as_handled()
		KEY_TAB:
			_focus_index = posmod(_focus_index + 1, FOCUS_ROWS)
			queue_redraw()
			get_viewport().set_input_as_handled()
		KEY_LEFT:
			if _focus_index == SPEED_FOCUS:
				step_game_speed(-1)
			elif _focus_index == SP_STYLE_FOCUS:
				step_sp_style(-1)
			elif _focus_index == ABSORB_STYLE_FOCUS:
				step_absorb_style(-1)
			elif _focus_index < 3:
				adjust_ptr_px(-2)
			else:
				var idx := TEST_MODES.find_custom(func(m: Dictionary) -> bool: return m.id == test_mode)
				set_test_mode(TEST_MODES[posmod(idx - 1, TEST_MODES.size())].id)
			get_viewport().set_input_as_handled()
		KEY_RIGHT:
			if _focus_index == SPEED_FOCUS:
				step_game_speed(1)
			elif _focus_index == SP_STYLE_FOCUS:
				step_sp_style(1)
			elif _focus_index == ABSORB_STYLE_FOCUS:
				step_absorb_style(1)
			elif _focus_index < 3:
				adjust_ptr_px(2)
			else:
				var idx := TEST_MODES.find_custom(func(m: Dictionary) -> bool: return m.id == test_mode)
				set_test_mode(TEST_MODES[posmod(idx + 1, TEST_MODES.size())].id)
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			press_test_hit()
			get_viewport().set_input_as_handled()
		KEY_Z, KEY_ENTER, KEY_KP_ENTER:
			if _focus_index >= 3 and _focus_index < SPEED_FOCUS:
				toggle_counter_option(COUNTER_TOGGLES[_focus_index - 3].key)
			elif _focus_index == SPEED_FOCUS:
				step_game_speed(1)  # Z/Enter avança um degrau (←/→ ajustam nos dois sentidos)
			elif _focus_index == SP_STYLE_FOCUS:
				step_sp_style(1)
			elif _focus_index == ABSORB_STYLE_FOCUS:
				step_absorb_style(1)
			elif _focus_index == 11:
				apply_and_close()
			elif _focus_index == 12:
				restore_defaults()
			elif _focus_index == 13:
				cancel_and_close()
			else:
				press_test_hit()
			get_viewport().set_input_as_handled()
		KEY_1:
			select_style(&"scribble")
			get_viewport().set_input_as_handled()
		KEY_2:
			select_style(&"duat")
			get_viewport().set_input_as_handled()
		KEY_3:
			select_style(&"topographic")
			get_viewport().set_input_as_handled()


func _activate_action(action: String, arg: Variant) -> void:
	match action:
		"style":
			select_style(StringName(str(arg)))
		"counter":
			toggle_counter_option(String(arg))
		"speed_delta":
			step_game_speed(int(arg))
		"sp_style_delta":
			step_sp_style(int(arg))
		"absorb_style_delta":
			step_absorb_style(int(arg))
		"mode":
			set_test_mode(String(arg))
		"ptr_delta":
			adjust_ptr_px(int(arg))
		"blast_delta":
			adjust_blast_half(float(arg))
		"hit":
			press_test_hit()
		"reset_arena":
			_reset_arena_cycle()
		"apply":
			apply_and_close()
		"restore":
			restore_defaults()
		"cancel":
			cancel_and_close()


func _str(font: Font, text: String, x: float, baseline: float, px: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var dx := x
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			dx -= tw * 0.5
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			dx -= tw
	draw_string(font, Vector2(dx, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	_hitboxes.clear()
	draw_rect(Rect2(Vector2.ZERO, SCREEN), BG_SCRIM)
	var win := Rect2(24, 18, 768, 588)
	draw_rect(win, PANEL_BG)
	draw_rect(win, GOLD_DIM, false, 1.5)
	draw_rect(win.grow(-3), Color(1, 1, 1, 0.16), false, 1.0)

	# Header
	_str(ui_bold, "CONFIGURAÇÕES — LINHAS DE RITMO", 40, 44, 16, GOLD)
	_str(ui_font, "1/2/3: Estilo  |  Espaço/Z: Bater  |  Esc: Voltar", 776, 44, 10, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(40, 56), Vector2(776, 56), Color(GOLD_DIM, 0.55), 1.0)

	# Left column: 3 Visual Styles + 5 Counter-Attack Levers
	_str(ui_bold, "ESTILO VISUAL (PADRÃO PRINCIPAL: OPÇÃO 1)", 40, 82, 11, GOLD)
	var cur_style := selected_style()
	var mini_p := clampf(fmod(_anim_time, 1.0), 0.0, 1.0)
	for i in STYLE_CARDS.size():
		var c: Dictionary = STYLE_CARDS[i]
		var r := Rect2(40, 92 + i * 70, 326, 62)
		var is_sel: bool = (StringName(c.id) == cur_style)
		var is_foc := (_focus_index == i)
		draw_rect(r, Color("251d29e8") if is_sel else CARD_BG)
		draw_rect(r, GOLD if is_sel else (Color(INK, 0.45) if is_foc else Color(1, 1, 1, 0.18)), false, 1.8 if is_sel else 1.0)
		_str(ui_bold, String(c.title), r.position.x + 10, r.position.y + 18, 12, GOLD if is_sel else INK)
		var tag := String(c.badge) + (" · ATIVO" if c.id == saved_style else "")
		_str(ui_bold, tag, r.end.x - 10, r.position.y + 18, 9, GREEN if is_sel else MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_str(ui_font, String(c.sub), r.position.x + 10, r.position.y + 32, 10, MUTED)
		# Animated mini-bar drawn with real RhythmVisuals
		var mini_r := Rect2(r.position.x + 10, r.position.y + 39, r.size.x - 20, 17)
		RhythmVisuals.draw_rail(self, mini_r, {
			"style": c.id,
			"mode": "attack",
			"marks": [0.5],
			"point_half": test_point_half,
			"blast_half": test_blast_half,
			"ptr_px": test_ptr_px,
			"progress": mini_p,
			"elapsed": _anim_time,
		})
		_hitboxes.append({"rect": r, "action": "style", "arg": String(c.id)})

	_str(ui_bold, "COMBATE — ALAVANCAS E EFEITOS", 40, 322, 11, GOLD)
	for i in COUNTER_TOGGLES.size():
		var t: Dictionary = COUNTER_TOGGLES[i]
		var r := Rect2(40, 332 + i * 28, 326, 25)
		var on := counter_enabled(String(t.key))
		var foc := (_focus_index == 3 + i)
		draw_rect(r, Color("1d1922e8") if on else Color("141016d0"))
		draw_rect(r, GOLD if foc else (Color(GREEN, 0.55) if on else Color(1, 1, 1, 0.16)), false, 1.4 if foc else 1.0)
		_str(ui_font, String(t.label), r.position.x + 10, r.position.y + 17, 11, INK if on else MUTED)
		var pill := Rect2(r.end.x - 76, r.position.y + 3, 66, 19)
		draw_rect(pill, Color(GREEN, 0.20) if on else Color(RED, 0.15))
		draw_rect(pill, GREEN if on else RED, false, 1.0)
		_str(ui_bold, "LIGADO" if on else "DESLIG.", pill.get_center().x, pill.position.y + 13, 10, GREEN if on else RED, HORIZONTAL_ALIGNMENT_CENTER)
		_hitboxes.append({"rect": r, "action": "counter", "arg": String(t.key)})

	# Velocidade do jogo (vale na hora): linha abaixo das alavancas
	var speed_row := Rect2(40, 472, 326, 30)
	_draw_stepper_row(speed_row, "Velocidade do jogo", "%s×" % String.num(game_speed(), 2), "speed_delta", -1, 1)
	if _focus_index == SPEED_FOCUS:
		draw_rect(speed_row, GOLD, false, 1.6)
	# Visual da barra de SP do combate (vale na hora): Atual / A / B / C
	var sp_row := Rect2(40, 505, 326, 30)
	_draw_stepper_row(sp_row, "Visual da barra de SP", String(SP_STYLE_LABELS.get(sp_bar_style(), "ATUAL")), "sp_style_delta", -1, 1)
	if _focus_index == SP_STYLE_FOCUS:
		draw_rect(sp_row, GOLD, false, 1.6)
	# Visual da chance de ABSORB (sobre os inimigos e no aperto): Atual / A / B / C
	var ab_row := Rect2(40, 538, 326, 30)
	_draw_stepper_row(ab_row, "Visual do ABSORB", String(ABSORB_STYLE_LABELS.get(absorb_style(), "A  NÚMERO")), "absorb_style_delta", -1, 1)
	if _focus_index == ABSORB_STYLE_FOCUS:
		draw_rect(ab_row, GOLD, false, 1.6)

	# Right column: Interactive Test Arena
	var arena := Rect2(382, 72, 394, 462)
	draw_rect(arena, Color("0d0a10eb"))
	draw_rect(arena, Color(GOLD_DIM, 0.5), false, 1.2)
	_str(ui_bold, "ARENA INTERATIVA (1.00s CANÔNICO)", 396, 92, 12, GOLD)
	_str(ui_font, _style_title(cur_style), 762, 92, 10, CYAN, HORIZONTAL_ALIGNMENT_RIGHT)

	for i in TEST_MODES.size():
		var m: Dictionary = TEST_MODES[i]
		var mb := Rect2(396 + i * 93, 104, 87, 26)
		var m_sel: bool = (String(m.id) == test_mode)
		draw_rect(mb, Color(GOLD, 0.22) if m_sel else CARD_BG)
		draw_rect(mb, GOLD if m_sel else Color(1, 1, 1, 0.20), false, 1.3 if m_sel else 1.0)
		_str(ui_bold, String(m.label), mb.get_center().x, mb.position.y + 17, 10, GOLD if m_sel else INK, HORIZONTAL_ALIGNMENT_CENTER)
		_hitboxes.append({"rect": mb, "action": "mode", "arg": String(m.id)})

	_draw_arena_canvas(cur_style)

	# Result readout box
	var res_box := Rect2(396, 326, 366, 46)
	draw_rect(res_box, Color("16111ae0"))
	draw_rect(res_box, Color(_result_color, 0.5), false, 1.0)
	_str(ui_bold, _result_title, res_box.get_center().x, res_box.position.y + 19, 12, _result_color, HORIZONTAL_ALIGNMENT_CENTER)
	_str(ui_font, _result_sub, res_box.get_center().x, res_box.position.y + 36, 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER)

	# Size sliders (PTR width & BLAST width)
	_draw_stepper_row(Rect2(396, 384, 366, 36), "Largura do Ponteiro (PTR)", "%d px" % test_ptr_px, "ptr_delta", -2, 2)
	var eff_blast := BattleMath.clamp_blast_for_marks(test_blast_half, _current_marks(), test_point_half)
	_draw_stepper_row(Rect2(396, 428, 366, 36), "Largura BLAST (BEAM)", "±%d%%" % int(round(eff_blast * 100.0)), "blast_delta", -0.02, 0.02)

	# Arena test action buttons
	var hit_btn := Rect2(396, 478, 224, 38)
	draw_rect(hit_btn, Color(GREEN, 0.20))
	draw_rect(hit_btn, GREEN, false, 1.4)
	_str(ui_bold, "BATER / TESTAR (Z / ESPAÇO)", hit_btn.get_center().x, hit_btn.position.y + 24, 11, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
	_hitboxes.append({"rect": hit_btn, "action": "hit", "arg": null})

	var rst_btn := Rect2(630, 478, 132, 38)
	draw_rect(rst_btn, CARD_BG)
	draw_rect(rst_btn, Color(1, 1, 1, 0.25), false, 1.0)
	_str(ui_bold, "Reiniciar Ciclo", rst_btn.get_center().x, rst_btn.position.y + 24, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_hitboxes.append({"rect": rst_btn, "action": "reset_arena", "arg": null})

	# Footer action bar
	_draw_footer_btn(Rect2(40, 578, 226, 38), "APLICAR & SALVAR", GREEN, "apply", _focus_index == 11)
	_draw_footer_btn(Rect2(282, 578, 252, 38), "RESTAURAR PADRÃO (OP. 1)", GOLD, "restore", _focus_index == 12)
	_draw_footer_btn(Rect2(550, 578, 226, 38), "VOLTAR (ESC / X)", INK, "cancel", _focus_index == 13)


func _draw_arena_canvas(cur_style: StringName) -> void:
	var box := _arena_box
	draw_rect(box, Color("09070cf5"))
	draw_rect(box, Color(1, 1, 1, 0.22), false, 1.0)
	var rects := _arena_rail_rects()
	var marks := _current_marks()
	var eff_blast := BattleMath.clamp_blast_for_marks(test_blast_half, marks, test_point_half)

	if test_mode == "defense":
		# Simulated Battle Log panel around the defense rail (D-058)
		var log_sim := Rect2(box.position.x + 12, box.position.y + 44, box.size.x - 24, 92)
		draw_rect(log_sim, Color(10 / 255.0, 4 / 255.0, 7 / 255.0, 0.90))
		draw_rect(log_sim, Color(1, 1, 1, 0.45), false, 1.0)
		_str(ui_font, "BATTLE LOG — DEFESA DO HERÓI (D-058)", log_sim.position.x + 10, log_sim.position.y + 18, 10, MUTED)
		var def_r: Rect2 = rects.single
		RhythmVisuals.draw_rail(self, def_r, {
			"style": cur_style,
			"mode": "defense",
			"marks": marks,
			"point_half": test_point_half,
			"blast_half": eff_blast,
			"ptr_half": _arena_ptr_half(def_r.size.x),
			"ptr_px": test_ptr_px,
			"progress": clampf(_pass_elapsed / _pass_duration, 0.0, 1.0),
			"elapsed": _anim_time,
			"frozen_marks": _frozen_marks,
		})
	elif test_mode == "counter":
		var top_r: Rect2 = rects.top
		var bot_r: Rect2 = rects.bottom
		var tag := "CÂMERA LENTA 0.55× ATIVA" if _counter_in_slow_mo() else ("IA ESTRATÉGICA: ON" if counter_enabled("counter_ai_waits") else "IA ALEATÓRIA (LEGADO)")
		_str(ui_bold, tag, box.get_center().x, box.position.y + 24, 10, CYAN if _counter_in_slow_mo() else MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		var red_f: Array[Dictionary] = []
		if _c_red_stop >= 0.0:
			red_f.append({"pos": _c_red_stop, "result": _c_red_res})
		var white_f: Array[Dictionary] = []
		if _c_white_stop >= 0.0:
			white_f.append({"pos": _c_white_stop, "result": _c_white_res})
		RhythmVisuals.draw_rail(self, top_r, {
			"style": cur_style,
			"mode": "counter_enemy",
			"marks": [0.5],
			"point_half": test_point_half,
			"blast_half": eff_blast,
			"ptr_half": _arena_ptr_half(top_r.size.x),
			"ptr_px": test_ptr_px,
			"progress": _counter_red_pos(),
			"elapsed": _anim_time,
			"frozen_marks": red_f,
			"is_enemy": true,
			"accent_color": RED,
			"show_pointer": _c_red_stop < 0.0,
		})
		RhythmVisuals.draw_rail(self, bot_r, {
			"style": cur_style,
			"mode": "counter_hero",
			"marks": [0.5],
			"point_half": test_point_half,
			"blast_half": eff_blast,
			"ptr_half": _arena_ptr_half(bot_r.size.x),
			"ptr_px": test_ptr_px,
			"progress": _counter_white_pos(),
			"elapsed": _anim_time,
			"frozen_marks": white_f,
			"is_enemy": false,
			"accent_color": Color("fffaf0"),
			"show_pointer": _c_white_stop < 0.0,
		})
		RhythmVisuals.draw_counter_bridge(self, top_r, bot_r, {
			"style": cur_style,
			"in_slow_mo": _counter_in_slow_mo(),
			"aligned": _counter_aligned_now(),
			"red_pos": _counter_red_pos(),
			"white_pos": _counter_white_pos(),
			"elapsed": _anim_time,
		})
		_str(ui_font, "Topo: Inimigo (vermelho ←)   |   Base: Herói (branco →)", box.get_center().x, box.end.y - 16, 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_str(ui_bold, "GOLPE DUPLO (2× LUNGE — sem sobrepor BLAST)" if test_mode == "lunge" else "ATAQUE DIRETO SOBRE O INIMIGO",
			box.get_center().x, box.position.y + 28, 10, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		var atk_r: Rect2 = rects.single
		RhythmVisuals.draw_rail(self, atk_r, {
			"style": cur_style,
			"mode": "attack",
			"marks": marks,
			"point_half": test_point_half,
			"blast_half": eff_blast,
			"ptr_half": _arena_ptr_half(atk_r.size.x),
			"ptr_px": test_ptr_px,
			"progress": clampf(_pass_elapsed / _pass_duration, 0.0, 1.0),
			"elapsed": _anim_time,
			"frozen_marks": _frozen_marks,
		})
		_str(ui_font, "Verde: POINT 100%  |  Dourado: BLAST 80%  |  Trilha: 50%", box.get_center().x, box.end.y - 18, 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_stepper_row(r: Rect2, label: String, val_text: String, action: String, dec: Variant, inc: Variant) -> void:
	draw_rect(r, CARD_BG)
	draw_rect(r, Color(1, 1, 1, 0.14), false, 1.0)
	var bh := r.size.y - 10.0  # botoes +/-: 26 px nas linhas de 36, 20 px nas de 30
	var base_y := roundf(r.size.y * 0.61)
	_str(ui_font, label, r.position.x + 10, r.position.y + base_y, 11, INK)
	var minus_r := Rect2(r.end.x - 122, r.position.y + 5, 28, bh)
	var plus_r := Rect2(r.end.x - 34, r.position.y + 5, 28, bh)
	for pair in [[minus_r, "-", dec], [plus_r, "+", inc]]:
		var br: Rect2 = pair[0]
		draw_rect(br, Color("251e2a"))
		draw_rect(br, Color(GOLD, 0.6), false, 1.0)
		_str(ui_bold, String(pair[1]), br.get_center().x, br.position.y + bh * 0.5 + 5.0, 13, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_hitboxes.append({"rect": br, "action": action, "arg": pair[2]})
	_str(ui_bold, val_text, r.end.x - 64, r.position.y + base_y, 11, CYAN, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_footer_btn(r: Rect2, label: String, col: Color, action: String, focused: bool = false) -> void:
	draw_rect(r, Color(col, 0.28 if focused else 0.16))
	draw_rect(r, GOLD if focused else Color(col, 0.78), false, 2.0 if focused else 1.3)
	_str(ui_bold, label, r.get_center().x, r.position.y + 24, 11, col, HORIZONTAL_ALIGNMENT_CENTER)
	_hitboxes.append({"rect": r, "action": action, "arg": null})
