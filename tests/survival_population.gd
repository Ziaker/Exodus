extends RefCounted
## Apoio de teste (D-188): deixa no save, como já surgidos, os inimigos do catálogo do estrato.


static func fill() -> void:
	var s := SurvivalState.data()
	var records: Array = []
	for e: Dictionary in SurvivalData.stratum_enemy_defs(int(s.seed), SurvivalState.stratum(), SurvivalState.uses_authored_second()):
		if not bool(e.warden):
			records.append({"id": String(e.id), "species": String(e.species), "cell": [e.cell.x, e.cell.y]})
	SurvivalState.patch({"spawned": records})
