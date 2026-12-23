extends Control
## Upgrade shop + weapon loadout.

signal back_pressed

var _coins_label: Label
var _upgrade_box: VBoxContainer
var _weapon_box: VBoxContainer
var _status: Label


func _ready() -> void:
	UiKit.full_rect(self)
	UiKit.apply_rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UiKit.screen_dimmer(0.9))

	var title := UiKit.label(Loc.t("upgrade_shop"), 34, UiKit.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 10
	title.offset_bottom = 58
	add_child(title)

	var coin_row := HBoxContainer.new()
	coin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_row.anchor_left = 0.5
	coin_row.anchor_right = 0.5
	coin_row.offset_left = -80
	coin_row.offset_right = 80
	coin_row.offset_top = 58
	coin_row.offset_bottom = 88
	add_child(coin_row)
	var icon := TextureRect.new()
	icon.texture = AssetRegistry.tex("icon_coin")
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_row.add_child(icon)
	_coins_label = UiKit.label("", 22, UiKit.COL_ACCENT, true)
	coin_row.add_child(_coins_label)

	# Left: upgrades
	var up_panel := PanelContainer.new()
	up_panel.anchor_left = 0.0
	up_panel.anchor_right = 0.5
	up_panel.anchor_top = 0.0
	up_panel.anchor_bottom = 1.0
	up_panel.offset_left = 16
	up_panel.offset_right = -8
	up_panel.offset_top = 96
	up_panel.offset_bottom = -76
	add_child(up_panel)
	_upgrade_box = VBoxContainer.new()
	_upgrade_box.add_theme_constant_override("separation", 8)
	up_panel.add_child(_upgrade_box)

	# Right: weapons
	var wp_panel := PanelContainer.new()
	wp_panel.anchor_left = 0.5
	wp_panel.anchor_right = 1.0
	wp_panel.anchor_top = 0.0
	wp_panel.anchor_bottom = 1.0
	wp_panel.offset_left = 8
	wp_panel.offset_right = -16
	wp_panel.offset_top = 96
	wp_panel.offset_bottom = -76
	add_child(wp_panel)
	_weapon_box = VBoxContainer.new()
	_weapon_box.add_theme_constant_override("separation", 12)
	wp_panel.add_child(_weapon_box)

	_status = UiKit.label("", 18, UiKit.COL_GOOD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_status.anchor_left = 0.0
	_status.anchor_right = 1.0
	_status.anchor_top = 1.0
	_status.offset_top = -70
	_status.offset_bottom = -42
	add_child(_status)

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
	_refresh()


func _upgrade_text(id: String, lvl: int) -> String:
	var d: Dictionary = Catalog.UPGRADES[id]
	var nm := str(d["name_ar"]) if Loc.lang == "ar" else str(d["name_en"])
	var unit := str(d["unit_ar"]) if Loc.lang == "ar" else str(d["unit_en"])
	return "%s  (%d/%d)  %s" % [nm, lvl, Catalog.UPGRADE_MAX_LEVEL, unit]


func _refresh() -> void:
	_coins_label.text = str(SaveManager.get_coins())
	for c in _upgrade_box.get_children():
		c.queue_free()
	for c in _weapon_box.get_children():
		c.queue_free()

	for id in Catalog.UPGRADE_IDS:
		var lvl := SaveManager.get_upgrade_level(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := UiKit.label(_upgrade_text(id, lvl), 17, UiKit.COL_TEXT, true)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if lvl >= Catalog.UPGRADE_MAX_LEVEL:
			row.add_child(UiKit.label(Loc.t("max_level"), 17, UiKit.COL_GOOD, true))
		else:
			var cost := Catalog.upgrade_cost(id, lvl)
			var can := SaveManager.get_coins() >= cost
			var b := UiKit.button("%s (%d)" % [Loc.t("buy"), cost], func() -> void: _on_buy_upgrade(id), Vector2(150, 40), 16)
			b.disabled = not can
			row.add_child(b)
		_upgrade_box.add_child(row)

	_weapon_box.add_child(UiKit.label(Loc.t("weapons"), 22, UiKit.COL_ACCENT, true))
	for id in Catalog.WEAPON_ORDER:
		var w := Catalog.make_weapon(id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiKit.make_stylebox(UiKit.COL_PANEL_LIGHT, Color(0.3, 0.36, 0.46), 8, 2, 8))
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		card.add_child(row2)
		var dmg_txt := "%s\n%d %s | %.1f/s | %s" % [
			w.display_name(), int(round(w.damage)), Loc.t("objective").to_lower(),
			w.fire_rate, ("∞" if w.ammo_max <= 0 else str(w.ammo_max)),
		]
		var l := UiKit.label("%s\n%s" % [w.display_name(), _weapon_stats(id)], 15, UiKit.COL_TEXT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(l)
		if not SaveManager.is_weapon_unlocked(id):
			var cost := w.price
			var can_buy := SaveManager.get_coins() >= cost
			var b := UiKit.button("%s (%d)" % [Loc.t("buy"), cost], func() -> void: _on_buy_weapon(id), Vector2(150, 42), 16)
			b.disabled = not can_buy
			row2.add_child(b)
		elif SaveManager.get_selected_weapon() == id:
			row2.add_child(UiKit.label(Loc.t("equipped"), 17, UiKit.COL_GOOD, true))
		else:
			var b2 := UiKit.button(Loc.t("equip"), func() -> void: _on_select_weapon(id), Vector2(120, 42), 16)
			row2.add_child(b2)
		_weapon_box.add_child(card)


func _weapon_stats(id: String) -> String:
	var d: Dictionary = Catalog.WEAPONS[id]
	var dmg_word := "ضرر" if Loc.lang == "ar" else "DMG"
	var rof_word := "سرعة" if Loc.lang == "ar" else "ROF"
	return "%s %d  |  %s %.1f/s  |  %s" % [dmg_word, int(round(float(d["damage"]))), rof_word, float(d["fire_rate"]), ("ذخيرة ∞" if Loc.lang == "ar" else "ammo ∞") if int(d["ammo_max"]) <= 0 else (("ذخيرة %d" if Loc.lang == "ar" else "ammo %d") % int(d["ammo_max"]))]


func _on_buy_upgrade(id: String) -> void:
	var res := SaveManager.buy_upgrade(id)
	_status.text = _result_text(res)
	_refresh()


func _on_buy_weapon(id: String) -> void:
	var res := SaveManager.buy_weapon(id)
	_status.text = _result_text(res)
	_refresh()


func _on_select_weapon(id: String) -> void:
	SaveManager.select_weapon(id)
	_status.text = Loc.t("equipped")
	_refresh()


func _result_text(res: String) -> String:
	match res:
		"ok", "owned":
			return Loc.t("bought")
		"no_coins":
			return Loc.t("not_enough")
		"max":
			return Loc.t("max_level")
		_:
			return ""
