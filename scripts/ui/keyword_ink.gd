extends RefCounted
## Criador 2026-12-04: as palavras de mecânica nas descrições do INSPECT ganham cor própria.
## Escolha do criador: paleta B (padrão do INSPECT e do codex de magias). A e `none` ficam só para comparação.

const NONE := &"none"
const PALETTE_A := &"A"   # cada termo na cor do que ele representa (fogo laranja, veneno verde, HP vermelho...)
const PALETTE_B := &"B"   # poucas cores, por categoria (custo, dano, atributo, condição, alvo)

## Palavra (maiúscula, sem pontuação) -> cor, por paleta.
const WORDS_A := {
	"HP": Color("ff6b6b"), "EN": Color("5cc8ff"), "PP": Color("f5e08e"), "SP": Color("b8f0c8"), "ACT": Color("ffffff"),
	"PHYS": Color("e0a35c"), "PHYSICAL": Color("e0a35c"), "MAGI": Color("c58bff"), "MAGIC": Color("c58bff"),
	"IGNI": Color("ff8a3c"), "FIRE": Color("ff8a3c"), "BURN": Color("ff8a3c"), "BURNING": Color("ff8a3c"),
	"BLEED": Color("e0324a"), "BLEEDS": Color("e0324a"), "VENOM": Color("8fe04a"), "DROWSY": Color("8aa8ff"),
	"STORM": Color("6ec8ff"), "TAUNT": Color("ffb347"), "STURDY": Color("c9b79c"), "COMBO": Color("ffd84a"),
	"SLOW": Color("7aa7a0"), "ATK": Color("ff9a6b"), "MAK": Color("c58bff"), "DEF": Color("9bb7d4"), "MEF": Color("86c4d8"),
	"AGI": Color("a8e6a1"), "POINT": Color("ffd84a"), "DEFEND": Color("9bb7d4"), "ZAHAV": Color("ffd84a"),
}
const WORDS_B := {
	"HP": Color("f5e08e"), "EN": Color("f5e08e"), "PP": Color("f5e08e"), "SP": Color("f5e08e"), "ACT": Color("f5e08e"),
	"PHYS": Color("ff9a6b"), "PHYSICAL": Color("ff9a6b"), "MAGI": Color("ff9a6b"), "MAGIC": Color("ff9a6b"), "IGNI": Color("ff9a6b"),
	"ATK": Color("7fd4ff"), "MAK": Color("7fd4ff"), "DEF": Color("7fd4ff"), "MEF": Color("7fd4ff"), "AGI": Color("7fd4ff"),
	"BURN": Color("d69bff"), "BURNING": Color("d69bff"), "BLEED": Color("d69bff"), "BLEEDS": Color("d69bff"), "VENOM": Color("d69bff"),
	"DROWSY": Color("d69bff"), "STORM": Color("d69bff"), "TAUNT": Color("d69bff"), "STURDY": Color("d69bff"), "COMBO": Color("d69bff"),
	"SLOW": Color("d69bff"),
	"FOE": Color("81e6a8"), "FOES": Color("81e6a8"), "ALLY": Color("81e6a8"), "ALLIES": Color("81e6a8"), "USER": Color("81e6a8"),
}


static func table(palette: StringName) -> Dictionary:
	if palette == PALETTE_A:
		return WORDS_A
	if palette == PALETTE_B:
		return WORDS_B
	return {}


static func _alnum(ch: String) -> bool:
	return (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")


## Quebra o texto em pedaços [{text, color}] sem perder nenhum caractere: sequências de letras/números (a palavra,
## colorida se estiver na paleta) alternadas com o resto (espaços, pontuação, sinais), que ficam na cor `base`.
static func runs(text: String, palette: StringName, base: Color) -> Array:
	var words := table(palette)
	var out: Array = []
	var i := 0
	while i < text.length():
		var j := i
		var word := _alnum(text[i])
		while j < text.length() and _alnum(text[j]) == word:
			j += 1
		var piece := text.substr(i, j - i)
		var col := base
		if word and words.has(piece.to_upper()):
			col = words[piece.to_upper()]
		out.append({"text": piece, "color": col})
		i = j
	return out
