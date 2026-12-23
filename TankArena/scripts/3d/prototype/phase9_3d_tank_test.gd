class_name Phase9TankTest
extends Node3D
## Phase 9 3D vertical slice: ONE verified configuration
## (Chassis_03_Heavy + production turret turret_01 "Dual Heavy Machine Gun").
## Keyboard drive, independent turret azimuth, independent cannon elevation,
## orbit camera, direction debug overlay and a placeholder projectile.
## This scene is separate from the 2D game and is NOT the project main scene.

@export var chassis_key: String = TankCatalog3D.DEFAULT_CHASSIS_KEY
@export var turret_key: String = TankCatalog3D.DEFAULT_TURRET_KEY

var chassis_body: TankChassisController3D = null
var mount: TurretMount3D = null
var build_error: String = ""

var _controller: TurretController3D = null
var _camera: TankOrbitCamera3D = null
var _overlay: DirectionDebugOverlay3D = null
var _hud: Label = null
var _projectiles: Node3D = null
var _debug_visible: bool = true


func _ready() -> void:
	TurretController3D.ensure_input_actions()
	_controller = get_node("TurretController") as TurretController3D
	_camera = get_node("Camera3D") as TankOrbitCamera3D
	_overlay = get_node("DebugOverlay") as DirectionDebugOverlay3D
	_hud = get_node("HUD/StatusLabel") as Label
	_projectiles = get_node("Projectiles") as Node3D
	build_tank()


func build_tank() -> bool:
	var tank_root := get_node("TankRoot") as Node3D
	var packed := load(TankCatalog3D.chassis_path(chassis_key)) as PackedScene
	if packed == null:
		build_error = "chassis scene missing: %s" % chassis_key
		push_error(build_error)
		return false
	chassis_body = TankChassisController3D.new()
	chassis_body.name = "ChassisBody"
	var model := packed.instantiate() as Node3D
	model.name = "ChassisModel"
	chassis_body.add_child(model)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.3, 1.9, 5.6)
	col.shape = box
	col.position = Vector3(0.0, 0.95, 0.0)
	chassis_body.add_child(col)
	tank_root.add_child(chassis_body)

	mount = TurretMount3D.new()
	mount.name = "TurretMount"
	if not mount.configure(turret_key):
		build_error = mount.last_error
		return false
	if not mount.attach_to_anchor(model):
		build_error = mount.last_error
		return false

	_controller.bind(mount)
	_camera.set_target(chassis_body)
	_overlay.set_targets(mount, chassis_body)
	return true


func fire_prototype() -> PrototypeProjectile3D:
	if mount == null or not mount.is_configured:
		return null
	var shot := PrototypeProjectile3D.new()
	_projectiles.add_child(shot)
	shot.launch(mount.get_muzzle().global_position, mount.get_bore_direction())
	return shot


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_debug"):
		_debug_visible = not _debug_visible
		_overlay.visible = _debug_visible
	if Input.is_action_just_pressed("fire_prototype"):
		fire_prototype()
	_update_hud()


func _update_hud() -> void:
	if _hud == null or mount == null or chassis_body == null:
		return
	var hull_yaw_deg: float = rad_to_deg(chassis_body.rotation.y)
	var fwd: Vector3 = chassis_body.get_forward_world()
	var bore_hull: Vector3 = chassis_body.global_transform.basis.inverse() * mount.get_bore_direction()
	var muzzle_hull: Vector3 = chassis_body.global_transform.affine_inverse() * mount.get_muzzle().global_position
	var bore_h := Vector3(bore_hull.x, 0.0, bore_hull.z).normalized()
	var yaw_off_deg: float = rad_to_deg(acos(clampf(bore_h.z, -1.0, 1.0)))
	var pitch_deg: float = rad_to_deg(asin(clampf(bore_hull.y, -1.0, 1.0)))
	var limits: Vector2 = mount.get_elevation_limits_rad()
	_hud.text = "PHASE 9 - 3D TANK FOUNDATION (prototype, not gameplay)\n" \
		+ "Config: %s + %s | mount standard %s | weapon fwd -Z -> corrected %+.0f deg\n" % [
			TankCatalog3D.chassis_path(chassis_key).get_file(), turret_key,
			TankCatalog3D.MOUNT_STANDARD_ID, rad_to_deg(mount.get_correction_yaw_rad())] \
		+ "Hull yaw %+.1f deg | hull fwd (world) %.2f, %.2f, %.2f\n" % [hull_yaw_deg, fwd.x, fwd.y, fwd.z] \
		+ "Turret azimuth (vs hull) %+.1f deg [Q/E]\n" % rad_to_deg(mount.get_azimuth()) \
		+ "Cannon elevation %+.1f deg (limits %.0f..%.0f) [R/F]\n" % [rad_to_deg(mount.get_elevation()), rad_to_deg(limits.x), rad_to_deg(limits.y)] \
		+ "Bore off hull-forward (yaw) %.1f deg | bore pitch %+.1f deg\n" % [yaw_off_deg, pitch_deg] \
		+ "Muzzle (hull frame) %.3f, %.3f, %.3f\n" % [muzzle_hull.x, muzzle_hull.y, muzzle_hull.z] \
		+ "Keys: WASD drive | Q/E turret | R/F cannon | SPACE placeholder shot | F1 debug | RMB drag orbit | wheel zoom | C reset camera"
