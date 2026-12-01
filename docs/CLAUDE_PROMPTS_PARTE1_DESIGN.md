# Prompt — Parte 1 (design/pendências): Survival, itens 5, 6, 7, 8 e 11

Cole este prompt em uma sessão/agente separada. Ele **não** deve tocar nos itens 1, 2, 3, 4, 9 e 10 —
esses estão sendo executados na sessão principal.

---

You are working on `C:\Users\zerke\OneDrive\Área de Trabalho\Exodus` (Godot 4.7.2, branch `main`).
Read `AGENTS.md` at the project root before any work. The canonical rules are there: audit everything,
attach evidence (commands + real output + `git diff --stat`), never claim a visual is approved — only
the creator approves visuals. Never commit or push without explicit authorization.

## Context

`docs/GDD.md`, `docs/DECISIONS.md` (index; next free ID is **D-182** — D-181 was reserved in
`docs/plans/2026-11-28-fase1-D144.md`), `docs/SURVIVAL_MODE.md`, `docs/plans/2026-11-28-survival-aleatoriedade-D143.md`.
The Survival run state is in `scripts/survival/survival_state.gd`; the overworld is
`scripts/survival/survival_world.gd`; allies in `scripts/survival/survival_allies.gd`; props/waystones
in `scripts/survival/survival_props.gd`; relics in `scripts/survival/survival_relics.gd`; battle target
selection in `scripts/battle/playable_controller.gd` (`target_units()`, `_wait_target()`,
`submit_skill()` around line 1882).

The creator sent 11 issues with screenshots. **Your scope is only items 5, 6, 7, 8 and 11.**
Do not edit items 1, 2, 3, 4, 9 or 10 — another session is doing those.

## Items in your scope

**5 — Waystones.** `survival_props.gd` (`layout_props`, lines ~161–220) places 5 waystones in stratum 1
(Saturnine Necropolis) and 2 in generated labyrinths; **none is inside the sanctuary**. The creator said
the positioning is bad and a waystone must ALWAYS exist in the sanctuary. The exact new positions are
still a decision (recommendation: sanctuary + keep the current ones). Ask/await the creator before
choosing positions if not explicitly approved.

**6 — HIRE.** `SurvivalAllies.hire_stock(seed, stratum)` (lines 231–242) offers 2 demons of the CURRENT
stratum; `survival_world.gd` `hire_rows()` (2453–2464) shows only stats, no spells/prayers; reserve
members are still purchasable. The creator wants: show the spells/prayers each candidate knows, never
offer someone already recruited/in reserve/hired, and change the stock to "random initial characters
to help the adventure" rather than allies the player already met. The pool definition is a decision
(recommendation: 2 random tier-1 demons, fixed per run, bought once). Await approval before choosing.

**7 — Teleport transition.** `survival_world.gd` `confirm_waystone()` (3288–3299) just changes the cell.
The creator wants a transition. Visual design needs the creator's approval — present a capture, do not
declare it approved.

**8 — Status skills on allies.** `playable_controller.gd` `submit_skill()` (1882–1891) only opens ally
target selection for `kind == "heal"` with `fx.ally`, or `kind == "buff"` with `fx.ally_only`. STAT
skills (`Weaken`, `Weakenen`, `Mark of Sun`, etc.) have no ally choice. The creator insists those
status attacks must be castable on allies and asks "CADÊ AS ESCOLHAS?". Which skills qualify is a
decision (recommendation: every negative-effect STAT skill, with a side choice in the menu). Await
approval before changing the rule.

**11 — Relic fusion (PLAN ONLY).** There are 23 relics with 1 slot per unit, so the player accumulates
many and uses few. The creator wants a fusion mechanic planned. Write a design proposal only — no
code. Cover: which relics can fuse, cost, slot result, whether covenants survive, save migration,
and UI. Present concrete alternatives with consequences and a recommendation; no choice becomes a rule
without the creator's explicit yes.

## Delivery

For items 5/6/8: first present the decisions needed, with concrete options, consequences and a
recommendation, then wait for the creator. For item 7: implement only after the creator picks the
transition; capture and await visual judgment. For item 11: deliver the written plan and stop.

Reserve decision IDs in `docs/DECISIONS.md` before recording anything. Run the relevant headless tests
(`Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path . -s res://tests/verify_*.gd`)
on the CURRENT `main` HEAD and cite it. Note: `verify_necropole.gd` and `verify_absorb_result.gd` have
pre-existing/environmental failures unrelated to this work.
