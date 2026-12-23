extends Control
## Level select grid: 10 levels, lock state and earned stars.

signal level_chosen(level_id: int)
signal back_pressed

var _grid: GridContainer


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.apply_rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UiKit.screen_dimmer(0.88))
	var title := UiKit.label(Loc.t("level_select"), 36, UiKit.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 16
	title.offset_bottom = 68
	add_child(title)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.anchor_left = 0.5
	_grid.anchor_right = 0.5
	_grid.anchor_top = 0.5
	_grid.anchor_bottom = 0.5
	_grid.offset_left = -410
	_grid.offset_right = 410
	_grid.offset_top = -170
	_grid.offset_bottom = 190
	add_child(_grid)
	for i in range(1, 11):
		_grid.add_child(_make_level_button(i))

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


func _make_level_button(level_id: int) -> Button:
	var unlocked := SaveManager.is_level_unlocked(level_id)
	var stars := SaveManager.get_level_stars(level_id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 148)
	b.focus_mode = Control.FOCUS_ALL
	b.disabled = not unlocked
	var name_key := "level_%d" % level_id
	var lines: Array[String] = []
	lines.append("%s %d" % [Loc.t("level"), level_id])
	lines.append(Loc.t(name_key))
	if not unlocked:
		lines.append("🔒 " + Loc.t("locked"))
	else:
		var star_txt := ""
		for i in 3:
			star_txt += "★" if i < stars else "☆"
		lines.append(star_txt)
	b.text = "\n".join(lines)
	b.add_theme_font_size_override("font_size", 15)
	if stars > 0:
		b.add_theme_stylebox_override("normal", UiKit.make_stylebox(Color(0.14, 0.22, 0.18), Color(0.4, 0.7, 0.45)))
	if unlocked:
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("click", 0.7)
			level_chosen.emit(level_id)
		)
	return b
