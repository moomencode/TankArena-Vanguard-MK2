extends Node
## Phase A visual acceptance capture runner (Before / After, deterministic framing).
## Run (windowed, needs a display):
##   godot --path TankArena res://tests/PhaseACaptureRunner.tscn -- --out=D:/TANK_ARENA_/TankArena/reports/screenshots_phase_a/before
## Captures the real Main scene inside exact-size SubViewports at 960x540 (16:9)
## and 2400x1080 (20:9, logical 1200x540). Uses an isolated save file.
## The runner only reads public scene state + calls stable HUD methods, so the
## same script produces comparable Before (pre-Phase-A) and After captures.

const CAP_SAVE := "user://phase_a_capture_save.json"
const CAP_BAK := "user://phase_a_capture_save.bak.json"
const CAP_CORRUPT := "user://phase_a_capture_save.corrupt.json"

var _out_root: String = ""
var _real_paths: Dictionary = {}
var _real_save: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out_root = _parse_out_dir()
	_real_paths = {"save": SaveManager.save_path, "bak": SaveManager.backup_path, "corrupt": SaveManager.corrupt_path}
	_real_save = SaveManager.data.duplicate(true)
	call_deferred("_run")


func _parse_out_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			var p := a.substr(6).strip_edges().trim_prefix("\"").trim_suffix("\"")
			if p.begins_with("res://") or p.begins_with("user://"):
				return ProjectSettings.globalize_path(p)
			return p
	return ProjectSettings.globalize_path("res://reports/screenshots_phase_a/run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _use_capture_save() -> void:
	SaveManager.save_path = CAP_SAVE
	SaveManager.backup_path = CAP_BAK
	SaveManager.corrupt_path = CAP_CORRUPT
	for p in [CAP_SAVE, CAP_BAK, CAP_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_use_default_capture_data()


func _use_default_capture_data() -> void:
	SaveManager.data = SaveManager.default_data()
	SaveManager.data["settings"]["music"] = 0.7
	SaveManager.data["settings"]["sfx"] = 0.8
	SaveManager.data["settings"]["touch_controls"] = "always"
	SaveManager.data["settings"]["language"] = "ar"
	Loc.lang = "ar"
	SaveManager.save_game()


func _restore_real_save_in_memory() -> void:
	for p in [CAP_SAVE, CAP_BAK, CAP_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.save_path = str(_real_paths["save"])
	SaveManager.backup_path = str(_real_paths["bak"])
	SaveManager.corrupt_path = str(_real_paths["corrupt"])
	SaveManager.data = _real_save


func _capture(sv: SubViewport, folder: String, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	var path := folder + "/" + shot_name + ".png"
	var err := img.save_png(path)
	print("PHASE_A_SHOT ", shot_name, " ", img.get_size(), " err=", err)


func _reset_camera(p: PlayerTank) -> void:
	var cam := p.get_node_or_null("Camera")
	if cam != null and cam.has_method("reset_smoothing"):
		cam.call("reset_smoothing")


func _freeze_enemies(lvl: LevelRoot) -> void:
	if lvl == null:
		return
	for e in lvl.alive_enemies:
		if is_instance_valid(e):
			e.set_physics_process(false)


func _on_enemy(shot_name: String) -> String:
	return shot_name


func _run() -> void:
	_use_capture_save()
	DirAccess.make_dir_recursive_absolute(_out_root)
	await _capture_resolution(Vector2i(960, 540), Vector2i(960, 540), "960x540")
	await _capture_resolution(Vector2i(2400, 1080), Vector2i(1200, 540), "2400x1080")
	_restore_real_save_in_memory()
	print("PHASE_A_CAPTURE_DONE")
	get_tree().quit(0)


func _capture_resolution(px: Vector2i, logical: Vector2i, label: String) -> void:
	var folder := _out_root + "/" + label
	DirAccess.make_dir_recursive_absolute(folder)
	get_tree().paused = false
	_use_default_capture_data()
	var sv := SubViewport.new()
	sv.name = "CaptureViewport_" + label
	sv.size = px
	sv.size_2d_override = logical
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_disable_input = true
	add_child(sv)
	await _frames(2)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	sv.add_child(main)
	await _frames(3)
	await _wait(0.4)

	# ---------------------------------------------------------------- level 1
	GameState.start_level(1)
	await _wait(1.5)
	var lvl: LevelRoot = main.level_root
	if lvl == null or lvl.player == null:
		push_error("PhaseACapture: level 1 did not start")
		sv.queue_free()
		return
	var hud: CanvasLayer = main.hud
	var p: PlayerTank = lvl.player
	_freeze_enemies(lvl)
	p.global_position = lvl.cell_to_world(Vector2i(12, 8))
	_reset_camera(p)
	p.hp = p.max_hp
	p.using_touch = true
	p.rotation = 0.0
	p.fire_cooldown = 30.0
	if lvl.alive_enemies.size() > 0:
		var e0: EnemyTank = lvl.alive_enemies[0]
		e0.global_position = lvl.cell_to_world(Vector2i(15, 7))
		e0.rotation = 0.3
	var rs = hud.get("right_stick")
	if rs != null:
		rs.value = Vector2(0.95, -0.28)
		rs.active = true
		rs.touch_index = 77
	await _frames(2)
	await _wait(0.30)
	await _capture(sv, folder, "01_terrain_road_tanks_" + label)

	# tanks mid-turn: hull/turret art snapped to the in-between body angle while
	# the enemy sits at a contrasting angle (TankBase._update_tank_facing).
	p.input_enabled = false
	p.aim_dir = Vector2.LEFT
	if rs != null:
		rs.value = Vector2.ZERO
		rs.active = false
		rs.touch_index = -999
	p.rotation = 0.78
	p.touch_aim = Vector2.ZERO
	if lvl.alive_enemies.size() > 0 and is_instance_valid(lvl.alive_enemies[0]):
		(lvl.alive_enemies[0] as EnemyTank).rotation = -0.65
	await _frames(3)
	await _capture(sv, folder, "02_tanks_turning_" + label)
	p.input_enabled = true
	if lvl.alive_enemies.size() > 0 and is_instance_valid(lvl.alive_enemies[0]):
		(lvl.alive_enemies[0] as EnemyTank).rotation = 0.3

	# real touch sequence: left stick + right stick + fire simultaneously (multi-touch)
	p.global_position = lvl.cell_to_world(Vector2i(11, 8))
	_reset_camera(p)
	p.hp = p.max_hp
	p.rotation = 0.0
	p.fire_cooldown = 30.0
	await _frames(2)
	var ls = hud.get("left_stick")
	var lc: Vector2 = ls.center
	var rc: Vector2 = rs.center
	var fire_center: Vector2 = (hud.call("_fire_rect") as Rect2).get_center()
	hud.call("_handle_press", 8, lc, true, true)
	hud.call("_handle_drag", 8, lc + Vector2(30, -16), true)
	hud.call("_handle_press", 9, rc, true, true)
	hud.call("_handle_drag", 9, rc + Vector2(30, -22), true)
	hud.call("_handle_press", 10, fire_center, true, true)
	await _frames(2)
	await _wait(0.22)
	await _capture(sv, folder, "03_touch_controls_active_" + label)
	hud.call("_handle_press", 10, fire_center, false, true)
	hud.call("_handle_press", 8, lc + Vector2(30, -16), false, true)
	hud.call("_handle_press", 9, rc + Vector2(30, -22), false, true)
	await _frames(3)

	# firing + explosion
	p.global_position = lvl.cell_to_world(Vector2i(12, 8))
	_reset_camera(p)
	p.hp = p.max_hp
	p.rotation = 0.0
	var target_pos := lvl.cell_to_world(Vector2i(15, 7))
	if lvl.alive_enemies.size() > 0 and is_instance_valid(lvl.alive_enemies[0]):
		target_pos = (lvl.alive_enemies[0] as EnemyTank).global_position
	var aim := (target_pos - p.global_position).normalized()
	if rs != null:
		rs.value = aim
		rs.active = true
		rs.touch_index = 78
	await _frames(2)
	await _wait(0.10)
	p.fire_cooldown = 0.0
	ExplosionFx.spawn(lvl.effects_layer, target_pos, 1.15)
	await _wait(0.07)
	await _capture(sv, folder, "04_combat_fire_explosion_" + label)
	if rs != null:
		rs.value = Vector2.ZERO
		rs.active = false
		rs.touch_index = -999
	# let hint timers advance so the next scene starts from a clean HUD state
	await _wait(0.25)

	# ---------------------------------------------------------------- boss level 5
	GameState.start_level(5)
	await _wait(1.0)
	var lvl5: LevelRoot = main.level_root
	var guard := 0
	while lvl5 != null and lvl5.boss == null and guard < 14:
		guard += 1
		if lvl5.alive_enemies.size() > 0:
			for e in lvl5.alive_enemies.duplicate():
				if is_instance_valid(e) and not e.data.is_boss:
					e.apply_damage(99999.0, "player", e.global_position)
		await _wait(0.45)
	if lvl5 != null and lvl5.player != null and lvl5.boss != null:
		_freeze_enemies(lvl5)
		var p5: PlayerTank = lvl5.player
		p5.global_position = lvl5.cell_to_world(Vector2i(8, 8))
		_reset_camera(p5)
		lvl5.boss.global_position = lvl5.cell_to_world(Vector2i(13, 6))
		p5.hp = p5.max_hp
		p5.using_touch = true
		p5.rotation = 0.0
		p5.fire_cooldown = 30.0
		await _frames(2)
		var rs5 = main.hud.get("right_stick")
		if rs5 != null:
			rs5.value = Vector2(0.6, -0.5)
			rs5.active = true
			rs5.touch_index = 79
		await _wait(0.55)
		await _capture(sv, folder, "05_boss_fight_" + label)
		if rs5 != null:
			rs5.value = Vector2.ZERO
			rs5.active = false
			rs5.touch_index = -999
		await _frames(2)
	else:
		push_error("PhaseACapture: boss did not spawn for " + label)

	# ---------------------------------------------------------------- pause
	main._pause_game()
	await _wait(0.35)
	await _capture(sv, folder, "06_pause_" + label)
	main._resume_game()
	await _wait(0.25)

	# ---------------------------------------------------------------- victory (first clear)
	GameState.start_level(1)
	await _wait(1.0)
	lvl = main.level_root
	if lvl != null and lvl.player != null:
		_freeze_enemies(lvl)
		lvl.player.level_coins = 25
		lvl.player.hp = lvl.player.max_hp
		lvl.force_complete_for_test()
	await _wait(0.45)
	await _capture(sv, folder, "07_victory_first_clear_" + label)

	# ---------------------------------------------------------------- victory (replay -> no bonus)
	if main.popup != null and is_instance_valid(main.popup):
		main.popup.emit_signal("replay_pressed")
	await _wait(1.0)
	lvl = main.level_root
	if lvl != null and lvl.player != null:
		_freeze_enemies(lvl)
		lvl.player.level_coins = 10
		lvl.player.hp = lvl.player.max_hp
		lvl.force_complete_for_test()
	await _wait(0.45)
	await _capture(sv, folder, "08_victory_replay_" + label)

	# ---------------------------------------------------------------- defeat (real failure + 1 real kill)
	GameState.start_level(6)
	await _wait(1.0)
	var lvl6: LevelRoot = main.level_root
	if lvl6 != null:
		_freeze_enemies(lvl6)
	if lvl6 != null and lvl6.player != null:
		for e in lvl6.alive_enemies.duplicate():
			if is_instance_valid(e):
				e.apply_damage(99999.0, "player", e.global_position)
				break
		await _wait(0.45)
		lvl6.player.hp = lvl6.player.max_hp
		lvl6._on_player_died(lvl6.player)
		var waited := 0.0
		while main.popup == null and waited < 3.0:
			await _wait(0.1)
			waited += 0.1
		await _wait(0.35)
		await _capture(sv, folder, "09_defeat_" + label)

	# ---------------------------------------------------------------- final level victory (no Next)
	GameState.start_level(10)
	await _wait(1.1)
	var lvl10: LevelRoot = main.level_root
	if lvl10 != null and lvl10.player != null:
		_freeze_enemies(lvl10)
		lvl10.player.level_coins = 5
		lvl10.player.hp = lvl10.player.max_hp
		lvl10.force_complete_for_test()
	await _wait(0.45)
	await _capture(sv, folder, "10_victory_final_level_" + label)

	get_tree().paused = false
	sv.queue_free()
	await _frames(4)
	print("PHASE_A_RES_DONE ", label)
