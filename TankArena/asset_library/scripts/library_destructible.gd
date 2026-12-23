extends "res://scripts/world/destructible.gd"
## Asset-library crate/barrel scene wrapper.
## Reuses the existing Destructible system (hp, apply_damage, _destroy, loot / barrel explosion) unchanged.
## Only difference: the texture comes from the asset library scene instead of AssetRegistry.SPRITES.

@export var library_texture: Texture2D
@export var library_kind: String = "crate"


func _ready() -> void:
	kind = library_kind
	variant = "__asset_library__"
	super._ready()
	if sprite != null and library_texture != null:
		sprite.texture = library_texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadow := get_node_or_null("Shadow") as Sprite2D
	if shadow != null and library_texture != null:
		# scale the existing soft shadow to the large library texture (original values target a ~40 px prop)
		var k: float = float(maxi(library_texture.get_width(), library_texture.get_height())) / 44.0
		shadow.position = Vector2(0.0, float(library_texture.get_height()) * 0.44)
		if kind == "barrel":
			shadow.scale = Vector2(0.48, 0.32) * k * 0.9
		else:
			shadow.scale = Vector2(0.62, 0.40) * k * 0.9
		shadow.z_index = -1
