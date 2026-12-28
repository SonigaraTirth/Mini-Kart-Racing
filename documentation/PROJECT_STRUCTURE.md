# Project Structure — Mini Kart Racing

This document describes the purpose of every directory and root file in the **Mini Kart Racing** workspace.

---

## Workspace Layout

### `mini-kart-racing/`
The active **Godot 4.8** project directory. This was created in Godot and preserved/reconfigured in Stage 1 for Android-first 3D development using the **Mobile** renderer and **Landscape** orientation.
- `project.godot` — Main Godot configuration file (`config_version=5`, name `"Mini Kart Racing"`, `Mobile` renderer, `Jolt Physics`, Android landscape orientation).
- `icon.svg` — Default project icon (with `icon.svg.import` import metadata).
- `.editorconfig`, `.gitattributes`, `.gitignore` — Godot-generated project defaults.
- `.godot/` — Auto-generated engine cache, shader cache, and imported resources (**gitignored**).

### `assets/`
Top-level source asset workspace (kept outside the Godot project until assets are exported/optimized for import, keeping Blender files and raw sources organized):
- `assets/models/` — Raw 3D source files (e.g., `.blend` files) and exported `.glb`/`.gltf` meshes for karts, tracks, and props.
- `assets/materials/` — Shared material references and authoring templates.
- `assets/textures/` — Source texture sheets, PBR maps, and atlases.
- `assets/audio/` — Source sound effects (engine loops, drifts, impacts, UI) and music tracks.
- `assets/fonts/` — Licensed font source files (`.ttf`/`.otf`) and font licenses.
- `assets/ui/` — Source UI mockups, vector icons (`.svg`), sprites, and touch control graphics.

### `documentation/`
Project engineering documentation and stage reports:
- `PROJECT_STRUCTURE.md` — This folder reference.
- `STAGE_1_PROJECT_INITIALIZATION_REPORT.md` — Summary and validation results for Stage 1 project initialization.

### `Mini_Kart_Racing_Documentation/`
Preserved folder created during the initial read-only environment inspection:
- `STAGE_1_ENVIRONMENT_REPORT.md` — Initial hardware, SDK, and tool audit.

### `tests/`
Reserved for future automated GDScript unit/integration tests, physics benchmarks, and manual QA checklists.

### `tools/`
Local development utilities:
- `tools/Godot/` — Local Godot `4.8.stable` Windows executables and `godot.cmd` wrapper. **Ignored by Git** to avoid committing large binaries.

---

## Root Files

- `.gitignore` — Excludes Godot caches (`.godot/`, `.import/`), Android build outputs (`*.apk`, `*.aab`, `.gradle/`, keystores), temporary files, `.idea/` IDE metadata, OS junk, logs, and `tools/Godot/`.
- `README.md` — Project overview, tech stack, roadmap, and quick-start instructions.
