extends SceneTree
## D-182 (criador 2026-11-28): prova das correções mecânicas da Parte 2.
## 1) FLEE/PARTY só no primeiro comando do turno (inclusive com a fila do plano) ·
## 2) alvo único vivo não pede confirmação · 3) projeção do mash termina no resultado e
## falha com aperto mostra RESIST · 4) tentativa de absorção impede oferta ·
## 10) só o grupo principal equipa relíquias (estado e save).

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


func _wait_mode(b: Control, wanted: String, limit: int = 240) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode == wanted:
			return true
		if b.hud != null and b.hud.mode == "react" and wanted != "react":
			b.handle_back()
		if b.hud != null and b.hud.mode in ["continue", "announce"] and wanted not in ["continue", "announce"]:
			b.proceed()
		await process_frame
	return false


func _run() -> void:
	ProgressStore.save_path_override = "user://test_d145_guard.json"
	ProgressStore.clear()
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "encounter_id": "pixie", "encounter_instance": "pixie",
		"macca": 400})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	_check(await _wait_mode(b, "plan"), "battle reaches the planning menu")

	# 1) FLEE/PARTY apenas no primeiro comando do bloco.
	var fallen: BattleUnit = b._fallen
	_check(fallen.turn_open_acts == fallen.acts_available and fallen.acts_available >= 2 \
			and not fallen.turn_acted, "start_round records the opening acts")
	var first: Array[String] = b._commands(fallen, false)
	_check(first.has("FLEE") and first.has("PARTY"), "FLEE and PARTY show on the first act")
	_check(fallen.spend_act(), "the first command spends an act")
	var later: Array[String] = b._commands(fallen, false)
	_check(not later.has("FLEE") and not later.has("PARTY"), "FLEE and PARTY are gone on later acts")
	fallen.grant_acts(1)
	var restored: Array[String] = b._commands(fallen, false)
	_check(not restored.has("FLEE") and not restored.has("PARTY"),
			"acts granted back never reopen FLEE/PARTY")
	# D-182: um comando já comprometido na fila também encerra o "primeiro comando".
	b._planned.append(0)
	var queued: Array[String] = b._commands(fallen, false)
	_check(not queued.has("FLEE") and not queued.has("PARTY"), "a queued command hides FLEE/PARTY")
	b._planned.clear()
	# Um novo round tem de liberar o primeiro comando de novo.
	var probe_stats := UnitStats.new()
	probe_stats.max_hp = 10
	var probe := BattleUnit.new(&"probe", "PROBE", probe_stats, true)
	probe.stored_acts = 2
	probe.turn_open_acts = 0
	probe.turn_acted = true
	var probe_state := BattleState.new()
	probe_state.add_unit(probe)
	probe_state.start_round()
	_check(not probe.turn_acted and probe.acts_available == probe.turn_open_acts,
			"a new round clears turn_acted and reopens the first act")

	# 2) alvo único vivo não pede confirmação (mesmo com um caído na lista).
	var dead := BattleUnit.new(&"dead_foe", "DEAD", UnitStats.new(), false)
	dead.current_hp = 0
	b.hud.opponents.append(dead)
	var picked: BattleUnit = await b._wait_target("enemy")
	_check(picked != null and picked.is_alive() and b.hud.mode != "target",
			"single living target is chosen without a confirmation menu")
	b.hud.opponents.erase(dead)

	# 4) alvo de absorção (mesmo com falha) nunca entra na oferta de recrutamento.
	var foe: BattleUnit = null
	for u in b.state.units:
		if not u.is_player and not u.absorbed and u.is_alive():
			foe = u
			break
	_check(foe != null, "there is a living foe for the offer test")
	if foe != null:
		_check(b.offer_pool().has(foe), "foe is eligible before any absorption attempt")
		foe.absorb_attempted = true
		_check(not b.offer_pool().has(foe), "failed absorption attempt removes the foe from the offer pool")

		# 3) a projeção do mash termina no resultado; sem aperto não há "RESIST".
		var fx = b.absorb_fx
		fx.mash_target = foe
		fx.mash_presses = 5
		fx.fail_at = -99.0
		b._on_absorb_result(b._fallen, foe, {"presses": 0, "absorbed": false})
		_check(fx.mash_presses == 0 and fx.fail_at == -99.0,
				"no presses: projection stops and no RESIST")
		fx.mash_presses = 5
		b._on_absorb_result(b._fallen, foe, {"presses": 3, "absorbed": false})
		_check(fx.mash_presses == 0 and fx.fail_at != -99.0,
				"a resisted attempt stops the projection and shows RESIST")
		fx.reset_mash()
		_check(fx.fail_at == -99.0, "a new mash clears the previous RESIST")

	# 4) o override do Survival não chama super: tem de marcar a tentativa ele próprio.
	if foe != null:
		foe.absorb_attempted = false
		b._perform_absorption(b._fallen, foe)
		_check(foe.absorb_attempted, "Survival marks the attempt before the mash")
		# Fecha o mash sem depender do relógio (a janela dura 2 s).
		b._mash_count = BattleMath.ABSORB_MAX_PRESSES - 1
		b.register_mash_press()
	b.queue_free()
	await process_frame

	# 10) painel de relíquias: Fallen + grupo principal, nunca a reserva.
	SurvivalState.reset()
	var members: Array = []
	for i in 2:
		members.append(SurvivalAllies.new_member("u%d" % (i + 1), "pixie",
			SurvivalAllies.stats_like_battle("pixie", 70), 7))
	SurvivalState.patch({"party": [members[0]], "reserve": [members[1]]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 8:
		await process_frame
	var wearers: Array[Dictionary] = w.relic_wearers()
	_check(wearers.size() == 2, "relic panel has Fallen + 1 party member (got %d)" % wearers.size())
	_check(not wearers.any(func(x: Dictionary) -> bool: return String(x.who) == "u2"),
			"reserved ally never appears as a relic wearer")
	w.queue_free()
	await process_frame

	# 10) o estado recusa equipar na reserva; o save antigo volta sem a reserva equipada.
	SurvivalState.patch({"relics": ["shard_of_urim"]})
	var r_uid := String(SurvivalState.reserve()[0].uid)
	SurvivalState.toggle_relic(r_uid, "shard_of_urim")
	_check((SurvivalState.find_member(r_uid).get("relics", []) as Array).is_empty(),
			"state refuses to equip a relic on a reserve member")
	(SurvivalState.reserve()[0] as Dictionary)["relics"] = ["shard_of_urim"]
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	_check(SurvivalState.load_from_file(), "a save with a reserve relic still loads")
	_check((SurvivalState.reserve()[0].get("relics", []) as Array).is_empty(),
			"load unequips relics from the reserve")
	_check((SurvivalState.data().get("relics", []) as Array).has("shard_of_urim"),
			"the unequipped relic is still in the collection")

	# 10) mover do grupo para a reserva devolve as relíquias (inclusive na troca de lugar).
	var p_uid := String(SurvivalState.party()[0].uid)
	_check(SurvivalState.move_member(p_uid), "party member moves to the reserve")
	SurvivalState.toggle_relic(p_uid, "shard_of_urim")  # reserva: recusado
	_check((SurvivalState.find_member(p_uid).get("relics", []) as Array).is_empty(),
			"a reserve member cannot equip even after moving")
	_check(SurvivalState.move_member(p_uid), "reserve member moves back to the party")
	SurvivalState.toggle_relic(p_uid, "shard_of_urim")
	_check((SurvivalState.find_member(p_uid).get("relics", []) as Array).has("shard_of_urim"),
			"party member equips a relic")
	var third: Dictionary = SurvivalAllies.new_member("u3", "pixie",
			SurvivalAllies.stats_like_battle("pixie", 70), 7)
	SurvivalState.add_member(third)
	_check(SurvivalState.party().size() == 2, "party is full for the swap test")
	_check(SurvivalState.move_member(r_uid, p_uid), "reserve member swaps with a party member")
	_check((SurvivalState.find_member(p_uid).get("relics", []) as Array).is_empty(),
			"the swapped-out party member returns the relics")
	_check(String(SurvivalState.find_member(r_uid).get("uid", "")) == r_uid
			and SurvivalState.party().any(func(m: Dictionary) -> bool: return String(m.uid) == r_uid),
			"the reserve member is now in the party")
	var fourth: Dictionary = SurvivalAllies.new_member("u4", "pixie",
			SurvivalAllies.stats_like_battle("pixie", 70), 7)
	fourth["relics"] = ["shard_of_urim"]
	_check(SurvivalState.add_member(fourth) == "reserve", "a new member with a full party goes to the reserve")
	_check((SurvivalState.find_member("u4").get("relics", []) as Array).is_empty(),
			"a member added straight to the reserve carries no relic")

	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	print("D-182 FIXES CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)
