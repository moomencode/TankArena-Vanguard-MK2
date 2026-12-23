class_name BattleProjectile2D
extends Node2D
## Phase 6 (hybrid) temporary shell: a visible 2D shell sprite flying over the 2D map.
## Hits the first opposing tank (circle test) or a blocked map cell on its path.
## No 2D physics bodies are created; the map grid from level_01.json decides wall hits.

signal hit_target(target: Object, pos_px: Vector2, team: String)

var team: String = "player"
var damage: float = 10.0
var speed_px: float = 480.0
var direction: Vector2 = Vector2.RIGHT
var max_distance_px: float = 680.0
var source: Node = null
var tanks: Array = []
var nav: HybridMapNav = null
var travelled: float = 0.0
var _spent: bool = false
var _glow_col: Color = Color(1.0, 0.9, 0.6)


func _ready() -> void:
	z_index = 5
	_glow_col = Color(1.0, 0.9, 0.6) if team == "player" else Color(1.0, 0.6, 0.32)
	var tex: Texture2D = AssetRegistry.tex("shell_player" if team == "player" else "shell_enemy")
	if tex != null:
		var s := Sprite2D.new()
		s.name = "ShellSprite"
		s.texture = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.rotation = direction.angle() + PI * 0.5
		add_child(s)
	var gtex: Texture2D = AssetRegistry.tex("glow")
	if gtex != null:
		var glow := Sprite2D.new()
		glow.name = "ShellGlow"
		glow.texture = gtex
		glow.material = AssetRegistry.additive_material()
		glow.modulate = Color(_glow_col.r, _glow_col.g, _glow_col.b, 0.85)
		glow.scale = Vector2(0.62, 0.62)
		glow.z_index = -1
		add_child(glow)
	var trail := Line2D.new()
	trail.name = "Trail"
	trail.width = 5.0
	trail.default_color = Color(_glow_col.r, _glow_col.g, _glow_col.b, 0.85)
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	trail.gradient = grad
	trail.material = AssetRegistry.additive_material()
	trail.z_index = -1
	add_child(trail)
	trail.add_point(Vector2.ZERO)
	trail.add_point(-direction * 26.0)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	global_position += direction * speed_px * delta
	travelled += speed_px * delta
	# --- opposing tanks (circle test against the hull footprint)
	for t in tanks:
		if t == null or not is_instance_valid(t) or t == source:
			continue
		var t_team: Variant = t.get("team")
		if typeof(t_team) == TYPE_STRING and str(t_team) == team:
			continue
		if not bool(t.call("is_targetable")):
			continue
		var c := Vector2(t.global_position.x, t.global_position.z) * HybridMapNav.PX_PER_M
		var r: float = float(t.call("hit_radius_px"))
		if global_position.distance_to(c) <= r:
			_hit_tank(t)
			return
	# --- blocked map cell (wall / water / tree / rock / building / crate / barrel)
	if nav != null and nav.is_blocked_px(global_position):
		_hit_world(global_position)
		return
	if travelled >= max_distance_px:
		_spent = true
		queue_free()


func _hit_tank(t: Node) -> void:
	if _spent:
		return
	_spent = true
	var pos_px := global_position
	var pos3 := Vector3(pos_px.x / HybridMapNav.PX_PER_M, 1.0, pos_px.y / HybridMapNav.PX_PER_M)
	t.call("apply_battle_damage", damage, pos3, source)
	if source != null and is_instance_valid(source) and source.has_method("notify_hit"):
		source.call("notify_hit", t)
	hit_target.emit(t, pos_px, team)
	queue_free()


func _hit_world(pos_px: Vector2) -> void:
	if _spent:
		return
	_spent = true
	hit_target.emit(null, pos_px, team)
	queue_free()
