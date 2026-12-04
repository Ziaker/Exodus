# Enemy Intelligence Overhaul — Fase 5: intenções honestas · gate

**Estado:** implementada e auditada; aguardando aprovação do criador. Nada commitado.

## O que a Fase 5 faz
Cada inimigo passa a ter um registro de intenção com ciclo de vida honesto: `ACTIVE → DONE | CANCELLED | INTERRUPTED | INVALIDATED`, mais intenções **condicionais** (`CONDITIONAL → TRIGGERED | EXPIRED`).
- `CANCELLED` com motivo (`not_executable`, `ineligible`); `retarget` quando o alvo morre/some (`target_invalid`) ou provoca (`taunt`).
- `INTERRUPTED` quando um ataque do jogador interrompe a reza/ato anunciado.
- Condicional (hoje só `es_broken`): nunca substitui uma ação já comprometida; só orienta a PRÓXIMA decisão que o motor já permite.
- Facções `mazik` e `ghoul` não leem o quadro uma da outra.
- Preservados: D-069, D-133, D-189, D-193, D-219, D-225. Utility continua DESLIGADA por padrão.

## Auditoria feita (defeitos achados e corrigidos)
1. Alvo morto era registrado como `CANCELLED`; agora é `retarget`.
2. Ações sem alvo nunca fechavam o registro; `result` agora aceita alvo nulo e é sempre chamado.

## Evidência (saída real)
| Item | Resultado |
|---|---|
| `verify_enemy_blackboard` | 23 checks OK |
| `verify_enemy_intents` | 18 checks OK |
| validador de IA | 13 OK · utility 153 · awareness 37 · D-224 51 · D-225 30 |
| Lab controle, utility OFF, 300 lutas | 66 vitórias, 234 mortes, 0 timeouts, **0 erros**, 0 violações |
| Lab utility ON, 1000 lutas (BALANCED/HIGH, semente 7) | 222 vitórias, 777 mortes, **1 timeout**, 0 erros, 0 violações |

O controle anterior que acusou 2.717 erros e 2 timeouts era artefato: rodou enquanto eu editava e reimportava scripts. Repetido limpo: 0 erros.

## O timeout (achado real, determinístico)
Luta `anpu/s3/humans_s3`, semente 700958 (índice 937): reproduzida isoladamente com utility ON (40 rodadas, estourou os 12 000 quadros) e com utility OFF o herói morre em 6 rodadas. Grupo de humanos de reza (Zealot + Templar, ambos com 0 PP no início) passa a rezar (`pray`, +1 PP), blindar e curar em vez de atacar; o jogador fica a 100% de HP e a luta não acaba no limite do laboratório. Não é laço travado: as rodadas avançam. É comportamento de utility defensiva demais em grupo de suporte. Antes da correção de auditoria a mesma bateria tinha 0 timeouts e 229 vitórias; a diferença cai no ruído estatístico, mas o caso é real.

**Atualização da auditoria (2026-12-03):** com o código atual o índice 937 termina em morte (7 rodadas). O timeout reproduzível agora é a semente 700300 (índice 279, `anpu/s5/humans_s5`): 39 rodadas no limite, mas vitória em 56 rodadas com limite de 60 000 quadros; utility desligado vence em 22. Correção: a comparação "utility desligado vence em 22" era de antes da regra de 2026-12-03 (humanos não atacam; PRAY ≥ 50%); refeito no código atual, as lutas de humanos duram ~10 rodadas com e sem utility. Ver `docs/AI_PHASE7_GATE.md`.

## Crítica extrema
- A bandeira `INTERRUPTED` só reflete o **último** ataque do turno.
- O único condicional implementado é `es_broken`; "plano falha e recupera" só está provado em cenários montados, não demonstrado em combate real.
- 10 000 lutas não foram rodadas (1 000 + 300).
- O timeout acima mostra que utility sem regra anti-estagnação pode alongar lutas de suporte; não corrigi porque é decisão de comportamento, não defeito de código.
- Cobertura de bot: só BALANCED/HIGH.

## Recomendação ao criador
Aprovar a Fase 5 como está e decidir, separadamente, se grupos de suporte humano devem ter limite de rezas seguidas (P10, anti-degeneração) antes de ligar utility por padrão.
