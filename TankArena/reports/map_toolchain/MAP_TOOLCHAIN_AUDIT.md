# MAP TOOLCHAIN AUDIT — Tank Arena

**التاريخ:** 19 ديسمبر 2026  
**المشروع:** Tank Arena — Godot 4.7.2 Stable  
**نطاق الفحص:** `D:\TANK_ARENA_\TankArena`

---

## 1. بنية مجلدات الخرائط والمشاهد

| المسار | النوع | المحتوى |
|--------|-------|---------|
| `scenes/levels/LevelRoot.tscn` | مشهد | مستوى واحد فقط — Node2D مع سكريبت `level_root.gd` |
| `resources/levels/level_01.json` … `level_10.json` | بيانات | 10 ملفات مرحلة بصيغة JSON |
| `assets/tilesets/terrain/` | أصول بلاط | أطلسات الأرض، الماء، الضفاف، الجروف |
| `assets/tilesets/walls/` | أصول بلاط | أطلس الجدران |
| `assets/sprites/` | أصول sprite | دبابات، قذائف، قابلة للتدمير، بيئة، مباني، ديكور، آثار |

لا يوجد مجلد `maps/` منفصل. جميع المراحل مخزنة كملفات JSON في `resources/levels/`.

---

## 2. ملفات `.tscn` المتعلقة بالمراحل

| الملف | المسار | ملاحظات |
|-------|--------|---------|
| `LevelRoot.tscn` | `scenes/levels/LevelRoot.tscn` | مشهد واحد فقط — Node2D بدون عقد TileMap مدمجة |
| `Main.tscn` | `scenes/main/Main.tscn` | scene الرئيسية — يدعو LevelRoot |

**لا توجد ملفات `.tscn` للمراحل الفردية.** كل مستوى يُنشأ برمجيًا من ملف JSON بواسطة `LevelRoot._build_map()`.

---

## 3. ملفات TileSet بصيغة `.tres` و `.res`

| النوع | عدد الملفات Found | المسارات |
|-------|------------------|----------|
| `.tres` (TileSet) | 0 | لا يوجد |
| `.res` (TileSet) | 0 | لا يوجد |

**TileSets تُنشأ برمجيًا** في `LevelRoot._make_tileset()` من أطلسات PNG، وليس كملفات `.tres` منفصلة.

---

## 4. نوع TileMap المستخدم

**يستخدم TileMapLayer (Godot 4.x)**، وليس TileMap القديم (Godot 3.x).

الطبقات المنشأة برمجيًا في `_build_layers()` (السطر 156-187 من `level_root.gd`):

| الطبقة | الاسم | tileset | الغرض |
|-------|-------|---------|-------|
| GroundLayer | `ground_layer` | terrain_atlas | الأرضية الأساسية تحت كل شيء |
| PathOverlayLayer | `overlay_layer` | terrain_atlas | الطرق الترابية ورمل القاعدة |
| ShoreLayer | `shore_layer` | water_bank_sheet | ضفاف الماء (16 قناع) |
| CliffLayer | `cliff_layer` | cliff_autotile_sheet | الجروف الصخرية ( autotile 16 قناع) |
| StaticObstacleLayer | `wall_layer` | walls_atlas | الجدران والماء (تصادم) |

---

## 5. أحجام البلاطات

| القيمة | التفاصيل |
|--------|-----------|
| `CELL` | 48 بكسل (معرّف في `level_root.gd` السطر 12) |
| `cols` | 24 عمود |
| `rows` | 15 صف |
| حجم العالم | 24 × 48 = 1152 عرض، 15 × 48 = 720 ارتفاع |

أحجام أطلسات البلاط من `asset_registry.gd` (السطر 127-132):

| tileset | المسار | cols | rows | tile |
|---------|--------|------|------|------|
| terrain | `assets/tilesets/terrain/terrain_atlas.png` | 4 | 8 | 48 |
| water_bank | `assets/tilesets/terrain/water_bank_sheet.png` | 4 | 4 | 48 |
| cliff | `assets/tilesets/terrain/cliff_autotile_sheet.png` | 4 | 4 | 48 |
| walls | `assets/tilesets/walls/walls_atlas.png` | 2 | 1 | 48 |

---

## 6. ملفات Sprite Sheets والأصول الأرضية

### أطلسات البلاط (tilesets)
| الملف | المسار | الأبعاد |
|-------|--------|---------|
| terrain_atlas.png | `assets/tilesets/terrain/terrain_atlas.png` | 192×384 (4×8 × 48px) |
| water_bank_sheet.png | `assets/tilesets/terrain/water_bank_sheet.png` | 192×192 (4×4 × 48px) |
| cliff_autotile_sheet.png | `assets/tilesets/terrain/cliff_autotile_sheet.png` | 192×192 (4×4 × 48px) |
| walls_atlas.png | `assets/tilesets/walls/walls_atlas.png` | 96×48 (2×1 × 48px) |

### ملفات بلاط منفردة (في `assets/tilesets/terrain/`)
- `dirt_01..04.png`، `grass_01..04.png`، `water_01.png`، `water_02.png`، `cliff_rock.png` — 48×48 كل منها
- `dirt_over_grass_sheet.png` — 192×192 (16 قناع autotile)
- `water_bank_N/E/S/W/NE/SE/SW/NW.png` — 8 ملفات ضفة منفردة 48×48

### أصناف Sprite (من `asset_registry.gd` SPRITES dictionary)
| الفئة | المفاتيح |
|-------|---------|
| trees | tree_forest, tree_pine, tree_big, tree_big_shadow |
| rocks | rock_big, rock_small, rock_cluster |
| buildings | building_hq, building_barracks, watchtower |
| crates | crate_wood, crate_metal |
| barrels | barrel_red, barrel_blue |
| bridges | bridge_full, bridge_post, bridge_tile |
| base props | base_gate, flag_red, hazard_stripe |
| decor | bush_a/b/c, bush_01/02/03, grass_tuft_01, pebbles_a/b, pebbles_01, tuft_a |
| effects | shadow_soft, glow, crater_0..2, explosion_0..9, muzzle_0..3 |

---

## 7. طبقات الأرض والجدران والديكور والتصادم

| الطبقة | النوع | التصادم | طريقة الإنشاء |
|-------|-------|---------|-------------|
| GroundLayer | TileMapLayer | لا | برمجيًا من grid JSON |
| PathOverlayLayer | TileMapLayer | لا | برمجيًا من grid JSON |
| ShoreLayer | TileMapLayer | لا | برمجيًا من grid JSON (قناع الضفة) |
| CliffLayer | TileMapLayer | لا (بصري فقط) | برمجيًا من grid JSON |
| StaticObstacleLayer | TileMapLayer | نعم (# و W) | برمجيًا من grid JSON |
| Walls body | StaticBody2D | نعم | مدمج كإطارات تصادم المستطيلات والدوائر |
| Ground decor | Node2D (Sprite2D) | لا (بعضها لديه Circle/Rect obstacles) |sprite individuales |
| Trees/Rocks | Sprite2D + CircleShape2D | نعم | `_add_circle_obstacle()` |
| Buildings | Sprite2D + RectangleShape2D | نعم | `_add_rect_obstacle()` |
| Crates/Barrels | Destructible scene | نعم | مشهد `Destructible.tscn` instance |

---

## 8. كيفية تخزين بيانات الخرائط

**بصيغة JSON** في `resources/levels/level_XX.json`.

مثال `level_01.json`:
```json
{
  "id": 1,
  "name_ar": "الوادي الأخضر",
  "name_en": "Green Valley",
  "biome": "forest",
  "objective": "waves",
  "reward": 60,
  "enemy_hp_mult": 1.0,
  "enemy_damage_mult": 1.0,
  "tutorial": ["hint_move", "hint_aim", "hint_fire", "hint_crates", "hint_clear"],
  "grid": [
    "########################",
    "#................WW....#",
    ...
  ],
  "waves": [...]
}
```

نظام الأحرف في grid:
| الرمز | المعنى | قابل للمشي | تصادم |
|-------|--------|-----------|-------|
| `#` | جدار/عائق صلب | لا | نعم |
| `W` | ماء | لا | نعم |
| `K` | جسر خشبي فوق الماء | نعم | لا |
| `~` | طريق ترابي | نعم | لا |
| `D` | رمل قاعدة | نعم | لا |
| `P` | نقطة بداية اللاعب | نعم | لا |
| `e` | نقطة ظهور عدو | نعم | لا |
| `b` | نقطة ظهور زعيم | نعم | لا |
| `C` | صندوق خشب/معدن (قابل للتدمير) | لا | نعم |
| `B` | برميل أحمر/أزرق (قابل للتدمير) | لا | نعم |
| `T` | شجرة | لا | نعم (Circle obstacle) |
| `R` | صخرة | لا | نعم (Circle obstacle) |
| `S` | مبنى (2×2 خلايا) | لا | نعم (Rect obstacle 92×84) |
| `.` | أرض فارغة مع ديكور خفيف | نعم | لا |

---

## 9. خرائط تستخدم رسومات منفصلة بدل TileMaps

**نعم.** جميع الديكورات (الأشجار، الصخور، المباني، الصناديق، البراميل، الجسور، الأكسثار) تُرسم كـ `Sprite2D` فردية تُضاف إلى عقد `decor_ground` أو `entities`، وليس كجزء من TileMapLayer.

البلاطات فقط (الأرض، الطريق، الضفة، الجرف، الجدار) تُستخدم عبر TileMapLayer.

---

## 10. هل الأصول الحالية كافية لإنشاء خريطة جديدة عالية التفاصيل؟

| الفئة | sufficiency | ملاحظات |
|-------|-------------|---------|
| Grass tiles | ✅ كافية | 4 بلاطات عشب + تراب + رمل + حجر |
| Water tiles | ✅ كافية | ماء عادي + عميق + 8 ملفات ضفة |
| Cliff tiles | ✅ كافية | Autotile 16 قناع + صخر سلس |
| Wall tiles | ✅ كافية | 2 بلاطة جدار |
| Trees | ⚠️ محدودة | tree_forest, tree_pine, tree_big فقط |
| Rocks | ⚠️ محدودة | rock_big, rock_small, rock_cluster فقط |
| Buildings | ⚠️ محدودة | building_hq, building_barracks, watchtower فقط |
| Crates/Barrels | ✅ كافية | crate_wood/metal, barrel_red/blue |
| Bridges | ✅ كافية | bridge_full (3 قطع), bridge_post, bridge_tile |
| Decor (bushes/pebbles/tufts) | ✅ كافية | bush_a/b/c, bush_01/02/03, pebbles_a/b, pebbles_01, grass_tuft_01, tuft_a |
| Effects (craters/explosions/shadows) | ✅ كافية | crater_0..2, explosion_0..9, shadow_soft |

**تقييم عام:** الأصول كافية لإنشاء خريطة اختبار واحدة (Vertical Slice) ولكنها محدودة لإنشاء 10 مراحل متنوعة عالية التفاصيل دون إضافة أصول جديدة.

---

## 11. ملخص المسارات المستخدمة في الكود

| المسار | الغرض |
|--------|-------|
| `res://scripts/world/level_root.gd` | المنطق الأساسي لبناء المستوى من JSON |
| `res://scripts/core/asset_registry.gd` | سجل الأصول (مسارات الصور، فهارس البلاط، أصوات) |
| `res://scripts/core/game_state.gd` | تحميل بيانات المرحلة (`load_level_data`) |
| `res://resources/levels/level_XX.json` | بيانات المراحل (grid، الأمواج، الأهداف) |
| `res://assets/tilesets/terrain/terrain_atlas.png` | أطلس الأرض الرئيسي |
| `res://assets/tilesets/terrain/water_bank_sheet.png` | أطلس ضفاف الماء |
| `res://assets/tilesets/terrain/cliff_autotile_sheet.png` | أطلس الجروف |
| `res://assets/tilesets/walls/walls_atlas.png` | أطلس الجدران |

---

## 12. قيود discovered

1. **لا يوجد ملف `.tscn` للمراحل الفردية** — جميع المستويات تُنشأ برمجيًا من JSON
2. **لا يوجد ملف `.tres` لـ TileSet** — تُنشأ TileSets برمجيًا في وقت التشغيل
3. **لا يوجد MCP Configuration** — لا توجد ملفات `.mcp` في مساحة العمل
4. **لا يوجد Godot TileMap MCP مثبت** — يحتاج إلى تثبيت من GitHub
5. **لا يوجد أداة رسم بيكسل مثبتة** (Pixelorama، Aseprite، إلخ غير متوفرة)
6. **الأصول محدودة للبناء المتعدد المراحل** — كافية لخريطة اختبار واحدة فقط

---

## 13. توصيات للمرحلة التالية (MCP Setup)

1. تثبيت `godot-tilemap-mcp` من `https://github.com/Ekaitzsegurola/godot-tilemap-mcp` خارج مجلد ملفات اللعبة
2. إعداد MCP server باستخدام مسار المشروع `D:\TANK_ARENA_\TankArena`
3. إضافة إعداد MCP إلى بيئة Kilo Code دون استبدال الإعدادات الحالية
4. التحقق من ظهور أدوات MCP (tilemap_doctor, list_tilemaps, inspect_tilemap, إلخ)
