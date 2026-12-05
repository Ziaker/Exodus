# D-241 / D-242 — implementação dos 20 consumíveis do Survival

Data: 2026-12-05. Estado: **mecânica implementada e testada headless**; aquisição/distribuição
e preços de 7 itens permanecem **pendentes de decisão do criador**. Nenhuma aprovação visual
é declarada aqui.

## Escopo entregue

- Catálogo em `scripts/survival/survival_data.gd` (`SHOP_ITEMS`, `NEW_ITEM_IDS`,
  `MAP_BAG_ITEMS`, contexto/alvo/preço provisório).
- Bolsa única em `scripts/survival/survival_state.gd` (`ITEM_KEYS`, contagens, compra,
  consumo, contexto, flags armadas, `shop_free_rerolls`). Save v4 continua aceitando v3/v4;
  saves antigos ganham os campos novos com zero/false via `read_slot`.
- 12 consumíveis de combate resolvidos no fluxo real de ITEM (`survival_battle.gd`).
- 6 consumíveis de mapa (Waystone Scarab, Blood Scarab, Lunar Shard, Pomegranate Offering,
  Tyet Knot, Debtor's Seal) em `survival_world.gd`.
- Merchant's Weight no reroll da loja; Heart Scarab nos dois fluxos de progressão
  (absorção do Fallen e Hetem Sek do Anpu, no combate e no mapa).
- Testes: `tests/verify_d241_consumables.gd` e `tests/verify_d241_exploration.gd`.

## Matriz de mecânica

| # | Item | Efeito | Teste | Estado |
|---:|---|---|---|---|
| 1 | Desert Dates | +1 ATK até o fim do próximo round | `verify_d241_consumables` | VERIFICADO |
| 2 | Barley Cake | +1 DEF e +1 MEF até o fim do round | idem | VERIFICADO |
| 3 | Djed Amulet | STURDY até o fim do round (D-139) | idem | VERIFICADO |
| 4 | Myrrh Oil | +6 SP e +4 AGI temporários até o próximo round | idem | VERIFICADO |
| 5 | Black Kohl | BLIND até o fim do round | idem | VERIFICADO |
| 6 | Bitumen Jar | SLOW até o fim do round | idem | VERIFICADO |
| 7 | Natron Salt | dissipa buffs positivos dissipáveis | idem | VERIFICADO |
| 8 | Broken Sistrum | SILENCE até o fim do round | idem | VERIFICADO |
| 9 | Pitch Vessel | 40 fixo por inimigo, uma vez cada (D-242) | idem | VERIFICADO |
| 10 | Scorpion Seal | 3 VENO, sem dano inicial | idem | VERIFICADO |
| 11 | Flint Shard | 12 fixo, 30 se vulnerável na resolução | idem | VERIFICADO |
| 12 | Broken Ankh | limpa negativos dissipáveis, sem HP/EN/PP, 1 ACT, ação/reação | idem | VERIFICADO |
| 13 | Waystone Scarab | teleporta para Waystone ativada do estrato (santuário incluso) | `verify_d241_exploration` | VERIFICADO |
| 14 | Blood Scarab | atordoa comuns no raio 3 por 8 passos | idem | VERIFICADO |
| 15 | Lunar Shard | avança a fase lunar sem remover inimigos nem resetar o spawn | idem | VERIFICADO |
| 16 | Pomegranate Offering | +20 p.p. na próxima vitória elegível, nunca na lua cheia | idem | VERIFICADO |
| 17 | Heart Scarab | reroll de absorção/Hetem Sek, substitui a oferta | idem | VERIFICADO |
| 18 | Merchant's Weight | reroll grátis, sem tocar no contador pago | idem | VERIFICADO |
| 19 | Debtor's Seal | bloqueia o próximo roubo, consumido só ao impedir | idem | VERIFICADO |
| 20 | Tyet Knot | STURDY no grupo na 1ª rodada, sem ACT | idem | VERIFICADO |

## Fonte provisória (autorizada pelo criador em 2026-12-05)

O criador escolheu **baús/eventos provisórios**. Implementação:

- **Baús:** todo baú normal/raro pode soltar **um consumível novo extra** (os 20 entram no
  sorteio). Chances provisórias: **20%** no baú normal e **35%** no baú raro
  (`D241_CHEST_CHANCE_NORMAL/RARE` em `survival_props.gd`). A rolagem é feita **depois** do
  loot antigo, então macca, itens antigos e relíquia continuam iguais para a mesma semente.
- **Mercador errante:** os **13 itens com preço provisório da D-241** entram no estoque do
  evento (`D241_PRICED_ITEMS` em `survival_data.gd`). Os 7 sem preço proposto
  (`blood_scarab`, `lunar_shard`, `pomegranate_offering`, `heart_scarab`, `merchants_weight`,
  `debtors_seal`, `tyet_knot`) continuam só nos baús até a economia final.
- Preços e chances são **provisórios**; a economia final continua com o criador.

## Pendências autorais (não decididas nesta implementação)

1. **Economia final.** Os 13 preços da D-241 são referências provisórias; os outros 7 não têm
   preço proposto. A fonte provisória acima não fixa preço, peso ou disponibilidade final.
2. **Custo de SP de ITEM.** A discrepância entre ramos (alguns cobram 2 SP, outros não) foi
   preservada; os itens novos seguem o ramo sem cobrança de SP. Uniformizar exige decisão.

## Numeração

O criador decidiu em 2026-12-05: **D-241/D-242 são os consumíveis**. As duas decisões visuais
que a árvore local usava nesses IDs foram renumeradas para **D-246** (vídeo) e **D-247**
(cúpula da Boca Dourada), preservando o conteúdo; D-243/D-244 não mudaram (a D-245 de uma
sessão concorrente permanece fora desta entrega).

## Observações de interação

- `Pitch Vessel` usa o caminho de dano fixo existente (`take_damage`): o valor base é 40 e o
  teste exato roda com `BattleUnit.damage_multiplier = 1.0`, como os demais testes de fórmula.
  Com o multiplicador global de +20% ligado, o número exibido no jogo escala como todo dano.
- `Scorpion Seal` usa um compasso de graça (`venom_grace`) para a aplicação não causar dano
  inicial; depois disso o VENO da D-141 cobra normalmente.
- `Blood Scarab` reutiliza o atordoamento ambiental existente. Entradas de guardião não são
  afetadas; ghouls e pares em briga ficam fora do conjunto que o atordoamento existente move.
- O coração do reroll usa o mesmo RNG da oferta e o mesmo contexto; `_absorb_final` garante que
  a opção escolhida depois do reroll é a nova, não a substituída.

## D-255 — Casting Stones (sistema separado, 2026-12-05)

As 15 Casting Stones são um sistema separado da D-241. Elas não entram nos pools de baús, mercador errante, loja do santuário ou drops; não alteram os 20 consumíveis D-241 nem o Pitch Vessel. Ver D-255 no GDD/DECISIONS e `tests/verify_casting_stones.gd`.
