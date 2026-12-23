class_name MasterTestController
extends Node2D

## Master test controller for all 10 Tank Arena maps.

const TANK_RADIUS := 18.0
const PLAYER_TANK_PATH := "res://scenes/player/PlayerTank.tscn"

var space_state: PhysicsDirectSpaceState2D
var all_results: Dictionary = {}
var log_lines: Array[String] = []

func _ready() -> void:
	_push_log("=== Master Collision Test - All 10 Maps ===")
	_push_log("")
	
	space_state = get_world_2d().direct_space_state
	_push_log("OK: Physics space state acquired")
	_push_log("")
	
	var sep := ""
	for i in range(60):
		sep += "="
	_push_log(sep)
	
	var map_count := 0
	while map_count < 10:
		var map_num := map_count + 1
		var map_id := "Map_" + ("0" + str(map_num) if map_num < 10 else str(map_num))
		var m := _get_map_info(map_num)
		_push_log(sep)
		_push_log("Testing " + m["id"] + " (" + m["name"] + ")")
		_push_log(sep)
		var result := _test_map(m)
		all_results[m["id"]] = result
		map_count += 1
	
	_push_log("")
	_push_log(sep)
	_push_log("MASTER TEST SUMMARY")
	_push_log(sep)
	var total_passed := 0
	var total_failed := 0
	map_count = 0
	while map_count < 10:
		var map_num := map_count + 1
		var map_id := "Map_" + ("0" + str(map_num) if map_num < 10 else str(map_num))
		var m := _get_map_info(map_num)
		var r = all_results[m["id"]]
		_push_log(m["id"] + " (" + m["name"] + "): Passed=" + str(r["passed"]) + ", Failed=" + str(r["failed"]) + ", Status=" + r["status"])
		total_passed += r["passed"]
		total_failed += r["failed"]
		map_count += 1
	_push_log("")
	_push_log("Total: Passed=" + str(total_passed) + ", Failed=" + str(total_failed))
	_push_log("=== Master Test Completed ===")
	
	DirAccess.make_dir_absolute("user://")
	var log_file := FileAccess.open("user://master_test_log.txt", FileAccess.WRITE)
	if log_file:
		for line in log_lines:
			log_file.store_line(line)
		log_file.close()
	
	_quit(0)

func _push_log(msg: String) -> void:
	log_lines.append(msg)
	print(msg)

func _get_map_info(map_num: int) -> Dictionary:
	var id := "Map_" + ("0" + str(map_num) if map_num < 10 else str(map_num))
	var names := ["Lake_Island", "Open_Meadow_Ruins", "River_Gorge_Bridge", "Impact_Crater_Field",
	              "River_Twin_Bridges", "Open_Grassland_No_Props", "Forest_Stream_Bridge",
	              "Ruined_Stone_Building", "Multi_Crater_Battlefield", "River_Crossing_Props"]
	var name = names[map_num - 1] as String
	var json_path := "res://Map_Collision_Output/" + id + "/Collision/collision_data.json"
	var png_path := "res://Map_Collision_Output/" + id + "/Source/" + id + ".png"
	return {"id": id, "name": name, "json": json_path, "png": png_path}

func _test_map(m: Dictionary) -> Dictionary:
	var json_path := m["json"] as String
	var png_path := m["png"] as String
	var map_id := m["id"] as String
	var map_name := m["name"] as String
	
	var results: Array[Dictionary] = []
	
	var json_file := FileAccess.open(json_path, FileAccess.READ)
	if json_file == null:
		_push_log("FAIL: Could not load " + json_path)
		return {"passed": 0, "failed": 1, "status": "ERROR_NO_JSON", "results": results}
	var json_str := json_file.get_as_text()
	json_file.close()
	var parsed_var = JSON.parse_string(json_str)
	if typeof(parsed_var) != TYPE_DICTIONARY:
		_push_log("FAIL: Invalid collision data JSON for " + map_id)
		return {"passed": 0, "failed": 1, "status": "ERROR_INVALID_JSON", "results": results}
	var data: Dictionary = parsed_var as Dictionary
	
	var collision_root := Node2D.new()
	collision_root.name = map_id + "_Collision"
	add_child(collision_root)
	
	var bg := Sprite2D.new()
	var tex = load(png_path)
	if tex != null:
		bg.texture = tex
	collision_root.add_child(bg)
	
	var body := StaticBody2D.new()
	body.name = "CollisionWorld"
	body.collision_layer = 1
	body.collision_mask = 2
	collision_root.add_child(body)
	
	var obstacle_count := 0
	var obstacle_polys = data.get("obstacle_polygons", []) as Array
	if typeof(obstacle_polys) == TYPE_ARRAY:
		for poly_data in obstacle_polys:
			var cp := CollisionPolygon2D.new()
			var pts := PackedVector2Array()
			for p in poly_data:
				pts.push_back(Vector2(p[0] as float, p[1] as float))
			cp.polygon = pts
			body.add_child(cp)
			obstacle_count += 1
	
	var water_count := 0
	var water_polys = data.get("water_polygons", []) as Array
	if typeof(water_polys) == TYPE_ARRAY:
		for poly_data in water_polys:
			var cp := CollisionPolygon2D.new()
			var pts := PackedVector2Array()
			for p in poly_data:
				pts.push_back(Vector2(p[0] as float, p[1] as float))
			cp.polygon = pts
			body.add_child(cp)
			water_count += 1
	
	_push_log("OK: " + map_id + " collision built - " + str(obstacle_count) + " obstacles, " + str(water_count) + " water")
	
	var collision_tscn_path := "res://Map_Collision_Output/" + map_id + "/Collision/" + map_id + "_Collision.tscn"
	var packed := PackedScene.new()
	packed.pack(collision_root)
	var err := ResourceSaver.save(packed, collision_tscn_path)
	if err == OK:
		_push_log("OK: " + map_id + " collision scene saved")
	else:
		_push_log("WARN: " + map_id + " could not save collision scene: " + str(err))
	
	var tank_packed := load(PLAYER_TANK_PATH)
	if tank_packed == null:
		_push_log("FAIL: Could not load player tank scene")
		return {"passed": 0, "failed": 1, "status": "ERROR_NO_TANK", "results": results}
	var tank = tank_packed.instantiate()
	tank.global_position = Vector2(500.0, 500.0)
	add_child(tank)
	
	ProjectSettings.set_setting("physics/2d/debug_draw/collision_shapes", true)
	
	_push_log("  Phase 1: Free movement tests")
	var free_positions: Array[Vector2] = [
		Vector2(500, 500), Vector2(200, 200), Vector2(1200, 200),
		Vector2(200, 700), Vector2(1200, 700), Vector2(800, 500), Vector2(400, 400)
	]
	for pos in free_positions:
		var blocked := _is_position_blocked(pos)
		var label := map_id + " Free " + str(pos)
		if blocked:
			_push_log("  FAIL: " + label)
			results.append({"label": label, "passed": false, "note": "Position incorrectly blocked"})
		else:
			_push_log("  PASS: " + label)
			results.append({"label": label, "passed": true, "note": "Position is free"})
	
	_push_log("  Phase 2: Obstacle blocking tests")
	var obs_test_positions: Array[Vector2] = []
	var obs_count := 0
	for poly_data in obstacle_polys:
		if obs_count >= 4:
			break
		var xs := 0.0
		var ys := 0.0
		for p in poly_data:
			xs += p[0] as float
			ys += p[1] as float
		var n = poly_data.size() as int
		obs_test_positions.append(Vector2(xs / n, ys / n))
		obs_count += 1
	
	for pos in obs_test_positions:
		var blocked := _is_position_blocked(pos)
		var label := map_id + " Obstacle " + str(pos)
		if blocked:
			_push_log("  PASS: " + label)
			results.append({"label": label, "passed": true, "note": "Position correctly blocked"})
		else:
			_push_log("  FAIL: " + label + " - not blocked")
			results.append({"label": label, "passed": false, "note": "Position not blocked"})
	
	_push_log("  Phase 3: Water boundary tests")
	if water_polys.size() > 0:
		var wp := water_polys[0] as Array
		var cx := 0.0
		var cy := 0.0
		for p in wp:
			cx += p[0] as float
			cy += p[1] as float
		var n := wp.size()
		var water_pos := Vector2(cx / n, cy / n)
		var blocked := _is_position_blocked(water_pos)
		var label := map_id + " Water " + str(water_pos)
		if blocked:
			_push_log("  PASS: " + label)
			results.append({"label": label, "passed": true, "note": "Water correctly blocked"})
		else:
			_push_log("  FAIL: " + label + " - water not blocked")
			results.append({"label": label, "passed": false, "note": "Water not blocked"})
	
	_push_log("  Phase 4: Movement path tests")
	var start_pos := Vector2(500, 500)
	for target in free_positions:
		if start_pos.distance_to(target) < 0.001:
			continue
		var path_clear := _test_path_clear(start_pos, target)
		var label := map_id + " Path " + str(start_pos) + "->" + str(target)
		if path_clear:
			_push_log("  PASS: " + label)
			results.append({"label": label, "passed": true, "note": "Path is clear"})
		else:
			_push_log("  FAIL: " + label + " - path blocked")
			results.append({"label": label, "passed": false, "note": "Path is blocked"})
	
	var passed := 0
	var failed := 0
	for r in results:
		if r["passed"] as bool:
			passed += 1
		else:
			failed += 1
	
	var status := "PASS" if failed == 0 else ("PARTIAL" if passed > 0 else "FAIL")
	
	collision_root.queue_free()
	tank.queue_free()
	
	return {"passed": passed, "failed": failed, "status": status, "results": results}

func _is_position_blocked(pos: Vector2) -> bool:
	var shape := CircleShape2D.new()
	shape.radius = TANK_RADIUS
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0, pos)
	params.collide_with_areas = false
	params.collide_with_bodies = true
	params.collision_mask = 1
	var result := space_state.intersect_shape(params)
	return result.size() > 0

func _test_path_clear(start: Vector2, target: Vector2) -> bool:
	if start.distance_to(target) < 0.001:
		return not _is_position_blocked(start)
	var dist := start.distance_to(target)
	var steps := int(dist / 10.0)
	if steps < 1:
		steps = 1
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pos := start.lerp(target, t)
		if _is_position_blocked(pos):
			return false
	return true

func _quit(code: int) -> void:
	get_tree().quit(code)
