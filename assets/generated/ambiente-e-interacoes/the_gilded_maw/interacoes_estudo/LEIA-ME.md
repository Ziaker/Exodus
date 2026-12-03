# Boca Dourada — estudos de Midas e fechaduras

Estas nove cenas Blender cobrem os estudos ambientais das seções 12.2, 15 e 20 do prompt mestre. São editáveis e destinadas à avaliação visual. A prévia Godot descrita abaixo cobre a manifestação nos personagens da seção 16.

| Conjunto | O que é possível inspecionar |
|---|---|
| Midas 1–6 | Porta original, veios, incrustação, expansão, deformação e assimilação. A última fase liga a folha ao batente por crescimento de malha. A câmera e as luzes são iguais nos seis estados. |
| Inscrição | Placas na folha e no batente. Os traços são material decorativo de demonstração, sem senha definida. |
| Chave | Encaixe em anel com fenda e amostra de chave em forma de dente. |
| Pagamento | Fenda, recipiente e moedas. O modelo não define o custo. |

As três fechaduras têm a folha articulada no Blender. O quadro 1 mostra a posição fechada e o 58, a aberta. Esses quadros pertencem à apresentação. Abra `Midas_e_Fechaduras.blend` e escolha a cena no seletor do Blender. Os controles de material incluem escala/detalhe do ruído, rampa de cor, rugosidade, metalicidade e relevo. A distribuição do crescimento é reproduzível pelo gerador `tools/model_gilded_props_study.py`.

## Pendências de design

- **Midas ambiental.** Os estudos mostram a perda de função da porta, a formação de uma travessia e a interrupção de uma fonte. A escolha de objetos, gatilhos e reversão continua pendente. Um circuito opcional permite testar essas leituras com o percurso principal da D-212 aberto.
- **Midas nos personagens.** A acumulação está prevista. Efeito por acúmulo, duração, remoção e persistência seguem pendentes. Os seis estudos da porta e as posições do controle da prévia representam variações visuais.
- **Fechaduras:** posicionamento, senhas reais, preços, consumo de chave, tentativas e penalidades permanecem pendentes. Ter uma porta e uma chave modeladas não torna o circuito interativo.
- **Economia já implementada:** a lógica local avalia Greed Scaling ao montar o encontro e o roubo sobre o saldo corrente, por turno do ladrão. O custo-base de BEAD é 20 Macca e o de MEDICINE, 45, antes dos ajustes da loja. O teto de roubo existente é 40 por ação e o primeiro patamar de Greed começa em 100. A comparação com preços contextualiza esses números, sem validar a frequência de roubo ou os efeitos cumulativos numa run. A taxa geral de mímicos no checkout é 35% pela D-181, enquanto o prompt cita os antigos 10% da D-143. O caso autoral da Boca Dourada continua em 25%.

## Reprodução

Execute `tools/model_gilded_props_study.py` pelo Blender MCP. Ele grava a biblioteca intermediária em `captures/gilded_prop_studies/D03_Study_Library.blend`. Em seguida, abra a biblioteca em Blender 5.2 e execute o mesmo script com `-- --render-studies`. O script produz as 12 capturas, verifica os ângulos dos dois estados e salva um projeto Blender com a primeira cena Midas ativa.

Limites da rodada. A transformação da porta tem seis estados estáticos. Os traços de inscrição precisam de uma decisão de conteúdo antes de poderem funcionar como pistas.

## Gravador da Catedral

[Gravador_da_Catedral.blend](Gravador_da_Catedral.blend) reaproveita os cinco suportes do estudo da fechadura. Os traços decorativos agora retiram volume das placas de bronze. No Outliner, selecione o objeto `Controle · …` da placa desejada e abra **Propriedades personalizadas** para ajustar profundidade, largura, escala e posição em X e Z. As duas câmeras salvas mostram o conjunto na altura dos olhos e o relevo de perto.

Para reproduzir, rode o Blender 5.2 com `-b --python-exit-code 4 --python tools/model_gilded_engraving.py`. Reabra o `.blend` resultante com o mesmo script e `-- --verify` para medir a geometria, ou `-- --render` para gerar as três vistas. No Godot, `--path . --quit-after 240 -s res://tools/filter_gilded_study_matrix.gd -- gilded_engraver exploracao raso profundo` aplica o filtro do jogo. [Capturas locais](../../../../../captures/gilded_engraver/).

Para acrescentar um motivo fornecido pelo autor, use `-- --layout caminho.json --output novo.blend`. Cada traço tem cinco números em coordenadas locais da placa, na ordem `[x0, z0, x1, z1, largura]`. O JSON recebe a lista em `strokes` e o modo em `mode`. O modo `decorativo` usa apenas os traços. O modo `pista` exige também o identificador em `clue_id`. A relação com a fechadura dependerá das senhas e das regras aprovadas.

Na base `5af701c0dba3156f256c31fac130f436d631d8e0`, `--verify` retornou código 0 e contou 543 vértices avaliados na cena com cinco placas gravadas. A prova de profundidade mediu os volumes de `0.0083603688` e `0.0081313338` na mesma placa. A checagem também confirmou alteração de largura, escala e posição nos dois eixos. A entrada decorativa acrescentou uma sexta placa e elevou a cena a 600 vértices. A entrada de pista sem ID retornou código 4. Os registros locais estão em `captures/gilded_engraver/`. O render de revisão usou Cycles por CPU após falha no EEVEE e indisponibilidade do Blender MCP.

## Cofres encaixados da Catedral

[Cofres_Encaixados.blend](Cofres_Encaixados.blend) reúne a porta com chave em forma de dente e o cofre interno com placas do [Gravador da Catedral](#gravador-da-catedral). A abertura atravessa a folha de ouro. O aro e o encaixe exterior acompanham essa folha. O cofre interno tem sua própria dobradiça. No Outliner, selecione `Cofre 01` ou `Cofre 02` e ajuste `abertura` nas **Propriedades personalizadas**. A abertura máxima vem da dobradiça do estudo original.

O comando abaixo monta a combinação do ensaio. `--modos` recebe a sequência de fora para dentro e reconhece `chave`, `inscricao` e `pagamento`. Cada nível interno é ajustado à abertura e à espessura da folha anterior. Para gravar outra combinação, indique o arquivo de destino com `--output`.

```powershell
blender -b --python-exit-code 4 --python tools/model_gilded_recursive_locks.py -- --modos chave inscricao
```

Para reabrir, testar e capturar, use `blender -b <Cofres_Encaixados.blend> --python-exit-code 4 --python tools/model_gilded_recursive_locks.py -- --render`. Use `--verify` para rodar a geometria e a exportação sem renderizar. Na base `98f5df6f79d34d73808ce6f3dbcc6922ee616f71`, a checagem registrou dois eixos independentes, um vão atravessável por raio e 18 posições amostradas sem interseção entre as duas folhas. O GLB teve **2.412 vértices**. A combinação de três cofres com chave registrou três eixos, dois vãos, 36 posições e **2.078 vértices**. A combinação chave/pagamento exportou com **1.334 vértices**. [Logs do encaixe](../../../../../captures/gilded_recursive_locks/render.log) · [Três cofres](../../../../../captures/gilded_recursive_locks/qa_tres_cofres.log) · [Chave e pagamento](../../../../../captures/gilded_recursive_locks/qa_pagamento.log).

O conjunto fechado mede 2,98 × 1,49 × 2,47 unidades e cabe na planta de 5 × 5 do Survival. O teste de interseção mede as folhas, e o passo do jogador por um portal instalado depende da posição e da altura livre no mapa. A folha interna fica pouco visível na câmera geral quando a externa está aberta. A captura aproximada mostra a abertura em duas posições. Senhas, preços e consumo de chaves permanecem pendentes. [Vistas e detalhe com o filtro](../../../../../captures/gilded_recursive_locks/cofres.png).

## Midas na ponte e na fonte

[Midas_Ponte_e_Fonte.blend](Midas_Ponte_e_Fonte.blend) contém os seis estágios de cada objeto, com as duas câmeras e a iluminação fixas dentro de cada estudo. Na ponte, a crosta invade o canal e se une numa faixa contínua entre as margens. Na fonte, o reservatório começa com uma boca aberta. Os jatos engrossam, a crosta ocupa a boca e o reservatório termina fundido ao contraforte. As mudanças estão na malha, nos veios de superfície e nas massas adicionadas. Os estados são experimentos de arte.

As duas pranchas de `captures/gilded_midas_landscape/` mostram os seis estágios e o primeiro e último em primeira pessoa com o filtro do Godot. A boca da fonte lê melhor na câmera de exploração. No enquadramento geral, os veios iniciais ainda se confundem com a borda de bronze. Na ponte, a associação ao escoamento vem do canal lateral e das estrias da travessia. Uma futura animação contínua ajudaria a mostrar o congelamento do fluxo.

Para reproduzir, execute `runpy.run_path(path)["build"]()` no Blender MCP com o caminho de `tools/model_gilded_midas_landscape.py`. Abra a biblioteca em `captures/gilded_midas_landscape/` e execute o mesmo script com `-- --render-study`. O filtro recebe as visões com `tools/filter_gilded_study_matrix.gd -- gilded_midas_landscape fonte_1_pov fonte_6_pov ponte_1_pov ponte_6_pov`. Rode `python tools/sheet_gilded_midas_landscape.py` para remontar as pranchas.

Na base `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`, o Blender reabriu o arquivo final com `-- --verify-study` e registrou `MIDAS LANDSCAPE VERIFIED 12 2524`. A contagem inclui cada cena inteira. O máximo ficou abaixo de 3.000. Foram conferidas 12 vistas comparáveis e quatro vistas de exploração filtradas. A verificação geométrica identifica a travessia contínua nos dois últimos estados, sem testar jogabilidade ou colisão.

## Midas nas figuras e nos cartões

Abra [a prévia visual](../../../../../prototypes/midas-curse/open_preview.cmd) para comparar a figura original, os veios, a incrustação e a crosta no HUD de batalha. É possível exibir o efeito só nos inimigos, só nos cartões, ou em ambos. A janela de um cartão usa a mesma cena de campanha com um cartão visível. A janela de três abre a cena real de Survival com um encontro do terceiro estrato.

O shader trabalha com o alfa das silhuetas existentes. A matéria se espalha em áreas irregulares e a pulsação diminui à medida que a crosta se forma. Os cartões mostram a deposição na borda inferior e no canto externo, com escala 0,72 para os traços locais. Essa área fica abaixo do Battle Log. A prévia usa o fundo atual da batalha do terceiro estrato. Falta estudar a percepção do peso sobre figuras em movimento e o contraste com um palco dourado da Boca Dourada.

Duas possibilidades de design que usam precedentes do jogo estão abertas à decisão do autor.

- **Acúmulo que expira no combate.** O precedente é CHILL, que empilha e tem duração limitada. Facilita testar quando o acúmulo cresce e perde relevância. Uma eventual penalidade de AGI precisaria ter uma função distinta de CHILL.
- **Acúmulo removível por purificação.** O precedente é VENO, que acumula e interage com Tahorah. Dá à limpeza um papel na preparação de combate. Se atravessar encontros, precisa de teste de persistência, interrupção e carregamento.

Ambas as possibilidades deixam em aberto a origem, o limite, o efeito de cada acúmulo, a duração, a remoção, a persistência e a interação com SP, AGI, ações, reações, rezas e imunidades.

### Evidência da prévia

`prototypes\midas-curse\open_preview.cmd --capture --record` executou na main `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`. `git rev-list --left-right --count HEAD...origin/main` retornou `0 0`. O Godot gravou sete PNGs de 816 × 681 e informou `MIDAS VISUAL | failures=0`. O teste validou um, dois e três cartões, a presença de figuras e a área dos traços abaixo do Battle Log. `ffprobe` leu o MP4 com 120 quadros, 24 FPS e duração de 5 segundos. O comando direto sem perfil de prévia foi recusado antes de carregar a batalha.

Capturas locais em `captures/gilded_midas_characters/`. A prancha `comparacao.png` reúne os quatro momentos da figura e os três layouts. O vídeo `midas_em_movimento.mp4` mostra a progressão contínua no Survival. O launcher usa o perfil de teste `captures/gilded_midas_characters/profile`.

## Auditoria de entrega do prompt mestre

| Seções | Evidência atual | O que falta verificar ou entregar |
|---|---|---|
| 1–11 · Direção, ferramentas e referências | Blender 5.2.2 conectado por MCP. A [ficha principal](../LEIA-ME.md) cataloga direção e referências. As fichas de ferragens e minerais abaixo registram aplicação e limites de cada peça. | Verificar a leitura dos mecanismos à distância da câmera do jogo antes de aprovar uma revisão das malhas. |
| 12–13, 27, 29 · Operadores e materiais | Geradores reproduzíveis, geometrias de Midas, [gravador da Catedral](#gravador-da-catedral), [cofres encaixados](#cofres-encaixados-da-catedral), [abóbadas modulares](../CATALOGO_TECNICO.md#abóbadas-modulares-na-escala-do-survival), [monólitos da Cunhagem](../CATALOGO_TECNICO.md#monólitos-da-casa-da-cunhagem), [dentição da Mandíbula](../CATALOGO_TECNICO.md#dentição-da-mandíbula), [compressão do tesouro](../CATALOGO_TECNICO.md#compressão-do-tesouro) e [biblioteca Blender de materiais](../materiais/LEIA-ME.md) com dez amostras e os materiais de origem. | Conferir os parâmetros dos demais operadores. As placas de teste aguardam a definição das senhas. |
| 12.3, 14 zona II · Fluxo invertido | [Fontes de Midas em movimento](../CATALOGO_TECNICO.md#fontes-de-midas-em-movimento) nas dez salas do Survival. As moedas sobem das bacias aos reservatórios invertidos e os reflexos percorrem os jatos. | Implementar e verificar os demais modos e parâmetros do operador de fluido monetário. |
| 14, 26 · Cinco zonas e percurso | Planta autoral D-212 a D-215 e [atlas dos 50 centros com teto](../CATALOGO_TECNICO.md#tetos-aberturas-e-focos-dourados) nas quatro direções, além dos dois mirantes. | Aprovação visual do autor. A repetição dos modelos aproxima a leitura de salas principais e laterais, como `V-P3` e `V-L3` voltadas a leste. |
| 15–16, 20–22 · Interações e VFX | Seis estados de porta, ponte e fonte, três fechaduras com os dois estados de abertura, prévia de Midas no HUD e [elenco e eventos levantados no Godot](ELENCO_E_EVENTOS.md). | Validar o visual com o autor e fechar as regras de Midas, dos papéis e das fechaduras antes de integração. |
| 17–19, 32 · Economia | A auditoria reproduziu roubo, recuperação, absorção, fuga, Continue e recarga de baú mímico no controlador real. A recarga após roubo preservou o débito e perdeu a quantia recuperável. | Fechar a regra de recuperação após interrupção e fuga do grupo. Medir o saldo ao longo de uma run e testar o resultado de uma eliminação simultânea com dois ladrões naturais caso essa formação seja adotada. |
| 23–25, 28 · Apresentação | Quatro maquetes, filtros experimentais e as oito vistas por estudo da matriz do §28, catalogados na ficha principal. As quatro primeiras pessoas da matriz usam o filtro misto do Godot. | Aprovação visual do autor e avaliação das opções de apresentação em movimento. |
| 30–36 · Integração e entrega | Fontes, planta, 18 GLBs e cenas nativas conferidos no [catálogo técnico](../CATALOGO_TECNICO.md). Sete poses e uma sequência real de passos e giros medidos no Godot, com comparação MultiMesh. | Verificar o carregamento a frio e o desempenho com patrulhas em outra GPU, confirmar o restante das regressões e obter aprovação visual. Ophaniel segue planejado. |

Referências complementares verificadas para a revisão de volumes:

- William Pereira & Associates, *Central University Library*, 1970. Balanços e contraste entre núcleo e massa suspensa, aplicáveis à Cunhagem. [UC San Diego](https://geisel50.ucsd.edu/about/architecture.html)
- Kallmann, McKinnell & Knowles, *Boston City Hall*, 1968. Reentrâncias sob volumes projetados, aplicáveis a acessos de cofres. [Boston Landmarks Commission](https://www.boston.gov/news/mayor-michelle-wu-announces-city-hall-newest-historic-landmark-boston)
- Denys Lasdun, *Royal National Theatre*, 1969–76. Terraços e volumes de concreto em camadas, aplicáveis à diferença de altura entre canais e reservatórios. [Historic England](https://historicengland.org.uk/listing/the-list/list-entry/1272324)

A referência superior continua sendo o período fantástico de Beksiński.

### Ferragens, pedra e ouro mineral

- A fotografia do modelo egípcio de ferrolho de templo (400–30 a.C.) e a ficha descrevem a passagem de um cursor retangular de bronze da folha para o batente. Essa relação serve para avaliar se a lâmina móvel e o encaixe aparecem nos estudos de chave e nos estados de porta presa por Midas. O motivo do leão pertence ao objeto de referência. [The Met, 41.160.103](https://www.metmuseum.org/art/collection/search/546123)
- O selo de barro de Lisht (c. 1850–1700 a.C.) mostra uma impressão oval de leitura parcial. A ficha documenta o uso desse material para selar portas, bens e documentos. O verso podia guardar a impressão do fechamento. É uma referência para a profundidade irregular da gravação nas placas de teste, sem definir a escrita de Maesto. [The Met, 22.1.120](https://www.metmuseum.org/art/collection/search/546814)
- A porta funerária bizantina (séculos V–VII) mostra uma folha de basalto em painéis e tem um ponto de trava atravessando a espessura da pedra. É uma referência posterior para o peso e o encaixe das folhas minerais. [The Met, L.2008.65.1](https://www.metmuseum.org/art/collection/search/478192)
- O ouro cristalizado da Mina Mockingbird serve para comparar facetas, saliências conectadas e áreas com brilho pontual no crescimento de Midas. A foto de ouro sobre quartzo, de Chip Clark, serve para comparar a fronteira descontínua entre a rocha e o metal. [Smithsonian, NMNH 176204](https://naturalhistory.si.edu/explore/collections/geogallery/10026752) · [Smithsonian, NMNH 63720](https://naturalhistory.si.edu/explore/collections/geogallery/10026226)
- A fechadura de cobre do caixão de Senebtisi dá evidência de material e escala. O catálogo oferece as medidas, mas a fotografia está indisponível. [The Met, 08.200.23a](https://www.metmuseum.org/art/collection/search/557245)

## Evidência de 02/12/2026

Base `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`, com `git rev-list --left-right --count HEAD...origin/main` retornando `0 0` antes da execução no Godot.

- `Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path . -s res://tests/verify_survival_gilded_maw.gd` → 50 salas, 1.585 células, zero falhas.
- Mesmo comando com `verify_survival_gilded_maw_world.gd` → zero falhas. Com `verify_necropole.gd` → 36 verificações, zero falhas. Com `verify_survival_sanctuary.gd` → 200 seeds, zero falhas.
- A regressão econômica que estava em execução concluiu com `SURVIVAL FORTUNE CHECKS PASSED: 237504 FAILED: 0` (`verify_survival_fortune.gd`). Ela não cobre interrupção durante roubo.
- `tools/capture_gilded_maw_gameplay.gd -- --landmarks --stills-label=head_f0d8bf0` no Godot → seis gravações PNG com código 0. A prancha `captures/boca_dourada_revisao_f0d8bf0.png` mostra um problema concreto: no quadro lateral do Oceano dos Tesouros, parapeito e massas próximas ainda dominam a leitura e o horizonte monetário perde escala.
- `-- --render-studies` produziu 12 PNGs. `Get-FileHash` confirmou imagens distintas em cada par aberta/fechada. A reabertura do projeto no Blender registrou `STANDALONE_OK 9` e carregou a primeira cena Midas como ativa.

## Auditoria de Macca e mímicos

O script de auditoria usa a cena real de batalha do Survival e o carregador real de saves. Para deixar os saves do jogador fora do teste, a execução exige um perfil dedicado.

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_economy_audit/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --fixed-fps 60 --quit-after 1500 -s res://tools/audit_gilded_maw_economy.gd
```

Na execução sobre a base `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`, a diferença para `origin/main` era `0 0`. O comando registrou `GILDED ECONOMY AUDIT checks=28 failures=0 persistence_gaps=1` e retornou código **2** pela falha de persistência. O Godot também emitiu avisos de recursos ainda vivos no encerramento da auditoria que abre e fecha os mapas do mímico.

Na main atualizada para `5af701c0dba3156f256c31fac130f436d631d8e0`, com `0 0` frente à referência remota consultada, o mesmo comando repetiu as 28 verificações, zero falhas de asserção, a mesma falha de persistência e o código **2**. Os avisos de encerramento voltaram a aparecer. A saída da rodada está em `captures/gilded_economy_audit/economia_5af701c.log`.

| Situação | Resultado observado |
|---|---|
| Saldo zero ou 3 Macca | O débito ficou limitado ao saldo e nenhum teste produziu saldo negativo. |
| Dois ladrões | O segundo papel foi forçado para exercitar dois valores simultâneos. O saldo foi de 100 para 81, com 10 e 9 recuperáveis em registros separados. Derrotar o primeiro manteve o saldo em 81 enquanto o outro vivia. Na vitória, após absorver o segundo, os 19 foram devolvidos em duas entradas do log. O saldo final de 240 incluiu a recompensa normal de 140. Chamar o resultado de novo preservou 240. |
| Formação natural | Em 726 formações de Mazik amostradas no terceiro estrato, o teste encontrou zero com dois ladrões. A amostra usa os IDs base e não esgota as variantes de instância nem os grupos humanos. |
| Fuga do ladrão | Após três turnos do ladrão nessa implementação, 28 Macca saíram com ele, sem mensagem de recuperação na vitória sobre o restante do grupo. |
| Fuga do grupo | O encontro não foi marcado como vencido. O saldo ficou em 90. Ao abrir uma nova batalha para o mesmo encontro, o valor recuperável passou de 10 para zero. |
| Derrota e Continue | O Continue na mesma batalha manteve 90 de saldo e 10 recuperáveis. |
| Interrupção após roubo | Antes de fechar a cena, o slot já continha saldo 90 e a batalha tinha 10 recuperáveis. A recarga manteve 90, mas a nova batalha teve zero recuperável. Vencer não gerou nenhum registro de recuperação. |
| Mímicos | Em 8.192 seeds por condição, o estrato 3 autoral deu 2.045 resultados positivos (24,96%). O estrato 3 legado deu 2.867 (35,00%) e o estrato 2 autoral deu 2.882 (35,18%). O baú real `s3_c01` da seed 0 manteve a identidade do mímico na primeira recarga. Depois da vitória e de outra recarga, o baú permaneceu aberto uma única vez e interagir novamente manteve o saldo em 259. |

A origem da perda é a gravação imediata do saldo em `SurvivalState.patch` combinada com `_gilded_stolen` em memória no controlador de batalha. A recuperação acontece ao processar a vitória e depende desse registro. A correção precisa definir se uma saída de processo conserva o saque com o mesmo ladrão ou reverte o roubo junto com o restante da luta. A fuga voluntária do grupo também precisa de uma definição própria. Essas opções ainda aguardam decisão.
