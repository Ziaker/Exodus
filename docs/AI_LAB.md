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

## Limites conhecidos
- Só 4 dos 10 modelos de jogador existem; faltam COUNTER SPECIALIST, ABSORBER, SOUL HUNTER, PRAYER SPECIALIST, STATUS SPECIALIST e RESOURCE MANAGER.
- 30 lutas é a meta de smoke; 300, 3.000 e 10.000 ainda não foram rodadas. Com 30 lutas as diferenças entre bots estão dentro do ruído.
- O motor HIGH assume que o progresso da barra é `_elapsed / duration`; a eficácia dele não foi verificada diretamente.
- A mesma semente não gera cenas idênticas entre políticas diferentes (sorteios consumidos diferem).
- A telemetria cobre `temperament_pick` do Survival; intenções, alvos e contra-ataques ainda não são registrados.
- Os 2 timeouts (DEFENSIVE/LOW e AGGRESSIVE/HIGH) não foram investigados: podem ser travamento do bot ou da IA.
