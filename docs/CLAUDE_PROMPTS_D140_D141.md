# Guia e Prompts Faseados de Implementação — D-140 / D-141 (Claude / Agentes)

**Decisões:** D-140 · D-141 · D-138 · D-137 · 2026-11-28  
**Status:** **CANÔNICO — ESTÉTICA EGÍPCIA 2D (4/4), NOMENCLATURA EGÍPCIA E MECÂNICAS BASE APROVADAS; PRONTO PARA IMPLEMENTAÇÃO EM 3 FASES**  
**Referências obrigatórias antes de codar:**
- Definição estética, catálogo e arquitetura Godot 4: [`docs/ANIMAL_EGYPTIAN_VFX_STYLE.md`](ANIMAL_EGYPTIAN_VFX_STYLE.md)
- HTML canônico aprovado (4/4, modo Figuras Inimigos + modo Cartões Aliados `256×52`): [`docs/vfx_refs/animal_egyptian/animal_elements_vfx_canon.html`](vfx_refs/animal_egyptian/animal_elements_vfx_canon.html) e [`docs/vfx_refs/animal_egyptian/README.md`](vfx_refs/animal_egyptian/README.md)
- Índice de decisões (`D-138`, `D-139`, `D-140`, `D-141`): [`docs/DECISIONS.md`](DECISIONS.md)
- Regras obrigatórias de agentes (auditoria, `D-120` commit imediato, `D-130` testes só no `HEAD` atual, obrigação 13 dual Figuras × Cartões): [`AGENTS.md`](../AGENTS.md)

> [!IMPORTANT]
> **Regras invioláveis antes de começar:**
> 1. **D-119 / D-138:** nunca introduzir campo `affinity` em nenhuma skill.
> 2. **D-130:** sempre executar `git fetch origin --prune` e rodar testes/capturas apenas sobre a árvore principal atualizada (`main`).
> 3. **D-140 (100% 2D Egípcio):** ZERO 3D, ZERO gradientes, ZERO Moiré/warp, ZERO letras hebraicas, ZERO `#ffd84a` fora de `ZAHAV`; animação quantizada em **10 FPS** (`12 FPS` em estilhaços/projéteis rápidos).
> 4. **D-140 (Obrigação visual dual Figuras × Cartões):** todas as 4 magias DEVEM funcionar visualmente tanto sobre **figuras/sprites (inimigos)** quanto sobre **cartões de aliados (1–2 campanha e 3 Survival)** — nos aliados, recortadas **exatamente no tamanho do cartão (`status_rect`)** com composição panorâmica dedicada e **`0 px` sobre o Battle Log** (distinto de `ALLY_CARD_SCALE = 0.72` sem recorte da família grotesca `D-125`/`D-137`).
> 5. **Pendências sinalizadas ao implementador (registrar explicitamente na crítica para o autor confirmar):**
>    - (a) Duração de `SLOW` aplicado por `Seret` (`45%` de chance): adotar **`1` round** por padrão (alinhado a `CHILL` da `D-141`) até o autor confirmar se prefere `1` ou `2` rounds.
>    - (b) Letalidade de `VENO`: adotar que o dano por ação de `VENO` **pode reduzir o alvo a `0 HP`** (alinhado a `BURN` em EXODUS) e registrar na crítica para confirmação.
>    - (c) Distribuição de `Hapi`, `Qebeh`, `Metut` e `Seret` nos Animais do Survival **fica fora destas 3 fases** até o autor fechar o roster final dos Animais (conflito `Anubis`).

---

## Fase 1 — Motor de Combate D-141 (`VENO` permanente por ação global, `CHILL` `−2 AGI` infinito 1R, `Hapi` dispel de 1 buff, `Seret` `45% SLOW`)

```text
Leia AGENTS.md, docs/ANIMAL_EGYPTIAN_VFX_STYLE.md (§5 e §6), docs/DECISIONS.md (D-139, D-140, D-141) e docs/COMBAT_SPEC.md.
Execute `git fetch origin --prune` e trabalhe apenas sobre a árvore principal atualizada (`main`, D-130).

Implemente a FASE 1 da D-141 (regras puras de combate em `scripts/core/battle_unit.gd`, `scripts/core/skill_fx.gd` e `scripts/battle/playable_controller.gd`, sem alterar ainda o catálogo de skills nem o VFX):

1. Novo status negativo permanente e acumulável `VENO` (`D-141`):
   - Em `scripts/core/battle_unit.gd`:
     - Adicione `var venom_stacks: int = 0` (resetado no construtor/limpeza).
     - Adicione helper `apply_venom(stacks: int = 1) -> int`: soma `maxi(1, stacks)` em `venom_stacks` (novas fontes de veneno acumulam no mesmo contador) e mantém status `&"veno"` em `statuses` com `SkillFx.PERMANENT_ROUNDS` (ou gerenciado explicitamente sem expirar em `SkillFx.tick`). Garanta em `remove_status(&"veno")` que `venom_stacks = 0`.
   - Em `scripts/core/skill_fx.gd`:
     - Adicione `&"veno"` a `NEGATIVE_STATUSES` para que:
       - `SkillFx.cleanse_all(unit)` (`Tahorah` / limpezas de status negativos) remova `&"veno"` e zere `unit.venom_stacks = 0`;
       - `SkillFx.try_block_debilitating(target, &"veno")` permita que `STURDY` (`D-139`) bloqueie a aplicação de `VENO` (consumindo `STURDY`, após prioridade de `Haganah`/`Aegis Iris`);
       - `SkillFx.tick(unit)` **NÃO** expire `&"veno"` ao virar a rodada (permanente até ser dissipado/curado ou fim do combate).
     - Crie helper `SkillFx.apply_venom(target: BattleUnit, stacks: int = 1) -> int`.
   - Em `scripts/battle/playable_controller.gd` — **disparo em todo tipo de ação (`D-141`)**:
     - Em `_global_action_done(forced: bool = false)` (L2228): quando `not forced`, além de contar `tick_trap()`, percorra todas as unidades vivas (`state.units`) com `unit.venom_stacks > 0`:
       - Aplique `var vdmg := unit.venom_stacks` (`1` dano base + `1` por cada acúmulo adicional = `venom_stacks`) via `unit.take_damage(vdmg)` (ou helper padrão de dano sem mitigação/ritmo do controller, disparando número de dano no HUD e checando queda/vitória se chegar a `0 HP`).
       - Registre no log/evento (`"%s takes %d VENO damage."`).
     - **Auditoria obrigatória dos pontos de ação:** verifique todos os caminhos de execução de ações no `playable_controller.gd` (ataque, skill, reza, item, ação `IMEDIATO` como `Rock Body`, reação/contra-ataque, `PASS`/`REST` se contarem como ação executada) para garantir que **todo tipo de ação executada** chame `_global_action_done(false)` exatamente uma vez por ação (sem duplo disparo nem omissão), preservando os testes existentes de `trapped_actions` (`verify_d124_rules.gd`).

2. Redefinição canônica de `CHILL` (`D-141` — substitui o antigo `-25%` dano):
   - Em `scripts/core/battle_unit.gd`:
     - Adicione `var chill_stacks: int = 0`.
     - Adicione `apply_chill(stacks: int = 1, rounds: int = 1) -> int`: soma `maxi(1, stacks)` em `chill_stacks` (**sem teto — acumulação infinita**) e registra/renova `&"chill"` em `statuses` com `rounds = 1` (duração `1 round`).
     - Em `remove_status(&"chill")`: zere `chill_stacks = 0`.
     - Em `effective_agi()` (L227): aplique `- (chill_stacks * 2)` somado aos `agi_buffs`, mantendo **`maxi(1, ...)`** (nunca `0` ou negativo, preservando `BattleMath.counter_red_duration` e `BattleState` sem jamais mutar `stats.agi` nem `sp_base()`).
   - Em `scripts/core/skill_fx.gd`:
     - Adicione constante `const CHILL_AGI_PER_STACK := 2` e `const CHILL_ROUNDS := 1`.
     - **REMOVA** a regra antiga de `CHILL` em `out_mult(attacker)` (`CHILL_MULT := 0.75`) e em `consume_attack(attacker)` (que apagava `chill` no primeiro ataque) — pela `D-141`, `CHILL` não reduz mais dano nem some ao atacar; ele reduz `2 AGI` por acúmulo e dura `1 round` (expirando no `SkillFx.tick(unit)`).
     - Atualize `apply_status(target, &"chill", rounds)` (ou adicione `apply_chill(target, stacks := 1, rounds := CHILL_ROUNDS)`) para acumular em `target.chill_stacks` com duração `1 round`.
     - Em `cleanse_all(unit)`: garanta `unit.chill_stacks = 0` ao remover `&"chill"`.
     - **Atenção a testes antigos:** verifique via `git grep chill tests/` se algum teste legado testava o antigo `CHILL_MULT = 0.75` e atualize-o para a nova regra canônica `D-141` (citando explicitamente a atualização no relatório).

3. Remoção de 1 buff positivo para `Hapi` (`SkillFx.dispel_one_positive`, `D-141`):
   - Regra canônica: **remove 1 buff positivo do alvo — o maior ou o último aplicado**.
   - Em `scripts/core/battle_unit.gd`:
     - Adicione histórico leve `var positive_buff_log: Array[StringName] = []` (ou registro por tipo de buff positivo aplicado: `&"sturdy"`, `&"haganah"`, `&"atk_stages"`, `&"mak_stages"`, `&"def_stages"`, `&"def_round_stages"`, `&"mef_stages"`, `&"agi_buffs"`, `&"sp_buffs"`, `&"gevurah"`, `&"zohar"`, `&"taunt"`, `&"regen"`, `&"mends"`, `&"high_speed"`), anexando a chave sempre que um buff positivo é concedido (e limpando entradas obsoletas ao expirar/remover).
   - Em `scripts/core/skill_fx.gd`:
     - Implemente `static func dispel_one_positive(unit: BattleUnit) -> StringName`:
       - Se não houver nenhum buff positivo ativo, retorna `&""`.
       - Calcula a magnitude/prioridade dos buffs ativos (ex.: buffs com maior número de estágios/valor acumulado ou `STURDY +15` / `shield` empatados resolvem pelo **último aplicado** em `positive_buff_log`; se houver 1 estágio em cada, remove o **último aplicado**).
       - Remove **exatamente 1** buff positivo (removendo com limpeza completa — ex.: se remover `&"sturdy"`, zera `sturdy_def_bonus` e `sturdy_zahav`; se remover `&"sp_buffs"`, desconta o SP correspondente via `add_sp(-amount)` igual a `dispel_positive`; se remover um buff empilhável de estágios, documente se remove a entrada/estágio inteiro daquele buff) e retorna o `StringName` removido para o Battle Log.

4. Suporte a `SLOW` com chance configurável (`Seret`, `45%`):
   - Em `playable_controller.gd` / `skill_fx.gd`: garanta que `"fx": {"status": "slow", "rounds": 1, "chance": 45}` funcione em skills `"kind": "strike", "magic": true` (alvo único `1T`), respeitando `STURDY`/`Haganah` via `_try_block_debilitating(target, &"slow")` e o `BattleState` existente (`D-106`, onde quem tem `&"slow"` age por último independente da `AGI`).

5. Testes e auditoria obrigatória:
   - Crie `tests/verify_d141_rules.gd` cobrindo 100% das regras acima:
     - `VENO`: permanente através de múltiplos `SkillFx.tick` (não expira por rodadas), acumula entre múltiplas aplicações/fontes (`1 -> 2 -> 3`), causa `venom_stacks` de dano em todo tipo de ação (`_global_action_done(false)`), não dispara em `forced = true`, é bloqueado por `STURDY` (quebrando `STURDY`), é limpo por `Tahorah` (`cleanse_all`).
     - `CHILL`: reduz `2 AGI` por stack (`1 stack -> -2`, `3 stacks -> -6`, `50 stacks -> piso AGI >= 1` sem mutar `stats.agi` nem `sp_base()`), não reduz mais dano (`out_mult == 1.0`), não some em `consume_attack`, expira em exatamente `1 round` no `SkillFx.tick`, e afeta ordem de turnos (`BattleState`) e ponteiro vermelho (`BattleMath`).
     - `dispel_one_positive`: retorna `&""` sem buffs; remove apenas 1 buff quando há vários (respeitando maior/último aplicado), zera `+15 DEF` ao remover `STURDY`, desconta SP ao remover `sp_buffs`, preserva os demais buffs ativos.
     - `SLOW`: mantém unidade no fim da fila independente da `AGI`, bloqueável por `STURDY`, limpo por `Tahorah`.
   - Rode no Godot headless sobre o `HEAD` atual (`D-130`): `verify_d141_rules.gd`, `verify_d139_rules.gd`, `verify_d131_rules.gd`, `verify_d124_rules.gd`, `verify_skill_fx.gd` e `verify_new_prayers.gd`.
   - Audite, corrija qualquer defeito/regressão e commite + push imediatamente (`D-120`).
```

---

## Fase 2 — Catálogo Canônico D-141 (`Hapi`, `Qebeh`, `Metut`, `Seret` no `SkillBook`) + HUD Adaptativo (`VENO` e `CHILL×N`)

```text
Leia AGENTS.md, docs/ANIMAL_EGYPTIAN_VFX_STYLE.md (§5 e §6) e confirme que a Fase 1 da D-141 está em `origin/main`.
Execute `git fetch origin --prune` e trabalhe apenas sobre o `HEAD` atual (`main`, D-130).

Implemente a FASE 2 da D-141:

1. Registre as 4 magias genéricas canônicas em Egípcio Antigo em `scripts/core/skill_book.gd`:
   - **ZERO campo `affinity`** (`D-119`/`D-138`), taxonomia oficial `cat: "MAGI"`, `dmg_type: "MAGI"`, `targets: "1T"`, `"kind": "strike"`, `"magic": true`, `"marks": [0.5]`, **`"vfx_style": "egyptian_2d"`** (e **NÃO** `"grotesque": true`):
     - `&"hapi"`: `"name": "HAPI"`, `acts: 2`, `en: 8`, `power: 10`, `fx: {"dispel_one_positive": true}`, `info: "HAPI 2 ACT / 8 EN (MAGI, 1T): power 10 water magic (+MAK) and washes away 1 positive buff (highest or latest)."`
     - `&"qebeh"`: `"name": "QEBEH"`, `acts: 2`, `en: 8`, `power: 12`, `fx: {"chill_stacks": 1, "rounds": 1}`, `info: "QEBEH 2 ACT / 8 EN (MAGI, 1T): power 12 ice magic (+MAK); inflicts CHILL (-2 AGI per stack, stacks infinitely, 1 round)."`
     - `&"metut"`: `"name": "METUT"`, `acts: 2`, `en: 8`, `power: 8`, `fx: {"venom_stacks": 1}`, `info: "METUT 2 ACT / 8 EN (MAGI, 1T): power 8 venom magic (+MAK); inflicts permanent VENO (1 DMG per global action per stack, stacks)."`
     - `&"seret"`: `"name": "SERET"`, `acts: 2`, `en: 8`, `power: 10`, `fx: {"status": "slow", "rounds": 1, "chance": 45}`, `info: "SERET 2 ACT / 8 EN (MAGI, 1T): power 10 briar magic (+MAK); 45% chance to inflict SLOW (acts last regardless of AGI)."`
   - Conecte a aplicação desses 4 `fx` no caminho de acerto de `scripts/battle/playable_controller.gd` (tanto jogador → inimigo quanto inimigo → herói, incluindo contra-ataque), exibindo mensagens claras no Battle Log (`"washed away STURDY!"`, `"CHILL x2 (-4 AGI)!"`, `"VENO x1!"`, `"SLOW!"`).
   - **Não distribua ainda** estas 4 magias nos demônios existentes do Survival nem altere o roster de Animais (aguarda definição do roster final pelo criador).

2. Atualize o HUD adaptativo de status (`scripts/battle/status_icons.gd`, `scripts/battle/playable_hud.gd` e `tools/capture_status_gallery.gd`):
   - Em `scripts/battle/status_icons.gd`:
     - Adicione **`veno`** logo após `burn`:
       ```gdscript
       if u.venom_stacks > 0 or u.has_status(&"veno"):
           _add(list, "veno", "VENO", "VNO", Kind.STATUS, maxi(1, u.venom_stacks))
       ```
     - Atualize **`chill`** para expor o contador de stacks (`×N` quando `chill_stacks > 1`):
       ```gdscript
       if u.chill_stacks > 0 or u.has_status(&"chill"):
           _add(list, "chill", "CHILL", "C-", Kind.DEBUFF, maxi(1, u.chill_stacks))
       ```
   - Em `scripts/battle/playable_hud.gd` (`_draw_status_glyph`):
     - Adicione a gravura monocromática **`"veno"`**: presa dupla / gota tóxica com fenda (distinta da gota de `bleed` — ex.: duas presas curvas de Uraeus sobre gota pequena ou frasco/gota dividida com ponto escuro interno), mantendo todas as 29 gravuras anteriores (`bleed`, `burn`, `chill`, `slow`, `sturdy`, `shield` `ה`, etc.) intactas.
   - Em `tools/capture_status_gallery.gd`:
     - Inclua `u.apply_venom(2)` e `u.apply_chill(3)` no setup da galeria para inspecionar visualmente a nova gravura `VENO×2` e `CHILL×3` junto às demais.

3. Testes e auditoria obrigatória:
   - Crie `tests/verify_d141_skills.gd` validando todas as 4 definições em `SkillBook` (custos `2 ACT / 8 EN`, `vfx_style == "egyptian_2d"`, `grotesque == false`, ausência total de `affinity`), resolução completa em batalha das 4 skills (incluindo `Hapi` dissipando 1 buff, `Qebeh` empilhando `CHILL`, `Metut` empilhando `VENO` permanente e causando dano na ação seguinte, `Seret` aplicando `SLOW`) e presença/formatação de `VENO×N` e `CHILL×N` em `StatusIcons.of()`.
   - Rode `verify_d141_skills.gd`, `verify_d141_rules.gd`, `verify_status_icons.gd`, `verify_playable_feedback.gd`, `verify_d139_skills.gd` e `verify_d131_skills.gd` no Godot headless sobre o `HEAD` atual (`D-130`), capture a galeria atualizada (`tools/capture_status_gallery.gd`), inspecione a imagem, corrija qualquer defeito e commite + push (`D-120`).
```

---

## Fase 3 — Motor VFX `AnimalEgyptianFX` (Arte Egípcia 100% 2D — `D-140`) + Coreografias 1:1 (`Hapi`, `Qebeh`, `Metut`, `Seret`) em Figuras E Cartões (`status_rect`)

```text
Leia AGENTS.md (especialmente obrigação 13 — dual Figuras × Cartões), docs/ANIMAL_EGYPTIAN_VFX_STYLE.md (§1–§7),
docs/vfx_refs/animal_egyptian/README.md e docs/vfx_refs/animal_egyptian/animal_elements_vfx_canon.html.
Confirme que as Fases 1 e 2 da D-141 estão em `origin/main`.
Execute `git fetch origin --prune` e trabalhe apenas sobre o `HEAD` atual (`main`, D-130).

Implemente a FASE 3 (D-140) em `scripts/battle/animal_egyptian_fx.gd` e `scripts/battle/playable_controller.gd`,
com fidelidade 1:1 absoluta ao HTML canônico aprovado (`animal_elements_vfx_canon.html`):

1. Novo nó dedicado `AnimalEgyptianFX` (`scripts/battle/animal_egyptian_fx.gd`):
   - `class_name AnimalEgyptianFX extends Node2D`, `z_index = 50`, espaço de design `816×624` (lógico × `1.5`, como `SkillGrotesqueFX`).
   - **ZERO shaders de Moiré/warp, ZERO 3D, ZERO gradientes, ZERO letras hebraicas.**
   - **Paletas minerais canônicas (§3):**
     - `INK = Color("0a0608")`, `PAPYRUS = Color("d4c198")`, `ZAHAV_GOLD = Color("ffd84a")`.
     - `PAL_AQUA`, `PAL_CRYO`, `PAL_VENO`, `PAL_LEAF` com `palette_for(elem: StringName, is_zahav: bool = false) -> Dictionary`.
     - **Guard obrigatório:** `#ffd84a` NUNCA aparece quando `is_zahav == false`.
   - **Quantização temporal:** `q_time(t: float, fps: float = 10.0) -> float` (`floor(t * fps) / fps`).
   - **Recorte estrito no modo Cartão de Aliado (`is_ally == true`, D-140):**
     - Crie subárvore reutilizável `_card_clip: Control` (`clip_contents = true`, `mouse_filter = Control.MOUSE_FILTER_IGNORE`) contendo `_card_drawer: Control` que chama `_draw_on_card(_card_drawer)`.
     - Ao atingir um herói (`is_ally == true`), posicione `_card_clip` exatamente em `card_rect` (`hud.status_rect(idx)` convertido para espaço `816×624` + `Vector2(shake_x, 0)`) e desenhe `draw_back` + `draw_front` em coordenadas locais `(0, 0, card_rect.size.x, card_rect.size.y)` — garantindo **exatamente o tamanho e recorte do cartão** (1, 2 ou 3 heróis) e **`0 px` sobre o Battle Log**.
     - **Atenção ao modo Figuras (Inimigos, `is_ally == false`):** verifique no `PlayableHUD` como os sprites inimigos são desenhados; para que o cartucho/escorpião/selo (`draw_back`) não apague a silhueta do inimigo, posicione uma camada `_back_layer` atrás da arte do inimigo (ou use hook limpo em `PlayableHUD` / transparência controlada sobre o sprite se desenhado acima), mantendo `draw_front` por cima do inimigo em `z_index = 50`. Documente na crítica a solução exata adotada e verifique visualmente nas capturas que o sprite do inimigo permanece 100% legível!

2. Porte 1:1 das 16 primitivas de `animal_elements_vfx_canon.html` (espessura mínima `1.5 px` reais em `816×624`, `antialiased = false`):
   - `_flat_poly`, `_flat_line`, `_draw_egyptian_border`, `_draw_mural_cartouche` (`bh = 4 px` e `alpha = 0.68` no cartão; `bh = 7 px` e `alpha = 0.96` no inimigo), `_draw_egyptian_eye`.
   - `AQUA`: `_draw_nile_band` (período exato `fmod(phase, tooth)` sem salto de loop), `_draw_egyptian_jar`, `_draw_egyptian_fish`.
   - `CRYO`: `_draw_ice_spear`, `_draw_ice_fang`, `_draw_frost_glyph`.
   - `VENO`: `_draw_uraeus_cobra`, `_draw_scorpion_glyph`.
   - `LEAF`: `_draw_thorn_whip`, `_draw_blade_leaf`, `_draw_briar_crest`.

3. As 4 coreografias 1:1 com tempos de impacto exatos (funcionando em **Figuras** e **Cartões 1–3 heróis**, escalando repetições horizontais conforme `box.size.x` nos cartões largos de 1–2 heróis):
   - `play_hapi(caster, target, is_zahav := false, show_cartouche := true)` — `2.80 s`, `HIT_HAPI := 0.85`.
   - `play_qebeh(caster, target, is_zahav := false, show_cartouche := true)` — `2.85 s`, trava `0.82 s`, `HIT_QEBEH := 1.44`.
   - `play_metut(caster, target, is_zahav := false, show_cartouche := true)` — `2.85 s`, `HIT_METUT := 0.76`.
   - `play_seret(caster, target, is_zahav := false, show_cartouche := true)` — `2.80 s`, `HIT_SERET := 0.86`.
   - Inclua `is_busy() -> bool` e `wait_age(start: float, age: float)` compatíveis com a interface de `SkillGrotesqueFX`.

4. Integração em `scripts/battle/playable_controller.gd`:
   - Instancie `egyptian_fx: AnimalEgyptianFX` junto a `grotesque_fx` (L180).
   - Inclua `egyptian_fx.is_busy()` nas guardas de espera (L1643 e L1701).
   - Em `_gfx_start` e `_gfx_wait` (L2634–2686): roteie skills com `String(SkillBook.def(skill).get("vfx_style", "")) == "egyptian_2d"` para `egyptian_fx` (`&"hapi"`, `&"qebeh"`, `&"metut"`, `&"seret"`), preservando 100% o roteamento de `SkillGrotesqueFX` (`D-124`/`D-131`/`D-139`) e `PrayFX` (`D-113`).
   - Em todos os impactos das 4 magias, garanta que o dano/status só é aplicado no instante exato `HIT_*` e que o número de dano padrão (`DamageLayer`, `z_index = 100`) continua visível acima do efeito.

5. Testes headless + capturas reais nos 2 modos (`D-130` + `D-140` + `AGENTS.md`):
   - Crie `tests/verify_d140_vfx.gd` testando:
     - Todas as 4 coreografias em **Inimigos (Figuras)** e em **Aliados (2 cartões campanha e 3 cartões Survival)**.
     - **Guarda geométrico obrigatório:** no modo Aliados, `_card_clip.clip_contents == true`, `_card_clip.size == card_rect.size`, `_card_clip.position.y >= BATTLE_LOG_RECT.end.y` (**`0 px` sobre o Battle Log**), zero polígonos inválidos/triangulação falhada no log do Godot.
     - **Guarda de exclusividade:** `#ffd84a` ausente quando `is_zahav == false` e presente quando `is_zahav == true`; zero letras hebraicas; `q_time` quantizado em `10 FPS`.
     - Roteamento completo via `PlayableController` sem regredir `verify_d139_vfx.gd`, `verify_d131_vfx.gd`, `verify_d124_vfx.gd` e `verify_playable_feedback.gd`.
   - Crie `tools/capture_d140_all.gd` (e/ou `tools/record_d140_all.gd`) capturando os quadros-chave (antecipação, impacto/freeze-frame, rescaldo) de **todas as 4 magias em ambos os modos: Figuras (Inimigos) e 3 Cartões Survival** sobre o `HEAD` atual (`D-130`).
   - **Abra e inspecione visualmente TODAS as capturas** (caçando cortes, sobreposição no Battle Log, texto do cartão ilegível, espessuras quebradas ou inimigo escondido pelo cartucho), corrija imediatamente qualquer defeito, re-capture, rode toda a suíte afetada, commite + push (`D-120`) e apresente as capturas ao criador para aprovação visual final (`AGENTS.md` obrigação 7).
```
