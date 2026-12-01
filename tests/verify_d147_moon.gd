extends SceneTree
## D-184 (criador 2026-11-28): HUD da lua "Órbita". Confere a arte das 8 fases, os textos e que a
## HUD é redesenhada a cada passo (trilho e contador andam). O julgamento visual é do criador.

const ART := preload("res://scripts/survival/survival_moon_art.gd")
const WORLD := preload("res://scripts/survival/survival_world.gd")

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + msg)
		print("FAIL: ", msg)
	else:
		checks += 1


func _run() -> void:
	var art := ART.new()
	var previous := -1.0
	var seen := {}
	for i in 8:
		var img: Image = art.texture(i, 22, 2).get_image()
		_check(img.get_size() == Vector2i(44, 44), "big moon is 44 px (phase %d)" % i)
		# Fração iluminada: pixels claros (osso ou rubro) sobre os pixels do disco.
		var lit := 0
		var disc := 0
		for y in 44:
			for x in 44:
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					disc += 1
					if c.get_luminance() > 0.26 or (i == 7 and c.r > 0.2):
						lit += 1
		var frac := float(lit) / float(disc)
		_check(frac > previous or i == 0, "phase %d is brighter than the one before (%.2f > %.2f)" % [i, frac, previous])
		_check(absf(frac - float(ART.LIGHT[i])) < 0.13, "phase %d lights about %.3f of the disc (%.3f)" % [i, ART.LIGHT[i], frac])
		previous = frac
		seen[img.get_data().hex_encode().md5_text()] = true
		var small: Image = art.texture(i, 14, 1, true).get_image()
		_check(small.get_size() == Vector2i(14, 14), "orbit moon is 14 px")
	_check(seen.size() == 8, "the 8 phases are all different")
	var full: Color = art.texture(7, 22, 2).get_image().get_pixel(22, 12)
	_check(full.r > full.g * 1.8, "the full moon is red (%s)" % full)
	_check(WORLD.moon_steps_text(0) == "48 STEPS LEFT" and WORLD.moon_steps_text(47) == "1 STEP LEFT"
			and WORLD.moon_steps_text(48) == "48 STEPS LEFT", "steps left counts down inside the phase")
	for i in 8:
		var want := "DEMONS GROW WEAKER" if i == 0 else ("DEMONS GROW STRONGER" if i == 7 else "")
		_check(WORLD.moon_effect_text(i) == want, "only NEW and FULL announce an effect (phase %d)" % i)

	SurvivalState.reset()
	SurvivalState.patch({"seed": 7})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 8:
		await process_frame
	var draws := [0]
	w.hud.draw.connect(func() -> void: draws[0] += 1)
	var steps: int = w._moon_steps
	var from: Vector2i = w.cell
	for d in 4:
		w.facing = d
		w._snap_to_state()
		if w._can_step(w.cell, w.cell + w.DIRS[d]):
			break
	w.request(w.Act.FORWARD)
	for _i in 90:
		await process_frame
	_check(w.cell != from and w._moon_steps == steps + 1, "a real step advances the moon (%d -> %d)" % [steps, w._moon_steps])
	_check(draws[0] > 0, "the HUD is redrawn after the step")
	w.queue_free()
	await process_frame
	SurvivalState.clear()
	print("D147 MOON CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)
