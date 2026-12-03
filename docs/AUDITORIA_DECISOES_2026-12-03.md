# Auditoria de `DECISIONS.md` contra o código (2026-12-03)

Leitura de código e testes por 5 auditores independentes (nada foi executado nem editado por eles). "Tem teste" = o teste existe e afirma a regra; não quer dizer que passou. A tabela não tem D-064/065, D-077..D-099 nem D-152..D-180 (IDs locais de outras sessões).

## AUSENTE (a decisão não está no jogo)

| ID | O que exige | Evidência |
|---|---|---|
| D-226 | Encontro Anpu–Yoch–Deviron, cópia Heka Ra'am, Tzaraat Esh/Gabriel | nenhuma ocorrência em `scripts/` e `tests/` (só `kha_heka`, outra magia) |
| D-147 | Yoch com Tzaraat: imune a VENO novo e +1 VENO em todo golpe | sem "tzara" no código; a decisão diz "não realizada" |
| D-148 | Tahorah da Yoch limpa VENO e depois aplica +1 VENO | `skill_fx.gd:222` só zera |
| D-062 | Cafarnaum em vista superior | só `Cafarnaum.blend` na raiz |
| D-141 | Magias base Hapi, Qebeh, Metut, Seret; CHILL = −2 AGI por acúmulo | sem entradas em `skill_book.gd`; `CHILL_MULT = 0.75` antigo (`skill_fx.gd:7`) |
| D-013, D-023, D-024, D-032, D-036, D-037, D-039, D-040, D-041, D-042 | Barra de ritmo: perfis por inimigo, IA triangular, relógio monotônico em µs, snapshots, piso 1 de dano | `rhythm_bar.gd` julga por quadro; `physical_damage` devolve `maxi(0, …)` |
| D-003 | Trocar assets SMT VX por placeholders próprios | batalha ainda carrega arte do SMT VX; conflita com D-018 |

## PARCIAL

| ID | O que falta |
|---|---|
| D-118 | Sistema ZAHAV (botão A, +2 estágios, +20% efeito por 20 SP) e IA inimiga das novas magias |
| D-140 | Os 4 arquétipos Hapi/Qebeh/Metut/Seret não existem em Godot |
| D-117 | Texto "ENERGY EAT: …" em `playable_controller.gd:2538` ainda com o nome antigo |
| D-202 | SEGER custa 6 EN no código; a decisão diz 10 |
| D-204 | AK custa 9 EN no código; a decisão diz 15 |
| D-050 / D-051 | Prólogo (fichas, resgate pela Yoch, absorção tutorial, oeste/leste) |
| D-014 | Prioridade de reações ofensivas por AGI (5C) |
| D-020, D-021, D-025, D-031, D-033 | Pedaços de calibragem/validação da barra (mín. 40 ms por zona, 10.000 casos, desempate por ID, snapshot de AGI/SP etc.) |

## AMBÍGUA (só o criador resolve)

- **EN reduzido ~0,6× nas magias** sem decisão registrada: D-124, D-129, D-131, D-139, D-142 (e D-202/D-204 acima). Os testes já fixam os valores reduzidos.
- **D-181:** aliado "2–8 habilidades" vs. regra de 2026-12-03 (2 fixas + até 8 aleatórias, até 10), que não tem ID de decisão.
- **D-190:** "NPCs genéricos de eventos" revelam parede? Hoje só os 3 estranhos de pista.
- **D-076:** pede migração do save v1; o código descarta v1/v2.
- **D-106:** contagem "13 skills exclusivas do Survival" não é auditável (o pool tem 27).
- **D-011, D-012, D-044, D-063:** partes refeitas por decisões posteriores sem texto dizendo o que sobrou.

## CÓDIGO SEM TESTE

D-053, D-057, D-115, D-121, D-134, D-187, D-191, D-203, D-215, D-219, D-229.

## Cabeçalhos de status desatualizados no doc

D-218, D-219, D-220, D-221 e D-142 dizem "implementação pendente", mas estão implementados (teste e código conferidos).

## Fora desta auditoria

`verify_d160_bell` falha porque a D-227 (relógio de surgimento nunca pausa) mudou e o teste não foi atualizado.
