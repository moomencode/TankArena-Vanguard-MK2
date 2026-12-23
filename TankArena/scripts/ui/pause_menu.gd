extends Control
## Pause overlay — Premium Military UI (pause_dialog frame).
## Emits the four signals handled by Main: resume, restart, settings, main menu.
## The popup is built per-screen with UiTheme applied to this subtree only.

signal resume_pressed
signal restart_pressed
signal settings_pressed
signal main_menu_pressed

var _level_id: int = 0
var _frame: Control
var _title_label: Label
var _level_label: Label
var _resume_btn: UiMenuButton
var _restart_btn: UiMenuButton
var _settings_btn: UiMenuButton
var _main_menu_btn: UiMenuButton


func setup(level_id: int) -> void:
	_level_id = level_id


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.apply_rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.load_theme()

	var level_id := _level_id
	if level_id <= 0:
		level_id = int(GameState.current_level_id)
	level_id = clampi(level_id, 1, GameState.MAX_LEVEL)

	PremiumPopup.add_dim(self, 0.76)

	var built := PremiumPopup.build_frame(
		self, "popups/pause_dialog.png", Vector2(432, 384),
		Loc.t("paused"), UiTheme.COL_GOLD_LIGHT,
		"icons/icon_pause.png", 28.0, 25)
	_frame = built["frame"]
	_frame.name = "PausePopup"
	_title_label = built["title"]
	_title_label.name = "PauseTitle"
	var body: VBoxContainer = built["body"]
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 8)

	_level_label = PremiumPopup.make_label(
		PremiumPopup.level_display_name(level_id), 15, UiTheme.COL_TEXT_SOFT, true,
		HORIZONTAL_ALIGNMENT_CENTER)
	_level_label.name = "LevelLabel"
	body.add_child(_level_label)
	body.add_child(PremiumPopup.make_divider(300.0, 8.0))

	var btn_size := Vector2(360, 46)
	_resume_btn = PremiumPopup.make_button("primary", "resume", "icons/icon_play.png", btn_size, 17)
	_resume_btn.name = "ResumeButton"
	_resume_btn.pressed.connect(func() -> void: resume_pressed.emit())
	body.add_child(_resume_btn)

	_restart_btn = PremiumPopup.make_button("danger", "restart", "icons/icon_restart.png", btn_size, 17)
	_restart_btn.name = "RestartButton"
	_restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	body.add_child(_restart_btn)

	_settings_btn = PremiumPopup.make_button("secondary", "settings", "icons/icon_gear.png", btn_size, 17)
	_settings_btn.name = "SettingsButton"
	_settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	body.add_child(_settings_btn)

	_main_menu_btn = PremiumPopup.make_button("secondary", "main_menu", "icons/icon_home.png", btn_size, 17)
	_main_menu_btn.name = "MainMenuButton"
	_main_menu_btn.pressed.connect(func() -> void: main_menu_pressed.emit())
	body.add_child(_main_menu_btn)
