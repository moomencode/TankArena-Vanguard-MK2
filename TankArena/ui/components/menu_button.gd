class_name UiMenuButton
extends Button
## Main-menu style button: nine-patch plate from the Premium Military UI kit,
## left icon and an internal Label that follows the active language direction.
## Emits the standard Button `pressed` signal.

@export var variant: String = "settings"
@export var label_text: String = ""
@export var label_key: String = ""
@export var icon_texture: Texture2D
@export var icon_size: Vector2 = Vector2(24, 24)
@export var icon_left: float = 22.0
@export var font_size: int = 17
@export var content_left: float = 56.0
@export var content_right: float = 20.0

var _icon_rect: TextureRect
var _label: Label
var _hovered: bool = false
var _held: bool = false
var _focused: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	text = ""
	clip_contents = false
	_apply_styles()
	_build_children()
	_connect_state()
	_refresh_text()
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)


func _apply_styles() -> void:
	var prefix := "btn_" + variant
	for state in UiTheme.STATES:
		var sb := UiTheme.button_stylebox(prefix, state)
		if sb != null:
			add_theme_stylebox_override(state, sb)
	var pressed_sb := UiTheme.button_stylebox(prefix, "pressed")
	if pressed_sb != null:
		add_theme_stylebox_override("hover_pressed", pressed_sb)
	add_theme_font_override("font", UiTheme.font_bold())
	add_theme_font_size_override("font_size", font_size)


func _build_children() -> void:
	_icon_rect = TextureRect.new()
	_icon_rect.name = "Icon"
	_icon_rect.texture = icon_texture
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_rect.anchor_left = 0.0
	_icon_rect.anchor_right = 0.0
	_icon_rect.anchor_top = 0.5
	_icon_rect.anchor_bottom = 0.5
	_icon_rect.offset_left = icon_left
	_icon_rect.offset_right = icon_left + icon_size.x
	_icon_rect.offset_top = -icon_size.y * 0.5
	_icon_rect.offset_bottom = icon_size.y * 0.5
	add_child(_icon_rect)

	_label = Label.new()
	_label.name = "Label"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.anchor_left = 0.0
	_label.anchor_top = 0.0
	_label.anchor_right = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = content_left
	_label.offset_top = 0.0
	_label.offset_right = -content_right
	_label.offset_bottom = 0.0
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Loc.lang == "ar" else HORIZONTAL_ALIGNMENT_LEFT
	_label.add_theme_font_override("font", UiTheme.font_bold())
	_label.add_theme_font_size_override("font_size", font_size)
	_label.clip_text = true
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	_label.add_theme_constant_override("outline_size", 2 if variant == "play" else 0)
	add_child(_label)


func _connect_state() -> void:
	pressed.connect(_on_pressed)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)


func _refresh_text() -> void:
	if _label == null:
		return
	var txt := label_text
	if txt == "" and label_key != "":
		txt = Loc.t(label_key)
	_label.text = txt
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Loc.lang == "ar" else HORIZONTAL_ALIGNMENT_LEFT
	_update_label_color()


func _update_label_color() -> void:
	if _label == null:
		return
	var col := UiTheme.COL_TEXT
	if variant == "play":
		col = UiTheme.COL_INK_HOVER if (_hovered or _held) else UiTheme.COL_INK
		if disabled:
			col = UiTheme.COL_INK_DISABLED
	else:
		if disabled:
			col = UiTheme.COL_MUTED
		elif _held:
			col = UiTheme.COL_GOLD
		elif _hovered or _focused:
			col = UiTheme.COL_GOLD_PALE
		else:
			col = UiTheme.COL_TEXT
	_label.add_theme_color_override("font_color", col)


func set_label_text(txt: String) -> void:
	label_text = txt
	label_key = ""
	_refresh_text()


func set_icon_texture(t: Texture2D) -> void:
	icon_texture = t
	if _icon_rect != null:
		_icon_rect.texture = t


func _on_language_changed() -> void:
	_refresh_text()


func _on_mouse_entered() -> void:
	_hovered = true
	_update_label_color()


func _on_mouse_exited() -> void:
	_hovered = false
	_held = false
	_update_label_color()


func _on_button_down() -> void:
	_held = true
	_update_label_color()


func _on_button_up() -> void:
	_held = false
	_update_label_color()


func _on_focus_entered() -> void:
	_focused = true
	_update_label_color()


func _on_focus_exited() -> void:
	_focused = false
	_update_label_color()


func _on_pressed() -> void:
	AudioManager.play_sfx("click", 0.7)

