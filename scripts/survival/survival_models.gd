extends RefCounted
## Modelos das salas da Necrópole (feitos no Blender): instancia e veste a pedra do jogo.

const DIR := "res://assets/generated/survival/props/"


## Coloca `name`.glb em `at`; materiais "Stone_*" recebem a pedra do estrato.
static func spawn(world: Node3D, name: String, at: Vector3, stone: Material) -> Node3D:
	var model := (load(DIR + name + ".glb") as PackedScene).instantiate() as Node3D
	model.position = at
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material != null and String(material.resource_name).begins_with("Stone_"):
				mesh.set_surface_override_material(surface, stone)
	world.add_child(model)
	return model
