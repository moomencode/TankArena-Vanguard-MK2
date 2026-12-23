class_name BattleFx
extends RefCounted
## Phase 6 (hybrid) battle helpers: 2D combat effects built on the existing 2D ExplosionFx
## (same look as the production game) plus two 3D helpers shared by the tank scripts.

static var stats: Dictionary = {"muzzle": 0, "impact": 0, "explosion": 0, "destruction": 0}
static var _burn_mat: StandardMaterial3D = null


static func reset_stats() -> void:
	for k in stats.keys():
		stats[k] = 0


static func clear_cache() -> void:
	_burn_mat = null


static func muzzle_flash_2d(parent: Node2D, pos_px: Vector2) -> void:
	stats["muzzle"] = int(stats["muzzle"]) + 1
	ExplosionFx.spawn_impact(parent, pos_px)


static func impact_2d(parent: Node2D, pos_px: Vector2, world_hit: bool) -> void:
	stats["impact"] = int(stats["impact"]) + 1
	ExplosionFx.spawn_impact(parent, pos_px)
	if not world_hit:
		ExplosionFx.spawn_small(parent, pos_px, 0.6)


static func explosion_2d(parent: Node2D, pos_px: Vector2, scale_factor: float = 1.2) -> void:
	stats["explosion"] = int(stats["explosion"]) + 1
	var off := Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0)) * maxf(0.5, scale_factor * 0.5)
	ExplosionFx.spawn(parent, pos_px + off, scale_factor)


static func destruction_2d(parent: Node2D, pos_px: Vector2, scale_factor: float = 1.7) -> void:
	stats["destruction"] = int(stats["destruction"]) + 1
	ExplosionFx.spawn(parent, pos_px, scale_factor)


static func muzzle_length(cannon_pivot: Node3D) -> float:
	## Furthest +Z point of the "Cannon" mesh subtree in cannon-pivot local space.
	if cannon_pivot == null:
		return 2.4
	var cannon := cannon_pivot.find_child("Cannon", true, false) as Node3D
	if cannon == null:
		return 2.4
	var best := 0.0
	var stack: Array[Node] = [cannon]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var xf := Transform3D.IDENTITY
			var cur: Node = mi
			while cur != null and cur != cannon_pivot:
				if cur is Node3D:
					xf = (cur as Node3D).transform * xf
				cur = cur.get_parent()
			var box: AABB = xf * mi.get_aabb()
			best = maxf(best, box.end.z)
		for c in n.get_children():
			stack.append(c)
	return best if best > 1.0 else 2.4


static func apply_burn(node: Node) -> void:
	## Dark burnt override for a destroyed tank model (runtime only, no saved asset is changed).
	if node == null:
		return
	if _burn_mat == null:
		_burn_mat = StandardMaterial3D.new()
		_burn_mat.albedo_color = Color(0.17, 0.15, 0.13)
		_burn_mat.roughness = 0.95
		_burn_mat.metallic = 0.25
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = _burn_mat
		for c in n.get_children():
			stack.append(c)
