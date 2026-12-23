class_name TurretMount3D
extends Node3D
## Reusable 3D turret mount (Phase 9).
##
## Usage:
##   var mount := TurretMount3D.new()
##   mount.configure("turret_01")          # loads GLB, finds pivots, builds Muzzle marker
##   mount.attach_to_anchor(chassis_root)  # re-parents under TURRET_MOUNT_ANCHOR
##   mount.set_azimuth(deg_to_rad(90.0))   # independent 360-degree azimuth
##   mount.set_elevation(deg_to_rad(10.0)) # independent cannon elevation (clamped)
##
## Orientation rule (Phase 8B finding, now implemented as data-driven correction):
##   production turret GLBs point their weapon toward -Z, the chassis forward is +Z.
##   configure() computes a yaw from the catalog weapon_forward and applies it to an
##   "Orientation" wrapper node. The GLB itself is never rotated, scaled or edited.
##
## Articulation: the GLB pivot nodes (Azimuth_Pivot, Weapon_Elevation_Pivot) are
## driven directly. Their rest rotations are preserved; only the azimuth (about Y)
## and elevation (about the local X of the trunnion) are added on top.

signal azimuth_changed(azimuth_rad: float)
signal elevation_changed(elevation_rad: float)

## Prototype defaults. These are NOT measured mechanical limits.
const DEFAULT_ELEVATION_MIN_DEG := -8.0
const DEFAULT_ELEVATION_MAX_DEG := 20.0

@export var turret_key: String = TankCatalog3D.DEFAULT_TURRET_KEY
@export var azimuth_speed_deg: float = 120.0
@export var elevation_speed_deg: float = 60.0
@export var elevation_min_deg: float = DEFAULT_ELEVATION_MIN_DEG
@export var elevation_max_deg: float = DEFAULT_ELEVATION_MAX_DEG

var last_error: String = ""
var is_configured: bool = false

var _definition: Dictionary = {}
var _orientation: Node3D = null
var _model: Node3D = null
var _azimuth_node: Node3D = null
var _elevation_node: Node3D = null
var _muzzle: Marker3D = null
var _bore_base: Marker3D = null
var _azimuth_rest: Basis = Basis.IDENTITY
var _elevation_rest: Basis = Basis.IDENTITY
var _azimuth_rad: float = 0.0
var _elevation_rad: float = 0.0
var _correction_yaw_rad: float = 0.0
var _rest_bore_pitch_rad: float = 0.0
## +1 when a positive rotation about the trunnion X axis raises the bore (weapon toward -Z in model space),
## -1 when the model's weapon points toward +Z (e.g. temporary turret). Found by the runtime matrix.
var _elevation_sign: float = 1.0


## Yaw (rotation about +Y) that carries weapon_forward onto target_forward in the XZ plane.
## Godot Basis(UP, a) maps +Z to (sin a, 0, cos a), so heading(v) = atan2(v.x, v.z)
## and the required yaw is heading(target) - heading(weapon).
static func compute_correction_yaw(weapon_forward: Vector3, target_forward: Vector3) -> float:
	var wf := Vector3(weapon_forward.x, 0.0, weapon_forward.z)
	var tf := Vector3(target_forward.x, 0.0, target_forward.z)
	if wf.length_squared() < 1e-12 or tf.length_squared() < 1e-12:
		return 0.0
	return wrapf(atan2(tf.x, tf.z) - atan2(wf.x, wf.z), -PI, PI)


func configure(key: String) -> bool:
	_clear_built_nodes()
	turret_key = key
	var def: Dictionary = TankCatalog3D.turret_def(key)
	if def.is_empty():
		return _fail("unknown turret key: %s" % key)
	_definition = def
	var path: String = def["path"]
	var packed := load(path) as PackedScene
	if packed == null:
		return _fail("turret scene missing or not imported: %s" % path)
	var weapon_forward: Vector3 = def["weapon_forward"]
	_correction_yaw_rad = compute_correction_yaw(weapon_forward, TankCatalog3D.CHASSIS_FORWARD)
	_elevation_sign = -1.0 if weapon_forward.z > 0.0 else 1.0

	_orientation = Node3D.new()
	_orientation.name = "Orientation"
	_orientation.rotation = Vector3(0.0, _correction_yaw_rad, 0.0)
	add_child(_orientation)

	_model = packed.instantiate() as Node3D
	if _model == null:
		return _fail("turret root is not a Node3D: %s" % path)
	_model.name = "TurretModel"
	_orientation.add_child(_model)

	var az_name: String = def["azimuth_pivot"]
	if az_name == "":
		_azimuth_node = _model
	else:
		_azimuth_node = _model.find_child(az_name, true, false) as Node3D
	var el_name: String = def["elevation_pivot"]
	_elevation_node = _model.find_child(el_name, true, false) as Node3D
	if _azimuth_node == null or _elevation_node == null:
		return _fail("pivot missing for %s (azimuth='%s', elevation='%s')" % [key, az_name, el_name])

	_azimuth_rest = _azimuth_node.transform.basis
	_elevation_rest = _elevation_node.transform.basis

	# Muzzle marker: measured tip position expressed in the elevation pivot's local frame at rest.
	# Bore reference: optional catalog bore_base (a point on the real barrel axis at the
	# trunnion plane); defaults to the trunnion centre when the barrel is on the centreline.
	var muzzle_model: Vector3 = def["muzzle"]
	var elev_in_model: Transform3D = _transform_in_model(_elevation_node)
	var bore_base_model: Vector3 = def.get("bore_base", elev_in_model.origin)
	var bore_model: Vector3 = muzzle_model - bore_base_model
	var horizontal_len: float = Vector2(bore_model.x, bore_model.z).length()
	_rest_bore_pitch_rad = atan2(bore_model.y, horizontal_len)
	_muzzle = Marker3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = elev_in_model.affine_inverse() * muzzle_model
	_elevation_node.add_child(_muzzle)
	_bore_base = Marker3D.new()
	_bore_base.name = "BoreReference"
	_bore_base.position = elev_in_model.affine_inverse() * bore_base_model
	_elevation_node.add_child(_bore_base)

	set_azimuth(0.0)
	set_elevation(0.0)
	is_configured = true
	last_error = ""
	return true


## Re-parents this mount under the chassis TURRET_MOUNT_ANCHOR node.
func attach_to_anchor(chassis_root: Node) -> bool:
	var anchor := chassis_root.find_child(TankCatalog3D.ANCHOR_NODE_NAME, true, false) as Node3D
	if anchor == null:
		return _fail("%s not found under %s" % [TankCatalog3D.ANCHOR_NODE_NAME, chassis_root.name])
	var old_parent := get_parent()
	if old_parent != null:
		old_parent.remove_child(self)
	anchor.add_child(self)
	transform = Transform3D.IDENTITY
	return true


func set_azimuth(angle_rad: float) -> void:
	if _azimuth_node == null:
		return
	_azimuth_rad = wrapf(angle_rad, -PI, PI)
	_apply_angles()
	azimuth_changed.emit(_azimuth_rad)


func add_azimuth(delta_rad: float) -> void:
	set_azimuth(_azimuth_rad + delta_rad)


func set_elevation(angle_rad: float) -> void:
	if _elevation_node == null:
		return
	var lo: float = deg_to_rad(elevation_min_deg)
	var hi: float = deg_to_rad(elevation_max_deg)
	_elevation_rad = clampf(angle_rad, lo, hi)
	_apply_angles()
	elevation_changed.emit(_elevation_rad)


func add_elevation(delta_rad: float) -> void:
	set_elevation(_elevation_rad + delta_rad)


func get_azimuth() -> float:
	return _azimuth_rad


func get_elevation() -> float:
	return _elevation_rad


func get_elevation_limits_rad() -> Vector2:
	return Vector2(deg_to_rad(elevation_min_deg), deg_to_rad(elevation_max_deg))


func get_rest_bore_pitch_rad() -> float:
	return _rest_bore_pitch_rad


func get_correction_yaw_rad() -> float:
	return _correction_yaw_rad


func get_turret_key() -> String:
	return turret_key


func get_muzzle() -> Marker3D:
	return _muzzle


func get_turret_model() -> Node3D:
	return _model


func get_elevation_pivot() -> Node3D:
	return _elevation_node


## Bore direction in world space: from the elevation pivot toward the muzzle tip.
func get_bore_direction() -> Vector3:
	if _muzzle == null or _elevation_node == null:
		return Vector3.ZERO
	var ref_node: Node3D = _bore_base if _bore_base != null else _elevation_node
	var d: Vector3 = _muzzle.global_position - ref_node.global_position
	if d.length_squared() < 1e-12:
		return Vector3.ZERO
	return d.normalized()


## Bore direction expressed in the mount's parent frame (the chassis frame when attached).
func get_bore_direction_in_frame() -> Vector3:
	return global_transform.basis.inverse() * get_bore_direction()


func get_debug_info() -> Dictionary:
	return {
		"turret_key": turret_key,
		"azimuth_deg": rad_to_deg(_azimuth_rad),
		"elevation_deg": rad_to_deg(_elevation_rad),
		"correction_yaw_deg": rad_to_deg(_correction_yaw_rad),
		"rest_bore_pitch_deg": rad_to_deg(_rest_bore_pitch_rad),
	}


func _apply_angles() -> void:
	_azimuth_node.transform.basis = _azimuth_rest * Basis(Vector3.UP, _azimuth_rad)
	_elevation_node.transform.basis = _elevation_rest * Basis(Vector3.RIGHT, _elevation_rad * _elevation_sign)


## Accumulated local transform of node relative to the turret model root (rest pose).
func _transform_in_model(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node3D = node
	while n != null and n != _model:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _clear_built_nodes() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_orientation = null
	_model = null
	_azimuth_node = null
	_elevation_node = null
	_muzzle = null
	_bore_base = null
	is_configured = false


func _fail(message: String) -> bool:
	last_error = message
	push_error("TurretMount3D: " + message)
	return false
