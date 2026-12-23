# Performance comparison — Vanguard_Heavy_Chassis_Revision_02

All numbers are measured in Godot 4.7.2 on the same PC, same scenes, before and after the chassis replacement.

## Isolated scene (ground + sun + one heavy tank, uncapped FPS)

| Metric | Before (Chassis_03_Heavy) | After (Revision 02) | Change |
|---|---:|---:|---:|
| Draw calls per frame | 755 | 209 | -72.3% |
| Mesh surfaces (chassis) | 303 | 21 | -93.1% |
| MeshInstance3D nodes (chassis) | 151 | 3 | -98.0% |
| Triangles (chassis) | 36996 | 46632 | 26.0% |
| Rendered primitives per frame | 87062 | 153794 | 76.6% |
| Scene nodes | 287 | 111 | -61.3% |
| FPS average (uncapped) | 211.0 | 224.4 | 6.4% |
| Process time (ms) | 60.62 | 41.78 | -31.1% |
| Video memory (MB) | 15.3 | 23.7 | 54.9% |

## Full integration scene (map + player + 10 enemies, windowed 1280x720)

| Metric | Before (Phase 4) | After (Rev02 heavy) | Change |
|---|---:|---:|---:|
| Draw calls per frame | 12783 | 11937 | -6.6% |
| Rendered primitives per frame | 1020241 | 1064851 | 4.4% |
| Scene nodes | 3805 | 3629 | -4.6% |
| FPS average (vsync, single run) | 52.4 | 50.1 | -4.4% |
| Process time (ms) | 58.03 | 61.44 | 5.9% |
| Physics time (ms) | 4.01 | 3.94 | -1.7% |
| Video memory (MB) | 32.6 | 41.0 | 25.8% |

Notes:
- Windowed FPS is limited by vsync and varies between runs by about +/-5%; the isolated benchmark (vsync off) is the stable FPS figure.
- Rendered primitives went up because the refined chassis has ~26% more triangles (9,636 added detail triangles) and they are drawn in both the main and the shadow pass.
- Video memory went up by the 256x256 PBR textures (28 embedded PNGs, 2.0 MB source, 6.06 MB total GLB).
- Draw calls went down because 303 chassis surfaces were merged to 21 surfaces (hull 11 + left gear 5 + right gear 5).
