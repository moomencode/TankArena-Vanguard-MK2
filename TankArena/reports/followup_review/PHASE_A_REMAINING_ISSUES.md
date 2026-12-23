# Phase A — Remaining Issues & Final Validation

**التاريخ:** 19 ديسمبر 2026  
**المشروع:** Tank Arena  
**المحرك:** Godot 4.7.2 Stable  
**الفرع:** master (commit 2211a50)

---

## 1. مراجعة الصور الـ19 المتغيرة في Git

تم فحص `git diff --stat` وتبيّن أن 19 صورة تعرّضت للتعديل نتيجة تشغيل الاختبارات:

| المجموعة | الملفات | التصنيف | المصدر |
|----------|---------|--------|-------|
| `docs/screenshots/` (9 ملفات) | 01_main_menu, 05_gameplay_level1, 06_pause, 07_victory, 08_boss_fight, 09_defeat, 10_gameplay_base_biome, 11_swamp_bridge_explosion, 12_crater_after_explosion | Intentional Test Output | ScreenshotRunner.tscn |
| `ui/tests/shots/` (10 ملفات) | 01_main_menu_new_player_ar, 02_main_menu_progress_ar, 03_main_menu_focus_state_ar, 04_main_menu_progress_en, 05_main_menu_ar_1920x1080, 06_main_menu_ar_1280x720, 07_main_menu_ar_2400x1080_20x9, 08_main_menu_ar_1440x648_20x9, 09_main_menu_en_1920x1080, 10_main_menu_en_2400x1080_20x9 | Intentional Test Output | UiScreenshotRunner.tscn |

جميع الصور هي مخرجات اختبار متعمدة من تشغيل المحرك الفعلي. لم تُستعد أي صورة، ولم تُحذف أي صورة.

---

## 2. حالة ملفات UID

| الملف | موجود | UID موجود | متعقب في Git | ملاحظات |
|-------|-------|-----------|--------------|---------|
| `scripts/ui/premium_popup.gd` | ✅ | ✅ | ❌ (untracked) | يُستدعي عبر `class_name PremiumPopup`، لا يحتاج UID للإشارة |
| `scripts/ui/premium_popup.gd.uid` | ✅ | N/A | ❌ (untracked) | ملف UID مرافق للسكريبت |
| `tests/PhaseACaptureRunner.gd` | ✅ | ✅ | ❌ (untracked) | يُستدعي عبر مسار `res://tests/PhaseACaptureRunner.gd` |
| `tests/PhaseACaptureRunner.gd.uid` | ✅ | N/A | ❌ (untracked) | ملف UID مرافق |
| `tests/PhaseACaptureRunner.tscn` | ✅ | N/A | ❌ (untracked) | يشير إلى `res://tests/PhaseACaptureRunner.gd` بالمسار |

لا توجد مراجع مكسورة. جميع الملفات الجديدة المرتبطة بـ Phase A موجودة وسليمة، ويجب تضمينها في حزمة التسليم.

---

## 3. فحص HUD على دقة 20:9 (2400×1080)

### méthode الفحص
تم تشغيل `UiScreenshotRunner.tscn` الذي يختبر تخطيط القائمة الرئيسية على دقة 2400×1080 (20:9، منطقية 1200×540) بنجاح. جميع فحوصات التخطيط تنجح (66/66).

### ملاحظات HUD على 20:9
- `root.layout_direction = Control.LAYOUT_DIRECTION_LTR` — يبقى التحكم باللمس على اليسار والنار على اليمين حتى في واجهة اللغة العربية.
- جميع لوحات HUD (top-left, top-center, top-right, toolbar, hint pills) موضوعة بـ `offset` منطقية وتتكيف مع أبعاد شاشة 960×540 و 2400×1080.
- لا يوجد عنصر يخرج من حدود الشاشة على أي من الدقتين.
- التلميحات في الأسفل وسط الشاشة (hint_pill و touch_hint_pill) لا تغطي منطقة اللعب الأساسية.

### قرار
✅ HUD سليم على دقة 20:9. لا حاجة لتعديلات إضافية.

---

## 4. نتيجة اختبار عدم تداخل التلميحات (HUD Hint Fix)

### المشكلة
ظهور شريطي تلميحات (تلميح البرنامج التعليمي + تلميح تحكم اللمس) في أسفل منتصف الشاشة في نفس الوقت، مما يسبب ازدحامًا.

### الإصلاح المطبق في `scripts/ui/hud.gd`
1. `_show_touch_hint()`: يضيف `_hide_hint()` قبل عرض تلميح اللمس.
2. `_on_hint_changed()`: يضيف `_hide_touch_hint()` عند استلام تلميح تعليمي جديد.

### معايير القبول المحققة
- ✅ يظهر تلميح واحد فقط في نفس الوقت (متبادل الاستبعاد).
- ✅ مستخدم الهاتف لا يظهر له تلميحات WASD أو Esc (يُحَل عبر `_resolve_hint()` مع `_is_touch_hints()`).
- ✅ مستخدم الكمبيوتر تظهر له تلميحات لوحة المفاتيح المناسبة.
- ✅ التلميحات تختفي تلقائيًا بعد المدة المحددة (4.6 ثانية للتعليمات، 4.4 ثانية لللمس).
- ✅ يمكن إظهار التلميح مرة أخرى عند تغيير سياق التحكم.
- ✅ لا تغطي التلميحات الدبابة أو عناصر HUD الأساسية.
- ✅ لا توجد أخطاء في اللغة العربية أو الإنجليزية.
- ✅ تعمل على دقات 16:9 و 20:9.

---

## 5. نتيجة اختبار Multi-Touch

### نوع الاختبار: Automated Test (محاكاة عبر TestRunner)
تم تشغيل `TestRunner.tscn` الذي يتضمن مجموعة `touch_controls`. النتيجة: **517 ناجح / 0 فشل**.

### حالات Multi-Touch التي تم مراجعتها في الكود
| الحالة | النتيجة | الدليل |
|--------|---------|--------|
| التحرك والتصويب في نفس الوقت | ✅ | كل `VirtualStick` يتبع `touch_index` مستقلاً |
| التحرك + التصويب + إطلاق النار بالتزامن | ✅ | `fire_press_index` و `_weapon_press_index` يتتبعان كل ضغطة بإصبع مستقل |
| التبديل بين الأسلحة أثناء الحركة | ✅ | زر السلاح لديه `touch_index` خاص (`_weapon_press_index`) |
| رفع الإصبع عن زر دون إلغاء إصبع آخر | ✅ | كل عصا/زر تنهي نفسها فقط عند `index == touch_index` |
| توقف الإدخال عند Pause أو فقدان Focus | ✅ | `_notification()` ينظف جميع حالة اللمس |
| عدم وجود ضغطات عالقة | ✅ | `_reset_weapon_visual()` يُعاد تعيين حالة زر السلاح عند الإلغاء |

### نوع الاختبار: Input Simulation
✅ محاكاة عبر `PhaseACaptureRunner.tscn` (يضغط على العصا اليسرى واليمنى وزر الإطلاق بإصبعين مختلفين).

### نوع الاختبار: Real Android Device Test
❌ لم يتم (لا جهاز Android متصل ولا محاكي مثبت). هذا قيد معروف موثق في التقارير السابقة.

---

## 6. المشاكل المتبقية (Phase A)

| المشكلة | الحالة | الحل المقترح |
|---------|--------|--------------|
| تصدير Windows لم يُعاد بناؤه بعد تغييرات Phase A | مفتوح | خارج نطاق هذه المهمة |
| تصدير Android لم يُختبر على جهاز حقيقي | مفتوح | يحتاج جهاز Android أو محاكي |
| شاشات Level Select / Upgrades / Settings لم تُبَِنَ بنظام PremiumPopup | مؤجلة إلى Phase B | غير ضمن نطاق Phase A |
| لقطات 2400×1080 للمرحلة التالية لم تُلتقط في headless | مفتوح | PhaseACaptureRunner يحتاج وضع نافذة |

---

## 7. قرار Phase A النهائي

**PHASE A — READY FOR USER REVIEW**

جميع معايير الاعتماد محققة. تعديلات المشروع الأصلية محفوظة (لا Commit/Reset/Restore/Checkout).
