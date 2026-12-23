extends Control
## Victory overlay — Premium Military UI (victory_popup frame).
## setup(summary, result) MUST be called before add_child (Main does this).
## Every figure comes from SaveManager's summary and LevelRoot's result:
##   summary: first_clear, stars, coins_granted, next_level, best_stars, unlocked_next
##   result:  level_id, stars, reward_base, bonus_coins, coins, kills, time
##
## Replay clarity: SaveManager only grants coins on the first clear. A replay
## shows the granted amount (0) and an explicit "Replay — no bonus reward" row
## instead of the old misleading previous-completions counter.

signal next_pressed
signal replay_pressed
signal levels_pressed

const FRAME_SIZE := Vector2(720, 424)

var _summary: Dictionary = {}
var _result: Dictionary = {}

var _frame: Control
var _title_label: Label
var _level_label: Label
var _stars_row: HBoxContainer
var _stats_panel: PanelContainer
var _stat_values: Dictionary = {}
var _next_btn: UiMenuButton
var _replay_btn: UiMenuButton
var _levels_btn: UiMenuButton


func setup(summary: Dictionary, result: Dictionary) -> void:
	_summary = summary.duplicate(true)
	_result = result.duplicate(true)


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.apply_rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.load_theme()

	var level_id := clampi(int(_result.get("level_id", _summary.get("level", 1))), 1, GameState.MAX_LEVEL)
	var campaign_done := level_id >= GameState.MAX_LEVEL
	var title_text := Loc.t("campaign_complete") if campaign_done else Loc.t("victory")

	PremiumPopup.add_dim(self, 0.80)

	var built := PremiumPopup.build_frame(
		self, "popups/victory_popup.png", FRAME_SIZE,
		title_text, UiTheme.COL_GOLD_LIGHT,
		"icons/icon_trophy.png", 32.0, 24)
	_frame = built["frame"]
	_frame.name = "VictoryPopup"
	_title_label = built["title"]
	_title_label.name = "VictoryTitle"
	var body: VBoxContainer = built["body"]
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 8)

	_level_label = PremiumPopup.make_label(
		PremiumPopup.level_display_name(level_id), 15, UiTheme.COL_TEXT_SOFT, true,
		HORIZONTAL_ALIGNMENT_CENTER)
	_level_label.name = "LevelLabel"
	body.add_child(_level_label)

	var stars := clampi(int(_summary.get("stars", _result.get("stars", 1))), 0, 3)
	_stars_row = HBoxContainer.new()
	_stars_row.name = "StarsRow"
	_stars_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_row.add_theme_constant_override("separation", 8)
	_stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var star := TextureRect.new()
		star.name = "Star%d" % (i + 1)
		star.texture = UiTheme.tex("levels/star_full.png" if i < stars else "levels/star_empty.png")
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		star.custom_minimum_size = Vector2(44, 44)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stars_row.add_child(star)
	body.add_child(_stars_row)

	body.add_child(PremiumPopup.make_divider(400.0, 8.0))

	var first_clear := bool(_summary.get("first_clear", int(_summary.get("coins_granted", 0)) > 0))
	var base_reward := int(_result.get("reward_base", 0))
	var bonus := int(_result.get("bonus_coins", 0))
	var granted := int(_summary.get("coins_granted", 0))
	var kills := int(_result.get("kills", 0))
	var time_sec := float(_result.get("time", 0.0))
	var replay_note := Loc.t("first_clear_note") if first_clear else Loc.t("replay_no_bonus")
	var granted_col := UiTheme.COL_GOLD_PALE if granted > 0 else UiTheme.COL_TEXT_SOFT
	var replay_col := UiTheme.COL_GOLD_LIGHT if first_clear else UiTheme.COL_AMBER

	var stats := PremiumPopup.make_stats_panel([
		[Loc.t("level_reward"), str(base_reward), UiTheme.COL_TEXT_SOFT],
		[Loc.t("collected_coins"), str(bonus), UiTheme.COL_GOLD_PALE],
		[Loc.t("coins_granted"), str(granted), granted_col],
		[Loc.t("enemies_destroyed"), str(kills), UiTheme.COL_TEXT_SOFT],
		[Loc.t("time"), "%.1f %s" % [time_sec, Loc.t("seconds_unit")], UiTheme.COL_TEXT],
		[Loc.t("replay_status"), replay_note, replay_col],
	], 280.0)
	_stats_panel = stats["panel"]
	_stats_panel.name = "RewardsPanel"
	body.add_child(_stats_panel)
	var vals: Array = stats["values"]
	_stat_values = {
		"level_reward": vals[0], "collected_coins": vals[1], "coins_granted": vals[2],
		"enemies_destroyed": vals[3], "time": vals[4], "replay_status": vals[5],
	}

	var row := HBoxContainer.new()
	row.name = "ButtonRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)

	var show_next := int(_summary.get("next_level", 0)) > 0 and not campaign_done
	_next_btn = PremiumPopup.make_button("primary", "next_level", "icons/icon_next.png", Vector2(210, 46), 17)
	_next_btn.name = "NextButton"
	_next_btn.visible = show_next
	_next_btn.pressed.connect(func() -> void: next_pressed.emit())
	row.add_child(_next_btn)

	_replay_btn = PremiumPopup.make_button("secondary", "retry", "icons/icon_restart.png", Vector2(190, 46), 17)
	_replay_btn.name = "ReplayButton"
	_replay_btn.pressed.connect(func() -> void: replay_pressed.emit())
	row.add_child(_replay_btn)

	_levels_btn = PremiumPopup.make_button("secondary", "levels", "icons/icon_levels.png", Vector2(150, 46), 17)
	_levels_btn.name = "LevelsButton"
	_levels_btn.pressed.connect(func() -> void: levels_pressed.emit())
	row.add_child(_levels_btn)
