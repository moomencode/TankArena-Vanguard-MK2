# IMPORTED SOURCE ASSETS — Phase 4 (Enemy Chassis Integration)

List of every source asset copied into the Tank Arena Godot project for this phase, with its in-project path, byte size and SHA-256. The original source files were not modified; each file below is a byte-identical copy of its source (G02 / G03 checks in the QA run).

## Source A — original player tank (turret / cannon donor)

| In-project asset | Source | Bytes | SHA-256 | Notes |
|---|---|---:|---|---|
| `res://assets/player_tank/tank-arena-vanguard-mk2.glb` | original player tank GLB (source A, non-animated Vanguard MK.II) | 1279976 | `69de2aff723f8e7648303562a1330420723639868fe9c2001cf30ac1abd36e02` | untouched copy; 793 mesh nodes, 6,337 indexed triangles, 14 materials, `Tank_Root > Hull / Left_Track_System / Right_Track_System / Turret_Pivot (0,1.94,0) > Turret ... > Cannon_Pivot (0,0.64,1.28, rot x -4 deg) > Cannon` |

The player tank is instanced in the test scene only as `res://scenes/tests/Original_Player_Tank_3D.tscn` (original 2D `PlayerTank.tscn` and all production scenes untouched).

## Temporary enemy turret — independent copy of the player turret/cannon

| In-project asset | Bytes | SHA-256 | Notes |
|---|---:|---|---|
| `res://assets/enemies/turrets/temporary/temporary_enemy_turret.glb` | 524208 | `dc270eece2083ab119060c199293fd73a42f96b34a0395b176e81669a3401a1f` | built by `make_temp_turret.py` from the player GLB `Turret` subtree: glTF root `Turret` (75 nodes, 49 mesh definitions, 63 mesh nodes, 8,026 triangles as counted by Godot, 10 materials, no images); `Cannon_Pivot` renamed `Enemy_Cannon_Pivot`; unnamed nodes renamed `Turret_Part_NN` / `Cannon_Part_NN`; no hull, no tracks, no original `Turret_Pivot`; mounted at (0, 1.94, 0) |
| `res://assets/enemies/turrets/temporary/temporary_enemy_turret.tscn` | - | - | wrapper scene: `Temporary_Enemy_Turret (Node3D) > Enemy_Turret_Pivot (Node3D) > Turret_Model (GLB instance)` |

## Source B — enemy chassis collection (Vanguard_MK2_Chassis_Collection_V1, V2)

| # | Chassis | In-project GLB (`res://assets/enemies/chassis/...`) | Bytes | SHA-256 | Mesh nodes (Godot) | Triangles (Godot) | Bounds W x H x L (m) | Materials | Enemy scene |
|---:|---|---|---:|---|---:|---:|---|---:|---|
| 1 | Light Chassis | `res://assets/enemies/chassis/chassis_01_light/Chassis_01_Light.glb` | 2096632 | `027a04b9c84fea5984bf03982e14d1937f42b0fda9b84ed70fed7a930bf74f99` | - | 36324 | 4.135 x 1.921 x 5.040 | - | `res://scenes/enemies/chassis/enemy_light.tscn` |
| 2 | Medium Chassis | `res://assets/enemies/chassis/chassis_02_medium/Chassis_02_Medium.glb` | 2127960 | `cf0b739e708b16e580d9cd1a8e3dbfdb60da7508ba7c23e6952eec591d363b8e` | - | 36596 | 4.135 x 2.071 x 5.216 | - | `res://scenes/enemies/chassis/enemy_medium.tscn` |
| 3 | Heavy Chassis | `res://assets/enemies/chassis/chassis_03_heavy/Chassis_03_Heavy.glb` | 2163504 | `d4a15a99065692968c21aa206c002752645bb45d7634acfceda68be08d1fc1a9` | - | 36996 | 4.300 x 1.926 x 5.563 | - | `res://scenes/enemies/chassis/enemy_heavy.tscn` |
| 4 | Assault Chassis | `res://assets/enemies/chassis/chassis_04_assault/Chassis_04_Assault.glb` | 2090804 | `6313a0c359c02a5f17beaa48eac42982523d37865f2bf7fa3dca04ccaabc18e1` | - | 36208 | 4.135 x 1.921 x 5.231 | - | `res://scenes/enemies/chassis/enemy_assault.tscn` |
| 5 | Defender Chassis | `res://assets/enemies/chassis/chassis_05_defender/Chassis_05_Defender.glb` | 2211468 | `adacf3accc05d67dc68c5687e8249da9a08c575df701a219d9f8e36f28ca7f5c` | - | 37492 | 4.320 x 2.001 x 5.266 | - | `res://scenes/enemies/chassis/enemy_defender.tscn` |
| 6 | Mobile Chassis | `res://assets/enemies/chassis/chassis_06_mobile/Chassis_06_Mobile.glb` | 2057040 | `9558c98c8c21b96ffad8406c19f0aaa1a0164696cb1a16e05c74ef84f84c9355` | - | 35900 | 4.135 x 1.921 x 5.160 | - | `res://scenes/enemies/chassis/enemy_mobile.tscn` |
| 7 | Artillery-Style Chassis | `res://assets/enemies/chassis/chassis_07_artillery_style/Chassis_07_Artillery_Style.glb` | 2148660 | `5e18ac6d7dd3814dd3975dac8c06b4c0eeaa0648abd552174cfee8b9f3e75ead` | - | 36796 | 4.135 x 2.181 x 5.186 | - | `res://scenes/enemies/chassis/enemy_artillery_style.tscn` |
| 8 | Amphibious-Inspired Chassis | `res://assets/enemies/chassis/chassis_08_amphibious/Chassis_08_Amphibious.glb` | 2015380 | `ac3cd87f31a6ce5fb75923dcbd1ddab771a9b4bbda5ead75d1945897c1f5d56b` | - | 35492 | 4.135 x 1.921 x 5.148 | - | `res://scenes/enemies/chassis/enemy_amphibious.tscn` |
| 9 | Stealth Chassis | `res://assets/enemies/chassis/chassis_09_stealth/Chassis_09_Stealth.glb` | 2007744 | `44af48c363602ce358566db7a5cd99ad0875344ac6694c351569253db83917ec` | - | 35392 | 4.135 x 1.921 x 5.040 | - | `res://scenes/enemies/chassis/enemy_stealth.tscn` |
| 10 | Support Chassis | `res://assets/enemies/chassis/chassis_10_support/Chassis_10_Support.glb` | 2202312 | `b78685e0c3869286e49633b1855037646dbf679a799d0bd15c33d2fc013aadcf` | - | 37360 | 4.160 x 2.196 x 5.490 | - | `res://scenes/enemies/chassis/enemy_support.tscn` |

Manifest kept inside the project: `res://assets/enemies/chassis/CHASSIS_MANIFEST.json` (source collection manifest, unchanged). Imported Godot resources: `.godot/imported/*.scn` generated by `godot --headless --import` (one per GLB, not committed).

