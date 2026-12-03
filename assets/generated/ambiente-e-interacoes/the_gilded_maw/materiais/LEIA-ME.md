# Boca Dourada · biblioteca de materiais

[Boca_Dourada_Materiais.blend](Boca_Dourada_Materiais.blend) reúne 40 materiais de origem e dez amostras editáveis. Cada amostra tem sua própria cena, com câmera e iluminação iguais. Bronze e latão ocupam duas cenas da mesma família. O arquivo pode ser aberto diretamente ou usado para anexar materiais em outro projeto Blender.

Os materiais marcados com `Origem` vêm de seis arquivos de estudo, monumentos, costa e Midas. Os materiais marcados com `Amostra editável` são cópias com controles de acabamento. As imagens necessárias aos materiais de origem estão empacotadas. O [catálogo técnico](../CATALOGO_TECNICO.md) identifica as versões exportadas e os shaders usados na exploração.

[Prancha Blender](../../../../../captures/gilded_material_library/amostras_blender.png) · [Prancha com filtro](../../../../../captures/gilded_material_library/amostras_filtradas.png) · [Manifesto de procedência](../../../../../captures/gilded_material_library/materials.json)

## Amostras

| Material | O que aparece na amostra |
|---|---|
| Ouro bruto | Afloramentos irregulares com facetas e contato com pedra. |
| Ouro envelhecido | Lajes manchadas com variação de desgaste. |
| Ouro solidificado | Estrias e cristas de um fluxo detido em malha. |
| Moedas fundidas | Sedimento monetário da maquete leve e discos parcialmente legíveis em orientações diferentes. |
| Pedra brutalista | Lajes deslocadas com rugosidade e relevo mineral. |
| Bronze | Pátina avermelhada e marcas sobre a placa de ferragem. |
| Latão | Amostra experimental a partir do ouro da maquete com a rugosidade da ferragem de bronze. |
| Pirita | Cubos interligados sobre a matriz, com a cor de metal da maquete. |
| Dentes mineralizados | Marfim irregular com ouro na junção de cada fragmento. |
| Negro oleoso | Massas escuras em placas. |

O exemplar de pirita da Espanha informa o hábito cúbico e o brilho de tom semelhante ao do latão. A amostra usa a geometria cúbica como referência de leitura. [Smithsonian, NMNH R18657](https://naturalhistory.si.edu/explore/collections/geogallery/10026573)

O jarro de latão com bico em forma de lâmpada mostra áreas amplas de metal em contraste com incrustação escura. A referência informa o contraste do material. [The Met, Ewer with Lamp-Shaped Spout](https://www.metmuseum.org/art/collection/search/448956)

## Edição no Blender

No seletor de cenas, escolha uma amostra. No Shader Editor, localize **Controles da Boca Dourada**. O grupo expõe tom, rugosidade, metalicidade, escala de textura, erosão, fraturamento, relevo, oxidação e distribuição. Há um segundo tom para a pátina.

O controle de escala atua no acabamento procedural. A textura já gravada no material de origem usa o UV antigo. O relevo é Bump nos nós. As cristas, os cubos, as moedas e as formas dentárias são geometria dos modelos da amostra. A exportação de um acabamento alterado exige novo bake compatível com o Godot.

No teste do ouro envelhecido, os nove controles produziram diferenças de luminância em ensaios separados com a mesma câmera e luz. A oxidação quase desaparecia na primeira renderização. A máscara passou a cobrir uma faixa mais ampla e a cor de pátina passou a usar o tom escuro do material de origem. No segundo teste, a variação de oxidação mudou 32,86% do recorte acima do limiar de cinco níveis de luminância. [Prancha dos controles](../../../../../captures/gilded_material_library/comparacao_controles.png) · [Diferenças medidas](../../../../../captures/gilded_material_library/controle_delta.json)

## Reprodução e evidência

```powershell
$b='C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
$s='tools/model_gilded_material_library.py'
$a='assets/generated/ambiente-e-interacoes/the_gilded_maw/materiais/Boca_Dourada_Materiais.blend'
& $b --background --factory-startup --python-exit-code 4 --python $s
& $b --background --factory-startup $a --python-exit-code 4 --python $s -- --render-library
& $b --background --factory-startup $a --python-exit-code 4 --python $s -- --audit-controls
```

O Godot da base `5af701c0dba3156f256c31fac130f436d631d8e0` aplicou o shader de exploração aos dez renders Blender em 560 × 350 com `-s res://tools/filter_gilded_study_matrix.gd -- gilded_material_library` seguido pelos IDs do manifesto. As imagens `_raw.png` e `_filtered.png` mostram as duas etapas. A abertura independente verificou dez cenas, 40 materiais de origem e o máximo de 568 vértices avaliados por cena. O render das amostras e a auditoria de controles terminaram com código 0. O Blender avisou sobre a gravação da miniatura no cache do Windows durante o salvamento. O projeto foi salvo e reaberto, e as pranchas foram geradas separadamente. O hash permaneceu igual antes e depois dos testes de render. O `git status --short` registra o gerador e a pasta da biblioteca como locais.

Na comparação visual, os discos fundidos só ficam bem legíveis no detalhe e o negro oleoso fica próximo da pedra brutalista com o filtro. O latão e a pirita são amostras de comparação. O uso delas nas salas depende da revisão do autor.
