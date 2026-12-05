extends Node
## Embedded only in the standalone review scene. It binds the authored flow to the exported rooms.

@export var flow_program: GDScript
@export var flow_shader: Shader

var flow


func _ready() -> void:
	var modules := get_node("../Abobadas/Modulos")
	var spotlights := get_node("../Abobadas/Focos").find_children("*", "SpotLight3D", false, false)
	flow = flow_program.new()
	for court: Node3D in modules.find_children("II-*", "Node3D", false, false):
		if "--" in String(court.name):
			continue
		flow.install(court, flow_shader)
		for core: MeshInstance3D in court.find_children("GoldCore*", "MeshInstance3D", true, false):
			var center := core.to_global(core.get_aabb().get_center())
			for lamp: SpotLight3D in spotlights:
				var offset := lamp.global_position - center
				if Vector2(offset.x, offset.z).length_squared() < 0.000001:
					flow.bind_spot(core, lamp)
					break
	flow.advance(0.0)


func _process(delta: float) -> void:
	flow.advance(delta)
