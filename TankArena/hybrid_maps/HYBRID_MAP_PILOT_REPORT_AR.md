# تقرير المهمة التالية — تدقيق المشروع + أول خريطة هجينة (Map_11_Hybrid_Pilot)

**التاريخ:** 2026-12-21  
**المحرك:** Godot 4.7.2 Stable (`gl_compatibility`)  
**نوع العمل:** تدقيق قراءة فقط + تنفيذ تجربة أول خريطة هجينة في مجلد معزول جديد `TankArena/hybrid_maps/`  
**لم يُعدَّل:** الخرائط العشر الأصلية، `Main.tscn`، `resources/levels/level_01..10.json`، مكتبة الأصول `asset_library/`، مجلد `items/`، أي سكربت لعب قائم. لا Commit ولا أوامر حذف.

---

## 1. الملخص التنفيذي

| البند | النتيجة |
|---|---|
| تدقيق المشروع | تم بالقراءة الفعلية للملفات |
| خريطة هجينة جديدة | `Map_11_Hybrid_Pilot` — صورة أرضية 1672×941 بمقياس 1.0 + 18 كائناً من مكتبة الأصول |
| اختبار Godot حقيقي (headless) | **29 ناجح / 0 فاشل** (رمز خروج 0) |
| اختبار Godot حقيقي (نافذة + لقطات) | **29 ناجح / 0 فاشل** (رمز خروج 0) + 6 لقطات PNG |
| ملفات المشروع الأصلية المعدّلة | 0 (توجد 34 تعديلاً قديماً سابقاً للمهمة، لم نلمسها) |

---

## 2. تدقيق المشروع (قراءة فقط)

### 2.1 الخرائط الموجودة
- **الحملة الفعلية (10 خرائط):** `resources/levels/level_01.json` … `level_10.json` — شبكة نصية 24×15، كل خلية 48 بكسل (`LevelRoot.CELL = 48`)، والعالم 1152×720 بكسل. الشاشة 960×540.
- **ملف اختباري إضافي:** `level_99_toolchain_test.json` + `scenes/levels/Map_Toolchain_Test.tscn` (غير مربوط بالقائمة).
- **خرائط التصادم العشر (مجلدات منفصلة):** `Map_Collision_Output/Map_01..Map_10/` — لكل خريطة `Source/Map_XX.png` (1672×941)، `Collision/collision_data.json`، `Collision/Map_XX_Collision.tscn` (StaticBody2D + CollisionPolygon2D + Sprite2D)، أقنعة `Masks/`، `Preview/`، `README_AR.md`.
- **تجربة سابقة غير مربوطة:** `experiments/map01_open_grassland/` (Map 01 قديمة بصورة + كائنات).
- **مخرجات جاهزة (PNG) لـ 10 صور خرائط في:** `D:\TANK_ARENA_\Map\` (عمل مراجعة سابق متوقف).

### 2.2 آلية تحميل الخرائط الحالية
```
Main.tscn (scripts/core/main.gd)
  └─ GameState.start_level(id)  [id 1..MAX_LEVEL=10]
       ├─ GameState.load_level_data(id) → res://resources/levels/level_XX.json
       └─ request_screen("level") → Main._start_level()
            └─ LevelRoot.tscn (scripts/world/level_root.gd)
                 ├─ _parse_grid()  ثم _build_layers()  (TileMapLayer: أرض/مسار/ضفة/جرف/جدران)
                 ├─ _build_map()   (يقرأ حروف الشبكة: # W K ~ D P e b C B T R S .)
                 ├─ _build_nav()   (AStarGrid2D)
                 └─ _spawn_player() + موجات أعداء
```
- **قائمة المراحل** `scripts/ui/level_select.gd`: حلقة ثابتة `range(1, 11)` + `SaveManager` (مفاتيح `level_%d`).
- **لا يوجد** في المشروع الحالي `MapRegistry` ولا `MapData` ولا Loader موحّد للخرائط.
- **لا توجد** ربط بين `Map_Collision_Output` أو `asset_library` بشاشات اللعب.

### 2.3 صيغ البيانات والسجلات الحالية
- `resources/levels/level_XX.json`: `{id, name_ar, name_en, biome, objective, reward, tutorial, grid[], waves[]}`.
- `Map_Collision_Output/maps_collision_manifest.json`: فهرس 10 خرائط (مسارات المشهد/الأقنعة/عدد المضلعات/نتيجة الاختبار).
- `Map_Collision_Output/Map_XX/Collision/collision_data.json`: `{map_id, source_file, dimensions, obstacle_polygons[][], water_polygons[][]}` بإحداثيات بكسل الصورة (أصل أعلى-يسار).
- `scripts/core/asset_registry.gd`: قاموس مفاتيح الصور/الأصوات → مسارات الملفات.
- `TankArena/ui/asset_manifest.json`, `docs/ASSET_MANIFEST.json`: فهارس أصول قديمة.
- **طبقات الفيزياء** من `project.godot` و`GameState`: 1 world، 2 player (القناع 13)، 3 enemy، 4 destructible (القناع 8)، 5 player_shot، 6 enemy_shot، 7 pickup. الدبابة: `CircleShape2D r=18`، سرعة 170.

### 2.4 مكتبة الأصول المكتملة
- `TankArena/asset_library/`: **66 مشهد `.tscn`** + `textures/` (66 PNG) + `asset_manifest.json` + `collision_presets.json` + `scripts/` (`asset_library_qa.gd`, `library_destructible.gd`, `qa_collision_overlay.gd`) + `Asset_Library_QA.tscn`.
- التصنيفات: صخور 10، أشجار 10، مبانٍ سليمة 14، مبانٍ مهدّمة 11، جدران سليمة 9، جدران مهدّمة 8، صناديق 2، براميل 2.
- `library_destructible.gd` يرث `scripts/world/destructible.gd` الأصلي (لا نظام تدمير مكرر).
- QA المكتبة السابق: 21/0 ناجح headless ونافذة، و66/66 فحص شفافية PASS.

### 2.5 الاختبارات الموجودة للخرائط/التصادم/التبديل/إعادة التحميل
- `tests/TestRunner.tscn` (`test_runner.gd`, 1452 سطر): اختبارات لعب/واجهة/حفظ/دبابات/مستويات — **لا يضم** اختباراً مخصصاً للخرائط العشر بصورها ولا للجسور/الأقواس، ولا اختبار تنظيف عند تبديل الخريطة.
- `Map_Collision_Output/MasterTest.tscn` (`master_test_controller.gd`): يختبر 10 خرائط التصادم فقط (نقاط حرة، مراكز مضلعات عوائق، مركز ماء، مسارات مستقيمة). النتيجة المسجلة في `master_test_log.txt`: **53 ناجح / 124 فاشل — كل الخرائط PARTIAL** (فشل اختبارات المسارات بسبب المضلعات المحدّبة الكبيرة).
- `TankArena_Maps_Integration_QA/`: مراجعة بصرية فقط (صور/قصّات) — غير مكتملة، لا نتائج Godot نهائية فيها.
- `asset_library/Asset_Library_QA.tscn`: 21 اختبار تصادم/فرز/تدمير حقيقية للمكتبة.

---

## 3. مخطط المعمارية الحالية

```
┌──────────────────────────── TankArena (Godot 4.7.2) ────────────────────────────┐
│ Main.tscn ── Main.gd                                                            │
│   ├─ GameState (autoload) ── load_level_data(id) ──► resources/levels/level_XX.json
│   │        MAX_LEVEL=10, MASK_* (1,2,4,8,16,32,64)                              │
│   ├─ LevelRoot.tscn ── LevelRoot.gd ──► TileMapLayers + entity scenes (grid 24×15)│
│   │        └─ PlayerTank.tscn / EnemyTank.tscn / Destructible.tscn / Pickup.tscn │
│   ├─ LevelSelect.tscn (1..10 صلبة) + SaveManager + Loc + AudioManager            │
│   └─ AssetRegistry ──► assets/sprites/... (أصول اللعب الأصلية)                    │
├──────────────────────────── غير مربوط باللعب ────────────────────────────────────┤
│ Map_Collision_Output/Map_01..10/ (صور 1672×941 + مضلعات تصادم + MasterTest PARTIAL)
│ experiments/map01_open_grassland/ (تجربة قديمة)                                  │
│ asset_library/ (66 مشهد + 66 صورة + إعدادات تصادم + QA 21/21)                    │
│ hybrid_maps/  ◄── جديد هذه المهمة (معزول تماماً)                                 │
└──────────────────────────────────────────────────────────────────────────────────┘
```

---

## 4. قائمة قبول Stage A (PASS / FAIL / NOT TESTED)

| المتطلب | الخرائط العشر الحالية | Map_11_Hybrid_Pilot (جديد) | الدليل |
|---|---|---|---|
| تصادم جذوع الأشجار فقط | **NOT TESTED** (اختبارات Map_Collision_Output لا تفحص الأشجار منفردة) | **PASS** | T20: الظل/التاج غير صلب، الجذع يوقف الدبابة عند y=732.5 (المتوقع 732.5)، والدبابة تسير تحت التاج بجانب الجذع |
| المداخل والفتحات والأقواس | **FAIL/PARTIAL** (لا اختبار عبور أقواس؛ فحص بصري سابق غير مكتمل) | **PASS** | T16/T17 قوس الجدار السليم من الجنوب للشمال ومن الشمال للجنوب (y 800→443 و522→879)؛ T18/T19 القوس المهدم (y 800→387 و505→918) |
| الحفر والمناطق المقيّدة | **NOT TESTED** (لا يوجد نظام حفر/مناطق مقيّدة في المشروع؛ الحفر في Map_04/09 مضلعات عوائق فقط) | **N/A** (لا حفر في هذه الخريطة) | تدقيق الكود |
| عبور الماء والجسور | الماء المحظور **PASS** في اختبارات التصادم؛ عبور الجسور **NOT TESTED** (تقرير Map_05 يذكر أن الجسور تحتاج تحققاً؛ خلايا `K` في LevelRoot قابلة للعبور بالتصميم بلا اختبار مخصص) | **N/A** (لا ماء/جسور) | `master_test_log.txt`, `MAPS_COLLISION_MASTER_REPORT_AR.md` |
| تبديل الخرائط وتنظيف إعادة التحميل | **NOT TESTED** (لا اختبار آلي مخصص) | **PASS** | T27 إزالة كاملة (العقد/الأجسام/مجموعة destructibles/استعلامات الفيزياء = 0)؛ T28 إعادة تحميل جديدة نظيفة (18 كائناً، 4 قابل للتدمير)؛ T29 المسارات القديمة سليمة |
| جاهزية Android | **NOT TESTED على جهاز** (APK Debug+Release مبنيان سابقاً؛ لا جهاز/محاكي/`adb devices` فارغ) | **NOT TESTED على Android** (اختُبر على Windows فقط) | `docs/PROJECT_STATUS.md` |

---

## 5. معمارية Stage B المقترحة (والمطبّق فعلياً في التجربة)

### 5.1 ما تم بناؤه (معزول وقابل لإعادة الاستخدام)
```
TankArena/hybrid_maps/
├─ map_registry.gd        class_name MapRegistry  → MAP_REGISTRY (11 مدخلاً)
│     Map_01..Map_10 : kind="legacy_grid" + level_id + level_file (وصف فقط، التحميل يبقى عبر GameState/LevelRoot)
│     Map_11_Hybrid_Pilot : kind="hybrid" + data + scene
├─ map_loader.gd          class_name MapLoader
│     list_map_ids(), get_entry(), is_hybrid(), legacy_level_id()
│     load_data(id)       → يقرأ JSON للخريطة الهجينة؛ وللقديمة يعيد الوصف فقط
│     instantiate(id)     → مشهد الخريطة الهجينة؛ وللقديمة يعيد null عمداً (لا Loader مكرر)
│     populate(root, id)  → Ground (Sprite2D) + Entities (y_sort) + نسخ مشاهد asset_library
│     unload_map(node)    → queue_free
├─ map_11_hybrid_pilot/
│   ├─ Map_11_Hybrid_Pilot.tscn + map_11_hybrid_pilot.gd (الجذر يبني كل شيء من MapData)
│   ├─ map_11_hybrid_pilot.json  (MapData: format/version/ground/spawn/camera/objects/road_paths)
│   └─ ground/Map_11_Hybrid_Ground.png  (نسخة من الصورة المرفقة — الأصل لم يُلمس)
└─ qa/
    ├─ Map_11_Hybrid_Pilot_QA.tscn + map_11_hybrid_qa.gd
    └─ results/ (نتائج وسجلات ولقطات)
```

### 5.2 شكل MapData (قابل لإعادة الاستخدام لكل الخرائط القادمة)
```json
{
 "format": "tank_arena.map_data", "version": 1, "kind": "hybrid",
 "map_id": "Map_11_Hybrid_Pilot",
 "ground": {"texture": "res://...", "source_size": [1672,941], "scale": 1.0, "world_size": [1672,941], "source_sha256": "..."},
 "player_spawn": {"position": [708,454]},
 "camera_limits": {"left":0,"top":0,"right":1672,"bottom":941},
 "collision_reference": {"world_layer":1,"player_layer":2,"player_mask":13,"destructible_layer":8},
 "objects": [{"name","asset","scene","class","position","scale","collision_layer","collision_mask","y_sort","role"}],
 "road_paths": {"main_west_to_east": [[x,y],...], ...}
}
```
- `road_paths` **بيانات مرجعية للاختبار فقط**؛ العبور ممكن لأن الطرق خالية من التصادم، لا لأن ملف المسارات يحرّك الدبابة.
- كائنات الصناديق/البراميل تستعمل مشاهد المكتبة التي ترث نظام `Destructible` الأصلي (`apply_damage`, `_destroy`, انفجار البرميل عبر `Combat.explode`)، ويُمرَّر جذر الخريطة كـ `level` لاستدعاء `on_destructible_removed`. لا يوجد نظام تدمير جديد.
- **التوافق الخلفي:** `MapRegistry` يصف الخرائط 1..10 دون تغيير مسار تحميلها؛ `MapLoader.instantiate("Map_01")` يعيد `null`؛ `GameState.load_level_data(1..10)` يعمل كما هو (مُختبر T1 و T29).

### 5.3 خارطة الطريق المقترحة لما بعد التجربة
1. إضافة `MapRegistry` الرسمي داخل `scripts/core/` لاحقاً واستدعاء `MapLoader.instantiate()` من `Main._start_level()` عند `kind=="hybrid"` فقط (مع إبقاء `LevelRoot` للخرائط الشبكية).
2. إضافة حقل `objective/waves/spawn_points` إلى MapData عند تحويل الخريطة إلى مرحلة لعب فعلية، وربط HUD/الكاميرا/الموجات عبر LevelRoot أو واجهة موحّدة.
3. ربط `Map_11` بقائمة المراحل في واجهة الاختيار (يتطلب قرار تصميم: عدد المراحل الحالي 10).
4. رفع `MAX_LEVEL` أو فصل "المعرّف النصي للخريطة" عن "رقم المرحلة" قبل إضافة خرائط هجينة للّعب.

---

## 6. الخريطة التجريبية Map_11_Hybrid_Pilot

- **الصورة الأرضية:** `Winding Dirt Roads Through Grassy Fields.png` (1672×941 RGB) نُسخت إلى `hybrid_maps/map_11_hybrid_pilot/ground/Map_11_Hybrid_Ground.png` (SHA-256 يبدأ بـ `7993973f99cede2d`)، الأصل في `.cloud-attachments` لم يُلمس.
- **المقياس:** **1.0** (بكسل الصورة = بكسل العالم). السبب: عرض الطريق الترابي في الصورة 70–120 بكسل والدبابة قطرها 36 (r=18)، فتسير داخل الطريق بأريحية؛ ونفس نظام إحداثيات `Map_Collision_Output` (1672×941). لا يوجد أي تكبير.
- **نقطة الظهور:** (708, 454) على الطريق الرئيسي (تم التحقق: خالية من التصادم r=18 و r=20).
- **حدود الكاميرا:** 0,0 → 1672,941.
- **الكائنات (18):** 4 صخور، 6 أشجار (فرز Y + تصادم جذع فقط)، مبنى قيادة سليم + مبنى سليم ثانٍ، جداران بقوس (`Wall_Intact_001` بمقياس 1.15، `Wall_Ruined_001` بمقياس 1.25 — المقياسان مطلوبان لمرور دائرة r=18 داخل فتحة القوس بهامش مريح)، صندوقان، برميلان متفجران. كلها على العشب وبعيدة عن الطرق (تحقق برمجي بمسافة ≥ 6–12 بكسل من قناع الطريق).
- **الطرق (5 مسارات مركزية مستخرجة آلياً من قناع لون الطريق):** الرئيسي غرب↔شرق (~1630 بكسل)، مدخل الشمال الغربي، مدخل الشمال الشرقي، فرع الجنوب الغربي، مخرج الغرب. أقل نصف عرض للطريق 24–30 بكسل > نصف قطر الدبابة 18.

### جداول مواقع الكائنات (إحداثيات العالم = بكسل الصورة)
| الاسم | الأصل | الموضع | المقياس |
|---|---|---|---|
| Rock_TopLeft | Rock_001 | (129.9, 185.8) | 0.50 |
| Tree_NW_1 | Tree_006 | (508.0, 190.0) | 0.42 |
| Tree_N_2 | Tree_001 | (1039.3, 215.0) | 0.36 |
| Tree_NE_1 | Tree_003 | (1480.0, 330.0) | 0.50 |
| Rock_TopRight | Rock_004 | (1575.1, 112.4) | 0.45 |
| Building_CommandBase | Building_CommandBase_Intact_001 | (780.0, 350.0) | 0.50 |
| Wall_Arch_Intact | Wall_Intact_001 | (560.0, 730.0) | 1.15 |
| Wall_Arch_Ruined | Wall_Ruined_001 | (900.0, 730.0) | 1.25 |
| Rock_BottomLeft | Rock_002 | (106.9, 899.4) | 0.50 |
| Rock_Right | Rock_006 | (1180.0, 800.0) | 0.50 |
| Tree_S_1 | Tree_004 | (650.0, 900.0) | 0.45 |
| Tree_SE_1 | Tree_008 | (1500.0, 760.0) | 0.50 |
| Tree_SE_2 | Tree_002 | (1570.9, 930.1) | 0.40 |
| Building_SE | Building_Intact_002 | (1330.0, 900.0) | 0.45 |
| Crate_1 | Crate_Wooden_001 | (1102.0, 565.0) | 0.16 |
| Crate_2 | Crate_Military_Ammo_001 | (1197.0, 585.0) | 0.16 |
| Barrel_1 | Barrel_Explosive_Red_001 | (1380.0, 570.0) | 0.16 |
| Barrel_2 | Barrel_Fuel_Blue_001 | (1288.9, 636.0) | 0.16 |

---

## 7. الملفات الجديدة/المتأثرة والمخاطر

### 7.1 ملفات جديدة (كلها جديدة، لا استبدال لأي ملف)
| المسار | الغرض |
|---|---|
| `TankArena/hybrid_maps/map_registry.gd` (+`.uid`) | سجل الخرائط الموحّد (11 مدخلاً) |
| `TankArena/hybrid_maps/map_loader.gd` (+`.uid`) | Loader الخرائط الهجينة + بيانات MapData |
| `TankArena/hybrid_maps/map_11_hybrid_pilot/map_11_hybrid_pilot.json` | MapData للخريطة |
| `TankArena/hybrid_maps/map_11_hybrid_pilot/Map_11_Hybrid_Pilot.tscn` | مشهد الخريطة |
| `TankArena/hybrid_maps/map_11_hybrid_pilot/map_11_hybrid_pilot.gd` (+`.uid`) | سكربت الجذر (يبني من MapData) |
| `TankArena/hybrid_maps/map_11_hybrid_pilot/ground/Map_11_Hybrid_Ground.png` (+`.import`) | صورة الأرض (نسخة) |
| `TankArena/hybrid_maps/qa/Map_11_Hybrid_Pilot_QA.tscn` | مشهد الاختبار |
| `TankArena/hybrid_maps/qa/map_11_hybrid_qa.gd` (+`.uid`) | 29 اختباراً + لقطات + تقرير JSON |
| `TankArena/hybrid_maps/HYBRID_MAP_PILOT_REPORT_AR.md` | هذا التقرير |
| `TankArena/hybrid_maps/qa/results/` | النتائج والسجلات واللقطات |
| `D:\TANK_ARENA_\Hybrid_Map_Pilot_Report\` | نسخة التقرير والأدلة للخارج |
| `D:\TANK_ARENA_\Hybrid_Map_Work\` | أدوات التخطيط/التحليل (Python) والمخرجات |

**ملفات معدّلة:** لا شيء. `git status` يظهر 34 ملفاً متتبعاً معدّلاً **سابقاً للمهمة** (صور/سكربتات من مراحل سابقة) — لم نلمسها. الملفات الجديدة تظهر كـ untracked فقط.

### 7.2 المخاطر
| الخطر | الأثر | التخفيف/الملاحظة |
|---|---|---|
| عرض فتحة قوس `Wall_Intact_001` = 45×المقياس | عند مقياس 0.85 كان هامش المرور 2.25 بكسل فقط وعلقت الدبابة | رُفع مقياس الجدار إلى 1.15 (فتحة 51.75 بكسل، نافذة مرور ~16 بكسل). لأي جدار قوس مستقبلاً: لا تستخدم أقل من 1.15 |
| قوس `Wall_Ruined_001` عريض فقط عند مقياس ≥ 1.05 | مستخدم 1.25 (تم اختباره باتجاهين) | موثق في التقرير |
| انفجار البرميل يدمّر صناديق/براميل قريبة (سلسلة) | في الاختبار: البرميل الأول دمّر البرميل الثاني ثم الصندوق الثاني (سلوك نظام `Combat.explode` الأصلي) | سلوك حقيقي مقصود وليس خطأ؛ موثق في T26 |
| الطرق ترسم فقط (بلا تصادم للأرض) | الدبابة تستطيع مغادرة الطريق للعشب | مقصود في التصميم الحالي (لا ماء/حواف) |
| لا نظام موجات/أهداف/لقطات في الخريطة الهجينة | Map_11 ليست مرحلة لعب كاملة بعد | تجربة بصرية/تصادم فقط؛ الربط باللعب خطوة Stage B التالية |
| تحكم أوتوماتيكي بثمانية اتجاهات | 4 عينات من 197 في T10 لمس فيها مركز الدبابة حافة الطريق المرسومة (أدنى نصف عرض 16.8 بكسل بدلاً من 18) دون أي عائق | الطريق هناك أضيق قليلاً؛ لا يؤثر على العبور |
| Android | لم يُختبر على جهاز | يحتاج جهاز/محاكي فعلي |

---

## 8. نتائج Godot الحقيقية (تشغيل فعلي في المحرك)

### 8.1 أوامر التشغيل
```
godot --headless --fixed-fps 60 --path TankArena res://hybrid_maps/qa/Map_11_Hybrid_Pilot_QA.tscn -- --auto --out <dir>
godot --path TankArena res://hybrid_maps/qa/Map_11_Hybrid_Pilot_QA.tscn -- --auto --out <dir>
```
- **headless:** `passed=29 failed=0` — رمز خروج 0.
- **نافذة (Windows):** `passed=29 failed=0` — رمز خروج 0 + 6 لقطات 960×540 محفوظة.

### 8.2 ملخص الاختبارات (كلها PASS)
| الاختبار | ما يثبته |
|---|---|
| T1 | السجل 11 مدخلاً؛ Map_01..10 تشير لملفات `level_XX.json` الموجودة وتصنيفها legacy |
| T2 | MapData صحيح، الأرض 1672×941، scale=1.00، upscaled=false، 18 كائناً، 5 مسارات |
| T3 | التحميل عبر Registry/Loader: Ground + Entities y_sort + 18 كائناً + 4 قابلة للتدمير + طبقات (عالم=1/قناع=0، قابل للتدمير=8) + اللاعب layer=2 mask=13 |
| T4 | 499 عينة دائرية r=18 على طول 5 مسارات: 0 اصطدام |
| T5 | نقطة الظهور خالية r=18 و r=20 |
| T6–T12 | قيادة الدبابة الحقيقية على الطرق: شرق 1627 بكسل (623 إطاراً)، غرب 1625، شمال غربي شمالاً 432 ثم جنوباً 427، شمال شرقي شمالاً 428، جنوب غربي جنوباً 450، مخرج الغرب 168 — كلها وصلت الهدف (خطأ ≤ 10.8 بكسل) |
| T13 | صخرة توقف الدبابة (y 34.2 مقابل أعلى المضلع 46.8) |
| T14 | مبنى القيادة يوقف الدبابة (توقف 609.0 = الحافة 627.0 − 18) |
| T15 | رصيف الجدار السليم يوقف الدبابة (417.8 = 435.8 − 18) |
| T16/T17 | قوس الجدار السليم يعبر جنوب→شمال (800→443) وشمال→جنوب (522→879) |
| T18/T19 | قوس الجدار المهدم يعبر جنوب→شمال (800→387) وشمال→جنوب (505→918) |
| T20 | التاج غير صلب، الجذع يوقف الدبابة (732.5 = المتوقع)، المرور بجانب الجذع تحت التاج ممكن |
| T21 | 6/6 أشجار y_sort=true داخل Entities y_sort؛ الدبابة في الخلف (y=715.3 < 760) وفي الأمام (y=797.3 > 760) — والإثبات البصري في اللقطتين |
| T22 | الصندوق والبرميل layer=8 (MASK_DESTRUCTIBLE)، mask=0، داخل مجموعة destructibles |
| T23/T24 | الصندوق يوقف الدبابة ثم بعد `apply_damage` يختفي (shape معطّل، العقدة محررة، استعلامات=0) والدبابة تمر (1053.5→1120.5) |
| T25/T26 | البرميل يوقف الدبابة ثم ينفجر ويختفي وتُطهَّر تصادماته والدبابة تمر (1417.8→1350.8)، مع سلسلة الانفجار الأصلية (البرميل الثاني ثم الصندوق الثاني) |
| T27 | الإزالة عبر Loader: الخريطة/Entities/اللاعب/الشجرة محررة، مجموعة destructibles 0→0، استعلامات الفيزياء عند الصخرة/الجذع/الصندوق = 0 |
| T28 | إعادة التحميل عبر Loader: 18 كائناً، 4 قابلة للتدمير، التصادمات عادت (صخرة 2، جذع 1)، عدّاد الإزالة=0 |
| T29 | `MapLoader.instantiate("Map_01") == null`، و`GameState.load_level_data(1..10)` كلها سليمة |

### 8.3 اللقطات (تمت مراجعتها بصرياً)
- `qa_map_overview_overlay.png`: الخريطة كاملة + خطوط التصادم الحمراء ظاهرة على الصخور/الأشجار/المبنى/الجدارين/الصناديق؛ الدبابة على الطريق عند الظهور؛ الطرق خالية تماماً من العوائق.
- `qa_walls_crates_overlay.png`: الجداران بالقوس مفتوحان والخطوط الحمراء على الأرصفة فقط؛ الصناديق والبراميل على العشب بعيداً عن الطريق.
- `qa_ysort_tank_behind_crown.png`: الدبابة تحت تاج الشجرة (التاج مرسوم فوقها).
- `qa_ysort_tank_in_front_of_tree.png`: الدبابة أسفل قاعدة الشجرة ومرسومة أمامها كاملة.
- `qa_gameplay_road_spawn.png`: منظور اللعب بدون Overlay — أرض AI + كائنات المكتبة متناسقة والمقياس مناسب.
- `qa_player_view_overlay.png`: منظور لاعب قريب مع Overlay على المبنى والجدران/الأقواس/الصناديق/الصخرة/الأشجار.

---

## 9. التوصية للمهمة التالية

**الخطوة التالية المقترحة:** تحويل `Map_11_Hybrid_Pilot` إلى مرحلة لعب فعلية عبر إضافة طبقة لعب رقيقة فوق MapData (نقاط ظهور الأعداء والموجات والهدف والمكافآت)، ثم ربط `MapLoader.instantiate()` في `Main._start_level()` للخرائط من نوع `hybrid` فقط مع إبقاء `LevelRoot` للخرائط الشبكية العشر، وإضافة مدخل Map_11 إلى القائمة بعد رفع `MAX_LEVEL` أو فصل معرّف الخريطة عن رقم المرحلة. قبل ذلك يُنصح باعتماد `MapRegistry`/`MapLoader` كواجهة رسمية ونقل نسختهما من `hybrid_maps/` إلى `scripts/core/` دون تغيير سلوك الخرائط العشر.

## 10. يحتاج مراجعة يدوية
- مقياس الجدارين (1.15 و1.25) ومواقع الكائنات: قرار فني/جمالي.
- هل تُعتمد سلاسل انفجار البراميل كما هي (تدمير البرميل الثاني والصندوق الثاني في هذا التوزيع) أم يُبعد أحدهما؟
- Map_11 ليست مربوطة باللعب بعد (لا موجات/أهداف) — الربط قرار للمهمة التالية.
- اختبار Android ما زال مطلوباً على جهاز حقيقي (لا جهاز/محاكي متاح).
