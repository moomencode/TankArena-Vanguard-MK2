class_name Pickup
extends Area2D
## Collectible item: health, ammo, shield, coin, gem, boost. Collected once.

signal collected(kind: String, by: Node)

var kind: String = "coin"
var collected_flag: bool = false
var lifetime: float = 30.0
var sprite: Sprite2D
var _t: float = 0.0


func _ready() -> void:
	collision_layer = GameState.MASK_PICKUP
	collision_mask = GameState.MASK_PLAYER
	monitoring = true
	z_index = 4
	sprite = Sprite2D.new()
	sprite.texture = AssetRegistry.tex("pickup_" + kind)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	if not has_node("CollisionShape2D"):
		var cs := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 20.0
		cs.shape = circle
		add_child(cs)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	lifetime -= delta
	if sprite != null:
		sprite.position.y = sin(_t * 4.0) * 3.0
	if lifetime <= 5.0:
		modulate.a = 0.45 + 0.55 * absf(sin(_t * 8.0))
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if collected_flag or body == null:
		return
	if not body.has_method("collect_pickup"):
		return
	collected_flag = true
	set_deferred("monitoring", false)
	body.call("collect_pickup", kind)
	AudioManager.play_sfx("pickup", 0.6)
	collected.emit(kind, body)
	queue_free()
