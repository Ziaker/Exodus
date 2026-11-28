# D-142 — Referência HTML canônica (Seshen · Shesasa · Metut iguep)

**Arquivo:** [`d142_animal_magics_vfx_canon.html`](d142_animal_magics_vfx_canon.html) (cópia byte a byte do protótipo v3 aprovado pelo criador em 2026-11-28).

**Estética:** Arte Egípcia Animada 100% 2D (`D-140`) — ver [`docs/ANIMAL_EGYPTIAN_VFX_STYLE.md`](../../ANIMAL_EGYPTIAN_VFX_STYLE.md) §9.
**Ficha canônica:** [`docs/CANON_SKILLS_D142.md`](../../CANON_SKILLS_D142.md) · **Log de validação:** [`docs/VALIDATION_LOG_D142.md`](../../VALIDATION_LOG_D142.md).

## Como usar
Abrir no navegador. Controles:

| Controle | Atalho | Função |
|---|---|---|
| `1 · Seshen` / `2 · Shesasa` / `3 · Metut iguep` | `1` `2` `3` | Troca a magia |
| `Alvo: Inimigos (figuras)` ↔ `Aliados (cartão 256×52)` | `T` | Modo dual obrigatório (`AGENTS.md` obrigação 13) |
| `Fase: Completa` ↔ `Fase: Só Campo` | `P` | Mostra Invocação → Campo, ou só o estado persistente compacto (Shesasa / Metut iguep) |
| `☥ Cartucho` | `C` | Liga/desliga o friso egípcio da invocação |
| `✦ ZAHAV` | `Z` | Pré-visualiza o outline dourado `#ffd84a` (exclusivo de ZAHAV) |
| `⏸` / `↻ Replay` / `Loop` / `1.0×` | `Espaço` / `R` | Reprodução |

## Invariantes verificados neste arquivo
- `ctx.arc(` = 0 (formas 100% poligonais `flatPoly`/`flatLine`)
- `createLinearGradient` / `createRadialGradient` / `shadowBlur` = 0
- Letras hebraicas = 0
- `#ffd84a` somente dentro de ramos `zahavMode`
- Efeito nos aliados sempre via `withCardClip` (recorte exato do cartão, 0 px sobre o Battle Log)
