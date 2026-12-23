class_name IconButton
extends Button
## Round icon-only button using the `btn_icon_*` state plates.
## Plays the shared click SFX and supports localized tooltips.

@export var icon_texture: Texture2D
@export var icon_size: Vector2 = Vector2(24, 24)
@export var tooltip_key: String = ""
@export var tooltip_text_custom: String = "":
	set(v):
		tooltip_text_custom = v
		if is_inside_tree():
			tooltip_text = v

var _icon_rect: TextureRect


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	text = ""
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(46, 46)
	_apply_styles()
	_build_icon()
	_refresh_tooltip()
	pressed.connect(_on_pressed)
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)


func _apply_styles() -> void:
	var prefix := "btn_icon"
	for state in UiTheme.STATES:
		var sb := UiTheme.button_stylebox(prefix, state)
		if sb != null:
			add_theme_stylebox_override(state, sb)
	var pressed_sb := UiTheme.button_stylebox(prefix, "pressed")
	if pressed_sb != null:
		add_theme_stylebox_override("hover_pressed", pressed_sb)


func _build_icon() -> void:
	_icon_rect = TextureRect.new()
	_icon_rect.name = "Icon"
	_icon_rect.texture = icon_texture
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_rect.anchor_left = 0.5
	_icon_rect.anchor_right = 0.5
	_icon_rect.anchor_top = 0.5
	_icon_rect.anchor_bottom = 0.5
	_icon_rect.offset_left = -icon_size.x * 0.5
	_icon_rect.offset_right = icon_size.x * 0.5
	_icon_rect.offset_top = -icon_size.y * 0.5
	_icon_rect.offset_bottom = icon_size.y * 0.5
	add_child(_icon_rect)


func _refresh_tooltip() -> void:
	if tooltip_text_custom != "":
		tooltip_text = tooltip_text_custom
	elif tooltip_key != "":
		tooltip_text = Loc.t(tooltip_key)


func set_icon_texture(t: Texture2D) -> void:
	icon_texture = t
	if _icon_rect != null:
		_icon_rect.texture = t


func set_tooltip_key(key: String) -> void:
	tooltip_key = key
	_refresh_tooltip()


func _on_language_changed() -> void:
	_refresh_tooltip()


func _on_pressed() -> void:
	AudioManager.play_sfx("click", 0.7)
