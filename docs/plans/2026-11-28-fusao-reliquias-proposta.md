# Fusão de relíquias — PROPOSTA (2026-11-28, item 11 do criador)

**Status: proposta. Nada aqui é regra.** Cada escolha vira decisão só com o "sim" explícito do
criador, uma por vez. Nenhum código foi escrito.

## Diagnóstico (código atual, `scripts/survival/survival_relics.gd`)

- 23 relíquias: 12 de atributo e 11 de efeito (`perk`). A run começa com 1 e ganha mais em loja,
  baús, eventos, elites, guardiões, tesouro, desafio e cofre (D-143).
- `MAX_PER_UNIT = 1`: cada unidade usa 1 relíquia; humanos (Yoch incluído) usam 2.
- **Os 7 pactos (`COVENANTS`) exigem 2 relíquias na mesma unidade.** Com 1 espaço, o Fallen e os
  aliados demônios **nunca** ativam um pacto; só humanos conseguem. Hoje o sistema de pactos está
  quase inalcançável. A fusão resolve isso de quebra.
- Grupo de no máximo 3 unidades → no máximo 4 relíquias equipadas (3, ou 4 com 1 humano). O resto
  fica parado na lista.

## Decisões necessárias (uma pergunta cada)

### F1. O que a fusão produz

| Opção | Como funciona | Consequência |
|---|---|---|
| **A. Relíquia dupla** *(recomendada)* | Duas relíquias viram 1 item que ocupa 1 espaço e carrega os 2 efeitos. | Resolve o acúmulo e destrava os pactos (o par fundido conta como as 2 no mesmo portador). Mais força por espaço: precisa de custo. |
| B. Relíquia superior | Duas do mesmo tipo (ex.: 2 de atributo) viram 1 versão "+" com efeito maior (ex.: +4 vira +7). | Não usa os pactos; exige criar 23 versões "+" (texto, número, nome). |
| C. Sacrifício | Destrói 1 relíquia para dar +N permanente a outra. | Simples; não resolve os pactos. |

### F2. Quais relíquias podem fundir

| Opção | Consequência |
|---|---|
| **A. Qualquer par** *(recomendada)* | Máxima liberdade; pares que formam pacto ganham o pacto automaticamente. |
| B. Só pares de pacto (os 14 nomes dos 7 pactos) | Fusão vira "o jeito de ativar pactos"; as outras 9 relíquias continuam sem uso. |
| C. Só mesma família (atributo+atributo, efeito+efeito) | Evita combos de efeito fortes; mais restritivo. |

### F3. Custo

| Opção | Consequência |
|---|---|
| **A. Macca: 60 × estrato** *(recomendada)* | Concorre com a loja e o HEAL pago; escala com a run. |
| B. Uma terceira relíquia é consumida | Usa o excesso de relíquias; fica caro cedo. |
| C. Grátis, 1 fusão por estrato | Sem economia; limita pelo ritmo. |

### F4. Pode desfazer?

| Opção | Consequência |
|---|---|
| **A. Não** *(recomendada)* | Escolha com peso (roguelike). |
| B. Sim, pagando de novo | Menos risco; menos tensão. |

### F5. Pactos e relíquias duplas em humanos

- **Recomendação:** um par fundido conta como as 2 relíquias do pacto no mesmo portador. Um humano
  (2 espaços) pode usar 2 relíquias duplas = 4 efeitos (e até 2 pactos). Alternativa: limitar
  humanos a 1 relíquia dupla.

### F6. Onde se funde

| Opção | Consequência |
|---|---|
| **A. Santuário, opção nova `FUSE` na barra do curandeiro** *(recomendada)* | Junto de RELICS; sem NPC novo. |
| B. NPC/evento raro no mapa (como o mercador errante) | Mais roguelike; fusão fica rara e imprevisível. |

## Save e migração (para qualquer opção)

- Hoje `relics` é lista de ids (`String`). Proposta: uma relíquia fundida é um id composto
  `"fusion:ida+idb"` (ids em ordem alfabética), aceito em `relics`, `fallen_relics` e
  `party[].relics`. `SurvivalRelics.relic(id)` passa a montar o efeito somando as partes;
  `bonus`, `apply_all`, `has_perk` e `covenants` leem as partes.
- O validador (`SurvivalState._valid_state`) aceita o id composto se as 2 partes existem.
- Saves antigos continuam válidos (só têm ids simples). Versão do save não precisa subir.

## Interface (opção F6-A)

1. Barra do curandeiro ganha `FUSE` (depois de `RELICS`).
2. Painel igual ao RELICS: lista das relíquias possuídas; Z marca a 1ª, Z marca a 2ª.
3. Prévia antes de confirmar: os 2 efeitos, o pacto que forma (se houver), o custo e
   "CANNOT BE UNDONE" (se F4-A).
4. Z confirma, X volta. As duas somem da lista e a fundida entra **desequipada** (se uma das duas
   estava equipada, o portador perde o espaço até equipar a nova).

## Riscos

- Combos de efeito fortes (ex.: GOLDEN CALF + MERCHANT SEAL = Macca e desconto juntos) aceleram a
  economia já mexida pela D-143. Medir com `verify_survival_balance.gd`.
- Os pactos foram desenhados para "2 relíquias no mesmo aliado"; com a fusão eles passam a
  aparecer de fato. Os números dos pactos nunca foram testados em jogo.
- Texto do HUD/painel: o nome composto precisa caber (proposta: "URIM+ROD").
