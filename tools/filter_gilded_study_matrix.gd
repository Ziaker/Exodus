extends SceneTree
## Applies the shipped dungeon shader to Blender POV renders saved in captures/.

const DUNGEON := preload("res://prototypes/dungeon-crawler/dungeon_proto.gd")
const OUTPUT := "res://captures/gilded_study_matrix/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var output := OUTPUT
	var views := PackedStringArray(["A", "B", "C", "D"])
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size() < 2 or not args[0].is_valid_filename():
			push_error("Use -- <pasta em captures> <uma ou mais vistas>")
			quit(2)
			return
		output = "res://captures/%s/" % args[0]
		views = args.slice(1)

	var world := TextureRect.new()
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(world)
	var buffer := BackBufferCopy.new()
	buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	root.add_child(buffer)

	var filter := ColorRect.new()
	var style := ShaderMaterial.new()
	style.shader = DUNGEON.MIXED_FILTER
	style.set_shader_parameter("mixed_palette", DUNGEON.MIXED_PALETTE)
	style.set_shader_parameter("frame_height", DUNGEON.FRAME_RECT.size.y)
	filter.material = style
	root.add_child(filter)
	root.title = "EXODUS · Boca Dourada · Comparativo do filtro"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED

	for code in views:
		if not code.is_valid_filename():
			push_error("Nome de vista inválido: " + code)
			quit(2)
			return
		var raw := Image.load_from_file(ProjectSettings.globalize_path(output + code + "_raw.png"))
		if raw == null or raw.is_empty():
			push_error("Render Blender ausente para " + code)
			quit(2)
			return
		world.texture = ImageTexture.create_from_image(raw)
		root.size = raw.get_size()
		world.size = Vector2(raw.get_size())
		filter.size = world.size
		await process_frame
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image()
		var path := ProjectSettings.globalize_path(output + code + "_filtered.png")
		if result.get_size() != raw.get_size() or result.save_png(path) != OK:
			push_error("Falha ao salvar a vista filtrada de " + code)
			quit(3)
			return
		print("FILTERED_STUDY ", code, " ", result.get_size())
	quit(0)
