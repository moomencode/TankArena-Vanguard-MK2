# PHASE 9 — Asset Compatibility Matrix (Chassis × Turret)

**Branch:** `agent/phase-9-3d-tank-integration-20261223` (base `4a33de8`)
**Engine:** Godot 4.7.2.stable.official.ed1daf0bf (real runtime used for all runtime columns)
**Scope:** Task A of Phase 9. Read-only audit of the GLB assets. No original GLB was modified.

## 0. How to read this document

Every criterion in the matrix decomposes into a **chassis-side** part and a **turret-side** part. The combined
result for a pair is the *worst* of the parts (FAIL > WARN > PASS). Three sources feed the result:

| Source | Meaning |
|---|---|
| **S** — static geometry audit | Python GLB parser (`tools/phase9_audit/`), world-space vertices with full node-transform chain. Raw: `docs/evidence/phase9/geometry_audit_*.json` |
| **R** — runtime mount test | Real Godot 4.7.2 headless run mounting each pair through `TurretMount3D`. 121 pairs. Raw: `docs/evidence/phase9/compat_matrix_runtime_raw.log` |
| **D** — design rule | Thresholds listed in §4 |

Nothing here is a gameplay or balance judgement.

## 1. Mount standard (verified, not assumed)

| Item | Measured value | Source |
|---|---|---|
| Anchor node `TURRET_MOUNT_ANCHOR` | local `(0, 1.94, 0)`, identity rotation, present in **all 11 chassis** | S, R |
| Mount interface subtree (`TURRET_MOUNT_INTERFACE`) | pedestal r ≤ 1.12 m, y 1.84 – 1.94 | S |
| Interface fingerprint, standard 10 chassis | `7974ee0a032d43` — **identical** on all ten | S |
| Heavy Rev02 interface | no separate interface meshes; its deck under the base has the **same height histogram** as the standard pedestal (2,528 verts under the base footprint, identical heights) | S |
| Turret base radius (production) | **0.862 m** measured (manifest says 0.85 m, marked PROVISIONAL in source) | S |
| Chassis hull forward | **+Z** (lamp lenses z ≈ +2.35…+2.71; rear hull nodes z ≈ −1.4…−2.8) | S |
| Production weapon forward | **−Z** (10 of 10) | S |
| Temporary enemy turret weapon forward | **+Z** | S |

## 2. Chassis-side evaluation (11 chassis)

Keep-out rules from `CHASSIS_MANIFEST.json` (`VMK2-TMI-1`): **A** = nothing above the anchor plane within r < 1.15 m; **B** = reserved turret sweep volume r < 1.60 m, y > 2.00 m. Sweep = chassis body vertices above the anchor plane that lie inside the turret's per-height envelope (2 cm bins) for each of the 11 turrets.

| Chassis | Anchor | Pedestal / base fit | Keep-out A (vertices) | Keep-out B (vertices) | Turret sweep hits (max over 11 turrets) | Hull max y (m) | Forward | Chassis status |
|---|---|---|---:|---:|---:|---:|---|---|
| Chassis_01_Light | PASS | PASS | 0 | 0 | 0 | 1.885 | +Z | **PASS** |
| Chassis_02_Medium | PASS | PASS | 0 | 0 | 0 | 2.090 | +Z | **PASS** |
| Chassis_03_Heavy | PASS | PASS | 0 | 0 | 0 | 1.945 | +Z | **PASS** |
| Chassis_04_Assault | PASS | PASS | 0 | 0 | 0 | 1.931 | +Z | **PASS** |
| Chassis_05_Defender | PASS | PASS | 0 | 0 | 0 | 2.020 | +Z | **PASS** |
| Chassis_06_Mobile | PASS | PASS | 0 | 0 | 0 | 1.883 | +Z | **PASS** |
| Chassis_07_Artillery_Style | PASS | PASS | 0 | 0 | 0 | 2.200 | +Z | **PASS** |
| Chassis_08_Amphibious | PASS | PASS | 0 | 0 | 0 | 1.908 | +Z | **PASS** |
| Chassis_09_Stealth | PASS | PASS | 0 | 0 | 0 | 1.894 | +Z | **PASS** |
| Chassis_10_Support | PASS | PASS | 0 | 0 | 0 | 2.215 | +Z | **PASS** |
| Vanguard_Heavy_Chassis_Revision_02 | PASS | **WARN** — no separate interface node (geometry equivalent, see §1) | 0 | **96** — hull geometry above y = 2.00 m inside r < 1.60 m (outside the 0.862 m base footprint and outside every turret's sweep envelope) | 0 | 2.056 | +Z | **WARN** |

Notes:
- The mount interface is identical across the ten standard chassis, so **chassis choice does not change the turret-to-hull fit** for them.
- Rev02 is not rejected: the 96 keep-out-B vertices never enter any turret's sweep envelope, but the reserved volume is not clean and must be reviewed by the asset owner before Rev02 is used with a turret.
- Tall hulls (Artillery 2.200 m, Support 2.215 m) stay below the sweep height of every production turret, so no sweep hit was recorded.

## 3. Turret-side evaluation (11 turrets)

Pivot checks use the **weapon-subtree centroid** (all meshes under `Weapon_Elevation_Pivot`) against the pivot height. "Axis yaw" is the angle of the principal axis of that subtree from the Z axis. "Centroid x" is its lateral offset.

| Turret | Weapon fwd | Base R (m) | Azimuth pivot | Elevation pivot (turret root) | Centroid Δy vs pivot (m) | Axis yaw (°) | Centroid x (m) | Muzzle tip (turret root, m) | Hierarchy under pivots | Static status | Runtime (R) |
|---|---|---:|---|---|---:|---:|---:|---|---|---|---|
| turret_01 Dual Heavy MG | −Z | 0.862 | (0, 0.16, 0) | (0, 0.52, −0.5) | +0.003 | 0.2 | 0.000 | (0.000, 0.521, −1.710) | Housing → Azimuth; Barrels/Main → Elevation | **PASS** | PASS |
| turret_02 Rotary Minigun | −Z | 0.862 | (0, 0.16, 0) | (0, 0.47, −0.42) | +0.014 | 14.9 | +0.153 | (0.000, 0.471, −1.820) | same | **WARN** — mass offset 15 cm, bore on axis | PASS |
| turret_03 Multi Rocket Launcher | −Z (marginal) | 0.862 | (0, 0.16, 0) | (0, 0.82, 0) | +0.074 | pitch 26.4 | +0.002 | (0.003, 0.821, −0.476) | Launcher pods under Elevation | **WARN** — forward ambiguous (|z−| 0.476 vs |z+| 0.460), pivot 7 cm low | PASS |
| turret_04 Guided Missile Launcher | −Z (unconfirmed tube axis) | 0.862 | (0, 0.16, 0) | (0, 0.49, 0) | +0.003 | axis on X | +0.001 | (0.000, 0.490, −1.260) | Pods under Elevation | **WARN** — launch tube axis not confirmed; muzzle provisional | PASS |
| turret_05 Autocannon | −Z | 0.862 | (0, 0.16, 0) | (0, 0.46, −0.45) | −0.012 | 0.1 | +0.001 | (0.000, 0.463, −2.200) | same | **PASS** | PASS |
| turret_06 Grenade Launcher | −Z | 0.862 | (0, 0.16, 0) | (0, 0.58, −0.62) | +0.017 | 21.3 | +0.193 | (0.000, 0.586, −1.615) | same | **WARN** — asymmetric tubes | PASS |
| turret_07 Anti-Air | −Z | 0.862 | (0, 0.16, 0) | (0, 1.01, 0) | −0.000 | 0.1 | +0.001 | (0.000, 1.011, −1.580) | same | **PASS** | PASS |
| turret_08 Railgun | −Z | 0.862 | (0, 0.16, 0) | (0, 0.46, −0.40) | 0.000 | 0.1 | +0.007 | (0.000, 0.460, −2.200) | same | **PASS** | PASS |
| turret_09 Smart Twin Autocannon | −Z | 0.862 | (0, 0.16, 0) | (0, 0.46, −0.40) | −0.004 | 0.1 | +0.001 | (0.000, 0.463, −1.950) | same | **PASS** | PASS |
| turret_10 Hybrid Weapon | −Z | 0.862 | (0, 0.16, 0) | (0, 0.50, −0.46) | +0.007 | 13.0 | −0.049 | (**−0.120**, 0.503, −1.860) | same | **WARN** — muzzle 12 cm off centre | **FAIL** — bore 4.9° off azimuth axis (see §5) |
| Temporary enemy turret | **+Z** | 1.020 (own ring) | none (root rotates) | (0, 0.64, 1.28), rest rotation 4.0° about X | — | — | — | (0.000, 0.836, 4.534) | Ring under root; cannon under Enemy_Cannon_Pivot | **WARN** — base floats 15 mm above anchor plane; trunnion ~0.20 m below bore line | PASS (after elevation-sign fix, §5) |

Pivot-node transform correction (Phase 8B said "identity"): **rotations are identity**, but the pivot nodes carry
**translations** (Azimuth (0, 0.16, 0); Weapon_Elevation (0, 0.36, −0.5) relative to Azimuth). The geometry is **not**
baked into the root without pivots: each mesh is owned by the subtree shown in the Hierarchy column.

Player tank (`assets/player_tank/tank-arena-vanguard-mk2.glb`): `Turret_Pivot` (0, 1.94, 0) and `Cannon_Pivot` (0, 0.64, 1.28, rest rotation 4.0° about X). Its hull front and barrel both point +Z, consistent with the chassis convention. It is a single integrated model, not one of the ten chassis, so it is **not** part of the chassis × turret grid.

## 4. Design rules used for PASS / WARN / FAIL

| Criterion | PASS | WARN | FAIL |
|---|---|---|---|
| Mount anchor alignment | anchor at (0, 1.94, 0) ±5 mm, base origin = anchor | — | anchor missing or offset |
| Base / ring fit | base radius ≤ pedestal/ring outer radius and base seats on the mount plane | base seats on a different-geometry deck | base overhangs or floats > 20 mm |
| Chassis interference | keep-out A = 0, sweep hits = 0, keep-out B = 0 | keep-out B > 0 with no sweep hit | keep-out A > 0 or any sweep hit |
| Forward orientation | weapon forward maps to +Z after mount correction | forward marginal / ambiguous | cannot be determined |
| Rotation pivot | azimuth axis through base centre ±5 mm | — | off-axis |
| Elevation pivot | centroid Δy ≤ 0.02 m and bore on centreline | 0.02–0.08 m or off-axis mass | > 0.08 m |
| Muzzle | tip on centreline ±20 mm | tip off-centre or provisional | not determinable |
| Runtime articulation (R) | all 7 checks in §5 within tolerance | — | any check fails |

## 5. Runtime evidence (R)

Run: `godot --headless --path . --script res://tests/phase9_3d/phase9_3d_compat_matrix.gd`
Result: **pairs = 121, passed = 110, failed = 11** (`docs/evidence/phase9/compat_matrix_runtime_raw.log`).

Each pair checks: anchor error, base origin error, rest bore forward error, azimuth tracking over a 360° sweep (24 steps), elevation pitch change for +10°, elevation-pivot drift, chassis unchanged.

Two findings from the runtime run changed the result:

1. **Temporary turret elevation sign (bug, fixed).** A +Z-facing model raised by a positive X rotation lowers its barrel (+10° commanded → −10° observed). `TurretMount3D` now derives the sign from the weapon-forward direction. A dedicated test verifies the temporary model raises by +10°.
2. **turret_10 bore offset (real geometry, not fixed).** The muzzle sits 0.12 m off the turret centreline, so the bore is 4.9° off the azimuth axis for every chassis. Its status is therefore **FAIL** (11 of 11 pairs). Options are listed in `PHASE9_TURRET_MOUNT_DESIGN.md` §8. Nothing was hidden by a calibration offset.

## 6. Combined result grid (11 chassis × 11 turrets)

Legend: **P** = PASS, **W** = WARN, **F** = FAIL. Columns: turret_01 … turret_10, Temp.

| Chassis \ Turret | 01 | 02 | 03 | 04 | 05 | 06 | 07 | 08 | 09 | 10 | Temp |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| Chassis_01_Light | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_02_Medium | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_03_Heavy | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_04_Assault | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_05_Defender | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_06_Mobile | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_07_Artillery_Style | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_08_Amphibious | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_09_Stealth | P | W | W | W | P | W | P | P | P | **F** | W |
| Chassis_10_Support | P | W | W | W | P | W | P | P | P | **F** | W |
| Heavy Rev02 | W | W | W | W | W | W | W | W | W | **F** | W |

Summary: **PASS 50 · WARN 60 · FAIL 11** (of 121). Runtime articulation: **110/121 PASS**.

Interpretation: the ten standard chassis are interchangeable with respect to the mount; the turret set, not the chassis, drives the result. Only turret_01, turret_05, turret_07, turret_08 and turret_09 are clean on both static and runtime evidence.

## 7. Pivot and weapon-hierarchy evidence (per turret, summarised)

- Azimuth pivot = turret base centre on the vertical axis (x = 0, z = 0): **all 10 production turrets PASS**.
- Elevation pivot on the bore line (|Δy| ≤ 0.02 m): turret_01, 02, 04, 05, 06, 07, 08, 09, 10 PASS on height; turret_03 is 7.4 cm low.
- Geometry ownership: `Mount_Base` under `Turret_Root`; `Turret_Housing*` under `Azimuth_Pivot`; `Main_Weapon`, `Weapon_Barrels*`, `Additional_Details*` under `Weapon_Elevation_Pivot`. Verified by subtree membership in the audit.

## 8. Not verified / limits

- Mechanical elevation limits are not in the source assets. Prototype defaults are −8° to +20° and are labelled PROVISIONAL in code.
- turret_03 and turret_04 muzzle points are provisional (tube-level inspection not performed).
- No visual judgement of model quality, materials or animation was made.
- `Chassis_Collection_Master.glb` is referenced by the chassis manifest but is absent from the repository. It was not invented or used.
