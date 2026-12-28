# Mini Kart Racing

A professional, Android-first **3D arcade kart racing game** built with **Godot 4.8 Stable** and **GDScript**.

---

## Game Objectives

- Deliver tight, responsive arcade kart handling tuned for **Android touch controls** (landscape orientation).
- Build stylized, mobile-optimized **3D tracks and karts** authored in **Blender 5.3.1**.
- Target smooth performance on mid-range Android devices using Godot's **Mobile** renderer and **Jolt Physics**.
- Lay a clean, scalable architectural foundation ready for future single-player, AI, and multiplayer features.

---

## Technology Stack

| Layer | Technology |
| :--- | :--- |
| **Game Engine** | Godot `4.8.stable.official.6b1d9928d` |
| **Programming Language** | GDScript |
| **Renderer** | Mobile (`renderer/rendering_method="mobile"`) |
| **3D Physics Engine** | Jolt Physics |
| **Target Platform** | Android (Landscape, `1280×720` base viewport, `canvas_items` / `expand`) |
| **3D Asset Pipeline** | Blender `5.3.1` |
| **Version Control** | Git `2.56.0.windows.4` |
| **Android Tooling** | Android Studio (`AI-262`), Android SDK (`build-tools 36.0.0`, `ndk 28.2.13676358`, `adb`) |

---

## Project Structure

```text
mini kart racing/
├── mini-kart-racing/                 # Godot 4.8 project root (contains project.godot)
│   ├── project.godot                 # Engine configuration (Mobile renderer, Android Landscape)
│   ├── icon.svg                      # Project icon
│   ├── .editorconfig
│   ├── .gitattributes
│   └── .gitignore
├── assets/                           # Raw/source assets (outside Godot import tree until needed)
│   ├── models/
│   ├── materials/
│   ├── textures/
│   ├── audio/
│   ├── fonts/
│   └── ui/
├── documentation/                    # Architecture, structure, and stage reports
│   ├── PROJECT_STRUCTURE.md
│   └── STAGE_1_PROJECT_INITIALIZATION_REPORT.md
├── Mini_Kart_Racing_Documentation/   # Preserved Stage 1 environment inspection report
│   └── STAGE_1_ENVIRONMENT_REPORT.md
├── tests/                            # Future automated and manual test harnesses
├── tools/
│   └── Godot/                        # Local Godot 4.8 executables (gitignored)
├── .gitignore                        # Root Git ignore rules
└── README.md
```

See [documentation/PROJECT_STRUCTURE.md](documentation/PROJECT_STRUCTURE.md) for details on every folder.

---

## Godot Version

- **Required:** Godot `4.8.stable` (Standard, GDScript build)
- **Installed locally:** `tools/Godot/Godot_v4.8-stable_win64.exe` (console: `Godot_v4.8-stable_win64_console.exe`)

---

## Development Roadmap

- **Stage 1 (Current):** Environment inspection, Godot 4.8 project initialization, Android Mobile renderer setup, Git initialization, and documentation.
- **Stage 2 (Planned):** Core architecture, folder conventions inside `mini-kart-racing/`, input mapping for Android landscape touch, and main menu/scene flow.
- **Stage 3 (Planned):** Prototype kart physics, camera rig, and graybox test track.
- **Stage 4 (Planned):** Blender 3D kart & track asset pipeline, mobile shading/lighting optimization, audio, and HUD.
- **Stage 5 (Planned):** Android export templates, APK/AAB build pipeline, device testing, and performance profiling.
- **Stage 6 (Planned):** AI racers, race modes, and multiplayer backend architecture (when decided).

---

## How to Open the Godot Project

### Option 1 — Godot Project Manager (GUI)
1. Launch `tools/Godot/Godot_v4.8-stable_win64.exe` (or run `godot` in PowerShell).
2. Click **Import**.
3. Browse to and select:
   ```text
   F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing\project.godot
   ```
4. Click **Import & Edit**.

### Option 2 — From PowerShell
```powershell
godot --editor --path "F:\PROJECTs\Personal Project\antigravity\Game\mini kart racing\mini-kart-racing"
```
