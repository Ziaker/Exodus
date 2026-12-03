# Enemy Intelligence Overhaul — Fase 4 (quadro e coordenação): relatório do gate

Estado: implementada, **desligada por padrão** (só atua com `EnemyUtility.enabled`), aguardando a aprovação do criador. Pesos e regras abaixo são **experimentais, propostos pelo agente, não decisões do criador**.

## O que foi feito
- `scripts/core/enemy_blackboard.gd`: quadro por luta, IDs estáveis (`BattleUnit.id`). Separa **compromisso** (intenção já anunciada; fato do jogo), **previsão** (estimativa interna; poder nominal; nunca lida como fato) e **resultado** (HP antes/depois de uma ação resolvida). Facções "mazik" e "ghoul" (D-189), sem leitura cruzada. `refresh` invalida entradas de quem morreu/fugiu/foi absorvido sem quebrar a intenção que o motor anunciou.
- `scripts/core/enemy_coordination.gd`: `buff_overlap` (mesmo buff, mesmo hospedeiro, já anunciado por aliado = 0) e `heal_overlap` (cura quando aliados já anunciaram curas para todos os feridos = 0,2). Ausente (= não aplicável) fora desses casos.
- Ganchos em `survival_battle.gd` (só com utilidade ligada): rodada nova limpa o quadro, cada intenção vira compromisso, cada ação resolvida grava resultado, e quem não é HUNTER (e não é ghoul) segue o alvo anunciado por aliados da mesma facção quando não há TAUNT.
- A coordenação não concede ato, prioridade, conhecimento futuro nem habilidade nova.

## Testes
- `tests/verify_enemy_blackboard.gd`: 23 checks (utilidade desligada não cria quadro; compromisso/previsão/resultado separados; foco combinado; ghoul não lê mazik e vice-versa; alvo morto e autor que fugiu invalidam; buff/cura redundantes; nada de conhecimento grátis).
- Regressão: validador 13, utilidade 121, awareness 37, D-224 53, D-225 30.

## Laboratório (BALANCED/HIGH, semente 7, 1.000 lutas)
| | Vitórias do jogador | Timeouts | Violações |
|---|---|---|---|
| Fase 3 tudo ligado | 230 (23,0%) | 0 | 0 |
| **Fase 4** | **229 (22,9%)** | 0 | 0 |

Sem mudança de dificuldade medível (ruído ~1,3 ponto).

## Crítica extrema
- **Efeito não demonstrado em jogo:** buff_overlap e heal_overlap quase não disparam (poucos inimigos buffam/curam na mesma rodada); a taxa não moveu. Só há prova em cenário controlado; não medi quantas vezes cada uma disparou nas 1.000 lutas.
- **Sem estimador de dano real:** a previsão é só poder nominal; evitar overkill não foi feito.
- **Foco combinado** só copia o alvo já anunciado; não há papéis (Atacante/Curandeiro/Isca) nem plano de rodada.
- Sem demonstração com plano falhando e recuperação no combate real: só testada por invalidação em cenário.
- Pesos (1,0 para ambas) e o 0,2 da cura são meus. 10.000 lutas não rodadas. Visual não tocado.

## Decisões que dependem do criador
Se a coordenação deve ter papéis, se a utilidade vira padrão, e se a Fase 5 começa.
