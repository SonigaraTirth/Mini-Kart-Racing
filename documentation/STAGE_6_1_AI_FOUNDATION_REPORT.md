# Mini Kart Racing — Stage 6.1: AI Kart Foundation & Project Inspection Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Mobile (`renderer/rendering_method="mobile"`)  
**Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Existing Architecture Findings

- **Player Kart (`KartController`, `CharacterBody3D`):** Uses `-Z` local forward, `move_and_slide()`, `floor_snap_length = 0.35`, `floor_max_angle = 50°`, gravity `24.0`, and strict Input Map reads (`accelerate`, `reverse`, `steer_left`, `steer_right`, `brake`, `reset_kart`). Locked cleanly via `controls_enabled = false` during countdown and finish.
- **Reusable Kart Visuals (`scenes/kart/kart_visual.tscn`):** Pure `Node3D` (`Visuals`) shared by player kart, Main Menu, and Garage. Ready to reuse for AI karts with zero model duplication. `GameData.apply_kart_color()` recolors `Visuals/Body/*` cleanly on any kart instance.
- **Checkpoints & Finish Line (`checkpoint.gd`, `finish_line.gd`):** Both filter strictly for `if body is KartController:`. An independent `AIKartController` (not inheriting `KartController`) automatically **cannot** corrupt player checkpoint or lap counting.
- **Race Manager & Game Modes (`race_manager.gd`, `game.gd`, `game_data.gd`):**
  - `QUICK_RACE`: 3-lap race with countdown & stats (target mode for AI opponents in Stage 6.2).
  - `TIME_TRIAL`: 3-lap solo timed run recording `best_time_trial` (stays solo).
  - `OFFLINE_PRACTICE`: free driving without countdown or lap end (stays solo).

---

## 2. Track Navigation Strategy (Beach Paradise)

- **Existing geometry:** `BeachParadiseTrack._samples` already holds **`140` exact closed Catmull-Rom centerline points** (`10` control points × `14` segments) with matching forward `_tangents`. Road width is `14.0m` (`±7.0m`), rumble curbs `0.9m`, barriers at `±9.5m` (`19.0m` clearance).
- **Recommendation — Dedicated Spline Waypoints (NOT sparse checkpoints):**
  - Reusing the 6 sparse checkpoints would cause AI karts to cut across the tight S-curve and south hairpin straight into the roadside barriers.
  - Added `get_ai_waypoints(stride: int = 4)` and `get_ai_waypoint_tangents(stride: int = 4)` directly on `BeachParadiseTrack`, exposing **`35` exact evenly spaced centerline waypoints** guaranteed to lie on the road surface.

---

## 3. AI Architecture Design

- **`AIKartController` (`scripts/ai/ai_kart_controller.gd`, extends `CharacterBody3D`):**
  - Completely independent from `KartController`, keyboard input, and Android touch controls.
  - Reuses the exact same physics environment, gravity, floor snap, barrier collision retention, and wheel visual animation.
  - **Built-in capabilities:**
    - `enum Difficulty { EASY, MEDIUM, HARD }` (`0.72x`, `0.88x`, `1.00x` speed multipliers).
    - Smooth steering toward the next closed-loop waypoint (plus optional `@export var lane_offset: float` ready for staggered starts and future overtaking).
    - Corner speed moderation based on signed heading error (handles S-curve and hairpin smoothly).
    - Stuck detection + automatic reverse-and-pivot recovery if blocked by a barrier.
    - `controls_enabled` lock ready for race countdown & finish.
    - `current_waypoint_index` & `completed_waypoints` tracked for future live race rankings.
- **`scenes/kart/ai_kart.tscn`:**
  - Reusable `CharacterBody3D` scene with matching `BoxShape3D` (`1.65 × 1.1 × 2.5`) and instanced `kart_visual.tscn` (`Visuals`).
  - **Not spawned in `game.tscn` yet** — production Quick Race stays untouched until Stage 6.2 approval.

---

## 4. Files Created & Modified

### Created
- `mini-kart-racing/scripts/ai/ai_kart_controller.gd`
- `mini-kart-racing/scenes/kart/ai_kart.tscn`
- `documentation/STAGE_6_1_AI_FOUNDATION_REPORT.md` *(this report)*

### Modified
- `mini-kart-racing/scripts/track/beach_paradise_builder.gd` — Added read-only helpers `get_ai_waypoints(stride = 4)` and `get_ai_waypoint_tangents(stride = 4)`.

*(Zero changes to `kart_controller.gd`, `kart.tscn`, `race_manager.gd`, `game.tscn`, `game.gd`, menus, garage, profile, settings, or Stage 4 touch controls.)*

---

## 5. Automated Test Results (`70 passed, 0 failed`)

1. **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`). Registered `AIKartController` and `BeachParadiseTrack` with zero errors.
2. **Stage 6.1 AI Foundation Test (`stage6_1_ai_foundation_test.gd`):** **13 passed, 0 failed** (exit code `0`):
   - **PASS:** `ai_kart.tscn` loads standalone.
   - **PASS:** `BeachParadiseTrack` exposes `35` waypoints and `35` matching tangents (`stride=4`).
   - **PASS:** `AIKart` is `CharacterBody3D` and **not** `KartController`; grounds cleanly on the road.
   - **PASS:** `GameData.apply_kart_color()` recolors `AIKart` cleanly.
   - **PASS:** Difficulty multipliers ordered `EASY (0.72) < MEDIUM (0.88) < HARD (1.00)`.
   - **PASS:** Stays stationary when `controls_enabled = false`.
   - **PASS:** Drives forward autonomously when enabled (`moved=46.31m`, `wp=3`, `completed=2` in ~3 seconds).
   - **PASS:** Does **not** trigger player `Checkpoint` or `FinishLine` events.
   - **PASS:** Stuck recovery activates `is_recovering = true`.
   - **PASS:** Production `game.tscn` contains `0` AI karts.
3. **Stage 5 Full Audit (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (exit code `0`).
4. **Stage 4 Touch Regression (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).

---

## 6. Known Limitations & Next Step

- **Not yet in Quick Race:** AI spawning, staggered starting grid positions, and full 3-lap AI circuit validation are intentionally deferred to **Stage 6.2**.
- **No overtaking/avoidance yet:** Ray-based kart avoidance and lateral lane switching are prepared via `lane_offset` and deferred to a later Stage 6 sub-task.
- **No live race rankings HUD yet:** `current_waypoint_index` and `completed_waypoints` are tracked and ready for a future ranking/position system.
- **Physical Android testing:** Not yet performed for Stage 6.1.

### Recommended Next Step — Stage 6.2
Spawn **3 AI opponents** (with distinct toy colors, staggered starting grid positions, and chosen difficulty) **only inside Quick Race**, lock them during `3-2-1-GO!`, reset them cleanly on `Restart Race` / `R`, verify a full 3-lap autonomous circuit run on Beach Paradise, and keep Time Trial and Offline Practice strictly solo.
