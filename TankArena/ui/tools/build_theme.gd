extends SceneTree
## Regenerates res://ui/theme/tank_arena_theme.tres from UiTheme.build_theme().
## Usage: godot --headless --path . --script res://ui/tools/build_theme.gd

const OUT_PATH := "res://ui/theme/tank_arena_theme.tres"


func _initialize() -> void:
	var ui_theme_script := load("res://ui/scripts/ui_theme.gd") as Script
	if ui_theme_script == null:
		push_error("build_theme: cannot load ui_theme.gd")
		quit(1)
		return
	var theme: Theme = ui_theme_script.build_theme()
	var err := ResourceSaver.save(theme, OUT_PATH)
	if err != OK:
		push_error("build_theme: save failed (%d)" % err)
		quit(1)
		return
	# Immediate round-trip validation.
	var check := ResourceLoader.load(OUT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Theme
	if check == null:
		push_error("build_theme: saved resource failed to reload")
		quit(1)
		return
	print("THEME_SAVED path=%s err=%d types=%d button_types=%d" % [OUT_PATH, err, check.get_type_list().size(), 6])
	quit(0)
