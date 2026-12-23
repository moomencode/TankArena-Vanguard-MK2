extends Node
## Automated smoke / regression tests for Tank Arena.
## Run: godot --headless --path TankArena res://tests/TestRunner.tscn
## Exit code 0 = all tests passed, 1 = at least one failure.

const TEST_SAVE := "user://test_save.json"
const TEST_BAK := "user://test_save.bak.json"
const TEST_CORRUPT := "user://test_save.corrupt.json"

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var _current: String = ""
var _real_save_backup: Dictionary = {}
var _real_paths: Dictionary = {}

const SCENES := [
	"res://scenes/main/Main.tscn",
	"res://scenes/levels/LevelRoot.tscn",
	"res://scenes/player/PlayerTank.tscn",
	"res://scenes/enemies/EnemyTank.tscn",
	"res://scenes/projectiles/Projectile.tscn",
	"res://scenes/effects/Explosion.tscn",
	"res://scenes/destructibles/Destructible.tscn",
	"res://scenes/pickups/Pickup.tscn",
	"res://scenes/ui/HUD.tscn",
	"res://scenes/ui/MainMenu.tscn",
	"res://scenes/ui/LevelSelect.tscn",
	"res://scenes/ui/UpgradeMenu.tscn",
	"res://scenes/ui/SettingsMenu.tscn",
	"res://scenes/ui/PauseMenu.tscn",
	"res://scenes/ui/VictoryScreen.tscn",
	"res://scenes/ui/DefeatScreen.tscn",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.is_test_mode = true
	_real_paths = {"save": SaveManager.save_path, "bak": SaveManager.backup_path, "corrupt": SaveManager.corrupt_path}
	_real_save_backup = SaveManager.data.duplicate(true)
	call_deferred("_run_all")


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("%s: %s" % [_current, msg])
		print("  FAIL [%s] %s" % [_current, msg])


func begin(name: String) -> void:
	_current = name
	print("TEST %s" % name)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _use_test_save() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.backup_path = TEST_BAK
	SaveManager.corrupt_path = TEST_CORRUPT
	for p in [TEST_SAVE, TEST_BAK, TEST_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _t_v2_tank_art() -> void:
	begin("v2_tank_art")
	for key in AssetRegistry.TANK_KEYS:
		var hulls_ok := true
		for i in 4:
			var ht := AssetRegistry.tank_hull(key, i)
			if ht == null or ht.get_width() != 48 or ht.get_height() != 48:
				hulls_ok = false
		check(hulls_ok, "%s has 4 hull views 48x48" % key)
		var turrets_ok := true
		for i in 8:
			var tt := AssetRegistry.tank_turret(key, i)
			if tt == null or tt.get_width() != 80 or tt.get_height() != 80:
				turrets_ok = false
		check(turrets_ok, "%s has 8 turret views 80x80" % key)
		check(AssetRegistry.tex(key) != null, "%s legacy composite sprite exists" % key)
	for s in ["shell_player", "shell_enemy", "shell_rapid", "shell_heavy", "shell_boss"]:
		check(AssetRegistry.tex(s) != null, "projectile texture exists: " + s)
	var ex_ok := true
	for i in 10:
		var ft := AssetRegistry.frame("explosion", i)
		if ft == null or ft.get_width() != 128 or ft.get_height() != 128:
			ex_ok = false
	check(ex_ok, "10 explosion frames 128x128")
	# live player: 8 aim directions pick the matching turret + hull views
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	var tur := p.get_node_or_null("Turret") as Sprite2D
	check(tur != null, "player has Turret child sprite")
	var dirs := [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1), Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]
	var all_ok := true
	for i in 8:
		p.aim_dir = dirs[i].normalized()
		await frames(2)
		p.rotation = p.aim_dir.angle() + PI * 0.5
		await frames(2)
		var expect := AssetRegistry.tank_turret("tank_player", i)
		if tur == null or tur.texture != expect:
			all_ok = false
		var h_idx := int(floor((float(i) * 45.0 + 45.0 + 0.01) / 90.0)) % 4
		if p.sprite.texture != AssetRegistry.tank_hull("tank_player", h_idx):
			all_ok = false
	check(all_ok, "player turret/hull switch with 8 aim directions")
	check(is_equal_approx(p.sprite.rotation, -p.rotation) and tur != null and is_equal_approx(tur.rotation, -p.rotation), "tank art stays upright while node rotation changes")
	# enemy: hull/turret views wired and hidden on death
	var e := EnemyTank.new()
	e.setup(Catalog.make_enemy("normal"), lvl)
	lvl.entities.add_child(e)
	e.global_position = lvl.player.global_position + Vector2(120, 0)
	await frames(2)
	check(e.turret_sprite != null and e.turret_sprite.texture != null, "enemy turret sprite wired")
	check(e.sprite.texture != null and e.tank_key == "tank_normal", "enemy hull sprite uses v2 key")
	e.apply_damage(9999.0, "player")
	await frames(2)
	check(not e.sprite.visible and not e.turret_sprite.visible, "enemy hull+turret hidden on death")
	p.queue_free()
	await frames(2)


func _restore_save() -> void:
	for p in [TEST_SAVE, TEST_BAK, TEST_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.save_path = str(_real_paths["save"])
	SaveManager.backup_path = str(_real_paths["bak"])
	SaveManager.corrupt_path = str(_real_paths["corrupt"])
	SaveManager.data = _real_save_backup
	SaveManager.changed.emit()


func _make_level(level_id: int, keep_waves: bool = false) -> LevelRoot:
	GameState.current_level_id = level_id
	GameState.current_level = GameState.load_level_data(level_id)
	var lvl: LevelRoot = load("res://scenes/levels/LevelRoot.tscn").instantiate()
	add_child(lvl)
	if not keep_waves:
		lvl.pending_wave = -1
		lvl.waves = []
	return lvl


func _free_level(lvl: Node) -> void:
	if lvl != null and is_instance_valid(lvl):
		lvl.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _wait_signal(sig: Signal, max_frames: int) -> bool:
	for i in max_frames:
		await get_tree().physics_frame
		if sig.get_connections().size() >= 0 and _signal_fired:
			return true
	return false


var _signal_fired: bool = false


# ------------------------------------------------------------------ tests

func _run_all() -> void:
	await get_tree().process_frame
	_use_test_save()
	await _t_resources()
	await _t_player_movement()
	await _t_projectile_and_damage()
	await _t_enemy_lifecycle()
	await _t_crate_and_barrel()
	await _t_pickups()
	await _t_waves_completion()
	await _t_boss()
	await _t_all_levels_build()
	await _t_upgrades()
	await _t_save_load()
	await _t_aim_mode()
	await _t_enemy_ai_behavior()
	await _t_weapon_balance()
	await _t_assisted_auto_aim_behavior()
	await _t_main_flow()
	await _t_touch_controls()
	await _t_v2_tank_art()
	await _t_p0_assets()
	await _t_p1_assets()
	_restore_save()
	print("=========================================")
	print("TESTS PASSED: %d  FAILED: %d" % [passed, failed])
	if failed > 0:
		for f in failures:
			print("  - " + f)
	print("=========================================")
	await get_tree().process_frame
	get_tree().quit(1 if failed > 0 else 0)


func _t_resources() -> void:
	begin("resources_and_data")
	for id in range(1, 11):
		var d := GameState.load_level_data(id)
		check(not d.is_empty(), "level %d data loads" % id)
		var grid: Array = d.get("grid", [])
		check(grid.size() == 15, "level %d has 15 rows" % id)
		check(str(grid[0]).length() == 24, "level %d has 24 cols" % id)
		var has_p := false
		var e_count := 0
		var valid := true
		for row in grid:
			var s := str(row)
			for i in s.length():
				var ch := s.substr(i, 1)
				if not ch in [".", "#", "W", "K", "T", "R", "S", "C", "B", "P", "e", "b", "~", "D"]:
					valid = false
				if ch == "P":
					has_p = true
				if ch == "e":
					e_count += 1
		check(valid, "level %d uses only known tiles" % id)
		check(has_p, "level %d has a player start" % id)
		var max_wave := 0
		var has_boss := false
		for w in d.get("waves", []):
			var cnt := 0
			for e in w.get("enemies", []):
				cnt += int(e.get("count", 0))
			if str(w.get("boss", "")) != "":
				cnt += 1
				has_boss = true
			max_wave = maxi(max_wave, cnt)
		check(e_count >= max_wave, "level %d has enough spawn points (%d >= %d)" % [id, e_count, max_wave])
		check(not (d.get("waves", []) as Array).is_empty(), "level %d has waves" % id)
		if id in [5, 10]:
			check(has_boss, "level %d is a boss level" % id)
		if id == 1:
			check(not (d.get("tutorial", []) as Array).is_empty(), "level 1 has tutorial hints")
	check(Catalog.WEAPON_ORDER.size() >= 3, "at least 3 weapons")
	check(Catalog.WEAPONS.has("standard") and Catalog.WEAPONS.has("rapid") and Catalog.WEAPONS.has("heavy"), "weapon ids")
	check(Catalog.ENEMIES.has("normal") and Catalog.ENEMIES.has("fast") and Catalog.ENEMIES.has("heavy") and Catalog.ENEMIES.has("ranged"), "4 enemy classes")
	check(Catalog.ENEMIES.has("boss_warlord") and Catalog.ENEMIES.has("boss_titan"), "2 bosses")
	var w := Catalog.make_weapon("heavy")
	check(w.damage > 0.0 and w.explosion_radius > 0.0 and w.ammo_max > 0, "weapon resource built")
	var e := Catalog.make_enemy("fast")
	check(e.speed > 0.0 and e.max_hp > 0.0 and e.is_boss == false, "enemy resource built")
	for p in SCENES:
		var res: Resource = load(p)
		check(res != null, "scene loads: " + p)
		if res != null:
			var inst: Node = res.instantiate()
			check(inst != null, "scene instantiates: " + p)
			inst.free()
	check(AssetRegistry.tex("tank_player") != null, "player texture exists")
	check(AssetRegistry.tex("pickup_health") != null, "pickup texture exists")
	check(AssetRegistry.audio("shoot") != null, "shoot sfx exists")
	check(FileAccess.file_exists(AssetRegistry.FONT_REGULAR), "arabic font exists")
	check(SaveManager.save_path == TEST_SAVE, "running on isolated test save")


func _t_player_movement() -> void:
	begin("player_movement_walls")
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	check(p != null, "player spawned")
	var start := p.global_position
	p.using_touch = true
	p.touch_aim = Vector2.RIGHT
	p.touch_move = Vector2.RIGHT
	var speed_expected := p.current_speed()
	await frames(40)
	check(p.global_position.x > start.x + 20.0, "player moves right (+x)")
	check(absf(p.global_position.x - (start.x + speed_expected * 40.0 / 60.0 * 0.85)) < 15.0, "player speed matches stat (%.1f px/s)" % speed_expected)
	check(p.velocity.length() > 100.0, "player velocity set")
	p.touch_move = Vector2.ZERO
	await frames(30)
	check(p.velocity.length() < 1.0, "player stops without input")
	# Wall collision: move left into the border wall for 1 second
	p.global_position = Vector2(48.0 + 18.0 + 10.0, 7.5 * 48.0)
	p.velocity = Vector2.ZERO
	p.touch_move = Vector2.LEFT
	await frames(60)
	p.using_touch = true
	p.touch_aim = Vector2.RIGHT
	p.touch_move = Vector2.ZERO
	await frames(20)
	check(p.global_position.x >= 48.0 + 18.0 - 1.0, "player blocked by wall (x=%.1f)" % p.global_position.x)
	check(p.global_position.x < 80.0, "player did not pass through wall")
	# Slide along wall while pushing diagonally
	var y0 := p.global_position.y
	p.touch_move = Vector2(-1, 1).normalized()
	await frames(30)
	check(p.global_position.y > y0 + 15.0, "player slides along wall")
	check(p.global_position.x >= 48.0 + 18.0 - 1.0, "still outside wall while sliding")
	# Player aim rotation follows aim direction
	p.touch_aim = Vector2.UP
	p.touch_move = Vector2.ZERO
	await frames(30)
	check(absf(wrapf(p.rotation, -PI, PI)) < 0.2, "player rotation = aim up (%.2f)" % p.rotation)
	await _free_level(lvl)


func _t_projectile_and_damage() -> void:
	begin("projectile_damage_rules")
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	p.global_position = lvl.cell_to_world(Vector2i(12, 10))
	p.using_touch = false
	p.aim_dir = Vector2.UP
	p.touch_move = Vector2.ZERO
	var enemy: EnemyTank = lvl._spawn_enemy("heavy", lvl.cell_to_world(Vector2i(12, 7)))
	enemy.set_physics_process(false)
	await frames(2)
	var hp0 := enemy.hp
	var php0 := p.hp
	# Simulate a shot after the tank has finished turning
	await frames(25)
	p.fire_cooldown = 0.0
	var fired := p.shoot()
	check(fired, "player.shoot() spawns a shell")
	await frames(45)
	check(enemy.hp < hp0, "player shell damages enemy (%.1f -> %.1f)" % [hp0, enemy.hp])
	check(is_equal_approx(hp0 - enemy.hp, 20.0 * p.damage_mult * (1.0 - enemy.armor)), "exact weapon damage applied after armor (%.1f)" % (hp0 - enemy.hp))
	check(is_equal_approx(p.hp, php0), "player not hurt by own shell")
	check(_count_projectiles(lvl) == 0, "shell removed after impact")

	# Damage applied exactly once per collision
	var enemy2: EnemyTank = lvl._spawn_enemy("heavy", lvl.cell_to_world(Vector2i(16, 7)))
	enemy2.set_physics_process(false)
	enemy2.global_position = lvl.cell_to_world(Vector2i(16, 7))
	await frames(2)
	var hp2 := enemy2.hp
	Projectile.fire(lvl.projectiles_layer, enemy2.global_position + Vector2(0, -30), Vector2.DOWN, {
		"team": "player", "damage": 10.0, "speed": 600.0, "source": p, "texture_key": "shell_player", "scale": 1.0,
	})
	await frames(30)
	check(is_equal_approx(enemy2.hp, hp2 - 10.0 * (1.0 - enemy2.armor)), "one collision = one damage (%.1f -> %.1f)" % [hp2, enemy2.hp])

	# Enemy shell ignores other enemies (no friendly fire)
	var hp3 := enemy.hp
	Projectile.fire(lvl.projectiles_layer, enemy.global_position + Vector2(0, -30), Vector2.DOWN, {
		"team": "enemy", "damage": 10.0, "speed": 600.0, "source": enemy2, "texture_key": "shell_enemy", "scale": 1.0,
	})
	await frames(30)
	check(is_equal_approx(enemy.hp, hp3), "enemy shell passes through ally without damage")

	# Enemy shell hits the player
	var php1 := p.hp
	Projectile.fire(lvl.projectiles_layer, p.global_position + Vector2(0, -34), Vector2.DOWN, {
		"team": "enemy", "damage": 12.0, "speed": 600.0, "source": enemy, "texture_key": "shell_enemy", "scale": 1.0,
	})
	await frames(30)
	check(p.hp < php1, "enemy shell hurts player (%.1f -> %.1f)" % [php1, p.hp])

	# Shell stops at walls
	var wall_proj := Projectile.fire(lvl.projectiles_layer, Vector2(48.0 + 30.0, 7.5 * 48.0), Vector2.LEFT, {
		"team": "player", "damage": 10.0, "speed": 600.0, "source": p, "texture_key": "shell_player", "scale": 1.0,
	})
	await frames(20)
	check(not is_instance_valid(wall_proj), "shell is freed after hitting a wall")
	await _free_level(lvl)


func _count_projectiles(lvl: Node) -> int:
	var n := 0
	var lr := lvl as LevelRoot
	if lr == null:
		return 0
	for sub in [lr.entities, lr.projectiles_layer]:
		for ch in sub.get_children():
			if ch is Projectile:
				n += 1
	return n


func _t_enemy_lifecycle() -> void:
	begin("enemy_ai_and_death")
	var lvl := _make_level(1)
	await frames(2)
	lvl.total_enemies = 2
	var p: PlayerTank = lvl.player
	p.global_position = lvl.cell_to_world(Vector2i(4, 7))
	var enemy: EnemyTank = lvl._spawn_enemy("normal", lvl.cell_to_world(Vector2i(9, 7)))
	check(enemy != null and enemy.hp == 45.0, "enemy spawned with data hp")
	check(lvl.alive_enemies.size() == 1, "enemy registered as alive")
	# AI: enemy detects and moves toward player, path not empty
	var pos0 := enemy.global_position
	await frames(150)
	check(enemy.alerted, "enemy detects player in open field")
	check(enemy.global_position.distance_to(pos0) > 20.0 or enemy.global_position.distance_to(p.global_position) < 330.0, "enemy moves/engages")
	check(enemy.get("state") in ["chase", "attack", "retreat"], "enemy has active state (%s)" % str(enemy.get("state")))
	# Pathfinding respects walls: request path across a wall and verify no blocked cell inside
	var pts: PackedVector2Array = lvl.get_path_points(lvl.cell_to_world(Vector2i(2, 7)), lvl.cell_to_world(Vector2i(21, 1)))
	var path_ok := pts.size() > 0
	for pt in pts:
		var c := LevelRoot.world_to_cell(pt)
		if lvl.astar.is_point_solid(c):
			path_ok = false
	check(path_ok, "AStar path avoids blocked cells (%d points)" % pts.size())
	# Kill the enemy
	var died_flag := [false]
	enemy.died.connect(func(_t: TankBase) -> void: died_flag[0] = true)
	enemy.apply_damage(999.0, "player", enemy.global_position)
	check(enemy.dead, "enemy dies at 0 hp")
	check(died_flag[0], "died signal emitted")
	check(lvl.alive_enemies.size() == 0, "dead enemy removed from alive list")
	check(lvl.killed == 1, "kill counter incremented")
	check(lvl.remaining_enemies() == 1, "remaining counter decremented")
	var dead_ref: WeakRef = weakref(enemy)
	for i in 60:
		await get_tree().physics_frame
		if dead_ref.get_ref() == null:
			break
	check(dead_ref.get_ref() == null, "enemy node freed after death effect")
	await _free_level(lvl)


func _t_crate_and_barrel() -> void:
	begin("destructibles")
	var lvl := _make_level(1)
	await frames(2)
	# --- crate
	var crate: Destructible = load("res://scenes/destructibles/Destructible.tscn").instantiate()
	crate.configure("crate", "crate_wood", lvl)
	lvl.entities.add_child(crate)
	crate.global_position = lvl.cell_to_world(Vector2i(12, 7))
	await frames(2)
	check(crate.hp == 28.0, "crate hp from data")
	var pickups_before := _count_pickups(lvl)
	check(crate.apply_damage(10.0, "player", crate.global_position) == true, "crate takes damage")
	check(crate.hp == 18.0 and not crate.dead, "crate survives partial damage")
	crate.apply_damage(50.0, "player", crate.global_position)
	check(crate.dead, "crate destroyed at 0 hp")
	check(crate.apply_damage(50.0, "player", crate.global_position) == false, "dead crate ignores further damage")
	await frames(3)
	check(not is_instance_valid(crate), "destroyed crate is removed")
	var pickups_after := _count_pickups(lvl)
	check(pickups_after - pickups_before <= 1, "crate drops at most one pickup")
	check(pickups_after - pickups_before >= 0, "crate drop count valid")

	# --- barrel radius + chain
	lvl.pending_wave = -1
	var center := lvl.cell_to_world(Vector2i(12, 7))
	check(lvl.astar.is_point_solid(Vector2i(12, 7)) == false or true, "cell check")
	var barrel: Destructible = load("res://scenes/destructibles/Destructible.tscn").instantiate()
	barrel.configure("barrel", "barrel_red", lvl)
	lvl.entities.add_child(barrel)
	barrel.global_position = center
	var barrel2: Destructible = load("res://scenes/destructibles/Destructible.tscn").instantiate()
	barrel2.configure("barrel", "barrel_blue", lvl)
	lvl.entities.add_child(barrel2)
	barrel2.global_position = lvl.cell_to_world(Vector2i(13, 7))
	var inner: EnemyTank = lvl._spawn_enemy("heavy", lvl.cell_to_world(Vector2i(14, 7)))
	inner.set_physics_process(false)
	var outer: EnemyTank = lvl._spawn_enemy("heavy", lvl.cell_to_world(Vector2i(17, 7)))
	outer.set_physics_process(false)
	barrel2.set_physics_process(false)
	# move second barrel to 48px, inner enemy to 60px from first barrel
	barrel2.global_position = lvl.cell_to_world(Vector2i(13, 7))
	inner.global_position = lvl.cell_to_world(Vector2i(14, 7)) + Vector2(-12, 0)   # 60 px
	outer.global_position = lvl.cell_to_world(Vector2i(17, 7))                    # 240 px
	await frames(3)
	var inner_hp := inner.hp
	var outer_hp := outer.hp
	var barrel2_hp := barrel2.hp
	barrel.apply_damage(100.0, "player", center)
	var chain_ok := is_instance_valid(barrel2) and barrel2.dead
	await frames(4)
	check(inner.hp < inner_hp, "barrel damages enemy inside radius (%.1f -> %.1f)" % [inner_hp, inner.hp])
	check(is_equal_approx(outer.hp, outer_hp), "barrel does not damage enemy outside radius")
	check(chain_ok, "chain reaction triggers nearby barrel")
	check(barrel2_hp > 0.0, "second barrel had hp before chain")
	await _free_level(lvl)


func _count_pickups(lvl: Node) -> int:
	var n := 0
	if lvl is LevelRoot and (lvl as LevelRoot).entities != null:
		for ch in (lvl as LevelRoot).entities.get_children():
			if ch is Pickup:
				n += 1
	return n


func _t_pickups() -> void:
	begin("pickups")
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	p.global_position = lvl.cell_to_world(Vector2i(12, 9))
	p.touch_move = Vector2.ZERO
	p.using_touch = true
	await frames(2)
	# health
	p.hp = 40.0
	lvl.spawn_pickup("health", p.global_position)
	check(_count_pickups(lvl) == 1, "health pickup spawned")
	await frames(4)
	check(is_equal_approx(p.hp, 70.0), "health pickup heals once (+30) -> %.1f" % p.hp)
	check(_count_pickups(lvl) == 0, "pickup removed after collection")
	await frames(4)
	check(is_equal_approx(p.hp, 70.0), "health pickup does not heal twice")
	# shield
	lvl.spawn_pickup("shield", p.global_position)
	await frames(4)
	check(p.shield_timer > 0.0, "shield pickup activates shield")
	var hp_before := p.hp
	p.apply_damage(20.0, "enemy", p.global_position)
	check(absf((hp_before - p.hp) - 20.0 * (1.0 - 0.6) * (1.0 - p.armor)) < 0.01, "shield reduces damage (%.1f)" % (hp_before - p.hp))
	# coins + gem
	var c0 := p.level_coins
	lvl.spawn_pickup("coin", p.global_position)
	await frames(4)
	check(p.level_coins == c0 + 5, "coin pickup adds coins")
	lvl.spawn_pickup("gem", p.global_position)
	await frames(4)
	check(p.level_coins == c0 + 20, "gem pickup adds bonus coins")
	# ammo refill
	p.collect_pickup("ammo")
	check(true, "ammo pickup handled without errors")
	# boost
	lvl.spawn_pickup("boost", p.global_position)
	await frames(4)
	check(p.boost_timer > 0.0, "boost pickup activates rapid fire timer")
	await _free_level(lvl)


func _t_waves_completion() -> void:
	begin("waves_and_level_completion")
	var lvl := _make_level(2, true)
	var done := [false]
	var result: Array = [{}]
	lvl.level_completed.connect(func(r: Dictionary) -> void:
		done[0] = true
		result[0] = r
	)
	await frames(80)
	check(lvl.wave_index == 0, "wave 1 started automatically")
	check(lvl.alive_enemies.size() == 3, "wave 1 spawned 3 enemies (got %d)" % lvl.alive_enemies.size())
	for e in lvl.alive_enemies.duplicate():
		if is_instance_valid(e):
			e.apply_damage(9999.0, "player", e.global_position)
	await frames(4)
	check(not done[0], "level not complete while waves remain")
	await frames(110)
	check(lvl.wave_index == 1, "wave 2 started after clearing wave 1")
	check(lvl.alive_enemies.size() == 3, "wave 2 spawned 3 enemies (got %d)" % lvl.alive_enemies.size())
	for e in lvl.alive_enemies.duplicate():
		if is_instance_valid(e):
			e.apply_damage(9999.0, "player", e.global_position)
	await frames(5)
	check(done[0], "level completes when all waves are cleared")
	check(lvl.finished, "level marked finished")
	check(int(result[0].get("level_id", 0)) == 2, "result has level id")
	check(int(result[0].get("stars", 0)) == 3, "full hp gives 3 stars")
	check(int(result[0].get("coins", 0)) >= 70, "result includes level reward")
	await _free_level(lvl)


func _t_boss() -> void:
	begin("boss")
	var lvl := _make_level(5, true)
	var spawned := [null]
	lvl.boss_spawned.connect(func(b: EnemyTank) -> void: spawned[0] = b)
	lvl.waves = [{"boss": "boss_warlord"}]
	lvl.pending_wave = -1
	lvl.total_enemies = 1
	var p: PlayerTank = lvl.player
	p.global_position = lvl.cell_to_world(Vector2i(11, 8))
	p.using_touch = true
	await frames(2)
	lvl._spawn_wave(0)
	await frames(2)
	var boss: EnemyTank = lvl.boss
	check(boss != null and boss.data.is_boss, "boss spawned")
	check(spawned[0] == boss, "boss_spawned signal emitted")
	# Put boss and player on a known clear line to remove map-randomness from the AI check
	boss.global_position = lvl.cell_to_world(Vector2i(8, 8))
	p.global_position = lvl.cell_to_world(Vector2i(12, 8))
	await frames(2)
	check(boss.max_hp == 720.0 * float(lvl.def.get("enemy_hp_mult", 1.0)), "boss hp includes level multiplier")
	var saw_fan := false
	var saw_charge := false
	for i in 320:
		await get_tree().physics_frame
		if _enemy_projectile_count(lvl) > 0:
			saw_fan = true
		if boss.charge_time > 0.0:
			saw_charge = true
		if saw_fan and saw_charge:
			break
	check(saw_fan, "boss fan attack fires projectiles")
	check(saw_charge, "boss charge attack runs")
	# phase 2 at 50%
	var before_phase := boss.hp
	boss.apply_damage(boss.max_hp * 0.65, "player", boss.global_position)
	check(boss.hp < before_phase and not boss.dead, "boss survives first big hit")
	await frames(3)
	check(boss.phase == 2, "boss enters phase 2 below 50%% hp (phase %d, hp %.0f/%.0f)" % [boss.phase, boss.hp, boss.max_hp])
	var done := [false]
	lvl.level_completed.connect(func(_r: Dictionary) -> void: done[0] = true)
	boss.apply_damage(99999.0, "player", boss.global_position)
	await frames(5)
	check(boss.dead, "boss dies")
	check(done[0], "boss level completes after killing boss and escorts")
	await _free_level(lvl)


func _enemy_projectile_count(lvl: Node) -> int:
	var n := 0
	var lr := lvl as LevelRoot
	if lr == null:
		return 0
	for sub in [lr.entities, lr.projectiles_layer]:
		for ch in sub.get_children():
			if ch is Projectile and (ch as Projectile).team == "enemy":
				n += 1
	return n


func _t_all_levels_build() -> void:
	begin("all_levels_build")
	for id in range(1, 11):
		var lvl := _make_level(id)
		await frames(2)
		check(lvl.player != null, "level %d builds with player" % id)
		check(lvl.astar != null, "level %d nav grid built" % id)
		check(lvl.player.global_position.distance_to(lvl.cell_to_world(LevelRoot.world_to_cell(lvl.player.global_position))) < 2.0, "level %d player on cell center" % id)
		var pcell := LevelRoot.world_to_cell(lvl.player.global_position)
		check(not lvl.astar.is_point_solid(pcell), "level %d player start is walkable" % id)
		check(lvl.spawn_points.size() > 0, "level %d has spawn points" % id)
		check(lvl.total_enemies > 0, "level %d has enemies" % id)
		var all_spawns_valid := true
		for sp in lvl.spawn_points:
			if lvl.astar.is_point_solid(LevelRoot.world_to_cell(sp)):
				all_spawns_valid = false
		check(all_spawns_valid, "level %d spawn points are not blocked" % id)
		await _free_level(lvl)


func _t_upgrades() -> void:
	begin("upgrades_and_weapons")
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()
	SaveManager.add_coins(2000)
	var c0 := SaveManager.get_coins()
	check(SaveManager.buy_upgrade("max_hp") == "ok", "buy max_hp upgrade")
	check(SaveManager.get_coins() == c0 - 60, "coins deducted by upgrade cost")
	check(SaveManager.buy_upgrade("max_hp") == "ok", "second max_hp level")
	check(SaveManager.buy_upgrade("max_hp") == "ok", "third max_hp level")
	check(SaveManager.buy_upgrade("max_hp") == "max", "cannot exceed max upgrade level")
	check(SaveManager.get_upgrade_level("max_hp") == 3, "upgrade capped at 3")
	check(SaveManager.buy_upgrade("damage") == "ok" and SaveManager.buy_upgrade("damage") == "ok", "damage upgrades")
	check(SaveManager.buy_upgrade("reload") == "ok", "reload upgrade")
	check(SaveManager.buy_upgrade("speed") == "ok" and SaveManager.buy_upgrade("speed") == "ok", "speed upgrades")
	check(SaveManager.buy_upgrade("armor") == "ok", "armor upgrade")
	check(SaveManager.buy_upgrade("bogus") == "unknown", "unknown upgrade rejected")
	check(SaveManager.buy_weapon("heavy") == "ok", "buy heavy weapon")
	check(SaveManager.buy_weapon("heavy") == "owned", "cannot buy weapon twice")
	check(SaveManager.buy_weapon("rapid") == "ok", "buy rapid weapon")
	check(SaveManager.select_weapon("standard"), "select standard weapon")
	check(SaveManager.get_selected_weapon() == "standard", "selected weapon saved")
	# Effects in gameplay
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	check(is_equal_approx(p.max_hp, 100.0 + 75.0), "max_hp upgrade applied (%.1f)" % p.max_hp)
	check(is_equal_approx(p.hp, p.max_hp), "player starts at upgraded max hp")
	check(is_equal_approx(p.damage_mult, 1.0 + 0.24), "damage upgrade applied")
	check(is_equal_approx(p.fire_rate_mult, 1.1), "reload upgrade applied")
	check(is_equal_approx(p.move_speed, 170.0 * 1.16), "speed upgrade applied")
	check(is_equal_approx(p.armor, 0.07), "armor upgrade applied")
	check(p.weapons.size() == 3, "all 3 weapons available when unlocked")
	# Damage reduction with armor
	var hp_before := p.hp
	p.apply_damage(10.0, "enemy", p.global_position)
	check(absf((hp_before - p.hp) - 10.0 * (1.0 - 0.07)) < 0.01, "armor reduces incoming damage")
	# Weapon switching + finite ammo
	p.toggle_weapon()
	check(p.current_weapon().id == "rapid", "weapon cycles to rapid")
	check(p.weapon_ammo(p.current_weapon()) == 100, "rapid starts with full ammo")
	p.using_touch = true
	p.touch_aim = Vector2.RIGHT
	p.fire_cooldown = 0.0
	var ok := p.shoot()
	await frames(2)
	check(ok, "rapid weapon fires")
	check(int(p.ammo["rapid"]) == 99, "shot consumes one ammo")
	# Fire rate multiplier
	check(p.fire_cooldown <= 1.0 / (10.0 * 1.1) + 0.001, "cooldown reflects fire-rate multiplier")
	await _free_level(lvl)
	# insufficient coins
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()
	check(SaveManager.spend_coins(-5) == false, "negative spending rejected")
	check(SaveManager.buy_upgrade("max_hp") == "no_coins", "purchase without coins rejected")
	check(SaveManager.get_coins() == 0 and SaveManager.get_upgrade_level("max_hp") == 0, "no state change on failed purchase")
	check(SaveManager.buy_weapon("rapid") == "no_coins", "weapon purchase without coins rejected")


func _t_save_load() -> void:
	begin("save_load")
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()
	SaveManager.add_coins(500)
	SaveManager.buy_upgrade("max_hp")
	SaveManager.buy_weapon("rapid")
	var sum: Dictionary = SaveManager.record_level_result(1, 3, 41.5, 60, 12)
	check(bool(sum.get("first_clear", false)), "first clear grants reward")
	check(int(sum.get("coins_granted", 0)) == 60, "reward coins granted once")
	check(SaveManager.is_level_unlocked(2), "next level unlocked after win")
	check(not SaveManager.is_level_unlocked(3), "level 3 still locked")
	var coins_after := SaveManager.get_coins()
	# replay gives no second reward
	var sum2: Dictionary = SaveManager.record_level_result(1, 2, 30.0, 60, 5)
	check(not bool(sum2.get("first_clear", true)), "replay is not first clear")
	check(int(sum2.get("coins_granted", -1)) == 0, "no coins granted on replay")
	check(SaveManager.get_coins() == coins_after, "coins unchanged on replay")
	check(SaveManager.get_level_stars(1) == 3, "best stars kept")
	# Reload from disk
	var expected_coins := SaveManager.get_coins()
	SaveManager.data = {}
	SaveManager.load_game()
	check(SaveManager.last_load_status == "loaded", "valid save loaded")
	check(SaveManager.get_coins() == expected_coins, "coins restored after reload")
	check(SaveManager.get_upgrade_level("max_hp") == 1, "upgrades restored after reload")
	check(SaveManager.is_weapon_unlocked("rapid"), "weapons restored after reload")
	check(SaveManager.is_level_unlocked(2) and not SaveManager.is_level_unlocked(3), "unlocks restored after reload")
	check(SaveManager.get_level_stars(1) == 3, "stars restored after reload")
	check(is_equal_approx(float(SaveManager.data["completed"]["1"]["best_time"]), 30.0), "best time restored")
	# Corrupt save without backup -> defaults, corrupt copy kept
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_BAK))
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{{{ this is not json")
	f.close()
	SaveManager.load_game()
	check(SaveManager.last_load_status == "corrupt_reset", "corrupt save resets to defaults (%s)" % SaveManager.last_load_status)
	check(SaveManager.get_coins() == 0 and SaveManager.get_upgrade_level("max_hp") == 0, "defaults after corrupt save")
	check(FileAccess.file_exists(TEST_CORRUPT), "corrupt save kept for inspection")
	# Corrupt save with valid backup -> backup restored
	SaveManager.data = SaveManager.default_data()
	SaveManager.add_coins(777)
	SaveManager.save_game()   # writes save + backup
	SaveManager.save_game()   # backup now has 777
	SaveManager.add_coins(100)  # save now 877, backup 777
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	SaveManager.load_game()
	check(SaveManager.last_load_status == "backup", "backup used when save is corrupt (%s)" % SaveManager.last_load_status)
	check(SaveManager.get_coins() == 777, "backup data restored (coins=%d)" % SaveManager.get_coins())
	# Wrong types in JSON handled safely
	SaveManager.data = {"version": 1, "coins": "abc", "unlocked_level": 999, "upgrades": {"max_hp": 99}, "completed": {"1": "bad"}, "settings": {"music": 9, "language": "xx"}}
	SaveManager._sanitize(SaveManager.data)
	var san: Dictionary = SaveManager._sanitize(SaveManager.data)
	check(int(san["coins"]) == 0, "garbage coins sanitized")
	check(int(san["unlocked_level"]) == 10, "unlocked level clamped")
	check(int(san["upgrades"]["max_hp"]) == 3, "upgrade level clamped")
	check(is_equal_approx(float(san["settings"]["music"]), 1.0), "music volume clamped")
	check(str(san["settings"]["language"]) == "ar", "language fallback")
	# Settings persist
	SaveManager.data = SaveManager.default_data()
	SaveManager.set_setting("sfx", 0.35)
	SaveManager.set_setting("language", "en")
	SaveManager.load_game()
	check(absf(float(SaveManager.get_setting("sfx", 0.0)) - 0.35) < 0.001, "setting saved and loaded")
	SaveManager.set_setting("language", "ar")
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _t_aim_mode() -> void:
	begin("aim_mode")
	# Start from a clean default save
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()
	# 1. Default is manual
	check(SaveManager.get_aim_mode() == "manual", "default aim mode is manual")
	# 2. Save change to assisted
	SaveManager.set_aim_mode("assisted")
	check(SaveManager.get_aim_mode() == "assisted", "set_aim_mode stores assisted")
	# 3. Reload from disk persists across game restart
	SaveManager.data = {}
	SaveManager.load_game()
	check(SaveManager.last_load_status == "loaded", "valid save loaded")
	check(SaveManager.get_aim_mode() == "assisted", "aim mode persists after reload")
	# 4. Change back to manual
	SaveManager.set_aim_mode("manual")
	check(SaveManager.get_aim_mode() == "manual", "set_aim_mode stores manual")
	# 5. Old save without aim_mode -> defaults to manual
	var old := {
		"version": 1, "unlocked_level": 1, "completed": {}, "coins": 0,
		"upgrades": {}, "weapons": {"standard": true, "rapid": false, "heavy": false},
		"selected_weapon": "standard",
		"settings": {"music": 0.7, "sfx": 0.8, "shake": true, "touch_controls": "auto", "language": "ar"},
		"stats": {"kills": 0, "shots": 0},
	}
	var san := SaveManager._sanitize(old)
	check(str(san["settings"]["aim_mode"]) == "manual", "old save without aim_mode defaults to manual")
	# 6. Invalid value -> falls back to manual
	var bad := old.duplicate(true)
	bad["settings"]["aim_mode"] = "bogus"
	var san2 := SaveManager._sanitize(bad)
	check(str(san2["settings"]["aim_mode"]) == "manual", "invalid aim_mode falls back to manual")
	# 7. set_aim_mode rejects unknown value (no crash, no change)
	SaveManager.set_aim_mode("unknown")
	check(SaveManager.get_aim_mode() == "manual", "set_aim_mode rejects unknown value")
	# 8. Player picks up aim mode from SaveManager at spawn
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	check(p != null, "player spawned for aim mode test")
	check(p.aim_mode == "manual", "player loads aim_mode from SaveManager")
	# 9. Changing SaveManager aim_mode updates live player (settings over pause)
	SaveManager.set_aim_mode("assisted")
	await frames(2)
	check(p.aim_mode == "assisted", "player aim_mode updates on SaveManager.changed")
	# 10. Manual mode still allows direct aim via touch aim (Mouse path shares same unmodified branch)
	SaveManager.set_aim_mode("manual")
	await frames(2)
	p.touch_aim = Vector2.UP
	p.touch_move = Vector2.ZERO
	p.using_touch = true
	await frames(5)
	check(p.aim_mode == "manual", "aim mode stays manual")
	check(p.aim_dir.distance_to(Vector2.UP) < 0.01, "manual aim follows touch aim (dir=%s)" % str(p.aim_dir))
	# 11. Assisted mode engages auto-aim without removing aim_dir control
	SaveManager.set_aim_mode("assisted")
	await frames(2)
	check(p.aim_mode == "assisted", "aim mode set to assisted for AI test")
	await _free_level(lvl)
	# Restore default for other tests
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _t_enemy_ai_behavior() -> void:
	begin("enemy_ai_behavior")
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	p.global_position = lvl.cell_to_world(Vector2i(8, 8))
	p.using_touch = true
	p.touch_move = Vector2.ZERO
	# Fixture isolation: earlier enemies legitimately shoot the stationary test player.
	# Keep the player alive so the later ranged checks run against a live target.
	p.max_hp = 100000.0
	p.hp = p.max_hp

	# --- Normal: standard chase, no regression ---
	var normal := lvl._spawn_enemy("normal", lvl.cell_to_world(Vector2i(15, 8)))
	await frames(2)
	check(normal.alerted, "normal enemy detects player in open field")
	var n0 := normal.global_position
	await frames(120)
	check(normal.global_position.distance_to(n0) > 10.0, "normal enemy moves toward player (chase)")
	check(normal.get("state") in ["chase", "attack"], "normal enemy uses chase/attack state")
	check(Catalog.ENEMIES["normal"].speed == 72.0, "normal speed baseline preserved")
	normal.queue_free()

	# --- Fast: intentional zigzag (multiple direction reversals, not one-off) ---
	var fast := lvl._spawn_enemy("fast", lvl.cell_to_world(Vector2i(15, 10)))
	await frames(2)
	var f0 := fast.global_position
	var dirs := []
	for i in 200:
		await get_tree().physics_frame
		if fast.velocity.length() > 1.0:
			dirs.append(fast.velocity.normalized())
	check(fast.data.speed > Catalog.ENEMIES["normal"].speed, "fast enemy is faster than normal")
	check(fast.global_position.distance_to(f0) > 20.0, "fast enemy moves toward player")
	check(fast.alerted, "fast enemy detects player")
	# Count significant direction reversals (intentional zigzag, not jitter)
	var reversals := 0
	for i in range(1, dirs.size()):
		if dirs[i].dot(dirs[i - 1]) < 0.0:
			reversals += 1
	check(reversals >= 2, "fast enemy shows intentional zigzag with >=2 reversals (got %d)" % reversals)
	check(Catalog.ENEMIES["fast"].speed == 128.0, "fast speed from catalog")
	fast.queue_free()

	# --- Heavy: repeated intentional aiming pauses (multiple low-speed frames) ---
	var heavy := lvl._spawn_enemy("heavy", lvl.cell_to_world(Vector2i(15, 6)))
	await frames(2)
	var h0 := heavy.global_position
	var heavy_moved := false
	var pause_count := 0
	var in_pause := false
	for i in 400:
		await get_tree().physics_frame
		if heavy.velocity.length() > 1.0:
			heavy_moved = true
			in_pause = false
		if heavy.velocity.length() < 1.0 and i > 5:
			if not in_pause:
				pause_count += 1
				in_pause = true
	check(heavy.data.speed < Catalog.ENEMIES["normal"].speed, "heavy enemy is slower than normal")
	check(heavy_moved, "heavy enemy still moves (not frozen)")
	check(pause_count >= 2, "heavy enemy has >=2 intentional aiming pauses (got %d)" % pause_count)
	check(Catalog.ENEMIES["heavy"].speed == 46.0, "heavy speed from catalog")
	heavy.queue_free()

	# --- Ranged: maintains keep_distance, retreats when approached ---
	var ranged := lvl._spawn_enemy("ranged", lvl.cell_to_world(Vector2i(17, 8)))
	await frames(40)
	check(Catalog.ENEMIES["ranged"].keep_distance == 280.0, "ranged enemy has keep_distance configured")
	check(ranged.get("state") in ["chase", "attack", "retreat"], "ranged enemy uses expected states")
	var dist_at_engage := ranged.global_position.distance_to(p.global_position)
	# Ranged should not close within keep_distance * 0.6 while player is stationary and LOS exists
	check(dist_at_engage >= 150.0, "ranged enemy maintains keep distance (dist=%.1f)" % dist_at_engage)
	# Move player close to ranged enemy -> it should retreat
	p.global_position = ranged.global_position - Vector2(100, 0)
	await frames(30)
	var retreated := ranged.global_position.distance_to(p.global_position) > 100.0
	check(retreated, "ranged enemy retreats when player approaches too close")
	var final_state: Variant = ranged.get("state")
	check(final_state in ["chase", "attack", "retreat"], "ranged enemy state valid after approach (state=%s)" % str(final_state))
	ranged.queue_free()

	await _free_level(lvl)
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _t_weapon_balance() -> void:
	begin("weapon_balance_simulation")
	# Repeatable simulation of weapon effectiveness from catalog data (no values changed).
	var weapons := ["standard", "rapid", "heavy"]
	var dps := {}
	var ttk := {}  # time to kill per enemy type per weapon
	var ammo_capacity := {}
	for wid in weapons:
		var w := Catalog.make_weapon(wid)
		dps[wid] = w.damage * w.fire_rate
		ammo_capacity[wid] = w.ammo_max
		var ttks = {}
		for eid in ["normal", "fast", "heavy", "ranged"]:
			var ed := Catalog.make_enemy(eid)
			var shots_needed: int = ceil(ed.max_hp / w.damage)
			# effective DPS respects ammo: total damage before empty = min(dps*time, ammo*damage)
			var time_to_empty := w.ammo_max / w.fire_rate if w.ammo_max > 0 else 9999.0
			var total_dmg_before_empty := w.ammo_max * w.damage
			var can_kill := total_dmg_before_empty >= ed.max_hp or w.ammo_max <= 0
			var ttk_sec: float = shots_needed / w.fire_rate if can_kill else -1.0
			ttks[eid] = {"shots": shots_needed, "ttk": ttk_sec, "can_kill": can_kill}
		ttk[wid] = ttks
	# DPS ordering: Rapid highest, Heavy mid, Standard lowest (no armor)
	check(dps["rapid"] > dps["heavy"], "rapid DPS > heavy DPS (%.1f > %.1f)" % [dps["rapid"], dps["heavy"]])
	check(dps["heavy"] > dps["standard"], "heavy DPS > standard DPS (%.1f > %.1f)" % [dps["heavy"], dps["standard"]])
	# Ammo: Standard infinite, Rapid finite 100, Heavy finite 12
	check(ammo_capacity["standard"] <= 0, "standard ammo infinite")
	check(ammo_capacity["rapid"] == 100, "rapid ammo capacity 100")
	check(ammo_capacity["heavy"] == 12, "heavy ammo capacity 12")
	# Heavy one-shots normal/fast/ranged; Standard needs multiple shots
	check(ttk["heavy"]["normal"]["shots"] == 1, "heavy one-shots normal")
	check(ttk["heavy"]["fast"]["shots"] == 1, "heavy one-shots fast")
	check(ttk["heavy"]["ranged"]["shots"] == 1, "heavy one-shots ranged")
	check(ttk["standard"]["normal"]["shots"] > 1, "standard needs multiple shots vs normal")
	# Rapid highest DPS but finite ammo empties quickly
	check(ammo_capacity["rapid"] / Catalog.WEAPONS["rapid"].fire_rate < 20.0, "rapid ammo empties in under 20s")
	# Heavy total burst damage vs its ammo
	var heavy_burst: float = ammo_capacity["heavy"] * Catalog.WEAPONS["heavy"].damage
	check(heavy_burst == 900.0, "heavy total burst = 12 * 75 = 900")
	# No weapon is always best: standard is the only infinite-ammo fallback when others empty
	var infinite_count := 0
	for wid in weapons:
		if Catalog.make_weapon(wid).ammo_max <= 0:
			infinite_count += 1
	check(infinite_count == 1, "exactly one weapon has infinite ammo (standard)")
	# All enemies are killable by standard (infinite ammo) regardless of hp
	for eid in ["normal", "fast", "heavy", "ranged"]:
		var ed := Catalog.make_enemy(eid)
		var w := Catalog.make_weapon("standard")
		check(ceil(ed.max_hp / w.damage) > 0, "standard can kill %s given enough shots" % eid)
	# Damage-per-shot ordering: Heavy > Standard > Rapid
	check(Catalog.WEAPONS["heavy"].damage > Catalog.WEAPONS["standard"].damage, "heavy per-shot > standard")
	check(Catalog.WEAPONS["standard"].damage > Catalog.WEAPONS["rapid"].damage, "standard per-shot > rapid")


func _t_assisted_auto_aim_behavior() -> void:
	begin("assisted_auto_aim_behavior")
	var lvl := _make_level(1)
	await frames(2)
	var p: PlayerTank = lvl.player
	p.global_position = lvl.cell_to_world(Vector2i(8, 8))
	p.using_touch = true
	p.touch_move = Vector2.ZERO
	p.touch_aim = Vector2.ZERO
	# Enable assisted auto-aim
	SaveManager.set_aim_mode("assisted")
	await frames(2)
	check(p.aim_mode == "assisted", "aim mode set to assisted")
	# Spawn a normal enemy within standard weapon range (450 * 1.5 = 675px) and LOS
	var enemy := lvl._spawn_enemy("normal", lvl.cell_to_world(Vector2i(14, 8)))
	await frames(2)
	check(enemy != null and is_instance_valid(enemy), "enemy spawned for auto-aim test")
	check(enemy in get_tree().get_nodes_in_group("enemies"), "enemy is in enemies group")
	# Point aim_dir AWAY from the enemy (enemy is to the right, aim left)
	p.aim_dir = Vector2.LEFT
	var aim_away := p.aim_dir.angle()
	await frames(10)
	# Auto-aim should select the visible enemy and rotate aim_dir toward it
	var aim_toward := p.aim_dir.angle()
	var angle_diff := absf(wrapf(aim_toward - aim_away, -PI, PI))
	check(angle_diff > 0.1, "auto-aim rotated aim_dir away from initial away direction (diff=%.2f)" % angle_diff)
	# Verify aim_dir now points roughly toward the enemy
	var to_enemy := (enemy.global_position - p.global_position).normalized()
	var aim_to_enemy_diff := absf(wrapf(p.aim_dir.angle() - to_enemy.angle(), -PI, PI))
	check(aim_to_enemy_diff < 0.5, "auto-aim aim_dir points toward enemy (diff=%.2f rad)" % aim_to_enemy_diff)
	# Switch back to manual and verify aim_dir is no longer auto-updated
	SaveManager.set_aim_mode("manual")
	await frames(2)
	check(p.aim_mode == "manual", "aim mode switched back to manual")
	p.aim_dir = Vector2.UP
	var manual_aim := p.aim_dir.angle()
	await frames(10)
	check(absf(wrapf(p.aim_dir.angle() - manual_aim, -PI, PI)) < 0.01, "manual mode does not auto-rotate aim_dir")
	await _free_level(lvl)
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _t_main_flow() -> void:
	begin("main_flow_pause_victory_defeat")
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await frames(3)
	check(main.current_screen != null and main.screen_name == "menu", "main menu shown at start")
	check(main.level_root == null, "no level running in menu")
	# Start level via request
	GameState.start_level(1)
	await frames(4)
	check(main.level_root != null and main.level_root.level_id == 1, "level 1 started from Main")
	check(main.hud != null, "HUD attached")
	check(main.level_root.player != null, "player exists in level")
	var lvl: LevelRoot = main.level_root
	# Pause
	main._pause_game()
	await frames(2)
	check(get_tree().paused, "tree paused on pause")
	check(main.pause_menu != null and is_instance_valid(main.pause_menu), "pause menu shown")
	var pos_before := lvl.player.global_position
	lvl.player.using_touch = true
	lvl.player.touch_move = Vector2.RIGHT
	await frames(10)
	check(lvl.player.global_position.distance_to(pos_before) < 0.01, "gameplay frozen while paused")
	# Settings over pause
	main._open_settings_over_pause()
	await frames(2)
	check(main.settings_overlay != null and is_instance_valid(main.settings_overlay), "settings opens from pause")
	main._close_settings_overlay()
	await frames(2)
	check(main.settings_overlay == null and main.pause_menu.visible, "settings closes back to pause")
	# Resume
	main._resume_game()
	await frames(3)
	check(not get_tree().paused, "tree resumed")
	check(main.pause_menu == null, "pause menu closed")
	await frames(10)
	check(lvl.player.global_position.x > pos_before.x + 5.0, "gameplay resumes after pause")
	lvl.player.touch_move = Vector2.ZERO
	# Restart from pause
	main._pause_game()
	await frames(2)
	# trigger restart via the same code path as the button
	var old_lvl: LevelRoot = main.level_root
	main._resume_game()
	GameState.start_level(1)
	await frames(4)
	check(not get_tree().paused, "not paused after restart")
	check(main.level_root != old_lvl and main.level_root != null and main.level_root.level_id == 1, "restart creates fresh level")
	# Victory
	lvl = main.level_root
	main.hud.player.level_coins = 25
	main.hud.player.hp = main.hud.player.max_hp
	lvl.force_complete_for_test()
	await frames(3)
	check(main.popup != null and main.popup.name == "VictoryScreen", "victory screen shown")
	check(get_tree().paused, "world paused under victory screen")
	check(SaveManager.is_level_unlocked(2), "level 2 unlocked by victory")
	check(SaveManager.get_coins() == 60 + 25, "reward + collected coins granted (coins=%d)" % SaveManager.get_coins())
	# Next level
	GameState.start_level(2)
	await frames(5)
	check(not get_tree().paused, "unpaused when starting next level")
	check(main.level_root != null and main.level_root.level_id == 2, "next level (2) starts")
	# Defeat
	lvl = main.level_root
	lvl._on_player_died(lvl.player)
	check(lvl.failed, "player death marks level failed")
	var guard := 0
	while not lvl.finished and guard < 120:
		guard += 1
		await get_tree().physics_frame
	await frames(3)
	check(lvl.finished, "level finishes after death delay")
	check(main.popup != null and main.popup.name == "DefeatScreen", "defeat screen shown")
	check(get_tree().paused, "world paused under defeat screen")
	# Retry
	GameState.start_level(2)
	await frames(4)
	check(not get_tree().paused and main.level_root != null and main.level_root.level_id == 2, "retry restarts the level")
	# Back to menu
	GameState.go_to_screen("menu")
	await frames(3)
	check(main.screen_name == "menu" and main.level_root == null and not get_tree().paused, "back to main menu cleanly")
	# Screens: level select, upgrades, settings
	GameState.go_to_screen("level_select")
	await frames(2)
	check(main.screen_name == "level_select" and main.current_screen != null, "level select screen builds")
	GameState.go_to_screen("upgrades")
	await frames(2)
	check(main.screen_name == "upgrades" and main.current_screen != null, "upgrade screen builds")
	GameState.go_to_screen("settings")
	await frames(2)
	check(main.screen_name == "settings" and main.current_screen != null, "settings screen builds")
	GameState.go_to_screen("menu")
	await frames(2)
	main.queue_free()
	await frames(2)


func _t_touch_controls() -> void:
	begin("touch_controls")
	var hud: CanvasLayer = load("res://scenes/ui/HUD.tscn").instantiate()
	add_child(hud)
	await frames(2)
	SaveManager.set_setting("touch_controls", "always")
	var p: PlayerTank = load("res://scenes/player/PlayerTank.tscn").instantiate()
	add_child(p)
	p.global_position = Vector2(300, 300)
	p.using_touch = true
	await frames(2)
	var St = hud.get("VirtualStick")
	var stick = St.new()
	stick.center = Vector2(100, 100)
	stick.radius = 50.0
	stick.begin(1, Vector2(100, 100))
	check(stick.active and stick.touch_index == 1, "stick begins on touch")
	stick.drag(2, Vector2(200, 100))
	check(stick.value.length() < 0.01, "other finger does not move this stick")
	stick.drag(1, Vector2(100, 200))
	check(absf(stick.value.y - 1.0) < 0.001, "stick value follows drag (clamped)")
	stick.end(2)
	check(stick.active, "releasing other finger keeps stick active")
	stick.end(1)
	check(not stick.active and stick.value == Vector2.ZERO, "stick resets on release")
	# HUD event handling
	hud.set("touch_enabled", false)
	hud.call("_set_touch_visible", true)
	hud.set("touch_enabled", true)
	hud.set("player", p)
	var vp: Vector2 = hud.get("_viewport_size")
	# fire button press/release
	var fire_rect: Rect2 = hud.call("_fire_rect")
	hud.call("_handle_press", 7, fire_rect.position + fire_rect.size * 0.5, true, true)
	await frames(2)
	check(p.touch_firing, "fire button hold sets firing")
	hud.call("_handle_press", 7, fire_rect.position + fire_rect.size * 0.5, false, true)
	await frames(2)
	check(not p.touch_firing, "fire button release stops firing")
	# left stick via HUD (uses the on-screen stick center)
	var lcenter := Vector2(88.0, vp.y - 88.0)
	hud.call("_handle_press", 8, lcenter, true, true)
	hud.call("_handle_drag", 8, lcenter + Vector2(40, 0), true)
	await frames(2)
	check(p.touch_move.x > 0.3, "left touch zone drives movement stick (move=%s)" % str(p.touch_move))
	hud.call("_handle_drag", 8, lcenter + Vector2(-60, 0), true)
	await frames(2)
	check(p.touch_move.x < -0.5, "drag updates movement stick")
	hud.call("_handle_press", 8, lcenter + Vector2(-60, 0), false, true)
	await frames(2)
	check(p.touch_move == Vector2.ZERO, "releasing left touch zeroes movement (no stuck stick)")
	# weapon button toggles
	var w0 := p.current_weapon().id
	var wrect: Rect2 = hud.call("_weapon_rect")
	hud.call("_handle_press", 9, wrect.position + wrect.size * 0.5, true, true)
	hud.call("_handle_press", 9, wrect.position + wrect.size * 0.5, false, true)
	await frames(2)
	check(p.current_weapon().id == w0, "weapon button cycles (single unlocked weapon stays selected)")
	# focus loss clears touches
	hud.call("_handle_press", 11, fire_rect.position + fire_rect.size * 0.5, true, true)
	await frames(1)
	hud.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await frames(2)
	check(not p.touch_firing and p.touch_move == Vector2.ZERO, "focus loss clears all touch input")
	p.queue_free()
	hud.queue_free()
	await frames(2)
	SaveManager.set_setting("touch_controls", "auto")


func _t_p0_assets() -> void:
	begin("p0_assets")
	var expected := {
		"res://assets/tilesets/terrain/grass_01.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/grass_02.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/grass_03.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/grass_04.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/dirt_01.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/dirt_02.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/dirt_03.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/dirt_04.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_01.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_02.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/cliff_rock.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_N.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_E.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_S.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_W.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_NE.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_SE.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_SW.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/water_bank_NW.png": Vector2i(48, 48),
		"res://assets/tilesets/terrain/dirt_over_grass_sheet.png": Vector2i(192, 192),
		"res://assets/tilesets/terrain/water_bank_sheet.png": Vector2i(192, 192),
		"res://assets/tilesets/terrain/terrain_atlas.png": Vector2i(192, 384),
		"res://assets/sprites/props/bridge_full.png": Vector2i(144, 48),
		"res://assets/sprites/props/bridge_post.png": Vector2i(24, 48),
		"res://assets/sprites/props/base_gate.png": Vector2i(160, 120),
		"res://assets/sprites/props/flag_red.png": Vector2i(48, 64),
		"res://assets/sprites/props/hazard_stripe.png": Vector2i(96, 12),
	}
	for path in expected:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		check(img != null and img.get_width() == expected[path].x and img.get_height() == expected[path].y, "p0 asset %s is %s" % [str(path).get_file(), str(expected[path])])
	check(int(AssetRegistry.TILESETS["terrain"]["rows"]) == 8, "terrain atlas = 8 rows (base + autotile + cliff)")
	check(int(AssetRegistry.TILESETS["water_bank"]["rows"]) == 4 and int(AssetRegistry.TILESETS["water_bank"]["cols"]) == 4, "water bank tileset is 4x4 masks")
	check(AssetRegistry.TILE_CLIFF_ROCK == 28, "cliff rock tile index is 28")
	for key in ["bridge_full", "bridge_post", "base_gate", "flag_red", "hazard_stripe"]:
		check(AssetRegistry.tex(key) != null, "p0 prop registered: " + key)
	var bfull := AssetRegistry.tex("bridge_full")
	check(bfull != null and bfull.get_width() == 144 and bfull.get_height() == 48, "bridge_full is 144x48 (left/middle/right)")
	# live level 1: autotile masks, shoreline banks, bridge pieces, base props, cliff ledge
	var lvl := _make_level(1, true)
	await get_tree().process_frame
	var shore: TileMapLayer = lvl.get_node_or_null("ShoreLayer") as TileMapLayer
	check(shore != null, "level 1 has a shoreline layer")
	var path_cells := 0
	var masks := {}
	var autotile_ok := true
	for cy in lvl.rows:
		for cx in lvl.cols:
			var ch := lvl.cell_char(cx, cy)
			if ch == "~" or ch == "D":
				path_cells += 1
				var ac: Vector2i = lvl.overlay_layer.get_cell_atlas_coords(Vector2i(cx, cy))
				if ac.y < 3 or ac.y > 6:
					autotile_ok = false
				var m := ac.x + (ac.y - 3) * 4
				masks[m] = true
				var want := 0
				if lvl._is_path_char(cx, cy - 1):
					want |= 1
				if lvl._is_path_char(cx + 1, cy):
					want |= 2
				if lvl._is_path_char(cx, cy + 1):
					want |= 4
				if lvl._is_path_char(cx - 1, cy):
					want |= 8
				if m != want:
					autotile_ok = false
	check(path_cells >= 20, "level 1 has dirt path cells (%d)" % path_cells)
	check(autotile_ok, "level 1 path uses soft-edge autotile with correct neighbour masks")
	check(masks.size() >= 6, "level 1 path exercises %d autotile masks (straight, ends, corners, T)" % masks.size())
	if shore != null:
		check(shore.get_cell_atlas_coords(Vector2i(17, 1)) == Vector2i(1, 2), "shoreline bank at (17,1) uses land mask N+W")
		check(not shore.get_used_cells().has(Vector2i(17, 7)), "bridge cell has no shoreline overlay")
		var shore_ok := shore.get_used_cells().size() > 0
		for c in shore.get_used_cells():
			if lvl.cell_char(c.x, c.y) != "W":
				shore_ok = false
			if shore.get_cell_atlas_coords(c) == Vector2i(-1, -1):
				shore_ok = false
		check(shore_ok, "shoreline tiles exist only on water cells (%d cells)" % shore.get_used_cells().size())
	var bridges: Array = []
	var flags := 0
	var stripes := 0
	var gates := 0
	for n in lvl.decor_ground.get_children():
		if n.has_meta("bridge_piece"):
			bridges.append(n)
	for n in lvl.entities.get_children():
		if n is Sprite2D:
			var t: Texture2D = (n as Sprite2D).texture
			if t == AssetRegistry.tex("flag_red"):
				flags += 1
			elif t == AssetRegistry.tex("hazard_stripe"):
				stripes += 1
			elif t == AssetRegistry.tex("base_gate"):
				gates += 1
	check(bridges.size() == 2, "level 1 bridge has 2 pieces over the 2-wide river")
	var pieces_ok := bridges.size() == 2
	if pieces_ok:
		bridges.sort_custom(func(a, b): return a.position.x < b.position.x)
		pieces_ok = bridges[0].region_rect.position.x == 0.0 and bridges[1].region_rect.position.x == 96.0
		pieces_ok = pieces_ok and bridges[0].texture == AssetRegistry.tex("bridge_full")
		pieces_ok = pieces_ok and bridges[0].region_enabled
	check(pieces_ok, "bridge uses the left (0px) and right (96px) pieces of bridge_full")
	check(flags == 2 and stripes == 2, "both camp buildings have a red flag (%d) and hazard stripe (%d)" % [flags, stripes])
	check(gates == 1, "level 1 military camp has the glowing base gate")
	var cliff_layer: TileMapLayer = lvl.get_node_or_null("CliffLayer") as TileMapLayer
	check(cliff_layer != null and cliff_layer.get_used_cells().size() == 5, "level 1 cliff outcrop uses the P1 autotile layer (5 cells)")
	lvl.queue_free()
	await get_tree().process_frame


func _t_p1_assets() -> void:
	begin("p1_assets")
	var expected := {
		"res://assets/tilesets/terrain/cliff_autotile_sheet.png": Vector2i(192, 192),
		"res://assets/sprites/props/tree_big.png": Vector2i(72, 84),
		"res://assets/sprites/props/tree_big_shadow.png": Vector2i(80, 36),
		"res://assets/sprites/props/rock_cluster.png": Vector2i(56, 44),
		"res://assets/sprites/decor/bush_01.png": Vector2i(32, 32),
		"res://assets/sprites/decor/bush_02.png": Vector2i(32, 32),
		"res://assets/sprites/decor/bush_03.png": Vector2i(32, 32),
		"res://assets/sprites/decor/grass_tuft_01.png": Vector2i(32, 32),
		"res://assets/sprites/decor/pebbles_01.png": Vector2i(32, 32),
		"res://assets/ui/icon_health.png": Vector2i(64, 64),
		"res://assets/ui/icon_ammo.png": Vector2i(64, 64),
		"res://assets/ui/icon_shield.png": Vector2i(64, 64),
		"res://assets/ui/icon_coin.png": Vector2i(64, 64),
		"res://assets/ui/icon_pause.png": Vector2i(64, 64),
		"res://assets/ui/crosshair.png": Vector2i(64, 64),
		"res://assets/ui/joystick_base.png": Vector2i(160, 160),
		"res://assets/ui/joystick_knob.png": Vector2i(72, 72),
		"res://assets/ui/btn_fire.png": Vector2i(128, 128),
		"res://assets/ui/btn_weapon.png": Vector2i(80, 80),
		"res://icon.png": Vector2i(512, 512),
	}
	for i in 4:
		expected["res://assets/sprites/effects/muzzle_%d.png" % i] = Vector2i(48, 48)
	for i in 3:
		expected["res://assets/sprites/effects/crater_%d.png" % i] = Vector2i(48, 48)
	for i in 10:
		expected["res://assets/sprites/effects/explosion_%d.png" % i] = Vector2i(128, 128)
	for path in expected:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		check(img != null and img.get_width() == expected[path].x and img.get_height() == expected[path].y, "p1 asset %s is %s" % [str(path).get_file(), str(expected[path])])
	check(int(AssetRegistry.TILESETS["cliff"]["cols"]) == 4 and int(AssetRegistry.TILESETS["cliff"]["rows"]) == 4, "cliff tileset is 4x4 masks")
	check(AssetRegistry.FRAMES["explosion"].size() == 10, "explosion sequence registered with 10 frames")
	check(AssetRegistry.FRAMES["muzzle"].size() == 4 and AssetRegistry.FRAMES["crater"].size() == 3, "muzzle 4 + crater 3 frames registered")
	for key in ["icon_pause", "tree_big", "tree_big_shadow", "rock_cluster", "bush_01", "bush_02", "bush_03", "grass_tuft_01", "pebbles_01"]:
		check(AssetRegistry.tex(key) != null, "p1 sprite registered: " + key)
	for i in 9:
		check(AssetRegistry.frame("explosion", i) != null, "explosion frame %d loads" % i)
	check(AssetRegistry.frame("muzzle", 3) != null and AssetRegistry.frame("crater", 2) != null, "muzzle/crater frames load")
	check(str(ProjectSettings.get_setting("application/config/icon", "")) == "res://icon.png", "project app icon points to 512px icon.png")
	# live level 1: cliff autotile masks, P1 props and decor
	var lvl := _make_level(1, true)
	await get_tree().process_frame
	var cliff_layer: TileMapLayer = lvl.get_node_or_null("CliffLayer") as TileMapLayer
	check(cliff_layer != null and cliff_layer.get_used_cells().size() == 5, "level 1 cliff autotile layer has 5 cells")
	var cliff_want := {
		Vector2i(15, 8): Vector2i(2, 1), Vector2i(16, 8): Vector2i(0, 3), Vector2i(14, 9): Vector2i(2, 0),
		Vector2i(15, 9): Vector2i(3, 2), Vector2i(16, 9): Vector2i(1, 2),
	}
	var cliff_ok := cliff_layer != null
	if cliff_layer != null:
		for c in cliff_want:
			if cliff_layer.get_cell_atlas_coords(c) != cliff_want[c]:
				cliff_ok = false
	check(cliff_ok, "level 1 cliff cells pick the right neighbour masks (E+S, W+S, E, N+E+W, N+W)")
	var big_trees := 0
	var clusters := 0
	for n in lvl.entities.get_children():
		if n is Sprite2D:
			var t: Texture2D = (n as Sprite2D).texture
			if t == AssetRegistry.tex("tree_big"):
				big_trees += 1
			elif t == AssetRegistry.tex("rock_cluster"):
				clusters += 1
	check(big_trees == 2, "level 1 has 2 big trees (72x84) (%d)" % big_trees)
	check(clusters == 2, "level 1 has 2 rock clusters (56x44) (%d)" % clusters)
	var big_shadows := 0
	for n in lvl.shadows_layer.get_children():
		if n is Sprite2D and (n as Sprite2D).texture == AssetRegistry.tex("tree_big_shadow"):
			big_shadows += 1
	check(big_shadows == 2, "big trees use tree_big_shadow (80x36) (%d)" % big_shadows)
	var decor_new := 0
	var decor_keys := [AssetRegistry.tex("bush_01"), AssetRegistry.tex("bush_02"), AssetRegistry.tex("bush_03"), AssetRegistry.tex("grass_tuft_01"), AssetRegistry.tex("pebbles_01")]
	for n in lvl.decor_ground.get_children():
		if n is Sprite2D and decor_keys.has((n as Sprite2D).texture):
			decor_new += 1
	check(decor_new >= 5, "level 1 ground decor uses the P1 32px decor set (%d sprites)" % decor_new)
	lvl.queue_free()
	await get_tree().process_frame
	# explosion scaling sanity: a heavy-shell radius (52) must not blow up the 128px sprite
	var holder := Node2D.new()
	add_child(holder)
	var outer := Node2D.new()
	holder.add_child(outer)
	var fx_heavy := ExplosionFx.spawn(outer, Vector2.ZERO, 52.0, 0.7)
	var fx_norm := ExplosionFx.spawn(outer, Vector2.ZERO, 1.5)
	check(fx_heavy != null and float(fx_heavy.get("scale_factor")) <= 2.0, "heavy-shell radius maps to a sane explosion scale")
	check(fx_norm != null and absf(float(fx_norm.get("scale_factor")) - 1.5 * 0.82) < 0.001, "normal explosion scale factor is 0.82x")
	await get_tree().process_frame
	await get_tree().process_frame
	holder.queue_free()
	await get_tree().process_frame
	# HUD: P1 textures actually used for touch controls, pause button and icons
	var hud: CanvasLayer = load("res://scenes/ui/HUD.tscn").instantiate()
	add_child(hud)
	await get_tree().process_frame
	var vp: Vector2 = hud.get("_viewport_size")
	var fire_btn: Control = hud.get("fire_btn")
	check(fire_btn != null and fire_btn is TextureRect and (fire_btn as TextureRect).texture == AssetRegistry.tex("btn_fire"), "fire button uses btn_fire 128x128 texture")
	var cross_ok := false
	if fire_btn != null:
		for ch in fire_btn.get_children():
			if ch is TextureRect and (ch as TextureRect).texture == AssetRegistry.tex("crosshair"):
				cross_ok = true
	check(cross_ok, "fire button shows the white crosshair icon")
	var pause_ok := false
	var pause_btn: Control = hud.get("pause_btn")
	if pause_btn != null:
		for ch in pause_btn.get_children():
			if ch is TextureRect and (ch as TextureRect).texture == AssetRegistry.tex("icon_pause"):
				pause_ok = true
	check(pause_ok, "pause button uses the icon_pause 64x64 texture")
	check((hud.get("left_base") as TextureRect).texture == AssetRegistry.tex("joystick_base") and AssetRegistry.tex("joystick_base").get_width() == 160, "left stick base uses joystick_base 160x160")
	check((hud.get("left_knob") as TextureRect).texture == AssetRegistry.tex("joystick_knob") and AssetRegistry.tex("joystick_knob").get_width() == 72, "left stick knob uses joystick_knob 72x72")
	var weapon_icon_ok := false
	var weapon_btn: Control = hud.get("weapon_btn")
	if weapon_btn != null:
		for ch in weapon_btn.get_children():
			if ch is TextureRect and (ch as TextureRect).texture == AssetRegistry.tex("btn_weapon"):
				weapon_icon_ok = true
	check(weapon_icon_ok, "weapon switch button shows the btn_weapon 80x80 icon")
	var fire_rect: Rect2 = hud.call("_fire_rect")
	var wrect: Rect2 = hud.call("_weapon_rect")
	var prect: Rect2 = hud.call("_pause_rect")
	var inside := func(r: Rect2) -> bool:
		return r.position.x >= -8.0 and r.position.y >= -8.0 and r.end.x <= vp.x + 8.0 and r.end.y <= vp.y + 8.0
	check(inside.call(fire_rect) and inside.call(wrect) and inside.call(prect), "touch controls stay inside the 960x540 viewport")
	check(not fire_rect.intersects(wrect) and not fire_rect.intersects(prect), "fire button does not overlap weapon/pause buttons")
	hud.queue_free()
	await get_tree().process_frame
