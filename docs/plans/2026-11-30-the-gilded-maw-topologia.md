# D-212 — The Gilded Maw: topologia aprovada

**Estado:** D-212 a D-215 implementadas em 2026-11-30 e validadas por busca de caminho no mapa 41×197.

**Índice canônico:** [`docs/DECISIONS.md`](../DECISIONS.md)  
**Estudos visuais:** [`assets/generated/ambiente-e-interacoes/the_gilded_maw/LEIA-ME.md`](../../assets/generated/ambiente-e-interacoes/the_gilded_maw/LEIA-ME.md)

## Decisão

A Dungeon III usa a topologia **Espinha Deformada**:

1. existe um percurso principal contínuo que atravessa as cinco zonas na sequência já aprovada;
2. cada zona pode abrir circuitos laterais que retornam ao percurso principal ou desembocam adiante nele;
3. pagamentos, chaves, senhas, depósitos, cofres e tesouros ocupam os circuitos laterais;
4. a perda de Macca não pode, por si só, tornar impossível concluir o percurso principal;
5. a arquitetura pode se deformar e parecer ilógica sem esconder a continuidade funcional do eixo principal.

```text
ENTRADA
  |
[ZONA I]----(circuito lateral)----+
  |                               |
[ZONA II]---(circuito lateral)----+
  |
[ZONA III]--(circuito lateral)----+
  |
[ZONA IV]---(circuito lateral)----+
  |
[ZONA V / GUARDIÃO]
```

O diagrama registra a relação original. A implementação atual usa salas 5×5 numa grade 41×197, com zonas alternadamente espelhadas.

## Contagem aprovada — D-213

Cada uma das cinco zonas possui **10 salas exploráveis**, totalizando **50 salas** na dungeon.

As 10 salas de cada zona abrangem conjuntamente o percurso principal e os circuitos laterais. A D-213 fixa a contagem total; a D-214 abaixo fixa a divisão, sem determinar tamanhos, formatos ou conteúdos.

## Divisão aprovada — D-214

Em cada zona:

- **6 salas** pertencem ao percurso principal;
- **4 salas** pertencem aos circuitos laterais.

No conjunto das cinco zonas, a dungeon possui **30 salas do eixo principal** e **20 salas laterais**. A D-215 abaixo fixa como essas quatro salas laterais se agrupam.

## Circuitos aprovados — D-215

As quatro salas laterais de cada zona formam **dois circuitos de duas salas**. Cada circuito possui duas conexões distintas com o percurso principal: uma saída e um retorno. Nenhum dos dois circuitos termina obrigatoriamente em beco sem saída.

```text
EIXO:      P1 ---- P2 ---- P3 ---- P4 ---- P5 ---- P6
                     \     /          \     /
CIRCUITOS:           L1--L2           L3--L4
```

O desenho é apenas relacional. Ele não fixa quais pares de salas do eixo recebem as conexões.

## Preservado do briefing aprovado

- cinco zonas com ramificações opcionais;
- tema da Avareza e progressão até a Boca Dourada;
- circuitos laterais compatíveis com fechaduras, senhas, chaves, pagamentos e tesouros;
- visual já estudado em Blender, com teto de 3.000 vértices por cena de referência.

## Implementação atual

- `tools/generate_gilded_maw_map.py` produz o recurso determinístico e a planta superior;
- `scripts/survival/the_gilded_maw_map.gd` expõe entrada, arena, salas, zonas e arestas;
- cada zona liga P2–L1–L2–P3 e P4–L3–L4–P5; a zona seguinte espelha o desenho;
- runs modernas usam a planta autoral no Estrato 3; saves legados conservam a geração antiga;
- Ophaniel continua guardião planejado: arte e mecânicas próprias não foram criadas, conforme a proibição do briefing de redesenhá-lo ou alterar suas mecânicas sem autorização específica.

As fórmulas econômicas atuais ficam isoladas em `scripts/survival/the_gilded_maw/rules.gd` para ajuste sem afetar os outros estratos. Elas são valores de implementação, não uma nova decisão numerada.

Nenhum desses pontos pendentes é inferido por este documento.

## Crítica extrema desta decisão

- **Correção:** a topologia evita um bloqueio obrigatório causado apenas por falta de Macca, mas ainda não prova conectividade até existir uma planta tile a tile validada por busca de caminho.
- **Fidelidade ao design:** a espinha mantém progressão legível e permite arquitetura ilógica nos circuitos; o risco concreto é o eixo ficar visualmente convencional demais se todas as voltas forem meros corredores retangulares.
- **Bugs:** a conectividade, o retorno dos circuitos e a seleção moderna/legada têm testes; portas econômicas especiais ainda não existem.
- **Omissões:** fechaduras douradas, senhas, pagamentos ambientais e o encontro próprio de Ophaniel não foram implementados.
- **Regressões:** conectar esta planta ao Estrato 3 sem preservar seed, save e regras atuais de geração pode quebrar runs existentes.
- **Risco:** concentrar todas as recompensas fora do eixo pode tornar o caminho principal pobre; isso deve ser avaliado somente depois que o criador decidir a densidade dos circuitos.
