class_name EnemyChassisCatalog
extends RefCounted
## Phase 4 enemy chassis integration: single table for the ten Vanguard MK.II chassis variants
## (source: Vanguard_MK2_Chassis_Collection_V1) and the files they use inside the project.
##
## The ten enemy tank scenes share the original player tank turret/cannon through an independent
## copy: res://assets/enemies/turrets/temporary/temporary_enemy_turret.glb. The original player
## tank GLB, PlayerTank.tscn, EnemyTank.tscn, LevelRoot and Main.tscn are NOT modified.

const TURRET_SCENE := "res://assets/enemies/turrets/temporary/temporary_enemy_turret.tscn"
const TURRET_TEMP_GLB := "res://assets/enemies/turrets/temporary/temporary_enemy_turret.glb"
const TURRET_TEMP_EXPECTED_SHA256 := "dc270eece2083ab119060c199293fd73a42f96b34a0395b176e81669a3401a1f"
## Counts measured in Godot on the imported temp turret: 63 MeshInstance3D, 8026 triangles
## (the GLB has 49 unique mesh definitions / 6877 triangles placed on 63 mesh nodes).
const TURRET_TEMP_TRIANGLES := 8026
const TURRET_TEMP_MESH_NODES := 63
const TURRET_TEMP_MATERIALS := 10
const TURRET_SOURCE_NODE := "Cannon_Pivot"
const TURRET_CANNON_PIVOT_NAME := "Enemy_Cannon_Pivot"
const TURRET_TURRET_PIVOT_NAME := "Enemy_Turret_Pivot"
const TURRET_MOUNT_ANCHOR_NAME := "TURRET_MOUNT_ANCHOR"
const CANNON_PIVOT_LOCAL := Vector3(0.0, 0.64, 1.28)
const CANNON_REST_X_DEG := -4.0

## Phase 5 — Heavy Chassis Revision 02 (see docs/heavy_chassis_revision_02/). The heavy variant now
## uses the refined, static-merged chassis GLB; the nine other variants still use the untouched V2
## collection GLBs. Root node name stays "Chassis_03_Heavy" so the scene hierarchy is unchanged.
const HEAVY_REV02_GLB := "res://assets/enemies/chassis/chassis_03_heavy/rev02/Vanguard_Heavy_Chassis_Revision_02.glb"
const HEAVY_REV02_SHA256 := "e10b887349b834adb6f0d8e31f34bc36a9595eb263c2c68f1216adfc7f47ecd0"
const HEAVY_REV02_TRIANGLES := 46632
const HEAVY_REV02_MESH_NODES := 3
const HEAVY_REV02_SURFACES := 21
const HEAVY_REV02_MATERIALS := 11
const HEAVY_REV02_BOUNDS := Vector3(4.3, 2.024, 5.563)

const PLAYER_GLB := "res://assets/player_tank/tank-arena-vanguard-mk2.glb"
const PLAYER_GLB_EXPECTED_SHA256 := "69de2aff723f8e7648303562a1330420723639868fe9c2001cf30ac1abd36e02"
const PLAYER_SCENE := "res://scenes/tests/Original_Player_Tank_3D.tscn"
const PLAYER_MODEL_NODES := 793
const PLAYER_FOOTPRINT := Vector3(4.148, 1.94, 5.2)

const TEST_SCENE := "res://scenes/tests/Enemy_Chassis_Integration_Test.tscn"
const TEST_MAP_JSON := "res://resources/levels/level_01.json"
const MAIN_SCENE := "res://scenes/main/Main.tscn"
const LEGACY_PLAYER_SCENE := "res://scenes/player/PlayerTank.tscn"
const LEGACY_ENEMY_SCENE := "res://scenes/enemies/EnemyTank.tscn"

## World scale of the 3D test version of level_01: 48 px cell = 4.8 m, 1 m = 10 px.
const PIXELS_PER_METER := 10.0
const CELL_PX := 48.0

## 3D physics layers (values are layer bits).
const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const MASK_PLAYER := LAYER_WORLD | LAYER_ENEMY
const MASK_ENEMY := LAYER_WORLD | LAYER_PLAYER | LAYER_ENEMY

## TURRET_MOUNT_ANCHOR world position inside every chassis GLB (VMK2-TMI-1, identical in all ten).
const TURRET_MOUNT_LOCAL := Vector3(0.0, 1.94, 0.0)

## Test arena lanes inside the open middle band of level_01 (rows 6..7 and rows 9..10, cols 1..16).
const LANE_X: Array[float] = [14.0, 26.0, 38.0, 56.0, 70.0]
const LANE_Z: Array[float] = [32.0, 49.6]
const LINEUP_X: Array[float] = [13.0, 20.0, 27.0, 34.0, 41.0, 48.0, 55.0, 62.0, 69.0, 76.0]
const LINEUP_Z: float = 40.8
const PLAYER_TEST_SPOT := Vector3(44.0, 0.0, 40.8)
## Parking row (row 10 of level_01) for the idle tanks during single-tank movement tests.
const PARK_X0: float = 10.0
const PARK_SPACING: float = 6.5
const PARK_Z: float = 50.4
const PARK_SLOTS: int = 10
## Isolated per-variant movement test: holding spot (two-hop teleport target, clear of the parking
## row, map props and test lanes) and the test start (middle of the open band, facing east).
## Clearance: parked hulls start at z >= 48.2, a rotating hull reaches at most ~3.52 m from its
## centre (heavy: sqrt(2.78^2 + 2.15^2)), so 44.4 + 3.52 = 47.92 stays clear of the parking row.
const HOLDING_SPOT := Vector3(52.0, 0.0, 45.0)
const MOVEMENT_TEST_START := Vector3(28.0, 0.0, 44.4)

## Variant order = collection order 01..10.
## bounds = overall chassis W x H x L in metres (from CHASSIS_MANIFEST.json, measured in Godot).
## collision_size = (width, 1.88, length): one hull box, no turret shape, no shape per track shoe.
const VARIANTS: Array = [
	{
		"id": "light", "index": 1, "name": "Light Chassis", "node": "Enemy_Light",
		"scene": "res://scenes/enemies/chassis/enemy_light.tscn",
		"glb": "res://assets/enemies/chassis/chassis_01_light/Chassis_01_Light.glb",
		"source_folder": "Chassis_01_Light", "glb_root": "Chassis_01_Light",
		"role": "Scout / light hull", "hull_color": "#6f8452", "material_prefix": "C01_",
		"triangles": 36324, "bounds": Vector3(4.135, 1.921, 5.04),
		"collision_size": Vector3(4.135, 1.88, 5.04),
		"max_forward_speed": 7.5, "max_reverse_speed": 2.6, "acceleration": 11.0, "braking": 16.0,
		"turn_speed_deg": 78.0, "turret_traverse_deg": 70.0, "cannon_elev_rate_deg": 24.0,
	},
	{
		"id": "medium", "index": 2, "name": "Medium Chassis", "node": "Enemy_Medium",
		"scene": "res://scenes/enemies/chassis/enemy_medium.tscn",
		"glb": "res://assets/enemies/chassis/chassis_02_medium/Chassis_02_Medium.glb",
		"source_folder": "Chassis_02_Medium", "glb_root": "Chassis_02_Medium",
		"role": "Baseline / general purpose hull", "hull_color": "#4f5636", "material_prefix": "C02_",
		"triangles": 36596, "bounds": Vector3(4.135, 2.071, 5.216),
		"collision_size": Vector3(4.135, 1.88, 5.216),
		"max_forward_speed": 6.2, "max_reverse_speed": 2.2, "acceleration": 10.0, "braking": 15.0,
		"turn_speed_deg": 68.0, "turret_traverse_deg": 62.0, "cannon_elev_rate_deg": 22.0,
	},
	{
		"id": "heavy", "index": 3, "name": "Heavy Chassis", "node": "Enemy_Heavy",
		"scene": "res://scenes/enemies/chassis/enemy_heavy.tscn",
		"glb": "res://assets/enemies/chassis/chassis_03_heavy/rev02/Vanguard_Heavy_Chassis_Revision_02.glb",
		"source_folder": "Chassis_03_Heavy", "glb_root": "Chassis_03_Heavy",
		"role": "Heavy armor hull (Revision 02 visual refinement, static-merged)", "hull_color": "#3b4426", "material_prefix": "C03_",
		"triangles": 46632, "bounds": Vector3(4.3, 2.024, 5.563), "mesh_nodes_min": 3,
		"revision": "Vanguard_Heavy_Chassis_Revision_02",
		"collision_size": Vector3(4.3, 1.88, 5.563),
		"max_forward_speed": 4.6, "max_reverse_speed": 1.8, "acceleration": 8.0, "braking": 12.0,
		"turn_speed_deg": 48.0, "turret_traverse_deg": 48.0, "cannon_elev_rate_deg": 18.0,
	},
	{
		"id": "assault", "index": 4, "name": "Assault Chassis", "node": "Enemy_Assault",
		"scene": "res://scenes/enemies/chassis/enemy_assault.tscn",
		"glb": "res://assets/enemies/chassis/chassis_04_assault/Chassis_04_Assault.glb",
		"source_folder": "Chassis_04_Assault", "glb_root": "Chassis_04_Assault",
		"role": "Aggressive forward-leaning hull", "hull_color": "#3b3f44", "material_prefix": "C04_",
		"triangles": 36208, "bounds": Vector3(4.135, 1.921, 5.231),
		"collision_size": Vector3(4.135, 1.88, 5.231),
		"max_forward_speed": 6.8, "max_reverse_speed": 2.4, "acceleration": 11.0, "braking": 15.0,
		"turn_speed_deg": 70.0, "turret_traverse_deg": 64.0, "cannon_elev_rate_deg": 22.0,
	},
	{
		"id": "defender", "index": 5, "name": "Defender Chassis", "node": "Enemy_Defender",
		"scene": "res://scenes/enemies/chassis/enemy_defender.tscn",
		"glb": "res://assets/enemies/chassis/chassis_05_defender/Chassis_05_Defender.glb",
		"source_folder": "Chassis_05_Defender", "glb_root": "Chassis_05_Defender",
		"role": "Protective layered-side hull", "hull_color": "#5a6540", "material_prefix": "C05_",
		"triangles": 37492, "bounds": Vector3(4.32, 2.001, 5.266),
		"collision_size": Vector3(4.32, 1.88, 5.266),
		"max_forward_speed": 5.2, "max_reverse_speed": 2.0, "acceleration": 9.0, "braking": 14.0,
		"turn_speed_deg": 46.0, "turret_traverse_deg": 52.0, "cannon_elev_rate_deg": 19.0,
	},
	{
		"id": "mobile", "index": 6, "name": "Mobile Chassis", "node": "Enemy_Mobile",
		"scene": "res://scenes/enemies/chassis/enemy_mobile.tscn",
		"glb": "res://assets/enemies/chassis/chassis_06_mobile/Chassis_06_Mobile.glb",
		"source_folder": "Chassis_06_Mobile", "glb_root": "Chassis_06_Mobile",
		"role": "Fast streamlined hull", "hull_color": "#2f4a38", "material_prefix": "C06_",
		"triangles": 35900, "bounds": Vector3(4.135, 1.921, 5.16),
		"collision_size": Vector3(4.135, 1.88, 5.16),
		"max_forward_speed": 8.6, "max_reverse_speed": 2.8, "acceleration": 13.0, "braking": 17.0,
		"turn_speed_deg": 86.0, "turret_traverse_deg": 72.0, "cannon_elev_rate_deg": 25.0,
	},
	{
		"id": "artillery_style", "index": 7, "name": "Artillery-Style Chassis", "node": "Enemy_Artillery_Style",
		"scene": "res://scenes/enemies/chassis/enemy_artillery_style.tscn",
		"glb": "res://assets/enemies/chassis/chassis_07_artillery_style/Chassis_07_Artillery_Style.glb",
		"source_folder": "Chassis_07_Artillery_Style", "glb_root": "Chassis_07_Artillery_Style",
		"role": "Appearance concept: reinforced central hull / spacious rear", "hull_color": "#a8956a", "material_prefix": "C07_",
		"triangles": 36796, "bounds": Vector3(4.135, 2.181, 5.186),
		"collision_size": Vector3(4.135, 1.88, 5.186),
		"max_forward_speed": 4.2, "max_reverse_speed": 1.6, "acceleration": 9.0, "braking": 12.0,
		"turn_speed_deg": 42.0, "turret_traverse_deg": 44.0, "cannon_elev_rate_deg": 16.0,
	},
	{
		"id": "amphibious", "index": 8, "name": "Amphibious-Inspired Chassis", "node": "Enemy_Amphibious",
		"scene": "res://scenes/enemies/chassis/enemy_amphibious.tscn",
		"glb": "res://assets/enemies/chassis/chassis_08_amphibious/Chassis_08_Amphibious.glb",
		"source_folder": "Chassis_08_Amphibious", "glb_root": "Chassis_08_Amphibious",
		"role": "Appearance concept: smooth enclosed hull (no flotation function)", "hull_color": "#5d7285", "material_prefix": "C08_",
		"triangles": 35492, "bounds": Vector3(4.135, 1.921, 5.148),
		"collision_size": Vector3(4.135, 1.88, 5.148),
		"max_forward_speed": 5.8, "max_reverse_speed": 2.2, "acceleration": 10.0, "braking": 14.0,
		"turn_speed_deg": 62.0, "turret_traverse_deg": 58.0, "cannon_elev_rate_deg": 20.0,
	},
	{
		"id": "stealth", "index": 9, "name": "Stealth Chassis", "node": "Enemy_Stealth",
		"scene": "res://scenes/enemies/chassis/enemy_stealth.tscn",
		"glb": "res://assets/enemies/chassis/chassis_09_stealth/Chassis_09_Stealth.glb",
		"source_folder": "Chassis_09_Stealth", "glb_root": "Chassis_09_Stealth",
		"role": "Low-profile faceted hull", "hull_color": "#2b2d30", "material_prefix": "C09_",
		"triangles": 35392, "bounds": Vector3(4.135, 1.921, 5.04),
		"collision_size": Vector3(4.135, 1.88, 5.04),
		"max_forward_speed": 7.0, "max_reverse_speed": 2.5, "acceleration": 12.0, "braking": 16.0,
		"turn_speed_deg": 84.0, "turret_traverse_deg": 68.0, "cannon_elev_rate_deg": 23.0,
	},
	{
		"id": "support", "index": 10, "name": "Support Chassis", "node": "Enemy_Support",
		"scene": "res://scenes/enemies/chassis/enemy_support.tscn",
		"glb": "res://assets/enemies/chassis/chassis_10_support/Chassis_10_Support.glb",
		"source_folder": "Chassis_10_Support", "glb_root": "Chassis_10_Support",
		"role": "Utility / logistics hull", "hull_color": "#5d6540", "material_prefix": "C10_",
		"triangles": 37360, "bounds": Vector3(4.16, 2.196, 5.49),
		"collision_size": Vector3(4.16, 1.88, 5.49),
		"max_forward_speed": 5.0, "max_reverse_speed": 2.0, "acceleration": 9.0, "braking": 13.0,
		"turn_speed_deg": 52.0, "turret_traverse_deg": 50.0, "cannon_elev_rate_deg": 18.0,
	},
]


static func count() -> int:
	return VARIANTS.size()


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for v in VARIANTS:
		out.append(str(v["id"]))
	return out


static func scene_paths() -> Array[String]:
	var out: Array[String] = []
	for v in VARIANTS:
		out.append(str(v["scene"]))
	return out


static func get_variant(id: String) -> Dictionary:
	for v in VARIANTS:
		if str(v["id"]) == id:
			return v
	return {}


static func get_variant_at(index: int) -> Dictionary:
	if index < 0 or index >= VARIANTS.size():
		return {}
	return VARIANTS[index]


static func lane_position(index: int) -> Vector3:
	## Test lane start for variant index 0..9 (east-facing, clear of map props).
	var row := 0 if index < 5 else 1
	return Vector3(LANE_X[index % 5], 0.0, LANE_Z[row])


static func lineup_position(index: int) -> Vector3:
	## Inspection line-up slot for variant index 0..9 (row 8 of level_01, open across cols 1..16).
	return Vector3(LINEUP_X[clampi(index, 0, LINEUP_X.size() - 1)], 0.0, LINEUP_Z)


static func park_position(slot: int) -> Vector3:
	## Parking slot 0..9 on row 10 of level_01 (east-facing, clear of the arena test area).
	return Vector3(PARK_X0 + PARK_SPACING * float(clampi(slot, 0, PARK_SLOTS - 1)), 0.0, PARK_Z)
