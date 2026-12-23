extends Control
## Settings: music/sfx volume, camera shake, touch controls mode, language.

signal back_pressed

var _box: VBoxContainer
var _root_panel: PanelContainer


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.apply_rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UiKit.screen_dimmer(0.9))
	var title := UiKit.label(Loc.t("settings"), 34, UiKit.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 18
	title.offset_bottom = 66
	add_child(title)

	_root_panel = PanelContainer.new()
	_root_panel.anchor_left = 0.5
	_root_panel.anchor_right = 0.5
	_root_panel.anchor_top = 0.5
	_root_panel.anchor_bottom = 0.5
	_root_panel.offset_left = -330
	_root_panel.offset_right = 330
	_root_panel.offset_top = -180
	_root_panel.offset_bottom = 200
	add_child(_root_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_root_panel.add_child(_box)

	_add_slider(Loc.t("music"), "music")
	_add_slider(Loc.t("sfx"), "sfx")
	_add_toggle(Loc.t("shake"), "shake")
	_add_toggle(Loc.t("touch_controls"), "touch_controls")
	_add_toggle(Loc.t("language"), "language")
	_add_toggle(Loc.t("aim_mode"), "aim_mode")

	var back := UiKit.button(Loc.t("back"), func() -> void: back_pressed.emit(), Vector2(180, 46))
	back.anchor_left = 0.0
	back.anchor_right = 0.0
	back.anchor_top = 1.0
	back.anchor_bottom = 1.0
	back.offset_left = 20
	back.offset_right = 200
	back.offset_top = -66
	back.offset_bottom = -20
	add_child(back)


func _row(label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UiKit.label(label_text, 20, UiKit.COL_TEXT, true)
	l.custom_minimum_size = Vector2(260, 0)
	row.add_child(l)
	_box.add_child(row)
	return row


func _add_slider(label_text: String, key: String) -> void:
	var row := _row(label_text)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(SaveManager.get_setting(key, 0.7))
	s.custom_minimum_size = Vector2(300, 32)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val_lbl := UiKit.label("%d%%" % int(round(s.value * 100.0)), 18, UiKit.COL_MUTED)
	s.value_changed.connect(func(v: float) -> void:
		SaveManager.set_setting(key, v)
		val_lbl.text = "%d%%" % int(round(v * 100.0))
		AudioManager.apply_volumes()
	)
	row.add_child(s)
	row.add_child(val_lbl)


func _add_toggle(label_text: String, key: String) -> void:
	var row := _row(label_text)
	var b := Button.new()
	b.custom_minimum_size = Vector2(220, 42)
	b.add_theme_font_size_override("font_size", 18)
	b.text = _toggle_text(key)
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 0.7)
		_cycle_setting(key)
		b.text = _toggle_text(key)
	)
	row.add_child(b)


func _toggle_text(key: String) -> String:
	match key:
		"shake":
			return Loc.t("on") if bool(SaveManager.get_setting("shake", true)) else Loc.t("off")
		"touch_controls":
			var v := str(SaveManager.get_setting("touch_controls", "auto"))
			return Loc.t("touch_auto") if v == "auto" else (Loc.t("touch_always") if v == "always" else Loc.t("touch_off"))
		"language":
			return "العربية" if Loc.lang == "ar" else "English"
		"aim_mode":
			var v := str(SaveManager.get_setting("aim_mode", "manual"))
			return Loc.t("aim_manual") if v == "manual" else Loc.t("aim_assisted")
		_:
			return ""


func _cycle_setting(key: String) -> void:
	match key:
		"shake":
			SaveManager.set_setting("shake", not bool(SaveManager.get_setting("shake", true)))
		"touch_controls":
			var v := str(SaveManager.get_setting("touch_controls", "auto"))
			var nxt := "auto" if v == "auto" else ("always" if v == "always" else "off")
			SaveManager.set_setting("touch_controls", nxt)
		"language":
			var nl := "en" if Loc.lang == "ar" else "ar"
			SaveManager.set_setting("language", nl)
			Loc.set_language(nl)
			_rebuild()
		"aim_mode":
			var v := str(SaveManager.get_setting("aim_mode", "manual"))
			SaveManager.set_aim_mode("assisted" if v == "manual" else "manual")
		_:
			pass


func _refresh_title() -> void:
	if has_node("Title"):
		var t := get_node("Title") as Label
		t.text = Loc.t("settings")


func _rebuild() -> void:
	## Rebuild the settings panel in the new language without leaving the screen.
	for c in _box.get_children():
		c.queue_free()
	_box.modulate.a = 1.0
	# Simplest: reload this screen in place via Main signal is not available, so recreate rows.
	_add_slider(Loc.t("music"), "music")
	_add_slider(Loc.t("sfx"), "sfx")
	_add_toggle(Loc.t("shake"), "shake")
	_add_toggle(Loc.t("touch_controls"), "touch_controls")
	_add_toggle(Loc.t("language"), "language")
	_add_toggle(Loc.t("aim_mode"), "aim_mode")
	add_theme_font_override("font", UiKit.font_regular())
	UiKit.apply_rtl(self)
