# Mini Kart Racing — Bug Fix: Garage Kart Color Not Applied in Race

**Date:** 2026-12-28  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Language:** Typed GDScript  
**Renderer:** Forward Mobile (`D3D12`)  
**Physics:** Jolt Physics  
**Git Actions:** None (no commit or push performed).

---

## 1. Root Cause

In `mini-kart-racing/scenes/kart/kart.tscn`, the instanced visual model child node had a **typo in its node name**:

```ini
[node name="Visualsd" parent="." unique_id=986330348 instance=ExtResource("2_visual")]
```

Because `GameData.apply_kart_color()` looked up `Visuals/Body/Chassis`, `Visuals/Body/Nose`, `Visuals/Body/LeftSidePod`, `Visuals/Body/RightSidePod`, and `Visuals/Body/Spoiler/Wing`, every `get_node_or_null()` call silently returned `null` on the racing `kart.tscn` — leaving the player kart stuck on its default red material even though `garage.tscn` and `main_menu.tscn` (both named `Visuals`) updated properly.

---

## 2. Files Inspected & Modified

### Inspected
- `scripts/data/game_data.gd`
- `scripts/ui/garage.gd`
- `scripts/game/game.gd`
- `scripts/kart/kart_controller.gd`
- `scenes/kart/kart.tscn`
- `scenes/kart/kart_visual.tscn`
- `scripts/race/race_manager.gd`

### Modified
- `mini-kart-racing/scenes/kart/kart.tscn` — Renamed **`Visualsd` → `Visuals`** and updated its `front_left_pivot`, `front_right_pivot`, `wheel_meshes`, and `steering_wheel_node` `NodePath`s accordingly.
- `mini-kart-racing/scripts/data/game_data.gd` — Hardened `apply_kart_color()` to look up `Visuals` explicitly and emit `push_warning()` if missing so a node-name typo can never silently fail again.

### Created
- `documentation/bug_fix_color_1_garage.png`
- `documentation/bug_fix_color_2_quick_race.png`
- `documentation/BUG_FIX_GARAGE_KART_COLOR_SYNC_REPORT.md` *(this report)*

*(No changes to Garage UI design, kart physics, ranking logic, touch controls, or AI color assignment.)*

---

## 3. Visual Proof (Real D3D12 Forward Mobile Screenshots)

### Garage — Sky Blue (`#1e90ff`) Selected
![Garage Sky Blue](bug_fix_color_1_garage.png)

### Quick Race — Player Kart Sky Blue, AI Distinct (`Speedy` Red, `Turbo` Orange fallback, `Nitro` Green)
![Quick Race Sky Blue Player](bug_fix_color_2_quick_race.png)

---

## 4. Automated & Regression Test Results (`147 passed, 0 failed`)

- **Headless editor scan (`--headless --editor --path mini-kart-racing --quit`):** **PASS** (exit code `0`, zero errors).
- **All-Color Sync Test (`bug_fix_kart_color_test.gd` — all 6 palette colors × Garage / JSON reload / Main Menu / Quick Race + distinct AI / Restart / Time Trial / Offline Practice):** **42 passed, 0 failed** (exit code `0`).
- **Stage 6.4 Ranking:** **16 passed, 0 failed**.
- **Stage 6.3 AI Progress:** **17 passed, 0 failed**.
- **Stage 6.2 Quick Race AI:** **15 passed, 0 failed**.
- **Stage 5 Full Audit:** **28 passed, 0 failed**.
- **Stage 4 Touch Regression:** **29 passed, 0 failed**.
- **Android Debug APK Export:** **PASS** (exit code `0`, aligned, signed with `apksigner.bat`: `mini-kart-racing/Mini Kart Racing.apk`).

---

## 5. Remaining Limitations

- Physical Android testing of the rebuilt APK has **not** yet been performed on a device.
