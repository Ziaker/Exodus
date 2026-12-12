# Locais e geografia narrativa

Locais definidos e sua representação, sem inventar mapa ou posição dos atos.

**Rastreabilidade:** organização da lore vigente a partir de [`../GDD.md`](../GDD.md) e [`../DECISIONS.md`](../DECISIONS.md), árvore `97245ee7a3d0a1f0ce10bdf8c556c565611e60cd`. Os trechos consolidados mantêm o texto-fonte e as ressalvas; atualizações autorais posteriores prevalecem. Estado narrativo não é evidência de implementação.

## 16. Regiões, ambientes e level design — **PENDENTE**

Imagens confirmadas: mar de areia branca, lugar desolado, céu vermelho-escuro.
**Cafarnaum e mapa-múndi (D-062).** A vista superior de Cafarnaum deve mostrar a saída
para o mapa-múndi por uma travessa lateral. Nas duas vistas, o filtro **Cartucho ocre +
Fita de horror** é obrigatório e a estética deve seguir a dos ambientes aprovados de
Cafarnaum. A transição jogável e sua integração com o Godot estão **PENDENTES**.

### Cafarnaum — primeira cidade (D-257, 2026-12-12)

**CONFIRMADO — narrativa e design; implementação não realizada nesta decisão.**

- Primeira cidade do jogo. Apresenta o básico das mecânicas do overworld: comprar itens básicos de cura e conversar com NPCs.
- O Jesus real (D-250), não o Jesus maligno, encontra Yoch no meio da cidade durante um evento cujo conteúdo o criador ainda não planejou, pois ainda não chegou a essa parte da leitura bíblica. Ver E-JES-001.
- A cidade possui uma margem de rio azul, único entre os rios avermelhados de EXODUS. A água é descrita como azul e cristalina.
- Na margem há um homem pescando, cuja identidade não é apresentada pelo nome ao jogador. Internamente, trata-se de Yako, irmão de Yoch. Ver E-YAK-001.
- O pescador comenta um milagre de águas azuis e cristalinas através de magia. Acredita que Jesus seria capaz de ensinar a ele e ao irmão essa prece, para que os peixes e as bebidas fossem mais saborosos.

**Complemento D-258:** opções ignorar ou perguntar se Jesus fez aquilo; o pescador não sabe, relata que a água já estava azul quando chegaram e acredita que o milagre ocorreu diretamente na sua vinda, pois era o único pescando na margem. Logo após responder, captura um peixe muito maior que os que costuma encontrar nos rios avermelhados. Ver E-YAK-001 em `docs/lore/EVENTOS_AVULSOS.md` para a sequência e limites da ramificação.

**Limites:** a crença do pescador não estabelece autoria do milagre ou ensino efetivo da prece; o conteúdo literal das falas, o motivo do encontro de Jesus, a sequência dos eventos, o ato, o nome do rio, a relação com o lago antes mencionado na D-234, os itens/preços e as interações exatas permanecem pendentes. Não introduzir sistema de pesca jogável. A D-258 confirma a captura de um peixe na cena; sua natureza/classificação cosmológica continua pendente de conciliação com D-126/D-128. Preserva-se D-062 (vista superior, travessa lateral, filtro e continuidade visual).

### Cratera de areia branca da abertura

O mesmo terreno serve às duas vistas. Na vista superior, a crista elevada
cerca a cratera quase circular. A parede interna íngreme desce até um fundo
amplo e baixo. A sombra da crista revela parte desse desnível. O quadro
inclui um trecho da Estrada Ocre reaproveitado de `Untitled.blend`, com rochas
da margem, uma árvore seca e parte do paredão. A primeira pessoa parte do local
onde Fallen desperta (cena 03 do prólogo), com as montanhas e as nuvens escuras
sob o céu vermelho acima da borda da cratera.

A revisão do relevo usou as vistas aéreas de Barringer e Wolf Creek e o perfil
de uma cratera de impacto simples como referências de forma.
[Barringer, USGS](https://www.usgs.gov/media/images/aerial-view-meteor-crater-color-coconino-county-arizona) ·
[Wolf Creek, LPI](https://www.lpi.usra.edu/publications/slidesets/craters/slide_12.html) ·
[Perfis de crateras, LPI](https://www.lpi.usra.edu/publications/slidesets/craters/slide_1.shtml)

Na animação aprovada, a areia desce pelas ladeiras, se junta no fundo, levanta
uma nuvem baixa e se assenta. As formas pixeladas acompanham superfícies 3D na
cena. As prévias usam o filtro **Cartucho ocre + Fita de horror**.
[Roteiro do prólogo](../ROTEIRO_PROLOGO.md) ·
[Shader do filtro](../../prototypes/dungeon-crawler/dungeon_mixed_filter.gdshader)

| Arquivo | Uso |
|---|---|
| [Abertura_Cratera.blend](../../assets/generated/ambiente-e-interacoes/abertura/Abertura_Cratera.blend) | Modelo editável com as cinco câmeras e as prévias filtradas empacotadas. |
| [Abertura_Cratera_Areia.blend](../../assets/generated/ambiente-e-interacoes/abertura/Abertura_Cratera_Areia.blend) | Animação editável em primeira pessoa, com formas pixeladas empacotadas e marcadores de descida, impacto e assentamento. |
| [cratera_vista_superior.png](../../assets/generated/ambiente-e-interacoes/abertura/cratera_vista_superior.png) | Quadro 1. Vista vertical com a borda completa e a Estrada Ocre. |
| [cratera_primeira_pessoa.png](../../assets/generated/ambiente-e-interacoes/abertura/cratera_primeira_pessoa.png) | Quadro 2. Vista do ponto onde Fallen desperta. |
| [cratera_aerea_obliqua.png](../../assets/generated/ambiente-e-interacoes/abertura/cratera_aerea_obliqua.png) | Quadro 3. Cratera e Estrada Ocre vistas do alto em ângulo oblíquo. |
| [cratera_lado_estrada.png](../../assets/generated/ambiente-e-interacoes/abertura/cratera_lado_estrada.png) | Quadro 4. Vista do lado da estrada, olhando para a parede interna em sombra. |
| [cratera_vista_da_borda.png](../../assets/generated/ambiente-e-interacoes/abertura/cratera_vista_da_borda.png) | Quadro 5. Vista próxima da parede e do fundo a partir da borda. |
| [cratera_areia_impacto.gif](../../assets/generated/ambiente-e-interacoes/abertura/cratera_areia_impacto.gif) | Prévia aprovada em loop, 804 × 490, 25 quadros e 2,45 s. |

As cinco imagens filtradas têm 804 × 490 px. No Blender, selecione os quadros de
1 a 5 do modelo estático para trocar de câmera. No arquivo animado, use os
marcadores da linha do tempo para inspecionar cada fase. A animação e o GIF
conservam o cenário da aprovação. O GIF já inclui o pós-processamento. Ao
exportar novos quadros, aplique o filtro do jogo depois do render. A montagem
da abertura e a integração no Godot estão **PENDENTES**.

Demais localizações, geografia, hubs, dungeons e regras de exploração: **PENDENTE**.

---

## Outros lugares citados na lore

- **Cafarnaum:** primeira cidade, encontro com Jesus real e pescador anônimo à margem do rio azul (D-257). A referência anterior a um lago (D-234) não estabelece sua relação geográfica com o rio.
- **Céu:** origem de Deviron antes da expulsão; indescritível e irrelevante em detalhes para o plot (D-126/D-128). A ausência de asas e semelhança com Gabriel entram no evento E-ANG-001 (D-256).
- **Templos e dungeons angelicais:** locais de ensino das rezas; após o quarto anjo Gabriel aparece à saída do templo. Yoch permanece fora de dungeons para Hineni, com Anpu substituindo-o em pontos da história (D-144/D-145/D-226/D-251).
- **Dimensão Daema:** universo antigo após o reset (D-248). Ver [PLOT](PLOT.md).
- **Pedra de Magdala:** boss confirmado; local e natureza ainda não definidos (D-250). Não equiparar nomes de dungeons do Survival a lugares da campanha.
