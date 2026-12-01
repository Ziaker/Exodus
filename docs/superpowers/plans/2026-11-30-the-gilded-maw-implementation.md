# The Gilded Maw Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the generated third Survival stratum with a deterministic authored 50-room version of The Gilded Maw, carrying its approved visual identity and dungeon-specific economy rules without changing the previous dungeons.

**Architecture:** The existing `authored_second` run flag remains the compatibility switch for authored Survival content: on modern runs it selects the existing authored second stratum and the new authored third stratum, while legacy saves retain generated maps. A focused map resource and adapter expose the third-stratum grid, room graph, zones, entrance and arena. A focused visual node reskins only the third stratum, and a focused rules module owns every Avarice-only numeric rule.

**Tech Stack:** Godot 4.7 GDScript, JSON resources (`.tres`), procedural Python asset generation, GL Compatibility renderer, headless Godot tests.

**Spec:** `docs/plans/2026-11-30-the-gilded-maw-topologia.md`

## Global Constraints

- Five zones, 10 explorable rooms per zone, 50 rooms total.
- Each zone contains six spine rooms and two two-room side circuits; every circuit returns to the spine.
- Room footprint is 5×5 tiles, matching the authored second stratum and D-186 object-clearance rules.
- The main route must never require Macca, a password or an optional key.
- Dungeon-specific common-chest mimic chance is exactly 25%; all other strata retain their current rule.
- Visual assets and individual landmark meshes remain below 3,000 vertices.
- Do not alter the Saturnine Necropolis, Sanctuary of the Other, campaign, global combat rules or global mimic chance.
- Do not commit or push without explicit authorization.

## Review Focus

- Legacy saves with `authored_second == false` must continue using the generated third stratum.
- The authored map must remain connected when both stair props occupy floor cells.
- Every zone must contain exactly six spine rooms and four lateral rooms forming two loops.
- Save validation must accept every authored third-stratum floor cell and reject walls/out-of-range cells.
- Visual installation must fail safely without preventing exploration when a background asset is unavailable.

---

### Task 1: Authored map generator and graph contract

**Files:**
- Create: `tools/generate_gilded_maw_map.py`
- Create: `assets/generated/survival/the_gilded_maw/map.tres`
- Create: `assets/generated/survival/the_gilded_maw/planta_top_down.png`
- Create: `scripts/survival/the_gilded_maw_map.gd`
- Test: `tests/verify_survival_gilded_maw.gd`

**Interfaces:**
- Produces: `GildedMawMap.rows() -> Array[String]`, `entrance() -> Vector2i`, `arena() -> Vector2i`, `rooms() -> Dictionary`, `zone_of(Vector2i) -> String`, `zone_anchors() -> Array[Dictionary]`, `edge_is_open(Vector2i, Vector2i) -> bool`.

- [x] Write the failing map-contract test for 41×197 rows, 50 unique 5×5 rooms, five zones, 30 spine rooms, 20 lateral rooms, two loops per zone and full BFS reachability.
- [x] Run the test and verify the missing map adapter/resource failure.
- [x] Generate the deterministic resource and top-down preview from the approved alternating-mirror room graph.
- [x] Implement the map adapter with defensive copies and pure zone lookup.
- [x] Run the contract test and inspect the generated top-down preview.

### Task 2: Third-stratum integration and save compatibility

**Files:**
- Modify: `scripts/survival/survival_strata.gd`
- Modify: `scripts/survival/survival_rooms.gd`
- Modify: `scripts/survival/survival_props.gd`
- Test: `tests/verify_survival_gilded_maw.gd`

**Interfaces:**
- Consumes: map adapter from Task 1.
- Produces: authored `maze`, `entrance`, `edge_is_open`, fixed arena warden placement and five authored waystone anchors when `stratum == 3 && authored_second`.

- [x] Extend the failing test to compare modern and legacy third-stratum selection, arena placement, five zone waystones and D-186 room placement.
- [x] Route only modern stratum 3 through `GildedMawMap`; preserve legacy generation.
- [x] Mark modern stratum 3 as a room-based authored map and use its five zone anchors.
- [x] Run the test over 200 seeds, including stair removal and save round-trips.

### Task 3: Dungeon-specific economy rules

**Files:**
- Create: `scripts/survival/the_gilded_maw/rules.gd`
- Modify: `scripts/survival/survival_fortune.gd`
- Modify: `scripts/survival/survival_strata.gd`
- Modify: `scripts/survival/survival_battle.gd`
- Test: `tests/verify_survival_gilded_maw.gd`

**Interfaces:**
- Produces: `mimic_chance(stratum, authored) -> float`, `greed_bonus(macca) -> float`, `role(seed, instance_id) -> String`, `theft_amount(macca) -> int`.

- [x] Add failing tests for 25% deterministic D3 mimics and unchanged global 35% behavior.
- [x] Add failing boundary tests for Greed Scaling bands `0–99=0%`, `100–249=10%`, `250–499=20%`, `500+=30%`, capped at 30% on ATK/MAK/DEF/MEF only.
- [x] Add failing theft tests for 10% of current Macca, minimum 5 when money exists, maximum 40, never negative; recovery on defeat; permanent loss on escape after the third thief turn.
- [x] Implement all numeric rules in the isolated module and connect only modern authored stratum 3.
- [x] Run deterministic probability, recovery and escape tests.

### Task 4: First-person visual identity

**Files:**
- Create: `scripts/survival/the_gilded_maw/visual.gd`
- Create: `scripts/survival/the_gilded_maw/gilded_wall.gdshader`
- Create: `scripts/survival/the_gilded_maw/gilded_floor.gdshader`
- Modify: `scripts/survival/survival_world.gd`
- Test: `tests/verify_survival_gilded_maw.gd`

**Interfaces:**
- Produces: `install(world: Node3D, camera: Camera3D, parallax: Control, cell: Vector2i) -> bool` and `advance(cell: Vector2i, delta: float) -> void`.

- [x] Add a failing scene test that modern D3 installs the visual node, legacy D3 does not, and missing optional background textures do not break movement.
- [x] Replace only D3 wall/floor materials with aged black-gold shaders and install localized low-poly room landmarks.
- [x] Cycle the four approved Blender POV renders by zone as filtered distant backdrops without affecting HUD sprites.
- [x] Add zone title/transition notices and update the visual as the player crosses zone bands.
- [x] Run the scene test and capture representative first-person frames.

### Task 5: Audit, regression and documentation

**Files:**
- Modify: `assets/generated/ambiente-e-interacoes/the_gilded_maw/LEIA-ME.md`
- Modify: `docs/SURVIVAL_MODE.md`
- Modify: `docs/DECISIONS.md`
- Test: `tests/verify_survival_gilded_maw.gd`

**Interfaces:**
- Consumes: all prior tasks.

- [x] Run parse checks and the dedicated D3 test on the current main checkout.
- [x] Run existing strata, fortune, room, world and save regression tests.
- [x] Inspect top-down and first-person captures for missing rooms, blocked paths, clipped landmarks, modern-looking materials and visual repetition.
- [x] Correct every reproducible defect and rerun the affected checks.
- [x] Document exact files, commands, outputs, limitations and a concrete critical flaw; do not claim visual approval for the creator.
