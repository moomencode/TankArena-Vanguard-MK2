class_name BattlePlayerTank
extends CharacterBody3D
## Phase 6 battle player tank: uses the ORIGINAL player tank GLB (read-only) with a separate
## temporary controller. Drives with W/S/A/D, aims with the mouse or Q/E (turret) and R/F (cannon),
## fires with LMB or Space. The original PlayerTank.tscn / player_tank.gd are not touched.

signal health_changed(hp: float, max_hp: float)
signal damaged(amount: float)
signal destroyed

const MODEL_PATH := "res://assets/player_tank/tank-arena-vanguard-mk2.glb"
const TURRET_TURN_SPEED_DEG := 75.0
const CANNON_ELEV_SPEED_DEG := 26.0
const FIRE_INTERVAL := 0.9
const SHELL_DAMAGE := 35.0

@export var max_forward_speed: float = 7.5
@export var max_reverse_speed: float = 2.8
@export var acceleration: float = 12.0
@export var braking: float = 16.0
@export var turn_speed_deg: float = 85.0
@export var cannon_min_elev_deg: float = -8.0
@export var cannon_max_elev_deg: float = 20.0

var team: String = "player"
var display_name: String = "Vanguard MK.II (Player)"
var max_hp: float = 300.0
var hp: float = 300.0
var alive: bool = true
var turret_target_deg: float = 0.0
var cannon_target_elev_deg: float = 0.0
var input_enabled: bool = true
var auto_pilot: bool = false
var auto_aim_point: Vector3 = Vector3.ZERO
var auto_throttle: float = 0.0
var auto_steer: float = 0.0
var auto_fire: bool = false
var spawner: Callable = Callable()
var shots_fired: int = 0
var hits_scored: int = 0
var damage_dealt: float = 0.0
var distance_travelled: float = 0.0
var turret_pivot: Node3D = null
var cannon_pivot: Node3D = null
var model_node: Node3D = null
var _cannon_rest_x: float = 0.0
var _muzzle_len: float = 2.4
var _fire_cd: float = 0.0


func _ready() -> void:
	add_to_group("battle_player")
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(40.0)
	safe_margin = 0.01
	model_node = find_child("Player_Tank_Model", true, false) as Node3D
	turret_pivot = find_child("Turret_Pivot", true, false) as Node3D
	cannon_pivot = find_child("Cannon_Pivot", true, false) as Node3D
	if cannon_pivot != null:
		_cannon_rest_x = cannon_pivot.rotation.x
		_muzzle_len = BattleFx.muzzle_length(cannon_pivot)


func model_glb_path() -> String:
	return MODEL_PATH


func _forward_dir() -> Vector3:
	var f := global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.0001:
		return Vector3.FORWARD
	return f.normalized()


func _unhandled_input(event: InputEvent) -> void:
	if auto_pilot or not input_enabled or not alive:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		turret_target_deg = wrapf(turret_target_deg - mm.relative.x * 0.10, -180.0, 180.0)
		cannon_target_elev_deg = clampf(cannon_target_elev_deg - mm.relative.y * 0.05, cannon_min_elev_deg, cannon_max_elev_deg)


func _physics_process(delta: float) -> void:
	if not alive:
		velocity = Vector3.ZERO
		return
	var throttle := 0.0
	var steer := 0.0
	var fire_now := false
	if auto_pilot:
		throttle = auto_throttle
		steer = auto_steer
		fire_now = auto_fire
		if turret_pivot != null:
			var to := auto_aim_point - turret_pivot.global_position
			if to.length() > 0.2:
				turret_target_deg = rad_to_deg(wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI))
				var flat := Vector2(to.x, to.z).length()
				cannon_target_elev_deg = clampf(rad_to_deg(atan2(to.y, maxf(flat, 0.001))), cannon_min_elev_deg, cannon_max_elev_deg)
	elif input_enabled:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			throttle -= 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			steer += 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			steer -= 1.0
		if Input.is_physical_key_pressed(KEY_Q):
			turret_target_deg = wrapf(turret_target_deg + TURRET_TURN_SPEED_DEG * delta, -180.0, 180.0)
		if Input.is_physical_key_pressed(KEY_E):
			turret_target_deg = wrapf(turret_target_deg - TURRET_TURN_SPEED_DEG * delta, -180.0, 180.0)
		if Input.is_physical_key_pressed(KEY_R):
			cannon_target_elev_deg = clampf(cannon_target_elev_deg + CANNON_ELEV_SPEED_DEG * delta, cannon_min_elev_deg, cannon_max_elev_deg)
		if Input.is_physical_key_pressed(KEY_F):
			cannon_target_elev_deg = clampf(cannon_target_elev_deg - CANNON_ELEV_SPEED_DEG * delta, cannon_min_elev_deg, cannon_max_elev_deg)
		fire_now = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if absf(throttle) < 0.05:
		throttle = 0.0
	if absf(steer) < 0.05:
		steer = 0.0
	# --- hull yaw + drive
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
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * delta
	velocity.x = horiz.x
	velocity.z = horiz.z
	var before := global_position
	move_and_slide()
	distance_travelled += Vector2(global_position.x - before.x, global_position.z - before.z).length()
	# --- turret / cannon aim
	if turret_pivot != null:
		var cur := turret_pivot.rotation.y
		var diff := wrapf(deg_to_rad(turret_target_deg) - cur, -PI, PI)
		var step := minf(absf(diff), deg_to_rad(TURRET_TURN_SPEED_DEG) * delta) * signf(diff)
		turret_pivot.rotation.y = wrapf(cur + step, -PI, PI)
	if cannon_pivot != null:
		# aim elevation is measured from the horizon (the model rest pose itself is 4 deg up)
		var target_x := -deg_to_rad(clampf(cannon_target_elev_deg, cannon_min_elev_deg, cannon_max_elev_deg))
		cannon_pivot.rotation.x = rotate_toward(cannon_pivot.rotation.x, target_x, deg_to_rad(CANNON_ELEV_SPEED_DEG) * delta)
	_fire_cd = maxf(0.0, _fire_cd - delta)
	if fire_now and _fire_cd <= 0.0:
		fire()


func fire() -> bool:
	if not alive or cannon_pivot == null:
		return false
	_fire_cd = FIRE_INTERVAL
	var dir := cannon_pivot.global_transform.basis.z.normalized()
	var muzzle := cannon_pivot.global_position + dir * _muzzle_len
	shots_fired += 1
	if spawner.is_valid():
		spawner.call("player", muzzle, dir, SHELL_DAMAGE, self)
	return true


func muzzle_position() -> Vector3:
	if cannon_pivot == null:
		return global_position + Vector3(0, 2.6, 0)
	var dir := cannon_pivot.global_transform.basis.z.normalized()
	return cannon_pivot.global_position + dir * _muzzle_len


func aim_error_deg(target_world: Vector3) -> Vector2:
	if turret_pivot == null or cannon_pivot == null:
		return Vector2(180.0, 90.0)
	var to := target_world - turret_pivot.global_position
	var flat := Vector2(to.x, to.z).length()
	var want_local := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	var cur_local := wrapf(turret_pivot.rotation.y, -PI, PI)
	var yaw_err := absf(rad_to_deg(wrapf(want_local - cur_local, -PI, PI)))
	var want_elev := clampf(rad_to_deg(atan2(to.y, maxf(flat, 0.001))), cannon_min_elev_deg, cannon_max_elev_deg)
	var cur_elev := -rad_to_deg(cannon_pivot.rotation.x)
	var elev_err := absf(want_elev - cur_elev)
	return Vector2(yaw_err, elev_err)


func aim_at_world(world_point: Vector3) -> void:
	## Point the turret and cannon at a world-space point (used by the 2D-map cursor aiming and tests).
	if turret_pivot == null:
		return
	var to := world_point - turret_pivot.global_position
	if to.length() < 0.2:
		return
	turret_target_deg = rad_to_deg(wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI))
	var flat := Vector2(to.x, to.z).length()
	cannon_target_elev_deg = clampf(rad_to_deg(atan2(to.y, maxf(flat, 0.001))), cannon_min_elev_deg, cannon_max_elev_deg)


func is_targetable() -> bool:
	return alive


func hit_radius_px() -> float:
	return 24.0


func notify_hit(_target: Object) -> void:
	hits_scored += 1
	damage_dealt += SHELL_DAMAGE


func apply_battle_damage(amount: float, _hit_pos: Vector3, _source: Node) -> void:
	if not alive:
		return
	hp = maxf(0.0, hp - amount)
	health_changed.emit(hp, max_hp)
	damaged.emit(amount)
	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	velocity = Vector3.ZERO
	input_enabled = false
	BattleFx.apply_burn(model_node)
	if turret_pivot != null:
		turret_pivot.rotation.z = deg_to_rad(9.0)
		turret_pivot.rotation.y = 0.7
	rotation.z = deg_to_rad(-3.5)
	destroyed.emit()


func heal_full() -> void:
	hp = max_hp
	health_changed.emit(hp, max_hp)
