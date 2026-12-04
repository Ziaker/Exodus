extends SceneTree
## Confere a velocidade base do teste (GameSpeed): janela = 1,25; headless = 1,0.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	print("TIME_SCALE %s display=%s" % [Engine.time_scale, DisplayServer.get_name()])
	quit()
