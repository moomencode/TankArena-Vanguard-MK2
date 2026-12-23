# PHASE 8B — تقييم جاهزية المشروع

**التاريخ:** 2026-12-23
**الفرع:** `agent/phase-8b-godot-project-upload-20261223`
**Godot:** `4.7.2.stable.official.ed1daf0bf`

## الحكم

**`NOT READY — REMAINING BLOCKERS`**

المشروع مُزامَن ومستورد بنجاح، والأصول الأساسية واختبارات QA الخاصة بالـ chassis/Heavy تعمل، لكن هناك عوائق حقيقية تمنع اعتباره جاهزًا لتطوير الـ gameplay.

## 1. ما تم التحقق منه بنجاح

| الفحص | النتيجة | الدليل |
|---|---|---|
| وجود `TankArena/project.godot` وعدم وجود `TankArena/TankArena/project.godot` | PASS | SHA-256 `2449b22e...` |
| استيراد Godot الرأسي | PASS — exit 0، 69.43 ثانية، دون أخطاء/تحذيرات | `godot --headless --import` |
| مانيفست الـ chassis بعد الإصلاح | PASS — 70/70 مرجعًا موجودًا (فحص حالة الأحرف)، أحجام/SHA مطابقة | `CHASSIS_MANIFEST.json` |
| مانيفست التصادم بعد الإصلاح | PASS — 80/80 مرجعًا موجودًا | `maps_collision_manifest.json` |
| مانيفست الأبراج | PASS — 10 نماذج موجودة؛ الملف مطابق للبعيد | `TURRET_MANIFEST.json` |
| مراجع `res://` الفعلية | PASS — لا موارد مفقودة؛ 8 حالات نصية هي قوالب/مسارات اختيارية فقط | فحص ثابت |
| اختبار تكامل الـ chassis | PASS — exit 0، 212 ناجح / 0 فاشل | `Enemy_Chassis_Integration_Test.tscn` |
| اختبار Heavy Rev02 | PASS — exit 0، 13 ناجح / 0 فاشل | `Heavy_Chassis_Revision_02_QA.tscn` |
| أصل `Chassis_03_Heavy.glb` الأصلي (Handoff) | PASS — 2,163,504 بايت، SHA `d4a15a99...1fc1a9` يطابق مجموعة المصدر و`Heavy_Rev02_Work` والمشروع المحلي والمانيفست | `PHASE8B_HANDOFF_INVESTIGATION.md` |
| نموذج دبابة اللاعب الحقيقي (Handoff) | PASS — مرفوع في `assets/player_tank/`، 1,279,976 بايت، SHA `69de2aff...36e02` يطابق ثابت الكود وZIPs المصدرية | `PHASE8B_HANDOFF_INVESTIGATION.md` |
| المرافقات الـ 60 ومراجع المانيفست (Handoff) | PASS — 60/60 مرافقًا مطابق للمصدر والـ ZIP، و70/70 مرجعًا صالحًا | `PHASE8B_HANDOFF_INVESTIGATION.md` |
| اختبار توافق الأبراج على الـ chassis (Handoff) | FAIL — 136 فحصًا: 116 ناجح / 20 فاشل؛ القاعدة تتسع لكن اتجاه سلاح الأبراج الإنتاجية `-Z` مقابل `+Z` للـ chassis | `PHASE8B_HANDOFF_INVESTIGATION.md` |
| استبعاد `.godot/` والأسرار والبناءات والملفات > 100 MiB | PASS | تقرير المزامنة |
| عدم المساس بالمصدر المحلي وبفروع `main` / `sync/essential-tank-assets` | PASS | تحقق Git |

## 2. العوائق المتبقية (BLOCKERS)

### B1 — فشل تحليل مجموعة الاختبارات الرئيسية على Godot 4.7.2

- الأمر:
  ```
  "D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path <staging>\TankArena res://tests/TestRunner.tscn
  ```
- النتيجة: فشل تحميل `res://tests/test_runner.gd` بخطأ تحليل عند السطر 927:
  `Parse Error: The variable type is being inferred from a Variant value, so it will be typed as Variant. (Warning treated as error.)`
- `--check-only --script res://tests/test_runner.gd` أعطى exit 1 بنفس الخطأ.
- التشغيل الكامل لم يُنتج ملخص اختبارات ولم ينتهِ من تلقاء نفسه خلال 900 ثانية، فأُنهيت العملية بعد 925.7 ثانية (رمز PowerShell `-1`).
- لم تُعدَّل ملفات الاختبار ولا `project.godot`؛ المشروع المرفوع يطابق الإعدادات المحلية.

### B2 — 7 حالات فشل و12 خطأ سكربت عند تشخيص تشغيل الاختبارات

لتشخيص الحالة فقط، أُضيف مؤقتًا إعداد `gdscript/warnings/inference_on_variant=0` إلى نسخة الاختبار من `project.godot` (ثم أُعيد الملف الأصلي حرفيًا؛ SHA-256 `2449b22e...`):

- الأمر نفسه أعلاه → **exit 1**، 38.16 ثانية، 20 كتلة اختبار.
- الملخص: **`TESTS PASSED: 567  FAILED: 7`** (إجمالي 574 فحصًا).
- الفشل في `enemy_ai_behavior` (5):
  1. `fast enemy shows intentional zigzag with >=2 reversals (got 0)`
  2. `heavy enemy has >=2 intentional aiming pauses (got 1)`
  3. `ranged enemy uses expected states`
  4. `ranged enemy retreats when player approaches too close`
  5. `ranged enemy state valid after approach (state=idle)`
- الفشل في `assisted_auto_aim_behavior` (2):
  6. `auto-aim rotated aim_dir away from initial away direction (diff=0.00)`
  7. `auto-aim aim_dir points toward enemy (diff=3.14 rad)`
- 12 سطر `SCRIPT ERROR`:
  `Invalid call. Nonexistent function 'is_instance_valid' in base 'CharacterBody2D (EnemyTank)'.`
  في `scripts/player/player_tank.gd:269` داخل `PlayerTank._get_auto_aim_target` (استدعاء `enemy.is_instance_valid()` بدل الدالة العامة `is_instance_valid(enemy)`).
- هذه إخفاقات سلوكية/برمجية قائمة في المصدر المحلي نفسه، ولم تُخفَّف الاختبارات ولم تُعدَّل قيم متوقعة.

### B3 — أداة/وثائق الجاهزية المطلوبة غير موجودة

- `tools/verify_agent_readiness.py` غير موجود في المشروع المحلي ولا في الفرع البعيد.
- لا توجد وثائق Phase 8 سابقة ولا تقارير جاهزية سابقة.
- نُفِّذت فحوص مكافئة يدويًا ووُثّقت هنا بدلًا من اختلاق ناتج أداة غير موجودة.

### B4 — أصل `Chassis_Collection_Master.glb` مفقود من كل المصادر المتاحة

- `CHASSIS_MANIFEST.json` يشير في `masterGlb` إلى ملف بحجم 20,947,948 بايت وSHA-256 `a3b8ef13...`.
- الملف غير موجود في المشروع المحلي ولا في مجموعة المصدر ولا في أي من الـ ZIPs المصدرية.
- لم يُختلق الملف ولم تُعدَّل بياناته؛ مطلوب توفير الحزمة الأصلية أو قرار موثّق بتحديث المانيفست.

### B5 — توافق تركيب الأبراج الإنتاجية على الـ chassis غير مؤكد (`UNVERIFIED`)

- الأبراج العشرة الإنتاجية والبرج المؤقت محفوظة؛ ملفات الأبراج العشرة تطابق `TURRET_MANIFEST.json` 10/10، والمانيفست مطابق للبعيد byte-for-byte.
- اختبار Godot حقيقي مؤقت على المشاهد المستوردة (10 chassis أساسية + Heavy Rev02 + 10 أبراج إنتاجية + البرج المؤقت): **exit 1، 2.70 ثانية، 136 فحصًا: 116 ناجح / 20 فاشل** (التفاصيل في `PHASE8B_HANDOFF_INVESTIGATION.md`).
- النتائج: المراسي `(0, 1.94, 0)` في كل الـ chassis، قاعدة الأبراج الإنتاجية نصف قطرها `0.8621 م` تتسع داخل حافة الحلقة `1.0201 م` بخلوص `0.158 م`، ولا بروز للهيكل داخل قاعدة البرج في Heavy الأصلي أو Rev02؛ لكن محور سلاح الأبراج الإنتاجية العشرة نحو `-Z` بينما اتجاه الـ chassis الأمامي `+Z` (`dot = -1.000` في 20/20 تجربة على Heavy الأصلي وRev02)، بينما البرج المؤقت `+Z` (`dot = +1.000`). اختبار تشخيصي بتدوير 180° حول Y أعطى `dot = +1.000` في 20/20.
- لا يوجد ربط إنتاجي أو تعديل مشاهد لهذه الأبراج الإنتاجية؛ لذلك تبقى **`turret-to-chassis mount compatibility = UNVERIFIED`** ولا يمكن إعلان الجاهزية قبل اعتماد تعديل الاتجاه واختباره ضمن مشاهد الإنتاج.

## 3. ملاحظات إضافية (غير مصنفة كعوائق حرجة لكن يجب معالجتها)

- **تعارض توثيقي:** `README_AR.md` يذكر 360 اختبارًا ناجحًا، وتقارير سابقة تذكر 517 و547، بينما المجموعة الحالية تحتوي 574 فحصًا (567 ناجح / 7 فاشل). يجب تحديث الوثائق بعد إصلاح الإخفاقات.
- **بيانات Map Collision تاريخية وغير مكتملة:** `maps_collision_manifest.json` يحمل `test_status: PARTIAL` لكل الخرائط (Map_01: 10 ناجح / 8 فاشل؛ الخرائط الأخرى 4–6 ناجح / 12–13 فاشل) مع عناصر مراجعة يدوية معروفة. أُصلح مسار قناع Map_01 فقط، لكن جودة أنظمة التصادم لم تُعد تحققًا وظيفيًا في Phase 8B.
- مسارات Windows محلية موجودة داخل تقارير/QA تاريخية منسوخة (ليست أسرارًا) ومذكورة في تقرير المزامنة.

## 4. الخلاصة

لا يمكن إعلان الجاهزية لتطوير الـ gameplay إلى أن تُحل العوائق B1–B5 على الأقل، مع إعادة تشغيل مجموعة الاختبارات كاملة والتحقق من نتيجة `FAILED: 0` ورمز خروج 0 دون تعديل قيم الاختبارات.
