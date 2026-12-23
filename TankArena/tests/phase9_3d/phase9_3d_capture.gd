extends SceneTree
## Phase 9 screenshot capture. Needs a display (run under xvfb-run); not part of headless tests.
## godot --path . --script res://tests/phase9_3d/phase9_3d_capture.gd

const OUT_DIR := "res://docs/evidence/phase9/screenshots"
const SHOTS := [
	{"name": "phase9_01_rest_az0_el0.png", "az": 0.0, "el": 0.0},
	{"name": "phase9_02_turret_az90_el0.png", "az": 90.0, "el": 0.0},
	{"name": "phase9_03_turret_az90_el15.png", "az": 90.0, "el": 15.0},
	{"name": "phase9_04_turret_az-135_el-5.png", "az": -135.0, "el": -5.0},
]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_abs := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(out_abs)
	var packed := load("res://scenes/3d_prototype/Phase9_3D_Tank_Test.tscn") as PackedScene
	var proto := packed.instantiate() as Phase9TankTest
	root.add_child(proto)
	for _i in range(6):
		await process_frame
	for shot in SHOTS:
		proto.mount.set_azimuth(deg_to_rad(float(shot["az"])))
		proto.mount.set_elevation(deg_to_rad(float(shot["el"])))
		for _j in range(15):
			await process_frame
		var img := root.get_texture().get_image()
		var err := img.save_png(out_abs + "/" + String(shot["name"]))
		print("CAPTURE %s err=%d size=%s" % [shot["name"], err, str(img.get_size())])
	print("CAPTURE DONE")
	quit(0)
