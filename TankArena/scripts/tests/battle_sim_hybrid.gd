extends Node2D
## Phase 6 (corrected) — Hybrid battle simulation: the EXISTING 2D map + the real 3D tank models.
##
## Scene: res://scenes/tests/Tank_Battle_Simulation.tscn
## Play:  godot --path TankArena res://scenes/tests/Tank_Battle_Simulation.tscn
## QA:    godot --path TankArena res://scenes/tests/Tank_Battle_Simulation.tscn -- \
##            --auto --qa-out=<dir> --sim-seconds=60 [--shots]
##
## Architecture (no production file is modified):
##  - Layer 0 (Node2D root): the production 2D map LevelRoot.tscn is instanced under MapRoot and
##    drawn by its own TileMapLayers / Sprite2D props. Its wave spawner is switched off and the
##    2D PlayerTank it creates is removed; a Camera2D follows the 3D player position.
##  - Layer 1 (CanvasLayer + transparent SubViewport): the 3D tanks only (original player GLB,
##    ten enemy chassis scenes incl. Heavy Revision 02, temporary enemy turret). An orthographic
##    top-down Camera3D is synchronised with the 2D Camera2D every frame: 3D world (x, z) metres
##    = 2D pixel / 10, so the 3D tanks sit exactly on the 2D map cells.
##  - Invisible 3D colliders derived from level_01.json let the tanks collide with the real 2D
##    map obstacles and boundaries. Combat FX / shells use the existing 2D ExplosionFx system.

const ENEMY_IDS: Array[String] = [
	"light", "medium", "heavy", "assault", "defender", "mobile", "artillery_style", "amphibious", "stealth", "support",
]
## Spawn cells in the open band of level_01 (rows 6..9, cols 6..16), metres on the 2D map grid.
const SPAWN_POSITIONS_M: Array[Vector3] = [
	Vector3(31.2, 0.0, 31.2), Vector3(45.6, 0.0, 45.6), Vector3(55.2, 0.0, 31.2), Vector3(36.0, 0.0, 40.8), Vector3(55.2, 0.0, 45.6),
	Vector3(69.6, 0.0, 31.2), Vector3(79.2, 0.0, 36.0), Vector3(45.6, 0.0, 36.0), Vector3(69.6, 0.0, 45.6), Vector3(64.8, 0.0, 40.8),
]
## 2D map 'P' cell (col 2, row 7): pixel (120, 360) -> metres (12.0, 36.0), facing east.
const PLAYER_SPAWN_M := Vector3(12.0, 0.0, 36.0)
const PLAYER_SPAWN_YAW_DEG := 90.0
const PLAYER_HP := 300.0
const DEFAULT_SIM_SECONDS := 75.0
const PX_PER_M := 10.0
## Straight top-down orthographic camera (same perspective as the 2D game). A tilted view would
## foreshorten ground depth and could not line up with the 2D map pixel-for-pixel.
const CAM_PITCH_DEG := 90.0
const CAM_HEIGHT := 80.0
const FOLLOW_ZOOM := 1.0
const OVERVIEW_ZOOM := 0.74
const PRODUCTION_MAP_SCENE := "res://scenes/levels/LevelRoot.tscn"
const MAP_LEVEL_ID := 1

## Fictional, simple battle profiles per enemy type, sized for the open band of level_01.
const ENEMY_PROFILES: Dictionary = {
	"light": {"short": "LIGHT", "role": "flanker", "hp": 45.0, "damage": 4.0, "cooldown": 2.2, "pref_range": 17.0, "keep_min_range": 6.0, "fire_range": 34.0, "detect_range": 55.0, "anchor_interval": 2.4, "orbit_speed": 0.17, "hold_radius": 2.5, "aim_yaw_tol": 5.0},
	"medium": {"short": "MEDIUM", "role": "line", "hp": 70.0, "damage": 6.0, "cooldown": 2.8, "pref_range": 15.0, "keep_min_range": 6.0, "fire_range": 36.0, "detect_range": 55.0, "anchor_interval": 2.6, "hold_radius": 2.5, "aim_yaw_tol": 4.5},
	"heavy": {"short": "HEAVY", "role": "line", "hp": 140.0, "damage": 10.0, "cooldown": 4.0, "pref_range": 12.0, "keep_min_range": 5.0, "fire_range": 36.0, "detect_range": 55.0, "anchor_interval": 2.8, "hold_radius": 2.5, "aim_yaw_tol": 4.5},
	"assault": {"short": "ASSAULT", "role": "line", "hp": 80.0, "damage": 6.0, "cooldown": 3.0, "pref_range": 10.0, "keep_min_range": 4.5, "fire_range": 34.0, "detect_range": 55.0, "anchor_interval": 2.2, "hold_radius": 2.0, "aim_yaw_tol": 5.0},
	"defender": {"short": "DEFENDER", "role": "hold", "hp": 115.0, "damage": 8.0, "cooldown": 3.4, "pref_range": 20.0, "keep_min_range": 7.0, "fire_range": 38.0, "detect_range": 55.0, "anchor_interval": 3.2, "hold_radius": 2.5, "aim_yaw_tol": 4.5},
	"mobile": {"short": "MOBILE", "role": "flanker", "hp": 45.0, "damage": 3.0, "cooldown": 2.0, "pref_range": 16.0, "keep_min_range": 6.0, "fire_range": 34.0, "detect_range": 58.0, "anchor_interval": 2.0, "orbit_speed": 0.22, "hold_radius": 3.0, "aim_yaw_tol": 5.0},
	"artillery_style": {"short": "ARTILLERY", "role": "standoff", "hp": 60.0, "damage": 11.0, "cooldown": 4.6, "pref_range": 28.0, "keep_min_range": 9.0, "fire_range": 42.0, "detect_range": 60.0, "anchor_interval": 3.4, "orbit_speed": 0.05, "hold_radius": 3.0, "aim_yaw_tol": 4.0},
	"amphibious": {"short": "AMPHIBIOUS", "role": "line", "hp": 85.0, "damage": 7.0, "cooldown": 3.2, "pref_range": 17.0, "keep_min_range": 6.0, "fire_range": 36.0, "detect_range": 55.0, "anchor_interval": 2.6, "hold_radius": 2.5, "aim_yaw_tol": 4.5},
	"stealth": {"short": "STEALTH", "role": "flanker", "hp": 75.0, "damage": 6.0, "cooldown": 3.0, "pref_range": 14.0, "keep_min_range": 6.0, "fire_range": 34.0, "detect_range": 52.0, "anchor_interval": 2.6, "orbit_speed": 0.11, "hold_radius": 2.5, "aim_yaw_tol": 4.5},
	"support": {"short": "SUPPORT", "role": "hold", "hp": 80.0, "damage": 4.0, "cooldown": 2.6, "pref_range": 22.0, "keep_min_range": 8.0, "fire_range": 38.0, "detect_range": 55.0, "anchor_interval": 3.0, "hold_radius": 2.5, "aim_yaw_tol": 4.5},
}

var nav: HybridMapNav = null
var map_root: Node2D = null
var map_level: Node2D = null
var effects2d: Node2D = null
var projectiles2d: Node2D = null
var shadows2d: Node2D = null
var map_camera: Camera2D = null

var sv_container: SubViewportContainer = null
var svp: SubViewport = null
var cam3d: Camera3D = null
var sun3d: DirectionalLight3D = null
var world_env3d: WorldEnvironment = null
var tanks_root: Node3D = null

var player: BattlePlayerTank = null
var enemies: Array[BattleEnemyAI] = []
var hud: BattleHud = null
var _shadows: Array[Sprite2D] = []

# --- args
var auto_mode: bool = false
var qa_out: String = ""
var sim_seconds: float = DEFAULT_SIM_SECONDS
var shots_enabled: bool = false
var _qa: bool = false

# --- battle state
var elapsed: float = 0.0
var battle_over: bool = false
var victory: bool = false
var camera_mode: String = "follow"
var stats: Dictionary = {}
var _min_player_hp: float = PLAYER_HP
var _events: Array = []
var _spawn_check: Dictionary = {}
var _spawn_checked: bool = false
var _motion_test: Dictionary = {}
var _motion_stage: int = 0
var _motion_t: float = 0.0
var _alignment_early: float = -1.0
var _alignment_max: float = -1.0
var _align_debug: Dictionary = {}
var _last_mouse_msec: int = -100000
var _auto_orbit_dir: float = 1.0
var _auto_toggle_timer: float = 0.0
var _hud_alive: int = -1
var _hud_destroyed: int = -1
var _hud_kills: int = -1
var _finished: bool = false
var _qa_end_time: float = -1.0
var _qa_failed: int = 0

# --- QA screenshots + perf
var _shots: Array = []
var _shot_plan: Array = []
var _shot_plan_index: int = 0
var _shot_busy: bool = false
var _event_shot_pending: String = ""
var _perf_frames: int = 0
var _perf_fps_sum: float = 0.0
var _perf_proc_sum: float = 0.0
var _perf_phys_sum: float = 0.0
var _perf_draw_calls: int = 0
var _perf_prims: int = 0
var _perf_nodes: int = 0
var _perf_vmem: float = 0.0


func _ready() -> void:
	_parse_args()
	_qa = qa_out != ""
	if _qa and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	BattleFx.reset_stats()
	nav = HybridMapNav.new(MAP_LEVEL_ID)
	nav.name = "HybridMapNav"
	add_child(nav)
	_build_2d_map()
	_setup_3d_viewport()
	_spawn_player_3d()
	_spawn_enemies_3d()
	hud = BattleHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.set_player_hp(player.hp, player.max_hp)
	hud.set_enemies(_alive_count(), enemies.size(), 0, 0)
	hud.set_camera_mode(camera_mode)
	hud.set_auto_mode(auto_mode)
	hud.set_message("Hybrid battle started — 10 enemy tanks vs the 3D player tank")
	player.health_changed.connect(_on_player_health)
	player.damaged.connect(_on_player_damaged)
	player.destroyed.connect(_on_player_destroyed)
	stats = {
		"player_shots": 0, "player_hits": 0, "player_tank_hits": 0,
		"enemy_shots": 0, "enemy_hits": 0, "enemy_tank_hits": 0,
		"destroyed": 0, "damage_taken": 0.0, "player_damage_dealt": 0.0,
		"world_impacts": 0,
	}
	if auto_mode:
		var t := 2.2
		var k := 0
		while t < sim_seconds + 8.0:
			_shot_plan.append([t, "map" if k % 2 == 0 else "follow"])
			t += 4.6
			k += 1
	AudioManager.play_music("music_battle")
	_snap_camera_mode("follow")
	print("HYBRID BATTLE READY map=%s cols=%d rows=%d player=%s enemies=%d auto=%s qa=%s out=%s" % [str(map_level != null), nav.cols, nav.rows, str(player != null), enemies.size(), str(auto_mode), str(_qa), qa_out])


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--auto":
			auto_mode = true
		elif a == "--shots":
			shots_enabled = true
		elif a.begins_with("--qa-out="):
			qa_out = a.substr(9)
		elif a.begins_with("--sim-seconds="):
			sim_seconds = float(a.substr(14))


# ------------------------------------------------------------------ 2D map (production LevelRoot)

func _build_2d_map() -> void:
	map_root = get_node("MapRoot") as Node2D
	var ps := load(PRODUCTION_MAP_SCENE) as PackedScene
	map_level = ps.instantiate() as Node2D
	map_level.name = "Level_01_ProductionMap_2D"
	map_root.add_child(map_level)
	# The production map script builds tiles + props in _ready. Switches its gameplay loop off:
	# no waves, no level completion. This instance only draws the original 2D map.
	map_level.set_process(false)
	map_level.set_physics_process(false)
	# remove the production 2D PlayerTank spawned by LevelRoot._ready (the 3D player replaces it)
	var p2d: Node = map_level.get("player") as Node
	if p2d != null and is_instance_valid(p2d):
		var par: Node = p2d.get_parent()
		if par != null:
			par.remove_child(p2d)
		p2d.queue_free()
		map_level.set("player", null)
	effects2d = map_level.get("effects_layer") as Node2D
	projectiles2d = map_level.get("projectiles_layer") as Node2D
	shadows2d = map_level.get("shadows_layer") as Node2D
	map_camera = get_node("MapCamera") as Camera2D
	map_camera.limit_left = 0
	map_camera.limit_top = 0
	map_camera.limit_right = int(nav.map_size_px().x)
	map_camera.limit_bottom = int(nav.map_size_px().y)
	map_camera.limit_smoothed = true
	map_camera.zoom = Vector2(FOLLOW_ZOOM, FOLLOW_ZOOM)
	map_camera.position = Vector2(PLAYER_SPAWN_M.x, PLAYER_SPAWN_M.z) * PX_PER_M
	map_camera.reset_smoothing()
	map_camera.make_current()


# ------------------------------------------------------------------ 3D layer (tanks only)

func _setup_3d_viewport() -> void:
	var layer := get_node("HybridLayer") as CanvasLayer
	sv_container = layer.get_node("ViewportContainer") as SubViewportContainer
	svp = layer.get_node("ViewportContainer/TankViewport") as SubViewport
	world_env3d = layer.get_node("ViewportContainer/TankViewport/WorldEnvironment") as WorldEnvironment
	sun3d = layer.get_node("ViewportContainer/TankViewport/Sun") as DirectionalLight3D
	cam3d = layer.get_node("ViewportContainer/TankViewport/MapCamera3D") as Camera3D
	tanks_root = layer.get_node("ViewportContainer/TankViewport/Tanks") as Node3D
	svp.transparent_bg = true
	svp.own_world_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if world_env3d != null:
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.88, 0.90, 0.93)
		env.ambient_light_energy = 1.05
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		world_env3d.environment = env
	if sun3d != null:
		sun3d.rotation_degrees = Vector3(-58.0, -32.0, 0.0)
		sun3d.light_color = Color(1.0, 0.96, 0.88)
		sun3d.light_energy = 1.3
		sun3d.shadow_enabled = false
	if cam3d != null:
		cam3d.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam3d.near = 0.1
		cam3d.far = 400.0
		cam3d.current = true
	# invisible 3D colliders mirroring the 2D map obstacles + boundaries
	var colliders := nav.build_colliders()
	tanks_root.add_child(colliders)


func _sync_cameras() -> void:
	## Straight top-down orthographic 3D camera locked to the 2D Camera2D view:
	## 3D metres (x, z) == 2D pixels (x, z) / 10, ortho vertical size = viewport height / (10 * zoom).
	## Screen mapping of a ground point is identical for the 2D map and the 3D tanks.
	if cam3d == null or map_camera == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if sv_container != null:
		sv_container.position = Vector2.ZERO
		sv_container.size = vp_size
	if svp != null and svp.size != Vector2i(vp_size):
		svp.size = Vector2i(vp_size)
	var center_px: Vector2 = map_camera.get_screen_center_position()
	var zoom: float = map_camera.zoom.x
	cam3d.size = vp_size.y / (zoom * PX_PER_M)
	var cx := center_px.x / PX_PER_M
	var cz := center_px.y / PX_PER_M
	cam3d.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90.0), 0.0, 0.0)), Vector3(cx, CAM_HEIGHT, cz))


func _snap_camera_mode(mode: String) -> void:
	if map_camera == null:
		return
	camera_mode = mode
	if mode == "map":
		map_camera.zoom = Vector2(OVERVIEW_ZOOM, OVERVIEW_ZOOM)
		map_camera.position = nav.map_size_px() * 0.5
	else:
		map_camera.zoom = Vector2(FOLLOW_ZOOM, FOLLOW_ZOOM)
		map_camera.position = _player_px()
	map_camera.reset_smoothing()
	if hud != null:
		hud.set_camera_mode(camera_mode)
	_sync_cameras()


func _toggle_camera() -> void:
	camera_mode = "map" if camera_mode == "follow" else "follow"
	if hud != null:
		hud.set_camera_mode(camera_mode)


func _update_camera_2d(delta: float) -> void:
	if map_camera == null or player == null:
		return
	var tz := Vector2(OVERVIEW_ZOOM, OVERVIEW_ZOOM) if camera_mode == "map" else Vector2(FOLLOW_ZOOM, FOLLOW_ZOOM)
	map_camera.zoom = map_camera.zoom.lerp(tz, clampf(delta * 4.0, 0.0, 1.0))
	if camera_mode == "map":
		map_camera.position = nav.map_size_px() * 0.5
	else:
		map_camera.position = _player_px()


func _player_px() -> Vector2:
	if player == null:
		return Vector2.ZERO
	return Vector2(player.global_position.x, player.global_position.z) * PX_PER_M


# ------------------------------------------------------------------ spawning

func _spawn_player_3d() -> void:
	player = BattlePlayerTank.new()
	player.name = "PlayerTank_3D"
	player.collision_layer = EnemyChassisCatalog.LAYER_PLAYER
	player.collision_mask = EnemyChassisCatalog.MASK_PLAYER
	player.max_hp = PLAYER_HP
	player.hp = PLAYER_HP
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(4.148, 1.9, 5.2)
	cs.shape = box
	cs.position = Vector3(0.0, 0.95, 0.0)
	player.add_child(cs)
	var model_scene := load(BattlePlayerTank.MODEL_PATH) as PackedScene
	if model_scene != null:
		var model := model_scene.instantiate()
		model.name = "Player_Tank_Model"
		player.add_child(model)
	player.position = PLAYER_SPAWN_M
	player.rotation.y = deg_to_rad(PLAYER_SPAWN_YAW_DEG)
	player.spawner = Callable(self, "spawn_projectile")
	# In auto (QA) mode the auto pilot is switched on after the turret/cannon motion test.
	player.auto_pilot = false
	player.input_enabled = not auto_mode
	tanks_root.add_child(player)
	_make_tank_shadow(player, 48.0, 58.0)


func _spawn_enemies_3d() -> void:
	for i in EnemyChassisCatalog.VARIANTS.size():
		var v: Dictionary = EnemyChassisCatalog.VARIANTS[i]
		var ps := load(str(v["scene"])) as PackedScene
		if ps == null:
			push_error("Hybrid battle: cannot load enemy scene " + str(v["scene"]))
			continue
		var inst := ps.instantiate()
		inst.set_script(BattleEnemyAI)
		var ai := inst as BattleEnemyAI
		if ai == null:
			push_error("Hybrid battle: enemy is not BattleEnemyAI: " + str(v["id"]))
			inst.queue_free()
			continue
		var id := str(v["id"])
		ai.label_pixel_size = 0.017
		ai.configure(v, ENEMY_PROFILES.get(id, {}), player, nav, self, i)
		var pos3: Vector3 = SPAWN_POSITIONS_M[i]
		pos3 = nav.nearest_walkable_world(pos3)
		var to_player := player.position - pos3
		var yaw := atan2(to_player.x, to_player.z)
		# start with the hull turned 38 degrees off the player so the turrets visibly slew to aim
		yaw += deg_to_rad(38.0 * (-1.0 if i % 2 == 0 else 1.0) * (1.0 if i < 5 else 0.6))
		ai.position = pos3
		ai.rotation.y = yaw
		tanks_root.add_child(ai)
		enemies.append(ai)
		var vlen: float = float((v.get("bounds", Vector3(4.2, 2.0, 5.2)) as Vector3).z)
		_make_tank_shadow(ai, 46.0, vlen * 10.0 + 4.0)


func _make_tank_shadow(tank: Node3D, width_px: float, length_px: float) -> void:
	var s := Sprite2D.new()
	s.name = "Tank2DShadow"
	var tex: Texture2D = AssetRegistry.tex("shadow")
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.modulate = Color(1.0, 1.0, 1.0, 0.42)
	var tw := float(tex.get_width()) if tex != null else 64.0
	var th := float(tex.get_height()) if tex != null else 32.0
	s.scale = Vector2(width_px / tw, length_px / th)
	s.set_meta("tank", tank)
	if shadows2d != null:
		shadows2d.add_child(s)
	else:
		map_root.add_child(s)
	_shadows.append(s)


func _alive_count() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			n += 1
	return n


func _all_tanks() -> Array:
	var arr: Array = []
	if player != null:
		arr.append(player)
	for e in enemies:
		if is_instance_valid(e):
			arr.append(e)
	return arr


# ------------------------------------------------------------------ combat

func spawn_projectile(team: String, pos3: Vector3, dir3: Vector3, damage: float, source: Node) -> BattleProjectile2D:
	var p := BattleProjectile2D.new()
	p.name = "Shell_%s" % team
	p.team = team
	p.damage = damage
	p.speed_px = 560.0 if team == "player" else 430.0
	p.max_distance_px = 700.0
	var px := Vector2(pos3.x, pos3.z) * PX_PER_M
	var dir2 := Vector2(dir3.x, dir3.z)
	if dir2.length() < 0.001:
		dir2 = Vector2.RIGHT
	p.direction = dir2.normalized()
	p.position = px
	p.source = source
	p.nav = nav
	p.tanks = _all_tanks()
	if projectiles2d != null:
		projectiles2d.add_child(p)
	else:
		map_root.add_child(p)
	p.hit_target.connect(_on_projectile_hit)
	if effects2d != null:
		BattleFx.muzzle_flash_2d(effects2d, px)
	if team == "player":
		AudioManager.play_sfx("shoot_heavy", 0.55)
		stats["player_shots"] = int(stats.get("player_shots", 0)) + 1
	else:
		AudioManager.play_sfx("enemy_shoot", 0.4)
		stats["enemy_shots"] = int(stats.get("enemy_shots", 0)) + 1
	return p


func _on_projectile_hit(target: Object, pos_px: Vector2, team: String) -> void:
	var hit_tank: bool = target != null and is_instance_valid(target) and target.has_method("apply_battle_damage")
	if team == "player":
		stats["player_hits"] = int(stats.get("player_hits", 0)) + 1
		if hit_tank:
			stats["player_tank_hits"] = int(stats.get("player_tank_hits", 0)) + 1
			stats["player_damage_dealt"] = float(stats.get("player_damage_dealt", 0.0)) + 35.0
		else:
			stats["world_impacts"] = int(stats.get("world_impacts", 0)) + 1
	else:
		stats["enemy_hits"] = int(stats.get("enemy_hits", 0)) + 1
		if hit_tank:
			stats["enemy_tank_hits"] = int(stats.get("enemy_tank_hits", 0)) + 1
		else:
			stats["world_impacts"] = int(stats.get("world_impacts", 0)) + 1
	if effects2d != null:
		BattleFx.impact_2d(effects2d, pos_px, not hit_tank)


func on_enemy_destroyed(enemy: BattleEnemyAI, _hit_pos: Vector3) -> void:
	if not is_instance_valid(enemy):
		return
	var px := Vector2(enemy.global_position.x, enemy.global_position.z) * PX_PER_M
	if effects2d != null:
		BattleFx.destruction_2d(effects2d, px, 1.7)
		_delayed_explosions(px)
	AudioManager.play_sfx("explosion", 0.85)
	stats["destroyed"] = int(stats.get("destroyed", 0)) + 1
	var alive := _alive_count()
	hud.set_message("%s destroyed  (%d left)" % [str(enemy.profile.get("short", enemy.variant_id.to_upper())), alive])
	_events.append({"t": snappedf(elapsed, 0.01), "event": "destroyed", "variant": enemy.variant_id, "px": [snappedf(px.x, 0.1), snappedf(px.y, 0.1)]})
	print("EVENT destroyed variant=%s t=%.2f alive=%d player_hp=%.0f" % [enemy.variant_id, elapsed, alive, player.hp])
	if _qa and shots_enabled and not _has_shot("event_first_destruction"):
		_event_shot_pending = "event_first_destruction"
	if alive <= 0 and not battle_over:
		_end_battle(true)


func _delayed_explosions(px: Vector2) -> void:
	for i in 2:
		await get_tree().create_timer(0.12 + 0.14 * float(i)).timeout
		if not is_inside_tree() or effects2d == null:
			return
		BattleFx.explosion_2d(effects2d, px + Vector2(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0)), 1.05)


func _on_player_health(hp: float, max_hp: float) -> void:
	_min_player_hp = minf(_min_player_hp, hp)
	if hud != null:
		hud.set_player_hp(hp, max_hp)


func _on_player_damaged(amount: float) -> void:
	stats["damage_taken"] = float(stats.get("damage_taken", 0.0)) + amount
	if hud != null:
		hud.flash_damage()
	AudioManager.play_sfx("hurt", 0.4)


func _on_player_destroyed() -> void:
	var px := _player_px()
	if effects2d != null:
		BattleFx.destruction_2d(effects2d, px, 1.9)
		_delayed_explosions(px)
	AudioManager.play_sfx("explosion", 0.9)
	_events.append({"t": snappedf(elapsed, 0.01), "event": "player_destroyed"})
	print("EVENT player_destroyed t=%.2f destroyed=%d" % [elapsed, int(stats.get("destroyed", 0))])
	_end_battle(false)


func _end_battle(won: bool) -> void:
	if battle_over:
		return
	battle_over = true
	victory = won
	_qa_end_time = elapsed
	if hud != null:
		hud.show_end(victory, {
			"time": elapsed, "destroyed": int(stats.get("destroyed", 0)), "total": enemies.size(),
			"kills": player.hits_scored, "shots": player.shots_fired,
		})
	AudioManager.play_sfx("win" if victory else "lose", 0.7)
	print("EVENT battle_over victory=%s t=%.2f destroyed=%d player_hp=%.0f" % [str(victory), elapsed, int(stats.get("destroyed", 0)), player.hp])


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_last_mouse_msec = Time.get_ticks_msec()
	if auto_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_C:
			_toggle_camera()
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			if battle_over:
				get_tree().reload_current_scene()


# ------------------------------------------------------------------ auto pilot (QA / demo)

func _auto_player(delta: float) -> void:
	if player == null or not player.alive:
		return
	_auto_toggle_timer -= delta
	if _auto_toggle_timer <= 0.0:
		_auto_toggle_timer = 7.0
		_auto_orbit_dir = -_auto_orbit_dir
	var best: BattleEnemyAI = null
	var best_d := 1.0e9
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var d := e.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		player.auto_throttle = 0.0
		player.auto_steer = 0.0
		player.auto_fire = false
		return
	var target := Vector3(best.global_position.x, 1.25, best.global_position.z)
	player.auto_aim_point = target
	var to: Vector3 = best.global_position - player.global_position
	to.y = 0.0
	var dist := to.length()
	var want_yaw := atan2(to.x, to.z)
	var diff := wrapf(want_yaw - player.rotation.y, -PI, PI)
	if dist > 26.0:
		player.auto_steer = clampf(diff / deg_to_rad(25.0), -1.0, 1.0)
		player.auto_throttle = 1.0 if absf(diff) < deg_to_rad(40.0) else 0.0
	elif dist < 9.0:
		player.auto_steer = clampf(diff / deg_to_rad(25.0), -1.0, 1.0)
		player.auto_throttle = -0.75
	else:
		player.auto_throttle = 0.55 if absf(diff) < deg_to_rad(38.0) else 0.0
		player.auto_steer = clampf(diff / deg_to_rad(30.0), -1.0, 1.0) * 0.45 + 0.22 * _auto_orbit_dir
	# Keep the auto player inside the open band of level_01 (rows 6..9, cols 1..16). If the
	# nearest target is outside the band, chase it along the AStarGrid2D path instead.
	var tpx := Vector2(best.global_position.x, best.global_position.z) * PX_PER_M
	if tpx.x < 110.0 or tpx.x > 790.0 or tpx.y < 262.0 or tpx.y > 478.0:
		var wp := best.global_position
		var chase_pts: PackedVector3Array = nav.get_path_points(player.global_position, best.global_position)
		for p in chase_pts:
			if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 1.8:
				wp = p
				break
		var to_wp := wp - player.global_position
		to_wp.y = 0.0
		var diff_w := wrapf(atan2(to_wp.x, to_wp.z) - player.rotation.y, -PI, PI)
		player.auto_steer = clampf(diff_w / deg_to_rad(25.0), -1.0, 1.0)
		player.auto_throttle = 1.0 if absf(diff_w) < deg_to_rad(40.0) else 0.0
	else:
		var px := _player_px()
		if px.x < 110.0 or px.x > 790.0 or px.y < 262.0 or px.y > 478.0:
			var to_c := Vector2(40.0, 37.0) - Vector2(px.x / PX_PER_M, px.y / PX_PER_M)
			var want_c := atan2(to_c.x, to_c.y)
			var diff_c := wrapf(want_c - player.rotation.y, -PI, PI)
			player.auto_steer = clampf(diff_c / deg_to_rad(30.0), -1.0, 1.0)
			player.auto_throttle = 1.0 if absf(diff_c) < deg_to_rad(45.0) else 0.0
	var err := player.aim_error_deg(target)
	player.auto_fire = err.x <= 2.5 and err.y <= 3.0


# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	if player == null:
		return
	if auto_mode and not battle_over and player.alive:
		if _motion_stage >= 3:
			_auto_player(delta)
	elif not auto_mode and player.alive:
		# interactive: the 3D turret follows the mouse cursor on the 2D map (Q/E/R/F still work
		# when the mouse has not moved for a moment)
		if Time.get_ticks_msec() - _last_mouse_msec < 2500:
			var mp := get_global_mouse_position()
			player.aim_at_world(Vector3(mp.x / PX_PER_M, 1.25, mp.y / PX_PER_M))


func _process(delta: float) -> void:
	elapsed += delta
	if player == null:
		return
	_update_camera_2d(delta)
	_sync_cameras()
	_update_shadows()
	_min_player_hp = minf(_min_player_hp, player.hp)
	var alive := _alive_count()
	var destroyed := int(stats.get("destroyed", 0))
	var kills := int(player.hits_scored)
	if alive != _hud_alive or destroyed != _hud_destroyed or kills != _hud_kills:
		_hud_alive = alive
		_hud_destroyed = destroyed
		_hud_kills = kills
		if hud != null:
			hud.set_enemies(alive, enemies.size(), destroyed, kills)
	if not _spawn_checked and elapsed >= 0.8:
		_spawn_checked = true
		_collect_spawn_check()
		_alignment_early = _measure_alignment_px()
	if _qa:
		_qa_tick(delta)
	if not _qa and Input.is_physical_key_pressed(KEY_ESCAPE):
		get_tree().quit()


func _update_shadows() -> void:
	for s in _shadows:
		if not is_instance_valid(s):
			continue
		var t: Variant = s.get_meta("tank")
		if t != null and is_instance_valid(t) and t is Node3D:
			var n := t as Node3D
			s.position = Vector2(n.global_position.x, n.global_position.z) * PX_PER_M
			s.rotation = -n.rotation.y


func _collect_spawn_check() -> void:
	var on_floor := 0
	var at_ground := 0
	var in_map := 0
	var xf: Array = []
	var msz := nav.map_size_px()
	for e in enemies:
		if not is_instance_valid(e):
			continue
		if e.is_on_floor():
			on_floor += 1
		if absf(e.global_position.y) <= 0.06:
			at_ground += 1
		var px := Vector2(e.global_position.x, e.global_position.z) * PX_PER_M
		if px.x > 0.0 and px.y > 0.0 and px.x < msz.x and px.y < msz.y:
			in_map += 1
		xf.append([e.variant_id, snappedf(e.global_position.x, 0.1), snappedf(e.global_position.z, 0.1), e.is_on_floor(), snappedf(e.global_position.y, 0.001), e.max_hp])
	_spawn_check = {
		"enemies": enemies.size(), "on_floor": on_floor, "at_ground": at_ground, "in_map": in_map,
		"player_on_floor": player.is_on_floor(),
		"player_px": [snappedf(player.global_position.x * PX_PER_M, 0.1), snappedf(player.global_position.z * PX_PER_M, 0.1)],
		"enemy_spawns": xf,
	}


func _measure_alignment_px() -> float:
	## Max error (SubViewport pixels) between where the 2D map coordinates put a tank ground point
	## on screen and where the 3D orthographic camera projects the same tank's ground point.
	if player == null or cam3d == null or map_camera == null:
		return 999.0
	var vp := get_viewport().get_visible_rect().size
	var svp_size := Vector2(svp.size)
	if vp.x < 1.0 or vp.y < 1.0 or svp_size.x < 1.0:
		return 999.0
	var center_px: Vector2 = map_camera.get_screen_center_position()
	var zoom: float = map_camera.zoom.x
	var max_err := 0.0
	for t in _all_tanks():
		if not is_instance_valid(t):
			continue
		var n := t as Node3D
		var p2d := Vector2(n.global_position.x, n.global_position.z) * PX_PER_M
		var expected := ((p2d - center_px) * zoom + vp * 0.5) * (svp_size / vp)
		var got: Vector2 = cam3d.unproject_position(Vector3(n.global_position.x, 0.0, n.global_position.z))
		if _align_debug.is_empty():
			_align_debug = {
				"center_px": [center_px.x, center_px.y], "zoom": zoom, "vp": [vp.x, vp.y], "svp": [svp.size.x, svp.size.y],
				"container_size": [sv_container.size.x, sv_container.size.y],
				"p2d": [p2d.x, p2d.y], "expected": [expected.x, expected.y], "got": [got.x, got.y],
				"cam3d_pos": [cam3d.global_position.x, cam3d.global_position.y, cam3d.global_position.z], "cam3d_size": cam3d.size,
			}
		max_err = maxf(max_err, expected.distance_to(got))
	return max_err


# ------------------------------------------------------------------ QA

func _qa_tick(delta: float) -> void:
	# --- motion test: 3D turret rotation + cannon elevation independent from the hull
	if auto_mode:
		if _motion_stage == 0 and elapsed >= 1.05 and player.turret_pivot != null and player.cannon_pivot != null:
			_motion_stage = 1
			_motion_t = elapsed
			player.auto_pilot = false
			_motion_test = {
				"hull_yaw_before": player.rotation.y,
				"model_xf_before": player.model_node.global_transform if player.model_node != null else Transform3D.IDENTITY,
				"cannon_pos_before": player.cannon_pivot.global_position,
			}
			player.turret_target_deg = 60.0
			player.cannon_target_elev_deg = 18.0
		elif _motion_stage == 1 and elapsed >= _motion_t + 0.95:
			_motion_stage = 2
			_motion_t = elapsed
			_motion_test["yaw_up_deg"] = rad_to_deg(wrapf(player.turret_pivot.rotation.y, -PI, PI))
			_motion_test["pitch_up_deg"] = -rad_to_deg(player.cannon_pivot.rotation.x)
			_motion_test["cannon_move_up_m"] = player.cannon_pivot.global_position.distance_to(_motion_test.get("cannon_pos_before", Vector3.ZERO))
			_motion_test["hull_yaw_delta_deg"] = absf(rad_to_deg(wrapf(player.rotation.y - float(_motion_test.get("hull_yaw_before", 0.0)), -PI, PI)))
			var before_xf: Transform3D = _motion_test.get("model_xf_before", Transform3D.IDENTITY)
			_motion_test["model_xf_delta"] = before_xf.origin.distance_to(player.model_node.global_transform.origin) if player.model_node != null else 0.0
			player.turret_target_deg = -30.0
			player.cannon_target_elev_deg = -6.0
		elif _motion_stage == 2 and elapsed >= _motion_t + 1.42:
			_motion_stage = 3
			_motion_test["yaw_down_deg"] = rad_to_deg(wrapf(player.turret_pivot.rotation.y, -PI, PI))
			_motion_test["pitch_down_deg"] = -rad_to_deg(player.cannon_pivot.rotation.x)
			_motion_test["hull_yaw_delta_after_deg"] = absf(rad_to_deg(wrapf(player.rotation.y - float(_motion_test.get("hull_yaw_before", 0.0)), -PI, PI)))
			player.turret_target_deg = 0.0
			player.cannon_target_elev_deg = 0.0
			player.auto_pilot = auto_mode
	# --- screenshots (windowed only)
	_alignment_max = maxf(_alignment_max, _measure_alignment_px())
	if shots_enabled and DisplayServer.get_name() != "headless" and not _shot_busy:
		if _event_shot_pending != "":
			var lbl := _event_shot_pending
			_event_shot_pending = ""
			_take_shot_async(lbl, "follow", 0.06)
		elif _shot_plan_index < _shot_plan.size() and elapsed >= float(_shot_plan[_shot_plan_index][0]):
			var mode := str(_shot_plan[_shot_plan_index][1])
			var label := "battle_%02d_t%03d_%s" % [_shot_plan_index + 1, int(elapsed), mode]
			_shot_plan_index += 1
			_take_shot_async(label, mode, 0.0)
	# --- perf sampling
	if elapsed >= 2.0 and not battle_over:
		_perf_frames += 1
		_perf_fps_sum += Engine.get_frames_per_second()
		_perf_proc_sum += float(Performance.get_monitor(Performance.TIME_PROCESS))
		_perf_phys_sum += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		_perf_draw_calls = maxi(_perf_draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_perf_prims = maxi(_perf_prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		_perf_nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		_perf_vmem = float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
	# --- finish conditions
	if _finished or not auto_mode:
		return
	if battle_over and elapsed >= _qa_end_time + 5.0:
		_finish_qa()
	elif elapsed >= sim_seconds:
		_finish_qa()


func _has_shot(label: String) -> bool:
	for s in _shots:
		if str(s.get("label", "")) == label:
			return true
	return false


func _take_shot_async(label: String, mode: String, delay: float) -> void:
	_shot_busy = true
	if shots_enabled and DisplayServer.get_name() != "headless":
		_snap_camera_mode(mode)
		if delay > 0.0:
			await get_tree().create_timer(delay).timeout
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			DirAccess.make_dir_recursive_absolute(qa_out)
			var path := qa_out.path_join(label + ".png")
			var err := img.save_png(path)
			_shots.append({"label": label, "file": path, "saved": err == OK, "t": snappedf(elapsed, 0.01), "mode": mode, "width": img.get_width(), "height": img.get_height()})
			print("screenshot ", path, " err=", err)
		if mode != "follow":
			_snap_camera_mode("follow")
	_shot_busy = false


func _finish_qa() -> void:
	if _finished:
		return
	_finished = true
	_alignment_max = maxf(_alignment_max, _measure_alignment_px())
	if shots_enabled and DisplayServer.get_name() != "headless":
		await _take_shot_sync("battle_final_state", "map")
	_write_qa_report()
	BattleFx.clear_cache()
	get_tree().quit(0 if _qa_failed == 0 else 1)


func _take_shot_sync(label: String, mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_snap_camera_mode(mode)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(qa_out)
		var path := qa_out.path_join(label + ".png")
		var err := img.save_png(path)
		_shots.append({"label": label, "file": path, "saved": err == OK, "t": snappedf(elapsed, 0.01), "mode": mode, "width": img.get_width(), "height": img.get_height()})
		print("screenshot ", path, " err=", err)
	if mode != "follow":
		_snap_camera_mode("follow")


func _qa_add(checks: Array, id: String, ok: bool, detail: String) -> void:
	checks.append({"test": id, "ok": ok, "detail": detail})
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", id, detail])


func _collect_meshes(node: Node) -> Array:
	var out: Array = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			out.append(n)
		for c in n.get_children():
			stack.append(c)
	return out


func _model_info(root: Node) -> Dictionary:
	var meshes := 0
	var tris := 0
	var textured := 0
	var mats: Array = []
	for m in _collect_meshes(root):
		var mi := m as MeshInstance3D
		var am := mi.mesh as ArrayMesh
		meshes += 1
		if am == null:
			continue
		for s in am.get_surface_count():
			var cnt := am.surface_get_array_index_len(s)
			if cnt == 0:
				cnt = am.surface_get_array_len(s)
			tris += cnt / 3
			var mat := am.surface_get_material(s) as BaseMaterial3D
			if mat != null:
				if mat.albedo_texture != null:
					textured += 1
				var nm := mat.resource_name
				if nm == "":
					nm = "mat_" + mat.albedo_color.to_html(false)
				if not mats.has(nm):
					mats.append(nm)
	return {"mesh_nodes": meshes, "triangles": tris, "textured_surfaces": textured, "materials": mats.size()}


func _write_qa_report() -> void:
	var checks: Array = []
	var enemy_status: Array = []
	var ids: Array = []
	var moved := 0
	var turret_rotated := 0
	var aimed := 0
	var fired := 0
	var destroyed := 0
	var nav_requests := 0
	var repositions := 0
	var total_enemy_shots := 0
	var total_enemy_hits := 0
	var enemy_damaged := 0
	var enemy_models: Array = []
	var heavy_mesh_nodes := 0
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var st: Dictionary = e.status()
		enemy_status.append(st)
		ids.append(e.variant_id)
		total_enemy_shots += e.shots_fired
		total_enemy_hits += e.hits_scored
		nav_requests += e._nav_requests
		repositions += e._reverse_count
		if e.distance_travelled > 2.5:
			moved += 1
		if e._max_turret_yaw > 25.0:
			turret_rotated += 1
		if e._min_aim_err <= 8.0:
			aimed += 1
		if e.shots_fired >= 1:
			fired += 1
		if e.dead:
			destroyed += 1
		elif e.hp < e.max_hp:
			enemy_damaged += 1
		var ch := e.find_child("Chassis", true, false) as Node3D
		var tm := e.find_child("Temporary_Enemy_Turret", true, false) as Node3D
		var cinfo := _model_info(ch) if ch != null else {}
		var tinfo := _model_info(tm) if tm != null else {}
		if e.variant_id == "heavy":
			heavy_mesh_nodes = int(cinfo.get("mesh_nodes", 0))
		enemy_models.append({
			"variant": e.variant_id, "chassis_meshes": int(cinfo.get("mesh_nodes", 0)), "chassis_triangles": int(cinfo.get("triangles", 0)),
			"chassis_textured_surfaces": int(cinfo.get("textured_surfaces", 0)), "chassis_materials": int(cinfo.get("materials", 0)),
			"turret_meshes": int(tinfo.get("mesh_nodes", 0)), "turret_triangles": int(tinfo.get("triangles", 0)),
		})

	# --- 2D map facts (read from the production LevelRoot instance)
	var tile_layers := 0
	var ground_cells := 0
	var wall_cells := 0
	var mesh3d_in_map := 0
	var map_tiles2d: Array = map_level.get_children()
	for c in map_tiles2d:
		if c is TileMapLayer:
			tile_layers += 1
	if map_level != null:
		var gl: TileMapLayer = map_level.get("ground_layer") as TileMapLayer
		var wl: TileMapLayer = map_level.get("wall_layer") as TileMapLayer
		if gl != null:
			ground_cells = gl.get_used_cells().size()
		if wl != null:
			wall_cells = wl.get_used_cells().size()
		mesh3d_in_map = _collect_meshes(map_level).size()
	var map_is_2d := map_level is Node2D and mesh3d_in_map == 0 and tile_layers >= 5
	var msize_px := nav.map_size_px()
	enemy_models.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ENEMY_IDS.find(str(a["variant"])) < ENEMY_IDS.find(str(b["variant"])))
	var pmodel := _model_info(player.model_node) if player.model_node != null else {"mesh_nodes": 0, "triangles": 0, "textured_surfaces": 0, "materials": 0}
	var turrets_ok := true
	var chassis_ok := true
	var heavy_textured := 0
	var heavy_mats := 0
	for em in enemy_models:
		if int(em["turret_meshes"]) != EnemyChassisCatalog.TURRET_TEMP_MESH_NODES:
			turrets_ok = false
		if str(em["variant"]) == "heavy":
			heavy_textured = int(em["chassis_textured_surfaces"])
			heavy_mats = int(em["chassis_materials"])
			if int(em["chassis_meshes"]) != 3 or heavy_textured <= 0:
				chassis_ok = false
		elif int(em["chassis_meshes"]) < 100:
			chassis_ok = false

	var fx: Dictionary = BattleFx.stats
	var _decals := 0
	if map_level != null:
		var dec := map_level.get_node_or_null("Decals")
		if dec != null:
			_decals = dec.get_child_count()
	var pitch_ok: bool = _motion_test.has("pitch_up_deg") and absf(float(_motion_test.get("pitch_up_deg", 0.0)) - 18.0) <= 1.5 and absf(float(_motion_test.get("pitch_down_deg", 0.0)) - (-6.0)) <= 1.5
	var yaw_ok: bool = _motion_test.has("yaw_up_deg") and absf(float(_motion_test.get("yaw_up_deg", 0.0)) - 60.0) <= 2.0 and absf(float(_motion_test.get("yaw_down_deg", 0.0)) - (-30.0)) <= 2.0
	var hull_ok: bool = _motion_test.has("hull_yaw_delta_deg") and float(_motion_test.get("hull_yaw_delta_deg", 9.0)) <= 0.05 and float(_motion_test.get("hull_yaw_delta_after_deg", 9.0)) <= 0.05 and float(_motion_test.get("model_xf_delta", 9.0)) <= 0.001
	var aligned_enemies := 0
	for e in enemies:
		if is_instance_valid(e) and e._min_aim_err <= 8.0 and (e._max_cannon_elev - e._min_cannon_elev) > 0.5:
			aligned_enemies += 1

	# ----- checks
	_qa_add(checks, "H01_map_is_production_2d_level",
		map_level != null and map_level.scene_file_path == PRODUCTION_MAP_SCENE and map_is_2d and tile_layers >= 5 and ground_cells == nav.cols * nav.rows and wall_cells > 0 and int(msize_px.x) == 1152 and int(msize_px.y) == 720,
		"scene=%s node=%s tile_layers=%d ground_tiles=%d wall_tiles=%d map_px=%dx%d 3d_meshes_in_map=%d grid=%dx%d chars_blocked=%d" % [map_level.scene_file_path if map_level != null else "-", "Node2D" if map_level is Node2D else "not2D", tile_layers, ground_cells, wall_cells, int(msize_px.x), int(msize_px.y), mesh3d_in_map, nav.cols, nav.rows, nav.solid_cell_count()])
	_qa_add(checks, "H02_real_3d_models_in_tanks",
		int(pmodel.get("mesh_nodes", 0)) >= 700 and int(pmodel.get("triangles", 0)) >= 50000 and int(pmodel.get("materials", 0)) > 0 and heavy_mesh_nodes == 3 and heavy_textured > 0 and heavy_mats >= 10 and turrets_ok and chassis_ok and enemies.size() == 10,
		"player meshes=%d tris=%d materials=%d | heavy(rev02) chassis mesh nodes=%d textured_surfaces=%d materials=%d | other 9 chassis mesh nodes=%s | all turret mesh nodes=63: %s" % [int(pmodel.get("mesh_nodes", 0)), int(pmodel.get("triangles", 0)), int(pmodel.get("materials", 0)), heavy_mesh_nodes, heavy_textured, heavy_mats, str(enemy_models.filter(func(m: Dictionary) -> bool: return str(m["variant"]) != "heavy").map(func(m: Dictionary) -> int: return int(m["chassis_meshes"]))), str(turrets_ok)])
	_qa_add(checks, "H03_all_enemies_spawned_on_2d_map",
		not _spawn_check.is_empty() and int(_spawn_check.get("enemies", 0)) == 10 and int(_spawn_check.get("on_floor", 0)) == 10 and int(_spawn_check.get("at_ground", 0)) == 10 and int(_spawn_check.get("in_map", 0)) == 10 and bool(_spawn_check.get("player_on_floor", false)),
		"t=0.8s on_floor=%s at_ground=%s in_map=%s player_on_floor=%s player_px=%s" % [str(_spawn_check.get("on_floor", "-")), str(_spawn_check.get("at_ground", "-")), str(_spawn_check.get("in_map", "-")), str(_spawn_check.get("player_on_floor", "-")), str(_spawn_check.get("player_px", "-"))])
	_qa_add(checks, "H04_enemies_moved", moved == 10, "enemies that travelled > 2.5 m on the 2D map: %d / 10" % moved)
	_qa_add(checks, "H05_player_turret_rotates_independently", yaw_ok and hull_ok, "turret yaw target +60 -> %.2f deg, -30 -> %.2f deg | hull yaw change=%.4f deg, player model moved=%.5f m | cannon arc move=%.3f m" % [float(_motion_test.get("yaw_up_deg", 0.0)), float(_motion_test.get("yaw_down_deg", 0.0)), float(_motion_test.get("hull_yaw_delta_deg", 0.0)), float(_motion_test.get("model_xf_delta", 0.0)), float(_motion_test.get("cannon_move_up_m", 0.0))])
	_qa_add(checks, "H06_player_cannon_elevates", pitch_ok and hull_ok, "cannon pitch target +18 -> %.2f deg, -6 -> %.2f deg (hull unchanged: %s)" % [float(_motion_test.get("pitch_up_deg", 0.0)), float(_motion_test.get("pitch_down_deg", 0.0)), str(hull_ok)])
	_qa_add(checks, "H07_enemy_turrets_rotated", turret_rotated == 10, "enemies whose turret yaw moved > 25 deg from rest: %d / 10" % turret_rotated)
	_qa_add(checks, "H08_enemy_cannons_aimed", aimed == 10 and aligned_enemies == 10, "enemies with <= 8 deg aim error: %d / 10 | enemies whose cannon elevation moved: %d / 10" % [aimed, aligned_enemies])
	_qa_add(checks, "H09_enemies_fired", fired >= 8 and total_enemy_shots >= 10, "enemies that fired: %d / 10, enemy shells=%d, enemy hits=%d" % [fired, total_enemy_shots, total_enemy_hits])
	_qa_add(checks, "H10_player_moved_fired_hit", player.distance_travelled > 8.0 and player.shots_fired >= 3 and player.hits_scored >= 1,
		"player travelled=%.1f m shots=%d hits=%d" % [player.distance_travelled, player.shots_fired, player.hits_scored])
	_qa_add(checks, "H11_projectile_hits_both_ways", int(stats.get("enemy_tank_hits", 0)) >= 1 and int(stats.get("player_tank_hits", 0)) >= 1,
		"enemy shells hit player: %d (of %d enemy shots) | player shells hit tanks: %d (of %d player shots) | world impacts=%d" % [int(stats.get("enemy_tank_hits", 0)), int(stats.get("enemy_shots", 0)), int(stats.get("player_tank_hits", 0)), int(stats.get("player_shots", 0)), int(stats.get("world_impacts", 0))])
	_qa_add(checks, "H12_health_and_damage", _min_player_hp < PLAYER_HP and (destroyed + enemy_damaged) >= 1,
		"player min hp=%.0f / %.0f | enemies damaged or destroyed=%d (destroyed=%d)" % [_min_player_hp, PLAYER_HP, destroyed + enemy_damaged, destroyed])
	_qa_add(checks, "H13_destruction_works", destroyed >= 1, "enemy tanks destroyed with burnt 3D wreck on the 2D map: %d" % destroyed)
	_qa_add(checks, "H14_2d_effects_spawned", int(fx.get("muzzle", 0)) > 0 and int(fx.get("impact", 0)) > 0 and int(fx.get("explosion", 0)) > 0 and int(fx.get("destruction", 0)) > 0 and _decals > 0,
		"2D ExplosionFx: muzzle=%d impact=%d explosion=%d destruction=%d | crater decals added to map Decals=%d" % [int(fx.get("muzzle", 0)), int(fx.get("impact", 0)), int(fx.get("explosion", 0)), int(fx.get("destruction", 0)), _decals])
	_qa_add(checks, "H15_navigation_used", nav_requests >= 10, "AStarGrid2D path requests=%d solid_cells=%d walkable_cells=%d" % [nav_requests, nav.solid_cell_count(), nav.cols * nav.rows - nav.solid_cell_count()])
	var align_ok: bool = _alignment_early >= 0.0 and _alignment_early <= 1.5 and _alignment_max <= 1.5 and cam3d != null and cam3d.projection == Camera3D.PROJECTION_ORTHOGONAL and svp != null and svp.transparent_bg
	_qa_add(checks, "H16_hybrid_alignment_3d_over_2d", align_ok, "ortho 3D camera, transparent SubViewport=%s, pitch=%.0f deg | ground alignment error early=%.3f px, max=%.3f px (tolerance 1.5 px)" % [str(svp.transparent_bg if svp != null else false), CAM_PITCH_DEG, _alignment_early, _alignment_max])
	var fps_avg: float = _perf_fps_sum / float(maxi(1, _perf_frames))
	var proc_ms: float = _perf_proc_sum / float(maxi(1, _perf_frames)) * 1000.0
	var phys_ms: float = _perf_phys_sum / float(maxi(1, _perf_frames)) * 1000.0
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var perf_ok: bool = _perf_frames > 30 and (is_headless or (fps_avg >= 28.0 and phys_ms < 16.7))
	_qa_add(checks, "H17_performance_playable", perf_ok, "display=%s frames=%d avg_fps=%.1f process=%.2f ms physics=%.2f ms draw_calls_max=%d primitives_max=%d nodes=%d vmem=%.1f MB" % [DisplayServer.get_name(), _perf_frames, fps_avg, proc_ms, phys_ms, _perf_draw_calls, _perf_prims, _perf_nodes, _perf_vmem])
	_qa_add(checks, "H18_battle_engaged_and_decided", battle_over and destroyed >= 3, "battle_over=%s victory=%s destroyed=%d player_hp=%.0f time=%.1f s" % [str(battle_over), str(victory), destroyed, player.hp, elapsed])
	_qa_add(checks, "H19_no_production_player_or_waves", map_level != null and map_level.get("player") == null and not map_level.is_processing(),
		"production 2D player removed from map instance=%s, map wave loop processing=%s" % [str(map_level != null and map_level.get("player") == null), str(map_level.is_processing() if map_level != null else true)])

	var passed := 0
	var failed := 0
	for c in checks:
		if bool(c["ok"]):
			passed += 1
		else:
			failed += 1
	_qa_failed = failed

	var report := {
		"scene": "res://scenes/tests/Tank_Battle_Simulation.tscn",
		"architecture": "2D production map (LevelRoot.tscn, layer 0) + transparent orthographic top-down SubViewport with 3D tanks only (CanvasLayer 1); 3D metres = 2D pixels / 10",
		"auto_mode": auto_mode,
		"display": DisplayServer.get_name(),
		"godot": str(Engine.get_version_info().get("string", "")),
		"elapsed": snappedf(elapsed, 0.01),
		"battle_over": battle_over,
		"victory": victory,
		"passed": passed,
		"failed": failed,
		"checks": checks,
		"map_2d": {
			"scene": PRODUCTION_MAP_SCENE,
			"node_type": "Node2D / TileMapLayer + Sprite2D props (production LevelRoot)",
			"tile_layers": tile_layers, "ground_tiles": ground_cells, "wall_tiles": wall_cells,
			"size_px": [msize_px.x, msize_px.y], "grid": [nav.cols, nav.rows], "cell_px": nav.CELL_PX,
			"props_in_map_2d": map_level.get_child_count() if map_level != null else 0,
			"3d_mesh_nodes_inside_map": mesh3d_in_map,
			"production_player_removed": map_level != null and map_level.get("player") == null,
		},
		"alignment_debug": _align_debug,
		"hybrid": {
			"layer_0": "2D map + 2D Camera2D",
			"layer_1": "CanvasLayer > SubViewportContainer > SubViewport(transparent_bg=true, own_world_3d=true) > orthographic Camera3D following the 2D camera",
			"camera_pitch_deg": CAM_PITCH_DEG, "camera_height_m": CAM_HEIGHT, "camera_projection": "orthographic straight top-down",
			"follow_zoom": FOLLOW_ZOOM, "overview_zoom": OVERVIEW_ZOOM,
			"px_per_m": PX_PER_M,
			"alignment_error_early_px": snappedf(_alignment_early, 0.001),
			"alignment_error_max_px": snappedf(_alignment_max, 0.001),
			"world_to_map": "px = (x_m * 10, z_m * 10)",
		},
		"camera": {"mode": camera_mode, "type": "2D Camera2D follow (smoothing 7) locked to orthographic top-down 3D camera", "third_person_behind_player": false},
		"player": {
			"alive": player.alive, "hp": player.hp, "max_hp": player.max_hp, "min_hp": _min_player_hp,
			"distance_travelled": snappedf(player.distance_travelled, 0.01),
			"shots": player.shots_fired, "hits": player.hits_scored,
			"model_glb": BattlePlayerTank.MODEL_PATH, "model": pmodel,
		},
		"motion_test": _motion_test,
		"stats": stats,
		"enemies": enemy_status,
		"enemy_models": enemy_models,
		"repositions_total": repositions,
		"spawn_check": _spawn_check,
		"fx_2d": BattleFx.stats,
		"crater_decals": _decals,
		"events": _events,
		"map_nav": nav.summary(),
		"perf": {
			"frames": _perf_frames, "avg_fps": snappedf(fps_avg, 0.1),
			"avg_process_ms": snappedf(proc_ms, 0.01), "avg_physics_ms": snappedf(phys_ms, 0.01),
			"draw_calls_max": _perf_draw_calls, "primitives_max": _perf_prims,
			"nodes": _perf_nodes, "video_mem_mb": snappedf(_perf_vmem, 0.1),
		},
		"screenshots": _shots,
	}
	if qa_out != "":
		DirAccess.make_dir_recursive_absolute(qa_out)
		var f := FileAccess.open(qa_out.path_join("battle_sim_qa.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, "  "))
			f.close()
		var lines: PackedStringArray = []
		for c in checks:
			lines.append("%s  %s  %s" % ["PASS" if bool(c["ok"]) else "FAIL", str(c["test"]), str(c["detail"])])
		lines.append("SUMMARY passed=%d failed=%d total=%d" % [passed, failed, passed + failed])
		var lf := FileAccess.open(qa_out.path_join("battle_sim_qa.log"), FileAccess.WRITE)
		if lf != null:
			lf.store_string("\n".join(lines) + "\n")
			lf.close()
	print("QA SUMMARY: passed=%d failed=%d total=%d" % [passed, failed, passed + failed])
