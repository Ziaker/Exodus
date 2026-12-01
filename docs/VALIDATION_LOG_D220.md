# Registro de Validação Visual e Mecânica — D-220 / D-221 (Lote 5 Final & Fluidez Egípcia 2D)

**Decisões:** `D-220` (Kha Heka, Thunder Call, Soul Leech, Ember Ignoma) · `D-221` (Revogação global dos 10 FPS em magias egípcias 2D → animação fluida)  
**Status:** **4/4 visuais aprovados pelo criador (2026-12-01)** · Especificação fechada em [`docs/CANON_SKILLS_D220.md`](CANON_SKILLS_D220.md) · **Implementação Godot pendente**

---

## Histórico das Rodadas

1. **Rodada 1 — `batch5_magics_vfx_v1.html` (rejeitada):**
   - Falhou ao substituir a gramática `D-125` (rabisco em boil + Moiré `5×5`) e apresentou versão inicial crua de `Kha Heka`.
   - Decisão do criador: *"TODOS PÉSSIMOS, leia os documentos e refaça eles do zero"*.
2. **Rodada 2 — `batch5_magics_vfx_v2.html` (`3/4 aprovadas`):**
   - Portou fielmente `drawHypnoticField` (`5×5` Moiré sinusoidal), `drawSketchShape` (preenchimento `#050208` + duplo contorno `12 FPS`), `drawSketchFlame` (chama de 11 vértices de Ignoma), scanline warp e `ALLY_CARD_SCALE = 0.72`.
   - **Aprovadas pelo criador:** **`Thunder Call`**, **`Soul Leech`** e **`Ember Ignoma [ZAHAV]`** (*"Quanto aos outros 3 estão ok e podem ser implementados"*).
   - **Rejeitada:** `Kha Heka` por usar anel em perspectiva 3D nos pés (*"NÃO DEVIA NEM TER PROFUNDIDADE É PRA TUDO SER 2D, COMPLETAMENTE 2D, UNIDIMENSIONAL"*).
3. **Rodada 3 — `kha_heka_3options_v1.html` (rejeitada):**
   - Testou 3 abordagens com motivos egípcios externos (Escaravelho, Braços do Ka, Wadjet + Íbis) e duração de `2.95 s` a `10 FPS`.
   - Rejeitada pelo criador por ritmo excessivamente lento e desvio da clareza do briefing (*"todos pessimos, alem disso pq sao tao lentos"*).
4. **Rodada 4 — `kha_heka_3options_v2.html` (`Opção 3 aprovada` + feedback de cadência):**
   - Foco direto no briefing (**esfera azul 100% 2D chapada nos pés do alvo puxando energia azul até o usuário**, sem elipse `rx != ry`), duração ágil de **`1.55 s`** (impacto em `0.62 s`, voo rápido `0.66–1.14 s` com `clipOutsideLog` garantindo `0 px` sobre o Battle Log):
     - Opção 1: *Fitas de Heka*
     - Opção 2: *Espiral do Nilo 𓈖*
     - **Opção 3: *Esvaziamento do Ba*** (ecos da silhueta descascando + gotas poligonais → rajada tripla de orbes mandala até o usuário)
   - **Aprovação do criador (2026-12-01):** escolheu **Opção 3** e determinou remoção permanente da trava em `10 FPS` (**`D-221`** — *"versao fluida, nao de 10fps, abra mao de todas ideias de 10fps, nem sei pq isso e considerado"*).

---

## Referências Canônicas Congeladas (`docs/vfx_refs/d220/`)

- [`docs/vfx_refs/d220/kha_heka_vfx_canon.html`](vfx_refs/d220/kha_heka_vfx_canon.html) — somente Opção 3 (*Esvaziamento do Ba*), **100% fluida** (`D-221`), 100% 2D chapada (`rx == ry`, zero `ctx.arc`, zero gradientes, zero `shadowBlur`, zero hebraico, `#ffd84a` apenas sob `zahavMode`), modo dual Inimigos × Cartão `256×52` (`withCardClip` + `clipOutsideLog`).
- [`docs/vfx_refs/d220/mazik_batch5_vfx_canon.html`](vfx_refs/d220/mazik_batch5_vfx_canon.html) — `Thunder Call`, `Soul Leech`, `Ember Ignoma [ZAHAV]` preservadas 1:1 da `v2` aprovada (com remoção da antiga aba de `Kha Heka`).
