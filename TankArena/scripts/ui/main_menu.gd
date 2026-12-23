extends Control
## Main menu — Premium Military UI Vertical Slice.
##
## Emits the same signals Main expects: play_pressed, levels_pressed,
## upgrades_pressed, settings_pressed, quit_pressed. All values shown come from
## the live SaveManager / Loc state (coins, unlocked level, completed stars,
## settings). No placeholder data is used.
##
## Layout is built for the 960x540 base viewport and anchored so 16:9, 20:9 and
## 720p/1080p all resolve without overlaps. The Premium Military theme is
## applied to this screen's subtree only.

signal play_pressed
signal levels_pressed
signal upgrades_pressed
signal settings_pressed
signal quit_pressed

const PROFILE_W := 272.0
const PROFILE_H := 72.0
const SIDE_MARGIN := 16.0
const LOGO_WIDTH := 380.0
const LOGO_HEIGHT := 170.0
const BUTTON_WIDTH := 286.0
const PLAY_HEIGHT := 56.0
const BUTTON_HEIGHT := 44.0
const QUICK_SIZE := 42.0

var _coins_label: Label
var _campaign_level_label: Label
var _progress_bar: TextureProgressBar
var _progress_text: Label
var _play_button: UiMenuButton
var _title_label: Label
var _level_panel: NinePatchRect
var _level_caption: Label
var _level_name: Label
var _level_status: Label
var _star_rects: Array[TextureRect] = []
var _level_emblem: TextureRect
var _btn_sound: IconButton
var _btn_music: IconButton
var _btn_language_top: IconButton
var _dust: CPUParticles2D
var _logo_glow: TextureRect
var _last_coins: int = -1
var _fx_ready: bool = false


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.load_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_build_background()
	_build_fx()
	_build_profile_panel()
	_build_top_right_bar()
	_build_center_column()
	_build_quick_bar()
	_build_level_panel()
	SaveManager.changed.connect(_on_save_changed)
	resized.connect(_layout_fx)
	_fx_ready = true
	_layout_fx()
	_refresh_dynamic(false)


# --------------------------------------------------------------------------- helpers

func _anchored(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = or_
	c.offset_bottom = ob


func _make_patch(tex_path: String, ml: int, mt: int, mr: int, mb: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = UiTheme.tex(tex_path)
	n.patch_margin_left = ml
	n.patch_margin_top = mt
	n.patch_margin_right = mr
	n.patch_margin_bottom = mb
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


func _make_label(txt: String, size_px: int, color: Color, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", UiTheme.font_bold() if bold else UiTheme.font_regular())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_icon_button(tex_path: String, icon_px: float, btn_px: float, tooltip_key: String) -> IconButton:
	var b := IconButton.new()
	b.icon_texture = UiTheme.tex(tex_path)
	b.icon_size = Vector2(icon_px, icon_px)
	b.tooltip_key = tooltip_key
	b.custom_minimum_size = Vector2(btn_px, btn_px)
	return b


# --------------------------------------------------------------------------- background & fx

func _build_background() -> void:
	var bg := TextureRect.new()
	bg.name = "Background"
	bg.texture = UiTheme.tex("backgrounds/main_menu_background.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UiKit.full_rect(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.color = Color(0.015, 0.03, 0.055, 0.20)
	UiKit.full_rect(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var vignette := TextureRect.new()
	vignette.name = "Vignette"
	vignette.texture = UiTheme.tex("fx/vignette.png")
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	UiKit.full_rect(vignette)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)


func _build_fx() -> void:
	_logo_glow = TextureRect.new()
	_logo_glow.name = "LogoGlow"
	_logo_glow.texture = UiTheme.tex("fx/glow_gold.png")
	_logo_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_anchored(_logo_glow, 0.5, 0.0, 0.5, 0.0, -220.0, -42.0, 220.0, 196.0)
	_logo_glow.modulate = Color(1.0, 0.82, 0.50, 0.24)
	_logo_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo_glow)
	var pulse := create_tween().set_loops()
	pulse.tween_property(_logo_glow, "modulate:a", 0.36, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(_logo_glow, "modulate:a", 0.20, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_dust = CPUParticles2D.new()
	_dust.name = "GoldDust"
	_dust.texture = UiTheme.tex("fx/particle_gold.png")
	_dust.amount = 22
	_dust.lifetime = 12.0
	_dust.preprocess = 12.0
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = Vector2(360.0, 220.0)
	_dust.direction = Vector2(0.25, -1.0)
	_dust.spread = 40.0
	_dust.gravity = Vector2(2.0, -5.0)
	_dust.initial_velocity_min = 4.0
	_dust.initial_velocity_max = 16.0
	_dust.scale_amount_min = 0.25
	_dust.scale_amount_max = 0.70
	_dust.color = Color(1.0, 0.86, 0.56, 0.55)
	_dust.emitting = true
	add_child(_dust)


func _layout_fx() -> void:
	if not _fx_ready:
		return
	if _dust != null:
		_dust.position = size * 0.5


# --------------------------------------------------------------------------- top-left profile

func _build_profile_panel() -> void:
	var panel := _make_patch("panels/player_profile_frame.png", 26, 22, 26, 22)
	panel.name = "ProfilePanel"
	_anchored(panel, 0.0, 0.0, 0.0, 0.0, SIDE_MARGIN, 14.0, SIDE_MARGIN + PROFILE_W, 14.0 + PROFILE_H)
	add_child(panel)

	var avatar := TextureRect.new()
	avatar.name = "CommanderPortrait"
	avatar.texture = UiTheme.tex("hud/player_portrait.png")
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchored(avatar, 0.0, 0.0, 0.0, 0.0, 18.0, 11.0, 68.0, 61.0)
	panel.add_child(avatar)

	_campaign_level_label = _make_label("", 13, UiTheme.COL_GOLD_LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_campaign_level_label.name = "CampaignLevelLabel"
	_campaign_level_label.clip_text = true
	_anchored(_campaign_level_label, 0.0, 0.0, 0.0, 0.0, 78.0, 9.0, 256.0, 29.0)
	panel.add_child(_campaign_level_label)

	_progress_bar = TextureProgressBar.new()
	_progress_bar.name = "CampaignProgressBar"
	_progress_bar.texture_under = UiTheme.tex("levels/progress_bar_bg.png")
	_progress_bar.texture_progress = UiTheme.tex("levels/progress_bar_fill.png")
	_progress_bar.nine_patch_stretch = true
	_progress_bar.stretch_margin_left = 10
	_progress_bar.stretch_margin_top = 4
	_progress_bar.stretch_margin_right = 10
	_progress_bar.stretch_margin_bottom = 4
	_progress_bar.max_value = SaveManager.MAX_LEVEL
	_progress_bar.step = 1
	_progress_bar.value = 0
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchored(_progress_bar, 0.0, 0.0, 0.0, 0.0, 78.0, 36.0, 218.0, 48.0)
	panel.add_child(_progress_bar)

	_progress_text = _make_label("0 / 10", 11, UiTheme.COL_GOLD_LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_progress_text.name = "CampaignProgressText"
	_anchored(_progress_text, 0.0, 0.0, 0.0, 0.0, 218.0, 33.0, 256.0, 52.0)
	panel.add_child(_progress_text)


# --------------------------------------------------------------------------- top-right bar

func _build_top_right_bar() -> void:
	var bar := HBoxContainer.new()
	bar.name = "TopRightBar"
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 8)
	_anchored(bar, 1.0, 0.0, 1.0, 0.0, -260.0, 14.0, -SIDE_MARGIN, 60.0)
	add_child(bar)

	var currency := _make_patch("panels/currency_panel.png", 24, 20, 24, 20)
	currency.name = "CurrencyPanel"
	currency.custom_minimum_size = Vector2(136.0, 46.0)
	bar.add_child(currency)

	var row := HBoxContainer.new()
	row.name = "CurrencyRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchored(row, 0.0, 0.0, 1.0, 1.0, 12.0, 0.0, -10.0, 0.0)
	currency.add_child(row)

	var coin_icon := TextureRect.new()
	coin_icon.name = "CoinIcon"
	coin_icon.texture = UiTheme.tex("icons/icon_coin.png")
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(26.0, 26.0)
	coin_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(coin_icon)

	_coins_label = _make_label("0", 18, UiTheme.COL_GOLD_PALE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_coins_label.name = "CoinsLabel"
	_coins_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.85))
	_coins_label.add_theme_constant_override("outline_size", 3)
	_coins_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_coins_label)

	_btn_language_top = _make_icon_button("icons/icon_globe.png", 24.0, 46.0, "language")
	_btn_language_top.name = "LanguageButton"
	bar.add_child(_btn_language_top)
	_btn_language_top.pressed.connect(_toggle_language)


# --------------------------------------------------------------------------- center column

func _build_center_column() -> void:
	var col := VBoxContainer.new()
	col.name = "CenterColumn"
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 0)
	_anchored(col, 0.5, 0.5, 0.5, 0.5, -190.0, -260.0, 190.0, 268.0)
	add_child(col)

	var logo := TextureRect.new()
	logo.name = "GameLogo"
	logo.texture = UiTheme.tex("main_menu/game_logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(LOGO_WIDTH, LOGO_HEIGHT)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)

	_title_label = _make_label(Loc.t("game_title"), 23, UiTheme.COL_GOLD_LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_title_label.name = "ArabicTitleLabel"
	_title_label.add_theme_color_override("font_outline_color", Color(0.09, 0.05, 0.015, 0.95))
	_title_label.add_theme_constant_override("outline_size", 6)
	_title_label.custom_minimum_size = Vector2(0.0, 26.0)
	_title_label.visible = Loc.lang == "ar"
	col.add_child(_title_label)

	var tagline := _make_label(Loc.t("tagline"), 12, UiTheme.COL_STEEL_PALE, false, HORIZONTAL_ALIGNMENT_CENTER)
	tagline.name = "TaglineLabel"
	tagline.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.8))
	tagline.add_theme_constant_override("outline_size", 3)
	tagline.custom_minimum_size = Vector2(0.0, 18.0)
	col.add_child(tagline)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 4.0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	var buttons := VBoxContainer.new()
	buttons.name = "MenuButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_BEGIN
	buttons.add_theme_constant_override("separation", 6)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(buttons)

	_play_button = _add_menu_button(buttons, "play", "play", "icons/icon_play.png", Vector2(20.0, 20.0), 23, 28.0, 60.0, PLAY_HEIGHT)
	_play_button.name = "PlayButton"
	_play_button.pressed.connect(func() -> void: play_pressed.emit())

	var b_levels := _add_menu_button(buttons, "levels", "levels", "icons/icon_levels.png", Vector2(24.0, 24.0), 17, 24.0, 58.0, BUTTON_HEIGHT)
	b_levels.name = "LevelsButton"
	b_levels.pressed.connect(func() -> void: levels_pressed.emit())

	var b_upgrades := _add_menu_button(buttons, "upgrades", "upgrades", "icons/icon_upgrade.png", Vector2(22.0, 22.0), 17, 24.0, 58.0, BUTTON_HEIGHT)
	b_upgrades.name = "UpgradesButton"
	b_upgrades.pressed.connect(func() -> void: upgrades_pressed.emit())

	var b_settings := _add_menu_button(buttons, "settings", "settings", "icons/icon_gear.png", Vector2(22.0, 22.0), 17, 24.0, 58.0, BUTTON_HEIGHT)
	b_settings.name = "MenuSettingsButton"
	b_settings.pressed.connect(func() -> void: settings_pressed.emit())

	var b_exit := _add_menu_button(buttons, "exit", "quit", "icons/icon_exit.png", Vector2(22.0, 22.0), 17, 24.0, 58.0, BUTTON_HEIGHT)
	b_exit.name = "ExitButton"
	b_exit.pressed.connect(func() -> void: quit_pressed.emit())


func _add_menu_button(parent: Node, variant: String, loc_key: String, icon_path: String, icon_size: Vector2, font_px: int, icon_left: float, content_left: float, height: float) -> UiMenuButton:
	var b := UiMenuButton.new()
	b.variant = variant
	b.label_text = Loc.t(loc_key)
	b.label_key = loc_key
	b.icon_texture = UiTheme.tex(icon_path)
	b.icon_size = icon_size
	b.icon_left = icon_left
	b.font_size = font_px
	b.content_left = content_left
	b.content_right = 24.0
	b.custom_minimum_size = Vector2(BUTTON_WIDTH, height)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	return b


# --------------------------------------------------------------------------- bottom-left quick controls

func _build_quick_bar() -> void:
	var quick := HBoxContainer.new()
	quick.name = "QuickBar"
	quick.add_theme_constant_override("separation", 6)
	var total_w := QUICK_SIZE * 2.0 + 6.0
	_anchored(quick, 0.0, 1.0, 0.0, 1.0, SIDE_MARGIN, -72.0, SIDE_MARGIN + total_w, -72.0 + QUICK_SIZE)
	add_child(quick)

	_btn_sound = _make_icon_button("icons/icon_sound_on.png", 22.0, QUICK_SIZE, "sound")
	_btn_sound.name = "QuickSoundButton"
	quick.add_child(_btn_sound)
	_btn_sound.pressed.connect(_toggle_sound)

	_btn_music = _make_icon_button("icons/icon_music_on.png", 22.0, QUICK_SIZE, "music")
	_btn_music.name = "QuickMusicButton"
	quick.add_child(_btn_music)
	_btn_music.pressed.connect(_toggle_music)

	var version := str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	if version == "":
		version = "0.1.0"
	var version_label := _make_label("Tank Arena  •  v%s" % version, 10, Color(0.72, 0.78, 0.87, 0.85))
	version_label.name = "VersionLabel"
	version_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.8))
	version_label.add_theme_constant_override("outline_size", 3)
	_anchored(version_label, 0.0, 1.0, 0.0, 1.0, SIDE_MARGIN + 2.0, -24.0, 250.0, -6.0)
	add_child(version_label)


# --------------------------------------------------------------------------- bottom-right current level

func _build_level_panel() -> void:
	_level_panel = _make_patch("panels/level_progress_panel.png", 28, 24, 28, 24)
	_level_panel.name = "CurrentLevelPanel"
	_anchored(_level_panel, 1.0, 1.0, 1.0, 1.0, -304.0, -104.0, -SIDE_MARGIN, -14.0)
	add_child(_level_panel)

	_level_caption = _make_label("", 12, UiTheme.COL_GOLD_LIGHT, true)
	_level_caption.name = "CurrentLevelCaption"
	_level_caption.clip_text = true
	_anchored(_level_caption, 0.0, 0.0, 0.0, 0.0, 24.0, 14.0, 204.0, 30.0)
	_level_panel.add_child(_level_caption)

	_level_name = _make_label("", 17, UiTheme.COL_TEXT, true)
	_level_name.name = "CurrentLevelName"
	_level_name.clip_text = true
	_level_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_anchored(_level_name, 0.0, 0.0, 0.0, 0.0, 24.0, 30.0, 206.0, 55.0)
	_level_panel.add_child(_level_name)

	var stars_row := HBoxContainer.new()
	stars_row.name = "LevelStars"
	stars_row.add_theme_constant_override("separation", 2)
	stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchored(stars_row, 0.0, 0.0, 0.0, 0.0, 24.0, 59.0, 84.0, 77.0)
	_level_panel.add_child(stars_row)
	for i in 3:
		var st := TextureRect.new()
		st.texture = UiTheme.tex("levels/star_empty.png")
		st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		st.custom_minimum_size = Vector2(18.0, 18.0)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stars_row.add_child(st)
		_star_rects.append(st)

	_level_status = _make_label("", 11, UiTheme.COL_STEEL_PALE)
	_level_status.name = "LevelStatusLabel"
	_level_status.clip_text = true
	_anchored(_level_status, 0.0, 0.0, 0.0, 0.0, 90.0, 57.0, 206.0, 78.0)
	_level_panel.add_child(_level_status)

	_level_emblem = TextureRect.new()
	_level_emblem.name = "CampaignEmblem"
	_level_emblem.texture = UiTheme.tex("main_menu/emblem_campaign_shield.png")
	_level_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_level_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_level_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchored(_level_emblem, 0.0, 0.0, 0.0, 0.0, 210.0, 17.0, 266.0, 73.0)
	_level_panel.add_child(_level_emblem)


# --------------------------------------------------------------------------- live data binding

func _on_save_changed() -> void:
	_refresh_dynamic(true)


func _refresh_dynamic(pop_coins: bool) -> void:
	var coins := SaveManager.get_coins()
	if _coins_label != null:
		_coins_label.text = str(coins)
	if pop_coins and _last_coins >= 0 and coins != _last_coins:
		_pop_coins()
	_last_coins = coins

	var unlocked := clampi(int(SaveManager.data.get("unlocked_level", 1)), 1, SaveManager.MAX_LEVEL)
	var completed: Dictionary = SaveManager.data.get("completed", {})
	var completed_count := completed.size()

	if _campaign_level_label != null:
		_campaign_level_label.text = "%s %d" % [Loc.t("campaign_level"), unlocked]
	if _progress_bar != null:
		_progress_bar.max_value = float(SaveManager.MAX_LEVEL)
		_progress_bar.value = float(completed_count)
	if _progress_text != null:
		_progress_text.text = "%d / %d" % [completed_count, SaveManager.MAX_LEVEL]
	if _play_button != null:
		_play_button.set_label_text(Loc.t("continue_level") if unlocked > 1 else Loc.t("play"))

	if _level_caption != null:
		_level_caption.text = "%s  •  %d" % [Loc.t("current_level"), unlocked]
		_level_name.text = Loc.t("level_%d" % unlocked)
		var stars := SaveManager.get_level_stars(unlocked)
		for i in _star_rects.size():
			_star_rects[i].texture = UiTheme.tex("levels/star_full.png" if i < stars else "levels/star_empty.png")
		if stars > 0:
			_level_status.text = "%d / 3  %s" % [stars, Loc.t("stars")]
			_level_status.add_theme_color_override("font_color", UiTheme.COL_GOLD_LIGHT)
		else:
			_level_status.text = Loc.t("not_completed")
			_level_status.add_theme_color_override("font_color", UiTheme.COL_MUTED)

	if _btn_sound != null:
		var sfx_on := float(SaveManager.get_setting("sfx", 0.8)) > 0.001
		_btn_sound.set_icon_texture(UiTheme.tex("icons/icon_sound_on.png" if sfx_on else "icons/icon_sound_off.png"))
		_btn_sound.set_tooltip_key("sound")
	if _btn_music != null:
		var music_on := float(SaveManager.get_setting("music", 0.7)) > 0.001
		_btn_music.set_icon_texture(UiTheme.tex("icons/icon_music_on.png" if music_on else "icons/icon_music_off.png"))
		_btn_music.set_tooltip_key("music")


func _pop_coins() -> void:
	if _coins_label == null:
		return
	_coins_label.pivot_offset = _coins_label.size * 0.5
	var tw := create_tween()
	tw.tween_property(_coins_label, "scale", Vector2(1.22, 1.22), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_coins_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# --------------------------------------------------------------------------- actions

func _toggle_language() -> void:
	var new_lang := "en" if Loc.lang == "ar" else "ar"
	SaveManager.set_setting("language", new_lang)
	Loc.set_language(new_lang)


func _toggle_sound() -> void:
	var is_on := float(SaveManager.get_setting("sfx", 0.8)) > 0.001
	SaveManager.set_setting("sfx", 0.0 if is_on else 0.8)
	AudioManager.apply_volumes()
	if is_on:
		# Confirm the unmute audibly (the button click happened while muted).
		AudioManager.play_sfx("click", 0.6)


func _toggle_music() -> void:
	var is_on := float(SaveManager.get_setting("music", 0.7)) > 0.001
	SaveManager.set_setting("music", 0.0 if is_on else 0.7)
	AudioManager.apply_volumes()
