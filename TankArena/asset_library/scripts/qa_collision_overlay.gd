extends Node2D
## Draws collision shape wireframes on top of the QA scene (visual Collision Overlay).

var targets: Array = []
var draw_enabled: bool = true
const COL := Color(1.0, 0.25, 0.2, 0.95)


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if not draw_enabled:
		return
	for t in targets:
		if not is_instance_valid(t):
			continue
		if t is CollisionObject2D:
			_draw_body(t)


func _draw_body(body: Node) -> void:
	var xf: Transform2D = (body as Node2D).get_global_transform()
	for c in body.get_children():
		if c is CollisionShape2D:
			if c.disabled or c.shape == null:
				continue
			_draw_shape(c.shape, xf * c.transform)
		elif c is CollisionPolygon2D:
			var poly := PackedVector2Array()
			for p in c.polygon:
				poly.append(xf * p)
			if poly.size() >= 3:
				poly.append(poly[0])
				draw_polyline(poly, COL, 2.0, false)


func _draw_shape(shape: Shape2D, xf: Transform2D) -> void:
	if shape is RectangleShape2D:
		var hs: Vector2 = (shape as RectangleShape2D).size * 0.5
		var pts := [Vector2(-hs.x, -hs.y), Vector2(hs.x, -hs.y), Vector2(hs.x, hs.y), Vector2(-hs.x, hs.y)]
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(xf * p)
		poly.append(poly[0])
		draw_polyline(poly, COL, 2.0, false)
	elif shape is CircleShape2D:
		var r: float = (shape as CircleShape2D).radius
		var center: Vector2 = xf.origin
		draw_arc(center, r * xf.get_scale().x, 0.0, TAU, 28, COL, 2.0, false)
