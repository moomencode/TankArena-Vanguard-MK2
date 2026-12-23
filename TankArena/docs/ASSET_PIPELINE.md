# ASSET PIPELINE — Tank Arena

## الحالة الحالية

- **حزمة v2 من صاحب المشروع** وصلت (`Tank_Arena_Assets_v2.zip`) وفُحصت بالكامل (`reports/ASSET_AUDIT_V2_REPORT.md`).
- **123 ملفًا من v2 دُمجت** في `TankArena/assets/` بمقاسات اللعبة (Nearest).
- **27 أصلًا ما زال Placeholder**: أطلس الأرضيات، أطلس الجدران، 4 إطارات وميض فوهة، 5 عناصر UI، 16 ملف صوتي. (انظر `docs/ASSET_MANIFEST.json`).
- **43 ملفًا من v2 لم تُدمج** لأنها «محتاج إصلاح» (بلاطات غير Seamless، شرائط أنيميشن غير نظيفة، شظايا كبيرة).
- المصدر غير المعدَّل: `../source_assets/v2_original/Tank_Arena_Assets_v2/`، ونسخة احتياطية للأصول المؤقتة القديمة في `../source_assets/placeholders_backup/`.

## عقد الأصول الحالي

### الدبابات — نظام طبقتين (جسم + برج)

المسارات (أسماء ثابتة):
- الجسم: `assets/sprites/tanks/hulls/<tank_key>_<E|S|W|N>.png` — كانفس 48×48، المحتوى 44px في المنتصف، تصغير 0.25 Nearest من 192×192.
- البرج: `assets/sprites/tanks/turrets/<tank_key>_<E|SE|S|SW|W|NW|N|NE>.png` — كانفس 80×80، **Pivot (مركز الدوران) عند (40,40)**. الترتيب clockwise من الشرق وفق زاوية الشاشة (0°=شرق، 90°=جنوب).
- المفاتيح: `tank_player`, `tank_normal`, `tank_fast`, `tank_heavy`, `tank_ranged`, `tank_boss_warlord`, `tank_boss_titan`.
- الألوان: اللاعب أخضر، عادي أحمر، سريع أصفر، ثقيل رمادي، بعيد المدى بنفسجي، أمير الحرب أزرق، التايتن أحمر.
- الصورة المركّبة القديمة `assets/sprites/tanks/.../tank_*.png` (48×48، متجهة للأعلى) بقيت محدّثة وتُستخدم في القوائم.

**استبدال صورة جسم أو برج:** ضع PNG بنفس الاسم/المقاس (48×48 للجسم، 80×80 للبرج مع Pivot في المنتصف) — أو عدّل الجدولين `HULL_DIRS` و`TURRET_DIRS` والدوال `tank_hull()/tank_turret()` في `scripts/core/asset_registry.gd`.

كيف يعمل المحرك: `TankBase.setup_tank_art(key, scale)` ينشئ `Sprite` (الجسم) و`Turret` (البرج). كل إطار يُحدَّد من زاوية الاتجاه: البرج 8 اتجاهات `floor((deg+22.5)/45)%8`، الجسم 4 اتجاهات `floor((deg+45)/90)%4` (مع هامش 0.01°). اللاعب يأخذ الزاوية من `aim_dir`، والأعداء من دوران الجسم. الجسم والبرج يُبقيان مستقيمين عبر عكس دوران العقدة `rotation = -rotation`.

### بقية الأصول المدمجة (v2 → مسار اللعبة)

| مسار اللعبة | كانفس | المصدر v2 | ملاحظة |
|---|---|---|---|
| sprites/props/crates/crate_wood.png | 44×44 | prop_004 | صندوق خشب |
| sprites/props/crates/crate_metal.png | 44×44 | prop_005 | صندوق معدن |
| sprites/props/barrels/barrel_red.png | 36×46 | prop_009 | برميل أحمر |
| sprites/props/barrels/barrel_blue.png | 36×46 | prop_008 | برميل أزرق |
| sprites/environment/trees/tree_forest.png | 56×70 | nature_003 | شجرة عريضة |
| sprites/environment/trees/tree_pine.png | 48×62 | nature_004 | صنوبر |
| sprites/environment/rocks/rock_big.png | 54×42 | nature_009 | صخرة كبيرة |
| sprites/environment/rocks/rock_small.png | 34×28 | nature_014 | صخرة صغيرة |
| sprites/buildings/building_hq.png | 96×96 | building_001 | مقر قيادة |
| sprites/buildings/building_barracks.png | 96×96 | building_004 | ثكنة/مخبأ |
| sprites/buildings/watchtower.png | 80×110 | building_003 | برج مراقبة |
| sprites/pickups/pickup_health.png | 30×30 | pickup_008 | قلب |
| sprites/pickups/pickup_ammo.png | 30×30 | pickup_007 | رصاصات |
| sprites/pickups/pickup_shield.png | 30×30 | pickup_005 | درع |
| sprites/pickups/pickup_coin.png | 30×30 | pickup_004 | نجمة |
| sprites/pickups/pickup_gem.png | 30×30 | pickup_010 | جوهرة خضراء |
| sprites/pickups/pickup_boost.png | 30×30 | pickup_013 | جركن وقود |
| ui/icon_health.png, icon_shield.png, icon_ammo.png, icon_coin.png | 22×22 | pickup_008/005/007/004 | أيقونات HUD |
| sprites/effects/explosion_0..5.png | 64×64 | effect_003..008 | سلسلة: توهج 0-3 + دخان 4-5 (مُركّبة) |
| sprites/projectiles/shell_player.png | 14×24 | projectile_005 | كرة نار، دُوّرت 90° CCW لتتجه للأعلى |
| sprites/projectiles/shell_rapid.png | 12×22 | projectile_013 | بلازما زرقاء، 90° CCW |
| sprites/projectiles/shell_heavy.png | 18×30 | projectile_007 | كرة نار كبيرة، 90° CCW |
| sprites/projectiles/shell_enemy.png | 14×22 | projectile_011 | صاروخ أزرق، مُحاذى بـPCA (16.7° CCW) |
| sprites/projectiles/shell_boss.png | 22×22 | projectile_012 | وميض شعاعي (بلا اتجاه) |

قاعدة كل التحويلات: قص bbox → إزالة شظايا الغبار الصغيرة (موثقة في `integration_map.json`) → تصغير Nearest → توسيط على كانفس أبعاده هي أبعاد العرض في اللعبة (Sprites تُرسم بمقياس 1.0 بينما `visual_scale` يخص تكبير الأعداء/الزعماء).

### الأصول التي ما زالت Placeholder (لا تستبدلها بأصول «محتاج إصلاح»)

- `assets/tilesets/terrain/terrain_atlas.png` (4×3 بلاطات 48px) و`assets/tilesets/walls/walls_atlas.png` (2×1 بلاطات 48px). بلاطات v2 ليست Seamless وبها هامش شفاف 8px.
- `assets/sprites/effects/muzzle_0..3.png` (20/24/28/32px).
- `assets/ui/joystick_base.png` (128×128)، `joystick_knob.png` (56×56)، `btn_fire.png` و`btn_weapon.png` (88×88)، `crosshair.png` (32×32).
- `assets/audio/*.wav` (16 ملفًا).

## استبدال صورة/صوت لاحقًا

1. ضع الملف في نفس المسار (لواجهة القائمة/الخط/الصوت لا يحتاج كودًا).
2. عند إضافة صور دبابات جديدة عدّل المسارات في `AssetRegistry`.
3. شغّل:
```
GODOT="/d/Tools/Godot/Godot_4.7.2/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . res://tests/TestRunner.tscn
"$GODOT" --path . res://tests/ScreenshotRunner.tscn
```
4. من جذر مساحة العمل: `python tools/make_manifest.py` لتحديث `docs/ASSET_MANIFEST.json/.csv`.

## فلتر الاستيراد

Godot لا يوفّر خيار Filter داخل استيراد PNG. Nearest مفروض عبر:
- إعداد المشروع `rendering/textures/canvas_textures/default_texture_filter = 0` (Nearest).
- `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` على كل عقد Sprites وTileMapLayers.
- كل التصغير/التدوير في سكربتات الدمج تم بـ Nearest Neighbor.

## أدوات التوليد والدمج

| الأداة | الوظيفة |
|---|---|
| `tools/make_placeholders.py` | Placeholder PNG (ما زال مستخدمًا للأصول غير المدمجة) |
| `tools/make_audio.py` | Placeholder WAV |
| `tools/make_levels.py` | ملفات المراحل JSON |
| `tools/analyze_v2.py` / `analyze_turrets_v2.py` / `turret_pivot_v2.py` | فحص حزمة v2: إحصاءات، شظايا، اتجاهات، Pivot، Contact Sheets |
| `tools/integrate_v2.py` | إنتاج ملفات اللعبة من v2 + `integration_map.json` |
| `tools/make_v2_report.py` | توليد `reports/ASSET_AUDIT_V2_REPORT.md` |
| `tools/make_manifest.py` | تحديث Manifest |
| `tools/make_integrated_sheet.py` | Contact Sheet للصور النهائية |
