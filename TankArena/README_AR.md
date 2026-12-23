# Tank Arena — دليل التشغيل

لعبة قتال دبابات ثنائية الأبعاد بمنظور علوي (Top-Down) بمحرك **Godot 4.7.2** ولغة GDScript.

## التشغيل السريع

1. افتح Godot 4.7.2 (Standard).
2. اختر **Import** ثم حدد `D:\TANK_ARENA_\TankArena\project.godot`.
3. اضغط **F5** (أو زر التشغيل). المشهد الرئيسي هو `res://scenes/main/Main.tscn`.

بديل من سطر الأوامر:
```
D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe --path D:\TANK_ARENA_\TankArena
```

## التحكم

| الإجراء | الكمبيوتر | الهاتف |
|---|---|---|
| الحركة | W A S D أو الأسهم | العصا اليسرى |
| التصويب | مؤشر الماوس | العصا اليمنى |
| الإطلاق | الزر الأيسر أو المسافة | زر النار أو العصا اليمنى (إطلاق تلقائي) |
| تبديل السلاح | Q / E / Tab | الزر الأزرق |
| إيقاف مؤقت | Esc أو P | الزاوية العلوية اليسرى |

> أزرار اللمس تظهر تلقائيًا على أجهزة اللمس. على الكمبيوتر يمكن إظهارها من الإعدادات ← «أزرار اللمس: دائمًا».

## المحتوى

- 10 مراحل في منطقتين (غابات 1–5، قاعدة عسكرية 6–10)، الزعماء في المرحلتين 5 و10.
- 3 أسلحة: المدفع القياسي (ذخيرة ∞)، الرشاش السريع، المدفع الثقيل — تُشترى من «التطويرات».
- 5 ترقيات: صحة قصوى، قوة النيران، سرعة الإطلاق، سرعة الحركة، الدرع (3 مستويات لكل منها).
- 6 التقاطات: صحة، ذخيرة، درع، عملة، جوهرة، تعزيز إطلاق.
- الحفظ تلقائي في `user://tank_arena_save.json` (Windows: `%APPDATA%\Godot\app_userdata\Tank Arena\`).

## الاختبارات

```
D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path D:\TANK_ARENA_\TankArena res://tests/TestRunner.tscn
```
يجب أن ينتهي بـ `TESTS PASSED: 360  FAILED: 0` ورمز خروج 0.

لقطات الشاشة الحقيقية (تتطلب نافذة عرض):
```
D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe --path D:\TANK_ARENA_\TankArena res://tests/ScreenshotRunner.tscn
```
تُحفظ في `TankArena/docs/screenshots/`.

## التصدير

المخرجات جاهزة في `exports/`:
- `exports/windows/TankArena.exe` + `TankArena.pck`
- `exports/android/TankArena-debug.apk` و`TankArena-release.apk`

لإعادة التصدير من الطرفية:
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" D:/TANK_ARENA_/TankArena/exports/windows/TankArena.exe
Godot_v4.7.2-stable_win64_console.exe --headless --path . --export-release "Android" D:/TANK_ARENA_/TankArena/exports/android/TankArena-release.apk
```
تنبيهات:
- قوالب Windows مربوطة بمسار `D:/TANK_ARENA_/tools/godot_templates/...` داخل `export_presets.cfg` (Custom Template). إن نُقل المشروع فعدّل المسارين.
- تصدير Android يحتاج `export/android/java_sdk_path = D:/TANK_ARENA_/tools/jdk17/jdk-17.0.21.1+2` في إعدادات Godot (Preferences ← Export ← Android).
- مفتاح التوقيع الحالي (`tools/tankarena-release.keystore`، كلمة المرور `tankarena`) **تطويري** ومكتوب في `export_presets.cfg`؛ أنشئ مفتاح نشر خاصًا قبل Google Play.

## الأصول (حزمة v2) واستبدال الباقي

- الصور الحالية أغلبها من حزمة `Tank_Arena_Assets_v2.zip` (123 أصلًا مدموجًا): دبابات بطبقتين جسم (4 اتجاهات: `assets/sprites/tanks/hulls/<key>_<E|S|W|N>.png` 48×48) + برج (8 اتجاهات: `assets/sprites/tanks/turrets/<key>_<E|SE|S|SW|W|NW|N|NE>.png` 80×80 مع مركز الدوران في المنتصف)، صناديق وبراميل، أشجار وصخور، مبانٍ، التقاطات وأيقونات، انفجار 6 إطارات، مقذوفات.
- تفاصيل العقد والتحويلات: `docs/ASSET_PIPELINE.md`، `docs/ASSET_MANIFEST.json` (152 أصلًا)، و`docs/ASSET_AUDIT_V2_REPORT.md`.
- ما زال مؤقتًا: أطلس الأرضيات، أطلس الجدران، 4 إطارات وميض فوهة، 5 عناصر UI لمس، الأصوات.
- لاستبدال أي أصل: ضع الملف بنفس الاسم والمسار والمقاس داخل `TankArena/assets/` ثم شغّل الاختبارات واللقطات.

القواعد العامة: PNG شفافة، Pixel Art (تصغير/تكبير Nearest)، منظور علوي، الدبابة متجهة للأعلى عند دوران 0.

## بنية المشروع

```
project.godot
scenes/        مشاهد اللعبة (main, player, enemies, projectiles, destructibles, pickups, levels, ui, effects)
scripts/       core (autoloads) | data (Catalog وResources) | combat | player | enemies | world | effects | ui
resources/levels/level_01.json ... level_10.json
assets/        sprites | tilesets | ui | audio | fonts   (مؤقتة)
tests/         TestRunner + ScreenshotRunner
docs/          التصميم والتوثيق والـManifest واللقطات
exports/       مخرجات البناء
```
