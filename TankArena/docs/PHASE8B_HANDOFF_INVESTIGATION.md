# PHASE 8B — تحقيق الحُزَم المورَّثة (Heavy & Player Tank & توافق الأبراج)

**التاريخ:** 2026-12-23
**الفرع:** `agent/phase-8b-godot-project-upload-20261223`
**Godot المستخدم فعليًا:** `D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe` — `4.7.2.stable.official.ed1daf0bf`

## 1. الأصل الأصلي `Chassis_03_Heavy.glb`

- **المصادر المفحوصة (كلها بنفس الحجم وSHA-256):**
  - مجموعة المصدر: `D:\TANK_ARENA_\جسم الدبابه\v2\Vanguard_MK2_Chassis_Collection_V1\Chassis_03_Heavy\Chassis_03_Heavy.glb`
  - نسخة العمل: `D:\TANK_ARENA_\Heavy_Rev02_Work\baseline_Chassis_03_Heavy.glb`
  - المشروع المحلي: `D:\TANK_ARENA_\TankArena\assets\enemies\chassis\chassis_03_heavy\Chassis_03_Heavy.glb`
  - الفرع المرفوع: `TankArena/assets/enemies/chassis/chassis_03_heavy/Chassis_03_Heavy.glb`
- **الحجم:** 2,163,504 بايت.
- **SHA-256:** `d4a15a99065692968c21aa206c002752645bb45d7634acfceda68be08d1fc1a9`.
- **المطابقة:** يطابق `CHASSIS_MANIFEST.json` وتقرير المصدر `TECHNICAL_REPORT.md` (2113 KB، نفس الـ SHA، 36,996 مثلثًا، 76 shoe node، وواجهة التركيب).
- **القياسات الفعلية في Godot 4.7.2 (تحميل GLB):**
  - الجذر `AuxScene`، 180 عقدة، 151 عقدة شبكة، 303 سطح، 36,996 مثلثًا، 11 مادة.
  - الحدود: `(-2.150, 0.019, -2.816)` إلى `(2.150, 1.945, 2.746)` — الحجم `4.300 × 1.926 × 5.563 م`.
  - `TURRET_MOUNT_ANCHOR` عند `(0, 1.94, 0)`، حلقة التركيب: حافة `Machined_Steel` نصف قطرها `1.0201 م` عند `y=1.94`، والقاعدة الخارجية `Dark_Metal` نصف قطرها `1.1201 م`.
- **مقارنة مع `Vanguard_Heavy_Chassis_Revision_02.glb` (لا يُستبدل به الأصل):**

| الخاصية | `Chassis_03_Heavy.glb` (الأصل) | `Vanguard_Heavy_Chassis_Revision_02.glb` |
|---|---|---|
| الحجم | 2,163,504 بايت | 6,055,472 بايت |
| SHA-256 | `d4a15a99...1fc1a9` | `e10b8873...f47ecd0` |
| الجذر | `AuxScene` | `Vanguard_Heavy_Chassis_Revision_02` |
| العقد / عقد الشبكة / الأسطح | 180 / 151 / 303 | 10 / 3 / 21 |
| المثلثات / المواد | 36,996 / 11 | 46,632 / 11 |
| الحجم (م) | 4.300 × 1.926 × 5.563 | 4.300 × 2.023 × 5.563 |
| `TURRET_MOUNT_ANCHOR` | (0, 1.94, 0) | (0, 1.94, 0) |

- **القرار:** رُفع الأصل الأصلي `Chassis_03_Heavy.glb` في مساره المطابق للمانيفست. بقي `Vanguard_Heavy_Chassis_Revision_02.glb` في مساره `rev02/`، وما زال كتالوج التشغيل (`scripts/enemies/enemy_chassis_catalog.gd`) يوجّه Heavy إلى Rev02 كما كان في المصدر المحلي (تصميم Phase 5 القائم)؛ لم يحدث استبدال صامت ولا تعديل لأي منهما.

## 2. نموذج دبابة اللاعب الحقيقي

- **الموقع في المشروع المحلي:** `D:\TANK_ARENA_\TankArena\assets\player_tank\tank-arena-vanguard-mk2.glb` (مع `.import`).
- **المرفوع في المستودع:** `TankArena/assets/player_tank/tank-arena-vanguard-mk2.glb` (1,279,976 بايت، SHA-256 `69de2aff723f8e7648303562a1330420723639868fe9c2001cf30ac1abd36e02`، مع `.glb.import`).
- **المطابقة:**
  - يطابق الثابت `EnemyChassisCatalog.PLAYER_GLB_EXPECTED_SHA256`.
  - يطابق بايت-ببايت مدخل `public/models/tank-arena-vanguard-mk2.glb` في `detailed-3d-tank-model.zip` ومدخل `Vanguard_MK2_Revision_02/public/models/tank-arena-vanguard-mk2.glb` في `vanguard-mkii-model-refinement.zip` (نفس الحجم ونفس SHA، دون CRLF).
- **القياسات الفعلية في Godot 4.7.2:**
  - الجذر `AuxScene`، 933 عقدة، 793 عقدة شبكة، 793 سطحًا، 103,098 مثلثًا، 14 مادة.
  - الحدود: `(-2.074, 0.021, -2.615)` إلى `(2.074, 3.973, 4.534)` — الحجم `4.148 × 3.952 × 7.149 م`.
  - `TURRET_MOUNT_ANCHOR`: `Turret_Pivot` عند `(0, 1.94, 0)`، و`Cannon_Pivot` عند `(0, 2.58, 1.28)`.
- ملاحظة: يوجد خارج المشروع ملف `D:\TANK_ARENA_\tank-arena-vanguard-mk2-animated.glb` (1,420,404 بايت، 934 عقدة، أنيميشن واحد `Tank_Drive_Turret_And_Track_Loop` بطول 5.0 ثوانٍ)؛ ليس ضمن `D:\TANK_ARENA_\TankArena` ولا مشارًا إليه من المشروع، لذلك لم يُرفع.

## 3. الملفات المرافقة للـ chassis و`Chassis_Collection_Master.glb`

- **المرافقات المعلنة (70 مرجعًا):** 10 ملفات GLB + 10 ملفات `.gltf` + 10 ملفات `.params.json` + 40 صورة preview (4 لكل chassis). جميعها موجودة الآن في الفرع، وفحص المسارات الحساس لحالة الأحرف يعطي **70/70 صالحًا**.
- **المرافقات الـ 60 المضافة:** (10 `.gltf` + 10 `.params.json` + 40 `.png`) بحجم إجمالي 39,382,079 بايت، نُسخت من مجموعة المصدر `Vanguard_MK2_Chassis_Collection_V1` فقط (لم تكن موجودة في المشروع المحلي ولا في خط الأساس البعيد). تحقق الفحص أن النسخة المرفوعة = مجموعة المصدر = مدخلات `vanguard-mkii-modular-chassis.zip` (133 مدخلًا) **60/60 متطابقة بايت-ببايت**، دون المساس بأي ملف بعيد قائم.
- **`Chassis_Collection_Master.glb`:** غير موجود في المشروع المحلي ولا في مجموعة المصدر ولا في أي ZIP مفحوص تحت `D:\TANK_ARENA_` (منها `detailed-3d-tank-model.zip`، `vanguard-mkii-model-refinement.zip`، `vanguard-mkii-modular-chassis.zip`، وZIP الأبراج). قيم `masterGlb` في المانيفست (20,947,948 بايت، SHA `a3b8ef13...`) لم تُعدَّل، ولم يُختلق الملف — يبقى **BLOCKER B4**.

## 4. توافق تركيب الأبراج الإنتاجية على الـ chassis

- **حفظ الأصول:** جميع الأبراج الإنتاجية العشرة (`turret_01` … `turret_10`) و`temporary_enemy_turret.glb` (524,208 بايت، SHA `dc270eec...a1f`) باقية دون تغيير؛ ملفات الأبراج العشرة تطابق `TURRET_MANIFEST.json` 10/10، والمانيفست نفسه بقي مطابقًا للبعيد byte-for-byte.
- **اختبار Godot حقيقي (مؤقت، غير مرفوع):** نُفِّذ داخل مشروع الـ staging باستخدام:
  ```
  "D:\Tools\Godot\Godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path D:\TANK_ARENA_\_phase8b_github_staging\repo\TankArena res://_phase8b_tmp_compat_test.tscn
  ```
  حمّل المشاهد الفعلية المستوردة (10 chassis أساسية + Heavy Rev02 + 10 أبراج إنتاجية + البرج المؤقت)، أضافها إلى شجرة المشهد، ثبّت كل برج على `TURRET_MOUNT_ANCHOR` بتحويل identity، وقاس رؤوس الشبكات الفعلية. **النتيجة: exit 1، 2.70 ثانية، 136 فحصًا: 116 ناجح / 20 فاشل.** حُذفت ملفات الاختبار المؤقتة ولم يبقَ لها أثر في الشجرة.
- **القياسات والنتائج:**
  - جميع المراسي (`10 chassis + Rev02`): `(0, 1.94, 0)` — PASS.
  - حلقة التركيب في الـ 10 chassis الأساسية: حافة `Machined_Steel` نصف قطر `1.0201 م` عند `y=1.94`، القاعدة الخارجية `1.1201 م` — لا توجد هندسة هيكل داخل نصف قطر `0.865 م` أعلى مستوى التركيب في أي chassis (ولا في Rev02).
  - الأبراج الإنتاجية العشرة على Heavy الأصلي وعلى Heavy Rev02 (20 تجربة): أصل البرج على المرسى بخطأ `0.00000`، قاعدة `Mount_Base` نصف قطرها `0.8621 م` (أصغر من حافة الحلقة `1.02 م` بخلوص `0.158 م`)، وقاعدة البرج عند `y=0.0000..0.1771` نسبةً إلى المرسى — كل فحوص الموضع/القاعدة ناجحة.
  - **فشل الاتجاه (20/20):** محاور سلاح جميع الأبراج الإنتاجية تمتد نحو `-Z` (`weapon_forward_dot_chassis_forward = -1.000` على Heavy الأصلي وRev02)، بينما اتجاه الـ chassis الأمامي هو `+Z` والبرج المؤقت الحالي يمتد نحو `+Z` (`dot = +1.000`). اختبار تشخيصي بتدوير 180° حول Y أعطى `dot = +1.000` في 20/20.
  - البرج المؤقت (الضابط) على Heavy الأصلي: أصل على المرسى، حلقة قاعدته `1.0201 م` عند `y=0.015..0.145`، والسلاح نحو `+Z` (`dot=+1.000`) — ناجح.
- **الحكم على التوافق:** القاعدة الهندسية تتسع للأبراج العشرة، لكن الوصل المباشر (identity) يعكس اتجاه السلاح؛ لا يوجد أي ربط إنتاجي/تعديل مشهد لهذه الأبراج في المستودع. لذلك تبقى **`turret-to-chassis mount compatibility = UNVERIFIED`** وتُسجَّل **BLOCKER B5** إلى أن يُعتمد تعديل الاتجاه (مثل 180° yaw عند التركيب) ويُختبر داخل مشاهد الإنتاج فعليًا.

## 5. حالة العوائق بعد التحقيق

- **محلول/موثَّق:** أصل Heavy الأصلي مرفوع ومطابق؛ نموذج اللاعب الحقيقي مرفوع ومطابق؛ 60 مرافقًا مرفوعة ومطابقة للمصدر والـ ZIP؛ الأبراج محفوظة.
- **يبقى:** B1 (فشل تحليل `TestRunner`)، B2 (7 إخفاقات + 12 خطأ سكربت)، B3 (`tools/verify_agent_readiness.py` مفقود)، B4 (`Chassis_Collection_Master.glb` مفقود)، B5 (توافق تركيب الأبراج غير مؤكد عمليًا).
- **الحكم النهائي:** **`NOT READY — REMAINING BLOCKERS`**.
