# Especificação Canônica D-220 / D-221 — Lote 5 (Últimas 4 Skills Mágicas do Survival) & Revogação dos 10 FPS

**Decisões:** `D-220` · `D-221` (2026-12-01 — aprovação visual e mecânica do criador; **Fase 2 implementada em Godot 4 em 2026-12-02**)  
**Índice canônico:** [`docs/DECISIONS.md`](DECISIONS.md)  
**Estéticas irmãs:**
- **Animais / Egípcio 2D (`Kha Heka`):** [`docs/ANIMAL_EGYPTIAN_VFX_STYLE.md`](ANIMAL_EGYPTIAN_VFX_STYLE.md) — **animação fluida contínua (`D-221`, revoga `10 FPS`)**
- **Demônios / Mazik (`Thunder Call`, `Soul Leech`, `Ember Ignoma`):** [`docs/NON_PRAYER_VFX_STYLE.md`](NON_PRAYER_VFX_STYLE.md) — rabisco em boil `12 FPS` + Campo Moiré `5×5 px` + warp febril (`ALLY_CARD_SCALE = 0.72` no cartão)

**Referências HTML canônicas aprovadas:**
- [`docs/vfx_refs/d220/kha_heka_vfx_canon.html`](vfx_refs/d220/kha_heka_vfx_canon.html) — `Kha Heka` (Opção 3: *Esvaziamento do Ba*, fluida, 100% 2D chapada)
- [`docs/vfx_refs/d220/mazik_batch5_vfx_canon.html`](vfx_refs/d220/mazik_batch5_vfx_canon.html) — `Thunder Call`, `Soul Leech`, `Ember Ignoma [ZAHAV]`
- **Histórico de validação:** [`docs/VALIDATION_LOG_D220.md`](VALIDATION_LOG_D220.md)

---

## 1. Catálogo Canônico Fechado (`D-220`)

| # | Skill Antiga | Nome Canônico | Família / Estética | Ficha Canônica | Fórmula & Regras Fechadas | Enquadramento no Cartão (`256×52`) |
|---|---|---|---|---|---|---|
| 1 | `MIND DRAIN` | **`Kha Heka`** | **Animal · Egípcio 2D (`D-140` + `D-221` Fluida)** | `2 ACT / 5 EN / MAGI / 1T` | Causa **`8 MAGI (+MAK)`** em **1 alvo** e **rouba `8 + floor(MAK / 2)` de `EN`** do alvo diretamente para o usuário *(divisão inteira / `floor` confirmada pelo criador; EN ajustado pelo rebalance global de EN: `8→5`)*. | **Recorte estrito** ao `card_rect` (`with_card_clip` / `_card_clip`), cascas retangulares azuis convergindo à esfera mandala + voo centralizado para o conjurador (`0 px` sobre Battle Log). |
| 2 | `THUNDER CALL` | **`Thunder Call`** | **Mazik (`D-125` / `D-137`)** | `2 ACT / 5 EN / MAGI / 3T` | Causa **`10 MAGI (+MAK)`** em todos os alvos; cada alvo recebe **`1` ou `2` raios aleatórios (`STORM`)** *(EN ajustado pelo rebalance global: `9→5`)*. | Sem recorte ao cartão, escala reduzida **`ALLY_CARD_SCALE = 0.72`** (`-28%`), respeitando área acima do Battle Log. |
| 3 | `SOUL LEECH` | **`Soul Leech`** *(rework)* | **Mazik (`D-125` / `D-137`)** | `2 ACT / 2 EN / PHYS / 1T` | Rework para golpe físico de alvo único: causa **`15 + ATK` (`PHYS`)** em **1 alvo** e **cura `5 + floor(ATK / 2)` de `HP`** no usuário *(passa de 1→2 ACT, 3T MAGI → 1T PHYS; divisão inteira / `floor` confirmada pelo criador; EN ajustado pelo rebalance global: `4→2`)*. | Sem recorte ao cartão, escala reduzida **`ALLY_CARD_SCALE = 0.72`** (`-28%`), com filamentos arqueando até o usuário. |
| 4 | `EMBER BURST` | **`Ember Ignoma` `[ZAHAV]`** | **Mazik ZAHAV (`D-125` / `D-137`)** | `2 ACT / 9 EN / MAGI / 3T` | **`ZAHAV` de Mazik da magia `Ignoma`**: causa **`20 MAGI (+MAK)`** em todos os alvos com **`50%` de chance de `BURN`** e **`DETONATE`** (alvos já em `BURN` sofrem o dano da queimadura imediatamente no impacto). Outline **`#ffd84a`** inato e **ZERO letras hebraicas** *(EN ajustado pelo rebalance global: `15→9`)*. | Sem recorte ao cartão, escala reduzida **`ALLY_CARD_SCALE = 0.72`** (`-28%`); tags `BURN` dentro da moldura do cartão (`0 px` sobre Battle Log). |

---

## 2. Bifurcação Canônica de `Ignoma` (Mazik vs. Anjo)

Com a definição autoral de 2026-12-01, a família `Ignoma` possui dois ramos `ZAHAV` distintos:

| Variante | Papel Canônico | Tipo / Custo / Alvos | Estética & Língua | Observação |
|---|---|---|---|---|
| **`Ignoma`** | Base Mazik | `2 ACT / 5 EN / MAGI / 1T` (`10 MAGI`, `35% BURN`) | Grotesco Mazik (`D-125`, sem `#ffd84a`, sem hebraico) | Mantida intacta (`&"ignoma"`). |
| **`Ignoma Esh`** | **`ZAHAV` de Anjo** | `3 ACT / 7 EN / MAGI / 2×` (`10 MAGI`, `35% BURN` ×2, `dual`) | **`#ffd84a` + hebraico `אש`** (`D-118` / `D-125`) | Mantida para anjos / rezas/ramificações angélicas (`&"ignoma_esh"`). |
| **`Ember Ignoma`** | **`ZAHAV` de Mazik** | `2 ACT / 9 EN / MAGI / 3T` (`20 MAGI (+MAK)`, `50% BURN + DETONATE`) | **`#ffd84a` + rabisco Ignoma `D-125` + ZERO hebraico** | Substitui a antiga `EMBER BURST` (`&"ember_touch"` → `&"ember_ignoma"`, migrada em `LEGACY_IDS`). |

---

## 3. Contrato Visual de `Kha Heka` (`D-220` + `D-221`)

1. **Propósito visual:** esfera mágica azul **100% 2D chapada** (mandala concêntrica sem elipse de perspectiva nem profundidade 3D) surge nos **pés do alvo**, puxa a energia mágica azul do alvo (*Esvaziamento do Ba* — 3 ecos azuis da silhueta descascando + 12 gotas poligonais no inimigo; 3 cascas retangulares + 8 gotas no cartão aliado) e dispara em **rajada tripla veloz** até o usuário (`0.66–1.14 s` dentro de `1.55 s` totais).
2. **Animação fluida (`D-221`):** **sem quantização em 10 FPS** — todas as escalas, giros, descascamentos, orbes em voo, afterimages e anéis de chegada usam tempo contínuo.
3. **100% 2D plano e isolamento (`D-140` / `D-113` / `D-125`):**
   - Zero `ctx.arc` / `draw_circle` esférico com gradiente, zero brilho blur, zero gradiente, zero perspectiva (`rx == ry` em todas as esferas e anéis).
   - Zero letras hebraicas.
   - `#ffd84a` **exclusivo** quando `zahavMode == true`.
   - Batalha Log sempre protegido (`clipOutsideLog()` no protótipo; camadas abaixo/recortadas no Godot com `0 px` sobre o Battle Log).

---

## 4. Status de Implementação no Motor Godot 4

- **Implementado na Fase 2 (`D-220` + `D-221`):**
  - `scripts/core/skill_book.gd`: `&"kha_heka"`, `&"thunder_call"`, `&"soul_leech"`, `&"ember_ignoma"` e migrações em `LEGACY_IDS` (`&"mind_blast"`, `&"spirit_wave"`, `&"ember_touch"`).
  - `scripts/battle/playable_controller.gd`: roubo `8 + floor(MAK / 2)` EN em `Kha Heka`, cura `5 + floor(ATK / 2)` HP em `Soul Leech`, fluxos AoE `_thunder_call_flow` / `_ember_ignoma_flow` e zero hebraico.
  - `scripts/battle/animal_egyptian_fx.gd`: porte de `Kha Heka` (Opção 3, 100% 2D chapada e fluida).
  - `scripts/battle/skill_grotesque_fx.gd`: porte dual de `Thunder Call`, `Soul Leech` e `Ember Ignoma [ZAHAV]`.
  - Nota de escala EN: os valores em produção (`5 / 5 / 2 / 9` EN) seguem o corte global (~60%) aplicado ao catálogo de `SkillBook.DEFS` (valores pré-rebalance originais: `8 / 9 / 4 / 15` EN).
- **Arredondamento confirmado pelo criador (`Kha Heka` e `Soul Leech`):** divisão inteira / `floor` (`8 + floor(MAK / 2)` EN em `Kha Heka`; `5 + floor(ATK / 2)` HP em `Soul Leech`).
