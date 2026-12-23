extends Node2D
## Map 01 "Open Grassland" experiment root (2D top-down POC).
## World coordinates equal source-image pixels: x right, y down, origin = top-left.

@export var map_size: Vector2 = Vector2(1672, 941)
@export var design_play_size: Vector2 = Vector2(960, 540)


func get_spawn_position() -> Vector2:
	var m := get_node_or_null("PlayerSpawn") as Marker2D
	return m.position if m != null else Vector2(760, 600)


func set_collision_debug(enabled: bool) -> void:
	var overlay := get_node_or_null("DebugOverlay")
	if overlay != null:
		overlay.visible = enabled
		if overlay.has_method("queue_redraw"):
			overlay.call("queue_redraw")


func is_collision_debug_visible() -> bool:
	var overlay := get_node_or_null("DebugOverlay")
	return overlay != null and overlay.visible


func get_collision_root() -> Node2D:
	return get_node("Collision") as Node2D


func get_road_paths() -> Array:
	var roads := get_node_or_null("Roads")
	if roads == null:
		return []
	return roads.get_meta("paths", [])
