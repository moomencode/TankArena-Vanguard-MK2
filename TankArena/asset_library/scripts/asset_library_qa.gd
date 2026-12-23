extends Node2D
## Standalone QA scene for the asset library (does not touch the main scene or the 10 maps).
## Shows a sample rock, tree, building, wall (with arch), crate and barrel with a collision overlay,
## then drives the real PlayerTank.tscn through automated physics tests.
##
## Run headless:  godot --headless --path TankArena res://asset_library/Asset_Library_QA.tscn -- --auto --out <dir>
## Run windowed:  godot --path TankArena res://asset_library/Asset_Library_QA.tscn -- --auto --out <dir>   (saves qa_overlay.png)

const MANIFEST_PATH := "res://asset_library/asset_manifest.json"
const SCENE_DIR := "res://asset_library/scenes/"
const ROCK_POS := Vector2(260, 330)
const ROCK_SCALE := 0.55
const TREE_POS := Vector2(640, 340)
const TREE_SCALE := 0.55
const BUILDING_NAME := "Building_CommandBase_Intact_001"
const BUILDING_POS := Vector2(1250, 360)
const BUILDING_SCALE := 0.5
const WALL_NAME := "Wall_Intact_001"
const WALL_POS := Vector2(330, 700)
const WALL_SCALE := 0.9
const RUIN_WALL_NAME := "Wall_Ruined_001"
const RUIN_WALL_POS := Vector2(1250, 800)
const RUIN_WALL_SCALE := 0.75
const CRATE_NAME := "Crate_Wooden_001"
const CRATE_POS := Vector2(120, 950)
const CRATE_SCALE := 0.14
const BARREL_NAME := "Barrel_Explosive_Red_001"
const BARREL_POS := Vector2(330, 960)
const BARREL_SCALE := 0.14
const OPEN_POS := Vector2(860, 560)

var manifest: Dictionary = {}
var by_name: Dictionary = {}
var results: Array[Dictionary] = []
var passed: int = 0
var failed: int = 0
var player: PlayerTank
var entities: Node2D
var overlay: Node2D
var samples: Dictionary = {}
var out_dir: String = ""
var auto_mode: bool = false
var shots: Array = []
var info_label: Label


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
	_build_stage()
	await get_tree().physics_frame
	await get_tree().process_frame
	call_deferred("_run")


# ------------------------------------------------------------------ stage
func _sample(scene_name: String, pos: Vector2, sc: float) -> Node:
	var ps: PackedScene = load(SCENE_DIR + scene_name + ".tscn")
	var n: Node = ps.instantiate()
	n.name = scene_name
	if n is Node2D:
		(n as Node2D).position = pos
		(n as Node2D).scale = Vector2(sc, sc)
	entities.add_child(n)
	samples[scene_name] = n
	return n


func _build_stage() -> void:
	# ground
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = Color(0.20, 0.26, 0.18)
	ground.position = Vector2(-400, -400)
	ground.size = Vector2(2400, 1800)
	ground.z_index = -20
	add_child(ground)

	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	add_child(entities)

	_sample("Rock_001", ROCK_POS, ROCK_SCALE)
	_sample("Tree_006", TREE_POS, TREE_SCALE)
	_sample("Tree_001", Vector2(880, 330), 0.45)
	_sample(BUILDING_NAME, BUILDING_POS, BUILDING_SCALE)
	_sample(WALL_NAME, WALL_POS, WALL_SCALE)
	_sample(RUIN_WALL_NAME, RUIN_WALL_POS, RUIN_WALL_SCALE)
	_sample(CRATE_NAME, CRATE_POS, CRATE_SCALE)
	_sample(BARREL_NAME, BARREL_POS, BARREL_SCALE)

	# real player tank from the project
	var pps: PackedScene = load("res://scenes/player/PlayerTank.tscn")
	player = pps.instantiate()
	entities.add_child(player)
	player.global_position = OPEN_POS

	# collision overlay (wireframes)
	overlay = Node2D.new()
	overlay.name = "CollisionOverlay"
	overlay.set_script(load("res://asset_library/scripts/qa_collision_overlay.gd"))
	overlay.z_index = 60
	add_child(overlay)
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

	# info label
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	info_label = Label.new()
	info_label.position = Vector2(12, 8)
	info_label.text = "Asset Library QA — red = collision shapes — real PlayerTank.tscn"
	layer.add_child(info_label)


# ------------------------------------------------------------------ helpers
func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(test: String, ok: bool, detail: String = "") -> void:
	results.append({"test": test, "ok": ok, "detail": detail})
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", test, detail])


func _place(pos: Vector2) -> void:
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


func _point_hit(world_pos: Vector2, mask: int) -> Array:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = world_pos
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_point(q, 16)


func _asset_world(node: Node2D, asset_name: String, px: float, py: float) -> Vector2:
	var a: Dictionary = by_name[asset_name]
	var anchor: Dictionary = a["anchor"]
	return node.to_global(Vector2(px - float(anchor["x"]), py - float(anchor["y"])))


func _count_destructibles() -> int:
	var n := 0
	for c in entities.get_children():
		if c is CollisionObject2D and (c as CollisionObject2D).collision_layer == GameState.MASK_DESTRUCTIBLE:
			n += 1
	return n


func _circle_hits(world_pos: Vector2, radius: float, mask: int) -> int:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, world_pos)
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_shape(q, 8).size()


func _find_passable_point(center: Vector2, half_w: float, half_h: float, radius: float) -> Vector2:
	## Scans a box around `center` for a position where the tank circle fits without touching world layer 1.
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

	# ---------- T1: every library asset loads as a scene with texture + collision
	var t1_fail: Array[String] = []
	var scene_ok := 0
	for a in manifest.get("assets", []):
		var an := str(a["name"])
		var scene_path := SCENE_DIR + an + ".tscn"
		if not ResourceLoader.exists(scene_path):
			t1_fail.append(an + ":scene missing")
			continue
		var ps: PackedScene = load(scene_path)
		if ps == null:
			t1_fail.append(an + ":scene load failed")
			continue
		var inst: Node = ps.instantiate()
		var spr: Sprite2D = inst.get_node_or_null("Sprite2D") as Sprite2D
		if spr == null:
			spr = inst.get_node_or_null("Sprite") as Sprite2D
		if spr == null or spr.texture == null:
			t1_fail.append(an + ":texture missing")
			inst.free()
			continue
		if spr.texture.get_width() != int(a["width_px"]) or spr.texture.get_height() != int(a["height_px"]):
			t1_fail.append(an + ":texture size mismatch")
			inst.free()
			continue
		var body: Node = inst.get_node_or_null("StaticBody2D")
		if body == null and inst is CollisionObject2D:
			body = inst
		if body == null or not (body is CollisionObject2D):
			t1_fail.append(an + ":no StaticBody2D")
			inst.free()
			continue
		var shape_count := 0
		for c in body.get_children():
			if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
				shape_count += 1
			elif c is CollisionPolygon2D and (c as CollisionPolygon2D).polygon.size() >= 3:
				shape_count += 1
		if shape_count == 0:
			t1_fail.append(an + ":no collision shape")
			inst.free()
			continue
		if (body as CollisionObject2D).collision_layer != int(a["collision_layer"]):
			t1_fail.append(an + ":layer mismatch")
			inst.free()
			continue
		scene_ok += 1
		inst.free()
	_check("T1_all_assets_load_with_texture_and_collision", t1_fail.is_empty() and scene_ok == manifest.get("assets", []).size(),
		"%d/%d scenes ok; failures=%s" % [scene_ok, manifest.get("assets", []).size(), str(t1_fail.slice(0, 5))])

	# ---------- T2: samples present in stage
	var spr_ok := true
	for k in samples.keys():
		var n: Node = samples[k]
		if not is_instance_valid(n):
			spr_ok = false
	_check("T2_sample_props_in_stage", spr_ok and samples.size() == 8, "rock, 2 trees, building, 2 walls, crate, barrel")

	# ---------- T9: layers & masks from the project
	var rock: Node2D = samples["Rock_001"]
	var rock_body: CollisionObject2D = rock.get_node("StaticBody2D")
	_check("T3_player_and_world_layers",
		player.collision_layer == 2 and player.collision_mask == 13 and rock_body.collision_layer == 1 and rock_body.collision_mask == 0,
		"player layer=%d mask=%d; world layer=%d mask=%d" % [player.collision_layer, player.collision_mask, rock_body.collision_layer, rock_body.collision_mask])

	# ---------- T4: 8-direction movement with the real tank, diagonal not faster
	var dirs := {
		"E": ["move_right"], "W": ["move_left"], "N": ["move_up"], "S": ["move_down"],
		"NE": ["move_right", "move_up"], "SE": ["move_right", "move_down"], "NW": ["move_left", "move_up"], "SW": ["move_left", "move_down"],
	}
	var dir_vecs := {"E": Vector2(1, 0), "W": Vector2(-1, 0), "N": Vector2(0, -1), "S": Vector2(0, 1),
		"NE": Vector2(1, -1).normalized(), "SE": Vector2(1, 1).normalized(), "NW": Vector2(-1, -1).normalized(), "SW": Vector2(-1, 1).normalized()}
	var dists := {}
	var move_fail: Array[String] = []
	for d in dirs.keys():
		await _place(OPEN_POS)
		await _wait_physics(2)
		var p: Vector2 = await _drive(dirs[d], 30)
		var delta: Vector2 = p - OPEN_POS
		var dist: float = delta.length()
		dists[d] = dist
		if dist < 30.0 or delta.normalized().dot(dir_vecs[d]) < 0.92:
			move_fail.append("%s dist=%.1f dir=%s" % [d, dist, str(delta.normalized())])
	var max_card: float = max(max(dists["E"], dists["W"]), max(dists["N"], dists["S"]))
	var max_diag: float = max(max(dists["NE"], dists["SE"]), max(dists["NW"], dists["SW"]))
	_check("T4_eight_direction_movement", move_fail.is_empty(), "dists E=%.1f W=%.1f N=%.1f S=%.1f NE=%.1f SE=%.1f NW=%.1f SW=%.1f; fails=%s" % [dists["E"], dists["W"], dists["N"], dists["S"], dists["NE"], dists["SE"], dists["NW"], dists["SW"], str(move_fail)])
	_check("T5_diagonal_not_faster_than_cardinal", max_diag <= max_card * 1.06 + 0.5, "max cardinal=%.1f max diagonal=%.1f" % [max_card, max_diag])

	# ---------- T6: obstacles block the tank
	# rock
	await _place(Vector2(ROCK_POS.x - 150, ROCK_POS.y))
	await _wait_physics(2)
	var p_rock: Vector2 = await _drive(["move_right"], 95)
	_check("T6_rock_blocks_tank", p_rock.x > 112.0 and p_rock.x < 250.0, "tank stopped at x=%.1f (rock centre x=%.1f, left edge ~143)" % [p_rock.x, ROCK_POS.x])

	# building
	await _place(Vector2(990, 250))
	await _wait_physics(2)
	var p_bld: Vector2 = await _drive(["move_right"], 110)
	_check("T7_building_blocks_tank", p_bld.x > 1005.0 and p_bld.x < 1150.0, "tank stopped at x=%.1f (building left edge ~1076, centre 1250)" % p_bld.x)

	# wall left pier (solid part) vs arch opening
	var wall: Node2D = samples[WALL_NAME]
	var wall_a: Dictionary = by_name[WALL_NAME]
	var wbb: Array = wall_a["content_bbox"]
	var wop: Array = wall_a["transparent_openings"][0]["bbox_xywh"]
	var pier_px: float = (float(wbb[0]) + float(wop[0])) * 0.5
	var mid_py: float = (float(wbb[1]) + float(wbb[3])) * 0.5
	var pier_w: Vector2 = _asset_world(wall, WALL_NAME, pier_px, mid_py)
	await _place(Vector2(pier_w.x - 170, pier_w.y))
	await _wait_physics(2)
	var p_wall: Vector2 = await _drive(["move_right"], 110)
	_check("T8_wall_solid_pier_blocks_tank", p_wall.x > pier_w.x - 170.0 + 20.0 and p_wall.x < pier_w.x - 5.0, "tank stopped at x=%.1f (pier centre x=%.1f)" % [p_wall.x, pier_w.x])

	var arch_w: Vector2 = _asset_world(wall, WALL_NAME, float(wop[0]) + float(wop[2]) * 0.5, float(wop[1]) + float(wop[3]) * 0.5)
	var wall_right_world: Vector2 = _asset_world(wall, WALL_NAME, float(wbb[2]), float(wbb[1]))
	# find a passable line through the arch for the real tank circle (r = 18)
	var through: Vector2 = _find_passable_point(arch_w, 70.0, 40.0, 17.0)
	_check("T9_arch_has_passable_line_for_tank_radius", through != Vector2.INF,
		"arch opening bbox %dx%d px at %s; passable tank centre=%s" % [int(wop[2]), int(wop[3]), str(arch_w), str(through)])
	if through != Vector2.INF:
		# the wall runs horizontally: the arch lets the tank cross from the south (front) to the north (back)
		var wall_bottom_y: float = _asset_world(wall, WALL_NAME, float(wbb[0]), float(wbb[3])).y
		var wall_top_y: float = _asset_world(wall, WALL_NAME, float(wbb[0]), float(wbb[1])).y
		await _place(Vector2(through.x, wall_bottom_y + 70.0))
		await _wait_physics(2)
		var p_arch: Vector2 = await _drive(["move_up"], 130)
		_check("T9b_arch_opening_traversable_south_to_north", p_arch.y < wall_top_y - 40.0,
			"tank drove through at x=%.1f: y %.1f -> %.1f (wall spans y %.1f..%.1f)" % [through.x, wall_bottom_y + 70.0, p_arch.y, wall_top_y, wall_bottom_y])
		await _place(Vector2(through.x, wall_top_y - 70.0))
		await _wait_physics(2)
		var p_arch2: Vector2 = await _drive(["move_down"], 130)
		_check("T9c_arch_opening_traversable_north_to_south", p_arch2.y > wall_bottom_y + 40.0,
			"tank drove through at x=%.1f: y %.1f -> %.1f (wall spans y %.1f..%.1f)" % [through.x, wall_top_y - 70.0, p_arch2.y, wall_top_y, wall_bottom_y])
	else:
		_check("T9b_arch_opening_traversable_south_to_north", false, "no passable line through the arch for r=17 circle")
		_check("T9c_arch_opening_traversable_north_to_south", false, "no passable line through the arch for r=17 circle")

	# ---------- T10: Y-sort + tree trunk-only collision
	var tree: Node2D = samples["Tree_006"]
	var tree_a: Dictionary = by_name["Tree_006"]
	var tree_bb: Array = tree_a["content_bbox"]
	var t_anchor: Dictionary = tree_a["anchor"]
	var t_spr: Sprite2D = tree.get_node("Sprite2D")
	var base_y: float = t_spr.position.y + float(tree_bb[3])
	var base_err: float = abs(t_spr.position.y + t_anchor["y"])
	_check("T10_ysort_and_tree_origin_at_trunk_base", entities.y_sort_enabled and bool(tree.get("y_sort_enabled")) and base_err <= 0.6,
		"parent y_sort=%s tree y_sort=%s sprite content bottom local y=%.2f (err %.2f)" % [str(entities.y_sort_enabled), str(tree.get("y_sort_enabled")), base_y, base_err])

	# canopy area must not block (tank can sit under the canopy away from the trunk)
	var canopy_point: Vector2 = tree.to_global(Vector2(0, -120))
	var canopy_hits: Array = _point_hit(canopy_point, 1)
	var canopy_blocked := false
	for h in canopy_hits:
		if h.get("collider") == tree.get_node("StaticBody2D"):
			canopy_blocked = true
	_check("T11_tree_canopy_not_solid", not canopy_blocked, "point under canopy %s -> %d world hit(s), tree body hit=%s" % [str(canopy_point), canopy_hits.size(), str(canopy_blocked)])

	# driving down through the canopy stops at the trunk
	var trunk_sh: Dictionary = tree_a["collision_shapes"][0]
	var trunk_w: Vector2 = tree.to_global(Vector2(float(trunk_sh["x"]), float(trunk_sh["y"])))
	var trunk_r_world: float = float(trunk_sh["r"]) * TREE_SCALE
	var stop_y: float = trunk_w.y - 18.0 - trunk_r_world
	await _place(Vector2(trunk_w.x, canopy_point.y))
	await _wait_physics(2)
	var p_tree: Vector2 = await _drive(["move_down"], 100)
	_check("T12_tree_trunk_blocks_but_canopy_entered", p_tree.y > canopy_point.y + 20.0 and p_tree.y <= stop_y + 4.0 and p_tree.y >= stop_y - 12.0,
		"tank moved down from y=%.1f to y=%.1f; trunk centre=(%.1f,%.1f) world r=%.1f expected stop y~%.1f" % [canopy_point.y, p_tree.y, trunk_w.x, trunk_w.y, trunk_r_world, stop_y])

	# ---------- T11: crate / barrel are destructible (layer 4) and block
	var crate: Node = samples[CRATE_NAME]
	var barrel: Node = samples[BARREL_NAME]
	_check("T13_crate_barrel_use_destructible_layer", crate.collision_layer == GameState.MASK_DESTRUCTIBLE and barrel.collision_layer == GameState.MASK_DESTRUCTIBLE and _count_destructibles() == 2,
		"crate layer=%d barrel layer=%d destructible_count=%d (MASK_DESTRUCTIBLE=%d)" % [crate.collision_layer, barrel.collision_layer, _count_destructibles(), GameState.MASK_DESTRUCTIBLE])
	var crate_fp: Dictionary = by_name[CRATE_NAME]["collision_shapes"][0]
	var crate_top_y: float = CRATE_POS.y + float(crate_fp["y"]) * CRATE_SCALE
	await _place(Vector2(260, crate_top_y))
	await _wait_physics(2)
	var p_crate: Vector2 = await _drive(["move_left"], 80)
	var crate_right_x: float = CRATE_POS.x + (float(crate_fp["x"]) + float(crate_fp["w"]) * 0.5) * CRATE_SCALE
	_check("T14_crate_blocks_tank", p_crate.x < 255.0 and p_crate.x > crate_right_x + 15.0, "tank stopped at x=%.1f (crate right edge=%.1f)" % [p_crate.x, crate_right_x])

	var barrel_fp: Dictionary = by_name[BARREL_NAME]["collision_shapes"][0]
	var barrel_cy: float = BARREL_POS.y + float(barrel_fp["y"]) * BARREL_SCALE
	var barrel_right_x: float = BARREL_POS.x + (float(barrel_fp["x"]) + float(barrel_fp["w"]) * 0.5) * BARREL_SCALE
	await _place(Vector2(500, barrel_cy))
	await _wait_physics(2)
	var p_barrel: Vector2 = await _drive(["move_left"], 80)
	_check("T15_barrel_blocks_tank", p_barrel.x < 495.0 and p_barrel.x > barrel_right_x + 15.0, "tank stopped at x=%.1f (barrel right edge=%.1f)" % [p_barrel.x, barrel_right_x])

	# destroy crate -> collision vanishes, tank passes
	var crate_center: Vector2 = Vector2(CRATE_POS.x + float(crate_fp["x"]) * CRATE_SCALE, CRATE_POS.y + float(crate_fp["y"]) * CRATE_SCALE)
	var crate_hits_before: int = _circle_hits(crate_center, 10.0, GameState.MASK_DESTRUCTIBLE)
	crate.call("apply_damage", 999.0, "player", crate.global_position, "direct")
	var crate_dead: bool = bool(crate.get("dead"))
	await _wait_physics(1)
	var crate_shape_off: bool = (crate.get_node("CollisionShape2D") as CollisionShape2D).disabled if is_instance_valid(crate) else true
	await _wait_physics(4)
	var crate_freed: bool = not is_instance_valid(crate)
	var crate_hits_after: int = _circle_hits(crate_center, 10.0, GameState.MASK_DESTRUCTIBLE)
	await _place(Vector2(260, crate_top_y))
	await _wait_physics(2)
	var p_crate2: Vector2 = await _drive(["move_left"], 70)
	_check("T16_crate_destroyed_collision_removed_and_passable",
		crate_dead and crate_shape_off and crate_freed and crate_hits_before > 0 and crate_hits_after == 0 and p_crate2.x < CRATE_POS.x - 10.0,
		"dead=%s shape_disabled=%s freed=%s; destructible hits at crate spot before=%d after=%d; tank passed to x=%.1f (crate centre x=%.1f)" % [str(crate_dead), str(crate_shape_off), str(crate_freed), crate_hits_before, crate_hits_after, p_crate2.x, CRATE_POS.x])

	# destroy barrel -> collision vanishes, tank passes
	var barrel_center: Vector2 = Vector2(BARREL_POS.x + float(barrel_fp["x"]) * BARREL_SCALE, BARREL_POS.y + float(barrel_fp["y"]) * BARREL_SCALE)
	var barrel_hits_before: int = _circle_hits(barrel_center, 10.0, GameState.MASK_DESTRUCTIBLE)
	barrel.call("apply_damage", 999.0, "player", barrel.global_position, "direct")
	var barrel_dead: bool = bool(barrel.get("dead"))
	await _wait_physics(1)
	var barrel_shape_off: bool = (barrel.get_node("CollisionShape2D") as CollisionShape2D).disabled if is_instance_valid(barrel) else true
	await _wait_physics(4)
	var barrel_freed: bool = not is_instance_valid(barrel)
	var barrel_hits_after: int = _circle_hits(barrel_center, 10.0, GameState.MASK_DESTRUCTIBLE)
	var destr_after: int = _count_destructibles()
	await _place(Vector2(500, barrel_cy))
	await _wait_physics(2)
	var p_barrel2: Vector2 = await _drive(["move_left"], 80)
	_check("T17_barrel_destroyed_collision_removed_and_passable",
		barrel_dead and barrel_shape_off and barrel_freed and barrel_hits_before > 0 and barrel_hits_after == 0 and destr_after == 0 and p_barrel2.x < BARREL_POS.x - 10.0,
		"dead=%s shape_disabled=%s freed=%s; destructible hits at barrel spot before=%d after=%d; destructibles left=%d; tank passed to x=%.1f (barrel centre x=%.1f)" % [str(barrel_dead), str(barrel_shape_off), str(barrel_freed), barrel_hits_before, barrel_hits_after, destr_after, p_barrel2.x, BARREL_POS.x])

	# ---------- T12: no collision in transparent corners (no invisible barrier over empty pixels)
	var rock_a: Dictionary = by_name["Rock_001"]
	var corners_t: Array = [[0, 0], [int(rock_a["width_px"]) - 1, 0], [0, int(rock_a["height_px"]) - 1], [int(rock_a["width_px"]) - 1, int(rock_a["height_px"]) - 1]]
	var corner_hits := 0
	for c in corners_t:
		var wp: Vector2 = _asset_world(rock, "Rock_001", float(c[0]), float(c[1]))
		var hits: Array = _point_hit(wp, 1)
		for h in hits:
			if h.get("collider") == rock_body:
				corner_hits += 1
	var center_hit: bool = false
	for h in _point_hit(rock.to_global(Vector2(0, -60)), 1):
		if h.get("collider") == rock_body:
			center_hit = true
	_check("T18_transparent_texture_corners_have_no_collision", corner_hits == 0 and center_hit, "rock corners hit=%d; rock body centre hit=%s" % [corner_hits, str(center_hit)])

	var bld: Node2D = samples[BUILDING_NAME]
	var bld_a: Dictionary = by_name[BUILDING_NAME]
	var bld_hits := 0
	for c in [[0, 0], [int(bld_a["width_px"]) - 1, int(bld_a["height_px"]) - 1]]:
		for h in _point_hit(_asset_world(bld, BUILDING_NAME, float(c[0]), float(c[1])), 1):
			if h.get("collider") == bld.get_node("StaticBody2D"):
				bld_hits += 1
	_check("T19_building_transparent_corners_have_no_collision", bld_hits == 0, "building corner hits=%d" % bld_hits)

	# ---------- visual evidence (windowed only)
	await _place(Vector2(TREE_POS.x + 40, TREE_POS.y + 6))
	var cam := player.get_node_or_null("Camera") as Camera2D
	if cam != null:
		cam.position_smoothing_enabled = false
		cam.zoom = Vector2(0.52, 0.52)
	await _wait_physics(4)
	await _save_screenshot("qa_overlay.png")
	await _place(OPEN_POS)
	await _wait_physics(3)
	await _save_screenshot("qa_overlay_player_view.png")
	if cam != null:
		cam.zoom = Vector2(1, 1)
		cam.position_smoothing_enabled = true

	# ---------- write report
	var report := {
		"scene": "res://asset_library/Asset_Library_QA.tscn",
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"display_driver": DisplayServer.get_name(),
		"manifest_assets": manifest.get("assets", []).size(),
		"passed": passed, "failed": failed, "total": passed + failed,
		"results": results, "screenshots": shots,
	}
	var text := JSON.stringify(report, "  ")
	print("QA SUMMARY: passed=%d failed=%d" % [passed, failed])
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("asset_library_qa_results.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
	print(text)
	if auto_mode:
		get_tree().quit(0 if failed == 0 else 1)
