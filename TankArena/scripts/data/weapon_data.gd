class_name WeaponData
extends Resource
## Data for one player weapon. All balance numbers live in Catalog.

@export var id: String = ""
@export var name_ar: String = ""
@export var name_en: String = ""
@export var damage: float = 20.0
@export var fire_rate: float = 2.5           # shots per second
@export var projectile_speed: float = 420.0
@export var spread_deg: float = 2.0
@export var ammo_max: int = 0                # 0 = infinite (standard cannon)
@export var projectile_key: String = "shell_player"
@export var projectile_scale: float = 1.0
@export var explosion_radius: float = 0.0    # >0 = area damage on impact
@export var sfx: String = "shoot"
@export var price: int = 0
@export var color: Color = Color(1, 0.85, 0.3)


func display_name() -> String:
	return name_ar if Loc.lang == "ar" else name_en
