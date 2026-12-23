extends Node2D
## One-shot frame animation effect (explosion / muzzle / impact).

var frame_key: String = "explosion"
var duration: float = 0.36
var scale_factor: float = 1.0
var sprite: Sprite2D
var glow: Sprite2D
var _t: float = 0.0
var _frames: Array[Texture2D] = []
var _last_index: int = -1


func _ready() -> void:
	z_index = 20
	if frame_key == "explosion":
		glow = Sprite2D.new()
		glow.name = "Glow"
		glow.texture = AssetRegistry.tex("glow")
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glow.material = AssetRegistry.additive_material()
		glow.modulate = Color(1.0, 0.72, 0.38, 0.85)
		add_child(glow)
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if frame_key == "muzzle":
		sprite.material = AssetRegistry.additive_material()
	add_child(sprite)
	var count := 10 if frame_key == "explosion" else 4
	for i in count:
		var t := AssetRegistry.frame(frame_key, i)
		if t != null:
			_frames.append(t)
	if _frames.is_empty():
		queue_free()
		return
	sprite.texture = _frames[0]
	sprite.scale = Vector2(scale_factor, scale_factor)


func _process(delta: float) -> void:
	_t += delta
	var ratio := clampf(_t / maxf(0.01, duration), 0.0, 0.999)
	var idx := int(ratio * _frames.size())
	if idx != _last_index:
		_last_index = idx
		sprite.texture = _frames[idx]
		if frame_key == "explosion":
			sprite.scale = Vector2.ONE * scale_factor * (0.75 + 0.35 * ratio)
	if glow != null:
		var pulse := 0.85 + 0.35 * ratio
		glow.scale = Vector2.ONE * scale_factor * pulse * 2.1
		glow.modulate = Color(1.0, 0.72, 0.38, 0.85 * (1.0 - ratio))
	if _t >= duration:
		queue_free()
