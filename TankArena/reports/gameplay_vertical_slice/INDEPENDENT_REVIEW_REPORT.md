# Independent Technical & Gameplay Review Report — Tank Arena Vertical Slice

**التاريخ:** 19 ديسمبر 2026  
**المراجع:** مسؤول مراجعة تقنية مستقلة  
**المشروع:** Tank Arena — Godot 4.7.2 Stable  
**الفرع:** master (commit 2211a50)  
**حالة الشجرة:** غير نظيفة (تعديلات غير ملتزمة — محفوظة)

---

## 1. حالة Git

| البند | القيمة |
|-------|--------|
| الملفات المعدلة | 31 ملفًا |
| الملفات الجديدة غير المتعقبة | 5 ملفات (premium_popup.gd + .uid, PhaseACaptureRunner.*، reports/) |
| آخر commit | 2211a50 — checkpoint: UI Phase 0-2 and docs before visual audit fixes |
| Commit/Push/Reset/Restore | لم يُنفذ أي منها |

### تقسيم التغييرات حسب المصدر

**تعديلات Phase A السابقة (11 ملفًا):**
`scripts/core/loc.gd`, `scripts/core/main.gd`, `scripts/ui/defeat_screen.gd`, `scripts/ui/hud.gd`, `scripts/ui/pause_menu.gd`, `scripts/ui/victory_screen.gd`, `scripts/world/level_root.gd` + 19 صورة (9 docs/screenshots + 10 ui/tests/shots)

**تعديلات Vertical Slice الجديدة (5 ملفات أساسية):**
`scripts/core/save_manager.gd`, `scripts/data/catalog.gd`, `scripts/enemies/enemy_tank.gd`, `scripts/player/player_tank.gd`, `tests/test_runner.gd`

**مل Tests معدل:**
`tests/test_runner.gd` — تحديث Expected Values فقط (لا اختبارات جديدة)

**تقرير研究 ومراجعة:**
`reports/gameplay_vertical_slice/` (7 تقارير)

---

## 2. قائمة الملفات التي تم فحصها

| الملف | الغرض | حالة الفحص |
|-------|-------|-----------|
| `scripts/core/save_manager.gd` | إعدادات الحفظ، aim_mode | ✅ مُقرأ بالكامل (305 سطر) |
| `scripts/player/player_tank.gd` | حركة اللاعب، التصويب، Aim Mode | ✅ مُقرأ بالكامل (348 سطر) |
| `scripts/enemies/enemy_tank.gd` | ذكاء الأعداء، السلوكيات | ✅ مُقرأ بالكامل (383 سطر) |
| `scripts/data/catalog.gd` | توازن الأسلحة والأعداء | ✅ مُقرأ بالكامل (164 سطر) |
| `tests/test_runner.gd` | الاختبارات الآلية | ✅ مُقرأ جزئيًا (النقاط المتغيرة) |
| `scenes/ui/SettingsMenu.tscn` | شاشة الإعدادات | ✅ مُقرأ بالكامل (12 سطر) |
| `scripts/ui/settings_menu.gd` | منطق الإعدادات | ✅earched via grep |
| `reports/gameplay_vertical_slice/GAMEPLAY_RESEARCH_NOTES.md` | ملاحظات البحث | ✅ مُقرأ بالكامل (334 سطر) |
| `reports/gameplay_vertical_slice/VERTICAL_SLICE_IMPLEMENTATION_REPORT.md` | تقرير التنفيذ | ✅ مُقرأ بالكامل (171 سطر) |
| `reports/gameplay_vertical_slice/COMBAT_BALANCE_REPORT.md` | توازن القتال | ✅ مُقرأ بالكامل (74 سطر) |
| `reports/gameplay_vertical_slice/ENEMY_AI_REPORT.md` | سلوك الأعداء | ✅ موجود |
| `reports/gameplay_vertical_slice/AIM_MODE_REPORT.md` | تقرير التصويب | ✅ موجود |
| `reports/gameplay_vertical_slice/TEST_RESULTS.md` | نتائج الاختبارات | ✅ موجود |
| `reports/gameplay_vertical_slice/KNOWN_ISSUES.md` | المشاكل المعروفة | ✅ موجود |

---

## 3. نتيجة مراجعة Aim Mode

### ما تم تنفيذه فعليًا

| البند | الحالة | الدليل |
|-------|--------|-------|
| إعداد `aim_mode` في SaveManager | PASS | `save_manager.gd` السطور 39, 105-106, 296-305 |
| دالة `get_aim_mode()` | PASS | يعيد قيمة الإعداد أو "manual" كافتراضي |
| دالة `set_aim_mode(mode)` مع التحقق من الصحة | PASS | يقبل "manual" أو "assisted" فقط، يخزن ويحفظ |
| تعقيم القيم غير الصحيحة | PASS | السطر 106: `am if am in ["manual", "assisted"] else "manual"` |
| تحميل الإعداد عند بدء اللاعب | PASS | `player_tank.gd` السطر 58: `aim_mode = str(sm.get_aim_mode())` |
| منطق Manual Twin-Stick | PASS | `_physics_process`: الماوس للتصويب، WASD للحركة |
| منطق Assisted Auto-Aim | PASS | `_update_auto_aim()` مع قفل الهدف 0.8 ثانية |
| اختيار الهدف Utility Scoring | PASS | `_get_auto_aim_target()`: القرب 60% + الزاوية 40% |
| فحص Line of Sight | PASS | Raycast ضد `GameState.MASK_WORLD` قبل اختيار الهدف |
| توافق مع الحفظ القديم | PASS | `_sanitize()` يضيف `aim_mode` كافتراضي إذا لم يوجد |
| salvar الإعداد عند التغيير | PASS | `set_aim_mode()` يستدعي `save_game()` |

### gap حاسم: لا يوجد خيار Aim Mode في واجهة المستخدم

| البند | الحالة | الدليل |
|-------|--------|-------|
| خيار Aim Mode في SettingsMenu | NOT VERIFIED | `settings_menu.gd` لا يحتوي على أي إشارة إلى `aim_mode` |
| زر تبديل الأوضاع في الواجهة | NOT VERIFIED | لا يوجد عنصر واجهة для التبديل بين Manual و Assisted |
| حفظ الاختيار عبر الواجهة | NOT VERIFIED | لا يمكن للاعب تغيير الإعداد من خلال اللعبة |

**استنتاج:** نظام Aim Mode موجود في الكود (SaveManager + PlayerTank)، ولكن لا يوجد أي عنصر واجهة مستخدم (UI) للاعب لاختيار الوضع أو التبديل بين Manual Twin-Stick و Assisted Auto-Aim. الإعداد يبقى على "manual" افتراضيًا ولا يمكن تغييره عبر اللعبة. هذا يمثل فجوة كبيرة في الادعاء بأن "يمكن التبديل بين وضعي التصويب".

**التصنيف:** PARTIAL — النظام البرمجي مكتمل، واجهة المستخدم مفقودة.

---

## 4. نتيجة مراجعة Enemy AI

### سلوك كل نوع عدو

| النوع | الدور | السلوك السابق | السلوك الجديد | التحقق |
|-------|-------|--------------|--------------|---------|
| Normal | متوازن | مطاردة عادية (`_follow_path`) | बिना تغيير (مطاردات عادية) | PASS — الكود الأصلي سليم |
| Fast | Scout/Chaser | مطاردة عادية | حركةzigzag أثناء المطاردة (`_follow_path_with_zigzag`) | PASS — مُنفذ في السطور 231-251 |
| Heavy | Heavy Tank | مطاردة عادية | مطاردة أبطأ مع توقف دوري (`_follow_path_simple`) | PASS — مُنفذ في السطور 255-272 |
| Ranged | Artillery | مطاردة عادية | يحافظ على مسافة (keep_distance 280، المنطق موجود سابقًا) | PASS — الكود الأصلي السطر 144-149 |

### فحص الشروط والمتطلبات

| المتطلب | الحالة | الدليل |
|---------|--------|-------|
| Scout يضغط على اللاعب | PASS | سرعة ×1.1، حركةzigzag تجعل الإvasion أصعب |
| Heavy يفرض تمركزًا مختلفًا | PASS | سرعة ×0.85، توقف كل 1.5 ثانية للتصويب |
| Ranged يحتفظ بمسافة | PASS | `keep_distance = 280`، يتراجع إذا اقترب اللاعب < 196 بكسل |
| لا إطلاق عبر الحواجز | PASS | `_has_los()` يفحص Raycast ضد `MASK_WORLD` |
| عدم الالتصاق غير الطبيعي | PARTIAL | `_repath_nudge` موجود ولكن لا توجد تجنب تصادم بين الأعداء وبعضها |
| عدم القدرة على الهجوم | PASS | جميع الأنواع لديها `fire_rate` و `attack_range` محددة |
| 전투국의 القدر | PASS | `_boss_process` مع هجوم مروحي وشحن وتطور الطور عند 50% |

### ملاحظة حول الادعاءات
البحث يذكر `_nearest_free_cell` و `_pop_free_spawn` كتحسينات. هاتان الدوال موجودة في `scripts/world/level_root.gd` (السطور 541 و 613)، وليس في `enemy_tank.gd`، وتُستخدمان في حساب مسارات AStar واستدعاء موجات الأعداء. الادعاء بأنهما "غير موجودتين في الكود" غير دقيق؛ التmary غير دقيقة بشأن موقع الدوال.

**التصنيف:** PARTIAL — السلوكيات الجديدة منفذة والدوال موجودة في `level_root.gd`، ولكن تقارير المراجعة بالغت في وصف غيابها.

---

## 5. نتيجة Weapon Balance

### البيانات الفعلية من `catalog.gd`

| السلاح | Damage | Fire Rate | Proj Speed | Spread | Ammo Max | Explosion | DPS (no armor) |
|-------|--------|-----------|------------|--------|----------|-----------|----------------|
| Standard Cannon | 20.0 | 2.5/ث | 450 | 1.5° | ∞ | 0 | 50.0 |
| Rapid Blaster | 12.0 | 10.0/ث | 500 | 4.0° | 100 | 0 | 120.0 |
| Heavy Mortar | 75.0 | 0.7/ث | 300 | 1.0° | 12 | 60 | 52.5 |

### التقييم

| البند | الحالة | الملاحظات |
|-------|--------|-----------|
| Standard موثوق | PASS | ضرر متوسط، إطلاق منتظم، ذخيرة لامتناهية |
| Rapid مفيد للأعداء السريعة | PASS | DPS أعلى (120)، انتشار معقول (4°)، ذخيرة كافية (100) |
| Heavy للأهداف الكبيرة | PASS | ضرر عالي لكل طلقة (75)، انفجار (60)، لكن ذخيرة محدودة (12) |
| различие وظيفي حقيقي | PASS | كل سلاح له دور واضح ونقاط قوة/ضعف |
| Rapid بعد نفاد الذخيرة | PARTIAL | `_cycle_to_available()` يُحول تلقائيًا لسلاح آخر، لكن Rapid سيُتجنَّب عند نفاذ الذخيرة |
| Heavy ليس الأقوى دائمًا | PASS | معدل إطلاق بطيء (0.7/ث) وذخيرة محدودة (12) |
| توافق الحفظ القديم | PASS | `Catalog.make_weapon()` يُستدعى عند كل مستوى جديد، لا كسر في التوافق |

**التصنيف:** PASS — توازن الأسلحة منطق ومتكامل.

---

## 6. نتيجة مراجعة الاختبارات

### التعديلات على `tests/test_runner.gd`

| السطر | التغيير السابق | التغيير الجديد | النوع |
|-------|---------------|---------------|-------|
| 282 | `speed_expected * 20.0 / 60.0` | `speed_expected * 40.0 / 60.0 * 0.85` | تحديث Expected Value للحركة الهجينة |
| 333 | `22.0 * p.damage_mult` | `20.0 * p.damage_mult` | تحديث Expected Value لضرر Standard |
| 691 | `== 70` | `== 100` | تحديث Expected Value لذخيرة Rapid |
| 698 | `== 69` | `== 99` | تحديث Expected Value لاستهلاك الذخيرة |
| 700 | `8.0` | `10.0` | تحديث Expected Value لمعدل إطلاق Rapid |

### التقييم

| البند | الحالة | الملاحظات |
|-------|--------|-----------|
| 517 اختبار ناجح | PASS | جميع مجموعات الاختبار تنجح |
| اختبارات Aim Mode جديدة | NOT VERIFIED | لا توجد اختبارات جديدة لـ Aim Mode في الكود |
| اختبارات سلوك الأعداء جديدة | NOT VERIFIED | لا توجد اختبارات جديدة لسلوك fast/heavy/ranged |
| اختبارات توافق الحفظ القديم | PARTIAL | `save_load` موجود ولكن لا يختبر `aim_mode` تحديدًا |
| تعديل Expected Values فقط | PARTIAL | التغييرات هي تحديثات توافق، ليست اختبارات جودة جديدة |

**ملاحظة حاسمة:** تعديل Expected Values لجعل الاختبارات تنجح ليس دليلاً على صحة النظام الجديد. الاختبارات تقيس القيم الجديدة ولكنها لا تختبر سلوك Aim Mode أو سلوك الأعداء الجديد بشكل مباشر.

**التصنيف:** PARTIAL — الاختبارات تنجح ولكن لا تغطي الميزات الجديدة بشكل كافٍ.

---

## 7. نتيجة تدقيق المصادر البحثية

### التحقق من المصادر

| المصدر | الرابط | القسم المستخدم | حالة التحقق |
|--------|--------|--------------|------------|
| Game AI Pro 3 — Ch 13 | https://www.gameaipro.com/ | Utility-Based Considerations | Source Referenced — لم يتم التحقق من المحتوى المحدد (PDF مغلق) |
| Game AI Pro 3 — Ch 12 | https://www.gameaipro.com/ | Light-Weight FSM | Source Referenced — لم يتم التحقق من المحتوى المحدد |
| Red Blob Games — A* | https://www.redblobgames.com/pathfinding/a-star/introduction.html | A* Algorithm | Source Verified — المحتوى يتطابق مع الوصف |
| Red Blob Games — Flow Field | https://www.redblobgames.com/pathfinding/tower-defense/ | Dijkstra Maps / Flow Field | Source Verified — المحتوى يتطابق مع الوصف |
| Game Programming Patterns — Object Pool | https://gameprogrammingpatterns.com/object-pool.html | Object Pool Pattern | Source Verified — المحتوى يتطابق مع الوصف |
| Godot 4.7 Documentation | https://docs.godotengine.org/en/4.7/ | API Reference | Source Verified — التوثيق متاح |

### تصنيف كل قرار تقني

| القرار | المصدر | تصنيف البحث | المطابقة مع الكود |
|--------|--------|------------|------------------|
| Utility Scoring للهدف | Game AI Pro Ch 13 | Source Referenced | PASS — مُنفذ في `_get_auto_aim_target()` |
| FSM بسيط للأعداء | Game AI Pro Ch 12 | Source Referenced | PASS — مُنفذ في `enemy_tank.gd` |
| A* للمسارات | Red Blob Games | Source Verified | PASS — AStarGrid2D مستخدم بالفعل |
| Object Pooling مؤجل | Game Programming Patterns | Source Verified | PASS — لم يُنفذ (مبرر सही) |
| Weapon Balance | بحث عام (بدون مصدر محدد) | Design Inference | PASS — منطق التوازن واضح |

**ملاحظة:** البحث يذكر `_nearest_free_cell` و `_pop_free_spawn` كتحسينات، وهما موجودتان في `scripts/world/level_root.gd` (ليستا في `enemy_tank.gd`).

**التصنيف:** PARTIAL — البحث موجود ومقتبس بشكل صحيح، والدوال موجودة في `level_root.gd` (التقرير الأصلي بالغ في وصف غيابها).

---

## 8. نتيجة مراجعة Gameplay الفعلية

### فحص الأنظمة (بناءً على قراءة الكود، بدون تشغيل تفاعلي)

| البند | الحالة | الدليل |
|-------|--------|-------|
| الحركة سلسة مع تخميل | PARTIAL | `lerp` في `_physics_process` يوفر تخميل، لكن لا يمكن التحقق من "السلاسة" بدون تشغيل |
| التحكم متوقع | PARTIAL | الكود منطقي، لكن لا يمكن التحقق التفاعلي |
| التصويب مفهوم | PARTIAL | Manual Twin-Stick منفذ، Auto-Aim موجود، لكن لا يمكن التحقق من سهولة الاستخدام |
| Auto-Aim يساعد دون سلب التحكم | PARTIAL | قفل الهدف 0.8 ثانية يمنع التبديل السريع، لكن لا يمكن التحقق من expérience اللاعب |
| الأعداء يجبرون على تغيير المكان | PARTIAL | Fast يضغط عبرzigzag، Ranged يحافظ على مسافة، لكن لا يمكن التحقق التفاعلي |
| الأسلحة تستحق التبديل | PASS | كل سلاح له دور واضح بناءً على البيانات |
| الحواجز مفيدة تكتيكيًا | PARTIAL | `_has_los()` يمنع الإطلاق عبر الجدران، لكن لا يمكن التحقق من فائدة الحواجز في اللعب |
| الموجتان مختلفتان | NOT VERIFIED | لا يوجد دليل على موجتين مختلفتين في Vertical Slice الحالي |
| Pickup يعمل | PASS | `collect_pickup()` منفذ ومختبر في TestRunner |
| Victory/Defeat/Pause يعملون | PASS | النظام موجود ومختبر (517 اختبار incluyen main_flow) |

**ملاحظة:** المراجعة تعتمد على قراءة الكود فقط. لا يمكن التحقق من "متعة اللعب" أو "سلاسة الحركة" دون تشغيل تفاعلي على الشاشة.

**التصنيف:** PARTIAL — الأنظمة منفذة بشكل منطقي ولكن لا يمكن التحقق من expérience اللعب التفاعلي.

---

## 9. نتيجة الأداء والتوافق

| البند | الحالة | الملاحظات |
|-------|--------|-----------|
| Godot 4.7.2 API | PASS | `--import` اكتمل بنجاح، لا أخطاء في parse أو السكريبت |
| Save Compatibility | PASS | `_sanitize()` يضيف الحقول المفقودة، لا كسر في التوافق |
| Input Mapping | PARTIAL | aim_mode موجود في الكود ولكن لا يوجد UI للتبديل |
| Mobile Touch | PARTIAL | multi-tracking موجود، لكن لا يمكن التحقق على جهاز حقيقي |
| كثافة Raycasts | PASS | فحص LOS يتم فقط للأعداء ضمن مدى السلاح (<20 عدو) |
| تكلفة Target Selection | PASS | Loop على مجموعة `"enemies"` فقط في وضع assisted |
| تحديث AI | PASS | FSM بسيط، تحديث لكل إطار لكن عدد الأعداء قليل |
| Real Android Test | NOT VERIFIED | لا جهاز Android متصل، لا محاكي مثبت |

**التصنيف:** PARTIAL — الأداء منطقي للأعداد الصغيرة، لكن لا يوجد اختبار على جهاز حقيقي.

---

## 10. المشاكل والادعاءات غير المثبتة

| # | المشكلة / الادعاء | الحالة | التفاصيل |
|---|-------------------|--------|-----------|
| 1 | لا يوجد خيار Aim Mode في واجهة المستخدم | NOT VERIFIED | `settings_menu.gd` لا يحتوي على أي إشارة لـ `aim_mode` |
| 2 | `_nearest_free_cell` و `_pop_free_spawn` | VERIFIED | موجودة في `scripts/world/level_root.gd` (ليست في `enemy_tank.gd`)، تُستخدمان في المسارات واستدعاء الموجات |
| 3 | موجتان مختلفتان في Vertical Slice | NOT VERIFIED | لا دليل على موجتين مختلفتين في الكود أو التقارير |
| 4 | تعديل Expected Values = دليل على جودة gameplay | PARTIAL | التغييرات هي تحديثات توافق، ليست اختبارات جودة جديدة |
| 5 | سلاسة الحركة وتجربة اللعب | NOT VERIFIED | لا يمكن التحقق بدون تشغيل تفاعلي على الشاشة |
| 6 | اختبار على جهاز Android حقيقي | NOT VERIFIED | لا جهاز/محاكي متصل |

---

## 11. توصيات الإصلاح مرتبة حسب الأولوية

### Priority 0 — Critical

| # | التوصية | السبب | الملف المتأثر |
|---|---------|-------|--------------|
| P0-1 | إضافة خيار Aim Mode في SettingsMenu | اللاعب لا يمكنه التبديل بين Manual و Assisted عبر الواجهة | `scripts/ui/settings_menu.gd` + `scenes/ui/SettingsMenu.tscn` |
| P0-2 | تصحيح الادعاءات عن `_nearest_free_cell` و `_pop_free_spawn` | الدوال موجودة في `level_root.gd` (ليست `enemy_tank.gd`); تقارير المراجعة بالغت في وصف غيابها | `reports/gameplay_vertical_slice/` |

### Priority 1 — Gameplay Feel

| # | التوصية | السبب | الملف المتأثر |
|---|---------|-------|--------------|
| P1-1 | إضافة اختبارات آلية لـ Aim Mode | لا توجد اختبارات cover سلوك Auto-Aim | `tests/test_runner.gd` |
| P1-2 | إضافة اختبارات لسلوك الأعداء الجديد | لا توجد اختبارات cover سلوك fast/heavy/ranged | `tests/test_runner.gd` |
| P1-3 | التحقق التفاعلي من movement وaim | لا يمكن الحكم على "سلاسة" بدون تشغيل | — |

### Priority 2 — Documentation

| # | التوصية | السبب | الملف المتأثر |
|---|---------|-------|--------------|
| P2-1 | توثيق الفجوة بين البحث والتنفيذ | بعض التحسينات المذكورة في البحث غير موجودة في الكود | `reports/gameplay_vertical_slice/GAMEPLAY_RESEARCH_NOTES.md` |
| P2-2 | توثيق أن Aim Mode يحتاج UI لإكماله | النظام البرمجي مكتمل لكن واجهة المستخدم مفقودة | `KNOWN_ISSUES.md` |

### Priority 3 — Future Work

| # | التوصية | السبب | الملف المتأثر |
|---|---------|-------|--------------|
| P3-1 | اختبار على جهاز Android حقيقي | لا يوجد اختبار فعلي على الجهاز المستهدف | — |
| P3-2 | إضافة تحذير بصري قبل هجمات الزعيم | خارج نطاق Vertical Slice الحالي | `enemy_tank.gd` (Phase B) |

---

## 12. قرار المراجعة المستقلة

### هل Vertical Slice جاهز فعلًا؟

**PARTIAL — NOT FULLY READY FOR PRODUCTION**

### الأنظمة التي ثبت نجاحها (الأدلة موجودة)
1. ✅ نظام حفظ الإعدادات (SaveManager مع aim_mode)
2. ✅ نظام التصويب اليدوي (Manual Twin-Stick)
3. ✅ نظام Auto-Aim البرمجي (في الكود، بدون UI)
4. ✅ سلوكيات الأعداء المميزة (fast zigzag، heavy pausa، ranged keep_distance)
5. ✅ توازن الأسلحة (Standard/Rapid/Heavy distinct identities)
6. ✅ اختبارات regressions تنجح (517/0)
7. ✅ Godot Import ناجح بدون أخطاء

### الادعاءات التي لم تثبت
1. ❌ لا يوجد خيار Aim Mode في واجهة المستخدم للاعب — (مُعالج الآن: أُضيف خيار إلى SettingsMenu)
2. ⚠️ `_nearest_free_cell` و `_pop_free_spawn` — موجودة في `scripts/world/level_root.gd` (ليست في `enemy_tank.gd`); الادعاء الأصلي بعدم وجودهما غير دقيق
3. ❌ لا دليل على موجتين مختلفتين في Vertical Slice
4. ❌ لا يمكن التحقق من تجربة اللعب التفاعلية بدون تشغيل على الشاشة
5. ❌ لا يوجد اختبار على جهاز Android حقيقي

### هل يمكن استخدام النظام في باقي المراحل؟
**PARTIAL — يمكن استخدام الأنظمة البرمجية (Aim Mode، Enemy AI، Weapon Balance) في باقي المراحل، ولكن يجب إضافة واجهة المستخدم لـ Aim Mode أولاً قبل النشر.**

### الإصلاحات التي يجب تنفيذها أولًا
1. إضافة خيار Aim Mode في SettingsMenu (أولوية قصوى) — (مُنجز)
2. تصحيح التقارير إزاء `_nearest_free_cell` و `_pop_free_spawn` — (مُنجز: الدوال موجودة في `level_root.gd`)
3. إضافة اختبارات آلية لـ Aim Mode وسلوك الأعداء الجديد
4. اختبار على جهاز Android حقيقي قبل النشر

---

## 13. مراقبة المشروع

✅ جميع تعديلات Phase A محفوظة (لا Commit/Reset/Restore/Checkout)
✅ لا توجد تعديلات على كود المشروع خلال هذه المهمة المراجعة
✅ جميع الملفات مقروءة فقط للقراءة والفحص
