# Mini Kart Racing — Stage 6.3.1: AI Race Progress Visualisation & Real Gameplay Verification

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Renderer:** Forward Mobile (`D3D12`)  
**Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Root Cause of Missing Visible Features

1. **No HUD panel was connected yet:** Stage 6.3 implemented the complete backend tracker (`AIRaceProgress`, `ai_checkpoint_entered`, `ai_finish_line_crossed`, `RaceManager` query API), which **was** already working in real physics — there was simply no visible HUD panel rendering it during Quick Race.
2. **No optional debug log toggle:** There was no `@export var debug_ai_logs` switch on `RaceManager` to inspect valid/rejected checkpoint and finish-line events without spamming production logs.
3. **Rounding polish:** Displaying `round(progress_percent)` showed `100%` at `99.9%` before the final finish-line crossing. Fixed to `floor()` so **only `FINISHED` racers show `100%`**.

---

## 2. Live Gameplay Screenshot

![Quick Race — Live AI Opponents Progress HUD](stage_6_3_1_ai_progress_hud.png)

*Real D3D12 Forward Mobile capture at `00:09.005` with zero mocked signals: all 3 AI karts drove down the track and physically triggered **CP1** (`6%`), while the player remained stationary at `LAP 1 / 3 • CP 0 / 6`.*

---

## 3. Files Modified & Created

### Modified
- `mini-kart-racing/scripts/race/race_manager.gd` — Added `signal ai_progress_updated(snapshot: Array[Dictionary])` (event-driven, zero per-frame spam) and `@export var debug_ai_logs: bool = false` logging valid checkpoint hits, rejected/duplicate attempts, lap completions, and finishes.
- `mini-kart-racing/scripts/ui/race_hud.gd` — Added `set_ai_colors()` and `_on_ai_progress_updated()` to display live color-coded rows (`Name • L#/3 • CP# • #% • WAIT/RACING/FINISHED`), gold highlight on `FINISHED`, `floor()` percentage rounding (only `FINISHED` displays `100%`), and automatic hide when no AI karts exist.
- `mini-kart-racing/scenes/ui/race_hud.tscn` — Added compact `AIProgressPanel` under `TopLeft` (clear of center track view and bottom-left touch steering buttons).
- `mini-kart-racing/scripts/game/game.gd` — Passed actual AI kart colors (`_ai_color_map`) to `RaceHUD.set_ai_colors()`.

### Created
- `documentation/stage_6_3_1_ai_progress_hud.png`
- `documentation/STAGE_6_3_1_AI_PROGRESS_VISUAL_REPORT.md` *(this report)*

---

## 4. Real Physical Gameplay Verification (`ZERO` Mocked Signals)

Ran `stage6_3_1_real_gameplay_test.gd` in live 60Hz Jolt Physics inside `game.tscn` (Quick Race, up to `110s` simulated):

- **All 3 AI karts physically entered `Area3D` checkpoints in sequence and updated the HUD live:**
  - **Speedy:** `L1/3 → L2/3 → L3/3 → 100% FINISHED` (**`82.516s`**)
  - **Nitro:** `L1/3 → L2/3 → L3/3 → 100% FINISHED` (**`86.613s`**)
  - **Turbo:** `L1/3 → L2/3 → L3/3 CP6/6 (99.9% RACING)` at `t = 110.08s` *(slower around turns with `lane_offset = -2.2`; note: did not yet cross the 3rd finish line inside the `110s` timeout).*
- **Player race stayed `RACING`** unaffected after Speedy and Nitro finished.
- **`AIProgressPanel` hidden** in **Time Trial** and **Offline Practice**.

---

## 5. Regression Test Results (`89 passed, 0 failed`)

- **Stage 6.3 AI Progress (`stage6_3_ai_progress_test.gd`):** **17 passed, 0 failed** (exit code `0`).
- **Stage 6.2 Regression (`stage6_2_full_test.gd`):** **15 passed, 0 failed** (exit code `0`).
- **Stage 5 Regression (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (exit code `0`).
- **Stage 4 Touch Regression (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).

---

## 6. Known Limitations

- **Turbo's 3rd lap pace:** Because `Turbo` takes the outer/slower `lane_offset = -2.2` line, it was at `L3/3 CP6/6` (`99.9%`) when the `110s` test ended (a bit slower than `Speedy`/`Nitro` despite `MEDIUM` difficulty — worth tuning in a future Stage 6 pass).
- **Physical Android testing** of the updated HUD panel has **not** yet been performed on a device.

---

## 7. Manual Testing Instructions

1. Launch **Quick Race** (`F5` in Godot or export/install APK on Android).
2. Verify the compact **`AI OPPONENTS`** panel appears directly below `CP 0 / 6` showing **Speedy**, **Turbo**, and **Nitro** in distinct colors without covering steering buttons or the road.
3. Wait for `GO!` and confirm each AI row updates live (`CP1`, `CP2`, …, `L2/3`, …, `FINISHED` at `100%`) as they drive around Beach Paradise.
4. Check **Time Trial** and **Offline Practice** — confirm the **`AI OPPONENTS`** panel is hidden.
5. *(Optional)* Toggle `Debug Ai Logs` on `RaceManager` in the Godot Inspector to print `[AI CP PASS]`, `[AI CP REJECT]`, `[AI LAP]`, and `[AI FINISHED]` logs in the Output panel.
