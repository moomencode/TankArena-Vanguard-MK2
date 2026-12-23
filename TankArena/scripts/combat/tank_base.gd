class_name TankBase
extends CharacterBody2D
## Common health / damage / visuals for all tanks (player and enemies).

signal died(tank)
signal health_changed(current: float, maximum: float)
signal damaged(amount: float, hit_pos: Vector2)

var team: String = "enemy"
var max_hp: float = 100.0
var hp: float = 100.0
var armor: float = 0.0
var body_radius: float = 18.0
var visual_scale: float = 1.0
var dead: bool = false
var active: bool = true
const ART_SCALE := 1.22

var sprite: Sprite2D
var turret_sprite: Sprite2D
var shadow_sprite: Sprite2D
var tank_key: String = ""
var _hull_idx: int = -1
var _turret_idx: int = -1
var _muzzle: Sprite2D
var _muzzle_time: float = 0.0
var _muzzle_frames: Array[Texture2D] = []
var _hit_flash: float = 0.0


func _ready() -> void:
	add_to_group("tanks")
	if sprite == null:
		sprite = get_node_or_null("Sprite") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		add_child(sprite)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _muzzle == null:
		_muzzle = Sprite2D.new()
		_muzzle.name = "Muzzle"
		_muzzle.material = AssetRegistry.additive_material()
		_muzzle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_muzzle.visible = false
		_muzzle.z_index = 2
		add_child(_muzzle)
		for i in 6:
			var t := AssetRegistry.frame("muzzle", i % 4)
			if t != null:
				_muzzle_frames.append(t)


func setup_tank_art(key: String, scale_factor: float) -> void:
	## v2 art: hull sprite + separately aimed turret sprite (8 directions).
	tank_key = key
	visual_scale = scale_factor * ART_SCALE
	_hull_idx = -1
	_turret_idx = -1
	if shadow_sprite == null:
		shadow_sprite = Sprite2D.new()
		shadow_sprite.name = "Shadow"
		shadow_sprite.texture = AssetRegistry.tex("shadow")
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shadow_sprite.modulate = Color(1, 1, 1, 0.42)
		add_child(shadow_sprite)
		move_child(shadow_sprite, 0)
	shadow_sprite.scale = Vector2(0.80, 0.52) * visual_scale
	shadow_sprite.position = Vector2(0, 11.0 * visual_scale)
	if turret_sprite == null:
		turret_sprite = Sprite2D.new()
		turret_sprite.name = "Turret"
		turret_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		turret_sprite.z_index = 1
		add_child(turret_sprite)
	sprite.scale = Vector2(visual_scale, visual_scale)
	turret_sprite.scale = Vector2(visual_scale, visual_scale)
	_update_tank_facing()


func _facing_angle() -> float:
	## World angle (radians) the tank currently points at. Enemies follow body rotation; player overrides with aim.
	return rotation - PI * 0.5


func _update_tank_facing() -> void:
	if tank_key == "":
		return
	var deg: float = fposmod(rad_to_deg(_facing_angle()), 360.0)
	var t_idx: int = int(floor((deg + 22.5 + 0.01) / 45.0)) % 8
	var h_idx: int = int(floor((deg + 45.0 + 0.01) / 90.0)) % 4
	if t_idx != _turret_idx and turret_sprite != null:
		_turret_idx = t_idx
		var tt := AssetRegistry.tank_turret(tank_key, t_idx)
		if tt != null:
			turret_sprite.texture = tt
	if h_idx != _hull_idx:
		_hull_idx = h_idx
		var ht := AssetRegistry.tank_hull(tank_key, h_idx)
		if ht != null:
			sprite.texture = ht
	# Children keep the art upright; the node rotation stays the logic facing.
	sprite.rotation = -rotation
	if turret_sprite != null:
		turret_sprite.rotation = -rotation
	if shadow_sprite != null:
		shadow_sprite.rotation = -rotation


func _process(_delta: float) -> void:
	_update_tank_facing()


func apply_damage(amount: float, from_team: String, hit_pos: Vector2 = Vector2.ZERO, kind: String = "direct") -> bool:
	if dead or not active:
		return false
	if not Combat.teams_hostile(from_team, team):
		return false
	var real := amount * (1.0 - clampf(armor, 0.0, 0.8))
	real = _modify_damage(real, from_team, kind)
	if real <= 0.0:
		return false
	hp = maxf(0.0, hp - real)
	health_changed.emit(hp, max_hp)
	damaged.emit(real, hit_pos)
	_on_hit(real, hit_pos)
	if hp <= 0.0:
		die(from_team)
	return true


func heal(amount: float) -> void:
	if dead:
		return
	hp = minf(max_hp, hp + amount)
	health_changed.emit(hp, max_hp)


func die(_from_team: String = "") -> void:
	if dead:
		return
	dead = true
	active = false
	collision_layer = 0
	collision_mask = 0
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if sprite != null:
		sprite.visible = false
	if turret_sprite != null:
		turret_sprite.visible = false
	if shadow_sprite != null:
		shadow_sprite.visible = false
	if _muzzle != null:
		_muzzle.visible = false
	_on_death()
	died.emit(self)


func _physics_process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash -= delta
		var flash_col := Color(2.0, 0.7, 0.7) if _hit_flash > 0.0 else Color.WHITE
		if sprite != null:
			sprite.modulate = flash_col
		if turret_sprite != null:
			turret_sprite.modulate = flash_col
	if _muzzle_time > 0.0:
		_muzzle_time -= delta
		var idx := clampi(int((0.12 - _muzzle_time) / 0.03), 0, _muzzle_frames.size() - 1)
		if _muzzle_frames.size() > 0:
			_muzzle.texture = _muzzle_frames[idx]
		if _muzzle_time <= 0.0 and _muzzle != null:
			_muzzle.visible = false


func _flash_muzzle(local_pos: Vector2, rot: float, scale: float = 1.6) -> void:
	if _muzzle == null:
		return
	_muzzle.position = local_pos
	_muzzle.rotation = rot
	_muzzle.scale = Vector2(scale, scale)
	_muzzle.visible = true
	_muzzle_time = 0.12


func _on_hit(_amount: float, _hit_pos: Vector2) -> void:
	_hit_flash = 0.08


# --- overrides ---
func _modify_damage(amount: float, _from_team: String, _kind: String) -> float:
	return amount


func _on_death() -> void:
	pass
