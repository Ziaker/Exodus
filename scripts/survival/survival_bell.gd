extends RefCounted
## D-197 (criador 2026-11-29): Sino do Sétimo Peso. Um por zona; 3 batidas certas (só o centro) na
## barra de ritmo; errando, recomeça; acertando, a zona inteira aparece no mapa. O modelo é o sino rachado da maquete.

const BAR := preload("res://scripts/battle/compact_rhythm_bar.gd")
const MODELS := preload("res://scripts/survival/survival_models.gd")
const NAME := "BELL OF THE SEVENTH WEIGHT"
const STRIKES := 3
const PANEL_RECT := Rect2(208, 300, 400, 150)
const BAR_RECT := Rect2(238, 356, 340, 48)
const MAP_INK := Color("d9a441")


## Dois pilares, a verga e o sino pendurado; o nó `Swing` é o que balança.
static func build(world: Node3D, cell: Vector2i, stone: Material) -> Node3D:
	var model := MODELS.spawn(world, "bell", Vector3(cell.x, 0.0, cell.y), stone)
	model.name = "Bell_%d_%d" % [cell.x, cell.y]
	return model


static func swing(model: Node3D) -> void:
	if model == null or not is_instance_valid(model) or not model.is_inside_tree():
		return
	var node := model.find_child("Swing", true, false) as Node3D
	var tween := model.create_tween()
	for angle: float in [0.42, -0.3, 0.18, -0.08, 0.0]:
		tween.tween_property(node, "rotation:z", angle, 0.16).set_trans(Tween.TRANS_SINE)
