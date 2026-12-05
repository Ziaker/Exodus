# Zona III — Oceano dos Tesouros

O modelo `Sea_Of_Hoards.blend` contém duas cenas editáveis. **Drowned horizon** tem uma superfície monetária contínua dos dois lados, cristas suspensas e torres parcialmente soterradas. **Coastal lookout** contém as ruínas e depósitos laterais que enquadram a vista sem cobrir o centro. Este estudo responde à seção 14 do prompt mestre.

Os dois mirantes usam as salas laterais **III-L2** e **III-L3**, que já existem na Espinha Deformada. Seus parapeitos externos ficam abaixo da linha dos olhos. As células externas continuam bloqueadas na grade, e as duas salas permanecem nos mesmos circuitos. A geometria distante é cenográfica.

## Fluido monetário

O arquivo reúne as nove formas do §12.3 em cenas editáveis salvas pelo Blender MCP. A **cascata** desce de uma boca de pedra para uma calha. O **redemoinho** leva as moedas por sulcos espirais em direção ao vão. No **rio parcialmente solidificado**, duas crostas deixam um canal para o metal corrente. No **túnel**, uma onda suspensa cobre a passagem e as moedas percorrem sua face interna. [Fluido_Monetario.blend](Fluido_Monetario.blend)

A **fonte ascendente**, o **reservatório invertido** e a **corrente monetária** usam as malhas de `Midas_Ponte_e_Fonte.blend`. O controle de solidificação escolhe entre os seis estados artísticos desse estudo. As **ondas** e o **oceano de moedas** usam as duas superfícies e as quatro cristas de `Sea_Of_Hoards.blend`. As duas cenas trazem as 14 trajetórias exportadas do Survival, do salto acima do metal até o pouso na pedra. A direção ajustável da corrente mantém o destino das moedas nos parapeitos. Cada cena tem uma câmera geral e outra de exploração.

O gerador recebe um JSON que mapeia cada nome de cena aos controles a substituir. As propriedades personalizadas das cenas registram os valores usados na geração. `densidade`, `proporcao_moedas` e `escala_moedas` controlam a distribuição das moedas. `velocidade_visual` e `direcao` controlam o percurso, `turbulencia` e `amplitude` deformam a superfície, `altura`, `largura` e `comprimento` definem o volume, `brilho` controla a emissão e `solidificacao` expande as crostas. A altura atua nas formas com queda, vórtice ou cobertura. Uma variação de densidade pede nova contagem na exportação.

```powershell
$blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
& $blender -b --python-exit-code 4 --python tools/model_gilded_monetary_fluid.py -- --controls /caminho/controles.json --output /caminho/variante.blend
```

| Peça | Vértices após exportar e abrir no Godot |
|---|---:|
| Cascata | 2.543 |
| Redemoinho | 2.331 |
| Rio parcialmente solidificado | 2.123 |
| Túnel de ondas suspensas | 2.448 |
| Fonte ascendente | 2.784 |
| Reservatório invertido | 2.784 |
| Corrente monetária | 1.788 |
| Ondas | 2.602 |
| Oceano de moedas | 2.602 |

A auditoria cruzou o Blender com o Godot na `main` em `60e767539a20205ee84c74376175aac9b7dd79e1`. Cada peça tem vinte moedas em movimento e a linha central do túnel ficou livre na altura dos olhos. Com o filtro, o arco continua visível, mas as moedas no teto perdem o brilho e aparecem sobretudo como silhuetas. A exportação de conferência usa um quadro por peça. O `.blend` guarda as animações e os materiais procedurais. A integração dessas quatro peças na planta do Survival segue pendente.

Nas cinco cenas reaproveitadas, o Blender confirmou movimento das 22 moedas da fonte, das 22 da vista do reservatório e das 20 da corrente. Nas duas cenas marítimas, as 14 moedas passaram pelo ar e chegaram à borda seca. O piso dos dois mirantes usa a planta do Survival. As moedas do oceano mantêm fases independentes, e a linha do tempo cobre o ciclo completo mais longo. Os GLBs de conferência registram um quadro. [Cinco vistas novas](../../../../../captures/gilded_fluid_presets/presets.png) · [Salto até o parapeito](../../../../../captures/gilded_fluid_presets/pouso.mp4) · [Comandos e resultados](../../../../../captures/gilded_fluid_presets/evidencia.txt).

Para atualizar as trajetórias com os ajustes atuais do Survival, rode o exportador a partir da raiz do projeto, em um perfil Godot separado.

```powershell
$env:APPDATA=(New-Item -ItemType Directory -Force 'captures/gilded_fluid_presets/profile_export').FullName
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 600 -s res://tools/export_gilded_fluid_sea_tracks.gd
```

[Vistas da cascata, redemoinho, rio e túnel](../../../../../captures/gilded_monetary_operator/fluido_monetario.png) · [Redemoinho em movimento](../../../../../captures/gilded_monetary_operator/redemoinho.mp4) · [Auditoria das quatro primeiras peças](../../../../../captures/gilded_monetary_operator/evidencia.txt).

### Cenas animadas no Godot

O pacote `assets/generated/survival/the_gilded_maw/monetary_fluid/` contém nove cenas nativas de 1,91 MB no total. As ações do Blender levam posição e escala das moedas, rotação dos saltos e alvos de deformação das ondas. O material do fluxo usa as UVs de percurso, acompanha o relógio da animação e mantém um estado independente por instância. As cenas marítimas reproduzem a janela de movimento exportada do Blender. Os saltos contínuos durante a exploração do Survival usam o controlador já existente.

Na `main` em `60e767539a20205ee84c74376175aac9b7dd79e1`, o teste das cenas empacotadas registrou zero falhas. Todas as moedas se deslocaram, as ondas deformaram e as 14 moedas de cada cena marítima chegaram às bordas secas. A abertura e a renderização no Compatibility confirmaram o teto de 3.000 vértices por peça. A regulação da profundidade de sombra ainda precisa da luz das salas. Na prévia isolada com o filtro, o metal fica mais escuro e mais avermelhado que no Blender, especialmente nas moedas e nas ondas distantes. A planta aprovada deixa pendente a distribuição das peças novas.

```powershell
$blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$arquivo='assets/generated/ambiente-e-interacoes/the_gilded_maw/oceano_estudo/Fluido_Monetario.blend'
& $blender -b $arquivo --python-exit-code 4 --python tools/export_gilded_monetary_fluid.py -- --output captures/gilded_fluid_game/glb
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 900 -s res://tools/pack_gilded_monetary_fluid.gd
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 900 -s res://tests/verify_gilded_monetary_fluid.gd
```

[Vistas gerais](../../../../../captures/gilded_fluid_game/painel.png) · [Primeira pessoa com filtro](../../../../../captures/gilded_fluid_game/primeira_pessoa.png) · [Cascata em movimento](../../../../../captures/gilded_fluid_game/cascata_godot.mp4) · [Oceano em movimento](../../../../../captures/gilded_fluid_game/oceano_godot.mp4) · [Auditoria](../../../../../captures/gilded_fluid_game/evidencia.txt).

### Encaixe na planta aprovada

As 50 salas medem 5 × 5 unidades. O estudo mediu a parte visível de cada peça acima do piso e percorreu as trajetórias de todas as moedas na linha do tempo. Ele calculou o menor quadrado em que cada contorno pode caber com uma rotação livre. As quatro peças originais ultrapassam a câmara de 5 × 5 mesmo nesse ângulo de menor largura. [Prancha de comparação](../../../../../captures/gilded_fluid_placement/comparacao_encaixes.png).

| Peça | Largura × comprimento acima do piso | Lado mínimo do quadrado | Altura máxima |
|---|---:|---:|---:|
| Cascata de moedas | 4,18 × 5,48 | 5,47 | 2,93 |
| Redemoinho | 5,41 × 6,98 | 6,24 | 1,80 |
| Rio parcialmente solidificado | 4,18 × 5,13 | 5,11 | 0,71 |
| Túnel de ondas suspensas | 4,09 × 5,26 | 5,26 | 2,93 |

Entre as 48 salas inteiramente cobertas, 20 têm um ponto de teto que alcança a altura da cascata ou do túnel. A altura do redemoinho passa por esse critério em 40 salas. O rio passa nas 48. O encaixe de uma futura peça adaptada ainda depende da altura do teto ao longo do modelo e da posição dos acessos.

Na árvore de trabalho em `fa1d8aacdd272ffdbd57cf121d8d72881b483374`, o Blender avaliou as 50 câmaras e a geometria das quatro peças. O teste gráfico do Godot leu as quatro cenas nativas e confirmou as dimensões da malha fixa com diferença inferior a 0,001 unidade. [Medições em JSON](../../../../../captures/gilded_fluid_placement/encaixes.json) · [Log do Blender](../../../../../captures/gilded_fluid_placement/encaixes.log) · [Log do Godot](../../../../../captures/gilded_fluid_placement/encaixes_godot.log).

```powershell
$d03Blender='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$d03Fluido='assets/generated/ambiente-e-interacoes/the_gilded_maw/oceano_estudo/Fluido_Monetario.blend'
& $d03Blender -b --factory-startup $d03Fluido --python-exit-code 4 --python tools/audit_gilded_fluid_placement.py
```

## Corrente em jogo

O Godot usa `gold_current.gdshader` na superfície dos lados leste e oeste e nas quatro cristas. As ondulações maiores deslocam os vértices dos modelos exportados. Ondas mais estreitas e reflexos avançam pela superfície em coordenadas do mundo, inclusive com o jogador parado. O perfil das cristas abaixa e oscila para manter a leitura de água corrente. Torres e parapeitos mantêm o enquadramento da costa.

O vídeo `captures/gilded_sea_current/mar_de_ouro.mp4` mostra quatro segundos de cada mirante, com o filtro do jogo. Para reproduzir, use `Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 60 -s res://tools/capture_gilded_maw_gameplay.gd -- --sea-clip`. O modo grava 240 quadros em `captures/the_gilded_maw_monuments_frames_sea_current/`.

## Moedas saltando para a pedra

`sea_coin_jumps.gd` usa as 14 moedas 3D do arquivo do horizonte. Elas partem debaixo da superfície, giram e brilham no ar e caem na parte seca dos mirantes leste e oeste. Cada moeda tem fase, arco, rotação e pausa próprios. Há um pequeno quique na pedra e uma pausa antes de a moeda desaparecer abaixo da borda para repetir o salto. As moedas são parte da paisagem.

O vídeo `captures/gilded_sea_coins/moedas_fora_do_mar.mp4` mostra seis segundos em cada lado, com o filtro do jogo. O mesmo comando de captura aceita `--coin-clip` para gravar os 360 quadros. A câmera baixa deixa as moedas deitadas quase de perfil na pedra. A forma circular fica mais legível no ar.

### Fundo da opção B

A D-247 aplica a opção B no Survival, com a cúpula ondulada retirada da Boca Dourada. O [vídeo de doze segundos](../../../../../captures/gilded_current_4939064/mirantes_opcao_b_survival.mp4) alterna o leste e o oeste, mostrando as ondas e as moedas que caem sobre a pedra com o filtro misto. A captura carrega o mapa e o HUD do Survival num perfil de teste. As gravações anteriores desta página ainda mostram a cúpula.

Os testes rodaram no Godot 4.7.2 com a `main` e `origin/main` em `4939064c39a31182cfd988f205bfa89a8db43088`. O teste da cúpula falhou antes da mudança. Na versão com B, a cena mundial registrou **zero falhas, 50 salas com teto e 100 focos dourados**. [Teste antes](../../../../../captures/gilded_current_4939064/ceu_b_antes.log) · [Teste depois](../../../../../captures/gilded_current_4939064/ceu_b_depois.log).

### Visita costeira com cenário 3D completo

[Boca_Dourada_Visita.scn](../interacoes_estudo/visita_exportada/Boca_Dourada_Visita.scn) reúne os **109 módulos** da planta exportada, o fundo da opção B, duas superfícies e quatro cristas do mar, o filtro misto, os **14 saltos costeiros** e as [Fontes de Midas](../CATALOGO_TECNICO.md#fontes-na-cena-de-visita). A cena nativa pesa 2,16 MB e abre sozinha. Para mudar o ponto de observação no Godot, mova `Olho` e gire a câmera `Olho/Visao`.

As moedas usam faixas de animação individuais, amostradas do controlador existente a 60 Hz. A forma das ondas vem do shader do mar. No Godot 4.7.2, a cena foi reaberta em projeto vazio, com o arquivo nativo e o auditor. Os testes confirmaram a opção B e **sete moedas pousando no parapeito leste e sete no oeste**, com interseção na pedra seca. [Log da reabertura](../../../../../captures/gilded_current_4939064/coast_b_reopen.log).

O vídeo de **20 segundos** anterior à D-247 percorre os corredores cobertos de `III-P3` e `III-P4` até os mirantes `III-L2` e `III-L3`. A gravação usa o filtro do jogo sobre a cena isolada com a cúpula original. [Vídeo da travessia](../../../../../captures/gilded_coast_review/visita_ao_oceano.mp4) · [Quadros da aproximação](../../../../../captures/gilded_coast_review/travessia_mirantes.png).

Para reproduzir, copie a [planta `Abobadas.scn`](../interacoes_estudo/abobadas_exportadas/Abobadas.scn) para o projeto isolado. Preserve os caminhos dos arquivos do horizonte, do filtro e dos controladores de moedas e fontes. Inclua `tools/gilded_review_fountains.gd`. Abra [pack_gilded_coast_review.gd](../../../../../tools/pack_gilded_coast_review.gd) como `pack.gd`. Copie a cena gerada para um segundo projeto com [audit_gilded_coast_review.gd](../../../../../tools/audit_gilded_coast_review.gd) como `audit.gd`.

```powershell
$d03Coast = Join-Path $PWD 'captures/gilded_current_4939064'
$d03Grid = Join-Path $PWD 'captures/gilded_vault_modules/grid_tetos.json'
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Coast/coast_pack_b" --script res://pack.gd -- $d03Grid
.\Godot_v4.7.2-stable_win64_console.exe --path "$d03Coast/coast_reopen_b" --script res://audit.gd -- $d03Grid "$d03Coast/coast_frames_b"
```

## Reprodução

1. No Blender MCP, execute `tools/model_gilded_landmarks.py --only-sea`. A chamada Python equivalente é `runpy.run_path(path)["build"](only_sea=True)`. Ela exporta `sea_horizon.glb` e `sea_lookout.glb` e grava a biblioteca editável intermediária em `captures/gilded_sea_source/Sea_Of_Hoards_Library.blend`.
2. Abra essa biblioteca com Blender 5.2 em modo background e execute `tools/render_gilded_sea.py`. O script salva o projeto independente e as vistas de exploração, aérea e do módulo do mirante.
3. Execute `tools/pack_gilded_vault_models.gd -- --only-sea` no Godot para converter só os dois GLBs. Use `tools/capture_gilded_maw_gameplay.gd -- --landmarks --stills-label=mirantes_costeiros` para obter as duas vistas no jogo com o filtro existente.

## Limite visual

As cristas do arquivo Blender são formas estáticas que servem de base ao movimento no Godot. A câmera baixa dos mirantes deixa uma faixa estreita de água acima da borda de pedra. O movimento ainda se lê melhor no vídeo do que num quadro fixo. A avaliação artística final é do autor.

## Evidência

- Blender MCP exportou `sea_horizon` com **2.546** vértices GLB e `sea_lookout` com **1.104**, contando as emendas de exportação. O projeto independente foi reaberto com Blender 5.2 e continha as duas cenas e câmera ativa.
- Base do Godot `f0d8bf051f9bd4bf3a9df99e371770c60a4a36c5`. `verify_survival_gilded_maw_world.gd` falhou primeiro nas duas linhas de visão e na ausência de mar contínuo, depois terminou com zero falhas. O teste também confirmou o bloqueio da grade externa e a base de pedra.
- `--landmarks --stills-label=mirantes_costeiros` gerou sete PNGs com código 0. Os dois PNGs laterais mostram a vista da última célula caminhável, com o filtro aplicado.
- Após a animação, `verify_survival_gilded_maw_world.gd` passou com zero falhas e verificou os materiais da água e das cristas, as torres e a grade. `verify_survival_gilded_maw.gd` retornou 50 salas, 1.585 células e zero falhas.
- `--sea-clip` terminou com 240 quadros. `ffprobe` confirmou 816 × 624, 30 FPS e 8 segundos. Com a câmera parada, a comparação de amostras na faixa de água mudou acima do limiar de luminância em 32,4% dos pixels no leste e 31,6% no oeste, em média. A amostra do próprio parapeito ficou em 0% nas duas vistas.
- `--coin-clip` terminou com 360 quadros em 12 segundos a 30 FPS. `verify_survival_gilded_maw_world.gd` confirmou o material das 14 moedas, a trajetória sobre a água e o pouso de cada uma na borda seca, com zero falhas.
