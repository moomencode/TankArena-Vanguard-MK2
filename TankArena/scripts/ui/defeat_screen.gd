extends Control
## Defeat overlay — Premium Military UI (defeat_popup frame).
## setup(result) should be called before add_child (Main does this). When no
## result was supplied it falls back to GameState.last_result. Only real data
## is displayed: level, enemies destroyed, elapsed time and any coins/rewards
## present in the result (LevelRoot's _fail_level sends 0 rewards).

signal retry_pressed
signal levels_pressed
signal upgrades_pressed

const FRAME_SIZE := Vector2(640, 372)
const TITLE_COLOR := Color(1.0, 0.88, 0.82)

var _result: Dictionary = {}
var _has_result: bool = false

var _frame: Control
var _title_label: Label
var _level_label: Label
var _stats_panel: PanelContainer
var _stat_values: Dictionary = {}
var _kills_value: Label
var _time_value: Label
var _rewards_value: Label
var _hint_label: Label
var _retry_btn: UiMenuButton
var _levels_btn: UiMenuButton
var _upgrades_btn: UiMenuButton


func setup(result: Dictionary) -> void:
	_result = result.duplicate(true)
	_has_result = true


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.apply_rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.load_theme()

	var result := _result
	if not _has_result:
		result = GameState.last_result.duplicate(true)
	var level_id := clampi(int(result.get("level_id", GameState.current_level_id)), 1, GameState.MAX_LEVEL)
	var kills := int(result.get("kills", 0))
	var time_sec := float(result.get("time", 0.0))
	var coins := int(result.get("coins", 0))
	var reward_sum := int(result.get("reward_base", 0)) + int(result.get("bonus_coins", 0))
	var has_reward := coins > 0 or reward_sum > 0
	var reward_text := str(coins if coins > 0 else reward_sum) if has_reward else Loc.t("no_rewards")

	PremiumPopup.add_dim(self, 0.80)

	var built := PremiumPopup.build_frame(
		self, "popups/defeat_popup.png", FRAME_SIZE,
		Loc.t("defeat"), TITLE_COLOR,
		"icons/icon_skull.png", 30.0, 25)
	_frame = built["frame"]
	_frame.name = "DefeatPopup"
	_title_label = built["title"]
	_title_label.name = "DefeatTitle"
	var body: VBoxContainer = built["body"]
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 8)

	_level_label = PremiumPopup.make_label(
		PremiumPopup.level_display_name(level_id), 15, UiTheme.COL_TEXT_SOFT, true,
		HORIZONTAL_ALIGNMENT_CENTER)
	_level_label.name = "LevelLabel"
	body.add_child(_level_label)

	var stats := PremiumPopup.make_stats_panel([
		[Loc.t("enemies_destroyed"), str(kills), UiTheme.COL_TEXT],
		[Loc.t("time"), "%.1f %s" % [time_sec, Loc.t("seconds_unit")], UiTheme.COL_TEXT],
		[Loc.t("rewards"), reward_text, UiTheme.COL_GOLD_PALE if has_reward else UiTheme.COL_TEXT_SOFT],
	], 270.0)
	_stats_panel = stats["panel"]
	_stats_panel.name = "DefeatStatsPanel"
	body.add_child(_stats_panel)
	var vals: Array = stats["values"]
	_kills_value = vals[0]
	_time_value = vals[1]
	_rewards_value = vals[2]
	_stat_values = {"kills": _kills_value, "time": _time_value, "rewards": _rewards_value}

	_hint_label = PremiumPopup.make_label(
		Loc.t("defeat_hint"), 14, UiTheme.COL_TEXT_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.name = "DefeatHint"
	body.add_child(_hint_label)

	var row := HBoxContainer.new()
	row.name = "ButtonRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)

	_retry_btn = PremiumPopup.make_button("primary", "retry", "icons/icon_restart.png", Vector2(186, 46), 17)
	_retry_btn.name = "RetryButton"
	_retry_btn.pressed.connect(func() -> void: retry_pressed.emit())
	row.add_child(_retry_btn)

	_levels_btn = PremiumPopup.make_button("secondary", "levels", "icons/icon_levels.png", Vector2(140, 46), 17)
	_levels_btn.name = "LevelsButton"
	_levels_btn.pressed.connect(func() -> void: levels_pressed.emit())
	row.add_child(_levels_btn)

	_upgrades_btn = PremiumPopup.make_button("secondary", "upgrades", "icons/icon_upgrades.png", Vector2(148, 46), 17)
	_upgrades_btn.name = "UpgradesButton"
	_upgrades_btn.pressed.connect(func() -> void: upgrades_pressed.emit())
	row.add_child(_upgrades_btn)
