extends CanvasLayer
## Card preto com "SKIP" branco no topo direito, acima de tudo, durante as cutscenes do início
## do Survival (criador 2026-11-29). Clicar pula.

signal pressed

const SCREEN_WIDTH := 816.0
const CARD := Vector2(84, 32)
const MARGIN := 10.0

var button: Button


func _init() -> void:
	layer = 128
	button = Button.new()
	button.text = "SKIP"
	button.position = Vector2(SCREEN_WIDTH - CARD.x - MARGIN, MARGIN)
	button.size = CARD
	# Sem foco: Z, Enter e espaço continuam valendo para a cutscene.
	button.focus_mode = Control.FOCUS_NONE
	var card := StyleBoxFlat.new()
	card.bg_color = Color.BLACK
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, card)
	for ink in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(ink, Color.WHITE)
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(func() -> void: pressed.emit())
	add_child(button)
