class_name MapTestController
extends Node2D

## Automated collision test controller for any Tank Arena map.

const COLLISION_JSON_PATH := "res://Map_Collision_Output/Map_02/Collision/collision_data.json"
const SOURCE_PNG_PATH := "res://Map_Collision_Output/Map_02/Source/Map_02.png"
const PLAYER_TANK_PATH := "res://scenes/player/PlayerTank.tscn"
const TANK_RADIUS := 18.0
const MAP_ID := "Map_02"
const MAP_NAME := "Open_Meadow_Ruins"

var tank: Node2D
var space_state: PhysicsDirectSpaceState2D
var test_results: Array[Dictionary] = []
var log_lines: Array[String] = []
var data: Dictionary = {}

func _ready() -> void:
	_push_log("=== " + MAP_ID + " Collision Test (" + MAP_NAME + ") ===")
	_push_log("")

	# Load collision data JSON
	var json_file := FileAccess.open(COLLISION_JSON_PATH, FileAccess.READ)
	if json_file == null:
		_push_log("FAIL: Could not load collision data JSON")
		_quit(1)
		return
	var json_str := json_file.get_as_text()
	json_file.close()
	var parsed_var = JSON.parse_string(json_str)
	if typeof(parsed_var) != TYPE_DICTIONARY:
		_push_log("FAIL: Invalid collision data JSON")
		_quit(1)
		return
	data = parsed_var as Dictionary

	# Build collision scene from JSON
	var collision_root := Node2D.new()
	collision_root.name = MAP_ID + "_Collision"
	add_child(collision_root)

	# Background sprite
	var bg := Sprite2D.new()
	bg.texture = load(SOURCE_PNG_PATH)
	collision_root.add_child(bg)

	# Static body for collisions
	var body := StaticBody2D.new()
	body.name = "CollisionWorld"
	body.collision_layer = 1
	body.collision_mask = 2
	collision_root.add_child(body)

	# Add obstacle polygons
	var obstacle_count := 0
	var obstacle_polys = data.get("obstacle_polygons", [])
	if typeof(obstacle_polys) == TYPE_ARRAY:
		for poly_data in obstacle_polys:
			var cp := CollisionPolygon2D.new()
			var pts := PackedVector2Array()
			for p in poly_data:
				pts.push_back(Vector2(p[0], p[1]))
			cp.polygon = pts
			body.add_child(cp)
			obstacle_count += 1

	# Add water polygons
	var water_count := 0
	var water_polys = data.get("water_polygons", []) as Array
	if typeof(water_polys) == TYPE_ARRAY:
		for poly_data in water_polys:
			var cp := CollisionPolygon2D.new()
			var pts := PackedVector2Array()
			for p in poly_data:
				pts.push_back(Vector2(p[0], p[1]))
			cp.polygon = pts
			body.add_child(cp)
			water_count += 1

	_push_log("OK: Collision scene built - " + str(obstacle_count) + " obstacles, " + str(water_count) + " water regions")

	# Save collision scene as .tscn
	var collision_tscn_path := "res://Map_Collision_Output/Map_02/Collision/Map_02_Collision.tscn"
	var packed := PackedScene.new()
	packed.pack(collision_root)
	var err := ResourceSaver.save(packed, collision_tscn_path)
	if err == OK:
		_push_log("OK: Collision scene saved")
	else:
		_push_log("WARN: Could not save collision scene: " + str(err))

	# Load player tank
	var tank_packed := load(PLAYER_TANK_PATH)
	if tank_packed == null:
		_push_log("FAIL: Could not load player tank scene")
		_quit(1)
		return
	tank = tank_packed.instantiate()
	tank.global_position = Vector2(500.0, 500.0)
	add_child(tank)
	_push_log("OK: Player tank instanced at (500, 500)")

	# Enable collision debug visualization
	ProjectSettings.set_setting("physics/2d/debug_draw/collision_shapes", true)

	# Get physics space state
	space_state = get_world_2d().direct_space_state
	_push_log("OK: Physics space state acquired")
	_push_log("")

	# Run all tests
	_run_all_tests()

func _push_log(msg: String) -> void:
	log_lines.append(msg)
	print(msg)

func _run_all_tests() -> void:
	_push_log("=== Phase 1: Free Movement Tests ===")

	var free_positions: Array[Vector2] = [
		Vector2(500, 500),
		Vector2(200, 200),
		Vector2(1200, 200),
		Vector2(200, 700),
		Vector2(1200, 700),
		Vector2(800, 500),
		Vector2(400, 400),
	]

	for pos in free_positions:
		var blocked := _is_position_blocked(pos)
		var label := "Free position " + str(pos)
		if blocked:
			_push_log("FAIL: " + label + " - position is blocked but should be free")
			_record_result(label, false, "Position incorrectly blocked")
		else:
			_push_log("PASS: " + label + " - position is free")
			_record_result(label, true, "Position is free")

	_push_log("")
	_push_log("=== Phase 2: Obstacle Blocking Tests ===")

	var obstacle_positions: Array[Vector2] = [
		Vector2(1376, 930),
		Vector2(212, 928),
		Vector2(1200, 923),
		Vector2(907, 912),
	]

	for pos in obstacle_positions:
		var blocked := _is_position_blocked(pos)
		var label := "Obstacle position " + str(pos)
		if blocked:
			_push_log("PASS: " + label + " - position correctly blocked")
			_record_result(label, true, "Position correctly blocked")
		else:
			_push_log("FAIL: " + label + " - position is not blocked but should be")
			_record_result(label, false, "Position not blocked when it should be")

	_push_log("")
	_push_log("=== Phase 3: Water Boundary Tests ===")

	# Water positions based on analysis
	var water_positions: Array[Vector2] = []
	var water_polys = data.get("water_polygons", []) as Array
	if typeof(water_polys) == TYPE_ARRAY and water_polys.size() > 0:
		# Use center of first water polygon
		var wp = water_polys[0] as Array
		var cx := 0.0
		var cy := 0.0
		for p in wp:
			cx += p[0] as float
			cy += p[1] as float
		cx /= wp.size()
		cy /= wp.size()
		water_positions.append(Vector2(cx, cy))

	for pos in water_positions:
		var blocked := _is_position_blocked(pos)
		var label := "Water position " + str(pos)
		if blocked:
			_push_log("PASS: " + label + " - water correctly blocked")
			_record_result(label, true, "Water correctly blocked")
		else:
			_push_log("FAIL: " + label + " - water not blocked")
			_record_result(label, false, "Water not blocked")

	_push_log("")
	_push_log("=== Phase 4: Movement Path Tests ===")

	var start_pos := Vector2(500, 500)
	for target in free_positions:
		var path_clear := _test_path_clear(start_pos, target)
		var label := "Path from " + str(start_pos) + " to " + str(target)
		if path_clear:
			_push_log("PASS: " + label)
			_record_result(label, true, "Path is clear")
		else:
			_push_log("FAIL: " + label + " - path is blocked")
			_record_result(label, false, "Path is blocked")

	_push_log("")
	_push_log("=== Test Summary ===")
	var passed := 0
	var failed := 0
	for r in test_results:
		if r.passed:
			passed += 1
		else:
			failed += 1
	_push_log("Passed: " + str(passed) + ", Failed: " + str(failed))
	_push_log("=== " + MAP_ID + " Collision Test Completed ===")

	# Save test log
	DirAccess.make_dir_absolute("user://")
	var log_file := FileAccess.open("user://map02_test_log.txt", FileAccess.WRITE)
	if log_file:
		for line in log_lines:
			log_file.store_line(line)
		log_file.close()
		_push_log("Test log saved")

	_write_test_report(passed, failed)

	_quit(0 if failed == 0 else 1)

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

func _record_result(label: String, passed: bool, note: String) -> void:
	test_results.append({"label": label, "passed": passed, "note": note})

func _write_test_report(passed: int, failed: int) -> void:
	var report := "# " + MAP_ID + " Collision Test Report (" + MAP_NAME + ")\n\n"
	report += "## Summary\n"
	report += "- Passed: " + str(passed) + "\n"
	report += "- Failed: " + str(failed) + "\n"
	report += "- Status: " + ("PASS" if failed == 0 else "FAIL") + "\n\n"
	report += "## Test Results\n\n"
	for r in test_results:
		report += "- [" + ("x" if r.passed else " ") + "] " + str(r.label) + ": " + str(r.note) + "\n"

	var f := FileAccess.open("user://map02_test_report.md", FileAccess.WRITE)
	if f:
		f.store_string(report)
		f.close()

func _quit(code: int) -> void:
	get_tree().quit(code)
