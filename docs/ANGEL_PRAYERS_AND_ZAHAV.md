# Novas Rezas, Magias Angelicais, Gabriel, IMEDIATO e ZAHAV (D-118)

**Decisão:** D-118 · 2026-11-26 (decisão do criador)  
**Estado:** **CANÔNICO — IMPLEMENTADO 20/20 (mecânica, VFX 100% letras e testes). ZAHAV e a IA inimiga/angelical das novas magias seguem PENDENTES. Validação visual: aguarda o autor.**  
**Índice canônico:** [`docs/DECISIONS.md`](DECISIONS.md) · **GDD:** [`docs/GDD.md`](GDD.md) (§9.1 e Apêndice A) · **Combate:** [`docs/COMBAT_SPEC.md`](COMBAT_SPEC.md) (§Reza) · **Regra VFX:** [`docs/PRAYER_VFX_RULE.md`](PRAYER_VFX_RULE.md) (D-113)

> [!IMPORTANT]
> **Todas as 20 magias e habilidades listadas neste documento** (as 8 rezas, as 6 angelicais e as 6 de Gabriel) são **canônicas** do jogo principal. Todas as rezas/magias de luz estão sujeitas à regra **D-113** (VFX obrigatoriamente compostos por letras hebraicas em `scripts/battle/pray_fx.gd` quando forem implementadas).

---

**Lore (D-128; GDD §9.1):** as magias de reza são aprendidas pelos ensinamentos dos anjos em seus templos; todas as magias de fogo são ensinadas por Gabriel. A distribuição e o desbloqueio mecânico continuam sujeitos às decisões de campanha, sem alteração das regras D-118.

**D-259 — [Magia Holy e Kotodama em Maesto](lore/MAGIA_E_RELIGIAO.md).** Magia Holy é Kotodama. Pela prece, o fiel pede ajuda a uma entidade superior para usar as capacidades dela. Quanto melhor as conhece, mais consegue conjurar ao rezar a essa entidade.

**D-146 — esclarecimento narrativo sobre a fonte de energia (sem alteração da D-118):** a **Reza** dos humanos comuns intermedeia um pedido e a manifestação de uma magia, cuja energia provém do **Daema detentor da prece**. Depois de **Deviron absorver o anjo**, as preces alimentadas por aquele Daema **não produzem mais efeito** para humanos que dependem dele. **Yoch é exceção**: embora não saiba, já é um mago real e usa **sua própria EN**; por isso suas conjurações continuam funcionando mesmo após a absorção. Isso **não revoga** a aprendizagem das magias angelicais por Yoch ao derrotar um anjo, nem modifica seus custos em **PP**, a classificação das habilidades, a execução atual ou o recurso exibido no HUD. A **D-249** confirma que, após matar Yako Mazik, Yoch libera a própria capacidade e passa a conjurar por EN. A transição mecânica, custos, repertório e interface continuam sem implementação aprovada; nada muda nas rezas iniciais. A falha de conjuração de humanos dependentes ainda exige especificação mecânica antes de ser implementada.



**D-147 — efeitos de Tzara Esh sobre o repertório existente (design aprovado; não implementado):** quando **Gabriel** infectar **Yoch** com a nova magia **`Tzara Esh`**, o personagem carregará permanentemente **Tzaraat** e se tornará **imune a novos acúmulos de `VENO`**. A partir do evento, **todas as magias de Yoch, inclusive cura e auxílio em aliados, e todos os seus ataques aplicam +1 `VENO` no alvo atingido**. Essa propriedade é **adicional aos efeitos existentes das rezas**; portanto, **não altera os efeitos-base nem os custos declarados nas tabelas D-118**, que continuam válidos. **D-148 esclarece a interação com `Tahorah`:** quando Yoch infectado a conjura, **primeiro remove todos os `VENO` anteriores e as demais condições negativas**; **por último aplica `+1 VENO`** de Tzaraat, deixando **1 acúmulo** no alvo (`0→1`, `1→1`, `5→1`). A interação de outras magias com limpeza, multi-alvos/impactos, proteção de status e resolução por execução continua pendente; Yoch permanece imune a novos acúmulos. **Tzaraat permanente não se confunde com `VENO` acumulável da D-141.** O visual de magia branca dos **Tzaratianos** é dado de lore posterior, sem substituir automaticamente VFX hebraico da D-113.

## 1. Novas Rezas Canônicas (8 — custo em ACT / PP)

| Nome | Custo | Efeito |
|---|---|---|
| **Esh** *(IMPLEMENTADO)* | 2 ACT / 1 PP | Queima um alvo único causando **20 + MAK** de dano mágico, com **30% (+10% por PP extra alocado)** de chance de causar **BURN**. *(Ver evolução para **Ur Esh** na §2 e §5.)* |
| **Shalhevet** *(IMPLEMENTADO)* | 3 ACT / 4 PP | Queima **todos os oponentes** causando **30 + MAK** de dano mágico (respeitando `MEF`), com **50%** de chance de causar **BURN**. *(VFX 100% letras tricolor aprovado e portado em `pray_fx.gd`.)* |
| **Lehavah** *(IMPLEMENTADO)* | 2 ACT / 3 PP | Causa uma explosão de luz e fogo em um alvo: **40 + MAK** de dano e o **cega** (reduzindo o limiar de acerto do ponteiro) até o fim do próximo round. *(VFX 100% letras tricolor aprovado e portado em `pray_fx.gd`.)* |
| **Nogah** *(IMPLEMENTADO)* | 3 ACT / 2 PP | Causa **cegueira** em **todos os inimigos** até o fim do próximo round (marca `ס`, respeitando `Haganah`). *(VFX 100% letras — clarão estelar 24 feixes + anéis — aprovado e portado em `pray_fx.gd`.)* |
| **Chaki** *(IMPLEMENTADO)* | 3 ACT / 3 PP | Prende o alvo em um raio de luz, **impedindo-o de realizar ações** até o fim do round. *(VFX 100% letras aprovado e portado em `pray_fx.gd`.)* |
| **Lior** *(IMPLEMENTADO)* | 1 ACT / 2 PP | Uma luz envolve o usuário, curando sua vida em **5 + 5 por PP** durante uma **sequência de 5 ações** após o uso. *(VFX 100% letras — manto + 5 letras orbitais de `ליאור` + marca `ל` `xN` BiDi-safe — aprovado e portado em `pray_fx.gd`.)* |
| **Meir** *(IMPLEMENTADO)* | 1 ACT / 2 PP | Força os oponentes a **focarem o usuário** até o fim do round *(provocação / taunt; marca `א`; VFX: pulso + alerta `א` sobre os inimigos + 3 feixes-mira de letras travando no cartão)*. |
| **Shachar** *(IMPLEMENTADO)* | 3 ACT / 3 PP | Uma luz poderosa irradia do céu: causa **30 + MAK** de dano a **todos os inimigos no início do próximo round**. *(VFX 100% letras aprovado e portado em `pray_fx.gd`.)* |

---

## 2. Magias Específicas de Anjos (6 — EN para Anjos / PP para Yoch)

> **Regra de aprendizado (Yoch):** o custo em **EN** existe para **Anjos**. **Yoch pode aprender** estes ataques (usando o custo em **PP**) **ao derrotar um anjo**, em vez de absorver.

| Nome | Custo (PP / EN) | Efeito |
|---|---|---|
| **Ur Esh** *(IMPLEMENTADO)* | 2 ACT / 3 PP ou 15 EN | Queima um alvo único causando **20 + MAK** de dano mágico e **causa BURN**. Ao usar em um alvo já queimando, causa **+40 de dano mágico extra**. Se o usuário tiver acesso a **Ur Esh**, **Esh** se transforma nesta skill no próximo round após a primeira utilização *(e via **Zahav**, ver §5)*. |
| **Seraf** *(IMPLEMENTADO)* | 2 ACT / 2 PP ou 10 EN | Cura o equivalente ao **MAK** do usuário e concede **+20 SP**. |
| **Nitzotz** *(IMPLEMENTADO)* | 2 ACT / 3 PP ou 15 EN | Causa **20 de dano mágico** em um alvo já queimando e **aumenta a força da queimadura**, passando a causar **10 de dano por round**. |
| **Esh Ochelet** *(IMPLEMENTADO)* | 4 ACT / 5 PP ou 30 EN | Escolhe um alvo e causa **30 de dano mágico por ação que ele realizar no turno**. Não interrompe e tem velocidade **IMEDIATA**. |
| **Esh Sinai** *(IMPLEMENTADO)* | 4 ACT / 6 PP ou 40 EN | **IMEDIATAMENTE** causa **30 de dano mágico** em um alvo. Após isso, sucessivamente, causa **30 de dano** no mesmo alvo **mais 3 vezes** *(estas 3 repetições permitem reação)*. *(VFX 100% letras tricolor com flash apenas no 1º impacto aprovado e portado em `pray_fx.gd`.)* |
| **Gever** *(IMPLEMENTADO)* | 3 ACT / 4 PP ou 20 EN | Ganha **+4 estágios de ATK** até o fim do próximo round. |

---

## 3. Habilidades Específicas de Gabriel (6)

| Nome | Custo | Efeito |
|---|---|---|
| **Angel Hug** *(IMPLEMENTADO)* | 2 ACT / 5 EN | **Paralisa** o alvo (quem está paralisado **não pode agir nem reagir** a ações) durante **3 atos**. **IMEDIATO**. |
| **God's Message** *(IMPLEMENTADO)* | 1 ACT / 5 EN | No próximo turno, o alvo perderá **3 estágios de um status aleatório**. **IMEDIATO**. |
| **Hasneh Habo'er** *(IMPLEMENTADO)* | 4 ACT / 30 EN | Invoca um **arbusto vivo** incandescido pelo fogo divino como **inimigo extra real (`BattleUnit` de 10 HP)** em `BattleState.units` e `hud.opponents` (selecionável, atacável e presente na ordem de turno). Todos os ataques do arbusto causam **BURN** em quem ataca e causam o **dobro de dano** em alvos já queimando (**12** base / **24** queimando). Suporta múltiplas sarças simultâneas; VFX 100% letras (ramos verdes + chamas tricolores) ancorado ao slot do inimigo em `pray_fx.gd`. |
| **Adin** *(IMPLEMENTADO)* | 2 ACT / 0 EN | Recupera **15 MP** *(EN)*. No próximo round, esta skill evolui para **Adina**. |
| **Adina** *(IMPLEMENTADO)* | 2 ACT / 0 EN | Recupera **25 MP** *(EN)* e **25 HP**. No próximo round, esta skill evolui para **Adinut**. |
| **Adinut** *(IMPLEMENTADO)* | 1 ACT / 0 EN | **IMEDIATAMENTE** recupera **30 MP** *(EN)* e **30 HP**. |

---

## 4. Palavra-chave `IMEDIATO`

> **Regra:** toda magia ou reza marcada como **IMEDIATO** é resolvida **no exato momento em que é anunciada**, **sem possibilidade de reação**. **Dano imediato NÃO ignora defesas** (`MEF` é aplicado normalmente, assim como nas demais magias de dano — confirmado pelo criador em 2026-11-26).

* Aplica-se a: `Esh Ochelet`, 1º impacto de `Esh Sinai` (os 3 golpes subsequentes permitem reação), `Angel Hug`, `God's Message` e `Adinut`.

---

## 5. Sistema `ZAHAV` (Evolução e Amplificação Mágica)

> **D-149/D-150 — nomenclatura e ciência posteriores (D-150 prevalece):** Em era futura de Maesto, **ZAHAV passa a se chamar Golden**, técnica de **melhoria do nível de magia**. A ciência posterior distingue **quatro níveis: 1 Inferior · 2 Intermediário · 3 Superior · 4 Absoluto**, sendo **Absoluto o último nível mágico**. **Ritual é uma categoria separada**, própria de invocações e outras práticas ritualísticas, **não o quinto nível nem uma evolução de Absoluto**. **Essas distinções científicas não existem em EXODUS** e não se aplicam às skills abaixo, que conservam as regras ZAHAV da D-118. Não alterar níveis, acionamento, custo, bônus, versões evoluídas ou VFX do jogo. Os detalhes de Golden na escala posterior continuam pendentes além da finalidade já confirmada.

* **Canonicidade e disponibilidade:** **ZAHAV** é **canônico**, porém **não está presente no jogo até a metade da campanha**.
* **Quem tem acesso:** **Anjos** e **inimigos de elite** têm acesso a Zahav. **Inimigos normais, humanos e maziks não** têm acesso. *(O jogador adquire acesso a partir da metade do jogo.)*
* **Acionamento:** segurando o botão **`A`**.
* **Efeito geral:** equivalente ao `+PP`, aplicável a **qualquer magia**:
  * Adiciona **2 estágios de boost de dano**;
  * Adiciona **+20% de chance de causar efeito**;
  * **Custo:** **20 SP**, cobrados **após a conclusão** da magia.
* **Evolução de skills com Zahav:** se o usuário tiver acesso à versão melhorada de uma magia que pode evoluir, segurar `A` (Zahav) **muda o nome da skill** para sua versão evoluída (ex.: `Esh` → `Ur Esh`, `Adin` → `Adina`).
* **Feedback visual no menu:** com Zahav acionado:
  * O texto das skills comuns muda para **amarelo**;
  * O texto das skills que **mudam de nome** (evoluem) muda para **dourado**.

---


**D-226 — `Heka Ra'am` como evolução ZAHAV de `Ra'am` para Anpu (design de campanha, implementação pendente):** a nova magia nasce da **observação de Yoch** durante o encontro especial com Anpu e só integra o kit deste último **se a interação de combate ocorrer**. Ficha autoral: **`4 ACT / 35 EN / 1 alvo inimigo`**, dano-base **`8×` o valor puro de `Ra'am` sem seus modificadores** (**`10×8=80` nominal antes do tratamento de dano ainda pendente**), **VFX egípcio sem letras hebraicas** (D-140/D-221), e golpe narrativo deixando **Yoch com 1 HP**. **Não confundir** a cópia de Anpu com a reza original de Yoch: `Ra'am` segue o sistema PP e letras hebraicas D-113. A D-226 não definiu se os **20 SP**, **+2 estágios** ou **+20%** do ZAHAV padrão (D-118) se acumulam, nem como selecionar a versão evoluída. Preservar as regras anteriores e **não acrescentar mecanicamente os bônus genéricos à nova ficha sem aprovação**. Detalhes e cronologia: GDD §15.8; COMBAT_SPEC §D-226.


**D-234 — progressão de Yoch:** Yoch aprende ZAHAV com Anpu; com seu irmão Yako aprende `Barak`, também ZAHAV de `Ra'am`. Perto do fim da campanha aprende `Barak Ha'ra'am`, ZAHAV de `Barak`. Ambas as novas magias **não usam VFX tipográfico de reza** (exceção D-234 à D-113). `Heka Ra'am` continua exclusiva de Anpu conforme D-226; não presumir seu aprendizado por Yoch. Não se fixam fichas, custos, dano, alvos, efeitos, estilo visual substituto, regra de imunidade angelical para as novas magias, interface, método exato de aprendizado, ordem dos encontros, local/nome do lago, design do boss ou cena de transformação. Não presumir que Yoch aprenda a magia exclusiva Heka Ra'am; aprender ZAHAV com Anpu não equivale necessariamente a aprender essa skill. A regra geral de acesso ZAHAV da D-118 permanece; se Yako utiliza ZAHAV como boss Mazik é questão pendente, sem generalizar acesso para Maziks.

## 6. Pendências técnicas para antes da implementação

1. **Terminologia `MP` em `Adin`/`Adina`/`Adinut`:** confirmar se `MP` equivale ao recurso `EN` do jogo.
2. **Mecânica exata de `Hasneh Habo'er` (arbusto de 10 HP):** definir atributos/poder do ataque do arbusto, posição na tela (slot extra de inimigo) e se pode existir mais de um arbusto simultâneo.
3. **Interação `Esh` → `Ur Esh` e `Adin` → `Adina`:** conciliar a transformação automática "no próximo round após o primeiro uso" com o acionamento sob demanda via botão `A` (`ZAHAV`).
4. **Fórmula exata de "2 estágios de boost de dano" no `ZAHAV`:** definir se corresponde a `+2 × bônus de PP extra` (ex.: +20 de base em Ra'am) ou a `+50%` (+2 estágios de 25% como `ATK_STAGE_BONUS`), e o que ocorre se o usuário tiver menos de 20 SP ao acionar `ZAHAV`.
5. **Regra de `Lior` ("5 + 5 por PP durante uma sequência de 5 ações"):** confirmar se conta apenas ações do usuário ou ações globais de qualquer combatente, e se `PP` refere-se aos PP extras alocados ou ao custo total.
6. **VFX hebraico (D-113):** definir grafia hebraica (ex.: `אש`, `שלהבת`, `להבה`, `נוגה`, `חכי`, `ליאור`, `מאיר`, `שחר`, `אור אש`, `שרף`, `ניצוץ`, `אש אוכלת`, `אש סיני`, `גבר`, `הסנה הבוער`, `עדין`/`עדינה`/`עדינות`) e coreografias em `pray_fx.gd`.

---

## 7. Implementação dos Lotes 2–4 (2026-11-27) — interpretações a confirmar pelo autor

Implementado em `scripts/core/prayer_book.gd`, `scripts/battle/prayer_flow.gd`, `scripts/battle/pray_fx.gd`, `scripts/core/battle_unit.gd`, `scripts/core/skill_fx.gd`, `scripts/battle/playable_controller.gd` e `tests/verify_new_prayers.gd` (VFX portados 1:1 dos protótipos de `prototypes/d118-prayers-vfx/`). Onde o texto canônico deixa uma lacuna, a implementação adotou a leitura abaixo — **nenhuma é regra até o autor decidir**:

| Magia | Leitura adotada |
|---|---|
| **Esh** | `20 + MAK − MEF`; BURN com `30% + 10% por PP extra` (teto 100%); Haganah bloqueia o BURN, não o dano. |
| **Ur Esh** | `(20 + MAK [+40 se já queimando]) − MEF` (o +40 também passa pela MEF); BURN garantido (soma um BURN a cada uso); Haganah bloqueia o BURN. Evolução `Esh → Ur Esh` no round seguinte ao uso, só para quem conhece `Ur Esh`; o acionamento por `ZAHAV` (botão `A`) **não existe ainda**. |
| **Nitzotz** | Só age sobre alvo **queimando** no momento da resolução; caso contrário não faz nada e **não gasta ACT/EN/PP** (PP voltam). Dano `20 − MEF`; a queimadura passa a `10` de dano por round **por BURN empilhado**, voltando a `3` quando as queimaduras acabam ou são limpas. |
| **Esh Ochelet** | IMEDIATO: não causa dano na aplicação; marca o alvo até o **fim do próximo turno dele** (no máximo 2 rounds), e a cada **ação concluída** nesse turno (ataque ou skill; reações não contam) causa `30 − MEF` sem interromper. |
| **Angel Hug** | IMEDIATO: o alvo perde **3 ACT** — os que tem agora e, se faltar, os próximos concedidos no início dos rounds seguintes (`paralyzed_acts`). Sem ACT não age nem reage. Haganah bloqueia; `Tahorah`/limpeza remove. Marca `ע` + `xN` (ACT restantes). |
| **God's Message** | IMEDIATO: marca `ד`; no **início do próximo turno do alvo** ele perde **3 estágios** (3 × 25%) de **um** atributo aleatório entre ATK/DEF/MAK/MEF/AGI, até o fim daquele round. Haganah bloqueia a marca. |
| **Gever** | +4 estágios de ATK pelo mesmo sistema dos demais buffs de ATK (acaba quando, em round posterior, volta o turno de quem conjurou); marca `ב` + `xN`. |
| **Seraf** | Cura o **próprio usuário** em `MAK` HP e dá `+20 SP`. |
| **Meir** | Reaproveita o status `taunt` (o mesmo do HOWL do Survival): inimigos só podem atacar o provocador até o fim do round; marca `א`. |
| **Adin → Adina → Adinut** | Evolui um passo por round após cada uso (nunca no mesmo round) e para em Adinut; recupera EN/HP `15/0 → 25/25 → 30/30` (Adinut IMEDIATO, 1 ACT). `MP` foi lido como `EN`. |

**Pendências abertas (não resolvidas por esta entrega):** `ZAHAV` (botão `A`, +2 estágios, +20% efeito, 20 SP, evolução sob demanda); IA de inimigos/anjos conjurando as novas magias (hoje só o fluxo jogador/aliado `PrayerFlow.execute` as dispara); distribuição/desbloqueio das magias na campanha (D-115).
