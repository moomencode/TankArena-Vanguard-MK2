class_name PlayerTank
extends TankBase
## Player-controlled tank: movement, aiming, shooting, upgrades, pickups.

signal weapon_changed(weapon: WeaponData, ammo: int)
signal shield_changed(active: bool)
signal stats_changed

const TURN_SPEED := 9.0
const DEFAULT_SPEED := 170.0

var weapons: Array[WeaponData] = []
var weapon_index: int = 0
var ammo: Dictionary = {}
var fire_cooldown: float = 0.0
var damage_mult: float = 1.0
var fire_rate_mult: float = 1.0
var move_speed: float = DEFAULT_SPEED
var shield_timer: float = 0.0
var boost_timer: float = 0.0
var level_coins: int = 0
var kills: int = 0
var shots_fired: int = 0
var input_enabled: bool = true
var aim_dir: Vector2 = Vector2.RIGHT
# Touch input, written by HUD virtual joysticks.
var touch_move: Vector2 = Vector2.ZERO
var touch_aim: Vector2 = Vector2.ZERO
var touch_firing: bool = false
var using_touch: bool = false
var _shield_was_active: bool = false

# Aim mode: "manual" (Twin-Stick) or "assisted" (Auto-Aim).
var aim_mode: String = "manual"
var aim_sensitivity: float = 1.0
var touch_dead_zone: float = 0.15
var _auto_aim_target: Object = null
var _auto_aim_lock_timer: float = 0.0


func _ready() -> void:
	super._ready()
	team = "player"
	add_to_group("player")
	collision_layer = GameState.MASK_PLAYER
	collision_mask = GameState.MASK_WORLD | GameState.MASK_ENEMY | GameState.MASK_DESTRUCTIBLE
	if not has_node("CollisionShape2D"):
		var cs := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 18.0
		cs.shape = circle
		add_child(cs)
	_apply_upgrades()
	setup_tank_art("tank_player", visual_scale)
	health_changed.emit(hp, max_hp)
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		aim_mode = str(sm.get_aim_mode())
		if not sm.changed.is_connected(_on_aim_mode_changed):
			sm.changed.connect(_on_aim_mode_changed)


func _on_aim_mode_changed() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		aim_mode = str(sm.get_aim_mode())


func _up_level(id: String) -> int:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		return int(sm.get_upgrade_level(id))
	return 0


func _apply_upgrades() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	max_hp = float(Catalog.PLAYER_BASE.max_hp) + 25.0 * _up_level("max_hp")
	hp = max_hp
	damage_mult = 1.0 + 0.12 * _up_level("damage")
	fire_rate_mult = 1.0 + 0.10 * _up_level("reload")
	move_speed = float(Catalog.PLAYER_BASE.speed) * (1.0 + 0.08 * _up_level("speed"))
	armor = 0.07 * _up_level("armor")
	body_radius = float(Catalog.PLAYER_BASE.body_radius)
	# Weapons list (only unlocked ones)
	weapons.clear()
	ammo.clear()
	for id in Catalog.WEAPON_ORDER:
		var unlocked := true
		if sm != null:
			unlocked = bool(sm.is_weapon_unlocked(id))
		if unlocked:
			var w := Catalog.make_weapon(id)
			weapons.append(w)
			if w.ammo_max > 0:
				ammo[id] = w.ammo_max
	weapon_index = 0
	var sel := "standard"
	if sm != null:
		sel = str(sm.get_selected_weapon())
	for i in weapons.size():
		if weapons[i].id == sel:
			weapon_index = i
	# Body collision radius from the scene shape
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null and cs.shape is CircleShape2D:
		var c: CircleShape2D = cs.shape
		cs.shape = c.duplicate()
		(cs.shape as CircleShape2D).radius = body_radius


func current_weapon() -> WeaponData:
	if weapons.is_empty():
		return null
	return weapons[clampi(weapon_index, 0, weapons.size() - 1)]


func weapon_ammo(w: WeaponData) -> int:
	if w == null:
		return 0
	if w.ammo_max <= 0:
		return -1
	return int(ammo.get(w.id, 0))


func _facing_angle() -> float:
	return aim_dir.angle()


func current_speed() -> float:
	return move_speed


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - delta)
		if shield_timer <= 0.0 and _shield_was_active:
			_shield_was_active = false
			shield_changed.emit(false)
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
	if dead or not input_enabled:
		# Hybrid deceleration: smoothly bring velocity to zero when input stops.
		velocity = velocity.lerp(Vector2.ZERO, delta * 8.0)
		if velocity.length() < 2.0:
			velocity = Vector2.ZERO
		move_and_slide()
		return

	var kb_move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if kb_move.length() > 0.1 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		using_touch = false

	var move_vec := Vector2.ZERO
	if using_touch:
		move_vec = touch_move.limit_length(1.0)
	else:
		move_vec = kb_move.limit_length(1.0)

	# Hybrid movement: target velocity with deceleration for natural tank weight.
	var target_velocity := move_vec * current_speed()
	velocity = velocity.lerp(target_velocity, delta * 12.0)
	if move_vec.length() < 0.05:
		velocity = velocity.lerp(Vector2.ZERO, delta * 10.0)
	move_and_slide()

	# Aiming: manual twin-stick or assisted auto-aim.
	var desired := aim_dir
	if aim_mode == "assisted":
		desired = _update_auto_aim(delta)
	elif using_touch:
		if touch_aim.length() > touch_dead_zone:
			desired = touch_aim.normalized()
	elif not GameState.is_test_mode:
		var m := get_global_mouse_position() - global_position
		if m.length() > 4.0:
			desired = m.normalized()
	aim_dir = desired
	rotation = rotate_toward(rotation, aim_dir.angle() + PI * 0.5, TURN_SPEED * delta)

	var want_fire := false
	if using_touch:
		want_fire = touch_firing or touch_aim.length() > touch_dead_zone + 0.15
	elif not GameState.is_test_mode:
		want_fire = Input.is_action_pressed("fire")
	if want_fire and fire_cooldown <= 0.0:
		shoot()


func shoot() -> bool:
	## Fires the current weapon. Returns true when a shell was spawned.
	if dead or not active:
		return false
	var w := current_weapon()
	if w == null:
		return false
	if w.ammo_max > 0 and int(ammo.get(w.id, 0)) <= 0:
		_cycle_to_available()
		w = current_weapon()
		if w == null or (w.ammo_max > 0 and int(ammo.get(w.id, 0)) <= 0):
			weapon_changed.emit(w, weapon_ammo(w))
			return false
	var spread := deg_to_rad(w.spread_deg)
	var dir := aim_dir.rotated(randf_range(-spread, spread))
	var muzzle_dist := body_radius + 10.0
	var muzzle_pos := global_position + dir * muzzle_dist
	var cfg := {
		"team": "player",
		"damage": w.damage * damage_mult,
		"speed": w.projectile_speed,
		"texture_key": w.projectile_key,
		"scale": w.projectile_scale,
		"explosion_radius": w.explosion_radius,
		"source": self,
	}
	Projectile.fire(get_parent(), muzzle_pos, dir, cfg)
	if w.ammo_max > 0:
		ammo[w.id] = maxi(0, int(ammo.get(w.id, 0)) - 1)
	var rate := w.fire_rate * fire_rate_mult
	if boost_timer > 0.0:
		rate *= float(Catalog.PICKUP_VALUES["boost_multiplier"])
	fire_cooldown = 1.0 / maxf(0.05, rate)
	shots_fired += 1
	_flash_muzzle(Vector2(0, -muzzle_dist), 0.0, 1.3 * w.projectile_scale)
	AudioManager.play_sfx(w.sfx, 0.6)
	var cam := get_node_or_null("Camera")
	if cam != null and cam.has_method("shake"):
		cam.call("shake", 1.5, 0.08)
	weapon_changed.emit(w, weapon_ammo(w))
	return true


func toggle_weapon() -> void:
	_cycle_to_available(true)
	weapon_changed.emit(current_weapon(), weapon_ammo(current_weapon()))


func _cycle_to_available(force_next: bool = false) -> void:
	if weapons.size() <= 1:
		return
	var n := weapons.size()
	for step in range(1, n + 1):
		var idx := (weapon_index + step) % n
		var w := weapons[idx]
		if w.ammo_max > 0 and int(ammo.get(w.id, 0)) <= 0:
			continue
		weapon_index = idx
		return
	if not force_next:
		return


# --- Aim assist: Assisted Auto-Aim target selection ---

func _get_auto_aim_target() -> Object:
	var player_pos := global_position
	var w := current_weapon()
	if w == null:
		return null
	var attack_range := w.projectile_speed * 1.5  # effective engagement range
	var best: Object = null
	var best_score: float = -1.0
	var aim_angle := aim_dir.angle()

	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as EnemyTank
		if enemy == null or enemy.dead or not enemy.is_instance_valid():
			continue
		var to_enemy := enemy.global_position - player_pos
		var dist := to_enemy.length()
		if dist <= 0.0 or dist > attack_range:
			continue
		# Line of sight check: no walls between player and enemy.
		var space := get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(player_pos, enemy.global_position, GameState.MASK_WORLD)
		q.exclude = [get_rid()]
		var res := space.intersect_ray(q)
		if not res.is_empty():
			continue
		# Score: prefer closer enemies and those near current aim angle.
		var angle_diff := absf(wrapf(aim_angle - to_enemy.angle(), -PI, PI))
		var dist_score := 1.0 - clampf(dist / attack_range, 0.0, 1.0)
		var angle_score := 1.0 - clampf(angle_diff / PI, 0.0, 1.0)
		var score := dist_score * 0.6 + angle_score * 0.4
		if score > best_score:
			best_score = score
			best = enemy
	return best


func _update_auto_aim(delta: float) -> Vector2:
	# Lock onto a target for a short time to prevent rapid target switching.
	if _auto_aim_lock_timer > 0.0 and _auto_aim_target != null and is_instance_valid(_auto_aim_target):
		var enemy := _auto_aim_target as EnemyTank
		if not enemy.dead:
			var to_target := enemy.global_position - global_position
			if to_target.length() > 0.0:
				_auto_aim_lock_timer -= delta
				return to_target.normalized()
	_auto_aim_target = null
	_auto_aim_lock_timer = 0.0

	var target := _get_auto_aim_target()
	if target != null:
		_auto_aim_target = target
		_auto_aim_lock_timer = 0.8  # seconds of target lock
		var to_target := (target as Node2D).global_position - global_position
		if to_target.length() > 0.0:
			return to_target.normalized()
	return aim_dir


func _modify_damage(amount: float, _from_team: String, _kind: String) -> float:
	if shield_timer > 0.0:
		amount *= (1.0 - float(Catalog.PICKUP_VALUES["shield_reduction"]))
	return amount


func _on_hit(_amount: float, _hit_pos: Vector2) -> void:
	super._on_hit(_amount, _hit_pos)
	AudioManager.play_sfx("hurt", 0.5)


func collect_pickup(kind: String) -> void:
	if dead:
		return
	match kind:
		"health":
			heal(float(Catalog.PICKUP_VALUES["health"]))
		"ammo":
			for w in weapons:
				if w.ammo_max > 0:
					ammo[w.id] = w.ammo_max
			weapon_changed.emit(current_weapon(), weapon_ammo(current_weapon()))
		"shield":
			shield_timer = float(Catalog.PICKUP_VALUES["shield_time"])
			if not _shield_was_active:
				_shield_was_active = true
				shield_changed.emit(true)
		"boost":
			boost_timer = float(Catalog.PICKUP_VALUES["boost_time"])
		"coin":
			level_coins += int(Catalog.PICKUP_VALUES["coin"])
		"gem":
			level_coins += int(Catalog.PICKUP_VALUES["gem"])
	stats_changed.emit()


func _on_death() -> void:
	ExplosionFx.spawn(get_parent(), global_position, 1.5)
	AudioManager.play_sfx("explosion", 0.9)
	var cam := get_node_or_null("Camera")
	if cam != null and cam.has_method("shake"):
		cam.call("shake", 6.0, 0.35)
