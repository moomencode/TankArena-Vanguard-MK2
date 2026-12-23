class_name MapLoader
extends RefCounted
## Reusable Map Loader for data-driven hybrid maps (MapData JSON + asset_library scenes).
##
## Scope (pilot): hybrid maps only. Legacy maps (Map_01..Map_10) are NOT loaded here:
## they keep using the existing GameState.load_level_data() + LevelRoot path unchanged.
## MapLoader.instantiate() returns null for legacy entries on purpose (no duplicate loader).

const MAP_FORMAT := "tank_arena.map_data"


static func list_map_ids() -> Array[String]:
	return MapRegistry.ids()


static func is_hybrid(map_id: String) -> bool:
	var e: Dictionary = MapRegistry.get_entry(map_id)
	return str(e.get("kind", "")) == MapRegistry.HYBRID_KIND


static func load_data(map_id: String) -> Dictionary:
	## Hybrid: parses its MapData JSON and tags it with map_id.
	## Legacy: returns the registry entry (which points at the existing level JSON); reads nothing else.
	var e: Dictionary = MapRegistry.get_entry(map_id)
	if e.is_empty():
		push_error("MapLoader: unknown map id '%s'" % map_id)
		return {}
	if str(e.get("kind", "")) != MapRegistry.HYBRID_KIND:
		return e.duplicate(true)
	var path := str(e.get("data", ""))
	if not FileAccess.file_exists(path):
		push_error("MapLoader: MapData missing: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MapLoader: MapData invalid: %s" % path)
		return {}
	var data: Dictionary = parsed
	data["map_id"] = map_id
	data["data_path"] = path
	return data


static func instantiate(map_id: String) -> Node2D:
	## Hybrid: loads the map scene, whose root script builds everything from MapData.
	## Legacy: returns null (use the existing GameState/LevelRoot path; not duplicated here).
	if not is_hybrid(map_id):
		push_warning("MapLoader: '%s' is a legacy grid map; load it through GameState/LevelRoot" % map_id)
		return null
	var e: Dictionary = MapRegistry.get_entry(map_id)
	var scene_path := str(e.get("scene", ""))
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		push_error("MapLoader: scene missing for '%s': %s" % [map_id, scene_path])
		return null
	var ps: PackedScene = load(scene_path)
	if ps == null:
		push_error("MapLoader: scene load failed: %s" % scene_path)
		return null
	var node: Node2D = ps.instantiate() as Node2D
	if node == null:
		push_error("MapLoader: scene root is not Node2D: %s" % scene_path)
		return null
	node.name = map_id
	return node


static func unload_map(map_node: Node) -> void:
	## Clean removal: queue_free the map root (all props, destructibles, ground and the player under it).
	if map_node != null and is_instance_valid(map_node):
		map_node.queue_free()


static func populate(root: Node2D, map_id: String) -> Dictionary:
	## Builds a hybrid map under `root` from its MapData:
	##   Ground   (Sprite2D, scale from data.ground.scale, z_index -10)
	##   Entities (Node2D, y_sort_enabled = true) -> one instance per data.objects entry
	## Objects are the finished asset_library scenes (collision and Y-sort already inside them).
	if root == null:
		return {}
	var data: Dictionary = load_data(map_id)
	if data.is_empty() or str(data.get("format", "")) != MAP_FORMAT:
		push_error("MapLoader.populate: bad or missing MapData for '%s'" % map_id)
		return data

	var ground_data: Dictionary = data.get("ground", {})
	var ground_tex_path := str(ground_data.get("texture", ""))
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(ground_tex_path):
		ground.texture = load(ground_tex_path)
	else:
		push_error("MapLoader: ground texture missing: %s" % ground_tex_path)
	var gs := float(ground_data.get("scale", 1.0))
	ground.scale = Vector2(gs, gs)
	ground.z_index = -10
	root.add_child(ground)

	var entities := Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	root.add_child(entities)

	var objects: Dictionary = {}
	for od in data.get("objects", []):
		var o: Dictionary = od
		var scene_path := str(o.get("scene", ""))
		if not ResourceLoader.exists(scene_path):
			push_error("MapLoader: object scene missing: %s" % scene_path)
			continue
		var ps: PackedScene = load(scene_path)
		var inst: Node = ps.instantiate()
		inst.name = str(o.get("name", "Object"))
		entities.add_child(inst)
		if inst is Node2D:
			var p: Array = o.get("position", [0, 0])
			var sc := float(o.get("scale", 1.0))
			(inst as Node2D).position = Vector2(float(p[0]), float(p[1]))
			(inst as Node2D).scale = Vector2(sc, sc)
		# Destructible scenes reuse scripts/world/destructible.gd; give them the map root as `level`
		# so the existing on_destructible_removed hook is called on destroy (pilot has no loot system).
		if "level" in inst:
			inst.set("level", root)
		objects[inst.name] = inst

	if "map_data" in root:
		root.set("map_data", data)
	if "ground" in root:
		root.set("ground", ground)
	if "entities" in root:
		root.set("entities", entities)
	if "objects" in root:
		root.set("objects", objects)
	root.set_meta("map_id", map_id)
	root.set_meta("objects", objects)
	root.set_meta("data", data)
	return data
