# Enemy Intelligence Overhaul — Fase 3 (inteligência nativa): relatório do gate

Estado: implementada parcialmente, **desligada por padrão** (vive dentro de `EnemyUtility`, `enabled = false`), aguardando a aprovação do criador. Pesos, limiares e janelas abaixo são **experimentais, propostos pelo agente, não decisões do criador**.

## O que foi feito (`scripts/core/enemy_awareness.gd`)
Cada função devolve um valor em [0,1] **só quando a mecânica se aplica** (ausente = não aplicável, nunca 0), lê só estado visível ao jogador e usa as funções autoritativas do motor (não copia fórmula).

| Módulo | Fonte autoritativa | Regra |
|---|---|---|
| SP_CONTROL (13.1) | `BattleMath.dominance_ratio`, `THRESHOLD_RATIO`, `BattleState.strongest_opposite` | D > 0,7 estrito (70% exatos não contam). Habilidade que gasta SP e derruba a dominância vale 0. Golpe que cruza o limiar em ≤ 2 eventos de SP (+1 cada) vale mais. |
| ABSORB_AWARENESS (13.2) | `BattleMath.absorb_result` (D-051/D-103) | Só o Fallen absorve. Cenário de 10 apertos, rolagem central. Gastar SP aumenta o risco; SP ≤ 20 já é absorção garantida (não aplicável). Sem imunidade, sem proteção artificial. |
| DUAT_AWARENESS (13.3) | `SurvivalDuat.is_anpu`, `mut_eligible` | HP×4 < HP máx (25% exatos não contam). Só existe com um Anpu entre os heróis; recompensa recuperar HP de quem está elegível (própria unidade ou aliado). Separado de ABSORB. |
| ES_BREAKER (13.5) | `BattleUnit.es_vulnerable`, `current_es`, `es_broken` | Herói vulnerável agora = golpear vale 1. ES íntegro: valor parcial (≤ 0,8), crescendo com o poder; a ruptura nunca é tratada como garantida. |
| ES_PRESERVATION (13.5) | `max_es`, `es_broken`, `effective_max_en` | Inimigo com ES quebrado não gasta EN abaixo de 70% à toa (o ES só volta com EN > 70%). |
| ACT_ECONOMY (13.4) | `SkillBook.def.acts/power` | Poder por ato relativo ao melhor candidato de dano; só candidatos que causam dano de verdade (poder 0, como SESHEN, fica de fora). |
| STATUS_SYNERGY (13.7, mínimo) | `SkillBook.fx`, `bleeds`, `venom_stacks`, `SkillFx.BLEED_MAX_STACKS` | BLEED acumula até 4 pilhas (a 4ª só renova); habilidades que exigem/devoram VENENO só valem com pilhas. Sem sinergia por nome. |

Pesos por temperamento em `EnemyUtility.AWARE_WEIGHTS`. Nada de novo desbloqueia comando ou ação para os inimigos; os blocos de 2 ACT continuam; REST não é tratado como reserva de reação.

## Testes
- `tests/verify_enemy_awareness.gd` (37 checks, cenários controlados): 70% exatos ≠ dominância e 71% sim; gastar SP que quebra dominância = 0; SP baixo = absorção garantida (não aplicável); sem Fallen não há ameaça de ABSORB; 25% exatos ≠ MUT e 24% sim; sem Anpu não há ameaça; ES vulnerável = 1, ES íntegro < 1 e mais forte quebra melhor; ES quebrado e EN ≤ 70% = 0; ACT por ato; matriz de status; integração (inimigo ferido pesa MUT só com Anpu: U da cura 0,937 vs 0,910 com Fallen).
- `tests/verify_enemy_utility.gd` 121 checks. Regressão: validador 13, D-224 51, D-225 30.

## Combates demonstrativos (rodada de 300 lutas BALANCED/HIGH, decomposição real)
- **ES vulnerável** (ONI, Anpu, rodada 2): VULN PIERCE U=1,00 (act_economy 1,0; es_breaker 1,0) escolhido entre ATTACK 0,73 / MAZZ BITE 0,91 / TWIN FANG 0,80; HOWL descartado (não aplicável).
- **ABSORB** (PIXIE, Fallen com SP 59, SP próprio 59): SESHEN (gasta SP) recebe absorb 0,8 por aumentar o risco e perde para ATTACK (U 1,00).
- **MUT** (PHOENIX, Anpu, HP 4, rodada 4): MEND U=0,97 (duat 1,0; triage 0,9; resource 1,0) p=0,89 contra ATTACK 0,33.
- **Status** (GANESHA vs Fallen): FANG STING recebe status_synergy 1,0 (sem pilhas de BLEED), U=0,78 vs ATTACK 0,72.

## Comparação com a baseline (BALANCED/HIGH, semente 7, reprodutível)
| | Lutas | Vitórias | Derrotas | Timeouts | Violações | Contra-ataque |
|---|---|---|---|---|---|---|
| Baseline | 3.000 | 746 (24,9%) | 2.254 | 0 | 0 | 37,7% |
| Fase 2 (utilidade) | 3.000 | 758 (25,3%) | 2.242 | 0 | 0 | 33,2% |
| **Fase 3 (utilidade + nativa)** | 3.000 | **665 (22,2%)** | 2.335 | 0 | 0 | 34,2% |
| Fase 3, 300 lutas (2 execuções idênticas) | 300 | 69 | 231 | 0 | 0 | — |

**A taxa de vitória do jogador caiu ~3 pontos (de 25,3% para 22,2%, ~2,8 desvios).** Os inimigos ficaram mais duros contra este bot; não há meta de dificuldade definida pelo criador, então isso é um fato a decidir, não um defeito nem um mérito.

Cobertura real das considerações (75.587 candidatos avaliados): ACT 38.221, ES_BREAKER 35.746, RESOURCE 33.661, EXECUTION 11.752, STATUS 2.918, ABSORB 1.482, TRIAGE 303, DUAT 59, ES_PRESERVATION 2, **SP_CONTROL 0**.

## Crítica extrema
- **SP_CONTROL nunca disparou em 3.000 lutas:** a janela "cruzar o limiar em ≤ 2 eventos" é estreita demais e quase nenhuma habilidade inimiga gasta SP com dominância. Só está provada em cenário controlado; em jogo é inerte. Não está calibrada.
- **ES_PRESERVATION (2) e DUAT (59) são raríssimas:** quase nenhum inimigo tem ES (só Guardiões/anjos) e poucos chegam a HP < 25% com Anpu em campo; o efeito na dificuldade vem de ACT, ES_BREAKER e EXECUTION.
- **ES_BREAKER vale igual para todo golpe** quando há herói vulnerável (não discrimina entre candidatos de dano; só favorece dano sobre buff/cura). A "segunda ação depende do resultado da primeira" não está modelada: cada escolha é independente.
- **ACT_ECONOMY** usa o poder nominal (poder/acts), não o dano real (sem ATK/MAK/DEF); não modela Press Turn, reações nem interrupções.
- **PP e a parte "EN/PP" (13.6) não foram feitas além do RESOURCE da Fase 2;** a matriz de status (13.7) é mínima (BLEED e VENOM); nada de buffs/debuffs/limpeza/imunidades.
- **A queda de 3 pontos** não foi decomposta por módulo (sem ablação por consideração); não sei qual causa a maior parte.
- **Contra-ataque:** 34,2% (projeto 33%), dentro do ruído desta rodada, mas a baseline mostrou 37,7%; causa não investigada.
- Pesos, janelas e limiares são todos meus.
- Visual não tocado.

## Ablação e decisão do criador (2026-12-02)
Ablação com 1.000 lutas por execução (BALANCED/HIGH, semente 7, ruído ~1,3 ponto): Fase 3 inteira desligada 24,7% · sem ACT_ECONOMY 23,9% · sem ES_BREAKER 23,0% · tudo ligado 23,0% (0 timeouts, 0 violações). Nenhum módulo isolado se distingue do ruído; o efeito total da Fase 3 é de ~1,7 ponto aqui e ~3,1 na rodada de 3.000. **Decisão do criador: manter a dificuldade como está (sem recalibrar).** Ferramentas: 10º argumento do `ai_lab` / 8º do `ai_lab_parallel` desliga considerações; o paralelo usa 3 processos de baixa prioridade por padrão.

## Decisões que dependem do criador
Se a dificuldade maior é desejada ou a utilidade deve ser calibrada para a baseline; pesos/limiares; se SP_CONTROL deve ser reformulada (janela maior ou outra regra); se 13.6 (PP) e 13.7 (matriz completa) entram agora; se a utilidade passa a ser o padrão; se a Fase 4 começa.
