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

### Fechaduras animadas no Godot

As três modalidades e o cofre duplo têm cenas nativas com malhas, texturas e movimentos embutidos. O pacote todo pesa 2,26 MB.

| Modelo | Vértices exportados | Dobradiças |
|---|---:|---:|
| [Chave dentária](fechaduras_exportadas/native/chave.scn) | 722 | 1 |
| [Inscrição gravada](fechaduras_exportadas/native/inscricao.scn) | 1.654 | 1 |
| [Pagamento](fechaduras_exportadas/native/pagamento.scn) | 576 | 1 |
| [Cofres encaixados](fechaduras_exportadas/native/cofres_encaixados.scn) | 2.412 | 2 |

As três portas reproduzem os 58 quadros dos estudos do Blender. Os cofres encaixados conservam os dois controles de abertura: a folha externa leva a estrutura interna e cada dobradiça tem sua própria faixa `abertura`. Para examinar uma posição do cofre no Godot, use a faixa da dobradiça correspondente entre 0 e 1. Esse intervalo representa a abertura do estudo. A definição de senhas, custos, consumo de chaves, colisões e localização das portas segue em aberto.

Um projeto isolado do Godot 4.7.2 com Compatibility reabriu as quatro cenas e conferiu **192 poses** e **3.064 triângulos**. A comparação com o Blender em 12 poses mediu erro espacial máximo inferior a 0,000001 unidade. O teste também confirmou que a dobradiça interna acompanha o movimento da externa e que as duas conservam controles locais independentes. O auditor rejeitou uma alteração simulada na pose aberta da dobradiça interna. [Manifesto](fechaduras_exportadas/manifesto.json) · [Relatório](../../../../../captures/gilded_locks_native/report.json) · [Comparação com o Blender](../../../../../captures/gilded_locks_native/shape_check.log) · [Controle negativo](../../../../../captures/gilded_locks_native/negative.log).

O vídeo mostra os modelos nativos com o filtro misto em uma cena de inspeção. A última tomada passa do cofre inteiro para o detalhe da folha interna. [Vídeo no Godot](../../../../../captures/gilded_locks_native/fechaduras_em_movimento.mp4) · [Quadros selecionados](../../../../../captures/gilded_locks_native/fechaduras_filtradas.png).

Para reproduzir na base local `9560e7ba9e45093429d486953187f5f8b259075c`, use [pack_gilded_lock_models.gd](../../../../../tools/pack_gilded_lock_models.gd) como `pack.gd` em um projeto Godot vazio com Compatibility. Passe o caminho absoluto do manifesto. Para verificar a independência dos recursos, copie as quatro cenas para `res://native/` de um projeto separado e rode o segundo comando do Godot com uma cópia do manifesto.

```powershell
$d03Blender = 'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Locks = Join-Path $PWD 'captures/gilded_locks_native'
& $d03Blender -b --factory-startup --python-exit-code 4 --python tools/export_gilded_lock_models.py -- --atlas-size 256 --output "$d03Locks/glb"
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Locks/godot_pack" --script res://pack.gd -- pack "$d03Locks/glb/manifesto.json"
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Locks/godot_verificar" --script res://pack.gd -- verify "$d03Locks/somente_manifesto/manifesto.json"
```

### Fechaduras e acessos laterais na planta

A auditoria fechou cada uma das 59 passagens e cada um dos 1.711 pares na planta atual. Ela repetiu cada caso célula por célula e cruzou o resultado com o grafo das 50 salas. Uma passagem de um circuito lateral fechada deixa a outra entrada disponível. Dos 435 pares que preservam o eixo principal, 20 isolam uma sala lateral e 10 isolam as duas salas de um circuito. As 29 passagens do eixo ficam fora dessa condição. Em 19 delas, fechar a passagem impede chegar à arena. Nas outras 10, o desvio usa um circuito lateral. [Exemplo na Catedral](../../../../../captures/gilded_lock_access/circuito_catedral.png).

O relatório lista, por par, as salas inalcançáveis enquanto as duas passagens estão fechadas. Pistas ou chaves necessárias para abrir essas passagens precisam ficar em salas acessíveis nesse estado. A posição e o modo de abertura das fechaduras continuam sujeitos à decisão autoral.

As 200 sementes do teste de mapa produziram três arranjos de escadas. O ensaio repetiu os 465 cenários de fechamento lateral com cada arranjo, tratando as células das escadas como ocupadas. Os 1.395 cruzamentos preservaram o mesmo conjunto de salas alcançáveis. [Saída da amostragem das escadas](../../../../../captures/gilded_lock_access/escadas_godot.log).

Na árvore de trabalho em `fa1d8aacdd272ffdbd57cf121d8d72881b483374`, o Godot mediu **1,00 × 1,45** de largura e altura no corte de cada corredor. Na reabertura do Blender, o cofre encaixado manteve **2,98 × 1,49 × 2,47** de largura, profundidade e altura, com 2.412 vértices exportados. O modelo completo ultrapassa o corredor no tamanho atual. [Log do Godot](../../../../../captures/gilded_lock_access/vãos_godot.log) · [Log do Blender](../../../../../captures/gilded_lock_access/cofres_blender.log).

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_vault_modules/profile/lock_access').FullName
.\Godot_v4.7.2-stable_win64_console.exe --path . --position -7000,-7000 --quit-after 600 --script res://tools/export_gilded_vault_grid.gd -- --grid-label=lock_access
.\Godot_v4.7.2-stable_win64_console.exe --path . --position -7000,-7000 --quit-after 500 --script res://captures/gilded_lock_access/medir_escadas.gd
python tools/audit_gilded_lock_access.py --grid captures/gilded_vault_modules/grid_lock_access.json --stairs captures/gilded_lock_access/escadas.json
```

[Relatório com todos os fechamentos](../../../../../captures/gilded_lock_access/acessos.json) · [Saída da auditoria](../../../../../captures/gilded_lock_access/auditoria.log).

### Encaixe do cofre em escala original na Catedral

No projeto atual, um raio na altura dos olhos de Fallen encontrou a folha fechada nas três modalidades e no cofre duplo. A mesma linha ficou livre com as folhas abertas. A porta de pagamento ocupou 2,96 unidades de largura fechada e 3,36 aberta. Com a folha aberta, o cofre duplo ocupou 2,32 de profundidade, contra 1,49 fechado.

A prévia no trecho entre `IV-L2` e `IV-P3` preserva a escala do modelo. No corredor, partes do cofre entram nas paredes. No centro de `IV-L2`, ele cabe entre as paredes, mas chega a ultrapassar o teto em 0,77 unidade durante a abertura. O ensaio B aplica à área varrida pelas dobradiças o mesmo cálculo de altura que o Survival já usa para abrigar as peças modeladas. Nas 56 poses amostradas, os vértices ficaram dentro das paredes e abaixo da abóbada. A folga da pedra é compatível com a escala original nessa prévia. A passagem do jogador, a montagem com a decoração e a posição do cofre exigem validação antes da integração.

[Vídeo com os dois encaixes no Survival](../../../../../captures/gilded_lock_fit/cofre_encaixe_A_B.mp4) · [Teste das folhas e do alcance](../../../../../captures/gilded_lock_fit/probe_fit.log) · [Teste da abóbada durante a abertura](../../../../../captures/gilded_lock_fit/capture_revisao.log).

[Cofre_e_Abobada_IV-L2.blend](Cofre_e_Abobada_IV-L2.blend) contém o recorte da sala exportado do Godot em escala original. No seletor de cenas, `A · Abóbada atual` e `B · Abóbada com folga` mostram o mesmo cofre sob os dois tetos. A linha do tempo anima os controles `abertura` dos dois cofres separadamente. Para editar uma pose isolada, selecione o cofre no Outliner e ajuste a propriedade no quadro desejado. As paredes continuam disponíveis na coleção `Pedra do Survival`, e a câmera em corte mostra o teto em arame para deixar a abertura visível.

O Blender MCP 2.2 montou e salvou a cena. A reabertura do `.blend` com Blender 5.2.2 verificou 56 poses em cada versão. O teto A apresentou até 17 vértices do modelo-fonte acima da pedra, com interseção máxima de 0,772 unidade. Nenhum vértice ultrapassou o teto B. [Corte animado no Blender](../../../../../captures/gilded_lock_fit/export_blender/abobada_corte_blender.mp4) · [Teste do arquivo salvo](../../../../../captures/gilded_lock_fit/export_blender/verify_saved.log).

O ensaio de travessia no Godot incluiu a decoração existente de `IV-L2`. No centro da sala, a folha externa cruza três vergas durante a abertura. O teste encontrou três encaixes livres. A gravação usa o que desloca o cofre meio bloco para oeste e conserva a orientação anterior. A abóbada foi recalculada só para essa posição. Nas 56 poses, o teste não detectou interseções com a pedra nem com a decoração. Fallen atravessou do leste para o oeste usando quatro passos normais do Survival.

Fechado, o cofre ocupa o caminho central e deixa um desvio lateral navegável. O encaixe é adequado à inspeção do cofre, enquanto o uso para fechar um ramal ainda depende da posição e de uma regra de bloqueio aprovadas. [Abertura e travessia em primeira pessoa](../../../../../captures/gilded_lock_fit/travessia_cofre_IV-L2.mp4) · [Teste com as coordenadas dos encaixes e desvios](../../../../../captures/gilded_lock_fit/traversal_final.log).

## Midas na ponte e na fonte

[Midas_Ponte_e_Fonte.blend](Midas_Ponte_e_Fonte.blend) contém os seis estágios de cada objeto, com as duas câmeras e a iluminação fixas dentro de cada estudo. Na ponte, a crosta invade o canal e se une numa faixa contínua entre as margens. Na fonte, o reservatório começa com uma boca aberta. Os jatos engrossam, a crosta ocupa a boca e o reservatório termina fundido ao contraforte. As mudanças estão na malha, nos veios de superfície e nas massas adicionadas. Os estados são experimentos de arte.

As duas pranchas de `captures/gilded_midas_landscape/` mostram os seis estágios e o primeiro e último em primeira pessoa com o filtro do Godot. A boca da fonte lê melhor na câmera de exploração. No enquadramento geral, os veios iniciais ainda se confundem com a borda de bronze. Na ponte, a associação ao escoamento vem do canal lateral e das estrias da travessia.

Para reproduzir, execute `runpy.run_path(path)["build"]()` no Blender MCP com o caminho de `tools/model_gilded_midas_landscape.py`. Abra a biblioteca em `captures/gilded_midas_landscape/` e execute o mesmo script com `-- --render-study`. O filtro recebe as visões com `tools/filter_gilded_study_matrix.gd -- gilded_midas_landscape fonte_1_pov fonte_6_pov ponte_1_pov ponte_6_pov`. Rode `python tools/sheet_gilded_midas_landscape.py` para remontar as pranchas.

Na base `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`, o Blender reabriu o arquivo final com `-- --verify-study` e registrou `MIDAS LANDSCAPE VERIFIED 12 2524`. A contagem inclui cada cena inteira. O máximo ficou abaixo de 3.000. Foram conferidas 12 vistas comparáveis e quatro vistas de exploração filtradas. A verificação geométrica identifica a travessia contínua nos dois últimos estados, sem testar jogabilidade ou colisão.

### Crescimento da travessia

[Ponte_de_Midas_Animada.blend](Ponte_de_Midas_Animada.blend) usa a malha da assimilação já modelada. Os Geometry Nodes fazem a crosta avançar a partir das margens, incluindo as estrias e os encaixes nas pedras. O leito monetário fica visível sob o vão até as duas frentes se encontrarem. No Outliner, o objeto `Midas · Crescimento da travessia` expõe a propriedade `crescimento`. A linha do tempo permite ver e editar as poses desse controle.

O Blender MCP montou a cena. A reabertura do arquivo salvo conferiu 58 quadros, com pico de 2.636 vértices avaliados na cena inteira. A verificação por raios confirmou 24 extensões diferentes de apoio e a união completa apenas no quadro 47. O vídeo compara a câmera de exploração e o corte lateral sob o filtro misto do Godot. [Vídeo com filtro](../../../../../captures/gilded_midas_growth/ponte_de_midas_crescimento.mp4) · [Verificação do arquivo salvo](../../../../../captures/gilded_midas_growth/verify_saved_growth.log).

Na prévia jogável do Survival, a malha avaliada do Blender entra no ramal das Fontes de Midas. A cena de revisão substitui duas faces do piso em `(8, 140)` pelo canal revestido e testa a passagem no eixo do deslocamento. O passo fica bloqueado enquanto faltar apoio. No quadro 46, há 46 de 47 pontos de apoio. No quadro 47, os 47 pontos estão apoiados e o deslocamento normal atravessa em dois passos, nos dois sentidos. Com o vão aberto, o circuito contorna a interrupção em 38 passos e a rota principal até a arena continua acessível. O conjunto visível da ponte e do canal chegou a 2.350 vértices no Godot.

O ramal e a partida automática da animação pertencem ao ensaio local. A posição definitiva, o acionamento da Maldição de Midas e a persistência da transformação continuam sem definição. [Vídeo no Survival](../../../../../captures/gilded_midas_growth/ponte_de_midas_no_survival.mp4) · [Abrir prévia](../../../../../captures/gilded_midas_growth/jogar_ponte.cmd).

### Estados exportados para Godot

Os modelos da [porta](midas_exportado/native/porta_01.scn), da [ponte](midas_exportado/native/ponte_01.scn) e da [fonte](midas_exportado/native/fonte_01.scn) têm seis cenas nativas cada, com a mesma origem dentro de cada família. O pacote contém os objetos da transformação. A base neutra, as ruínas de enquadramento, as câmeras e as luzes do estúdio permanecem nos arquivos Blender. Cada estado é carregável sozinho, com cor e relevo embutidos.

São **46 peças em 18 cenas**, com máximo de **2.996 vértices por peça**, incluindo emendas e normais. A folha da porta, a faixa solidificada que une as margens e a obstrução mineral da boca da fonte mantêm a marcação dos modelos. As duas últimas marcas só aparecem nos estados 05 e 06 dos respectivos objetos. O auditor mede a extensão da travessia entre as margens. O acionamento e a colisão continuam sujeitos à definição das interações.

A comparação dos estados inicial e final de cada objeto usou a mesma câmera e iluminação do Blender. Os atlas de 256 × 256 suavizam o grão mais fino, sobretudo na ponte e na fonte. Com eles, as 18 cenas nativas somam 11,01 MB, ante 37,60 MB na versão de 512 × 512. [Prancha com o filtro do jogo](../../../../../captures/gilded_midas_native/midas_estados_filtrados.png) · [Comparação das resoluções](../../../../../captures/gilded_midas_native/comparacao_textura.json).

Na base local `9560e7ba9e45093429d486953187f5f8b259075c`, a comparação Blender–GLB verificou as posições dos vértices e a contagem dos 39.726 triângulos nos 18 estados. Um projeto separado do Godot 4.7.2 em Compatibility reabriu as 18 cenas e registrou todos os triângulos no renderizador, com os GLBs ausentes do projeto e da pasta de manifestos usada no teste. Um controle que retirou a marca da primeira travessia completa foi rejeitado com código 1. [Comparação Blender–GLB](../../../../../captures/gilded_midas_native/shape_check.log) · [Verificação no Godot](../../../../../captures/gilded_midas_native/report256.json) · [Controle da travessia](../../../../../captures/gilded_midas_native/negative.log).

Para reproduzir, execute o Blender para cada família. Em um projeto vazio com Compatibility, use [pack_gilded_midas_models.gd](../../../../../tools/pack_gilded_midas_models.gd) como `pack.gd`. A linha do Godot recebe um diretório absoluto com os GLBs e seus manifestos e grava as cenas em `res://native/`.

```powershell
$d03Blender = 'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Midas = Join-Path $PWD 'captures/gilded_midas_native'
foreach ($d03Family in 'porta','ponte','fonte') {
    & $d03Blender -b --factory-startup --python-exit-code 4 --python tools/export_gilded_midas_models.py -- --family $d03Family --atlas-size 256 --output "$d03Midas/glb256"
}
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Midas/godot_pack256" --script res://pack.gd -- pack "$d03Midas/glb256"
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Midas/godot_verify256" --script res://pack.gd -- verify "$d03Midas/somente_manifestos"
```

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

## Prévia da arena da Mandíbula

[Arena_da_Mandibula.blend](Arena_da_Mandibula.blend) reaproveita os 243 objetos da maquete D, com as massas suspensas, anéis, canais e dentes em forma de cofre. A câmera mantém o campo vertical do estudo e adota a proporção do HUD. O deslocamento vertical da câmera alinha a última laje da passarela à linha dos pés das figuras. A altura e o tamanho das silhuetas vêm das caixas do HUD.

O seletor de cenas alterna entre o ambiente e a composição com figuras 2D. As figuras usam a formação de referência registrada na auditoria econômica do Survival, com Lakshmi, Orobas e Vritra. A escolha do palco para o encontro de Ophaniel continua em revisão. [Ambiente](../../../../../captures/gilded_battle_stage/ambiente.png) · [Composição com figuras](../../../../../captures/gilded_battle_stage/figuras.png).

No Blender 5.2.2, sobre a árvore de trabalho em `9560e7ba9e45093429d486953187f5f8b259075c`, a reabertura encontrou duas cenas e três silhuetas incorporadas. O verificador confirmou a linha comum dos pés, a posição dentro da câmera e o espaço entre as silhuetas. Os dois quadros de 816 × 624 saíram do Blender. [Log da reabertura e dos renders](../../../../../captures/gilded_battle_stage/verify_render.log).

```powershell
$d03Blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Art='assets/generated/ambiente-e-interacoes/the_gilded_maw'
$d03Arena="$d03Art/interacoes_estudo/Arena_da_Mandibula.blend"
& $d03Blender -b --factory-startup "$d03Art/malhas_3000/The_Gilded_Maw_3000.blend" --python-exit-code 4 --python tools/model_gilded_battle_stage.py -- --output $d03Arena
& $d03Blender -b --factory-startup $d03Arena --python-exit-code 4 --python tools/model_gilded_battle_stage.py -- --verify
```

### Exportação da arena

A [cena nativa do Godot](arena_exportada/Mandibula.scn) reúne quatro módulos do ambiente, com 528, 2.163, 2.650 e 2.456 vértices exportados. As contagens incluem as separações de normais e UVs. A arena inteira tem 7.797 vértices, 4.736 triângulos e 16 superfícies com texturas. Os quatro GLBs estão descritos no [manifesto](arena_exportada/manifest.json). O [enquadramento](arena_exportada/enquadramento.json) registra a câmera e as luzes do modelo de origem.

As texturas de cor e relevo têm 512 × 512 por superfície. A reimportação com a mesma câmera e iluminação do Blender preservou a composição, com grão mais suave no piso. Os quatro GLBs somam 2,96 MB e a cena nativa pesa 3,04 MB. [Quadro reimportado no Blender](../../../../../captures/gilded_battle_stage/export/reimportada_512.png).

O Godot 4.7.2 reabriu a cena em um projeto isolado, sem os GLBs de origem, e desenhou os 4.736 triângulos em 16 chamadas. Esse pacote contém a geometria e os materiais. O teste usou a câmera do enquadramento e a instalação do palco no Survival segue em revisão. [Log do empacotamento](../../../../../captures/gilded_battle_stage/export/godot_512.log) · [Log da renderização](../../../../../captures/gilded_battle_stage/export/godot_reopen.log).

```powershell
& $d03Blender -b --factory-startup $d03Arena --python-exit-code 4 --python tools/export_gilded_battle_stage.py -- --output "$d03Art/interacoes_estudo/arena_exportada"
```

### Entrada da Mandíbula no Survival

Do corredor entre `V-P5` e `V-P6`, Fallen chega à arena em cinco passos. A malha da decoração ficou fora da linha da câmera durante a aproximação, em repouso e na altura do balanço do passo. Os dois ensaios abriram a batalha da célula `(25, 10)` no mesmo quadro, com as mesmas três figuras 2D e o HUD real. O comando FIGHT abriu a seleção de alvo e enfileirou o ataque a Lakshmi, guardiã usada pelo estrato hoje.

O ensaio B usa a malha nativa da Mandíbula e o enquadramento exportado do Blender. O Godot reproduz o degradê de fundo do arquivo e aproxima as luminárias de área com luzes pontuais nas mesmas posições. O filtro misto incide sobre o cenário, atrás das figuras e do HUD. O cenário desenhou 4.736 triângulos. Os flancos continuam escuros, e a abertura central contrasta com a figura do guardião. A escolha do palco e o encontro de Ophaniel seguem em revisão. [Vídeo da exploração até a seleção de alvo](../../../../../captures/gilded_arena_in_survival/mandibula_survival_A_B.mp4) · [Renderização no Survival](../../../../../captures/gilded_arena_in_survival/final_B.log).

## Auditoria de entrega do prompt mestre

| Seções | Evidência atual | O que falta verificar ou entregar |
|---|---|---|
| 1–11 · Direção, ferramentas e referências | Blender 5.2.2 conectado por MCP. A [ficha principal](../LEIA-ME.md) cataloga direção e referências. As fichas de ferragens e minerais abaixo registram aplicação e limites de cada peça. | Verificar a leitura dos mecanismos à distância da câmera do jogo antes de aprovar uma revisão das malhas. |
| 12–13, 27, 29 · Operadores e materiais | Geradores reproduzíveis, geometrias de Midas, [gravador da Catedral](#gravador-da-catedral), [cofres encaixados](#cofres-encaixados-da-catedral), [abóbadas modulares](../CATALOGO_TECNICO.md#abóbadas-modulares-na-escala-do-survival), [monólitos da Cunhagem](../CATALOGO_TECNICO.md#monólitos-da-casa-da-cunhagem), [dentição da Mandíbula](../CATALOGO_TECNICO.md#dentição-da-mandíbula), [compressão do tesouro](../CATALOGO_TECNICO.md#compressão-do-tesouro) e [biblioteca Blender de materiais](../materiais/LEIA-ME.md) com dez amostras e os materiais de origem. | Conferir os parâmetros dos demais operadores. As placas de teste aguardam a definição das senhas. |
| 12.3, 14 zona II · Fluido monetário | [Fontes de Midas em movimento](../CATALOGO_TECNICO.md#fontes-de-midas-em-movimento) nas dez salas do Survival. [Nove formas com 12 controles](../oceano_estudo/LEIA-ME.md#fluido-monetário) no Blender e [nove cenas animadas](../oceano_estudo/LEIA-ME.md#cenas-animadas-no-godot) verificadas no Godot. | Aprovação visual, verificação da iluminação no mapa e encaixe das peças novas nas salas e nos circuitos do Survival. |
| 14, 26 · Cinco zonas e percurso | Planta autoral D-212 a D-215, [atlas dos 50 centros com teto](../CATALOGO_TECNICO.md#tetos-aberturas-e-focos-dourados) e [auditoria da travessia exportada](../CATALOGO_TECNICO.md#travessia-do-cenário-exportado) com 59 passagens, dez retornos e dois mirantes. | Aprovação visual do autor. A repetição dos modelos aproxima a leitura de salas principais e laterais, como `V-P3` e `V-L3` voltadas a leste. |
| 15–16, 20–22 · Interações e VFX | [Seis estados nativos de cada objeto de Midas](#estados-exportados-para-godot), [três fechaduras e um cofre duplo animados](#fechaduras-animadas-no-godot), prévia de Midas no HUD e [elenco e eventos levantados no Godot](ELENCO_E_EVENTOS.md). | Validar o visual com o autor e fechar as regras de Midas, dos papéis e das fechaduras antes de integração. |
| 17–19, 32 · Economia | A [auditoria da D-238](#recarga-e-reencontro-na-d-238) confirmou a recuperação do roubo no reencontro. A [curva de saldo](#curva-de-saldo-até-a-boca-dourada) mediu recompensas em 16 sementes por percurso. | Definir a regra da fuga voluntária do grupo e testar a eliminação simultânea de dois ladrões naturais caso essa formação seja adotada. |
| 23–24, 28 · Apresentação | Quatro maquetes, filtros experimentais e as oito vistas por estudo da matriz do §28, catalogados na ficha principal. As quatro primeiras pessoas da matriz usam o filtro misto do Godot. Os [reflexos dourados nas Fontes](../CATALOGO_TECNICO.md#reflexos-nos-focos-dourados) modulam os 20 focos das bacias em duas fases. | Aprovação visual do autor e avaliação dos reflexos nas outras zonas. |
| 25 · Som | [Direção sonora conceitual](../LEIA-ME.md#direção-sonora-conceitual) com as fontes do pedido mestre e os estudos que dão referência a cada uma. | Produção de áudio condicionada à autorização específica prevista no §25. |
| 30–36 · Integração e entrega | Fontes, planta, 18 GLBs e cenas nativas conferidos no [catálogo técnico](../CATALOGO_TECNICO.md). Sete poses e uma sequência real de passos e giros medidos no Godot, com comparação MultiMesh. O [carregamento isolado](../CATALOGO_TECNICO.md#carregamento-isolado-dos-modelos) abriu os 18 modelos em cinco processos novos. | Medir a primeira abertura no jogo e o desempenho com patrulhas em outra GPU, confirmar o restante das regressões e obter aprovação visual. Ophaniel segue planejado. |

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

A origem da perda observada era a gravação imediata do saldo em `SurvivalState.patch` combinada com `_gilded_stolen` em memória no controlador de batalha. A D-238 confirmou que o ladrão que ainda estava em combate conserva o dinheiro roubado ao recarregar o save. O encontro original mantém a formação e a vitória recupera o valor associado a cada ladrão derrotado. A fuga voluntária do grupo segue como questão de design separada.

### Recarga e reencontro na D-238

O Godot 4.7.2 registrou `GILDED ECONOMY AUDIT checks=51 failures=0` com renderização gráfica e perfil de save isolado. Na reprodução, o saldo carregou em 90 Macca, a patrulha original apareceu no mapa e o reencontro manteve os 10 Macca com o ladrão. A vitória registrou uma recuperação e o saldo terminou em 240, composto pelos 100 iniciais e pelos 140 de recompensa normal. Outra patrulha da mesma espécie ficou sem o registro do roubo. Um ladrão que já tinha fugido continuou ausente do combate após recarregar. O teste também cobriu a identidade da onda por sala de desafio, o reencontro de uma emboscada interrompida e a leitura de um save sem os campos da D-238.

O ensaio rodou na árvore de trabalho da `main` em `fa1d8aacdd272ffdbd57cf121d8d72881b483374` com a correção local. Os cinco commits exclusivos de `origin/main` afetavam apenas `docs/`. [Log completo](../../../../../captures/gilded_economy_audit/graphical_current.log).

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_economy_audit/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --path . --position -7000,-7000 --fixed-fps 60 --quit-after 2400 --script res://tools/audit_gilded_maw_economy.gd
```

No mesmo modo e em perfil separado, `verify_d170_saves.gd` concluiu 63 verificações com zero falhas, `verify_survival_gilded_maw.gd` confirmou 50 salas e 1.585 células alcançáveis e `verify_survival_gilded_maw_world.gd` confirmou 50 salas cobertas e 100 focos dourados. Os três encerraram com código 0.

A regressão geral `verify_survival_fortune.gd` concluiu 237.504 verificações e zero falhas de regra. Ao encerrar, o Compatibility registrou 16 avisos de texturas ainda alocadas. A reprodução isolada abriu e fechou três lutas até a fase de planejamento por estrato. A Necrópole reproduziu quatro avisos e a Boca Dourada encerrou sem avisos. [Regressão geral](../../../../../captures/gilded_economy_audit/graphical_verify_survival_fortune.log) · [Necrópole](../../../../../captures/gilded_economy_audit/fortune_stage_plan_1.log) · [Boca Dourada](../../../../../captures/gilded_economy_audit/fortune_stage_plan_3.log).

### Curva de saldo até a Boca Dourada

Foram simuladas 16 sementes nos dois percursos, com saldo inicial de 40 Macca e vitórias resolvidas pelo controlador real. O percurso com patrulhas acionou dois intervalos de surgimento em cada estrato e venceu as quatro patrulhas geradas. O ensaio mediu recompensas disponíveis em condições controladas, com vitórias forçadas e sem incorporar gastos, saques de baú, uso de relíquias de ganho ou escolhas da escada.

| Percurso | Saldo ao entrar na Boca Dourada | Faixa de Greed na entrada | Saldo ao vencer o guardião do terceiro estrato |
|---|---:|---:|---:|
| Guardiões | 310 (295–360) | 20% em 16/16 sementes | 550 (520–650) |
| Guardiões e quatro patrulhas por estrato | 800 (645–995) | 30% em 16/16 sementes | 1.437,5 (1.170–1.670) |

Os saldos são medianas, com mínimos e máximos entre parênteses. Na Boca Dourada, cada vitória de patrulha rendeu em média 114,30 Macca. Foram registrados 42 roubos de 40 Macca, todos recuperados nas vitórias desse ensaio. Deduzir uma relíquia de 117 e uma cura de 45 das amostras de entrada levaria todas as 16 runs de guardiões à faixa de 10% e deixaria 15 das 16 runs com patrulhas na faixa de 30%.

Em uma amostra independente dos 16 mapas da Boca Dourada, 33 dos 144 baús comuns eram mímicos. O saque comum sem mímico teve mediana de 42 Macca. A mediana dos 32 baús raros foi 69, e a parte do saque de mímico atribuída ao baú teve mediana de 66, além da recompensa de batalha.

O ensaio de saldo iniciou na revisão `60e767539a20205ee84c74376175aac9b7dd79e1` e produziu `MACCA CURVE | 32 runs, 96 stratum snapshots, 0 failures`. A evidência bruta está em `captures/gilded_macca_curve/curve.log`, `measurements.json` e `chests.json`. Para repetir o ensaio em perfil isolado, use `tools/audit_gilded_macca_curve.gd`.

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_macca_curve/profile').FullName
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --fixed-fps 60 -s res://tools/audit_gilded_macca_curve.gd
```
