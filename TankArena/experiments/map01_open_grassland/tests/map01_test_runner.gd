extends Node
## Live physics test runner for the Map 01 "Open Grassland" POC.
## Drives the REAL player tank (res://scenes/player/PlayerTank.tscn) on the REAL map scene
## and queries the real Godot physics space (layer 1 world bodies).
## Run:
##   godot --headless --path TankArena \
##     res://experiments/map01_open_grassland/tests/Map01TestRunner.tscn
## Exit code 0 = all checks passed, 1 = at least one failed check.

const EXP := "res://experiments/map01_open_grassland/"
const MAP_SCENE := EXP + "map01_open_grassland.tscn"
const TANK_SCENE := "res://scenes/player/PlayerTank.tscn"
const TEST_SAVE := "user://map01_test_save.json"
const TEST_BAK := "user://map01_test_save.bak.json"
const TEST_CORRUPT := "user://map01_test_save.corrupt.json"

const WORLD_MASK := 1
const ACTIONS := ["move_left", "move_right", "move_up", "move_down"]
const R_BODY := 18.0

const GROUND_W := 1672.0
const GROUND_H := 941.0

const CAT_NODE := {"water": "Water", "trees": "Trees", "rocks": "Rocks", "walls": "Walls", "props": "Props"}

# Collision area / sprite-box-area thresholds measured on the built assets.
const AREA_FRAC_MIN := {"water": 0.75, "rocks": 0.20, "walls": 0.18, "props": 0.50}
const AREA_FRAC_MAX := {"water": 0.95, "rocks": 0.60, "walls": 0.62, "props": 0.90}
const AREA_FRAC_MAX_ALL := 0.90

var passed := 0
var failed := 0
var failures: Array[String] = []
var _current := ""

var _real_paths := {}
var _real_save := {}
var _real_test_mode := false

var _map: Node2D
var _tank: PlayerTank
var _space: PhysicsDirectSpaceState2D
var _layout: Dictionary
var _ground_img: Image
var _sprites := {}
var _sprite_cat := {}
var _bodies := {}
var _sprite_imgs := {}
var _layout_by_id := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_real_paths = {"save": SaveManager.save_path, "bak": SaveManager.backup_path, "corrupt": SaveManager.corrupt_path}
	_real_save = SaveManager.data.duplicate(true)
	_real_test_mode = GameState.is_test_mode
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("%s: %s" % [_current, msg])
		print("  FAIL [%s] %s" % [_current, msg])


func begin(name: String) -> void:
	_current = name
	print("TEST %s" % name)


func info(msg: String) -> void:
	print("  INFO [%s] %s" % [_current, msg])


func measure(msg: String) -> void:
	print("  MEASURE [%s] %s" % [_current, msg])


# ---------------------------------------------------------------- save isolation

func _use_test_save() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.backup_path = TEST_BAK
	SaveManager.corrupt_path = TEST_CORRUPT
	for p in [TEST_SAVE, TEST_BAK, TEST_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _restore_save() -> void:
	for p in [TEST_SAVE, TEST_BAK, TEST_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.save_path = str(_real_paths["save"])
	SaveManager.backup_path = str(_real_paths["bak"])
	SaveManager.corrupt_path = str(_real_paths["corrupt"])
	SaveManager.data = _real_save
	SaveManager.changed.emit()
	GameState.is_test_mode = _real_test_mode


# ---------------------------------------------------------------- low-level helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _release_all() -> void:
	for a in ACTIONS:
		Input.action_release(a)


func _teleport(pos: Vector2) -> void:
	_release_all()
	_tank.velocity = Vector2.ZERO
	_tank.global_position = pos
	await _frames(2)


func _id_of(collider: Object) -> String:
	if collider == null:
		return ""
	if collider.has_meta("object_id"):
		return str(collider.get_meta("object_id"))
	return str(collider.get("name"))


func _cat_of(collider: Object) -> String:
	if collider != null and collider.has_meta("category"):
		return str(collider.get_meta("category"))
	return ""


func _overlap(pos: Vector2, radius: float) -> Array:
	var q := PhysicsShapeQueryParameters2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	q.shape = shape
	q.transform = Transform2D(0.0, pos)
	q.collision_mask = WORLD_MASK
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return _space.intersect_shape(q, 32)


func _fits(pos: Vector2, radius: float) -> bool:
	return _overlap(pos, radius).is_empty()


func _point_world(pos: Vector2) -> String:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = pos
	q.collision_mask = WORLD_MASK
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var res := _space.intersect_point(q, 8)
	if res.is_empty():
		return ""
	return _id_of(res[0].collider)


func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return _space.intersect_ray(q)


func _drive(actions: Array, n: int, r_pen: float = 17.0) -> Dictionary:
	## Presses actions for n physics frames while sampling the real tank position every frame.
	_release_all()
	for a in actions:
		Input.action_press(a)
	var positions: Array[Vector2] = []
	var penetrated := false
	var contact_ids := {}
	for i in n:
		await get_tree().physics_frame
		var p := _tank.global_position
		positions.append(p)
		var hits := _overlap(p, r_pen)
		if not hits.is_empty():
			penetrated = true
			for h in hits:
				contact_ids[_id_of(h.collider)] = true
	_release_all()
	return {"positions": positions, "penetrated": penetrated, "contacts": contact_ids.keys()}


func _settle(n: int = 28) -> void:
	_release_all()
	await _frames(n)


func _leg(start: Vector2, actions: Array, n: int, settle: int = 28) -> Dictionary:
	## Teleport to rest at start, drive n frames, release, wait until the tank is at rest.
	await _teleport(start)
	var d: Dictionary = await _drive(actions, n)
	await _settle(settle)
	d["end"] = _tank.global_position
	return d


func _ground_px(pos: Vector2) -> Color:
	var x := clampi(int(floor(pos.x)), 0, _ground_img.get_width() - 1)
	var y := clampi(int(floor(pos.y)), 0, _ground_img.get_height() - 1)
	return _ground_img.get_pixel(x, y)


func _is_grass(c: Color) -> bool:
	return c.g > c.r and c.g > c.b * 1.5 and c.g > 0.23


func _is_road_paint(c: Color) -> bool:
	return c.r > c.g and c.g > c.b and c.r > 0.45


func _on_road(pos: Vector2, road_id: String, margin: float = 0.0) -> bool:
	for r in _map.get_road_paths():
		if str(r["id"]) != road_id:
			continue
		var pts: PackedVector2Array = r["points"]
		var half_w: float = float(r["half_width"])
		var best := 1e9
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var ab := b - a
			var t := clampf((pos - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
			best = minf(best, pos.distance_to(a + ab * t))
		if best <= half_w - margin:
			return true
	return false


func _poly_area(pts: PackedVector2Array) -> float:
	var a := 0.0
	var n := pts.size()
	for i in n:
		var p := pts[i]
		var q := pts[(i + 1) % n]
		a += p.x * q.y - q.x * p.y
	return absf(a) * 0.5


func _sprite_img(spr: Sprite2D) -> Image:
	var oid := str(spr.name)
	if not _sprite_imgs.has(oid):
		var im: Image = spr.texture.get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_sprite_imgs[oid] = im
	return _sprite_imgs[oid]


func _sprite_alpha(oid: String, world: Vector2) -> int:
	var spr: Sprite2D = _sprites[oid]
	var im := _sprite_img(spr)
	var lx := int(floor(world.x - spr.position.x))
	var ly := int(floor(world.y - spr.position.y))
	if lx < 0 or ly < 0 or lx >= im.get_width() or ly >= im.get_height():
		return 0
	return im.get_pixel(lx, ly).a8


func _box_of(oid: String) -> Rect2:
	var spr: Sprite2D = _sprites[oid]
	return Rect2(spr.position, Vector2(spr.texture.get_size()))


func _shapes_of(body: Node) -> Array:
	var out: Array = []
	for c in body.get_children():
		if c is CollisionShape2D or c is CollisionPolygon2D:
			out.append(c)
	return out


func _rect_world_rect(cs: CollisionShape2D) -> Rect2:
	var sz: Vector2 = (cs.shape as RectangleShape2D).size
	var c := cs.global_position
	return Rect2(c - sz * 0.5, sz)


func _fmt(v: Vector2) -> String:
	return "(%.1f, %.1f)" % [v.x, v.y]


# ---------------------------------------------------------------- runner

func _run() -> void:
	_use_test_save()
	GameState.is_test_mode = true
	_layout = JSON.parse_string(FileAccess.get_file_as_string(EXP + "data/map01_layout.json"))

	_map = (load(MAP_SCENE) as PackedScene).instantiate() as Node2D
	add_child(_map)
	await _frames(4)
	_space = _map.get_world_2d().direct_space_state

	ground_setup()
	_tank = (load(TANK_SCENE) as PackedScene).instantiate() as PlayerTank
	_map.add_child(_tank)
	_tank.global_position = _map.call("get_spawn_position")
	await _frames(4)

	await _t_structure()
	await _t_collision_model()
	await _t_arch_openings()
	await _t_player_setup()
	await _t_drive_grass_open()
	await _t_drive_roads()
	await _t_pond()
	await _t_trees()
	await _t_rocks()
	await _t_walls_props_corridor()
	await _t_arch_live()
	await _t_boundary()

	# cleanup: free nodes, restore the player's real save untouched
	_release_all()
	_tank.queue_free()
	_map.queue_free()
	await _frames(3)
	_restore_save()

	print("")
	print("MAP01_TESTS PASSED: %d FAILED: %d" % [passed, failed])
	if failed > 0:
		for f in failures:
			print("  FAILED -> " + f)
	get_tree().quit(0 if failed == 0 else 1)


func ground_setup() -> void:
	var gl := _map.get_node("Ground/GroundLayer") as Sprite2D
	_ground_img = gl.texture.get_image()
	if _ground_img.is_compressed():
		_ground_img.decompress()
	for o in _layout.get("objects", []):
		_layout_by_id[str(o["id"])] = o


# ---------------------------------------------------------------- analytic geometry reference
# Independent of the live physics space: distances computed from data/map01_layout.json
# (the same polygons/circles build_scene.gd turned into CollisionPolygon2D / CircleShape2D).

func _pt_seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-12:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _in_poly(p: Vector2, poly: Array) -> bool:
	var inside := false
	var n := poly.size()
	var j := n - 1
	for i in n:
		var a := Vector2(float(poly[i][0]), float(poly[i][1]))
		var b := Vector2(float(poly[j][0]), float(poly[j][1]))
		if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = i
	return inside


func _clr(oid: String, pos: Vector2) -> float:
	## Analytic distance from pos to the object's collision geometry (0 if inside).
	var o: Dictionary = _layout_by_id[oid]
	var c: Dictionary = o["collision"]
	if str(c["type"]) == "circle":
		var cc := Vector2(float(c["center"][0]), float(c["center"][1]))
		return maxf(0.0, pos.distance_to(cc) - float(c["radius"]))
	var best := 1e9
	for poly in c["polygons"]:
		if _in_poly(pos, poly):
			return 0.0
		var n: int = poly.size()
		for i in n:
			var a := Vector2(float(poly[i][0]), float(poly[i][1]))
			var b := Vector2(float(poly[(i + 1) % n][0]), float(poly[(i + 1) % n][1]))
			best = minf(best, _pt_seg_dist(pos, a, b))
	return best


func _clr_all(pos: Vector2) -> float:
	var best := 1e9
	for oid in _layout_by_id:
		best = minf(best, _clr(oid, pos))
	return best


func _row_free_spans(y: float, x0: float, x1: float, step: float = 0.25, r: float = 18.0) -> Array:
	## Contiguous x-spans at row y where a circle of radius r is free of all world bodies (live physics).
	## A run of grid points is reported as [first, last]; its coverage counts as (last-first)+step.
	var spans: Array = []
	var start := INF
	var prev := -INF
	var x := x0
	while x <= x1 + 1e-6:
		if _fits(Vector2(x, y), r):
			if start == INF:
				start = x
			prev = x
		elif start != INF:
			spans.append([start, prev])
			start = INF
		x += step
	if start != INF:
		spans.append([start, prev])
	return spans


# ---------------------------------------------------------------- 1. structure

func _t_structure() -> void:
	begin("structure")
	check(_map != null and _map.name == "Map01OpenGrassland", "map scene instantiated with root name Map01OpenGrassland")
	check(_map.has_method("set_collision_debug") and _map.has_method("get_spawn_position") and _map.has_method("get_road_paths"), "map root exposes set_collision_debug/get_spawn_position/get_road_paths")

	# containers sit in map01_<cat>, their sprites in map01_sprite_<cat>, bodies in map01_collision_body
	var expected_groups := {
		"map01_ground": 1, "map01_roads": 1, "map01_water": 1, "map01_trees": 1,
		"map01_rocks": 1, "map01_walls": 1, "map01_props": 1, "map01_collision": 1,
		"map01_player_spawn": 1, "map01_collision_body": 79,
		"map01_sprite_water": 1, "map01_sprite_trees": 36, "map01_sprite_rocks": 18,
		"map01_sprite_walls": 8, "map01_sprite_props": 15,
	}
	for g in expected_groups:
		var n := get_tree().get_nodes_in_group(g).size()
		check(n == int(expected_groups[g]), "group %s has %d nodes (found %d)" % [g, int(expected_groups[g]), n])
	var expected_sprites := {"water": 1, "trees": 36, "rocks": 18, "walls": 8, "props": 15}

	for node_path in ["Ground", "Ground/GroundLayer", "Roads", "Water", "Trees", "Rocks", "Walls", "Props", "Collision", "PlayerSpawn", "DebugOverlay"]:
		check(_map.has_node(node_path), "node exists: " + node_path)

	var gl := _map.get_node("Ground/GroundLayer") as Sprite2D
	check(gl.texture != null and gl.texture.get_width() == 1672 and gl.texture.get_height() == 941, "ground layer texture is 1672x941")
	check(not gl.centered and gl.position == Vector2.ZERO, "ground layer is un-centered at origin (source pixel coordinates)")
	measure("ground layer %dx%d" % [gl.texture.get_width(), gl.texture.get_height()])

	# collect sprites from the 5 category containers
	for cat in CAT_NODE:
		var cont := _map.get_node(CAT_NODE[cat])
		for c in cont.get_children():
			if c is Sprite2D:
				_sprites[str(c.name)] = c
				_sprite_cat[str(c.name)] = cat
	check(_sprites.size() == 78, "78 category sprites exist (found %d)" % _sprites.size())
	for cat in CAT_NODE:
		var n := 0
		for k in _sprite_cat:
			if _sprite_cat[k] == cat:
				n += 1
		check(n == int(expected_sprites[cat]), "%s sprites = %d (found %d)" % [cat, int(expected_sprites[cat]), n])

	# every sprite keeps source size, is un-centered, and lies inside the 1672x941 source frame
	var bad_bounds: Array[String] = []
	var bad_centered: Array[String] = []
	var total_area := 0.0
	for oid in _sprites:
		var spr: Sprite2D = _sprites[oid]
		var box := _box_of(oid)
		if spr.centered:
			bad_centered.append(oid)
		if box.position.x < -0.01 or box.position.y < -0.01 or box.end.x > GROUND_W + 0.01 or box.end.y > GROUND_H + 0.01:
			bad_bounds.append(oid)
		total_area += box.size.x * box.size.y
	check(bad_centered.is_empty(), "all 78 sprites are top-left anchored (centered=false); offenders=%s" % str(bad_centered))
	check(bad_bounds.is_empty(), "all 78 sprite rects lie inside the 1672x941 source frame; offenders=%s" % str(bad_bounds))
	measure("sprite rects inside source frame: %d/78" % (_sprites.size() - bad_bounds.size()))

	# layout QA figures from the build (recomposition fidelity)
	var qa: Dictionary = _layout.get("qa", {})
	check(is_equal_approx(float(qa.get("recomposition_max_abs_diff", 1.0)), 0.0), "build QA: recomposition max abs diff == 0.0")
	check(is_equal_approx(float(qa.get("recomposition_mean_abs_diff", 1.0)), 0.0), "build QA: recomposition mean abs diff == 0.0")
	var hole := float(qa.get("ground_hole_fraction", 1.0))
	check(hole > 0.05 and hole < 0.35, "ground hole fraction in sane range (%.3f)" % hole)
	measure("recomposition max diff=%.6f mean diff=%.6f; ground hole fraction=%.3f" % [float(qa.get("recomposition_max_abs_diff", -1.0)), float(qa.get("recomposition_mean_abs_diff", -1.0)), hole])

	# roads layer
	var roads: Array = _map.call("get_road_paths")
	check(roads.size() == 4, "4 road reference paths (found %d)" % roads.size())
	var ids: Array[String] = []
	for r in roads:
		ids.append(str(r["id"]))
	ids.sort()
	check(ids == ["main_horizontal", "north_east_entry", "north_west_entry", "south_west_branch"], "road ids match the 4 painted tracks; got %s" % str(ids))
	for r in roads:
		var pts: PackedVector2Array = r["points"]
		var hw := float(r["half_width"])
		check(pts.size() >= 16 and pts[0].distance_to(pts[pts.size() - 1]) > 200.0, "road %s is a long polyline (%d pts, half_width=%.0f)" % [str(r["id"]), pts.size(), hw])
		check(hw >= 34.0 and hw <= 40.0, "road %s half_width %.0f within 34..40" % [str(r["id"]), hw])

	check(Vector2(_map.call("get_spawn_position")).is_equal_approx(Vector2(700, 600)), "PlayerSpawn is at (700, 600)")
	check((_map.get_node("PlayerSpawn") as Marker2D).position.is_equal_approx(Vector2(700, 600)), "PlayerSpawn marker position == (700, 600)")

	# debug overlay toggle (visual only, must not change collisions)
	var ov := _map.get_node("DebugOverlay") as CanvasItem
	check(not ov.visible and not bool(_map.call("is_collision_debug_visible")), "DebugOverlay hidden by default")
	_map.call("set_collision_debug", true)
	check(ov.visible and bool(_map.call("is_collision_debug_visible")), "set_collision_debug(true) shows overlay")
	_map.call("set_collision_debug", false)
	check(not ov.visible and not bool(_map.call("is_collision_debug_visible")), "set_collision_debug(false) hides overlay")


# ---------------------------------------------------------------- 2. collision model (data vs built physics)

func _t_collision_model() -> void:
	begin("collision_model")
	var bodies := get_tree().get_nodes_in_group("map01_collision_body")
	check(bodies.size() == 79, "79 world collision bodies (found %d)" % bodies.size())
	var cats := {"water": 0, "trees": 0, "rocks": 0, "walls": 0, "props": 0}
	var layer_bad := 0
	var meta_bad := 0
	var tree_circle_bad := 0
	var tree_radius_min := 99.0
	var tree_radius_max := 0.0
	var tree_radius_over_quarter := 0
	var poly_mode_bad := 0
	var poly_outside := 0
	var water_outside_box := 0
	var unexpected_shapes := 0
	var area_max_all := 0.0
	var frac_by_cat := {"water": [], "rocks": [], "walls": [], "props": []}
	var boundary_body: StaticBody2D = null
	var tree_bodies: Array = []

	for b in bodies:
		if not (b is StaticBody2D):
			unexpected_shapes += 1
			continue
		var sb := b as StaticBody2D
		if sb.collision_layer != WORLD_MASK or sb.collision_mask != 0:
			layer_bad += 1
		if not sb.has_meta("object_id") or not sb.has_meta("category"):
			meta_bad += 1
			continue
		var oid := str(sb.get_meta("object_id"))
		var cat := str(sb.get_meta("category"))
		if cat == "boundary":
			boundary_body = sb
			continue
		if not _sprites.has(oid) or str(_sprite_cat.get(oid, "")) != cat:
			meta_bad += 1
			continue
		_bodies[oid] = sb
		cats[cat] = int(cats[cat]) + 1
		var box := _box_of(oid)
		var box_area := box.size.x * box.size.y
		var col_area := 0.0
		var shapes := _shapes_of(sb)
		if cat == "trees":
			tree_bodies.append(sb)
			var circles := 0
			var polys := 0
			for sh in shapes:
				if sh is CollisionShape2D and (sh as CollisionShape2D).shape is CircleShape2D:
					circles += 1
					var cs := sh as CollisionShape2D
					var r: float = (cs.shape as CircleShape2D).radius
					tree_radius_min = minf(tree_radius_min, r)
					tree_radius_max = maxf(tree_radius_max, r)
					if r > 0.25 * minf(box.size.x, box.size.y) + 0.001:
						tree_radius_over_quarter += 1
					col_area += PI * r * r
					if not box.grow(0.01).has_point(cs.position):
						poly_outside += 1
				elif sh is CollisionPolygon2D:
					polys += 1
				else:
					unexpected_shapes += 1
			if circles != 1 or polys != 0:
				tree_circle_bad += 1
		else:
			for sh in shapes:
				if sh is CollisionPolygon2D:
					var cp := sh as CollisionPolygon2D
					if cp.build_mode != CollisionPolygon2D.BUILD_SOLIDS:
						poly_mode_bad += 1
					if cp.polygon.size() < 3:
						poly_mode_bad += 1
					for p in cp.polygon:
						# The pond zone is intentionally larger than the water sprite: it also covers
						# the stone rim/banks (clipped to the zone box x 0..302, y 249..480). Every
						# other polygon must stay inside its own sprite rect.
						if cat == "water":
							if not Rect2(0, 249, 302, 480).grow(0.51).has_point(p):
								water_outside_box += 1
						elif not box.grow(0.01).has_point(p):
							poly_outside += 1
					col_area += _poly_area(cp.polygon)
				else:
					unexpected_shapes += 1
		var frac := col_area / box_area
		area_max_all = maxf(area_max_all, frac)
		if frac_by_cat.has(cat):
			frac_by_cat[cat].append(frac)

	check(cats == {"water": 1, "trees": 36, "rocks": 18, "walls": 8, "props": 15}, "collision body counts per category match sprites: %s" % str(cats))
	check(layer_bad == 0, "all world bodies on layer 1 with mask 0 (bad=%d)" % layer_bad)
	check(meta_bad == 0, "all 78 object bodies carry matching object_id/category metadata (bad=%d)" % meta_bad)
	check(unexpected_shapes == 0, "no unexpected shape types (bad=%d)" % unexpected_shapes)
	check(tree_circle_bad == 0, "all 36 trees use exactly one CircleShape2D and no polygon (bad=%d)" % tree_circle_bad)
	check(tree_radius_min >= 7.0 and tree_radius_max <= 15.5, "tree trunk radii %.1f..%.1f within 7..15.5" % [tree_radius_min, tree_radius_max])
	check(tree_radius_over_quarter == 0, "no tree circle radius exceeds 25%% of sprite box min side (bad=%d)" % tree_radius_over_quarter)
	check(poly_mode_bad == 0, "all CollisionPolygon2D use BUILD_SOLIDS with >=3 points (bad=%d)" % poly_mode_bad)
	check(poly_outside == 0, "all rock/wall/prop collision points lie inside their sprite rect (outside=%d)" % poly_outside)
	check(water_outside_box == 0, "pond_water zone polygon lies inside the designated zone box x 0..302, y 249..480 (outside=%d)" % water_outside_box)
	check(area_max_all <= AREA_FRAC_MAX_ALL, "collision area never exceeds 90%% of sprite box (max=%.3f)" % area_max_all)
	for cat in frac_by_cat:
		var arr: Array = frac_by_cat[cat]
		if arr.is_empty():
			check(false, "%s: no collision bodies found to measure" % cat)
			continue
		var lo: float = arr.min()
		var hi: float = arr.max()
		check(lo >= float(AREA_FRAC_MIN[cat]) and hi <= float(AREA_FRAC_MAX[cat]), "%s collision/box area %.3f..%.3f within %.2f..%.2f (no full-box collision around art/shadows)" % [cat, lo, hi, float(AREA_FRAC_MIN[cat]), float(AREA_FRAC_MAX[cat])])
		measure("%s area_frac=%.3f..%.3f (n=%d)" % [cat, lo, hi, arr.size()])
	measure("tree trunk radius=%.1f..%.1f; max collision/box area overall=%.3f" % [tree_radius_min, tree_radius_max, area_max_all])

	# boundary body
	check(boundary_body != null, "MapBoundary body exists")
	if boundary_body != null:
		check(boundary_body.collision_layer == WORLD_MASK and boundary_body.collision_mask == 0, "MapBoundary on layer 1 mask 0")
		check(str(boundary_body.get_meta("category")) == "boundary" and str(boundary_body.get_meta("object_id")) == "map_boundary", "MapBoundary metadata set")
		var shapes := _shapes_of(boundary_body)
		check(shapes.size() == 4, "MapBoundary has 4 rectangle walls (found %d)" % shapes.size())
		var rects: Array[Rect2] = []
		for sh in shapes:
			if sh is CollisionShape2D and (sh as CollisionShape2D).shape is RectangleShape2D:
				rects.append(_rect_world_rect(sh))
		check(rects.size() == 4, "all 4 boundary shapes are RectangleShape2D")
		var ok := rects.size() == 4
		if ok:
			# order in build_scene.gd: Left, Right, Top, Bottom
			var rl: Rect2 = rects[0]
			var rr: Rect2 = rects[1]
			var rt: Rect2 = rects[2]
			var rb: Rect2 = rects[3]
			ok = is_equal_approx(rl.position.x, -48.0) and is_equal_approx(rl.end.x, 0.0) and rl.position.y <= 0.0 and rl.end.y >= GROUND_H
			ok = ok and is_equal_approx(rr.position.x, GROUND_W) and is_equal_approx(rr.end.x, GROUND_W + 48.0) and rr.position.y <= 0.0 and rr.end.y >= GROUND_H
			ok = ok and is_equal_approx(rt.position.y, -48.0) and is_equal_approx(rt.end.y, 0.0) and rt.position.x <= 0.0 and rt.end.x >= GROUND_W
			ok = ok and is_equal_approx(rb.position.y, GROUND_H) and is_equal_approx(rb.end.y, GROUND_H + 48.0) and rb.position.x <= 0.0 and rb.end.x >= GROUND_W
		check(ok, "boundary walls sit exactly outside the 1672x941 frame (x=0/1672, y=0/941)")
		measure("boundary rects: %s" % str(rects))


# ---------------------------------------------------------------- 3. arch openings (grid BFS on real physics space)

func _arch_bfs(oid: String, r: float = 18.0, cell: float = 2.0) -> Dictionary:
	## Grid BFS inside the wall's sprite box. A cell is free when a circle of radius r
	## at its center reports no world-body overlap. BFS is seeded on the free cells of the
	## SOUTH (bottom) row and may only move through free cells inside the box.
	var rect := _box_of(oid)
	var cols := int(round(rect.size.x / cell))
	var rows := int(round(rect.size.y / cell))
	var total := cols * rows
	var free := PackedByteArray()
	free.resize(total)
	var free_total := 0
	for ry in rows:
		for rx in cols:
			var p := rect.position + Vector2((rx + 0.5) * cell, (ry + 0.5) * cell)
			if _fits(p, r):
				free[ry * cols + rx] = 1
				free_total += 1
	var visited := PackedByteArray()
	visited.resize(total)
	var queue: Array[int] = []
	var south_seeds := 0
	for rx in cols:
		var idx := (rows - 1) * cols + rx
		if free[idx] == 1:
			visited[idx] = 1
			queue.append(idx)
			south_seeds += 1
	var head := 0
	var reached := 0
	var reaches_north := false
	var min_wy := rect.end.y
	var max_wy := rect.position.y
	while head < queue.size():
		var idx := queue[head]
		head += 1
		reached += 1
		var rx := idx % cols
		var ry := int(floor(float(idx) / float(cols)))
		if ry == 0:
			reaches_north = true
		var wy := rect.position.y + (ry + 0.5) * cell
		min_wy = minf(min_wy, wy)
		max_wy = maxf(max_wy, wy)
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = rx + int(d[0])
			var ny: int = ry + int(d[1])
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var nidx := ny * cols + nx
			if free[nidx] == 1 and visited[nidx] == 0:
				visited[nidx] = 1
				queue.append(nidx)
	return {
		"rect": rect, "cols": cols, "rows": rows, "free_total": free_total,
		"south_seeds": south_seeds, "reached": reached, "reaches_north": reaches_north,
		"reached_min_y": min_wy, "reached_max_y": max_wy,
	}


func _t_arch_openings() -> void:
	begin("arch_openings")
	# W8 (bottom-right arch wall)
	var r8 := _arch_bfs("wall_arch_br_w8")
	var rect8: Rect2 = r8["rect"]
	measure("W8 box=%s grid=%dx%d cell=2px r=18 | free cells=%d | south seeds=%d | reachable from south=%d | reaches north=%s | reachable y=%.1f..%.1f" % [str(rect8), int(r8["cols"]), int(r8["rows"]), int(r8["free_total"]), int(r8["south_seeds"]), int(r8["reached"]), str(r8["reaches_north"]), float(r8["reached_min_y"]), float(r8["reached_max_y"])])
	check(not bool(r8["reaches_north"]), "W8 arch: no tank-width (r=18) path from the south edge to the north edge of the wall box")
	check(int(r8["south_seeds"]) >= 8 and int(r8["reached"]) >= 150, "W8 arch: a real bay is reachable from the south (seeds=%d, cells=%d)" % [int(r8["south_seeds"]), int(r8["reached"])])
	var bay_depth := rect8.end.y - float(r8["reached_min_y"])
	check(bay_depth >= 65.0, "W8 arch: bay extends >=65px into the wall for a tank-width circle (measured %.1fpx)" % bay_depth)
	check(_fits(Vector2(1460, 790), 18.0), "W8 arch: sample point inside the bay (1460, 790) fits the tank circle")
	check(_point_world(Vector2(1477, 688)) == "wall_arch_br_w8", "W8 arch: wall is solid right behind the bay tip at (1477, 688)")

	# W2 (top arch wall, between the two north entries)
	# Grid BFS at 2px found no route (free cells 337, reachable 295, y 215..239), but the 0.25px
	# row scan below shows why: the free corridor through the neck is a sub-pixel sliver that a
	# 2px grid can step over. Both facts are reported.
	var r2 := _arch_bfs("wall_arch_w2")
	var rect2: Rect2 = r2["rect"]
	measure("W2 box=%s grid=%dx%d cell=2px r=18 | free cells=%d | south seeds=%d | reachable from south=%d | reaches north=%s | reachable y=%.1f..%.1f (2px grid misses a sub-pixel neck sliver, see row scan)" % [str(rect2), int(r2["cols"]), int(r2["rows"]), int(r2["free_total"]), int(r2["south_seeds"]), int(r2["reached"]), str(r2["reaches_north"]), float(r2["reached_min_y"]), float(r2["reached_max_y"])])
	check(not bool(r2["reaches_north"]), "W2 arch: 2px grid BFS finds no tank-width path across the wall box")
	check(_point_world(Vector2(1030, 180)) == "wall_arch_w2", "W2 arch: solid masonry point (1030,180) belongs to wall_arch_w2")
	check(_point_world(Vector2(1150, 150)) == "wall_arch_w2", "W2 arch: solid masonry point (1150,150) belongs to wall_arch_w2")
	# (i) free-space extent: coarse 1px scan of the whole wall box, then a fine scan of the pocket top.
	# North of the pocket (y <= 176) the wall must be closed for a tank-width circle.
	var north_free := 0
	var min_free_y := 9999.0
	var yq := rect2.position.y
	while yq <= rect2.end.y:
		var xq := rect2.position.x
		while xq <= rect2.end.x:
			if _fits(Vector2(xq, yq), 18.0):
				min_free_y = minf(min_free_y, yq)
				if yq <= 176.0:
					north_free += 1
			xq += 1.0
		yq += 1.0
	check(north_free == 0, "W2 arch: no free r=18 position anywhere north of the pocket, y 122..176 (1px scan; free=%d)" % north_free)
	var top_free_y := 9999.0
	yq = 176.0
	while yq <= 184.0:
		var xq2 := 1040.0
		while xq2 <= 1090.0:
			if _fits(Vector2(xq2, yq), 18.0):
				top_free_y = minf(top_free_y, yq)
			xq2 += 0.25
		yq += 0.25
	check(top_free_y >= 177.5 and top_free_y <= 181.0, "W2 arch: northernmost tank-width free position is y=%.2f (pocket sealed above by the wall mass; coarse full-box min y=%.1f)" % [top_free_y, min_free_y])
	# (ii) free corridor profile per row, measured with the live physics space at 0.25px
	var neck_w := 1e9
	var neck_span := ""
	var neck_y := 0.0
	var widest_south := 0.0
	yq = 180.0
	while yq <= 240.0:
		var spans := _row_free_spans(yq, rect2.position.x, rect2.end.x, 0.25)
		var tot := 0.0
		var desc: Array[String] = []
		for s in spans:
			tot += (float(s[1]) - float(s[0])) + 0.25
			desc.append("%.2f..%.2f" % [float(s[0]), float(s[1])])
		if yq >= 198.0 and yq <= 222.0 and tot < neck_w:
			neck_w = tot
			neck_span = " / ".join(desc)
			neck_y = yq
		if yq >= 226.0 and tot > widest_south:
			widest_south = tot
		yq += 0.5
	check(neck_w >= 0.25 and neck_span != "", "W2 arch: a tank circle (r=18) does nominally fit through the neck, but only as a sub-pixel sliver")
	check(neck_w <= 2.0, "W2 arch: tightest free corridor in neck rows y 198..222 is only %.2fpx wide (row y=%.1f span %s) - a knife-edge opening barely equal to the 36px tank diameter" % [neck_w, neck_y, neck_span])
	check(widest_south > 40.0, "W2 arch: south approach is comfortable (free x-width %.1fpx at y>=226)" % widest_south)
	measure("W2 live-physics row scan (r=18, 0.25px grid): tightest neck width=%.2fpx at row y=%.1f (span %s); south width>=%.1fpx; free positions with y<=176: %d; northernmost free position y=%.2f" % [neck_w, neck_y, neck_span, widest_south, north_free, top_free_y])
	var prof: Array[String] = []
	for yp in [196.0, 200.0, 204.0, 206.0, 208.0, 210.0, 212.0, 214.0, 218.0, 222.0]:
		var sp := _row_free_spans(yp, 1040.0, 1090.0, 0.25)
		var dsc: Array[String] = []
		for s in sp:
			dsc.append("%.2f..%.2f" % [float(s[0]), float(s[1])])
		prof.append("y=%.0f:[%s]" % [yp, ", ".join(dsc)])
	measure("W2 neck profile (free r=18 x-spans on a 0.25px grid, live physics): " + " ".join(prof))


# ---------------------------------------------------------------- 4. player setup / isolation

func _t_player_setup() -> void:
	begin("player_setup")
	check(SaveManager.save_path == TEST_SAVE, "running on isolated test save (user://map01_test_save.json)")
	check(GameState.is_test_mode, "GameState.is_test_mode enabled for the run")
	check(_tank != null and _tank.is_in_group("player"), "real PlayerTank instance in group 'player'")
	check(_tank.collision_layer == 2, "player collision_layer == 2 (MASK_PLAYER)")
	check(_tank.collision_mask == 13, "player collision_mask == 13 (WORLD|ENEMY|DESTRUCTIBLE)")
	var cs := _tank.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var rad := -1.0
	if cs != null and cs.shape is CircleShape2D:
		rad = (cs.shape as CircleShape2D).radius
	check(is_equal_approx(rad, 18.0) and is_equal_approx(_tank.body_radius, 18.0), "player body circle radius == 18 (shape=%.2f, body_radius=%.2f)" % [rad, _tank.body_radius])
	var spawn := Vector2(_map.call("get_spawn_position"))
	check(_tank.global_position.distance_to(spawn) < 0.05, "tank placed at PlayerSpawn %s" % _fmt(spawn))
	check(_fits(spawn, 18.0), "spawn has a full tank-radius of free space")
	var c := _ground_px(spawn)
	check(_is_grass(c), "spawn ground pixel is green grass (rgb %.0f,%.0f,%.0f)" % [c.r * 255.0, c.g * 255.0, c.b * 255.0])
	check(_tank.input_enabled and not _tank.dead and absf(_tank.velocity.x) < 0.01 and absf(_tank.velocity.y) < 0.01, "tank ready, idle and input enabled")
	measure("spawn=(700,600) ground_px=(%.0f,%.0f,%.0f) grass=%s; radius=%.1f; layer=%d mask=%d" % [c.r * 255.0, c.g * 255.0, c.b * 255.0, str(_is_grass(c)), rad, _tank.collision_layer, _tank.collision_mask])


# ---------------------------------------------------------------- 5. grass / open area movement

func _t_drive_grass_open() -> void:
	begin("drive_grass_open")

	# (a) straight drive over green grass pixels
	var s := Vector2(680, 600)
	var d: Dictionary = await _leg(s, ["move_left"], 36)
	var end: Vector2 = d["end"]
	var dx := end.x - s.x
	var dy := absf(end.y - s.y)
	var pos: Array = d["positions"]
	var grass_ok := 0
	for p in pos:
		if _is_grass(_ground_px(p)):
			grass_ok += 1
	check(not bool(d["penetrated"]), "grass drive: no world collision penetrated (r=17 circle clear every frame)")
	check(dx < -75.0 and dx > -130.0 and dy < 2.0, "grass drive: moved straight left %.1fpx (expected ~-100, y drift %.2f)" % [dx, dy])
	check(grass_ok == pos.size(), "grass drive: ground texture is green grass at all %d sampled tank positions (%d green)" % [pos.size(), grass_ok])
	check(_fits(end, 18.0), "grass drive: resting position keeps a full 18px clearance")
	var ce := _ground_px(end)
	measure("grass leg (680,600)->%s dx=%.1f dy=%.2f; green samples %d/%d; end pixel rgb=(%.0f,%.0f,%.0f)" % [_fmt(end), dx, dy, grass_ok, pos.size(), ce.r * 255.0, ce.g * 255.0, ce.b * 255.0])

	# (b) closed square loop in the open area (spawn -> right -> down -> left -> up)
	await _teleport(Vector2(700, 600))
	var loop_ok := true
	var legs: Array = []
	var leg_actions := [["move_right"], ["move_down"], ["move_left"], ["move_up"]]
	var leg_dirs := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	for i in 4:
		var p0 := _tank.global_position
		var dd: Dictionary = await _drive(leg_actions[i], 30)
		await _settle(28)
		var p1 := _tank.global_position
		var delta := p1 - p0
		var along := delta.dot(leg_dirs[i])
		var cross := absf(delta.dot(Vector2(-leg_dirs[i].y, leg_dirs[i].x)))
		var all_clear := not bool(dd["penetrated"])
		for p in dd["positions"]:
			if not _fits(p, 18.0):
				all_clear = false
		legs.append("%s: %s->%s along=%.1f cross=%.2f clear18=%s" % [str(leg_actions[i][0]), _fmt(p0), _fmt(p1), along, cross, str(all_clear)])
		if along < 55.0 or cross > 2.0 or not all_clear:
			loop_ok = false
	check(loop_ok, "open-area square loop: 4 legs each advanced >=55px, cross drift <=2px, full 18px clearance throughout")
	var back := _tank.global_position.distance_to(Vector2(700, 600))
	check(back < 15.0, "open-area square loop: returned to within 15px of start (%.2fpx)" % back)
	for l in legs:
		measure("loop leg " + str(l))
	measure("loop closure distance=%.2fpx" % back)

	# (c) diagonal drive in the open area (input vector normalisation)
	var s3 := Vector2(700, 600)
	var d3: Dictionary = await _leg(s3, ["move_right", "move_up"], 28)
	var e3: Vector2 = d3["end"]
	var ddx := e3.x - s3.x
	var ddy := e3.y - s3.y
	check(not bool(d3["penetrated"]), "diagonal drive: no collision penetration")
	check(ddx > 40.0 and ddy < -40.0 and absf(ddx + ddy) < 3.0, "diagonal drive: moved diagonally (dx=%.1f, dy=%.1f, asymmetry=%.2f)" % [ddx, ddy, absf(ddx + ddy)])
	check(_fits(e3, 18.0), "diagonal drive: resting position clear for radius 18")
	measure("diagonal leg (700,600)->%s dx=%.1f dy=%.1f" % [_fmt(e3), ddx, ddy])


# ---------------------------------------------------------------- 6. roads

func _t_drive_roads() -> void:
	begin("drive_roads")
	# every road centerline is collision-free for the real tank circle (all 4 roads)
	var road_samples := 0
	var road_blocked := 0
	var edge_skipped := 0
	for r in _map.get_road_paths():
		var pts: PackedVector2Array = r["points"]
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var n := maxi(1, int(ceil(a.distance_to(b) / 3.0)))
			for k in n + 1:
				var p := a.lerp(b, float(k) / float(n))
				# road ends enter at the frame border; the invisible MapBoundary walls sit directly
				# outside the frame (x=0/1672, y=0/941), so samples within one tank radius of the
				# frame edge legitimately touch them and are reported separately.
				if p.x < 18.5 or p.x > GROUND_W - 18.5 or p.y < 18.5 or p.y > GROUND_H - 18.5:
					edge_skipped += 1
					continue
				road_samples += 1
				if not _fits(p, 18.0):
					road_blocked += 1
	check(road_blocked == 0, "all 4 road centerlines are free for a radius-18 circle at 3px sampling away from the frame border (%d samples, %d blocked)" % [road_samples, road_blocked])
	check(edge_skipped > 0, "border-zone road samples skipped and counted separately (%d)" % edge_skipped)
	measure("road centerline clearance: %d interior samples across 4 roads, %d blocked; %d samples within 18.5px of the frame skipped (MapBoundary sits just outside the frame edge)" % [road_samples, road_blocked, edge_skipped])

	# real tank drives on three roads (straight sections following the painted tracks)
	var legs := [
		{"id": "main_horizontal", "start": Vector2(560, 415), "actions": ["move_right"], "frames": 44, "label": "main horizontal east"},
		{"id": "north_west_entry", "start": Vector2(360, 132), "actions": ["move_down"], "frames": 36, "label": "NW entry south"},
		{"id": "north_east_entry", "start": Vector2(1288, 140), "actions": ["move_down"], "frames": 26, "label": "NE entry south"},
		{"id": "south_west_branch", "start": Vector2(300, 468), "actions": ["move_left", "move_down"], "frames": 20, "label": "SW branch diagonal"},
	]
	for leg in legs:
		var s: Vector2 = leg["start"]
		var d: Dictionary = await _leg(s, leg["actions"], int(leg["frames"]))
		var end: Vector2 = d["end"]
		var pos: Array = d["positions"]
		var on_road_all := true
		for p in pos:
			if not _on_road(p, str(leg["id"])):
				on_road_all = false
		var final_on_road := _on_road(end, str(leg["id"]))
		var paint_ok := 0
		for p in pos:
			if _is_road_paint(_ground_px(p)):
				paint_ok += 1
		var moved := s.distance_to(end)
		check(not bool(d["penetrated"]), "%s: no collision penetration" % str(leg["label"]))
		check(moved > 45.0, "%s: tank advanced %.1fpx" % [str(leg["label"]), moved])
		check(on_road_all and final_on_road, "%s: every driven position and resting point stays on road '%s' (within its painted half-width)" % [str(leg["label"]), str(leg["id"])])
		check(paint_ok == pos.size(), "%s: rebuilt ground shows road-paint color at all %d driven samples (dirt=%d, green=%d)" % [str(leg["label"]), pos.size(), paint_ok, pos.size() - paint_ok])
		measure("%s: %s -> %s moved=%.1fpx on_road_all=%s final_on_road=%s road_paint=%d/%d" % [str(leg["label"]), _fmt(s), _fmt(end), moved, str(on_road_all), str(final_on_road), paint_ok, pos.size()])


# ---------------------------------------------------------------- 7. pond

func _t_pond() -> void:
	begin("pond")
	# (a) flat south face at x=142: drive up from (142,530)
	var s := Vector2(142, 530)
	var hit := _ray(Vector2(142, 540), Vector2(142, 400))
	check(not hit.is_empty() and _id_of(hit.collider) == "pond_water", "pond south ray hits pond_water body")
	if not hit.is_empty():
		var expected: Vector2 = hit.position + Vector2(0, 18)
		var d: Dictionary = await _leg(s, ["move_up"], 80)
		var end: Vector2 = d["end"]
		var err := end.distance_to(expected)
		check(not bool(d["penetrated"]), "pond south: no penetration while driving into the pond zone")
		check(err <= 2.5, "pond south: stopped at %s, expected %s (wall %.1f + r 18), err=%.2fpx" % [_fmt(end), _fmt(expected), hit.position.y, err])
		check(_fits(end, 17.0), "pond south: resting body does not overlap the pond body")
		check(_point_world(end + Vector2(0, -20)) == "pond_water", "pond south: 20px ahead of rest position is inside the pond collision zone")
		var hits21 := _overlap(end, 21.0)
		var ids21: Array[String] = []
		for h in hits21:
			ids21.append(_id_of(h.collider))
		check(ids21.has("pond_water"), "pond south: resting position is within 21px of pond_water (pressed against the zone)")
		# keep pressing: it must stay put
		var before := _tank.global_position
		Input.action_press("move_up")
		await _frames(25)
		Input.action_release("move_up")
		await _settle(10)
		var drift := _tank.global_position.distance_to(before)
		check(drift < 1.0, "pond south: holding forward for 25 more frames moves <1px (drift=%.2f)" % drift)
		measure("pond south: start=%s ray_hit=%s expected=%s end=%s err=%.2fpx; hold drift=%.2fpx" % [_fmt(s), _fmt(hit.position), _fmt(expected), _fmt(end), err, drift])

	# (b) east side: drive left from (340,360) into the slanted rim, hold long enough to wedge
	var s2 := Vector2(340, 360)
	await _teleport(s2)
	var d2: Dictionary = await _drive(["move_left"], 105)
	var pos2: Array = d2["positions"]
	await _settle(24)
	var end2: Vector2 = _tank.global_position
	var min_x := 1e9
	var min_dist_interior := 1e9
	for p in pos2:
		min_x = minf(min_x, p.x)
		min_dist_interior = minf(min_dist_interior, p.distance_to(Vector2(150, 360)))
	min_dist_interior = minf(min_dist_interior, end2.distance_to(Vector2(150, 360)))
	var p80: Vector2 = pos2[79]
	var wedged_move := p80.distance_to(pos2[104])
	var hits21b := _overlap(end2, 21.0)
	var ids21b: Array[String] = []
	for h in hits21b:
		ids21b.append(_id_of(h.collider))
	check(not bool(d2["penetrated"]), "pond east: no world collision penetrated during 105 pressed frames")
	check(end2.x < s2.x - 10.0, "pond east: tank approached the rim (moved left %.1fpx)" % (s2.x - end2.x))
	check(min_x > 230.0 and min_dist_interior > 80.0, "pond east: tank never entered the pond (min x=%.1f, min dist to interior ref (150,360)=%.1f)" % [min_x, min_dist_interior])
	check(wedged_move < 2.0, "pond east: wedged during the last 25 pressed frames (moved %.2fpx)" % wedged_move)
	check(_fits(end2, 17.0), "pond east: resting body does not overlap any world body (r=17 clear)")
	check(ids21b.has("pond_water"), "pond east: resting position is pressed against pond_water zone (within 21px)")
	check(_point_world(end2) == "", "pond east: tank center is outside all solid bodies")
	measure("pond east: start=%s min_x=%.1f end=%s (moved %.1fpx) min_dist_interior=%.1f wedged_last25=%.2fpx overlap21=%s" % [_fmt(s2), min_x, _fmt(end2), s2.x - end2.x, min_dist_interior, wedged_move, str(ids21b)])

	# the zone really contains the pond interior
	check(_point_world(Vector2(150, 360)) == "pond_water", "pond interior point (150,360) belongs to pond_water collision body")
	var pond_body: StaticBody2D = _bodies["pond_water"]
	check(_shapes_of(pond_body).size() == 1, "pond_water body uses a single polygon shape")


# ---------------------------------------------------------------- 8. trees

func _t_trees() -> void:
	begin("trees")
	# (a) trunk blocks: tree_center_492 trunk at (492,543.5) r=11
	var s := Vector2(425, 543.5)
	var hit := _ray(s, Vector2(560, 543.5))
	check(not hit.is_empty() and _id_of(hit.collider) == "tree_center_492", "trunk ray hits tree_center_492 trunk")
	if not hit.is_empty():
		var expected: Vector2 = hit.position + Vector2(-18, 0)
		var d: Dictionary = await _leg(s, ["move_right"], 60)
		var end: Vector2 = d["end"]
		var err := end.distance_to(expected)
		check(not bool(d["penetrated"]), "trunk: no penetration while pressing into the trunk")
		check(err <= 2.5, "trunk: stopped at %s, expected %s (trunk surface %.1f + r 18), err=%.2fpx" % [_fmt(end), _fmt(expected), hit.position.x, err])
		check(_fits(end, 17.0), "trunk: resting body clear of all world bodies (r=17)")
		var hits21 := _overlap(end, 21.0)
		var ids21: Array[String] = []
		for h in hits21:
			ids21.append(_id_of(h.collider))
		check(ids21 == ["tree_center_492"], "trunk: resting position touches ONLY tree_center_492 (got %s)" % str(ids21))
		measure("trunk: start=%s ray_hit=%s expected=%s end=%s err=%.2fpx overlap21=%s" % [_fmt(s), _fmt(hit.position), _fmt(expected), _fmt(end), err, str(ids21)])

	# (b) canopy is NOT solid: tree_center_492 canopy spans x~446..515 at y=498 (alpha=255)
	var cs := Vector2(438, 498)
	var cd: Dictionary = await _leg(cs, ["move_right"], 34)
	var cend: Vector2 = cd["end"]
	var cpos: Array = cd["positions"]
	var in_canopy := 0
	for p in cpos:
		if _sprite_alpha("tree_center_492", p) > 200:
			in_canopy += 1
	var moved := cend.x - cs.x
	check(not bool(cd["penetrated"]), "canopy 1: tank drove through opaque canopy pixels without any collision")
	check(in_canopy >= 8, "canopy 1: tank center was on opaque (alpha>200) tree_center_492 pixels in %d frames" % in_canopy)
	check(moved > 70.0, "canopy 1: tank kept full speed through the canopy (moved %.1fpx)" % moved)
	check(_fits(cend, 18.0), "canopy 1: resting position has full 18px clearance")
	measure("canopy1: start=%s end=%s moved=%.1fpx; frames under opaque canopy=%d/%d" % [_fmt(cs), _fmt(cend), moved, in_canopy, cpos.size()])

	# (c) second canopy: tree_br_autumn (trunk at 1184,743.5 r=8; canopy band at y=654, x~1164..1206)
	var cs2 := Vector2(1140, 654)
	var cd2: Dictionary = await _leg(cs2, ["move_right"], 32)
	var cend2: Vector2 = cd2["end"]
	var cpos2: Array = cd2["positions"]
	var in_canopy2 := 0
	for p in cpos2:
		if _sprite_alpha("tree_br_autumn", p) > 200:
			in_canopy2 += 1
	check(not bool(cd2["penetrated"]), "canopy 2: tank drove through opaque canopy pixels of tree_br_autumn without collision")
	check(in_canopy2 >= 8 and (cend2.x - cs2.x) > 65.0, "canopy 2: crossed opaque canopy band (%d frames under canopy, moved %.1fpx)" % [in_canopy2, cend2.x - cs2.x])
	measure("canopy2: start=%s end=%s moved=%.1fpx; frames under opaque canopy=%d/%d" % [_fmt(cs2), _fmt(cend2), cend2.x - cs2.x, in_canopy2, cpos2.size()])

	# (d) all 36 trees: opaque canopy pixels far from the trunk are not covered by any tree collision circle
	var trees_probed := 0
	var probes := 0
	var conflicts: Array[String] = []
	var skipped: Array[String] = []
	for b in get_tree().get_nodes_in_group("map01_collision_body"):
		var sb := b as StaticBody2D
		if sb == null or str(sb.get_meta("category", "")) != "trees":
			continue
		var oid := str(sb.get_meta("object_id"))
		var spr: Sprite2D = _sprites[oid]
		var im := _sprite_img(spr)
		var trk: Vector3 = sb.get_meta("trunk")
		var tp := Vector2(trk.x, trk.y)
		var tr := trk.z
		var found := 0
		for ty in range(2, im.get_height() - 2, 4):
			for tx in range(2, im.get_width() - 2, 4):
				if im.get_pixel(tx, ty).a8 < 220:
					continue
				var w := spr.position + Vector2(tx + 0.5, ty + 0.5)
				if w.distance_to(tp) < tr + 26.0:
					continue
				var tree_hit := false
				for h in _overlap(w, 2.0):
					if _cat_of(h.collider) == "trees":
						tree_hit = true
				if tree_hit:
					conflicts.append("%s@(%.0f,%.0f)" % [oid, w.x, w.y])
				probes += 1
				found += 1
				if found >= 6:
					break
			if found >= 6:
				break
		if found > 0:
			trees_probed += 1
		else:
			skipped.append(oid)
	check(trees_probed >= 34, "canopy audit: probed opaque canopy pixels on %d of 36 trees (skipped: %s)" % [trees_probed, str(skipped)])
	check(conflicts.is_empty(), "canopy audit: no tree collision circle covers any probed canopy pixel (%d probes, %d conflicts: %s)" % [probes, conflicts.size(), str(conflicts.slice(0, 6))])
	measure("canopy audit: trees_probed=%d/36 probes=%d conflicts=%d skipped=%s" % [trees_probed, probes, conflicts.size(), str(skipped)])


# ---------------------------------------------------------------- 9. rocks

func _t_rocks() -> void:
	begin("rocks")
	# (a) boulder rocks_rm_boulder from the west.
	# A moving circle touches a slanted rock face before its centre ray reaches the wall:
	# analytic stop (circle r=18 vs layout polygon along y=282) = x 1366.80, while the centre
	# ray only reaches the face at x=1388.75. The live result is compared with the circle/polygon
	# analytic stop and the resting clearance, not with ray-18.
	var s := Vector2(1320, 282)
	var hit := _ray(s, Vector2(1520, 282))
	check(not hit.is_empty() and _id_of(hit.collider) == "rocks_rm_boulder", "boulder ray hits rocks_rm_boulder")
	if not hit.is_empty():
		var d: Dictionary = await _leg(s, ["move_right"], 55)
		var end: Vector2 = d["end"]
		var analytic_stop_x := 1366.80
		var clr_here := _clr("rocks_rm_boulder", end)
		var clr_world := _clr_all(end)
		check(not bool(d["penetrated"]), "boulder: no penetration while pressing into the rock")
		check(absf(end.x - analytic_stop_x) <= 1.2, "boulder: stopped at x=%.1f vs analytic circle/polygon contact stop x=%.2f (diff %.2fpx); centre ray hit x=%.1f" % [end.x, analytic_stop_x, absf(end.x - analytic_stop_x), hit.position.x])
		check(absf(end.y - 282.0) <= 3.0, "boulder: lateral slide along the slanted face %.2fpx (y 282 -> %.2f)" % [absf(end.y - 282.0), end.y])
		check(clr_here >= 17.9 and clr_here <= 18.6, "boulder: resting circle sits at analytic clearance %.2fpx from the rock (contact=18.0)" % clr_here)
		check(absf(clr_world - clr_here) < 0.01, "boulder: no other world body is nearer than the boulder (world min clearance %.2f)" % clr_world)
		check(_fits(end, 17.0), "boulder: resting body clear of world bodies (r=17)")
		var h21: Array = _overlap(end, 21.0)
		var ids21: Array[String] = []
		for h in h21:
			var hid := _id_of(h.collider)
			if not ids21.has(hid):
				ids21.append(hid)
		check(ids21 == ["rocks_rm_boulder"], "boulder: resting position touches only rocks_rm_boulder (%d shape hits, unique bodies=%s)" % [h21.size(), str(ids21)])
		measure("boulder: start=%s ray_hit=%s analytic_circle_stop=(%.2f,282.0) end=%s clr=%.3f world_clr=%.3f slide=%.2fpx overlap21=%s" % [_fmt(s), _fmt(hit.position), analytic_stop_x, _fmt(end), clr_here, clr_world, absf(end.y - 282.0), str(ids21)])

	# (b) silhouette: transparent sprite-box corners of the boulder are not covered by the boulder collision.
	# One corner happens to sit inside a neighbouring prop's (barrel_rm_red) collision zone, so the
	# check is against the boulder's own collision and the occupying body is reported.
	var corners := [Vector2(1376, 241), Vector2(1458, 242), Vector2(1378, 322), Vector2(1456, 322)]
	var corners_ok := true
	var corner_report: Array[String] = []
	for c in corners:
		var al := _sprite_alpha("rocks_rm_boulder", c)
		var cb := _clr("rocks_rm_boulder", c)
		var pw := _point_world(c)
		corner_report.append("%s alpha=%d boulder_clr=%.2f body='%s'" % [_fmt(c), al, cb, pw])
		if al != 0 or cb < 1.0 or pw == "rocks_rm_boulder":
			corners_ok = false
	check(corners_ok, "boulder: all 4 transparent sprite-box corners (alpha=0) lie outside the boulder collision polygon: %s" % str(corner_report))

	# (c) central rock pile from the west
	var s2 := Vector2(860, 560)
	var hit2 := _ray(s2, Vector2(1020, 560))
	check(not hit2.is_empty() and _id_of(hit2.collider) == "rocks_central", "central rocks ray hits rocks_central")
	if not hit2.is_empty():
		var d2: Dictionary = await _leg(s2, ["move_right"], 55)
		var end2: Vector2 = d2["end"]
		var analytic_stop_x2 := 921.75
		var clr2 := _clr("rocks_central", end2)
		var clr2_world := _clr_all(end2)
		check(not bool(d2["penetrated"]), "central rocks: no penetration while pressing into the rock pile")
		check(absf(end2.x - analytic_stop_x2) <= 1.2, "central rocks: stopped at x=%.1f vs analytic circle/polygon contact stop x=%.2f (diff %.2fpx); centre ray hit x=%.1f" % [end2.x, analytic_stop_x2, absf(end2.x - analytic_stop_x2), hit2.position.x])
		check(absf(end2.y - 560.0) <= 3.0, "central rocks: lateral drift %.2fpx (y 560 -> %.2f)" % [absf(end2.y - 560.0), end2.y])
		check(clr2 >= 17.9 and clr2 <= 18.6, "central rocks: resting circle sits at analytic clearance %.2fpx (contact=18.0)" % clr2)
		check(absf(clr2_world - clr2) < 0.01, "central rocks: no other world body is nearer (world min clearance %.2f)" % clr2_world)
		check(_fits(end2, 17.0), "central rocks: resting body clear of world bodies (r=17)")
		measure("central rocks: start=%s ray_hit=%s analytic_circle_stop=(%.2f,560.0) end=%s clr=%.3f world_clr=%.3f drift=%.2fpx" % [_fmt(s2), _fmt(hit2.position), analytic_stop_x2, _fmt(end2), clr2, clr2_world, absf(end2.y - 560.0)])


# ---------------------------------------------------------------- 10. walls / props / narrow corridor

func _check_flat_face_stop(label: String, start: Vector2, actions: Array, frames: int, ray_to: Vector2, approach_dir: Vector2, expect_id: String, tol_along: float = 2.5, tol_cross: float = 2.0) -> void:
	## Drives the real tank into a target body along approach_dir and compares its resting
	## position with (ray hit on the target) + 18px along approach_dir.
	var hit := _ray(start, ray_to)
	check(not hit.is_empty() and _id_of(hit.collider) == expect_id, "%s: ray hits %s (got '%s')" % [label, expect_id, _id_of(hit.collider) if not hit.is_empty() else "nothing"])
	if hit.is_empty():
		return
	# the circle centre stops one radius BEFORE the face along the motion direction
	var expected: Vector2 = hit.position - approach_dir * 18.0
	var d: Dictionary = await _leg(start, actions, frames)
	var end: Vector2 = d["end"]
	var perp := Vector2(-approach_dir.y, approach_dir.x)
	var along := absf((end - expected).dot(approach_dir))
	var cross := absf((end - expected).dot(perp))
	check(not bool(d["penetrated"]), "%s: no penetration while pressing into the obstacle" % label)
	check(along <= tol_along, "%s: along-motion stop error %.2fpx (end %s, expected %s, ray hit %s)" % [label, along, _fmt(end), _fmt(expected), _fmt(hit.position)])
	check(cross <= tol_cross, "%s: lateral drift %.2fpx (end %s)" % [label, cross, _fmt(end)])
	check(_fits(end, 17.0), "%s: resting body clear of all world bodies (r=17)" % label)
	var ids21: Array[String] = []
	var hits21 := _overlap(end, 21.0)
	for h in hits21:
		var hid := _id_of(h.collider)
		if not ids21.has(hid):
			ids21.append(hid)
	check(ids21.has(expect_id) and ids21.size() == 1, "%s: resting position touches only %s (%d shape hits, unique bodies=%s)" % [label, expect_id, hits21.size(), str(ids21)])
	# forward probe ray from the resting position must hit the same body within 25px
	var fwd := _ray(end, end + approach_dir * 45.0)
	var fwd_ok := not fwd.is_empty() and _id_of(fwd.collider) == expect_id and end.distance_to(fwd.position) <= 25.0
	check(fwd_ok, "%s: forward 45px probe from rest hits %s within 25px" % [label, expect_id])
	measure("%s: start=%s ray_hit=%s expected=%s end=%s along_err=%.2f cross=%.2f overlap21=%s" % [label, _fmt(start), _fmt(hit.position), _fmt(expected), _fmt(end), along, cross, str(ids21)])


func _t_walls_props_corridor() -> void:
	begin("walls_props_corridor")
	# walls: two real collisions on flat vertical stone faces of wall_w1_450 (opposite sides)
	await _check_flat_face_stop("wall_w1 east face", Vector2(640, 267), ["move_left"], 55, Vector2(430, 267), Vector2(-1, 0), "wall_w1_450")
	await _check_flat_face_stop("wall_w1 west face", Vector2(370, 325), ["move_right"], 55, Vector2(520, 325), Vector2(1, 0), "wall_w1_450")

	# props: barrel_center_red and crate_rm
	await _check_flat_face_stop("barrel_center_red", Vector2(1010, 324), ["move_right"], 55, Vector2(1150, 324), Vector2(1, 0), "barrel_center_red")
	await _check_flat_face_stop("crate_rm", Vector2(1560, 295), ["move_left"], 55, Vector2(1380, 295), Vector2(-1, 0), "crate_rm")

	# crate_rm: transparent margin inside its sprite box has no collision (crate body only)
	var margin_pts := [Vector2(1451.5, 281.5), Vector2(1485.5, 325.5)]
	var margin_ok := true
	var mrep: Array[String] = []
	for p in margin_pts:
		var al := _sprite_alpha("crate_rm", p)
		var pw := _point_world(p)
		mrep.append("%s alpha=%d body='%s'" % [_fmt(p), al, pw])
		if al != 0 or pw != "":
			margin_ok = false
	check(margin_ok, "crate_rm: transparent box-margin points have alpha=0 and no collision: %s" % str(mrep))

	# narrow corridor between tree_center_492 trunk and wall_pillar_c: x~533, tight window y~525..556
	var cs := Vector2(533, 498)
	await _teleport(cs)
	var cd: Dictionary = await _drive(["move_down"], 44)
	var cpos: Array = cd["positions"]
	await _settle(28)
	var cend: Vector2 = _tank.global_position
	var clear18_all := true
	for p in cpos:
		if not _fits(p, 18.0):
			clear18_all = false
	check(not bool(cd["penetrated"]) and clear18_all, "corridor: full 18px circle clearance at every driven frame (no contact, no snagging)")
	check(cend.y > 590.0, "corridor: crossed the narrow window completely (end y=%.1f, started 498)" % cend.y)
	check(absf(cend.x - cs.x) < 1.5, "corridor: no lateral push while passing (end x=%.2f vs 533.0)" % cend.x)
	check(cend.y - cs.y > 95.0, "corridor: advance %.1fpx" % (cend.y - cs.y))
	# measured free-centre width of the tight row for a real 18px tank circle
	var y_probe := 543.5
	var xs: Array[float] = []
	var x := 500.0
	while x <= 565.0:
		if _fits(Vector2(x, y_probe), 18.0):
			xs.append(x)
		x += 0.5
	var width := 0.0
	var span := ""
	if xs.size() >= 2:
		width = xs[xs.size() - 1] - xs[0]
		span = "%.1f..%.1f" % [xs[0], xs[xs.size() - 1]]
	check(width >= 15.0 and xs.has(533.0), "corridor: free-centre width at y=543.5 for radius 18 is %.1fpx (span %s, includes x=533)" % [width, span])
	measure("corridor: start=%s end=%s clear18_all=%s | tight-row free centre span=%s width=%.1fpx (tank diameter 36px, corridor centre-span needs >0)" % [_fmt(cs), _fmt(cend), str(clear18_all), span, width])


# ---------------------------------------------------------------- 11. live arch attempts

func _t_arch_live() -> void:
	begin("arch_live")
	# W8: drive up from the south into the bay at x=1477; must enter but never cross
	var s := Vector2(1477, 840)
	var box8 := _box_of("wall_arch_br_w8")
	await _teleport(s)
	var d: Dictionary = await _drive(["move_up"], 90)
	var pos: Array = d["positions"]
	await _settle(28)
	var end: Vector2 = _tank.global_position
	var min_y := 1e9
	for p in pos:
		min_y = minf(min_y, p.y)
	min_y = minf(min_y, end.y)
	check(not bool(d["penetrated"]), "W8 bay: no penetration during 90-frame upward drive")
	check(min_y > 700.0, "W8 bay: tank never crossed the arch wall (min center y=%.1f, wall box top y=%.1f, box bottom y=%.1f)" % [min_y, box8.position.y, box8.end.y])
	check(end.y < box8.end.y - 42.0, "W8 bay: tank entered the bay at least 42px from its mouth (end y=%.1f, mouth y=%.1f)" % [end.y, box8.end.y])
	check(end.x > 1430.0 and end.x < 1510.0, "W8 bay: tank stayed inside the bay opening (end x=%.1f)" % end.x)
	check(_fits(end, 17.0), "W8 bay: resting body does not overlap the wall (r=17)")
	# The forward probe from a circle resting on a slanted face is longer than one radius
	# (it measures centre->wall along the axis, not circle->wall distance), so contact is
	# verified with the analytic clearance and the probe only confirms the body identity.
	var fwd := _ray(end, end + Vector2(0, -50))
	var fwd_id := _id_of(fwd.collider) if not fwd.is_empty() else ""
	check(fwd_id == "wall_arch_br_w8", "W8 bay: forward probe upward from rest hits wall_arch_br_w8 (got '%s' at %s)" % [fwd_id, _fmt(fwd.position) if not fwd.is_empty() else "none"])
	var clr8 := _clr("wall_arch_br_w8", end)
	var clr8_world := _clr_all(end)
	check(clr8 >= 17.9 and clr8 <= 18.6, "W8 bay: resting circle is wedged against the bay wall at analytic clearance %.2fpx (contact=18.0)" % clr8)
	check(absf(clr8_world - clr8) < 0.01, "W8 bay: no other world body is nearer (world min clearance %.2f)" % clr8_world)
	measure("W8 live: start=%s min_y=%.1f end=%s entered %.1fpx into box (mouth y=%.1f); ray_dist_up=%.1fpx; clr=%.3f" % [_fmt(s), min_y, _fmt(end), box8.end.y - end.y, box8.end.y, (end.distance_to(fwd.position) if not fwd.is_empty() else -1.0), clr8])

	# W2: aligned at the painted opening centre x=1065 from the south.
	# Measured geometry (arch_openings): the neck is a sub-pixel sliver for r=18 around x=1065.0,
	# so the live outcome is recorded exactly as observed.
	var s2 := Vector2(1065, 252)
	await _teleport(s2)
	var d2: Dictionary = await _drive(["move_up"], 90)
	var pos2: Array = d2["positions"]
	await _settle(28)
	var end2: Vector2 = _tank.global_position
	var min_y2 := 1e9
	var passed_neck := false
	for p in pos2:
		min_y2 = minf(min_y2, p.y)
		if p.y < 208.0:
			passed_neck = true
	min_y2 = minf(min_y2, end2.y)
	check(not bool(d2["penetrated"]), "W2 aligned: no penetration during 90-frame upward drive")
	check(min_y2 > 170.0, "W2 aligned: tank never crossed the pocket's closed north end (min center y=%.1f; pocket closes for r=18 above y~179.5)" % min_y2)
	check(_fits(end2, 17.0), "W2 aligned: resting body does not overlap the wall (r=17)")
	var fwd2 := _ray(end2, end2 + Vector2(0, -60))
	var fwd2_id := _id_of(fwd2.collider) if not fwd2.is_empty() else ""
	check(fwd2_id == "wall_arch_w2", "W2 aligned: forward probe upward from rest hits wall_arch_w2 (got '%s' at %s)" % [fwd2_id, _fmt(fwd2.position) if not fwd2.is_empty() else "none"])
	var squeezed := end2.y < 208.0
	var clr_w2 := _clr("wall_arch_w2", end2)
	check(absf(clr_w2 - 18.0) <= 0.9, "W2 aligned: resting circle sits against wall_arch_w2 at analytic clearance %.2fpx (contact 18.0 +-0.9)" % clr_w2)
	measure("W2 aligned live: start=%s end=%s min_y=%.1f passed_neck=%s -> %s; fwd_hit=%s; clr=%.3f" % [_fmt(s2), _fmt(end2), min_y2, str(passed_neck), ("INSIDE the dead-end pocket" if squeezed else "stopped south of/at the neck"), (_fmt(fwd2.position) if not fwd2.is_empty() else "none"), clr_w2])

	# can it get back out? reverse straight down from wherever it came to rest
	await _teleport(end2)
	var d3: Dictionary = await _drive(["move_down"], 100)
	await _settle(28)
	var end3: Vector2 = _tank.global_position
	check(not bool(d3["penetrated"]), "W2 reverse: no penetration while driving back down 100 frames")
	check(end3.y > 240.0, "W2 reverse: tank returned south of the wall (end=%s; rested at y=%.1f before reversing)" % [_fmt(end3), end2.y])
	measure("W2 reverse live: %s -> %s (moved %.1fpx) exited=%s" % [_fmt(end2), _fmt(end3), end2.distance_to(end3), str(end3.y > 240.0)])

	# misaligned start (opening centre + 8px east): does the funnel guide it in anyway?
	var s4 := Vector2(1073, 252)
	await _teleport(s4)
	var d4: Dictionary = await _drive(["move_up"], 90)
	var pos4: Array = d4["positions"]
	await _settle(28)
	var end4: Vector2 = _tank.global_position
	var min_y4 := 1e9
	for p in pos4:
		min_y4 = minf(min_y4, p.y)
	min_y4 = minf(min_y4, end4.y)
	check(not bool(d4["penetrated"]), "W2 misaligned: no penetration during 90-frame upward drive")
	check(min_y4 > 170.0, "W2 misaligned: tank never crossed the pocket's closed north end (min center y=%.1f)" % min_y4)
	check(_fits(end4, 17.0), "W2 misaligned: resting body does not overlap the wall (r=17)")
	measure("W2 misaligned live (+8px east start): start=%s end=%s min_y=%.1f -> %s" % [_fmt(s4), _fmt(end4), min_y4, ("self-aligned and squeezed INTO the pocket" if end4.y < 208.0 else "stopped at the neck south side y=%.1f" % end4.y)])


# ---------------------------------------------------------------- 12. map boundary

func _t_boundary() -> void:
	begin("boundary")
	# (a) real drive into the right boundary at y=610 (open lane up to x=1672)
	var s := Vector2(1580, 610)
	var hit := _ray(Vector2(1600, 610), Vector2(1760, 610))
	check(not hit.is_empty() and _id_of(hit.collider) == "map_boundary", "right boundary ray hits map_boundary")
	if not hit.is_empty():
		var expected: Vector2 = hit.position + Vector2(-18, 0)
		var d: Dictionary = await _leg(s, ["move_right"], 60)
		var end: Vector2 = d["end"]
		var err := end.distance_to(expected)
		check(not bool(d["penetrated"]), "boundary drive: no penetration while pressing into the boundary")
		check(err <= 2.5, "boundary drive: stopped at %s, expected %s (edge %.1f - r 18), err=%.2fpx" % [_fmt(end), _fmt(expected), hit.position.x, err])
		check(absf(end.y - 610.0) < 2.0, "boundary drive: no lateral drift (y=%.2f)" % end.y)
		check(_fits(end, 17.0), "boundary drive: resting body clear of all bodies (r=17)")
		var before := _tank.global_position
		Input.action_press("move_right")
		await _frames(20)
		Input.action_release("move_right")
		await _settle(10)
		var drift := _tank.global_position.distance_to(before)
		check(drift < 0.8, "boundary drive: holding right for 20 more frames moves <0.8px (drift=%.2f)" % drift)
		check(_point_world(end + Vector2(19, 0)) == "map_boundary", "boundary drive: 19px ahead of rest position is inside map_boundary")
		measure("boundary drive right: start=%s ray_hit=%s expected=%s end=%s err=%.2fpx hold_drift=%.2fpx" % [_fmt(s), _fmt(hit.position), _fmt(expected), _fmt(end), err, drift])

	# (b) all four boundary walls exist as solid bodies right at the frame edges
	var rays := [
		{"label": "left", "from": Vector2(100, 180), "to": Vector2(-6, 180), "axis": 0, "edge": 0.0},
		{"label": "right", "from": Vector2(1600, 610), "to": Vector2(1678, 610), "axis": 0, "edge": 1672.0},
		{"label": "top", "from": Vector2(316, 100), "to": Vector2(316, -6), "axis": 1, "edge": 0.0},
		{"label": "bottom", "from": Vector2(288, 900), "to": Vector2(288, 947), "axis": 1, "edge": 941.0},
	]
	for r in rays:
		var h := _ray(r["from"], r["to"])
		var ok := not h.is_empty() and _id_of(h.collider) == "map_boundary"
		var err_edge := 999.0
		if ok:
			err_edge = absf(h.position[r["axis"]] - float(r["edge"]))
		check(ok and err_edge <= 1.0, "%s boundary wall: ray hits map_boundary at edge %.0f (err=%.2fpx, hit=%s)" % [str(r["label"]), float(r["edge"]), err_edge, _fmt(h.position) if ok else "none"])
		measure("boundary ray %s: hit=%s body='%s' edge_err=%.2fpx" % [str(r["label"]), _fmt(h.position) if ok else "none", _id_of(h.collider) if ok else "", err_edge])
