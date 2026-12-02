# Laboratório de IA (Enemy Intelligence Overhaul, Fase 1)

Instrumento para medir a IA inimiga do Survival antes e depois do overhaul. Não altera regra de jogo.

## Comandos

```
Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path . -s tools/ai_lab.gd -- [lutas] [semente] [bot] [motor] [commit] [nome]
```

- `bot`: `RANDOM`, `AGGRESSIVE`, `DEFENSIVE`, `BALANCED` (estratégia). `motor`: `LOW` (aperta ao acaso) ou `HIGH` (aperta no marco).
- Saída: resumo no terminal (`AI LAB REPORT` / `AI LAB RESULT`) e `user://ai_lab/<nome>.jsonl` (uma linha por decisão inimiga, por luta e o resumo). Código de saída 2 = árvore sem carregar a cena (erro de parse transitório de outra sessão); 1 = timeout, erro ou violação.
- Telemetria: `AITrace` (`scripts/core/ai_trace.gd`), desligada por padrão, separada do Battle Log; só observa (não usa o RNG do combate). Registra, por escolha: rodada, unidade, temperamento, recursos, candidatos com peso, rejeitados com motivo (`EnemyActionValidator`), escolha e tempo (µs). Uma escolha ilegal vira violação.
- Cenário determinístico por (semente, índice): estrato 1..5, encontro, herói Fallen/Anpu alternados, 0..1 aliado, grupo de humanos a cada 7ª luta.
- Depois de criar uma `class_name` nova, rode `Godot --headless --path . --import` uma vez para atualizar o cache de classes.

## Baseline antiga de 30 lutas (OBSOLETA: antes de fixar o RNG do combate, não reprodutível)

| Bot | Motor | Vitórias | Derrotas | Timeouts | Erros | Violações |
|---|---|---|---|---|---|---|
| RANDOM | LOW | 4 | 26 | 0 | 0 | 0 |
| AGGRESSIVE | LOW | 8 | 22 | 0 | 0 | 0 |
| DEFENSIVE | LOW | 6 | 23 | 1 | 0 | 0 |
| BALANCED | LOW | 6 | 24 | 0 | 0 | 0 |
| BALANCED | HIGH | 10 | 20 | 0 | 0 | 0 |
| AGGRESSIVE | HIGH | 9 | 20 | 1 | 0 | 0 |

Esses números são só histórico; use a seção de resultados abaixo.

## Execução paralela (modo rápido)

```
python tools/ai_lab_parallel.py <lutas> <bot> <motor> [semente=7] [processos=8] [nome]
```

Divide as lutas em fatias contíguas de índice (`7º argumento` do `ai_lab.gd`) entre N processos do Godot e soma os relatórios. Cada processo usa save e guarda de progresso próprios em `user://ai_lab/` (não toca no save real). 300 lutas: 5,6 min em série → 2,5 min com 10 processos; 3.000 lutas: 21 min com 12 processos.

## Modelos de jogador (10)
RANDOM, AGGRESSIVE, DEFENSIVE, BALANCED, COUNTER_SPECIALIST, ABSORBER, SOUL_HUNTER, PRAYER_SPECIALIST, STATUS_SPECIALIST, RESOURCE_MANAGER. Os vieses são aplicados por rótulo de menu (`_weights`); o relatório traz `bot_picks` para conferir que o viés aparece nas escolhas (ex.: SOUL_HUNTER escolheu DUAT 490 vezes em 30 lutas, ABSORBER escolheu ABSORB 92).

## Resultados (semente 7, RNG do combate fixado por luta; reprodutíveis)

| Execução | Lutas | Vitórias | Timeouts | Violações |
|---|---|---|---|---|
| BALANCED / HIGH | 300 | 76 | 0 | 0 |
| BALANCED / LOW | 300 | 67 | 0 | 0 |
| RESOURCE_MANAGER / HIGH | 300 | 63 | 1 | 0 |
| RANDOM / LOW | 300 | 44 | 1 | 0 |
| BALANCED / HIGH (calibração) | 3.000 | 746 (24,9%) | 0 | 0 |

Reprodutibilidade verificada: 40 lutas rodadas 2x com telemetria e 1x sem (`notrace`) deram o MESMO resultado luta a luta (cenário, desfecho, rodadas e quadros); 300 lutas BALANCED/HIGH e RESOURCE_MANAGER/HIGH repetidas deram resultado idêntico. Isso também prova que a telemetria só observa. Antes da correção (`seed_override` em `battle_controller.gd`, que substitui o `rng.randomize()` do combate) a mesma semente dava resultados diferentes, e os números anteriores de 300/3.000 lutas foram descartados.

Na calibração: 24.834 escolhas, 16.236 intenções, 14.725 alvos, 1.734 contra-ataques (acerto 37,7%; nas rodadas de 300 variou de 28,6% a 36,8%, projeto 33%: a diferença não foi investigada). Motor HIGH verificado: POINT em 4.582 contra 791 MISS nas 3.000 lutas (no LOW, POINT em 53% dos golpes na rodada de 30).

## Causa dos timeouts antigos
Eram do BOT, não da IA: item recusado ("X is full; item kept") voltava ao mesmo menu e o bot repetia. O log de batalha tem tamanho fixo, então contar por tamanho não funcionava; hoje a primeira recusa bane ITEM na luta e, se ITEM é a única opção, o bot sai do menu e encerra o turno. Os timeouts que restam (RANDOM/LOW e RESOURCE_MANAGER, 1 em 300 cada) são lutas longas que passam do limite de 12.000 quadros (ex.: Anpu contra humanos no estrato 1, rodada 34, bot que descansa muito contra inimigos que curam), não loop de menu; agora são reprodutíveis.

## Limites conhecidos
- 10.000 lutas (validação) ainda não foi rodada; 300 e 3.000 sim. Com 30 lutas as diferenças entre bots estão dentro do ruído.
- A mesma semente não gera cenas idênticas entre políticas diferentes (sorteios consumidos diferem), (`semente` fixa o combate e o bot, mas cada política consome sorteios diferentes).
- Telemetria cobre escolha de ação, alvo, intenção e contra-ataque do Survival (`records_by_type`); não cobre a IA da campanha nem a dos aliados.
- Os vieses dos bots novos dependem do texto dos rótulos de menu; se um rótulo mudar, o viés some sem erro (conferir `bot_picks`).
- `tree_md5` no relatório identifica a versão dos 7 arquivos de IA usados; a baseline antiga foi tomada numa árvore com trabalho concorrente.
