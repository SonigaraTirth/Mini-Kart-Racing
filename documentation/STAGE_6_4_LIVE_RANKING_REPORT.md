# Mini Kart Racing — Stage 6.4: Live Race Ranking & Position System Report

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile (`D3D12`)  
**Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Initial Code Audit Summary

- Player progress already existed in `RaceManager` (`current_lap`, `total_laps`, `next_checkpoint_index`, `total_checkpoints`, `race_time`, `state`).
- AI progress already existed in `AIRaceProgress` + `RaceManager._ai_progress_map` (`ai_id`, `racer_name`, `current_lap`, `completed_laps`, `next_checkpoint_index`, `progress_percent`, `finished`, `finish_time`, `state`).
- **Missing before Stage 6.4:** unified player+AI ranking calculation, distance-to-next-checkpoint tie-breaker for live overtakes, `POSITION: X / 4` badge, compact live `RACE POSITION` panel, and 4-racer final standings table on the results screen.

---

## 2. Ranking Architecture & Comparison Rules

Implemented centrally inside `RaceManager` (`_compute_rankings()`, `get_rankings()`, `get_player_position()`, `get_total_racers()`, `signal rankings_updated`).

**Strict deterministic priority (no speed-only/random/hardcoded ranking):**
1. **Finished racers** always rank ahead of unfinished racers.
2. Among **finished racers**: lower actual **`finish_time`** first.
3. Among **unfinished racers**: higher **`completed_laps`** first.
4. Higher **`next_checkpoint_index`** first.
5. Before `GO!` (`IDLE`/`COUNTDOWN`): preserve exact starting grid order (`P1` Player, `P2` Speedy, `P3` Turbo, `P4` Nitro).
6. During `RACING`: smaller **distance to the next checkpoint** (`0.25m` hysteresis to prevent side-by-side flicker), with stable `sort_order` tie-breaker.

Updates emit immediately on checkpoint/lap/finish/start/restart events and every `0.15s` during `RACING` for smooth live overtaking without excessive mobile CPU load.

---

## 3. Files Modified & Created

### Modified
- `mini-kart-racing/scripts/race/race_manager.gd` — Added player finish/lap fields, `set_player_display_name()`, `get_rankings()`, `get_player_position()`, `get_total_racers()`, `_compute_rankings()`, `_recompute_and_emit_rankings()`, and `signal rankings_updated`.
- `mini-kart-racing/scripts/game/game.gd` — Passes `GameData.player_name` to `_race_manager.set_player_display_name()`.
- `mini-kart-racing/scripts/ui/race_hud.gd` & `scenes/ui/race_hud.tscn` — Added prominent **`POSITION: X / 4`** badge (with subtle scale pop animation on overtake), compact **`RACE POSITION`** panel, and **4-racer Final Standings** table inside `FinishPanel` (hidden in Time Trial & Offline Practice).

### Created
- `documentation/stage_6_4_1_countdown_rank.png`
- `documentation/stage_6_4_2_midrace_rank.png`
- `documentation/stage_6_4_3_results_standings.png`
- `documentation/STAGE_6_4_LIVE_RANKING_REPORT.md` *(this report)*

---

## 4. Gameplay Screenshots (Real D3D12 Forward Mobile)

### 1. Countdown (`POSITION: 1 / 4`, Exact Starting Grid Order)
![Countdown Ranking](stage_6_4_1_countdown_rank.png)

### 2. Mid-Race (`00:09.011` — Real AI CP1 Passes Drop Player to `POSITION: 4 / 4`)
![Mid-Race Live Ranking](stage_6_4_2_midrace_rank.png)

### 3. Final Results Screen (All 4 Racers & Standings Table)
![Final Standings Results Screen](stage_6_4_3_results_standings.png)

---

## 5. Automated & Regression Test Results (`105 passed, 0 failed`)

- **Stage 6.4 Ranking Test (`stage6_4_ranking_test.gd`):** **16 passed, 0 failed** (exit code `0`) — 4 racers registered, player included, P1 at start, live panel visible in Quick Race, Turbo takes P1 after CP1, player overtakes back to P1, finished AI ordered by finish time ahead of unfinished player, AI finish doesn't end player race, player finish P3 + Results screen shows `Final Position: 3 / 4` and 4 standings rows, deterministic equal-progress order, 5 restarts reset cleanly with 4 racers, Time Trial & Offline Practice hide ranking panel.
- **Stage 6.3 AI Progress:** **17 passed, 0 failed**
- **Stage 6.2 Quick Race AI:** **15 passed, 0 failed**
- **Stage 5 Full Audit:** **28 passed, 0 failed**
- **Stage 4 Touch Regression:** **29 passed, 0 failed**
- **Android Debug APK Export:** **PASS** (exit code `0`, aligned, signed with `apksigner.bat`, and verified: `mini-kart-racing/Mini Kart Racing.apk`).

---

## 6. Known Limitations & Manual Testing Checklist

- **Physical Android testing** of the live ranking panel and results standings has **not** yet been performed on a device.
- Install `mini-kart-racing/Mini Kart Racing.apk` (or press **F5** in Godot):
  1. Launch **Quick Race** — confirm **`POSITION: 1 / 4`** and **`RACE POSITION`** panel sit cleanly on the right side without covering touch buttons.
  2. Start racing and overtake AI karts — confirm position updates smoothly with the subtle pop animation.
  3. Complete 3 laps — confirm **`RACE COMPLETE!`** shows **Final Position** and all **4 racers** with laps & finish time / `RACING`.
  4. Verify **Restart Race** / **`R`** resets ranking cleanly to `P1 / 4`.
  5. Verify **Time Trial** and **Offline Practice** hide both `POSITION` and `RACE POSITION`.
