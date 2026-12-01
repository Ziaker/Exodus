# Protótipo — 4 magias do Anúbis (EXODUS)

**Estado:** protótipo visual **HTML 100% 2D egípcia (D-140)**. Nada aqui é cânone; nada foi implementado no Godot.
**Aprovação visual:** exclusiva do criador.

Arquivo: `anubis_magics_vfx_prototype.html` (abra no navegador; seletor obrigatório Figuras ↔ Cartões, cartucho, ZAHAV e fase Completa/Só Campo).

## As 4 magias (decisões do agente, autorizadas pelo criador nesta entrega)

| # | Nome | Raiz egípcia | Ficha | Efeito | Fonte mitológica |
|---|---|---|---|---|---|
| 1 | **INPU** | *jnpw* (Anúbis) | `2 ACT / 10 EN · MAGI / 1T` | 14 MAGI (+MAK) + `BOUND`: não reage ao próximo ataque e age por último por 1 round | Inventor do embalamento; bandagens com feitiços; "protetor do Osíris N" |
| 2 | **KHAT** | *ḫꜥt* (corpo/múmia) | `2 ACT / 12 EN · STAT / 3T` | `WARD`: sobrevive uma vez ao golpe letal com 1 HP no round + remove 1 status negativo | Amuletos e imagens de Anúbis em caixões invocavam seu poder protetor |
| 3 | **DUAT** | *dwꜣt* (subterrâneo) | `3 ACT / 18 EN · MAGI / 1T` | 18 MAGI (+MAK); se o alvo cair: +10 SP ao conjurador e cura 5 HP ao grupo | "Condutor de almas" (Hermanubis); guia almas ao além; transição vida → morte → vida |
| 4 | **MAAT** | *mꜣꜥt* (verdade/balanço) | `2 ACT / 15 EN · STAT / 1T` | SP do alvo > SP do conjurador: 12 MAGI + `BLIND`; senão cura 12 HP do conjurador | Pesagem do coração contra a pena de Ma’at na Sala das Duas Verdades; Ammit devora o coração mais pesado |

## Fontes confiáveis consultadas (com afirmações extraídas)

- **Encyclopaedia Britannica** — https://www.britannica.com/topic/Anubis — deus dos ritos fúnebres e cuidado dos mortos; inventor do embalamento (aplicado a Osíris); "condutor de almas"; títulos "Senhor da Terra Sagrada" e "O que está no lugar do embalamento".
- **Kelsey Museum of Archaeology, University of Michigan** — https://exhibitions.kelsey.lsa.umich.edu/jackal-gods-ancient-egypt/anubis.php — divino embalsamador; preservação do corpo; sacerdotes usavam máscaras de Anúbis; imagens e amuletos protetores.
- **ARCE / Google Arts & Culture** — https://artsandculture.google.com/story/the-story-of-anubis-american-research-center-in-egypt/3wWRSNl-AUDRvA — guia de almas e reis mortos; julgamento pela pesagem do coração; embalsa e protege; preto = regeneração e solo fértil do Nilo; cajado e mangual = autoridade.
- **Rosicrucian Egyptian Museum** — https://egyptianmuseum.org/deities-Anubis — deus dos cemitérios, embalamento e protetor de sepulturas; Sala das Duas Verdades; coração contra a pena de Ma’at; Ammit devora o coração mais pesado; Ma’at = ordem, paz e equilíbrio.
- **UCL Digital Egypt (Book of the Dead, cap. 151)** — https://www.ucl.ac.uk/museums-static/digitalegypt/literature/religious/hpres151.html — Anúbis como embalsamador divino sobre a múmia; "protetor do Osíris N"; bandagens com feitiços e amuletos.

> As **mecânicas** acima são adaptações de jogo, reconhecidamente autorais — as fontes atestam os **poderes/cargos** do deus, não números de combate.

## Conformidade auditada no protótipo

- **Fundo claro de papiro/calcário** por pedido do criador (o fundo escuro anterior estava ilegível): tinta `#0a0608` e pigmentos minerais sobre `#e8dcc0`.
- 100% 2D: sem 3D, gradiente, arco ou letra hebraica; animação quantizada em **10 FPS** (`qt`).
- Sem `#ffd84a` fora de ZAHAV. Teste por pixels: **0** pixels dourados no HUD e no Battle Log em 4 magias × 2 modos; dourado presente apenas nas figuras quando ZAHAV = ON.
- Dual obrigatório (D-140): figuras de inimigo e 3 cartões `256×52` com recorte estrito; **0 px** de diferença na região do Battle Log entre render com e sem VFX (4 magias × 2 modos).
- Ordem de camadas: cartucho (back) → figura/cartão → VFX (front). No cartão, o efeito vive na zona livre à direita para preservar nome/SP/HP.

## Pendências / riscos

1. **Dono das magias:** `docs/MAESTO_UNIVERSE_AUDIT.md` §7.5 e §8 item 10 — Anúbis já é demônio no Survival; a migração para Animal (que tornaria os nomes egípcios canônicos pela D-141) segue sem decisão do criador.
2. `BOUND`, `WARD` e a cura condicional de `DUAT` são novos efeitos: precisam de decisão de implementação no motor se o protótipo for aprovado.
3. Nenhuma captura do Godot, nenhum teste headless e nenhuma integração com `SkillBook` — protótipo é só HTML.
