extends SceneTree
## Grava VÍDEO da aba FUNDO PSICODÉLICO das configurações, usando eventos de mouse/teclado reais (D-241).
## Uso: Godot --path . --resolution 816x624 --fixed-fps 30 --write-movie <arquivo.avi> --script res://tools/record_settings_fx.gd
## Saves isolados: apontar APPDATA para captures/ antes de rodar.

const OVERLAY := preload("res://scripts/ui/settings_overlay.gd")
var _ov: Control


func _initialize() -> void:
	call_deferred("_run")


func _click(p: Vector2) -> void:
	_move(p)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		root.push_input(e)
	await create_timer(0.1).timeout


func _move(p: Vector2, held: bool = false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	if held:
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(m)


func _drag(a: Vector2, b: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = a
	e.global_position = a
	root.push_input(e)
	for i in 16:
		await create_timer(0.04).timeout
		_move(a.lerp(b, (i + 1) / 16.0), true)
	e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = b
	e.global_position = b
	root.push_input(e)
	await create_timer(0.3).timeout


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e)
	await create_timer(0.15).timeout


func _run() -> void:
	GameSettings.reset_defaults()
	_ov = OVERLAY.new()
	root.add_child(_ov)
	await create_timer(1.2).timeout
	await _click(Vector2(420, 39))          # aba FUNDO PSICODÉLICO
	await create_timer(1.0).timeout
	for i in range(1, 10):                  # cada opção, clicando no cartão
		await _click(Vector2(200, 68 + i * 49 + 22))
		await create_timer(1.6).timeout
	await _click(Vector2(671, 368))         # referência: Santuário
	await create_timer(1.6).timeout
	await _click(Vector2(200, 68 + 4 * 49 + 22))   # D
	await create_timer(1.2).timeout
	await _drag(Vector2(560, 411), Vector2(745, 411))   # intensidade para o máximo
	await create_timer(1.0).timeout
	await _drag(Vector2(745, 411), Vector2(420, 411))   # intensidade quase zero
	await create_timer(0.8).timeout
	await _drag(Vector2(420, 411), Vector2(560, 411))
	await _drag(Vector2(560, 451), Vector2(745, 451))   # velocidade máxima
	await create_timer(1.2).timeout
	await _drag(Vector2(745, 451), Vector2(410, 451))   # velocidade mínima
	await create_timer(1.2).timeout
	await _drag(Vector2(410, 451), Vector2(560, 451))
	await _click(Vector2(200, 68 + 5 * 49 + 22))   # E (ciclo de paleta) para ver a cor
	await _drag(Vector2(560, 491), Vector2(745, 491))   # cor máxima
	await create_timer(1.2).timeout
	await _drag(Vector2(745, 491), Vector2(410, 491))   # cor zero
	await create_timer(1.2).timeout
	await _click(Vector2(580, 527))         # DESLIGAR
	await create_timer(1.4).timeout
	await _key(KEY_Q)                       # volta à aba 1
	await create_timer(1.0).timeout
	await _key(KEY_E)
	await create_timer(0.8).timeout
	print("SETTINGS ", GameSettings.stage_fx())
	quit(0)
