# Log de Validação — D-142 (Seshen · Shesasa · Metut iguep)

**Data:** 2026-11-28 · **Validação visual:** exclusiva do criador (`AGENTS.md` obrigação 7)
**Ficha canônica:** [`docs/CANON_SKILLS_D142.md`](CANON_SKILLS_D142.md) · **HTML aprovado:** [`docs/vfx_refs/d142/`](vfx_refs/d142/)

Este documento registra **como o criador validou cada efeito**, o que foi rejeitado e por quê, e as **regras** que saíram dessa validação. Serve de modelo para os próximos lotes de magias animais.

---

## 1. Processo de validação (passo a passo)

| Etapa | Quem | O que acontece |
|---|---|---|
| 1. Especificação | Criador | Define nome egípcio, ficha (`ACT/EN/tipo/alvos`), texto da magia e a fantasia visual. Pode anexar fotos de referência (ex.: 3 fotos da Lótus Azul). |
| 2. Protótipo | Agente | Constrói um HTML interativo usando o motor e a paleta da `D-140`, com **seletor obrigatório Inimigos ↔ Aliados (cartão 256×52)**, toggles `Cartucho` e `ZAHAV`. |
| 3. Auditoria automática | Agente | Antes de mostrar: `node --check` no JS; contagem zero de gradientes, `shadowBlur`, letras hebraicas e `ctx.arc`; `#ffd84a` só em ramo ZAHAV; efeito do aliado sempre recortado no cartão. |
| 4. Revisão visual | Criador | Assiste em **ambos** os modos e responde por magia: aprovado / ajuste / rejeitado, com o motivo. |
| 5. Iteração | Agente | Corrige **só o que foi apontado**; magias já aprovadas ficam congeladas (copiadas sem mudança). Repete 3–4. |
| 6. Aprovação final | Criador | Aprova o conjunto. |
| 7. Registro | Agente | Copia o HTML aprovado para `docs/vfx_refs/<id>/`, escreve ficha canônica, este log e a entrada em `docs/DECISIONS.md`; commit + push (`D-120`). |

---

## 2. Histórico das rodadas

### Rodada 1 — protótipo v1
- **Entregue:** Seshen (lótus girando nos pés), Shesasa (lago de fogo + mãos), Metut iguep (nuvem em polígono pontudo).
- **Veredito do criador:** *"1 e 2 estão perfeitos — metut iguep está péssimo por n parecer nuvens."*
- **Resultado:** Seshen ✓ e Shesasa ✓ congelados. Metut iguep rejeitado: **a forma não era lida como nuvem**.

### Rodada 2 — protótipo v2
- **Mudança:** Metut iguep refeito com nuvens redondas (lóbulos de círculo fundidos).
- **Veredito do criador (duas mensagens):**
  1. *"as nuvens estão mt grandes pra algo que fica por mt tempo na tela, o mesmo caso pra shesasa que tbm é mt grande pra algo que fica mt tempo, só na invocação poderia ser do tamanho que é agora."*
  2. *"inclusive vc está se distanciando da estética egipcia."*
- **Resultado:** rejeitado por **dois motivos**: (a) tamanho grande em efeito persistente — vale também para Shesasa, que estava aprovada; (b) a nuvem redonda saiu da estética egípcia e virou desenho animado.

### Rodada 3 — protótipo v3 (aprovado)
- **Mudanças:**
  - Metut iguep virou **nuvem de mural egípcio 100% poligonal** (base reta, cúpulas chanfradas, friso, volutas angulares, chuva em zigue-zague). `ctx.arc` removido do arquivo inteiro.
  - Shesasa e Metut iguep ganharam **duas fases**: invocação no tamanho grande → estado em campo compacto (inimigos e cartões), sem cobrir nome/ACT/HP/EN.
  - Botão `Fase: Completa / Só Campo` para revisar o estado persistente isolado.
  - Seshen sem mudança.
- **Bug achado na auditoria e corrigido antes da entrega:** o selo `INVOCAÇÃO · GRANDE` usava `#ffd84a` com ZAHAV desligado → trocado por `#d4c198`.
- **Veredito do criador:** *"aprovo."*

---

## 3. Regras que saíram desta validação

Valem para **todas** as próximas magias animais (`D-140`), até decisão contrária do criador:

1. **Efeito persistente é pequeno; só a invocação é grande.** Toda magia que deixa algo em campo por mais de uma ação (zona, nuvem, armadilha, aura) tem duas fases: **invocação** (pode ocupar o mural/cartão inteiro) e **em campo** (compacto, sem tapar sprite inimigo nem dados do cartão: nome, ACT, HP, EN/PP).
2. **Nada de formas arredondadas de desenho animado.** Elementos naturais (nuvem, fumaça, água) são desenhados como **mural egípcio**: polígonos chapados, base de registro reta, chanfros, frisos e contorno de tinta `#0a0608`. No protótipo, `ctx.arc` é proibido para formas de efeito.
3. **O elemento precisa ser reconhecível à primeira vista.** Estilizar não pode apagar o que a coisa é (a v1 da nuvem falhou nisso).
4. **Aprovado fica congelado.** Ao iterar uma magia, as já aprovadas são copiadas sem mudança — exceto quando o criador estende uma crítica a elas (como aconteceu com Shesasa na rodada 2).
5. **O protótipo precisa permitir revisar o estado persistente sozinho** (controle de fase), além do seletor Inimigos ↔ Cartão.
6. **Auditoria automática antes de mostrar** (etapa 3 da tabela) — o agente não apresenta protótipo que falhe nela.

---

## 4. Evidência técnica da versão aprovada (v3)

Comando (Python + Node) sobre o HTML aprovado, executado em 2026-11-28 com `HEAD = cf3efb3b125d9090fb1a0c6f27b69595ce9fed6a`:

```
node --check rc: 0
forbidden ctx.arc(: 0
forbidden createLinearGradient: 0
forbidden createRadialGradient: 0
forbidden shadowBlur: 0
forbidden h-screen / min-h-screen / 100vh / :root: 0
hebrew chars: 0
ffd84a count: 12  (todas dentro de ramos zahavMode)
withCardClip( = 4 · drawEgyptianCloud( >= 6 · drawZigzagRain( presente
VERIFIED_V3_OK lines: 1512
```

## 5. Pendências
- Implementação Godot + capturas reais nos dois modos (precisam de nova aprovação visual do criador). *(Mecânica 100% fechada em 2026-12-01 — ver [`CANON_SKILLS_D142.md` §4](CANON_SKILLS_D142.md#4-decisões-mecânicas-fechadas-2026-12-01).)*
