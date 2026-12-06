# Survival Mode — modo à parte, "for fun"

Não faz parte da lore nem da campanha. Sandbox de combate e exploração para
testar os **34 demônios** (D-193), 27 habilidades placeholder, itens e continues. A
entrada é o comando `Survival` do menu do título.

## Entrada, texto e tutorial (D-121 a D-123, criador 2026-11-27)

- **Cutscene de entrada (D-121):** run nova pelo título abre `scenes/survival/SurvivalIntro.tscn`
  (`scripts/survival/survival_intro_cutscene.gd`, sobre o protótipo `prototypes/survival-intro`,
  opção D). Letras hebraicas formam o Kazfiel amarelo de letras, o mostrador das 8 portas (א–ח)
  e a moldura da caixa; a fala "adormece"; as letras se espalham e o mapa real abre com a
  piscada de quem acorda (`scripts/survival/survival_wake_blink.gd`). Z mostra a fala inteira e
  depois pula. `CONTINUE` (D-207) vai direto ao mapa. Falas placeholder.
- **Texto (D-122):** todo texto do Survival em inglês; nome do anjo em hebraico (קפציאל). O
  estrato 1 é **SATURNINE NECROPOLIS** no HUD.
- **Tutorial do curandeiro (D-123):** a 1ª conversa com o SANCTUARY KEEPER (uma vez por perfil,
  `keeper_intro` no meta) mostra 8 páginas sobre o modo e depois abre a barra.
- Verificação: `tools/capture_survival_intro_flow.gd` (fluxo real título → cutscene → mapa) e
  `tests/verify_survival_extra.gd` (tutorial).

## Aliados (D-111, criador 2026-11-26)

Especificação: `docs/plans/2026-11-26-survival-aliados.md`. Regras puras em
`scripts/survival/survival_allies.gd`; estado em `SurvivalState` (save **v3**: saves antigos com o
Yoch fixo são descartados e a run recomeça).

- A run começa **só com o Fallen**. Grupo: Fallen + até **2 aliados**; reserva do santuário até **8**.
- Aliados **demônios e humanos** (nunca anjos). Entram por:
  - **oferta ao vencer** (25% das vitórias): painel com a arte do derrotado, `Z: ACCEPT  X: REFUSE`;
    entra com a ficha que tinha na luta e HP/EN/PP cheios;
  - **HIRE** no santuário: **2 demônios de tier 1, fixos por run** (D-183; sem guardião), por
    **SP × 2 M**; a linha mostra as habilidades; quem já foi contratado, está no grupo ou na reserva
    nunca é oferecido de novo;
  - **encontros no mapa** (0–3 por estrato: 15/35/35/15%; 75% demônio / 25% humano), figura de
    frente como os eventos: conversa (entra), pede um consumível, pede **SP × 1 M**, ou luta-teste
    (entra só se vencer; sem absorção; HP/EN/PP/continues voltam ao fim, itens gastos não).
- **Yoch**: 15% por estrato; aviso `YOCH IS SOMEWHERE IN THIS STRATUM`; figura = battler
  `Zealot Masakado.png` completamente amarelo; SP sempre igual ao do Fallen; entra ao falar com ele.
- **RESERVE** no santuário troca grupo ↔ reserva. Aliado caído não luta até o **HEAL** (que revive).
- **Relíquias**: 1 por unidade (Fallen incluído); humanos (Yoch incluído) 2. A reserva não ativa perks.
- **Crescimento**: absorção só melhora o Fallen (a oferta `YOCH +n` saiu). Aliado vivo no fim da luta
  conta a luta; a cada 2, +1 (65%) / +2 (20%) / +3 (15%) num atributo; aviso no canto do mapa.
- **Perfis táticos de IA aliada + trava global `NO KILL` (D-224 / D-225 / D-111):** tecla **C** no mapa (`Z` cicla o perfil, `N` alterna `NO KILL`) e comando **PARTY** do Fallen na batalha (`←/→` cicla entre `MANUAL`, `BALANCED`, `ATTACK`, `SPARE`, `HEAL`, `SUPPORT` e `DEFEND`; `Z` alterna `MANUAL ↔ último AUTO`; `N` alterna `NO KILL`; nunca gasta ato). Os perfis leem `intents` anunciados, priorizam o alvo focado pelo líder (`_leader_target`) e `es_vulnerable`, e usam `extra` PP/EN com reserva. Em **`SPARE`** (ou com `NO KILL` ligado), golpes do aliado têm piso de `1 HP` no inimigo (`BattleUnit.enemy_hp_floor = 1`), economizam recurso contra alvo `<= 5 HP` sem ES e, ao restar só inimigos a `1 HP`, auxiliam o jogador (cura/limpeza/buff/debuff não-letal/PRAY seguro) e encerram com **`REST`** guardando atos. Em `AUTO` não abre barra nem reage.
  - Provas: `tests/verify_d224_ally_ai.gd` e `tests/verify_d225_ally_ai_phase2.gd`.
- Batalha com 3 heróis: as 3 janelas dividem a largura das 2 ("3 estreitos"); a janela estreita
  mantém os 4 marcadores de ato e esconde o texto `ACT n/4`.
- Debug (auditoria 2026-11-26): `tools/debug_survival_soak.gd -- [lutas] [semente] [mapas]` joga
  lutas e ações de mapa aleatórias com um bot, captura erros de script por `Logger` e checa os
  invariantes do save; `tools/debug_survival_roundtrip.gd` faz as idas e voltas reais de cena
  (mapa → luta → mapa, oferta, luta-teste vencida e perdida).
- Prova: `tests/verify_survival_allies.gd` (2140 checks). Capturas: `tools/capture_survival_allies.gd`
  → `captures/allies/`. **O julgamento visual é do criador.**

As seções abaixo sobre a Yoch fixa no grupo (ofertas `YOCH +n`, 2 relíquias por aliado, ficha
HP 17/SP 45) descrevem a base anterior; onde divergem, vale este bloco.

## Anúbis e Escudo Mágico (D-193, criador 2026-11-29 — HUD do ES aguardando o criador)

- **Anpu (Anúbis)**: 15% por estrato (sorteio independente do Yoch); aviso `ANPU IS SOMEWHERE IN THIS
  STRATUM` (com os dois no estrato, um aviso depois do outro); figura = `Avatar Anubis.png` em cor
  normal; entra ao falar com ele e não volta a aparecer na run. Os recrutáveis (Yoch e demônios
  inclusive) agora também andam no mapa recortados, sem o quadrado do fundo do battler.
- **Ficha**: SP 150 — HP 36, EN 24, ES 48, ATK 6, MAK 12, DEF 7, MEF 10, AGI 7; cresce como os
  demais aliados (crescer EN soma o triplo no SP, porque o ES é 2× EN). Usa EN.
- **AK e DUAT (D-204):** o Anpu ganha `AK` e o botão `DUAT` (`Mut`, `Hetem Sek`, `Imiut`); as almas guardadas
  (máx. 4) ficam salvas com a run e o `Hetem Sek` também abre no mapa, pela linha `DUAT` do menu `C`. Ficha em
  `docs/COMBAT_SPEC.md` (D-204).
- **Nome e magias (D-202):** no jogo ele é **ANPU**. Habilidades: `WEAKEN`, `SEGER` e `MEKHAT` (`MEND`
  saiu; saves antigos migram). Regras em `docs/COMBAT_SPEC.md`, visual em
  `docs/ANIMAL_EGYPTIAN_VFX_STYLE.md` §10.
- **Inimigos**: o demônio ANUBIS saiu (34 demônios; o estrato 2 tem 6, com uma patrulha a mais para
  manter o número de encontros). Guardiões continuam os mesmos e o SP esperado por estrato não muda.
  Um ANUBIS já contratado num save antigo continua como aliado.
- **Guardiões** agora contam como chefe no código (teto do `Drain Claw`/`Vital Claws`, D-131).
- **ES** (regras completas em `docs/COMBAT_SPEC.md`): Anúbis, Guardiões e anjos.
- **HUD do ES** (`scripts/battle/es_hud.gd`, escolhido em `prototypes/es-hud/es_hud_vidro_v2.html`):
  escudo em pixels + número azul claro no cartão e sob a figura; `BROKEN` vermelho; quebra em pixels
  sobre o cartão inteiro (sem sair dele) e em volta da figura (sem tocar o Battle Log). No cartão
  estreito (3 heróis) a linha HP/EN/ES usa fonte menor.

## CONTINUE / NEW RUN e saves (D-207, criador 2026-11-30 — visual aguardando o criador)

`Survival` no título abre `scenes/survival/SurvivalSaves.tscn`
(`scripts/survival/survival_saves.gd`): `SURVIVAL` com `CONTINUE` / `NEW RUN` (sem nenhum save, o
`CONTINUE` fica apagado) e depois os **3 saves** (disposição B de
`prototypes/survival-saves/survival_saves.html`): lista `SAVE 1..3` e a ficha com personagem,
`STRATUM n/5`, `MACCA nM` e `CONTINUES n/m` (`EMPTY` no vazio). Setas ou mouse escolhem, Z/Enter/
clique confirma, X volta.

- `CONTINUE`: só os saves ocupados; abre o mapa.
- `NEW RUN`: qualquer save; num ocupado aparece `ERASE SAVE n? Press Z again. X cancels.` Depois vem a
  escolha de personagem; o save **só muda quando o personagem é confirmado** (X volta à lista).
- Dentro do jogo, `NEW RUN` e `DAILY` usam o save atual. Sem continues, só o save atual é apagado.
- Arquivos: save 1 = `user://exodus_survival_run.json` (a run que já existia), saves 2 e 3 =
  `exodus_survival_run_2.json` / `_3.json`. Arquivo ilegível aparece como `EMPTY`.
- O progresso entre runs (relíquias desbloqueadas, `OMEN`, `CODEX`, score) é um só.

Prova: `tests/verify_d170_saves.gd`. Capturas: `tools/capture_d170_saves.gd`.

## Personagem principal (D-205, criador 2026-11-29 — visual aguardando o criador)

Run nova (`NEW RUN` na tela de saves, no santuário ou na tela de run vencida) abre
`scenes/survival/SurvivalSelect.tscn` (`scripts/survival/survival_select.gd`): `SELECT CHARACTER`,
lista à esquerda e ficha à direita (disposição B de
`prototypes/survival-select/survival_character_select.html`; a ficha cresceu para caber o texto).
Setas ou mouse escolhem, Z/Enter/clique confirma, X volta para onde veio sem mexer na run salva.
Depois vem a mesma cutscene do Kazfiel. `DAILY` recomeça com o personagem da run. Os dois são
liberados desde o início. No estado, `hero` é `"fallen"` ou `"anpu"`; `fallen_hp`, `fallen_en`,
`gains`, `skills` e `fallen_relics` são sempre os do **principal** (saves antigos = Fallen).

**Run do Anpu:**

- Ficha dele (SP 150, ES), `WEAKEN`, `SEGER`, `MEKHAT`, `AK` e `DUAT`; **sem `ABSORB`**. As almas
  ficam em `hero_souls`. Cresce a cada 2 lutas terminadas de pé, como os aliados.
- Cair encerra a luta (`CONTINUE`, como o Fallen). `FLEE` e `PARTY` são do turno dele.
- O Yoch segue o SP dele. Inimigos comuns, guardiões, recrutas e contratados seguem a D-208
  (só o que ele cresceu desde o início); o elite tem o exato SP dele.
- Usar item tira 2 SP dele e do Fallen aliado.
- Eventos que mudam atributos e o `SECRET` do oracle valem para ele.
- Curandeiro: `Welcome.` (sem nome); a página do `ABSORB` vira "In battle, DUAT takes weakened
  souls: consume them to grow or raise them to fight."

**Fallen recrutável** (só nessa run): 15% por estrato, no lugar que o Anpu ocupa na outra run;
`FALLEN IS SOMEWHERE IN THIS STRATUM`, `FALLEN waits here. He will walk with you.`, `TAKE FALLEN`.
SP 88 (HP 26, EN 12, ATK 22, MAK 7, DEF 6, MEF 6, AGI 9), sem ES, 1 relíquia, **`ABSORB`** (os
ganhos e as habilidades entram na ficha dele ao fim da luta), cresce a cada 2 lutas, AUTO `BRUTE`
sem `ABSORB`. Figura: `Haunt Sanni Yaka.png`.

**`FIRST STRIKE` e `AMBUSH` não existem mais** (nas duas runs): a posição no mapa não dá ACT extra
a ninguém. A armadilha de emboscada, o `DREAD` e a maldição de posto não mudam.

Prova: `tests/verify_d168_hero.gd`. Capturas: `tools/capture_d168_hero.gd`.

## Primeira dungeon · Necrópole Saturnina (D-114)

O primeiro estrato começa no Pórtico dos Que Desistiram, junto ao santuário.
A dungeon reúne cinco zonas de 11 salas cada. A Ruptura é obrigatória para
chegar ao Sepulcro do Sétimo Peso, onde espera o guardião do Survival.
O santuário oferece `DESCEND` após a vitória. Os estratos 2 a 5 usam os
labirintos gerados pela semente.

O cenário usa pedra azul de chumbo, luz pendular e céu vermelho animado.
A câmera e o filtro Cartucho ocre + Fita de horror são os da exploração do
jogo. A maquete editável, a planta e os vídeos ficam na
[pasta de arte da Necrópole](../assets/generated/ambiente-e-interacoes/saturnina/percurso/refinamento_55/LEIA-ME.md).
Ao retomar um save compatível da planta antiga do estrato 1, a partida abre
no Pórtico com a economia e os inimigos já derrotados preservados.

## Mais aleatoriedade (D-143, criador 2026-11-28 — implementado; visual aguardando o criador)

Aprovados, linha por linha, em `docs/plans/2026-11-28-survival-aleatoriedade-D143.md`: escolha de
2 caminhos na descida, bênção/maldição por estrato, salas especiais (desafio, cofre, mímico,
armadilhas), Necrópole variável por semente, fase lunar, demônio tesouro, 4 eventos novos com
chances visíveis e mercador errante + reroll da loja. Regras em `scripts/survival/survival_fortune.gd`;
prova em `tests/verify_survival_fortune.gd`; capturas em `captures/survival_fortune/`
(`tools/capture_survival_fortune.gd`). Onde as seções abaixo divergem (3 eventos por estrato,
Necrópole idêntica em toda semente, DESCEND direto), vale a D-143.

## Embryoniac — D-235 (design confirmado; implementação pendente)

Boss Easter egg também presente na campanha. Chance autoral de 8% de aparecer no mapa. O evento não substitui as probabilidades existentes de surgimentos, guardiões, elites ou outros encontros do Survival. A unidade/instante do sorteio (mapa, geração, entrada ou outra), estratos elegíveis, frequência máxima, interação com o relógio D-188/D-227, persistência e recompensas estão pendentes; não converter os 8% em chance por passo, tick ou patrulha sem autorização.

Sua única magia própria é Paralala (8 EN / 4 ACT), com oito resultados aleatórios; fora dela somente defende e desvia. Ficha parcial: 88 EN, 88 ES. Ver [GDD §13.4](GDD.md#134-d-235--embryoniac-easter-egg--design-confirmado-implementação-pendente) e [COMBAT_SPEC.md, D-235](COMBAT_SPEC.md#d-235--embryoniac-e-paralala--design-confirmado-implementação-pendente). Não implica que o Survival integre a lore da campanha.

## Revisão do Estrato 1 (D-181, criador 2026-11-28 — Fase 1 implementada)

Decisões completas e pendências em `docs/plans/2026-11-28-fase1-D144.md`. Implementado nesta Fase 1:

- **Lua:** 8 iluminações distintas, ícone no **topo esquerdo da HUD**, **48 passos por fase** (ciclo
  de 384) e efeitos **somente em FULL e NEW**; as outras 6 fases são visuais.
- **Floater Eyes:** exclusivos do **Estrato 2** (a D-129 abaixo descreve a regra antiga, 1–5).
- **Automapa:** células vistas na tela entram como `seen` (cinza) sem pisar; `visited` (branco)
  continua marcando as pisadas. Saves antigos migram `seen` a partir de `visited`.
- **Baús:** mímicas **35%**, **+50% de baús** (21 na Necrópole, 11 nos labirintos) e **nenhum baú
  em intersecção** (grau ≥ 3). Nos mapas com salas, a D-186 substitui esta regra.

Ainda pendente de decisão/implementação nas fases seguintes: ghouls caçadores do VX com cura de
25%, paredes falsas, salas 2/3/4/6/8/10, locais fechados 3D de recompensa/armadilha, quest do
Peregrino no santuário e kits de 2–8 habilidades nos aliados.

## Waystones, transição e buffs em aliados (D-183, criador 2026-11-28 — implementado; visual aguardando o criador)

- **Waystones:** 1 **dentro do santuário** (sempre aceso; a lista dele não repete o destino
  "sanctuary") + 1 no **centro de cada zona**: Necrópole = zonas I–V (6 no total), labirintos =
  quadrantes NW/NE/SW/SE (5 no total). A célula é a livre alcançável mais próxima do centro.
- **Transição:** ao viajar, flash ciano + distorção radial na tela (`waystone_warp.gdshader`,
  0,75 s), sem travar o controle.
- **Buffs positivos em aliados:** BLEEDBUFF, HOWL, PRIMAL ROAR, ROCK BODY e STONE BODY, quando
  lançados pelo lado do jogador com aliado no grupo, perguntam o alvo (o próprio usuário incluso);
  o custo continua sendo do usuário. Sozinho, o alvo é o próprio usuário.

## HUD da lua — "Órbita" (D-184, criador 2026-11-28 — implementada; visual no jogo aprovado pelo criador em 2026-11-28)

Substitui o ícone da D-181: no topo esquerdo, as 8 fases em círculo, a atual grande no centro e um
trilho que enche até a próxima; abaixo, `<FASE> MOON`, `N STEPS LEFT` e, só em FULL (lua vermelha) e
NEW, `DEMONS GROW STRONGER` / `WEAKER`. A regra (48 passos por fase, NEW → FULL → NEW) não mudou.

## Qualidade de vida (D-185, 2026-11-28)

O criador delegou a escolha ao agente; o visual aguarda o julgamento dele.

**Mapa**
1. Cada passo é salvo; fechar a janela e o TITLE do santuário também salvam. O arquivo é gravado ao
   lado e trocado de nome, para uma queda não deixar o save pela metade.
2. HEAL com todos cheios não gasta a cura grátis nem Macca.
3. Antes de descer, o aviso lista baús fechados e a cura grátis sem uso (se alguém precisa).
4. Baú ou waystone na célula do jogador não é desenhado (tapava a vista). Ao abrir um baú estando em
   cima, ele aparece um tile à frente com a tampa aberta até o próximo passo ou giro; de frente para
   uma parede, a vista gira antes para um lado aberto.
5. Item e cura de campo já miram quem mais precisa.
6. Segurar uma seta repete nos menus e no mapa completo.
7. O painel mostra `(N UNEQUIPPED)` quando há relíquia parada que ainda cabe em alguém do grupo.
8. Depois de usar item ou cura, o alvo continua aberto só enquanto outra dose inteira couber nele:
   insistir no Z não desperdiça nem pula para outra pessoa.
9. Com o guardião caído e as escadas já vistas, o painel mostra direção e distância; o aviso encurta
   quando não cabe na linha.
10. O menu C reabre na aba e nas linhas onde foi fechado.

**Combate** (vale para qualquer batalha; FLEE só existe no Survival)
1. `R` com a fila vazia repõe a primeira fila do turno anterior do herói (ATTACK, skills, rezas com
   o +1 PP, ITEM, REST, PASS). Ela espera o EXEC (cursor já nele); o item é escolhido na hora. A
   reza passa pelas regras do submenu PRAY. Um turno que começou com FLEE não é repetível.
2. O submenu de skills abre na última skill escolhida pelo herói.
3. Com o cursor em ABSORB ou FLEE, o log mostra a chance.
4. `L` abre o histórico do Battle Log (setas rolam; `L` ou `X` fecham).
5. Segurar `Shift` acelera 2,5× animações e pausas de resultado; nunca barras de tempo, aperto do
   ABSORB, contra-ataque, escolhas ou a cena de morte.

As teclas de combate aparecem em ESC → CONTROLS.

## Mapa quadriculado (D-187, criador 2026-11-28 — visual aguardando o criador)

O mapa completo (M) mostra cada tile em grade, como o automapa. Os tiles do santuário (a zona onde
nenhum demônio entra, 5x3 em volta da entrada) ficam esverdeados no mapa completo e no automapa,
mais fortes os pisados. O criador escolheu o verde só na zona segura, não na sala inteira. Salas concluídas em azul não existem ainda: dependem da cura por sala.

## Objetos só em salas (D-186, criador 2026-11-28 — mapas com salas; visual aguardando o criador)

Nenhum objeto interagível fica no caminho de corredor ou intersecção: tem de haver espaço para
contorná-lo, no meio da sala ou ao lado de uma parede. Nas palavras do criador: “com 3x3 eu quero
dizer que tenha espaço para rodear o objeto por completo, todos blocos diagonais vertical e
horizontais livres, como por exemplo no meio da sala ou ao lado de uma parede”.

- Como está aplicado: no meio, as 8 casas em volta são livres; na parede, a parede cobre 3 casas e
  as 5 do lado de dentro são livres. Cada objeto tem um 3x3 sem sobreposição com outro.
- Leitura aplicada pelo agente, aguardando o criador: quinas (duas paredes) não valem; armadilhas
  não entram no 3x3 de ninguém; inimigos não contam como objeto.
- Vale para baús, waystones, escada de descida, eventos, sala especial, mercador, peregrino,
  recrutáveis e Yoch, na Necrópole (estrato 1) e no Santuário do Outro (estrato 2 das runs novas).
  O santuário (zona segura) fica de fora.
- **Pendente:** os labirintos gerados (estratos 3 a 5 e o 2 das runs antigas) só têm corredores de
  1 casa; ficaram sem mudança até o criador decidir.
- Uma run em andamento passa a ver os objetos nos lugares novos; o que já foi aberto, ativado ou
  feito continua feito.

## Gêmeos do Santuário: tamanho na batalha (correção 2026-11-30 — visual aguardando o criador)

Zaphkiel e Tzaphkiel aparecem a **1,5×** (antes o código procurava o nome deles e o aumento nunca valia na
luta). Com esse tamanho, o indicador de SP, o `!` e os textos de ganho/custo das magias do Anpu param logo
abaixo da fila de turnos.

## Inimigos surgem no tempo (D-188, criador 2026-11-29 — visual aguardando o criador)

- Ao entrar no estrato só o **guardião** está lá. **A cada 18 segundos** de exploração (**8** na lua
  FULL) surge um inimigo novo num lugar aleatório do mundo, fora do santuário e de casas ocupadas.
- Espécie (demônios do estrato, menos o guardião, ou o grupo de humanos) e lugar saem da semente e
  da ordem do surgimento; os surgidos, a contagem e o relógio ficam no save, por estrato.
- Leitura aplicada pelo agente, a confirmar: o relógio para em menus, conversas, mapa completo e
  combate; não há limite de inimigos.
- Em aberto: o QUIET PATH prometia 30% menos demônios cortando as patrulhas iniciais, que não
  existem mais. Onde as seções abaixo falam em encontros já posicionados, vale a D-188.
- Run em andamento: as patrulhas antigas saem do mapa; o que foi derrotado continua derrotado.
- Prova: `tests/verify_d151_spawn.gd`; telas em `captures/d151/` (`tools/capture_d151.gd`).

## Ghouls caçadores da Necrópole (D-189, criador 2026-11-29 — visual aguardando o criador)

Só no estrato 1. Todas as linhas abaixo foram decididas pelo criador.

- Um ghoul a cada 18 s de exploração (8 na lua FULL), junto com o inimigo comum; sem limite.
- Haunt Ghoul ou Undead Zombie (pela semente), silhueta azul escura; só ataque comum; ficha 40%
  menor que a de um demônio comum.
- No mapa anda 1 casa a cada 2 passos do jogador, até o alvo mais próximo a pé (jogador ou inimigo
  surgido), em qualquer distância.
- Alcançando um inimigo, o inimigo para de caçar o jogador e os dois brigam: ondas no automapa e no
  mapa completo (sem som); 4 s depois o ghoul morre.
- Tocar um dos dois antes disso abre a luta com os dois. O ghoul ataca os dois lados; o inimigo,
  com 50% do HP ou menos, passa a procurá-lo.
- A morte do ghoul cura 25% do HP e do EN máximos **só de quem o derrotou** (herói ou inimigo).
- Só pode ser absorvido (dá atributos/SP, nenhuma habilidade); nunca entra na equipe.

Leitura aplicada pelo agente, a confirmar:
- "Demônio comum" = média dos demônios do estrato 1 fora o guardião; não rende Macca nem CODEX.
- Na luta dupla entra só o inimigo tocado (sem escoltas) e o ghoul; acima de 50% o inimigo pode
  escolher o ghoul só pela regra normal de alvo dele.
- Queimadura que mata o ghoul conta para quem deu o último golpe direto; absorver conta como derrotar.
- "Encostar" = casas vizinhas; o relógio da briga para em menus, mapa completo e combate.
- O guardião não é caçado. No automapa a onda aparece quando a briga está dentro da janela dele.
- Cores: silhueta e marcador azul-escuros com contorno azul claro.

Prova: `tests/verify_d152_ghouls.gd`; telas em `captures/d152/` (`tools/capture_d152.gd`).

## Postos da Necrópole (D-194, criador 2026-11-29 — visual aguardando o criador)

Os 17 túmulos de dois pilares e vão escuro da maquete (7 na zona I, vistos por fora; 10 na zona IV,
com o vão em que se entra). Detalha o item 8 da D-181.

- **Z de frente.** Cada posto só uma vez por run.
- 50% recompensa, em partes iguais: curar 20 HP e 20 EN de todos de pé; 50M; uma relíquia.
- 50% armadilha, em partes iguais: um demônio comum ataca na hora; os inimigos agem primeiro na
  próxima luta; 10% do HP máximo de todos de dano.
- Aparecem no automapa e no mapa completo depois de vistos (arco; usado: marca da D-216).
- Leitura aplicada pelo agente, a confirmar: aliado caído não é curado; o dano não derruba; sem
  relíquia disponível vem Macca; a casa do vão e a da frente ficam sem baú, evento ou recrutável;
  nomes em jogo "TOMB".
- Prova: `tests/verify_d157_posts.gd`; telas em `captures/d157/` (`tools/capture_d157.gd`).

## NPCs sempre de figura inteira (D-195, regra permanente do criador)

- **Nunca** usar busto, meio-corpo ou só a cabeça: todo NPC aparece com a figura inteira. Abra a
  imagem e confira antes de usar.
- NPC humano que não é inimigo parece cultista ou ser antigo: `SurvivalData.CULTIST_FILES` (as 24
  figuras que o criador escolheu), sorteadas pela semente. O curandeiro já usa uma delas.
- O FROST MERCHANT usa o Jack Frost de corpo inteiro.
- Figura nova precisa entrar nas listas conferidas, senão `tests/verify_d158_npcs.gd` falha.
- Leitura aplicada pelo agente, a confirmar: espíritos, a criatura do altar, o sarcófago, o Yoch,
  o Anúbis e os demônios não são "humanos" e continuam com as próprias figuras; aliado já salvo
  numa run antiga mantém a figura com que entrou.

## Paredes falsas da Necrópole (D-190, criador 2026-11-29 — visual aguardando o criador)

- 3 por run. Por sorteio, cada uma é um **nicho** encostado na parede de uma sala, com um **baú
  dourado**, ou um bloco numa passagem que, aberto, vira **atalho**.
- Revelam-se: batendo **3 vezes**; pela **luz pendular** quando passa nela com o jogador a até 3
  casas; ou pelo **NPC de pista** dela, se o jogador já passou ao lado. Revelada, aparece rachada e
  nos mapas; **Z** de frente abre.
- A **luz pendular** existe agora em **todas as 55 salas**.
- 3 NPCs de pista (STRANGER), um por parede, cada um marca só a sua.
- Leitura aplicada pelo agente, a confirmar: as batidas se somam entre visitas; “a até 3 casas” =
  soma das distâncias na grade; a marca do NPC já revela; “passar” = pisar numa das 8 casas em
  volta; as 3 ficam em salas diferentes, ao alcance de um pêndulo; um atalho poupa 20 passos ou mais;
  metade das paredes é nicho, metade atalho; falas e rachadura laranja são provisórias.
- Prova: `tests/verify_d153_walls.gd`; telas em `captures/d153/` (`tools/capture_d153.gd`).

## Confessionário (D-196, criador 2026-11-29 — visual aguardando o criador)

- Um **confessor** por zona da Necrópole (5 por run), em sala; cada um atende **uma vez**. Figura
  nº 55 da lista de cultistas.
- Três falas e a escolha: **+1** num de 3 atributos sorteados entre os 7. A perda de **1** em outro é
  sorteada e **avisada antes**. Vale pela run.
- Leitura aplicada pelo agente, a confirmar: afeta o Fallen; a perda sai dos 4 atributos não
  oferecidos; quem atendeu vai embora; sair sem escolher não gasta; nome e falas são provisórios.
- Prova: `tests/verify_d159_confession.gd`; telas em `captures/d159/` (`tools/capture_d159.gd`).

## Sino do Sétimo Peso (D-197, criador 2026-11-29 — visual aguardando o criador)

- Um sino por zona da Necrópole, em sala. Z de frente (ou em cima) começa a tocar.
- **3 batidas** seguidas na barra de ritmo, contando **só o centro**; errando, recomeça na hora.
- Acertando, **a zona inteira** (salas e passagens) é desenhada no mapa; o sino fica mudo.
- Leitura aplicada pelo agente, a confirmar: a barra usa a velocidade e a faixa padrão da batalha
  (sem o AGI do Fallen); deixar o marcador passar conta como erro; X larga o sino sem gastar; o
  relógio dos inimigos para enquanto toca; o modelo do sino é provisório.
- Prova: `tests/verify_d160_bell.gd`; telas em `captures/d160/` (`tools/capture_d160.gd`).

## Caderno, Espelho, Sarcófagos e Sacerdote (D-198 a D-201, criador 2026-11-29 — visual aguardando o criador)

As decisões de cada sala estão no índice (`docs/DECISIONS.md`).

- **Caderno do Peregrino:** o OLD PILGRIM do santuário diz a ordem uma vez; os 4 glifos (círculo,
  triângulo, quadrado, cruz) ficam em paredes de 4 zonas; Z de frente examina.
- **Espelho de Cinzas:** responder “I” ou “YOU” troca 1 ponto entre ATK e outro atributo.
- Os 16 sarcófagos usam o sarcófago **com tampa** da maquete da Necrópole (criador 2026-11-29).
  Leitura aplicada pelo agente, a confirmar: comprimento 2,82 unidades da maquete (0,71 casa).
- **Sarcófagos Sussurrantes:** Z acorda o conjunto; a luz vai primeiro ao verdadeiro; 5 s para
  escolher com Z.
- **Sacerdote Silencioso:** na lua nova ou após 100 passos sem lutar; ensina uma reza ou entrega o
  PAPYRUS OF X, usado na aba de itens do menu C.

Leitura aplicada pelo agente, a confirmar: nomes e falas em inglês (“Papiro de X” virou PAPYRUS OF X
pela regra do texto em inglês); sem relíquia disponível vem 50M; o atributo do espelho só é mostrado
depois; a luz percorre os 8 em 0,55 s cada; a tentativa do conjunto é gasta ao começar; o elite é um
demônio comum do estrato com o reforço de elite; aliado aprende até o máximo de 8 habilidades; o
papiro não é usado em batalha; glifos e sarcófagos não têm marcador no mapa.

Prova: `tests/verify_d161_rooms.gd`; telas em `captures/d161/` (`tools/capture_d161.gd`).

## Peças das salas pela maquete (D-203, criador 2026-11-29 — visual aguardando o criador)

O criador mandou seguir o documento da [Necrópole](NECROPOLE_SATURNINA.md). Sarcófago, sino, lápides
e parede falsa saem dos geradores da própria maquete, em
`assets/generated/survival/props_source/pecas_maquete.py`, todos abaixo de 2000 triângulos
(limite do criador): sarcófago do percurso, com tampa; sino rachado da câmara V-G; estela fendida
da câmara I-C com o símbolo em dourado morto aplicado sobre a face; bloco de rocha sedimentar que, revelado,
mostra uma fenda como a da Ruptura.

Leituras aplicadas pelo agente, a confirmar:
- o sino fica no tamanho da maquete (passa um pouco da casa) e sem o altar que o acompanha;
- o símbolo e o interior da fenda têm brilho próprio para serem lidos no escuro.

## Terceira dungeon · The Gilded Maw (D-212 a D-215, implementada; visual aguardando o criador)

- **Mapa autoral:** grade 41×197, cinco zonas, 10 salas 5×5 por zona e 50 salas no total. Cada zona contém seis salas da espinha principal e dois circuitos laterais de duas salas; todos os circuitos retornam ao eixo. A entrada fica em I-P1 e a arena em V-P6.
- **Compatibilidade:** runs modernas usam o mapa autoral no Estrato 3; saves legados continuam no labirinto gerado antigo. O marcador já existente do conteúdo autoral seleciona o Santuário no Estrato 2 e a Boca Dourada no 3.
- **Economia exclusiva:** baús comuns têm 25% de Mimic. Acumuladores recebem 0% / 10% / 20% / 30% em ATK, MAK, DEF e MEF conforme o grupo carrega 0–99 / 100–249 / 250–499 / 500+ Macca. Ladrões retiram 10% do saldo atual por turno, com mínimo possível de 5 e máximo de 40; o valor acumulado volta se o ladrão for derrotado e desaparece se ele fugir após o terceiro turno.
- **Visual:** o arquivo `The_Gilded_Maw_Monuments.blend` reúne três variações de cada família do briefing: lingotes suspensos, fontes ascendentes com reservatórios invertidos, ondas monetárias, fechaduras concêntricas e mandíbula com dentes-cofre. A Zona III também tem um horizonte de ondas e torres soterradas em malha. Os corredores são cobertos. A D-247 retira a cúpula ondulada da Boca Dourada e adota o fundo existente mostrado na opção B. Pilares fendidos iluminam o piso com ouro, cobre e prata. O filtro misto e a altura fixa do retrato 2D são preservados. As fechaduras e fontes dos modelos são cenográficas nesta revisão.
- **Catedral das Fechaduras:** a D-243 aplica às paredes da Zona IV o material de pedra escura usado no teto, conforme a opção B do comparativo em primeira pessoa.
- **Limite de arte:** cada malha do cenário jogável respeita o teto de 3.000 vértices. O teste de cena valida o orçamento por malha.
- **Guardião:** Ophaniel permanece planejado, mas sua arte e mecânicas não foram inventadas; o briefing exige autorização específica para alterá-las. A dungeon usa temporariamente a seleção atual de guardião do Survival.

Testes: `verify_survival_gilded_maw.gd` valida planta, salas, conectividade, integração moderna/legada, Mimics e limites econômicos. `verify_survival_gilded_maw_world.gd` instancia a cena real e verifica as malhas, a iluminação por sala, o orçamento de vértices e o fallback legado.

## Marca de "já usado" nos mapas (D-216, criador 2026-11-30 — visual aprovado pelo criador)

- Vale no automapa e no mapa completo, para todos os locais interagíveis: ícone **45% mais escuro** +
  **✓ verde** (o ✓ não escurece). Substitui o "cinza quando usado" da D-194 e do sino.
- Baú aberto, túmulo, sino, pedra-guia ativada, sala especial concluída, parede falsa aberta, NPCs
  resolvidos, sarcófagos e marcas de parede.
- Parede falsa aberta e NPCs resolvidos continuam no mapa.
- Ícones novos, na cor osso do túmulo: **caixão de seis lados** (um em cada sarcófago; acionar um marca o
  conjunto) e **olho** (marcas de parede do caderno). Aparecem depois de vistos.
- Escadas, curandeiro e NPCs de pista: marca depois da primeira interação (`map_touched` no save).
- Leitura aplicada pelo agente, a confirmar: um ícone por sarcófago; as escadas marcam mesmo com `LEAVE`;
  evento ou recrutável aberto e não resolvido fica sem marca; pedra-guia ativada segue ciano; interações
  com reutilizáveis e companheiros recrutados antes desta mudança não ganham marca.
- Prova: `tests/verify_used_marks.gd`; telas em `captures/used_marks/` (`tools/capture_used_marks.gd`).

## Roguelike (2026-11-25, D-066 a D-076)

Plano e referências (Slay the Spire, Hades, Darkest Dungeon, SMT/Persona, Inscryption,
Balatro, Risk of Rain, FTL): `docs/plans/2026-11-25-survival-roguelike.md`.

- **5 estratos** (`survival_strata.gd`): os 35 demônios ordenados por tier/SP em grupos de 7.
  Runs modernas usam Estrato 1 = Necrópole Saturnina, Estrato 2 = Santuário do Outro,
  Estrato 3 = The Gilded Maw e Estratos 4–5 gerados pela semente; saves legados preservam
  os mapas gerados anteriores. O **GUARDIÃO**
  (o mais forte do grupo) espera na célula mais funda, não persegue, tem moldura dourada no
  automapa, HP ×1,5 e 2 escoltas. Derrotá-lo libera `DESCEND`; o 5º encerra a run.
  Guardiões: SUCCUBUS, INCUBUS, LAKSHMI, PAZUZU, BEELZEBUB.
- **Intenções**: cada inimigo rola o temperamento (BRUTE, CASTER, SUPPORT, HUNTER,
  TRICKSTER) e a 1ª ação da rodada, que é a ação executada. D-119: o cartão sob a arte e o texto
  do temperamento não são mais desenhados.
- **Elites** com afixo real (BRUTAL, SWIFT, STONE, BURNING, VAMPIRIC) e 1 relíquia de saque;
  guardião: Macca ×2 e escolha de 1 entre 3 relíquias.
- **Absorção** com raridade COMMON/RARE/EPIC (sobe por estrato e com HP < 35%), herança do
  atributo forte do demônio, HP/EN máximos e ofertas `YOCH +n` (a Yoch cresce na run).
- **Santuário**: `HEAL` grátis 1× por estrato (depois 15×estrato M), `SHOP` (BEAD, CHAKRA +
  2 de MEDICINE/SOMA/BLAST STONE + 1 relíquia; +15% por estrato), `RELICS`, `DESCEND`,
  `OMEN` (só antes da 1ª luta), `NEW RUN`, `DAILY`, `TITLE`, `LEAVE`.
- **Relíquias**: começa com 1; 23 no total (12 de atributo + 11 de efeito), 2 por aliado,
  7 pactos por pares no mesmo aliado.
- **Eventos**: 3 por estrato — BLOOD ALTAR, WANDERING SPIRIT, HOODED ORACLE, FROST MERCHANT.
- **Meta**: OMEN 0–5 desbloqueado por vitória, CODEX dos demônios derrotados, score novo.

Capturas desta rodada (`tools/capture_survival_roguelike.gd`, janela real):
`captures/survrl_01_*` a `survrl_23_*` e `captures/survrl_contact_sheet.png` — estrato 1
e 2, barra com OMEN/HEAL pago/DESCEND, loja, relíquias com pacto, os 4 eventos, guardião
no automapa, escolha de relíquia do guardião, fim de run, batalhas com intenções (guardião
+2 escoltas, elite, 2 inimigos), painel de absorção com raridade e 4 opções, CONTINUE e
SURVIVAL OVER. Inspecionadas pelo agente; **o julgamento visual é do criador**.

As seções abaixo descrevem a base anterior; onde divergem, vale o bloco acima.

## Como funciona

- **Overworld exclusivo** (`scenes/survival/SurvivalWorld.tscn`, script
  `scripts/survival/survival_world.gd`): labirinto 25×21 com santuário central
  (zona segura, x 10..14 / y 9..11) e quatro alas. Começo em (12,10) olhando
  para o norte, de frente para o atendente.
- **34 demônios SMT** (D-193) (`scripts/survival/survival_data.gd`) espalhados pelo mapa.
  Cada um tem sprite real de `assets/graphics/battlers/`, 7 atributos próprios,
  2–3 habilidades placeholder distintas (`SkillBook.DEFS`, sem mexer no
  `KIND_SKILLS` da campanha), e recompensa em Macca (25–95M).
  No corredor aparece só a **silhueta escura com contorno vermelho**, extraída
  do battler por `tools/generate_survival_silhouettes.py`; a arte colorada fica
  só na batalha.
- **Combate com 1 a 3 demônios**: `SurvivalData.encounter_for(id)` escala o
  encontrado por tier — tier 1/2 luta individual, tier 3/4 traz 1 reforço,
  tier 5 traz 2. O demônio tocado no mapa sempre lidera; todos os derrotados
  saem do mapa e rendem Macca.
- **Perseguição**: demônios a até 6 tiles avançam um tile por passo do jogador
  (eixo maior primeiro) e nunca entram no santuário. Contato inicia a batalha.
- **Curandeiro + Vendedor** são o mesmo NPC (`SANCTUARY KEEPER`, sprite SMT
  `P99_メシア01.png`) com uma barra de opções única: `HEAL` restaura HP/EN de todo o grupo (grátis 1× por estrato, D-068); `BEAD +20HP (20M)` e `CHAKRA +10EN (20M)` compram
  itens; `NEW RUN` (pede um segundo Z; X cancela) abre a escolha de personagem e zera a run (D-205);
  `TITLE` volta ao menu e salva a run; `LEAVE` fecha. Setas/Left-Right
  selecionam, Z confirma, X sai/cancela.
- **Navegação**: o painel `SURVIVAL` mostra `DEMONS n/34` e `NEXT: D n`, a
  direção (N/E/S/W) e a distância até o demônio vivo mais próximo.
- **Itens na batalha**: o comando `ITEM` abre o submenu com o que está na bolsa
  (some quando vazia). BEAD cura 20 HP; CHAKRA devolve 10 EN (ou 2 PP para
  Yoch). Item em alvo já cheio é **recusado sem gastar item nem ato**.
- **3 continues**: se o Fallen cai, aparece `CONTINUE? (n/3 LEFT)`. Z gasta 1
  continue, restaura HP/EN completo e **mantém todos os status** (nunca chama
  `ProgressStore.halve_gains()` nem `add_deaths()`); a mesma luta continua.
  X/Esc encerra a run e apaga o save. Com 0 restantes, `SURVIVAL OVER`.
- **Fim de run**: ao derrotar o guardião do estrato 5 aparece `SURVIVAL CLEARED`
  com Macca, continues, OMEN, score e CODEX; Z reinicia, X volta ao título (D-066).
- **ABSORB (D-104)**: o mesmo comando da batalha principal — ação imediata do turno do
  Fallen, **2 ACT**, não entra na fila e resolve na hora; nunca aparece como reação. Com
  menos de 2 atos livres a linha fica apagada e recusa.
- **Absorção roguelike** (`scripts/survival/survival_absorb.gd`): a cada absorção
  bem-sucedida aparecem **3 opções na barra de comandos**. **30%** das rolagens
  trazem uma **habilidade nova ainda não obtida** (do demônio ou do pool de 27),
  ocupando o lugar de uma das opções; as demais são atributos aleatórios de
  **+1 a +4 pontos**. A escolha é gravada na run na hora (gains/skills), nunca
  no `ProgressStore`. Cada run tem uma **semente** persistida, então a mesma
  semente reproduz as mesmas ofertas — base para seeds diários/determinismo.
- **Relíquias antigas** (`survival_relics.gd`): 12 relíquias com nomes hebraicos
  e efeitos de atributo, **no máximo 2 por aliado**. `RELICS` na barra do
  santuário abre o painel: ←/→ escolhe, Z equipa no Fallen, X equipa na Yoch,
  Esc fecha. A relíquia é única e muda de aliado. A run começa com 1 inicial
  (D-073); 6 de atributo desbloqueiam por score e 11 de efeito caem na run.
- **Identificação** (removida, D-120): toda habilidade aparece com o nome e a
  descrição reais desde que é aprendida; não é preciso usá-la antes.
- **Seed diário / posições**: `DAILY SEED` reinicia a run com a semente
  `AAAAMMDD`; as posições dos 35 demônios são embaralhadas pela semente
  (células válidas, conectadas, fora do santuário). O seed aparece no HUD.
- **Elites** (~20% determinístico por semente + id): demônio com nome
  `ELITE ... [AFIXO]`, status maiores e **Macca em dobro**.
- **Risco/recompensa**: absorver com menos de 35% de HP sobe a raridade das
  ofertas um nível (D-071; antes garantia +4).
- **Mash da absorção (D-103, criador 2026-11-25)**: igual à campanha — os apertos
  só contam; o resultado (2 SP por aperto, até 10 apertos, e **um único sorteio**
  com o RNG da run) é aplicado uma vez quando acabam os 2 s ou no 10º aperto, o
  que vier primeiro. Só depois de uma absorção bem-sucedida aparecem as 3 opções.
- **Meta-progresso** (`survival_meta.gd`): score = derrotados×100 + Macca +
  continues×50, salvo em `user://exodus_survival_meta.json`, separado da run;
  melhor score e relíquias desbloqueadas aparecem na tela de clear.
- **Persistência da run**: `SurvivalState` salva no save em uso (D-207: 3 saves; o 1º é
  `user://exodus_survival_run.json`) a cada mudança. Entrar pelo título leva à tela de saves; `NEW RUN`
  no santuário passa pela escolha de personagem e começa do zero (D-205).

## Isolamento

O estado da run (`Engine` meta `exodus_survival_state` + arquivo JSON) guarda
HP/EN/PP, ganhos e habilidades da run, Macca, bolsa, continues, derrotados,
posição e demônios restantes. O carregador valida tipos, intervalos, célula
válida no labirinto e IDs de demônios/habilidades; JSON corrompido é recusado e
a run começa do zero. `SurvivalBattle` usa `persist_progress = false`
e `apply_saved_gains = false`: absorções, rezas e mortes do survival **nunca**
escrevem no `ProgressStore` da campanha. Tests comparam gains/deaths antes e
depois de cada evento para garantir isso.

## Escala de dano

**D-101 (SP parecido).** O dano soma um sorteio de até a diferença de SP e o SP é a soma dos
sete atributos, então a ficha antiga (Fallen HP 140 / EN 32, SP 205, contra inimigos de SP 59 a
139) o tornava invencível. Agora o Fallen começa com a média do estrato 1 (HP 26, EN 12, ATK 7,
MAK 7, DEF 6, MEF 6, AGI 9; SP 73) e a Yoch com HP 17, ATK 8, DEF 6, AGI 8 (sem EN, SP 45). Ao
começar cada batalha, cada inimigo recebe (ou perde) a diferença entre o SP atual do Fallen e o SP
esperado no estrato (`SurvivalStrata.par_sp`), repartida pelos atributos (`SurvivalData.follow_hero`),
antes de guardião, elite e OMEN.

**D-208 (criador 2026-11-30) — SP dos inimigos.** Na run do **Anpu** o "SP do principal" dessa conta é
o esperado do estrato mais só o que ele cresceu desde os 150 do início (`SurvivalData.foe_reference_sp`):
o comum fica perto da ficha da tabela; o guardião usa o mesmo e depois ganha o bônus e o ES; recrutas do
mapa e contratados do santuário também. A run do Fallen continua como na D-101. Nas **duas** runs o
**elite** (mímico e sarcófago inclusos; nunca o tesouro) entra com o **exato SP do personagem principal**,
repartido na proporção da ficha dele (`SurvivalData.match_sp`). Prova: `tests/verify_d171_foes.gd`.

Simulação de 5 estratos com absorções reais (poder básico 10):
antes da D-108, quem sempre pegava a maior oferta matava em 3 a 6 golpes e aguentava 3 a 8, com até
8% dos golpes inimigos dando 0 (e até 83% dos golpes do Fallen contra os inimigos de mais SP/DEF).

**D-108 (desvantagem de SP não tira dano; variação fixa ±10%, jogo todo).** O criador mandou tirar
o "nunca causar dano a inimigos com alta defesa". Agora só a vantagem de SP soma `1d(ΔSP)` e a
variação é sempre ±10%. Mesma simulação: quem pega a maior oferta mata em 2,5 / 3,9 / 5,4 / 6,0 /
8,1 golpes (estratos 1 a 5) e aguenta 2,2 / 3,2 / 4,7 / 5,5 / 6,2; quem escolhe ao acaso mata em
1,8 a 2,4 e aguenta 2,0 a 2,5. **0% de golpes de 0** nos dois sentidos, contra os 35 inimigos com
guardião, elite e OMEN 0 e 5 (`verify_survival_balance.gd`; medição por inimigo em
`tools/measure_zero_damage.gd`).
`BEAD`, `MEDICINE` e `CHAKRA` seguem nos valores antigos (pendente). O ataque básico usa
`basic_power = 10` neste modo (8 na campanha, D-057), na mesma ordem das habilidades placeholder (4–13).

## Habilidades (D-106)

As 27 habilidades do pool têm cada uma um efeito próprio; os estados duram rodadas, acabam com a
batalha e não entram no save. Tabela completa e valores em `docs/plans/2026-11-25-survival-skills-rework.md`
e em `SkillBook.DEFS` (campo `fx`); regras em `scripts/core/skill_fx.gd`. LUNGE, BLEEDBUFF,
HEAT WAVE, ENERGY EAT e as rezas da Yoch não mudaram. `tests/verify_skill_fx.gd` prova os 27 efeitos.

## Humanos (D-107)

Cada estrato tem 1 grupo só de humanos (3), que aparece no mapa e na batalha com a própria arte colorida e sem
sombra no chão (só mazikim são silhuetas), usando modelos de NPC humano do jogo (P15, P10 e P19), e luta sem demônios. Humanos rezam com PP (sem EN): PRAY (+1 PP), SANVERIM (2 PP, cegueira),
NECHAMAH (1 PP, 5 HP por round por 3 rounds) e CHEREV (3 PP, 10 + MAK − MEF em todos os heróis).
Não podem ser absorvidos e não entram no CODEX. Regras em `SkillBook.DEFS`, `SkillFx` e
`SurvivalData.human_defs`; prova em `tests/verify_human_groups.gd`.

## Floater Eyes (D-129, criador 2026-11-27)

Inimigos de suporte da dungeon que voam junto de humanos ou Maziks (35% dos encontros normais, determinístico pela semente; Guardiões ficam de fora) e entram como aliados deles na batalha:

- **Formação:** 1 ou 2 olhos (50/50) acompanhando **exatamente 1 único humano ou 1 único Mazik** — impede a formação de duplas ou trios de humanos e Maziks nessa situação.
- **Visual:** sprite 2D em silhueta completamente verde (`assets/generated/survival/floater_eye.png`, gerado por `tools/generate_floater_eye_sprite.py`), flutuando ao lado do aliado no corredor 3D e na batalha sobre o palco 3D real da Necrópole Saturnina no Estrato 1 (sem nomes inimigos sobre sprites, na faixa de turno ou no cabeçalho de SP, e sem intenções/temperamentos desenhados abaixo deles).
- **Atributos base (Estrato 1):** `HP 8`, `EN 24`, `ATK 2`, `MAK 4`, `DEF 3`, `MEF 3`, `AGI 10` (`SP 54`; escala leve por estrato `+1 HP / +4 EN` para manter baixa durabilidade e EN alta).
- **5 magias novas de buff (exclusivas no humano ou Mazik acompanhado, nunca em Floater Eyes, duração 1 rodada cheia):**
  - `VERDANT MIGHT` (`1 ACT / 5 EN`): `+1` estágio de `ATK` e `MAK` (`+25%` cada).
  - `VERDANT SHELL` (`1 ACT / 5 EN`): `+1` estágio de `DEF` e `MEF` (`+25%` cada).
  - `KEEN GAZE` (`1 ACT / 3 EN`): `+4 AGI` via `effective_agi()` (sem mutar `stats.agi`/`sp_base()`) e próximo ataque com `HIGH SPEED` (D-124).
  - `ETHER LINK` (`2 ACT / 6 EN`): `+6 SP` temporários.
  - `AEGIS IRIS` (`1 ACT / 5 EN`): escudo de imunidade a status por 1 rodada cheia (não-reza, sem glifos hebraicos).
- **Sem EN / órfão:** sem EN suficiente com aliado principal vivo, executa `REST` (D-038: `0 ACT`, `+2 EN` fixos, encerra participação na rodada). Se o humano ou Mazik principal morrer, os Floater Eyes órfãos **fogem automaticamente** (`FLEE`, sem conceder Macca). Nunca contra-atacam.
- **Absorção e economia:** absorvível pelo Fallen (herda `max_en` e pode ensinar os 5 buffs novos), rende `10M` quando derrotado (sem entrar em `defeated`/`CODEX`), e nunca aparece em oferta de recrutamento ou loja.
- **Verificação:** `tests/verify_floater_eyes.gd` (2631 checks) e capturas em `captures/floater_eyes/` (`tools/capture_floater_eyes.gd`). **Aprovação visual pertence ao autor.**

## Verificação

- `verify_survival_strata.gd` — 15827 checks (estratos, guardiões, 800 labirintos
  gerados com BFS, layout, temperamentos, afixos, raridade/herança/Yoch, relíquias e
  pactos, cura paga, descida, preços, OMEN, meta, migração v1→v2 e saves inválidos).
- `verify_survival_run.gd` — 107 checks com cenas reais (guardião e escoltas, intenção
  executada, temperamentos, relíquias de batalha, BLAST/SOMA/MEDICINE, saque de elite e
  guardião, estrato gerado, loja, 4 eventos, DESCEND, OMEN, escolha da relíquia, clear).
- `verify_survival_data.gd` — 629 checks (35 demônios/sprites/células, 15 novas
  skills, encounters 1/2/3, save JSON, isolamento).
- `verify_survival_world.gd` — 30 checks (mapa, 35 silhuetas, barra com 8
  opções, compras, cura, perseguição, zona segura, `NEXT` , tela de clear).
- `verify_survival_battle.gd` — 36 checks (1 oponente, itens, 3 continues,
  vitória/Macca, game over, isolamento).
- `verify_survival_roguelike.gd` — 819 checks (relíquias, hebraico, 5-seed
  shuffle com BFS, elites ~20%, risco/recompensa, score/unlocks e skill 4 marcas).
- `verify_survival_absorb.gd` — 7014 checks (1000 sementes, ~30% de skill,
  3 opções, +1..4, sem duplicata, aplicação pura e integração na batalha).
- `verify_survival_extra.gd` — 99 checks (2/3 oponentes, X encerra a run,
  CHAKRA em Yoch, item em alvo cheio, 35 silhuetas, save inválido recusado,
  confirmação de NEW RUN, TITLE).
- `verify_title_screen.gd` — 24 checks, incluindo a entrada `Survival`.
- `verify_survival_input.gd` — 17 checks com **teclas reais** injetadas por
  `Input.parse_input_event`: setas movem o cursor do painel, Z/X confirmam e
  liberam a batalha, clique é convertido em opção, mash continua respondendo.
  Regressão do travamento relatado no painel `ABSORPTION REWARD`: o HUD é filho
  do controller e chama `set_input_as_handled()`, então o `_input()` do
  `survival_battle.gd` nunca recebia as teclas no jogo aberto. A confirmação
  agora passa por `handle_confirm()`/`handle_back()`, que é o caminho usado
  pelo HUD; as setas e o mouse também são tratados nele.
- `verify_timing_log.gd` — 10 checks do teste de layout pedido: com
  `hud.timing_at_log = true`, as trilhas de ataque/defesa e os dois ponteiros
  da disputa ficam dentro de `BATTLE_LOG_RECT` (sem sobrepor o texto do log),
  e a trilha real usada pelo rhythm é a reposicionada. Desligada, o layout
  original do cartão continua idêntico.

Vídeo: `captures/survival_gameplay.mp4` (8,8 s). Stills auditados:
`captures/survival_01_*` a `survival_16_*`, e
`captures/survival_silhouettes_sheet.png` (5×7). Capturas do teste de disputa
no battlelog: `captures/timing_01_card_default.png`,
`timing_02_log_attack.png`, `timing_03_log_counter.png`. O julgamento final do
visual é do criador.

## Novos consumíveis (D-241, criador 2026-12-04 — mecânica implementada em 2026-12-05; fonte provisória; visual e economia final pendentes)

A D-241 aprova 20 novos consumíveis exclusivos do Survival, além dos cinco já existentes (BEAD, CHAKRA, MEDICINE, SOMA, BLAST STONE). O catálogo completo de nomes, alvos, efeitos, durações e preços provisórios está no [Apêndice A do GDD](GDD.md#apêndice-a--registro-de-decisões), decisão D-241. O [prompt de implementação por fases](plans/2026-12-04-prompt-consumiveis-survival-d241.md) especifica a auditoria, integração e testes.

- Combate (12): Desert Dates, Barley Cake, Djed Amulet, Myrrh Oil, Black Kohl, Bitumen Jar, Natron Salt, Broken Sistrum, Pitch Vessel (40 de dano fixo por inimigo, D-242), Scorpion Seal, Flint Shard e Broken Ankh.
- Exploração (3): Waystone Scarab, Blood Scarab e Lunar Shard.
- Recrutamento e progressão (2): Pomegranate Offering e Heart Scarab.
- Economia (2): Merchant's Weight e Debtor's Seal.
- Preparação (1): Tyet Knot.

Nenhum deles recupera/aumenta HP ou revive; não há extensão à campanha. **Scribe's Ostracon e qualquer equivalente que identifique mímicas antes da abertura estão definitivamente rejeitados.** A primeira lista de exploração foi substituída conforme D-241; não é backlog autorizado. A mecânica foi implementada e testada headless em 2026-12-05 (`tests/verify_d241_consumables.gd`, `tests/verify_d241_exploration.gd`). A fonte provisória autorizada pelo criador é: baús (todos os 20, chance provisória) e o mercador errante (os 13 com preço provisório da D-241); os 7 sem preço proposto não são vendidos. Visual e economia final continuam pendentes de julgamento/decisão do criador.

## Arremessáveis físicos universais (D-253, 2026-12-05 — design aprovado; implementação pendente)

Além dos itens D-241/D-242, oito itens PHYS usam ATK/DEF e ritmo normais, custam uma unidade e 1–3 ACT, sem EN/PP/HP/SP. Catálogo, efeitos e preços base aprovados no Apêndice A do GDD (D-253). Common (Lead Bullet, Obsidian Knife): lojas convencionais e baús; Uncommon (Bronze Hook, Basalt Hammer, Serpent Dart, Crescent Stick): estoque rotativo e baús; Rare (Shatter Vessel, Execution Spike): mercadores errantes e baús raros. Não escalar potência por estrato; chances, pesos, estoque e regras específicas de preço final permanecem pendentes. Não modificar os itens existentes nem inserir Judas nas runs. [Prompt por fases](plans/2026-12-05-prompt-arremessaveis-phys-d253.md).

## Casting Stones (D-255, 2026-12-05 — mecânica implementada; opção C aprovada)

Quinze pedras consumíveis conjuram a magia/prece original sem cobrar HP, EN, PP ou SP; cada uma paga exatamente 1 ACT e atinge 1 alvo, mesmo quando a magia original é em área. MEND e Refuah também funcionam no mapa (20/25 HP). As pedras vêm apenas dos quatro NPCs por estrato: Stonekeeper (compra), Engraver (troca 2 por 1), Nameless Magus (duelo) e Forsaken Scribe (presente de magia desconhecida). Ofertas e transações persistem no save v4. A opção C do arremesso foi aprovada; a rocha é o único projétil e o VFX original entra no impacto, inclusive em self/aliados. As figuras, os diálogos, o adversário do Magus, o fallback do Scribe e a economia foram aprovados pelo criador em 2026-12-05. Ver D-255 no GDD/DECISIONS e `tests/verify_casting_stones.gd`.

## Histórico

Fases 1–3 vieram da sessão concorrente Antigravity; fases 4–5 e a expansão
para 35 demônios / 15 skills / 7 melhorias foram feitas nesta sessão. Nada foi
commitado.
