# Boca Dourada · catálogo técnico e desempenho

## Arquivos de origem e uso

| Arquivo | Conteúdo e etapa |
|---|---|
| [The_Gilded_Maw_Estudos.blend](The_Gilded_Maw_Estudos.blend) | Quatro maquetes de pesquisa A–D, materiais procedurais, câmeras de estudo e Geometry Nodes para as moedas. Gerador `estudos.py`. |
| [The_Gilded_Maw_3000.blend](malhas_3000/The_Gilded_Maw_3000.blend) | Quatro versões leves das maquetes. O gerador `malhas_3000.py` simplifica curvas e superfícies e contabiliza as moedas instanciadas. |
| [The_Gilded_Maw_Monuments.blend](../../survival/the_gilded_maw/The_Gilded_Maw_Monuments.blend) | Fonte das 15 variantes de salas. O gerador `tools/model_gilded_landmarks.py` exporta as variantes e os módulos costeiros. |
| [Sea_Of_Hoards.blend](oceano_estudo/Sea_Of_Hoards.blend) | Superfícies, cristas, torres, moedas e mirante. A corrente e os saltos entram no Godot. |
| [Fluido_Monetario.blend](oceano_estudo/Fluido_Monetario.blend) | Nove formas do §12.3 com 12 controles e [pacote animado no Godot](oceano_estudo/LEIA-ME.md#cenas-animadas-no-godot). |
| [Midas_e_Fechaduras.blend](interacoes_estudo/Midas_e_Fechaduras.blend) | Porta em seis estados e três fechaduras com os dois momentos de abertura. |
| [Gravador_da_Catedral.blend](interacoes_estudo/Gravador_da_Catedral.blend) | Sulcos editáveis nas cinco placas do estudo da Catedral das Fechaduras. |
| [Cofres_Encaixados.blend](interacoes_estudo/Cofres_Encaixados.blend) | Fechaduras concêntricas com um cofre dentro da folha externa e dobradiças independentes. |
| [Fechaduras animadas no Godot](interacoes_estudo/LEIA-ME.md#fechaduras-animadas-no-godot) | Quatro cenas nativas com os três tipos de fechadura e as duas dobradiças independentes do cofre duplo. |
| [Abobadas_da_Boca_Dourada.blend](Abobadas_da_Boca_Dourada.blend) | Planta modular das 50 câmaras e 59 passagens, com escala e pontos de encaixe extraídos da cena do Survival. |
| [Abobadas_da_Boca_Dourada_Tetos.blend](Abobadas_da_Boca_Dourada_Tetos.blend) | Planta modular da `v.0012` com coberturas, cortes de inspeção e os 100 focos dourados da cena. |
| [Abobadas.scn](interacoes_estudo/abobadas_exportadas/Abobadas.scn) | Planta de exploração empacotada para o Godot, com as 50 salas, 59 passagens e 100 focos nas posições do estudo. |
| [Boca_Dourada_Visita.scn](interacoes_estudo/visita_exportada/Boca_Dourada_Visita.scn) | [Visita em primeira pessoa](oceano_estudo/LEIA-ME.md#visita-costeira-com-cenário-3d-completo) com planta, fundo da opção B, mar, 14 saltos costeiros e as dez salas das Fontes de Midas animadas. |
| [Abobadas_da_Boca_Dourada_Visita.blend](visita/Abobadas_da_Boca_Dourada_Visita.blend) | Planta editável com 202 câmeras de exploração e os dois mirantes montados com o oceano animado. |
| [Monolitos_da_Cunhagem.blend](Monolitos_da_Cunhagem.blend) | Operador da Casa da Cunhagem com três estudos e controles da malha no Blender. |
| [Denticao_da_Mandibula.blend](Denticao_da_Mandibula.blend) | Arcada editável de `V-P3`, com os 17 dentes, seis selos e a estrutura da sala com teto. |
| [Arena_da_Mandibula.blend](interacoes_estudo/Arena_da_Mandibula.blend) | Prévia de batalha do estudo D, com o piso alinhado à base de três silhuetas 2D do Survival. A [exportação](interacoes_estudo/LEIA-ME.md#exportação-da-arena) fornece quatro GLBs e a cena nativa do Godot. |
| [Compressao_do_Tesouro.blend](Compressao_do_Tesouro.blend) | Crista, torre e moedas do Oceano dos Tesouros em peças de origem, compressão, fundição e miniatura. |
| [Midas_Ponte_e_Fonte.blend](interacoes_estudo/Midas_Ponte_e_Fonte.blend) | Ponte e fonte em seis estados por objeto. |
| [Ponte_de_Midas_Animada.blend](interacoes_estudo/Ponte_de_Midas_Animada.blend) | Crescimento editável da crosta das duas margens até formar a travessia, com o leito do canal preservado. |
| [Estados ambientais de Midas no Godot](interacoes_estudo/LEIA-ME.md#estados-exportados-para-godot) | 18 cenas nativas independentes com os seis estados da porta, da ponte e da fonte. |

Os materiais dos arquivos artísticos guardam os nós editáveis. Os GLBs de sala usam imagens embutidas em materiais já preparados para exportação. `tools/pack_gilded_vault_models.gd` empacota os monumentos, o horizonte e o mirante em cenas nativas. A cúpula retirada pela D-247 está arquivada em `gold_cloud_vault.scn` com sua animação de origem. O Godot acrescenta o filtro da exploração, a corrente e o brilho das moedas.

## Abóbadas modulares na escala do Survival

A cena **Boca Dourada · planta modular** reúne as câmaras e passagens do §12.8 nas posições de jogo. Os nomes dos módulos são os IDs da planta. Cada coleção pode ser inserida pelo Asset Browser. Para editar a malha de uma instância na planta, abra a coleção de origem ou transforme a instância em objetos reais no Blender. As cenas **Inspeção** mostram as cinco zonas, os dois parapeitos e o corte de uma passagem com o teto removido apenas na vista de inspeção. As cenas **Exploração** guardam a altura, o campo vertical e o recuo da câmera do Survival, com a cúpula dourada e as câmaras vizinhas montadas.

O Godot emitiu 1.585 quads de piso, 1.562 quads de paredes e 335 quads de teto. O Blender reabriu o arquivo final e comparou a posição e a orientação dos 3.482 quads. Cada câmara tem 5 × 5 unidades. A câmera foi medida em 0,2105 unidade acima do piso, com campo vertical de 77,73°. Os vãos dos corredores e as bordas dos mirantes vieram da malha da cena. Nos dois mirantes, a barreira da grade continua em vigor mesmo onde o modelo abre a vista para fora. As coleções trazem os marcos existentes, entre eles reservatórios, plataformas, arcos de fechadura e os cofres em forma de dentes.

Uma primeira exportação passou de 3.000 vértices na sala `IV-P1`. O gerador agora exporta os pisos retangulares das câmaras como um quad contínuo de mesmo contorno e área. A planta editável mantém a subdivisão por célula. `--check-glb` abriu 109 exportações e mediu um máximo de 2.992 vértices em `IV-P1`. No arquivo editável, o maior módulo foi `III-L2`, com 1.188 vértices. Um novo detalhe em `IV-P1` pode ultrapassar o teto de exportação. Os materiais procedurais e a iluminação da prévia precisam de tratamento próprio para uso como novos recursos no Godot. As portas articuladas, os gatilhos e a transformação de Midas pertencem às respectivas interações.

Reprodução com o Godot 4.7.2 e o Blender 5.2 na base `5af701c0dba3156f256c31fac130f436d631d8e0` (main e `origin/main` em `0 0`):

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_vault_modules/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 480 -s res://tools/export_gilded_vault_grid.gd
$d03Blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Vaults='assets/generated/ambiente-e-interacoes/the_gilded_maw/Abobadas_da_Boca_Dourada.blend'
& $d03Blender -b --python-exit-code 4 --python tools/model_gilded_vault_modules.py
& $d03Blender -b $d03Vaults --python-exit-code 4 --python tools/model_gilded_vault_modules.py -- --check-glb
```

`--glb-dir` preserva as exportações em uma pasta indicada dentro do projeto. As capturas usam `-- --render I-P3 II-P3 III-P3 III-L2 III-L3 IV-P3 V-P3 I-P1--I-P2 --pov V-P3`. O filtro do jogo foi aplicado no Godot à vista `V-P3_pov`. `verify_survival_gilded_maw.gd` e `verify_survival_gilded_maw_world.gd` registraram zero falhas. [Planta renderizada](../../../../captures/gilded_vault_modules/planta_raw.png) · [Prancha de módulos](../../../../captures/gilded_vault_modules/modulos.png) · [Relatório por módulo](../../../../captures/gilded_vault_modules/model.json).

## Monólitos da Casa da Cunhagem

O operador do §12.1 usa a planta e a câmera da sala `I-P3`. O arquivo traz uma base para comparação, um ensaio de fratura e erosão e um ensaio de suspensão e interseção. Numa fratura, o bloco é dividido em duas malhas fechadas com um vão entre elas. A erosão corta os cantos. A cor usa a projeção mineral do gerador original da Boca Dourada.

Os 14 controles ficam em **Cena → Propriedades personalizadas**. `dimensoes` contém largura, profundidade e espessura. `escala`, deslocamentos horizontal e vertical, `rotacao` e `assimetria` afetam a composição. `intersecao` altera a separação vertical das camadas. `suspensao` eleva principalmente as superiores. `densidade` aproxima ou afasta as duas pilhas. `seed`, `blocos`, `proporcao_ouro`, `fraturamento` e `erosao` completam o conjunto. Após a edição, use o comando abaixo no console Python do Blender apontando para o seu checkout do projeto.

```python
import bpy, runpy
runpy.run_path(r"C:/caminho/Exodus/tools/model_gilded_monoliths.py")["regenerate"](bpy.context.scene)
```

Para reproduzir, use `blender -b --python-exit-code 4 --python tools/model_gilded_monoliths.py`. Reabra o arquivo com `blender -b <Monolitos_da_Cunhagem.blend> --python-exit-code 4 --python tools/model_gilded_monoliths.py -- --render`. `--verify` faz as mesmas verificações geométricas sem renderizar. Para fornecer parâmetros via JSON, passe `-- --config dados.json --output novo.blend`. O Godot aplica o filtro com `--path . --quit-after 240 -s res://tools/filter_gilded_study_matrix.gd -- gilded_monoliths base_pov fratura_pov suspensao_pov`.

Na base `98f5df6f79d34d73808ce6f3dbcc6922ee616f71`, a reabertura identificou mudanças na malha ou no material para os 14 controles e reproduziu a mesma malha com a mesma seed. `blender -b <Monolitos_da_Cunhagem.blend> --python-exit-code 4 --python captures/gilded_monoliths/qa.py` verificou 48 combinações de corte, exportou as três variantes em GLB e lançou raios da câmera para as três aberturas de `I-P3`. O maior GLB de ensaio teve 1.050 vértices. Este teste mede as linhas centrais na altura da câmera. O espaço ocupado pelos blocos pode variar com ajustes futuros. [Comparação no Blender](../../../../captures/gilded_monoliths/comparacao.png) · [Resultados de geometria](../../../../captures/gilded_monoliths/monoliths.json) · [Auditoria das exportações](../../../../captures/gilded_monoliths/qa.log).

O Godot abriu os três GLBs em memória na sala real de `I-P3` e registrou nove quadros com o piso, os núcleos e o filtro da exploração. A captura usa `--path . --quit-after 600 -s res://captures/gilded_monoliths/capture_in_survival.gd` com o perfil isolado `captures/gilded_monoliths/survival_profile`. As fendas oblíquas são legíveis na vista de inspeção. Do nível do jogador, parte delas se confunde com a sombra sob as pilhas. A escolha da composição e o ensaio em movimento seguem pendentes. [Três orientações por variante na cena do Survival](../../../../captures/gilded_monoliths/comparacao_survival.png) · [Log da cena real](../../../../captures/gilded_monoliths/survival_preview.log).

## Dentição da Mandíbula

O operador do §12.4 abre na cena **Mandíbula · corte e controles**, com a composição de `V-P3` como referência. **Cobertura** mostra a sala montada. **Exploração** mantém as paredes, o teto e as salas vizinhas no campo da câmera. As três cenas mostram a mesma coleção editável de dentes. Em **Cena → Propriedades personalizadas**, `quantidade` recebe o total superior e inferior. Os demais controles ajustam tamanho, espaçamento, curvatura, assimetria, sobreposição, desgaste, proporção metálica, deformação e espessura do suporte arquitetônico.

`encaixes` aceita JSON por posição. As chaves `S01…` identificam os dentes superiores e `I01…` os inferiores. `posicao` e `rotacao_graus` posicionam o dente e o selo. `rachadura` recebe `ponto`, `normal` e `abertura` nas coordenadas do monumento antes da rotação da sala. `fundir_com` recebe `Stone footing -1` ou `Stone footing 1`. O dente tem de intersectar parcialmente o bloco. A união preserva a extensão do conjunto e mantém os materiais ao redor do contato. Após editar os controles, execute o comando abaixo no console Python do Blender a partir de um checkout do projeto.

```python
import bpy, runpy
runpy.run_path(r"C:/caminho/Exodus/tools/model_gilded_dentition.py")["regenerate"](bpy.context.scene)
```

Na `main` em `98f5df6f79d34d73808ce6f3dbcc6922ee616f71`, `blender -b --python-exit-code 4 --python tools/model_gilded_dentition.py` salvou o estudo. A reabertura com `-- --render` testou os dez controles individualmente e comparou a configuração neutra com a malha de origem. A sala exportou com **2.786 vértices**. Uma cópia gerada com `-- --config captures/gilded_dentition/qa_encaixes.json --output captures/gilded_dentition/qa_encaixes.blend` exportou com **2.862 vértices**. Nesse ensaio, uma rachadura produziu dois fragmentos fechados, uma fusão manteve volume e contorno, e a tentativa com um dente separado foi recusada preservando a geometria anterior. [Log da reabertura e renderização](../../../../captures/gilded_dentition/render.log) · [Validação dos encaixes](../../../../captures/gilded_dentition/assembly_verify.log).

Os cortes de inspeção deixam ver selos e rachaduras que perdem leitura na sombra da câmera baixa. Os arranjos definitivos dos portais, colunas e grades e a operação dos mecanismos de retenção ainda dependem da composição aprovada. [Detalhes de geometria](../../../../captures/gilded_dentition/denticao.png) · [Primeira pessoa com filtro](../../../../captures/gilded_dentition/pov_filtered.png).

## Compressão do tesouro

O operador do §12.6 reaproveita a crista, os três níveis de uma torre e 12 moedas de ouro, cobre e prata de `III-P3`. O arquivo abre na fundição. As cenas de **compressão** e **fundição** têm `pressao` e `soterramento` em **Cena → Propriedades personalizadas**. A pressão reduz a espessura das moedas. O soterramento eleva uma crista junto à face interna da torre, voltada para a passagem. O ensaio em miniatura reduz os três níveis até a dimensão maior coincidir com o diâmetro da moeda ao lado.

Para reconstruir a cena selecionada após editar os controles, use o console Python do Blender com o caminho do seu checkout.

```python
import bpy, runpy
runpy.run_path(r"C:/caminho/Exodus/tools/model_gilded_hoards.py")["regenerate"](bpy.context.scene)
```

O comando que reproduz o ensaio é `blender -b --python-exit-code 4 --python tools/model_gilded_hoards.py -- --lado 1 --pressao 0.5 --soterramento 0.5`. A reabertura com `-- --render` verifica e grava as quatro vistas. A função `weld(scene, host, addition)` permite trabalhar com cópias de dois sólidos fechados escolhidas pelo artista. Ela valida contato, volume e contorno antes de incorporar a segunda malha à primeira. A incorporação de uma estátua específica depende da malha escolhida para o estudo.

Na `main` em `804e51a2164682038c67d09d6ccdaf72f212d422`, a espessura medida das 12 moedas passou à metade. Nove se fundiram com os três níveis de pedra. As três soltas continuam visíveis. O GLB da fundição teve **1.302 vértices**. A margem oposta, em outra configuração de teste, soldou dez moedas e três blocos, com **1.400 vértices**. A reconstrução repetida produziu a mesma geometria. Um valor inválido preservou a última malha válida. [Prancha geométrica](../../../../captures/gilded_hoards/compressao.png) · [Contagens](../../../../captures/gilded_hoards/compression.json) · [Teste de reconstrução](../../../../captures/gilded_hoards/qa_reconstrucao_final.log) · [Margem oposta](../../../../captures/gilded_hoards/qa_margem_oposta.log).

`Godot --path . -s res://captures/gilded_hoards/capture_hoard_in_survival.gd` abriu o GLB em memória e gravou oito imagens no perfil isolado. Na sala renderizada, a crista amplia o volume de ouro na lateral. A câmera baixa e o filtro escondem boa parte da junta com a pedra. Três raios do centro para os acessos ficaram livres à altura da câmera. A checagem cobre essas linhas de visão. A decisão sobre a ocupação final e o teste de caminhada com a arte escolhida seguem pendentes. [Antes e depois em primeira pessoa](../../../../captures/gilded_hoards/survival.png) · [Quatro direções](../../../../captures/gilded_hoards/quatro_vistas.png) · [Teste das linhas centrais](../../../../captures/gilded_hoards/approaches.log).

## Modelos que o jogo carrega

Cada linha foi comparada entre GLB e `.scn` nativa. Os vértices são exportados, incluindo divisões de UV e normais. As superfícies delimitam os grupos de material. O relatório JSON inclui os tamanhos em bytes, os limites locais, a quantidade de materiais e as texturas.

| Modelo | Vértices | Triângulos | Superfícies |
|---|---:|---:|---:|
| `zone_1_0` | 648 | 340 | 15 |
| `zone_1_1` | 624 | 328 | 14 |
| `zone_1_2` | 648 | 340 | 15 |
| `zone_2_0` | 2.152 | 1.176 | 28 |
| `zone_2_1` | 2.248 | 1.232 | 30 |
| `zone_2_2` | 2.492 | 1.348 | 30 |
| `zone_3_0` | 2.728 | 1.524 | 39 |
| `zone_3_1` | 2.728 | 1.524 | 39 |
| `zone_3_2` | 2.728 | 1.524 | 39 |
| `zone_4_0` | 2.940 | 1.492 | 34 |
| `zone_4_1` | 2.280 | 1.160 | 32 |
| `zone_4_2` | 2.280 | 1.160 | 32 |
| `zone_5_0` | 2.638 | 1.410 | 31 |
| `zone_5_1` | 2.638 | 1.410 | 31 |
| `zone_5_2` | 2.638 | 1.410 | 31 |
| `sea_horizon` | 2.546 | 2.184 | 50 |
| `sea_lookout` | 1.104 | 616 | 22 |

Os monumentos têm UV e normais em todas as superfícies. As posições e os limites das cenas nativas foram extraídos com os transforms das hierarquias. Cada módulo de sala entra na origem do centro correspondente da grade. A navegação segue as células e a fronteira do mirante. As formas decorativas são instanciadas sobre essa estrutura. Os geradores atuais entregam a malha leve única de cada modelo. A duração do carregamento em máquinas diferentes e a necessidade de LODs por modelo ainda precisam de medição.

[Manifesto GLB/Godot](../../../../captures/gilded_render_audit/assets.json)

## Tetos, aberturas e focos dourados

Na `v.0012`, o Survival cobre as salas e os corredores da Boca Dourada com malhas de pedra. O teto sobe onde o relevo dos modelos pede espaço. As células na borda dos mirantes `III-L2` e `III-L3` continuam abertas para o oceano animado. As paredes chegam ao teto nas bordas internas. Cada um dos 100 núcleos existentes ilumina uma faixa do piso com um foco dourado. A energia do foco compensa a distância até o piso.

Em `98f5df6f79d34d73808ce6f3dbcc6922ee616f71`, `Godot --headless --path . --fixed-fps 60 --quit-after 1800 -s res://tests/verify_survival_gilded_maw_world.gd` passou de `room roofs=0`, `gold spots=0` e `failures=2` para `room roofs=50`, `gold spots=100` e `failures=0`. A checagem também confirmou as duas saídas visuais para o mar, as 14 moedas que pousam nas bordas e o limite de vértices por malha. As regressões de mapa da Boca Dourada, Necrópole e Santuário do Outro tiveram zero falhas. [Falha original](../../../../captures/gilded_roof/red.log) · [Teste após a correção](../../../../captures/gilded_roof/green.log).

O novo painel veio de `audit_gilded_maw_render.gd -- --room-atlas --atlas-label=teto` e `python tools/sheet_gilded_room_atlas.py --atlas-label teto`. A captura contém 202 quadros. `audit_gold_spots.gd` registrou 16 pares com os focos acesos e apagados. Na vista oeste de `V-P3`, o efeito se concentra no piso à direita do personagem. A curva do teto perde detalhe onde o filtro escurece as junções com as paredes. [Antes e depois](../../../../captures/gilded_render_audit/room_atlas_teto/teto_antes_e_depois.png) · [Atlas com teto](../../../../captures/gilded_render_audit/room_atlas_teto/panorama.png) · [Comparação dos focos](../../../../captures/gilded_roof/comparacao_focos.png) · [Log dos focos](../../../../captures/gilded_roof/spot_audit.log).

### Pedra escura da Catedral

A D-243 aplica às paredes da Zona IV o mesmo material mineral escuro usado no teto. Na `v.0033`, a gravação percorreu os mesmos dois passos do comparativo. A área de exploração coincidiu pixel a pixel com a opção B nos 240 quadros. [Comparação A/B](../../../../captures/gilded_cathedral_paleta/catedral_pedra_A_B.mp4) · [Captura da versão aplicada](../../../../captures/gilded_cathedral_paleta/catedral_pedra_escura_survival.mp4) · [Verificação dos quadros](../../../../captures/gilded_cathedral_paleta/D243_comparacao_final.json).

Na base `4939064c39a31182cfd988f205bfa89a8db43088`, o teste `verify_survival_gilded_maw_world.gd` encontrou as cinco divergências esperadas antes da alteração. Na implementação, confirmou cinco malhas de parede na Catedral com a pedra escura, 19 malhas de parede com a pedra das demais zonas, o material de piso e zero falhas na cena mundial. [Antes](../../../../captures/gilded_cathedral_paleta/D243_antes.log) · [Depois](../../../../captures/gilded_cathedral_paleta/D243_depois.log).

### Planta Blender com as coberturas

O arquivo atualizado abre na planta das 50 câmaras e 59 passagens. As cenas **Cobertura** mostram a forma exterior. As cenas **Inspeção** retiram o teto para deixar os monumentos visíveis. O Blender reabriu 4.722 quads do Godot, incluindo 1.575 de teto, e confirmou posição, direção e ângulo dos 100 focos. As dez células a céu aberto coincidem com as duas bordas dos mirantes. As 240 superfícies não planas seguem a diagonal de triangulação do Godot. [Planta superior](../../../../captures/gilded_vault_modules/tetos/planta_raw.png) · [Coberturas e cortes](../../../../captures/gilded_vault_modules/tetos/coberturas.png).

Durante a exportação, a simplificação de faces coplanares preserva a área por plano. Nas duas salas da Catedral em que o módulo montado excede 3.000 vértices, a exportação grava o monumento e o casco na mesma origem. Monte `IV-P1.glb` com `IV-P1_casco.glb` e `IV-P4.glb` com `IV-P4_casco.glb`. A planta no Blender já traz as duas montagens. O Godot importou os **111 GLBs** com as mesmas contagens do manifesto e um máximo de **2.940 vértices por arquivo**. [Manifesto de montagem](../../../../captures/gilded_vault_modules/tetos/model.json) · [Log da importação no Godot](../../../../captures/gilded_vault_modules/tetos/import.log).

Reprodução na `main` em `98f5df6f79d34d73808ce6f3dbcc6922ee616f71`.

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_vault_modules/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 480 -s res://tools/export_gilded_vault_grid.gd -- --grid-label=tetos
$d03Blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Tetos='assets/generated/ambiente-e-interacoes/the_gilded_maw/Abobadas_da_Boca_Dourada_Tetos.blend'
& $d03Blender -b --python-exit-code 4 --python tools/model_gilded_vault_modules.py -- --grid-label tetos --output $d03Tetos
& $d03Blender -b $d03Tetos --python-exit-code 4 --python tools/model_gilded_vault_modules.py -- --grid-label tetos --glb-dir captures/gilded_vault_modules/tetos/glb
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 480 -s res://captures/gilded_vault_modules/tetos/verify_glbs.gd
```

A iluminação em primeira pessoa no Blender perde detalhes que o shader de pedra e a iluminação do Survival revelam. A vista de exploração no Godot é a referência para julgar o acabamento. Na vista superior do Blender, os blocos salientes da Cunhagem e os dentes da Mandíbula deixam visível onde os monumentos avançam além da planta de pedra. [Visão do Survival](../../../../captures/gilded_render_audit/room_atlas_teto/panorama.png) · [Verificação do arquivo anterior](../../../../captures/gilded_vault_modules/tetos/arquivo_original.log).

### Planta com coberturas no Godot

A [cena nativa](interacoes_estudo/abobadas_exportadas/Abobadas.scn) abre sozinha no Godot e pesa 1,49 MB. Ela mantém os 109 módulos nas coordenadas da planta, com 100 focos dourados. São 111 peças exportadas, com máximo de **2.940 vértices por peça**. Os cascos de `IV-P1` e `IV-P4` entram como peças separadas no mesmo ponto que seus monumentos.

A exportação anterior tinha 327 superfícies de piso, parede e teto sem UV. A correção aplica a projeção mineral dos modelos de origem em coordenadas comuns da planta. A comparação verificou **59.033 triângulos com as mesmas posições e orientações** e UV nas **1.761 superfícies**. O Godot reutiliza as seis texturas de cor nas peças que compartilham a mesma imagem. [Manifesto com posições e contagens](interacoes_estudo/abobadas_exportadas/manifesto.json) · [Comparação das malhas](../../../../captures/gilded_vault_native/uv_parity.log).

O Godot 4.7.2 reabriu o pacote num projeto isolado, sem os GLBs, e registrou renderização a partir da sala de referência de cada zona. O auditor também rejeitou um manifesto de teste em que a origem de `IV-P1` estava deslocada. A cena empacota geometria, materiais e os focos estáticos. A prévia usa o filtro misto do jogo sobre esse cenário isolado. [Relatório do Godot](../../../../captures/gilded_vault_native/native_report.json) · [Controle de posição](../../../../captures/gilded_vault_native/negative.log) · [Prévia técnica filtrada](../../../../captures/gilded_vault_native/planta_nativa_filtrada.png).

Para reproduzir na base local `9560e7ba9e45093429d486953187f5f8b259075c`, exporte o Blender de coberturas e use [pack_gilded_vault_atlas.gd](../../../../tools/pack_gilded_vault_atlas.gd) como `pack.gd` em um projeto Godot vazio com Compatibility. Os caminhos do manifesto, da grade e dos GLBs são absolutos. Rode `verify` com o manifesto e a grade em um segundo projeto que contenha a cena salva e o auditor.

```powershell
$d03Audit = Join-Path $PWD 'captures/gilded_vault_native'
$d03Grid = Join-Path $PWD 'captures/gilded_vault_modules/grid_tetos.json'
$d03Manifest = Join-Path $PWD 'captures/gilded_vault_modules/tetos/model.json'
$d03Covers = 'assets/generated/ambiente-e-interacoes/the_gilded_maw/Abobadas_da_Boca_Dourada_Tetos.blend'
& $d03Blender -b $d03Covers --python-exit-code 4 --python tools/model_gilded_vault_modules.py -- --grid-label tetos --glb-dir "$d03Audit/glb_uv"
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Audit/godot_pack" --script res://pack.gd -- pack $d03Manifest $d03Grid "$d03Audit/glb_uv"
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Audit/godot_reopen" --script res://pack.gd -- verify $d03Manifest $d03Grid
```

### Travessia do cenário exportado

O teste usou o mapa aprovado, o registro das coberturas e a cena `Abobadas.scn` num projeto isolado do Godot 4.7.2. Foram verificadas **1.585 células de piso**, **2.394 uniões de piso** e **1.585 posições de cobertura**. Em cada união, os raios mediram o piso no centro e dos dois lados da divisa. As 2.394 transições entre células livres ficaram abertas à altura da câmera.

As **50 salas**, as **59 passagens** e os **dez circuitos laterais** foram alcançados. A menor rota tem **330 passos** até a arena. O eixo continua a ligar as 30 salas principais e a arena quando se retiram as 20 laterais do grafo de teste. Nas dez células dos dois mirantes, o parapeito foi detectado abaixo da linha dos olhos, a vista ficou livre nessa direção e a cobertura estava aberta como na referência. As outras 1.542 bordas externas tinham parede na altura da câmera. [Planta com a rota](../../../../captures/gilded_vault_traversal/travessia_verificada.png) · [Relatório](../../../../captures/gilded_vault_traversal/report.json).

As colisões temporárias do teste foram criadas dos pisos, paredes e tetos da própria cena exportada. Monumentos, decoração, combate e interações ficam fora desta verificação. O auditor detectou a retirada do piso de `I-P1` no controle negativo, com 25 células de piso ausentes e código de saída 1. [Controle negativo](../../../../captures/gilded_vault_traversal/negative.log).

Para reproduzir na base local `9560e7ba9e45093429d486953187f5f8b259075c`, coloque `Abobadas.scn` e o [auditor](../../../../tools/audit_gilded_vault_traversal.gd) como `audit.gd` na raiz de um projeto vazio do Godot. Passe os caminhos absolutos do mapa aprovado e do contrato de cobertura usado na exportação.

```powershell
$d03Map = Join-Path $PWD 'assets/generated/survival/the_gilded_maw/map.tres'
$d03Grid = Join-Path $PWD 'captures/gilded_vault_modules/grid_tetos.json'
.\Godot_v4.7.2-stable_win64_console.exe --path captures/gilded_vault_traversal/project --script res://audit.gd -- $d03Map $d03Grid
```

### Visita pelas 50 salas no Blender

O arquivo de visita abre na cena **Exploração · visita às salas**. A linha do tempo seleciona o enquadramento pelo nome da sala e pela direção. O quadro 1 mostra a entrada. Os quadros 201 e 202 mostram a borda dos mirantes leste e oeste. A planta ortográfica e os cortes originais ficam no seletor de cenas.

As câmeras usam a altura e a lente medidas no Survival. A montagem reaproveita as 50 salas e 59 passagens, os 100 focos dourados e os tetos. O oceano reaproveita os dois campos de metal, as quatro cristas e as 14 moedas do estudo animado. Os mirantes usam os pisos da própria planta. O arquivo reabriu com a geometria e as animações incorporadas. [Quatro vistas da visita](../../../../captures/gilded_vault_modules/tetos/visita/quatro_vistas.png).

As cinco pranchas organizam os 200 enquadramentos do centro das salas sem materiais, para conferir a continuidade das paredes, dos tetos e dos acessos. As duas vistas de borda também foram renderizadas com os materiais do Blender. [Zona I](../../../../captures/gilded_vault_modules/tetos/visita/zona_I.png) · [Zona II](../../../../captures/gilded_vault_modules/tetos/visita/zona_II.png) · [Zona III](../../../../captures/gilded_vault_modules/tetos/visita/zona_III.png) · [Zona IV](../../../../captures/gilded_vault_modules/tetos/visita/zona_IV.png) · [Zona V](../../../../captures/gilded_vault_modules/tetos/visita/zona_V.png).

```powershell
$d03Blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Art='assets/generated/ambiente-e-interacoes/the_gilded_maw'
$d03Visita="$d03Art/visita/Abobadas_da_Boca_Dourada_Visita.blend"
& $d03Blender -b --factory-startup "$d03Art/Abobadas_da_Boca_Dourada_Tetos.blend" --python-exit-code 4 --python tools/model_gilded_vault_modules.py -- --grid-label tetos --review-cameras --output $d03Visita
& $d03Blender -b --factory-startup $d03Visita --python-exit-code 4 --python tools/model_gilded_vault_modules.py -- --grid-label tetos --verify-review-cameras
```

Na árvore de trabalho sobre `fa1d8aacdd272ffdbd57cf121d8d72881b483374`, o Blender verificou 202 poses de câmera, 109 módulos, 100 focos e movimento nas 14 moedas e nas seis superfícies do oceano. [Verificação da reabertura](../../../../captures/gilded_vault_modules/tetos/visita/verify.log).

## Fontes de Midas em movimento

Na `v.0013`, as moedas das Fontes de Midas sobem da bacia até a abertura do reservatório invertido, seguindo a curva modelada. Cada moeda conserva a orientação e a fase inicial do modelo. A volta do ciclo fica encoberta pelas peças das duas extremidades. Os reflexos sobem pelos jatos com a velocidade longitudinal reaproveitada da corrente do mar de ouro.

Na `main` em `804e51a2164682038c67d09d6ccdaf72f212d422`, o teste em Godot acompanhou **52 jatos e 164 moedas nas dez salas**. As 164 moedas completaram um ciclo, com zero retornos visíveis. O mesmo teste confirmou o teto nos 50 centros de sala e os 100 focos dourados. Na captura com o filtro do Survival, o passo e o giro são comandos normais de exploração. As moedas finas ficam mais legíveis depois do giro, com a fonte mais próxima em `II-P3`.

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_fountains/profile_tests').FullName
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --fixed-fps 60 --quit-after 1800 -s res://tests/verify_survival_gilded_maw_world.gd
```

[Vídeo no Survival](../../../../captures/gilded_fountains/fontes_de_midas.mp4) · [Quadros](../../../../captures/gilded_fountains/fontes_de_midas_quadros.png) · [Log do teste](../../../../captures/gilded_fountains/green.log).

### Reflexos nos focos dourados

Na `v.0014`, os 20 focos das Fontes de Midas pulsam junto dos jatos. A luz amostra a faixa de reflexo no bordo de cada bacia. A altura do reservatório define a fase, e o movimento usa o mesmo relógio das moedas e do material ascendente. A energia máxima dos focos continua sendo a da montagem original.

Na `main` em `102ce4cfa1f83277437681fdfc1921e4410156af`, o teste acima encontrou `fountain spots=20 changing=0` antes da implementação e `fountain spots=20 changing=20 phase profiles=2` depois, com zero falhas. Os outros 80 focos ficaram estáveis na amostra. Em `II-P3`, a comparação com câmera, moedas e reflexos congelados alterou 1.115 pixels, com diferença máxima de 10 níveis por canal. Nesse ângulo, a mudança aparece sobretudo no jato acima da bacia e é discreta no filtro do Survival.

[Vídeo no Survival](../../../../captures/gilded_fountain_light/fontes_focos_dourados.mp4) · [Comparação](../../../../captures/gilded_fountain_light/comparacao.png) · [Falha original](../../../../captures/gilded_fountain_light/red.log) · [Teste após a integração](../../../../captures/gilded_fountain_light/green_final.log).

### Fontes na cena de visita

Execute [Boca_Dourada_Visita.scn](interacoes_estudo/visita_exportada/Boca_Dourada_Visita.scn) no Godot para iniciar o fluxo. A cena incorpora o controlador das fontes do Survival e associa cada foco à sua bacia pela posição no modelo. O material de corrente sobe pelos jatos no mesmo ritmo das moedas. Em `II-P3`, o reservatório invertido aparece escuro sob a abóbada, e as moedas se destacam ao passar pelo jato.

Na `main` em `4939064c39a31182cfd988f205bfa89a8db43088`, a cena abriu em projeto vazio sem dependências externas. O auditor confirmou que a animação inicia ao abrir a cena e constatou 52 segmentos de jato, 164 moedas subindo e retornando fora de vista e 20 focos reagindo ao fluxo. O teste dos mirantes reencontrou as 14 moedas costeiras pousando sobre a pedra, sete de cada lado. [Vídeo em `II-P3`, com e sem filtro](../../../../captures/gilded_fountains_review/fontes_de_midas_visita.mp4) · [Teste das fontes](../../../../captures/gilded_fountains_review/final.log) · [Teste dos mirantes](../../../../captures/gilded_fountains_review/coast.log).

## Atlas visual das 50 salas

Antes da revisão dos tetos, o Godot registrou 200 vistas do centro das salas, uma por direção, e mais duas na borda dos mirantes. São quadros de 804 × 490 da cena de exploração, com os modelos, a luz e o filtro do Survival. Para manter a comparação, a coleta pausa o céu no primeiro quadro e limpa o aviso de transição entre as zonas. As capturas incluem personagens e objetos que já ocupam as salas na seed usada pelo perfil de renderização.

[Panorama das cinco zonas e dos dois mirantes](../../../../captures/gilded_render_audit/room_atlas/panorama.png) · [I · Cunhagem](../../../../captures/gilded_render_audit/room_atlas/zona_I.png) · [II · Fontes](../../../../captures/gilded_render_audit/room_atlas/zona_II.png) · [III · Oceano](../../../../captures/gilded_render_audit/room_atlas/zona_III.png) · [IV · Catedral](../../../../captures/gilded_render_audit/room_atlas/zona_IV.png) · [V · Mandíbula](../../../../captures/gilded_render_audit/room_atlas/zona_V.png).

Os dois mirantes se distinguem das salas internas pelo parapeito e pela superfície monetária no horizonte. Nas zonas I, II, IV e V, seis das dez salas de cada zona usam o mesmo modelo principal. `V-P3` e `V-L3`, voltadas a leste, mostram a mesma arcada na mesma rotação. A diferença média de luminância foi de 1,9% no recorte central reamostrado. Essa medida localiza vistas parecidas para revisão. A recomendação é avaliar primeiro os pares em que a sala lateral perde a identidade em relação ao percurso principal. [Comparação de V-P3 e V-L3](../../../../captures/gilded_render_audit/room_atlas/mandibula_repeticao.png) · [Modelo e rotação por sala](../../../../captures/gilded_render_audit/room_atlas/rooms.json) · [Pares por zona](../../../../captures/gilded_render_audit/room_atlas/visual_review.json).

Reprodução na `main` em `98f5df6f79d34d73808ce6f3dbcc6922ee616f71`, com `git rev-list --left-right --count HEAD...origin/main` retornando `1 0`. A coleta usou os recursos locais de horizonte presentes no checkout.

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_render_audit/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --path . --quit-after 3600 -s res://tools/audit_gilded_maw_render.gd -- --room-atlas
python tools/sheet_gilded_room_atlas.py
```

O primeiro comando registrou `GILDED ROOM ATLAS | 50 rooms, 200 center frames, 2 coast frames`. O segundo cruzou os 50 IDs e centros com a planta autoral, abriu todos os quadros e confirmou as dimensões. O modo padrão de `audit_gilded_maw_render.gd` também executou sete posições e uma sequência de passos e giros com `failures=0`. [Log do atlas](../../../../captures/gilded_render_audit/room_atlas/capture.log) · [Log das pranchas](../../../../captures/gilded_render_audit/room_atlas/sheet.log) · [Regressão do perfil padrão](../../../../captures/gilded_render_audit/room_atlas/deployment_regression.log).

## Perfil na cena real

Godot 4.7.2, Compatibility/OpenGL 3.3, GeForce RTX 2050. Janela 816 × 624 e viewport 3D 828 × 490. O perfil mede mundo e HUD com as patrulhas desativadas no save de ensaio, o filtro ativo e VSync desligado só para a medição. As sete vistas fixas tiveram 36 quadros de aquecimento e 120 quadros por coleta. A amostra móvel executou dois passos e dois giros usando os comandos da própria exploração. Os tempos são os intervalos entre quadros apresentados, incluindo trabalho de CPU e renderização. As chamadas e os triângulos vêm do contador de objetos visíveis do viewport 3D.

Foram executadas três rodadas por condição. O teste agrupou as mesmas 1.350 pedras soltas por sala e material em 150 MultiMeshes temporários. Cada pedra conservou seu transform e material. A cena em produção usa 2.904 instâncias de malha, 583 recursos de malha e 95 materiais ativos. A cena de teste teve 1.554 instâncias de malha avulsas e os 150 grupos, com os mesmos totais de malhas e materiais compartilhados.

| Vista | Pico de chamadas atual → teste | P95 atual → teste |
|---|---:|---:|
| Cunhagem | 930 → 534 | 6,12 → 5,70 ms |
| Fontes | 1.076 → 696 | 8,46 → 7,70 ms |
| Interior do Oceano | 1.015 → 635 | 7,52 → 7,31 ms |
| Mirante leste | 25 → 25 | 4,90 → 5,15 ms |
| Mirante oeste | 26 → 26 | 5,35 → 4,03 ms |
| Catedral das Fechaduras | 842 → 513 | 5,64 → 5,90 ms |
| Mandíbula | 59 → 42 | 5,56 → 4,21 ms |
| Passos e giros na Zona III | 1.479 → 925 | 10,92 → 8,76 ms |

O pico é o maior das três rodadas. O P95 da tabela é a mediana dos três P95. No trecho móvel, o pico de chamadas caiu 37,5%, enquanto os triângulos visíveis subiram de 62.520 para 62.976, compatível com o recorte do grupo inteiro por sala. As três rodadas da cena atual reportaram cerca de 90,2 MiB de memória estática de CPU, com 47,5–57,6 MiB de memória de vídeo reportada pelo motor. A versão agrupada reportou cerca de 86,6 MiB de memória estática de CPU. Os valores de memória incluem o processo e a cena de ensaio, e a memória de vídeo flutuou entre rodadas.

A faixa de piso amostrada teve zero pixels acima do limiar de mudança em cada uma das sete vistas. Nas três comparações abertas lado a lado, o céu animado passou por fases diferentes. A primeira abertura da cena atual levou 7,59 s até o primeiro quadro. As duas aberturas seguintes levaram 0,91 s e 0,55 s. A oscilação merece medição específica com cache frio antes de atribuir a causa. O P95 piorou na Catedral apesar da redução de chamadas. Isso também pede uma coleta em outra GPU antes de converter as pedras em produção.

[Comparação renderizada](../../../../captures/gilded_render_audit/comparacao_instancias.png) · [Medições por vista](../../../../captures/gilded_render_audit/comparison.json)

### Carregamento isolado dos modelos

Antes da D-247, em cinco processos novos do Godot 4.7.2 com renderizador Compatibility na RTX 2050, o carregamento dos 18 arquivos nativos usados na exploração levou **79–110 ms**, com mediana de **94 ms**. A releitura com os recursos em memória teve mediana de **0,10 ms**. Os arquivos somavam 2.037.236 bytes. A primeira leitura aumentou a memória estática reportada pelo motor em 2,28 MiB por processo.

O projeto de medição continha apenas os arquivos `.scn` e o auditor. Cada cópia foi conferida por SHA-256 e aberta na ordem em que a Boca Dourada carrega os modelos. Cada processo começou com o cache de recursos do Godot vazio. O cache de disco do Windows seguiu em operação. O tempo cobre a leitura dos recursos. A montagem do mapa, os efeitos e o primeiro quadro completo são medições do jogo que ainda precisam ser isoladas para explicar os 7,59 s da primeira abertura anterior.

As cinco rodadas abriram 18 de 18 arquivos com zero falhas. O controle com a cena do mirante ausente abriu 17 de 18 e retornou código 1 com o nome do arquivo ausente. Base local `9560e7ba9e45093429d486953187f5f8b259075c`. [Cinco medições e tempos por arquivo](../../../../captures/gilded_native_startup/results.json) · [Inventário com hashes](../../../../captures/gilded_native_startup/sources.json) · [Controle negativo](../../../../captures/gilded_native_startup/missing.log).

Para medir a versão atual, monte um projeto Godot vazio com o renderizador Compatibility, copie o auditor para o projeto e mantenha os 17 arquivos da tabela nas posições originais em `res://assets/generated/survival/the_gilded_maw/`. Em cada rodada, abra um processo novo com a linha abaixo.

```powershell
.\Godot_v4.7.2-stable_win64_console.exe --path captures/gilded_native_startup/project --script res://audit.gd
```

O arquivo `res://audit.gd` é a cópia de [audit_gilded_native_startup.gd](../../../../tools/audit_gilded_native_startup.gd).

## Reprodução

O comando abaixo confere os GLBs diretamente e compara os vértices e canais de movimento com os manifestos. Na árvore local sobre `fa1d8aacdd272ffdbd57cf121d8d72881b483374`, registrou 18 GLBs de jogo, 111 exportações de cobertura e nove exportações de fluido. Os máximos foram 2.940 vértices na cobertura e nos modelos de jogo, e 2.784 no fluido. Os nove fluidos somaram 384 canais de movimento. As imagens dos GLBs auditados estão incorporadas. Os resultados detalhados ficam em `captures/gilded_render_audit/`. A auditoria estática mede a geometria e os canais gravados. Os testes de execução do Godot constam nas seções anteriores.

```powershell
python tools/audit_gilded_maw_assets.py --vault-exports captures/gilded_vault_modules/tetos --fluid-exports captures/gilded_fluid_game/glb
```

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_render_audit/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --path . --quit-after 6500 -s res://tools/audit_gilded_maw_render.gd
.\Godot_v4.7.2-stable_win64_console.exe --path . --quit-after 6500 -s res://tools/audit_gilded_maw_render.gd -- --batch-loose-metal
python tools/audit_gilded_maw_assets.py --native-report captures/gilded_render_audit/runtime.json
```

Base `5af701c0dba3156f256c31fac130f436d631d8e0`. O comparativo usa os seis JSONs `A1` a `B3` em `captures/gilded_render_audit/runs/`. O Godot retornou `failures=0` nas seis rodadas. O Python registrou `GILDED NATIVE PARITY 18 matching geometries`, com 513 superfícies, pico de 2.940 vértices e pico de 2.184 triângulos por modelo. O `git status --short` registra o catálogo e os dois auditores locais.

Na mesma base, `--headless --path . --fixed-fps 60 -s res://tests/verify_survival_gilded_maw_world.gd` retornou `GILDED MAW WORLD | failures=0`. O mesmo comando com `verify_survival_gilded_maw.gd` retornou `rooms=50 floor=1585 failures=0`.
