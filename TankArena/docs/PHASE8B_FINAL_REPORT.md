# PHASE 8B — التقرير النهائي لمزامنة مشروع Godot إلى GitHub

**التاريخ:** 2026-12-23
**المستودع:** `moomencode/TankArena-Vanguard-MK2`
**الفرع:** `agent/phase-8b-godot-project-upload-20261223`
**قاعدة الفرع:** `fae4b88fedb4ad1ed144de74c7bac26cabb58214`
**المصدر المحلي (غير معدَّل):** `D:\TANK_ARENA_\TankArena`
**الحكم:** **`NOT READY — REMAINING BLOCKERS`**

## 1. ملخص التنفيذ

- مُزامنة المشروع المحلي إلى `TankArena/` داخل استنساخ نظيف في `D:\TANK_ARENA_\_phase8b_github_staging\repo` مع `core.autocrlf=false` و`core.eol=lf`.
- نُسخ 2,145 ملفًا (152,046,699 بايت) من المشروع المحلي، وأُضيف 60 ملفًا مرافقًا (39,382,079 بايت) من مجموعة المصدر، واستُبعد 2,788 ملفًا (740,427,439 بايت).
- حُفظت 12 ملفًا بعيدًا متطابقًا byte-for-byte دون استبدال، وبقيت 13 ملفات بعيدة أخرى (بما فيها `TURRET_MANIFEST.json` وملفات الأبراج وZIPs الجذر) دون مساس.
- استُبعدت `.godot/` و`.git/` و`exports/` والسجلات والكاشات ومخرجات QA المولدة والملفات > 100 MiB.
- عُقّم `export_presets.cfg` (3,063 → 2,874 بايت) بإفراغ مسارات القوالب وبيانات keystore.
- استيراد Godot الرأسي نجح: exit 0، 69.43 ثانية، دون أخطاء/تحذيرات.
- أُصلح مساران في مانيفستين بأدلة قاطعة:
  - `CHASSIS_MANIFEST.json`: 70 مسارًا (بادئات مجلدات فقط) → 70/70 مرجعًا صالحًا.
  - `maps_collision_manifest.json`: مسار قناع Map_01 الوحيد → 80/80 مرجعًا صالحًا.
- أُضيفت وثائق Phase 8B إلى `TankArena/docs/`:
  - `PHASE8B_LOCAL_PROJECT_INVENTORY.md`
  - `PHASE8B_SYNC_REPORT.md`
  - `PHASE8B_READINESS.md`
  - `PHASE8B_FINAL_REPORT.md`
  - `PHASE8B_HANDOFF_INVESTIGATION.md` (تحقيق الحُزَم المورَّثة)

## 2. الأصول والمانيفستات

- 23 ملف GLB في الشجرة (10 chassis أساسية + Heavy Rev02 + 10 turret + برج مؤقت + دبابة اللاعب).
- `Chassis_03_Heavy.glb` الأساسي (2,163,504 بايت، SHA-256 `d4a15a99065692968c21aa206c002752645bb45d7634acfceda68be08d1fc1a9`) أُضيف من المشروع المحلي لإكمال مراجع المانيفست؛ وُجد متطابقًا بايت-ببايت في مجموعة المصدر و`Heavy_Rev02_Work` والمشروع المحلي، وبقي `Vanguard_Heavy_Chassis_Revision_02.glb` منفصلًا في `rev02/` دون استبدال صامت.
- نموذج دبابة اللاعب الحقيقي `assets/player_tank/tank-arena-vanguard-mk2.glb` (1,279,976 بايت، SHA-256 `69de2aff723f8e7648303562a1330420723639868fe9c2001cf30ac1abd36e02`) مرفوع ومطابق للكود والـ ZIPs المصدرية، مع `.import`.
- المرافقات الـ 60 (10 `.gltf` + 10 `.params.json` + 40 preview) مطابقة 60/60 لمجموعة المصدر وZIP مجموعة الـ chassis، وجميع مراجع المانيفست الـ 70 صالحة.
- اختبار Godot حقيقي مؤقت لتوافق الأبراج (10 أبراج إنتاجية × Heavy الأصلي وRev02 + البرج المؤقت): **136 فحصًا، 116 ناجح / 20 فاشل** — القاعدة الهندسية تتسع (نصف قطر `0.8621` مقابل حافة حلقة `1.0201`) لكن اتجاه سلاح الأبراج الإنتاجية `-Z` مقابل `+Z` للـ chassis (`dot = -1.000` في 20/20)، لذا التوافق يبقى `UNVERIFIED` (B5).
- المشهد الرئيسي `res://scenes/main/Main.tscn` موجود، وجميع مراجع الموارد الفعلية صالحة.
- `Chassis_Collection_Master.glb` (المشار إليه في `masterGlb`) غير موجود في المشروع المحلي ولا في مجموعة المصدر ولا في أي ZIP مفحوص؛ لم يُختلق.
- 60 ملف `.import` مولّدًا أُدرجت للملفات المرافقة (مسارات `res://` فقط)، و`.godot/` و10 ملفات `.translation` مولدة بقيت غير مرفوعة.

## 3. الاختبارات — الأوامر والنتائج الفعلية

بيئة التشغيل: `D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe` (`4.7.2.stable.official.ed1daf0bf`).
المسار `<proj>` = `D:\TANK_ARENA_\_phase8b_github_staging\repo\TankArena`.

### 3.1 اختبارات QA الخاصة بالـ chassis وHeavy

| الاختبار | الأمر | Exit | النتيجة |
|---|---|---:|---|
| تكامل الـ chassis | `godot --headless --fixed-fps 60 --path <proj> res://scenes/tests/Enemy_Chassis_Integration_Test.tscn -- --auto --no-shots --out <artifacts>\chassis_qa` | 0 | 14.36 ثانية — `QA SUMMARY: passed=212 failed=0`، والـ JSON: `passed=212 failed=0 total=212` |
| Heavy Rev02 QA | `godot --headless --fixed-fps 60 --path <proj> res://scenes/tests/Heavy_Chassis_Revision_02_QA.tscn -- --no-shots --out <artifacts>\heavy_qa --label phase8b --scene res://scenes/enemies/chassis/enemy_heavy.tscn` | 0 | 0.67 ثانية — `QA SUMMARY [phase8b]: passed=13 failed=0`، والـ JSON: `passed=13 failed=0 total=13` |

### 3.2 مجموعة الاختبارات الرئيسية `tests/TestRunner.tscn`

| المحاولة | الأمر | Exit | النتيجة |
|---|---|---:|---|
| التشغيل كما هو | `godot --headless --path <proj> res://tests/TestRunner.tscn` | لم ينتهِ (أُنهي بعد 925.7 ثانية؛ PowerShell `-1`) | فشل تحليل `tests/test_runner.gd:927`: `The variable type is being inferred from a Variant value... (Warning treated as error.)`؛ لم يُنتج ملخص اختبارات |
| فحص التحليل فقط | `godot --headless --path <proj> --check-only --script res://tests/test_runner.gd` | 1 | نفس خطأ التحليل عند السطر 927 |
| تشخيص مؤقت (غير مرفوع) | نفس أمر التشغيل مع إضافة `gdscript/warnings/inference_on_variant=0` مؤقتًا إلى `project.godot` ثم استعادة الأصل | 1 | 38.16 ثانية — **`TESTS PASSED: 567  FAILED: 7`** (إجمالي 574)، و20 كتلة اختبار، و12 سطر `SCRIPT ERROR` |

- `project.godot` أُعيد بعد التشخيص إلى SHA-256 الأصلي `2449b22e0c027fd4e1a0980fd3a1d49dd9ae6c7ef9a1c0e0c1c44ca55f0128a4`.
- لم تُعدَّل أي من ملفات الاختبار أو القيم المتوقعة.
- تفاصيل الإخفاقات السبع:
  - `enemy_ai_behavior`: عدم تحقق zigzag للـ fast enemy (`got 0`)، عدد وقفات التصويب للـ heavy (`got 1`)، حالات ranged غير متوقعة، عدم تراجع ranged عند اقتراب اللاعب، حالة ranged بعد الاقتراب `state=idle`.
  - `assisted_auto_aim_behavior`: `aim_dir` لم يدر (`diff=0.00`)، والاتجاه لا يشير إلى العدو (`diff=3.14 rad`).
- أخطاء السكربت الـ 12: `Invalid call. Nonexistent function 'is_instance_valid' in base 'CharacterBody2D (EnemyTank)'` في `scripts/player/player_tank.gd:269`.

## 4. العوائق المتبقية

1. **B1:** فشل تحليل `TestRunner` على Godot 4.7.2 بسبب تحذير `inference_on_variant` المعامل كخطأ في السطر 927.
2. **B2:** 7 إخفاقات سلوكية (AI/auto-aim) و12 خطأ سكربت `is_instance_valid` عند تشغيل المجموعة مؤقتًا مع تعطيل التحذير.
3. **B3:** `tools/verify_agent_readiness.py` ووثائق/تقارير Phase 8 السابقة غير موجودة؛ استُبدلت بفحوص يدوية موثقة.
4. **B4:** `Chassis_Collection_Master.glb` مفقود من المشروع المحلي ومجموعة المصدر والـ ZIPs المفحوصة.
5. **B5:** توافق تركيب الأبراج الإنتاجية على الـ chassis غير مؤكد (`UNVERIFIED`): القاعدة تتسع داخل الحلقة لكن اتجاه السلاح معكوس (`-Z` مقابل `+Z` للـ chassis) في 20/20 تجربة على Heavy الأصلي وRev02، ولا يوجد ربط إنتاجي/تعديل مشاهد بعد؛ الاختبار التشخيصي بتدوير 180° أعطى `dot = +1.000`.
6. ملاحظات إضافية: تعارض أرقام الاختبارات في الوثائق القديمة (360/517/547 مقابل 574 فعليًا)، وبيانات Map Collision تاريخية بحالة `PARTIAL`.

## 5. الخطوة التالية

معالجة B1 وB2 أولًا (بدون إضعاف الاختبارات): ضبط تحذير GDScript أو تصحيح السطر 927، ثم إصلاح `player_tank.gd:269` ومنطق AI/auto-aim، وإعادة تشغيل `Enemy_Chassis_Integration_Test` و`Heavy_Chassis_Revision_02_QA` و`TestRunner` حتى `FAILED: 0` وexit 0. بعد ذلك معالجة B5 (اعتماد اتجاه تركيب الأبراج واختبارها في مشاهد الإنتاج)، ثم B4 (`masterGlb`) وتوفير/تشغيل `tools/verify_agent_readiness.py` وتحديث الوثائق المتعارضة.
