extends SceneTree
## D-241: grava UM vídeo por consumível, pelo fluxo real do jogo.
## Uso:
##   Godot --path . --resolution 816x624 --fixed-fps 30 \
##     --write-movie captures/d241_videos/<id>.avi --script res://tools/record_d241_item.gd -- <id>
## Depois: ffmpeg -y -i <avi> -c:v libx264 -pix_fmt yuv420p -movflags +faststart <mp4>
## Saves isolados num arquivo temporário por processo.

const OUT_DIR := "res://captures/d241_videos/"
const BATTLE_ITEMS := ["desert_dates", "barley_cake", "djed_amulet", "myrrh_oil", "black_kohl",
	"bitumen_jar", "natron_salt", "broken_sistrum", "pitch_vessel", "scorpion_seal",
	"flint_shard", "broken_ankh"]

var item_id := ""
var b: Control
var w: Control
var hero: BattleUnit
var ally: BattleUnit
var foes: Array[BattleUnit] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	item_id = String(args[0]) if not args.is_empty() else "desert_dates"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	SurvivalState.SAVE_PATH = "user://record_d241_%d.json" % OS.get_process_id()
	if BATTLE_ITEMS.has(item_id):
		await _record_battle_item(item_id)
	elif item_id == "heart_scarab":
		await _record_heart_scarab()
	elif item_id == "merchants_weight":
		await _record_merchants_weight()
	elif item_id == "pomegranate_offering":
		await _record_pomegranate()
	elif item_id == "tyet_knot":
		await _record_tyet()
	elif item_id == "debtors_seal":
		await _record_debtors_seal()
	else:
		await _record_map_item(item_id)
	SurvivalState.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalState.SAVE_PATH))
	quit(0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


# ------------------------------------------------------------------ batalha

func _new_battle(encounter: String, extra: Dictionary = {}, reset_state: bool = true,
		clear_status: bool = true) -> void:
	if reset_state:
		SurvivalState.reset()
	var ally_member := SurvivalAllies.new_member("m1", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 3)
	ally_member["hp"] = 500
	ally_member["en"] = 40
	var base := {
		"seed": 1, "encounter_id": encounter, "encounter_instance": encounter,
		"party": [ally_member],
		"gains": {"max_hp": 200, "max_en": 40, "atk": 0, "mak": 0, "defense": 40, "mef": 40, "agi": 40},
	}
	for id in BATTLE_ITEMS:
		base[id] = 1
	for k in extra.keys():
		base[k] = extra[k]
	SurvivalState.patch(base)
	BattleUnit.damage_multiplier = 1.0
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	await _wait_plan()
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
		f.acts_available = 0
		f.stored_acts = 0
	if clear_status:
		_clear_statuses()
	b._refresh_all()


## Limpa status incidentais (o inimigo pode ter agido antes do primeiro plano) para o vídeo
## mostrar apenas o efeito do consumível.
func _clear_statuses() -> void:
	for u: BattleUnit in [hero, ally] + foes:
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


func _wait_plan(limit: int = 1200) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode == "plan" and b.active_actor == b._fallen:
			return true
		if b.hud != null and b.hud.mode == "plan":
			b.submit_plan(b._plan_options.find("PASS"))
		elif b.hud != null and b.hud.mode == "react":
			b.answer_reaction(false)
		elif b.hud != null and b.hud.mode in ["continue", "announce"]:
			b.proceed()
		elif b.hud != null and b.hud.mode == "timing" and b.rhythm._running:
			b.rhythm.press()
		elif b.hud != null and b.hud.mode == "counter":
			b.handle_confirm()
		await process_frame
	return false


func _use_battle_item(id: String, target: BattleUnit) -> void:
	hero.acts_available = 4
	hero.turn_open_acts = 4
	hero.turn_acted = false
	b.turn_owner = hero
	b.hud.mode = "plan"
	var done := [false, false]
	var call := func() -> void:
		var ok: bool = await b._execute_command(hero, "ITEM")
		done[0] = true
		done[1] = ok
	call.call()
	var item_done := false
	var target_done := false
	for _i in 1500:
		if b.hud != null and b.hud.mode == "item" and not item_done:
			var at: int = b.item_ids.find(id)
			if at >= 0:
				b.hud.command_index = at
				b._refresh_all()
				await _wait(1.6)
				if b.hud != null and b.hud.mode == "item":
					b.submit_item(at)
					item_done = true
		elif b.hud != null and b.hud.mode == "target" and not target_done:
			var units: Array = b.target_units()
			var at: int = units.find(target)
			if at >= 0:
				b.hud.target = at
				b._refresh_all()
				await _wait(1.5)
				if b.hud != null and b.hud.mode == "target":
					b.submit_target(at)
					target_done = true
		if done[0]:
			break
		await process_frame
	b.hud.mode = "busy"
	b._refresh_all()
	await _wait(2.8)


func _prep_targets(id: String) -> BattleUnit:
	match id:
		"natron_salt":
			var f := foes[0]
			f.atk_stages.append({"round": b.state.round_number, "owner": f.id})
			f.apply_sturdy(15, 2, true)
			f.mends.append(2)
			SkillFx.apply_status(f, &"blind", 2)
			return f
		"broken_ankh":
			SkillFx.apply_status(ally, &"blind", 2)
			SkillFx.apply_status(ally, &"silence", 2)
			SkillFx.apply_status(ally, &"slow", 2)
			ally.venom_stacks = 3
			ally.bleeds.append(2)
			ally.burns.append(2)
			return ally
		"flint_shard":
			foes[0].passive_stance = true
			return foes[0]
		"black_kohl", "bitumen_jar", "broken_sistrum", "scorpion_seal":
			return foes[0]
		"pitch_vessel":
			return null
		_:
			return ally


func _record_battle_item(id: String) -> void:
	await _new_battle("beelzebub")
	var target := _prep_targets(id)
	# Antes do menu, uma pausa para o palco e os cartões.
	await _wait(1.2)
	await _use_battle_item(id, target)
	await _wait(1.2)


# ------------------------------------------------------------------ mapa

func _new_world(extra: Dictionary = {}) -> void:
	SurvivalState.reset()
	var base := {"seed": 7, "macca": 500}
	for k in extra.keys():
		base[k] = extra[k]
	SurvivalState.patch(base)
	w = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	await _wait(1.5)


func _select_bag_item(id: String) -> void:
	w.toggle_menu()
	await _wait(0.4)
	var rows: Array[Dictionary] = w.menu_rows()
	for i in rows.size():
		if String(rows[i].get("id", "")) == id:
			w.menu_index = i
			break
	w._redraw()
	await _wait(1.6)
	w.confirm_menu()
	await _wait(2.2)


func _record_map_item(id: String) -> void:
	var extra := {}
	extra[id] = 1
	if id == "lunar_shard":
		extra["moon_steps"] = 7 * SurvivalFortune.MOON_STEPS - 5
	await _new_world(extra)
	if id == "waystone_scarab":
		await _record_waystone()
	elif id == "blood_scarab":
		await _record_blood()
	elif id == "lunar_shard":
		await _record_lunar()
	await _wait(1.0)


func _record_waystone() -> void:
	var ws: Dictionary = {}
	for candidate in w.waystones:
		if not bool((candidate as Dictionary).get("sanctuary", false)):
			ws = candidate
			break
	if ws.is_empty():
		await _wait(3.0)
		return
	SurvivalState.patch({"activated_waystones": [String(ws.id)]})
	await _select_bag_item("waystone_scarab")
	await _wait(0.6)
	var opts: Array[Dictionary] = w.waystone_options()
	var at := 0
	for i in opts.size():
		if String(opts[i].id) == String(ws.id):
			at = i
			break
	w.waystone_index = at
	w._redraw()
	await _wait(1.8)
	w.confirm_waystone()
	await _wait(3.2)
	if w.menu_open:
		w.toggle_menu()
	await _wait(2.0)


func _record_blood() -> void:
	var regular: Dictionary = {}
	for e in w.enemies.entries:
		if not bool(e.get("warden", false)) and not bool(e.get("ghoul", false)) and not e.has("fight"):
			regular = e
			break
	if regular.is_empty():
		w.spawn_enemy()
		for e in w.enemies.entries:
			if not bool(e.get("warden", false)) and not bool(e.get("ghoul", false)) and not e.has("fight"):
				regular = e
				break
	if regular.is_empty():
		await _wait(3.0)
		return
	regular["cell"] = w.cell + Vector2i(1, 0)
	regular["stun"] = 0
	await _select_bag_item("blood_scarab")
	await _wait(0.6)
	w.toggle_menu()
	await _wait(0.6)
	w.cell = regular.cell
	w._snap_to_state()
	w._map_cell(w.cell)
	await _wait(1.2)
	w._resolve_player_step()
	await _wait(2.4)


func _record_lunar() -> void:
	await _select_bag_item("lunar_shard")
	await _wait(0.6)
	w.toggle_menu()
	await _wait(2.8)


# ------------------------------------------------------------------ loja

func _record_merchants_weight() -> void:
	await _new_world({"merchants_weight": 1, "shop_rerolls": {"1": 2}})
	w.open_shop()
	var rows: Array[Dictionary] = w.shop_rows()
	var at := 0
	for i in rows.size():
		if String(rows[i].get("kind", "")) == "free_reroll":
			at = i
			break
	w.shop_index = at
	w._redraw()
	await _wait(2.2)
	w.confirm_shop()
	await _wait(3.0)


# ------------------------------------------------------------------ Heart Scarab

func _record_heart_scarab() -> void:
	await _new_battle("beelzebub")
	SurvivalState.patch({"heart_scarab": 1})
	var old: Array[Dictionary] = [{"kind": "stat", "stat": &"atk", "amount": 1,
		"rarity": "COMMON", "label": "+1 ATK"}]
	var reroll := func() -> Array:
		return [{"kind": "stat", "stat": &"agi", "amount": 2, "rarity": "RARE", "label": "+2 AGI"}]
	var done := [false]
	var call := func() -> void:
		await b._wait_absorb_choice(old, "ABSORPTION REWARD", [], reroll)
		done[0] = true
	call.call()
	for _i in 300:
		if b.hud != null and b.hud.mode == "absorb_choice":
			break
		await process_frame
	await _wait(1.8)
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	b._input(key)
	await _wait(2.2)
	var key2 := InputEventKey.new()
	key2.keycode = KEY_Z
	key2.pressed = true
	b._input(key2)
	await _wait(1.0)
	for _i in 200:
		if done[0]:
			break
		await process_frame
	await _wait(1.0)


# ------------------------------------------------------------------ Pomegranate

func _record_pomegranate() -> void:
	var chosen_seed := 1
	var chosen_n := 0
	for candidate in range(1, 600):
		for n in range(0, 200):
			var rng := RandomNumberGenerator.new()
			rng.seed = (absi(candidate) + n * 2_750_159 + 41) % 2147483647
			var roll := rng.randf()
			if roll >= 0.25 and roll < 0.45:
				chosen_seed = candidate
				chosen_n = n
				break
		if chosen_n > 0:
			break
	await _new_world({"pomegranate_offering": 1, "seed": chosen_seed, "moon_steps": 48})
	await _select_bag_item("pomegranate_offering")
	await _wait(0.8)
	w.toggle_menu()
	await _wait(0.6)
	w.queue_free()
	await _wait_frames(4)
	w = null
	await _new_battle("beelzebub", {"seed": chosen_seed, "battles": chosen_n, "moon_steps": 48}, false)
	await _wait(1.2)
	var run := func() -> void:
		await b._offer_flow()
	run.call()
	for _i in 600:
		if b.offer_open:
			break
		await process_frame
	await _wait(3.2)
	if b.offer_open:
		b.answer_offer(false)
	await _wait(1.2)


# ------------------------------------------------------------------ Tyet

func _record_tyet() -> void:
	await _new_world({"tyet_knot": 1})
	await _select_bag_item("tyet_knot")
	await _wait(0.8)
	w.toggle_menu()
	await _wait(0.6)
	w.queue_free()
	await _wait_frames(4)
	w = null
	await _new_battle("beelzebub", {"tyet_battle": true, "tyet_armed": false}, false, false)
	await _wait(3.0)
	b._refresh_all()
	await _wait(1.2)


# ------------------------------------------------------------------ Debtor's Seal

func _record_debtors_seal() -> void:
	await _new_world({"debtors_seal": 1})
	await _select_bag_item("debtors_seal")
	await _wait(0.8)
	w.toggle_menu()
	await _wait(0.6)
	w.queue_free()
	await _wait_frames(4)
	w = null
	await _new_battle("beelzebub", {"stratum": 3, "authored_second": true,
		"cell": [SurvivalStrata.entrance(3, true).x, SurvivalStrata.entrance(3, true).y],
		"macca": 100, "debtor_seal_armed": true, "debtors_seal": 1}, false)
	if foes.is_empty():
		return
	var foe := foes[0]
	b._gilded_roles[foe.id] = &"thief"
	b._gilded_theft_key = "record_d241"
	b.encounter_ids.assign([String(foe.kind)])
	b._gilded_turns.clear()
	b._gilded_stolen.clear()
	b._gilded_thief_after_turn(foe)
	b._append_log("The seal shatters; the ledger keeps the prior debt.")
	b._refresh_all()
	await _wait(3.2)
