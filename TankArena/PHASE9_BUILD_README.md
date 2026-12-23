# Tank Arena — Claude Phase 9 Winning Build

## Project identity

- **Project:** Tank Arena — Claude Phase 9 Winning Build
- **Engine:** Godot 4.7.2 (GL Compatibility)
- **Entry file:** `TankArena/project.godot`
- **Prototype scene:** `res://scenes/3d_prototype/Phase9_3D_Tank_Test.tscn`
- **Repository:** https://github.com/moomencode/TankArena-Vanguard-MK2
- **Branch:** `agent/phase-9-claude-winning-build-20261224`
- **Source archive:** `tank-arena-phase-9.zip` (140,417,640 bytes, SHA-256 `ed6caea641b7a32185539d763ccdbed0131fc1062d2932c9d031407a03053e4c`)
- **Upload date:** 2026-12-23

This is a **Phase 9 prototype**, not a final production-ready release.

## What is in this directory

`TankArena/` is the complete Godot project. Its root contains `project.godot`.

The uploaded tree is the Claude Phase 9 project folder. Relative to the archive
extraction it also contains the Phase 9 stabilization repairs and the PNG assets
that the archive `.import` files referenced but did not ship:
- 361 restored PNG files (UI button/panel/hud textures, `icon.png` and the
  `experiments/map01_open_grassland` reference images) that already had
  `.import` files in the archive.
- 6 repaired scripts: `scripts/player/player_tank.gd`,
  `ui/scripts/ui_theme.gd`, `scripts/enemies/enemy_tank.gd`,
  `scripts/3d/mount/tank_catalog_3d.gd`, `scripts/3d/mount/turret_mount_3d.gd`,
  `tests/test_runner.gd`.
- 10 localization `.translation` files and 1 `.uid` file that were present in
  the source working copy.

No 3D model was replaced or regenerated. All 23 GLB files are the original files.

### Inventory summary

| Type | Count |
|---|---:|
| Total files in `TankArena/` (including this README) | 2,281 |
| Total size | ~171.5 MiB |
| GLB 3D models | 23 |
| glTF 3D models | 10 |
| PNG images | 838 |
| WAV audio | 16 |
| TTF fonts | 2 |
| GDScript files (`.gd`) | 102 |
| Godot scenes (`.tscn`) | 124 |
| Godot resources (`.tres`) | 1 |
| Import metadata (`.import`) | 891 |
| JSON data files | 61 |
| Markdown docs | 70 |

- No file is larger than 10 MiB. The largest single file is below 7 MiB.
- Git LFS is **not** used.
- `.godot/` (generated import cache) and the temporary review probe folder
  `_repair_tools/` are excluded from the upload.

## How to download and open

1. Clone the repository and check out the branch:
   ```
   git clone https://github.com/moomencode/TankArena-Vanguard-MK2.git
   cd TankArena-Vanguard-MK2
   git checkout agent/phase-9-claude-winning-build-20261224
   ```
2. Open Godot 4.7.2 and import `TankArena/project.godot`.
   The project opens its main scene `res://scenes/main/Main.tscn` (the 2D game).
3. To open the Phase 9 3D prototype, open
   `res://scenes/3d_prototype/Phase9_3D_Tank_Test.tscn` and run that scene.

### Prototype controls

- `W` / `S` (or arrow up/down): drive the hull
- `A` / `D` (or arrow left/right): turn the hull
- `Q` / `E`: turret azimuth
- `R` / `F`: cannon elevation (prototype limits -8° to +20°)
- `Space`: placeholder projectile
- `F1`: toggle debug overlay
- Right mouse drag: orbit camera; mouse wheel: zoom; `C`: reset camera

## Known Phase 9 limitations

- The 3D prototype is a separate scene. The project's main scene is still the 2D game.
- The default prototype shows one configuration: `Chassis_03_Heavy` with `turret_01`.
- Cannon elevation limits are prototype defaults, not measured mechanical limits.
- Muzzle points for `turret_03` and `turret_04` are provisional.
- Several asymmetric turrets keep a `WARN` audit status (bore or mass off the
  centreline). `turret_10` keeps its WARN asset note, and its mount now aims along
  the measured barrel axis (`bore_base` in the catalog; GLB unchanged).
- The projectile, HUD and debug overlay are placeholder prototype features, not
  gameplay systems.
- Legacy 2D tests and Phase 9 3D tests pass in the repaired source working copy;
  re-run them after opening the project on another machine if needed.
