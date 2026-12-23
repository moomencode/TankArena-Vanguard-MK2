class_name PlayerTank3DPreview
extends CharacterBody3D
## Preview/drive script for the ORIGINAL player tank model inside the 3D integration test scene.
## The original player GLB, PlayerTank.tscn, player_tank.gd and the production 2D map are NOT
## modified: this script only rotates the imported Turret_Pivot / Cannon_Pivot nodes at runtime.
##
## Controls (test scene): W/S = drive forward/reverse, A/D = turn hull, Q/E = rotate turret,
## R/F = cannon elevation.

@export var max_forward_speed: float = 7.5
@export var max_reverse_speed: float = 2.5
@export var acceleration: float = 12.0
@export var braking: float = 16.0
@export var turn_speed_deg: float = 85.0
@export var turret_turn_speed_deg: float = 70.0
@export var cannon_elev_speed_deg: float = 28.0
@export var cannon_min_elev_deg: float = -8.0
@export var cannon_max_elev_deg: float = 20.0
@export var input_enabled: bool = true

var turret_pivot: Node3D = null
var cannon_pivot: Node3D = null
var _cannon_rest_x: float = 0.0
var _gravity_hold: float = 9.8
var _model_node: Node3D = null


func _ready() -> void:
	add_to_group("player_tank_3d")
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(40.0)
	safe_margin = 0.01
	_gravity_hold = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_model_node = find_child("Player_Tank_Model", true, false) as Node3D
	turret_pivot = find_child("Turret_Pivot", true, false) as Node3D
	cannon_pivot = find_child("Cannon_Pivot", true, false) as Node3D
	if cannon_pivot != null:
		_cannon_rest_x = cannon_pivot.rotation.x


func model_node() -> Node3D:
	return _model_node


func _forward_dir() -> Vector3:
	var f := global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.0001:
		return Vector3.FORWARD
	return f.normalized()


func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var steer := 0.0
	if input_enabled and DisplayServer.get_name() != "headless":
		throttle = -Input.get_axis("move_up", "move_down")   # W/Up = +1 forward
		steer = -Input.get_axis("move_left", "move_right")  # A/Left = +1 turn left
		if absf(throttle) < 0.05:
			throttle = 0.0
		if absf(steer) < 0.05:
			steer = 0.0
	if absf(steer) > 0.001:
		rotation.y = wrapf(rotation.y + deg_to_rad(turn_speed_deg) * steer * delta, -PI, PI)
	var forward := _forward_dir()
	var target_speed := 0.0
	if throttle > 0.0:
		target_speed = throttle * max_forward_speed
	elif throttle < 0.0:
		target_speed = throttle * max_reverse_speed
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if absf(target_speed) > 0.01:
		horiz = horiz.move_toward(forward * target_speed, acceleration * delta)
	else:
		horiz = horiz.move_toward(Vector3.ZERO, braking * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity_hold * delta
	velocity.x = horiz.x
	velocity.z = horiz.z
	move_and_slide()
	_update_pivots(delta)


func _update_pivots(delta: float) -> void:
	if input_enabled and DisplayServer.get_name() != "headless":
		var yaw := 0.0
		var elev := 0.0
		if Input.is_physical_key_pressed(KEY_Q):
			yaw += 1.0
		if Input.is_physical_key_pressed(KEY_E):
			yaw -= 1.0
		if Input.is_physical_key_pressed(KEY_R):
			elev += 1.0
		if Input.is_physical_key_pressed(KEY_F):
			elev -= 1.0
		if turret_pivot != null and absf(yaw) > 0.0:
			turret_pivot.rotation.y = wrapf(turret_pivot.rotation.y + deg_to_rad(turret_turn_speed_deg) * yaw * delta, -PI, PI)
		if cannon_pivot != null and absf(elev) > 0.0:
			var cur := rad_to_deg(_cannon_rest_x - cannon_pivot.rotation.x)
			var next := clampf(cur + cannon_elev_speed_deg * elev * delta, cannon_min_elev_deg, cannon_max_elev_deg)
			cannon_pivot.rotation.x = _cannon_rest_x - deg_to_rad(next)


func set_turret_local(yaw_deg: float, elev_deg: float) -> void:
	if turret_pivot != null:
		turret_pivot.rotation.y = wrapf(deg_to_rad(yaw_deg), -PI, PI)
	if cannon_pivot != null:
		cannon_pivot.rotation.x = _cannon_rest_x - deg_to_rad(clampf(elev_deg, cannon_min_elev_deg, cannon_max_elev_deg))
