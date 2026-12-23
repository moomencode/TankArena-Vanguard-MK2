class_name Catalog
extends RefCounted
## Central balance table. Change numbers here only.

const UPGRADE_IDS: Array[String] = ["max_hp", "damage", "reload", "speed", "armor"]
const UPGRADE_MAX_LEVEL := 3

const UPGRADES: Dictionary = {
	"max_hp": {
		"name_ar": "صحة قصوى", "name_en": "Max Health", "per_level": 25.0, "unit_ar": "+25 صحة", "unit_en": "+25 HP",
		"costs": [60, 120, 220], "icon": "icon_health",
	},
	"damage": {
		"name_ar": "قوة النيران", "name_en": "Firepower", "per_level": 0.12, "unit_ar": "+12% ضرر", "unit_en": "+12% damage",
		"costs": [80, 150, 260], "icon": "icon_ammo",
	},
	"reload": {
		"name_ar": "سرعة الإطلاق", "name_en": "Reload Speed", "per_level": 0.10, "unit_ar": "+10% معدل إطلاق", "unit_en": "+10% fire rate",
		"costs": [70, 140, 240], "icon": "btn_weapon",
	},
	"speed": {
		"name_ar": "سرعة الحركة", "name_en": "Move Speed", "per_level": 0.08, "unit_ar": "+8% سرعة", "unit_en": "+8% speed",
		"costs": [50, 110, 200], "icon": "pickup_boost",
	},
	"armor": {
		"name_ar": "الدرع", "name_en": "Armor", "per_level": 0.07, "unit_ar": "-7% ضرر", "unit_en": "-7% damage taken",
		"costs": [90, 170, 280], "icon": "icon_shield",
	},
}

# Base player stats (before upgrades)
const PLAYER_BASE := {
	"max_hp": 100.0,
	"speed": 170.0,
	"armor": 0.0,
	"body_radius": 18.0,
}

const WEAPON_ORDER: Array[String] = ["standard", "rapid", "heavy"]

const WEAPONS: Dictionary = {
	"standard": {
		"name_ar": "المدفع القياسي", "name_en": "Standard Cannon",
		"damage": 20.0, "fire_rate": 2.5, "projectile_speed": 450.0, "spread_deg": 1.5,
		"ammo_max": 0, "projectile_key": "shell_player", "projectile_scale": 1.0,
		"explosion_radius": 0.0, "sfx": "shoot", "price": 0, "color": [1.0, 0.85, 0.35],
	},
	"rapid": {
		"name_ar": "الرشاش السريع", "name_en": "Rapid Blaster",
		"damage": 12.0, "fire_rate": 10.0, "projectile_speed": 500.0, "spread_deg": 4.0,
		"ammo_max": 100, "projectile_key": "shell_rapid", "projectile_scale": 0.85,
		"explosion_radius": 0.0, "sfx": "shoot_rapid", "price": 150, "color": [0.55, 0.9, 1.0],
	},
	"heavy": {
		"name_ar": "المدفع الثقيل", "name_en": "Heavy Mortar",
		"damage": 75.0, "fire_rate": 0.7, "projectile_speed": 300.0, "spread_deg": 1.0,
		"ammo_max": 12, "projectile_key": "shell_heavy", "projectile_scale": 1.35,
		"explosion_radius": 60.0, "sfx": "shoot_heavy", "price": 300, "color": [1.0, 0.6, 0.25],
	},
}

const ENEMY_ORDER: Array[String] = ["normal", "fast", "heavy", "ranged", "boss_warlord", "boss_titan"]

const ENEMIES: Dictionary = {
	"normal": {
		"name_ar": "دبابة عادية", "name_en": "Normal Tank",
		"max_hp": 45.0, "speed": 72.0, "damage": 12.0, "fire_rate": 0.75, "attack_range": 300.0,
		"detect_range": 400.0, "projectile_speed": 260.0, "projectile_key": "shell_enemy", "projectile_scale": 1.0,
		"sprite_key": "tank_normal", "visual_scale": 1.0, "body_radius": 17.0, "armor": 0.0,
		"coins": 5, "score": 10, "is_boss": false, "keep_distance": 0.0, "attack_pattern": "single", "pickup_drop_chance": 0.16,
	},
	"fast": {
		"name_ar": "دبابة سريعة", "name_en": "Fast Tank",
		"max_hp": 30.0, "speed": 128.0, "damage": 8.0, "fire_rate": 1.5, "attack_range": 230.0,
		"detect_range": 430.0, "projectile_speed": 310.0, "projectile_key": "shell_enemy", "projectile_scale": 0.8,
		"sprite_key": "tank_fast", "visual_scale": 0.92, "body_radius": 16.0, "armor": 0.0,
		"coins": 7, "score": 15, "is_boss": false, "keep_distance": 0.0, "attack_pattern": "single", "pickup_drop_chance": 0.14,
	},
	"heavy": {
		"name_ar": "دبابة ثقيلة", "name_en": "Heavy Tank",
		"max_hp": 140.0, "speed": 46.0, "damage": 25.0, "fire_rate": 0.5, "attack_range": 320.0,
		"detect_range": 360.0, "projectile_speed": 230.0, "projectile_key": "shell_enemy", "projectile_scale": 1.3,
		"sprite_key": "tank_heavy", "visual_scale": 1.18, "body_radius": 19.0, "armor": 0.2,
		"coins": 14, "score": 30, "is_boss": false, "keep_distance": 0.0, "attack_pattern": "single", "pickup_drop_chance": 0.22,
	},
	"ranged": {
		"name_ar": "قاذف بعيد المدى", "name_en": "Long-Range Launcher",
		"max_hp": 55.0, "speed": 62.0, "damage": 22.0, "fire_rate": 0.45, "attack_range": 480.0,
		"detect_range": 540.0, "projectile_speed": 320.0, "projectile_key": "shell_enemy", "projectile_scale": 1.15,
		"sprite_key": "tank_ranged", "visual_scale": 1.0, "body_radius": 17.0, "armor": 0.0,
		"coins": 12, "score": 25, "is_boss": false, "keep_distance": 280.0, "attack_pattern": "single", "pickup_drop_chance": 0.2,
	},
	"boss_warlord": {
		"name_ar": "أمير الحرب", "name_en": "Warlord",
		"max_hp": 720.0, "speed": 56.0, "damage": 20.0, "fire_rate": 0.9, "attack_range": 430.0,
		"detect_range": 1400.0, "projectile_speed": 270.0, "projectile_key": "shell_boss", "projectile_scale": 1.1,
		"sprite_key": "tank_boss_warlord", "visual_scale": 1.65, "body_radius": 26.0, "armor": 0.15,
		"coins": 80, "score": 200, "is_boss": true, "keep_distance": 0.0, "attack_pattern": "fan", "pickup_drop_chance": 1.0,
	},
	"boss_titan": {
		"name_ar": "التايتن الحديدي", "name_en": "Iron Titan",
		"max_hp": 1500.0, "speed": 52.0, "damage": 28.0, "fire_rate": 1.0, "attack_range": 520.0,
		"detect_range": 1600.0, "projectile_speed": 290.0, "projectile_key": "shell_boss", "projectile_scale": 1.3,
		"sprite_key": "tank_boss_titan", "visual_scale": 1.95, "body_radius": 30.0, "armor": 0.2,
		"coins": 200, "score": 500, "is_boss": true, "keep_distance": 0.0, "attack_pattern": "fan", "pickup_drop_chance": 1.0,
	},
}

const PICKUP_WEIGHTS: Dictionary = {
	"crate": {"coin": 0.34, "ammo": 0.2, "health": 0.14, "shield": 0.08, "gem": 0.04, "boost": 0.04},
	"enemy": {"coin": 0.5, "health": 0.2, "ammo": 0.2, "shield": 0.1},
	"boss": {"gem": 0.6, "health": 0.4},
}

const PICKUP_VALUES := {
	"health": 30.0,
	"coin": 5,
	"gem": 15,
	"shield_time": 8.0,
	"shield_reduction": 0.6,
	"boost_time": 6.0,
	"boost_multiplier": 2.0,
	"ammo_refill_ratio": 1.0,
}


static func make_weapon(id: String) -> WeaponData:
	var d: Dictionary = WEAPONS.get(id, WEAPONS["standard"])
	var w := WeaponData.new()
	w.id = id
	w.name_ar = d["name_ar"]
	w.name_en = d["name_en"]
	w.damage = d["damage"]
	w.fire_rate = d["fire_rate"]
	w.projectile_speed = d["projectile_speed"]
	w.spread_deg = d["spread_deg"]
	w.ammo_max = d["ammo_max"]
	w.projectile_key = d["projectile_key"]
	w.projectile_scale = d["projectile_scale"]
	w.explosion_radius = d["explosion_radius"]
	w.sfx = d["sfx"]
	w.price = d["price"]
	w.color = Color(d["color"][0], d["color"][1], d["color"][2])
	return w


static func make_enemy(id: String) -> EnemyData:
	var d: Dictionary = ENEMIES.get(id, ENEMIES["normal"])
	var e := EnemyData.new()
	e.id = id
	for k in d.keys():
		e.set(k, d[k])
	return e


static func weapon_price(id: String) -> int:
	return int(WEAPONS.get(id, {}).get("price", 0))


static func upgrade_cost(id: String, current_level: int) -> int:
	var costs: Array = UPGRADES.get(id, {}).get("costs", [])
	if current_level < 0 or current_level >= costs.size():
		return -1
	return int(costs[current_level])
