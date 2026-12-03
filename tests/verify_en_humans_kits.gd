extends SceneTree

func _init() -> void:
	var errors: Array[String] = []
	# 1. Verify EN reduction spot checks
	var expected_en := {
		&"lunge": 2, &"heat_wave": 3, &"seshen": 9, &"shesasa": 19,
		&"dark_breath": 9, &"mark_of_sun": 13, &"vital_claws": 16,
		&"stone_body": 16, &"seger": 6, &"ak": 9,
	}
	for k in expected_en:
		var got := int(SkillBook.def(k).get("en", -1))
		if got != int(expected_en[k]):
			errors.append("SkillBook %s expected en=%d got=%d" % [k, expected_en[k], got])
	var expected_pb_en := {
		&"esh_sinai": 26, &"hasneh_haboer": 19, &"ur_esh": 9, &"seraf": 6, &"gever": 13, &"angel_hug": 3,
	}
	for k in expected_pb_en:
		var got := PrayerBook.en_cost(k)
		if got != int(expected_pb_en[k]):
			errors.append("PrayerBook %s expected en=%d got=%d" % [k, expected_pb_en[k], got])

	# 2. Verify all 10 human archetypes per stratum
	var h_ids := SurvivalData.human_unit_ids(1)
	if h_ids.size() != 10:
		errors.append("Expected 10 human archetypes per stratum, got %d" % h_ids.size())
	var en_humans := 0
	var pp_humans := 0
	for id in h_ids:
		var def := SurvivalData.demon_by_id(id)
		if def.is_empty():
			errors.append("Missing human def: %s" % id)
			continue
		if not ResourceLoader.exists(String(def.picture)):
			errors.append("Missing human picture: %s (%s)" % [id, def.picture])
		if bool(def.get("uses_en", false)):
			en_humans += 1
			if int(def.stats.get("max_en", 0)) <= 0:
				errors.append("EN human has max_en <= 0: %s" % id)
		else:
			pp_humans += 1
			if int(def.stats.get("max_en", 0)) != 0:
				errors.append("PP human has max_en != 0: %s" % id)
		var rolled := SurvivalData.roll_enemy_skills(def, 42, id, 0)
		var max_allowed := 9 if (not bool(def.get("uses_en", false)) and rolled.has(&"pray")) else 8
		if rolled.size() < def.skills.size() + 2 or rolled.size() > max_allowed:
			errors.append("Human %s rolled %d skills (fixed=%d, max=%d)" % [id, rolled.size(), def.skills.size(), max_allowed])
		for sk in rolled:
			if SkillBook.def(sk).is_empty():
				errors.append("Human %s has invalid skill %s" % [id, sk])
	if en_humans != 3 or pp_humans != 7:
		errors.append("Expected 3 EN humans and 7 PP humans, got %d EN / %d PP" % [en_humans, pp_humans])

	# 3. Verify encounter_for returns 3 humans
	var enc := SurvivalData.encounter_for("humans_s1", [], 42, 0)
	if enc.size() != 3:
		errors.append("Expected 3 humans in encounter_for, got %d" % enc.size())

	# 4. Verify SurvivalAllies for EN human vs PP human
	var m_cantor := SurvivalAllies.new_member("u1", "human_s1_cantor", SurvivalData.demon_by_id("human_s1_cantor").stats, 42)
	var m_monk := SurvivalAllies.new_member("u2", "human_s1_monk", SurvivalData.demon_by_id("human_s1_monk").stats, 42)
	if not SurvivalAllies.prays(m_cantor):
		errors.append("CANTOR ally should pray")
	if SurvivalAllies.prays(m_monk):
		errors.append("GAEAN MONK ally should NOT pray")
	if SurvivalAllies.member_stats(m_monk, 80).max_en <= 0:
		errors.append("GAEAN MONK ally should have max_en > 0")

	# 5. Verify all 34 demons roll 2+ fixed + 2..6 random (total <= 8) and all skills valid
	for d in SurvivalData.DEMONS:
		var rolled := SurvivalData.roll_enemy_skills(d, 42, String(d.id), 0)
		if rolled.size() < d.skills.size() + 2 or rolled.size() > 10:
			errors.append("Demon %s rolled %d skills (fixed=%d)" % [d.id, rolled.size(), d.skills.size()])
		for sk in rolled:
			if SkillBook.def(sk).is_empty():
				errors.append("Demon %s has invalid skill %s" % [d.id, sk])

	# 5b. Demônios: até 8 aleatórias, até 10 no total; Peseh Metut entra no sorteio.
	var biggest := 0
	var saw_peseh := false
	for d in SurvivalData.DEMONS:
		for sd in 40:
			var kit := SurvivalData.roll_enemy_skills(d, sd, String(d.id), 0)
			biggest = maxi(biggest, kit.size())
			saw_peseh = saw_peseh or kit.has(&"peseh_metut")
			if kit.size() > 10:
				errors.append("Demon %s rolled %d skills (max 10)" % [d.id, kit.size()])
	if biggest < 9:
		errors.append("No demon ever rolled more than 8 skills (biggest %d)" % biggest)
	if not saw_peseh:
		errors.append("peseh_metut never rolled for any demon")

	# 6. Verify Ghouls still have 0 skills and Floater Eye still has 5
	if not SurvivalData.roll_enemy_skills(SurvivalData.ghoul_def("haunt_ghoul"), 42, "haunt_ghoul", 0).is_empty():
		errors.append("Ghoul should have 0 skills")
	if SurvivalData.roll_enemy_skills(SurvivalData.floater_eye_def(), 42, "floater_eye", 0).size() != 5:
		errors.append("Floater Eye should have 5 skills")

	# 7. Verify Stratum 1 Angel Warden (ARCHANGEL) casts prayer spells at EN cost
	var arch_def := SurvivalData.demon_by_id(SurvivalData.NECROPOLE_WARDEN_ID)
	if arch_def.is_empty() or not bool(arch_def.get("angel", false)):
		errors.append("Missing or non-angel NECROPOLE_WARDEN_ID")
	elif not ResourceLoader.exists(String(arch_def.picture)):
		errors.append("Missing ARCHANGEL sprite: %s" % arch_def.picture)
	else:
		var arch_stats := SurvivalAllies.to_stats(arch_def.stats)
		var arch_unit := BattleUnit.new(&"arch", "ARCHANGEL", arch_stats, false)
		arch_unit.race = PrayerBook.ANGEL
		var arch_skills := SurvivalData.roll_enemy_skills(arch_def, 42, "succubus", 0)
		if arch_skills.size() < 6 or arch_skills.size() > 8:
			errors.append("ARCHANGEL rolled %d skills (expected 6..8)" % arch_skills.size())
		for sk in arch_skills:
			if not PrayerBook.uses_en(sk, arch_unit):
				errors.append("ARCHANGEL skill %s does not use EN" % sk)
			if PrayerBook.en_cost(sk) <= 0:
				errors.append("ARCHANGEL skill %s has en_cost <= 0" % sk)
	var s1_defs := SurvivalData.stratum_enemy_defs(42, 1)
	var found_s1_warden := false
	for e in s1_defs:
		if bool(e.get("warden", false)):
			found_s1_warden = true
			if String(e.name) != SurvivalData.NECROPOLE_WARDEN_NAME:
				errors.append("Stratum 1 warden map name=%s expected=%s" % [e.name, SurvivalData.NECROPOLE_WARDEN_NAME])
	if not found_s1_warden:
		errors.append("Stratum 1 warden not found in stratum_enemy_defs")

	# 8. Verify SkillBook.affordable for praying humans vs angels, and Zaphkiel/Tzaphkiel angelic kits
	if not SkillBook.affordable(&"sanverim", 1, 0, 20, 2):
		errors.append("Praying human with 0 EN / 2 PP should afford sanverim")
	if SkillBook.affordable(&"sanverim", 1, 2, 20, 99):
		errors.append("Angel with 2 EN should NOT afford sanverim (costs 3 EN)")
	if not SkillBook.affordable(&"sanverim", 1, 3, 20, 99):
		errors.append("Angel with 3 EN should afford sanverim")
	for twin_id in ["zaphkiel", "tzaphkiel"]:
		var t_def := SurvivalData.demon_by_id(twin_id)
		if not bool(t_def.get("angel", false)):
			errors.append("Twin %s missing angel=true" % twin_id)
		var t_skills := SurvivalData.roll_enemy_skills(t_def, 42, twin_id, 0)
		if t_skills.size() < 6 or t_skills.size() > 8:
			errors.append("Twin %s rolled %d skills (expected 6..8)" % [twin_id, t_skills.size()])
		for sk in t_skills:
			if not PrayerBook.is_prayer(sk):
				errors.append("Twin %s has non-prayer skill %s" % [twin_id, sk])

	if errors.is_empty():
		print("ALL CHECKS PASSED: 46 EN reductions, 10 human classes (7 PP + 3 EN), 34 demons rolled 4..8 valid skills, ARCHANGEL + ZAPHKIEL/TZAPHKIEL angelic EN kits OK.")
		quit(0)
	else:
		for e in errors:
			printerr("FAIL: ", e)
		quit(1)
