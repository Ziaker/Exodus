extends RefCounted
## Criador 2026-12-04: a descrição do INSPECT sai do parágrafo corrido e vira linhas curtas.
## Só reorganiza o texto que já existe em `info` (nada é acrescentado, cortado ou reescrito):
##   "NOME 3 ACT / 10 EN (MAGI, 1T): efeito um; efeito dois. Efeito três."
##   -> cost  = "3 ACT / 10 EN (MAGI, 1T)"
##      lines = ["Efeito um", "Efeito dois", "Efeito três"]

## `info` + o nome exibido -> {cost: String, lines: Array[String]}.
static func split(info: String, display_name: String) -> Dictionary:
	var text := info.strip_edges()
	var cost := ""
	var body := text
	var colon := text.find(": ")
	if colon >= 0:
		var head := text.substr(0, colon).strip_edges()
		var low := head.to_lower()
		var nm := display_name.strip_edges().to_lower()
		if not nm.is_empty() and low.begins_with(nm):
			head = head.substr(nm.length()).strip_edges()
		cost = head
		body = text.substr(colon + 2).strip_edges()
	var lines: Array[String] = []
	var re := RegEx.new()
	re.compile("(?<=[.;])\\s+")
	var start := 0
	for m in re.search_all(body):
		lines.append(body.substr(start, m.get_start() - start))
		start = m.get_end()
	lines.append(body.substr(start))
	var clean: Array[String] = []
	for ln in lines:
		var s := ln.strip_edges()
		while s.ends_with(".") or s.ends_with(";"):
			s = s.substr(0, s.length() - 1).strip_edges()
		if s.is_empty():
			continue
		var second := s.substr(1, 1)
		var cap := s.substr(0, 1) if (second >= "0" and second <= "9") else s.substr(0, 1).to_upper()
		clean.append(cap + s.substr(1))
	return {"cost": cost, "lines": clean}
