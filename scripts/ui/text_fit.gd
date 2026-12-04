class_name TextFit
extends RefCounted
## Texto que sempre cabe: toda string é desenhada DENTRO de um retângulo dado, INTEIRA (nunca é cortada
## nem abreviada). Se não cabe, quebra em linhas e depois reduz a fonte (preferido: até min_px; se
## ainda assim não couber, segue até HARD_MIN_PX). Se nem assim couber, o resultado traz overflow=true:
## o painel é pequeno demais e o layout do chamador deve ser corrigido (o Ledger e os testes acusam).
## Ledger: registra cada retângulo usado e acusa sobreposição entre textos e saída da tela/painel.

const HARD_MIN_PX := 5


## Largura de uma linha.
static func width(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Quebra em linhas que cabem em max_w; palavra maior que a largura é partida por caracteres.
static func wrap(font: Font, text: String, px: int, max_w: float) -> Array[String]:
	var rows: Array[String] = []
	var current := ""
	for word in text.split(" ", true):
		if word.is_empty():
			if not current.is_empty():
				current += " "
			continue
		var candidate := word if current.is_empty() else current + " " + word
		if width(font, candidate, px) <= max_w:
			current = candidate
			continue
		if not current.is_empty():
			rows.append(current.strip_edges(false, true))
		var rest := word
		while width(font, rest, px) > max_w and rest.length() > 1:
			var cut := rest.length() - 1
			while cut > 1 and width(font, rest.left(cut), px) > max_w:
				cut -= 1
			rows.append(rest.left(cut))
			rest = rest.substr(cut)
		current = rest
	current = current.strip_edges(false, true)
	if not current.is_empty():
		rows.append(current)
	return rows


## Uma linha só: reduz o corpo até caber (sem cortar). {"text", "px", "overflow"}.
static func fit_line(font: Font, text: String, px: int, max_w: float, _min_px := 8) -> Dictionary:
	var size := px
	while size > HARD_MIN_PX and width(font, text, size) > max_w:
		size -= 1
	return {"text": text, "px": size, "overflow": width(font, text, size) > max_w}


## Resolve o layout: devolve {"lines", "px", "line_h", "overflow"}. Procura o MAIOR corpo (de px para
## baixo) em que todas as linhas cabem no retângulo, sem nunca cortar texto. Passando de min_px
## continua reduzindo até HARD_MIN_PX; se ainda não couber, overflow=true (o texto segue inteiro).
static func layout(font: Font, text: String, rect: Rect2, px: int, _min_px := 8, allow_wrap := true) -> Dictionary:
	var size := px
	while true:
		var lines: Array[String] = []
		if allow_wrap:
			lines = TextFit.wrap(font, text, size, rect.size.x)
		else:
			lines.append(text)
		var line_h := font.get_height(size)
		var fits := float(lines.size()) * line_h <= rect.size.y + 0.01
		for line in lines:
			if width(font, line, size) > rect.size.x + 0.01:
				fits = false
		if fits or size <= HARD_MIN_PX:
			return {"lines": lines, "px": size, "line_h": line_h, "overflow": not fits}
		size -= 1
	return {}


## Desenha o texto dentro de `rect` (alinhamento: HORIZONTAL_ALIGNMENT_LEFT/CENTER/RIGHT) e
## devolve o retângulo realmente usado (sempre dentro de `rect`). `ledger` é opcional.
static func draw(canvas: CanvasItem, font: Font, text: String, rect: Rect2, px: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, min_px := 8, allow_wrap := true, ledger: Ledger = null, tag := "",
		v_center := false) -> Rect2:
	var lay := layout(font, text, rect, px, min_px, allow_wrap)
	var size: int = lay.px
	var line_h: float = lay.line_h
	var ascent := font.get_ascent(size)
	var used := Rect2(rect.position, Vector2.ZERO)
	var y := rect.position.y
	if v_center:
		y += (rect.size.y - float(lay.lines.size()) * line_h) * 0.5
	for line: String in lay.lines:
		var w := width(font, line, size)
		var x := rect.position.x
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			x += (rect.size.x - w) * 0.5
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			x += rect.size.x - w
		canvas.draw_string(font, Vector2(x, y + ascent), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		used = used.merge(Rect2(x, y, w, line_h))
		y += line_h
	if ledger != null:
		ledger.add(used, tag if not tag.is_empty() else text)
		if bool(lay.overflow):
			ledger.add_overflow(tag if not tag.is_empty() else text)
	return used


## Registro dos retângulos de texto de uma tela: acusa texto sobre texto e texto fora dos limites.
class Ledger extends RefCounted:
	var rects: Array[Rect2] = []
	var tags: Array[String] = []

	var overflowed: Array[String] = []

	func clear() -> void:
		rects.clear()
		tags.clear()
		overflowed.clear()

	func add_overflow(tag: String) -> void:
		overflowed.append(tag)

	func add(r: Rect2, tag: String) -> void:
		rects.append(r)
		tags.append(tag)

	## Pares de textos que se sobrepõem (com tolerância de 0,5 px).
	func overlaps() -> Array[String]:
		var out: Array[String] = []
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				if rects[i].grow(-0.5).intersects(rects[j].grow(-0.5)):
					out.append("'%s' x '%s'" % [tags[i], tags[j]])
		return out

	## Textos que passam dos limites do painel/tela.
	func outside(bounds: Rect2) -> Array[String]:
		var out: Array[String] = []
		for i in rects.size():
			if not bounds.grow(0.5).encloses(rects[i]):
				out.append(tags[i])
		return out
