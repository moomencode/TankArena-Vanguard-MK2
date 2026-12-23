class_name PrototypeProjectile3D
extends Node3D
## PLACEHOLDER projectile, used ONLY to verify muzzle direction in the Phase 9 prototype.
## No damage, no collision, no weapon system. Labelled as a prototype in-world.

const SPEED_MPS := 45.0

var direction: Vector3 = Vector3.FORWARD
var lifetime_s: float = 2.0


func launch(origin: Vector3, dir: Vector3) -> void:
	global_position = origin
	if dir.length_squared() > 1e-12:
		direction = dir.normalized()


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	mi.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.2)
	mi.material_override = mat
	add_child(mi)
	var label := Label3D.new()
	label.text = "PROTOTYPE SHOT (no damage)"
	label.pixel_size = 0.004
	label.position = Vector3(0.0, 0.4, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)


func _process(delta: float) -> void:
	global_position += direction * SPEED_MPS * delta
	lifetime_s -= delta
	if lifetime_s <= 0.0:
		queue_free()
