extends SceneTree
## D-241 / D-242: catálogo, bolsa, persistência e os 12 consumíveis de combate do Survival.
## Cada efeito é exercitado pelo fluxo real do menu ITEM (escolha do item, alvo, ACT e consumo),
## não por uma chamada isolada que mascare o caminho do jogador.
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failed := false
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
	await _test_catalog_and_state()
	await _test_persistence()
	await _test_access_rules()
	await _test_battle_setup()
	await _test_desert_dates()
	await _test_barley_cake()
	await _test_djed_amulet()
	await _test_myrrh_oil()
	await _test_black_kohl()
	await _test_bitumen_jar()
	await _test_natron_salt()
	await _test_broken_sistrum()
	await _test_pitch_vessel()
	await _test_scorpion_seal()
	await _test_flint_shard()
	await _test_broken_ankh()
	await _test_invalid_flows()
	await _teardown()
	print("D241 CONSUMABLES CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)


# ------------------------------------------------------------------ pure data

func _test_catalog_and_state() -> void:
	_check(SurvivalData.SHOP_ITEMS.size() == 25, "catalog has 25 items (5 old + 20 new), got %d" % SurvivalData.SHOP_ITEMS.size())
	for old in ["bead", "chakra", "medicine", "soma", "blast"]:
		_check(not SurvivalData.shop_item(old).is_empty(), "old item preserved: %s" % old)
	var ids := {}
	var names := {}
	for id in SurvivalData.NEW_ITEM_IDS:
		var def := SurvivalData.shop_item(id)
		_check(not def.is_empty(), "new item registered: %s" % id)
		_check(not ids.has(id), "unique id: %s" % id)
		ids[id] = true
		var display := String(def.get("name", ""))
		_check(not display.is_empty() and display == display.to_upper(), "English uppercase display name: %s" % display)
		_check(not names.has(display), "unique display name: %s" % display)
		names[display] = true
		_check(SurvivalState.ITEM_KEYS.has(id), "item in ITEM_KEYS: %s" % id)
		_check(SurvivalData.item_context(id) in ["battle", "map", "shop", "reward"], "context set: %s" % id)
	_check(SurvivalData.NEW_ITEM_IDS.size() == 20, "exactly 20 new ids")
	for id in ["desert_dates", "barley_cake", "djed_amulet", "myrrh_oil", "black_kohl", "bitumen_jar",
			"natron_salt", "broken_sistrum", "pitch_vessel", "scorpion_seal", "flint_shard", "broken_ankh"]:
		_check(SurvivalData.item_context(id) == "battle", "%s is a battle item" % id)
	for id in ["waystone_scarab", "blood_scarab", "lunar_shard", "pomegranate_offering", "tyet_knot", "debtors_seal"]:
		_check(SurvivalData.item_context(id) == "map", "%s is a map item" % id)
	_check(SurvivalData.item_context("merchants_weight") == "shop", "Merchant's Weight is a shop item")
	_check(SurvivalData.item_context("heart_scarab") == "reward", "Heart Scarab is a reward item")
	_check(SurvivalData.item_target("pitch_vessel") == "all_enemies", "Pitch Vessel targets all enemies")
	_check(int(SurvivalData.shop_item("pitch_vessel").amount) == 40, "Pitch Vessel is 40 fixed damage (D-242)")
	_check(int(SurvivalData.shop_item("flint_shard").amount) == 12 and int(SurvivalData.shop_item("flint_shard").vulnerable_amount) == 30,
			"Flint Shard is 12 / 30")
	_check(SurvivalData.flint_damage(SurvivalData.shop_item("flint_shard"), false) == 12, "Flint non-vulnerable = 12")
	_check(SurvivalData.flint_damage(SurvivalData.shop_item("flint_shard"), true) == 30, "Flint vulnerable = 30")
	_check(int(SurvivalData.shop_item("scorpion_seal").amount) == 3, "Scorpion Seal applies 3 VENO")
	_check(SurvivalData.item_price_pending("blood_scarab") and SurvivalData.item_price_pending("heart_scarab"),
			"items without an approved price stay pending")
	_check(not SurvivalData.item_price_pending("desert_dates"), "Desert Dates has the D-241 reference price")
	_check(SurvivalData.pomegranate_offer_chance(0.25, 3) == 0.45,
			"Pomegranate adds 20 percentage points (0.25 -> 0.45)")
	_check(SurvivalData.pomegranate_offer_chance(0.25, SurvivalFortune.MOON_FULL) == 0.0,
			"Pomegranate never overrides the FULL MOON ban")
	_check(SurvivalData.pomegranate_offer_chance(0.95, 3) == 1.0,
			"Pomegranate chance is capped at 100%")
	_check(SurvivalData.next_moon_steps(0) == 48, "Lunar Shard: NEW -> 1/4")
	_check(SurvivalData.next_moon_steps(10) == 48, "Lunar Shard: mid-phase jumps to the next boundary")
	_check(SurvivalData.next_moon_steps(7 * 48) == 8 * 48, "Lunar Shard: FULL -> next cycle NEW without rewinding the clock")
	# Blood Scarab: radius 3, guardian/ghoul/fight excluded.
	var entries: Array = [
		{"id": "near", "cell": Vector2i(3, 0)},
		{"id": "edge", "cell": Vector2i(0, 3)},
		{"id": "far", "cell": Vector2i(4, 0)},
		{"id": "warden", "cell": Vector2i(1, 0), "warden": true},
		{"id": "ghoul", "cell": Vector2i(1, 0), "ghoul": true},
		{"id": "fight", "cell": Vector2i(1, 0), "fight": "x"},
	]
	var targets := SurvivalData.blood_scarab_targets(entries, Vector2i.ZERO, 3)
	_check(targets.has("near") and targets.has("edge"), "Blood Scarab reaches Manhattan radius 3")
	_check(not targets.has("far") and not targets.has("warden") and not targets.has("ghoul") and not targets.has("fight"),
			"Blood Scarab excludes outside/guardian/ghoul/fight entries")
	# Old gift/list rules do not silently absorb the 20 new items.
	for id in SurvivalData.NEW_ITEM_IDS:
		_check(not SurvivalAllies.ITEM_REQUESTS.has(id), "new item is not auto-giftable: %s" % id)
	_check(SurvivalData.SHOP_FIXED == ["bead", "chakra"], "fixed shop stock untouched")
	_check(SurvivalData.SHOP_ROTATING == ["medicine", "soma", "blast"], "rotating shop stock untouched")


func _test_persistence() -> void:
	SurvivalState.reset()
	var s := SurvivalState.data()
	for id in SurvivalData.NEW_ITEM_IDS:
		_check(int(s.get(id, -1)) == 0, "new item starts at zero: %s" % id)
	_check(not bool(s.get("pomegranate_armed", true)), "Pomegranate starts unarmed")
	_check(not bool(s.get("debtor_seal_armed", true)), "Debtor's Seal starts unarmed")
	_check(not bool(s.get("tyet_armed", true)) and not bool(s.get("tyet_battle", true)), "Tyet starts unarmed")
	# Compra com preço provisório aprovado.
	var macca := int(SurvivalState.data().macca)
	_check(SurvivalState.buy_item("desert_dates"), "buy Desert Dates with the D-241 price")
	_check(int(SurvivalState.data().desert_dates) == 1 and int(SurvivalState.data().macca) == macca - 25,
			"purchase increments the count and deducts 25M")
	_check(not SurvivalState.buy_item("blood_scarab"), "item with no approved price cannot be bought")
	_check(int(SurvivalState.data().macca) == macca - 25, "failed pending-price purchase leaves Macca intact")
	# Consumo e limites.
	_check(SurvivalState.consume_item("desert_dates"), "consume the bought item")
	_check(int(SurvivalState.data().desert_dates) == 0, "count returns to zero")
	_check(not SurvivalState.consume_item("desert_dates"), "zero count cannot be consumed")
	_check(not SurvivalState.consume_item("not_an_item"), "unknown item cannot be consumed")
	# Persistência de contagens, flags e rerolls grátis.
	SurvivalState.patch({
		"desert_dates": 2, "pitch_vessel": 3, "blood_scarab": 4, "heart_scarab": 5,
		"merchants_weight": 1, "tyet_knot": 1,
		"pomegranate_armed": true, "debtor_seal_armed": true, "tyet_armed": true,
		"shop_free_rerolls": {"1": 2},
	})
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "run with new items loads back")
	s = SurvivalState.data()
	_check(int(s.desert_dates) == 2 and int(s.pitch_vessel) == 3 and int(s.blood_scarab) == 4 and int(s.heart_scarab) == 5,
			"new item counts survive save/reload")
	_check(int(s.merchants_weight) == 1 and int(s.tyet_knot) == 1, "shop/preparation counts survive")
	_check(bool(s.pomegranate_armed) and bool(s.debtor_seal_armed) and bool(s.tyet_armed), "armed effects survive")
	_check(int((s.shop_free_rerolls as Dictionary).get("1", 0)) == 2, "free shop rerolls survive")
	# Save antigo (v4) sem nenhuma chave nova: migra sem perder a run.
	SurvivalState.reset()
	var legacy: Dictionary = SurvivalState.data().duplicate(true)
	for id in SurvivalData.NEW_ITEM_IDS:
		legacy.erase(id)
	for key in ["pomegranate_armed", "debtor_seal_armed", "tyet_armed", "tyet_battle", "shop_free_rerolls"]:
		legacy.erase(key)
	legacy["macca"] = 77
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SurvivalState.SAVE_VERSION, "state": legacy}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "legacy v4 save without the new keys is migrated")
	s = SurvivalState.data()
	_check(int(s.macca) == 77, "legacy save keeps Macca")
	_check(int(s.desert_dates) == 0 and int(s.blood_scarab) == 0, "missing new items start at zero")
	_check(not bool(s.pomegranate_armed) and not bool(s.tyet_battle), "missing armed flags start false")
	_check((s.shop_free_rerolls as Dictionary).is_empty(), "missing free rerolls start empty")
	_check(int(s.bead) == SurvivalData.STARTING_BEADS and int(s.chakra) == SurvivalData.STARTING_CHAKRAS,
			"legacy save keeps the old items")
	SurvivalState.clear()


func _test_access_rules() -> void:
	SurvivalState.reset()
	var start_total := int(SurvivalState.data().get("bead", 0)) + int(SurvivalState.data().get("chakra", 0))
	var start_map := SurvivalState.total_items_in("map")
	SurvivalState.patch({"blood_scarab": 1, "lunar_shard": 1})
	_check(SurvivalState.battle_items() == 2, "only the two starting old items are battle items")
	_check(SurvivalState.total_items_in("map") == start_map + 2, "map context counts the new map items")
	SurvivalState.patch({"desert_dates": 1})
	_check(SurvivalState.battle_items() == 3, "battle context counts the battle item")
	_check(SurvivalState.total_items_in("map") == start_map + 2, "battle item is not counted as map item")
	_check(SurvivalState.total_items() == start_total + 3, "total bag still sums every consumed key")


# ------------------------------------------------------------------ battle harness

func _test_battle_setup() -> void:
	SurvivalState.reset()
	var ally_member := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	ally_member["hp"] = 500
	ally_member["en"] = 40
	SurvivalState.patch({
		"seed": 1, "encounter_id": "beelzebub", "encounter_instance": "beelzebub",
		"party": [ally_member],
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
	foes.clear()
	for u: BattleUnit in b.state.units:
		if not u.is_player:
			foes.append(u)
	for u: BattleUnit in [hero, ally]:
		u.stats.max_hp = 500
		u.current_hp = 500
		u.stats.max_en = 80
		u.current_en = 80
	for f in foes:
		f.stats.max_hp = 500
		f.current_hp = 500
		f.stats.defense = 1
		f.stats.mef = 1
		f.stats.atk = 0
		f.stats.mak = 0
		f.stats.es_bearer = false
		f.current_es = 0
		f.es_broken = true
		f.es_vulnerable = false
		f.acts_available = 0
		f.stored_acts = 0
	_check(foes.size() == 3, "battle starts with 3 eligible enemies (got %d)" % foes.size())
	b._refresh_all()
	b.hud.mode = "busy"


## Executa um ITEM pelo fluxo real: menu do item, alvo e resolução.
func _use_item(item_id: String, target: BattleUnit = null, reacting: bool = false, user: BattleUnit = null) -> bool:
	var u: BattleUnit = user if user != null else hero
	if u.acts_available <= 0:
		u.acts_available = 4
	u.turn_open_acts = u.acts_available
	u.turn_acted = false
	u.passive_stance = false
	b.turn_owner = u
	b.hud.mode = "plan"
	var done := [false, false]
	var call := func() -> void:
		var ok: bool = await b._execute_command(u, "ITEM", reacting)
		done[0] = true
		done[1] = ok
	call.call()
	for _i in 1500:
		if b.hud != null and b.hud.mode == "item":
			var at: int = b.item_ids.find(item_id)
			if at >= 0:
				b.submit_item(at)
			else:
				b.cancel_item()
		elif b.hud != null and b.hud.mode == "target":
			var units: Array = b.target_units()
			var at := units.find(target)
			if at >= 0:
				b.submit_target(at)
			else:
				b.cancel_target()
		if done[0]:
			break
		await process_frame
	b.hud.mode = "busy"
	b._refresh_all()
	return bool(done[1])


func _reset_units() -> void:
	for u in [hero, ally] + foes:
		u.current_hp = 500
		u.current_en = 80
		u.current_pp = 0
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
		u.stats.es_bearer = false
		u.current_es = 0
		u.es_broken = true
		u.es_vulnerable = false
		u.acts_available = 4
		u.stored_acts = 0
	for f in foes:
		f.acts_available = 0


func _grant(id: String, n: int = 1) -> void:
	var d := {}
	d[id] = n
	SurvivalState.patch(d)


# ------------------------------------------------------------------ individual items

func _test_desert_dates() -> void:
	_reset_units()
	_grant("desert_dates", 1)
	var atk_before := ally.effective_atk()
	_check(await _use_item("desert_dates", ally), "Desert Dates usable via ITEM menu")
	_check(int(SurvivalState.data().desert_dates) == 0, "Desert Dates consumed once")
	_check(ally.atk_stages.size() == 1, "Desert Dates adds +1 ATK stage")
	_check(ally.effective_atk() > atk_before, "Desert Dates raises effective ATK")
	# O estágio dura o round atual + o próximo: só cai no fim do próximo round.
	b._expire_stages(null)
	_check(ally.atk_stages.size() == 1, "Desert Dates survives the end of the current round")
	b.state.round_number += 1
	b._expire_stages(null)
	_check(ally.atk_stages.size() == 0, "Desert Dates stage expires at the end of the next round")
	b.state.round_number -= 1


func _test_barley_cake() -> void:
	_reset_units()
	_grant("barley_cake", 1)
	var def_before := ally.effective_def()
	var mef_before := ally.effective_mef()
	_check(await _use_item("barley_cake", ally), "Barley Cake usable via ITEM menu")
	_check(int(SurvivalState.data().barley_cake) == 0, "Barley Cake consumed once")
	_check(ally.def_round_stages.size() == 1 and ally.mef_stages.size() == 1, "Barley Cake adds one DEF and one MEF stage")
	_check(ally.effective_def() > def_before and ally.effective_mef() > mef_before, "Barley Cake raises both effective defenses")
	b._expire_stages(null)
	_check(ally.def_round_stages.is_empty() and ally.mef_stages.is_empty(), "Barley Cake stages end with the current round")
	_check(ally.effective_def() == def_before and ally.effective_mef() == mef_before, "Barley Cake stats return after expiry")


func _test_djed_amulet() -> void:
	_reset_units()
	_grant("djed_amulet", 1)
	_check(await _use_item("djed_amulet", ally), "Djed Amulet usable via ITEM menu")
	_check(ally.has_status(&"sturdy"), "Djed Amulet grants STURDY")
	_check(int(SurvivalState.data().djed_amulet) == 0, "Djed Amulet consumed once")
	# D-139: STURDY absorve um efeito debilitante e quebra.
	_check(SkillFx.try_block_debilitating(ally, &"blind"), "Djed STURDY blocks a debilitating effect")
	_check(not ally.has_status(&"sturdy"), "Blocking consumes Djed STURDY")
	# A duração é o fim do round atual: 1 tick.
	_reset_units()
	_grant("djed_amulet", 1)
	await _use_item("djed_amulet", ally)
	SkillFx.tick(ally)
	_check(not ally.has_status(&"sturdy"), "Djed STURDY expires at the end of the current round")


func _test_myrrh_oil() -> void:
	_reset_units()
	ally.current_sp = 20
	_grant("myrrh_oil", 1)
	var agi_before := ally.effective_agi()
	var sp_base_before := ally.sp_base()
	_check(await _use_item("myrrh_oil", ally), "Myrrh Oil usable via ITEM menu")
	_check(int(SurvivalState.data().myrrh_oil) == 0, "Myrrh Oil consumed once")
	_check(ally.current_sp == 26, "Myrrh Oil grants +6 temporary SP (got %d)" % ally.current_sp)
	_check(ally.effective_agi() == agi_before + 4, "Myrrh Oil grants +4 AGI")
	_check(ally.sp_base() == sp_base_before, "Myrrh Oil never changes permanent SP base")
	b._expire_stages(null)
	_check(ally.current_sp == 26 and ally.effective_agi() == agi_before + 4,
			"Myrrh SP/AGI survive the end of the current round")
	b.state.round_number += 1
	b._expire_stages(null)
	_check(ally.current_sp == 20 and ally.effective_agi() == agi_before, "Myrrh SP/AGI leave together next round")
	_check(ally.sp_base() == sp_base_before, "expiry leaves no permanent SP/AGI gain")
	b.state.round_number -= 1


func _test_black_kohl() -> void:
	_reset_units()
	var foe := foes[0]
	_grant("black_kohl", 1)
	var wide := BattleMath.unit_blast_half(foe, hero, false)
	_check(await _use_item("black_kohl", foe), "Black Kohl usable via ITEM menu")
	_check(foe.has_status(&"blind"), "Black Kohl applies BLIND")
	var narrow := BattleMath.unit_blast_half(foe, hero, false)
	_check(narrow < wide, "BLIND really narrows the foe's BLAST/POINT window (%.3f -> %.3f)" % [wide, narrow])
	SkillFx.tick(foe)
	_check(not foe.has_status(&"blind"), "Black Kohl BLIND expires at the end of the current round")


func _test_bitumen_jar() -> void:
	_reset_units()
	var foe := foes[0]
	foe.stats.agi = 99
	hero.stats.agi = 1
	_grant("bitumen_jar", 1)
	_check(b.state._faster_first(foe, hero), "fast un-slowed foe acts before the hero")
	_check(await _use_item("bitumen_jar", foe), "Bitumen Jar usable via ITEM menu")
	_check(foe.has_status(&"slow") and foe.slow_ends_round, "Bitumen Jar applies SLOW until round end")
	_check(not b.state._faster_first(foe, hero), "SLOW really sends the foe behind the hero")
	b.state.end_round()
	_check(not foe.has_status(&"slow"), "Bitumen SLOW ends with the round")


func _test_natron_salt() -> void:
	_reset_units()
	var foe := foes[0]
	_grant("natron_salt", 1)
	foe.atk_stages.append({"round": b.state.round_number, "owner": foe.id})
	foe.mak_stages.append({"round": b.state.round_number, "owner": foe.id})
	foe.def_stages.append(2)
	foe.def_round_stages.append({"round": b.state.round_number, "owner": foe.id})
	foe.mef_stages.append({"round": b.state.round_number, "owner": foe.id})
	foe.agi_buffs.append({"round": b.state.round_number, "owner": foe.id, "amount": 3})
	foe.apply_sturdy(15, 2, true)
	foe.mends.append(2)
	foe.regen_rounds = 2
	foe.next_attack_high_speed = true
	foe.gevurah_bonus = 0.2
	foe.haganah = {"round": b.state.round_number, "owner": foe.id}
	SkillFx.apply_status(foe, &"taunt", 2)
	SkillFx.apply_status(foe, &"zohar", 2)
	SkillFx.apply_status(foe, &"mekhat", 2)
	foe.mekhat_add = {&"atk": 3}
	foe.add_sp(5)
	foe.sp_buffs.append({"round": b.state.round_number, "owner": foe.id, "amount": 5})
	SkillFx.apply_status(foe, &"blind", 2)
	foe.tzaraat = true
	_check(await _use_item("natron_salt", foe), "Natron Salt usable via ITEM menu")
	_check(foe.atk_stages.is_empty() and foe.mak_stages.is_empty() and foe.def_stages.is_empty()
			and foe.def_round_stages.is_empty() and foe.mef_stages.is_empty() and foe.agi_buffs.is_empty(),
			"Natron dispels every stackable positive stage")
	_check(not foe.has_status(&"sturdy") and foe.mends.is_empty() and foe.regen_rounds == 0
			and not foe.next_attack_high_speed and foe.gevurah_bonus == 0.0,
			"Natron dispels STURDY, mends, regen, high speed and Gevurah")
	_check(foe.haganah.is_empty() and not foe.has_status(&"taunt") and not foe.has_status(&"zohar")
			and not foe.has_status(&"mekhat") and foe.sp_buffs.is_empty(),
			"Natron dispels shields, taunt, Zohar, Mekhat and temporary SP")
	_check(foe.has_status(&"blind"), "Natron does not remove a negative condition")
	_check(foe.tzaraat, "Natron does not remove an intrinsic trait")
	# Sem buff positivo: não gasta.
	_reset_units()
	_grant("natron_salt", 1)
	_check(not await _use_item("natron_salt", foe), "Natron refuses a target with no positive buff")
	_check(int(SurvivalState.data().natron_salt) == 1, "refused Natron keeps the item")


func _test_broken_sistrum() -> void:
	_reset_units()
	var foe := foes[0]
	_grant("broken_sistrum", 1)
	_check(await _use_item("broken_sistrum", foe), "Broken Sistrum usable via ITEM menu")
	_check(foe.is_silenced(), "Broken Sistrum applies SILENCE")
	_check(b._silence_blocks(foe, &"ignoma"), "SILENCE blocks a real magic cast")
	_check(not b._silence_blocks(foe, &"twin_fang"), "SILENCE does not block a physical skill")
	SkillFx.tick(foe)
	_check(not foe.is_silenced(), "SILENCE expires at the end of the current round")


func _test_pitch_vessel() -> void:
	_reset_units()
	_grant("pitch_vessel", 1)
	var hp_before: Array[int] = []
	for f in foes:
		hp_before.append(f.current_hp)
	_check(await _use_item("pitch_vessel", null), "Pitch Vessel usable via ITEM menu")
	_check(int(SurvivalState.data().pitch_vessel) == 0, "Pitch Vessel consumed once")
	var total := 0
	for i in foes.size():
		var dealt := hp_before[i] - foes[i].current_hp
		total += dealt
		_check(dealt == 40, "Pitch Vessel deals exactly 40 to enemy %d (got %d)" % [i + 1, dealt])
	_check(total == 120, "Pitch Vessel total is 120 across 3 enemies (got %d)" % total)
	# Mata parte do grupo e, depois, o combate inteiro.
	_reset_units()
	_grant("pitch_vessel", 1)
	foes[0].current_hp = 10
	foes[1].current_hp = 10
	foes[2].current_hp = 500
	_check(await _use_item("pitch_vessel", null), "Pitch Vessel usable when it kills part of the group")
	_check(foes[0].current_hp == 0 and foes[1].current_hp == 0, "Pitch Vessel kills the low-HP enemies")
	_check(foes[2].current_hp == 460, "the surviving enemy still takes exactly 40")
	_check(not b.state.is_over(), "the battle continues while one enemy lives")
	_reset_units()
	_grant("pitch_vessel", 1)
	for f in foes:
		f.current_hp = 10
	_check(await _use_item("pitch_vessel", null), "Pitch Vessel usable as the finishing move")
	_check(foes[0].current_hp == 0 and foes[1].current_hp == 0 and foes[2].current_hp == 0,
			"Pitch Vessel kills every eligible enemy once")
	_check(b.state.is_over(), "Pitch Vessel can end the battle")


func _test_scorpion_seal() -> void:
	_reset_units()
	var foe := foes[0]
	_grant("scorpion_seal", 1)
	var hp_before := foe.current_hp
	_check(await _use_item("scorpion_seal", foe), "Scorpion Seal usable via ITEM menu")
	_check(foe.venom_stacks == 3, "Scorpion Seal applies exactly 3 VENO (got %d)" % foe.venom_stacks)
	_check(foe.current_hp == hp_before, "Scorpion Seal deals no initial damage")
	# O sistema existente cobra depois; a primeira ação após a aplicação é a graça do item.
	b._global_action_done()
	_check(foe.current_hp == hp_before, "the VENO system does not bill the application action")
	b._global_action_done()
	_check(foe.current_hp == hp_before - 3, "VENO charges 3 on the following action (got %d)" % (hp_before - foe.current_hp))


func _test_flint_shard() -> void:
	_reset_units()
	var foe := foes[0]
	_grant("flint_shard", 2)
	foe.passive_stance = false
	var hp_before := foe.current_hp
	_check(await _use_item("flint_shard", foe), "Flint Shard usable via ITEM menu")
	_check(foe.current_hp == hp_before - 12, "Flint Shard deals 12 to a non-vulnerable target")
	# Vulnerabilidade verificada na resolução (stance passiva é o caso real de PASS/ITEM/DEFEND).
	foe.passive_stance = true
	hp_before = foe.current_hp
	_check(await _use_item("flint_shard", foe), "Flint Shard usable again")
	_check(foe.current_hp == hp_before - 30, "Flint Shard deals 30 to a vulnerable target (got %d)" % (hp_before - foe.current_hp))
	_check(int(SurvivalState.data().flint_shard) == 0, "two Flint Shards consumed")


func _test_broken_ankh() -> void:
	_reset_units()
	_grant("broken_ankh", 2)
	ally.venom_stacks = 3
	ally.venom_clouds.append(2)
	ally.bleeds.append(2)
	ally.burns.append(2)
	ally.paralyzed_acts = 1
	ally.trapped_actions = 2
	ally.weaken_mef_penalty = 4
	ally.weaken_mak_penalty = 3
	ally.seshen_magi_penalty = 2
	ally.sun_mark_hits = 2
	SkillFx.apply_status(ally, &"blind", 2)
	SkillFx.apply_status(ally, &"silence", 2)
	SkillFx.apply_status(ally, &"slow", 2)
	ally.slow_ends_round = true
	SkillFx.apply_status(ally, &"drowsy", 2)
	ally.tzaraat = true
	var hp := ally.current_hp
	var en := ally.current_en
	var pp := ally.current_pp
	_check(await _use_item("broken_ankh", ally), "Broken Ankh usable as an ITEM action")
	_check(ally.venom_stacks == 0 and ally.venom_clouds.is_empty() and ally.bleeds.is_empty() and ally.burns.is_empty(),
			"Broken Ankh clears burns/bleeds/venom clouds/VENO")
	_check(not ally.has_status(&"blind") and not ally.has_status(&"silence") and not ally.has_status(&"slow")
			and not ally.has_status(&"drowsy") and ally.paralyzed_acts == 0 and ally.trapped_actions == 0,
			"Broken Ankh clears dissipable negative conditions and action locks")
	_check(ally.weaken_mef_penalty == 0 and ally.weaken_mak_penalty == 0
			and ally.seshen_magi_penalty == 0 and ally.sun_mark_hits == 0,
			"Broken Ankh clears dispelled whole debuffs")
	_check(ally.current_hp == hp and ally.current_en == en and ally.current_pp == pp, "Broken Ankh restores no HP/EN/PP")
	_check(ally.tzaraat, "Broken Ankh preserves an intrinsic condition")
	_check(int(SurvivalState.data().broken_ankh) == 1, "Broken Ankh consumed exactly one")
	# Reação: o custo continua 1 ACT e o item entra no menu de reação.
	_reset_units()
	ally.acts_available = 1
	SkillFx.apply_status(ally, &"blind", 2)
	_check(b._commands(ally, true).has("ITEM"), "ITEM is offered as a reaction command")
	var acts_before := ally.acts_available
	_check(await _use_item("broken_ankh", ally, true, ally), "Broken Ankh usable as a reaction")
	_check(not ally.has_status(&"blind"), "reaction Broken Ankh cleanses")
	_check(ally.acts_available == acts_before - 1, "Broken Ankh reaction costs exactly 1 ACT")


func _test_invalid_flows() -> void:
	_reset_units()
	# Zero quantidade: o menu não lista o item e nada é gasto.
	SurvivalState.patch({"desert_dates": 0})
	_check(not await _use_item("desert_dates", ally), "zero-count item cannot be used")
	_check(int(SurvivalState.data().desert_dates) == 0, "zero-count item stays zero")
	# Alvo morto: falha sem consumir.
	_grant("desert_dates", 1)
	ally.current_hp = 0
	var acts_before := hero.acts_available
	_check(not await b._execute_item_effect(hero, "desert_dates", SurvivalData.shop_item("desert_dates"), ally, false),
			"dead target is refused")
	_check(int(SurvivalState.data().desert_dates) == 1 and hero.acts_available == acts_before,
			"dead target keeps item and ACT")
	ally.current_hp = 500
	# Sem ACT: não consome.
	hero.acts_available = 0
	_check(not await b._execute_item_effect(hero, "desert_dates", SurvivalData.shop_item("desert_dates"), ally, false),
			"no ACT refuses the item")
	_check(int(SurvivalState.data().desert_dates) == 1, "no ACT keeps the item")
	# Cancelar a seleção não consome.
	hero.acts_available = 4
	var done := [false, false]
	var call := func() -> void:
		var ok: bool = await b._execute_command(hero, "ITEM")
		done[0] = true
		done[1] = ok
	call.call()
	for _i in 200:
		if b.hud != null and b.hud.mode == "item":
			b.cancel_item()
		if done[0]:
			break
		await process_frame
	_check(not bool(done[1]) and int(SurvivalState.data().desert_dates) == 1, "cancelling the item menu spends nothing")
	b.hud.mode = "busy"
	# Reserva de quantidade: dois itens na fila não podem passar do que existe.
	SurvivalState.patch({"desert_dates": 2})
	var old_planned: Array[Dictionary] = b._planned_skills.duplicate()
	var old_index: int = b._exec_index
	b._planned_skills.clear()
	b._planned_skills.append({"item": "desert_dates"})
	b._planned_skills.append({"item": "desert_dates"})
	b._exec_index = -1
	_check(b._item_free("desert_dates") == 0, "two queued items reserve both copies")
	b._planned_skills.clear()
	b._planned_skills.append_array(old_planned)
	b._exec_index = old_index
	# Separação de contextos: só item de mapa não abre ITEM na batalha.
	for id in SurvivalData.items_in_context("battle"):
		var zero := {}
		zero[id] = 0
		SurvivalState.patch(zero)
	SurvivalState.patch({"blood_scarab": 1})
	_check(not b._commands(hero).has("ITEM"), "battle hides ITEM when only map items exist")
	SurvivalState.patch({"desert_dates": 1})
	_check(b._commands(hero).has("ITEM"), "battle shows ITEM with a battle item")
	# Menu cheio: os 12 consumíveis de combate cabem na janela, sem sair da tela.
	var all_battle := {}
	for id in SurvivalData.items_in_context("battle"):
		all_battle[id] = 0
	for id in ["desert_dates", "barley_cake", "djed_amulet", "myrrh_oil", "black_kohl", "bitumen_jar",
			"natron_salt", "broken_sistrum", "pitch_vessel", "scorpion_seal", "flint_shard", "broken_ankh"]:
		all_battle[id] = 1
	SurvivalState.patch(all_battle)
	var menu_done := [false]
	var menu_call := func() -> void:
		var ignored: bool = await b._execute_command(hero, "ITEM")
		menu_done[0] = true
	menu_call.call()
	var saw_twelve := false
	for _i in 300:
		if b.hud != null and b.hud.mode == "item":
			saw_twelve = b.item_ids.size() == 12
			var rect: Rect2 = b.hud.menu_rect(12)
			_check(rect.position.y >= 0.0 and rect.end.y <= 416.0 and rect.size.x > 0.0,
					"12-item battle menu stays inside the 544x416 screen")
			b.cancel_item()
		if menu_done[0]:
			break
		await process_frame
	_check(saw_twelve, "battle menu lists all 12 new combat consumables")
	b.hud.mode = "busy"
	# Um kind sem resolvedor devolve item e ACT (defesa contra regressão).
	SurvivalState.patch({"blood_scarab": 1})
	var fake := {"id": "fake", "name": "FAKE", "kind": "unknown_kind", "amount": 0}
	hero.acts_available = 4
	var acts0 := hero.acts_available
	# Não usa item real: a função devolve false sem tocar na bolsa.
	_check(not await b._execute_item_effect(hero, "desert_dates", fake, ally, false),
			"unknown resolver refuses safely")
	hero.acts_available = acts0


func _teardown() -> void:
	if b != null and is_instance_valid(b):
		b.queue_free()
		await process_frame
	BattleUnit.damage_multiplier = BattleUnit.DAMAGE_MULTIPLIER_DEFAULT
	SurvivalState.clear()
	SANDBOX.end()
