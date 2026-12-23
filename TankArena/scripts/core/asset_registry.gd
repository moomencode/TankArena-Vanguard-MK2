class_name AssetRegistry
extends RefCounted
## Single place that maps logical asset keys to files.
## To plug in the final art: overwrite the PNG files at these paths or edit the tables below.
## Art convention: top-down pixel art, TRANSPARENT background, sprite faces UP (north) at rotation 0, pivot = center.

const SPRITES: Dictionary = {
	# player
	"tank_player": "res://assets/sprites/tanks/player/tank_player.png",
	# enemies
	"tank_normal": "res://assets/sprites/tanks/enemies/tank_normal.png",
	"tank_fast": "res://assets/sprites/tanks/enemies/tank_fast.png",
	"tank_heavy": "res://assets/sprites/tanks/enemies/tank_heavy.png",
	"tank_ranged": "res://assets/sprites/tanks/enemies/tank_ranged.png",
	"tank_boss_warlord": "res://assets/sprites/tanks/enemies/tank_boss_warlord.png",
	"tank_boss_titan": "res://assets/sprites/tanks/enemies/tank_boss_titan.png",
	# projectiles
	"shell_player": "res://assets/sprites/projectiles/shell_player.png",
	"shell_enemy": "res://assets/sprites/projectiles/shell_enemy.png",
	"shell_rapid": "res://assets/sprites/projectiles/shell_rapid.png",
	"shell_heavy": "res://assets/sprites/projectiles/shell_heavy.png",
	"shell_boss": "res://assets/sprites/projectiles/shell_boss.png",
	# destructibles
	"crate_wood": "res://assets/sprites/props/crates/crate_wood.png",
	"crate_metal": "res://assets/sprites/props/crates/crate_metal.png",
	"barrel_red": "res://assets/sprites/props/barrels/barrel_red.png",
	"barrel_blue": "res://assets/sprites/props/barrels/barrel_blue.png",
	# environment
	"tree_forest": "res://assets/sprites/environment/trees/tree_forest.png",
	"tree_pine": "res://assets/sprites/environment/trees/tree_pine.png",
	"rock_big": "res://assets/sprites/environment/rocks/rock_big.png",
	"rock_small": "res://assets/sprites/environment/rocks/rock_small.png",
	# buildings
	"building_hq": "res://assets/sprites/buildings/building_hq.png",
	"building_barracks": "res://assets/sprites/buildings/building_barracks.png",
	"watchtower": "res://assets/sprites/buildings/watchtower.png",
	# pickups
	"pickup_health": "res://assets/sprites/pickups/pickup_health.png",
	"pickup_ammo": "res://assets/sprites/pickups/pickup_ammo.png",
	"pickup_shield": "res://assets/sprites/pickups/pickup_shield.png",
	"pickup_coin": "res://assets/sprites/pickups/pickup_coin.png",
	"pickup_gem": "res://assets/sprites/pickups/pickup_gem.png",
	"pickup_boost": "res://assets/sprites/pickups/pickup_boost.png",
	# ui
	"icon_health": "res://assets/ui/icon_health.png",
	"icon_shield": "res://assets/ui/icon_shield.png",
	"icon_ammo": "res://assets/ui/icon_ammo.png",
	"icon_coin": "res://assets/ui/icon_coin.png",
	"crosshair": "res://assets/ui/crosshair.png",
	"joystick_base": "res://assets/ui/joystick_base.png",
	"joystick_knob": "res://assets/ui/joystick_knob.png",
	"btn_fire": "res://assets/ui/btn_fire.png",
	"btn_weapon": "res://assets/ui/btn_weapon.png",
	# style pass helpers + decor/tool icons
	"shadow": "res://assets/sprites/effects/shadow_soft.png",
	"glow": "res://assets/sprites/effects/glow.png",
	"bridge_tile": "res://assets/sprites/props/bridge_tile.png",
	"bush_a": "res://assets/sprites/decor/bush_a.png",
	"bush_b": "res://assets/sprites/decor/bush_b.png",
	"bush_c": "res://assets/sprites/decor/bush_c.png",
	"tuft_a": "res://assets/sprites/decor/tuft_a.png",
	"pebbles_a": "res://assets/sprites/decor/pebbles_a.png",
	"pebbles_b": "res://assets/sprites/decor/pebbles_b.png",
	"tool_rocket": "res://assets/ui/tool_rocket.png",
	"tool_wrench": "res://assets/ui/tool_wrench.png",
	"tool_medkit": "res://assets/ui/tool_medkit.png",
	"tool_crate": "res://assets/ui/tool_crate.png",
	# P0 props (native 48px pixel art, see reports/P0_ASSET_SOURCES_LICENSES.md)
	"bridge_full": "res://assets/sprites/props/bridge_full.png",
	"bridge_post": "res://assets/sprites/props/bridge_post.png",
	"base_gate": "res://assets/sprites/props/base_gate.png",
	"flag_red": "res://assets/sprites/props/flag_red.png",
	"hazard_stripe": "res://assets/sprites/props/hazard_stripe.png",
	# P1 props / decor / pause icon (native pixel art, see reports/P1_ASSET_SOURCES_LICENSES.md)
	"icon_pause": "res://assets/ui/icon_pause.png",
	"tree_big": "res://assets/sprites/props/tree_big.png",
	"tree_big_shadow": "res://assets/sprites/props/tree_big_shadow.png",
	"rock_cluster": "res://assets/sprites/props/rock_cluster.png",
	"bush_01": "res://assets/sprites/decor/bush_01.png",
	"bush_02": "res://assets/sprites/decor/bush_02.png",
	"bush_03": "res://assets/sprites/decor/bush_03.png",
	"grass_tuft_01": "res://assets/sprites/decor/grass_tuft_01.png",
	"pebbles_01": "res://assets/sprites/decor/pebbles_01.png",
}


# --- v2 tank art: hulls have 4 views (E, S, W, N) and turrets have 8 views (clockwise from East). ---
const HULL_DIRS: Array[String] = ["E", "S", "W", "N"]
const TURRET_DIRS: Array[String] = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const TANK_KEYS: Array[String] = ["tank_player", "tank_normal", "tank_fast", "tank_heavy", "tank_ranged", "tank_boss_warlord", "tank_boss_titan"]

const FRAMES: Dictionary = {
	"explosion": [
		"res://assets/sprites/effects/explosion_0.png",
		"res://assets/sprites/effects/explosion_1.png",
		"res://assets/sprites/effects/explosion_2.png",
		"res://assets/sprites/effects/explosion_3.png",
		"res://assets/sprites/effects/explosion_4.png",
		"res://assets/sprites/effects/explosion_5.png",
		"res://assets/sprites/effects/explosion_6.png",
		"res://assets/sprites/effects/explosion_7.png",
		"res://assets/sprites/effects/explosion_8.png",
		"res://assets/sprites/effects/explosion_9.png",
	],
	"muzzle": [
		"res://assets/sprites/effects/muzzle_0.png",
		"res://assets/sprites/effects/muzzle_1.png",
		"res://assets/sprites/effects/muzzle_2.png",
		"res://assets/sprites/effects/muzzle_3.png",
	],
	"crater": [
		"res://assets/sprites/effects/crater_0.png",
		"res://assets/sprites/effects/crater_1.png",
		"res://assets/sprites/effects/crater_2.png",
	],
}

static var _additive_mat: CanvasItemMaterial = null

static func additive_material() -> CanvasItemMaterial:
	## One shared additive material for all glow sprites / trails / flashes (avoids per-node material instances).
	if _additive_mat == null:
		_additive_mat = CanvasItemMaterial.new()
		_additive_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive_mat

const TILESETS: Dictionary = {
	"terrain": {"path": "res://assets/tilesets/terrain/terrain_atlas.png", "cols": 4, "rows": 8, "tile": 48},
	"water_bank": {"path": "res://assets/tilesets/terrain/water_bank_sheet.png", "cols": 4, "rows": 4, "tile": 48},
	"cliff": {"path": "res://assets/tilesets/terrain/cliff_autotile_sheet.png", "cols": 4, "rows": 4, "tile": 48},
	"walls": {"path": "res://assets/tilesets/walls/walls_atlas.png", "cols": 2, "rows": 1, "tile": 48},
}

# Tile index in terrain_atlas (col + row*4)
const TILE_PATH_AUTOTILE_BASE := 12
const TILE_CLIFF_ROCK := 28  # 16 soft-edge dirt path tiles (4x4, mask = up|right<<1|down<<2|left<<3)
const TILE_GRASS_1 := 0
const TILE_GRASS_2 := 1
const TILE_GRASS_3 := 2
const TILE_GRASS_DARK := 3
const TILE_DIRT_1 := 4
const TILE_DIRT_2 := 5
const TILE_SAND := 6
const TILE_STONE := 7
const TILE_STONE_DARK := 8
const TILE_WATER := 9
const TILE_WATER_DEEP := 10
const TILE_SNOW := 11

const AUDIO: Dictionary = {
	"shoot": "res://assets/audio/sfx_shoot.wav",
	"shoot_heavy": "res://assets/audio/sfx_shoot_heavy.wav",
	"shoot_rapid": "res://assets/audio/sfx_shoot_rapid.wav",
	"enemy_shoot": "res://assets/audio/sfx_enemy_shoot.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"explosion": "res://assets/audio/sfx_explosion.wav",
	"small_explosion": "res://assets/audio/sfx_small_explosion.wav",
	"pickup": "res://assets/audio/sfx_pickup.wav",
	"click": "res://assets/audio/sfx_click.wav",
	"hurt": "res://assets/audio/sfx_hurt.wav",
	"win": "res://assets/audio/sfx_win.wav",
	"lose": "res://assets/audio/sfx_lose.wav",
	"engine": "res://assets/audio/sfx_engine.wav",
	"music_menu": "res://assets/audio/music_menu.wav",
	"music_battle": "res://assets/audio/music_battle.wav",
	"music_boss": "res://assets/audio/music_boss.wav",
}

const FONT_REGULAR := "res://assets/fonts/Tajawal-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/Tajawal-Bold.ttf"

static var _cache: Dictionary = {}


static func tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var path: String = SPRITES.get(key, "")
	var t: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_cache[key] = t
	return t


static func frame(key: String, index: int) -> Texture2D:
	var arr: Array = FRAMES.get(key, [])
	if index < 0 or index >= arr.size():
		return null
	var path: String = arr[index]
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[path]


static func audio(key: String) -> AudioStream:
	var path: String = AUDIO.get(key, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

static func _load_cached(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func tank_hull(key: String, dir4: int) -> Texture2D:
	if not TANK_KEYS.has(key):
		key = "tank_player"
	var d: String = HULL_DIRS[posmod(dir4, HULL_DIRS.size())]
	return _load_cached("res://assets/sprites/tanks/hulls/%s_%s.png" % [key, d])


static func tank_turret(key: String, dir8: int) -> Texture2D:
	if not TANK_KEYS.has(key):
		key = "tank_player"
	var d: String = TURRET_DIRS[posmod(dir8, TURRET_DIRS.size())]
	return _load_cached("res://assets/sprites/tanks/turrets/%s_%s.png" % [key, d])
