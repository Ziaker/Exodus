# Morte do inimigo por elemento e família — protótipo (elemento IGNO)

**O visual aguarda o julgamento do criador.**

Abra `index.html` (autocontido, sem servidor). Regerar: `python make_silhouettes.py <semente>` e depois `python build.py`.

## Como funciona
- A morte é **por elemento** (não por magia). Cada elemento tem um efeito por família visual: Mazik, Reza, Egípcio. Esta entrega: **IGNO**.
- Cada efeito é o **HTML canônico aprovado**, aberto num iframe com relógio manual. Só foi trocada a pintura da silhueta do inimigo (retângulos do HTML → silhueta real do jogo + animação de morte). Efeito, HUD e palco são os do HTML canônico, sem alteração.
- A morte **começa no quadro do dano** (T_dano) e some em T_dano + duração. Depois disso o alvo (e o nome/etiquetas/sombra dele) não é mais desenhado; o número de dano continua. O warp só age enquanto o alvo está vivo.
- Mortes portadas 1:1: 1 PISCAR, 2 ACHATAR, 3 PIXELAR, 4 PISCAR+PIXELAR (atual no jogo, marcada), 5 Eye collapse (1,85 s), 6 Ascend (1,70 s) — de `enemy_death_fx.gd`, `eye_collapse_fx.gd`, `ascend_fx.gd`. Nenhuma recebe estilo de família. Escala das constantes em px: proporcional ao tamanho que a figura teria no jogo (caixa 156×166 lógicos).
- Silhuetas: 3 sorteadas (semente 72041623) de `assets/graphics/battlers/`, uma por faixa de altura: Night Mokoi (pequena), Avian Zhuque (média), Tenma Indrajit (grande). Geradas pelo mesmo algoritmo de `PlayableHud.set_opponent_sprites` (máscara sólida, buracos preenchidos, fundo VX removido). São placeholders SMT do projeto.

## Efeitos (origem exata)
| Família | Magia | Alcance | Arquivo · função | Cânone | T_dano usado |
|---|---|---|---|---|---|
| Mazik | Ignoma | 1T | `docs/vfx_refs/d124_d125/d124_skills_vfx_v3.html` · `renderIgnoma()` | CANON_SKILLS_D124 §1 #6 | 0,667 s (o HTML desenha o dano em `floor(t*12)/12 ≥ 0,62`) |
| Mazik | Ignoma Esh [ZAHAV] | 2T | `d124_skills_vfx_v4.html` · `renderIgnomaEsh()` | D124 #6Z | 0,667 s e 1,083 s |
| Mazik | Ember Ignoma [ZAHAV] | 3T | `docs/vfx_refs/d220/mazik_batch5_vfx_canon.html` · `renderEmberIgnoma()` | D220 §1 #4 | 0,62 s nos 3 |
| Reza | Esh | 1T | `prototypes/d118-prayers-vfx/round5_esh_seraf.html` · `renderEsh()` (v3, a canônica) | D-118 | 0,44 s |
| Reza | Shalhevet | 3T | `round3_shalhevet_nogah_lior.html` · `renderShalhevet()` | D-118 | 0,58 / 0,82 / 1,06 s |
| Egípcio | Shesasa | 3T | `docs/vfx_refs/d142/d142_animal_magics_vfx_canon.html` · `renderShesasa()` | CANON_SKILLS_D142 §2 | 0,95 s nos 3 |

## Perguntas ao criador
1. **Chamas e letras cobrem a morte.** Nos efeitos canônicos de fogo (Ignoma, Ember Ignoma e Esh/Shalhevet com as letras) o efeito é desenhado por cima do alvo e esconde boa parte da morte nos primeiros 0,35 s. Manter assim (como seria no jogo, onde a silhueta fica abaixo do VFX) ou a morte deve aparecer por cima do efeito?
2. **IGNO só tem Egípcio de 3 alvos (Shesasa).** Os cenários "alvo único" e "AoE mata 2" ficam desabilitados para a família Egípcia. Existe um efeito egípcio de fogo de 1 alvo que devo usar?
3. **Quais magias representam cada família em IGNO?** Usei as de fogo que têm HTML canônico (tabela acima). `Esh Sinai`, `Lehavah`, `Nogah`, `Ur Esh`, `Nitzotz`, `Esh Ochelet` (rezas) têm HTML mas não entraram; diga se entram.
4. Próximo elemento a entregar.

## Verificação feita (sobre a árvore de trabalho; nada commitado)
- Varredura de todas as combinações efeito × cenário disponível × 6 mortes (108): percorrida de 0 até o fim do efeito em passos de 1/20 s, sem exceção JS e com o relógio do HTML igual ao do protótipo.
- Folhas de contato (6 mortes × 6 instantes: antes do dano, T_dano, 35%, 70%, T_some − 0,02 s, T_some + 0,03 s) abertas e olhadas, uma inimigo por efeito: Ignoma (inimigo B), Ignoma Esh (A: mortes 1–3; C: 1–6), Ember Ignoma (B), Esh (B), Shalhevet (A), Shesasa (B). Os inimigos não listados usam o mesmo código com outro T_dano (Ember Ignoma e Shesasa: iguais; Shalhevet: 0,82 e 1,06 s) e foram cobertos só pela varredura numérica.
- Cenários "último inimigo" (palco vazio depois da morte, sem tela de vitória) e "sobrevive" (alvo intacto, nome e BURN mantidos) olhados no Ignoma.
- Defeito encontrado e corrigido: nome, etiquetas e sombra do alvo continuavam depois da morte.
- Sem capturas em arquivo: as imagens foram abertas no painel do navegador durante a sessão. Para refazer: `window.__proto.pick(efeito, cenário, morte)` e `window.__proto.seek(segundos)` no console da página.
- Não alterado: nenhum arquivo do jogo; `GameVersion.BUILD` não muda.
