# Tank Arena - Original 10 Map References

These files are the original visual reference images of the 10 Tank Arena maps.
They are reference art for rebuilding the maps and their collisions in Godot.
They are not ready-to-import scenes. They contain no collision shapes, no TileMap
data, and no Godot `.import` files.

## Contents

Folder: `TankArena/assets/map_references/original_maps/`

| Map | File | Size (bytes) | Dimensions |
| --- | --- | --- | --- |
| Map_01 - Lake_Island | `Map_01_Lake_Island.png` | 3352264 | 1672 x 941 |
| Map_02 - Open_Meadow_Ruins | `Map_02_Open_Meadow_Ruins.png` | 3094884 | 1672 x 941 |
| Map_03 - River_Gorge_Bridge | `Map_03_River_Gorge_Bridge.png` | 3393799 | 1672 x 941 |
| Map_04 - Impact_Crater_Field | `Map_04_Impact_Crater_Field.png` | 3374997 | 1672 x 941 |
| Map_05 - River_Twin_Bridges | `Map_05_River_Twin_Bridges.png` | 3281692 | 1672 x 941 |
| Map_06 - Open_Grassland_No_Props | `Map_06_Open_Grassland_No_Props.png` | 3263828 | 1672 x 941 |
| Map_07 - Forest_Stream_Bridge | `Map_07_Forest_Stream_Bridge.png` | 3405040 | 1672 x 941 |
| Map_08 - Ruined_Stone_Building | `Map_08_Ruined_Stone_Building.png` | 3488776 | 1672 x 941 |
| Map_09 - Multi_Crater_Battlefield | `Map_09_Multi_Crater_Battlefield.png` | 3553425 | 1672 x 941 |
| Map_10 - River_Crossing_Props | `Map_10_River_Crossing_Props.png` | 3450843 | 1672 x 941 |

Total: 10 PNG images, 33659548 bytes (about 32.10 MiB).
All images are 1672 x 941 pixels.

Also included: `README_AR.txt` (original Arabic readme from the map pack).

## Rules for these files

- Every image is byte-identical to the source file. SHA-256 is in
  `TankArena/docs/MAP_REFERENCES_MANIFEST.json`.
- Do not resize, recompress, or rename these images when you use them.
- Copy or import them into the Godot project as needed. Do not move the
  originals out of this reference folder.
- These images are visual references only. Collision, masks, and TileMap work
  must be done in a separate task.
- Do not use the older files under `TankArena/Map_Collision_Output/Map_XX/Source/`
  as originals. Those copies have different SHA-256 values.

## Files

- `TankArena/docs/MAP_REFERENCES_MANIFEST.json`: map names, image names,
  GitHub paths, file sizes, dimensions, SHA-256, short descriptions, and file
  role (original).
- `TankArena/docs/MAP_REFERENCES_README.md`: this file.
