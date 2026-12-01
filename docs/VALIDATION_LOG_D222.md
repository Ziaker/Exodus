# Registro de Validação e Processo de Aceitação — D-222 (Lote 6 Final do Survival)

**Decisão:** `D-222` (`HOWL`, `PRIMAL ROAR [ZAHAV]`, remoção de `WAR CRY`, `MEND`, `UMBRAL SYPHON`, `VENOM BITE` + equivalente Animal `Peseh Metut`)  
**Status:** **6/6 visuais aprovados (`5` Mazik + `1` Animal Egípcio 2D fluido) + 1 remoção fechada pelo criador (2026-12-01)** · Especificação em [`docs/CANON_SKILLS_D222.md`](CANON_SKILLS_D222.md) · **Implementação Godot pendente**

---

## 1. Linha do Tempo Geral das Rodadas (`v1` → `v2` → `v3` → Canon)

| Rodada | Artefato / Arquivo | Escopo Testado | Veredito do Criador | Motivo / Direcionamento |
|---|---|---|---|---|
| **Rodada 1 (`v1`)** | `batch6_skills_vfx_v1.html` | 5 skills em `D-125`/`D-137` + modo dual (`Inimigos` × `Aliados 256×52`, `ALLY_CARD_SCALE = 0.72`); `WAR CRY` removida. | **Parcial (`MEND` Inimigos ok; restantes rejeitadas)** | Bocas muito mal feitas e ilegíveis (`HOWL`, `PRIMAL ROAR`, `VENOM BITE`); `MEND` dos aliados deveria preencher o cartão inteiro; `UMBRAL SYPHON` básico demais e sem princípios de animação. |
| **Rodada 2 (`v2`)** | `batch6_skills_vfx_v2.html` | Bocas anatômicas com garganta/língua/saliva/gengiva/15 dentes; `MEND` *full-card* `256×52` nos aliados; `UMBRAL SYPHON` com antecipação, S-curve, 6 olhos piscando, wind-up, smear contínuo, hit-stop e split nos dois modos. | **2/5 aprovadas (`MEND` completo + `UMBRAL SYPHON`)** · **3/5 ajustadas** | Criador aprovou **`MEND`** (inimigos e aliados) e **`UMBRAL SYPHON`**; pediu para simplificar as bocas deixando **fundo 100% preto** e **estilização mais básica dos dentes**. |
| **Rodada 3 (`v3` → Canon)** | [`batch6_skills_vfx_canon.html`](vfx_refs/d222/batch6_skills_vfx_canon.html) *(idêntico byte a byte a `batch6_skills_vfx_v3.html`)* | Preservou `renderMend()` e `renderUmbralSyphon()` idênticos byte a byte à `v2`; refez `drawGrotesqueMaw()` com interior `#000000` puro e 4+3 dentes triangulares simples. | **5/5 APROVADAS** | Decisão final do criador (2026-12-01): *"todos estao aprovados, atualize os documentos e faca questao de escrever o processo de aceitacao de cada"*. |

---

## 2. Processo de Aceitação por Skill

### 1. `HOWL` (`&"howl"`) — Aprovada na Rodada 3 (`v3`)
- **Briefing do criador (2026-12-01):** manter mecânica (`1 ACT / 4 EN / STAT / SELF` — ou 1 aliado cf. `D-183` — `+1 ATK` + `TAUNT` até a próxima rodada), definir que é **magia Mazik mas animais também podem usar**, e criar VFX próprio.
- **Rodada 1 (`v1`):** criada mandíbula rabisco abstrata + 3 anéis poligonais concêntricos + chevrons `+1 ATK` sobre Moiré `5×5` (`#8c3a5e`). **Rejeitada:** o criador apontou que a boca estava mal feita e mal dava para reconhecer o que significava.
- **Rodada 2 (`v2`):** introduzida `drawGrotesqueMaw()` com antecipação fechada, abertura elástica `eBack`, cavidade da garganta, língua, saliva, gengivas esculpidas e 15 dentes em cor clara (`#efe4d8`), com ondas sonoras atrás da boca. **Rejeitada por excesso de detalhe:** o criador pediu fundo totalmente preto e dentes menos detalhados.
- **Rodada 3 (`v3` — Aceitação final):** fundo da cavidade trocado para preto sólido (`#000000`), removendo língua, anel de garganta, saliva e gengivas; arcada simplificada para **4 dentes superiores + 3 dentes inferiores** triangulares gráficos em `#efe4d8` com contorno `#000000`. **Aprovada pelo criador** nos modos Inimigos e Aliados (`0.72×`).

### 2. `PRIMAL ROAR [ZAHAV de HOWL]` (`&"primal_roar"`) — Aprovada na Rodada 3 (`v3`)
- **Briefing do criador (2026-12-01):** transformada na **versão `ZAHAV` de `HOWL`**; remove `BERSERK` e adota **`TAUNT`**; o bônus de `ATK` passa a afetar **todos os aliados** (`TEAM`); custo sobe de `1 ACT / 3 HP` para **`2 ACT / 12 EN`**.
- **Rodada 1 (`v1`):** escalonada de `HOWL` com `#ffd84a` inato (`#c94816`), 4 ondas de choque largas e linhas douradas ligando aos outros 2 aliados/inimigos, exibindo `TAUNT` no usuário e `+2 ATK` em todo o time, sem hebraico. **Rejeitada:** mesmo problema da boca rabisco abstrata da `v1`.
- **Rodada 2 (`v2`):** aplicada a nova `drawGrotesqueMaw(..., { mode: 'roar' })` maior (`sc = k * 1.04`) com abertura vibrante e propagação para todos os aliados. **Rejeitada pelo excesso de detalhes na boca:** pediu fundo preto sólido e dentes mais simples.
- **Rodada 3 (`v3` — Aceitação final):** mesma simplificação da boca (`#000000` puro + 4+3 triângulos estilizados em `#ffd84a`), mantendo as ondas douradas ZAHAV em grupo e propagação visual aos 3 lutadores. **Aprovada pelo criador.**

### 3. `WAR CRY` (`&"war_cry"`) — Removida por decisão do criador
- **Situação inicial:** `2 ACT / 6 EN / STAT / TEAM`, `+1 ATK` para todo o time.
- **Decisão e aceitação (2026-12-01):** como `PRIMAL ROAR` passou a ser a evolução `ZAHAV` de `HOWL` com buff de `ATK` em área (`TEAM`), o criador determinou **remover `WAR CRY`** (*"war cry remove"*).
- **Verificação:** ausente em `v1`, `v2`, `v3` e no arquivo congelado (`war_cry_cnt: 0`); pendente remoção/migração em `scripts/core/skill_book.gd` (`REMOVED_IDS`).

### 4. `MEND` (`&"mend"`) — Aprovada na Rodada 2 (`v2`) e preservada 1:1 na `v3`
- **Briefing do criador (2026-12-01):** manter como está com cura **flat de `8 HP`** + limpeza de `BURN` e `BLEED` (`1 ACT / 4 EN / HEAL / SELF`), apenas necessitando de VFX.
- **Rodada 1 (`v1`):** suturas verde-jade (`#2f8a5b`), estilhaços de `BURN`/`BLEED` e 3 cruzes ascendentes sobre Moiré `5×5`.
  - **Veredito parcial do criador:** **`MEND` nos inimigos aprovado** (*"mend esta ok para inimigos"*); **nos cartões dos aliados rejeitado** por ser apenas um selo pequeno centrado em vez de ocupar o cartão inteiro (*"ja para os cartoes dos aliados deveria ser visualmente diferente preeenchendo o cartao inteiro"*).
- **Rodada 2 (`v2` — Aceitação final):** mantida idêntica nos inimigos (`drawMendFoeFx`) e criada a composição dedicada **`drawMendAllyFullCard`** sob `ctx.clip(card_rect)` (`256×52`): Moiré em toda a largura, moldura dupla rabisco nas bordas do cartão, ferida horizontal nos `256 px` zipada por **10 suturas cruzadas** da esquerda para a direita, *cleanse sweep* vertical cruzando os `256 px` e 5 cruzes de cura distribuídas no cartão todo. **Aprovada pelo criador** (*"quanto a mend ja esta bom e aprovado"*).
- **Rodada 3 (`v3`):** confirmada por hash/extrator Python como **100% idêntica byte a byte (`renderMend`) à `v2`**.

### 5. `UMBRAL SYPHON` (nova — substitui `DARK BOON`) — Aprovada na Rodada 2 (`v2`) e preservada 1:1 na `v3`
- **Briefing do criador (2026-12-01):** `2 ACT / 25% HP, 10 EN / MAGI / 1T` — das sombras dos pés do alvo surge uma foice de vários olhos que o corta no meio, causando `25 PHYS + ceil(DEF / 2)` como dano `PHYS`.
- **Rodada 1 (`v1`):** poça sombria nos pés (`#5e2c8a`), haste simples subindo linearmente com 5 olhos e um risco horizontal no alvo (sem cisalhamento nos cartões aliados). **Rejeitada duramente:** *"umbral syphon esta mt mal feito, sem nenhum principio da animacao, muito basico"*.
- **Rodada 2 (`v2` — Aceitação final):** reconstrução completa aplicando princípios de animação + correção de geometria feita em auditoria:
  - *Staging & Anticipation:* escurecimento de arena e poça nos pés com *squash & stretch* (`eBack`).
  - *Overlapping Action & Arcs:* haste S-curve em 5 segmentos + **6 olhos poligonais** abrindo em cascata e rastreando continuamente `(tx, ty)`.
  - *Wind-Up & Apex Hold:* recuo para trás (`+73°`) com congelamento tenso antes do ataque.
  - *Smear & Hit-Stop:* golpe `eInExpo`, lâmina acoplada por rotação contínua (`bAng = rad - 2.15`, corrigido durante auditoria da `v2` para eliminar flip de 1 frame ao cruzar `0°`), grande *smear* poligonal e *hit-stop* invertido (`1.24–1.35 s`).
  - *Follow-Through & Split físico:* deslocamento das metades superior e inferior (`splitShift`) **tanto na silhueta do inimigo quanto no cartão `256×52` do aliado**, seguido de recuo elástico amortecido de volta à poça.
  - **Aprovada pelo criador** (*"umbral syphon tambem esta aprovado"*).
- **Rodada 3 (`v3`):** confirmada por extrator Python como **100% idêntica byte a byte (`renderUmbralSyphon`) à `v2`**.

### 6. `VENOM BITE` (nova — substitui `RENEW`) — Aprovada na Rodada 3 (`v3`)
- **Briefing e regras fechadas (2026-12-01):** `1 ACT / 15 EN / STAT / ANY (incl. SELF) / IMEDIATO` — exige alvo com **`VENOM >= 1`** (não pode ser usada em alvo sem veneno); morde imediatamente, causa `15 PHYS` fixo ao contato (**sem somar `ATK`**), remove os acúmulos de `VENOM` curando `10 HP` de si por acúmulo **antes** de aplicar `2` stacks de `VENOM` no próprio usuário.
- **Rodada 1 (`v1`):** mandíbula serrilhada verde (`#5ea824`) + gotas + 6 orbes de veneno voando ao conjurador + bolhas `+2 VENOM`. **Rejeitada:** boca pouco legível como boca de presas.
- **Rodada 2 (`v2`):** usada `drawGrotesqueMaw(..., { mode: 'bite', venomDrip, smear })` com abertura de víbora, presas longas pingando veneno, fechamento rápido `eInExpo` + `smear` vertical e *hit-stop* ao contato, mantendo o sifão de `3 VENOM` (`+30 HP`) e autoenvenenamento (`+2 VENOM`). **Rejeitada por excesso de detalhe na boca:** pediu fundo preto sólido e dentes simplificados.
- **Rodada 3 (`v3` — Aceitação final):** cavidade preta pura (`#000000`), 4 dentes superiores (com os 2 caninos alongados gotejando veneno) e 3 dentes inferiores triangulares gráficos em `#e6f5b8` + contorno `#000000`, preservando `smear`, sifão e bolhas no usuário. **Aprovada pelo criador.**

### 7. `Peseh Metut` (Equivalente Animal de `VENOM BITE`) — Aprovada na Rodada 3 (`Opção 2: Gêmeas Wadjet`)
- **Nomenclatura & Briefing (2026-12-01):** nome proposto e aprovado pelo criador (**`Peseh Metut`**, *psḥ mtwt* = "Mordida de Veneno" em egípcio antigo, combinando com `D-142` `Metut iguep`), com mecânica 1:1 idêntica a `VENOM BITE` em estética **Animal Egípcia 2D fluida (`D-140` + `D-221`)**.
- **Rodada 1 (`peseh_metut_vfx_v1.html` — rejeitada):** naja única de perfil atacando lateralmente pela direita com capelo listrado + voo de 3 orbes mandala. **Rejeitada pelo criador**, pedindo mais 3 opções de cobra, sendo uma delas com a cobra surgindo estática fechando apenas a boca no impacto.
- **Rodada 2 (`peseh_metut_3options_v1.html` — rejeitada):** oferecidas 3 opções: (1) *Estática (só boca fecha)*, (2) *Uraeus Frontal simétrica* e (3) *Serpente Mural em S*. **Nenhuma selecionada:** criador pediu mais 3 abordagens (*"me da mais 3 opcoes"*).
- **Rodada 3 (`peseh_metut_3options_v2.html` — Aceitação final na `Opção 2`):** apresentadas 3 novas composições 2D fluidas: (1) *Uraeus Descendente* com marcas verticais de presas, **(2) *Gêmeas Wadjet* em pinça simétrica esquerda + direita**, e (3) *Selo das Presas* perfurando medalhão real. **Aprovada pelo criador:** *"opcao 2"*, congelada isoladamente em `peseh_metut_vfx_canon.html`.

---

## 3. Referências Canônicas Congeladas (`docs/vfx_refs/d222/`)

- **[`docs/vfx_refs/d222/batch6_skills_vfx_canon.html`](vfx_refs/d222/batch6_skills_vfx_canon.html)** — **SHA-256:** `dc2143511352fb9b1b9bb33ee6207e60567e6178a848d42ecb5c662d73ea1a66` (cópia fiel da `batch6_skills_vfx_v3.html`, verificada com `node --check rc: 0`, zero `ctx.arc`, zero gradientes, zero `shadowBlur`, zero hebraico, `#ffd84a` estrito a `PRIMAL ROAR`/preview ZAHAV, `war_cry_cnt: 0`, e proteção completa do Battle Log `y = 252..290`).
- **[`docs/vfx_refs/d222/peseh_metut_vfx_canon.html`](vfx_refs/d222/peseh_metut_vfx_canon.html)** — **SHA-256:** `968e1b48de2e5d59021d961e13e6c2bfe835d0d0c3353aba59333df02fdceae7` (somente **Opção 2 *Gêmeas Wadjet***, 100% fluida por `D-221`, 100% 2D chapada por `D-140`, zero `ctx.arc`, zero gradientes, zero `shadowBlur`, zero hebraico, `#ffd84a` restrito a `zahavMode`, modo dual Inimigos × Cartão `256×52` sob `withCardClip` + `clipOutsideLog`).
