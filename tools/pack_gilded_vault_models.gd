extends SceneTree
## Converts the Blender GLBs to native scenes without requiring a Blender editor import.

const ROOT := "res://assets/generated/survival/the_gilded_maw/landmarks/"


func _initialize() -> void:
	var models: Array[String] = ["sea_horizon", "sea_lookout"]
	if "--only-sea" not in OS.get_cmdline_user_args():
		for zone in range(1, 6):
			for variant in 3:
				models.append("zone_%d_%d" % [zone, variant])
	for name: String in models:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var path := ROOT + name
		var error := document.append_from_file(path + ".glb", state)
		if error != OK:
			push_error("Could not read Blender model " + path)
			quit(1)
			return
		var model := document.generate_scene(state)
		var packed := PackedScene.new()
		error = packed.pack(model)
		model.free()
		if error == OK:
			error = ResourceSaver.save(packed, path + ".scn", ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("Could not pack Blender model " + path)
			quit(1)
			return
		print("Packed ", name)
	quit()
