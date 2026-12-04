# Enemy Intelligence Overhaul — Fase 6: doutrinas por raça · gate

**Estado: PROPOSTA.** Doutrinas DESLIGADAS por padrão; nada vale sem aprovação do criador da distribuição por espécie (`docs/AI_PHASE6_CATALOGO.md`). Nada commitado.

## O que a Fase 6 faz
`EnemyDoctrine` é uma camada que só **multiplica pesos de considerações já existentes**. Nunca troca o temperamento, nunca cria candidato, nunca torna aplicável o que não era.
- Liturgical (anjos): es_preservation 1,6 · sp_control 1,4 · heal_overlap 1,4 · buff_overlap 1,4
- Mortal (humanos): triage 1,5 · resource 1,4 · heal_overlap 1,3
- Predatory (animais): execution 1,5 · es_breaker 1,3 · status_synergy 1,4 · act_economy 1,2
- Profane (Maziks): sp_control 1,5 · absorb 1,4 · duat 1,4 · status_synergy 1,2
- **Todos esses números são meus, experimentais, não decisões do criador.**
- Exceções sem doutrina: Floater Eye, Ghoul, tesouro, invocados, mímico, ladrão da Boca Dourada, Guardiões, gêmeos do santuário, roteirizados.
- Flags sem mecânica real hoje ficam declaradas como não implementadas, nunca simuladas: COMBO_SETUP, PROTECTION, OBJECTIVE_PURSUIT, REACTION_ECONOMY, RESOURCE_DRAIN, ADAPTATION, THREAT_ASSESSMENT, SELF_PRESERVATION, FOCUS_FIRE por doutrina.
- Também nesta fase: o prêmio do Duat não oferece mais UPGRADE repetido cujo ganho medido é zero.

## Evidência (saída real)
| Item | Resultado |
|---|---|
| `verify_enemy_doctrine` | 50 checks OK (a contagem varia com a lista de animais; o gate dizia 52 por engano) |
| Lab doutrinas ON, 1000 lutas (BALANCED/HIGH, semente 7) | 224 vitórias, 775 mortes, **1 timeout**, 0 erros, 0 violações |
| Mesma bateria, utility sem doutrina | 222 vitórias, 777 mortes, 1 timeout |

A diferença de 2 vitórias em 1000 está dentro do ruído: **a doutrina, com esses multiplicadores, não muda o resultado de forma mensurável.** O timeout é o mesmo caso descrito na Fase 5 (semente 700958).

## Crítica extrema
- Liturgical praticamente não alcança ninguém: anjos comuns quase não aparecem fora de entidades roteirizadas (exceções).
- A classificação Mazik é inferência minha ("demônio comum = Mazik"), não regra do criador.
- Nos animais o temperamento padrão é TRICKSTER; a doutrina predatória multiplica sobre um temperamento que não é de caça.
- Multiplicadores sem calibração: 1000 lutas não distinguem ±2 vitórias; seriam necessárias ≥10 000 e métricas além de vitória (duração, uso de habilidade, mortes avisadas).
- Faltam demonstrações visuais ou de log de uma doutrina mudando uma decisão concreta em combate real; só há prova por teste de peso (`any_diff` para humano ferido).
- Nada aqui testa que o jogador percebe a diferença entre raças.

## Recomendação ao criador
1. Aprovar ou recusar o catálogo por espécie (`docs/AI_PHASE6_CATALOGO.md`), linha a linha.
2. Dizer quais doutrinas devem existir de fato e quais multiplicadores valem; hoje são placeholders meus.
3. Só então ligar `EnemyDoctrine.enabled`.
