# Estilo Artístico, Catálogo & Implementação — Magias Egípcias 2D dos Animais (D-140 / D-141)

**Decisões:** D-140 · D-141 · 2026-11-27/28 (decisões e aprovação visual do criador — **4/4 visuais, nomenclatura egípcia e 4 mecânicas base aprovadas**)  
**Índice canônico:** [`docs/DECISIONS.md`](DECISIONS.md)  
**Estéticas irmãs da Tríade EXODUS:**
- **Rezas / Anjos (D-113):** [`docs/PRAYER_VFX_RULE.md`](PRAYER_VFX_RULE.md) — tipografia 100% hebraica.
- **Ataques Não-Reza Demoníacos / Físicos / Abissais (D-125 / D-131 / D-139):** [`docs/NON_PRAYER_VFX_STYLE.md`](NON_PRAYER_VFX_STYLE.md) — rabisco anatômico em boil 12 FPS + Moiré febril.
- **Magias dos Animais (D-140 — este documento):** **Arte Egípcia Animada 100% 2D** (`AQUA`, `CRYO`, `VENO`/`TOXI`, `LEAF`).

**Referência HTML canônica aprovada:** [`docs/vfx_refs/animal_egyptian/animal_elements_vfx_canon.html`](vfx_refs/animal_egyptian/animal_elements_vfx_canon.html) ([`README`](vfx_refs/animal_egyptian/README.md))  
**Prompts faseados de implementação (Claude / Agentes):** [`docs/CLAUDE_PROMPTS_D140_D141.md`](CLAUDE_PROMPTS_D140_D141.md)  
**Delegação elemental (D-138):** [`docs/MAESTO_UNIVERSE_AUDIT.md`](MAESTO_UNIVERSE_AUDIT.md) (§4.5 e §7)  
**Lore egípcia / Daemas Tier 4 (D-127):** [`docs/ART_DIRECTION.md`](ART_DIRECTION.md) (§1)

---

## 1. Pilar Estético Unificado (Lei Canônica — D-140)

> **Todas as magias ligadas aos elementos dos Animais (`AQUA`, `CRYO`, `VENO`/`TOXI` e `LEAF`) utilizam uma estética completamente 2D inspirada em artes egípcias animadas: preenchimento mineral chapado (flat color), contorno firme em tinta negra (`#0a0608`), perfis ortográficos sem perspectiva 3D, frisos/registros horizontais opcionais e animação seca em 10 FPS de mural/papiro ganhando vida.**

### 1.1 Tríade Visual Canônica de EXODUS
| Linhagem | Decisão | Assinatura Visual Exclusiva | Uso no Jogo |
|---|---|---|---|
| **Rezas / Anjos** | `D-113` | Tipografia 100% hebraica (sem ilustrações figurativas) | `PrayerBook` / Yoch / Anjos |
| **Físicos, Demônios e Abissais** | `D-125`, `D-131`, `D-139` | Rabisco anatômico em boil 12 FPS + Campo Moiré `5×5 px` + warp febril | Demônios, ataques físicos, fogo/abismo/status arcanos (`SkillGrotesqueFX`) |
| **Magias dos Animais** | **`D-140`** | **Arte Egípcia Animada 100% 2D** (perfis chapados, pigmento mineral, 10 FPS, zero 3D/Moiré) | Animais (`AQUA`, `CRYO`, `VENO`/`TOXI`, `LEAF`) e magias correlatas (`AnimalEgyptianFX`) |

### 1.2 Regras Invioláveis da Estética Egípcia 2D
1. **100% 2D Absoluto (Zero 3D):**
   - **Proibido** qualquer efeito 3D, perspectiva forçada, gradiente radial/linear, brilho neon, bloom plástico, sombra volumétrica ou desfoque (blur).
   - Toda forma usa **preenchimento plano sólido** (`flat_poly`), dividido no máximo em 2 facetas planas de cor mineral (ex.: face clara e face escura em dentes/lanças de gelo) separadas por aresta seca.
   - A Lei da Frontalidade egípcia prevalece: animais e objetos em **perfil chapado** (peixes, ânforas, cobras Uraeus) com **olho frontal plano** (`draw_egyptian_eye`), ou **vista superior simétrica chapada** (escorpião de Serqet, selos geométricos).
2. **Contorno de Tinta e Cadência de Mural (10 FPS *(REVOGADA POR D-221)*):**
   - Toda forma principal recebe contorno firme em tinta negra **`#0a0608`** (`1.5–2.2 px` reais em `816×624`, `antialiased = false`, `lineJoin = miter` / cantos vivos).
   - O tempo da animação é quantizado em **10 FPS** (`qt = floor(t * 10.0) / 10.0`), com estilhaços ou folhas-lança velozes em até **12 FPS**. Movimentos ocorrem em poses secas (snap poses de 2–3 quadros, ex.: bote das Uraeus, estalo da sarça, trinca do gelo), nunca interpolação mole estilo flash-tween.

> [!IMPORTANT]
> **Atualização permanente (`D-221`, 2026-12-01):** o criador **revogou globalmente a trava de 10 FPS** (tanto na `D-140` quanto na `D-204`). Todas as magias egípcias 2D (protótipos HTML e implementações em `AnimalEgyptianFX` / `DuatFX`) devem usar **animação fluida contínua** (tempo `t` sem quantização `floor(t * 10)`), mantendo intactas todas as demais regras do estilo 100% 2D chapado (contorno `#0a0608`, zero 3D/profundidade, zero gradientes, zero hebraico, `#ffd84a` apenas em `ZAHAV` e recorte estrito ao cartão).
3. **Lei do Outline Dourado (`ZAHAV` exclusivo — D-125):**
   - O dourado vivo **`#ffd84a`** é **exclusivo** de versões `ZAHAV`.
   - Magias normais **NUNCA** usam `#ffd84a`; tons claros de papiro/areia usam ocre/calcário fosco (`#d4c198`, `#c9d7cf`, `#cfd696`).
4. **Separação Hebraica (D-113):**
   - **ZERO letras hebraicas** nas magias dos Animais. Glifos permitidos são exclusivamente geométricos/egípcios (zigue-zague do Nilo `𓈖`, estrelas de 5/6 pontas, escorpião, olho kohl, bordas de blocos).
5. **Zero Afinidade Elemental (D-119 / D-138):**
   - Nenhuma skill desta família introduz campo `affinity`, multiplicador elemental ou Press Turn. O caráter de cada elemento nasce apenas da **estética visual** e da **mecânica tática** da skill.
6. **Nomenclatura Canônica em Egípcio Antigo (D-141):**
   - Todas as magias da raça dos Animais são nomeadas com raízes reais do **Egípcio Antigo** em transliteração limpa e pronunciável, fechando a tríade linguística de EXODUS (**Rezas = Hebraico `D-113`/`D-116` · Demônios = Inglês/Maesto · Animais = Egípcio Antigo `D-141`**).

---


### 1.3 D-226 — `Heka Ra'am`, cópia egípcia de uma reza hebraica — **DIREÇÃO VISUAL CONFIRMADA; VFX NÃO IMPLEMENTADO**

- **Anpu**, Daema de inspiração egípcia, imita a reza `Ra'am` realizada por Yoch, mas sua cópia **`Heka Ra'am` é visualmente egípcia** e **não deve usar letras hebraicas**, apesar da origem hebraica da magia copiada. A reza `Ra'am` de Yoch **continua inteiramente hebraica** (D-113).
- O criador considera **`Heka Ra'am` a versão ZAHAV de `Ra'am`** para Anpu, com ficha **`4 ACT / 35 EN / 1 alvo inimigo`** e base **`8×` sem modificadores**. A regra vigente de **ouro exclusivo a ZAHAV** vale como restrição de paleta; não deduzir automaticamente a presença/quantidade de contornos dourados sem um protótipo aprovado.
- **D-221 prevalece sobre os antigos 10 FPS:** o futuro efeito visual deverá ser **100% 2D chapado**, contorno negro `#0a0608`, **animação fluida contínua**, sem 3D, gradientes ou tipografia hebraica. **Figuras inimigas e cartões de aliados** devem receber a versão adequada, respeitando recorte e legibilidade (D-137/D-140). Não criar automaticamente uma coreografia idêntica à de `Ra'am`: a cópia de funcionamento não impõe VFX hebraico.
- **Estado:** apenas identidade visual e requisitos transversais foram confirmados; **composição específica, duração, efeitos elétricos, frames, shader, protótipo e aprovação final do criador permanecem pendentes**. Nenhum asset foi gerado.


## 2. Obrigação Canônica Dual — Funcionamento Visual em Cartão E Figuras (D-140)

> [!IMPORTANT]
> **OBRIGAÇÃO PERMANENTE PARA TODOS OS AGENTES (registrada em `AGENTS.md` obrigação 13 e `D-140`):**
> **Todo próximo VFX e todo protótipo HTML de ataque/magia DEVE funcionar visualmente em AMBOS os contextos — sobre figuras/sprites (inimigos) E sobre cartões de aliados (3 cartões do Survival e 1–2 cartões da campanha).**

### 2.1 Diferença de Enquadramento entre Famílias (D-137 vs. D-140)
| Família VFX | Alvo: Figuras / Sprites (Inimigos) | Alvo: Cartões de Aliados (`status_rect`) |
|---|---|---|
| **Grotesco / Rabisco (`D-125` / `D-137`)** | Sobre o sprite do inimigo em escala `k = sprite_h / 100`. | Diretamente sobre o cartão do aliado **no mesmo tamanho** usado em inimigos, **sem recorte ao cartão** (marcas persistentes fora do Battle Log). |
| **Arte Egípcia 2D (`D-140` — Animais)** | Mural/afresco 2D sobre o retângulo da figura inimiga (`~216×148` em escala de referência `816×624`, centrado no sprite). | **Exatamente no tamanho e recorte do cartão do aliado (`card_rect`, ex.: `256×52` nos 3 cartões do Survival)**, funcionando como um **friso horizontal egípcio** contido 100% dentro do cartão (**`0 px` sobre o Battle Log**). |

### 2.2 Regras Obrigatórias para o Modo Cartão (`is_ally == true`) na Estética Egípcia 2D
Qualquer nova magia egípcia 2D (no HTML de protótipo e no motor Godot 4) **não pode** simplesmente esmagar/esticar o efeito vertical de inimigo dentro do cartão. Ela **DEVE** cumprir os 5 critérios abaixo:
1. **Recorte estrito ao cartão (`card_rect`):** toda a renderização (cartucho, ondas, dentes de gelo, cobras, chicotes, cacos, folhas) respeita o retângulo `card_rect` do aliado atingido (acompanhando o shake horizontal do cartão). Apenas o número de dano padrão (`DamageLayer`, `z_index = 100`) flutua acima da borda do cartão.
2. **Composição panorâmica dedicada:** o layout aproveita a largura do cartão (`w > h`, seja nos 3 cartões estreitos do Survival ou nos 1–2 cartões largos da campanha):
   - Elementos que entram pelos flancos (`Uraeus`, `Ânforas`, `Chicotes`, `Peixes`, `Folhas-Lâmina`) ancoram-se nas bordas esquerda (`card.position.x`) e direita (`card.end.x`).
   - Elementos verticais (`Ondas do Nilo`, `Dentes de Gelo`, `Colunas de Veneno`) reduzem a altura e multiplicam repetições horizontais para preencher toda a largura `card.size.x` sem distorcer a proporção 1:1 das figuras.
3. **Cartucho / Friso de borda reduzido:** no cartão, a borda geométrica egípcia cai de `7 px` (inimigo) para `4 px` (cartão), com preenchimento `pal.stone` translúcido (`alpha = 0.68`) para que o nome, `HP` e `EN`/`PP` do herói continuem reconhecíveis sob a animação.
4. **Zero invasão do Battle Log:** como o efeito fica 100% dentro de `card_rect`, ele nunca cobre o Battle Log (`y = 450..538` em `816×624`).
5. **Seletor obrigatório no protótipo HTML:** todo protótipo HTML futuro da estética egípcia 2D DEVE expor seletor direto `Aliados (tamanho do cartão)` ↔ `Inimigos (3)` + toggle `☥ Cartucho: ON/OFF` + toggle `✦ ZAHAV: ON/OFF`.

---

## 3. Paletas Minerais Canônicas Exatas (D-140)

Constantes globais compartilhadas:
- `INK = Color("0a0608")` (contorno principal de tinta negra)
- `PAPYRUS = Color("d4c198")` (flash de inversão/impacto seco e texto/detalhe claro)
- `ZAHAV_GOLD = Color("ffd84a")` (**exclusivo** quando `is_zahav == true`, substituindo `stroke_hi` e adicionando filete dourado às bordas do cartucho e silhuetas principais)

| Família | `main` (pigmento central) | `dark` (sombra plana) | `light` (crista / destaque normal) | `accent` (detalhe secundário) | `stone` (fundo do cartucho) |
|---|---|---|---|---|---|
| **`aqua`** (`AQUA`) | `#2e6c8a` *(azul egípcio)* | `#143347` *(lápis-lazúli)* | `#c9d7cf` *(espuma calcária)* | `#a8693c` *(terracota ânfora)* | `#1b1512` |
| **`cryo`** (`CRYO`) | `#5c9bc0` *(gelo faience)* | `#1b3850` *(sombra glacial)* | `#eaf6fa` *(branco-gelo)* | `#92c4de` *(faceta gelo)* | `#101b24` |
| **`veno`** (`VENO`/`TOXI`) | `#638029` *(malaquita biliar)* | `#1d260b` *(piche de cobra)* | `#cfd696` *(papiro-peçonha)* | `#9c2d35` *(hematita rubra)* | `#1a180f` |
| **`leaf`** (`LEAF`) | `#265c3a` *(verde-sarça)* | `#0f2617` *(sombra espinheiro)* | `#d4c198` *(fibra papiro)* | `#8f2e2c` *(espinho rubro)* | `#151710` |

---

## 4. Arquitetura Técnica e Motor Reutilizável no Godot 4

### 4.1 Nó Dedicado: `AnimalEgyptianFX` (`scripts/battle/animal_egyptian_fx.gd`)
Para não inflar nem contaminar o motor de rabisco/Moiré (`SkillGrotesqueFX`), a estética egípcia 2D vive em um nó dedicado irmão:
- **Classe:** `class_name AnimalEgyptianFX extends Node2D`
- **Camada e coordenadas:** criado pelo `PlayableController` como `egyptian_fx`, em `z_index = 50` (mesma camada de `grotesque_fx` e abaixo de `DamageLayer` `z_index = 100`), desenhando em **espaço de design `816×624`** (lógico `544×416` × `1.5`, igual a `SkillGrotesqueFX`).
- **Sem shaders de Moiré nem warp:** **não** instancia `hypnotic_moire.gdshader` nem `target_fever_warp.gdshader` — a estética é 100% desenho vetorial 2D plano (`draw_colored_polygon` + `draw_polyline` + `draw_rect`) com shake horizontal discreto (passos secos, sem deformação elástica).

### 4.2 Solução de Recorte Estrito ao Cartão no Godot 4 (`card_rect` Clipping)
Como `Node2D._draw()` não possui `ctx.clip()` imperativo, o recorte exato ao cartão do aliado (`is_ally == true`) deve ser feito de forma limpa e sem alocação por frame:
- `AnimalEgyptianFX` mantém um nó filho reutilizável `_card_clip: Control` com `clip_contents = true` e `mouse_filter = Control.MOUSE_FILTER_IGNORE`, contendo um filho `_card_drawer: Control` que delega `_draw()` de volta para `AnimalEgyptianFX._draw_active_on_card(_card_drawer)`.
- Quando o alvo é **Inimigo (`is_ally == false`)**: o efeito desenha diretamente em `AnimalEgyptianFX._draw()` sobre `box = enemy_box(enemy_rect)` (com `_card_clip.visible = false`), permitindo que o sprite do inimigo fique entre `draw_back` (cartucho/escorpião/selo, `z_index` abaixo ou `back_layer`) e `draw_front` (ondas, dentes, cobras, chicotes).
  - *Nota de camadas sobre inimigo:* reproduzir exatamente a separação `drawBack` → `Inimigo` → `drawFront` do HTML usando dois filhos leves (`_back_layer` com `z_index` abaixo do sprite inimigo ou coordenado com o HUD, e `_front_layer` em `z_index = 50`).
- Quando o alvo é **Aliado (`is_ally == true`)**: `_card_clip.visible = true`, `_card_clip.position = card_rect.position + Vector2(shake_x, 0)`, `_card_clip.size = card_rect.size` (em coordenadas `816×624`, ou seja, `hud.status_rect(idx)` × `DESIGN_SCALE`), e `_card_drawer` desenha `draw_back` + `draw_front` em coordenadas locais `(0, 0, card_rect.size.x, card_rect.size.y)` — garantindo **recorte pixel-exato ao cartão**, `0 px` sobre o Battle Log e compatibilidade automática com 1, 2 ou 3 cartões!

### 4.3 Catálogo de Primitivas Reutilizáveis (Porte 1:1 do HTML)
Todas as primitivas operam com tempo quantizado `q_time(t, fps := 10.0) -> float` (`floor(t * fps) / fps`):

| Primitiva Godot | Equivalente HTML | Função |
|---|---|---|
| `_flat_poly(canvas, pts, fill, stroke, lw)` | `flatPoly()` | Polígono 2D plano + contorno fechado nítido (`antialiased = false`). |
| `_flat_line(canvas, pts, stroke, lw, close)` | `flatLine()` | Polilinha 2D seca com largura explícita. |
| `_draw_egyptian_border(canvas, rect, pal, is_zahav)` | `drawEgyptianBorder()` | Faixa de blocos minerais alternados (`main / light / accent / dark`) com moldura `#0a0608` (+ filete `#ffd84a` em ZAHAV). |
| `_draw_mural_cartouche(canvas, box, unfold, pal, is_ally, is_zahav)` | `drawMuralCartouche()` | Painel de papiro/pedra desenrolando do centro (`bh = 4 px` no cartão com `alpha = 0.68`; `bh = 7 px` no inimigo com `alpha = 0.96`). Controlado por flag `show_cartouche` (por skill ou tier). |
| `_draw_egyptian_eye(canvas, pos, r, pal, pupil_col)` | `drawEgyptianEye()` | Olho frontal com traço kohl alongado para criaturas de perfil. |
| `_draw_nile_band(canvas, x0, x1, y, amp, tooth, thick, phase, fill, top_col, clip_rect)` | `drawNileBand()` | Faixa serrilhada `𓈖` com período exato `fmod(phase, tooth)` (zero salto de loop). |
| `_draw_egyptian_jar(canvas, pos, dir, tilt, sc, pal, is_zahav)` | `drawEgyptianJar()` | Ânfora de barro de perfil com faixas pintadas. |
| `_draw_egyptian_fish(canvas, pos, sc, dir, pal)` | `drawEgyptianFish()` | Peixe egípcio de perfil com barbatanas terracota, escamas geométricas e olho frontal. |
| `_draw_ice_spear(canvas, pos, len, w, ang, pal, is_zahav)` | `drawIceSpear()` | Lança de gelo bipartida em 2 facetas planas (`light` / `main`). |
| `_draw_ice_fang(canvas, base, w, h, dir_y, pal, is_zahav)` | `drawIceFang()` | Estalactite/estalagmite de 2 facetas planas crescendo do teto ou do chão. |
| `_draw_frost_glyph(canvas, pos, r, pal)` | `drawFrostGlyph()` | Estrela geométrica de geada de 6 pontas com chevrons e losango central. |
| `_draw_uraeus_cobra(canvas, base, dir, sc, reach, strike, pal, is_zahav)` | `drawUraeusCobra()` | Cobra Naja Uraeus de perfil em S rígido, capelo listrado, olho frontal, presa e língua bifurcada rubra no bote. |
| `_draw_scorpion_glyph(canvas, pos, sc, pal)` | `drawScorpionGlyph()` | Escorpião de Serqet em vista superior simétrica com corpo segmentado, pinças e ferrão. |
| `_draw_thorn_whip(canvas, p0, p1, prog, snap, thick, pal, is_zahav)` | `drawThornWhip()` | Fita de sarça angular com espinhos-garra curvos que expandem `1.65×` no estalo (`snap = 1`). |
| `_draw_blade_leaf(canvas, pos, len, w, ang, pal)` | `drawBladeLeaf()` | Folha-lança cortante em formato ponta de flecha. |
| `_draw_briar_crest(canvas, pos, r, pal)` | `drawBriarCrest()` | Selo geométrico de 4 espinhos em cruz no centro do X. |

### 4.4 Calibração de Escala em `816×624` (Atenção ao Risco de Espessura)
- O palco HTML tem `816×360` com cartões Survival `256×52` (próximo aos `~255×66` reais dos 3 cartões Survival em `816×624` no Godot).
- Ao portar para Godot `816×624`, garantir **espessura mínima de linha de `1.5 px` reais** nos contornos `#0a0608` e detalhes internos (como o olho kohl da Uraeus ou chevrons de `draw_frost_glyph`) para manter leitura nítida sem aliasing quebrado.
- Para cartões de **1 ou 2 heróis** (mais largos que `256 px`), derivar `count` de repetições horizontais proporcionalmente a `box.size.x` (ex.: `dentes_gelo = maxi(7, int(round(box.size.x / 28.0)))`, `colunas_veneno` cobrindo `±35%` da largura), preservando a mesma densidade visual.

---

## 5. Catálogo Canônico 1:1 das 4 Magias Base (D-140 + D-141)

Todas as 4 magias genéricas base seguem o padrão enxuto de EXODUS (**1 efeito claro por magia**, escala `Ignoma`, `vfx_style: "egyptian_2d"`, zero campo `affinity`):

| # | Nome Egípcio (Raiz) | Elemento | Ficha Canônica (`D-141`) | Mecânica Aprovada (`D-141`) | Duração / Marcos | Coreografia Visual Aprovada (`D-140` — Figuras & Cartão) |
|---|---|---|---|---|---|---|
| 1 | **`Hapi`** (*ḥꜥpj* · cheia do Nilo) | **`AQUA`** | `2 ACT / 8 EN / MAGI / 1T` | **`10 MAGI (+MAK)`** e **remove 1 buff positivo** (**o maior ou o último aplicado**) | `2.80 s` · hit `0.85 s` | Cartucho abre → 2 ânforas nos cantos superiores inclinam e despejam jatos em zigue-zague vertical → 5 faixas (3 no cartão) de zigue-zague `𓈖` sobem deslizando em sentidos opostos (período exato `toothW`) → 2 peixes de perfil cruzam em linha reta de ponta a ponta → impacto seco (`0.85 s`, flash papiro `0.12 s`, shake `±5 px`) → vazante e tag `DISPEL`. |
| 2 | **`Qebeh`** (*qbḥ* · frio/gelado) | **`CRYO`** | `2 ACT / 8 EN / MAGI / 1T` | **`12 MAGI (+MAK)`** e aplica **`CHILL`** (`−2 AGI` por acúmulo, **acumulação infinita**, duração `1 round`) | `2.85 s` · trava `0.82 s` · estilhaço `1.44 s` | Cartucho abre → rajada diagonal de 7–8 lanças de gelo bipartidas → 7–9 pares de dentes de gelo (estalactites + estalagmites planas) crescem do teto e da base fechando em mandíbula (`0.82 s`) → **freeze-frame** (`0.82–1.44 s`): tint glacial no alvo, 3 glifos geométricos de geada piscam em 10 FPS e uma trinca horizontal rasga de ponta a ponta → **estilhaço (`1.44 s`)**: flash `0.13 s`, glifo central expandindo + 16–18 cacos triangulares giratórios e tag `CHILL`. |
| 3 | **`Metut`** (*mtwt* · veneno/peçonha) | **`VENO`/`TOXI`** | `2 ACT / 8 EN / MAGI / 1T` | **`8 MAGI (+MAK)`** e aplica **`VENO`** (**permanente**, removível por `Tahorah`/cleanse; novas fontes acumulam; **`1` dano em todo tipo de ação + `1` por acúmulo**) | `2.85 s` · bote `0.76 s` | Cartucho abre → 2 cobras Uraeus simétricas de perfil desenrolam das bordas esquerda/direita (`1.0×` figura; `0.52×` cartão) → **bote simultâneo em 2 quadros (`0.76 s`)** com presas + língua rubra → selo de escorpião (Serqet) surge no centro ao fundo → 5–7 colunas verticais de veneno escorrem de cima para baixo + 4 bolhas octogonais estouram em cruzes 2D → cobras recuam e tag `VENO`. |
| 4 | **`Seret`** (*srt* · espinho) | **`LEAF`** | `2 ACT / 8 EN / MAGI / 1T` | **`10 MAGI (+MAK)`** e **45% de chance** de aplicar **`SLOW`** (age por último na fila, independente da `AGI`) | `2.80 s` · estalo `0.86 s` | Cartucho abre → 4 chicotes de sarça espinhosa disparam sequencialmente das 4 quinas cruzando em **X** → **estalo seco (`0.86 s`)**: chicotes esticam, espinhos-garra crescem `1.65×`, barra horizontal de sarça trava o centro, selo de espinhos pulsa no meio + flash `0.11 s` → rajada horizontal de 10–12 folhas-lança cortantes rasga de ponta a ponta → chicotes recuam e tag `SLOW`. |

### 5.1 Regras Canônicas dos Status Atualizados (`D-141`)
- **`VENO` (Veneno):** permanente até ser dissipado/curado (**removido normalmente por `Tahorah`/`cleanse_all`** e limpezas de status negativos; `Permavenom` permanece exceção narrativa futura); outras fontes novas de veneno acumulam no mesmo contador (`venom_stacks`); dispara em **todo tipo de ação** (compasso global de ações) causando **`1` de dano base + `1` por acúmulo adicional** (`dano = venom_stacks`).
  - **D-147 — fonte especial:** depois de receber **`Tzara Esh`** de Gabriel, **Yoch aplica +1 acúmulo de `VENO` em todo alvo afetado por seus ataques e magias, inclusive as curas e auxílios dirigidos a aliados**. **Yoch não recebe novos acúmulos de `VENO`**, mas a infecção **Tzaraat** permanece indefinidamente. **Tzaraat é antecedente de Permavenom, e não o próprio contador `VENO`**. Esta nota não muda a duração, a fórmula ou a limpeza geral de `VENO` (D-141), não cria magia egípcia nem muda o VFX. **D-148 define a exceção de `Tahorah` conjurada por Yoch infectado:** limpar primeiro **todos os `VENO` anteriores**, e aplicar **`+1 VENO` por último**. Assim, o alvo normalmente atingido termina com **exatamente 1 VENO** (`0→1`, `1→1`, `5→1`). A resolução de outros efeitos de limpeza/cura e disparos por multi-impacto permanece pendente e não implementada.
- **`CHILL` (Geada):** reduz **`2 AGI` por acúmulo**, acumulável infinitamente (piso efetivo de `AGI >= 1` no motor para preservar a fórmula de velocidade da barra `D-049`), com duração de **`1 round`** (substitui o antigo `−25%` de dano por 2 rodadas).
- **`SLOW` (`Seret`):** realiza ação por último na fila de turnos, independente da `AGI` (regra já implementada em `BattleState` pela `D-106`, aplicada por `Seret` com **45% de chance**).
- **`Hapi` (Remoção de buff):** remove `1` buff positivo do alvo — escolhendo **o maior** (maior magnitude/estágio) **ou o último aplicado**.

---

## 6. Plano de Implementação Faseado no Godot 4

### Fase 1 — Fundação `AnimalEgyptianFX` + Recorte de Cartão (`status_rect`)
1. Criar `scripts/battle/animal_egyptian_fx.gd` (`AnimalEgyptianFX`, `z_index = 50`) com:
   - Paletas `PAL_AQUA`, `PAL_CRYO`, `PAL_VENO`, `PAL_LEAF` + `palette_for(elem, is_zahav)` garantindo **zero `#ffd84a` quando `is_zahav == false`**.
   - Quantização temporal `q_time(t, fps)` e todas as primitivas da §4.3.
   - Infraestrutura dual de alvo: camada sobre figura inimiga (`enemy_sprite_rect`) e subárvore `_card_clip` (`Control` com `clip_contents = true`) posicionada exatamente sobre `hud.status_rect(idx)` em espaço `816×624`.
2. Teste headless `tests/verify_animal_egyptian_core.gd` verificando: paletas sem ouro em normal, ouro presente em ZAHAV, zero letras hebraicas, `q_time`, cálculo exato de `card_rect` (1, 2 e 3 heróis) com `min_y > BATTLE_LOG_RECT.end.y` (`0 px` sobre o Battle Log).

### Fase 2 — Coreografias 1:1 (`Hapi`, `Qebeh`, `Metut`, `Seret`) & Roteamento no `PlayableController`
1. Implementar `play_hapi`, `play_qebeh`, `play_metut` e `play_seret` em `AnimalEgyptianFX`, com parâmetros `(target_rect, is_ally, is_zahav, show_cartouche)` e tempos de impacto exatos (`0.85 s`, `1.44 s`, `0.76 s`, `0.86 s`).
2. Integrar `egyptian_fx` em `scripts/battle/playable_controller.gd` roteando qualquer skill com `"vfx_style": "egyptian_2d"` tanto para **jogador → inimigo** quanto **inimigo → herói (cartão)**.
3. Adicionar `tests/verify_animal_egyptian_vfx.gd` + ferramenta de captura `tools/capture_animal_egyptian_vfx.gd` gerando quadros-chave em **ambos os modos (Figuras e 3 Cartões Survival)** sobre o `HEAD` atual (`D-130`) para inspeção visual do criador.

### Fase 3 — Registro Mecânico (`SkillBook` + `SkillFx` + HUD `VENO`)
1. Registrar `&"hapi"`, `&"qebeh"`, `&"metut"` e `&"seret"` em `scripts/core/skill_book.gd` conforme §5 (`vfx_style: "egyptian_2d"`, zero `affinity`).
2. Conectar em `scripts/core/skill_fx.gd` e `scripts/core/battle_unit.gd`:
   - `Hapi`: remover 1 buff positivo (`dispel_one_positive(target)` — removendo **o maior ou o último aplicado**, compatível com `STURDY` da `D-139`, `shield` e buffs de estágio).
   - `Qebeh`: atualizar **`CHILL`** para `chill_stacks` (`−2 AGI` por acúmulo, acumulável infinitamente, duração `1 round`, integrando em `BattleUnit.effective_agi()` com piso `>= 1` e removendo o antigo modificador de `−25%` dano); exibir contador `×N` no HUD adaptativo `StatusIcons`.
   - `Metut`: adicionar **`VENO`** (`venom_stacks: int`, permanente até dissipar/curar — removido por `Tahorah`/`cleanse_all` —, novas fontes de veneno somam em `venom_stacks`, disparando em **todo tipo de ação global** e causando `venom_stacks` de dano); adicionar gravura monocromática dedicada `&"veno"` (com contador `×N`) em `StatusIcons` / `playable_hud.gd` sem regredir as gravuras existentes.
   - `Seret`: reutilizar `status: "slow"` já existente em `BattleState` (age por último independente da `AGI`, com **45% de chance** de aplicação).
3. Distribuir entre os **Animais do Modo Survival** após confirmação do roster final (8 sprites livres vs. conflito de `Anubis` na `MAESTO_UNIVERSE_AUDIT.md`).

---

## 7. Critério de Aceitação para Toda Nova Magia Egípcia 2D
Uma nova magia da família dos Animais só é considerada entregue após cumprir:
1. Nome em **Egípcio Antigo** (`D-141`) e definição em `scripts/core/skill_book.gd` com `"vfx_style": "egyptian_2d"` e **zero campo `affinity`** (`D-119`/`D-138`).
2. **Protótipo HTML obrigatório com modo Dual (Figuras × Cartão `256×52`)** aprovado visualmente pelo criador (`D-140`).
3. Conformidade 100% 2D (zero 3D, zero gradientes, 10 FPS, zero hebraico, `#ffd84a` apenas em `ZAHAV`).
4. Implementação em `AnimalEgyptianFX` com recorte exato no cartão do aliado (`0 px` sobre Battle Log) e composição proporcional nas figuras inimigas.
5. Teste headless passando no `HEAD` atual (`D-130`) + capturas em **ambos** os modos (figuras e cartões) aprovadas visualmente pelo criador (`AGENTS.md` obrigação 7).

---

## 8. Banco de Vocabulário Egípcio de Referência *(Candidatos Não-Canônicos)*

> [!NOTE]
> Apenas os 4 nomes da §5 (`Hapi`, `Qebeh`, `Metut`, `Seret`) são canônicos pela **D-141**. As raízes abaixo ficam registradas apenas como banco de inspiração para magias futuras dos Animais (análogo ao `docs/MAGIC_VOCABULARY_BACKLOG.md` do Hebraico).

| Grupo | Candidato | Transliteração | Significado real | Uso sugerido |
|---|---|---|---|---|
| **`AQUA`** | **`Mu`** | *mw* | Água | Magia curta/básica ou suporte hídrico |
| **`AQUA`** | **`Nun`** | *nwn* | Águas primordiais / abismo | Magia de água superior / área |
| **`AQUA`** | **`Iteru`** | *jtrw* | Rio / Nilo | Correnteza / fluxo |
| **`CRYO`** | **`Qeb`** | *qb* | Frio (raiz curta) | Variante rápida de gelo |
| **`CRYO`** | **`Peret`** | *prt* | Inverno / estação fria | Geada em área |
| **`VENO`** | **`Iaret`** | *jꜥrt* | Cobra Uraeus | Variante ofensiva / `ZAHAV` de veneno |
| **`VENO`** | **`Hefau`** | *ḥfꜣw* | Serpente | Mordida/bote venenoso |
| **`VENO`** | **`Serqet`** | *srqt* | Escorpião / deusa escorpião | Veneno potente / maldição |
| **`LEAF`** | **`Wadj`** | *wꜣḏ* | Verde / papiro / vigor | Cura / regeneração / suporte `LEAF` |
| **`LEAF`** | **`Shent`** | *šndt* | Acácia espinhosa | Barreira de espinhos / defesa `LEAF` |
| **`LEAF`** | **`Khet`** | *ḫt* | Madeira / árvore | Construto / defesa `WOOD`/`LEAF` |
| **Qualificadores *(futuro)*** | **`Wer`** / **`Aa`** | *wr* / *ꜥꜣ* | Grande / poderoso / maior | Possível sufixo para versões evoluídas / `ZAHAV` |


---

## 9. Lote D-142 — Seshen, Shesasa, Metut iguep + regras de efeito persistente

**Ficha:** [`docs/CANON_SKILLS_D142.md`](CANON_SKILLS_D142.md) · **Validação:** [`docs/VALIDATION_LOG_D142.md`](VALIDATION_LOG_D142.md) · **HTML:** [`docs/vfx_refs/d142/`](vfx_refs/d142/)

| Magia | Ficha | Motivo visual |
|---|---|---|
| `Seshen` | `1 ACT / 9 EN / 20 SP / STAT / 1T` | Lótus Azul (*Nymphaea caerulea*) girando nos pés + olho sonolento |
| `Shesasa` | `4 ACT / 19 EN / MAGI / 3T` | Lago ígneo da Duat + mãos de almas punidas |
| `Metut iguep` | `2 ACT / 9 EN / STAT / 3T` | Nuvem de mural egípcio (*igp*, 𓇲) + chuva em zigue-zague |

### 9.1 Regras adicionadas pelo criador (valem para todas as magias animais)
1. **Persistente é pequeno, invocação é grande.** Efeitos que ficam em campo têm fase de invocação (pode ocupar mural/cartão) e fase em campo compacta, sem cobrir sprite inimigo nem nome/ACT/HP/EN do cartão.
2. **Elementos naturais em forma de mural egípcio:** polígonos chapados, base reta, chanfros, frisos e tinta `#0a0608`. Proibido forma redonda de desenho animado (`ctx.arc` / `draw_circle` para formas de efeito).
3. **O elemento tem de ser reconhecível** apesar da estilização.
4. O protótipo HTML deve ter **controle de fase** (`Completa` / `Só Campo`) além do seletor Inimigos ↔ Cartão.

## 10. D-202 — SEGER e MEKHAT (Anpu)

**HTML aprovado pelo criador:** `prototypes/anubis-magics/anpu_seger_mekhat.html` · **Motor:**
`scripts/battle/animal_egyptian_fx.gd` · **Teste/captura:** `tests/verify_d165_anpu.gd`, `tools/capture_d165_anpu.gd`.

- `SEGER` é magia **DARK**: preto, roxo (`#361c52`, `#9b8ab0`, `#6b3a9e`) e branco; **nada dourado**. Três
  cabeças de chacal saem das laterais, nos cantos; ondas simples; marca persistente = etiqueta com balão e X na
  fileira de status (D-210), a partir do instante em que o alvo é silenciado.
- `MEKHAT`: balança de Maat, ânfora com a água do Nilo e pena. No cartão (D-206, criador 2026-11-29) a balança fica a
  **55% de opacidade** (do conjunto, `CanvasGroup`) e o ganho aparece **dentro** dele, amarelo `#ffd84a` em ATK, AGI e
  DEF e azul `#9cc2ff` em MAK e MEF.
- **Sem ZAHAV** nestas duas magias e **sem piscar nem chacoalhar** o alvo (não causam dano).


## 11. D-204 — AK e DUAT (Anpu)

**HTML aprovado pelo criador:** `prototypes/anubis-magics/anpu_ak_duat.html` · **Motor:**
`scripts/battle/duat_fx.gd` (estende `animal_egyptian_fx.gd`) · **Teste/captura:** `tests/verify_d167_duat.gd`,
`tools/capture_d167_duat.gd`.

- Cadência do jogo (10 FPS) e **sem ZAHAV** (decisões do criador sobre o HTML).
- `AK`: água, juncos, três gotas de veneno e contagem; **o alvo não treme, não achata e não pisca**. No cartão, o
  efeito fica recortado ao cartão e o quadro da arte permanece até o fim (no HTML ele sumia atrás do cartão).
- `Mut`: faixas cor de linho (`#d9cba6` / `#a8976c` / `#efe6c9`) saem dos cantos do quadro da arte; o alvo treme e
  **pisca em branco** a cada faixa; casulo, esfera e voo até o HUD de almas.
- `Hetem Sek`: a esfera é esmagada **dentro da janela do Anpu** (recorte). Os ganhos aparecem **dentro** da janela,
  no mapa e na batalha (D-206, criador 2026-11-29: acima dela cobriam o nome da zona e o Battle Log), e o quadro da
  arte só fecha quando eles saem.
- `Imiut` e almas: figura enfaixada pequena; figuras largas encostam na borda sem cortar.

### Marcas persistentes (D-210, criador 2026-11-30)

Todas as marcas moram na **fileira de status** do HUD (`StatusIcons`), nas figuras e nos cartões; nenhuma
magia desenha ícone ou texto solto ali. `SILENCE`, `VENOM×n`, `SLOW` (ondas no do AK; ampulheta nos outros)
e `MEKHAT` são etiquetas; a do MEKHAT e as do AK entram quando a animação chega a elas. A água do `SLOW`
fica atrás da fileira; no cartão do Anpu a fileira deixa o canto das almas livre; o valor do ES do inimigo
fica numa linha abaixo. A animação do AK não desenha água depois de 3,1 s (a que fica assume). O contador de gotas voa até a etiqueta
`VENOM` (criador 2026-11-30): o lugar é guardado vazio a partir de 2,4 s, ele chega inteiro e vira a etiqueta; no
cartão ele é desenhado sem o recorte do cartão.
Antes de acrescentar uma marca nova: capturar **todas ligadas ao mesmo tempo** e conferir que nada se cobre.

### Marcas em volta dos inimigos (D-211, criador 2026-11-30)

Revoga, **só nos inimigos**, a fileira embaixo da D-210 (nos cartões ela continua). Disposição C: positivas
numa coluna à **direita** da figura, negativas numa coluna à **esquerda**; embaixo ficam só a água do `SLOW`
e o valor do ES. O indicador de SP (`↑` / `↓` / `=` e `SP`) fica **sempre à direita**, com a seta 7 px menor
em altura e largura (13 × 5,5 px lógicos); na borda da tela só a folga até a figura diminui.

Regras de espaço (implementação): cada coluna é um bloco só, começa o mais perto possível de y 146 e desvia
do indicador de SP, do SP do vizinho largo e da janela de comandos; enquanto o `!` do anúncio aparece
(0,75 s) a coluna esquerda daquele inimigo sai de baixo dele. O que não couber vira `+N`.

---

## 12. D-220 e D-221 — `Kha Heka` (Opção 3) + Revogação Global dos 10 FPS (Fluida)

- **Especificação canônica completa:** [`docs/CANON_SKILLS_D220.md`](CANON_SKILLS_D220.md)
- **Referência HTML canônica (`Kha Heka` Opção 3 · Fluida):** [`docs/vfx_refs/d220/kha_heka_vfx_canon.html`](vfx_refs/d220/kha_heka_vfx_canon.html)
- **`Kha Heka`** *(substitui `MIND DRAIN` · `2 ACT / 5 EN / MAGI / 1T`)*: `8 MAGI (+MAK)` em 1 alvo e roubo de `8 + 50% MAK` de `EN` para o usuário.
  - Visual 100% 2D chapado (zero elipse `rx != ry` e zero profundidade), **100% fluido (`D-221`, sem 10 FPS)** em `1.55 s` totais: esfera mandala concêntrica azul surge nos pés do alvo, 3 ecos azuis da silhueta descascam para ela com 12 gotas poligonais (cascas retangulares + 8 gotas dentro de `withCardClip` no cartão `256×52`), impacto em `0.62 s` e rajada tripla veloz (`0.66–1.14 s`) até o usuário respeitando o Battle Log (`0 px`).
- **Mudança transversal (`D-221`):** a partir de 2026-12-01, toda animação da família egípcia 2D (`AnimalEgyptianFX` e `DuatFX`) deve rodar em **fluidez contínua**, sem `q_time` / `floor(t * 10)` (implementação Godot pendente).
