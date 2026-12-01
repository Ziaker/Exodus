# Ficha Canônica — D-142: Seshen · Shesasa · Metut iguep (Magias Animais)

**Decisão:** D-142 · 2026-11-28 · decisão e aprovação visual do criador
**Estética:** Arte Egípcia Animada 100% 2D (`D-140`) · nomenclatura egípcia (`D-141`)
**Referência HTML aprovada:** [`docs/vfx_refs/d142/d142_animal_magics_vfx_canon.html`](vfx_refs/d142/d142_animal_magics_vfx_canon.html)
**Processo de validação:** [`docs/VALIDATION_LOG_D142.md`](VALIDATION_LOG_D142.md)
**Status:** visual aprovado · mecânica 100% fechada (2026-12-01) · **implementação Godot pendente**

Estas 3 magias substituem 3 das skills mágicas não-canônicas do Survival e passam a ser **Magias Animais** por terem nome egípcio (palavras do criador: *"as 3 são magias animais agora por terem nomes egipcios"*).

| Antiga (não-canônica) | Nova (D-142) |
|---|---|
| `PIXIE DUST` | **`Seshen`** |
| `HELLFIRE` | **`Shesasa`** |
| `VENOM CLOUD` | **`Metut iguep`** |

---

## 1. Seshen — Lótus Azul

**Ficha:** `1 ACT / 15 EN / 20 SP / STAT / 1T` · Magia Animal · `vfx_style: "egyptian_2d"` · sem afinidade (`D-119`/`D-138`)

**Texto do criador:** *"Uma lotus azul surge nos pés do alvo, girando ao redor dele, causando sonolência (o próximo ataque que receber não poderá ser reagido (aliados podem reagir ainda se não estiverem com sonolencia)) e reduzindo suas capacidades mágicas em 10 até o fim do round."*

**Mecânica:**
- **Custo:** `1 ACT`, `15 EN` e **reduz a SP do próprio lado do usuário em 20** (*"Seshen reduz a própria SP do usuário como custo"*). **Exige `SP >= 20` para poder conjurar** (fechado em 2026-12-01).
- Aplica **`SONOLÊNCIA`** no alvo: ele **não pode reagir ao próximo ataque que receber**. Aliados do alvo que **não** estejam com `SONOLÊNCIA` ainda podem reagir por ele. **`SONOLÊNCIA` conta como efeito debilitante** (bloqueada por `AEGIS IRIS`/`Haganah` e por `STURDY`, quebrando `STURDY` no processo pela `D-139` — fechado em 2026-12-01).
- `SONOLÊNCIA` é **removida ao receber 1 ataque OU no fim do round** (o que vier primeiro).
- Reduz **`MAK` e `MEF` do alvo em 10** até o fim do round.

**Regra global de terminologia (criador):** *"reduzir capacidades"* significa reduzir **ambos** os atributos do par — físicas = `ATK` e `DEF`; mágicas = `MAK` e `MEF`.

**Visual aprovado (Lótus Azul, *Nymphaea caerulea*, baseado nas 3 fotos do criador):**
- Pétalas lanceoladas pontudas azul-pervinca (`#6072b8` / `#ccd3ec`), sépalas verde-Nilo salpicadas de pontos de tinta (`#486b42`), estames violeta (`#3d2159`), miolo de pólen ocre fosco (`#bfa048` — **não** é o dourado ZAHAV), lagoa mineral (`#2b5d69`).
- **Inimigo:** coroa de lótus gira nos pés do alvo (metade atrás, metade na frente do sprite), pétalas e pólen sobem em hélice, olho egípcio com kohl fecha sobre o alvo (sonolência). HUD mostra `-20 SP` no lado de quem conjura.
- **Cartão (256×52):** faixa de lagoa na base + 3 lótus em taça girando (centro maior, 2 nas bordas) + 2 olhos sonolentos nos cantos superiores, tudo recortado no cartão.
- Hit em `0.95 s` · duração `2.95 s` · 10 FPS.

---

## 2. Shesasa — Lago Ígneo da Duat

**Ficha:** `4 ACT / 30 EN / MAGI / 3T` · Magia Animal · `vfx_style: "egyptian_2d"` · sem afinidade

**Texto do criador:** *"Um lago ígneo de brasas e almas punidas cujas mãos seguram os alvos, queima nos pés dos mesmos, causando 30MAGI, os prendendo até o fim do round, causando 10MAGI a todos por ação que for realizada durante o mesmo. Este ataque não pode ser desviado. Só pode haver uma instância de Shesasa no combate."*

**Mecânica:**
- Causa **`30 MAGI (+MAK)`** a todos os alvos (`3T`) no impacto inicial (**soma `MAK` apenas na primeira vez / invocação** — fechado em 2026-12-01).
- **Não pode ser desviado.**
- **Prende** os alvos até o fim do round (**definição confirmada pelo criador em 2026-12-01:** prender **proíbe a realização de ataques físicos** — `ATTACK` / skills `PHYS` —, **proíbe contra-ataque** / reação ofensiva, e **impede desvio** — `DEFEND` no Ponto não desvia — **e fuga** — `FLEE` no Survival; demais comandos permanecem liberados).
- Durante esse round, **cada ação realizada** causa **`10 MAGI` base sem somar `MAK`** (mitigado por `MEF`) a todos os alvos presos.
- **Instância única:** só pode haver **uma** Shesasa ativa no combate.

**Visual aprovado — duas fases:**
1. **Invocação (grande, `0.00–1.38 s`):** cartucho egípcio abre, lago de chamas em zigue-zague chapado (`#b83c24` / `#e09348` / `#7a2016`) sobe nos pés dos 3 alvos, mãos de almas punidas (silhueta `#2c0d10`, grilhão rubro, falanges cor de osso `#d4c198`) saem atrás e na frente e agarram. Impacto `30 MAGI` em `0.95 s`.
2. **Em campo (compacto, a partir de `1.85 s`, até o fim do round):** cartucho fecha; o lago recolhe para um **braseiro baixo com friso egípcio no chão** e **mãos pequenas segurando só os tornozelos**. A cada ação global: **flare curto** das chamas + `-10 MAGI`.
   - **Cartões (256×52):** faixa de chamas de ~9 px rente à borda inferior + 4 mãos pequenas (`0.26–0.28×`) nas folgas, **sem cobrir nome, ACT, HP ou EN**.

> Regra de design do criador (2026-11-28): *efeito que fica muito tempo na tela deve ser pequeno; só a invocação pode ter o tamanho grande.*

---

## 3. Metut iguep — Nuvem de Veneno

**Ficha:** `2 ACT / 15 EN / STAT / 3T` · Magia Animal · `vfx_style: "egyptian_2d"` · sem afinidade

**Texto do criador:** *"Uma nuvem de veneno se forma ao redor dos alvos, despejando um acúmulo de veneno a cada um a cada inicio de round, durante 3 rounds. Pode haver múltiplas instâncias da mesma nuvem."*

**Mecânica:**
- Cria uma nuvem ao redor dos alvos (`3T`).
- **No início de cada round, por 3 rounds:** aplica **`+1` acúmulo de `VENO`** em cada alvo (regra de `VENO` da `D-141`: permanente até cura, acumula sem limite, `dano por ação = acúmulos`).
- **`Tahorah` / cleanse** remove **tanto os acúmulos de `VENO` quanto as nuvens ativas** (fechado em 2026-12-01).
- **Empilhável:** pode haver várias nuvens ao mesmo tempo, com **cada nuvem contando seus `3` rounds de forma independente** (fechado em 2026-12-01).

**Visual aprovado — duas fases, 100% poligonal:**
- **Forma da nuvem:** nuvem de mural egípcio (referência ao hieróglifo de nuvem/chuva *igp*, 𓇲): **base horizontal reta** com pontas chanfradas, **5 cúpulas chanfradas a 45°** com topo plano, friso claro superior, ventre plano escuro, volutas angulares e losango de veneno central (família Metut). **Proibido** nuvem redonda de desenho animado (`ctx.arc`).
- Paleta Metut (`D-140`): `#638029`, `#1d260b`, `#cfd696`, `#9c2d35`, `#3e5218`, `#7d9b3b`.
1. **Invocação (grande, `0.00–1.25 s`):** cartucho + paredão de nuvens atrás dos 3 inimigos + nuvem grande (`0.94×`) sobre cada alvo + tufos nos pés.
2. **Em campo (compacto, a partir de `1.75 s`, por 3 rounds):** some o paredão; fica **uma nuvem compacta (`0.48×`) acima de cada inimigo** + 1 tufo pequeno. No início do round: **chuva em zigue-zague + gotas facetadas** = `+1 VENO`.
   - **Cartões (256×52):** **uma nuvem compacta (`0.30×`) no espaço livre entre o nome e `ACT`** + 1 tufo à direita de `EN/PP`; chuva de gotas no início do round.

---

## 4. Decisões mecânicas fechadas (2026-12-01)

Todas as regras mecânicas da `D-142` estão fechadas pelo criador (zero pendência mecânica):

1. **Seshen (`20 SP` e `SONOLÊNCIA`):** exige `SP >= 20` para conjurar (custo real no lado do usuário); `SONOLÊNCIA` é efeito debilitante (bloqueada por `AEGIS IRIS`/`Haganah` e por `STURDY`, quebrando `STURDY` no processo pela `D-139`).
2. **Shesasa (`Prender` e `10 MAGI`):** **Prender** proíbe ataques físicos (`ATTACK` / `PHYS`), proíbe contra-ataque e impede desvio e fuga (mantendo magias, `DEFEND` sem desvio e `ITEM` liberados). `MAK` do conjurador soma **apenas na primeira vez** (`30 MAGI (+MAK)` inicial); o tick de `10 MAGI` por ação é `10` base sem `+MAK` (mitigado por `MEF`).
3. **Metut iguep (`Tahorah` e empilhamento):** `Tahorah` / cleanse remove **tanto os acúmulos de `VENO` quanto as nuvens ativas**. Múltiplas nuvens empilhadas contam seus `3` rounds de forma **independente**.

## 5. Riscos conhecidos para a implementação
- `AnimalEgyptianFX` (`D-140` §4.2) tem **1** recorte de cartão. Shesasa e Metut iguep são `3T`: precisam de **até 3 recortes simultâneos** e de uma **camada persistente** separada da animação de invocação.
- Em escala `0.30×`, detalhes internos da nuvem (volutas, losango) viram 1–2 px. Sugestão: abaixo de `0.38×`, desenhar só silhueta + ventre + friso claro + ponto central.
- Nomes de herói longos podem encostar na nuvem compacta do cartão. Sugestão: posicionar pela largura real do nome.
