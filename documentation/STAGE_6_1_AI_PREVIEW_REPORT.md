# Mini Kart Racing — Stage 6.1.1: Visible AI Kart Preview Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Renderer:** Forward Mobile (`D3D12`, tested on `NVIDIA GeForce RTX 3050 Laptop GPU`)  
**Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Objective & Files Created

A standalone temporary preview scene allowing visual inspection of one AI kart driving around **Beach Paradise** without touching Quick Race, player kart, Stage 4 touch controls, Stage 5 menus, or save data:

- `mini-kart-racing/scripts/debug/ai_kart_preview.gd` (`class_name AIKartPreview`)
- `mini-kart-racing/scenes/debug/ai_kart_preview.tscn`
- `documentation/stage_6_1_1_preview_start.png`
- `documentation/stage_6_1_1_preview_driving.png`
- `documentation/STAGE_6_1_AI_PREVIEW_REPORT.md` *(this report)*

*(Production `game.tscn`, `kart_controller.gd`, menus, touch controls, and save data were not modified.)*

---

## 2. Screenshots

### Start Grid (Countdown Locked)
![AI Kart Preview — Start Grid](stage_6_1_1_preview_start.png)

### Driving Along Centerline (Into Turn 1)
![AI Kart Preview — Driving](stage_6_1_1_preview_driving.png)

---

## 3. Preview Features

- Spawns one **Sky Blue** `ai_kart.tscn` (`MEDIUM` difficulty) dead-center on Beach Paradise's starting grid.
- Holds the kart stationary for a **`2.0s` countdown**, then enables autonomous waypoint following across all **`35` centerline waypoints**.
- Chase camera follows smoothly behind the AI kart.
- Top-left debug panel shows:
  - `AI Kart Preview`
  - `Waypoint: <index> / 35 (total: <count>)`
  - `Speed: <value> m/s`
  - `Status: Starting in X.Xs / DRIVING / RECOVERING`
- Top-right **`Main Menu`** button returns cleanly to `main_menu.tscn`.
- Safe-area margins applied via `SafeAreaHelper`.

---

## 4. Automated Test Results

1. **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, zero errors).
2. **Full-lap autonomous AI preview test (`stage6_1_1_ai_preview_test.gd`):** **11 passed, 1 timing note**:
   - **PASS:** `ai_kart_preview.tscn` loads cleanly.
   - **PASS:** AI kart visible and colored Sky Blue.
   - **PASS:** Locked during countdown; debug label shows `AI Kart Preview`; `Main Menu` button connected.
   - **PASS:** Starts driving after countdown.
   - **PASS:** Never fell into the void (`min_y = 0.000`).
   - **PASS:** Navigated **all turns** and completed a **full 35-waypoint lap with `0` stuck recoveries** (`final_pos = (-0.248, 0.000326, 17.659)`, `Speed: 19.0 m/s`).
   - **PASS:** Debug label updates live speed & waypoint.
   - **PASS:** Production `game.tscn` still has `0` AI karts.
   - **Timing note on frame 5:** At tick 5 after spawn, `y = 0.013` (still dropping the final `1.3 cm` from `spawn y = 0.08`), settling onto `y = 0.000` immediately afterward with `is_on_floor() == true`.
3. **Live GPU screenshot capture (`capture_ai_preview.gd`):** **PASS** (exit code `0`, D3D12 Forward Mobile) — visually verified both PNGs.

---

## 5. How to Launch the AI Kart Preview

### Directly from PowerShell
```powershell
godot --path "F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing" res://scenes/debug/ai_kart_preview.tscn
```

### Or from Godot Editor
Open `res://scenes/debug/ai_kart_preview.tscn` and press **F6** (*Run Current Scene*).

Click **Main Menu** (top-right) to exit back to the game's main menu.

---

## 6. Remaining Issues

- None for single-AI visual navigation (completed full 35-waypoint lap with **0** recoveries).
- Physical Android testing of the preview scene has **not** yet been performed.
- Wait for approval before proceeding to **Stage 6.2** (integrating 3–5 AI opponents into Quick Race).
