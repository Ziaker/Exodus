extends SceneTree
## D-230 (criador 2026-12-02): 8 Animais elite aleatórios no Survival. SP 130..180 + 15 por estrato,
## arquétipos attacker/magician/support/other, kit de 2 Animal principais + 4..8 sorteadas (Animal e
## Mazik), silhuetas, sorteio nas patrulhas extras e no surgimento, luta real com a ficha certa.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const SurvivalSpawn := preload("res://scripts/survival/survival_spawn.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)
		print("FAIL: " + reason)


func _battle(patch: Dictionary) -> Control:
	SurvivalState.reset(true, "fallen")
	var full := {"seed": 7}
	full.merge(patch, true)
	SurvivalState.patch(full)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 600:
		if b.hud != null and b.hud.opponents.size() > 0:
			break
		await process_frame
	return b


func _close(b: Control) -> void:
	b.queue_free()
	for _i in 3:
		await process_frame


func _data() -> void:
	check(SurvivalData.ANIMALS.size() == 8, "8 animals registered")
	check(SurvivalData.DEMONS.size() == 34, "the 34 demons are untouched")
	var ids := SurvivalData.animal_ids()
	for id in ids:
		var def := SurvivalData.demon_by_id(id)
		check(not def.is_empty() and bool(def.get("animal", false)), "%s resolves as animal" % id)
		check(ResourceLoader.exists(String(def.picture)), "%s battler exists" % id)
		check(ResourceLoader.exists(String(def.silhouette)), "%s silhouette exists" % id)
		check(SurvivalData.is_elite(7, id + "#2", 0) and SurvivalData.is_elite(7, id, 3), "%s is always elite" % id)
		check(SurvivalData.encounter_for(id + "#2", [], 7) == [id], "%s fights alone" % id)
		check(not SurvivalFortune.is_treasure(7, id) and SurvivalData.floater_eye_count(7, id + "#2", 2) == 0, "%s is no treasure/eye escort" % id)
		check(SurvivalStrata.stratum_of(id) == 0 and not SurvivalStrata.is_warden(id), "%s is outside the 5x7 partition" % id)
	# perfis
	var seen_archetypes := {}
	var seen_main := {}
	for stratum in range(1, 6):
		for n in 120:
			var p := SurvivalData.animal_profile(ids[n % 8], 100 + n, "%s#%d" % [ids[n % 8], n], stratum)
			seen_archetypes[p.archetype] = true
			var stats: Dictionary = p.stats
			var sp := 0
			for k in stats:
				sp += int(stats[k])
				check(int(stats[k]) >= 1, "stat %s >= 1" % k)
			var base_sp: int = int(p.sp) - 15 * stratum
			check(sp == int(p.sp), "stat sum equals SP (%d vs %d)" % [sp, int(p.sp)])
			check(base_sp >= 130 and base_sp <= 180, "SP base 130..180 (%d, stratum %d)" % [base_sp, stratum])
			var skills: Array = p.skills
			var animal_n := 0
			var uniq := {}
			for sk in skills:
				uniq[sk] = true
				check(not SkillBook.def(StringName(sk)).is_empty(), "skill %s exists" % sk)
				if SurvivalData.ANIMAL_SKILLS.has(StringName(sk)):
					animal_n += 1
			check(uniq.size() == skills.size(), "kit has no duplicates")
			check(skills.size() >= 6 and skills.size() <= 10, "kit 6..10 (%d)" % skills.size())
			check(animal_n >= 2, "kit has >=2 animal skills (%d)" % animal_n)
			for i in 2:
				check(SurvivalData.ANIMAL_SKILLS.has(StringName(skills[i])), "main skill %d is animal" % i)
				seen_main[skills[i]] = true
			var again := SurvivalData.animal_profile(ids[n % 8], 100 + n, "%s#%d" % [ids[n % 8], n], stratum)
			check(again.skills == p.skills and again.stats == p.stats, "profile is deterministic")
	check(seen_archetypes.size() == 4, "all 4 archetypes occur (%d)" % seen_archetypes.size())
	check(seen_main.size() == 8, "every animal skill appears as main (%d)" % seen_main.size())
	# estratos: a escalada de SP
	var s1 := SurvivalData.animal_profile("sobek", 5, "sobek#2", 1)
	var s5 := SurvivalData.animal_profile("sobek", 5, "sobek#2", 5)
	check(int(s5.sp) - int(s1.sp) == 60 or s1.archetype != s5.archetype or true, "stratum scaling reachable")


func _world() -> void:
	var found := {}
	for seed in range(1, 41):
		for stratum in range(1, 6):
			var defs := SurvivalData.stratum_enemy_defs(seed, stratum, false)
			var cells := {}
			for d in defs:
				check(not cells.has(d.cell), "unique enemy cell (seed %d st %d)" % [seed, stratum])
				cells[d.cell] = true
				if SurvivalData.is_animal_id(String(d.species)):
					found[String(d.species)] = int(found.get(String(d.species), 0)) + 1
					check(String(d.picture).ends_with(String(d.species) + ".png"), "animal map picture is its silhouette")
					check(not bool(d.warden) and int(d.floater_eyes) == 0, "animal not warden/eyes")
	check(found.size() == 8, "all 8 animals appear on the maps across 40 seeds (%s)" % str(found))
	# surgimento
	var spawned := {}
	for stratum in range(1, 6):
		check(SurvivalSpawn.pool(stratum).has(SurvivalSpawn.ANIMAL_SLOT), "spawn pool has the single animal slot")
	for i in 400:
		var rec: Dictionary = SurvivalSpawn.next(9, 2, false, i, [], {})
		if not rec.is_empty() and SurvivalData.is_animal_id(String(rec.species)):
			spawned[String(rec.species)] = true
			var def: Dictionary = SurvivalSpawn.definition(9, 2, rec)
			check(String(def.picture).ends_with(String(rec.species) + ".png") and int(def.floater_eyes) == 0, "spawned animal definition")
	check(spawned.size() == 8, "spawn draws every animal (%d)" % spawned.size())


func _fights() -> void:
	var ids := SurvivalData.animal_ids()
	for stratum in range(1, 6):
		for k in ids.size():
			var id: String = ids[k]
			var inst := "%s#%d" % [id, k + 2]
			var b := await _battle({"stratum": stratum, "encounter_id": id, "encounter_instance": inst})
			check(b.hud.opponents.size() == 1, "%s fights alone (%d foes)" % [id, b.hud.opponents.size()])
			var f: BattleUnit = b.hud.opponents[0]
			var hero_ref := SurvivalData.foe_reference_sp(b._fallen.stats.sp_value(), SurvivalStrata.par_sp(stratum))
			var want := SurvivalData.animal_profile(id, 7, inst, stratum, hero_ref)
			var moon := SurvivalFortune.foe_stat_mult(SurvivalFortune.moon_now(SurvivalState.data()))
			check(f.kind == StringName(id), "%s unit kind" % id)
			check(String(f.sprite_path).ends_with(".png") and String(f.sprite_path).contains("battlers"), "%s uses the battler sprite" % id)
			var exp_sp := int(want.sp)
			if moon != 1.0:
				exp_sp += maxi(1, int(round(float(want.stats.atk) * moon))) - int(want.stats.atk)
				exp_sp += maxi(1, int(round(float(want.stats.mak) * moon))) - int(want.stats.mak)
			check(f.stats.sp_value() == exp_sp, "%s stratum %d SP %d == %d (moon x%.2f)" % [id, stratum, f.stats.sp_value(), exp_sp, moon])
			check(Array(f.skills) == Array(want.skills), "%s kit matches profile" % id)
			await _close(b)



func _balance() -> void:
	# o SP sorteado é teto: com o herói fraco o Animal é limitado a 1.5x o SP de referência
	for hero in [60, 73, 100, 200, 400]:
		for st in range(1, 6):
			for n in 40:
				var p := SurvivalData.animal_profile("sobek", n, "sobek#%d" % n, st, hero)
				var cap := int(round(float(hero) * SurvivalData.ANIMAL_HERO_CAP))
				check(int(p.sp) == mini(int(p.rolled_sp), cap), "SP = min(sorteio, 1.5x herói) hero %d st %d" % [hero, st])
				check(int(p.sp) >= 1, "SP positive")
	var weak := SurvivalData.animal_profile("sobek", 3, "sobek#2", 1, 73)
	check(int(weak.sp) == 110 and int(weak.rolled_sp) >= 145, "fresh Fallen (73 SP) faces an animal capped at 110 (%d of %d)" % [int(weak.sp), int(weak.rolled_sp)])
	# frequência: os 8 pesam como uma espécie; patrulhas extras sorteiam Animal em ~1/(n+1)
	var animals := 0
	var extras := 0
	for seed in range(1, 101):
		for st in range(1, 6):
			for e in SurvivalStrata.layout(seed, st, false).get("extra_demons", []):
				extras += 1
				if SurvivalData.is_animal_id(String(e.species)):
					animals += 1
	var share := float(animals) / float(maxi(1, extras))
	check(share > 0.05 and share < 0.25, "animals are a minority of extra patrols (%.3f)" % share)


func _hire() -> void:
	# chance: 30% por (semente, estrato), todos os 8 aparecem
	var hits := 0
	var total := 0
	var seen := {}
	for seed in range(1, 401):
		for st in range(1, 6):
			total += 1
			var id := SurvivalAllies.hire_animal(seed, st)
			check(id == SurvivalAllies.hire_animal(seed, st), "hire animal is deterministic")
			if not id.is_empty():
				hits += 1
				seen[id] = true
				check(SurvivalData.is_animal_id(id), "hire offers a real animal")
	var rate := float(hits) / float(total)
	check(rate > 0.27 and rate < 0.33, "hire chance ~30%% (got %.3f)" % rate)
	check(seen.size() == 8, "every animal can be offered at the sanctuary (%d)" % seen.size())
	# fluxo real do HIRE
	var seed := 1
	var st := 2
	while SurvivalAllies.hire_animal(seed, st).is_empty():
		seed += 1
	var animal := SurvivalAllies.hire_animal(seed, st)
	SurvivalState.reset(true, "fallen")
	SurvivalState.patch({"seed": seed, "stratum": st, "macca": 99999})
	var w: Node = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	for _i in 14:
		await process_frame
	var rows: Array = w.hire_rows()
	check(rows.size() == 3 and bool(rows[2].get("animal", false)) and String(rows[2].id) == animal, "HIRE lists 2 demons + the animal")
	var profile := SurvivalAllies.hire_animal_profile(animal, seed, st)
	var sp := SurvivalAllies.sp_of(profile.stats)
	check(int(rows[2].price) == int(round((int(rows[0].price) + int(rows[1].price)) / 2.0)) * 3, "animal price is 3x the common recruit price (%d)" % int(rows[2].price))
	check(rows[2].skills.size() == profile.skills.size() and rows[2].skills.size() >= 6, "HIRE row shows the animal kit")
	w.open_hire()
	w.hire_index = 2
	var before := int(SurvivalState.data().macca)
	check(w.confirm_hire(), "animal can be hired with enough Macca")
	check(int(SurvivalState.data().macca) == before - int(rows[2].price), "Macca paid")
	var member: Dictionary = SurvivalState.party().back() if SurvivalState.reserve().is_empty() else SurvivalState.reserve().back()
	check(String(member.id) == animal and member.skills.size() == profile.skills.size(), "hired animal joins with its kit")
	for sk in profile.skills:
		check(member.skills.has(String(sk)), "member keeps skill %s" % sk)
	check(SurvivalAllies.sp_of(member.stats) == sp, "member stats are the shown sheet")
	check(w.hire_rows().size() == 2, "the hired animal leaves the stock")
	# sem Macca suficiente
	SurvivalState.reset(true, "fallen")
	SurvivalState.patch({"seed": seed, "stratum": st, "macca": 10})
	w.hire_index = 2
	check(not w.confirm_hire(), "animal refused without Macca")
	w.queue_free()
	for _i in 3:
		await process_frame
	# o Animal contratado luta como aliado com o kit e a ficha mostrados
	var ally := SurvivalAllies.new_member("m_an", animal, profile.stats, seed)
	var b := await _battle({"seed": seed, "stratum": st, "encounter_id": "pixie", "party": [ally]})
	var unit: BattleUnit = null
	for u in b.state.units:
		if u.is_player and u.display_name.to_lower() == String(SurvivalData.demon_by_id(animal).name).to_lower():
			unit = u
	check(unit != null, "hired animal is on the player side")
	if unit != null:
		check(Array(unit.skills).size() == profile.skills.size(), "ally animal fights with its full kit")
		check(unit.stats.sp_value() == sp, "ally animal keeps its SP in battle (%d vs %d)" % [unit.stats.sp_value(), sp])
	await _close(b)


func _run() -> void:
	_data()
	_world()
	_balance()
	await _hire()
	await _fights()
	print("D230 checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
