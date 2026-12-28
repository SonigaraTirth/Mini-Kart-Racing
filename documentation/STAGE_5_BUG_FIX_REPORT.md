# Mini Kart Racing — Stage 5: Complete Feature Audit & Bug Fix Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Mobile (`renderer/rendering_method="mobile"`)  
**3D Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Bugs Discovered & Root Causes

| # | Area | Bug Discovered | Root Cause |
| :--- | :--- | :--- | :--- |
| **1** | **Garage (`garage.gd`)** | Touch dragging on Android could **double-rotate** the turntable. | `_unhandled_input()` accepted both `InputEventScreenDrag` and emulated `InputEventMouseMotion` without tracking a single touch pointer index or ignoring emulated mouse events on mobile. |
| **2** | **Race Statistics (`game.gd`)** | Finishing a race, clicking **Restart Race**, and finishing a second race caused **`completed_races > total_races`** (`total=1, completed=2`). | `record_race_started()` only ran in `_ready()`. `_on_race_restarted()` cleared `_race_counted_completed` without starting a new `total_races` count when the previous race had already completed. |
| **3** | **Offline Practice HUD (`race_hud.gd`)** | Offline Practice displayed **`LAP 1 / 3`** even though free driving has no lap limit. | `RaceHUD._on_lap_changed()` formatted all modes as `"LAP %d / %d"` without checking `race_manager.practice_mode`. |
| **4** | **Save Validation (`game_data.gd`)** | Invalid hex color strings could be saved by `set_selected_color()`; corrupted numeric values (`0.0`, negative, `NaN`/`Inf`, or `completed_races > total_races`) were not sanitized on load. | `set_selected_color()` skipped `Color.html_is_valid()`, and `load_data()` cast raw JSON values directly to `float()` without checking finiteness/positivity or cross-field invariants. |
| **5** | **Code Duplication (`race_hud.gd`)** | `RaceHUD` duplicated the Android safe-area inset calculation instead of sharing `SafeAreaHelper`. | Leftover from Stage 4 before `SafeAreaHelper` was extracted in Stage 5. |

*(Previously resolved during Stage 5 initial testing: `main_menu.gd` `PlayerBadge` node path and `profile.gd` `ColorVal` node path were also confirmed correct in this audit. Also, the `Identifier "GameData" not declared` errors seen earlier were caused by an already-open Godot Editor holding the pre-Stage-5 `project.godot` in memory before reloading the project.)*

---

## 2. Files Modified

| File | Changes |
| :--- | :--- |
| `mini-kart-racing/scripts/data/game_data.gd` | Validated `hex` in `set_selected_color()`; sanitized `best_lap_time`/`best_time_trial` (rejects `<= 0`, `NaN`, `Inf`) and enforced `total_races >= completed_races` in `load_data()`. |
| `mini-kart-racing/scripts/ui/garage.gd` | Added `_drag_touch_index` tracking for single-pointer touch drag and ignored emulated mouse events on mobile / while touching to prevent double-rotation. |
| `mini-kart-racing/scripts/ui/race_hud.gd` | Stored `_practice_mode` from `RaceManager` to show `"FREE LAP %d"` in Offline Practice; replaced duplicated safe-area code with `SafeAreaHelper.apply_margins()`. |
| `mini-kart-racing/scripts/game/game.gd` | Tracked `was_completed` inside `_on_race_restarted()` so `total_races` increments only when starting a fresh race **after** a completed one (mid-race restarts still keep `total_races` unchanged). |
| `documentation/STAGE_5_BUG_FIX_REPORT.md` | This report. |

*(No Stage 1–4 kart physics, track, checkpoint, or touch controls behavior was removed or rewritten.)*

---

## 3. Automated Test Results

All suites passed with **zero failures** and **exit code `0`**:

1. **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, zero errors).
2. **Stage 5 Full Audit Suite (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (exit code `0`):
   - **Save System:** invalid hex rejected, valid hex saved, missing file creates defaults, trims `player_name`, enforces `total_races >= completed_races`, sanitizes `best_lap_time`/`best_time_trial <= 0` to `-1.0`, clamps `graphics_quality`, `music_volume`, and `control_sensitivity`.
   - **Garage:** all 6 palette colors preview live on the 3D kart & save, Rotate Left/Right buttons work, Auto Spin toggle works, touch drag rotates smoothly and ignores emulated mouse events.
   - **Main Menu & Profile:** Main Menu displays saved player name (`Driver: TirthPro`) and saved kart color (`#1e90ff`); Profile edits and saves player name.
   - **Settings:** `music=0` mutes `Music` audio bus, `Low` graphics sets `scaling_3d_scale=0.75`, Reset restores defaults cleanly.
   - **Race Integration:** mid-race restart keeps `total_races=1`, first finish gives `1/1`, post-finish restart starts race `2`, second finish gives `2/2`.
   - **Offline Practice:** HUD displays **`FREE LAP 1`** with countdown skipped and kart unlocked.
3. **Stage 4 Touch Controls Regression (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).
4. **Stage 4 Multi-Resolution UI Bounds Regression (`stage4_ui_bounds_test.gd`):** **46 passed, 0 failed** (exit code `0`).

**Total automated assertions:** **103 passed, 0 failed**.

---

## 4. Remaining Issues & Limitations

- Only one playable kart (`Classic Toy Kart`) is implemented.
- No AI opponents in Quick Race (solo 3-lap race).
- `Music` and `SFX` audio buses respond to volume settings, though music/SFX audio clips are not authored yet.
- `DRIFT` and `NITRO` remain input-only (physics deferred to a future stage).
- Physical Android testing of these Stage 5 bug fixes has **not** yet been performed on a device.

---

## 5. Manual Android Testing Instructions

1. In Godot Editor, **reload/reopen the project** if it was already open so `GameData` autoload is loaded, then re-export the Android debug APK (`Project → Export…`).
2. Install the APK on your Android phone and open **Mini Kart Racing**:
   - **Main Menu:** Verify 3D kart shows your saved color, player name badge is accurate, and all 4 buttons (**PLAY**, **GARAGE**, **PROFILE**, **SETTINGS**) navigate cleanly.
   - **Garage:** Drag left/right with one finger on the kart — confirm smooth single-rate rotation (no jitter/double speed); test **◀ / ▶** buttons, **Auto Spin**, and all 6 color swatches; go **BACK** and confirm Main Menu kart matches.
   - **Profile:** Edit and save your name; restart the app to verify persistence.
   - **Settings:** Change volumes, graphics quality (`Low` / `Medium` / `High`), and sensitivity; restart app to verify persistence; test **Reset Local Data** dialog.
   - **Offline Practice:** Verify immediate driving, **`FREE LAP 1`** label, and **MENU** button returns cleanly.
   - **Quick Race / Time Trial:** Finish 3 laps → tap **Restart Race** → finish again; check **Profile** shows **`Total Races: 2`**, **`Completed Races: 2`**, and updated best times.

---

## Critical Fix: Main Menu & Garage Showroom Kart Falling Into Void

### Root Cause
Both `scenes/ui/main_menu.tscn` and `scenes/ui/garage.tscn` instanced the full racing `kart.tscn` (`CharacterBody3D` + `kart_controller.gd`). Even with `controls_enabled = false`, `KartController._physics_process()` continued applying gravity and calling `move_and_slide()`. Because neither showroom scene has a `StaticBody3D` floor/podium collision shape, the kart fell straight through the podium/turntable into the void.

### Fix Implemented (Zero Physics Changes)
- **Created `mini-kart-racing/scenes/kart/kart_visual.tscn`:** Single reusable visual-only `Node3D` kart model (`Visuals`) extracted verbatim from `kart.tscn` — **zero `CharacterBody3D`, zero `CollisionShape3D`, zero scripts, zero gravity**.
- **Updated `mini-kart-racing/scenes/kart/kart.tscn`:** Replaced inline visual meshes with an instance of `kart_visual.tscn` named `Visuals` (no model duplication; all `NodePath("Visuals/...")` references preserved). `kart_controller.gd` was **not modified**.
- **Updated `mini-kart-racing/scenes/ui/main_menu.tscn`:** Replaced the physics kart instance with a pure `Node3D` (`Kart`) containing `Visuals` (`kart_visual.tscn`) seated flush on `PodiumTop` at **`y = 0.39`**. Removed invalid `controls_enabled` / `handle_reset_input` properties.
- **Updated `mini-kart-racing/scenes/ui/garage.tscn`:** Replaced the physics kart instance with a pure `Node3D` (`Kart`) containing `Visuals` (`kart_visual.tscn`) seated flush on `Pedestal` at **`y = 0.34`**. Removed invalid `controls_enabled` / `handle_reset_input` properties.

### Automated Test Results (`70 passed, 0 failed`)
- **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, zero errors).
- **Showroom Stability Test (`showroom_stability_test.gd`):** **13 passed, 0 failed** (exit code `0`):
  - **PASS:** Main Menu `Kart` is not a `PhysicsBody3D` and has zero `PhysicsBody3D` descendants; stays locked at `(-1.3, 0.39, 0.0)` after simulating `60s` + `120` physics frames.
  - **PASS:** Garage `Kart` is not a `PhysicsBody3D` and has zero `PhysicsBody3D` descendants; Auto Spin rotates turntable while kart stays locked at `(-1.1, 0.34, 0.0)` after `60s` + `120` physics frames.
  - **PASS:** Drag rotation keeps kart position unchanged; all 6 paint colors apply cleanly to the visual-only kart.
  - **PASS:** Repeated `MainMenu <-> Garage` navigation keeps exact heights (`0.39` / `0.34`).
  - **PASS:** Quick Race kart remains a `CharacterBody3D`, grounds on the track, and accelerates forward after `GO!` (`moved=1.63`).
- **Stage 5 Full Audit (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (exit code `0`).
- **Stage 4 Touch Regression (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).

### Remaining Issues
- None in headless validation. Physical Android verification of the updated showroom APK has **not** yet been performed on a device.

---

## Fix: Best Lap Time, Best Time Trial & Shared `mm:ss.mmm` Formatting

### Root Cause
1. **Truncated/buggy time formatter:** `RaceHUD.format_time()` formatted to hundredths (`%02d:%02d.%02d`) instead of 3-digit milliseconds (`%02d:%02d.%03d`), and used `(clamped - floor(clamped)) * 100.0 % 100`, which lost carry-over seconds on values like `12.9999` (`00:12.000` instead of `00:13.000`).
2. **Duplicated missing-record fallback & no live Profile refresh:** `ProfileScreen` and `ModeSelection` used `"--:--.--"` placeholders and inline `> 0.0` ternary checks instead of a single shared formatter, and `ProfileScreen` did not subscribe to `GameData.profile_updated`.
3. **NaN/Inf guards missing on record writes:** `GameData.record_lap_time()` and `record_race_completed()` checked `<= 0.0` / `> 0.0` without explicitly rejecting `NAN` or `INF`.

### Files Changed
- `mini-kart-racing/scripts/data/game_data.gd` — Added shared `static func format_time(seconds: float) -> String` using integer total milliseconds (`mm:ss.mmm`, `--:--.---` for missing/invalid, zero rollover bugs); added `is_nan`/`is_inf` guards to `record_lap_time()` and `record_race_completed()`.
- `mini-kart-racing/scripts/ui/race_hud.gd` — Delegated `RaceHUD.format_time()` to `GameData.format_time()`.
- `mini-kart-racing/scripts/ui/profile.gd` — Used `GameData.format_time()` for Best Lap and Best Time Trial labels; connected `GameData.profile_updated` for live refreshes.
- `mini-kart-racing/scripts/ui/mode_selection.gd` — Used `GameData.format_time()` for the Time Trial best time label.
- `mini-kart-racing/scenes/ui/profile.tscn`, `mode_selection.tscn`, `race_hud.tscn` — Updated default placeholders to `--:--.---` / `00:00.000`.

### Automated Test Results (`78 passed, 0 failed`)
- **Best Times & Formatting Test (`best_times_test.gd`):** **21 passed, 0 failed** (exit code `0`):
  - **PASS:** `format_time` exact outputs (`-1.0 → --:--.---`, `0.0 → 00:00.000`, `12.345 → 00:12.345`, `65.432 → 01:05.432`, `125.678 → 02:05.678`, `12.9999 → 00:13.000`, `NAN → --:--.---`).
  - **PASS:** Invalid lap times (`0.0`, `-5.0`, `NAN`, `INF`) rejected.
  - **PASS:** Valid lap recorded (`25.432`), faster lap updates (`19.123`), slower lap preserved (`19.123`).
  - **PASS:** Time Trial recorded (`75.500`), faster updates (`65.432`), slower preserved (`65.432`).
  - **PASS:** Quick Race and Offline Practice do **not** alter Best Time Trial.
  - **PASS:** Both records persist across `load_data()` while preserving player name and color.
  - **PASS:** `ProfileScreen` displays **`00:19.123`**, **`01:05.432`**, and live-updates to **`--:--.---`** on reset.
- **Stage 5 Full Audit (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (exit code `0`).
- **Stage 4 Touch Regression (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).

### Remaining Issues
- None in headless validation. Physical Android testing has **not** yet been performed for this fix.

---

## Verification: `MM:SS.mmm` Display Formatting Across All Screens

- Audited every `format_time`, `%02d`, and `--:--` occurrence across `scripts/` and `scenes/`.
- Confirmed **one single shared formatter** (`GameData.format_time()` in `scripts/data/game_data.gd`) returning `"%02d:%02d.%03d"` (one colon between minutes/seconds, one decimal point before 3-digit milliseconds) and `"--:--.---"` for missing/invalid records.
- No `%02d.%02d.%03d` format string exists anywhere in the project; underlying saved float values remain unchanged.
- **Verified (`mm_ss_mmm_check.gd`, `9 passed, 0 failed`, exit code `0`, without erasing user save data):**
  - `0.817` → `00:00.817`
  - `5.250` → `00:05.250`
  - `12.345` → `00:12.345`
  - `65.432` → `01:05.432`
  - `125.678` → `02:05.678`
  - `-1.000` → `--:--.---`
  - `ProfileScreen` Best Lap (`00:00.817`), Best Time Trial (`01:05.432`), and `ModeSelection` (`Best: 01:05.432`) all match consistently.



