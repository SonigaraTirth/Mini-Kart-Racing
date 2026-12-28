# Mini Kart Racing — Stage 5: 3D Toy Kart World (Main Menu, Garage & Game UI) Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Mobile (`renderer/rendering_method="mobile"`)  
**3D Physics:** Jolt Physics  
**Visual Style:** Style 3 — **3D Toy Kart World**

---

## 1. Architecture Overview

Stage 5 adds a complete, cohesive mobile-first UI shell around the existing Stage 2–4 gameplay without replacing or rewriting any working kart/track/checkpoint/touch systems.

- **Global Autoload (`GameData`):** `res://scripts/data/game_data.gd` manages local JSON persistence (`user://save_data.json`), active game mode selection, audio buses (`Music`, `SFX`), viewport/shadow graphics presets, control sensitivity, kart color catalog, and safe recovery on missing/corrupted saves.
- **Shared Safe-Area Helper (`SafeAreaHelper`):** `res://scripts/ui/safe_area_helper.gd` converts Android display cutout safe-area insets to viewport canvas coordinates across every menu and screen.
- **Scene Flow:**
  - App launch → `main_menu.tscn`
  - **PLAY** → `mode_selection.tscn` → **Quick Race / Time Trial / Offline Practice** → `game.tscn` (`Beach Paradise`)
  - **GARAGE** → `garage.tscn` → Back to Main Menu
  - **PROFILE** → `profile.tscn` → Back to Main Menu
  - **SETTINGS** → `settings.tscn` → Back to Main Menu
  - Inside `game.tscn`: **MENU** button (top-center) and **Main Menu** button (on **RACE COMPLETE!** panel) return cleanly to `main_menu.tscn`.

---

## 2. Files Created and Modified

### Created
| File | Purpose |
| :--- | :--- |
| `mini-kart-racing/scripts/data/game_data.gd` | `GameData` autoload: local JSON save/load, validation, reset, audio/graphics/sensitivity settings, real kart color application, race stats, game modes. |
| `mini-kart-racing/scripts/ui/safe_area_helper.gd` | Shared Android cutout safe-area margin helper (`SafeAreaHelper`). |
| `mini-kart-racing/scripts/ui/main_menu.gd` & `scenes/ui/main_menu.tscn` | 3D Toy Kart World main menu with live kart showcase on podium, palm trees, toy blocks, gentle orbiting camera, title, player badge, and real navigation (**PLAY**, **GARAGE**, **PROFILE**, **SETTINGS**). |
| `mini-kart-racing/scripts/ui/mode_selection.gd` & `scenes/ui/mode_selection.tscn` | Game mode selection cards (**Quick Race**, **Time Trial** with best time display, **Offline Practice**) launching Beach Paradise. |
| `mini-kart-racing/scripts/ui/garage.gd` & `scenes/ui/garage.tscn` | 3D toy workshop showroom with rotating turntable (drag/touch + rotate buttons + Auto Spin toggle), real playable kart (**Classic Toy Kart**), and 6 live paint color swatches saved locally. |
| `mini-kart-racing/scripts/ui/profile.gd` & `scenes/ui/profile.tscn` | Editable player name with save confirmation, total/completed races, best lap time, best time trial, selected kart, and color swatch. |
| `mini-kart-racing/scripts/ui/settings.gd` & `scenes/ui/settings.tscn` | Functional **Music Volume**, **SFX Volume**, **Graphics Quality** (`Low`/`Medium`/`High`), **Control Sensitivity** (`0.6x`–`1.5x`), and **Reset Local Data** with `ConfirmationDialog`. |
| `documentation/STAGE_5_MENU_GARAGE_UI_REPORT.md` | This report. |

### Modified
| File | Change |
| :--- | :--- |
| `mini-kart-racing/project.godot` | Registered `GameData` autoload and set `run/main_scene="res://scenes/ui/main_menu.tscn"`. Preserved Mobile renderer, Jolt Physics, Input Map, and display settings. |
| `mini-kart-racing/scripts/race/race_manager.gd` | Added `@export var practice_mode: bool = false` (immediate free driving without countdown or race finish) and `lap_completed(lap_time)` signal tracking per-lap timing. |
| `mini-kart-racing/scripts/ui/race_hud.gd` & `scenes/ui/race_hud.tscn` | Added `menu_requested` signal, compact top-center **MENU** button, and **Main Menu** button next to **Restart Race** on the finish panel. |
| `mini-kart-racing/scripts/game/game.gd` | Applied saved kart color, graphics preset, control sensitivity, and selected game mode; wired race stats (`record_race_started`, `record_lap_time`, `record_race_completed` guarded against restart double-counting) and return-to-menu navigation. |

---

## 3. Save System Design (`user://save_data.json`)

- **Stored fields:** `version`, `player_name`, `selected_kart_id`, `selected_color_hex`, `total_races`, `completed_races`, `best_lap_time`, `best_time_trial`, `music_volume`, `sfx_volume`, `graphics_quality`, `control_sensitivity`.
- **Safety:**
  - First launch / missing file automatically creates clean defaults and writes `user://save_data.json`.
  - Corrupted/invalid JSON triggers a safe warning and resets to valid defaults without crashing.
  - All numeric values are clamped (`music/sfx` `0.0–1.0`, `graphics_quality` `0–2`, `control_sensitivity` `0.6–1.5`, stats `≥ 0`), player name trimmed to 20 chars, color validated with `Color.html_is_valid()`.
  - `reset_all_data()` requires explicit confirmation inside Settings (`ConfirmationDialog`).

---

## 4. Automated Test Results

1. **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`). Registered `RaceManager`, `GarageScene`, `MainMenu`, `ModeSelection`, `ProfileScreen`, `SafeAreaHelper`, `SettingsScreen` cleanly.
2. **Stage 5 automated test suite (`stage5_menu_garage_test.gd`):** **30 passed, 0 failed** (exit code `0`):
   - **PASS:** `GameData` autoload present; all 6 scenes (`main_menu`, `mode_selection`, `garage`, `profile`, `settings`, `game`) load cleanly.
   - **PASS:** `MainMenu` showcases kart and has all 4 real navigation buttons.
   - **PASS:** `Garage` live-previews selected color (`#1e90ff`) on the 3D kart and persists it locally.
   - **PASS:** Player name, color, audio volumes, graphics preset, and sensitivity reload cleanly from `user://save_data.json`.
   - **PASS:** Corrupted JSON save file recovers safely to defaults.
   - **PASS:** `Profile` and `Settings` instantiate cleanly.
   - **PASS:** `Time Trial` records `total_races=1`, applies sensitivity (`1.2x`) to `KartController`, updates `completed_races=1`, records `best_lap_time` (`10.00s`) and `best_time_trial` (`33.50s`), and restarting does **not** double-count `completed_races`.
   - **PASS:** `Offline Practice` skips countdown, unlocks kart immediately, and never ends the race after 3+ laps.
3. **Stage 4 touch controls regression test (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).
4. **Android debug APK export (`--export-debug "Android" "./Mini Kart Racing.apk"`):** **PASS** (signed and verified with `apksigner.bat` using the configured `"Android"` export preset).

---

## 5. Manual Testing Checklist

*(Physical Android device testing has not been performed yet for Stage 5.)*
1. Launch the game (`F5` or install the new `Mini Kart Racing.apk`) and confirm **Main Menu** opens with the live 3D kart podium, title, and smooth orbiting camera.
2. Tap **GARAGE**: test dragging/rotating the kart, toggle Auto Spin, pick a new color (e.g., **Sky Blue**), go **BACK** — confirm the Main Menu kart updates immediately!
3. Tap **PROFILE**: edit your name, click **SAVE**, verify it shows on Main Menu and persists after restarting the app.
4. Tap **SETTINGS**: adjust sliders & graphics preset (`Low`/`Medium`/`High`), restart app and confirm values persist; optionally test **Reset Local Data** → Cancel first, then verify Reset works if desired.
5. Tap **PLAY** → **Offline Practice**: confirm immediate free driving (no countdown, no finish screen) and **MENU** returns cleanly.
6. Tap **PLAY** → **Time Trial** (or **Quick Race**): finish 3 laps, confirm stats & best times update on **Profile**, and confirm **Restart Race** does not double-count completions.

---

## 6. Known Limitations

- **Single playable kart** (`Classic Toy Kart`) — no fake unplayable karts are shown.
- **No AI opponents yet** in Quick Race (solo 3-lap race, clearly noted on the Mode Selection card).
- **Audio buses are live** (`Music`, `SFX`), though music/SFX audio clips have not been authored yet.
- **Drift & Nitro buttons** remain input-only (physics deferred to a later stage).
