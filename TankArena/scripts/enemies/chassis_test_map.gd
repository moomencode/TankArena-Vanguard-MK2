class_name ChassisTestMap
extends Node3D
## 3D test version of the EXISTING playable map (level_01.json "Green Valley").
##
## The production 2D map (LevelRoot.tscn + level_root.gd + level_01.json) is not changed. This
## test-only builder reads the same level JSON and the same project textures and rebuilds the same
## layout in 3D: ground tiles, path, water, bridge, wall/water collision, trees, rocks, buildings,
## crates and barrels. Scale: 48 px cell = 4.8 m (1 m = 10 px), so the 24 x 15 grid is 115.2 x 72 m.
## It also exposes an AStarGrid2D built with the same blocked-cell rule as LevelRoot._build_nav.

@export_file("*.json") var level_json_path: String = "res://resources/levels/level_01.json"
@export var pixels_per_meter: float = 10.0

const CELL_PX := 48.0
const WALL_VISUAL_HEIGHT := 1.3
const WALL_COLLIDER_HEIGHT := 2.0
const TREE_COLLIDER_RADIUS := 1.5
const ROCK_COLLIDER_RADIUS := 1.7
const BUILDING_COLLIDER_SIZE := Vector3(9.2, 3.0, 8.4)

var level_id: int = 1
var def: Dictionary = {}
var biome: String = "forest"
var cols: int = 0
var rows: int = 0
var grid: Array = []
var cell_m: float = 4.8
var map_size_m: Vector2 = Vector2.ZERO

var astar: AStarGrid2D = null
var ground_mesh: MeshInstance3D = null
var bridge_mesh: MeshInstance3D = null
var walls_root: Node3D = null
var prop_root: Node3D = null
var ground_body: StaticBody3D = null
var obstacles_body: StaticBody3D = null

var terrain_tex: Texture2D = null
var walls_tex: Texture2D = null
var bridge_tex: Texture2D = null

var _built: bool = false
var _prop_counts: Dictionary = {}
var _collider_counts: Dictionary = {}
var _shape_count: int = 0


func _ready() -> void:
	build()


func is_built() -> bool:
	return _built


func build() -> void:
	if _built:
		return
	_built = true
	_load_level()
	cell_m = CELL_PX / pixels_per_meter
	map_size_m = Vector2(cols * cell_m, rows * cell_m)
	terrain_tex = load("res://assets/tilesets/terrain/terrain_atlas.png") as Texture2D
	walls_tex = load("res://assets/tilesets/walls/walls_atlas.png") as Texture2D
	bridge_tex = AssetRegistry.tex("bridge_full")

	walls_root = Node3D.new()
	walls_root.name = "WallVisuals"
	add_child(walls_root)
	prop_root = Node3D.new()
	prop_root.name = "Props"
	add_child(prop_root)

	ground_body = StaticBody3D.new()
	ground_body.name = "Ground"
	ground_body.collision_layer = EnemyChassisCatalog.LAYER_WORLD
	ground_body.collision_mask = 0
	add_child(ground_body)
	obstacles_body = StaticBody3D.new()
	obstacles_body.name = "Obstacles"
	obstacles_body.collision_layer = EnemyChassisCatalog.LAYER_WORLD
	obstacles_body.collision_mask = 0
	add_child(obstacles_body)

	_build_ground()
	_build_ground_collider()
	_build_walls_visual()
	_build_cells()
	_build_solid_runs()
	_build_nav()


# ------------------------------------------------------------------ level data (read-only)

func _load_level() -> void:
	if not FileAccess.file_exists(level_json_path):
		push_error("ChassisTestMap: missing level JSON: %s" % level_json_path)
		def = {"id": 1, "biome": "forest", "grid": ["########################"]}
	else:
		var txt := FileAccess.get_file_as_string(level_json_path)
		var parsed: Variant = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			def = parsed
		else:
			push_error("ChassisTestMap: invalid level JSON: %s" % level_json_path)
			def = {"id": 1, "biome": "forest", "grid": ["########################"]}
	level_id = int(def.get("id", 1))
	biome = str(def.get("biome", "forest"))
	var raw_grid: Array = def.get("grid", [])
	grid = []
	for row in raw_grid:
		grid.append(str(row))
	if grid.is_empty():
		grid = ["########################"]
	rows = grid.size()
	cols = (grid[0] as String).length()
	var norm: Array = []
	for r in rows:
		var s: String = str(grid[r])
		if s.length() < cols:
			s = s + ".".repeat(cols - s.length())
		norm.append(s)
	grid = norm


func cell_char(cx: int, cy: int) -> String:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return "#"
	return (grid[cy] as String).substr(cx, 1)


func is_nav_blocked(ch: String) -> bool:
	return ch in ["#", "W", "T", "R", "S", "C", "B"]


func cell_to_world3(cx: int, cy: int) -> Vector3:
	return Vector3((cx + 0.5) * cell_m, 0.0, (cy + 0.5) * cell_m)


func world_to_cell3(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / cell_m)), int(floor(pos.z / cell_m)))


func px_to_m(px: float) -> float:
	return px / pixels_per_meter


# ------------------------------------------------------------------ tiles (same rules as LevelRoot)

func _ground_tile(cx: int, cy: int) -> Vector2i:
	var h := absi((cx * 73856093) ^ (cy * 19349663) ^ (level_id * 83492791)) % 16
	var h2 := absi((cx * 2654435761) ^ (cy * 40503) ^ (level_id * 9111)) % 16
	if biome == "base":
		var idx := AssetRegistry.TILE_STONE
		if h2 <= 3:
			idx = AssetRegistry.TILE_STONE_DARK
		return Vector2i(idx % 4, idx / 4)
	var gidx := AssetRegistry.TILE_GRASS_2
	match h:
		0, 1, 2, 11, 12: gidx = AssetRegistry.TILE_GRASS_1
		3, 4, 5, 10, 14: gidx = AssetRegistry.TILE_GRASS_2
		6, 13: gidx = AssetRegistry.TILE_GRASS_3
		7, 15: gidx = AssetRegistry.TILE_GRASS_DARK
		_: gidx = AssetRegistry.TILE_GRASS_2 if h2 % 3 != 0 else AssetRegistry.TILE_GRASS_1
	return Vector2i(gidx % 4, gidx / 4)


func _atlas(idx: int) -> Vector2i:
	return Vector2i(idx % 4, idx / 4)


func _is_path_char(cx: int, cy: int) -> bool:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return false
	var c := cell_char(cx, cy)
	return c == "~" or c == "D"


func _path_tile(cx: int, cy: int) -> Vector2i:
	var mask := 0
	if _is_path_char(cx, cy - 1):
		mask |= 1
	if _is_path_char(cx + 1, cy):
		mask |= 2
	if _is_path_char(cx, cy + 1):
		mask |= 4
	if _is_path_char(cx - 1, cy):
		mask |= 8
	return Vector2i(mask % 4, 3 + mask / 4)


func _ground_tile_for(cx: int, cy: int) -> Vector2i:
	var ch := cell_char(cx, cy)
	var tile := _ground_tile(cx, cy)
	if ch == "W":
		var wi := AssetRegistry.TILE_WATER if ((cx * 7 + cy * 13 + cx / 2) % 4) != 0 else AssetRegistry.TILE_WATER_DEEP
		tile = _atlas(wi)
	elif ch == "K":
		var wj := AssetRegistry.TILE_WATER_DEEP if ((cx * 3 + cy) % 2) == 0 else AssetRegistry.TILE_WATER
		tile = _atlas(wj)
	elif ch == "~" or ch == "D":
		if biome == "forest":
			tile = _path_tile(cx, cy)
		else:
			var h2 := absi((cx * 2654435761) ^ (cy * 40503) ^ (level_id * 9111)) % 16
			if ch == "D":
				tile = _atlas(AssetRegistry.TILE_SAND)
			else:
				var pi := AssetRegistry.TILE_STONE_DARK if h2 % 2 == 0 else AssetRegistry.TILE_DIRT_2
				tile = _atlas(pi)
	return tile


func _emit_quad(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, u0: float, v0: float, u1: float, v1: float, y: float) -> void:
	var n := Vector3.UP
	st.set_normal(n)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(Vector3(x0, y, z0))
	st.set_normal(n)
	st.set_uv(Vector2(u1, v0))
	st.add_vertex(Vector3(x1, y, z0))
	st.set_normal(n)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(Vector3(x1, y, z1))
	st.set_normal(n)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(Vector3(x0, y, z0))
	st.set_normal(n)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(Vector3(x1, y, z1))
	st.set_normal(n)
	st.set_uv(Vector2(u0, v1))
	st.add_vertex(Vector3(x0, y, z1))


func _build_ground() -> void:
	# Terrain atlas: 4 columns x 8 rows of 48 px tiles.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cy in rows:
		for cx in cols:
			var tile := _ground_tile_for(cx, cy)
			var u0 := float(tile.x) / 4.0
			var v0 := float(tile.y) / 8.0
			var u1 := float(tile.x + 1) / 4.0
			var v1 := float(tile.y + 1) / 8.0
			_emit_quad(st, cx * cell_m, (cx + 1) * cell_m, cy * cell_m, (cy + 1) * cell_m, u0, v0, u1, v1, 0.0)
	ground_mesh = MeshInstance3D.new()
	ground_mesh.name = "GroundMesh"
	ground_mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = terrain_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	ground_mesh.material_override = mat
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_mesh)

	# Bridge cells (K): 3 x 48 px pieces from bridge_full.png, slightly above the water tiles.
	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bridge_cells := 0
	for cy in rows:
		for cx in cols:
			if cell_char(cx, cy) != "K":
				continue
			bridge_cells += 1
			var piece := 1
			if cell_char(cx - 1, cy) != "K":
				piece = 0
			elif cell_char(cx + 1, cy) != "K":
				piece = 2
			var bu0 := float(piece) / 3.0
			var bu1 := float(piece + 1) / 3.0
			_emit_quad(bst, cx * cell_m, (cx + 1) * cell_m, cy * cell_m, (cy + 1) * cell_m, bu0, 0.0, bu1, 1.0, 0.04)
	bridge_mesh = MeshInstance3D.new()
	bridge_mesh.name = "BridgeMesh"
	bridge_mesh.mesh = bst.commit()
	if bridge_cells > 0 and bridge_tex != null:
		var bmat := StandardMaterial3D.new()
		bmat.albedo_texture = bridge_tex
		bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.roughness = 1.0
		bridge_mesh.material_override = bmat
		bridge_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bridge_mesh)


func _build_ground_collider() -> void:
	var cs := CollisionShape3D.new()
	cs.name = "GroundShape"
	var box := BoxShape3D.new()
	box.size = Vector3(map_size_m.x, 1.0, map_size_m.y)
	cs.shape = box
	cs.position = Vector3(map_size_m.x * 0.5, -0.5, map_size_m.y * 0.5)
	ground_body.add_child(cs)
	_shape_count += 1
	_collider_counts["ground"] = 1


# ------------------------------------------------------------------ walls (visual boxes per '#' cell)

func _build_walls_visual() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = walls_tex
	mat.uv1_scale = Vector3(0.5, 1.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.95
	mat.metallic = 0.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(cell_m, WALL_VISUAL_HEIGHT, cell_m)
	mesh.material = mat
	var n := 0
	for cy in rows:
		for cx in cols:
			if cell_char(cx, cy) != "#":
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Wall_%d_%d" % [cx, cy]
			mi.mesh = mesh
			mi.position = Vector3((cx + 0.5) * cell_m, WALL_VISUAL_HEIGHT * 0.5, (cy + 0.5) * cell_m)
			walls_root.add_child(mi)
			n += 1
	_prop_counts["wall_boxes"] = n


# ------------------------------------------------------------------ props (billboards + colliders)

func _is_bigtree_cell(cx: int, cy: int) -> bool:
	return level_id == 1 and Vector2i(cx, cy) in [Vector2i(6, 2), Vector2i(16, 11)]


func _is_rockcluster_cell(cx: int, cy: int) -> bool:
	return level_id == 1 and Vector2i(cx, cy) in [Vector2i(10, 5), Vector2i(21, 12)]


func _add_billboard(tex_key: String, pos_m: Vector3, scale_factor: float = 1.0, yaw_deg: float = 0.0) -> Sprite3D:
	var tex := AssetRegistry.tex(tex_key)
	if tex == null:
		return null
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = 1.0 / pixels_per_meter
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = true
	s.double_sided = true
	var h_m := float(tex.get_height()) / pixels_per_meter * scale_factor
	s.scale = Vector3(scale_factor, scale_factor, scale_factor)
	s.position = Vector3(pos_m.x, h_m * 0.5 + 0.02, pos_m.z)
	s.rotation.y = deg_to_rad(yaw_deg)
	prop_root.add_child(s)
	_prop_counts["billboards"] = int(_prop_counts.get("billboards", 0)) + 1
	return s


func _add_box_collider(center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	obstacles_body.add_child(cs)
	_shape_count += 1


func _add_cylinder_collider(center: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = center
	obstacles_body.add_child(cs)
	_shape_count += 1


func _count_collider(kind: String, n: int = 1) -> void:
	_collider_counts[kind] = int(_collider_counts.get(kind, 0)) + n


func _build_cells() -> void:
	var visited: Dictionary = {}
	for cy in rows:
		for cx in cols:
			var ch := cell_char(cx, cy)
			var cell := Vector2i(cx, cy)
			var center_px := Vector2((cx + 0.5) * CELL_PX, (cy + 0.5) * CELL_PX)
			var center_m := Vector3(px_to_m(center_px.x), 0.0, px_to_m(center_px.y))
			match ch:
				"T":
					if _is_bigtree_cell(cx, cy):
						_add_billboard("tree_big", center_m)
					else:
						_add_billboard("tree_forest" if ((cx * 5 + cy * 3) % 3) != 0 else "tree_pine", center_m)
					_add_cylinder_collider(Vector3(center_m.x, 1.0, center_m.z), TREE_COLLIDER_RADIUS, 2.0)
					_count_collider("tree")
				"R":
					if _is_rockcluster_cell(cx, cy):
						_add_billboard("rock_cluster", center_m)
					else:
						_add_billboard("rock_big" if ((cx + cy) % 2) == 0 else "rock_small", center_m)
					_add_cylinder_collider(Vector3(center_m.x, 0.6, center_m.z), ROCK_COLLIDER_RADIUS, 1.2)
					_count_collider("rock")
				"S":
					if not visited.has(cell) and cell_char(cx + 1, cy) == "S" and cell_char(cx, cy + 1) == "S" and cell_char(cx + 1, cy + 1) == "S":
						visited[cell] = true
						visited[Vector2i(cx + 1, cy)] = true
						visited[Vector2i(cx, cy + 1)] = true
						visited[Vector2i(cx + 1, cy + 1)] = true
						var bcenter_px := Vector2((cx + 1.0) * CELL_PX, (cy + 1.0) * CELL_PX)
						var bcenter_m := Vector3(px_to_m(bcenter_px.x), 0.0, px_to_m(bcenter_px.y))
						var bkey := "building_hq" if biome == "base" else "building_barracks"
						if ((cx + cy) % 3) == 0:
							bkey = "watchtower"
						_add_billboard(bkey, bcenter_m)
						_add_box_collider(Vector3(bcenter_m.x, BUILDING_COLLIDER_SIZE.y * 0.5, bcenter_m.z), BUILDING_COLLIDER_SIZE)
						_count_collider("building")
				"C":
					_add_billboard("crate_wood" if ((cx + cy) % 2) == 0 else "crate_metal", center_m)
					_add_box_collider(Vector3(center_m.x, 0.7, center_m.z), Vector3(1.5, 1.4, 1.5))
					_count_collider("crate")
				"B":
					_add_billboard("barrel_red" if ((cx * 3 + cy) % 2) == 0 else "barrel_blue", center_m)
					_add_cylinder_collider(Vector3(center_m.x, 0.7, center_m.z), 0.7, 1.4)
					_count_collider("barrel")
				_:
					pass
	# Decorative base gate from level_root.gd (level 1, no collision: the wall row is already solid).
	if level_id == 1:
		_add_billboard("base_gate", Vector3(px_to_m(1000.0), 0.0, px_to_m(412.0)), 0.86)
		_prop_counts["base_gate"] = 1


# ------------------------------------------------------------------ wall + water collision (same merged runs as LevelRoot)

func _build_solid_runs() -> void:
	var runs := 0
	for cy in rows:
		var run_start := -1
		for cx in cols + 1:
			var solid := cx < cols and (cell_char(cx, cy) == "#" or cell_char(cx, cy) == "W")
			if solid and run_start < 0:
				run_start = cx
			elif not solid and run_start >= 0:
				var length := cx - run_start
				var center := Vector3((run_start + length * 0.5) * cell_m, WALL_COLLIDER_HEIGHT * 0.5, (cy + 0.5) * cell_m)
				_add_box_collider(center, Vector3(length * cell_m, WALL_COLLIDER_HEIGHT, cell_m))
				runs += 1
				run_start = -1
	_count_collider("wall_water_runs", runs)


# ------------------------------------------------------------------ navigation (same rule as LevelRoot._build_nav)

func _build_nav() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, cols, rows)
	astar.cell_size = Vector2(cell_m, cell_m)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for cy in rows:
		for cx in cols:
			if is_nav_blocked(cell_char(cx, cy)):
				astar.set_point_solid(Vector2i(cx, cy), true)


func _nearest_free_cell(cell: Vector2i, max_radius: int = 5) -> Vector2i:
	var c := Vector2i(clampi(cell.x, 0, cols - 1), clampi(cell.y, 0, rows - 1))
	if not astar.is_point_solid(c):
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
	var out := PackedVector3Array()
	if astar == null:
		return out
	var a := _nearest_free_cell(world_to_cell3(from_pos))
	var b := _nearest_free_cell(world_to_cell3(to_pos))
	if a == b:
		out.append(cell_to_world3(b.x, b.y))
		return out
	# AStarGrid2D.get_point_path returns cell corners (col * cell_size, row * cell_size).
	# Convert each cell back to its centre in metres so paths match the grid cells.
	var pts: PackedVector2Array = astar.get_point_path(a, b, true)
	for p in pts:
		out.append(cell_to_world3(int(round(p.x / cell_m)), int(round(p.y / cell_m))))
	return out


# ------------------------------------------------------------------ summary for QA / report

func count_walkable_cells() -> int:
	var n := 0
	for cy in rows:
		for cx in cols:
			if not is_nav_blocked(cell_char(cx, cy)):
				n += 1
	return n


func summary() -> Dictionary:
	return {
		"level_json": level_json_path,
		"level_id": level_id,
		"biome": biome,
		"cols": cols,
		"rows": rows,
		"cell_m": cell_m,
		"map_size_m": [map_size_m.x, map_size_m.y],
		"walkable_cells": count_walkable_cells(),
		"props": _prop_counts,
		"colliders": _collider_counts,
		"total_obstacle_shapes": _shape_count - 1,
	}
