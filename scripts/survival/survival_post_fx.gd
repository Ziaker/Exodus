class_name SurvivalPostFx
extends Node3D

## PROTÓTIPO (D-194, criador 2026-12-02: "deve haver uma animação em 3D com um efeito em 3D", "dentro da tumba,
## gerar no modelo"): o efeito é gerado NO MODELO do túmulo. A própria pedra emite luz em veios que correm a partir do
## vão (uniformes do shader `pedra_ensaio` da Necrópole), uma luz de ponto fica DENTRO do vão iluminando a parte
## interna e poucas fagulhas nascem e morrem dentro do vão. Nada sai para fora nem vai até a câmera.
## Resultados: heal / macca / relic (ocre-dourado, sobe), foe / first / wound (rubro, pulsa e treme) e empty
## (só um clarão cinza fraco). Dura ~2,6 s e se desfaz sozinho.

const GOLD := Color(0.96, 0.66, 0.26)
const BEGE := Color(0.86, 0.72, 0.55)
const RUBRO := Color(0.78, 0.07, 0.06)
const ASH := Color(0.55, 0.5, 0.46)
const DUR := 2.6

var kind := "macca"
var cam: Camera3D = null
var _light: OmniLight3D
var _spot: SpotLight3D
var _inner: OmniLight3D
var _t := 0.0
var _trap := false
var _tint := GOLD


## `at` = centro do vão do túmulo (x = coluna, z = linha da célula do posto); `parent` = o Node3D do mundo.
static func play(parent: Node3D, camera: Camera3D, at: Vector3, result_kind: String) -> void:
	var fx := SurvivalPostFx.new()
	fx.kind = result_kind
	fx.cam = camera
	fx.position = at
	parent.add_child(fx)


func _ready() -> void:
	_trap = kind in ["foe", "first", "wound"]
	_tint = RUBRO if _trap else (ASH if kind == "empty" else (BEGE if kind == "heal" else GOLD))
	# Luz de verdade (criador 2026-12-02): uma luz de ponto dentro do vão e um holofote que sai pelo vão e ilumina o
	# corredor, o chão, o jogador e as paredes ao redor, com sombra. Nada de desenho: é iluminação do motor.
	_light = OmniLight3D.new()
	_light.light_color = _tint
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_light.position = Vector3(0.0, 0.7, 0.35)
	add_child(_light)
	_inner = OmniLight3D.new()
	_inner.light_color = _tint
	_inner.omni_range = 2.6
	_inner.light_energy = 0.0
	_inner.position = Vector3(0.0, 0.6, 0.05)
	add_child(_inner)
	_spot = SpotLight3D.new()
	_spot.light_color = _tint
	_spot.spot_range = 11.0
	_spot.spot_angle = 62.0
	_spot.spot_attenuation = 0.6
	_spot.light_energy = 0.0
	_spot.shadow_enabled = true
	_spot.position = Vector3(0.0, 0.7, 0.3)
	_spot.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
	_spot.rotate_object_local(Vector3.UP, PI)
	add_child(_spot)


func _process(delta: float) -> void:
	_t += delta
	var rise := clampf(_t / 0.22, 0.0, 1.0)
	var fall := clampf(1.0 - (_t - 0.8) / 1.7, 0.0, 1.0)
	var env := rise * rise * fall
	var pulse := (0.8 + 0.2 * sin(_t * 28.0)) if _trap else (0.94 + 0.06 * sin(_t * 7.0))
	var k := env * pulse * (0.3 if kind == "empty" else 1.0)
	_light.light_energy = (9.0 if _trap else 8.0) * k
	_inner.light_energy = (10.0 if _trap else 9.0) * k
	_spot.light_energy = (30.0 if _trap else 26.0) * k
	if _trap and cam != null and is_instance_valid(cam):
		var amp := maxf(0.0, 1.0 - _t / 0.5) * 0.04
		cam.h_offset = (randf() - 0.5) * 2.0 * amp
		cam.v_offset = (randf() - 0.5) * 2.0 * amp
	if _t >= DUR:
		_end()


func _end() -> void:
	if cam != null and is_instance_valid(cam):
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	queue_free()
