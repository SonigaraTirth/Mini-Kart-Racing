# Mini Kart Racing — Stage 6.5.2.2: `PASSING` State Machine Fix Report

**Date:** 2026-12-29  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile  
**Physics:** Jolt Physics + `KartCollisionResolver`  
**Git Actions:** None (no commit or push performed).

---

## 1. Root Cause Analysis

Inspection of `mini-kart-racing/scripts/ai/ai_kart_controller.gd` (`_update_behavior_state()` lines 605–640) revealed two exact bugs causing `OVERTAKING → BLOCKED → RETURNING_TO_LINE` to skip `PASSING`:

1. **Premature `BLOCKED` abort against the overtake target itself:**  
   During `OVERTAKING`, Nitro was already aligned with its passing lane (`lane = -3.40m`) and pulling alongside Player (`ahead = +0.98m`, `dist = 2.42m`), but `_blocker_node` still flagged Player because its lateral offset was near the edge of `block_lateral_width` (`2.25m`). The guard:
   ```gdscript
   elif _blocker_node and blocker_distance < 4.2 and absf(active_lane_offset - _overtake_lane) < 0.45:
       _overtake_target_node = null
       _transition_state(AIState.BLOCKED)
   ```
   did **not** check whether the blocker was actually straight ahead without lateral clearance (`not side_clear`), nor distinguish `_blocker_node == _overtake_target_node` from a different obstructing racer.
2. **Narrow `PASSING` entry window (no lateral clearance check):**  
   `PASSING` only triggered when `ahead_dist < 0.5m`, ignoring real side-by-side clearance (`absf(lat_dist) >= 1.75m`, wider than the `1.65m` kart body). As a result, the abort guard fired at `t=1.18s` (`ahead = +0.98m`) right before `ahead_dist < 0.5m` could transition to `PASSING`.

---

## 2. Exact Source Files Modified

- `mini-kart-racing/scripts/ai/ai_kart_controller.gd` — Updated `_update_behavior_state()` to evaluate real world-space forward (`ahead_dist`) and lateral (`abs_lat_sep`) separation against `_overtake_target_node`:
  - `side_clear = abs_lat_sep >= 1.75` (exceeds `1.65m` kart width).
  - `OVERTAKING → PASSING`: when `ahead_dist <= 2.2`, `ahead_dist > -pass_clear_distance`, and `side_clear`.
  - `OVERTAKING → BLOCKED`: only when a **different** racer obstructs the lane, or when `_overtake_target_node` is genuinely straight ahead with `not side_clear`.
  - `PASSING → RETURNING_TO_LINE`: only after full clear distance (`ahead_dist <= -pass_clear_distance`).
  - `PASSING → APPROACHING`: hysteresis if the target pulls back ahead (`ahead_dist > 3.2`) with `not side_clear`.
- `tests/trace_overtake.gd` — Added strict independent condition #8 (anti-teleport step check: max single-frame step `≤ 1.2m`) and exact transition order check (`OVERTAKING → PASSING → RETURNING_TO_LINE`).

*(No changes to collision physics, player controller, ranking logic, touch controls, or Garage color fix.)*

---

## 3. Before / After State Transitions

| Stage | State Sequence | Outcome |
|---|---|---|
| **Before (Stage 6.5.2.1)** | `FOLLOWING → OVERTAKING → BLOCKED → RETURNING_TO_LINE → FOLLOWING` | **FAIL** (`PASSING` never reached) |
| **After (Stage 6.5.2.2)** | `FOLLOWING → OVERTAKING → PASSING → RETURNING_TO_LINE → FOLLOWING` | **PASS** (all 8 independent checks) |

---

## 4. Exact Diagnostic Output (`tests/trace_overtake.gd` — `EXIT:0`)

```text
[STATE] t=0.02s FOLLOWING -> OVERTAKING | dist=11.90m ahead=11.90m lane=-0.07->-3.40
[STATE] t=1.18s OVERTAKING -> PASSING | dist=2.42m ahead=0.98m lane=-3.40->-3.40
[STATE] t=1.77s PASSING -> RETURNING_TO_LINE | dist=5.43m ahead=-5.32m lane=-3.33->0.00
[STATE] t=2.58s RETURNING_TO_LINE -> FOLLOWING | dist=13.71m ahead=-13.34m lane=-0.07->0.00
--------------------------------------------------------------------------------
Transitions: FOLLOWING -> OVERTAKING, OVERTAKING -> PASSING, PASSING -> RETURNING_TO_LINE, RETURNING_TO_LINE -> FOLLOWING
Max lateral offset: 3.40m | Min ahead_dist: -23.53m (negative = Nitro ahead)
Sustained ahead (>=2.5m): 330 frames (5.50s) | Final ahead_dist: -9.96m
Collisions: 0 | Recoveries: 0
--- INDEPENDENT CONDITIONS ---
[PASS] 1. Entered OVERTAKING state
[PASS] 2. Entered PASSING state (strict — RETURNING_TO_LINE not accepted as substitute)
[PASS] 3. Entered RETURNING_TO_LINE state (order OVERTAKING->PASSING->RETURNING_TO_LINE: true)
[PASS] 4. Physically moved around player (max lateral 3.40m >= 1.20m)
[PASS] 5. Physically became >=2.5m ahead of player (min ahead_dist -23.53m)
[PASS] 6. Remained >=2.5m ahead for >=0.50s (5.50s / 330 consecutive frames)
[PASS] 7. Both karts remained grounded throughout test
[PASS] 8. No teleportation / artificial position changes (max step Nitro=0.332m, Player=0.226m)
RESULT: PASS — All 8 independent overtaking conditions satisfied.
```

---

## 5. Complete Regression Results (**222 passed, 0 failed** — All `EXIT:0`)

- **Stage 6.5.2.2 Overtake Diagnostic (`tests/trace_overtake.gd`):** **8 passed, 0 failed** (`EXIT:0`)
- **Stage 6.5 AI Intelligence (`stage_6_5_ai_intelligence_test.gd`):** **47 passed, 0 failed** (`EXIT:0`)
- **Stage 6.5.2 Collision Physics (`stage_6_5_2_collision_physics_test.gd`):** **21 passed, 0 failed** (`EXIT:0`)
- **Garage Color Sync (`bug_fix_kart_color_test.gd`):** **42 passed, 0 failed** (`EXIT:0`)
- **Stage 6.4 Ranking (`stage6_4_ranking_test.gd`):** **16 passed, 0 failed** (`EXIT:0`)
- **Stage 6.3 AI Progress (`stage6_3_ai_progress_test.gd`):** **17 passed, 0 failed** (`EXIT:0`)
- **Stage 6.2 Quick Race AI (`stage6_2_quick_race_ai_test.gd`):** **14 passed, 0 failed** (`EXIT:0`)
- **Stage 5 Full Audit (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (`EXIT:0`)
- **Stage 4 Touch Controls (`stage4_touch_test.gd`):** **29 passed, 0 failed** (`EXIT:0`)

---

## 6. Android Verification Build & Install (Stage 6.5.2.2)

- **Headless Godot editor scan (`--headless --editor --quit`):** **PASS** (exit code `0`, zero script errors).
- **Android export preset:** `"Android"` (Forward Mobile, `arm64-v8a`, debug keystore via `apksigner.bat` 36.1.0).
- **Debug APK export:** **PASS** (exit code `0`, `[ DONE ] export`, aligned, signed, verified).
- **Exact APK path:** `F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing\Mini Kart Racing.apk`
- **File size:** `27,807,039 bytes` (`26.52 MB`)
- **Modified timestamp:** `2026-12-29T14:28:34`
- **Signature verification (`apksigner.bat verify --verbose`):** **PASS** (`VERIFY_EXIT:0`)
  - APK Signature Scheme v2: `true`
  - APK Signature Scheme v3: `true`
  - Number of signers: `1`
- **Export warnings:** Only standard OpenJDK restricted-method warning from `org.conscrypt.NativeLibraryUtil` inside `apksigner.jar` (non-fatal; signing and verification succeeded).
- **ADB install on connected phone (`PDAID18103101400`):** **Success** (`Performing Streamed Install` → `Success`, exit code `0`).
- **Physical device gameplay testing:** **Not yet performed** (ready for manual testing on the phone).

---

## 7. Remaining Limitations
- Physical Android device gameplay testing has **not** yet been performed after installing this build.
- In `tests/trace_overtake.gd`, the Player holds straight `accelerate` without steering and grazes the right barrier around `t=6.0s` (well after Nitro finishes overtaking at `t=1.77s`).
