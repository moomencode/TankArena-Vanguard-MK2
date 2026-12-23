class_name TankCatalog3D
extends RefCounted
## Phase 9 static data catalog for the 3D tank foundation.
##
## Every number here is either an asset path or a value MEASURED from the GLB
## geometry by tools/phase9_audit (see docs/PHASE9_ASSET_COMPATIBILITY_MATRIX.md).
## Nothing in this file is gameplay balance. Status values are the audit result
## for the turret/chassis combination; they are not runtime assertions.

const MOUNT_STANDARD_ID := "VMK2-TMI-1"
const ANCHOR_NODE_NAME := "TURRET_MOUNT_ANCHOR"
const INTERFACE_NODE_NAME := "TURRET_MOUNT_INTERFACE"
## Chassis convention (glTF, Y-up): hull front is +Z. Verified by audit:
## lamp lenses sit at z = +2.4..+2.7, rear hull at z = -1.9..-2.8 on all ten chassis.
const CHASSIS_FORWARD := Vector3(0.0, 0.0, 1.0)
const ANCHOR_HEIGHT_M := 1.94
const PEDESTAL_RADIUS_M := 1.12
const DEFAULT_CHASSIS_KEY := "chassis_03_heavy"
const DEFAULT_TURRET_KEY := "turret_01"

const CHASSIS := {
	"chassis_01_light": {"name": "Chassis_01_Light", "path": "res://assets/enemies/chassis/chassis_01_light/Chassis_01_Light.glb"},
	"chassis_02_medium": {"name": "Chassis_02_Medium", "path": "res://assets/enemies/chassis/chassis_02_medium/Chassis_02_Medium.glb"},
	"chassis_03_heavy": {"name": "Chassis_03_Heavy", "path": "res://assets/enemies/chassis/chassis_03_heavy/Chassis_03_Heavy.glb"},
	"chassis_03_heavy_rev02": {"name": "Vanguard_Heavy_Chassis_Revision_02", "path": "res://assets/enemies/chassis/chassis_03_heavy/rev02/Vanguard_Heavy_Chassis_Revision_02.glb"},
	"chassis_04_assault": {"name": "Chassis_04_Assault", "path": "res://assets/enemies/chassis/chassis_04_assault/Chassis_04_Assault.glb"},
	"chassis_05_defender": {"name": "Chassis_05_Defender", "path": "res://assets/enemies/chassis/chassis_05_defender/Chassis_05_Defender.glb"},
	"chassis_06_mobile": {"name": "Chassis_06_Mobile", "path": "res://assets/enemies/chassis/chassis_06_mobile/Chassis_06_Mobile.glb"},
	"chassis_07_artillery_style": {"name": "Chassis_07_Artillery_Style", "path": "res://assets/enemies/chassis/chassis_07_artillery_style/Chassis_07_Artillery_Style.glb"},
	"chassis_08_amphibious": {"name": "Chassis_08_Amphibious", "path": "res://assets/enemies/chassis/chassis_08_amphibious/Chassis_08_Amphibious.glb"},
	"chassis_09_stealth": {"name": "Chassis_09_Stealth", "path": "res://assets/enemies/chassis/chassis_09_stealth/Chassis_09_Stealth.glb"},
	"chassis_10_support": {"name": "Chassis_10_Support", "path": "res://assets/enemies/chassis/chassis_10_support/Chassis_10_Support.glb"},
}

## weapon_forward: direction the bore points in the turret's own GLB space.
## azimuth_pivot "" means the turret root itself rotates (temporary model has no azimuth node).
## muzzle: measured centre of the weapon tip in turret GLB space (metres).
## bore_base (optional): measured point on the barrel axis at the trunnion plane,
## in turret GLB space (metres). Used for turrets whose barrel is off the turret
## centreline so the bore direction follows the real barrel axis, not the pivot.
## The GLB is never edited.
## base_radius: measured max XZ radius of the base (Mount_Base or ring) in metres.
## status: audit result for this turret on a standard chassis (PASS / WARN).
const TURRETS := {
	"turret_01": {
		"name": "Dual Heavy Machine Gun", "path": "res://assets/enemies/turrets/turret_01_dual_heavy_mg.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.521, -1.71),
		"status": "PASS", "notes": "Elevation pivot dy +0.003 m to barrel centroid; principal axis on centreline; muzzle x 0.000."},
	"turret_02": {
		"name": "Rotary Minigun", "path": "res://assets/enemies/turrets/turret_02_rotary_minigun.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.4713, -1.82),
		"status": "WARN", "notes": "Weapon centroid x +0.153 m; principal axis yawed ~15 deg: bore not on turret centreline."},
	"turret_03": {
		"name": "Multi Rocket Launcher", "path": "res://assets/enemies/turrets/turret_03_multi_rocket_launcher.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0031, 0.8212, -0.476),
		"status": "WARN", "notes": "Pods tilted ~26 deg in principal axis; z extents -0.476 / +0.460 make forward marginal; elevation pivot dy +0.074 m."},
	"turret_04": {
		"name": "Guided Missile Launcher", "path": "res://assets/enemies/turrets/turret_04_guided_missile_launcher.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.49, -1.26),
		"status": "WARN", "notes": "Principal axis lies on X (side-by-side pods); launch tube axis not confirmed; muzzle is provisional."},
	"turret_05": {
		"name": "Autocannon", "path": "res://assets/enemies/turrets/turret_05_autocannon.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.4634, -2.2),
		"status": "PASS", "notes": "Elevation pivot dy -0.012 m; clean principal axis; muzzle x 0.000; sweep radius 2.20 m."},
	"turret_06": {
		"name": "Grenade Launcher", "path": "res://assets/enemies/turrets/turret_06_grenade_launcher.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.586, -1.615),
		"status": "WARN", "notes": "Principal axis yawed ~21 deg; weapon centroid x +0.193 m (asymmetric tubes)."},
	"turret_07": {
		"name": "Anti-Air", "path": "res://assets/enemies/turrets/turret_07_anti_air.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 1.0111, -1.58),
		"status": "PASS", "notes": "Clean -Z axis (rear optics reach z +0.23); elevation pivot dy -0.0005."},
	"turret_08": {
		"name": "Railgun", "path": "res://assets/enemies/turrets/turret_08_railgun.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.46, -2.2),
		"status": "PASS", "notes": "Clean -Z axis; elevation pivot dy 0.000; muzzle x 0.000; sweep radius 2.20 m."},
	"turret_09": {
		"name": "Smart Twin Autocannon", "path": "res://assets/enemies/turrets/turret_09_smart_twin_autocannon.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(0.0, 0.4626, -1.95),
		"status": "PASS", "notes": "Clean -Z axis; elevation pivot dy -0.004; muzzle x 0.000."},
	"turret_10": {
		"name": "Hybrid Weapon", "path": "res://assets/enemies/turrets/turret_10_hybrid_weapon.glb",
		"azimuth_pivot": "Azimuth_Pivot", "elevation_pivot": "Weapon_Elevation_Pivot",
		"weapon_forward": Vector3(0, 0, -1), "base_radius": 0.862, "muzzle": Vector3(-0.12, 0.5029, -1.86),
		"bore_base": Vector3(-0.12, 0.5029, -0.46),
		"status": "WARN", "notes": "Principal axis yawed ~13 deg; muzzle x -0.120 m (off-centre). Bore axis measured at x -0.120 m and parallel to -Z; bore_base records that axis, so the mount aims along the barrel, not from the centreline pivot."},
	"temp_enemy": {
		"name": "Temporary Enemy Turret (Phase 4)", "path": "res://assets/enemies/turrets/temporary/temporary_enemy_turret.glb",
		"azimuth_pivot": "", "elevation_pivot": "Enemy_Cannon_Pivot",
		"weapon_forward": Vector3(0, 0, 1), "base_radius": 1.02, "muzzle": Vector3(0.0, 0.8357, 4.5344),
		"status": "WARN", "notes": "Forward +Z (matches chassis). Own ring base sits 15 mm above anchor plane; trunnion ~0.196 m below bore line at muzzle. Temporary model."},
}


static func chassis_path(key: String) -> String:
	if not CHASSIS.has(key):
		return ""
	var entry: Dictionary = CHASSIS[key]
	return entry["path"]


static func turret_def(key: String) -> Dictionary:
	if not TURRETS.has(key):
		return {}
	var entry: Dictionary = TURRETS[key]
	return entry


static func turret_keys() -> Array:
	return TURRETS.keys()


static func chassis_keys() -> Array:
	return CHASSIS.keys()
