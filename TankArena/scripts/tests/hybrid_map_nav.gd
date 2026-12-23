class_name HybridMapNav
extends Node
## Phase 6 (hybrid) helpers derived from the EXISTING 2D level data (level_01.json):
##  - AStarGrid2D navigation with the same blocked-cell rule as LevelRoot._build_nav
##    (1 cell = 48 px = 4.8 m, 10 px = 1 m), exposed as get_path_points(from_m, to_m).
##  - Invisible 3D StaticBody3D colliders that mirror the 2D map obstacles and boundaries so the
##    3D tanks collide with the real 2D map layout (same rules as the Phase 4 ChassisTestMap).
## Nothing here renders terrain: the map itself is drawn only by the production 2D LevelRoot.

const CELL_M := 4.8
const PX_PER_M := 10.0
const CELL_PX := 48.0
const TREE_RADIUS_M := 1.5
const ROCK_RADIUS_M := 1.7
const BUILDING_SIZE_M := Vector3(9.2, 3.0, 8.4)
const BLOCKED_CHARS: Array[String] = ["#", "W", "T", "R", "S", "C", "B"]

var level_id: int = 1
var def: Dictionary = {}
var grid: Array = []
var cols: int = 0
var rows: int = 0
var astar: AStarGrid2D = null
var counts: Dictionary = {
	"wall_water_runs": 0, "trees": 0, "rocks": 0, "buildings": 0, "crates": 0, "barrels": 0,
	"boundaries": 0, "ground": 0, "collider_shapes": 0,
}


func _init(p_level_id: int = 1) -> void:
	load_level(p_level_id)


func load_level(p_level_id: int) -> void:
	level_id = p_level_id
	var path := "res://resources/levels/level_%02d.json" % level_id
	def = {}
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			def = parsed
	if def.is_empty():
		def = {"id": level_id, "biome": "forest", "grid": ["########################"]}
	var raw: Array = def.get("grid", [])
	grid = []
	for r in raw:
		grid.append(str(r))
	if grid.is_empty():
		grid = ["########################"]
	rows = grid.size()
	cols = (grid[0] as String).length()
	var norm: Array = []
	for r in rows:
		var s: String = str(grid[r])
		if s.length() < cols:
			s += ".".repeat(cols - s.length())
		norm.append(s)
	grid = norm
	_build_nav()


func _build_nav() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, cols, rows)
	astar.cell_size = Vector2(CELL_M, CELL_M)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for cy in rows:
		for cx in cols:
			if is_nav_blocked(cell_char(cx, cy)):
				astar.set_point_solid(Vector2i(cx, cy), true)


func cell_char(cx: int, cy: int) -> String:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return "#"
	return (grid[cy] as String).substr(cx, 1)


func is_nav_blocked(ch: String) -> bool:
	return ch in BLOCKED_CHARS


func map_size_px() -> Vector2:
	return Vector2(float(cols) * CELL_PX, float(rows) * CELL_PX)


func map_size_m() -> Vector2:
	return Vector2(float(cols) * CELL_M, float(rows) * CELL_M)


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL_M, 0.0, (float(c.y) + 0.5) * CELL_M)


func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / CELL_M)), int(floor(pos.z / CELL_M)))


func _nearest_free(cell: Vector2i, max_radius: int = 5) -> Vector2i:
	var c := Vector2i(clampi(cell.x, 0, cols - 1), clampi(cell.y, 0, rows - 1))
	if astar == null or not astar.is_point_solid(c):
		return c
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows and not astar.is_point_solid(n):
					return n
	return c


func get_path_points(from_pos: Vector3, to_pos: Vector3) -> PackedVector3Array:
	## Same contract as ChassisTestMap.get_path_points: world-space (metres) points along the
	## AStarGrid2D path built from the 2D level grid.
	var out := PackedVector3Array()
	if astar == null:
		return out
	var a := _nearest_free(world_to_cell(from_pos))
	var b := _nearest_free(world_to_cell(to_pos))
	if a == b:
		out.append(cell_to_world(b))
		return out
	var pts: PackedVector2Array = astar.get_point_path(a, b, true)
	for p in pts:
		out.append(cell_to_world(Vector2i(int(round(p.x / CELL_M)), int(round(p.y / CELL_M)))))
	return out


func is_walkable_world(pos: Vector3) -> bool:
	if astar == null:
		return true
	if pos.x < 0.0 or pos.z < 0.0 or pos.x >= map_size_m().x or pos.z >= map_size_m().y:
		return false
	return not astar.is_point_solid(world_to_cell(pos))


func nearest_walkable_world(pos: Vector3) -> Vector3:
	var clamped := Vector3(clampf(pos.x, 0.5, map_size_m().x - 0.5), 0.0, clampf(pos.z, 0.5, map_size_m().y - 0.5))
	if astar == null:
		return clamped
	return cell_to_world(_nearest_free(world_to_cell(clamped)))


func is_blocked_px(pos_px: Vector2) -> bool:
	## Shell blocking rule on the 2D map: wall/water/tree/rock/building/crate/barrel cells block.
	## Bridge cells ('K') and path/ground cells are free.
	var cx := int(floor(pos_px.x / CELL_PX))
	var cy := int(floor(pos_px.y / CELL_PX))
	return is_nav_blocked(cell_char(cx, cy))


func solid_cell_count() -> int:
	var n := 0
	if astar != null:
		for cy in rows:
			for cx in cols:
				if astar.is_point_solid(Vector2i(cx, cy)):
					n += 1
	return n


# ------------------------------------------------------------------ invisible 3D colliders

func _add_shape(body: StaticBody3D, shape: Shape3D, center: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
	counts["collider_shapes"] = int(counts["collider_shapes"]) + 1


func _add_box(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_add_shape(body, box, center)


func _add_cylinder(body: StaticBody3D, center: Vector3, radius: float, height: float) -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	_add_shape(body, cyl, center)


func build_colliders() -> StaticBody3D:
	## Returns a StaticBody3D (world layer 1) with invisible shapes that mirror the 2D map:
	## ground plane, boundary, walls/water runs, trees, rocks, buildings, crates, barrels.
	var body := StaticBody3D.new()
	body.name = "MapColliders3D"
	body.collision_layer = EnemyChassisCatalog.LAYER_WORLD
	body.collision_mask = 0
	var mw := map_size_m().x
	var mh := map_size_m().y
	# ground plane (invisible; the visual ground is the 2D map)
	_add_box(body, Vector3(mw * 0.5, -0.5, mh * 0.5), Vector3(mw, 1.0, mh))
	counts["ground"] = 1
	# playable boundaries (outside the map rectangle)
	_add_box(body, Vector3(-1.0, 2.0, mh * 0.5), Vector3(2.0, 4.0, mh + 6.0))
	_add_box(body, Vector3(mw + 1.0, 2.0, mh * 0.5), Vector3(2.0, 4.0, mh + 6.0))
	_add_box(body, Vector3(mw * 0.5, 2.0, -1.0), Vector3(mw + 6.0, 4.0, 2.0))
	_add_box(body, Vector3(mw * 0.5, 2.0, mh + 1.0), Vector3(mw + 6.0, 4.0, 2.0))
	counts["boundaries"] = 4
	# walls + water: merged horizontal runs per row (same as LevelRoot)
	for cy in rows:
		var run_start := -1
		for cx in cols + 1:
			var solid := cx < cols and (cell_char(cx, cy) == "#" or cell_char(cx, cy) == "W")
			if solid and run_start < 0:
				run_start = cx
			elif not solid and run_start >= 0:
				var length := cx - run_start
				var center := Vector3((float(run_start) + float(length) * 0.5) * CELL_M, 1.0, (float(cy) + 0.5) * CELL_M)
				_add_box(body, center, Vector3(float(length) * CELL_M, 2.0, CELL_M))
				counts["wall_water_runs"] = int(counts["wall_water_runs"]) + 1
				run_start = -1
	# props
	var visited: Dictionary = {}
	for cy in rows:
		for cx in cols:
			var ch := cell_char(cx, cy)
			var cell := Vector2i(cx, cy)
			var c := cell_to_world(cell)
			match ch:
				"T":
					_add_cylinder(body, c + Vector3(0, 1.2, 0), TREE_RADIUS_M, 2.4)
					counts["trees"] = int(counts["trees"]) + 1
				"R":
					_add_cylinder(body, c + Vector3(0, 0.8, 0), ROCK_RADIUS_M, 1.6)
					counts["rocks"] = int(counts["rocks"]) + 1
				"C":
					_add_box(body, c + Vector3(0, 0.7, 0), Vector3(1.5, 1.4, 1.5))
					counts["crates"] = int(counts["crates"]) + 1
				"B":
					_add_cylinder(body, c + Vector3(0, 0.7, 0), 0.7, 1.4)
					counts["barrels"] = int(counts["barrels"]) + 1
				"S":
					if not visited.has(cell) and cell_char(cx + 1, cy) == "S" and cell_char(cx, cy + 1) == "S" and cell_char(cx + 1, cy + 1) == "S":
						visited[cell] = true
						visited[Vector2i(cx + 1, cy)] = true
						visited[Vector2i(cx, cy + 1)] = true
						visited[Vector2i(cx + 1, cy + 1)] = true
						var bc := Vector3((float(cx) + 1.0) * CELL_M, BUILDING_SIZE_M.y * 0.5, (float(cy) + 1.0) * CELL_M)
						_add_box(body, bc, BUILDING_SIZE_M)
						counts["buildings"] = int(counts["buildings"]) + 1
				_:
					pass
	return body


func summary() -> Dictionary:
	return {
		"level_id": level_id,
		"level_name": str(def.get("name_en", "")),
		"grid": [cols, rows],
		"cell_px": CELL_PX,
		"cell_m": CELL_M,
		"map_size_px": [map_size_px().x, map_size_px().y],
		"map_size_m": [map_size_m().x, map_size_m().y],
		"nav_solid_cells": solid_cell_count(),
		"nav_walkable_cells": cols * rows - solid_cell_count(),
		"colliders": counts.duplicate(),
	}
