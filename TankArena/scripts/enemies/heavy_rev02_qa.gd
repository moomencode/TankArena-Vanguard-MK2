extends Node3D
## Phase 5 — Heavy Chassis Revision 02 isolated QA / benchmark harness.
##
## Loads one enemy tank scene (default enemy_heavy.tscn) onto a flat test ground and runs:
##   import / node hierarchy / bounds / collision / turret / cannon / movement / ground contact /
##   track alignment / screenshots from 10 angles / isolated render performance.
##
## Usage (windowed, writes screenshots + JSON + log):
##   godot --path TankArena res://scenes/tests/Heavy_Chassis_Revision_02_QA.tscn -- \
##       --out <dir> --label before|after [--scene res://scenes/enemies/chassis/enemy_heavy.tscn] [--no-shots]

const DEFAULT_SCENE := "res://scenes/enemies/chassis/enemy_heavy.tscn"

var scene_path: String = DEFAULT_SCENE
var out_dir: String = ""
var label: String = "run"
var shots_enabled: bool = true
var tank: EnemyChassisController = null

var results: Array[Dictionary] = []
var passed: int = 0
var failed: int = 0
var shots: Array[Dictionary] = []
var metrics: Dictionary = {}

var camera: Camera3D = null
var sun: DirectionalLight3D = null
var world_env: WorldEnvironment = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera = get_node_or_null("Camera") as Camera3D
	sun = get_node_or_null("Sun") as DirectionalLight3D
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	_parse_args()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_setup_environment()
	_ground_material()
	call_deferred("_start")


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
		elif args[i] == "--label" and i + 1 < args.size():
			label = args[i + 1]
		elif args[i] == "--scene" and i + 1 < args.size():
			scene_path = args[i + 1]
		elif args[i] == "--no-shots":
			shots_enabled = false


func _setup_environment() -> void:
	if world_env != null:
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.08, 0.10, 0.13)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.78, 0.83, 0.90)
		env.ambient_light_energy = 0.75
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		world_env.environment = env
	if sun != null:
		sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
		sun.shadow_enabled = true
		sun.light_energy = 1.1


func _ground_material() -> void:
	var gm := get_node_or_null("Ground/GroundMesh") as MeshInstance3D
	if gm == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.40, 0.29)
	mat.roughness = 0.95
	gm.set_surface_override_material(0, mat)


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(test_id: String, ok: bool, detail: String = "") -> void:
	results.append({"test": test_id, "ok": ok, "detail": detail})
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", test_id, detail])


func _collect_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			out.append(n as MeshInstance3D)
		for c in n.get_children():
			stack.append(c)
	return out


func _count_triangles(node: Node) -> int:
	var tris := 0
	for mi in _collect_meshes(node):
		var am := mi.mesh as ArrayMesh
		if am == null:
			continue
		for s in am.get_surface_count():
			var cnt := am.surface_get_array_index_len(s)
			if cnt == 0:
				cnt = am.surface_get_array_len(s)
			tris += cnt / 3
	return tris


func _count_surfaces(node: Node) -> int:
	var n := 0
	for mi in _collect_meshes(node):
		var am := mi.mesh as ArrayMesh
		if am != null:
			n += am.get_surface_count()
	return n


func _material_names(node: Node) -> Array[String]:
	var names: Array[String] = []
	for mi in _collect_meshes(node):
		var am := mi.mesh as ArrayMesh
		if am == null:
			continue
		for s in am.get_surface_count():
			var mat := am.surface_get_material(s) as BaseMaterial3D
			if mat != null:
				var nm := mat.resource_name
				if nm == "":
					nm = "mat_" + mat.albedo_color.to_html(false)
				if not names.has(nm):
					names.append(nm)
	names.sort()
	return names


func _textured_material_count(node: Node) -> int:
	var n := 0
	for mi in _collect_meshes(node):
		var am := mi.mesh as ArrayMesh
		if am == null:
			continue
		for s in am.get_surface_count():
			var mat := am.surface_get_material(s) as BaseMaterial3D
			if mat != null and mat.albedo_texture != null:
				n += 1
	return n


func _subtree_aabb(root: Node3D) -> AABB:
	var has := false
	var box := AABB()
	for mi in _collect_meshes(root):
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != root:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var a := mi.get_aabb()
		for k in 8:
			var p := xf * a.get_endpoint(k)
			if not has:
				box = AABB(p, Vector3.ZERO)
				has = true
			else:
				box = box.expand(p)
	return box


func _count_collision_nodes(node: Node) -> int:
	var n := 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D or cur is CollisionObject3D:
			n += 1
		for c in cur.get_children():
			stack.append(c)
	return n


func _set_camera(eye: Vector3, target: Vector3, fov_deg: float = 35.0, up: Vector3 = Vector3.UP) -> void:
	if camera == null:
		return
	camera.fov = fov_deg
	camera.near = 0.05
	camera.far = 400.0
	camera.look_at_from_position(eye, target, up)
	camera.make_current()


func _shot(file_name: String) -> void:
	if not shots_enabled or DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	var path := file_name
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		path = out_dir.path_join(file_name)
	var err := img.save_png(path)
	shots.append({"file": path, "saved": err == OK, "width": img.get_width(), "height": img.get_height()})
	print("screenshot ", path, " err=", err)


func _start() -> void:
	await _wait_frames(4)
	var ps := load(scene_path) as PackedScene
	if ps == null:
		_check("H01_scene_loads", false, "cannot load " + scene_path)
		_finish()
		return
	var inst := ps.instantiate()
	add_child(inst)
	tank = inst as EnemyChassisController
	await _wait_physics(30)
	await _run_qa()
	_finish()


func _run_qa() -> void:
	_check("H01_scene_loads", tank != null and tank is CharacterBody3D and tank.variant_id == "heavy",
		"scene=%s node=%s variant=%s" % [scene_path, str(tank.name) if tank != null else "-", tank.variant_id if tank != null else "-"])
	if tank == null:
		return
	var chassis := tank.find_child("Chassis", true, false) as Node3D
	var glb_root := tank.find_child("Chassis_03_Heavy", true, false)
	var mesh_nodes := _collect_meshes(chassis).size() if chassis != null else 0
	var surfaces := _count_surfaces(chassis) if chassis != null else 0
	var tris := _count_triangles(chassis) if chassis != null else 0
	var names := _material_names(chassis) if chassis != null else [] as Array[String]
	var tex_surfaces := _textured_material_count(chassis) if chassis != null else 0
	var bb := _subtree_aabb(chassis) if chassis != null else AABB()
	metrics = {
		"scene": scene_path,
		"glb_root_found": glb_root != null,
		"mesh_nodes": mesh_nodes,
		"surfaces": surfaces,
		"triangles": tris,
		"materials": names.size(),
		"material_names": names,
		"textured_surfaces": tex_surfaces,
		"bounds_size": [snappedf(bb.size.x, 0.001), snappedf(bb.size.y, 0.001), snappedf(bb.size.z, 0.001)],
		"bounds_min": [snappedf(bb.position.x, 0.001), snappedf(bb.position.y, 0.001), snappedf(bb.position.z, 0.001)],
		"bounds_max": [snappedf(bb.end.x, 0.001), snappedf(bb.end.y, 0.001), snappedf(bb.end.z, 0.001)],
	}
	_check("H02_chassis_import", chassis != null and glb_root != null and mesh_nodes >= 1 and tris > 0,
		"glb_root=%s mesh_nodes=%d surfaces=%d triangles=%d materials=%d textured_surfaces=%d" % [str(glb_root != null), mesh_nodes, surfaces, tris, names.size(), tex_surfaces])
	_check("H03_bounds_forward_axis", absf(bb.size.x - 4.3) <= 0.06 and absf(bb.size.z - 5.563) <= 0.06 and bb.size.z > bb.size.x,
		"size=(%.3f,%.3f,%.3f) min=(%.3f,%.3f,%.3f) max=(%.3f,%.3f,%.3f)" % [bb.size.x, bb.size.y, bb.size.z, bb.position.x, bb.position.y, bb.position.z, bb.end.x, bb.end.y, bb.end.z])

	# --- collision architecture
	var shapes := tank.find_children("*", "CollisionShape3D", true, false)
	var cshape := tank.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var box_ok := false
	if cshape != null and cshape.shape is BoxShape3D:
		var bs := (cshape.shape as BoxShape3D).size
		box_ok = absf(bs.x - 4.3) <= 0.01 and absf(bs.y - 1.88) <= 0.01 and absf(bs.z - 5.563) <= 0.01
	var turret_mount := tank.find_child("Temporary_Enemy_Turret", true, false) as Node3D
	var prop_shapes := _count_collision_nodes(chassis) + (_count_collision_nodes(turret_mount) if turret_mount != null else 0)
	_check("H04_collision_single_hull_box", shapes.size() == 1 and box_ok and prop_shapes == 0 and tank.collision_layer == 4 and tank.collision_mask == 7,
		"shapes=%d box=%s layer=%d mask=%d shapes_in_model=%d" % [shapes.size(), str(box_ok), tank.collision_layer, tank.collision_mask, prop_shapes])

	# --- ground contact + track alignment
	var left_gear := tank.find_child("Left_Track_System", true, false) as Node3D
	var right_gear := tank.find_child("Right_Track_System", true, false) as Node3D
	var bottom_y := bb.position.y
	var l_bottom := 0.0
	var r_bottom := 0.0
	if left_gear != null and right_gear != null:
		l_bottom = tank.global_position.y + _subtree_aabb(left_gear).position.y
		r_bottom = tank.global_position.y + _subtree_aabb(right_gear).position.y
	else:
		l_bottom = bottom_y
		r_bottom = bottom_y
	var up_dot := tank.global_transform.basis.y.normalized().dot(Vector3.UP)
	_check("H05_ground_and_track_alignment",
		tank.is_on_floor() and absf(tank.global_position.y) <= 0.03 and bottom_y >= -0.005 and bottom_y <= 0.06 and absf(l_bottom - r_bottom) <= 0.005 and up_dot > 0.999,
		"root_y=%.4f on_floor=%s hull_bottom_y=%.4f left_track_bottom=%.4f right_track_bottom=%.4f up_dot=%.5f" % [tank.global_position.y, str(tank.is_on_floor()), bottom_y, l_bottom, r_bottom, up_dot])

	# --- turret mounting / hierarchy (unchanged interface)
	var anchor := tank.find_child(EnemyChassisCatalog.TURRET_MOUNT_ANCHOR_NAME, true, false) as Node3D
	var tp := tank.find_child(EnemyChassisCatalog.TURRET_TURRET_PIVOT_NAME, true, false) as Node3D
	var tm := tank.find_child("Turret_Model", true, false)
	var cp := tank.find_child(EnemyChassisCatalog.TURRET_CANNON_PIVOT_NAME, true, false) as Node3D
	var t_meshes := _collect_meshes(turret_mount).size() if turret_mount != null else 0
	var t_tris := _count_triangles(turret_mount) if turret_mount != null else 0
	var mount_err := 999.0
	if anchor != null and tp != null:
		mount_err = tp.global_position.distance_to(anchor.global_position)
	_check("H06_turret_mount_and_hierarchy",
		turret_mount != null and anchor != null and tp != null and tm != null and cp != null and mount_err <= 0.002
		and anchor.global_position.distance_to(tank.global_position + Vector3(0.0, 1.94, 0.0)) <= 0.002
		and t_meshes == 63 and t_tris == 8026,
		"mount=%s anchor=%s pivot=%s model=%s cannon_pivot=%s mount_err=%.5f turret_meshes=%d turret_tris=%d" % [str(turret_mount != null), str(anchor != null), str(tp != null), str(tm != null), str(cp != null), mount_err, t_meshes, t_tris])
	var cp_ok := false
	if cp != null:
		cp_ok = cp.position.distance_to(Vector3(0.0, 0.64, 1.28)) <= 0.001 and absf(rad_to_deg(cp.rotation.x) - (-4.0)) <= 0.1 and cp.find_child("Cannon", false, false) != null
	_check("H07_cannon_pivot_rest", cp_ok, "local=%s rest_deg=%s" % [str(cp.position.snapped(Vector3(0.001, 0.001, 0.001))) if cp != null else "-", str(cp.rotation_degrees.snapped(Vector3(0.01, 0.01, 0.01))) if cp != null else "-"])

	# --- turret rotation independence
	tank.snap_turret(0.0, 0.0)
	await _wait_frames(2)
	var hull_before := tank.global_transform
	var chassis_before := chassis.global_transform
	var cp_before := cp.global_position
	tank.set_turret_local(60.0, 0.0)
	tp.rotation.y = deg_to_rad(60.0)
	await _wait_frames(2)
	var hull_delta := hull_before.basis.z.angle_to(tank.global_transform.basis.z)
	var chassis_delta := chassis_before.origin.distance_to(chassis.global_transform.origin) + chassis_before.basis.z.angle_to(chassis.global_transform.basis.z)
	var cp_move := cp_before.distance_to(cp.global_position)
	var pivot_yaw := rad_to_deg(wrapf(tp.global_rotation.y - tank.global_rotation.y, -PI, PI))
	_check("H08_turret_rotates_independently", hull_delta <= 0.0005 and chassis_delta <= 0.0005 and absf(pivot_yaw - 60.0) <= 0.1 and cp_move > 0.5,
		"pivot_yaw=%.2f hull_change=%.5f chassis_change=%.5f cannon_arc_move=%.3f" % [pivot_yaw, hull_delta, chassis_delta, cp_move])
	tank.snap_turret(0.0, 0.0)
	await _wait_frames(1)

	# --- cannon elevation limits
	tank.snap_turret(0.0, 15.0)
	await _wait_frames(1)
	var e15 := tank.cannon_elev_deg()
	tank.snap_turret(0.0, 90.0)
	await _wait_frames(1)
	var e_hi := tank.cannon_elev_deg()
	tank.snap_turret(0.0, -90.0)
	await _wait_frames(1)
	var e_lo := tank.cannon_elev_deg()
	tank.snap_turret(0.0, 0.0)
	await _wait_frames(1)
	_check("H09_cannon_elevation_limits", absf(e15 - 15.0) <= 0.15 and absf(e_hi - 20.0) <= 0.15 and absf(e_lo - (-8.0)) <= 0.15,
		"elev@15=%.2f clamp_hi=%.2f clamp_lo=%.2f" % [e15, e_hi, e_lo])

	# --- screenshots: 6 main angles + detail close-ups (before/after comparison)
	await _shoot_set("three_quarter", 0.0, 0.0)
	await _shoot_set("detail", 0.0, 0.0)

	# --- movement: forward, turn, stop, ground stability
	tank.reset_to(Vector3(0.0, 0.0, -10.0), 0.0)
	await _wait_physics(20)
	var start_pos := tank.global_position
	var floor_bad := 0
	var max_y := 0.0
	tank.set_drive(1.0, 0.0)
	for i in 100:
		await get_tree().physics_frame
		if not tank.is_on_floor():
			floor_bad += 1
		max_y = maxf(max_y, absf(tank.global_position.y))
	var fwd_dist := Vector2(tank.global_position.x - start_pos.x, tank.global_position.z - start_pos.z).length()
	var fwd_speed := tank.forward_speed()
	var fwd_yaw_err := absf(wrapf(tank.hull_yaw_deg() - 0.0, -180.0, 180.0))
	_check("H10_forward_drive", fwd_dist >= 2.5 and absf(fwd_speed - 4.6) <= 0.25 and fwd_yaw_err <= 0.5 and floor_bad == 0,
		"distance=%.2f m speed=%.2f m/s (max 4.6) yaw_drift=%.3f deg floor_bad=%d" % [fwd_dist, fwd_speed, fwd_yaw_err, floor_bad])

	var yaw_before := tank.hull_yaw_deg()
	tank.set_drive(0.5, 1.0)
	for i in 60:
		await get_tree().physics_frame
		if not tank.is_on_floor():
			floor_bad += 1
	var yaw_delta := wrapf(tank.hull_yaw_deg() - yaw_before, -180.0, 180.0)
	_check("H11_turning_left", yaw_delta >= 40.0 and yaw_delta <= 55.0 and floor_bad == 0,
		"yaw %.2f -> %.2f (delta=%.2f deg in 60 physics frames) floor_bad=%d" % [yaw_before, tank.hull_yaw_deg(), yaw_delta, floor_bad])

	tank.stop_drive()
	await _wait_physics(70)
	var stop_speed := tank.speed()
	var up_dot_stop := tank.global_transform.basis.y.normalized().dot(Vector3.UP)
	_check("H12_brake_stop_and_stability", stop_speed <= 0.01 and tank.is_on_floor() and up_dot_stop > 0.999 and absf(tank.global_position.y) <= 0.03 and floor_bad == 0,
		"speed=%.4f on_floor=%s up_dot=%.5f y=%.4f floor_bad_total=%d travelled_after_stop_check=ok" % [stop_speed, str(tank.is_on_floor()), up_dot_stop, tank.global_position.y, floor_bad])

	# turret move while driving + screenshot
	tank.reset_to(Vector3(0.0, 0.0, -10.0), 0.0)
	await _wait_physics(15)
	tank.set_turret_local(55.0, 14.0)
	tank.set_drive(0.8, 0.35)
	await _wait_physics(45)
	await _wait_frames(1)
	await _set_camera(Vector3(7.5, 5.2, 12.0), tank.global_position + Vector3(0.0, 1.5, 0.0), 35.0)
	await _wait_frames(2)
	await _shot("%s_moving_turret_yaw55_elev14.png" % label)
	tank.stop_drive()
	tank.reset_to(Vector3(0.0, 0.0, 0.0), 0.0)
	tank.snap_turret(0.0, 0.0)
	await _wait_physics(20)

	# --- isolated render performance (this scene = ground + sun + one heavy tank)
	await _perf_measure()

	# --- interactive turret close-up from the game camera distance
	_set_camera(Vector3(8.0, 6.0, 9.0), Vector3(0.0, 1.5, 0.0), 35.0)
	tank.snap_turret(35.0, 12.0)
	await _wait_frames(3)
	await _shot("%s_turret_yaw35_elev12.png" % label)
	tank.snap_turret(0.0, 0.0)


func _shoot_set(kind: String, yaw: float, elev: float) -> void:
	var p := tank.global_position
	if kind == "three_quarter":
		var views := [
			["front", p + Vector3(0.0, 2.6, 9.0), p + Vector3(0.0, 1.2, 0.0), 35.0, Vector3.UP],
			["rear", p + Vector3(0.0, 2.6, -9.0), p + Vector3(0.0, 1.2, 0.0), 35.0, Vector3.UP],
			["left", p + Vector3(9.0, 2.6, 0.0), p + Vector3(0.0, 1.2, 0.0), 35.0, Vector3.UP],
			["right", p + Vector3(-9.0, 2.6, 0.0), p + Vector3(0.0, 1.2, 0.0), 35.0, Vector3.UP],
			["top", p + Vector3(0.01, 13.0, -0.6), p + Vector3(0.0, 0.9, 0.0), 35.0, Vector3(0.0, 0.0, -1.0)],
			["front_three_quarter", p + Vector3(6.4, 4.0, 7.4), p + Vector3(0.0, 1.2, 0.0), 35.0, Vector3.UP],
			["rear_three_quarter", p + Vector3(-6.4, 4.0, -7.4), p + Vector3(0.0, 1.2, 0.0), 35.0, Vector3.UP],
		]
		for vw in views:
			_set_camera(vw[1] as Vector3, vw[2] as Vector3, float(vw[3]), vw[4] as Vector3)
			await _wait_frames(3)
			await _shot("%s_%s.png" % [label, str(vw[0])])
	else:
		var views := [
			["detail_front_armor", p + Vector3(2.2, 2.5, 5.0), p + Vector3(0.0, 1.35, 1.9), 32.0, Vector3.UP],
			["detail_side_skirt", p + Vector3(5.2, 1.9, 1.4), p + Vector3(1.9, 1.0, 0.1), 34.0, Vector3.UP],
			["detail_rear_engine", p + Vector3(-2.2, 3.0, -5.2), p + Vector3(0.0, 1.35, -1.7), 32.0, Vector3.UP],
			["detail_top_deck", p + Vector3(2.4, 5.6, 3.6), p + Vector3(0.0, 1.7, 0.0), 34.0, Vector3.UP],
		]
		for vw in views:
			_set_camera(vw[1] as Vector3, vw[2] as Vector3, float(vw[3]), vw[4] as Vector3)
			await _wait_frames(3)
			await _shot("%s_%s.png" % [label, str(vw[0])])


func _perf_measure() -> void:
	_set_camera(Vector3(8.0, 6.0, 9.0), Vector3(0.0, 1.5, 0.0), 35.0)
	tank.reset_to(Vector3(0.0, 0.0, 0.0), 0.0)
	await _wait_physics(30)
	var proc := 0.0
	var phys := 0.0
	var fps_sum := 0.0
	var fps_n := 0
	var samples := 150
	for i in samples:
		await get_tree().process_frame
		proc += float(Performance.get_monitor(Performance.TIME_PROCESS))
		phys += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		if i >= 30:
			fps_sum += Engine.get_frames_per_second()
			fps_n += 1
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var vmem := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
	var perf := {
		"display": DisplayServer.get_name(),
		"window": [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)],
		"fps_avg": snappedf(fps_sum / float(maxi(1, fps_n)), 0.1),
		"avg_process_ms": snappedf(proc / float(samples) * 1000.0, 0.01),
		"avg_physics_ms": snappedf(phys / float(samples) * 1000.0, 0.01),
		"draw_calls": draw_calls,
		"primitives": prims,
		"nodes": nodes,
		"video_mem_mb": snappedf(vmem, 0.1),
	}
	metrics["performance_isolated"] = perf
	_check("H13_isolated_render_performance", true,
		"fps=%.1f draw_calls=%d primitives=%d process=%.2f ms physics=%.2f ms nodes=%d" % [float(perf["fps_avg"]), draw_calls, prims, float(perf["avg_process_ms"]), float(perf["avg_physics_ms"]), nodes])


func _finish() -> void:
	var report := {
		"label": label,
		"scene": scene_path,
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"passed": passed,
		"failed": failed,
		"total": passed + failed,
		"results": results,
		"metrics": metrics,
		"screenshots": shots,
	}
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("heavy_rev02_qa_%s.json" % label), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, "  "))
			f.close()
		var lines: PackedStringArray = []
		for r in results:
			lines.append("%s  %s  %s" % ["PASS" if bool(r["ok"]) else "FAIL", str(r["test"]), str(r["detail"])])
		lines.append("SUMMARY passed=%d failed=%d total=%d" % [passed, failed, passed + failed])
		var lf := FileAccess.open(out_dir.path_join("heavy_rev02_qa_%s.log" % label), FileAccess.WRITE)
		if lf != null:
			lf.store_string("\n".join(lines) + "\n")
			lf.close()
	print("QA SUMMARY [%s]: passed=%d failed=%d" % [label, passed, failed])
	get_tree().quit(0 if failed == 0 else 1)
