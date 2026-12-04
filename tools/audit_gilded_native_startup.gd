extends SceneTree
## Measures the native models loaded by GildedMawVisual, in its load order.
## Run from an isolated project containing the 18 .scn files at their original paths.

const ASSETS := "res://assets/generated/survival/the_gilded_maw/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		push_error("D03 NATIVE STARTUP requires the graphical Compatibility renderer.")
		quit(2)
		return

	var paths := _model_paths()
	var cold := _load_models(paths, false)
	# Keep the first pass's PackedScenes alive so the second pass exercises Godot's cache.
	var warm := _load_models(paths, true) if cold.ok else {}
	var failures: int = cold.report.errors.size() + warm.get("report", {}).get("errors", []).size()
	var report := {
		"engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"paths": paths,
		"cold": cold.report,
		"warm": warm.get("report", {}),
		"failures": failures,
	}
	print("D03 NATIVE STARTUP ", JSON.stringify(report))
	quit(0 if failures == 0 else 1)


func _model_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	for zone in range(1, 6):
		for variant in range(3):
			paths.append(ASSETS + "landmarks/zone_%d_%d.scn" % [zone, variant])
	paths.append(ASSETS + "blender_models/gold_cloud_vault.scn")
	paths.append(ASSETS + "landmarks/sea_horizon.scn")
	paths.append(ASSETS + "landmarks/sea_lookout.scn")
	return paths


func _load_models(paths: PackedStringArray, expect_cached: bool) -> Dictionary:
	var duration_usec := PackedInt64Array()
	var sources: Array[PackedScene] = []
	var errors := PackedStringArray()
	var memory_before := Performance.get_monitor(Performance.MEMORY_STATIC)
	for path in paths:
		var cached := ResourceLoader.has_cached(path)
		if cached != expect_cached:
			errors.append("Unexpected cache state: " + path)
		var start := Time.get_ticks_usec()
		var scene := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
		duration_usec.append(Time.get_ticks_usec() - start)
		if scene == null:
			errors.append("Missing or invalid scene: " + path)
		else:
			sources.append(scene)
	var memory_delta := int(Performance.get_monitor(Performance.MEMORY_STATIC) - memory_before)
	var total_usec := 0
	for duration in duration_usec:
		total_usec += duration
	return {
		"ok": errors.is_empty(),
		"resources": sources,
		"report": {
			"load_usec": duration_usec,
			"total_usec": total_usec,
			"static_memory_delta_bytes": memory_delta,
			"loaded": sources.size(),
			"errors": errors,
		},
	}
