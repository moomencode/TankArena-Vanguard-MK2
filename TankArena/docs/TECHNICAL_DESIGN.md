# TECHNICAL DESIGN — Tank Arena

## 1. الإعدادات العامة

- Godot 4.7.2 Stable، GDScript مع Type Hints، Renderer `gl_compatibility`، فيزياء 2D بجاذبية صفر.
- Viewport منطقي 960×540، `window/stretch/mode = canvas_items`، `aspect = expand` ⇒ الواجهة مرنة على 16:9 و20:9 دون قص.
- `handheld/orientation = 4` (sensor landscape).
- فلتر النسيج الافتراضي Nearest للحفاظ على Pixel Art.
- حفظ: JSON نصي في `user://tank_arena_save.json`.

## 2. Autoloads (بهذا الترتيب)

| الاسم | الملف | الدور |
|---|---|---|
| SaveManager | `scripts/core/save_manager.gd` | تحميل/حفظ/تعقيم البيانات، العملات، الترقيات، الأسلحة، النتائج، الإعدادات، نسخة احتياطية ومعالجة التلف |
| Loc | `scripts/core/loc.gd` | قاموس نصوص عربي/إنجليزي + إشارة تغيير اللغة |
| GameState | `scripts/core/game_state.gd` | ثوابت الطبقات، Input Map برمجيًا، المرحلة الحالية، إشارة التنقل بين الشاشات |
| AudioManager | `scripts/core/audio_manager.gd` | باصات Music/SFX، موسيقى واحدة متزامنة، مجمّع 8 مشغلات مؤثرات، تكرار WAV |

## 3. طبقات التصادم (GameState)

| الطبقة | الاسم | Bit |
|---|---|---|
| 1 | world (جدران، ماء، أشجار، صخور، مبانٍ) | 1 |
| 2 | player | 2 |
| 3 | enemy | 4 |
| 4 | destructible (صناديق/براميل) | 8 |
| 5 | player_shot | 16 |
| 6 | enemy_shot | 32 |
| 7 | pickup | 64 |

- Player: layer 2، mask 1|3|4.
- Enemy: layer 3، mask 1|2|3|4.
- Projectile: Area2D، layer 5 أو 6، mask (عالم + هدف الفريق الآخر + قابل للتدمير).
- Pickup: Area2D، layer 7، mask 2.

## 4. المشاهد والسيناريوهات

- `Main` (`scripts/core/main.gd`): يملك `UILayer` (layer 5)، `PopupLayer` (layer 20)، `WorldHost` (`PROCESS_MODE_PAUSABLE`!) ويعالج التنقل والإيقاف والنتائج. `get_window().theme` يُضبط من `UiKit.make_theme()`.
- `LevelRoot`: يقرأ JSON المرحلة ويبني:
  - `GroundLayer`, `PathOverlayLayer`, `StaticObstacleLayer`: TileMapLayer بمجموعة بلاطات تُبنى في الكود من أطلس (48×48).
  - `Entities`: Node2D بـ`y_sort_enabled=true` (لاعب، أعداء، صناديق/براميل، أشجار/صخور/مبانٍ، التقاطات).
  - `Walls`: StaticBody2D واحدة تضم مستطيلات الجدران/المباني ودوائر الأشجار/الصخور (أحجام الدمج الأفقي للجدران والماء).
  - `Waves`: حالتها داخل `LevelRoot._process` (متوافقة مع الإيقاف المؤقت، بلا Timers).
  - `AStarGrid2D` 24×15 خلية حجم 48، `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`، تُعلَّم الخلايا المغلقة وتُحرَّر عند تدمير صندوق/برميل.
- `PlayerTank` (CharacterBody2D): يرث `TankBase`. يقرأ الترقيات من SaveManager في `_ready`، يبني قائمة الأسلحة المتاحة، يحرك بـ`move_and_slide()`، يدوّر بـ`rotate_toward` نحو `aim_dir.angle() + PI/2` (الصورة متجهة للأعلى).
- `EnemyTank` (CharacterBody2D) يرث `TankBase`: بيانات `EnemyData`، حالة `idle/chase/attack/retreat`، مسار يُحدَّث كل 0.55 ث أو عند تحرك الهدف >72px، كشف بالمدى + Raycast على MASK_WORLD، هجمات الزعيم `_boss_process` (Fan/Charge/Phase 2).
- `Projectile` (Area2D): `Projectile.fire(parent, pos, dir, cfg)` ينشئ من `Projectile.tscn`، يتحرك في `_physics_process`، `body_entered` ⇒ `_hit` مرة واحدة (`_spent`)، ينفذ `apply_damage(amount, team, pos, kind)` على الهدف أو يتوقف عند الجدار، ويستدعي `Combat.explode` للأسلحة الانفجارية.
- `Destructible` (StaticBody2D): `configure(kind, variant, level)`، يحمل علَم `dead` لمنع أي ضرر/مكافأة/انفجار مكرر.
- `Pickup` (Area2D): يراقب طبقة اللاعب، `collected_flag` يمنع الالتقاط المزدوج، عمر 30 ثانية.
- `Explosion` (Node2D): يبدّل إطارات `AssetRegistry.FRAMES`.
- `HUD` (CanvasLayer 10): يبني كل عناصره برمجيًا؛ أزرار اللمس تُدار في `_input` بأقاليم لمس (عصا يسرى في النصف الأيسر، عصا يمنى قرب مركزها، زر نار/سلاح/إيقاف بمستطيلات) لأجل دعم اللمس المتعدد دون الاعتماد على محاكاة الماوس. `NOTIFICATION_WM_WINDOW_FOCUS_OUT` و`NOTIFICATION_PAUSED` يمسحان كل اللمسات.

## 5. Combat (منطق مشترك)

- `TankBase.apply_damage`: يرفض إن كان ميتًا/غير نشط، `Combat.teams_hostile(from_team, team)` (neutral يضر الجميع)، يطبق `(1 - armor)` ثم `_modify_damage` (درع اللاعب 60%)، يرسل `health_changed` و`damaged`، ويستدعي `die()` عند الصفر (تعطيل الطبقات والتصادم، إخفاء الصورة، `_on_death()`، إشارة `died`).
- `Combat.explode(origin, pos, radius, damage, team, exclude_ids)`: استعلام شكل دائرة على طبقات 2|3|4، بدون تكرار، يستدعي `apply_damage(..., "explosion")`، يعيد عدد المتضررين.
- `Combat.pick_weighted`: اختيار عشوائي بأوزان.
- تسلسل التدمير: `_destroy` تضع `dead=true`، تعزل الطبقة بـ`set_deferred`، تنفذ الانفجار (استعلام متزامن يستثني الذات بالمعرّف)، ثم `queue_free`. السلسلة آمنة لأن أي برميل ثانٍ يرى `dead` فورًا.

## 6. البيانات

- `Catalog` (`scripts/data/catalog.gd`): كل أرقام التوازن (أسلحة، أعداء، ترقيات، التقاطات، أوزان الإسقاط).
- `WeaponData` و`EnemyData`: Resources صغيرة تُبنى عبر `Catalog.make_weapon/make_enemy`.
- `resources/levels/level_XX.json`: id، اسم عربي/إنجليزي، biome، objective، reward، مضاعفات الصحة/الضرر، tutorial، grid (15 صفًا × 24 حرفًا)، waves.
- رموز الشبكة: `#` جدار، `W` ماء، `T` شجرة، `R` صخرة، `S` مبنى 2×2، `C` صندوق، `B` برميل، `P` بداية اللاعب، `e` ظهور عدو، `b` ظهور زعيم، `~` مسار ترابي، `D` بقعة أرض، `.` أرض عادية.

## 7. الإيقاف والنتائج

- `Main._pause_game()` يوقف الشجرة (`get_tree().paused = true`) ويضيف `PauseMenu` على `PopupLayer` (ALWAYS). `WorldHost` قابل للإيقاف فيتجمّد اللعب بينما تعمل القوائم.
- `Main._on_level_completed`: يستأنف ثم يوقف الشجرة، يسجل النتيجة في SaveManager (يمنح العملات مرة واحدة عند أول إكمال ويفتح التالية)، ثم يضيف `VictoryScreen` بعد استدعاء `setup` قبل الإضافة.
- `Main._on_level_failed`: يعرض `DefeatScreen`.
- `LevelRoot` ينهي المرحلة عند فراغ `alive_enemies` وآخر موجة، أو بفشل بعد 0.9 ث من موت اللاعب.

## 8. الأصول

- `AssetRegistry` (`scripts/core/asset_registry.gd`): جداول `SPRITES`, `FRAMES`, `TILESETS`, `AUDIO`, فهارس `TILE_*`، مسارات الخطوط. إضافة صنف جديد = سطر في الجدول.

## 9. الاختبار والتصدير

- `tests/TestRunner.tscn`: 12 مجموعة اختبار (360 تحقق)، ملف حفظ معزول، رمز خروج 0/1.
- `tests/ScreenshotRunner.tscn`: يشغّل `Main` الحقيقي ويلتقط Viewport.
- `export_presets.cfg`: Windows Desktop (Custom Templates في `tools/godot_templates`) وAndroid (arm64-v8a، package `com.tankarena.game`، minSdk 24، targetSdk 36، صلاحيات افتراضية فقط بلا إنترنت/تخزين).

## 10. قرارات تقنية موثقة

- `Area2D.monitorable = false` عطّل اكتشاف الأجسام في Godot 4.7 على حاويات المشروع ⇒ أُزيل من Projectile وPickup (اكتُشف بالاختبار).
- HUD LTR إجباري لأن RTL يعكس مراسي عناصر التحكم الفيزيائية.
- لا SceneTree Timers في منطق الموجات أو موت الأعداء (استخدمنا مؤقت `_process` في `LevelRoot` و`create_timer(..., false)` قابل للإيقاف) لضمان سلوك صحيح مع الإيقاف.
- VictoryScreen يحتاج `setup()` قبل `add_child`.
