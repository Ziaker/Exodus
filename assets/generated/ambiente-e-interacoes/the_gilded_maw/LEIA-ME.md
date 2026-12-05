# The Gilded Maw — estudos Blender

Primeira rodada de produção artística da Dungeon III do Survival. As quatro cenas do arquivo **The_Gilded_Maw_Estudos.blend** são estudos complementares para avaliação do autor. O nome da dungeon, o tema da Avareza, as cinco zonas ramificadas e Ophaniel como guardião planejado vêm do briefing.

## Planta autoral implementada

O criador aprovou em 2026-11-30 a topologia **Espinha Deformada** (D-212): um percurso principal sempre atravessável liga as cinco zonas, enquanto circuitos laterais retornam ao eixo e concentram pagamentos, chaves, senhas e tesouros. A falta de Macca não pode bloquear obrigatoriamente o percurso principal. A decisão completa e seus limites estão em [`docs/plans/2026-11-30-the-gilded-maw-topologia.md`](../../../../docs/plans/2026-11-30-the-gilded-maw-topologia.md).

Cada uma das cinco zonas tem **10 salas exploráveis**, totalizando **50 salas** (D-213). Em cada zona, são **6 salas no percurso principal e 4 laterais**, totalizando 30 + 20 na dungeon (D-214). As quatro laterais formam **dois circuitos de duas salas**, sempre saindo e retornando ao eixo por pontos diferentes (D-215). A implementação usa salas 5×5 na grade 41×197 e espelha alternadamente os circuitos P2–L1–L2–P3 e P4–L3–L4–P5.

Arquivos principais:

- `assets/generated/survival/the_gilded_maw/map.tres` — planta serializada;
- `assets/generated/survival/the_gilded_maw/planta_top_down.png` — vista superior;
- `scripts/survival/the_gilded_maw_map.gd` — adaptador do mapa;
- `scripts/survival/the_gilded_maw/visual.gd` — materiais, fundos e marcos de zona;
- `scripts/survival/the_gilded_maw/rules.gd` — exceções econômicas;
- `tests/verify_survival_gilded_maw.gd` e `tests/verify_survival_gilded_maw_world.gd` — contratos e cena real.

## Versão com até 3.000 vértices por estudo

A versão **malhas_3000/The_Gilded_Maw_3000.blend** mantém as quatro cenas para revisão visual com as mesmas câmeras e luzes do arquivo de estudos. A contagem usa os vértices avaliados pelo Blender, com chanfros ativos e todas as ocorrências das moedas incluídas.

| Cena | Original | Versão leve | Vértices das moedas |
| --- | ---: | ---: | ---: |
| A · Impossible Brutalism | 3.048 | 2.632 | 0 |
| B · The Monetary Flood | 56.108 | 2.985 | 900 |
| C · The Architecture of Possession | 14.202 | 2.916 | 0 |
| D · The Gilded Maw | 63.550 | 2.994 | 224 |

Os chanfros mais simples mantêm as formas principais. Os anéis, os jatos e as superfícies onduladas foram reconstruídos com menos segmentos. B tem 90 moedas de volume simplificado. D tem 32 discos planos. O brilho do material dos canais simula parte das moedas retiradas. As pilhas perdem volume de perto e as curvas finas ficam mais angulares.

- **malhas_3000/Comparacao_3000.png** compara a primeira pessoa do arquivo de estudos com a versão leve. **malhas_3000/capturas/** inclui também as vistas superiores e o detalhe de Midas.
- Para reproduzir, rode `blender.exe --background --factory-startup <The_Gilded_Maw_Estudos.blend> --python-exit-code 4 --python <malhas_3000.py> -- --capture`.
- Para recontar após reabrir, rode o mesmo comando com **The_Gilded_Maw_3000.blend** e `-- --verify`. O script compara a geometria avaliada com o total gravado em cada cena e falha se alguma exceder 3.000. A verificação mede o Blender. O desempenho, o custo real da exportação e as colisões no Godot ainda precisam ser medidos.

## Cenas e capturas

| Cena | Modelo | Acento visual |
| --- | --- | --- |
| A · Impossible Brutalism | Pilhas de pedra e lingotes deslocados, tirantes e travessas suspensas | Massas pendem sobre um eixo de passagem aberto |
| B · The Monetary Flood | Duas fontes invertidas, margens minerais, moedas instanciadas e ondas solidificadas | A matéria monetária se acumula nos canais, sobe aos reservatórios e cobre a base da cunhagem ao fundo |
| C · The Architecture of Possession | Fechaduras concêntricas, portais encaixados, arcada dentária e amostras de gravação | Um mecanismo maior que o próprio portal |
| D · The Gilded Maw | Mandíbula mineral com cofres dentários, canais convergentes no enquadramento e blocos sobrepostos | Corredor central desemboca na boca, com margem visual para sprites 2D |

- **Primeira_pessoa.png** apresenta os quatro enquadramentos da exploração.
- **Vistas.png** contém também vistas gerais, detalhes e plantas das maquetes.
- **Sem_materiais.png** contém as vistas gerais e superiores do Workbench.
- **Malhas.png** mostra a triangulação das quatro cenas. **Raio_instancias.png** compara dois tamanhos de moeda mantendo a câmera e as posições.
- **Filtros_experimentais.png** compara o render direto com Gilded Decay, Metallic Fever e Black Gold na mesma câmera. São tratamentos de imagem offline. O shader do jogo usa LUT sRGB de 64³, grade 288 × 176, dithering Bayer e scanlines. Metallic Fever mostra um instante da distorção cromática.
- **capturas/** contém os renders individuais e o estudo Midas. A porta de pedra continua identificável nos três exemplares. Veios e crescimento cúbico cobrem progressivamente o pivô. São estados cenográficos.
- A rodada seguinte ampliou esse estudo para seis estados da mesma porta e três mecanismos de fechadura com abertura animada. Ver [Midas e fechaduras](interacoes_estudo/LEIA-ME.md).
- A revisão do horizonte monetário e dos dois mirantes laterais está em [Oceano dos Tesouros](oceano_estudo/LEIA-ME.md).

### Matriz de revisão do §28

As pranchas `estudo_A.png` a `estudo_D.png` ficam em `captures/gilded_study_matrix/`. Cada prancha mostra a perspectiva de exploração com o filtro misto do Godot, a mesma imagem sem pós-processamento, a vista geral, o detalhe, o modelo sem materiais, o wireframe, os elementos procedurais isolados e duas amostras do parâmetro estudado. As imagens individuais ficam na mesma pasta.

| Estudo | Comparação com câmera e luz fixas |
| --- | --- |
| A | Deslocamento lateral alternado entre camadas dos monólitos |
| B | Raio das moedas instanciadas em pontos fixos |
| C | Elevação dos dentes superiores e de seus selos |
| D | Compressão vertical das massas suspensas |

O Blender lê o arquivo em `malhas_3000`. As variações são feitas em memória e preservam os totais de **2.632**, **2.985**, **2.916** e **2.994** vértices avaliados, respectivamente. O Godot aplica o shader e a LUT usados na exploração aos quatro renders, com a altura de scanline da moldura do jogo. A escolha autoral do visual da dungeon continua em revisão.

Para reproduzir a partir da raiz do projeto, abra o arquivo leve em Blender 5.2 com `--background --factory-startup <arquivo.blend> --python-exit-code 4 --python tools/render_gilded_study_matrix.py`. A seguir, rode `Godot_v4.7.2-stable_win64_console.exe --path . -s res://tools/filter_gilded_study_matrix.gd` e `python tools/sheet_gilded_study_matrix.py`.

Na base `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`, o Blender MCP iniciou os renders e retornou código 0 para a matriz e para os reenquadramentos. O Godot registrou quatro `FILTERED_STUDY` de 880 × 495. O Python confirmou 36 imagens e quatro pranchas. As comparações de parâmetros tiveram mudança detectável nas quatro cenas. O arquivo leve manteve o blob Git `09681edb4579c7555e0d9aa794fe621f377ff79e`. Os logs e a contagem avaliada estão na pasta das pranchas.

A auditoria visual encontrou dois limites de leitura. Em B, o canal distante continua dominado pela textura do leito e as moedas separadas só se destacam no detalhe. Em C, a forma retangular dos dentes permanece visível mesmo com o reenquadramento. As pranchas comparam a arte da maquete. Caminhada, colisão e enquadramento de personagens pertencem às capturas separadas do Godot.

## Edição

O [arquivo de materiais](materiais/LEIA-ME.md) reúne as fontes editáveis e as dez amostras da biblioteca do §13. Inclui pranchas dos renders Blender e do filtro do jogo.

As cenas têm coleções separadas para solo, silhuetas, conjuntos procedurais, câmeras e luz. Cada cena tem uma seed reproduzível. Os blocos são malhas com chanfro não destrutivo. As moedas são discos instanciados em pontos por Geometry Nodes, com o raio exposto no modificador **Instanced currency**. Os materiais Stone, Gold, Bronze, Ivory, Slag e Glint compartilham controles de cor, rugosidade, metalicidade e relevo procedural nos nós.

Em **estudos.py**, os parâmetros dos conjuntos controlam contagem e altura das camadas, deslocamento, inclinação, raios das fechaduras e as fases de crescimento mineral. Eles são parâmetros do estudo. Os nomes dos objetos seguem os estudos do briefing e as inscrições de teste usam traços abstratos.

## Referências verificadas

| Referência | Fonte e período | Aplicação nos estudos |
| --- | --- | --- |
| Zdzisław Beksiński, pinturas do período fantástico | [Museu Histórico de Sanok, fim dos anos 1970 e início dos 1980](https://muzeum.sanok.pl/zbiory-muzealne/zdzislaw-beksinski/malarstwo/) | Silhuetas deslocadas, arquitetura fossilizada contra um horizonte iluminado e matéria entre metal e osso |
| Atlus, *Shin Megami Tensei II* | [Nintendo, jogo original de 1994 e guia de exploração](https://www.nintendo.co.jp/wii/vc/vc_smt2/vc_smt2_05.html) | A perspectiva interna torna legíveis o vão no fim do corredor, a direção do próximo passo e a silhueta de quem ocupa o centro da cena. São pontos de comparação para as câmeras de exploração do Survival. |
| Moshe Safdie, Habitat 67 | [Arquivo Moshe Safdie, McGill, Expo 67](https://cac.mcgill.ca/moshesafdie/exhibitions.html) | Empilhamento desencontrado, saliências e vazios entre blocos |
| William Pereira, Geisel Library | [UC San Diego Library, 1970](https://library.ucsd.edu/_files/about/documents/geisel-building-guide.pdf#page=2) | Apoios inclinados estreitos sob uma massa mais larga. O contraste serve para avaliar os blocos suspensos da Cunhagem e o espaço livre sob eles. |
| Kallmann McKinnell & Knowles, Boston City Hall | [Arquivo municipal de Boston, 1968](https://www.boston.gov/sites/default/files/file/2024/01/224.07%20Boston%20City%20Hall%20Study%20Report%20AMENDED%20DRAFT%20with%20Petition.pdf#page=25) | Volumes em balanço e reentrâncias fundas sob as projeções. A relação entre as massas serve para ler as entradas da Catedral sob as coberturas de pedra. |
| Denys Lasdun, Royal National Theatre | [Historic England, 1969–1976](https://historicengland.org.uk/listing/the-list/list-entry/1272324#details) | Lajes sobrepostas, passarelas exteriores e torres que interrompem os planos horizontais. São referências para distinguir a travessia coberta da abertura para o Oceano dos Tesouros. |
| Giovanni Battista Piranesi, *The Giant Wheel* | [Metropolitan Museum of Art, c. 1749–50](https://www.metmuseum.org/art/collection/search/362675) | Escala da roda e sobreposição de mecanismos |
| Pieter van der Heyden, a partir de Pieter Bruegel, *Avaritia* | [Metropolitan Museum of Art, 1558](https://www.metmuseum.org/art/collection/search/338698) | Acúmulo material e estruturas híbridas em volta de uma passagem |
| Hieronymus Bosch, *Death and the Miser* | [National Gallery of Art, c. 1485/1490](https://www.nga.gov/artworks/41645-death-and-miser) | Valor da riqueza como tentação e perda de função na transformação de Midas |
| Toshio Shibata, *Shimogo Town, Fukushima Prefecture* | [MoMA, 1990](https://www.moma.org/collection/works/51207) | Relação entre um canal, um fluxo e grandes superfícies minerais |
| Tesouro de Hoxne, autores individuais desconhecidos | [Suffolk Heritage Explorer, depósito romano tardio com moedas de 407–408](https://heritage.suffolk.gov.uk/Monument/MSF16162) | Moedas de ouro, prata e bronze junto a recipientes encaixados e ferragens. A variedade de materiais e de formas de armazenamento serve de referência para os estudos de tesouro compactado e de cofres. |

## Integração no jogo

- O [catálogo técnico](CATALOGO_TECNICO.md) cruza fontes Blender, geometria GLB, cenas nativas e medições de renderização. Inclui o teste de agrupamento das pedras por sala e material.
- Runs modernas carregam a Boca Dourada como Estrato 3. Saves legados sem o marcador autoral continuam usando o mapa gerado antigo.
- Baús comuns têm **25%** de chance de Mimic somente nesta dungeon; os demais estratos preservam os **35%** globais.
- Acumuladores recebem bônus por Macca do grupo nas faixas 0% / 10% / 20% / 30%, somente em ATK, MAK, DEF e MEF. Ladrões retiram 10% do saldo atual, com mínimo possível de 5 e teto de 40 por turno, devolvem o acumulado ao morrer e escapam definitivamente com ele após o terceiro turno.
- No jogo, a planta alimenta as malhas navegáveis. As salas instanciam os modelos de `The_Gilded_Maw_Monuments.blend`, produzidos via Blender MCP. O arquivo contém 15 variações de sala e a paisagem externa da zona III. Os GLBs em `assets/generated/survival/the_gilded_maw/landmarks/` têm até 2.940 vértices exportados por modelo. A D-242 adotou o fundo da opção B, com a cúpula ondulada retirada. [Fundo atual dos mirantes](oceano_estudo/LEIA-ME.md#fundo-da-opção-b).
- Ophaniel continua planejado. Não existe battler local identificado para ele e o briefing proíbe redesenhar sua arte ou alterar suas mecânicas sem autorização; por isso a integração mantém o guardião atual do sistema até uma decisão específica.

## Direção sonora conceitual

O Oceano dos Tesouros deve soar como ondas formadas por dinheiro. A corrente, as cristas e as moedas que saltam e caem sobre pedra seca já têm movimento no modelo. As formas atuais servem de referência para o som das ondas monetárias, da cascata e da queda de moedas em profundidade. [Fluido monetário e trajetória das moedas](oceano_estudo/LEIA-ME.md).

| Matéria sonora do §25 | Referência disponível no projeto |
|---|---|
| Correntes, fechaduras, trancas e ressonâncias metálicas | Os estudos de ferragens mostram encaixes, folhas que giram e duas dobradiças independentes nos cofres. [Cofres e fechaduras](interacoes_estudo/LEIA-ME.md#cofres-encaixados-da-catedral). |
| Rangidos dentários | A dentição foi modelada com fendas e contatos entre peças de metal mineralizado. [Dentição da Mandíbula](CATALOGO_TECNICO.md#dentição-da-mandíbula). |
| Pedra tensionada e impactos de massas gigantescas | Os monólitos deslocados e suspensos dão a referência para material e escala. [Monólitos da Casa da Cunhagem](CATALOGO_TECNICO.md#monólitos-da-casa-da-cunhagem). |
| Sons de contagem, ecos metálicos e ruídos de estruturas invisíveis | O §25 indica esses motivos para exploração conceitual. Fonte, momento e alcance seguem abertos. |

Esta etapa documenta o conceito. A busca pelos componentes de áudio nas cenas e nos scripts da Boca Dourada encontrou os movimentos dos modelos e nenhuma reprodução sonora própria do estrato. A produção de áudio depende de autorização específica, conforme o §25.

## Reprodução e revisão

- Blender 5.2.2 LTS. Em PowerShell, passe o caminho de **estudos.py** para `blender.exe --background --factory-startup --python-exit-code 4 --python $script -- --capture --technical --diagnostics`.
- Rode `python comparativos.py` com Pillow e NumPy para reconstruir as pranchas e os estudos de filtro. Os PNGs de origem são renders Cycles e Workbench.
- O MCP retornou WinError 10053 na negociação e depois informou que não havia cena conectada. O .blend e os renders foram efetivamente produzidos pelo executável local do Blender.
- A reabertura com `blender.exe --background --factory-startup <arquivo.blend> --python-exit-code 4 --python-expr <checagem>` retornou 0. Foram encontradas quatro cenas com câmera ativa e pelo menos quatro câmeras em cada uma, 62/101/184/243 objetos e quatro grupos de instanciamento. A lista de materiais próprios contém seis entradas.
- A captura da travessia 3D pode ser reproduzida com `tools/capture_gilded_maw_gameplay.gd`. Passe `-- --landmarks` para obter as seis vistas fixas, incluindo o horizonte monetário. A aprovação final do visual continua pertencendo ao autor.

### Crítica da rodada

O estudo B comunica fontes invertidas e canais, mas o formato das moedas desaparece nas ondas distantes. Em C e D, alguns dentes ainda conservam a silhueta de lingotes retangulares. No jogo, as salas compartilham módulos de alvenaria e arcos. A distinção entre zonas depende dos relevos e da composição local. Fechaduras douradas, senhas, pagamentos ambientais, a transformação progressiva de Midas e o encontro próprio de Ophaniel continuam ausentes. A planta, a navegação, as exceções de Mimic, Greed Scaling e roubo estão integradas e cobertas por testes.
