# D-143 — Survival: mais aleatoriedade roguelike (2026-11-28)

**Decisão do criador (2026-11-28).** O criador aprovou em conceito os itens 1, 2, 3, 4, 5, 7, 12 e
13 da proposta de aleatoriedade e depois aprovou **todas as linhas** da recomendação abaixo
("aprovo todas, mas faça questão de documentar cada"). Cada linha é uma regra aprovada.

**Recusados pelo criador (não entram):** 6 (emboscada/ataque surpresa sorteado), 8 (prêmio de
vitória em 3 cartas), 9 (relíquias amaldiçoadas), 10 (fusão de aliados), 11 (habilidade que muda
com o uso), 14 (dádiva inicial do Kazfiel).

**Status:** implementado em 2026-11-28 (regras em `scripts/survival/survival_fortune.gd`; prova em
`tests/verify_survival_fortune.gd`; capturas em `captures/survival_fortune/`). O visual aguarda o
julgamento do criador. Números são ponto de partida para playtest; mudar qualquer valor exige nova
decisão do criador.

**Arte nova (aprovação visual exclusiva do criador):** figura do mímico (3.5), ícone da lua (5.6),
contorno dourado do demônio tesouro (7.5) e figura do mercador errante (13.5).

**Ordem de implementação aprovada:** 4 → 1+2 → 5 → 7 → 3 → 12 → 13.

---

## 1. Escolha na descida

| Linha | Regra aprovada |
|---|---|
| 1.1 | Na escada de descida aberta (guardião derrotado), a barra mostra **2 opções de descida** em vez de 1. Não há escada nova no cenário: é a mesma escada física (`stairs_options()`). |
| 1.2 | Os caminhos possíveis são 4, sorteados pela semente da run (2 distintos por descida): **ELITE PATH** — chance de elite no próximo estrato passa de 20% para 40%; **MARKET PATH** — a loja do próximo estrato ganha +1 relíquia e fica 15% mais barata; **OMEN PATH** — 5 eventos no próximo estrato em vez de 3; **QUIET PATH** — 30% menos inimigos e menos Macca no próximo estrato. |
| 1.3 | O sinal mostra o efeito exato do caminho, sem mistério. |
| 1.4 | Vale em toda descida, de 1→2 até 4→5 (a escada do estrato 5 continua só com `FINISH RUN`). |

## 2. Regra por estrato

| Linha | Regra aprovada |
|---|---|
| 2.1 | 1 regra por estrato, nos estratos 2 a 5 (estrato 1 sem regra). |
| 2.2 | A regra é sorteada e aparece na própria opção da escada, junto com o caminho (cada opção = 1 caminho + 1 regra). |
| 2.3 | 50% de chance de bênção e 50% de maldição. |
| 2.4 | Bênçãos: **GILDED** — Macca ×1,5; **MERCY** — HEAL grátis 2× no estrato; **KEEN EYES** — o automapa mostra baús e eventos; **FAVOR** — ofertas de aliado passam de 25% para 40%. |
| 2.5 | Maldições: **DARKNESS** — automapa desligado; **FAMINE** — sem HEAL grátis; **DREAD** — os inimigos agem primeiro na 1ª rodada; **CLOSED** — loja fechada. |

Nota registrada na proposta: DREAD (2.5) chega perto do item 6 recusado; o criador aprovou mesmo assim.

## 3. Salas especiais

| Linha | Regra aprovada |
|---|---|
| 3.1 | Entram os 4 tipos: desafio, cofre com chave, mímico e armadilhas. |
| 3.2 | Cada estrato tem 1 sala de desafio **ou** 1 cofre (50% / 50%). |
| 3.3 | **Desafio:** a sala tranca e começam 2 lutas seguidas, sem voltar ao mapa e sem recuperar HP no meio. Prêmio: 1 relíquia garantida + a Macca das lutas. |
| 3.4 | **Cofre:** a chave cai de um baú comum sorteado do estrato. Dentro: 1 baú dourado + escolha de 1 entre 2 relíquias. |
| 3.5 | **Mímico:** cada baú comum tem 10% de chance de ser mímico. Luta como elite e, se cair, dá o conteúdo de um baú dourado. Arte do mímico: criador. |
| 3.6 | **Armadilhas:** 4 por estrato, invisíveis até alguém pisar. Efeito sorteado: −10% do HP do grupo, −15M ou começar uma luta. Depois de pisada, aparece no automapa. |

## 4. Necrópole que muda a cada run

| Linha | Regra aprovada |
|---|---|
| 4.1 | A ordem das zonas **não** muda (planta e arte de cada zona são fixas). |
| 4.2 | Mudam por semente: eventos, baús, salas especiais e **2 a 3 portas fechadas por run**. |
| 4.3 | A Ruptura continua obrigatória (D-114). |
| 4.4 | Cada run testa por BFS que sempre existe caminho do Pórtico até o Sepulcro e o guardião. |

## 5. Fase lunar

| Linha | Regra aprovada |
|---|---|
| 5.1 | Ciclo de 8 fases: NEW, 1/4, HALF, 3/4, FULL, 3/4, HALF, 1/4. |
| 5.2 | A fase muda a cada **16 passos** no mapa. |
| 5.3 | **FULL:** inimigos +10% ATK e MAK; perseguição de 6 para 8 tiles; nenhuma oferta de aliado; Macca +25%. |
| 5.4 | **NEW:** inimigos −10% ATK e MAK; perseguição de 6 para 4 tiles; ofertas de aliado em 40%. |
| 5.5 | As outras fases não têm efeito. |
| 5.6 | A fase aparece no painel SURVIVAL com ícone e nome. Ícone: criador. |

Nota: 16 passos é estimativa; o número de passos de um estrato ainda não foi medido.

## 7. Demônio tesouro

| Linha | Regra aprovada |
|---|---|
| 7.1 | 30% de chance por estrato de 1 demônio comum virar tesouro. |
| 7.2 | Pouco HP, muita AGI e DEF; foge no fim da 3ª rodada. |
| 7.3 | Prêmio: 50% de chance de 5× a Macca média do estrato, 50% de 1 relíquia. |
| 7.4 | Não pode ser absorvido nem recrutado. |
| 7.5 | No mapa tem contorno dourado em vez de vermelho. Arte: criador. |

## 12. Eventos novos

| Linha | Regra aprovada |
|---|---|
| 12.1 | Eventos por estrato passam de 3 para 4 (OMEN PATH, 1.2, dá 5). Entram 4 tipos novos; os 4 atuais (BLOOD ALTAR, WANDERING SPIRIT, HOODED ORACLE, FROST MERCHANT) continuam iguais. |
| 12.2 | **SEALED SARCOPHAGUS:** abrir dá 50% de relíquia e 50% de luta contra uma elite. |
| 12.3 | **BONE DICE:** aposta de 30M; 50% ganha 75M, 50% perde a aposta. |
| 12.4 | **WEEPING STATUE:** oferecer 20% do HP máximo; 70% de +2 num atributo sorteado, 30% nada. |
| 12.5 | **FALLEN PILGRIM** (cadeia): dar 1 consumível; no estrato seguinte o peregrino volta e entrega 1 relíquia. |
| 12.6 | As chances aparecem escritas na opção, ex.: `OPEN (50% RELIC / 50% ELITE)`. |

## 13. Mercador errante e reroll

| Linha | Regra aprovada |
|---|---|
| 13.1 | Mercador errante com 40% de chance por estrato, em lugar sorteado fora do santuário. |
| 13.2 | Vende 2 consumíveis + 1 relíquia pelo preço da loja do estrato; some depois da compra. |
| 13.3 | Reroll da loja do santuário: 10 × estrato em Macca; o preço dobra a cada uso no mesmo estrato. |
| 13.4 | O mercador errante não tem reroll. |
| 13.5 | Figura do mercador: criador. |

---

## Riscos registrados na proposta (o criador aprovou ciente deles)

- 5.2: 16 passos por fase é chute (passos por estrato não medidos).
- 2.5 DREAD é vizinho do item 6 recusado.
- 1.2, 2.4 e 7.3 mexem na economia balanceada em D-101/D-108; reavaliar com `verify_survival_balance.gd`.
- 3.5, 5.6, 7.5 e 13.5 dependem de arte nova.

---

## Implementação (2026-11-28) — onde cada linha mora

| Linhas | Código |
|---|---|
| 1.1–1.4, 2.1–2.3 | `SurvivalFortune.descent_offers` / `offer_label` / `offer_info`; escada e DESCEND do santuário em `survival_world.gd` (`stairs_options`, `_descent_offers`, `_open_stairs_bar`); escolha gravada em `SurvivalState.descend(choice)` (`fortune_paths`). |
| 1.2 ELITE | `SurvivalData.is_elite` → `SurvivalFortune.elite_chance`. |
| 1.2 MARKET | `SurvivalData.price` (−15%); linha `relic2` em `shop_rows` (`market_relic_sold`). |
| 1.2 OMEN | `SurvivalFortune.event_count` (5) em `SurvivalStrata.layout`. |
| 1.2 QUIET | `SurvivalFortune.extra_patrols` (corta das patrulhas extras; as 7 espécies continuam). |
| 2.4 / 2.5 | GILDED: `SurvivalFortune.macca_mult` (vitórias) + baús em `_interact_prop`; MERCY/FAMINE: `SurvivalState.heal_price`; KEEN EYES: automapa e mapa completo; FAVOR: `offer_chance`; DARKNESS: automapa e `toggle_map`; DREAD: `BattleState.foes_first_round`; CLOSED: barra do santuário. |
| 3.1–3.6 | `SurvivalFortune.place_specials` (sala, armadilhas), mímico/chave em `SurvivalStrata.layout`; mapa em `survival_world.gd` (`_interact_prop` kind `room`, `_spring_trap`); lutas em `survival_battle.gd` (`mimic_fight`, `challenge_fight`, `_fortune_rewards`). |
| 4.1–4.4 | `SurvivalFortune.necropole_doors` / `necropole_rows` (BFS garante salas, waystones, Ruptura e Sepulcro); laje 3D em `_spawn_door`; save antigo numa porta volta ao Pórtico (`SurvivalState._move_off_doors`). |
| 5.1–5.6 | `SurvivalFortune.moon_*`; passos em `_after_player_step` (`moon_steps`); perseguição em `_step_nearby_demons`; ATK/MAK e Macca na batalha; ícone em `_draw_moon`. |
| 7.1–7.5 | `SurvivalFortune.treasure_of` / `is_treasure` / `treasure_stats`; fuga e prêmio em `survival_battle.gd`; absorção recusada em `playable_controller._execute_absorb` (raça `treasure`); contorno dourado em `_gild_treasure_sprites`. |
| 12.1–12.6 | `EVENT_KINDS` com 8 tipos; `event_options` / `_confirm_fortune_event` em `survival_world.gd`; peregrino em `pilgrim` + `pilgrim_cell`. |
| 13.1–13.5 | Mercador em `_npc_defs` (`wanderer`); reroll em `shop_rows` / `confirm_shop` (`shop_rerolls`). |

## Leituras que precisei fazer onde o texto aprovado não dizia (seguindo "sigo suas recomendações em tudo"; o criador pode mudar qualquer uma)

- **1.2 QUIET "menos Macca":** é consequência de haver menos lutas; não há multiplicador extra.
- **2.4 GILDED:** vale para a Macca das vitórias **e** dos baús do estrato. A lua cheia (5.3) vale só para vitórias. Os dois se multiplicam.
- **2.4 MERCY:** as 2 curas grátis valem mesmo com OMEN 2 (que normalmente tira a cura grátis).
- **2.5 DREAD:** vale em toda luta do estrato, inclusive a do guardião.
- **5.3 FULL + 2.4 FAVOR:** a lua cheia vence (nenhuma oferta).
- **7.2 valores:** HP × 0,40, AGI +8, DEF +8; o tesouro luta sozinho e nunca é elite. Fugir = sai do mapa sem render nada.
- **3.3 desafio:** as 2 lutas são espécies comuns do estrato; MANNA JAR continua curando ao fim de cada onda (é relíquia, não descanso). Fechar o jogo no meio cancela o desafio (pode tentar de novo).
- **3.5 mímico:** luta sozinho, como elite, com uma espécie comum do estrato; fugir deixa o baú fechado (dá para tentar de novo). O brilho de 8 pontas que já existia continua como o sinal do mímico.
- **3.6 armadilha de luta:** encontro comum de uma espécie do estrato.
- **3.4 cofre:** a chave cai do primeiro baú comum (não mímico) do estrato; sem baú elegível, o estrato fica sem cofre.
- **12.3 dados:** vitória = +75M (a aposta não é descontada); derrota = −30M.
- **12.5 peregrino:** não aparece no estrato 5 (não há estrato seguinte).
- **13.2 "some depois da compra":** o mercador some depois da **primeira** compra.
- **13.3 reroll:** troca itens rotativos e relíquias e devolve à venda a relíquia já comprada no estrato.
- **Descida sem escolha** (código antigo/testes): o estrato fica sem caminho nem regra.

## Arte placeholder (o criador decide a arte final)

Mímico na batalha: `I_003a.png`. Sarcófago: `I_if002a.png`. Dados: `901-店員01.png`. Estátua:
`霊体♂.png`. Peregrino: `神の使い.png` (a mesma do HOODED ORACLE). Mercador errante:
`901-店員02.png`. Portão do desafio: waystone com núcleo vermelho. Cofre: baú dourado ×1,3. Porta
fechada: laje de pedra (cor de vértice `#4d4f59`). Ícone da lua: desenhado em código.
