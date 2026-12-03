# SDD ledger — plan: docs/superpowers/plans/2026-11-30-the-gilded-maw-implementation.md

Setup ruling: the bundled Bash workspace helper cannot execute on this Windows host (access denied / unavailable Bash runtime), so the plan-scoped ignored workspace was created directly at the helper's documented path.

Pre-flight: Task 1 map adapter feeds Tasks 2 and 4; signatures match. Task 2 authored-map switch feeds Tasks 3 and 4; both consume `stratum == 3 && authored_second`. Task 3 rules remain isolated from global fortune behavior. Task 4 visual node consumes map zones without mutating topology. Task 5 consumes all prior outputs.

Ruling: `authored_second` remains the compatibility switch for the complete authored Survival route — adding a third save flag would invalidate or fork existing modern runs; the cost if wrong is that a modern run cannot independently select generated D3 while retaining authored D2.

Ruling: approved room footprint is 5×5 and the authored grid is 41×197 with alternating mirrored zone graphs — this matches the existing authored-room clearance contract; the cost if wrong is a dungeon whose traversal length or room scale needs later artistic revision.

Task 1: complete (no commit by creator instruction; test `Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path . -s res://tests/verify_survival_gilded_maw.gd` → `rooms=50 floor=1585 failures=0`; top-down preview inspected).

Task 2: complete (same dedicated test → modern authored D3 selected, legacy generated D3 preserved, fixed arena, room placement and five waystones all green).

Ruling: Greed Scaling uses four explicit Macca bands (0–99: 0%, 100–249: 10%, 250–499: 20%, 500+: 30%) and affects only ATK/MAK/DEF/MEF. Thieves take 10% of the current balance (minimum 5 when possible, maximum 40), return the accumulated amount if defeated, and escape with it after their third completed turn. The cost if wrong is economic pacing that needs author tuning, but all values are isolated in `the_gilded_maw/rules.gd`.

Task 3: complete (dedicated test → `rooms=50 floor=1585 failures=0`; battle regression → `SURVIVAL BATTLE CHECKS PASSED: 36 FAILED: 0`; authored D3 Mimic rate, Greed bands, stat scope, theft bounds, deterministic roles, recovery and third-turn escape wired).

Task 4: complete (real `SurvivalWorld` scene installs the modern D3 visual and leaves legacy D3 neutral; five Godot captures rendered with the overworld filter; first audit found an unreadably black floor, corrected and recaptured; Blender vertex audit A/B/C/D = 2632/2985/2916/2994).

Task 5: complete without commit (dedicated map/world/battle checks green; regressions: strata 17052/0, Fortune 237504/0, D149 rooms 416288/0, world 78/0, Sanctuary 200 seeds/0, run 116/0, battle 36/0; decisions rows 149 with zero duplicate IDs; `git diff --check` clean apart from line-ending warnings). Critical visual flaw retained for the creator: zones IV and V share the same approved D backdrop, making their distant silhouettes visibly repetitive; Ophaniel, golden locks/password/payment interactions and progressive Midas transformation remain explicit omissions.
