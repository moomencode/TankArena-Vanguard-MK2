class_name TurretController3D
extends Node
## Keyboard control for a TurretMount3D.
##   Q / E  -> turret azimuth (independent of hull drive)
##   R / F  -> cannon elevation (independent, clamped by the mount)
## Also registers the Phase 9 prototype input actions at runtime, so project.godot is not edited.

const ACTION_KEYS := {
	"tank_forward": [KEY_W, KEY_UP],
	"tank_back": [KEY_S, KEY_DOWN],
	"tank_left": [KEY_A, KEY_LEFT],
	"tank_right": [KEY_D, KEY_RIGHT],
	"turret_left": [KEY_Q],
	"turret_right": [KEY_E],
	"cannon_up": [KEY_R],
	"cannon_down": [KEY_F],
	"fire_prototype": [KEY_SPACE],
	"toggle_debug": [KEY_F1],
	"camera_reset": [KEY_C],
}

var mount: TurretMount3D = null
var enabled: bool = true


static func ensure_input_actions() -> void:
	for action_name in ACTION_KEYS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, 0.2)
		var keys: Array = ACTION_KEYS[action_name]
		for keycode in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			if not InputMap.action_has_event(action_name, ev):
				InputMap.action_add_event(action_name, ev)


func bind(target_mount: TurretMount3D) -> void:
	mount = target_mount


func _process(delta: float) -> void:
	if not enabled:
		return
	var az_in: float = Input.get_axis("turret_left", "turret_right")
	var el_in: float = Input.get_axis("cannon_down", "cannon_up")
	apply_inputs(az_in, el_in, delta)


## Testable entry point: inputs in [-1, 1].
func apply_inputs(azimuth_input: float, elevation_input: float, delta: float) -> void:
	if mount == null or not mount.is_configured:
		return
	if azimuth_input != 0.0:
		mount.add_azimuth(deg_to_rad(mount.azimuth_speed_deg) * clampf(azimuth_input, -1.0, 1.0) * delta)
	if elevation_input != 0.0:
		mount.add_elevation(deg_to_rad(mount.elevation_speed_deg) * clampf(elevation_input, -1.0, 1.0) * delta)
