class_name UiKit
extends RefCounted
## Shared UI helpers: theme, styled buttons and labels. Keeps all screens visually consistent.

const COL_BG := Color(0.07, 0.09, 0.13)
const COL_PANEL := Color(0.11, 0.14, 0.2, 0.96)
const COL_PANEL_LIGHT := Color(0.16, 0.2, 0.28, 0.96)
const COL_ACCENT := Color(1.0, 0.72, 0.2)
const COL_ACCENT_DARK := Color(0.75, 0.45, 0.08)
const COL_TEXT := Color(0.94, 0.96, 1.0)
const COL_MUTED := Color(0.62, 0.68, 0.78)
const COL_DANGER := Color(0.92, 0.3, 0.28)
const COL_GOOD := Color(0.35, 0.82, 0.45)
const COL_INFO := Color(0.35, 0.68, 0.95)

static var _regular: Font
static var _bold: Font


static func font_regular() -> Font:
	if _regular == null:
		if ResourceLoader.exists(AssetRegistry.FONT_REGULAR):
			_regular = load(AssetRegistry.FONT_REGULAR)
		else:
			_regular = ThemeDB.fallback_font
	return _regular


static func font_bold() -> Font:
	if _bold == null:
		if ResourceLoader.exists(AssetRegistry.FONT_BOLD):
			_bold = load(AssetRegistry.FONT_BOLD)
		else:
			_bold = ThemeDB.fallback_font
	return _bold


static func make_stylebox(bg: Color, border: Color, radius: int = 10, border_width: int = 2, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad + 4
	sb.content_margin_right = pad + 4
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = font_regular()
	th.default_font_size = 18
	th.set_stylebox("normal", "Button", make_stylebox(COL_PANEL_LIGHT, Color(0.3, 0.36, 0.46)))
	th.set_stylebox("hover", "Button", make_stylebox(Color(0.22, 0.27, 0.36), COL_ACCENT))
	th.set_stylebox("pressed", "Button", make_stylebox(Color(0.3, 0.24, 0.12), COL_ACCENT))
	th.set_stylebox("focus", "Button", make_stylebox(Color(0, 0, 0, 0), COL_ACCENT, 10, 2))
	th.set_stylebox("disabled", "Button", make_stylebox(Color(0.1, 0.12, 0.16, 0.7), Color(0.2, 0.23, 0.28)))
	th.set_color("font_color", "Button", COL_TEXT)
	th.set_color("font_hover_color", "Button", Color(1, 0.95, 0.82))
	th.set_color("font_pressed_color", "Button", COL_ACCENT)
	th.set_color("font_disabled_color", "Button", COL_MUTED)
	th.set_color("font_color", "Label", COL_TEXT)
	th.set_color("font_color", "CheckBox", COL_TEXT)
	th.set_font("font", "Button", font_bold())
	th.set_stylebox("panel", "PanelContainer", make_stylebox(COL_PANEL, Color(0.26, 0.32, 0.42)))
	th.set_stylebox("panel", "Panel", make_stylebox(COL_PANEL, Color(0.26, 0.32, 0.42)))
	th.set_stylebox("background", "ProgressBar", make_stylebox(Color(0.05, 0.06, 0.09), Color(0.22, 0.26, 0.34), 6, 2, 0))
	th.set_stylebox("fill", "ProgressBar", make_stylebox(COL_DANGER, Color(0, 0, 0, 0), 6, 0, 0))
	return th


static func apply_rtl(node: Control) -> void:
	node.layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.lang == "ar" else Control.LAYOUT_DIRECTION_LTR


static func label(text: String, size: int = 18, color: Color = COL_TEXT, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font_bold())
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, callback: Callable, min_size: Vector2 = Vector2(220, 52), font_size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click", 0.7)
		callback.call()
	)
	return b


static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func screen_dimmer(alpha: float = 0.72) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = Color(0.02, 0.03, 0.05, alpha)
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_STOP
	return cr
