extends SceneTree
## D-241: consumíveis de exploração (Waystone/Blood/Lunar), recrutamento (Pomegranate),
## progressão (Heart Scarab), economia (Merchant's Weight / Debtor's Seal) e preparação (Tyet).
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failed := false
var w: Control
var b: Control
var hero: BattleUnit
var ally: BattleUnit
var foes: Array[BattleUnit] = []


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + description)
		print("FAIL: ", description)
	else:
		checks += 1


func _run() -> void:
	await _test_provisional_sources()
	await _test_world_map_items()
	await _test_merchants_weight()
	await _test_heart_scarab_map()
	await _test_tyet_state()
	await _test_battle_items()
	await _teardown()
	print("D241 EXPLORATION CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


## Fonte provisória autorizada pelo criador em 2026-12-05: baús (todos os 20) e o mercador
## errante (os 13 com preço provisório).
func _test_provisional_sources() -> void:
	var found_normal := false
	var found_rare := false
	var seen := {}
	for i in 240:
		var normal := SurvivalProps.roll_chest_loot(10_000 + i, 2, {"id": "d241_n%d" % i, "tier": "normal"}, [], [])
		for key in (normal.items as Dictionary).keys():
			if SurvivalData.NEW_ITEM_IDS.has(String(key)):
				found_normal = true
				seen[String(key)] = true
		var rare := SurvivalProps.roll_chest_loot(20_000 + i, 2, {"id": "d241_r%d" % i, "tier": "rare"}, [], [])
		for key in (rare.items as Dictionary).keys():
			if SurvivalData.NEW_ITEM_IDS.has(String(key)):
				found_rare = true
				seen[String(key)] = true
	_check(found_normal, "normal chests can drop a D-241 consumable")
	_check(found_rare, "rare chests can drop a D-241 consumable")
	_check(seen.size() >= 7, "chest source reaches several different new items (got %d)" % seen.size())
	_check(seen.has("blood_scarab") or seen.has("lunar_shard") or seen.has("tyet_knot"),
			"chest source reaches items that have no price")
	# A bolsa aceita e persiste o item vindo do baú.
	SurvivalState.reset()
	_check(SurvivalState.open_chest("d241_chest", {"items": {"desert_dates": 2, "blood_scarab": 1}}),
			"opening a chest with D-241 loot succeeds")
	_check(int(SurvivalState.data().desert_dates) == 2 and int(SurvivalState.data().blood_scarab) == 1,
			"chest grants the new item counts")
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "chest-granted items reload")
	_check(int(SurvivalState.data().desert_dates) == 2 and int(SurvivalState.data().blood_scarab) == 1,
			"chest-granted counts survive save/reload")
	# O mercador errante só vende itens com preço; os 13 entram no pool.
	var saw_priced := false
	for i in 80:
		var items := SurvivalFortune.wanderer_items(i + 1, 2)
		_check(items.size() == 2 and items[0] != items[1], "wanderer still offers 2 distinct consumables")
		for id in items:
			_check(not SurvivalData.item_price_pending(id), "wanderer never sells an unpriced item: %s" % id)
			if SurvivalData.D241_PRICED_ITEMS.has(id):
				saw_priced = true
	_check(saw_priced, "the wanderer pool includes D-241 priced items")


# ------------------------------------------------------------------ helpers

func _patch(d: Dictionary) -> void:
	SurvivalState.patch(d)


func _world(enemies: bool = true) -> Control:
	var node: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	node.battle_scene = ""
	node.enemies_enabled = enemies
	node._meta_cache = SurvivalMeta.data()
	node._meta_cache["keeper_intro"] = true
	root.add_child(node)
	for _i in 8:
		await process_frame
	return node


func _free(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
		await process_frame


func _first_regular(entries: Array) -> Dictionary:
	for e in entries:
		if not (e is Dictionary):
			continue
		var entry := e as Dictionary
		if bool(entry.get("warden", false)) or bool(entry.get("ghoul", false)) or entry.has("fight"):
			continue
		return entry
	return {}


func _first_warden(entries: Array) -> Dictionary:
	for e in entries:
		if e is Dictionary and bool((e as Dictionary).get("warden", false)):
			return e as Dictionary
	return {}


func _find_shop_row(rows: Array, kind: String) -> int:
	for i in rows.size():
		if String(rows[i].get("kind", "")) == kind:
			return i
	return -1


# ------------------------------------------------------------------ world

func _test_world_map_items() -> void:
	SurvivalState.reset()
	_patch({"seed": 7, "macca": 500, "waystone_scarab": 2, "blood_scarab": 2,
		"lunar_shard": 9, "pomegranate_offering": 1, "tyet_knot": 1, "debtors_seal": 2})
	w = await _world(true)
	await _test_waystone_scarab()
	await _test_blood_scarab()
	await _test_lunar_shard()
	await _test_map_arming()
	await _free(w)
	w = null


func _test_waystone_scarab() -> void:
	var ws: Dictionary = {}
	for candidate in w.waystones:
		if not bool((candidate as Dictionary).get("sanctuary", false)):
			ws = candidate
			break
	_check(not ws.is_empty(), "world has a non-sanctuary Waystone")
	if ws.is_empty():
		return
	var other: Dictionary = {}
	for candidate in w.waystones:
		if not bool((candidate as Dictionary).get("sanctuary", false)) and String(candidate.id) != String(ws.id):
			other = candidate
			break
	_patch({"activated_waystones": [String(ws.id)]})
	w.cell = SurvivalStrata.entrance(1)
	w.facing = 0
	var count_before := int(SurvivalState.data().waystone_scarab)
	w.open_waystone_scarab()
	_check(w.waystone_open and w.waystone_scarab, "Waystone Scarab opens the destination bar")
	var opts: Array[Dictionary] = w.waystone_options()
	var ids: Array[String] = []
	for o in opts:
		ids.append(String(o.id))
	_check(ids.has("sanctuary"), "activated sanctuary is a destination")
	_check(ids.has(String(ws.id)), "activated Waystone is a destination")
	if not other.is_empty():
		_check(not ids.has(String(other.id)), "unactivated Waystone is not offered")
	var at := ids.find(String(ws.id))
	w.waystone_index = at
	var dest: Vector2i = w.waystone_options()[at].cell
	var traveled: String = w.confirm_waystone()
	_check(traveled == String(ws.id), "Waystone Scarab confirms the chosen stone")
	_check(w.cell == dest, "Waystone Scarab moves the player to the stone (%s)" % str(w.cell))
	_check(int(SurvivalState.data().waystone_scarab) == count_before - 1, "Waystone Scarab consumed on travel")
	var saved: Array = SurvivalState.data().get("cell", [])
	_check(saved.size() == 2 and Vector2i(int(saved[0]), int(saved[1])) == dest, "travel position is persisted")
	# Cancelar não consome.
	_patch({"waystone_scarab": 1})
	var count_cancel := int(SurvivalState.data().waystone_scarab)
	w.open_waystone_scarab()
	w.close_waystone()
	_check(int(SurvivalState.data().waystone_scarab) == count_cancel and not w.waystone_open,
			"cancelling the destination keeps the scarab")
	# Não usar em batalha.
	w.busy = true
	w.open_waystone_scarab()
	_check(not w.waystone_open and w.menu_feedback.contains("battle"), "Waystone Scarab refuses to open during a battle")
	w.busy = false


func _test_blood_scarab() -> void:
	var regular := _first_regular(w.enemies.entries)
	if regular.is_empty():
		# A Necrópole começa só com o guardião no mapa; o spawn real traz o inimigo comum.
		w.spawn_enemy()
		regular = _first_regular(w.enemies.entries)
	var warden := _first_warden(w.enemies.entries)
	_check(not regular.is_empty(), "world has a common enemy for Blood Scarab")
	if regular.is_empty():
		return
	regular["cell"] = w.cell + Vector2i(1, 0)
	regular["stun"] = 0
	if not warden.is_empty():
		warden["cell"] = w.cell + Vector2i(-1, 0)
		warden["stun"] = 0
	var clock_before: float = w._spawn_clock
	var count_before := int(SurvivalState.data().blood_scarab)
	var far: Dictionary = w.spawn_enemy()
	if not far.is_empty():
		for e in w.enemies.entries:
			if String(e.id) == String(far.id):
				e["cell"] = w.cell + Vector2i(10, 10)
				break
	var result: String = w.use_item_on_map("blood_scarab", "")
	_check(result.contains("stunned"), "Blood Scarab reports the stun")
	_check(int(SurvivalState.data().blood_scarab) == count_before - 1, "Blood Scarab consumed")
	_check(int(regular.get("stun", 0)) == 8, "common enemy is stunned for 8 player steps (got %d)" % int(regular.get("stun", 0)))
	if not far.is_empty():
		var far_entry := {}
		for e in w.enemies.entries:
			if String(e.id) == String(far.id):
				far_entry = e
				break
		_check(int(far_entry.get("stun", 0)) == 0, "an enemy outside the 3-cell radius is not stunned")
	if not warden.is_empty():
		_check(int(warden.get("stun", 0)) == 0, "guardian is never stunned")
	_check(is_equal_approx(w._spawn_clock, clock_before), "Blood Scarab does not touch the spawn clock")
	_check(w.enemies_enabled, "Blood Scarab does not stop enemy spawns")
	var stuns: Dictionary = SurvivalState.data().get("stunned_enemies", {})
	_check(int(stuns.get(String(regular.id), 0)) == 8, "stun is written to the run state")
	# Persistência do stun após recarregar o save.
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "save with a stunned enemy reloads")
	stuns = SurvivalState.data().get("stunned_enemies", {})
	_check(int(stuns.get(String(regular.id), 0)) == 8, "stun survives save/reload")
	# Contato com inimigo atordoado não abre luta e conta como o primeiro passo.
	w.cell = regular.cell
	w._resolve_player_step()
	_check(not w.encounter_pending, "walking onto a stunned enemy does not start a battle")
	# Oito passos do jogador, não segundos: 1 no contato + 7 passos.
	for _i in 7:
		w._step_nearby_demons()
	_check(int(regular.get("stun", 0)) == 0, "stun expires after exactly 8 player steps (got %d)" % int(regular.get("stun", 0)))
	# Novos surgimentos continuam e não nascem atordoados.
	var before_spawn: int = w.enemies.entries.size()
	var spawned: Dictionary = w.spawn_enemy()
	_check(not spawned.is_empty() and w.enemies.entries.size() == before_spawn + 1,
			"new enemies still spawn during/after the scarab")
	if not spawned.is_empty():
		for e in w.enemies.entries:
			if String(e.id) == String(spawned.id):
				_check(int(e.get("stun", 0)) == 0, "a newly spawned enemy is not retroactively stunned")
				break
	# Sem alvo no raio: não gasta.
	_patch({"blood_scarab": 1})
	for e in w.enemies.entries:
		if not bool(e.get("warden", false)) and not bool(e.get("ghoul", false)) and not e.has("fight"):
			e["cell"] = w.cell + Vector2i(12, 12)
	w.cell = SurvivalStrata.entrance(1)
	_check(w.use_item_on_map("blood_scarab", "").contains("kept"), "Blood Scarab with no target keeps the item")
	_check(int(SurvivalState.data().blood_scarab) == 1, "kept Blood Scarab stays in the bag")


func _test_lunar_shard() -> void:
	var enemies_before: int = w.enemies.entries.size()
	var clock_before: float = w._spawn_clock
	w._moon_steps = 10
	_patch({"moon_steps": 10})
	_check(w.use_item_on_map("lunar_shard", "").contains("moon"), "Lunar Shard reports the moon change")
	_check(w._moon_steps == 48 and int(SurvivalState.data().moon_steps) == 48, "Lunar Shard jumps to the next phase boundary")
	_check(int(SurvivalFortune.moon_index(w._moon_steps)) == 1, "the next phase is 1/4")
	_check(is_equal_approx(w._spawn_clock, clock_before), "Lunar Shard does not reset the spawn clock")
	_check(w.enemies.entries.size() == enemies_before, "Lunar Shard removes no present enemy")
	# Todas as oito fases, inclusive FULL -> NEW do ciclo seguinte.
	var phases := [0, 1, 2, 3, 4, 5, 6, 7]
	for phase in phases:
		w._moon_steps = phase * SurvivalFortune.MOON_STEPS + 5
		_patch({"moon_steps": w._moon_steps, "lunar_shard": 1})
		w.use_item_on_map("lunar_shard", "")
		var next := int(SurvivalFortune.moon_index(w._moon_steps))
		_check(next == (phase + 1) % 8, "Lunar Shard advances phase %d -> %d" % [phase, next])
	# FULL (7) -> NEW (0) without rewinding the absolute clock.
	w._moon_steps = 7 * SurvivalFortune.MOON_STEPS
	_patch({"moon_steps": w._moon_steps, "lunar_shard": 1})
	w.use_item_on_map("lunar_shard", "")
	_check(w._moon_steps == 8 * SurvivalFortune.MOON_STEPS, "FULL -> NEW keeps the absolute step count")
	_check(int(SurvivalFortune.moon_index(w._moon_steps)) == 0, "FULL wraps to NEW")


func _test_map_arming() -> void:
	# Pomegranate Offering: consume e arma; o mapa não força recrutamento.
	var pom := int(SurvivalState.data().pomegranate_offering)
	w.use_item_on_map("pomegranate_offering", "")
	_check(int(SurvivalState.data().pomegranate_offering) == pom - 1 and bool(SurvivalState.data().pomegranate_armed),
			"Pomegranate Offering is consumed and armed")
	_check(w.use_item_on_map("pomegranate_offering", "").contains("already"), "using another Pomegranate is refused without a second effect")
	# Tyet Knot: consume e arma a próxima batalha; segundo uso não consome.
	var tyet := int(SurvivalState.data().tyet_knot)
	w.use_item_on_map("tyet_knot", "")
	_check(int(SurvivalState.data().tyet_knot) == tyet - 1 and bool(SurvivalState.data().tyet_armed),
			"Tyet Knot is consumed and armed")
	_check(w.use_item_on_map("tyet_knot", "").contains("already"), "a second Tyet Knot cannot stack")
	# Debtor's Seal: armar NÃO consome (só o roubo impedido consome).
	var debt := int(SurvivalState.data().debtors_seal)
	w.use_item_on_map("debtors_seal", "")
	_check(int(SurvivalState.data().debtors_seal) == debt and bool(SurvivalState.data().debtor_seal_armed),
			"Debtor's Seal arms without being consumed")
	_check(w.use_item_on_map("debtors_seal", "").contains("already"), "arming the seal twice is harmless")
	# Itens de outros contextos não fingem ser usáveis no mapa.
	_check(w.use_item_on_map("merchants_weight", "").contains("shop"), "Merchant's Weight points to the shop")
	_check(w.use_item_on_map("heart_scarab", "").contains("reward"), "Heart Scarab points to a reward")
	var rows: Array[Dictionary] = w.menu_rows()
	var ids: Array[String] = []
	for row in rows:
		ids.append(String(row.get("id", "")))
	_check(not ids.has("desert_dates"), "map bag never lists a battle-only item")
	_check(ids.has("blood_scarab") or ids.has("lunar_shard") or ids.has("tyet_knot"), "map bag lists owned map items")
	# A transição real do mapa arma o Tyet para a batalha seguinte e desarma o mapa.
	var entry: Dictionary = w.spawn_enemy()
	if not entry.is_empty():
		w._begin_battle(entry)
		_check(not bool(SurvivalState.data().tyet_armed) and bool(SurvivalState.data().tyet_battle),
				"entering a battle moves Tyet from the map to the one-shot battle flag")


# ------------------------------------------------------------------ shop

func _test_merchants_weight() -> void:
	SurvivalState.reset()
	# Semente em que o índice de estoque 2 e 3 removem itens rotativos diferentes.
	var seed := 0
	for candidate in range(1, 1000):
		var index_a := SurvivalData.shop_stock(candidate + 2 * 7919, 1)
		var index_b := SurvivalData.shop_stock(candidate + 3 * 7919, 1)
		if index_a != index_b:
			seed = candidate
			break
	_check(seed > 0, "found a seed where the free reroll visibly changes stock")
	_patch({"seed": seed, "macca": 1000, "merchants_weight": 1, "shop_rerolls": {"1": 2}})
	w = await _world(false)
	var paid_before: int = w.shop_rerolls()
	var free_before: int = w.shop_free_rerolls()
	var macca_before := int(SurvivalState.data().macca)
	var stock_before: Array = w.shop_rows()
	w.open_shop()
	var free_row := _find_shop_row(w.shop_rows(), "free_reroll")
	_check(free_row >= 0, "Merchant's Weight adds a free reroll row")
	w.shop_index = free_row
	_check(w.confirm_shop(), "free reroll confirms")
	_check(int(SurvivalState.data().merchants_weight) == 0, "Merchant's Weight consumed")
	_check(w.shop_free_rerolls() == free_before + 1, "free reroll counter increments")
	_check(w.shop_rerolls() == paid_before, "free reroll does NOT increment the paid counter")
	_check(int(SurvivalState.data().macca) == macca_before, "free reroll costs no Macca")
	var stock_after: Array = w.shop_rows()
	var item_ids_before: Array[String] = []
	var item_ids_after: Array[String] = []
	for row in stock_before:
		if String(row.get("kind", "")) == "item":
			item_ids_before.append(String(row.id))
	for row in stock_after:
		if String(row.get("kind", "")) == "item":
			item_ids_after.append(String(row.id))
	_check(item_ids_before != item_ids_after, "free reroll really rotates the stock")
	_check(_find_shop_row(w.shop_rows(), "free_reroll") < 0, "free reroll row disappears with no weight left")
	# O reroll pago seguinte continua no preço do contador pago (2), não 3.
	var paid_row := _find_shop_row(w.shop_rows(), "reroll")
	w.shop_index = paid_row
	var price := int(w.shop_rows()[paid_row].price)
	_check(price == SurvivalFortune.reroll_price(1, paid_before), "paid reroll price still uses the paid counter")
	var macca_paid := int(SurvivalState.data().macca)
	_check(w.confirm_shop(), "paid reroll still works after a free one")
	_check(w.shop_rerolls() == paid_before + 1, "paid reroll increments the paid counter")
	_check(int(SurvivalState.data().macca) == macca_paid - price, "paid reroll charges its own price")
	_check(w.shop_free_rerolls() == free_before + 1, "paid reroll does not erase the free counter")
	var final_ids: Array[String] = []
	for row in w.shop_rows():
		if String(row.get("kind", "")) == "item":
			final_ids.append(String(row.id))
	# Persistência do estoque/counters.
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "shop counters reload")
	var w2 := await _world(false)
	_check(w2.shop_rerolls() == w.shop_rerolls() and w2.shop_free_rerolls() == w.shop_free_rerolls(),
			"paid and free counters survive save/reload")
	var saved_stock: Array = w2.shop_rows()
	var saved_ids: Array[String] = []
	for row in saved_stock:
		if String(row.get("kind", "")) == "item":
			saved_ids.append(String(row.id))
	_check(saved_ids == final_ids, "the same stock comes back after save/reload")
	_check(w2.shop_reroll_index() == w.shop_reroll_index(), "stock index survives save/reload")
	await _free(w2)
	await _free(w)
	w = null


# ------------------------------------------------------------------ Heart Scarab (HETEM on the map)

func _test_heart_scarab_map() -> void:
	SurvivalState.reset()
	_patch({"heart_scarab": 1})
	w = await _world(false)
	var md := SurvivalMapDuat.new(w)
	var st := UnitStats.new()
	st.max_hp = 20
	st.max_en = 10
	st.atk = 5
	st.mak = 5
	st.defense = 5
	st.mef = 5
	st.agi = 5
	md._soul = {"name": "TEST SOUL", "kind": "pixie", "race": "", "picture": "",
		"stats": SurvivalAllies.stats_dict(st), "skills": [], "prays": false, "pp": 0, "en": 10,
		"rarity": "COMMON"}
	md._reward_rng = RandomNumberGenerator.new()
	md._reward_rng.seed = 4242
	md._reward_share = 1.0
	md._reward_ctx = {"stratum": 1, "count": 3, "owned": []}
	var old_option := {"kind": "stat", "stat": &"atk", "amount": 1, "rarity": "COMMON", "label": "OLD-OFFER"}
	md.options.clear()
	md.options.append(old_option)
	md.index = 0
	md.view = "reward"
	_check(md.reroll(), "Heart Scarab rerolls the map HETEM offer")
	_check(int(SurvivalState.data().heart_scarab) == 0, "Heart Scarab consumed by the reroll")
	_check(not md.options.is_empty() and String(md.options[0].label) != "OLD-OFFER",
			"the old HETEM offer is replaced and cannot be selected again")
	_check(md.reroll() == false, "a second reroll without the item is refused")
	_check(md.options[0].label != "OLD-OFFER", "the refused reroll keeps the new offer (never restores the old)")
	await _free(w)
	w = null


# ------------------------------------------------------------------ Tyet state + battle

func _test_tyet_state() -> void:
	SurvivalState.reset()
	_patch({"tyet_armed": true, "tyet_knot": 1, "seed": 1, "encounter_id": "beelzebub", "encounter_instance": "beelzebub"})
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "Tyet save reloads")
	_check(bool(SurvivalState.data().tyet_armed), "Tyet stays armed across save/reload")


func _test_battle_items() -> void:
	SurvivalState.reset()
	var ally_member := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	ally_member["hp"] = 500
	ally_member["en"] = 40
	var entrance := SurvivalStrata.entrance(3, false)
	_patch({
		"seed": 1, "encounter_id": "beelzebub", "encounter_instance": "beelzebub", "stratum": 3,
		"cell": [entrance.x, entrance.y], "facing": 0,
		"party": [ally_member], "tyet_battle": true, "heart_scarab": 1, "debtors_seal": 1,
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40},
	})
	BattleUnit.damage_multiplier = 1.0
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 25:
		await process_frame
	hero = b._fallen
	ally = b._ally
	for u: BattleUnit in b.state.units:
		if not u.is_player:
			foes.append(u)
	for u: BattleUnit in [hero, ally]:
		u.stats.max_hp = 500
		u.current_hp = 500
		u.stats.max_en = 80
		u.current_en = 80
	for f in foes:
		f.acts_available = 0
		f.stored_acts = 0
	await _test_tyet_battle()
	await _test_heart_scarab_battle()
	await _test_debtors_seal()
	await _test_pomegranate_battle()


func _test_tyet_battle() -> void:
	_check(not bool(SurvivalState.data().tyet_battle), "battle creation consumes the Tyet marker exactly once")
	for u: BattleUnit in [hero, ally]:
		_check(u.has_status(&"sturdy"), "Tyet grants STURDY to %s" % u.display_name)
		_check(u.turn_open_acts == u.acts_available, "Tyet spends no ACT on %s" % u.display_name)
		SkillFx.tick(u)
		_check(not u.has_status(&"sturdy"), "Tyet STURDY expires after the first round on %s" % u.display_name)


func _test_heart_scarab_battle() -> void:
	_patch({"heart_scarab": 1})
	var old_options: Array[Dictionary] = [{"kind": "stat", "stat": &"atk", "amount": 1,
		"rarity": "COMMON", "label": "OLD-BATTLE"}]
	var reroll := func() -> Array:
		return [{"kind": "stat", "stat": &"agi", "amount": 2, "rarity": "RARE", "label": "NEW-BATTLE"}]
	var done := [false, -1]
	var call := func() -> void:
		var picked: int = await b._wait_absorb_choice(old_options, "TEST REWARD", [], reroll)
		done[0] = true
		done[1] = picked
	call.call()
	for _i in 300:
		if b.hud != null and b.hud.mode == "absorb_choice":
			var key := InputEventKey.new()
			key.keycode = KEY_R
			key.pressed = true
			b._input(key)
			await process_frame
			_check(int(SurvivalState.data().heart_scarab) == 0, "Heart Scarab consumed by the battle reroll")
			_check(String(b.absorb_options[0].label) == "NEW-BATTLE", "battle offer replaced by the new roll")
			# Sem o item, o segundo R não altera a oferta.
			var key2 := InputEventKey.new()
			key2.keycode = KEY_R
			key2.pressed = true
			b._input(key2)
			_check(String(b.absorb_options[0].label) == "NEW-BATTLE", "refused reroll keeps the new offer")
			b.submit_absorb_choice(0)
		if done[0]:
			break
		await process_frame
	_check(bool(done[0]), "absorb choice resumes after the Heart Scarab flow")
	_check(int(done[1]) == 0, "the chosen option is the new offer")
	_check(not b._absorb_final.is_empty() and String(b._absorb_final[0].label) == "NEW-BATTLE",
			"the caller receives the rerolled option, not the replaced one")


func _test_debtors_seal() -> void:
	if foes.is_empty():
		return
	var foe := foes[0]
	foe.current_hp = 500
	b._gilded_roles[foe.id] = &"thief"
	b._gilded_theft_key = "d241_gilded"
	b.encounter_ids.assign([String(foe.kind)])
	b._gilded_turns.clear()
	b._gilded_stolen.clear()
	# Armar persiste e não consome.
	_patch({"macca": 100, "debtors_seal": 1, "debtor_seal_armed": true})
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "Debtor's Seal save reloads")
	_check(bool(SurvivalState.data().debtor_seal_armed) and int(SurvivalState.data().debtors_seal) == 1,
			"armed seal and its count survive save/reload")
	b._gilded_thief_after_turn(foe)
	_check(int(SurvivalState.data().macca) == 100, "Debtor's Seal blocks the theft and keeps Macca")
	_check(int(SurvivalState.data().debtors_seal) == 0, "seal is consumed when the theft is prevented")
	_check(not bool(SurvivalState.data().debtor_seal_armed), "the seal disarms after blocking")
	_check(int(b._gilded_stolen.get(foe.id, 0)) == 0, "blocked thief keeps nothing")
	# O roubo seguinte, sem proteção, funciona normalmente.
	b._gilded_thief_after_turn(foe)
	_check(int(SurvivalState.data().macca) < 100, "a later theft without the seal goes through")
	_check(int(b._gilded_stolen.get(foe.id, 0)) > 0, "the later theft is recoverable (D-238)")
	# Não consumir quando não há roubo possível (Macca zero).
	_patch({"macca": 0, "debtors_seal": 1, "debtor_seal_armed": true})
	b._gilded_turns.clear()
	b._gilded_stolen.clear()
	b._gilded_thief_after_turn(foe)
	_check(int(SurvivalState.data().debtors_seal) == 1, "seal is not consumed when nothing can be stolen")
	_check(bool(SurvivalState.data().debtor_seal_armed), "seal stays armed when no theft happens")
	# D-238: roubo anterior continua recuperável; o selo não o apaga.
	_patch({"macca": 100, "debtors_seal": 1, "debtor_seal_armed": true})
	b._gilded_turns.clear()
	b._gilded_stolen.clear()
	SurvivalState.record_gilded_theft("d241_gilded", [String(foe.kind)], 0, 100, 20, false)
	b._gilded_stolen[foe.id] = 20
	b._gilded_thief_after_turn(foe)
	_check(int(SurvivalState.data().macca) == 100, "blocked theft does not add or remove Macca")
	_check(int(b._gilded_stolen.get(foe.id, 0)) == 20, "prior stolen Macca stays with the thief")
	var ledger := SurvivalState.gilded_theft_at("d241_gilded")
	_check(not ledger.is_empty() and int((ledger.get("accounts", {}) as Dictionary).get("0", 0)) == 20,
			"prior stolen Macca remains recoverable after a blocked theft")


func _test_pomegranate_battle() -> void:
	# Acha uma semente em que o sorteio cai entre 25% e 45%: sem o item falha, com ele acerta.
	var chosen_seed := 0
	var chosen_n := -1
	for candidate in range(1, 600):
		for n in range(0, 200):
			var rng := RandomNumberGenerator.new()
			rng.seed = (absi(candidate) + n * 2_750_159 + 41) % 2147483647
			var roll := rng.randf()
			if roll >= 0.25 and roll < 0.45:
				chosen_seed = candidate
				chosen_n = n
				break
		if chosen_n >= 0:
			break
	_check(chosen_n >= 0, "found a deterministic roll in the +20 p.p. band")
	if chosen_n < 0:
		return
	_check(not SurvivalAllies.offer_rolls(chosen_seed, chosen_n, 0.25), "base 25% roll fails for this seed")
	_check(SurvivalAllies.offer_rolls(chosen_seed, chosen_n, 0.45), "boosted 45% roll succeeds for this seed")
	_check(SurvivalFortune.offer_chance(1, 1) == SurvivalFortune.BASE_OFFER, "base offer probability is untouched")
	_patch({"seed": chosen_seed, "battles": chosen_n, "moon_steps": 48, "pomegranate_armed": true})
	var offer_ran := [false]
	var run := func() -> void:
		await b._offer_flow()
		offer_ran[0] = true
	run.call()
	for _i in 600:
		if b.offer_open:
			break
		if offer_ran[0]:
			break
		await process_frame
	_check(b.offer_open, "Pomegranate makes the eligible victory offer army")
	_check(not bool(SurvivalState.data().pomegranate_armed), "Pomegranate effect is consumed on the eligible roll")
	var party_before := SurvivalState.party().size()
	b.answer_offer(false)
	for _i in 120:
		if not b.offer_open:
			break
		await process_frame
	_check(not b.offer_open and SurvivalState.party().size() == party_before, "refusing the offer does not force a recruit")
	# Lua cheia: a proibição vence e o item continua armado.
	_patch({"moon_steps": SurvivalFortune.MOON_FULL * SurvivalFortune.MOON_STEPS, "pomegranate_armed": true})
	await b._offer_flow()
	_check(not b.offer_open and bool(SurvivalState.data().pomegranate_armed),
			"FULL MOON blocks the offer without consuming the Pomegranate")
	_patch({"pomegranate_armed": false})


func _teardown() -> void:
	await _free(w)
	await _free(b)
	BattleUnit.damage_multiplier = BattleUnit.DAMAGE_MULTIPLIER_DEFAULT
	SurvivalState.clear()
	SANDBOX.end()
