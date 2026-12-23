extends SceneTree
## Phase 9 dedicated 3D tests (independent of the legacy 2D tests/TestRunner).
## Run from the TankArena folder:
##   godot --headless --path . --script res://tests/phase9_3d/phase9_3d_tests.gd
## Exit code 0 only when every check passes. No check is skipped or weakened.

const TOL_POS := 0.005
const TOL_ANG_DEG := 0.5
const PROTOTYPE_SCENE := "res://scenes/3d_prototype/Phase9_3D_Tank_Test.tscn"
const SCRIPTS := [
	"res://scripts/3d/mount/tank_catalog_3d.gd",
	"res://scripts/3d/mount/turret_mount_3d.gd",
	"res://scripts/3d/tank/tank_chassis_controller_3d.gd",
	"res://scripts/3d/tank/turret_controller_3d.gd",
	"res://scripts/3d/camera/tank_orbit_camera_3d.gd",
	"res://scripts/3d/debug/direction_debug_overlay_3d.gd",
	"res://scripts/3d/debug/prototype_projectile_3d.gd",
	"res://scripts/3d/prototype/phase9_3d_tank_test.gd",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array = []


func _init() -> void:
	_run_all.call_deferred()


func check(label: String, ok: bool, detail: String = "") -> void:
	var suffix := ""
	if detail != "":
		suffix = "  [" + detail + "]"
	if ok:
		_passed += 1
		print("PASS  " + label + suffix)
	else:
		_failed += 1
		_failures.append(label)
		print("FAIL  " + label + suffix)


func _run_all() -> void:
	await process_frame
	_test_scripts_and_assets()
	_test_catalog()
	_test_chassis_anchor()
	_test_turret_pivots_and_base()
	await _test_mount_assembly()
	await _test_articulation()
	await _test_chassis_isolation()
	await _test_prototype_scene()
	_test_main_scene_unchanged()
	print("PHASE9 3D TESTS PASSED: %d  FAILED: %d" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			print("  failed: " + f)
	quit(0 if _failed == 0 else 1)


# ---------- helpers ----------

func _make_tank(chassis_key: String, turret_key: String) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var packed := load(TankCatalog3D.chassis_path(chassis_key)) as PackedScene
	var model := packed.instantiate() as Node3D
	model.name = "Chassis"
	holder.add_child(model)
	var mount := TurretMount3D.new()
	mount.configure(turret_key)
	mount.attach_to_anchor(model)
	return {"holder": holder, "model": model, "mount": mount}


func _free_tank(t: Dictionary) -> void:
	var holder: Node3D = t["holder"]
	root.remove_child(holder)
	holder.free()


func _bore_hull(t: Dictionary) -> Vector3:
	var model: Node3D = t["model"]
	var mount: TurretMount3D = t["mount"]
	return model.global_transform.basis.inverse() * mount.get_bore_direction()


func _heading_deg(v: Vector3) -> float:
	return rad_to_deg(atan2(v.x, v.z))


func _ang_err_deg(a: float, b: float) -> float:
	return absf(rad_to_deg(wrapf(deg_to_rad(a - b), -PI, PI)))


func _vec_close(a: Vector3, b: Vector3, tol: float) -> bool:
	return a.distance_to(b) <= tol


func _basis_close(a: Basis, b: Basis, tol: float) -> bool:
	for i in range(3):
		if not _vec_close(a[i], b[i], tol):
			return false
	return true


# ---------- tests ----------

func _test_scripts_and_assets() -> void:
	for path in SCRIPTS:
		var s := load(path) as Script
		check("script loads and compiles: " + path.get_file(), s != null and s.can_instantiate())
	for key in TankCatalog3D.chassis_keys():
		var p: String = TankCatalog3D.chassis_path(key)
		check("chassis GLB present and imported: " + key, ResourceLoader.exists(p))
	for key in TankCatalog3D.turret_keys():
		var def: Dictionary = TankCatalog3D.turret_def(key)
		var p: String = def["path"]
		check("turret GLB present and imported: " + key, ResourceLoader.exists(p))
	check("prototype scene present", ResourceLoader.exists(PROTOTYPE_SCENE))
	check("player tank GLB present", ResourceLoader.exists("res://assets/player_tank/tank-arena-vanguard-mk2.glb"))


func _test_catalog() -> void:
	var ok_forward := true
	var ok_muzzle := true
	for key in TankCatalog3D.turret_keys():
		var def: Dictionary = TankCatalog3D.turret_def(key)
		var wf: Vector3 = def["weapon_forward"]
		if absf(wf.length() - 1.0) > 1e-6:
			ok_forward = false
		var mz: Vector3 = def["muzzle"]
		if mz.length() < 0.5:
			ok_muzzle = false
	check("catalog: every turret has a unit weapon_forward", ok_forward)
	check("catalog: every turret has a muzzle point away from origin", ok_muzzle)
	check("catalog: 11 turret entries (10 production + temporary)", TankCatalog3D.turret_keys().size() == 11)
	check("catalog: 11 chassis entries (10 + Heavy Rev02)", TankCatalog3D.chassis_keys().size() == 11)


func _test_chassis_anchor() -> void:
	var packed := load(TankCatalog3D.chassis_path("chassis_03_heavy")) as PackedScene
	var model := packed.instantiate() as Node3D
	root.add_child(model)
	var anchor := model.find_child("TURRET_MOUNT_ANCHOR", true, false) as Node3D
	check("chassis contains TURRET_MOUNT_ANCHOR", anchor != null)
	if anchor != null:
		check("anchor local position = (0, 1.94, 0) +/- 5 mm", _vec_close(anchor.position, Vector3(0, 1.94, 0), TOL_POS), str(anchor.position))
		check("anchor has identity rotation", _basis_close(anchor.transform.basis, Basis.IDENTITY, 1e-4))
	check("chassis model hull forward is +Z (basis.z == (0,0,1))", _vec_close(model.global_transform.basis.z, Vector3(0, 0, 1), 1e-4))
	root.remove_child(model)
	model.free()


func _test_turret_pivots_and_base() -> void:
	var def: Dictionary = TankCatalog3D.turret_def("turret_01")
	var packed := load(def["path"]) as PackedScene
	var m := packed.instantiate() as Node3D
	root.add_child(m)
	var az := m.find_child("Azimuth_Pivot", true, false) as Node3D
	var el := m.find_child("Weapon_Elevation_Pivot", true, false) as Node3D
	check("turret_01 has Azimuth_Pivot and Weapon_Elevation_Pivot nodes", az != null and el != null)
	if az != null and el != null:
		check("Azimuth_Pivot rest rotation is identity (translation only)", _basis_close(az.transform.basis, Basis.IDENTITY, 1e-4))
		check("Azimuth_Pivot local position = (0, 0.16, 0)", _vec_close(az.position, Vector3(0, 0.16, 0), TOL_POS), str(az.position))
		check("Weapon_Elevation_Pivot rest rotation is identity", _basis_close(el.transform.basis, Basis.IDENTITY, 1e-4))
	var base_r: float = def["base_radius"]
	var half_x := 0.0
	var half_z := 0.0
	var found_base := false
	var inv_m := m.global_transform.affine_inverse()
	for mi in _mesh_instances(m):
		if _has_ancestor_named(mi, "Mount_Base"):
			found_base = true
			# AABB expressed in turret-root space; per-axis half-extent = base radius for a round base.
			var aabb: AABB = (inv_m * mi.global_transform) * mi.get_aabb()
			half_x = maxf(half_x, maxf(absf(aabb.position.x), absf(aabb.end.x)))
			half_z = maxf(half_z, maxf(absf(aabb.position.z), absf(aabb.end.z)))
	check("turret base (Mount_Base) meshes found", found_base)
	check("turret base half-extent X and Z within 0.01 m of catalog radius 0.862",
		absf(half_x - base_r) < 0.01 and absf(half_z - base_r) < 0.01, "x=%.4f z=%.4f" % [half_x, half_z])
	root.remove_child(m)
	m.free()


func _test_mount_assembly() -> void:
	# Production turret on the Heavy chassis: must be mounted at the anchor and bore along hull +Z.
	var t := _make_tank("chassis_03_heavy", "turret_01")
	var mount: TurretMount3D = t["mount"]
	var model: Node3D = t["model"]
	check("turret_01 configures without error", mount.is_configured, mount.last_error)
	var anchor := model.find_child("TURRET_MOUNT_ANCHOR", true, false) as Node3D
	check("mount attached under TURRET_MOUNT_ANCHOR", mount.get_parent() == anchor)
	check("turret base origin coincides with anchor (world) +/- 5 mm",
		_vec_close(mount.get_turret_model().global_position, anchor.global_position, TOL_POS))
	check("turret base sits on plane y = 1.94 m", absf(mount.get_turret_model().global_position.y - 1.94) < TOL_POS)
	check("production weapon correction is 180 deg (-Z -> +Z)", absf(absf(mount.get_correction_yaw_rad()) - PI) < 1e-4, "%.4f rad" % mount.get_correction_yaw_rad())
	var bore := _bore_hull(t)
	check("bore at rest points along hull forward (+Z), horizontal error < 0.5 deg", _ang_err_deg(_heading_deg(bore), 0.0) < TOL_ANG_DEG, "heading=%.3f" % _heading_deg(bore))
	var muzzle_hull := model.global_transform.affine_inverse() * mount.get_muzzle().global_position
	check("muzzle at hull frame (0, 1.94+0.521, +1.71) within 5 mm",
		_vec_close(muzzle_hull, Vector3(0.0, 1.94 + 0.521, 1.71), TOL_POS), str(muzzle_hull))
	# Geometry cross-check: farthest +Z point of the weapon meshes in hull frame must equal the muzzle z.
	var inv := model.global_transform.affine_inverse()
	var max_z := -1e9
	for mi in _mesh_instances(model):
		if _has_ancestor_named(mi, "Weapon_Elevation_Pivot"):
			var aabb: AABB = (inv * mi.global_transform) * mi.get_aabb()
			max_z = maxf(max_z, aabb.end.z)
	check("muzzle z equals geometric weapon tip z (AABB) within 0.02 m", absf(max_z - muzzle_hull.z) < 0.02, "geom=%.4f muzzle=%.4f" % [max_z, muzzle_hull.z])
	_free_tank(t)

	# Temporary model: already +Z, correction must be zero.
	var t2 := _make_tank("chassis_03_heavy", "temp_enemy")
	var m2: TurretMount3D = t2["mount"]
	check("temporary turret needs no yaw correction", absf(m2.get_correction_yaw_rad()) < 1e-6)
	check("temporary turret bore aligns with hull +Z", _ang_err_deg(_heading_deg(_bore_hull(t2)), 0.0) < TOL_ANG_DEG)
	_free_tank(t2)

	# Temporary model (+Z weapon): positive elevation must still RAISE the bore (sign-aware elevation).
	var t3 := _make_tank("chassis_03_heavy", "temp_enemy")
	var m3: TurretMount3D = t3["mount"]
	var rest3 := rad_to_deg(m3.get_rest_bore_pitch_rad())
	m3.set_elevation(deg_to_rad(10.0))
	var up3 := rad_to_deg(asin(clampf(_bore_hull(t3).y, -1.0, 1.0)))
	check("temporary turret: elevation +10 raises bore by 10 deg (+/- 0.5)", absf((up3 - rest3) - 10.0) < TOL_ANG_DEG, "delta=%.3f" % (up3 - rest3))
	m3.set_elevation(0.0)
	_free_tank(t3)

	# Pure function check for the correction formula.
	check("compute_correction_yaw(-Z -> +Z) = PI", absf(absf(TurretMount3D.compute_correction_yaw(Vector3(0, 0, -1), Vector3(0, 0, 1))) - PI) < 1e-6)
	check("compute_correction_yaw(+X -> +Z) = -PI/2", absf(TurretMount3D.compute_correction_yaw(Vector3(1, 0, 0), Vector3(0, 0, 1)) + PI / 2.0) < 1e-6)
	check("compute_correction_yaw(+Z -> +Z) = 0", absf(TurretMount3D.compute_correction_yaw(Vector3(0, 0, 1), Vector3(0, 0, 1))) < 1e-6)
	await process_frame


func _test_articulation() -> void:
	var t := _make_tank("chassis_03_heavy", "turret_01")
	var mount: TurretMount3D = t["mount"]
	var model: Node3D = t["model"]
	var chassis_basis_before := model.global_transform.basis
	var chassis_origin_before := model.global_transform.origin
	var el_pivot_before := mount.get_elevation_pivot().global_position

	mount.set_azimuth(deg_to_rad(90.0))
	var bore := _bore_hull(t)
	check("azimuth +90 deg: bore swings to hull +X (heading 90 +/- 0.5)", _ang_err_deg(_heading_deg(bore), 90.0) < TOL_ANG_DEG, "heading=%.3f" % _heading_deg(bore))
	check("azimuth +90 deg: elevation unchanged (0)", absf(mount.get_elevation()) < 1e-9)
	check("azimuth changes do not move the chassis", _basis_close(model.global_transform.basis, chassis_basis_before, 1e-5) and _vec_close(model.global_transform.origin, chassis_origin_before, 1e-5))

	var max_err := 0.0
	for i in range(0, 37):
		var a: float = deg_to_rad(float(i) * 10.0)
		mount.set_azimuth(a)
		max_err = maxf(max_err, _ang_err_deg(_heading_deg(_bore_hull(t)), rad_to_deg(mount.get_azimuth())))
	check("full 360 deg azimuth sweep: bore heading tracks azimuth (max err < 0.5 deg)", max_err < TOL_ANG_DEG, "max=%.4f" % max_err)
	mount.set_azimuth(0.0)
	check("azimuth returns to hull forward after 360 deg", _ang_err_deg(_heading_deg(_bore_hull(t)), 0.0) < TOL_ANG_DEG)

	var rest_pitch_deg := rad_to_deg(mount.get_rest_bore_pitch_rad())
	mount.set_elevation(deg_to_rad(10.0))
	var pitch_up := rad_to_deg(asin(clampf(_bore_hull(t).y, -1.0, 1.0)))
	check("elevation +10 deg raises bore by 10 deg (+/- 0.5 deg over rest pitch)", absf((pitch_up - rest_pitch_deg) - 10.0) < TOL_ANG_DEG, "pitch=%.3f rest=%.3f" % [pitch_up, rest_pitch_deg])
	check("elevation keeps the trunnion (elevation pivot) fixed in world",
		_vec_close(mount.get_elevation_pivot().global_position, el_pivot_before, 1e-4))
	check("elevation does not change azimuth", absf(mount.get_azimuth()) < 1e-9)
	mount.set_elevation(deg_to_rad(-5.0))
	var pitch_dn := rad_to_deg(asin(clampf(_bore_hull(t).y, -1.0, 1.0)))
	check("elevation -5 deg lowers bore by 5 deg", absf((pitch_dn - rest_pitch_deg) + 5.0) < TOL_ANG_DEG, "pitch=%.3f" % pitch_dn)
	mount.set_elevation(deg_to_rad(90.0))
	check("elevation clamps at max (20 deg)", absf(rad_to_deg(mount.get_elevation()) - 20.0) < 1e-4, "%.3f" % rad_to_deg(mount.get_elevation()))
	mount.set_elevation(deg_to_rad(-90.0))
	check("elevation clamps at min (-8 deg)", absf(rad_to_deg(mount.get_elevation()) + 8.0) < 1e-4, "%.3f" % rad_to_deg(mount.get_elevation()))
	mount.set_elevation(0.0)
	check("chassis still unchanged after articulation", _basis_close(model.global_transform.basis, chassis_basis_before, 1e-5))
	_free_tank(t)

	# Independent check on a second production turret (different pivots/muzzle, same API).
	var t5 := _make_tank("chassis_03_heavy", "turret_05")
	var m5: TurretMount3D = t5["mount"]
	m5.set_azimuth(deg_to_rad(-45.0))
	m5.set_elevation(deg_to_rad(6.0))
	var bore5 := _bore_hull(t5)
	check("turret_05 azimuth -45 deg tracks (heading err < 0.5)", _ang_err_deg(_heading_deg(bore5), -45.0) < TOL_ANG_DEG, "heading=%.3f" % _heading_deg(bore5))
	_free_tank(t5)
	await process_frame


func _test_chassis_isolation() -> void:
	# Drive/turn logic is tested on the real prototype scene instance.
	var packed := load(PROTOTYPE_SCENE) as PackedScene
	var proto := packed.instantiate() as Phase9TankTest
	root.add_child(proto)
	await process_frame
	await process_frame
	var body: TankChassisController3D = proto.chassis_body
	var mount: TurretMount3D = proto.mount
	check("prototype builds the tank without error", proto.build_error == "", proto.build_error)
	check("prototype has a chassis body and a configured mount", body != null and mount != null and mount.is_configured)
	if body != null and mount != null:
		# Take manual control: disable the Input-driven _physics_process and step real physics frames.
		body.read_input_actions = false
		body.global_position = Vector3(0.0, 0.0, 0.0)
		body.rotation = Vector3.ZERO
		mount.set_azimuth(deg_to_rad(45.0))
		await physics_frame
		var z0 := body.global_position.z
		for i in range(30):
			body.apply_drive(1.0, 0.0, 1.0 / 60.0)
			await physics_frame
		var moved := body.global_position.z - z0
		check("W drive moves chassis along +Z (6 m/s x 0.5 s = 3 m, +/- 0.5)", absf(moved - 3.0) < 0.5, "moved=%.3f" % moved)
		check("turret azimuth preserved during hull drive (45 deg)", absf(rad_to_deg(mount.get_azimuth()) - 45.0) < 1e-4)
		var yaw0 := body.rotation.y
		var bore_world_before := mount.get_bore_direction()
		for i in range(30):
			body.apply_drive(0.0, 1.0, 1.0 / 60.0)
		var dyaw := body.rotation.y - yaw0
		check("D turn rotates hull yaw by 75 deg/s x 0.5 s (+/- 0.5 deg)", absf(rad_to_deg(dyaw) - 37.5) < TOL_ANG_DEG, "dyaw=%.3f" % rad_to_deg(dyaw))
		check("turret azimuth preserved during hull turn (still 45 deg)", absf(rad_to_deg(mount.get_azimuth()) - 45.0) < 1e-4)
		var bore_world_after := mount.get_bore_direction()
		check("world bore direction follows hull yaw (changed)", bore_world_before.distance_to(bore_world_after) > 0.1)
		check("hull-frame azimuth still 45 deg after hull turn", _ang_err_deg(_heading_deg(_bore_hull_proto(proto)), 45.0) < TOL_ANG_DEG,
			"heading=%.3f" % _heading_deg(_bore_hull_proto(proto)))
		# Fire placeholder projectile and check it leaves along the bore.
		var shot: PrototypeProjectile3D = proto.fire_prototype()
		check("placeholder projectile spawns from muzzle", shot != null)
		if shot != null:
			check("placeholder projectile direction equals bore direction", shot.direction.dot(mount.get_bore_direction()) > 0.9999)
	root.remove_child(proto)
	proto.free()
	await process_frame


func _bore_hull_proto(proto: Phase9TankTest) -> Vector3:
	return proto.chassis_body.global_transform.basis.inverse() * proto.mount.get_bore_direction()


func _test_prototype_scene() -> void:
	var packed := load(PROTOTYPE_SCENE) as PackedScene
	check("prototype scene loads as PackedScene", packed != null)
	var proto := packed.instantiate() as Phase9TankTest
	root.add_child(proto)
	await process_frame
	await process_frame
	check("prototype root script attached", proto != null and proto.get_script() != null)
	check("prototype has Camera3D", proto.get_node_or_null("Camera3D") is Camera3D)
	check("prototype camera is current", (proto.get_node("Camera3D") as Camera3D).current)
	check("prototype has DirectionalLight3D", proto.get_node_or_null("Sun") is DirectionalLight3D)
	check("prototype has WorldEnvironment", proto.get_node_or_null("WorldEnvironment") is WorldEnvironment)
	check("prototype has ground StaticBody3D with collision", proto.get_node_or_null("Ground/GroundCollision") is CollisionShape3D)
	check("prototype has HUD label", proto.get_node_or_null("HUD/StatusLabel") is Label)
	check("prototype mount is attached to chassis anchor", proto.mount != null and proto.mount.get_parent() != null and proto.mount.get_parent().name == "TURRET_MOUNT_ANCHOR")
	check("prototype turret key is turret_01", proto.mount != null and proto.mount.get_turret_key() == "turret_01")
	check("input action tank_forward registered", InputMap.has_action("tank_forward"))
	check("input action turret_left registered", InputMap.has_action("turret_left"))
	check("input action cannon_up registered", InputMap.has_action("cannon_up"))
	root.remove_child(proto)
	proto.free()
	await process_frame


func _test_main_scene_unchanged() -> void:
	var f := FileAccess.open("res://project.godot", FileAccess.READ)
	var text := f.get_as_text() if f != null else ""
	check("project.godot main scene still res://scenes/main/Main.tscn", text.find('run/main_scene="res://scenes/main/Main.tscn"') != -1)


func _mesh_instances(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out


func _has_ancestor_named(n: Node, ancestor_name: String) -> bool:
	var p := n.get_parent()
	while p != null:
		if p.name == ancestor_name:
			return true
		p = p.get_parent()
	return false
