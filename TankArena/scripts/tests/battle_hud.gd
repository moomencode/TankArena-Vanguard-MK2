class_name BattleHud
extends CanvasLayer
## Phase 6 battle HUD: player health bar, remaining enemies, hit messages, damage flash,
## controls hint, camera mode and the end-of-battle banner.

var _hp_fill: ColorRect = null
var _hp_bg: ColorRect = null
var _hp_label: Label = null
var _enemy_label: Label = null
var _stats_label: Label = null
var _msg_label: Label = null
var _cam_label: Label = null
var _auto_label: Label = null
var _flash: ColorRect = null
var _end_bg: ColorRect = null
var _end_title: Label = null
var _end_sub: Label = null
var _messages: Array = []
var _flash_alpha: float = 0.0
const HP_BAR_W := 300.0
const HP_BAR_H := 20.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.name = "HudRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_flash = ColorRect.new()
	_flash.color = Color(0.85, 0.08, 0.05, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- top-left: title + player health
	var title := _make_label("HYBRID BATTLE SIM — 2D MAP + 3D TANKS", 18, Color(1.0, 0.93, 0.74))
	title.position = Vector2(18, 12)
	root.add_child(title)
	var hp_title := _make_label("PLAYER HP", 14, Color(0.92, 0.94, 0.86))
	hp_title.position = Vector2(18, 46)
	root.add_child(hp_title)

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0.05, 0.06, 0.07, 0.82)
	_hp_bg.position = Vector2(18, 68)
	_hp_bg.size = Vector2(HP_BAR_W, HP_BAR_H)
	root.add_child(_hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.35, 0.78, 0.32)
	_hp_fill.position = Vector2(20, 70)
	_hp_fill.size = Vector2(HP_BAR_W - 4.0, HP_BAR_H - 4.0)
	root.add_child(_hp_fill)
	_hp_label = _make_label("300 / 300", 16, Color(1.0, 1.0, 1.0))
	_hp_label.position = Vector2(328, 68)
	root.add_child(_hp_label)

	# --- top-right: enemy counter + stats
	_enemy_label = _make_label("ENEMIES REMAINING: 10 / 10", 18, Color(1.0, 0.82, 0.74))
	_enemy_label.position = Vector2(640, 14)
	_enemy_label.size = Vector2(302, 26)
	_enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_enemy_label)
	_stats_label = _make_label("DESTROYED: 0    KILLS: 0", 14, Color(0.92, 0.94, 0.86))
	_stats_label.position = Vector2(600, 44)
	_stats_label.size = Vector2(342, 22)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_stats_label)

	# --- top-centre event feed
	_msg_label = _make_label("", 16, Color(1.0, 0.9, 0.6))
	_msg_label.position = Vector2(230, 92)
	_msg_label.size = Vector2(500, 70)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_msg_label)

	# --- bottom-left controls
	var hint := _make_label(
		"W/S: Drive    A/D: Turn hull    Mouse: Aim turret    Q/E: Turret manual    R/F: Cannon elevation\n" +
		"LMB / Space: Fire    C: Camera (Follow / Whole map)    Enter: Restart after battle",
		13, Color(0.93, 0.93, 0.88, 0.92))
	hint.position = Vector2(18, 508)
	hint.size = Vector2(720, 40)
	root.add_child(hint)

	_cam_label = _make_label("CAMERA: FOLLOW [C]", 13, Color(0.93, 0.93, 0.88, 0.85))
	_cam_label.position = Vector2(770, 516)
	_cam_label.size = Vector2(172, 20)
	_cam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_cam_label)

	_auto_label = _make_label("", 13, Color(0.7, 0.9, 1.0, 0.9))
	_auto_label.position = Vector2(18, 490)
	_auto_label.size = Vector2(400, 18)
	root.add_child(_auto_label)

	# --- end banner
	_end_bg = ColorRect.new()
	_end_bg.color = Color(0.03, 0.04, 0.05, 0.72)
	_end_bg.position = Vector2(0, 180)
	_end_bg.size = Vector2(960, 170)
	_end_bg.visible = false
	root.add_child(_end_bg)
	_end_title = _make_label("", 42, Color(1.0, 0.92, 0.7))
	_end_title.position = Vector2(0, 194)
	_end_title.size = Vector2(960, 60)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.visible = false
	root.add_child(_end_title)
	_end_sub = _make_label("", 17, Color(0.95, 0.95, 0.9))
	_end_sub.position = Vector2(0, 262)
	_end_sub.size = Vector2(960, 70)
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.visible = false
	root.add_child(_end_sub)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	return l


func set_player_hp(hp: float, max_hp: float) -> void:
	if _hp_fill == null:
		return
	var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_hp_fill.size.x = (HP_BAR_W - 4.0) * ratio
	if ratio > 0.55:
		_hp_fill.color = Color(0.35, 0.78, 0.32)
	elif ratio > 0.25:
		_hp_fill.color = Color(0.92, 0.72, 0.22)
	else:
		_hp_fill.color = Color(0.88, 0.22, 0.16)
	_hp_label.text = "%d / %d" % [int(ceil(hp)), int(max_hp)]


func set_enemies(alive: int, total: int, destroyed: int = 0, kills: int = 0) -> void:
	if _enemy_label != null:
		_enemy_label.text = "ENEMIES REMAINING: %d / %d" % [alive, total]
	if _stats_label != null:
		_stats_label.text = "DESTROYED: %d    KILLS: %d" % [destroyed, kills]


func set_camera_mode(mode: String) -> void:
	if _cam_label != null:
		_cam_label.text = "CAMERA: %s [C]" % mode.to_upper()


func set_auto_mode(is_auto: bool) -> void:
	if _auto_label != null:
		_auto_label.text = "AUTO-PILOT DEMO (QA) — press C for camera" if is_auto else ""


func set_message(text: String) -> void:
	_messages.append({"text": text, "t": 3.2})
	while _messages.size() > 4:
		_messages.pop_front()
	_refresh_messages()


func _refresh_messages() -> void:
	if _msg_label == null:
		return
	var lines: PackedStringArray = []
	for m in _messages:
		lines.append(str(m.get("text", "")))
	_msg_label.text = "\n".join(lines)


func flash_damage() -> void:
	_flash_alpha = 0.38


func show_end(victory: bool, info: Dictionary) -> void:
	if _end_bg == null:
		return
	_end_bg.visible = true
	_end_title.visible = true
	_end_sub.visible = true
	if victory:
		_end_title.text = "VICTORY — ALL ENEMIES DESTROYED"
		_end_title.add_theme_color_override("font_color", Color(0.72, 0.95, 0.6))
	else:
		_end_title.text = "DEFEATED"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	_end_sub.text = "Time: %.1f s   Enemies destroyed: %d / %d   Your kills: %d   Shots: %d\nPress ENTER to restart the battle" % [
		float(info.get("time", 0.0)), int(info.get("destroyed", 0)), int(info.get("total", 10)),
		int(info.get("kills", 0)), int(info.get("shots", 0))]


func hide_end() -> void:
	if _end_bg == null:
		return
	_end_bg.visible = false
	_end_title.visible = false
	_end_sub.visible = false


func _process(delta: float) -> void:
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.4)
		if _flash != null:
			_flash.color = Color(0.85, 0.08, 0.05, _flash_alpha)
	var changed := false
	for m in _messages:
		m["t"] = float(m.get("t", 0.0)) - delta
	while not _messages.is_empty() and float(_messages[0].get("t", 0.0)) <= 0.0:
		_messages.pop_front()
		changed = true
	if changed:
		_refresh_messages()
