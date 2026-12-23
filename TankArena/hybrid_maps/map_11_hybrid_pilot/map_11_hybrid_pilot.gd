extends Node2D
## Map_11_Hybrid_Pilot scene root (pilot hybrid map).
## The whole map is built from its MapData JSON by MapLoader.populate(). No node layout lives in the scene file.

const MAP_ID := "Map_11_Hybrid_Pilot"

var map_data: Dictionary = {}
var ground: Sprite2D = null
var entities: Node2D = null
var objects: Dictionary = {}
var removed_destructibles: int = 0


func _ready() -> void:
	MapLoader.populate(self, MAP_ID)


func get_player_spawn() -> Vector2:
	var sp: Dictionary = map_data.get("player_spawn", {})
	var p: Array = sp.get("position", [0, 0])
	return Vector2(float(p[0]), float(p[1]))


func get_camera_limits() -> Rect2i:
	var cl: Dictionary = map_data.get("camera_limits", {})
	return Rect2i(int(cl.get("left", 0)), int(cl.get("top", 0)), int(cl.get("right", 0)) - int(cl.get("left", 0)), int(cl.get("bottom", 0)) - int(cl.get("top", 0)))


func on_destructible_removed(node: Node, _kind: String) -> void:
	## Existing Destructible system calls this when a crate/barrel is destroyed.
	removed_destructibles += 1
	if node != null and objects.get(node.name) == node:
		objects.erase(node.name)
