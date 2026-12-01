class_name SurvivalSelect
extends Control
## D-205 (criador 2026-11-29): escolha do personagem principal do Survival, na disposição B do
## protótipo prototypes/survival-select/survival_character_select.html (lista e ficha). Abre numa
## run nova, pela tela de saves (D-207) ou pelo NEW RUN do jogo; X volta para onde veio sem mexer
## em save nenhum.

const SCENE := "res://scenes/survival/SurvivalSelect.tscn"
## Engine meta com a cena de onde a escolha foi aberta (para onde o X volta).
const FROM_META := &"exodus_survival_select_from"
const TITLE_SCENE := "res://scenes/title/Title.tscn"
const INTRO_SCENE := "res://scenes/survival/SurvivalIntro.tscn"

const HEADING := "SELECT CHARACTER"
const HEROES := [
	{"id": "fallen", "name": "FALLEN", "picture": SurvivalData.FALLEN_PICTURE, "lines": [
		"ABSORB (2 ACT): mash Z to drain a demon's SP and devour it.",
		"Each demon devoured: pick 1 of 3 stat boosts, sometimes a new skill.",
		"Starts weak (SP 73, no skills) and keeps every gain for the whole run."]},
	{"id": "anpu", "name": "ANPU", "picture": SurvivalAllies.ANUBIS_PICTURE, "lines": [
		"Starts strong: SP 150 and a Magic Shield.",
		"Casts WEAKEN, SEGER, MEKHAT and AK from the start.",
		"DUAT: takes souls, consumes them or raises them to fight."]},
]

const HEADING_PX := 32
const HEADING_Y := 70.0
const LIST := Rect2(60, 150, 200, 100)
## A ficha cresce para caber o texto (a do protótipo tinha 400 de altura).
const CARD := Rect2(280, 150, 476, 430)
const FIGURE_HEIGHT := 176.0
const FIGURE_BOTTOM := 200.0
const NAME_PX := 20
const CARD_NAME_PX := 26
const LINE_PX := 16
const LINE_STEP := 21.0
const BULLET_GAP := 10.0
const FADE_TIME := 0.5
## A figura entra em degraus quando a escolha muda (10 FPS por 0,3 s).
const SWAP_TIME := 0.3
const FPS := 10.0
const INK := Color("ece9dc")

var font: FontFile
var index := 0
var busy := false
## Tempo desde a abertura e desde a última troca.
var age := 0.0
var swapped := 0.0
var _chosen_at := -1.0
var _art: Array[Texture2D] = []


func _ready() -> void:
	font = load("res://addons/gut/fonts/AnonymousPro-Bold.ttf").duplicate()
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Com o filtro padrão a própria tela engoliria o mouse antes do _unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for entry: Dictionary in HEROES:
		var image := SurvivalAllies.cutout_image(String(entry.picture))
		_art.append(ImageTexture.create_from_image(image) if image != null else null)
	queue_redraw()


## Meta-unlocks são relíquias; a run em si continua isolada.
static func grant_unlocks() -> void:
	for id in SurvivalMeta.data().get("unlocked", []):
		SurvivalState.grant_relic(String(id))


## Para onde o X volta; sem origem conhecida, o título.
static func origin() -> String:
	return String(Engine.get_meta(FROM_META, TITLE_SCENE))


func _process(delta: float) -> void:
	age += delta
	queue_redraw()
	if _chosen_at >= 0.0 and age - _chosen_at >= FADE_TIME:
		_chosen_at = -1.0
		_start()


static func row_rect(i: int) -> Rect2:
	return Rect2(LIST.position.x + 12.0, LIST.position.y + 14.0 + i * 36.0, LIST.size.x - 24.0, 34.0)


func move_cursor(step: int) -> void:
	select(wrapi(index + step, 0, HEROES.size()))


func select(i: int) -> void:
	if busy or i == index:
		return
	index = i
	swapped = age
	queue_redraw()


## Escolhe o personagem sob o cursor: a tela escurece e a run começa.
func confirm() -> void:
	if busy:
		return
	busy = true
	_chosen_at = age


func back() -> void:
	if busy:
		return
	busy = true
	var to := origin()
	if Engine.has_meta(FROM_META):
		Engine.remove_meta(FROM_META)
	if Engine.has_meta(SurvivalSaves.PENDING_META):
		Engine.remove_meta(SurvivalSaves.PENDING_META)
	get_tree().change_scene_to_file(to)


func _start() -> void:
	var from_world := origin() == SurvivalData.WORLD_SCENE
	if Engine.has_meta(FROM_META):
		Engine.remove_meta(FROM_META)
	# D-207: vindo da tela de saves, a run nova vai para o save escolhido lá; do mapa, para o atual.
	if Engine.has_meta(SurvivalSaves.PENDING_META):
		SurvivalState.set_slot(int(Engine.get_meta(SurvivalSaves.PENDING_META)))
		Engine.remove_meta(SurvivalSaves.PENDING_META)
	if Engine.has_meta(SurvivalSaves.RETURN_META):
		Engine.remove_meta(SurvivalSaves.RETURN_META)
	SurvivalState.reset(true, String(HEROES[index].id))
	# Como antes: só a run nova aberta pelo título recebe as relíquias do meta na hora.
	if not from_world:
		grant_unlocks()
	# Cutscene de entrada do Kazfiel antes do mapa, igual para os dois.
	get_tree().change_scene_to_file(INTRO_SCENE)


## Quebra o texto nas larguras da ficha.
func wrapped(line: String, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var current := ""
	for word in line.split(" "):
		var next := word if current.is_empty() else current + " " + word
		if not current.is_empty() and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, LINE_PX).x > width:
			out.append(current)
			current = word
		else:
			current = next
	out.append(current)
	return out


## Linhas da ficha com a posição de cada uma: [{text, at, bullet}].
func sheet_lines(i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var x := CARD.position.x + 24.0
	var y := CARD.position.y + 282.0
	var width := CARD.size.x - 44.0 - 18.0
	for line: String in HEROES[i].lines:
		var parts := wrapped(line, width)
		for n in parts.size():
			out.append({"text": parts[n], "at": Vector2(x + 18.0, y + n * LINE_STEP), "bullet": n == 0})
		y += parts.size() * LINE_STEP + BULLET_GAP
	return out


func figure_rect(i: int) -> Rect2:
	var texture := _art[i]
	if texture == null:
		return Rect2()
	var size := texture.get_size() * (FIGURE_HEIGHT / texture.get_height())
	return Rect2(Vector2(roundf(CARD.get_center().x - size.x / 2.0), CARD.position.y + FIGURE_BOTTOM - FIGURE_HEIGHT),
			Vector2(roundf(size.x), FIGURE_HEIGHT))


func _window(r: Rect2) -> void:
	draw_rect(r, Color("252531f2"))
	draw_rect(r, Color("080b14"), false, 1)
	draw_rect(r.grow(-1), Color("b9b8c5"), false, 1)
	draw_rect(r.grow(-2), Color("515163"), false, 1)


func _write(text: String, at: Vector2, px: int) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var w := font.get_string_size(HEADING, HORIZONTAL_ALIGNMENT_LEFT, -1, HEADING_PX).x
	_write(HEADING, Vector2(roundf((size.x - w) / 2.0), HEADING_Y), HEADING_PX)
	_window(LIST)
	for i in HEROES.size():
		var r := row_rect(i)
		if i == index:
			draw_rect(r, Color("5c546d99"))
			draw_rect(r, Color("a7a0b466"), false, 1)
		_write(String(HEROES[i].name), Vector2(r.position.x + 10.0, r.position.y + 23.0), NAME_PX)
	_window(CARD)
	if _art[index] != null:
		var shown := minf(1.0, (age - swapped) / SWAP_TIME) if swapped > 0.0 else 1.0
		draw_texture_rect(_art[index], figure_rect(index), false, Color(1, 1, 1, floorf(shown * FPS) / FPS))
	_write(String(HEROES[index].name), Vector2(CARD.position.x + 24.0, CARD.position.y + 244.0), CARD_NAME_PX)
	for line: Dictionary in sheet_lines(index):
		if bool(line.bullet):
			_write("›", Vector2(line.at.x - 18.0, line.at.y), LINE_PX)
		_write(String(line.text), line.at, LINE_PX)
	var fade := clampf(1.0 - age / FADE_TIME, 0.0, 1.0)
	if _chosen_at >= 0.0:
		fade = clampf((age - _chosen_at) / FADE_TIME, 0.0, 1.0)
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
		for i in HEROES.size():
			if row_rect(i).has_point(event.position):
				select(i)
				if event is InputEventMouseButton:
					confirm()
				break
