# Plano de Implementação — Revamp das Linhas de Ritmo, Aba de Configurações e Interrupção no Contra-Ataque

**Data:** 2026-12-01  
**HEAD de referência:** `2212475a138567702b690e7abfa08aee4c0fcd67`  
**Protótipos HTML interativos validados (referência visual/mecânica):**
- [rhythm_rails_options.html](../../prototypes/rhythm-revamp/rhythm_rails_options.html) — 3 estilos visuais + Ataque (1 marca / 2× Lunge), Bloqueio, Contra-Ataque + sliders de tamanho (`POINT`, `BLAST`, `PONTEIRO`).
- [settings_rhythm_tab.html](../../prototypes/rhythm-revamp/settings_rhythm_tab.html) — layout da tela `CONFIGURAÇÕES → Linhas de Ritmo` com **Opção 1 como Principal** e arena interativa de teste do jogador.
- [counter_interrupt_lab.html](../../prototypes/rhythm-revamp/counter_interrupt_lab.html) — laboratório interativo isolado das **5 alavancas de Interrupção** no Contra-Ataque (`AGI Igual`, `Inimigo Rápido`, `Herói Rápido`).

---

## §0. Escopo Aprovado & Pendências de Decisão do Autor

### Já aprovado pelo criador
1. **3 estilos visuais na aba `CONFIGURAÇÕES → Linhas de Ritmo`** com arena interativa de teste do jogador antes de aplicar/salvar:
   - **Opção 1 (`"scribble"`) — Principal / Padrão:** Tinta & Rabisco **10 FPS** (`#1b1512` / `#f7f3ed` / `#d0aa64` / `#81e6a8`).
   - **Opção 2 (`"duat"`) — Linho & Lâmina Ritual (Duat):** fita com pontas em entalhe duplo, placas `BLAST` douradas, cartucho central `POINT` e lâmina obelisco escalável. **Observação D-221:** animações da estética egípcia 2D usam cadência **fluida contínua** (revogação dos 10 FPS travados de D-140/D-204 nesta estética).
   - **Opção 3 (`"topographic"`) — Perfil de Tensão + Pinça (SMT):** altura do relevo codifica zona (`TRILHA` < `BLAST` < `POINT`, invertido no Bloqueio e contraposto no Contra-Ataque) + ponteiro em pinça `[ ]` mostrando o intervalo real de captura.
2. **Acesso compartilhado ao menu de pausa/configurações** usando o mesmo overlay reutilizável:
   - Tela Título (`scripts/title/title_screen.gd` — opção `Options`),
   - Pausa do Survival (`scripts/survival/survival_world.gd` — opção `SETTINGS` em `_pause_options()`),
   - Pausa e Configurações do **Modo Principal** (`prototypes/dungeon-crawler/dungeon_proto.gd` — abertura por `ESC` com `RESUME`, `SETTINGS`, `TITLE`).
3. **Persistência em `user://exodus_settings.json`** com `"scribble"` (Opção 1) como padrão.
4. **Correções/melhorias já aprovadas pelo criador:**
   - **Clamp de segurança em `2× Lunge`:** impedir que `BLAST` de duas marcas adjacentes (`0.35` e `0.65`, distância `0.30`) se sobreponham (`blast_half <= min_mark_gap * 0.45`).
   - **Duração canônica `1.0s`** (`BattleMath.RHYTHM_FIXED_SECONDS`) na arena de teste de Configurações em vez dos `1.15s`/`1.05s` usados no preview HTML.
   - **Miniaturas animadas nos 3 cards** da lista de estilos (em vez de barras CSS estáticas).
   - **Navegação completa por teclado + mouse** (`Setas`, `Tab`, `Z`/`Enter`, `X`/`Esc`, sliders e clique direto na arena).

### Pendências para resposta do criador ANTES de codar as Fases 2 e 3 *(RESOLVIDAS em 2026-12-01)*
1. **Contra-Ataque — alavancas aprovadas:** **todas as 5 aprovadas** (`(1)` `counter_wide_clash`, `(2)` `counter_cross_marker`, `(3)` `counter_slow_mo`, `(4)` `counter_ai_waits`, `(5)` `counter_sp_tiebreak`), **ligadas de início** e com toggle individual ON/OFF em Configurações; `ENEMY_COUNTER_CHANCE = 0.33` mantido.
2. **Regras de escalonamento dinâmico de `BLAST` e `PONTEIRO`:** aprovadas (`Zohar`, `Blind`, `DEF`/`MEF`, `SP`, e hooks futuros em `SkillBook` `blast_mult` / `pointer_px_bonus`).
3. **Numeração de decisões (`docs/DECISIONS.md`):** **`D-223`** reservado e registrado (`D-222` já pertencia ao Lote 6 canônico).

### Regras operacionais obrigatórias
- **Não sobrescrever trabalho pré-existente no working tree:** há arquivos modificados/untracked anteriores do criador no repositório; editar apenas os arquivos listados abaixo e nunca usar `checkout`/`reset`/`clean`.
- **D-130 (`AGENTS.md`):** testes e capturas rodam somente sobre a árvore principal atualizada (`git rev-parse HEAD` citado na evidência).
- **Validação visual (`AGENTS.md` #7):** capturas em `1632×1248` inspecionadas com `read_file` e exibidas inline em PNG para aprovação do autor.

---

## Fase 1 — Persistência (`scripts/core/game_settings.gd`)

Criar `scripts/core/game_settings.gd` (`class_name GameSettings`, `extends RefCounted`) no padrão de `scripts/core/progress_store.gd`:
- Constantes:
  - `const SAVE_FILE := "exodus_settings.json"`
  - `const SAVE_PATH := "user://" + SAVE_FILE`
  - `const RHYTHM_STYLES: Array[StringName] = [&"scribble", &"duat", &"topographic"]`
  - `const DEFAULT_RHYTHM_STYLE := &"scribble"` (Opção 1 — Principal)
- Isolamento de testes: `static var save_path_override: String = ""` + helper `_path()`.
- Cache em memória para evitar leitura de disco a cada frame do combate, invalidado no `save_settings()` / `reset_defaults()`.
- API pública:
  - `static func load_settings() -> Dictionary` (fallback seguro para padrão em arquivo ausente/corrompido/JSON inválido ou estilo desconhecido).
  - `static func save_settings(data: Dictionary) -> bool`
  - `static func rhythm_style() -> StringName`
  - `static func set_rhythm_style(style: StringName) -> bool`
  - `static func reset_defaults() -> bool`

---

## Fase 2 — Motor Matemático de Ritmo & Contra-Ataque (`scripts/core/battle_math.gd`)

Atualizar `scripts/core/battle_math.gd` preservando compatibilidade retroativa com chamadas existentes (novos parâmetros opcionais com valores default seguros):
1. **Avaliação por intervalo real do ponteiro (`ptr_half`):**
   - Estender `rhythm_zone_at(marker_position: float, center: float, point_half: float = POINT_HALF_WIDTH, blast_half: float = BEAM_HALF_WIDTH, ptr_half: float = 0.0) -> RhythmResult` e `rhythm_zone(...)`.
   - Com `ptr_half == 0.0` e `blast_half == BEAM_HALF_WIDTH`, todos os testes atuais (`test_battle_math.gd`, `test_battle_combat.gd`, `verify_playable_skills.gd`) continuam passando identicamente.
   - Com `ptr_half > 0.0`: `distance <= point_half + ptr_half` → `POINT`; `distance <= blast_half + ptr_half` → `BEAM` (`BLAST`); senão `MISS` (`TRILHA`).
2. **Helpers de largura dinâmica (`BLAST`, `PONTEIRO` e multi-marca):**
   - `static func clamp_blast_for_marks(blast_half: float, marks: Array[float]) -> float`: se houver 2+ marcas (`Lunge` em `0.35` e `0.65`), limita `blast_half` a no máximo `(min_gap * 0.45)` para garantir separação visual/mecânica limpa no centro.
   - `static func unit_blast_half(own: BattleUnit, rival: BattleUnit, is_defense: bool = false) -> float` e `static func unit_pointer_px(own: BattleUnit, rival: BattleUnit) -> int` + `pointer_half_width(ptr_px: float, rail_px: float) -> float` (preenchidos conforme resposta do criador sobre modificadores).
3. **Helpers de Contra-Ataque (`D-049` / alavancas aprovadas):**
   - `static func counter_crossing_fraction(white_seconds: float, red_seconds: float) -> float`: `red_seconds / maxf(0.001, white_seconds + red_seconds)`.
   - `static func counter_crossing_time(white_seconds: float, red_seconds: float) -> float`: `(white_seconds * red_seconds) / maxf(0.001, white_seconds + red_seconds)`.
   - `static func pointers_aligned(white_position: float, red_position: float, gap: float = PERFECT_INTERRUPT_GAP) -> bool` (gap efetivo combinando margem aprovada + `white_ptr_half + red_ptr_half`).
   - `static func resolve_counter(..., tie_hero_advantage: bool = false) -> Dictionary`: aplica desempate em `POINT` caso alavanca 5 seja aprovada.

---

## Fase 3 — Renderizador Compartilhado e Barras de Combate

Criar um renderizador único reutilizado tanto pelo combate real quanto pela arena de teste das Configurações (regra de qualidade: zero duplicação de lógica de desenho):
1. **Novo helper `scripts/battle/rhythm_visuals.gd` (`class_name RhythmVisuals`):**
   - Recebe contexto (`canvas: CanvasItem`, `rect: Rect2`, `style: StringName`, `mode: String` [`"attack"` | `"defense"` | `"counter_enemy"` | `"counter_hero"`], `marks`, `point_half`, `blast_half`, `ptr_half`, `ptr_px`, `progress`, `elapsed`, `frozen_marks`).
   - Implementa os 3 estilos idênticos aos protótipos aprovados:
     - `"scribble"` (**Principal**, 10 FPS determinístico `int(floor(elapsed * 10.0))`): trilha giz/carvão com jitter suave, `BLAST` hachurado dourado proporcional à largura, `POINT` verde denso, pincel na espessura real `ptr_px` + destaque de borda quando captura zona.
     - `"duat"` (fluido contínuo **D-221**): fita linho com entalhe duplo (`swallowtail`), placas `BLAST` biseladas, cartucho `POINT` esmeralda/marfim e lâmina obelisco dupla com largura real `ptr_px`.
     - `"topographic"`: trilho plano `TRILHA`, degrau `BLAST`, platô `POINT` (invertido como trincheira côncava em `"defense"` e invertido para baixo em `"counter_enemy"`), e pinça `[ ]` aberta em `ptr_px`.
   - Desenha marcador de encontro `x_cross`, faixa de slow-mo e ponte/faísca ativa de `Clash` entre os dois trilhos no modo contra-ataque (conforme alavancas aprovadas).
2. **Atualizar `scripts/battle/rhythm_bar.gd` e `scripts/battle/compact_rhythm_bar.gd`:**
   - Suportar `blast_half`, `ptr_px`, `style_override: StringName = &""` (vazio = lê `GameSettings.rhythm_style()`).
   - Calcular `ptr_half = BattleMath.pointer_half_width(_ptr_px, _rail_pixel_width())` na avaliação de `press()`.
   - Atualizar `zone_spans()` / getters mantendo compatibilidade com `verify_playable_layout.gd` e `verify_rhythm_front.gd`.
   - Garantir `_process` redesenhando em tempo real para animar 10 FPS (`"scribble"`) e fluido (`"duat"` / `"topographic"`).
3. **Atualizar `scripts/battle/counter_rhythm_bar.gd`:**
   - Suportar `style_override`, `white_blast_half`, `red_blast_half`, `white_ptr_px`, `red_ptr_px`, `slow_mo_enabled`, `cross_mark_enabled`, `clash_gap`.
   - Implementar slow-mo tático (`0.55×` no `delta` quando `both_moving()` e `absf(w - r) <= 0.11`, se alavanca 3 aprovada).
   - Desenhar os dois trilhos + ponte de `Clash` + diamante de cruzamento `x_cross` via `RhythmVisuals`.
4. **Atualizar `scripts/battle/playable_controller.gd`:**
   - Passar `point_half`, `blast_half`, `ptr_px` em `_manual_rhythm()` (`ATTACK` e `DEFEND`) e em `_counter_exchange()`.
   - Atualizar `_counter_ai_time(red_seconds, white_seconds)` se alavanca 4 for aprovada (mantendo método overridable por testes).
   - Limite `BLAST` automático quando `_rhythm_marks.size() > 1` (`Lunge`).

---

## Fase 4 — Overlay Reutilizável de Configurações & Integração nos 3 Menus

1. **Criar `scripts/ui/settings_overlay.gd` (`class_name SettingsOverlay`, `extends Control`):**
   - Viewport base `816×624`, `z_index = 200` (ou em `CanvasLayer` próprio acima da cena, `PROCESS_MODE_ALWAYS` se pausando árvore), estética Exodus escura translúcida com borda dourada/marfim.
   - Sinal `closed(applied: bool)`.
   - Estrutura idêntica ao protótipo aprovado (`settings_rhythm_tab.html`):
     - Cabeçalho `CONFIGURAÇÕES` + abas (`Linhas de Ritmo` ativa; `Combate` / `Controles` bloqueadas/futuras ou resumo de teclas).
     - Coluna esquerda: **3 cards clicáveis/navegáveis por teclado** (`1 · Tinta & Rabisco [PRINCIPAL]`, `2 · Linho & Lâmina [DUAT]`, `3 · Perfil & Pinça [SMT]`), cada card com **miniatura animada real via `RhythmVisuals`**!
     - Coluna direita: **Arena Interativa de Teste do Jogador** rodando a `1.0s` (`BattleMath.RHYTHM_FIXED_SECONDS`) usando o próprio `RhythmVisuals` com modos `Ataque (1× / 2× Lunge)`, `Bloqueio (dentro do Battle Log simulado)` e `Contra-Ataque`, slider/ajuste de `PTR`, botão `Bater (Z)`, `Aplicar`, `Restaurar Padrão (Op. 1)` e `Voltar (Esc / X)`.
2. **Integrar nos 3 pontos de entrada:**
   - **Tela Título (`scripts/title/title_screen.gd`):**
     - Adicionar `"Options"` ao `COMMANDS` (`["New Game", "Continue", "Survival", "Options", "Shutdown"]`).
     - Ajustar `WINDOW_Y` se necessário (e atualizar `tests/verify_title_screen.gd` para o novo índice de `Shutdown` / comando `Options`).
     - Ao confirmar `"Options"`, abrir `SettingsOverlay` sobre a title screen e retomar navegação ao fechar.
   - **Menu de Pausa do Survival (`scripts/survival/survival_world.gd`):**
     - Adicionar `{"id": "settings", "label": "SETTINGS"}` ao `_pause_options()` (antes de `CONTROLS` ou logo após) e ampliar altura de `b := Rect2(208, 92, 400, 326)` no `_draw_pause()` para acomodar a 6ª opção sem aperto.
     - Tratar `"settings"` abrindo `SettingsOverlay` e bloqueando input subjacente enquanto aberto.
   - **Modo Principal (`prototypes/dungeon-crawler/dungeon_proto.gd`):**
     - Ler o script completo antes de editar; adicionar estado `pause_open` ativado por `KEY_ESCAPE` com painel simples (`RESUME`, `SETTINGS`, `RETURN TO TITLE`) que instancia `SettingsOverlay` ao escolher `SETTINGS`.

---

## Fase 5 — Testes, Auditoria Visual em Godot e Documentação

1. **Novos testes headless:**
   - `tests/verify_game_settings.gd`: padrão `"scribble"`, save/load JSON, fallback em JSON corrompido/inválido, `save_path_override`.
   - `tests/verify_rhythm_revamp.gd`: avaliação com `ptr_half > 0`, clamp de `BLAST` em `2× Lunge`, `counter_crossing_fraction`, `pointers_aligned` com gap/largura, slow-mo no `CounterRhythmBar`, desempate `SP`/`AGI` e `_counter_ai_time` (conforme alavancas aprovadas).
   - `tests/verify_settings_overlay.gd`: instanciação de `SettingsOverlay`, troca entre `"scribble"` / `"duat"` / `"topographic"`, teste interativo nos 3 modos sem erro, `Restaurar Padrão` voltando para `"scribble"`, e abertura via `TitleScreen`, `SurvivalWorld` e `DungeonProto`.
2. **Regressão completa na árvore atualizada (`HEAD`, regra D-130):**
   - Rodar `test_battle_math.gd`, `test_battle_combat.gd`, `verify_playable_layout.gd`, `verify_playable_feedback.gd`, `verify_playable_skills.gd`, `verify_timing_log.gd`, `verify_rhythm_front.gd`, `verify_new_prayers.gd`, `verify_title_screen.gd`, `verify_survival_world.gd` + os 3 novos testes.
   - Atualizar asserções legadas caso tenham sido intencionalmente alteradas pelas novas regras de Contra-Ataque (`PERFECT_INTERRUPT_GAP`, `_counter_ai_time`) ou novo comando `"Options"` em `verify_title_screen.gd`.
3. **Capturas reais em Godot (`--resolution 1632x1248`) & Apresentação ao Autor:**
   - Criar script temporário em `tools/` para capturar PNGs reais:
     1. Tela de Configurações aberta na Title Screen mostrando Opções 1, 2 e 3 + Arena de Teste,
     2. Pausa do Survival + Pausa do Modo Principal (`DungeonProto`) com `SETTINGS`,
     3. Combate real mostrando Ataque, Bloqueio (Battle Log) e Contra-Ataque nas 3 opções visuais + Clash.
   - Inspecionar todas as imagens com `read_file` e apresentá-las inline ao autor para validação visual (`AGENTS.md` #7).
4. **Documentação canônica:**
   - Atualizar `docs/COMBAT_SPEC.md` e registrar decisões em `docs/DECISIONS.md` (`D-222+`).
