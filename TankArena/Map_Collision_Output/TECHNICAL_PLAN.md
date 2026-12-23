# خطة تقنية — نظام التصادم لـ 10 خرائط Tank Arena

## نظرة عامة على المشروع
- محرك: Godot 4.7.2 (GL Compatibility، الجاذبية = 0، Top-Down)
- مسار المشروع: `D:\TANK_ARENA_\TankArena`
-unnable Godot: `D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe`
- مدخلات: 10 صور PNG بحجم 1672×941 في `D:\TANK_ARENA_\Map\extracted\TankArena_Maps_10\`
- مخرجات: `D:\TANK_ARENA_\TankArena\Map_Collision_Output\Map_01..Map_10\`

## طبقات التصادم الموجودة (لا تُعدّل)
| الطبقة | الاسم | القناع |
|--------|-------|--------|
| 1 | world | `MASK_WORLD` = 1 << 0 |
| 2 | player | `MASK_PLAYER` = 1 << 1 |
| 3 | enemy | `MASK_ENEMY` = 1 << 2 |
| 4 | destructible | `MASK_DESTRUCTIBLE` = 1 << 3 |

## DSB릭터 الدبابة (للاختبار فقط)
- مشهد: `res://scenes/player/PlayerTank.tscn`
- نوع: CharacterBody2D مع CircleShape2D نصف قطر 18 بكسل
- طبقة التصادم: MASK_PLAYER (الطبقة 2)
- قناع التصادم: MASK_WORLD | MASK_ENEMY | MASK_DESTRUCTIBLE
- السرعة: ~170 بكسل/ثانية، حركة عبر `move_and_slide()`

## خط أنابيب التصادم (لكل خريطة)
1. **التحليل (ANALYZE):** قراءة الصورة الأصلية بتكامل، استخدام OpenCV + Pillow للكشف عن الألوان والأشكال
2. **التقسيم (SEGMENT):** إنتاج أقنعة منفصلة لكل فئة (عقبات، ماء، أشجار، صخور، جدران، منحدرات، أرض قابلة للعبور)
3. **توليد البيانات (GENERATE):** تحويل الأقنعة إلى مضللات مبسطة (폴يجونات) بتنسيق Godot
4. **إنشاء مشهد Godot:** StaticBody2D مع CollisionPolygon2D لكل عائق، Sprite2D للخلفية
5. **الاختبار داخل المحرك:** تحميل المشهد في Godot، تحريك الدبابة، اختبار العوائق
6. **الإصلاح والإعادة:** تصحيح المضللات الفاشلة وإعادة الاختبار
7. **التوثيق:** تقرير اختبار + README_AR.md + صور إثبات

## تصنيفات الكائنات (لكل خريطة)
- **محظور/صلب:** أشجار (الجذع فقط)، صخور، جدران حجرية، أطلال مبانٍ، منحدرات
- **م앙ع تضاريس:** ماء عميق، بحيرات، أنهار (ما عدا أسفل الجسور)
- **قابلة للعبور:** عشب، طرق ترابية، حقول مفتوحة، زهور صغيرة
- **خاصة:** جسور (سطح قابل للعبور، ماء تحتها محظور)، مباني مهدمة (مداخل مفتوحة)، حفر انفجارات (قابلة للعبور افتراضياً)

## تنسيق الإخراج لكل خريطة
```
Map_Collision_Output/Map_XX/
  Source/Map_XX.png
  Masks/obstacle_mask.png, water_mask.png, trees_mask.png, rocks_mask.png,
        walls_mask.png, cliffs_mask.png, traversable_mask.png, final_collision_mask.png
  Collision/Map_XX_Collision.tscn, collision_data.json
  Testing/Map_XX_Test.tscn, test_report.md, godot_test.log, movement_test.png, blocked_collision_test.png
  Preview/collision_overlay.png
  README_AR.md
```

## ألوان القناع النهائي (متسقة عبر كل الخرائط)
- أحمر: عوائق صلبة
- أزرق: ماء محظور
- برتقالي: تضاريس خاصة/مناطق خطرة
- أخضر: أرض قابلة للعبور

## تسلسل المعالجة
Map_01 → تحليل → تقسيم → توليد → مشهد Godot → اختبار دبابة → اختبار عوائق → إصلاح → إعادة اختبار → حفظ → إغلاق → Map_02 → ... → Map_10 → تقرير رئيسي

## أدوات
- Python 3.14.5 + Pillow + OpenCV (opencv-python-headless 5.1.0.95)
- GDScript لإنشاء مشاهد Godot
- Godot 4.7.2 Console للاختبار داخل المحرك

## قواعد السلامة
- لا تعديل على ملفات المشروع الأصلية
- لا تعديل على مشاهد اللاعب أو سكريبتات اللعب
- كل العمل الجديد معزول في `Map_Collision_Output`
- لا إنشاء خرائط بديلة إذا كان المصدر موجوداً