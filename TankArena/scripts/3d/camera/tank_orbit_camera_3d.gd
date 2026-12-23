class_name TankOrbitCamera3D
extends Camera3D
## Third-person follow/orbit camera for the Phase 9 prototype.
## Starts behind the hull, follows smoothly, right-drag orbits, wheel zooms, C resets.

@export var distance_m: float = 16.0
@export var min_distance_m: float = 6.0
@export var max_distance_m: float = 40.0
@export var pitch_deg: float = 22.0
@export var focus_height_m: float = 2.0
@export var follow_speed: float = 6.0

var orbit_yaw_rad: float = 0.0
var _target: Node3D = null
var _dragging: bool = false
var _initialized: bool = false


func _ready() -> void:
	top_level = true


func set_target(target: Node3D) -> void:
	_target = target
	_initialized = false


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance_m = maxf(min_distance_m, distance_m - 1.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance_m = minf(max_distance_m, distance_m + 1.5)
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _dragging:
		orbit_yaw_rad -= mm.relative.x * 0.008
		return
	if event.is_action_pressed("camera_reset"):
		orbit_yaw_rad = 0.0


func _process(delta: float) -> void:
	if _target == null:
		return
	var yaw: float = _target.global_rotation.y + orbit_yaw_rad
	var focus: Vector3 = _target.global_position + Vector3.UP * focus_height_m
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var p: float = deg_to_rad(pitch_deg)
	var desired: Vector3 = focus - fwd * distance_m * cos(p) + Vector3.UP * distance_m * sin(p)
	if not _initialized:
		global_position = desired
		_initialized = true
	else:
		global_position = global_position.lerp(desired, clampf(follow_speed * delta, 0.0, 1.0))
	look_at(focus, Vector3.UP)
