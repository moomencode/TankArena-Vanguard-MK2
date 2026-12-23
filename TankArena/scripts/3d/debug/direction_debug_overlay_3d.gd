class_name DirectionDebugOverlay3D
extends Node3D
## Debug-only overlay for the Phase 9 prototype (not gameplay visuals; toggle with F1).
##   blue arrow  : hull forward (+Z)
##   red line    : turret bore (elevation pivot -> muzzle tip)
##   yellow cross: Muzzle marker
##   white ring  : turret base radius at the mount anchor plane

const BASE_RING_RADIUS_M := 0.862
const RING_SEGMENTS := 48

var mount: TurretMount3D = null
var hull: Node3D = null
var _im: ImmediateMesh = null
var _mat: StandardMaterial3D = null


func _ready() -> void:
	top_level = true
	_im = ImmediateMesh.new()
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = true
	var mi := MeshInstance3D.new()
	mi.name = "Lines"
	mi.mesh = _im
	add_child(mi)


func set_targets(target_mount: TurretMount3D, target_hull: Node3D) -> void:
	mount = target_mount
	hull = target_hull


func _process(_delta: float) -> void:
	_im.clear_surfaces()
	if mount == null or hull == null or not mount.is_configured:
		return
	var muzzle: Marker3D = mount.get_muzzle()
	var anchor_pos: Vector3 = mount.global_position
	var hull_fwd: Vector3 = hull.global_transform.basis.z
	var bore: Vector3 = mount.get_bore_direction()
	var muzzle_pos: Vector3 = muzzle.global_position

	_im.surface_begin(Mesh.PRIMITIVE_LINES, _mat)
	var lift := Vector3.UP * 0.25
	_line(anchor_pos + lift, anchor_pos + lift + hull_fwd * 6.0, Color(0.25, 0.6, 1.0))
	_line(muzzle_pos, muzzle_pos + bore * 8.0, Color(1.0, 0.2, 0.2))
	_cross(muzzle_pos, 0.25, Color(1.0, 0.95, 0.2))
	var prev := anchor_pos + Vector3(BASE_RING_RADIUS_M, 0.0, 0.0)
	for i in range(1, RING_SEGMENTS + 1):
		var a: float = TAU * float(i) / float(RING_SEGMENTS)
		var next := anchor_pos + Vector3(cos(a) * BASE_RING_RADIUS_M, 0.0, sin(a) * BASE_RING_RADIUS_M)
		_line(prev, next, Color(0.95, 0.95, 0.95))
		prev = next
	_im.surface_end()


func _line(a: Vector3, b: Vector3, c: Color) -> void:
	_im.surface_set_color(c)
	_im.surface_add_vertex(a)
	_im.surface_set_color(c)
	_im.surface_add_vertex(b)


func _cross(p: Vector3, size: float, c: Color) -> void:
	_line(p - Vector3.RIGHT * size, p + Vector3.RIGHT * size, c)
	_line(p - Vector3.UP * size, p + Vector3.UP * size, c)
	_line(p - Vector3.BACK * size, p + Vector3.BACK * size, c)
