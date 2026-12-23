class_name EnemyTank
extends TankBase
## Enemy tank AI: idle -> detect -> chase (AStarGrid path) -> attack. Bosses use extra attack patterns.

class HealthBar extends Node2D:
	var ratio: float = 1.0
	var bar_w: float = 34.0
	func _draw() -> void:
		var w := bar_w
		var h := 5.0
		draw_rect(Rect2(-w * 0.5 - 1.5, -h * 0.5 - 1.5, w + 3.0, h + 3.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-w * 0.5 - 0.5, -h * 0.5 - 0.5, w + 1.0, h + 1.0), Color(0.2, 0.05, 0.05, 1.0))
		if ratio > 0.0:
			draw_rect(Rect2(-w * 0.5, -h * 0.5, w * clampf(ratio, 0.0, 1.0), h), Color(0.90, 0.16, 0.13))
			draw_rect(Rect2(-w * 0.5, -h * 0.5, w * clampf(ratio, 0.0, 1.0), 1.5), Color(1.0, 0.48, 0.38))

var data: EnemyData
var level: Node = null
var hp_mult: float = 1.0
var damage_mult: float = 1.0
var target: TankBase = null
var alerted: bool = false
var state: String = "idle"
var fire_cooldown: float = 0.0
var path: PackedVector2Array = PackedVector2Array()
var path_timer: float = 0.0
var path_goal: Vector2 = Vector2.ZERO
var stuck_timer: float = 0.0
var _repath_nudge: float = 0.0
# Boss state
var phase: int = 1
var attack_timer: float = 1.2
var charge_time: float = 0.0
var charge_dir: Vector2 = Vector2.ZERO
var contact_cooldown: float = 0.0
var burst_left: int = 0
var burst_timer: float = 0.0
var pattern_toggle: int = 0
var _hp_bar: HealthBar = null
# Behavior differentiation
var _zigzag_timer: float = 0.0
var _zigzag_dir: float = 1.0
var _heavy_pausing: bool = false


func setup(enemy_data: EnemyData, level_ref: Node, hp_multiplier: float = 1.0, dmg_multiplier: float = 1.0) -> void:
	data = enemy_data
	level = level_ref
	hp_mult = hp_multiplier
	damage_mult = dmg_multiplier


func _ready() -> void:
	if data == null:
		data = Catalog.make_enemy("normal")
	super._ready()
	team = "enemy"
	add_to_group("enemies")
	collision_layer = GameState.MASK_ENEMY
	collision_mask = GameState.MASK_WORLD | GameState.MASK_PLAYER | GameState.MASK_ENEMY | GameState.MASK_DESTRUCTIBLE
	max_hp = data.max_hp * hp_mult
	hp = max_hp
	armor = data.armor
	body_radius = data.body_radius
	visual_scale = data.visual_scale
	setup_tank_art(data.sprite_key, visual_scale)
	if not data.is_boss:
		_hp_bar = HealthBar.new()
		_hp_bar.name = "HealthBar"
		_hp_bar.z_index = 3
		_hp_bar.position = Vector2(0, -(30.0 * visual_scale))
		add_child(_hp_bar)
		health_changed.connect(_on_hp_bar)
		var r0 := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		_hp_bar.ratio = r0
		_hp_bar.queue_redraw()
	if not has_node("CollisionShape2D"):
		var cs := CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = body_radius
		cs.shape = circle
		add_child(cs)
	else:
		var cs2 := get_node("CollisionShape2D") as CollisionShape2D
		if cs2.shape is CircleShape2D:
			var c: CircleShape2D = cs2.shape
			cs2.shape = c.duplicate()
			(cs2.shape as CircleShape2D).radius = body_radius
	if data.is_boss:
		alerted = true
	rotation = PI


func _on_hp_bar(cur: float, mx: float) -> void:
	if _hp_bar == null:
		return
	_hp_bar.ratio = clampf(cur / maxf(1.0, mx), 0.0, 1.0)
	_hp_bar.queue_redraw()


func _process(_delta: float) -> void:
	if _hp_bar != null and is_instance_valid(_hp_bar):
		_hp_bar.rotation = -rotation


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or not active:
		velocity = Vector2.ZERO
		return
	if level != null and bool(level.get("finished")):
		velocity = Vector2.ZERO
		return
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if target == null or not is_instance_valid(target) or target.dead:
		target = _find_player()
		if target == null:
			velocity = Vector2.ZERO
			return
	var to_target: Vector2 = target.global_position - global_position
	var dist: float = to_target.length()
	var want_angle: float = to_target.angle() + PI * 0.5
	if data.is_boss:
		_boss_process(delta, dist, to_target, want_angle)
		return
	if not alerted:
		var los0 := _has_los(target.global_position)
		if dist <= data.detect_range and (los0 or dist <= data.detect_range * 0.5):
			alerted = true
	if not alerted:
		velocity = Vector2.ZERO
		state = "idle"
		return
	var los := _has_los(target.global_position)
	var in_attack: bool = dist <= data.attack_range and los
	# Keep-distance types retreat first: their attack range is wider than keep_distance,
	# so the attack branch would otherwise always win and retreat would never run.
	if data.keep_distance > 0.0 and dist < data.keep_distance * 0.7 and los:
		state = "retreat"
		var away := -to_target.normalized()
		rotation = rotate_toward(rotation, away.angle() + PI * 0.5, 5.0 * delta)
		velocity = away * data.speed
		path = PackedVector2Array()
		move_and_slide()
	elif in_attack:
		state = "attack"
		rotation = rotate_toward(rotation, want_angle, 7.0 * delta)
		velocity = Vector2.ZERO
		path = PackedVector2Array()
		if fire_cooldown <= 0.0:
			_shoot_at(target.global_position)
		move_and_slide()
	else:
		state = "chase"
		# Behavior differentiation during chase.
		if data.id == "fast":
			# Scout/Chaser: zigzag movement to pressure the player. Alternate the weave
			# side on a fixed cadence so the heading really reverses (not just jitters).
			_zigzag_timer -= delta
			if _zigzag_timer <= 0.0:
				_zigzag_timer = 0.3
				_zigzag_dir = -_zigzag_dir
			var chase_dir := _follow_path_with_zigzag(delta, to_target)
			velocity = chase_dir * data.speed * 1.1
			rotation = rotate_toward(rotation, chase_dir.angle() + PI * 0.5, 7.0 * delta)
			move_and_slide()
		elif data.id == "heavy":
			# Heavy Tank: slower, more deliberate chase, stops to aim in short cycles.
			_zigzag_timer -= delta
			if _zigzag_timer <= 0.0:
				_heavy_pausing = not _heavy_pausing
				_zigzag_timer = 0.3 if _heavy_pausing else 0.35
			if _heavy_pausing:
				velocity = Vector2.ZERO
				rotation = rotate_toward(rotation, want_angle, 4.0 * delta)
			else:
				var chase_dir := _follow_path_simple(delta, to_target)
				velocity = chase_dir * data.speed * 0.85
				rotation = rotate_toward(rotation, chase_dir.angle() + PI * 0.5, 5.0 * delta)
			move_and_slide()
		else:
			# Normal / Ranged: standard chase.
			_follow_path(delta)


func _find_player() -> TankBase:
	var p := get_tree().get_first_node_in_group("player")
	if p is TankBase and not (p as TankBase).dead:
		return p as TankBase
	return null


func _has_los(target_pos: Vector2) -> bool:
	if level == null:
		return true
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters2D.create(global_position, target_pos, GameState.MASK_WORLD)
	q.exclude = [get_rid()]
	var res := space.intersect_ray(q)
	return res.is_empty()


func _follow_path(delta: float) -> void:
	if level == null:
		velocity = Vector2.ZERO
		return
	path_timer -= delta
	if path.is_empty() or path_timer <= 0.0 or path_goal.distance_to(target.global_position) > 72.0:
		path = level.call("get_path_points", global_position, target.global_position)
		path_timer = 0.55
		path_goal = target.global_position
	while path.size() > 0 and global_position.distance_to(path[0]) < 14.0:
		path.remove_at(0)
	if path.size() > 0:
		var next_pt: Vector2 = path[0]
		var dir := (next_pt - global_position).normalized()
		if _repath_nudge > 0.0:
			_repath_nudge -= delta
			dir = dir.rotated(0.5 * signf(float(get_instance_id() % 7) - 3.0))
		velocity = dir * data.speed
		rotation = rotate_toward(rotation, dir.angle() + PI * 0.5, 6.0 * delta)
	else:
		velocity = Vector2.ZERO
	if velocity.length() > 10.0 and get_real_velocity().length() < 8.0:
		stuck_timer += delta
		if stuck_timer > 1.0:
			stuck_timer = 0.0
			path = PackedVector2Array()
			_repath_nudge = 0.5
	else:
		stuck_timer = 0.0
	move_and_slide()


# Scout/Chaser: zigzag movement during chase.
func _follow_path_with_zigzag(delta: float, to_target: Vector2) -> Vector2:
	if level == null:
		return Vector2.ZERO
	path_timer -= delta
	if path.is_empty() or path_timer <= 0.0 or path_goal.distance_to(target.global_position) > 72.0:
		path = level.call("get_path_points", global_position, target.global_position)
		path_timer = 0.55
		path_goal = target.global_position
	while path.size() > 0 and global_position.distance_to(path[0]) < 14.0:
		path.remove_at(0)
	if path.size() > 0:
		var next_pt: Vector2 = path[0]
		var dir := (next_pt - global_position).normalized()
		# Apply zigzag offset.
		var perp := Vector2(-dir.y, dir.x)
		dir = (dir + perp * _zigzag_dir * 1.25).normalized()
		if _repath_nudge > 0.0:
			_repath_nudge -= delta
			dir = dir.rotated(0.5 * signf(float(get_instance_id() % 7) - 3.0))
		return dir
	return Vector2.ZERO


# Heavy Tank: simpler, slower chase with aim pauses.
func _follow_path_simple(delta: float, to_target: Vector2) -> Vector2:
	if level == null:
		return Vector2.ZERO
	path_timer -= delta
	if path.is_empty() or path_timer <= 0.0 or path_goal.distance_to(target.global_position) > 72.0:
		path = level.call("get_path_points", global_position, target.global_position)
		path_timer = 0.8
		path_goal = target.global_position
	while path.size() > 0 and global_position.distance_to(path[0]) < 14.0:
		path.remove_at(0)
	if path.size() > 0:
		var next_pt: Vector2 = path[0]
		var dir := (next_pt - global_position).normalized()
		if _repath_nudge > 0.0:
			_repath_nudge -= delta
			dir = dir.rotated(0.5 * signf(float(get_instance_id() % 7) - 3.0))
		return dir
	return Vector2.ZERO


func _shoot_at(target_pos: Vector2, spread_rad: float = 0.07) -> void:
	var base_dir := (target_pos - global_position).normalized()
	var dir := base_dir.rotated(randf_range(-spread_rad, spread_rad))
	var muzzle := global_position + dir * (body_radius + 12.0)
	Projectile.fire(get_parent(), muzzle, dir, {
		"team": "enemy",
		"damage": data.damage * damage_mult,
		"speed": data.projectile_speed,
		"texture_key": data.projectile_key,
		"scale": data.projectile_scale,
		"source": self,
	})
	fire_cooldown = 1.0 / maxf(0.05, data.fire_rate)
	_flash_muzzle(Vector2(0, -(body_radius + 12.0)), 0.0, 1.0)
	AudioManager.play_sfx("enemy_shoot", 0.3)


# --- Boss behaviour ---

func _boss_process(delta: float, dist: float, to_target: Vector2, want_angle: float) -> void:
	alerted = true
	contact_cooldown = maxf(0.0, contact_cooldown - delta)
	if phase == 1 and hp <= max_hp * 0.5:
		phase = 2
		attack_timer = 0.5
		burst_left = 0
		charge_time = 0.0
		ExplosionFx.spawn(get_parent(), global_position, 1.2)
		AudioManager.play_sfx("explosion", 0.6)
	if charge_time > 0.0:
		charge_time -= delta
		velocity = charge_dir * data.speed * (3.0 if phase == 1 else 3.8)
		rotation = rotate_toward(rotation, charge_dir.angle() + PI * 0.5, 9.0 * delta)
		move_and_slide()
		if contact_cooldown <= 0.0 and global_position.distance_to(target.global_position) <= body_radius + target.body_radius + 10.0:
			if target.apply_damage(data.damage * 1.2 * damage_mult, team, target.global_position, "charge"):
				contact_cooldown = 0.8
		if charge_time <= 0.0:
			attack_timer = 0.9 if phase == 2 else 1.3
		return
	if burst_left > 0:
		burst_timer -= delta
		velocity = Vector2.ZERO
		rotation = rotate_toward(rotation, want_angle, 8.0 * delta)
		move_and_slide()
		if burst_timer <= 0.0:
			burst_left -= 1
			_fire_fan(3 if phase == 1 else 5, 0.24)
			burst_timer = 0.34
		return
	attack_timer -= delta
	if attack_timer <= 0.0:
		pattern_toggle += 1
		var los_c := _has_los(target.global_position)
		# Alternate: fan volley, then charge (melee rush), then fan again...
		var do_charge := los_c and pattern_toggle % 2 == 0 and dist < 520.0
		if do_charge:
			charge_dir = to_target.normalized()
			charge_time = 0.72
			contact_cooldown = 0.2
			attack_timer = 0.0
		else:
			burst_left = 1 if phase == 1 else 2
			burst_timer = 0.08
			attack_timer = 2.6 if phase == 1 else 1.8
		return
	var los := _has_los(target.global_position)
	if dist > data.attack_range * 0.85 or not los:
		_follow_path(delta)
	else:
		velocity = Vector2.ZERO
		rotation = rotate_toward(rotation, want_angle, 4.0 * delta)
		move_and_slide()


func _fire_fan(count: int, step_rad: float) -> void:
	var base_dir := (target.global_position - global_position).normalized()
	var start := -0.5 * step_rad * float(count - 1)
	for i in count:
		var dir := base_dir.rotated(start + float(i) * step_rad)
		Projectile.fire(get_parent(), global_position + dir * (body_radius + 14.0), dir, {
			"team": "enemy",
			"damage": data.damage * damage_mult,
			"speed": data.projectile_speed,
			"texture_key": data.projectile_key,
			"scale": data.projectile_scale,
			"source": self,
		})
	AudioManager.play_sfx("enemy_shoot", 0.6)


func _on_death() -> void:
	if _hp_bar != null:
		_hp_bar.visible = false
	var fx_scale := 1.8 if data.is_boss else 0.95
	ExplosionFx.spawn(get_parent(), global_position, fx_scale)
	AudioManager.play_sfx("explosion", 0.85)
	if data.is_boss and level != null and level.has_method("on_boss_died"):
		level.call("on_boss_died", self)
	if level != null and level.has_method("on_enemy_killed"):
		level.call("on_enemy_killed", self)
	_cleanup_after_death()


func _cleanup_after_death() -> void:
	## Remove the wreck after the explosion effect has played.
	await get_tree().create_timer(0.6, false).timeout
	if is_instance_valid(self):
		queue_free()
