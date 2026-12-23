extends Node2D
## Debug-only overlay: draws the real collision shapes stored under "Collision"
## plus road centerlines / map bounds. Never affects physics; toggle with
## map01_root.set_collision_debug(true).

const CATEGORY_COLORS := {
	"water": Color(0.15, 0.55, 1.0, 0.42),
	"trees": Color(1.0, 0.2, 0.2, 0.48),
	"rocks": Color(0.1, 0.75, 1.0, 0.42),
	"walls": Color(1.0, 0.55, 0.1, 0.46),
	"props": Color(1.0, 0.92, 0.15, 0.50),
	"boundary": Color(0.85, 0.85, 0.85, 0.55),
}

var _font: Font


func _ready() -> void:
	z_index = 50
	z_as_relative = false


func _draw() -> void:
	var root := get_parent()
	if root == null:
		return
	_font = ThemeDB.fallback_font
	# Road centerlines (walkable reference, not collision)
	var roads := root.get_node_or_null("Roads")
	if roads != null:
		for r in roads.get_meta("paths", []):
			var pts := PackedVector2Array(r.get("points", PackedVector2Array()))
			if pts.size() >= 2:
				draw_polyline(pts, Color(0.1, 0.95, 1.0, 0.9), 2.5, true)
	# Real collision shapes
	var col := root.get_node_or_null("Collision")
	if col != null:
		_draw_collision_tree(col)
	# Map bounds
	var ms: Vector2 = root.map_size if ("map_size" in root) else Vector2(1672, 941)
	draw_rect(Rect2(Vector2.ZERO, ms), Color(1, 1, 1, 0.8), false, 2.0)
	# Spawn marker
	var spawn := root.get_node_or_null("PlayerSpawn")
	if spawn != null:
		var p: Vector2 = spawn.position
		draw_arc(p, 22.0, 0.0, TAU, 40, Color(0.3, 1.0, 0.4, 0.95), 3.0, true)
		draw_line(p - Vector2(10, 0), p + Vector2(10, 0), Color(0.3, 1.0, 0.4, 0.95), 2.0)
		draw_line(p - Vector2(0, 10), p + Vector2(0, 10), Color(0.3, 1.0, 0.4, 0.95), 2.0)
	# Legend
	if _font != null:
		var y := 24.0
		draw_rect(Rect2(8, 6, 330, 156), Color(0, 0, 0, 0.62))
		draw_string(_font, Vector2(16, y + 2), "COLLISION DEBUG  (shapes = real physics bodies)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1))
		y = 46.0
		for key in ["water", "trees", "rocks", "walls", "props", "boundary"]:
			var c: Color = CATEGORY_COLORS[key]
			draw_rect(Rect2(16, y - 11, 16, 12), c)
			draw_string(_font, Vector2(38, y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1))
			y += 18.0


func _draw_collision_tree(node: Node) -> void:
	for child in node.get_children():
		if child is CollisionPolygon2D:
			var cp := child as CollisionPolygon2D
			var cat := _category_of(cp)
			var fill: Color = CATEGORY_COLORS.get(cat, Color(1, 0.2, 1, 0.4))
			var pts := PackedVector2Array()
			for p in cp.polygon:
				pts.append(cp.global_transform * p)
			# transform relative to this overlay (overlay at origin) -> use local coords
			var local := PackedVector2Array()
			for p in cp.polygon:
				local.append(to_local(cp.global_transform * p))
			if local.size() >= 3:
				draw_colored_polygon(local, fill)
				var outline := local.duplicate()
				outline.append(local[0])
				draw_polyline(outline, Color(0.05, 0.05, 0.05, 0.95), 1.6, true)
		elif child is CollisionShape2D:
			var cs := child as CollisionShape2D
			var cat := _category_of(cs)
			var fill: Color = CATEGORY_COLORS.get(cat, Color(1, 0.2, 1, 0.4))
			if cs.shape is CircleShape2D:
				var cpos := to_local(cs.global_position)
				var rad: float = (cs.shape as CircleShape2D).radius
				draw_circle(cpos, rad, fill)
				draw_arc(cpos, rad, 0.0, TAU, 28, Color(0.3, 0.0, 0.0, 0.95), 2.0, true)
			elif cs.shape is RectangleShape2D:
				var r: RectangleShape2D = cs.shape
				var xf := Transform2D(cs.global_rotation, cs.global_position)
				var corners := [Vector2(-r.size.x, -r.size.y) * 0.5, Vector2(r.size.x, -r.size.y) * 0.5,
					Vector2(r.size.x, r.size.y) * 0.5, Vector2(-r.size.x, r.size.y) * 0.5]
				var local := PackedVector2Array()
				for c in corners:
					local.append(to_local(xf * c))
				draw_colored_polygon(local, fill)
				var outline := local.duplicate()
				outline.append(local[0])
				draw_polyline(outline, Color(0.1, 0.1, 0.1, 0.9), 1.5, true)
		_draw_collision_tree(child)


func _category_of(node: Node) -> String:
	var n: Node = node
	while n != null:
		if n.has_meta("category"):
			return str(n.get_meta("category"))
		n = n.get_parent()
	return "unknown"
