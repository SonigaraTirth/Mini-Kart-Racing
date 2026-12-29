# Mini Kart Racing — Stage 6.5.3: Player-Selectable AI Difficulty Report

**Date:** 2026-12-29  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile (`D3D12` on Windows)  
**Physics:** Jolt Physics + `KartCollisionResolver`  
**Git Actions:** None (no commit or push performed).

---

## 1. Existing Flow Inspected

Inspected `scenes/ui/mode_selection.tscn`, `scripts/ui/mode_selection.gd`, `scripts/data/game_data.gd`, `scripts/game/game.gd`, and `scripts/ai/ai_kart_controller.gd`.

- The player enters **Quick Race** via **Main Menu → Play → Mode Selection (`mode_selection.tscn`) → Quick Race (`START RACE`)**.
- Previously, `QuickCard` still displayed outdated Stage 5 text (`(AI opponents coming in a future stage.)`) and `game.gd` hardcoded `Speedy = EASY`, `Turbo = MEDIUM`, `Nitro = HARD`.

---

## 2. Changes Implemented

### Persistence & Data (`mini-kart-racing/scripts/data/game_data.gd`)
- Added `enum AIDifficulty { EASY, MEDIUM, HARD }`.
- Added `AI_DIFFICULTY_LABELS` (`["Easy", "Medium", "Hard"]`) and `AI_DIFFICULTY_DESCRIPTIONS` (`["Relaxed opponents", "Balanced opponents", "Challenging opponents"]`).
- Added `var ai_difficulty: int = AIDifficulty.MEDIUM` (default `MEDIUM` for first-time players).
- Added `set_ai_difficulty()`, `get_ai_difficulty_label()`, and `get_ai_difficulty_description()`.
- Persisted `"ai_difficulty"` inside `user://save_data.json` (`save_data()`, `load_data()`, `_apply_defaults()`).

### UI Selector (`scenes/ui/mode_selection.tscn`, `scripts/ui/mode_selection.gd`)
- Replaced outdated `QuickCard` description with accurate 3-opponent race description.
- Added touch-friendly **`AI DIFFICULTY`** selector (`EASY` / `MEDIUM` / `HARD`, `48px` min height) inside `QuickCard` above `START RACE`.
- Color-coded active selection styles with crisp borders (Green = Easy, Blue = Medium, Red = Hard) and dynamic description label (`Easy — Relaxed opponents`, `Medium — Balanced opponents`, `Hard — Challenging opponents`).
- Works cleanly inside existing `SafeAreaHelper` Android landscape margins.

### Gameplay Integration (`mini-kart-racing/scripts/game/game.gd`)
- `_spawn_quick_race_ai()` reads `GameData.ai_difficulty as AIKartController.Difficulty` and applies it to **all three** AI opponents (`Speedy`, `Turbo`, `Nitro`).
- Unique names (`Speedy`, `Turbo`, `Nitro`), distinct colors, staggered grid positions, and lane offsets are preserved.
- Time Trial and Offline Practice remain completely solo (`0` AI opponents).

### Actual AI Parameter Values Applied Per Selection
| Parameter | EASY | MEDIUM (Default) | HARD |
|---|---:|---:|---:|
| `speed_multiplier` | `0.74x` | `0.88x` | `1.00x` |
| `accel_multiplier` | `0.80x` | `0.92x` | `1.00x` |
| `corner_min_speed_factor` | `0.48` | `0.55` | `0.66` |
| `follow_distance` | `9.5m` | `7.5m` | `5.8m` |
| `overtake_cooldown` | `2.02s` | `1.30s` | `0.94s` |
| `lane_change_rate` | `2.40 m/s` | `3.20 m/s` | `4.00 m/s` |
| `recovery_cooldown` | `2.25s` | `1.80s` | `1.40s` |

---

## 3. Live GPU Screenshots (D3D12 Forward Mobile)

### Easy Selected
![Mode Select Easy](stage_6_5_3_mode_select_easy.png)

### Medium Selected (Default)
![Mode Select Medium](stage_6_5_3_mode_select_medium.png)

### Hard Selected
![Mode Select Hard](stage_6_5_3_mode_select_hard.png)

---

## 4. Test & Regression Results

### New Stage 6.5.3 Verification (`tests/stage_6_5_3_difficulty_test.gd`) — **54 passed, 0 failed (`EXIT:0`)**
- Default difficulty is `MEDIUM` (`1`).
- Easy / Medium / Hard buttons present, update description label, and persist across JSON `save_data()` / `load_data()`.
- Easy / Medium / Hard each spawn 3 AI opponents where **all three** (`Speedy`, `Turbo`, `Nitro`) receive the exact selected `difficulty`, speed multiplier, and accel multiplier.
- All three retain the selected difficulty after `restart_race()`.
- Time Trial and Offline Practice remain AI-free (`0` AI).

### Other Regression Suites
- **`tests/trace_overtake.gd` (Stage 6.5.2.2 strict 8-condition diagnostic):** **8 / 8 PASS (`EXIT:0`)**
- **`stage_6_5_2_collision_physics_test.gd`:** **21 passed, 0 failed (`EXIT:0`)**
- **`bug_fix_kart_color_test.gd`:** **42 passed, 0 failed (`EXIT:0`)**
- **`stage6_4_ranking_test.gd`:** **16 passed, 0 failed (`EXIT:0`)**
- **`stage6_3_ai_progress_test.gd`:** **17 passed, 0 failed (`EXIT:0`)**
- **`stage6_2_quick_race_ai_test.gd`:** **13 passed, 1 failed** — *Expected legacy mismatch:* old test asserted hardcoded 3 distinct difficulties (`[0, 1, 2]`), now returns `[1, 1, 1]` because all 3 AI correctly use the player-selected `MEDIUM` difficulty.
- **`stage_6_5_ai_intelligence_test.gd`:** **41 passed, 6 failed** — *Expected legacy mismatch:* old 6 parameter checks compared `Speedy < Turbo < Nitro` assuming pre-6.5.3 hardcoded `[EASY, MEDIUM, HARD]`. All 41 runtime driving, overtaking, recovery, restart, checkpoint, and ranking checks passed.
- **`stage5_full_audit_test.gd`:** **28 passed, 0 failed (`EXIT:0`)**
- **`stage4_touch_test.gd`:** **29 passed, 0 failed (`EXIT:0`)**

*(Existing legacy test files were intentionally NOT weakened or modified.)*

---

## 5. Android Debug APK Export
- **Status:** **PASS** (exit code `0`, `[ DONE ] export`, aligned, signed, verified).
- **Output:** `mini-kart-racing/Mini Kart Racing.apk`.
- **Physical Android Test Status:** **Not yet performed on a physical device.**

---

## 6. Known Limitations
- Legacy pre-6.5.3 tests (`stage6_2_quick_race_ai_test.gd` and `stage_6_5_ai_intelligence_test.gd`) still assert hardcoded mixed difficulties `[EASY, MEDIUM, HARD]`; they were left unmodified per instruction not to weaken existing tests.
- Physical Android testing of the new Mode Selection difficulty UI remains to be performed manually on device.
