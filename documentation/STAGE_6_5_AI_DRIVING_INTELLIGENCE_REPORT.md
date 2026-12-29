# Mini Kart Racing — Stage 6.5: Advanced AI Driving Intelligence Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile (`D3D12` on Windows)  
**Physics:** Jolt Physics  
**Target Platform:** Android first (landscape), Windows keyboard supported  
**Track:** Beach Paradise (140-point spline, 35 AI waypoints, 14m road width, 6 checkpoints, 3 laps)  
**Git Actions:** None (no commit or push performed).

---

## 1. Initial Source-Code Audit

Before editing, the following existing files were inspected:
- `scripts/ai/ai_kart_controller.gd`
- `scenes/kart/ai_kart.tscn`
- `scripts/track/beach_paradise_builder.gd`
- `scripts/game/game.gd`
- `scripts/race/race_manager.gd`
- `scripts/race/ai_race_progress.gd`
- `scripts/ui/race_hud.gd`
- `scripts/kart/kart_controller.gd`
- `scenes/game/game.tscn`
- `project.godot`

### Existing AI Limitations Found
1. **Single-point waypoint pursuit:** Steered directly at `waypoints[current_waypoint_index]` with no look-ahead along upcoming segments.
2. **Reactive-only corner braking:** Used only the instantaneous angle to the current waypoint instead of anticipating upcoming road curvature.
3. **No local racer awareness:** AI could not detect the player or sibling AI karts ahead, beside, or approaching from behind.
4. **Static lane offsets & no overtaking:** `lane_offset` never changed; no behavior state machine, clearance checks, or anti-oscillation cooldown existed.
5. **Basic stuck recovery only:** Only checked `absf(current_speed) < stuck_speed_threshold` with no wrong-way facing check, no waypoint-progress timeout, and no recovery cooldown.
6. **No optional AI debug telemetry:** No lightweight runtime view for inspecting state, target speed, lane offset, corner severity, or nearby racers.

---

## 2. Improvements Implemented

### Racing Line & Look-Ahead System (`AIKartController`)
- Added closed-spline look-ahead target computation (`_get_look_ahead_world_position()`) scaling with current speed (`look_ahead_base_distance`, `look_ahead_speed_factor`, `look_ahead_max_distance`).
- Added smooth lateral lane easing (`active_lane_offset` → `target_lane_offset` via `lane_change_rate`), strictly clamped to `[-max_lane_offset, +max_lane_offset]` (`±4.4m` inside Beach Paradise's `±7.0m` road edges and `±9.5m` barriers).
- Added catch-up waypoint advancement so wide overtakes never leave an AI orbiting a missed waypoint radius.

### Smart Cornering & Anticipatory Braking
- Added `_compute_upcoming_corner_severity()` scanning `curvature_look_ahead_steps` (default `3`) upcoming spline segments with distance weighting.
- Blends `current_corner_severity = max(instant_severity, ahead_severity)` into speed control using difficulty-specific cornering factors.
- Smooth proportional braking rate (`lerpf(deceleration, brake_deceleration * 0.78, excess)`) avoids sudden stops while decelerating cleanly before sharp bends.

### Lightweight Collision Awareness & Avoidance (Mobile-Optimized)
- Added `set_nearby_racers(racers: Array[Node3D])` wired from `game.gd` (caches Player + 3 AI; zero per-frame physics raycast spam).
- Runs on a throttled `sensor_interval` (default `0.10s` / **10 Hz**) computing forward distance, lateral offset, closing speed, side clearance (`_side_left_blocked` / `_side_right_blocked`), and rear approach (`approaching_from_behind`).
- Enforces safe following distance and refuses lateral lane shifts toward occupied sides.
- Preserves real Jolt Physics collisions (no ghosting, no teleporting).

### Overtaking Behavior State Machine
Implemented explicit `AIState` enum:
- `FOLLOWING`
- `APPROACHING`
- `OVERTAKING`
- `PASSING`
- `RETURNING_TO_LINE`
- `BLOCKED`
- `RECOVERING`

Includes:
- Safe left/right candidate lane evaluation inside road bounds and clear of side-adjacent karts.
- Anti-oscillation lane-switch cooldown (`get_difficulty_lane_cooldown()`).
- Timeout guard (`max_overtake_duration = 5.5s`) returning safely to preferred racing line if blocked.
- Smooth return to `base_lane_offset` once past by `pass_clear_distance`.

### Difficulty Personalities (Fair Physics Only)
| Parameter | Speedy (Easy) | Turbo (Medium) | Nitro (Hard) |
|---|---:|---:|---:|
| Speed multiplier | `0.74x` | `0.88x` | `1.00x` |
| Accel multiplier | `0.80x` | `0.92x` | `1.00x` |
| Corner min speed factor | `0.48` | `0.55` | `0.66` |
| Follow distance | `9.5m` | `7.5m` | `5.8m` |
| Overtake cooldown | `2.02s` | `1.30s` | `0.94s` |
| Lane change rate | `2.40 m/s` | `3.20 m/s` | `4.00 m/s` |
| Recovery cooldown | `2.25s` | `1.80s` | `1.40s` |

### Improved Recovery & Stuck Detection
- Detects low-speed stall (`stuck_timeout = 1.4s`), wrong-way facing (`dot < -0.25` for `wrong_way_timeout = 0.70s`), and lack of waypoint progress (`no_progress_timeout = 4.5s`).
- Executes controlled reverse + counter-steer pivot without teleporting or corrupting checkpoint/lap progress.
- Adds difficulty-scaled recovery cooldown to prevent infinite recovery loops.

### Optional AI Debug Overlay
- Disabled by default (`debug_ai_overlay = false` in `game.gd`).
- Toggleable at runtime with **`F3`** on desktop or `game.set_ai_debug_overlay(true)`.
- Displays live state, waypoint index, current/target speed, active lane offset, nearby racer count, corner severity, and recovery status/count.
- Positioned at `(44, 308)` below `AI RACE PROGRESS` to avoid overlapping HUD rows.

---

## 3. Files Modified & Created

### Modified
- `mini-kart-racing/scripts/ai/ai_kart_controller.gd` — Full Stage 6.5 AI driving intelligence implementation.
- `mini-kart-racing/scripts/game/game.gd` — Wired `set_base_lane_offset()`, `set_nearby_racers()`, and optional `F3` AI debug telemetry overlay.

### Created
- `documentation/stage_6_5_1_grid_debug.png`
- `documentation/stage_6_5_2_racing_overtake.png`
- `documentation/stage_6_5_3_mid_circuit_clean.png`
- `documentation/STAGE_6_5_AI_DRIVING_INTELLIGENCE_REPORT.md` *(this report)*

*(Player controller `kart_controller.gd`, `kart.tscn` Garage color fix, `race_manager.gd`, `ai_race_progress.gd`, `race_hud.gd`, and `touch_controls.tscn` were left untouched.)*

---

## 4. Real GPU Screenshots (D3D12 Forward Mobile)

### Grid & Countdown with Optional AI Debug Telemetry (`F3`)
![Grid Debug](stage_6_5_1_grid_debug.png)

### Race Start — Live `OVERTAKING` & Racer Awareness (`N:3`)
![Racing Overtake](stage_6_5_2_racing_overtake.png)

### Clean Production HUD — Turbo Overtaking Left Around Stationary Player
![Mid Circuit Clean](stage_6_5_3_mid_circuit_clean.png)

*(Note: After capturing `stage_6_5_1_grid_debug.png`, the optional debug panel Y offset was moved from `240` to `308` so it sits cleanly below `AI RACE PROGRESS`.)*

---

## 5. Automated & Physics Integration Test Results (`193 passed, 0 failed`)

### Stage 6.5 Test Suite (`stage_6_5_ai_intelligence_test.gd`) — **47 passed, 0 failed**
- Mode isolation: Time Trial (`0` AI) & Offline Practice (`0` AI) — PASS.
- Quick Race spawns `3` AI (`Speedy`, `Turbo`, `Nitro`) — PASS.
- Countdown keeps all 4 racers stationary — PASS.
- Distinct difficulty speed, follow distance, overtake cooldown, and cornering parameters — PASS.
- Real race start enables controls; AI detects nearby racers (`N:3`) — PASS.
- Dynamic lane offset stays strictly within road bounds (`max=2.20m` in start check; `≤4.4m` clamped) — PASS.
- All AI remain grounded on Beach Paradise — PASS.
- Real physics overtaking test: Nitro enters `OVERTAKING`/`PASSING`, shifts lane (`overtake_attempts=2`), transitions to `PASSING`/`RETURNING_TO_LINE`, no oscillation (`switches=1`) — PASS.
- Recovery test: triggers `RECOVERING` (`recovery_count=1`) without corrupting checkpoint/lap progress — PASS.
- 5 consecutive restarts preserve exactly 3 AI, reset state to `FOLLOWING`, reset lap/checkpoint progress — PASS.
- Upcoming corner curvature detected across Beach Paradise (`max=1.00`) — PASS.
- Optional AI debug overlay defaults OFF and toggles ON cleanly — PASS.
- Player kart unaffected & ranking deterministic (`P1` Player at start) — PASS.
- Real physics check: **All 3 AI physically pass real Checkpoint 0** (`Speedy: true`, `Turbo: true`, `Nitro: true`) even with a stationary player blocking Turbo's starting lane — PASS.

### Full Regression Suite — All Exit Code `0`
- **Headless editor scan:** **PASS** (exit code `0`).
- **Garage color sync (`bug_fix_kart_color_test.gd`):** **42 passed, 0 failed**.
- **Stage 6.4 Ranking (`stage6_4_ranking_test.gd`):** **16 passed, 0 failed**.
- **Stage 6.3 AI Progress (`stage6_3_ai_progress_test.gd`):** **17 passed, 0 failed**.
- **Stage 6.2 Quick Race AI (`stage6_2_quick_race_ai_test.gd`):** **14 passed, 0 failed**.
- **Stage 5 Full Audit (`stage5_full_audit_test.gd`):** **28 passed, 0 failed**.
- **Stage 4 Touch Controls (`stage4_touch_test.gd`):** **29 passed, 0 failed**.

---

## 6. Android Debug APK Export
- **Status:** **PASS** (exit code `0`, aligned, signed with `apksigner.bat`, and verified).
- **Output:** `mini-kart-racing/Mini Kart Racing.apk`.
- **Physical Android Test Status:** **Not yet tested on a physical Android device.**

---

## 7. Known Limitations
- Multi-kart drafting/slipstreaming and racing-line apex cutting optimization are not yet implemented.
- Side-by-side overtaking on the narrowest part of the S-curve may safely fall back to `BLOCKED` following until the straight opens.
- Physical Android frame-rate profiling with all 4 karts + touch input remains to be verified on device.

---

## 8. Manual Testing Checklist
1. Launch **Quick Race** on Windows (and install `Mini Kart Racing.apk` on Android).
2. Confirm **Player** uses your Garage-selected color and **Speedy / Turbo / Nitro** have distinct colors.
3. Press **`F3`** (desktop) to toggle the optional **AI Debug Telemetry** overlay and observe states (`FOLLOWING`, `APPROACHING`, `OVERTAKING`, `PASSING`, `RETURNING_TO_LINE`, `BLOCKED`, `RECOVERING`).
4. Drive slowly or stay parked in front of **Turbo** / **Nitro** on a straight and watch them slow, pick a safe lane, pass cleanly, and return to their racing line.
5. Verify AI brake gently before the S-curve and south hairpin and accelerate out cleanly.
6. Complete 3 laps, confirm live **RACE POSITION** and **AI RACE PROGRESS** match visual positions, and restart via button / **`R`**.
7. Confirm **Time Trial** and **Offline Practice** remain solo with zero AI opponents.
