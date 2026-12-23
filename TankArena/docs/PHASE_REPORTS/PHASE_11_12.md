# Phase 11–12 — الصقل والاختبار والتصدير

- **لقطات حقيقية**: `tests/ScreenshotRunner.tscn` ينتج 10 صور 960×540 في `docs/screenshots/`، واستُخدمت لفحص بصري وإصلاحات (انظر Phase 7–10).
- **الاختبار الآلي**: `TestRunner.tscn` = 360 تحقق ناجح، 0 فاشل، تغطية: البيانات/المشاهد، الحركة والجدران، المقذوفات والضرر، الأعداء والملاحة، التدمير والسلسلة، الالتقاطات، الموجات والإكمال، الزعيم، بناء كل المراحل، الترقيات والأسلحة، الحفظ/التحميل/التلف، تدفق الشاشات والإيقاف/الفوز/الهزيمة، اللمس.
- **تصدير Windows**: نُزّلت قوالب 4.7.2 الرسمية (ملفا x86_64) إلى `tools/godot_templates` واستُخدمت كـCustom Template في `export_presets.cfg` ⇒ `exports/windows/TankArena.exe` + `TankArena.pck`. تشغيل `--headless --quit-after 120` ⇒ رمز خروج 0 بلا أخطاء. تم التأكد أن الـpck يضم ملفات المراحل 1..10 ولا يضم الاختبارات.
- **تصدير Android**: نُزّل OpenJDK 17 محمول إلى `tools/jdk17`، وضُبط مسار Java في إعدادات Godot مؤقتًا (مع نسخة احتياطية واسترجاع لاحق). أُنشئ مفتاح تطوير `tools/tankarena-release.keystore`، وأُضيفت مفاتيح keystore للإصدار في `export_presets.cfg` (لأن Godot 4.7 يتجاهل مفاتيح الإصدار القادمة من إعدادات المحرر عند التصدير من الطرفية). النتيجة: `TankArena-debug.apk` (29.0MB) و`TankArena-release.apk` (27.2MB)، موقّعان ومُتحقق منهما بـ`apksigner`، `aapt2`: com.tankarena.game، 1.0.0، minSdk 24، targetSdk 36، arm64-v8a.
- **قيد**: لا جهاز Android متصل ولا Emulator ⇒ لم يُختبر APK على جهاز.
