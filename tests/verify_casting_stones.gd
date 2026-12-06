extends SceneTree
## D-255: Casting Stones — catálogo, persistência, colocação dos 4 NPCs, transações,
## curas de campo e paridade pedra vs. magia/prece original (mesmo caster/alvo/RNG).
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class StoneBattle extends "res://scripts/survival/survival_battle.gd":
	var scripted: Array[BattleUnit] = []
	var presentation_calls := 0
	var hp_at_presentation := -1
	func _present_casting_stone(unit: BattleUnit, spell: StringName, target: BattleUnit, stone_id: String) -> void:
		presentation_calls += 1
		hp_at_presentation = target.current_hp if target != null else -1
		await super._present_casting_stone(unit, spell, target, stone_id)
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false
	func _maybe_player_reaction(_d: BattleUnit, _a: BattleUnit) -> bool: return false
	func _skill_attack_timing(_a: BattleUnit, _b: BattleUnit, marks: Array[float], _auto: bool) -> Array[int]:
		var out: Array[int] = []
		for _m in marks: out.append(BattleMath.RhythmResult.POINT)
		return out
	func _skill_defense_timing(_d: BattleUnit, _a: BattleUnit, marks: Array[float], _paid: bool) -> Array[int]:
		var out: Array[int] = []
		for _m in marks: out.append(BattleMath.RhythmResult.MISS)
		return out
	func _pause_result() -> void: return
	func _await_confirm(_k: String) -> void: return
	func _wait_target(_side: String = "enemy") -> BattleUnit:
		return scripted.pop_front() if not scripted.is_empty() else null
	func _pick_ally() -> BattleUnit:
		return scripted.pop_front() if not scripted.is_empty() else null

var checks := 0
var failures := 0
var b: StoneBattle
var w: Node
var hero: BattleUnit
var ally: BattleUnit
var foes: Array[BattleUnit] = []


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + why)
		print("FAIL: ", why)


func _run() -> void:
	await _test_catalog()
	await _test_npc_figures()
	await _test_inventory_and_save()
	await _test_placement()
	await _test_offers()
	await _test_stonekeeper()
	await _test_engraver()
	await _test_magus()
	await _test_scribe()
	await _test_field_heals()
	await _test_npc_ui()
	await _test_magus_duel()
	await _test_upgrades_use_base()
	await _test_vfx_targets()
	await _test_stone_vfx_starts_at_impact()
	await _test_single_target_effects()
	await _test_battle_parity()
	await _test_plan_flow()
	await _test_queue_and_silence()
	SurvivalState.clear()
	print("CASTING STONES CHECKS PASSED: %d FAILED: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ------------------------------------------------------------------ catálogo

func _test_catalog() -> void:
	check(SurvivalCastingStones.all_ids().size() == 15, "exactly 15 Casting Stones")
	var expected := {
		"casting_stone_mend": ["mend", "mazik", 1, 48, "both", "self"],
		"casting_stone_ignoma": ["ignoma", "mazik", 1, 50, "battle", "enemy"],
		"casting_stone_thunder_call": ["thunder_call", "mazik", 1, 58, "battle", "enemy"],
		"casting_stone_weaken": ["weaken", "mazik", 1, 52, "battle", "enemy"],
		"casting_stone_mark_of_sun": ["mark_of_sun", "mazik", 1, 66, "battle", "enemy"],
		"casting_stone_seti": ["seti", "animal", 1, 60, "battle", "enemy"],
		"casting_stone_hema": ["hema", "animal", 1, 56, "battle", "enemy"],
		"casting_stone_seshen": ["seshen", "animal", 1, 58, "battle", "enemy"],
		"casting_stone_kha_heka": ["kha_heka", "animal", 1, 56, "battle", "enemy"],
		"casting_stone_metut_iguep": ["metut_iguep", "animal", 1, 58, "battle", "enemy"],
		"casting_stone_refuah": ["refuah", "prayer", 1, 90, "both", "ally"],
		"casting_stone_raam": ["raam", "prayer", 1, 90, "battle", "enemy"],
		"casting_stone_magen": ["magen", "prayer", 1, 90, "battle", "ally"],
		"casting_stone_zohar": ["zohar", "prayer", 1, 90, "battle", "ally"],
		"casting_stone_mishpat": ["mishpat", "prayer", 1, 90, "battle", "enemy"],
	}
	var seen := {}
	for id in SurvivalCastingStones.all_ids():
		check(expected.has(id), "known id: %s" % id)
		check(not seen.has(id), "unique id: %s" % id)
		seen[id] = true
		var e: Array = expected[id]
		var spell := StringName(e[0])
		check(String(SurvivalCastingStones.spell_of(id)) == String(spell), "%s maps to %s" % [id, spell])
		check(SurvivalCastingStones.origin(id) == String(e[1]), "%s origin %s" % [id, e[1]])
		check(SurvivalCastingStones.act_cost(id) == int(e[2]), "%s ACT %d" % [id, e[2]])
		check(SurvivalCastingStones.price(id) == int(e[3]), "%s price %d" % [id, e[3]])
		check(SurvivalCastingStones.context(id) == String(e[4]), "%s context %s" % [id, e[4]])
		check(SurvivalCastingStones.target(id) == String(e[5]), "%s target %s" % [id, e[5]])
		check(SurvivalState.ITEM_KEYS.has(id), "%s in ITEM_KEYS" % id)
		check(SurvivalData.shop_item(id).get("kind", "") == "casting_stone", "%s is a casting_stone item" % id)
		check(SurvivalData.item_npc_only(id), "%s is NPC-only (not normal shop)" % id)
		check(SurvivalData.item_context(id) == String(e[4]), "%s item context agrees" % id)
		var nm := String(SurvivalCastingStones.entry(id).name)
		check(nm.begins_with("Stone: "), "%s display prefix" % id)
		check(nm != nm.to_upper() or String(e[0]).to_upper() == String(e[0]), "%s preserves spell case" % id)
	check(SurvivalCastingStones.entry("casting_stone_raam").name == "Stone: Ra'am", "Ra'am spelling preserved")
	check(SurvivalCastingStones.entry("casting_stone_mend").name == "Stone: MEND", "MEND spelling preserved")
	for prayer in ["casting_stone_refuah", "casting_stone_raam", "casting_stone_magen",
			"casting_stone_zohar", "casting_stone_mishpat"]:
		check(SurvivalCastingStones.price(prayer) == 90, "%s costs 90" % prayer)
	# Nenhuma pedra entra no comércio/loot existente.
	for id in SurvivalCastingStones.all_ids():
		check(not SurvivalData.D241_PRICED_ITEMS.has(id), "%s not in D241 priced pool" % id)
		check(not SurvivalData.SHOP_FIXED.has(id) and not SurvivalData.SHOP_ROTATING.has(id), "%s not in normal shop" % id)
		check(not SurvivalAllies.ITEM_REQUESTS.has(id), "%s not a recruit gift" % id)
	check(SurvivalData.shop_item("casting_stone_mend").is_empty() == false, "shop_item resolves a stone")
	# Tooltip: efeito legível, 1 alvo, 1 ACT e sem repetir o nome da magia.
	var magen_info := SurvivalCastingStones.info("casting_stone_magen")
	check(magen_info.contains("DEF stage") and magen_info.contains("One ally") and magen_info.contains("1 ACT"),
		"Magen tooltip states the effect, single ally and 1 ACT")
	check(not magen_info.contains("Magen"), "Magen tooltip does not repeat the spell name")
	var thunder_info := SurvivalCastingStones.info("casting_stone_thunder_call")
	check(thunder_info.contains("lightning") and thunder_info.contains("one foe"), "Thunder Call tooltip states the effect and one foe")
	check(not thunder_info.contains("all foes"), "Thunder Call tooltip is not area")
	# Toda pedra: efeito não vazio, 1 ACT, 1 alvo e nenhuma repetição do nome da magia.
	for id in SurvivalCastingStones.all_ids():
		var tooltip := SurvivalCastingStones.info(id)
		var short := SurvivalCastingStones.short_info(id)
		check(not SurvivalCastingStones.desc(id).is_empty(), "%s has an effect text" % id)
		check(tooltip.begins_with(SurvivalCastingStones.desc(id)), "%s tooltip starts with the effect" % id)
		check(tooltip.contains("1 ACT") and short.contains("1 ACT"), "%s states exactly 1 ACT in both tooltips" % id)
		check(tooltip.contains("One enemy") or tooltip.contains("One ally") or tooltip.contains("Self"),
			"%s states exactly one target" % id)
		check(not tooltip.contains("all foes") and not tooltip.contains("all allies"),
			"%s tooltip does not claim an area" % id)
		check(not tooltip.contains(SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(id))),
			"%s tooltip does not repeat the spell name" % id)
	check(SurvivalCastingStones.info("casting_stone_mend").contains("20 HP on the map"), "MEND tooltip states the map amount")


func _test_npc_figures() -> void:
	var expected := {
		"stonekeeper": "P99_if魔界人1.png",
		"engraver": "P99_if魔界人5.png",
		"magus": "P99_メシア02.png",
		"scribe": "P99_一般♂20.png",
	}
	var seen := {}
	for kind in SurvivalCastingStones.NPC_KINDS:
		var path := SurvivalCastingStones.npc_picture(kind)
		check(path.ends_with(String(expected[kind])), "%s uses the approved option C figure" % kind)
		check(FileAccess.file_exists(path), "%s figure exists: %s" % [kind, path])
		check(not seen.has(path), "%s figure is distinct" % kind)
		seen[path] = true


# ------------------------------------------------------------------ estado/save

func _test_inventory_and_save() -> void:
	SurvivalState.reset()
	var s := SurvivalState.data()
	for id in SurvivalCastingStones.all_ids():
		check(int(s.get(id, -1)) == 0, "%s starts at zero" % id)
	check((s.get("stone_encounters", {}) as Dictionary).is_empty(), "stone ledger starts empty")
	check(not SurvivalState.buy_item("casting_stone_mend"), "normal buy_item rejects an NPC-only stone")
	check(SurvivalState.consume_item("casting_stone_mend") == false, "zero stone cannot be consumed")
	SurvivalState.patch({"casting_stone_ignoma": 2, "casting_stone_refuah": 1})
	check(SurvivalState.consume_item("casting_stone_ignoma"), "stone can be consumed")
	check(int(SurvivalState.data().casting_stone_ignoma) == 1, "stone count decremented")
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file(), "save with stones reloads")
	s = SurvivalState.data()
	check(int(s.casting_stone_ignoma) == 1 and int(s.casting_stone_refuah) == 1, "stone counts survive reload")
	# Save v4 antigo sem as chaves novas: migra sem perder a run e sem descartar os 25 itens.
	SurvivalState.reset()
	var legacy: Dictionary = SurvivalState.data().duplicate(true)
	for id in SurvivalCastingStones.all_ids():
		legacy.erase(id)
	legacy.erase("stone_encounters")
	legacy["macca"] = 77
	legacy["bead"] = 3
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 4, "state": legacy}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file(), "legacy v4 without stones migrates")
	s = SurvivalState.data()
	check(int(s.macca) == 77 and int(s.bead) == 3, "legacy save keeps Macca and old items")
	for id in SurvivalCastingStones.all_ids():
		check(int(s.get(id, -1)) == 0, "missing %s starts at zero" % id)
	check((s.get("stone_encounters", {}) as Dictionary).is_empty(), "missing stone ledger starts empty")
	# v3 legado também migra (MIN_SAVE_VERSION=3).
	SurvivalState.reset()
	var v3: Dictionary = SurvivalState.data().duplicate(true)
	for id in SurvivalCastingStones.all_ids():
		v3.erase(id)
	v3.erase("stone_encounters")
	v3.erase("map_seen")
	v3["macca"] = 55
	f = FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "state": v3}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file(), "legacy v3 without stones migrates")
	check(int(SurvivalState.data().macca) == 55, "v3 keeps Macca")
	check((SurvivalState.data().get("stone_encounters", {}) as Dictionary).is_empty(), "v3 starts with an empty stone ledger")


# ------------------------------------------------------------------ colocação

func _test_placement() -> void:
	for seed in range(1, 26):
		for stratum in range(1, SurvivalStrata.COUNT + 1):
			var lay := SurvivalStrata.layout(seed, stratum, false)
			var npcs: Array = lay.get("stone_npcs", [])
			var cells := {}
			var kinds := {}
			for npc: Dictionary in npcs:
				var kind := String(npc.kind)
				check(SurvivalCastingStones.is_npc_kind(kind), "valid stone NPC kind: %s" % kind)
				check(not kinds.has(kind), "at most one %s per stratum (s%d)" % [kind, stratum])
				kinds[kind] = true
				var c: Vector2i = npc.cell
				check(SurvivalStrata.is_floor(lay.maze, c), "stone NPC on floor (s%d %s %s)" % [stratum, kind, c])
				check(not cells.has(c), "stone NPC cells do not overlap (s%d)" % stratum)
				cells[c] = true
				# Não ocupa sala, escada, waystone, baú, evento, armadilha, mercador ou peregrino.
				check(c != Vector2i(lay.get("wanderer", {}).get("cell", Vector2i(-99, -99))), "not the wanderer cell")
				check(c != Vector2i(lay.get("pilgrim_cell", Vector2i(-99, -99))), "not the pilgrim cell")
				check(c != Vector2i(lay.get("special_room", {}).get("cell", Vector2i(-99, -99))), "not the special room")
				var busy := false
				for key in ["stairs", "return_stairs"]:
					if lay.get(key, {}).get("cell", Vector2i(-99, -99)) == c: busy = true
				for key in ["waystones", "chests", "events", "traps"]:
					for entry: Dictionary in lay.get(key, []):
						if entry.get("cell", Vector2i(-99, -99)) == c: busy = true
				check(not busy, "stone NPC cell is free (s%d %s)" % [stratum, kind])
			var again := SurvivalStrata.layout(seed, stratum, false)
			check(JSON.stringify(again.get("stone_npcs", [])) == JSON.stringify(npcs), "stone NPC placement deterministic (seed %d s%d)" % [seed, stratum])


func _find_kind_seed(kind: String, stratum: int = 1) -> int:
	for seed in range(1, 400):
		var lay := SurvivalStrata.layout(seed, stratum, false)
		for npc: Dictionary in lay.get("stone_npcs", []):
			if String(npc.kind) == kind:
				return seed
	return -1


# ------------------------------------------------------------------ ofertas

func _test_offers() -> void:
	for kind in SurvivalCastingStones.NPC_KINDS:
		var seed := _find_kind_seed(kind)
		check(seed > 0, "found a seed with %s" % kind)
		if seed <= 0: continue
		var enc := SurvivalCastingStones.encounter_id(1, kind)
		var a := SurvivalCastingStones.offers(seed, 1, kind, enc)
		var b2 := SurvivalCastingStones.offers(seed, 1, kind, enc)
		check(a == b2, "%s offers deterministic" % kind)
		var want := 4 if kind == "stonekeeper" else 3
		check(a.size() == want, "%s offers %d" % [kind, want])
		var seen := {}
		for id in a:
			check(not seen.has(id), "%s offers distinct stones" % kind)
			seen[id] = true
	# Scribe: uma de cada origem, apenas desconhecidas; reserva não conta.
	var known: Array[String] = []
	for id in SurvivalCastingStones.all_ids():
		if SurvivalCastingStones.origin(id) == "mazik":
			known.append(String(SurvivalCastingStones.spell_of(id)))
			break
	var so := SurvivalCastingStones.offers(7, 2, "scribe", "s2_scribe", known)
	check(so.size() == 3, "scribe offers 3 when 14 unknown")
	var origins := {}
	for id in so:
		origins[SurvivalCastingStones.origin(id)] = true
		check(not known.has(String(SurvivalCastingStones.spell_of(id))), "scribe never offers a known spell")
	check(origins.size() == 3, "scribe prioritizes one of each origin")
	var all_known: Array[String] = []
	for id in SurvivalCastingStones.all_ids():
		all_known.append(String(SurvivalCastingStones.spell_of(id)))
	check(SurvivalCastingStones.offers(7, 2, "scribe", "s2_scribe", all_known).is_empty(), "scribe has no fallback when all 15 are known")
	# known_spells: herói + grupo ativo; skills/spells; aliases; reserva não conta.
	SurvivalState.reset()
	var member := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	member["skills"] = ["pixie_dust"]
	member["spells"] = ["refuah"]
	SurvivalState.patch({"skills": ["ignoma"], "party": [member],
		"reserve": [{"skills": ["seti"], "spells": ["raam"]}]})
	var seen2 := SurvivalCastingStones.known_spells(SurvivalState.data())
	check(seen2.has("ignoma"), "known_spells includes the hero skill")
	check(seen2.has("seshen"), "known_spells normalizes PIXIE DUST -> Seshen")
	check(seen2.has("refuah"), "known_spells includes an active ally spell")
	check(not seen2.has("seti") and not seen2.has("raam"), "known_spells ignores reserve knowledge")


# ------------------------------------------------------------------ transações

func _test_stonekeeper() -> void:
	SurvivalState.reset()
	var seed := _find_kind_seed("stonekeeper")
	check(seed > 0, "stonekeeper seed")
	if seed <= 0: return
	SurvivalState.patch({"seed": seed, "macca": 1000})
	var enc := SurvivalCastingStones.encounter_id(1, "stonekeeper")
	var rec := SurvivalState.ensure_stone_encounter(enc, "stonekeeper")
	check((rec.offers as Array).size() == 4, "stonekeeper opens 4 offers")
	var sid := String(rec.offers[0])
	var price := SurvivalCastingStones.price(sid)
	var macca := int(SurvivalState.data().macca)
	check(SurvivalState.buy_stone(enc, sid).ok, "buy 1")
	check(SurvivalState.buy_stone(enc, sid).ok, "buy 2")
	check(SurvivalState.buy_stone(enc, sid).ok, "buy 3")
	check(not SurvivalState.buy_stone(enc, sid).ok, "4th of the same type fails")
	check(int(SurvivalState.data().get(sid, 0)) == 3, "3 units owned")
	check(int(SurvivalState.data().macca) == macca - price * 3, "Macca deducted exactly 3x price")
	check(int((SurvivalState.stone_record(enc).sold as Dictionary).get(sid, 0)) == 3, "sold counter 3")
	# Reload não renova.
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file(), "reload after purchases")
	check(not SurvivalState.buy_stone(enc, sid).ok, "sold counter survives reload")
	# Teto global 99: um tipo ainda não esgotado no NPC não pode passar de 99.
	var sid2 := String(rec.offers[1])
	var stock2: Dictionary = {}
	stock2[sid2] = 99
	SurvivalState.patch(stock2)
	check(not SurvivalState.buy_stone(enc, sid2).ok, "cannot exceed the global 99 cap")
	# Preço especial não usa inflação/desconto.
	check(SurvivalCastingStones.price(sid) == 40 + 2 * int(SkillBook.def(SurvivalCastingStones.spell_of(sid)).en), "price is base 40 + 2 EN")
	SurvivalState.clear()


func _test_engraver() -> void:
	SurvivalState.reset()
	var seed := _find_kind_seed("engraver")
	check(seed > 0, "engraver seed")
	if seed <= 0: return
	SurvivalState.patch({"seed": seed, "casting_stone_ignoma": 3, "casting_stone_mend": 1})
	var enc := SurvivalCastingStones.encounter_id(1, "engraver")
	var rec := SurvivalState.ensure_stone_encounter(enc, "engraver")
	check((rec.offers as Array).size() == 3, "engraver opens 3 offers")
	var out := String(rec.offers[0])
	if out == "casting_stone_ignoma":
		out = String(rec.offers[1])
	var res := SurvivalState.trade_stones(enc, "casting_stone_ignoma", "casting_stone_ignoma", out)
	check(res.ok, "trade two equal stones")
	check(int(SurvivalState.data().casting_stone_ignoma) == 1, "two ignoma debited")
	check(int(SurvivalState.data().get(out, 0)) == 1, "one output credited")
	check(not SurvivalState.trade_stones(enc, "casting_stone_mend", "casting_stone_ignoma", out).ok, "one trade per encounter")
	# Cancelamento (estado de troca vazio) mantém o inventário.
	SurvivalState.patch({"stone_encounters": {}})
	var rec2 := SurvivalState.ensure_stone_encounter(enc, "engraver")
	var out2 := String(rec2.offers[1])
	SurvivalState.patch({"casting_stone_hema": 2, "casting_stone_ignoma": 1})
	var before := int(SurvivalState.data().casting_stone_hema)
	var res2 := SurvivalState.trade_stones(enc, "casting_stone_hema", "casting_stone_ignoma", out2)
	check(res2.ok, "trade different stones")
	check(int(SurvivalState.data().casting_stone_hema) == before - 1, "first input debited")
	# Capacidade líquida: output no teto e insumo diferente -> falha atômica.
	SurvivalState.patch({"stone_encounters": {}})
	var rec3 := SurvivalState.ensure_stone_encounter(enc, "engraver")
	var out3 := String(rec3.offers[2])
	SurvivalState.patch({"casting_stone_hema": 1, "casting_stone_mend": 1, out3: 99})
	var res3 := SurvivalState.trade_stones(enc, "casting_stone_hema", "casting_stone_mend", out3)
	check(not res3.ok, "trade refuses when output is at 99")
	check(int(SurvivalState.data().casting_stone_hema) == 1 and int(SurvivalState.data().casting_stone_mend) == 1, "failed trade changes nothing")
	SurvivalState.clear()


func _test_magus() -> void:
	SurvivalState.reset()
	var seed := _find_kind_seed("magus")
	check(seed > 0, "magus seed")
	if seed <= 0: return
	SurvivalState.patch({"seed": seed})
	var enc := SurvivalCastingStones.encounter_id(1, "magus")
	var rec := SurvivalState.ensure_stone_encounter(enc, "magus")
	check((rec.offers as Array).size() == 3, "magus opens 3 offers")
	check(not bool(rec.reward_pending), "magus starts without a reward")
	var sid := String(rec.offers[0])
	check(not SurvivalState.claim_stone_reward(enc, sid).ok, "cannot claim before winning")
	SurvivalState.patch_stone_record(enc, {"duel_done": true, "duel_won": true, "reward_pending": true})
	var res := SurvivalState.claim_stone_reward(enc, sid)
	check(res.ok, "magus reward claimed after a win")
	check(int(SurvivalState.data().get(sid, 0)) == 2, "magus gives exactly 2")
	check(not SurvivalState.claim_stone_reward(enc, sid).ok, "magus reward cannot be claimed twice")
	check(bool(SurvivalState.stone_record(enc).done), "magus encounter done after claim")
	# Derrota: nenhuma pedra.
	SurvivalState.patch({"stone_encounters": {}})
	var rec2 := SurvivalState.ensure_stone_encounter(enc, "magus")
	SurvivalState.patch_stone_record(enc, {"duel_done": true, "duel_won": false, "done": true})
	check(not SurvivalState.claim_stone_reward(enc, String(rec2.offers[0])).ok, "defeat gives no stones")
	# Capacidade: 99 + 2 falha e mantém pending.
	SurvivalState.patch({"stone_encounters": {}})
	var rec3 := SurvivalState.ensure_stone_encounter(enc, "magus")
	var sid3 := String(rec3.offers[0])
	SurvivalState.patch({sid3: 98})
	SurvivalState.patch_stone_record(enc, {"duel_done": true, "duel_won": true, "reward_pending": true})
	check(not SurvivalState.claim_stone_reward(enc, sid3).ok, "magus reward refuses to exceed 99")
	check(bool(SurvivalState.stone_record(enc).reward_pending), "pending reward stays after a full-bag refusal")
	SurvivalState.clear()


func _test_scribe() -> void:
	SurvivalState.reset()
	var seed := _find_kind_seed("scribe")
	check(seed > 0, "scribe seed")
	if seed <= 0: return
	SurvivalState.patch({"seed": seed})
	var enc := SurvivalCastingStones.encounter_id(1, "scribe")
	var rec := SurvivalState.ensure_stone_encounter(enc, "scribe")
	check((rec.offers as Array).size() == 3, "scribe opens 3 offers")
	var sid := String(rec.offers[0])
	check(SurvivalState.claim_stone_gift(enc, sid).ok, "scribe gift claimed")
	check(int(SurvivalState.data().get(sid, 0)) == 1, "scribe gives exactly 1")
	check(not SurvivalState.claim_stone_gift(enc, sid).ok, "scribe gift cannot be claimed twice")
	check(bool(SurvivalState.stone_record(enc).done), "scribe encounter done after gift")
	# Oferta persistida não muda ao reabrir/reload.
	SurvivalState.patch({"stone_encounters": {}})
	var rec2 := SurvivalState.ensure_stone_encounter(enc, "scribe")
	var offers_before := (rec2.offers as Array).duplicate()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file(), "reload after scribe offer")
	check(JSON.stringify(SurvivalState.stone_record(enc).offers) == JSON.stringify(offers_before), "scribe offers survive reload")
	SurvivalState.clear()


# ------------------------------------------------------------------ campo

func _test_field_heals() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"casting_stone_mend": 1, "casting_stone_refuah": 1,
		"fallen_hp": 50, "fallen_en": 10, "macca": 0})
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 30:
		await process_frame
	# O mundo sincroniza o herói ao abrir; o alvo ferido é definido depois.
	SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp() - 30, "fallen_en": 10})
	# A bolsa do mapa lista as duas pedras de cura e usa o mesmo resolvedor.
	var bag_rows: Array[Dictionary] = w.menu_rows()
	var bag_ids: Array[String] = []
	for row: Dictionary in bag_rows:
		bag_ids.append(String(row.get("id", "")))
	check(bag_ids.has("casting_stone_mend") and bag_ids.has("casting_stone_refuah"), "map bag lists MEND/Refuah stones")
	SurvivalState.patch({"fallen_hp": SurvivalState.fallen_max_hp() - 30})
	var bag_msg: String = w.use_item_on_map("casting_stone_mend", "")
	check(bag_msg.contains("+20 HP"), "map-bag MEND uses the field-heal path (%s)" % bag_msg)
	SurvivalState.patch({"casting_stone_mend": 1, "fallen_hp": SurvivalState.fallen_max_hp() - 30})
	var mend_def: Dictionary = w.FIELD_HEAL_DEFS["mend"]
	var refuah_def: Dictionary = w.FIELD_HEAL_DEFS["refuah"]
	var mend_entry := {"caster_uid": "", "caster_name": "STONE", "spell": "mend",
		"stone": "casting_stone_mend", "def": mend_def}
	var refuah_entry := {"caster_uid": "", "caster_name": "STONE", "spell": "refuah",
		"stone": "casting_stone_refuah", "def": refuah_def}
	var hp0 := int(SurvivalState.data().fallen_hp)
	var en0 := int(SurvivalState.data().fallen_en)
	var out: String = w.cast_field_heal(mend_entry, "")
	check(out.contains("+20 HP"), "MEND stone heals 20 on the map (%s)" % out)
	check(int(SurvivalState.data().fallen_hp) == mini(SurvivalState.fallen_max_hp(), hp0 + 20), "MEND HP clamped")
	check(int(SurvivalState.data().fallen_en) == en0, "MEND stone spends no EN")
	check(int(SurvivalState.data().casting_stone_mend) == 0, "MEND stone consumed")
	var full: String = w.cast_field_heal(mend_entry, "")
	check(full.contains("No MEND in the bag") or full.contains("full HP"), "MEND without stock is refused")
	# Refuah em aliado vivo/ferido.
	var m := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	m["stats"]["max_hp"] = 100
	m["hp"] = 10
	SurvivalState.patch({"party": [m], "fallen_hp": 20})
	var tm := SurvivalState.find_member("m1")
	var mh0 := SurvivalState.member_hp(tm)
	var out2: String = w.cast_field_heal(refuah_entry, "m1")
	check(out2.contains("+25 HP"), "Refuah stone heals 25 on the map (%s)" % out2)
	check(SurvivalState.member_hp(SurvivalState.find_member("m1")) == mini(SurvivalState.member_max_hp(m), mh0 + 25), "Refuah HP clamped")
	check(int(SurvivalState.data().casting_stone_refuah) == 0, "Refuah stone consumed")
	# Alvo cheio/caído não consome.
	SurvivalState.patch({"casting_stone_refuah": 1, "fallen_hp": SurvivalState.fallen_max_hp()})
	var full_out: String = w.cast_field_heal(refuah_entry, "")
	check(full_out.contains("full HP"), "field heal refuses a full target")
	check(int(SurvivalState.data().casting_stone_refuah) == 1, "full target keeps the stone")
	var down := m.duplicate(true)
	down["down"] = true
	down["hp"] = 0
	SurvivalState.patch({"party": [down]})
	var down_out: String = w.cast_field_heal(refuah_entry, "m1")
	check(down_out.contains("DOWN"), "field heal refuses a downed target")
	check(int(SurvivalState.data().casting_stone_refuah) == 1, "downed target keeps the stone")
	# As outras 13 pedras não são usáveis no mapa.
	for id in SurvivalCastingStones.all_ids():
		if SurvivalCastingStones.is_usable_on_map(id):
			continue
		var msg: String = w.use_item_on_map(id, "")
		check(msg.contains("battle"), "%s is battle-only on the map" % id)
	w.queue_free()
	await process_frame
	SurvivalState.clear()


# ------------------------------------------------------------------ UI dos NPCs

func _select_event_option(opts: Array[Dictionary], wanted_id: String) -> bool:
	for i in opts.size():
		if String(opts[i].id) == wanted_id:
			w.event_index = i
			return true
	return false


func _test_npc_ui() -> void:
	SurvivalState.reset()
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 30:
		await process_frame
	SurvivalState.patch({"macca": 1000})
	# Stonekeeper: a compra passa pela barra real do evento.
	var seed_k := _find_kind_seed("stonekeeper")
	SurvivalState.patch({"seed": seed_k})
	var enc_k := SurvivalCastingStones.encounter_id(1, "stonekeeper")
	var rec_k := SurvivalState.ensure_stone_encounter(enc_k, "stonekeeper")
	var npc_k := {"id": enc_k, "kind": "stonekeeper", "name": "THE STONEKEEPER", "pages": [""]}
	w.active_event = npc_k
	w.event_open = true
	w.event_index = 0
	var opts_k: Array[Dictionary] = w.event_options()
	check(opts_k.size() == 5, "Stonekeeper UI shows 4 offers + LEAVE")
	var sid_k := String(rec_k.offers[0])
	check(_select_event_option(opts_k, "stone:buy:" + sid_k), "Stonekeeper buy option exists")
	for opt: Dictionary in opts_k:
		if String(opt.id).begins_with("stone:buy:"):
			var shown := String(opt.get("info", ""))
			check(shown.contains("1 ACT") and shown.contains("|"),
				"Stonekeeper offer shows the effect, single target and 1 ACT")
			check(not shown.contains(SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(
				String(opt.id).get_slice(":", 2)))), "Stonekeeper offer does not repeat the spell name")
	var before_k := int(SurvivalState.data().get(sid_k, 0))
	w.confirm_event()
	check(int(SurvivalState.data().get(sid_k, 0)) == before_k + 1, "Stonekeeper UI buy increments the stone")
	check(w.event_open, "buying does not close the Stonekeeper")
	# Engraver: três etapas + confirmação.
	var seed_e := _find_kind_seed("engraver")
	SurvivalState.patch({"seed": seed_e, "casting_stone_ignoma": 2, "casting_stone_mend": 1})
	var enc_e := SurvivalCastingStones.encounter_id(1, "engraver")
	var rec_e := SurvivalState.ensure_stone_encounter(enc_e, "engraver")
	w.active_event = {"id": enc_e, "kind": "engraver", "name": "THE ENGRAVER", "pages": [""]}
	w.event_open = true
	w.event_index = 0
	var opts_e: Array[Dictionary] = w.event_options()
	check(opts_e.size() == 4, "Engraver UI shows 3 outputs + LEAVE")
	var out_e := String(rec_e.offers[0])
	check(_select_event_option(opts_e, "stone:output:" + out_e), "Engraver output option exists")
	w.confirm_event()
	check(String(SurvivalState.stone_record(enc_e).trade.get("stage", "")) == "first", "Engraver advances to first input")
	var opts_first: Array[Dictionary] = w.event_options()
	check(_select_event_option(opts_first, "stone:first:casting_stone_ignoma"), "Engraver first input option exists")
	w.confirm_event()
	check(String(SurvivalState.stone_record(enc_e).trade.get("stage", "")) == "second", "Engraver advances to second input")
	var opts_second: Array[Dictionary] = w.event_options()
	check(_select_event_option(opts_second, "stone:second:casting_stone_mend"), "Engraver second input option exists")
	w.confirm_event()
	check(String(SurvivalState.stone_record(enc_e).trade.get("stage", "")) == "confirm", "Engraver advances to confirm")
	var opts_confirm: Array[Dictionary] = w.event_options()
	check(_select_event_option(opts_confirm, "stone:confirm"), "Engraver confirm option exists")
	w.confirm_event()
	check(not w.event_open, "Engraver closes after the one trade")
	check(bool(SurvivalState.stone_record(enc_e).traded), "Engraver transaction persisted")
	check(int(SurvivalState.data().casting_stone_ignoma) == 1 and int(SurvivalState.data().casting_stone_mend) == 0, "Engraver UI debited two inputs")
	# Scribe: uma escolha, entrega única.
	var seed_s := _find_kind_seed("scribe")
	SurvivalState.patch({"seed": seed_s})
	var enc_s := SurvivalCastingStones.encounter_id(1, "scribe")
	var rec_s := SurvivalState.ensure_stone_encounter(enc_s, "scribe")
	w.active_event = {"id": enc_s, "kind": "scribe", "name": "THE FORSAKEN SCRIBE", "pages": [""]}
	w.event_open = true
	w.event_index = 0
	var opts_s: Array[Dictionary] = w.event_options()
	check(_select_event_option(opts_s, "stone:gift:" + String(rec_s.offers[0])), "Scribe gift option exists")
	w.confirm_event()
	check(not w.event_open and bool(SurvivalState.stone_record(enc_s).claimed), "Scribe UI delivers the one gift")
	# Textos aprovados pelo criador (2026-12-05).
	check(SurvivalCastingStones.npc_text("stonekeeper") == "Stones remember the words cut into them. Three of each. Pay, and they are yours.", "Stonekeeper text approved")
	check(SurvivalCastingStones.npc_text("engraver") == "Two stones for one. Any two. I cut the old word into the new shell.", "Engraver text approved")
	check(SurvivalCastingStones.npc_text("magus") == "I have no name left to lose. Beat me and take two stones. Lose and walk away empty.", "Magus text approved")
	check(SurvivalCastingStones.npc_text("scribe") == "I carve for those who cannot pray. Take one you do not know, and forget my name.", "Scribe text approved")
	# Scribe sem magia desconhecida: sem prêmio substituto, sem opção morta; só LEAVE.
	check(w._stone_scribe_options({"offers": []}).is_empty(), "Scribe with no unknown stone has no gift option")
	check(w._stone_intro("scribe", {"offers": []}) == "You already know every stone I carry.", "Scribe no-stone line approved")
	# Magus: vitória pendente mostra os 3 claims; a escolha entrega 2.
	var seed_m := _find_kind_seed("magus")
	SurvivalState.patch({"seed": seed_m})
	var enc_m := SurvivalCastingStones.encounter_id(1, "magus")
	var rec_m := SurvivalState.ensure_stone_encounter(enc_m, "magus")
	SurvivalState.patch_stone_record(enc_m, {"duel_done": true, "duel_won": true, "reward_pending": true})
	w.active_event = {"id": enc_m, "kind": "magus", "name": "THE NAMELESS MAGUS", "pages": [""]}
	w.event_open = true
	w.event_index = 0
	var opts_m: Array[Dictionary] = w.event_options()
	check(_select_event_option(opts_m, "stone:claim:" + String(rec_m.offers[0])), "Magus claim option exists")
	w.confirm_event()
	check(not w.event_open and bool(SurvivalState.stone_record(enc_m).claimed), "Magus UI claims the reward")
	check(int(SurvivalState.data().get(String(rec_m.offers[0]), 0)) == 2, "Magus UI gives 2 units")
	w.queue_free()
	await process_frame
	SurvivalState.clear()


func _test_magus_duel() -> void:
	await _new_battle()
	var seed := _find_kind_seed("magus")
	SurvivalState.patch({"seed": seed})
	var enc := SurvivalCastingStones.encounter_id(1, "magus")
	SurvivalState.ensure_stone_encounter(enc, "magus")
	var recruits_before: Array = (SurvivalState.data().get("recruits_done", []) as Array).duplicate()
	var snap := {"fallen_hp": 40, "fallen_en": 5, "party": [], "continues": 3, "gains": {}, "hero_souls": []}
	SurvivalState.patch({"duel": {"encounter": enc, "candidate": "human_s1_cantor",
		"stone_encounter": enc, "purpose": "stone", "label": "NAMELESS MAGUS", "snapshot": snap}})
	b._finish_duel(true)
	check(bool(SurvivalState.stone_record(enc).reward_pending), "Magus win opens the stone reward")
	check(not bool(SurvivalState.stone_record(enc).done), "Magus win does not silently finish the encounter")
	check((SurvivalState.data().get("recruits_done", []) as Array) == recruits_before, "Magus duel does not add a recruit")
	check((SurvivalState.data().get("duel", {}) as Dictionary).is_empty(), "Magus duel state is cleared")
	# Derrota: encontro encerrado, nenhuma pedra.
	SurvivalState.patch({"stone_encounters": {}})
	var enc2 := enc
	var rec2 := SurvivalState.ensure_stone_encounter(enc2, "magus")
	SurvivalState.patch({"duel": {"encounter": enc2, "candidate": "human_s1_cantor",
		"stone_encounter": enc2, "purpose": "stone", "label": "NAMELESS MAGUS", "snapshot": snap}})
	b._finish_duel(false)
	check(bool(SurvivalState.stone_record(enc2).done), "Magus loss closes the encounter")
	check(not bool(SurvivalState.stone_record(enc2).reward_pending), "Magus loss gives no reward")
	check(int(SurvivalState.data().get(String(rec2.offers[0]), 0)) == 0, "Magus loss gives no stone")
	b.queue_free()
	await process_frame
	SurvivalState.clear()


func _test_stone_vfx_starts_at_impact() -> void:
	await _new_battle()
	SkillBook.set_stone_cast(true)
	var s1: float = b.grotesque_fx.play_ignoma(hero, foes[0])
	check(b.grotesque_fx.time - s1 >= 0.60, "IGNOMA VFX starts at the impact, not at the caster travel")
	var seti_hit: float = b.egyptian_fx.hit_age(&"seti")
	var s2: float = b.egyptian_fx.play_anpu_prayer(&"seti", hero, foes[0])
	check(b.egyptian_fx.time - s2 >= seti_hit - 0.01, "Seti VFX starts at the impact")
	var kha_hit: float = b.egyptian_fx.hit_age(&"kha_heka")
	var s3: float = b.egyptian_fx.play_kha_heka(hero, foes[0])
	check(b.egyptian_fx.time - s3 >= kha_hit - 0.01, "Kha Heka VFX starts at the impact")
	SkillBook.set_stone_cast(false)
	b.grotesque_fx.clear_all()
	b.egyptian_fx.clear_all()
	b.queue_free()
	await process_frame
	SurvivalState.clear()


# ------------------------------------------------------------------ upgrades D-218

func _test_upgrades_use_base() -> void:
	await _new_battle()
	var upgrades := {"ignoma": {"power": 5, "en": 3, "act": 1}}
	SurvivalState.patch({"skill_upgrades": upgrades})
	SkillBook.set_survival_upgrades(upgrades)
	var up := SkillBook.def(&"ignoma")
	check(int(up.acts) == 1 and int(up.power) == 15 and int(up.en) == 2, "D-218 upgrades apply to the learned spell")
	check(SurvivalCastingStones.act_cost("casting_stone_ignoma") == 1, "stone always costs 1 ACT")
	check(SurvivalCastingStones.price("casting_stone_ignoma") == 50, "stone price uses base EN 5, not upgraded 2")
	_reset_units()
	SurvivalState.patch({"casting_stone_ignoma": 1})
	var target := foes[0]
	var hp0 := target.current_hp
	var ok_stone := await _cast_stone("casting_stone_ignoma", hero, target)
	check(ok_stone, "stone cast with personal upgrades active")
	check(hero.acts_available == 3, "stone paid exactly 1 ACT")
	check(not SkillBook.is_stone_cast(), "stone cast mode is cleared after resolution")
	var stone_damage := hp0 - target.current_hp
	# Magia aprendida sem upgrade: mesma base da pedra.
	SkillBook.set_survival_upgrades({})
	_reset_units()
	target = foes[0]
	hp0 = target.current_hp
	if not hero.skills.has("ignoma"):
		hero.skills.append("ignoma")
	var ok_base := await _cast_learned(&"ignoma", hero, target)
	check(ok_base, "base learned IGNOMA resolves")
	var base_damage := hp0 - target.current_hp
	check(stone_damage == base_damage, "stone matches base IGNOMA, not the upgraded spell (%d vs %d)" % [stone_damage, base_damage])
	# Magia aprendida COM upgrade continua recebendo o bônus e o ACT reduzido.
	SkillBook.set_survival_upgrades(upgrades)
	_reset_units()
	target = foes[0]
	hp0 = target.current_hp
	var ok_up := await _cast_learned(&"ignoma", hero, target)
	check(ok_up, "upgraded learned IGNOMA resolves")
	check(hp0 - target.current_hp > base_damage, "learned spell still benefits from the D-218 power upgrade")
	check(hero.acts_available == 3, "learned spell still uses the upgraded 1 ACT")
	SkillBook.clear_survival_upgrades()
	SurvivalState.patch({"skill_upgrades": {}})
	b.queue_free()
	await process_frame
	SurvivalState.clear()


# ------------------------------------------------------------------ VFX por alvo

func _test_vfx_targets() -> void:
	await _new_battle()
	check(b.casting_stone_fx != null, "CastingStoneFX layer exists in the real battle HUD")
	b.casting_stone_variant = "A"
	var cases := [
		["enemy single", hero, foes[0], "casting_stone_ignoma"],
		["ally single", hero, ally, "casting_stone_refuah"],
		["self", hero, hero, "casting_stone_mend"],
		["enemy (Thunder Call)", hero, foes[0], "casting_stone_thunder_call"],
		["ally (Magen)", hero, ally, "casting_stone_magen"],
	]
	for c in cases:
		await b._present_casting_stone(c[1], &"ignoma", c[2], c[3])
		if c[0] == "enemy single":
			check(bool(b.casting_stone_fx._active), "stone tail remains after contact")
			check(b.casting_stone_fx._t >= b.casting_stone_fx._contact_at - 0.02, "stone returns to the original VFX at contact")
			check(b.casting_stone_fx._t < b.casting_stone_fx._duration, "stone does not wait for the whole shatter tail")
		# O play retorna no contato; o estilhaço termina por baixo do VFX original.
		await create_timer(0.35).timeout
		check(not bool(b.casting_stone_fx._active), "VFX %s cleaned up" % c[0])
		check(not bool(b.casting_stone_fx.visible), "VFX %s hidden after cleanup" % c[0])
	b.casting_stone_variant = "NONE"
	b.queue_free()
	await process_frame
	SurvivalState.clear()


# ------------------------------------------------------------------ combate

func _new_battle() -> void:
	SurvivalState.reset()
	var yoch := SurvivalAllies.yoch_member("m1")
	yoch["pp"] = 9
	SurvivalState.patch({
		"seed": 1, "encounter_id": "beelzebub", "encounter_instance": "beelzebub",
		"party": [yoch],
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40},
	})
	BattleUnit.damage_multiplier = 1.0
	b = StoneBattle.new()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 30:
		await process_frame
	b.casting_stone_variant = "NONE"
	hero = b._fallen
	ally = b._ally
	foes.clear()
	for u: BattleUnit in b.state.units:
		if not u.is_player:
			foes.append(u)


func _reset_units() -> void:
	for u in [hero, ally] + foes:
		if u == null: continue
		u.stats.max_hp = 900
		u.current_hp = 900
		u.stats.max_en = 120
		u.current_en = 120
		u.current_pp = 9
		u.current_sp = 100
		u.stats.es_bearer = false
		u.current_es = 0
		u.es_broken = true
		u.es_vulnerable = false
		u.acts_available = 4
		u.stored_acts = 0
		u.turn_open_acts = 4
		u.turn_acted = false
		u.statuses.clear()
		u.atk_stages.clear()
		u.mak_stages.clear()
		u.def_stages.clear()
		u.def_round_stages.clear()
		u.mef_stages.clear()
		u.agi_buffs.clear()
		u.sp_buffs.clear()
		u.bleeds.clear()
		u.burns.clear()
		u.venom_stacks = 0
		u.venom_grace = false
		u.venom_clouds.clear()
		u.haganah = {}
		u.mends.clear()
		u.regen_rounds = 0
		u.paralyzed_acts = 0
		u.trapped_actions = 0
		u.weaken_mef_penalty = 0
		u.weaken_mak_penalty = 0
		u.seshen_magi_penalty = 0
		u.sun_mark_hits = 0
		u.passive_stance = false
		u.sturdy_def_bonus = 0
		u.sturdy_zahav = false
		u.slow_ends_round = false
		u.tzaraat = false
		u.last_damage_dealt = 0
		u.skill_last_round.clear()
	hero.stats.atk = 15
	hero.stats.mak = 20
	hero.stats.defense = 10
	hero.stats.mef = 15
	b.run_rng.seed = 12345
	b.rng.seed = 12345
	b.presentation_calls = 0
	b.hp_at_presentation = -1
	b._hit_mods = {}
	b._second_target = null
	b._current_skill = &""
	b._player_interrupted = false


func _cast_stone(stone_id: String, user: BattleUnit, target: BattleUnit) -> bool:
	user.acts_available = 4
	user.turn_open_acts = 4
	user.turn_acted = false
	b.turn_owner = user
	b.hud.mode = "plan"
	b.scripted.clear()
	if target != null:
		b.scripted.append(target)
	var done := [false, false]
	var call := func() -> void:
		var ok: bool = await b._execute_command(user, "ITEM")
		done[0] = true
		done[1] = ok
	call.call()
	for _i in 900:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find(stone_id)
			if at >= 0: b.submit_item(at)
			else: b.cancel_item()
		elif b.hud != null and b.hud.mode == "target":
			var units: Array = b.target_units()
			var at: int = units.find(target)
			if at >= 0: b.submit_target(at)
			else: b.cancel_target()
		if done[0]: break
		await process_frame
	b.hud.mode = "busy"
	b._refresh_all()
	return bool(done[1])


func _plan_item(item_id: String, target: BattleUnit) -> Dictionary:
	b.hud.mode = "plan"
	b.scripted.clear()
	if target != null:
		b.scripted.append(target)
	var detail: Dictionary = {}
	var done := [false, false]
	var call := func() -> void:
		var ok: bool = await b._plan_choices(b.active_actor, "ITEM", detail, null)
		done[0] = true
		done[1] = ok
	call.call()
	for _i in 600:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find(item_id)
			if at >= 0:
				b.submit_item(at)
		elif b.hud != null and b.hud.mode == "target":
			var units: Array = b.target_units()
			var at: int = units.find(target)
			if at >= 0:
				b.submit_target(at)
		if done[0]: break
		await process_frame
	return detail if bool(done[1]) else {}


func _cast_learned(spell: StringName, user: BattleUnit, target: BattleUnit) -> bool:
	user.acts_available = 4
	user.turn_open_acts = 4
	user.turn_acted = false
	b.turn_owner = user
	b.hud.mode = "plan"
	if PrayerBook.SPELLS.has(spell):
		return await b._execute_command(user, "PRAY", false, false,
			{"pray": spell, "target": target, "extra": 0, "paid": 0, "owed": 0, "en_paid": false})
	return await b._execute_command(user, "FIGHT", false, false, {"skill": spell}, target)


func _status_signature(u: BattleUnit) -> String:
	var st: Array[String] = []
	for k in u.statuses.keys():
		st.append(String(k))
	st.sort()
	return JSON.stringify({
		"statuses": st, "burns": u.burns.size(), "bleeds": u.bleeds.size(),
		"venom": u.venom_stacks, "atk": u.atk_stages.size(), "mak": u.mak_stages.size(),
		"def": u.def_round_stages.size(), "mef": u.mef_stages.size(),
		"weaken_mef": u.weaken_mef_penalty, "weaken_mak": u.weaken_mak_penalty,
		"seshen": u.seshen_magi_penalty, "sun": u.sun_mark_hits, "sun_rounds": u.sun_mark_rounds,
		"clouds": u.venom_clouds.size(), "zohar": u.has_status(&"zohar"), "drowsy": u.is_drowsy(),
	})


func _test_single_target_effects() -> void:
	await _new_battle()
	# Thunder Call: uma pedra atinge só o inimigo escolhido, mesmo a magia sendo 3T.
	_reset_units()
	SurvivalState.patch({"casting_stone_thunder_call": 1})
	var hp := [foes[0].current_hp, foes[1].current_hp, foes[2].current_hp]
	var ok_thunder := await _cast_stone("casting_stone_thunder_call", hero, foes[0])
	check(ok_thunder, "Thunder Call stone resolves")
	check(foes[0].current_hp < hp[0], "Thunder Call stone hits the chosen enemy")
	check(foes[1].current_hp == hp[1] and foes[2].current_hp == hp[2],
		"Thunder Call stone does not hit the other enemies")
	# Metut iguep: nuvem só no alvo escolhido.
	_reset_units()
	SurvivalState.patch({"casting_stone_metut_iguep": 1})
	var ok_metut := await _cast_stone("casting_stone_metut_iguep", hero, foes[0])
	check(ok_metut, "Metut iguep stone resolves")
	check(foes[0].venom_clouds.size() == 1, "Metut cloud is on the chosen enemy")
	check(foes[1].venom_clouds.is_empty() and foes[2].venom_clouds.is_empty(),
		"Metut cloud is not on the other enemies")
	# Magen: estágio de DEF só no aliado escolhido.
	_reset_units()
	SurvivalState.patch({"casting_stone_magen": 1})
	var ok_magen := await _cast_stone("casting_stone_magen", hero, ally)
	check(ok_magen, "Magen stone resolves")
	check(ally.def_stages.size() == 1, "Magen gives DEF to the chosen ally")
	check(hero.def_stages.is_empty(), "Magen does not give DEF to the other ally")
	b.queue_free()
	await process_frame
	SurvivalState.clear()


func _test_battle_parity() -> void:
	await _new_battle()
	# Área original (Thunder Call, Metut, Magen) é testada no alvo único em
	# `_test_single_target_effects`; a paridade exata de área foi substituída pela regra do criador.
	var melee := ["ignoma", "weaken", "mark_of_sun", "seti", "hema", "seshen", "kha_heka", "mend"]
	for spell_name in melee:
		var sid := SurvivalCastingStones.id_for_spell(StringName(spell_name))
		check(not sid.is_empty(), "skill stone for %s" % spell_name)
		if sid.is_empty(): continue
		var spell := StringName(spell_name)
		var target: BattleUnit = hero if spell == &"mend" else foes[0]
		if spell in [&"thunder_call", &"metut_iguep"]:
			target = foes[0]
		_reset_units()
		if spell == &"mend":
			hero.current_hp = 800
		if spell == &"kha_heka":
			hero.current_en = 50
		SurvivalState.patch({sid: 1})
		hero.skills.erase(spell_name)
		var before_target_hp := target.current_hp
		var before_sig := _status_signature(target)
		var before_hero_sp := hero.current_sp
		var before_hero_en := hero.current_en
		var before_hero_pp := hero.current_pp
		var acts0 := hero.acts_available
		var ok_stone := await _cast_stone(sid, hero, target)
		check(ok_stone, "%s stone resolves" % spell_name)
		check(int(SurvivalState.data().get(sid, 0)) == 0, "%s stone consumed" % spell_name)
		check(hero.acts_available == acts0 - SurvivalCastingStones.act_cost(sid), "%s stone paid real ACT" % spell_name)
		check(hero.current_sp >= before_hero_sp, "%s stone paid no SP (may keep normal gains)" % spell_name)
		check(hero.current_pp == before_hero_pp, "%s stone paid no PP" % spell_name)
		if spell in [&"mend", &"seshen", &"seti", &"hema"]:
			check(hero.current_en >= before_hero_en, "%s stone paid no EN" % spell_name)
		if spell == &"kha_heka":
			check(hero.current_en > before_hero_en, "Kha Heka stone keeps the EN steal")
		if spell == &"ignoma":
			check(b.presentation_calls == 1, "launch presentation called exactly once")
			check(b.hp_at_presentation == before_target_hp, "launch presentation happens before the original damage")
		var stone_delta := target.current_hp - before_target_hp
		var stone_sig := _status_signature(target)
		# Magia aprendida: mesmas unidades, mesmo RNG, mesmos alvos; recursos pagos normalmente.
		_reset_units()
		if spell == &"mend":
			hero.current_hp = 800
		SurvivalState.patch({sid: 0})
		if not hero.skills.has(spell_name):
			hero.skills.append(spell_name)
		var ok_learned := await _cast_learned(spell, hero, target)
		check(ok_learned, "%s learned cast resolves" % spell_name)
		var learned_delta := target.current_hp - before_target_hp
		var learned_sig := _status_signature(target)
		check(stone_delta == learned_delta, "%s parity HP delta (%d vs %d)" % [spell_name, stone_delta, learned_delta])
		check(stone_sig == learned_sig, "%s parity status/effect" % spell_name)
		match spell:
			&"mend":
				check(stone_delta == 8, "MEND stone heals 8 in battle (got %d)" % stone_delta)
			&"mark_of_sun":
				check(target.sun_mark_hits == 3, "Mark of Sun applies 3 hits")
			&"weaken":
				check(target.weaken_mef_penalty > 0, "Weaken lowers MEF")
			&"seshen":
				check(target.is_drowsy() and target.seshen_magi_penalty == 10, "Seshen applies DROWSY and -10")
			&"metut_iguep":
				check(target.venom_clouds.size() == 1, "Metut applies one venom cloud clock")
	# Preces: Yoch usa a pedra e a prece aprendida.
	for spell_name in ["refuah", "raam", "zohar", "mishpat"]:
		var sid := SurvivalCastingStones.id_for_spell(StringName(spell_name))
		var spell := StringName(spell_name)
		var target: BattleUnit = hero if spell in [&"refuah", &"zohar"] else (ally if spell == &"magen" else foes[0])
		_reset_units()
		SurvivalState.patch({sid: 1})
		var known_spells: Array = (ally.get_meta("spells", []) as Array).duplicate()
		known_spells.erase(spell_name)
		ally.set_meta("spells", known_spells)
		ally.current_pp = 9
		if spell == &"refuah":
			hero.current_hp = 800
		if spell == &"mishpat":
			foes[0].last_damage_dealt = 17
		var before_target_hp := target.current_hp
		var before_sig := _status_signature(target)
		var before_pp := ally.current_pp
		var before_ally_def := ally.def_stages.size()
		var acts0 := ally.acts_available
		var ok_stone := await _cast_stone(sid, ally, target)
		check(ok_stone, "%s prayer stone resolves" % spell_name)
		check(int(SurvivalState.data().get(sid, 0)) == 0, "%s prayer stone consumed" % spell_name)
		check(ally.current_pp == before_pp, "%s prayer stone paid no PP" % spell_name)
		check(ally.acts_available == acts0 - SurvivalCastingStones.act_cost(sid), "%s prayer stone paid real ACT" % spell_name)
		var stone_delta := target.current_hp - before_target_hp
		var stone_sig := _status_signature(target)
		var stone_ally_def := ally.def_stages.size()
		_reset_units()
		SurvivalState.patch({sid: 0})
		var learned_spells: Array = (ally.get_meta("spells", []) as Array).duplicate()
		if not learned_spells.has(spell_name):
			learned_spells.append(spell_name)
		ally.set_meta("spells", learned_spells)
		ally.current_pp = 9
		if spell == &"refuah":
			hero.current_hp = 800
		if spell == &"mishpat":
			foes[0].last_damage_dealt = 17
		var ok_learned := await _cast_learned(spell, ally, target)
		check(ok_learned, "%s learned prayer resolves" % spell_name)
		check(target.current_hp - before_target_hp == stone_delta, "%s prayer parity HP delta" % spell_name)
		check(_status_signature(target) == stone_sig, "%s prayer parity status/effect" % spell_name)
		check(ally.current_pp <= before_pp, "%s learned prayer pays PP; stone never does" % spell_name)
		match spell:
			&"refuah":
				check(stone_delta == 20, "Refuah stone heals 20 in battle (got %d)" % stone_delta)
			&"mishpat":
				check(-stone_delta == 32, "Mishpat uses last damage 17 + 15 (got %d)" % stone_delta)
			&"zohar":
				check(target.has_status(&"zohar"), "Zohar stone applies the POINT status")
			&"magen":
				check(ally.def_stages.size() == stone_ally_def, "Magen applies the same one stage per ally")
				check(ally.def_stages.size() == 1, "Magen applies one stage, not a stack")
	b.queue_free()
	await process_frame
	SurvivalState.clear()


# ------------------------------------------------------------------ fila / silence

func _test_plan_flow() -> void:
	await _new_battle()
	# Tooltip real do menu ITEM: só o efeito; o nome já está na linha da pedra.
	b.item_ids = ["casting_stone_mend"]
	var tooltip := b.item_info(0)
	check(tooltip.begins_with("Restores"), "ITEM tooltip starts with the effect")
	check(not tooltip.contains("Stone") and not tooltip.contains("MEND"),
		"ITEM tooltip does not repeat the stone or spell name")
	check(tooltip.contains("1 ACT") and tooltip.contains("Self"), "ITEM tooltip states 1 ACT and the single target")
	_reset_units()
	b._planned.clear()
	b._planned_skills.clear()
	b._planned_targets.clear()
	SurvivalState.patch({"casting_stone_mark_of_sun": 1, "casting_stone_ignoma": 2})
	b.active_actor = hero
	# Toda pedra custa 1 ACT: Mark of Sun entra com 1 e reserva 1.
	hero.acts_available = 1
	hero.turn_open_acts = 1
	var mark := await _plan_item("casting_stone_mark_of_sun", foes[0])
	check(not mark.is_empty() and String(mark.get("stone", "")) == "casting_stone_mark_of_sun", "Mark of Sun enters the real plan")
	check(int(b._entry_cost(mark)) == 1, "Mark of Sun queue entry costs 1 ACT")
	b._planned.append(0)
	b._planned_skills.append(mark)
	b._planned_targets.append(null)
	check(b._planned_cost() == 1, "Mark of Sun reserves 1 ACT")
	check(b._item_free("casting_stone_mark_of_sun") == 0, "Mark of Sun reserves its only unit")
	# Sem ACT livre, uma segunda pedra não entra mesmo com unidade na bolsa.
	var rejected := await _plan_item("casting_stone_ignoma", foes[1])
	check(rejected.is_empty(), "a second stone is rejected with 0 free ACT")
	# UNDO devolve o ACT reservado sem consumir a pedra.
	b._planned.remove_at(b._planned.size() - 1)
	b._planned_skills.remove_at(b._planned_skills.size() - 1)
	b._planned_targets.remove_at(b._planned_targets.size() - 1)
	check(b._planned_cost() == 0, "UNDO returns the Mark of Sun ACT")
	check(int(SurvivalState.data().casting_stone_mark_of_sun) == 1, "UNDO does not consume the stone")
	# Duas IGNOMA: 2 ACT e duas unidades; a terceira não existe.
	hero.acts_available = 2
	hero.turn_open_acts = 2
	var first := await _plan_item("casting_stone_ignoma", foes[0])
	b._planned.append(0); b._planned_skills.append(first); b._planned_targets.append(null)
	var second := await _plan_item("casting_stone_ignoma", foes[1])
	check(not first.is_empty() and not second.is_empty(), "two IGNOMA enter the real plan")
	b._planned.append(0); b._planned_skills.append(second); b._planned_targets.append(null)
	check(b._planned_cost() == 2, "two IGNOMA reserve 2 ACT")
	check(b._item_free("casting_stone_ignoma") == 0, "two IGNOMA reserve both units")
	check(b._entry_cost(first) == 1 and b._entry_cost(second) == 1, "each IGNOMA costs 1 ACT")
	check(int(SurvivalState.data().casting_stone_ignoma) == 2, "planning does not consume either IGNOMA")
	b._planned.clear(); b._planned_skills.clear(); b._planned_targets.clear()
	# REPEAT revalida a unidade e o alvo.
	var repeat_detail := {"item": "casting_stone_ignoma", "stone": "casting_stone_ignoma", "recipient": foes[1]}
	check(b._repeat_choices(repeat_detail), "REPEAT accepts a queued IGNOMA while a unit is free")
	check(b._repeat_choices({"item": "casting_stone_mark_of_sun", "stone": "casting_stone_mark_of_sun", "recipient": foes[0]}), "REPEAT accepts Mark of Sun")
	b.queue_free()
	await process_frame
	SurvivalState.clear()


func _test_queue_and_silence() -> void:
	await _new_battle()
	_reset_units()
	SurvivalState.patch({"casting_stone_mark_of_sun": 1, "casting_stone_ignoma": 2})
	# Toda pedra custa 1 ACT.
	hero.acts_available = 1
	hero.turn_open_acts = 1
	b._planned.clear()
	b._planned_skills.clear()
	b._planned_targets.clear()
	var cost_detail := {"item": "casting_stone_mark_of_sun", "stone": "casting_stone_mark_of_sun"}
	check(b._entry_cost(cost_detail) == 1, "Mark of Sun queue entry costs 1 ACT")
	# Duas IGNOMA exigem 2 ACT e duas unidades.
	check(b._item_free("casting_stone_ignoma") == 2, "two IGNOMA units free before queue")
	b._planned.append(0)
	b._planned_skills.append({"item": "casting_stone_ignoma", "stone": "casting_stone_ignoma"})
	b._planned_targets.append(null)
	check(b._item_free("casting_stone_ignoma") == 1, "queued IGNOMA reserves one unit")
	check(b._planned_cost() == 1, "one IGNOMA reserves 1 ACT")
	# Silence: a pedra não é consumida antes do commit; o ACT da fila se perde.
	_reset_units()
	b._planned.clear()
	b._planned_skills.clear()
	b._planned_targets.clear()
	SurvivalState.patch({"casting_stone_ignoma": 1})
	hero.acts_available = 4
	hero.turn_open_acts = 4
	b.turn_owner = hero
	b.hud.mode = "plan"
	b.scripted.clear()
	b.scripted.append(foes[0])
	SkillFx.apply_status(hero, &"silence", 2)
	var before := int(SurvivalState.data().casting_stone_ignoma)
	var done := [false, false]
	var call := func() -> void:
		done[0] = true
		done[1] = await b._execute_command(hero, "ITEM")
	call.call()
	for _i in 300:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find("casting_stone_ignoma")
			if at >= 0: b.submit_item(at)
		elif b.hud != null and b.hud.mode == "target":
			b.submit_target(0)
		if done[0]: break
		await process_frame
	check(int(SurvivalState.data().casting_stone_ignoma) == before, "SILENCE keeps the stone (no pre-commit consumption)")
	check(hero.current_sp == 100, "SILENCE stone loses no SP")
	# MEND sem HP faltando e sem burn/bleed não gasta a pedra.
	_reset_units()
	SurvivalState.patch({"casting_stone_mend": 1})
	hero.current_hp = hero.stats.max_hp
	var ok_mend := await _cast_stone("casting_stone_mend", hero, hero)
	check(not ok_mend, "MEND with nothing to heal/cleanse is refused")
	check(int(SurvivalState.data().casting_stone_mend) == 1, "no-effect MEND keeps the stone")
	# MEND com HP cheio mas BURN dissipável é válido.
	hero.burns.append(2)
	var ok_mend2 := await _cast_stone("casting_stone_mend", hero, hero)
	check(ok_mend2, "MEND on full HP with BURN is valid")
	check(hero.burns.is_empty(), "MEND cleanses BURN")
	check(int(SurvivalState.data().casting_stone_mend) == 0, "valid MEND consumes the stone")
	# Seshen em pedra funciona com 0 SP; a magia aprendida exigiria 20.
	_reset_units()
	SurvivalState.patch({"casting_stone_seshen": 1})
	hero.current_sp = 0
	var ok_seshen := await _cast_stone("casting_stone_seshen", hero, foes[0])
	check(ok_seshen, "Seshen stone works at 0 SP")
	check(hero.current_sp == 0, "Seshen stone does not lose 20 SP")
	check(foes[0].is_drowsy(), "Seshen stone still applies DROWSY")
	# Refuah em batalha com alvo cheio não consome a pedra.
	_reset_units()
	SurvivalState.patch({"casting_stone_refuah": 1})
	ally.current_pp = 3
	var full_refuah := await _cast_stone("casting_stone_refuah", ally, hero)
	check(not full_refuah, "Refuah stone on a full ally is refused")
	check(int(SurvivalState.data().casting_stone_refuah) == 1, "full-HP Refuah keeps the stone")
	check(ally.current_pp == 3, "refused Refuah costs no PP")
	# Silent prayer: o ACT da fila se perde, a pedra e o PP ficam.
	_reset_units()
	SurvivalState.patch({"casting_stone_refuah": 1})
	ally.current_pp = 3
	hero.current_hp = 800
	SkillFx.apply_status(ally, &"silence", 2)
	await _cast_stone("casting_stone_refuah", ally, hero)
	check(int(SurvivalState.data().casting_stone_refuah) == 1, "silent prayer keeps the stone")
	check(ally.current_pp == 3, "silent prayer keeps PP")
	# Commit único: depois do consumo, uma segunda tentativa não consome nem duplica.
	_reset_units()
	SurvivalState.patch({"casting_stone_ignoma": 1})
	var commit1 := b._commit_casting_stone(hero, "casting_stone_ignoma", 1)
	var commit2 := b._commit_casting_stone(hero, "casting_stone_ignoma", 1)
	check(commit1 and not commit2, "stone commit is single-use")
	check(int(SurvivalState.data().casting_stone_ignoma) == 0, "stone is consumed exactly once")
	# Pedra usada como REAÇÃO: custo de 1 ACT, mesmo efeito, uma unidade.
	_reset_units()
	SurvivalState.patch({"casting_stone_ignoma": 1})
	hero.acts_available = 2
	hero.turn_open_acts = 2
	b.in_reaction = true
	b.reaction_attacker = foes[0]
	b.reaction_defender = hero
	b.turn_owner = hero
	b.hud.mode = "plan"
	b.scripted.clear()
	b.scripted.append(foes[0])
	var reaction_done := [false, false]
	var reaction_call := func() -> void:
		reaction_done[1] = await b._execute_command(hero, "ITEM", true)
		reaction_done[0] = true
	reaction_call.call()
	for _i in 400:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find("casting_stone_ignoma")
			if at >= 0: b.submit_item(at)
		elif b.hud != null and b.hud.mode == "target":
			var units: Array = b.target_units()
			var at: int = units.find(foes[0])
			if at >= 0: b.submit_target(at)
		if reaction_done[0]: break
		await process_frame
	check(bool(reaction_done[1]), "IGNOMA stone works as a reaction")
	check(int(SurvivalState.data().casting_stone_ignoma) == 0, "reaction stone consumed")
	check(hero.acts_available == 1, "reaction stone paid exactly 1 ACT")
	b.in_reaction = false
	b.queue_free()
	await process_frame
	SurvivalState.clear()
