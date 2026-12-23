extends Node2D
## QA scene for Map_11_Hybrid_Pilot (pilot hybrid map). Isolated in res://hybrid_maps/qa/.
## Loads the map through MapRegistry + MapLoader, adds the real PlayerTank.tscn, then runs
## automated physics tests and saves evidence.
##
## Headless:  godot --headless --fixed-fps 60 --path TankArena res://hybrid_maps/qa/Map_11_Hybrid_Pilot_QA.tscn -- --auto --out <dir>
## Windowed:  godot --path TankArena res://hybrid_maps/qa/Map_11_Hybrid_Pilot_QA.tscn -- --auto --out <dir>   (saves PNG screenshots)

const MAP_ID := "Map_11_Hybrid_Pilot"
const MANIFEST_PATH := "res://asset_library/asset_manifest.json"
const MAP_SCENE_DIR := "res://hybrid_maps/map_11_hybrid_pilot/"
const OVERLAY_SCRIPT := "res://asset_library/scripts/qa_collision_overlay.gd"
const PATH_MAX_FRAMES := 1500

var manifest: Dictionary = {}
var by_name: Dictionary = {}
var map: Node2D = null
var map_data: Dictionary = {}
var entities: Node2D = null
var ground: Sprite2D = null
var overlay: Node2D = null
var player: PlayerTank = null
var objects: Dictionary = {}
var results: Array[Dictionary] = []
var passed: int = 0
var failed: int = 0
var out_dir: String = ""
var auto_mode: bool = false
var shots: Array = []
var path_samples: Dictionary = {}
var _pressed: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.is_test_mode = true
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
		if args[i] == "--auto":
			auto_mode = true
	var txt := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		manifest = parsed
		for a in manifest.get("assets", []):
			by_name[str(a["name"])] = a
	call_deferred("_run")


# ------------------------------------------------------------------ helpers
func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _check(test: String, ok: bool, detail: String = "") -> void:
	results.append({"test": test, "ok": ok, "detail": detail})
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", test, detail])


func _point_hit(world_pos: Vector2, mask: int) -> Array:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = world_pos
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_point(q, 16)


func _circle_hits(world_pos: Vector2, radius: float, mask: int) -> int:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, world_pos)
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_shape(q, 16).size()


func _circle_body_hits(world_pos: Vector2, radius: float, body: Object) -> bool:
	for h in _circle_hits_raw(world_pos, radius, 1):
		if h.get("collider") == body:
			return true
	return false


func _circle_hits_raw(world_pos: Vector2, radius: float, mask: int) -> Array:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, world_pos)
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_shape(q, 16)


func _find_passable_point(center: Vector2, half_w: float, half_h: float, radius: float) -> Vector2:
	var best := Vector2.INF
	var best_d := 1e9
	var dy := -half_h
	while dy <= half_h:
		var dx := -half_w
		while dx <= half_w:
			var p: Vector2 = center + Vector2(dx, dy)
			if _circle_hits(p, radius, 1) == 0:
				var d: float = p.distance_to(center)
				if d < best_d:
					best_d = d
					best = p
			dx += 2.0
		dy += 2.0
	return best


func _asset_world(node: Node2D, asset_name: String, px: float, py: float) -> Vector2:
	var a: Dictionary = by_name[asset_name]
	var anchor: Dictionary = a["anchor"]
	return node.to_global(Vector2(px - float(anchor["x"]), py - float(anchor["y"])))


func _largest_opening(asset_name: String) -> Array:
	var a: Dictionary = by_name[asset_name]
	var best: Array = []
	var best_area := -1.0
	for o in a.get("transparent_openings", []):
		if float(o.get("area", 0)) > best_area:
			best_area = float(o.get("area", 0))
			best = o["bbox_xywh"]
	return best


func _solid_left_edge(asset_name: String, node: Node2D, world_y: float) -> float:
	## Leftmost x of any rect collision shape of the asset that covers world_y.
	var a: Dictionary = by_name[asset_name]
	var s: float = (node as Node2D).scale.x
	var left := 1e9
	for sh in a.get("collision_shapes", []):
		if str(sh.get("type", "")) != "rect":
			continue
		var yc: float = node.position.y + float(sh["y"]) * s
		var hh: float = float(sh["h"]) * s * 0.5
		if world_y >= yc - hh and world_y <= yc + hh:
			var xl: float = node.position.x + (float(sh["x"]) - float(sh["w"]) * 0.5) * s
			if xl < left:
				left = xl
	return left


func _set_action(a: String, on: bool) -> void:
	var was: bool = bool(_pressed.get(a, false))
	if on and not was:
		Input.action_press(a)
		_pressed[a] = true
	elif not on and was:
		Input.action_release(a)
		_pressed[a] = false


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		_set_action(a, false)


func _set_move_input(dir: Vector2) -> void:
	var t := 0.38
	_set_action("move_right", dir.x > t)
	_set_action("move_left", dir.x < -t)
	_set_action("move_down", dir.y > t)
	_set_action("move_up", dir.y < -t)


func _place(pos: Vector2) -> void:
	_release_all()
	player.global_position = pos
	player.velocity = Vector2.ZERO
	await _wait_physics(3)


func _drive(actions: Array, frames: int) -> Vector2:
	for a in actions:
		Input.action_press(a)
	await _wait_physics(frames)
	var p: Vector2 = player.global_position
	for a in actions:
		Input.action_release(a)
	await _wait_physics(3)
	return p


func _to_points(arr: Array) -> Array:
	var out: Array = []
	for p in arr:
		out.append(Vector2(float(p[0]), float(p[1])))
	return out


func _drive_path(points: Array, reversed_order: bool, max_frames: int) -> Dictionary:
	var pts: Array = _to_points(points)
	if reversed_order:
		pts.reverse()
	var idx := 0
	var frames := 0
	var samples: Array = []
	var start_pos: Vector2 = player.global_position
	while idx < pts.size() and frames < max_frames:
		var target: Vector2 = pts[idx]
		var to: Vector2 = target - player.global_position
		if to.length() < 15.0:
			idx += 1
			continue
		_set_move_input(to.normalized())
		await get_tree().physics_frame
		frames += 1
		samples.append([snappedf(player.global_position.x, 0.1), snappedf(player.global_position.y, 0.1)])
	_release_all()
	await _wait_physics(3)
	var end_pos: Vector2 = player.global_position
	var final_target: Vector2 = pts[pts.size() - 1]
	return {"frames": frames, "reached": idx >= pts.size(), "start": start_pos, "end": end_pos,
		"target": final_target, "end_dist": end_pos.distance_to(final_target), "samples": samples}


func _count_destructibles() -> int:
	var n := 0
	for c in entities.get_children():
		if c is CollisionObject2D and (c as CollisionObject2D).collision_layer == GameState.MASK_DESTRUCTIBLE:
			n += 1
	return n


func _find_by_asset(asset_name: String) -> Node:
	for od in map_data.get("objects", []):
		if str(od.get("asset", "")) == asset_name:
			var n: Node = objects.get(str(od["name"]))
			if n != null and is_instance_valid(n):
				return n
	return null


func _attach_player_and_overlay() -> void:
	player = load("res://scenes/player/PlayerTank.tscn").instantiate() as PlayerTank
	entities.add_child(player)
	player.global_position = map.call("get_player_spawn")
	var cam := player.get_node_or_null("Camera") as Camera2D
	if cam != null:
		var lim: Rect2i = map.call("get_camera_limits")
		cam.limit_left = lim.position.x
		cam.limit_top = lim.position.y
		cam.limit_right = lim.position.x + lim.size.x
		cam.limit_bottom = lim.position.y + lim.size.y
		cam.make_current()
	overlay = Node2D.new()
	overlay.name = "CollisionOverlay"
	overlay.set_script(load(OVERLAY_SCRIPT))
	overlay.z_index = 60
	map.add_child(overlay)
	var targets: Array = []
	for c in entities.get_children():
		if c == player:
			continue
		if c is CollisionObject2D:
			targets.append(c)
		else:
			for sub in c.get_children():
				if sub is CollisionObject2D:
					targets.append(sub)
	overlay.set("targets", targets)
	overlay.call("refresh")


func _save_screenshot(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path := file_name
	if out_dir != "":
		path = out_dir.path_join(file_name)
	var err := img.save_png(path)
	shots.append({"file": path, "saved": err == OK})
	print("screenshot ", path, " err=", err)


# ------------------------------------------------------------------ test run
func _run() -> void:
	await _wait_physics(2)

	# ---------- T1: registry (11 entries, legacy entries point at existing level files)
	var ids: Array[String] = MapLoader.list_map_ids()
	var reg_fail: Array[String] = []
	if ids.size() != 11:
		reg_fail.append("expected 11 ids, got %d" % ids.size())
	for i in range(1, 11):
		var lid := "Map_%02d" % i
		var e: Dictionary = MapRegistry.get_entry(lid)
		if e.is_empty():
			reg_fail.append(lid + ":missing")
			continue
		if str(e.get("kind", "")) != MapRegistry.LEGACY_KIND:
			reg_fail.append(lid + ":not legacy")
		if MapRegistry.legacy_level_id(lid) != i:
			reg_fail.append(lid + ":level_id")
		if not FileAccess.file_exists(str(e.get("level_file", ""))):
			reg_fail.append(lid + ":level_file missing")
	var e11: Dictionary = MapRegistry.get_entry(MAP_ID)
	if e11.is_empty() or str(e11.get("kind", "")) != MapRegistry.HYBRID_KIND:
		reg_fail.append("Map_11 entry missing or not hybrid")
	if not MapLoader.is_hybrid(MAP_ID):
		reg_fail.append("MapLoader.is_hybrid(Map_11) false")
	_check("T1_registry_11_maps_legacy_entries_unchanged", reg_fail.is_empty(),
		"ids=%d; legacy=Map_01..Map_10 -> resources/levels/level_XX.json; failures=%s" % [ids.size(), str(reg_fail)])

	# ---------- T2: MapData + ground image
	map_data = MapLoader.load_data(MAP_ID)
	var g: Dictionary = map_data.get("ground", {})
	var gtex_path := str(g.get("texture", ""))
	var gtex: Texture2D = load(gtex_path) if ResourceLoader.exists(gtex_path) else null
	var objs_def: Array = map_data.get("objects", [])
	var t2_ok: bool = str(map_data.get("format", "")) == MapLoader.MAP_FORMAT and str(map_data.get("kind", "")) == "hybrid" \
		and gtex != null and gtex.get_width() == 1672 and gtex.get_height() == 941 \
		and float(g.get("scale", -1.0)) == 1.0 and bool(g.get("upscaled", true)) == false \
		and objs_def.size() == 18 and not map_data.get("road_paths", {}).is_empty()
	_check("T2_mapdata_and_ground_unscaled", t2_ok,
		"format=%s kind=%s ground=%dx%d scale=%.2f upscaled=%s objects=%d road_paths=%d" % [
			str(map_data.get("format", "")), str(map_data.get("kind", "")),
			(gtex.get_width() if gtex != null else -1), (gtex.get_height() if gtex != null else -1),
			float(g.get("scale", -1.0)), str(g.get("upscaled", "?")), objs_def.size(), map_data.get("road_paths", {}).size()])

	# ---------- T3: instantiate through the loader
	map = MapLoader.instantiate(MAP_ID)
	if map == null:
		_check("T3_map_instantiates_from_registry", false, "MapLoader.instantiate returned null")
		_finish()
		return
	add_child(map)
	await _wait_frames(2)
	entities = map.get_node_or_null("Entities") as Node2D
	ground = map.get_node_or_null("Ground") as Sprite2D
	objects = map.get("objects") if map.get("objects") != null else {}
	_attach_player_and_overlay()
	await _wait_physics(2)
	var layer_fail: Array[String] = []
	var missing: Array[String] = []
	for od in objs_def:
		var nm := str(od["name"])
		var inst: Node = map.get("objects").get(nm) if map.get("objects") != null else null
		if inst == null or not is_instance_valid(inst):
			missing.append(nm)
			continue
		var body: CollisionObject2D = null
		if inst is CollisionObject2D:
			body = inst
		else:
			body = inst.get_node_or_null("StaticBody2D") as CollisionObject2D
		if body == null:
			layer_fail.append(nm + ":no body")
			continue
		var exp_layer := int(od["collision_layer"])
		if body.collision_layer != exp_layer or body.collision_mask != 0:
			layer_fail.append("%s:layer=%d(mask=%d) expected %d" % [nm, body.collision_layer, body.collision_mask, exp_layer])
	var t3_ok: bool = ground != null and ground.texture != null and ground.scale == Vector2(1, 1) \
		and entities != null and entities.y_sort_enabled and missing.is_empty() and layer_fail.is_empty() \
		and objects.size() == 18 and _count_destructibles() == 4 \
		and player.collision_layer == GameState.MASK_PLAYER and player.collision_mask == 13
	_check("T3_map_instantiates_from_registry_with_layers", t3_ok,
		"ground=%s scale=%s entities_y_sort=%s objects=%d destructibles=%d player_layer=%d player_mask=%d missing=%s layer_fail=%s" % [
			str(ground != null and ground.texture != null), str(ground.scale if ground != null else Vector2.ZERO),
			str(entities.y_sort_enabled if entities != null else false), objects.size(), _count_destructibles(),
			player.collision_layer, player.collision_mask, str(missing), str(layer_fail)])

	# ---------- T4: all road paths are clear for the tank circle (r=18) along the whole path
	var paths: Dictionary = map_data.get("road_paths", {})
	var road_bad: Array[String] = []
	var road_samples := 0
	for pname in paths.keys():
		var pts: Array = _to_points(paths[pname])
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var dist: float = a.distance_to(b)
			var steps: int = maxi(1, int(ceil(dist / 10.0)))
			for k in range(steps + 1):
				var p: Vector2 = a.lerp(b, float(k) / float(steps))
				road_samples += 1
				if _circle_hits(p, 18.0, 1) != 0:
					road_bad.append("%s@(%.0f,%.0f)" % [pname, p.x, p.y])
	_check("T4_road_paths_clear_for_tank_circle_r18", road_bad.is_empty() and road_samples > 400,
		"paths=%d samples=%d blocked=%d %s" % [paths.size(), road_samples, road_bad.size(), str(road_bad.slice(0, 5))])

	# ---------- T5: spawn clear
	var spawn: Vector2 = map.call("get_player_spawn")
	var spawn_ok: bool = _circle_hits(spawn, 18.0, 1) == 0 and _circle_hits(spawn, 20.0, 1) == 0
	_check("T5_spawn_position_clear", spawn_ok, "spawn=%s world hits r18=%d r20=%d" % [str(spawn), _circle_hits(spawn, 18.0, 1), _circle_hits(spawn, 20.0, 1)])

	# ---------- drives: real tank along the roads (autopilot on the road waypoints)
	var drive_plan := [
		["T6_drive_main_road_east", "main_west_to_east", false],
		["T7_drive_main_road_west", "main_west_to_east", true],
		["T8_drive_northwest_entry_north", "northwest_entry", false],
		["T9_drive_northwest_entry_south", "northwest_entry", true],
		["T10_drive_northeast_entry_north", "northeast_entry", false],
		["T11_drive_southwest_branch_south", "southwest_branch", false],
		["T12_drive_west_exit_west", "west_exit", false],
	]
	for dp in drive_plan:
		var tname := str(dp[0])
		var pname := str(dp[1])
		var rev := bool(dp[2])
		var pts: Array = _to_points(paths[pname])
		var start: Vector2 = pts[pts.size() - 1] if rev else pts[0]
		await _place(start)
		var res: Dictionary = await _drive_path(paths[pname], rev, PATH_MAX_FRAMES)
		path_samples[tname] = res["samples"]
		var moved: float = (res["end"] as Vector2).distance_to(res["start"])
		var ok: bool = bool(res["reached"]) and float(res["end_dist"]) <= 30.0 and moved > 40.0
		_check(tname, ok, "path=%s reversed=%s start=(%.1f,%.1f) end=(%.1f,%.1f) target=(%.1f,%.1f) end_dist=%.1f frames=%d moved=%.1f" % [
			pname, str(rev), (res["start"] as Vector2).x, (res["start"] as Vector2).y,
			(res["end"] as Vector2).x, (res["end"] as Vector2).y,
			(res["target"] as Vector2).x, (res["target"] as Vector2).y, float(res["end_dist"]), int(res["frames"]), moved])

	# ---------- T13: rock blocks tank
	var rock: Node2D = _find_by_asset("Rock_001") as Node2D
	var rock_a: Dictionary = by_name["Rock_001"]
	var rock_poly: Array = rock_a["collision_shapes"][0]["points"]
	var rock_top_rel := 1e9
	for pt in rock_poly:
		rock_top_rel = minf(rock_top_rel, float(pt[1]))
	var rock_rs: float = rock.scale.x
	var rock_start_y: float = rock.position.y + rock_top_rel * rock_rs - 150.0
	await _place(Vector2(rock.position.x, rock_start_y))
	var p_rock: Vector2 = await _drive(["move_down"], 110)
	var rock_top_w: float = rock.position.y + rock_top_rel * rock_rs
	var rock_stop_lo: float = rock_top_w - 32.0
	var rock_stop_hi: float = rock_top_w - 18.0 + 9.0
	var rock_ok: bool = p_rock.y >= rock_stop_lo and p_rock.y <= rock_stop_hi and p_rock.y > rock_start_y + 120.0
	_check("T13_rock_blocks_tank", rock_ok, "tank y %.1f -> %.1f (rock anchor y=%.1f, polygon top world y=%.1f, tank r=18; accepted stop range %.1f..%.1f)" % [rock_start_y, p_rock.y, rock.position.y, rock_top_w, rock_stop_lo, rock_stop_hi])

	# ---------- T14: building blocks tank
	var bld: Node2D = _find_by_asset("Building_CommandBase_Intact_001") as Node2D
	var bld_y: float = bld.position.y - 110.0
	var bld_left: float = _solid_left_edge("Building_CommandBase_Intact_001", bld, bld_y)
	var bld_stop_exp: float = bld_left - 18.0
	var bld_start := Vector2(bld_stop_exp - 170.0, bld_y)
	await _place(bld_start)
	var p_bld: Vector2 = await _drive(["move_right"], 110)
	var bld_ok: bool = absf(p_bld.x - bld_stop_exp) <= 8.0 and p_bld.x > bld_start.x + 60.0
	_check("T14_building_blocks_tank", bld_ok, "tank x %.1f -> %.1f (expected stop ~%.1f = left edge %.1f - 18; building centre x=%.1f)" % [bld_start.x, p_bld.x, bld_stop_exp, bld_left, bld.position.x])

	# ---------- T15: intact wall solid pier blocks tank
	var wall: Node2D = _find_by_asset("Wall_Intact_001") as Node2D
	var wall_a: Dictionary = by_name["Wall_Intact_001"]
	var pier_y: float = wall.position.y - 60.0
	var pier_left: float = _solid_left_edge("Wall_Intact_001", wall, pier_y)
	var pier_stop_exp: float = pier_left - 18.0
	var pier_start := Vector2(pier_stop_exp - 170.0, pier_y)
	await _place(pier_start)
	var p_pier: Vector2 = await _drive(["move_right"], 110)
	var pier_ok: bool = absf(p_pier.x - pier_stop_exp) <= 8.0 and p_pier.x > pier_start.x + 60.0
	_check("T15_wall_intact_pier_blocks_tank", pier_ok, "tank x %.1f -> %.1f (expected stop ~%.1f = solid pier left %.1f - 18)" % [pier_start.x, p_pier.x, pier_stop_exp, pier_left])

	# ---------- T16/T17: intact wall arch passable both ways
	var wbb: Array = wall_a["content_bbox"]
	var w_top: float = _asset_world(wall, "Wall_Intact_001", float(wbb[0]), float(wbb[1])).y
	var w_bottom: float = _asset_world(wall, "Wall_Intact_001", float(wbb[0]), float(wbb[3])).y
	var w_open: Array = _largest_opening("Wall_Intact_001")
	var w_arch_c: Vector2 = _asset_world(wall, "Wall_Intact_001", float(w_open[0]) + float(w_open[2]) * 0.5, float(w_open[1]) + float(w_open[3]) * 0.5)
	var w_through: Vector2 = _find_passable_point(w_arch_c, 90.0, 60.0, 18.0)
	var intact_ok_s: bool = false
	var intact_ok_n: bool = false
	var intact_detail := ""
	if w_through != Vector2.INF:
		var y0: float = w_bottom + 70.0
		await _place(Vector2(w_through.x, y0))
		var p_a: Vector2 = await _drive(["move_up"], 130)
		intact_ok_s = p_a.y < w_top - 40.0
		var y1: float = w_top - 70.0
		await _place(Vector2(w_through.x, y1))
		var p_b: Vector2 = await _drive(["move_down"], 130)
		intact_ok_n = p_b.y > w_bottom + 40.0
		intact_detail = "arch centre=%s passable x=%.1f; wall spans y %.1f..%.1f; S->N y %.1f -> %.1f; N->S y %.1f -> %.1f" % [str(w_arch_c), w_through.x, w_top, w_bottom, y0, p_a.y, y1, p_b.y]
	else:
		intact_detail = "no passable point found in arch scan (arch centre %s)" % str(w_arch_c)
	_check("T16_wall_intact_arch_passable_south_to_north", intact_ok_s, intact_detail)
	_check("T17_wall_intact_arch_passable_north_to_south", intact_ok_n, intact_detail)

	# ---------- T18/T19: ruined wall arch passable both ways (scale 1.25)
	var rwall: Node2D = _find_by_asset("Wall_Ruined_001") as Node2D
	var rwall_a: Dictionary = by_name["Wall_Ruined_001"]
	var rbb: Array = rwall_a["content_bbox"]
	var r_top: float = _asset_world(rwall, "Wall_Ruined_001", float(rbb[0]), float(rbb[1])).y
	var r_bottom: float = _asset_world(rwall, "Wall_Ruined_001", float(rbb[0]), float(rbb[3])).y
	var r_open: Array = _largest_opening("Wall_Ruined_001")
	var r_arch_c: Vector2 = _asset_world(rwall, "Wall_Ruined_001", float(r_open[0]) + float(r_open[2]) * 0.5, float(r_open[1]) + float(r_open[3]) * 0.5)
	var r_through: Vector2 = _find_passable_point(r_arch_c, 100.0, 65.0, 18.0)
	var ruined_ok_s: bool = false
	var ruined_ok_n: bool = false
	var ruined_detail := ""
	if r_through != Vector2.INF:
		var ry0: float = r_bottom + 70.0
		await _place(Vector2(r_through.x, ry0))
		var pr_a: Vector2 = await _drive(["move_up"], 150)
		ruined_ok_s = pr_a.y < r_top - 40.0
		var ry1: float = r_top - 70.0
		await _place(Vector2(r_through.x, ry1))
		var pr_b: Vector2 = await _drive(["move_down"], 150)
		ruined_ok_n = pr_b.y > r_bottom + 40.0
		ruined_detail = "arch centre=%s passable x=%.1f; wall spans y %.1f..%.1f; S->N y %.1f -> %.1f; N->S y %.1f -> %.1f" % [str(r_arch_c), r_through.x, r_top, r_bottom, ry0, pr_a.y, ry1, pr_b.y]
	else:
		ruined_detail = "no passable point found in arch scan (arch centre %s)" % str(r_arch_c)
	_check("T18_wall_ruined_arch_passable_south_to_north", ruined_ok_s, ruined_detail)
	_check("T19_wall_ruined_arch_passable_north_to_south", ruined_ok_n, ruined_detail)

	# ---------- T20/T21: tree trunk-only collision + canopy not solid
	var tree: Node2D = _find_by_asset("Tree_008") as Node2D
	var tree_a: Dictionary = by_name["Tree_008"]
	var tsh: Dictionary = tree_a["collision_shapes"][0]
	var trunk_w: Vector2 = tree.to_global(Vector2(float(tsh["x"]), float(tsh["y"])))
	var trunk_r_world: float = float(tsh["r"]) * tree.scale.x
	var tree_body: Object = tree.get_node("StaticBody2D")
	var canopy_point: Vector2 = tree.to_global(Vector2(0, -120))
	var canopy_blocked: bool = false
	for h in _point_hit(canopy_point, 1):
		if h.get("collider") == tree_body:
			canopy_blocked = true
	var canopy_side: Vector2 = Vector2(trunk_w.x + 55.0, trunk_w.y - 50.0)
	var side_hits_tree: bool = _circle_body_hits(canopy_side, 18.0, tree_body)
	var stop_y_exp: float = trunk_w.y - 18.0 - trunk_r_world
	var tree_y0: float = canopy_point.y
	await _place(Vector2(trunk_w.x, tree_y0))
	var p_tree: Vector2 = await _drive(["move_down"], 100)
	var tree_ok: bool = not canopy_blocked and not side_hits_tree and p_tree.y > tree_y0 + 20.0 and p_tree.y <= stop_y_exp + 4.0 and p_tree.y >= stop_y_exp - 12.0
	_check("T20_tree_canopy_not_solid_trunk_blocks", tree_ok,
		"canopy point %s tree-hit=%s; beside trunk point %s r18 tree-hit=%s; tank drove y %.1f -> %.1f (trunk centre=(%.1f,%.1f) r=%.1f expected stop %.1f)" % [
			str(canopy_point), str(canopy_blocked), str(canopy_side), str(side_hits_tree), tree_y0, p_tree.y, trunk_w.x, trunk_w.y, trunk_r_world, stop_y_exp])

	# ---------- T21: Y-sort setup (tank is a sibling of the trees in the y-sorted Entities layer)
	# Godot 4 y-sort is a painter's order inside the parent, child indices do not change. The visual
	# proof is in qa_ysort_tank_behind_crown.png and qa_ysort_tank_in_front_of_tree.png.
	var trees_configured := true
	var tree_count := 0
	for od in objs_def:
		if str(od.get("class", "")) == "tree":
			tree_count += 1
			var tn: Node = objects.get(str(od["name"]))
			if tn == null or not bool(tn.get("y_sort_enabled")) or tn.get_parent() != entities:
				trees_configured = false
	await _place(Vector2(trunk_w.x, trunk_w.y - 40.0))
	await _wait_physics(3)
	var tank_behind_y: float = player.global_position.y
	var behind_ok: bool = entities.y_sort_enabled and trees_configured and player.get_parent() == entities and tank_behind_y < tree.position.y
	await _place(Vector2(trunk_w.x, trunk_w.y + 42.0))
	await _wait_physics(3)
	var tank_front_y: float = player.global_position.y
	var front_ok: bool = player.get_parent() == entities and tank_front_y > tree.position.y and _circle_hits(player.global_position, 18.0, 1) == 0
	_check("T21_ysort_tank_behind_and_in_front_of_tree", behind_ok and front_ok,
		"entities_y_sort=%s trees_with_y_sort=%d/%d; tank y=%.1f < tree base y=%.1f (behind=%s); tank y=%.1f > tree base y=%.1f (front=%s); same parent=%s" % [
			str(entities.y_sort_enabled), tree_count, tree_count, tank_behind_y, tree.position.y, str(behind_ok), tank_front_y, tree.position.y, str(front_ok), str(player.get_parent() == entities)])

	# ---------- T23..T26: crate / barrel (existing Destructible system)
	var crate: Node2D = _find_by_asset("Crate_Wooden_001") as Node2D
	var barrel: Node2D = _find_by_asset("Barrel_Explosive_Red_001") as Node2D
	var crate_c: Dictionary = by_name["Crate_Wooden_001"]["collision_shapes"][0]
	var barrel_c: Dictionary = by_name["Barrel_Explosive_Red_001"]["collision_shapes"][0]
	var crate_cx: float = crate.position.x + float(crate_c["x"]) * crate.scale.x
	var crate_cy: float = crate.position.y + float(crate_c["y"]) * crate.scale.x
	var crate_half_w: float = float(crate_c["w"]) * crate.scale.x * 0.5
	var barrel_cx: float = barrel.position.x + float(barrel_c["x"]) * barrel.scale.x
	var barrel_cy: float = barrel.position.y + float(barrel_c["y"]) * barrel.scale.x
	var barrel_half_w: float = float(barrel_c["w"]) * barrel.scale.x * 0.5
	var destruct_ok: bool = crate.collision_layer == GameState.MASK_DESTRUCTIBLE and barrel.collision_layer == GameState.MASK_DESTRUCTIBLE \
		and crate.collision_mask == 0 and barrel.collision_mask == 0 and _count_destructibles() == 4 \
		and crate.is_in_group("destructibles") and barrel.is_in_group("destructibles")
	_check("T22_crate_and_barrel_use_destructible_layer_4", destruct_ok,
		"crate layer=%d mask=%d barrel layer=%d mask=%d destructibles=%d MASK_DESTRUCTIBLE=%d" % [crate.collision_layer, crate.collision_mask, barrel.collision_layer, barrel.collision_mask, _count_destructibles(), GameState.MASK_DESTRUCTIBLE])

	var crate_stop_exp: float = crate_cx - crate_half_w - 18.0
	var crate_start := Vector2(crate_stop_exp - 120.0, crate_cy)
	await _place(crate_start)
	var p_crate: Vector2 = await _drive(["move_right"], 80)
	var crate_block_ok: bool = absf(p_crate.x - crate_stop_exp) <= 8.0 and p_crate.x > crate_start.x + 40.0
	_check("T23_crate_blocks_tank", crate_block_ok, "tank x %.1f -> %.1f (expected stop ~%.1f)" % [crate_start.x, p_crate.x, crate_stop_exp])

	var crate_hits_before: int = _circle_hits(Vector2(crate_cx, crate_cy), 10.0, GameState.MASK_DESTRUCTIBLE)
	crate.call("apply_damage", 999.0, "player", crate.global_position, "direct")
	var crate_dead: bool = bool(crate.get("dead"))
	await _wait_physics(1)
	var crate_shape_off: bool = (crate.get_node("CollisionShape2D") as CollisionShape2D).disabled if is_instance_valid(crate) else true
	await _wait_physics(4)
	var crate_freed: bool = not is_instance_valid(crate)
	var crate_hits_after: int = _circle_hits(Vector2(crate_cx, crate_cy), 10.0, GameState.MASK_DESTRUCTIBLE)
	var crate_destr_after: int = _count_destructibles()
	await _place(crate_start)
	var p_crate2: Vector2 = await _drive(["move_right"], 70)
	var crate_destroy_ok: bool = crate_dead and crate_shape_off and crate_freed and crate_hits_before > 0 and crate_hits_after == 0 \
		and crate_destr_after == 3 and p_crate2.x > crate_cx + 15.0
	_check("T24_crate_destroyed_passable_and_cleaned", crate_destroy_ok,
		"dead=%s shape_disabled=%s freed=%s; destructible hits before=%d after=%d; destructibles left=%d; tank passed to x=%.1f (crate centre x=%.1f)" % [
			str(crate_dead), str(crate_shape_off), str(crate_freed), crate_hits_before, crate_hits_after, crate_destr_after, p_crate2.x, crate_cx])

	var barrel_stop_exp: float = barrel_cx + barrel_half_w + 18.0
	var barrel_start := Vector2(barrel_stop_exp + 120.0, barrel_cy)
	await _place(barrel_start)
	var p_barrel: Vector2 = await _drive(["move_left"], 80)
	var barrel_block_ok: bool = absf(p_barrel.x - barrel_stop_exp) <= 8.0 and p_barrel.x < barrel_start.x - 40.0
	_check("T25_barrel_blocks_tank", barrel_block_ok, "tank x %.1f -> %.1f (expected stop ~%.1f = barrel right edge + 18)" % [barrel_start.x, p_barrel.x, barrel_stop_exp])

	var barrel2: Node2D = _find_by_asset("Barrel_Fuel_Blue_001") as Node2D
	var barrel2_c: Dictionary = by_name["Barrel_Fuel_Blue_001"]["collision_shapes"][0]
	var barrel2_center: Vector2 = Vector2(barrel2.position.x + float(barrel2_c["x"]) * barrel2.scale.x, barrel2.position.y + float(barrel2_c["y"]) * barrel2.scale.x)
	var barrel_hits_before: int = _circle_hits(Vector2(barrel_cx, barrel_cy), 10.0, GameState.MASK_DESTRUCTIBLE)
	barrel.call("apply_damage", 999.0, "player", barrel.global_position, "direct")
	var barrel_dead: bool = bool(barrel.get("dead"))
	await _wait_physics(1)
	var barrel_shape_off: bool = (barrel.get_node("CollisionShape2D") as CollisionShape2D).disabled if is_instance_valid(barrel) else true
	await _wait_physics(4)
	var barrel_freed: bool = not is_instance_valid(barrel)
	var barrel_hits_after: int = _circle_hits(Vector2(barrel_cx, barrel_cy), 10.0, GameState.MASK_DESTRUCTIBLE)
	var barrel_destr_after: int = _count_destructibles()
	var barrel2_valid: bool = is_instance_valid(barrel2)
	var barrel2_hits: int = _circle_hits(barrel2_center, 10.0, GameState.MASK_DESTRUCTIBLE) if barrel2_valid else 0
	var barrel2_dist: float = Vector2(barrel_cx, barrel_cy).distance_to(barrel2_center)
	await _place(barrel_start)
	var p_barrel2: Vector2 = await _drive(["move_left"], 70)
	# Existing barrel blast (Combat.explode, CircleShape2D radius 84) reaches Barrel_2's body and destroys it
	# too (chain reaction). Crate_2 is outside the blast and must stay intact: 4 - crate - barrel - Barrel_2 = 1 left.
	var crate2: Node2D = _find_by_asset("Crate_Military_Ammo_001") as Node2D
	var crate2_c: Dictionary = by_name["Crate_Military_Ammo_001"]["collision_shapes"][0]
	var crate2_center: Vector2 = Vector2(crate2.position.x + float(crate2_c["x"]) * crate2.scale.x, crate2.position.y + float(crate2_c["y"]) * crate2.scale.x) if is_instance_valid(crate2) else Vector2.ZERO
	var crate2_hits: int = _circle_hits(crate2_center, 10.0, GameState.MASK_DESTRUCTIBLE) if is_instance_valid(crate2) else 0
	var barrel2_chain: bool = (not barrel2_valid) and barrel2_hits == 0
	# Barrel_2's own blast (centre at its collision centre, radius 84) then reaches Crate_2's body too.
	var crate2_chain: bool = (not is_instance_valid(crate2)) and crate2_hits == 0
	var barrel_ok: bool = barrel_dead and barrel_shape_off and barrel_freed and barrel_hits_before > 0 and barrel_hits_after == 0 		and barrel_destr_after == 0 and barrel2_chain and crate2_chain and p_barrel2.x < barrel_cx - 15.0
	_check("T26_barrel_destroyed_passable_and_cleaned", barrel_ok,
		"dead=%s shape_disabled=%s freed=%s; destructible hits before=%d after=%d; destructibles left=%d; chain: Barrel_2 destroyed by barrel blast (centre %.1f px, body edge inside r=84)=%s, then Crate_2 destroyed by Barrel_2 blast=%s; tank passed to x=%.1f (barrel centre x=%.1f)" % [
			str(barrel_dead), str(barrel_shape_off), str(barrel_freed), barrel_hits_before, barrel_hits_after, barrel_destr_after, barrel2_dist, str(barrel2_chain), str(crate2_chain), p_barrel2.x, barrel_cx])

	# ---------- T27: unload cleanup through the loader
	var rock_center := Vector2(rock.position.x, rock.position.y - 60.0 * rock.scale.x)
	var group_before: int = get_tree().get_nodes_in_group("destructibles").size()
	MapLoader.unload_map(map)
	await _wait_frames(4)
	await _wait_physics(2)
	var freed_map: bool = not is_instance_valid(map)
	var freed_entities: bool = not is_instance_valid(entities)
	var freed_player: bool = not is_instance_valid(player)
	var freed_tree: bool = not is_instance_valid(tree)
	var group_after: int = get_tree().get_nodes_in_group("destructibles").size()
	var rock_hits_after_unload: int = _circle_hits(rock_center, 20.0, 1)
	var trunk_hits_after_unload: int = _circle_hits(trunk_w, 20.0, 1)
	var crate_hits_after_unload: int = _circle_hits(Vector2(crate_cx, crate_cy), 10.0, GameState.MASK_DESTRUCTIBLE)
	var unload_ok: bool = freed_map and freed_entities and freed_player and freed_tree and group_after == 0 \
		and rock_hits_after_unload == 0 and trunk_hits_after_unload == 0 and crate_hits_after_unload == 0
	_check("T27_unload_clears_nodes_colliders_and_groups", unload_ok,
		"map_freed=%s entities_freed=%s player_freed=%s tree_freed=%s; destructibles group %d -> %d; physics hits after unload rock=%d trunk=%d crate=%d" % [
			str(freed_map), str(freed_entities), str(freed_player), str(freed_tree), group_before, group_after, rock_hits_after_unload, trunk_hits_after_unload, crate_hits_after_unload])
	map = null
	player = null
	entities = null
	objects = {}

	# ---------- T28: reload via the loader gives a clean fresh state
	map = MapLoader.instantiate(MAP_ID)
	add_child(map)
	await _wait_frames(2)
	entities = map.get_node_or_null("Entities") as Node2D
	ground = map.get_node_or_null("Ground") as Sprite2D
	objects = map.get("objects") if map.get("objects") != null else {}
	_attach_player_and_overlay()
	await _wait_physics(2)
	var reload_destr: int = _count_destructibles()
	var reload_rock: int = _circle_hits(rock_center, 20.0, 1)
	var reload_trunk: int = _circle_hits(trunk_w, 20.0, 1)
	var reload_ok: bool = objects.size() == 18 and reload_destr == 4 and reload_rock > 0 and reload_trunk > 0 \
		and int(map.get("removed_destructibles")) == 0 and entities.y_sort_enabled and player != null and is_instance_valid(player)
	_check("T28_reload_via_loader_restores_clean_state", reload_ok,
		"objects=%d destructibles=%d world hits rock=%d trunk=%d removed_counter=%d entities_y_sort=%s player_valid=%s" % [
			objects.size(), reload_destr, reload_rock, reload_trunk, int(map.get("removed_destructibles")), str(entities.y_sort_enabled), str(player != null and is_instance_valid(player))])

	# ---------- T29: legacy ids refuse the hybrid loader and keep the existing path
	var legacy_refused: bool = MapLoader.instantiate("Map_01") == null and not MapLoader.is_hybrid("Map_01")
	var legacy_data_ok := true
	for i in range(1, 11):
		var ld: Dictionary = GameState.load_level_data(i)
		if ld.is_empty() or not ld.has("grid") or (ld.get("grid", []) as Array).is_empty():
			legacy_data_ok = false
	var switch_ok: bool = legacy_refused and legacy_data_ok and MapRegistry.legacy_level_id("Map_07") == 7
	_check("T29_legacy_maps_keep_existing_loader", switch_ok,
		"MapLoader.instantiate('Map_01')=%s is_hybrid('Map_01')=%s; GameState.load_level_data(1..10) all have grid=%s; legacy_level_id('Map_07')=%d" % [
			"null" if legacy_refused else "non-null", str(MapLoader.is_hybrid("Map_01")), str(legacy_data_ok), MapRegistry.legacy_level_id("Map_07")])

	# ---------- visual evidence (windowed only)
	if DisplayServer.get_name() != "headless":
		var cam := player.get_node_or_null("Camera") as Camera2D
		if cam != null:
			cam.position_smoothing_enabled = false
			# overview with collision overlay (whole map fits at zoom 0.52)
			overlay.set("draw_enabled", true)
			overlay.call("refresh")
			cam.zoom = Vector2(0.52, 0.52)
			player.global_position = Vector2(836, 470)
			player.velocity = Vector2.ZERO
			await _wait_frames(4)
			await _save_screenshot("qa_map_overview_overlay.png")
			# walls / crates / barrels cluster with overlay
			cam.zoom = Vector2(0.72, 0.72)
			player.global_position = Vector2(740, 680)
			player.velocity = Vector2.ZERO
			await _wait_frames(4)
			await _save_screenshot("qa_walls_crates_overlay.png")
			# Y-sort evidence without overlay on the broad leafy tree Tree_S_1 (Tree_004):
			# tank behind (north of) the trunk base is drawn under the crown, then in front (south).
			overlay.set("draw_enabled", false)
			overlay.call("refresh")
			var ytree: Node2D = _find_by_asset("Tree_001") as Node2D
			var ytsh: Dictionary = by_name["Tree_001"]["collision_shapes"][0]
			var ytrunk: Vector2 = ytree.to_global(Vector2(float(ytsh["x"]), float(ytsh["y"])))
			cam.zoom = Vector2(1.35, 1.35)
			player.global_position = Vector2(ytrunk.x + 26.0, ytrunk.y - 58.0)
			player.velocity = Vector2.ZERO
			await _wait_frames(5)
			await _save_screenshot("qa_ysort_tank_behind_crown.png")
			player.global_position = Vector2(ytrunk.x + 26.0, ytrunk.y + 46.0)
			player.velocity = Vector2.ZERO
			await _wait_frames(5)
			await _save_screenshot("qa_ysort_tank_in_front_of_tree.png")
			# gameplay view on the road at spawn, overlay off
			cam.zoom = Vector2(1.0, 1.0)
			player.global_position = spawn
			player.velocity = Vector2.ZERO
			await _wait_frames(5)
			await _save_screenshot("qa_gameplay_road_spawn.png")
			# collision overlay on at spawn (player view)
			overlay.set("draw_enabled", true)
			overlay.call("refresh")
			cam.zoom = Vector2(0.75, 0.75)
			player.global_position = Vector2(560, 552)
			player.velocity = Vector2.ZERO
			await _wait_frames(4)
			await _save_screenshot("qa_player_view_overlay.png")
			cam.zoom = Vector2(1.0, 1.0)
			cam.position_smoothing_enabled = true

	_finish()


func _finish() -> void:
	var report := {
		"scene": "res://hybrid_maps/qa/Map_11_Hybrid_Pilot_QA.tscn",
		"map_id": MAP_ID,
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"display_driver": DisplayServer.get_name(),
		"map_scene": "res://hybrid_maps/map_11_hybrid_pilot/Map_11_Hybrid_Pilot.tscn",
		"map_data": "res://hybrid_maps/map_11_hybrid_pilot/map_11_hybrid_pilot.json",
		"passed": passed, "failed": failed, "total": passed + failed,
		"results": results,
		"screenshots": shots,
		"road_drive_samples": path_samples,
	}
	var text := JSON.stringify(report, "  ")
	print("QA SUMMARY: passed=%d failed=%d" % [passed, failed])
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("map_11_hybrid_qa_results.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
	if auto_mode:
		get_tree().quit(0 if failed == 0 else 1)
