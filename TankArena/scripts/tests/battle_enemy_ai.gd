class_name BattleEnemyAI
extends EnemyChassisController
## Phase 6 battle AI for the ten enemy chassis variants.
## Extends the existing EnemyChassisController (movement, turret, cannon) and adds battle
## behaviour driven by a per-variant profile: detect the player, move to a combat position around
## the player using the arena AStarGrid2D navigation, keep the turret aimed, fire, and reposition
## after a block or a stuck reverse. The ten enemy scenes are instanced unchanged; only the
## script of each battle instance is swapped to this subclass at runtime.

signal health_changed(hp: float, max_hp: float)

var enemy_index: int = 0
var profile: Dictionary = {}
var player: Node3D = null
var arena: Node = null
var battle: Node = null
var hp: float = 80.0
var max_hp: float = 80.0
var dead: bool = false
var shots_fired: int = 0
var hits_scored: int = 0
var damage_dealt: float = 0.0
var detected_time: float = 0.0
var state_name: String = "advance"
var label_pixel_size: float = 0.0075

var _fire_timer: float = 0.0
var _los_timer: float = 0.0
var _has_los: bool = false
var _anchor: Vector3 = Vector3.ZERO
var _anchor_timer: float = 0.0
var _pending_new_anchor: bool = false
var _flank_dir: float = 1.0
var _orbit_angle: float = 0.0
var _muzzle_len: float = 2.4
var _label: Label3D = null
var _detect_timer: float = 0.0
var _detected: bool = false
var _reposition_count: int = 0
var _reverse_count: int = 0
var _last_reverse_time: float = 0.0
var _aligned_time: float = 0.0
var _min_aim_err: float = 180.0
var _max_turret_yaw: float = 0.0
var _max_cannon_elev: float = 0.0
var _min_cannon_elev: float = 100.0
var _los_lost_time: float = 0.0
var _nav_requests: int = 0
var _initialized: bool = false


func configure(variant: Dictionary, p_profile: Dictionary, p_player: Node3D, p_arena: Node, p_battle: Node, idx: int) -> void:
	profile = p_profile
	player = p_player
	arena = p_arena
	battle = p_battle
	enemy_index = idx
	# re-apply the chassis parameters from the catalog (the scene values match these)
	variant_id = str(variant.get("id", variant_id))
	display_name = str(variant.get("name", display_name))
	max_forward_speed = float(variant.get("max_forward_speed", max_forward_speed))
	max_reverse_speed = float(variant.get("max_reverse_speed", max_reverse_speed))
	acceleration = float(variant.get("acceleration", acceleration))
	braking = float(variant.get("braking", braking))
	turn_speed_deg = float(variant.get("turn_speed_deg", turn_speed_deg))
	turret_traverse_deg = float(variant.get("turret_traverse_deg", turret_traverse_deg))
	cannon_elev_rate_deg = float(variant.get("cannon_elev_rate_deg", cannon_elev_rate_deg))
	max_hp = float(p_profile.get("hp", 80.0))
	hp = max_hp
	_flank_dir = 1.0 if idx % 2 == 0 else -1.0
	_orbit_angle = PI + wrapf((float(idx) - 4.5) * 0.50, -2.5, 2.5)
	match str(p_profile.get("role", "line")):
		"flanker":
			_orbit_angle += 0.55 * _flank_dir
		"standoff":
			_orbit_angle += 0.30 * _flank_dir
		"hold":
			_orbit_angle -= 0.20 * _flank_dir
		_:
			pass


func _ready() -> void:
	super._ready()
	add_to_group("battle_enemy")
	_muzzle_len = BattleFx.muzzle_length(cannon_pivot)
	# The base controller computes cannon rotation as rest_x - elevation. The model rest pose is
	# 4 deg above the horizon; using 0 as the rest reference makes the base auto-aim produce the
	# correct absolute barrel pitch so the shells actually fly at the aim point (battle instance only).
	_cannon_rest_x = 0.0
	if cannon_pivot != null:
		cannon_pivot.rotation.x = 0.0
	turret_auto_aim = false
	autopilot_mode = "battle"
	nav_map = arena
	_fire_timer = randf_range(0.6, 2.0)
	_make_label()
	_anchor_timer = 0.0
	_initialized = true


func _make_label() -> void:
	_label = Label3D.new()
	_label.name = "HealthLabel"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = label_pixel_size
	_label.font_size = 56
	_label.outline_size = 16
	_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	_label.modulate = Color(1.0, 0.94, 0.78)
	_label.position = Vector3(0.0, 4.35, 0.0)
	_label.no_depth_test = false
	add_child(_label)
	_refresh_label()


func _refresh_label() -> void:
	if _label == null:
		return
	_label.text = "%s %d" % [str(profile.get("short", variant_id.to_upper())), int(ceil(hp))]


func _init_anchor_angle() -> void:
	pass


func _pick_anchor() -> void:
	if arena == null or player == null or not is_instance_valid(player):
		return
	var ppos: Vector3 = player.global_position
	var pref := float(profile.get("pref_range", 22.0))
	var best := Vector3.ZERO
	var found := false
	var best_free := Vector3.ZERO
	for attempt in 8:
		var offset := 0.0 if attempt == 0 else float((attempt + 1) / 2) * 0.42 * (1.0 if attempt % 2 == 1 else -1.0) * _flank_dir
		var a: float = _orbit_angle + offset
		var cand := ppos + Vector3(sin(a), 0.0, cos(a)) * pref
		if arena.has_method("nearest_walkable_world"):
			cand = arena.call("nearest_walkable_world", cand)
		if attempt == 0:
			best_free = cand
		if _los_between(cand + Vector3(0, 1.8, 0), ppos + Vector3(0, 1.4, 0)):
			best = cand
			found = true
			break
	if not found:
		best = best_free if best_free != Vector3.ZERO else ppos
	_anchor = Vector3(best.x, 0.0, best.z)
	_anchor_timer = float(profile.get("anchor_interval", 3.0)) * randf_range(0.85, 1.15)


func _los_between(from: Vector3, to: Vector3) -> bool:
	var world := get_world_3d()
	if world == null:
		return true
	var space := world.direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(from, to, EnemyChassisCatalog.LAYER_WORLD)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()


var _exclude: Array[RID] = []


func _check_los_to_player() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var from: Vector3 = (turret_pivot.global_position if turret_pivot != null else global_position + Vector3(0, 2.5, 0)) + Vector3(0, 0.4, 0)
	var to: Vector3 = player.global_position + Vector3(0.0, 1.4, 0.0)
	_exclude = [get_rid()]
	return _los_between(from, to)


func _aim_errors(target: Vector3) -> Vector2:
	if turret_pivot == null or cannon_pivot == null:
		return Vector2(180.0, 90.0)
	var to := target - turret_pivot.global_position
	var flat := Vector2(to.x, to.z).length()
	var want_local := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	var cur_local := wrapf(turret_pivot.rotation.y, -PI, PI)
	var yaw_err := absf(rad_to_deg(wrapf(want_local - cur_local, -PI, PI)))
	var want_elev := clampf(rad_to_deg(atan2(to.y, maxf(flat, 0.001))), cannon_min_elev_deg, cannon_max_elev_deg)
	var elev_err := absf(want_elev - cannon_elev_deg())
	return Vector2(yaw_err, elev_err)


func _cannon_ready_point() -> Vector3:
	return player.global_position + Vector3(0.0, 1.25, 0.0)


func _update_autopilot(delta: float) -> void:
	if dead:
		drive_input = 0.0
		steer_input = 0.0
		return
	# --- stuck recovery: reverse for a moment, then pick a new combat position
	if _reverse_time > 0.0:
		_reverse_time -= delta
		drive_input = -0.6
		steer_input = _reverse_steer
		if _reverse_time <= 0.0:
			_stuck_time = 0.0
			_path = PackedVector3Array()
			_path_timer = 0.0
			_pending_new_anchor = true
			_last_reverse_time = 0.0
		else:
			_last_reverse_time = _reverse_time
		_aim_only(delta)
		return
	_last_reverse_time = 0.0
	if player == null or not is_instance_valid(player):
		drive_input = 0.0
		steer_input = 0.0
		turret_auto_aim = false
		return
	var player_alive: bool = true
	var pa: Variant = player.get("alive")
	if pa != null:
		player_alive = bool(pa)
	if not player_alive:
		drive_input = 0.0
		steer_input = 0.0
		turret_auto_aim = false
		return

	var ppos: Vector3 = player.global_position + Vector3(0.0, 1.25, 0.0)
	var to_pl := ppos - global_position
	to_pl.y = 0.0
	var dist := to_pl.length()

	# --- detection (range + line of sight, refreshed 4x per second)
	_detect_timer -= delta
	if _detect_timer <= 0.0:
		_detect_timer = 0.22
		_los_timer += 0.22
		if _los_timer >= 0.22:
			_los_timer = 0.0
			_has_los = _check_los_to_player()
	var detect_range := float(profile.get("detect_range", 70.0))
	_detected = dist <= detect_range and (_has_los or dist <= detect_range * 0.55)
	if not _detected:
		# not detected yet: advance along the nav path toward the player's area and scan for it
		turret_auto_aim = false
		state_name = "search"
		var goal: Vector3 = player.global_position
		var sp := _nav_point(goal, delta)
		var to_sp := sp - global_position
		to_sp.y = 0.0
		if to_sp.length() > 0.5:
			var want_s := atan2(to_sp.x, to_sp.z)
			var diff_s := wrapf(want_s - rotation.y, -PI, PI)
			steer_input = clampf(diff_s / deg_to_rad(18.0), -1.0, 1.0)
			drive_input = 0.75 if absf(diff_s) < deg_to_rad(38.0) else 0.0
		else:
			drive_input = 0.0
			steer_input = 0.0
		_tick_stuck(delta)
		return
	detected_time += delta
	turret_auto_aim = true
	aim_point_world = ppos

	# --- aim telemetry
	var err := _aim_errors(ppos)
	_min_aim_err = minf(_min_aim_err, maxf(err.x, err.y))
	if turret_pivot != null:
		_max_turret_yaw = maxf(_max_turret_yaw, absf(turret_yaw_deg()))
	_max_cannon_elev = maxf(_max_cannon_elev, cannon_elev_deg())
	_min_cannon_elev = minf(_min_cannon_elev, cannon_elev_deg())

	# --- lost line of sight for a while -> move to a new firing position
	if _has_los:
		_los_lost_time = 0.0
	else:
		_los_lost_time += delta
		if _los_lost_time > 1.2:
			_los_lost_time = 0.0
			_pending_new_anchor = true

	# --- combat position around the player (flankers circle, others hold)
	var role := str(profile.get("role", "line"))
	if role == "flanker":
		_orbit_angle += _flank_dir * float(profile.get("orbit_speed", 0.13)) * delta
	_anchor_timer -= delta
	if _pending_new_anchor or _anchor_timer <= 0.0:
		_pending_new_anchor = false
		_pick_anchor()
		if _reposition_count <= 0 or role == "flanker":
			pass
	var anchor := _anchor
	var to_a := anchor - global_position
	to_a.y = 0.0
	var da := to_a.length()
	var min_keep := float(profile.get("keep_min_range", 6.0))
	var hold_radius := float(profile.get("hold_radius", 3.0))

	if dist < min_keep and _has_los:
		# --- too close: back straight away from the player
		drive_input = -1.0
		steer_input = 0.0
		state_name = "backoff"
	else:
		var steer_pt := _nav_point(anchor, delta)
		var to_pt := steer_pt - global_position
		to_pt.y = 0.0
		if to_pt.length() < 0.8:
			to_pt = to_a
		if da <= hold_radius:
			# hold position and face the player (hull pivot in place)
			drive_input = 0.0
			var want_yaw_p := atan2(to_pl.x, to_pl.z)
			var diff_p := wrapf(want_yaw_p - rotation.y, -PI, PI)
			steer_input = clampf(diff_p / deg_to_rad(40.0), -1.0, 1.0) if absf(diff_p) > deg_to_rad(12.0) else 0.0
			state_name = "engage"
		else:
			var want_yaw := atan2(to_pt.x, to_pt.z)
			var diff := wrapf(want_yaw - rotation.y, -PI, PI)
			steer_input = clampf(diff / deg_to_rad(18.0), -1.0, 1.0)
			drive_input = 1.0 if absf(diff) < deg_to_rad(38.0) else 0.0
			if da < 9.0:
				drive_input = minf(drive_input, clampf(da / 9.0, 0.35, 1.0))
			state_name = "advance" if dist > float(profile.get("pref_range", 22.0)) else "reposition"
	_tick_stuck(delta)
	if _reverse_time > 0.0 and _last_reverse_time <= 0.0:
		_reverse_count += 1

	# --- firing
	_fire_timer -= delta
	var aligned: bool = err.x <= float(profile.get("aim_yaw_tol", 4.5)) and err.y <= 6.5
	if aligned:
		_aligned_time += delta
	var fire_range := float(profile.get("fire_range", 50.0))
	if _fire_timer <= 0.0 and _has_los and aligned and dist <= fire_range and dist >= 4.0:
		_fire()


func _aim_only(delta: float) -> void:
	if player != null and is_instance_valid(player) and turret_pivot != null:
		turret_auto_aim = true
		aim_point_world = player.global_position + Vector3(0.0, 1.25, 0.0)
	if _fire_timer > 0.0:
		_fire_timer -= delta


func _nav_point(target: Vector3, delta: float) -> Vector3:
	## Same idea as the base controller: follow the AStarGrid2D path from the arena navigation.
	if nav_map == null or not nav_map.has_method("get_path_points"):
		return target
	_path_timer -= delta
	if _path.is_empty() or _path_timer <= 0.0 or _path_goal.distance_to(target) > 1.5:
		var pts: PackedVector3Array = nav_map.call("get_path_points", global_position, target)
		_nav_requests += 1
		_path = pts
		_path_timer = PATH_REPATH_INTERVAL
		_path_goal = target
	while _path.size() > 0:
		var p: Vector3 = _path[0]
		if Vector2(global_position.x - p.x, global_position.z - p.z).length() < 2.2:
			_path.remove_at(0)
		else:
			break
	if _path.size() > 0:
		return _path[0]
	return target


func _fire() -> bool:
	if dead or cannon_pivot == null:
		return false
	var dir := cannon_pivot.global_transform.basis.z.normalized()
	var muzzle := cannon_pivot.global_position + dir * _muzzle_len
	_fire_timer = float(profile.get("cooldown", 3.0)) * randf_range(0.88, 1.15)
	shots_fired += 1
	if battle != null and is_instance_valid(battle):
		battle.call("spawn_projectile", "enemy", muzzle, dir, float(profile.get("damage", 6.0)), self)
	return true


func muzzle_position() -> Vector3:
	if cannon_pivot == null:
		return global_position + Vector3(0, 2.6, 0)
	var dir := cannon_pivot.global_transform.basis.z.normalized()
	return cannon_pivot.global_position + dir * _muzzle_len


func is_targetable() -> bool:
	return not dead


func hit_radius_px() -> float:
	return 23.0


func notify_hit(_target: Object) -> void:
	hits_scored += 1
	damage_dealt += float(profile.get("damage", 6.0))


func apply_battle_damage(amount: float, hit_pos: Vector3, _source: Node) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	_refresh_label()
	health_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die(hit_pos)


func _die(hit_pos: Vector3) -> void:
	if dead:
		return
	dead = true
	drive_input = 0.0
	steer_input = 0.0
	velocity = Vector3.ZERO
	set_physics_process(false)
	collision_layer = EnemyChassisCatalog.LAYER_WORLD
	collision_mask = 0
	# wreck visual state: burnt materials, tilted turret, sunk hull, no label
	BattleFx.apply_burn(chassis_node)
	var tm := find_child("Temporary_Enemy_Turret", true, false) as Node3D
	BattleFx.apply_burn(tm)
	if turret_pivot != null:
		turret_pivot.rotation.z = deg_to_rad(8.0 if enemy_index % 2 == 0 else -8.0)
		turret_pivot.rotation.y = 0.55 if enemy_index % 2 == 0 else -0.5
	rotation.z = deg_to_rad(3.0 if enemy_index % 2 == 0 else -3.0)
	global_position.y -= 0.08
	if _label != null:
		_label.visible = false
	if battle != null and is_instance_valid(battle):
		battle.call("on_enemy_destroyed", self, hit_pos)


func status() -> Dictionary:
	var base := super.status()
	base["hp"] = snappedf(hp, 0.1)
	base["dead"] = dead
	base["state"] = state_name
	base["shots"] = shots_fired
	base["hits"] = hits_scored
	base["nav_requests"] = _nav_requests
	base["repositions"] = _reverse_count
	base["max_turret_yaw"] = snappedf(_max_turret_yaw, 0.1)
	base["min_aim_err"] = snappedf(_min_aim_err, 0.1)
	base["detected_time"] = snappedf(detected_time, 0.01)
	return base
