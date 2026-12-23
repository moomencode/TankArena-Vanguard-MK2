class_name MapRegistry
extends RefCounted
## Unified map registry (Stage B pilot, isolated in res://hybrid_maps/).
##
## Map_01 .. Map_10 are listed here for lookup only. They still load through the existing
## GameState / LevelRoot / res://resources/levels/level_XX.json path. Nothing about them changes.
## Map_11_Hybrid_Pilot is the first hybrid map (ground image + asset_library scenes + MapData JSON).

const LEGACY_KIND := "legacy_grid"
const HYBRID_KIND := "hybrid"

const MAP_REGISTRY: Dictionary = {
	"Map_01": {"order": 1, "kind": LEGACY_KIND, "level_id": 1, "name_en": "Lake_Island", "name_ar": "جزيرة البحيرة", "level_file": "res://resources/levels/level_01.json"},
	"Map_02": {"order": 2, "kind": LEGACY_KIND, "level_id": 2, "name_en": "Open_Meadow_Ruins", "name_ar": "أطلال المرج المفتوح", "level_file": "res://resources/levels/level_02.json"},
	"Map_03": {"order": 3, "kind": LEGACY_KIND, "level_id": 3, "name_en": "River_Gorge_Bridge", "name_ar": "جسر وادي النهر", "level_file": "res://resources/levels/level_03.json"},
	"Map_04": {"order": 4, "kind": LEGACY_KIND, "level_id": 4, "name_en": "Impact_Crater_Field", "name_ar": "حقل الحفر", "level_file": "res://resources/levels/level_04.json"},
	"Map_05": {"order": 5, "kind": LEGACY_KIND, "level_id": 5, "name_en": "River_Twin_Bridges", "name_ar": "جسرا النهر", "level_file": "res://resources/levels/level_05.json"},
	"Map_06": {"order": 6, "kind": LEGACY_KIND, "level_id": 6, "name_en": "Open_Grassland_No_Props", "name_ar": "المرج المفتوح", "level_file": "res://resources/levels/level_06.json"},
	"Map_07": {"order": 7, "kind": LEGACY_KIND, "level_id": 7, "name_en": "Forest_Stream_Bridge", "name_ar": "جسر جدول الغابة", "level_file": "res://resources/levels/level_07.json"},
	"Map_08": {"order": 8, "kind": LEGACY_KIND, "level_id": 8, "name_en": "Ruined_Stone_Building", "name_ar": "المبنى الحجري المهدم", "level_file": "res://resources/levels/level_08.json"},
	"Map_09": {"order": 9, "kind": LEGACY_KIND, "level_id": 9, "name_en": "Multi_Crater_Battlefield", "name_ar": "ساحة الحفر المتعددة", "level_file": "res://resources/levels/level_09.json"},
	"Map_10": {"order": 10, "kind": LEGACY_KIND, "level_id": 10, "name_en": "River_Crossing_Props", "name_ar": "معبر النهر بالعوائق", "level_file": "res://resources/levels/level_10.json"},
	"Map_11_Hybrid_Pilot": {
		"order": 11,
		"kind": HYBRID_KIND,
		"name_en": "Winding Dirt Roads",
		"name_ar": "الطرق الترابية المتعرجة",
		"data": "res://hybrid_maps/map_11_hybrid_pilot/map_11_hybrid_pilot.json",
		"scene": "res://hybrid_maps/map_11_hybrid_pilot/Map_11_Hybrid_Pilot.tscn",
	},
}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for k in MAP_REGISTRY.keys():
		out.append(str(k))
	return out


static func get_entry(map_id: String) -> Dictionary:
	return MAP_REGISTRY.get(map_id, {})


static func has_map(map_id: String) -> bool:
	return MAP_REGISTRY.has(map_id)


static func legacy_level_id(map_id: String) -> int:
	var e: Dictionary = get_entry(map_id)
	if str(e.get("kind", "")) != LEGACY_KIND:
		return 0
	return int(e.get("level_id", 0))


static func hybrid_ids() -> Array[String]:
	var out: Array[String] = []
	for k in MAP_REGISTRY.keys():
		if str((MAP_REGISTRY[k] as Dictionary).get("kind", "")) == HYBRID_KIND:
			out.append(str(k))
	return out
