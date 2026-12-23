# TEST PLAN — Tank Arena

## 1. الاختبار الآلي (إلزامي بعد كل تعديل)

```
GODOT="/d/Tools/Godot/Godot_4.7.2/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --headless --path . res://tests/TestRunner.tscn
```
معيار النجاح: `TESTS PASSED: N  FAILED: 0` ورمز الخروج 0.

المجموعات: resources_and_data، player_movement_walls، projectile_damage_rules، enemy_ai_and_death، destructibles، pickups، waves_and_level_completion، boss، all_levels_build، upgrades_and_weapons، save_load، main_flow_pause_victory_defeat، touch_controls.

تفاصيل الفحوص في `reports/TEST_RESULTS.md`.

## 2. الاختبار البصري

```
"$GODOT" --path . res://tests/ScreenshotRunner.tscn
```
يلتقط 10 لقطات 960×540 في `docs/screenshots/`: القائمة، اختيار المراحل، التطويرات، الإعدادات، لعب مستوى 1 مع أزرار اللمس، الإيقاف، الفوز، قتال الزعيم، الهزيمة، المرحلة 8 (منطقة القاعدة).

قائمة فحص اللقطات: وضوح العربية واتجاهها، عدم تراكب HUD مع التلميحات/شريط الزعيم، ظهور العصا يسارًا وأزرار النار يمينًا، ألوان شرائط الصحة، صحة نصوص الفوز/الهزيمة والمكافآت.

## 3. اختبار التصدير

| المخرج | الفحص |
|---|---|
| Windows exe | تشغيل `TankArena.exe --headless --quit-after 120` ورمز خروج 0 وبلا أخطاء سكربت؛ التأكد أن `.pck` يحتوي `level_01..10.json` ولا يحتوي `test_runner` |
| Android APK | `aapt2 dump badging` (package/version/minSdk/targetSdk/arm64-v8a) و`apksigner verify --print-certs` |

## 4. اختبار يدوي مطلوب على جهاز/كمبيوتر

- [ ] فتح المشروع في Godot 4.7.2 بلا أخطاء Import/Parse.
- [ ] لعب المرحلة 1 كاملة بالكمبيوتر (WASD + ماوس + إطلاق) وإكمالها.
- [ ] لعب مرحلة زعيم (5 أو 10) حتى الهزيمة.
- [ ] إيقاف مؤقت ← إعادة المرحلة ← استئناف، والعودة للقائمة الرئيسية.
- [ ] شراء ترقية وسلاح، ثم إغلاق اللعبة وإعادة فتحها والتأكد من استعادة التقدم.
- [ ] تبديل اللغة إلى English ثم العربية في الإعدادات.
- [ ] على هاتف Android: تثبيت APK، اختبار العصاتين مع إصبعين، الإطلاق، تبديل السلاح، الإيقاف بالزاوية، دوران الشاشة، نسبة 20:9، عدم بقاء أي عصا عالقة بعد رفع الإصبع أو تصغير التطبيق.
- [ ] قياس FPS على الهاتف (الهدف 60، البديل المقبول 30 ثابتًا).

## 5. اختبارات مقترحة للتوسعة

- اختبار إكمال كل مرحلة 1..10 بذكاء اصطناعي بسيط (Bot) لضمان القابلية للإنهاء.
- اختبار أداء لعدد 30 عدوًا و100 مقذوف.
- اختبار حفظ مع تغيير إصدار المخطط (Migration).
