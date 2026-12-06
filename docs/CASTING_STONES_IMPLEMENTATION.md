# D-255 — Casting Stones (implementação)

**Status:** mecânica implementada e testada headless em 2026-12-05; **opções C do arremesso e
das figuras dos quatro NPCs aprovadas pelo criador**. Em 2026-12-05 o criador também aprovou os
diálogos dos quatro NPCs, o adversário do Nameless Magus (`human_sN_cantor`, derrota sem custo
extra), o fallback do Scribe (sem prêmio substituto; só LEAVE) e a economia final.

**Base:** `main` publicada em `516909d` (D-252 a D-254) + D-255. O ID D-252 do lote PHYS
remoto foi preservado; esta decisão foi renumerada de D-252 para D-255 para não colidir com
D-252/D-253/D-254. O trabalho concorrente não commitado foi preservado.
A decisão canônica é a **D-255** em `docs/DECISIONS.md`; o GDD, `SURVIVAL_MODE.md` e
`COMBAT_SPEC.md` registram o mesmo contrato.

## Catálogo (15)

O item é `casting_stone_<magia>`; o nome exibido é `Stone: <grafia original>`. O preço do
Stonekeeper é derivado do código: **40 + 2 × EN base** para Mazik/Animal e **90 fixos** para
preces. O custo de conjuração é sempre **0 HP / 0 EN / 0 PP / 0 SP**; o ACT é o original.

| # | Item | Magia/prece | Origem | ACT | Preço | Alvo | Mapa |
|---:|---|---|---|---:|---:|---|---|
| 1 | `casting_stone_mend` | MEND | Mazik | 1 | 48 | Self | sim (20 HP) |
| 2 | `casting_stone_ignoma` | IGNOMA | Mazik | 1 | 50 | 1 inimigo | não |
| 3 | `casting_stone_thunder_call` | THUNDER CALL | Mazik | 1 | 58 | 1 inimigo | não |
| 4 | `casting_stone_weaken` | WEAKEN | Mazik | 1 | 52 | 1 inimigo | não |
| 5 | `casting_stone_mark_of_sun` | MARK OF SUN | Mazik | 1 | 66 | 1 inimigo | não |
| 6 | `casting_stone_seti` | Seti | Animal | 1 | 60 | 1 inimigo | não |
| 7 | `casting_stone_hema` | Hema | Animal | 1 | 56 | 1 inimigo | não |
| 8 | `casting_stone_seshen` | Seshen | Animal | 1 | 58 | 1 inimigo | não |
| 9 | `casting_stone_kha_heka` | Kha Heka | Animal | 1 | 56 | 1 inimigo | não |
| 10 | `casting_stone_metut_iguep` | Metut iguep | Animal | 1 | 58 | 1 inimigo | não |
| 11 | `casting_stone_refuah` | Refuah | Reza | 1 | 90 | 1 aliado | sim (25 HP) |
| 12 | `casting_stone_raam` | Ra'am | Reza | 1 | 90 | 1 inimigo | não |
| 13 | `casting_stone_magen` | Magen | Reza | 1 | 90 | 1 aliado | não |
| 14 | `casting_stone_zohar` | Zohar | Reza | 1 | 90 | 1 aliado | não |
| 15 | `casting_stone_mishpat` | Mishpat | Reza | 1 | 90 | 1 inimigo | não |

## Contrato de conjuração

- Qualquer personagem elegível ao comando ITEM usa a pedra; não é preciso conhecer a magia.
- O fluxo original de `SkillBook`/`PrayerFlow` resolve a magia. A pedra não tem um segundo
  resolvedor, tabela de potência ou efeito próprio.
- `stone` é uma política explícita: **1 ACT fixo para toda pedra**, zero HP/EN/PP/SP,
  `extra=0`, sem ZAHAV, evolução, aprendizado, alteração de kit/raça ou bônus automático de
  relíquia.
- Preço usa a ficha **base** (`SkillBook.def_base`); o ACT da pedra é sempre 1. A resolução
  suspende os upgrades D-218 do Anpu; a magia aprendida continua usando os upgrades normalmente.
- A pedra atinge **exatamente 1 alvo** (1 inimigo, 1 aliado ou self para MEND), mesmo quando a
  magia original é em área. POINT, timing, reação, condições, imunidades, duração, cooldown e
  IMMEDIATE são os da magia/prece; área e multiplicidade originais não se aplicam.
- SILENCE bloqueia quando bloquearia a magia. Antes do commit a pedra é preservada; depois do
  commit (ACT pago + unidade consumida) a interrupção perde a pedra.
- Uma unidade por conjuração iniciada. Cancelamento, alvo inválido sem destino, alvo cheio
  (Refuah) ou MEND sem cura/limpeza preservam a pedra e o ACT.
- A opção C foi aprovada. A rocha é o único projétil; em IGNOMA, Seti, Hema e Kha Heka o VFX
  original começa no impacto. Self e aliados recebem a rocha no cartão antes do efeito original.
- A apresentação do arremesso é uma etapa visual entre o commit e o VFX original; não cria
  turno, hit, contra-ataque, tick de VENO, evento global, janela de reação ou ACT extra.

## Leitura do efeito na UI

O jogador vê o que a pedra faz em todo lugar onde ela aparece:

- **Menu ITEM da batalha:** o tooltip mostra `Stone: <nome>` seguido do **efeito**, do alvo
  único, do local, de **1 ACT** e de `no HP/EN/PP/SP`; o nome da magia não se repete no texto.
- **Bolsa/menu do mapa:** a linha da pedra usa o mesmo texto de efeito.
- **Oferta dos quatro NPCs:** a barra do evento mostra o efeito da pedra destacada, o alvo
  único e **1 ACT**; a compra/troca/presente/claim continua com o preço ou a condição.
- **FIELD HEAL:** MEND e Refuah aparecem como `STONE — <nome>` com `+20/25 HP (no cost)`.

## Mapa

`FIELD_HEAL_DEFS` continua sendo a fonte: MEND 20 HP e Refuah 25 HP, sem custo de EN/PP/HP/SP/
ACT, alvo vivo e ferido, clamp ao máximo, sem reviver. As outras 13 pedras são recusadas no
mapa. A bolsa do mapa lista as duas e usa o mesmo `cast_field_heal`; a aba FIELD HEAL também
mostra as pedras mesmo sem a magia aprendida.

## NPCs (por estrato, sorteios independentes)

| NPC | Chance | Ofertas | Transação |
|---|---:|---|---|
| The Stonekeeper | 10% | 4 tipos distintos | Compra até 3 por tipo por encontro; preço especial; máximo 12 |
| The Engraver | 20% | 3 tipos distintos | Troca 2 unidades quaisquer por 1 das ofertas; uma vez |
| The Nameless Magus | 15% | 3 tipos distintos | Duelo opcional; vitória dá 2 de um tipo escolhido; derrota não dá nada |
| The Forsaken Scribe | 15% | até 3 magias desconhecidas | Presente de 1 unidade; prioriza uma de cada origem |

- A colocação usa `place_specials`/`layout`, células livres e alcançáveis, reserva 3x3 e não
  desloca mercador, peregrino, salas, armadilhas, baús, eventos ou escadas.
- Ofertas, compras (`sold`), troca, duelo e claim persistem em `stone_encounters`; reload não
  rerrola, não duplica e não renova a quarta compra.
- A Scribe usa a união de skills/spells do herói e dos aliados **ativos**; reserva e Codex não
  contam. Se não houver nenhuma magia desconhecida, não há prêmio substituto (aprovado em
  2026-12-05): a linha “You already know every stone I carry.” e só LEAVE.
- O Magus usa o humano/mago existente do estrato (`human_sN_cantor`) com a IA/escala atuais;
  não cria boss/kit novo. Aprovado: derrota sem custo extra (HP/EN/grupo/continues restaurados),
  encontro consumido e sem pedras.

## Save

`SAVE_VERSION` continua **4** (não foi elevado por conveniência). `_default_state` ganhou as 15
contagens e `stone_encounters: {}`; `read_slot` preenche campos ausentes sem descartar saves
v3/v4. `_valid_state` valida ofertas, contadores 0..3, flags, trade e teto de 99. Toda compra,
troca, presente e claim é uma única gravação atômica.

## Apresentação A/B/C

`scripts/battle/casting_stone_fx.gd` desenha a camada compartilhada sobre o HUD/arena reais e
usa `status_rect`/`enemy_sprite_rect` (sem pixels hardcoded). Variantes:

- **A:** arco com gravação que se desfaz no impacto.
- **B:** impulso curto e fragmentação em glifos.
- **C:** rotação com rastro de tinta/energia.

`battle.casting_stone_variant` seleciona A/B/C; `NONE` desliga a camada para testes de mecânica.
A variante em uso no jogo é **C**, aprovada pelo criador em 2026-12-05; A/B permanecem como histórico. O VFX original roda depois do
arremesso; a apresentação não aplica dano nem altera o estado.

## Arquivos

- `scripts/survival/survival_casting_stones.gd` — catálogo, preços, ofertas, Scribe.
- `scripts/survival/survival_data.gd` — `item_defs`, `shop_item` fallback, contextos.
- `scripts/survival/survival_state.gd` — contagens, ledger, transações, save.
- `scripts/survival/survival_battle.gd` — menu ITEM, adapter, commit, hook de VFX, Magus.
- `scripts/survival/survival_world.gd` — NPCs, eventos, FIELD HEAL, marcas do mapa.
- `scripts/survival/survival_fortune.gd` / `survival_strata.gd` — colocação determinística.
- `scripts/battle/playable_controller.gd` — ACT real, fila, `_pay_skill`, hook.
- `scripts/battle/prayer_flow.gd` — política `stone`, sem PP/EN/SP/evolução.
- `scripts/battle/casting_stone_fx.gd` — protótipo A/B/C.
- `tests/verify_casting_stones.gd` — 1.432 verificações (catálogo, texto de efeito na UI,
  save, colocação, NPCs, curas de campo, paridade pedra vs. magia/prece, fila, SILENCE, reação,
  VFX hook).
- `tools/record_casting_stone_variants.gd` — gravação A/B/C na arena real.

## Aprovações do criador (2026-12-05)

1. **Estética do arremesso:** C escolhida e ativa; A/B ficam como histórico.
2. **Figuras dos NPCs:** opção C escolhida (Stonekeeper `P99_if魔界人1.png`, Engraver
   `P99_if魔界人5.png`, Magus `P99_メシア02.png`, Scribe `P99_一般♂20.png`).
3. **Diálogos:** aprovados os quatro textos exibidos pelo jogo (Stonekeeper, Engraver, Magus e
   Scribe); não há mais diálogo provisório.
4. **Adversário do Nameless Magus:** `human_sN_cantor` do estrato, label `NAMELESS MAGUS`;
   derrota sem custo extra (HP/EN/grupo/continues restaurados), encontro consumido, sem pedras.
5. **Scribe sem magias desconhecidas:** sem prêmio substituto; a linha “You already know every
   stone I carry.” e o encontro oferecem apenas LEAVE.
6. **Economia final:** aprovados os preços derivados (40 + 2 × EN base; 90 fixos para preces) e
   a distribuição por estrato (Stonekeeper 10%, Engraver 20%, Magus 15%, Scribe 15%).

## Evidência

Teste dedicado: `tests/verify_casting_stones.gd` → `CASTING STONES CHECKS PASSED: 1432 FAILED: 0`.
Regressões D-241, D-244, preces, mundo, strata, fortune, NPCs e batalha são executadas junto da
entrega; os vídeos A/B/C são gravados pelo fluxo real (menu ITEM, alvo, arremesso, VFX original).
