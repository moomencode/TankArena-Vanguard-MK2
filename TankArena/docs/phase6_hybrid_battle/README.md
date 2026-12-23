# Phase 6 (corrected) — 2D battle map + 3D tank models (hybrid simulation)

Isolated test scene: `res://scenes/tests/Tank_Battle_Simulation.tscn`

Run (interactive, human control):

```
Godot_v4.7.2-stable_win64_console.exe --path D:/TANK_ARENA_/TankArena res://scenes/tests/Tank_Battle_Simulation.tscn
```

Run (auto-pilot QA / demo / screenshots):

```
Godot_v4.7.2-stable_win64_console.exe --path . res://scenes/tests/Tank_Battle_Simulation.tscn -- --auto --shots --qa-out=<dir> --sim-seconds=55
```

## 1. Which 2D map is used

- Scene: production `res://scenes/levels/LevelRoot.tscn` (level data: `resources/levels/level_01.json`).
- Type: `Node2D` with 5 `TileMapLayer`s (24 x 15 cells, 48 px = 4.8 m, 1152 x 720 px, 10 px = 1 m),
  Sprite2D props, Decals / effects_layer / projectiles_layer / shadows_layer.
- The test scene instances `LevelRoot.tscn` under `MapRoot` unchanged (no tile, prop, material or
  layout edits). Only two runtime actions on the instance: its wave/process loops are stopped and its
  production `player` child is detached so the old 2D tank does not appear.
- QA H01 measures the instance: 360 ground tiles, 74 wall tiles, 12 props, 0 3D mesh nodes inside the map.

## 2. How the 3D tanks are shown over the 2D map

Two layers in the same test scene, no production system changed:

| Layer | Content |
|---|---|
| 0 (root Node2D) | The real 2D map + 2D `Camera2D` (follows the player, zoom 1.0; `C` = whole-map overview, zoom 0.74) + 2D HUD/shadows/shells/ExplosionFx |
| 1 (`CanvasLayer`) | `SubViewportContainer` (stretch, full rect) -> `SubViewport` (`own_world_3d = true`, `transparent_bg = true`) with an orthographic `Camera3D` and the 3D tanks only |

- The SubViewport background is transparent, so the 2D map shows through and the 3D tanks are
  composited on top.
- Coordinate link: 3D metres (x, z) = 2D pixels (x, z) / 10. Every frame the orthographic 3D camera
  copies the 2D camera view: straight top-down (pitch 90 deg), `size = viewport_h / (10 * zoom)`,
  positioned above the 2D camera screen centre. Ground mapping is identical for both layers.
- Measured alignment error between 2D map pixel coordinates and the 3D projection: 0.000 px (max),
  tolerance 1.5 px.
- 3D physics runs on the same plane: an invisible ground plane, boundary and obstacle colliders
  and an `AStarGrid2D` (24 x 15, cell 4.8 m, blocked cells `# W T R S C B`) are built from
  `level_01.json`, so tanks keep to the 2D map layout.

## 3. Tanks (real 3D assets, read-only)

- Player: `assets/player_tank/tank-arena-vanguard-mk2.glb` — 793 mesh nodes, 103,098 triangles, 14 materials.
- 10 enemies: all 10 chassis variants from `assets/enemies/chassis/` (Heavy = Revision 02 GLB,
  `Vanguard_Heavy_Chassis_Revision_02.glb`: 3 chassis mesh nodes, 20 textured surfaces, 11 materials)
  plus the existing temporary enemy turret/cannon assembly (63 mesh nodes on each enemy).
- No original model, material or chassis revision was edited.

## 4. Controls

- `W/S` drive, `A/D` hull turn
- Mouse cursor: turret follows the 2D map point under the cursor (cannon elevates to it)
- `Q/E` turret left/right, `R/F` cannon up/down (manual, used with the motion test)
- `LMB / Space`: fire
- `C`: camera FOLLOW / MAP overview
- `Enter`: restart after battle over, `Esc`: quit

## 5. Combat

- Enemy AI: detection (range + line of sight), A* path navigation, anchor/flank movement around the
  player, stuck recovery, independent turret yaw and cannon elevation, fire when aligned.
- Shells: 2D shells (`battle_projectile_2d.gd`) travelling in the 2D map plane, 10 px = 1 m;
  player 560 px/s / 35 damage, enemies 430 px/s / 3..11 damage; hit test vs opposing tank radius
  (enemy 23 px, player 24 px); wall/water cells stop shells.
- Health, damage, destroyed state (burnt 3D wreck that stays on the map), 2D effects via the
  production `ExplosionFx` (muzzle flash, impact, small explosion, explosion, crater decals on the
  map `Decals` layer), 3D blackened material for wrecks.
- Victory when all 10 enemies are destroyed; defeat when the player HP reaches 0.

## 6. QA results (measured, same build)

Three runs of the same scene, all `passed=19 failed=0 total=19`:

| Run | Result | Notes |
|---|---|---|
| Windowed 960x540 + screenshots | 19/19 | victory at 33.85 s, player HP 154/300, avg FPS 82.5, physics 6.71 ms, process 32.48 ms, draw calls max 4301, primitives max 302,160 |
| Headless `--auto` | 19/19 | victory at 31.20 s simulation time, player HP 174/300, avg physics 14.31 ms |
| Movie Maker (`--fixed-fps 30 --write-movie`) | 19/19 | victory at 27.56 s, 977 frames = 32.6 s video, includes the victory banner |

Windowed statistics (windowed JSON): player 30 shots / 25 hits / 875 damage; enemies 37 shots /
35 hits / 146 damage to player; enemy shells hit 25 of 30 player shells hit tanks; 7 world impacts;
2D FX: muzzle 67, impact 67, explosion 20, destruction 10, 30 crater decals.

Checks (H01..H19): map is the production 2D level, real 3D models present, 10 enemies spawned on the
floor inside the map, 10/10 enemies moved > 2.5 m, player turret +60.00 / -30.00 deg with hull yaw
change 0.0000 deg and model displacement 0.00000 m, cannon +18.00 / -6.00 deg, 10/10 enemy turrets
rotated > 25 deg, 10/10 enemy cannons aimed (<= 8 deg error) and elevated, enemies fired, player
moved / fired / hit, hits both ways, health and damage, destruction with burnt wrecks, 2D effects,
A* navigation used, 0.000 px alignment, performance, battle decided (victory), production player
removed from the map instance.

Detail: `qa/windowed_battle_sim_qa.json`, `qa/headless_battle_sim_qa.json`,
`qa/movie_battle_sim_qa.json`, run logs in `qa/`.

## 7. Files

Test-only files (all new, nothing in production touched):

- `scenes/tests/Tank_Battle_Simulation.tscn`
- `scripts/tests/battle_sim_hybrid.gd` — scene controller, QA H01..H19, auto-pilot, camera sync, screenshots
- `scripts/tests/hybrid_map_nav.gd` — `HybridMapNav`: colliders + AStarGrid2D from `level_01.json`
- `scripts/tests/battle_projectile_2d.gd` — `BattleProjectile2D`
- `scripts/tests/battle_fx.gd` — 2D FX helpers over `ExplosionFx` + 3D burn
- `scripts/tests/battle_player_tank.gd`, `battle_enemy_ai.gd`, `battle_hud.gd` — battle components
- `docs/phase6_hybrid_battle/` — this report, 10 screenshots, 3 QA JSON/log sets, video

Production scene `Main.tscn`, `LevelRoot.tscn`, `level_01.json`, 2D assets, tank models and chassis
revisions were not edited by this phase. (The worktree already contained unrelated earlier
modifications to some production scripts before this phase; they were left as they were.)

## 8. Known limits / not verified

- Interactive play (keyboard/mouse) was not driven by a human or synthetic input in this session;
  the interactive path was only launched to confirm the scene starts and opens the window.
- Headless exit prints `1 resources still in use at exit` (static caches); it does not affect results.
- The 2D warning about non-equal opposite anchors comes from the full-rect `SubViewportContainer`
  being sized every frame by the controller; it does not affect layout.
- The camera is straight top-down (90 deg), like the 2D game, so cannon elevation is visible only as
  the cannon group moving/tilting (QA measures +18 / -6 deg), not as a side profile.
- Screen recording is AVI (MJPEG, 960x540, 30 fps, ~115 MB); no ffmpeg was available to convert it.
