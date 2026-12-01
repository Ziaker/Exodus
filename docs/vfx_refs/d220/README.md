# Referências HTML Canônicas — D-220 / D-221 (Lote 5 Final & Fluidez Egípcia 2D)

**Decisões:** `D-220` (`Kha Heka`, `Thunder Call`, `Soul Leech`, `Ember Ignoma [ZAHAV]`) · `D-221` (revogação global de `10 FPS` nas magias egípcias 2D → animação fluida contínua)  
**Especificação:** [`docs/CANON_SKILLS_D220.md`](../../CANON_SKILLS_D220.md)  
**Validação:** [`docs/VALIDATION_LOG_D220.md`](../../VALIDATION_LOG_D220.md)

## Arquivos Congelados e Hashes SHA-256

1. **[`kha_heka_vfx_canon.html`](kha_heka_vfx_canon.html)**  
   - **SHA-256:** `e5fefb686154c8c1930bb85ba96b46f20dfb0da7067a9eaedb8332f4fd40248e`  
   - **Skill:** `Kha Heka` (substitui `MIND DRAIN`, Animal · Egípcio 2D `D-140` + `D-221` Fluida · `2 ACT / 8 EN / MAGI / 1T`)  
   - **Abordagem aprovada:** **Opção 3 (*Esvaziamento do Ba*)**, **100% fluida** (zero `10 FPS`), 100% 2D chapada (`rx == ry`, zero profundidade/elipses de perspectiva, zero `ctx.arc`, zero gradientes, zero `shadowBlur`, zero hebraico, `#ffd84a` apenas sob `zahavMode`), modo dual **Inimigos (figuras)** × **Aliados (cartão `256×52` via `withCardClip`)** e `clipOutsideLog` (`0 px` sobre o Battle Log).

2. **[`mazik_batch5_vfx_canon.html`](mazik_batch5_vfx_canon.html)**  
   - **SHA-256:** `921cf57a4792d2a3d633f5f3bdee5c9098537b874f8e71770cfb518735b423b7`  
   - **Skills:** `Thunder Call` (`2ACT/9EN/MAGI/3T`), `Soul Leech` (`2ACT/4EN/PHYS/1T`), `Ember Ignoma [ZAHAV]` (`2ACT/15EN/MAGI/3T`, substituto de `EMBER BURST`)  
   - **Estética:** Grotesca/Mazik `D-125`/`D-137` (`drawHypnoticField` 5×5 Moiré, `drawSketchShape` `#050208` + duplo boil 12 FPS, `drawSketchFlame` canônica de Ignoma, scanline warp, `ALLY_CARD_SCALE = 0.72` no cartão aliado, zero hebraico, `#ffd84a` inato em `Ember Ignoma` e sob preview nos demais).
