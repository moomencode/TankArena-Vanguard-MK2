class_name Combat
extends RefCounted
## Shared combat helpers (area damage, target rules).


static func teams_hostile(a: String, b: String) -> bool:
	## "neutral" (barrel explosions) hurts everyone.
	if a == "neutral" or b == "neutral":
		return true
	return a != b


static func explode(origin: Node, pos: Vector2, radius: float, damage: float, team: String, exclude: Array = []) -> int:
	## Applies area damage to every tank/destructible within radius. Returns number of objects damaged.
	## `exclude` holds instance ids that must not be damaged (the exploding object, the shooter, ...).
	if origin == null or not origin.is_inside_tree():
		return 0
	var origin_2d := origin as Node2D
	if origin_2d == null:
		return 0
	var space: PhysicsDirectSpaceState2D = origin_2d.get_world_2d().direct_space_state
	if space == null:
		return 0
	var shape := CircleShape2D.new()
	shape.radius = radius
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, pos)
	params.collision_mask = GameState.MASK_PLAYER | GameState.MASK_ENEMY | GameState.MASK_DESTRUCTIBLE
	params.collide_with_bodies = true
	params.collide_with_areas = false
	var results: Array[Dictionary] = space.intersect_shape(params, 64)
	var seen: Dictionary = {}
	var damaged := 0
	for r in results:
		var c: Object = r.get("collider")
		if c == null or not is_instance_valid(c):
			continue
		var id := c.get_instance_id()
		if exclude.has(id) or seen.has(id):
			continue
		seen[id] = true
		if c.has_method("apply_damage"):
			if bool(c.call("apply_damage", damage, team, pos, "explosion")):
				damaged += 1
	return damaged


static func pick_weighted(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	## Returns a key with probability weights (sum < 1 leaves the rest for "nothing" -> "").
	var roll := rng.randf()
	var acc := 0.0
	for k in weights.keys():
		acc += float(weights[k])
		if roll <= acc:
			return str(k)
	return ""
