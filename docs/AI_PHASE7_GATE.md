# Enemy Intelligence Overhaul — Fase 7: objetivos multirrodada · gate

**Estado: PROPOSTA.** DESLIGADA por padrão (`EnemyObjectives.enabled = false`). Nada vale sem aprovação do criador. Nada commitado.

## O que faz
`EnemyObjectives` não são comandos: cada objetivo multiplica pesos de considerações que o utility já tem (como as doutrinas). Reavaliar nunca troca uma ação já comprometida: o planejamento roda uma vez por unidade e rodada, ao decidir.
- Catálogo: BREAK_ES, EXECUTE_TARGET, SP_DOMINANCE, PROTECT_CASTER, SURVIVE_DUAT, SURVIVE_ABSORB, RESTORE_ES, STATUS_COMBO.
- Ciclo: ACTIVE → DONE | EXPIRED (horizonte) | ABANDONED (alvo some, sem recurso, incapaz, ameaça acabou, alvo recuperou, estagnação).
- Anti-oscilação: teto de objetivos ativos por classe (comum 1, elite 2, Guardião 0), teto de 6 inícios por unidade, cooldown de 2 rodadas para o mesmo objetivo no mesmo alvo.
- Declarados e NUNCA simulados: RESOURCE_EXHAUSTION, THEFT_OBJECTIVE. Exceções sem objetivo: Floater Eye, Ghoul, tesouro, invocados, mímico, ladrão da Boca Dourada, roteirizados, gêmeos do santuário, Guardiões.
- **Horizontes, limiares e multiplicadores são meus, experimentais, não decisões do criador.**
- Integração: `EnemyUtility.evaluate` (multiplicador), `survival_battle.gd` (marca `elite`), `tools/ai_lab.gd` (modo `objectives`), AITrace (evento `objective`).

## Evidência (saída real)
| Item | Resultado |
|---|---|
| `verify_enemy_objectives` | 34 checks OK |
| Regressões | validador 13, utility 153, awareness 37, blackboard 23, intents 18, doctrine 50, D-224 52, D-225 30: todas OK |
| Lab utility, 1000 lutas (BALANCED/HIGH, semente 7, código atual) | 264 vitórias, 735 mortes, 1 timeout, 0 erros, 0 violações |
| Lab objetivos, mesma bateria | 267 vitórias, 732 mortes, 1 timeout, 0 erros, 0 violações |
| Eventos de objetivo (1000 lutas) | 1976 iniciados, 323 concluídos, 715 expirados, 58 abandonados; 567 lutas com objetivo |
| Diferença vs utility | 64 de 1000 lutas diferem (resultado ou nº de rodadas), 11 mudam o desfecho; rodadas médias 3,392 → 3,395 |

Objetivos mudam decisões reais (64 lutas), mas o efeito agregado em vitórias (+3 em 1000) está no ruído. Não prova ganho de inteligência.

## Auditoria feita (todas as fases): defeitos achados
1. `EnemyUtility.pick` devolvia ATTACK mesmo ilegal (Shesasa) quando nenhum candidato era aplicável. Corrigido; coberto por teste.
2. Gate da Fase 6 dizia 52 checks do `verify_enemy_doctrine`; o real é 50 (a contagem varia com a lista de animais). Corrigido nos docs.
3. Gate da Fase 5 citava o timeout da semente 700958 (índice 937). Com o código atual esse caso termina em morte (7 rodadas). O timeout atual é outro: semente 700300 (índice 279, `anpu/s5/humans_s5`): 39 rodadas no limite de 12 000 quadros; com limite de 60 000 (`AI_LAB_FRAMES`) termina em vitória, 56 rodadas. Não é laço travado.
4. **Erro meu de atribuição:** eu havia dito que o utility alongava as lutas de humanos, comparando com um controle rodado ANTES da regra do criador de 2026-12-03 (humanos e anjos não atacam normalmente, PRAY ≥ 50%). Refeito com o controle no código atual (300 lutas, mesma semente): lutas de humanos duram em média 9,98 rodadas sem utility (3 timeouts) e 9,00 com utility (2 timeouts); as demais, 2,62 e 2,48. A causa das lutas longas de humanos é essa regra de comportamento mais o bot, não o utility.
5. Por decisão do criador ("Sim, respeitar"), o utility agora respeita os pisos do sorteio antigo (PRAY dos humanos ≥ 50%, ofensiva de demônios/animais ≥ 60%) via `apply_pick_floors` em `survival_battle.gd`, compartilhado com o sorteio antigo. Testado (35 checks). Não encurtou as lutas: o gargalo não era a ausência dos pisos.
6. Alerta de 48 erros num lab foi artefato de edição concorrente de `survival_battle.gd` por outra sessão; repetido limpo, 0 erros.

## Crítica extrema
- Nenhuma fase de IA (5, 6, 7) demonstra ganho de inteligência mensurável: as diferenças de vitória estão no ruído de 1000 lutas.
- Lutas de grupos humanos são longas (média ~10 rodadas, até o limite de 12 000 quadros em ~1%) COM e SEM utility, desde a regra de 2026-12-03 (humanos só rezam/magia, PRAY ≥ 50%). Isso é efeito de balanceamento dessa regra, decisão do criador; os pisos agora valem também no utility.
- O objetivo mais usado, BREAK_ES, expira por horizonte na maioria das vezes (643 de ~960 fechamentos): limiar e horizonte sem calibração.
- Só BALANCED/HIGH; sem 10 000 lutas; sem validação visual (nenhum visual envolvido).

## Recomendação ao criador
1. Decidir se as lutas longas de grupos humanos (efeito da regra de 2026-12-03) são aceitáveis ou pedem ajuste de balanceamento.
2. Aprovar ou recusar cada objetivo do catálogo, com horizontes e multiplicadores seus.
3. Só então ligar qualquer flag. Fase 8 (calibração por ablação) só depois.
