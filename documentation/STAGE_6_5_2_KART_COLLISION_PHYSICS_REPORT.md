# Mini Kart Racing — Stage 6.5.2: Realistic Kart-to-Kart Collision Physics Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile  
**Physics:** Jolt Physics + `KartCollisionResolver` (planar arcade impulse layer)  
**Target Platform:** Android first (landscape), Windows keyboard supported  
**Git Actions:** None (no commit or push performed).

---

## 1. Root Cause Analysis

Before this fix, both `KartController` and `AIKartController` overwrote `velocity.x` / `velocity.z` every physics tick strictly from `forward_dir * current_speed`:
1. **No momentum transfer:** When a moving kart hit another kart, Jolt stopped the moving kart against the other kart's `BoxShape3D` like a static concrete wall. The struck kart received zero forward push, zero lateral push, and zero yaw deflection.
2. **No side-to-side separation:** Rubbing side-by-side simply ground both karts together with no lateral bounce/separation.
3. **No rotational deflection:** Angled and rear-quarter impacts produced zero yaw torque.
4. **No impact feedback:** No camera shake or light/heavy impact signal hook existed.

---

## 2. Implementation

### Shared Resolver: `mini-kart-racing/scripts/physics/kart_collision_resolver.gd`
- Works identically for **Player vs AI**, **AI vs AI**, and **future Player vs Player** (any kart registered in `set_racers()` implementing `get_planar_total_velocity()` / `apply_collision_impulse()`).
- Runs at `process_physics_priority = -10` (just before `CharacterBody3D.move_and_slide()`), capturing true pre-impact relative velocity before Jolt's rigid box stop zeroes closing speed.
- Uses **2-sphere planar bumper footprints** per kart (`sphere_radius = 0.88m`, `sphere_axial_offset = 0.58m`) matching the `1.65m × 2.5m` kart shape with a slight cushion so arcade impulses resolve smoothly and deterministically.
- **100% planar (`y = 0`)**: zero vertical launches, zero floating.
- **O(N²) mobile efficiency**: 6 pair checks for 4 karts, 28 pair checks for 8 karts — zero per-frame physics raycasts or extra queries.
- Emits `kart_collided(kart_a, kart_b, impact_speed, severity, contact_point)` with `LIGHT` (`< 6.0 m/s`) and `HEAVY` (`≥ 6.0 m/s`) thresholds and a `0.14s` per-pair cooldown.

### Key Physics Parameters & Reasoning
- `restitution = 0.28`: Punchy arcade rebound without pinball bouncing.
- `min_side_push_speed = 1.6 m/s`: Gentle lateral push when rubbing side-by-side.
- `max_separation_per_tick = 0.30 m`: Prevents overlap without teleporting karts through barriers.
- `yaw_impulse_scale = 0.085`: Noticeable angled deflection clamped to `MAX_SPIN_VELOCITY = 2.2 rad/s` (no spin-outs).
- `KNOCKBACK_DECAY = 6.5`, `SPIN_DECAY = 7.5`: Rapid, controllable recovery preserving steering feel.

### Controller, Camera & Feedback Integration
- `kart_controller.gd` & `ai_kart_controller.gd`: Added planar `_knockback_velocity`, clamped `_spin_velocity`, `get_planar_total_velocity()`, `apply_collision_impulse()`, and clean reset on `reset_kart()`. AI also adds a short `_collision_stabilize_timer` (`0.45s`) so it doesn't keep pushing sideways into a contacted kart.
- `chase_camera.gd`: Added `add_shake(intensity)` with clamped trauma (`0.0..0.45`) and smooth decay (`1.8/s`).
- `game.gd`: Instantiates `KartCollisionResolver`, wires `[player] + _ai_karts`, triggers subtle camera shake on player impacts (`0.08` light / `0.24` heavy), and displays a single reusable brief impact flash sphere (`0.12s`, zero allocations).

---

## 3. Files Created & Modified

### Created
- `mini-kart-racing/scripts/physics/kart_collision_resolver.gd`
- `documentation/STAGE_6_5_2_KART_COLLISION_PHYSICS_REPORT.md` *(this report)*

### Modified
- `mini-kart-racing/scripts/kart/kart_controller.gd`
- `mini-kart-racing/scripts/ai/ai_kart_controller.gd`
- `mini-kart-racing/scripts/camera/chase_camera.gd`
- `mini-kart-racing/scripts/game/game.gd`

*(No changes to Garage color fix, ranking logic, checkpoint logic, HUD design, or touch controls.)*

---

## 4. Real Physics Integration Test Results (`stage_6_5_2_collision_physics_test.gd`) — **21 passed, 0 failed**

| Test | Scenario | Measured Result | Status |
|---|---|---|---|
| **T1** | Player rear-ends AI | `impact=12.13 m/s (HEAVY)` \| Player `16.0 → 0.0` \| Speedy `2.0 → 15.1` \| `max_shake=0.21` \| `max_y=0.00` | **PASS** |
| **T2** | AI rear-ends Player | `impact=11.99 m/s (HEAVY)` \| Speedy `14.0 → 9.0` \| Player `2.0 → 6.3` | **PASS** |
| **T3** | Side-to-side push | Player X `-0.70 → -0.97` \| Speedy X `0.70 → 0.88` \| `sep=1.85m` | **PASS** |
| **T4** | Angled impact | `impact=12.14 m/s` \| Player `dYaw=0.029 rad` \| Speedy `dYaw=0.240 rad` (no spin-out) | **PASS** |
| **T5** | AI vs AI rear impact | `impact=13.33 m/s` \| Turbo `2.0 → 16.3` \| Nitro `1.2` | **PASS** |
| **T6** | Cornering collision | Stayed grounded (`max_y=0.00`) | **PASS** |
| **T7** | Barrier-adjacent hit | Barrier kept kart inside track (`x=6.73m < 9.4m`) | **PASS** |
| **T8** | Post-impact recovery | AI recovered and resumed forward driving | **PASS** |
| **T9** | Checkpoint integrity | All 3 AI passed real Checkpoint 0 after race-start contact | **PASS** |
| **T10** | Live rankings | 4 racers ranked cleanly (`P4`) | **PASS** |

---

## 5. Regression Suite Results (Updated after Stage 6.5.2.1 Fix — **214 passed, 0 failed**)

- **Stage 6.5 AI Intelligence (`stage_6_5_ai_intelligence_test.gd`):** **47 passed, 0 failed** (`EXIT:0`)
- **Stage 6.5.2 Collision Physics (`stage_6_5_2_collision_physics_test.gd`):** **21 passed, 0 failed** (`EXIT:0`)
- **Garage color sync (`bug_fix_kart_color_test.gd`):** **42 passed, 0 failed** (`EXIT:0`)
- **Stage 6.4 Ranking (`stage6_4_ranking_test.gd`):** **16 passed, 0 failed** (`EXIT:0`)
- **Stage 6.3 AI Progress (`stage6_3_ai_progress_test.gd`):** **17 passed, 0 failed** (`EXIT:0`)
- **Stage 6.2 Quick Race AI (`stage6_2_quick_race_ai_test.gd`):** **14 passed, 0 failed** (`EXIT:0`)
- **Stage 5 Full Audit (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (`EXIT:0`)
- **Stage 4 Touch Controls (`stage4_touch_test.gd`):** **29 passed, 0 failed** (`EXIT:0`)

### Stage 6.5.2.1 Regression Fix Summary (`Nitro transitions to PASSING / RETURNING_TO_LINE`)
- **Root Causes Identified in `mini-kart-racing/scripts/ai/ai_kart_controller.gd`:**
  1. `_pick_safe_overtake_lane()` computed candidate lanes relative to `active_lane_offset`, which could steer back into the blocker's lane after a lateral nudge, and used a `0.25m` tie-break deadzone that could pick the wrong side.
  2. `_get_look_ahead_world_position()` walked forward from `waypoints[current_waypoint_index]` (up to ~27m ahead when the next waypoint was distant), creating a shallow ~7° pull-out angle insufficient to clear a close bumper.
  3. `set_base_lane_offset()` did not reset `_overtake_lane` / `_overtake_target_node`, and `max_lane_offset` (`4.4m`) was slightly too tight for `Turbo`'s left-lane pass past `Player` (`-4.4m < -4.25m`).
- **Fixes Applied:**
  - Compute left/right overtake lanes directly relative to the **blocker's road lane** with exact sign tie-breaking (`_blocker_lateral >= 0.0` → left, else right).
  - Anchor the overtake steering target `~6m` ahead of the kart when `ai_state == AIState.OVERTAKING` and `blocker_distance < 12.0m`.
  - Add `_is_lane_clear_ahead()` forward clearance check, `set_base_lane_offset()` overtake state reset, `max_lane_offset = 4.8`, slipstream pull-out throttle easing, and abort-on-dead-stop handling.
- **Measured `trace_overtake.gd` Trajectory (Clean Zero-Contact Pass):**
  - `f=000`: `OVERTAKING`, `lane=-0.07 -> -3.40`, `spd=12.3`, `n=(-0.3, 7.2)`, `p=(-0.8, -2.6)`
  - `f=030`: `OVERTAKING`, `lane=-2.69 -> -3.40`, `spd=16.7`, `n=(-2.1, 0.1)`, `p=(-0.9, -3.0)`
  - `f=060`: `RETURNING_TO_LINE`, `lane=-3.07 -> 0.00`, `spd=19.8`, `n=(-3.7, -8.6)`, `p=(-0.9, -3.0)`
  - `f=120`: `FOLLOWING`, `lane=0.00 -> 0.00`, `spd=19.9`, `n=(-1.8, -28.3)`, `p=(-0.9, -3.0)`

---

## 6. Android Debug APK Export
- **Status:** **PASS** (exit code `0`, aligned, signed with `apksigner.bat`, and verified).
- **Output:** `mini-kart-racing/Mini Kart Racing.apk`.
- **Physical Android Test Status:** **Not yet tested on a physical Android device.**

---

## 7. Known Limitations
- Audio playback hooks are exposed via `KartCollisionResolver.kart_collided`, waiting for a dedicated sound-effect manager/assets in a future stage.
- Equal mass (`1.0`) is currently assumed for all karts; future heavier/lighter kart classes can pass mass weights into `KartCollisionResolver`.
- Physical Android feel/frame-rate verification remains pending on device.
