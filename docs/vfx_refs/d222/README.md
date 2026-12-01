# Referência HTML Canônica — D-222 (Lote 6 Final: Suporte, Cura e Novas Ofensivas do Survival)

**Decisão:** `D-222` (`HOWL`, `PRIMAL ROAR [ZAHAV]`, remoção de `WAR CRY`, `MEND`, `UMBRAL SYPHON`, `VENOM BITE` + equivalente Animal `Peseh Metut`)  
**Especificação:** [`docs/CANON_SKILLS_D222.md`](../../CANON_SKILLS_D222.md)  
**Processo de Aceitação e Validação:** [`docs/VALIDATION_LOG_D222.md`](../../VALIDATION_LOG_D222.md)

## Arquivos Congelados e Hashes SHA-256

1. **[`batch6_skills_vfx_canon.html`](batch6_skills_vfx_canon.html)**  
   - **SHA-256:** `dc2143511352fb9b1b9bb33ee6207e60567e6178a848d42ecb5c662d73ea1a66`  
   - **Skills congeladas (5 visuais + 1 remoção):**
     - `HOWL` (`1 ACT / 4 EN / STAT / SELF`, Mazik utilizável por animais)
     - `PRIMAL ROAR` (`2 ACT / 12 EN / STAT / TEAM`, ZAHAV de `HOWL`, zero hebraico, `#ffd84a` inato)
     - `WAR CRY` (**removida**)
     - `MEND` (`1 ACT / 4 EN / HEAL / SELF`, `8 HP` flat + cleanse `BURN`/`BLEED`; cartão aliado *full-card* `256×52`)
     - `UMBRAL SYPHON` (`2 ACT / 25% max_hp + 10 EN / MAGI / 1T`, foice de 6 olhos das sombras dos pés que corta ao meio)
     - `VENOM BITE` (`1 ACT / 15 EN / STAT / ANY incl. SELF / IMEDIATO`, exige `VENOM >= 1`, `-15 PHYS`, consome `VENOM` para `+10 HP/stack`, `+2 VENOM` no usuário)
   - **Invariantes verificados:** estética Grotesca / Rabisco `D-125`/`D-137` (`drawHypnoticField` `5×5` Moiré, `drawSketchShape` `#050208` + duplo boil `12 FPS`, scanline warp, `ALLY_CARD_SCALE = 0.72`), bocas com fundo 100% preto `#000000` e dentes triangulares estilizados, zero `ctx.arc`, zero gradientes, zero `shadowBlur`, zero hebraico, `#ffd84a` restrito a `PRIMAL ROAR` / preview ZAHAV e respeito ao Battle Log (`y = 252..290`).

2. **[`peseh_metut_vfx_canon.html`](peseh_metut_vfx_canon.html)**  
   - **SHA-256:** `968e1b48de2e5d59021d961e13e6c2bfe835d0d0c3353aba59333df02fdceae7`  
   - **Skill congelada:** `Peseh Metut` (equivalente Animal de `VENOM BITE`, `1 ACT / 15 EN / STAT / ANY incl. SELF / IMEDIATO`, exige `VENOM >= 1`)  
   - **Abordagem aprovada:** **Opção 2 (*Gêmeas Wadjet*)**, estética Animal Egípcia **100% fluida (`D-221`, zero `10 FPS`)** e **100% 2D chapada (`D-140`, `rx == ry`)**: duas najas esguias simétricas (`#2c7a48`, `#b86b35`, `#78c850`, `#e6f5c8`, contorno `#0a0608`) entram pelas bordas e fecham em pinça no alvo, seguidas por 3 orbes mandala planos até o conjurador dentro de `clipOutsideLog()` e modo cartão `256×52` estritamente sob `withCardClip()`. Zero `ctx.arc`, zero gradientes, zero `shadowBlur`, zero hebraico, `#ffd84a` restrito a `zahavMode`.
