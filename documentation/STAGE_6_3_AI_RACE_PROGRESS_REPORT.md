# Mini Kart Racing — Stage 6.3: AI Lap, Checkpoint & Race Progress Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Mobile  
**Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Architecture Overview

Each AI opponent now has its own completely independent **`AIRaceProgress`** tracker managed by **`RaceManager`**, fed by **dedicated AI-only signals** on `Checkpoint` and `FinishLine`:

- Player signals (`checkpoint_entered`, `finish_line_crossed`) remain strictly `KartController`-only — zero change to player lap counting.
- AI signals (`ai_checkpoint_entered`, `ai_finish_line_crossed`) fire strictly for `AIKartController`, guaranteeing an AI can **never** trigger player checkpoints, player laps, or end the player's race.

---

## 2. Files Created & Modified

### Created
- `mini-kart-racing/scripts/race/ai_race_progress.gd` (`class_name AIRaceProgress extends RefCounted`)
- `documentation/STAGE_6_3_AI_RACE_PROGRESS_REPORT.md` *(this report)*

### Modified
- `mini-kart-racing/scripts/track/checkpoint.gd` — Added `signal ai_checkpoint_entered(index: int, ai_body: Node3D)` emitted strictly when `body is AIKartController`.
- `mini-kart-racing/scripts/track/finish_line.gd` — Added `signal ai_finish_line_crossed(ai_body: Node3D)` emitted strictly when `body is AIKartController`.
- `mini-kart-racing/scripts/race/race_manager.gd` — Added `ai_lap_completed` & `ai_race_finished` signals, `_ai_progress_map`, `register_ai_karts()`, query API (`get_ai_progress()`, `get_all_ai_progress()`, `get_ai_progress_snapshot()`), lifecycle updates (`_begin_race()` → `"RACING"`, `_reset_state_values()` → `reset()`), and `_on_ai_checkpoint_entered` / `_on_ai_finish_line_crossed`.
- `mini-kart-racing/scripts/game/game.gd` — Registered `_ai_karts` with `_race_manager.register_ai_karts(_ai_karts)` right after `_race_manager.setup(...)`.

---

## 3. Checkpoint Validation & Lap Completion Logic

Each `AIRaceProgress` tracks:
- `racer_name`, `current_lap` (`1`), `total_laps` (`3`), `next_checkpoint_index` (`0`), `total_checkpoints`, `completed_checkpoints_total` (`0`), `completed_laps` (`0`), `progress_percent` (`0.0–100.0`), `finished` (`false`), `finish_time` (`-1.0`), and `state` (`"COUNTDOWN"` / `"RACING"` / `"FINISHED"`).

- **Checkpoints (`on_checkpoint_entered`):** Rejects triggers outside `"RACING"`, when `finished`, or when `index != next_checkpoint_index` (no skipping, no wrong order, no duplicates).
- **Finish Line (`on_finish_line_crossed`):** Rejects crossings before all required checkpoints (`next_checkpoint_index < total_checkpoints`). Increments `completed_laps`, resets `next_checkpoint_index = 0`, and on lap 3 marks `finished = true`, `progress_percent = 100.0`, `state = "FINISHED"`, stops the finished AI (`controls_enabled = false`, `current_speed = 0.0`), and emits `ai_race_finished` without affecting the player race.
- **Restart:** `RaceManager._reset_state_values()` resets every AI tracker back to initial state (`lap = 1`, `cp = 0`, `completed_laps = 0`, `finished = false`, `progress = 0.0`, `state = "COUNTDOWN"`) without creating duplicate AI instances.

---

## 4. Automated Test Results (`89 passed, 0 failed`)

1. **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, registered `AIRaceProgress`, `RaceManager`, `Checkpoint`, `FinishLine`).
2. **Stage 6.3 AI Progress Test (`stage6_3_ai_progress_test.gd`):** **17 passed, 0 failed** (exit code `0`):
   - **PASS:** Stage 6.2 spawns 3 AI opponents; initial state verified (`lap 1`, `cp 0`, `completed 0`, `not finished`, `0.0%`, `COUNTDOWN`).
   - **PASS:** Checkpoints ignored during countdown; state transitions to `RACING` on `GO!`.
   - **PASS:** Wrong checkpoint (`0 → 2`) rejected; valid `CP 0` accepted once (no double count).
   - **PASS:** Independent progress (`AI[1]` and `AI[2]` unaffected by `AI[0]`).
   - **PASS:** Early finish-line crossing rejected; sequential `6/6` checkpoints + finish advances `AI[0]` to Lap 2 and resets CP.
   - **PASS:** 3 valid laps finish `AI[0]` (`completed_laps=3`, `100%`, stopped) while player race stays `RACING`.
   - **PASS:** Finished AI cannot complete extra laps.
   - **PASS:** Player lap system still increments cleanly (`Lap 2`).
   - **PASS:** **5 restarts** reset all AI progress cleanly and keep exactly `3` AI karts.
   - **PASS:** Time Trial & Offline Practice remain solo (`0` AI).
3. **Stage 6.2 Regression (`stage6_2_full_test.gd`):** **15 passed, 0 failed** (exit code `0`).
4. **Stage 5 Regression (`stage5_full_audit_test.gd`):** **28 passed, 0 failed** (exit code `0`).
5. **Stage 4 Touch Regression (`stage4_touch_test.gd`):** **29 passed, 0 failed** (exit code `0`).

---

## 5. Known Limitations

- **No live rankings/position HUD (`1st / 4`) yet** — deferred to **Stage 6.4** (data API `get_all_ai_progress()` / `get_ai_progress_snapshot()` is now ready).
- **Physical Android testing** of Stage 6.3 has **not** yet been performed on a device.

---

## 6. Manual Testing Checklist

1. Launch **Quick Race** (`F5` in Godot or export/install APK on Android).
2. Confirm all 3 AI karts race alongside you around Beach Paradise and do **not** increment your lap or checkpoint counter.
3. Let an AI kart finish 3 laps before you (or race 3 laps) and verify your own lap counter, timer, and finish panel remain accurate and unaffected.
4. Restart Quick Race **5 times** (`R` / **Restart Race**) and verify all 3 AI karts reset cleanly to their grid slots without duplicates.
5. Verify **Time Trial** and **Offline Practice** remain solo (`0` AI opponents).
