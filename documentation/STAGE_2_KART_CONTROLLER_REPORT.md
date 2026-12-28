# Mini Kart Racing — Stage 2: First Playable 3D Kart Report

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
| `mini-kart-racing/scripts/kart/kart_controller.gd` | Reusable `CharacterBody3D` arcade kart controller (`class_name KartController`) with `@export` tuning, Input Map controls, wheel visuals, and recovery. |
| `mini-kart-racing/scripts/camera/chase_camera.gd` | Smooth third-person chase camera (`class_name ChaseCamera`) with wall/ground clearance raycasts and `@export` framing/smoothing. |
| `mini-kart-racing/scenes/kart/kart.tscn` | Reusable 3D primitive arcade kart scene (body, side pods, front bumper, spoiler, cockpit/seat/steering wheel, driver placeholder, dual exhausts, 4 wheels with front steering pivots). |
| `mini-kart-racing/scenes/tracks/test_arena.tscn` | `140m × 140m` primitive test arena with sky/lighting, ground collision, boundary walls, start arch, lane markings, colored pillars, and spawn marker. |
| `mini-kart-racing/scenes/game/game.tscn` | Temporary main gameplay scene combining `TestArena`, `Kart`, and `ChaseCamera`. |
| `documentation/STAGE_2_KART_CONTROLLER_REPORT.md` | This report. |

## 2. Files Modified

| File | Change |
| :--- | :--- |
| `mini-kart-racing/project.godot` | Added `run/main_scene="res://scenes/game/game.tscn"` (after verifying the scene) and configured `[input]` actions (`accelerate`, `reverse`, `steer_left`, `steer_right`, `brake`, `reset_kart`). Existing Mobile renderer, Jolt Physics, viewport, and `android/` setup preserved. |

*(No existing files were deleted. Existing Stage 1 docs, `tools/Godot/`, and `android/` build files were left untouched.)*

---

## 3. Scene Hierarchy

### `game.tscn`
```text
Game (Node3D)
├── TestArena (instance: res://scenes/tracks/test_arena.tscn)
├── Kart (instance: res://scenes/kart/kart.tscn) @ (0, 0.05, 0)
└── ChaseCamera (Camera3D, script: chase_camera.gd, current = true)
```

### `kart.tscn`
```text
Kart (CharacterBody3D, script: kart_controller.gd)
├── CollisionShape3D (BoxShape3D 1.65 × 1.1 × 2.5, bottom flush at y=0)
└── Visuals (Node3D)
    ├── Body (Node3D)
    │   ├── Chassis, Nose, CenterStripe
    │   ├── LeftSidePod, LeftSideTrim, RightSidePod, RightSideTrim
    │   ├── FrontBumper, FrontBumperStripe
    │   ├── Spoiler (LeftStrut, RightStrut, Wing, LeftEndplate, RightEndplate)
    │   └── ExhaustLeft, ExhaustRight
    ├── Cockpit (Node3D)
    │   ├── SeatBase, SeatBack
    │   ├── SteeringColumn, SteeringWheel
    │   └── Driver (Torso, Helmet, Visor)
    └── Wheels (Node3D)
        ├── FrontLeftPivot -> FrontLeftWheel (Tire, Rim)
        ├── FrontRightPivot -> FrontRightWheel (Tire, Rim)
        ├── RearLeftWheel (Tire, Rim)
        └── RearRightWheel (Tire, Rim)
```

### `test_arena.tscn`
```text
TestArena (Node3D)
├── Lighting (WorldEnvironment + DirectionalLight3D with shadows)
├── Ground (StaticBody3D + BoxShape3D 140 × 1 × 140, top surface at y=0)
├── Markings (StartLine, CenterLine, CrossLine)
├── StartArch (LeftPost, RightPost, TopBeam)
├── Boundaries (NorthWall, SouthWall, WestWall, EastWall — StaticBody3D)
├── VisualMarkers (YellowPillar, GreenPillar, PurplePillar, CyanPillar — StaticBody3D)
└── SpawnPoint (Marker3D @ (0, 0.05, 0))
```

---

## 4. Kart Physics Explanation

- **Controller Type:** `CharacterBody3D` using custom arcade physics inside `_physics_process(delta)`. All motion uses `delta` for frame-rate independence.
- **Forward / Reverse / Braking:** Speed scalar (`current_speed`) moves smoothly toward `max_forward_speed` (`accelerate`), `-max_reverse_speed` (`reverse`), or `0.0` (`brake` / coast `deceleration`). Switching between forward and reverse applies braking deceleration first so direction changes feel snappy and controlled.
- **Speed-Dependent Steering:** Yaw turn rate scales smoothly from `0` below `min_steer_speed` (`0.6`) up to full response at `full_steer_speed` (`7.0`), then tapers toward `high_speed_steer_factor` (`0.65`) at max speed. Steering direction automatically inverts when reversing.
- **Ground & Gravity:** Uses `is_on_floor()`, `floor_snap_length = 0.35`, `floor_max_angle = 50°`, and downward gravity (`24.0`). Reduced air acceleration/coast factors keep jumps/bumps predictable.
- **Collision Stability:** Uses `move_and_slide()`. On wall impacts, forward speed is projected onto actual slide velocity and multiplied by `wall_speed_retention` (`0.85`) to avoid getting stuck or exploding on contact.
- **Recovery:** Pressing `reset_kart` (`R`) restores the spawn transform and zeroes velocity/steering. An automatic upright recovery triggers if the kart tilts past `65°` for `1.2s`, or falls below `kill_plane_y` (`-15.0`).
- **Out of Scope (Not Implemented):** Drifting, nitro/boost, powerups, coins, AI, menus, multiplayer, Android touch controls.

---

## 5. Keyboard Controls (Input Map)

| Action | Keys | Behavior |
| :--- | :--- | :--- |
| `accelerate` | `W` / `Up Arrow` | Accelerate forward |
| `reverse` | `S` / `Down Arrow` | Brake if moving forward, then reverse |
| `steer_left` | `A` / `Left Arrow` | Steer left (inverts when reversing) |
| `steer_right` | `D` / `Right Arrow` | Steer right (inverts when reversing) |
| `brake` | `Space` | Strong braking deceleration |
| `reset_kart` | `R` | Reset kart to spawn position and orientation |

---

## 6. Configurable Physics & Camera Values (`@export`)

### `KartController`
- **Speed & Acceleration:** `max_forward_speed` (`24.0`), `max_reverse_speed` (`9.0`), `acceleration` (`18.0`), `reverse_acceleration` (`12.0`), `deceleration` (`10.0`), `brake_deceleration` (`28.0`)
- **Steering:** `max_turn_rate` (`2.4`), `min_steer_speed` (`0.6`), `full_steer_speed` (`7.0`), `high_speed_steer_factor` (`0.65`), `steer_response` (`10.0`)
- **Physics & Collision:** `gravity` (`24.0`), `wall_speed_retention` (`0.85`)
- **Recovery:** `flip_angle_degrees` (`65.0`), `recovery_delay` (`1.2`), `recovery_lift` (`0.6`), `kill_plane_y` (`-15.0`)
- **Visual Wheels:** `visual_wheel_steer_angle` (`0.5`), `wheel_radius` (`0.32`)

### `ChaseCamera`
- **Target:** `target_path` (`../Kart`)
- **Framing:** `follow_distance` (`6.5`), `follow_height` (`2.8`), `look_at_height` (`1.0`), `look_ahead_distance` (`1.5`)
- **Smoothing:** `position_smoothing` (`8.0`), `rotation_smoothing` (`6.5`)
- **Collision Safety:** `min_ground_clearance` (`0.9`), `collision_margin` (`0.35`)

---

## 7. Automated Tests Actually Performed

Executed with Godot `4.8.stable` console binary in headless mode:

1. **Editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`). Registered global classes `ChaseCamera` and `KartController` with zero errors or missing resources.
2. **Main scene run (`--headless --path mini-kart-racing --quit-after 10`):** **PASS** (exit code `0`). `game.tscn` launched cleanly with zero red errors.
3. **Automated physics/input/camera smoke test (`21 passed, 0 failed`, exit code `0`):**
   - **PASS:** All 6 Input Map actions present with expected event counts (`accelerate`, `reverse`, `steer_left`, `steer_right`, `brake`, `reset_kart`).
   - **PASS:** `game.tscn` instantiates `Kart`, `ChaseCamera`, and `TestArena`.
   - **PASS:** Kart settles grounded on floor (`is_on_floor() == true`, `y = 0.000`).
   - **PASS:** `accelerate` moves kart forward (`-Z`, `z = -3.15`, `speed = 10.50` after 35 frames).
   - **PASS:** `ChaseCamera` follows kart (`cam_z = 4.33`) and stays above ground (`cam_y = 2.80`).
   - **PASS:** `brake` slows kart (`10.50 -> 0.00` after 30 frames).
   - **PASS:** `steer_left` rotates yaw `+Y` (`0.000 -> 0.471` rad).
   - **PASS:** `steer_right` rotates yaw `-Y` (`0.471 -> 0.020` rad).
   - **PASS:** `reset_kart()` restores spawn position (`dist = 0.000`) and zeroes speed (`0.000`).
   - **PASS:** `reverse` moves kart backward (`+Z`, `z = 2.10`, `speed = -7.00`).
   - **PASS:** North arena boundary blocks kart from exiting (`z = -67.75`, wall at `-70.0`).

---

## 8. Tests Requiring Manual Verification (Interactive GUI)

Because automated tests ran headless, please verify the following visually and interactively in the Godot window:

- Visual look, proportions, colors, and lighting/shadows of the kart and test arena (Mobile renderer).
- Interactive `W` / `S` / `A` / `D` / Arrow keys / `Space` / `R` keyboard responsiveness (including pressing `R` via InputEventKey).
- Smoothness and comfort of the chase camera during sharp turns and near boundary walls.
- Visual front-wheel steering pivot direction, steering wheel rotation, and rolling spin of all four tires.
- Overall driving feel (acceleration curve, turn tightness, braking strength) and whether any `@export` values should be tuned.

---

## 9. Known Limitations

- Temporary primitive geometry only (no Blender models or textures yet — planned for a later stage).
- Flat arena only (no ramps/elevation or full racing track yet).
- No HUD/speedometer overlay yet (not requested in Stage 2).
- `ChaseCamera` uses ray-from-pivot safety for walls and ground; very tight corner angles may still benefit from a `SpringArm3D` upgrade in a future polish pass if needed.

---

## 10. How to Launch the Game

### Option 1 — Run immediately from PowerShell
```powershell
godot --path "F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing"
```

### Option 2 — Open in Godot Editor and press `F5`
```powershell
godot --editor --path "F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing"
```
Then press **F5** (Play Project).
