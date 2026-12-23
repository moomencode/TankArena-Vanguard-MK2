extends Node
## Dev tool: runs the real game on level 1 (windowed) and prints performance numbers.
## Run: godot --path TankArena res://tests/PerfProbe.tscn

var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _node_stats(root: Node, counts: Dictionary) -> void:
	var cls := root.get_class()
	counts[cls] = int(counts.get(cls, 0)) + 1
	for c in root.get_children():
		_node_stats(c, counts)


func _sample(label: String, frames: int = 120) -> void:
	var fps_acc := 0.0
	var proc_acc := 0.0
	var phys_acc := 0.0
	var draw_acc := 0.0
	var obj_acc := 0.0
	for i in frames:
		await get_tree().process_frame
		fps_acc += Performance.get_monitor(Performance.TIME_FPS)
		proc_acc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys_acc += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		draw_acc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		obj_acc += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var n := float(frames)
	print("PERF %s fps=%.1f process_ms=%.2f physics_ms=%.2f draw_calls=%.0f render_objects=%.0f nodes=%d orphans=%d static_mem_mb=%.1f tex_mem_mb=%.1f" % [
		label, fps_acc / n, proc_acc / n, phys_acc / n, draw_acc / n, obj_acc / n,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
	])


func _run() -> void:
	SaveManager.save_path = "user://perf_save.json"
	SaveManager.backup_path = "user://perf_save.bak.json"
	SaveManager.data = SaveManager.default_data()
	SaveManager.data["unlocked_level"] = 10
	SaveManager.set_setting("touch_controls", "always")
	main = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	GameState.start_level(1)
	await _wait(2.0)
	var lvl: LevelRoot = main.level_root
	if lvl == null:
		print("PERF ERROR no level")
		get_tree().quit(1)
		return
	print("PERF renderer driver=%s viewport=%s" % [RenderingServer.get_video_adapter_name(), str(get_viewport().get_visible_rect().size)])
	var counts := {}
	_node_stats(lvl, counts)
	print("PERF level1 nodes total=", lvl.get_child_count(), " by_class=", counts)
	var layer_cells := {}
	for child in lvl.get_children():
		if child is TileMapLayer:
			layer_cells[(child as TileMapLayer).name] = (child as TileMapLayer).get_used_cells().size()
		elif child is Node2D and ((child as Node2D).name in ["GroundDecor", "Decals", "Shadows"]):
			layer_cells[(child as Node2D).name] = child.get_child_count()
	print("PERF level1 layers=", layer_cells)
	# idle gameplay sample (2 enemies alive, player firing)
	if lvl.player != null:
		lvl.player.using_touch = true
		lvl.player.touch_aim = Vector2(0.9, -0.3)
		lvl.player.hp = lvl.player.max_hp
	await _wait(0.4)
	await _sample("idle_combat")
	# stress sample: 6 explosions + 4 extra craters + breakables
	var pos := lvl.cell_to_world(Vector2i(10, 10))
	for i in 6:
		ExplosionFx.spawn(lvl.effects_layer, pos + Vector2(i * 24.0 - 60.0, (i % 2) * 24.0), 1.0)
	await _sample("stress_6_explosions", 60)
	# count shadow/decor/decals children now
	var info := {}
	for child in lvl.get_children():
		if child is Node2D and child is not TileMapLayer and child.name in ["GroundDecor", "Decals", "Shadows"]:
			info[child.name] = child.get_child_count()
	print("PERF after_stress layers=", info)
	# --- gameplay proof: movement + collision on the real level 1 (driven through the HUD touch stick) ---
	if lvl.player != null:
		var p := lvl.player
		var hud = main.get("hud")
		p.hp = p.max_hp
		var vp: Vector2 = hud.get("_viewport_size")
		var lcenter := Vector2(88.0, vp.y - 88.0)
		# 1) hold the left stick to the right (world east) across the wooden bridge (cells 17-18, row 7)
		p.global_position = lvl.cell_to_world(Vector2i(15, 7))
		hud.call("_handle_press", 20, lcenter, true, true)
		hud.call("_handle_drag", 20, lcenter + Vector2(70, 0), true)
		await _wait(2.6)
		var x_bridge := p.global_position.x
		hud.call("_handle_press", 20, lcenter + Vector2(70, 0), false, true)
		print("WALK bridge: end_x=%.1f (start 744, bridge 816..912, far bank > 912) crossed_ok=%s" % [x_bridge, str(x_bridge > 912.0)])
		await _wait(0.2)
		# 2) hold the stick to the right into the river away from the bridge: water collision must stop the tank
		p.global_position = lvl.cell_to_world(Vector2i(16, 5))
		await _wait(0.2)
		hud.call("_handle_press", 21, lcenter, true, true)
		hud.call("_handle_drag", 21, lcenter + Vector2(70, 0), true)
		await _wait(1.5)
		var x_water := p.global_position.x
		hud.call("_handle_press", 21, lcenter + Vector2(70, 0), false, true)
		print("WALK water block: end_x=%.1f (river starts at x=816) blocked_ok=%s" % [x_water, str(x_water < 816.0)])
		await _wait(0.2)
	SaveManager.set_setting("touch_controls", "auto")
	print("PERF DONE")
	get_tree().paused = false
	get_tree().quit(0)
