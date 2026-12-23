class_name Destructible
extends StaticBody2D
## Crate (drops loot) or explosive barrel (area damage). Works for both teams.

var kind: String = "crate"            # "crate" | "barrel"
var variant: String = "crate_wood"
var team: String = "neutral"
var level: Node = null
var max_hp: float = 28.0
var hp: float = 28.0
var dead: bool = false
var sprite: Sprite2D
var shape_node: CollisionShape2D
var rng := RandomNumberGenerator.new()
var barrel_radius: float = 84.0
var barrel_damage: float = 55.0
var _flash: float = 0.0


func configure(crate_kind: String, sprite_variant: String, level_ref: Node) -> void:
	kind = crate_kind
	variant = sprite_variant
	level = level_ref


func _ready() -> void:
	collision_layer = GameState.MASK_DESTRUCTIBLE
	collision_mask = 0
	add_to_group("destructibles")
	rng.randomize()
	max_hp = 16.0 if kind == "barrel" else 28.0
	hp = max_hp
	sprite = get_node_or_null("Sprite") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		add_child(sprite)
	sprite.texture = AssetRegistry.tex(variant)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = AssetRegistry.tex("shadow")
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.modulate = Color(1, 1, 1, 0.36)
	shadow.position = Vector2(0, 13 if kind == "crate" else 15)
	shadow.scale = Vector2(0.62, 0.40) if kind == "crate" else Vector2(0.48, 0.32)
	shadow.z_index = -1
	add_child(shadow)
	shape_node = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(40, 40) if kind == "crate" else Vector2(30, 38)
		shape_node.shape = rect
		add_child(shape_node)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if sprite != null:
			sprite.modulate = Color(2.0, 1.2, 1.0) if _flash > 0.0 else Color.WHITE


func apply_damage(amount: float, _from_team: String, _hit_pos: Vector2 = Vector2.ZERO, _kind: String = "direct") -> bool:
	if dead or amount <= 0.0:
		return false
	hp -= amount
	_flash = 0.08
	if hp <= 0.0:
		_destroy()
	return true


func _destroy() -> void:
	if dead:
		return
	dead = true
	remove_from_group("destructibles")
	set_deferred("collision_layer", 0)
	if shape_node != null:
		shape_node.set_deferred("disabled", true)
	if kind == "barrel":
		if level != null and level.has_method("on_destructible_removed"):
			level.call("on_destructible_removed", self, kind)
		ExplosionFx.spawn(get_parent(), global_position, 1.25)
		AudioManager.play_sfx("explosion", 0.8)
		Combat.explode(self, global_position, barrel_radius, barrel_damage, "neutral", [get_instance_id()])
	else:
		ExplosionFx.spawn_small(get_parent(), global_position, 0.7)
		AudioManager.play_sfx("small_explosion", 0.5)
		_drop_loot()
		if level != null and level.has_method("on_destructible_removed"):
			level.call("on_destructible_removed", self, kind)
	visible = false
	queue_free()


func _drop_loot() -> void:
	if level == null or not level.has_method("spawn_pickup"):
		return
	var weights: Dictionary = Catalog.PICKUP_WEIGHTS.get("crate", {})
	var loot: String = Combat.pick_weighted(weights, rng)
	if loot != "":
		level.call("spawn_pickup", loot, global_position)
