# Especificação Canônica D-222 — Lote 6 Final (Últimas Habilidades do Survival)

**Decisão:** `D-222` (2026-12-01 — aprovação visual do criador após 3 rodadas; **Lote 6A e Lote 6B implementados no Godot 4 (v.0010); validação visual do 6B pendente do criador**)  
**Índice canônico:** [`docs/DECISIONS.md`](DECISIONS.md)  
**Estética:** [`docs/NON_PRAYER_VFX_STYLE.md`](NON_PRAYER_VFX_STYLE.md) (Mazik `D-125` / `D-137` para as 5 skills base) · [`docs/ANIMAL_EGYPTIAN_VFX_STYLE.md`](ANIMAL_EGYPTIAN_VFX_STYLE.md) (Animal Egípcia 2D **fluida** `D-140` + `D-221` para **`Peseh Metut`**)  
**Referências HTML canônicas aprovadas:**
- [`docs/vfx_refs/d222/batch6_skills_vfx_canon.html`](vfx_refs/d222/batch6_skills_vfx_canon.html) — `HOWL`, `PRIMAL ROAR [ZAHAV]`, `MEND`, `UMBRAL SYPHON`, `VENOM BITE`
- [`docs/vfx_refs/d222/peseh_metut_vfx_canon.html`](vfx_refs/d222/peseh_metut_vfx_canon.html) — **`Peseh Metut`** (Opção 2: *Gêmeas Wadjet*, fluida 2D)  
**Processo de aceitação completo (rodadas + justificativa por skill):** [`docs/VALIDATION_LOG_D222.md`](VALIDATION_LOG_D222.md)


**Donos de `Peseh Metut` (criador, 2026-12-02):** entra no pool sorteável de **todos** os demônios (`SURVIVAL_SKILLS`) e dos 8 Animais (`ANIMAL_SKILLS`), além do pool aprendível do jogador. O demônio recrutado usa o **mesmo kit** que tinha como inimigo (sem re-sortear).

---

## 1. Catálogo Canônico Fechado (`D-222`)

| # | Slot / Origem Anterior | Nome Canônico | Família / Uso | Ficha Canônica | Regra & Efeito Definidos | Enquadramento nos Cartões Aliados (`256×52`) |
|---|---|---|---|---|---|---|
| 1 | `HOWL` (`&"howl"`) | **`HOWL`** *(mantida + VFX)* | **Mazik (`D-125`/`D-137`)** — *animais também podem usar* | `1 ACT / 4 EN / STAT / SELF` *(ou 1 aliado cf. `D-183`)* | `+1 ATK` stage e `TAUNT` até a próxima rodada. | `ALLY_CARD_SCALE = 0.72`, sem recorte ao cartão; tags `+1 ATK` e `TAUNT` fora do Battle Log (`y = 252..290`). |
| 2 | `PRIMAL ROAR` (`&"primal_roar"`) | **`PRIMAL ROAR`** **`[ZAHAV de HOWL]`** | **Mazik ZAHAV (`D-125`/`D-137`)** — *zero hebraico* | `2 ACT / 12 EN / STAT / TEAM` | Versão **`ZAHAV` de `HOWL`**. Remove `BERSERK`, mantém **`TAUNT`** no usuário e concede **`+2 ATK`** stages para **usuário e todos os aliados (`TEAM`)**. | `ALLY_CARD_SCALE = 0.72`, onda e conexões ZAHAV (`#ffd84a`) propagam para os 3 cartões; usuário com `TAUNT` + `+2 ATK`, aliados com `+2 ATK`. |
| 3 | `WAR CRY` (`&"war_cry"`) | **REMOVIDA** | — | — | Removida do catálogo canônico do Survival (seu papel de buff de `ATK` em grupo foi absorvido por **`PRIMAL ROAR`**). | — |
| 4 | `MEND` (`&"mend"`) | **`MEND`** *(mantida + VFX)* | **Mazik (`D-125`/`D-137`)** | `1 ACT / 4 EN / HEAL / SELF` | Mantém cura **flat de `8 HP`** no usuário e **limpa `BURN` e `BLEED`**. **Survival fora de combate (`survival_world.gd`):** mantém **`+20 HP / 4 EN`**. | **Composição dedicada *full-card* (`256×52`)** com clip estrito ao cartão: banho Moiré `5×5`, fenda horizontal + 10 suturas cruzadas de ponta a ponta, *cleanse sweep* e 5 cruzes. |
| 5 | `DARK BOON` (`&"dark_siphon"`) → substituída | **`UMBRAL SYPHON`** | **Mazik (`D-125`/`D-137`)** | `2 ACT / 25% max_hp + 10 EN / MAGI / 1T` | Das sombras dos pés do alvo surge uma foice de vários olhos que o **corta ao meio**, causando **`25 + ceil(DEF_alvo / 2)`** como dano **`PHYS`** fixo (**NÃO soma `ATK`** do usuário; exige `HP > 25% max_hp`). | `ALLY_CARD_SCALE = 0.72`, foice emerge da base inferior do cartão (`feetY = ry + rh - 2`), corta no meio com **cisalhamento físico** (`splitShift` superior/inferior) respeitando Battle Log. |
| 6 | `RENEW` (`&"renew"`) → substituída | **`VENOM BITE`** | **Mazik (`D-125`/`D-137`)** | `1 ACT / 15 EN / STAT / ANY (incl. SELF) / IMEDIATO` | Usuário **IMEDIATAMENTE** morde qualquer alvo **que possua `VENOM >= 1`** (**não pode ser usada em alvo sem `VENOM`**), causando **`15 PHYS`** fixo ao contato (**NÃO soma `ATK`**), **removendo os acúmulos de `VENOM` do alvo e curando `10 HP` de si por acúmulo removido**; aplica **`2` acúmulos de `VENOM`** no próprio usuário *(em `SELF`, consome os stacks anteriores **antes** de receber os `2` novos)*. | `ALLY_CARD_SCALE = 0.72`, boca com presas pingando veneno morde o cartão alvo (`-15 PHYS` + limpeza de `VENOM`), orbes voam até o conjurador (`+10 HP/stack`) e `+2 VENOM` nele. |
| 7 | Equivalente Animal de `VENOM BITE` | **`Peseh Metut`** *(psḥ mtwt = "Mordida de Veneno")* | **Animal · Egípcio 2D (`D-140` + `D-221` Fluida)** | `1 ACT / 15 EN / STAT / ANY (incl. SELF) / IMEDIATO` | **Idêntica mecânica 1:1 a `VENOM BITE`** (exige `VENOM >= 1`, `15 PHYS` ao contato sem somar `ATK`, consome `VENOM` do alvo para curar `10 HP/stack` **antes** de aplicar `2 VENOM` em si). Usa estética **Animal Egípcia 2D fluida** (`vfx_style: "egyptian_2d"`). | **Opção 2 aprovada (*Gêmeas Wadjet*)**: recorte estrito sob `withCardClip` (`256×52`), duas najas esguias entram pelas bordas esquerda/direita em pinça + voo livre de orbes via `clipOutsideLog()`. |

---

## 2. Contratos Visuais Aprovados (`batch6_skills_vfx_canon.html`)

### 2.1. Bocas Estilizadas com Fundo Preto (`HOWL`, `PRIMAL ROAR [ZAHAV]`, `VENOM BITE`)
- **Interior 100% preto (`#000000`):** cavidade octogonal rabisco sem anéis internos de garganta, língua, fios de saliva nem faixas espessas de gengiva (`v2` → simplificado na `v3`).
- **Dentes estilizados gráficos:** triângulos limpos preenchidos em `pal.hi` com contorno `#000000` — **4 dentes superiores** (2 caninos laterais + 2 incisivos centrais) e **3 dentes inferiores** intercalados.
- **`HOWL` & `PRIMAL ROAR`:** usam antecipação fechada → abertura elástica (`eBack`) → ondas poligonais ao redor da boca (atrás das presas para preservar leitura) → recolhimento suave. `PRIMAL ROAR` usa outline `#ffd84a` inato e escala levemente maior + arcos propagando para todos os aliados.
- **`VENOM BITE`:** caninos alongados (`fangMul = 1.45`) com gotas poligonais verdes nas pontas, fechamento violento `eInExpo` com `smear` vertical nos caninos e *hit-stop* curto ao contato, seguido do sifão de orbes venenosos e bolhas `+2 VENOM` no usuário.

### 2.2. `MEND` Dual (`v2/v3`)
- **Inimigos:** suturas diagonais e losangos verde-jade (`#2f8a5b`) fechando o corpo sobre Moiré `5×5`, estilhaçando `BURN`/`BLEED` e erguendo 3 cruzes de cura.
- **Cartões dos Aliados (`256×52`):** preenche **100% da largura e altura do cartão** dentro de `ctx.clip(card_rect)`: banho Moiré `5×5`, moldura dupla rabisco, ferida horizontal atravessando os `256 px` zipada por **10 suturas cruzadas** da esquerda para a direita, varredura vertical de *cleanse* (*sweep*), 5 cruzes de cura e estilhaços restritos abaixo do Battle Log (`y >= 291`).

### 2.3. `UMBRAL SYPHON` com Princípios de Animação (`v2/v3`)
1. **Antecipação & Staging (`0.00–0.45 s`):** arena escurece e a poça de sombras nos pés surge com *squash & stretch* (`eBack`).
2. **Ação Sobreposta & S-Curve (`0.28–0.90 s`):** haste segmentada em 5 nós emerge em S; **6 olhos poligonais** abrem em cascata e acompanham continuamente a posição do alvo (`lookX, lookY`).
3. **Wind-Up & Apex Hold (`0.88–1.18 s`):** foice puxa para trás (`+73°`) e trava vibrante no ápice antes de desferir o golpe.
4. **Arco Smear + Hit-Stop (`1.18–1.35 s`):** corte `eInExpo` com lâmina acoplada por rotação contínua (`bAng = rad - 2.15`, sem flip ao cruzar `0°`), grande *smear* poligonal e congelamento invertido (`inv`).
5. **Follow-Through & Cisalhamento Físico (`1.34–2.85 s`):** tanto a silhueta do inimigo (`drawFoe` `splitShift`) quanto o cartão do aliado (`drawHud` `splitShift` em duas metades clipadas) **partem-se ao meio** no eixo do corte, com faíscas tangenciais e recolhimento suave à poça.

### 2.4. `Peseh Metut` — *Gêmeas Wadjet* (`peseh_metut_vfx_canon.html`, `D-140` + `D-221` Fluida)
- **Estética e duração (`1.60 s`):** 100% egípcia 2D chapada e **fluida contínua** (`D-221`, zero `10 FPS`, zero `ctx.arc`, zero gradientes, zero hebraico, `#ffd84a` apenas sob `zahavMode`), com cartucho mural verde-Nilo/terracota (`#0f2e1e`, `#2c7a48`, `#78c850`, `#e6f5c8`, `#b86b35`, contorno `#0a0608`).
- **Pinça simétrica (`drawTwinWadjet`):** duas najas esguias de perfil ortográfico entram simultaneamente pelos lados esquerdo e direito (`0.00–0.28 s`), arremetem e fecham suas mandíbulas (`#0a0608` interior + presas marfim `#e6f5c8`) sobre o centro do alvo em `0.44 s` com estrela chapada de 16 pontas e `wobble`.
- **Sifão & Autoveneno:** 3 orbes mandala 2D (`rx == ry`) com *afterimages* voam em arco até o conjurador dentro de `clipOutsideLog()` (`+30 HP`), seguidos por 2 losangos de autoveneno (`+2 VENOM`). Nos cartões aliados (`256×52`), toda a pinça fica estritamente recortada por `withCardClip()`.

---

## 3. Regras Mecânicas Fechadas & Status para Implementação Godot 4

- **Status visual (`D-222` 100% fechada):** todas as **6 habilidades visuais (`HOWL`, `PRIMAL ROAR [ZAHAV]`, `MEND`, `UMBRAL SYPHON`, `VENOM BITE` e `Peseh Metut`)** têm protótipo HTML canônico aprovado pelo criador e congelado em `docs/vfx_refs/d222/`, além da remoção confirmada de `WAR CRY`; **implementação Godot 4: Lote 6A (`HOWL`, `PRIMAL ROAR`, `MEND`) e Lote 6B (`UMBRAL SYPHON`, `VENOM BITE`, `Peseh Metut`) feitos** (`skill_book.gd`, `playable_controller.gd`, `battle_controller.gd`, `skill_grotesque_fx.gd`, `animal_egyptian_fx.gd`, shaders `target_split` / `card_split`, `survival_data.gd`, `survival_world.gd`, `ally_ai.gd` e `tests/verify_d222_part_b_rules.gd`). Dano **fixo** (`flat_power`, esclarecido pelo criador em 2026-12-02: "fixo" = nenhum modificador que aumenta, sem ATK/MAK; a DEF do alvo **ainda mitiga**): base = `poder − DEF` (mín. 0), com `UMBRAL SYPHON` = `(25 + ceil(DEF/2)) − DEF` e `VENOM BITE` / `Peseh Metut` = `15 − DEF`; ritmo, SP, variação e crítico seguem as regras do motor. Cura e `+2 VENOM` do usuário entram quando os orbes chegam (`1.12 s` / `1.02 s`), sempre depois de arrancar o VENOM do alvo.
- **Regras mecânicas fechadas pelo criador (2026-12-01):**
  1. **Regra geral de escalonamento:** quando o texto da skill **não** menciona somar `ATK`/`MAK` do usuário, o valor base é fixo e **não soma `ATK`/`MAK`** (`UMBRAL SYPHON`: `25 + ceil(DEF_alvo / 2)` `PHYS` sem `ATK`; `VENOM BITE` / `Peseh Metut`: `15 PHYS` sem `ATK`).
  2. **`PRIMAL ROAR`:** **`+2 ATK`** stages para o usuário e todos os aliados + **`TAUNT`** no usuário (sem `BERSERK`).
  3. **`UMBRAL SYPHON`:** custo **`25% max_hp`** + `10 EN` e dano `PHYS` **`25 + ceil(DEF_alvo / 2)`** (sem somar `ATK` do usuário).
  4. **`VENOM BITE` & equivalente Animal `Peseh Metut`:** **exigem alvo com `VENOM >= 1`** (bloqueadas em alvos sem veneno); consome todos os stacks de `VENOM` (`+10 HP/stack`) **antes** de aplicar `2 VENOM` no usuário (inclusive quando conjurada em `SELF`).
  5. **Survival fora de combate e removidas (`skill_book.gd` / `survival_world.gd`):** mantém atalho de mapa de **`MEND` (`+20 HP / 4 EN`)**; remove o atalho de mapa de **`RENEW`** e registra `&"war_cry"` (e IDs legados removidos) em `REMOVED_IDS`.
