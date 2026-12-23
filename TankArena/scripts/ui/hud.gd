extends CanvasLayer
## In-game HUD + mobile touch controls — Premium Military UI restyle (Phase A).
##
## Layout (anchors adapt to 16:9 and 20:9 logical viewports):
##   top-left    compact status card (HP bar, ammo, shield, weapon)
##   top-center  level title + wave / enemies / coins / kill count + objective
##   top-right   pause button (premium icon plate) + gold-framed minimap
##   bottom      toolbar (4 slots), tutorial hint pill + touch legend pill
##               (both auto-hide), left/right virtual sticks, fire + weapon
##
## Input:
##   Touch hints and keyboard/mouse hints are separate translation keys; the
##   HUD resolves LevelRoot's raw hint key for the active input mode, so touch
##   mode never displays WASD / mouse / Q / Esc wording.
##   Sticks only start inside dedicated circular zones around their own bases;
##   tapping HUD panels, empty screen space or the other half never moves the
##   tank. All fingers are tracked independently (multi-touch safe).

signal pause_requested

class VirtualStick:
	var center: Vector2 = Vector2.ZERO
	var radius: float = 64.0
	var value: Vector2 = Vector2.ZERO
	var touch_index: int = -999
	var active: bool = false

	func begin(index: int, pos: Vector2) -> void:
		if active:
			return
		active = true
		touch_index = index
		update_pos(pos)

	func drag(index: int, pos: Vector2) -> void:
		if active and index == touch_index:
			update_pos(pos)

	func end(index: int) -> void:
		if active and index == touch_index:
			active = false
			touch_index = -999
			value = Vector2.ZERO

	func update_pos(pos: Vector2) -> void:
		var v := (pos - center) / radius
		value = v.limit_length(1.0)
		if value.length() < 0.12:
			value = Vector2.ZERO


class Minimap extends Control:
	var level_ref: LevelRoot = null
	var _tick: float = 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.035, 0.06, 0.09, 0.96))
		if level_ref == null or level_ref.cols <= 0 or level_ref.rows <= 0:
			return
		var cw := w / float(level_ref.cols)
		var ch := h / float(level_ref.rows)
		var col_wall := Color(0.36, 0.39, 0.46)
		var col_wall_hi := Color(0.48, 0.52, 0.60)
		var col_water := Color(0.12, 0.40, 0.72)
		var col_water_hi := Color(0.30, 0.62, 0.92)
		var col_bridge := Color(0.76, 0.55, 0.28)
		var col_path := Color(0.42, 0.32, 0.20)
		var col_tree := Color(0.16, 0.50, 0.22)
		var col_rock := Color(0.58, 0.58, 0.62)
		var col_building := Color(0.80, 0.62, 0.38)
		var col_prop := Color(0.86, 0.56, 0.22)
		# pass 1: ground types
		for cy in level_ref.rows:
			for cx in level_ref.cols:
				var c: String = level_ref.cell_char(cx, cy)
				var r := Rect2(cx * cw, cy * ch, cw + 0.35, ch + 0.35)
				match c:
					"#":
						draw_rect(r, col_wall)
						draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1.0), col_wall_hi)
					"W":
						draw_rect(r, col_water)
					"K":
						draw_rect(r, col_bridge)
					"~", "D":
						draw_rect(r, col_path)
					"T":
						draw_rect(Rect2(r.position.x + cw * 0.12, r.position.y + ch * 0.12, cw * 0.76, ch * 0.76), col_tree)
					"R":
						draw_rect(Rect2(r.position.x + cw * 0.18, r.position.y + ch * 0.18, cw * 0.64, ch * 0.64), col_rock)
					"S":
						draw_rect(r, col_building)
					"C", "B":
						draw_rect(Rect2(r.position.x + cw * 0.2, r.position.y + ch * 0.2, cw * 0.6, ch * 0.6), col_prop)
		# water shoreline highlight
		for cy in level_ref.rows:
			for cx in level_ref.cols:
				if level_ref.cell_char(cx, cy) == "W":
					if cx + 1 < level_ref.cols and level_ref.cell_char(cx + 1, cy) != "W" and level_ref.cell_char(cx + 1, cy) != "K":
						draw_line(Vector2((cx + 1) * cw, cy * ch), Vector2((cx + 1) * cw, (cy + 1) * ch), col_water_hi, 1.0)
		var ws := Vector2(float(level_ref.cols) * LevelRoot.CELL, float(level_ref.rows) * LevelRoot.CELL)
		if ws.x <= 0.0 or ws.y <= 0.0:
			return
		# pickups (small cyan diamonds)
		if level_ref.entities != null:
			for n in level_ref.entities.get_children():
				if n is Pickup and is_instance_valid(n):
					var pc: Vector2 = (n as Pickup).global_position / ws * size
					var s: float = 2.2
					draw_colored_polygon(PackedVector2Array([pc + Vector2(0, -s), pc + Vector2(s, 0), pc + Vector2(0, s), pc + Vector2(-s, 0)]), Color(0.40, 0.95, 1.0))
		# enemies: red dots with dark outline, pulsing ring on bosses
		for en in level_ref.alive_enemies:
			if en != null and is_instance_valid(en) and not en.dead:
				var ec: Vector2 = (en as Node2D).global_position / ws * size
				var boss: bool = en.data != null and bool(en.data.is_boss)
				var es: float = 4.6 if boss else 3.0
				draw_rect(Rect2(ec - Vector2(es, es) * 0.5 - Vector2(0.8, 0.8), Vector2(es, es) + Vector2(1.6, 1.6)), Color(0.15, 0.02, 0.02, 0.95))
				draw_rect(Rect2(ec - Vector2(es, es) * 0.5, Vector2(es, es)), Color(0.98, 0.24, 0.18))
				if boss:
					var rr := 5.5 + 1.5 * sin(_tick * 6.0)
					draw_arc(ec, rr, 0.0, TAU, 16, Color(1.0, 0.55, 0.35, 0.9), 1.2)
		# player: green diamond with white outline and aim tick
		if level_ref.player != null and is_instance_valid(level_ref.player):
			var ppos: Vector2 = level_ref.player.global_position / ws * size
			var aim: Vector2 = level_ref.player.aim_dir as Vector2
			var d: float = 4.2
			var pts := PackedVector2Array([ppos + Vector2(0, -d), ppos + Vector2(d, 0), ppos + Vector2(0, d), ppos + Vector2(-d, 0)])
			draw_colored_polygon(pts, Color(0.36, 1.0, 0.45))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1, 1, 1, 0.95), 1.1)
			if aim.length() > 0.1:
				draw_line(ppos, ppos + aim.normalized() * 7.0, Color(1, 1, 1, 0.85), 1.2)
		# subtle frame edge lines
		draw_rect(Rect2(0, 0, w, 1.0), Color(1, 1, 1, 0.06))
		draw_rect(Rect2(0, h - 1.0, w, 1.0), Color(0, 0, 0, 0.35))


const COL_GOLD := Color(1.0, 0.84, 0.38)
const COL_PARTS := ["icon_ammo", "tool_rocket", "tool_wrench", "tool_medkit"]

const PANEL_MARGINS := Vector4i(24, 24, 24, 24)
const SMALL_MARGINS := Vector4i(18, 18, 18, 18)
const TOOLTIP_MARGINS := Vector4i(18, 18, 18, 18)

const HINT_AUTO_HIDE := 4.6
const TOUCH_HINT_AUTO_HIDE := 4.4
const LEFT_BASE_SIZE := 160.0
const KNOB_SIZE := 72.0
const LEFT_ZONE_RADIUS := 92.0
const RIGHT_ZONE_RADIUS := 92.0

var player: PlayerTank = null
var level: LevelRoot = null
var root: Control

# layout panels (kept as fields so tests can verify non-overlap / assets)
var left_panel: Panel
var center_panel: Panel
var minimap_frame: TextureRect
var toolbar_panel: Panel
var hint_pill: Panel
var touch_hint_pill: Panel

var hp_bar: ProgressBar
var hp_label: Label
var shield_bar: ProgressBar
var shield_icon: TextureRect
var weapon_label: Label
var ammo_label: Label
var coin_label: Label
var enemy_label: Label
var wave_label: Label
var objective_label: Label
var title_label: Label
var count_label: Label
var hint_label: Label
var boss_box: Control
var boss_bar: ProgressBar
var boss_name: Label
var pause_btn: Control
var minimap: Minimap
var tool_counts: Array[Label] = []
var left_base: TextureRect
var left_knob: TextureRect
var right_base: TextureRect
var right_knob: TextureRect
var fire_btn: Control
var weapon_btn: Control
var touch_hint: Label
var left_stick := VirtualStick.new()
var right_stick := VirtualStick.new()
var touch_enabled: bool = false
var fire_press_index: int = -999
var _viewport_size: Vector2 = Vector2(960, 540)
var _pulse: float = 0.0
var _map_timer: float = 0.0

var _weapon_press_index: int = -999
var _raw_hint_key: String = ""
var _hint_auto_timer: float = 0.0
var _touch_hint_auto_timer: float = 0.0
var _input_touch_mode: bool = false
var _weapon_ref: WeaponData = null
var _ammo_count: int = 0
var _last_wave_idx: int = 0
var _last_wave_total: int = 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Touch layout is physical (left stick = left, fire = right) regardless of language direction.
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.theme = UiTheme.load_theme()
	add_child(root)
	left_stick.radius = 60.0
	right_stick.radius = 52.0
	_build_top_left()
	_build_top_center()
	_build_top_right()
	_build_boss_bar()
	_build_toolbar()
	_build_touch_controls()
	_build_hint()
	touch_enabled = _should_show_touch()
	_input_touch_mode = touch_enabled
	_set_touch_visible(touch_enabled)
	get_viewport().size_changed.connect(_on_resize)
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	if not SaveManager.changed.is_connected(_on_save_changed):
		SaveManager.changed.connect(_on_save_changed)
	_on_resize()


func bind(p: PlayerTank, l: LevelRoot) -> void:
	player = p
	level = l
	if level != null:
		level.enemies_changed.connect(_on_enemies_changed)
		level.waves_changed.connect(_on_waves_changed)
		level.boss_spawned.connect(_on_boss_spawned)
		level.hint_changed.connect(_on_hint_changed)
		_on_enemies_changed(level.alive_enemies.size(), level.remaining_enemies())
		minimap.level_ref = level
		_refresh_title()
	if player != null:
		player.weapon_changed.connect(_on_weapon_changed)
		player.shield_changed.connect(_on_shield_changed)
		player.health_changed.connect(_on_health_changed)
		_on_health_changed(player.hp, player.max_hp)
		_on_weapon_changed(player.current_weapon(), player.weapon_ammo(player.current_weapon()))
		_on_shield_changed(player.shield_timer > 0.0)


func _touch_setting() -> String:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		return str(sm.get_setting("touch_controls", "auto"))
	return "auto"


func _should_show_touch() -> bool:
	var mode := _touch_setting()
	if mode == "always":
		return true
	if mode == "off":
		return false
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()


func _is_touch_hints() -> bool:
	return touch_enabled or _input_touch_mode


func _on_resize() -> void:
	_viewport_size = get_viewport().get_visible_rect().size
	_update_stick_centers()
	_update_knob_positions()


func _update_stick_centers() -> void:
	# Left base at (8, h-168) size 160 -> centre (88, h-88).
	# Right base at (w-294, h-172) size 160 -> centre (w-214, h-92).
	left_stick.center = Vector2(88.0, _viewport_size.y - 88.0)
	right_stick.center = Vector2(_viewport_size.x - 214.0, _viewport_size.y - 92.0)


func _update_knob_positions() -> void:
	if left_knob != null:
		left_knob.position = left_stick.center - left_knob.size * 0.5 + left_stick.value * left_stick.radius
	if right_knob != null:
		right_knob.position = right_stick.center - right_knob.size * 0.5 + right_stick.value * right_stick.radius


# ------------------------------------------------------------------ building helpers

func _place(c: Control, ax: float, ay: float, left: float, top: float, right: float, bottom: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = left
	c.offset_top = top
	c.offset_right = right
	c.offset_bottom = bottom


func _card(ax: float, ay: float, left: float, top: float, right: float, bottom: float, tex_rel: String, margins: Vector4i) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiTheme.patch_stylebox(tex_rel, margins, Vector4i.ZERO))
	_place(p, ax, ay, left, top, right, bottom)
	root.add_child(p)
	return p


func _put(parent: Control, c: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(c)
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)


func _icon(key: String, size: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = AssetRegistry.tex(key)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size = Vector2(size, size)
	return tr


func _tex_icon(rel_path: String, size: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiTheme.tex(rel_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size = Vector2(size, size)
	return tr


func _label(text: String, fs: int, col: Color, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.font_bold() if bold else UiTheme.font_regular())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.80))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _tex_bar(bg_rel: String, fill_rel: String, h: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 100.0
	b.value = 100.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", UiTheme.patch_stylebox(bg_rel, Vector4i(10, 4, 10, 4), Vector4i.ZERO))
	b.add_theme_stylebox_override("fill", UiTheme.patch_stylebox(fill_rel, Vector4i(10, 4, 10, 4), Vector4i.ZERO))
	b.custom_minimum_size = Vector2(10, h)
	return b


func _build_top_left() -> void:
	left_panel = _card(0.0, 0.0, 10, 10, 242, 76, "panels/panel_card.png", PANEL_MARGINS)
	left_panel.name = "TopLeftPanel"
	_put(left_panel, _tex_icon("icons/icon_hp.png", 22.0), 12, 8, 22, 22)
	hp_bar = _tex_bar("hud/health_bar_bg.png", "hud/health_bar_fill.png", 16.0)
	_put(left_panel, hp_bar, 38, 12, 116, 16)
	hp_label = _label("100/100", 14, Color(1.0, 0.95, 0.92), true, HORIZONTAL_ALIGNMENT_RIGHT, 2)
	_put(left_panel, hp_label, 158, 7, 62, 24)
	# second row: ammo, shield, weapon name
	_put(left_panel, _tex_icon("icons/icon_ammo.png", 18.0), 12, 39, 18, 18)
	ammo_label = _label("∞", 14, UiTheme.COL_GOLD_PALE, true)
	_put(left_panel, ammo_label, 31, 36, 32, 24)
	shield_icon = _tex_icon("icons/icon_shield.png", 18.0)
	_put(left_panel, shield_icon, 65, 39, 18, 18)
	shield_bar = _tex_bar("hud/armor_bar_bg.png", "hud/armor_bar_fill.png", 10.0)
	_put(left_panel, shield_bar, 85, 42, 42, 10)
	weapon_label = _label("", 12, Color(0.62, 0.90, 1.0), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_put(left_panel, weapon_label, 130, 36, 90, 24)


func _build_top_center() -> void:
	center_panel = _card(0.5, 0.0, -210, 8, 210, 80, "panels/panel_card.png", PANEL_MARGINS)
	center_panel.name = "TopCenterPanel"
	title_label = _label("", 17, UiTheme.COL_GOLD_PALE, true, HORIZONTAL_ALIGNMENT_CENTER, 3)
	_put(center_panel, title_label, 12, 4, 396, 25)
	wave_label = _label("", 13, Color(0.62, 0.88, 1.0), true)
	_put(center_panel, wave_label, 14, 30, 88, 21)
	enemy_label = _label("", 13, UiTheme.COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_put(center_panel, enemy_label, 102, 30, 126, 21)
	_put(center_panel, _tex_icon("icons/icon_coin.png", 16.0), 236, 32, 16, 16)
	coin_label = _label("0", 13, UiTheme.COL_GOLD_LIGHT, true)
	_put(center_panel, coin_label, 255, 30, 44, 21)
	count_label = _label("0/0", 14, Color(1.0, 0.72, 0.55), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_put(center_panel, count_label, 302, 29, 104, 22)
	objective_label = _label("", 11, UiTheme.COL_TEXT_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	_put(center_panel, objective_label, 12, 51, 396, 18)


func _build_top_right() -> void:
	# Pause button: premium icon plate + legend icon (always visible).
	var pb := Panel.new()
	pb.name = "PauseButton"
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_theme_stylebox_override("panel", UiTheme.button_stylebox("btn_icon", "normal"))
	_place(pb, 1.0, 0.0, -58, 10, -12, 56)
	pause_btn = pb
	root.add_child(pb)
	_put(pb, _icon("icon_pause", 22.0), 12, 12, 22, 22)

	# Gold-framed minimap under the pause button.
	minimap_frame = TextureRect.new()
	minimap_frame.name = "MinimapFrame"
	minimap_frame.texture = UiTheme.tex("hud/minimap_frame.png")
	minimap_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_frame.stretch_mode = TextureRect.STRETCH_SCALE
	minimap_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	minimap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(minimap_frame, 1.0, 0.0, -170, 64, -10, 224)
	root.add_child(minimap_frame)
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(minimap_frame, minimap, 22, 30, 116, 104)


func _build_boss_bar() -> void:
	boss_box = VBoxContainer.new()
	boss_box.name = "BossBox"
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(boss_box, 0.5, 0.0, -200, 88, 200, 132)
	boss_box.add_theme_constant_override("separation", 2)
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = _label("", 15, Color(1.0, 0.58, 0.50), true, HORIZONTAL_ALIGNMENT_CENTER, 3)
	boss_name.custom_minimum_size = Vector2(400, 20)
	boss_box.add_child(boss_name)
	boss_bar = _tex_bar("hud/health_bar_bg.png", "hud/health_bar_fill.png", 16.0)
	boss_bar.custom_minimum_size = Vector2(400, 16)
	boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_box.add_child(boss_bar)


func _build_toolbar() -> void:
	toolbar_panel = _card(0.5, 1.0, -116, -58, 116, -10, "panels/panel_small.png", SMALL_MARGINS)
	toolbar_panel.name = "Toolbar"
	tool_counts.clear()
	for i in 4:
		var slot := Panel.new()
		slot.name = "ToolSlot%d" % (i + 1)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", UiKit.make_stylebox(Color(0.04, 0.075, 0.12, 0.92), Color(0.44, 0.56, 0.70, 0.55), 9, 1, 0))
		_put(toolbar_panel, slot, 15 + i * 51, 3, 46, 42)
		_put(slot, _icon(COL_PARTS[i], 22.0), 12, 2, 22, 22)
		var cl := _label("", 11, UiTheme.COL_GOLD_LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
		_put(slot, cl, 2, 24, 42, 16)
		tool_counts.append(cl)


func _build_touch_controls() -> void:
	# Left virtual stick (move) — 160 base / 72 knob, centre (88, h-88).
	left_base = _icon("joystick_base", LEFT_BASE_SIZE)
	left_base.name = "LeftStickBase"
	_place(left_base, 0.0, 1.0, 8, -168, 168, -8)
	left_base.modulate = Color(1.0, 0.94, 0.82, 0.62)
	root.add_child(left_base)
	left_knob = _icon("joystick_knob", KNOB_SIZE)
	left_knob.name = "LeftStickKnob"
	left_knob.modulate = Color(1, 1, 1, 0.92)
	root.add_child(left_knob)

	# Right virtual stick (aim + auto-fire) — centre (w-214, h-92).
	right_base = _icon("joystick_base", LEFT_BASE_SIZE)
	right_base.name = "RightStickBase"
	_place(right_base, 1.0, 1.0, -294, -172, -134, -12)
	right_base.modulate = Color(1.0, 0.94, 0.82, 0.50)
	root.add_child(right_base)
	right_knob = _icon("joystick_knob", KNOB_SIZE)
	right_knob.name = "RightStickKnob"
	right_knob.modulate = Color(1, 1, 1, 0.78)
	root.add_child(right_knob)

	# Primary fire button (P1 texture: red circle + white crosshair icon).
	var fb := _icon("btn_fire", 112.0)
	fb.name = "FireButton"
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(fb, 1.0, 1.0, -124, -130, -12, -18)
	fire_btn = fb
	root.add_child(fb)
	var ch := _icon("crosshair", 52.0)
	ch.name = "Crosshair"
	_put(fb, ch, 30, 30, 52, 52)

	# Weapon switch button above the fire button.
	var wb := Panel.new()
	wb.name = "WeaponButton"
	wb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb.add_theme_stylebox_override("panel", UiTheme.button_stylebox("btn_icon", "normal"))
	_place(wb, 1.0, 1.0, -98, -212, -34, -148)
	weapon_btn = wb
	root.add_child(wb)
	var wi := _icon("btn_weapon", 46.0)
	wi.name = "WeaponIcon"
	_put(wb, wi, 9, 9, 46, 46)


func _build_hint() -> void:
	# Tutorial / gameplay hint pill, bottom centre just above the toolbar.
	hint_pill = Panel.new()
	hint_pill.name = "HintPill"
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_pill.add_theme_stylebox_override("panel", UiTheme.patch_stylebox("panels/panel_tooltip.png", TOOLTIP_MARGINS, Vector4i(12, 2, 12, 2)))
	_place(hint_pill, 0.5, 1.0, -180, -128, 180, -94)
	hint_pill.visible = false
	root.add_child(hint_pill)
	hint_label = _label("", 15, Color(1.0, 0.94, 0.78), true, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_put(hint_pill, hint_label, 12, 4, 336, 26)

	# Short touch legend pill (auto-hides; never mentions keyboard keys or Esc).
	touch_hint_pill = Panel.new()
	touch_hint_pill.name = "TouchHintPill"
	touch_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_hint_pill.add_theme_stylebox_override("panel", UiTheme.patch_stylebox("panels/panel_tooltip.png", TOOLTIP_MARGINS, Vector4i(12, 2, 12, 2)))
	_place(touch_hint_pill, 0.5, 1.0, -175, -90, 175, -64)
	touch_hint_pill.visible = false
	root.add_child(touch_hint_pill)
	touch_hint = _label("", 12, Color(0.84, 0.90, 0.96), true, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_put(touch_hint_pill, touch_hint, 12, 2, 326, 24)


# ------------------------------------------------------------------ touch controls visibility

func _set_touch_visible(v: bool) -> void:
	for c in [left_base, left_knob, right_base, right_knob, fire_btn, weapon_btn]:
		if c != null:
			c.visible = v
	if not v:
		left_stick.end(left_stick.touch_index)
		right_stick.end(right_stick.touch_index)
		fire_press_index = -999
		_weapon_press_index = -999
		_reset_weapon_visual()
		if player != null:
			player.touch_move = Vector2.ZERO
			player.touch_aim = Vector2.ZERO
			player.touch_firing = false
		_hide_touch_hint()
	else:
		_update_knob_positions()
		_show_touch_hint(Loc.t("hint_touch_controls"))


func _reset_weapon_visual() -> void:
	if weapon_btn != null and weapon_btn is Panel:
		(weapon_btn as Panel).add_theme_stylebox_override("panel", UiTheme.button_stylebox("btn_icon", "normal"))


func _show_touch_hint(text: String, seconds: float = TOUCH_HINT_AUTO_HIDE) -> void:
	if touch_hint == null or touch_hint_pill == null:
		return
	# Only one hint pill at a time: hide tutorial hint when touch legend shows.
	_hide_hint()
	touch_hint.text = text
	touch_hint_pill.visible = text != ""
	_touch_hint_auto_timer = seconds if text != "" else 0.0


func _hide_touch_hint() -> void:
	_touch_hint_auto_timer = 0.0
	if touch_hint != null:
		touch_hint.text = ""
	if touch_hint_pill != null:
		touch_hint_pill.visible = false


# ------------------------------------------------------------------ hint resolution

func _resolve_hint(raw: String) -> String:
	if not Loc.has_key(raw):
		return raw
	if _is_touch_hints() and Loc.has_key(raw + "_touch"):
		return Loc.t(raw + "_touch")
	return Loc.t(raw)


func _refresh_hint_label() -> void:
	if _raw_hint_key == "" or hint_label == null:
		return
	var txt := _resolve_hint(_raw_hint_key)
	hint_label.text = txt
	if hint_pill != null:
		hint_pill.visible = txt != ""


func _hide_hint() -> void:
	_raw_hint_key = ""
	_hint_auto_timer = 0.0
	if hint_label != null:
		hint_label.text = ""
	if hint_pill != null:
		hint_pill.visible = false


func _on_hint_changed(text: String) -> void:
	_raw_hint_key = text
	if text == "":
		_hide_hint()
		return
	# Only one hint pill at a time: hide touch legend when tutorial hint shows.
	_hide_touch_hint()
	_refresh_hint_label()
	_hint_auto_timer = HINT_AUTO_HIDE


# ------------------------------------------------------------------ data bindings

func _refresh_title() -> void:
	if level == null or title_label == null:
		return
	var nm := ""
	if Loc.lang == "ar":
		nm = str(level.def.get("name_ar", ""))
	else:
		nm = str(level.def.get("name_en", ""))
	if nm == "":
		nm = str(level.def.get("name_en", ""))
	var lid := int(level.def.get("id", 1))
	if Loc.lang == "ar":
		title_label.text = "%s  •  %s %d" % [nm, Loc.t("level"), lid]
	else:
		title_label.text = "%s %d  •  %s" % [Loc.t("level"), lid, nm]


func _refresh_weapon_text() -> void:
	if weapon_label == null:
		return
	if _weapon_ref == null:
		weapon_label.text = ""
		ammo_label.text = ""
		return
	weapon_label.text = _weapon_ref.display_name()
	ammo_label.text = ("∞" if _ammo_count < 0 else str(_ammo_count))
	if tool_counts.size() > 0:
		tool_counts[0].text = ammo_label.text


func _on_health_changed(current: float, maximum: float) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current
	hp_label.text = "%d/%d" % [int(ceil(current)), int(maximum)]


func _on_shield_changed(active: bool) -> void:
	shield_bar.visible = active
	shield_icon.visible = true
	shield_icon.modulate = Color(1, 1, 1, 1.0 if active else 0.35)


func _on_weapon_changed(weapon: WeaponData, ammo_count: int) -> void:
	_weapon_ref = weapon
	_ammo_count = ammo_count
	_refresh_weapon_text()


func _on_enemies_changed(_alive: int, remaining: int) -> void:
	if enemy_label == null:
		return
	enemy_label.text = "%s %d" % [Loc.t("enemies"), remaining]
	var boss_lvl := level != null and level.is_boss_level()
	objective_label.text = "%s: %s" % [Loc.t("objective"), Loc.t("objective_boss") if boss_lvl else Loc.t("objective_clear")]
	if level != null and count_label != null:
		count_label.text = "%d/%d" % [level.killed, level.total_enemies]


func _on_waves_changed(wave_idx: int, total: int) -> void:
	_last_wave_idx = wave_idx
	_last_wave_total = total
	if wave_label != null:
		wave_label.text = "%s %d/%d" % [Loc.t("wave"), wave_idx, total]


func _on_boss_spawned(b: EnemyTank) -> void:
	boss_box.visible = true
	boss_name.text = b.data.display_name() if b.data != null else ""
	boss_bar.max_value = b.max_hp
	boss_bar.value = b.hp
	b.health_changed.connect(func(cur: float, mx: float) -> void:
		boss_bar.max_value = mx
		boss_bar.value = cur
	)
	b.died.connect(func(_t: TankBase) -> void:
		boss_box.visible = false
	)


func _on_save_changed() -> void:
	# Keep touch controls in sync when the player changes the touch setting
	# (e.g. from the settings overlay opened above Pause).
	var want := _should_show_touch()
	if want == touch_enabled:
		return
	touch_enabled = want
	if want:
		_input_touch_mode = true
	_set_touch_visible(want)


func _on_language_changed() -> void:
	_refresh_title()
	if _last_wave_total > 0 and wave_label != null:
		wave_label.text = "%s %d/%d" % [Loc.t("wave"), _last_wave_idx, _last_wave_total]
	if level != null and enemy_label != null:
		_on_enemies_changed(level.alive_enemies.size(), level.remaining_enemies())
	_refresh_weapon_text()
	if hint_pill != null and hint_pill.visible and _raw_hint_key != "":
		_refresh_hint_label()
	if touch_hint_pill != null and touch_hint_pill.visible and _touch_hint_auto_timer > 0.0:
		touch_hint.text = Loc.t("hint_touch_controls")


# ------------------------------------------------------------------ update loop

func _process(delta: float) -> void:
	_pulse += delta
	# Auto-hide hints (timers pause with the game tree so a pause does not eat them).
	if not get_tree().paused:
		if _hint_auto_timer > 0.0:
			_hint_auto_timer -= delta
			if _hint_auto_timer <= 0.0:
				_hide_hint()
		if _touch_hint_auto_timer > 0.0:
			_touch_hint_auto_timer -= delta
			if _touch_hint_auto_timer <= 0.0:
				_hide_touch_hint()
	_map_timer += delta
	if _map_timer >= 0.15:
		_map_timer = 0.0
		if minimap != null:
			minimap._tick = Time.get_ticks_msec() / 1000.0
			minimap.queue_redraw()
	if player == null or not is_instance_valid(player):
		return
	coin_label.text = str(player.level_coins)
	shield_bar.value = clampf(player.shield_timer / float(Catalog.PICKUP_VALUES["shield_time"]), 0.0, 1.0) * 100.0
	if player.boost_timer > 0.0:
		weapon_label.modulate = Color(1.0, 0.95, 0.5)
	else:
		weapon_label.modulate = Color.WHITE
	if level != null and is_instance_valid(level):
		count_label.text = "%d/%d" % [level.killed, level.total_enemies]
	if tool_counts.size() == 4:
		tool_counts[0].text = ammo_label.text
		tool_counts[1].text = str(int(ceil(player.shield_timer))) if player.shield_timer > 0.0 else "-"
		tool_counts[2].text = str(int(ceil(player.boost_timer))) if player.boost_timer > 0.0 else "-"
		tool_counts[3].text = str(player.level_coins)
	if touch_enabled:
		player.touch_move = left_stick.value
		player.touch_aim = right_stick.value
		player.touch_firing = (fire_press_index != -999) or right_stick.value.length() > 0.5
		if left_stick.active or right_stick.active or fire_press_index != -999:
			player.using_touch = true
		_update_knob_positions()
		left_knob.modulate = Color(1, 1, 1, 0.98) if left_stick.active else Color(1, 1, 1, 0.92)
		right_knob.modulate = Color(1, 1, 1, 0.92) if right_stick.active else Color(1, 1, 1, 0.78)
	else:
		_update_knob_positions()


# ------------------------------------------------------------------ touch / mouse input

func _in_rect(r: Rect2, p: Vector2) -> bool:
	return r.has_point(p)


func _fire_rect() -> Rect2:
	return Rect2(fire_btn.position, fire_btn.size).grow(8.0)


func _weapon_rect() -> Rect2:
	return Rect2(weapon_btn.position, weapon_btn.size).grow(6.0)


func _pause_rect() -> Rect2:
	return Rect2(pause_btn.position, pause_btn.size).grow(6.0)


func _in_left_zone(pos: Vector2) -> bool:
	return pos.distance_to(left_stick.center) <= LEFT_ZONE_RADIUS


func _in_right_zone(pos: Vector2) -> bool:
	return pos.distance_to(right_stick.center) <= RIGHT_ZONE_RADIUS


func _is_touch_event(event: InputEvent) -> bool:
	return event is InputEventScreenTouch or event is InputEventScreenDrag


func _set_input_mode(is_touch: bool) -> void:
	if _input_touch_mode == is_touch:
		if is_touch and not touch_enabled and _touch_setting() != "off":
			touch_enabled = true
			_set_touch_visible(true)
		return
	_input_touch_mode = is_touch
	if is_touch:
		if not touch_enabled and _touch_setting() != "off":
			touch_enabled = true
			_set_touch_visible(true)
	elif touch_enabled and _touch_setting() == "auto":
		touch_enabled = false
		_set_touch_visible(false)
	if hint_pill != null and hint_pill.visible and _raw_hint_key != "":
		_refresh_hint_label()


func _input(event: InputEvent) -> void:
	if player == null or not is_instance_valid(player):
		return
	if get_tree().paused:
		return
	# Touch events (all fingers).
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_set_input_mode(true)
		_handle_press(st.index, st.position, st.pressed, true)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_set_input_mode(true)
		_handle_drag(sd.index, sd.position, true)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			_set_input_mode(false)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return  # mouse event synthesised from a touch; the ScreenTouch already handled it
		_set_input_mode(false)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _in_rect(_pause_rect(), mb.position):
				pause_requested.emit()
				return
			if not touch_enabled and not _should_show_touch():
				return
			_handle_press(-100, mb.position, mb.pressed, false)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_set_input_mode(false)
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT and touch_enabled:
			_handle_drag(-100, mm.position, false)


func _handle_press(index: int, pos: Vector2, pressed: bool, is_touch: bool) -> void:
	if pressed:
		if not touch_enabled:
			if is_touch and _should_show_touch():
				touch_enabled = true
				_set_touch_visible(true)
			else:
				return
		# Buttons first (strict rects).
		if _in_rect(_fire_rect(), pos):
			if fire_press_index == -999:
				fire_press_index = index
			player.using_touch = true
			if fire_btn != null:
				fire_btn.modulate = Color(1.3, 1.12, 1.08)
			return
		if _in_rect(_weapon_rect(), pos):
			player.using_touch = true
			_weapon_press_index = index
			if weapon_btn != null and weapon_btn is Panel:
				(weapon_btn as Panel).add_theme_stylebox_override("panel", UiTheme.button_stylebox("btn_icon", "pressed"))
			player.toggle_weapon()
			return
		if _in_rect(_pause_rect(), pos):
			pause_requested.emit()
			return
		# Dedicated circular zones only: HUD panels, empty space and the other
		# half of the screen never start a stick or move the player.
		if _in_left_zone(pos):
			left_stick.begin(index, pos)
		elif _in_right_zone(pos):
			right_stick.begin(index, pos)
		if left_stick.active or right_stick.active:
			player.using_touch = true
	else:
		if index == fire_press_index:
			fire_press_index = -999
			if fire_btn != null:
				fire_btn.modulate = Color.WHITE
		if index == _weapon_press_index:
			_weapon_press_index = -999
			_reset_weapon_visual()
		left_stick.end(index)
		right_stick.end(index)


func _handle_drag(index: int, pos: Vector2, _is_touch: bool) -> void:
	if not touch_enabled:
		return
	left_stick.drag(index, pos)
	right_stick.drag(index, pos)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		# Never leave a stick, fire press or weapon press stuck when the app loses focus.
		left_stick.end(left_stick.touch_index)
		right_stick.end(right_stick.touch_index)
		fire_press_index = -999
		_weapon_press_index = -999
		if fire_btn != null:
			fire_btn.modulate = Color.WHITE
		_reset_weapon_visual()
		if player != null and is_instance_valid(player):
			player.touch_move = Vector2.ZERO
			player.touch_aim = Vector2.ZERO
			player.touch_firing = false
