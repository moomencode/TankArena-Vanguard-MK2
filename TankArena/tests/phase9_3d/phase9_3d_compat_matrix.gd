extends SceneTree
## Phase 9 runtime compatibility matrix: every chassis x every turret (11 x 11).
## For each pair the REAL Godot runtime mounts the turret through TurretMount3D and checks:
##   anchor / base seating, rest bore direction, muzzle height, azimuth tracking over
##   a full sweep, elevation direction, elevation-pivot stability and chassis isolation.
## Output: one line per pair prefixed "MATRIX|" (parsed by tools/phase9_audit/).
## Run: godot --headless --path . --script res://tests/phase9_3d/phase9_3d_compat_matrix.gd

const TOL_POS := 0.005
const TOL_ANG_DEG := 0.5

var _pairs: int = 0
var _pass: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var chassis_keys: Array = TankCatalog3D.chassis_keys()
	var turret_keys: Array = TankCatalog3D.turret_keys()
	for ck in chassis_keys:
		for tk in turret_keys:
			var r: Dictionary = _evaluate(ck, tk)
			_pairs += 1
			if r["pass"]:
				_pass += 1
			print("MATRIX|%s|%s|%s|anchor_err_mm=%.3f|base_err_mm=%.3f|bore_fwd_err_deg=%.3f|muzzle_h_m=%.4f|az_max_err_deg=%.3f|el_pitch_err_deg=%.3f|pivot_drift_mm=%.4f|chassis_unchanged=%s|status=%s" % [
				ck, tk, r["tag"], r["anchor_err_mm"], r["base_err_mm"], r["bore_fwd_err_deg"], r["muzzle_h_m"],
				r["az_max_err_deg"], r["el_pitch_err_deg"], r["pivot_drift_mm"], str(r["chassis_unchanged"]),
				"PASS" if r["pass"] else "FAIL"])
	print("PHASE9 COMPAT MATRIX RUNTIME: pairs=%d passed=%d failed=%d" % [_pairs, _pass, _pairs - _pass])
	quit(0 if _pass == _pairs else 1)


func _evaluate(chassis_key: String, turret_key: String) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var packed := load(TankCatalog3D.chassis_path(chassis_key)) as PackedScene
	var model := packed.instantiate() as Node3D
	model.name = "Chassis"
	holder.add_child(model)
	var mount := TurretMount3D.new()
	var ok_cfg: bool = mount.configure(turret_key)
	var ok_att: bool = ok_cfg and mount.attach_to_anchor(model)
	var r: Dictionary = {"tag": "", "anchor_err_mm": 0.0, "base_err_mm": 0.0, "bore_fwd_err_deg": 0.0,
		"muzzle_h_m": 0.0, "az_max_err_deg": 0.0, "el_pitch_err_deg": 0.0, "pivot_drift_mm": 0.0,
		"chassis_unchanged": false, "pass": false}
	if not (ok_cfg and ok_att):
		r["tag"] = "LOAD_FAIL"
		_free(holder)
		return r

	var anchor := model.find_child("TURRET_MOUNT_ANCHOR", true, false) as Node3D
	var base_origin: Vector3 = mount.get_turret_model().global_position
	r["anchor_err_mm"] = anchor.global_position.distance_to(mount.global_position) * 1000.0
	r["base_err_mm"] = base_origin.distance_to(anchor.global_position) * 1000.0

	var chassis_basis0: Basis = model.global_transform.basis
	var chassis_origin0: Vector3 = model.global_transform.origin
	var pivot0: Vector3 = mount.get_elevation_pivot().global_position

	# Rest bore: horizontal heading must be hull forward (+Z).
	var bore_rest: Vector3 = model.global_transform.basis.inverse() * mount.get_bore_direction()
	var rest_heading_deg: float = rad_to_deg(atan2(bore_rest.x, bore_rest.z))
	r["bore_fwd_err_deg"] = absf(rest_heading_deg)
	r["muzzle_h_m"] = (model.global_transform.affine_inverse() * mount.get_muzzle().global_position).y

	# Azimuth sweep in 15 deg steps across 360 deg: heading must track commanded azimuth.
	var az_max := 0.0
	for i in range(24):
		var a: float = deg_to_rad(float(i) * 15.0)
		mount.set_azimuth(a)
		var b: Vector3 = model.global_transform.basis.inverse() * mount.get_bore_direction()
		var h: float = rad_to_deg(atan2(b.x, b.z))
		az_max = maxf(az_max, absf(rad_to_deg(wrapf(deg_to_rad(h) - a, -PI, PI))))
	mount.set_azimuth(0.0)
	r["az_max_err_deg"] = az_max

	# Elevation +10 deg: pitch change must equal 10 deg; pivot must not move.
	var pitch_rest: float = rad_to_deg(asin(clampf(bore_rest.y, -1.0, 1.0)))
	mount.set_elevation(deg_to_rad(10.0))
	var b10: Vector3 = model.global_transform.basis.inverse() * mount.get_bore_direction()
	var pitch10: float = rad_to_deg(asin(clampf(b10.y, -1.0, 1.0)))
	r["el_pitch_err_deg"] = absf((pitch10 - pitch_rest) - 10.0)
	r["pivot_drift_mm"] = mount.get_elevation_pivot().global_position.distance_to(pivot0) * 1000.0
	mount.set_elevation(0.0)

	r["chassis_unchanged"] = model.global_transform.basis.is_equal_approx(chassis_basis0) and model.global_transform.origin.is_equal_approx(chassis_origin0)

	var meta: Dictionary = TankCatalog3D.turret_def(turret_key)
	r["tag"] = str(meta.get("status", "?"))
	r["pass"] = r["anchor_err_mm"] <= TOL_POS * 1000.0 \
		and r["base_err_mm"] <= TOL_POS * 1000.0 \
		and r["bore_fwd_err_deg"] <= TOL_ANG_DEG \
		and r["az_max_err_deg"] <= TOL_ANG_DEG \
		and r["el_pitch_err_deg"] <= TOL_ANG_DEG \
		and r["pivot_drift_mm"] <= 0.1 \
		and bool(r["chassis_unchanged"])
	_free(holder)
	return r


func _free(holder: Node3D) -> void:
	root.remove_child(holder)
	holder.free()
