# AGENTS.md — تعليمات الوكلاء العاملين على Tank Arena

## قواعد أساسية

- المحرك: **Godot 4.7.2 Stable** (GDScript فقط). لا تُرقِّ المحرك ولا تغيّر Renderer عن `gl_compatibility` بلا سبب مُختبر.
- لا تعدّل ولا تحذف `D:\TANK_ARENA_\source_assets\original` ولا `Tank_Arena_Asset_Sheets.zip`.
- كل ملفات اللعبة داخل `TankArena/`. لا تستخدم أوامر حذف جماعية.
- بعد أي تعديل على الكود أو الموارد شغّل الاختبارات (أمر أدناه) وتأكد من `FAILED: 0` ورمز خروج 0.

## أوامر سريعة (من مجلد `TankArena`)

```
GODOT="/d/Tools/Godot/Godot_4.7.2/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . res://tests/TestRunner.tscn
"$GODOT" --path . res://tests/ScreenshotRunner.tscn
```

## أين تُعدَّل الأشياء

| ما تريد تغييره | المكان |
|---|---|
| مسارات الصور/الأصوات | `scripts/core/asset_registry.gd` |
| توازن الأسلحة/الأعداء/الترقيات/المكافآت | `scripts/data/catalog.gd` |
| مراحل الحملة | `tools/make_levels.py` ثم إعادة توليده (يكتب `resources/levels/level_XX.json`) أو تعديل JSON مباشرة |
| قواعد اللعب | `scripts/player`, `scripts/enemies`, `scripts/combat`, `scripts/world` |
| الواجهة | `scripts/ui/*` + `ui_kit.gd` |
| الحفظ | `scripts/core/save_manager.gd` (ارفع `SCHEMA_VERSION` عند تغيير الشكل) |
| النصوص والترجمة | `scripts/core/loc.gd` |
| إعداد التصدير | `export_presets.cfg` |

## معمارية سريعة

- Autoloads: `SaveManager` ثم `Loc` ثم `GameState` ثم `AudioManager` (بهذا الترتيب).
- `Main` يبدّل الشاشات عبر إشارة `GameState.request_screen` ويملك `LevelRoot` و`HUD` وشاشات النوافذ.
- `WorldHost` في `Main` مضبوط `PROCESS_MODE_PAUSABLE` — لا تغيّره؛ الإيقاف المؤقت يعتمد عليه.
- طبقات التصادم في `GameState.MASK_*`: 1 عالم، 2 لاعب، 3 عدو، 4 قابل للتدمير، 5 طلقات اللاعب، 6 طلقات الأعداء، 7 التقاطات.
- المقذوف `Area2D` (لا تضبط `monitorable=false` على Area2D تكتشف أجسامًا؛ يمنع ذلك الاكتشاف في Godot 4.7).
- لا تُغيّر `monitoring`/`collision_layer` مباشرة داخل إشارات الفيزياء؛ استخدم `set_deferred`.
- `AStarGrid2D` يُبنى في `LevelRoot._build_nav` ويُحدَّث عند تدمير العوائق (`on_destructible_removed`).
- الشاشات ذات `setup()` (مثل VictoryScreen) يجب استدعاء `setup` **قبل** `add_child` لأن `_ready` يبني العناصر.
- HUD يستخدم `layout_direction = LTR` عمدًا حتى تبقى العصا يسارًا وأزرار النار يمينًا في الواجهة العربية.

## إضافة صورة نهائية

1. ضع الملف في المسار نفسه المذكور في `docs/ASSET_MANIFEST.json` (مثلًا `assets/sprites/tanks/player/tank_player.png`).
2. تأكد من الأبعاد/الشفافية/الاتجاه (للأعلى) ثم حدّث `quality_status` في `docs/ASSET_MANIFEST.json` إلى `approved`.
3. شغّل الاختبارات و`ScreenshotRunner` وافحص اللقطات.

## قواعد الاختبار

- لا تخفِ فشلًا ولا تُضعف الفحوص. أصلح السبب.
- الاختبارات تستخدم ملف حفظ معزولًا (`user://test_save.json`) ولا تلمس تقدم اللاعب الحقيقي.
- `ScreenshotRunner` يستخدم `user://screenshot_save.json`.
