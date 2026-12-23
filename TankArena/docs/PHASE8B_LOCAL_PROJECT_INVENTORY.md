# PHASE 8B — جرد المشروع المحلي المنقول إلى GitHub

**التاريخ:** 2026-12-23
**الفرع:** `agent/phase-8b-godot-project-upload-20261223`
**قاعدة الفرع:** `fae4b88fedb4ad1ed144de74c7bac26cabb58214`
**المشروع المحلي (المصدر، لم يُعدَّل):** `D:\TANK_ARENA_\TankArena`
**الوجهة في المستودع:** `TankArena/` داخل `moomencode/TankArena-Vanguard-MK2`
**Godot المستخدم:** `4.7.2.stable.official.ed1daf0bf`

## 1. التحقق من نقطة الدخول

- `TankArena/project.godot` موجود في المسار الصحيح (1,544 بايت، SHA-256: `2449b22e0c027fd4e1a0980fd3a1d49dd9ae6c7ef9a1c0e0c1c44ca55f0128a4`).
- لا يوجد `TankArena/TankArena/project.godot`.
- المشهد الرئيسي: `res://scenes/main/Main.tscn`.
- الـ Autoloads: `SaveManager`, `Loc`, `GameState`, `AudioManager`.
- إصدار الميزات في `project.godot`: `PackedStringArray("4.7", "GL Compatibility")`.

## 2. جدول جرد الملفات قبل إضافة وثائق Phase 8B

الأعداد التالية تشمل فقط الملفات المؤهلة للحفظ في Git (تستثني `.godot/` وملفات `.translation` المولدة والمتجاهلة).

| المجلد/الملف العلوي | الملفات | البايتات |
|---|---:|---:|
| `.gitignore` | 1 | 234 |
| `AGENTS.md` | 1 | 3,846 |
| `CHANGELOG.md` | 1 | 11,045 |
| `Map_Collision_Output` | 233 | 41,381,574 |
| `README_AR.md` | 1 | 5,468 |
| `THIRD_PARTY_NOTICES.md` | 1 | 3,340 |
| `addons` | 47 | 548,967 |
| `asset_library` | 207 | 10,827,428 |
| `assets` | 717 | 82,025,680 |
| `docs` | 57 | 3,668,123 |
| `experiments` | 202 | 19,136,446 |
| `export_presets.cfg` (منسوخة منقّحة) | 1 | 2,874 |
| `hybrid_maps` | 31 | 11,573,686 |
| `icon.png` + `icon.png.import` | 2 | 6,552 |
| `project.godot` | 1 | 1,544 |
| `reports` | 29 | 241,233 |
| `resources` | 11 | 11,281 |
| `scenes` | 31 | 30,698 |
| `scripts` | 86 | 430,838 |
| `tests` | 12 | 88,030 |
| `ui` | 556 | 12,307,319 |
| **الإجمالي داخل `TankArena/`** | **2,228** | **182,306,206** |

بالإضافة إلى ملفين موجودين مسبقًا في جذر المستودع خارج `TankArena/` (من خط الأساس البعيد):

- `detailed-3d-tank-model.zip`
- `vanguard-mkii-model-refinement.zip`

## 3. الأصول الأساسية الموجودة

- **23 ملف GLB** داخل `TankArena/assets/`:
  - 10 أجسام chassis أساسية (`Chassis_01_Light.glb` … `Chassis_10_Support.glb`) بما فيها `Chassis_03_Heavy.glb` (2,163,504 بايت).
  - جسم Heavy المعدّل للتشغيل: `Vanguard_Heavy_Chassis_Revision_02.glb` (6,055,472 بايت، SHA-256: `e10b887349b834adb6f0d8e31f34bc36a9595eb263c2c68f1216adfc7f47ecd0`).
  - 10 أبراج `turret_01` … `turret_10`.
  - برج مؤقت: `assets/enemies/turrets/temporary/temporary_enemy_turret.glb` (524,208 بايت).
  - دبابة اللاعب: `assets/player_tank/tank-arena-vanguard-mk2.glb` (1,279,976 بايت، SHA-256: `69de2aff723f8e7648303562a1330420723639868fe9c2001cf30ac1abd36e02`).
- **المانيفستات:**
  - `assets/enemies/chassis/CHASSIS_MANIFEST.json`
  - `assets/enemies/turrets/TURRET_MANIFEST.json` (مطابق للنسخة البعيدة byte-for-byte)
  - `Map_Collision_Output/maps_collision_manifest.json`
- **ملفات مرافقة إضافية من مجموعة المصدر:** 60 ملفًا (10 × `gltf` + 10 × `params.json` + 40 × صور preview) أُضيفت بجانب أجسام chassis.
- **مشاهد QA الموجودة:**
  - `scenes/tests/TestRunner.tscn` (الاختبارات الرئيسية)
  - `scenes/tests/Enemy_Chassis_Integration_Test.tscn`
  - `scenes/tests/Heavy_Chassis_Revision_02_QA.tscn`

## 4. ملفات/أدوات غير موجودة في المصدر المحلي

- `tools/verify_agent_readiness.py` غير موجود في المشروع المحلي ولا في الفرع البعيد.
- لا توجد وثائق Phase 8 سابقة ولا تقارير جاهزية Phase 8 في المستودع.
- `Chassis_Collection_Master.glb` المُشار إليه في `CHASSIS_MANIFEST.json` (`masterGlb`) غير موجود في المشروع المحلي، ولا في مجلد مجموعة المصدر، ولا داخل أي من الـ ZIPs المصدرية.
- لا يوجد مجلد `exports/` في النسخة المرفوعة (مستبعد بالكامل).

## 5. ملاحظات

- المصدر المحلي بقي كما هو (الفرع المحلي `master` مع تغييرات غير محفوظة)، ولم يُعدَّل أي ملف فيه أثناء المزامنة.
- التفاصيل الكاملة للنسخ والاستثناءات موجودة في `docs/PHASE8B_SYNC_REPORT.md`.
- نتائج الاختبارات والجاهزية موجودة في `docs/PHASE8B_FINAL_REPORT.md` و`docs/PHASE8B_READINESS.md`.
