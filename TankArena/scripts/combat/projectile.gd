class_name Projectile
extends Area2D
## Shell that flies straight, hits the first valid body and applies damage once.

signal impact(target: Object, pos: Vector2)

var team: String = "player"          # "player" | "enemy"
var damage: float = 20.0
var speed: float = 420.0
var direction: Vector2 = Vector2.RIGHT
var max_distance: float = 900.0
var explosion_radius: float = 0.0
var source: Node = null
var source_id: int = 0
var _spent: bool = false
var _travelled: float = 0.0
var _trail: Line2D = null
var _glow: Sprite2D = null
var _glow_col: Color = Color(1.0, 0.82, 0.45)


static func fire(parent: Node, pos: Vector2, dir: Vector2, cfg: Dictionary) -> Projectile:
	var p: Projectile = load("res://scenes/projectiles/Projectile.tscn").instantiate()
	p.team = str(cfg.get("team", "player"))
	p.damage = float(cfg.get("damage", 20.0))
	p.speed = float(cfg.get("speed", 420.0))
	p.direction = dir.normalized()
	p.max_distance = float(cfg.get("max_distance", 900.0))
	p.explosion_radius = float(cfg.get("explosion_radius", 0.0))
	p.source = cfg.get("source", null)
	p.set_meta("texture_key", str(cfg.get("texture_key", "shell_player")))
	p.set_meta("scale", float(cfg.get("scale", 1.0)))
	p.set_meta("color", cfg.get("color", Color(1, 1, 1)))
	p.global_position = pos
	if parent != null and parent.is_inside_tree():
		parent.add_child(p)
		p.global_position = pos
	return p


func _ready() -> void:
	z_index = 10
	monitoring = true
	collision_layer = GameState.MASK_PLAYER_SHOT if team == "player" else GameState.MASK_ENEMY_SHOT
	if team == "player":
		collision_mask = GameState.MASK_WORLD | GameState.MASK_ENEMY | GameState.MASK_DESTRUCTIBLE
	else:
		collision_mask = GameState.MASK_WORLD | GameState.MASK_PLAYER | GameState.MASK_DESTRUCTIBLE
	if source != null:
		source_id = source.get_instance_id()

	var tex := AssetRegistry.tex(str(get_meta("texture_key", "shell_player")))
	if tex != null:
		var s := Sprite2D.new()
		s.texture = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.rotation = direction.angle() + PI * 0.5
		var sc := float(get_meta("scale", 1.0))
		s.scale = Vector2(sc, sc)
		add_child(s)
		var key := str(get_meta("texture_key", "shell_player"))
		if key == "shell_rapid":
			_glow_col = Color(0.45, 0.80, 1.0)
		elif key == "shell_boss":
			_glow_col = Color(1.0, 0.42, 0.28)
		elif team == "enemy":
			_glow_col = Color(1.0, 0.62, 0.35)
		# soft additive glow behind the shell
		_glow = Sprite2D.new()
		_glow.name = "Glow"
		_glow.texture = AssetRegistry.tex("glow")
		_glow.material = AssetRegistry.additive_material()
		_glow.modulate = Color(_glow_col.r, _glow_col.g, _glow_col.b, 0.75)
		_glow.scale = Vector2(0.55, 0.55) * sc
		_glow.z_index = -1
		add_child(_glow)
		# glowing tail (world-space line that fades out)
		_trail = Line2D.new()
		_trail.name = "Trail"
		_trail.top_level = true
		_trail.width = 5.0 * sc
		_trail.default_color = Color(_glow_col.r, _glow_col.g, _glow_col.b, 0.85)
		_trail.joint_mode = Line2D.LINE_JOINT_ROUND
		_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
		_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
		grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		_trail.gradient = grad
		_trail.material = AssetRegistry.additive_material()
		_trail.z_index = -1
		add_child(_trail)
		_trail.add_point(global_position)
		_trail.add_point(global_position)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0 * maxf(0.8, float(get_meta("scale", 1.0)))
	shape.shape = circle
	add_child(shape)

	body_entered.connect(_on_body_entered)
	rotation = direction.angle() + PI * 0.5


func _physics_process(delta: float) -> void:
	if _spent:
		return
	var step := speed * delta
	global_position += direction * step
	_travelled += step
	if _trail != null and is_instance_valid(_trail):
		_trail.add_point(global_position, 0)
		while _trail.get_point_count() > 7:
			_trail.remove_point(_trail.get_point_count() - 1)
	if _glow != null:
		_glow.rotation = -rotation
	if _travelled >= max_distance:
		_despawn(false)


func _on_body_entered(body: Node) -> void:
	if _spent or body == null:
		return
	if body.get_instance_id() == source_id:
		return
	# Friendly tanks are ignored (no friendly fire); other physics bodies (walls) block the shell.
	if body.has_method("apply_damage"):
		var body_team: Variant = body.get("team")
		if typeof(body_team) == TYPE_STRING and not Combat.teams_hostile(team, str(body_team)):
			return
		_hit(body)
	else:
		_hit(null)


func _hit(target: Node) -> void:
	if _spent:
		return
	_spent = true
	set_deferred("monitoring", false)
	var hit_pos := global_position
	if target != null:
		target.call("apply_damage", damage, team, hit_pos, "direct")
	if explosion_radius > 0.0:
		ExplosionFx.spawn(get_parent(), hit_pos, explosion_radius, 0.7)
		var excl: Array = [get_instance_id(), source_id]
		if target != null:
			excl.append(target.get_instance_id())
		Combat.explode(self, hit_pos, explosion_radius, damage * 0.5, team, excl)
		AudioManager.play_sfx("small_explosion", 0.7)
	else:
		ExplosionFx.spawn_impact(get_parent(), hit_pos)
		AudioManager.play_sfx("hit", 0.45)
	impact.emit(target, hit_pos)
	queue_free()


func _despawn(with_fx: bool = true) -> void:
	if _spent:
		return
	_spent = true
	if with_fx:
		ExplosionFx.spawn_impact(get_parent(), global_position)
	queue_free()
