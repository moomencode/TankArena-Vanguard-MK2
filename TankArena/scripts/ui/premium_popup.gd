class_name PremiumPopup
extends RefCounted
## Shared builder for the Premium Military overlay screens (Pause / Victory /
## Defeat). Each screen applies `UiTheme.load_theme()` to its own subtree only
## and layers a dim + nine-patch popup frame built here.
##
## Callers work with plain data: every number shown on these screens comes from
## SaveManager / LevelRoot result dictionaries. No placeholder values exist.

const STRETCH_MARGINS := Vector4i(48, 56, 48, 56)


static func add_dim(root: Control, alpha: float = 0.78) -> ColorRect:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.012, 0.022, 0.042, alpha)
	UiKit.full_rect(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	return dim


static func make_label(text: String, size_px: int, color: Color, bold: bool = true, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.font_bold() if bold else UiTheme.font_regular())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func make_icon(rel_path: String, px: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiTheme.tex(rel_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.custom_minimum_size = Vector2(px, px)
	tr.size = Vector2(px, px)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func make_button(variant: String, label_key: String, icon_rel: String, min_size: Vector2, font_size: int = 17, icon_size: float = 22.0) -> UiMenuButton:
	var b := UiMenuButton.new()
	b.variant = variant
	b.label_key = label_key
	if icon_rel != "":
		b.icon_texture = UiTheme.tex(icon_rel)
	b.icon_size = Vector2(icon_size, icon_size)
	b.icon_left = 16.0
	b.content_left = 50.0
	b.content_right = 16.0
	b.font_size = font_size
	b.custom_minimum_size = min_size
	return b


static func make_divider(width: float, height: float = 8.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiTheme.tex("panels/divider_gold.png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.custom_minimum_size = Vector2(width, height)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Builds Dim + centered nine-patch popup frame with a title header row.
## Returns { "center", "frame", "body", "title", "header" }.
static func build_frame(
		screen: Control,
		popup_tex: String,
		frame_size: Vector2,
		title_text: String,
		title_color: Color,
		icon_tex: String = "",
		header_icon_size: float = 30.0,
		title_size: int = 24
	) -> Dictionary:
	var center := CenterContainer.new()
	center.name = "PopupCenter"
	UiKit.full_rect(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(center)

	var frame := Control.new()
	frame.name = "Popup"
	frame.custom_minimum_size = frame_size
	frame.size = frame_size
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(frame)

	var bg := NinePatchRect.new()
	bg.name = "Frame"
	bg.texture = UiTheme.tex(popup_tex)
	bg.patch_margin_left = float(STRETCH_MARGINS.x)
	bg.patch_margin_top = float(STRETCH_MARGINS.y)
	bg.patch_margin_right = float(STRETCH_MARGINS.z)
	bg.patch_margin_bottom = float(STRETCH_MARGINS.w)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(bg)
	UiKit.full_rect(bg)

	var header := CenterContainer.new()
	header.name = "Header"
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.0
	header.offset_left = 18.0
	header.offset_top = 4.0
	header.offset_right = -18.0
	header.offset_bottom = 54.0
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(header)

	var hrow := HBoxContainer.new()
	hrow.name = "HeaderRow"
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 10)
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(hrow)

	if icon_tex != "":
		var icon := make_icon(icon_tex, header_icon_size)
		icon.name = "HeaderIcon"
		hrow.add_child(icon)

	var title := make_label(title_text, title_size, title_color, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "Title"
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.85))
	hrow.add_child(title)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.anchor_left = 0.0
	body.anchor_top = 0.0
	body.anchor_right = 1.0
	body.anchor_bottom = 1.0
	body.offset_left = 36.0
	body.offset_top = 66.0
	body.offset_right = -36.0
	body.offset_bottom = -22.0
	body.add_theme_constant_override("separation", 8)
	frame.add_child(body)

	return {"center": center, "frame": frame, "body": body, "title": title, "header": header, "bg": bg}


## Two-column stats panel (caption left, value right, fixed LTR ordering so
## Arabic labels still align with their numbers). `rows` items are
## [caption, value, value_color_or_null].
static func make_stats_panel(rows: Array, caption_width: float, row_height: float = 22.0) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "StatsPanel"
	panel.add_theme_stylebox_override("panel", UiKit.make_stylebox(
		Color(0.02, 0.045, 0.075, 0.62), Color(0.44, 0.56, 0.70, 0.42), 10, 1, 6))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 2
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(grid)
	var values: Array[Label] = []
	for row in rows:
		var cap := make_label(str(row[0]), 14, UiTheme.COL_TEXT_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		cap.custom_minimum_size = Vector2(caption_width, row_height)
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cap)
		var col: Color = UiTheme.COL_GOLD_PALE
		if row.size() > 2 and row[2] != null:
			col = row[2]
		var val := make_label(str(row[1]), 15, col, true, HORIZONTAL_ALIGNMENT_RIGHT)
		val.custom_minimum_size = Vector2(0.0, row_height)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(val)
		values.append(val)
	return {"panel": panel, "grid": grid, "values": values}


## "Level 5 — Warlord's Den" style label from Loc keys (no hard-coded names).
static func level_display_name(level_id: int) -> String:
	var id := clampi(level_id, 1, GameState.MAX_LEVEL)
	return "%s %d — %s" % [Loc.t("level"), id, Loc.t("level_%d" % id)]
