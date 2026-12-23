# مسار عمل أصول البكسل آرت — Tank Arena

**التاريخ:** 19 ديسمبر 2026  
**المشروع:** Tank Arena — Godot 4.7.2 Stable  
**حجم البلاطة (Tile Size):** 48×48 بكسل  
**الأسلوب:** بكسل آرت علوي (Top-Down)، خلفية شفافة،prite يواجه الشمال عند دوران 0، نقطة المحور = المركز

---

## 1. حالة أداة الرسم (Pixelorama)

| البند | القيمة |
|-------|--------|
| Pixelorama مثبت؟ | ❌ غير مثبت |
| المسار المفحص | `C:\Program Files\Pixelorama`، `C:\Users\kh\AppData\Local\Pixelorama` |
| أمر `pixelorama` | غير موجود في PATH |
| أدوات بكسل آرت أخرى | غير متوفرة (ImageMagick، GIMP، Aseprite، LibreSprite غير مثبتة) |
| أداة التوليد الحالية | `tools/make_p0_assets.py` (باكسكيل مبرمج)، `tools/verify_p0_assets.py` |

**التوصية:** Pixelorama أداة مجانية ومفتوحة المصدر لرسم البكسل آرت. يمكن تثبيتها من https://orama-interactive.itch.io/pixelorama عند الحاجة للرسم اليدوي. حاليًا يتم توليد الأصول برمجيًا باستخدام بايثون (CC0-1.0، أصلي للمشروع).

---

## 2. جرد الأصول الحالية

### أطلسات البلاط (Tilesets) — 48×48 بكسل لكل بلاطة

| الملف | المسار | الأبعاد | المحتوى |
|-------|--------|---------|---------|
| terrain_atlas.png | `assets/tilesets/terrain/terrain_atlas.png` | 192×384 | 8 صفوف × 4 أعمدة: صف 0 عشب، صف 1 تراب/حجر قديم، صف 2 ماء/قديم، صفوف 3–6 Autotile، صف 7 جرف صخري |
| water_bank_sheet.png | `assets/tilesets/terrain/water_bank_sheet.png` | 192×192 | 4×4: 16 قناع ضفة ماء (تقاطعات جانبية وزوايا) |
| cliff_autotile_sheet.png | `assets/tilesets/terrain/cliff_autotile_sheet.png` | 192×192 | 4×4: 16 قناع جرف صخري |
| walls_atlas.png | `assets/tilesets/walls/walls_atlas.png` | 96×48 | 2×1: بلاطتين جدار |

### ملفات بلاط منفردة (tilesets/terrain/)
| الملف | الأبعاد | الاستخدام |
|-------|---------|-----------|
| grass_01..04.png | 48×48 Opaque | 4 بلاطات عشب Seamless |
| dirt_01..04.png | 48×48 Opaque | 4 بلاطات تراب Seamless |
| water_01.png, water_02.png | 48×48 Opaque | ماء فاتح/عميق Seamless |
| cliff_rock.png | 48×48 Opaque | صخرة جرف Seamless |
| dirt_over_grass_sheet.png | 192×192 | 16 بلاطة انتقال تراب-عشب (Autotile) |
| water_bank_N/E/S/W/NE/SE/SW/NW.png | 48×48 شفاف | 8 ملفات ضفة منفردة |

### أصناف Sprite (من asset_registry.gd)

| الفئة | المفاتيح | المقاسات التقريبية |
|-------|---------|------------------|
| أشجار | tree_forest, tree_pine, tree_big, tree_big_shadow | 72×84، 80×36 (ظل) |
| صخور | rock_big, rock_small, rock_cluster | متنوعة |
| مباني | building_hq, building_barracks, watchtower | متنوعة |
| صناديق | crate_wood, crate_metal | 48×48 |
| براميل | barrel_red, barrel_blue | 48×48 |
| جسور | bridge_full (144×48)، bridge_post (24×48)، bridge_tile | متنوعة |
| قاعدة | base_gate (160×120)، flag_red (48×64)، hazard_stripe (96×12) | متنوعة |
| ديكور | bush_a/b/c, bush_01/02/03, grass_tuft_01, pebbles_a/b, pebbles_01, tuft_a | 32×32 |
| آثار | crater_0..2 (48×48)، explosion_0..9 (128×128)، muzzle_0..3 (48×48)، shadow_soft, glow | متنوعة |
| واجهة | icon_*, joystick_*, btn_*, crosshair | 64×64، 160×160، 128×128، 80×80 |

---

## 3. تصنيف أصول الخريطة المطلوب

| الفئة | الأصول الحالية | الحالة | التوصية |
|-------|--------------|--------|---------|
| Ground Tiles | grass_01..04, dirt_01..04, water_01/02, cliff_rock | ✅ كافية | الحفاظ كما هو |
| Grass and Vegetation | grass_tuft_01, tuft_a, bush_a/b/c, bush_01/02/03 | ✅ كافية | يمكن إضافة أنواع أخرى لاحقًا |
| Roads and Paths | dirt_01..04, dirt_over_grass_sheet (Autotile) | ✅ كافية | طريق ترابي مع Autotile 16 قناع |
| Water and Rivers | water_01/02, water_bank_sheet + 8 ملفات ضفة منفردة | ✅ كافية | ماء مع ضفاف 16 قناع |
| Bridges | bridge_full (144×48), bridge_post (24×48), bridge_tile | ✅ كافية | كوبري خشبي 3 بلاطات |
| Walls and Barriers | walls_atlas (2 بلاطة) | ⚠️ محدودة | يمكن إضافة أنواع جدار إضافية لاحقًا |
| Military Buildings | building_hq, building_barracks, watchtower, base_gate | ✅ كافية | مبانٍ عسكرية أساسية |
| Defensive Structures | hazard_stripe, flag_red | ⚠️ محدودة | يمكن إضافة أبراج مراقبة، حواجز إضافية لاحقًا |
| Trees and Rocks | tree_forest, tree_pine, tree_big, rock_big, rock_small, rock_cluster | ✅ كافية | أشجار وصخور أساسية |
| Crates and Barrels | crate_wood, crate_metal, barrel_red, barrel_blue | ✅ كافية | صناديق وبراميل قابلة للتدمير |
| Destruction and Craters | crater_0..2, explosion_0..9 | ✅ كافية | آثار انفجار وحفر |
| Environmental Details | pebbles_a/b, pebbles_01, grass_tuft_01, shadow_soft, glow | ✅ كافية | تفاصيل بيئية وظلال |
| Shadows and Overlays | shadow_soft, glow | ✅ كافية | ظلال وتوهجات |

---

## 4. ترخيص الأصول

جميع الأصول الحالية أصلية للمشروع، مرخصة بـ **CC0-1.0** (ملكية المشروع، يُسمح بالاستخدام والتعديل والتوزيع التجاري بلا قيود). تم توليدها عبر `tools/make_p0_assets.py` دون استخدام أي صور من الإنترنت أو أدوات AI خارجية.

---

## 5. مسار العمل المقترح (Pipeline)

```
1. تصميم الخريطة في JSON (resources/levels/level_XX.json)
   ├── تحديد شبكة الخلايا (grid) بالأحرف
   ├── تحديد الأمواج (waves) والأعداء
   └── تحديد الأهداف والمكافآت

2. إنشاء/تعديل أطلسات البلاط (assets/tilesets/)
   ├── رسم بلاطات جديدة في Pixelorama (48×48)
   └── تجميعها في أطلسات (terrain_atlas, water_bank_sheet, إلخ)

3. تحديث AssetRegistry (scripts/core/asset_registry.gd)
   ├── إضافة مفاتيح Sprite جديدة
   └── إضافة مدخلات TILESETS للأطلسات الجديدة

4. إنشاء مشهد .tscn للخريطة (scenes/levels/Map_*.tscn)
   ├── طبقات TileMapLayer (Ground, Path, Shore, Cliff, Obstacle)
   └── موارد TileSet مضمنة أو خارجية (.tres)

5. اختبار باستخدام Godot
   ├── تحميل المشهد
   ├── التحقق من التصادم والحركة
   └── تشغيل الاختبارات الآلية

6. توثيق في تقارير (reports/map_toolchain/)
```

---

## 6. التوصيات الفنية

| البند | التوصية |
|-------|---------|
| حجم البلاطة | 48×48 بكسل (مطابق للكود الحالي) |
| خلفية البلاطات الأرضية | Opaque (بدون شفافية) |
| خلفية الديكور والأProps | شفافة (PNG مع Alpha) |
| محاذاةprites الأرضية | للأسفل في المنتصف |
| نمط التكرار | Seamless للبلاطات الأرضية والماء |
| نظام الألوان | متناسق مع أصول v2 الحالية (ألعاب ترابية خضراء عسكرية) |
| أداة الرسم المقترحة | Pixelorama (مجانًا، مفتوحة المصدر) |
| أداة التحقق | `tools/verify_p0_assets.py` للتحقق من المقاسات והתكرارية |

---

## 7. الملفات المرتبطة

| الملف | المسار |
|-------|---------|
| سجل الأصول | `scripts/core/asset_registry.gd` |
| منطق بناء الخريطة | `scripts/world/level_root.gd` |
| قائمة الأصول المطلوبة | `reports/NEEDED_ASSETS_LIST.md` |
| تراخيص أصول P0 | `reports/P0_ASSET_SOURCES_LICENSES.md` |
| تراخيص أصول P1 | `reports/P1_ASSET_SOURCES_LICENSES.md` |
| أداة توليد الأصول P0 | `tools/make_p0_assets.py` |
| أداة التحقق من الأصول P0 | `tools/verify_p0_assets.py` |
