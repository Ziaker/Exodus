# Prompt — protótipo visual: morte do inimigo conforme o tipo da magia de dano

Cole o bloco abaixo inteiro na IA que vai gerar o protótipo. Anexe (ou deixe acessíveis no repositório) os arquivos listados em "Leitura obrigatória".

```
Você vai criar UM protótipo visual em HTML único (arquivo autocontido, canvas 2D, movimento real, sem bibliotecas externas) para o jogo EXODUS (Godot 4.7, 2D). O objetivo: mostrar COMO O INIMIGO MORRE quando é morto por cada FAMÍLIA / TIPO de magia de dano, para que o criador escolha. Você NÃO escolhe por ele.

== LEITURA OBRIGATÓRIA (leia inteiro antes de escrever uma linha; não resuma de memória) ==
1. AGENTS.md (raiz) — regras do projeto; a validação visual é exclusivamente do criador.
2. docs/NON_PRAYER_VFX_STYLE.md (D-125) — família dos físicos/demônios/abissais: rabisco anatômico em boil 12 FPS + Moiré 5×5 + warp febril, paleta sombria, sem neon, sem hebraico, dourado #ffd84a só em ZAHAV.
3. docs/ANIMAL_EGYPTIAN_VFX_STYLE.md (D-140/D-141/D-221) — família dos Animais (AQUA, CRYO, VENO/TOXI, LEAF): arte egípcia 100% 2D chapada, contorno #0a0608, sem gradiente/blur/3D, animação FLUIDA (a trava de 10 FPS foi revogada na D-221), recorte ao cartão.
4. docs/PRAYER_VFX_RULE.md (D-113) — rezas: 100% letras hebraicas.
5. docs/CANON_SKILLS_D124.md, CANON_SKILLS_D131.md, CANON_SKILLS_D139.md, CANON_SKILLS_D142.md, CANON_SKILLS_D220.md, CANON_SKILLS_D222.md — catálogo real das magias/ataques e seus elementos; é DAQUI que sai a lista de tipos de dano. Não invente tipos.
6. docs/vfx_refs/ (d124_d125, animal_egyptian, anpu_prayers, d131, d139, d142, d220, d222) e prototypes/anubis-magics/ e prototypes/pray-vfx/ — referências HTML aprovadas; reutilize as funções canônicas dos efeitos de magia (cada README indica a função exata). NÃO copie versões antigas marcadas como superadas.
7. scripts/battle/enemy_death_fx.gd — as animações de morte que já existem (EnemyDeathFx): estilo 1 PISCAR (creme/tinta/creme), 2 ACHATAR, 3 PIXELAR (Bayer 4 px), 4 PISCAR+PIXELAR (escolhido hoje, 0,35 s). Também scripts/battle/eye_collapse_fx.gd e scripts/battle/ascend_fx.gd (reservados pelo criador para magias futuras, ainda não ligados a nada). Porte a lógica 1:1; essas são as opções de partida.
8. docs/ART_DIRECTION.md e docs/COMBAT_SPEC.md (seção de VFX/palco) — palco 544×416 lógico (capturas 816×624), paleta do palco.

== REGRA DE TEMPO (determinação do criador, inegociável) ==
O inimigo que morre PELO DANO da magia morre NO MOMENTO DO DANO e SOME JUNTO com o efeito. Nunca fica em cena esperando o efeito acabar e nunca toca a animação depois do efeito. Se a magia dura mais que a morte, o inimigo já foi embora enquanto o efeito continua. A silhueta do alvo não pode reaparecer por cima da morte (bug já corrigido no jogo: o warp do efeito redesenhava o alvo morto).

== O QUE O PROTÓTIPO MOSTRA ==
- Cenário: o palco do jogo (fundo vermelho/marrom, colunas azuladas, chão em perspectiva já pintado — apenas imagem de fundo, sem 3D nos efeitos) com 3 inimigos em silhueta preta de corpo inteiro (humanoide), lado a lado, como no jogo. Um deles é o alvo.
- Para cada FAMÍLIA visual (Físico/Demoníaco/Abissal D-125; Animais egípcios D-140; qualquer outra que os CANON_SKILLS mostrem, incluindo AoE) e dentro dela para cada elemento de dano encontrado nos CANON_SKILLS: um botão que toca "efeito da magia → dano → morte do alvo", usando a coreografia canônica do efeito (reaproveitada dos HTMLs de referência) e uma animação de morte.
- Seletor por tipo: qual animação de morte usar, entre as já existentes (1–4, Eye collapse, Ascend). Painel final listando as escolhas do criador (tipo → animação) e botão "copiar escolhas" em texto.
- Campo livre "outra ideia" por tipo, VAZIO. Não preencha, não sugira, não proponha animação nova por conta própria.
- Controles: velocidade 0,25× / 0,5× / 1×, pausa, passo a passo por quadro, loop, "tocar todos os tipos em sequência", e um marcador visível do instante exato do dano e do instante em que o alvo some.
- Cenários de teste: alvo único; AoE matando 2 e 3 inimigos de uma vez; último inimigo da luta; inimigo que sobrevive (para mostrar que sem morte nada muda).
- Mostrar sempre o número de dano e a barra superior/Battle Log do jogo como no palco, para checar legibilidade (nenhum efeito cobre HUD, log ou números de dano).

== PROIBIDO ==
- Decidir qual animação vai com qual tipo, cores, formas, tempos ou valores além do que os documentos e o código já definem.
- Acrescentar efeito, partícula, brilho, tremor, som ou animação que o criador não pediu.
- 3D, perspectiva, volume, gradiente radial/linear, blur, neon (nos efeitos). Hebraico fora de rezas. Dourado #ffd84a fora de ZAHAV.
- Misturar linguagens visuais entre famílias (a Tríade Visual de EXODUS: rezas = hebraico; físicos/demônios = rabisco+Moiré; Animais = egípcio 2D).
- Declarar o resultado "aprovado", "pronto" ou "fiel à referência": a validação visual é do criador.

== ENTREGA ==
1. O HTML único, abrindo direto no navegador sem servidor.
2. Antes de entregar, abra e olhe você mesmo cada tipo × cada animação em vários instantes (início, dano, meio, fim), procurando: silhueta reaparecendo, efeito cobrindo a morte, corte, quadro faltando, efeito em só parte do corpo, HUD coberto. Corrija tudo que achar.
3. Um README curto dizendo de qual arquivo/função cada efeito foi portado, quais tipos de dano foram encontrados em quais CANON_SKILLS, e quais tipos NÃO foram encontrados (para o criador decidir).
4. Diga explicitamente que o visual aguarda o julgamento do criador.
```
