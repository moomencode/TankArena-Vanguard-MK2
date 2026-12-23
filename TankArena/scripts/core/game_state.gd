extends Node
## Global game state + input map setup. Autoload "GameState".

signal request_screen(screen_name: String, payload: Dictionary)

const MAX_LEVEL := 10

const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 3
const L_DESTRUCTIBLE := 4
const L_PLAYER_SHOT := 5
const L_ENEMY_SHOT := 6
const L_PICKUP := 7

const MASK_WORLD := 1 << (L_WORLD - 1)
const MASK_PLAYER := 1 << (L_PLAYER - 1)
const MASK_ENEMY := 1 << (L_ENEMY - 1)
const MASK_DESTRUCTIBLE := 1 << (L_DESTRUCTIBLE - 1)
const MASK_PLAYER_SHOT := 1 << (L_PLAYER_SHOT - 1)
const MASK_ENEMY_SHOT := 1 << (L_ENEMY_SHOT - 1)
const MASK_PICKUP := 1 << (L_PICKUP - 1)

var current_level_id: int = 1
var current_level: Dictionary = {}
var in_level: bool = false
var is_paused: bool = false
var last_result: Dictionary = {}
var is_test_mode: bool = false


func _enter_tree() -> void:
	_setup_input_map()


func _add_key_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse_action(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_input_map() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("move_up", [KEY_W, KEY_UP])
	_add_key_action("move_down", [KEY_S, KEY_DOWN])
	_add_mouse_action("fire", MOUSE_BUTTON_LEFT)
	_add_key_action("fire", [KEY_SPACE])
	_add_key_action("pause", [KEY_ESCAPE, KEY_P])
	_add_key_action("weapon_next", [KEY_Q, KEY_E, KEY_TAB])


func make_weapon_list() -> Array[WeaponData]:
	var arr: Array[WeaponData] = []
	for id in Catalog.WEAPON_ORDER:
		arr.append(Catalog.make_weapon(id))
	return arr


func load_level_data(level_id: int) -> Dictionary:
	var path := "res://resources/levels/level_%02d.json" % level_id
	if not FileAccess.file_exists(path):
		push_error("Level file missing: %s" % path)
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Level file invalid: %s" % path)
		return {}
	return parsed


func start_level(level_id: int) -> void:
	current_level_id = clampi(level_id, 1, MAX_LEVEL)
	current_level = load_level_data(current_level_id)
	in_level = true
	is_paused = false
	last_result = {}
	request_screen.emit("level", {"level_id": current_level_id})


func complete_level(result: Dictionary) -> void:
	## result: {stars, time, coins, kills, hp_ratio}
	in_level = false
	last_result = result.duplicate(true)
	request_screen.emit("victory", result)


func fail_level(result: Dictionary = {}) -> void:
	in_level = false
	last_result = result.duplicate(true)
	request_screen.emit("defeat", result)


func go_to_screen(screen_name: String, payload: Dictionary = {}) -> void:
	in_level = false
	request_screen.emit(screen_name, payload)
