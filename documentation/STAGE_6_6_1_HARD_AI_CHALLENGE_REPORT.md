# Mini Kart Racing — Stage 6.6.1: Hard AI Challenge & Overtaking Verification Report

**Date:** 2026-12-29  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile  
**Physics:** Jolt Physics + `KartCollisionResolver`  
**Git Actions:** None (no commit or push performed).

---

## 1. Root Cause Analysis

Before tuning, comparing `KartController` vs `AIKartController` revealed a genuine challenge gap:
- **Player (`KartController`):** `max_forward_speed = 24.0 m/s`, `acceleration = 18.0 m/s²`.
- **AI (`AIKartController`, `HARD = 1.00x`):** `base_max_speed = 22.0 m/s`, `acceleration = 16.0 m/s²`, `corner_min_speed_factor = 0.66`.

Although the Hard AI overtaking state machine already passed all 8 baseline checks against a `15 m/s` moving player, a human player simply holding full throttle (`W`/`GAS`) ran **`2.0 m/s` faster** and accelerated **`2.0 m/s²` harder** than `HARD` AI — making Hard AI unable to catch up on straights or exits.

---

## 2. Minimal, Fair Fix (HARD Only — EASY & MEDIUM Untouched)

Modified only `HARD` branch multipliers in `mini-kart-racing/scripts/ai/ai_kart_controller.gd`:
- `get_difficulty_speed_multiplier()`: `1.00` → **`1.08`** (`23.76 m/s`, still slightly below player's `24.0 m/s` — fair, no rubber-banding).
- `get_difficulty_accel_multiplier()`: `1.00` → **`1.09`** (`17.44 m/s²`, still slightly below player's `18.0 m/s²`).
- `get_difficulty_corner_factor()`: `0.66` → **`0.72`** (carries stronger corner speed cleanly inside barriers).

Updated the two hardcoded `HARD` expectation constants in `tests/stage_6_5_3_difficulty_test.gd` (`1.00 → 1.08`, `1.00 → 1.09`).  
**`EASY` (`0.74x / 0.80x / 0.48`) and `MEDIUM` (`0.88x / 0.92x / 0.55`) were left 100% unchanged.**

---

## 3. Before / After Measurable Comparison

### Full 3-Lap Real-Physics Benchmark (`tests/stage_6_6_full_validation.gd`, `--fixed-fps 60`)
| Metric | Before (`1.00 / 1.00 / 0.66`) | After (`1.08 / 1.09 / 0.72`) |
|---|---:|---:|
| **EASY avg finish** | `105.68s` | `105.68s` *(unchanged)* |
| **MEDIUM avg finish** | `88.75s` | `88.75s` *(unchanged)* |
| **HARD avg finish** | `75.12s` | **`65.71s`** (`-9.41s`) |
| **HARD Speedy / Turbo / Nitro** | `65.72s / 67.35s / 92.30s` | **`58.73s / 60.40s / 77.98s`** |
| **HARD max vertical Y** | `0.02m` | **`0.00m`** |
| **HARD collisions / recoveries** | `6` / `4` | **`4` / `3`** |

### Moving-Player Overtake Test (`tests/stage_6_6_1_hard_ai_test.gd`) — **9 passed, 0 failed (`EXIT:0`)**
- **Before:** Sustained lead `3.97s` (sequence detoured `PASSING → APPROACHING → BLOCKED → OVERTAKING → PASSING`).
- **After:** Sustained lead **`5.00s`**, clean zero-detour sequence:  
  `FOLLOWING → OVERTAKING (t=0.00s) → PASSING (t=1.40s) → RETURNING_TO_LINE (t=2.10s) → FOLLOWING (t=2.92s)`.
- **All 8 scenarios passed:**
  - T1–T5: Catch-up, `OVERTAKING`, `PASSING`, `RETURNING_TO_LINE`, `3.40m` lateral clearance, `5.00s` sustained lead (`≥ 3.0s`).
  - T6: Player blocks left lane → AI picks open right lane (`0` collisions, `0` recoveries).
  - T7: Side-by-side driving stays grounded (`max_y = 0.00m`).
  - T8: Re-challenges and passes player again after losing position (`attempts 3 → 4`).

---

## 4. Complete Regression Results (**293 passed, 0 failed** — All `EXIT:0`)

| Suite | Result | Exit Code |
|---|---|---:|
| `tests/stage_6_6_1_hard_ai_test.gd` | **9 passed, 0 failed** | `0` |
| `tests/stage_6_6_full_validation.gd` | **8 passed, 0 failed** | `0` |
| `tests/trace_overtake.gd` (strict 8-condition) | **8 passed, 0 failed** | `0` |
| `tests/stage_6_5_3_difficulty_test.gd` | **54 passed, 0 failed** | `0` |
| `stage_6_5_2_collision_physics_test.gd` | **21 passed, 0 failed** | `0` |
| `stage_6_5_ai_intelligence_test.gd` | **47 passed, 0 failed** | `0` |
| `bug_fix_kart_color_test.gd` | **42 passed, 0 failed** | `0` |
| `stage6_4_ranking_test.gd` | **16 passed, 0 failed** | `0` |
| `stage6_3_ai_progress_test.gd` | **17 passed, 0 failed** | `0` |
| `stage6_2_quick_race_ai_test.gd` | **14 passed, 0 failed** | `0` |
| `stage5_full_audit_test.gd` | **28 passed, 0 failed** | `0` |
| `stage4_touch_test.gd` | **29 passed, 0 failed** | `0` |
| **Total** | **293 passed, 0 failed** | **`0`** |

---

## 5. Android Debug APK Export
- **Status:** **PASS** (exit code `0`, `[ DONE ] export`, aligned, signed, verified).
- **Exact APK path:** `F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing\Mini Kart Racing.apk`
- **Physical Android device testing:** **Not yet performed** on this build.

---

## 6. Files Created & Modified
- **Modified:**
  - `mini-kart-racing/scripts/ai/ai_kart_controller.gd` (`HARD` multipliers only: `1.08 / 1.09 / 0.72`).
  - `tests/stage_6_5_3_difficulty_test.gd` (updated `HARD` expected constants to `1.08 / 1.09`).
- **Created:**
  - `tests/stage_6_6_1_hard_ai_test.gd`
  - `documentation/STAGE_6_6_1_HARD_AI_CHALLENGE_REPORT.md` *(this report)*

---

## 7. Manual Android Testing Checklist
1. Install `Mini Kart Racing.apk` on your phone.
2. Open **Play → Quick Race**, select **HARD**, and tap **START RACE**.
3. Drive normally at full throttle and verify **Speedy**, **Turbo**, and **Nitro** stay right with you and challenge/overtake through the S-curve and hairpin.
4. Let one pass and verify it pulls smoothly ahead without teleporting or bouncing.
5. Switch back to **EASY** and confirm a noticeably more relaxed pace.
6. Confirm **Time Trial** and **Offline Practice** remain AI-free.
