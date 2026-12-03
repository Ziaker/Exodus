extends SceneTree
## Protótipo RELIC FUSION: matemática da prévia, custo, fluxo (sem cobrança antes de Z, SKIP sem
## cobrança duplicada, X seguro), 253 pares e 7 Covenants. Headless: só lógica (o visual é capturado em janela).
const Proto := preload("res://scripts/survival/relic_fusion_proto.gd")
var fails := 0


func check(c: bool, msg: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	var ids: Array[String] = Proto.catalog()
	check(ids.size() == 23, "23 relics, got %d" % ids.size())
	# 253 pares
	var pairs := 0
	var covs := {}
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var p: Dictionary = Proto.combine(ids[i], ids[j], 3)
			pairs += 1
			check(int(p.cost) == 180, "cost st3")
			check(int(p.slots) == 1, "slots")
			# soma integral dos efeitos numéricos
			var ra := SurvivalRelics.relic(ids[i])
			var rb := SurvivalRelics.relic(ids[j])
			var cv: Dictionary = p.cov
			for k in Proto.STAT_ORDER:
				var exp := int(ra.effect.get(k, 0)) + int(rb.effect.get(k, 0))
				check(int(p.base_stats.get(k, 0)) == exp, "base %s %s+%s" % [k, ids[i], ids[j]])
				var exp_t := exp + int(cv.get("effect", {}).get(k, 0))
				check(int(p.total_stats.get(k, 0)) == exp_t, "total %s %s+%s" % [k, ids[i], ids[j]])
			if not cv.is_empty():
				covs[String(cv.id)] = true
			var nm := String(p.name).split(" ")
			check(nm.size() == 2, "name has 2 words: " + String(p.name))
			var wa_: PackedStringArray = String(ra.name).split(" ")
			var wb_: PackedStringArray = String(rb.name).split(" ")
			check(wa_.has(nm[0]) or wb_.has(nm[0]), "word 1 from a relic")
			check((wa_.has(nm[0]) and wb_.has(nm[1])) or (wb_.has(nm[0]) and wa_.has(nm[1])), "one word of each: " + String(p.name))
			check(String(Proto.combine(ids[i], ids[j], 1).name) == String(p.name), "name deterministic")
			# perks preservados (exceto MAMMON que os substitui)
			var perks := 0
			for r in [ra, rb]:
				if r.has("perk"):
					perks += 1
			if cv.is_empty() or String(cv.id) != "mammon":
				check((p.base_lines as Array).size() == perks, "perk lines %s+%s" % [ids[i], ids[j]])
			else:
				check((p.base_lines as Array).is_empty() and bool(p.replaced), "mammon replaces")
				check((p.total_lines as Array).size() == 1, "mammon total line")
	check(pairs == 253, "253 pairs, got %d" % pairs)
	check(covs.size() == 7, "7 covenants reachable, got %d" % covs.size())
	check(Proto.cost_for(1) == 60 and Proto.cost_for(5) == 300 and Proto.cost_for(0) == 60, "cost 60 x stratum")
	# exemplo do criador
	var ex: Dictionary = Proto.combine("shard_of_urim", "ember_tooth", 1)
	check(Proto.stats_text(ex.base_stats) == "+5 ATK / +2 AGI", "example base: " + Proto.stats_text(ex.base_stats))
	check(Proto.stats_text(ex.total_stats) == "+9 ATK / +2 AGI", "example total")
	check(String(ex.cov.name) == "WRATH" and int(ex.cost) == 60, "example cov/cost")
	check(Proto.DUR == 4.2, "duration 4.2")

	# fluxo
	var node: Node2D = load("res://scenes/survival/RelicFusionProto.tscn").instantiate()
	root.add_child(node)
	await process_frame
	check(node.macca == 340 and node.charges == 0, "start macca")
	node._jump(node.items.size() - 1, -1)
	check(node.cursor == node.items.size() - 1, "End jumps to last")
	node._jump(0, 1)
	check(node.cursor == 0, "Home jumps to first")
	node._step_n(5)
	check(node.cursor == 5, "PageDown moves 5")
	node._step_n(-5)
	check(node.cursor == 0, "PageUp moves back 5")
	var si: int = ids.find("shard_of_urim")
	var ei: int = ids.find("ember_tooth")
	node.cursor = si
	node.press_z()
	check(node.state == node.S.PICK2 and node.first == si, "first picked")
	node.cursor = si
	node.press_z()
	check(node.state == node.S.PICK2, "same relic cannot be 2nd")
	node.cursor = ei
	node.press_z()
	check(node.state == node.S.PREVIEW, "preview")
	check(node.macca == 340 and node.charges == 0, "no charge before confirm")
	node.press_x()
	check(node.state == node.S.PICK2 and node.macca == 340 and node.items.size() == 23, "X from preview is safe")
	node.press_x()
	check(node.state == node.S.PICK1 and node.macca == 340, "X from pick2 is safe")
	node.cursor = si
	node.press_z()
	node.cursor = ei
	node.press_z()
	# Tab: troca o slot escolhido mantendo o outro travado
	var wi: int = ids.find("dry_well")
	node.press_tab()
	check(node.state == node.S.PICK2 and node.edit == 0 and node.second == ei and node.cursor == si, "tab edits FIRST, keeps SECOND")
	node.cursor = ei
	node.press_z()
	check(node.state == node.S.PICK2, "held SECOND cannot be re-picked in FIRST")
	if wi >= 0:
		node.cursor = wi
		node.press_z()
		check(wi >= 0 and node.state == node.S.PREVIEW and node.first == wi and node.second == ei, "FIRST swapped, SECOND kept")
		check(node.macca == 340 and node.charges == 0, "tab swap does not charge")
	node.press_tab()
	check(node.state == node.S.PICK2 and node.edit == 0, "tab from preview edits FIRST")
	node.press_tab()
	check(node.state == node.S.PICK2 and node.edit == 1 and node.cursor == node.second, "tab toggles to SECOND")
	node.press_x()
	check(node.state == node.S.PREVIEW and node.first >= 0 and node.second >= 0, "X cancels swap, keeps pair")
	node.first = si
	node.second = ei
	node.preview = node.combine(String(node.items[si].id), String(node.items[ei].id), node.stratum)
	node.edit = 1
	node.press_z()
	check(node.state == node.S.CUTSCENE, "cutscene starts")
	check(node.macca == 280 and node.charges == 1, "charged once: %d" % node.macca)
	check(node.items.size() == 22 and bool(node.items[21].fused), "components consumed, fused appended")
	check(not node.holders.has("shard_of_urim") and not node.holders.has("ember_tooth"), "auto-unequip")
	node.finish()
	check(node.state == node.S.RESULT and node.macca == 280 and node.charges == 1, "SKIP: no double charge")
	check(node.equip_opts.size() == 3 and node.equip_opts[0] == "FALLEN" and node.equip_opts[1] == "YOCH" and node.equip_opts[2] == "NOBODY", "equip options: former holders + NOBODY: %s" % [node.equip_opts])
	node.replay()
	node.finish()
	check(node.macca == 280 and node.charges == 1, "replay: no charge")
	node._move(1)
	check(node.equip_i == 1, "Down picks next wearer")
	node._move(-1)
	node.press_z()
	check(node.state == node.S.PICK1, "back to menu")
	check(String(node.holders.get(String(node.items[21].id), "")) == "FALLEN", "result equipped on chosen former holder")
	# fundida não é componente
	node.cursor = 21
	check(not node._selectable(21), "fused item is not selectable")
	# sem Macca: não cobra nem inicia
	node.macca = 10
	node.cursor = 0
	node.press_z()
	node.cursor = 1
	node.press_z()
	node.press_z()
	check(node.state == node.S.PREVIEW and node.macca == 10 and node.charges == 1, "cannot bind without macca")
	node.reset_inventory()
	check(node.macca == 340 and node.items.size() == 23, "reset inventory")
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
