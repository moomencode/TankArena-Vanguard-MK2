class_name UiTheme
extends RefCounted
## Premium Military UI design system for Tank Arena.
##
## Central palette, asset lookup, StyleBoxTexture factories and Theme builder.
## The generated `res://ui/theme/tank_arena_theme.tres` is produced by
## `ui/tools/build_theme.gd` from `build_theme()` so code and resource stay in sync.

const THEME_PATH := "res://ui/theme/tank_arena_theme.tres"
const ASSET_ROOT := "res://ui/assets/"
const FONT_REGULAR := "res://assets/fonts/Tajawal-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/Tajawal-Bold.ttf"

# --- Palette (matches ui/tools/ui_palette.py) ---------------------------------
const COL_NAVY_DEEP := Color("080d16")
const COL_NAVY := Color("0c1624")
const COL_NAVY_MID := Color("122032")
const COL_NAVY_LIGHT := Color("1c2e44")
const COL_STEEL_DARK := Color("242e3c")
const COL_STEEL := Color("3e4e62")
const COL_STEEL_LIGHT := Color("74869e")
const COL_STEEL_PALE := Color("b0becf")
const COL_GOLD_DARK := Color("784c16")
const COL_GOLD_MID := Color("b07424")
const COL_GOLD := Color("da9e38")
const COL_GOLD_LIGHT := Color("face70")
const COL_GOLD_PALE := Color("ffecb2")
const COL_AMBER := Color("ffac3e")
const COL_GREEN_DARK := Color("142c20")
const COL_GREEN := Color("2e5c3a")
const COL_GREEN_LIGHT := Color("609a60")
const COL_TEAL := Color("2c6670")
const COL_RED_DARK := Color("481212")
const COL_RED := Color("962620")
const COL_RED_LIGHT := Color("e25040")
const COL_BLUE := Color("3874b2")
const COL_BLUE_LIGHT := Color("7ebaf0")
const COL_TEXT := Color("f2f6fc")
const COL_TEXT_SOFT := Color("ced8e6")
const COL_MUTED := Color("96a4b8")
const COL_INK := Color("2a1804")
const COL_INK_HOVER := Color("1a0e02")
const COL_INK_PRESSED := Color("3a2404")
const COL_INK_DISABLED := Color("6e6a60")

const STATES := ["normal", "hover", "pressed", "disabled", "focus"]

## Nine-patch margins (left, top, right, bottom) for button plates, matching
## `ui/asset_manifest.json`.
const BUTTON_MARGINS := {
	"play": Vector4i(36, 24, 36, 24),
	"levels": Vector4i(28, 20, 28, 20),
	"upgrades": Vector4i(28, 20, 28, 20),
	"missions": Vector4i(28, 20, 28, 20),
	"shop": Vector4i(28, 20, 28, 20),
	"settings": Vector4i(28, 20, 28, 20),
	"exit": Vector4i(28, 20, 28, 20),
	"back": Vector4i(24, 18, 24, 18),
	"confirm": Vector4i(24, 18, 24, 18),
	"cancel": Vector4i(24, 18, 24, 18),
	"icon": Vector4i(20, 20, 20, 20),
	"primary": Vector4i(36, 24, 36, 24),
	"secondary": Vector4i(28, 20, 28, 20),
	"green": Vector4i(28, 20, 28, 20),
	"amber": Vector4i(28, 20, 28, 20),
	"danger": Vector4i(24, 18, 24, 18),
	"small_secondary": Vector4i(24, 18, 24, 18),
	"small_primary": Vector4i(24, 18, 24, 18),
	"small_danger": Vector4i(24, 18, 24, 18),
	"btn_primary": Vector4i(36, 24, 36, 24),
	"btn_secondary": Vector4i(28, 20, 28, 20),
	"btn_danger": Vector4i(28, 20, 28, 20),
}

## Content margins used for Button types in the shared Theme.
const BUTTON_CONTENT := {
	"play": Vector4i(40, 12, 40, 12),
	"primary": Vector4i(40, 12, 40, 12),
	"secondary": Vector4i(32, 10, 32, 10),
	"danger": Vector4i(32, 10, 32, 10),
	"green": Vector4i(32, 10, 32, 10),
	"amber": Vector4i(32, 10, 32, 10),
	"small_secondary": Vector4i(28, 8, 28, 8),
	"small_primary": Vector4i(28, 8, 28, 8),
	"small_danger": Vector4i(28, 8, 28, 8),
	"icon": Vector4i(0, 0, 0, 0),
}

static var _tex_cache: Dictionary = {}
static var _sb_cache: Dictionary = {}
static var _theme_cache: Theme = null


# --------------------------------------------------------------------------- assets

static func asset(rel_path: String) -> String:
	return ASSET_ROOT + rel_path


static func tex(rel_path: String) -> Texture2D:
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path]
	var path := ASSET_ROOT + rel_path
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	else:
		push_warning("UiTheme: missing texture " + path)
	_tex_cache[rel_path] = t
	return t


static func clear_caches() -> void:
	_tex_cache.clear()
	_sb_cache.clear()
	_theme_cache = null


static func font_regular() -> Font:
	if ResourceLoader.exists(FONT_REGULAR):
		return load(FONT_REGULAR) as Font
	return ThemeDB.fallback_font


static func font_bold() -> Font:
	if ResourceLoader.exists(FONT_BOLD):
		return load(FONT_BOLD) as Font
	return ThemeDB.fallback_font


# --------------------------------------------------------------------------- styleboxes

static func button_margins(prefix: String) -> Vector4i:
	if BUTTON_MARGINS.has(prefix):
		return BUTTON_MARGINS[prefix]
	if prefix.begins_with("btn_"):
		var bare := prefix.substr(4)
		if BUTTON_MARGINS.has(bare):
			return BUTTON_MARGINS[bare]
	return Vector4i(28, 20, 28, 20)


## Returns a StyleBoxTexture for `<prefix>_<state>.png` (prefix without ".png").
## If `content` is Vector4i.ZERO, the stylebox has zero content margins.
static func button_stylebox(prefix: String, state: String, content: Vector4i = Vector4i.ZERO) -> StyleBoxTexture:
	var key := "%s|%s|%d,%d,%d,%d" % [prefix, state, content.x, content.y, content.z, content.w]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var sb := StyleBoxTexture.new()
	sb.texture = tex("buttons/%s_%s.png" % [prefix, state])
	var m := button_margins(prefix)
	sb.texture_margin_left = float(m.x)
	sb.texture_margin_top = float(m.y)
	sb.texture_margin_right = float(m.z)
	sb.texture_margin_bottom = float(m.w)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	if sb.texture == null:
		# Graceful fallback so a missing asset never crashes the game.
		# Return null directly; do not cache an empty box under a StyleBoxTexture return type.
		return null
	if content != Vector4i.ZERO:
		sb.content_margin_left = float(content.x)
		sb.content_margin_top = float(content.y)
		sb.content_margin_right = float(content.z)
		sb.content_margin_bottom = float(content.w)
	_sb_cache[key] = sb
	return sb


## Builds a StyleBoxTexture from an asset path + nine-patch margins.
static func patch_stylebox(rel_path: String, margins: Vector4i, content: Vector4i = Vector4i.ZERO) -> StyleBoxTexture:
	var key := "patch|%s|%d,%d,%d,%d|%d,%d,%d,%d" % [rel_path, margins.x, margins.y, margins.z, margins.w, content.x, content.y, content.z, content.w]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var sb := StyleBoxTexture.new()
	sb.texture = tex(rel_path)
	sb.texture_margin_left = float(margins.x)
	sb.texture_margin_top = float(margins.y)
	sb.texture_margin_right = float(margins.z)
	sb.texture_margin_bottom = float(margins.w)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	if content != Vector4i.ZERO:
		sb.content_margin_left = float(content.x)
		sb.content_margin_top = float(content.y)
		sb.content_margin_right = float(content.z)
		sb.content_margin_bottom = float(content.w)
	_sb_cache[key] = sb
	return sb


# --------------------------------------------------------------------------- theme

static func load_theme() -> Theme:
	if _theme_cache != null:
		return _theme_cache
	if ResourceLoader.exists(THEME_PATH):
		var loaded := load(THEME_PATH) as Theme
		if loaded != null:
			_theme_cache = loaded
			return loaded
	_theme_cache = build_theme()
	return _theme_cache


static func _apply_button_type(t: Theme, type_name: String, prefix: String, font_colors: Dictionary, content: Vector4i, font_size: int = 16) -> void:
	if type_name != "Button":
		t.set_type_variation(type_name, "Button")
	for state in STATES:
		var sb := button_stylebox(prefix, state, content)
		if sb != null:
			t.set_stylebox(state, type_name, sb)
	t.set_font("font", type_name, font_bold())
	t.set_font_size("font_size", type_name, font_size)
	for key in font_colors.keys():
		t.set_color(key, type_name, font_colors[key])
	t.set_color("font_focus_color", type_name, font_colors.get("font_color", COL_TEXT))
	t.set_constant("outline_size", type_name, 0)
	t.set_constant("h_separation", type_name, 8)


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_regular()
	t.default_font_size = 16

	# --- Button (default = steel) ---
	_apply_button_type(t, "Button", "btn_settings", {
		"font_color": COL_TEXT, "font_hover_color": COL_GOLD_PALE, "font_pressed_color": COL_GOLD,
		"font_disabled_color": COL_MUTED,
	}, Vector4i(32, 10, 32, 10), 16)
	_apply_button_type(t, "PrimaryButton", "btn_primary", {
		"font_color": COL_INK, "font_hover_color": COL_INK_HOVER, "font_pressed_color": COL_INK_PRESSED,
		"font_disabled_color": COL_INK_DISABLED,
	}, Vector4i(40, 12, 40, 12), 18)
	_apply_button_type(t, "DangerButton", "btn_danger", {
		"font_color": COL_TEXT, "font_hover_color": Color("ffe6e0"), "font_pressed_color": COL_GOLD_PALE,
		"font_disabled_color": COL_MUTED,
	}, Vector4i(32, 10, 32, 10), 16)
	_apply_button_type(t, "SecondaryButton", "btn_small_secondary", {
		"font_color": COL_TEXT, "font_hover_color": COL_GOLD_PALE, "font_pressed_color": COL_GOLD,
		"font_disabled_color": COL_MUTED,
	}, Vector4i(28, 8, 28, 8), 16)
	_apply_button_type(t, "ConfirmButton", "btn_small_primary", {
		"font_color": COL_INK, "font_hover_color": COL_INK_HOVER, "font_pressed_color": COL_INK_PRESSED,
		"font_disabled_color": COL_INK_DISABLED,
	}, Vector4i(28, 8, 28, 8), 16)
	_apply_button_type(t, "CancelButton", "btn_small_danger", {
		"font_color": COL_TEXT, "font_hover_color": Color("ffe6e0"), "font_pressed_color": COL_GOLD_PALE,
		"font_disabled_color": COL_MUTED,
	}, Vector4i(28, 8, 28, 8), 16)
	_apply_button_type(t, "IconPlateButton", "btn_icon", {
		"font_color": COL_TEXT, "font_hover_color": COL_GOLD_LIGHT, "font_pressed_color": COL_GOLD,
		"font_disabled_color": COL_MUTED,
	}, Vector4i(0, 0, 0, 0), 14)

	# --- Labels ---
	t.set_font("font", "Label", font_regular())
	t.set_font_size("font_size", "Label", 16)
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)

	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", font_bold())
	t.set_font_size("font_size", "TitleLabel", 24)
	t.set_color("font_color", "TitleLabel", COL_GOLD_LIGHT)
	t.set_color("font_outline_color", "TitleLabel", Color("1a0f04"))
	t.set_constant("outline_size", "TitleLabel", 5)

	t.set_type_variation("HeadingLabel", "Label")
	t.set_font("font", "HeadingLabel", font_bold())
	t.set_font_size("font_size", "HeadingLabel", 18)
	t.set_color("font_color", "HeadingLabel", COL_TEXT)

	t.set_type_variation("CaptionLabel", "Label")
	t.set_font("font", "CaptionLabel", font_regular())
	t.set_font_size("font_size", "CaptionLabel", 12)
	t.set_color("font_color", "CaptionLabel", COL_MUTED)

	t.set_type_variation("AccentLabel", "Label")
	t.set_font("font", "AccentLabel", font_bold())
	t.set_font_size("font_size", "AccentLabel", 14)
	t.set_color("font_color", "AccentLabel", COL_GOLD_LIGHT)

	t.set_type_variation("ValueLabel", "Label")
	t.set_font("font", "ValueLabel", font_bold())
	t.set_font_size("font_size", "ValueLabel", 18)
	t.set_color("font_color", "ValueLabel", COL_GOLD_PALE)
	t.set_color("font_outline_color", "ValueLabel", Color(0.03, 0.04, 0.06, 0.85))
	t.set_constant("outline_size", "ValueLabel", 3)

	# --- Panels ---
	t.set_stylebox("panel", "Panel", patch_stylebox("panels/panel_main.png", Vector4i(40, 40, 40, 40), Vector4i(24, 24, 24, 24)))
	t.set_stylebox("panel", "PanelContainer", patch_stylebox("panels/panel_main.png", Vector4i(40, 40, 40, 40), Vector4i(24, 24, 24, 24)))
	for variation in [
		["CardPanel", "panels/panel_card.png", Vector4i(28, 28, 28, 28)],
		["SmallPanel", "panels/panel_small.png", Vector4i(28, 28, 28, 28)],
		["PopupFrame", "panels/panel_popup.png", Vector4i(48, 58, 48, 58)],
		["DialogFrame", "panels/panel_confirmation.png", Vector4i(40, 52, 40, 52)],
		["TooltipFrame", "panels/panel_tooltip.png", Vector4i(20, 20, 20, 20)],
	]:
		t.set_type_variation(variation[0], "PanelContainer")
		t.set_stylebox("panel", variation[0], patch_stylebox(variation[1], variation[2], Vector4i(20, 20, 20, 20)))
	t.set_type_variation("TooltipPanelFlat", "Panel")
	t.set_stylebox("panel", "TooltipPanelFlat", patch_stylebox("panels/panel_tooltip.png", Vector4i(20, 20, 20, 20), Vector4i(12, 8, 12, 8)))
	# Built-in PopupPanel restyled globally (no type variation - it is a native class).
	t.set_stylebox("panel", "PopupPanel", patch_stylebox("panels/panel_popup.png", Vector4i(48, 58, 48, 58), Vector4i(20, 20, 20, 20)))
	t.set_type_variation("TitleBarPanel", "Panel")
	t.set_stylebox("panel", "TitleBarPanel", patch_stylebox("panels/panel_title.png", Vector4i(32, 18, 32, 18), Vector4i(16, 8, 16, 8)))

	# --- Tooltip (used by Godot's tooltip popup) ---
	t.set_stylebox("panel", "TooltipPanel", patch_stylebox("panels/panel_tooltip.png", Vector4i(20, 20, 20, 20), Vector4i(10, 6, 10, 6)))
	t.set_font("font", "TooltipLabel", font_regular())
	t.set_font_size("font_size", "TooltipLabel", 13)
	t.set_color("font_color", "TooltipLabel", COL_TEXT_SOFT)

	# --- Progress bars ---
	_apply_progress(t, "ProgressBar", "levels/progress_bar_bg.png", "levels/progress_bar_fill.png", Vector4i(10, 4, 10, 4))
	_apply_progress_variation(t, "HealthBar", "hud/health_bar_bg.png", "hud/health_bar_fill.png", Vector4i(10, 4, 10, 4))
	_apply_progress_variation(t, "ArmorBar", "hud/armor_bar_bg.png", "hud/armor_bar_fill.png", Vector4i(10, 4, 10, 4))
	_apply_progress_variation(t, "XpBar", "levels/xp_bar_bg.png", "levels/xp_bar_fill.png", Vector4i(10, 4, 10, 4))
	_apply_progress_variation(t, "MissionProgressBar", "missions/mission_progress_bg.png", "missions/mission_progress_fill.png", Vector4i(10, 4, 10, 4))

	# --- Slider ---
	var slider_sb := patch_stylebox("controls/slider_bg.png", Vector4i(10, 6, 10, 6), Vector4i(0, 0, 0, 0))
	slider_sb.content_margin_top = 0.0
	slider_sb.content_margin_bottom = 0.0
	t.set_stylebox("slider", "HSlider", slider_sb)
	t.set_icon("grabber", "HSlider", tex("controls/slider_grabber.png"))
	t.set_icon("grabber_highlight", "HSlider", tex("controls/slider_grabber_highlight.png"))
	t.set_icon("grabber_disabled", "HSlider", tex("controls/slider_grabber.png"))
	t.set_constant("center_grabber", "HSlider", 0)

	# --- CheckBox / CheckButton ---
	for cb_type in ["CheckBox", "CheckButton"]:
		t.set_font("font", cb_type, font_regular())
		t.set_font_size("font_size", cb_type, 16)
		t.set_color("font_color", cb_type, COL_TEXT)
		t.set_color("font_hover_color", cb_type, COL_GOLD_PALE)
		t.set_color("font_pressed_color", cb_type, COL_GOLD)
		t.set_color("font_focus_color", cb_type, COL_GOLD_PALE)
		t.set_color("font_disabled_color", cb_type, COL_MUTED)
	t.set_icon("checked", "CheckBox", tex("controls/checkbox_checked.png"))
	t.set_icon("unchecked", "CheckBox", tex("controls/checkbox_unchecked.png"))
	t.set_icon("checked_disabled", "CheckBox", tex("controls/checkbox_checked.png"))
	t.set_icon("unchecked_disabled", "CheckBox", tex("controls/checkbox_unchecked.png"))
	t.set_icon("checked", "CheckButton", tex("controls/toggle_on.png"))
	t.set_icon("unchecked", "CheckButton", tex("controls/toggle_off.png"))
	t.set_icon("checked_disabled", "CheckButton", tex("controls/toggle_on.png"))
	t.set_icon("unchecked_disabled", "CheckButton", tex("controls/toggle_off.png"))
	t.set_constant("h_separation", "CheckBox", 10)
	t.set_constant("h_separation", "CheckButton", 10)

	# --- LineEdit / TextEdit (future screens: names, codes, chat) ---
	var le := patch_stylebox("panels/panel_tooltip.png", Vector4i(20, 20, 20, 20), Vector4i(14, 8, 14, 8))
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", button_stylebox("btn_small_secondary", "focus"))
	t.set_stylebox("read_only", "LineEdit", le)
	t.set_font("font", "LineEdit", font_regular())
	t.set_font_size("font_size", "LineEdit", 16)
	t.set_color("font_color", "LineEdit", COL_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", COL_MUTED)
	t.set_color("caret_color", "LineEdit", COL_GOLD_LIGHT)
	t.set_color("selection_color", "LineEdit", Color(0.85, 0.62, 0.22, 0.45))
	return t


static func _apply_progress(t: Theme, type_name: String, bg_path: String, fill_path: String, margins: Vector4i) -> void:
	if type_name != "ProgressBar":
		t.set_type_variation(type_name, "ProgressBar")
	var bg := patch_stylebox(bg_path, margins, Vector4i(0, 0, 0, 0))
	var fill := patch_stylebox(fill_path, margins, Vector4i(0, 0, 0, 0))
	t.set_stylebox("background", type_name, bg)
	t.set_stylebox("fill", type_name, fill)
	t.set_font_size("font_size", type_name, 11)
	t.set_color("font_color", type_name, COL_TEXT)


static func _apply_progress_variation(t: Theme, type_name: String, bg_path: String, fill_path: String, margins: Vector4i) -> void:
	_apply_progress(t, type_name, bg_path, fill_path, margins)
