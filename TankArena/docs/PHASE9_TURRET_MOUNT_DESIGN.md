# PHASE 9 — Reusable Turret Mount Design

**Scope:** Task B. Describes the implemented, reusable mount system and the production mounting transform.
**Code:** `scripts/3d/mount/turret_mount_3d.gd`, `scripts/3d/mount/tank_catalog_3d.gd`, `scripts/3d/tank/*`, `scripts/3d/camera/tank_orbit_camera_3d.gd`, `scripts/3d/debug/*`, `scripts/3d/prototype/phase9_3d_tank_test.gd`.

## 1. Problem statement

| Fact | Evidence |
|---|---|
| The chassis mount anchor is at (0, 1.94, 0) and hull forward is +Z | Audit S/R (§1 of the matrix doc) |
| Nine of ten production turrets and the temporary turret differ in forward: production turrets point −Z, the temporary turret +Z | Audit S |
| Direct identity mounting of production turrets points the bore backwards | Phase 8B: 20/20 orientation failures; reproduced by Phase 9 geometry |
| Pivot nodes have identity **rotation** but non-zero **translation**, and geometry sits in their subtrees | Raw matrices, §3 of the matrix doc |

## 2. Production mounting transform (decision)

**Decision:** the 180° yaw is applied by the mount, derived from data, and **never** written into the GLB.

```
TurretMount3D (child of TURRET_MOUNT_ANCHOR, identity local transform)
 └─ Orientation          rotation.y = yaw_correction = heading(+Z) − heading(weapon_forward)
     └─ TurretModel       (GLB root, unchanged)
         └─ Mount_Base
         └─ Azimuth_Pivot         rotation.y = azimuth   (rest basis preserved)
             └─ Turret_Housing …
             └─ Weapon_Elevation_Pivot    rotation.x = elevation × sign (rest basis preserved)
                 └─ Main_Weapon …
                 └─ Muzzle (Marker3D)     measured tip, in pivot-local coordinates
```

- `yaw_correction = wrapf(atan2(t.x, t.z) − atan2(w.x, w.z), −π, π)` with `w = weapon_forward` (catalog) and `t = +Z`. For −Z this is ±π. For +Z it is 0.
- The correction is a rotation of one wrapper node. The GLB keeps its scale, transforms and geometry; `scale` is never touched.
- The chassis scene is never modified. The mount is attached as a child of the anchor node found by name.

### Why not the alternatives

| Option | Rejected because |
|---|---|
| Rotate the chassis 180° | Breaks hull forward for driving; affects all ten chassis |
| Re-export the 10 turrets facing +Z | Modifies the source assets, which the phase forbids; must be a separate, approved asset task |
| Per-turret hand-tuned rotation in each scene | Ten copies of the same logic; the catalog stores the single measured `weapon_forward` vector instead |
| Use the Phase 8B diagnostic 180° constant | Would be wrong for the temporary turret (+Z) and gives no provenance; now derived from data |

## 3. Articulation

| Axis | Node driven | Rule | Limits |
|---|---|---|---|
| Azimuth (turret yaw) | `Azimuth_Pivot` (or model root for temporary turret) | rotation about +Y through the base centre; `wrapf` to ±π, unlimited | 360° continuous |
| Elevation (cannon) | `Weapon_Elevation_Pivot` | rotation about the trunnion X axis; positive raises the bore for every turret (sign from weapon forward) | clamped to `[elevation_min_deg, elevation_max_deg]`; prototype default −8° … +20° (not measured) |

- Azimuth and elevation are **independent**: changing one never changes the other (tested).
- The **trunnion stays fixed in world space** during elevation (drift < 0.1 mm, tested).
- The hull is never rotated by turret input. Hull yaw carries the mount only because the mount is a child of the hull.
- Rest rotations of pivots (e.g. the temporary turret's 4.0° cannon tilt) are preserved: commands are composed with the rest basis, not overwritten.

## 4. Muzzle

- The muzzle is a `Marker3D` named `Muzzle`, a child of `Weapon_Elevation_Pivot`, at the **measured tip** of the weapon subtree (turret-root coordinates, catalog `muzzle`).
- Its position in pivot-local space is computed once at configure time from the rest transform chain. It therefore moves with the cannon and stays on the bore.
- Bore direction = normalised (muzzle − trunnion), in world space. At rest it is hull forward (tested to 0.5°).
- Verification: the muzzle z in hull frame equals the farthest +Z point of the weapon meshes' AABB within 2 cm (tested).

## 5. Public API (`TurretMount3D`)

| Member | Purpose |
|---|---|
| `configure(turret_key) -> bool` | Load GLB, find pivots, correct orientation, build muzzle |
| `attach_to_anchor(chassis_root) -> bool` | Re-parent under `TURRET_MOUNT_ANCHOR` |
| `set_azimuth(rad)` / `add_azimuth(rad)` / `get_azimuth()` | Independent azimuth |
| `set_elevation(rad)` / `add_elevation(rad)` / `get_elevation()` / `get_elevation_limits_rad()` | Independent, clamped elevation |
| `get_muzzle()`, `get_bore_direction()`, `get_bore_direction_in_frame()` | Muzzle reference and direction |
| `get_correction_yaw_rad()`, `get_rest_bore_pitch_rad()`, `get_debug_info()` | Diagnostics |
| `static compute_correction_yaw(weapon_fwd, target_fwd)` | Pure function, unit tested |
| signals `azimuth_changed`, `elevation_changed` | UI/AI hooks |

Companion classes (all reusable, none tank-specific): `TankCatalog3D` (data), `TankChassisController3D` (drive, `apply_drive()` testable), `TurretController3D` (Q/E, R/F; registers prototype actions), `TankOrbitCamera3D`, `DirectionDebugOverlay3D`, `PrototypeProjectile3D` (placeholder only).

## 6. Adding a new turret or chassis

1. Add one entry to `TankCatalog3D.TURRETS` (or `CHASSIS`) with: path, pivot names, `weapon_forward`, measured `muzzle`, measured `base_radius`, `status`, `notes`.
2. Re-run `tests/phase9_3d/phase9_3d_compat_matrix.gd`. The new pair is evaluated automatically; no new scene or script is needed.
3. Re-run the audit (`tools/phase9_audit/`) to refresh the static columns.

## 7. Known limits of this design

- Elevation limits are prototype defaults, not measured mechanical limits.
- The turret mounts only on a chassis that has `TURRET_MOUNT_ANCHOR`; the anchor's rotation is assumed identity (checked by the test, not by the code).
- `TurretMount3D` does not perform collision or sweep checks at runtime; those are static audit results (see the matrix doc).
- Muzzle positions for turret_03 and turret_04 are provisional.

## 8. turret_10 remediation options (decision deferred)

turret_10 bore is 4.9° off the azimuth axis because its muzzle is 12 cm off centre. Options, none applied in Phase 9:

| Option | Trade-off |
|---|---|
| A. Add a measured `bore_yaw_offset_deg` to its catalog entry | Makes the mount aim correctly; hides an asset defect behind data; must be approved |
| B. Re-export turret_10 with the muzzle on the centreline | Clean; requires an asset task (outside Phase 9 scope) |
| C. Keep FAIL and exclude turret_10 from the roster | Safest for the ten-tank plan until A or B is decided |
