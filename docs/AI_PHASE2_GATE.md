# Enemy Intelligence Overhaul — Fase 2 (utilidade modular): relatório do gate

Estado: implementado, **desligado por padrão** (`EnemyUtility.enabled = false`), aguardando a aprovação do criador. Todos os pesos e temperaturas são **experimentais, propostos pelo agente, não decisões do criador**.

## O que é
`scripts/core/enemy_utility.gd`: entre os candidatos que o `EnemyActionValidator` já aceitou, calcula U(a) = Σ wᵢ·Uᵢ(a) / Σ wᵢ **só sobre as considerações aplicáveis** e sorteia por softmax (temperatura por temperamento) num RNG próprio, semeado por (luta, rodada, unidade, contador). Não consome o RNG do combate (provado por teste). Ligado em `survival_battle.gd:_temperament_pick_core` e pelo 9º argumento `utility` do `tools/ai_lab.gd`. O alvo ainda é escolhido pela regra antiga.

| Consideração | Aplica-se a | Valor |
|---|---|---|
| PRIOR | todos | peso do temperamento (tabela atual `choice_weight`) ÷ o maior entre os candidatos; peso 0 vira "não aplicável" (cura com HP alto etc.) |
| EXECUTION | ataque, golpe, magia, só se algum herói está ferido | (1 − menor HP% dos heróis) × (0,4 + 0,6 × poder/30). **Heurística, não estima dano real.** |
| TRIAGE | cura, só se algum aliado está ferido | maior fração de HP perdido entre aliados |
| RESOURCE_MANAGEMENT | habilidade com custo de EN | 1 enquanto sobra ≥ 25% do EN máximo depois de pagar; cai até 0 quando o gasto esvazia o EN |

Pesos por temperamento (prior/execution/triage/resource): brute 1/1,5/0,5/0,4 · caster 1/0,8/0,5/1 · support 1/0,3/1,5/0,6 · hunter 1/1,5/0,3/0,4 · trickster 1/0,4/0,4/0,8. Temperaturas: brute 0,30 · caster 0,25 · support 0,30 · hunter 0,25 · trickster 0,90.

Tratamentos explícitos (testados): sem candidato → −1 (o chamador mantém o recuo antigo); só candidatos não aplicáveis → ATTACK, como o `total <= 0` original; Σ pesos = 0 → U = 0; valores fora da faixa/NaN/INF → limitados a [0,1]/0; empate → probabilidades iguais; duplicado → avaliado uma vez; candidato ilegal nunca entra (o validador filtra antes).

## Testes (`tests/verify_enemy_utility.gd`, 101 checks)
U em [0,1] para os 5 temperamentos; U é exatamente a média ponderada da decomposição; aplicabilidade (sem herói ferido não há EXECUTION; ATTACK não tem RESOURCE); softmax soma 1, melhor opção vence, temperatura menor concentra, a opção fraca mantém chance; ilegal (cooldown) nunca escolhido em 300 sorteios; **RNG do combate intacto**; mesma semente → mesma sequência; desligado → caminho antigo e utilidade intocada. Regressão: validador 13, D-224 51, D-225 30.

## Exemplos de decisão (rodada 1, 3.000 lutas, com decomposição)
HUNTER (WHITE RIDER, EN 9): BLADE DANCE U=1,00 p=0,67 · DRAIN CLAW U=0,71 (RESOURCE 0: gastaria o EN todo) p=0,21 · ATTACK U=0,50 p=0,09 · THUNDER CALL U=0,18 p=0,03 → escolheu DRAIN CLAW (a 2ª melhor, por diversidade).
SUPPORT (PIXIE, EN 10): ATTACK U=1,00 p=0,61 · METUT IGUEP U=0,78 p=0,29 · SESHEN U=0,46 p=0,10 · MEND não aplicável (HP cheio dos aliados).
BRUTE (ONI): VULN PIERCE / MAZZ BITE / TWIN FANG U=1,00 (p=0,29 cada) · HOWL U=0,55 · ATTACK U=0,50.

## Comparação preliminar com a baseline (BALANCED/HIGH, semente 7, reprodutível)
| | Lutas | Vitórias | Timeouts | Violações | Contra-ataque |
|---|---|---|---|---|---|
| Baseline | 300 | 75 | 0 | 0 | — |
| Utilidade | 300 | 72 | 0 | 0 | — |
| Baseline | 3.000 | 746 (24,9%) | 0 | 0 | 37,7% |
| Utilidade | 3.000 | 758 (25,3%) | 0 | 0 | 33,2% |

Participação de ATTACK por temperamento (baseline → utilidade): brute 45→39%, caster 37→39%, hunter 30→15%, support 32→38%, trickster 26→33%. A diferença entre temperamentos continua mensurável.

## Crítica extrema
- **Contextualização fraca:** com EN confortável e heróis inteiros (típico da rodada 1) todas as notas empatam em 1,00 e a escolha vira quase sorteio entre os de maior PRIOR; as considerações situacionais só pesam depois de dano ou com EN baixo. O critério "escolhas contextualizadas" está só parcialmente atendido.
- **Sem evidência de ganho:** 758 vs 746 vitórias em 3.000 lutas é indistinguível; a utilidade ainda não prova uma IA melhor, só reproduz o comportamento antigo com outra mecânica e decomposição explicável.
- **EXECUTION é heurística**; um estimador de dano real é necessário antes de chamá-la de finalização.
- **Alvo e intenção** ainda seguem a regra antiga; "uma mesma habilidade contra alvos diferentes" ainda não é candidato distinto.
- **Flags:** só 3 módulos (EXECUTION, TRIAGE, RESOURCE_MANAGEMENT) + PRIOR; o catálogo de 23 não foi implementado (a ordem exige introdução progressiva).
- A recusa de combinações de EN/PP extras como candidatos distintos não existe ainda.
- Contra-ataque: baseline 37,7% × utilidade 33,2% (projeto 33%): a baseline esteve ~4 desvios acima; a causa não foi investigada.
- O visual não foi tocado.

## Decisões que dependem do criador
Pesos, temperaturas, a reserva de EN (25%), se a utilidade passa a ser o padrão, e se a Fase 3 começa.
