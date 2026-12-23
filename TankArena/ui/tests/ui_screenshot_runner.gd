extends Node
## UI screenshot + live-binding QA runner for the Premium Military main menu.
## Run (windowed, needs a display):
##   godot --path TankArena res://ui/tests/UiScreenshotRunner.tscn
##
## Stage A drives the real Main scene in a window at 960x540 (integration +
## dynamic data checks). Stage B renders the real MainMenu scene through
## SubViewports at exact 720p / 1080p / 20:9 resolutions for layout QA.
## All writes go to isolated `user://ui_shot_save.json` files.

const OUT_DIR := "res://ui/tests/shots"
const SAVE_PATH := "user://ui_shot_save.json"
const BAK_PATH := "user://ui_shot_save.bak.json"

var main: Node
var checks: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OUT_DIR + "/" + name + ".png"
	var err := img.save_png(path)
	print("UI_SHOT ", name, " -> ", err, " ", img.get_size())


func _use_isolated_save() -> void:
	SaveManager.save_path = SAVE_PATH
	SaveManager.backup_path = BAK_PATH
	SaveManager.corrupt_path = "user://ui_shot_save.corrupt.json"
	for p in [SAVE_PATH, BAK_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	SaveManager.data = SaveManager.default_data()
	SaveManager.data["settings"]["language"] = "ar"
	Loc.lang = "ar"
	SaveManager.save_game()


func _check(name: String, cond: bool, detail: String = "") -> void:
	checks.append({"name": name, "ok": cond, "detail": detail})
	print("UI_CHECK ", name, " ", "PASS" if cond else "FAIL", " ", detail)


func _label_text(menu: Control, path: String) -> String:
	var n := menu.get_node_or_null(path) as Label
	return n.text if n != null else "<missing>"


func _run() -> void:
	_use_isolated_save()
	await _run_stage_a()
	await _run_stage_b()
	_run_legacy_runner_hint()


func _run_stage_a() -> void:
	print("UI_STAGE A: real Main scene window")
	main = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	var menu := main.current_screen as Control
	_check("main_menu_is_active", menu != null and main.screen_name == "menu")

	# --- fresh player (default save) ---
	_check("new_player_coins_0", _label_text(menu, "TopRightBar/CurrencyPanel/CurrencyRow/CoinsLabel") == "0",
		_label_text(menu, "TopRightBar/CurrencyPanel/CurrencyRow/CoinsLabel"))
	_check("new_player_play_is_play", _label_text(menu, "CenterColumn/MenuButtons/PlayButton/Label") == Loc.t("play"),
		_label_text(menu, "CenterColumn/MenuButtons/PlayButton/Label"))
	_check("new_player_progress_0_of_10", _label_text(menu, "ProfilePanel/CampaignProgressText") == "0 / 10",
		_label_text(menu, "ProfilePanel/CampaignProgressText"))
	_check("new_player_level_not_completed",
		_label_text(menu, "CurrentLevelPanel/LevelStatusLabel") == Loc.t("not_completed"),
		_label_text(menu, "CurrentLevelPanel/LevelStatusLabel"))
	_check("new_player_level_name", _label_text(menu, "CurrentLevelPanel/CurrentLevelName") == Loc.t("level_1"),
		_label_text(menu, "CurrentLevelPanel/CurrentLevelName"))
	await _wait(0.4)
	await _shot("01_main_menu_new_player_ar_960x540")

	# --- progressed save (isolated only) ---
	SaveManager.data["unlocked_level"] = 5
	SaveManager.data["completed"] = {
		"1": {"stars": 3, "best_time": 22.5},
		"2": {"stars": 2, "best_time": 31.0},
		"3": {"stars": 3, "best_time": 40.2},
		"4": {"stars": 2, "best_time": 38.7},
	}
	SaveManager.add_coins(420)
	await _wait(0.6)
	menu = main.current_screen as Control
	_check("coins_update_live", _label_text(menu, "TopRightBar/CurrencyPanel/CurrencyRow/CoinsLabel") == "420",
		_label_text(menu, "TopRightBar/CurrencyPanel/CurrencyRow/CoinsLabel"))
	_check("play_button_continues", _label_text(menu, "CenterColumn/MenuButtons/PlayButton/Label") == Loc.t("continue_level"),
		_label_text(menu, "CenterColumn/MenuButtons/PlayButton/Label"))
	_check("campaign_level_updates", _label_text(menu, "ProfilePanel/CampaignLevelLabel") == "%s 5" % Loc.t("campaign_level"),
		_label_text(menu, "ProfilePanel/CampaignLevelLabel"))
	_check("progress_bar_value_4", menu.get_node("ProfilePanel/CampaignProgressBar").value == 4.0)
	_check("progress_text_4_of_10", _label_text(menu, "ProfilePanel/CampaignProgressText") == "4 / 10",
		_label_text(menu, "ProfilePanel/CampaignProgressText"))
	_check("current_level_name_level_5", _label_text(menu, "CurrentLevelPanel/CurrentLevelName") == Loc.t("level_5"),
		_label_text(menu, "CurrentLevelPanel/CurrentLevelName"))
	var stars_now := SaveManager.get_level_stars(5)
	var expected_status := Loc.t("not_completed") if stars_now == 0 else "%d / 3  %s" % [stars_now, Loc.t("stars")]
	_check("current_level_stars_status", _label_text(menu, "CurrentLevelPanel/LevelStatusLabel") == expected_status,
		_label_text(menu, "CurrentLevelPanel/LevelStatusLabel"))
	_check("stars_widgets_reflect_save",
		(menu.get_node("CurrentLevelPanel/LevelStars").get_child(0) as TextureRect).texture.resource_path.ends_with("star_empty.png"))
	await _shot("02_main_menu_progress_ar_960x540")

	# --- live stars update when the current level becomes completed ---
	SaveManager.data["completed"]["5"] = {"stars": 2, "best_time": 47.0}
	SaveManager.changed.emit()
	await _frames(3)
	_check("stars_status_when_completed",
		_label_text(menu, "CurrentLevelPanel/LevelStatusLabel") == "2 / 3  %s" % Loc.t("stars"),
		_label_text(menu, "CurrentLevelPanel/LevelStatusLabel"))
	var stars_row := menu.get_node("CurrentLevelPanel/LevelStars")
	_check("stars_widgets_two_filled",
		(stars_row.get_child(0) as TextureRect).texture.resource_path.ends_with("star_full.png")
		and (stars_row.get_child(1) as TextureRect).texture.resource_path.ends_with("star_full.png")
		and (stars_row.get_child(2) as TextureRect).texture.resource_path.ends_with("star_empty.png"))
	SaveManager.data["completed"].erase("5")
	SaveManager.changed.emit()
	await _frames(3)

	# --- music toggle reflects real setting ---
	menu.call("_toggle_music")
	await _frames(3)
	await _wait(0.1)
	var music_icon := menu.get_node("QuickBar/QuickMusicButton/Icon") as TextureRect
	_check("music_icon_off_after_toggle", music_icon.texture.resource_path.ends_with("icon_music_off.png"), music_icon.texture.resource_path)
	_check("music_setting_zero", is_zero_approx(float(SaveManager.get_setting("music", 0.7))))
	# MenuBar rebuild? No, toggle_music updates in place.
	menu.call("_toggle_music")
	await _frames(3)
	_check("music_icon_on_after_second_toggle", music_icon.texture.resource_path.ends_with("icon_music_on.png"), music_icon.texture.resource_path)

	# --- keyboard focus style check (capture then release) ---
	var focus_btn := menu.get_node("CenterColumn/MenuButtons/LevelsButton") as Button
	focus_btn.grab_focus()
	await _wait(0.2)
	await _shot("03_main_menu_focus_state_ar_960x540")
	focus_btn.release_focus()

	# --- language toggle -> Main rebuilds the menu in English ---
	var old_menu_id := menu.get_instance_id()
	(menu.get_node("TopRightBar/LanguageButton") as Button).emit_signal("pressed")
	await _wait(0.6)
	menu = main.current_screen as Control
	_check("language_toggle_rebuilds_menu", menu != null and menu.get_instance_id() != old_menu_id and Loc.lang == "en", "lang=" + Loc.lang)
	_check("english_play_button", _label_text(menu, "CenterColumn/MenuButtons/PlayButton/Label") == "Continue",
		_label_text(menu, "CenterColumn/MenuButtons/PlayButton/Label"))
	_check("english_title_label_hidden", not (menu.get_node("CenterColumn/ArabicTitleLabel") as Label).visible)
	_check("english_level_name", _label_text(menu, "CurrentLevelPanel/CurrentLevelName") == "Warlord's Den",
		_label_text(menu, "CurrentLevelPanel/CurrentLevelName"))
	await _shot("04_main_menu_progress_en_960x540")

	# back to Arabic for a clean state (language button lives top-right)
	(menu.get_node("TopRightBar/LanguageButton") as Button).emit_signal("pressed")
	await _wait(0.5)
	menu = main.current_screen as Control
	_check("back_to_arabic", Loc.lang == "ar" and menu != null and _label_text(menu, "CurrentLevelPanel/CurrentLevelName") == Loc.t("level_5"),
		"lang=" + Loc.lang)

	main.queue_free()
	await _frames(4)
	main = null


func _render_sv(name: String, px_size: Vector2i, logical_size: Vector2i, lang: String) -> void:
	SaveManager.data["settings"]["language"] = lang
	Loc.set_language(lang)
	var sv := SubViewport.new()
	sv.size = px_size
	sv.size_2d_override = logical_size
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_disable_input = true
	add_child(sv)
	var menu := load("res://scenes/ui/MainMenu.tscn").instantiate() as Control
	sv.add_child(menu)
	await _frames(10)
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	var path := OUT_DIR + "/" + name + ".png"
	var err := img.save_png(path)
	print("UI_SHOT ", name, " -> ", err, " ", img.get_size(), " logical=", logical_size)
	# Layout sanity: every visible MenuButton's label must be inside its plate.
	for btn_name in ["PlayButton", "LevelsButton", "UpgradesButton", "MenuSettingsButton", "ExitButton"]:
		var btn := menu.get_node_or_null("CenterColumn/MenuButtons/" + btn_name) as Control
		if btn != null:
			var r := Rect2(btn.global_position, btn.size)
			_check("layout_%s_%s_inside_viewport" % [name, btn_name], Rect2(Vector2.ZERO, Vector2(logical_size)).encloses(r),
				"%s in %s" % [str(r), str(logical_size)])
	var panel := menu.get_node("CurrentLevelPanel") as Control
	_check("layout_%s_level_panel_in_view" % name, Rect2(Vector2.ZERO, Vector2(logical_size)).encloses(Rect2(panel.global_position, panel.size)),
		str(Rect2(panel.global_position, panel.size)))
	var prof := menu.get_node("ProfilePanel") as Control
	_check("layout_%s_profile_in_view" % name, Rect2(Vector2.ZERO, Vector2(logical_size)).encloses(Rect2(prof.global_position, prof.size)),
		str(Rect2(prof.global_position, prof.size)))
	sv.queue_free()
	await _frames(2)


func _run_stage_b() -> void:
	print("UI_STAGE B: exact-resolution SubViewport captures")
	SaveManager.data["unlocked_level"] = 5
	SaveManager.data["completed"] = {
		"1": {"stars": 3, "best_time": 22.5},
		"2": {"stars": 2, "best_time": 31.0},
		"3": {"stars": 3, "best_time": 40.2},
		"4": {"stars": 2, "best_time": 38.7},
	}
	SaveManager.data["coins"] = 420
	SaveManager.data["settings"]["music"] = 0.7
	SaveManager.data["settings"]["sfx"] = 0.8
	await _render_sv("05_main_menu_ar_1920x1080", Vector2i(1920, 1080), Vector2i(960, 540), "ar")
	await _render_sv("06_main_menu_ar_1280x720", Vector2i(1280, 720), Vector2i(960, 540), "ar")
	await _render_sv("07_main_menu_ar_2400x1080_20x9", Vector2i(2400, 1080), Vector2i(1200, 540), "ar")
	await _render_sv("08_main_menu_ar_1440x648_20x9", Vector2i(1440, 648), Vector2i(1200, 540), "ar")
	await _render_sv("09_main_menu_en_1920x1080", Vector2i(1920, 1080), Vector2i(960, 540), "en")
	await _render_sv("10_main_menu_en_2400x1080_20x9", Vector2i(2400, 1080), Vector2i(1200, 540), "en")

	Loc.set_language("ar")
	var passed := 0
	var failed := 0
	for c in checks:
		if c["ok"]:
			passed += 1
		else:
			failed += 1
	print("UI_SUMMARY passed=%d failed=%d total=%d" % [passed, failed, checks.size()])
	# Persist a machine-readable checklist for the reports.
	var f := FileAccess.open(OUT_DIR + "/ui_checks.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"passed": passed, "failed": failed, "checks": checks}, "  "))
		f.close()
	print("UI_SCREENSHOTS DONE")
	get_tree().quit(0 if failed == 0 else 1)


func _run_legacy_runner_hint() -> void:
	pass
