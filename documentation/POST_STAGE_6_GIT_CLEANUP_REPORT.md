# Mini Kart Racing — Post-Stage 6 Git Cleanup Report

**Date:** 2026-12-29  
**Current Commit:** `c0709783c28e4ddf6c407029cacb778f28c40958` (`c070978 Complete Stage 6 AI racing system`)  
**Branch Sync:** Local `main` is up to date with `origin/main`.  
**New Commits Created:** None.

---

## 1. File 1 — `mini-kart-racing/Mini Kart Racing.apk.idsig`

- **Git tracking status (`git ls-files`):** **TRACKED** (committed in an earlier stage before `*.apk.idsig` was added to `.gitignore`).
- **`.gitignore` status (`git check-ignore -v --no-index`):** **MATCHED** by `.gitignore:22:*.apk.idsig`.
- **File nature:** Generated Android APK signature sidecar artifact produced by Godot's Android export / `apksigner.bat`.
- **Action performed:** **Left intact (not deleted)** because the safety rule specifies removing it only if *untracked and ignored*. To stop tracking it permanently in a future approved cleanup commit, run:
  ```powershell
  git rm --cached "mini-kart-racing/Mini Kart Racing.apk.idsig"
  ```
- **Actual APK:** `mini-kart-racing/Mini Kart Racing.apk` was **not** touched or deleted.

---

## 2. File 2 — `mini-kart-racing/scenes/tracks/test_arena.tscn`

- **Diff inspection:**
  - Scene UID changed: `uid://c8testarena001` → `uid://bcr6hsutx1ab5` (Godot editor resave).
  - `SubResource` blocks reordered & `unique_id=...` attributes added to all nodes (Godot editor resave).
  - `Mesh_Ground` Z size changed: `140` → `117.95264` (`Shape_Ground` remained `140`).
  - `Ground/MeshInstance3D` position shifted: `(0, -0.5, 0)` → `(0, -0.5, 11.023682)` — note `117.95264 + 2 × 11.023682 = 140.000004`, confirming an accidental 3D gizmo drag on the mesh edge.
  - Zero added/removed nodes, scripts, or intentional gameplay changes.
- **References:** Only referenced in `.godot/uid_cache.bin` (unused by active `BeachParadise` race scene).
- **Action performed:** **Restored to `HEAD`** via `git restore --source=HEAD -- "mini-kart-racing/scenes/tracks/test_arena.tscn"`.

---

## 3. Final Verification Output

```text
=== git log -1 --oneline ===
c070978 Complete Stage 6 AI racing system

=== git status ===
On branch main
Your branch is up to date with 'origin/main'.

Changes not staged for commit:
	modified:   mini-kart-racing/Mini Kart Racing.apk.idsig

no changes added to commit (use "git add" and/or "git commit -a")

=== git diff --cached ===
(empty)
```
