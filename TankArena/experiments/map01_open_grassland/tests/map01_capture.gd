extends Node
## Screenshot capture for the Map 01 "Open Grassland" POC.
## Run (windowed, needs a display/GPU like the other capture runners):
##   godot --path D:/TANK_ARENA_/TankArena \
##     res://experiments/map01_open_grassland/tests/Map01Capture.tscn \
##     -- --out=D:/TANK_ARENA_/TankArena/experiments/map01_open_grassland/screenshots
##
## Captures the REAL map scene (map01_open_grassland.tscn) inside exact-size SubViewports:
##   01 full map 1672x941 (1:1 world pixels, no camera) - clean, collision debug hidden
##   02 full map 1672x941 - collision debug overlay ON (real shapes from the physics bodies)
##   03..06 gameplay 960x540 - real PlayerTank.tscn placed on the map, framed by its own follow camera
## Uses an isolated save file; the player's real save is never touched.

const EXP := "res://experiments/map01_open_grassland/"
const MAP_SCENE := EXP + "map01_open_grassland.tscn"
const TANK_SCENE := "res://scenes/player/PlayerTank.tscn"
const CAP_SAVE := "user://map01_capture_save.json"
const CAP_BAK := "user://map01_capture_save.bak.json"
const CAP_CORRUPT := "user://map01_capture_save.corrupt.json"

var _out_root := ""
var _real_paths := {}
var _real_save := {}
var _real_test_mode := false
var _shot_count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out_root = _parse_out_dir()
	_real_paths = {"save": SaveManager.save_path, "bak": SaveManager.backup_path, "corrupt": SaveManager.corrupt_path}
	_real_save = SaveManager.data.duplicate(true)
	_real_test_mode = GameState.is_test_mode
	call_deferred("_run")


func _parse_out_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			var p := a.substr(6).strip_edges().trim_prefix("\"").trim_suffix("\"")
			if p.begins_with("res://") or p.begins_with("user://"):
				return ProjectSettings.globalize_path(p)
			return p
	return ProjectSettings.globalize_path(EXP + "screenshots")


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
	SaveManager.data = SaveManager.default_data()
	SaveManager.save_game()


func _restore_real_save() -> void:
	for p in [CAP_SAVE, CAP_BAK, CAP_CORRUPT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.save_path = str(_real_paths["save"])
	SaveManager.backup_path = str(_real_paths["bak"])
	SaveManager.corrupt_path = str(_real_paths["corrupt"])
	SaveManager.data = _real_save
	GameState.is_test_mode = _real_test_mode


func _make_viewport(px: Vector2i, vp_name: String) -> SubViewport:
	var sv := SubViewport.new()
	sv.name = vp_name
	sv.size = px
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_disable_input = true
	sv.transparent_bg = false
	add_child(sv)
	return sv


func _capture(sv: SubViewport, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	var path := _out_root + "/" + shot_name
	var err := img.save_png(path)
	_shot_count += 1
	print("MAP01_SHOT %s %dx%d err=%d -> %s" % [shot_name, img.get_width(), img.get_height(), err, path])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out_root)
	_use_capture_save()
	GameState.is_test_mode = true

	# ---------------------------------------------------------------- full map (1672x941)
	var sv_full := _make_viewport(Vector2i(1672, 941), "CaptureFullMap")
	var map_full: Node2D = (load(MAP_SCENE) as PackedScene).instantiate() as Node2D
	sv_full.add_child(map_full)
	await _frames(5)
	map_full.call("set_collision_debug", false)
	await _frames(3)
	await _capture(sv_full, "01_full_map_clean.png")
	map_full.call("set_collision_debug", true)
	await _frames(3)
	await _capture(sv_full, "02_full_map_collision_debug.png")
	map_full.call("set_collision_debug", false)
	await _frames(1)
	sv_full.queue_free()
	await _frames(3)

	# ---------------------------------------------------------------- gameplay 960x540
	# Tank at the real spawn on the grass (clean / collision debug).
	await _gameplay_shot("03_tank_gameplay_spawn.png", Vector2(700, 600), false)
	await _gameplay_shot("04_tank_gameplay_spawn_collision_debug.png", Vector2(700, 600), true)
	# Tank pressed into the narrow corridor between the tree trunk and the stone pillar.
	await _gameplay_shot("05_tank_in_corridor.png", Vector2(533, 560), false)
	# Tank at the pond's east rim (outside the pond collision zone).
	await _gameplay_shot("06_tank_at_pond_rim.png", Vector2(295.5, 360), false)
	# Tank on the main painted road.
	await _gameplay_shot("07_tank_on_road.png", Vector2(560, 415), false)

	_restore_real_save()
	print("MAP01_CAPTURE_DONE shots=%d out=%s" % [_shot_count, _out_root])
	get_tree().quit(0)


func _gameplay_shot(shot_name: String, tank_pos: Vector2, debug_on: bool) -> void:
	var sv := _make_viewport(Vector2i(960, 540), "Capture_" + shot_name.get_basename())
	var map: Node2D = (load(MAP_SCENE) as PackedScene).instantiate() as Node2D
	sv.add_child(map)
	await _frames(4)
	map.call("set_collision_debug", debug_on)
	var tank: PlayerTank = (load(TANK_SCENE) as PackedScene).instantiate() as PlayerTank
	map.add_child(tank)
	tank.global_position = tank_pos
	await _frames(8)
	tank.velocity = Vector2.ZERO
	var cam := tank.get_node_or_null("Camera") as Camera2D
	if cam != null:
		cam.reset_smoothing()
	await _frames(4)
	var cpos := Vector2.ZERO
	var czoom := Vector2.ZERO
	if cam != null:
		cpos = cam.get_screen_center_position()
		czoom = cam.zoom
	print("MAP01_SHOT_INFO %s tank=%s cam_center=%s zoom=%s debug=%s" % [shot_name, str(tank.global_position), str(cpos), str(czoom), str(debug_on)])
	await _capture(sv, shot_name)
	sv.queue_free()
	await _frames(3)
