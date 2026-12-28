# Mini Kart Racing — Stage 4: Android Touch Controls & Mobile Optimization Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** GDScript (typed)  
**Renderer:** Mobile (`renderer/rendering_method="mobile"`)  
**3D Physics:** Jolt Physics  
**Active Project:** `mini-kart-racing/project.godot`

---

## 1. Files Created and Modified

### Created
| File | Purpose |
| :--- | :--- |
| `mini-kart-racing/scripts/ui/touch_action_button.gd` | Reusable `TouchActionButton` (`PanelContainer`) tracking individual multitouch pointer indices (`InputEventScreenTouch` + `InputEventScreenDrag`) plus left mouse button for desktop testing, with pressed-state visual feedback and guaranteed release on hide/focus-loss/exit. |
| `mini-kart-racing/scripts/ui/touch_controls.gd` | `TouchControls` (`CanvasLayer`) discovering all `TouchActionButton` children and forwarding transitions cleanly into Godot's Input Map without interfering with keyboard input or leaving stuck actions. |
| `mini-kart-racing/scenes/ui/touch_controls.tscn` | Responsive landscape touch control overlay anchored left/right with clear center view. |
| `documentation/STAGE_4_ANDROID_TOUCH_CONTROLS_REPORT.md` | This report. |

### Modified
| File | Change |
| :--- | :--- |
| `mini-kart-racing/project.godot` | Added input-only `drift` (`Shift`) and `nitro` (`E`) actions to `[input]`. Preserved all existing keyboard controls, Mobile renderer, Jolt Physics, viewport, and `run/main_scene`. |
| `mini-kart-racing/scenes/game/game.tscn` | Instanced `TouchControls` (`res://scenes/ui/touch_controls.tscn`). |
| `mini-kart-racing/scripts/game/game.gd` | Connected `RaceManager.race_finished` → hide & release touch controls (unobstructed Restart Race button), and `RaceManager.race_restarted` → show touch controls again. |
| `mini-kart-racing/scripts/camera/chase_camera.gd` | Safe mobile optimization: cached `_exclude_rids` in `_resolve_target()` instead of allocating a new `Array[RID]` every physics frame. |

*(Beach Paradise track, kart physics, checkpoint/lap logic, Race HUD, and keyboard controls were preserved unchanged.)*

---

## 2. Touch UI Design & Responsive Layout

All buttons live inside a full-screen `MarginContainer` (`anchors_preset = 15`, `mouse_filter = 2`) so the center viewport stays completely unobstructed and controls scale cleanly across Android landscape aspect ratios (`16:9`, `19.5:9`, `20:9`, tablets).

- **Bottom-Left Cluster (`LeftCluster`, `HBoxContainer`):**
  - **◀ (`steer_left`):** `110×110` px
  - **▶ (`steer_right`):** `110×110` px
- **Bottom-Right Cluster (`RightCluster`, `VBoxContainer`):**
  - Top row (`TopActionRow`):
    - **DRIFT (`drift`):** `102×74` px (amber, input only — no drift physics yet)
    - **NITRO (`nitro`):** `102×74` px (cyan, input only — no nitro physics yet)
  - Bottom row (`BottomDriveRow`):
    - **BRAKE / REV (`reverse`):** `104×102` px (coral red; leverages `KartController`'s existing brake-then-reverse behavior)
    - **GAS (`accelerate`):** `118×112` px (vibrant green)
- **Top:** Existing `RaceHUD` preserved untouched (lap counter, checkpoint progress, race timer, state badge).
- **Pressed Feedback:** Subtle color brighten + `0.95` scale feedback on hold; zero heavy animations or textures.

---

## 3. Input Action Mapping & Keyboard Compatibility

| Action | Touch Button | Keyboard Binding | Gameplay Status |
| :--- | :--- | :--- | :--- |
| `accelerate` | **GAS** | `W` / `Up Arrow` | Active (drives forward) |
| `reverse` | **BRAKE / REV** | `S` / `Down Arrow` | Active (brakes then reverses) |
| `steer_left` | **◀** | `A` / `Left Arrow` | Active |
| `steer_right` | **▶** | `D` / `Right Arrow` | Active |
| `brake` | — | `Space` | Active |
| `reset_kart` | — | `R` | Active (full race restart via `game.gd`) |
| `drift` | **DRIFT** | `Shift` | **Input only** (no physics effect yet) |
| `nitro` | **NITRO** | `E` | **Input only** (no physics effect yet) |

- **No stuck buttons:** Each `TouchActionButton` tracks active touch pointer indices independently, releases if dragged past `drag_margin` (`18 px`), and calls `force_release()` on hide, focus loss, or tree exit.
- **No duplicate input handling:** `TouchControls` only calls `Input.action_release()` for actions it explicitly pressed, so Windows keyboard holds are never cancelled by touch UI state.
- **Single physics system:** Both touch and keyboard feed into the exact same `KartController` Input Map reads. Countdown and race finish locks automatically block both.

---

## 4. Mobile Performance Changes

- Cached `_exclude_rids: Array[RID]` in `ChaseCamera._resolve_target()` to eliminate a per-frame array allocation in `_physics_process`.
- Kept `renderer/rendering_method="mobile"` and lightweight flat `StyleBoxFlat` UI panels (no extra textures, shaders, or plugins).
- Touch buttons use lightweight event-driven `_input()` updates with zero per-frame `_process()` loops.

---

## 5. Android Configuration & Build Status

| Check | Status | Details |
| :--- | :--- | :--- |
| **Renderer** | **READY** | `Mobile` (`renderer/rendering_method="mobile"`) |
| **Orientation** | **READY** | Landscape (`window/size/viewport_width=1280`, `1280×720`, `canvas_items` / `expand`; Godot default `handheld/orientation=0` = Landscape) |
| **Main scene** | **READY** | `res://scenes/game/game.tscn` |
| **Export templates** | **READY** | `4.8.stable` installed (`android_debug.apk`, `android_release.apk`, `android_source.zip`) |
| **SDK & Java env vars** | **CONFIGURED** | `ANDROID_HOME = C:\Users\Tirth\AppData\Local\Android\Sdk`, `JAVA_HOME = F:\software\android studio\jbr` (OpenJDK `25.0.4`) |
| **Android `export_presets.cfg`** | **NOT CONFIGURED** | No `export_presets.cfg` exists in `mini-kart-racing/` yet. |
| **Android debug APK export** | **NOT RUN** | Could not run `godot --export-debug "Android"` because no Android export preset is configured yet. No release signing keys or production settings were created. |

---

## 6. Automated Test Results

Executed with Godot `4.8.stable` console binary in headless mode:

1. **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`). Registered `ChaseCamera`, `TouchActionButton`, and `TouchControls` with zero errors or missing resources.
2. **Stage 4 touch controls test (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`):
   - **PASS:** All 8 Input Map actions present (`accelerate`, `reverse`, `steer_left`, `steer_right`, `brake`, `reset_kart`, `drift`, `nitro`).
   - **PASS:** `touch_controls.tscn` and `game.tscn` load cleanly; all 6 buttons discovered and mapped to expected actions.
   - **PASS:** Touch `GAS` pressed during `COUNTDOWN` sets action active but kart stays locked (`moved < 0.05`). Releasing clears action immediately.
   - **PASS:** Simultaneous multitouch `GAS` (index `0`) + `◀` (index `1`) drives forward and steers (`moved=1.61`, `yaw=0.433`); releasing `GAS` keeps `◀` held until released.
   - **PASS:** `DRIFT` and `NITRO` press and release independently.
   - **PASS:** Keyboard `accelerate` still drives the kart.
   - **PASS:** Finishing 3 laps hides `TouchControls`, immediately releases any held touch `GAS`, and locks kart controls.
   - **PASS:** Restarting restores `TouchControls` cleanly into `COUNTDOWN` (`lap 1`, `CP 0`).

---

## 7. Manual Testing Instructions

### Desktop Preview (Windows)
```powershell
godot --path "F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing"
```
1. Confirm the touch buttons sit cleanly in the bottom-left and bottom-right corners without overlapping the top HUD or center track view.
2. Click and hold **GAS** / **◀** / **▶** / **BRAKE / REV** / **DRIFT** / **NITRO** with the mouse to verify pressed-state color/scale feedback.
3. Confirm keyboard controls (`W/A/S/D`, Arrow keys, `Space`, `R`) still work identically.
4. Complete 3 laps: verify touch controls hide on the **RACE COMPLETE!** screen and reappear after clicking **Restart Race**.

### Android Device Test (once export preset is added)
1. In Godot Editor: **Project → Export → Add… → Android**, confirm package name & debug keystore, save `export_presets.cfg`.
2. Export a debug APK (or use **Remote Deploy** over USB with `adb`) to a physical Android phone.
3. Verify landscape framing across your screen aspect ratio, simultaneous multi-touch (**GAS + ◀ / ▶**), dragging a finger off a button (should release cleanly), and pressing **DRIFT** / **NITRO** alongside **GAS**.

---

## 8. Known Limitations

- `DRIFT` and `NITRO` are input-only in Stage 4 (no boost or drift physics effects yet).
- Android debug APK export has **not** been tested yet because `export_presets.cfg` has not been created — and OpenJDK `25.0.4` vs **JDK 17** compatibility should be verified on the first real Gradle build.
- Safe-area / display cutout inset padding for phones with camera notches can be added after testing on real Android hardware.

---

## Android UI Positioning Bug Fix

### Root Cause
1. **No Android display safe-area / cutout inset handling:** Neither `TouchControls` nor `RaceHUD` queried `DisplayServer.get_display_safe_area()`. On modern Android phones with camera cutouts, rounded corners, or gesture bars in landscape, the fixed `MarginContainer` margins (`26px` left/right on touch controls, `22px` left / `18px` top on HUD) were too small, allowing the **Left Steering button** and **Lap Counter / HUD** to clip at the screen edge.
2. **Coordinate-space mismatch with `canvas_items` + `expand`:** Safe-area insets must be converted from window pixels to viewport canvas coordinates when `window/stretch/aspect="expand"` is enabled, and re-applied on `viewport.size_changed`.
3. **Unresized pivot on touch button:** `TouchActionButton.pivot_offset` was only set inside `_sync_pressed_state()`, not on `resized`.

### Changed Files
- `mini-kart-racing/scripts/ui/touch_controls.gd` — Added `@export_group("Safe Area Margins")` (`base_margin_left/right=44`, `top=24`, `bottom=30`), `apply_safe_area_margins()` using `DisplayServer.get_display_safe_area()` scaled to viewport canvas coordinates on mobile, and `viewport.size_changed` listener.
- `mini-kart-racing/scripts/ui/race_hud.gd` — Added matching safe-area inset handling (`base_margin_left/right=44`, `top/bottom=24`) and `viewport.size_changed` listener.
- `mini-kart-racing/scripts/ui/touch_action_button.gd` — Connected `resized` signal to keep `pivot_offset = size * 0.5` centered.
- `mini-kart-racing/scenes/ui/touch_controls.tscn` — Updated default `MarginContainer` margins to `44 / 24 / 44 / 30` (button sizes preserved).
- `mini-kart-racing/scenes/ui/race_hud.tscn` — Updated default `MarginContainer` margins to `44 / 24 / 44 / 24` (HUD design preserved).

*(No changes were made to kart physics, keyboard controls, checkpoint/lap logic, or Nitro gameplay — Nitro remains input-only with pressed-state visual feedback.)*

### Automated Test Results
- **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, zero errors).
- **Stage 4 touch controls regression test (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).
- **Multi-resolution UI bounds & overlap test (`stage4_ui_bounds_test.gd`):** **46 passed, 0 failed** (exit code `0`) across:
  - `1280×720` (`16:9`)
  - `1560×720` (`19.5:9`)
  - `1600×720` (`20:9`)
  - `1024×768` (`4:3` tablet)
  - Verified every touch button (`LEFT`, `RIGHT`, `DRIFT`, `NITRO`, `BRAKE/REV`, `GAS`) and every top HUD panel (`LapPanel`, `CheckpointPanel`, `TimerPanel`, `StatePanel`) stays fully inside screen bounds with safe margins and **zero overlap**.
  - Verified **Nitro** pressed-state visual feedback (`is_held`, `scale < 1.0`, `Input.is_action_pressed("nitro")`) and clean release.

*Note: Physical Android cutout inset values only activate on real mobile hardware (`OS.has_feature("mobile")`); re-export and verify visually on your phone.*

### Manual Android Retesting Instructions
1. Re-export the Android debug APK from Godot (`Project → Export…`) and install it on your Android phone.
2. Rotate your phone **both ways in landscape** (camera cutout on left side, then camera cutout on right side).
3. Verify both **◀** and **▶** steering buttons are completely visible with comfortable margin from the screen edge/cutout.
4. Verify **LAP 1 / 3**, **CP 0 / 6**, **Timer**, and **State** badges are completely visible and do not overlap any touch buttons.
5. Tap and hold **NITRO** to confirm it highlights/scales and releases cleanly (input-only — no boost effect yet).
6. Verify **GAS + ◀ / ▶** multitouch and completing a race still hide touch controls on **RACE COMPLETE!**.

