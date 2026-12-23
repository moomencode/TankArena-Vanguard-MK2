class_name EnemyData
extends Resource
## Data for one enemy type. Balance values live in Catalog.ENEMIES.

@export var id: String = ""
@export var name_ar: String = ""
@export var name_en: String = ""
@export var max_hp: float = 45.0
@export var speed: float = 70.0
@export var damage: float = 12.0
@export var fire_rate: float = 0.8          # shots per second
@export var attack_range: float = 300.0
@export var detect_range: float = 380.0
@export var projectile_speed: float = 260.0
@export var projectile_key: String = "shell_enemy"
@export var projectile_scale: float = 1.0
@export var sprite_key: String = "tank_normal"
@export var visual_scale: float = 1.0
@export var body_radius: float = 17.0
@export var armor: float = 0.0               # 0..0.6 damage reduction
@export var coins: int = 4
@export var score: int = 10
@export var is_boss: bool = false
@export var keep_distance: float = 0.0       # ranged types try to keep this distance
@export var attack_pattern: String = "single" # single | fan | charge
@export var pickup_drop_chance: float = 0.18


func display_name() -> String:
	return name_ar if Loc.lang == "ar" else name_en
