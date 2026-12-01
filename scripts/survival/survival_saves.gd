class_name SurvivalSaves
extends Control
## D-207 (criador 2026-11-30): ao abrir o Survival, CONTINUE / NEW RUN e depois um dos 3 saves, na
## disposição B do protótipo prototypes/survival-saves/survival_saves.html (lista e ficha). NEW RUN
## por cima de um save ocupado pede um segundo Z; o save só muda quando um personagem é confirmado.

const SCENE := "res://scenes/survival/SurvivalSaves.tscn"
const TITLE_SCENE := "res://scenes/title/Title.tscn"
## Save escolhido para a run nova, até a escolha de personagem confirmar.
const PENDING_META := &"exodus_survival_pending_slot"
## {mode, index}: o X da escolha de personagem volta para a lista, no mesmo save.
const RETURN_META := &"exodus_survival_saves_return"

const HEADING := "SURVIVAL"
const MENU: Array[String] = ["CONTINUE", "NEW RUN"]
const HEADING_PX := 32
const HEADING_Y := 70.0
const MENU_WINDOW := Rect2(288, 240, 240, 100)
const LIST := Rect2(60, 150, 200, 136)
const CARD := Rect2(280, 150, 476, 230)
const ROW_PX := 20
const NAME_PX := 24
const SHEET_PX := 20
const WARNING_PX := 18
const WARNING_Y := 430.0
const FADE_TIME := 0.5
const INK := Color("ece9dc")
const DISABLED_INK := Color(0.93, 0.91, 0.86, 0.5)
const WARNING_INK := Color("ff9a92")

var font: FontFile
## "menu" (CONTINUE / NEW RUN) ou "list" (os saves).
var screen := "menu"
## "continue" ou "new" na lista.
var mode := ""
var index := 0
## Save à espera do segundo Z para ser apagado (-1 = nenhum).
var armed := -1
var saves: Array[Dictionary] = []
var age := 0.0
var _born := 0.0
var _leaving := Callable()
var _left_at := 0.0


func _ready() -> void:
	font = load("res://addons/gut/fonts/AnonymousPro-Bold.ttf").duplicate()
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_read()
	index = 0 if any_save() else 1
	if Engine.has_meta(RETURN_META):
		var back_to: Dictionary = Engine.get_meta(RETURN_META)
		Engine.remove_meta(RETURN_META)
		screen = "list"
		mode = String(back_to.mode)
		index = int(back_to.index)
	queue_redraw()


func _read() -> void:
	saves.clear()
	for n in SurvivalState.SLOT_COUNT:
		saves.append(SurvivalState.summary(n + 1))


func any_save() -> bool:
	return saves.any(func(s: Dictionary) -> bool: return not s.is_empty())


func is_enabled(i: int) -> bool:
	if screen == "menu":
		return i != 0 or any_save()
	return mode == "new" or not saves[i].is_empty()


## Há uma troca de tela em andamento (a entrada é ignorada).
func leaving() -> bool:
	return _leaving.is_valid()


func _leave(then: Callable) -> void:
	_leaving = then
	_left_at = age


func _process(delta: float) -> void:
	age += delta
	if leaving() and age - _left_at >= FADE_TIME:
		var then := _leaving
		_leaving = Callable()
		_born = age
		then.call()
	if is_inside_tree():
		queue_redraw()


func row_rect(i: int) -> Rect2:
	var window := MENU_WINDOW if screen == "menu" else LIST
	return Rect2(window.position.x + 12.0, window.position.y + 14.0 + i * 36.0, window.size.x - 24.0, 34.0)


func row_count() -> int:
	return MENU.size() if screen == "menu" else SurvivalState.SLOT_COUNT


func move_cursor(step: int) -> void:
	select(wrapi(index + step, 0, row_count()))


func select(i: int) -> void:
	if leaving() or i == index:
		return
	index = i
	armed = -1
	queue_redraw()


func confirm() -> void:
	if leaving() or not is_enabled(index):
		return
	if screen == "menu":
		_leave(_open_list.bind("continue" if index == 0 else "new"))
	elif mode == "continue":
		_leave(_continue.bind(index + 1))
	elif not saves[index].is_empty() and armed != index:
		armed = index
		queue_redraw()
	else:
		armed = -1
		_leave(_choose_character.bind(index + 1))


func back() -> void:
	if leaving():
		return
	if armed >= 0:
		armed = -1
		queue_redraw()
	elif screen == "list":
		_leave(_open_menu)
	else:
		_leave(func() -> void: get_tree().change_scene_to_file(TITLE_SCENE))


func _open_list(which: String) -> void:
	screen = "list"
	mode = which
	index = 0
	if which == "continue":
		for i in saves.size():
			if not saves[i].is_empty():
				index = i
				break


func _open_menu() -> void:
	screen = "menu"
	index = 0 if mode == "continue" else 1


func _continue(n: int) -> void:
	SurvivalState.set_slot(n)
	if not SurvivalState.load_from_file():
		_read() # o arquivo mudou por fora: a ficha mostra o que há
		return
	SurvivalSelect.grant_unlocks()
	get_tree().change_scene_to_file(SurvivalData.WORLD_SCENE)


func _choose_character(n: int) -> void:
	Engine.set_meta(PENDING_META, n)
	Engine.set_meta(RETURN_META, {"mode": mode, "index": index})
	Engine.set_meta(SurvivalSelect.FROM_META, SCENE)
	get_tree().change_scene_to_file(SurvivalSelect.SCENE)


func heading() -> String:
	if screen == "menu":
		return HEADING
	return MENU[0] if mode == "continue" else MENU[1]


## Linhas da ficha do save: [{text, at, px}].
func sheet_lines(i: int) -> Array[Dictionary]:
	var x := CARD.position.x + 24.0
	var y := CARD.position.y + 48.0
	var save: Dictionary = saves[i]
	if save.is_empty():
		return [{"text": "EMPTY", "at": Vector2(x, y), "px": SHEET_PX}]
	return [
		{"text": String(save.hero), "at": Vector2(x, y), "px": NAME_PX},
		{"text": "STRATUM %d/%d" % [int(save.stratum), SurvivalStrata.COUNT], "at": Vector2(x, y + 34.0), "px": SHEET_PX},
		{"text": "MACCA %dM" % int(save.macca), "at": Vector2(x, y + 62.0), "px": SHEET_PX},
		{"text": "CONTINUES %d/%d" % [int(save.continues), int(save.max_continues)], "at": Vector2(x, y + 90.0), "px": SHEET_PX},
	]


func warning() -> String:
	return "" if armed < 0 else "ERASE SAVE %d? Press Z again. X cancels." % (armed + 1)


func _window(r: Rect2) -> void:
	draw_rect(r, Color("252531f2"))
	draw_rect(r, Color("080b14"), false, 1)
	draw_rect(r.grow(-1), Color("b9b8c5"), false, 1)
	draw_rect(r.grow(-2), Color("515163"), false, 1)


func _write(text: String, at: Vector2, px: int, ink: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _centered(text: String, y: float, px: int, ink: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_write(text, Vector2(roundf((size.x - w) / 2.0), y), px, ink)


func _rows(labels: Array[String]) -> void:
	for i in labels.size():
		var r := row_rect(i)
		if i == index:
			draw_rect(r, Color("5c546d99"))
			draw_rect(r, Color("a7a0b466"), false, 1)
		_write(labels[i], Vector2(r.position.x + 10.0, r.position.y + 23.0), ROW_PX, INK if is_enabled(i) else DISABLED_INK)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	_centered(heading(), HEADING_Y, HEADING_PX, INK)
	if screen == "menu":
		_window(MENU_WINDOW)
		_rows(MENU)
	else:
		_window(LIST)
		var labels: Array[String] = []
		for n in SurvivalState.SLOT_COUNT:
			labels.append("SAVE %d" % (n + 1))
		_rows(labels)
		_window(CARD)
		var ink := INK if is_enabled(index) else DISABLED_INK
		for line: Dictionary in sheet_lines(index):
			_write(String(line.text), line.at, int(line.px), ink)
		if armed >= 0:
			_centered(warning(), WARNING_Y, WARNING_PX, WARNING_INK)
	var fade := clampf(1.0 - (age - _born) / FADE_TIME, 0.0, 1.0)
	if leaving():
		fade = clampf((age - _left_at) / FADE_TIME, 0.0, 1.0)
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
		move_cursor(-1)
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
		move_cursor(1)
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed
			and not event.echo and event.keycode == KEY_Z):
		confirm()
	elif event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed
			and not event.echo and event.keycode == KEY_X):
		back()
	elif event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		for i in row_count():
			if row_rect(i).has_point(event.position):
				select(i)
				if event is InputEventMouseButton:
					confirm()
				break
