extends Node
## Local save/progress persistence. Autoload "SaveManager".
## Data: JSON at user:// (schema versioned). Corrupt files fall back to backup or defaults.

signal changed

const SCHEMA_VERSION := 1
const SAVE_PATH := "user://tank_arena_save.json"
const BACKUP_PATH := "user://tank_arena_save.bak.json"
const CORRUPT_PATH := "user://tank_arena_save.corrupt.json"
const MAX_LEVEL := 10

var save_path: String = SAVE_PATH
var backup_path: String = BACKUP_PATH
var corrupt_path: String = CORRUPT_PATH
var data: Dictionary = {}
var last_load_status: String = "default"   # loaded | backup | default | corrupt_reset


func _ready() -> void:
	load_game()


func default_data() -> Dictionary:
	return {
		"version": SCHEMA_VERSION,
		"unlocked_level": 1,
		"completed": {},                      # {"1": {"stars": 3, "best_time": 12.3}}
		"coins": 0,
		"upgrades": {"max_hp": 0, "damage": 0, "reload": 0, "speed": 0, "armor": 0},
		"weapons": {"standard": true, "rapid": false, "heavy": false},
		"selected_weapon": "standard",
		"settings": {
			"music": 0.7,
			"sfx": 0.8,
			"shake": true,
			"touch_controls": "auto",          # auto | always | off
			"language": "ar",
			"aim_mode": "manual",              # manual | assisted
		},
		"stats": {"kills": 0, "shots": 0},
	}


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	return parsed


func _sanitize(raw: Variant) -> Dictionary:
	## Accepts any parsed JSON and returns a valid save dict. Unknown/missing fields get defaults.
	var d := default_data()
	if typeof(raw) != TYPE_DICTIONARY:
		return d
	var r: Dictionary = raw
	if int(r.get("version", 0)) != SCHEMA_VERSION:
		return d
	d["unlocked_level"] = clampi(int(r.get("unlocked_level", 1)), 1, MAX_LEVEL)
	d["coins"] = maxi(0, int(r.get("coins", 0)))
	var comp: Dictionary = {}
	if typeof(r.get("completed")) == TYPE_DICTIONARY:
		for k in r["completed"].keys():
			var lid := int(str(k))
			if lid < 1 or lid > MAX_LEVEL:
				continue
			var entry: Variant = r["completed"][k]
			if typeof(entry) == TYPE_DICTIONARY:
				comp[str(lid)] = {
					"stars": clampi(int(entry.get("stars", 1)), 1, 3),
					"best_time": maxf(0.0, float(entry.get("best_time", 0.0))),
				}
			else:
				comp[str(lid)] = {"stars": 1, "best_time": 0.0}
	d["completed"] = comp
	var up: Dictionary = d["upgrades"]
	if typeof(r.get("upgrades")) == TYPE_DICTIONARY:
		for k in up.keys():
			up[k] = clampi(int(r["upgrades"].get(k, 0)), 0, Catalog.UPGRADE_MAX_LEVEL)
	var wp: Dictionary = d["weapons"]
	if typeof(r.get("weapons")) == TYPE_DICTIONARY:
		wp["standard"] = true
		wp["rapid"] = bool(r["weapons"].get("rapid", false))
		wp["heavy"] = bool(r["weapons"].get("heavy", false))
	var sel := str(r.get("selected_weapon", "standard"))
	if not wp.has(sel) or not bool(wp.get(sel, false)):
		sel = "standard"
	d["selected_weapon"] = sel
	var s: Dictionary = d["settings"]
	if typeof(r.get("settings")) == TYPE_DICTIONARY:
		var rs: Dictionary = r["settings"]
		s["music"] = clampf(float(rs.get("music", 0.7)), 0.0, 1.0)
		s["sfx"] = clampf(float(rs.get("sfx", 0.8)), 0.0, 1.0)
		s["shake"] = bool(rs.get("shake", true))
		var tc := str(rs.get("touch_controls", "auto"))
		s["touch_controls"] = tc if tc in ["auto", "always", "off"] else "auto"
		var lg := str(rs.get("language", "ar"))
		s["language"] = lg if lg in ["ar", "en"] else "ar"
		var am := str(rs.get("aim_mode", "manual"))
		s["aim_mode"] = am if am in ["manual", "assisted"] else "manual"
	var st: Dictionary = d["stats"]
	if typeof(r.get("stats")) == TYPE_DICTIONARY:
		st["kills"] = maxi(0, int(r["stats"].get("kills", 0)))
		st["shots"] = maxi(0, int(r["stats"].get("shots", 0)))
	return d


func load_game() -> void:
	last_load_status = "default"
	if FileAccess.file_exists(save_path):
		var parsed: Variant = _read_json(save_path)
		if typeof(parsed) == TYPE_DICTIONARY and int(parsed.get("version", 0)) == SCHEMA_VERSION:
			data = _sanitize(parsed)
			last_load_status = "loaded"
		else:
			# keep the corrupt file for inspection, then try the backup
			DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(corrupt_path))
			var bak: Variant = _read_json(backup_path)
			if typeof(bak) == TYPE_DICTIONARY and int(bak.get("version", 0)) == SCHEMA_VERSION:
				data = _sanitize(bak)
				last_load_status = "backup"
			else:
				data = default_data()
				last_load_status = "corrupt_reset"
	else:
		data = default_data()
	changed.emit()


func save_game() -> bool:
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(backup_path))
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: cannot write save file")
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true


# --- progress API ---

func reset_progress(keep_settings: bool = true) -> void:
	var old_settings: Dictionary = data.get("settings", {}).duplicate(true)
	data = default_data()
	if keep_settings and not old_settings.is_empty():
		data["settings"] = old_settings
	save_game()
	changed.emit()


func is_level_unlocked(id: int) -> bool:
	return id >= 1 and id <= int(data["unlocked_level"])


func get_coins() -> int:
	return int(data["coins"])


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	data["coins"] = int(data["coins"]) + amount
	save_game()
	changed.emit()


func spend_coins(amount: int) -> bool:
	if amount < 0:
		return false
	if int(data["coins"]) < amount:
		return false
	data["coins"] = int(data["coins"]) - amount
	save_game()
	changed.emit()
	return true


func record_level_result(level_id: int, stars: int, time_sec: float, coins_earned: int, kills: int) -> Dictionary:
	## Saves completion, unlocks the next level and adds coins. Returns a small summary for UI.
	stars = clampi(stars, 1, 3)
	var key := str(level_id)
	var prev: Dictionary = data["completed"].get(key, {})
	var first_clear := prev.is_empty()
	var best_time := float(prev.get("best_time", 0.0))
	var best_stars := int(prev.get("stars", 0))
	if best_time <= 0.0 or time_sec < best_time:
		best_time = time_sec
	var new_unlock := false
	var next_level := level_id + 1
	if next_level <= MAX_LEVEL:
		if not is_level_unlocked(next_level):
			new_unlock = true
		data["unlocked_level"] = maxi(int(data["unlocked_level"]), next_level)
	data["completed"][key] = {"stars": maxi(best_stars, stars), "best_time": best_time}
	var granted := 0
	if first_clear:
		granted = maxi(0, coins_earned)
		data["coins"] = int(data["coins"]) + granted
	data["stats"]["kills"] = int(data["stats"].get("kills", 0)) + maxi(0, kills)
	save_game()
	changed.emit()
	return {
		"level": level_id, "stars": stars, "best_stars": maxi(best_stars, stars),
		"first_clear": first_clear, "coins_granted": granted, "unlocked_next": new_unlock,
		"next_level": next_level if next_level <= MAX_LEVEL else 0,
	}


func get_level_stars(level_id: int) -> int:
	return int(data["completed"].get(str(level_id), {}).get("stars", 0))


func get_upgrade_level(id: String) -> int:
	return int(data["upgrades"].get(id, 0))


func upgrade_cost(id: String) -> int:
	return Catalog.upgrade_cost(id, get_upgrade_level(id))


func buy_upgrade(id: String) -> String:
	## Returns "ok" | "max" | "no_coins" | "unknown"
	if not Catalog.UPGRADES.has(id):
		return "unknown"
	var lvl := get_upgrade_level(id)
	if lvl >= Catalog.UPGRADE_MAX_LEVEL:
		return "max"
	var cost := Catalog.upgrade_cost(id, lvl)
	if cost < 0:
		return "max"
	if not spend_coins(cost):
		return "no_coins"
	data["upgrades"][id] = lvl + 1
	save_game()
	changed.emit()
	return "ok"


func is_weapon_unlocked(id: String) -> bool:
	return bool(data["weapons"].get(id, false))


func buy_weapon(id: String) -> String:
	if not Catalog.WEAPONS.has(id):
		return "unknown"
	if is_weapon_unlocked(id):
		return "owned"
	var price := Catalog.weapon_price(id)
	if not spend_coins(price):
		return "no_coins"
	data["weapons"][id] = true
	data["selected_weapon"] = id
	save_game()
	changed.emit()
	return "ok"


func select_weapon(id: String) -> bool:
	if not is_weapon_unlocked(id):
		return false
	data["selected_weapon"] = id
	save_game()
	changed.emit()
	return true


func get_selected_weapon() -> String:
	var sel := str(data["selected_weapon"])
	if not is_weapon_unlocked(sel):
		sel = "standard"
	return sel


# --- settings ---

func get_setting(key: String, fallback: Variant) -> Variant:
	return data["settings"].get(key, fallback)


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	save_game()
	changed.emit()


# --- aim mode ---

func get_aim_mode() -> String:
	return str(data["settings"].get("aim_mode", "manual"))


func set_aim_mode(mode: String) -> void:
	if mode not in ["manual", "assisted"]:
		return
	data["settings"]["aim_mode"] = mode
	save_game()
	changed.emit()
