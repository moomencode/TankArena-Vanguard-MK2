extends Node
## Dev tool: launches the real game, visits each screen and saves real viewport screenshots.
## Run (windowed, needs a display): godot --path TankArena res://tests/ScreenshotRunner.tscn

const OUT_DIR := "res://docs/screenshots"

var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OUT_DIR + "/" + name + ".png"
	var err := img.save_png(path)
	print("SHOT ", path, " -> ", err, " ", img.get_size())


func _run() -> void:
	# Use a throwaway save so screenshots never touch the real player progress.
	SaveManager.save_path = "user://screenshot_save.json"
	SaveManager.backup_path = "user://screenshot_save.bak.json"
	SaveManager.data = SaveManager.default_data()
	SaveManager.data["unlocked_level"] = 5
	SaveManager.add_coins(420)
	main = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.6)
	await _shot("01_main_menu")

	GameState.go_to_screen("level_select")
	await _wait(0.4)
	await _shot("02_level_select")

	GameState.go_to_screen("upgrades")
	await _wait(0.4)
	await _shot("03_upgrades")

	GameState.go_to_screen("settings")
	await _wait(0.4)
	await _shot("04_settings")

	# Touch controls ON for the gameplay screenshots (shows mobile layout on desktop too)
	SaveManager.set_setting("touch_controls", "always")
	GameState.start_level(1)
	await _wait(1.8)
	var lvl: LevelRoot = main.level_root
	if lvl != null and lvl.player != null:
		# vertical slice shot: player on the dirt road near the river bridge, camp on the far bank
		lvl.player.global_position = lvl.cell_to_world(Vector2i(12, 8))
		lvl.player.hp = lvl.player.max_hp
		lvl.player.using_touch = true
		lvl.player.touch_move = Vector2.ZERO
		lvl.player.touch_aim = Vector2(0.95, -0.30)
		await _wait(0.6)
		lvl.player.fire_cooldown = 0.0
		await _wait(0.10)
		await _shot("05_gameplay_level1")
		await _wait(0.5)
		lvl.player.touch_aim = Vector2.ZERO
		lvl.player.touch_move = Vector2.ZERO

	main._pause_game()
	await _wait(0.3)
	await _shot("06_pause")
	main._resume_game()
	await _wait(0.2)

	# Victory screen
	if lvl != null:
		lvl.player.level_coins = 25
		lvl.force_complete_for_test()
	await _wait(0.4)
	await _shot("07_victory")

	# Boss level gameplay
	SaveManager.data["unlocked_level"] = 10
	GameState.start_level(5)
	await _wait(1.8)
	var lvl5: LevelRoot = main.level_root
	if lvl5 != null:
		# clear wave 1 so the boss wave spawns
		for e in lvl5.alive_enemies.duplicate():
			if is_instance_valid(e):
				e.apply_damage(99999.0, "player", e.global_position)
		await _wait(2.4)
	if lvl5 != null and lvl5.player != null and lvl5.boss != null:
		lvl5.player.global_position = lvl5.cell_to_world(Vector2i(8, 8))
		lvl5.boss.global_position = lvl5.cell_to_world(Vector2i(13, 6))
		lvl5.player.hp = lvl5.player.max_hp
		lvl5.player.using_touch = true
		lvl5.player.touch_aim = Vector2(0.6, -0.5)
		await _wait(1.6)
		await _shot("08_boss_fight")
		lvl5.player.touch_aim = Vector2.ZERO
		lvl5.player.touch_move = Vector2.ZERO
	elif lvl5 != null:
		print("WARN boss not spawned for screenshot")

	# Defeat screen
	GameState.start_level(6)
	await _wait(0.8)
	main._on_level_failed({"level_id": 6, "kills": 0, "time": 3.0})
	await _wait(0.4)
	await _shot("09_defeat")

	# Second biome gameplay
	GameState.start_level(8)
	await _wait(2.0)
	var lvl8: LevelRoot = main.level_root
	if lvl8 != null and lvl8.player != null:
		lvl8.player.using_touch = true
		lvl8.player.touch_aim = Vector2(0.6, 0.2)
		await _wait(0.5)
		await _shot("10_gameplay_base_biome")

	# Swamp level: bridge over water, muzzle flash, glowing shell, big explosion + crater decal
	GameState.start_level(3)
	await _wait(1.8)
	var lvl3: LevelRoot = main.level_root
	if lvl3 != null and lvl3.player != null:
		lvl3.player.global_position = lvl3.cell_to_world(Vector2i(7, 7))
		lvl3.player.hp = lvl3.player.max_hp
		lvl3.player.using_touch = true
		lvl3.player.touch_aim = Vector2(1.0, 0.0)
		await _wait(0.25)
		lvl3.player.fire_cooldown = 0.0
		lvl3.player.touch_aim = Vector2(0.92, -0.38)
		await _wait(0.06)
		ExplosionFx.spawn(lvl3.effects_layer, lvl3.cell_to_world(Vector2i(11, 10)), 1.1)
		ExplosionFx.spawn(lvl3.effects_layer, lvl3.cell_to_world(Vector2i(17, 9)), 0.9)
		await _wait(0.10)
		await _shot("11_swamp_bridge_explosion")
		ExplosionFx.spawn(lvl3.effects_layer, lvl3.cell_to_world(Vector2i(12, 3)), 1.2)
		lvl3.player.touch_aim = Vector2(0.3, 1.0)
		await _wait(1.0)
		await _shot("12_crater_after_explosion")
		lvl3.player.touch_aim = Vector2.ZERO
		lvl3.player.touch_move = Vector2.ZERO

	SaveManager.set_setting("touch_controls", "auto")
	print("SCREENSHOTS DONE")
	get_tree().paused = false
	get_tree().quit(0)
