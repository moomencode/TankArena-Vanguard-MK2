class_name TankChassisController3D
extends CharacterBody3D
## Keyboard-driven chassis for the Phase 9 3D prototype.
##  - forward/back drives along the chassis +Z axis
##  - left/right turns the HULL only
## The turret mount is a child of the chassis anchor. Hull yaw carries the turret with it,
## but turret azimuth/elevation are stored in the mount and are never changed here.

@export var move_speed_mps: float = 6.0
@export var turn_speed_deg_s: float = 75.0
@export var gravity_mps2: float = 20.0
@export var read_input_actions: bool = true

var last_forward_input: float = 0.0
var last_turn_input: float = 0.0


func _physics_process(delta: float) -> void:
	if not read_input_actions:
		return
	var forward_in: float = Input.get_axis("tank_back", "tank_forward")
	var turn_in: float = Input.get_axis("tank_left", "tank_right")
	apply_drive(forward_in, turn_in, delta)


## Testable drive entry point (no Input dependency).
func apply_drive(forward_input: float, turn_input: float, delta: float) -> void:
	last_forward_input = clampf(forward_input, -1.0, 1.0)
	last_turn_input = clampf(turn_input, -1.0, 1.0)
	rotation.y += deg_to_rad(turn_speed_deg_s) * last_turn_input * delta

	var fwd: Vector3 = get_forward_world()
	velocity.x = fwd.x * last_forward_input * move_speed_mps
	velocity.z = fwd.z * last_forward_input * move_speed_mps
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity_mps2 * delta
	move_and_slide()


func get_forward_world() -> Vector3:
	var fwd: Vector3 = global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 1e-12:
		return Vector3.ZERO
	return fwd.normalized()
