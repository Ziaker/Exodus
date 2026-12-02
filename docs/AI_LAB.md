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

## Baseline (commit `4894354`, árvore com trabalho concorrente de outras sessões, semente 7, 30 lutas)

| Bot | Motor | Vitórias | Derrotas | Timeouts | Erros | Violações |
|---|---|---|---|---|---|---|
| RANDOM | LOW | 4 | 26 | 0 | 0 | 0 |
| AGGRESSIVE | LOW | 8 | 22 | 0 | 0 | 0 |
| DEFENSIVE | LOW | 6 | 23 | 1 | 0 | 0 |
| BALANCED | LOW | 6 | 24 | 0 | 0 | 0 |
| BALANCED | HIGH | 10 | 20 | 0 | 0 | 0 |
| AGGRESSIVE | HIGH | 9 | 20 | 1 | 0 | 0 |

Reprodutibilidade: RANDOM/LOW/semente 7 rodado duas vezes deu o mesmo resultado (4 vitórias, 26 derrotas).

## Execução paralela (modo rápido)

```
python tools/ai_lab_parallel.py <lutas> <bot> <motor> [semente=7] [processos=8] [nome]
```

Divide as lutas em fatias contíguas de índice (`7º argumento` do `ai_lab.gd`) entre N processos do Godot e soma os relatórios. Cada processo usa save e guarda de progresso próprios em `user://ai_lab/` (não toca no save real). 300 lutas: 5,6 min em série → 2,5 min com 10 processos; 3.000 lutas: 21 min com 12 processos.

## Modelos de jogador (10)
RANDOM, AGGRESSIVE, DEFENSIVE, BALANCED, COUNTER_SPECIALIST, ABSORBER, SOUL_HUNTER, PRAYER_SPECIALIST, STATUS_SPECIALIST, RESOURCE_MANAGER. Os vieses são aplicados por rótulo de menu (`_weights`); o relatório traz `bot_picks` para conferir que o viés aparece nas escolhas (ex.: SOUL_HUNTER escolheu DUAT 490 vezes em 30 lutas, ABSORBER escolheu ABSORB 92).

## Resultados (commit `5af701c`, semente 7)

| Execução | Lutas | Vitórias | Timeouts | Violações |
|---|---|---|---|---|
| BALANCED / HIGH | 300 | 74 | 0 | 0 |
| BALANCED / LOW | 300 | 54 | 0 | 0 |
| RESOURCE_MANAGER / HIGH | 300 | 55 | 0 | 0 |
| RANDOM / LOW | 300 | 38 | 2 | 0 |
| BALANCED / HIGH (calibração) | 3.000 | 752 (25,1%) | 0 | 0 |

Na calibração: 26.195 escolhas, 16.896 intenções, 15.190 alvos, 1.782 contra-ataques (taxa de acerto 32,5%, alvo de projeto 33%). Motor HIGH verificado: POINT em 81 de 92 golpes contra 34 de 64 no LOW (30 lutas), e 4.944 POINT contra 731 MISS nas 3.000.

## Causa dos timeouts antigos
Eram do BOT, não da IA: item recusado ("X is full; item kept") voltava ao mesmo menu e o bot repetia. O log de batalha tem tamanho fixo, então contar por tamanho não funcionava; hoje a primeira recusa bane ITEM na luta e, se ITEM é a única opção, o bot sai do menu e encerra o turno. Os timeouts que restam (RANDOM/LOW, 2 em 300) são lutas de 50+ rodadas que passam do limite de 12.000 quadros (bot que passa/descansa muito contra inimigos que curam), não loop de menu; os cenários dos 2 casos mudaram de uma rodada para outra.

## Limites conhecidos
- 10.000 lutas (validação) ainda não foi rodada; 300 e 3.000 sim. Com 30 lutas as diferenças entre bots estão dentro do ruído.
- A mesma semente não gera cenas idênticas entre políticas diferentes (sorteios consumidos diferem), e lutas no limite de quadros podem variar entre rodadas.
- Telemetria cobre escolha de ação, alvo, intenção e contra-ataque do Survival (`records_by_type`); não cobre a IA da campanha nem a dos aliados.
- Os vieses dos bots novos dependem do texto dos rótulos de menu; se um rótulo mudar, o viés some sem erro (conferir `bot_picks`).
- `tree_md5` no relatório identifica a versão dos 7 arquivos de IA usados; a baseline antiga foi tomada numa árvore com trabalho concorrente.
