# Anpu / Duat / Combate / Overworld — 9 ajustes (2026-11-30) Implementation Plan

> **For Codex:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Resolver os 9 pontos levantados pelo criador: (1) aprendizado de magias do Anpu, (2) opacidade indevida de inimigos, (3) linha de ritmo aparecendo atrás do inimigo, (4) Duat em mímicas, (5) dano imenso mesmo bloqueando, (6) ataques após o efeito, (7) battle log mais informativo, (8) feedback visual do overworld, (9) faixas de Duat nas bordas dos inimigos.

**Architecture:** Correções localizadas nos módulos já existentes: `scripts/battle/playable_hud.gd` (render 2D: silhuetas, trilhas de ritmo, log, indicadores), `scripts/battle/playable_controller.gd` (pipeline de dano/efeito e eventos), `scripts/survival/survival_duat.gd` + `scripts/survival/survival_battle.gd` (regras do Duat, mímico e seleção de alvo), `scripts/survival/survival_world.gd` (interações do mapa 3D) e `scripts/core/battle_math.gd` / `scripts/survival/survival_data.gd` (fórmula de dano e escalonamento de elite). Cada item ganha um teste headless dedicado; mudanças visuais ganham captura e aguardam o julgamento do criador (AGENTS.md, obrigação 7).

**Tech Stack:** Godot 4.7.2 (`Godot_v4.7.2-stable_win64_console.exe`), GDScript tipado, testes `SceneTree` em `tests/verify_*.gd`, capturas `tools/capture_*.gd`, git em `main`.

---

## 0. Pré-condições e limites (ler antes de qualquer tarefa)

1. **Árvore suja:** `git status --short` no início desta sessão lista dezenas de arquivos modificados e não rastreados (trabalho do próprio criador). **Não sobrescrever, não fazer `checkout`, `reset`, `clean` ou `stash` alheio.** Todas as edições deste plano são pontuais (`edit`), sobre os arquivos como estão.
2. **D-130:** testes e capturas rodam somente sobre a árvore principal atualizada (`git fetch origin --prune` + rebase em `main`), nunca em worktrees de `.claude/worktrees/*`, cópias `captures/*/base` ou commits antigos. Toda evidência cita `git rev-parse HEAD`.
3. **Numeração de decisões:** índice canônico é `docs/DECISIONS.md` (última entrada: **D-217**). Nenhuma decisão nova é registrada sem reservar o ID lá e conferir colisão com outra sessão (obrigação 10).
4. **Commit/push:** D-120 (AGENTS.md) manda commitar ao concluir; a regra global do usuário (`CLAUDE.md`) exige autorização explícita. **Conflito sobe ao criador antes de qualquer commit** — os passos "Commit" abaixo ficam marcados como pendentes de autorização.
5. **Validação visual:** nenhum captura é chamada de "aprovada", "aceitável" ou "próxima da referência" pelo agente. Apresentar a captura e **aguardar o criador**.

### Comando de teste padrão (usar em todos os passos de verificação)

```powershell
$exe = ".\Godot_v4.7.2-stable_win64_console.exe"
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_<NOME>.gd
```

Critério de aprovação de teste: última linha contém `FAILURES: 0` (ou equivalente) e `exit code 0`.

### Mapa dos 9 itens

| # | Item | Tarefa(s) | Status / Bloqueio |
|---|------|-----------|-------------------|
| 1 | Anpu aprende magias novas? | T1 (diagnóstico) + T2 (implementação) | **Implementado e verificado (D-218)** |
| 2 | Inimigos com opacidade reduzida indevidamente | T3 | **Implementado e verificado** |
| 3 | Linha de ritmo atrás do inimigo | T4 | **Implementado e verificado** (`z_index = 120`, validado em captura) |
| 4 | Duat em mímicas | T5 | **Implementado e verificado** |
| 5 | Dano imenso bloqueando (elites/mímicas) | T6 | **Implementado e verificado** (D-208 sem ES no `match_sp`) |
| 6 | Ataque depois do efeito | T7 | **Implementado e verificado** |
| 7 | Battle log muito simples | T8 | **Implementado e verificado (D-219)** |
| 8 | Falta feedback visual no overworld | T9 | **Implementado e verificado** (Vinheta + Faixa Rabiscada 10 FPS + Props 3D/Câmera; captura pronta para validação) |
| 9 | Faixas de Duat nas bordas do inimigo | T10 | **Implementado e aprovado** (2 faixas inferiores entalhadas + rabisco alvo branco/verde) |

---

## Decisões pendentes (bloqueiam as tarefas marcadas)

- **DG-1 (item 1) — RESOLVIDA pelo criador em 2026-12-01, registrada como D-218.** Diagnóstico: hoje não existe forma de o Anpu aprender magias novas (`ANUBIS_SKILLS` fixo em `survival_data.gd:169`; absorção só do Fallen; `learn_skill()` só em eventos). Decisão: no **HETEM SEK**, uma das 3 opções de recompensa vira "aprender uma magia da alma", sorteada entre as magias que a alma tinha. Se o Anpu já souber a magia, aprende de novo como **upgrade permanente da própria magia**. A raridade do upgrade é a **maior** entre a da opção (`COMMON/RARE/EPIC` de `SurvivalAbsorb`) e a da alma (comum / elite-mímico / guardião). Tabela: `COMMON` → `+4` de dano (só em magias que causam dano; senão `−4 EN`); `RARE` → `−8 EN` (qualquer magia); `EPIC` → `−1 ACT` ou `−12 EN`, sorteado (qualquer magia). Tetos: dano até `+20`, EN e ACT nunca abaixo de 1. Qualquer magia pode receber redução de custo; só o `+4 dano` é exclusivo das que causam dano.
- **DG-2 (item 7) — RESOLVIDA pelo criador em 2026-12-01, registrada como D-219.** Revogação parcial de D-057/D-110: o log ganha uma **linha de intenção** antes da ação e o **resultado detalhado** com nome da magia/efeito e bloqueio; a linha telegráfica de resultado permanece.
- **DG-3 (item 5):** se a causa confirmada for o escalonamento D-208 ("elite entra com o exato SP do principal"), corrigir a fórmula de dano **não** basta sem decidir se D-208 permanece. **Perguntar ao criador** antes de alterar `match_sp`/`empower`.
- **DG-4 (itens 3, 8, 9):** forma/cor/posição exata das faixas, do toast do mapa e da trilha de ritmo são decisões visuais do criador. O agente implementa a mecânica, captura e **aguarda o julgamento**.

---

## T1 — Diagnóstico documentado: como o Anpu aprende magias hoje

**Files:**
- Modificar: `docs/SURVIVAL_MODE.md` (seção "Anpu")
- Teste: nenhum (diagnóstico)

**Step 1:** Confirmar no código os três pontos de DG-1 e escrever no docs a resposta factual: "Anpu não aprende magias novas; a lista é fixa; apenas o Fallen aprende por absorção e humanos aprendem rezas com o sacerdote."

**Step 2:** Verificar com grep de auditoria:

```powershell
Select-String -Path scripts/survival/survival_data.gd,scripts/survival/survival_state.gd,scripts/survival/survival_allies.gd,scripts/battle/battle_controller.gd -Pattern "ANUBIS_SKILLS|learn_skill|learnable|learns"
```

Expected: confirma `ANUBIS_SKILLS` fixo, `learn_skill` só em eventos, `learnable` só no Fallen.

**Step 3:** Registrar a pergunta DG-1 ao criador. **Não** escrever código de aprendizado.

**Step 4:** Se o criador responder, criar a decisão numerada em `docs/DECISIONS.md` (reservar ID após D-217) e seguir para T2.

**Step 5:** Commit — pendente de autorização (ver §0.4).

---

## T2 — Implementar aprendizado de magias do Anpu (D-218)

**Files:**
- Modificar: `scripts/survival/survival_state.gd:43,1127`
- Modificar: `scripts/survival/survival_allies.gd:148`
- Modificar: `scripts/survival/survival_battle.gd` (ponto de ganho, a definir por DG-1)
- Teste: `tests/verify_d218_anpu_learn.gd` (novo; D-218)

**Step 1:** Escrever o teste falhante com o mecanismo **exato** decidido pelo criador. Esqueleto (preencher conforme a resposta):

```gdscript
extends SceneTree
const SANDBOX := preload("res://tests/progress_sandbox.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
    SANDBOX.begin(); call_deferred("_run")
func check(ok: bool, reason: String) -> void:
    checks += 1
    if not ok: failures += 1; printerr("FAIL: " + reason)
func _run() -> void:
    SurvivalState.reset()
    # D-218: disparar HETEM SEK com alma que tem magia e verificar a opção de aprendizado.
    var skills: Array = SurvivalState.hero_member().get("skills", [])
    check(skills.has(&"<magia decidida>"), "Anpu learned the decided spell")
    print("VERIFY_ANPU_LEARN: %d checks, FAILURES: %d" % [checks, failures])
    quit(1 if failures > 0 else 0)
```

**Step 2:** Rodar e confirmar que falha:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d218_anpu_learn.gd
```

Expected: `FAIL: Anpu learned the decided spell`, `FAILURES: 1`.

**Step 3:** Implementar o mínimo: acrescentar a magia à ficha do herói Anpu no ponto decidido, usando `SurvivalState.learn_skill()` ou extensão equivalente, preservando saves antigos (`_migrate_anpu`, `survival_state.gd:581`).

**Step 4:** Rodar o teste e a regressão Duat:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d218_anpu_learn.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d167_duat.gd
```

Expected: ambos com `FAILURES: 0`.

**Step 5:** Commit — pendente de autorização.

---

## T3 — Inimigos sempre opacos (item 2)

**Files:**
- Modificar: `scripts/battle/playable_hud.gd:420,1167`
- Teste: `tests/verify_foe_opacity.gd` (novo)

**Causa confirmada:** `_draw_enemy` calcula `var solid := 1.0 - FOCUS_FOE_FADE * focus_fade(unit)` e multiplica `ink.a` (linha 1168), bem como a sombra. `FOCUS_FOE_FADE = 0.7` (linha 420). `focus_fade` é alimentado por `tick_focus()` (linhas 474-481): todo inimigo que não é ator/alvo/reator **`e`** que não está em `focus_lit()` fica com `fade → 1`, ou seja, `solid → 0.3` (30% de opacidade) — exatamente o sintoma.

**Step 1:** Escrever teste falhante que inspeciona a cor usada no desenho do inimigo. Duas opções concretas (escolher a menor alteração após ler `focus_lit`): expor um helper puro `foe_ink_alpha(unit) -> float` no HUD e testá-lo, ou fabricar um inimigo fora de foco e verificar que o valor retornado é `1.0`:

```gdscript
func check(...) ...
var hud: Control = load("res://scripts/battle/playable_hud.gd").new()
var foe := BattleUnit.new(&"foe", "FOE", UnitStats.new(), false)
check(is_equal_approx(hud.foe_ink_alpha(foe), 1.0), "A foe is always fully opaque")
```

**Step 2:** Rodar; expected `FAIL: A foe is always fully opaque`.

**Step 3:** Implementar: em `_draw_enemy`, trocar `var solid := 1.0 - FOCUS_FOE_FADE * focus_fade(unit)` por `var solid := 1.0` e remover a constante `FOCUS_FOE_FADE` se ficar órfã. Manter `focus_lift` (o avanço de quem age, aprovado em D-132) e o fade dos **cartões de aliados** (`playable_hud.gd:919`), que não é afetado por este item. Se o helper `foe_ink_alpha` for adotado, centralizar ali o cálculo.

**Step 4:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_foe_opacity.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_layout_cache.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_used_marks.gd
```

Expected: `FAILURES: 0` nos três.

**Step 5:** Captura (visual): criar `tools/capture_foe_opacity.gd` com quadros em `plan`, `timing`, `result` e `target`, cobrindo 1, 2 e 3 inimigos. Abrir e inspecionar cada imagem, caçar inimigo esmaecido, sombra transparente ou `STURDY` com alpha errado. Apresentar ao criador e **aguardar julgamento** (DG-4).

**Step 6:** Commit — pendente de autorização.

---

## T4 — Trilha de ritmo sempre à frente do inimigo (item 3)

**Files:**
- Modificar: `scripts/battle/playable_hud.gd:755-760` (`attack_rail_rect`), `scripts/battle/playable_hud.gd:588-603` (`counter_rail_rects`)
- Modificar (se necessário): `scripts/battle/playable_controller.gd:162-169` (`z_index`)
- Teste: `tests/verify_rhythm_front.gd` (novo)
- Captura: `tools/capture_rhythm_front.gd` (novo)

**Step 1 — reproduzir antes de corrigir:** capturar a barra em `_manual_rhythm` (`playable_controller.gd:1548-1568`) para: (a) ataque do herói a cada coluna de inimigo, (b) ataque inimigo com `timing_role = DEFEND`, (c) contra-ataque com `counter_rail_rects`. Verificar em qual dos casos a linha fica geometricamente atrás da silhueta. **Não escolher a correção antes desta captura.**

**Step 2:** Escrever teste falhante sobre a geometria. Exemplo de invariante a testar (ajustar após Step 1):

```gdscript
for i in hud.opponents.size():
    var art := hud.enemy_sprite_rect(i)
    var rail := hud.attack_rail_rect(i)
    check(rail.position.y >= art.end.y, "Attack rail %d is in front of the sprite" % i)
    check(rail.size.x > 0.0 and rail.size.y > 0.0, "Attack rail %d has size" % i)
```

**Step 3:** Rodar; expected `FAIL` em pelo menos uma coluna.

**Step 4:** Implementar a correção no ponto confirmado. Candidatos (usar apenas o que o Step 1 justificar):
- Derivar `attack_rail_rect` de `enemy_sprite_rect(index)` em vez de `enemy_column(index)`, usando `clampi(index, 0, opponents.size()-1)` — elimina o fallback `maxi(0, -1)` da linha 759.
- Manter `timing_at_log` como exceção (a trilha vai no Battle Log por decisão anterior).
- Garantir precedência de desenho: `rhythm.z_index` e `counter.z_index` (`playable_controller.gd:165,169`) acima de qualquer camada que desenhe a silhueta; o HUD não define `z_index` (confirmado por grep), então o valor atual `2` já precede o HUD — se a captura mostrar contrário, subir o valor e registrar o motivo.

**Step 5:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_rhythm_front.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_timing_log.gd
```

Expected: `FAILURES: 0`.

**Step 6:** Captura e inspeção de todos os quadros do Step 1; apresentar ao criador (DG-4).

**Step 7:** Commit — pendente de autorização.

---

## T5 — Duat em mímicas (item 4)

**Files:**
- Modificar: `scripts/survival/survival_duat.gd:28-35`
- Modificar: `scripts/survival/survival_battle.gd:344,2059-2088`
- Modificar: `tests/verify_d167_duat.gd:75-77`
- Teste: `tests/verify_duat_mimic.gd` (novo)

**Causa confirmada:** `mut_race_ok()` (linha 30) contém `not foe.has_meta("mimic")`, e a lista de raças aceitas (linha 31) não inclui mímicas. `survival_battle.gd:344` marca a mímica com `set_meta("mimic", true)`. O teste atual `verify_d167_duat.gd:75-76` **afirma explicitamente** que a mímica não pode ser levada — essa expectativa precisa ser invertida.

**Step 1:** Escrever o teste falhante (e atualizar a expectativa antiga):

```gdscript
# tests/verify_d167_duat.gd — substituir linhas 75-77
foe.set_meta("mimic", true)
check(SurvivalDuat.mut_eligible(foe), "The mimic can be taken when below 1/4 HP")
foe.remove_meta("mimic")
```

E em `verify_duat_mimic.gd`, com `foe.current_hp = 5`, `sprite_path = MIMIC_PICTURE`, `meta("mimic")`, verificar: `mut_eligible == true`, `soul_of(foe)` válido, `pick_mut_target()` aceita, e `b.duat.mut()` guarda a alma sem dropar o tesouro da mímica.

**Step 2:** Rodar ambos; expected falha em "The mimic can be taken…".

**Step 3:** Implementar:
- Remover `not foe.has_meta("mimic")` de `mut_race_ok`.
- Se a raça da mímica não estiver na lista (conferir `SurvivalData.demon_by_id` da espécie sorteada), acrescentar o tratamento **somente** para `has_meta("mimic")`: `return ... or foe.has_meta("mimic")`, preservando a proibição de Guardiões, tesouro e anjos.
- Revisar `_mut_refusal` (`survival_battle.gd:2063-2067`) para não dizer "MUT cannot take" a uma mímica elegível.
- **Não alterar** `SurvivalFortune.MIMIC_TAG`, a chance de 25%/35% nem o loot da mímica.

**Step 4:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d167_duat.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_duat_mimic.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_survival_fortune.gd
```

Expected: `FAILURES: 0` nos três.

**Step 5:** Captura da mímica com a alma tomada (figura e cartões do Anpu), inspeção e apresentação ao criador (D-137/D-140: Duat tem obrigação visual dual).

**Step 6:** Commit — pendente de autorização.

---

## T6 — Dano imenso mesmo bloqueando (item 5)

**Files:**
- Investigar/Modificar: `scripts/core/battle_math.gd:93-117,224-256` (`has_contact`, `strike_multiplier`, `physical_damage`, `sp_bonus_roll`)
- Investigar: `scripts/survival/survival_data.gd:847-904` (`follow_hero`, `match_sp`, `empower`)
- Teste: `tests/verify_block_damage.gd` (novo)

**Step 1 — reproduzir com número, não com palpite:** montar teste com elite e mímica (`is_elite` forçado, `match_sp` aplicado) atacando um herói em `DEFEND` com `defense_timing = BEAM`. Imprimir: `base`, `power`, `attacker_atk`, `defender_defense`, `difference = attacker_sp - defender_sp`, `sp_roll`, `variation`, `crit`, `amount` final de `physical_damage()` e o `scaled_damage()` resultante.

```gdscript
var r := BattleMath.physical_damage(power, foe.stats.atk, foe.stats.agi, hero.stats.defense,
        foe.current_sp, hero.current_sp, rng)
var dealt := BattleMath.scaled_damage(int(r.amount), BattleMath.RhythmResult.POINT,
        BattleMath.RhythmResult.BEAM)
print("BASE=%d ATK=%d DIFF=%d ROLL=%d FINAL=%d" % [int(r.base), foe.stats.atk,
        foe.current_sp - hero.current_sp, int(r.sp_roll), dealt])
```

**Step 2:** Rodar e registrar os números reais. **Decidir a causa com base na saída**, não antes:
- Hipótese A: `sp_bonus_roll(difference)` com `difference` enorme (D-208 dá ao elite o SP do principal, e o ATK também escala via `match_sp`).
- Hipótese B: `base = power * atk / defense` com `defense` baixo no herói e `atk` inflado.
- Hipótese C: o bloqueio não está sendo aplicado (`strike_multiplier` retorna 0.5 só quando `defense_timing == BEAM`); conferir se o `DEFEND` do herói realmente gera `BEAM` em `playable_controller.gd:1910`.

**Step 3:** Levar a causa ao criador se for D-208 (DG-3). **Não alterar `match_sp`/`empower` sem resposta.** Se a causa for A ou B dentro da fórmula, escrever o teste falhante com o teto/decisão aprovada:

```gdscript
check(dealt <= cap, "Blocked elite hit respects the approved cap (%d > %d)" % [dealt, cap])
```

**Step 4:** Implementar o mínimo no ponto confirmado (ex.: limitar `sp_bonus_roll` para o lado que bloqueia, ou aplicar `DEFENSE_BLOCK` ao `sp_roll` antes do arredondamento). Manter D-109/D-131 intactos.

**Step 5:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_block_damage.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_playable_skills.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d171_foes.gd
```

Expected: `FAILURES: 0`.

**Step 6:** Commit — pendente de autorização.

---

## T7 — Ataque depois do efeito, não junto (item 6)

**Files:**
- Modificar: `scripts/battle/playable_controller.gd:2829-2930` (`_skill_hit_fx`) e `scripts/battle/battle_controller.gd` (equivalente, se aplicável)
- Teste: `tests/verify_effect_then_attack.gd` (novo)

**Causa observada:** em `_skill_hit_fx`, `_skill_hit()` (linha 2853 — dano, log de resultado e `fx.play` em `_present_strike`) roda **antes** de `steal_sp`, `drain`, `weaken`, `mark_of_sun`, `bleed` etc. (linhas 2857+). O efeito e o impacto chegam juntos e a leitura fica ambígua.

**Step 1:** Escrever teste de ordem. Usar um skill com efeito + dano (ex.: `mark_of_sun` ou `drain_claw`) e registrar a ordem em `hud.events`/`log_history`. Esqueleto:

```gdscript
var effect_at := -1
var attack_at := -1
for i in log_history.size():
    var l := String(log_history[i])
    if effect_at < 0 and l.contains("marked by the sun"): effect_at = i
    if attack_at < 0 and l.contains(" -> "): attack_at = i
check(effect_at >= 0 and attack_at >= 0 and effect_at < attack_at,
      "The effect line is written before the attack result")
```

**Step 2:** Rodar; expected `FAIL`.

**Step 3:** Implementar: separar `_skill_hit_fx` em duas fases — (A) aplicar efeitos/status e emitir seus eventos/VFX, (B) chamar `_skill_hit` e `_present_strike` com o dano. Se for preciso folga temporal entre A e B, usar o helper de espera do módulo de FX correspondente (por exemplo `DuatFX.wait_age` em `scripts/battle/duat_fx.gd`), **sem** introduzir nova pausa de input. Preservar multiplicadores (`vs_passive`, `combo`, `execute`) calculados antes das duas fases.

**Step 4:** Rodar a regressão ampla:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_effect_then_attack.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d131_rules.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d139_rules.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_playable_skills.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_timing_log.gd
```

Expected: `FAILURES: 0`.

**Step 5:** Captura com dois quadros (efeito, depois impacto) sobre figuras e sobre os 3 cartões de aliados (D-137/D-140). Inspeção e apresentação ao criador.

**Step 6:** Commit — pendente de autorização.

---

## T8 — Battle log mais informativo (item 7, D-219)

**Files:**
- Modificar: `scripts/battle/playable_controller.gd:223-225` (`_event`) e `_present_strike:1492-1538`
- Modificar: `scripts/battle/playable_hud.gd:621-627` (`push_event`) e `_log_line:1630+`
- Teste: `tests/verify_battle_log_detail.gd` (novo)

**Step 1:** Aplicar D-219: linha de intenção antes da ação e resultado detalhado com nome da magia/efeito e bloqueio, preservando a linha telegráfica. **Não** acrescentar outros tipos de linha sem decisão.

**Step 2:** Escrever teste falhante com o formato decidido. Exemplo de invariante mínima (se aprovado): cada ação registra intenção + resolução:

```gdscript
var lines := hud.visible_log_lines()
check(lines.any(func(l: String) -> bool: return l.contains("announces")),
      "The log tells what is about to happen")
check(lines.any(func(l: String) -> bool: return l.contains("BLOCK")),
      "The log tells what happened")
```

**Step 3:** Rodar; expected `FAIL`.

**Step 4:** Implementar no ponto único `_event` (e `_append_log` para o histórico de diagnóstico), preservando: cores por papel (`_role_name_inks`, D-060), limite `EVENT_CAP`, e o fato de que menus não poluem o log (D-057).

**Step 5:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_battle_log_detail.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_timing_log.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_used_marks.gd
```

Expected: `FAILURES: 0`.

**Step 6:** Captura do log em 816×624 e 544×416, inspeção de wrap/corte, apresentação ao criador.

**Step 7:** Commit — pendente de autorização.

---

## T9 — Feedback visual das interações do overworld (item 8)

**Files:**
- Modificar: `scripts/survival/survival_world.gd` (`show_notice:4799`, `_interact_prop:5178`, `_spring_trap`, `_touch`, `_open_chest`, `_finish_event:2497`, `loot_toast`, `growth_lines`, `_draw_growth:4810`)
- Teste: `tests/verify_overworld_feedback.gd` (novo)
- Captura: `tools/capture_overworld_feedback.gd` (novo)

**Diagnóstico:** já existem canais, mas cada interação usa um deles de forma inconsistente: `show_notice` (faixa no alto, 4,5 s) é chamado apenas na abertura de baú normal (`survival_world.gd:5231`) e no mímico (`:5207`); eventos escrevem `event_feedback`/`loot_toast` (`:2497`); armadilhas, waystones, escadas, NPCs, postos, sino, caderno e sarcófagos não emitem um aviso visual na vista 3D. É isso que o criador descreve como "raramente tem feedback visual".

**Step 1:** Inventariar, com grep, todos os pontos que mudam estado do mundo sem chamar `show_notice`:

```powershell
Select-String -Path scripts/survival/survival_world.gd,scripts/survival/survival_posts.gd,scripts/survival/survival_bell.gd,scripts/survival/survival_notebook.gd,scripts/survival/survival_sarcophagi.gd -Pattern "_spring_trap|_touch\(|_set_chest_open|loot_toast|show_notice|event_feedback ="
```

Expected: lista de lacunas; anexar ao plano como apêndice antes de editar.

**Step 2:** Escrever teste falhante: para cada interação do inventário, disparar a ação e verificar que um canal visível foi alimentado. Exemplo:

```gdscript
check(not String(world.notice_text).is_empty() or not String(world.loot_toast).is_empty(),
      "%s produced visible feedback" % interaction)
```

**Step 3:** Implementar um único helper `feedback(text: String, queue := [])` em `survival_world.gd` que centraliza `show_notice` + `loot_toast` + `_redraw()`, e chamá-lo nos pontos do inventário. **Não alterar regras de jogo** (chance, loot, dano); apenas comunicação visual.

**Step 4:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_overworld_feedback.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_used_marks.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_survival_world.gd
```

Expected: `FAILURES: 0`.

**Step 5:** Capturas de cada interação (baú, armadilha, mímico, waystone, escada, NPC, sino, caderno, sarcófago), **abrir e inspecionar todas**, caçar aviso cortado, sobreposto ao automapa ou invisível sob o HUD. Apresentar ao criador (DG-4).

**Step 6:** Commit — pendente de autorização.

---

## T10 — Faixas de Duat nas bordas do inimigo (item 9)

**Files:**
- Modificar: `scripts/battle/playable_hud.gd:1144-1223` (`_draw_enemy`) — ou novo `scripts/battle/duat_bands.gd` se a regra de obrigação visual dual exigir camada própria
- Teste: `tests/verify_duat_bands.gd` (novo)
- Captura: `tools/capture_duat_bands.gd` (novo)

**Step 1:** Definir a regra de exibição com base em código existente (não inventar valor):
- Só quando houver Anpu no grupo: `battle.hud.players.any(SurvivalDuat.is_anpu)` (helper em `survival_duat.gd:24`).
- Só em inimigo para o qual `SurvivalDuat.mut_eligible(foe)` for `true` (`survival_duat.gd:34-35`), reaproveitando a mesma regra de `mut_can_take` (`survival_battle.gd:2059`).
- Deve aparecer **também** nas mímicas após T5.

**Step 2:** Escrever teste falhante:

```gdscript
check(hud.duat_band_visible(foe), "Bands show on a Duat-eligible foe when Anpu is present")
foe.current_hp = foe.stats.max_hp
check(not hud.duat_band_visible(foe), "Bands hide when the foe is above 1/4 HP")
```

**Step 3:** Rodar; expected `FAIL`.

**Step 4:** Implementar: calcular a lista de alvos elegíveis no `_refresh_all`/`_draw` do HUD e desenhar as faixas nas bordas de `enemy_sprite_rect(index)`, usando `_foe_glow` como referência de transform (linha 1134). As faixas **não** podem cobrir nome/ACT/HP/EN, nem invadir o Battle Log, e devem seguir o bote/tremor da figura (`shake_offset`, `focus_lift`). Forma/cor exatas ficam sujeitas a DG-4.

**Step 5:** Rodar:

```powershell
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_duat_bands.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d167_duat.gd
& $exe --headless --fixed-fps 60 --path . -s res://tests/verify_d173_marks.gd
```

Expected: `FAILURES: 0`.

**Step 6:** Captura com 1/2/3 inimigos, Anpu presente e ausente, mímica elegível e não elegível; inspeção de todas; apresentação ao criador (DG-4).

**Step 7:** Commit — pendente de autorização.

---

## Ordem de execução recomendada

1. T1 (diagnóstico) → DG-1 resolvida (D-218) → T2.
2. T3 e T5 (correções de regra bem localizadas) — podem rodar em paralelo, arquivos distintos exceto `verify_d167_duat.gd`.
3. T6 (medir antes de mexer) → DG-3 se necessário.
4. T4 (captura antes da correção) e T7.
5. DG-2 → T8.
6. T9 e T10 (feedback/indicadores visuais, com captura e aprovação).
7. Auditoria final: `git fetch origin --prune`, `git status`, rodar **todos** os `verify_*.gd` listados, `git diff --stat`, e só então submeter ao criador.

---

## Crítica extrema deste plano (antes de qualquer implementação)

- **Correção:** o plano identifica causas concretas para 2 (`FOCUS_FOE_FADE` em `_draw_enemy`), 4 (`not foe.has_meta("mimic")` em `mut_race_ok`), 5 (`sp_bonus_roll` + escalonamento D-208) e 6 (`_skill_hit` antes dos efeitos em `_skill_hit_fx`); para 3, 8 e 9 exige captura antes da correção, porque a descrição do criador não fixa a causa geométrica/visual.
- **Fidelidade ao design:** T3 preserva o avanço de foco aprovado (D-132) e o fade só nos cartões (D-132); T5 preserva o loot e a chance de mímica; T7 preserva multiplicadores D-124/D-131. T8 é o ponto de maior risco de fidelidade: D-057 e D-110 são decisões explícitas do criador e só mudam com revogação explícita.
- **Bugs conhecidos / não cobertos:** o teste `verify_d167_duat.gd:75-76` contradiz T5 e **deve** ser reescrito; `attack_rail_rect` usa `maxi(0, index)` (linha 759), que esconde um índice `-1` em vez de falhar — isso pode mascarar o bug do item 3 e precisa ser confirmado na captura.
- **Omissões:** T2 tem escopo fechado pela D-218, mas ainda falta definir a implementação do upgrade persistente em `SkillBook`/ficha (o plano fixa a regra, não o campo de dados); T6 não tem teto numérico até a medição; T9 ainda não lista todas as interações até o grep do Step 1.
- **Regressões:** mexer em `_skill_hit_fx` (T7) pode alterar ordem de RNG e, portanto, resultados determinísticos de seeds — a suíte D-131/D-139 e `verify_timing_log.gd` são a rede de segurança; mexer em `mut_race_ok` (T5) pode permitir MUT em tesouro/anjos se a condição for ampliada demais.
- **Risco principal:** a árvore está suja com trabalho do criador; uma edição ampla em `playable_hud.gd` (T3, T4, T10) ou `survival_world.gd` (T9) pode colidir com esse trabalho. Mitigação: `edit` pontual, um item por vez, com `git diff --stat` após cada tarefa.
- **Pendências registradas para o criador:** DG-3, DG-4 e a autorização de commit/push (§0.4). DG-1 e DG-2 foram resolvidas e registradas como D-218 e D-219. Nenhuma pendência se torna regra sem decisão explícita dele.
- **Nota de integração (2026-12-01):** os 43 commits que `origin/main` tinha a mais eram só 9 docs de lore (D-144…D-151). As decisões locais D-144…D-180 foram renumeradas para D-181…D-217 por autorização do criador **antes** de integrar os docs do remoto, evitando colisão de IDs. Nenhuma decisão alheia foi renomeada. `git rev-parse HEAD` permanece `5e8a0ea…`.
