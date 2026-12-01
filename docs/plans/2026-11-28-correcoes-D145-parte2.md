# D-182 — Parte 2: correções mecânicas (2026-11-28)

**Decisão do criador (2026-11-28):** as 11 correções enviadas foram separadas em duas partes. A
Parte 1 (itens 5, 6, 7, 8 e 11) virou o prompt em `docs/CLAUDE_PROMPTS_PARTE1_DESIGN.md`. Esta Parte 2
contém os itens **1, 2, 3, 4, 9 e 10**, executados nesta entrega.

| Item | Regra | Código |
|---|---|---|
| 1 | FLEE e PARTY só no **primeiro comando** do turno do Fallen | `BattleUnit.turn_open_acts` + `BattleUnit.turn_acted` (`battle_unit.gd`), `BattleState.start_round()` (`battle_state.gd`), `SurvivalBattle._commands()`; ABSORB marca `turn_acted` em `playable_controller.gd` |
| 2 | Alvo único não pede confirmação: o Z do comando já seleciona | `PlayableController._wait_target()` |
| 3 | Durante o mash, a barra de SP mostra o ganho projetado (2 SP por aperto, até 20); na falha, letras vermelhas e `RESIST` | `absorb_vfx.gd` (`reset_mash`, `mash_presses`, `_draw_projected`, `play_fail`, `_draw_fail`), `playable_controller.gd` (`_perform_absorption`, `_on_absorb_result`) |
| 4 | Quem tentou absorver — com ou sem sucesso — **nunca** entra na oferta de recrutamento | `BattleUnit.absorb_attempted`, `SurvivalBattle._perform_absorption()` e `offer_pool()` |
| 9 | Seta `▸` antes do nome do herói removida (ela descontava largura e colava `CerberusSP`) | `playable_hud.gd` (`_character`, `_narrow_name_px`); o ativo continua marcado pela borda pulsante e os outros cards escurecidos |
| 10 | Só Fallen + grupo principal aparecem no painel de relíquias; reserva fora | `survival_world.gd` `relic_wearers()`, `survival_state.gd` (`toggle_relic`, `move_member`, `add_member`, `_unequip_reserve_relics`), `survival_relics.gd` `toggle()` |

## Auditoria (2026-11-28) — defeitos encontrados e corrigidos

1. **Item 1: atos devolvidos reabriam FLEE/PARTY.** A porta usava só
   `acts_available == turn_open_acts`; se um comando gastava um ato e outro efecto o devolvia
   (`grant_acts`, interrupção), a igualdade voltava a valer no ato 3 e os comandos reapareciam.
   Agora `BattleUnit.turn_acted` é posto em `spend_act()` e no ramo ABSORB (que gasta atos sem
   `spend_act()`), e zerado em `start_round()`; a porta também exige `not turn_acted`.
2. **Item 4: o override do Survival não marcava a tentativa.** `SurvivalBattle._perform_absorption()`
   não chama `super`, então `absorb_attempted` nunca era escrito no modo Survival e a exclusão em
   `offer_pool()` nunca disparava na prática. O override agora marca o alvo **antes** do mash e
   chama `absorb_fx.reset_mash()`. `SurvivalBattle._on_absorb_result` já chega por polymorfismo
   (`_resolve_absorb_mash` chama o hook), então a projeção e o `RESIST` também valem no Survival.
3. **Item 3: o `RESIST` aparecia no fim do Battle Log.** `_draw_fail()` desenhava o texto com o
   transform do último glifo ainda ativo (`_glyph` chama `draw_set_transform`), deslocando-o
   centenas de pixels para longe do alvo. Adicionado `draw_set_transform(Vector2.ZERO)` antes do
   `draw_string`. A captura `03_fail_resist.png` foi refeita e o texto está sobre o alvo.
4. **Capturas de relíquias:** trocar `relic_wearer` não pedia redraw, e as três páginas mostravam
   `FALLEN`. O tool `capture_d145_ui.gd` agora chama `w._redraw()` após cada troca.
5. **RESIST persistente entre absorções.** `reset_mash()` não limpava `fail_at`; um `RESIST`
   da tentativa anterior podia piscar sobre o novo alvo se a segunda absorição começasse em menos
   de 0,7 s. Agora `reset_mash()` também zera `fail_at`.
6. **Comentários defasados:** `SurvivalRelics.toggle()` e `SurvivalWorld.relic_wearers()` ainda
   diziam que a reserva podia equipar; corrigidos para refletir D-182.
7. **Conflito de especificação:** `docs/COMBAT_SPEC.md` (D-103) dizia que "a barra de SP só muda
   no resultado". Foi acrescentada a nota de que D-182 sobrepõe **apenas a exibição** (projeção
   verde durante o mash); o SP real continua mudando só no resultado.
8. **Prova com check silencioso:** a verificação do override do Survival dependia de existir um
   segundo inimigo no encontro; quando o encontro passou a ter um só, ela era pulada sem falhar.
   Reescrita para usar o próprio alvo, com falha explícita se o cenário mudar.
9. **Manutenção de testes:** `verify_survival_strata.gd` (save inválido com reserva sanizada),
   `verify_survival_dungeon_essentials.gd` (novo parâmetro `authored_second`) e
   `verify_necropole.gd` (malhas escopadas ao nó `Geometry`, para props não gerarem falsas colisões).

## Evidência (comandos executados)

- `tests/verify_d145_fixes.gd`: **32 PASS / 0 FAIL**, incluindo atos devolvidos, a fila do plano,
  reset no novo round, o caminho real do `_perform_absorption()` do Survival, limpeza do RESIST
  anterior e o save com relíquia na reserva. A checagem do override do Survival antes estava
  **silenciosamente pulada** (o encontro passou a ter um só inimigo); agora usa o próprio alvo.
  Varredura em `captures/d145_audit/suite_results.txt`: 51 `verify_*` PASS com EXIT 0;
  os 8 `test_*.gd` são GUT e passaram com o runner correto (`gut_cmdln -gdir=res://tests -gexit`):
  **82/82 testes, 9314 asserts**. Única exceção: `verify_d149_rooms.gd` falha por `MAZE_ROOMS`
  ausente em `SurvivalStrata` — trabalho em andamento da sessão concorrente D-186, fora desta entrega.
- `verify_survival_absorb.gd` 12634, `verify_survival_battle.gd` 36, `verify_playable_absorb.gd` 49,
  `verify_absorb_result.gd` 65, `verify_playable_feedback.gd` 129, `verify_playable_skills.gd` 124,
  `verify_timing_log.gd` 11, `verify_d139_rules.gd` 48, `verify_survival_run.gd` 116,
  `verify_survival_world.gd` 52 — todos EXIT 0 / 0 falhas.
- `verify_absorb_result.gd` roda sem `--fixed-fps` por causa de uma janela de relógio de parede
  pré-existente; sob `--fixed-fps 60` essa janela falha (fora do escopo desta entrega).
- Prova objetiva da barra projetada: a fronteira verde em `captures/d145_absorb/` vai de
  **x=389** (0 apertos, `01_mash_open.png`) para **x=424** (6 apertos, `02_mash_projected_sp.png`)
  — 35 px de 360 px do trilho, exatamente 12 SP de ganho sobre 46+60 SP.
- `captures/d145_ui/02_relics_wearer_{1,2,3}.png`: páginas `FALLEN`, `PIXIE`, `YOCH`; nenhuma
  reserva no seletor. `01_battle_three_heroes_cerberus.png`: `Cerberus SP 169` sem colagem e sem
  seta `▸`.

**Capturas para julgamento visual do criador:** `captures/d145_absorb/01_mash_open.png`,
`02_mash_projected_sp.png`, `03_fail_resist.png` e `captures/d145_ui/*.png`. A aprovação visual
pertence exclusivamente ao criador.

**Conflito de sessão:** a sessão concorrente (D-183/D-184/D-185) edita a mesma árvore de trabalho
(`survival_world.gd`, `survival_props.gd`, `survival_strata.gd`, `survival_allies.gd`,
`playable_controller.gd`, `title_screen.gd`, arquivos de decisão). Nenhum commit/push foi feito;
será preciso separar em worktrees e autorização explícita antes de publicar.

**Não implementado nesta parte:** itens 5, 6, 7, 8 e 11 (prompt entregue ao criador).
