# Mini Kart Racing — Stage 3: First Complete Racing Track, Checkpoints & Lap System Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** GDScript (typed)  
**Renderer:** Mobile (`renderer/rendering_method="mobile"`)  
**3D Physics:** Jolt Physics  
**Active Project:** `mini-kart-racing/project.godot`

---

## 1. Files Created

| File | Purpose |
| :--- | :--- |
| `mini-kart-racing/scenes/props/palm_tree.tscn` | Reusable tropical palm tree prop built with lightweight primitive meshes (curved trunk, 5 fronds, coconuts). |
| `mini-kart-racing/scripts/track/checkpoint.gd` | Reusable `Checkpoint` (`Area3D`) trigger emitting `checkpoint_entered(index, body)` only for `KartController`. |
| `mini-kart-racing/scripts/track/finish_line.gd` | Reusable `FinishLine` (`Area3D`) trigger emitting `finish_line_crossed(body)` only for `KartController`. |
| `mini-kart-racing/scripts/track/beach_paradise_builder.gd` | Procedural closed-circuit `BeachParadiseTrack` builder (spline road, curbs, dashes, collision mesh, barriers, palm decorations, starting grid, 6 checkpoints, finish line & gantry, spawn marker). |
| `mini-kart-racing/scenes/tracks/beach_paradise.tscn` | Beach Paradise track scene with organized child nodes (`Environment`, `Road`, `RoadCollision`, `Barriers`, `Decorations`, `StartingGrid`, `Checkpoints`, `FinishLine`, `SpawnPoints`). |
| `mini-kart-racing/scripts/race/race_manager.gd` | Reusable `RaceManager` node handling `3-2-1-GO!` countdown, sequential checkpoint validation, 3-lap counting, race timer, finish state, and full restarts via signals. |
| `mini-kart-racing/scripts/ui/race_hud.gd` | Signal-driven HUD controller displaying lap, checkpoint progress, timer, race state, countdown, and finish results panel. |
| `mini-kart-racing/scenes/ui/race_hud.tscn` | Clean, mobile-friendly arcade HUD (`CanvasLayer`) with finish panel and **Restart Race** button. |
| `mini-kart-racing/scripts/game/game.gd` | Lightweight gameplay coordinator wiring `BeachParadise`, `Kart`, `ChaseCamera`, `RaceManager`, and `RaceHUD`. |
| `documentation/STAGE_3_RACING_TRACK_REPORT.md` | This report. |

## 2. Files Modified

| File | Change |
| :--- | :--- |
| `mini-kart-racing/scripts/kart/kart_controller.gd` | Minimal safe addition: `@export var controls_enabled: bool = true` (locks movement/reset during countdown and after finish while keeping gravity active) and `set_spawn_transform(spawn_transform)`. All Stage 2 driving physics remain intact. |
| `mini-kart-racing/scenes/game/game.tscn` | Switched active track from `test_arena.tscn` to `beach_paradise.tscn`, added `RaceManager`, `RaceHUD`, and `game.gd`. |

*(Stage 2 `test_arena.tscn`, `kart.tscn`, and `chase_camera.gd` were preserved untouched.)*

---

## 3. Track Scene Hierarchy (`beach_paradise.tscn`)

```text
BeachParadise (Node3D, script: beach_paradise_builder.gd)
├── Environment (WorldEnvironment, DirectionalLight3D, Ocean, SandIsland, GrassInfield)
├── Road (generated: RoadSurface, Curbs, CenterDashes)
├── RoadCollision (StaticBody3D: SafetyIslandFloor + generated RoadSurfaceCollision trimesh)
├── Barriers (generated: alternating coral/white StaticBody3D barrier segments)
├── Decorations (generated: instanced palm_tree.tscn props outside barriers)
├── StartingGrid (generated: StartSlot1 marker pad)
├── Checkpoints (generated: Checkpoint_00 .. Checkpoint_05 Area3D gates with beacons)
├── FinishLine (generated: FinishLineTrigger Area3D, CheckeredStrip, StartFinishArch)
└── SpawnPoints (generated: PlayerSpawn Marker3D)
```

---

## 4. Track Design Description

- **Theme:** Beach Paradise — turquoise ocean surrounding a golden sand island, lush grass infield, sunny sky, and warm directional shadows.
- **Circuit Geometry:** Closed 10-point Catmull-Rom spline (`140` smooth samples, `14m` wide road, `0.9m` alternating red/white rumble curbs, yellow center dashes).
- **Flow:** Wide start/finish straight → sweeping right turn → north beach straight → right bend → challenging tight left-right S-curve complex → south hairpin → final curve returning to the checkered start/finish gantry.
- **Safety & Collision:** Exact trimesh road collision (`backface_collision = true`) paired with a flat island safety floor below (`y = -0.03`) and continuous alternating coral/white roadside barriers placed at `±9.5m` from the centerline.
- **Optimization:** Mobile-friendly vertex counts, shared procedural `StandardMaterial3D` instances, and reusable `palm_tree.tscn` props.

---

## 5. Checkpoint & Lap System

- **Sequential Checkpoints (`Checkpoint`):**
  - 6 unique `Area3D` gates (`checkpoint_index` `0` through `5`) placed evenly along the circuit.
  - Each gate spans the road width plus shoulder (`18m × 4.5m × 2.6m`) with yellow side pylons and a translucent cyan overhead bar.
  - `RaceManager` ignores triggers during `COUNTDOWN`/`FINISHED`, rejects any `index != next_checkpoint_index` (no skipping), and advances `next_checkpoint_index` only once per gate (no double-counting).
- **3-Lap Race (`RaceManager`):**
  - Starts at `current_lap = 1` with `@export var total_laps: int = 3`.
  - Finish-line crossings are rejected unless `next_checkpoint_index >= total_checkpoints`.
  - Valid crossing increments `current_lap`, resets `next_checkpoint_index = 0`, and updates the state label (`FINAL LAP` on lap 3).
  - Completing lap 3 transitions to `FINISHED`, stops the timer, locks kart controls, and emits `race_finished`. Subsequent crossings cannot increment the lap.
- **Reset Safety (`R`):** Resetting the kart restores position/orientation and zeroes speed without touching `next_checkpoint_index`, `current_lap`, or `race_time`, so resets can never skip checkpoints or create false laps.

---

## 6. Countdown, Timing & Restart Logic

- **Countdown:** Runs once per race (`3` → `2` → `1` → `GO!`) using `@export var countdown_seconds: float = 3.0` and `go_display_duration: float = 0.85`.
- **Input Lock:** `kart.controls_enabled = false` during `COUNTDOWN` and `FINISHED`, preventing movement and manual reset while keeping gravity/floor snap active.
- **Timer:** Starts as soon as `GO!` appears and freezes the moment the race finishes.
- **Restart Race Button:** Calls `RaceManager.restart_race()`, which resets `current_lap = 1`, `next_checkpoint_index = 0`, `race_time = 0.0`, resets the kart to spawn (position, rotation, speed `0`), snaps the chase camera back behind the kart, hides the finish panel, and restarts the countdown.

---

## 7. Automated Test Results

Executed with Godot `4.8.stable` console binary in headless mode:

1. **Editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`). Registered `RaceManager`, `BeachParadiseTrack`, `Checkpoint`, `FinishLine`, and `RaceHUD` with zero errors or missing resources.
2. **Main scene run (`--headless --path mini-kart-racing --quit-after 10`):** **PASS** (exit code `0`). Zero red errors.
3. **Automated Stage 3 smoke test (`44 passed, 0 failed`, exit code `0`):**
   - **PASS:** `game.tscn` and `BeachParadise` load with all 9 required node groups.
   - **PASS:** 6 checkpoints, `FinishLine`, and `PlayerSpawn` created.
   - **PASS:** Kart spawns at `PlayerSpawn` (`dist = 0.079`) and is grounded (`y = 0.001`).
   - **PASS:** Starts in `COUNTDOWN`; kart controls locked; pressing `accelerate` moves `0.0000`.
   - **PASS:** Checkpoints and finish line ignored during `COUNTDOWN`.
   - **PASS:** Transitions to `RACING` on `GO!`, unlocks controls, timer advances (`t = 0.333`), kart drives forward (`moved = 2.33`).
   - **PASS:** Skipping checkpoint `0 → 2` rejected; crossing finish without checkpoints rejected.
   - **PASS:** Duplicate trigger of checkpoint `0` accepted only once.
   - **PASS:** `reset_kart()` preserves checkpoint progress and lap count.
   - **PASS:** Full sequential laps `1 → 2 → 3 → FINISHED` complete cleanly; kart locks and timer stops on finish; extra crossings do not exceed lap 3.
   - **PASS:** `restart_race()` resets lap (`1`), checkpoints (`0`), timer (`0`), kart transform/speed, state (`COUNTDOWN`), controls lock, and hides the finish panel.

---

## 8. Manual Tests Still Required

Please test interactively in the Godot window:

- Visual quality, colors, lighting, palm trees, rumble curbs, barriers, and sky/ocean readability under the Mobile renderer.
- Driving a full **3-lap race manually** around Beach Paradise — check turn tightness (especially the S-curve and hairpin), barrier collision smoothness, and visibility of checkpoint gates.
- Confirm real-time visual flow of the `3 → 2 → 1 → GO!` countdown, HUD layout/readability, finish results panel, and clicking **Restart Race**.
- Confirm keyboard controls (`W`/`S`/`A`/`D`, Arrow keys, `Space`, `R`) feel responsive across the whole circuit.
- Note: Our automated test emitted checkpoint/finish signals directly for deterministic lap verification; physically driving through each `Area3D` gate should be confirmed during your manual run.

---

## 9. Known Limitations

- Primitive / procedural geometry only (no custom Blender track meshes or textures yet).
- Single-color ocean plane (no animated water shader yet).
- Flat track elevation (no hills/ramps yet).
- No mini-map, wrong-way warning, audio, or Android touch controls yet (planned for later stages).

---

## 10. How to Launch the Game

```powershell
godot --path "F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing"
```
*(Or open in Godot Editor and press **F5**.)*

---

## Stage 3 Restart Race Bug Fix

### Root Cause
1. **Keyboard `R` (`reset_kart`) bypassed `RaceManager`:** `KartController._physics_process()` directly handled `reset_kart` and called only `kart.reset_kart()`, returning the kart to spawn while leaving `RaceManager` in `RACING` with the timer, lap, and checkpoint progress unchanged and without restarting the `3-2-1-GO!` countdown. In addition, when the race reached `FINISHED`, `controls_enabled` was `false`, so pressing `R` did nothing.
2. **State & signal hardening on restart:** `RaceManager.restart_race()` did not transition through `IDLE` before clearing all countdown/timer variables, `KartController.reset_kart()` did not reset visual front-wheel steering pivots immediately, and `RaceHUD.bind_race_manager()` lacked duplicate signal connection guards.

### Files Changed
- `mini-kart-racing/scripts/kart/kart_controller.gd` — Added `@export var handle_reset_input: bool = true` (keeps standalone Stage 2 `test_arena.tscn` working while letting `Game` own `R` restarts) and called `_update_visuals(0.0)` inside `reset_kart()`.
- `mini-kart-racing/scripts/game/game.gd` — Set `_kart.handle_reset_input = false`, added `_unhandled_input()` routing `reset_kart` (`R`) to the same `_restart_race()` function used by the **Restart Race** button, and guarded duplicate signal connections.
- `mini-kart-racing/scripts/race/race_manager.gd` — Hardened `restart_race()` to transition `FINISHED/RACING -> IDLE -> COUNTDOWN`, clear `_countdown_timer`, `_go_timer`, `_last_countdown_number`, `race_time`, `current_lap`, and `next_checkpoint_index`, reset & lock the kart, emit `race_restarted`, and cleanly start a fresh `3-2-1-GO!` countdown without skipping/duplicating.
- `mini-kart-racing/scripts/ui/race_hud.gd` — Guarded all signal connections with `is_connected()`, and explicitly hid `_finish_panel` and `_countdown_label` and reset `_timer_label` to `00:00.00` inside `_on_race_restarted()`.

### Fix Implemented
- Both clicking **Restart Race** and pressing **`R`** (during `COUNTDOWN`, `RACING`, or `FINISHED`) now invoke the exact same `_restart_race()` flow: `RaceManager.restart_race()` + `ChaseCamera.snap_to_target()`.
- Full state reset: race state, lap (`1 / 3`), checkpoints (`0 / 6`), timer (`00:00.00`), countdown (`3 → 2 → 1 → GO!`), kart transform/velocity/steering/wheel visuals, camera snap, HUD labels, and finish results panel.
- Countdown remains strictly single-timer (delta-driven inside `RaceManager._process`, no spawned `Timer` nodes) so rapid restarts can never create overlapping countdowns.

### Automated Test Results
- **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, zero errors).
- **Automated restart bug-fix test (`stage3_restart_test.gd`):** **24 passed, 0 failed** (exit code `0`):
  - **PASS:** `Kart.handle_reset_input` is `false` inside `Game`.
  - **PASS:** Completed full 3-lap race and showed `FinishPanel`.
  - **PASS:** Clicking **Restart Race** hid `FinishPanel`, reset kart position (`dist=0.080`), rotation, speed (`0.00`), lap (`LAP 1 / 3`), checkpoints (`CP 0 / 6`), timer (`00:00.00`), state (`COUNTDOWN`), displayed `3`, and locked kart controls.
  - **PASS:** Kart remained blocked during countdown; countdown progressed `["3", "2", "1", "GO!"]`; kart unlocked and drove forward after `GO!`; countdown hid after `GO!`.
  - **PASS:** Completed a **second** full 3-lap race cleanly.
  - **PASS:** Pressing `R` (`reset_kart`) from `FINISHED` triggered a full reset into `COUNTDOWN`, hiding `FinishPanel`, resetting timer/lap/checkpoints, displaying `3`, and locking kart controls.
  - **PASS:** Rapidly restarting 3 times emitted exactly 3 initial countdown signals (`delta=3`) with no duplicates and left the race cleanly in `COUNTDOWN`.

### Manual Tests Still Required
- Launch the game and interactively verify both clicking **Restart Race** after completing 3 laps and pressing **`R`** mid-race and after finishing.
- Visually confirm the `3 → 2 → 1 → GO!` countdown, camera snap behind the kart, front wheels snapping straight, and timer starting cleanly from `00:00.00` on `GO!`.

