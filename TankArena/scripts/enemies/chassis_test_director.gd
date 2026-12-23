extends Node3D
## Enemy_Chassis_Integration_Test — Phase 4 test director.
##
## Interactive (open the scene and run):
##   1 line-up (idle) | 2 waypoint patrol | 3 follow player | 4 cycle camera | Tab close-up tank | 0 reset
##   W/S drive player, A/D turn, Q/E turret, R/F cannon elevation.
##
## Automated QA (run with -- --auto --out <dir>):
##   headless:  godot --headless --fixed-fps 60 --path TankArena res://scenes/tests/Enemy_Chassis_Integration_Test.tscn -- --auto --out <dir>
##   windowed:  godot --path TankArena res://scenes/tests/Enemy_Chassis_Integration_Test.tscn -- --auto --out <dir> [--resolution 1280x720]
##   (windowed mode also saves PNG screenshots into <dir>; headless mode skips screenshots)

const PLAYER_SPAWN := Vector3(7.2, 0.0, 36.0)
const ARENA_CAM_EYE := Vector3(44.0, 30.0, 70.0)
const ARENA_CAM_TARGET := Vector3(44.0, 0.0, 40.0)

var map_root: ChassisTestMap = null
var player: PlayerTank3DPreview = null
var enemies: Array[EnemyChassisController] = []
var camera: Camera3D = null
var hint_label: Label = null
var sun: DirectionalLight3D = null
var world_env: WorldEnvironment = null

var results: Array[Dictionary] = []
var passed: int = 0
var failed: int = 0
var shots: Array[Dictionary] = []
var out_dir: String = ""
var auto_mode: bool = false
var shots_enabled: bool = true
var _camera_preset: int = 0
var _closeup_index: int = 0
var _perf: Dictionary = {}
var _variant_reports: Array[Dictionary] = []
var _color_sigs: Dictionary = {}
var _ready_done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	map_root = get_node_or_null("MapRoot") as ChassisTestMap
	player = get_node_or_null("PlayerTank") as PlayerTank3DPreview
	camera = get_node_or_null("Camera") as Camera3D
	hint_label = get_node_or_null("UI/Hint") as Label
	sun = get_node_or_null("Sun") as DirectionalLight3D
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	_parse_args()
	_setup_environment()
	_collect_enemies()
	_ready_done = true
	_reset_lineup_and_player()
	if not auto_mode:
		_apply_camera_preset(0)
		_update_hint()
	call_deferred("_start")


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--auto":
			auto_mode = true
		elif a == "--no-shots":
			shots_enabled = false
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]


func _setup_environment() -> void:
	if world_env != null and world_env.environment == null:
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.08, 0.10, 0.13)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.78, 0.83, 0.90)
		env.ambient_light_energy = 0.75
		world_env.environment = env
	if sun != null:
		sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
		sun.shadow_enabled = true
		sun.light_energy = 1.1
	if camera != null:
		camera.far = 400.0
		camera.near = 0.1


func _collect_enemies() -> void:
	enemies.clear()
	var root := get_node_or_null("Enemies")
	if root == null:
		return
	var found: Array[EnemyChassisController] = []
	for c in root.get_children():
		if c is EnemyChassisController:
			found.append(c as EnemyChassisController)
	found.sort_custom(_variant_sort)
	for t in found:
		enemies.append(t)


func _variant_sort(a: EnemyChassisController, b: EnemyChassisController) -> bool:
	var ia := int(EnemyChassisCatalog.get_variant(a.variant_id).get("index", 99))
	var ib := int(EnemyChassisCatalog.get_variant(b.variant_id).get("index", 99))
	return ia < ib


func _start() -> void:
	await _wait_frames(4)
	if auto_mode:
		await _run_qa()
	else:
		_apply_camera_preset(0)
		_update_hint()


# ------------------------------------------------------------------ helpers

func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _set_camera(eye: Vector3, target: Vector3, fov_deg: float = 40.0, up: Vector3 = Vector3.UP) -> void:
	if camera == null:
		return
	camera.fov = fov_deg
	camera.look_at_from_position(eye, target, up)
	camera.make_current()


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
		var mesh := mi.mesh
		if mesh == null or not (mesh is ArrayMesh):
			continue
		var am := mesh as ArrayMesh
		for s in am.get_surface_count():
			var cnt := am.surface_get_array_index_len(s)
			if cnt == 0:
				cnt = am.surface_get_array_len(s)
			tris += cnt / 3
	return tris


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


func _material_color_signature(node: Node) -> String:
	var map := {}
	for mi in _collect_meshes(node):
		var mesh := mi.mesh
		if mesh == null or not (mesh is ArrayMesh):
			continue
		var am := mesh as ArrayMesh
		for s in am.get_surface_count():
			var mat := am.surface_get_material(s)
			if mat is BaseMaterial3D:
				var b := mat as BaseMaterial3D
				var nm := b.resource_name
				if nm == "":
					nm = "mat_%s" % b.albedo_color.to_html(false)
				map[nm] = b.albedo_color.to_html(false)
	var keys := map.keys()
	keys.sort()
	var parts: PackedStringArray = []
	for k in keys:
		parts.append("%s=%s" % [str(k), str(map[k])])
	return "|".join(parts)


func _material_names(node: Node) -> Array[String]:
	var names: Array[String] = []
	for mi in _collect_meshes(node):
		var mesh := mi.mesh
		if mesh == null or not (mesh is ArrayMesh):
			continue
		var am := mesh as ArrayMesh
		for s in am.get_surface_count():
			var mat := am.surface_get_material(s)
			if mat is BaseMaterial3D:
				var nm := (mat as BaseMaterial3D).resource_name
				if nm == "":
					nm = "mat_%s" % (mat as BaseMaterial3D).albedo_color.to_html(false)
				if not names.has(nm):
					names.append(nm)
	names.sort()
	return names


func _check(test_id: String, ok: bool, detail: String = "") -> void:
	results.append({"test": test_id, "ok": ok, "detail": detail})
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", test_id, detail])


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


func _reset_lineup_and_player() -> void:
	for i in enemies.size():
		enemies[i].control_enabled = true
		enemies[i].reset_to(EnemyChassisCatalog.lineup_position(i), 0.0)
	if player != null:
		player.input_enabled = not auto_mode
		player.global_position = PLAYER_SPAWN
		player.rotation.y = 0.0
		player.velocity = Vector3.ZERO
		player.set_turret_local(0.0, 0.0)


func _reset_all_lanes(yaw_deg: float = 90.0) -> void:
	for i in enemies.size():
		enemies[i].control_enabled = true
		enemies[i].reset_to(EnemyChassisCatalog.lane_position(i), yaw_deg)


func _park_all_at_slots() -> void:
	## Park every enemy at its own row-10 slot (identity slot = variant index).
	## Park row (z 48.2..52.6) does not overlap the line-up row (z 38.0..43.6), so moving all ten
	## from the line-up to the parking row in one batch cannot create overlapping teleports.
	for i in enemies.size():
		enemies[i].control_enabled = true
		enemies[i].set_autopilot_mode("idle")
		enemies[i].reset_to(EnemyChassisCatalog.park_position(i), 90.0)


func _reset_player_test_spot() -> void:
	if player == null:
		return
	player.global_position = EnemyChassisCatalog.PLAYER_TEST_SPOT
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.set_turret_local(0.0, 0.0)


# ------------------------------------------------------------------ interactive

func _unhandled_input(event: InputEvent) -> void:
	if auto_mode or not _ready_done:
		return
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	match ke.physical_keycode:
		KEY_1:
			_reset_lineup_and_player()
			_camera_preset = 0
			_apply_camera_preset(0)
			_update_hint()
		KEY_2:
			_reset_all_lanes(90.0)
			_assign_waypoint_patrol()
			_camera_preset = 3
			_apply_camera_preset(3)
			_update_hint()
		KEY_3:
			_reset_all_lanes(90.0)
			if player != null:
				player.global_position = PLAYER_SPAWN
				player.rotation.y = 0.0
				player.velocity = Vector3.ZERO
			for t in enemies:
				t.set_follow_target(player)
				if map_root != null:
					t.set_nav_map(map_root)
				t.set_autopilot_mode("follow_player")
			_camera_preset = 2
			_apply_camera_preset(2)
			_update_hint()
		KEY_4:
			_camera_preset = (_camera_preset + 1) % 4
			_apply_camera_preset(_camera_preset)
		KEY_TAB:
			if enemies.size() > 0:
				_closeup_index = (_closeup_index + 1) % enemies.size()
				_camera_preset = 4
				_apply_camera_preset(4)
		KEY_0:
			_reset_lineup_and_player()
			_camera_preset = 0
			_apply_camera_preset(0)
			_update_hint()


func _assign_waypoint_patrol() -> void:
	for i in enemies.size():
		var t := enemies[i]
		var p := EnemyChassisCatalog.lane_position(i)
		var dz := 2.0 if i < 5 else -2.0
		var pts: Array = [
			Vector3(p.x + 3.4, 0.0, p.z),
			Vector3(p.x + 3.4, 0.0, p.z + dz),
			Vector3(p.x, 0.0, p.z + dz),
			Vector3(p.x, 0.0, p.z),
		]
		t.set_waypoints(pts, true)
		if map_root != null:
			t.set_nav_map(map_root)


func _update_hint() -> void:
	if hint_label == null:
		return
	var mode := "LINE-UP"
	if _camera_preset == 4 and enemies.size() > 0 and _closeup_index < enemies.size():
		mode = "CLOSE-UP: %s" % enemies[_closeup_index].display_name.to_upper()
	elif _camera_preset == 3:
		mode = "ARENA"
	elif _camera_preset == 2:
		mode = "PLAYER CAM"
	hint_label.text = "Enemy Chassis Integration Test — Tank Arena (Phase 4)   [%s]\n" % mode \
		+ "W/S drive player  ·  A/D turn  ·  Q/E turret  ·  R/F cannon elevation\n" \
		+ "[1] Line-up  [2] Waypoint patrol  [3] Follow player  [4] Camera  [Tab] Close-up tank  [0] Reset\n" \
		+ "اختبار دمج هياكل الأعداء — اصطفاف / دوريات / متابعة اللاعب — استخدم الأرقام و WASD"


func _process(_delta: float) -> void:
	if auto_mode or not _ready_done:
		return
	if _camera_preset == 2 and player != null:
		_set_camera(player.global_position + Vector3(0.0, 17.0, 19.0), player.global_position, 42.0)
	elif _camera_preset == 4 and enemies.size() > 0 and _closeup_index < enemies.size():
		var t := enemies[_closeup_index]
		var p := t.global_position
		_set_camera(p + Vector3(8.0, 5.5, 9.0), p + Vector3(0.0, 1.4, 0.0), 35.0)


func _apply_camera_preset(preset: int) -> void:
	match preset:
		0:
			_set_camera(Vector3(44.5, 46.0, 88.0), Vector3(44.5, 0.0, 38.0), 40.0)
		1:
			_set_camera(Vector3(11.0, 11.0, 66.0), Vector3(44.5, 1.0, 41.0), 42.0)
		2:
			if player != null:
				_set_camera(player.global_position + Vector3(0.0, 17.0, 19.0), player.global_position, 42.0)
		3:
			_set_camera(ARENA_CAM_EYE, ARENA_CAM_TARGET, 44.0)
		4:
			if enemies.size() > 0 and _closeup_index < enemies.size():
				var p := enemies[_closeup_index].global_position
				_set_camera(p + Vector3(8.0, 5.5, 9.0), p + Vector3(0.0, 1.4, 0.0), 35.0)


# ------------------------------------------------------------------ QA run

func _run_qa() -> void:
	await _wait_physics(12)
	_reset_lineup_and_player()
	await _wait_physics(25)

	await _qa_catalog_and_sources()
	await _qa_player_and_map()
	for i in enemies.size():
		var v := EnemyChassisCatalog.get_variant(enemies[i].variant_id)
		await _qa_variant_static(i, enemies[i], v)
	await _qa_lineup()
	await _qa_movement_per_variant()
	await _qa_waypoint_patrol()
	await _qa_follow_player()
	await _qa_visual_evidence()
	await _qa_performance()
	_finish()


func _qa_catalog_and_sources() -> void:
	# G01: catalog files exist
	var miss: Array[String] = []
	var glb_ok := true
	for v in EnemyChassisCatalog.VARIANTS:
		if not ResourceLoader.exists(str(v["scene"])):
			miss.append(str(v["scene"]))
		if not FileAccess.file_exists(str(v["glb"])):
			glb_ok = false
		if not ResourceLoader.exists(str(v["scene"])):
			glb_ok = false
	_check("G01_ten_variants_files", EnemyChassisCatalog.count() == 10 and miss.is_empty() and glb_ok and enemies.size() == 10,
		"variants=%d enemies_in_scene=%d missing=%s" % [EnemyChassisCatalog.count(), enemies.size(), str(miss)])

	# G02: imported chassis GLBs are byte-identical to the V2 collection (manifest SHA-256)
	var manifest_sha_ok := true
	var sha_details: Array[String] = []
	var manifest: Dictionary = {}
	var mpath := "res://assets/enemies/chassis/CHASSIS_MANIFEST.json"
	if FileAccess.file_exists(mpath):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(mpath))
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest = parsed
	var by_node := {}
	for c in manifest.get("chassis", []):
		by_node[str(c.get("node", ""))] = c
	for v in EnemyChassisCatalog.VARIANTS:
		var got := FileAccess.get_sha256(str(v["glb"]))
		if str(v["id"]) == "heavy":
			# Phase 5: heavy uses its own Revision 02 GLB (catalog SHA-256), not the V2 collection file
			var rev_ok := got == EnemyChassisCatalog.HEAVY_REV02_SHA256
			if not rev_ok:
				manifest_sha_ok = false
			sha_details.append("heavy:%s" % ("rev02_ok" if rev_ok else "REV02_MISMATCH"))
			continue
		var entry: Dictionary = by_node.get(str(v["glb_root"]), {})
		var want := str(entry.get("files", {}).get("glb", {}).get("sha256", ""))
		var ok_one := want != "" and got == want
		if not ok_one:
			manifest_sha_ok = false
		sha_details.append("%s:%s" % [str(v["id"]), "ok" if ok_one else "MISMATCH"])
	_check("G02_chassis_glb_sha256_match_source", manifest_sha_ok, " ".join(sha_details))

	# G03: player GLB + temporary turret GLB hashes (original player tank preserved, temp copy fixed)
	var player_sha := FileAccess.get_sha256(EnemyChassisCatalog.PLAYER_GLB)
	var turret_sha := FileAccess.get_sha256(EnemyChassisCatalog.TURRET_TEMP_GLB)
	_check("G03_player_and_temp_turret_sha256",
		player_sha == EnemyChassisCatalog.PLAYER_GLB_EXPECTED_SHA256 and turret_sha == EnemyChassisCatalog.TURRET_TEMP_EXPECTED_SHA256,
		"player=%s temp_turret=%s" % [player_sha.substr(0, 16), turret_sha.substr(0, 16)])

	# G04: temp turret GLB is a turret/cannon-only copy (no hull, no tracks, has Enemy_Cannon_Pivot)
	var tps := load(EnemyChassisCatalog.TURRET_TEMP_GLB) as PackedScene
	var temp_turret_ok := false
	var temp_detail := "load_failed"
	if tps != null:
		var inst := tps.instantiate()
		var has_hull := inst.find_child("Hull", true, false) != null or inst.find_child("Chassis_Hull", true, false) != null
		var has_tracks := inst.find_child("Left_Track_System", true, false) != null
		var has_cannon := inst.find_child(EnemyChassisCatalog.TURRET_CANNON_PIVOT_NAME, true, false) != null
		var has_turret_pivot := inst.find_child("Turret_Pivot", true, false) != null
		var meshes := _collect_meshes(inst).size()
		var tris := _count_triangles(inst)
		temp_turret_ok = not has_hull and not has_tracks and has_cannon and not has_turret_pivot and meshes == EnemyChassisCatalog.TURRET_TEMP_MESH_NODES and tris == EnemyChassisCatalog.TURRET_TEMP_TRIANGLES
		temp_detail = "meshes=%d tris=%d hull=%s tracks=%s cannon_pivot=%s turret_pivot_from_player=%s" % [meshes, tris, str(has_hull), str(has_tracks), str(has_cannon), str(has_turret_pivot)]
		inst.free()
	_check("G04_temp_turret_is_independent_copy", temp_turret_ok, temp_detail)

	# G05: production scenes untouched by this phase
	var main_txt := FileAccess.get_file_as_string(EnemyChassisCatalog.MAIN_SCENE)
	var p_txt := FileAccess.get_file_as_string(EnemyChassisCatalog.LEGACY_PLAYER_SCENE)
	var e_txt := FileAccess.get_file_as_string(EnemyChassisCatalog.LEGACY_ENEMY_SCENE)
	var main_clean := main_txt.contains("main.gd") and not main_txt.contains("enemy_chassis") and not main_txt.contains("Enemy_Chassis")
	var legacy_clean := p_txt.contains("CharacterBody2D") and e_txt.contains("CharacterBody2D") and not p_txt.contains("3D")
	_check("G05_production_scenes_untouched", main_clean and legacy_clean,
		"main_scene=%s legacy_player_2d=%s legacy_enemy_2d=%s" % [str(main_clean), str(p_txt.contains("CharacterBody2D")), str(e_txt.contains("CharacterBody2D"))])


func _qa_player_and_map() -> void:
	# G06: existing playable map rebuilt in 3D from level_01.json
	var map_ok := false
	var detail := "map_missing"
	if map_root != null:
		var s := map_root.summary()
		map_ok = map_root.is_built() and map_root.level_id == 1 and map_root.cols == 24 and map_root.rows == 15 \
			and absf(map_root.cell_m - 4.8) < 0.001 and map_root.astar != null \
			and int(s.get("total_obstacle_shapes", 0)) >= 20 and int(s.get("props", {}).get("billboards", 0)) >= 15
		detail = "level_id=%d grid=%dx%d cell_m=%.2f size_m=%s props=%s colliders=%s astar=%s" % [
			map_root.level_id, map_root.cols, map_root.rows, map_root.cell_m, str(map_root.map_size_m), str(s.get("props", {})), str(s.get("colliders", {})), str(map_root.astar != null)]
	_check("G06_existing_map_level01_in_3d", map_ok, detail)

	# G07: original player tank model present in the test scene (Source A, untouched GLB)
	var p_ok := false
	var p_detail := "player_missing"
	if player != null:
		var model := player.find_child("Player_Tank_Model", true, false)
		var meshes := _collect_meshes(player).size()
		var has_turret_pivot := player.find_child("Turret_Pivot", true, false) != null
		var has_cannon_pivot := player.find_child("Cannon_Pivot", true, false) != null
		var has_tank_root := player.find_child("Tank_Root", true, false) != null
		p_ok = model != null and has_tank_root and has_turret_pivot and has_cannon_pivot and meshes >= EnemyChassisCatalog.PLAYER_MODEL_NODES \
			and player.global_position.distance_to(PLAYER_SPAWN) < 0.2 and player.is_on_floor() and absf(player.global_position.y) <= 0.04
		p_detail = "mesh_nodes=%d Tank_Root=%s Turret_Pivot=%s Cannon_Pivot=%s pos=%s on_floor=%s" % [meshes, str(has_tank_root), str(has_turret_pivot), str(has_cannon_pivot), str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(player.is_on_floor())]
	_check("G07_original_player_tank_in_test_scene", p_ok, p_detail)


# ------------------------------------------------------------------ per-variant static checks

func _qa_variant_static(_i: int, tank: EnemyChassisController, v: Dictionary) -> void:
	var tag := "V%02d_%s" % [int(v["index"]), str(v["id"])]
	if v.is_empty():
		_check(tag + "_01_scene_controller", false, "unknown variant_id")
		return
	# 01 controller / scene root
	_check(tag + "_01_scene_controller", tank is EnemyChassisController and tank is CharacterBody3D and tank.variant_id == str(v["id"]) and tank.display_name == str(v["name"]),
		"node=%s class=%s variant=%s" % [tank.name, tank.get_class(), tank.variant_id])

	# 02 scene references its own chassis GLB + the temporary turret scene, never the player GLB
	var stxt := FileAccess.get_file_as_string(str(v["scene"]))
	var refs_ok := stxt.contains(str(v["glb"]).get_file()) and stxt.contains("temporary_enemy_turret.tscn") and not stxt.contains("tank-arena-vanguard-mk2")
	_check(tag + "_02_scene_refs", refs_ok, "scene=%s" % str(v["scene"]))

	# 03 chassis GLB imported with expected node count + triangle count
	var chassis := tank.find_child("Chassis", true, false) as Node3D
	var glb_root := tank.find_child(str(v["glb_root"]), true, false)
	var mesh_nodes := _collect_meshes(chassis).size() if chassis != null else 0
	var tris := _count_triangles(chassis) if chassis != null else 0
	_check(tag + "_03_chassis_glb", chassis != null and glb_root != null and mesh_nodes >= int(v.get("mesh_nodes_min", 100)) and tris == int(v["triangles"]),
		"glb_root=%s mesh_nodes=%d triangles=%d expected=%d" % [str(v["glb_root"]), mesh_nodes, tris, int(v["triangles"])])

	# 04 own materials + colours
	var names: Array[String] = _material_names(chassis) if chassis != null else [] as Array[String]
	var prefix_ok := names.size() >= 11
	for nm in names:
		if not nm.begins_with(str(v["material_prefix"])):
			prefix_ok = false
	var sig := _material_color_signature(chassis) if chassis != null else ""
	_color_sigs[str(v["id"])] = sig
	_check(tag + "_04_materials_colors", prefix_ok and sig != "", "materials=%d names=%s" % [names.size(), str(names)])

	# 05 orientation + scale (forward = +Z, long axis along Z, size matches the manifest bounds)
	var fwd_tank := tank.global_transform.basis.z
	fwd_tank.y = 0.0
	fwd_tank = fwd_tank.normalized()
	var fwd_chassis := Vector3.FORWARD
	var bb := AABB()
	if chassis != null:
		fwd_chassis = chassis.global_transform.basis.z.normalized()
		bb = _subtree_aabb(chassis)
	var want_b: Vector3 = v["bounds"]
	var scale_ok := absf(bb.size.x - want_b.x) <= 0.03 and absf(bb.size.z - want_b.z) <= 0.03 and absf(bb.size.y - want_b.y) <= 0.03
	var orient_ok := chassis != null and fwd_chassis.dot(fwd_tank) > 0.999 and bb.size.z > bb.size.x and scale_ok
	_check(tag + "_05_orientation_scale", orient_ok, "forward_dot=%.4f aabb_size=(%.3f,%.3f,%.3f) expected=(%.3f,%.3f,%.3f)" % [fwd_chassis.dot(fwd_tank), bb.size.x, bb.size.y, bb.size.z, want_b.x, want_b.y, want_b.z])

	# 06 ground alignment (root on floor, track bottom 0..6 cm above the ground plane)
	var bottom_y := tank.global_position.y + bb.position.y
	_check(tag + "_06_ground_alignment", absf(tank.global_position.y) <= 0.03 and tank.is_on_floor() and bottom_y >= -0.005 and bottom_y <= 0.06,
		"root_y=%.4f on_floor=%s track_bottom_y=%.4f" % [tank.global_position.y, str(tank.is_on_floor()), bottom_y])

	# 07 collision: one hull box, no shape on chassis / turret, enemy layer + mask
	var shapes := tank.find_children("*", "CollisionShape3D", true, false)
	var cshape := tank.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var box_ok := false
	var size_txt := "-"
	if cshape != null and cshape.shape is BoxShape3D:
		var bs := (cshape.shape as BoxShape3D).size
		size_txt = "%.3f,%.3f,%.3f" % [bs.x, bs.y, bs.z]
		var want: Vector3 = v["collision_size"]
		box_ok = absf(bs.x - want.x) <= 0.01 and absf(bs.z - want.z) <= 0.01 and absf(bs.y - want.y) <= 0.01
	var turret_mount := tank.find_child("Temporary_Enemy_Turret", true, false) as Node3D
	var prop_shapes := _count_collision_nodes(chassis) + (_count_collision_nodes(turret_mount) if turret_mount != null else 0)
	_check(tag + "_07_collision", shapes.size() == 1 and box_ok and prop_shapes == 0 and tank.collision_layer == EnemyChassisCatalog.LAYER_ENEMY and tank.collision_mask == EnemyChassisCatalog.MASK_ENEMY,
		"shapes=%d box=(%s) layer=%d mask=%d shapes_in_model=%d" % [shapes.size(), size_txt, tank.collision_layer, tank.collision_mask, prop_shapes])

	# 08 temporary turret assembly: mesh count, triangles, materials, node names
	var tp := tank.find_child(EnemyChassisCatalog.TURRET_TURRET_PIVOT_NAME, true, false) as Node3D
	var tm := tank.find_child("Turret_Model", true, false)
	var cp := tank.find_child(EnemyChassisCatalog.TURRET_CANNON_PIVOT_NAME, true, false) as Node3D
	var t_meshes := _collect_meshes(turret_mount).size() if turret_mount != null else 0
	var t_tris := _count_triangles(turret_mount) if turret_mount != null else 0
	var t_names: Array[String] = _material_names(turret_mount) if turret_mount != null else [] as Array[String]
	_check(tag + "_08_temp_turret_assembly", turret_mount != null and tp != null and tm != null and cp != null and t_meshes == EnemyChassisCatalog.TURRET_TEMP_MESH_NODES and t_tris == EnemyChassisCatalog.TURRET_TEMP_TRIANGLES and t_names.size() == EnemyChassisCatalog.TURRET_TEMP_MATERIALS,
		"mount=%s pivot=%s model=%s cannon_pivot=%s mesh_nodes=%d triangles=%d materials=%d" % [str(turret_mount != null), str(tp != null), str(tm != null), str(cp != null), t_meshes, t_tris, t_names.size()])

	# 09 turret mounting on TURRET_MOUNT_ANCHOR (no per-variant correction needed: identical anchor)
	var anchor := tank.find_child(EnemyChassisCatalog.TURRET_MOUNT_ANCHOR_NAME, true, false) as Node3D
	var mount_ok := false
	var mount_detail := "anchor_or_pivot_missing"
	if anchor != null and tp != null and turret_mount != null:
		var expect := tank.global_position + EnemyChassisCatalog.TURRET_MOUNT_LOCAL
		var err_anchor := tp.global_position.distance_to(anchor.global_position)
		var err_expect := tp.global_position.distance_to(expect)
		var offset := tank.to_local(turret_mount.global_position) - EnemyChassisCatalog.TURRET_MOUNT_LOCAL
		mount_ok = err_anchor <= 0.002 and err_expect <= 0.002 and offset.length() <= 0.002
		mount_detail = "mount_offset=%s err_vs_anchor=%.5f err_vs_(0,1.94,0)=%.5f anchor_local=%s" % [str(offset.snapped(Vector3(0.001, 0.001, 0.001))), err_anchor, err_expect, str(anchor.position)]
	_check(tag + "_09_turret_mount_alignment", mount_ok, mount_detail)

	# 10 cannon pivot keeps original transform (0, 0.64, 1.28) and rest rotation -4 deg about X
	var cp_ok := false
	var cp_detail := "cannon_pivot_missing"
	if cp != null:
		var pos_ok := cp.position.distance_to(EnemyChassisCatalog.CANNON_PIVOT_LOCAL) <= 0.001
		var rest_ok := absf(rad_to_deg(cp.rotation.x) - EnemyChassisCatalog.CANNON_REST_X_DEG) <= 0.1 and absf(cp.rotation.y) <= 0.001 and absf(cp.rotation.z) <= 0.001
		var has_cannon := cp.find_child("Cannon", false, false) != null
		cp_ok = pos_ok and rest_ok and has_cannon
		cp_detail = "local_pos=%s rest_rot_deg=%s cannon_child=%s" % [str(cp.position.snapped(Vector3(0.001, 0.001, 0.001))), str(cp.rotation_degrees.snapped(Vector3(0.01, 0.01, 0.01))), str(has_cannon)]
	_check(tag + "_10_cannon_pivot_preserved", cp_ok, cp_detail)

	# 11 independent turret rotation: turn the turret pivot only (hull target stays 0), hull + chassis do not move
	var hull_before := tank.global_transform
	var chassis_before := chassis.global_transform if chassis != null else Transform3D.IDENTITY
	var cp_before := cp.global_position if cp != null else Vector3.ZERO
	tank.set_turret_local(60.0, 0.0)
	if tp != null:
		tp.rotation.y = deg_to_rad(60.0)
	await _wait_frames(2)
	var hull_delta := hull_before.basis.z.angle_to(tank.global_transform.basis.z)
	var chassis_pos_delta := chassis.global_position.distance_to(chassis_before.origin) if chassis != null else 0.0
	var chassis_rot_delta := (chassis.global_transform.basis.z.angle_to(chassis_before.basis.z)) if chassis != null else 0.0
	var pivot_yaw := 0.0
	var cp_moved := 0.0
	if tp != null:
		pivot_yaw = rad_to_deg(wrapf(tp.global_rotation.y - tank.global_rotation.y, -PI, PI))
	if cp != null:
		cp_moved = cp.global_position.distance_to(cp_before)
	_check(tag + "_11_turret_independent_rotation", tp != null and hull_delta <= 0.0005 and chassis_pos_delta <= 0.0005 and chassis_rot_delta <= 0.0005 and absf(pivot_yaw - 60.0) <= 0.1 and cp_moved > 0.5,
		"pivot_local_yaw=%.2f hull_change=%.5f chassis_change=%.5f cannon_arc_move=%.3f" % [pivot_yaw, hull_delta, chassis_pos_delta + chassis_rot_delta, cp_moved])
	if tp != null:
		tp.rotation.y = 0.0
	tank.set_turret_local(0.0, 0.0)
	await _wait_frames(1)

	# 12 cannon elevation limits via the controller (15 deg, +90 clamps to 20, -90 clamps to -8)
	tank.snap_turret(0.0, 15.0)
	await _wait_frames(1)
	var e15 := tank.cannon_elev_deg()
	tank.snap_turret(0.0, 90.0)
	await _wait_frames(1)
	var e_max := tank.cannon_elev_deg()
	tank.snap_turret(0.0, -90.0)
	await _wait_frames(1)
	var e_min := tank.cannon_elev_deg()
	tank.snap_turret(0.0, 0.0)
	await _wait_frames(1)
	_check(tag + "_12_cannon_elevation_limits", absf(e15 - 15.0) <= 0.15 and absf(e_max - tank.cannon_max_elev_deg) <= 0.15 and absf(e_min - tank.cannon_min_elev_deg) <= 0.15,
		"elev@15=%.2f clamp_hi=%.2f clamp_lo=%.2f limits=[%.1f, %.1f]" % [e15, e_max, e_min, tank.cannon_min_elev_deg, tank.cannon_max_elev_deg])

	# 13 controller-driven turret traverse / cannon rate (turret moves over time, hull stays)
	var yaw0 := tank.turret_yaw_deg()
	var hull0 := tank.hull_yaw_deg()
	tank.set_turret_local(75.0, 12.0)
	await _wait_physics(30)
	var yaw1 := tank.turret_yaw_deg()
	var elev1 := tank.cannon_elev_deg()
	_check(tag + "_13_turret_rate_motion", yaw1 > yaw0 + 15.0 and yaw1 <= 75.5 and elev1 > 4.0 and absf(wrapf(tank.hull_yaw_deg() - hull0, -180.0, 180.0)) <= 0.05,
		"turret_yaw %.2f -> %.2f (target 75) cannon_elev=%.2f (target 12) hull_delta=%.4f" % [yaw0, yaw1, elev1, wrapf(tank.hull_yaw_deg() - hull0, -180.0, 180.0)])

	# 14 per-variant movement parameters are configured and inside reasonable game limits
	var limits_ok := tank.max_forward_speed >= 3.0 and tank.max_forward_speed <= 10.0 and tank.max_reverse_speed > 0.5 and tank.max_reverse_speed < tank.max_forward_speed \
		and tank.turn_speed_deg >= 35.0 and tank.turn_speed_deg <= 95.0 and tank.turret_traverse_deg >= 35.0 and tank.turret_traverse_deg <= 80.0
	var params_match := is_equal_approx(tank.max_forward_speed, float(v["max_forward_speed"])) and is_equal_approx(tank.turn_speed_deg, float(v["turn_speed_deg"])) and is_equal_approx(tank.turret_traverse_deg, float(v["turret_traverse_deg"]))
	_check(tag + "_14_variant_params", limits_ok and params_match,
		"forward=%.1f m/s reverse=%.1f accel=%.1f turn=%.0f deg/s traverse=%.0f deg/s elev_rate=%.0f deg/s" % [tank.max_forward_speed, tank.max_reverse_speed, tank.acceleration, tank.turn_speed_deg, tank.turret_traverse_deg, tank.cannon_elev_rate_deg])

	tank.reset_to(EnemyChassisCatalog.lineup_position(_i), 0.0)
	await _wait_physics(4)


# ------------------------------------------------------------------ line-up

func _qa_lineup() -> void:
	_reset_lineup_and_player()
	await _wait_physics(25)
	var min_pair := 1e9
	for i in enemies.size():
		for j in range(i + 1, enemies.size()):
			min_pair = minf(min_pair, _flat_dist(enemies[i].global_position, enemies[j].global_position))
	var near_player := 1e9
	for t in enemies:
		if player != null:
			near_player = minf(near_player, _flat_dist(t.global_position, player.global_position))
	var all_floor := true
	for t in enemies:
		if not t.is_on_floor() or absf(t.global_position.y) > 0.03:
			all_floor = false
	_check("G08_lineup_spawn_separation", min_pair >= 6.0 and near_player >= 4.5 and all_floor,
		"ten_tanks_min_pair=%.2f m nearest_to_player=%.2f m on_floor=%s" % [min_pair, near_player, str(all_floor)])


# ------------------------------------------------------------------ movement per variant

func _sample(tank: EnemyChassisController) -> Dictionary:
	var pos := tank.global_position
	var min_other := 1e9
	for other in enemies:
		if other == tank:
			continue
		min_other = minf(min_other, _flat_dist(pos, other.global_position))
	var hits := 0
	var hit_names := ""
	for ci in tank.get_slide_collision_count():
		var col := tank.get_slide_collision(ci)
		if col != null and col.get_collider() is EnemyChassisController:
			hits += 1
			hit_names += str(col.get_collider().name) + " "
	var up_dot := tank.global_transform.basis.y.normalized().dot(Vector3.UP)
	return {
		"x": pos.x, "y": pos.y, "z": pos.z,
		"on_floor": tank.is_on_floor(), "speed": tank.speed(),
		"yaw": tank.hull_yaw_deg(), "turret": tank.turret_yaw_deg(), "elev": tank.cannon_elev_deg(),
		"min_other": min_other, "tank_hits": hits, "up_dot": up_dot, "hit_names": hit_names,
	}


func _collect(tank: EnemyChassisController, n: int, into: Array) -> void:
	for f in n:
		await get_tree().physics_frame
		into.append(_sample(tank))


func _qa_movement_per_variant() -> void:
	_park_all_at_slots()
	await _wait_physics(2)
	for i in enemies.size():
		var tank := enemies[i]
		var v := EnemyChassisCatalog.get_variant(tank.variant_id)
		var tag := "V%02d_%s" % [int(v["index"]), str(v["id"])]
		# Two-hop teleport: park slot -> holding spot -> isolated test start, with settle frames
		# between hops so the tank never materialises inside another tank's collider.
		tank.reset_to(EnemyChassisCatalog.HOLDING_SPOT, 90.0)
		await _wait_physics(2)
		tank.reset_to(EnemyChassisCatalog.MOVEMENT_TEST_START, 90.0)
		await _wait_physics(25)
		var start_pos := tank.global_position
		var start_yaw := tank.hull_yaw_deg()
		var start_fwd := tank.global_transform.basis.z
		start_fwd.y = 0.0
		start_fwd = start_fwd.normalized()
		tank.set_turret_local(75.0, 12.0)
		var all: Array = []

		# forward 0.9 s
		tank.set_drive(1.0, 0.0)
		await _collect(tank, 54, all)
		var pos1 := tank.global_position
		var fwd1 := _flat_dist(start_pos, pos1)
		var move_dir := Vector3(pos1.x - start_pos.x, 0.0, pos1.z - start_pos.z)
		var dir_dot := move_dir.normalized().dot(start_fwd) if fwd1 > 0.01 else 0.0

		# stop 0.8 s, then measure drift over 0.2 s
		tank.stop_drive()
		await _collect(tank, 48, all)
		var p_hold := tank.global_position
		await _collect(tank, 12, all)
		var drift1 := _flat_dist(p_hold, tank.global_position)
		var spd1 := tank.speed()

		# turn left 0.8 s (in place)
		tank.set_drive(0.0, 1.0)
		await _collect(tank, 48, all)
		var yaw_left := tank.hull_yaw_deg()
		var turn_left := wrapf(yaw_left - start_yaw, -180.0, 180.0)

		# forward 0.6 s toward the new heading (measured from the resting position p_hold)
		tank.set_drive(1.0, 0.0)
		await _collect(tank, 36, all)
		var pos2 := tank.global_position
		var fwd2 := _flat_dist(p_hold, pos2)
		var move2 := Vector3(pos2.x - p_hold.x, 0.0, pos2.z - p_hold.z)
		var want2 := Vector3(sin(deg_to_rad(yaw_left)), 0.0, cos(deg_to_rad(yaw_left)))
		var dir2_dot := move2.normalized().dot(want2) if fwd2 > 0.01 else 0.0

		# stop 0.8 s
		tank.stop_drive()
		await _collect(tank, 48, all)
		var spd2 := tank.speed()

		# turn right 0.8 s (in place)
		tank.set_drive(0.0, -1.0)
		await _collect(tank, 48, all)
		var turn_right := wrapf(tank.hull_yaw_deg() - yaw_left, -180.0, 180.0)

		# stop 0.8 s + 0.2 s drift
		tank.stop_drive()
		await _collect(tank, 48, all)
		var p_hold2 := tank.global_position
		await _collect(tank, 12, all)
		var drift2 := _flat_dist(p_hold2, tank.global_position)
		var spd3 := tank.speed()
		var end_yaw := tank.hull_yaw_deg()

		# aggregate samples
		var floor_ok := 0
		var max_abs_y := 0.0
		var min_up := 1.0
		var min_other := 1e9
		var tank_hits := 0
		var nan := false
		var hit_log := ""
		for si in all.size():
			var s: Dictionary = all[si]
			if bool(s["on_floor"]):
				floor_ok += 1
			max_abs_y = maxf(max_abs_y, absf(float(s["y"])))
			min_up = minf(min_up, float(s["up_dot"]))
			min_other = minf(min_other, float(s["min_other"]))
			tank_hits += int(s["tank_hits"])
			if int(s["tank_hits"]) > 0 and hit_log.length() < 120:
				hit_log += "[s%d %s @(%.1f,%.1f)]" % [si, str(s["hit_names"]), float(s["x"]), float(s["z"])]
			for key in ["x", "y", "z", "yaw", "speed"]:
				if is_nan(float(s[key])):
					nan = true
		var floor_ratio := float(floor_ok) / maxf(1.0, float(all.size()))
		var turret_yaw := tank.turret_yaw_deg()
		var elev := tank.cannon_elev_deg()

		_check(tag + "_15_drive_forward", fwd1 >= 2.0 and dir_dot >= 0.98 and fwd2 >= 1.2 and dir2_dot >= 0.97,
			"forward1=%.2f m dir_dot=%.3f | forward2=%.2f m dir_dot=%.3f" % [fwd1, dir_dot, fwd2, dir2_dot])
		_check(tag + "_16_turn_left_right", turn_left >= 25.0 and absf(turn_left - 0.8 * tank.turn_speed_deg) <= 4.0 and turn_right <= -25.0 and absf(turn_right + 0.8 * tank.turn_speed_deg) <= 4.0 and absf(wrapf(end_yaw - start_yaw, -180.0, 180.0)) <= 4.0,
			"left=%.1f deg right=%.1f deg expected=+-%.1f net_end=%.1f deg (start %.1f)" % [turn_left, turn_right, 0.8 * tank.turn_speed_deg, wrapf(end_yaw - start_yaw, -180.0, 180.0), start_yaw])
		_check(tag + "_17_stop_and_hold", spd1 <= 0.03 and drift1 <= 0.02 and spd2 <= 0.03 and spd3 <= 0.03 and drift2 <= 0.02,
			"speed1=%.4f drift1=%.4f m | speed2=%.4f | speed3=%.4f drift3=%.4f m" % [spd1, drift1, spd2, spd3, drift2])
		_check(tag + "_18_turret_during_drive", absf(turret_yaw - 75.0) <= 2.0 and absf(elev - 12.0) <= 1.5,
			"turret_yaw=%.2f (target 75) cannon_elev=%.2f (target 12)" % [turret_yaw, elev])
		_check(tag + "_19_ground_and_physics_stability", floor_ratio >= 0.99 and max_abs_y <= 0.06 and min_up >= 0.999 and not nan,
			"on_floor_ratio=%.3f max_abs_y=%.4f min_up_dot=%.5f nan=%s samples=%d" % [floor_ratio, max_abs_y, min_up, str(nan), all.size()])
		_check(tag + "_20_no_tank_collision", min_other >= 5.0 and tank_hits == 0 and tank.distance_travelled >= 3.0,
			"min_distance_to_other_tank=%.2f m tank_hits=%d %s start=%s end=%s distance_travelled=%.2f m" % [min_other, tank_hits, hit_log, str(start_pos.snapped(Vector3(0.1, 0.1, 0.1))), str(tank.global_position.snapped(Vector3(0.1, 0.1, 0.1))), tank.distance_travelled])
		_variant_reports.append({
			"id": str(v["id"]), "name": str(v["name"]), "index": int(v["index"]),
			"forward1_m": snappedf(fwd1, 0.01), "forward2_m": snappedf(fwd2, 0.01),
			"turn_left_deg": snappedf(turn_left, 0.01), "turn_right_deg": snappedf(turn_right, 0.01),
			"stop_speed_max": snappedf(maxf(spd1, maxf(spd2, spd3)), 0.0001),
			"on_floor_ratio": snappedf(floor_ratio, 0.001), "max_abs_y": snappedf(max_abs_y, 0.0001),
			"turret_yaw_deg": snappedf(turret_yaw, 0.01), "cannon_elev_deg": snappedf(elev, 0.01),
			"distance_travelled_m": snappedf(tank.distance_travelled, 0.01),
		})
		tank.reset_to(EnemyChassisCatalog.park_position(i), 90.0)
		await _wait_physics(10)
	_reset_lineup_and_player()
	await _wait_physics(2)


# ------------------------------------------------------------------ waypoint patrol (all ten)

func _tank_hits_for(tank: EnemyChassisController) -> int:
	var hits := 0
	for ci in tank.get_slide_collision_count():
		var col := tank.get_slide_collision(ci)
		if col != null and col.get_collider() is EnemyChassisController:
			hits += 1
	return hits


func _min_other_dist(tank: EnemyChassisController) -> float:
	var best := 1e9
	for other in enemies:
		if other == tank:
			continue
		best = minf(best, _flat_dist(tank.global_position, other.global_position))
	return best


func _qa_waypoint_patrol() -> void:
	_reset_all_lanes(90.0)
	await _wait_physics(25)
	_assign_waypoint_patrol()
	var start: Array[Vector3] = []
	for t in enemies:
		start.append(t.global_position)
	_set_camera(ARENA_CAM_EYE, ARENA_CAM_TARGET, 44.0)
	var tank_hits := 0
	var floor_bad := 0
	var min_other := 1e9
	var total_frames := 660
	for f in total_frames:
		await get_tree().physics_frame
		for t in enemies:
			if not t.is_on_floor():
				floor_bad += 1
			tank_hits += _tank_hits_for(t)
			min_other = minf(min_other, _min_other_dist(t))
		if f == 240:
			await _shot("qa_08_waypoint_patrol_arena.png")
	var reached_fail: Array[String] = []
	var disp_fail: Array[String] = []
	var floor_fail: Array[String] = []
	var bounds_fail: Array[String] = []
	var ok_all := true
	for i in enemies.size():
		var t := enemies[i]
		var v := EnemyChassisCatalog.get_variant(t.variant_id)
		var disp := _flat_dist(start[i], t.global_position)
		if t.waypoints_reached < 2:
			reached_fail.append("%s:%d" % [str(v["id"]), t.waypoints_reached])
			ok_all = false
		if t.distance_travelled < 6.0:
			disp_fail.append("%s:travelled=%.1f,net=%.1f" % [str(v["id"]), t.distance_travelled, disp])
			ok_all = false
		if not t.is_on_floor() or absf(t.global_position.y) > 0.06:
			floor_fail.append(str(v["id"]))
			ok_all = false
		var p := t.global_position
		if p.x < 5.0 or p.x > 80.5 or p.z < 28.5 or p.z > 53.0:
			bounds_fail.append("%s:(%.1f,%.1f)" % [str(v["id"]), p.x, p.z])
			ok_all = false
	_check("G09_waypoint_patrol_all_ten", ok_all and tank_hits == 0 and floor_bad == 0 and min_other >= 4.2,
		"reached_fail=%s disp_fail=%s floor_fail=%s bounds_fail=%s tank_hits=%d floor_bad=%d min_pair=%.2f m frames=%d" % [str(reached_fail), str(disp_fail), str(floor_fail), str(bounds_fail), tank_hits, floor_bad, min_other, total_frames])
	for t in enemies:
		t.set_autopilot_mode("idle")
		t.stop_drive()
	await _wait_physics(12)


# ------------------------------------------------------------------ follow player (light chassis)

func _qa_follow_player() -> void:
	# Patrol left the tanks in their lane loops; line-up row and lanes/loops do not overlap.
	_reset_lineup_and_player()
	await _wait_physics(2)
	_park_all_at_slots()
	await _wait_physics(2)
	_reset_player_test_spot()
	var tank := enemies[0]
	tank.set_autopilot_mode("idle")
	tank.reset_to(EnemyChassisCatalog.lane_position(0), 90.0)
	await _wait_physics(25)
	tank.set_nav_map(map_root)
	tank.set_follow_target(player)
	tank.set_autopilot_mode("follow_player")
	var d0 := _flat_dist(tank.global_position, player.global_position)
	_set_camera(player.global_position + Vector3(9.0, 12.0, 14.0), player.global_position + Vector3(0.0, 0.5, 0.0), 44.0)
	await _wait_physics(180)
	await _shot("qa_09_follow_player_light.png")
	var tank_hits := 0
	var floor_bad := 0
	for f in 240:
		await get_tree().physics_frame
		tank_hits += _tank_hits_for(tank)
		if not tank.is_on_floor():
			floor_bad += 1
	await _wait_physics(40)
	var d1 := _flat_dist(tank.global_position, player.global_position)
	var spd := tank.speed()
	var expected_local := rad_to_deg(wrapf(atan2(player.global_position.x - tank.global_position.x, player.global_position.z - tank.global_position.z) - tank.rotation.y, -PI, PI))
	var turret_err := absf(wrapf(tank.turret_yaw_deg() - expected_local, -180.0, 180.0))
	var cp := tank.find_child(EnemyChassisCatalog.TURRET_CANNON_PIVOT_NAME, true, false) as Node3D
	var elev_target := -8.0
	if cp != null:
		var tp := tank.find_child(EnemyChassisCatalog.TURRET_TURRET_PIVOT_NAME, true, false) as Node3D
		var to_p := (player.global_position + Vector3(0.0, 1.2, 0.0)) - tp.global_position
		var flat := Vector2(to_p.x, to_p.z).length()
		elev_target = clampf(rad_to_deg(atan2(to_p.y, maxf(flat, 0.001))), tank.cannon_min_elev_deg, tank.cannon_max_elev_deg)
	var elev_err := absf(tank.cannon_elev_deg() - elev_target)
	_check("G10_follow_player_and_auto_aim",
		d0 - d1 >= 15.0 and d1 >= tank.follow_stop_distance - 0.6 and d1 <= tank.follow_stop_distance + 1.5 and spd <= 0.05 and tank_hits == 0 and floor_bad == 0 and tank.is_on_floor() and turret_err <= 3.0 and elev_err <= 1.5,
		"distance %.2f -> %.2f m (stop=%.1f) final_speed=%.4f m/s tank_hits=%d floor_bad=%d turret_err=%.2f deg cannon_elev=%.2f (target %.2f)" % [d0, d1, tank.follow_stop_distance, spd, tank_hits, floor_bad, turret_err, tank.cannon_elev_deg(), elev_target])
	tank.set_autopilot_mode("idle")
	tank.stop_drive()
	# Clear the follow stop area in three safe hops: player -> spawn, tank -> its park slot, then line-up.
	if player != null:
		player.global_position = PLAYER_SPAWN
		player.rotation.y = 0.0
		player.velocity = Vector3.ZERO
		player.set_turret_local(0.0, 0.0)
	await _wait_physics(2)
	tank.reset_to(EnemyChassisCatalog.park_position(0), 90.0)
	await _wait_physics(2)
	_reset_lineup_and_player()
	await _wait_physics(25)


# ------------------------------------------------------------------ visual evidence (windowed only)

func _qa_visual_evidence() -> void:
	if not shots_enabled or DisplayServer.get_name() == "headless":
		return
	_reset_lineup_and_player()
	if player != null:
		player.set_turret_local(-35.0, 12.0)
	await _wait_physics(12)

	# 1) map overview with line-up + player
	_set_camera(Vector3(44.5, 46.0, 88.0), Vector3(44.5, 0.0, 38.0), 40.0)
	await _wait_frames(3)
	await _shot("qa_00_overview_map_lineup_player.png")

	# 2) line-up views
	_set_camera(Vector3(11.0, 11.0, 66.0), Vector3(44.5, 1.0, 41.0), 42.0)
	await _wait_frames(3)
	await _shot("qa_01_lineup_three_quarter.png")
	_set_camera(Vector3(44.5, 9.0, 92.0), Vector3(44.5, 1.0, 40.8), 50.0)
	await _wait_frames(3)
	await _shot("qa_02_lineup_front.png")
	_set_camera(Vector3(44.5, 9.0, -10.0), Vector3(44.5, 1.0, 40.8), 50.0)
	await _wait_frames(3)
	await _shot("qa_03_lineup_rear.png")
	_set_camera(Vector3(44.5, 82.0, 40.9), Vector3(44.5, 0.0, 40.8), 42.0, Vector3(0.0, 0.0, -1.0))
	await _wait_frames(3)
	await _shot("qa_04_lineup_top.png")

	# 3) per-variant close-ups from six views (front, rear, left, right, top, three-quarter)
	for i in enemies.size():
		var t := enemies[i]
		var v := EnemyChassisCatalog.get_variant(t.variant_id)
		var p := t.global_position
		var tag := "qa_variant_%02d_%s" % [int(v["index"]), str(v["id"])]
		var views: Array = [
			["front", p + Vector3(0.0, 3.6, 11.0), p + Vector3(0.0, 1.5, 0.0), Vector3.UP],
			["rear", p + Vector3(0.0, 3.6, -11.0), p + Vector3(0.0, 1.5, 0.0), Vector3.UP],
			["left", p + Vector3(11.0, 3.6, 0.0), p + Vector3(0.0, 1.5, 0.0), Vector3.UP],
			["right", p + Vector3(-11.0, 3.6, 0.0), p + Vector3(0.0, 1.5, 0.0), Vector3.UP],
			["three_quarter", p + Vector3(8.0, 6.0, 9.0), p + Vector3(0.0, 1.5, 0.0), Vector3.UP],
			["top", p + Vector3(0.01, 15.0, 0.01), p + Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.0, -1.0)],
		]
		for vw in views:
			_set_camera(vw[1] as Vector3, vw[2] as Vector3, 35.0, vw[3] as Vector3)
			await _wait_frames(2)
			await _shot("%s_%s.png" % [tag, str(vw[0])])

	# 4) turret rotation + cannon elevation close-ups (Medium Chassis)
	if enemies.size() >= 2:
		var tm := enemies[1]
		var pm := tm.global_position
		var eye := pm + Vector3(8.0, 5.5, 9.0)
		var tgt := pm + Vector3(0.0, 1.6, 0.0)
		_set_camera(eye, tgt, 35.0)
		tm.snap_turret(0.0, 0.0)
		await _wait_frames(2)
		await _shot("qa_turret_medium_yaw_0.png")
		tm.snap_turret(60.0, 0.0)
		await _wait_frames(2)
		await _shot("qa_turret_medium_yaw_left_60.png")
		tm.snap_turret(-60.0, 0.0)
		await _wait_frames(2)
		await _shot("qa_turret_medium_yaw_right_60.png")
		tm.snap_turret(0.0, 18.0)
		await _wait_frames(2)
		await _shot("qa_cannon_medium_elevation_up_18.png")
		tm.snap_turret(0.0, -8.0)
		await _wait_frames(2)
		await _shot("qa_cannon_medium_elevation_down_minus8.png")
		tm.snap_turret(0.0, 0.0)

	# 5) player vs enemies comparison
	if player != null:
		player.set_turret_local(-30.0, 10.0)
		_set_camera(Vector3(11.5, 5.2, 56.0), Vector3(14.0, 1.2, 38.8), 42.0)
		await _wait_frames(3)
		await _shot("qa_10_player_vs_enemy_lineup.png")

	# 6) all ten driving forward / turning left with rotating turrets / stopped
	_reset_all_lanes(90.0)
	if player != null:
		player.global_position = PLAYER_SPAWN
		player.rotation.y = 0.0
		player.velocity = Vector3.ZERO
		player.set_turret_local(0.0, 0.0)
	await _wait_physics(20)
	_set_camera(Vector3(44.0, 28.0, 76.0), Vector3(44.0, 0.0, 39.0), 46.0)
	for t in enemies:
		t.set_turret_local(60.0, 12.0)
		t.set_drive(1.0, 0.0)
	await _wait_physics(34)
	await _shot("qa_11_all_ten_moving_forward.png")
	for t in enemies:
		t.set_drive(0.0, 1.0)
	await _wait_physics(26)
	await _shot("qa_12_all_ten_turning_left_turret_rotating.png")
	for t in enemies:
		t.stop_drive()
	await _wait_physics(45)
	await _shot("qa_13_all_ten_stopped.png")
	_reset_lineup_and_player()
	await _wait_physics(15)


# ------------------------------------------------------------------ performance

func _qa_performance() -> void:
	_reset_lineup_and_player()
	await _wait_physics(30)
	var proc := 0.0
	var phys := 0.0
	var fps_sum := 0.0
	var fps_n := 0
	var samples := 120
	for i in samples:
		await get_tree().process_frame
		proc += float(Performance.get_monitor(Performance.TIME_PROCESS))
		phys += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		if i >= 20:
			fps_sum += Engine.get_frames_per_second()
			fps_n += 1
	var avg_proc_ms := proc / float(samples) * 1000.0
	var avg_phys_ms := phys / float(samples) * 1000.0
	var fps_avg := fps_sum / float(maxi(1, fps_n))
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var vmem_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
	_perf = {
		"display": DisplayServer.get_name(),
		"window": [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)],
		"fps_avg": snappedf(fps_avg, 0.1),
		"avg_process_ms": snappedf(avg_proc_ms, 0.01),
		"avg_physics_ms": snappedf(avg_phys_ms, 0.01),
		"draw_calls": draw_calls,
		"primitives": prims,
		"nodes": nodes,
		"video_mem_mb": snappedf(vmem_mb, 0.1),
		"tanks_present": enemies.size() + (1 if player != null else 0),
	}
	_check("G11_performance_physics_time", avg_phys_ms < 33.5,
		"display=%s physics=%.3f ms process=%.3f ms fps=%.1f draw_calls=%d primitives=%d nodes=%d video_mem=%.1f MB (ten enemies + player + 3D level_01)" % [DisplayServer.get_name(), avg_phys_ms, avg_proc_ms, fps_avg, draw_calls, prims, nodes, vmem_mb])


# ------------------------------------------------------------------ finish

func _finish() -> void:
	var report := {
		"scene": EnemyChassisCatalog.TEST_SCENE,
		"map_level_json": EnemyChassisCatalog.TEST_MAP_JSON,
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"display_driver": DisplayServer.get_name(),
		"window_size": [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)],
		"passed": passed,
		"failed": failed,
		"total": passed + failed,
		"results": results,
		"screenshots": shots,
		"performance": _perf,
		"variants": _variant_reports,
		"variant_clips": _variant_reports,
		"map": map_root.summary() if map_root != null else {},
		"color_signatures_unique": _count_unique_color_sigs(),
	}
	_check("G12_ten_unique_chassis_color_sets", _count_unique_color_sigs() == 10, "unique_material_color_signatures=%d" % _count_unique_color_sigs())
	report["passed"] = passed
	report["failed"] = failed
	report["total"] = passed + failed
	report["results"] = results
	var text := JSON.stringify(report, "  ")
	print("QA SUMMARY: passed=%d failed=%d" % [passed, failed])
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("enemy_chassis_qa_results.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
	if auto_mode:
		get_tree().quit(0 if failed == 0 else 1)


func _count_unique_color_sigs() -> int:
	var seen := {}
	for k in _color_sigs.keys():
		var s := str(_color_sigs[k])
		if s != "":
			seen[s] = true
	return seen.size()
