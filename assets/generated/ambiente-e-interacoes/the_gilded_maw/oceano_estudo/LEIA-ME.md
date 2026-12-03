# Zona III — Oceano dos Tesouros

O modelo `Sea_Of_Hoards.blend` contém duas cenas editáveis. **Drowned horizon** tem uma superfície monetária contínua dos dois lados, cristas suspensas e torres parcialmente soterradas. **Coastal lookout** contém as ruínas e depósitos laterais que enquadram a vista sem cobrir o centro. Este estudo responde à seção 14 do prompt mestre.

Os dois mirantes usam as salas laterais **III-L2** e **III-L3**, que já existem na Espinha Deformada. Seus parapeitos externos ficam abaixo da linha dos olhos. As células externas continuam bloqueadas na grade, e as duas salas permanecem nos mesmos circuitos. A geometria distante é cenográfica.

## Corrente em jogo

O Godot usa `gold_current.gdshader` na superfície dos lados leste e oeste e nas quatro cristas. As ondulações maiores deslocam os vértices dos modelos exportados. Ondas mais estreitas e reflexos avançam pela superfície em coordenadas do mundo, inclusive com o jogador parado. O perfil das cristas abaixa e oscila para manter a leitura de água corrente. Torres e parapeitos mantêm o enquadramento da costa.

O vídeo `captures/gilded_sea_current/mar_de_ouro.mp4` mostra quatro segundos de cada mirante, com o filtro do jogo. Para reproduzir, use `Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 60 -s res://tools/capture_gilded_maw_gameplay.gd -- --sea-clip`. O modo grava 240 quadros em `captures/the_gilded_maw_monuments_frames_sea_current/`.

## Moedas saltando para a pedra

`sea_coin_jumps.gd` usa as 14 moedas 3D do arquivo do horizonte. Elas partem debaixo da superfície, giram e brilham no ar e caem na parte seca dos mirantes leste e oeste. Cada moeda tem fase, arco, rotação e pausa próprios. Há um pequeno quique na pedra e uma pausa antes de a moeda desaparecer abaixo da borda para repetir o salto. As moedas são parte da paisagem.

O vídeo `captures/gilded_sea_coins/moedas_fora_do_mar.mp4` mostra seis segundos em cada lado, com o filtro do jogo. O mesmo comando de captura aceita `--coin-clip` para gravar os 360 quadros. A câmera baixa deixa as moedas deitadas quase de perfil na pedra. A forma circular fica mais legível no ar.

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
