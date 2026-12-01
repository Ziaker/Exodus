extends SceneTree
## SurvivalStrata.layout guarda o resultado: igual ao cálculo direto, separado por semente, estrato,
## mapa autoral e caminho da descida, e cada pedido recebe uma cópia própria.

var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + what)
		print("FAIL: " + what)


func _same(seed: int, stratum: int, authored: bool, tag: String) -> Dictionary:
	var got := SurvivalStrata.layout(seed, stratum, authored)
	var fresh := SurvivalStrata._compute_layout(seed, stratum, authored)
	_check(var_to_str(got) == var_to_str(fresh), "%s: cached equals computed (seed %d, stratum %d)" % [tag, seed, stratum])
	return got


func _run() -> void:
	for seed in [7, 1234]:
		for stratum in range(1, SurvivalStrata.COUNT + 1):
			for authored in [false, true]:
				_same(seed, stratum, authored, "plain")
				_same(seed, stratum, authored, "again")
	# caminho escolhido na descida muda o layout: o guardado não pode valer para o outro
	for path: String in ["omen", "quiet", ""]:
		Engine.set_meta(SurvivalState.META_KEY, {"stratum": 2, "fortune_paths": {} if path == "" else {"2": {"path": path, "rule": "mercy"}}})
		var lay := _same(7, 2, false, "path '%s'" % path)
		_check(lay.events.size() == SurvivalFortune.event_count(2), "path '%s': %d events" % [path, lay.events.size()])
	Engine.remove_meta(SurvivalState.META_KEY)
	var first := SurvivalStrata.layout(7, 1)
	var before := var_to_str(first)
	first.events.clear()
	first.chests[0]["mimic"] = not bool(first.chests[0].mimic)
	first.demons.clear()
	_check(var_to_str(SurvivalStrata.layout(7, 1)) == before, "changing a returned layout leaves the saved one intact")
	_check(SurvivalStrata._layout_cache.size() <= SurvivalStrata.LAYOUT_CACHE_LIMIT, "the cache stays small")
	var t := Time.get_ticks_usec()
	for i in 10:
		SurvivalStrata.layout(7, 1)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	_check(ms < 200.0, "10 repeated requests are cheap (%.1f ms)" % ms)
	print("LAYOUT CACHE CHECKS PASSED: %d FAILED: %d (10 repeats %.1f ms)" % [checks - failed, failed, ms])
	quit(1 if failed else 0)
