extends Node
## Application root: switches screens, owns the current level + HUD, handles pause/results.

const SCREEN_SCENES := {
	"menu": "res://scenes/ui/MainMenu.tscn",
	"level_select": "res://scenes/ui/LevelSelect.tscn",
	"upgrades": "res://scenes/ui/UpgradeMenu.tscn",
	"settings": "res://scenes/ui/SettingsMenu.tscn",
	"pause": "res://scenes/ui/PauseMenu.tscn",
	"victory": "res://scenes/ui/VictoryScreen.tscn",
	"defeat": "res://scenes/ui/DefeatScreen.tscn",
}

var ui_layer: CanvasLayer
var popup_layer: CanvasLayer
var world_host: Node
var current_screen: Control = null
var screen_name: String = ""
var screen_payload: Dictionary = {}
var level_root: LevelRoot = null
var hud: CanvasLayer = null
var popup: Control = null
var pause_menu: Control = null
var settings_overlay: Control = null
var _in_pause_settings: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	get_window().theme = UiKit.make_theme()
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 5
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)
	popup_layer = CanvasLayer.new()
	popup_layer.name = "PopupLayer"
	popup_layer.layer = 20
	popup_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(popup_layer)
	world_host = Node.new()
	world_host.name = "WorldHost"
	world_host.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_host)
	GameState.request_screen.connect(_on_request_screen)
	Loc.language_changed.connect(_on_language_changed)
	AudioManager.apply_volumes()
	_show_screen("menu")


func _on_request_screen(target: String, payload: Dictionary) -> void:
	_show_screen(target, payload)


func _free_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _clear_all() -> void:
	get_tree().paused = false
	GameState.is_paused = false
	_free_children(ui_layer)
	_free_children(popup_layer)
	current_screen = null
	popup = null
	pause_menu = null
	settings_overlay = null
	if hud != null and is_instance_valid(hud):
		hud.queue_free()
	hud = null
	_free_children(world_host)
	level_root = null


func _attach_screen(node: Control, target: String, payload: Dictionary = {}) -> void:
	current_screen = node
	screen_name = target
	screen_payload = payload
	ui_layer.add_child(node)


func _show_screen(target: String, payload: Dictionary = {}) -> void:
	_clear_all()
	match target:
		"menu":
			var m := load(SCREEN_SCENES["menu"]).instantiate() as Control
			_attach_screen(m, "menu")
			m.connect("play_pressed", _on_play_pressed)
			m.connect("levels_pressed", func() -> void: GameState.go_to_screen("level_select"))
			m.connect("upgrades_pressed", func() -> void: GameState.go_to_screen("upgrades"))
			m.connect("settings_pressed", func() -> void: GameState.go_to_screen("settings"))
			m.connect("quit_pressed", _on_quit_pressed)
			AudioManager.play_music("music_menu")
		"level_select":
			var ls := load(SCREEN_SCENES["level_select"]).instantiate() as Control
			_attach_screen(ls, "level_select")
			ls.connect("level_chosen", func(id: int) -> void: GameState.start_level(id))
			ls.connect("back_pressed", func() -> void: GameState.go_to_screen("menu"))
			AudioManager.play_music("music_menu")
		"upgrades":
			var up := load(SCREEN_SCENES["upgrades"]).instantiate() as Control
			_attach_screen(up, "upgrades")
			up.connect("back_pressed", func() -> void: GameState.go_to_screen("menu"))
			AudioManager.play_music("music_menu")
		"settings":
			var st := load(SCREEN_SCENES["settings"]).instantiate() as Control
			_attach_screen(st, "settings")
			st.connect("back_pressed", func() -> void: GameState.go_to_screen("menu"))
			AudioManager.play_music("music_menu")
		"level":
			_start_level(int(payload.get("level_id", 1)))
		_:
			_show_screen("menu")


func _on_play_pressed() -> void:
	var next_id := clampi(int(SaveManager.data.get("unlocked_level", 1)), 1, GameState.MAX_LEVEL)
	GameState.start_level(next_id)


func _on_quit_pressed() -> void:
	SaveManager.save_game()
	get_tree().quit()


# ------------------------------------------------------------------ level

func _start_level(level_id: int) -> void:
	_clear_all()
	GameState.current_level_id = clampi(level_id, 1, GameState.MAX_LEVEL)
	GameState.current_level = GameState.load_level_data(GameState.current_level_id)
	GameState.in_level = true
	level_root = load("res://scenes/levels/LevelRoot.tscn").instantiate() as LevelRoot
	world_host.add_child(level_root)
	hud = load("res://scenes/ui/HUD.tscn").instantiate() as CanvasLayer
	add_child(hud)
	hud.call("bind", level_root.player, level_root)
	hud.connect("pause_requested", _pause_game)
	level_root.level_completed.connect(_on_level_completed)
	level_root.level_failed.connect(_on_level_failed)
	AudioManager.play_music("music_battle")
	# Auto-pause if the app goes to background on mobile
	get_tree().auto_accept_quit = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if level_root != null and popup == null and pause_menu == null:
			if not settings_overlay_active():
				_pause_game()
				get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and pause_menu != null and settings_overlay == null:
		_resume_game()
		get_viewport().set_input_as_handled()


func settings_overlay_active() -> bool:
	return settings_overlay != null and is_instance_valid(settings_overlay)


func _pause_game() -> void:
	if level_root == null or pause_menu != null or level_root.finished or popup != null:
		return
	GameState.is_paused = true
	get_tree().paused = true
	pause_menu = load(SCREEN_SCENES["pause"]).instantiate() as Control
	popup_layer.add_child(pause_menu)
	pause_menu.connect("resume_pressed", _resume_game)
	pause_menu.connect("restart_pressed", func() -> void:
		var id := GameState.current_level_id
		_resume_game()
		GameState.start_level(id)
	)
	pause_menu.connect("settings_pressed", _open_settings_over_pause)
	pause_menu.connect("main_menu_pressed", func() -> void:
		_resume_game()
		GameState.go_to_screen("menu")
	)


func _resume_game() -> void:
	_close_settings_overlay()
	if pause_menu != null and is_instance_valid(pause_menu):
		pause_menu.queue_free()
	pause_menu = null
	GameState.is_paused = false
	get_tree().paused = false


func _open_settings_over_pause() -> void:
	if pause_menu != null:
		pause_menu.visible = false
	settings_overlay = load(SCREEN_SCENES["settings"]).instantiate() as Control
	popup_layer.add_child(settings_overlay)
	settings_overlay.connect("back_pressed", _close_settings_overlay)


func _close_settings_overlay() -> void:
	if settings_overlay != null and is_instance_valid(settings_overlay):
		settings_overlay.queue_free()
	settings_overlay = null
	if pause_menu != null and is_instance_valid(pause_menu):
		pause_menu.visible = true


# ------------------------------------------------------------------ results

func _on_level_completed(result: Dictionary) -> void:
	_resume_game()
	get_tree().paused = true
	AudioManager.play_sfx("win", 0.8)
	AudioManager.play_music("music_menu")
	var summary: Dictionary = SaveManager.record_level_result(
		int(result.get("level_id", 1)), int(result.get("stars", 1)), float(result.get("time", 0.0)),
		int(result.get("coins", 0)), int(result.get("kills", 0)))
	var vs := load(SCREEN_SCENES["victory"]).instantiate() as Control
	vs.call("setup", summary, result)   # must run before _ready builds the labels
	popup_layer.add_child(vs)
	popup = vs
	var level_id := int(result.get("level_id", 1))
	vs.connect("next_pressed", func() -> void:
		var nid := int(summary.get("next_level", 0))
		if nid <= 0:
			nid = level_id
		GameState.start_level(nid)
	)
	vs.connect("replay_pressed", func() -> void:
		get_tree().paused = false
		GameState.start_level(level_id)
	)
	vs.connect("levels_pressed", func() -> void:
		get_tree().paused = false
		GameState.go_to_screen("level_select")
	)


func _on_level_failed(result: Dictionary) -> void:
	_resume_game()
	get_tree().paused = true
	AudioManager.play_sfx("lose", 0.8)
	var ds := load(SCREEN_SCENES["defeat"]).instantiate() as Control
	ds.call("setup", result)   # must run before _ready builds the real stats
	popup_layer.add_child(ds)
	popup = ds
	var level_id := int(result.get("level_id", GameState.current_level_id))
	ds.connect("retry_pressed", func() -> void:
		get_tree().paused = false
		GameState.start_level(level_id)
	)
	ds.connect("levels_pressed", func() -> void:
		get_tree().paused = false
		GameState.go_to_screen("level_select")
	)
	ds.connect("upgrades_pressed", func() -> void:
		get_tree().paused = false
		GameState.go_to_screen("upgrades")
	)


func _on_language_changed() -> void:
	if pause_menu != null and is_instance_valid(pause_menu):
		var had_settings := settings_overlay_active()
		pause_menu.queue_free()
		pause_menu = null
		if settings_overlay != null and is_instance_valid(settings_overlay):
			settings_overlay.queue_free()
		settings_overlay = null
		var keep_finished := level_root != null and level_root.finished
		if keep_finished or popup != null:
			return
		GameState.is_paused = true
		get_tree().paused = true
		pause_menu = load(SCREEN_SCENES["pause"]).instantiate() as Control
		popup_layer.add_child(pause_menu)
		pause_menu.connect("resume_pressed", _resume_game)
		pause_menu.connect("restart_pressed", func() -> void:
			var id := GameState.current_level_id
			_resume_game()
			GameState.start_level(id)
		)
		pause_menu.connect("settings_pressed", _open_settings_over_pause)
		pause_menu.connect("main_menu_pressed", func() -> void:
			_resume_game()
			GameState.go_to_screen("menu")
		)
		if had_settings:
			_open_settings_over_pause()
	elif screen_name in ["menu", "level_select", "upgrades"]:
		_show_screen(screen_name, screen_payload)
	elif screen_name == "settings" and current_screen != null and is_instance_valid(current_screen):
		pass  # SettingsMenu rebuilds itself in place.


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if level_root != null and pause_menu == null and popup == null and not get_tree().paused:
			_pause_game()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true
