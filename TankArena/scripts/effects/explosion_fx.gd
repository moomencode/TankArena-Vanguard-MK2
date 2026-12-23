class_name ExplosionFx
extends RefCounted
## Spawns frame-animated explosion / impact effects (placeholder for Explosion.tscn).


static func spawn(parent: Node, pos: Vector2, scale_factor: float = 1.0, _radius_hint: float = 0.0) -> Node2D:
	var sf := scale_factor
	if sf > 4.0:
		# legacy callers pass an explosion radius in pixels as the 3rd argument
		sf = clampf(0.9 + sf / 120.0, 1.0, 2.0)
	var fx := _make(parent, pos, "explosion", 0.38, sf * 0.82)
	_maybe_crater(parent, pos, sf)
	return fx


static func spawn_small(parent: Node, pos: Vector2, scale_factor: float = 0.6) -> Node2D:
	return _make(parent, pos, "explosion", 0.26, scale_factor * 0.80)


static func _maybe_crater(parent: Node, pos: Vector2, scale_factor: float) -> void:
	if scale_factor < 0.85:
		return
	var p := parent.get_parent()
	if p == null:
		return
	var decals := p.get_node_or_null("Decals")
	if decals == null:
		return
	var tex := AssetRegistry.frame("crater", randi() % 3)
	if tex == null:
		return
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos + Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0))
	var sc := clampf(scale_factor * 0.9, 0.7, 1.7)
	s.scale = Vector2(sc, sc)
	s.modulate = Color(1, 1, 1, 0.88)
	decals.add_child(s)
	while decals.get_child_count() > 40:
		var old := decals.get_child(0)
		decals.remove_child(old)
		old.queue_free()


static func spawn_impact(parent: Node, pos: Vector2) -> Node2D:
	return _make(parent, pos, "muzzle", 0.10, 1.0)


static func _make(parent: Node, pos: Vector2, frame_key: String, duration: float, scale_factor: float) -> Node2D:
	if parent == null or not parent.is_inside_tree():
		return null
	var node: Node2D = load("res://scenes/effects/Explosion.tscn").instantiate()
	node.set("frame_key", frame_key)
	node.set("duration", duration)
	node.set("scale_factor", scale_factor)
	parent.add_child(node)
	node.global_position = pos
	return node
