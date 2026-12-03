extends SceneTree
## RELIC FUSION (protótipo): geometria real das letras nas 253 combinações + 7 Covenants + velocidades.
## Precisa do TextServer real: rodar SEM --headless (janela).
const Proto := preload("res://scripts/survival/relic_fusion_proto.gd")
var fails := 0


func check(c: bool, msg: String) -> void:
	if not c:
		fails += 1
		if fails < 30:
			print("FAIL: ", msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var node: Node2D = load("res://scenes/survival/RelicFusionProto.tscn").instantiate()
	root.add_child(node)
	await process_frame
	var ids: Array[String] = Proto.catalog()
	var widest := 0.0
	var combos := 0
	var cov_seen := {}
	var samples := [0.0, 0.2, 0.55, 0.9, 1.35, 1.8, 2.4, 2.6, 2.85, 3.0, 3.35, 3.6, 3.9, 4.2]
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			node.demo(ids[i], ids[j])
			node.playing = false
			combos += 1
			var cov := String((node.last_result.cov as Dictionary).get("name", ""))
			if cov != "":
				cov_seen[cov] = true
			check(not node._glyphs.is_empty(), "no glyphs %s+%s" % [ids[i], ids[j]])
			var chunks := 0
			for g in node._glyphs:
				chunks += (g.chunks as Array).size()
				if int(g.group) < 3:
					var w: float = node.font.get_string_size(String(g.ch), HORIZONTAL_ALIGNMENT_LEFT, -1, int(g.px_res)).x
					widest = maxf(widest, absf((g.res as Vector2).x - 408.0) + w)
					check((g.res as Vector2).x >= 10.0 and (g.res as Vector2).x + w <= 806.0, "name off-screen %s+%s" % [ids[i], ids[j]])
				for ck in g.chunks:
					for tm in samples:
						var st: Dictionary = node._chunk_pos(g, ck, tm)
						var p: Vector2 = st.pos
						if not (is_finite(p.x) and is_finite(p.y)) or p.x < -150 or p.x > 966 or p.y < -150 or p.y > 774:
							check(false, "bad pos %s+%s t=%.2f %s" % [ids[i], ids[j], tm, str(p)])
							break
			check(chunks > 50, "too few chunks %d" % chunks)
			if combos % 25 == 0:
				for tm in samples:
					node.seek(tm)
					await process_frame
	check(combos == 253, "253 combos, got %d" % combos)
	check(cov_seen.size() == 7, "7 covenants in cutscene, got %d" % cov_seen.size())
	# velocidades: a duração real escala com 1/speed
	for sp in [0.25, 0.5, 1.0, 2.0, 4.0]:
		node.demo("shard_of_urim", "ember_tooth")
		node.speed = sp
		var wall := 0.0
		while node.state == node.S.CUTSCENE and wall < 40.0:
			node._process(1.0 / 60.0)
			wall += 1.0 / 60.0
		check(absf(wall - Proto.DUR / sp) < 0.05, "speed %.2f wall %.3f expected %.3f" % [sp, wall, Proto.DUR / sp])
	# SKIP real (botão) leva ao resultado sem cobrar
	node.reset_inventory()
	node.macca = 340
	node.cursor = 0
	node.press_z()
	node.cursor = 8
	node.press_z()
	node.press_z()
	await process_frame
	check(node._skip != null, "SKIP card present")
	node._skip.button.pressed.emit()
	check(node.state == node.S.RESULT and node.macca == 280 and node.charges == 1, "SKIP button: result, charged once")
	print("widest half-line %.0f px; combos=%d covenants=%d" % [widest, combos, cov_seen.size()])
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
