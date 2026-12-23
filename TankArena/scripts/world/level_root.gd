class_name LevelRoot
extends Node2D
## Builds a level from its JSON data (TileMapLayers + entity scenes), runs waves and checks the objective.

signal level_completed(result: Dictionary)
signal level_failed(result: Dictionary)
signal waves_changed(wave_index: int, wave_total: int)
signal enemies_changed(alive: int, remaining: int)
signal boss_spawned(boss: EnemyTank)
signal hint_changed(text: String)

const CELL := 48

var level_id: int = 1
var def: Dictionary = {}
var cols: int = 24
var rows: int = 15
var grid: Array = []
var player: PlayerTank
var entities: Node2D
var projectiles_layer: Node2D
var effects_layer: Node2D
var decor_ground: Node2D
var decals: Node2D
var shadows_layer: Node2D
var ground_layer: TileMapLayer
var overlay_layer: TileMapLayer
var shore_layer: TileMapLayer
var cliff_layer: TileMapLayer
var wall_layer: TileMapLayer
var walls_body: StaticBody2D
var astar: AStarGrid2D
var spawn_points: Array[Vector2] = []
var boss_points: Array[Vector2] = []
var player_start: Vector2 = Vector2.ZERO
var waves: Array = []
var wave_index: int = -1
var wave_timer: float = 0.0
var pending_wave: int = -1
var alive_enemies: Array = []
var total_enemies: int = 0
var killed: int = 0
var finished: bool = false
var failed: bool = false
var elapsed: float = 0.0
var rng := RandomNumberGenerator.new()
var boss: EnemyTank = null
var fail_timer: float = -1.0
var tutorial_hints: Array = []
var hint_index: int = 0
var hint_timer: float = 1.0
var destructible_cells: Dictionary = {}
var _used_spawns: Array[Vector2] = []


func _ready() -> void:
	level_id = GameState.current_level_id
	def = GameState.current_level
	if def.is_empty():
		def = GameState.load_level_data(level_id)
	rng.seed = level_id * 7919 + 17
	_parse_grid()
	_build_layers()
	_build_map()
	_build_nav()
	_spawn_player()
	waves = def.get("waves", [])
	tutorial_hints = def.get("tutorial", [])
	total_enemies = _count_total_enemies()
	pending_wave = 0
	wave_timer = 1.0
	enemies_changed.emit(0, total_enemies)
	hint_changed.emit("")


# ------------------------------------------------------------------ parsing

func _parse_grid() -> void:
	grid = def.get("grid", [])
	if grid.is_empty() or typeof(grid) != TYPE_ARRAY:
		push_error("Level %d: missing grid" % level_id)
		grid = ["########################"]
	if typeof(grid[0]) != TYPE_STRING:
		grid = []
		for row in def.get("grid", []):
			grid.append(str(row))
	cols = (grid[0] as String).length()
	rows = grid.size()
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


func _count_total_enemies() -> int:
	var total := 0
	for w in waves:
		for e in w.get("enemies", []):
			total += int(e.get("count", 1))
		if str(w.get("boss", "")) != "":
			total += 1
	return total


static func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / CELL)), int(floor(pos.y / CELL)))


static func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL, (cell.y + 0.5) * CELL)


func _in_bounds(cx: int, cy: int) -> bool:
	return cx >= 0 and cy >= 0 and cx < cols and cy < rows


func world_size() -> Vector2:
	return Vector2(cols * CELL, rows * CELL)


# ------------------------------------------------------------------ building

func _make_tileset(key: String) -> TileSet:
	var info: Dictionary = AssetRegistry.TILESETS[key]
	var ts := TileSet.new()
	var tile_size: int = int(info["tile"])
	ts.tile_size = Vector2i(tile_size, tile_size)
	var src := TileSetAtlasSource.new()
	src.texture = load(str(info["path"]))
	src.texture_region_size = Vector2i(tile_size, tile_size)
	for ty in int(info["rows"]):
		for tx in int(info["cols"]):
			src.create_tile(Vector2i(tx, ty))
	ts.add_source(src, 0)
	return ts


func _make_layer(layer_name: String, tileset: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tileset
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(layer)
	return layer


func _build_layers() -> void:
	var terrain_ts := _make_tileset("terrain")
	var wall_ts := _make_tileset("walls")
	ground_layer = _make_layer("GroundLayer", terrain_ts)
	overlay_layer = _make_layer("PathOverlayLayer", terrain_ts)
	shore_layer = _make_layer("ShoreLayer", _make_tileset("water_bank"))
	cliff_layer = _make_layer("CliffLayer", _make_tileset("cliff"))
	wall_layer = _make_layer("StaticObstacleLayer", wall_ts)
	decor_ground = Node2D.new()
	decor_ground.name = "GroundDecor"
	add_child(decor_ground)
	decals = Node2D.new()
	decals.name = "Decals"
	add_child(decals)
	shadows_layer = Node2D.new()
	shadows_layer.name = "Shadows"
	add_child(shadows_layer)
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	add_child(entities)
	projectiles_layer = Node2D.new()
	projectiles_layer.name = "Projectiles"
	add_child(projectiles_layer)
	effects_layer = Node2D.new()
	effects_layer.name = "Effects"
	add_child(effects_layer)
	walls_body = StaticBody2D.new()
	walls_body.name = "Walls"
	walls_body.collision_layer = GameState.MASK_WORLD
	walls_body.collision_mask = 0
	add_child(walls_body)


func _ground_tile(cx: int, cy: int) -> Vector2i:
	var biome := str(def.get("biome", "forest"))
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


func _is_water_like(cx: int, cy: int) -> bool:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return false
	var c := cell_char(cx, cy)
	return c == "W" or c == "K"


func _shore_mask(cx: int, cy: int) -> int:
	## Land neighbours around a water cell: 1=N, 2=E, 4=S, 8=W (bridge cells count as water).
	var m := 0
	if not _is_water_like(cx, cy - 1):
		m |= 1
	if not _is_water_like(cx + 1, cy):
		m |= 2
	if not _is_water_like(cx, cy + 1):
		m |= 4
	if not _is_water_like(cx - 1, cy):
		m |= 8
	return m


func _path_tile(cx: int, cy: int) -> Vector2i:
	## Soft-edge dirt path: 16-tile autotile chosen by which 4-neighbours are also path.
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


func _build_map() -> void:
	var visited: Dictionary = {}
	for cy in rows:
		for cx in cols:
			var ch := cell_char(cx, cy)
			var cell := Vector2i(cx, cy)
			var center := cell_to_world(cell)
			var h2 := absi((cx * 2654435761) ^ (cy * 40503) ^ (level_id * 9111)) % 16
			# Ground under everything
			ground_layer.set_cell(cell, 0, _ground_tile(cx, cy))
			match ch:
				"#":
					wall_layer.set_cell(cell, 0, Vector2i((cx + cy + level_id) % 2, 0))
				"W":
					var wi := AssetRegistry.TILE_WATER if ((cx * 7 + cy * 13 + cx / 2) % 4) != 0 else AssetRegistry.TILE_WATER_DEEP
					ground_layer.set_cell(cell, 0, _atlas(wi))
					var sm := _shore_mask(cx, cy)
					if sm != 0:
						shore_layer.set_cell(cell, 0, Vector2i(sm % 4, sm / 4))
				"K":
					# wooden bridge over water: water ground + bridge plank piece, walkable
					var wj := AssetRegistry.TILE_WATER_DEEP if ((cx * 3 + cy) % 2) == 0 else AssetRegistry.TILE_WATER
					ground_layer.set_cell(cell, 0, _atlas(wj))
					var piece := 1
					if cell_char(cx - 1, cy) != "K":
						piece = 0
					elif cell_char(cx + 1, cy) != "K":
						piece = 2
					var br := Sprite2D.new()
					br.name = "Bridge"
					br.set_meta("bridge_piece", piece)
					br.texture = AssetRegistry.tex("bridge_full")
					br.region_enabled = true
					br.region_rect = Rect2(piece * 48.0, 0.0, 48.0, 48.0)
					br.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					br.position = center
					decor_ground.add_child(br)
				"~":
					if str(def.get("biome", "forest")) == "forest":
						overlay_layer.set_cell(cell, 0, _path_tile(cx, cy))
					else:
						var pi := AssetRegistry.TILE_STONE_DARK if h2 % 2 == 0 else AssetRegistry.TILE_DIRT_2
						overlay_layer.set_cell(cell, 0, _atlas(pi))
				"D":
					if str(def.get("biome", "forest")) == "forest":
						overlay_layer.set_cell(cell, 0, _path_tile(cx, cy))
					else:
						overlay_layer.set_cell(cell, 0, _atlas(AssetRegistry.TILE_SAND))
				"P":
					player_start = center
				"e":
					spawn_points.append(center)
				"b":
					boss_points.append(center)
				"C":
					var v := "crate_wood" if ((cx + cy) % 2 == 0) else "crate_metal"
					_add_destructible("crate", v, cell)
				"B":
					var bv := "barrel_red" if ((cx * 3 + cy) % 2 == 0) else "barrel_blue"
					_add_destructible("barrel", bv, cell)
				"T":
					if _is_bigtree_cell(cx, cy):
						_add_sprite_prop("tree_big", center, Vector2(0, -10))
						_add_shadow_sprite("tree_big_shadow", center + Vector2(3, 22), 0.92)
					else:
						_add_sprite_prop("tree_forest" if ((cx * 5 + cy * 3) % 3) != 0 else "tree_pine", center, Vector2(0, -8))
						_add_prop_shadow(center + Vector2(3, 17), 1.05, 0.62, 0.40)
					_add_circle_obstacle(center, 15.0)
				"R":
					var big_rock := ((cx + cy) % 2) == 0
					if _is_rockcluster_cell(cx, cy):
						_add_sprite_prop("rock_cluster", center, Vector2.ZERO)
						_add_prop_shadow(center + Vector2(2, 14), 0.90, 0.52, 0.40)
					else:
						_add_sprite_prop("rock_big" if big_rock else "rock_small", center, Vector2.ZERO)
						_add_prop_shadow(center + Vector2(2, 13 if big_rock else 10), 0.80 if big_rock else 0.55, 0.48 if big_rock else 0.34, 0.38)
					_add_circle_obstacle(center, 17.0)
				"S":
					if not visited.has(cell) and cell_char(cx + 1, cy) == "S" and cell_char(cx, cy + 1) == "S" and cell_char(cx + 1, cy + 1) == "S":
						visited[cell] = true
						visited[Vector2i(cx + 1, cy)] = true
						visited[Vector2i(cx, cy + 1)] = true
						visited[Vector2i(cx + 1, cy + 1)] = true
						var bcenter := Vector2((cx + 1.0) * CELL, (cy + 1.0) * CELL)
						var bkey := "building_hq" if str(def.get("biome", "forest")) == "base" else "building_barracks"
						if ((cx + cy) % 3) == 0:
							bkey = "watchtower"
						_add_sprite_prop(bkey, bcenter, Vector2.ZERO)
						_add_prop_shadow(bcenter + Vector2(4, 34), 2.35, 1.30, 0.40)
						_add_rect_obstacle(bcenter, Vector2(92, 84))
						var btex := AssetRegistry.tex(bkey)
						var bw := float(btex.get_width()) if btex != null else 96.0
						var bh := float(btex.get_height()) if btex != null else 96.0
						_add_sprite_prop("flag_red", bcenter + Vector2(-bw * 0.24, -bh * 0.5 - 26.0), Vector2.ZERO)
						var hs := _add_sprite_prop("hazard_stripe", bcenter + Vector2(0.0, bh * 0.5 - 10.0), Vector2.ZERO)
						hs.scale = Vector2(clampf(bw / 96.0, 0.6, 1.0), 1.0)
				".":
					# non-blocking ground decoration (bushes, grass tufts, pebbles) on free cells
					_sprinkle_decor(cx, cy, center, h2)
				_:
					pass
	# P1 cliff autotile for the level 1 outcrop west of the river (visual only, walkability unchanged)
	for cy in rows:
		for cx in cols:
			if _is_cliff_cell(cx, cy):
				var cm := 0
				if _is_cliff_cell(cx, cy - 1):
					cm |= 1
				if _is_cliff_cell(cx + 1, cy):
					cm |= 2
				if _is_cliff_cell(cx, cy + 1):
					cm |= 4
				if _is_cliff_cell(cx - 1, cy):
					cm |= 8
				cliff_layer.set_cell(Vector2i(cx, cy), 0, Vector2i(cm % 4, cm / 4))
	if level_id == 1:
		# glowing base gate embedded in the north wall of the military camp (decorative, wall is already solid)
		var gate := _add_sprite_prop("base_gate", Vector2(1000.0, 412.0), Vector2.ZERO)
		gate.name = "BaseGate"
		gate.scale = Vector2(0.86, 0.86)
	# Wall & water collision (merged horizontal runs)
	for cy in rows:
		var run_start := -1
		for cx in cols + 1:
			var solid := cx < cols and (cell_char(cx, cy) == "#" or cell_char(cx, cy) == "W")
			if solid and run_start < 0:
				run_start = cx
			elif not solid and run_start >= 0:
				var length := cx - run_start
				var center := Vector2((run_start + length * 0.5) * CELL, (cy + 0.5) * CELL)
				_add_rect_obstacle(center, Vector2(length * CELL, CELL))
				run_start = -1


const CLIFF_CELLS_L1: Array[Vector2i] = [Vector2i(15, 8), Vector2i(16, 8), Vector2i(14, 9), Vector2i(15, 9), Vector2i(16, 9)]
const BIGTREE_CELLS_L1: Array[Vector2i] = [Vector2i(6, 2), Vector2i(16, 11)]
const ROCKCLUSTER_CELLS_L1: Array[Vector2i] = [Vector2i(10, 5), Vector2i(21, 12)]


func _is_cliff_cell(cx: int, cy: int) -> bool:
	return level_id == 1 and CLIFF_CELLS_L1.has(Vector2i(cx, cy))


func _is_bigtree_cell(cx: int, cy: int) -> bool:
	return level_id == 1 and BIGTREE_CELLS_L1.has(Vector2i(cx, cy))


func _is_rockcluster_cell(cx: int, cy: int) -> bool:
	return level_id == 1 and ROCKCLUSTER_CELLS_L1.has(Vector2i(cx, cy))


func _add_shadow_sprite(tex_key: String, pos: Vector2, alpha: float) -> void:
	if shadows_layer == null:
		return
	var sh := Sprite2D.new()
	sh.texture = AssetRegistry.tex(tex_key)
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sh.position = pos
	sh.modulate = Color(1, 1, 1, alpha)
	shadows_layer.add_child(sh)


func _add_prop_shadow(pos: Vector2, sx: float, sy: float, alpha: float) -> void:
	if shadows_layer == null:
		return
	var sh := Sprite2D.new()
	sh.texture = AssetRegistry.tex("shadow")
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sh.position = pos
	sh.scale = Vector2(sx, sy)
	sh.modulate = Color(1, 1, 1, alpha)
	shadows_layer.add_child(sh)


func _sprinkle_decor(cx: int, cy: int, center: Vector2, h2: int) -> void:
	if cx <= 1 or cy <= 1 or cx >= cols - 2 or cy >= rows - 2:
		return
	var biome := str(def.get("biome", "forest"))
	var roll := absi((cx * 92837111) ^ (cy * 689287499) ^ (level_id * 283923481)) % 100
	if biome == "base":
		if roll < 6:
			var keys_b := ["pebbles_a", "pebbles_b"]
			_place_decor(keys_b[roll % 2], center, Vector2((h2 % 15) - 7, ((h2 / 3) % 15) - 7), 1.0)
		return
	var rich := level_id == 1
	var t_tuft := 9 if rich else 6
	var t_bush := 19 if rich else 12
	var t_peb := 24 if rich else 15
	if roll < t_tuft:
		_place_decor("grass_tuft_01" if rich else "tuft_a", center, Vector2((h2 % 17) - 8, ((h2 / 5) % 17) - 8), 1.0)
	elif roll < t_bush:
		var keys_b2 := ["bush_01", "bush_02", "bush_03"] if rich else ["bush_a", "bush_b", "bush_c"]
		_place_decor(keys_b2[h2 % 3], center, Vector2((h2 % 13) - 6, ((h2 / 3) % 13) - 6), 1.0)
	elif roll < t_peb:
		var keys_p := ["pebbles_01"] if rich else ["pebbles_a", "pebbles_b"]
		_place_decor(keys_p[h2 % keys_p.size()], center, Vector2((h2 % 15) - 7, ((h2 / 3) % 15) - 7), 0.9)


func _place_decor(tex_key: String, center: Vector2, jitter: Vector2, sc: float) -> void:
	if decor_ground == null:
		return
	var tex := AssetRegistry.tex(tex_key)
	if tex == null:
		return
	var d := Sprite2D.new()
	d.texture = tex
	d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	d.position = center + jitter
	d.scale = Vector2(sc, sc)
	decor_ground.add_child(d)


func _add_sprite_prop(tex_key: String, pos: Vector2, offset_y: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = AssetRegistry.tex(tex_key)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	s.offset = offset_y
	entities.add_child(s)
	return s


func _add_rect_obstacle(center: Vector2, size: Vector2) -> void:
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	cs.shape = rect
	cs.position = center
	walls_body.add_child(cs)


func _add_circle_obstacle(center: Vector2, radius: float) -> void:
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	cs.shape = circle
	cs.position = center
	walls_body.add_child(cs)


func _add_destructible(kind: String, variant: String, cell: Vector2i) -> void:
	var node: Destructible = load("res://scenes/destructibles/Destructible.tscn").instantiate()
	node.configure(kind, variant, self)
	entities.add_child(node)
	node.position = cell_to_world(cell)
	destructible_cells[cell] = node


func _spawn_player() -> void:
	if player_start == Vector2.ZERO:
		player_start = cell_to_world(Vector2i(2, rows / 2))
	player = load("res://scenes/player/PlayerTank.tscn").instantiate()
	entities.add_child(player)
	player.global_position = player_start
	player.died.connect(_on_player_died)
	var cam := player.get_node_or_null("Camera")
	if cam != null:
		cam.set("limit_left", 0)
		cam.set("limit_top", 0)
		cam.set("limit_right", int(world_size().x))
		cam.set("limit_bottom", int(world_size().y))
		if cam.has_method("reset_smoothing"):
			cam.call("reset_smoothing")


# ------------------------------------------------------------------ navigation

func _is_nav_blocked(ch: String) -> bool:
	return ch in ["#", "W", "T", "R", "S", "C", "B"]


func _build_nav() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, cols, rows)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for cy in rows:
		for cx in cols:
			var ch := cell_char(cx, cy)
			if _is_nav_blocked(ch):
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
				if _in_bounds(n.x, n.y) and not astar.is_point_solid(n):
					return n
	return c


func get_path_points(from_pos: Vector2, to_pos: Vector2) -> PackedVector2Array:
	if astar == null:
		return PackedVector2Array()
	var a := _nearest_free_cell(world_to_cell(from_pos))
	var b := _nearest_free_cell(world_to_cell(to_pos))
	if a == b:
		return PackedVector2Array([cell_to_world(b)])
	var pts := astar.get_point_path(a, b, true)
	return pts


func _cell_is_free(cell: Vector2i) -> bool:
	if not _in_bounds(cell.x, cell.y):
		return false
	if astar.is_point_solid(cell):
		return false
	if destructible_cells.has(cell):
		return false
	return true


# ------------------------------------------------------------------ waves

func _process(delta: float) -> void:
	if finished or failed:
		if fail_timer > 0.0:
			fail_timer -= delta
			if fail_timer <= 0.0:
				_fail_level()
		return
	elapsed += delta
	if pending_wave >= 0:
		wave_timer -= delta
		if wave_timer <= 0.0:
			var w := pending_wave
			pending_wave = -1
			_spawn_wave(w)
	_tick_hints(delta)


func _tick_hints(delta: float) -> void:
	if tutorial_hints.is_empty():
		return
	hint_timer -= delta
	if hint_timer > 0.0:
		return
	if hint_index < tutorial_hints.size():
		# Emit the raw key: the HUD resolves keyboard or touch wording for the
		# current input mode, and re-resolves it if the language changes.
		hint_changed.emit(str(tutorial_hints[hint_index]))
		hint_index += 1
		hint_timer = 4.5
	elif hint_index == tutorial_hints.size():
		hint_changed.emit("")
		hint_index += 1


func _pop_free_spawn() -> Vector2:
	var candidates: Array[Vector2] = []
	for p in spawn_points:
		if player != null and p.distance_to(player.global_position) < 190.0:
			continue
		var ok := true
		for e in alive_enemies:
			if is_instance_valid(e) and (e as Node2D).global_position.distance_to(p) < 52.0:
				ok = false
				break
		if ok:
			candidates.append(p)
	if candidates.is_empty():
		# fallback: any free cell far from the player
		var tries := 0
		while tries < 80:
			tries += 1
			var c := Vector2i(rng.randi_range(1, cols - 2), rng.randi_range(1, rows - 2))
			if _cell_is_free(c) and not destructible_cells.has(c):
				var wp := cell_to_world(c)
				if player == null or wp.distance_to(player.global_position) > 200.0:
					return wp
		return cell_to_world(Vector2i(cols - 2, rows - 2))
	return candidates[rng.randi() % candidates.size()]


func _spawn_wave(index: int) -> void:
	if index < 0 or index >= waves.size():
		return
	wave_index = index
	var w: Dictionary = waves[index]
	waves_changed.emit(index + 1, waves.size())
	var boss_id := str(w.get("boss", ""))
	if boss_id != "":
		var bp := player_start + Vector2(260, 0)
		if boss_points.size() > 0:
			bp = boss_points[rng.randi() % boss_points.size()]
		_spawn_enemy(boss_id, bp)
	for e in w.get("enemies", []):
		var type_id := str(e.get("type", "normal"))
		var count := int(e.get("count", 1))
		for i in count:
			_spawn_enemy(type_id, _pop_free_spawn())
	enemies_changed.emit(alive_enemies.size(), remaining_enemies())


func _spawn_enemy(type_id: String, pos: Vector2) -> EnemyTank:
	var e: EnemyTank = load("res://scenes/enemies/EnemyTank.tscn").instantiate()
	var ed := Catalog.make_enemy(type_id)
	e.setup(ed, self, float(def.get("enemy_hp_mult", 1.0)), float(def.get("enemy_damage_mult", 1.0)))
	entities.add_child(e)
	e.global_position = pos
	e.died.connect(_on_enemy_died)
	alive_enemies.append(e)
	if ed.is_boss:
		boss = e
		boss_spawned.emit(e)
		AudioManager.play_music("music_boss")
	return e


func remaining_enemies() -> int:
	return maxi(0, total_enemies - killed)


func is_boss_level() -> bool:
	for w in waves:
		if str(w.get("boss", "")) != "":
			return true
	return false


# ------------------------------------------------------------------ events

func _on_enemy_died(enemy: TankBase) -> void:
	alive_enemies.erase(enemy)
	enemies_changed.emit(alive_enemies.size(), remaining_enemies())
	if finished or failed:
		return
	if alive_enemies.is_empty() and pending_wave < 0:
		if wave_index + 1 < waves.size():
			pending_wave = wave_index + 1
			wave_timer = 1.6
		else:
			_complete_level()


func on_enemy_killed(enemy: EnemyTank) -> void:
	killed += 1
	if player != null and not player.dead:
		player.kills += 1
	if enemy.data == null:
		return
	var chance := enemy.data.pickup_drop_chance
	if enemy.data.is_boss:
		chance = 1.0
	if rng.randf() <= chance:
		var weights: Dictionary = Catalog.PICKUP_WEIGHTS.get("boss" if enemy.data.is_boss else "enemy", {})
		var loot := Combat.pick_weighted(weights, rng)
		if loot != "":
			spawn_pickup(loot, enemy.global_position)
	if enemy.data.is_boss:
		spawn_pickup("health", enemy.global_position + Vector2(-26, 18))
		spawn_pickup("ammo", enemy.global_position + Vector2(26, 18))


func on_boss_died(_b: EnemyTank) -> void:
	if boss == _b:
		boss = null


func on_destructible_removed(node: Node, _kind: String) -> void:
	var cell := world_to_cell((node as Node2D).global_position)
	if destructible_cells.get(cell) == node:
		destructible_cells.erase(cell)
		if astar != null:
			astar.set_point_solid(cell, false)


func _on_player_died(_tank: TankBase) -> void:
	if not finished and not failed:
		fail_timer = 0.9
		failed = true


func _fail_level() -> void:
	if finished:
		return
	finished = true
	level_failed.emit({
		"level_id": level_id, "coins": 0, "kills": killed,
		"time": elapsed, "reward_base": 0, "bonus_coins": 0, "stars": 0,
	})


func _complete_level() -> void:
	if finished or failed:
		return
	finished = true
	var hp_ratio := 0.0
	if player != null:
		hp_ratio = clampf(player.hp / maxf(1.0, player.max_hp), 0.0, 1.0)
	var stars := 1
	if hp_ratio >= 0.6:
		stars = 3
	elif hp_ratio >= 0.3:
		stars = 2
	var base_reward := int(def.get("reward", 60))
	var bonus := player.level_coins if player != null else 0
	var result := {
		"level_id": level_id,
		"stars": stars,
		"time": elapsed,
		"reward_base": base_reward,
		"bonus_coins": bonus,
		"coins": base_reward + bonus,
		"kills": killed,
		"hp_ratio": hp_ratio,
	}
	level_completed.emit(result)


func spawn_pickup(kind: String, pos: Vector2) -> Pickup:
	var p: Pickup = load("res://scenes/pickups/Pickup.tscn").instantiate()
	p.kind = kind
	entities.add_child(p)
	p.global_position = Vector2(clampf(pos.x, 32.0, world_size().x - 32.0), clampf(pos.y, 32.0, world_size().y - 32.0))
	return p


# ------------------------------------------------------------------ test helpers

func force_complete_for_test() -> void:
	_complete_level()
