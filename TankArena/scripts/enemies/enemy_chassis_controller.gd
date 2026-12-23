class_name EnemyChassisController
extends CharacterBody3D
## Reusable 3D enemy chassis controller (Phase 4 integration prototype).
##
## Model convention: the Vanguard GLBs use metres, +Y up and +Z forward, so the tank drives
## along its local +Z axis and yaw is stored in rotation.y.
##
## Expected scene layout (see res://scenes/enemies/chassis/enemy_*.tscn):
##   Enemy_* (CharacterBody3D, this script)
##     CollisionShape3D        one BoxShape3D hull footprint (no turret/track colliders)
##     Chassis                 instance of the chassis GLB (contains TURRET_MOUNT_ANCHOR)
##     Temporary_Enemy_Turret  instance of temporary_enemy_turret.tscn (positioned at the mount)
##       Enemy_Turret_Pivot    independent yaw pivot (does not rotate the hull)
##         Turret_Model        independent copy of the player turret/cannon GLB
##           Enemy_Cannon_Pivot elevation pivot (keeps the original rest rotation)
##             Cannon
##
## Control API: drive_input / steer_input (manual), set_drive() / stop_drive(),
## set_turret_local() / snap_turret(), set_waypoints(), set_autopilot_mode("follow_player").

@export var variant_id: String = "light"
@export var display_name: String = "Light Chassis"

@export_group("Movement")
@export var max_forward_speed: float = 6.0
@export var max_reverse_speed: float = 2.0
@export var acceleration: float = 10.0
@export var braking: float = 14.0
@export var turn_speed_deg: float = 65.0

@export_group("Turret")
@export var turret_traverse_deg: float = 60.0
@export var cannon_elev_rate_deg: float = 22.0
@export var cannon_min_elev_deg: float = -8.0
@export var cannon_max_elev_deg: float = 20.0

@export_group("Autopilot")
@export_enum("idle", "waypoints", "follow_player") var autopilot_mode: String = "idle"
@export var waypoint_stop_distance: float = 1.5
@export var follow_stop_distance: float = 9.0

const GRAVITY_FALLBACK := 9.8
const PATH_REPATH_INTERVAL := 0.7
const STUCK_LIMIT := 1.2
const REVERSE_TIME := 0.8

# --- manual / autopilot inputs
var drive_input: float = 0.0
var steer_input: float = 0.0                # +1 = turn left (counter-clockwise from above)
var turret_target_local_deg: float = 0.0
var cannon_target_elev_deg: float = 0.0
var turret_auto_aim: bool = false
var aim_point_world: Vector3 = Vector3.ZERO

# --- waypoint / follow state
var waypoints: Array[Vector3] = []
var waypoint_loop: bool = true
var waypoint_index: int = 0
var waypoints_reached: int = 0
var follow_target: Node3D = null
var nav_map: Node = null

# --- telemetry (read by QA / HUD)
var distance_travelled: float = 0.0
var control_enabled: bool = true

# --- nodes
var chassis_node: Node3D = null
var turret_mount: Node3D = null
var turret_pivot: Node3D = null
var cannon_pivot: Node3D = null
var _cannon_rest_x: float = 0.0

var _path: PackedVector3Array = PackedVector3Array()
var _path_timer: float = 0.0
var _path_goal: Vector3 = Vector3.ZERO
var _stuck_time: float = 0.0
var _reverse_time: float = 0.0
var _reverse_steer: float = 0.0


func _ready() -> void:
	add_to_group("enemy_chassis")
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(40.0)
	safe_margin = 0.01
	chassis_node = find_child("Chassis", true, false) as Node3D
	turret_mount = find_child("Temporary_Enemy_Turret", true, false) as Node3D
	turret_pivot = find_child(EnemyChassisCatalog.TURRET_TURRET_PIVOT_NAME, true, false) as Node3D
	cannon_pivot = find_child(EnemyChassisCatalog.TURRET_CANNON_PIVOT_NAME, true, false) as Node3D
	if cannon_pivot != null:
		_cannon_rest_x = cannon_pivot.rotation.x
	if turret_pivot != null:
		turret_pivot.rotation = Vector3.ZERO
	if cannon_pivot != null:
		cannon_pivot.rotation = Vector3(_cannon_rest_x, 0.0, 0.0)


func _gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", GRAVITY_FALLBACK))


func _forward_dir() -> Vector3:
	var f := global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.0001:
		return Vector3.FORWARD
	return f.normalized()


func _physics_process(delta: float) -> void:
	if control_enabled:
		_update_autopilot(delta)
	# --- hull yaw (in-place pivot, same style as the 2D tank rotation logic)
	if absf(steer_input) > 0.001:
		rotation.y = wrapf(rotation.y + deg_to_rad(turn_speed_deg) * steer_input * delta, -PI, PI)
	# --- hull velocity along local +Z
	var forward := _forward_dir()
	var target_speed := 0.0
	if drive_input > 0.001:
		target_speed = drive_input * max_forward_speed
	elif drive_input < -0.001:
		target_speed = drive_input * max_reverse_speed
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if absf(target_speed) > 0.01:
		var target_vel := forward * target_speed
		var same_dir: bool = horiz.dot(forward) * target_speed >= 0.0
		var rate: float = acceleration if same_dir else braking
		horiz = horiz.move_toward(target_vel, rate * delta)
	else:
		horiz = horiz.move_toward(Vector3.ZERO, braking * delta)
	# --- gravity / ground contact
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity() * delta
	velocity.x = horiz.x
	velocity.z = horiz.z
	var before := global_position
	move_and_slide()
	distance_travelled += Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_update_turret(delta)


# ------------------------------------------------------------------ turret

func _update_turret(delta: float) -> void:
	if turret_pivot == null:
		return
	var target_yaw := deg_to_rad(turret_target_local_deg)
	var target_elev := deg_to_rad(clampf(cannon_target_elev_deg, cannon_min_elev_deg, cannon_max_elev_deg))
	if turret_auto_aim:
		var to := aim_point_world - turret_pivot.global_position
		if to.length() > 0.05:
			var flat := Vector2(to.x, to.z).length()
			target_yaw = wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
			var elev_deg := rad_to_deg(atan2(to.y, maxf(flat, 0.001)))
			target_elev = deg_to_rad(clampf(elev_deg, cannon_min_elev_deg, cannon_max_elev_deg))
	turret_pivot.rotation.y = rotate_toward(turret_pivot.rotation.y, target_yaw, deg_to_rad(turret_traverse_deg) * delta)
	if cannon_pivot != null:
		var target_x := _cannon_rest_x - target_elev
		cannon_pivot.rotation.x = rotate_toward(cannon_pivot.rotation.x, target_x, deg_to_rad(cannon_elev_rate_deg) * delta)


func set_turret_local(yaw_deg: float, elev_deg: float) -> void:
	turret_auto_aim = false
	turret_target_local_deg = yaw_deg
	cannon_target_elev_deg = elev_deg


func snap_turret(yaw_deg: float, elev_deg: float) -> void:
	## Test helper: apply the target turret angles immediately (still clamped to the limits).
	turret_auto_aim = false
	turret_target_local_deg = yaw_deg
	cannon_target_elev_deg = clampf(elev_deg, cannon_min_elev_deg, cannon_max_elev_deg)
	if turret_pivot != null:
		turret_pivot.rotation.y = wrapf(deg_to_rad(turret_target_local_deg), -PI, PI)
	if cannon_pivot != null:
		cannon_pivot.rotation.x = _cannon_rest_x - deg_to_rad(cannon_target_elev_deg)


func aim_turret_at_world(world_point: Vector3) -> void:
	turret_auto_aim = true
	aim_point_world = world_point


func turret_yaw_deg() -> float:
	if turret_pivot == null:
		return 0.0
	return rad_to_deg(wrapf(turret_pivot.rotation.y, -PI, PI))


func cannon_elev_deg() -> float:
	if cannon_pivot == null:
		return 0.0
	return rad_to_deg(_cannon_rest_x - cannon_pivot.rotation.x)


func hull_yaw_deg() -> float:
	return rad_to_deg(wrapf(rotation.y, -PI, PI))


func speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func forward_speed() -> float:
	var f := _forward_dir()
	return Vector2(velocity.x, velocity.z).dot(Vector2(f.x, f.z))


func set_drive(throttle: float, steer: float = 0.0) -> void:
	drive_input = clampf(throttle, -1.0, 1.0)
	steer_input = clampf(steer, -1.0, 1.0)


func stop_drive() -> void:
	drive_input = 0.0
	steer_input = 0.0


func reset_to(pos: Vector3, yaw_deg: float) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	rotation.y = deg_to_rad(yaw_deg)
	velocity = Vector3.ZERO
	drive_input = 0.0
	steer_input = 0.0
	autopilot_mode = "idle"
	turret_auto_aim = false
	turret_target_local_deg = 0.0
	cannon_target_elev_deg = 0.0
	waypoints.clear()
	waypoint_index = 0
	waypoints_reached = 0
	_path = PackedVector3Array()
	_path_timer = 0.0
	_stuck_time = 0.0
	_reverse_time = 0.0
	distance_travelled = 0.0
	if turret_pivot != null:
		turret_pivot.rotation = Vector3.ZERO
	if cannon_pivot != null:
		cannon_pivot.rotation = Vector3(_cannon_rest_x, 0.0, 0.0)


# ------------------------------------------------------------------ autopilot

func set_nav_map(map: Node) -> void:
	nav_map = map


func set_follow_target(target: Node3D) -> void:
	follow_target = target


func set_waypoints(points: Array, loop: bool = true) -> void:
	waypoints.clear()
	for p in points:
		if p is Vector3:
			waypoints.append(p as Vector3)
	waypoint_loop = loop
	waypoint_index = 0
	waypoints_reached = 0
	_path = PackedVector3Array()
	_path_timer = 0.0
	_stuck_time = 0.0
	_reverse_time = 0.0
	drive_input = 0.0
	steer_input = 0.0
	autopilot_mode = "waypoints"


func set_autopilot_mode(mode: String) -> void:
	autopilot_mode = mode
	drive_input = 0.0
	steer_input = 0.0
	_path = PackedVector3Array()
	_path_timer = 0.0
	_path_goal = Vector3.ZERO
	_stuck_time = 0.0
	_reverse_time = 0.0
	waypoints_reached = 0
	turret_auto_aim = false


func _update_autopilot(delta: float) -> void:
	if autopilot_mode == "idle":
		return
	if _reverse_time > 0.0:
		_reverse_time -= delta
		drive_input = -0.6
		steer_input = _reverse_steer
		if _reverse_time <= 0.0:
			_stuck_time = 0.0
			_path = PackedVector3Array()
			_path_timer = 0.0
		return
	if autopilot_mode == "waypoints":
		_update_waypoints(delta)
	elif autopilot_mode == "follow_player":
		_update_follow(delta)


func _update_waypoints(delta: float) -> void:
	if waypoints.is_empty():
		drive_input = 0.0
		steer_input = 0.0
		return
	var target: Vector3 = waypoints[waypoint_index]
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist <= waypoint_stop_distance:
		waypoints_reached += 1
		waypoint_index += 1
		if waypoint_index >= waypoints.size():
			if waypoint_loop:
				waypoint_index = 0
			else:
				waypoint_index = waypoints.size() - 1
				drive_input = 0.0
				steer_input = 0.0
				autopilot_mode = "idle"
				return
		target = waypoints[waypoint_index]
		to = target - global_position
		to.y = 0.0
		dist = to.length()
	var want_yaw := atan2(to.x, to.z)
	var diff := wrapf(want_yaw - rotation.y, -PI, PI)
	steer_input = clampf(diff / deg_to_rad(18.0), -1.0, 1.0)
	drive_input = 1.0 if absf(diff) < deg_to_rad(40.0) else 0.0
	if drive_input > 0.0 and dist < 2.5:
		drive_input = clampf(dist / 2.5, 0.25, 1.0)
	_tick_stuck(delta)


func _update_follow(delta: float) -> void:
	if follow_target == null or not is_instance_valid(follow_target):
		drive_input = 0.0
		steer_input = 0.0
		return
	var player_pos := follow_target.global_position
	var to := player_pos - global_position
	to.y = 0.0
	var dist := to.length()
	turret_auto_aim = true
	aim_point_world = player_pos + Vector3(0.0, 1.2, 0.0)
	if dist <= follow_stop_distance:
		drive_input = 0.0
		steer_input = 0.0
		_path = PackedVector3Array()
		return
	var steer_pt := _nav_next_point(player_pos, delta)
	var to_pt := steer_pt - global_position
	to_pt.y = 0.0
	if to_pt.length() < 0.6:
		to_pt = to
	var want_yaw := atan2(to_pt.x, to_pt.z)
	var diff := wrapf(want_yaw - rotation.y, -PI, PI)
	steer_input = clampf(diff / deg_to_rad(18.0), -1.0, 1.0)
	drive_input = 1.0 if absf(diff) < deg_to_rad(35.0) else 0.0
	if dist < follow_stop_distance + 2.5:
		drive_input = minf(drive_input, clampf((dist - follow_stop_distance) / 2.5, 0.0, 1.0))
	_tick_stuck(delta)


func _nav_next_point(target: Vector3, delta: float) -> Vector3:
	## Follow the existing level navigation idea (AStarGrid2D built from the level JSON grid).
	if nav_map == null or not nav_map.has_method("get_path_points"):
		return target
	_path_timer -= delta
	if _path.is_empty() or _path_timer <= 0.0 or _path_goal.distance_to(target) > 1.5:
		var pts: PackedVector3Array = nav_map.call("get_path_points", global_position, target)
		_path = pts
		_path_timer = PATH_REPATH_INTERVAL
		_path_goal = target
	while _path.size() > 0:
		var p: Vector3 = _path[0]
		if Vector2(global_position.x - p.x, global_position.z - p.z).length() < 2.2:
			_path.remove_at(0)
		else:
			break
	if _path.size() > 0:
		return _path[0]
	return target


func _tick_stuck(delta: float) -> void:
	if drive_input > 0.4 and forward_speed() < 0.4:
		_stuck_time += delta
		if _stuck_time > STUCK_LIMIT:
			_stuck_time = 0.0
			_reverse_time = REVERSE_TIME
			_reverse_steer = -signf(steer_input) if absf(steer_input) > 0.05 else 1.0
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta)


func status() -> Dictionary:
	return {
		"variant": variant_id,
		"mode": autopilot_mode,
		"pos": [snappedf(global_position.x, 0.01), snappedf(global_position.y, 0.01), snappedf(global_position.z, 0.01)],
		"yaw_deg": snappedf(hull_yaw_deg(), 0.01),
		"speed": snappedf(speed(), 0.01),
		"on_floor": is_on_floor(),
		"turret_yaw_deg": snappedf(turret_yaw_deg(), 0.01),
		"cannon_elev_deg": snappedf(cannon_elev_deg(), 0.01),
		"waypoint_index": waypoint_index,
		"waypoints_reached": waypoints_reached,
	}
